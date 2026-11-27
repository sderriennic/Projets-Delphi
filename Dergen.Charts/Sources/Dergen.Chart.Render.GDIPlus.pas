{******************************************************************************
 * Dergen.Chart.Render.GDIPlus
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
unit Dergen.Chart.Render.GDIPlus;

{ Moteur de rendu GDI+ (Delphi 10.2) pour Dergen.Chart.Render
  Deux bitmaps : calque statique (cache) et image finale (statique + calque dynamique) }

interface

uses
  Winapi.Windows, Winapi.GDIPAPI, Winapi.GDIPOBJ,
  System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Clipbrd, Vcl.Imaging.pngimage, Dergen.Chart.Render, Dergen.Chart.Render.GDIText;

type
  TChartRendererGDIPlus = class(TChartRenderer)
  private
    FStatic, FFrame, FMeasure, FTarget: TBitmap;
    FBackdrop: TBitmap;      { reference, non possede }
    FG: TGPGraphics;
    function MakePen(const AStroke: TChartStroke): TGPPen;
    function MakeBrush(const AF: TChartFill): TGPSolidBrush;
  public
    constructor Create; override;
    destructor Destroy; override;
    procedure BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
      ABack: TColor); override;
    procedure EndLayer; override;
    procedure Present(ACanvas: TCanvas); override;
    function EngineName: string; override;
    procedure SetBackdrop(ABackdrop: TBitmap); override;
    procedure SaveToFile(const AFileName: string); override;
    procedure CopyToClipboard; override;
    function TextWidth(const AText: string; AFont: TFont): Integer; override;
    function TextHeight(const AText: string; AFont: TFont): Integer; override;
    procedure Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke); override;
    procedure Polyline(const AP: array of TPointF; const AStroke: TChartStroke); override;
    procedure Polygon(const AP: array of TPointF; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    function NativeGradient: Boolean; override;
    procedure GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer; AVertical: Boolean;
      const AStroke: TChartStroke); override;
    procedure GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); override;
    procedure Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); override;
    procedure Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); override;
    procedure Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); override;
    procedure TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont; AColor: TColor;
      AAngleDeg: Single); override;
  end;

implementation

function ToARGB(AC: TColor; AA: Integer): ARGB;
var
  V: Cardinal;
begin
  V := ColorToRGB(AC);
  Result := (Cardinal(EnsureRange(AA, 0, 255)) shl 24) or (Cardinal(GetRValue(V)) shl 16) or
            (Cardinal(GetGValue(V)) shl 8) or Cardinal(GetBValue(V));
end;

constructor TChartRendererGDIPlus.Create;
begin
  inherited Create;
  FStatic := TBitmap.Create;
  FStatic.PixelFormat := pf24bit;
  FFrame := TBitmap.Create;
  FFrame.PixelFormat := pf24bit;
  FMeasure := TBitmap.Create;
  FMeasure.PixelFormat := pf24bit;
  FMeasure.SetSize(8, 8);
end;

destructor TChartRendererGDIPlus.Destroy;
begin
  FG.Free;
  FStatic.Free;
  FFrame.Free;
  FMeasure.Free;
  inherited Destroy;
end;

function TChartRendererGDIPlus.MakePen(const AStroke: TChartStroke): TGPPen;
begin
  Result := TGPPen.Create(ToARGB(AStroke.Color, AStroke.Alpha), AStroke.Width);
  case AStroke.Dash of
    cdDot: Result.SetDashStyle(DashStyleDot);
    cdDash: Result.SetDashStyle(DashStyleDash);
  end;
end;

function TChartRendererGDIPlus.MakeBrush(const AF: TChartFill): TGPSolidBrush;
begin
  Result := TGPSolidBrush.Create(ToARGB(AF.Color, AF.Alpha));
end;

procedure TChartRendererGDIPlus.BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
  ABack: TColor);
