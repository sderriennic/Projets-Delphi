{******************************************************************************
 * Dergen.Chart.Hexbin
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
unit Dergen.Chart.Hexbin;

{ THexbinCtrl - densite de points en cellules hexagonales (hexbin) (Delphi 10.2), base sur Dergen.Chart.XY
  Items : series de points (TScatterSeries, unite Dergen.Chart.Scatter) ; AddItem(ACaption, AColor)
          puis AddPoint(X, Y) ; toutes les series visibles sont comptees ensemble
  HexSize  : rayon d'une cellule en pixels (la finesse de la grille)
  ColorLow / ColorHigh : couleurs de la cellule la moins / la plus peuplee (degrade)
  MinCount : nombre minimal de points pour tracer une cellule (defaut 1)
  ShowScale : echelle des effectifs dans l'angle haut-droit de la zone de trace
  ShowItemLabels : effectif ecrit dans chaque cellule (si la place le permet)
  Orientation : coVertical (X horizontal) ou coHorizontal (X vertical)
  Survol : Idx = premiere serie visible, Sub = numero de la cellule (effectif dans l'info-bulle) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.XY, Dergen.Chart.Scatter;

type
  THexCell = record
    Q, R, Count: Integer;
    CX, CY: Single;
  end;

  THexbinCtrl = class(TXYChart)
  private
    FItems: TScatterItems;
    FHexSize, FMinCount: Integer;
    FColorLow, FColorHigh: TColor;
    FShowScale: Boolean;
    FCells: TArray<THexCell>;
    FMaxCount: Integer;
    procedure SetItems(AValue: TScatterItems);
    procedure SetHexSize(AValue: Integer);
    procedure SetMinCount(AValue: Integer);
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    function LowColor: TColor;
    function HighColor: TColor;
    procedure SetShowScale(AValue: Boolean);
    procedure Range(AY: Boolean; out ALo, AHi: Double);
    procedure CellOf(AX, AY: Single; out AQ, AR: Integer);
    function CenterOf(AQ, AR: Integer): TPointF;
    procedure Bin;
    function CellColor(ACount: Integer): TColor;
    function HexPath(ACX, ACY, ARad: Single): TArray<TPointF>;
    function CellIndex(AQ, AR: Integer): Integer;
    function FirstVisible: Integer;
    procedure DrawScale(ARenderer: TChartRenderer);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure XDataRange(out ALo, AHi: Double); override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure DoLayout; override;
    procedure DrawXY(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TScatterSeries;
  published
    property Items: TScatterItems read FItems write SetItems;
    property HexSize: Integer read FHexSize write SetHexSize default 16;
    property MinCount: Integer read FMinCount write SetMinCount default 1;
    property ColorLow: TColor read FColorLow write SetColorLow default clNone;
    property ColorHigh: TColor read FColorHigh write SetColorHigh default clNone;
    property ShowScale: Boolean read FShowScale write SetShowScale default True;
  end;

implementation

constructor THexbinCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TScatterItems.Create(Self);
  FHexSize := 16;
  FMinCount := 1;
  FColorLow := clNone;
  FColorHigh := clNone;
  FShowScale := True;
  ShowLegend := False;
end;

destructor THexbinCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function THexbinCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure THexbinCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure THexbinCtrl.SetItems(AValue: TScatterItems);
begin
  FItems.Assign(AValue);
end;

function THexbinCtrl.AddItem(const ACaption: string; AColor: TColor): TScatterSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure THexbinCtrl.SetHexSize(AValue: Integer);
begin
  FHexSize := EnsureRange(AValue, 5, 80);
  Redraw;
end;

procedure THexbinCtrl.SetMinCount(AValue: Integer);
begin
  FMinCount := EnsureRange(AValue, 1, 100000);
  Redraw;
end;

{ clNone = automatique : 1re couleur de la palette du diagramme (valeur haute), valeur basse proche du fond }
function THexbinCtrl.HighColor: TColor;
begin
  if FColorHigh = clNone then Result := PaletteColor(0) else Result := FColorHigh;
end;

function THexbinCtrl.LowColor: TColor;
begin
  if FColorLow = clNone then Result := ChartBlend(ColorBackCenter, HighColor, 0.18) else Result := FColorLow;
end;

procedure THexbinCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  Redraw;
end;

procedure THexbinCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  Redraw;
end;

procedure THexbinCtrl.SetShowScale(AValue: Boolean);
begin
  FShowScale := AValue;
  Redraw;
end;

{ etendue des donnees en X ou en Y (series visibles), avec une marge de 8 % }
procedure THexbinCtrl.Range(AY: Boolean; out ALo, AHi: Double);
var
  K, I: Integer;
  V, Pad: Double;
  Any: Boolean;
begin
  ALo := 0;
  AHi := 1;
  Any := False;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      if AY then V := FItems[K][I].Y else V := FItems[K][I].X;
      if Any then
      begin
        ALo := Min(ALo, V);
        AHi := Max(AHi, V);
      end
      else
      begin
        ALo := V;
        AHi := V;
        Any := True;
      end;
    end;
  end;
  Pad := (AHi - ALo) * 0.08;
  if AHi - ALo < 1E-12 then Pad := 0.5;
  ALo := ALo - Pad;
  AHi := AHi + Pad;
end;

procedure THexbinCtrl.XDataRange(out ALo, AHi: Double);
begin
  Range(False, ALo, AHi);
end;

procedure THexbinCtrl.DataRange(out AMin, AMax: Double);
begin
  Range(True, AMin, AMax);
end;

function THexbinCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

function THexbinCtrl.FirstVisible: Integer;
begin
  Result := 0;
  while (Result < FItems.Count) and not FItems[Result].Visible do
    Inc(Result);
  if Result >= FItems.Count then Result := -1;
end;

{ cellule (coordonnees axiales) contenant le point ecran (AX, AY) ; grille a pointe en haut }
procedure THexbinCtrl.CellOf(AX, AY: Single; out AQ, AR: Integer);
var
  X, Y, Fq, Fr, Fs, Dq, Dr, Ds: Double;
  Rq, Rr, Rs: Integer;
begin
  X := AX - FPlot.Left;
  Y := AY - FPlot.Top;
  Fq := (Sqrt(3) / 3 * X - Y / 3) / FHexSize;
  Fr := (2 / 3 * Y) / FHexSize;
  Fs := -Fq - Fr;
  Rq := Floor(Fq + 0.5);
  Rr := Floor(Fr + 0.5);
  Rs := Floor(Fs + 0.5);
  Dq := Abs(Rq - Fq);
  Dr := Abs(Rr - Fr);
  Ds := Abs(Rs - Fs);
  if (Dq > Dr) and (Dq > Ds) then
    Rq := -Rr - Rs
  else if Dr > Ds then
    Rr := -Rq - Rs;
  AQ := Rq;
  AR := Rr;
end;

function THexbinCtrl.CenterOf(AQ, AR: Integer): TPointF;
begin
  Result := PointF(FPlot.Left + FHexSize * Sqrt(3) * (AQ + AR / 2), FPlot.Top + FHexSize * 1.5 * AR);
end;

function THexbinCtrl.CellIndex(AQ, AR: Integer): Integer;
begin
  Result := 0;
  while (Result < Length(FCells)) and ((FCells[Result].Q <> AQ) or (FCells[Result].R <> AR)) do
    Inc(Result);
  if Result >= Length(FCells) then Result := -1;
end;

{ compte les points par cellule (en pixels : depend de la mise en page) }
procedure THexbinCtrl.Bin;
var
  K, I, Q, R, N: Integer;
  Idx: TDictionary<Int64, Integer>;
  Key: Int64;
  P: TPointF;
  C: TPointF;
begin
  SetLength(FCells, 0);
  FMaxCount := 0;
  Idx := TDictionary<Int64, Integer>.Create;
  try
    for K := 0 to FItems.Count - 1 do
    begin
      if not FItems[K].Visible then Continue;
      for I := 0 to FItems[K].DataCount - 1 do
      begin
        P := PointAt(XPix(FItems[K][I].X), ValuePix(FItems[K][I].Y));
        CellOf(P.X, P.Y, Q, R);
        Key := Int64(Q + 100000) * 1000000 + (R + 100000);
        if not Idx.TryGetValue(Key, N) then
        begin
          N := Length(FCells);
          SetLength(FCells, N + 1);
          C := CenterOf(Q, R);
          FCells[N].Q := Q;
          FCells[N].R := R;
          FCells[N].CX := C.X;
          FCells[N].CY := C.Y;
          FCells[N].Count := 0;
          Idx.Add(Key, N);
        end;
        Inc(FCells[N].Count);
        FMaxCount := Max(FMaxCount, FCells[N].Count);
      end;
    end;
  finally
    Idx.Free;
  end;
end;

procedure THexbinCtrl.DoLayout;
begin
  inherited DoLayout;
  Bin;
end;

function THexbinCtrl.CellColor(ACount: Integer): TColor;
var
  T: Double;
begin
  if FMaxCount <= 1 then T := 1 else T := (ACount - 1) / (FMaxCount - 1);
  Result := ChartBlend(LowColor, HighColor, T);
end;

function THexbinCtrl.HexPath(ACX, ACY, ARad: Single): TArray<TPointF>;
var
  I: Integer;
  A: Double;
begin
  SetLength(Result, 6);
  for I := 0 to 5 do
  begin
    A := (60 * I - 30) * Pi / 180;
    Result[I] := PointF(ACX + ARad * Cos(A), ACY + ARad * Sin(A));
  end;
end;

procedure THexbinCtrl.DrawScale(ARenderer: TChartRenderer);
var
  W, TH, X, Y: Single;
  TxtLo, TxtHi: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  TxtLo := IntToStr(FMinCount);
  TxtHi := IntToStr(FMaxCount);
  W := 90;
  X := FPlot.Right - W - 10;
  Y := FPlot.Top + 8;
  ARenderer.RoundRect(X - 6, Y - 4, W + 12, TH + 22, 5, ChartFill(ColorBackCenter, 215), ChartStroke(ColorBorder, 1, 120));
  ARenderer.GradientRect(X, Y, W, 8, LowColor, HighColor, 255, False, NoStroke);
  ARenderer.Text(X, Y + 10, TxtLo, Font, Font.Color);
  ARenderer.Text(X + W - ARenderer.TextWidth(TxtHi, Font), Y + 10, TxtHi, Font, Font.Color);
end;

procedure THexbinCtrl.DrawXY(ARenderer: TChartRenderer);
var
  I, TH, TW: Integer;
  Col: TColor;
  Txt: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to High(FCells) do
  begin
    if FCells[I].Count < FMinCount then Continue;
    Col := CellColor(FCells[I].Count);
    ARenderer.Polygon(HexPath(FCells[I].CX, FCells[I].CY, FHexSize - 0.5), ChartFill(Col),
      ChartStroke(ChartBlend(Col, clWhite, 0.45), 1));
    if ShowItemLabels then
    begin
      Txt := IntToStr(FCells[I].Count);
      TW := ARenderer.TextWidth(Txt, Font);
      if (TW + 4 <= FHexSize * 1.5) and (TH + 2 <= FHexSize * 1.6) then
        ARenderer.Text(FCells[I].CX - TW / 2, FCells[I].CY - TH / 2, Txt, Font, TextOn(Col));
    end;
  end;
  if FShowScale and (FMaxCount > 0) then DrawScale(ARenderer);
end;

procedure THexbinCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, S: Integer;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then S := FSelSub else S := FHoverSub;
    if (S < 0) or (S >= Length(FCells)) then Continue;
    ARenderer.Polygon(HexPath(FCells[S].CX, FCells[S].CY, FHexSize - 0.5), NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function THexbinCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  Q, R, I: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (Length(FCells) = 0) or not PlotContains(AX, AY) then Exit;
  CellOf(AX, AY, Q, R);
  I := CellIndex(Q, R);
  if (I < 0) or (FCells[I].Count < FMinCount) then Exit;
  AIdx := FirstVisible;
  ASub := I;
  Result := AIdx >= 0;
end;

function THexbinCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  if (ASub >= 0) and (ASub < Length(FCells)) then
    Result := IntToStr(FCells[ASub].Count) + ' point(s)'
  else
    Result := FItems[AIdx].DisplayName;
end;

end.
