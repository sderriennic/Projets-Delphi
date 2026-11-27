{******************************************************************************
 * Dergen.Chart.ParallelCoords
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
unit Dergen.Chart.ParallelCoords;

{ TParallelCoordsCtrl - coordonnees paralleles (Delphi 10.2), base sur TChartBase
  Axes  : un axe par dimension (Caption, plage auto ou fixe, Inverted)
  Items : un enregistrement par polyligne ; AddData(valeur) par axe (NaN = absent, la ligne est interrompue)
  Orientation : coVertical = axes verticaux (classique, defaut), coHorizontal = axes horizontaux empiles
  ColorMode : pcItem = couleur de l'element ; pcByAxis = degrade ColorLow..ColorHigh selon l'axe ColorAxis
  Survol : Idx = enregistrement, Sub = axe le plus proche }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TParallelColorMode = (pcItem, pcByAxis);

  TParallelAxis = class(TCollectionItem)
  private
    FCaption: string;
    FAuto: Boolean;
    FRangeMin, FRangeMax: Double;
    FInverted: Boolean;
    FFormat: string;
    procedure SetCaption(const AValue: string);
    procedure SetAuto(AValue: Boolean);
    procedure SetRangeMin(const AValue: Double);
    procedure SetRangeMax(const AValue: Double);
    procedure SetInverted(AValue: Boolean);
    procedure SetFormat(const AValue: string);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property Caption: string read FCaption write SetCaption;
    property AutoRange: Boolean read FAuto write SetAuto default True;
    property RangeMin: Double read FRangeMin write SetRangeMin;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property Inverted: Boolean read FInverted write SetInverted default False;
    property Format: string read FFormat write SetFormat;
  end;

  TParallelAxes = class(TOwnedCollection)
  private
    function GetItem(AIndex: Integer): TParallelAxis;
    procedure SetItem(AIndex: Integer; AValue: TParallelAxis);
  protected
    procedure Update(AItem: TCollectionItem); override;
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TParallelAxis;
    property Items[Index: Integer]: TParallelAxis read GetItem write SetItem; default;
  end;

  TParallelItem = class(TChartItem)
  private
    FValues: TList<Double>;
    function GetValue(AIndex: Integer): Double;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddData(const AValue: Double): Integer;
    procedure SetData(const AValues: array of Double);
    property Data[I: Integer]: Double read GetValue;
  end;

  TParallelItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TParallelItem;
    procedure SetItem(AIndex: Integer; AValue: TParallelItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TParallelItem;
    property Items[Index: Integer]: TParallelItem read GetItem write SetItem; default;
  end;

  TParallelCoordsCtrl = class(TChartBase)
  private
    FItems: TParallelItems;
    FAxes: TParallelAxes;
    FOrientation: TChartOrientation;
    FSmooth, FDimOthers: Boolean;
    FLineWidth: Integer;
    FLineOpacity: Integer;
    FColorMode: TParallelColorMode;
    FColorAxis: Integer;
    FColorLow, FColorHigh: TColor;
    FPlot: TRectF;
    FLo, FHi: TArray<Double>;
    FRightPad: Integer;
    procedure SetItems(AValue: TParallelItems);
    procedure SetAxes(AValue: TParallelAxes);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetSmooth(AValue: Boolean);
    procedure SetDimOthers(AValue: Boolean);
    procedure SetLineWidth(AValue: Integer);
    procedure SetLineOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TParallelColorMode);
    procedure SetColorAxis(AValue: Integer);
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    function AxisCount: Integer;
    function AxisFormat(AA: Integer; const AValue: Double): string;
    function AxisFrac(AA: Integer; const AValue: Double): Double;
    function PointOf(AA: Integer; const AValue: Double): TPointF;
    function AxisAnchor(AA: Integer): Single;
    function LineColor(AK: Integer): TColor;
    procedure RunPoints(AK, A0, A1: Integer; out AP: TArray<TPointF>);
    procedure DrawLine(ARenderer: TChartRenderer; AK: Integer; AWidth: Single; AAlpha: Integer);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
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
    property Axes: TParallelAxes read FAxes write SetAxes;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property Smooth: Boolean read FSmooth write SetSmooth default False;
    property DimOthers: Boolean read FDimOthers write SetDimOthers default True;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property LineOpacity: Integer read FLineOpacity write SetLineOpacity default 150;
    property ColorMode: TParallelColorMode read FColorMode write SetColorMode default pcItem;
    property ColorAxis: Integer read FColorAxis write SetColorAxis default 0;
    property ColorLow: TColor read FColorLow write SetColorLow default $00B4771F;
    property ColorHigh: TColor read FColorHigh write SetColorHigh default $002827D6;
  end;


implementation



{ TParallelAxis }

constructor TParallelAxis.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FAuto := True;
  FRangeMin := 0;
  FRangeMax := 100;
  FCaption := 'Axe ' + IntToStr(Index + 1);
end;

procedure TParallelAxis.Assign(ASource: TPersistent);
begin
  if ASource is TParallelAxis then
  begin
    FCaption := TParallelAxis(ASource).FCaption;
    FAuto := TParallelAxis(ASource).FAuto;
    FRangeMin := TParallelAxis(ASource).FRangeMin;
    FRangeMax := TParallelAxis(ASource).FRangeMax;
    FInverted := TParallelAxis(ASource).FInverted;
    FFormat := TParallelAxis(ASource).FFormat;
    Changed(False);
  end
  else
    inherited Assign(ASource);
end;

procedure TParallelAxis.SetCaption(const AValue: string);
begin
  FCaption := AValue;
  Changed(False);
end;

procedure TParallelAxis.SetAuto(AValue: Boolean);
begin
  FAuto := AValue;
  Changed(False);
end;

procedure TParallelAxis.SetRangeMin(const AValue: Double);
begin
  FRangeMin := AValue;
  Changed(False);
end;

procedure TParallelAxis.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  Changed(False);
end;

procedure TParallelAxis.SetInverted(AValue: Boolean);
begin
  FInverted := AValue;
  Changed(False);
end;

procedure TParallelAxis.SetFormat(const AValue: string);
begin
  FFormat := AValue;
  Changed(False);
end;

{ TParallelAxes }

constructor TParallelAxes.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TParallelAxis);
end;

