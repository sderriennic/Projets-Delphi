{******************************************************************************
 * Dergen.Chart.Stats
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
unit Dergen.Chart.Stats;

{ Statistiques et densites communes aux graphiques de distribution (Violin, Ridgeline)
  TDistributionGroup : groupe d'echantillons (AddData / SetData / Data[I], NaN ignore)
                       Count, Minimum, Maximum, Mean, StdDev, Median, Quantile(P)
  TDistributionItems : collection de groupes
  BuildDensities     : estimation de densite par noyau gaussien pour chaque groupe
  TDensityScale      : dsEach (chaque courbe a la meme hauteur max) ou dsShared (echelle commune) }

interface

uses
  System.SysUtils, System.Classes, System.Math, System.Generics.Collections,
  Vcl.Graphics, Dergen.Chart.Base;

type
  TDensityScale = (dsEach, dsShared);

  TDistributionGroup = class(TChartItem)
  private
    FValues: TList<Double>;
    FSorted: TArray<Double>;
    FMean, FSD: Double;
    FDirty: Boolean;
    procedure Prepare;
    function GetValue(AIndex: Integer): Double;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddData(const AValue: Double): Integer;
    procedure SetData(const AValues: array of Double);
    { statistiques sur les valeurs non NaN (NaN si le groupe est vide) }
    function Count: Integer;
    function Minimum: Double;
    function Maximum: Double;
    function Mean: Double;
    function StdDev: Double;
    function Median: Double;
    function Quantile(AP: Double): Double;
    { densite (noyau gaussien) ; renvoie la largeur de bande utilisee (0 = bande automatique) }
    function Density(ABandwidth: Double; ASamples: Integer; ACut: Double;
      out ALo, AHi: Double; out ADens: TArray<Double>): Double;
    property Data[I: Integer]: Double read GetValue;
  end;

  TDistributionItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TDistributionGroup;
    procedure SetItem(AIndex: Integer; AValue: TDistributionGroup);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TDistributionGroup;
    property Items[Index: Integer]: TDistributionGroup read GetItem write SetItem; default;
  end;

procedure BuildDensities(AItems: TDistributionItems; ABandwidth: Double; ASamples: Integer;
  out ALo, AHi: TArray<Double>; out ADens: TArray<TArray<Double>>;
  out APeak: TArray<Double>; out AGlobalPeak: Double);

{ densite interpolee en V (0 hors de [ALo, AHi]) }
function InterpDensity(const ADens: TArray<Double>; ALo, AHi, AValue: Double): Double;

implementation


{ TDistributionGroup }

constructor TDistributionGroup.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
  FDirty := True;
end;

destructor TDistributionGroup.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TDistributionGroup.Assign(ASource: TPersistent);
begin
  if ASource is TDistributionGroup then
  begin
    FValues.Clear;
    FValues.AddRange(TDistributionGroup(ASource).FValues);
    FDirty := True;
  end;
  inherited Assign(ASource);
end;

procedure TDistributionGroup.ClearData;
begin
  FValues.Clear;
  FDirty := True;
  Changed(False);
end;

function TDistributionGroup.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TDistributionGroup.GetValue(AIndex: Integer): Double;
begin
  Result := FValues[AIndex];
end;

function TDistributionGroup.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  FDirty := True;
  Changed(False);
end;

procedure TDistributionGroup.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  FDirty := True;
  Changed(False);
end;

procedure TDistributionGroup.Prepare;
var
  I, N: Integer;
  S, SS: Double;
begin
  if not FDirty then Exit;
  SetLength(FSorted, FValues.Count);
  N := 0;
  for I := 0 to FValues.Count - 1 do
    if not IsNaN(FValues[I]) then
    begin
      FSorted[N] := FValues[I];
      Inc(N);
    end;
  SetLength(FSorted, N);
  if N > 1 then TArray.Sort<Double>(FSorted);
  S := 0;
  for I := 0 to N - 1 do
    S := S + FSorted[I];
  if N > 0 then FMean := S / N else FMean := NaN;
  SS := 0;
  for I := 0 to N - 1 do
    SS := SS + Sqr(FSorted[I] - FMean);
  if N > 1 then FSD := Sqrt(SS / (N - 1)) else FSD := 0;
  FDirty := False;
end;

function TDistributionGroup.Count: Integer;
begin
  Prepare;
  Result := Length(FSorted);
end;

function TDistributionGroup.Minimum: Double;
begin
  Prepare;
  if Length(FSorted) = 0 then Result := NaN else Result := FSorted[0];
end;

function TDistributionGroup.Maximum: Double;
begin
  Prepare;
  if Length(FSorted) = 0 then Result := NaN else Result := FSorted[High(FSorted)];
end;

function TDistributionGroup.Mean: Double;
begin
  Prepare;
  Result := FMean;
end;

function TDistributionGroup.StdDev: Double;
begin
  Prepare;
  if Length(FSorted) = 0 then Result := NaN else Result := FSD;
end;

function TDistributionGroup.Median: Double;
begin
  Result := Quantile(0.5);
end;

function TDistributionGroup.Quantile(AP: Double): Double;
var
  N: Integer;
  Pos, F: Double;
  I: Integer;
begin
  Prepare;
  N := Length(FSorted);
  if N = 0 then Exit(NaN);
  Pos := EnsureRange(AP, 0, 1) * (N - 1);
  I := Floor(Pos);
  F := Pos - I;
  if I >= N - 1 then Result := FSorted[N - 1]
  else Result := FSorted[I] + (FSorted[I + 1] - FSorted[I]) * F;
end;

function TDistributionGroup.Density(ABandwidth: Double; ASamples: Integer; ACut: Double;
  out ALo, AHi: Double; out ADens: TArray<Double>): Double;
var
  N, J, I: Integer;
  BW, S, X, Z, Sum, Norm: Double;
begin
  Prepare;
  N := Length(FSorted);
  ALo := 0;
  AHi := 1;
  SetLength(ADens, 0);
  Result := 0;
  if N = 0 then Exit;
  ASamples := Max(ASamples, 8);
  BW := ABandwidth;
  if BW <= 0 then
  begin
    S := Min(FSD, (Quantile(0.75) - Quantile(0.25)) / 1.34);
    if S <= 0 then S := FSD;
    if S <= 0 then S := 1;
    BW := 0.9 * S * Power(N, -0.2);
  end;
  Result := BW;
  ALo := FSorted[0] - ACut * BW;
  AHi := FSorted[N - 1] + ACut * BW;
  SetLength(ADens, ASamples);
  Norm := 1 / (N * BW * Sqrt(2 * Pi));
  for J := 0 to ASamples - 1 do
  begin
    X := ALo + (AHi - ALo) * J / (ASamples - 1);
    Sum := 0;
    for I := 0 to N - 1 do
    begin
      Z := (X - FSorted[I]) / BW;
      if Abs(Z) < 6 then Sum := Sum + Exp(-0.5 * Z * Z);
    end;
    ADens[J] := Sum * Norm;
  end;
end;

{ TDistributionItems }

constructor TDistributionItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TDistributionGroup);
end;

