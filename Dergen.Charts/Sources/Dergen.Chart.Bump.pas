{******************************************************************************
 * Dergen.Chart.Bump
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
unit Dergen.Chart.Bump;

{ TBumpCtrl - bump chart : evolution du rang de series au fil des etapes (Delphi 10.2)
  Steps : etapes (axe des categories, TStrings)
  Items : series ; AddData(valeur) par etape (NaN = valeur absente, la ligne est interrompue)
  ValueMode : bmRank (les valeurs sont des rangs, 1 = premier) ou bmScore (rangs calcules
              par etape, score le plus eleve = rang 1)
  ReverseRange vrai par defaut (rang 1 en haut / a gauche)
  Survol : Idx = serie, Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TBumpMode = (bmRank, bmScore);

  TBumpSeries = class(TChartItem)
  private
    FValues: TList<Double>;
    function GetValue(AIndex: Integer): Double;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddData(const AValue: Double): Integer;
    procedure SetData(const AValues: array of Double);
    property Data[I: Integer]: Double read GetValue;
  end;

  TBumpItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TBumpSeries;
    procedure SetItem(AIndex: Integer; AValue: TBumpSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TBumpSeries;
    property Items[Index: Integer]: TBumpSeries read GetItem write SetItem; default;
  end;

  TBumpCtrl = class(TCartesianChart)
  private
    FItems: TBumpItems;
    FSteps: TStringList;
    FMode: TBumpMode;
    FSmooth, FShowSeriesNames, FDimOthers: Boolean;
    FLineWidth, FPointSize: Integer;
    FRanks: TArray<TArray<Double>>;     // [serie][etape] ; NaN = absent
    FMaxRank: Integer;
    FNameW: Integer;
    procedure SetItems(AValue: TBumpItems);
    procedure SetSteps(AValue: TStrings);
    function GetSteps: TStrings;
    procedure StepsChange(ASender: TObject);
    procedure SetMode(AValue: TBumpMode);
    procedure SetSmooth(AValue: Boolean);
    procedure SetShowSeriesNames(AValue: Boolean);
    procedure SetDimOthers(AValue: Boolean);
    procedure SetLineWidth(AValue: Integer);
    procedure SetPointSize(AValue: Integer);
    function StepCount: Integer;
    function PointOf(AK, AStep: Integer): TPointF;
    procedure SegmentPoints(AK, AStep: Integer; out AP: TArray<TPointF>);
    procedure DrawSeries(ARenderer: TChartRenderer; AK: Integer; AExtra: Single);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    procedure CalcAxis; override;
    procedure DoLayout; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TBumpSeries;
    { rang de la serie K a l'etape S (0 si absent) }
    function RankAt(AK, AStep: Integer): Integer;
  published
    property Items: TBumpItems read FItems write SetItems;
    property Steps: TStrings read GetSteps write SetSteps;
    property ValueMode: TBumpMode read FMode write SetMode default bmRank;
    property Smooth: Boolean read FSmooth write SetSmooth default True;
    property ShowSeriesNames: Boolean read FShowSeriesNames write SetShowSeriesNames default True;
    property DimOthers: Boolean read FDimOthers write SetDimOthers default True;
    property LineWidth: Integer read FLineWidth write SetLineWidth default 4;
    property PointSize: Integer read FPointSize write SetPointSize default 16;
    property ReverseRange default True;
    property RangeFormat;
  end;


implementation



{ TBumpSeries }

constructor TBumpSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
end;

destructor TBumpSeries.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TBumpSeries.Assign(ASource: TPersistent);
begin
  if ASource is TBumpSeries then
  begin
    FValues.Clear;
    FValues.AddRange(TBumpSeries(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure TBumpSeries.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TBumpSeries.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TBumpSeries.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := NaN;
end;

function TBumpSeries.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure TBumpSeries.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

{ TBumpItems }

constructor TBumpItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TBumpSeries);
end;

function TBumpItems.Add: TBumpSeries;
begin
  Result := TBumpSeries(inherited Add);
end;

function TBumpItems.GetItem(AIndex: Integer): TBumpSeries;
begin
  Result := TBumpSeries(inherited GetItem(AIndex));
end;

procedure TBumpItems.SetItem(AIndex: Integer; AValue: TBumpSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TBumpCtrl }

constructor TBumpCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TBumpItems.Create(Self);
  FSteps := TStringList.Create;
  FSteps.OnChange := StepsChange;
  FSmooth := True;
  FShowSeriesNames := True;
  FDimOthers := True;
  FLineWidth := 4;
  FPointSize := 16;
  FMaxRank := 1;
  RangeFormat := '0';
  ReverseRange := True;
end;

destructor TBumpCtrl.Destroy;
begin
  FSteps.OnChange := nil;
  FSteps.Free;
  FItems.Free;
  inherited Destroy;
end;

function TBumpCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TBumpCtrl.SetItems(AValue: TBumpItems);
begin
  FItems.Assign(AValue);
end;

function TBumpCtrl.GetSteps: TStrings;
begin
  Result := FSteps;
end;

procedure TBumpCtrl.SetSteps(AValue: TStrings);
begin
  FSteps.Assign(AValue);
end;

procedure TBumpCtrl.StepsChange(ASender: TObject);
begin
  Redraw;
end;

function TBumpCtrl.AddItem(const ACaption: string; AColor: TColor): TBumpSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TBumpCtrl.SetMode(AValue: TBumpMode);
begin
  FMode := AValue;
  Redraw;
end;

procedure TBumpCtrl.SetSmooth(AValue: Boolean);
begin
  FSmooth := AValue;
  Redraw;
end;

procedure TBumpCtrl.SetShowSeriesNames(AValue: Boolean);
begin
  FShowSeriesNames := AValue;
  Redraw;
end;

procedure TBumpCtrl.SetDimOthers(AValue: Boolean);
begin
  FDimOthers := AValue;
  Invalidate;
end;

procedure TBumpCtrl.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 16);
  Redraw;
end;

procedure TBumpCtrl.SetPointSize(AValue: Integer);
begin
  FPointSize := EnsureRange(AValue, 4, 40);
  Redraw;
end;

procedure TBumpCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ ---- donnees ---- }

function TBumpCtrl.StepCount: Integer;
var
  I: Integer;
begin
  Result := FSteps.Count;
  for I := 0 to FItems.Count - 1 do
    Result := Max(Result, FItems[I].DataCount);
end;

procedure TBumpCtrl.BeforeRender;
var
  K, S, J, NS, Greater: Integer;
  V: Double;
begin
  NS := StepCount;
  SetLength(FRanks, FItems.Count);
  FMaxRank := Max(FItems.Count, 1);
  for K := 0 to FItems.Count - 1 do
  begin
    SetLength(FRanks[K], NS);
    for S := 0 to NS - 1 do
    begin
      V := FItems[K].Data[S];
      if not FItems[K].Visible or IsNaN(V) then
        FRanks[K][S] := NaN
      else if FMode = bmRank then
      begin
        FRanks[K][S] := V;
        FMaxRank := Max(FMaxRank, Ceil(V));
      end
      else
      begin
        Greater := 0;
        for J := 0 to FItems.Count - 1 do
          if (J <> K) and FItems[J].Visible and not IsNaN(FItems[J].Data[S]) and
             ((FItems[J].Data[S] > V) or ((FItems[J].Data[S] = V) and (J < K))) then
            Inc(Greater);
        FRanks[K][S] := Greater + 1;
      end;
    end;
  end;
end;

function TBumpCtrl.RankAt(AK, AStep: Integer): Integer;
begin
  Result := 0;
  BeforeRender;
  if (AK >= 0) and (AK < Length(FRanks)) and (AStep >= 0) and (AStep < Length(FRanks[AK])) and
     not IsNaN(FRanks[AK][AStep]) then
    Result := Round(FRanks[AK][AStep]);
end;

function TBumpCtrl.CategoryCount: Integer;
begin
  Result := StepCount;
end;

function TBumpCtrl.CategoryLabel(AIndex: Integer): string;
begin
  if AIndex < FSteps.Count then Result := FSteps[AIndex] else Result := IntToStr(AIndex + 1);
end;

procedure TBumpCtrl.CalcAxis;
var
  St: Integer;
begin
  St := Max(1, Ceil(FMaxRank / 12));
  SetAxis(0.5, FMaxRank + 0.5, St);
end;

procedure TBumpCtrl.DoLayout;
var
  I: Integer;
begin
  inherited DoLayout;
  FNameW := 0;
  if FShowSeriesNames and (FItems.Count > 0) then
  begin
    if Orientation = coVertical then
    begin
      for I := 0 to FItems.Count - 1 do
        FNameW := Max(FNameW, FRenderer.TextWidth(FItems[I].DisplayName, Font));
      if FNameW > 0 then
      begin
        Inc(FNameW, 10);
        FPlot.Right := Max(FPlot.Right - FNameW, FPlot.Left + 20);
      end;
    end
    else
      FPlot.Bottom := Max(FPlot.Bottom - (FRenderer.TextHeight('Ag', Font) + 10), FPlot.Top + 20);
  end;
end;

{ ---- geometrie ---- }

function TBumpCtrl.PointOf(AK, AStep: Integer): TPointF;
begin
  Result := PointAt(CatCenter(AStep), ValuePix(FRanks[AK][AStep]));
end;

procedure TBumpCtrl.SegmentPoints(AK, AStep: Integer; out AP: TArray<TPointF>);
const
  N = 16;
var
  I: Integer;
  A, B, C1, C2: TPointF;
  CM, T, U: Single;
begin
  A := PointOf(AK, AStep);
  B := PointOf(AK, AStep + 1);
  if not FSmooth then
  begin
    SetLength(AP, 2);
    AP[0] := A;
    AP[1] := B;
    Exit;
  end;
  CM := (CatCenter(AStep) + CatCenter(AStep + 1)) / 2;
  C1 := PointAt(CM, ValuePix(FRanks[AK][AStep]));
  C2 := PointAt(CM, ValuePix(FRanks[AK][AStep + 1]));
  SetLength(AP, N + 1);
  for I := 0 to N do
  begin
    T := I / N;
    U := 1 - T;
    AP[I] := PointF(
      U * U * U * A.X + 3 * U * U * T * C1.X + 3 * U * T * T * C2.X + T * T * T * B.X,
      U * U * U * A.Y + 3 * U * U * T * C1.Y + 3 * U * T * T * C2.Y + T * T * T * B.Y);
  end;
end;

{ ---- dessin ---- }

procedure TBumpCtrl.DrawSeries(ARenderer: TChartRenderer; AK: Integer; AExtra: Single);
var
  S, NS, TH: Integer;
  P: TArray<TPointF>;
  Q: TPointF;
  Col: TColor;
  Txt: string;
  Last: Integer;
begin
  Col := FItems[AK].Color;
  NS := Length(FRanks[AK]);
  Last := -1;
  for S := 0 to NS - 2 do
    if not IsNaN(FRanks[AK][S]) and not IsNaN(FRanks[AK][S + 1]) then
    begin
      SegmentPoints(AK, S, P);
      ARenderer.Polyline(P, ChartStroke(Col, FLineWidth + AExtra));
    end;
  TH := ARenderer.TextHeight('Ag', Font);
  for S := 0 to NS - 1 do
  begin
    if IsNaN(FRanks[AK][S]) then Continue;
    Last := S;
    Q := PointOf(AK, S);
    DrawMarker(ARenderer, msCircle, Q.X, Q.Y, FPointSize + AExtra, Col, Color);
    if ShowItemLabels and (FPointSize >= 12) then
    begin
      Txt := IntToStr(Round(FRanks[AK][S]));
      ARenderer.Text(Q.X - ARenderer.TextWidth(Txt, Font) / 2, Q.Y - TH / 2, Txt, Font, clWhite);
    end;
  end;
  if FShowSeriesNames and (Last >= 0) then
  begin
    Q := PointOf(AK, Last);
    if Orientation = coVertical then
      ARenderer.LabelText(Q.X + FPointSize / 2 + 6, Q.Y - TH / 2, FItems[AK].DisplayName, Font, Col)
    else
      ARenderer.LabelText(Q.X - ARenderer.TextWidth(FItems[AK].DisplayName, Font) / 2, Q.Y + FPointSize / 2 + 4,
        FItems[AK].DisplayName, Font, Col);
  end;
end;

procedure TBumpCtrl.PaintData(ARenderer: TChartRenderer);
var
  K: Integer;
begin
  if Length(FRanks) <> FItems.Count then Exit;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible then DrawSeries(ARenderer, K, 0);
end;

procedure TBumpCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K: Integer;
begin
  if Length(FRanks) <> FItems.Count then Exit;
  if FHoverIdx >= 0 then K := FHoverIdx else K := FSelIdx;
  if (K < 0) or (K >= FItems.Count) or not FItems[K].Visible then Exit;
  if FDimOthers then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height,
      ChartFill(ColorBackCenter, 170), NoStroke);
  DrawSeries(ARenderer, K, 2);
end;

{ ---- survol ---- }

function TBumpCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, S, J, NS: Integer;
  P: TArray<TPointF>;
  Q: TPointF;
  D, Best, Tol: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FRanks) <> FItems.Count then Exit;
  Best := 1E12;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    NS := Length(FRanks[K]);
    for S := 0 to NS - 1 do
    begin
      if IsNaN(FRanks[K][S]) then Continue;
      Q := PointOf(K, S);
      D := Sqrt(Sqr(AX - Q.X) + Sqr(AY - Q.Y));
      if (D <= FPointSize / 2 + 3) and (D < Best) then
      begin
        Best := D;
        AIdx := K;
        ASub := S;
        Result := True;
      end;
    end;
  end;
  if Result then Exit;
  Tol := FLineWidth / 2 + 3;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    NS := Length(FRanks[K]);
    for S := 0 to NS - 2 do
    begin
      if IsNaN(FRanks[K][S]) or IsNaN(FRanks[K][S + 1]) then Continue;
      SegmentPoints(K, S, P);
      for J := 0 to High(P) do
      begin
        D := Sqrt(Sqr(AX - P[J].X) + Sqr(AY - P[J].Y));
        if (D <= Tol) and (D < Best) then
        begin
          Best := D;
          AIdx := K;
          if J * 2 < Length(P) then ASub := S else ASub := S + 1;
          Result := True;
        end;
      end;
    end;
  end;
end;

function TBumpCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName;
  if (ASub >= 0) and (AIdx < Length(FRanks)) and (ASub < Length(FRanks[AIdx])) then
  begin
    Result := Result + ' - ' + CategoryLabel(ASub) + ' : rang ' + IntToStr(Round(FRanks[AIdx][ASub]));
    if (FMode = bmScore) and not IsNaN(FItems[AIdx].Data[ASub]) then
      Result := Result + ' (' + FormatFloat('0.##', FItems[AIdx].Data[ASub]) + ')';
  end;
end;

end.
