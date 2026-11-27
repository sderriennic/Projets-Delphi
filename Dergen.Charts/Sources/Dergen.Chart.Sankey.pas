{******************************************************************************
 * Dergen.Chart.Sankey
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
unit Dergen.Chart.Sankey;

{ TSankeyCtrl - diagramme de Sankey (Delphi 10.2), base sur Dergen.Chart.Struct / TGraphChart
  Items : noeuds ; AddItem(ACaption, AColor)
  Links : flux diriges (AddLink(AFrom, ATo, AWeight, ...)) ; le poids est le flux
  Colonnes calculees automatiquement : colonne d'un noeud = longueur du plus long chemin depuis une
  source ; les liens qui ferment un cycle (detectes par parcours en profondeur dans l'ordre des
  indices) sont ignores. AlignSinks : les puits sont ramenes a la derniere colonne.
  Hauteur d'un noeud = max(flux entrant, flux sortant), echelle commune a toutes les colonnes.
  LinkColorMode : slSource, slTarget, slGradient (degrade source -> cible), slUniform
  Orientation : coHorizontal (colonnes de gauche a droite, par defaut) ou coVertical (de haut en bas)
  ReduceCrossings : ordre des noeuds par barycentre
  Survol : noeud (Idx = noeud, Sub = 0) ou flux (Idx = noeud source, Sub = k + 1)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct, Dergen.Chart.Flow;

type
  TSankeyLinkColor = (slSource, slTarget, slGradient, slUniform);

  TSankeyNode = class(TChartItem)
  public
    constructor Create(ACollection: TCollection); override;
  end;

  TSankeyItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TSankeyNode;
    procedure SetItem(AIndex: Integer; AValue: TSankeyNode);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TSankeyNode;
    property Items[Index: Integer]: TSankeyNode read GetItem write SetItem; default;
  end;

  TSankeyCtrl = class(TFlowChart)
  private
    FItems: TSankeyItems;
    FLinkColorMode: TSankeyLinkColor;
    FUniformColor: TColor;
    FAlignSinks, FShowValue, FDimOthers: Boolean;
    procedure SetItems(AValue: TSankeyItems);
    procedure SetLinkColorMode(AValue: TSankeyLinkColor);
    procedure SetUniformColor(AValue: TColor);
    procedure SetAlignSinks(AValue: Boolean);
    procedure SetShowValue(AValue: Boolean);
    procedure SetDimOthers(AValue: Boolean);
    function BaseLinkColor(AK: Integer): TColor;
    procedure BandPoints(AK: Integer; AT0, AT1: Single; out AP: TArray<TPointF>);
    procedure FillBand(ARenderer: TChartRenderer; AK, AAlpha: Integer; AOutline: Boolean);
    procedure DrawNode(ARenderer: TChartRenderer; AIndex: Integer; AFrame: Boolean);
  protected
    function ItemsCollection: TCollection; override;
    procedure BuildTopology; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TSankeyNode;
  published
    property Items: TSankeyItems read FItems write SetItems;
    property NodeWidth default 10;
    property NodePadding default 22;
    property LinkOpacity default 50;
    property LinkColorMode: TSankeyLinkColor read FLinkColorMode write SetLinkColorMode default slGradient;
    property UniformLinkColor: TColor read FUniformColor write SetUniformColor default clSilver;
    property AlignSinks: Boolean read FAlignSinks write SetAlignSinks default True;
    property ShowValue: Boolean read FShowValue write SetShowValue default True;
    property DimOthers: Boolean read FDimOthers write SetDimOthers default True;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


{ TSankeyNode }

constructor TSankeyNode.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

{ TSankeyItems }

constructor TSankeyItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TSankeyNode);
end;

function TSankeyItems.Add: TSankeyNode;
begin
  Result := TSankeyNode(inherited Add);
end;

function TSankeyItems.GetItem(AIndex: Integer): TSankeyNode;
begin
  Result := TSankeyNode(inherited GetItem(AIndex));
end;

procedure TSankeyItems.SetItem(AIndex: Integer; AValue: TSankeyNode);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TSankeyCtrl }

constructor TSankeyCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TSankeyItems.Create(Self);
  { noeuds fins et espaces, flux en degrade, valeurs affichees : bilan de flux avec pertes }
  FNodeWidth := 10;
  FNodePadding := 22;
  FLinkOpacity := 50;
  FLinkColorMode := slGradient;
  FShowValue := True;
  FUniformColor := clSilver;
  FReduceCrossings := True;
  FAlignSinks := True;
  FDimOthers := True;
  FOrientation := coHorizontal;
  FTopoDirty := True;
  FGeomDirty := True;
  Width := 480;
  Height := 300;
