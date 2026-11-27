{******************************************************************************
 * Dergen.Chart.Funnel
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
unit Dergen.Chart.Funnel;

{ TFunnelCtrl - entonnoir (funnel) (Delphi 10.2) base sur Dergen.Chart.Base
  Items : une etape par element (Value >= 0), dans l'ordre de la collection
  Orientation : coVertical (etapes de haut en bas, par defaut) ou coHorizontal (de gauche a droite)
  AddItem(AValue, ACaption, AColor)
  Shape : fsTrapezoid (chaque etape se resserre vers la valeur de la suivante) ou fsBars (barres centrees)
  StageGap : espace entre les etapes ; FillOpacity : transparence
  ShowPercent : % de la premiere etape dans le libelle
  ShowConversion : taux de passage d'une etape a la suivante, a droite
  Survol : Idx = etape, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TFunnelShape = (fsTrapezoid, fsBars);

  TFunnelItem = class(TChartItem)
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

  TFunnelItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TFunnelItem;
    procedure SetItem(AIndex: Integer; AValue: TFunnelItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TFunnelItem;
    property Items[Index: Integer]: TFunnelItem read GetItem write SetItem; default;
  end;

  TFunnelCtrl = class(TChartBase)
  private
    FItems: TFunnelItems;
    FShape: TFunnelShape;
    FOrientation: TChartOrientation;
    FStageGap, FFillOpacity: Integer;
    FShowPercent, FShowConversion: Boolean;
    FVis: TArray<Integer>;        // position -> element (etapes visibles)
    FMax: Double;
    FPlot: TRectF;
    FRange: string;
    FUnit: string;
    procedure SetItems(AValue: TFunnelItems);
    procedure SetShape(AValue: TFunnelShape);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetStageGap(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetShowPercent(AValue: Boolean);
    procedure SetShowConversion(AValue: Boolean);
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    function FormatValue(const AValue: Double): string;
    function Pt(AU, AValue: Single): TPointF;
    function AcrossCenter: Single;
    function AcrossLen: Single;
    function StageStart(AK: Integer): Single;
    function StageLen: Single;
    function WidthOf(const AValue: Double): Single;
    function TopWidth(AK: Integer): Single;
    function BottomWidth(AK: Integer): Single;
    function StagePoly(AK: Integer): TArray<TPointF>;
    function PosOf(AIdx: Integer): Integer;
    function LabelOf(AK: Integer): string;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = '';
      AColor: TColor = clNone): TFunnelItem;
    { A = position 0..1 de gauche a droite, B = position 0..1 de haut en bas dans la zone }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Items: TFunnelItems read FItems write SetItems;
    property Shape: TFunnelShape read FShape write SetShape default fsTrapezoid;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property StageGap: Integer read FStageGap write SetStageGap default 3;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 92;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent default True;
    property ShowConversion: Boolean read FShowConversion write SetShowConversion default True;
    property RangeFormat: string read FRange write SetRangeFormat;
    property RangeUnit: string read FUnit write SetRangeUnit;
  end;


implementation


{ TFunnelItem }

constructor TFunnelItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TFunnelItem.Assign(ASource: TPersistent);
begin
  if ASource is TFunnelItem then
    FValue := TFunnelItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TFunnelItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TFunnelItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TFunnelItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TFunnelItems }

constructor TFunnelItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TFunnelItem);
end;

function TFunnelItems.Add: TFunnelItem;
begin
  Result := TFunnelItem(inherited Add);
end;

function TFunnelItems.GetItem(AIndex: Integer): TFunnelItem;
begin
  Result := TFunnelItem(inherited GetItem(AIndex));
end;

procedure TFunnelItems.SetItem(AIndex: Integer; AValue: TFunnelItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TFunnelCtrl }

constructor TFunnelCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TFunnelItems.Create(Self);
  FShape := fsTrapezoid;
  FOrientation := coVertical;
  FStageGap := 3;
  FFillOpacity := 92;
  FShowPercent := True;
  FShowConversion := True;
  FRange := '0.##';
end;

destructor TFunnelCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TFunnelCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TFunnelCtrl.SetItems(AValue: TFunnelItems);
begin
  FItems.Assign(AValue);
end;

function TFunnelCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TFunnelItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TFunnelCtrl.SetShape(AValue: TFunnelShape);
begin
  FShape := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TFunnelCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TFunnelCtrl.SetStageGap(AValue: Integer);
begin
  FStageGap := EnsureRange(AValue, 0, 20);
  FStaticDirty := True;
  Redraw;
end;

procedure TFunnelCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  FStaticDirty := True;
  Redraw;
end;

procedure TFunnelCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TFunnelCtrl.SetShowConversion(AValue: Boolean);
begin
  FShowConversion := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TFunnelCtrl.SetRangeFormat(const AValue: string);
begin
  FRange := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TFunnelCtrl.SetRangeUnit(const AValue: string);
begin
  FUnit := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TFunnelCtrl.FormatValue(const AValue: Double): string;
begin
  Result := Trim(FormatFloat(FRange, AValue) + ' ' + FUnit);
end;

procedure TFunnelCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TFunnelCtrl.BeforeRender;
var
  I, N: Integer;
begin
  N := 0;
  FMax := 0;
  SetLength(FVis, FItems.Count);
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      FVis[N] := I;
      Inc(N);
      FMax := Max(FMax, FItems[I].Value);
    end;
  SetLength(FVis, N);
end;

procedure TFunnelCtrl.DoLayout;
var
  M: Single;
  RightRoom, BottomRoom: Integer;
begin
  M := BorderWidth + 8;
  RightRoom := 0;
  BottomRoom := 0;
  if FShowConversion then
    if FOrientation = coVertical then
      RightRoom := FRenderer.TextWidth('100 %', Font) + 12
    else
      BottomRoom := FRenderer.TextHeight('Ag', Font) + 8;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M - RightRoom, ClientHeight - M - BottomRoom);
  if FPlot.Right - FPlot.Left < 20 then FPlot.Right := FPlot.Left + 20;
  if FPlot.Bottom - FPlot.Top < 20 then FPlot.Bottom := FPlot.Top + 20;
