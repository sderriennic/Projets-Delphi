{******************************************************************************
 * Dergen.Chart.Ternary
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
unit Dergen.Chart.Ternary;

{ TTernaryCtrl - diagramme ternaire (Delphi 10.2), base sur Dergen.Chart.Base
  Un point = trois composantes (A, B, C) dont seule la proportion compte : A + B + C est ramene a 100 %
  Items : series de points (TBubbleSeries) ; AddItem(ACaption, AColor) puis AddPoint(A, B, C, Libelle)
          (X = A, Y = B, Taille = C ; un point de somme nulle est ignore)
  LabelA, LabelB, LabelC : noms des trois sommets (defaut 'A', 'B', 'C')
  GridCount  : nombre de divisions de la grille (defaut 5 = tous les 20 %) ; ShowTicks affiche grille et graduations
  MarkerSize / FillOpacity : taille des marqueurs, transparence
  ShowItemLabels : libelle du point a cote du marqueur
  Orientation : coVertical (A en haut, B a gauche, C a droite) ou coHorizontal (A a gauche)
  Survol : Idx = serie, Sub = indice du point }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Bubble;

type
  TTernaryCtrl = class(TChartBase)
  private
    FItems: TBubbleItems;
    FLabelA, FLabelB, FLabelC: string;
    FGridCount, FMarkerSize, FFillOpacity: Integer;
    FOrientation: TChartOrientation;
    FVA, FVB, FVC: TPointF;
    procedure SetItems(AValue: TBubbleItems);
    procedure SetLabelA(const AValue: string);
    procedure SetLabelB(const AValue: string);
    procedure SetLabelC(const AValue: string);
    procedure SetGridCount(AValue: Integer);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetOrientation(AValue: TChartOrientation);
    function Bary(AA, AB, AC: Double): TPointF;
    function PointOf(AK, AP: Integer; out APt: TPointF): Boolean;
    function Outward(const AP: TPointF; ADist: Single): TPointF;
    procedure DrawGrid(ARenderer: TChartRenderer);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TBubbleSeries;
  published
    property Items: TBubbleItems read FItems write SetItems;
    property LabelA: string read FLabelA write SetLabelA;
    property LabelB: string read FLabelB write SetLabelB;
    property LabelC: string read FLabelC write SetLabelC;
    property GridCount: Integer read FGridCount write SetGridCount default 5;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 9;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 70;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
  end;

implementation

constructor TTernaryCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TBubbleItems.Create(Self);
  FLabelA := 'A';
  FLabelB := 'B';
  FLabelC := 'C';
  FGridCount := 5;
  FMarkerSize := 9;
  FFillOpacity := 70;
  Width := 400;
  Height := 360;
end;

destructor TTernaryCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TTernaryCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TTernaryCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TTernaryCtrl.SetItems(AValue: TBubbleItems);
begin
  FItems.Assign(AValue);
end;

function TTernaryCtrl.AddItem(const ACaption: string; AColor: TColor): TBubbleSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TTernaryCtrl.SetLabelA(const AValue: string);
begin
  FLabelA := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TTernaryCtrl.SetLabelB(const AValue: string);
begin
  FLabelB := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TTernaryCtrl.SetLabelC(const AValue: string);
begin
  FLabelC := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TTernaryCtrl.SetGridCount(AValue: Integer);
begin
  FGridCount := EnsureRange(AValue, 2, 20);
  FStaticDirty := True;
  Redraw;
end;

procedure TTernaryCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 40);
  FStaticDirty := True;
  Redraw;
end;

procedure TTernaryCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  FStaticDirty := True;
  Redraw;
end;

procedure TTernaryCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TTernaryCtrl.DoLayout;
var
  L, T, R, B, S, H, CX, CY: Single;
begin
  L := AreaLeft + 40;
  R := AreaRight - 40;
  T := FTitleH + 30;
  B := ClientHeight - 36;
  CX := (L + R) / 2;
  CY := (T + B) / 2;
  if FOrientation = coVertical then
  begin
    S := Min(R - L, (B - T) / 0.8660254);
    H := S * 0.8660254;
    FVA := PointF(CX, CY - H / 2);
    FVB := PointF(CX - S / 2, CY + H / 2);
    FVC := PointF(CX + S / 2, CY + H / 2);
  end
  else
  begin
    S := Min(B - T, (R - L) / 0.8660254);
    H := S * 0.8660254;
    FVA := PointF(CX - H / 2, CY);
    FVB := PointF(CX + H / 2, CY + S / 2);
    FVC := PointF(CX + H / 2, CY - S / 2);
  end;
end;

{ point de coordonnees barycentriques (AA, AB, AC) ; somme quelconque }
function TTernaryCtrl.Bary(AA, AB, AC: Double): TPointF;
var
  S: Double;
begin
  S := AA + AB + AC;
  if S <= 0 then S := 1;
  Result := PointF((AA * FVA.X + AB * FVB.X + AC * FVC.X) / S, (AA * FVA.Y + AB * FVB.Y + AC * FVC.Y) / S);
end;

function TTernaryCtrl.PointOf(AK, AP: Integer; out APt: TPointF): Boolean;
var
  P: TBubblePoint;
begin
  P := FItems[AK][AP];
  Result := (P.X >= 0) and (P.Y >= 0) and (P.Size >= 0) and (P.X + P.Y + P.Size > 0);
  if Result then APt := Bary(P.X, P.Y, P.Size) else APt := PointF(0, 0);
end;

