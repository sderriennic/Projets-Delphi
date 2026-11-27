{******************************************************************************
 * Dergen.Chart.Icicle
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
unit Dergen.Chart.Icicle;

{ TIcicleCtrl - icicle chart / flame graph (Delphi 10.2) base sur Dergen.Chart.Struct / TTreeChart
  Items : noeuds (ParentIndex = -1 pour une racine, Value pour les feuilles)
  Une ligne par niveau, largeur proportionnelle a la somme des feuilles
  IcicleStyle : isIcicle (racine au debut) ou isFlame (racine a la fin, flame graph)
  Orientation : coVertical (niveaux de haut en bas / de bas en haut) ou coHorizontal
              (niveaux de gauche a droite / de droite a gauche)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TIcicleStyle = (isIcicle, isFlame);

  TIcicleCtrl = class(TTreeChart)
  private
    FStyle: TIcicleStyle;
    FOrientation: TChartOrientation;
    FRowHeight, FDepthLimit, FFillOpacity: Integer;
    FColorMode: TTreeColorMode;
    FShadeByDepth, FShowPercent, FWarmColors: Boolean;
    FF0, FF1: TArray<Double>;
    FTotal: Double;
    FPlot: TRectF;
    procedure SetStyle(AValue: TIcicleStyle);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetRowHeight(AValue: Integer);
    procedure SetDepthLimit(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetColorMode(AValue: TTreeColorMode);
    procedure SetShadeByDepth(AValue: Boolean);
    procedure SetShowPercent(AValue: Boolean);
    procedure SetWarmColors(AValue: Boolean);
    procedure Subdivide(AParent: Integer; A0, A1: Double);
    function Rows: Integer;
    function RowH: Single;
    function NodeVisible(AIndex: Integer): Boolean;
    function NodeRect(AIndex: Integer): TRectF;
    function NodeFill(AIndex: Integer): TColor;
    function FitText(ARenderer: TChartRenderer; const AText: string; AMaxW: Single): string;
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
    property IcicleStyle: TIcicleStyle read FStyle write SetStyle default isIcicle;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
    property RowHeight: Integer read FRowHeight write SetRowHeight default 24;
    property DepthLimit: Integer read FDepthLimit write SetDepthLimit default 0;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 90;
    property ColorMode: TTreeColorMode read FColorMode write SetColorMode default tcInherit;
    property ShadeByDepth: Boolean read FShadeByDepth write SetShadeByDepth default True;
    property ShowPercent: Boolean read FShowPercent write SetShowPercent default False;
    property WarmColors: Boolean read FWarmColors write SetWarmColors default False;
    property RangeFormat;
    property RangeUnit;
  end;


implementation


constructor TIcicleCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRowHeight := 24;
  FFillOpacity := 90;
  FColorMode := tcInherit;
  FShadeByDepth := True;
end;

procedure TIcicleCtrl.SetStyle(AValue: TIcicleStyle);
begin
  FStyle := AValue;
  Redraw;
end;

procedure TIcicleCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  Redraw;
end;

procedure TIcicleCtrl.SetRowHeight(AValue: Integer);
begin
  FRowHeight := EnsureRange(AValue, 0, 100);
  Redraw;
end;

procedure TIcicleCtrl.SetDepthLimit(AValue: Integer);
begin
  FDepthLimit := EnsureRange(AValue, 0, 64);
  Redraw;
end;

procedure TIcicleCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TIcicleCtrl.SetColorMode(AValue: TTreeColorMode);
begin
  FColorMode := AValue;
  Redraw;
end;

procedure TIcicleCtrl.SetShadeByDepth(AValue: Boolean);
begin
  FShadeByDepth := AValue;
  Redraw;
end;

procedure TIcicleCtrl.SetShowPercent(AValue: Boolean);
begin
  FShowPercent := AValue;
  Redraw;
end;

procedure TIcicleCtrl.SetWarmColors(AValue: Boolean);
begin
  FWarmColors := AValue;
  Redraw;
end;

{ ---- disposition ---- }

procedure TIcicleCtrl.Subdivide(AParent: Integer; A0, A1: Double);
var
  K, C: Integer;
  Tot, Cur, W: Double;
  Ch: TArray<Integer>;
begin
  Ch := FChildren[AParent];
  Tot := 0;
  for K := 0 to High(Ch) do
    Tot := Tot + FSub[Ch[K]];
  Cur := A0;
  for K := 0 to High(Ch) do
  begin
    C := Ch[K];
    if Tot > 0 then W := (A1 - A0) * FSub[C] / Tot else W := 0;
    FF0[C] := Cur;
    FF1[C] := Cur + W;
    Subdivide(C, Cur, Cur + W);
    Cur := Cur + W;
  end;
end;

procedure TIcicleCtrl.TreeChanged;
var
  N, K: Integer;
begin
  N := ItemsCollection.Count;
  SetLength(FF0, N);
  SetLength(FF1, N);
  for K := 0 to N - 1 do
  begin
    FF0[K] := 0;
    FF1[K] := 0;
  end;
  FTotal := 0;
  for K := 0 to High(FChildren[N]) do
    FTotal := FTotal + FSub[FChildren[N][K]];
  Subdivide(N, 0, 1);
end;

procedure TIcicleCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 6;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
end;

function TIcicleCtrl.Rows: Integer;
begin
  if (FDepthLimit > 0) and (FDepthLimit - 1 < FMaxDepth) then
    Result := FDepthLimit
  else
    Result := FMaxDepth + 1;
end;

function TIcicleCtrl.RowH: Single;
begin
  if FOrientation = coVertical then
    Result := FPlot.Height / Max(Rows, 1)
  else
    Result := FPlot.Width / Max(Rows, 1);
  if (FRowHeight > 0) and (FRowHeight < Result) then Result := FRowHeight;
end;

function TIcicleCtrl.NodeVisible(AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(FF0)) and FActive[AIndex] and (FDepth[AIndex] < Rows) and (FF1[AIndex] > FF0[AIndex]);
end;

function TIcicleCtrl.NodeRect(AIndex: Integer): TRectF;
var
  RH, P0: Single;
begin
  RH := RowH;
  if FOrientation = coVertical then
  begin
    if FStyle = isIcicle then
      P0 := FPlot.Top + FDepth[AIndex] * RH
    else
      P0 := FPlot.Bottom - (FDepth[AIndex] + 1) * RH;
    Result := RectF(FPlot.Left + FF0[AIndex] * FPlot.Width, P0,
      FPlot.Left + FF1[AIndex] * FPlot.Width, P0 + RH);
  end
  else
  begin
    if FStyle = isIcicle then
      P0 := FPlot.Left + FDepth[AIndex] * RH
    else
      P0 := FPlot.Right - (FDepth[AIndex] + 1) * RH;
    Result := RectF(P0, FPlot.Top + FF0[AIndex] * FPlot.Height,
      P0 + RH, FPlot.Top + FF1[AIndex] * FPlot.Height);
  end;
end;

function TIcicleCtrl.NodeFill(AIndex: Integer): TColor;
var
  H: Cardinal;
  J: Integer;
  S: string;
begin
  if FWarmColors then
  begin
    S := Items[AIndex].DisplayName;
    H := 0;
    for J := 1 to Length(S) do
      H := H * 31 + Ord(S[J]);
    Result := TColor(RGB(Byte(235 + (H mod 20)), Byte(70 + (H div 7) mod 150), Byte(25 + (H div 13) mod 40)));
    Exit;
  end;
  if (FColorMode = tcInherit) and FShadeByDepth then
    Result := NodeShade(AIndex)
  else
    Result := NodeColor(AIndex, FColorMode);
end;

function TIcicleCtrl.FitText(ARenderer: TChartRenderer; const AText: string; AMaxW: Single): string;
var
  N: Integer;
begin
  Result := AText;
  if ARenderer.TextWidth(Result, Font) <= AMaxW then Exit;
  N := Length(AText);
  while N > 1 do
  begin
    Dec(N);
    Result := Copy(AText, 1, N) + #8230;
    if ARenderer.TextWidth(Result, Font) <= AMaxW then Exit;
  end;
  Result := '';
end;

{ ---- dessin ---- }

procedure TIcicleCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, TH: Integer;
  C: TRectF;
  Col: TColor;
  Lum: Integer;
  TC: TColor;
  Txt: string;
  Vert: Boolean;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height,
    BackFill, NoStroke);
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to ItemCount - 1 do
  begin
    if not NodeVisible(I) then Continue;
    C := NodeRect(I);
    FillBar(ARenderer, C.Left, C.Top, C.Width, C.Height, NodeFill(I), ChartStroke(Color, 1),
      Round(FFillOpacity * 2.55));
  end;
  if ShowItemLabels then
    for I := 0 to ItemCount - 1 do
    begin
      if not NodeVisible(I) then Continue;
      C := NodeRect(I);
      if (C.Height < 14) or (C.Width < 14) then Continue;
      Txt := Items[I].DisplayName;
      { zone etroite et haute : le texte est ecrit dans le sens de la hauteur (lecture de bas en haut) }
      Vert := (ARenderer.TextWidth(Txt, Font) + 6 > C.Width) and (C.Height > C.Width) and (C.Width >= TH + 2);
      if Vert then
        Txt := FitText(ARenderer, Txt, C.Height - 6)
      else
      begin
        if C.Height < TH + 2 then Continue;
        Txt := FitText(ARenderer, Txt, C.Width - 6);
      end;
      if Txt = '' then Continue;
      Col := ColorToRGB(NodeFill(I));
      Lum := ((Col and $FF) * 299 + ((Col shr 8) and $FF) * 587 +
        ((Col shr 16) and $FF) * 114) div 1000;
      if Lum > 150 then TC := clBlack else TC := clWhite;
      if Vert then
        ARenderer.TextRotated(C.Left + C.Width / 2, C.Top + C.Height / 2, Txt, Font, TC, 270)
      else
        ARenderer.Text(C.Left + 3, C.Top + (C.Height - TH) / 2, Txt, Font, TC);
    end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

{ la legende reprend la couleur reellement dessinee }
function TIcicleCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := NodeFill(AIndex);
end;

procedure TIcicleCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx: Integer;
  C: TRectF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or not NodeVisible(Idx) then Continue;
    C := NodeRect(Idx);
    ARenderer.Rectangle(C.Left, C.Top, C.Width, C.Height, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

{ ---- survol ---- }

function TIcicleCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  C: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureTree;
  if Length(FF0) <> ItemsCollection.Count then Exit;
  for I := 0 to ItemsCollection.Count - 1 do
  begin
    if not NodeVisible(I) then Continue;
    C := NodeRect(I);
    if (AX >= C.Left) and (AX < C.Right) and (AY >= C.Top) and (AY < C.Bottom) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TIcicleCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := Items[AIdx].DisplayName;
  if AIdx < Length(FSub) then
  begin
    Result := Result + ' : ' + FormatValue(FSub[AIdx]);
    if FShowPercent and (FTotal > 0) then
      Result := Result + ' (' + FormatFloat('0.#', 100 * FSub[AIdx] / FTotal) + ' %)';
  end;
end;

function TIcicleCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
