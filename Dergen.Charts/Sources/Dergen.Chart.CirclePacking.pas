{******************************************************************************
 * Dergen.Chart.CirclePacking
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
unit Dergen.Chart.CirclePacking;

{ TCirclePackingCtrl - cercles imbriques (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : noeuds (ParentIndex = -1 pour une racine, Value pour les feuilles)
  Feuille   : cercle d'aire proportionnelle a Value (echelle commune a tout le graphique)
  Noeud     : cercle englobant ses enfants (+ Padding pixels entre cercles)
  Disposition : tassement glouton deterministe (cercles tries par rayon decroissant, chacun pose tangent
  a deux cercles deja places, au plus pres du centre de masse, sans chevauchement) puis cercle englobant
  par iterations (Badoiu-Clarkson) ; plusieurs racines : racine virtuelle non dessinee.
  Pour plus de ~400 freres sous un meme noeud le calcul devient sensiblement plus long.
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TCirclePackingCtrl = class(TTreeChart)
  private
    FPadding, FCircleOpacity, FDepthLimit: Integer;
    FColorMode: TTreeColorMode;
    FShadeByDepth, FShowPercent, FShowParentCircles, FLayoutDirty: Boolean;
    FArea: TRectF;
    FLastLabels: Boolean;
    FTotal, FScale: Double;
    FRelX, FRelY, FRad: TArray<Double>;   // espace unitaire, relatif au centre du parent
    FCpX, FCpY, FCpR: TArray<Double>;     // pixels, absolu
    procedure SetPadding(AValue: Integer);
    procedure SetCircleOpacity(AValue: Integer);
    procedure SetDepthLimit(AValue: Integer);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetShadeByDepth(AValue: Boolean);
    procedure SetShowPercent(AValue: Boolean);
    procedure SetShowParentCircles(AValue: Boolean);
    procedure Relayout;
    function HasKids(AId: Integer): Boolean;
    function Expands(AId: Integer): Boolean;
    function PackNode(AId: Integer; APad: Double): Double;
    procedure PlaceNode(AId: Integer);
    function NodeVisible(AIndex: Integer): Boolean;
    function NodeFill(AIndex: Integer): TColor;
  protected
    procedure DoLayout; override;
    procedure TreeChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    { A = x, B = y, normalises 0..1 dans la zone du graphique }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Padding: Integer read FPadding write SetPadding default 4;
    property CircleOpacity: Integer read FCircleOpacity write SetCircleOpacity default 85;
    property DepthLimit: Integer read FDepthLimit write SetDepthLimit default 0;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
    property ShowParentCircles: Boolean read FShowParentCircles write SetShowParentCircles default True;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent default False;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


{ ---- geometrie ---- }

{ centres des cercles de rayon ARad tangents a A et B (0 ou 2 solutions) }
function Tangents(AXA, AYA, ARA, AXB, AYB, ARB, ARad: Double; out AX1, AY1, AX2, AY2: Double): Boolean;
var
  DA, DB, D, A, H2, H, PX, PY, UX, UY: Double;
begin
  Result := False;
  DA := ARA + ARad;
  DB := ARB + ARad;
  D := Hypot(AXB - AXA, AYB - AYA);
  if D < 1E-12 then Exit;
  if (D > DA + DB) or (D < Abs(DA - DB)) then Exit;
  A := (DA * DA - DB * DB + D * D) / (2 * D);
  H2 := DA * DA - A * A;
  if H2 < 0 then H := 0 else H := Sqrt(H2);
  UX := (AXB - AXA) / D;
  UY := (AYB - AYA) / D;
  PX := AXA + A * UX;
  PY := AYA + A * UY;
  AX1 := PX - H * UY;
  AY1 := PY + H * UX;
  AX2 := PX + H * UY;
  AY2 := PY - H * UX;
  Result := True;
end;

{ tassement de cercles tries par rayon decroissant }
procedure PackSiblings(const ARad: TArray<Double>; out AX, AY: TArray<Double>);
var
  N, I, J, K, L: Integer;
  Rk, Eps, Gx, Gy, SumA, SumX, SumY, Best, Sc, MaxRight, D: Double;
  CX, CY: array[0..1] of Double;
  Found, Ok: Boolean;
  BX, BY: Double;
  M: Integer;
begin
  N := Length(ARad);
  SetLength(AX, N);
  SetLength(AY, N);
  if N = 0 then Exit;
  AX[0] := 0;
  AY[0] := 0;
  if N = 1 then Exit;
  AX[1] := ARad[0] + ARad[1];
  AY[1] := 0;
  Eps := 1E-9 * (ARad[0] + 1);
  SumA := Sqr(ARad[0]) + Sqr(ARad[1]);
  SumX := Sqr(ARad[0]) * AX[0] + Sqr(ARad[1]) * AX[1];
  SumY := 0;
  for K := 2 to N - 1 do
  begin
    Rk := ARad[K];
    Gx := SumX / SumA;
    Gy := SumY / SumA;
    Best := MaxDouble;
    BX := 0;
    BY := 0;
    Found := False;
    for I := 0 to K - 2 do
      for J := I + 1 to K - 1 do
      begin
        D := Hypot(AX[I] - AX[J], AY[I] - AY[J]);
        if D > ARad[I] + ARad[J] + 2 * Rk + Eps then Continue;
        if not Tangents(AX[I], AY[I], ARad[I], AX[J], AY[J], ARad[J], Rk, CX[0], CY[0], CX[1], CY[1]) then
          Continue;
        for M := 0 to 1 do
        begin
          Ok := True;
          for L := 0 to K - 1 do
            if Hypot(CX[M] - AX[L], CY[M] - AY[L]) < ARad[L] + Rk - Eps then
            begin
              Ok := False;
              Break;
            end;
          if not Ok then Continue;
          Sc := Hypot(CX[M] - Gx, CY[M] - Gy) + Rk;
          if Sc < Best then
          begin
            Best := Sc;
            BX := CX[M];
            BY := CY[M];
            Found := True;
          end;
        end;
      end;
    if not Found then
    begin
      MaxRight := AX[0] + ARad[0];
      for L := 1 to K - 1 do
        MaxRight := Max(MaxRight, AX[L] + ARad[L]);
      BX := MaxRight + Rk;
      BY := 0;
    end;
    AX[K] := BX;
    AY[K] := BY;
    SumA := SumA + Rk * Rk;
    SumX := SumX + Rk * Rk * BX;
    SumY := SumY + Rk * Rk * BY;
  end;
end;

{ cercle englobant (approche par iterations ; le rayon renvoye englobe toujours tous les cercles) }
procedure Enclose(const AX, AY, ARad: TArray<Double>; out AECx, AECy, AER: Double);
var
  N, I, K, Far: Integer;
  MinX, MaxX, MinY, MaxY, D, Worst, Ux, Uy: Double;
begin
  N := Length(AX);
  AECx := 0;
  AECy := 0;
  AER := 0;
  if N = 0 then Exit;
  MinX := AX[0] - ARad[0];
  MaxX := AX[0] + ARad[0];
  MinY := AY[0] - ARad[0];
  MaxY := AY[0] + ARad[0];
  for I := 1 to N - 1 do
  begin
    MinX := Min(MinX, AX[I] - ARad[I]);
    MaxX := Max(MaxX, AX[I] + ARad[I]);
    MinY := Min(MinY, AY[I] - ARad[I]);
    MaxY := Max(MaxY, AY[I] + ARad[I]);
  end;
  AECx := (MinX + MaxX) / 2;
  AECy := (MinY + MaxY) / 2;
  if N > 1 then
    for K := 1 to 400 do
    begin
      Far := 0;
      Worst := -1;
      for I := 0 to N - 1 do
      begin
        D := Hypot(AX[I] - AECx, AY[I] - AECy) + ARad[I];
        if D > Worst then
        begin
          Worst := D;
          Far := I;
        end;
      end;
      D := Hypot(AX[Far] - AECx, AY[Far] - AECy);
      if D < 1E-12 then Break;
      Ux := (AX[Far] - AECx) / D;
      Uy := (AY[Far] - AECy) / D;
      { point le plus eloigne : centre du cercle + rayon dans la direction opposee au centre courant }
      AECx := AECx + (AX[Far] + Ux * ARad[Far] - AECx) / (K + 1);
      AECy := AECy + (AY[Far] + Uy * ARad[Far] - AECy) / (K + 1);
    end;
  for I := 0 to N - 1 do
    AER := Max(AER, Hypot(AX[I] - AECx, AY[I] - AECy) + ARad[I]);
end;

{ ---- TCirclePackingCtrl ---- }

constructor TCirclePackingCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPadding := 4;
  FCircleOpacity := 85;
  FColorMode := tcInherit;
  FShadeByDepth := True;
  FShowParentCircles := True;
  FLayoutDirty := True;
end;

procedure TCirclePackingCtrl.SetPadding(AValue: Integer);
begin
  FPadding := EnsureRange(AValue, 0, 30);
  FLayoutDirty := True;
  Redraw;
end;

procedure TCirclePackingCtrl.SetCircleOpacity(AValue: Integer);
begin
  FCircleOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TCirclePackingCtrl.SetDepthLimit(AValue: Integer);
begin
  FDepthLimit := EnsureRange(AValue, 0, 32);
  FLayoutDirty := True;
  Redraw;
end;

procedure TCirclePackingCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TCirclePackingCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

procedure TCirclePackingCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  Redraw;
end;

procedure TCirclePackingCtrl.SetShowParentCircles(AValue: Boolean);
begin
  FShowParentCircles := AValue;
  Redraw;
end;

{ ---- disposition ---- }

procedure TCirclePackingCtrl.TreeChanged;
var
  K, N: Integer;
begin
  N := ItemsCollection.Count;
  FTotal := 0;
  for K := 0 to High(FChildren[N]) do
    FTotal := FTotal + FSub[FChildren[N][K]];
  FLayoutDirty := True;
end;

procedure TCirclePackingCtrl.DoLayout;
var
  M: Single;
  NewArea: TRectF;
begin
  M := BorderWidth + 6;
  NewArea := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  if (NewArea.Left <> FArea.Left) or (NewArea.Top <> FArea.Top) or
    (NewArea.Right <> FArea.Right) or (NewArea.Bottom <> FArea.Bottom) or
    (ShowItemLabels <> FLastLabels) or (Length(FCpR) <> ItemsCollection.Count + 1) then
    FLayoutDirty := True;
  FArea := NewArea;
  FLastLabels := ShowItemLabels;
  if FLayoutDirty then Relayout;
end;

function TCirclePackingCtrl.HasKids(AId: Integer): Boolean;
var
  K: Integer;
begin
  Result := False;
  for K := 0 to High(FChildren[AId]) do
    if FSub[FChildren[AId][K]] > 0 then
    begin
      Result := True;
      Exit;
    end;
end;

{ le noeud est decompose en cercles enfants (sinon il est dessine comme une feuille) }
function TCirclePackingCtrl.Expands(AId: Integer): Boolean;
begin
  Result := HasKids(AId) and
    ((AId = ItemsCollection.Count) or (FDepthLimit = 0) or (FDepth[AId] < FDepthLimit - 1));
end;

function TCirclePackingCtrl.PackNode(AId: Integer; APad: Double): Double;
var
  Ids: TArray<Integer>;
  Rad, X, Y: TArray<Double>;
  N, I, J, T, Kid: Integer;
  G, TR, Ex, Ey, Er: Double;
begin
  if not Expands(AId) then
  begin
    FRad[AId] := Sqrt(Max(FSub[AId], 0));
    Result := FRad[AId];
    Exit;
  end;
  G := APad / 2;
  N := 0;
  SetLength(Ids, Length(FChildren[AId]));
  for I := 0 to High(FChildren[AId]) do
    if FSub[FChildren[AId][I]] > 0 then
    begin
      Ids[N] := FChildren[AId][I];
      Inc(N);
    end;
  SetLength(Ids, N);
  SetLength(Rad, N);
  for I := 0 to N - 1 do
  begin
    PackNode(Ids[I], APad);
    Rad[I] := FRad[Ids[I]] + G;
  end;
  for I := 1 to N - 1 do      // tri decroissant par rayon (insertion, stable)
  begin
    T := Ids[I];
    TR := Rad[I];
    J := I - 1;
    while (J >= 0) and (Rad[J] < TR) do
    begin
      Ids[J + 1] := Ids[J];
      Rad[J + 1] := Rad[J];
      Dec(J);
    end;
    Ids[J + 1] := T;
    Rad[J + 1] := TR;
  end;
  PackSiblings(Rad, X, Y);
  Enclose(X, Y, Rad, Ex, Ey, Er);
  for I := 0 to N - 1 do
  begin
    Kid := Ids[I];
    FRelX[Kid] := X[I] - Ex;
    FRelY[Kid] := Y[I] - Ey;
  end;
  FRad[AId] := Er;
  Result := Er;
end;

procedure TCirclePackingCtrl.PlaceNode(AId: Integer);
var
  K, Kid: Integer;
begin
  for K := 0 to High(FChildren[AId]) do
  begin
    Kid := FChildren[AId][K];
    if FSub[Kid] <= 0 then Continue;
    FCpX[Kid] := FCpX[AId] + FRelX[Kid] * FScale;
    FCpY[Kid] := FCpY[AId] + FRelY[Kid] * FScale;
    FCpR[Kid] := FRad[Kid] * FScale;
    if Expands(Kid) then PlaceNode(Kid);
  end;
end;

procedure TCirclePackingCtrl.Relayout;
var
  N, I: Integer;
  Av, R0, R1, S0: Double;
begin
  N := ItemsCollection.Count;
  SetLength(FRelX, N + 1);
  SetLength(FRelY, N + 1);
  SetLength(FRad, N + 1);
  SetLength(FCpX, N + 1);
  SetLength(FCpY, N + 1);
  SetLength(FCpR, N + 1);
  for I := 0 to N do
  begin
    FRelX[I] := 0;
    FRelY[I] := 0;
    FRad[I] := 0;
    FCpX[I] := 0;
    FCpY[I] := 0;
    FCpR[I] := 0;
  end;
  Av := Min(FArea.Width, FArea.Height) / 2;
  if (Length(FChildren) = N + 1) and (Av > 2) and HasKids(N) then
  begin
    R0 := PackNode(N, 0);
    if R0 > 0 then
    begin
      S0 := Av / R0;
      R1 := PackNode(N, FPadding / S0);
      FScale := Av / R1;
      FCpX[N] := (FArea.Left + FArea.Right) / 2;
      FCpY[N] := (FArea.Top + FArea.Bottom) / 2;
      PlaceNode(N);
    end;
  end;
  FLayoutDirty := False;
  FStaticDirty := True;
end;

function TCirclePackingCtrl.NodeVisible(AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(FCpR) - 1) and (AIndex < Length(FActive)) and FActive[AIndex] and
    (FCpR[AIndex] > 0.5) and ((FDepthLimit = 0) or (FDepth[AIndex] < FDepthLimit));
end;

function TCirclePackingCtrl.NodeFill(AIndex: Integer): TColor;
begin
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

{ ---- dessin ---- }

procedure TCirclePackingCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  D, I, TH, TW: Integer;
  Col: TColor;
  Lum, Alpha: Integer;
  TC: TColor;
  Txt: string;
  Rr, Chord, Dd: Double;
  BackCol, EdgeCol: TColor;
begin
  ARenderer.Rectangle(FArea.Left, FArea.Top, FArea.Width, FArea.Height, BackFill, NoStroke);
  for D := 0 to FMaxDepth do
    for I := 0 to ItemsCollection.Count - 1 do
      if (FDepth[I] = D) and NodeVisible(I) then
      begin
        if Expands(I) then
        begin
          if not FShowParentCircles then Continue;
          Alpha := Round(FCircleOpacity * 2.55 * 0.4);
          ARenderer.Ellipse(FCpX[I], FCpY[I], FCpR[I], FCpR[I], ChartFill(NodeFill(I), Alpha),
            ChartStroke(NodeFill(I), 1, 200));
        end
        else if (FCpR[I] < 4) or not ItemGradient then
          ARenderer.Ellipse(FCpX[I], FCpY[I], FCpR[I], FCpR[I],
            ChartFill(NodeFill(I), Round(FCircleOpacity * 2.55)), ChartStroke(Color, 1))
        else
        begin
          { degrade radial : centre eclairci, bord a la couleur du noeud (disque opaque : la
            transparence est simulee en melangeant avec le fond) }
          if Transparent then BackCol := Color else BackCol := ColorBackCenter;
          EdgeCol := ChartBlend(BackCol, NodeFill(I), FCircleOpacity / 100);
          ARenderer.Disc(FCpX[I], FCpY[I], FCpR[I], ChartBlend(EdgeCol, clWhite, 0.5), EdgeCol);
          ARenderer.Ellipse(FCpX[I], FCpY[I], FCpR[I], FCpR[I], NoFill, ChartStroke(Color, 1));
        end;
      end;
  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('Ag', Font);
    for I := 0 to ItemsCollection.Count - 1 do
    begin
      if not NodeVisible(I) then Continue;
      Txt := Items[I].DisplayName;
      if Txt = '' then Continue;
      TW := ARenderer.TextWidth(Txt, Font);
      Rr := FCpR[I];
      if Expands(I) then
      begin
        { nom du noeud : en haut du cercle, si la corde disponible le permet }
        if not FShowParentCircles then Continue;
        Dd := TH + 4;
        if Dd >= Rr then Continue;
        Chord := 2 * Sqrt(Max(Sqr(Rr) - Sqr(Rr - Dd), 0));
        if TW + 10 <= Chord then
          ARenderer.LabelText(FCpX[I] - TW / 2, FCpY[I] - Rr + 3, Txt, Font, Font.Color);
      end
      else
      begin
        Chord := 2 * Sqrt(Max(Sqr(Rr) - Sqr(TH / 2), 0));
        if (TW + 4 <= Chord) and (TH + 2 <= 2 * Rr) then
        begin
          Col := ColorToRGB(NodeFill(I));
          Lum := ((Col and $FF) * 299 + ((Col shr 8) and $FF) * 587 +
            ((Col shr 16) and $FF) * 114) div 1000;
          if Lum > 150 then TC := clBlack else TC := clWhite;
          ARenderer.Text(FCpX[I] - TW / 2, FCpY[I] - TH / 2, Txt, Font, TC);
        end;
      end;
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FArea.Left, FArea.Top, FArea.Width, FArea.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

{ la legende reprend la couleur reellement dessinee }
function TCirclePackingCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := NodeFill(AIndex);
end;

procedure TCirclePackingCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or not NodeVisible(Idx) then Continue;
    ARenderer.Ellipse(FCpX[Idx], FCpY[Idx], FCpR[Idx], FCpR[Idx], NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

{ ---- survol : cercle le plus profond sous la souris ---- }

function TCirclePackingCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  D, I: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureTree;
  if Length(FCpR) <> ItemsCollection.Count + 1 then Exit;
  for D := FMaxDepth downto 0 do
    for I := 0 to ItemsCollection.Count - 1 do
      if (FDepth[I] = D) and NodeVisible(I) and
        (Hypot(AX - FCpX[I], AY - FCpY[I]) <= FCpR[I]) then
      begin
        AIdx := I;
        ASub := 0;
        Result := True;
        Exit;
      end;
end;

function TCirclePackingCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Items[AIdx].DisplayName;
  if AIdx < Length(FSub) then
  begin
    Result := Result + ' : ' + FormatValue(FSub[AIdx]);
    if FShowPercent and (FTotal > 0) then
      Result := Result + ' (' + FormatFloat('0.#', 100 * FSub[AIdx] / FTotal) + ' %)';
  end;
end;

function TCirclePackingCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FArea.Left) / Max(FArea.Width, 1);
  AB := (AY - FArea.Top) / Max(FArea.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
