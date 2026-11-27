{******************************************************************************
 * Dergen.Chart.CalendarHeatmap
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
unit Dergen.Chart.CalendarHeatmap;

{ TCalendarHeatmapCtrl - calendrier de chaleur type GitHub (Delphi 10.2), base sur Dergen.Chart.Base
  Items : entrees (Date, Value) ; AddItem(ADate, AValue, ACaption, AColor)
          plusieurs entrees le meme jour sont additionnees
  Year : annee affichee (0 = annee courante) ; FirstDayMonday : semaine commencant le lundi
  Levels : nombre de niveaux de couleur (ColorEmpty = jour sans valeur, puis ColorLow -> ColorHigh)
  AutoRange : maximum deduit des donnees, sinon RangeMax
  Orientation : coHorizontal = semaines en colonnes (defaut) ; coVertical = semaines en lignes
  Survol : Idx = derniere entree du jour, Sub = jour de l'annee - 1
  PointToData : A = date (TDateTime), B = total du jour }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.DateUtils,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TCalendarEntry = class(TChartItem)
  private
    FDate: TDateTime;
    FValue: Double;
    procedure SetDate(const AValue: TDateTime);
    procedure SetValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Date: TDateTime read FDate write SetDate;
    property Value: Double read FValue write SetValue;
  end;

  TCalendarEntries = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TCalendarEntry;
    procedure SetItem(AIndex: Integer; AValue: TCalendarEntry);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TCalendarEntry;
    property Items[Index: Integer]: TCalendarEntry read GetItem write SetItem; default;
  end;

  TCalendarHeatmapCtrl = class(TChartBase)
  private
    FItems: TCalendarEntries;
    FYear, FLevels: Integer;
    FFirstMonday, FAutoRange, FShowScale: Boolean;
    FOrientation: TChartOrientation;
    FRangeMax: Double;
    FRangeFormat, FRangeUnit: string;
    FColorEmpty, FColorLow, FColorHigh: TColor;
    FEffYear, FDays, FOffset, FWeeks: Integer;
    FSum: TArray<Double>;
    FCnt, FLast: TArray<Integer>;
    FEffMax: Double;
    FX0, FY0, FCell: Single;
    FLeft, FTop, FRight, FBottom: Single;
    procedure SetItems(AValue: TCalendarEntries);
    procedure SetYear(AValue: Integer);
    procedure SetLevels(AValue: Integer);
    procedure SetFirstMonday(AValue: Boolean);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetAutoRange(AValue: Boolean);
    procedure SetShowScale(AValue: Boolean);
    procedure SetRangeMax(const AValue: Double);
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    procedure SetColorEmpty(AValue: TColor);
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    function LowColor: TColor;
    function HighColor: TColor;
    function DayRow(ADate: TDateTime): Integer;
    function LevelOf(const AValue: Double): Integer;
    function LevelColor(AL: Integer): TColor;
    function CellRect(AK: Integer): TRectF;
    function FormatValue(const AValue: Double): string;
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
    function AddItem(ADate: TDateTime; AValue: Double = 1; const ACaption: string = '';
      AColor: TColor = clNone): TCalendarEntry;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Items: TCalendarEntries read FItems write SetItems;
    property Year: Integer read FYear write SetYear default 0;
    property Levels: Integer read FLevels write SetLevels default 5;
    property FirstDayMonday: Boolean read FFirstMonday write SetFirstMonday default True;
    property AutoRange: Boolean read FAutoRange write SetAutoRange default True;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property RangeFormat: string read FRangeFormat write SetRangeFormat;
    property RangeUnit: string read FRangeUnit write SetRangeUnit;
    property ColorEmpty: TColor read FColorEmpty write SetColorEmpty;
    property ColorLow: TColor read FColorLow write SetColorLow;
    property ColorHigh: TColor read FColorHigh write SetColorHigh;
    property ShowScale: Boolean read FShowScale write SetShowScale default True;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
  end;


implementation


{ TCalendarEntry }

constructor TCalendarEntry.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FDate := Date;
  FValue := 1;
end;

procedure TCalendarEntry.Assign(ASource: TPersistent);
begin
  if ASource is TCalendarEntry then
  begin
    FDate := TCalendarEntry(ASource).FDate;
    FValue := TCalendarEntry(ASource).FValue;
  end;
  inherited Assign(ASource);
end;

procedure TCalendarEntry.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TCalendarEntry.DataCount: Integer;
begin
  Result := 1;
end;

procedure TCalendarEntry.SetDate(const AValue: TDateTime);
begin
  FDate := AValue;
  Changed(False);
end;

procedure TCalendarEntry.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

{ TCalendarEntries }

constructor TCalendarEntries.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TCalendarEntry);
end;

