{******************************************************************************
 * Dergen.Chart.Pie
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
unit Dergen.Chart.Pie;

{ TPieCtrl - camembert / donut (Delphi 10.2), base sur Dergen.Chart.Struct / TAngularChart
  Items : une part par element (Value >= 0) ; AddItem(AValue, ACaption, AColor)
  InnerRadius : 0 = camembert, > 0 = donut (% du rayon) ; ShowTotal : total au centre du donut
  SectorGap : espace entre les parts ; FillOpacity : transparence
  SortOrder : ordre des parts (psNone = ordre de la collection)
  ShowPercent : pourcentage dans les libelles ; ShowItemLabels : libelles dans la part, ou a
                l'exterieur (avec un trait) quand la part est trop etroite
  AngleStart / AngleSpan / AngleDirection : demi-camembert, jauge, sens de rotation
  Survol : Idx = element, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TPieSort = (psNone, psAscending, psDescending);

  TPieItem = class(TChartItem)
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

  TPieItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TPieItem;
    procedure SetItem(AIndex: Integer; AValue: TPieItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TPieItem;
    property Items[Index: Integer]: TPieItem read GetItem write SetItem; default;
  end;

  TPieCtrl = class(TAngularChart)
  private
    FItems: TPieItems;
    FInnerRadius, FSectorGap, FFillOpacity: Integer;
    FShowPercent, FShowTotal: Boolean;
    FSortOrder: TPieSort;
    FOrder: TArray<Integer>;      // position -> element
    FA0, FA1: TArray<Double>;     // fractions 0..1 de AngleSpan, par element
    FTotal: Double;
    procedure SetItems(AValue: TPieItems);
    procedure SetInnerRadius(AValue: Integer);
    procedure SetSectorGap(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetShowPercent(AValue: Boolean);
    procedure SetShowTotal(AValue: Boolean);
    procedure SetSortOrder(AValue: TPieSort);
    function InnerR: Single;
    function Share(AIndex: Integer): Double;
    function SmallShare(AIndex: Integer): Boolean;
    function SliceVisible(AIndex: Integer): Boolean;
    function SlicePoly(AIndex: Integer): TArray<TPointF>;
    function LabelOf(AIndex: Integer): string;
    procedure DrawLabels(ARenderer: TChartRenderer);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    function LabelMargin: Integer; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = '';
      AColor: TColor = clNone): TPieItem;
  published
    property Items: TPieItems read FItems write SetItems;
    property InnerRadius: Integer read FInnerRadius write SetInnerRadius default 0;
    property SectorGap: Integer read FSectorGap write SetSectorGap default 1;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 92;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent default True;
    property ShowTotal: Boolean read FShowTotal write SetShowTotal default False;
    property SortOrder: TPieSort read FSortOrder write SetSortOrder default psNone;
    property AngleStart;
    property AngleSpan;
    property AngleDirection;
    property RangeFormat;
    property RangeUnit;
  end;


implementation

const
  SmallLimit = 0.06;      // part inferieure a 6 % : libelle a l'exterieur

{ TPieItem }

constructor TPieItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TPieItem.Assign(ASource: TPersistent);
begin
  if ASource is TPieItem then
    FValue := TPieItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TPieItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TPieItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TPieItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TPieItems }

constructor TPieItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TPieItem);
end;

function TPieItems.Add: TPieItem;
begin
  Result := TPieItem(inherited Add);
end;

function TPieItems.GetItem(AIndex: Integer): TPieItem;
begin
  Result := TPieItem(inherited GetItem(AIndex));
end;

procedure TPieItems.SetItem(AIndex: Integer; AValue: TPieItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TPieCtrl }

constructor TPieCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TPieItems.Create(Self);
  FSectorGap := 1;
  FFillOpacity := 92;
  FShowPercent := True;
end;

destructor TPieCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TPieCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TPieCtrl.SetItems(AValue: TPieItems);
begin
  FItems.Assign(AValue);
end;

function TPieCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TPieItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TPieCtrl.SetInnerRadius(AValue: Integer);
begin
  FInnerRadius := EnsureRange(AValue, 0, 90);
  FStaticDirty := True;
  Redraw;
end;

procedure TPieCtrl.SetSectorGap(AValue: Integer);
begin
  FSectorGap := EnsureRange(AValue, 0, 8);
  FStaticDirty := True;
  Redraw;
end;

procedure TPieCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  FStaticDirty := True;
  Redraw;
end;

procedure TPieCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TPieCtrl.SetShowTotal(AValue: Boolean);
begin
  FShowTotal := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TPieCtrl.SetSortOrder(AValue: TPieSort);
begin
  FSortOrder := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TPieCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ ordre des parts et angles : recalcules avant chaque rendu }
