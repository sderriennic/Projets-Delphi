{******************************************************************************
 * Dergen.Chart.Flowchart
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
unit Dergen.Chart.Flowchart;

{ TFlowchartCtrl - diagramme de processus / organigramme de decision (Delphi 10.2)
  base sur Dergen.Chart.Struct / TGraphChart
  Items : etapes (Kind : fkTerminator debut/fin, fkProcess action, fkDecision test, fkData entree/sortie)
  Links : fleches entre etapes (AddLink(AFrom, ATo, 1, 'Oui')) ; Caption = etiquette de la fleche
  Disposition automatique par niveaux : chaque etape est placee un niveau apres ses predecesseurs ;
  une fleche de retour (boucle) ou qui saute un niveau contourne les boites par un couloir lateral.
  Orientation : coVertical (de haut en bas) ou coHorizontal (de gauche a droite)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TFlowchartKind = (fkProcess, fkTerminator, fkDecision, fkData);

  TFlowchartItem = class(TChartItem)
  private
    FKind: TFlowchartKind;
    procedure SetKind(AValue: TFlowchartKind);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property Kind: TFlowchartKind read FKind write SetKind default fkProcess;
  end;

  TFlowchartItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TFlowchartItem;
    procedure SetItem(AIndex: Integer; AValue: TFlowchartItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TFlowchartItem;
    property Items[Index: Integer]: TFlowchartItem read GetItem write SetItem; default;
  end;

  TFlowchartCtrl = class(TGraphChart)
  private
    FItems: TFlowchartItems;
    FOrientation: TChartOrientation;
    FBoxWidth, FBoxHeight, FFillOpacity: Integer;
    FDirty: Boolean;
    FPlot: TRectF;
    FLayer, FPos, FLane: TArray<Integer>;
    FUsed, FBack: TArray<Boolean>;
    FLayerNodes: TArray<TArray<Integer>>;
    FCU, FCV: TArray<Single>;        // centre virtuel (u = sens du flux, v = travers)
    FUSpan, FVSpan: Single;
    FBoxW, FBoxH: Single;
    procedure SetItems(AValue: TFlowchartItems);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetBoxWidth(AValue: Integer);
    procedure SetBoxHeight(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure Analyze;
    procedure EnsureGraph;
    function Pt(AU, AValue: Single): TPointF;
    function Center(AIndex: Integer): TPointF;
    function NodeUsed(AIndex: Integer): Boolean;
    function EdgePath(AK: Integer): TArray<TPointF>;
    function EdgeColor(AL: TChartLink): TColor;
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
    function AddItem(AKind: TFlowchartKind; const ACaption: string;
      AColor: TColor = clNone): TFlowchartItem;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    { nombre de niveaux calcules (apres un premier rendu) }
    function LevelCount: Integer;
  published
    property Items: TFlowchartItems read FItems write SetItems;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property BoxWidth: Integer read FBoxWidth write SetBoxWidth default 130;
    property BoxHeight: Integer read FBoxHeight write SetBoxHeight default 48;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 95;
  end;

implementation

const
  KindNames: array[TFlowchartKind] of string = ('Action', 'Debut / fin', 'Decision', 'Donnees');

{ TFlowchartItem }

constructor TFlowchartItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FKind := fkProcess;
end;

procedure TFlowchartItem.Assign(ASource: TPersistent);
begin
  if ASource is TFlowchartItem then
    FKind := TFlowchartItem(ASource).FKind;
  inherited Assign(ASource);
end;

procedure TFlowchartItem.SetKind(AValue: TFlowchartKind);
begin
  FKind := AValue;
  Changed(False);
end;

{ TFlowchartItems }

constructor TFlowchartItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TFlowchartItem);
end;

function TFlowchartItems.Add: TFlowchartItem;
begin
  Result := TFlowchartItem(inherited Add);
end;

function TFlowchartItems.GetItem(AIndex: Integer): TFlowchartItem;
begin
  Result := TFlowchartItem(inherited GetItem(AIndex));
end;

procedure TFlowchartItems.SetItem(AIndex: Integer; AValue: TFlowchartItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TFlowchartCtrl }

constructor TFlowchartCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TFlowchartItems.Create(Self);
  FOrientation := coVertical;
  FBoxWidth := 130;
  FBoxHeight := 48;
  FFillOpacity := 95;
  FDirty := True;
end;

destructor TFlowchartCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TFlowchartCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TFlowchartCtrl.SetItems(AValue: TFlowchartItems);
begin
  FItems.Assign(AValue);
end;

function TFlowchartCtrl.AddItem(AKind: TFlowchartKind; const ACaption: string;
  AColor: TColor): TFlowchartItem;
begin
  Result := FItems.Add;
  Result.Kind := AKind;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TFlowchartCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FDirty := True;
  Redraw;
end;

procedure TFlowchartCtrl.SetBoxWidth(AValue: Integer);
begin
  FBoxWidth := EnsureRange(AValue, 40, 400);
  FDirty := True;
  Redraw;
end;

procedure TFlowchartCtrl.SetBoxHeight(AValue: Integer);
begin
  FBoxHeight := EnsureRange(AValue, 24, 200);
  FDirty := True;
  Redraw;
end;

procedure TFlowchartCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TFlowchartCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TFlowchartCtrl.LinksChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited LinksChanged;
end;

procedure TFlowchartCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 10;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  FDirty := True;
end;

{ ---- analyse : niveaux, ordre, couloirs ---- }

procedure TFlowchartCtrl.Analyze;
var
  N, NL, K, U, V, L, I, J, Pass, MaxL, LaneCount: Integer;
  State: TArray<Integer>;
  Post: TList<Integer>;
  Outs: TArray<TArray<Integer>>;
  HasIn: TArray<Boolean>;
  Key: TArray<Double>;
  Tmp: Integer;
  TmpK: Double;

  procedure Visit(AA: Integer);
  var
    Q, B: Integer;
  begin
    State[AA] := 1;
    for Q := 0 to High(Outs[AA]) do
    begin
      B := Links[Outs[AA][Q]].ToIndex;
      if State[B] = 1 then
        FBack[Outs[AA][Q]] := True
      else if State[B] = 0 then
        Visit(B);
    end;
    State[AA] := 2;
    Post.Add(AA);
  end;

  function Bary(ANode: Integer): Double;
  var
    Q, Cnt: Integer;
    S: Double;
  begin
    S := 0;
    Cnt := 0;
    for Q := 0 to Links.Count - 1 do
      if FUsed[Q] and not FBack[Q] and (Links[Q].ToIndex = ANode) and
        (FLayer[Links[Q].FromIndex] < FLayer[ANode]) then
      begin
        S := S + FPos[Links[Q].FromIndex];
        Inc(Cnt);
      end;
    if Cnt = 0 then Result := FPos[ANode] else Result := S / Cnt;
  end;

begin
  N := FItems.Count;
  NL := Links.Count;
  SetLength(FLayer, N);
  SetLength(FPos, N);
  SetLength(FUsed, NL);
  SetLength(FBack, NL);
  SetLength(FLane, NL);
  SetLength(State, N);
  SetLength(Outs, N);
  SetLength(HasIn, N);
  for I := 0 to N - 1 do
  begin
    FLayer[I] := 0;
    FPos[I] := 0;
    State[I] := 0;
    Outs[I] := nil;
    HasIn[I] := False;
  end;
  for K := 0 to NL - 1 do
  begin
    FBack[K] := False;
    FLane[K] := -1;
    FUsed[K] := LinkValid(Links[K]) and Links[K].Visible and
      (Links[K].FromIndex <> Links[K].ToIndex) and
      FItems[Links[K].FromIndex].Visible and FItems[Links[K].ToIndex].Visible;
    if FUsed[K] then
    begin
      U := Links[K].FromIndex;
      SetLength(Outs[U], Length(Outs[U]) + 1);
      Outs[U][High(Outs[U])] := K;
      HasIn[Links[K].ToIndex] := True;
    end;
  end;
  Post := TList<Integer>.Create;
  try
    for I := 0 to N - 1 do
      if FItems[I].Visible and not HasIn[I] and (State[I] = 0) then Visit(I);
    for I := 0 to N - 1 do
      if FItems[I].Visible and (State[I] = 0) then Visit(I);
    { niveaux : plus long chemin depuis les entrees, en ignorant les fleches de retour }
    for J := Post.Count - 1 downto 0 do
    begin
      U := Post[J];
      for K := 0 to High(Outs[U]) do
        if not FBack[Outs[U][K]] then
        begin
          V := Links[Outs[U][K]].ToIndex;
          FLayer[V] := Max(FLayer[V], FLayer[U] + 1);
        end;
    end;
  finally
    Post.Free;
  end;
  MaxL := 0;
  for I := 0 to N - 1 do
    if FItems[I].Visible then MaxL := Max(MaxL, FLayer[I]);
  SetLength(FLayerNodes, MaxL + 1);
  for L := 0 to MaxL do
    FLayerNodes[L] := nil;
  for I := 0 to N - 1 do
    if FItems[I].Visible then
    begin
      L := FLayer[I];
      SetLength(FLayerNodes[L], Length(FLayerNodes[L]) + 1);
      FLayerNodes[L][High(FLayerNodes[L])] := I;
      FPos[I] := High(FLayerNodes[L]);
    end;
  { ordre dans chaque niveau : barycentre des predecesseurs (tri stable, quelques passes) }
  Pass := 0;
  while Pass < 3 do
  begin
    Inc(Pass);
    for L := 1 to MaxL do
    begin
      SetLength(Key, Length(FLayerNodes[L]));
      for I := 0 to High(FLayerNodes[L]) do
        Key[I] := Bary(FLayerNodes[L][I]);
      for I := 1 to High(FLayerNodes[L]) do
      begin
        J := I;
        while (J > 0) and (Key[J - 1] > Key[J]) do
        begin
          TmpK := Key[J];
          Key[J] := Key[J - 1];
          Key[J - 1] := TmpK;
          Tmp := FLayerNodes[L][J];
          FLayerNodes[L][J] := FLayerNodes[L][J - 1];
          FLayerNodes[L][J - 1] := Tmp;
          Dec(J);
        end;
      end;
      for I := 0 to High(FLayerNodes[L]) do
        FPos[FLayerNodes[L][I]] := I;
    end;
  end;
  { couloirs lateraux : retours et fleches qui sautent un niveau }
  LaneCount := 0;
  for K := 0 to NL - 1 do
    if FUsed[K] and (FBack[K] or (FLayer[Links[K].ToIndex] <> FLayer[Links[K].FromIndex] + 1)) then
    begin
      FLane[K] := LaneCount;
      Inc(LaneCount);
    end;
end;

procedure TFlowchartCtrl.EnsureGraph;
var
  N, L, I, K, MaxCnt, Cnt, Lanes: Integer;
  Slot, Mid, VTot: Single;
begin
  if not FDirty and (Length(FCU) = FItems.Count) then Exit;
  FDirty := False;
  Analyze;
  N := FItems.Count;
  SetLength(FCU, N);
  SetLength(FCV, N);
  Lanes := 0;
  for K := 0 to High(FLane) do
    if FLane[K] >= 0 then Inc(Lanes);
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
  FVSpan := Max(VTot - (Lanes * 10 + 8), 20);
  MaxCnt := 1;
  for L := 0 to High(FLayerNodes) do
    MaxCnt := Max(MaxCnt, Length(FLayerNodes[L]));
  Slot := FVSpan / MaxCnt;
  Mid := FVSpan / 2;
  if FOrientation = coVertical then
  begin
    FBoxW := Max(Min(Double(FBoxWidth), Double(Slot - 10)), 24.0);
    FBoxH := Max(Min(Double(FBoxHeight), Double(FUSpan / Length(FLayerNodes) * 0.62)), 16.0);
  end
  else
  begin
    FBoxH := Max(Min(Double(FBoxHeight), Double(Slot - 8)), 16.0);
    FBoxW := Max(Min(Double(FBoxWidth), Double(FUSpan / Length(FLayerNodes) * 0.72)), 24.0);
  end;
  for L := 0 to High(FLayerNodes) do
  begin
    Cnt := Length(FLayerNodes[L]);
    for I := 0 to Cnt - 1 do
    begin
      FCU[FLayerNodes[L][I]] := (L + 0.5) / Length(FLayerNodes) * FUSpan;
      FCV[FLayerNodes[L][I]] := Mid + (I - (Cnt - 1) / 2) * Slot;
    end;
  end;
end;

function TFlowchartCtrl.Pt(AU, AValue: Single): TPointF;
begin
  if FOrientation = coVertical then
    Result := PointF(FPlot.Left + AValue, FPlot.Top + AU)
  else
    Result := PointF(FPlot.Left + AU, FPlot.Top + AValue);
end;

function TFlowchartCtrl.Center(AIndex: Integer): TPointF;
begin
  Result := Pt(FCU[AIndex], FCV[AIndex]);
end;

function TFlowchartCtrl.NodeUsed(AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(FCU)) and FItems[AIndex].Visible;
end;

function TFlowchartCtrl.EdgeColor(AL: TChartLink): TColor;
begin
  if AL.Color <> clNone then
    Result := AL.Color
  else
    Result := ChartBlend(ColorBorder, clBlack, 0.35);
end;

{ trace d'une fleche en points ecran : coude direct entre niveaux voisins, sinon couloir lateral }
function TFlowchartCtrl.EdgePath(AK: Integer): TArray<TPointF>;
var
  S, T, I, L0, L1: Integer;
  HU, HV, MidU, LaneV: Single;
begin
  S := Links[AK].FromIndex;
  T := Links[AK].ToIndex;
  if FOrientation = coVertical then
  begin
    HU := FBoxH / 2;
    HV := FBoxW / 2;
  end
  else
  begin
    HU := FBoxW / 2;
    HV := FBoxH / 2;
  end;
  if FLane[AK] < 0 then
  begin
    MidU := (FCU[S] + HU + FCU[T] - HU) / 2;
    SetLength(Result, 4);
    Result[0] := Pt(FCU[S] + HU, FCV[S]);
    Result[1] := Pt(MidU, FCV[S]);
    Result[2] := Pt(MidU, FCV[T]);
    Result[3] := Pt(FCU[T] - HU, FCV[T]);
  end
  else
  begin
    { couloir juste sous les blocs des niveaux traverses (et non au bord de la zone) }
    L0 := Min(FLayer[S], FLayer[T]);
    L1 := Max(FLayer[S], FLayer[T]);
    LaneV := FCV[S] + HV;
    for I := 0 to High(FCV) do
      if NodeUsed(I) and (FLayer[I] >= L0) and (FLayer[I] <= L1) then
        LaneV := Max(LaneV, FCV[I] + HV);
    LaneV := LaneV + 10 + FLane[AK] * 10;
    SetLength(Result, 4);
    Result[0] := Pt(FCU[S], FCV[S] + HV);
    Result[1] := Pt(FCU[S], LaneV);
    Result[2] := Pt(FCU[T], LaneV);
    Result[3] := Pt(FCU[T], FCV[T] + HV);
  end;
end;

{ ---- dessin ---- }

procedure TFlowchartCtrl.DrawEdge(ARenderer: TChartRenderer; AK: Integer);
var
  P: TArray<TPointF>;
  Col: TColor;
  TH: Integer;
  Txt: string;
  LX, LY: Single;
begin
  P := EdgePath(AK);
  Col := EdgeColor(Links[AK]);
  ARenderer.Polyline(P, ChartStroke(Col, 1.5));
  ArrowHead(ARenderer, P[3].X, P[3].Y, P[3].X - P[2].X, P[3].Y - P[2].Y, 9, Col);
  Txt := Links[AK].Caption;
  if (Txt = '') or not ShowItemLabels then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  if FOrientation = coVertical then
  begin
    LX := P[0].X + 5;
    LY := P[0].Y + 2;
  end
  else
  begin
    LX := P[0].X + 5;
    LY := P[0].Y - TH - 2;
  end;
  ARenderer.LabelText(LX, LY, Txt, Font, Font.Color);
end;

procedure TFlowchartCtrl.DrawNode(ARenderer: TChartRenderer; AIndex: Integer);
var
  C: TPointF;
  L, T, Rt, B, W, H, Sk: Single;
  Col, TC: TColor;
  Fill: TChartFill;
  Strk: TChartStroke;
  Poly: array of TPointF;
  Lines: TArray<string>;
  TH, K, MaxLines: Integer;
  TextW, Y0: Single;
begin
  C := Center(AIndex);
  W := FBoxW;
  H := FBoxH;
  L := C.X - W / 2;
  T := C.Y - H / 2;
  Rt := C.X + W / 2;
  B := C.Y + H / 2;
  Col := FItems[AIndex].Color;
  Fill := ChartFill(Col, Round(FFillOpacity * 2.55));
  Strk := ChartStroke(ChartBlend(Col, clBlack, 0.35), 1.2);
  TextW := W - 12;
  case FItems[AIndex].Kind of
    fkTerminator:
      ARenderer.RoundRect(L, T, W, H, H / 2, Fill, Strk);
    fkDecision:
      begin
        SetLength(Poly, 4);
        Poly[0] := PointF(C.X, T);
        Poly[1] := PointF(Rt, C.Y);
        Poly[2] := PointF(C.X, B);
        Poly[3] := PointF(L, C.Y);
        ARenderer.Polygon(Poly, Fill, Strk);
        TextW := W * 0.58;
      end;
    fkData:
      begin
        Sk := W * 0.16;
        if Sk > 14 then Sk := 14;
        SetLength(Poly, 4);
        Poly[0] := PointF(L + Sk, T);
        Poly[1] := PointF(Rt, T);
        Poly[2] := PointF(Rt - Sk, B);
        Poly[3] := PointF(L, B);
        ARenderer.Polygon(Poly, Fill, Strk);
        TextW := W - 2 * Sk - 6;
      end;
  else
    ARenderer.RoundRect(L, T, W, H, 4, Fill, Strk);
  end;
  if not ShowItemLabels then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  MaxLines := Max(Trunc((H - 4) / TH), 1);
  if FItems[AIndex].Kind = fkDecision then MaxLines := Min(MaxLines, 2);
  Lines := SplitLines(ARenderer, FItems[AIndex].DisplayName, Max(TextW, 12), Min(MaxLines, 3));
  TC := TextOn(Col);
  Y0 := C.Y - Length(Lines) * TH / 2;
  for K := 0 to High(Lines) do
    ARenderer.Text(C.X - ARenderer.TextWidth(Lines[K], Font) / 2, Y0 + K * TH, Lines[K], Font, TC);
end;

procedure TFlowchartCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, K: Integer;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  EnsureGraph;
  for K := 0 to Links.Count - 1 do
    if FUsed[K] then DrawEdge(ARenderer, K);
  for I := 0 to FItems.Count - 1 do
    if NodeUsed(I) then DrawNode(ARenderer, I);
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

procedure TFlowchartCtrl.PaintDynamic(ARenderer: TChartRenderer);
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

function TFlowchartCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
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

function TFlowchartCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := KindNames[FItems[AIdx].Kind] + ' : ' + FItems[AIdx].DisplayName;
end;

function TFlowchartCtrl.LevelCount: Integer;
begin
  Result := Length(FLayerNodes);
end;

function TFlowchartCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