end;

destructor TSankeyCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TSankeyCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TSankeyCtrl.SetItems(AValue: TSankeyItems);
begin
  FItems.Assign(AValue);
end;

function TSankeyCtrl.AddItem(const ACaption: string; AColor: TColor): TSankeyNode;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TSankeyCtrl.SetLinkColorMode(AValue: TSankeyLinkColor);
begin
  FLinkColorMode := AValue;
  Redraw;
end;

procedure TSankeyCtrl.SetUniformColor(AValue: TColor);
begin
  FUniformColor := AValue;
  Redraw;
end;

procedure TSankeyCtrl.SetAlignSinks(AValue: Boolean);
begin
  FAlignSinks := AValue;
  TouchTopo;
end;

procedure TSankeyCtrl.SetShowValue(AValue: Boolean);
begin
  FShowValue := AValue;
  Redraw;
end;

procedure TSankeyCtrl.SetDimOthers(AValue: Boolean);
begin
  FDimOthers := AValue;
  Redraw;
end;

{ ---- topologie : colonnes, flux, ordre ---- }

procedure TSankeyCtrl.BuildTopology;
var
  N, NL, I, J, K, C, Pass, T, M, Sp, Cur, Other, MaxCol, PostN, U, V: Integer;
  Found: Boolean;
  Ok: TArray<Boolean>;
  State, NextK, Stack, Post: TArray<Integer>;
  HIn, HOut: TArray<Boolean>;
  L: TChartLink;
  Rank, Bary, Wsum: TArray<Double>;
  Fwd: Boolean;
  Nd: TArray<Integer>;