function TCalendarEntries.Add: TCalendarEntry;
begin
  Result := TCalendarEntry(inherited Add);
end;

function TCalendarEntries.GetItem(AIndex: Integer): TCalendarEntry;
begin
  Result := TCalendarEntry(inherited GetItem(AIndex));
end;

procedure TCalendarEntries.SetItem(AIndex: Integer; AValue: TCalendarEntry);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TCalendarHeatmapCtrl }

constructor TCalendarHeatmapCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TCalendarEntries.Create(Self);
  FLevels := 5;
  FFirstMonday := True;
  FAutoRange := True;
  FShowScale := True;
  FOrientation := coHorizontal;
  FRangeMax := 10;
  FRangeFormat := '0.##';
  FColorEmpty := $00F0EDEB;
  FColorLow := clNone;
  FColorHigh := clNone;
  Width := 560;
  Height := 150;
end;

destructor TCalendarHeatmapCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TCalendarHeatmapCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TCalendarHeatmapCtrl.SetItems(AValue: TCalendarEntries);
begin
  FItems.Assign(AValue);
end;

function TCalendarHeatmapCtrl.AddItem(ADate: TDateTime; AValue: Double;
  const ACaption: string; AColor: TColor): TCalendarEntry;
begin
  Result := FItems.Add;
  Result.Date := ADate;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TCalendarHeatmapCtrl.SetYear(AValue: Integer);
begin
  FYear := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetLevels(AValue: Integer);
begin
  FLevels := EnsureRange(AValue, 2, 12);
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetFirstMonday(AValue: Boolean);
begin
  FFirstMonday := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetAutoRange(AValue: Boolean);
begin
  FAutoRange := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetShowScale(AValue: Boolean);
begin
  FShowScale := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetRangeFormat(const AValue: string);
begin
  FRangeFormat := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetRangeUnit(const AValue: string);
begin
  FRangeUnit := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetColorEmpty(AValue: TColor);
begin
  FColorEmpty := AValue;
  Redraw;
end;

{ clNone = automatique : 1re couleur de la palette du diagramme (valeur haute), valeur basse proche du fond }
function TCalendarHeatmapCtrl.HighColor: TColor;
begin
  if FColorHigh = clNone then Result := PaletteColor(0) else Result := FColorHigh;
end;

function TCalendarHeatmapCtrl.LowColor: TColor;
begin
  if FColorLow = clNone then Result := Blend(ColorBackCenter, HighColor, 0.18) else Result := FColorLow;
end;

procedure TCalendarHeatmapCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  Redraw;
end;

procedure TCalendarHeatmapCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function TCalendarHeatmapCtrl.FormatValue(const AValue: Double): string;
begin
  Result := Trim(FormatFloat(FRangeFormat, AValue) + ' ' + FRangeUnit);
end;

{ ---- donnees ---- }

function TCalendarHeatmapCtrl.DayRow(ADate: TDateTime): Integer;
begin
  if FFirstMonday then Result := DayOfTheWeek(ADate) - 1 else Result := DayOfWeek(ADate) - 1;
end;

procedure TCalendarHeatmapCtrl.BeforeRender;
var
  I, K: Integer;
  Jan1: TDateTime;
begin
  if FYear > 0 then FEffYear := FYear else FEffYear := YearOf(Date);
  if IsLeapYear(FEffYear) then FDays := 366 else FDays := 365;
  Jan1 := EncodeDate(FEffYear, 1, 1);
  FOffset := DayRow(Jan1);
  FWeeks := (FOffset + FDays + 6) div 7;
  SetLength(FSum, FDays);
  SetLength(FCnt, FDays);
  SetLength(FLast, FDays);
  for K := 0 to FDays - 1 do
  begin
    FSum[K] := 0;
    FCnt[K] := 0;
    FLast[K] := -1;
  end;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    K := Trunc(FItems[I].Date) - Trunc(Jan1);
    if (K < 0) or (K >= FDays) then Continue;
    FSum[K] := FSum[K] + FItems[I].Value;
    Inc(FCnt[K]);
    FLast[K] := I;
  end;
  if FAutoRange then
  begin
    FEffMax := 0;
    for K := 0 to FDays - 1 do
      if FCnt[K] > 0 then FEffMax := Max(FEffMax, FSum[K]);
  end
  else
    FEffMax := FRangeMax;
  if FEffMax <= 0 then FEffMax := 1;
