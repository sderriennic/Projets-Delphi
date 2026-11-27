{******************************************************************************
 * Dergen.Chart.Venn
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
unit Dergen.Chart.Venn;

{ TVennCtrl - diagramme de Venn / Euler a aires proportionnelles (Delphi 10.2), base sur Dergen.Chart.Base
  Items : ensembles (TVennItem, Value = taille TOTALE de l'ensemble, intersections comprises)
          AddItem(AValue, ACaption, AColor) ; 2 ou 3 ensembles visibles (les suivants sont ignores)
  AddOverlap(A, B, AValue) : taille de l'intersection de deux ensembles (indices dans Items)
  AddTriple(AValue)        : taille de l'intersection des trois (3 ensembles)
  AddRegion(ALabel, AValue): forme textuelle : 'A' = ensemble, 'A & B' = intersection, 'A & B & C' = triple
                             (les ensembles doivent exister : les declarer avant leurs intersections)
  Les cercles ont une surface proportionnelle a la taille de l'ensemble, et leur distance est calculee
  pour que la surface de recouvrement de chaque paire corresponde a l'intersection donnee
  (exact pour 2 ensembles, approche pour 3)
  ShowValues  : affiche, dans chaque zone, la taille de cette zone seule (hors autres ensembles)
  ShowItemLabels : affiche le nom de chaque ensemble
  FillOpacity : transparence des cercles en % (defaut 45 ; les recouvrements se melangent)
  Survol : Idx = plus petit ensemble sous la souris, Sub = masque binaire des ensembles sous la souris }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TVennItem = class(TChartItem)
  private
    FValue: Double;
    procedure SetValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Value: Double read FValue write SetValue;
  end;

  TVennItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TVennItem;
    procedure SetItem(AIndex: Integer; AValue: TVennItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TVennItem;
    property Items[Index: Integer]: TVennItem read GetItem write SetItem; default;
  end;

  TVennOverlap = record
    A, B: Integer;
    Value: Double;
  end;

  TVennCircle = record
    Item: Integer;
    CX, CY, Rad: Single;
  end;

  TVennCtrl = class(TChartBase)
  private
    FItems: TVennItems;
    FOverlaps: TList<TVennOverlap>;
    FTriple: Double;
    FFillOpacity: Integer;
    FShowValues: Boolean;
    FRange: string;
    FUnit: string;
    FPlot: TRectF;
    FCircles: TArray<TVennCircle>;
    procedure SetItems(AValue: TVennItems);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetShowValues(AValue: Boolean);
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    function OverlapOf(AItemA, AItemB: Integer): Double;
    function Distance(AIdxA, AIdxB: Integer): Single;
    procedure Layout;
    function MaskAt(AX, AY: Single): Integer;
    function RegionValue(AMask: Integer): Double;
    function RegionText(AMask: Integer): string;
    function ExclusiveAnchor(AIdx: Integer): TPointF;
    function RegionAnchor(AMask: Integer): TPointF;
    function FormatV(const AValue: Double): string;
    function ItemIndexOfCaption(const ACaption: string): Integer;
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
    function AddItem(AValue: Double; const ACaption: string = ''; AColor: TColor = clNone): TVennItem;
    procedure AddOverlap(AItemA, AItemB: Integer; const AValue: Double);
    procedure AddTriple(const AValue: Double);
    procedure AddRegion(const ALabel: string; const AValue: Double);
    procedure ClearOverlaps;
    procedure ClearItems; override;
  published
    property Items: TVennItems read FItems write SetItems;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 45;
    property ShowValues: Boolean read FShowValues write SetShowValues default True;
    property RangeFormat: string read FRange write SetRangeFormat;
    property RangeUnit: string read FUnit write SetRangeUnit;
  end;

implementation

{ aire de recouvrement de deux disques de rayons R1, R2 dont les centres sont distants de D }
function LensArea(AR1, AR2, AD: Double): Double;
var
  A1, A2, K: Double;
begin
  if AD >= AR1 + AR2 then Exit(0);
  if AD <= Abs(AR1 - AR2) then Exit(Pi * Sqr(Min(AR1, AR2)));
  A1 := ArcCos(EnsureRange((Sqr(AD) + Sqr(AR1) - Sqr(AR2)) / (2 * AD * AR1), -1, 1));
  A2 := ArcCos(EnsureRange((Sqr(AD) + Sqr(AR2) - Sqr(AR1)) / (2 * AD * AR2), -1, 1));
  K := 0.5 * Sqrt(Max((-AD + AR1 + AR2) * (AD + AR1 - AR2) * (AD - AR1 + AR2) * (AD + AR1 + AR2), 0));
  Result := Sqr(AR1) * A1 + Sqr(AR2) * A2 - K;
end;

{ distance des centres donnant une aire de recouvrement AOverlap (dichotomie) }
function LensDistance(AR1, AR2, AOverlap: Double): Double;
var
  Lo, Hi, Mid: Double;
  I: Integer;
begin
  if AOverlap <= 0 then Exit(AR1 + AR2);
  if AOverlap >= Pi * Sqr(Min(AR1, AR2)) then Exit(Abs(AR1 - AR2));
  Lo := Abs(AR1 - AR2);
  Hi := AR1 + AR2;
  I := 0;
  while I < 50 do
  begin
    Mid := (Lo + Hi) / 2;
    if LensArea(AR1, AR2, Mid) > AOverlap then Lo := Mid else Hi := Mid;
    Inc(I);
  end;
  Result := (Lo + Hi) / 2;
end;

{ TVennItem }

constructor TVennItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TVennItem.Assign(ASource: TPersistent);
begin
  if ASource is TVennItem then
    FValue := TVennItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TVennItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TVennItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TVennItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TVennItems }

constructor TVennItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TVennItem);
end;

function TVennItems.Add: TVennItem;
begin
  Result := TVennItem(inherited Add);
end;

function TVennItems.GetItem(AIndex: Integer): TVennItem;
begin
  Result := TVennItem(inherited GetItem(AIndex));
end;

procedure TVennItems.SetItem(AIndex: Integer; AValue: TVennItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TVennCtrl }

constructor TVennCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TVennItems.Create(Self);
  FOverlaps := TList<TVennOverlap>.Create;
  FFillOpacity := 45;
  FShowValues := True;
  FRange := '0.##';
end;

destructor TVennCtrl.Destroy;
begin
  FOverlaps.Free;
  FItems.Free;
  inherited Destroy;
end;

function TVennCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TVennCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TVennCtrl.SetItems(AValue: TVennItems);
begin
  FItems.Assign(AValue);
end;

function TVennCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TVennItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TVennCtrl.AddOverlap(AItemA, AItemB: Integer; const AValue: Double);
var
  O: TVennOverlap;
begin
  if (AItemA = AItemB) or (AItemA < 0) or (AItemB < 0) then Exit;
  O.A := Min(AItemA, AItemB);
  O.B := Max(AItemA, AItemB);
  O.Value := Max(AValue, 0);
  FOverlaps.Add(O);
  ItemsChanged;
end;

procedure TVennCtrl.AddTriple(const AValue: Double);
begin
  FTriple := Max(AValue, 0);
  ItemsChanged;
end;

procedure TVennCtrl.ClearItems;
begin
  FOverlaps.Clear;
  FTriple := 0;
  inherited ClearItems;
end;

procedure TVennCtrl.ClearOverlaps;
begin
  FOverlaps.Clear;
  FTriple := 0;
  ItemsChanged;
end;

function TVennCtrl.ItemIndexOfCaption(const ACaption: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  I := 0;
  while (I < FItems.Count) and (Result < 0) do
  begin
    if SameText(Trim(FItems[I].Caption), Trim(ACaption)) then Result := I;
    Inc(I);
  end;
end;

procedure TVennCtrl.AddRegion(const ALabel: string; const AValue: Double);
var
  Parts: TStringList;
  Ix: array[0..2] of Integer;
  I: Integer;
  Ok: Boolean;
begin
  if Pos('&', ALabel) = 0 then
  begin
    AddItem(AValue, Trim(ALabel));
    Exit;
  end;
  Parts := TStringList.Create;
  try
    Parts.Delimiter := '&';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := ALabel;
    Ok := (Parts.Count = 2) or (Parts.Count = 3);
    I := 0;
    while Ok and (I < Parts.Count) do
    begin
      Ix[I] := ItemIndexOfCaption(Parts[I]);
      Ok := Ix[I] >= 0;
      Inc(I);
    end;
    if Ok then
      if Parts.Count = 2 then AddOverlap(Ix[0], Ix[1], AValue) else AddTriple(AValue);
  finally
    Parts.Free;
  end;
end;

procedure TVennCtrl.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 5, 100);
  FStaticDirty := True;
  Redraw;
end;

procedure TVennCtrl.SetShowValues(AValue: Boolean);
begin
  FShowValues := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TVennCtrl.SetRangeFormat(const AValue: string);
begin
  FRange := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TVennCtrl.SetRangeUnit(const AValue: string);
begin
  FUnit := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TVennCtrl.FormatV(const AValue: Double): string;
begin
  Result := FormatFloat(FRange, AValue);
  if FUnit <> '' then Result := Result + ' ' + FUnit;
end;

function TVennCtrl.OverlapOf(AItemA, AItemB: Integer): Double;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FOverlaps.Count - 1 do
    if (FOverlaps[I].A = Min(AItemA, AItemB)) and (FOverlaps[I].B = Max(AItemA, AItemB)) then
      Result := Result + FOverlaps[I].Value;
end;

{ distance (unites de donnees) des centres des cercles AIdxA / AIdxB de FCircles }
function TVennCtrl.Distance(AIdxA, AIdxB: Integer): Single;
var
  Ia, Ib: Integer;
  Ra, Rb, O: Double;
begin
  Ia := FCircles[AIdxA].Item;
  Ib := FCircles[AIdxB].Item;
  Ra := FCircles[AIdxA].Rad;
  Rb := FCircles[AIdxB].Rad;
  O := Min(OverlapOf(Ia, Ib), Min(FItems[Ia].Value, FItems[Ib].Value));
  { rayons en unites de donnees : surface = valeur }
  Result := LensDistance(Ra, Rb, O);
end;

{ calcule FCircles (3 ensembles visibles au plus) en coordonnees ecran, ajustes a FPlot }
procedure TVennCtrl.Layout;
var
  I, N: Integer;
  Dab, Dac, Dbc, X, Y, MinX, MaxX, MinY, MaxY, Sc, Ox, Oy: Double;
  Px, Py: array[0..2] of Double;
begin
  SetLength(FCircles, 0);
  N := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible and (FItems[I].Value > 0) and (N < 3) then
    begin
      SetLength(FCircles, N + 1);
      FCircles[N].Item := I;
      FCircles[N].Rad := Sqrt(FItems[I].Value / Pi);
      Inc(N);
    end;
  if N = 0 then Exit;
  Px[0] := 0;
  Py[0] := 0;
  Px[1] := 0;
  Py[1] := 0;
  Px[2] := 0;
  Py[2] := 0;
  if N >= 2 then
  begin
    Dab := Distance(0, 1);
    Px[1] := Dab;
  end
  else
    Dab := 0;
  if N = 3 then
  begin
    Dac := Distance(0, 2);
    Dbc := Distance(1, 2);
    if Dab > 1E-9 then
    begin
      X := (Sqr(Dac) - Sqr(Dbc) + Sqr(Dab)) / (2 * Dab);
      Y := Sqrt(Max(Sqr(Dac) - Sqr(X), 0));
    end
    else
    begin
      X := 0;
      Y := Dac;
    end;
    Px[2] := X;
    Py[2] := -Y;
  end;
  MinX := Px[0] - FCircles[0].Rad;
  MaxX := Px[0] + FCircles[0].Rad;
  MinY := Py[0] - FCircles[0].Rad;
  MaxY := Py[0] + FCircles[0].Rad;
  for I := 1 to N - 1 do
  begin
    MinX := Min(MinX, Px[I] - FCircles[I].Rad);
    MaxX := Max(MaxX, Px[I] + FCircles[I].Rad);
    MinY := Min(MinY, Py[I] - FCircles[I].Rad);
    MaxY := Max(MaxY, Py[I] + FCircles[I].Rad);
  end;
  Sc := Min((FPlot.Right - FPlot.Left) / Max(MaxX - MinX, 1E-9),
    (FPlot.Bottom - FPlot.Top) / Max(MaxY - MinY, 1E-9));
  Ox := (FPlot.Left + FPlot.Right) / 2 - (MinX + MaxX) / 2 * Sc;
  Oy := (FPlot.Top + FPlot.Bottom) / 2 - (MinY + MaxY) / 2 * Sc;
  for I := 0 to N - 1 do
  begin
    FCircles[I].CX := Ox + Px[I] * Sc;
    FCircles[I].CY := Oy + Py[I] * Sc;
    FCircles[I].Rad := FCircles[I].Rad * Sc;
  end;
end;

procedure TVennCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 14;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  if FPlot.Right - FPlot.Left < 40 then FPlot.Right := FPlot.Left + 40;
  if FPlot.Bottom - FPlot.Top < 40 then FPlot.Bottom := FPlot.Top + 40;
  Layout;
end;

{ masque binaire (bit I = cercle I) des cercles contenant le point }
function TVennCtrl.MaskAt(AX, AY: Single): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FCircles) do
    if Sqr(AX - FCircles[I].CX) + Sqr(AY - FCircles[I].CY) <= Sqr(FCircles[I].Rad) then
      Result := Result or (1 shl I);
