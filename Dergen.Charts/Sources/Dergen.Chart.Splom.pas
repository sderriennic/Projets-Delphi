{******************************************************************************
 * Dergen.Chart.Splom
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
unit Dergen.Chart.Splom;

{ TSplomCtrl - matrice de nuages de points (scatter plot matrix, SPLOM) (Delphi 10.2), base sur Dergen.Chart.Base
  Chaque variable est une ligne ET une colonne : la cellule (ligne i, colonne j) croise la variable j (X) et la variable i (Y) ;
  la diagonale porte le nom et la plage de la variable.
  Axes  : une variable par axe (Caption, plage auto ou fixe, Inverted) ; memes classes que ParallelCoords
  Items : un enregistrement par point (individu) ; AddData(valeur) par variable (NaN = absent) ; AddItem puis AddData / SetData
  MarkerSize / FillOpacity : taille des marqueurs (pixels), transparence (0..100)
  ColorMode : pcItem = couleur de l'element ; pcByAxis = degrade ColorLow..ColorHigh selon la variable ColorAxis
  Orientation : coVertical (defaut : X = colonne, Y = ligne) ou coHorizontal (matrice transposee)
  Survol : Idx = enregistrement (repere dans toutes les cellules), Sub = variable de la colonne }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.ParallelCoords;

type
  TSplomCtrl = class;

  TSplomAxes = class(TParallelAxes)
  protected
    procedure Update(AItem: TCollectionItem); override;
  end;

  TSplomCtrl = class(TChartBase)
  private
    FItems: TParallelItems;
    FAxes: TSplomAxes;
    FOrientation: TChartOrientation;
    FMarkerSize, FFillOpacity, FColorAxis: Integer;
    FColorMode: TParallelColorMode;
    FColorLow, FColorHigh: TColor;
    FPlot: TRectF;
    FCW, FCH: Single;
    FLo, FHi: TArray<Double>;
    procedure SetItems(AValue: TParallelItems);
    procedure SetAxes(AValue: TSplomAxes);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TParallelColorMode);
    procedure SetColorAxis(AValue: Integer);
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    function AxisCount: Integer;
    function AxisCaption(AAxis: Integer): string;
    function Frac(AAxis: Integer; const AValue: Double): Double;
    function ItemColor(AK: Integer): TColor;
    function CellRect(ARow, ACol: Integer): TRectF;
    function XAxisOf(ARow, ACol: Integer): Integer;
    function YAxisOf(ARow, ACol: Integer): Integer;
    function PointIn(AK, ARow, ACol: Integer; out APt: TPointF): Boolean;
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    procedure BeforeRender; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TParallelItem;
    function AddAxis(const ACaption: string; AMin: Double = NaN; AMax: Double = NaN;
      AInverted: Boolean = False): TParallelAxis;
    procedure AxesChanged;
  published
    property Items: TParallelItems read FItems write SetItems;
    property Axes: TSplomAxes read FAxes write SetAxes;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 5;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 70;
    property ColorMode: TParallelColorMode read FColorMode write SetColorMode default pcItem;
    property ColorAxis: Integer read FColorAxis write SetColorAxis default 0;
    property ColorLow: TColor read FColorLow write SetColorLow default $00B4771F;
    property ColorHigh: TColor read FColorHigh write SetColorHigh default $002827D6;
  end;

implementation

{ TSplomAxes }

procedure TSplomAxes.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);
  if GetOwner is TSplomCtrl then
    TSplomCtrl(GetOwner).AxesChanged;
end;

{ TSplomCtrl }

constructor TSplomCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TParallelItems.Create(Self);
  FAxes := TSplomAxes.Create(Self);
  FMarkerSize := 5;
  FFillOpacity := 70;
  FColorLow := $00B4771F;
  FColorHigh := $002827D6;
  ShowLegend := False;
  Width := 520;
  Height := 480;
end;

destructor TSplomCtrl.Destroy;
begin
  FAxes.Free;
  FItems.Free;
  inherited Destroy;
end;

function TSplomCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TSplomCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TSplomCtrl.AxesChanged;
begin
  FStaticDirty := True;
  Redraw;
end;

procedure TSplomCtrl.SetItems(AValue: TParallelItems);
begin
  FItems.Assign(AValue);
end;

procedure TSplomCtrl.SetAxes(AValue: TSplomAxes);
begin
  FAxes.Assign(AValue);
end;

function TSplomCtrl.AddItem(const ACaption: string; AColor: TColor): TParallelItem;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

