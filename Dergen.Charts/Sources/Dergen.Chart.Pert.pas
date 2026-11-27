{******************************************************************************
 * Dergen.Chart.Pert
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
unit Dergen.Chart.Pert;

{ TPertCtrl - reseau de taches PERT / chemin critique (Delphi 10.2)
  base sur Dergen.Chart.Struct / TGraphChart
  Items : taches (Duration) ; Links : precedences (AddLink(APredecesseur, ASuivante))
  Calcul automatique : debut au plus tot (ES), fin au plus tot (EF), debut au plus tard (LS),
  fin au plus tard (LF), marge (LS - ES) ; chemin critique = taches de marge nulle
  Boite : ES | duree | EF  /  nom  /  LS | marge | LF (le detail disparait si la boite est trop petite)
  Disposition par niveaux (plus long chemin) ; une precedence qui saute un niveau traverse les niveaux
  intermediaires en ligne droite coudee
  Un cycle de precedences est ignore : les taches concernees ne sont pas tracees (HasCycle)
  HighlightCritical : taches et fleches critiques tracees avec CriticalColor (clNone = rouge)
  RangeFormat / RangeUnit : format des durees et dates
  Orientation : coHorizontal par defaut (de gauche a droite) ou coVertical (de haut en bas)
  Survol : Idx = tache, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TPertItem = class(TChartItem)
  private
    FDuration: Double;
    procedure SetDuration(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Duration: Double read FDuration write SetDuration;
  end;

  TPertItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TPertItem;
    procedure SetItem(AIndex: Integer; AValue: TPertItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TPertItem;
    property Items[Index: Integer]: TPertItem read GetItem write SetItem; default;
  end;

  TPertCtrl = class(TGraphChart)
  private
    FItems: TPertItems;
    FOrientation: TChartOrientation;
    FBoxWidth, FBoxHeight: Integer;
    FHighlight: Boolean;
    FCriticalColor: TColor;
    FDirty, FCycle: Boolean;
    FPlot: TRectF;
    FLayer, FPos: TArray<Integer>;
    FUsed: TArray<Boolean>;
    FES, FEF, FLS, FLF: TArray<Double>;
    FLayerNodes: TArray<TArray<Integer>>;
    FCU, FCV: TArray<Single>;        // centre virtuel (u = sens du flux, v = travers)
    FUSpan, FVSpan: Single;
    FBoxW, FBoxH: Single;
    FProject: Double;
    procedure SetItems(AValue: TPertItems);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetBoxWidth(AValue: Integer);
    procedure SetBoxHeight(AValue: Integer);
    procedure SetHighlight(AValue: Boolean);
    procedure SetCriticalColor(AValue: TColor);
    procedure Analyze;
    procedure Place;
    procedure EnsureGraph;
    function Pt(AU, AValue: Single): TPointF;
    function Center(AIndex: Integer): TPointF;
    function NodeUsed(AIndex: Integer): Boolean;
    function CritColor: TColor;
    function LinkCritical(AK: Integer): Boolean;
    procedure DrawNode(ARenderer: TChartRenderer; AIndex: Integer);
    procedure DrawEdge(ARenderer: TChartRenderer; AK: Integer);
  protected
    function ItemsCollection: TCollection; override;
    procedure DoLayout; override;
    procedure ItemsChanged; override;
    procedure LinksChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string; ADuration: Double; AColor: TColor = clNone): TPertItem;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    { duree totale du projet (fin au plus tot de la derniere tache) }
    function ProjectDuration: Double;
    { marge de la tache ; 0 = critique }
    function Slack(AIndex: Integer): Double;
    function IsCritical(AIndex: Integer): Boolean;
    function HasCycle: Boolean;
  published
    property Items: TPertItems read FItems write SetItems;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
    property BoxWidth: Integer read FBoxWidth write SetBoxWidth default 120;
    property BoxHeight: Integer read FBoxHeight write SetBoxHeight default 62;
    property HighlightCritical: Boolean read FHighlight write SetHighlight default True;
    property CriticalColor: TColor read FCriticalColor write SetCriticalColor default clNone;
    property RangeFormat;
    property RangeUnit;
  end;

implementation

const
  Eps = 1E-9;

{ TPertItem }

constructor TPertItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FDuration := 1;
end;

procedure TPertItem.Assign(ASource: TPersistent);
begin
  if ASource is TPertItem then
    FDuration := TPertItem(ASource).FDuration;
  inherited Assign(ASource);
end;

procedure TPertItem.ClearData;
begin
  FDuration := 0;
  Changed(False);
end;

function TPertItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TPertItem.SetDuration(const AValue: Double);
begin
  FDuration := AValue;
  Changed(False);
end;

{ TPertItems }

constructor TPertItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TPertItem);
end;

function TPertItems.Add: TPertItem;
begin
  Result := TPertItem(inherited Add);
end;

function TPertItems.GetItem(AIndex: Integer): TPertItem;
begin
  Result := TPertItem(inherited GetItem(AIndex));
end;

procedure TPertItems.SetItem(AIndex: Integer; AValue: TPertItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TPertCtrl }

constructor TPertCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TPertItems.Create(Self);
  FOrientation := coHorizontal;
  FBoxWidth := 120;
  FBoxHeight := 62;
  FHighlight := True;
  FCriticalColor := clNone;
  FDirty := True;
  Width := 480;
  Height := 260;
end;

destructor TPertCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TPertCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TPertCtrl.SetItems(AValue: TPertItems);
begin
  FItems.Assign(AValue);
end;

function TPertCtrl.AddItem(const ACaption: string; ADuration: Double; AColor: TColor): TPertItem;
begin
  Result := FItems.Add;
  Result.Duration := ADuration;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TPertCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FDirty := True;
  Redraw;
end;

procedure TPertCtrl.SetBoxWidth(AValue: Integer);
begin
  FBoxWidth := EnsureRange(AValue, 60, 400);
  FDirty := True;
  Redraw;
end;

procedure TPertCtrl.SetBoxHeight(AValue: Integer);
begin
  FBoxHeight := EnsureRange(AValue, 30, 200);
  FDirty := True;
  Redraw;
end;

procedure TPertCtrl.SetHighlight(AValue: Boolean);
begin
  FHighlight := AValue;
  Redraw;
end;

procedure TPertCtrl.SetCriticalColor(AValue: TColor);
begin
  FCriticalColor := AValue;
  Redraw;
end;

procedure TPertCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TPertCtrl.LinksChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited LinksChanged;
end;

procedure TPertCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 10;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  FDirty := True;
end;

{ ---- calcul : niveaux, ES/EF/LS/LF ---- }

procedure TPertCtrl.Analyze;
var
  N, NL, I, J, K, U, V, L, MaxL, Cnt: Integer;
  InDeg: TArray<Integer>;
  Order: TList<Integer>;
  Key: TArray<Double>;
  Tmp: Integer;
  TmpK: Double;

  function Dur(AIndex: Integer): Double;
  begin
    Result := Max(FItems[AIndex].Duration, 0);
  end;

  function Bary(ANode: Integer): Double;
  var
    Q, C2: Integer;
    S: Double;
  begin
    S := 0;
    C2 := 0;
    for Q := 0 to NL - 1 do
      if FUsed[Q] and (Links[Q].ToIndex = ANode) then
      begin
        S := S + FPos[Links[Q].FromIndex];
        Inc(C2);
      end;
    if C2 = 0 then Result := FPos[ANode] else Result := S / C2;
  end;

begin
  N := FItems.Count;
  NL := Links.Count;
  SetLength(FLayer, N);
  SetLength(FPos, N);
  SetLength(FUsed, NL);
  SetLength(FES, N);
  SetLength(FEF, N);
  SetLength(FLS, N);
  SetLength(FLF, N);
  SetLength(InDeg, N);
  FCycle := False;
  FProject := 0;
  for I := 0 to N - 1 do
  begin
    FLayer[I] := -1;
    FPos[I] := 0;
    FES[I] := 0;
    FEF[I] := 0;
    FLS[I] := 0;
    FLF[I] := 0;
    InDeg[I] := 0;
  end;
  for K := 0 to NL - 1 do
  begin
    FUsed[K] := LinkValid(Links[K]) and Links[K].Visible and
      (Links[K].FromIndex <> Links[K].ToIndex) and
      FItems[Links[K].FromIndex].Visible and FItems[Links[K].ToIndex].Visible;
    if FUsed[K] then Inc(InDeg[Links[K].ToIndex]);
  end;
  Order := TList<Integer>.Create;
  try
    for I := 0 to N - 1 do
      if FItems[I].Visible and (InDeg[I] = 0) then
      begin
        FLayer[I] := 0;
        Order.Add(I);
      end;
    J := 0;
    while J < Order.Count do
    begin
      U := Order[J];
      Inc(J);
      FEF[U] := FES[U] + Dur(U);
      for K := 0 to NL - 1 do
        if FUsed[K] and (Links[K].FromIndex = U) then
        begin
          V := Links[K].ToIndex;
          FLayer[V] := Max(FLayer[V], FLayer[U] + 1);
          FES[V] := Max(FES[V], FEF[U]);
          Dec(InDeg[V]);
          if InDeg[V] = 0 then Order.Add(V);
        end;
    end;
    for I := 0 to N - 1 do
      if FItems[I].Visible and (FLayer[I] < 0) then FCycle := True;
    for K := 0 to NL - 1 do
      if FUsed[K] and ((FLayer[Links[K].FromIndex] < 0) or (FLayer[Links[K].ToIndex] < 0)) then
        FUsed[K] := False;
    for J := 0 to Order.Count - 1 do
      FProject := Max(FProject, FEF[Order[J]]);
    { passe arriere }
    for J := Order.Count - 1 downto 0 do
    begin
      U := Order[J];
      FLF[U] := FProject;
      for K := 0 to NL - 1 do
        if FUsed[K] and (Links[K].FromIndex = U) then
          FLF[U] := Min(FLF[U], FLS[Links[K].ToIndex]);
      FLS[U] := FLF[U] - Dur(U);
    end;
    { noeuds par niveau, puis ordre par barycentre des predecesseurs }
    MaxL := -1;
    for J := 0 to Order.Count - 1 do
      MaxL := Max(MaxL, FLayer[Order[J]]);
    SetLength(FLayerNodes, MaxL + 1);
    for L := 0 to MaxL do
      FLayerNodes[L] := nil;
    for I := 0 to N - 1 do
      if FLayer[I] >= 0 then
      begin
        L := FLayer[I];
        SetLength(FLayerNodes[L], Length(FLayerNodes[L]) + 1);
        FLayerNodes[L][High(FLayerNodes[L])] := I;
        FPos[I] := High(FLayerNodes[L]);
      end;
  finally
    Order.Free;
  end;
  { deux balayages avant (barycentre des predecesseurs) pour limiter les croisements }
  SetLength(Key, N);
  for K := 1 to 2 do
    for L := 1 to MaxL do
    begin
      Cnt := Length(FLayerNodes[L]);
      for I := 0 to Cnt - 1 do
        Key[FLayerNodes[L][I]] := Bary(FLayerNodes[L][I]);
      for I := 1 to Cnt - 1 do
      begin
        Tmp := FLayerNodes[L][I];
        TmpK := Key[Tmp];
        J := I - 1;
        while (J >= 0) and (Key[FLayerNodes[L][J]] > TmpK) do
        begin
          FLayerNodes[L][J + 1] := FLayerNodes[L][J];
          Dec(J);
        end;
        FLayerNodes[L][J + 1] := Tmp;
      end;
      for I := 0 to Cnt - 1 do
        FPos[FLayerNodes[L][I]] := I;
    end;
end;

procedure TPertCtrl.Place;
var
  N, L, I, MaxCnt, Cnt, NLv: Integer;
  Slot, Mid, VTot: Single;
begin
  N := FItems.Count;
  NLv := Length(FLayerNodes);
  SetLength(FCU, N);
  SetLength(FCV, N);
  if NLv = 0 then Exit;
  if FOrientation = coVertical then
  begin
    FUSpan := FPlot.Height;
    VTot := FPlot.Width;
  end
  else
  begin
    FUSpan := FPlot.Width;
    VTot := FPlot.Height;
  end;
  FVSpan := Max(VTot, 20);
  MaxCnt := 1;
  for L := 0 to NLv - 1 do
    MaxCnt := Max(MaxCnt, Length(FLayerNodes[L]));
  Slot := FVSpan / MaxCnt;
  Mid := FVSpan / 2;
  if FOrientation = coVertical then
  begin
    FBoxW := Max(Min(Double(FBoxWidth), Double(Slot - 10)), 30.0);
    FBoxH := Max(Min(Double(FBoxHeight), Double(FUSpan / NLv * 0.7)), 20.0);
  end
  else
  begin
    FBoxH := Max(Min(Double(FBoxHeight), Double(Slot - 8)), 20.0);
    FBoxW := Max(Min(Double(FBoxWidth), Double(FUSpan / NLv * 0.72)), 30.0);
  end;
  for L := 0 to NLv - 1 do
  begin
    Cnt := Length(FLayerNodes[L]);
    for I := 0 to Cnt - 1 do
    begin
      FCU[FLayerNodes[L][I]] := (L + 0.5) / NLv * FUSpan;
      FCV[FLayerNodes[L][I]] := Mid + (I - (Cnt - 1) / 2) * Slot;
    end;
  end;
end;

procedure TPertCtrl.EnsureGraph;
begin
  if not FDirty and (Length(FCU) = FItems.Count) then Exit;
  FDirty := False;
  Analyze;
  Place;
end;

function TPertCtrl.Pt(AU, AValue: Single): TPointF;
begin
  if FOrientation = coVertical then
    Result := PointF(FPlot.Left + AValue, FPlot.Top + AU)
  else
    Result := PointF(FPlot.Left + AU, FPlot.Top + AValue);
end;

function TPertCtrl.Center(AIndex: Integer): TPointF;
begin
  Result := Pt(FCU[AIndex], FCV[AIndex]);
end;

function TPertCtrl.NodeUsed(AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(FCU)) and FItems[AIndex].Visible and (FLayer[AIndex] >= 0);
end;

function TPertCtrl.CritColor: TColor;
begin
  if FCriticalColor <> clNone then Result := FCriticalColor else Result := $2F3FD4;
end;

function TPertCtrl.IsCritical(AIndex: Integer): Boolean;
begin
  EnsureGraph;
  Result := (AIndex >= 0) and (AIndex < FItems.Count) and (FLayer[AIndex] >= 0) and
    (Abs(FLS[AIndex] - FES[AIndex]) < Eps);
end;

function TPertCtrl.Slack(AIndex: Integer): Double;
begin
  EnsureGraph;
  if (AIndex >= 0) and (AIndex < FItems.Count) and (FLayer[AIndex] >= 0) then
    Result := FLS[AIndex] - FES[AIndex]
  else
    Result := 0;
end;

function TPertCtrl.ProjectDuration: Double;
begin
  EnsureGraph;
  Result := FProject;
end;

function TPertCtrl.HasCycle: Boolean;
begin
  EnsureGraph;
  Result := FCycle;
end;

{ fleche critique : les deux taches sont critiques et la seconde commence des la fin de la premiere }
function TPertCtrl.LinkCritical(AK: Integer): Boolean;
var
  S, T: Integer;
begin
  S := Links[AK].FromIndex;
  T := Links[AK].ToIndex;
  Result := FHighlight and IsCritical(S) and IsCritical(T) and (Abs(FEF[S] - FES[T]) < Eps);
end;

{ ---- dessin ---- }

procedure TPertCtrl.DrawEdge(ARenderer: TChartRenderer; AK: Integer);
var
  S, T: Integer;
  HU, MidU, Pitch: Single;
  P: array[0..3] of TPointF;
  Col: TColor;
  W: Single;
begin
  S := Links[AK].FromIndex;
  T := Links[AK].ToIndex;
  if FOrientation = coVertical then HU := FBoxH / 2 else HU := FBoxW / 2;
  Pitch := FUSpan / Max(Length(FLayerNodes), 1);
  MidU := FCU[T] - HU - (Pitch - 2 * HU) / 2;
  P[0] := Pt(FCU[S] + HU, FCV[S]);
  P[1] := Pt(MidU, FCV[S]);
  P[2] := Pt(MidU, FCV[T]);
  P[3] := Pt(FCU[T] - HU, FCV[T]);
  if LinkCritical(AK) then
  begin
    Col := CritColor;
    W := 2.5;
  end
  else
  begin
    Col := ChartBlend(ColorBorder, clBlack, 0.35);
    W := 1.5;
  end;
  ARenderer.Polyline(P, ChartStroke(Col, W));
  ArrowHead(ARenderer, P[3].X, P[3].Y, P[3].X - P[2].X, P[3].Y - P[2].Y, 9, Col);
end;

procedure TPertCtrl.DrawNode(ARenderer: TChartRenderer; AIndex: Integer);
var
  C: TPointF;
  L, T, W, H, RH, Y1, Y2, SW: Single;
  Col, Edge: TColor;
  Crit, Detail: Boolean;
  TH, K, MaxLines: Integer;
  Lines: TArray<string>;
  Y0: Single;
  LineCol: TColor;

  procedure Cell(AX, AY, AW: Single; const AText: string);
  begin
    ARenderer.Text(AX + AW / 2 - ARenderer.TextWidth(AText, Font) / 2, AY + (RH - TH) / 2, AText, Font, Font.Color);
  end;

begin
  C := Center(AIndex);
  W := FBoxW;
  H := FBoxH;
  L := C.X - W / 2;
  T := C.Y - H / 2;
  Col := FItems[AIndex].Color;
  Crit := FHighlight and IsCritical(AIndex);
  if Crit then Edge := CritColor else Edge := ChartBlend(Col, clBlack, 0.35);
  if Crit then SW := 2.5 else SW := 1.2;
  ARenderer.RoundRect(L, T, W, H, 4, ChartFill(ChartBlend(Col, clWhite, 0.78)), ChartStroke(Edge, SW));
  TH := ARenderer.TextHeight('Ag', Font);
  RH := TH + 4;
  Detail := (H >= 3 * RH) and (W >= 3 * ARenderer.TextWidth('8888', Font));
  LineCol := ChartBlend(Edge, clWhite, 0.4);
  if Detail then
  begin
    Y1 := T + RH;
    Y2 := T + H - RH;
    ARenderer.Line(L, Y1, L + W, Y1, ChartStroke(LineCol, 1));
    ARenderer.Line(L, Y2, L + W, Y2, ChartStroke(LineCol, 1));
    ARenderer.Line(L + W / 3, T, L + W / 3, Y1, ChartStroke(LineCol, 1));
    ARenderer.Line(L + 2 * W / 3, T, L + 2 * W / 3, Y1, ChartStroke(LineCol, 1));
    ARenderer.Line(L + W / 3, Y2, L + W / 3, T + H, ChartStroke(LineCol, 1));
    ARenderer.Line(L + 2 * W / 3, Y2, L + 2 * W / 3, T + H, ChartStroke(LineCol, 1));
    Cell(L, T, W / 3, FormatValue(FES[AIndex]));
    Cell(L + W / 3, T, W / 3, FormatValue(FItems[AIndex].Duration));
    Cell(L + 2 * W / 3, T, W / 3, FormatValue(FEF[AIndex]));
    Cell(L, Y2, W / 3, FormatValue(FLS[AIndex]));
    Cell(L + W / 3, Y2, W / 3, FormatValue(FLS[AIndex] - FES[AIndex]));
    Cell(L + 2 * W / 3, Y2, W / 3, FormatValue(FLF[AIndex]));
    MaxLines := Max(Trunc((Y2 - Y1 - 2) / TH), 1);
    Y0 := (Y1 + Y2) / 2;
  end
  else
  begin
    MaxLines := Max(Trunc((H - 4) / TH), 1);
    Y0 := T + H / 2;
  end;
  Lines := SplitLines(ARenderer, FItems[AIndex].DisplayName, Max(W - 10, 12), Min(MaxLines, 2));
  Y0 := Y0 - Length(Lines) * TH / 2;
  for K := 0 to High(Lines) do
    ARenderer.Text(C.X - ARenderer.TextWidth(Lines[K], Font) / 2, Y0 + K * TH, Lines[K], Font, Font.Color);
end;

procedure TPertCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, K: Integer;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  EnsureGraph;
  { fleches non critiques d'abord, critiques par-dessus }
  for K := 0 to Links.Count - 1 do
    if FUsed[K] and not LinkCritical(K) then DrawEdge(ARenderer, K);
  for K := 0 to Links.Count - 1 do
    if FUsed[K] and LinkCritical(K) then DrawEdge(ARenderer, K);
  for I := 0 to FItems.Count - 1 do
    if NodeUsed(I) then DrawNode(ARenderer, I);
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

procedure TPertCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  C: TPointF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or not NodeUsed(Idx) then Continue;
    C := Center(Idx);
    ARenderer.Rectangle(C.X - FBoxW / 2 - 2, C.Y - FBoxH / 2 - 2, FBoxW + 4, FBoxH + 4, NoFill,
      ChartStroke(ColorSelection, 2.5, 255, cdDash));
  end;
end;

{ ---- survol ---- }

function TPertCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  C: TPointF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureGraph;
  for I := FItems.Count - 1 downto 0 do
  begin
    if not NodeUsed(I) then Continue;
    C := Center(I);
    if (Abs(AX - C.X) <= FBoxW / 2) and (Abs(AY - C.Y) <= FBoxH / 2) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TPertCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName;
  if not NodeUsed(AIdx) then Exit;
  Result := Result + ' : duree ' + FormatValue(FItems[AIdx].Duration) +
    ', ES ' + FormatValue(FES[AIdx]) + ', EF ' + FormatValue(FEF[AIdx]) +
    ', LS ' + FormatValue(FLS[AIdx]) + ', LF ' + FormatValue(FLF[AIdx]) +
    ', marge ' + FormatValue(FLS[AIdx] - FES[AIdx]);
  if IsCritical(AIdx) then Result := Result + ' (critique)';
end;

function TPertCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
