{******************************************************************************
 * Dergen.Chart.OrgChart
 *
 * Copyright (C) 2026 Korentin Dergen
 *
 * This library is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published
 * by the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser
 * General Public License for more details.
 ******************************************************************************}
unit Dergen.Chart.OrgChart;

{ TOrgChartCtrl - organigramme (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : personnes ou services (ParentIndex = -1 pour une racine). Caption : 'Nom|Fonction' affiche
  le nom puis, en plus petit, la fonction. Un element Visible = False masque toute sa branche.
  Orientation : coVertical (de haut en bas) ou coHorizontal (de gauche a droite)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TOrgChartCtrl = class(TTreeChart)
  private
    FOrientation: TChartOrientation;
    FBoxWidth, FBoxHeight, FFillOpacity: Integer;
    FColorMode: TTreeColorMode;
    FShadeByDepth, FGeomDirty: Boolean;
    FPlot: TRectF;
    FSlot: TArray<Double>;           // position transversale du centre de chaque boite, en unites de feuille
    FLeaves: Integer;
    FBoxW, FBoxH: Single;
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetBoxWidth(AValue: Integer);
    procedure SetBoxHeight(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetShadeByDepth(AValue: Boolean);
    function NodeFill(AIndex: Integer): TColor;
    function PlaceNode(AIndex: Integer; var ANextLeaf: Integer): Double;
    procedure EnsureGeom;
    function CenterOf(AIndex: Integer): TPointF;
    function BoxRect(AIndex: Integer): TRectF;
    function NodeUsed(AIndex: Integer): Boolean;
    procedure DrawLinks(ARenderer: TChartRenderer);
    procedure DrawBox(ARenderer: TChartRenderer; AIndex: Integer);
  protected
    procedure DoLayout; override;
    procedure TreeChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property BoxWidth: Integer read FBoxWidth write SetBoxWidth default 120;
    property BoxHeight: Integer read FBoxHeight write SetBoxHeight default 44;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 95;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
  end;

implementation

constructor TOrgChartCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FOrientation := coVertical;
  FBoxWidth := 120;
  FBoxHeight := 44;
  FFillOpacity := 95;
  FColorMode := tcInherit;
  FShadeByDepth := True;
  FGeomDirty := True;
end;

procedure TOrgChartCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FGeomDirty := True;
  Redraw;
end;

procedure TOrgChartCtrl.SetBoxWidth(AValue: Integer);
begin
  FBoxWidth := EnsureRange(AValue, 30, 400);
  FGeomDirty := True;
  Redraw;
end;

procedure TOrgChartCtrl.SetBoxHeight(AValue: Integer);
begin
  FBoxHeight := EnsureRange(AValue, 20, 200);
  FGeomDirty := True;
  Redraw;
end;

procedure TOrgChartCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TOrgChartCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TOrgChartCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

function TOrgChartCtrl.NodeFill(AIndex: Integer): TColor;
begin
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

{ ---- disposition ---- }

procedure TOrgChartCtrl.TreeChanged;
begin
  FGeomDirty := True;
end;

procedure TOrgChartCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 8;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  FGeomDirty := True;
end;

{ chaque feuille occupe une case ; un parent est centre sur ses enfants }
function TOrgChartCtrl.PlaceNode(AIndex: Integer; var ANextLeaf: Integer): Double;
var
  K: Integer;
  First, Last: Double;
  Any: Boolean;
begin
  Any := False;
  First := 0;
  Last := 0;
  for K := 0 to High(FChildren[AIndex]) do
    if FActive[FChildren[AIndex][K]] then
    begin
      Last := PlaceNode(FChildren[AIndex][K], ANextLeaf);
      if not Any then First := Last;
      Any := True;
    end;
  if Any then
    Result := (First + Last) / 2
  else
  begin
    Result := ANextLeaf + 0.5;
    Inc(ANextLeaf);
  end;
  FSlot[AIndex] := Result;
end;

procedure TOrgChartCtrl.EnsureGeom;
var
  N, K, Next: Integer;
  Cross, Along: Single;
begin
  EnsureTree;
  N := ItemsCollection.Count;
  if not FGeomDirty and (Length(FSlot) = N) then Exit;
  FGeomDirty := False;
  SetLength(FSlot, N);
  for K := 0 to N - 1 do
    FSlot[K] := 0;
  Next := 0;
  for K := 0 to High(FChildren[N]) do
    PlaceNode(FChildren[N][K], Next);
  FLeaves := Max(Next, 1);
  if FOrientation = coVertical then
  begin
    Cross := FPlot.Width;
    Along := FPlot.Height;
  end
  else
  begin
    Cross := FPlot.Height;
    Along := FPlot.Width;
  end;
  { boites : taille voulue, reduite si les cases ou les niveaux sont trop serres }
  if FOrientation = coVertical then
  begin
    FBoxW := Min(Double(FBoxWidth), Double(Cross / FLeaves - 6));
    FBoxH := Min(Double(FBoxHeight), Double(Along / (FMaxDepth + 1) * 0.7));
  end
  else
  begin
    FBoxH := Min(Double(FBoxHeight), Double(Cross / FLeaves - 4));
    FBoxW := Min(Double(FBoxWidth), Double(Along / (FMaxDepth + 1) * 0.7));
  end;
  FBoxW := Max(FBoxW, 12);
  FBoxH := Max(FBoxH, 10);
end;

function TOrgChartCtrl.CenterOf(AIndex: Integer): TPointF;
var
  U, V: Single;
begin
  if FOrientation = coVertical then
  begin
    V := FPlot.Left + FSlot[AIndex] / FLeaves * FPlot.Width;
    U := FPlot.Top + (FDepth[AIndex] + 0.5) / (FMaxDepth + 1) * FPlot.Height;
    Result := PointF(V, U);
  end
  else
  begin
    V := FPlot.Top + FSlot[AIndex] / FLeaves * FPlot.Height;
    U := FPlot.Left + (FDepth[AIndex] + 0.5) / (FMaxDepth + 1) * FPlot.Width;
    Result := PointF(U, V);
  end;
end;

function TOrgChartCtrl.BoxRect(AIndex: Integer): TRectF;
var
  C: TPointF;
begin
  C := CenterOf(AIndex);
  Result := RectF(C.X - FBoxW / 2, C.Y - FBoxH / 2, C.X + FBoxW / 2, C.Y + FBoxH / 2);
end;

function TOrgChartCtrl.NodeUsed(AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(FSlot)) and FActive[AIndex];
end;

{ ---- dessin ---- }

procedure TOrgChartCtrl.DrawLinks(ARenderer: TChartRenderer);
var
  I, P: Integer;
  A, B: TRectF;
  M: Single;
  Pts: array[0..3] of TPointF;
  S: TChartStroke;
begin
  S := ChartStroke(ColorBorder, 1.5);
  for I := 0 to ItemCount - 1 do
  begin
    if not NodeUsed(I) then Continue;
    P := FParent[I];
    if P < 0 then Continue;
    A := BoxRect(P);
    B := BoxRect(I);
    if FOrientation = coVertical then
    begin
      M := (A.Bottom + B.Top) / 2;
      Pts[0] := PointF((A.Left + A.Right) / 2, A.Bottom);
      Pts[1] := PointF(Pts[0].X, M);
      Pts[2] := PointF((B.Left + B.Right) / 2, M);
      Pts[3] := PointF(Pts[2].X, B.Top);
    end
    else
    begin
      M := (A.Right + B.Left) / 2;
      Pts[0] := PointF(A.Right, (A.Top + A.Bottom) / 2);
      Pts[1] := PointF(M, Pts[0].Y);
      Pts[2] := PointF(M, (B.Top + B.Bottom) / 2);
      Pts[3] := PointF(B.Left, Pts[2].Y);
    end;
    ARenderer.Polyline(Pts, S);
  end;
end;

procedure TOrgChartCtrl.DrawBox(ARenderer: TChartRenderer; AIndex: Integer);
var
  B: TRectF;
  Col, TC: TColor;
  Cap, Name1, Role1: string;
  P, TH, Y: Integer;
  F2: TFont;
begin
  B := BoxRect(AIndex);
  Col := NodeFill(AIndex);
  ARenderer.RoundRect(B.Left, B.Top, B.Width, B.Height, 6, ChartFill(Col, Round(FFillOpacity * 2.55)),
    ChartStroke(ChartBlend(Col, clBlack, 0.3), 1));
  if not ShowItemLabels then Exit;
  Cap := Items[AIndex].DisplayName;
  P := Pos('|', Cap);
  if P > 0 then
  begin
    Name1 := Copy(Cap, 1, P - 1);
    Role1 := Copy(Cap, P + 1, MaxInt);
  end
  else
  begin
    Name1 := Cap;
    Role1 := '';
  end;
  TC := TextOn(Col);
  TH := ARenderer.TextHeight('Ag', Font);
  if (Role1 = '') or (B.Height < 2 * TH + 4) then
  begin
    Name1 := SplitLines(ARenderer, Name1, B.Width - 8, Max(Trunc((B.Height - 4) / TH), 1))[0];
    ARenderer.Text((B.Left + B.Right) / 2 - ARenderer.TextWidth(Name1, Font) / 2, (B.Top + B.Bottom) / 2 - TH / 2,
      Name1, Font, TC);
    Exit;
  end;
  F2 := TFont.Create;
  try
    F2.Assign(Font);
    F2.Size := Max(Font.Size - 1, 6);
    F2.Style := [];
    Name1 := SplitLines(ARenderer, Name1, B.Width - 8, 1)[0];
    Role1 := SplitLines(ARenderer, Role1, B.Width - 8, 1)[0];
    Y := Round((B.Top + B.Bottom) / 2 - TH - 1);
    ARenderer.Text((B.Left + B.Right) / 2 - ARenderer.TextWidth(Name1, Font) / 2, Y, Name1, Font, TC);
    ARenderer.Text((B.Left + B.Right) / 2 - ARenderer.TextWidth(Role1, F2) / 2, Y + TH + 2, Role1, F2, TC);
  finally
    F2.Free;
  end;
end;

procedure TOrgChartCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I: Integer;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  EnsureGeom;
  DrawLinks(ARenderer);
  for I := 0 to ItemCount - 1 do
    if NodeUsed(I) then DrawBox(ARenderer, I);
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

function TOrgChartCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := NodeFill(AIndex);
end;

procedure TOrgChartCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  B: TRectF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or not NodeUsed(Idx) then Continue;
    B := BoxRect(Idx);
    ARenderer.RoundRect(B.Left - 1, B.Top - 1, B.Width + 2, B.Height + 2, 6, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

{ ---- survol ---- }

function TOrgChartCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  B: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureGeom;
  for I := 0 to ItemsCollection.Count - 1 do
  begin
    if not NodeUsed(I) then Continue;
    B := BoxRect(I);
    if (AX >= B.Left) and (AX <= B.Right) and (AY >= B.Top) and (AY <= B.Bottom) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TOrgChartCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := StringReplace(Items[AIdx].DisplayName, '|', ' - ', []);
end;

function TOrgChartCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