end;

function TCalendarHeatmapCtrl.LevelOf(const AValue: Double): Integer;
begin
  if AValue <= 0 then Exit(0);
  Result := EnsureRange(Ceil(AValue / FEffMax * FLevels), 1, FLevels);
end;

function TCalendarHeatmapCtrl.LevelColor(AL: Integer): TColor;
begin
  if AL <= 0 then
    Result := FColorEmpty
  else
    Result := Blend(LowColor, HighColor, (AL - 1) / Max(FLevels - 1, 1));
end;

{ ---- mise en page ---- }

procedure TCalendarHeatmapCtrl.DoLayout;
var
  M, TH, LW: Integer;
  AW, AH: Single;
begin
  M := BorderWidth + 6;
  TH := FRenderer.TextHeight('Ag', Font);
  LW := 0;
  if ShowTicks then
  begin
    if FOrientation = coVertical then
      LW := FRenderer.TextWidth('MMM', Font) + 8
    else
      LW := FRenderer.TextWidth('Mon', Font) + 8;
  end;
  FLeft := AreaLeft + M + LW;
  FTop := FTitleH + M;
  if ShowTicks then FTop := FTop + TH + 4;
  FRight := AreaRight - M;
  FBottom := ClientHeight - M;
  if FShowScale then FBottom := FBottom - TH - 8;
  AW := Max(FRight - FLeft, 20);
  AH := Max(FBottom - FTop, 20);
  if FOrientation = coVertical then
  begin
    FCell := Max(Min(AW / 7, AH / Max(FWeeks, 1)), 3);
    FX0 := FLeft + (AW - FCell * 7) / 2;
    FY0 := FTop;
  end
  else
  begin
    FCell := Max(Min(AW / Max(FWeeks, 1), AH / 7), 3);
    FX0 := FLeft + (AW - FCell * FWeeks) / 2;
    FY0 := FTop;
  end;
end;

function TCalendarHeatmapCtrl.CellRect(AK: Integer): TRectF;
var
  Col, Row: Integer;
  G: Single;
begin
  Col := (FOffset + AK) div 7;
  Row := (FOffset + AK) mod 7;
  G := Max(FCell * 0.12, 1);
  if FOrientation = coVertical then
  begin
    AK := Col;
    Col := Row;
    Row := AK;
  end;
  Result := RectF(FX0 + Col * FCell + G / 2, FY0 + Row * FCell + G / 2,
    FX0 + (Col + 1) * FCell - G / 2, FY0 + (Row + 1) * FCell - G / 2);
end;

{ ---- dessin ---- }

procedure TCalendarHeatmapCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, M, TH, LastCol, Col, Row, L: Integer;
  B: TRectF;
  Txt: string;
  D: TDateTime;
  X, Y: Single;
