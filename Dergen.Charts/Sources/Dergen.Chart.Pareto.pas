{******************************************************************************
 * Dergen.Chart.Pareto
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
unit Dergen.Chart.Pareto;

{ TParetoCtrl - diagramme de Pareto (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : une barre par categorie (Value >= 0) ; AddItem(AValue, ACaption, AColor)
  Les barres sont triees automatiquement par valeur decroissante ; une courbe donne le cumul en %
  (2e axe : a droite en vertical, en haut en horizontal ; l'axe principal va de 0 au total)
  ThresholdPercent : repere horizontal (defaut 80 %, 0 = aucun) ; HighlightVital attenue les barres
                     situees apres le franchissement du seuil (les "quelques-uns qui comptent")
  LineColor    : couleur de la courbe cumulee (clNone = rouge par defaut)
  LineWidth / ShowMarkers / MarkerSize : aspect de la courbe
  BarWidth     : largeur des barres en % de la place de la categorie
  ShowItemLabels : valeur de chaque barre
  Orientation : coVertical ou coHorizontal
  Survol : Idx = element, Sub = 0 (barre) ou 1 (point de la courbe cumulee) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TParetoItem = class(TChartItem)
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

  TParetoItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TParetoItem;
    procedure SetItem(AIndex: Integer; AValue: TParetoItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TParetoItem;
    property Items[Index: Integer]: TParetoItem read GetItem write SetItem; default;
  end;

  TParetoCtrl = class(TCartesianChart)
  private
    FItems: TParetoItems;
    FThreshold, FLineWidth, FMarkerSize, FBarWidth: Integer;
    FShowMarkers, FHighlightVital: Boolean;
    FLineColor: TColor;
    FOrder: TArray<Integer>;      // position -> element (tri decroissant)
    FCum: TArray<Double>;         // cumul en % apres chaque position
    FTotal: Double;
    procedure SetItems(AValue: TParetoItems);
    procedure SetThreshold(AValue: Integer);
    procedure SetLineWidth(AValue: Integer);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetBarWidth(AValue: Integer);
    procedure SetShowMarkers(AValue: Boolean);
    procedure SetHighlightVital(AValue: Boolean);
    procedure SetLineColor(AValue: TColor);
    function CurveColor: TColor;
    function CumPoint(APos: Integer): TPointF;
    function BarRect(APos: Integer): TRectF;
    function VitalCount: Integer;
    procedure DrawSecondaryAxis(ARenderer: TChartRenderer);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure CollectNotes(var ANotes: TArray<TChartNote>); override;
    procedure ItemsChanged; override;
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    function SecondaryMargin: Integer; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = ''; AColor: TColor = clNone): TParetoItem;
  published
    property Items: TParetoItems read FItems write SetItems;
    property ThresholdPercent: Integer read FThreshold write SetThreshold default 80;
    property HighlightVital: Boolean read FHighlightVital write SetHighlightVital default False;
    property LineColor: TColor read FLineColor write SetLineColor default clNone;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property ShowMarkers: Boolean read FShowMarkers write SetShowMarkers default True;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 7;
    property BarWidth: Integer read FBarWidth write SetBarWidth default 70;
  end;

implementation

{ TParetoItem }

constructor TParetoItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TParetoItem.Assign(ASource: TPersistent);
begin
  if ASource is TParetoItem then
    FValue := TParetoItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TParetoItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TParetoItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TParetoItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TParetoItems }

constructor TParetoItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TParetoItem);
end;

function TParetoItems.Add: TParetoItem;
begin
  Result := TParetoItem(inherited Add);
end;

function TParetoItems.GetItem(AIndex: Integer): TParetoItem;
begin
  Result := TParetoItem(inherited GetItem(AIndex));
end;

procedure TParetoItems.SetItem(AIndex: Integer; AValue: TParetoItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TParetoCtrl }

constructor TParetoCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TParetoItems.Create(Self);
  FThreshold := 80;
  FLineColor := clNone;
  FLineWidth := 2;
  FMarkerSize := 7;
  FBarWidth := 70;
  FShowMarkers := True;
end;

destructor TParetoCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TParetoCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TParetoCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TParetoCtrl.SetItems(AValue: TParetoItems);
begin
  FItems.Assign(AValue);
end;

function TParetoCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TParetoItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TParetoCtrl.SetThreshold(AValue: Integer);
begin
  FThreshold := EnsureRange(AValue, 0, 100);
  Redraw;
end;

procedure TParetoCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TParetoCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 30);
  Redraw;
end;

procedure TParetoCtrl.SetBarWidth(AValue: Integer);
begin
  FBarWidth := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TParetoCtrl.SetShowMarkers(AValue: Boolean);
begin
  FShowMarkers := AValue;
  Redraw;
end;

procedure TParetoCtrl.SetHighlightVital(AValue: Boolean);
begin
  FHighlightVital := AValue;
  Redraw;
end;

procedure TParetoCtrl.SetLineColor(AValue: TColor);
begin
  FLineColor := AValue;
  Redraw;
end;

function TParetoCtrl.CurveColor: TColor;
begin
  if FLineColor <> clNone then Result := FLineColor else Result := $2F3FD4;
end;

{ tri decroissant (stable) et cumul en % ; les elements masques comptent pour 0 }
procedure TParetoCtrl.BeforeRender;
var
  N, I, J, T: Integer;
  Acc: Double;
  function ItemVal(AItem: Integer): Double;
  begin
    if FItems[AItem].Visible then Result := FItems[AItem].Value else Result := 0;
  end;
begin
  N := FItems.Count;
  SetLength(FOrder, N);
  SetLength(FCum, N);
  for I := 0 to N - 1 do
    FOrder[I] := I;
  for I := 1 to N - 1 do
  begin
    T := FOrder[I];
    J := I - 1;
    while (J >= 0) and (ItemVal(T) > ItemVal(FOrder[J])) do
    begin
      FOrder[J + 1] := FOrder[J];
      Dec(J);
    end;
    FOrder[J + 1] := T;
  end;
  FTotal := 0;
  for I := 0 to N - 1 do
    FTotal := FTotal + ItemVal(I);
  Acc := 0;
  for I := 0 to N - 1 do
  begin
    Acc := Acc + ItemVal(FOrder[I]);
    if FTotal > 0 then FCum[I] := Acc / FTotal * 100 else FCum[I] := 0;
  end;
end;

{ la legende decrit aussi la courbe de cumul et le seuil, en plus des barres }
procedure TParetoCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
begin
  AddNote(ANotes, 'Cumul (%)', CurveColor, nkLine);
  if FThreshold > 0 then
    AddNote(ANotes, 'Seuil ' + IntToStr(FThreshold) + ' %', CurveColor, nkLine);
end;

function TParetoCtrl.CategoryCount: Integer;
begin
  Result := FItems.Count;
end;

function TParetoCtrl.CategoryLabel(AIndex: Integer): string;
begin
  if AIndex < Length(FOrder) then Result := FItems[FOrder[AIndex]].DisplayName else Result := '';
end;

function TParetoCtrl.IncludeZero: Boolean;
begin
  Result := True;
end;

procedure TParetoCtrl.DataRange(out AMin, AMax: Double);
begin
  AMin := 0;
  AMax := Max(FTotal, 1);
end;

function TParetoCtrl.SecondaryMargin: Integer;
begin
  if Orientation = coVertical then
    Result := FRenderer.TextWidth('100 %', Font) + 10
  else
    Result := FRenderer.TextHeight('Ag', Font) + 8;
end;

function TParetoCtrl.CumPoint(APos: Integer): TPointF;
begin
  Result := PointAt(CatCenter(APos), ValuePix(FCum[APos] / 100 * FTotal));
end;

function TParetoCtrl.BarRect(APos: Integer): TRectF;
var
  W: Single;
begin
  W := CatBand * FBarWidth / 100;
  Result := AxisRect(CatCenter(APos) - W / 2, CatCenter(APos) + W / 2, ValuePix(0),
    ValuePix(FItems[FOrder[APos]].Value));
end;

{ nombre de barres necessaires pour atteindre le seuil }
function TParetoCtrl.VitalCount: Integer;
begin
  Result := 0;
  while (Result < Length(FCum)) and (FCum[Result] < FThreshold) do
    Inc(Result);
  Result := Min(Result + 1, Length(FCum));
end;

procedure TParetoCtrl.DrawSecondaryAxis(ARenderer: TChartRenderer);
var
  I: Integer;
  P: TPointF;
  Txt: string;
  Pen: TChartStroke;
begin
  if FTotal <= 0 then Exit;
  Pen := ChartStroke(CurveColor, 1);
  for I := 0 to 5 do
  begin
    Txt := IntToStr(I * 20) + ' %';
    P := PointAt(CatStart + CatLength, ValuePix(I * 20 / 100 * FTotal));
    if Orientation = coVertical then
    begin
      ARenderer.Line(P.X, P.Y, P.X + 4, P.Y, Pen);
      ARenderer.Text(P.X + 7, P.Y - ARenderer.TextHeight(Txt, Font) / 2, Txt, Font, CurveColor);
    end
    else
    begin
      ARenderer.Line(P.X, FPlot.Top, P.X, FPlot.Top - 4, Pen);
      ARenderer.Text(P.X - ARenderer.TextWidth(Txt, Font) / 2, FPlot.Top - 6 - ARenderer.TextHeight(Txt, Font),
        Txt, Font, CurveColor);
    end;
  end;
end;

procedure TParetoCtrl.PaintStatic(ARenderer: TChartRenderer);
begin
  inherited PaintStatic(ARenderer);
  DrawSecondaryAxis(ARenderer);
end;

procedure TParetoCtrl.PaintData(ARenderer: TChartRenderer);
var
  I, V, TH, TW: Integer;
  Rc: TRectF;
  Col: TColor;
  Alpha: Integer;
  Pts: TArray<TPointF>;
  A, B: TPointF;
  Txt: string;
begin
  if Length(FOrder) <> FItems.Count then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  V := VitalCount;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[FOrder[I]].Visible then Continue;
    Rc := BarRect(I);
    Col := FItems[FOrder[I]].Color;
    Alpha := 255;
    if FHighlightVital and (I >= V) then Alpha := 110;
    FillBar(ARenderer, Rc.Left, Rc.Top, Rc.Width, Rc.Height, Col, ChartStroke(ChartBlend(Col, clBlack, 0.3), 1),
      Alpha);
    if ShowItemLabels then
    begin
      Txt := FormatValue(FItems[FOrder[I]].Value);
      TW := ARenderer.TextWidth(Txt, Font);
      if Orientation = coVertical then
      begin
        if TW + 2 <= Rc.Width then
          ARenderer.LabelText(Rc.Left + Rc.Width / 2 - TW / 2, Rc.Top + 3, Txt, Font, Font.Color);
      end
      else if TH + 2 <= Rc.Height then
        ARenderer.LabelText(Rc.Right - TW - 4, Rc.Top + Rc.Height / 2 - TH / 2, Txt, Font, Font.Color);
    end;
  end;
  if FTotal <= 0 then Exit;
  { seuil }
  if FThreshold > 0 then
  begin
    A := PointAt(CatStart, ValuePix(FThreshold / 100 * FTotal));
    B := PointAt(CatStart + CatLength, ValuePix(FThreshold / 100 * FTotal));
    ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(CurveColor, 1, 150, cdDash));
  end;
  { courbe cumulee }
  SetLength(Pts, FItems.Count);
  for I := 0 to FItems.Count - 1 do
    Pts[I] := CumPoint(I);
  if Length(Pts) >= 2 then ARenderer.Polyline(Pts, ChartStroke(CurveColor, FLineWidth));
  if FShowMarkers or (Length(Pts) = 1) then
    for I := 0 to High(Pts) do
      DrawMarker(ARenderer, msCircle, Pts[I].X, Pts[I].Y, FMarkerSize, CurveColor,
        ChartBlend(CurveColor, clBlack, 0.3));
