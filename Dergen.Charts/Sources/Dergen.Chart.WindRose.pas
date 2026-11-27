{******************************************************************************
 * Dergen.Chart.WindRose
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
unit Dergen.Chart.WindRose;

{ TWindRoseCtrl - rose des vents (Delphi 10.2) base sur Dergen.Chart.Base / TRadialChart
  Items : series TWindRoseSeries (ex. classes de vitesse), chacune avec une valeur par secteur
  Secteur 0 = direction 0 degre, secteurs repartis sur 360 degres (SectorCount)
  Alimentation : Series.Data[i] / AddData / SetData / DataText, ou AddSample(angle) pour
  accumuler des mesures directement }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  { wcPalette : palette du diagramme (comme les autres composants) ; wcSequential : degrade de la 1re couleur de la palette }
  TWindRoseColorMode = (wcPalette, wcSequential);

  TWindRoseSeries = class(TChartItem)
  private
    FValues: TList<Double>;
    FFillOpacity: Integer;
    function GetValue(AIndex: Integer): Double;
    procedure SetValue(AIndex: Integer; const AValue: Double);
    function GetDataText: string;
    procedure SetDataText(const AText: string);
    procedure SetFillOpacity(AValue: Integer);
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddData(const AValue: Double): Integer;
    procedure SetData(const AA: array of Double);
    property Data[I: Integer]: Double read GetValue write SetValue;
  published
    property DataText: string read GetDataText write SetDataText;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 75;
  end;

  TWindRoseItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TWindRoseSeries;
    procedure SetItem(AIndex: Integer; AValue: TWindRoseSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TWindRoseSeries;
    property Items[Index: Integer]: TWindRoseSeries read GetItem write SetItem; default;
  end;

  TWindRoseCtrl = class(TRadialChart)
  private
    FItems: TWindRoseItems;
    FSectorCount, FSectorGap: Integer;
    FStacked, FShowPercent, FShowOutline: Boolean;
    FColorMode: TWindRoseColorMode;
    FTotal: Double;
    procedure SetItems(AValue: TWindRoseItems);
    procedure SetSectorCount(AValue: Integer);
    procedure SetSectorGap(AValue: Integer);
    procedure SetStacked(AValue: Boolean);
    procedure SetShowPercent(AValue: Boolean);
    procedure SetShowOutline(AValue: Boolean);
    procedure SetColorMode(AValue: TWindRoseColorMode);
    function SeriesColor(AIdx: Integer): TColor;
    function ValueAt(AStep: TWindRoseSeries; ASector: Integer): Double;
    procedure StackBounds(ASIdx, ASector: Integer; out AV0, AV1: Double);
    function RadiusPx(AValue: Double): Single;
    function WedgePoly(ASector: Integer; AV0, AV1: Double): TArray<TPointF>;
    function SectorName(ASector: Integer): string;
  protected
    function ItemsCollection: TCollection; override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    procedure BeforeRender; override;
    function DataMaxRadius: Double; override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TWindRoseSeries;
    procedure AddSample(AAngleDeg: Double; AWeight: Double = 1; ASeriesIndex: Integer = 0);
  published
    property Items: TWindRoseItems read FItems write SetItems;
    property SectorCount: Integer read FSectorCount write SetSectorCount;
    property SectorGap: Integer read FSectorGap write SetSectorGap;
    property Stacked: Boolean read FStacked write SetStacked;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent;
    property ShowBarOutline: Boolean read FShowOutline write SetShowOutline;
    property ColorMode: TWindRoseColorMode read FColorMode write SetColorMode default wcPalette;
  end;


implementation


const
  Names16: array[0..15] of string = ('N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE',
    'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW');

{ TWindRoseSeries }

constructor TWindRoseSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
  FCaption := 'Series ' + IntToStr(Index + 1);
  FFillOpacity := 75;
end;

destructor TWindRoseSeries.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TWindRoseSeries.Assign(ASource: TPersistent);
begin
  if ASource is TWindRoseSeries then
  begin
    FFillOpacity := TWindRoseSeries(ASource).FFillOpacity;
    FValues.Clear;
    FValues.AddRange(TWindRoseSeries(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

function TWindRoseSeries.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TWindRoseSeries.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := 0;
end;

procedure TWindRoseSeries.SetValue(AIndex: Integer; const AValue: Double);
begin
  if AIndex < 0 then Exit;
  while FValues.Count <= AIndex do FValues.Add(0);
  FValues[AIndex] := Max(AValue, 0);
  Changed(False);
end;

function TWindRoseSeries.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(Max(AValue, 0));
  Changed(False);
end;

procedure TWindRoseSeries.SetData(const AA: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AA) do FValues.Add(Max(AA[I], 0));
  Changed(False);
end;

procedure TWindRoseSeries.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TWindRoseSeries.GetDataText: string;
var
  I: Integer;
  FS: TFormatSettings;
begin
  FS := TFormatSettings.Create('en-US');
  Result := '';
  for I := 0 to FValues.Count - 1 do
  begin
    if I > 0 then Result := Result + ';';
    Result := Result + FloatToStr(FValues[I], FS);
  end;
end;

procedure TWindRoseSeries.SetDataText(const AText: string);
var
  L: TStringList;
  I: Integer;
  FS: TFormatSettings;
begin
  FS := TFormatSettings.Create('en-US');
  L := TStringList.Create;
  try
    L.StrictDelimiter := True;
    L.Delimiter := ';';
    L.DelimitedText := AText;
    FValues.Clear;
    for I := 0 to L.Count - 1 do
      FValues.Add(Max(StrToFloatDef(Trim(L[I]), 0, FS), 0));
  finally
    L.Free;
  end;
  Changed(False);
end;

procedure TWindRoseSeries.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  Changed(False);
end;

{ TWindRoseItems }

constructor TWindRoseItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TWindRoseSeries);
end;

function TWindRoseItems.Add: TWindRoseSeries;
begin
  Result := TWindRoseSeries(inherited Add);
end;

function TWindRoseItems.GetItem(AIndex: Integer): TWindRoseSeries;
begin
  Result := TWindRoseSeries(inherited GetItem(AIndex));
end;

procedure TWindRoseItems.SetItem(AIndex: Integer; AValue: TWindRoseSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TWindRoseCtrl }

constructor TWindRoseCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TWindRoseItems.Create(Self);
  FSectorCount := 16;
  FSectorGap := 10;
  FStacked := True;
  FShowOutline := True;
  ShowLegend := True;
  ShowItemLabels := False;
  AutoRange := True;
  RingCount := 4;
  SpokeCount := 16;
  RingLabelAngle := 11.25;
  AngleLabels := alCompass;
  AngleStart := 0;
  AngleDirection := cdClockwise;
end;

destructor TWindRoseCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TWindRoseCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TWindRoseCtrl.SetItems(AValue: TWindRoseItems);
begin
  FItems.Assign(AValue);
end;

procedure TWindRoseCtrl.SetSectorCount(AValue: Integer);
begin
  FSectorCount := EnsureRange(AValue, 4, 72);
  Redraw;
end;

procedure TWindRoseCtrl.SetSectorGap(AValue: Integer);
begin
  FSectorGap := EnsureRange(AValue, 0, 60);
  Invalidate;
end;

procedure TWindRoseCtrl.SetStacked(AValue: Boolean);
begin
  FStacked := AValue;
  Redraw;
end;

procedure TWindRoseCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  if AValue and (RangeUnit = '') then RangeUnit := '%';
  Redraw;
end;

procedure TWindRoseCtrl.SetShowOutline(AValue: Boolean);
begin
  FShowOutline := AValue;
  Invalidate;
end;

procedure TWindRoseCtrl.SetColorMode(AValue: TWindRoseColorMode);
begin
  FColorMode := AValue;
  FStaticDirty := True;
  Invalidate;
end;

{ couleur effective d'une serie : palette du diagramme, ou degrade (fond -> 1re couleur de la palette) }
function TWindRoseCtrl.SeriesColor(AIdx: Integer): TColor;
begin
  if FColorMode = wcPalette then
    Result := FItems[AIdx].Color
  else
    Result := Blend(ColorBackCenter, PaletteColor(0),
      0.3 + 0.7 * AIdx / Max(FItems.Count - 1, 1));
end;

function TWindRoseCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := SeriesColor(AIndex);
end;

function TWindRoseCtrl.AddItem(const ACaption: string; AColor: TColor): TWindRoseSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TWindRoseCtrl.AddSample(AAngleDeg, AWeight: Double; ASeriesIndex: Integer);
var
  Sec: Integer;
begin
  while FItems.Count <= ASeriesIndex do FItems.Add;
  Sec := Round(Wrap360(AAngleDeg) / (360 / FSectorCount)) mod FSectorCount;
  FItems[ASeriesIndex].Data[Sec] := FItems[ASeriesIndex].Data[Sec] + AWeight;
end;

{ ---- valeurs ---- }

procedure TWindRoseCtrl.BeforeRender;
var
  I, J: Integer;
begin
  FTotal := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
      for J := 0 to FSectorCount - 1 do
        FTotal := FTotal + FItems[I].Data[J];
  inherited BeforeRender;
end;

function TWindRoseCtrl.ValueAt(AStep: TWindRoseSeries; ASector: Integer): Double;
begin
  Result := AStep.Data[ASector];
  if FShowPercent then
  begin
    if FTotal > 0 then Result := Result * 100 / FTotal else Result := 0;
  end;
end;

procedure TWindRoseCtrl.StackBounds(ASIdx, ASector: Integer; out AV0, AV1: Double);
var
  J: Integer;
begin
  AV0 := FEffMin;
  if FStacked then
    for J := 0 to ASIdx - 1 do
      if FItems[J].Visible then AV0 := AV0 + ValueAt(FItems[J], ASector);
  AV1 := AV0 + ValueAt(FItems[ASIdx], ASector);
end;

function TWindRoseCtrl.DataMaxRadius: Double;
var
  I, J: Integer;
  Tot, V: Double;
begin
  Result := -1;
  for J := 0 to FSectorCount - 1 do
  begin
    Tot := 0;
    for I := 0 to FItems.Count - 1 do
      if FItems[I].Visible then
      begin
        V := ValueAt(FItems[I], J);
        if FStacked then Tot := Tot + V else Tot := Max(Tot, V);
      end;
    if Tot > Result then Result := Tot;
  end;
end;

function TWindRoseCtrl.RadiusPx(AValue: Double): Single;
begin
  Result := (EnsureRange(AValue, FEffMin, FEffMax) - FEffMin) / (FEffMax - FEffMin) * FR;
end;

function TWindRoseCtrl.WedgePoly(ASector: Integer; AV0, AV1: Double): TArray<TPointF>;
var
  Step, Half, C, SD: Double;
  R0, R1: Single;
  Steps, K: Integer;
begin
  Step := 360 / FSectorCount;
  Half := Step / 2 * (1 - FSectorGap / 100);
  C := ASector * Step;
  R0 := RadiusPx(AV0);
  R1 := RadiusPx(AV1);
  Steps := Max(2, Ceil(2 * Half / 3));
  SetLength(Result, 2 * (Steps + 1));
  for K := 0 to Steps do
  begin
    SD := AngleStart + DirSign * (C - Half + 2 * Half * K / Steps);
    Result[K].X := PolarX(SD, R1);
    Result[K].Y := PolarY(SD, R1);
    Result[2 * Steps + 1 - K].X := PolarX(SD, R0);
    Result[2 * Steps + 1 - K].Y := PolarY(SD, R0);
  end;
end;

function TWindRoseCtrl.SectorName(ASector: Integer): string;
begin
  if (ASector * 16) mod FSectorCount = 0 then
    Result := Names16[(ASector * 16 div FSectorCount) mod 16]
  else
    Result := FormatFloat('0.#', ASector * 360 / FSectorCount) + #176;
end;

{ ---- survol ---- }

function TWindRoseCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  A, B, Step, Off, V0, V1: Double;
  Sec, I: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if not PointToData(AX, AY, A, B) then Exit;
  Step := 360 / FSectorCount;
  Sec := Round(A / Step) mod FSectorCount;
  Off := Abs(A - Sec * Step);
  if Off > 180 then Off := 360 - Off;
  if Off > Step / 2 * (1 - FSectorGap / 100) then Exit;
  for I := FItems.Count - 1 downto 0 do
  begin
    if not FItems[I].Visible then Continue;
    StackBounds(I, Sec, V0, V1);
    if (V1 > V0) and (B >= V0) and (B <= V1) then
    begin
      AIdx := I;
      ASub := Sec;
      Exit(True);
    end;
  end;
end;

function TWindRoseCtrl.HoverText(AIdx, ASub: Integer): string;
var
  U: string;
begin
  if (ASub < 0) or (ASub >= FSectorCount) then Exit(FItems[AIdx].DisplayName);
  if FShowPercent then U := '%' else U := RangeUnit;
  Result := Format('%s  -  %s : %s%s', [FItems[AIdx].DisplayName, SectorName(ASub),
    FormatFloat(RangeFormat, ValueAt(FItems[AIdx], ASub)), U]);
end;

{ ---- rendu ---- }

procedure TWindRoseCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  S, I, TH: Integer;
  V0, V1, Tip, V: Double;
  SD: Double;
  Txt: string;
  Fl: TChartFill;
  Ol: TChartStroke;

  procedure Outline(ASIdx, ASec: Integer; AColor: TColor; AWidth: Single);
  begin
    if (ASIdx < 0) or (ASIdx >= FItems.Count) or (ASec < 0) or (ASec >= FSectorCount) then Exit;
    StackBounds(ASIdx, ASec, V0, V1);
    if V1 <= V0 then Exit;
    ARenderer.Polygon(WedgePoly(ASec, V0, V1), NoFill, ChartStroke(AColor, AWidth));
  end;

begin
  for S := 0 to FSectorCount - 1 do
    for I := 0 to FItems.Count - 1 do
    begin
      if not FItems[I].Visible then Continue;
      StackBounds(I, S, V0, V1);
      if V1 <= V0 then Continue;
      Fl := ChartFill(SeriesColor(I), Round(255 * FItems[I].FillOpacity / 100));
      if FShowOutline then Ol := ChartStroke(Blend(SeriesColor(I), clBlack, 0.35), 1)
      else Ol := NoStroke;
      ARenderer.Polygon(WedgePoly(S, V0, V1), Fl, Ol);
    end;
  if (FHoverIdx <> FSelIdx) or (FHoverSub <> FSelSub) then
    Outline(FHoverIdx, FHoverSub, ColorBorder, 2);
  Outline(FSelIdx, FSelSub, ColorSelection, 3);

  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('0', Font);
    for S := 0 to FSectorCount - 1 do
    begin
      Tip := 0;
      for I := 0 to FItems.Count - 1 do
        if FItems[I].Visible then
        begin
          V := ValueAt(FItems[I], S);
          if FStacked then Tip := Tip + V else Tip := Max(Tip, V);
        end;
      if Tip <= 0 then Continue;
      SD := AngleStart + DirSign * S * 360 / FSectorCount;
      Txt := FormatFloat(RangeFormat, Tip);
      ARenderer.LabelText(PolarX(SD, RadiusPx(Tip) + 10) - ARenderer.TextWidth(Txt, Font) / 2,
        PolarY(SD, RadiusPx(Tip) + 10) - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

end.
