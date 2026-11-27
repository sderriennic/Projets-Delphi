{******************************************************************************
 * Dergen.Chart.Beeswarm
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
unit Dergen.Chart.Beeswarm;

{ TBeeswarmCtrl - beeswarm (nuage de points sans recouvrement) (Delphi 10.2),
  base sur Dergen.Chart.Cartesian
  Items : groupes ; AddData(valeur) ajoute un point (NaN ignore)
  Les points d'un groupe sont repartis perpendiculairement a l'axe des valeurs pour ne pas se chevaucher
  ShowMedian : trait de mediane par groupe
  Survol : Idx = groupe, Sub = indice du point dans le groupe }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TBeeswarmGroup = class(TChartItem)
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
    function Median: Double;
    property Data[I: Integer]: Double read GetValue;
  end;

  TBeeswarmItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TBeeswarmGroup;
    procedure SetItem(AIndex: Integer; AValue: TBeeswarmGroup);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TBeeswarmGroup;
    property Items[Index: Integer]: TBeeswarmGroup read GetItem write SetItem; default;
  end;

  TBeeswarmCtrl = class(TCartesianChart)
  private
    FItems: TBeeswarmItems;
    FPointSize, FPointOpacity: Integer;
    FPointShape: TChartMarkerShape;
    FShowMedian: Boolean;
    FVersion: Integer;
    FOff, FVp: TArray<TArray<Single>>;     // [groupe][point] : decalage / pixel de valeur
    FKeyPlot: TRectF;
    FKeyMin, FKeyMax: Double;
    FKeyOrient: TChartOrientation;
    FKeyRev: Boolean;
    FKeySize, FKeyVer: Integer;
    procedure SetItems(AValue: TBeeswarmItems);
    procedure SetPointSize(AValue: Integer);
    procedure SetPointOpacity(AValue: Integer);
    procedure SetPointShape(AValue: TChartMarkerShape);
    procedure SetShowMedian(AValue: Boolean);
    function PointXY(AG, AIndex: Integer): TPointF;
    procedure Swarm;
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure DoLayout; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    procedure CollectNotes(var ANotes: TArray<TChartNote>); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TBeeswarmGroup;
  published
    property Items: TBeeswarmItems read FItems write SetItems;
    property PointSize: Integer read FPointSize write SetPointSize default 8;
    property PointOpacity: Integer read FPointOpacity write SetPointOpacity default 80;
    property PointShape: TChartMarkerShape read FPointShape write SetPointShape default msCircle;
    property ShowMedian: Boolean read FShowMedian write SetShowMedian default True;
    property RangeFormat;
    property RangeUnit;
  end;


implementation



{ TBeeswarmGroup }

constructor TBeeswarmGroup.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
end;

destructor TBeeswarmGroup.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TBeeswarmGroup.Assign(ASource: TPersistent);
begin
  if ASource is TBeeswarmGroup then
  begin
    FValues.Clear;
    FValues.AddRange(TBeeswarmGroup(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure TBeeswarmGroup.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TBeeswarmGroup.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TBeeswarmGroup.GetValue(AIndex: Integer): Double;
begin
  Result := FValues[AIndex];
end;

function TBeeswarmGroup.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure TBeeswarmGroup.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

function TBeeswarmGroup.Median: Double;
var
  A: TArray<Double>;
  I, N: Integer;
begin
  N := 0;
  SetLength(A, FValues.Count);
  for I := 0 to FValues.Count - 1 do
    if not IsNaN(FValues[I]) then
    begin
      A[N] := FValues[I];
      Inc(N);
    end;
  if N = 0 then Exit(NaN);
  SetLength(A, N);
  TArray.Sort<Double>(A);
  if Odd(N) then Result := A[N div 2] else Result := (A[N div 2 - 1] + A[N div 2]) / 2;
end;

{ TBeeswarmItems }

constructor TBeeswarmItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TBeeswarmGroup);
end;

function TBeeswarmItems.Add: TBeeswarmGroup;
begin
  Result := TBeeswarmGroup(inherited Add);
end;

function TBeeswarmItems.GetItem(AIndex: Integer): TBeeswarmGroup;
begin
  Result := TBeeswarmGroup(inherited GetItem(AIndex));
end;

procedure TBeeswarmItems.SetItem(AIndex: Integer; AValue: TBeeswarmGroup);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TBeeswarmCtrl }

constructor TBeeswarmCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TBeeswarmItems.Create(Self);
  FPointSize := 8;
  FPointOpacity := 80;
  FPointShape := msCircle;
  FShowMedian := True;
  FKeyVer := -1;
end;

destructor TBeeswarmCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TBeeswarmCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TBeeswarmCtrl.SetItems(AValue: TBeeswarmItems);
begin
  FItems.Assign(AValue);
end;

function TBeeswarmCtrl.AddItem(const ACaption: string; AColor: TColor): TBeeswarmGroup;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TBeeswarmCtrl.SetPointSize(AValue: Integer);
begin
  FPointSize := EnsureRange(AValue, 2, 40);
  Redraw;
end;

procedure TBeeswarmCtrl.SetPointOpacity(AValue: Integer);
begin
  FPointOpacity := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TBeeswarmCtrl.SetPointShape(AValue: TChartMarkerShape);
begin
  FPointShape := AValue;
  Redraw;
end;

procedure TBeeswarmCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
begin
  if FShowMedian then AddNote(ANotes, 'Médiane de chaque groupe', clDkGray, nkLine);
end;

procedure TBeeswarmCtrl.SetShowMedian(AValue: Boolean);
begin
  FShowMedian := AValue;
  Redraw;
end;

procedure TBeeswarmCtrl.ItemsChanged;
begin
  Inc(FVersion);
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function TBeeswarmCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TBeeswarmCtrl.DataRange(out AMin, AMax: Double);
var
  G, I: Integer;
  First: Boolean;
  V: Double;
begin
  First := True;
  AMin := 0;
  AMax := 1;
  for G := 0 to FItems.Count - 1 do
    if FItems[G].Visible then
      for I := 0 to FItems[G].DataCount - 1 do
      begin
        V := FItems[G].Data[I];
        if IsNaN(V) then Continue;
        if First then
        begin
          AMin := V;
          AMax := V;
          First := False;
        end
        else
        begin
          AMin := Min(AMin, V);
          AMax := Max(AMax, V);
        end;
      end;
end;

{ ---- placement des points ---- }

procedure TBeeswarmCtrl.DoLayout;
begin
  inherited DoLayout;
  if (FKeyVer <> FVersion) or (FKeyPlot.Left <> FPlot.Left) or (FKeyPlot.Top <> FPlot.Top) or
     (FKeyPlot.Right <> FPlot.Right) or (FKeyPlot.Bottom <> FPlot.Bottom) or
     (FKeyMin <> FEffMin) or (FKeyMax <> FEffMax) or (FKeyOrient <> Orientation) or
     (FKeyRev <> ReverseRange) or (FKeySize <> FPointSize) then
  begin
    Swarm;
    FKeyVer := FVersion;
    FKeyPlot := FPlot;
    FKeyMin := FEffMin;
    FKeyMax := FEffMax;
    FKeyOrient := Orientation;
    FKeyRev := ReverseRange;
    FKeySize := FPointSize;
  end;
end;

procedure TBeeswarmCtrl.Swarm;
var
  G, I, J, K, N, NP, NC: Integer;
  Idx: TArray<Integer>;
  PlacedP, PlacedO: TArray<Single>;
  Cands: TArray<Single>;
  D, Lim, DP, DX, Best, Cand: Single;
  Found, Fits: Boolean;
  Tmp: Integer;
begin
  D := FPointSize + 1;
  Lim := Max(CatBand / 2 - FPointSize / 2, 0);
  SetLength(FOff, FItems.Count);
  SetLength(FVp, FItems.Count);
  for G := 0 to FItems.Count - 1 do
  begin
    N := FItems[G].DataCount;
    SetLength(FOff[G], N);
    SetLength(FVp[G], N);
    SetLength(Idx, N);
    NP := 0;
    for I := 0 to N - 1 do
    begin
      if IsNaN(FItems[G].Data[I]) then
      begin
        FOff[G][I] := NaN;
        FVp[G][I] := NaN;
      end
      else
      begin
        FVp[G][I] := ValuePix(FItems[G].Data[I]);
        FOff[G][I] := 0;
        Idx[NP] := I;
        Inc(NP);
      end;
    end;
    for I := 1 to NP - 1 do         // tri par pixel de valeur (insertion)
    begin
      Tmp := Idx[I];
      J := I - 1;
      while (J >= 0) and (FVp[G][Idx[J]] > FVp[G][Tmp]) do
      begin
        Idx[J + 1] := Idx[J];
        Dec(J);
      end;
      Idx[J + 1] := Tmp;
    end;
    SetLength(PlacedP, NP);
    SetLength(PlacedO, NP);
    for I := 0 to NP - 1 do
    begin
      SetLength(Cands, 1);
      Cands[0] := 0;
      NC := 1;
      J := I - 1;
      while (J >= 0) and (Abs(FVp[G][Idx[I]] - PlacedP[J]) < D) do
      begin
        DP := FVp[G][Idx[I]] - PlacedP[J];
        DX := Sqrt(Max(D * D - DP * DP, 0));
        SetLength(Cands, NC + 2);
        Cands[NC] := PlacedO[J] + DX;
        Cands[NC + 1] := PlacedO[J] - DX;
        Inc(NC, 2);
        Dec(J);
      end;
      Best := 0;
      Found := False;
      for K := 0 to NC - 1 do
      begin
        Cand := Cands[K];
        if Found and (Abs(Cand) >= Abs(Best)) then Continue;
        if Abs(Cand) > Lim then Continue;
        Fits := True;
        J := I - 1;
        while (J >= 0) and (Abs(FVp[G][Idx[I]] - PlacedP[J]) < D) do
        begin
          if Sqr(Cand - PlacedO[J]) + Sqr(FVp[G][Idx[I]] - PlacedP[J]) < Sqr(D) - 0.01 then
          begin
            Fits := False;
            Break;
          end;
          Dec(J);
        end;
        if Fits then
        begin
          Best := Cand;
          Found := True;
        end;
      end;
      if not Found then Best := 0;   // pas de place : au centre
      PlacedP[I] := FVp[G][Idx[I]];
      PlacedO[I] := Best;
      FOff[G][Idx[I]] := Best;
    end;
  end;
end;

function TBeeswarmCtrl.PointXY(AG, AIndex: Integer): TPointF;
begin
  Result := PointAt(CatCenter(AG) + FOff[AG][AIndex], FVp[AG][AIndex]);
end;

{ ---- dessin ---- }

procedure TBeeswarmCtrl.PaintData(ARenderer: TChartRenderer);
var
  G, I: Integer;
  P, Q1, Q2: TPointF;
  Col: TColor;
  M, HW: Single;
begin
  if Length(FOff) <> FItems.Count then Exit;
  for G := 0 to FItems.Count - 1 do
  begin
    if not FItems[G].Visible then Continue;
    Col := FItems[G].Color;
    for I := 0 to High(FOff[G]) do
    begin
      if IsNaN(FOff[G][I]) then Continue;
      P := PointXY(G, I);
      DrawMarker(ARenderer, FPointShape, P.X, P.Y, FPointSize, Col, ChartBlend(Col, clBlack, 0.3),
        Round(FPointOpacity * 2.55));
    end;
    if FShowMedian then
    begin
      M := FItems[G].Median;
      if not IsNaN(M) then
      begin
        HW := CatBand * 0.35;
        Q1 := PointAt(CatCenter(G) - HW, ValuePix(M));
        Q2 := PointAt(CatCenter(G) + HW, ValuePix(M));
        ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(ChartBlend(Col, clBlack, 0.5), 2.5));
      end;
    end;
  end;
