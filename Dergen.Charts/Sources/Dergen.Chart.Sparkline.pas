{******************************************************************************
 * Dergen.Chart.Sparkline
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
unit Dergen.Chart.Sparkline;

{ TSparklineCtrl - mini-courbe sans axes, a placer dans une grille, un tableau ou un texte (Delphi 10.2)
  Base sur Dergen.Chart.Series : Items = series (AddItem puis AddData / SetData), StepLabels = etapes
  Toutes les series visibles partagent la meme echelle ; pas d'axes, de grille ni de legende par defaut
  SparkStyle : ssLine (courbe), ssArea (aire), ssColumns (barres), ssWinLoss (gain / perte : barres de
               hauteur fixe selon le signe)
  Smooth      : courbe lissee (ssLine, ssArea)
  LineWidth   : epaisseur du trait
  ShowExtremes : marque le minimum (MinColor) et le maximum (MaxColor) de chaque serie
  ShowLast     : point sur la derniere valeur
  ShowBaseline : trait leger a la valeur 0 (si elle est dans l'echelle)
  ShowItemLabels : derniere valeur de chaque serie ecrite en bout de courbe (marge reservee)
  ZeroBased    : inclut 0 dans l'echelle (toujours vrai en ssColumns et ssWinLoss)
  Orientation  : coVertical (temps en X) ou coHorizontal (temps en Y)
  Survol : Idx = serie, Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Series;

type
  TSparkStyle = (ssLine, ssArea, ssColumns, ssWinLoss);

  TSparklineCtrl = class(TSeriesChart)
  private
    FSparkStyle: TSparkStyle;
    FSmooth, FShowExtremes, FShowLast, FShowBaseline, FZeroBased: Boolean;
    FLineWidth: Integer;
    FMinColor, FMaxColor: TColor;
    procedure SetSparkStyle(AValue: TSparkStyle);
    procedure SetSmooth(AValue: Boolean);
    procedure SetShowExtremes(AValue: Boolean);
    procedure SetShowLast(AValue: Boolean);
    procedure SetShowBaseline(AValue: Boolean);
    procedure SetZeroBased(AValue: Boolean);
    procedure SetLineWidth(AValue: Integer);
    procedure SetMinColor(AValue: TColor);
    procedure SetMaxColor(AValue: TColor);
    function PointOf(AK, AStep: Integer): TPointF;
    function BaselineValue: Double;
    function LastStep(AK: Integer): Integer;
    procedure ExtremeSteps(AK: Integer; out AMinStep, AMaxStep: Integer);
    procedure DrawCurve(ARenderer: TChartRenderer; AK, AFirst, ALast: Integer);
    procedure DrawColumns(ARenderer: TChartRenderer; AK: Integer);
  protected
    function IncludeZero: Boolean; override;
    procedure CalcAxis; override;
    function SecondaryMargin: Integer; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property SparkStyle: TSparkStyle read FSparkStyle write SetSparkStyle default ssLine;
    property Smooth: Boolean read FSmooth write SetSmooth default False;
    property ShowExtremes: Boolean read FShowExtremes write SetShowExtremes default True;
    property ShowLast: Boolean read FShowLast write SetShowLast default True;
    property ShowBaseline: Boolean read FShowBaseline write SetShowBaseline default False;
    property ZeroBased: Boolean read FZeroBased write SetZeroBased default False;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property MinColor: TColor read FMinColor write SetMinColor default $3130D6;
    property MaxColor: TColor read FMaxColor write SetMaxColor default $43A02E;
  end;

implementation

constructor TSparklineCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FShowExtremes := True;
  FShowLast := True;
  FLineWidth := 2;
  FMinColor := $3130D6;
  FMaxColor := $43A02E;
  ShowTicks := False;
  ShowLegend := False;
end;

procedure TSparklineCtrl.SetSparkStyle(AValue: TSparkStyle);
begin
  FSparkStyle := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSparklineCtrl.SetSmooth(AValue: Boolean);
begin
  FSmooth := AValue;
  Redraw;
end;

procedure TSparklineCtrl.SetShowExtremes(AValue: Boolean);
begin
  FShowExtremes := AValue;
  Redraw;
end;

procedure TSparklineCtrl.SetShowLast(AValue: Boolean);
begin
  FShowLast := AValue;
  Redraw;
end;

procedure TSparklineCtrl.SetShowBaseline(AValue: Boolean);
begin
  FShowBaseline := AValue;
  Redraw;
end;

procedure TSparklineCtrl.SetZeroBased(AValue: Boolean);
begin
  FZeroBased := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSparklineCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TSparklineCtrl.SetMinColor(AValue: TColor);
begin
  FMinColor := AValue;
  Redraw;
end;

procedure TSparklineCtrl.SetMaxColor(AValue: TColor);
begin
  FMaxColor := AValue;
  Redraw;
end;

function TSparklineCtrl.IncludeZero: Boolean;
begin
  Result := FZeroBased or (FSparkStyle in [ssColumns, ssWinLoss]);
end;

{ pas de graduations : donc ni grille ni etiquettes }
procedure TSparklineCtrl.CalcAxis;
begin
  inherited CalcAxis;
  SetLength(FTicks, 0);
end;

function TSparklineCtrl.SecondaryMargin: Integer;
var
  K, W: Integer;
begin
  Result := 0;
  if not ShowItemLabels then Exit;
  W := 0;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible and (LastStep(K) >= 0) then
      W := Max(W, FRenderer.TextWidth(FormatValue(ValueAt(K, LastStep(K))), Font));
  if Orientation = coVertical then
    Result := W + 12
  else
    Result := FRenderer.TextHeight('Ag', Font) + 6;
end;

function TSparklineCtrl.PointOf(AK, AStep: Integer): TPointF;
begin
  Result := PointAt(CatCenter(AStep), ValuePix(ValueAt(AK, AStep)));
end;

function TSparklineCtrl.BaselineValue: Double;
begin
  Result := Min(Max(0, FEffMin), FEffMax);
end;

function TSparklineCtrl.LastStep(AK: Integer): Integer;
begin
  Result := StepCount - 1;
  while (Result >= 0) and IsNaN(ValueAt(AK, Result)) do
    Dec(Result);
end;

procedure TSparklineCtrl.ExtremeSteps(AK: Integer; out AMinStep, AMaxStep: Integer);
var
  S: Integer;
  V: Double;
begin
  AMinStep := -1;
  AMaxStep := -1;
  for S := 0 to StepCount - 1 do
  begin
    V := ValueAt(AK, S);
    if IsNaN(V) then Continue;
    if (AMinStep < 0) or (V < ValueAt(AK, AMinStep)) then AMinStep := S;
    if (AMaxStep < 0) or (V > ValueAt(AK, AMaxStep)) then AMaxStep := S;
  end;
end;

{ courbe (ou aire) d'une suite continue d'etapes AFirst..ALast }
procedure TSparklineCtrl.DrawCurve(ARenderer: TChartRenderer; AK, AFirst, ALast: Integer);
var
  S, N: Integer;
  P, Line, Poly: TArray<TPointF>;
  Col: TColor;
  A, B: TPointF;
begin
  Col := FItems[AK].Color;
  N := ALast - AFirst + 1;
  SetLength(P, N);
  for S := AFirst to ALast do
    P[S - AFirst] := PointOf(AK, S);
  if FSmooth then Line := ChartSpline(P, 8) else Line := P;
  if (FSparkStyle = ssArea) and (N >= 2) then
  begin
    A := PointAt(CatCenter(AFirst), ValuePix(BaselineValue));
    B := PointAt(CatCenter(ALast), ValuePix(BaselineValue));
    SetLength(Poly, Length(Line) + 2);
    for S := 0 to High(Line) do
      Poly[S] := Line[S];
    Poly[Length(Line)] := B;
    Poly[Length(Line) + 1] := A;
    ARenderer.Polygon(Poly, ChartFill(Col, 70), NoStroke);
  end;
  if N >= 2 then
    ARenderer.Polyline(Line, ChartStroke(Col, FLineWidth))
  else
    DrawMarker(ARenderer, msCircle, P[0].X, P[0].Y, FLineWidth * 3, Col, ChartBlend(Col, clBlack, 0.3));
end;

{ barres (ssColumns) ou gain / perte (ssWinLoss) }
procedure TSparklineCtrl.DrawColumns(ARenderer: TChartRenderer; AK: Integer);
var
  S, MinS, MaxS: Integer;
  V, V1: Double;
  W: Single;
  Rc: TRectF;
  Col: TColor;
begin
  ExtremeSteps(AK, MinS, MaxS);
  W := CatBand * 0.7;
  for S := 0 to StepCount - 1 do
  begin
    V := ValueAt(AK, S);
    if IsNaN(V) then Continue;
    Col := FItems[AK].Color;
    if FSparkStyle = ssWinLoss then
    begin
      if V > 0 then V1 := FEffMax else if V < 0 then V1 := FEffMin else Continue;
      if V < 0 then Col := FMinColor;
    end
    else
    begin
      V1 := V;
      if FShowExtremes and (StepCount > 2) then
        if S = MaxS then Col := FMaxColor else if S = MinS then Col := FMinColor;
    end;
    Rc := AxisRect(CatCenter(S) - W / 2, CatCenter(S) + W / 2, ValuePix(BaselineValue), ValuePix(V1));
    FillBar(ARenderer, Rc.Left, Rc.Top, Rc.Width, Max(Rc.Height, 1), Col, NoStroke);
  end;
end;

procedure TSparklineCtrl.PaintData(ARenderer: TChartRenderer);
var
  K, S, N, First, MinS, MaxS, LS: Integer;
  A, B, C: TPointF;
  Col: TColor;
  Txt: string;
  TH: Integer;
begin
  N := StepCount;
  if N = 0 then Exit;
  if FShowBaseline and (FEffMin < 0) and (FEffMax > 0) then
  begin
    A := PointAt(CatStart, ValuePix(0));
    B := PointAt(CatStart + CatLength, ValuePix(0));
    ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(ColorGrid, 1, 255, cdDash));
  end;
  TH := ARenderer.TextHeight('Ag', Font);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    Col := FItems[K].Color;
    if FSparkStyle in [ssColumns, ssWinLoss] then
      DrawColumns(ARenderer, K)
    else
    begin
      First := -1;
      for S := 0 to N - 1 do
        if IsNaN(ValueAt(K, S)) then
        begin
          if First >= 0 then DrawCurve(ARenderer, K, First, S - 1);
          First := -1;
        end
        else if First < 0 then
          First := S;
      if First >= 0 then DrawCurve(ARenderer, K, First, N - 1);
      if FShowExtremes and (N > 2) then
      begin
        ExtremeSteps(K, MinS, MaxS);
        if MinS >= 0 then
        begin
          C := PointOf(K, MinS);
          DrawMarker(ARenderer, msCircle, C.X, C.Y, FLineWidth * 3 + 1, FMinColor, ChartBlend(FMinColor, clBlack, 0.3));
        end;
        if (MaxS >= 0) and (MaxS <> MinS) then
        begin
          C := PointOf(K, MaxS);
          DrawMarker(ARenderer, msCircle, C.X, C.Y, FLineWidth * 3 + 1, FMaxColor, ChartBlend(FMaxColor, clBlack, 0.3));
        end;
      end;
    end;
    LS := LastStep(K);
    if LS < 0 then Continue;
    C := PointOf(K, LS);
    if FShowLast and not (FSparkStyle in [ssColumns, ssWinLoss]) then
      DrawMarker(ARenderer, msCircle, C.X, C.Y, FLineWidth * 3 + 2, Col, clWhite);
    if ShowItemLabels then
    begin
      Txt := FormatValue(ValueAt(K, LS));
      if Orientation = coVertical then
        ARenderer.LabelText(FPlot.Right + 6, C.Y - TH / 2, Txt, Font, Font.Color)
      else
        ARenderer.LabelText(C.X - ARenderer.TextWidth(Txt, Font) / 2, FPlot.Top - TH - 4, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TSparklineCtrl.PaintDynamic(ARenderer: TChartRenderer);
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
  A := PointAt(CatCenter(S), ValuePix(FEffMin));
  B := PointAt(CatCenter(S), ValuePix(FEffMax));
  ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(ColorSelection, 1, 140, cdDash));
  C := PointOf(K, S);
  ARenderer.Ellipse(C.X, C.Y, FLineWidth * 1.5 + 3, FLineWidth * 1.5 + 3, NoFill, ChartStroke(ColorSelection, 2));
end;

{ etape la plus proche du curseur ; serie dont la valeur y est la plus proche }
function TSparklineCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, S: Integer;
  A, B, D, Best: Double;
  C: TPointF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (StepCount = 0) or not PlotContains(AX, AY) then Exit;
  PointToData(AX, AY, A, B);
  S := EnsureRange(Round(A), 0, StepCount - 1);
  Best := MaxDouble;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible or IsNaN(ValueAt(K, S)) then Continue;
    C := PointOf(K, S);
    if Orientation = coVertical then D := Abs(AY - C.Y) else D := Abs(AX - C.X);
    if D < Best then
    begin
      Best := D;
      AIdx := K;
      ASub := S;
      Result := True;
    end;
  end;
end;

end.
