{******************************************************************************
 * Dergen.Chart.Network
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
unit Dergen.Chart.Network;

{ TNetworkCtrl - reseau / graphe de noeuds (Delphi 10.2) base sur Dergen.Chart.Struct / TGraphChart
  Items : noeuds (Size = poids visuel), Links : liens ponderes (AddLink(AFrom, ATo, AWeight, ...))
  LayoutMode : nlForce (Fruchterman-Reingold, affinable par Relax) ou nlCircle (AngleStart/AngleSpan) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TNetworkLayout = (nlForce, nlCircle);

  TNetworkItem = class(TChartItem)
  private
    FSize: Double;
    procedure SetSize(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property Size: Double read FSize write SetSize;
  end;

  TNetworkItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TNetworkItem;
    procedure SetItem(AIndex: Integer; AValue: TNetworkItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TNetworkItem;
    property Items[Index: Integer]: TNetworkItem read GetItem write SetItem; default;
  end;

  TNetworkCtrl = class(TGraphChart)
  private
    FItems: TNetworkItems;
    FLayoutMode: TNetworkLayout;
    FLinkWidth, FLinkMaxWidth, FNodeSize: Integer;
    FShowArrows, FDirty: Boolean;
    FPX, FPY: TArray<Double>;
    FDeg: TArray<Integer>;
    FWDeg: TArray<Double>;
    FMaxW: Double;
    procedure SetItems(AValue: TNetworkItems);
    procedure SetLayoutMode(AValue: TNetworkLayout);
    procedure SetLinkWidth(AValue: Integer);
    procedure SetLinkMaxWidth(AValue: Integer);
    procedure SetNodeSize(AValue: Integer);
    procedure SetShowArrows(AValue: Boolean);
    procedure EnsureGraph;
    procedure ForceLayout(AIterations: Integer; AReset: Boolean);
    procedure SeparateFromLinks;
    procedure NodeXY(AIndex: Integer; out AX, AY: Single);
    function NodeRad(AIndex: Integer): Single;
    function LinkColor(AL: TChartLink): TColor;
    procedure PlaceLabels(ARenderer: TChartRenderer);
    procedure DrawLinkLine(ARenderer: TChartRenderer; const AStroke: TChartStroke; AL: TChartLink;
      AArrow: Boolean);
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
    function AddItem(ASize: Double = 1; const ACaption: string = '';
      AColor: TColor = clNone): TNetworkItem;
    procedure Relax(AIterations: Integer = 50);
  published
    property Items: TNetworkItems read FItems write SetItems;
    property LayoutMode: TNetworkLayout read FLayoutMode write SetLayoutMode default nlForce;
    property LinkWidth: Integer read FLinkWidth write SetLinkWidth default 1;
    property LinkMaxWidth: Integer read FLinkMaxWidth write SetLinkMaxWidth default 6;
    property LinkOpacity default 60;
    property NodeSize: Integer read FNodeSize write SetNodeSize default 14;
    { alias harmonise (voir Alluvial, Sankey) }
    property NodeWidth: Integer read FNodeSize write SetNodeSize stored False;
    property ShowArrows: Boolean read FShowArrows write SetShowArrows default False;
    property AngleStart;
    property AngleSpan;
    property AngleDirection;
    property RangeFormat;
    property RangeUnit;
  end;


implementation



{ TNetworkItem }

constructor TNetworkItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FSize := 1;
end;

procedure TNetworkItem.Assign(ASource: TPersistent);
begin
  if ASource is TNetworkItem then
    FSize := TNetworkItem(ASource).FSize;
  inherited Assign(ASource);
end;

procedure TNetworkItem.SetSize(const AValue: Double);
begin
  FSize := Max(AValue, 0);
  Changed(False);
end;

{ TNetworkItems }

constructor TNetworkItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TNetworkItem);
end;

function TNetworkItems.Add: TNetworkItem;
begin
  Result := TNetworkItem(inherited Add);
end;

function TNetworkItems.GetItem(AIndex: Integer): TNetworkItem;
begin
  Result := TNetworkItem(inherited GetItem(AIndex));
end;

procedure TNetworkItems.SetItem(AIndex: Integer; AValue: TNetworkItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TNetworkCtrl }

constructor TNetworkCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TNetworkItems.Create(Self);
  FLayoutMode := nlForce;
  FLinkWidth := 1;
  FLinkMaxWidth := 6;
  FLinkOpacity := 60;
  FNodeSize := 14;
  FDirty := True;
end;

destructor TNetworkCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TNetworkCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TNetworkCtrl.SetItems(AValue: TNetworkItems);
begin
  FItems.Assign(AValue);
end;

function TNetworkCtrl.AddItem(ASize: Double; const ACaption: string;
  AColor: TColor): TNetworkItem;
begin
  Result := FItems.Add;
  Result.Size := ASize;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TNetworkCtrl.SetLayoutMode(AValue: TNetworkLayout);
begin
  FLayoutMode := AValue;
  FDirty := True;
  Redraw;
end;

procedure TNetworkCtrl.SetLinkWidth(AValue: Integer);
begin
  FLinkWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TNetworkCtrl.SetLinkMaxWidth(AValue: Integer);
begin
  FLinkMaxWidth := EnsureRange(AValue, 1, 24);
  Redraw;
end;

procedure TNetworkCtrl.SetNodeSize(AValue: Integer);
begin
  FNodeSize := EnsureRange(AValue, 4, 60);
  Redraw;
end;

procedure TNetworkCtrl.SetShowArrows(AValue: Boolean);
begin
  FShowArrows := AValue;
  Redraw;
end;

procedure TNetworkCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TNetworkCtrl.LinksChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited LinksChanged;
end;

{ ---- analyse et disposition ---- }

procedure TNetworkCtrl.EnsureGraph;
var
  N, K, Its: Integer;
  L: TChartLink;
begin
  if not FDirty then Exit;
  N := FItems.Count;
  SetLength(FDeg, N);
  SetLength(FWDeg, N);
  for K := 0 to N - 1 do
  begin
    FDeg[K] := 0;
    FWDeg[K] := 0;
  end;
  FMaxW := 0;
  for K := 0 to Links.Count - 1 do
  begin
    L := Links[K];
    if not LinkValid(L) then Continue;
    Inc(FDeg[L.FromIndex]);
    Inc(FDeg[L.ToIndex]);
    FWDeg[L.FromIndex] := FWDeg[L.FromIndex] + L.Weight;
    FWDeg[L.ToIndex] := FWDeg[L.ToIndex] + L.Weight;
    FMaxW := Max(FMaxW, L.Weight);
  end;
  if (FLayoutMode = nlForce) and (N > 0) then
  begin
    Its := Min(300, 40000000 div Max(N * N, 1));
    ForceLayout(Max(Its, 20), True);
  end;
  FDirty := False;
  FStaticDirty := True;
end;

procedure TNetworkCtrl.ForceLayout(AIterations: Integer; AReset: Boolean);
var
  N, I, J, It, K: Integer;
  DX, DY, D, F, KK, T, T0, Len, MaxR, CX, CY, Sc: Double;
  DispX, DispY: TArray<Double>;
  L: TChartLink;
  A, R: Double;
begin
  N := FItems.Count;
  if N = 0 then Exit;
  if Length(FPX) <> N then AReset := True;
  if AReset then
  begin
    SetLength(FPX, N);
    SetLength(FPY, N);
    for I := 0 to N - 1 do
    begin
      A := 2 * Pi * I / N + 0.35 * Sin(I * 1.7);
      R := 0.55 + 0.25 * ((I * 7) mod 5) / 5;
      FPX[I] := R * Cos(A);
      FPY[I] := R * Sin(A);
    end;
    T0 := 0.25;
  end
  else
    T0 := 0.06;
  KK := 1.6 / Sqrt(N);
  SetLength(DispX, N);
  SetLength(DispY, N);
  for It := 0 to AIterations - 1 do
  begin
    T := T0 * (1 - It / AIterations) + 0.002;
    for I := 0 to N - 1 do
    begin
      DispX[I] := -FPX[I] * 0.8;
      DispY[I] := -FPY[I] * 0.8;
    end;
    for I := 0 to N - 2 do
      for J := I + 1 to N - 1 do
      begin
        DX := FPX[I] - FPX[J];
        DY := FPY[I] - FPY[J];
        D := Max(Sqrt(DX * DX + DY * DY), 0.001);
        F := KK * KK / D / D;
        DispX[I] := DispX[I] + DX * F;
        DispY[I] := DispY[I] + DY * F;
        DispX[J] := DispX[J] - DX * F;
        DispY[J] := DispY[J] - DY * F;
      end;
    for K := 0 to Links.Count - 1 do
    begin
      L := Links[K];
      if not LinkValid(L) then Continue;
      I := L.FromIndex;
      J := L.ToIndex;
      DX := FPX[I] - FPX[J];
      DY := FPY[I] - FPY[J];
      F := (0.5 + L.Weight / Max(FMaxW, 0.0001)) / KK;
      DispX[I] := DispX[I] - DX * F;
      DispY[I] := DispY[I] - DY * F;
      DispX[J] := DispX[J] + DX * F;
      DispY[J] := DispY[J] + DY * F;
    end;
    for I := 0 to N - 1 do
    begin
      Len := Sqrt(DispX[I] * DispX[I] + DispY[I] * DispY[I]);
      if Len > 0 then
      begin
        FPX[I] := FPX[I] + DispX[I] / Len * Min(Len, T);
        FPY[I] := FPY[I] + DispY[I] / Len * Min(Len, T);
      end;
    end;
  end;
  CX := 0;
  CY := 0;
  for I := 0 to N - 1 do
  begin
    CX := CX + FPX[I] / N;
    CY := CY + FPY[I] / N;
  end;
  MaxR := 0;
  for I := 0 to N - 1 do
  begin
    FPX[I] := FPX[I] - CX;
    FPY[I] := FPY[I] - CY;
    MaxR := Max(MaxR, Sqrt(FPX[I] * FPX[I] + FPY[I] * FPY[I]));
  end;
  if MaxR > 0.001 then
  begin
    Sc := 0.95 / MaxR;
    for I := 0 to N - 1 do
    begin
      FPX[I] := FPX[I] * Sc;
      FPY[I] := FPY[I] * Sc;
    end;
  end;
  SeparateFromLinks;
end;

{ ecarte les noeuds des liens qui ne leur sont pas incidents (un lien ne doit pas passer sous un noeud) ;
  poussee perpendiculaire au lien, bornee a 80 passes, puis recadrage dans le disque unite }
procedure TNetworkCtrl.SeparateFromLinks;
var
  N, I, K, A, B, Pass: Integer;
  Moved: Boolean;
  DX, DY, Len2, Len, T, NX, NY, D, DMin, Push, MaxR, Sc: Double;
  L: TChartLink;
begin
  N := FItems.Count;
  if (N < 3) or (Links.Count = 0) or (Length(FPX) <> N) then Exit;
  DMin := Max(0.045, 0.25 / Sqrt(N));
  Pass := 0;
  Moved := True;
  while Moved and (Pass < 80) do
  begin
    Inc(Pass);
    Moved := False;
    for K := 0 to Links.Count - 1 do
    begin
      L := Links[K];
      if not LinkValid(L) then Continue;
      A := L.FromIndex;
      B := L.ToIndex;
      if A = B then Continue;
      DX := FPX[B] - FPX[A];
      DY := FPY[B] - FPY[A];
      Len2 := DX * DX + DY * DY;
      if Len2 < 1E-9 then Continue;
      Len := Sqrt(Len2);
      for I := 0 to N - 1 do
      begin
        if (I = A) or (I = B) then Continue;
        T := ((FPX[I] - FPX[A]) * DX + (FPY[I] - FPY[A]) * DY) / Len2;
        if (T < 0) or (T > 1) then Continue;
        NX := FPX[I] - (FPX[A] + T * DX);
        NY := FPY[I] - (FPY[A] + T * DY);
        D := Sqrt(NX * NX + NY * NY);
        if D >= DMin then Continue;
        if D < 1E-6 then
        begin
          NX := -DY / Len;
          NY := DX / Len;
        end
        else
        begin
          NX := NX / D;
          NY := NY / D;
        end;
        Push := (DMin - D) * 0.6;
        FPX[I] := FPX[I] + NX * Push;
        FPY[I] := FPY[I] + NY * Push;
        FPX[A] := FPX[A] - NX * Push * 0.2 * (1 - T);
        FPY[A] := FPY[A] - NY * Push * 0.2 * (1 - T);
        FPX[B] := FPX[B] - NX * Push * 0.2 * T;
        FPY[B] := FPY[B] - NY * Push * 0.2 * T;
        Moved := True;
      end;
    end;
  end;
  MaxR := 0;
  for I := 0 to N - 1 do
    MaxR := Max(MaxR, Sqrt(FPX[I] * FPX[I] + FPY[I] * FPY[I]));
  if MaxR > 0.98 then
  begin
    Sc := 0.95 / MaxR;
    for I := 0 to N - 1 do
    begin
      FPX[I] := FPX[I] * Sc;
      FPY[I] := FPY[I] * Sc;
    end;
  end;
end;

procedure TNetworkCtrl.Relax(AIterations: Integer);
begin
  EnsureGraph;
  if (FLayoutMode = nlForce) and (FItems.Count > 0) then
  begin
    ForceLayout(Max(AIterations, 1), False);
    FStaticDirty := True;
    Redraw;
  end;
end;

procedure TNetworkCtrl.BeforeRender;
begin
  EnsureGraph;
end;

{ ---- geometrie ---- }

function TNetworkCtrl.LabelMargin: Integer;
begin
  Result := FNodeSize div 2 + 6;
  if ShowItemLabels then Inc(Result, 10);
end;

procedure TNetworkCtrl.NodeXY(AIndex: Integer; out AX, AY: Single);
var
  N: Integer;
  A: Double;
begin
  N := FItems.Count;
  if FLayoutMode = nlCircle then
  begin
    if AngleSpan >= 359.99 then A := AngleSpan * AIndex / Max(N, 1)
    else A := AngleSpan * AIndex / Max(N - 1, 1);
    A := ScreenAngle(A);
    AX := PolarX(A, FR * 0.92);
    AY := PolarY(A, FR * 0.92);
  end
  else
  begin
    AX := FCx + FPX[AIndex] * FR;
    AY := FCy + FPY[AIndex] * FR;
  end;
end;

function TNetworkCtrl.NodeRad(AIndex: Integer): Single;
begin
  Result := Min(FNodeSize / 2 * Sqrt(Max(FItems[AIndex].Size, 0.1)), 40);
end;

function TNetworkCtrl.LinkColor(AL: TChartLink): TColor;
begin
  if AL.Color <> clNone then
    Result := AL.Color
  else
    Result := Blend(FItems[AL.FromIndex].Color, FItems[AL.ToIndex].Color, 0.5);
end;

{ ---- dessin ---- }

procedure TNetworkCtrl.DrawLinkLine(ARenderer: TChartRenderer; const AStroke: TChartStroke;
  AL: TChartLink; AArrow: Boolean);
var
  X1, Y1, X2, Y2, Ux, Uy, Len, Tx, Ty, Sz: Single;
  Tri: array[0..2] of TPointF;
begin
  NodeXY(AL.FromIndex, X1, Y1);
  NodeXY(AL.ToIndex, X2, Y2);
  ARenderer.Line(X1, Y1, X2, Y2, AStroke);
  if not AArrow then Exit;
  Len := Sqrt(Sqr(X2 - X1) + Sqr(Y2 - Y1));
  if Len < 1 then Exit;
  Ux := (X2 - X1) / Len;
  Uy := (Y2 - Y1) / Len;
  Tx := X2 - Ux * NodeRad(AL.ToIndex);
  Ty := Y2 - Uy * NodeRad(AL.ToIndex);
  Sz := 6 + AStroke.Width;
  Tri[0] := PointF(Tx, Ty);
  Tri[1] := PointF(Tx - Ux * Sz - Uy * Sz / 2, Ty - Uy * Sz + Ux * Sz / 2);
  Tri[2] := PointF(Tx - Ux * Sz + Uy * Sz / 2, Ty - Uy * Sz - Ux * Sz / 2);
  ARenderer.Polygon(Tri, ChartFill(clGray), NoStroke);
end;

{ segment (X1,Y1)-(X2,Y2) coupe-t-il le rectangle [L,T,Rt,B] ? (Liang-Barsky) }
function SegmentHitsRect(AX1, AY1, AX2, AY2, AL, AT, ARt, AB: Single): Boolean;
var
  T0, T1, Dx, Dy: Single;

  function Clip(AP, AQ: Single): Boolean;
  var
    Rr: Single;
  begin
    Result := True;
    if AP = 0 then
      Result := AQ >= 0
    else
    begin
      Rr := AQ / AP;
      if AP < 0 then
      begin
        if Rr > T1 then Result := False
        else if Rr > T0 then T0 := Rr;
      end
      else
      begin
        if Rr < T0 then Result := False
        else if Rr < T1 then T1 := Rr;
      end;
    end;
  end;

begin
  T0 := 0;
  T1 := 1;
  Dx := AX2 - AX1;
  Dy := AY2 - AY1;
  Result := Clip(-Dx, AX1 - AL) and Clip(Dx, ARt - AX1) and Clip(-Dy, AY1 - AT) and Clip(Dy, AB - AY1);
end;

{ pour chaque noeud, choisit parmi 8 positions celle qui recouvre le moins de liens, de noeuds et
  de libelles deja poses (placement glouton, noeuds les plus connectes d'abord) }
procedure TNetworkCtrl.PlaceLabels(ARenderer: TChartRenderer);
type
  TBox = record L, T, R, B: Single; end;
var
  N, I, J, K, C, Best, Cand, Order: Integer;
  TW, TH: Integer;
  Score, BestScore, X1, Y1, X2, Y2: Single;
  Bx: TBox;
  Placed: TArray<TBox>;
  Idx: TArray<Integer>;
  Tmp: Integer;
  L: TChartLink;
  Txt: string;
  Cx, Cy: TArray<Single>;
  Rd: TArray<Single>;

  function Candidate(AX, AY, ARad: Single; AW, AH, ACand: Integer): TBox;
  begin
    case ACand of
      0: begin Result.L := AX - AW / 2; Result.T := AY + ARad + 2; end;                 // dessous
      1: begin Result.L := AX - AW / 2; Result.T := AY - ARad - 2 - AH; end;            // dessus
      2: begin Result.L := AX + ARad + 3; Result.T := AY - AH / 2; end;                 // droite
      3: begin Result.L := AX - ARad - 3 - AW; Result.T := AY - AH / 2; end;            // gauche
      4: begin Result.L := AX + ARad * 0.7 + 2; Result.T := AY + ARad * 0.7 + 1; end;   // bas droite
      5: begin Result.L := AX - ARad * 0.7 - 2 - AW; Result.T := AY + ARad * 0.7 + 1; end;
      6: begin Result.L := AX + ARad * 0.7 + 2; Result.T := AY - ARad * 0.7 - 1 - AH; end;
    else
      begin Result.L := AX - ARad * 0.7 - 2 - AW; Result.T := AY - ARad * 0.7 - 1 - AH; end;
    end;
    Result.R := Result.L + AW;
    Result.B := Result.T + AH;
  end;

begin
  N := FItems.Count;
  if N = 0 then Exit;
  TH := ARenderer.TextHeight('0', Font);
  SetLength(Cx, N);
  SetLength(Cy, N);
  SetLength(Rd, N);
  SetLength(Idx, N);
  for I := 0 to N - 1 do
  begin
    NodeXY(I, Cx[I], Cy[I]);
    Rd[I] := NodeRad(I);
    Idx[I] := I;
  end;
  { les noeuds les plus connectes choisissent en premier }
  for I := 1 to N - 1 do
  begin
    Tmp := Idx[I];
    J := I - 1;
    while (J >= 0) and (FDeg[Idx[J]] < FDeg[Tmp]) do
    begin
      Idx[J + 1] := Idx[J];
      Dec(J);
    end;
    Idx[J + 1] := Tmp;
  end;
  SetLength(Placed, 0);
  for Order := 0 to N - 1 do
  begin
    I := Idx[Order];
    if not FItems[I].Visible then Continue;
    Txt := FItems[I].DisplayName;
    if Txt = '' then Continue;
    TW := ARenderer.TextWidth(Txt, Font);
    Best := 0;
    BestScore := 1E30;
    for Cand := 0 to 7 do
    begin
      Bx := Candidate(Cx[I], Cy[I], Rd[I], TW, TH, Cand);
      Score := Cand * 0.4;                         { prefere le dessous, puis le dessus }
      if (Bx.L < AreaLeft + 2) or (Bx.R > AreaRight - 2) or (Bx.T < FTitleH + 2) or
         (Bx.B > ClientHeight - 2) then
        Score := Score + 20;
      for K := 0 to Links.Count - 1 do
      begin
        L := Links[K];
        if not LinkValid(L) then Continue;
        X1 := Cx[L.FromIndex];
        Y1 := Cy[L.FromIndex];
        X2 := Cx[L.ToIndex];
        Y2 := Cy[L.ToIndex];
        if SegmentHitsRect(X1, Y1, X2, Y2, Bx.L - 1, Bx.T - 1, Bx.R + 1, Bx.B + 1) then
          Score := Score + 3;
      end;
      for J := 0 to N - 1 do
        if (J <> I) and FItems[J].Visible then
          if (Cx[J] + Rd[J] > Bx.L) and (Cx[J] - Rd[J] < Bx.R) and
             (Cy[J] + Rd[J] > Bx.T) and (Cy[J] - Rd[J] < Bx.B) then
            Score := Score + 6;
      for C := 0 to High(Placed) do
        if (Placed[C].R > Bx.L - 2) and (Placed[C].L < Bx.R + 2) and
           (Placed[C].B > Bx.T - 1) and (Placed[C].T < Bx.B + 1) then
          Score := Score + 8;
      if Score < BestScore then
      begin
        BestScore := Score;
        Best := Cand;
      end;
    end;
    Bx := Candidate(Cx[I], Cy[I], Rd[I], TW, TH, Best);
    SetLength(Placed, Length(Placed) + 1);
    Placed[High(Placed)] := Bx;
    ARenderer.LabelText(Bx.L, Bx.T, Txt, Font, Font.Color);
  end;
end;

procedure TNetworkCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, I: Integer;
  L: TChartLink;
  W, X, Y, NR: Single;
begin
  { pas de disque ni de cercle exterieur : fond rectangulaire de la zone de trace }
  ARenderer.Rectangle(AreaLeft, FTitleH, AreaRight - AreaLeft, ClientHeight - FTitleH, BackFill, NoStroke);
  for K := 0 to Links.Count - 1 do
  begin
    L := Links[K];
    if not LinkValid(L) then Continue;
    W := FLinkWidth + (FLinkMaxWidth - FLinkWidth) * L.Weight / Max(FMaxW, 0.0001);
    DrawLinkLine(ARenderer, ChartStroke(LinkColor(L), W, Round(FLinkOpacity * 2.55)), L, FShowArrows);
  end;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    NodeXY(I, X, Y);
    NR := NodeRad(I);
    ARenderer.Ellipse(X, Y, NR, NR, ChartFill(FItems[I].Color), ChartStroke(Color, 1.5));
    GlowDot(ARenderer, X, Y, NR);
  end;
  if ShowItemLabels then PlaceLabels(ARenderer);
end;

procedure TNetworkCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, K, Idx: Integer;
  L: TChartLink;
  X, Y, NR: Single;
  St: TChartStroke;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or (Length(FDeg) <> FItems.Count) then Continue;
    St := ChartStroke(ColorSelection, 2.5);
    for K := 0 to Links.Count - 1 do
    begin
      L := Links[K];
      if LinkValid(L) and ((L.FromIndex = Idx) or (L.ToIndex = Idx)) then
        DrawLinkLine(ARenderer, St, L, False);
    end;
    NodeXY(Idx, X, Y);
    NR := NodeRad(Idx) + 2;
    ARenderer.Ellipse(X, Y, NR, NR, NoFill, St);
  end;
end;

{ ---- survol ---- }

function TNetworkCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  PX, PY: Single;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureGraph;
  for I := FItems.Count - 1 downto 0 do
  begin
    if not FItems[I].Visible then Continue;
    NodeXY(I, PX, PY);
    if Sqr(AX - PX) + Sqr(AY - PY) <= Sqr(NodeRad(I) + 3) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TNetworkCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName;
  if AIdx < Length(FDeg) then
    Result := Result + ' : ' + FormatValue(FWDeg[AIdx]) + ' (' + IntToStr(FDeg[AIdx]) + ' links)';
end;

end.
