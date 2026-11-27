{******************************************************************************
 * Dergen.Chart.Series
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
unit Dergen.Chart.Series;

{ Socle des graphiques en SERIES sur un axe de categories (Delphi 10.2) : courbes, barres, aires
  TSeriesChart derive de TCartesianChart ; categories = etapes (StepLabels), une serie par element
  Items      : series TValueSeries ; AddItem(ACaption, AColor) puis AddData / SetData
               (une valeur par etape ; NaN = valeur manquante)
  StepLabels : etiquettes des etapes (axe des categories) ; a defaut 1, 2, 3...
  Descendants : TLineCtrl, TBarCtrl, TAreaCtrl (dessin, survol : Idx = serie, Sub = etape)
  Fonctions pour les descendants : StepCount, ValueAt (NaN si absente), Nz (0 si absente) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TValueSeries = class(TChartItem)
  private
    FValues: TList<Double>;
    function GetValue(AIndex: Integer): Double;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddData(const AValue: Double): Integer;
    procedure SetData(const AValues: array of Double);
    property Data[I: Integer]: Double read GetValue;
  end;

  TValueItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TValueSeries;
    procedure SetItem(AIndex: Integer; AValue: TValueSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TValueSeries;
    property Items[Index: Integer]: TValueSeries read GetItem write SetItem; default;
  end;

  TSeriesChart = class(TCartesianChart)
  private
    FStepLabels: TStringList;
    procedure SetItems(AValue: TValueItems);
    procedure SetStepLabels(AValue: TStrings);
    function GetStepLabels: TStrings;
    procedure StepLabelsChange(ASender: TObject);
  protected
    FItems: TValueItems;
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    function StepCount: Integer;
    { valeur de la serie K a l'etape S ; NaN si absente }
    function ValueAt(AK, AStep: Integer): Double;
    { idem, 0 si absente }
    function Nz(AK, AStep: Integer): Double;
    { etendue (min, max) des valeurs des series visibles, hors NaN }
    procedure ValueExtent(out AMin, AMax: Double);
    procedure DataRange(out AMin, AMax: Double); override;
    { texte de survol commun : serie, etape, valeur }
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TValueSeries;
  published
    property Items: TValueItems read FItems write SetItems;
    property StepLabels: TStrings read GetStepLabels write SetStepLabels;
  end;

{ spline de Catmull-Rom passant par les points P (ASub segments par intervalle) ; coordonnees ecran }
function ChartSpline(const AP: array of TPointF; ASub: Integer = 8): TArray<TPointF>;

implementation

function ChartSpline(const AP: array of TPointF; ASub: Integer): TArray<TPointF>;
var
  I, J, N: Integer;
  P0, P1, P2, P3: TPointF;
  T, T2, T3: Single;
begin
  N := Length(AP);
  if N < 3 then
  begin
    SetLength(Result, N);
    for I := 0 to N - 1 do
      Result[I] := AP[I];
    Exit;
  end;
  if ASub < 1 then ASub := 1;
  SetLength(Result, (N - 1) * ASub + 1);
  for I := 0 to N - 2 do
  begin
    P0 := AP[Max(I - 1, 0)];
    P1 := AP[I];
    P2 := AP[I + 1];
    P3 := AP[Min(I + 2, N - 1)];
    for J := 0 to ASub - 1 do
    begin
      T := J / ASub;
      T2 := T * T;
      T3 := T2 * T;
      Result[I * ASub + J].X := 0.5 * (2 * P1.X + (P2.X - P0.X) * T +
        (2 * P0.X - 5 * P1.X + 4 * P2.X - P3.X) * T2 + (3 * P1.X - P0.X - 3 * P2.X + P3.X) * T3);
      Result[I * ASub + J].Y := 0.5 * (2 * P1.Y + (P2.Y - P0.Y) * T +
        (2 * P0.Y - 5 * P1.Y + 4 * P2.Y - P3.Y) * T2 + (3 * P1.Y - P0.Y - 3 * P2.Y + P3.Y) * T3);
    end;
  end;
  Result[High(Result)] := AP[N - 1];
end;

{ TValueSeries }

constructor TValueSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
end;

destructor TValueSeries.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TValueSeries.Assign(ASource: TPersistent);
begin
  if ASource is TValueSeries then
  begin
    FValues.Clear;
    FValues.AddRange(TValueSeries(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure TValueSeries.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TValueSeries.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TValueSeries.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := NaN;
end;

function TValueSeries.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure TValueSeries.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

{ TValueItems }

constructor TValueItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TValueSeries);
end;

function TValueItems.Add: TValueSeries;
begin
  Result := TValueSeries(inherited Add);
end;

function TValueItems.GetItem(AIndex: Integer): TValueSeries;
begin
  Result := TValueSeries(inherited GetItem(AIndex));
end;

procedure TValueItems.SetItem(AIndex: Integer; AValue: TValueSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TSeriesChart }

constructor TSeriesChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TValueItems.Create(Self);
  FStepLabels := TStringList.Create;
  FStepLabels.OnChange := StepLabelsChange;
end;

destructor TSeriesChart.Destroy;
begin
  FStepLabels.OnChange := nil;
  FStepLabels.Free;
  FItems.Free;
  inherited Destroy;
end;

function TSeriesChart.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TSeriesChart.SetItems(AValue: TValueItems);
begin
  FItems.Assign(AValue);
end;

function TSeriesChart.GetStepLabels: TStrings;
begin
  Result := FStepLabels;
end;

procedure TSeriesChart.SetStepLabels(AValue: TStrings);
begin
  FStepLabels.Assign(AValue);
end;

procedure TSeriesChart.StepLabelsChange(ASender: TObject);
begin
  FStaticDirty := True;
  Redraw;
end;

function TSeriesChart.AddItem(const ACaption: string; AColor: TColor): TValueSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TSeriesChart.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function TSeriesChart.StepCount: Integer;
var
  I: Integer;
begin
  Result := FStepLabels.Count;
  for I := 0 to FItems.Count - 1 do
    Result := Max(Result, FItems[I].DataCount);
end;

function TSeriesChart.CategoryCount: Integer;
begin
  Result := StepCount;
end;

function TSeriesChart.CategoryLabel(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < FStepLabels.Count) and (FStepLabels[AIndex] <> '') then
    Result := FStepLabels[AIndex]
  else
    Result := IntToStr(AIndex + 1);
end;

function TSeriesChart.ValueAt(AK, AStep: Integer): Double;
begin
  if (AK >= 0) and (AK < FItems.Count) then Result := FItems[AK].Data[AStep] else Result := NaN;
end;

function TSeriesChart.Nz(AK, AStep: Integer): Double;
begin
  Result := ValueAt(AK, AStep);
  if IsNaN(Result) then Result := 0;
end;

procedure TSeriesChart.ValueExtent(out AMin, AMax: Double);
var
  K, S: Integer;
  V: Double;
  Any: Boolean;
begin
  AMin := 0;
  AMax := 1;
  Any := False;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for S := 0 to FItems[K].DataCount - 1 do
    begin
      V := FItems[K].Data[S];
      if IsNaN(V) then Continue;
      if Any then
      begin
        AMin := Min(AMin, V);
        AMax := Max(AMax, V);
      end
      else
      begin
        AMin := V;
        AMax := V;
        Any := True;
      end;
    end;
  end;
  if AMax - AMin < 1E-12 then AMax := AMin + 1;
end;

procedure TSeriesChart.DataRange(out AMin, AMax: Double);
begin
  ValueExtent(AMin, AMax);
end;

function TSeriesChart.HoverText(AIdx, ASub: Integer): string;
var
  V: Double;
begin
  Result := FItems[AIdx].DisplayName;
  if (ASub >= 0) and (ASub < StepCount) then
  begin
    V := ValueAt(AIdx, ASub);
    if IsNaN(V) then
      Result := Result + ' (' + CategoryLabel(ASub) + ') : -'
    else
      Result := Result + ' (' + CategoryLabel(ASub) + ') : ' + FormatValue(V);
  end;
end;

end.
