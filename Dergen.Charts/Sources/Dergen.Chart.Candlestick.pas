{******************************************************************************
 * Dergen.Chart.Candlestick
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
unit Dergen.Chart.Candlestick;

{ TCandlestickCtrl - graphique en chandeliers japonais / OHLC (Delphi 10.2),
  base sur Dergen.Chart.Cartesian
  Items : une bougie par element ; AddItem(AOpen, AHigh, ALow, AClose, ACaption, AColor)
          (la legende de l'element sert d'etiquette de l'axe, par ex. la date)
  Style : csCandle (corps + meches) ou csOhlc (barres)
  ColorMode : ccByDirection (hausse / baisse) ou ccByItem (couleur de l'element)
  Survol : Idx = bougie, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TCandleStyle = (csCandle, csOhlc);
  TCandleColorMode = (ccByDirection, ccByItem);

  TCandleItem = class(TChartItem)
  private
    FOpen, FHigh, FLow, FClose: Double;
    procedure SetOpen(const AValue: Double);
    procedure SetHigh(const AValue: Double);
    procedure SetLow(const AValue: Double);
    procedure SetClose(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function IsUp: Boolean;
  published
    property Open: Double read FOpen write SetOpen;
    property High: Double read FHigh write SetHigh;
    property Low: Double read FLow write SetLow;
    property Close: Double read FClose write SetClose;
  end;

  TCandleItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TCandleItem;
    procedure SetItem(AIndex: Integer; AValue: TCandleItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TCandleItem;
    property Items[Index: Integer]: TCandleItem read GetItem write SetItem; default;
  end;

  TCandlestickCtrl = class(TCartesianChart)
  private
    FItems: TCandleItems;
    FStyle: TCandleStyle;
    FColorMode: TCandleColorMode;
    FBodyWidth: Integer;
    FUpColor, FDownColor: TColor;
    procedure SetItems(AValue: TCandleItems);
    procedure SetStyle(AValue: TCandleStyle);
    procedure SetColorMode(AValue: TCandleColorMode);
    procedure SetBodyWidth(AValue: Integer);
    procedure SetUpColor(AValue: TColor);
    procedure SetDownColor(AValue: TColor);
    function CandleColor(AIndex: Integer): TColor;
    function CandleRect(AIndex: Integer): TRectF;
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AOpen, AHigh, ALow, AClose: Double; const ACaption: string = '';
      AColor: TColor = clNone): TCandleItem;
  published
    property Items: TCandleItems read FItems write SetItems;
    property CandleStyle: TCandleStyle read FStyle write SetStyle default csCandle;
    property ColorMode: TCandleColorMode read FColorMode write SetColorMode default ccByDirection;
    property ColorIncrease: TColor read FUpColor write SetUpColor;
    property ColorDecrease: TColor read FDownColor write SetDownColor;
    property BodyWidth: Integer read FBodyWidth write SetBodyWidth default 70;
    property RangeFormat;
    property RangeUnit;
  end;


implementation



{ TCandleItem }

constructor TCandleItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TCandleItem.Assign(ASource: TPersistent);
begin
  if ASource is TCandleItem then
  begin
    FOpen := TCandleItem(ASource).FOpen;
    FHigh := TCandleItem(ASource).FHigh;
    FLow := TCandleItem(ASource).FLow;
    FClose := TCandleItem(ASource).FClose;
  end;
  inherited Assign(ASource);
end;

procedure TCandleItem.ClearData;
begin
  FOpen := 0;
  FHigh := 0;
  FLow := 0;
  FClose := 0;
  Changed(False);
end;

function TCandleItem.DataCount: Integer;
begin
  Result := 4;
end;

function TCandleItem.IsUp: Boolean;
begin
  Result := FClose >= FOpen;
end;

procedure TCandleItem.SetOpen(const AValue: Double);
begin
  FOpen := AValue;
  Changed(False);
end;

procedure TCandleItem.SetHigh(const AValue: Double);
begin
  FHigh := AValue;
  Changed(False);
end;

procedure TCandleItem.SetLow(const AValue: Double);
begin
  FLow := AValue;
  Changed(False);
end;

procedure TCandleItem.SetClose(const AValue: Double);
begin
  FClose := AValue;
  Changed(False);
end;

{ TCandleItems }

constructor TCandleItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TCandleItem);
end;

function TCandleItems.Add: TCandleItem;
begin
  Result := TCandleItem(inherited Add);
end;

function TCandleItems.GetItem(AIndex: Integer): TCandleItem;
begin
  Result := TCandleItem(inherited GetItem(AIndex));
end;

procedure TCandleItems.SetItem(AIndex: Integer; AValue: TCandleItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TCandlestickCtrl }

constructor TCandlestickCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TCandleItems.Create(Self);
  FStyle := csCandle;
  FColorMode := ccByDirection;
  FBodyWidth := 70;
  FUpColor := $0050AF4C;
  FDownColor := $003643F4;
  RangeFormat := '0.00';
  Width := 480;
  Height := 300;
end;

destructor TCandlestickCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TCandlestickCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TCandlestickCtrl.SetItems(AValue: TCandleItems);
begin
  FItems.Assign(AValue);
end;

function TCandlestickCtrl.AddItem(AOpen, AHigh, ALow, AClose: Double;
  const ACaption: string; AColor: TColor): TCandleItem;
begin
  Result := FItems.Add;
  Result.Open := AOpen;
  Result.High := AHigh;
  Result.Low := ALow;
  Result.Close := AClose;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TCandlestickCtrl.SetStyle(AValue: TCandleStyle);
begin
  FStyle := AValue;
  Redraw;
end;

procedure TCandlestickCtrl.SetColorMode(AValue: TCandleColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TCandlestickCtrl.SetBodyWidth(AValue: Integer);
begin
  FBodyWidth := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TCandlestickCtrl.SetUpColor(AValue: TColor);
begin
  FUpColor := AValue;
  Redraw;
end;

procedure TCandlestickCtrl.SetDownColor(AValue: TColor);
begin
  FDownColor := AValue;
  Redraw;
end;

procedure TCandlestickCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function TCandlestickCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TCandlestickCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
  First: Boolean;
  Lo, Hi: Double;
begin
  First := True;
  AMin := 0;
  AMax := 1;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      Lo := Min(FItems[I].Low, Min(FItems[I].Open, FItems[I].Close));
      Hi := Max(FItems[I].High, Max(FItems[I].Open, FItems[I].Close));
      if First then
      begin
        AMin := Lo;
        AMax := Hi;
        First := False;
      end
      else
      begin
        AMin := Min(AMin, Lo);
        AMax := Max(AMax, Hi);
      end;
    end;
end;

function TCandlestickCtrl.CandleColor(AIndex: Integer): TColor;
begin
  if FColorMode = ccByItem then
    Result := FItems[AIndex].Color
  else if FItems[AIndex].IsUp then
    Result := FUpColor
  else
    Result := FDownColor;
end;

function TCandlestickCtrl.CandleRect(AIndex: Integer): TRectF;
var
  C, H: Single;
begin
  C := CatCenter(AIndex);
  H := CatBand * FBodyWidth / 200;
  Result := AxisRect(C - H, C + H, ValuePix(FItems[AIndex].Low), ValuePix(FItems[AIndex].High));
end;

procedure TCandlestickCtrl.PaintData(ARenderer: TChartRenderer);
var
  I: Integer;
  C, H: Single;
  Col: TColor;
  P1, P2, B1, B2: TPointF;
  Body: TRectF;
begin
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    Col := CandleColor(I);
    C := CatCenter(I);
    H := CatBand * FBodyWidth / 200;
    P1 := PointAt(C, ValuePix(FItems[I].High));
    P2 := PointAt(C, ValuePix(FItems[I].Low));
    if FStyle = csCandle then
    begin
      ARenderer.Line(P1.X, P1.Y, P2.X, P2.Y, ChartStroke(Col, 1.5));
      Body := AxisRect(C - H, C + H, ValuePix(FItems[I].Open), ValuePix(FItems[I].Close));
      if Body.Width < 1 then Body.Right := Body.Left + 1;
      if Body.Height < 1 then Body.Bottom := Body.Top + 1;
      FillBar(ARenderer, Body.Left, Body.Top, Body.Width, Body.Height, Col, ChartStroke(Col, 1));
    end
    else
    begin
      ARenderer.Line(P1.X, P1.Y, P2.X, P2.Y, ChartStroke(Col, 1.5));
      B1 := PointAt(C - H, ValuePix(FItems[I].Open));
      B2 := PointAt(C, ValuePix(FItems[I].Open));
      ARenderer.Line(B1.X, B1.Y, B2.X, B2.Y, ChartStroke(Col, 1.5));
      B1 := PointAt(C, ValuePix(FItems[I].Close));
      B2 := PointAt(C + H, ValuePix(FItems[I].Close));
      ARenderer.Line(B1.X, B1.Y, B2.X, B2.Y, ChartStroke(Col, 1.5));
    end;
  end;
end;

{ la legende reprend la couleur reellement dessinee }
function TCandlestickCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := CandleColor(AIndex);
end;

procedure TCandlestickCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx: Integer;
  B: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or not FItems[Idx].Visible then Continue;
    B := CandleRect(Idx);
    ARenderer.Rectangle(B.Left - 2, B.Top - 2, B.Width + 4, B.Height + 4, NoFill,
      ChartStroke(ColorSelection, 2));
  end;
end;

function TCandlestickCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  B: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    B := CandleRect(I);
    if (AX >= B.Left - 2) and (AX <= B.Right + 2) and (AY >= B.Top - 2) and (AY <= B.Bottom + 2) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TCandlestickCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + '  O ' + FormatValue(FItems[AIdx].Open) +
    '  H ' + FormatValue(FItems[AIdx].High) + '  L ' + FormatValue(FItems[AIdx].Low) +
    '  C ' + FormatValue(FItems[AIdx].Close);
end;

end.
