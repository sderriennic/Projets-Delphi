{******************************************************************************
 * Dergen.Chart.BlandAltman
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
unit Dergen.Chart.BlandAltman;

{ TBlandAltmanCtrl - diagramme de Bland-Altman : accord entre deux methodes de mesure (Delphi 10.2), base sur Dergen.Chart.XY
  Items : series de paires de mesures (memes TScatterSeries que Scatter) ; AddItem(ACaption, AColor) puis
          AddPoint(MesureA, MesureB, Libelle) ; le trace montre X = (A + B) / 2 et Y = A - B
  LimitFactor : facteur k des limites d'accord = biais +/- k * ecart-type des differences (defaut 1,96 = 95 %)
  Relative    : differences en % de la moyenne des deux mesures (defaut False : differences absolues)
  ShowLimits  : biais (trait plein) et limites d'accord (pointilles) de chaque serie, valeurs dans la zone Reperes
  MarkerSize / FillOpacity : taille des marqueurs, transparence
  ShowItemLabels : libelle du point a cote du marqueur
  Orientation : coVertical (moyenne en X) ou coHorizontal (moyenne en Y)
  Survol : Idx = serie, Sub = indice de la paire }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.XY, Dergen.Chart.Scatter;

type
  TBlandAltmanCtrl = class(TXYChart)
  private
    FItems: TScatterItems;
    FLimitFactor: Double;
    FRelative, FShowLimits: Boolean;
    FMarkerSize, FFillOpacity: Integer;
    procedure SetItems(AValue: TScatterItems);
    procedure SetLimitFactor(const AValue: Double);
    procedure SetRelative(AValue: Boolean);
    procedure SetShowLimits(AValue: Boolean);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    function MeanOf(AK, AP: Integer): Double;
    function DiffOf(AK, AP: Integer): Double;
    function Stats(AK: Integer; out ABias, ASD: Double): Boolean;
    function CenterOf(AK, AP: Integer): TPointF;
    function DiffText(const AValue: Double): string;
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
    property LimitFactor: Double read FLimitFactor write SetLimitFactor;
    property Relative: Boolean read FRelative write SetRelative default False;
    property ShowLimits: Boolean read FShowLimits write SetShowLimits default True;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 9;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 70;
  end;

implementation

constructor TBlandAltmanCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TScatterItems.Create(Self);
  FLimitFactor := 1.96;
  FShowLimits := True;
  FMarkerSize := 9;
  FFillOpacity := 70;
  Width := 480;
  Height := 320;
end;

destructor TBlandAltmanCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TBlandAltmanCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TBlandAltmanCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TBlandAltmanCtrl.SetItems(AValue: TScatterItems);
begin
  FItems.Assign(AValue);
end;

function TBlandAltmanCtrl.AddItem(const ACaption: string; AColor: TColor): TScatterSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TBlandAltmanCtrl.SetLimitFactor(const AValue: Double);
begin
  FLimitFactor := EnsureRange(AValue, 0.5, 5);
  FStaticDirty := True;
  Redraw;
end;

procedure TBlandAltmanCtrl.SetRelative(AValue: Boolean);
begin
  FRelative := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TBlandAltmanCtrl.SetShowLimits(AValue: Boolean);
begin
  FShowLimits := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TBlandAltmanCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 40);
  FStaticDirty := True;
  Redraw;
end;

procedure TBlandAltmanCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  FStaticDirty := True;
  Redraw;
end;

function TBlandAltmanCtrl.MeanOf(AK, AP: Integer): Double;
begin
  Result := (FItems[AK][AP].X + FItems[AK][AP].Y) / 2;
end;

function TBlandAltmanCtrl.DiffOf(AK, AP: Integer): Double;
var
  M: Double;
begin
  Result := FItems[AK][AP].X - FItems[AK][AP].Y;
  if FRelative then
  begin
    M := MeanOf(AK, AP);
    if Abs(M) < 1E-12 then Result := 0 else Result := Result / M * 100;
  end;
end;

{ biais (moyenne des differences) et ecart-type ; False si moins de deux paires }
function TBlandAltmanCtrl.Stats(AK: Integer; out ABias, ASD: Double): Boolean;
var
  I, N: Integer;
  S, Q: Double;
begin
  ABias := 0;
  ASD := 0;
  N := FItems[AK].DataCount;
  Result := N >= 2;
  if not Result then Exit;
  S := 0;
  for I := 0 to N - 1 do
    S := S + DiffOf(AK, I);
  ABias := S / N;
  Q := 0;
  for I := 0 to N - 1 do
    Q := Q + Sqr(DiffOf(AK, I) - ABias);
  ASD := Sqrt(Q / (N - 1));
end;

