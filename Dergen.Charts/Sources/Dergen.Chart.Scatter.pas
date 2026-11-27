{******************************************************************************
 * Dergen.Chart.Scatter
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
unit Dergen.Chart.Scatter;

{ TScatterCtrl - nuage de points (scatter plot) (Delphi 10.2), base sur Dergen.Chart.XY
  Items : series de points (TScatterSeries) ; AddItem(ACaption, AColor) puis AddPoint(X, Y, Libelle)
  MarkerSize / MarkerShape / DistinctMarkers : taille (pixels) et forme des marqueurs
  FillOpacity : transparence des marqueurs (utile quand les points se chevauchent)
  ShowTrend   : droite de regression lineaire (moindres carres) de chaque serie ; la valeur de R2
                est ajoutee a la zone Reperes de la legende
  ShowItemLabels : libelle du point a cote du marqueur
  Orientation : coVertical (X horizontal) ou coHorizontal (X vertical)
  Survol : Idx = serie, Sub = indice du point }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.XY;

type
  TScatterPoint = record
    X, Y: Double;
    Caption: string;
  end;

  TScatterSeries = class(TChartItem)
  private
    FPoints: TList<TScatterPoint>;
    function GetPoint(AIndex: Integer): TScatterPoint;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddPoint(const AX, AY: Double; const ACaption: string = ''): Integer;
    property Points[I: Integer]: TScatterPoint read GetPoint; default;
  end;

  TScatterItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TScatterSeries;
    procedure SetItem(AIndex: Integer; AValue: TScatterSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TScatterSeries;
    property Items[Index: Integer]: TScatterSeries read GetItem write SetItem; default;
  end;

  TScatterCtrl = class(TXYChart)
  private
    FItems: TScatterItems;
    FMarkerSize, FFillOpacity: Integer;
    FMarkerShape: TChartMarkerShape;
    FDistinctMarkers, FShowTrend: Boolean;
    procedure SetItems(AValue: TScatterItems);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetMarkerShape(AValue: TChartMarkerShape);
    procedure SetDistinctMarkers(AValue: Boolean);
    procedure SetShowTrend(AValue: Boolean);
    function ShapeOf(AK: Integer): TChartMarkerShape;
    function CenterOf(AK, AP: Integer): TPointF;
    procedure Range(AY: Boolean; out ALo, AHi: Double);
    function Regression(AK: Integer; out ASlope, AIntercept, AR2: Double): Boolean;
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure CollectNotes(var ANotes: TArray<TChartNote>); override;
    procedure XDataRange(out ALo, AHi: Double); override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure DrawXY(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TScatterSeries;
  published
    property Items: TScatterItems read FItems write SetItems;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 9;
    property MarkerShape: TChartMarkerShape read FMarkerShape write SetMarkerShape default msCircle;
    property DistinctMarkers: Boolean read FDistinctMarkers write SetDistinctMarkers default False;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 70;
    property ShowTrend: Boolean read FShowTrend write SetShowTrend default False;
    property RangeFormat;
    property RangeUnit;
  end;

implementation

{ TScatterSeries }

constructor TScatterSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FPoints := TList<TScatterPoint>.Create;
  FColor := ChartItemColor(Self);
end;

destructor TScatterSeries.Destroy;
begin
  FPoints.Free;
  inherited Destroy;
end;

procedure TScatterSeries.Assign(ASource: TPersistent);
begin
  if ASource is TScatterSeries then
  begin
    FPoints.Clear;
    FPoints.AddRange(TScatterSeries(ASource).FPoints);
  end;
  inherited Assign(ASource);
end;

procedure TScatterSeries.ClearData;
begin
  FPoints.Clear;
  Changed(False);
end;

function TScatterSeries.DataCount: Integer;
begin
  Result := FPoints.Count;
end;

function TScatterSeries.GetPoint(AIndex: Integer): TScatterPoint;
begin
  Result := FPoints[AIndex];
end;

function TScatterSeries.AddPoint(const AX, AY: Double; const ACaption: string): Integer;
var
  P: TScatterPoint;
begin
  P.X := AX;
  P.Y := AY;
  P.Caption := ACaption;
  Result := FPoints.Add(P);
  Changed(False);
end;

{ TScatterItems }

constructor TScatterItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TScatterSeries);
end;

function TScatterItems.Add: TScatterSeries;
begin
  Result := TScatterSeries(inherited Add);
end;

function TScatterItems.GetItem(AIndex: Integer): TScatterSeries;
begin
  Result := TScatterSeries(inherited GetItem(AIndex));
end;

procedure TScatterItems.SetItem(AIndex: Integer; AValue: TScatterSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TScatterCtrl }

constructor TScatterCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TScatterItems.Create(Self);
  FMarkerSize := 9;
  FFillOpacity := 70;
  FMarkerShape := msCircle;
end;

destructor TScatterCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TScatterCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TScatterCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TScatterCtrl.SetItems(AValue: TScatterItems);
begin
  FItems.Assign(AValue);
end;

function TScatterCtrl.AddItem(const ACaption: string; AColor: TColor): TScatterSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TScatterCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 40);
  Redraw;
end;

procedure TScatterCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TScatterCtrl.SetMarkerShape(AValue: TChartMarkerShape);
begin
  FMarkerShape := AValue;
  Redraw;
end;

procedure TScatterCtrl.SetDistinctMarkers(AValue: Boolean);
begin
  FDistinctMarkers := AValue;
  Redraw;
end;

procedure TScatterCtrl.SetShowTrend(AValue: Boolean);
begin
  FShowTrend := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TScatterCtrl.ShapeOf(AK: Integer): TChartMarkerShape;
begin
  if FDistinctMarkers then
    Result := TChartMarkerShape(AK mod (Ord(High(TChartMarkerShape)) + 1))
  else
    Result := FMarkerShape;
end;

function TScatterCtrl.CenterOf(AK, AP: Integer): TPointF;
begin
  Result := PointAt(XPix(FItems[AK][AP].X), ValuePix(FItems[AK][AP].Y));
end;

{ etendue des donnees en X ou en Y (series visibles), avec une marge de 8 % }
procedure TScatterCtrl.Range(AY: Boolean; out ALo, AHi: Double);
var
  K, I: Integer;
  V, Pad: Double;
  Any: Boolean;
begin
  ALo := 0;
  AHi := 1;
  Any := False;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      if AY then V := FItems[K][I].Y else V := FItems[K][I].X;
      if Any then
      begin
        ALo := Min(ALo, V);
        AHi := Max(AHi, V);
      end
      else
      begin
        ALo := V;
        AHi := V;
        Any := True;
      end;
    end;
  end;
  Pad := (AHi - ALo) * 0.08;
  if AHi - ALo < 1E-12 then Pad := 0.5;
  ALo := ALo - Pad;
  AHi := AHi + Pad;
end;

procedure TScatterCtrl.XDataRange(out ALo, AHi: Double);
begin
  Range(False, ALo, AHi);
end;

procedure TScatterCtrl.DataRange(out AMin, AMax: Double);
begin
  Range(True, AMin, AMax);
end;

function TScatterCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

{ regression lineaire y = a x + b de la serie K ; R2 = coefficient de determination }
function TScatterCtrl.Regression(AK: Integer; out ASlope, AIntercept, AR2: Double): Boolean;
var
  I, N: Integer;
  Sx, Sy, Sxx, Sxy, Syy, D: Double;
begin
  ASlope := 0;
  AIntercept := 0;
  AR2 := 0;
  N := FItems[AK].DataCount;
  Result := False;
  if N < 2 then Exit;
  Sx := 0;
  Sy := 0;
  Sxx := 0;
  Sxy := 0;
  Syy := 0;
  for I := 0 to N - 1 do
  begin
    Sx := Sx + FItems[AK][I].X;
    Sy := Sy + FItems[AK][I].Y;
    Sxx := Sxx + Sqr(FItems[AK][I].X);
    Sxy := Sxy + FItems[AK][I].X * FItems[AK][I].Y;
    Syy := Syy + Sqr(FItems[AK][I].Y);
  end;
  D := N * Sxx - Sqr(Sx);
  if Abs(D) < 1E-12 then Exit;
  ASlope := (N * Sxy - Sx * Sy) / D;
  AIntercept := (Sy - ASlope * Sx) / N;
  if Abs(N * Syy - Sqr(Sy)) > 1E-12 then
    AR2 := Sqr(N * Sxy - Sx * Sy) / (D * (N * Syy - Sqr(Sy)));
  Result := True;
end;

procedure TScatterCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
var
  K: Integer;
  A, B, R2: Double;
begin
  if not FShowTrend then Exit;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible and Regression(K, A, B, R2) then
      AddNote(ANotes, FItems[K].DisplayName + ' : R2 = ' + FormatFloat('0.000', R2), FItems[K].Color);
end;

procedure TScatterCtrl.DrawXY(ARenderer: TChartRenderer);
var
  K, I: Integer;
  C, P1, P2: TPointF;
  Col: TColor;
  A, B, R2, X0, X1: Double;
  TH: Integer;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    Col := FItems[K].Color;
    if FShowTrend and Regression(K, A, B, R2) then
    begin
      XDataRange(X0, X1);
      P1 := PointAt(XPix(X0), ValuePix(A * X0 + B));
      P2 := PointAt(XPix(X1), ValuePix(A * X1 + B));
      ARenderer.Line(P1.X, P1.Y, P2.X, P2.Y, ChartStroke(Col, 1.6, 200, cdDash));
    end;
  end;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    Col := FItems[K].Color;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      C := CenterOf(K, I);
      DrawMarker(ARenderer, ShapeOf(K), C.X, C.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3),
        Round(FFillOpacity * 2.55));
      if ShowItemLabels and (FItems[K][I].Caption <> '') then
        ARenderer.LabelText(C.X + FMarkerSize / 2 + 3, C.Y - TH / 2, FItems[K][I].Caption, Font, Font.Color);
    end;
  end;
