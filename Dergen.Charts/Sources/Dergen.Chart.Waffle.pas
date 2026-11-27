{******************************************************************************
 * Dergen.Chart.Waffle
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
unit Dergen.Chart.Waffle;

{ TWaffleCtrl - diagramme en gaufre (waffle / unit chart) (Delphi 10.2), base sur Dergen.Chart.Base
  Items : une part par element (Value >= 0) ; AddItem(AValue, ACaption, AColor)
  Columns / Rows : dimensions de la grille (defaut 10 x 10 : une case = 1 % du total)
  UnitValue : valeur d'une case (0 = automatique : total / nombre de cases, la grille est alors pleine)
  CellGap   : espace entre cases en pixels (defaut 3)
  CellShape : wsSquare, wsRound (coins arrondis, defaut) ou wsCircle
  Orientation : coVertical (defaut : colonne par colonne, de bas en haut) ou coHorizontal (ligne par ligne,
                de gauche a droite), en partant du bas a gauche
  ShowItemLabels : part (%) de chaque element au centre de ses cases
  Les cases non attribuees (UnitValue > 0) sont grisees
  Survol : Idx = element, Sub = numero de la case ; toutes les cases de l'element sont soulignees }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TWaffleShape = (wsSquare, wsRound, wsCircle);

  TWaffleItem = class(TChartItem)
  private
    FValue: Double;
    procedure SetValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Value: Double read FValue write SetValue;
  end;

  TWaffleItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TWaffleItem;
    procedure SetItem(AIndex: Integer; AValue: TWaffleItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TWaffleItem;
    property Items[Index: Integer]: TWaffleItem read GetItem write SetItem; default;
  end;

  TWaffleCtrl = class(TChartBase)
  private
    FItems: TWaffleItems;
    FColumns, FRows, FCellGap: Integer;
    FUnitValue: Double;
    FShape: TWaffleShape;
    FOrientation: TChartOrientation;
    FPlot: TRectF;
    FCell: Single;
    FCellItem: TArray<Integer>;   // case -> element (-1 : vide)
    FTotal: Double;
    procedure SetItems(AValue: TWaffleItems);
    procedure SetColumns(AValue: Integer);
    procedure SetRows(AValue: Integer);
    procedure SetCellGap(AValue: Integer);
    procedure SetUnitValue(const AValue: Double);
    procedure SetShape(AValue: TWaffleShape);
    procedure SetOrientation(AValue: TChartOrientation);
    function CellRect(AN: Integer): TRectF;
    procedure DrawCell(ARenderer: TChartRenderer; const ARect: TRectF; const AFill: TChartFill; const AStroke: TChartStroke);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure BeforeRender; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = ''; AColor: TColor = clNone): TWaffleItem;
  published
    property Items: TWaffleItems read FItems write SetItems;
    property Columns: Integer read FColumns write SetColumns default 10;
    property Rows: Integer read FRows write SetRows default 10;
    property UnitValue: Double read FUnitValue write SetUnitValue;
    property CellGap: Integer read FCellGap write SetCellGap default 3;
    property CellShape: TWaffleShape read FShape write SetShape default wsRound;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
  end;

implementation

{ TWaffleItem }

constructor TWaffleItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TWaffleItem.Assign(ASource: TPersistent);
begin
  if ASource is TWaffleItem then
    FValue := TWaffleItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TWaffleItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TWaffleItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TWaffleItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TWaffleItems }

constructor TWaffleItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TWaffleItem);
end;

function TWaffleItems.Add: TWaffleItem;
begin
  Result := TWaffleItem(inherited Add);
end;

function TWaffleItems.GetItem(AIndex: Integer): TWaffleItem;
begin
  Result := TWaffleItem(inherited GetItem(AIndex));
end;

procedure TWaffleItems.SetItem(AIndex: Integer; AValue: TWaffleItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TWaffleCtrl }

constructor TWaffleCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TWaffleItems.Create(Self);
  FColumns := 10;
  FRows := 10;
  FCellGap := 3;
  FShape := wsRound;
  ShowItemLabels := True;
