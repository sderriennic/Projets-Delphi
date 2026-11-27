{******************************************************************************
 * Dergen.Chart.Timeline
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
unit Dergen.Chart.Timeline;

{ TTimelineCtrl - frise chronologique (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : evenements (Start, Finish en TDateTime ; Finish <= Start = evenement ponctuel, sinon periode)
  Axe des valeurs = temps ; RangeFormat = format de date (FormatDateTime)
  Les libelles sont repartis automatiquement au-dessus / au-dessous de la ligne (a droite / a gauche en
  vertical), sur plusieurs niveaux, pour ne pas se recouvrir
  ShowItemLabels : ajoute la date au libelle
  Orientation : coHorizontal par defaut (temps en X) ou coVertical (temps en Y)
  Survol : Idx = evenement, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.DateUtils,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TTimelineItem = class(TChartItem)
  private
    FStart, FFinish: TDateTime;
    procedure SetStart(const AValue: TDateTime);
    procedure SetFinish(const AValue: TDateTime);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function IsSpan: Boolean;
  published
    property Start: TDateTime read FStart write SetStart;
    property Finish: TDateTime read FFinish write SetFinish;
  end;

  TTimelineItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TTimelineItem;
    procedure SetItem(AIndex: Integer; AValue: TTimelineItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TTimelineItem;
    property Items[Index: Integer]: TTimelineItem read GetItem write SetItem; default;
  end;

  TTimelineCtrl = class(TCartesianChart)
  private
    FItems: TTimelineItems;
    FMarkerSize, FLineWidth: Integer;
    FSide, FLevel: TArray<Integer>;
    FLabelRect: TArray<TRectF>;
    FLabelText: TArray<string>;
    procedure SetItems(AValue: TTimelineItems);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetLineWidth(AValue: Integer);
    procedure Arrange;
    function EventPoint(AIndex: Integer): TPointF;
    function SpanRect(AIndex: Integer): TRectF;
    function CaptionOf(AIndex: Integer): string;
    procedure SortByPixel(var AOrder: TArray<Integer>; const APix: TArray<Single>);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure CalcAxis; override;
    function FormatValue(const AValue: Double): string; override;
    procedure DoLayout; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AStart, AFinish: TDateTime; const ACaption: string = '';
      AColor: TColor = clNone): TTimelineItem;
  published
    property Items: TTimelineItems read FItems write SetItems;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 10;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 3;
    property Orientation default coHorizontal;
    property RangeFormat;
  end;

implementation

const
  DayRaster: array[0..9] of Integer = (1, 2, 5, 7, 14, 30, 60, 91, 182, 365);

{ TTimelineItem }

constructor TTimelineItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FStart := Date;
  FFinish := 0;
end;

procedure TTimelineItem.Assign(ASource: TPersistent);
begin
  if ASource is TTimelineItem then
  begin
    FStart := TTimelineItem(ASource).FStart;
    FFinish := TTimelineItem(ASource).FFinish;
  end;
  inherited Assign(ASource);
end;

procedure TTimelineItem.ClearData;
begin
  FFinish := 0;
  Changed(False);
end;

function TTimelineItem.DataCount: Integer;
begin
  Result := 2;
end;

function TTimelineItem.IsSpan: Boolean;
begin
  Result := FFinish > FStart;
end;

procedure TTimelineItem.SetStart(const AValue: TDateTime);
begin
  FStart := AValue;
  Changed(False);
end;

procedure TTimelineItem.SetFinish(const AValue: TDateTime);
begin
  FFinish := AValue;
  Changed(False);
end;

{ TTimelineItems }

constructor TTimelineItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TTimelineItem);
end;

function TTimelineItems.Add: TTimelineItem;
begin
  Result := TTimelineItem(inherited Add);
end;

function TTimelineItems.GetItem(AIndex: Integer): TTimelineItem;
begin
  Result := TTimelineItem(inherited GetItem(AIndex));
end;

procedure TTimelineItems.SetItem(AIndex: Integer; AValue: TTimelineItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TTimelineCtrl }

constructor TTimelineCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TTimelineItems.Create(Self);
  FMarkerSize := 10;
  FLineWidth := 3;
  Orientation := coHorizontal;
  RangeFormat := 'dd/mm/yy';
  Width := 480;
  Height := 240;
end;

destructor TTimelineCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TTimelineCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TTimelineCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TTimelineCtrl.SetItems(AValue: TTimelineItems);
begin
  FItems.Assign(AValue);
end;

function TTimelineCtrl.AddItem(AStart, AFinish: TDateTime; const ACaption: string;
  AColor: TColor): TTimelineItem;
begin
  Result := FItems.Add;
  Result.Start := AStart;
  Result.Finish := AFinish;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TTimelineCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 4, 30);
  Redraw;
end;

procedure TTimelineCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

{ ---- axe du temps ---- }

function TTimelineCtrl.CategoryCount: Integer;
begin
  Result := 1;
end;

function TTimelineCtrl.CategoryLabel(AIndex: Integer): string;
begin
  Result := '';
end;

function TTimelineCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TTimelineCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
  First: Boolean;
  E: Double;
begin
  First := True;
  AMin := Date;
  AMax := Date + 30;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    E := Max(FItems[I].Start, FItems[I].Finish);
    if First then
    begin
      AMin := FItems[I].Start;
      AMax := E;
      First := False;
    end
    else
    begin
      AMin := Min(AMin, FItems[I].Start);
      AMax := Max(AMax, E);
    end;
  end;
end;

procedure TTimelineCtrl.CalcAxis;
var
  Lo, Hi, Pad: Double;
  I, St: Integer;
begin
  if AutoRange then
  begin
    DataRange(Lo, Hi);
    { marge pour que les libelles des extremites restent lisibles }
    Pad := Max((Hi - Lo) * 0.06, 1);
    Lo := Floor(Lo - Pad);
    Hi := Ceil(Hi + Pad);
  end
  else
  begin
    Lo := RangeMin;
    Hi := RangeMax;
  end;
  if Hi - Lo < 1 then Hi := Lo + 1;
  St := DayRaster[High(DayRaster)];
  for I := 0 to High(DayRaster) do
    if (Hi - Lo) / DayRaster[I] <= GridCount * 2 then
    begin
      St := DayRaster[I];
      Break;
    end;
  SetAxis(Lo, Hi, St);
end;

function TTimelineCtrl.FormatValue(const AValue: Double): string;
begin
  try
    Result := Trim(FormatDateTime(RangeFormat, AValue) + ' ' + RangeUnit);
  except
    Result := FloatToStr(AValue);
  end;
end;

{ ---- geometrie ---- }

function TTimelineCtrl.EventPoint(AIndex: Integer): TPointF;
begin
  Result := PointAt(CatCenter(0), ValuePix(FItems[AIndex].Start));
end;

function TTimelineCtrl.SpanRect(AIndex: Integer): TRectF;
var
  C: Single;
begin
  C := CatCenter(0);
  Result := AxisRect(C - FLineWidth - 1, C + FLineWidth + 1,
    ValuePix(FItems[AIndex].Start), ValuePix(FItems[AIndex].Finish));
end;

function TTimelineCtrl.CaptionOf(AIndex: Integer): string;
begin
  Result := FItems[AIndex].DisplayName;
  if ShowItemLabels then Result := Result + ' (' + FormatValue(FItems[AIndex].Start) + ')';
end;

procedure TTimelineCtrl.SortByPixel(var AOrder: TArray<Integer>; const APix: TArray<Single>);
var
  I, J, T: Integer;
begin
  { tri par insertion : peu d'evenements }
  for I := 1 to High(AOrder) do
  begin
    T := AOrder[I];
    J := I - 1;
    while (J >= 0) and (APix[AOrder[J]] > APix[T]) do
    begin
      AOrder[J + 1] := AOrder[J];
      Dec(J);
    end;
    AOrder[J + 1] := T;
  end;
end;

{ repartition des libelles : cote (+1 = haut / droite, -1 = bas / gauche) et niveau de chacun }
procedure TTimelineCtrl.Arrange;
const
  MaxLevels = 12;
var
  N, I, K, L, S, Side, Max1, Pick: Integer;
  TH, TW, WMax: Integer;
  Pix: TArray<Single>;
  Ord1: TArray<Integer>;
  Last: array[0..1, 0..MaxLevels - 1] of Single;
  Lo, Hi, D, Half: Single;
  P: TPointF;
  Horz: Boolean;
begin
  N := FItems.Count;
  SetLength(FSide, N);
  SetLength(FLevel, N);
  SetLength(FLabelRect, N);
  SetLength(FLabelText, N);
  SetLength(Pix, N);
  SetLength(Ord1, N);
  for K := 0 to 1 do
    for L := 0 to MaxLevels - 1 do
      Last[K, L] := -1E9;
  Horz := Orientation = coHorizontal;
  TH := FRenderer.TextHeight('Ag', Font);
  WMax := 0;
  for I := 0 to N - 1 do
  begin
    Ord1[I] := I;
    FLabelText[I] := CaptionOf(I);
    WMax := Max(WMax, FRenderer.TextWidth(FLabelText[I], Font));
    P := EventPoint(I);
    if Horz then Pix[I] := P.X else Pix[I] := P.Y;
  end;
  SortByPixel(Ord1, Pix);
  if Horz then
  begin
    Half := (FPlot.Height / 2) - 8;
    Max1 := Trunc(Half / (TH + 6));
  end
  else
  begin
    Half := (FPlot.Width / 2) - 8;
    Max1 := Trunc(Half / (WMax + 12));
  end;
  Max1 := EnsureRange(Max1, 1, MaxLevels);
  for K := 0 to N - 1 do
  begin
    I := Ord1[K];
    if not FItems[I].Visible then Continue;
    TW := FRenderer.TextWidth(FLabelText[I], Font);
    if Horz then
    begin
      Lo := Pix[I] - 2;
      Hi := Pix[I] + TW + 6;
    end
    else
    begin
      Lo := Pix[I] - TH / 2 - 1;
      Hi := Pix[I] + TH / 2 + 1;
    end;
    { cote prefere : on alterne ; on prend le plus bas niveau libre }
    Pick := -1;
    Side := K mod 2;
    for L := 0 to Max1 - 1 do
    begin
      for S := 0 to 1 do
      begin
        Side := (K + S) mod 2;
        if Last[Side, L] <= Lo then
        begin
          Pick := L;
          Break;
        end;
      end;
      if Pick >= 0 then Break;
    end;
    if Pick < 0 then
    begin
      { aucun emplacement libre : on prend le niveau le plus avance du cote prefere }
      Side := K mod 2;
      Pick := Max1 - 1;
    end;
    Last[Side, Pick] := Hi;
    FSide[I] := Side;
    FLevel[I] := Pick;
    P := EventPoint(I);
    if Horz then
    begin
      D := 12 + Pick * (TH + 6);
      if Side = 0 then
        FLabelRect[I] := RectF(P.X + 3, P.Y - D - TH, P.X + 3 + TW, P.Y - D)
      else
        FLabelRect[I] := RectF(P.X + 3, P.Y + D, P.X + 3 + TW, P.Y + D + TH);
    end
    else
    begin
      D := 12 + Pick * (WMax + 12);
      if Side = 0 then
        FLabelRect[I] := RectF(P.X + D + 3, P.Y - TH / 2, P.X + D + 3 + TW, P.Y + TH / 2)
      else
        FLabelRect[I] := RectF(P.X - D - 3 - TW, P.Y - TH / 2, P.X - D - 3, P.Y + TH / 2);
    end;
  end;
end;

procedure TTimelineCtrl.DoLayout;
begin
  inherited DoLayout;
  Arrange;
end;

{ ---- dessin ---- }

procedure TTimelineCtrl.PaintData(ARenderer: TChartRenderer);
var
  I: Integer;
  A, B, P, Q: TPointF;
  Col: TColor;
  R: TRectF;
  Stem: TColor;
begin
  Stem := ChartBlend(Font.Color, Color, 0.55);
  A := PointAt(CatCenter(0), ValuePix(FEffMin));
  B := PointAt(CatCenter(0), ValuePix(FEffMax));
  ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(Stem, 2));
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    Col := FItems[I].Color;
    P := EventPoint(I);
    { tige vers le libelle }
    if Orientation = coHorizontal then
    begin
      if FSide[I] = 0 then Q := PointF(P.X, FLabelRect[I].Bottom) else Q := PointF(P.X, FLabelRect[I].Top);
    end
    else
    begin
      if FSide[I] = 0 then Q := PointF(FLabelRect[I].Left - 3, P.Y) else Q := PointF(FLabelRect[I].Right + 3, P.Y);
    end;
    ARenderer.Line(P.X, P.Y, Q.X, Q.Y, ChartStroke(Col, 1.2));
    if FItems[I].IsSpan then
    begin
      R := SpanRect(I);
      FillBar(ARenderer, R.Left, R.Top, R.Width, R.Height, Col, ChartStroke(ChartBlend(Col, clBlack, 0.25), 1));
    end;
    DrawMarker(ARenderer, msCircle, P.X, P.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3), 255);
    ARenderer.LabelText(FLabelRect[I].Left, FLabelRect[I].Top, FLabelText[I], Font, Font.Color);
  end;