function TParallelAxes.Add: TParallelAxis;
begin
  Result := TParallelAxis(inherited Add);
end;

function TParallelAxes.GetItem(AIndex: Integer): TParallelAxis;
begin
  Result := TParallelAxis(inherited GetItem(AIndex));
end;

procedure TParallelAxes.SetItem(AIndex: Integer; AValue: TParallelAxis);
begin
  inherited SetItem(AIndex, AValue);
end;

procedure TParallelAxes.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);
  if GetOwner is TParallelCoordsCtrl then
    TParallelCoordsCtrl(GetOwner).AxesChanged;
end;

{ TParallelItem }

constructor TParallelItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
end;

destructor TParallelItem.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TParallelItem.Assign(ASource: TPersistent);
begin
  if ASource is TParallelItem then
  begin
    FValues.Clear;
    FValues.AddRange(TParallelItem(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure TParallelItem.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TParallelItem.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TParallelItem.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := NaN;
end;

function TParallelItem.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure TParallelItem.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

{ TParallelItems }

constructor TParallelItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TParallelItem);
end;

function TParallelItems.Add: TParallelItem;
begin
  Result := TParallelItem(inherited Add);
end;

function TParallelItems.GetItem(AIndex: Integer): TParallelItem;
begin
  Result := TParallelItem(inherited GetItem(AIndex));
end;

procedure TParallelItems.SetItem(AIndex: Integer; AValue: TParallelItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TParallelCoordsCtrl }

constructor TParallelCoordsCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TParallelItems.Create(Self);
  FAxes := TParallelAxes.Create(Self);
  FOrientation := coVertical;
  FDimOthers := True;
  FLineWidth := 2;
  FLineOpacity := 150;
  FColorLow := $00B4771F;
  FColorHigh := $002827D6;
end;

destructor TParallelCoordsCtrl.Destroy;
begin
  FAxes.Free;
  FItems.Free;
  inherited Destroy;
end;

function TParallelCoordsCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TParallelCoordsCtrl.SetItems(AValue: TParallelItems);
begin
  FItems.Assign(AValue);
end;

procedure TParallelCoordsCtrl.SetAxes(AValue: TParallelAxes);
begin
  FAxes.Assign(AValue);
end;

procedure TParallelCoordsCtrl.AxesChanged;
begin
  FStaticDirty := True;
  Redraw;
end;

function TParallelCoordsCtrl.AddItem(const ACaption: string; AColor: TColor): TParallelItem;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

function TParallelCoordsCtrl.AddAxis(const ACaption: string; AMin, AMax: Double;
  AInverted: Boolean): TParallelAxis;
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

procedure TParallelCoordsCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.SetSmooth(AValue: Boolean);
begin
  FSmooth := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.SetDimOthers(AValue: Boolean);
begin
  FDimOthers := AValue;
  Invalidate;
end;

procedure TParallelCoordsCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.SetLineOpacity(AValue: Integer);
begin
  FLineOpacity := EnsureRange(AValue, 10, 255);
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.SetColorMode(AValue: TParallelColorMode);
begin
  FColorMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.SetColorAxis(AValue: Integer);
begin
  FColorAxis := Max(AValue, 0);
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TParallelCoordsCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ ---- donnees ---- }

