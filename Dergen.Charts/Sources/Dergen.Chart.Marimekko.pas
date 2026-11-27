{******************************************************************************
 * Dergen.Chart.Marimekko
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
unit Dergen.Chart.Marimekko;

{ TMarimekkoCtrl - diagramme de Marimekko / mosaique (Delphi 10.2), base sur Dergen.Chart.Base
  Colonnes de largeur variable (proportionnelle au total de la colonne), divisees en segments de hauteur
  proportionnelle a leur part dans la colonne : deux dimensions variables dans un seul diagramme
  Items      : segments (series TValueSeries, unite Dergen.Chart.Series) ; AddItem(ACaption, AColor)
               puis AddData / SetData (une valeur par colonne)
  StepLabels : noms des colonnes
  Gap        : espace entre colonnes en pixels (defaut 3)
  ShowItemLabels : part (en %) de chaque segment dans sa colonne, si la place le permet
  ShowColumnTotals : total de chaque colonne (au-dessus ; a droite en horizontal)
  ShowAxis   : graduations 0..100 % le long des segments
  RangeFormat / RangeUnit : format des valeurs
  Orientation : coVertical (colonnes verticales, segments empiles de bas en haut) ou coHorizontal
                (lignes, segments de gauche a droite)
  Survol : Idx = segment (serie), Sub = colonne }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Series;

type
  TMarimekkoCtrl = class(TChartBase)
  private
    FItems: TValueItems;
    FStepLabels: TStringList;
    FOrientation: TChartOrientation;
    FGap: Integer;
    FShowTotals, FShowAxis: Boolean;
    FRange, FUnit: string;
    FPlot: TRectF;
    FColTotal: TArray<Double>;
    FColStart, FColLen: TArray<Single>;
    FGrand: Double;
    procedure SetItems(AValue: TValueItems);
    procedure SetStepLabels(AValue: TStrings);
    function GetStepLabels: TStrings;
    procedure StepLabelsChange(ASender: TObject);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetGap(AValue: Integer);
    procedure SetShowTotals(AValue: Boolean);
    procedure SetShowAxis(AValue: Boolean);
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    function ColumnCount: Integer;
    function ColumnName(AIndex: Integer): string;
    function Cell(AK, ACol: Integer): Double;
    function FormatV(const AValue: Double): string;
    procedure Compute;
    function CellRect(AK, ACol: Integer): TRectF;
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TValueSeries;
  published
    property Items: TValueItems read FItems write SetItems;
    property StepLabels: TStrings read GetStepLabels write SetStepLabels;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property Gap: Integer read FGap write SetGap default 3;
    property ShowColumnTotals: Boolean read FShowTotals write SetShowTotals default True;
    property ShowAxis: Boolean read FShowAxis write SetShowAxis default True;
    property RangeFormat: string read FRange write SetRangeFormat;
    property RangeUnit: string read FUnit write SetRangeUnit;
  end;

implementation

constructor TMarimekkoCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TValueItems.Create(Self);
  FStepLabels := TStringList.Create;
  FStepLabels.OnChange := StepLabelsChange;
  FGap := 3;
  FShowTotals := True;
  FShowAxis := True;
  FRange := '0.##';
end;

destructor TMarimekkoCtrl.Destroy;
begin
  FStepLabels.OnChange := nil;
  FStepLabels.Free;
  FItems.Free;
  inherited Destroy;
end;

function TMarimekkoCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TMarimekkoCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TMarimekkoCtrl.SetItems(AValue: TValueItems);
begin
  FItems.Assign(AValue);
end;

function TMarimekkoCtrl.GetStepLabels: TStrings;
begin
  Result := FStepLabels;
end;

procedure TMarimekkoCtrl.SetStepLabels(AValue: TStrings);
begin
  FStepLabels.Assign(AValue);
end;

procedure TMarimekkoCtrl.StepLabelsChange(ASender: TObject);
begin
  Redraw;
end;

function TMarimekkoCtrl.AddItem(const ACaption: string; AColor: TColor): TValueSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TMarimekkoCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  Redraw;
end;

procedure TMarimekkoCtrl.SetGap(AValue: Integer);
begin
  FGap := EnsureRange(AValue, 0, 20);
  Redraw;
end;

procedure TMarimekkoCtrl.SetShowTotals(AValue: Boolean);
begin
  FShowTotals := AValue;
  Redraw;
end;

procedure TMarimekkoCtrl.SetShowAxis(AValue: Boolean);
begin
  FShowAxis := AValue;
  Redraw;
end;

procedure TMarimekkoCtrl.SetRangeFormat(const AValue: string);
begin
  FRange := AValue;
  Redraw;
end;

procedure TMarimekkoCtrl.SetRangeUnit(const AValue: string);
begin
  FUnit := AValue;
  Redraw;
end;

function TMarimekkoCtrl.FormatV(const AValue: Double): string;
begin
  Result := FormatFloat(FRange, AValue);
  if FUnit <> '' then Result := Result + ' ' + FUnit;
end;

function TMarimekkoCtrl.ColumnCount: Integer;
var
  K: Integer;
begin
  Result := FStepLabels.Count;
  for K := 0 to FItems.Count - 1 do
    Result := Max(Result, FItems[K].DataCount);
end;

function TMarimekkoCtrl.ColumnName(AIndex: Integer): string;
begin
  if (AIndex < FStepLabels.Count) and (FStepLabels[AIndex] <> '') then
    Result := FStepLabels[AIndex]
  else
    Result := IntToStr(AIndex + 1);
end;

{ valeur du segment K dans la colonne ACol (0 si absente, masquee ou negative) }
function TMarimekkoCtrl.Cell(AK, ACol: Integer): Double;
begin
  Result := 0;
  if (AK < 0) or (AK >= FItems.Count) or not FItems[AK].Visible then Exit;
  Result := FItems[AK].Data[ACol];
  if IsNaN(Result) or (Result < 0) then Result := 0;
end;

{ totaux des colonnes, largeur et position de chaque colonne sur l'axe principal }
procedure TMarimekkoCtrl.Compute;
var
  N, I, K: Integer;
  Avail, Pos: Single;
begin
  N := ColumnCount;
  SetLength(FColTotal, N);
  SetLength(FColStart, N);
  SetLength(FColLen, N);
  FGrand := 0;
  for I := 0 to N - 1 do
  begin
    FColTotal[I] := 0;
    for K := 0 to FItems.Count - 1 do
      FColTotal[I] := FColTotal[I] + Cell(K, I);
    FGrand := FGrand + FColTotal[I];
  end;
  if FOrientation = coVertical then
    Avail := FPlot.Width - FGap * Max(N - 1, 0)
  else
    Avail := FPlot.Height - FGap * Max(N - 1, 0);
  if Avail < 1 then Avail := 1;
  if FOrientation = coVertical then Pos := FPlot.Left else Pos := FPlot.Top;
  for I := 0 to N - 1 do
  begin
    if FGrand > 0 then FColLen[I] := Avail * FColTotal[I] / FGrand else FColLen[I] := 0;
    FColStart[I] := Pos;
    Pos := Pos + FColLen[I] + FGap;
  end;
end;

procedure TMarimekkoCtrl.DoLayout;
var
  M: Single;
  TH, I, W, WT: Integer;
begin
  M := BorderWidth + 8;
  TH := FRenderer.TextHeight('Ag', Font);
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  Compute;
  if FOrientation = coVertical then
  begin
    FPlot.Bottom := FPlot.Bottom - TH - 6;
    if FShowAxis then FPlot.Left := FPlot.Left + FRenderer.TextWidth('100 %', Font) + 8;
    if FShowTotals then FPlot.Top := FPlot.Top + TH + 4;
  end
  else
  begin
    W := 0;
    WT := 0;
    for I := 0 to ColumnCount - 1 do
    begin
      W := Max(W, FRenderer.TextWidth(ColumnName(I), Font));
      WT := Max(WT, FRenderer.TextWidth(FormatV(FColTotal[I]), Font));
    end;
    FPlot.Left := FPlot.Left + W + 8;
    if FShowAxis then FPlot.Bottom := FPlot.Bottom - TH - 6;
    if FShowTotals then FPlot.Right := FPlot.Right - WT - 8;
  end;
  if FPlot.Width < 40 then FPlot.Right := FPlot.Left + 40;
  if FPlot.Height < 40 then FPlot.Bottom := FPlot.Top + 40;
  Compute;
end;

function TMarimekkoCtrl.CellRect(AK, ACol: Integer): TRectF;
var
  K: Integer;
  Before, After, Tot: Double;
begin
  Result := RectF(0, 0, 0, 0);
  Tot := FColTotal[ACol];
  if Tot <= 0 then Exit;
  Before := 0;
  for K := 0 to AK - 1 do
    Before := Before + Cell(K, ACol);
  After := Before + Cell(AK, ACol);
  if FOrientation = coVertical then
    Result := RectF(FColStart[ACol], FPlot.Bottom - After / Tot * FPlot.Height,
      FColStart[ACol] + FColLen[ACol], FPlot.Bottom - Before / Tot * FPlot.Height)
  else
    Result := RectF(FPlot.Left + Before / Tot * FPlot.Width, FColStart[ACol],
      FPlot.Left + After / Tot * FPlot.Width, FColStart[ACol] + FColLen[ACol]);
end;

procedure TMarimekkoCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, K, TH, TW, P: Integer;
  Rc: TRectF;
  Col: TColor;
  Txt: string;
  Y, X: Single;
begin
  inherited PaintStatic(ARenderer);
  TH := ARenderer.TextHeight('Ag', Font);
  if FGrand <= 0 then Exit;
  for I := 0 to High(FColTotal) do
  begin
    if FColTotal[I] <= 0 then Continue;
    for K := 0 to FItems.Count - 1 do
    begin
      if Cell(K, I) <= 0 then Continue;
      Rc := CellRect(K, I);
      Col := FItems[K].Color;
      ARenderer.Rectangle(Rc.Left, Rc.Top, Rc.Width, Rc.Height, ChartFill(Col), ChartStroke(ColorBackCenter, 1.5));
      if ShowItemLabels then
      begin
        Txt := FormatFloat('0', Cell(K, I) / FColTotal[I] * 100) + ' %';
        TW := ARenderer.TextWidth(Txt, Font);
        if (TW + 4 <= Rc.Width) and (TH + 2 <= Rc.Height) then
          ARenderer.Text(Rc.Left + Rc.Width / 2 - TW / 2, Rc.Top + Rc.Height / 2 - TH / 2, Txt, Font, TextOn(Col));
      end;
    end;
    { nom et total de la colonne }
    Txt := ColumnName(I);
    TW := ARenderer.TextWidth(Txt, Font);
    if FOrientation = coVertical then
    begin
      X := FColStart[I] + FColLen[I] / 2;
      if TW <= FColLen[I] + FGap then
        ARenderer.Text(X - TW / 2, FPlot.Bottom + 5, Txt, Font, Font.Color);
      if FShowTotals then
      begin
        Txt := FormatV(FColTotal[I]);
        TW := ARenderer.TextWidth(Txt, Font);
        if TW <= FColLen[I] + FGap then
          ARenderer.Text(X - TW / 2, FPlot.Top - TH - 3, Txt, Font, Font.Color);
      end;
    end
    else
    begin
      Y := FColStart[I] + FColLen[I] / 2;
      if TH <= FColLen[I] + FGap then
        ARenderer.Text(FPlot.Left - 6 - TW, Y - TH / 2, Txt, Font, Font.Color);
      if FShowTotals and (TH <= FColLen[I] + FGap) then
        ARenderer.Text(FPlot.Right + 6, Y - TH / 2, FormatV(FColTotal[I]), Font, Font.Color);
    end;
  end;
  { graduations 0..100 % }
  if FShowAxis then
    for P := 0 to 4 do
    begin
      Txt := IntToStr(P * 25) + ' %';
      TW := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coVertical then
      begin
        Y := FPlot.Bottom - P / 4 * FPlot.Height;
        ARenderer.Text(FPlot.Left - 6 - TW, Y - TH / 2, Txt, Font, Font.Color);
      end
      else
      begin
        X := FPlot.Left + P / 4 * FPlot.Width;
        ARenderer.Text(X - TW / 2, FPlot.Bottom + 5, Txt, Font, Font.Color);
      end;
    end;
end;

procedure TMarimekkoCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G, S: Integer;
  Rc: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then
    begin
      G := FSelIdx;
      S := FSelSub;
    end
    else
    begin
      G := FHoverIdx;
      S := FHoverSub;
    end;
    if (G < 0) or (S < 0) or (S >= Length(FColTotal)) or (Cell(G, S) <= 0) then Continue;
    Rc := CellRect(G, S);
    ARenderer.Rectangle(Rc.Left, Rc.Top, Rc.Width, Rc.Height, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TMarimekkoCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, K: Integer;
  Rc: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for I := 0 to High(FColTotal) do
  begin
    if FColTotal[I] <= 0 then Continue;
    for K := 0 to FItems.Count - 1 do
    begin
      if Cell(K, I) <= 0 then Continue;
      Rc := CellRect(K, I);
      if (AX >= Rc.Left) and (AX <= Rc.Right) and (AY >= Rc.Top) and (AY <= Rc.Bottom) then
      begin
        AIdx := K;
        ASub := I;
        Result := True;
        Exit;
      end;
    end;
  end;
end;

function TMarimekkoCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' (' + ColumnName(ASub) + ') : ' + FormatV(Cell(AIdx, ASub));
  if (ASub < Length(FColTotal)) and (FColTotal[ASub] > 0) and (FGrand > 0) then
    Result := Result + ' - ' + FormatFloat('0.#', Cell(AIdx, ASub) / FColTotal[ASub] * 100) +
      ' % de la colonne, ' + FormatFloat('0.#', Cell(AIdx, ASub) / FGrand * 100) + ' % du total';
end;

end.
