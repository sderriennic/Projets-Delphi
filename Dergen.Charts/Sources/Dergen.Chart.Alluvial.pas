{******************************************************************************
 * Dergen.Chart.Alluvial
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
unit Dergen.Chart.Alluvial;

{ TAlluvialCtrl - diagramme alluvial / Sankey multi-etapes (Delphi 10.2), base sur
  Dergen.Chart.Struct / TGraphChart
  Items : noeuds, chacun rattache a une etape (Stage) ; AddItem(AStage, ACaption, AColor)
  Links : flux ponderes entre noeuds d'etapes differentes (AddLink(AFrom, ATo, AWeight, ...)) ;
          le sens est normalise : le flux va toujours de l'etape la plus basse a la plus haute
  StageTitles : titres des etapes (dans l'ordre croissant des etapes)
  Orientation : coHorizontal (etapes de gauche a droite, par defaut) ou coVertical (etapes de haut en bas)
  ReduceCrossings : ordre des noeuds par barycentre pour limiter les croisements
  Survol : noeud (Sub = 0) ou flux (Idx = noeud source, Sub = k + 1)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct, Dergen.Chart.Flow;

type
  { lcOrigin : le ruban garde la couleur de la strate d'origine (premiere etape) tout au long du parcours }
  TAlluvialLinkColor = (lcSource, lcTarget, lcOrigin);

  TAlluvialNode = class(TChartItem)
  private
    FStage: Integer;
    procedure SetStage(AValue: Integer);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property Stage: Integer read FStage write SetStage default 0;
  end;

  TAlluvialItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TAlluvialNode;
    procedure SetItem(AIndex: Integer; AValue: TAlluvialNode);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TAlluvialNode;
    property Items[Index: Integer]: TAlluvialNode read GetItem write SetItem; default;
  end;

  TAlluvialCtrl = class(TFlowChart)
  private
    FItems: TAlluvialItems;
    FStageTitles: TStringList;
    FLinkColorMode: TAlluvialLinkColor;
    procedure SetItems(AValue: TAlluvialItems);
    procedure SetStageTitles(AValue: TStrings);
    function GetStageTitles: TStrings;
    procedure StageTitlesChange(ASender: TObject);
    procedure SetLinkColorMode(AValue: TAlluvialLinkColor);
    function OriginColor(ANode: Integer): TColor;
    function LinkColor(AK: Integer): TColor;
    procedure BandPoints(AK: Integer; out AP: TArray<TPointF>);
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
    function AddItem(AStage: Integer; const ACaption: string = '';
      AColor: TColor = clNone): TAlluvialNode;
  published
    property Items: TAlluvialItems read FItems write SetItems;
    property StageTitles: TStrings read GetStageTitles write SetStageTitles;
    property NodeWidth default 28;
    property NodePadding default 3;
    property LinkOpacity default 60;
    property LinkColorMode: TAlluvialLinkColor read FLinkColorMode write SetLinkColorMode default lcOrigin;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


{ TAlluvialNode }

constructor TAlluvialNode.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TAlluvialNode.Assign(ASource: TPersistent);
begin
  if ASource is TAlluvialNode then
    FStage := TAlluvialNode(ASource).FStage;
  inherited Assign(ASource);
end;

procedure TAlluvialNode.SetStage(AValue: Integer);
begin
  FStage := AValue;
  Changed(False);
end;

{ TAlluvialItems }

constructor TAlluvialItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TAlluvialNode);
end;

function TAlluvialItems.Add: TAlluvialNode;
begin
  Result := TAlluvialNode(inherited Add);
end;

function TAlluvialItems.GetItem(AIndex: Integer): TAlluvialNode;
begin
  Result := TAlluvialNode(inherited GetItem(AIndex));
end;

procedure TAlluvialItems.SetItem(AIndex: Integer; AValue: TAlluvialNode);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TAlluvialCtrl }

constructor TAlluvialCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TAlluvialItems.Create(Self);
  FStageTitles := TStringList.Create;
  FStageTitles.OnChange := StageTitlesChange;
  { strates larges et jointives : chaque etape est une partition complete de la population }
  FNodeWidth := 28;
  FNodePadding := 3;
  FLinkOpacity := 60;
  FLinkColorMode := lcOrigin;
  FReduceCrossings := True;
  FOrientation := coHorizontal;
  FTopoDirty := True;
  FGeomDirty := True;
  Width := 480;
  Height := 300;
end;

destructor TAlluvialCtrl.Destroy;
begin
  FStageTitles.OnChange := nil;
  FStageTitles.Free;
  FItems.Free;
  inherited Destroy;
end;

function TAlluvialCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TAlluvialCtrl.SetItems(AValue: TAlluvialItems);
begin
  FItems.Assign(AValue);
end;

function TAlluvialCtrl.GetStageTitles: TStrings;
begin
  Result := FStageTitles;
end;

procedure TAlluvialCtrl.SetStageTitles(AValue: TStrings);
begin
  FStageTitles.Assign(AValue);
end;

procedure TAlluvialCtrl.StageTitlesChange(ASender: TObject);
begin
  TouchGeom;
end;

function TAlluvialCtrl.AddItem(AStage: Integer; const ACaption: string;
  AColor: TColor): TAlluvialNode;
begin
  Result := FItems.Add;
  Result.Stage := AStage;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TAlluvialCtrl.SetLinkColorMode(AValue: TAlluvialLinkColor);
begin
  FLinkColorMode := AValue;
  Redraw;
end;

{ ---- topologie : etapes, flux, ordre ---- }

procedure TAlluvialCtrl.BuildTopology;
var
  N, I, J, K, C, Pass, T, M: Integer;
  Stages: TArray<Integer>;
  L: TChartLink;
  Rank, Bary, Wsum: TArray<Double>;
  Fwd: Boolean;
  Nd: TArray<Integer>;
  Cur, Other: Integer;
begin
  N := FItems.Count;
  SetLength(FCol, N);
  SetLength(FIn, N);
  SetLength(FOut, N);
  SetLength(FVal, N);
  SetLength(Stages, 0);
  for I := 0 to N - 1 do
  begin
    FIn[I] := 0;
    FOut[I] := 0;
    FVal[I] := 0;
    FCol[I] := -1;
    if not FItems[I].Visible then Continue;
    J := 0;
    while (J < Length(Stages)) and (Stages[J] <> FItems[I].Stage) do Inc(J);
    if J = Length(Stages) then
    begin
      SetLength(Stages, J + 1);
      Stages[J] := FItems[I].Stage;
    end;
  end;
  for I := 1 to High(Stages) do      // tri croissant
  begin
    T := Stages[I];
    J := I - 1;
    while (J >= 0) and (Stages[J] > T) do
    begin
      Stages[J + 1] := Stages[J];
      Dec(J);
    end;
    Stages[J + 1] := T;
  end;
  FColCount := Length(Stages);
  for I := 0 to N - 1 do
    if FItems[I].Visible then
      for J := 0 to High(Stages) do
        if Stages[J] = FItems[I].Stage then FCol[I] := J;
  SetLength(FLkS, Links.Count);
  SetLength(FLkT, Links.Count);
  for K := 0 to Links.Count - 1 do
  begin
    L := Links[K];
    FLkS[K] := -1;
    FLkT[K] := -1;
    if not LinkValid(L) then Continue;
    if FCol[L.FromIndex] = FCol[L.ToIndex] then Continue;
    if FCol[L.FromIndex] < FCol[L.ToIndex] then
    begin
      FLkS[K] := L.FromIndex;
      FLkT[K] := L.ToIndex;
    end
    else
    begin
      FLkS[K] := L.ToIndex;
      FLkT[K] := L.FromIndex;
    end;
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
      for K := 0 to Links.Count - 1 do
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

procedure TAlluvialCtrl.DoLayout;
var
  M, HeaderH, LeftW: Single;
  TH, C, W: Integer;
  NewPlot: TRectF;
begin
  M := BorderWidth + 6;
  HeaderH := 0;
  LeftW := 0;
  if FStageTitles.Count > 0 then
  begin
    TH := FRenderer.TextHeight('Ag', Font);
    if FOrientation = coHorizontal then
      HeaderH := TH + 6
    else
    begin
      W := 0;
      for C := 0 to FStageTitles.Count - 1 do
        W := Max(W, FRenderer.TextWidth(FStageTitles[C], Font));
      LeftW := W + 8;
    end;
  end;
  NewPlot := RectF(AreaLeft + M + LeftW, FTitleH + M + HeaderH, AreaRight - M, ClientHeight - M);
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

{ couleur de la strate d'origine : on remonte le flux entrant le plus lourd jusqu'a la premiere etape }
function TAlluvialCtrl.OriginColor(ANode: Integer): TColor;
var
  K, Best, Guard: Integer;
  W: Double;
begin
  Guard := 0;
  repeat
    Best := -1;
    W := -1;
    for K := 0 to Links.Count - 1 do
      if (FLkT[K] = ANode) and (FLkS[K] >= 0) and (Links[K].Weight > W) then
      begin
        Best := K;
        W := Links[K].Weight;
      end;
    if Best >= 0 then ANode := FLkS[Best];
    Inc(Guard);
  until (Best < 0) or (Guard > 64);
  Result := FItems[ANode].Color;
end;

function TAlluvialCtrl.LinkColor(AK: Integer): TColor;
begin
  if Links[AK].Color <> clNone then
    Result := Links[AK].Color
  else if FLinkColorMode = lcSource then
    Result := FItems[FLkS[AK]].Color
  else if FLinkColorMode = lcTarget then
    Result := FItems[FLkT[AK]].Color
  else
    Result := OriginColor(FLkS[AK]);
end;

procedure TAlluvialCtrl.BandPoints(AK: Integer; out AP: TArray<TPointF>);
var
  I: Integer;
  T: Single;
begin
  SetLength(AP, 2 * (BandSteps + 1));
  for I := 0 to BandSteps do
  begin
    T := I / BandSteps;
    AP[I] := Pt(LinkX(AK, T), Cubic(FSY[AK], FSY[AK], FTY[AK], FTY[AK], T));
    AP[2 * BandSteps + 1 - I] := Pt(LinkX(AK, T),
      Cubic(FSY[AK] + FTh[AK], FSY[AK] + FTh[AK], FTY[AK] + FTh[AK], FTY[AK] + FTh[AK], T));
  end;
end;

{ ---- dessin ---- }

procedure TAlluvialCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, I, J, C, TH, W, NU: Integer;
  P: TArray<TPointF>;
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
  begin
    if not LinkReady(K) then Continue;
    BandPoints(K, P);
    ARenderer.Polygon(P, ChartFill(LinkColor(K), Round(FLinkOpacity * 2.55)), NoStroke);
  end;
  for I := 0 to FItems.Count - 1 do
  begin
    if FCol[I] < 0 then Continue;
    if FOrientation = coVertical then
      FillBar(ARenderer, FNodeY[I], FX[FCol[I]], Max(FNodeH[I], 1), FNodeWidth,
        FItems[I].Color, ChartStroke(ChartBlend(FItems[I].Color, clBlack, 0.3), 1))
    else
      FillBar(ARenderer, FX[FCol[I]], FNodeY[I], FNodeWidth, Max(FNodeH[I], 1),
        FItems[I].Color, ChartStroke(ChartBlend(FItems[I].Color, clBlack, 0.3), 1));
  end;
  if ShowItemLabels then
    for I := 0 to FItems.Count - 1 do
    begin
      if FCol[I] < 0 then Continue;
      if (FOrientation = coHorizontal) and (FNodeH[I] < TH / 2) then Continue;
      Txt := FItems[I].DisplayName;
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
  for C := 0 to Min(FStageTitles.Count, FColCount) - 1 do
  begin
    W := ARenderer.TextWidth(FStageTitles[C], Font);
    if FOrientation = coVertical then
    begin
      ARenderer.Text(FPlot.Left - 6 - W, FX[C] + FNodeWidth / 2 - TH / 2, FStageTitles[C], Font, Font.Color);
      Continue;
    end;
    X := FX[C] + FNodeWidth / 2 - W / 2;
    X := Max(Min(X, FPlot.Right - W), FPlot.Left);
    ARenderer.Text(X, FPlot.Top - TH - 5, FStageTitles[C], Font, Font.Color);
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

procedure TAlluvialCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx, Sub, K: Integer;
  P: TArray<TPointF>;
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
    if Sub > 0 then
    begin
      K := Sub - 1;
      if LinkReady(K) then
      begin
        BandPoints(K, P);
        ARenderer.Polygon(P, ChartFill(LinkColor(K), 200), ChartStroke(ColorSelection, 1.5));
      end;
    end
    else
    begin
      for K := 0 to Links.Count - 1 do
        if LinkReady(K) and ((FLkS[K] = Idx) or (FLkT[K] = Idx)) then
        begin
          BandPoints(K, P);
          ARenderer.Polygon(P, ChartFill(LinkColor(K), 170), NoStroke);
        end;
      if FCol[Idx] >= 0 then
      begin
        if FOrientation = coVertical then
          ARenderer.Rectangle(FNodeY[Idx] - 1, FX[FCol[Idx]] - 1, Max(FNodeH[Idx], 1) + 2, FNodeWidth + 2,
            NoFill, ChartStroke(ColorSelection, 2.5))
        else
          ARenderer.Rectangle(FX[FCol[Idx]] - 1, FNodeY[Idx] - 1, FNodeWidth + 2, Max(FNodeH[Idx], 1) + 2,
            NoFill, ChartStroke(ColorSelection, 2.5));
      end;
    end;
  end;
end;

{ ---- survol ---- }

function TAlluvialCtrl.HoverText(AIdx, ASub: Integer): string;
var
  L: TChartLink;
begin
  if (ASub > 0) and (ASub - 1 < Links.Count) and LinkReady(ASub - 1) then
  begin
    L := Links[ASub - 1];
    Result := FItems[FLkS[ASub - 1]].DisplayName + ' > ' + FItems[FLkT[ASub - 1]].DisplayName +
      ' : ' + FormatValue(L.Weight);
    if L.Caption <> '' then Result := L.Caption + ' (' + Result + ')';
  end
  else
    Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FVal[AIdx]) +
      ' (entrant ' + FormatValue(FIn[AIdx]) + ', sortant ' + FormatValue(FOut[AIdx]) + ')';
end;

end.
