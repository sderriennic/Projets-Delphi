{******************************************************************************
 * Dergen.Chart.StreamGraph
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
unit Dergen.Chart.StreamGraph;

{ TStreamGraphCtrl - streamgraph : aires empilees autour d'une ligne de base mouvante (Delphi 10.2)
  Base sur Dergen.Chart.Cartesian (categories = etapes, valeurs = epaisseur empilee)
  StepLabels : etiquettes des etapes (axe des categories) ; a defaut 1, 2, 3...
  Items      : couches TStreamSeries ; AddItem(ACaption, AColor) puis AddData / SetData
               (une valeur par etape ; NaN ou valeur negative = 0)
  Baseline   : sbSilhouette (centre), sbWiggle (Byron-Wattenberg, defaut), sbZero (empilement
               classique), sbExpand (100 % : chaque etape normalisee a 100)
  LayerOrder : soInside (inside-out, defaut), soAsIs (ordre de la collection), soByTotal
  Smooth     : transitions lissees entre les etapes
  Orientation : coVertical (etapes en X) ou coHorizontal (etapes en Y)
  Survol : Idx = couche, Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TStreamBaseline = (sbSilhouette, sbWiggle, sbZero, sbExpand);
  TStreamOrder = (soInside, soAsIs, soByTotal);

  TStreamSeries = class(TChartItem)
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

  TStreamItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TStreamSeries;
    procedure SetItem(AIndex: Integer; AValue: TStreamSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TStreamSeries;
    property Items[Index: Integer]: TStreamSeries read GetItem write SetItem; default;
  end;

  TStreamGraphCtrl = class(TCartesianChart)
  private
    FItems: TStreamItems;
    FStepLabels: TStringList;
    FBaseline: TStreamBaseline;
    FLayerOrder: TStreamOrder;
    FSmooth, FShowOutline: Boolean;
    FFillOpacity: Integer;
    FSteps: Integer;
    FVal, FLo, FUp: TArray<TArray<Double>>;   // [couche][etape]
    FOrd: TArray<Integer>;                      // ordre d'empilement (bas -> haut)
    procedure SetItems(AValue: TStreamItems);
    procedure SetStepLabels(AValue: TStrings);
    function GetStepLabels: TStrings;
    procedure StepLabelsChange(ASender: TObject);
    procedure SetBaseline(AValue: TStreamBaseline);
    procedure SetLayerOrder(AValue: TStreamOrder);
    procedure SetSmooth(AValue: Boolean);
    procedure SetShowOutline(AValue: Boolean);
    procedure SetFillOpacity(AValue: Integer);
    function StepCount: Integer;
    procedure Compute;
    procedure SortBy(var AA: TArray<Integer>; const AKey: TArray<Double>; ADesc: Boolean);
    function Interp(const AA: TArray<Double>; AX: Double): Double;
    procedure BuildPoly(AK: Integer; out AP: TArray<TPointF>);
    function Ready: Boolean;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    function IncludeZero: Boolean; override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TStreamSeries;
  published
    property Items: TStreamItems read FItems write SetItems;
    property StepLabels: TStrings read GetStepLabels write SetStepLabels;
    property Baseline: TStreamBaseline read FBaseline write SetBaseline default sbWiggle;
    property LayerOrder: TStreamOrder read FLayerOrder write SetLayerOrder default soInside;
    property Smooth: Boolean read FSmooth write SetSmooth default True;
    property ShowOutline: Boolean read FShowOutline write SetShowOutline default True;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 225;
  end;


implementation



{ TStreamSeries }

constructor TStreamSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
end;

destructor TStreamSeries.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TStreamSeries.Assign(ASource: TPersistent);
begin
  if ASource is TStreamSeries then
  begin
    FValues.Clear;
    FValues.AddRange(TStreamSeries(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure TStreamSeries.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TStreamSeries.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TStreamSeries.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := NaN;
end;

function TStreamSeries.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure TStreamSeries.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

{ TStreamItems }

constructor TStreamItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TStreamSeries);
end;

function TStreamItems.Add: TStreamSeries;
begin
  Result := TStreamSeries(inherited Add);
end;

function TStreamItems.GetItem(AIndex: Integer): TStreamSeries;
begin
  Result := TStreamSeries(inherited GetItem(AIndex));
end;

procedure TStreamItems.SetItem(AIndex: Integer; AValue: TStreamSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TStreamGraphCtrl }

constructor TStreamGraphCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TStreamItems.Create(Self);
  FStepLabels := TStringList.Create;
  FStepLabels.OnChange := StepLabelsChange;
  FBaseline := sbWiggle;
  FLayerOrder := soInside;
  FSmooth := True;
  FShowOutline := True;
  FFillOpacity := 225;
  RangeFormat := '0.##';
end;

destructor TStreamGraphCtrl.Destroy;
begin
  FStepLabels.OnChange := nil;
  FStepLabels.Free;
  FItems.Free;
  inherited Destroy;
end;

function TStreamGraphCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TStreamGraphCtrl.SetItems(AValue: TStreamItems);
begin
  FItems.Assign(AValue);
end;

function TStreamGraphCtrl.GetStepLabels: TStrings;
begin
  Result := FStepLabels;
end;

procedure TStreamGraphCtrl.SetStepLabels(AValue: TStrings);
begin
  FStepLabels.Assign(AValue);
end;

procedure TStreamGraphCtrl.StepLabelsChange(ASender: TObject);
begin
  Redraw;
end;

function TStreamGraphCtrl.AddItem(const ACaption: string; AColor: TColor): TStreamSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TStreamGraphCtrl.SetBaseline(AValue: TStreamBaseline);
begin
  FBaseline := AValue;
  Redraw;
end;

procedure TStreamGraphCtrl.SetLayerOrder(AValue: TStreamOrder);
begin
  FLayerOrder := AValue;
  Redraw;
end;

procedure TStreamGraphCtrl.SetSmooth(AValue: Boolean);
begin
  FSmooth := AValue;
  Redraw;
end;

procedure TStreamGraphCtrl.SetShowOutline(AValue: Boolean);
begin
  FShowOutline := AValue;
  Redraw;
end;

procedure TStreamGraphCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 255);
  Redraw;
end;

procedure TStreamGraphCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ ---- donnees ---- }

function TStreamGraphCtrl.StepCount: Integer;
var
  I: Integer;
begin
  Result := FStepLabels.Count;
  for I := 0 to FItems.Count - 1 do
    Result := Max(Result, FItems[I].DataCount);
end;

function TStreamGraphCtrl.Ready: Boolean;
begin
  Result := (FSteps >= 2) and (Length(FVal) = FItems.Count) and (FItems.Count > 0);
end;

{ tri par insertion stable des indices selon Key }
procedure TStreamGraphCtrl.SortBy(var AA: TArray<Integer>; const AKey: TArray<Double>; ADesc: Boolean);
var
  I, J, T: Integer;
  Before: Boolean;
begin
  for I := 1 to High(AA) do
  begin
    T := AA[I];
    J := I - 1;
    while J >= 0 do
    begin
      if ADesc then Before := AKey[T] > AKey[AA[J]] else Before := AKey[T] < AKey[AA[J]];
      if not Before then Break;
      AA[J + 1] := AA[J];
      Dec(J);
    end;
    AA[J + 1] := T;
  end;
end;

procedure TStreamGraphCtrl.Compute;
var
  K, N, S, P, KK, Pk: Integer;
  V, Sum, Mean, Tops, Bots, Best: Double;
  Tot, G0, Sums, Peak: TArray<Double>;
  Idx: TArray<Integer>;
  TopL, BotL: TList<Integer>;
begin
  FSteps := StepCount;
  N := FItems.Count;
  SetLength(FVal, N);
  SetLength(FLo, N);
  SetLength(FUp, N);
  SetLength(Tot, FSteps);
  for S := 0 to FSteps - 1 do
    Tot[S] := 0;
  for K := 0 to N - 1 do
  begin
    SetLength(FVal[K], FSteps);
    SetLength(FLo[K], FSteps);
    SetLength(FUp[K], FSteps);
    for S := 0 to FSteps - 1 do
    begin
      V := FItems[K].Data[S];
      if IsNaN(V) or (V < 0) or not FItems[K].Visible then V := 0;
      FVal[K][S] := V;
      Tot[S] := Tot[S] + V;
    end;
  end;
  if FBaseline = sbExpand then
    for S := 0 to FSteps - 1 do
      if Tot[S] > 0 then
      begin
        for K := 0 to N - 1 do
          FVal[K][S] := FVal[K][S] * 100 / Tot[S];
        Tot[S] := 100;
      end;
  { ordre d'empilement }
  SetLength(FOrd, N);
  SetLength(Idx, N);
  SetLength(Sums, N);
  SetLength(Peak, N);
  for K := 0 to N - 1 do
  begin
    Idx[K] := K;
    FOrd[K] := K;
    Sum := 0;
    Best := -1;
    Pk := 0;
    for S := 0 to FSteps - 1 do
    begin
      Sum := Sum + FVal[K][S];
      if FVal[K][S] > Best then
      begin
        Best := FVal[K][S];
        Pk := S;
      end;
    end;
    Sums[K] := Sum;
    Peak[K] := Pk;
  end;
  case FLayerOrder of
    soAsIs: ;  { ordre de la collection }
    soByTotal:
      begin
        SortBy(Idx, Sums, True);
        FOrd := Idx;
      end;
    soInside:
      begin
        SortBy(Idx, Peak, False);
        TopL := TList<Integer>.Create;
        BotL := TList<Integer>.Create;
        try
          Tops := 0;
          Bots := 0;
          for P := 0 to N - 1 do
          begin
            KK := Idx[P];
            if Tops < Bots then
            begin
              TopL.Add(KK);
              Tops := Tops + Sums[KK];
            end
            else
            begin
              BotL.Add(KK);
              Bots := Bots + Sums[KK];
            end;
          end;
          P := 0;
          for KK := BotL.Count - 1 downto 0 do
          begin
            FOrd[P] := BotL[KK];
            Inc(P);
          end;
          for KK := 0 to TopL.Count - 1 do
          begin
            FOrd[P] := TopL[KK];
            Inc(P);
          end;
        finally
          TopL.Free;
          BotL.Free;
        end;
      end;
  end;
  { ligne de base }
  SetLength(G0, FSteps);
  for S := 0 to FSteps - 1 do
    G0[S] := 0;
  case FBaseline of
    sbZero, sbExpand: ;  { ligne de base a 0 ; sbExpand normalise plus haut }
    sbSilhouette:
      for S := 0 to FSteps - 1 do
        G0[S] := -Tot[S] / 2;
    sbWiggle:
      begin
        for S := 1 to FSteps - 1 do
        begin
          Sum := 0;
          for P := 0 to N - 1 do
            Sum := Sum + (N - P) * (FVal[FOrd[P]][S] - FVal[FOrd[P]][S - 1]);
          G0[S] := G0[S - 1] - Sum / (N + 1);
        end;
        { recentrage : milieu moyen du flux sur 0 }
        Mean := 0;
        for S := 0 to FSteps - 1 do
          Mean := Mean + G0[S] + Tot[S] / 2;
        if FSteps > 0 then Mean := Mean / FSteps;
        for S := 0 to FSteps - 1 do
          G0[S] := G0[S] - Mean;
      end;
  end;
  for S := 0 to FSteps - 1 do
  begin
    Sum := G0[S];
    for P := 0 to N - 1 do
    begin
      KK := FOrd[P];
      FLo[KK][S] := Sum;
      Sum := Sum + FVal[KK][S];
      FUp[KK][S] := Sum;
    end;
  end;
end;

procedure TStreamGraphCtrl.BeforeRender;
begin
  Compute;
end;

function TStreamGraphCtrl.CategoryCount: Integer;
begin
  Result := StepCount;
end;

function TStreamGraphCtrl.CategoryLabel(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < FStepLabels.Count) and (FStepLabels[AIndex] <> '') then
    Result := FStepLabels[AIndex]
  else
    Result := IntToStr(AIndex + 1);
end;

function TStreamGraphCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TStreamGraphCtrl.DataRange(out AMin, AMax: Double);
var
  K, S: Integer;
begin
  AMin := 0;
  AMax := 1;
  if FBaseline = sbExpand then
  begin
    AMax := 100;
    Exit;
  end;
  if not Ready then Exit;
  AMin := FLo[0][0];
  AMax := FUp[0][0];
  for K := 0 to High(FLo) do
    for S := 0 to FSteps - 1 do
    begin
      AMin := Min(AMin, FLo[K][S]);
      AMax := Max(AMax, FUp[K][S]);
    end;
  if AMax - AMin < 1E-9 then AMax := AMin + 1;
end;

{ ---- geometrie ---- }

{ valeur interpolee a l'abscisse fractionnaire X (indice d'etape) }
function TStreamGraphCtrl.Interp(const AA: TArray<Double>; AX: Double): Double;
var
  I: Integer;
  T: Double;
begin
  if Length(AA) = 0 then Exit(0);
  if AX <= 0 then Exit(AA[0]);
  if AX >= High(AA) then Exit(AA[High(AA)]);
  I := Floor(AX);
  T := AX - I;
  if FSmooth then T := T * T * (3 - 2 * T);
  Result := AA[I] + (AA[I + 1] - AA[I]) * T;
end;

procedure TStreamGraphCtrl.BuildPoly(AK: Integer; out AP: TArray<TPointF>);
var
  Sub, Cnt, I: Integer;
  X: Double;
  Cx: Single;
begin
  SetLength(AP, 0);
  if not Ready then Exit;
  if FSmooth then Sub := 10 else Sub := 1;
  Cnt := (FSteps - 1) * Sub + 1;
  SetLength(AP, 2 * Cnt);
  for I := 0 to Cnt - 1 do
  begin
    X := I / Sub;
    Cx := CatCenter(X);
    AP[I] := PointAt(Cx, ValuePix(Interp(FUp[AK], X)));
    AP[2 * Cnt - 1 - I] := PointAt(Cx, ValuePix(Interp(FLo[AK], X)));
  end;
end;

{ ---- dessin ---- }

procedure TStreamGraphCtrl.PaintData(ARenderer: TChartRenderer);
var
  Q, K, S, BestS, TH, TW: Integer;
  P: TArray<TPointF>;
  Col: TColor;
  Stroke: TChartStroke;
  Thick, Best, Mid: Double;
  C: TPointF;
  Ok: Boolean;
  Txt: string;
begin
  if not Ready then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  for Q := 0 to High(FOrd) do
  begin
    K := FOrd[Q];
    if not FItems[K].Visible then Continue;
    Col := FItems[K].Color;
    BuildPoly(K, P);
    if Length(P) < 3 then Continue;
    if FShowOutline then
      Stroke := ChartStroke(ChartBlend(Col, clBlack, 0.3), 1)
    else
      Stroke := NoStroke;
    ARenderer.Polygon(P, ChartFill(Col, FFillOpacity), Stroke);
  end;
  if not ShowItemLabels then Exit;
  for Q := 0 to High(FOrd) do
  begin
    K := FOrd[Q];
    if not FItems[K].Visible then Continue;
    Txt := FItems[K].DisplayName;
    if Txt = '' then Continue;
    BestS := 0;
    Best := -1;
    for S := 0 to FSteps - 1 do
    begin
      Thick := FUp[K][S] - FLo[K][S];
      if Thick > Best then
      begin
        Best := Thick;
        BestS := S;
      end;
    end;
    if Best <= 0 then Continue;
    TW := ARenderer.TextWidth(Txt, Font);
    Mid := (FUp[K][BestS] + FLo[K][BestS]) / 2;
    C := PointAt(CatCenter(BestS), ValuePix(Mid));
    Thick := Abs(ValuePix(FUp[K][BestS]) - ValuePix(FLo[K][BestS]));
    if Orientation = coVertical then
      Ok := Thick >= TH + 4
    else
      Ok := Thick >= TW + 8;
    if Ok then
      ARenderer.LabelText(C.X - TW / 2, C.Y - TH / 2, Txt, Font, Font.Color);
  end;
end;

procedure TStreamGraphCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K: Integer;
  P: TArray<TPointF>;
  A, B: TPointF;
begin
  if not Ready then Exit;
  if FHoverIdx >= 0 then K := FHoverIdx else K := FSelIdx;
  if (K < 0) or (K >= FItems.Count) or not FItems[K].Visible then Exit;
  BuildPoly(K, P);
  if Length(P) >= 3 then
    ARenderer.Polygon(P, ChartFill(clWhite, 70), ChartStroke(ColorSelection, 2.5));
  if (FHoverIdx >= 0) and (FHoverSub >= 0) and (FHoverSub < FSteps) then
  begin
    A := PointAt(CatCenter(FHoverSub), ValuePix(FEffMin));
    B := PointAt(CatCenter(FHoverSub), ValuePix(FEffMax));
    ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(ColorSelection, 1));
  end;
end;

{ ---- survol ---- }

function TStreamGraphCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K: Integer;
  A, B, StepPos: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if not Ready then Exit;
  if not PointToData(AX, AY, A, B) then Exit;
  StepPos := EnsureRange(A, 0, FSteps - 1);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    if (B >= Interp(FLo[K], StepPos)) and (B <= Interp(FUp[K], StepPos)) and
       (Interp(FUp[K], StepPos) - Interp(FLo[K], StepPos) > 1E-9) then
    begin
      AIdx := K;
      ASub := EnsureRange(Round(A), 0, FSteps - 1);
      Result := True;
      Exit;
    end;
  end;
end;

function TStreamGraphCtrl.HoverText(AIdx, ASub: Integer): string;
var
  V: string;
begin
  Result := FItems[AIdx].DisplayName;
  if (AIdx < Length(FVal)) and (ASub >= 0) and (ASub < FSteps) then
  begin
    V := FormatFloat('0.##', FVal[AIdx][ASub]);
    if FBaseline = sbExpand then V := V + ' %';
    Result := Result + ' : ' + V + ' (' + CategoryLabel(ASub) + ')';
  end;
end;

end.
