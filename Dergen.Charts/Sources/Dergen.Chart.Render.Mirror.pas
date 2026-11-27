{******************************************************************************
 * Dergen.Chart.Render.Mirror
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
unit Dergen.Chart.Render.Mirror;

{ Socle commun des moteurs "documents" (SVG, HTML) pour Dergen.Chart.Render (Delphi 10.2)

  Chaque primitive est traduite en texte par les methodes Do... des classes derivees (document
  par calque). Deux modes de rendu a l'ecran :
    - bibliotheque externe disponible (NativeAvailable) : le document de chaque calque est confie
      a NativePaint (SVG : SVGIconImageList ; HTML : Delphi HTML Components) qui le rasterise
      dans un bitmap ; le calque statique est garde en cache, le dynamique (survol, selection)
      est dessine par-dessus a chaque rafraichissement
    - sinon, ou apres une erreur de rendu : repli sur le moteur GDI+ (memes appels)
  Le bitmap final sert a Present, SaveToFile (PNG/BMP) et CopyToClipboard.
  IncludeDynamic := False exclut le calque dynamique du document exporte.
  Fond transparent (SetBackdrop assigne) : le document n'a pas de fond ; l'image affichee utilise
  le fond du parent, comme avec les autres moteurs. }

interface

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Clipbrd, Vcl.Imaging.pngimage,
  Dergen.Chart.Render, Dergen.Chart.Render.GDIPlus;

type
  TChartRendererMirror = class abstract(TChartRenderer)
  private
    FDisplay: TChartRenderer;            { repli GDI+ }
    FStaticDoc, FDynDoc, FDoc: TStringBuilder;
    FMeasure: TBitmap;
    FBackdrop: TBitmap;                  { reference, non possede }
    FStaticBmp, FFrameBmp: TBitmap;
    FNative, FNativeFailed: Boolean;
    FBack: TColor;
    FIncludeDynamic: Boolean;
    FLayer: TChartLayer;
    FFS: TFormatSettings;
    procedure FillBase(ABitmap: TBitmap);
  protected
    { utilitaires pour les classes derivees }
    function Num(AValue: Double): string;
    function Hex(AC: TColor): string;
    function Opacity(AA: Integer): string;
    { Ascent : haut de la cellule -> ligne de base ; Em : taille de police ; Cell : hauteur de cellule }
    procedure FontInfo(AFont: TFont; out AAscent, AEm, ACell: Single);
    function StaticText: string;
    function DynamicText: string;
    function LayerText(ALayer: TChartLayer): string;
    function BackColor: TColor;
    function Transparent: Boolean;
    procedure SaveRaster(const AFileName: string);
    procedure SaveText(const AFileName, AText: string);
    procedure CopyText(const AText: string);
    property Doc: TStringBuilder read FDoc;
    { bibliotheque de rendu : a redefinir ; ADoc = document complet du seul calque ALayer }
    function NativeAvailable: Boolean; virtual;
    procedure NativePaint(ALayer: TChartLayer; const ADoc: string; ABitmap: TBitmap); virtual;
    function BuildLayerDocument(ALayer: TChartLayer): string; virtual;
    { a implementer }
    procedure DoBeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer); virtual; abstract;
    procedure DoLine(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke); virtual; abstract;
    procedure DoPolyline(const AP: array of TPointF; const AStroke: TChartStroke); virtual; abstract;
    procedure DoPolygon(const AP: array of TPointF; const AFill: TChartFill;
      const AStroke: TChartStroke); virtual; abstract;
    procedure DoEllipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); virtual; abstract;
    procedure DoRectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); virtual; abstract;
    procedure DoArc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); virtual; abstract;
    procedure DoBezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); virtual; abstract;
    procedure DoText(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); virtual; abstract;
    procedure DoDisc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor); virtual; abstract;
    { polygone a degrade lineaire dans le document ; par defaut : couleur moyenne unie }
    procedure DoGradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); virtual;
  public
    constructor Create; override;
    destructor Destroy; override;
    { document complet (statique + dynamique) }
    function BuildDocument: string; virtual; abstract;
    procedure BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
      ABack: TColor); override;
    procedure EndLayer; override;
    procedure Present(ACanvas: TCanvas); override;
    procedure SetBackdrop(ABackdrop: TBitmap); override;
    procedure CopyToClipboard; override;
    function TextWidth(const AText: string; AFont: TFont): Integer; override;
    function TextHeight(const AText: string; AFont: TFont): Integer; override;
    procedure Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke); override;
    procedure Polyline(const AP: array of TPointF; const AStroke: TChartStroke); override;
    procedure Polygon(const AP: array of TPointF; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); override;
    procedure Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); override;
    procedure Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); override;
    procedure Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor); override;
    function NativeGradient: Boolean; override;
    procedure GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer; AVertical: Boolean;
      const AStroke: TChartStroke); override;
    procedure GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); override;
    property IncludeDynamic: Boolean read FIncludeDynamic write FIncludeDynamic;
  end;

