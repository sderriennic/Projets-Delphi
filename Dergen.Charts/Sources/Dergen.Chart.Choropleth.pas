{******************************************************************************
 * Dergen.Chart.Choropleth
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
unit Dergen.Chart.Choropleth;

{ TChoroplethCtrl - carte choroplethe du monde (Delphi 10.2), base sur Dergen.Chart.Base
  Items : une valeur par pays (TChoroItem) ; AddItem(ARegion, AValue) : ARegion = code ISO 3166 a 3 lettres
          (FRA, USA, BRA...) ou nom anglais du pays (France, Brazil...) ; sans correspondance : ignore
  AddRegion(ALabel, AValue) : idem, pour l'alimentation des donnees
  Carte integree : contours simplifies de ~180 pays (Dergen.Chart.GeoData), projection Equal Earth ;
  LoadGeoJSON / LoadGeoJSONFile : remplace la carte par un GeoJSON (Polygon / MultiPolygon ; id ou
  properties.name servent a la correspondance) ; ResetMap : revient a la carte integree
  Projection : cpEqualEarth (aires fidelles, par defaut) ou cpEquirectangular
  ColorLow / ColorHigh : couleurs des valeurs minimale / maximale (degrade) ; clNone = automatique (palette du diagramme) ;
  ClassPalette : en mode Classes, une couleur de la palette par classe ; NoDataColor : pays sans valeur
  OceanColor : fond de la carte ; ShowGraticule : meridiens et paralleles tous les 30 degres
  Classes : 0 = degrade continu ; N >= 2 = N classes de couleur (carte par classes)
  RangeMin / RangeMax / AutoRange : bornes de l'echelle ; ShowScale : barre d'echelle sous la carte
  RangeFormat / RangeUnit : format des valeurs
  ShowItemLabels : code du pays ecrit sur les pays assez grands
  Survol : Idx = element (pays), Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  System.JSON,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.GeoData;

type
  TChoroProjection = (cpEqualEarth, cpEquirectangular);

  TChoroItem = class(TChartItem)
  private
    FValue: Double;
    procedure SetValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Value: Double read FValue write SetValue;
  end;

  TChoroItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TChoroItem;
    procedure SetItem(AIndex: Integer; AValue: TChoroItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TChoroItem;
    property Items[Index: Integer]: TChoroItem read GetItem write SetItem; default;
  end;

  TGeoRing = TArray<TPointF>;

  TGeoRegion = record
    Iso, Name: string;
    Lon, Lat: TArray<TArray<Double>>;      // anneaux en degres (pour reprojeter)
    Rings: TArray<TGeoRing>;               // anneaux projetes (plan de la projection)
    Item: Integer;                         // element de Items associe, -1 si aucun
  end;

  TChoroplethCtrl = class(TChartBase)
  private
    FItems: TChoroItems;
    FProjection: TChoroProjection;
    FColorLow, FColorHigh, FNoDataColor, FOceanColor: TColor;
    FClasses: Integer;
    FClassPalette: Boolean;
    FShowGraticule, FShowScale, FAutoRange: Boolean;
    FRangeMin, FRangeMax: Double;
    FRange, FUnit: string;
    FRegions: TArray<TGeoRegion>;
    FDirty: Boolean;
    FLo, FHi: Double;
    FPlot: TRectF;
    FBox: TRectF;
    FSc, FOx, FOy: Double;
    procedure SetItems(AValue: TChoroItems);
    procedure SetProjection(AValue: TChoroProjection);
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    procedure SetNoDataColor(AValue: TColor);
    procedure SetOceanColor(AValue: TColor);
    procedure SetClasses(AValue: Integer);
    procedure SetClassPalette(AValue: Boolean);
    procedure SetShowGraticule(AValue: Boolean);
    procedure SetShowScale(AValue: Boolean);
    procedure SetAutoRange(AValue: Boolean);
    procedure SetRangeMin(const AValue: Double);
    procedure SetRangeMax(const AValue: Double);
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    function Proj(const ALon, ALat: Double): TPointF;
    function Scr(const AP: TPointF): TPointF;
    procedure Reproject;
    procedure LoadBuiltIn;
    procedure AddGeo(const AIso, AName: string; const ALon, ALat: TArray<TArray<Double>>);
    procedure Build;
    function FindRegion(const ALabel: string): Integer;
    function ColorFor(const AValue: Double): TColor;
    function LowColor: TColor;
    function HighColor: TColor;
    function ClassColor(AClass: Integer): TColor;
    function FormatV(const AValue: Double): string;
    function RingPath(const ARing: TGeoRing): TArray<TPointF>;
    function InRing(const ARing: TGeoRing; AX, AY: Single): Boolean;
    function Sphere: TArray<TPointF>;
    procedure DrawGraticule(ARenderer: TChartRenderer);
    procedure DrawScale(ARenderer: TChartRenderer);
    function RegionOfItem(AItem: Integer): Integer;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
    function LegendSwatch(AIndex: Integer): TColor; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ARegion: string; AValue: Double; AColor: TColor = clNone): TChoroItem;
    procedure AddRegion(const ALabel: string; const AValue: Double);
    procedure LoadGeoJSON(const AJson: string);
    procedure LoadGeoJSONFile(const AFileName: string);
    procedure ResetMap;
  published
    property Items: TChoroItems read FItems write SetItems;
    property Projection: TChoroProjection read FProjection write SetProjection default cpEqualEarth;
    property ColorLow: TColor read FColorLow write SetColorLow default clNone;
    property ColorHigh: TColor read FColorHigh write SetColorHigh default clNone;
    property NoDataColor: TColor read FNoDataColor write SetNoDataColor default $E2E2E2;
    property OceanColor: TColor read FOceanColor write SetOceanColor default $F9F1E6;
    property Classes: Integer read FClasses write SetClasses default 0;
    property ClassPalette: Boolean read FClassPalette write SetClassPalette default False;
    property ShowGraticule: Boolean read FShowGraticule write SetShowGraticule default True;
    property ShowScale: Boolean read FShowScale write SetShowScale default True;
    property AutoRange: Boolean read FAutoRange write SetAutoRange default True;
    property RangeMin: Double read FRangeMin write SetRangeMin;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property RangeFormat: string read FRange write SetRangeFormat;
    property RangeUnit: string read FUnit write SetRangeUnit;
  end;

implementation

const
  LatLow = -58;
  LatHigh = 84;

{ TChoroItem }

constructor TChoroItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TChoroItem.Assign(ASource: TPersistent);
begin
  if ASource is TChoroItem then
    FValue := TChoroItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TChoroItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TChoroItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TChoroItem.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

{ TChoroItems }

constructor TChoroItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TChoroItem);
end;

function TChoroItems.Add: TChoroItem;
begin
  Result := TChoroItem(inherited Add);
end;

function TChoroItems.GetItem(AIndex: Integer): TChoroItem;
begin
  Result := TChoroItem(inherited GetItem(AIndex));
end;

procedure TChoroItems.SetItem(AIndex: Integer; AValue: TChoroItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TChoroplethCtrl }

constructor TChoroplethCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TChoroItems.Create(Self);
  FProjection := cpEqualEarth;
  FColorLow := clNone;
  FColorHigh := clNone;
  FNoDataColor := $E2E2E2;
  FOceanColor := $F9F1E6;
  FShowGraticule := True;
  FShowScale := True;
  FAutoRange := True;
  FRangeMax := 100;
  FRange := '0.##';
  FDirty := True;
  { les pays ne sont pas listes dans la legende : l'echelle de couleurs la remplace }
  ShowLegend := False;
  LoadBuiltIn;
end;

destructor TChoroplethCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TChoroplethCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TChoroplethCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TChoroplethCtrl.SetItems(AValue: TChoroItems);
begin
  FItems.Assign(AValue);
end;

procedure TChoroplethCtrl.SetProjection(AValue: TChoroProjection);
begin
  if AValue = FProjection then Exit;
  FProjection := AValue;
  Reproject;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetNoDataColor(AValue: TColor);
begin
  FNoDataColor := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetOceanColor(AValue: TColor);
begin
  FOceanColor := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetClassPalette(AValue: Boolean);
begin
  FClassPalette := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetClasses(AValue: Integer);
begin
  if AValue < 2 then AValue := 0;
  FClasses := Min(AValue, 12);
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetShowGraticule(AValue: Boolean);
begin
  FShowGraticule := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetShowScale(AValue: Boolean);
begin
  FShowScale := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetAutoRange(AValue: Boolean);
begin
  FAutoRange := AValue;
  FDirty := True;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetRangeMin(const AValue: Double);
begin
  FRangeMin := AValue;
  FDirty := True;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  FDirty := True;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetRangeFormat(const AValue: string);
begin
  FRange := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.SetRangeUnit(const AValue: string);
begin
  FUnit := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TChoroplethCtrl.FormatV(const AValue: Double): string;
begin
  Result := FormatFloat(FRange, AValue);
  if FUnit <> '' then Result := Result + ' ' + FUnit;
end;

{ ---- donnees ---- }

function TChoroplethCtrl.AddItem(const ARegion: string; AValue: Double; AColor: TColor): TChoroItem;
begin
  Result := FItems.Add;
  Result.Caption := ARegion;
  Result.Value := AValue;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TChoroplethCtrl.AddRegion(const ALabel: string; const AValue: Double);
begin
  AddItem(Trim(ALabel), AValue);
end;

function TChoroplethCtrl.FindRegion(const ALabel: string): Integer;
var
  I: Integer;
  S: string;
begin
  Result := -1;
  S := Trim(ALabel);
  if S = '' then Exit;
  for I := 0 to High(FRegions) do
    if SameText(FRegions[I].Iso, S) then Exit(I);
  for I := 0 to High(FRegions) do
    if SameText(FRegions[I].Name, S) then Exit(I);
end;

function TChoroplethCtrl.RegionOfItem(AItem: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FRegions) do
    if FRegions[I].Item = AItem then Exit(I);
end;

procedure TChoroplethCtrl.Build;
var
  I, J: Integer;
  Any: Boolean;
begin
  FDirty := False;
  for J := 0 to High(FRegions) do
    FRegions[J].Item := -1;
  Any := False;
  FLo := 0;
  FHi := 1;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    J := FindRegion(FItems[I].Caption);
    if J < 0 then Continue;
    FRegions[J].Item := I;
    if Any then
    begin
      FLo := Min(FLo, FItems[I].Value);
      FHi := Max(FHi, FItems[I].Value);
    end
    else
    begin
      FLo := FItems[I].Value;
      FHi := FItems[I].Value;
      Any := True;
    end;
  end;
  if not FAutoRange then
  begin
    FLo := FRangeMin;
    FHi := FRangeMax;
  end;
  if FHi - FLo < 1E-12 then FHi := FLo + 1;
end;

procedure TChoroplethCtrl.BeforeRender;
begin
  if FDirty then Build;
end;

{ ---- geometrie ---- }

{ coordonnees dans le plan de la projection (x vers la droite, y vers le haut) }
function TChoroplethCtrl.Proj(const ALon, ALat: Double): TPointF;
const
  A1 = 1.340264;
  A2 = -0.081106;
  A3 = 0.000893;
  A4 = 0.003796;
var
  L, P, Th, T2, T6: Double;
begin
  L := ALon * Pi / 180;
  P := ALat * Pi / 180;
  if FProjection = cpEquirectangular then
    Exit(PointF(L, P));
  Th := ArcSin(Sqrt(3) / 2 * Sin(P));
  T2 := Sqr(Th);
  T6 := T2 * T2 * T2;
  Result.X := 2 * Sqrt(3) * L * Cos(Th) / (3 * (9 * A4 * T6 * T2 + 7 * A3 * T6 + 3 * A2 * T2 + A1));
  Result.Y := Th * (A1 + A2 * T2 + T6 * (A3 + A4 * T2));
end;

function TChoroplethCtrl.Scr(const AP: TPointF): TPointF;
begin
  Result := PointF(FOx + AP.X * FSc, FOy - AP.Y * FSc);
end;

procedure TChoroplethCtrl.AddGeo(const AIso, AName: string; const ALon, ALat: TArray<TArray<Double>>);
var
  N: Integer;
begin
  N := Length(FRegions);
  SetLength(FRegions, N + 1);
  FRegions[N].Iso := AIso;
  FRegions[N].Name := AName;
  FRegions[N].Lon := ALon;
  FRegions[N].Lat := ALat;
  FRegions[N].Item := -1;
end;

procedure TChoroplethCtrl.Reproject;
var
  J, K, I: Integer;
  MinX, MaxX, MinY, MaxY: Double;
  P: TPointF;
  S: TArray<TPointF>;
begin
  for J := 0 to High(FRegions) do
  begin
    SetLength(FRegions[J].Rings, Length(FRegions[J].Lon));
    for K := 0 to High(FRegions[J].Lon) do
    begin
      SetLength(FRegions[J].Rings[K], Length(FRegions[J].Lon[K]));
      for I := 0 to High(FRegions[J].Lon[K]) do
        FRegions[J].Rings[K][I] := Proj(FRegions[J].Lon[K][I], FRegions[J].Lat[K][I]);
    end;
  end;
  { cadre de la carte : contour de la sphere entre LatLow et LatHigh }
  S := Sphere;
  MinX := S[0].X;
  MaxX := S[0].X;
  MinY := S[0].Y;
  MaxY := S[0].Y;
  for I := 1 to High(S) do
  begin
    P := S[I];
    MinX := Min(MinX, P.X);
    MaxX := Max(MaxX, P.X);
    MinY := Min(MinY, P.Y);
    MaxY := Max(MaxY, P.Y);
  end;
  FBox := RectF(MinX, MinY, MaxX, MaxY);
end;

{ contour de la zone cartographiee, sens horaire, echantillonne tous les 3 degres }
function TChoroplethCtrl.Sphere: TArray<TPointF>;
var
  N, Lon, Lat: Integer;
begin
  SetLength(Result, 0);
  N := 0;
  SetLength(Result, 4 * 130);
  Lon := -180;
  while Lon <= 180 do
  begin
    Result[N] := Proj(Lon, LatHigh);
    Inc(N);
    Inc(Lon, 3);
  end;
  Lat := LatHigh;
  while Lat >= LatLow do
  begin
    Result[N] := Proj(180, Lat);
    Inc(N);
    Dec(Lat, 3);
  end;
  Lon := 180;
  while Lon >= -180 do
  begin
    Result[N] := Proj(Lon, LatLow);
    Inc(N);
    Dec(Lon, 3);
  end;
  Lat := LatLow;
  while Lat <= LatHigh do
  begin
    Result[N] := Proj(-180, Lat);
    Inc(N);
    Inc(Lat, 3);
  end;
  SetLength(Result, N);
end;

procedure TChoroplethCtrl.DoLayout;
var
  M, ScaleRoom: Single;
  W, H: Double;
begin
  M := BorderWidth + 10;
  ScaleRoom := 0;
  if FShowScale then ScaleRoom := FRenderer.TextHeight('Ag', Font) + 26;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M - ScaleRoom);
  if FPlot.Right - FPlot.Left < 40 then FPlot.Right := FPlot.Left + 40;
  if FPlot.Bottom - FPlot.Top < 40 then FPlot.Bottom := FPlot.Top + 40;
  W := Max(FBox.Right - FBox.Left, 1E-9);
  H := Max(FBox.Bottom - FBox.Top, 1E-9);
  FSc := Min((FPlot.Right - FPlot.Left) / W, (FPlot.Bottom - FPlot.Top) / H);
  FOx := (FPlot.Left + FPlot.Right) / 2 - (FBox.Left + FBox.Right) / 2 * FSc;
  FOy := (FPlot.Top + FPlot.Bottom) / 2 + (FBox.Top + FBox.Bottom) / 2 * FSc;
end;

procedure TChoroplethCtrl.LoadBuiltIn;
var
  I, N, P, Q, V, Cnt: Integer;
  Txt, Rec, Ring, Iso, Nm: string;
  Lon, Lat: TArray<TArray<Double>>;
  Xs, Ys: TArray<Double>;
  Parts: TStringList;
  Cx, Cy, K: Integer;
  Nums: TStringList;
begin
  SetLength(FRegions, 0);
  Parts := TStringList.Create;
  Nums := TStringList.Create;
  try
    Parts.Delimiter := ';';
    Parts.StrictDelimiter := True;
    Nums.Delimiter := ',';
    Nums.StrictDelimiter := True;
    I := 0;
    while I < ChartGeoLineCount do
    begin
      Rec := ChartGeoLines[I];
      Inc(I);
      while (I < ChartGeoLineCount) and (Copy(ChartGeoLines[I], 1, 1) = '+') do
      begin
        Rec := Rec + Copy(ChartGeoLines[I], 2, MaxInt);
        Inc(I);
      end;
      P := Pos('|', Rec);
      Iso := Copy(Rec, 1, P - 1);
      Txt := Copy(Rec, P + 1, MaxInt);
      Q := Pos('|', Txt);
      Nm := Copy(Txt, 1, Q - 1);
      Ring := Copy(Txt, Q + 1, MaxInt);
      Parts.DelimitedText := Ring;
      SetLength(Lon, Parts.Count);
      SetLength(Lat, Parts.Count);
      for N := 0 to Parts.Count - 1 do
      begin
        Nums.DelimitedText := Parts[N];
        Cnt := Nums.Count div 2;
        SetLength(Xs, Cnt);
        SetLength(Ys, Cnt);
        Cx := 0;
        Cy := 0;
        K := 0;
        while K < Cnt do
        begin
          V := StrToInt(Nums[2 * K]);
          Cx := Cx + V;
          V := StrToInt(Nums[2 * K + 1]);
          Cy := Cy + V;
          Xs[K] := Cx / 10 - 180;
          Ys[K] := Cy / 10 - 90;
          Inc(K);
        end;
        Lon[N] := Copy(Xs);
        Lat[N] := Copy(Ys);
      end;
      AddGeo(Iso, Nm, Lon, Lat);
    end;
  finally
    Nums.Free;
    Parts.Free;
  end;
  Reproject;
  FDirty := True;
end;

procedure TChoroplethCtrl.ResetMap;
begin
  LoadBuiltIn;
  FStaticDirty := True;
  Redraw;
end;

{ valeur texte de la cle AKey d'un objet JSON ('' si absente) }
function JsonStr(AObj: TJSONValue; const AKey: string): string;
var
  V: TJSONValue;
begin
  Result := '';
  if AObj is TJSONObject then
  begin
    V := TJSONObject(AObj).GetValue(AKey);
    if V <> nil then Result := V.Value;
  end;
end;

procedure TChoroplethCtrl.LoadGeoJSON(const AJson: string);
var
  Root, Feat, Geo: TJSONValue;
  Feats, Polys, Ring, Pt: TJSONArray;
  I, J, K, N: Integer;
  Iso, Nm, GType: string;
  Lon, Lat: TArray<TArray<Double>>;
  Coords: TJSONArray;
  PolyList: TList<TJSONArray>;
begin
  Root := TJSONObject.ParseJSONValue(AJson);
  if Root = nil then raise Exception.Create('GeoJSON invalide');
  PolyList := TList<TJSONArray>.Create;
  try
    if not (Root is TJSONObject) then raise Exception.Create('GeoJSON invalide');
    Feats := TJSONObject(Root).GetValue('features') as TJSONArray;
    if Feats = nil then raise Exception.Create('GeoJSON : pas de "features"');
    SetLength(FRegions, 0);
    for I := 0 to Feats.Count - 1 do
    begin
      Feat := Feats.Items[I];
      if not (Feat is TJSONObject) then Continue;
      Iso := JsonStr(Feat, 'id');
      Nm := JsonStr(TJSONObject(Feat).GetValue('properties'), 'name');
      Geo := TJSONObject(Feat).GetValue('geometry');
      if Geo = nil then Continue;
      GType := JsonStr(Geo, 'type');
      Coords := TJSONObject(Geo).GetValue('coordinates') as TJSONArray;
      if Coords = nil then Continue;
      PolyList.Clear;
      if GType = 'Polygon' then
        PolyList.Add(Coords)
      else if GType = 'MultiPolygon' then
        for J := 0 to Coords.Count - 1 do
          PolyList.Add(Coords.Items[J] as TJSONArray)
      else
        Continue;
      SetLength(Lon, PolyList.Count);
      SetLength(Lat, PolyList.Count);
      for J := 0 to PolyList.Count - 1 do
      begin
        Polys := PolyList[J];
        Ring := Polys.Items[0] as TJSONArray;
        N := Ring.Count;
        SetLength(Lon[J], N);
        SetLength(Lat[J], N);
        for K := 0 to N - 1 do
        begin
          Pt := Ring.Items[K] as TJSONArray;
          Lon[J][K] := (Pt.Items[0] as TJSONNumber).AsDouble;
          Lat[J][K] := (Pt.Items[1] as TJSONNumber).AsDouble;
        end;
      end;
      AddGeo(Iso, Nm, Lon, Lat);
    end;
  finally
    PolyList.Free;
    Root.Free;
  end;
  Reproject;
  FDirty := True;
  FStaticDirty := True;
  Redraw;
end;

procedure TChoroplethCtrl.LoadGeoJSONFile(const AFileName: string);
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    L.LoadFromFile(AFileName, TEncoding.UTF8);
    LoadGeoJSON(L.Text);
  finally
    L.Free;
  end;
end;

{ ---- couleurs ---- }

function TChoroplethCtrl.ColorFor(const AValue: Double): TColor;
var
  T: Double;
  C: Integer;
begin
  C := 0;
  T := EnsureRange((AValue - FLo) / (FHi - FLo), 0, 1);
  if FClasses >= 2 then
  begin
    C := Min(Trunc(T * FClasses), FClasses - 1);
    T := C / (FClasses - 1);
  end;
  if (FClasses >= 2) and FClassPalette then
    Result := ClassColor(C)
  else
    Result := ChartBlend(LowColor, HighColor, T);
end;

{ clNone = automatique : 1re couleur de la palette du diagramme (valeur haute), valeur basse proche du fond }
function TChoroplethCtrl.HighColor: TColor;
begin
  if FColorHigh = clNone then Result := PaletteColor(0) else Result := FColorHigh;
end;

function TChoroplethCtrl.LowColor: TColor;
begin
  if FColorLow = clNone then Result := ChartBlend(ColorBackCenter, HighColor, 0.18) else Result := FColorLow;
end;

function TChoroplethCtrl.ClassColor(AClass: Integer): TColor;
begin
  if FClassPalette then Result := PaletteColor(AClass)
  else Result := ChartBlend(LowColor, HighColor, AClass / Max(FClasses - 1, 1));
end;

function TChoroplethCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := ColorFor(FItems[AIndex].Value);
end;

{ ---- trace ---- }

function TChoroplethCtrl.RingPath(const ARing: TGeoRing): TArray<TPointF>;
var
  I: Integer;
begin
  SetLength(Result, Length(ARing));
  for I := 0 to High(ARing) do
    Result[I] := Scr(ARing[I]);
end;

function TChoroplethCtrl.InRing(const ARing: TGeoRing; AX, AY: Single): Boolean;
var
  I, J: Integer;
  A, B: TPointF;
begin
  Result := False;
  J := High(ARing);
  I := 0;
  while I <= High(ARing) do
  begin
    A := Scr(ARing[I]);
    B := Scr(ARing[J]);
    if ((A.Y > AY) <> (B.Y > AY)) and (AX < (B.X - A.X) * (AY - A.Y) / (B.Y - A.Y) + A.X) then
      Result := not Result;
    J := I;
    Inc(I);
  end;
end;

procedure TChoroplethCtrl.DrawGraticule(ARenderer: TChartRenderer);
var
  G, Lat, Lon: Integer;
  P: TArray<TPointF>;
  N: Integer;
  Pen: TChartStroke;
begin
  Pen := ChartStroke(ChartBlend(FOceanColor, clWhite, 0.65), 1);
  G := -150;
  while G <= 150 do
  begin
    N := 0;
    SetLength(P, 60);
    Lat := LatLow;
    while Lat <= LatHigh do
    begin
      P[N] := Scr(Proj(G, Lat));
      Inc(N);
      Inc(Lat, 3);
    end;
    SetLength(P, N);
    ARenderer.Polyline(P, Pen);
    Inc(G, 30);
  end;
  G := -30;
  while G <= 60 do
  begin
    SetLength(P, 130);
    N := 0;
    Lon := -180;
    while Lon <= 180 do
    begin
      P[N] := Scr(Proj(Lon, G));
      Inc(N);
      Inc(Lon, 3);
    end;
    SetLength(P, N);
    ARenderer.Polyline(P, Pen);
    Inc(G, 30);
  end;
end;

procedure TChoroplethCtrl.DrawScale(ARenderer: TChartRenderer);
var
  W, X, Y, I: Integer;
  Cw: Single;
begin
  if (FHi <= FLo) or (Length(FRegions) = 0) then Exit;
  W := Round(Min(220, (FPlot.Right - FPlot.Left) * 0.6));
  X := Round((FPlot.Left + FPlot.Right) / 2 - W / 2);
  Y := Round(FPlot.Bottom + 10);
  if FClasses >= 2 then
  begin
    Cw := W / FClasses;
    for I := 0 to FClasses - 1 do
      ARenderer.Rectangle(X + I * Cw, Y, Cw + 0.5, 12, ChartFill(ClassColor(I)), NoStroke);
  end
  else
    ARenderer.GradientRect(X, Y, W, 12, LowColor, HighColor, 255, False, NoStroke);
  ARenderer.Rectangle(X, Y, W, 12, NoFill, ChartStroke(ColorBorder, 1));
  ARenderer.Text(X, Y + 14, FormatV(FLo), Font, Font.Color);
  ARenderer.Text(X + W - ARenderer.TextWidth(FormatV(FHi), Font), Y + 14, FormatV(FHi), Font, Font.Color);
end;

procedure TChoroplethCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  J, K, TH, TW: Integer;
  Col: TColor;
  Path: TArray<TPointF>;
  Sph: TArray<TPointF>;
  I: Integer;
  Cx, Cy, MinX, MaxX, MinY, MaxY, Best: Single;
  Big: Integer;
begin
  Cx := 0;
  Cy := 0;
  TW := 0;
  inherited PaintStatic(ARenderer);
  if Length(FRegions) = 0 then Exit;
  { ocean }
  Sph := Sphere;
  for I := 0 to High(Sph) do
    Sph[I] := Scr(Sph[I]);
  ARenderer.Polygon(Sph, ChartFill(FOceanColor), ChartStroke(ChartBlend(FOceanColor, clBlack, 0.12), 1));
  if FShowGraticule then DrawGraticule(ARenderer);
  { pays }
  for J := 0 to High(FRegions) do
  begin
    if FRegions[J].Item >= 0 then
      Col := ColorFor(FItems[FRegions[J].Item].Value)
    else
      Col := FNoDataColor;
    for K := 0 to High(FRegions[J].Rings) do
      ARenderer.Polygon(RingPath(FRegions[J].Rings[K]), ChartFill(Col),
        ChartStroke(ChartBlend(Col, clWhite, 0.55), 0.8));
  end;
  { codes des pays assez grands }
  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('Ag', Font);
    for J := 0 to High(FRegions) do
    begin
      if FRegions[J].Item < 0 then Continue;
      Big := -1;
      Best := 0;
      for K := 0 to High(FRegions[J].Rings) do
      begin
        Path := RingPath(FRegions[J].Rings[K]);
        MinX := Path[0].X;
        MaxX := MinX;
        MinY := Path[0].Y;
        MaxY := MinY;
        for I := 1 to High(Path) do
        begin
          MinX := Min(MinX, Path[I].X);
          MaxX := Max(MaxX, Path[I].X);
          MinY := Min(MinY, Path[I].Y);
          MaxY := Max(MaxY, Path[I].Y);
        end;
        if (MaxX - MinX) * (MaxY - MinY) > Best then
        begin
          Best := (MaxX - MinX) * (MaxY - MinY);
          Big := K;
          Cx := (MinX + MaxX) / 2;
          Cy := (MinY + MaxY) / 2;
          TW := Round(MaxX - MinX);
        end;
      end;
      if (Big >= 0) and (TW >= ARenderer.TextWidth(FRegions[J].Iso, Font) + 6) and (Best >= TH * TW * 0.5) then
        ARenderer.Text(Cx - ARenderer.TextWidth(FRegions[J].Iso, Font) / 2, Cy - TH / 2, FRegions[J].Iso, Font,
          TextOn(ColorFor(FItems[FRegions[J].Item].Value)));
    end;
  end;
  if FShowScale then DrawScale(ARenderer);
end;

procedure TChoroplethCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, M, J, G: Integer;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then G := FSelIdx else G := FHoverIdx;
    if G < 0 then Continue;
    J := RegionOfItem(G);
    if J < 0 then Continue;
    for K := 0 to High(FRegions[J].Rings) do
      ARenderer.Polyline(RingPath(FRegions[J].Rings[K]), ChartStroke(ColorSelection, 2.5));
  end;
end;

function TChoroplethCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  J, K: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for J := 0 to High(FRegions) do
  begin
    if FRegions[J].Item < 0 then Continue;
    for K := 0 to High(FRegions[J].Rings) do
      if InRing(FRegions[J].Rings[K], AX, AY) then
      begin
        AIdx := FRegions[J].Item;
        ASub := 0;
        Result := True;
        Exit;
      end;
  end;
end;

function TChoroplethCtrl.HoverText(AIdx, ASub: Integer): string;
var
  J: Integer;
begin
  J := RegionOfItem(AIdx);
  if J >= 0 then Result := FRegions[J].Name else Result := FItems[AIdx].DisplayName;
  if ASub >= 0 then Result := Result + ' : ' + FormatV(FItems[AIdx].Value);
end;

end.