begin
  if Length(FSum) <> FDays then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  for K := 0 to FDays - 1 do
  begin
    B := CellRect(K);
    ARenderer.Rectangle(B.Left, B.Top, B.Width, B.Height, ChartFill(LevelColor(LevelOf(FSum[K]))), NoStroke);
  end;
  if ShowTicks then
  begin
    LastCol := -10;
    for M := 1 to 12 do
    begin
      D := EncodeDate(FEffYear, M, 1);
      Col := (FOffset + Trunc(D) - Trunc(EncodeDate(FEffYear, 1, 1))) div 7;
      if Col - LastCol < 3 then Continue;
      LastCol := Col;
      if FOrientation = coVertical then
        ARenderer.Text(FLeft - 6 - ARenderer.TextWidth(FormatDateTime('mmm', D), Font), FY0 + Col * FCell,
          FormatDateTime('mmm', D), Font, Font.Color)
      else
        ARenderer.Text(FX0 + Col * FCell, FTop - TH - 4, FormatDateTime('mmm', D), Font, Font.Color);
    end;
    if (FOrientation = coVertical) and (FCell >= ARenderer.TextWidth('Mon', Font) + 2) then
      for Row := 0 to 6 do
      begin
        if FFirstMonday then
          Txt := FormatSettings.ShortDayNames[((Row + 1) mod 7) + 1]
        else
          Txt := FormatSettings.ShortDayNames[Row + 1];
        ARenderer.Text(FX0 + (Row + 0.5) * FCell - ARenderer.TextWidth(Txt, Font) / 2, FTop - TH - 4, Txt,
          Font, Font.Color)
      end
    else if (FOrientation = coHorizontal) and (FCell >= TH) then
      for Row := 0 to 6 do
      begin
        if Row mod 2 <> 0 then Continue;
        if FFirstMonday then
          Txt := FormatSettings.ShortDayNames[((Row + 1) mod 7) + 1]
        else
          Txt := FormatSettings.ShortDayNames[Row + 1];
        ARenderer.Text(FLeft - 6 - ARenderer.TextWidth(Txt, Font), FY0 + (Row + 0.5) * FCell - TH / 2, Txt,
          Font, Font.Color);
      end;
  end;
  if FShowScale then
  begin
    Y := ClientHeight - BorderWidth - 6 - TH;
    X := FRight - (FLevels + 1) * (TH + 3);
    Txt := 'Moins';
    ARenderer.Text(X - ARenderer.TextWidth(Txt, Font) - 4, Y, Txt, Font, Font.Color);
    for L := 0 to FLevels do
      ARenderer.Rectangle(X + L * (TH + 3), Y + 1, TH, TH - 2, ChartFill(LevelColor(L)), NoStroke);
    ARenderer.Text(X + (FLevels + 1) * (TH + 3) + 2, Y, 'Plus', Font, Font.Color);
  end;
end;

procedure TCalendarHeatmapCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Sub: Integer;
  B: TRectF;
begin
  if Length(FSum) <> FDays then Exit;
  for M := 0 to 1 do
  begin
    if M = 0 then Sub := FSelSub else Sub := FHoverSub;
    if (Sub < 0) or (Sub >= FDays) then Continue;
    B := CellRect(Sub);
    ARenderer.Rectangle(B.Left, B.Top, B.Width, B.Height, NoFill, ChartStroke(ColorSelection, 2));
  end;
end;

{ ---- survol ---- }

function TCalendarHeatmapCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  Col, Row, K: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (Length(FSum) <> FDays) or (AX < FX0) or (AY < FY0) then Exit;
  Col := Trunc((AX - FX0) / FCell);
  Row := Trunc((AY - FY0) / FCell);
  if FOrientation = coVertical then
  begin
    K := Col;
    Col := Row;
    Row := K;
  end;
  if (Row < 0) or (Row > 6) or (Col < 0) then Exit;
  K := Col * 7 + Row - FOffset;
  if (K < 0) or (K >= FDays) or (FCnt[K] = 0) then Exit;
  AIdx := FLast[K];
  ASub := K;
  Result := True;
end;

function TCalendarHeatmapCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FormatDateTime('dddd d mmmm yyyy', EncodeDate(FEffYear, 1, 1) + ASub) + ' : ' +
    FormatValue(FSum[ASub]);
  if FCnt[ASub] > 1 then Result := Result + ' (' + IntToStr(FCnt[ASub]) + ' entrees)';
end;

function TCalendarHeatmapCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
var
  Col, Row, K: Integer;
begin
  AA := 0;
  AB := 0;
  Result := False;
  if (Length(FSum) <> FDays) or (AX < FX0) or (AY < FY0) then Exit;
  Col := Trunc((AX - FX0) / FCell);
  Row := Trunc((AY - FY0) / FCell);
  if FOrientation = coVertical then
  begin
    K := Col;
    Col := Row;
    Row := K;
  end;
  if (Row < 0) or (Row > 6) or (Col < 0) then Exit;
  K := Col * 7 + Row - FOffset;
  if (K < 0) or (K >= FDays) then Exit;
  AA := Trunc(EncodeDate(FEffYear, 1, 1)) + K;
  AB := FSum[K];
  Result := True;
end;

end.
