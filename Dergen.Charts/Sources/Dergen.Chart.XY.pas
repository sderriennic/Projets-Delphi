{******************************************************************************
 * Dergen.Chart.XY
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
unit Dergen.Chart.XY;

{ Socle des graphiques a deux axes numeriques (Delphi 10.2) : courbes de densite, bulles
  TXYChart derive de TCartesianChart : l'axe des CATEGORIES devient un axe X continu (une seule
  categorie occupe toute la longueur), l'axe des VALEURS reste l'axe Y.
  Orientation : coVertical   = X horizontal, Y vertical
                coHorizontal = X vertical (de haut en bas), Y horizontal
  Descendants : XDataRange (etendue des donnees en X), DataRange (etendue en Y), DrawXY (trace)
  Coordonnees : XPix(X) donne la position en pixels sur l'axe X, ValuePix(Y) sur l'axe Y ;
                PointAt(XPix(X), ValuePix(Y)) donne le point ecran, quelle que soit l'orientation
  PointToData : A = valeur X, B = valeur Y
  Graduations, grille et libelles de l'axe X : XRangeMin / XRangeMax / XAutoRange / XRangeFormat /
  XRangeUnit (memes regles que l'axe des valeurs) ; titre de l'axe X : CategoryTitle }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TXYChart = class(TCartesianChart)
  private
    FXMin, FXMax: Double;
    FXAuto: Boolean;
    FXFormat, FXUnit: string;
    FXEffMin, FXEffMax: Double;
    FXTicks: TArray<Double>;
    procedure SetXMin(const AValue: Double);
    procedure SetXMax(const AValue: Double);
    procedure SetXAuto(AValue: Boolean);
    procedure SetXFormat(const AValue: string);
    procedure SetXUnit(const AValue: string);
    procedure CalcXAxis;
  protected
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    { etendue des donnees en X (par defaut 0..1) }
    procedure XDataRange(out ALo, AHi: Double); virtual;
    function FormatX(const AValue: Double): string;
    function XPix(const AValue: Double): Single;
    function PixToX(AP: Single): Double;
    procedure DoLayout; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    { trace des donnees, apres la grille ; la zone de trace est FPlot }
    procedure DrawXY(ARenderer: TChartRenderer); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property XRangeMin: Double read FXMin write SetXMin;
    property XRangeMax: Double read FXMax write SetXMax;
    property XAutoRange: Boolean read FXAuto write SetXAuto default True;
    property XRangeFormat: string read FXFormat write SetXFormat;
    property XRangeUnit: string read FXUnit write SetXUnit;
  end;

implementation

constructor TXYChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FXMin := 0;
  FXMax := 100;
  FXAuto := True;
  FXFormat := '0.##';
  FXEffMin := 0;
  FXEffMax := 1;
end;

procedure TXYChart.SetXMin(const AValue: Double);
begin
  FXMin := AValue;
  Redraw;
end;

procedure TXYChart.SetXMax(const AValue: Double);
begin
  FXMax := AValue;
  Redraw;
end;

procedure TXYChart.SetXAuto(AValue: Boolean);
begin
  FXAuto := AValue;
  Redraw;
end;

procedure TXYChart.SetXFormat(const AValue: string);
begin
  FXFormat := AValue;
  Redraw;
end;

procedure TXYChart.SetXUnit(const AValue: string);
begin
  FXUnit := AValue;
  Redraw;
end;

function TXYChart.CategoryCount: Integer;
begin
  Result := 1;
end;

{ les libelles de l'axe X sont dessines par TXYChart lui-meme }
function TXYChart.CategoryLabel(AIndex: Integer): string;
begin
  Result := '';
end;

procedure TXYChart.XDataRange(out ALo, AHi: Double);
begin
  ALo := 0;
  AHi := 1;
end;

procedure TXYChart.DrawXY(ARenderer: TChartRenderer);
begin
end;

function TXYChart.FormatX(const AValue: Double): string;
begin
  Result := Trim(FormatFloat(FXFormat, AValue) + ' ' + FXUnit);
end;

function TXYChart.XPix(const AValue: Double): Single;
begin
  Result := CatStart + (AValue - FXEffMin) / (FXEffMax - FXEffMin) * CatLength;
end;

function TXYChart.PixToX(AP: Single): Double;
begin
  Result := FXEffMin + (AP - CatStart) / Max(CatLength, 1) * (FXEffMax - FXEffMin);
end;

{ graduations X : etendue automatique arrondie, ou bornes imposees }
procedure TXYChart.CalcXAxis;
var
  Lo, Hi, S, T: Double;
  Cnt, N, I: Integer;
  MaxW: Integer;
begin
  if FXAuto then
  begin
    XDataRange(Lo, Hi);
    if Hi - Lo < 1E-12 then
    begin
      Lo := Lo - 0.5;
      Hi := Hi + 0.5;
    end;
  end
  else
  begin
    Lo := FXMin;
    Hi := FXMax;
    if Hi <= Lo then Hi := Lo + 1;
  end;
  { nombre de graduations selon la place disponible }
  MaxW := FRenderer.TextWidth(FormatX(Lo), Font);
  MaxW := Max(MaxW, FRenderer.TextWidth(FormatX(Hi), Font));
  if Orientation = coVertical then
    Cnt := Trunc(CatLength / (MaxW + 22))
  else
    Cnt := Trunc(CatLength / (FRenderer.TextHeight('Ag', Font) + 14));
  Cnt := EnsureRange(Cnt, 2, 12);
  S := NiceStep((Hi - Lo) / Cnt);
  if FXAuto then
  begin
    Lo := Floor(Lo / S + 1E-9) * S;
    Hi := Ceil(Hi / S - 1E-9) * S;
  end;
  FXEffMin := Lo;
  FXEffMax := Hi;
  SetLength(FXTicks, 0);
  N := 0;
  T := Ceil(Lo / S - 1E-9) * S;
  I := 0;
  while (T <= Hi + S * 1E-9) and (N < 200) do
  begin
    SetLength(FXTicks, N + 1);
    FXTicks[N] := T;
    Inc(N);
    Inc(I);
    T := Ceil(Lo / S - 1E-9) * S + I * S;
  end;
end;

procedure TXYChart.DoLayout;
var
  I, W: Integer;
begin
  inherited DoLayout;
  { en orientation horizontale, l'axe X est vertical : sa marge gauche doit contenir ses libelles }
  if (Orientation = coHorizontal) and ShowTicks then
  begin
    CalcXAxis;
    W := 0;
    for I := 0 to High(FXTicks) do
      W := Max(W, FRenderer.TextWidth(FormatX(FXTicks[I]), Font));
    FPlot.Left := FPlot.Left + W;
    if FPlot.Right - FPlot.Left < 20 then FPlot.Left := FPlot.Right - 20;
  end;
  CalcXAxis;
end;

procedure TXYChart.PaintData(ARenderer: TChartRenderer);
var
  I: Integer;
  P: Single;
  Txt: string;
  GS: TChartStroke;
  Dash: TChartDash;
  TH: Integer;
begin
  if DashedGrid then Dash := cdDash else Dash := cdSolid;
  GS := ChartStroke(ColorGrid, 1, 255, Dash);
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to High(FXTicks) do
  begin
    P := XPix(FXTicks[I]);
    if Orientation = coVertical then
      ARenderer.Line(P, FPlot.Top, P, FPlot.Bottom, GS)
    else
      ARenderer.Line(FPlot.Left, P, FPlot.Right, P, GS);
  end;
  DrawXY(ARenderer);
  if not ShowTicks then Exit;
  for I := 0 to High(FXTicks) do
  begin
    Txt := FormatX(FXTicks[I]);
    P := XPix(FXTicks[I]);
    if Orientation = coVertical then
      ARenderer.Text(P - ARenderer.TextWidth(Txt, Font) / 2, FPlot.Bottom + 5, Txt, Font, Font.Color)
    else
      ARenderer.Text(FPlot.Left - 6 - ARenderer.TextWidth(Txt, Font), P - TH / 2, Txt, Font, Font.Color);
  end;
end;

function TXYChart.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
var
  PC, PV: Single;
begin
  if Orientation = coVertical then
  begin
    PC := AX;
    PV := AY;
  end
  else
  begin
    PC := AY;
    PV := AX;
  end;
  AA := PixToX(PC);
  AB := PixToValue(PV);
  Result := PlotContains(AX, AY);
end;

end.
