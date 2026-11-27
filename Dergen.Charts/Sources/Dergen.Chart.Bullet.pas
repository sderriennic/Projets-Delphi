{******************************************************************************
 * Dergen.Chart.Bullet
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
unit Dergen.Chart.Bullet;

{ TBulletCtrl - bullet chart (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : un indicateur par element ; AddItem(AValue, ATarget, ACaption, AColor)
          Value = barre de mesure, Target = marque de cible,
          Range1 <= Range2 <= Range3 = limites cumulees des plages qualitatives (0 = absente)
  Orientation : coHorizontal par defaut (un indicateur par ligne)
  Survol : Idx = indicateur, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TBulletBandMode = (bmItem, bmShared);   // plages teintees par la couleur de l'indicateur / grises communes

  TBulletItem = class(TChartItem)
  private
    FValue, FTarget, FRange1, FRange2, FRange3: Double;
    procedure SetValue(const AValue: Double);
    procedure SetTarget(const AValue: Double);
    procedure SetRange1(const AValue: Double);
    procedure SetRange2(const AValue: Double);
    procedure SetRange3(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Value: Double read FValue write SetValue;
    property Target: Double read FTarget write SetTarget;
    property Range1: Double read FRange1 write SetRange1;
    property Range2: Double read FRange2 write SetRange2;
    property Range3: Double read FRange3 write SetRange3;
  end;

  TBulletItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TBulletItem;
    procedure SetItem(AIndex: Integer; AValue: TBulletItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TBulletItem;
    property Items[Index: Integer]: TBulletItem read GetItem write SetItem; default;
  end;

  TBulletCtrl = class(TCartesianChart)
  private
    FItems: TBulletItems;
    FBandHeight, FBarHeight: Integer;
    FRangeCols: array[0..2] of TColor;
    FBandMode: TBulletBandMode;
    FTargetColor: TColor;
    procedure SetItems(AValue: TBulletItems);
    procedure SetBandHeight(AValue: Integer);
    procedure SetBarHeight(AValue: Integer);
    procedure SetTargetColor(AValue: TColor);
    function GetRangeColor(AIndex: Integer): TColor;
    procedure SetRangeColor(AIndex: Integer; AValue: TColor);
    procedure SetBandMode(AValue: TBulletBandMode);
    function BandRect(AIndex: Integer): TRectF;
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    procedure CollectNotes(var ANotes: TArray<TChartNote>); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue, ATarget: Double; const ACaption: string = '';
      AColor: TColor = clNone): TBulletItem;
  published
    property Items: TBulletItems read FItems write SetItems;
    property BandHeight: Integer read FBandHeight write SetBandHeight default 80;
    property BarHeight: Integer read FBarHeight write SetBarHeight default 30;
    property BandColors: TBulletBandMode read FBandMode write SetBandMode default bmItem;
    property ColorRange1: TColor index 0 read GetRangeColor write SetRangeColor;
    property ColorRange2: TColor index 1 read GetRangeColor write SetRangeColor;
    property ColorRange3: TColor index 2 read GetRangeColor write SetRangeColor;
    property ColorTarget: TColor read FTargetColor write SetTargetColor;
    property Orientation default coHorizontal;
    property RangeFormat;
    property RangeUnit;
  end;


implementation



{ TBulletItem }

constructor TBulletItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TBulletItem.Assign(ASource: TPersistent);
begin
  if ASource is TBulletItem then
  begin
    FValue := TBulletItem(ASource).FValue;
    FTarget := TBulletItem(ASource).FTarget;
    FRange1 := TBulletItem(ASource).FRange1;
    FRange2 := TBulletItem(ASource).FRange2;
    FRange3 := TBulletItem(ASource).FRange3;
  end;
  inherited Assign(ASource);
end;

procedure TBulletItem.ClearData;
begin
  FValue := 0;
  FTarget := 0;
  FRange1 := 0;
  FRange2 := 0;
  FRange3 := 0;
  Changed(False);
end;

function TBulletItem.DataCount: Integer;
begin
  Result := 5;
end;

procedure TBulletItem.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

procedure TBulletItem.SetTarget(const AValue: Double);
begin
  FTarget := AValue;
  Changed(False);
end;

procedure TBulletItem.SetRange1(const AValue: Double);
begin
  FRange1 := AValue;
  Changed(False);
end;

procedure TBulletItem.SetRange2(const AValue: Double);
begin
  FRange2 := AValue;
  Changed(False);
end;

procedure TBulletItem.SetRange3(const AValue: Double);
begin
  FRange3 := AValue;
  Changed(False);
end;

{ TBulletItems }

constructor TBulletItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TBulletItem);
end;

function TBulletItems.Add: TBulletItem;
begin
  Result := TBulletItem(inherited Add);
end;

function TBulletItems.GetItem(AIndex: Integer): TBulletItem;
begin
  Result := TBulletItem(inherited GetItem(AIndex));
end;

procedure TBulletItems.SetItem(AIndex: Integer; AValue: TBulletItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TBulletCtrl }

constructor TBulletCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TBulletItems.Create(Self);
  FBandHeight := 80;
  FBarHeight := 30;
  FBandMode := bmItem;
  FRangeCols[0] := $00A0A0A0;
  FRangeCols[1] := $00C4C4C4;
  FRangeCols[2] := $00E2E2E2;
  FTargetColor := clBlack;
  Orientation := coHorizontal;
  Width := 420;
  Height := 220;
end;

destructor TBulletCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TBulletCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TBulletCtrl.SetItems(AValue: TBulletItems);
begin
  FItems.Assign(AValue);
end;

function TBulletCtrl.AddItem(AValue, ATarget: Double; const ACaption: string;
  AColor: TColor): TBulletItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  Result.Target := ATarget;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TBulletCtrl.SetBandHeight(AValue: Integer);
begin
  FBandHeight := EnsureRange(AValue, 20, 100);
  Redraw;
end;

procedure TBulletCtrl.SetBarHeight(AValue: Integer);
begin
  FBarHeight := EnsureRange(AValue, 5, 80);
  Redraw;
end;

procedure TBulletCtrl.SetTargetColor(AValue: TColor);
begin
  FTargetColor := AValue;
  Redraw;
end;

function TBulletCtrl.GetRangeColor(AIndex: Integer): TColor;
begin
  Result := FRangeCols[AIndex];
end;

procedure TBulletCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
begin
  AddNote(ANotes, 'Cible de l''indicateur', FTargetColor, nkLine);
  AddNote(ANotes, 'Plages : faible, moyen, élevé', FRangeCols[1], nkBand);
end;

procedure TBulletCtrl.SetBandMode(AValue: TBulletBandMode);
begin
  FBandMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TBulletCtrl.SetRangeColor(AIndex: Integer; AValue: TColor);
begin
  FRangeCols[AIndex] := AValue;
  Redraw;
end;

procedure TBulletCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TBulletCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
begin
  AMin := 0;
  AMax := 1;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      AMin := Min(AMin, FItems[I].Value);
      AMax := Max(AMax, Max(FItems[I].Value, Max(FItems[I].Target,
        Max(FItems[I].Range1, Max(FItems[I].Range2, FItems[I].Range3)))));
    end;
end;

function TBulletCtrl.BandRect(AIndex: Integer): TRectF;
var
  C, H: Single;
begin
  C := CatCenter(AIndex);
  H := CatBand * FBandHeight / 200;
  Result := AxisRect(C - H, C + H, ValuePix(FEffMin), ValuePix(FEffMax));
end;

procedure TBulletCtrl.PaintData(ARenderer: TChartRenderer);
var
  I, K, TH: Integer;
  C, HB, HT: Single;
  Lims: array[0..2] of Double;
  B: TRectF;
  Q1, Q2: TPointF;
  Txt: string;
  BandCol: TColor;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    C := CatCenter(I);
    HB := CatBand * FBandHeight / 200;
    Lims[0] := FItems[I].Range1;
    Lims[1] := FItems[I].Range2;
    Lims[2] := FItems[I].Range3;
    for K := 2 downto 0 do         // plage la plus large d'abord
      if Lims[K] > FEffMin then
      begin
        B := AxisRect(C - HB, C + HB, ValuePix(FEffMin), ValuePix(Min(Lims[K], FEffMax)));
        if FBandMode = bmItem then
          BandCol := ChartBlend(FItems[I].Color, clWhite, 0.55 + 0.15 * K)
        else
          BandCol := FRangeCols[K];
        ARenderer.Rectangle(B.Left, B.Top, B.Width, B.Height, ChartFill(BandCol), NoStroke);
      end;
    HT := CatBand * FBandHeight * FBarHeight / 20000;     // demi-hauteur de la barre
    B := AxisRect(C - HT, C + HT, ValuePix(Max(FEffMin, Min(0, FEffMax))), ValuePix(FItems[I].Value));
    FillBar(ARenderer, B.Left, B.Top, Max(B.Width, 1), Max(B.Height, 1), FItems[I].Color, NoStroke);
    if FItems[I].Target <> 0 then
    begin
      Q1 := PointAt(C - HB * 0.6, ValuePix(FItems[I].Target));
      Q2 := PointAt(C + HB * 0.6, ValuePix(FItems[I].Target));
      ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(FTargetColor, 3));
    end;
    if ShowItemLabels and (Orientation = coHorizontal) then
    begin
      Txt := FormatValue(FItems[I].Value);
      ARenderer.LabelText(Min(B.Right, FPlot.Right) + 4, C - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TBulletCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx: Integer;
  B: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or not FItems[Idx].Visible then Continue;
    B := BandRect(Idx);
    ARenderer.Rectangle(B.Left, B.Top, B.Width, B.Height, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TBulletCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  B: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for I := FItems.Count - 1 downto 0 do
  begin
    if not FItems[I].Visible then Continue;
    B := BandRect(I);
    if (AX >= B.Left) and (AX <= B.Right) and (AY >= B.Top) and (AY <= B.Bottom) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TBulletCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FItems[AIdx].Value);
  if FItems[AIdx].Target <> 0 then
    Result := Result + ' (cible ' + FormatValue(FItems[AIdx].Target) + ')';
end;

end.