end;

{ U = coordonnee le long des etapes, V = coordonnee en travers }
function TFunnelCtrl.Pt(AU, AValue: Single): TPointF;
begin
  if FOrientation = coVertical then Result := PointF(AValue, AU) else Result := PointF(AU, AValue);
end;

function TFunnelCtrl.AcrossCenter: Single;
begin
  if FOrientation = coVertical then
    Result := (FPlot.Left + FPlot.Right) / 2
  else
    Result := (FPlot.Top + FPlot.Bottom) / 2;
end;

function TFunnelCtrl.AcrossLen: Single;
begin
  if FOrientation = coVertical then
    Result := FPlot.Right - FPlot.Left
  else
    Result := FPlot.Bottom - FPlot.Top;
end;

function TFunnelCtrl.StageLen: Single;
var
  N: Integer;
  Along: Single;
begin
  N := Max(Length(FVis), 1);
  if FOrientation = coVertical then Along := FPlot.Bottom - FPlot.Top else Along := FPlot.Right - FPlot.Left;
  Result := Max((Along - FStageGap * (N - 1)) / N, 2);
end;

function TFunnelCtrl.StageStart(AK: Integer): Single;
begin
  if FOrientation = coVertical then
    Result := FPlot.Top + AK * (StageLen + FStageGap)
  else
    Result := FPlot.Left + AK * (StageLen + FStageGap);
end;

function TFunnelCtrl.WidthOf(const AValue: Double): Single;
begin
  if FMax > 0 then Result := AcrossLen * AValue / FMax else Result := 0;
end;

function TFunnelCtrl.TopWidth(AK: Integer): Single;
begin
  Result := WidthOf(FItems[FVis[AK]].Value);
end;