procedure TPieCtrl.BeforeRender;
var
  N, I, J, T: Integer;
  Less: Boolean;
  Acc: Double;
begin
  N := FItems.Count;
  SetLength(FOrder, N);
  SetLength(FA0, N);
  SetLength(FA1, N);
  for I := 0 to N - 1 do
    FOrder[I] := I;
  if FSortOrder <> psNone then
    for I := 1 to N - 1 do      // insertion stable
    begin
      T := FOrder[I];
      J := I - 1;
      while J >= 0 do
      begin
        if FSortOrder = psAscending then
          Less := FItems[T].Value < FItems[FOrder[J]].Value
        else
          Less := FItems[T].Value > FItems[FOrder[J]].Value;
        if not Less then Break;
        FOrder[J + 1] := FOrder[J];
        Dec(J);
      end;
      FOrder[J + 1] := T;
    end;
  FTotal := 0;
  for I := 0 to N - 1 do
    if FItems[I].Visible then FTotal := FTotal + FItems[I].Value;
  Acc := 0;
  for I := 0 to N - 1 do
  begin
    J := FOrder[I];
    FA0[J] := Acc;
    if FItems[J].Visible and (FTotal > 0) then Acc := Acc + FItems[J].Value / FTotal;
    FA1[J] := Acc;
  end;
end;

function TPieCtrl.InnerR: Single;
begin
  Result := FR * FInnerRadius / 100;
end;

function TPieCtrl.Share(AIndex: Integer): Double;
begin
  if (FTotal > 0) and (AIndex >= 0) and (AIndex < FItems.Count) then
    Result := FItems[AIndex].Value / FTotal
  else
    Result := 0;
end;

function TPieCtrl.SmallShare(AIndex: Integer): Boolean;
begin
  Result := Share(AIndex) < SmallLimit;
end;

function TPieCtrl.SliceVisible(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FA0)) and FItems[AIndex].Visible and (FA1[AIndex] > FA0[AIndex]);
end;

function TPieCtrl.LabelOf(AIndex: Integer): string;
begin
  Result := FItems[AIndex].DisplayName;
  if FShowPercent and (FTotal > 0) then
    Result := Result + ' ' + FormatFloat('0.#', 100 * FItems[AIndex].Value / FTotal) + ' %';
end;

{ marge pour les libelles exterieurs (parts etroites) }
function TPieCtrl.LabelMargin: Integer;
var
  I, W, Tot: Integer;
  V: Double;
begin
  Result := 0;
  if not ShowItemLabels then Exit;
  V := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then V := V + FItems[I].Value;
  if V <= 0 then Exit;
  W := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible and (FItems[I].Value / V < SmallLimit) then
    begin
      Tot := FRenderer.TextWidth(FItems[I].DisplayName + ' 00.0 %', Font);
      W := Max(W, Tot);
    end;
  if W > 0 then Result := Min(W + 14, 160);
end;

function TPieCtrl.SlicePoly(AIndex: Integer): TArray<TPointF>;
var
  A0, A1, SA: Double;
  R0: Single;
  Steps, K: Integer;
