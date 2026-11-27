{******************************************************************************
 * Dergen.Chart.ArcDiagram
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
unit Dergen.Chart.ArcDiagram;

{ TArcDiagramCtrl - arc diagram (Delphi 10.2) base sur Dergen.Chart.Struct / TGraphChart
  Items : noeuds alignes sur une ligne ; Links : arcs ponderes (AddLink(AFrom, ATo, AWeight, ...))
  NodeOrder : ordre des Items ou tri par degre ; ArcSide : arcs au-dessus, en dessous ou selon le sens
  Orientation : coHorizontal (noeuds sur une ligne, arcs au-dessus / en dessous) par defaut,
  coVertical (noeuds sur une colonne, arcs a gauche / a droite) ; asAbove = au-dessus ou a gauche
  Survol : Idx = noeud (Sub = 0) ou noeud de depart du lien (Sub = k + 1)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TArcNodeOrder = (noItems, noDegree);
  TArcSide = (asAbove, asBelow, asBoth);

  TArcItem = class(TChartItem)
  public
    constructor Create(ACollection: TCollection); override;
  end;

  TArcItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TArcItem;
    procedure SetItem(AIndex: Integer; AValue: TArcItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TArcItem;
    property Items[Index: Integer]: TArcItem read GetItem write SetItem; default;
  end;

  TArcDiagramCtrl = class(TGraphChart)
  private
    FItems: TArcItems;
    FNodeOrder: TArcNodeOrder;
    FArcSide: TArcSide;
    FOrientation: TChartOrientation;
    FLinkWidth, FLinkMaxWidth, FNodeSize: Integer;
    FPlot, FVP: TRectF;           // zone de trace ecran / zone virtuelle (u = le long des noeuds, v = travers)
    FBaseY, FScale, FMaxW: Single;
    FPos: TArray<Integer>;      // noeud -> position
    FOrder: TArray<Integer>;    // position -> noeud
    FDeg: TArray<Integer>;
    FWDeg: TArray<Double>;
    procedure SetItems(AValue: TArcItems);
    procedure SetNodeOrder(AValue: TArcNodeOrder);
    procedure SetArcSide(AValue: TArcSide);
    procedure SetOrientation(AValue: TChartOrientation);
    function Pt(AU, AValue: Single): TPointF;
    function NodePt(AIndex: Integer): TPointF;
    procedure SetLinkWidth(AValue: Integer);
    procedure SetLinkMaxWidth(AValue: Integer);
    procedure SetNodeSize(AValue: Integer);
    function NodeX(AIndex: Integer): Single;
    function LinkUp(AL: TChartLink): Boolean;
    function LinkColor(AL: TChartLink): TColor;
    function LinkStrokeWidth(AL: TChartLink): Single;
    procedure ArcPoints(AL: TChartLink; out AP: TArray<TPointF>);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure LinksChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TArcItem;
    { A = x, B = y, normalises 0..1 dans la zone du graphique }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Items: TArcItems read FItems write SetItems;
    property NodeOrder: TArcNodeOrder read FNodeOrder write SetNodeOrder default noItems;
    property ArcSide: TArcSide read FArcSide write SetArcSide default asAbove;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
    property LinkWidth: Integer read FLinkWidth write SetLinkWidth default 1;
    property LinkMaxWidth: Integer read FLinkMaxWidth write SetLinkMaxWidth default 6;
    property LinkOpacity default 60;
    property NodeSize: Integer read FNodeSize write SetNodeSize default 10;
    { alias harmonise (voir Alluvial, Sankey) }
    property NodeWidth: Integer read FNodeSize write SetNodeSize stored False;
    property RangeFormat;
    property RangeUnit;
  end;


implementation



{ TArcItem }

constructor TArcItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

{ TArcItems }

constructor TArcItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TArcItem);
end;

function TArcItems.Add: TArcItem;
begin
  Result := TArcItem(inherited Add);
end;

function TArcItems.GetItem(AIndex: Integer): TArcItem;
begin
  Result := TArcItem(inherited GetItem(AIndex));
end;

procedure TArcItems.SetItem(AIndex: Integer; AValue: TArcItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TArcDiagramCtrl }

constructor TArcDiagramCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TArcItems.Create(Self);
  FLinkWidth := 1;
  FLinkMaxWidth := 6;
  FLinkOpacity := 60;
  FNodeSize := 10;
  FOrientation := coHorizontal;
end;

destructor TArcDiagramCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TArcDiagramCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TArcDiagramCtrl.SetItems(AValue: TArcItems);
begin
  FItems.Assign(AValue);
end;

function TArcDiagramCtrl.AddItem(const ACaption: string; AColor: TColor): TArcItem;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TArcDiagramCtrl.SetNodeOrder(AValue: TArcNodeOrder);
begin
  FNodeOrder := AValue;
  Redraw;
end;

procedure TArcDiagramCtrl.SetArcSide(AValue: TArcSide);
begin
  FArcSide := AValue;
  Redraw;
end;

procedure TArcDiagramCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  Redraw;
end;

function TArcDiagramCtrl.Pt(AU, AValue: Single): TPointF;
begin
  if FOrientation = coVertical then Result := PointF(AValue, AU) else Result := PointF(AU, AValue);
end;

function TArcDiagramCtrl.NodePt(AIndex: Integer): TPointF;
begin
  Result := Pt(NodeX(AIndex), FBaseY);
end;

procedure TArcDiagramCtrl.SetLinkWidth(AValue: Integer);
begin
  FLinkWidth := EnsureRange(AValue, 1, 12);
  Redraw;
end;

procedure TArcDiagramCtrl.SetLinkMaxWidth(AValue: Integer);
begin
  FLinkMaxWidth := EnsureRange(AValue, 1, 24);
  Redraw;
end;

procedure TArcDiagramCtrl.SetNodeSize(AValue: Integer);
begin
  FNodeSize := EnsureRange(AValue, 3, 40);
  Redraw;
end;

procedure TArcDiagramCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TArcDiagramCtrl.LinksChanged;
begin
  FStaticDirty := True;
  inherited LinksChanged;
end;

{ ---- ordre et geometrie ---- }

procedure TArcDiagramCtrl.BeforeRender;
var
  N, K, I, J, T: Integer;
  L: TChartLink;
begin
  N := FItems.Count;
  SetLength(FDeg, N);
  SetLength(FWDeg, N);
  SetLength(FPos, N);
  SetLength(FOrder, N);
  for I := 0 to N - 1 do
  begin
    FDeg[I] := 0;
    FWDeg[I] := 0;
    FOrder[I] := I;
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
  if FNodeOrder = noDegree then
    for I := 1 to N - 1 do      // insertion stable, degre decroissant
    begin
      T := FOrder[I];
      J := I - 1;
      while (J >= 0) and (FWDeg[FOrder[J]] < FWDeg[T]) do
      begin
        FOrder[J + 1] := FOrder[J];
        Dec(J);
      end;
      FOrder[J + 1] := T;
    end;
  for I := 0 to N - 1 do
    FPos[FOrder[I]] := I;
end;

function TArcDiagramCtrl.NodeX(AIndex: Integer): Single;
var
  N: Integer;
  M: Single;
begin
  N := FItems.Count;
  M := FNodeSize;
  if N <= 1 then
    Result := (FVP.Left + FVP.Right) / 2
  else
    Result := FVP.Left + M + (FVP.Width - 2 * M) * FPos[AIndex] / (N - 1);
end;

function TArcDiagramCtrl.LinkUp(AL: TChartLink): Boolean;
begin
  case FArcSide of
    asAbove: Result := True;
    asBelow: Result := False;
  else
    Result := FPos[AL.FromIndex] < FPos[AL.ToIndex];
  end;
end;

procedure TArcDiagramCtrl.DoLayout;
var
  M, LabelH, MaxUp, MaxDown, R: Single;
  K, I, MaxTW: Integer;
  L: TChartLink;
begin
  M := BorderWidth + 6;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  if FOrientation = coVertical then
    FVP := RectF(FPlot.Top, FPlot.Left, FPlot.Bottom, FPlot.Right)
  else
    FVP := FPlot;
  if FOrientation = coVertical then
  begin
    MaxTW := 0;
    for I := 0 to FItems.Count - 1 do
      MaxTW := Max(MaxTW, FRenderer.TextWidth(FItems[I].DisplayName, Font));
    LabelH := MaxTW + 8;
  end
  else
    LabelH := FRenderer.TextHeight('Ag', Font) + 8;
  case FArcSide of
    asAbove: FBaseY := FVP.Bottom - LabelH - FNodeSize / 2;
    asBelow: FBaseY := FVP.Top + LabelH + FNodeSize / 2;
  else
    FBaseY := (FVP.Top + FVP.Bottom) / 2;
  end;
  MaxUp := FBaseY - FVP.Top - FNodeSize / 2;
  MaxDown := FVP.Bottom - FBaseY - FNodeSize / 2;
  if FArcSide = asBelow then MaxUp := 0;
  if FArcSide = asAbove then MaxDown := 0;
  FScale := 1;
  if Length(FPos) = FItems.Count then
    for K := 0 to Links.Count - 1 do
    begin
      L := Links[K];
      if not LinkValid(L) then Continue;
      R := Abs(NodeX(L.ToIndex) - NodeX(L.FromIndex)) / 2;
      if LinkUp(L) then
        FScale := Min(FScale, MaxUp / Max(R, 1))
      else
        FScale := Min(FScale, MaxDown / Max(R, 1));
    end;
  FScale := Max(FScale, 0.05);
end;

function TArcDiagramCtrl.LinkColor(AL: TChartLink): TColor;
begin
  if AL.Color <> clNone then Result := AL.Color else Result := FItems[AL.FromIndex].Color;
end;

function TArcDiagramCtrl.LinkStrokeWidth(AL: TChartLink): Single;
begin
  Result := FLinkWidth + (FLinkMaxWidth - FLinkWidth) * AL.Weight / Max(FMaxW, 0.0001);
end;

procedure TArcDiagramCtrl.ArcPoints(AL: TChartLink; out AP: TArray<TPointF>);
const
  Steps = 40;
var
  I: Integer;
  X1, X2, CX, RX, RY, T, Sg: Single;
begin
  X1 := NodeX(AL.FromIndex);
  X2 := NodeX(AL.ToIndex);
  CX := (X1 + X2) / 2;
  RX := (X2 - X1) / 2;           // signe : depart a gauche si > 0
  RY := Abs(RX) * FScale;
  if LinkUp(AL) then Sg := -1 else Sg := 1;
  SetLength(AP, Steps + 1);
  for I := 0 to Steps do
  begin
    T := Pi * I / Steps;
    AP[I] := Pt(CX - RX * Cos(T), FBaseY + Sg * RY * Sin(T));
  end;
end;

{ ---- dessin ---- }

procedure TArcDiagramCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, I, TH, MaxTW, Step: Integer;
  Spacing: Single;
  L: TChartLink;
  P: TArray<TPointF>;
  Txt: string;
  NR: Single;
  Q1, Q2, Q: TPointF;
  W: Integer;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  Q1 := Pt(FVP.Left, FBaseY);
  Q2 := Pt(FVP.Right, FBaseY);
  ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(ColorGrid, 1, 200));
  for K := 0 to Links.Count - 1 do
  begin
    L := Links[K];
    if not LinkValid(L) then Continue;
    ArcPoints(L, P);
    ARenderer.Polyline(P, ChartStroke(LinkColor(L), LinkStrokeWidth(L), Round(FLinkOpacity * 2.55)));
  end;
  NR := FNodeSize / 2;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      Q := NodePt(I);
      ARenderer.Ellipse(Q.X, Q.Y, NR, NR, ChartFill(FItems[I].Color), ChartStroke(Color, 1.5));
    end;
  if ShowItemLabels and (FItems.Count > 0) then
  begin
    TH := ARenderer.TextHeight('Ag', Font);
    MaxTW := 0;
    for I := 0 to FItems.Count - 1 do
      MaxTW := Max(MaxTW, ARenderer.TextWidth(FItems[I].DisplayName, Font));
    if FItems.Count > 1 then
      Spacing := (FVP.Width - 2 * FNodeSize) / (FItems.Count - 1)
    else
      Spacing := MaxTW + 10;
    if FOrientation = coVertical then
      Step := Max(1, Ceil((TH + 2) / Max(Spacing, 1)))
    else
      Step := Max(1, Ceil((MaxTW + 6) / Max(Spacing, 1)));
    for I := 0 to FItems.Count - 1 do
    begin
      if (FPos[I] mod Step <> 0) or not FItems[I].Visible then Continue;
      Txt := FItems[I].DisplayName;
      W := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coVertical then
      begin
        if FArcSide = asBelow then
          ARenderer.LabelText(FBaseY - NR - 4 - W, NodeX(I) - TH / 2, Txt, Font, Font.Color)
        else
          ARenderer.LabelText(FBaseY + NR + 4, NodeX(I) - TH / 2, Txt, Font, Font.Color);
      end
      else if FArcSide = asBelow then
        ARenderer.LabelText(NodeX(I) - W / 2, FBaseY - NR - 4 - TH, Txt, Font, Font.Color)
      else
        ARenderer.LabelText(NodeX(I) - W / 2, FBaseY + NR + 4, Txt, Font, Font.Color);
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

procedure TArcDiagramCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, K, Idx, Sub: Integer;
  L: TChartLink;
  P: TArray<TPointF>;
  St: TChartStroke;
  NR: Single;
begin
  if Length(FPos) <> FItems.Count then Exit;
  NR := FNodeSize / 2 + 2;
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
    St := ChartStroke(ColorSelection, 2.5);
    if Sub > 0 then
    begin
      if (Sub - 1 < Links.Count) and LinkValid(Links[Sub - 1]) then
      begin
        ArcPoints(Links[Sub - 1], P);
        ARenderer.Polyline(P, ChartStroke(ColorSelection, LinkStrokeWidth(Links[Sub - 1]) + 1.5));
      end;
    end
    else
    begin
      for K := 0 to Links.Count - 1 do
      begin
        L := Links[K];
        if LinkValid(L) and ((L.FromIndex = Idx) or (L.ToIndex = Idx)) then
        begin
          ArcPoints(L, P);
          ARenderer.Polyline(P, St);
        end;
      end;
      ARenderer.Ellipse(NodePt(Idx).X, NodePt(Idx).Y, NR, NR, NoFill, St);
    end;
  end;
end;

{ ---- survol ---- }

function TArcDiagramCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, K, J: Integer;
  L: TChartLink;
  P: TArray<TPointF>;
  D, Best, Tol: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if Length(FPos) <> FItems.Count then Exit;
  for I := FItems.Count - 1 downto 0 do
    if FItems[I].Visible and (Sqr(AX - NodePt(I).X) + Sqr(AY - NodePt(I).Y) <= Sqr(FNodeSize / 2 + 3)) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  Best := 1E12;
  for K := 0 to Links.Count - 1 do
  begin
    L := Links[K];
    if not LinkValid(L) then Continue;
    ArcPoints(L, P);
    Tol := Max(4, LinkStrokeWidth(L) / 2 + 2);
    for J := 0 to High(P) do
    begin
      D := Sqrt(Sqr(AX - P[J].X) + Sqr(AY - P[J].Y));
      if (D <= Tol) and (D < Best) then
      begin
        Best := D;
        AIdx := L.FromIndex;
        ASub := K + 1;
        Result := True;
      end;
    end;
  end;
end;

function TArcDiagramCtrl.HoverText(AIdx, ASub: Integer): string;
var
  L: TChartLink;
begin
  if (ASub > 0) and (ASub - 1 < Links.Count) then
  begin
    L := Links[ASub - 1];
    Result := FItems[L.FromIndex].DisplayName + ' - ' + FItems[L.ToIndex].DisplayName +
      ' : ' + FormatValue(L.Weight);
    if L.Caption <> '' then Result := L.Caption + ' (' + Result + ')';
  end
  else
  begin
    Result := FItems[AIdx].DisplayName;
    if AIdx < Length(FWDeg) then
      Result := Result + ' : ' + FormatValue(FWDeg[AIdx]) + ' (' + IntToStr(FDeg[AIdx]) + ' links)';
  end;
end;

function TArcDiagramCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
