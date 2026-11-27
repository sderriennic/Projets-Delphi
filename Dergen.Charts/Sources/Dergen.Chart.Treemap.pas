{******************************************************************************
 * Dergen.Chart.Treemap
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
unit Dergen.Chart.Treemap;

{ TTreemapCtrl - treemap "squarified" (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : noeuds (ParentIndex = -1 pour une racine, Value pour les feuilles)
  Un rectangle par noeud, aire proportionnelle a la somme des feuilles
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TTreemapCtrl = class(TTreeChart)
  private
    FPadding, FFillOpacity: Integer;
    FColorMode: TTreeColorMode;
    FShadeByDepth, FShowPercent, FRectsDirty: Boolean;
    FRects: TArray<TRectF>;
    FPlot: TRectF;
    FHeader: Integer;
    FLastLabels: Boolean;
    FTotal: Double;
    procedure SetPadding(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetShadeByDepth(AValue: Boolean);
    procedure SetShowPercent(AValue: Boolean);
    procedure Relayout;
    procedure LayoutChildren(AParent: Integer; const ARect: TRectF);
    function NodeVisible(AIndex: Integer): Boolean;
    function NodeFill(AIndex: Integer): TColor;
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
    { A = x, B = y, normalises 0..1 dans la zone du treemap }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Padding: Integer read FPadding write SetPadding default 3;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 90;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent default False;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


constructor TTreemapCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPadding := 3;
  FFillOpacity := 90;
  FColorMode := tcInherit;
  FShadeByDepth := True;
  FRectsDirty := True;
end;

procedure TTreemapCtrl.SetPadding(AValue: Integer);
begin
  FPadding := EnsureRange(AValue, 0, 20);
  FRectsDirty := True;
  Redraw;
end;

procedure TTreemapCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TTreemapCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TTreemapCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

procedure TTreemapCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  Redraw;
end;

{ ---- disposition ---- }

procedure TTreemapCtrl.TreeChanged;
var
  K: Integer;
begin
  FTotal := 0;
  for K := 0 to High(FChildren[ItemsCollection.Count]) do
    FTotal := FTotal + FSub[FChildren[ItemsCollection.Count][K]];
  FRectsDirty := True;
end;

procedure TTreemapCtrl.DoLayout;
var
  M: Single;
  NewPlot: TRectF;
begin
  M := BorderWidth + 6;
  NewPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  if (NewPlot.Left <> FPlot.Left) or (NewPlot.Top <> FPlot.Top) or
    (NewPlot.Right <> FPlot.Right) or (NewPlot.Bottom <> FPlot.Bottom) or
    (ShowItemLabels <> FLastLabels) or (Length(FRects) <> ItemsCollection.Count) then
    FRectsDirty := True;
  FPlot := NewPlot;
  FLastLabels := ShowItemLabels;
  if FRectsDirty then Relayout;
end;

procedure TTreemapCtrl.Relayout;
var
  N, I: Integer;
begin
  N := ItemsCollection.Count;
  SetLength(FRects, N);
  for I := 0 to N - 1 do
    FRects[I] := RectF(0, 0, 0, 0);
  if ShowItemLabels then FHeader := FRenderer.TextHeight('Ag', Font) + 2 else FHeader := 0;
  if (Length(FChildren) = N + 1) and (FPlot.Width > 2) and (FPlot.Height > 2) then
    LayoutChildren(N, FPlot);
  FRectsDirty := False;
  FStaticDirty := True;
end;

procedure TTreemapCtrl.LayoutChildren(AParent: Integer; const ARect: TRectF);
var
  Ids: TArray<Integer>;
  Areas: TArray<Double>;
  Ch: TArray<Integer>;
  N, I, J, K, T: Integer;
  Tot, Scale, RowSum, NewSum, WOld, WNew, Side, X, Y, W, H: Double;
  Rem: TRectF;

  function Worst(ASum, AMax, AMin, ASide: Double): Double;
  begin
    Result := Max(ASide * ASide * AMax / (ASum * ASum), ASum * ASum / (ASide * ASide * AMin));
  end;

  procedure Place(AId: Integer; const ACell: TRectF);
  var
    Inner: TRectF;
  begin
    FRects[AId] := ACell;
    if Length(FChildren[AId]) > 0 then
    begin
      Inner := RectF(ACell.Left + FPadding, ACell.Top + FPadding + FHeader,
        ACell.Right - FPadding, ACell.Bottom - FPadding);
      if (Inner.Width > 2) and (Inner.Height > 2) then
        LayoutChildren(AId, Inner);
    end;
  end;

begin
  Ch := FChildren[AParent];
  N := 0;
  SetLength(Ids, Length(Ch));
  for I := 0 to High(Ch) do
    if FSub[Ch[I]] > 0 then
    begin
      Ids[N] := Ch[I];
      Inc(N);
    end;
  if N = 0 then Exit;
  SetLength(Ids, N);
  for I := 1 to N - 1 do      // tri decroissant par somme (insertion)
  begin
    T := Ids[I];
    J := I - 1;
    while (J >= 0) and (FSub[Ids[J]] < FSub[T]) do
    begin
      Ids[J + 1] := Ids[J];
      Dec(J);
    end;
    Ids[J + 1] := T;
  end;
  Tot := 0;
  for I := 0 to N - 1 do
    Tot := Tot + FSub[Ids[I]];
  Scale := ARect.Width * ARect.Height / Tot;
  SetLength(Areas, N);
  for I := 0 to N - 1 do
    Areas[I] := FSub[Ids[I]] * Scale;

  Rem := ARect;
  I := 0;
  while I < N do
  begin
    Side := Min(Rem.Width, Rem.Height);
    if Side <= 0 then Break;
    RowSum := 0;
    WOld := 0;
    J := I;
    repeat
      NewSum := RowSum + Areas[J];
      WNew := Worst(NewSum, Areas[I], Areas[J], Side);
      if (J > I) and (WNew > WOld) then Break;
      RowSum := NewSum;
      WOld := WNew;
      Inc(J);
    until J >= N;
    if Rem.Width >= Rem.Height then
    begin
      W := RowSum / Rem.Height;
      Y := Rem.Top;
      for K := I to J - 1 do
      begin
        H := Areas[K] / W;
        Place(Ids[K], RectF(Rem.Left, Y, Rem.Left + W, Y + H));
        Y := Y + H;
      end;
      Rem.Left := Rem.Left + W;
    end
    else
    begin
      H := RowSum / Rem.Width;
      X := Rem.Left;
      for K := I to J - 1 do
      begin
        W := Areas[K] / H;
        Place(Ids[K], RectF(X, Rem.Top, X + W, Rem.Top + H));
        X := X + W;
      end;
      Rem.Top := Rem.Top + H;
    end;
    I := J;
  end;
end;

function TTreemapCtrl.NodeVisible(AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(FRects)) and FActive[AIndex] and (FRects[AIndex].Width > 0.5) and
    (FRects[AIndex].Height > 0.5);
end;

function TTreemapCtrl.NodeFill(AIndex: Integer): TColor;
begin
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

{ ---- dessin ---- }

procedure TTreemapCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  D, I, TH, TW: Integer;
  C: TRectF;
  Col: TColor;
  Lum: Integer;
  TC: TColor;
  Txt: string;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height,
    BackFill, NoStroke);
  for D := 0 to FMaxDepth do
    for I := 0 to ItemsCollection.Count - 1 do
      if (FDepth[I] = D) and NodeVisible(I) then
      begin
        C := FRects[I];
        FillBar(ARenderer, C.Left, C.Top, C.Width, C.Height, NodeFill(I), ChartStroke(Color, 1),
          Round(FFillOpacity * 2.55));
      end;
  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('Ag', Font);
    for I := 0 to ItemCount - 1 do
    begin
      if not NodeVisible(I) then Continue;
      C := FRects[I];
      Txt := Items[I].DisplayName;
      TW := ARenderer.TextWidth(Txt, Font);
      Col := ColorToRGB(NodeFill(I));
      Lum := ((Col and $FF) * 299 + ((Col shr 8) and $FF) * 587 +
        ((Col shr 16) and $FF) * 114) div 1000;
      if Lum > 150 then TC := clBlack else TC := clWhite;
      if Length(FChildren[I]) > 0 then
      begin
        if (TW + 6 <= C.Width) and (TH + 2 <= C.Height) then
          ARenderer.Text(C.Left + FPadding + 2, C.Top + 2, Txt, Font, TC);
      end
      else if (TW + 4 <= C.Width) and (TH + 2 <= C.Height) then
        ARenderer.Text(C.Left + (C.Width - TW) / 2, C.Top + (C.Height - TH) / 2, Txt, Font, TC);
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

{ la legende reprend la couleur reellement dessinee }
function TTreemapCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := NodeFill(AIndex);
end;

procedure TTreemapCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  C: TRectF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or not NodeVisible(Idx) then Continue;
    C := FRects[Idx];
    ARenderer.Rectangle(C.Left, C.Top, C.Width, C.Height, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

{ ---- survol ---- }

function TTreemapCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  D, I: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureTree;
  if Length(FRects) <> ItemsCollection.Count then Exit;
  for D := FMaxDepth downto 0 do
    for I := 0 to ItemsCollection.Count - 1 do
      if (FDepth[I] = D) and NodeVisible(I) and
        (AX >= FRects[I].Left) and (AX < FRects[I].Right) and
        (AY >= FRects[I].Top) and (AY < FRects[I].Bottom) then
      begin
        AIdx := I;
        ASub := 0;
        Result := True;
        Exit;
      end;
end;

function TTreemapCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Items[AIdx].DisplayName;
  if AIdx < Length(FSub) then
  begin
    Result := Result + ' : ' + FormatValue(FSub[AIdx]);
    if FShowPercent and (FTotal > 0) then
      Result := Result + ' (' + FormatFloat('0.#', 100 * FSub[AIdx] / FTotal) + ' %)';
  end;
end;

function TTreemapCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
