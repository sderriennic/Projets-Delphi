{******************************************************************************
 * Dergen.Chart.Bubble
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
unit Dergen.Chart.Bubble;

{ TBubbleCtrl - nuage de bulles (bubble chart) (Delphi 10.2), base sur Dergen.Chart.XY
  Items : series de points (TBubbleSeries) ; AddItem(ACaption, AColor) puis AddPoint(X, Y, Taille, Libelle)
  Chaque point = une bulle : position (X, Y), taille = 3e variable, couleur = celle de la serie
  SizeMode : bsArea (surface proportionnelle a la valeur, par defaut) ou bsDiameter
  MinBubbleSize / MaxBubbleSize : diametres en pixels (la plus grande valeur donne MaxBubbleSize)
  SizeTitle : nom de la variable de taille, rappele dans la zone Reperes de la legende
  FillOpacity : transparence des bulles (elles peuvent se chevaucher) ; les plus grosses sont
  dessinees en premier
  Orientation : coVertical (X horizontal) ou coHorizontal (X vertical)
  Survol : Idx = serie, Sub = indice du point }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  System.Generics.Defaults,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.XY;

type
  TBubbleSizeMode = (bsArea, bsDiameter);

  TBubblePoint = record
    X, Y, Size: Double;
    Caption: string;
  end;

  TBubbleSeries = class(TChartItem)
  private
    FPoints: TList<TBubblePoint>;
    function GetPoint(AIndex: Integer): TBubblePoint;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddPoint(const AX, AY, ASize: Double; const ACaption: string = ''): Integer;
    property Points[I: Integer]: TBubblePoint read GetPoint; default;
  end;

  TBubbleItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TBubbleSeries;
    procedure SetItem(AIndex: Integer; AValue: TBubbleSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TBubbleSeries;
    property Items[Index: Integer]: TBubbleSeries read GetItem write SetItem; default;
  end;

  TBubbleRef = record
    Series, Point: Integer;
    Size: Double;
  end;

  TBubbleCtrl = class(TXYChart)
  private
    FItems: TBubbleItems;
    FSizeMode: TBubbleSizeMode;
    FMinSize, FMaxSize, FFillOpacity: Integer;
    FSizeTitle: string;
    FDirty: Boolean;
    FOrder: TArray<TBubbleRef>;        // du plus gros au plus petit
    FMaxValue: Double;
    procedure SetItems(AValue: TBubbleItems);
    procedure SetSizeMode(AValue: TBubbleSizeMode);
    procedure SetMinSize(AValue: Integer);
    procedure SetMaxSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetSizeTitle(const AValue: string);
    procedure Build;
    function Diameter(const ASize: Double): Single;
    function CenterOf(const ARef: TBubbleRef): TPointF;
    procedure Range(AY: Boolean; out ALo, AHi: Double);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure CollectNotes(var ANotes: TArray<TChartNote>); override;
    procedure XDataRange(out ALo, AHi: Double); override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure DrawXY(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TBubbleSeries;
  published
    property Items: TBubbleItems read FItems write SetItems;
    property SizeMode: TBubbleSizeMode read FSizeMode write SetSizeMode default bsArea;
    property MinBubbleSize: Integer read FMinSize write SetMinSize default 8;
    property MaxBubbleSize: Integer read FMaxSize write SetMaxSize default 56;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 60;
    property SizeTitle: string read FSizeTitle write SetSizeTitle;
    property RangeFormat;
    property RangeUnit;
  end;

implementation

{ TBubbleSeries }

constructor TBubbleSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FPoints := TList<TBubblePoint>.Create;
  FColor := ChartItemColor(Self);
end;

destructor TBubbleSeries.Destroy;
begin
  FPoints.Free;
  inherited Destroy;
end;

procedure TBubbleSeries.Assign(ASource: TPersistent);
begin
  if ASource is TBubbleSeries then
  begin
    FPoints.Clear;
    FPoints.AddRange(TBubbleSeries(ASource).FPoints);
  end;
  inherited Assign(ASource);
end;

procedure TBubbleSeries.ClearData;
begin
  FPoints.Clear;
  Changed(False);
end;

function TBubbleSeries.DataCount: Integer;
begin
  Result := FPoints.Count;
end;

function TBubbleSeries.GetPoint(AIndex: Integer): TBubblePoint;
begin
  Result := FPoints[AIndex];
end;

function TBubbleSeries.AddPoint(const AX, AY, ASize: Double; const ACaption: string): Integer;
var
  P: TBubblePoint;
begin
  P.X := AX;
  P.Y := AY;
  P.Size := ASize;
  P.Caption := ACaption;
  Result := FPoints.Add(P);
  Changed(False);
end;

{ TBubbleItems }

constructor TBubbleItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TBubbleSeries);
end;

function TBubbleItems.Add: TBubbleSeries;
begin
  Result := TBubbleSeries(inherited Add);
end;

function TBubbleItems.GetItem(AIndex: Integer): TBubbleSeries;
begin
  Result := TBubbleSeries(inherited GetItem(AIndex));
end;

procedure TBubbleItems.SetItem(AIndex: Integer; AValue: TBubbleSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TBubbleCtrl }

constructor TBubbleCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TBubbleItems.Create(Self);
  FMinSize := 8;
  FMaxSize := 56;
  FFillOpacity := 60;
  FDirty := True;
end;

destructor TBubbleCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TBubbleCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TBubbleCtrl.SetItems(AValue: TBubbleItems);
begin
  FItems.Assign(AValue);
end;

function TBubbleCtrl.AddItem(const ACaption: string; AColor: TColor): TBubbleSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TBubbleCtrl.SetSizeMode(AValue: TBubbleSizeMode);
begin
  FSizeMode := AValue;
  Redraw;
end;

procedure TBubbleCtrl.SetMinSize(AValue: Integer);
begin
  FMinSize := EnsureRange(AValue, 2, 100);
  Redraw;
end;

procedure TBubbleCtrl.SetMaxSize(AValue: Integer);
begin
  FMaxSize := EnsureRange(AValue, 6, 200);
  Redraw;
end;

procedure TBubbleCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TBubbleCtrl.SetSizeTitle(const AValue: string);
begin
  FSizeTitle := AValue;
  Redraw;
end;

procedure TBubbleCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TBubbleCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
begin
  if FSizeTitle <> '' then AddNote(ANotes, 'Taille : ' + FSizeTitle, clGray, nkBand);
end;

{ liste des bulles triee de la plus grosse a la plus petite }
procedure TBubbleCtrl.Build;
var
  G, P, N: Integer;
  S: Double;
begin
  FDirty := False;
  SetLength(FOrder, 0);
  FMaxValue := 0;
  N := 0;
  for G := 0 to FItems.Count - 1 do
  begin
    if not FItems[G].Visible then Continue;
    for P := 0 to FItems[G].DataCount - 1 do
    begin
      S := FItems[G][P].Size;
      if IsNaN(S) or (S <= 0) then Continue;
      SetLength(FOrder, N + 1);
      FOrder[N].Series := G;
      FOrder[N].Point := P;
      FOrder[N].Size := S;
      Inc(N);
      FMaxValue := Max(FMaxValue, S);
    end;
  end;
  if N > 1 then
    TArray.Sort<TBubbleRef>(FOrder, TComparer<TBubbleRef>.Construct(
      function(const A, B: TBubbleRef): Integer
      begin
        Result := CompareValue(B.Size, A.Size);
      end));
end;

procedure TBubbleCtrl.BeforeRender;
begin
  if FDirty then Build;
end;

function TBubbleCtrl.Diameter(const ASize: Double): Single;
var
  T: Double;
begin
  if FMaxValue <= 0 then Exit(FMinSize);
  T := ASize / FMaxValue;
  if FSizeMode = bsArea then T := Sqrt(T);
  Result := Max(FMaxSize * T, Double(FMinSize));
end;

function TBubbleCtrl.CenterOf(const ARef: TBubbleRef): TPointF;
var
  P: TBubblePoint;
begin
  P := FItems[ARef.Series][ARef.Point];
  Result := PointAt(XPix(P.X), ValuePix(P.Y));
end;

{ etendue des donnees en X ou en Y, avec une marge pour que les bulles ne sortent pas du cadre }
procedure TBubbleCtrl.Range(AY: Boolean; out ALo, AHi: Double);
var
  I: Integer;
  V, Pad: Double;
  P: TBubblePoint;
begin
  ALo := 0;
  AHi := 1;
  for I := 0 to High(FOrder) do
  begin
    P := FItems[FOrder[I].Series][FOrder[I].Point];
    if AY then V := P.Y else V := P.X;
    if I = 0 then
    begin
      ALo := V;
      AHi := V;
    end
    else
    begin
      ALo := Min(ALo, V);
      AHi := Max(AHi, V);
    end;
  end;
  Pad := Max((AHi - ALo) * 0.10, 1E-9);
  if AHi - ALo < 1E-12 then Pad := 0.5;
  ALo := ALo - Pad;
  AHi := AHi + Pad;
end;

procedure TBubbleCtrl.XDataRange(out ALo, AHi: Double);
begin
  Range(False, ALo, AHi);
end;

procedure TBubbleCtrl.DataRange(out AMin, AMax: Double);
begin
  Range(True, AMin, AMax);
end;

function TBubbleCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TBubbleCtrl.DrawXY(ARenderer: TChartRenderer);
var
  I: Integer;
  C: TPointF;
  D: Single;
  Col: TColor;
  Cap: string;
  TH: Integer;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to High(FOrder) do
  begin
    Col := FItems[FOrder[I].Series].Color;
    C := CenterOf(FOrder[I]);
    D := Diameter(FOrder[I].Size);
    ARenderer.Ellipse(C.X, C.Y, D / 2, D / 2, ChartFill(Col, Round(FFillOpacity * 2.55)),
      ChartStroke(ChartBlend(Col, clBlack, 0.3), 1.2));
    GlowDot(ARenderer, C.X, C.Y, D / 2, Round(FFillOpacity * 2.55));
    Cap := FItems[FOrder[I].Series][FOrder[I].Point].Caption;
    if ShowItemLabels and (Cap <> '') and (D >= ARenderer.TextWidth(Cap, Font) + 6) and (D >= TH + 2) then
      ARenderer.Text(C.X - ARenderer.TextWidth(Cap, Font) / 2, C.Y - TH / 2, Cap, Font, TextOn(ChartBlend(Col, clWhite, 0.4)));
  end;
end;

procedure TBubbleCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, G, P, I: Integer;
  C: TPointF;
  D: Single;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then
    begin
      G := FSelIdx;
      P := FSelSub;
    end
    else
    begin
      G := FHoverIdx;
      P := FHoverSub;
    end;
    if (G < 0) or (P < 0) then Continue;
    for I := 0 to High(FOrder) do
      if (FOrder[I].Series = G) and (FOrder[I].Point = P) then
      begin
        C := CenterOf(FOrder[I]);
        D := Diameter(FOrder[I].Size);
        ARenderer.Ellipse(C.X, C.Y, D / 2 + 2, D / 2 + 2, NoFill, ChartStroke(ColorSelection, 2.5));
        Break;
      end;
  end;
end;

function TBubbleCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  C: TPointF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  { la plus petite bulle est dessinee en dernier : c'est elle qu'on teste en premier }
  for I := High(FOrder) downto 0 do
  begin
    C := CenterOf(FOrder[I]);
    if Sqr(AX - C.X) + Sqr(AY - C.Y) <= Sqr(Diameter(FOrder[I].Size) / 2 + 2) then
    begin
      AIdx := FOrder[I].Series;
      ASub := FOrder[I].Point;
      Result := True;
      Exit;
    end;
  end;
end;

function TBubbleCtrl.HoverText(AIdx, ASub: Integer): string;
var
  P: TBubblePoint;
begin
  P := FItems[AIdx][ASub];
  Result := FItems[AIdx].DisplayName;
  if P.Caption <> '' then Result := Result + ' - ' + P.Caption;
  Result := Result + ' : x = ' + FormatX(P.X) + ', y = ' + FormatValue(P.Y) + ', taille = ' +
    FormatFloat('0.##', P.Size);
end;

end.
