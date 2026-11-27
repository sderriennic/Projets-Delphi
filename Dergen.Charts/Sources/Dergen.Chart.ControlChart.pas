{******************************************************************************
 * Dergen.Chart.ControlChart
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
unit Dergen.Chart.ControlChart;

{ TControlChartCtrl - carte de controle (SPC, Shewhart) (Delphi 10.2), base sur Dergen.Chart.Series
  Items : la premiere serie visible donne les mesures (AddItem puis AddData / SetData), StepLabels = echantillons
  Ligne centrale = moyenne, limites haute / basse (UCL / LCL) = moyenne +/- SigmaLimit ecarts-types
  BaselineCount : nombre de premiers points servant au calcul (0 = tous)
  SigmaLimit    : multiple de l'ecart-type pour les limites (defaut 3)
  ShowZones     : zones A (2 a 3 sigma) et B (1 a 2 sigma) legerement teintees
  RunLength     : serie de N points consecutifs du meme cote de la ligne centrale = derive (defaut 8, 0 = aucune)
  OutColor      : couleur des points hors limites, des limites et des derives (clNone = rouge par defaut)
  LineWidth / MarkerSize : aspect de la courbe
  ShowItemLabels : valeur de chaque point ; Orientation : coVertical ou coHorizontal
  Survol : Idx = 0, Sub = echantillon (hors limites ou derive signale dans l'info-bulle) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Series;

type
  TControlChartCtrl = class(TSeriesChart)
  private
    FBaseline, FSigmaLimit, FRunLength, FLineWidth, FMarkerSize: Integer;
    FShowZones: Boolean;
    FOutColor: TColor;
    FMean, FSigma: Double;
    FFlag: TArray<Byte>;          // 0 = normal, 1 = derive, 2 = hors limites
    procedure SetBaseline(AValue: Integer);
    procedure SetSigmaLimit(AValue: Integer);
    procedure SetRunLength(AValue: Integer);
    procedure SetLineWidth(AValue: Integer);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetShowZones(AValue: Boolean);
    procedure SetOutColor(AValue: TColor);
    function AlertColor: TColor;
    function FirstVisible: Integer;
    function Limit(ASign: Integer): Double;
    function PointOf(AStep: Integer): TPointF;
    procedure DrawBand(ARenderer: TChartRenderer; AFrom, ATo: Double; const AFill: TChartFill);
    procedure DrawLimit(ARenderer: TChartRenderer; AValue: Double; const ACaption: string; AColor: TColor;
      ADash: TChartDash);
  protected
    procedure BeforeRender; override;
    function IncludeZero: Boolean; override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property BaselineCount: Integer read FBaseline write SetBaseline default 0;
    property SigmaLimit: Integer read FSigmaLimit write SetSigmaLimit default 3;
    property ShowZones: Boolean read FShowZones write SetShowZones default True;
    property RunLength: Integer read FRunLength write SetRunLength default 8;
    property OutColor: TColor read FOutColor write SetOutColor default clNone;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 7;
  end;

implementation

constructor TControlChartCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSigmaLimit := 3;
  FRunLength := 8;
  FLineWidth := 2;
  FMarkerSize := 7;
  FShowZones := True;
  FOutColor := clNone;
  ShowLegend := False;
end;

procedure TControlChartCtrl.SetBaseline(AValue: Integer);
begin
  FBaseline := EnsureRange(AValue, 0, 100000);
  FStaticDirty := True;
  Invalidate;
end;

procedure TControlChartCtrl.SetSigmaLimit(AValue: Integer);
begin
  FSigmaLimit := EnsureRange(AValue, 1, 6);
  FStaticDirty := True;
  Invalidate;
end;

procedure TControlChartCtrl.SetRunLength(AValue: Integer);
begin
  FRunLength := EnsureRange(AValue, 0, 100);
  FStaticDirty := True;
  Invalidate;
end;

procedure TControlChartCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 10);
  Redraw;
end;

procedure TControlChartCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 30);
  Redraw;
end;

procedure TControlChartCtrl.SetShowZones(AValue: Boolean);
begin
  FShowZones := AValue;
  Redraw;
end;

procedure TControlChartCtrl.SetOutColor(AValue: TColor);
begin
  FOutColor := AValue;
  Redraw;
end;

function TControlChartCtrl.AlertColor: TColor;
begin
  if FOutColor = clNone then Result := $2F3FD4 else Result := FOutColor;
end;

function TControlChartCtrl.FirstVisible: Integer;
begin
  Result := 0;
  while (Result < FItems.Count) and not FItems[Result].Visible do
    Inc(Result);
  if Result >= FItems.Count then Result := -1;
end;

{ limite haute (ASign = 1) ou basse (ASign = -1) }
function TControlChartCtrl.Limit(ASign: Integer): Double;
begin
  Result := FMean + ASign * FSigmaLimit * FSigma;
end;

{ moyenne, ecart-type de la base de calcul, puis marquage des points hors limites et des derives }
procedure TControlChartCtrl.BeforeRender;
var
  K, S, J, N, Used, RunStart, Side, PrevSide: Integer;
  V, Sum, SumSq: Double;
begin
  K := FirstVisible;
  N := StepCount;
  SetLength(FFlag, N);
  FMean := 0;
  FSigma := 0;
  if (K < 0) or (N = 0) then Exit;
  Used := 0;
  Sum := 0;
  SumSq := 0;
  for S := 0 to N - 1 do
  begin
    V := ValueAt(K, S);
    if IsNaN(V) then Continue;
    if (FBaseline > 0) and (Used >= FBaseline) then Break;
    Sum := Sum + V;
    SumSq := SumSq + V * V;
    Inc(Used);
  end;
  if Used = 0 then Exit;
  FMean := Sum / Used;
  if Used > 1 then FSigma := Sqrt(Max((SumSq - Used * FMean * FMean) / (Used - 1), 0));
  PrevSide := 0;
  RunStart := 0;
  for S := 0 to N - 1 do
  begin
    FFlag[S] := 0;
    V := ValueAt(K, S);
    if IsNaN(V) then
    begin
      PrevSide := 0;
      Continue;
    end;
    if (V > Limit(1)) or (V < Limit(-1)) then FFlag[S] := 2;
    Side := Sign(V - FMean);
    if (Side <> PrevSide) or (Side = 0) then
    begin
      PrevSide := Side;
      RunStart := S;
    end;
    { derive : le point atteint la longueur de serie, on marque toute la serie }
    if (FRunLength > 0) and (Side <> 0) and (S - RunStart + 1 >= FRunLength) then
      for J := RunStart to S do
        if FFlag[J] = 0 then FFlag[J] := 1;
  end;
end;

function TControlChartCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TControlChartCtrl.DataRange(out AMin, AMax: Double);
var
  Pad: Double;
begin
  ValueExtent(AMin, AMax);
  AMin := Min(AMin, Limit(-1));
  AMax := Max(AMax, Limit(1));
  Pad := (AMax - AMin) * 0.05;
  if Pad <= 0 then Pad := 1;
  AMin := AMin - Pad;
  AMax := AMax + Pad;
end;

function TControlChartCtrl.PointOf(AStep: Integer): TPointF;
begin
  Result := PointAt(CatCenter(AStep), ValuePix(ValueAt(FirstVisible, AStep)));
end;

procedure TControlChartCtrl.DrawBand(ARenderer: TChartRenderer; AFrom, ATo: Double; const AFill: TChartFill);
var
  R: TRectF;
begin
  R := AxisRect(CatStart, CatStart + CatLength, ValuePix(AFrom), ValuePix(ATo));
  ARenderer.Rectangle(R.Left, R.Top, R.Width, R.Height, AFill, NoStroke);
end;

procedure TControlChartCtrl.DrawLimit(ARenderer: TChartRenderer; AValue: Double; const ACaption: string;
  AColor: TColor; ADash: TChartDash);
var
  P0, P1: TPointF;
  Txt: string;
  TW, TH: Integer;
begin
  P0 := PointAt(CatStart, ValuePix(AValue));
  P1 := PointAt(CatStart + CatLength, ValuePix(AValue));
  ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(AColor, 1.5, 255, ADash));
  Txt := ACaption + ' ' + FormatValue(AValue);
  TW := ARenderer.TextWidth(Txt, Font);
  TH := ARenderer.TextHeight('Ag', Font);
  if Orientation = coVertical then
    ARenderer.Text(Max(P0.X, P1.X) - TW - 4, P0.Y - TH - 1, Txt, Font, AColor)
  else
    ARenderer.Text(P0.X + 3, Min(P0.Y, P1.Y) + 2, Txt, Font, AColor);
