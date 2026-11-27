{******************************************************************************
 * Dergen.Chart.SankeyTree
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
unit Dergen.Chart.SankeyTree;

{ TSankeyTreeCtrl - flux hierarchique (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : noeuds (ParentIndex = -1 pour une racine, Value pour les feuilles)
  Une colonne par niveau ; chaque noeud est un bloc dont la hauteur est proportionnelle a la somme de
  ses feuilles, relie a ses enfants par des rubans : on voit comment un total se repartit niveau par niveau.
  Orientation : coHorizontal (niveaux de gauche a droite) ou coVertical (de haut en bas)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct,
  Dergen.Chart.Flow;

type
  TSankeyTreeCtrl = class(TTreeChart)
  private
    FOrientation: TChartOrientation;
    FNodeWidth, FNodePadding, FFillOpacity: Integer;
    FColorMode: TTreeColorMode;
    FShadeByDepth, FShowPercent, FGeomDirty: Boolean;
    FPlot: TRectF;
    FNY, FNH: TArray<Single>;        // position et epaisseur (axe transversal) de chaque noeud
    FScale, FUStep, FTotal: Double;
    FLeafCount: Integer;
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetNodeWidth(AValue: Integer);
    procedure SetNodePadding(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetShadeByDepth(AValue: Boolean);
    procedure SetShowPercent(AValue: Boolean);
    function NodeFill(AIndex: Integer): TColor;
    function Kids(AIndex: Integer): TArray<Integer>;
    function CountLeaves(AIndex: Integer): Integer;
    procedure Place(AIndex: Integer; var ACur: Single; APad: Single);
    procedure EnsureGeom;
    function Pt(AU, AValue: Single): TPointF;
    function NodeRect(AIndex: Integer): TRectF;
    function NodeUsed(AIndex: Integer): Boolean;
    procedure RibbonPoly(AParent, AChild: Integer; ASrcOff: Single; out AP: TArray<TPointF>);
    procedure DrawLabels(ARenderer: TChartRenderer);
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
    { A = x, B = y, normalises 0..1 dans la zone du graphique }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
    property NodeWidth: Integer read FNodeWidth write SetNodeWidth default 14;
    property NodePadding: Integer read FNodePadding write SetNodePadding default 8;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 45;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent default False;
    property RangeFormat;
    property RangeUnit;
  end;

implementation

constructor TSankeyTreeCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FOrientation := coHorizontal;
  FNodeWidth := 14;
  FNodePadding := 8;
  FFillOpacity := 45;
  FColorMode := tcInherit;
  FShadeByDepth := True;
  FGeomDirty := True;
end;

procedure TSankeyTreeCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FGeomDirty := True;
  Redraw;
end;

procedure TSankeyTreeCtrl.SetNodeWidth(AValue: Integer);
begin
  FNodeWidth := EnsureRange(AValue, 4, 60);
  FGeomDirty := True;
  Redraw;
end;

procedure TSankeyTreeCtrl.SetNodePadding(AValue: Integer);
begin
  FNodePadding := EnsureRange(AValue, 0, 60);
  FGeomDirty := True;
  Redraw;
end;

procedure TSankeyTreeCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TSankeyTreeCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TSankeyTreeCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

procedure TSankeyTreeCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  Redraw;
end;

function TSankeyTreeCtrl.NodeFill(AIndex: Integer): TColor;
begin
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

{ ---- disposition ---- }

procedure TSankeyTreeCtrl.TreeChanged;
begin
  FGeomDirty := True;
end;

procedure TSankeyTreeCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 6;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  FGeomDirty := True;
end;

function TSankeyTreeCtrl.Kids(AIndex: Integer): TArray<Integer>;
var
  K, N: Integer;
begin
  SetLength(Result, 0);
  for K := 0 to High(FChildren[AIndex]) do
    if FActive[FChildren[AIndex][K]] and (FSub[FChildren[AIndex][K]] > 0) then
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N] := FChildren[AIndex][K];
    end;
end;

function TSankeyTreeCtrl.CountLeaves(AIndex: Integer): Integer;
var
  Ch: TArray<Integer>;
  K: Integer;
begin
  Ch := Kids(AIndex);
  if Length(Ch) = 0 then
    Result := 1
  else
  begin
    Result := 0;
    for K := 0 to High(Ch) do
      Inc(Result, CountLeaves(Ch[K]));
  end;
end;

{ place le sous-arbre de I : les feuilles se suivent, le parent est centre sur ses enfants }
procedure TSankeyTreeCtrl.Place(AIndex: Integer; var ACur: Single; APad: Single);
var
  Ch: TArray<Integer>;
  K: Integer;
  Top, Bottom: Single;
begin
  Ch := Kids(AIndex);
  FNH[AIndex] := FSub[AIndex] * FScale;
  if Length(Ch) = 0 then
  begin
    FNY[AIndex] := ACur;
    ACur := ACur + FNH[AIndex] + APad;
    Exit;
  end;
  Top := ACur;
  for K := 0 to High(Ch) do
    Place(Ch[K], ACur, APad);
  Bottom := ACur - APad;
  FNY[AIndex] := (Top + Bottom) / 2 - FNH[AIndex] / 2;
end;

procedure TSankeyTreeCtrl.EnsureGeom;
var
  N, K: Integer;
  Pad, Cur, Span, RightMargin, Mw: Single;
  Roots: TArray<Integer>;
begin
  EnsureTree;
  if not FGeomDirty and (Length(FNY) = ItemsCollection.Count) then Exit;
  FGeomDirty := False;
  N := ItemsCollection.Count;
  SetLength(FNY, N);
  SetLength(FNH, N);
  for K := 0 to N - 1 do
  begin
    FNY[K] := 0;
    FNH[K] := 0;
  end;
  Roots := Kids(N);
  FTotal := 0;
  FLeafCount := 0;
  for K := 0 to High(Roots) do
  begin
    FTotal := FTotal + FSub[Roots[K]];
    Inc(FLeafCount, CountLeaves(Roots[K]));
  end;
  FScale := 0;
  if (FTotal <= 0) or (FPlot.Width < 20) or (FPlot.Height < 20) then Exit;
  { axe transversal v : hauteur en horizontal, largeur en vertical }
  if FOrientation = coHorizontal then Span := FPlot.Height else Span := FPlot.Width;
  Pad := Min(Double(FNodePadding), Span * 0.25 / Max(FLeafCount - 1, 1));
  FScale := (Span - Pad * Max(FLeafCount - 1, 0)) / FTotal;
  Cur := 0;
  for K := 0 to High(Roots) do
    Place(Roots[K], Cur, Pad);
  { pas entre colonnes : place reservee a droite (ou en bas) pour les libelles de la derniere colonne }
  if FOrientation = coHorizontal then
  begin
    Mw := 0;
    for K := 0 to N - 1 do
      if FActive[K] and (Length(Kids(K)) = 0) and (FSub[K] > 0) then
        Mw := Max(Mw, Single(FRenderer.TextWidth(ItemsCollection.Items[K].DisplayName, Font)));
    RightMargin := Min(Double(Mw + 10), Double(FPlot.Width * 0.3));
    FUStep := (FPlot.Width - RightMargin - FNodeWidth) / Max(FMaxDepth, 1);
  end
  else
  begin
    RightMargin := FRenderer.TextHeight('Ag', Font) + 8;
    FUStep := (FPlot.Height - RightMargin - FNodeWidth) / Max(FMaxDepth, 1);
  end;
end;

function TSankeyTreeCtrl.Pt(AU, AValue: Single): TPointF;
begin
  if FOrientation = coHorizontal then
    Result := PointF(FPlot.Left + AU, FPlot.Top + AValue)
  else
    Result := PointF(FPlot.Left + AValue, FPlot.Top + AU);
end;

function TSankeyTreeCtrl.NodeUsed(AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(FNY)) and FActive[AIndex] and (FSub[AIndex] > 0) and (FScale > 0);
end;

function TSankeyTreeCtrl.NodeRect(AIndex: Integer): TRectF;
var
  A, B: TPointF;
  U: Single;
begin
  U := FDepth[AIndex] * FUStep;
  A := Pt(U, FNY[AIndex]);
  B := Pt(U + FNodeWidth, FNY[AIndex] + FNH[AIndex]);
  Result := RectF(Min(A.X, B.X), Min(A.Y, B.Y), Max(A.X, B.X), Max(A.Y, B.Y));
end;

{ ruban parent -> enfant : ASrcOff = decalage de depart dans l'epaisseur du parent }
procedure TSankeyTreeCtrl.RibbonPoly(AParent, AChild: Integer; ASrcOff: Single;
  out AP: TArray<TPointF>);
var
  U0, U1, Mid, S0, S1, T0, T1: Single;
  K: Integer;
  Tt: Single;
begin
  U0 := FDepth[AParent] * FUStep + FNodeWidth;
  U1 := FDepth[AChild] * FUStep;
  Mid := (U0 + U1) / 2;
  S0 := FNY[AParent] + ASrcOff;
  S1 := S0 + FNH[AChild];
  T0 := FNY[AChild];
  T1 := T0 + FNH[AChild];
  SetLength(AP, 2 * (BandSteps + 1));
  for K := 0 to BandSteps do
  begin
    Tt := K / BandSteps;
    AP[K] := Pt(Cubic(U0, Mid, Mid, U1, Tt), Cubic(S0, S0, T0, T0, Tt));
    AP[2 * BandSteps + 1 - K] := Pt(Cubic(U0, Mid, Mid, U1, Tt), Cubic(S1, S1, T1, T1, Tt));
  end;
end;

{ ---- dessin ---- }

procedure TSankeyTreeCtrl.DrawLabels(ARenderer: TChartRenderer);
var
  I: Integer;
  C: TRectF;
  TH: Integer;
  Txt: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to ItemCount - 1 do
  begin
    if not NodeUsed(I) then Continue;
    C := NodeRect(I);
    Txt := Items[I].DisplayName;
    if FOrientation = coHorizontal then
    begin
      if C.Height < TH - 2 then Continue;
      ARenderer.LabelText(C.Right + 4, (C.Top + C.Bottom) / 2 - TH / 2, Txt, Font, Font.Color);
    end
    else
    begin
      if C.Width < ARenderer.TextWidth(Txt, Font) + 4 then Continue;
      ARenderer.LabelText((C.Left + C.Right) / 2 - ARenderer.TextWidth(Txt, Font) / 2, C.Bottom + 3, Txt, Font,
        Font.Color);
    end;
  end;
end;

procedure TSankeyTreeCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, K: Integer;
  Ch: TArray<Integer>;
  Off: Single;
  P: TArray<TPointF>;
  C: TRectF;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  EnsureGeom;
  if FScale <= 0 then Exit;
  { rubans d'abord, blocs ensuite }
  for I := 0 to ItemCount - 1 do
  begin
    if not NodeUsed(I) then Continue;
    Ch := Kids(I);
    Off := 0;
    for K := 0 to High(Ch) do
    begin
      RibbonPoly(I, Ch[K], Off, P);
      ARenderer.Polygon(P, ChartFill(NodeFill(Ch[K]), Round(FFillOpacity * 2.55)), NoStroke);
      Off := Off + FNH[Ch[K]];
    end;
  end;
  for I := 0 to ItemCount - 1 do
  begin
    if not NodeUsed(I) then Continue;
    C := NodeRect(I);
    ARenderer.Rectangle(C.Left, C.Top, C.Width, C.Height, ChartFill(NodeFill(I)),
      ChartStroke(ChartBlend(NodeFill(I), clBlack, 0.3), 1));
  end;
  if ShowItemLabels then DrawLabels(ARenderer);
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

function TSankeyTreeCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := NodeFill(AIndex);
end;

procedure TSankeyTreeCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  C: TRectF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or not NodeUsed(Idx) then Continue;
    C := NodeRect(Idx);
    ARenderer.Rectangle(C.Left - 1, C.Top - 1, C.Width + 2, C.Height + 2, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

{ ---- survol ---- }

function TSankeyTreeCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  C: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureGeom;
  for I := 0 to ItemsCollection.Count - 1 do
  begin
    if not NodeUsed(I) then Continue;
    C := NodeRect(I);
    if (AX >= C.Left - 2) and (AX <= C.Right + 2) and (AY >= C.Top) and (AY <= C.Bottom) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TSankeyTreeCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Items[AIdx].DisplayName;
  if AIdx < Length(FSub) then
  begin
    Result := Result + ' : ' + FormatValue(FSub[AIdx]);
    if FShowPercent and (FTotal > 0) then
      Result := Result + ' (' + FormatFloat('0.#', 100 * FSub[AIdx] / FTotal) + ' %)';
  end;
end;

function TSankeyTreeCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
