{******************************************************************************
 * Dergen.Chart.Histogram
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
unit Dergen.Chart.Histogram;

{ THistogramCtrl - histogramme (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : groupes d'echantillons (TDistributionGroup) ; AddItem(ACaption, AColor) puis AddData / SetData
  Les classes (bins) sont communes a tous les groupes : chaque classe est une categorie de l'axe
  BinWidth > 0 : largeur de classe imposee ; sinon BinCount > 0 : nombre de classes ;
  sinon automatique (regle de Sturges, bornes arrondies)
  Normalize : hnCount (effectifs), hnPercent (% de chaque groupe), hnDensity (aire du groupe = 1)
  GroupMode : hmSideBySide (barres cote a cote), hmOverlay (superposees, transparentes), hmStacked (empilees)
  Orientation : coVertical (classes en X) ou coHorizontal (classes en Y)
  Survol : Idx = groupe, Sub = indice de classe }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Stats;

type
  THistogramNormalize = (hnCount, hnPercent, hnDensity);
  THistogramMode = (hmSideBySide, hmOverlay, hmStacked);

  THistogramCtrl = class(TCartesianChart)
  private
    FItems: TDistributionItems;
    FBinCount, FBarWidth, FFillOpacity: Integer;
    FBinWidth: Double;
    FNormalize: THistogramNormalize;
    FGroupMode: THistogramMode;
    FBinFormat: string;
    FDirty: Boolean;
    FEdges: TArray<Double>;                // bornes des classes (N + 1)
    FCount: TArray<TArray<Integer>>;       // groupe -> classe -> effectif brut
    FVal: TArray<TArray<Double>>;          // groupe -> classe -> valeur affichee (selon Normalize)
    FBase: TArray<TArray<Double>>;         // groupe -> classe -> pied de la barre (empilement)
    FVisCount: Integer;
    procedure SetItems(AValue: TDistributionItems);
    procedure SetBinCount(AValue: Integer);
    procedure SetBinWidth(const AValue: Double);
    procedure SetBarWidth(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetNormalize(AValue: THistogramNormalize);
    procedure SetGroupMode(AValue: THistogramMode);
    procedure SetBinFormat(const AValue: string);
    procedure Build;
    function BinNo: Integer;
    function GroupSlot(AG: Integer): Integer;
    function BarRect(AG, AB: Integer): TRectF;
    function BarUsed(AG, AB: Integer): Boolean;
    function BarColor(AG: Integer): TColor;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TDistributionGroup;
    { nombre de classes calcule (apres un premier rendu) }
    function BinCountUsed: Integer;
  published
    property Items: TDistributionItems read FItems write SetItems;
    property BinCount: Integer read FBinCount write SetBinCount default 0;
    property BinWidth: Double read FBinWidth write SetBinWidth;
    property Normalize: THistogramNormalize read FNormalize write SetNormalize default hnCount;
    property GroupMode: THistogramMode read FGroupMode write SetGroupMode default hmSideBySide;
    property BarWidth: Integer read FBarWidth write SetBarWidth default 92;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 80;
    { format des bornes de classes dans les libelles de l'axe }
    property BinFormat: string read FBinFormat write SetBinFormat;
    property RangeFormat;
    property RangeUnit;
  end;

implementation

constructor THistogramCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TDistributionItems.Create(Self);
  FBarWidth := 92;
  FFillOpacity := 80;
  FBinFormat := '0.##';
  FDirty := True;
end;

destructor THistogramCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function THistogramCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure THistogramCtrl.SetItems(AValue: TDistributionItems);
begin
  FItems.Assign(AValue);
end;

function THistogramCtrl.AddItem(const ACaption: string; AColor: TColor): TDistributionGroup;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure THistogramCtrl.SetBinCount(AValue: Integer);
begin
  FBinCount := EnsureRange(AValue, 0, 200);
  FDirty := True;
  Redraw;
end;

procedure THistogramCtrl.SetBinWidth(const AValue: Double);
begin
  FBinWidth := Max(AValue, 0);
  FDirty := True;
  Redraw;
end;

procedure THistogramCtrl.SetBarWidth(AValue: Integer);
begin
  FBarWidth := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure THistogramCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure THistogramCtrl.SetNormalize(AValue: THistogramNormalize);
begin
  FNormalize := AValue;
  FDirty := True;
  Redraw;
end;

procedure THistogramCtrl.SetGroupMode(AValue: THistogramMode);
begin
  FGroupMode := AValue;
  FDirty := True;
  Redraw;
end;

procedure THistogramCtrl.SetBinFormat(const AValue: string);
begin
  FBinFormat := AValue;
  Redraw;
end;

procedure THistogramCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure THistogramCtrl.BeforeRender;
begin
  if FDirty then Build;
end;

{ ---- calcul des classes ---- }

procedure THistogramCtrl.Build;
var
  G, I, B, N, MaxN: Integer;
  Lo, Hi, W, V, Tot, Acc: Double;
  Any: Boolean;
begin
  FDirty := False;
  SetLength(FEdges, 0);
  SetLength(FCount, FItems.Count);
  SetLength(FVal, FItems.Count);
  SetLength(FBase, FItems.Count);
  FVisCount := 0;
  Lo := 0;
  Hi := 1;
  MaxN := 0;
  Any := False;
  for G := 0 to FItems.Count - 1 do
  begin
    FCount[G] := nil;
    FVal[G] := nil;
    FBase[G] := nil;
    if not FItems[G].Visible then Continue;
    Inc(FVisCount);
    if FItems[G].Count = 0 then Continue;
    if not Any then
    begin
      Lo := FItems[G].Minimum;
      Hi := FItems[G].Maximum;
      Any := True;
    end
    else
    begin
      Lo := Min(Lo, FItems[G].Minimum);
      Hi := Max(Hi, FItems[G].Maximum);
    end;
    MaxN := Max(MaxN, FItems[G].Count);
  end;
  if not Any then Exit;
  if Hi - Lo < 1E-12 then
  begin
    Lo := Lo - 0.5;
    Hi := Hi + 0.5;
  end;
  { largeur de classe }
  if FBinWidth > 0 then
    W := FBinWidth
  else if FBinCount > 0 then
    W := (Hi - Lo) / FBinCount
  else
  begin
    N := EnsureRange(Ceil(Log2(MaxN) + 1), 4, 40);
    W := NiceStep((Hi - Lo) / N);
  end;
  if (FBinWidth > 0) or (FBinCount = 0) then
  begin
    Lo := Floor(Lo / W + 1E-9) * W;
    N := Max(Ceil((Hi - Lo) / W - 1E-9), 1);
    { le maximum doit tomber dans la derniere classe }
    if Lo + N * W <= Hi then Inc(N);
  end
  else
    N := FBinCount;
  N := Min(N, 500);
  SetLength(FEdges, N + 1);
  for B := 0 to N do
    FEdges[B] := Lo + B * W;
  for G := 0 to FItems.Count - 1 do
  begin
    if not FItems[G].Visible then Continue;
    SetLength(FCount[G], N);
    SetLength(FVal[G], N);
    SetLength(FBase[G], N);
    for B := 0 to N - 1 do
      FCount[G][B] := 0;
    for I := 0 to FItems[G].DataCount - 1 do
    begin
      V := FItems[G].Data[I];
      if IsNaN(V) then Continue;
      B := EnsureRange(Floor((V - Lo) / W), 0, N - 1);
      Inc(FCount[G][B]);
    end;
    Tot := FItems[G].Count;
    for B := 0 to N - 1 do
    begin
      case FNormalize of
        hnPercent: if Tot > 0 then FVal[G][B] := 100 * FCount[G][B] / Tot else FVal[G][B] := 0;
        hnDensity: if Tot > 0 then FVal[G][B] := FCount[G][B] / (Tot * W) else FVal[G][B] := 0;
      else
        FVal[G][B] := FCount[G][B];
      end;
      FBase[G][B] := 0;
    end;
  end;
  { empilement : le pied d'une barre est la somme des groupes precedents }
  if FGroupMode = hmStacked then
    for B := 0 to N - 1 do
    begin
      Acc := 0;
      for G := 0 to FItems.Count - 1 do
        if FItems[G].Visible and (B < Length(FVal[G])) then
        begin
          FBase[G][B] := Acc;
          Acc := Acc + FVal[G][B];
        end;
    end;
end;

function THistogramCtrl.BinNo: Integer;
begin
  Result := Max(Length(FEdges) - 1, 0);
end;

function THistogramCtrl.BinCountUsed: Integer;
begin
  Result := BinNo;
end;

function THistogramCtrl.CategoryCount: Integer;
begin
  Result := Max(BinNo, 1);
end;

function THistogramCtrl.CategoryLabel(AIndex: Integer): string;
begin
  if AIndex < BinNo then
    Result := FormatFloat(FBinFormat, FEdges[AIndex]) + '-' + FormatFloat(FBinFormat, FEdges[AIndex + 1])
  else
    Result := '';
end;

procedure THistogramCtrl.DataRange(out AMin, AMax: Double);
var
  G, B: Integer;
begin
  AMin := 0;
  AMax := 1;
  for G := 0 to High(FVal) do
    for B := 0 to High(FVal[G]) do
      if FGroupMode = hmStacked then
        AMax := Max(AMax, FBase[G][B] + FVal[G][B])
      else
        AMax := Max(AMax, FVal[G][B]);
  AMax := AMax * 1.05;
end;

function THistogramCtrl.BarColor(AG: Integer): TColor;
begin
  Result := FItems[AG].Color;
end;

{ rang de G parmi les groupes visibles (-1 si masque) }
function THistogramCtrl.GroupSlot(AG: Integer): Integer;
var
  K: Integer;
begin
  Result := -1;
  if not FItems[AG].Visible then Exit;
  Result := 0;
  for K := 0 to AG - 1 do
    if FItems[K].Visible then Inc(Result);
end;

function THistogramCtrl.BarUsed(AG, AB: Integer): Boolean;
begin
  Result := (AG >= 0) and (AG < Length(FVal)) and FItems[AG].Visible and (AB >= 0) and
    (AB < Length(FVal[AG]));
end;

function THistogramCtrl.BarRect(AG, AB: Integer): TRectF;
var
  Full, W, C0: Single;
  Slot, N: Integer;
begin
  Full := CatBand * FBarWidth / 100;
  C0 := CatCenter(AB) - Full / 2;
  N := Max(FVisCount, 1);
  Slot := GroupSlot(AG);
  if FGroupMode = hmSideBySide then
  begin
    W := Full / N;
    Result := AxisRect(C0 + Slot * W, C0 + (Slot + 1) * W, ValuePix(FBase[AG][AB]),
      ValuePix(FBase[AG][AB] + FVal[AG][AB]));
  end
  else
    Result := AxisRect(C0, C0 + Full, ValuePix(FBase[AG][AB]), ValuePix(FBase[AG][AB] + FVal[AG][AB]));
end;

procedure THistogramCtrl.PaintData(ARenderer: TChartRenderer);
var
  G, B, TH: Integer;
  Rc: TRectF;
  Col: TColor;
  Txt: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for G := 0 to FItems.Count - 1 do
  begin
    Col := BarColor(G);
    for B := 0 to BinNo - 1 do
    begin
      if not BarUsed(G, B) or (FVal[G][B] <= 0) then Continue;
      Rc := BarRect(G, B);
      FillBar(ARenderer, Rc.Left, Rc.Top, Max(Rc.Width, 1), Max(Rc.Height, 1), Col,
        ChartStroke(ChartBlend(Col, clBlack, 0.3), 1), Round(FFillOpacity * 2.55));
      { valeur au sommet de la barre si la place le permet }
      if ShowItemLabels and (FGroupMode <> hmOverlay) and (FVisCount = 1) and (Orientation = coVertical) then
      begin
        Txt := FormatFloat('0.##', FVal[G][B]);
        if (Rc.Width >= ARenderer.TextWidth(Txt, Font) + 2) and (Rc.Top - TH - 1 >= FPlot.Top) then
          ARenderer.Text((Rc.Left + Rc.Right) / 2 - ARenderer.TextWidth(Txt, Font) / 2, Rc.Top - TH - 1, Txt, Font,
            Font.Color);
      end;
    end;
  end;
end;

procedure THistogramCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, G, B: Integer;
  Rc: TRectF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then
    begin
      G := FSelIdx;
      B := FSelSub;
    end
    else
    begin
      G := FHoverIdx;
      B := FHoverSub;
    end;
    if not BarUsed(G, B) then Continue;
    Rc := BarRect(G, B);
    ARenderer.Rectangle(Rc.Left, Rc.Top, Rc.Width, Rc.Height, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function THistogramCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  G, B: Integer;
  Rc: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for B := 0 to BinNo - 1 do
    for G := FItems.Count - 1 downto 0 do
    begin
      if not BarUsed(G, B) or (FVal[G][B] <= 0) then Continue;
      Rc := BarRect(G, B);
      if (AX >= Rc.Left) and (AX <= Rc.Right) and (AY >= Rc.Top) and (AY <= Rc.Bottom) then
      begin
        AIdx := G;
        ASub := B;
        Result := True;
        Exit;
      end;
    end;
end;

function THistogramCtrl.HoverText(AIdx, ASub: Integer): string;
var
  Tot: Integer;
begin
  Result := FItems[AIdx].DisplayName + ' [' + CategoryLabel(ASub) + '] : ' + IntToStr(FCount[AIdx][ASub]);
  Tot := FItems[AIdx].Count;
  if Tot > 0 then
    Result := Result + ' (' + FormatFloat('0.#', 100 * FCount[AIdx][ASub] / Tot) + ' %)';
end;

end.
