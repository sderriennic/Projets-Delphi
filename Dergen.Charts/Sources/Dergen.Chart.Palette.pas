{******************************************************************************
 * Dergen.Chart.Palette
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
unit Dergen.Chart.Palette;

{ Registre central des palettes de couleurs nommees, Delphi 10.2
  Une palette est une liste de couleurs de series (longueur libre, utilisee modulo sa taille).
  Les themes enregistrent leur palette ici ; les palettes ci-dessous sont proposees en plus.
  Un diagramme en choisit une avec PaletteName, ou definit la sienne avec UseColors (TChartBase). }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, Vcl.Graphics;

type
  TChartPalette = TArray<TColor>;

{ ajoute ou remplace une palette (nom insensible a la casse) }
procedure RegisterChartPalette(const AName: string; const AColors: array of TColor);
{ False si le nom est inconnu }
function FindChartPalette(const AName: string; out APalette: TChartPalette): Boolean;
{ remplit AList avec les noms enregistres, dans l'ordre d'enregistrement }
procedure ChartPaletteNames(AList: TStrings);
{ couleur I modulo la taille de la palette ; ADefault si le nom est inconnu }
function ChartPaletteColor(const AName: string; AIndex: Integer; ADefault: TColor): TColor;
{ couleur I d'une palette SANS repetition : au dela de la taille de la palette, des variantes sont
  generees (teinte decalee, plus sombre, plus claire...), ce qui donne plus de 30 couleurs distinctes
  pour une palette de 8, puis encore davantage par decalages de teinte successifs }
function ChartPaletteAt(const APalette: array of TColor; AIndex: Integer): TColor;
{ $RRGGBB (notation web) -> TColor }
function WebColor(AValue: Cardinal): TColor;

implementation

var
  GNames: TStringList;
  GPalettes: array of TChartPalette;

function WebColor(AValue: Cardinal): TColor;
begin
  Result := TColor(((AValue and $FF) shl 16) or (AValue and $FF00) or ((AValue shr 16) and $FF));
end;

procedure RegisterChartPalette(const AName: string; const AColors: array of TColor);
var
  K, I: Integer;
begin
  if (AName = '') or (Length(AColors) = 0) then Exit;
  K := GNames.IndexOf(AName);
  if K < 0 then
  begin
    K := GNames.Add(AName);
    SetLength(GPalettes, GNames.Count);
  end;
  SetLength(GPalettes[K], Length(AColors));
  for I := 0 to High(AColors) do
    GPalettes[K][I] := AColors[I];
end;

function FindChartPalette(const AName: string; out APalette: TChartPalette): Boolean;
var
  K: Integer;
begin
  K := GNames.IndexOf(AName);
  Result := K >= 0;
  if Result then APalette := GPalettes[K] else APalette := nil;
end;

procedure ChartPaletteNames(AList: TStrings);
begin
  AList.Assign(GNames);
end;

function ChartPaletteColor(const AName: string; AIndex: Integer; ADefault: TColor): TColor;
var
  P: TChartPalette;
begin
  if FindChartPalette(AName, P) and (Length(P) > 0) then
    Result := ChartPaletteAt(P, AIndex)
  else
    Result := ADefault;
end;

function ChartPaletteAt(const APalette: array of TColor; AIndex: Integer): TColor;
var
  L, Rnd, K: Integer;
  RgbVal: Cardinal;
  R, G, B, Mx, Mn, H, S, Lt, D, Q, P2: Double;

  function HueToRgb(APP, AQQ, AT: Double): Double;
  begin
    if AT < 0 then AT := AT + 1;
    if AT > 1 then AT := AT - 1;
    if AT < 1 / 6 then Result := APP + (AQQ - APP) * 6 * AT
    else if AT < 1 / 2 then Result := AQQ
    else if AT < 2 / 3 then Result := APP + (AQQ - APP) * (2 / 3 - AT) * 6
    else Result := APP;
  end;

begin
  L := Length(APalette);
  if L = 0 then Exit(clGray);
  if AIndex < 0 then AIndex := 0;
  Result := APalette[AIndex mod L];
  Rnd := AIndex div L;
  if Rnd = 0 then Exit;
  RgbVal := Cardinal(ColorToRGB(Result));
  R := (RgbVal and $FF) / 255;
  G := ((RgbVal shr 8) and $FF) / 255;
  B := ((RgbVal shr 16) and $FF) / 255;
  Mx := Max(R, Max(G, B));
  Mn := Min(R, Min(G, B));
  Lt := (Mx + Mn) / 2;
  D := Mx - Mn;
  H := 0;
  if D > 0.0001 then
  begin
    if Lt > 0.5 then S := D / (2 - Mx - Mn) else S := D / (Mx + Mn);
    { canal dominant (R en cas d'egalite, puis G) }
    if (R >= G) and (R >= B) then H := (G - B) / D + Ord(G < B) * 6
    else if G >= B then H := (B - R) / D + 2
    else H := (R - G) / D + 4;
    H := H / 6;
  end
  else
    S := 0;
  { variante : K = 0..3 dans chaque tour, decalage de teinte supplementaire a chaque groupe de 4 tours }
  K := Rnd mod 4;
  if (K = 1) or (K = 3) then H := H + 0.06;
  H := H + 0.03 * (Rnd div 4);
  if K = 2 then Lt := Lt * 0.68;
  if K = 3 then Lt := Min(0.85, Lt * 1.28 + 0.04);
  if D <= 0.0001 then
  begin
    { gris : on introduit une teinte pour ne pas rester dans les gris }
    S := 0.55;
    H := 0.13 * Rnd;
  end;
  H := Frac(H + 10);
  if Lt < 0.5 then Q := Lt * (1 + S) else Q := Lt + S - Lt * S;
  P2 := 2 * Lt - Q;
  R := HueToRgb(P2, Q, H + 1 / 3);
  G := HueToRgb(P2, Q, H);
  B := HueToRgb(P2, Q, H - 1 / 3);
  Result := TColor(RGB(Round(R * 255), Round(G * 255), Round(B * 255)));
end;

procedure RegisterBuiltIn;
begin
  RegisterChartPalette('Moderne', [WebColor($4E79A7), WebColor($F28E2B), WebColor($E15759), WebColor($76B7B2),
    WebColor($59A14F), WebColor($EDC948), WebColor($B07AA1), WebColor($FF9DA7)]);
  RegisterChartPalette('Ocean', [WebColor($03045E), WebColor($023E8A), WebColor($0077B6), WebColor($0096C7),
    WebColor($00B4D8), WebColor($48CAE4), WebColor($90E0EF), WebColor($CAF0F8)]);
  RegisterChartPalette('Chaud', [WebColor($800026), WebColor($BD0026), WebColor($E31A1C), WebColor($FC4E2A),
    WebColor($FD8D3C), WebColor($FEB24C), WebColor($FED976), WebColor($FFEDA0)]);
  RegisterChartPalette('Foret', [WebColor($1B4332), WebColor($2D6A4F), WebColor($40916C), WebColor($52B788),
    WebColor($74C69D), WebColor($95D5B2), WebColor($B7E4C7), WebColor($D8F3DC)]);
  RegisterChartPalette('Viridis', [WebColor($440154), WebColor($46327E), WebColor($365C8D), WebColor($277F8E),
    WebColor($1FA187), WebColor($4AC16D), WebColor($9FDA3A), WebColor($FDE725)]);
end;

initialization
  GNames := TStringList.Create;
  GNames.CaseSensitive := False;
  RegisterBuiltIn;

finalization
  GNames.Free;

end.