end;

procedure TControlChartCtrl.PaintData(ARenderer: TChartRenderer);
var
  K, S, N, TH, TW: Integer;
  P: TPointF;
  Pts: TArray<TPointF>;
  Col, Alert: TColor;
  Txt: string;

  procedure Flush;
  begin
    if Length(Pts) >= 2 then ARenderer.Polyline(Pts, ChartStroke(Col, FLineWidth));
    SetLength(Pts, 0);
  end;

begin
  K := FirstVisible;
  if K < 0 then Exit;
  Alert := AlertColor;
  Col := FItems[K].Color;
  N := StepCount;
  if FShowZones and (FSigma > 0) then
  begin
    if FSigmaLimit >= 3 then
    begin
      DrawBand(ARenderer, FMean + 2 * FSigma, FMean + 3 * FSigma, ChartFill(Alert, 22));
      DrawBand(ARenderer, FMean - 3 * FSigma, FMean - 2 * FSigma, ChartFill(Alert, 22));
    end;
    DrawBand(ARenderer, FMean + FSigma, FMean + 2 * FSigma, ChartFill(ColorGrid, 45));
    DrawBand(ARenderer, FMean - 2 * FSigma, FMean - FSigma, ChartFill(ColorGrid, 45));
  end;
  DrawLimit(ARenderer, FMean, 'CL', ColorBorder, cdSolid);
  DrawLimit(ARenderer, Limit(1), 'UCL', Alert, cdDash);
  DrawLimit(ARenderer, Limit(-1), 'LCL', Alert, cdDash);
  { courbe interrompue aux valeurs manquantes }
  SetLength(Pts, 0);
  for S := 0 to N - 1 do
    if IsNaN(ValueAt(K, S)) then
      Flush
    else
    begin
      SetLength(Pts, Length(Pts) + 1);
      Pts[High(Pts)] := PointOf(S);
    end;
  Flush;
  TH := ARenderer.TextHeight('Ag', Font);
  for S := 0 to N - 1 do
  begin
    if IsNaN(ValueAt(K, S)) then Continue;
    P := PointOf(S);
    case FFlag[S] of
      2: DrawMarker(ARenderer, msCircle, P.X, P.Y, FMarkerSize + 3, Alert, ChartBlend(Alert, clBlack, 0.3), 255);
      1: DrawMarker(ARenderer, msCircle, P.X, P.Y, FMarkerSize + 1, ChartBlend(Alert, clWhite, 0.55),
           ChartBlend(Alert, clBlack, 0.2), 255);
    else
      DrawMarker(ARenderer, msCircle, P.X, P.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3), 255);
    end;
    if ShowItemLabels then
    begin
      Txt := FormatValue(ValueAt(K, S));
      TW := ARenderer.TextWidth(Txt, Font);
      if Orientation = coVertical then
      begin
        if TW + 4 <= CatBand then
          ARenderer.LabelText(P.X - TW / 2, P.Y - FMarkerSize / 2 - TH - 3, Txt, Font, Font.Color);
      end
      else if TH + 2 <= CatBand then
        ARenderer.LabelText(P.X + FMarkerSize / 2 + 5, P.Y - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TControlChartCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  S: Integer;
  C, A, B: TPointF;
begin
  if FHoverIdx >= 0 then S := FHoverSub else S := FSelSub;
  if (FirstVisible < 0) or (S < 0) or (S >= StepCount) or IsNaN(ValueAt(FirstVisible, S)) then Exit;
  A := PointAt(CatCenter(S), ValuePix(FEffMin));
  B := PointAt(CatCenter(S), ValuePix(FEffMax));
  ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(ColorSelection, 1, 140, cdDash));
  C := PointOf(S);
  ARenderer.Ellipse(C.X, C.Y, FMarkerSize / 2 + 4, FMarkerSize / 2 + 4, NoFill, ChartStroke(ColorSelection, 2.5));
end;

{ point le plus proche de l'echantillon vise (rayon 16 px) }
function TControlChartCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  S: Integer;
  A, B, D: Double;
  C: TPointF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (StepCount = 0) or (FirstVisible < 0) then Exit;
  PointToData(AX, AY, A, B);
  S := EnsureRange(Round(A), 0, StepCount - 1);
  if IsNaN(ValueAt(FirstVisible, S)) then Exit;
  C := PointOf(S);
  D := Sqrt(Sqr(AX - C.X) + Sqr(AY - C.Y));
  if D > 16 then Exit;
  AIdx := FirstVisible;
  ASub := S;
  Result := True;
end;

function TControlChartCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := inherited HoverText(AIdx, ASub);
  if (ASub >= 0) and (ASub < Length(FFlag)) then
    case FFlag[ASub] of
      2: Result := Result + ' - hors limites';
      1: Result := Result + ' - derive (serie de ' + IntToStr(FRunLength) + ' points ou plus du meme cote)';
    end;
end;

end.
