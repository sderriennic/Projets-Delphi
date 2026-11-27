{******************************************************************************
 * Dergen.Chart.Area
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
unit Dergen.Chart.Area;

{ TAreaCtrl - aires (area chart) (Delphi 10.2), base sur Dergen.Chart.Series
  StepLabels : etiquettes des etapes ; Items : series, AddItem puis AddData / SetData
  AreaMode   : amOverlay (aires superposees, transparentes), amStacked (empilees), amPercent (100 %)
  FillOpacity : transparence de l'aire en % (defaut 55 ; 85 conseille en amStacked)
  Smooth     : contour lisse (spline) ; LineWidth : epaisseur du contour
  ShowMarkers / MarkerSize : marqueur a chaque point (defaut : non)
  ZeroBased  : inclut 0 dans l'axe des valeurs (toujours vrai en amStacked / amPercent)
  Valeur manquante (NaN) : traitee comme 0 en empile, interrompt l'aire en superpose
  Orientation : coVertical (etapes en X) ou coHorizontal (etapes en Y)
  Survol : Idx = serie, Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Series;

type
  TAreaMode = (amOverlay, amStacked, amPercent);

  TAreaCtrl = class(TSeriesChart)
  private
    FAreaMode: TAreaMode;
    FSmooth, FShowMarkers, FZeroBased: Boolean;
    FFillOpacity, FLineWidth, FMarkerSize: Integer;
    procedure SetAreaMode(AValue: TAreaMode);
    procedure SetSmooth(AValue: Boolean);
    procedure SetShowMarkers(AValue: Boolean);
    procedure SetZeroBased(AValue: Boolean);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetLineWidth(AValue: Integer);
    procedure SetMarkerSize(AValue: Integer);
    function Stacked: Boolean;
    function StackTotal(AStep: Integer): Double;
    function PrevVisible(AK: Integer): Integer;
    function StackTop(AK, AStep: Integer): Double;
    function StackBottom(AK, AStep: Integer): Double;
    function EdgePoints(AK, AFirst, ALast: Integer; ATop: Boolean): TArray<TPointF>;
    procedure DrawArea(ARenderer: TChartRenderer; AK, AFirst, ALast: Integer);
  protected
    function IncludeZero: Boolean; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function CatBand: Single; override;
    function CatCenter(AIndex: Double): Single; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property AreaMode: TAreaMode read FAreaMode write SetAreaMode default amOverlay;
    property Smooth: Boolean read FSmooth write SetSmooth default False;
    property ShowMarkers: Boolean read FShowMarkers write SetShowMarkers default False;
    property ZeroBased: Boolean read FZeroBased write SetZeroBased default True;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 55;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 6;
  end;

implementation

constructor TAreaCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FZeroBased := True;
  FFillOpacity := 55;
  FLineWidth := 2;
  FMarkerSize := 6;
end;

procedure TAreaCtrl.SetAreaMode(AValue: TAreaMode);
begin
  FAreaMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TAreaCtrl.SetSmooth(AValue: Boolean);
begin
  FSmooth := AValue;
  Redraw;
end;

procedure TAreaCtrl.SetShowMarkers(AValue: Boolean);
begin
  FShowMarkers := AValue;
  Redraw;
end;

procedure TAreaCtrl.SetZeroBased(AValue: Boolean);
begin
  FZeroBased := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TAreaCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TAreaCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TAreaCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 30);
  Redraw;
end;

function TAreaCtrl.Stacked: Boolean;
begin
  Result := FAreaMode <> amOverlay;
end;

function TAreaCtrl.IncludeZero: Boolean;
begin
  Result := FZeroBased or Stacked;
end;

function TAreaCtrl.StackTotal(AStep: Integer): Double;
var
  K: Integer;
begin
  Result := 0;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible then Result := Result + Max(Nz(K, AStep), 0);
end;

function TAreaCtrl.PrevVisible(AK: Integer): Integer;
begin
  Result := AK - 1;
  while (Result >= 0) and not FItems[Result].Visible do
    Dec(Result);
end;

{ bord haut de la serie K a l'etape S (valeur cumulee en mode empile ; negatifs ignores) }
function TAreaCtrl.StackTop(AK, AStep: Integer): Double;
var
  I: Integer;
  Tot: Double;
begin
  if not Stacked then
  begin
    Result := ValueAt(AK, AStep);
    Exit;
  end;
  Result := 0;
  for I := 0 to AK do
    if FItems[I].Visible then Result := Result + Max(Nz(I, AStep), 0);
  if FAreaMode = amPercent then
  begin
    Tot := StackTotal(AStep);
    if Tot > 0 then Result := Result / Tot * 100 else Result := 0;
  end;
end;

function TAreaCtrl.StackBottom(AK, AStep: Integer): Double;
var
  P: Integer;
begin
  if Stacked then
  begin
    P := PrevVisible(AK);
    if P >= 0 then Result := StackTop(P, AStep) else Result := 0;
  end
  else
    Result := Min(Max(0, FEffMin), FEffMax);
end;

procedure TAreaCtrl.DataRange(out AMin, AMax: Double);
var
  K, S: Integer;
begin
  case FAreaMode of
    amPercent:
      begin
        AMin := 0;
        AMax := 100;
      end;
    amStacked:
      begin
        AMin := 0;
        AMax := 1;
        for S := 0 to StepCount - 1 do
          for K := 0 to FItems.Count - 1 do
            if FItems[K].Visible then AMax := Max(AMax, StackTop(K, S));
      end;
  else
    ValueExtent(AMin, AMax);
  end;
end;

{ points ecran du bord haut (ATop) ou bas des etapes AFirst..ALast, spline si Smooth }
function TAreaCtrl.EdgePoints(AK, AFirst, ALast: Integer; ATop: Boolean): TArray<TPointF>;
var
  S: Integer;
  P: TArray<TPointF>;
  V: Double;
begin
  SetLength(P, ALast - AFirst + 1);
  for S := AFirst to ALast do
  begin
    if ATop then V := StackTop(AK, S) else V := StackBottom(AK, S);
    P[S - AFirst] := PointAt(CatCenter(S), ValuePix(V));
  end;
  if FSmooth then Result := ChartSpline(P, 8) else Result := P;
end;

procedure TAreaCtrl.DrawArea(ARenderer: TChartRenderer; AK, AFirst, ALast: Integer);
var
  T, B, Poly: TArray<TPointF>;
  I, N: Integer;
  Col: TColor;
  C: TPointF;
begin
  Col := FItems[AK].Color;
  T := EdgePoints(AK, AFirst, ALast, True);
  B := EdgePoints(AK, AFirst, ALast, False);
  N := Length(T);
  if N = 0 then Exit;
  SetLength(Poly, N + Length(B));
  for I := 0 to N - 1 do
    Poly[I] := T[I];
  for I := 0 to High(B) do
    Poly[N + I] := B[High(B) - I];
  if N >= 2 then
  begin
    ARenderer.Polygon(Poly, ChartFill(Col, Round(FFillOpacity * 2.55)), NoStroke);
    ARenderer.Polyline(T, ChartStroke(Col, FLineWidth));
  end;
  if FShowMarkers or (N = 1) then
    for I := AFirst to ALast do
    begin
      C := PointAt(CatCenter(I), ValuePix(StackTop(AK, I)));
      DrawMarker(ARenderer, msCircle, C.X, C.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3), 255);
    end;
end;

{ aire collee aux deux bords : la premiere etape est sur l'axe des valeurs, la derniere au bord oppose }
function TAreaCtrl.CatBand: Single;
begin
  if StepCount > 1 then Result := CatLength / (StepCount - 1) else Result := inherited CatBand;
end;

function TAreaCtrl.CatCenter(AIndex: Double): Single;
begin
  if StepCount > 1 then Result := CatStart + AIndex * CatBand else Result := inherited CatCenter(AIndex);
end;

procedure TAreaCtrl.PaintData(ARenderer: TChartRenderer);
var
  K, S, N, First: Integer;
begin
  N := StepCount;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    if Stacked then
    begin
      if N > 0 then DrawArea(ARenderer, K, 0, N - 1);
      Continue;
    end;
    First := -1;
    for S := 0 to N - 1 do
      if IsNaN(ValueAt(K, S)) then
      begin
        if First >= 0 then DrawArea(ARenderer, K, First, S - 1);
        First := -1;
      end
      else if First < 0 then
        First := S;
    if First >= 0 then DrawArea(ARenderer, K, First, N - 1);
  end;
end;

procedure TAreaCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, S: Integer;
  A, B, C: TPointF;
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
  A := PointAt(CatCenter(S), ValuePix(StackBottom(K, S)));
  B := PointAt(CatCenter(S), ValuePix(StackTop(K, S)));
  ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(ColorSelection, 2.5));
  C := B;
  ARenderer.Ellipse(C.X, C.Y, 5, 5, NoFill, ChartStroke(ColorSelection, 2.5));
end;

function TAreaCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, S: Integer;
  A, B, Lo, Hi: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if StepCount = 0 then Exit;
  PointToData(AX, AY, A, B);
  S := Round(A);
  if (S < 0) or (S >= StepCount) then Exit;
  for K := FItems.Count - 1 downto 0 do
  begin
    if not FItems[K].Visible or IsNaN(ValueAt(K, S)) then Continue;
    Lo := Min(StackBottom(K, S), StackTop(K, S));
    Hi := Max(StackBottom(K, S), StackTop(K, S));
    if (B >= Lo) and (B <= Hi) then
    begin
      AIdx := K;
      ASub := S;
      Result := True;
      Exit;
    end;
  end;
end;

end.