begin
  FreeAndNil(FG);
  AWidth := Max(AWidth, 1);
  AHeight := Max(AHeight, 1);
  if ALayer = clyStatic then
  begin
    FStatic.SetSize(AWidth, AHeight);
    FTarget := FStatic;
    if Assigned(FBackdrop) and (FBackdrop.Width = AWidth) and (FBackdrop.Height = AHeight) then
      FTarget.Canvas.Draw(0, 0, FBackdrop)
    else
    begin
      FTarget.Canvas.Brush.Style := bsSolid;
      FTarget.Canvas.Brush.Color := ABack;
      FTarget.Canvas.FillRect(Rect(0, 0, AWidth, AHeight));
    end;
    SetSize(AWidth, AHeight);
  end
  else
  begin
    FFrame.SetSize(FStatic.Width, FStatic.Height);
    FFrame.Canvas.Draw(0, 0, FStatic);
    FTarget := FFrame;
  end;
  FG := TGPGraphics.Create(FTarget.Canvas.Handle);
  FG.SetSmoothingMode(SmoothingModeAntiAlias);
end;

procedure TChartRendererGDIPlus.EndLayer;
begin
  FreeAndNil(FG);
  FTarget := nil;
end;

function TChartRendererGDIPlus.EngineName: string;
begin
  Result := 'GDI+';
end;

procedure TChartRendererGDIPlus.Present(ACanvas: TCanvas);
begin
  ACanvas.Draw(0, 0, FFrame);
end;

procedure TChartRendererGDIPlus.SetBackdrop(ABackdrop: TBitmap);
begin
  FBackdrop := ABackdrop;
end;

procedure TChartRendererGDIPlus.SaveToFile(const AFileName: string);
var
  Png: TPngImage;
begin
  if SameText(ExtractFileExt(AFileName), '.png') then
  begin
    Png := TPngImage.Create;
    try
      Png.Assign(FFrame);
      Png.SaveToFile(AFileName);
    finally
      Png.Free;
    end;
  end
  else
    FFrame.SaveToFile(AFileName);
end;

procedure TChartRendererGDIPlus.CopyToClipboard;
begin
  Clipboard.Assign(FFrame);
end;

function TChartRendererGDIPlus.TextWidth(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextWidth(AText);
end;

function TChartRendererGDIPlus.TextHeight(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextHeight(AText);
end;

procedure TChartRendererGDIPlus.Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke);
var
  Pen: TGPPen;
begin
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Pen := MakePen(AStroke);
  try
    FG.DrawLine(Pen, AX1, AY1, AX2, AY2);
  finally
    Pen.Free;
  end;
end;

procedure TChartRendererGDIPlus.Polyline(const AP: array of TPointF; const AStroke: TChartStroke);
var
  Pen: TGPPen;
begin
  if (Length(AP) < 2) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Pen := MakePen(AStroke);
  try
    FG.DrawLines(Pen, PGPPointF(@AP[0]), Length(AP));
  finally
    Pen.Free;
  end;
end;

procedure TChartRendererGDIPlus.Polygon(const AP: array of TPointF; const AFill: TChartFill;
  const AStroke: TChartStroke);
var
  Pen: TGPPen;
  Br: TGPSolidBrush;
begin
  if Length(AP) < 3 then Exit;
  if AFill.Alpha > 0 then
  begin
    Br := MakeBrush(AFill);
    try
      FG.FillPolygon(Br, PGPPointF(@AP[0]), Length(AP));
    finally
      Br.Free;
    end;
  end;
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
  begin
    Pen := MakePen(AStroke);
    try
      FG.DrawPolygon(Pen, PGPPointF(@AP[0]), Length(AP));
    finally
      Pen.Free;
    end;
  end;
end;

function TChartRendererGDIPlus.NativeGradient: Boolean;
begin
  Result := True;
end;

{ rectangle a degrade lineaire natif GDI+ : continu, sans bandes }
procedure TChartRendererGDIPlus.GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer;
  AVertical: Boolean; const AStroke: TChartStroke);
var
  Br: TGPLinearGradientBrush;
  Q1, Q2: TGPPointF;
begin
  if (AW <= 0) or (AH <= 0) then Exit;
  Q1.X := AX;
  Q1.Y := AY;
  if AVertical then
  begin
    Q2.X := AX;
    Q2.Y := AY + AH;
  end
  else
  begin
    Q2.X := AX + AW;
    Q2.Y := AY;
  end;
  Br := TGPLinearGradientBrush.Create(Q1, Q2, ToARGB(AFrom, AAlpha), ToARGB(ATo, AAlpha));
  try
    Br.SetWrapMode(WrapModeTileFlipXY);
    FG.FillRectangle(Br, AX, AY, AW, AH);
  finally
    Br.Free;
  end;
  if AStroke.Width > 0 then
    Rectangle(AX, AY, AW, AH, NoFill, AStroke);
