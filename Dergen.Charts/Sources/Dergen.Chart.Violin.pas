{******************************************************************************
 * Dergen.Chart.Violin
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
unit Dergen.Chart.Violin;

{ TViolinCtrl - violin plot (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : groupes d'echantillons (TDistributionGroup) ; AddItem(ACaption, AColor) puis AddData / SetData
  Densite par noyau gaussien : Bandwidth (0 = automatique), Resolution (points de la courbe)
  ScaleMode : dsEach (meme largeur max pour chaque violon) ou dsShared (echelle commune)
  ShowBox : boite Q1-Q3 + etendue ; ShowMedian : point de mediane
  Survol : Idx = groupe, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Stats;

type
  TViolinCtrl = class(TCartesianChart)
  private
    FItems: TDistributionItems;
    FBandwidth: Double;
    FResolution, FFillOpacity, FViolinWidth: Integer;
    FShowBox, FShowMedian, FDirty: Boolean;
    FScaleMode: TDensityScale;
    FLo, FHi, FPeak: TArray<Double>;
    FDens: TArray<TArray<Double>>;
    FGlobalPeak: Double;
    procedure SetItems(AValue: TDistributionItems);
    procedure SetBandwidth(const AValue: Double);
    procedure SetResolution(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetViolinWidth(AValue: Integer);
    procedure SetShowBox(AValue: Boolean);
    procedure SetShowMedian(AValue: Boolean);
    procedure SetScaleMode(AValue: TDensityScale);
    function HalfWidth(AG: Integer; ADensity: Double): Single;
    procedure ViolinPoly(AG: Integer; out AP: TArray<TPointF>);
    function HasData(AG: Integer): Boolean;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TDistributionGroup;
  published
    property Items: TDistributionItems read FItems write SetItems;
    property Bandwidth: Double read FBandwidth write SetBandwidth;
    property Resolution: Integer read FResolution write SetResolution default 64;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 60;
    property ViolinWidth: Integer read FViolinWidth write SetViolinWidth default 80;
    property ShowBox: Boolean read FShowBox write SetShowBox default True;
    property ShowMedian: Boolean read FShowMedian write SetShowMedian default True;
    property ScaleMode: TDensityScale read FScaleMode write SetScaleMode default dsEach;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


constructor TViolinCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TDistributionItems.Create(Self);
  FResolution := 64;
  FFillOpacity := 60;
  FViolinWidth := 80;
  FShowBox := True;
  FShowMedian := True;
  FDirty := True;
end;

destructor TViolinCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TViolinCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TViolinCtrl.SetItems(AValue: TDistributionItems);
begin
  FItems.Assign(AValue);
end;

function TViolinCtrl.AddItem(const ACaption: string; AColor: TColor): TDistributionGroup;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TViolinCtrl.SetBandwidth(const AValue: Double);
begin
  FBandwidth := Max(AValue, 0);
  FDirty := True;
  Redraw;
end;

procedure TViolinCtrl.SetResolution(AValue: Integer);
begin
  FResolution := EnsureRange(AValue, 16, 400);
  FDirty := True;
  Redraw;
end;

procedure TViolinCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TViolinCtrl.SetViolinWidth(AValue: Integer);
begin
  FViolinWidth := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TViolinCtrl.SetShowBox(AValue: Boolean);
begin
  FShowBox := AValue;
  Redraw;
end;

procedure TViolinCtrl.SetShowMedian(AValue: Boolean);
begin
  FShowMedian := AValue;
  Redraw;
end;

procedure TViolinCtrl.SetScaleMode(AValue: TDensityScale);
begin
  FScaleMode := AValue;
  Redraw;
end;

procedure TViolinCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TViolinCtrl.BeforeRender;
begin
  if FDirty then
  begin
    BuildDensities(FItems, FBandwidth, FResolution, FLo, FHi, FDens, FPeak, FGlobalPeak);
    FDirty := False;
  end;
end;

function TViolinCtrl.HasData(AG: Integer): Boolean;
begin
  Result := (AG >= 0) and (AG < Length(FDens)) and FItems[AG].Visible and (Length(FDens[AG]) > 1);
end;

function TViolinCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TViolinCtrl.DataRange(out AMin, AMax: Double);
var
  G: Integer;
  First: Boolean;
begin
  First := True;
  AMin := 0;
  AMax := 1;
  for G := 0 to FItems.Count - 1 do
    if HasData(G) then
    begin
      if First then
      begin
        AMin := FLo[G];
        AMax := FHi[G];
        First := False;
      end
      else
      begin
        AMin := Min(AMin, FLo[G]);
        AMax := Max(AMax, FHi[G]);
      end;
    end;
end;

function TViolinCtrl.HalfWidth(AG: Integer; ADensity: Double): Single;
var
  Norm: Double;
begin
  if FScaleMode = dsShared then Norm := FGlobalPeak else Norm := FPeak[AG];
  if Norm <= 0 then Exit(0);
  Result := CatBand * FViolinWidth / 200 * ADensity / Norm;
end;

procedure TViolinCtrl.ViolinPoly(AG: Integer; out AP: TArray<TPointF>);
var
  J, S: Integer;
  C, V: Single;
  H: Single;
begin
  S := Length(FDens[AG]);
  SetLength(AP, 2 * S);
  C := CatCenter(AG);
  for J := 0 to S - 1 do
  begin
    V := ValuePix(FLo[AG] + (FHi[AG] - FLo[AG]) * J / (S - 1));
    H := HalfWidth(AG, FDens[AG][J]);
    AP[J] := PointAt(C + H, V);
    AP[2 * S - 1 - J] := PointAt(C - H, V);
  end;
end;

procedure TViolinCtrl.PaintData(ARenderer: TChartRenderer);
var
  G: Integer;
  P: TArray<TPointF>;
  Col, Dark: TColor;
  C, BW: Single;
  B: TRectF;
  Q1, Q2, M: TPointF;
begin
  for G := 0 to FItems.Count - 1 do
  begin
    if not HasData(G) then Continue;
    Col := FItems[G].Color;
    Dark := ChartBlend(Col, clBlack, 0.45);
    C := CatCenter(G);
    ViolinPoly(G, P);
    ARenderer.Polygon(P, ChartFill(Col, Round(FFillOpacity * 2.55)), ChartStroke(Col, 1.5));
    if FShowBox then
    begin
      BW := Max(Min(CatBand * 0.025, 6), 2);
      Q1 := PointAt(C, ValuePix(FItems[G].Minimum));
      Q2 := PointAt(C, ValuePix(FItems[G].Maximum));
      ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(Dark, 1));
      B := AxisRect(C - BW, C + BW, ValuePix(FItems[G].Quantile(0.25)),
        ValuePix(FItems[G].Quantile(0.75)));
      FillBar(ARenderer, B.Left, B.Top, Max(B.Width, 1), Max(B.Height, 1), Dark, NoStroke);
    end;
    if FShowMedian then
    begin
      M := PointAt(C, ValuePix(FItems[G].Median));
      ARenderer.Marker(msCircle, M.X, M.Y, 7, clWhite, Dark);
    end;
  end;
end;

procedure TViolinCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  P: TArray<TPointF>;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if not HasData(Idx) then Continue;
    ViolinPoly(Idx, P);
    ARenderer.Polygon(P, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TViolinCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  G: Integer;
  PC, PV: Single;
  V, D: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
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
  V := PixToValue(PV);
  for G := FItems.Count - 1 downto 0 do
  begin
    if not HasData(G) then Continue;
    D := InterpDensity(FDens[G], FLo[G], FHi[G], V);
    if (D > 0) and (Abs(PC - CatCenter(G)) <= HalfWidth(G, D) + 2) then
    begin
      AIdx := G;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TViolinCtrl.HoverText(AIdx, ASub: Integer): string;
var
  G: TDistributionGroup;
begin
  G := FItems[AIdx];
  Result := G.DisplayName + ' (n=' + IntToStr(G.Count) + ')  med. ' + FormatValue(G.Median) +
    '  Q1 ' + FormatValue(G.Quantile(0.25)) + '  Q3 ' + FormatValue(G.Quantile(0.75)) +
    '  moy. ' + FormatValue(G.Mean);
end;

end.
