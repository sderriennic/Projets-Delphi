{******************************************************************************
 * Dergen.Chart.Heatmap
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
unit Dergen.Chart.Heatmap;

{ THeatmapCtrl - carte de chaleur (matrice colorée) (Delphi 10.2), base sur Dergen.Chart.Base
  Columns : libelles des colonnes (TStrings)
  Items   : lignes ; AddItem(ACaption, AColor) puis AddData / SetData (NaN = cellule vide)
  Echelle : AutoRange ou RangeMin / RangeMax ; ColorLow -> ColorHigh ; ShowScale (barre de couleurs)
  ShowItemLabels : valeur dans les cellules (si elles sont assez grandes)
  PointToData : A = colonne (fractionnaire), B = ligne (fractionnaire)
  Orientation : coHorizontal = colonnes en abscisse (defaut) ; coVertical = matrice transposee
  Survol : Idx = ligne, Sub = colonne }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  THeatmapRow = class(TChartItem)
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

  THeatmapItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): THeatmapRow;
    procedure SetItem(AIndex: Integer; AValue: THeatmapRow);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: THeatmapRow;
    property Items[Index: Integer]: THeatmapRow read GetItem write SetItem; default;
  end;

  THeatmapCtrl = class(TChartBase)
  private
    FItems: THeatmapItems;
    FColumns: TStringList;
    FRangeMin, FRangeMax: Double;
    FAutoRange, FShowScale, FRowColors: Boolean;
    FRangeFormat, FRangeUnit: string;
    FColorLow, FColorHigh: TColor;
    FCellGap: Integer;
    FOrientation: TChartOrientation;
    FLo, FHi: Double;
    FPlot: TRectF;
    FRowCount, FColCount: Integer;
    procedure SetItems(AValue: THeatmapItems);
    procedure SetColumns(AValue: TStrings);
    function GetColumns: TStrings;
    procedure ColumnsChange(ASender: TObject);
    procedure SetRangeMin(const AValue: Double);
    procedure SetRangeMax(const AValue: Double);
    procedure SetAutoRange(AValue: Boolean);
    procedure SetShowScale(AValue: Boolean);
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    function LowColor: TColor;
    function HighColor: TColor;
    procedure SetCellGap(AValue: Integer);
    procedure SetOrientation(AValue: TChartOrientation);
    function VertCount: Integer;
    function HorzCount: Integer;
    function VertLabel(AIndex: Integer): string;
    function HorzLabel(AIndex: Integer): string;
    function CellColor(const AValue: Double; ARow: Integer): TColor;
    procedure SetRowColors(AValue: Boolean);
    function ColumnLabel(AC: Integer): string;
    function CellRect(ARow, ACol: Integer): TRectF;
    function FormatValue(const AValue: Double): string;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): THeatmapRow;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    property EffectiveRangeMin: Double read FLo;
    property EffectiveRangeMax: Double read FHi;
  published
    property Items: THeatmapItems read FItems write SetItems;
    property Columns: TStrings read GetColumns write SetColumns;
    property RangeMin: Double read FRangeMin write SetRangeMin;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property AutoRange: Boolean read FAutoRange write SetAutoRange default True;
    property RangeFormat: string read FRangeFormat write SetRangeFormat;
    property RangeUnit: string read FRangeUnit write SetRangeUnit;
    property ColorLow: TColor read FColorLow write SetColorLow;
    property ColorHigh: TColor read FColorHigh write SetColorHigh;
    property CellGap: Integer read FCellGap write SetCellGap default 1;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
    property ShowScale: Boolean read FShowScale write SetShowScale default True;
    { une teinte par ligne (couleur de l'element), l'intensite suit la valeur ; l'echelle est alors masquee }
    property RowColors: Boolean read FRowColors write SetRowColors default False;
  end;


implementation


const
  ScaleW = 12;

{ THeatmapRow }

constructor THeatmapRow.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
end;

destructor THeatmapRow.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure THeatmapRow.Assign(ASource: TPersistent);
begin
  if ASource is THeatmapRow then
  begin
    FValues.Clear;
    FValues.AddRange(THeatmapRow(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure THeatmapRow.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function THeatmapRow.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function THeatmapRow.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := NaN;
end;

function THeatmapRow.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure THeatmapRow.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

{ THeatmapItems }

constructor THeatmapItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, THeatmapRow);
end;

function THeatmapItems.Add: THeatmapRow;
begin
  Result := THeatmapRow(inherited Add);
end;

function THeatmapItems.GetItem(AIndex: Integer): THeatmapRow;
begin
  Result := THeatmapRow(inherited GetItem(AIndex));
end;

procedure THeatmapItems.SetItem(AIndex: Integer; AValue: THeatmapRow);
begin
  inherited SetItem(AIndex, AValue);
end;

{ THeatmapCtrl }

constructor THeatmapCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := THeatmapItems.Create(Self);
  FColumns := TStringList.Create;
  FColumns.OnChange := ColumnsChange;
  FRangeMax := 100;
  FAutoRange := True;
  FShowScale := True;
  FRangeFormat := '0.##';
  FColorLow := clNone;
  FColorHigh := clNone;
  FCellGap := 1;
  FOrientation := coHorizontal;
  FHi := 1;
  Width := 420;
  Height := 280;
end;

destructor THeatmapCtrl.Destroy;
begin
  FColumns.OnChange := nil;
  FColumns.Free;
  FItems.Free;
  inherited Destroy;
end;

function THeatmapCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure THeatmapCtrl.SetItems(AValue: THeatmapItems);
begin
  FItems.Assign(AValue);
end;

function THeatmapCtrl.GetColumns: TStrings;
begin
  Result := FColumns;
end;

procedure THeatmapCtrl.SetColumns(AValue: TStrings);
begin
  FColumns.Assign(AValue);
end;

procedure THeatmapCtrl.ColumnsChange(ASender: TObject);
begin
  Redraw;
end;

function THeatmapCtrl.AddItem(const ACaption: string; AColor: TColor): THeatmapRow;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure THeatmapCtrl.SetRangeMin(const AValue: Double);
begin
  FRangeMin := AValue;
  Redraw;
end;

procedure THeatmapCtrl.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  Redraw;
end;

procedure THeatmapCtrl.SetAutoRange(AValue: Boolean);
begin
  FAutoRange := AValue;
  Redraw;
end;

procedure THeatmapCtrl.SetShowScale(AValue: Boolean);
begin
  FShowScale := AValue;
  Redraw;
end;

procedure THeatmapCtrl.SetRangeFormat(const AValue: string);
begin
  FRangeFormat := AValue;
  Redraw;
end;

procedure THeatmapCtrl.SetRangeUnit(const AValue: string);
begin
  FRangeUnit := AValue;
  Redraw;
end;

{ clNone = automatique : 1re couleur de la palette du diagramme (valeur haute), valeur basse proche du fond }
function THeatmapCtrl.HighColor: TColor;
begin
  if FColorHigh = clNone then Result := PaletteColor(0) else Result := FColorHigh;
end;

function THeatmapCtrl.LowColor: TColor;
begin
  if FColorLow = clNone then Result := Blend(ColorBackCenter, HighColor, 0.18) else Result := FColorLow;
end;

procedure THeatmapCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  Redraw;
end;

procedure THeatmapCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  Redraw;
end;

procedure THeatmapCtrl.SetCellGap(AValue: Integer);
begin
  FCellGap := EnsureRange(AValue, 0, 10);
  Redraw;
end;

procedure THeatmapCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

function THeatmapCtrl.VertCount: Integer;
begin
  if FOrientation = coVertical then Result := FColCount else Result := FRowCount;
end;

function THeatmapCtrl.HorzCount: Integer;
begin
  if FOrientation = coVertical then Result := FRowCount else Result := FColCount;
end;

function THeatmapCtrl.VertLabel(AIndex: Integer): string;
begin
  if FOrientation = coVertical then Result := ColumnLabel(AIndex) else Result := FItems[AIndex].DisplayName;
end;

function THeatmapCtrl.HorzLabel(AIndex: Integer): string;
begin
  if FOrientation = coVertical then Result := FItems[AIndex].DisplayName else Result := ColumnLabel(AIndex);
end;

procedure THeatmapCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function THeatmapCtrl.FormatValue(const AValue: Double): string;
begin
  Result := Trim(FormatFloat(FRangeFormat, AValue) + ' ' + FRangeUnit);
end;

{ ---- donnees ---- }

procedure THeatmapCtrl.BeforeRender;
var
  I, J: Integer;
  V: Double;
  First: Boolean;
begin
  FRowCount := FItems.Count;
  FColCount := FColumns.Count;
  for I := 0 to FItems.Count - 1 do
    FColCount := Max(FColCount, FItems[I].DataCount);
  if FAutoRange then
  begin
    First := True;
    FLo := 0;
    FHi := 1;
    for I := 0 to FItems.Count - 1 do
      if FItems[I].Visible then
        for J := 0 to FItems[I].DataCount - 1 do
        begin
          V := FItems[I].Data[J];
          if IsNaN(V) then Continue;
          if First then
          begin
            FLo := V;
            FHi := V;
            First := False;
          end
          else
          begin
            FLo := Min(FLo, V);
            FHi := Max(FHi, V);
          end;
        end;
  end
  else
  begin
    FLo := FRangeMin;
    FHi := FRangeMax;
  end;
  if FHi <= FLo then FHi := FLo + 1;
end;

function THeatmapCtrl.CellColor(const AValue: Double; ARow: Integer): TColor;
var
  T: Double;
begin
  T := (AValue - FLo) / (FHi - FLo);
  if FRowColors and (ARow >= 0) then
    Result := Blend(ChartBlend(FItems[ARow].Color, clWhite, 0.88), FItems[ARow].Color, T)
  else
    Result := Blend(LowColor, HighColor, T);
end;

procedure THeatmapCtrl.SetRowColors(AValue: Boolean);
begin
  if AValue = FRowColors then Exit;
  FRowColors := AValue;
  Redraw;
end;

function THeatmapCtrl.ColumnLabel(AC: Integer): string;
begin
  if AC < FColumns.Count then Result := FColumns[AC] else Result := IntToStr(AC + 1);
end;

{ ---- mise en page ---- }

procedure THeatmapCtrl.DoLayout;
var
  M, TH, I, RW, SW: Integer;
  L, T, Rt, Bt: Single;
begin
  M := BorderWidth + 6;
  TH := FRenderer.TextHeight('Ag', Font);
  RW := 0;
  FRowCount := FItems.Count;
  for I := 0 to VertCount - 1 do
    RW := Max(RW, FRenderer.TextWidth(VertLabel(I), Font));
  SW := 0;
  if FShowScale and not FRowColors then
    SW := ScaleW + 14 + Max(FRenderer.TextWidth(FormatValue(FLo), Font),
      FRenderer.TextWidth(FormatValue(FHi), Font));
  L := AreaLeft + M + RW + 8;
  T := FTitleH + M + TH + 6;
  Rt := AreaRight - M - SW;
  Bt := ClientHeight - M;
  if Rt - L < 20 then Rt := L + 20;
  if Bt - T < 20 then Bt := T + 20;
  FPlot := RectF(L, T, Rt, Bt);
end;

function THeatmapCtrl.CellRect(ARow, ACol: Integer): TRectF;
var
  CW, CH, G: Single;
  T: Integer;
begin
  if FOrientation = coVertical then
  begin
    T := ARow;
    ARow := ACol;
    ACol := T;
  end;
  CW := FPlot.Width / Max(HorzCount, 1);
  CH := FPlot.Height / Max(VertCount, 1);
  G := FCellGap / 2;
  Result := RectF(FPlot.Left + ACol * CW + G, FPlot.Top + ARow * CH + G,
    FPlot.Left + (ACol + 1) * CW - G, FPlot.Top + (ARow + 1) * CH - G);
end;

{ ---- dessin ---- }

procedure THeatmapCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, J, TH, W, Step, N: Integer;
  B: TRectF;
  V: Double;
  Col: TColor;
  Txt: string;
  RowStep: Integer;
  C: Cardinal;
  SX, SY: Single;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to FRowCount - 1 do
  begin
    if not FItems[I].Visible then Continue;
    for J := 0 to FColCount - 1 do
    begin
      V := FItems[I].Data[J];
      if IsNaN(V) then Continue;
      B := CellRect(I, J);
      Col := CellColor(V, I);
      ARenderer.Rectangle(B.Left, B.Top, B.Width, B.Height, ChartFill(Col), NoStroke);
      if ShowItemLabels then
      begin
        Txt := FormatFloat(FRangeFormat, V);
        W := ARenderer.TextWidth(Txt, Font);
        if (B.Width >= W + 2) and (B.Height >= TH) then
        begin
          C := ColorToRGB(Col);
          if (GetRValue(C) * 299 + GetGValue(C) * 587 + GetBValue(C) * 114) div 1000 > 140 then
            ARenderer.Text(B.Left + (B.Width - W) / 2, B.Top + (B.Height - TH) / 2, Txt, Font, clBlack)
          else
            ARenderer.Text(B.Left + (B.Width - W) / 2, B.Top + (B.Height - TH) / 2, Txt, Font, clWhite);
        end;
      end;
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
  if ShowTicks then
  begin
    RowStep := Max(1, Ceil((TH + 2) / Max(FPlot.Height / Max(VertCount, 1), 1)));
    I := 0;
    while I < VertCount do
    begin
      Txt := VertLabel(I);
      ARenderer.Text(FPlot.Left - 6 - ARenderer.TextWidth(Txt, Font),
        FPlot.Top + (I + 0.5) * FPlot.Height / VertCount - TH / 2, Txt, Font, Font.Color);
      Inc(I, RowStep);
    end;
    N := 0;
    for J := 0 to HorzCount - 1 do
      N := Max(N, ARenderer.TextWidth(HorzLabel(J), Font));
    Step := Max(1, Ceil((N + 6) / Max(FPlot.Width / Max(HorzCount, 1), 1)));
    J := 0;
    while J < HorzCount do
    begin
      Txt := HorzLabel(J);
      ARenderer.Text(FPlot.Left + (J + 0.5) * FPlot.Width / HorzCount - ARenderer.TextWidth(Txt, Font) / 2,
        FPlot.Top - TH - 4, Txt, Font, Font.Color);
      Inc(J, Step);
    end;
  end;
  if FShowScale and not FRowColors then
  begin
    SX := FPlot.Right + 10;
    N := Max(40, Min(256, Round(FPlot.Height)));
    for I := 0 to N - 1 do
    begin
      SY := FPlot.Top + FPlot.Height * I / N;
      V := FHi - (FHi - FLo) * (I + 0.5) / N;
      ARenderer.Rectangle(SX, SY, ScaleW, FPlot.Height / N + 0.6, ChartFill(CellColor(V, -1)), NoStroke);
    end;
    ARenderer.Rectangle(SX, FPlot.Top, ScaleW, FPlot.Height, NoFill, ChartStroke(ColorBorder, 1));
    ARenderer.Text(SX + ScaleW + 4, FPlot.Top - TH / 2, FormatValue(FHi), Font, Font.Color);
    ARenderer.Text(SX + ScaleW + 4, FPlot.Bottom - TH / 2, FormatValue(FLo), Font, Font.Color);
  end;
end;

{ la legende reprend la couleur reellement dessinee }
function THeatmapCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  if FRowColors then
    Result := FItems[AIndex].Color
  else
    Result := HighColor;
end;

procedure THeatmapCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx, Sub: Integer;
  B: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then
    begin
      Idx := FSelIdx;
      Sub := FSelSub;
    end
    else
    begin
      Idx := FHoverIdx;
      Sub := FHoverSub;
    end;
    if (Idx < 0) or (Idx >= FRowCount) or (Sub < 0) or (Sub >= FColCount) then Continue;
    B := CellRect(Idx, Sub);
    ARenderer.Rectangle(B.Left, B.Top, B.Width, B.Height, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

{ ---- survol ---- }

function THeatmapCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  Row, Col, I: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (FRowCount = 0) or (FColCount = 0) then Exit;
  if (AX < FPlot.Left) or (AX >= FPlot.Right) or (AY < FPlot.Top) or (AY >= FPlot.Bottom) then Exit;
  Col := Trunc((AX - FPlot.Left) / (FPlot.Width / HorzCount));
  Row := Trunc((AY - FPlot.Top) / (FPlot.Height / VertCount));
  if FOrientation = coVertical then
  begin
    I := Row;
    Row := Col;
    Col := I;
  end;
  if (Row < 0) or (Row >= FRowCount) or (Col < 0) or (Col >= FColCount) then Exit;
  if not FItems[Row].Visible or IsNaN(FItems[Row].Data[Col]) then Exit;
  AIdx := Row;
  ASub := Col;
  Result := True;
end;

function THeatmapCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' / ' + ColumnLabel(ASub) + ' : ' +
    FormatValue(FItems[AIdx].Data[ASub]);
end;

function THeatmapCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
var
  Sc: Double;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width / Max(HorzCount, 1), 0.0001) - 0.5;
  AB := (AY - FPlot.Top) / Max(FPlot.Height / Max(VertCount, 1), 0.0001) - 0.5;
  if FOrientation = coVertical then
  begin
    Sc := AA;
    AA := AB;
    AB := Sc;
  end;
  Result := (AX >= FPlot.Left) and (AX <= FPlot.Right) and (AY >= FPlot.Top) and (AY <= FPlot.Bottom);
end;

end.
