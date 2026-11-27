{******************************************************************************
 * Dergen.Chart.Ridgeline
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
unit Dergen.Chart.Ridgeline;

{ TRidgelineCtrl - ridgeline / joyplot : densites empilees en cretes (Delphi 10.2),
  base sur Dergen.Chart.Cartesian
  Items : groupes d'echantillons (TDistributionGroup) ; AddItem(ACaption, AColor) puis AddData / SetData
  Overlap : hauteur max d'une crete en % de la hauteur d'une ligne (plus de 100 = chevauchement)
  ScaleMode : dsShared (echelle commune, par defaut) ou dsEach
  Bandwidth (0 = automatique), Resolution, FillOpacity ; Orientation : coHorizontal par defaut
  Survol : Idx = groupe, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Stats;

type
  TRidgelineCtrl = class(TCartesianChart)
  private
    FItems: TDistributionItems;
    FBandwidth: Double;
    FResolution, FFillOpacity, FOverlap: Integer;
    FScaleMode: TDensityScale;
    FDirty: Boolean;
    FLo, FHi, FPeak: TArray<Double>;
    FDens: TArray<TArray<Double>>;
    FGlobalPeak: Double;
    procedure SetItems(AValue: TDistributionItems);
    procedure SetBandwidth(const AValue: Double);
    procedure SetResolution(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetOverlap(AValue: Integer);
    procedure SetScaleMode(AValue: TDensityScale);
    function RidgeHeight(AG: Integer; ADensity: Double): Single;
    procedure RidgePoly(AG: Integer; out AP: TArray<TPointF>; out ACurveCount: Integer);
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
    { la ligne de base de chaque groupe est son repere de categorie ; le dernier groupe repose sur l'axe,
      le premier a la place de s'elever sans depasser du cadre }
    function CatBand: Single; override;
    function CatCenter(AIndex: Double): Single; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TDistributionGroup;
  published
    property Items: TDistributionItems read FItems write SetItems;
    property Bandwidth: Double read FBandwidth write SetBandwidth;
    property Resolution: Integer read FResolution write SetResolution default 64;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 70;
    property Overlap: Integer read FOverlap write SetOverlap default 150;
    property ScaleMode: TDensityScale read FScaleMode write SetScaleMode default dsShared;
    property Orientation default coHorizontal;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


constructor TRidgelineCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TDistributionItems.Create(Self);
  FResolution := 64;
  FFillOpacity := 70;
  FOverlap := 150;
  FScaleMode := dsShared;
  FDirty := True;
  Orientation := coHorizontal;
  Width := 420;
  Height := 300;
end;

destructor TRidgelineCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TRidgelineCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TRidgelineCtrl.SetItems(AValue: TDistributionItems);
begin
  FItems.Assign(AValue);
end;

function TRidgelineCtrl.AddItem(const ACaption: string; AColor: TColor): TDistributionGroup;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TRidgelineCtrl.SetBandwidth(const AValue: Double);
begin
  FBandwidth := Max(AValue, 0);
  FDirty := True;
  Redraw;
end;

procedure TRidgelineCtrl.SetResolution(AValue: Integer);
begin
  FResolution := EnsureRange(AValue, 16, 400);
  FDirty := True;
  Redraw;
end;

procedure TRidgelineCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TRidgelineCtrl.SetOverlap(AValue: Integer);
begin
  FOverlap := EnsureRange(AValue, 20, 500);
  Redraw;
end;

procedure TRidgelineCtrl.SetScaleMode(AValue: TDensityScale);
begin
  FScaleMode := AValue;
  Redraw;
end;

procedure TRidgelineCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TRidgelineCtrl.BeforeRender;
begin
  if FDirty then
  begin
    BuildDensities(FItems, FBandwidth, FResolution, FLo, FHi, FDens, FPeak, FGlobalPeak);
    FDirty := False;
  end;
end;

function TRidgelineCtrl.HasData(AG: Integer): Boolean;
begin
  Result := (AG >= 0) and (AG < Length(FDens)) and FItems[AG].Visible and (Length(FDens[AG]) > 1);
end;

function TRidgelineCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TRidgelineCtrl.DataRange(out AMin, AMax: Double);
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

function TRidgelineCtrl.CatBand: Single;
begin
  Result := CatLength / Max(CategoryCount - 1 + FOverlap / 100, 1);
end;

function TRidgelineCtrl.CatCenter(AIndex: Double): Single;
begin
  { horizontal : lignes de haut en bas, creste vers le haut ; vertical : colonnes de gauche a droite
    (sens de lecture), la base a gauche et la creste vers la droite }
  if Orientation = coVertical then
    Result := CatStart + AIndex * CatBand
  else
    Result := CatStart + CatLength - (CategoryCount - 1 - AIndex) * CatBand;
end;

function TRidgelineCtrl.RidgeHeight(AG: Integer; ADensity: Double): Single;
var
  Norm: Double;
begin
  if FScaleMode = dsShared then Norm := FGlobalPeak else Norm := FPeak[AG];
  if Norm <= 0 then Exit(0);
  Result := CatBand * FOverlap / 100 * ADensity / Norm;
end;

{ crete : la ligne de base passe par le centre de la bande, la crete s'eleve vers les petites coordonnees (horizontal) ou vers la droite (vertical) }
procedure TRidgelineCtrl.RidgePoly(AG: Integer; out AP: TArray<TPointF>; out ACurveCount: Integer);
var
  J, S: Integer;
  C, V: Single;
begin
  S := Length(FDens[AG]);
  ACurveCount := S;
  SetLength(AP, S + 2);
  C := CatCenter(AG);
  AP[0] := PointAt(C, ValuePix(FLo[AG]));
  for J := 0 to S - 1 do
  begin
    V := ValuePix(FLo[AG] + (FHi[AG] - FLo[AG]) * J / (S - 1));
    if Orientation = coVertical then
      AP[J + 1] := PointAt(C + RidgeHeight(AG, FDens[AG][J]), V)
    else
      AP[J + 1] := PointAt(C - RidgeHeight(AG, FDens[AG][J]), V);
  end;
  AP[S + 1] := PointAt(C, ValuePix(FHi[AG]));
end;

procedure TRidgelineCtrl.PaintData(ARenderer: TChartRenderer);
var
  G, N, I: Integer;
  P: TArray<TPointF>;
  Col: TColor;
  Q1, Q2: TPointF;
  Base: TChartStroke;
begin
  { lignes de base : une par categorie, le long de l'axe des valeurs }
  Base := ChartStroke(ColorGrid, 1, 255, cdSolid);
  for G := 0 to FItems.Count - 1 do
    if HasData(G) then
      if Orientation = coVertical then
        ARenderer.Line(CatCenter(G), FPlot.Top, CatCenter(G), FPlot.Bottom, Base)
      else
        ARenderer.Line(FPlot.Left, CatCenter(G), FPlot.Right, CatCenter(G), Base);
  for G := 0 to FItems.Count - 1 do
  begin
    if not HasData(G) then Continue;
    Col := FItems[G].Color;
    RidgePoly(G, P, N);
    ARenderer.Polygon(P, ChartFill(Col, Round(FFillOpacity * 2.55)), NoStroke);
    ARenderer.Polyline(Copy(P, 1, N), ChartStroke(ChartBlend(Col, clBlack, 0.35), 1.5));
    Q1 := PointAt(CatCenter(G), ValuePix(FLo[G]));
    Q2 := PointAt(CatCenter(G), ValuePix(FHi[G]));
    ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(ChartBlend(Col, clBlack, 0.35), 1));
  end;
  { graduations de l'axe des valeurs reprises par-dessus les crêtes (lignes verticales en
    orientation horizontale, horizontales en orientation verticale) }
  Base := ChartStroke(ColorGrid, 1, 110, cdDash);
  for I := 0 to High(FTicks) do
    if Orientation = coVertical then
      ARenderer.Line(FPlot.Left, ValuePix(FTicks[I]), FPlot.Right, ValuePix(FTicks[I]), Base)
    else
      ARenderer.Line(ValuePix(FTicks[I]), FPlot.Top, ValuePix(FTicks[I]), FPlot.Bottom, Base);
end;

procedure TRidgelineCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx, N: Integer;
  P: TArray<TPointF>;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if not HasData(Idx) then Continue;
    RidgePoly(Idx, P, N);
    ARenderer.Polyline(Copy(P, 1, N), ChartStroke(ColorSelection, 2.5));
  end;
end;

function TRidgelineCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  G: Integer;
  PC, PV, H: Single;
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
    if D <= 0 then Continue;
    H := RidgeHeight(G, D);
    if ((Orientation = coHorizontal) and (PC >= CatCenter(G) - H) and (PC <= CatCenter(G) + 2)) or
       ((Orientation = coVertical) and (PC >= CatCenter(G) - 2) and (PC <= CatCenter(G) + H)) then
    begin
      AIdx := G;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TRidgelineCtrl.HoverText(AIdx, ASub: Integer): string;
var
  G: TDistributionGroup;
begin
  G := FItems[AIdx];
  Result := G.DisplayName + ' (n=' + IntToStr(G.Count) + ')  med. ' + FormatValue(G.Median) +
    '  moy. ' + FormatValue(G.Mean) + '  ecart-type ' + FormatValue(G.StdDev);
end;

end.