begin
  N := FItems.Count;
  NL := Links.Count;
  SetLength(FCol, N);
  SetLength(FIn, N);
  SetLength(FOut, N);
  SetLength(FVal, N);
  SetLength(FLkS, NL);
  SetLength(FLkT, NL);
  SetLength(Ok, NL);
  SetLength(State, N);
  SetLength(NextK, N);
  SetLength(Stack, N + 1);
  SetLength(Post, N);
  SetLength(HIn, N);
  SetLength(HOut, N);
  for I := 0 to N - 1 do
  begin
    FIn[I] := 0;
    FOut[I] := 0;
    FVal[I] := 0;
    State[I] := 0;
    NextK[I] := 0;
    HIn[I] := False;
    HOut[I] := False;
    if FItems[I].Visible then FCol[I] := 0 else FCol[I] := -1;
  end;
  for K := 0 to NL - 1 do
  begin
    FLkS[K] := -1;
    FLkT[K] := -1;
    Ok[K] := LinkValid(Links[K]);
  end;
  { parcours en profondeur : les liens qui retournent vers un noeud de la pile ferment un cycle }
  PostN := 0;
  for I := 0 to N - 1 do
  begin
    if (FCol[I] < 0) or (State[I] <> 0) then Continue;
    Stack[0] := I;
    Sp := 1;
    State[I] := 1;
    while Sp > 0 do
    begin
      U := Stack[Sp - 1];
      Found := False;
      while NextK[U] < NL do
      begin
        K := NextK[U];
        Inc(NextK[U]);
        if not Ok[K] then Continue;
        if Links[K].FromIndex <> U then Continue;
        V := Links[K].ToIndex;
        if State[V] = 1 then
          Ok[K] := False
        else if State[V] = 0 then
        begin
          State[V] := 1;
          Stack[Sp] := V;
          Inc(Sp);
          Found := True;
          Break;
        end;
      end;
      if not Found then
      begin
        State[U] := 2;
        Post[PostN] := U;
        Inc(PostN);
        Dec(Sp);
      end;
    end;
  end;
  { colonnes : plus long chemin, en ordre topologique (ordre postfixe inverse) }
  for J := PostN - 1 downto 0 do
  begin
    U := Post[J];
    for K := 0 to NL - 1 do
      if Ok[K] and (Links[K].FromIndex = U) then
      begin
        V := Links[K].ToIndex;
        if FCol[V] < FCol[U] + 1 then FCol[V] := FCol[U] + 1;
        HOut[U] := True;
        HIn[V] := True;
      end;
  end;
  MaxCol := 0;
  for I := 0 to N - 1 do
    MaxCol := Max(MaxCol, FCol[I]);
  if FAlignSinks then
    for I := 0 to N - 1 do
      if (FCol[I] >= 0) and HIn[I] and not HOut[I] then FCol[I] := MaxCol;
  FColCount := 0;
  for I := 0 to N - 1 do
    if FCol[I] >= 0 then FColCount := Max(FColCount, FCol[I] + 1);
  { flux }
  for K := 0 to NL - 1 do
  begin
    if not Ok[K] then Continue;
    L := Links[K];
    FLkS[K] := L.FromIndex;
    FLkT[K] := L.ToIndex;
    FOut[FLkS[K]] := FOut[FLkS[K]] + L.Weight;
    FIn[FLkT[K]] := FIn[FLkT[K]] + L.Weight;
  end;
  for I := 0 to N - 1 do
    FVal[I] := Max(FIn[I], FOut[I]);
  SetLength(FColNodes, FColCount);
  for C := 0 to FColCount - 1 do
  begin
    SetLength(FColNodes[C], 0);
    for I := 0 to N - 1 do
      if FCol[I] = C then
      begin
        SetLength(FColNodes[C], Length(FColNodes[C]) + 1);
        FColNodes[C][High(FColNodes[C])] := I;
      end;
  end;
  if not FReduceCrossings or (FColCount < 2) then Exit;
  SetLength(Rank, N);
  SetLength(Bary, N);
  SetLength(Wsum, N);
  for Pass := 0 to 7 do
  begin
    Fwd := Pass mod 2 = 0;
    for C := 0 to FColCount - 1 do      // rangs normalises
      for I := 0 to High(FColNodes[C]) do
        Rank[FColNodes[C][I]] := I / Max(High(FColNodes[C]), 1);
    for M := 0 to FColCount - 2 do
    begin
      if Fwd then C := M + 1 else C := FColCount - 2 - M;
      for I := 0 to High(FColNodes[C]) do
      begin
        Bary[FColNodes[C][I]] := 0;
        Wsum[FColNodes[C][I]] := 0;
      end;
      for K := 0 to NL - 1 do
      begin
        if FLkS[K] < 0 then Continue;
        if Fwd then
        begin
          Cur := FLkT[K];
          Other := FLkS[K];
        end
        else
        begin
          Cur := FLkS[K];
          Other := FLkT[K];
        end;
        if FCol[Cur] <> C then Continue;
        Bary[Cur] := Bary[Cur] + Links[K].Weight * Rank[Other];
        Wsum[Cur] := Wsum[Cur] + Links[K].Weight;
      end;
      for I := 0 to High(FColNodes[C]) do
        if Wsum[FColNodes[C][I]] > 0 then
          Bary[FColNodes[C][I]] := Bary[FColNodes[C][I]] / Wsum[FColNodes[C][I]]
        else
          Bary[FColNodes[C][I]] := Rank[FColNodes[C][I]];
      Nd := FColNodes[C];
      for I := 1 to High(Nd) do        // insertion stable
      begin
        T := Nd[I];
        J := I - 1;
        while (J >= 0) and (Bary[Nd[J]] > Bary[T]) do
        begin
          Nd[J + 1] := Nd[J];
          Dec(J);
        end;
        Nd[J + 1] := T;
      end;
      FColNodes[C] := Nd;
      for I := 0 to High(Nd) do
        Rank[Nd[I]] := I / Max(High(Nd), 1);
    end;
  end;
end;

{ ---- geometrie ---- }

procedure TSankeyCtrl.DoLayout;
var
  M: Single;
  NewPlot: TRectF;
begin
  M := BorderWidth + 6;
  NewPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  if (NewPlot.Left <> FPlot.Left) or (NewPlot.Top <> FPlot.Top) or
     (NewPlot.Right <> FPlot.Right) or (NewPlot.Bottom <> FPlot.Bottom) then
    FGeomDirty := True;
  FPlot := NewPlot;
  if FOrientation = coVertical then
    FVP := RectF(FPlot.Top, FPlot.Left, FPlot.Bottom, FPlot.Right)
  else
    FVP := FPlot;
  if FGeomDirty then
  begin
    Geometry;
    FGeomDirty := False;
  end;
end;