function TBlandAltmanCtrl.CenterOf(AK, AP: Integer): TPointF;
begin
  Result := PointAt(XPix(MeanOf(AK, AP)), ValuePix(DiffOf(AK, AP)));
end;

function TBlandAltmanCtrl.DiffText(const AValue: Double): string;
begin
  Result := FormatValue(AValue);
  if FRelative then Result := Result + ' %';
end;

procedure TBlandAltmanCtrl.XDataRange(out ALo, AHi: Double);
var
  K, I: Integer;
  M: Double;
  Any: Boolean;
begin
  Any := False;
  ALo := 0;
  AHi := 1;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      M := MeanOf(K, I);
      if not Any then
      begin
        ALo := M;
        AHi := M;
        Any := True;
      end
      else
      begin
        ALo := Min(ALo, M);
        AHi := Max(AHi, M);
      end;
    end;
  end;
  if AHi - ALo < 1E-12 then AHi := ALo + 1;
end;

procedure TBlandAltmanCtrl.DataRange(out AMin, AMax: Double);
var
  K, I: Integer;
  V, B, SD: Double;
  Any: Boolean;
begin
  Any := False;
  AMin := -1;
  AMax := 1;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      V := DiffOf(K, I);
      if not Any then
      begin
        AMin := V;
        AMax := V;
        Any := True;
      end
      else
      begin
        AMin := Min(AMin, V);
        AMax := Max(AMax, V);
      end;
    end;
    if FShowLimits and Stats(K, B, SD) then
    begin
      AMin := Min(AMin, B - FLimitFactor * SD);
      AMax := Max(AMax, B + FLimitFactor * SD);
    end;
  end;
end;

function TBlandAltmanCtrl.IncludeZero: Boolean;
begin
  Result := True;
end;

procedure TBlandAltmanCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
var
  K: Integer;
  B, SD: Double;
begin
  if not FShowLimits then Exit;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible and Stats(K, B, SD) then
      AddNote(ANotes, FItems[K].DisplayName + ' : biais ' + DiffText(B) + ' ; limites ' +
        DiffText(B - FLimitFactor * SD) + ' / ' + DiffText(B + FLimitFactor * SD), FItems[K].Color);
end;

procedure TBlandAltmanCtrl.DrawXY(ARenderer: TChartRenderer);
var
  K, I, TH: Integer;
  X0, X1, B, SD: Double;
  C, P1, P2: TPointF;
  Col: TColor;

  procedure HLine(const AValue: Double; AWidth: Single; ADash: TChartDash);
  begin
    P1 := PointAt(XPix(X0), ValuePix(AValue));
    P2 := PointAt(XPix(X1), ValuePix(AValue));
    ARenderer.Line(P1.X, P1.Y, P2.X, P2.Y, ChartStroke(Col, AWidth, 230, ADash));
  end;

begin
  TH := ARenderer.TextHeight('Ag', Font);
  XDataRange(X0, X1);
  { reference : difference nulle }
  P1 := PointAt(CatStart, ValuePix(0));
  P2 := PointAt(CatStart + CatLength, ValuePix(0));
  ARenderer.Line(P1.X, P1.Y, P2.X, P2.Y, ChartStroke(ColorBorder, 1, 255, cdDot));
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible or not FShowLimits or not Stats(K, B, SD) then Continue;
    Col := FItems[K].Color;
    HLine(B, 1.8, cdSolid);
    HLine(B + FLimitFactor * SD, 1.4, cdDash);
    HLine(B - FLimitFactor * SD, 1.4, cdDash);
  end;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    Col := FItems[K].Color;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      C := CenterOf(K, I);
      DrawMarker(ARenderer, msCircle, C.X, C.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3),
        Round(FFillOpacity * 2.55));
      if ShowItemLabels and (FItems[K][I].Caption <> '') then
        ARenderer.LabelText(C.X + FMarkerSize / 2 + 3, C.Y - TH / 2, FItems[K][I].Caption, Font, Font.Color);
    end;
  end;
end;

procedure TBlandAltmanCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G, P: Integer;
  C: TPointF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then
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

function TBlandAltmanCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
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

function TBlandAltmanCtrl.HoverText(AIdx, ASub: Integer): string;
var
  P: TScatterPoint;
begin
  P := FItems[AIdx][ASub];
  Result := FItems[AIdx].DisplayName;
  if P.Caption <> '' then Result := Result + ' - ' + P.Caption;
  Result := Result + ' : A = ' + FormatFloat('0.##', P.X) + ', B = ' + FormatFloat('0.##', P.Y) +
    ' ; moyenne ' + FormatFloat('0.##', MeanOf(AIdx, ASub)) + ', ecart ' + DiffText(DiffOf(AIdx, ASub));
end;

end.