end;

{ taille de la zone (cercles du masque, a l'exclusion des autres) }
function TVennCtrl.RegionValue(AMask: Integer): Double;
var
  N, I, J: Integer;
  Pair: array[0..2, 0..2] of Double;
  V: array[0..2] of Double;
  Tri: Double;
begin
  N := Length(FCircles);
  for I := 0 to 2 do
  begin
    V[I] := 0;
    for J := 0 to 2 do
      Pair[I, J] := 0;
  end;
  for I := 0 to N - 1 do
  begin
    V[I] := FItems[FCircles[I].Item].Value;
    for J := 0 to N - 1 do
      if I <> J then
        Pair[I, J] := Min(OverlapOf(FCircles[I].Item, FCircles[J].Item), Min(V[I], V[J]));
  end;
  Tri := 0;
  if N = 3 then Tri := Min(FTriple, Min(Pair[0, 1], Min(Pair[0, 2], Pair[1, 2])));
  case AMask of
    1: Result := V[0] - Pair[0, 1] - Pair[0, 2] + Tri;
    2: Result := V[1] - Pair[0, 1] - Pair[1, 2] + Tri;
    4: Result := V[2] - Pair[0, 2] - Pair[1, 2] + Tri;
    3: Result := Pair[0, 1] - Tri;
    5: Result := Pair[0, 2] - Tri;
    6: Result := Pair[1, 2] - Tri;
    7: Result := Tri;
  else
    Result := 0;
  end;
  Result := Max(Result, 0);
end;

function TVennCtrl.RegionText(AMask: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FCircles) do
    if AMask and (1 shl I) <> 0 then
    begin
      if Result <> '' then Result := Result + ' & ';
      Result := Result + FItems[FCircles[I].Item].DisplayName;
    end;
end;

{ point d'ecriture de la zone propre a l'ensemble AIdx : milieu entre son bord exterieur et
  le bord le plus proche des autres cercles, selon la direction opposee au centre de gravite }
function TVennCtrl.ExclusiveAnchor(AIdx: Integer): TPointF;
var
  J, N: Integer;
  Gx, Gy, Dx, Dy, L, Near, P: Double;
begin
  N := Length(FCircles);
  Gx := 0;
  Gy := 0;
  for J := 0 to N - 1 do
  begin
    Gx := Gx + FCircles[J].CX / N;
    Gy := Gy + FCircles[J].CY / N;
  end;
  Dx := FCircles[AIdx].CX - Gx;
  Dy := FCircles[AIdx].CY - Gy;
  L := Sqrt(Sqr(Dx) + Sqr(Dy));
  if L < 1E-6 then
  begin
    Dx := 0;
    Dy := -1;
  end
  else
  begin
    Dx := Dx / L;
    Dy := Dy / L;
  end;
  Near := -FCircles[AIdx].Rad;
  for J := 0 to N - 1 do
    if J <> AIdx then
    begin
      P := (FCircles[J].CX - FCircles[AIdx].CX) * Dx + (FCircles[J].CY - FCircles[AIdx].CY) * Dy +
        FCircles[J].Rad;
      Near := Max(Near, P);
    end;
  Near := Min(Near, FCircles[AIdx].Rad * 0.6);
  P := (FCircles[AIdx].Rad + Near) / 2;
  Result := PointF(FCircles[AIdx].CX + Dx * P, FCircles[AIdx].CY + Dy * P);
end;

{ point d'ecriture d'une zone d'intersection (masque a au moins deux bits) }
function TVennCtrl.RegionAnchor(AMask: Integer): TPointF;
var
  I, A, B, C, N: Integer;
  Dx, Dy, D, T: Double;
begin
  N := Length(FCircles);
  if AMask = 7 then
  begin
    Result := PointF((FCircles[0].CX + FCircles[1].CX + FCircles[2].CX) / 3,
      (FCircles[0].CY + FCircles[1].CY + FCircles[2].CY) / 3);
    Exit;
  end;
  A := -1;
  B := -1;
  C := -1;
  for I := 0 to N - 1 do
    if AMask and (1 shl I) <> 0 then
      if A < 0 then A := I else B := I
    else
      C := I;
  Dx := FCircles[B].CX - FCircles[A].CX;
  Dy := FCircles[B].CY - FCircles[A].CY;
  D := Max(Sqrt(Sqr(Dx) + Sqr(Dy)), 1E-6);
  { milieu de la lentille le long de l'axe des centres }
  T := (D - FCircles[B].Rad + FCircles[A].Rad) / 2;
  T := EnsureRange(T, 0, D);
  Result := PointF(FCircles[A].CX + Dx / D * T, FCircles[A].CY + Dy / D * T);
  if C >= 0 then
  begin
    { on s'ecarte du troisieme cercle pour ne pas ecrire sur la zone triple }
    Dx := Result.X - FCircles[C].CX;
    Dy := Result.Y - FCircles[C].CY;
    D := Max(Sqrt(Sqr(Dx) + Sqr(Dy)), 1E-6);
    Result := PointF(Result.X + Dx / D * FCircles[A].Rad * 0.28, Result.Y + Dy / D * FCircles[A].Rad * 0.28);
  end;
end;

procedure TVennCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, M, TH, TW: Integer;
  Col: TColor;
  Pt: TPointF;
  Txt: string;
  Dy: Single;
begin
  inherited PaintStatic(ARenderer);
  if Length(FCircles) = 0 then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to High(FCircles) do
  begin
    Col := FItems[FCircles[I].Item].Color;
    ARenderer.Ellipse(FCircles[I].CX, FCircles[I].CY, FCircles[I].Rad, FCircles[I].Rad,
      ChartFill(Col, Round(FFillOpacity * 2.55)), NoStroke);
  end;
  for I := 0 to High(FCircles) do
  begin
    Col := FItems[FCircles[I].Item].Color;
    ARenderer.Ellipse(FCircles[I].CX, FCircles[I].CY, FCircles[I].Rad, FCircles[I].Rad, NoFill,
      ChartStroke(ChartBlend(Col, clBlack, 0.15), 2, 235));
  end;
  { noms des ensembles et tailles des zones }
  for M := 1 to (1 shl Length(FCircles)) - 1 do
  begin
    if (M and (M - 1)) = 0 then
    begin
      I := 0;
      while (1 shl I) <> M do
        Inc(I);
      Pt := ExclusiveAnchor(I);
      if ShowItemLabels then
      begin
        Txt := FItems[FCircles[I].Item].DisplayName;
        TW := ARenderer.TextWidth(Txt, Font);
        if FShowValues then Dy := Pt.Y - TH else Dy := Pt.Y - TH / 2;
        ARenderer.LabelText(Pt.X - TW / 2, Dy, Txt, Font, Font.Color);
      end;
      if FShowValues then
      begin
        Txt := FormatV(RegionValue(M));
        TW := ARenderer.TextWidth(Txt, Font);
        if ShowItemLabels then Dy := Pt.Y + 1 else Dy := Pt.Y - TH / 2;
        ARenderer.LabelText(Pt.X - TW / 2, Dy, Txt, Font, Font.Color);
      end;
    end
    else if FShowValues and (RegionValue(M) > 0) then
    begin
      Pt := RegionAnchor(M);
      Txt := FormatV(RegionValue(M));
      TW := ARenderer.TextWidth(Txt, Font);
      ARenderer.LabelText(Pt.X - TW / 2, Pt.Y - TH / 2, Txt, Font, Font.Color);
    end;
  end;
end;

procedure TVennCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, I, M: Integer;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then
      M := FSelSub
    else
      M := FHoverSub;
    if M <= 0 then Continue;
    for I := 0 to High(FCircles) do
      if M and (1 shl I) <> 0 then
        ARenderer.Ellipse(FCircles[I].CX, FCircles[I].CY, FCircles[I].Rad + 1, FCircles[I].Rad + 1, NoFill,
          ChartStroke(ColorSelection, 3));
  end;
end;

function TVennCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  Best: Single;
begin
  AIdx := -1;
  ASub := MaskAt(AX, AY);
  Result := ASub <> 0;
  if not Result then
  begin
    ASub := -1;
    Exit;
  end;
  { plus petit cercle du masque }
  Best := MaxSingle;
  for I := 0 to High(FCircles) do
    if (ASub and (1 shl I) <> 0) and (FCircles[I].Rad < Best) then
    begin
      Best := FCircles[I].Rad;
      AIdx := FCircles[I].Item;
    end;
end;

function TVennCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := RegionText(ASub);
  if (ASub and (ASub - 1)) = 0 then
    Result := Result + ' : ' + FormatV(FItems[AIdx].Value) + ' (seul : ' + FormatV(RegionValue(ASub)) + ')'
  else
    Result := Result + ' : ' + FormatV(RegionValue(ASub));
end;

end.
