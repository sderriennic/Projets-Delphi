{******************************************************************************
 * Dergen.Chart.Voronoi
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
unit Dergen.Chart.Voronoi;

{ TVoronoiCtrl - diagramme de Voronoi (Delphi 10.2) base sur Dergen.Chart.Base
  Items : sites TVoronoiItem (X, Y en unites de donnees, Value pour la coloration)
  Cellules calculees par decoupage de demi-plans (exact, adapte jusqu'a quelques centaines de sites)
  Extras : triangulation de Delaunay (voisins), relaxation de Lloyd, remplissage aleatoire }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TVoronoiColorMode = (vcItem, vcValue);

  TVoronoiItem = class(TChartItem)
  private
    FX, FY, FValue: Double;
    FSize: Integer;
    procedure SetX(const AValue: Double);
    procedure SetY(const AValue: Double);
    procedure SetValue(const AValue: Double);
    procedure SetSize(AValue: Integer);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property X: Double read FX write SetX;
    property Y: Double read FY write SetY;
    property Value: Double read FValue write SetValue;
    property Size: Integer read FSize write SetSize default 6;
  end;

  TVoronoiItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TVoronoiItem;
    procedure SetItem(AIndex: Integer; AValue: TVoronoiItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TVoronoiItem;
    property Items[Index: Integer]: TVoronoiItem read GetItem write SetItem; default;
  end;

  TVoronoiCell = record
    Poly: TArray<TPointF>;
    Tags: TArray<Integer>;   // index du site voisin de chaque arete (-1 = bord)
  end;

  TVoronoiCtrl = class(TChartBase)
  private
    FItems: TVoronoiItems;
    FCells: TArray<TVoronoiCell>;
    FPlot: TRect;
    FXMin, FXMax, FYMin, FYMax: Double;
    FEffXMin, FEffXMax, FEffYMin, FEffYMax: Double;
    FAutoRange, FShowCellBorders, FShowSites, FShowDelaunay: Boolean;
    FColorMode: TVoronoiColorMode;
    FColorLow, FColorHigh: TColor;
    FShowScale: Boolean;
    FCellOpacity, FCellBorderWidth: Integer;
    FRangeFormat: string;
    procedure SetItems(AValue: TVoronoiItems);
    procedure SetXMin(const AValue: Double);
    procedure SetXMax(const AValue: Double);
    procedure SetYMin(const AValue: Double);
    procedure SetYMax(const AValue: Double);
    procedure SetAutoRange(AValue: Boolean);
    procedure SetShowCellBorders(AValue: Boolean);
    procedure SetShowSites(AValue: Boolean);
    procedure SetShowDelaunay(AValue: Boolean);
    procedure SetColorMode(AValue: TVoronoiColorMode);
    procedure SetShowScale(AValue: Boolean);
    function ScaleVisible: Boolean;
    procedure SetColorLow(AValue: TColor);
    procedure SetColorHigh(AValue: TColor);
    function LowColor: TColor;
    function HighColor: TColor;
    procedure SetCellOpacity(AValue: Integer);
    procedure SetCellBorderWidth(AValue: Integer);
    procedure SetRangeFormat(const AValue: string);
    procedure DataToPixel(AX, AY: Double; out APX, APY: Single);
    procedure PixelToData(APX, APY: Double; out AX, AY: Double);
    procedure ComputeCells;
    function CellColor(AT: TVoronoiItem; AVMin, AVMax: Double): TColor;
    procedure ValueRange(out AVMin, AVMax: Double);
  protected
    function ItemsCollection: TCollection; override;
    procedure DoLayout; override;
    procedure BeforeRender; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
    procedure ItemsChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AX, AY: Double; const ACaption: string = '';
      AColor: TColor = clNone): TVoronoiItem;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    procedure AddRandomItems(ACount: Integer; ASeed: Integer = 0);
    procedure Relax(AIterations: Integer = 1);
  published
    property Items: TVoronoiItems read FItems write SetItems;
    property XMin: Double read FXMin write SetXMin;
    property XMax: Double read FXMax write SetXMax;
    property YMin: Double read FYMin write SetYMin;
    property YMax: Double read FYMax write SetYMax;
    property AutoRange: Boolean read FAutoRange write SetAutoRange;
    property RangeFormat: string read FRangeFormat write SetRangeFormat;
    property ColorMode: TVoronoiColorMode read FColorMode write SetColorMode;
    property ColorLow: TColor read FColorLow write SetColorLow;
    property ColorHigh: TColor read FColorHigh write SetColorHigh;
    property ShowScale: Boolean read FShowScale write SetShowScale default True;
    property CellOpacity: Integer read FCellOpacity write SetCellOpacity;
    property ShowCellBorders: Boolean read FShowCellBorders write SetShowCellBorders;
    property CellBorderWidth: Integer read FCellBorderWidth write SetCellBorderWidth;
    property ShowSites: Boolean read FShowSites write SetShowSites;
    property ShowDelaunay: Boolean read FShowDelaunay write SetShowDelaunay;
  end;


implementation



{ TVoronoiItem }

constructor TVoronoiItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FSize := 6;
end;

procedure TVoronoiItem.Assign(ASource: TPersistent);
begin
  if ASource is TVoronoiItem then
  begin
    FX := TVoronoiItem(ASource).FX;
    FY := TVoronoiItem(ASource).FY;
    FValue := TVoronoiItem(ASource).FValue;
    FSize := TVoronoiItem(ASource).FSize;
  end;
  inherited Assign(ASource);
end;

procedure TVoronoiItem.SetX(const AValue: Double);
begin
  FX := AValue;
  Changed(False);
end;

procedure TVoronoiItem.SetY(const AValue: Double);
begin
  FY := AValue;
  Changed(False);
end;

procedure TVoronoiItem.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

procedure TVoronoiItem.SetSize(AValue: Integer);
begin
  FSize := EnsureRange(AValue, 2, 40);
  Changed(False);
end;

{ TVoronoiItems }

constructor TVoronoiItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TVoronoiItem);
end;

function TVoronoiItems.Add: TVoronoiItem;
begin
  Result := TVoronoiItem(inherited Add);
end;

function TVoronoiItems.GetItem(AIndex: Integer): TVoronoiItem;
begin
  Result := TVoronoiItem(inherited GetItem(AIndex));
end;

procedure TVoronoiItems.SetItem(AIndex: Integer; AValue: TVoronoiItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TVoronoiCtrl }

constructor TVoronoiCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TVoronoiItems.Create(Self);
  Width := 360;
  Height := 300;
  FXMin := 0;
  FXMax := 100;
  FYMin := 0;
  FYMax := 100;
  FEffXMax := 1;
  FEffYMax := 1;
  FAutoRange := False;
  FRangeFormat := '0.##';
  FColorMode := vcItem;
  FShowScale := True;
  FColorLow := clNone;
  FColorHigh := clNone;
  FCellOpacity := 55;
  FCellBorderWidth := 1;
  FShowCellBorders := True;
  FShowSites := True;
  FShowDelaunay := False;
  ColorBackCenter := $00FFFFFF;
  ColorBorder := $00606060;
  ColorGrid := $00D0D0D0;
  ColorSelection := $0000A0FF;
  ShowItemLabels := True;
end;

destructor TVoronoiCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TVoronoiCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TVoronoiCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TVoronoiCtrl.SetItems(AValue: TVoronoiItems);
begin
  FItems.Assign(AValue);
end;

procedure TVoronoiCtrl.SetXMin(const AValue: Double);
begin
  FXMin := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetXMax(const AValue: Double);
begin
  FXMax := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetYMin(const AValue: Double);
begin
  FYMin := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetYMax(const AValue: Double);
begin
  FYMax := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetAutoRange(AValue: Boolean);
begin
  FAutoRange := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetShowCellBorders(AValue: Boolean);
begin
  FShowCellBorders := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetShowSites(AValue: Boolean);
begin
  FShowSites := AValue;
  Invalidate;
end;

procedure TVoronoiCtrl.SetShowDelaunay(AValue: Boolean);
begin
  FShowDelaunay := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetShowScale(AValue: Boolean);
begin
  FShowScale := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TVoronoiCtrl.ScaleVisible: Boolean;
begin
  Result := FShowScale and (FColorMode = vcValue);
end;

procedure TVoronoiCtrl.SetColorMode(AValue: TVoronoiColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

{ clNone = automatique : 1re couleur de la palette du diagramme (valeur haute), valeur basse proche du fond }
function TVoronoiCtrl.HighColor: TColor;
begin
  if FColorHigh = clNone then Result := PaletteColor(0) else Result := FColorHigh;
end;

function TVoronoiCtrl.LowColor: TColor;
begin
  if FColorLow = clNone then Result := Blend(ColorBackCenter, HighColor, 0.18) else Result := FColorLow;
end;

procedure TVoronoiCtrl.SetColorLow(AValue: TColor);
begin
  FColorLow := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetColorHigh(AValue: TColor);
begin
  FColorHigh := AValue;
  Redraw;
end;

procedure TVoronoiCtrl.SetCellOpacity(AValue: Integer);
begin
  FCellOpacity := EnsureRange(AValue, 0, 100);
  Redraw;
end;

procedure TVoronoiCtrl.SetCellBorderWidth(AValue: Integer);
begin
  FCellBorderWidth := EnsureRange(AValue, 0, 10);
  Redraw;
end;

procedure TVoronoiCtrl.SetRangeFormat(const AValue: string);
begin
  FRangeFormat := AValue;
  Redraw;
end;

function TVoronoiCtrl.AddItem(AX, AY: Double; const ACaption: string;
  AColor: TColor): TVoronoiItem;
begin
  Result := FItems.Add;
  Result.X := AX;
  Result.Y := AY;
  Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TVoronoiCtrl.AddRandomItems(ACount: Integer; ASeed: Integer);
var
  I: Integer;
  T: TVoronoiItem;
begin
  if ASeed <> 0 then RandSeed := ASeed else Randomize;
  BeginUpdate;
  try
    I := 0;
    while I < ACount do
    begin
      Inc(I);
      T := FItems.Add;
      T.X := FXMin + Random * (FXMax - FXMin);
      T.Y := FYMin + Random * (FYMax - FYMin);
      T.Value := Random * 100;
    end;
  finally
    EndUpdate;
  end;
end;

{ ---- geometrie ---- }

procedure TVoronoiCtrl.BeforeRender;
var
  I: Integer;
  T: TVoronoiItem;
  X0, X1, Y0, Y1, PX, PY: Double;
  Has: Boolean;
begin
  if FAutoRange then
  begin
    Has := False;
    X0 := 0; X1 := 0; Y0 := 0; Y1 := 0;
    for I := 0 to FItems.Count - 1 do
    begin
      T := FItems[I];
      if not T.Visible then Continue;
      if not Has then
      begin
        X0 := T.X; X1 := T.X; Y0 := T.Y; Y1 := T.Y;
        Has := True;
      end
      else
      begin
        X0 := Min(X0, T.X); X1 := Max(X1, T.X);
        Y0 := Min(Y0, T.Y); Y1 := Max(Y1, T.Y);
      end;
    end;
    if not Has then
    begin
      X0 := 0; X1 := 100; Y0 := 0; Y1 := 100;
    end;
    PX := Max((X1 - X0) * 0.08, 1e-6);
    PY := Max((Y1 - Y0) * 0.08, 1e-6);
    X0 := X0 - PX; X1 := X1 + PX;
    Y0 := Y0 - PY; Y1 := Y1 + PY;
  end
  else
  begin
    X0 := FXMin; X1 := FXMax; Y0 := FYMin; Y1 := FYMax;
  end;
  if X1 <= X0 then X1 := X0 + 1;
  if Y1 <= Y0 then Y1 := Y0 + 1;
  if (X0 <> FEffXMin) or (X1 <> FEffXMax) or (Y0 <> FEffYMin) or (Y1 <> FEffYMax) then
  begin
    FEffXMin := X0; FEffXMax := X1;
    FEffYMin := Y0; FEffYMax := Y1;
    FStaticDirty := True;
  end;
end;

procedure TVoronoiCtrl.DoLayout;
var
  L, B, TH, SW: Integer;
  VMin, VMax: Double;
begin
  TH := FRenderer.TextHeight('0', Font);
  SW := 0;
  if ScaleVisible then
  begin
    ValueRange(VMin, VMax);
    SW := 34 + Max(FRenderer.TextWidth(FormatFloat(FRangeFormat, VMin), Font),
                   FRenderer.TextWidth(FormatFloat(FRangeFormat, VMax), Font));
  end;
  L := AreaLeft + 8;
  B := 8;
  if ShowTicks then
  begin
    L := AreaLeft + 14 + Max(FRenderer.TextWidth(FormatFloat(FRangeFormat, FEffYMin), Font),
                  FRenderer.TextWidth(FormatFloat(FRangeFormat, FEffYMax), Font));
    B := 10 + TH;
  end;
  FPlot := Rect(L, FTitleH + 8, Max(AreaRight - 12 - SW, L + 20), Max(ClientHeight - B, FTitleH + 28));
end;

procedure TVoronoiCtrl.DataToPixel(AX, AY: Double; out APX, APY: Single);
begin
  APX := FPlot.Left + (AX - FEffXMin) / (FEffXMax - FEffXMin) * (FPlot.Right - FPlot.Left);
  APY := FPlot.Bottom - (AY - FEffYMin) / (FEffYMax - FEffYMin) * (FPlot.Bottom - FPlot.Top);
end;

procedure TVoronoiCtrl.PixelToData(APX, APY: Double; out AX, AY: Double);
begin
  AX := FEffXMin + (APX - FPlot.Left) / (FPlot.Right - FPlot.Left) * (FEffXMax - FEffXMin);
  AY := FEffYMin + (FPlot.Bottom - APY) / (FPlot.Bottom - FPlot.Top) * (FEffYMax - FEffYMin);
end;

function TVoronoiCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  Prepare;
  PixelToData(AX, AY, AA, AB);
  Result := PtInRect(FPlot, Point(AX, AY));
end;

{ ---- calcul des cellules (decoupage par demi-plans) ---- }

procedure TVoronoiCtrl.ComputeCells;
var
  N, I, J, K, M, K2: Integer;
  SX, SY: TArray<Single>;
  Vis: TArray<Boolean>;
  P, Q: TArray<TPointF>;
  Tg, QT: TArray<Integer>;
  NX, NY, MX, MY, FA, FB, U: Single;
  A, B: TPointF;
  T: Integer;
begin
  N := FItems.Count;
  SetLength(FCells, N);
  SetLength(SX, N);
  SetLength(SY, N);
  SetLength(Vis, N);
  for I := 0 to N - 1 do
  begin
    Vis[I] := FItems[I].Visible;
    DataToPixel(FItems[I].X, FItems[I].Y, SX[I], SY[I]);
    Vis[I] := Vis[I] and (SX[I] >= FPlot.Left) and (SX[I] <= FPlot.Right) and
                         (SY[I] >= FPlot.Top) and (SY[I] <= FPlot.Bottom);
  end;
  for I := 0 to N - 1 do
  begin
    FCells[I].Poly := nil;
    FCells[I].Tags := nil;
    if not Vis[I] then Continue;
    SetLength(P, 4);
    SetLength(Tg, 4);
    P[0].X := FPlot.Left;  P[0].Y := FPlot.Top;
    P[1].X := FPlot.Right; P[1].Y := FPlot.Top;
    P[2].X := FPlot.Right; P[2].Y := FPlot.Bottom;
    P[3].X := FPlot.Left;  P[3].Y := FPlot.Bottom;
    for K := 0 to 3 do Tg[K] := -1;
    for J := 0 to N - 1 do
    begin
      if (J = I) or not Vis[J] then Continue;
      NX := SX[J] - SX[I];
      NY := SY[J] - SY[I];
      if (NX = 0) and (NY = 0) then Continue;
      MX := (SX[I] + SX[J]) / 2;
      MY := (SY[I] + SY[J]) / 2;
      M := Length(P);
      SetLength(Q, 2 * M + 2);
      SetLength(QT, 2 * M + 2);
      K2 := 0;
      for K := 0 to M - 1 do
      begin
        A := P[K];
        B := P[(K + 1) mod M];
        T := Tg[K];
        FA := (A.X - MX) * NX + (A.Y - MY) * NY;
        FB := (B.X - MX) * NX + (B.Y - MY) * NY;
        if FA <= 0 then
        begin
          Q[K2] := A;
          QT[K2] := T;
          Inc(K2);
          if FB > 0 then
          begin
            U := FA / (FA - FB);
            Q[K2].X := A.X + (B.X - A.X) * U;
            Q[K2].Y := A.Y + (B.Y - A.Y) * U;
            QT[K2] := J;
            Inc(K2);
          end;
        end
        else if FB <= 0 then
        begin
          U := FA / (FA - FB);
          Q[K2].X := A.X + (B.X - A.X) * U;
          Q[K2].Y := A.Y + (B.Y - A.Y) * U;
          QT[K2] := T;
          Inc(K2);
        end;
      end;
      P := Copy(Q, 0, K2);
      Tg := Copy(QT, 0, K2);
      if K2 < 3 then Break;
    end;
    if Length(P) >= 3 then
    begin
      FCells[I].Poly := P;
      FCells[I].Tags := Tg;
    end;
  end;
end;

procedure TVoronoiCtrl.Relax(AIterations: Integer);
var
  It, I, K, M: Integer;
  Ar, CX, CY, Cr, DX, DY: Double;
  P: TArray<TPointF>;
  A, B: TPointF;
begin
  BeginUpdate;
  try
    It := 0;
    while It < AIterations do
    begin
      Inc(It);
      Prepare;
      ComputeCells;
      for I := 0 to FItems.Count - 1 do
      begin
        P := FCells[I].Poly;
        M := Length(P);
        if M < 3 then Continue;
        Ar := 0; CX := 0; CY := 0;
        for K := 0 to M - 1 do
        begin
          A := P[K];
          B := P[(K + 1) mod M];
          Cr := A.X * B.Y - B.X * A.Y;
          Ar := Ar + Cr;
          CX := CX + (A.X + B.X) * Cr;
          CY := CY + (A.Y + B.Y) * Cr;
        end;
        if Abs(Ar) < 1e-9 then Continue;
        CX := CX / (3 * Ar);
        CY := CY / (3 * Ar);
        PixelToData(CX, CY, DX, DY);
        FItems[I].X := DX;
        FItems[I].Y := DY;
      end;
    end;
  finally
    EndUpdate;
  end;
end;

{ ---- rendu ---- }

procedure TVoronoiCtrl.ValueRange(out AVMin, AVMax: Double);
var
  I: Integer;
  Has: Boolean;
begin
  AVMin := 0;
  AVMax := 0;
  Has := False;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      if not Has then
      begin
        AVMin := FItems[I].Value;
        AVMax := AVMin;
        Has := True;
      end
      else
      begin
        AVMin := Min(AVMin, FItems[I].Value);
        AVMax := Max(AVMax, FItems[I].Value);
      end;
    end;
end;

function TVoronoiCtrl.CellColor(AT: TVoronoiItem; AVMin, AVMax: Double): TColor;
begin
  if FColorMode = vcValue then
  begin
    if AVMax > AVMin then
      Result := Blend(LowColor, HighColor, (AT.Value - AVMin) / (AVMax - AVMin))
    else
      Result := LowColor;
  end
  else
    Result := AT.Color;
end;

procedure TVoronoiCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, J, K, TH, TW: Integer;
  VMin, VMax, V: Double;
  PX, PY, QX, QY: Single;
  Txt: string;
  Cell: TVoronoiCell;
  GS: TChartStroke;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Right - FPlot.Left, FPlot.Bottom - FPlot.Top,
    BackFill, NoStroke);
  ComputeCells;
  ValueRange(VMin, VMax);
  for I := 0 to FItems.Count - 1 do
  begin
    Cell := FCells[I];
    if Length(Cell.Poly) < 3 then Continue;
    ARenderer.Polygon(Cell.Poly, ChartFill(CellColor(FItems[I], VMin, VMax),
      Round(255 * FCellOpacity / 100)), NoStroke);
  end;
  if ShowTicks then
  begin
    if DashedGrid then GS := ChartStroke(ColorGrid, 1, 130, cdDot)
    else GS := ChartStroke(ColorGrid, 1, 130);
    for K := 0 to 4 do
    begin
      PX := FPlot.Left + (FPlot.Right - FPlot.Left) * K / 4;
      PY := FPlot.Top + (FPlot.Bottom - FPlot.Top) * K / 4;
      ARenderer.Line(PX, FPlot.Top, PX, FPlot.Bottom, GS);
      ARenderer.Line(FPlot.Left, PY, FPlot.Right, PY, GS);
    end;
  end;
  if FShowCellBorders and (FCellBorderWidth > 0) then
    for I := 0 to FItems.Count - 1 do
      if Length(FCells[I].Poly) >= 3 then
        ARenderer.Polygon(FCells[I].Poly, NoFill, ChartStroke(ColorBorder, FCellBorderWidth, 200));
  if FShowDelaunay then
  begin
    GS := ChartStroke(ColorBorder, 1, 150, cdDash);
    for I := 0 to FItems.Count - 1 do
      for K := 0 to Length(FCells[I].Tags) - 1 do
      begin
        J := FCells[I].Tags[K];
        if J > I then
        begin
          DataToPixel(FItems[I].X, FItems[I].Y, PX, PY);
          DataToPixel(FItems[J].X, FItems[J].Y, QX, QY);
          ARenderer.Line(PX, PY, QX, QY, GS);
        end;
      end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Right - FPlot.Left, FPlot.Bottom - FPlot.Top,
      NoFill, ChartStroke(ColorBorder, BorderWidth));

  if ShowTicks then
  begin
    TH := ARenderer.TextHeight('0', Font);
    for K := 0 to 4 do
    begin
      V := FEffXMin + (FEffXMax - FEffXMin) * K / 4;
      Txt := FormatFloat(FRangeFormat, V);
      TW := ARenderer.TextWidth(Txt, Font);
      ARenderer.Text(FPlot.Left + (FPlot.Right - FPlot.Left) * K / 4 - TW / 2, FPlot.Bottom + 4,
        Txt, Font, Font.Color);
      V := FEffYMin + (FEffYMax - FEffYMin) * K / 4;
      Txt := FormatFloat(FRangeFormat, V);
      TW := ARenderer.TextWidth(Txt, Font);
      ARenderer.Text(FPlot.Left - TW - 5, FPlot.Bottom - (FPlot.Bottom - FPlot.Top) * K / 4 - TH / 2,
        Txt, Font, Font.Color);
    end;
  end;
  if ScaleVisible then
  begin
    TH := ARenderer.TextHeight('0', Font);
    PX := FPlot.Right + 12;
    for K := 0 to 39 do
    begin
      PY := FPlot.Top + (FPlot.Bottom - FPlot.Top) * K / 40;
      ARenderer.Rectangle(PX, PY, 14, (FPlot.Bottom - FPlot.Top) / 40 + 0.6,
        ChartFill(Blend(HighColor, LowColor, (K + 0.5) / 40), Round(255 * FCellOpacity / 100)), NoStroke);
    end;
    ARenderer.Rectangle(PX, FPlot.Top, 14, FPlot.Bottom - FPlot.Top, NoFill, ChartStroke(ColorBorder, 1));
    ARenderer.Text(PX + 18, FPlot.Top - TH / 2, FormatFloat(FRangeFormat, VMax), Font, Font.Color);
    ARenderer.Text(PX + 18, FPlot.Bottom - TH / 2, FormatFloat(FRangeFormat, VMin), Font, Font.Color);
  end;