implementation

constructor TChartRendererMirror.Create;
begin
  inherited Create;
  FDisplay := TChartRendererGDIPlus.Create;
  FStaticDoc := TStringBuilder.Create;
  FDynDoc := TStringBuilder.Create;
  FDoc := FStaticDoc;
  FStaticBmp := TBitmap.Create;
  FStaticBmp.PixelFormat := pf24bit;
  FFrameBmp := TBitmap.Create;
  FFrameBmp.PixelFormat := pf24bit;
  FMeasure := TBitmap.Create;
  FMeasure.SetSize(8, 8);
  FFS := TFormatSettings.Create;
  FFS.DecimalSeparator := '.';
  FIncludeDynamic := True;
end;

destructor TChartRendererMirror.Destroy;
begin
  FMeasure.Free;
  FFrameBmp.Free;
  FStaticBmp.Free;
  FDynDoc.Free;
  FStaticDoc.Free;
  FDisplay.Free;
  inherited Destroy;
end;

{ ---- utilitaires ---- }

function TChartRendererMirror.Num(AValue: Double): string;
begin
  Result := FormatFloat('0.###', AValue, FFS);
  if Result = '-0' then Result := '0';
end;

function TChartRendererMirror.Hex(AC: TColor): string;
var
  V: Cardinal;
begin
  V := ColorToRGB(AC);
  Result := Format('#%.2x%.2x%.2x', [GetRValue(V), GetGValue(V), GetBValue(V)]);
end;

function TChartRendererMirror.Opacity(AA: Integer): string;
begin
  Result := Num(EnsureRange(AA, 0, 255) / 255);
end;

procedure TChartRendererMirror.FontInfo(AFont: TFont; out AAscent, AEm, ACell: Single);
var
  TM: TTextMetric;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  GetTextMetrics(FMeasure.Canvas.Handle, TM);
  AAscent := TM.tmAscent;
  AEm := Max(TM.tmHeight - TM.tmInternalLeading, 1);
  ACell := TM.tmHeight;
end;

function TChartRendererMirror.StaticText: string;
begin
  Result := FStaticDoc.ToString;
end;

function TChartRendererMirror.DynamicText: string;
begin
  if FIncludeDynamic then Result := FDynDoc.ToString else Result := '';
end;

function TChartRendererMirror.LayerText(ALayer: TChartLayer): string;
begin
  if ALayer = clyStatic then Result := FStaticDoc.ToString else Result := FDynDoc.ToString;
end;

function TChartRendererMirror.BackColor: TColor;
begin
  Result := FBack;
end;

function TChartRendererMirror.Transparent: Boolean;
begin
  Result := Assigned(FBackdrop);
end;

procedure TChartRendererMirror.SaveText(const AFileName, AText: string);
var
  FS: TFileStream;
  B: TBytes;
begin
  B := TEncoding.UTF8.GetBytes(AText);
  FS := TFileStream.Create(AFileName, fmCreate);
  try
    if Length(B) > 0 then FS.WriteBuffer(B[0], Length(B));
  finally
    FS.Free;
  end;
end;

procedure TChartRendererMirror.SaveRaster(const AFileName: string);
var
  Png: TPngImage;
begin
  if not FNative then
  begin
    FDisplay.SaveToFile(AFileName);
    Exit;
  end;
  if SameText(ExtractFileExt(AFileName), '.png') then
  begin
    Png := TPngImage.Create;
    try
      Png.Assign(FFrameBmp);
      Png.SaveToFile(AFileName);
    finally
      Png.Free;
    end;
  end
  else
    FFrameBmp.SaveToFile(AFileName);