end;

procedure TBeeswarmCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx, Sub: Integer;
  P: TPointF;
begin
  if Length(FOff) <> FItems.Count then Exit;
  for K := 0 to 1 do
  begin
    if K = 0 then
    begin
      Idx := FSelIdx;
      Sub := FSelSub;
    end
    else
    begin
      Idx := FHoverIdx;
      Sub := FHoverSub;
    end;
    if (Idx < 0) or (Idx >= FItems.Count) or (Sub < 0) or (Sub >= Length(FOff[Idx])) then Continue;
    if IsNaN(FOff[Idx][Sub]) then Continue;
    P := PointXY(Idx, Sub);
    ARenderer.Ellipse(P.X, P.Y, FPointSize / 2 + 3, FPointSize / 2 + 3, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

function TBeeswarmCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  G, I: Integer;
  P: TPointF;
  D, Best: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FOff) <> FItems.Count then Exit;
  Best := Sqr(FPointSize / 2 + 3);
  for G := 0 to FItems.Count - 1 do
  begin
    if not FItems[G].Visible then Continue;
    for I := 0 to High(FOff[G]) do
    begin
      if IsNaN(FOff[G][I]) then Continue;
      P := PointXY(G, I);
      D := Sqr(AX - P.X) + Sqr(AY - P.Y);
      if D <= Best then
      begin
        Best := D;
        AIdx := G;
        ASub := I;
        Result := True;
      end;
    end;
  end;
end;

function TBeeswarmCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName;
  if (ASub >= 0) and (ASub < FItems[AIdx].DataCount) then
    Result := Result + ' : ' + FormatValue(FItems[AIdx].Data[ASub]);
  Result := Result + ' (n=' + IntToStr(FItems[AIdx].DataCount) + ', med. ' +
    FormatValue(FItems[AIdx].Median) + ')';
end;

end.