begin
  A0 := FA0[AIndex] * AngleSpan;
  A1 := FA1[AIndex] * AngleSpan;
  R0 := InnerR;
  Steps := Max(2, Ceil((A1 - A0) / 3));
  SetLength(Result, 2 * (Steps + 1));
  for K := 0 to Steps do
  begin
    SA := ScreenAngle(A0 + (A1 - A0) * K / Steps);
    Result[K].X := PolarX(SA, FR);
    Result[K].Y := PolarY(SA, FR);
    Result[2 * Steps + 1 - K].X := PolarX(SA, R0);
    Result[2 * Steps + 1 - K].Y := PolarY(SA, R0);
  end;
end;

procedure TPieCtrl.DrawLabels(ARenderer: TChartRenderer);
var
  I, TH, TW: Integer;
  A, Ext, ArcLen: Double;
  R0, Rm: Single;
  Txt: string;
  X0, Y0, X1, Y1, TX: Single;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  R0 := InnerR;
  for I := 0 to FItems.Count - 1 do
  begin
    if not SliceVisible(I) then Continue;
    Txt := LabelOf(I);
    TW := ARenderer.TextWidth(Txt, Font);
    Ext := (FA1[I] - FA0[I]) * AngleSpan;
    A := ScreenAngle((FA0[I] + FA1[I]) / 2 * AngleSpan);
    if R0 > 0 then Rm := (R0 + FR) / 2 else Rm := FR * 0.64;
    ArcLen := Rm * DegToRad(Ext);
    if (not SmallShare(I)) and (ArcLen >= TW + 8) and (FR - R0 >= TH + 6) then
      ARenderer.Text(PolarX(A, Rm) - TW / 2, PolarY(A, Rm) - TH / 2, Txt, Font,
        TextOn(FItems[I].Color))
    else
    begin
      { libelle exterieur, relie a la part par un trait }
      X0 := PolarX(A, FR);
      Y0 := PolarY(A, FR);
      X1 := PolarX(A, FR + 8);
      Y1 := PolarY(A, FR + 8);
      ARenderer.Line(X0, Y0, X1, Y1, ChartStroke(FItems[I].Color, 1.5));
      if Sin(DegToRad(A)) >= 0 then TX := X1 + 3 else TX := X1 - 3 - TW;
      ARenderer.Text(TX, Y1 - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TPieCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, TW, TH: Integer;
  Edge: TChartStroke;
  Txt: string;
begin
  inherited PaintStatic(ARenderer);
  if FSectorGap > 0 then Edge := ChartStroke(Color, FSectorGap) else Edge := NoStroke;
  for I := 0 to FItems.Count - 1 do
  begin
    if not SliceVisible(I) then Continue;
    ARenderer.Polygon(SlicePoly(I), ChartFill(FItems[I].Color, Round(FFillOpacity * 2.55)), Edge);
  end;
  if ShowItemLabels then DrawLabels(ARenderer);
  if FShowTotal and (FInnerRadius > 0) and (FTotal > 0) then
  begin
    Txt := FormatValue(FTotal);
    TW := ARenderer.TextWidth(Txt, Font);
    TH := ARenderer.TextHeight('Ag', Font);
    if TW + 8 <= 2 * InnerR then
      ARenderer.Text(FCx - TW / 2, FCy - TH / 2, Txt, Font, Font.Color);
  end;
end;

procedure TPieCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if not SliceVisible(Idx) then Continue;
    ARenderer.Polygon(SlicePoly(Idx), NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TPieCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  Rd, Frac: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FA0) <> FItems.Count then Exit;
  Rd := RadiusAt(AX, AY);
  if (Rd < InnerR) or (Rd > FR) then Exit;
  Frac := DataAngleAt(AX, AY);
  if Frac > AngleSpan then Exit;
  Frac := Frac / AngleSpan;
  for I := 0 to FItems.Count - 1 do
    if SliceVisible(I) and (Frac >= FA0[I]) and (Frac < FA1[I]) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
end;

function TPieCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FItems[AIdx].Value);
  if FTotal > 0 then
    Result := Result + ' (' + FormatFloat('0.#', 100 * FItems[AIdx].Value / FTotal) + ' %)';
end;

end.