function TParallelCoordsCtrl.AxisCount: Integer;
var
  I: Integer;
begin
  Result := FAxes.Count;
  if Result = 0 then
    for I := 0 to FItems.Count - 1 do
      Result := Max(Result, FItems[I].DataCount);
end;

procedure TParallelCoordsCtrl.BeforeRender;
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

function TParallelCoordsCtrl.AxisFormat(AA: Integer; const AValue: Double): string;
begin
  if (AA < FAxes.Count) and (FAxes[AA].Format <> '') then
    Result := FormatFloat(FAxes[AA].Format, AValue)
  else
    Result := FormatFloat('0.##', AValue);
end;

{ fraction 0..1 de la valeur le long de l'axe (inversion comprise) }
function TParallelCoordsCtrl.AxisFrac(AA: Integer; const AValue: Double): Double;
begin
  Result := EnsureRange((AValue - FLo[AA]) / (FHi[AA] - FLo[AA]), 0, 1);
  if (AA < FAxes.Count) and FAxes[AA].Inverted then Result := 1 - Result;
end;

function TParallelCoordsCtrl.AxisAnchor(AA: Integer): Single;
var
  N: Integer;
begin
  N := Max(AxisCount - 1, 1);
  if FOrientation = coVertical then
    Result := FPlot.Left + AA / N * FPlot.Width
  else
    Result := FPlot.Top + AA / N * FPlot.Height;
end;

function TParallelCoordsCtrl.PointOf(AA: Integer; const AValue: Double): TPointF;
var
  T: Double;
begin
  T := AxisFrac(AA, AValue);
  if FOrientation = coVertical then
    Result := PointF(AxisAnchor(AA), FPlot.Bottom - T * FPlot.Height)
  else
    Result := PointF(FPlot.Left + T * FPlot.Width, AxisAnchor(AA));
end;

function TParallelCoordsCtrl.LineColor(AK: Integer): TColor;
var
  V: Double;
begin
  Result := FItems[AK].Color;
  if (FColorMode = pcByAxis) and (FColorAxis < AxisCount) then
  begin
    V := FItems[AK].Data[FColorAxis];
    if not IsNaN(V) then
      Result := ChartBlend(FColorLow, FColorHigh, AxisFrac(FColorAxis, V));
  end;
end;

{ ---- mise en page ---- }

procedure TParallelCoordsCtrl.DoLayout;
var
  M, TH, I, A, MaxCap, MaxTick, N: Integer;
  L, T, Rt, Bt: Single;
  Q: Double;
begin
  M := BorderWidth + 6;
  TH := FRenderer.TextHeight('Ag', Font);
  N := AxisCount;
  MaxCap := 0;
  MaxTick := 0;
  for A := 0 to N - 1 do
  begin
    if A < FAxes.Count then
      MaxCap := Max(MaxCap, FRenderer.TextWidth(FAxes[A].Caption, Font));
    if (Length(FLo) = N) then
      MaxTick := Max(MaxTick, Max(FRenderer.TextWidth(AxisFormat(A, FLo[A]), Font),
        FRenderer.TextWidth(AxisFormat(A, FHi[A]), Font)));
  end;
  FRightPad := 0;
  if ShowItemLabels then
    for I := 0 to FItems.Count - 1 do
      FRightPad := Max(FRightPad, FRenderer.TextWidth(FItems[I].DisplayName, Font) + 14);
  Q := 0;
  if FOrientation = coVertical then
  begin
    L := AreaLeft + M + MaxTick + 6;
    T := FTitleH + M + TH + 8;
    Rt := AreaRight - M - FRightPad;
    Bt := ClientHeight - M - TH / 2;
  end
  else
  begin
    L := AreaLeft + M + MaxCap + 10;
    T := FTitleH + M + TH + 6;
    Rt := AreaRight - M - MaxTick / 2 - FRightPad;
    Bt := ClientHeight - M;
  end;
  if Rt - L < 20 then Rt := L + 20;
  if Bt - T < 20 then Bt := T + 20;
  FPlot := RectF(L + Q, T, Rt, Bt);
end;

{ ---- dessin ---- }

{ points de la serie K entre les axes A0 et A1 (tous presents) ; lissage : S entre axes voisins }
procedure TParallelCoordsCtrl.RunPoints(AK, A0, A1: Integer; out AP: TArray<TPointF>);
const
  NS = 14;
var
  A, I, Cnt: Integer;
  Pa, Pb, C1, C2: TPointF;
  T, U: Single;
begin
  SetLength(AP, 0);
  if not FSmooth then
  begin
    SetLength(AP, A1 - A0 + 1);
    for A := A0 to A1 do
      AP[A - A0] := PointOf(A, FItems[AK].Data[A]);
    Exit;
  end;
  Cnt := (A1 - A0) * NS + 1;
  SetLength(AP, Cnt);
  AP[0] := PointOf(A0, FItems[AK].Data[A0]);
  for A := A0 to A1 - 1 do
  begin
    Pa := PointOf(A, FItems[AK].Data[A]);
    Pb := PointOf(A + 1, FItems[AK].Data[A + 1]);
    if FOrientation = coVertical then
    begin
      C1 := PointF((Pa.X + Pb.X) / 2, Pa.Y);
      C2 := PointF((Pa.X + Pb.X) / 2, Pb.Y);
    end
    else
    begin
      C1 := PointF(Pa.X, (Pa.Y + Pb.Y) / 2);
      C2 := PointF(Pb.X, (Pa.Y + Pb.Y) / 2);
    end;
    for I := 1 to NS do
    begin
      T := I / NS;
      U := 1 - T;
      AP[(A - A0) * NS + I] := PointF(
        U * U * U * Pa.X + 3 * U * U * T * C1.X + 3 * U * T * T * C2.X + T * T * T * Pb.X,
        U * U * U * Pa.Y + 3 * U * U * T * C1.Y + 3 * U * T * T * C2.Y + T * T * T * Pb.Y);
    end;
  end;
end;

procedure TParallelCoordsCtrl.DrawLine(ARenderer: TChartRenderer; AK: Integer; AWidth: Single;
  AAlpha: Integer);
var
  A, A0, N, TH: Integer;
  P: TArray<TPointF>;
  Col: TColor;
  Last: Integer;
  Q: TPointF;
begin
  N := AxisCount;
  Col := LineColor(AK);
  A := 0;
  Last := -1;
  while A < N do
  begin
    if IsNaN(FItems[AK].Data[A]) then
    begin
      Inc(A);
      Continue;
    end;
    A0 := A;
    while (A + 1 < N) and not IsNaN(FItems[AK].Data[A + 1]) do Inc(A);
    if A > A0 then
    begin
      RunPoints(AK, A0, A, P);
      ARenderer.Polyline(P, ChartStroke(Col, AWidth, AAlpha));
    end
    else
    begin
      Q := PointOf(A, FItems[AK].Data[A]);
      ARenderer.Marker(msCircle, Q.X, Q.Y, AWidth + 3, Col, Col);
    end;
    Last := A;
    Inc(A);
  end;
  if ShowItemLabels and (Last >= 0) and (AAlpha >= 200) then
  begin
    TH := ARenderer.TextHeight('Ag', Font);
    Q := PointOf(Last, FItems[AK].Data[Last]);
    if FOrientation = coVertical then
      ARenderer.LabelText(Q.X + 8, Q.Y - TH / 2, FItems[AK].DisplayName, Font, Col)
    else
      ARenderer.LabelText(Q.X - ARenderer.TextWidth(FItems[AK].DisplayName, Font) / 2, Q.Y + 6,
        FItems[AK].DisplayName, Font, Col);
  end;
end;

procedure TParallelCoordsCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  A, K, I, N, TH, W: Integer;
  X, Y, Step, V, V0: Double;
  P0, P1: TPointF;
  Txt: string;
begin
  N := AxisCount;
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  if (N < 2) or (Length(FLo) <> N) then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  { lignes des enregistrements }
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible then DrawLine(ARenderer, K, FLineWidth, FLineOpacity);
  { axes, graduations, titres }
  for A := 0 to N - 1 do
  begin
    P0 := PointOf(A, FLo[A]);
    P1 := PointOf(A, FHi[A]);
    if (A < FAxes.Count) and FAxes[A].Inverted then
    begin
      P0 := PointOf(A, FHi[A]);
      P1 := PointOf(A, FLo[A]);
    end;
    ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(ColorBorder, 1.5));
    Step := NiceCeil((FHi[A] - FLo[A]) / 4);
    V0 := Ceil(FLo[A] / Step - 1E-9) * Step;
    V := V0;
    I := 0;
    while (V <= FHi[A] + Step * 1E-6) and (I < 50) do
    begin
      P0 := PointOf(A, V);
      Txt := AxisFormat(A, V);
      W := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coVertical then
      begin
        ARenderer.Line(P0.X - 3, P0.Y, P0.X + 3, P0.Y, ChartStroke(ColorBorder, 1));
        ARenderer.Text(P0.X - 6 - W, P0.Y - TH / 2, Txt, Font, Font.Color);
      end
      else
      begin
        ARenderer.Line(P0.X, P0.Y - 3, P0.X, P0.Y + 3, ChartStroke(ColorBorder, 1));
        ARenderer.Text(P0.X - W / 2, P0.Y - 5 - TH, Txt, Font, Font.Color);
      end;
      V := V + Step;
      Inc(I);
    end;
    if A < FAxes.Count then
    begin
      Txt := FAxes[A].Caption;
      W := ARenderer.TextWidth(Txt, Font);
      X := AxisAnchor(A);
      if FOrientation = coVertical then
        ARenderer.Text(X - W / 2, FPlot.Top - TH - 6, Txt, Font, Font.Color)
      else
      begin
        Y := X;
        ARenderer.Text(FPlot.Left - 8 - W, Y - TH / 2, Txt, Font, Font.Color);
      end;
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

