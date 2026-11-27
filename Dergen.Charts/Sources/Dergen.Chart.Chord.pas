{******************************************************************************
 * Dergen.Chart.Chord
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
unit Dergen.Chart.Chord;

{ TChordCtrl - diagramme en cordes (Delphi 10.2) base sur Dergen.Chart.Struct / TGraphChart
  Items : groupes (arcs sur le cercle), Links : flux ponderes entre deux groupes
  Alimentation : AddItem(ACaption, AColor) puis AddLink(AFrom, ATo, AWeight, ACaption, AColor)
  Sous-indice de survol : 0 = arc du groupe, k + 1 = lien k }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render,
  Dergen.Chart.Struct;

type
  TChordItem = class(TChartItem)
  public
    constructor Create(ACollection: TCollection); override;
  end;

  TChordItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TChordItem;
    procedure SetItem(AIndex: Integer; AValue: TChordItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TChordItem;
    property Items[Index: Integer]: TChordItem read GetItem write SetItem; default;
  end;

  TChordCtrl = class(TGraphChart)
  private
    FItems: TChordItems;
    FSectorGap, FArcWidth: Integer;
    FDirty: Boolean;
    FTot, FG0, FG1: TArray<Double>;       // total et bornes (fraction 0..1) par groupe
    FA0, FA1, FB0, FB1: TArray<Double>;   // bornes des extremites par lien
    FCount: Integer;
    procedure SetItems(AValue: TChordItems);
    procedure SetSectorGap(AValue: Integer);
    procedure SetArcWidth(AValue: Integer);
    procedure EnsureChord;
    function InnerR: Single;
    procedure AddArc(ALst: TList<TPointF>; AF0, AF1: Double; ARadius: Single);
    procedure AddBez(ALst: TList<TPointF>; AFA, AFB: Double; ARadius: Single);
    function ArcPoly(AF0, AF1: Double; AR0, AR1: Single): TArray<TPointF>;
    function RibbonPoly(AK: Integer): TArray<TPointF>;
    function LinkFill(AK: Integer): TColor;
    function InPoly(const AP: TArray<TPointF>; AX, AY: Single): Boolean;
  protected
    function ItemsCollection: TCollection; override;
    function LabelMargin: Integer; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure LinksChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TChordItem;
  published
    property Items: TChordItems read FItems write SetItems;
    property SectorGap: Integer read FSectorGap write SetSectorGap default 4;
    property ArcWidth: Integer read FArcWidth write SetArcWidth default 8;
    property LinkOpacity default 55;
    property AngleStart;
    property AngleSpan;
    property AngleDirection;
    property RangeFormat;
    property RangeUnit;
  end;


implementation



type
  TChordEnd = record
    Link: Integer;
    IsFrom: Boolean;
    Key: Integer;
  end;

{ TChordItem }

constructor TChordItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

{ TChordItems }

constructor TChordItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TChordItem);
end;

function TChordItems.Add: TChordItem;
begin
  Result := TChordItem(inherited Add);
end;

function TChordItems.GetItem(AIndex: Integer): TChordItem;
begin
  Result := TChordItem(inherited GetItem(AIndex));
end;

procedure TChordItems.SetItem(AIndex: Integer; AValue: TChordItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TChordCtrl }

constructor TChordCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TChordItems.Create(Self);
  FSectorGap := 4;
  FArcWidth := 8;
  FLinkOpacity := 55;
  FDirty := True;
end;

destructor TChordCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TChordCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TChordCtrl.SetItems(AValue: TChordItems);
begin
  FItems.Assign(AValue);
end;

function TChordCtrl.AddItem(const ACaption: string; AColor: TColor): TChordItem;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TChordCtrl.SetSectorGap(AValue: Integer);
begin
  FSectorGap := EnsureRange(AValue, 0, 30);
  FDirty := True;
  Redraw;
end;

procedure TChordCtrl.SetArcWidth(AValue: Integer);
begin
  FArcWidth := EnsureRange(AValue, 2, 40);
  Redraw;
end;

procedure TChordCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TChordCtrl.LinksChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited LinksChanged;
end;

{ ---- disposition ---- }

procedure TChordCtrl.EnsureChord;
var
  N, K, I, J, Cnt: Integer;
  L: TChartLink;
  Ends: TArray<TArray<TChordEnd>>;
  E: TChordEnd;
  T, Scale, GapF, Cur, W: Double;
begin
  if not FDirty then Exit;
  N := FItems.Count;
  FCount := Links.Count;
  SetLength(FTot, N);
  SetLength(FG0, N);
  SetLength(FG1, N);
  SetLength(FA0, FCount);
  SetLength(FA1, FCount);
  SetLength(FB0, FCount);
  SetLength(FB1, FCount);
  SetLength(Ends, N);
  for I := 0 to N - 1 do
  begin
    FTot[I] := 0;
    FG0[I] := 0;
    FG1[I] := 0;
    Ends[I] := nil;
  end;
  for K := 0 to FCount - 1 do
  begin
    FA0[K] := 0;
    FA1[K] := 0;
    FB0[K] := 0;
    FB1[K] := 0;
    L := Links[K];
    if not LinkValid(L) then Continue;
    FTot[L.FromIndex] := FTot[L.FromIndex] + L.Weight;
    FTot[L.ToIndex] := FTot[L.ToIndex] + L.Weight;
    E.Link := K;
    E.IsFrom := True;
    E.Key := (L.ToIndex - L.FromIndex + N) mod N;
    SetLength(Ends[L.FromIndex], Length(Ends[L.FromIndex]) + 1);
    Ends[L.FromIndex][High(Ends[L.FromIndex])] := E;
    E.IsFrom := False;
    E.Key := (L.FromIndex - L.ToIndex + N) mod N;
    SetLength(Ends[L.ToIndex], Length(Ends[L.ToIndex]) + 1);
    Ends[L.ToIndex][High(Ends[L.ToIndex])] := E;
  end;
  T := 0;
  Cnt := 0;
  for I := 0 to N - 1 do
    if FTot[I] > 0 then
    begin
      T := T + FTot[I];
      Inc(Cnt);
    end;
  if T > 0 then
  begin
    GapF := FSectorGap / 100 / Cnt;
    Scale := (1 - FSectorGap / 100) / T;
    Cur := GapF / 2;
    for I := 0 to N - 1 do
    begin
      if FTot[I] <= 0 then Continue;
      FG0[I] := Cur;
      FG1[I] := Cur + FTot[I] * Scale;
      // tri des extremites par cle (insertion)
      for J := 1 to High(Ends[I]) do
      begin
        E := Ends[I][J];
        K := J - 1;
        while (K >= 0) and ((Ends[I][K].Key > E.Key) or
          ((Ends[I][K].Key = E.Key) and (Ends[I][K].Link > E.Link))) do
        begin
          Ends[I][K + 1] := Ends[I][K];
          Dec(K);
        end;
        Ends[I][K + 1] := E;
      end;
      Cur := FG0[I];
      for J := 0 to High(Ends[I]) do
      begin
        W := Links[Ends[I][J].Link].Weight * Scale;
        if Ends[I][J].IsFrom then
        begin
          FA0[Ends[I][J].Link] := Cur;
          FA1[Ends[I][J].Link] := Cur + W;
        end
        else
        begin
          FB0[Ends[I][J].Link] := Cur;
          FB1[Ends[I][J].Link] := Cur + W;
        end;
        Cur := Cur + W;
      end;
      Cur := FG1[I] + GapF;
    end;
  end;
  FDirty := False;
  FStaticDirty := True;
end;

procedure TChordCtrl.BeforeRender;
begin
  EnsureChord;
end;

function TChordCtrl.InnerR: Single;
begin
  Result := FR * (1 - FArcWidth / 100) - 2;
end;

function TChordCtrl.LabelMargin: Integer;
var
  I, W: Integer;
begin
  Result := 4;
  if not ShowItemLabels then Exit;
  W := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
      W := Max(W, FRenderer.TextWidth(FItems[I].DisplayName, Font));
  Result := Min(W + 10, Min(ClientWidth, ClientHeight) div 4);
end;

{ ---- geometrie ---- }

procedure TChordCtrl.AddArc(ALst: TList<TPointF>; AF0, AF1: Double; ARadius: Single);
var
  S, Steps: Integer;
  A: Double;
  P: TPointF;
begin
  Steps := Max(2, Ceil(Abs(AF1 - AF0) * AngleSpan / 3));
  for S := 0 to Steps do
  begin
    A := ScreenAngle((AF0 + (AF1 - AF0) * S / Steps) * AngleSpan);
    P := PointF(PolarX(A, ARadius), PolarY(A, ARadius));
    ALst.Add(P);
  end;
end;

procedure TChordCtrl.AddBez(ALst: TList<TPointF>; AFA, AFB: Double; ARadius: Single);
const
  Steps = 24;
var
  S: Integer;
  T, X0, Y0, X2, Y2, A: Double;
  P: TPointF;
begin
  A := ScreenAngle(AFA * AngleSpan);
  X0 := PolarX(A, ARadius);
  Y0 := PolarY(A, ARadius);
  A := ScreenAngle(AFB * AngleSpan);
  X2 := PolarX(A, ARadius);
  Y2 := PolarY(A, ARadius);
  for S := 1 to Steps - 1 do
  begin
    T := S / Steps;
    P := PointF(Sqr(1 - T) * X0 + 2 * (1 - T) * T * FCx + T * T * X2,
      Sqr(1 - T) * Y0 + 2 * (1 - T) * T * FCy + T * T * Y2);
    ALst.Add(P);
  end;
end;

function TChordCtrl.ArcPoly(AF0, AF1: Double; AR0, AR1: Single): TArray<TPointF>;
var
  Lst, Inn: TList<TPointF>;
  K: Integer;
begin
  Lst := TList<TPointF>.Create;
  Inn := TList<TPointF>.Create;
  try
    AddArc(Lst, AF0, AF1, AR1);
    AddArc(Inn, AF0, AF1, AR0);
    for K := Inn.Count - 1 downto 0 do
      Lst.Add(Inn[K]);
    Result := Lst.ToArray;
  finally
    Inn.Free;
    Lst.Free;
  end;
end;

function TChordCtrl.RibbonPoly(AK: Integer): TArray<TPointF>;
var
  Lst: TList<TPointF>;
  R: Single;
begin
  R := InnerR;
  Lst := TList<TPointF>.Create;
  try
    AddArc(Lst, FA0[AK], FA1[AK], R);
    AddBez(Lst, FA1[AK], FB0[AK], R);
    AddArc(Lst, FB0[AK], FB1[AK], R);
    AddBez(Lst, FB1[AK], FA0[AK], R);
    Result := Lst.ToArray;
  finally
    Lst.Free;
  end;
end;

function TChordCtrl.LinkFill(AK: Integer): TColor;
begin
  if Links[AK].Color <> clNone then
    Result := Links[AK].Color
  else
    Result := FItems[Links[AK].FromIndex].Color;
end;

function TChordCtrl.InPoly(const AP: TArray<TPointF>; AX, AY: Single): Boolean;
var
  I, J: Integer;
begin
  Result := False;
  J := High(AP);
  for I := 0 to High(AP) do
  begin
    if ((AP[I].Y > AY) <> (AP[J].Y > AY)) and
      (AX < (AP[J].X - AP[I].X) * (AY - AP[I].Y) / (AP[J].Y - AP[I].Y) + AP[I].X) then
      Result := not Result;
    J := I;
  end;
end;

{ ---- dessin ---- }

procedure TChordCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, I, TH, TW: Integer;
  A, SinA, CosA: Double;
  X, Y, L: Single;
  Txt: string;
  Alpha: Integer;
begin
  inherited PaintStatic(ARenderer);
  Alpha := Round(FLinkOpacity * 2.55);
  for K := 0 to FCount - 1 do
  begin
    if not LinkValid(Links[K]) then Continue;
    ARenderer.Polygon(RibbonPoly(K), ChartFill(LinkFill(K), Alpha),
      ChartStroke(LinkFill(K), 0.75, Min(255, Alpha + 60)));
  end;
  for I := 0 to FItems.Count - 1 do
  begin
    if FTot[I] <= 0 then Continue;
    ARenderer.Polygon(ArcPoly(FG0[I], FG1[I], FR * (1 - FArcWidth / 100), FR),
      ChartFill(FItems[I].Color), NoStroke);
  end;
  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('Ag', Font);
    for I := 0 to FItems.Count - 1 do
    begin
      if FTot[I] <= 0 then Continue;
      A := ScreenAngle((FG0[I] + FG1[I]) / 2 * AngleSpan);
      X := PolarX(A, FR + 6);
      Y := PolarY(A, FR + 6);
      Txt := FItems[I].DisplayName;
      TW := ARenderer.TextWidth(Txt, Font);
      SinA := Sin(DegToRad(A));
      CosA := Cos(DegToRad(A));
      if SinA >= 0.15 then L := X
      else if SinA <= -0.15 then L := X - TW
      else L := X - TW / 2;
      ARenderer.LabelText(L, Y - TH / 2 - CosA * TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TChordCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, K, Idx, Sub: Integer;

  procedure Overlay(AK: Integer);
  begin
    ARenderer.Polygon(RibbonPoly(AK), ChartFill(LinkFill(AK), 190), ChartStroke(ColorSelection, 1.5));
  end;

begin
  if Length(FTot) <> FItems.Count then Exit;
  for M := 0 to 1 do
  begin
    if M = 0 then
    begin
      Idx := FSelIdx;
      Sub := FSelSub;
    end
    else
    begin
      Idx := FHoverIdx;
      Sub := FHoverSub;
    end;
    if (Idx < 0) or (Idx >= FItems.Count) then Continue;
    if Sub > 0 then
    begin
      if (Sub - 1 < FCount) and LinkValid(Links[Sub - 1]) then Overlay(Sub - 1);
    end
    else
    begin
      for K := 0 to FCount - 1 do
        if LinkValid(Links[K]) and ((Links[K].FromIndex = Idx) or (Links[K].ToIndex = Idx)) then
          Overlay(K);
      if FTot[Idx] > 0 then
        ARenderer.Polygon(ArcPoly(FG0[Idx], FG1[Idx], FR * (1 - FArcWidth / 100), FR), NoFill,
          ChartStroke(ColorSelection, 2.5));
    end;
  end;
end;

{ ---- survol ---- }

function TChordCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, K: Integer;
  R, Frac: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureChord;
  if Length(FTot) <> FItems.Count then Exit;
  R := RadiusAt(AX, AY);
  if R > FR then Exit;
  if R >= FR * (1 - FArcWidth / 100) then
  begin
    Frac := DataAngleAt(AX, AY);
    if Frac > AngleSpan then Exit;
    Frac := Frac / AngleSpan;
    for I := 0 to FItems.Count - 1 do
      if (FTot[I] > 0) and (Frac >= FG0[I]) and (Frac < FG1[I]) then
      begin
        AIdx := I;
        ASub := 0;
        Result := True;
        Exit;
      end;
    Exit;
  end;
  for K := FCount - 1 downto 0 do
  begin
    if not LinkValid(Links[K]) then Continue;
    if InPoly(RibbonPoly(K), AX, AY) then
    begin
      AIdx := Links[K].FromIndex;
      ASub := K + 1;
      Result := True;
      Exit;
    end;
  end;
end;

function TChordCtrl.HoverText(AIdx, ASub: Integer): string;
var
  L: TChartLink;
begin
  if (ASub > 0) and (ASub - 1 < FCount) then
  begin
    L := Links[ASub - 1];
    Result := FItems[L.FromIndex].DisplayName + ' - ' + FItems[L.ToIndex].DisplayName +
      ' : ' + FormatValue(L.Weight);
    if L.Caption <> '' then Result := L.Caption + ' (' + Result + ')';
  end
  else
  begin
    Result := FItems[AIdx].DisplayName;
    if AIdx < Length(FTot) then Result := Result + ' : ' + FormatValue(FTot[AIdx]);
  end;
end;

end.
