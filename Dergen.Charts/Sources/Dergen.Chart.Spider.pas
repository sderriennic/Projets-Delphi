{******************************************************************************
 * Dergen.Chart.Spider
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
unit Dergen.Chart.Spider;

{ TSpiderCtrl - graphique en toile d'araignee (Delphi 10.2) base sur Dergen.Chart.Base
  Axes  : noms des axes (TStrings) ; SpokeCount suit Axes.Count (>= 3)
  Items : series TSpiderSeries (une valeur par axe : AddData(valeur))
  Survol : Idx = serie, Sub = indice d'axe }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base,
  Dergen.Chart.Render;

type
  TSpiderGridShape = (sgCircle, sgPolygon);

  TSpiderSeries = class(TChartItem)
  private
    FValues: TList<Double>;
    FLineWidth, FPointSize, FFillOpacity: Integer;
    FShowPoints, FFill: Boolean;
    FPointShape: TChartMarkerShape;
    function GetValue(AIndex: Integer): Double;
    procedure SetLineWidth(AValue: Integer);
    procedure SetPointSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetShowPoints(AValue: Boolean);
    procedure SetFill(AValue: Boolean);
    procedure SetPointShape(AValue: TChartMarkerShape);
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    function AddData(AValue: Double): Integer;
    procedure SetData(const AValues: array of Double);
    procedure ClearData; override;
    function DataCount: Integer; override;
    property Data[I: Integer]: Double read GetValue;
  published
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property ShowPoints: Boolean read FShowPoints write SetShowPoints default True;
    property Fill: Boolean read FFill write SetFill default True;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 25;
    property PointSize: Integer read FPointSize write SetPointSize default 6;
    property PointShape: TChartMarkerShape read FPointShape write SetPointShape default msCircle;
  end;

  TSpiderItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TSpiderSeries;
    procedure SetItem(AIndex: Integer; AValue: TSpiderSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TSpiderSeries;
    property Items[Index: Integer]: TSpiderSeries read GetItem write SetItem; default;
  end;

  TSpiderCtrl = class(TRadialChart)
  private
    FItems: TSpiderItems;
    FAxes: TStringList;
    FGridShape: TSpiderGridShape;
    procedure SetItems(AValue: TSpiderItems);
    procedure SetAxes(AValue: TStrings);
    function GetAxes: TStrings;
    procedure SetGridShape(AValue: TSpiderGridShape);
    procedure AxesChange(ASender: TObject);
    function ValueAt(AStep: TSpiderSeries; AIndex: Integer): Double;
    function AxisAngle(AIndex: Integer): Double;
    procedure SeriesPoints(AStep: TSpiderSeries; out AP: TArray<TPointF>);
  protected
    function ItemsCollection: TCollection; override;
    function DataMaxRadius: Double; override;
    function AngleLabelText(AIndex, AN: Integer): string; override;
    procedure PaintRings(ARenderer: TChartRenderer; const AStroke: TChartStroke); override;
    function RingLabelRadius(ARing: Integer; ADeg: Double): Single; override;
    function OuterCircle: Boolean; override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TSpiderSeries;
  published
    property Items: TSpiderItems read FItems write SetItems;
    property Axes: TStrings read GetAxes write SetAxes;
    property GridShape: TSpiderGridShape read FGridShape write SetGridShape default sgPolygon;
  end;


implementation



{ TSpiderSeries }

constructor TSpiderSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
  FLineWidth := 2;
  FPointSize := 6;
  FFillOpacity := 25;
  FShowPoints := True;
  FFill := True;
  FPointShape := msCircle;
end;

destructor TSpiderSeries.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TSpiderSeries.Assign(ASource: TPersistent);
var
  S: TSpiderSeries;
begin
  if ASource is TSpiderSeries then
  begin
    S := TSpiderSeries(ASource);
    FValues.Clear;
    FValues.AddRange(S.FValues);
    FLineWidth := S.FLineWidth;
    FPointSize := S.FPointSize;
    FFillOpacity := S.FFillOpacity;
    FShowPoints := S.FShowPoints;
    FFill := S.FFill;
    FPointShape := S.FPointShape;
  end;
  inherited Assign(ASource);
end;

function TSpiderSeries.GetValue(AIndex: Integer): Double;
begin
  Result := FValues[AIndex];
end;

function TSpiderSeries.AddData(AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure TSpiderSeries.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

procedure TSpiderSeries.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TSpiderSeries.DataCount: Integer;
begin
  Result := FValues.Count;
end;

procedure TSpiderSeries.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  Changed(False);
end;

procedure TSpiderSeries.SetPointSize(AValue: Integer);
begin
  FPointSize := EnsureRange(AValue, 2, 24);
  Changed(False);
end;

procedure TSpiderSeries.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  Changed(False);
end;

procedure TSpiderSeries.SetShowPoints(AValue: Boolean);
begin
  FShowPoints := AValue;
  Changed(False);
end;

procedure TSpiderSeries.SetFill(AValue: Boolean);
begin
  FFill := AValue;
  Changed(False);
end;

procedure TSpiderSeries.SetPointShape(AValue: TChartMarkerShape);
begin
  FPointShape := AValue;
  Changed(False);
end;

{ TSpiderItems }

constructor TSpiderItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TSpiderSeries);
end;

function TSpiderItems.Add: TSpiderSeries;
begin
  Result := TSpiderSeries(inherited Add);
end;

function TSpiderItems.GetItem(AIndex: Integer): TSpiderSeries;
begin
  Result := TSpiderSeries(inherited GetItem(AIndex));
end;

procedure TSpiderItems.SetItem(AIndex: Integer; AValue: TSpiderSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TSpiderCtrl }

constructor TSpiderCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TSpiderItems.Create(Self);
  FAxes := TStringList.Create;
  FAxes.OnChange := AxesChange;
  FGridShape := sgPolygon;
  ShowLegend := True;
end;

destructor TSpiderCtrl.Destroy;
begin
  FAxes.OnChange := nil;
  FAxes.Free;
  FItems.Free;
  inherited Destroy;
end;

function TSpiderCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TSpiderCtrl.SetItems(AValue: TSpiderItems);
begin
  FItems.Assign(AValue);
end;

function TSpiderCtrl.GetAxes: TStrings;
begin
  Result := FAxes;
end;

procedure TSpiderCtrl.SetAxes(AValue: TStrings);
begin
  FAxes.Assign(AValue);
end;

procedure TSpiderCtrl.SetGridShape(AValue: TSpiderGridShape);
begin
  FGridShape := AValue;
  Redraw;
end;

procedure TSpiderCtrl.AxesChange(ASender: TObject);
begin
  if FAxes.Count >= 3 then SpokeCount := FAxes.Count;
  Redraw;
end;

function TSpiderCtrl.AddItem(const ACaption: string; AColor: TColor): TSpiderSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

function TSpiderCtrl.ValueAt(AStep: TSpiderSeries; AIndex: Integer): Double;
begin
  if AIndex < AStep.DataCount then Result := AStep.Data[AIndex] else Result := EffectiveRangeMin;
end;

function TSpiderCtrl.AxisAngle(AIndex: Integer): Double;
begin
  Result := 360 * AIndex / Max(SpokeCount, 1);
end;

function TSpiderCtrl.DataMaxRadius: Double;
var
  I, J: Integer;
begin
  Result := -1;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
      for J := 0 to Min(FItems[I].DataCount, SpokeCount) - 1 do
        if FItems[I].Data[J] > Result then
          Result := FItems[I].Data[J];
end;

function TSpiderCtrl.AngleLabelText(AIndex, AN: Integer): string;
begin
  if AngleLabels = alNone then
    Result := ''
  else if AIndex < FAxes.Count then
    Result := FAxes[AIndex]
  else
    Result := inherited AngleLabelText(AIndex, AN);
end;

function TSpiderCtrl.OuterCircle: Boolean;
begin
  Result := False;
end;

{ grille polygonale : le polygone n'est a son rayon nominal qu'aux sommets ; entre deux sommets
  l'arete est plus proche du centre (apotheme / cos de l'ecart a la mediane de l'arete) }
function TSpiderCtrl.RingLabelRadius(ARing: Integer; ADeg: Double): Single;
var
  N: Integer;
  Step, Rel, Phi: Double;
begin
  Result := inherited RingLabelRadius(ARing, ADeg);
  N := SpokeCount;
  if (FGridShape <> sgPolygon) or (N < 3) then Exit;
  Step := 360 / N;
  Rel := (ADeg - AngleStart) * DirSign;
  Rel := Rel - Step * Floor(Rel / Step);          { 0 .. Step }
  Phi := DegToRad(Rel - Step / 2);
  Result := Result * Cos(DegToRad(Step / 2)) / Max(Cos(Phi), 0.01);
end;

procedure TSpiderCtrl.PaintRings(ARenderer: TChartRenderer; const AStroke: TChartStroke);
var
  K, I, N: Integer;
  RR: Single;
  P: TArray<TPointF>;
begin
  N := SpokeCount;
  SetLength(P, N);
  { fond : polygone exterieur (pas de disque) }
  if not Transparent and (N >= 3) then
  begin
    for I := 0 to N - 1 do
      P[I] := PointF(PolarX(AngleStart + DirSign * AxisAngle(I), FR),
        PolarY(AngleStart + DirSign * AxisAngle(I), FR));
    if FGridShape = sgPolygon then
      ARenderer.Polygon(P, ChartFill(ColorBackCenter), NoStroke);
  end;
  if FGridShape = sgCircle then
  begin
    inherited PaintRings(ARenderer, AStroke);
    Exit;
  end;
  for K := 1 to RingCount do
  begin
    RR := FR * K / RingCount;
    for I := 0 to N - 1 do
      P[I] := PointF(PolarX(AngleStart + DirSign * AxisAngle(I), RR),
        PolarY(AngleStart + DirSign * AxisAngle(I), RR));
    ARenderer.Polygon(P, NoFill, AStroke);
  end;
end;

procedure TSpiderCtrl.SeriesPoints(AStep: TSpiderSeries; out AP: TArray<TPointF>);
var
  I: Integer;
  X, Y: Single;
begin
  SetLength(AP, SpokeCount);
  for I := 0 to SpokeCount - 1 do
  begin
    DataToPoint(AxisAngle(I), ValueAt(AStep, I), X, Y);
    AP[I] := PointF(X, Y);
  end;
end;

procedure TSpiderCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  I, J, TH: Integer;
  S: TSpiderSeries;
  P: TArray<TPointF>;
  Idx, Sub, K: Integer;
  H: Single;
  Txt: string;
begin
  for I := 0 to FItems.Count - 1 do
  begin
    S := FItems[I];
    if not S.Visible then Continue;
    SeriesPoints(S, P);
    if S.Fill then
      ARenderer.Polygon(P, ChartFill(S.Color, Round(255 * S.FillOpacity / 100)), NoStroke);
    ARenderer.Polygon(P, NoFill, ChartStroke(S.Color, S.LineWidth));
    if S.ShowPoints then
      for J := 0 to High(P) do
        ARenderer.Marker(S.PointShape, P[J].X, P[J].Y, S.PointSize, S.Color, ColorBackCenter);
  end;
  for K := 0 to 1 do
  begin
    if K = 0 then
    begin
      Idx := FSelIdx;
      Sub := FSelSub;
    end
    else
    begin
      Idx := FHoverIdx;
      Sub := FHoverSub;
    end;
    if (Idx < 0) or (Idx >= FItems.Count) or (Sub < 0) or (Sub >= SpokeCount) then Continue;
    SeriesPoints(FItems[Idx], P);
    H := FItems[Idx].PointSize / 2 + 4;
    ARenderer.Ellipse(P[Sub].X, P[Sub].Y, H, H, NoFill,
      ChartStroke(ColorSelection, 2));
  end;
  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('0', Font);
    for I := 0 to FItems.Count - 1 do
    begin
      S := FItems[I];
      if not S.Visible then Continue;
      SeriesPoints(S, P);
      for J := 0 to High(P) do
      begin
        Txt := FormatFloat(RangeFormat, ValueAt(S, J));
        ARenderer.LabelText(P[J].X + 6, P[J].Y - TH / 2, Txt, Font, S.Color);
      end;
    end;
  end;
end;

function TSpiderCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, J: Integer;
  P: TArray<TPointF>;
  D2, Best: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  Best := 1E12;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    SeriesPoints(FItems[I], P);
    for J := 0 to High(P) do
    begin
      D2 := Sqr(AX - P[J].X) + Sqr(AY - P[J].Y);
      if (D2 <= Sqr(FItems[I].PointSize / 2 + 5)) and (D2 < Best) then
      begin
        Best := D2;
        AIdx := I;
        ASub := J;
        Result := True;
      end;
    end;
  end;
end;

function TSpiderCtrl.HoverText(AIdx, ASub: Integer): string;
var
  S: TSpiderSeries;
begin
  S := FItems[AIdx];
  Result := S.DisplayName;
  if (ASub >= 0) and (ASub < SpokeCount) then
    Result := Result + ' - ' + AngleLabelText(ASub, SpokeCount) + ' : ' +
      FormatFloat(RangeFormat, ValueAt(S, ASub)) + RangeUnit;
end;

end.