end;

procedure TTimelineCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx: Integer;
  P: TPointF;
  R: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or (Idx >= Length(FLabelRect)) or not FItems[Idx].Visible then Continue;
    P := EventPoint(Idx);
    ARenderer.Ellipse(P.X, P.Y, FMarkerSize / 2 + 3, FMarkerSize / 2 + 3, NoFill, ChartStroke(ColorSelection, 2.5));
    R := FLabelRect[Idx];
    ARenderer.Rectangle(R.Left - 2, R.Top - 1, R.Width + 4, R.Height + 2, NoFill, ChartStroke(ColorSelection, 1.5));
  end;
end;

function TTimelineCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  P: TPointF;
  R: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for I := Min(FItems.Count, Length(FLabelRect)) - 1 downto 0 do
  begin
    if not FItems[I].Visible then Continue;
    P := EventPoint(I);
    R := FLabelRect[I];
    if (Sqr(AX - P.X) + Sqr(AY - P.Y) <= Sqr(FMarkerSize / 2 + 4)) or
      ((AX >= R.Left - 2) and (AX <= R.Right + 2) and (AY >= R.Top - 1) and (AY <= R.Bottom + 1)) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
    if FItems[I].IsSpan then
    begin
      R := SpanRect(I);
      if (AX >= R.Left) and (AX <= R.Right) and (AY >= R.Top) and (AY <= R.Bottom) then
      begin
        AIdx := I;
        ASub := 0;
        Result := True;
        Exit;
      end;
    end;
  end;
end;

function TTimelineCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatDateTime('dd/mm/yyyy', FItems[AIdx].Start);
  if FItems[AIdx].IsSpan then
    Result := Result + ' > ' + FormatDateTime('dd/mm/yyyy', FItems[AIdx].Finish) +
      ' (' + IntToStr(Round(FItems[AIdx].Finish - FItems[AIdx].Start)) + ' j)';
end;

end.
