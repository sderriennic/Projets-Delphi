{******************************************************************************
 * Dergen.Chart.MindMap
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
unit Dergen.Chart.MindMap;

{ TMindMapCtrl - carte mentale (mind map) (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : idees (ParentIndex = -1 pour une racine). Une seule racine = idee centrale ; plusieurs
  racines = autant de branches autour d'un centre sans libelle. Un element Visible = False masque
  toute sa branche.
  Les branches sont reparties de part et d'autre du centre (equilibrees selon le nombre de feuilles)
  Orientation : coHorizontal (branches a gauche et a droite, par defaut) ou coVertical (en haut et en bas)
  Les liens sont des courbes dont l'epaisseur diminue avec le niveau (BranchWidth = niveau 1)
  LevelLimit : nombre de niveaux affiches (0 = tous) ; NodeWidth / NodeHeight : taille des idees
  FillOpacity, ColorMode, ShadeByDepth : memes regles que Treemap / OrgChart
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct,
  Dergen.Chart.Flow;

type
  TMindMapCtrl = class(TTreeChart)
  private
    FNodeWidth, FNodeHeight, FBranchWidth, FLevelLimit, FFillOpacity: Integer;
    FColorMode: TTreeColorMode;
    FOrientation: TChartOrientation;
    FShadeByDepth, FGeomDirty: Boolean;
    FPlot: TRectF;
    FSlot: TArray<Double>;           // position verticale du centre, en unites de feuille
    FSide: TArray<Integer>;          // +1 droite, -1 gauche
    FLeaves: array[0..1] of Integer; // feuilles a droite (0) et a gauche (1)
    FCenter, FOffset, FMaxLevel: Integer;
    FNodeW, FNodeH, FStep, FCenterW, FCenterH: Single;
    procedure SetNodeWidth(AValue: Integer);
    procedure SetNodeHeight(AValue: Integer);
    procedure SetBranchWidth(AValue: Integer);
    procedure SetLevelLimit(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetShadeByDepth(AValue: Boolean);
    function NodeFill(AIndex: Integer): TColor;
    function LevelOf(AIndex: Integer): Integer;
    function NodeUsed(AIndex: Integer): Boolean;
    function UsedChildren(AIndex: Integer): TArray<Integer>;
    function BranchRoots: TArray<Integer>;
    function CountLeaves(AIndex: Integer): Integer;
    function PlaceNode(AIndex, ASide: Integer; var ANextLeaf: Integer): Double;
    procedure EnsureGeom;
    function BoxRect(AIndex: Integer): TRectF;
    procedure DrawLinks(ARenderer: TChartRenderer);
    procedure DrawNode(ARenderer: TChartRenderer; AIndex: Integer);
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
    property NodeWidth: Integer read FNodeWidth write SetNodeWidth default 110;
    property NodeHeight: Integer read FNodeHeight write SetNodeHeight default 28;
    property BranchWidth: Integer read FBranchWidth write SetBranchWidth default 5;
    property LevelLimit: Integer read FLevelLimit write SetLevelLimit default 0;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 95;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
  end;

implementation

constructor TMindMapCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FNodeWidth := 110;
  FNodeHeight := 28;
  FBranchWidth := 5;
  FFillOpacity := 95;
  FColorMode := tcInherit;
  FOrientation := coHorizontal;
  FShadeByDepth := True;
  FGeomDirty := True;
  FCenter := -1;
end;

procedure TMindMapCtrl.SetNodeWidth(AValue: Integer);
begin
  FNodeWidth := EnsureRange(AValue, 30, 400);
  FGeomDirty := True;
  Redraw;
end;

procedure TMindMapCtrl.SetNodeHeight(AValue: Integer);
begin
  FNodeHeight := EnsureRange(AValue, 16, 120);
  FGeomDirty := True;
  Redraw;
end;

procedure TMindMapCtrl.SetBranchWidth(AValue: Integer);
begin
  FBranchWidth := EnsureRange(AValue, 1, 16);
  Redraw;
end;

procedure TMindMapCtrl.SetLevelLimit(AValue: Integer);
begin
  FLevelLimit := EnsureRange(AValue, 0, 32);
  FGeomDirty := True;
  Redraw;
end;

procedure TMindMapCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TMindMapCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TMindMapCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FGeomDirty := True;
  Redraw;
end;

procedure TMindMapCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

function TMindMapCtrl.NodeFill(AIndex: Integer): TColor;
begin
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

procedure TMindMapCtrl.TreeChanged;
begin
  FGeomDirty := True;
end;

procedure TMindMapCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 8;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  FGeomDirty := True;
end;

{ niveau d'une idee : 0 = centre, 1 = branches principales }
function TMindMapCtrl.LevelOf(AIndex: Integer): Integer;
begin
  Result := FDepth[AIndex] + FOffset;
end;

function TMindMapCtrl.NodeUsed(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FSlot)) and FActive[AIndex] and
    ((FLevelLimit = 0) or (LevelOf(AIndex) <= FLevelLimit));
end;

function TMindMapCtrl.UsedChildren(AIndex: Integer): TArray<Integer>;
var
  K, N: Integer;
begin
  N := 0;
  SetLength(Result, Length(FChildren[AIndex]));
  for K := 0 to High(FChildren[AIndex]) do
    if NodeUsed(FChildren[AIndex][K]) then
    begin
      Result[N] := FChildren[AIndex][K];
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ idees de niveau 1 : enfants de la racine unique, sinon les racines }
function TMindMapCtrl.BranchRoots: TArray<Integer>;
begin
  if FCenter >= 0 then
    Result := UsedChildren(FCenter)
  else
    Result := UsedChildren(ItemsCollection.Count);
end;

function TMindMapCtrl.CountLeaves(AIndex: Integer): Integer;
var
  Ch: TArray<Integer>;
  K: Integer;
begin
  Ch := UsedChildren(AIndex);
  if Length(Ch) = 0 then Exit(1);
  Result := 0;
  for K := 0 to High(Ch) do
    Result := Result + CountLeaves(Ch[K]);
end;

{ chaque feuille occupe une case ; un parent est centre sur ses enfants }
function TMindMapCtrl.PlaceNode(AIndex, ASide: Integer; var ANextLeaf: Integer): Double;
var
  Ch: TArray<Integer>;
  K: Integer;
  First, Last: Double;
begin
  Ch := UsedChildren(AIndex);
  FSide[AIndex] := ASide;
  if Length(Ch) = 0 then
  begin
    Result := ANextLeaf + 0.5;
    Inc(ANextLeaf);
  end
  else
  begin
    First := 0;
    Last := 0;
    for K := 0 to High(Ch) do
    begin
      Last := PlaceNode(Ch[K], ASide, ANextLeaf);
      if K = 0 then First := Last;
    end;
    Result := (First + Last) / 2;
  end;
  FSlot[AIndex] := Result;
end;

procedure TMindMapCtrl.EnsureGeom;
var
  N, K, Total, Acc, Side: Integer;
  Br: TArray<Integer>;
  Next: array[0..1] of Integer;
  Leaf: TArray<Integer>;
  HalfW: Single;
begin
  EnsureTree;
  N := ItemsCollection.Count;
  if not FGeomDirty and (Length(FSlot) = N) then Exit;
  FGeomDirty := False;
  SetLength(FSlot, N);
  SetLength(FSide, N);
  for K := 0 to N - 1 do
  begin
    FSlot[K] := 0;
    FSide[K] := 1;
  end;
  if Length(FChildren[N]) = 1 then
  begin
    FCenter := FChildren[N][0];
    FOffset := 0;
  end
  else
  begin
    FCenter := -1;
    FOffset := 1;
  end;
  { niveau le plus profond affiche }
  FMaxLevel := 1;
  for K := 0 to N - 1 do
    if NodeUsed(K) then FMaxLevel := Max(FMaxLevel, LevelOf(K));
  { repartition des branches de part et d'autre }
  Br := BranchRoots;
  SetLength(Leaf, Length(Br));
  Total := 0;
  for K := 0 to High(Br) do
  begin
    Leaf[K] := CountLeaves(Br[K]);
    Total := Total + Leaf[K];
  end;
  Next[0] := 0;
  Next[1] := 0;
  Acc := 0;
  for K := 0 to High(Br) do
  begin
    if Acc * 2 < Total then Side := 0 else Side := 1;
    PlaceNode(Br[K], 1 - 2 * Side, Next[Side]);
    Acc := Acc + Leaf[K];
  end;
  FLeaves[0] := Max(Next[0], 1);
  FLeaves[1] := Max(Next[1], 1);
  { tailles : le centre, puis les colonnes de niveau }
  if FCenter >= 0 then
  begin
    FCenterW := Min(Double(FNodeWidth) * 1.3, Double(FPlot.Width) / 4);
    FCenterH := FNodeHeight * 1.5;
  end
  else
  begin
    FCenterW := 16;
    FCenterH := 16;
  end;
  if FOrientation = coHorizontal then
  begin
    HalfW := FPlot.Width / 2 - FCenterW / 2 - 12;
    FStep := Max(HalfW / FMaxLevel, 20);
    FNodeW := Max(Min(Double(FNodeWidth), Double(FStep - 16)), 20);
    FNodeH := Min(Double(FNodeHeight),
      Double(FPlot.Height / Max(FLeaves[0], FLeaves[1]) - 3));
    FNodeH := Max(FNodeH, 10);
  end
  else
  begin
    { niveaux de haut en bas : pas vertical, feuilles reparties en largeur }
    HalfW := FPlot.Height / 2 - FCenterH / 2 - 12;
    FStep := Max(HalfW / FMaxLevel, 16);
    FNodeH := Max(Min(Double(FNodeHeight), Double(FStep - 8)), 10);
    FNodeW := Min(Double(FNodeWidth),
      Double(FPlot.Width / Max(FLeaves[0], FLeaves[1]) - 4));
    FNodeW := Max(FNodeW, 20);
  end;
end;

function TMindMapCtrl.BoxRect(AIndex: Integer): TRectF;
var
  CX, CY, X, Y: Single;
  L, S, Side: Integer;
begin
  CX := (FPlot.Left + FPlot.Right) / 2;
  CY := (FPlot.Top + FPlot.Bottom) / 2;
  if AIndex = FCenter then
  begin
    Result := RectF(CX - FCenterW / 2, CY - FCenterH / 2, CX + FCenterW / 2, CY + FCenterH / 2);
    Exit;
  end;
  L := LevelOf(AIndex);
  if FSide[AIndex] > 0 then S := 0 else S := 1;
  Side := FSide[AIndex];
  if FOrientation = coHorizontal then
  begin
    X := CX + Side * (FCenterW / 2 + 12 + (L - 0.5) * FStep);
    Y := FPlot.Top + FSlot[AIndex] / FLeaves[S] * FPlot.Height;
  end
  else
  begin
    X := FPlot.Left + FSlot[AIndex] / FLeaves[S] * FPlot.Width;
    Y := CY + Side * (FCenterH / 2 + 12 + (L - 0.5) * FStep);
  end;
  Result := RectF(X - FNodeW / 2, Y - FNodeH / 2, X + FNodeW / 2, Y + FNodeH / 2);
end;

procedure TMindMapCtrl.DrawLinks(ARenderer: TChartRenderer);
var
  I, P, K, Side: Integer;
  A, B: TRectF;
  X0, Y0, X1, Y1, XM, T: Single;
  Pts: array[0..24] of TPointF;
  W: Double;
begin
  for I := 0 to ItemCount - 1 do
  begin
    if not NodeUsed(I) or (I = FCenter) then Continue;
    P := FParent[I];
    if (P >= 0) and not NodeUsed(P) then Continue;
    Side := FSide[I];
    A := BoxRect(P);
    B := BoxRect(I);
    if FOrientation = coHorizontal then
    begin
      if Side > 0 then
      begin
        X0 := A.Right;
        X1 := B.Left;
      end
      else
      begin
        X0 := A.Left;
        X1 := B.Right;
      end;
      Y0 := (A.Top + A.Bottom) / 2;
      Y1 := (B.Top + B.Bottom) / 2;
      XM := (X0 + X1) / 2;
      for K := 0 to 24 do
      begin
        T := K / 24;
        Pts[K] := PointF(Cubic(X0, XM, XM, X1, T), Cubic(Y0, Y0, Y1, Y1, T));
      end;
    end
    else
    begin
      if Side > 0 then
      begin
        Y0 := A.Bottom;
        Y1 := B.Top;
      end
      else
      begin
        Y0 := A.Top;
        Y1 := B.Bottom;
      end;
      X0 := (A.Left + A.Right) / 2;
      X1 := (B.Left + B.Right) / 2;
      XM := (Y0 + Y1) / 2;
      for K := 0 to 24 do
      begin
        T := K / 24;
        Pts[K] := PointF(Cubic(X0, X0, X1, X1, T), Cubic(Y0, XM, XM, Y1, T));
      end;
    end;
    W := Max(1.5, FBranchWidth - (LevelOf(I) - 1) * 1.3);
    ARenderer.Polyline(Pts, ChartStroke(NodeFill(I), W, 210));
  end;
end;

procedure TMindMapCtrl.DrawNode(ARenderer: TChartRenderer; AIndex: Integer);
var
  B: TRectF;
  Col: TColor;
  Txt: string;
  TH: Integer;
begin
  B := BoxRect(AIndex);
  Col := NodeFill(AIndex);
  ARenderer.RoundRect(B.Left, B.Top, B.Width, B.Height, B.Height / 2,
    ChartFill(Col, Round(FFillOpacity * 2.55)), ChartStroke(ChartBlend(Col, clBlack, 0.3), 1));
  if not ShowItemLabels then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  Txt := SplitLines(ARenderer, Items[AIndex].DisplayName, B.Width - B.Height / 2 - 4, 1)[0];
  ARenderer.Text((B.Left + B.Right) / 2 - ARenderer.TextWidth(Txt, Font) / 2, (B.Top + B.Bottom) / 2 - TH / 2,
    Txt, Font, TextOn(Col));
end;

procedure TMindMapCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I: Integer;
  B: TRectF;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  EnsureGeom;
  DrawLinks(ARenderer);
  if FCenter < 0 then
  begin
    { centre sans libelle : simple pastille }
    B := BoxRect(-1);
    ARenderer.Ellipse((B.Left + B.Right) / 2, (B.Top + B.Bottom) / 2, B.Width / 2, B.Height / 2,
      ChartFill(ColorBorder), NoStroke);
  end;
  for I := 0 to ItemCount - 1 do
    if NodeUsed(I) then DrawNode(ARenderer, I);
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

function TMindMapCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := NodeFill(AIndex);
end;

procedure TMindMapCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  B: TRectF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if not NodeUsed(Idx) then Continue;
    B := BoxRect(Idx);
    ARenderer.RoundRect(B.Left - 1, B.Top - 1, B.Width + 2, B.Height + 2, B.Height / 2 + 1, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

function TMindMapCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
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

function TMindMapCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Items[AIdx].DisplayName;
end;

function TMindMapCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