end;

destructor TWaffleCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TWaffleCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TWaffleCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TWaffleCtrl.SetItems(AValue: TWaffleItems);
begin
  FItems.Assign(AValue);
end;

function TWaffleCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TWaffleItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TWaffleCtrl.SetColumns(AValue: Integer);
begin
  FColumns := EnsureRange(AValue, 1, 100);
  FStaticDirty := True;
  Invalidate;
end;

procedure TWaffleCtrl.SetRows(AValue: Integer);
begin
  FRows := EnsureRange(AValue, 1, 100);
  FStaticDirty := True;
  Invalidate;
end;

procedure TWaffleCtrl.SetCellGap(AValue: Integer);
begin
  FCellGap := EnsureRange(AValue, 0, 20);
  Redraw;
end;

procedure TWaffleCtrl.SetUnitValue(const AValue: Double);
begin
  FUnitValue := Max(AValue, 0);
  FStaticDirty := True;
  Invalidate;
end;

procedure TWaffleCtrl.SetShape(AValue: TWaffleShape);
begin
  FShape := AValue;
  Redraw;
end;

procedure TWaffleCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Invalidate;
end;

{ attribue les cases aux elements : plus grand reste si la grille est pleine, sinon Value / UnitValue }
procedure TWaffleCtrl.BeforeRender;
var
  I, J, N, Cap, Used, Best: Integer;
  Cnt: TArray<Integer>;
  Rem: TArray<Double>;
  V: Double;
