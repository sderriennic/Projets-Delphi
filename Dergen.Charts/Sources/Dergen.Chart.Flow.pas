{******************************************************************************
 * Dergen.Chart.Flow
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
unit Dergen.Chart.Flow;

{ TFlowChart - socle commun des diagrammes de flux a colonnes (Sankey, Alluvial), Delphi 10.2
  Porte ce qui est identique : etat de la topologie et de la geometrie, echelle commune, placement
  des noeuds et des rubans, survol, orientation, proprietes NodeWidth / NodeSize / NodePadding /
  LinkOpacity / ReduceCrossings / Orientation.
  Les composants derives fournissent : la collection de noeuds (ItemsCollection), le calcul des
  colonnes et de l'ordre (BuildTopology), la mise en page (DoLayout), le dessin et le texte du survol. }

interface

uses
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

const
  BandSteps = 24;

type
  TFlowChart = class(TGraphChart)
  private
    procedure SetNodeWidth(AValue: Integer);
    procedure SetNodePadding(AValue: Integer);
    procedure SetReduceCrossings(AValue: Boolean);
    procedure SetOrientation(AValue: TChartOrientation);
  protected
    FNodeWidth, FNodePadding: Integer;
    FReduceCrossings: Boolean;
    FOrientation: TChartOrientation;
    FTopoDirty, FGeomDirty: Boolean;
    FPlot: TRectF;                         // zone ecran
    FVP: TRectF;                           // zone virtuelle (u = sens des colonnes, v = travers)
    FColCount: Integer;
    FCol: TArray<Integer>;                 // noeud -> colonne (-1 si invisible)
    FColNodes: TArray<TArray<Integer>>;    // colonne -> noeuds dans l'ordre d'affichage
    FIn, FOut, FVal: TArray<Double>;
    FLkS, FLkT: TArray<Integer>;           // lien -> noeud source / cible (-1 si ignore)
    FX: TArray<Single>;                    // colonne -> position u
    FNodeY, FNodeH: TArray<Single>;
    FSY, FTY, FTh: TArray<Single>;         // lien -> v source / v cible / epaisseur
    function Pt(AU, AValue: Single): TPointF;
    procedure TouchTopo;
    procedure TouchGeom;
    { colonnes, ordre des noeuds, flux entrants / sortants : propre a chaque diagramme }
    procedure BuildTopology; virtual; abstract;
    procedure Geometry;
    procedure SortLinks(var AA: TArray<Integer>; AUseTarget: Boolean);
    function LinkReady(AK: Integer): Boolean;
    function LinkX(AK: Integer; AT: Single): Single;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure LinksChanged; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
  public
    { A = x, B = y, normalises 0..1 dans la zone du graphique }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    { nombre de colonnes calculees (apres un premier rendu) }
    property ColumnCount: Integer read FColCount;
  published
    property NodeWidth: Integer read FNodeWidth write SetNodeWidth;
    { alias harmonise (voir Network, ArcDiagram, Dendrogram) }
    property NodeSize: Integer read FNodeWidth write SetNodeWidth stored False;
    property NodePadding: Integer read FNodePadding write SetNodePadding;
    property LinkOpacity;
    property ReduceCrossings: Boolean read FReduceCrossings write SetReduceCrossings default True;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
  end;

{ interpolation de Bezier cubique (abscisse ou ordonnee d'un ruban) }
function Cubic(AA, AB, AC, AD, AT: Single): Single;

implementation

function Cubic(AA, AB, AC, AD, AT: Single): Single;
var
  U: Single;
begin
  U := 1 - AT;
  Result := U * U * U * AA + 3 * U * U * AT * AB + 3 * U * AT * AT * AC + AT * AT * AT * AD;
end;

procedure TFlowChart.BeforeRender;
begin
  if FTopoDirty then
  begin
    BuildTopology;
    FTopoDirty := False;
    FGeomDirty := True;
  end;
end;

procedure TFlowChart.Geometry;
var
  N, C, I, K, MaxN: Integer;
  Scale, Tot, Avail, Pad, ColH, Y, Cur: Single;
  Outs, Ins: TArray<Integer>;
begin
  N := ItemsCollection.Count;
  SetLength(FNodeY, N);
  SetLength(FNodeH, N);
  SetLength(FX, FColCount);
  SetLength(FSY, Links.Count);
  SetLength(FTY, Links.Count);
  SetLength(FTh, Links.Count);
  if FColCount = 0 then Exit;
  for C := 0 to FColCount - 1 do
    if FColCount = 1 then
      FX[C] := (FVP.Left + FVP.Right - FNodeWidth) / 2
    else
      FX[C] := FVP.Left + C * (FVP.Width - FNodeWidth) / (FColCount - 1);
  MaxN := 1;
  for C := 0 to FColCount - 1 do
    MaxN := Max(MaxN, Length(FColNodes[C]));
  Pad := Min(Double(FNodePadding), FVP.Height * 0.3 / Max(MaxN - 1, 1));
  Scale := 1E12;
  for C := 0 to FColCount - 1 do
  begin
    Tot := 0;
    for I := 0 to High(FColNodes[C]) do
      Tot := Tot + FVal[FColNodes[C][I]];
    if Tot <= 0 then Continue;
    Avail := FVP.Height - Pad * Max(High(FColNodes[C]), 0);
    Scale := Min(Scale, Avail / Tot);
  end;
  if Scale > 1E11 then Scale := 1;
  for C := 0 to FColCount - 1 do
  begin
    Tot := 0;
    for I := 0 to High(FColNodes[C]) do
      Tot := Tot + FVal[FColNodes[C][I]];
    ColH := Tot * Scale + Pad * Max(High(FColNodes[C]), 0);
    Y := FVP.Top + (FVP.Height - ColH) / 2;
    for I := 0 to High(FColNodes[C]) do
    begin
      FNodeY[FColNodes[C][I]] := Y;
      FNodeH[FColNodes[C][I]] := FVal[FColNodes[C][I]] * Scale;
      Y := Y + FNodeH[FColNodes[C][I]] + Pad;
    end;
  end;
  for K := 0 to Links.Count - 1 do
    if FLkS[K] >= 0 then FTh[K] := Links[K].Weight * Scale else FTh[K] := 0;
  for I := 0 to N - 1 do
  begin
    if FCol[I] < 0 then Continue;
    SetLength(Outs, 0);
    SetLength(Ins, 0);
    for K := 0 to Links.Count - 1 do
    begin
      if FLkS[K] = I then
      begin
        SetLength(Outs, Length(Outs) + 1);
        Outs[High(Outs)] := K;
      end;
      if FLkT[K] = I then
      begin
        SetLength(Ins, Length(Ins) + 1);
        Ins[High(Ins)] := K;
      end;
    end;
    SortLinks(Outs, True);
    SortLinks(Ins, False);
    Cur := FNodeY[I];
    for K := 0 to High(Outs) do
    begin
      FSY[Outs[K]] := Cur;
      Cur := Cur + FTh[Outs[K]];
    end;
    Cur := FNodeY[I];
    for K := 0 to High(Ins) do
    begin
      FTY[Ins[K]] := Cur;
      Cur := Cur + FTh[Ins[K]];
    end;
  end;
end;

function TFlowChart.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, K, It: Integer;
  Xs, Xt, T, Lo, Hi, Yt, Th, U, V: Single;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FNodeY) <> ItemsCollection.Count then Exit;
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
  for I := ItemsCollection.Count - 1 downto 0 do
    if (FCol[I] >= 0) and (U >= FX[FCol[I]] - 1) and (U <= FX[FCol[I]] + FNodeWidth + 1) and
       (V >= FNodeY[I] - 1) and (V <= FNodeY[I] + Max(FNodeH[I], 1) + 1) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  for K := Links.Count - 1 downto 0 do
  begin
    if not LinkReady(K) then Continue;
    Xs := FX[FCol[FLkS[K]]] + FNodeWidth;
    Xt := FX[FCol[FLkT[K]]];
    if (U < Xs) or (U > Xt) then Continue;
    Lo := 0;
    Hi := 1;
    It := 0;
    while It < 20 do
    begin
      Inc(It);
      T := (Lo + Hi) / 2;
      if LinkX(K, T) < U then Lo := T else Hi := T;
    end;
    T := (Lo + Hi) / 2;
    Yt := Cubic(FSY[K], FSY[K], FTY[K], FTY[K], T);
    Th := Max(FTh[K], 1);
    if (V >= Yt - 1) and (V <= Yt + Th + 1) then
    begin
      AIdx := FLkS[K];
      ASub := K + 1;
      Result := True;
      Exit;
    end;
  end;
end;

procedure TFlowChart.ItemsChanged;
begin
  FTopoDirty := True;
  FGeomDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function TFlowChart.LinkReady(AK: Integer): Boolean;
begin
  Result := (AK >= 0) and (AK < Length(FLkS)) and (AK < Length(FSY)) and (FLkS[AK] >= 0);
end;

function TFlowChart.LinkX(AK: Integer; AT: Single): Single;
var
  Xs, Xt, Xm: Single;
begin
  Xs := FX[FCol[FLkS[AK]]] + FNodeWidth;
  Xt := FX[FCol[FLkT[AK]]];
  Xm := (Xs + Xt) / 2;
  Result := Cubic(Xs, Xm, Xm, Xt, AT);
end;

procedure TFlowChart.LinksChanged;
begin
  FTopoDirty := True;
  FGeomDirty := True;
  FStaticDirty := True;
  inherited LinksChanged;
end;

function TFlowChart.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

function TFlowChart.Pt(AU, AValue: Single): TPointF;
begin
  if FOrientation = coVertical then Result := PointF(AValue, AU) else Result := PointF(AU, AValue);
end;

procedure TFlowChart.SetNodePadding(AValue: Integer);
begin
  FNodePadding := EnsureRange(AValue, 0, 60);
  TouchGeom;
end;

procedure TFlowChart.SetNodeWidth(AValue: Integer);
begin
  FNodeWidth := EnsureRange(AValue, 2, 60);
  TouchGeom;
end;

procedure TFlowChart.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  TouchGeom;
end;

procedure TFlowChart.SetReduceCrossings(AValue: Boolean);
begin
  FReduceCrossings := AValue;
  TouchTopo;
end;

procedure TFlowChart.SortLinks(var AA: TArray<Integer>; AUseTarget: Boolean);
var
  I, J, T: Integer;
  function KeyOf(AK: Integer): Single;
  begin
    if AUseTarget then Result := FNodeY[FLkT[AK]] else Result := FNodeY[FLkS[AK]];
  end;
begin
  for I := 1 to High(AA) do
  begin
    T := AA[I];
    J := I - 1;
    while (J >= 0) and (KeyOf(AA[J]) > KeyOf(T)) do
    begin
      AA[J + 1] := AA[J];
      Dec(J);
    end;
    AA[J + 1] := T;
  end;
end;

procedure TFlowChart.TouchGeom;
begin
  FGeomDirty := True;
  Redraw;
end;

procedure TFlowChart.TouchTopo;
begin
  FTopoDirty := True;
  FGeomDirty := True;
  Redraw;
end;

end.