end;

procedure TChartRendererMirror.CopyText(const AText: string);
begin
  Clipboard.Open;
  try
    if FNative then
      Clipboard.Assign(FFrameBmp)
    else
      FDisplay.CopyToClipboard;
    Clipboard.AsText := AText;
  finally
    Clipboard.Close;
  end;
end;

{ fond du bitmap : image du parent (composant transparent) ou couleur du composant }
procedure TChartRendererMirror.FillBase(ABitmap: TBitmap);
begin
  ABitmap.SetSize(Width, Height);
  if Assigned(FBackdrop) and (FBackdrop.Width = Width) and (FBackdrop.Height = Height) then
    ABitmap.Canvas.Draw(0, 0, FBackdrop)
  else
  begin
    ABitmap.Canvas.Brush.Style := bsSolid;
    ABitmap.Canvas.Brush.Color := FBack;
    ABitmap.Canvas.FillRect(Rect(0, 0, Width, Height));
  end;
end;

{ ---- a redefinir ---- }

function TChartRendererMirror.NativeAvailable: Boolean;
begin
  Result := False;
end;

procedure TChartRendererMirror.NativePaint(ALayer: TChartLayer; const ADoc: string;
  ABitmap: TBitmap);
begin
end;

function TChartRendererMirror.BuildLayerDocument(ALayer: TChartLayer): string;
begin
  Result := '';
end;

{ ---- surface ---- }

procedure TChartRendererMirror.BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
  ABack: TColor);
begin
  AWidth := Max(AWidth, 1);
  AHeight := Max(AHeight, 1);
  FLayer := ALayer;
  if ALayer = clyStatic then
  begin
    FNative := (not FNativeFailed) and NativeAvailable;
    FBack := ABack;
    FStaticDoc.Clear;
    FDynDoc.Clear;
    FDoc := FStaticDoc;
  end
  else
  begin
    FDynDoc.Clear;
    FDoc := FDynDoc;
  end;
  SetSize(AWidth, AHeight);
  if not FNative then FDisplay.BeginLayer(ALayer, AWidth, AHeight, ABack);
  DoBeginLayer(ALayer, AWidth, AHeight);
end;

procedure TChartRendererMirror.EndLayer;
begin
  if not FNative then
  begin
    FDisplay.EndLayer;
    Exit;
  end;
  try
    if FLayer = clyStatic then
    begin
      { statique : rasterise une fois, garde en cache }
      FillBase(FStaticBmp);
      NativePaint(clyStatic, BuildLayerDocument(clyStatic), FStaticBmp);
      FFrameBmp.SetSize(Width, Height);
      FFrameBmp.Canvas.Draw(0, 0, FStaticBmp);
    end
    else
    begin
      { dynamique : recopie du statique puis calque dynamique par-dessus }
      FFrameBmp.SetSize(Width, Height);
      FFrameBmp.Canvas.Draw(0, 0, FStaticBmp);
      if FDynDoc.Length > 0 then
        NativePaint(clyDynamic, BuildLayerDocument(clyDynamic), FFrameBmp);
    end;
  except
    { erreur du moteur externe : repli GDI+ pour les rendus suivants }
    FNativeFailed := True;
  end;
end;

procedure TChartRendererMirror.Present(ACanvas: TCanvas);
begin
  if FNative then
    ACanvas.Draw(0, 0, FFrameBmp)
  else
    FDisplay.Present(ACanvas);
end;

procedure TChartRendererMirror.SetBackdrop(ABackdrop: TBitmap);
begin
  FBackdrop := ABackdrop;
  FDisplay.SetBackdrop(ABackdrop);
end;

procedure TChartRendererMirror.CopyToClipboard;
begin
  CopyText(BuildDocument);
end;