end;

procedure TParetoCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, G, S, P: Integer;
  Rc: TRectF;
  C: TPointF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then
    begin
      G := FSelIdx;
      S := FSelSub;
    end
    else
    begin
      G := FHoverIdx;
      S := FHoverSub;
    end;
    if (G < 0) or (G >= FItems.Count) or (Length(FOrder) <> FItems.Count) then Continue;
    P := 0;
    while (P < Length(FOrder)) and (FOrder[P] <> G) do
      Inc(P);
    if P >= Length(FOrder) then Continue;
    if S = 1 then
    begin
      C := CumPoint(P);
      ARenderer.Ellipse(C.X, C.Y, FMarkerSize / 2 + 3, FMarkerSize / 2 + 3, NoFill,
        ChartStroke(ColorSelection, 2.5));
    end
    else
    begin
      Rc := BarRect(P);
      ARenderer.Rectangle(Rc.Left - 1, Rc.Top - 1, Rc.Width + 2, Rc.Height + 2, NoFill,
        ChartStroke(ColorSelection, 2.5));
    end;
  end;
end;

function TParetoCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  C: TPointF;
  Rc: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (Length(FOrder) <> FItems.Count) or (FTotal <= 0) then Exit;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[FOrder[I]].Visible then Continue;
    C := CumPoint(I);
    if Sqr(AX - C.X) + Sqr(AY - C.Y) <= Sqr(FMarkerSize / 2 + 4) then
    begin
      AIdx := FOrder[I];
      ASub := 1;
      Result := True;
      Exit;
    end;
  end;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[FOrder[I]].Visible then Continue;
    Rc := BarRect(I);
    if (AX >= Rc.Left) and (AX <= Rc.Right) and (AY >= Rc.Top) and (AY <= Rc.Bottom) then
    begin
      AIdx := FOrder[I];
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TParetoCtrl.HoverText(AIdx, ASub: Integer): string;
var
  P: Integer;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FItems[AIdx].Value);
  P := 0;
  while (P < Length(FOrder)) and (FOrder[P] <> AIdx) do
    Inc(P);
  if (P < Length(FOrder)) and (FTotal > 0) then
  begin
    Result := Result + ' (' + FormatFloat('0.#', FItems[AIdx].Value / FTotal * 100) + ' %)';
    if ASub = 1 then Result := Result + ' - cumul : ' + FormatFloat('0.#', FCum[P]) + ' %';
  end;
end;

end.