{ point decale de ADist pixels vers l'exterieur du triangle }
function TTernaryCtrl.Outward(const AP: TPointF; ADist: Single): TPointF;
var
  CX, CY, D: Single;
begin
  CX := (FVA.X + FVB.X + FVC.X) / 3;
  CY := (FVA.Y + FVB.Y + FVC.Y) / 3;
  D := Sqrt(Sqr(AP.X - CX) + Sqr(AP.Y - CY));
  if D < 1E-6 then D := 1;
  Result := PointF(AP.X + (AP.X - CX) / D * ADist, AP.Y + (AP.Y - CY) / D * ADist);
end;

procedure TTernaryCtrl.DrawGrid(ARenderer: TChartRenderer);
var
  I, TW, TH: Integer;
  F: Double;
  P0, P1, Q: TPointF;
  Txt: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 1 to FGridCount - 1 do
  begin
    F := I / FGridCount;
    Txt := IntToStr(Round(F * 100));
    TW := ARenderer.TextWidth(Txt, Font);
    { A = F : de l'arete AB a l'arete AC }
    P0 := Bary(F, 1 - F, 0);
    P1 := Bary(F, 0, 1 - F);
    ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(ColorGrid, 1));
    Q := Outward(P0, 10);
    ARenderer.LabelText(Q.X - TW / 2, Q.Y - TH / 2, Txt, Font, Font.Color);
    { B = F : de l'arete BC a l'arete BA }
    P0 := Bary(0, F, 1 - F);
    P1 := Bary(1 - F, F, 0);
    ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(ColorGrid, 1));
    Q := Outward(P0, 10);
    ARenderer.LabelText(Q.X - TW / 2, Q.Y - TH / 2, Txt, Font, Font.Color);
    { C = F : de l'arete CA a l'arete CB }
    P0 := Bary(1 - F, 0, F);
    P1 := Bary(0, 1 - F, F);
    ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(ColorGrid, 1));
    Q := Outward(P0, 10);
    ARenderer.LabelText(Q.X - TW / 2, Q.Y - TH / 2, Txt, Font, Font.Color);
  end;
end;

procedure TTernaryCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, I, TW, TH: Integer;
  C, Q: TPointF;
  Col: TColor;
begin
  inherited PaintStatic(ARenderer);
  TH := ARenderer.TextHeight('Ag', Font);
  ARenderer.Polygon([FVA, FVB, FVC], ChartFill(ColorBackCenter), NoStroke);
  if ShowTicks then DrawGrid(ARenderer);
  ARenderer.Polygon([FVA, FVB, FVC], NoFill, ChartStroke(ColorBorder, 1.5));
  { sommets }
  Q := Outward(FVA, 16);
  TW := ARenderer.TextWidth(FLabelA, Font);
  ARenderer.LabelText(Q.X - TW / 2, Q.Y - TH / 2, FLabelA, Font, Font.Color);
  Q := Outward(FVB, 16);
  TW := ARenderer.TextWidth(FLabelB, Font);
  ARenderer.LabelText(Q.X - TW / 2, Q.Y - TH / 2, FLabelB, Font, Font.Color);
  Q := Outward(FVC, 16);
  TW := ARenderer.TextWidth(FLabelC, Font);
  ARenderer.LabelText(Q.X - TW / 2, Q.Y - TH / 2, FLabelC, Font, Font.Color);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    Col := FItems[K].Color;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      if not PointOf(K, I, C) then Continue;
      DrawMarker(ARenderer, msCircle, C.X, C.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3),
        Round(FFillOpacity * 2.55));
      if ShowItemLabels and (FItems[K][I].Caption <> '') then
        ARenderer.LabelText(C.X + FMarkerSize / 2 + 3, C.Y - TH / 2, FItems[K][I].Caption, Font, Font.Color);
    end;
  end;
end;

procedure TTernaryCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G, P: Integer;
  C: TPointF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then
    begin
      G := FSelIdx;
      P := FSelSub;
    end
    else
    begin
      G := FHoverIdx;
      P := FHoverSub;
    end;
    if (G < 0) or (G >= FItems.Count) or (P < 0) or (P >= FItems[G].DataCount) then Continue;
    if not PointOf(G, P, C) then Continue;
    ARenderer.Ellipse(C.X, C.Y, FMarkerSize / 2 + 3, FMarkerSize / 2 + 3, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TTernaryCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  K, I: Integer;
  C: TPointF;
  D, Best: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  Best := Sqr(FMarkerSize / 2 + 4);
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      if not PointOf(K, I, C) then Continue;
      D := Sqr(AX - C.X) + Sqr(AY - C.Y);
      if D <= Best then
      begin
        Best := D;
        AIdx := K;
        ASub := I;
        Result := True;
      end;
    end;
  end;
end;

function TTernaryCtrl.HoverText(AIdx, ASub: Integer): string;
var
  P: TBubblePoint;
  S: Double;
begin
  P := FItems[AIdx][ASub];
  S := P.X + P.Y + P.Size;
  if S <= 0 then S := 1;
  Result := FItems[AIdx].DisplayName;
  if P.Caption <> '' then Result := Result + ' - ' + P.Caption;
  Result := Result + ' : ' + FLabelA + ' ' + FormatFloat('0.#', P.X / S * 100) + ' %, ' +
    FLabelB + ' ' + FormatFloat('0.#', P.Y / S * 100) + ' %, ' + FLabelC + ' ' + FormatFloat('0.#', P.Size / S * 100) + ' %';
end;

end.
