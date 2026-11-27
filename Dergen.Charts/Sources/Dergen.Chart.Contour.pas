{******************************************************************************
 * Dergen.Chart.Contour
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
unit Dergen.Chart.Contour;

{ TContourCtrl - courbes de niveau de la densite de points (isodensites) (Delphi 10.2), base sur Dergen.Chart.XY
  Items : series de points (TScatterSeries, unite Dergen.Chart.Scatter) ; AddItem(ACaption, AColor)
          puis AddPoint(X, Y) ; toutes les series visibles sont comptees ensemble
  Levels     : nombre de niveaux (defaut 6) ; les seuils sont des fractions regulieres du maximum de densite
  Bandwidth  : rayon du noyau gaussien en pixels (lissage, defaut 24)
  CellSize   : pas de la grille de calcul en pixels (defaut 8 ; plus petit = plus fin et plus lent)
  FillBands  : bandes remplies entre deux niveaux ; ShowLines : isolignes ; ShowPoints : points d'origine
  ColorLow / ColorHigh : couleurs du premier / dernier niveau (clNone = automatique, palette du diagramme)
  ShowScale  : echelle des niveaux (en % du maximum) dans l'angle haut-droit de la zone de trace
  Orientation : coVertical (X horizontal) ou coHorizontal (X vertical)
  Survol : Idx = premiere serie visible, Sub = niveau (1..Levels) ; densite en % du maximum dans l'info-bulle }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.XY, Dergen.Chart.Scatter;

type
  TContourVertex = record
    X, Y, Z: Double;
  end;

  TContourPoly = TArray<TContourVertex>;

  TContourCtrl = class(TXYChart)
  private
    FItems: TScatterItems;
    FLevels, FBandwidth, FCellSize: Integer;
    FFillBands, FShowLines, FShowPoints, FShowScale: Boolean;
    FColorLow, FColorHigh: TColor;
    FGrid: TArray<Single>;
    FGX, FGY: Integer;
    FZMax: Double;
    procedure SetItems(AValue: TScatterItems);
    procedure SetLevels(AValue: Integer);
    procedure SetBandwidth(AValue: Integer);
    procedure SetCellSize(AValue: Integer);
    procedure SetFillBands(AValue: Boolean);
    procedure SetShowLines(AValue: Boolean);
    procedure SetShowPoints(AValue: Boolean);
    procedure SetShowScale(AValue: Boolean);
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    function LowColor: TColor;
    function HighColor: TColor;
    procedure Range(AY: Boolean; out ALo, AHi: Double);
    function FirstVisible: Integer;
    procedure ComputeGrid;
    function Threshold(ALevel: Integer): Double;
    function BandOf(const AZ: Double): Integer;
    function BandColor(ABand: Integer): TColor;
    function NodeAt(AI, AJ: Integer): TContourVertex;
    function ClipSide(const APoly: TContourPoly; AThr: Double; AKeepAbove: Boolean): TContourPoly;
    procedure DrawTriangle(ARenderer: TChartRenderer; const AV0, AV1, AV2: TContourVertex; ALines: Boolean);
    procedure DrawCell(ARenderer: TChartRenderer; AI, AJ: Integer; ALines: Boolean);
    procedure DrawScale(ARenderer: TChartRenderer);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure XDataRange(out ALo, AHi: Double); override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure DoLayout; override;
    procedure DrawXY(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TScatterSeries;
  published
    property Items: TScatterItems read FItems write SetItems;
    property Levels: Integer read FLevels write SetLevels default 6;
    property Bandwidth: Integer read FBandwidth write SetBandwidth default 24;
    property CellSize: Integer read FCellSize write SetCellSize default 8;
    property FillBands: Boolean read FFillBands write SetFillBands default True;
    property ShowLines: Boolean read FShowLines write SetShowLines default True;
    property ShowPoints: Boolean read FShowPoints write SetShowPoints default False;
    property ColorLow: TColor read FColorLow write SetColorLow default clNone;
    property ColorHigh: TColor read FColorHigh write SetColorHigh default clNone;
    property ShowScale: Boolean read FShowScale write SetShowScale default True;
  end;

implementation

constructor TContourCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TScatterItems.Create(Self);
  FLevels := 6;
  FBandwidth := 24;
  FCellSize := 8;
  FFillBands := True;
  FShowLines := True;
  FColorLow := clNone;
  FColorHigh := clNone;
  FShowScale := True;
  ShowLegend := False;
end;

destructor TContourCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TContourCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TContourCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TContourCtrl.SetItems(AValue: TScatterItems);
begin
  FItems.Assign(AValue);
end;

function TContourCtrl.AddItem(const ACaption: string; AColor: TColor): TScatterSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TContourCtrl.SetLevels(AValue: Integer);
begin
  FLevels := EnsureRange(AValue, 2, 20);
  Redraw;
end;

procedure TContourCtrl.SetBandwidth(AValue: Integer);
begin
  FBandwidth := EnsureRange(AValue, 4, 200);
  FStaticDirty := True;
  Invalidate;
end;

procedure TContourCtrl.SetCellSize(AValue: Integer);
begin
  FCellSize := EnsureRange(AValue, 3, 40);
  FStaticDirty := True;
  Invalidate;
end;

procedure TContourCtrl.SetFillBands(AValue: Boolean);
begin
  FFillBands := AValue;
  Redraw;
end;

procedure TContourCtrl.SetShowLines(AValue: Boolean);
begin
  FShowLines := AValue;
  Redraw;
end;

procedure TContourCtrl.SetShowPoints(AValue: Boolean);
begin
  FShowPoints := AValue;
  Redraw;
end;

procedure TContourCtrl.SetShowScale(AValue: Boolean);
begin
  FShowScale := AValue;
  Redraw;
end;

procedure TContourCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  Redraw;
end;

procedure TContourCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  Redraw;
end;

{ clNone = automatique : 1re couleur de la palette du diagramme (niveau haut), niveau bas proche du fond }
function TContourCtrl.HighColor: TColor;
begin
  if FColorHigh = clNone then Result := PaletteColor(0) else Result := FColorHigh;
end;

function TContourCtrl.LowColor: TColor;
begin
  if FColorLow = clNone then Result := ChartBlend(ColorBackCenter, HighColor, 0.18) else Result := FColorLow;
end;

{ etendue des donnees en X ou en Y (series visibles), avec une marge de 8 % }
procedure TContourCtrl.Range(AY: Boolean; out ALo, AHi: Double);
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

procedure TContourCtrl.XDataRange(out ALo, AHi: Double);
begin
  Range(False, ALo, AHi);
end;

procedure TContourCtrl.DataRange(out AMin, AMax: Double);
begin
  Range(True, AMin, AMax);
end;

function TContourCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

function TContourCtrl.FirstVisible: Integer;
begin
  Result := 0;
  while (Result < FItems.Count) and not FItems[Result].Visible do
    Inc(Result);
  if Result >= FItems.Count then Result := -1;
end;

{ densite gaussienne sur une grille de noeuds en pixels (depend de la mise en page) }
procedure TContourCtrl.ComputeGrid;
var
  K, I, J, X, I0, I1, J0, J1: Integer;
  P: TPointF;
  W, H, Cw, Ch, R, Inv, Dx, Dy, D2: Double;
begin
  SetLength(FGrid, 0);
  FGX := 0;
  FGY := 0;
  FZMax := 0;
  W := FPlot.Right - FPlot.Left;
  H := FPlot.Bottom - FPlot.Top;
  if (W < 20) or (H < 20) then Exit;
  FGX := Ceil(W / FCellSize) + 1;
  FGY := Ceil(H / FCellSize) + 1;
  Cw := W / (FGX - 1);
  Ch := H / (FGY - 1);
  SetLength(FGrid, FGX * FGY);
  FillChar(FGrid[0], Length(FGrid) * SizeOf(Single), 0);
  R := 3 * FBandwidth;
  Inv := -1 / (2 * FBandwidth * FBandwidth);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      P := PointAt(XPix(FItems[K][I].X), ValuePix(FItems[K][I].Y));
      I0 := Max(Ceil((P.X - R - FPlot.Left) / Cw), 0);
      I1 := Min(Floor((P.X + R - FPlot.Left) / Cw), FGX - 1);
      J0 := Max(Ceil((P.Y - R - FPlot.Top) / Ch), 0);
      J1 := Min(Floor((P.Y + R - FPlot.Top) / Ch), FGY - 1);
      for J := J0 to J1 do
      begin
        Dy := FPlot.Top + J * Ch - P.Y;
        for X := I0 to I1 do
        begin
          Dx := FPlot.Left + X * Cw - P.X;
          D2 := Dx * Dx + Dy * Dy;
          if D2 <= R * R then FGrid[J * FGX + X] := FGrid[J * FGX + X] + Exp(D2 * Inv);
        end;
      end;
    end;
  end;
  for I := 0 to High(FGrid) do
    if FGrid[I] > FZMax then FZMax := FGrid[I];
end;

procedure TContourCtrl.DoLayout;
begin
  inherited DoLayout;
  ComputeGrid;
end;

{ seuil du niveau ALevel (1..Levels) : fraction reguliere du maximum }
function TContourCtrl.Threshold(ALevel: Integer): Double;
begin
  Result := FZMax * ALevel / (FLevels + 1);
end;

{ bande de la valeur AZ : 0 = sous le premier seuil, 1..Levels }
function TContourCtrl.BandOf(const AZ: Double): Integer;
begin
  Result := 0;
  if FZMax <= 0 then Exit;
  Result := Min(Trunc(AZ / FZMax * (FLevels + 1)), FLevels);
end;

function TContourCtrl.BandColor(ABand: Integer): TColor;
begin
  Result := ChartBlend(LowColor, HighColor, (ABand - 1) / Max(FLevels - 1, 1));
end;

function TContourCtrl.NodeAt(AI, AJ: Integer): TContourVertex;
begin
  Result.X := FPlot.Left + (FPlot.Right - FPlot.Left) * AI / (FGX - 1);
  Result.Y := FPlot.Top + (FPlot.Bottom - FPlot.Top) * AJ / (FGY - 1);
  Result.Z := FGrid[AJ * FGX + AI];
end;

{ decoupe d'un polygone par le seuil AThr (Sutherland-Hodgman sur le champ Z) }
function TContourCtrl.ClipSide(const APoly: TContourPoly; AThr: Double; AKeepAbove: Boolean): TContourPoly;
var
  I, N, Cnt: Integer;
  A, B: TContourVertex;
  InA, InB: Boolean;

  function Cross: TContourVertex;
  var
    T: Double;
  begin
    T := (AThr - A.Z) / (B.Z - A.Z);
    Result.X := A.X + T * (B.X - A.X);
    Result.Y := A.Y + T * (B.Y - A.Y);
    Result.Z := AThr;
  end;

begin
  N := Length(APoly);
  SetLength(Result, N * 2);
  Cnt := 0;
  for I := 0 to N - 1 do
  begin
    A := APoly[I];
    B := APoly[(I + 1) mod N];
    if AKeepAbove then
    begin
      InA := A.Z >= AThr;
      InB := B.Z >= AThr;
    end
    else
    begin
      InA := A.Z <= AThr;
      InB := B.Z <= AThr;
    end;
    if InB then
    begin
      if not InA then
      begin
        Result[Cnt] := Cross;
        Inc(Cnt);
      end;
      Result[Cnt] := B;
      Inc(Cnt);
    end
    else if InA then
    begin
      Result[Cnt] := Cross;
      Inc(Cnt);
    end;
  end;
  SetLength(Result, Cnt);
end;

procedure TContourCtrl.DrawTriangle(ARenderer: TChartRenderer; const AV0, AV1, AV2: TContourVertex;
  ALines: Boolean);
var
  Lo, Hi, T: Double;
  B, BLo, BHi, I, N: Integer;
  Poly: TContourPoly;
  Pts: TArray<TPointF>;
  Q: array[0..1] of TPointF;
  Col: TColor;
  V: array[0..2] of TContourVertex;
begin
  Lo := Min(AV0.Z, Min(AV1.Z, AV2.Z));
  Hi := Max(AV0.Z, Max(AV1.Z, AV2.Z));
  BLo := BandOf(Lo);
  BHi := BandOf(Hi);
  if BHi < 1 then Exit;
  V[0] := AV0;
  V[1] := AV1;
  V[2] := AV2;
  if not ALines then
  begin
    for B := Max(BLo, 1) to BHi do
    begin
      SetLength(Poly, 3);
      Poly[0] := AV0;
      Poly[1] := AV1;
      Poly[2] := AV2;
      if B > BLo then Poly := ClipSide(Poly, Threshold(B), True);
      if (B < BHi) and (Length(Poly) >= 3) then Poly := ClipSide(Poly, Threshold(B + 1), False);
      if Length(Poly) < 3 then Continue;
      SetLength(Pts, Length(Poly));
      for I := 0 to High(Poly) do
        Pts[I] := PointF(Poly[I].X, Poly[I].Y);
      Col := BandColor(B);
      ARenderer.Polygon(Pts, ChartFill(Col), ChartStroke(Col, 0.6));
    end;
    Exit;
  end;
  Col := ChartBlend(HighColor, clBlack, 0.3);
  for B := Max(BLo + 1, 1) to BHi do
  begin
    T := Threshold(B);
    N := 0;
    for I := 0 to 2 do
      if (V[I].Z < T) <> (V[(I + 1) mod 3].Z < T) then
      begin
        if N < 2 then
          Q[N] := PointF(V[I].X + (T - V[I].Z) / (V[(I + 1) mod 3].Z - V[I].Z) * (V[(I + 1) mod 3].X - V[I].X),
            V[I].Y + (T - V[I].Z) / (V[(I + 1) mod 3].Z - V[I].Z) * (V[(I + 1) mod 3].Y - V[I].Y));
        Inc(N);
      end;
    if N = 2 then ARenderer.Line(Q[0].X, Q[0].Y, Q[1].X, Q[1].Y, ChartStroke(Col, 1, 200));
  end;
end;

procedure TContourCtrl.DrawCell(ARenderer: TChartRenderer; AI, AJ: Integer; ALines: Boolean);
var
  A, B, C, D: TContourVertex;
begin
  A := NodeAt(AI, AJ);
  B := NodeAt(AI + 1, AJ);
  C := NodeAt(AI + 1, AJ + 1);
  D := NodeAt(AI, AJ + 1);
  DrawTriangle(ARenderer, A, B, C, ALines);
  DrawTriangle(ARenderer, A, C, D, ALines);
end;

procedure TContourCtrl.DrawScale(ARenderer: TChartRenderer);
var
  W, TH, X, Y: Single;
  TxtLo, TxtHi: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  TxtLo := FormatFloat('0', 100 / (FLevels + 1)) + ' %';
  TxtHi := '100 %';
  W := 90;
  X := FPlot.Right - W - 10;
  Y := FPlot.Top + 8;
  ARenderer.RoundRect(X - 6, Y - 4, W + 12, TH + 22, 5, ChartFill(ColorBackCenter, 215), ChartStroke(ColorBorder, 1, 120));
  ARenderer.GradientRect(X, Y, W, 8, LowColor, HighColor, 255, False, NoStroke);
  ARenderer.Text(X, Y + 10, TxtLo, Font, Font.Color);
  ARenderer.Text(X + W - ARenderer.TextWidth(TxtHi, Font), Y + 10, TxtHi, Font, Font.Color);
end;

procedure TContourCtrl.DrawXY(ARenderer: TChartRenderer);
var
  I, J, K: Integer;
  P: TPointF;
  Col: TColor;
begin
  if (FGX >= 2) and (FGY >= 2) and (FZMax > 0) then
  begin
    if FFillBands then
      for J := 0 to FGY - 2 do
        for I := 0 to FGX - 2 do
          DrawCell(ARenderer, I, J, False);
    if FShowLines then
      for J := 0 to FGY - 2 do
        for I := 0 to FGX - 2 do
          DrawCell(ARenderer, I, J, True);
  end;
  if FShowPoints then
    for K := 0 to FItems.Count - 1 do
    begin
      if not FItems[K].Visible then Continue;
      Col := FItems[K].Color;
      for I := 0 to FItems[K].DataCount - 1 do
      begin
        P := PointAt(XPix(FItems[K][I].X), ValuePix(FItems[K][I].Y));
        DrawMarker(ARenderer, msCircle, P.X, P.Y, 3, Col, ChartBlend(Col, clBlack, 0.3), 170);
      end;
    end;
  if FShowScale and (FZMax > 0) then DrawScale(ARenderer);
end;

function TContourCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, J: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (FGX < 2) or (FZMax <= 0) or not PlotContains(AX, AY) then Exit;
  I := EnsureRange(Round((AX - FPlot.Left) / (FPlot.Right - FPlot.Left) * (FGX - 1)), 0, FGX - 1);
  J := EnsureRange(Round((AY - FPlot.Top) / (FPlot.Bottom - FPlot.Top) * (FGY - 1)), 0, FGY - 1);
  ASub := BandOf(FGrid[J * FGX + I]);
  if ASub < 1 then
  begin
    ASub := -1;
    Exit;
  end;
  AIdx := FirstVisible;
  Result := AIdx >= 0;
end;

function TContourCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  if ASub >= 1 then
    Result := 'Niveau ' + IntToStr(ASub) + '/' + IntToStr(FLevels) + ' : densite >= ' +
      FormatFloat('0.#', 100 * ASub / (FLevels + 1)) + ' % du maximum'
  else
    Result := FItems[AIdx].DisplayName;
end;

end.