begin
  Cap := FColumns * FRows;
  N := FItems.Count;
  SetLength(Cnt, N);
  SetLength(Rem, N);
  SetLength(FCellItem, Cap);
  for I := 0 to Cap - 1 do
    FCellItem[I] := -1;
  FTotal := 0;
  for I := 0 to N - 1 do
    if FItems[I].Visible then FTotal := FTotal + FItems[I].Value;
  if FTotal <= 0 then Exit;
  Used := 0;
  for I := 0 to N - 1 do
  begin
    Cnt[I] := 0;
    Rem[I] := 0;
    if not FItems[I].Visible then Continue;
    if FUnitValue > 0 then V := FItems[I].Value / FUnitValue else V := FItems[I].Value / FTotal * Cap;
    Cnt[I] := Trunc(V + 1E-9);
    Rem[I] := V - Cnt[I];
    Inc(Used, Cnt[I]);
  end;
  if FUnitValue <= 0 then
    { plus grand reste : complete jusqu'a remplir la grille }
    while Used < Cap do
    begin
      Best := -1;
      for J := 0 to N - 1 do
        if FItems[J].Visible and ((Best < 0) or (Rem[J] > Rem[Best])) then Best := J;
      if Best < 0 then Break;
      Inc(Cnt[Best]);
      Rem[Best] := -1;
      Inc(Used);
    end;
  J := 0;
  for I := 0 to N - 1 do
    while (Cnt[I] > 0) and (J < Cap) do
    begin
      FCellItem[J] := I;
      Inc(J);
      Dec(Cnt[I]);
    end;
end;

procedure TWaffleCtrl.DoLayout;
var
  M: Single;
  Sz: Single;
begin
  M := BorderWidth + 8;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  Sz := Min(FPlot.Width / FColumns, FPlot.Height / FRows);
  if Sz < 4 then Sz := 4;
  FCell := Sz;
  { grille centree }
  FPlot := RectF(FPlot.Left + (FPlot.Width - Sz * FColumns) / 2, FPlot.Top + (FPlot.Height - Sz * FRows) / 2,
    FPlot.Left + (FPlot.Width - Sz * FColumns) / 2 + Sz * FColumns,
    FPlot.Top + (FPlot.Height - Sz * FRows) / 2 + Sz * FRows);
end;

{ case numero AN, en partant du bas a gauche }
function TWaffleCtrl.CellRect(AN: Integer): TRectF;
var
  Col, Row: Integer;
  G: Single;
begin
  if FOrientation = coHorizontal then
  begin
    Row := AN div FColumns;
    Col := AN mod FColumns;
  end
  else
  begin
    Col := AN div FRows;
    Row := AN mod FRows;
  end;
  G := FCellGap / 2;
  Result := RectF(FPlot.Left + Col * FCell + G, FPlot.Bottom - (Row + 1) * FCell + G,
    FPlot.Left + (Col + 1) * FCell - G, FPlot.Bottom - Row * FCell - G);
end;

procedure TWaffleCtrl.DrawCell(ARenderer: TChartRenderer; const ARect: TRectF; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  case FShape of
    wsSquare: ARenderer.Rectangle(ARect.Left, ARect.Top, ARect.Width, ARect.Height, AFill, AStroke);
    wsRound: ARenderer.RoundRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height, ARect.Width * 0.22, AFill, AStroke);
  else
    ARenderer.Ellipse(ARect.Left + ARect.Width / 2, ARect.Top + ARect.Height / 2, ARect.Width / 2, ARect.Height / 2,
      AFill, AStroke);
  end;
end;

procedure TWaffleCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  N, I, K, TW, TH: Integer;
  Rc: TRectF;
  Col: TColor;
  Sx, Sy: TArray<Double>;
  Cnt: TArray<Integer>;
  Txt: string;
begin
  inherited PaintStatic(ARenderer);
  SetLength(Sx, FItems.Count);
  SetLength(Sy, FItems.Count);
  SetLength(Cnt, FItems.Count);
  for N := 0 to High(FCellItem) do
  begin
    Rc := CellRect(N);
    I := FCellItem[N];
    if I < 0 then
      DrawCell(ARenderer, Rc, ChartFill(ColorGrid), NoStroke)
    else
    begin
      Col := FItems[I].Color;
      DrawCell(ARenderer, Rc, ChartFill(Col), ChartStroke(ChartBlend(Col, clBlack, 0.25), 1));
      Sx[I] := Sx[I] + Rc.Left + Rc.Width / 2;
      Sy[I] := Sy[I] + Rc.Top + Rc.Height / 2;
      Inc(Cnt[I]);
    end;
  end;
  if ShowItemLabels and (FTotal > 0) then
  begin
    TH := ARenderer.TextHeight('Ag', Font);
    for K := 0 to FItems.Count - 1 do
    begin
      if (Cnt[K] = 0) or not FItems[K].Visible then Continue;
      Txt := FormatFloat('0.#', FItems[K].Value / FTotal * 100) + ' %';
      TW := ARenderer.TextWidth(Txt, Font);
      ARenderer.LabelText(Sx[K] / Cnt[K] - TW / 2, Sy[K] / Cnt[K] - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TWaffleCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G, N: Integer;
  Rc: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then G := FSelIdx else G := FHoverIdx;
    if G < 0 then Continue;
    for N := 0 to High(FCellItem) do
      if FCellItem[N] = G then
      begin
        Rc := CellRect(N);
        DrawCell(ARenderer, Rc, NoFill, ChartStroke(ColorSelection, 2));
      end;
  end;
end;

function TWaffleCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  Col, Row, N: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (FCell <= 0) or (AX < FPlot.Left) or (AX >= FPlot.Right) or (AY < FPlot.Top) or (AY >= FPlot.Bottom) then Exit;
  Col := Trunc((AX - FPlot.Left) / FCell);
  Row := Trunc((FPlot.Bottom - AY) / FCell);
  if FOrientation = coHorizontal then N := Row * FColumns + Col else N := Col * FRows + Row;
  if (N < 0) or (N > High(FCellItem)) or (FCellItem[N] < 0) then Exit;
  AIdx := FCellItem[N];
  ASub := N;
  Result := True;
end;

function TWaffleCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatFloat('0.##', FItems[AIdx].Value);
  if FTotal > 0 then Result := Result + ' (' + FormatFloat('0.#', FItems[AIdx].Value / FTotal * 100) + ' %)';
end;

end.