procedure TParallelCoordsCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K: Integer;
begin
  if FHoverIdx >= 0 then K := FHoverIdx else K := FSelIdx;
  if (K < 0) or (K >= FItems.Count) or not FItems[K].Visible or (Length(FLo) <> AxisCount) then
    Exit;
  if FDimOthers then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height,
      ChartFill(ColorBackCenter, 140), NoStroke);
  DrawLine(ARenderer, K, FLineWidth + 2, 255);
end;

{ ---- interaction ---- }

function TParallelCoordsCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, A, A0, I, N: Integer;
  P: TArray<TPointF>;
  D, Best, DX, DY, L2, T: Double;
  Tol: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  N := AxisCount;
  if (N < 1) or (Length(FLo) <> N) then Exit;
  Tol := FLineWidth / 2 + 4;
  Best := 1E12;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    A := 0;
    while A < N do
    begin
      if IsNaN(FItems[K].Data[A]) then
      begin
        Inc(A);
        Continue;
      end;
      A0 := A;
      while (A + 1 < N) and not IsNaN(FItems[K].Data[A + 1]) do Inc(A);
      if A > A0 then
      begin
        RunPoints(K, A0, A, P);
        for I := 0 to High(P) - 1 do
        begin
          DX := P[I + 1].X - P[I].X;
          DY := P[I + 1].Y - P[I].Y;
          L2 := DX * DX + DY * DY;
          if L2 < 1E-9 then T := 0
          else T := EnsureRange(((AX - P[I].X) * DX + (AY - P[I].Y) * DY) / L2, 0, 1);
          D := Hypot(AX - (P[I].X + T * DX), AY - (P[I].Y + T * DY));
          if (D <= Tol) and (D < Best) then
          begin
            Best := D;
            AIdx := K;
            if FSmooth then
              ASub := A0 + Min(Round((I + T) / ((Length(P) - 1) / (A - A0))), A - A0)
            else
              ASub := A0 + Min(Round(I + T), A - A0);
            Result := True;
          end;
        end;
      end;
      Inc(A);
    end;
  end;
end;

function TParallelCoordsCtrl.HoverText(AIdx, ASub: Integer): string;
var
  A: Integer;
  Cap: string;
begin
  Result := FItems[AIdx].DisplayName + ' :';
  for A := 0 to AxisCount - 1 do
  begin
    if A < FAxes.Count then Cap := FAxes[A].Caption else Cap := IntToStr(A + 1);
    if IsNaN(FItems[AIdx].Data[A]) then
      Result := Result + ' ' + Cap + '=-'
    else
      Result := Result + ' ' + Cap + '=' + AxisFormat(A, FItems[AIdx].Data[A]);
    if A < AxisCount - 1 then Result := Result + ' ;';
  end;
end;

end.