function TSankeyCtrl.BaseLinkColor(AK: Integer): TColor;
begin
  if Links[AK].Color <> clNone then
    Result := Links[AK].Color
  else
    case FLinkColorMode of
      slTarget: Result := FItems[FLkT[AK]].Color;
      slUniform: Result := FUniformColor;
    else
      Result := FItems[FLkS[AK]].Color;
    end;
end;

{ bande du parametre T0 a T1 (0..1) le long du lien }
procedure TSankeyCtrl.BandPoints(AK: Integer; AT0, AT1: Single; out AP: TArray<TPointF>);
var
  I, Steps: Integer;
  T: Single;
begin
  Steps := Max(2, Round(BandSteps * (AT1 - AT0)));
  SetLength(AP, 2 * (Steps + 1));
  for I := 0 to Steps do
  begin
    T := AT0 + (AT1 - AT0) * I / Steps;
    AP[I] := Pt(LinkX(AK, T), Cubic(FSY[AK], FSY[AK], FTY[AK], FTY[AK], T));
    AP[2 * Steps + 1 - I] := Pt(LinkX(AK, T),
      Cubic(FSY[AK] + FTh[AK], FSY[AK] + FTh[AK], FTY[AK] + FTh[AK], FTY[AK] + FTh[AK], T));
  end;
end;

{ remplit un lien ; en mode degrade (et sans couleur propre) : tranches de couleur source -> cible ;
  AOutline : contour de selection }
procedure TSankeyCtrl.FillBand(ARenderer: TChartRenderer; AK, AAlpha: Integer; AOutline: Boolean);
var
  G, Steps: Integer;
  P: TArray<TPointF>;
  Col: TColor;
  X0, X1: TPointF;
begin
  if (Links[AK].Color = clNone) and (FLinkColorMode = slGradient) then
  begin
    if ARenderer.NativeGradient then
    begin
      { moteur a degrade natif : un seul polygone, degrade continu source -> cible }
      BandPoints(AK, 0, 1, P);
      X0 := Pt(LinkX(AK, 0), 0);
      X1 := Pt(LinkX(AK, 1), 0);
      ARenderer.GradientPolygon(P, FItems[FLkS[AK]].Color, FItems[FLkT[AK]].Color, AAlpha, X0.X, X0.Y, X1.X, X1.Y);
    end
    else
    begin
      { sinon : tranches jointives de 2 px environ (8 a 160), sans contour (un contour ferait des traits visibles) }
      Steps := EnsureRange(Round(Abs(LinkX(AK, 1) - LinkX(AK, 0)) / 2), 8, 160);
      for G := 0 to Steps - 1 do
      begin
        BandPoints(AK, G / Steps, (G + 1) / Steps, P);
        Col := ChartBlend(FItems[FLkS[AK]].Color, FItems[FLkT[AK]].Color, (G + 0.5) / Steps);
        ARenderer.Polygon(P, ChartFill(Col, AAlpha), NoStroke);
      end;
    end;
    if AOutline then
    begin
      BandPoints(AK, 0, 1, P);
      ARenderer.Polygon(P, NoFill, ChartStroke(ColorSelection, 1.5));
    end;
  end
  else
  begin
    BandPoints(AK, 0, 1, P);
    if AOutline then
      ARenderer.Polygon(P, ChartFill(BaseLinkColor(AK), AAlpha), ChartStroke(ColorSelection, 1.5))
    else
      ARenderer.Polygon(P, ChartFill(BaseLinkColor(AK), AAlpha), NoStroke);
  end;
end;

{ ---- dessin ---- }

procedure TSankeyCtrl.DrawNode(ARenderer: TChartRenderer; AIndex: Integer; AFrame: Boolean);
var
  Edge: TChartStroke;
  X, Y, W, H: Single;
begin
  if FCol[AIndex] < 0 then Exit;
  if AFrame then
    Edge := ChartStroke(ColorSelection, 2.5)
  else
    Edge := ChartStroke(ChartBlend(FItems[AIndex].Color, clBlack, 0.3), 1);
  if FOrientation = coVertical then
  begin
    X := FNodeY[AIndex];
    Y := FX[FCol[AIndex]];
    W := Max(FNodeH[AIndex], 1);
    H := FNodeWidth;
  end
  else
  begin
    X := FX[FCol[AIndex]];
    Y := FNodeY[AIndex];
    W := FNodeWidth;
    H := Max(FNodeH[AIndex], 1);
  end;
  if AFrame then
    ARenderer.Rectangle(X - 1, Y - 1, W + 2, H + 2, NoFill, Edge)
  else
    FillBar(ARenderer, X, Y, W, H, FItems[AIndex].Color, Edge);
