{******************************************************************************
 * Dergen.Chart.FanChart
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
unit Dergen.Chart.FanChart;

{ TFanChartCtrl - fan chart : prevision avec bandes d'incertitude (Delphi 10.2), base sur Dergen.Chart.Series
  Items : serie 0 = valeur centrale (mediane, prevision) ; puis des PAIRES de series (bas, haut) de bandes de plus en
          plus larges : (1, 2) = bande interieure, (3, 4) = bande suivante... ; une valeur par etape (StepLabels)
          AddItem puis AddData / SetData ; les bandes prennent la couleur de la serie centrale (la legende aussi)
  Smooth         : courbes lissees (spline)
  BandOpacity    : opacite de chaque bande (defaut 60, 0..255) ; les bandes se superposent : le centre est le plus fonce
  LineWidth      : epaisseur de la courbe centrale (defaut 2)
  ShowMarkers    : marqueur sur chaque point de la courbe centrale
  Orientation    : coVertical (defaut, temps en X) ou coHorizontal
  Survol : Idx = 0 (serie centrale), Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Series;

type
  TFanChartCtrl = class(TSeriesChart)
  private
    FSmooth, FShowMarkers: Boolean;
    FBandOpacity, FLineWidth: Integer;
    procedure SetSmooth(AValue: Boolean);
    procedure SetShowMarkers(AValue: Boolean);
    procedure SetBandOpacity(AValue: Integer);
    procedure SetLineWidth(AValue: Integer);
    function BandCount: Integer;
    function CenterColor: TColor;
    function StepPoint(AK, AStep: Integer): TPointF;
    function StepsOf(AK: Integer): TArray<Integer>;
    procedure DrawBand(ARenderer: TChartRenderer; ABand: Integer);
  protected
    function IncludeZero: Boolean; override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Smooth: Boolean read FSmooth write SetSmooth default True;
    property BandOpacity: Integer read FBandOpacity write SetBandOpacity default 60;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property ShowMarkers: Boolean read FShowMarkers write SetShowMarkers default False;
  end;

implementation

constructor TFanChartCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSmooth := True;
  FBandOpacity := 60;
  FLineWidth := 2;
end;

procedure TFanChartCtrl.SetSmooth(AValue: Boolean);
begin
  FSmooth := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TFanChartCtrl.SetShowMarkers(AValue: Boolean);
begin
  FShowMarkers := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TFanChartCtrl.SetBandOpacity(AValue: Integer);
begin
  FBandOpacity := EnsureRange(AValue, 0, 255);
  FStaticDirty := True;
  Redraw;
end;

procedure TFanChartCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 10);
  FStaticDirty := True;
  Redraw;
end;

function TFanChartCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

function TFanChartCtrl.BandCount: Integer;
begin
  Result := (FItems.Count - 1) div 2;
end;

function TFanChartCtrl.CenterColor: TColor;
begin
  if FItems.Count > 0 then Result := FItems[0].Color else Result := clGray;
end;

function TFanChartCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := CenterColor;
end;

function TFanChartCtrl.StepPoint(AK, AStep: Integer): TPointF;
begin
  Result := PointAt(CatCenter(AStep), ValuePix(ValueAt(AK, AStep)));
end;

{ etapes ou la serie AK a une valeur }
function TFanChartCtrl.StepsOf(AK: Integer): TArray<Integer>;
var
  S, N: Integer;
begin
  SetLength(Result, StepCount);
  N := 0;
  for S := 0 to StepCount - 1 do
    if not IsNaN(ValueAt(AK, S)) then
    begin
      Result[N] := S;
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ bande B (1 = interieure) : polygone haut puis bas inverse }
procedure TFanChartCtrl.DrawBand(ARenderer: TChartRenderer; ABand: Integer);
var
  S, N, I, KL, KU: Integer;
  Up, Lo: TArray<TPointF>;
  P: TArray<TPointF>;
begin
  KL := 2 * ABand - 1;
  KU := 2 * ABand;
  N := 0;
  SetLength(Up, StepCount);
  SetLength(Lo, StepCount);
  for S := 0 to StepCount - 1 do
    if not IsNaN(ValueAt(KL, S)) and not IsNaN(ValueAt(KU, S)) then
    begin
      Lo[N] := StepPoint(KL, S);
      Up[N] := StepPoint(KU, S);
      Inc(N);
    end;
  if N < 2 then Exit;
  SetLength(Up, N);
  SetLength(Lo, N);
  if FSmooth then
  begin
    Up := ChartSpline(Up, 8);
    Lo := ChartSpline(Lo, 8);
    N := Length(Up);
  end;
  SetLength(P, 2 * N);
  for I := 0 to N - 1 do
  begin
    P[I] := Up[I];
    P[2 * N - 1 - I] := Lo[I];
  end;
  ARenderer.Polygon(P, ChartFill(CenterColor, FBandOpacity), NoStroke);
end;

procedure TFanChartCtrl.PaintData(ARenderer: TChartRenderer);
var
  B, I: Integer;
  St: TArray<Integer>;
  P, Q: TArray<TPointF>;
  Col: TColor;
begin
  if FItems.Count = 0 then Exit;
  for B := BandCount downto 1 do
    if FItems[2 * B - 1].Visible and FItems[2 * B].Visible then DrawBand(ARenderer, B);
  if not FItems[0].Visible then Exit;
  Col := CenterColor;
  St := StepsOf(0);
  if Length(St) = 0 then Exit;
  SetLength(P, Length(St));
  for I := 0 to High(St) do
    P[I] := StepPoint(0, St[I]);
  if FSmooth then Q := ChartSpline(P, 8) else Q := P;
  if Length(Q) >= 2 then ARenderer.Polyline(Q, ChartStroke(Col, FLineWidth));
  if FShowMarkers then
    for I := 0 to High(P) do
      DrawMarker(ARenderer, msCircle, P[I].X, P[I].Y, FLineWidth * 3 + 2, Col, ChartBlend(Col, clBlack, 0.3));
end;

procedure TFanChartCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, S: Integer;
  A, B, C: TPointF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then S := FSelSub else S := FHoverSub;
    if (S < 0) or (S >= StepCount) or IsNaN(ValueAt(0, S)) then Continue;
    A := PointAt(CatCenter(S), ValuePix(FEffMin));
    B := PointAt(CatCenter(S), ValuePix(FEffMax));
    ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(ColorSelection, 1.5, 255, cdDash));
    C := StepPoint(0, S);
    DrawMarker(ARenderer, msCircle, C.X, C.Y, 9, CenterColor, ColorSelection);
  end;
end;

function TFanChartCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  A, B: Double;
  S: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (StepCount = 0) or (FItems.Count = 0) then Exit;
  PointToData(AX, AY, A, B);
  S := Round(A);
  if (S < 0) or (S >= StepCount) or IsNaN(ValueAt(0, S)) then Exit;
  AIdx := 0;
  ASub := S;
  Result := True;
end;

function TFanChartCtrl.HoverText(AIdx, ASub: Integer): string;
var
  B: Integer;
begin
  Result := CategoryLabel(ASub) + ' : ' + FormatValue(ValueAt(0, ASub));
  for B := 1 to BandCount do
    if not IsNaN(ValueAt(2 * B - 1, ASub)) and not IsNaN(ValueAt(2 * B, ASub)) then
      Result := Result + ' ; ' + FItems[2 * B].DisplayName + ' / ' + FItems[2 * B - 1].DisplayName + ' : ' +
        FormatValue(ValueAt(2 * B - 1, ASub)) + ' - ' + FormatValue(ValueAt(2 * B, ASub));
end;

end.
