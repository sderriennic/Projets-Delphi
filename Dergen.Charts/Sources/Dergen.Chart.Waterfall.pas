{******************************************************************************
 * Dergen.Chart.Waterfall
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
unit Dergen.Chart.Waterfall;

{ TWaterfallCtrl - graphique en cascade (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : etapes ; Kind = wkDelta (variation, cumulee), wkTotal (total absolu : Value),
          wkSubtotal (sous-total : cumul courant, Value ignoree)
  ColorMode : wcByKind (hausse / baisse / total) ou wcByItem (couleur de l'element)
  Un element invisible est ignore (ni cumul, ni barre) mais garde sa place
  Survol : Idx = etape, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TWaterfallKind = (wkDelta, wkTotal, wkSubtotal);
  TWaterfallColorMode = (wcByKind, wcByItem);

  TWaterfallItem = class(TChartItem)
  private
    FValue: Double;
    FKind: TWaterfallKind;
    procedure SetValue(const AValue: Double);
    procedure SetKind(AValue: TWaterfallKind);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Value: Double read FValue write SetValue;
    property Kind: TWaterfallKind read FKind write SetKind default wkDelta;
  end;

  TWaterfallItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TWaterfallItem;
    procedure SetItem(AIndex: Integer; AValue: TWaterfallItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TWaterfallItem;
    property Items[Index: Integer]: TWaterfallItem read GetItem write SetItem; default;
  end;

  TWaterfallCtrl = class(TCartesianChart)
  private
    FItems: TWaterfallItems;
    FColorMode: TWaterfallColorMode;
    FBarWidth: Integer;
    FShowConnectors: Boolean;
    FKindCols: array[0..2] of TColor;
    FFrom, FTo: TArray<Double>;   // debut / fin de chaque barre
    FRun: TArray<Double>;         // cumul apres chaque etape
    procedure SetItems(AValue: TWaterfallItems);
    procedure SetColorMode(AValue: TWaterfallColorMode);
    procedure SetBarWidth(AValue: Integer);
    procedure SetShowConnectors(AValue: Boolean);
    function GetWColor(AIndex: Integer): TColor;
    procedure SetWColor(AIndex: Integer; AValue: TColor);
    function BarRect(AIndex: Integer): TRectF;
    function BarColor(AIndex: Integer): TColor;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; AKind: TWaterfallKind = wkDelta;
      const ACaption: string = ''; AColor: TColor = clNone): TWaterfallItem;
    { cumul courant apres l'etape I }
    function RunningTotal(AIndex: Integer): Double;
  published
    property Items: TWaterfallItems read FItems write SetItems;
    property ColorMode: TWaterfallColorMode read FColorMode write SetColorMode default wcByKind;
    property ColorIncrease: TColor index 0 read GetWColor write SetWColor;
    property ColorDecrease: TColor index 1 read GetWColor write SetWColor;
    property ColorTotal: TColor index 2 read GetWColor write SetWColor;
    property BarWidth: Integer read FBarWidth write SetBarWidth default 70;
    property ShowConnectors: Boolean read FShowConnectors write SetShowConnectors default True;
  end;


implementation



{ TWaterfallItem }

constructor TWaterfallItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FKind := wkDelta;
end;

procedure TWaterfallItem.Assign(ASource: TPersistent);
begin
  if ASource is TWaterfallItem then
  begin
    FValue := TWaterfallItem(ASource).FValue;
    FKind := TWaterfallItem(ASource).FKind;
  end;
  inherited Assign(ASource);
end;

procedure TWaterfallItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TWaterfallItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TWaterfallItem.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

procedure TWaterfallItem.SetKind(AValue: TWaterfallKind);
begin
  FKind := AValue;
  Changed(False);
end;

{ TWaterfallItems }

constructor TWaterfallItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TWaterfallItem);
end;

function TWaterfallItems.Add: TWaterfallItem;
begin
  Result := TWaterfallItem(inherited Add);
end;

function TWaterfallItems.GetItem(AIndex: Integer): TWaterfallItem;
begin
  Result := TWaterfallItem(inherited GetItem(AIndex));
end;

procedure TWaterfallItems.SetItem(AIndex: Integer; AValue: TWaterfallItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TWaterfallCtrl }

constructor TWaterfallCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TWaterfallItems.Create(Self);
  FColorMode := wcByKind;
  FBarWidth := 70;
  FShowConnectors := True;
  FKindCols[0] := $0050AF4C;
  FKindCols[1] := $003643F4;
  FKindCols[2] := $008B7D60;
end;

destructor TWaterfallCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TWaterfallCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TWaterfallCtrl.SetItems(AValue: TWaterfallItems);
begin
  FItems.Assign(AValue);
end;

function TWaterfallCtrl.AddItem(AValue: Double; AKind: TWaterfallKind;
  const ACaption: string; AColor: TColor): TWaterfallItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  Result.Kind := AKind;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TWaterfallCtrl.SetColorMode(AValue: TWaterfallColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TWaterfallCtrl.SetBarWidth(AValue: Integer);
begin
  FBarWidth := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TWaterfallCtrl.SetShowConnectors(AValue: Boolean);
begin
  FShowConnectors := AValue;
  Redraw;
end;

function TWaterfallCtrl.GetWColor(AIndex: Integer): TColor;
begin
  Result := FKindCols[AIndex];
end;

procedure TWaterfallCtrl.SetWColor(AIndex: Integer; AValue: TColor);
begin
  FKindCols[AIndex] := AValue;
  Redraw;
end;

procedure TWaterfallCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function TWaterfallCtrl.RunningTotal(AIndex: Integer): Double;
begin
  BeforeRender;
  if (AIndex >= 0) and (AIndex < Length(FRun)) then Result := FRun[AIndex] else Result := 0;
end;

procedure TWaterfallCtrl.BeforeRender;
var
  I: Integer;
  Run: Double;
begin
  SetLength(FFrom, FItems.Count);
  SetLength(FTo, FItems.Count);
  SetLength(FRun, FItems.Count);
  Run := 0;
  for I := 0 to FItems.Count - 1 do
  begin
    if FItems[I].Visible then
      case FItems[I].Kind of
        wkDelta:
          begin
            FFrom[I] := Run;
            Run := Run + FItems[I].Value;
            FTo[I] := Run;
          end;
        wkTotal:
          begin
            Run := FItems[I].Value;
            FFrom[I] := 0;
            FTo[I] := Run;
          end;
      else
        begin
          FFrom[I] := 0;
          FTo[I] := Run;
        end;
      end
    else
    begin
      FFrom[I] := Run;
      FTo[I] := Run;
    end;
    FRun[I] := Run;
  end;
end;

procedure TWaterfallCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
begin
  AMin := 0;
  AMax := 1;
  for I := 0 to High(FFrom) do
  begin
    AMin := Min(AMin, Min(FFrom[I], FTo[I]));
    AMax := Max(AMax, Max(FFrom[I], FTo[I]));
  end;
end;

{ la legende reprend la couleur reellement dessinee (hausse / baisse / total) }
function TWaterfallCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := BarColor(AIndex);
end;

function TWaterfallCtrl.BarColor(AIndex: Integer): TColor;
begin
  if FColorMode = wcByItem then
    Result := FItems[AIndex].Color
  else if FItems[AIndex].Kind <> wkDelta then
    Result := FKindCols[2]
  else if FItems[AIndex].Value >= 0 then
    Result := FKindCols[0]
  else
    Result := FKindCols[1];
end;

function TWaterfallCtrl.BarRect(AIndex: Integer): TRectF;
var
  C, H: Single;
begin
  C := CatCenter(AIndex);
  H := CatBand * FBarWidth / 200;
  Result := AxisRect(C - H, C + H, ValuePix(FFrom[AIndex]), ValuePix(FTo[AIndex]));
end;

procedure TWaterfallCtrl.PaintData(ARenderer: TChartRenderer);
var
  I, TH: Integer;
  B: TRectF;
  C, H, P: Single;
  Txt: string;
  Q1, Q2: TPointF;
begin
  if Length(FFrom) <> FItems.Count then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  H := CatBand * FBarWidth / 200;
  if FShowConnectors then
    for I := 0 to FItems.Count - 2 do
    begin
      if not FItems[I].Visible then Continue;
      P := ValuePix(FRun[I]);
      Q1 := PointAt(CatCenter(I) + H, P);
      Q2 := PointAt(CatCenter(I + 1) - H, P);
      ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(ColorBorder, 1, 255, cdDot));
    end;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    B := BarRect(I);
    if (B.Width < 1) and (Orientation = coVertical) then B.Right := B.Left + 1;
    if (B.Height < 1) and (Orientation = coVertical) then B.Bottom := B.Top + 1;
    if (B.Width < 1) and (Orientation = coHorizontal) then B.Right := B.Left + 1;
    if (B.Height < 1) and (Orientation = coHorizontal) then B.Bottom := B.Top + 1;
    FillBar(ARenderer, B.Left, B.Top, B.Width, B.Height, BarColor(I),
      ChartStroke(ChartBlend(BarColor(I), clBlack, 0.25), 1));
    if ShowItemLabels then
    begin
      if (FItems[I].Kind = wkDelta) and (FItems[I].Value > 0) then
        Txt := '+' + FormatValue(FItems[I].Value)
      else if FItems[I].Kind = wkDelta then
        Txt := FormatValue(FItems[I].Value)
      else
        Txt := FormatValue(FTo[I]);
      C := CatCenter(I);
      if Orientation = coVertical then
        ARenderer.LabelText(C - ARenderer.TextWidth(Txt, Font) / 2, B.Top - TH - 2, Txt, Font, Font.Color)
      else
        ARenderer.LabelText(B.Right + 4, C - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TWaterfallCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx: Integer;
  B: TRectF;
begin
  if Length(FFrom) <> FItems.Count then Exit;
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or not FItems[Idx].Visible then Continue;
    B := BarRect(Idx);
    ARenderer.Rectangle(B.Left - 1, B.Top - 1, B.Width + 2, B.Height + 2, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

function TWaterfallCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  B: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FFrom) <> FItems.Count then Exit;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    B := BarRect(I);
    if (AX >= B.Left - 2) and (AX <= B.Right + 2) and (AY >= B.Top - 2) and (AY <= B.Bottom + 2) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TWaterfallCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ';
  if FItems[AIdx].Kind = wkDelta then
  begin
    if FItems[AIdx].Value > 0 then Result := Result + '+';
    Result := Result + FormatValue(FItems[AIdx].Value) + ' (cumul ' + FormatValue(FRun[AIdx]) + ')';
  end
  else
    Result := Result + FormatValue(FTo[AIdx]);
end;

end.
