{******************************************************************************
 * Dergen.Chart.BoxPlot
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
unit Dergen.Chart.BoxPlot;

{ TBoxPlotCtrl - boite a moustaches (box plot) (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : groupes d'echantillons (TDistributionGroup) ; AddItem(ACaption, AColor) puis AddData / SetData
  Boite : Q1 - Q3, trait = mediane ; moustaches : dernieres valeurs a moins de WhiskerFactor x (Q3 - Q1)
          de la boite (WhiskerFactor = 0 : minimum et maximum) ; les valeurs au-dela sont des points isoles
  ShowOutliers : points isoles ; ShowMean : losange de la moyenne ; BoxWidth : % de la bande
  ShowItemLabels : valeur de la mediane a cote de la boite
  Orientation : coVertical ou coHorizontal
  Survol : Idx = groupe, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Stats;

type
  TBoxPlotCtrl = class(TCartesianChart)
  private
    FItems: TDistributionItems;
    FBoxWidth, FFillOpacity: Integer;
    FWhiskerFactor: Double;
    FShowOutliers, FShowMean, FDirty: Boolean;
    FQ1, FMed, FQ3, FWLo, FWHi: TArray<Double>;
    procedure SetItems(AValue: TDistributionItems);
    procedure SetBoxWidth(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetWhiskerFactor(const AValue: Double);
    procedure SetShowOutliers(AValue: Boolean);
    procedure SetShowMean(AValue: Boolean);
    function HasData(AG: Integer): Boolean;
    function HalfBox: Single;
    procedure Compute;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TDistributionGroup;
  published
    property Items: TDistributionItems read FItems write SetItems;
    property BoxWidth: Integer read FBoxWidth write SetBoxWidth default 50;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 60;
    property WhiskerFactor: Double read FWhiskerFactor write SetWhiskerFactor;
    property ShowOutliers: Boolean read FShowOutliers write SetShowOutliers default True;
    property ShowMean: Boolean read FShowMean write SetShowMean default True;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


constructor TBoxPlotCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TDistributionItems.Create(Self);
  FBoxWidth := 50;
  FFillOpacity := 60;
  FWhiskerFactor := 1.5;
  FShowOutliers := True;
  FShowMean := True;
  FDirty := True;
end;

destructor TBoxPlotCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TBoxPlotCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TBoxPlotCtrl.SetItems(AValue: TDistributionItems);
begin
  FItems.Assign(AValue);
end;

function TBoxPlotCtrl.AddItem(const ACaption: string; AColor: TColor): TDistributionGroup;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TBoxPlotCtrl.SetBoxWidth(AValue: Integer);
begin
  FBoxWidth := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TBoxPlotCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TBoxPlotCtrl.SetWhiskerFactor(const AValue: Double);
begin
  FWhiskerFactor := Max(AValue, 0);
  FDirty := True;
  Redraw;
end;

procedure TBoxPlotCtrl.SetShowOutliers(AValue: Boolean);
begin
  FShowOutliers := AValue;
  Redraw;
end;

procedure TBoxPlotCtrl.SetShowMean(AValue: Boolean);
begin
  FShowMean := AValue;
  Redraw;
end;

procedure TBoxPlotCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ quartiles et moustaches de chaque groupe }
procedure TBoxPlotCtrl.Compute;
var
  G, I, N: Integer;
  V, Lo, Hi, Fence: Double;
begin
  N := FItems.Count;
  SetLength(FQ1, N);
  SetLength(FMed, N);
  SetLength(FQ3, N);
  SetLength(FWLo, N);
  SetLength(FWHi, N);
  for G := 0 to N - 1 do
  begin
    if FItems[G].Count = 0 then
    begin
      FQ1[G] := 0;
      FMed[G] := 0;
      FQ3[G] := 0;
      FWLo[G] := 0;
      FWHi[G] := 0;
      Continue;
    end;
    FQ1[G] := FItems[G].Quantile(0.25);
    FMed[G] := FItems[G].Median;
    FQ3[G] := FItems[G].Quantile(0.75);
    if FWhiskerFactor <= 0 then
    begin
      FWLo[G] := FItems[G].Minimum;
      FWHi[G] := FItems[G].Maximum;
    end
    else
    begin
      Fence := FWhiskerFactor * (FQ3[G] - FQ1[G]);
      Lo := FQ1[G];
      Hi := FQ3[G];
      for I := 0 to FItems[G].DataCount - 1 do
      begin
        V := FItems[G].Data[I];
        if IsNaN(V) then Continue;
        if (V >= FQ1[G] - Fence) and (V < Lo) then Lo := V;
        if (V <= FQ3[G] + Fence) and (V > Hi) then Hi := V;
      end;
      FWLo[G] := Lo;
      FWHi[G] := Hi;
    end;
  end;
end;

procedure TBoxPlotCtrl.BeforeRender;
begin
  if FDirty or (Length(FQ1) <> FItems.Count) then
  begin
    Compute;
    FDirty := False;
  end;
end;

function TBoxPlotCtrl.HasData(AG: Integer): Boolean;
begin
  Result := (AG >= 0) and (AG < Length(FQ1)) and (AG < FItems.Count) and FItems[AG].Visible and
    (FItems[AG].Count > 0);
end;

function TBoxPlotCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TBoxPlotCtrl.DataRange(out AMin, AMax: Double);
var
  G: Integer;
  First: Boolean;
  Lo, Hi: Double;
begin
  First := True;
  AMin := 0;
  AMax := 1;
  for G := 0 to FItems.Count - 1 do
  begin
    if not (FItems[G].Visible and (FItems[G].Count > 0)) then Continue;
    if FShowOutliers then
    begin
      Lo := FItems[G].Minimum;
      Hi := FItems[G].Maximum;
    end
    else if G < Length(FWLo) then
    begin
      Lo := FWLo[G];
      Hi := FWHi[G];
    end
    else
    begin
      Lo := FItems[G].Minimum;
      Hi := FItems[G].Maximum;
    end;
    if First then
    begin
      AMin := Lo;
      AMax := Hi;
      First := False;
    end
    else
    begin
      AMin := Min(AMin, Lo);
      AMax := Max(AMax, Hi);
    end;
  end;
end;

function TBoxPlotCtrl.HalfBox: Single;
begin
  Result := CatBand * FBoxWidth / 200;
end;

procedure TBoxPlotCtrl.PaintData(ARenderer: TChartRenderer);
var
  G, I, TH: Integer;
  C, HW, Cap: Single;
  Col, Dark: TColor;
  B: TRectF;
  P, Q: TPointF;
  V: Double;
  Txt: string;
  Line: TChartStroke;
begin
  if Length(FQ1) <> FItems.Count then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  HW := HalfBox;
  Cap := HW / 2;
  for G := 0 to FItems.Count - 1 do
  begin
    if not HasData(G) then Continue;
    Col := FItems[G].Color;
    Dark := ChartBlend(Col, clBlack, 0.45);
    Line := ChartStroke(Dark, 1.5);
    C := CatCenter(G);
    { moustaches et capuchons }
    P := PointAt(C, ValuePix(FWLo[G]));
    Q := PointAt(C, ValuePix(FQ1[G]));
    ARenderer.Line(P.X, P.Y, Q.X, Q.Y, Line);
    P := PointAt(C, ValuePix(FQ3[G]));
    Q := PointAt(C, ValuePix(FWHi[G]));
    ARenderer.Line(P.X, P.Y, Q.X, Q.Y, Line);
    P := PointAt(C - Cap, ValuePix(FWLo[G]));
    Q := PointAt(C + Cap, ValuePix(FWLo[G]));
    ARenderer.Line(P.X, P.Y, Q.X, Q.Y, Line);
    P := PointAt(C - Cap, ValuePix(FWHi[G]));
    Q := PointAt(C + Cap, ValuePix(FWHi[G]));
    ARenderer.Line(P.X, P.Y, Q.X, Q.Y, Line);
    { boite }
    B := AxisRect(C - HW, C + HW, ValuePix(FQ1[G]), ValuePix(FQ3[G]));
    FillBar(ARenderer, B.Left, B.Top, Max(B.Width, 1), Max(B.Height, 1), Col, Line,
      Round(FFillOpacity * 2.55));
    { mediane }
    P := PointAt(C - HW, ValuePix(FMed[G]));
    Q := PointAt(C + HW, ValuePix(FMed[G]));
    ARenderer.Line(P.X, P.Y, Q.X, Q.Y, ChartStroke(Dark, 3));
    { points isoles }
    if FShowOutliers then
      for I := 0 to FItems[G].DataCount - 1 do
      begin
        V := FItems[G].Data[I];
        if IsNaN(V) or ((V >= FWLo[G]) and (V <= FWHi[G])) then Continue;
        P := PointAt(C, ValuePix(V));
        ARenderer.Marker(msCircle, P.X, P.Y, 6, clWhite, Dark);
      end;
    if FShowMean then
    begin
      P := PointAt(C, ValuePix(FItems[G].Mean));
      ARenderer.Marker(msDiamond, P.X, P.Y, 9, clWhite, Dark);
    end;
    if ShowItemLabels then
    begin
      Txt := FormatValue(FMed[G]);
      P := PointAt(C + HW + 4, ValuePix(FMed[G]));
      if Orientation = coVertical then
        ARenderer.LabelText(P.X, P.Y - TH / 2, Txt, Font, Font.Color)
      else
        ARenderer.LabelText(P.X - ARenderer.TextWidth(Txt, Font) / 2, P.Y, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TBoxPlotCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  C, HW: Single;
  B: TRectF;
begin
  HW := HalfBox;
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if not HasData(Idx) then Continue;
    C := CatCenter(Idx);
    B := AxisRect(C - HW, C + HW, ValuePix(FWLo[Idx]), ValuePix(FWHi[Idx]));
    ARenderer.Rectangle(B.Left - 2, B.Top - 2, B.Width + 4, B.Height + 4, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

function TBoxPlotCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  G: Integer;
  PC, PV: Single;
  V: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FQ1) <> FItems.Count then Exit;
  if Orientation = coVertical then
  begin
    PC := AX;
    PV := AY;
  end
  else
  begin
    PC := AY;
    PV := AX;
  end;
  V := PixToValue(PV);
  for G := FItems.Count - 1 downto 0 do
  begin
    if not HasData(G) then Continue;
    if (Abs(PC - CatCenter(G)) <= HalfBox + 2) and (V >= FWLo[G]) and (V <= FWHi[G]) then
    begin
      AIdx := G;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TBoxPlotCtrl.HoverText(AIdx, ASub: Integer): string;
var
  G: TDistributionGroup;
begin
  G := FItems[AIdx];
  Result := G.DisplayName + ' (n=' + IntToStr(G.Count) + ')  med. ' + FormatValue(G.Median) +
    '  Q1 ' + FormatValue(G.Quantile(0.25)) + '  Q3 ' + FormatValue(G.Quantile(0.75)) +
    '  min ' + FormatValue(G.Minimum) + '  max ' + FormatValue(G.Maximum);
end;

end.
