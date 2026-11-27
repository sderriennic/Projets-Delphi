{******************************************************************************
 * Dergen.Chart.Render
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
unit Dergen.Chart.Render;

{ Couche de rendu abstraite des composants Charts (Delphi 10.2)
  Les composants (Dergen.Chart.Base et descendants) ne dessinent QUE via TChartRenderer.
  Un moteur concret (GDI+, SVG, OpenGL, HTML5...) herite de TChartRenderer, s'enregistre avec
  RegisterChartRenderer et est choisi par la propriete RenderStyle du composant.

  Conventions
    - coordonnees en pixels (Single), origine en haut a gauche
    - couleurs TColor + opacite Alpha 0..255 ; remplissage Alpha = 0 : pas de remplissage ;
      trait Width = 0 : pas de trait
    - angles de Arc : degres, 0 = 3 h, sens horaire (convention GDI+)
    - deux calques : clyStatic (mis en cache) puis clyDynamic (recopie le statique, puis survol...)
    - texte : coin haut-gauche, TFont fourni par l'appelant (nom, taille, style) }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.Math, Vcl.Graphics;

type
  { rsSVG et rsHTML5 : reserves (non implementes) ; rsGDI : canvas VCL sans GDI+ ; rsVulkan : Vulkan }
  TChartRenderStyle = (rsGDIPlus, rsSVG, rsOpenGL, rsHTML5, rsDirect2D, rsGDI, rsVulkan);
  TChartLayer = (clyStatic, clyDynamic);
  TChartDash = (cdSolid, cdDot, cdDash);
  TChartMarkerShape = (msCircle, msSquare, msDiamond, msTriangle, msCross);

  TChartStroke = record
    Color: TColor;
    Alpha: Byte;
    Width: Single;
    Dash: TChartDash;
  end;

  TChartFill = record
    Color: TColor;
    Alpha: Byte;
  end;

  TChartRenderer = class abstract
  private
    FWidth, FHeight: Integer;
    FPlateOn: Boolean;
    FPlateFill: TChartFill;
    FPlateStroke: TChartStroke;
  protected
    procedure SetSize(AWidth, AHeight: Integer);
  public
    constructor Create; virtual;
    { surface }
    procedure BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
      ABack: TColor); virtual; abstract;
    procedure EndLayer; virtual; abstract;
    function CanPresent: Boolean; virtual;
    { rectangle a coins arrondis (ARadius en pixels) ; construit sur Polygon, donc valable pour tous les moteurs }
    procedure RoundRect(AX, AY, AW, AH, ARadius: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); virtual;
    { nom du moteur reellement utilise (tient compte d'un repli eventuel) }
    function EngineName: string; virtual;
    { cartouche des libelles : rectangle arrondi translucide derriere LabelText }
    procedure SetLabelPlate(AOn: Boolean; AColor: TColor = clWhite; AAlpha: Integer = 150;
      ABorder: TColor = clSilver; ABorderAlpha: Integer = 150);
    procedure LabelText(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor);
    { fond transparent : image du fond du parent (nil = fond uni ABack). Les moteurs qui produisent
      un fond natif transparent (SVG, HTML5) peuvent ignorer cet appel }
    procedure SetBackdrop(ABackdrop: TBitmap); virtual;
    procedure Present(ACanvas: TCanvas); virtual; abstract;
    procedure SaveToFile(const AFileName: string); virtual; abstract;
    procedure CopyToClipboard; virtual; abstract;
    { mesures (utilisables hors calque) }
    function TextWidth(const AText: string; AFont: TFont): Integer; virtual; abstract;
    function TextHeight(const AText: string; AFont: TFont): Integer; virtual; abstract;
    { primitives }
    procedure Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke); virtual; abstract;
    procedure Polyline(const AP: array of TPointF; const AStroke: TChartStroke); virtual; abstract;
    procedure Polygon(const AP: array of TPointF; const AFill: TChartFill;
      const AStroke: TChartStroke); virtual; abstract;
    procedure Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); virtual; abstract;
    procedure Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); virtual; abstract;
    { rectangle a degrade lineaire (AFrom -> ATo) ; version generique par bandes, valable pour tous les moteurs }
    procedure GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer; AVertical: Boolean;
      const AStroke: TChartStroke); virtual;
    { vrai si le moteur sait remplir un polygone avec un degrade natif (GradientPolygon) }
    function NativeGradient: Boolean; virtual;
    { polygone a degrade lineaire AFrom (en X1,Y1) -> ATo (en X2,Y2) ; par defaut : couleur moyenne unie ;
      a n'appeler en degrade que si NativeGradient, sinon decouper en tranches soi-meme }
    procedure GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); virtual;
    procedure Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); virtual; abstract;
    procedure Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); virtual; abstract;
    procedure Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); virtual; abstract;
    { composes (implementation par defaut a partir des primitives, redefinissables) }
    procedure Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor); virtual;
    { texte centre en (CX, CY), incline de AAngleDeg (sens horaire a l'ecran, 0 = horizontal) ;
      par defaut : texte horizontal centre }
    procedure TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont; AColor: TColor;
      AAngleDeg: Single); virtual;
    procedure Pie(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single; const AFill: TChartFill); virtual;
    procedure Marker(AShape: TChartMarkerShape; AX, AY, ASize: Single;
      AFill, AOutline: TColor; AAlpha: Byte = 255); virtual;
    property Width: Integer read FWidth;
    property Height: Integer read FHeight;
  end;

  TChartRendererClass = class of TChartRenderer;