{ largeur de fin : celle de l'etape suivante (trapeze), la derniere se resserre un peu }
function TFunnelCtrl.BottomWidth(AK: Integer): Single;
begin
  if FShape = fsBars then
    Result := TopWidth(AK)
  else if AK < High(FVis) then
    Result := WidthOf(Min(FItems[FVis[AK + 1]].Value, FItems[FVis[AK]].Value))
  else
    Result := TopWidth(AK) * 0.75;
end;

function TFunnelCtrl.StagePoly(AK: Integer): TArray<TPointF>;
var
  C, U0, U1, WT, WB: Single;
begin
  C := AcrossCenter;
  U0 := StageStart(AK);
  U1 := U0 + StageLen;
  WT := TopWidth(AK) / 2;
  WB := BottomWidth(AK) / 2;
  SetLength(Result, 4);
  Result[0] := Pt(U0, C - WT);
  Result[1] := Pt(U0, C + WT);
  Result[2] := Pt(U1, C + WB);
  Result[3] := Pt(U1, C - WB);
end;

function TFunnelCtrl.PosOf(AIdx: Integer): Integer;
begin
  for Result := 0 to High(FVis) do
    if FVis[Result] = AIdx then Exit;
  Result := -1;
end;

function TFunnelCtrl.LabelOf(AK: Integer): string;
var
  I: Integer;
begin
  I := FVis[AK];
  Result := FItems[I].DisplayName + '  ' + FormatValue(FItems[I].Value);
  if FShowPercent and (FMax > 0) and (FItems[FVis[0]].Value > 0) then
    Result := Result + '  (' + FormatFloat('0.#', 100 * FItems[I].Value / FItems[FVis[0]].Value) + ' %)';
end;

procedure TFunnelCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, TH, TW: Integer;
  C, U, Wd, AvgW, Room: Single;
  Txt: string;
  Prev, Cur: Double;
  P: TPointF;
begin
  inherited PaintStatic(ARenderer);
  if (Length(FVis) = 0) or (FMax <= 0) then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  C := AcrossCenter;
  for K := 0 to High(FVis) do
  begin
    ARenderer.Polygon(StagePoly(K), ChartFill(FItems[FVis[K]].Color, Round(FFillOpacity * 2.55)), NoStroke);
    if ShowItemLabels then
    begin
      Txt := LabelOf(K);
      Wd := Max(TopWidth(K), BottomWidth(K));
      AvgW := (TopWidth(K) + BottomWidth(K)) / 2;
      if FOrientation = coVertical then
      begin
        TW := ARenderer.TextWidth(Txt, Font);
        U := StageStart(K) + StageLen / 2 - TH / 2;
        if (StageLen >= TH + 2) and (TW + 8 <= AvgW) then
          ARenderer.Text(C - TW / 2, U, Txt, Font, TextOn(FItems[FVis[K]].Color))
        else if StageLen >= TH + 2 then
          { etape trop etroite : libelle a droite de la forme }
          ARenderer.Text(C + Wd / 2 + 6, U, Txt, Font, Font.Color);
      end
      else
      begin
        { etapes de gauche a droite : libelle centre, abrege a la longueur de l'etape }
        Room := StageLen - 8;
        if (AvgW >= TH + 2) and (Room >= 12) then
        begin
          Txt := SplitLines(ARenderer, Txt, Room, 1)[0];
          TW := ARenderer.TextWidth(Txt, Font);
          ARenderer.Text(StageStart(K) + StageLen / 2 - TW / 2, C - TH / 2, Txt, Font,
            TextOn(FItems[FVis[K]].Color));
        end;
      end;
    end;
    if FShowConversion and (K > 0) then
    begin
      Prev := FItems[FVis[K - 1]].Value;
      Cur := FItems[FVis[K]].Value;
      if Prev > 0 then
      begin
        Txt := FormatFloat('0.#', 100 * Cur / Prev) + ' %';
        if FOrientation = coVertical then
          ARenderer.Text(FPlot.Right + 12, StageStart(K) - FStageGap / 2 - TH / 2, Txt, Font, Font.Color)
        else
        begin
          P := Pt(StageStart(K) - FStageGap / 2, FPlot.Bottom + 4);
          ARenderer.Text(P.X - ARenderer.TextWidth(Txt, Font) / 2, P.Y, Txt, Font, Font.Color);
        end;
      end;
    end;
  end;
end;

procedure TFunnelCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx, K: Integer;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    K := PosOf(Idx);
    if K < 0 then Continue;
    ARenderer.Polygon(StagePoly(K), NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TFunnelCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K: Integer;
  T, H, F, W, C, U, V: Single;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (Length(FVis) = 0) or (FMax <= 0) then Exit;
  H := StageLen;
  C := AcrossCenter;
  if FOrientation = coVertical then
  begin
    U := AY;
    V := AX;
  end
  else
  begin
    U := AX;
    V := AY;
  end;
  for K := 0 to High(FVis) do
  begin
    T := StageStart(K);
    if (U < T) or (U > T + H) then Continue;
    F := (U - T) / H;
    W := (TopWidth(K) + (BottomWidth(K) - TopWidth(K)) * F) / 2;
    if Abs(V - C) <= W then
    begin
      AIdx := FVis[K];
      ASub := 0;
      Result := True;
    end;
    Exit;
  end;
end;

function TFunnelCtrl.HoverText(AIdx, ASub: Integer): string;
var
  K: Integer;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FItems[AIdx].Value);
  K := PosOf(AIdx);
  if (K >= 0) and (FItems[FVis[0]].Value > 0) then
    Result := Result + ' (' + FormatFloat('0.#', 100 * FItems[AIdx].Value / FItems[FVis[0]].Value) + ' % du total)';
  if K > 0 then
    if FItems[FVis[K - 1]].Value > 0 then
      Result := Result + '  conversion ' +
        FormatFloat('0.#', 100 * FItems[AIdx].Value / FItems[FVis[K - 1]].Value) + ' %';
end;

function TFunnelCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Right - FPlot.Left, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Bottom - FPlot.Top, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