end;

procedure TSankeyCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, I, J, TH, W, NU: Integer;
  Txt: string;
  X, LX, LY: Single;
  Used: TArray<TRectF>;
  Hit: Boolean;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  NU := 0;
  SetLength(Used, FItems.Count);
  if Length(FNodeY) <> FItems.Count then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  for K := 0 to Links.Count - 1 do
    if LinkReady(K) then FillBand(ARenderer, K, Round(FLinkOpacity * 2.55), False);
  for I := 0 to FItems.Count - 1 do
    DrawNode(ARenderer, I, False);
  if ShowItemLabels then
    for I := 0 to FItems.Count - 1 do
    begin
      if FCol[I] < 0 then Continue;
      if (FOrientation = coHorizontal) and (FNodeH[I] < TH / 2) then Continue;
      Txt := FItems[I].DisplayName;
      if FShowValue then Txt := Txt + ' (' + FormatValue(FVal[I]) + ')';
      W := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coVertical then
      begin
        { texte centre sur le noeud : 1re etape sous le noeud, derniere au-dessus, les autres sur le noeud ;
          un libelle qui en chevauche un deja pose est omis }
        LX := EnsureRange(FNodeY[I] + FNodeH[I] / 2 - W / 2, FPlot.Left, Max(FPlot.Right - W, FPlot.Left));
        if (FCol[I] = FColCount - 1) and (FColCount > 1) then
          LY := FX[FCol[I]] - TH - 3
        else if FCol[I] = 0 then
          LY := FX[FCol[I]] + FNodeWidth + 3
        else
          LY := FX[FCol[I]] + FNodeWidth / 2 - TH / 2;
        Hit := False;
        for J := 0 to NU - 1 do
          if (LX < Used[J].Right + 4) and (LX + W + 4 > Used[J].Left) and
             (LY < Used[J].Bottom) and (LY + TH > Used[J].Top) then
            Hit := True;
        if Hit then Continue;
        Used[NU] := RectF(LX, LY, LX + W, LY + TH);
        Inc(NU);
        ARenderer.LabelText(LX, LY, Txt, Font, Font.Color);
        Continue;
      end;
      if (FCol[I] = FColCount - 1) and (FColCount > 1) then
        X := FX[FCol[I]] - 5 - W
      else
        X := FX[FCol[I]] + FNodeWidth + 5;
      ARenderer.LabelText(X, FNodeY[I] + FNodeH[I] / 2 - TH / 2, Txt, Font, Font.Color);
    end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

procedure TSankeyCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx, Sub, K: Integer;
begin
  if Length(FNodeY) <> FItems.Count then Exit;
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
    if FDimOthers and not Transparent then
      ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height,
        ChartFill(ColorBackCenter, 150), NoStroke);
    if Sub > 0 then
    begin
      K := Sub - 1;
      if LinkReady(K) then
      begin
        FillBand(ARenderer, K, 200, True);
        DrawNode(ARenderer, FLkS[K], False);
        DrawNode(ARenderer, FLkT[K], False);
      end;
    end
    else
    begin
      for K := 0 to Links.Count - 1 do
        if LinkReady(K) and ((FLkS[K] = Idx) or (FLkT[K] = Idx)) then
        begin
          FillBand(ARenderer, K, 170, False);
          DrawNode(ARenderer, FLkS[K], False);
          DrawNode(ARenderer, FLkT[K], False);
        end;
      DrawNode(ARenderer, Idx, False);
      DrawNode(ARenderer, Idx, True);
    end;
  end;
end;

{ ---- survol ---- }

function TSankeyCtrl.HoverText(AIdx, ASub: Integer): string;
var
  L: TChartLink;
begin
  if (ASub > 0) and (ASub - 1 < Links.Count) and LinkReady(ASub - 1) then
  begin
    L := Links[ASub - 1];
    Result := FItems[FLkS[ASub - 1]].DisplayName + ' -> ' + FItems[FLkT[ASub - 1]].DisplayName +
      ' : ' + FormatValue(L.Weight);
    if L.Caption <> '' then Result := L.Caption + ' (' + Result + ')';
  end
  else
    Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FVal[AIdx]) +
      ' (entrant ' + FormatValue(FIn[AIdx]) + ', sortant ' + FormatValue(FOut[AIdx]) + ')';
end;

end.