function ChartStroke(AColor: TColor; AWidth: Single = 1; AAlpha: Integer = 255;
  ADash: TChartDash = cdSolid): TChartStroke;
function ChartFill(AColor: TColor; AAlpha: Integer = 255): TChartFill;
function NoStroke: TChartStroke;
function NoFill: TChartFill;
function ChartBlend(AC1, AC2: TColor; AT: Double): TColor;

procedure RegisterChartRenderer(AStyle: TChartRenderStyle; AClass: TChartRendererClass);
function ChartRendererRegistered(AStyle: TChartRenderStyle): Boolean;
{ cree le moteur demande ; a defaut, retombe sur rsGDIPlus }
function CreateChartRenderer(AStyle: TChartRenderStyle): TChartRenderer;

implementation

var
  Registry: array[TChartRenderStyle] of TChartRendererClass;

function ChartStroke(AColor: TColor; AWidth: Single; AAlpha: Integer;
  ADash: TChartDash): TChartStroke;
begin
  Result.Color := AColor;
  Result.Alpha := EnsureRange(AAlpha, 0, 255);
  Result.Width := AWidth;
  Result.Dash := ADash;
end;

function ChartFill(AColor: TColor; AAlpha: Integer): TChartFill;
begin
  Result.Color := AColor;
  Result.Alpha := EnsureRange(AAlpha, 0, 255);
end;

function NoStroke: TChartStroke;
begin
  Result := ChartStroke(clBlack, 0, 0);
end;

function NoFill: TChartFill;
begin
  Result := ChartFill(clBlack, 0);
end;

function ChartBlend(AC1, AC2: TColor; AT: Double): TColor;
var
  A, B: Integer;
begin
  AT := EnsureRange(AT, 0, 1);
  A := ColorToRGB(AC1);
  B := ColorToRGB(AC2);
  Result := TColor(
    Round((A and $FF) + ((B and $FF) - (A and $FF)) * AT) or
    (Round(((A shr 8) and $FF) + (((B shr 8) and $FF) - ((A shr 8) and $FF)) * AT) shl 8) or
    (Round(((A shr 16) and $FF) + (((B shr 16) and $FF) - ((A shr 16) and $FF)) * AT) shl 16));
end;

procedure RegisterChartRenderer(AStyle: TChartRenderStyle; AClass: TChartRendererClass);
begin
  Registry[AStyle] := AClass;
end;

function ChartRendererRegistered(AStyle: TChartRenderStyle): Boolean;
begin
  Result := Assigned(Registry[AStyle]);
end;

function CreateChartRenderer(AStyle: TChartRenderStyle): TChartRenderer;
begin
  if not Assigned(Registry[AStyle]) then AStyle := rsGDIPlus;
  if not Assigned(Registry[AStyle]) then
    raise Exception.Create('Aucun moteur de rendu enregistre (ajouter Dergen.Chart.Render.GDIPlus)');
  Result := Registry[AStyle].Create;
end;

{ TChartRenderer }

constructor TChartRenderer.Create;
begin
  inherited Create;
end;

procedure TChartRenderer.SetBackdrop(ABackdrop: TBitmap);
begin
end;

procedure TChartRenderer.SetSize(AWidth, AHeight: Integer);
begin
  FWidth := AWidth;
  FHeight := AHeight;
end;

procedure TChartRenderer.SetLabelPlate(AOn: Boolean; AColor: TColor; AAlpha: Integer;
  ABorder: TColor; ABorderAlpha: Integer);
begin
  FPlateOn := AOn;
  FPlateFill := ChartFill(AColor, AAlpha);
  FPlateStroke := ChartStroke(ABorder, 1, ABorderAlpha);
end;

procedure TChartRenderer.LabelText(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor);
begin
  if AText = '' then Exit;
  if FPlateOn then
    RoundRect(AX - 4, AY - 1, TextWidth(AText, AFont) + 8, TextHeight(AText, AFont) + 2, 5,
      FPlateFill, FPlateStroke);
  Text(AX, AY, AText, AFont, AColor);
end;

function TChartRenderer.EngineName: string;
begin
  Result := ClassName;
end;

procedure TChartRenderer.GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer;
  AVertical: Boolean; const AStroke: TChartStroke);
var
  I, N, P0, P1: Integer;
  L, O: Single;