end;

procedure TScatterCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, G, P: Integer;
  C: TPointF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then
    begin
      G := FSelIdx;
      P := FSelSub;
    end
    else
    begin
      G := FHoverIdx;
      P := FHoverSub;
    end;
    if (G < 0) or (G >= FItems.Count) or (P < 0) or (P >= FItems[G].DataCount) then Continue;
    C := CenterOf(G, P);
    ARenderer.Ellipse(C.X, C.Y, FMarkerSize / 2 + 3, FMarkerSize / 2 + 3, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TScatterCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, I: Integer;
  C: TPointF;
  D, Best: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  Best := Sqr(FMarkerSize / 2 + 4);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      C := CenterOf(K, I);
      D := Sqr(AX - C.X) + Sqr(AY - C.Y);
      if D <= Best then
      begin
        Best := D;
        AIdx := K;
        ASub := I;
        Result := True;
      end;
    end;
  end;
end;

function TScatterCtrl.HoverText(AIdx, ASub: Integer): string;
var
  P: TScatterPoint;
begin
  P := FItems[AIdx][ASub];
  Result := FItems[AIdx].DisplayName;
  if P.Caption <> '' then Result := Result + ' - ' + P.Caption;
  Result := Result + ' : x = ' + FormatX(P.X) + ', y = ' + FormatValue(P.Y);
end;

end.
