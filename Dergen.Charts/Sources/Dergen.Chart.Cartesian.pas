{******************************************************************************
 * Dergen.Chart.Cartesian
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
unit Dergen.Chart.Cartesian;

{ Socle des graphiques cartesiens (Delphi 10.2) : axe de categories + axe de valeurs
  TCartesianChart : zone de trace, graduations, grille, libelles, orientation, conversion
  Orientation : coVertical   = categories en X, valeurs en Y (histogramme, waterfall...)
                coHorizontal = categories en Y (de haut en bas), valeurs en X (Gantt...)
  Les descendants fournissent : CategoryCount, CategoryLabel, DataRange, PaintData
  Coordonnees : PointAt(ACat, AVal) prend des PIXELS sur chaque axe (independant de l'orientation)
  PointToData : A = indice de categorie (fractionnaire, 0 = centre de la 1re), B = valeur }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TCartesianChart = class(TChartBase)
  private
    FOrientation: TChartOrientation;
    FRangeMin, FRangeMax: Double;
    FAutoRange, FReverseRange: Boolean;
    FRangeUnit, FRangeFormat, FCategoryTitle, FValueTitle: string;
    FGridCount: Integer;
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetRangeMin(const AValue: Double);
    procedure SetRangeMax(const AValue: Double);
    procedure SetAutoRange(AValue: Boolean);
    procedure SetReverseRange(AValue: Boolean);
    procedure SetRangeUnit(const AValue: string);
    procedure SetRangeFormat(const AValue: string);
    procedure SetCategoryTitle(const AValue: string);
    procedure SetValueTitle(const AValue: string);
    procedure SetGridCount(AValue: Integer);
  protected
    FPlot: TRectF;
    FEffMin, FEffMax, FStep: Double;
    FTicks: TArray<Double>;
    function CategoryCount: Integer; virtual;
    function CategoryLabel(AIndex: Integer): string; virtual;
    procedure DataRange(out AMin, AMax: Double); virtual;
    function IncludeZero: Boolean; virtual;
    { place reservee pour un 2e axe (a droite en vertical, en haut en horizontal) ; 0 par defaut }
    function SecondaryMargin: Integer; virtual;
    procedure CalcAxis; virtual;
    procedure SetAxis(ALo, AHi, AStep: Double);
    function FormatValue(const AValue: Double): string; virtual;
    function CatStart: Single;
    function CatLength: Single;
    function CatBand: Single; virtual;
    function CatCenter(AIndex: Double): Single; virtual;
    function ValuePix(const AValue: Double): Single;
    function PixToValue(AP: Single): Double;
    function PointAt(ACat, AVal: Single): TPointF;
    function AxisRect(ACat0, ACat1, AVal0, AVal1: Single): TRectF;
    function PlotContains(AX, AY: Integer): Boolean;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintData(ARenderer: TChartRenderer); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    property EffectiveRangeMin: Double read FEffMin;
    property EffectiveRangeMax: Double read FEffMax;
  published
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property RangeMin: Double read FRangeMin write SetRangeMin;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property AutoRange: Boolean read FAutoRange write SetAutoRange default True;
    property ReverseRange: Boolean read FReverseRange write SetReverseRange default False;
    property RangeUnit: string read FRangeUnit write SetRangeUnit;
    property RangeFormat: string read FRangeFormat write SetRangeFormat;
    property GridCount: Integer read FGridCount write SetGridCount default 5;
    property CategoryTitle: string read FCategoryTitle write SetCategoryTitle;
    property ValueTitle: string read FValueTitle write SetValueTitle;
  end;

{ pas 'rond' (1, 2, 5 x 10^n) au moins egal a V : utilise pour les graduations }
function NiceStep(AValue: Double): Double;

implementation

function NiceStep(AValue: Double): Double;
var
  E, F: Double;
begin
  if AValue <= 0 then Exit(1);
  E := Power(10, Floor(Log10(AValue)));
  F := AValue / E;
  if F <= 1 then F := 1
  else if F <= 2 then F := 2
  else if F <= 5 then F := 5
  else F := 10;
  Result := F * E;
end;

constructor TCartesianChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FOrientation := coVertical;
  FRangeMin := 0;
  FRangeMax := 100;
  FAutoRange := True;
  FRangeFormat := '0.##';
  FGridCount := 5;
  FEffMin := 0;
  FEffMax := 1;
  FStep := 0.2;
  FPlot := RectF(0, 0, 10, 10);
end;

procedure TCartesianChart.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  Redraw;
end;

procedure TCartesianChart.SetRangeMin(const AValue: Double);
begin
  FRangeMin := AValue;
  Redraw;
end;

procedure TCartesianChart.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  Redraw;
end;

procedure TCartesianChart.SetAutoRange(AValue: Boolean);
begin
  FAutoRange := AValue;
  Redraw;
end;

procedure TCartesianChart.SetReverseRange(AValue: Boolean);
begin
  FReverseRange := AValue;
  Redraw;
end;

procedure TCartesianChart.SetRangeUnit(const AValue: string);
begin
  FRangeUnit := AValue;
  Redraw;
end;

procedure TCartesianChart.SetRangeFormat(const AValue: string);
begin
  FRangeFormat := AValue;
  Redraw;
end;

procedure TCartesianChart.SetCategoryTitle(const AValue: string);
begin
  FCategoryTitle := AValue;
  Redraw;
end;

procedure TCartesianChart.SetValueTitle(const AValue: string);
begin
  FValueTitle := AValue;
  Redraw;
end;

procedure TCartesianChart.SetGridCount(AValue: Integer);
begin
  FGridCount := EnsureRange(AValue, 1, 20);
  Redraw;
end;

{ ---- points d'extension ---- }

function TCartesianChart.CategoryCount: Integer;
begin
  Result := ItemsCollection.Count;
end;

function TCartesianChart.CategoryLabel(AIndex: Integer): string;
begin
  Result := TChartItem(ItemsCollection.Items[AIndex]).DisplayName;
end;

procedure TCartesianChart.DataRange(out AMin, AMax: Double);
begin
  AMin := 0;
  AMax := 1;
end;

function TCartesianChart.SecondaryMargin: Integer;
begin
  Result := 0;
end;

function TCartesianChart.IncludeZero: Boolean;
begin
  Result := True;
end;

procedure TCartesianChart.PaintData(ARenderer: TChartRenderer);
begin
end;

function TCartesianChart.FormatValue(const AValue: Double): string;
begin
  Result := Trim(FormatFloat(FRangeFormat, AValue) + ' ' + FRangeUnit);
end;

{ ---- axe de valeurs ---- }

procedure TCartesianChart.SetAxis(ALo, AHi, AStep: Double);
var
  T: Double;
  N: Integer;
begin
  if AHi <= ALo then AHi := ALo + 1;
  if AStep <= 0 then AStep := (AHi - ALo) / 5;
  FEffMin := ALo;
  FEffMax := AHi;
  FStep := AStep;
  SetLength(FTicks, 0);
  N := 0;
  T := Ceil(ALo / AStep - 1E-9) * AStep;
  while (T <= AHi + AStep * 1E-9) and (N < 200) do
  begin
    SetLength(FTicks, N + 1);
    FTicks[N] := T;
    Inc(N);
    T := Ceil(ALo / AStep - 1E-9) * AStep + N * AStep;
  end;
end;

procedure TCartesianChart.CalcAxis;
var
  Lo, Hi, S: Double;
begin
  if FAutoRange then
  begin
    DataRange(Lo, Hi);
    if IncludeZero then
    begin
      Lo := Min(Lo, 0);
      Hi := Max(Hi, 0);
    end;
    if Hi - Lo < 1E-12 then Hi := Lo + 1;
  end
  else
  begin
    Lo := FRangeMin;
    Hi := FRangeMax;
    if Hi <= Lo then Hi := Lo + 1;
  end;
  S := NiceStep((Hi - Lo) / FGridCount);
  if FAutoRange then
  begin
    Lo := Floor(Lo / S + 1E-9) * S;
    Hi := Ceil(Hi / S - 1E-9) * S;
  end;
  SetAxis(Lo, Hi, S);
end;

{ ---- conversions ---- }

function TCartesianChart.CatStart: Single;
begin
  if FOrientation = coVertical then Result := FPlot.Left else Result := FPlot.Top;
end;

function TCartesianChart.CatLength: Single;
begin
  if FOrientation = coVertical then Result := FPlot.Width else Result := FPlot.Height;
end;

function TCartesianChart.CatBand: Single;
begin
  Result := CatLength / Max(CategoryCount, 1);
end;

function TCartesianChart.CatCenter(AIndex: Double): Single;
begin
  Result := CatStart + (AIndex + 0.5) * CatBand;
end;

function TCartesianChart.ValuePix(const AValue: Double): Single;
var
  T: Double;
begin
  T := (AValue - FEffMin) / (FEffMax - FEffMin);
  if FReverseRange then T := 1 - T;
  if FOrientation = coVertical then
    Result := FPlot.Bottom - T * FPlot.Height
  else
    Result := FPlot.Left + T * FPlot.Width;
end;

function TCartesianChart.PixToValue(AP: Single): Double;
var
  T: Double;
begin
  if FOrientation = coVertical then
    T := (FPlot.Bottom - AP) / Max(FPlot.Height, 1)
  else
    T := (AP - FPlot.Left) / Max(FPlot.Width, 1);
  if FReverseRange then T := 1 - T;
  Result := FEffMin + T * (FEffMax - FEffMin);
end;

function TCartesianChart.PointAt(ACat, AVal: Single): TPointF;
begin
  if FOrientation = coVertical then
    Result := PointF(ACat, AVal)
  else
    Result := PointF(AVal, ACat);
end;

function TCartesianChart.AxisRect(ACat0, ACat1, AVal0, AVal1: Single): TRectF;
var
  P, Q: TPointF;
begin
  P := PointAt(ACat0, AVal0);
  Q := PointAt(ACat1, AVal1);
  Result := RectF(Min(P.X, Q.X), Min(P.Y, Q.Y), Max(P.X, Q.X), Max(P.Y, Q.Y));
end;

function TCartesianChart.PlotContains(AX, AY: Integer): Boolean;
begin
  Result := (AX >= FPlot.Left) and (AX <= FPlot.Right) and (AY >= FPlot.Top) and (AY <= FPlot.Bottom);
end;

function TCartesianChart.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
var
  PC, PV: Single;
begin
  if FOrientation = coVertical then
  begin
    PC := AX;
    PV := AY;
  end
  else
  begin
    PC := AY;
    PV := AX;
  end;
  AA := (PC - CatCenter(0)) / Max(CatBand, 0.0001);
  AB := PixToValue(PV);
  Result := PlotContains(AX, AY);
end;

{ ---- mise en page ---- }

procedure TCartesianChart.DoLayout;
var
  M, L, T, Rt, Bt: Single;
  TH, I, VW, CW: Integer;
  VertTitle, HorzTitle: string;
begin
  CalcAxis;
  M := BorderWidth + 6;
  TH := FRenderer.TextHeight('Ag', Font);
  VW := 0;
  for I := 0 to High(FTicks) do
    VW := Max(VW, FRenderer.TextWidth(FormatValue(FTicks[I]), Font));
  CW := 0;
  for I := 0 to CategoryCount - 1 do
    CW := Max(CW, FRenderer.TextWidth(CategoryLabel(I), Font));
  if FOrientation = coVertical then
  begin
    VertTitle := FValueTitle;
    HorzTitle := FCategoryTitle;
  end
  else
  begin
    VertTitle := FCategoryTitle;
    HorzTitle := FValueTitle;
  end;
  L := AreaLeft + M;
  T := FTitleH + M;
  Rt := AreaRight - M;
  Bt := ClientHeight - M;
  if ShowTicks then
  begin
    if FOrientation = coVertical then
    begin
      L := L + VW + 8;
      Bt := Bt - TH - 8;
    end
    else
    begin
      L := L + CW + 8;
      Bt := Bt - TH - 8;
    end;
  end;
  if SecondaryMargin > 0 then
    if FOrientation = coVertical then Rt := Rt - SecondaryMargin else T := T + SecondaryMargin;
  if VertTitle <> '' then T := T + TH + 4;
  if HorzTitle <> '' then Bt := Bt - TH - 4;
  if Rt - L < 20 then Rt := L + 20;
  if Bt - T < 20 then Bt := T + 20;
  FPlot := RectF(L, T, Rt, Bt);
end;

{ ---- dessin ---- }

procedure TCartesianChart.PaintStatic(ARenderer: TChartRenderer);
var
  I, N, Step: Integer;
  P: Single;
  Txt: string;
  TH, W, MaxW: Integer;
  GS: TChartStroke;
  Dash: TChartDash;
  VertTitle, HorzTitle: string;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  if DashedGrid then Dash := cdDash else Dash := cdSolid;
  GS := ChartStroke(ColorGrid, 1, 255, Dash);
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to High(FTicks) do
  begin
    P := ValuePix(FTicks[I]);
    if FOrientation = coVertical then
      ARenderer.Line(FPlot.Left, P, FPlot.Right, P, GS)
    else
      ARenderer.Line(P, FPlot.Top, P, FPlot.Bottom, GS);
  end;
  PaintData(ARenderer);
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
  if ShowTicks then
  begin
    for I := 0 to High(FTicks) do
    begin
      Txt := FormatValue(FTicks[I]);
      P := ValuePix(FTicks[I]);
      W := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coVertical then
        ARenderer.Text(FPlot.Left - 6 - W, P - TH / 2, Txt, Font, Font.Color)
      else
        ARenderer.Text(P - W / 2, FPlot.Bottom + 5, Txt, Font, Font.Color);
    end;
    N := CategoryCount;
    if N > 0 then
    begin
      MaxW := 0;
      for I := 0 to N - 1 do
        MaxW := Max(MaxW, ARenderer.TextWidth(CategoryLabel(I), Font));
      if FOrientation = coVertical then
        Step := Max(1, Ceil((MaxW + 6) / Max(CatBand, 1)))
      else
        Step := Max(1, Ceil((TH + 2) / Max(CatBand, 1)));
      I := 0;
      while I < N do
      begin
        Txt := CategoryLabel(I);
        W := ARenderer.TextWidth(Txt, Font);
        if FOrientation = coVertical then
          ARenderer.Text(CatCenter(I) - W / 2, FPlot.Bottom + 5, Txt, Font, Font.Color)
        else
          ARenderer.Text(FPlot.Left - 6 - W, CatCenter(I) - TH / 2, Txt, Font, Font.Color);
        Inc(I, Step);
      end;
    end;
  end;
  if FOrientation = coVertical then
  begin
    VertTitle := FValueTitle;
    HorzTitle := FCategoryTitle;
  end
  else
  begin
    VertTitle := FCategoryTitle;
    HorzTitle := FValueTitle;
  end;
  if VertTitle <> '' then
    ARenderer.Text(FPlot.Left, FPlot.Top - TH - 4, VertTitle, Font, Font.Color);
  if HorzTitle <> '' then
    ARenderer.Text((FPlot.Left + FPlot.Right) / 2 - ARenderer.TextWidth(HorzTitle, Font) / 2,
      ARenderer.Height - BorderWidth - 6 - TH, HorzTitle, Font, Font.Color);
end;

end.
