{******************************************************************************
 * Dergen.Chart.Line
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
unit Dergen.Chart.Line;

{ TLineCtrl - courbes (line chart) (Delphi 10.2), base sur Dergen.Chart.Series
  StepLabels : etiquettes des etapes (axe des categories) ; Items : series, AddItem puis AddData / SetData
  Smooth        : trace lisse (spline de Catmull-Rom) au lieu de segments droits
  Stepped       : trace en escalier (valeur maintenue jusqu'a l'etape suivante : survie, ECDF) ; prioritaire sur Smooth
  ShowMarkers   : marqueur a chaque point ; MarkerSize : diametre en pixels
  MarkerShape / DistinctMarkers : forme des marqueurs (une forme par serie si DistinctMarkers)
  LineWidth     : epaisseur du trait en pixels
  ZeroBased     : inclut toujours 0 dans l'axe des valeurs (decocher pour les cours, temperatures...)
  Valeur manquante (NaN) : la courbe est interrompue
  ShowItemLabels : valeur ecrite au-dessus de chaque point (si la place le permet)
  Orientation : coVertical (etapes en X) ou coHorizontal (etapes en Y)
  Survol : Idx = serie, Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Series;

type
  TLineCtrl = class(TSeriesChart)
  private
    FSmooth, FStepped, FShowMarkers, FDistinctMarkers, FZeroBased: Boolean;
    FLineWidth, FMarkerSize: Integer;
    FMarkerShape: TChartMarkerShape;
    procedure SetSmooth(AValue: Boolean);
    procedure SetStepped(AValue: Boolean);
    procedure SetShowMarkers(AValue: Boolean);
    procedure SetDistinctMarkers(AValue: Boolean);
    procedure SetZeroBased(AValue: Boolean);
    procedure SetLineWidth(AValue: Integer);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetMarkerShape(AValue: TChartMarkerShape);
    function PointOf(AK, AStep: Integer): TPointF;
    function ShapeOf(AK: Integer): TChartMarkerShape;
    procedure DrawRun(ARenderer: TChartRenderer; AK, AFirst, ALast: Integer);
  protected
    function IncludeZero: Boolean; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Smooth: Boolean read FSmooth write SetSmooth default False;
    property Stepped: Boolean read FStepped write SetStepped default False;
    property ShowMarkers: Boolean read FShowMarkers write SetShowMarkers default True;
    property DistinctMarkers: Boolean read FDistinctMarkers write SetDistinctMarkers default False;
    property ZeroBased: Boolean read FZeroBased write SetZeroBased default True;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 7;
    property MarkerShape: TChartMarkerShape read FMarkerShape write SetMarkerShape default msCircle;
  end;

implementation

constructor TLineCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FShowMarkers := True;
  FZeroBased := True;
  FLineWidth := 2;
  FMarkerSize := 7;
  FMarkerShape := msCircle;
end;

procedure TLineCtrl.SetSmooth(AValue: Boolean);
begin
  FSmooth := AValue;
  Redraw;
end;

procedure TLineCtrl.SetStepped(AValue: Boolean);
begin
  FStepped := AValue;
  Redraw;
end;

procedure TLineCtrl.SetShowMarkers(AValue: Boolean);
begin
  FShowMarkers := AValue;
  Redraw;
end;

procedure TLineCtrl.SetDistinctMarkers(AValue: Boolean);
begin
  FDistinctMarkers := AValue;
  Redraw;
end;

procedure TLineCtrl.SetZeroBased(AValue: Boolean);
begin
  FZeroBased := AValue;
  Redraw;
end;

procedure TLineCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TLineCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 30);
  Redraw;
end;

procedure TLineCtrl.SetMarkerShape(AValue: TChartMarkerShape);
begin
  FMarkerShape := AValue;
  Redraw;
end;

function TLineCtrl.IncludeZero: Boolean;
begin
  Result := FZeroBased;
end;

function TLineCtrl.PointOf(AK, AStep: Integer): TPointF;
begin
  Result := PointAt(CatCenter(AStep), ValuePix(ValueAt(AK, AStep)));
end;

function TLineCtrl.ShapeOf(AK: Integer): TChartMarkerShape;
begin
  if FDistinctMarkers then
    Result := TChartMarkerShape(AK mod (Ord(High(TChartMarkerShape)) + 1))
  else
    Result := FMarkerShape;
end;

{ trace d'une suite continue d'etapes AFirst..ALast (sans valeur manquante) }
procedure TLineCtrl.DrawRun(ARenderer: TChartRenderer; AK, AFirst, ALast: Integer);
var
  S, N: Integer;
  P, Q: TArray<TPointF>;
  Col: TColor;
  C: TPointF;
  TH, TW: Integer;
  Txt: string;
begin
  Col := FItems[AK].Color;
  N := ALast - AFirst + 1;
  SetLength(P, N);
  for S := AFirst to ALast do
    P[S - AFirst] := PointOf(AK, S);
  if N >= 2 then
  begin
    if FStepped then
    begin
      { escalier : la valeur est maintenue jusqu'a l'etape suivante (Kaplan-Meier, ECDF) }
      SetLength(Q, 2 * N - 1);
      for S := 0 to N - 2 do
      begin
        Q[2 * S] := P[S];
        if Orientation = coVertical then
          Q[2 * S + 1] := PointF(P[S + 1].X, P[S].Y)
        else
          Q[2 * S + 1] := PointF(P[S].X, P[S + 1].Y);
      end;
      Q[2 * N - 2] := P[N - 1];
      ARenderer.Polyline(Q, ChartStroke(Col, FLineWidth));
    end
    else if FSmooth then
      ARenderer.Polyline(ChartSpline(P, 8), ChartStroke(Col, FLineWidth))
    else
      ARenderer.Polyline(P, ChartStroke(Col, FLineWidth));
  end;
  TH := ARenderer.TextHeight('Ag', Font);
  for S := AFirst to ALast do
  begin
    C := P[S - AFirst];
    if FShowMarkers or (N = 1) then
      DrawMarker(ARenderer, ShapeOf(AK), C.X, C.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3), 255);
    if ShowItemLabels then
    begin
      Txt := FormatValue(ValueAt(AK, S));
      TW := ARenderer.TextWidth(Txt, Font);
      if Orientation = coVertical then
      begin
        if TW + 4 <= CatBand then
          ARenderer.LabelText(C.X - TW / 2, C.Y - FMarkerSize / 2 - TH - 2, Txt, Font, Font.Color);
      end
      else if TH + 2 <= CatBand then
        ARenderer.LabelText(C.X + FMarkerSize / 2 + 4, C.Y - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TLineCtrl.PaintData(ARenderer: TChartRenderer);
var
  K, S, N, First: Integer;
begin
  N := StepCount;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    First := -1;
    for S := 0 to N - 1 do
      if IsNaN(ValueAt(K, S)) then
      begin
        if First >= 0 then DrawRun(ARenderer, K, First, S - 1);
        First := -1;
      end
      else if First < 0 then
        First := S;
    if First >= 0 then DrawRun(ARenderer, K, First, N - 1);
  end;
end;

procedure TLineCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, S: Integer;
  C, A, B: TPointF;
begin
  if FHoverIdx >= 0 then
  begin
    K := FHoverIdx;
    S := FHoverSub;
  end
  else
  begin
    K := FSelIdx;
    S := FSelSub;
  end;
  if (K < 0) or (K >= FItems.Count) or (S < 0) or (S >= StepCount) then Exit;
  if not FItems[K].Visible or IsNaN(ValueAt(K, S)) then Exit;
  A := PointAt(CatCenter(S), ValuePix(FEffMin));
  B := PointAt(CatCenter(S), ValuePix(FEffMax));
  ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(ColorSelection, 1, 140, cdDash));
  C := PointOf(K, S);
  ARenderer.Ellipse(C.X, C.Y, FMarkerSize / 2 + 3, FMarkerSize / 2 + 3, NoFill, ChartStroke(ColorSelection, 2.5));
end;

{ point le plus proche (rayon 16 px) parmi l'etape visee et ses voisines }
function TLineCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, S, S0, N: Integer;
  A, B, D, Best: Double;
  C: TPointF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  N := StepCount;
  if N = 0 then Exit;
  PointToData(AX, AY, A, B);
  S0 := EnsureRange(Round(A), 0, N - 1);
  Best := Sqr(16.0);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for S := Max(S0 - 1, 0) to Min(S0 + 1, N - 1) do
    begin
      if IsNaN(ValueAt(K, S)) then Continue;
      C := PointOf(K, S);
      D := Sqr(AX - C.X) + Sqr(AY - C.Y);
      if D <= Best then
      begin
        Best := D;
        AIdx := K;
        ASub := S;
        Result := True;
      end;
    end;
  end;
end;

end.
