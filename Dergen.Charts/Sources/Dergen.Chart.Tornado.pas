{******************************************************************************
 * Dergen.Chart.Tornado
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
unit Dergen.Chart.Tornado;

{ TTornadoCtrl - pyramide (barres dos a dos) et tornado de sensibilite (Delphi 10.2), base sur Dergen.Chart.Series
  StepLabels : etiquettes des lignes (tranches d'age, parametres...) ; Items : deux series utiles
  Serie 0 = cote gauche (ou cas bas), serie 1 = cote droit (ou cas haut) ; AddItem puis AddData / SetData
  Mode       : tmPyramid = valeurs positives dessinees de part et d'autre de zero, axe en valeurs absolues
               tmTornado = barres de BaseValue jusqu'a la valeur (cas bas / cas haut d'un parametre)
  BaseValue  : valeur centrale du mode tmTornado (resultat de reference, defaut 0)
  BarWidth   : epaisseur de la barre en % de la place de la ligne (defaut 70)
  ShowCenterLine : trait a zero (ou a BaseValue)
  ShowItemLabels : valeur ecrite au bout de la barre
  Orientation : coHorizontal (defaut, lignes en colonne) ou coVertical
  Valeur manquante (NaN) : barre absente
  Survol : Idx = serie, Sub = ligne }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Series;

type
  TTornadoMode = (tmPyramid, tmTornado);

  TTornadoCtrl = class(TSeriesChart)
  private
    FMode: TTornadoMode;
    FBaseValue: Double;
    FBarWidth: Integer;
    FShowCenterLine: Boolean;
    procedure SetMode(AValue: TTornadoMode);
    procedure SetBaseValue(AValue: Double);
    procedure SetBarWidth(AValue: Integer);
    procedure SetShowCenterLine(AValue: Boolean);
    function Center: Double;
    function Span(AK, AStep: Integer; out AV0, AV1: Double): Boolean;
    function BarRect(AK, AStep: Integer): TRectF;
  protected
    function IncludeZero: Boolean; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function FormatValue(const AValue: Double): string; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Mode: TTornadoMode read FMode write SetMode default tmPyramid;
    property BaseValue: Double read FBaseValue write SetBaseValue;
    property BarWidth: Integer read FBarWidth write SetBarWidth default 70;
    property ShowCenterLine: Boolean read FShowCenterLine write SetShowCenterLine default True;
  end;

implementation

constructor TTornadoCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Orientation := coHorizontal;
  FBarWidth := 70;
  FShowCenterLine := True;
end;

procedure TTornadoCtrl.SetMode(AValue: TTornadoMode);
begin
  FMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TTornadoCtrl.SetBaseValue(AValue: Double);
begin
  FBaseValue := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TTornadoCtrl.SetBarWidth(AValue: Integer);
begin
  FBarWidth := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TTornadoCtrl.SetShowCenterLine(AValue: Boolean);
begin
  FShowCenterLine := AValue;
  Redraw;
end;

function TTornadoCtrl.IncludeZero: Boolean;
begin
  Result := FMode = tmPyramid;
end;

{ valeur centrale : zero (pyramide) ou BaseValue (tornado) }
function TTornadoCtrl.Center: Double;
begin
  if FMode = tmTornado then Result := FBaseValue else Result := 0;
end;

{ intervalle de valeurs occupe par la barre (K, S) ; False si absente ou serie hors usage }
function TTornadoCtrl.Span(AK, AStep: Integer; out AV0, AV1: Double): Boolean;
var
  V: Double;
begin
  AV0 := Center;
  AV1 := AV0;
  Result := False;
  if (AK < 0) or (AK > 1) or (AK >= FItems.Count) or not FItems[AK].Visible then Exit;
  V := ValueAt(AK, AStep);
  if IsNaN(V) then Exit;
  Result := True;
  if FMode = tmPyramid then
  begin
    if AK = 0 then AV1 := -Abs(V) else AV1 := Abs(V);
  end
  else
    AV1 := V;
end;

procedure TTornadoCtrl.DataRange(out AMin, AMax: Double);
var
  K, S: Integer;
  V0, V1, M: Double;
  Any: Boolean;
begin
  Any := False;
  AMin := 0;
  AMax := 1;
  for K := 0 to 1 do
    for S := 0 to StepCount - 1 do
    begin
      if not Span(K, S, V0, V1) then Continue;
      if not Any then
      begin
        AMin := Min(V0, V1);
        AMax := Max(V0, V1);
        Any := True;
      end
      else
      begin
        AMin := Min(AMin, Min(V0, V1));
        AMax := Max(AMax, Max(V0, V1));
      end;
    end;
  if FMode = tmPyramid then
  begin
    { echelle symetrique autour de zero }
    M := Max(Abs(AMin), Abs(AMax));
    if M <= 0 then M := 1;
    AMin := -M;
    AMax := M;
  end;
end;

{ pyramide : axe en valeurs absolues }
function TTornadoCtrl.FormatValue(const AValue: Double): string;
begin
  if FMode = tmPyramid then
    Result := inherited FormatValue(Abs(AValue))
  else
    Result := inherited FormatValue(AValue);
end;

function TTornadoCtrl.BarRect(AK, AStep: Integer): TRectF;
var
  V0, V1: Double;
  W, C0: Single;
begin
  Result := RectF(0, 0, 0, 0);
  if not Span(AK, AStep, V0, V1) then Exit;
  W := CatBand * FBarWidth / 100;
  C0 := CatCenter(AStep) - W / 2;
  Result := AxisRect(C0, C0 + W, ValuePix(V0), ValuePix(V1));
end;

procedure TTornadoCtrl.PaintData(ARenderer: TChartRenderer);
var
  K, S: Integer;
  Rc: TRectF;
  Col: TColor;
  Txt: string;
  V0, V1: Double;
  TW, TH: Integer;
  P0, P1: TPointF;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for K := 0 to 1 do
    for S := 0 to StepCount - 1 do
    begin
      if not Span(K, S, V0, V1) then Continue;
      Rc := BarRect(K, S);
      if (Rc.Width < 0.5) and (Rc.Height < 0.5) then Continue;
      Col := FItems[K].Color;
      FillBar(ARenderer, Rc.Left, Rc.Top, Rc.Width, Rc.Height, Col, ChartStroke(ChartBlend(Col, clBlack, 0.3), 1));
      if not ShowItemLabels then Continue;
      Txt := FormatValue(ValueAt(K, S));
      TW := ARenderer.TextWidth(Txt, Font);
      { au-dela de l'extremite de la barre }
      if Orientation = coVertical then
      begin
        if V1 >= V0 then
          ARenderer.LabelText(Rc.Left + Rc.Width / 2 - TW / 2, Rc.Top - TH - 2, Txt, Font, Font.Color)
        else
          ARenderer.LabelText(Rc.Left + Rc.Width / 2 - TW / 2, Rc.Bottom + 2, Txt, Font, Font.Color);
      end
      else if V1 >= V0 then
        ARenderer.LabelText(Rc.Right + 4, Rc.Top + Rc.Height / 2 - TH / 2, Txt, Font, Font.Color)
      else
        ARenderer.LabelText(Rc.Left - 4 - TW, Rc.Top + Rc.Height / 2 - TH / 2, Txt, Font, Font.Color);
    end;
  if FShowCenterLine then
  begin
    P0 := PointAt(CatStart, ValuePix(Center));
    P1 := PointAt(CatStart + CatLength, ValuePix(Center));
    ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(ColorBorder, 1.5));
  end;
end;

procedure TTornadoCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, S: Integer;
  Rc: TRectF;
  V0, V1: Double;
begin
  if FHoverIdx >= 0 then
  begin
    K := FHoverIdx;
    S := FHoverSub;
  end
  else
  begin
    K := FSelIdx;
    S := FSelSub;
  end;
  if not Span(K, S, V0, V1) then Exit;
  Rc := BarRect(K, S);
  ARenderer.Rectangle(Rc.Left - 1, Rc.Top - 1, Rc.Width + 2, Rc.Height + 2, NoFill, ChartStroke(ColorSelection, 2.5));
end;

function TTornadoCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, S: Integer;
  A, B: Double;
  Rc: TRectF;
  V0, V1: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if StepCount = 0 then Exit;
  PointToData(AX, AY, A, B);
  S := Round(A);
  if (S < 0) or (S >= StepCount) then Exit;
  for K := 1 downto 0 do
  begin
    if not Span(K, S, V0, V1) then Continue;
    Rc := BarRect(K, S);
    if (AX >= Rc.Left - 1) and (AX <= Rc.Right + 1) and (AY >= Rc.Top - 1) and (AY <= Rc.Bottom + 1) then
    begin
      AIdx := K;
      ASub := S;
      Result := True;
      Exit;
    end;
  end;
end;

end.
