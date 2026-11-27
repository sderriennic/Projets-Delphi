{******************************************************************************
 * Dergen.Chart.Sunburst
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
unit Dergen.Chart.Sunburst;

{ TSunburstCtrl - sunburst (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : noeuds (ParentIndex = -1 pour une racine, Value pour les feuilles)
  Un anneau par niveau, l'angle d'un noeud est proportionnel a la somme de ses feuilles }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TSunburstLabelOrientation = (soRadial, soHorizontal);
  { sens des libelles radiaux :
      sdOutward  : debut du texte au centre, fin vers le bord exterieur (moitie gauche comme moitie droite)
      sdReadable : jamais a l'envers (moitie droite : centre -> bord ; moitie gauche : bord -> centre)
      sdInward   : fin du texte au centre }
  TSunburstLabelDirection = (sdOutward, sdReadable, sdInward);

  TSunburstCtrl = class(TTreeChart)
  private
    FInnerRadius, FDepthLimit, FSectorGap, FFillOpacity: Integer;
    FColorMode: TTreeColorMode;
    FShadeByDepth, FShowPercent: Boolean;
    FLabelOrientation: TSunburstLabelOrientation;
    FLabelDirection: TSunburstLabelDirection;
    FF0, FF1: TArray<Double>;
    FTotal: Double;
    procedure SetInnerRadius(AValue: Integer);
    procedure SetDepthLimit(AValue: Integer);
    procedure SetSectorGap(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetLabelOrientation(AValue: TSunburstLabelOrientation);
    procedure SetLabelDirection(AValue: TSunburstLabelDirection);
    procedure SetShadeByDepth(AValue: Boolean);
    procedure SetShowPercent(AValue: Boolean);
    procedure Subdivide(AParent: Integer; A0, A1: Double);
    function DepthRings: Integer;
    function RingInner: Single;
    function RingThickness: Single;
    function SegmentVisible(AIndex: Integer): Boolean;
    function SegmentPoly(AIndex: Integer): TArray<TPointF>;
    function SegmentColor(AIndex: Integer): TColor;
    procedure DrawLabels(ARenderer: TChartRenderer);
  protected
    procedure TreeChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
    function LegendSwatch(AIndex: Integer): TColor; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property InnerRadius: Integer read FInnerRadius write SetInnerRadius default 20;
    property DepthLimit: Integer read FDepthLimit write SetDepthLimit default 0;
    property SectorGap: Integer read FSectorGap write SetSectorGap default 1;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 90;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
    { texte radial : True = moitie droite du diagramme, fin (droite) du texte vers le centre ;
      moitie gauche, fin du texte vers l'exterieur. False = disposition inverse }
    property LabelDirection: TSunburstLabelDirection read FLabelDirection write SetLabelDirection default sdReadable;
    property LabelOrientation: TSunburstLabelOrientation read FLabelOrientation write SetLabelOrientation
      default soRadial;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent default False;
    property AngleStart;
    property AngleSpan;
    property AngleDirection;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


constructor TSunburstCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FInnerRadius := 20;
  FSectorGap := 1;
  FFillOpacity := 90;
  FColorMode := tcInherit;
  FShadeByDepth := True;
  FLabelOrientation := soRadial;
  FLabelDirection := sdReadable;
end;

procedure TSunburstCtrl.SetInnerRadius(AValue: Integer);
begin
  FInnerRadius := EnsureRange(AValue, 0, 80);
  Redraw;
end;

procedure TSunburstCtrl.SetDepthLimit(AValue: Integer);
begin
  FDepthLimit := EnsureRange(AValue, 0, 32);
  Redraw;
end;

procedure TSunburstCtrl.SetSectorGap(AValue: Integer);
begin
  FSectorGap := EnsureRange(AValue, 0, 8);
  Redraw;
end;

procedure TSunburstCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TSunburstCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TSunburstCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

procedure TSunburstCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  Redraw;
end;

{ ---- disposition ---- }

procedure TSunburstCtrl.Subdivide(AParent: Integer; A0, A1: Double);
var
  K, C: Integer;
  Tot, Cur, W: Double;
  Ch: TArray<Integer>;
begin
  Ch := FChildren[AParent];
  Tot := 0;
  for K := 0 to High(Ch) do
    Tot := Tot + FSub[Ch[K]];
  Cur := A0;
  for K := 0 to High(Ch) do
  begin
    C := Ch[K];
    if Tot > 0 then W := (A1 - A0) * FSub[C] / Tot else W := 0;
    FF0[C] := Cur;
    FF1[C] := Cur + W;
    Subdivide(C, Cur, Cur + W);
    Cur := Cur + W;
  end;
end;

procedure TSunburstCtrl.TreeChanged;
var
  N, K: Integer;
begin
  N := ItemsCollection.Count;
  SetLength(FF0, N);
  SetLength(FF1, N);
  for K := 0 to N - 1 do
  begin
    FF0[K] := 0;
    FF1[K] := 0;
  end;
  FTotal := 0;
  for K := 0 to High(FChildren[N]) do
    FTotal := FTotal + FSub[FChildren[N][K]];
  Subdivide(N, 0, 1);
end;

function TSunburstCtrl.DepthRings: Integer;
begin
  if (FDepthLimit > 0) and (FDepthLimit - 1 < FMaxDepth) then
    Result := FDepthLimit
  else
    Result := FMaxDepth + 1;
end;

function TSunburstCtrl.RingInner: Single;
begin
  Result := FR * FInnerRadius / 100;
end;

function TSunburstCtrl.RingThickness: Single;
begin
  Result := (FR - RingInner) / Max(DepthRings, 1);
end;

function TSunburstCtrl.SegmentVisible(AIndex: Integer): Boolean;
begin
  Result := FActive[AIndex] and (FDepth[AIndex] < DepthRings) and (FF1[AIndex] > FF0[AIndex]);
end;

function TSunburstCtrl.SegmentPoly(AIndex: Integer): TArray<TPointF>;
var
  A0, A1, SA: Double;
  R0, R1: Single;
  Steps, K: Integer;
begin
  A0 := FF0[AIndex] * AngleSpan;
  A1 := FF1[AIndex] * AngleSpan;
  R0 := RingInner + RingThickness * FDepth[AIndex];
  R1 := R0 + RingThickness;
  Steps := Max(2, Ceil((A1 - A0) / 3));
  SetLength(Result, 2 * (Steps + 1));
  for K := 0 to Steps do
  begin
    SA := ScreenAngle(A0 + (A1 - A0) * K / Steps);
    Result[K].X := PolarX(SA, R1);
    Result[K].Y := PolarY(SA, R1);
    Result[2 * Steps + 1 - K].X := PolarX(SA, R0);
    Result[2 * Steps + 1 - K].Y := PolarY(SA, R0);
  end;
end;

function TSunburstCtrl.SegmentColor(AIndex: Integer): TColor;
begin
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

{ la legende reprend la couleur reellement dessinee }
function TSunburstCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := SegmentColor(AIndex);
end;

{ ---- dessin ---- }

procedure TSunburstCtrl.SetLabelDirection(AValue: TSunburstLabelDirection);
begin
  FLabelDirection := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSunburstCtrl.SetLabelOrientation(AValue: TSunburstLabelOrientation);
begin
  FLabelOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSunburstCtrl.DrawLabels(ARenderer: TChartRenderer);
var
  I, TH, TW: Integer;
  A, Ext, ArcLen, AvW, AvH, SinA, CosA, Rot: Double;
  Radial: Boolean;
  R0, R1, Rm: Single;
  Col: TColor;
  Lum: Integer;
  Txt: string;
  TC: TColor;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to Items.Count - 1 do
  begin
    if not SegmentVisible(I) then Continue;
    Txt := Items[I].DisplayName;
    TW := ARenderer.TextWidth(Txt, Font);
    R0 := RingInner + RingThickness * FDepth[I];
    R1 := R0 + RingThickness;
    Rm := (R0 + R1) / 2;
    Ext := (FF1[I] - FF0[I]) * AngleSpan;
    A := ScreenAngle((FF0[I] + FF1[I]) / 2 * AngleSpan);
    ArcLen := Rm * DegToRad(Ext);
    SinA := Abs(Sin(DegToRad(A)));
    CosA := Abs(Cos(DegToRad(A)));
    AvW := CosA * ArcLen + SinA * (R1 - R0);
    AvH := SinA * ArcLen + CosA * (R1 - R0);
    Radial := (FLabelOrientation = soRadial) and (Ext < 300) and
      (TW + 8 <= R1 - R0) and
      { le secteur se resserre vers le centre : la largeur utile est celle du bout interieur du texte
        (distance du bord radial a l'axe, a Rm - TW/2), avec 3 px de marge de chaque cote }
      ((Rm - TW / 2) * Sin(DegToRad(Ext / 2)) >= TH / 2 + 3);
    { mode radial : un libelle qui ne tient pas le long du rayon est omis (le survol l'indique) }
    if FLabelOrientation = soRadial then
    begin
      if not Radial then Continue;
    end
    else if (AvW < TW + 6) or (AvH < TH + 4) then Continue;
    Col := ColorToRGB(SegmentColor(I));
    Lum := ((Col and $FF) * 299 + ((Col shr 8) and $FF) * 587 + ((Col shr 16) and $FF) * 114) div 1000;
    if Lum > 150 then TC := clBlack else TC := clWhite;
    if Radial then
    begin
      { texte le long du rayon. A est un cap (0 = haut, sens horaire) : la direction du rayon a l'ecran
        est A - 90, soit un texte lu du centre vers l'exterieur (sdOutward) ; sdReadable le retourne
        de 180 degres dans la moitie gauche ; sdInward dans les deux moities }
      Rot := A - 90;
      case FLabelDirection of
        sdOutward: ;
        sdReadable: if Sin(DegToRad(A)) < -0.0001 then Rot := Rot + 180;
        sdInward: Rot := Rot + 180;
      end;
      ARenderer.TextRotated(PolarX(A, Rm), PolarY(A, Rm), Txt, Font, TC, Rot);
    end
    else
      ARenderer.Text(PolarX(A, Rm) - TW / 2, PolarY(A, Rm) - TH / 2, Txt, Font, TC);
  end;
end;

procedure TSunburstCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I: Integer;
  Poly: TArray<TPointF>;
  Edge: TChartStroke;
begin
  inherited PaintStatic(ARenderer);
  if FSectorGap > 0 then Edge := ChartStroke(Color, FSectorGap) else Edge := NoStroke;
  for I := 0 to Items.Count - 1 do
  begin
    if not SegmentVisible(I) then Continue;
    Poly := SegmentPoly(I);
    ARenderer.Polygon(Poly, ChartFill(SegmentColor(I), Round(FFillOpacity * 2.55)), Edge);
  end;
  if ShowItemLabels then DrawLabels(ARenderer);
end;

procedure TSunburstCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= Length(FActive)) or not SegmentVisible(Idx) then Continue;
    ARenderer.Polygon(SegmentPoly(Idx), NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

{ ---- survol ---- }

function TSunburstCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, D: Integer;
  R, Frac: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureTree;
  if Length(FF0) <> Items.Count then Exit;
  R := RadiusAt(AX, AY);
  if (R < RingInner) or (R > FR) then Exit;
  Frac := DataAngleAt(AX, AY);
  if Frac > AngleSpan then Exit;
  Frac := Frac / AngleSpan;
  D := EnsureRange(Floor((R - RingInner) / RingThickness), 0, DepthRings - 1);
  for I := 0 to Items.Count - 1 do
    if SegmentVisible(I) and (FDepth[I] = D) and (Frac >= FF0[I]) and (Frac < FF1[I]) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
end;

function TSunburstCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Items[AIdx].DisplayName;
  if AIdx < Length(FSub) then
  begin
    Result := Result + ' : ' + FormatValue(FSub[AIdx]);
    if FShowPercent and (FTotal > 0) then
      Result := Result + ' (' + FormatFloat('0.#', 100 * FSub[AIdx] / FTotal) + ' %)';
  end;
end;

end.