function TChartRendererMirror.TextWidth(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextWidth(AText);
end;

function TChartRendererMirror.TextHeight(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextHeight(AText);
end;

{ ---- primitives : document (+ repli GDI+ si pas de bibliotheque) ---- }

procedure TChartRendererMirror.Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke);
begin
  if not FNative then FDisplay.Line(AX1, AY1, AX2, AY2, AStroke);
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  DoLine(AX1, AY1, AX2, AY2, AStroke);
end;

procedure TChartRendererMirror.Polyline(const AP: array of TPointF; const AStroke: TChartStroke);
begin
  if not FNative then FDisplay.Polyline(AP, AStroke);
  if (Length(AP) < 2) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  DoPolyline(AP, AStroke);
end;

procedure TChartRendererMirror.Polygon(const AP: array of TPointF; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if not FNative then FDisplay.Polygon(AP, AFill, AStroke);
  if Length(AP) < 3 then Exit;
  DoPolygon(AP, AFill, AStroke);
end;

function TChartRendererMirror.NativeGradient: Boolean;
begin
  Result := True;
end;

procedure TChartRendererMirror.DoGradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
begin
  DoPolygon(AP, ChartFill(ChartBlend(AFrom, ATo, 0.5), AAlpha), NoStroke);
end;

{ ecran : degrade natif du moteur d'affichage ; document : degrade du format (SVG) ou couleur moyenne }
procedure TChartRendererMirror.GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
begin
  if not FNative then
  begin
    if FDisplay.NativeGradient then
      FDisplay.GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2)
    else
      FDisplay.Polygon(AP, ChartFill(ChartBlend(AFrom, ATo, 0.5), AAlpha), NoStroke);
  end;
  if Length(AP) < 3 then Exit;
  DoGradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
end;

procedure TChartRendererMirror.GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer;
  AVertical: Boolean; const AStroke: TChartStroke);
var
  Q: array[0..3] of TPointF;
begin
  if (AW <= 0) or (AH <= 0) then Exit;
  if not FNative then FDisplay.GradientRect(AX, AY, AW, AH, AFrom, ATo, AAlpha, AVertical, AStroke);
  Q[0] := PointF(AX, AY);
  Q[1] := PointF(AX + AW, AY);
  Q[2] := PointF(AX + AW, AY + AH);
  Q[3] := PointF(AX, AY + AH);
  if AVertical then
    DoGradientPolygon(Q, AFrom, ATo, AAlpha, AX, AY, AX, AY + AH)
  else
    DoGradientPolygon(Q, AFrom, ATo, AAlpha, AX, AY, AX + AW, AY);
  if AStroke.Width > 0 then DoRectangle(AX, AY, AW, AH, NoFill, AStroke);
end;

procedure TChartRendererMirror.Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if not FNative then FDisplay.Ellipse(ACX, ACY, ARX, ARY, AFill, AStroke);
  if (ARX <= 0) or (ARY <= 0) then Exit;
  DoEllipse(ACX, ACY, ARX, ARY, AFill, AStroke);
end;

procedure TChartRendererMirror.Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if not FNative then FDisplay.Rectangle(AX, AY, AW, AH, AFill, AStroke);
  if AW < 0 then
  begin
    AX := AX + AW;
    AW := -AW;
  end;
  if AH < 0 then
  begin
    AY := AY + AH;
    AH := -AH;
  end;
  DoRectangle(AX, AY, AW, AH, AFill, AStroke);
end;

procedure TChartRendererMirror.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
  const AStroke: TChartStroke);
begin
  if not FNative then FDisplay.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg, AStroke);
  if (ARadius < 0.5) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  DoArc(ACX, ACY, ARadius, AStartDeg, ASweepDeg, AStroke);
end;

procedure TChartRendererMirror.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
  const AStroke: TChartStroke);
begin
  if not FNative then FDisplay.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4, AStroke);
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  DoBezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4, AStroke);
end;

procedure TChartRendererMirror.Text(AX, AY: Single; const AText: string; AFont: TFont;
  AColor: TColor);
begin
  if not FNative then FDisplay.Text(AX, AY, AText, AFont, AColor);
  if AText = '' then Exit;
  DoText(Round(AX), Round(AY), AText, AFont, AColor);
end;

procedure TChartRendererMirror.Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor);
begin
  if not FNative then FDisplay.Disc(ACX, ACY, ARadius, ACenter, AEdge);
  if ARadius <= 0 then Exit;
  DoDisc(ACX, ACY, ARadius, ACenter, AEdge);
end;

end.