begin
  if AVertical then
  begin
    L := AH;
    O := AY;
  end
  else
  begin
    L := AW;
    O := AX;
  end;
  { une bande par pixel (256 au plus) : bords alignes sur les pixels, sans recouvrement ni couture }
  N := Max(2, Min(256, Round(L)));
  for I := 0 to N - 1 do
  begin
    P0 := Round(O + L * I / N);
    P1 := Round(O + L * (I + 1) / N);
    if P1 <= P0 then Continue;
    if AVertical then
      Rectangle(AX, P0, AW, P1 - P0,
        ChartFill(ChartBlend(AFrom, ATo, (I + 0.5) / N), AAlpha), NoStroke)
    else
      Rectangle(P0, AY, P1 - P0, AH,
        ChartFill(ChartBlend(AFrom, ATo, (I + 0.5) / N), AAlpha), NoStroke);
  end;
  if AStroke.Width > 0 then
    Rectangle(AX, AY, AW, AH, NoFill, AStroke);
end;

procedure TChartRenderer.RoundRect(AX, AY, AW, AH, ARadius: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
const
  Seg = 6;
var
  P: array of TPointF;
  K, C, A: Integer;
  Cx, Cy: Single;
begin
  if (AW <= 0) or (AH <= 0) then Exit;
  if ARadius > Min(AW, AH) / 2 then ARadius := Min(AW, AH) / 2;
  if ARadius < 1 then
  begin
    Rectangle(AX, AY, AW, AH, AFill, AStroke);
    Exit;
  end;
  SetLength(P, 4 * (Seg + 1));
  C := 0;
  for K := 0 to 3 do
  begin
    case K of
      0: begin Cx := AX + AW - ARadius; Cy := AY + ARadius; end;
      1: begin Cx := AX + AW - ARadius; Cy := AY + AH - ARadius; end;
      2: begin Cx := AX + ARadius; Cy := AY + AH - ARadius; end;
    else
      begin Cx := AX + ARadius; Cy := AY + ARadius; end;
    end;
    for A := 0 to Seg do
    begin
      P[C] := PointF(Cx + ARadius * Cos((K * 90 - 90 + 90 * A / Seg) * Pi / 180),
                     Cy + ARadius * Sin((K * 90 - 90 + 90 * A / Seg) * Pi / 180));
      Inc(C);
    end;
  end;
  Polygon(P, AFill, AStroke);
end;

function TChartRenderer.CanPresent: Boolean;
begin
  Result := True;
end;

procedure TChartRenderer.TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont;
  AColor: TColor; AAngleDeg: Single);
begin
  Text(ACX - TextWidth(AText, AFont) / 2, ACY - TextHeight(AText, AFont) / 2, AText, AFont, AColor);
end;

function TChartRenderer.NativeGradient: Boolean;
begin
  Result := False;
end;

procedure TChartRenderer.GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
  AX1, AY1, AX2, AY2: Single);
begin
  Polygon(AP, ChartFill(ChartBlend(AFrom, ATo, 0.5), AAlpha), NoStroke);
end;

procedure TChartRenderer.Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor);
var
  I, N: Integer;
  RR: Single;
begin
  { un anneau par pixel de rayon (256 au plus) : degrade sans paliers visibles }
  N := Max(8, Min(256, Round(ARadius)));
  for I := 0 to N - 1 do
  begin
    RR := ARadius * (1 - I / N);
    Ellipse(ACX, ACY, RR, RR, ChartFill(ChartBlend(AEdge, ACenter, I / (N - 1))), NoStroke);
  end;
end;

procedure TChartRenderer.Pie(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single; const AFill: TChartFill);
var
  P: TArray<TPointF>;
  I, Steps: Integer;
  A: Double;
begin
  Steps := Max(2, Ceil(Abs(ASweepDeg) / 3));
  SetLength(P, Steps + 2);
  P[0] := PointF(ACX, ACY);
  for I := 0 to Steps do
  begin
    A := DegToRad(AStartDeg + ASweepDeg * I / Steps);
    P[I + 1] := PointF(ACX + ARadius * Cos(A), ACY + ARadius * Sin(A));
  end;
  Polygon(P, AFill, NoStroke);
end;

procedure TChartRenderer.Marker(AShape: TChartMarkerShape; AX, AY, ASize: Single;
  AFill, AOutline: TColor; AAlpha: Byte);
var
  H: Single;
  P: array[0..3] of TPointF;
  F: TChartFill;
  S: TChartStroke;
begin
  H := ASize / 2;
  if AShape = msCross then
  begin
    S := ChartStroke(AFill, 2, AAlpha);
    Line(AX - H, AY, AX + H, AY, S);
    Line(AX, AY - H, AX, AY + H, S);
    Exit;
  end;
  F := ChartFill(AFill, AAlpha);
  S := ChartStroke(AOutline, 1, AAlpha);
  case AShape of
    msCross: ;  { trace plus haut }
    msCircle:
      Ellipse(AX, AY, H, H, F, S);
    msSquare:
      Rectangle(AX - H, AY - H, ASize, ASize, F, S);
    msDiamond:
      begin
        P[0] := PointF(AX, AY - H);
        P[1] := PointF(AX + H, AY);
        P[2] := PointF(AX, AY + H);
        P[3] := PointF(AX - H, AY);
        Polygon(P, F, S);
      end;
    msTriangle:
      begin
        P[0] := PointF(AX, AY - H);
        P[1] := PointF(AX + H, AY + H);
        P[2] := PointF(AX - H, AY + H);
        Polygon(Slice(P, 3), F, S);
      end;
  end;
end;

end.