function TSplomCtrl.AddAxis(const ACaption: string; AMin, AMax: Double; AInverted: Boolean): TParallelAxis;
begin
  Result := FAxes.Add;
  Result.Caption := ACaption;
  Result.Inverted := AInverted;
  if not IsNaN(AMin) and not IsNaN(AMax) then
  begin
    Result.RangeMin := AMin;
    Result.RangeMax := AMax;
    Result.AutoRange := False;
  end;
end;

procedure TSplomCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSplomCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 2, 30);
  FStaticDirty := True;
  Redraw;
end;

procedure TSplomCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  FStaticDirty := True;
  Redraw;
end;

procedure TSplomCtrl.SetColorMode(AValue: TParallelColorMode);
begin
  FColorMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSplomCtrl.SetColorAxis(AValue: Integer);
begin
  FColorAxis := Max(AValue, 0);
  FStaticDirty := True;
  Redraw;
end;

procedure TSplomCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSplomCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TSplomCtrl.AxisCount: Integer;
var
  I: Integer;
begin
  Result := FAxes.Count;
  if Result = 0 then
    for I := 0 to FItems.Count - 1 do
      Result := Max(Result, FItems[I].DataCount);
end;

function TSplomCtrl.AxisCaption(AAxis: Integer): string;
begin
  if AAxis < FAxes.Count then Result := FAxes[AAxis].Caption else Result := 'Axe ' + IntToStr(AAxis + 1);
end;

{ plages des variables : fixes ou etendue des donnees }
procedure TSplomCtrl.BeforeRender;
var
  A, K: Integer;
  V, Lo, Hi: Double;
begin
  SetLength(FLo, AxisCount);
  SetLength(FHi, AxisCount);
  for A := 0 to AxisCount - 1 do
  begin
    if (A < FAxes.Count) and not FAxes[A].AutoRange then
    begin
      Lo := FAxes[A].RangeMin;
      Hi := FAxes[A].RangeMax;
    end
    else
    begin
      Lo := MaxDouble;
      Hi := -MaxDouble;
      for K := 0 to FItems.Count - 1 do
      begin
        if not FItems[K].Visible then Continue;
        V := FItems[K].Data[A];
        if IsNaN(V) then Continue;
        Lo := Min(Lo, V);
        Hi := Max(Hi, V);
      end;
      if Lo > Hi then
      begin
        Lo := 0;
        Hi := 1;
      end;
    end;
    if Hi - Lo < 1E-12 then
    begin
      Lo := Lo - 0.5;
      Hi := Hi + 0.5;
    end;
    FLo[A] := Lo;
    FHi[A] := Hi;
  end;
end;

function TSplomCtrl.Frac(AAxis: Integer; const AValue: Double): Double;
begin
  Result := EnsureRange((AValue - FLo[AAxis]) / (FHi[AAxis] - FLo[AAxis]), 0, 1);
  if (AAxis < FAxes.Count) and FAxes[AAxis].Inverted then Result := 1 - Result;
end;

function TSplomCtrl.ItemColor(AK: Integer): TColor;
var
  V: Double;
begin
  Result := FItems[AK].Color;
  if (FColorMode = pcByAxis) and (FColorAxis < AxisCount) then
  begin
    V := FItems[AK].Data[FColorAxis];
    if not IsNaN(V) then
      Result := ChartBlend(FColorLow, FColorHigh, Frac(FColorAxis, V));
  end;
end;

function TSplomCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := ItemColor(AIndex);
end;

procedure TSplomCtrl.DoLayout;
var
  M: Single;
  N: Integer;
begin
  M := BorderWidth + 6;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  N := Max(AxisCount, 1);
  FCW := FPlot.Width / N;
  FCH := FPlot.Height / N;
end;

function TSplomCtrl.CellRect(ARow, ACol: Integer): TRectF;
begin
  Result := RectF(FPlot.Left + ACol * FCW, FPlot.Top + ARow * FCH, FPlot.Left + (ACol + 1) * FCW,
    FPlot.Top + (ARow + 1) * FCH);
end;

function TSplomCtrl.XAxisOf(ARow, ACol: Integer): Integer;
begin
  if FOrientation = coVertical then Result := ACol else Result := ARow;
end;

function TSplomCtrl.YAxisOf(ARow, ACol: Integer): Integer;
begin
  if FOrientation = coVertical then Result := ARow else Result := ACol;
end;