end;

procedure TVoronoiCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  I, TH: Integer;
  X, Y, PX: Single;
  VMin, VMax: Double;
  T: TVoronoiItem;

  procedure Highlight(AIdx: Integer; AFill: Boolean; AColor: TColor; AWidth: Single);
  begin
    if (AIdx < 0) or (AIdx >= Length(FCells)) then Exit;
    if Length(FCells[AIdx].Poly) < 3 then Exit;
    if AFill then
      ARenderer.Polygon(FCells[AIdx].Poly, ChartFill(clWhite, 70), ChartStroke(AColor, AWidth))
    else
      ARenderer.Polygon(FCells[AIdx].Poly, NoFill, ChartStroke(AColor, AWidth));
  end;

begin
  if FHoverIdx <> FSelIdx then
    Highlight(FHoverIdx, True, ColorBorder, 2);
  Highlight(FSelIdx, False, ColorSelection, 3);
  { echelle de couleurs : repere de la valeur de la cellule survolee (ou selectionnee) }
  I := FHoverIdx;
  if I < 0 then I := FSelIdx;
  if ScaleVisible and (FColorMode = vcValue) and (I >= 0) and (I < FItems.Count) then
  begin
    ValueRange(VMin, VMax);
    if VMax > VMin then
      Y := FPlot.Bottom - (FPlot.Bottom - FPlot.Top) * EnsureRange((FItems[I].Value - VMin) / (VMax - VMin), 0, 1)
    else
      Y := FPlot.Bottom;
    PX := FPlot.Right + 12;
    TH := ARenderer.TextHeight('0', Font);
    ARenderer.Line(PX - 4, Y, PX + 18, Y, ChartStroke(ColorSelection, 2.5));
    ARenderer.LabelText(PX + 22, Y - TH / 2, FormatFloat(FRangeFormat, FItems[I].Value), Font, Font.Color);
  end;
  if FShowSites then
    for I := 0 to FItems.Count - 1 do
    begin
      T := FItems[I];
      if not T.Visible then Continue;
      DataToPixel(T.X, T.Y, X, Y);
      if (X < FPlot.Left) or (X > FPlot.Right) or (Y < FPlot.Top) or (Y > FPlot.Bottom) then
        Continue;
      ARenderer.Marker(msCircle, X, Y, T.Size, ColorBorder, clWhite);
    end;

  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('0', Font);
    for I := 0 to FItems.Count - 1 do
    begin
      T := FItems[I];
      if (not T.Visible) or (T.Caption = '') then Continue;
      DataToPixel(T.X, T.Y, X, Y);
      if (X < FPlot.Left) or (X > FPlot.Right) or (Y < FPlot.Top) or (Y > FPlot.Bottom) then
        Continue;
      ARenderer.LabelText(X + T.Size div 2 + 4, Y - TH / 2, T.Caption, Font, Font.Color);
    end;
  end;
end;

function TVoronoiCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  PX, PY: Single;
  D, Best: Single;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  Prepare;
  if not PtInRect(FPlot, Point(AX, AY)) then Exit;
  Best := MaxSingle;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    DataToPixel(FItems[I].X, FItems[I].Y, PX, PY);
    D := Sqr(AX - PX) + Sqr(AY - PY);
    if D < Best then
    begin
      Best := D;
      AIdx := I;
      Result := True;
    end;
  end;
end;

function TVoronoiCtrl.HoverText(AIdx, ASub: Integer): string;
var
  T: TVoronoiItem;
begin
  T := FItems[AIdx];
  Result := Format('%s  -  x = %s ; y = %s ; v = %s', [T.DisplayName,
    FormatFloat('0.###', T.X), FormatFloat('0.###', T.Y), FormatFloat('0.###', T.Value)]);
end;

end.