end;

{ degrade lineaire natif GDI+ : continu, sans couture entre tranches }
procedure TChartRendererGDIPlus.GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
var
  Br: TGPLinearGradientBrush;
  Q1, Q2: TGPPointF;
begin
  if Length(AP) < 3 then Exit;
  if (Abs(AX2 - AX1) < 0.01) and (Abs(AY2 - AY1) < 0.01) then
  begin
    inherited GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  Q1.X := AX1;
  Q1.Y := AY1;
  Q2.X := AX2;
  Q2.Y := AY2;
  Br := TGPLinearGradientBrush.Create(Q1, Q2, ToARGB(AFrom, AAlpha), ToARGB(ATo, AAlpha));
  try
    Br.SetWrapMode(WrapModeTileFlipXY);
    FG.FillPolygon(Br, PGPPointF(@AP[0]), Length(AP));
  finally
    Br.Free;
  end;
end;

procedure TChartRendererGDIPlus.Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
var
  Pen: TGPPen;
  Br: TGPSolidBrush;
begin
  if AFill.Alpha > 0 then
  begin
    Br := MakeBrush(AFill);
    try
      FG.FillEllipse(Br, ACX - ARX, ACY - ARY, 2 * ARX, 2 * ARY);
    finally
      Br.Free;
    end;
  end;
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
  begin
    Pen := MakePen(AStroke);
    try
      FG.DrawEllipse(Pen, ACX - ARX, ACY - ARY, 2 * ARX, 2 * ARY);
    finally
      Pen.Free;
    end;
  end;
end;

procedure TChartRendererGDIPlus.Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
var
  Pen: TGPPen;
  Br: TGPSolidBrush;
begin
  if AFill.Alpha > 0 then
  begin
    Br := MakeBrush(AFill);
    try
      FG.FillRectangle(Br, AX, AY, AW, AH);
    finally
      Br.Free;
    end;
  end;
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
  begin
    Pen := MakePen(AStroke);
    try
      FG.DrawRectangle(Pen, AX, AY, AW, AH);
    finally
      Pen.Free;
    end;
  end;
end;

procedure TChartRendererGDIPlus.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
  const AStroke: TChartStroke);
var
  Pen: TGPPen;
begin
  if (ARadius < 0.5) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Pen := MakePen(AStroke);
  try
    FG.DrawArc(Pen, ACX - ARadius, ACY - ARadius, 2 * ARadius, 2 * ARadius, AStartDeg, ASweepDeg);
  finally
    Pen.Free;
  end;
end;

procedure TChartRendererGDIPlus.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
  const AStroke: TChartStroke);
var
  Pen: TGPPen;
begin
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Pen := MakePen(AStroke);
  try
    FG.DrawBezier(Pen, AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4);
  finally
    Pen.Free;
  end;
end;

procedure TChartRendererGDIPlus.Text(AX, AY: Single; const AText: string; AFont: TFont;
  AColor: TColor);
begin
  with FTarget.Canvas do
  begin
    Font.Assign(AFont);
    Font.Color := AColor;
    Brush.Style := bsClear;
    TextOut(Round(AX), Round(AY), AText);
  end;
end;

procedure TChartRendererGDIPlus.TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont;
  AColor: TColor; AAngleDeg: Single);
var
  P: TPoint;
begin
  if AText = '' then Exit;
  { position d'apres l'encre reelle (voir Dergen.Chart.Render.GDIText) : le texte est centre en (CX, CY) }
  P := ChartRotatedTextOrigin(AFont, AText, ACX, ACY, AAngleDeg);
  with FTarget.Canvas do
  begin
    Font.Assign(AFont);
    Font.Handle := ChartRotatedFontHandle(AFont, FTarget.Canvas, AAngleDeg);
    Font.Color := AColor;
    Brush.Style := bsClear;
    TextOut(P.X, P.Y, AText);
  end;
end;

initialization
  RegisterChartRenderer(rsGDIPlus, TChartRendererGDIPlus);

end.
