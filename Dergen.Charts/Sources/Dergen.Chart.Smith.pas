{******************************************************************************
 * Dergen.Chart.Smith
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
unit Dergen.Chart.Smith;

{ TSmithCtrl - abaque de Smith (Delphi 10.2), base sur Dergen.Chart.Base
  Impedances et coefficients de reflexion en radiofrequence : cercles de resistance constante et arcs de reactance
  constante dans le disque unite
  Items : series de points (TScatterSeries) ; AddItem(ACaption, AColor) puis AddPoint(X, Y, Libelle)
          InputMode = smImpedance : X = resistance normalisee r, Y = reactance normalisee x (z = r + jx, defaut)
          InputMode = smReflection : X = partie reelle, Y = partie imaginaire du coefficient de reflexion
  ConnectPoints : relie les points d'une serie (balayage en frequence)
  MarkerSize / FillOpacity : taille des marqueurs, transparence ; ShowItemLabels : libelle du point
  ShowTicks : cercles, arcs et graduations
  Orientation : coHorizontal (defaut, axe reel horizontal) ou coVertical (abaque tourne d'un quart de tour)
  Survol : Idx = serie, Sub = indice du point (impedance, module du coefficient, ROS) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Scatter;

type
  TSmithInput = (siImpedance, siReflection);

  TSmithCtrl = class(TChartBase)
  private
    FItems: TScatterItems;
    FInputMode: TSmithInput;
    FConnect: Boolean;
    FMarkerSize, FFillOpacity: Integer;
    FOrientation: TChartOrientation;
    FCx, FCy, FR: Single;
    procedure SetItems(AValue: TScatterItems);
    procedure SetInputMode(AValue: TSmithInput);
    procedure SetConnect(AValue: Boolean);
    procedure SetMarkerSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetOrientation(AValue: TChartOrientation);
    function ToScreen(const ARe, AIm: Double): TPointF;
    procedure GammaOf(AK, AP: Integer; out ARe, AIm: Double);
    function PointOf(AK, AP: Integer): TPointF;
    procedure DrawArcX(ARenderer: TChartRenderer; const AX: Double);
    procedure DrawGrid(ARenderer: TChartRenderer);
    procedure DrawPointLabels(ARenderer: TChartRenderer);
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
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TScatterSeries;
  published
    property Items: TScatterItems read FItems write SetItems;
    property InputMode: TSmithInput read FInputMode write SetInputMode default siImpedance;
    property ConnectPoints: Boolean read FConnect write SetConnect default True;
    property MarkerSize: Integer read FMarkerSize write SetMarkerSize default 8;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 70;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
  end;

implementation

const
  GridValues: array[0..4] of Double = (0.2, 0.5, 1, 2, 5);

constructor TSmithCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TScatterItems.Create(Self);
  FOrientation := coHorizontal;
  FConnect := True;
  FMarkerSize := 8;
  FFillOpacity := 70;
  Width := 440;
  Height := 440;
end;

destructor TSmithCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TSmithCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TSmithCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TSmithCtrl.SetItems(AValue: TScatterItems);
begin
  FItems.Assign(AValue);
end;

function TSmithCtrl.AddItem(const ACaption: string; AColor: TColor): TScatterSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TSmithCtrl.SetInputMode(AValue: TSmithInput);
begin
  FInputMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSmithCtrl.SetConnect(AValue: Boolean);
begin
  FConnect := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSmithCtrl.SetMarkerSize(AValue: Integer);
begin
  FMarkerSize := EnsureRange(AValue, 3, 40);
  FStaticDirty := True;
  Redraw;
end;

procedure TSmithCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  FStaticDirty := True;
  Redraw;
end;

procedure TSmithCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TSmithCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 34;
  FCx := (AreaLeft + AreaRight) / 2;
  FCy := FTitleH + (ClientHeight - FTitleH) / 2;
  FR := Min(AreaRight - AreaLeft, ClientHeight - FTitleH) / 2 - M;
  if FR < 20 then FR := 20;
end;

{ coefficient de reflexion (partie reelle, imaginaire) -> pixels }
function TSmithCtrl.ToScreen(const ARe, AIm: Double): TPointF;
begin
  if FOrientation = coHorizontal then
    Result := PointF(FCx + ARe * FR, FCy - AIm * FR)
  else
    Result := PointF(FCx + AIm * FR, FCy + ARe * FR);
end;

{ coefficient de reflexion du point AP de la serie AK }
procedure TSmithCtrl.GammaOf(AK, AP: Integer; out ARe, AIm: Double);
var
  R, X, D: Double;
begin
  R := FItems[AK][AP].X;
  X := FItems[AK][AP].Y;
  if FInputMode = siReflection then
  begin
    ARe := R;
    AIm := X;
    Exit;
  end;
  D := Sqr(R + 1) + Sqr(X);
  if D < 1E-12 then D := 1E-12;
  ARe := (Sqr(R) + Sqr(X) - 1) / D;
  AIm := 2 * X / D;
end;

function TSmithCtrl.PointOf(AK, AP: Integer): TPointF;
var
  Re, Im: Double;
begin
  GammaOf(AK, AP, Re, Im);
  Result := ToScreen(Re, Im);
end;

{ arc de reactance constante AX : cercle de centre (1, 1/x), rayon 1/|x|, limite au disque unite }
procedure TSmithCtrl.DrawArcX(ARenderer: TChartRenderer; const AX: Double);
const
  Steps = 360;
var
  I, N: Integer;
  T, Rho, Re, Im, D: Double;
  Run: TArray<TPointF>;
begin
  Rho := 1 / Abs(AX);
  SetLength(Run, Steps + 1);
  N := 0;
  for I := 0 to Steps do
  begin
    T := 2 * Pi * I / Steps;
    Re := 1 + Rho * Cos(T);
    Im := 1 / AX + Rho * Sin(T);
    D := Sqrt(Sqr(Re) + Sqr(Im));
    if D <= 1.004 then
    begin
      if D > 1 then
      begin
        Re := Re / D;
        Im := Im / D;
      end;
      Run[N] := ToScreen(Re, Im);
      Inc(N);
    end
    else
    begin
      if N >= 2 then ARenderer.Polyline(Copy(Run, 0, N), ChartStroke(ColorGrid, 1));
      N := 0;
    end;
  end;
  if N >= 2 then ARenderer.Polyline(Copy(Run, 0, N), ChartStroke(ColorGrid, 1));
end;

procedure TSmithCtrl.DrawGrid(ARenderer: TChartRenderer);
var
  I, S, TW, TH: Integer;
  V, Re, Im, M: Double;
  C, Q: TPointF;
  Txt: string;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  { axe reel }
  Q := ToScreen(-1, 0);
  C := ToScreen(1, 0);
  ARenderer.Line(Q.X, Q.Y, C.X, C.Y, ChartStroke(ColorGrid, 1));
  for I := 0 to High(GridValues) do
  begin
    V := GridValues[I];
    { resistance constante : cercle de centre (r / (1 + r), 0), rayon 1 / (1 + r) }
    C := ToScreen(V / (1 + V), 0);
    ARenderer.Ellipse(C.X, C.Y, FR / (1 + V), FR / (1 + V), NoFill, ChartStroke(ColorGrid, 1));
    Txt := FormatFloat('0.#', V);
    TW := ARenderer.TextWidth(Txt, Font);
    C := ToScreen((V - 1) / (V + 1), 0);
    if FOrientation = coHorizontal then
      ARenderer.LabelText(C.X - TW / 2, C.Y - TH - 1, Txt, Font, Font.Color)
    else
      ARenderer.LabelText(C.X + 3, C.Y - TH / 2, Txt, Font, Font.Color);
    for S := -1 to 1 do
    begin
      if S = 0 then Continue;
      DrawArcX(ARenderer, S * V);
      { reactance : etiquette sur le cercle exterieur }
      M := 1 + Sqr(V);
      Re := (Sqr(V) - 1) / M;
      Im := S * 2 * V / M;
      Q := ToScreen(Re * 1.09, Im * 1.09);
      Txt := FormatFloat('0.#', S * V);
      TW := ARenderer.TextWidth(Txt, Font);
      ARenderer.LabelText(Q.X - TW / 2, Q.Y - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TSmithCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, I: Integer;
  C: TPointF;
  P: TArray<TPointF>;
  Col: TColor;
begin
  inherited PaintStatic(ARenderer);
  ARenderer.Ellipse(FCx, FCy, FR, FR, ChartFill(ColorBackCenter), NoStroke);
  if ShowTicks then DrawGrid(ARenderer);
  ARenderer.Ellipse(FCx, FCy, FR, FR, NoFill, ChartStroke(ColorBorder, 1.5));
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    Col := FItems[K].Color;
    if FConnect and (FItems[K].DataCount >= 2) then
    begin
      SetLength(P, FItems[K].DataCount);
      for I := 0 to High(P) do
        P[I] := PointOf(K, I);
      ARenderer.Polyline(P, ChartStroke(Col, 1.8, 200));
    end;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      C := PointOf(K, I);
      DrawMarker(ARenderer, msCircle, C.X, C.Y, FMarkerSize, Col, ChartBlend(Col, clBlack, 0.3),
        Round(FFillOpacity * 2.55));
    end;
  end;
  if ShowItemLabels then DrawPointLabels(ARenderer);
end;

{ libelles des points apres tous les marqueurs : 8 positions possibles autour du point pour rester dans la
  zone et ne chevaucher ni marqueur ni libelle deja pose ; sinon le libelle est omis }
procedure TSmithCtrl.DrawPointLabels(ARenderer: TChartRenderer);
var
  K, I, S, NU, TH, TW: Integer;
  C: TPointF;
  M: Single;
  Used: TArray<TRectF>;
  R, Best: TRectF;
  Found: Boolean;

  function IsFree(const ARect: TRectF): Boolean;
  var
    J: Integer;
  begin
    Result := (ARect.Left >= AreaLeft) and (ARect.Right <= AreaRight) and (ARect.Top >= FTitleH) and
      (ARect.Bottom <= ClientHeight);
    for J := 0 to NU - 1 do
      if Result and (ARect.Left < Used[J].Right) and (ARect.Right > Used[J].Left) and
         (ARect.Top < Used[J].Bottom) and (ARect.Bottom > Used[J].Top) then
        Result := False;
  end;

begin
  TH := ARenderer.TextHeight('Ag', Font);
  M := FMarkerSize / 2 + 1;
  NU := 0;
  for K := 0 to FItems.Count - 1 do
    if FItems[K].Visible then Inc(NU, FItems[K].DataCount);
  SetLength(Used, NU + NU);
  NU := 0;
  for K := 0 to FItems.Count - 1 do        // les marqueurs sont des obstacles
    if FItems[K].Visible then
      for I := 0 to FItems[K].DataCount - 1 do
      begin
        C := PointOf(K, I);
        Used[NU] := RectF(C.X - M, C.Y - M, C.X + M, C.Y + M);
        Inc(NU);
      end;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    for I := 0 to FItems[K].DataCount - 1 do
    begin
      if FItems[K][I].Caption = '' then Continue;
      C := PointOf(K, I);
      TW := ARenderer.TextWidth(FItems[K][I].Caption, Font);
      Found := False;
      Best := RectF(0, 0, 0, 0);
      for S := 0 to 7 do
      begin
        case S of
          0: R := RectF(C.X + M + 3, C.Y - TH / 2, C.X + M + 3 + TW, C.Y + TH / 2);                // droite
          1: R := RectF(C.X - M - 3 - TW, C.Y - TH / 2, C.X - M - 3, C.Y + TH / 2);                // gauche
          2: R := RectF(C.X - TW / 2, C.Y - M - 2 - TH, C.X + TW / 2, C.Y - M - 2);                // dessus
          3: R := RectF(C.X - TW / 2, C.Y + M + 2, C.X + TW / 2, C.Y + M + 2 + TH);                // dessous
          4: R := RectF(C.X + M, C.Y - M - TH, C.X + M + TW, C.Y - M);                             // haut droite
          5: R := RectF(C.X + M, C.Y + M, C.X + M + TW, C.Y + M + TH);                             // bas droite
          6: R := RectF(C.X - M - TW, C.Y - M - TH, C.X - M, C.Y - M);                             // haut gauche
        else
          R := RectF(C.X - M - TW, C.Y + M, C.X - M, C.Y + M + TH);                                // bas gauche
        end;
        if IsFree(R) then
        begin
          Best := R;
          Found := True;
          Break;
        end;
      end;
      if not Found then Continue;          // pas de place : libelle omis (visible au survol)
      ARenderer.LabelText(Best.Left, Best.Top, FItems[K][I].Caption, Font, Font.Color);
      Used[NU] := RectF(Best.Left, Best.Top, Best.Left + TW, Best.Top + TH);
      Inc(NU);
    end;
  end;
end;

procedure TSmithCtrl.PaintDynamic(ARenderer: TChartRenderer);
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
    C := PointOf(G, P);
    ARenderer.Ellipse(C.X, C.Y, FMarkerSize / 2 + 3, FMarkerSize / 2 + 3, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TSmithCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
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
      C := PointOf(K, I);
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

function TSmithCtrl.HoverText(AIdx, ASub: Integer): string;
var
  Re, Im, Mag: Double;
begin
  GammaOf(AIdx, ASub, Re, Im);
  Mag := Sqrt(Sqr(Re) + Sqr(Im));
  Result := FItems[AIdx].DisplayName;
  if FItems[AIdx][ASub].Caption <> '' then Result := Result + ' - ' + FItems[AIdx][ASub].Caption;
  if FInputMode = siImpedance then
    Result := Result + ' : z = ' + FormatFloat('0.###', FItems[AIdx][ASub].X) + ' + j' +
      FormatFloat('0.###', FItems[AIdx][ASub].Y) + ' ;'
  else
    Result := Result + ' :';
  Result := Result + ' |G| = ' + FormatFloat('0.###', Mag);
  if Mag < 1 then Result := Result + ' ; ROS = ' + FormatFloat('0.##', (1 + Mag) / (1 - Mag));
end;

end.
