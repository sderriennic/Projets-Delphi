{******************************************************************************
 * Dergen.Chart.Dendrogram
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
unit Dergen.Chart.Dendrogram;

{ TDendrogramCtrl - dendrogramme radial (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : noeuds (ParentIndex = -1 pour une racine, Value utile pour les feuilles)
  Alimentation : AddItem(AParentIndex, AValue, ACaption, AColor) ou collection Items
  Les feuilles sont reparties sur AngleSpan, la profondeur determine le rayon }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TDendrogramLinkStyle = (dlElbow, dlCurve, dlStraight);

  TDendrogramCtrl = class(TTreeChart)
  private
    FLinkStyle: TDendrogramLinkStyle;
    FLinkWidth, FNodeSize: Integer;
    FShowNodes, FShadeByDepth: Boolean;
    FColorMode: TTreeColorMode;
    FFrac: TArray<Double>;
    FOff, FLeafCount: Integer;
    procedure SetLinkStyle(AValue: TDendrogramLinkStyle);
    procedure SetLinkWidth(AValue: Integer);
    procedure SetNodeSize(AValue: Integer);
    procedure SetShowNodes(AValue: Boolean);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetShadeByDepth(AValue: Boolean);
    function NodeFill(AIndex: Integer): TColor;
    function PlaceNode(AIndex: Integer; var ANextLeaf: Integer): Double;
    function NodeRadius(AIndex: Integer): Single;
    procedure NodePos(AIndex: Integer; out AX, AY: Single);
    procedure DrawLink(ARenderer: TChartRenderer; const AStroke: TChartStroke; AIndex: Integer);
    procedure DrawLeafLabels(ARenderer: TChartRenderer);
  protected
    function LabelMargin: Integer; override;
    procedure TreeChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property LinkStyle: TDendrogramLinkStyle read FLinkStyle write SetLinkStyle default dlElbow;
    property LinkWidth: Integer read FLinkWidth write SetLinkWidth default 2;
    property LinkOpacity default 80;
    property NodeSize: Integer read FNodeSize write SetNodeSize default 5;
    { alias harmonise (voir Alluvial, Sankey) }
    property NodeWidth: Integer read FNodeSize write SetNodeSize stored False;
    property ShowNodes: Boolean read FShowNodes write SetShowNodes default True;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    { en mode tcInherit : les sous-elements prennent une nuance de la couleur de leur groupe }
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
    property AngleStart;
    property AngleSpan;
    property AngleDirection;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


constructor TDendrogramCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLinkStyle := dlElbow;
  FLinkWidth := 2;
  FLinkOpacity := 80;
  FNodeSize := 5;
  FShowNodes := True;
  FColorMode := tcInherit;
  FShadeByDepth := True;
  FLeafCount := 1;
end;

procedure TDendrogramCtrl.SetLinkStyle(AValue: TDendrogramLinkStyle);
begin
  FLinkStyle := AValue;
  Redraw;
end;

procedure TDendrogramCtrl.SetLinkWidth(AValue: Integer);
begin
  FLinkWidth := EnsureRange(AValue, 1, 8);
  Redraw;
end;

procedure TDendrogramCtrl.SetNodeSize(AValue: Integer);
begin
  FNodeSize := EnsureRange(AValue, 2, 20);
  Redraw;
end;

procedure TDendrogramCtrl.SetShowNodes(AValue: Boolean);
begin
  FShowNodes := AValue;
  Redraw;
end;

procedure TDendrogramCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TDendrogramCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

function TDendrogramCtrl.NodeFill(AIndex: Integer): TColor;
begin
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

{ ---- disposition ---- }

function TDendrogramCtrl.PlaceNode(AIndex: Integer; var ANextLeaf: Integer): Double;
var
  K: Integer;
  Sum: Double;
  Ch: TArray<Integer>;
begin
  Ch := FChildren[AIndex];
  if Length(Ch) = 0 then
  begin
    Result := (ANextLeaf + 0.5) / FLeafCount;
    Inc(ANextLeaf);
  end
  else
  begin
    Sum := 0;
    for K := 0 to High(Ch) do
      Sum := Sum + PlaceNode(Ch[K], ANextLeaf);
    Result := Sum / Length(Ch);
  end;
  FFrac[AIndex] := Result;
end;

procedure TDendrogramCtrl.TreeChanged;
var
  N, I, K, NextLeaf: Integer;
begin
  N := ItemsCollection.Count;
  SetLength(FFrac, N);
  FLeafCount := 0;
  for I := 0 to N - 1 do
    if FActive[I] and (Length(FChildren[I]) = 0) then Inc(FLeafCount);
  if FLeafCount < 1 then FLeafCount := 1;
  if Length(FChildren[N]) = 1 then FOff := 0 else FOff := 1;
  NextLeaf := 0;
  for K := 0 to High(FChildren[N]) do
    PlaceNode(FChildren[N][K], NextLeaf);
end;

function TDendrogramCtrl.NodeRadius(AIndex: Integer): Single;
begin
  Result := FR * (FDepth[AIndex] + FOff) / Max(FMaxDepth + FOff, 1);
end;

procedure TDendrogramCtrl.NodePos(AIndex: Integer; out AX, AY: Single);
var
  A: Double;
  R: Single;
begin
  A := ScreenAngle(FFrac[AIndex] * AngleSpan);
  R := NodeRadius(AIndex);
  AX := PolarX(A, R);
  AY := PolarY(A, R);
end;

function TDendrogramCtrl.LabelMargin: Integer;
var
  I, W: Integer;
begin
  Result := 0;
  if not ShowItemLabels then Exit;
  W := 0;
  for I := 0 to Items.Count - 1 do
    if Items[I].Visible then
      W := Max(W, FRenderer.TextWidth(Items[I].DisplayName, Font));
  Result := Min(W + FNodeSize + 8, Min(ClientWidth, ClientHeight) div 4);
end;

{ ---- dessin ---- }

procedure TDendrogramCtrl.DrawLink(ARenderer: TChartRenderer; const AStroke: TChartStroke; AIndex: Integer);
var
  P: Integer;
  AP, AC: Double;
  RP, RC, RM: Single;
begin
  P := FParent[AIndex];
  if (P < 0) and (FOff = 0) then Exit;
  AC := ScreenAngle(FFrac[AIndex] * AngleSpan);
  RC := NodeRadius(AIndex);
  if P >= 0 then
  begin
    AP := ScreenAngle(FFrac[P] * AngleSpan);
    RP := NodeRadius(P);
  end
  else
  begin
    AP := AC;
    RP := 0;
  end;
  case FLinkStyle of
    dlStraight:
      ARenderer.Line(PolarX(AP, RP), PolarY(AP, RP), PolarX(AC, RC), PolarY(AC, RC), AStroke);
    dlCurve:
      begin
        RM := (RP + RC) / 2;
        ARenderer.Bezier(PolarX(AP, RP), PolarY(AP, RP), PolarX(AP, RM), PolarY(AP, RM),
          PolarX(AC, RM), PolarY(AC, RM), PolarX(AC, RC), PolarY(AC, RC), AStroke);
      end;
  else
    begin
      if (RP >= 1) and (Abs(AC - AP) > 0.01) then
        ARenderer.Arc(FCx, FCy, RP, AP - 90, AC - AP, AStroke);
      ARenderer.Line(PolarX(AC, RP), PolarY(AC, RP), PolarX(AC, RC), PolarY(AC, RC), AStroke);
    end;
  end;
end;

procedure TDendrogramCtrl.DrawLeafLabels(ARenderer: TChartRenderer);
var
  I, TH, TW: Integer;
  A, SinA, CosA: Double;
  RR, X, Y, L: Single;
  Txt: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  if FR * DegToRad(AngleSpan) / FLeafCount < TH * 0.8 then Exit;
  for I := 0 to Items.Count - 1 do
  begin
    if not (FActive[I] and (Length(FChildren[I]) = 0)) then Continue;
    A := ScreenAngle(FFrac[I] * AngleSpan);
    RR := NodeRadius(I) + FNodeSize + 4;
    X := PolarX(A, RR);
    Y := PolarY(A, RR);
    Txt := Items[I].DisplayName;
    TW := ARenderer.TextWidth(Txt, Font);
    SinA := Sin(DegToRad(A));
    CosA := Cos(DegToRad(A));
    if SinA >= 0.15 then L := X
    else if SinA <= -0.15 then L := X - TW
    else L := X - TW / 2;
    ARenderer.LabelText(L, Y - TH / 2 - CosA * TH / 2, Txt, Font, Font.Color);
  end;
end;

procedure TDendrogramCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, D: Integer;
  X, Y, RR, S: Single;
  Col: TColor;
begin
  inherited PaintStatic(ARenderer);
  if ShowTicks then
    for D := 0 to FMaxDepth do
    begin
      RR := FR * (D + FOff) / Max(FMaxDepth + FOff, 1);
      if (RR >= 1) and (RR < FR - 0.5) then
        ARenderer.Ellipse(FCx, FCy, RR, RR, NoFill,
          ChartStroke(ColorGrid, 1, 160, TChartDash(Ord(DashedGrid) * Ord(cdDot))));
    end;
  for I := 0 to Items.Count - 1 do
    if FActive[I] then
      DrawLink(ARenderer, ChartStroke(NodeFill(I), FLinkWidth,
        Round(FLinkOpacity * 2.55)), I);
  if FShowNodes then
    for I := 0 to Items.Count - 1 do
    begin
      if not FActive[I] then Continue;
      NodePos(I, X, Y);
      if Length(FChildren[I]) = 0 then S := FNodeSize else S := FNodeSize * 0.75;
      Col := NodeFill(I);
      ARenderer.Ellipse(X, Y, S / 2, S / 2, ChartFill(Col), ChartStroke(Color, 1));
    end;
  if ShowItemLabels then DrawLeafLabels(ARenderer);
end;

{ la legende reprend la couleur reellement dessinee }
function TDendrogramCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := NodeFill(AIndex);
end;

procedure TDendrogramCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx, P: Integer;
  X, Y, S: Single;
  St: TChartStroke;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= Length(FActive)) or not FActive[Idx] then Continue;
    St := ChartStroke(ColorSelection, FLinkWidth + 1.5);
    P := Idx;
    while P >= 0 do
    begin
      DrawLink(ARenderer, St, P);
      P := FParent[P];
    end;
    NodePos(Idx, X, Y);
    S := FNodeSize + 5;
    ARenderer.Ellipse(X, Y, S / 2, S / 2, NoFill, St);
  end;
end;

{ ---- survol ---- }

function TDendrogramCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  PX, PY: Single;
  D2, Best: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureTree;
  if Length(FFrac) <> Items.Count then Exit;
  Best := Sqr(FNodeSize + 5.0);
  for I := 0 to Items.Count - 1 do
  begin
    if not FActive[I] then Continue;
    NodePos(I, PX, PY);
    D2 := Sqr(AX - PX) + Sqr(AY - PY);
    if D2 <= Best then
    begin
      Best := D2;
      AIdx := I;
      ASub := 0;
      Result := True;
    end;
  end;
end;

function TDendrogramCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Items[AIdx].DisplayName;
  if (AIdx < Length(FSub)) and (FSub[AIdx] > 0) then
    Result := Result + ' : ' + FormatValue(FSub[AIdx]);
end;

end.
