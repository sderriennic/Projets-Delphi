{******************************************************************************
 * Dergen.Chart.Lollipop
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
unit Dergen.Chart.Lollipop;

{ TLollipopCtrl - graphique en sucettes (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : une sucette par element (Value) ; tige depuis Baseline jusqu'a la valeur
  SortOrder : ordre des elements (lsNone = ordre de la collection)
  Orientation : coVertical ou coHorizontal
  Survol : Idx = element, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TLollipopSort = (lsNone, lsAscending, lsDescending);

  TLollipopItem = class(TChartItem)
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

  TLollipopItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TLollipopItem;
    procedure SetItem(AIndex: Integer; AValue: TLollipopItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TLollipopItem;
    property Items[Index: Integer]: TLollipopItem read GetItem write SetItem; default;
  end;

  TLollipopCtrl = class(TCartesianChart)
  private
    FItems: TLollipopItems;
    FStemWidth, FHeadSize: Integer;
    FHeadShape: TChartMarkerShape;
    FBaseline: Double;
    FShowBaseline: Boolean;
    FSortOrder: TLollipopSort;
    FOrder: TArray<Integer>;      // position -> element
    procedure SetItems(AValue: TLollipopItems);
    procedure SetStemWidth(AValue: Integer);
    procedure SetHeadSize(AValue: Integer);
    procedure SetHeadShape(AValue: TChartMarkerShape);
    procedure SetBaseline(const AValue: Double);
    procedure SetShowBaseline(AValue: Boolean);
    procedure SetSortOrder(AValue: TLollipopSort);
    function HeadPoint(APos: Integer): TPointF;
    function BasePoint(APos: Integer): TPointF;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    function CategoryLabel(AIndex: Integer): string; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = '';
      AColor: TColor = clNone): TLollipopItem;
  published
    property Items: TLollipopItems read FItems write SetItems;
    property StemWidth: Integer read FStemWidth write SetStemWidth default 2;
    property HeadSize: Integer read FHeadSize write SetHeadSize default 12;
    property HeadShape: TChartMarkerShape read FHeadShape write SetHeadShape default msCircle;
    property Baseline: Double read FBaseline write SetBaseline;
    property ShowBaseline: Boolean read FShowBaseline write SetShowBaseline default True;
    property SortOrder: TLollipopSort read FSortOrder write SetSortOrder default lsNone;
  end;


implementation



{ TLollipopItem }

constructor TLollipopItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TLollipopItem.Assign(ASource: TPersistent);
begin
  if ASource is TLollipopItem then
    FValue := TLollipopItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TLollipopItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TLollipopItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TLollipopItem.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

{ TLollipopItems }

constructor TLollipopItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TLollipopItem);
end;

function TLollipopItems.Add: TLollipopItem;
begin
  Result := TLollipopItem(inherited Add);
end;

function TLollipopItems.GetItem(AIndex: Integer): TLollipopItem;
begin
  Result := TLollipopItem(inherited GetItem(AIndex));
end;

procedure TLollipopItems.SetItem(AIndex: Integer; AValue: TLollipopItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TLollipopCtrl }

constructor TLollipopCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TLollipopItems.Create(Self);
  FStemWidth := 2;
  FHeadSize := 12;
  FHeadShape := msCircle;
  FShowBaseline := True;
end;

destructor TLollipopCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TLollipopCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TLollipopCtrl.SetItems(AValue: TLollipopItems);
begin
  FItems.Assign(AValue);
end;

function TLollipopCtrl.AddItem(AValue: Double; const ACaption: string;
  AColor: TColor): TLollipopItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TLollipopCtrl.SetStemWidth(AValue: Integer);
begin
  FStemWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TLollipopCtrl.SetHeadSize(AValue: Integer);
begin
  FHeadSize := EnsureRange(AValue, 4, 40);
  Redraw;
end;

procedure TLollipopCtrl.SetHeadShape(AValue: TChartMarkerShape);
begin
  FHeadShape := AValue;
  Redraw;
end;

procedure TLollipopCtrl.SetBaseline(const AValue: Double);
begin
  FBaseline := AValue;
  Redraw;
end;

procedure TLollipopCtrl.SetShowBaseline(AValue: Boolean);
begin
  FShowBaseline := AValue;
  Redraw;
end;

procedure TLollipopCtrl.SetSortOrder(AValue: TLollipopSort);
begin
  FSortOrder := AValue;
  Redraw;
end;

procedure TLollipopCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TLollipopCtrl.BeforeRender;
var
  N, I, J, T: Integer;
  Less: Boolean;
begin
  N := FItems.Count;
  SetLength(FOrder, N);
  for I := 0 to N - 1 do
    FOrder[I] := I;
  if FSortOrder = lsNone then Exit;
  for I := 1 to N - 1 do      // insertion stable
  begin
    T := FOrder[I];
    J := I - 1;
    while J >= 0 do
    begin
      if FSortOrder = lsAscending then
        Less := FItems[T].Value < FItems[FOrder[J]].Value
      else
        Less := FItems[T].Value > FItems[FOrder[J]].Value;
      if not Less then Break;
      FOrder[J + 1] := FOrder[J];
      Dec(J);
    end;
    FOrder[J + 1] := T;
  end;
end;

function TLollipopCtrl.CategoryLabel(AIndex: Integer): string;
begin
  Result := FItems[FOrder[AIndex]].DisplayName;
end;

function TLollipopCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TLollipopCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
begin
  AMin := FBaseline;
  AMax := FBaseline;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      AMin := Min(AMin, FItems[I].Value);
      AMax := Max(AMax, FItems[I].Value);
    end;
end;

function TLollipopCtrl.HeadPoint(APos: Integer): TPointF;
begin
  Result := PointAt(CatCenter(APos), ValuePix(FItems[FOrder[APos]].Value));
end;

function TLollipopCtrl.BasePoint(APos: Integer): TPointF;
begin
  Result := PointAt(CatCenter(APos), ValuePix(FBaseline));
end;

procedure TLollipopCtrl.PaintData(ARenderer: TChartRenderer);
var
  I, TH: Integer;
  P, B: TPointF;
  Col: TColor;
  Txt: string;
  Q1, Q2: TPointF;
  Up: Boolean;
begin
  if Length(FOrder) <> FItems.Count then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  if FShowBaseline then
  begin
    Q1 := PointAt(CatStart, ValuePix(FBaseline));
    Q2 := PointAt(CatStart + CatLength, ValuePix(FBaseline));
    ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(ColorBorder, 1));
  end;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[FOrder[I]].Visible then Continue;
    Col := FItems[FOrder[I]].Color;
    P := HeadPoint(I);
    B := BasePoint(I);
    ARenderer.Line(B.X, B.Y, P.X, P.Y, ChartStroke(Col, FStemWidth));
    DrawMarker(ARenderer, FHeadShape, P.X, P.Y, FHeadSize, Col, ChartBlend(Col, clBlack, 0.3));
    if ShowItemLabels then
    begin
      Txt := FormatValue(FItems[FOrder[I]].Value);
      Up := (FItems[FOrder[I]].Value >= FBaseline) xor ReverseRange;
      if Orientation = coVertical then
      begin
        if Up then
          ARenderer.LabelText(P.X - ARenderer.TextWidth(Txt, Font) / 2, P.Y - FHeadSize / 2 - TH - 2, Txt, Font, Font.Color)
        else
          ARenderer.LabelText(P.X - ARenderer.TextWidth(Txt, Font) / 2, P.Y + FHeadSize / 2 + 2, Txt, Font, Font.Color);
      end
      else
      begin
        Up := FItems[FOrder[I]].Value >= FBaseline;
        if Up xor ReverseRange then
          ARenderer.LabelText(P.X + FHeadSize / 2 + 4, P.Y - TH / 2, Txt, Font, Font.Color)
        else
          ARenderer.LabelText(P.X - FHeadSize / 2 - 4 - ARenderer.TextWidth(Txt, Font), P.Y - TH / 2, Txt, Font, Font.Color);
      end;
    end;
  end;
end;

procedure TLollipopCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx, Pos: Integer;
  P: TPointF;
begin
  if Length(FOrder) <> FItems.Count then Exit;
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or not FItems[Idx].Visible then Continue;
    Pos := 0;
    while (Pos < High(FOrder)) and (FOrder[Pos] <> Idx) do Inc(Pos);
    P := HeadPoint(Pos);
    ARenderer.Ellipse(P.X, P.Y, FHeadSize / 2 + 3, FHeadSize / 2 + 3, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

function TLollipopCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  P, B: TPointF;
  Tol, DC, V0, V1, VM: Single;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FOrder) <> FItems.Count then Exit;
  Tol := Max(FHeadSize / 2 + 3, 5);
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[FOrder[I]].Visible then Continue;
    P := HeadPoint(I);
    B := BasePoint(I);
    if Sqr(AX - P.X) + Sqr(AY - P.Y) <= Sqr(Tol) then
    begin
      AIdx := FOrder[I];
      ASub := 0;
      Result := True;
      Exit;
    end;
    if Orientation = coVertical then
    begin
      DC := Abs(AX - P.X);
      V0 := Min(P.Y, B.Y);
      V1 := Max(P.Y, B.Y);
      VM := AY;
    end
    else
    begin
      DC := Abs(AY - P.Y);
      V0 := Min(P.X, B.X);
      V1 := Max(P.X, B.X);
      VM := AX;
    end;
    if (DC <= Max(FStemWidth / 2 + 2, 4)) and (VM >= V0) and (VM <= V1) then
    begin
      AIdx := FOrder[I];
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TLollipopCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FItems[AIdx].Value);
end;

end.