{ position du point de l'enregistrement AK dans la cellule ; False si une valeur manque }
function TSplomCtrl.PointIn(AK, ARow, ACol: Integer; out APt: TPointF): Boolean;
var
  Rc: TRectF;
  VX, VY: Double;
  Pad: Single;
begin
  APt := PointF(0, 0);
  VX := FItems[AK].Data[XAxisOf(ARow, ACol)];
  VY := FItems[AK].Data[YAxisOf(ARow, ACol)];
  Result := not IsNaN(VX) and not IsNaN(VY);
  if not Result then Exit;
  Rc := CellRect(ARow, ACol);
  Pad := FMarkerSize / 2 + 3;
  APt := PointF(Rc.Left + Pad + Frac(XAxisOf(ARow, ACol), VX) * (Rc.Width - 2 * Pad),
    Rc.Bottom - Pad - Frac(YAxisOf(ARow, ACol), VY) * (Rc.Height - 2 * Pad));
end;

procedure TSplomCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  N, R, C, K, TW, TH: Integer;
  Rc: TRectF;
  P: TPointF;
  Col: TColor;
  Txt: string;
begin
  inherited PaintStatic(ARenderer);
  N := AxisCount;
  if N = 0 then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  for R := 0 to N - 1 do
    for C := 0 to N - 1 do
    begin
      Rc := CellRect(R, C);
      ARenderer.Rectangle(Rc.Left, Rc.Top, Rc.Width, Rc.Height, ChartFill(ColorBackCenter),
        ChartStroke(ColorGrid, 1));
      if R = C then
      begin
        Txt := AxisCaption(R);
        TW := ARenderer.TextWidth(Txt, Font);
        ARenderer.LabelText(Rc.Left + (Rc.Width - TW) / 2, Rc.Top + Rc.Height / 2 - TH, Txt, Font, Font.Color);
        Txt := FormatFloat('0.##', FLo[R]) + ' - ' + FormatFloat('0.##', FHi[R]);
        TW := ARenderer.TextWidth(Txt, Font);
        ARenderer.LabelText(Rc.Left + (Rc.Width - TW) / 2, Rc.Top + Rc.Height / 2 + 2, Txt, Font, ColorBorder);
        Continue;
      end;
      for K := 0 to FItems.Count - 1 do
      begin
        if not FItems[K].Visible or not PointIn(K, R, C, P) then Continue;
        Col := ItemColor(K);
        DrawMarker(ARenderer, msCircle, P.X, P.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3),
          Round(FFillOpacity * 2.55));
      end;
    end;
end;

procedure TSplomCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G, R, C: Integer;
  P: TPointF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then G := FSelIdx else G := FHoverIdx;
    if (G < 0) or (G >= FItems.Count) then Continue;
    for R := 0 to AxisCount - 1 do
      for C := 0 to AxisCount - 1 do
      begin
        if (R = C) or not PointIn(G, R, C, P) then Continue;
        ARenderer.Ellipse(P.X, P.Y, FMarkerSize / 2 + 3, FMarkerSize / 2 + 3, NoFill, ChartStroke(ColorSelection, 2));
      end;
  end;
end;

function TSplomCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  R, C, K, N: Integer;
  P: TPointF;
  D, Best: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  N := AxisCount;
  if (N = 0) or (FCW <= 0) or (FCH <= 0) or (AX < FPlot.Left) or (AX >= FPlot.Right) or (AY < FPlot.Top) or
     (AY >= FPlot.Bottom) then Exit;
  C := Trunc((AX - FPlot.Left) / FCW);
  R := Trunc((AY - FPlot.Top) / FCH);
  if (R = C) or (R < 0) or (R >= N) or (C < 0) or (C >= N) then Exit;
  Best := Sqr(FMarkerSize / 2 + 4);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible or not PointIn(K, R, C, P) then Continue;
    D := Sqr(AX - P.X) + Sqr(AY - P.Y);
    if D <= Best then
    begin
      Best := D;
      AIdx := K;
      ASub := C;
      Result := True;
    end;
  end;
end;

function TSplomCtrl.HoverText(AIdx, ASub: Integer): string;
var
  I: Integer;
begin
  Result := FItems[AIdx].DisplayName + ' :';
  for I := 0 to AxisCount - 1 do
    if not IsNaN(FItems[AIdx].Data[I]) then
      Result := Result + ' ' + AxisCaption(I) + '=' + FormatFloat('0.##', FItems[AIdx].Data[I]) + ' ;';
end;

end.
