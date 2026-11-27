{******************************************************************************
 * Dergen.Chart.Dumbbell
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
unit Dergen.Chart.Dumbbell;

{ TDumbbellCtrl - graphique haltere / "dumbbell" (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : un haltere par element = deux valeurs (FromValue -> ToValue) reliees par une tige
  AddItem(AFrom, ATo, ACaption, AColor)
  ColorMode : dcDirection = tige verte (hausse) / rouge (baisse) ; dcItem = couleur de l'element
  SortOrder : ordre des elements (collection, depart, arrivee, ecart croissant / decroissant)
  ShowDelta : affiche l'ecart a cote de la tete d'arrivee ; ShowKey : mini legende Avant / Apres
  Orientation : coHorizontal par defaut (elements de haut en bas) ou coVertical
  Survol : Idx = element, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TDumbbellColorMode = (dcDirection, dcItem);
  TDumbbellSort = (dsNone, dsFromAsc, dsFromDesc, dsToAsc, dsToDesc, dsDeltaAsc, dsDeltaDesc);

  TDumbbellItem = class(TChartItem)
  private
    FFromValue, FToValue: Double;
    procedure SetFromValue(const AValue: Double);
    procedure SetToValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function Delta: Double;
  published
    property FromValue: Double read FFromValue write SetFromValue;
    property ToValue: Double read FToValue write SetToValue;
  end;

  TDumbbellItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TDumbbellItem;
    procedure SetItem(AIndex: Integer; AValue: TDumbbellItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TDumbbellItem;
    property Items[Index: Integer]: TDumbbellItem read GetItem write SetItem; default;
  end;

  TDumbbellCtrl = class(TCartesianChart)
  private
    FItems: TDumbbellItems;
    FStemWidth, FHeadSize: Integer;
    FHeadShape: TChartMarkerShape;
    FColorMode: TDumbbellColorMode;
    FColorIncrease, FColorDecrease, FColorFrom: TColor;
    FSortOrder: TDumbbellSort;
    FShowDelta, FShowKey: Boolean;
    FFromCaption, FToCaption: string;
    FOrder: TArray<Integer>;      // position -> element
    procedure SetItems(AValue: TDumbbellItems);
    procedure SetStemWidth(AValue: Integer);
    procedure SetHeadSize(AValue: Integer);
    procedure SetHeadShape(AValue: TChartMarkerShape);
    procedure SetColorMode(AValue: TDumbbellColorMode);
    procedure SetColorIncrease(AValue: TColor);
    procedure SetColorDecrease(AValue: TColor);
    procedure SetColorFrom(AValue: TColor);
    procedure SetSortOrder(AValue: TDumbbellSort);
    procedure SetShowDelta(AValue: Boolean);
    procedure SetShowKey(AValue: Boolean);
    procedure SetFromCaption(const AValue: string);
    procedure SetToCaption(const AValue: string);
    function FromPoint(APos: Integer): TPointF;
    function ToPoint(APos: Integer): TPointF;
    function StemColor(AIndex: Integer): TColor;
    function FromHeadColor(AIndex: Integer): TColor;
    function ToHeadColor(AIndex: Integer): TColor;
    function SortKey(AIndex: Integer): Double;
    procedure DrawKey(ARenderer: TChartRenderer);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    function CategoryLabel(AIndex: Integer): string; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AFrom, ATo: Double; const ACaption: string = '';
      AColor: TColor = clNone): TDumbbellItem;
  published
    property Items: TDumbbellItems read FItems write SetItems;
    property Orientation default coHorizontal;
    property StemWidth: Integer read FStemWidth write SetStemWidth default 3;
    property HeadSize: Integer read FHeadSize write SetHeadSize default 12;
    property HeadShape: TChartMarkerShape read FHeadShape write SetHeadShape default msCircle;
    property ColorMode: TDumbbellColorMode read FColorMode write SetColorMode default dcDirection;
    property ColorIncrease: TColor read FColorIncrease write SetColorIncrease default $0050B040;
    property ColorDecrease: TColor read FColorDecrease write SetColorDecrease default $004040D0;
    property ColorFrom: TColor read FColorFrom write SetColorFrom default $00A0A0A0;
    property SortOrder: TDumbbellSort read FSortOrder write SetSortOrder default dsNone;
    property ShowDelta: Boolean read FShowDelta write SetShowDelta default True;
    property ShowKey: Boolean read FShowKey write SetShowKey default True;
    property FromCaption: string read FFromCaption write SetFromCaption;
    property ToCaption: string read FToCaption write SetToCaption;
  end;


implementation



{ TDumbbellItem }

constructor TDumbbellItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TDumbbellItem.Assign(ASource: TPersistent);
begin
  if ASource is TDumbbellItem then
  begin
    FFromValue := TDumbbellItem(ASource).FFromValue;
    FToValue := TDumbbellItem(ASource).FToValue;
  end;
  inherited Assign(ASource);
end;

procedure TDumbbellItem.ClearData;
begin
  FFromValue := 0;
  FToValue := 0;
  Changed(False);
end;

function TDumbbellItem.DataCount: Integer;
begin
  Result := 2;
end;

function TDumbbellItem.Delta: Double;
begin
  Result := FToValue - FFromValue;
end;

procedure TDumbbellItem.SetFromValue(const AValue: Double);
begin
  FFromValue := AValue;
  Changed(False);
end;

procedure TDumbbellItem.SetToValue(const AValue: Double);
begin
  FToValue := AValue;
  Changed(False);
end;

{ TDumbbellItems }

constructor TDumbbellItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TDumbbellItem);
end;

function TDumbbellItems.Add: TDumbbellItem;
begin
  Result := TDumbbellItem(inherited Add);
end;

function TDumbbellItems.GetItem(AIndex: Integer): TDumbbellItem;
begin
  Result := TDumbbellItem(inherited GetItem(AIndex));
end;

procedure TDumbbellItems.SetItem(AIndex: Integer; AValue: TDumbbellItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TDumbbellCtrl }

constructor TDumbbellCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TDumbbellItems.Create(Self);
  FStemWidth := 3;
  FHeadSize := 12;
  FHeadShape := msCircle;
  FColorMode := dcDirection;
  FColorIncrease := $0050B040;
  FColorDecrease := $004040D0;
  FColorFrom := $00A0A0A0;
  FShowDelta := True;
  FShowKey := True;
  FFromCaption := 'Avant';
  FToCaption := 'Apres';
  Orientation := coHorizontal;
end;

destructor TDumbbellCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TDumbbellCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TDumbbellCtrl.SetItems(AValue: TDumbbellItems);
begin
  FItems.Assign(AValue);
end;

function TDumbbellCtrl.AddItem(AFrom, ATo: Double; const ACaption: string;
  AColor: TColor): TDumbbellItem;
begin
  Result := FItems.Add;
  Result.FromValue := AFrom;
  Result.ToValue := ATo;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TDumbbellCtrl.SetStemWidth(AValue: Integer);
begin
  FStemWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TDumbbellCtrl.SetHeadSize(AValue: Integer);
begin
  FHeadSize := EnsureRange(AValue, 4, 40);
  Redraw;
end;

procedure TDumbbellCtrl.SetHeadShape(AValue: TChartMarkerShape);
begin
  FHeadShape := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetColorMode(AValue: TDumbbellColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetColorIncrease(AValue: TColor);
begin
  FColorIncrease := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetColorDecrease(AValue: TColor);
begin
  FColorDecrease := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetColorFrom(AValue: TColor);
begin
  FColorFrom := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetSortOrder(AValue: TDumbbellSort);
begin
  FSortOrder := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetShowDelta(AValue: Boolean);
begin
  FShowDelta := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetShowKey(AValue: Boolean);
begin
  FShowKey := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetFromCaption(const AValue: string);
begin
  FFromCaption := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.SetToCaption(const AValue: string);
begin
  FToCaption := AValue;
  Redraw;
end;

procedure TDumbbellCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ ---- ordre ---- }

function TDumbbellCtrl.SortKey(AIndex: Integer): Double;
begin
  case FSortOrder of
    dsFromAsc, dsFromDesc: Result := FItems[AIndex].FromValue;
    dsToAsc, dsToDesc:     Result := FItems[AIndex].ToValue;
  else
    Result := FItems[AIndex].Delta;
  end;
end;

procedure TDumbbellCtrl.BeforeRender;
var
  N, I, J, T: Integer;
  Less, Desc: Boolean;
begin
  N := FItems.Count;
  SetLength(FOrder, N);
  for I := 0 to N - 1 do
    FOrder[I] := I;
  if FSortOrder = dsNone then Exit;
  Desc := FSortOrder in [dsFromDesc, dsToDesc, dsDeltaDesc];
  for I := 1 to N - 1 do      // insertion stable
  begin
    T := FOrder[I];
    J := I - 1;
    while J >= 0 do
    begin
      if Desc then
        Less := SortKey(T) > SortKey(FOrder[J])
      else
        Less := SortKey(T) < SortKey(FOrder[J]);
      if not Less then Break;
      FOrder[J + 1] := FOrder[J];
      Dec(J);
    end;
    FOrder[J + 1] := T;
  end;
end;

function TDumbbellCtrl.CategoryLabel(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < Length(FOrder)) then
    Result := FItems[FOrder[AIndex]].DisplayName
  else
    Result := '';
end;

function TDumbbellCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TDumbbellCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
  First: Boolean;
begin
  AMin := 0;
  AMax := 1;
  First := True;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      if First then
      begin
        AMin := Min(FItems[I].FromValue, FItems[I].ToValue);
        AMax := Max(FItems[I].FromValue, FItems[I].ToValue);
        First := False;
      end
      else
      begin
        AMin := Min(AMin, Min(FItems[I].FromValue, FItems[I].ToValue));
        AMax := Max(AMax, Max(FItems[I].FromValue, FItems[I].ToValue));
      end;
    end;
end;

{ ---- geometrie / couleurs ---- }

function TDumbbellCtrl.FromPoint(APos: Integer): TPointF;
begin
  Result := PointAt(CatCenter(APos), ValuePix(FItems[FOrder[APos]].FromValue));
end;

function TDumbbellCtrl.ToPoint(APos: Integer): TPointF;
begin
  Result := PointAt(CatCenter(APos), ValuePix(FItems[FOrder[APos]].ToValue));
end;

function TDumbbellCtrl.StemColor(AIndex: Integer): TColor;
begin
  if FColorMode = dcItem then
    Result := FItems[AIndex].Color
  else if FItems[AIndex].Delta >= 0 then
    Result := FColorIncrease
  else
    Result := FColorDecrease;
end;

function TDumbbellCtrl.FromHeadColor(AIndex: Integer): TColor;
begin
  if FColorMode = dcItem then
    Result := ChartBlend(FItems[AIndex].Color, clWhite, 0.55)
  else
    Result := FColorFrom;
end;

function TDumbbellCtrl.ToHeadColor(AIndex: Integer): TColor;
begin
  Result := StemColor(AIndex);
end;

{ ---- dessin ---- }

procedure TDumbbellCtrl.DrawKey(ARenderer: TChartRenderer);
var
  TH, W1, W2, W, H: Integer;
  X0, Y0: Single;
  Col: TColor;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  W1 := ARenderer.TextWidth(FFromCaption, Font);
  W2 := ARenderer.TextWidth(FToCaption, Font);
  W := 6 + FHeadSize + 4 + W1 + 14 + FHeadSize + 4 + W2 + 6;
  H := Max(TH, FHeadSize) + 8;
  X0 := FPlot.Right - W - 4;
  Y0 := FPlot.Top + 4;
  ARenderer.RoundRect(X0, Y0, W, H, 6, ChartFill(Color, 170), ChartStroke(ColorGrid, 1, 180));
  X0 := X0 + 6;
  DrawMarker(ARenderer, FHeadShape, X0 + FHeadSize / 2, Y0 + H / 2, FHeadSize, FColorFrom,
    ChartBlend(FColorFrom, clBlack, 0.3));
  X0 := X0 + FHeadSize + 4;
  ARenderer.Text(X0, Y0 + (H - TH) / 2, FFromCaption, Font, Font.Color);
  X0 := X0 + W1 + 14;
  if FColorMode = dcDirection then Col := FColorIncrease else Col := PaletteColor(0);
  DrawMarker(ARenderer, FHeadShape, X0 + FHeadSize / 2, Y0 + H / 2, FHeadSize, Col, ChartBlend(Col, clBlack, 0.3));
  X0 := X0 + FHeadSize + 4;
  ARenderer.Text(X0, Y0 + (H - TH) / 2, FToCaption, Font, Font.Color);
end;

procedure TDumbbellCtrl.PaintData(ARenderer: TChartRenderer);
var
  I, K, TH: Integer;
  P, Q: TPointF;
  Txt: string;
  Dx, Dy, Len: Single;
  LX, LY: Single;
begin
  if Length(FOrder) <> FItems.Count then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to FItems.Count - 1 do
  begin
    K := FOrder[I];
    if not FItems[K].Visible then Continue;
    P := FromPoint(I);
    Q := ToPoint(I);
    ARenderer.Line(P.X, P.Y, Q.X, Q.Y, ChartStroke(StemColor(K), FStemWidth));
    DrawMarker(ARenderer, FHeadShape, P.X, P.Y, FHeadSize, FromHeadColor(K),
      ChartBlend(FromHeadColor(K), clBlack, 0.3));
    DrawMarker(ARenderer, FHeadShape, Q.X, Q.Y, FHeadSize, ToHeadColor(K),
      ChartBlend(ToHeadColor(K), clBlack, 0.3));
    if ShowItemLabels and FShowDelta then
    begin
      Txt := FormatValue(FItems[K].Delta);
      if FItems[K].Delta > 0 then Txt := '+' + Txt;
      { le libelle se place au-dela de la tete d'arrivee, dans le sens P -> Q }
      Dx := Q.X - P.X;
      Dy := Q.Y - P.Y;
      Len := Hypot(Dx, Dy);
      if Len < 0.001 then
      begin
        if Orientation = coVertical then begin Dx := 0; Dy := -1; end
        else begin Dx := 1; Dy := 0; end;
      end
      else
      begin
        Dx := Dx / Len;
        Dy := Dy / Len;
      end;
      if Orientation = coVertical then
      begin
        LX := Q.X - ARenderer.TextWidth(Txt, Font) / 2;
        if Dy < 0 then LY := Q.Y - FHeadSize / 2 - TH - 3 else LY := Q.Y + FHeadSize / 2 + 3;
      end
      else
      begin
        LY := Q.Y - TH / 2;
        if Dx >= 0 then LX := Q.X + FHeadSize / 2 + 5
        else LX := Q.X - FHeadSize / 2 - 5 - ARenderer.TextWidth(Txt, Font);
      end;
      ARenderer.LabelText(LX, LY, Txt, Font, Font.Color);
    end;
  end;
  if FShowKey then DrawKey(ARenderer);
end;

{ la legende reprend la couleur reellement dessinee }
function TDumbbellCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := StemColor(AIndex);
end;

procedure TDumbbellCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx, Pos: Integer;
  P, Q: TPointF;
begin
  if Length(FOrder) <> FItems.Count then Exit;
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or not FItems[Idx].Visible then Continue;
    Pos := 0;
    while (Pos < High(FOrder)) and (FOrder[Pos] <> Idx) do Inc(Pos);
    P := FromPoint(Pos);
    Q := ToPoint(Pos);
    ARenderer.Ellipse(P.X, P.Y, FHeadSize / 2 + 3, FHeadSize / 2 + 3, NoFill,
      ChartStroke(ColorSelection, 2.5));
    ARenderer.Ellipse(Q.X, Q.Y, FHeadSize / 2 + 3, FHeadSize / 2 + 3, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

function TDumbbellCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  P, Q: TPointF;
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
    P := FromPoint(I);
    Q := ToPoint(I);
    if (Sqr(AX - P.X) + Sqr(AY - P.Y) <= Sqr(Tol)) or (Sqr(AX - Q.X) + Sqr(AY - Q.Y) <= Sqr(Tol)) then
    begin
      AIdx := FOrder[I];
      ASub := 0;
      Result := True;
      Exit;
    end;
    if Orientation = coVertical then
    begin
      DC := Abs(AX - P.X);
      V0 := Min(P.Y, Q.Y);
      V1 := Max(P.Y, Q.Y);
      VM := AY;
    end
    else
    begin
      DC := Abs(AY - P.Y);
      V0 := Min(P.X, Q.X);
      V1 := Max(P.X, Q.X);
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

function TDumbbellCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Format('%s : %s -> %s (%s)', [FItems[AIdx].DisplayName,
    FormatValue(FItems[AIdx].FromValue), FormatValue(FItems[AIdx].ToValue),
    FormatValue(FItems[AIdx].Delta)]);
end;

end.
