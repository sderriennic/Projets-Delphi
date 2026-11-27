{******************************************************************************
 * Dergen.Chart.Density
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
unit Dergen.Chart.Density;

{ TDensityCtrl - courbes de densite (density plot / KDE) (Delphi 10.2), base sur Dergen.Chart.XY
  Items : groupes d'echantillons (TDistributionGroup) ; AddItem(ACaption, AColor) puis AddData / SetData
  Densite par noyau gaussien : Bandwidth (0 = automatique), Resolution (points de la courbe)
  ScaleMode : dsShared (vraies densites, aire = 1, echelle commune) ou dsEach (chaque courbe est
              ramenee a la meme hauteur maximale 1 : on compare les formes, pas les effectifs)
  ShowRug : petits traits au pied de la courbe, un par observation
  FillOpacity : transparence du remplissage sous la courbe (les courbes se superposent)
  Orientation : coVertical (X horizontal) ou coHorizontal (X vertical)
  Survol : Idx = groupe, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.XY, Dergen.Chart.Stats;

type
  TDensityCtrl = class(TXYChart)
  private
    FItems: TDistributionItems;
    FBandwidth: Double;
    FResolution, FFillOpacity, FLineWidth: Integer;
    FShowRug, FDirty: Boolean;
    FScaleMode: TDensityScale;
    FLo, FHi, FPeak: TArray<Double>;
    FDens: TArray<TArray<Double>>;
    FGlobalPeak: Double;
    procedure SetItems(AValue: TDistributionItems);
    procedure SetBandwidth(const AValue: Double);
    procedure SetResolution(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetLineWidth(AValue: Integer);
    procedure SetShowRug(AValue: Boolean);
    procedure SetScaleMode(AValue: TDensityScale);
    function HasData(AG: Integer): Boolean;
    function ScaleOf(AG: Integer): Double;
    procedure Curve(AG: Integer; out ALine, APoly: TArray<TPointF>);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure XDataRange(out ALo, AHi: Double); override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure DrawXY(ARenderer: TChartRenderer); override;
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
    property Resolution: Integer read FResolution write SetResolution default 128;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 35;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property ShowRug: Boolean read FShowRug write SetShowRug default False;
    property ScaleMode: TDensityScale read FScaleMode write SetScaleMode default dsShared;
    property RangeFormat;
    property RangeUnit;
  end;

implementation

constructor TDensityCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TDistributionItems.Create(Self);
  FResolution := 128;
  FFillOpacity := 35;
  FLineWidth := 2;
  FScaleMode := dsShared;
  FDirty := True;
  RangeFormat := '0.####';
end;

destructor TDensityCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TDensityCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TDensityCtrl.SetItems(AValue: TDistributionItems);
begin
  FItems.Assign(AValue);
end;

function TDensityCtrl.AddItem(const ACaption: string; AColor: TColor): TDistributionGroup;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TDensityCtrl.SetBandwidth(const AValue: Double);
begin
  FBandwidth := Max(AValue, 0);
  FDirty := True;
  Redraw;
end;

procedure TDensityCtrl.SetResolution(AValue: Integer);
begin
  FResolution := EnsureRange(AValue, 16, 512);
  FDirty := True;
  Redraw;
end;

procedure TDensityCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  Redraw;
end;

procedure TDensityCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 0, 10);
  Redraw;
end;

procedure TDensityCtrl.SetShowRug(AValue: Boolean);
begin
  FShowRug := AValue;
  Redraw;
end;

procedure TDensityCtrl.SetScaleMode(AValue: TDensityScale);
begin
  FScaleMode := AValue;
  Redraw;
end;

procedure TDensityCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TDensityCtrl.BeforeRender;
begin
  if FDirty then
  begin
    BuildDensities(FItems, FBandwidth, FResolution, FLo, FHi, FDens, FPeak, FGlobalPeak);
    FDirty := False;
  end;
end;

function TDensityCtrl.HasData(AG: Integer): Boolean;
begin
  Result := (AG >= 0) and (AG < Length(FDens)) and FItems[AG].Visible and (Length(FDens[AG]) > 1);
end;

{ facteur applique a la densite du groupe G }
function TDensityCtrl.ScaleOf(AG: Integer): Double;
begin
  if (FScaleMode = dsEach) and (FPeak[AG] > 0) then
    Result := 1 / FPeak[AG]
  else
    Result := 1;
end;

procedure TDensityCtrl.XDataRange(out ALo, AHi: Double);
var
  G: Integer;
  First: Boolean;
begin
  First := True;
  ALo := 0;
  AHi := 1;
  for G := 0 to FItems.Count - 1 do
    if HasData(G) then
    begin
      if First then
      begin
        ALo := FLo[G];
        AHi := FHi[G];
        First := False;
      end
      else
      begin
        ALo := Min(ALo, FLo[G]);
        AHi := Max(AHi, FHi[G]);
      end;
    end;
end;

procedure TDensityCtrl.DataRange(out AMin, AMax: Double);
var
  G: Integer;
  Pk: Double;
begin
  Pk := 0;
  for G := 0 to FItems.Count - 1 do
    if HasData(G) then
    begin
      if FScaleMode = dsEach then
        Pk := Max(Pk, 1.0)
      else
        Pk := Max(Pk, FPeak[G]);
    end;
  if Pk <= 0 then Pk := 1;
  AMin := 0;
  AMax := Pk * 1.06;
end;

{ ALine : la courbe seule ; APoly : la courbe fermee sur la ligne de base }
procedure TDensityCtrl.Curve(AG: Integer; out ALine, APoly: TArray<TPointF>);
var
  J, S: Integer;
  X, Y, Sc: Double;
begin
  S := Length(FDens[AG]);
  Sc := ScaleOf(AG);
  SetLength(ALine, S);
  SetLength(APoly, S + 2);
  for J := 0 to S - 1 do
  begin
    X := FLo[AG] + (FHi[AG] - FLo[AG]) * J / (S - 1);
    Y := FDens[AG][J] * Sc;
    ALine[J] := PointAt(XPix(X), ValuePix(Y));
    APoly[J + 1] := ALine[J];
  end;
  APoly[0] := PointAt(XPix(FLo[AG]), ValuePix(0));
  APoly[S + 1] := PointAt(XPix(FHi[AG]), ValuePix(0));
end;

procedure TDensityCtrl.DrawXY(ARenderer: TChartRenderer);
var
  G, I: Integer;
  Ln, Poly: TArray<TPointF>;
  Col: TColor;
  A, B: TPointF;
begin
  for G := 0 to FItems.Count - 1 do
  begin
    if not HasData(G) then Continue;
    Col := FItems[G].Color;
    Curve(G, Ln, Poly);
    ARenderer.Polygon(Poly, ChartFill(Col, Round(FFillOpacity * 2.55)), NoStroke);
    if FLineWidth > 0 then ARenderer.Polyline(Ln, ChartStroke(Col, FLineWidth));
    if FShowRug then
      for I := 0 to FItems[G].DataCount - 1 do
      begin
        if IsNaN(FItems[G].Data[I]) then Continue;
        A := PointAt(XPix(FItems[G].Data[I]), ValuePix(0));
        if Orientation = coVertical then
          B := PointF(A.X, A.Y - 7)
        else
          B := PointF(A.X + 7, A.Y);
        ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(Col, 1, 170));
      end;
  end;
end;

procedure TDensityCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  Ln, Poly: TArray<TPointF>;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if not HasData(Idx) then Continue;
    Curve(Idx, Ln, Poly);
    ARenderer.Polyline(Ln, ChartStroke(ColorSelection, 3));
  end;
end;

function TDensityCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  G: Integer;
  PC, PV: Single;
  XV, YV, D: Double;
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
  XV := PixToX(PC);
  YV := PixToValue(PV);
  for G := FItems.Count - 1 downto 0 do
  begin
    if not HasData(G) then Continue;
    if (XV < FLo[G]) or (XV > FHi[G]) then Continue;
    D := InterpDensity(FDens[G], FLo[G], FHi[G], XV) * ScaleOf(G);
    if (YV >= 0) and (YV <= D) then
    begin
      AIdx := G;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TDensityCtrl.HoverText(AIdx, ASub: Integer): string;
var
  G: TDistributionGroup;
begin
  G := FItems[AIdx];
  Result := G.DisplayName + ' (n=' + IntToStr(G.Count) + ')  moy. ' + FormatX(G.Mean) +
    '  ecart-type ' + FormatX(G.StdDev);
end;

end.
