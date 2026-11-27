{******************************************************************************
 * Dergen.Chart.Bar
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
unit Dergen.Chart.Bar;

{ TBarCtrl - barres (bar / column chart) (Delphi 10.2), base sur Dergen.Chart.Series
  StepLabels : etiquettes des etapes ; Items : series, AddItem puis AddData / SetData
  BarMode    : bmGrouped (cote a cote), bmStacked (empilees), bmPercent (empilees, 100 %)
  BarWidth   : largeur de la barre (ou du groupe) en % de la place de l'etape (defaut 70)
  BarGap     : espace entre barres d'un groupe, en pixels (bmGrouped, defaut 2)
  ShowItemLabels : valeur ecrite sur la barre (si la place le permet) ; en bmPercent : le pourcentage
  Orientation : coVertical (colonnes) ou coHorizontal (barres horizontales)
  Valeur manquante (NaN) : barre absente
  Survol : Idx = serie, Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Series;

type
  TBarMode = (bmGrouped, bmStacked, bmPercent);

  TBarCtrl = class(TSeriesChart)
  private
    FBarMode: TBarMode;
    FBarWidth, FBarGap: Integer;
    procedure SetBarMode(AValue: TBarMode);
    procedure SetBarWidth(AValue: Integer);
    procedure SetBarGap(AValue: Integer);
    function VisibleCount: Integer;
    function VisibleRank(AK: Integer): Integer;
    function StackTotal(AStep: Integer): Double;
    function Span(AK, AStep: Integer; out AV0, AV1: Double): Boolean;
    function BarRect(AK, AStep: Integer): TRectF;
  protected
    function IncludeZero: Boolean; override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property BarMode: TBarMode read FBarMode write SetBarMode default bmGrouped;
    property BarWidth: Integer read FBarWidth write SetBarWidth default 70;
    property BarGap: Integer read FBarGap write SetBarGap default 2;
  end;

implementation

constructor TBarCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBarWidth := 70;
  FBarGap := 2;
end;

procedure TBarCtrl.SetBarMode(AValue: TBarMode);
begin
  FBarMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TBarCtrl.SetBarWidth(AValue: Integer);
begin
  FBarWidth := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TBarCtrl.SetBarGap(AValue: Integer);
begin
  FBarGap := EnsureRange(AValue, 0, 20);
  Redraw;
end;

function TBarCtrl.IncludeZero: Boolean;
begin
  Result := True;
end;

function TBarCtrl.VisibleCount: Integer;
var
  K: Integer;
begin
  Result := 0;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible then Inc(Result);
end;

{ rang de la serie K parmi les series visibles }
function TBarCtrl.VisibleRank(AK: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to AK - 1 do
    if FItems[I].Visible then Inc(Result);
end;

function TBarCtrl.StackTotal(AStep: Integer): Double;
var
  K: Integer;
begin
  Result := 0;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible then Result := Result + Abs(Nz(K, AStep));
end;

{ intervalle de valeurs occupe par la barre (K, S) ; False si absente }
function TBarCtrl.Span(AK, AStep: Integer; out AV0, AV1: Double): Boolean;
var
  I: Integer;
  V, Tot, PosSum, NegSum: Double;
begin
  AV0 := 0;
  AV1 := 0;
  Result := False;
  if (AK < 0) or (AK >= FItems.Count) or not FItems[AK].Visible then Exit;
  V := ValueAt(AK, AStep);
  if IsNaN(V) then Exit;
  Result := True;
  if FBarMode = bmGrouped then
  begin
    AV1 := V;
    Exit;
  end;
  Tot := 1;
  if FBarMode = bmPercent then
  begin
    Tot := StackTotal(AStep);
    if Tot <= 0 then Tot := 1;
  end;
  PosSum := 0;
  NegSum := 0;
  for I := 0 to AK - 1 do
    if FItems[I].Visible then
      if Nz(I, AStep) >= 0 then PosSum := PosSum + Nz(I, AStep) else NegSum := NegSum + Nz(I, AStep);
  if FBarMode = bmPercent then
  begin
    V := V / Tot * 100;
    PosSum := PosSum / Tot * 100;
    NegSum := NegSum / Tot * 100;
  end;
  if V >= 0 then
  begin
    AV0 := PosSum;
    AV1 := PosSum + V;
  end
  else
  begin
    AV0 := NegSum;
    AV1 := NegSum + V;
  end;
end;

procedure TBarCtrl.DataRange(out AMin, AMax: Double);
var
  S: Integer;
  K: Integer;
  PosSum, NegSum, V: Double;
begin
  if FBarMode = bmPercent then
  begin
    AMin := 0;
    AMax := 100;
    Exit;
  end;
  if FBarMode = bmGrouped then
  begin
    ValueExtent(AMin, AMax);
    Exit;
  end;
  AMin := 0;
  AMax := 1;
  for S := 0 to StepCount - 1 do
  begin
    PosSum := 0;
    NegSum := 0;
    for K := 0 to FItems.Count - 1 do
    begin
      if not FItems[K].Visible then Continue;
      V := Nz(K, S);
      if V >= 0 then PosSum := PosSum + V else NegSum := NegSum + V;
    end;
    AMin := Min(AMin, NegSum);
    AMax := Max(AMax, PosSum);
  end;
end;

function TBarCtrl.BarRect(AK, AStep: Integer): TRectF;
var
  V0, V1: Double;
  W, Gr, C0, C1: Single;
  N, Rk: Integer;
begin
  Result := RectF(0, 0, 0, 0);
  if not Span(AK, AStep, V0, V1) then Exit;
  W := CatBand * FBarWidth / 100;
  if FBarMode = bmGrouped then
  begin
    N := Max(VisibleCount, 1);
    Rk := VisibleRank(AK);
    Gr := (W - FBarGap * (N - 1)) / N;
    if Gr < 1 then Gr := 1;
    C0 := CatCenter(AStep) - W / 2 + Rk * (Gr + FBarGap);
    C1 := C0 + Gr;
  end
  else
  begin
    C0 := CatCenter(AStep) - W / 2;
    C1 := C0 + W;
  end;
  Result := AxisRect(C0, C1, ValuePix(V0), ValuePix(V1));
end;

procedure TBarCtrl.PaintData(ARenderer: TChartRenderer);
var
  K, S: Integer;
  Rc: TRectF;
  Col: TColor;
  Txt: string;
  V0, V1: Double;
  TW, TH: Integer;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for S := 0 to StepCount - 1 do
    for K := 0 to FItems.Count - 1 do
    begin
      if not Span(K, S, V0, V1) then Continue;
      Rc := BarRect(K, S);
      if (Rc.Width < 0.5) and (Rc.Height < 0.5) then Continue;
      Col := FItems[K].Color;
      FillBar(ARenderer, Rc.Left, Rc.Top, Rc.Width, Rc.Height, Col, ChartStroke(ChartBlend(Col, clBlack, 0.3), 1));
      if not ShowItemLabels then Continue;
      if FBarMode = bmPercent then
        Txt := FormatFloat('0.#', V1 - V0) + ' %'
      else
        Txt := FormatValue(ValueAt(K, S));
      TW := ARenderer.TextWidth(Txt, Font);
      if FBarMode = bmGrouped then
      begin
        { au-dela de l'extremite de la barre }
        if Orientation = coVertical then
        begin
          if TW + 2 <= Rc.Width + FBarGap then
            if V1 >= 0 then
              ARenderer.LabelText(Rc.Left + Rc.Width / 2 - TW / 2, Rc.Top - TH - 2, Txt, Font, Font.Color)
            else
              ARenderer.LabelText(Rc.Left + Rc.Width / 2 - TW / 2, Rc.Bottom + 2, Txt, Font, Font.Color);
        end
        else if TH + 2 <= Rc.Height + FBarGap then
          if V1 >= 0 then
            ARenderer.LabelText(Rc.Right + 4, Rc.Top + Rc.Height / 2 - TH / 2, Txt, Font, Font.Color)
          else
            ARenderer.LabelText(Rc.Left - 4 - TW, Rc.Top + Rc.Height / 2 - TH / 2, Txt, Font, Font.Color);
      end
      else if (TW + 4 <= Rc.Width) and (TH + 2 <= Rc.Height) then
        ARenderer.Text(Rc.Left + Rc.Width / 2 - TW / 2, Rc.Top + Rc.Height / 2 - TH / 2, Txt, Font, TextOn(Col));
    end;
end;

procedure TBarCtrl.PaintDynamic(ARenderer: TChartRenderer);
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

function TBarCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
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
  for K := FItems.Count - 1 downto 0 do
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

function TBarCtrl.HoverText(AIdx, ASub: Integer): string;
var
  Tot: Double;
begin
  Result := inherited HoverText(AIdx, ASub);
  if FBarMode = bmPercent then
  begin
    Tot := StackTotal(ASub);
    if Tot > 0 then
      Result := Result + ' (' + FormatFloat('0.#', Abs(Nz(AIdx, ASub)) / Tot * 100) + ' %)';
  end;
end;

end.