function TDistributionItems.Add: TDistributionGroup;
begin
  Result := TDistributionGroup(inherited Add);
end;

function TDistributionItems.GetItem(AIndex: Integer): TDistributionGroup;
begin
  Result := TDistributionGroup(inherited GetItem(AIndex));
end;

procedure TDistributionItems.SetItem(AIndex: Integer; AValue: TDistributionGroup);
begin
  inherited SetItem(AIndex, AValue);
end;

{ fonctions communes }

procedure BuildDensities(AItems: TDistributionItems; ABandwidth: Double; ASamples: Integer;
  out ALo, AHi: TArray<Double>; out ADens: TArray<TArray<Double>>;
  out APeak: TArray<Double>; out AGlobalPeak: Double);
var
  G, J: Integer;
begin
  SetLength(ALo, AItems.Count);
  SetLength(AHi, AItems.Count);
  SetLength(ADens, AItems.Count);
  SetLength(APeak, AItems.Count);
  AGlobalPeak := 0;
  for G := 0 to AItems.Count - 1 do
  begin
    APeak[G] := 0;
    if not AItems[G].Visible then
    begin
      SetLength(ADens[G], 0);
      Continue;
    end;
    AItems[G].Density(ABandwidth, ASamples, 2.5, ALo[G], AHi[G], ADens[G]);
    for J := 0 to High(ADens[G]) do
      APeak[G] := Max(APeak[G], ADens[G][J]);
    AGlobalPeak := Max(AGlobalPeak, APeak[G]);
  end;
end;

function InterpDensity(const ADens: TArray<Double>; ALo, AHi, AValue: Double): Double;
var
  N, J: Integer;
  T, F: Double;
begin
  N := Length(ADens);
  if (N < 2) or (AValue < ALo) or (AValue > AHi) then Exit(0);
  T := (AValue - ALo) / (AHi - ALo) * (N - 1);
  J := Min(Floor(T), N - 2);
  F := T - J;
  Result := ADens[J] + (ADens[J + 1] - ADens[J]) * F;
end;

end.
