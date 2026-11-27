{******************************************************************************
 * Dergen.Chart.Render.GDI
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
unit Dergen.Chart.Render.GDI;

{ Moteur de rendu GDI "de base" (canvas VCL, Delphi 10.2) pour Dergen.Chart.Render
  Memes calques que GDI+ (statique en cache + image finale) mais avec les seules fonctions de
  TCanvas : pas de lissage (traits crenneles), pas de transparence reelle (une couleur
  translucide est melangee au fond du calque), tirets limites aux traits de 1 pixel.
  Sert de reference "sans GDI+" et de repli le plus compatible. }

interface

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Clipbrd, Vcl.Imaging.pngimage, Dergen.Chart.Render, Dergen.Chart.Render.GDIText;

type
  { sommet pour GradientFill (msimg32), declare ici pour ne pas dependre de la version de l'unite Winapi }
  TGradVertex = record
    X, Y: Longint;
    R, G, B, A: Word;
  end;

  TChartRendererGDI = class(TChartRenderer)
  private
    FStatic, FFrame, FMeasure, FTarget, FAlphaTmp: TBitmap;
    FAlphaBox: TRect;
    FBackdrop: TBitmap;      { reference, non possede }
    FBack: TColor;
    procedure SetPen(const AStroke: TChartStroke);
    procedure SetBrush(const AF: TChartFill);
    function Mix(AC: TColor; AA: Integer): TColor;
    function Pt(AX, AY: Single): TPoint;
    function Translucent(const AF: TChartFill): Boolean;
    procedure BeginAlpha(const ABox: TRect);
    procedure EndAlpha(AAlpha: Integer);
    procedure SetVertex(var AV: TGradVertex; AX, AY: Integer; AColor: TColor);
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
    procedure Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    function NativeGradient: Boolean; override;
    procedure GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer; AVertical: Boolean;
      const AStroke: TChartStroke); override;
    procedure GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); override;
    procedure Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); override;
    procedure Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); override;
    procedure Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); override;
    procedure TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont; AColor: TColor;
      AAngleDeg: Single); override;
  end;

implementation

const
  GradModeRectH = 0;
  GradModeRectV = 1;
  GradModeTriangle = 2;

function ChartGradientFill(ADC: HDC; AVertex: Pointer; ANumVertex: ULONG; AMesh: Pointer;
  ANumMesh, AMode: ULONG): BOOL; stdcall; external 'msimg32.dll' name 'GradientFill';

constructor TChartRendererGDI.Create;
begin
  inherited Create;
  FStatic := TBitmap.Create;
  FStatic.PixelFormat := pf24bit;
  FFrame := TBitmap.Create;
  FFrame.PixelFormat := pf24bit;
  FMeasure := TBitmap.Create;
  FMeasure.PixelFormat := pf24bit;
  FMeasure.SetSize(8, 8);
  FAlphaTmp := TBitmap.Create;
  FAlphaTmp.PixelFormat := pf24bit;
  FBack := clWhite;
end;

destructor TChartRendererGDI.Destroy;
begin
  FStatic.Free;
  FFrame.Free;
  FMeasure.Free;
  FAlphaTmp.Free;
  inherited Destroy;
end;

function TChartRendererGDI.EngineName: string;
begin
  Result := 'GDI (canvas VCL)';
end;

{ melange la couleur au fond du calque : seule facon d'approcher la transparence en GDI }
function TChartRendererGDI.Mix(AC: TColor; AA: Integer): TColor;
begin
  if AA >= 255 then Result := ColorToRGB(AC)
  else Result := ChartBlend(FBack, ColorToRGB(AC), AA / 255);
end;

function TChartRendererGDI.Pt(AX, AY: Single): TPoint;
begin
  Result := Point(Round(AX), Round(AY));
end;

{ vraie transparence d'un remplissage : copie du fond, forme opaque, puis fond remis avec (255 - alpha) }
function TChartRendererGDI.Translucent(const AF: TChartFill): Boolean;
begin
  Result := (AF.Alpha > 0) and (AF.Alpha < 255);
end;

procedure TChartRendererGDI.BeginAlpha(const ABox: TRect);
begin
  FAlphaBox := ABox;
  IntersectRect(FAlphaBox, FAlphaBox, Rect(0, 0, FTarget.Width, FTarget.Height));
  if IsRectEmpty(FAlphaBox) then Exit;
  FAlphaTmp.SetSize(FAlphaBox.Right - FAlphaBox.Left, FAlphaBox.Bottom - FAlphaBox.Top);
  BitBlt(FAlphaTmp.Canvas.Handle, 0, 0, FAlphaTmp.Width, FAlphaTmp.Height, FTarget.Canvas.Handle,
    FAlphaBox.Left, FAlphaBox.Top, SRCCOPY);
end;

procedure TChartRendererGDI.EndAlpha(AAlpha: Integer);
var
  BF: TBlendFunction;
begin
  if IsRectEmpty(FAlphaBox) then Exit;
  BF.BlendOp := AC_SRC_OVER;
  BF.BlendFlags := 0;
  BF.SourceConstantAlpha := 255 - AAlpha;
  BF.AlphaFormat := 0;
  AlphaBlend(FTarget.Canvas.Handle, FAlphaBox.Left, FAlphaBox.Top, FAlphaTmp.Width, FAlphaTmp.Height,
    FAlphaTmp.Canvas.Handle, 0, 0, FAlphaTmp.Width, FAlphaTmp.Height, BF);
end;

procedure TChartRendererGDI.SetPen(const AStroke: TChartStroke);
begin
  with FTarget.Canvas.Pen do
  begin
    Color := Mix(AStroke.Color, AStroke.Alpha);
    Width := Max(1, Round(AStroke.Width));
    if (AStroke.Dash <> cdSolid) and (Width = 1) then
    begin
      if AStroke.Dash = cdDot then Style := psDot else Style := psDash;
    end
    else
      Style := psSolid;
  end;
end;

procedure TChartRendererGDI.SetBrush(const AF: TChartFill);
begin
  with FTarget.Canvas.Brush do
    if AF.Alpha = 0 then
      Style := bsClear
    else
    begin
      Style := bsSolid;
      Color := Mix(AF.Color, AF.Alpha);
    end;
end;

procedure TChartRendererGDI.BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
  ABack: TColor);
begin
  AWidth := Max(AWidth, 1);
  AHeight := Max(AHeight, 1);
  if ALayer = clyStatic then
  begin
    FBack := ColorToRGB(ABack);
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
end;

procedure TChartRendererGDI.EndLayer;
begin
  FTarget := nil;
end;

procedure TChartRendererGDI.Present(ACanvas: TCanvas);
begin
  ACanvas.Draw(0, 0, FFrame);
end;

procedure TChartRendererGDI.SetBackdrop(ABackdrop: TBitmap);
begin
  FBackdrop := ABackdrop;
end;

procedure TChartRendererGDI.SaveToFile(const AFileName: string);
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

procedure TChartRendererGDI.CopyToClipboard;
begin
  Clipboard.Assign(FFrame);
end;

function TChartRendererGDI.TextWidth(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextWidth(AText);
end;

function TChartRendererGDI.TextHeight(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextHeight(AText);
end;

procedure TChartRendererGDI.Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke);
begin
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  SetPen(AStroke);
  FTarget.Canvas.MoveTo(Round(AX1), Round(AY1));
  FTarget.Canvas.LineTo(Round(AX2), Round(AY2));
end;

procedure TChartRendererGDI.Polyline(const AP: array of TPointF; const AStroke: TChartStroke);
var
  Q: TArray<TPoint>;
  I: Integer;
begin
  if (Length(AP) < 2) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  SetLength(Q, Length(AP));
  for I := 0 to High(AP) do Q[I] := Pt(AP[I].X, AP[I].Y);
  SetPen(AStroke);
  FTarget.Canvas.Polyline(Q);
end;

procedure TChartRendererGDI.Polygon(const AP: array of TPointF; const AFill: TChartFill;
  const AStroke: TChartStroke);
var
  Q: TArray<TPoint>;
  I, X0, X1, Y0, Y1: Integer;
begin
  if Length(AP) < 3 then Exit;
  SetLength(Q, Length(AP));
  for I := 0 to High(AP) do Q[I] := Pt(AP[I].X, AP[I].Y);
  if Translucent(AFill) then
  begin
    X0 := Q[0].X; X1 := X0; Y0 := Q[0].Y; Y1 := Y0;
    for I := 1 to High(Q) do
    begin
      X0 := Min(X0, Q[I].X); X1 := Max(X1, Q[I].X);
      Y0 := Min(Y0, Q[I].Y); Y1 := Max(Y1, Q[I].Y);
    end;
    BeginAlpha(Rect(X0 - 1, Y0 - 1, X1 + 2, Y1 + 2));
    FTarget.Canvas.Brush.Style := bsSolid;
    FTarget.Canvas.Brush.Color := ColorToRGB(AFill.Color);
    FTarget.Canvas.Pen.Style := psClear;
    FTarget.Canvas.Polygon(Q);
    EndAlpha(AFill.Alpha);
    if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
    begin
      FTarget.Canvas.Brush.Style := bsClear;
      SetPen(AStroke);
      FTarget.Canvas.Polygon(Q);
    end;
    Exit;
  end;
  SetBrush(AFill);
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
    SetPen(AStroke)
  else
    FTarget.Canvas.Pen.Style := psClear;
  FTarget.Canvas.Polygon(Q);
end;

procedure TChartRendererGDI.Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if Translucent(AFill) then
  begin
    BeginAlpha(Rect(Round(ACX - ARX) - 1, Round(ACY - ARY) - 1, Round(ACX + ARX) + 3, Round(ACY + ARY) + 3));
    FTarget.Canvas.Brush.Style := bsSolid;
    FTarget.Canvas.Brush.Color := ColorToRGB(AFill.Color);
    FTarget.Canvas.Pen.Style := psClear;
    FTarget.Canvas.Ellipse(Round(ACX - ARX), Round(ACY - ARY), Round(ACX + ARX) + 1, Round(ACY + ARY) + 1);
    EndAlpha(AFill.Alpha);
    if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
    begin
      FTarget.Canvas.Brush.Style := bsClear;
      SetPen(AStroke);
      FTarget.Canvas.Ellipse(Round(ACX - ARX), Round(ACY - ARY), Round(ACX + ARX) + 1, Round(ACY + ARY) + 1);
    end;
    Exit;
  end;
  SetBrush(AFill);
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
    SetPen(AStroke)
  else
    FTarget.Canvas.Pen.Style := psClear;
  FTarget.Canvas.Ellipse(Round(ACX - ARX), Round(ACY - ARY), Round(ACX + ARX) + 1, Round(ACY + ARY) + 1);
end;

procedure TChartRendererGDI.Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if Translucent(AFill) then
  begin
    BeginAlpha(Rect(Round(AX) - 1, Round(AY) - 1, Round(AX + AW) + 3, Round(AY + AH) + 3));
    FTarget.Canvas.Brush.Style := bsSolid;
    FTarget.Canvas.Brush.Color := ColorToRGB(AFill.Color);
    FTarget.Canvas.Pen.Style := psClear;
    FTarget.Canvas.Rectangle(Round(AX), Round(AY), Round(AX + AW) + 1, Round(AY + AH) + 1);
    EndAlpha(AFill.Alpha);
    if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
    begin
      FTarget.Canvas.Brush.Style := bsClear;
      SetPen(AStroke);
      FTarget.Canvas.Rectangle(Round(AX), Round(AY), Round(AX + AW), Round(AY + AH));
    end;
    Exit;
  end;
  SetBrush(AFill);
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
    SetPen(AStroke)
  else
    FTarget.Canvas.Pen.Style := psClear;
  { avec un stylo "clear", GDI ne dessine pas la derniere ligne/colonne : +1 }
  if FTarget.Canvas.Pen.Style = psClear then
    FTarget.Canvas.Rectangle(Round(AX), Round(AY), Round(AX + AW) + 1, Round(AY + AH) + 1)
  else
    FTarget.Canvas.Rectangle(Round(AX), Round(AY), Round(AX + AW), Round(AY + AH));
end;

{ GDI trace les arcs dans le sens trigonometrique : un balayage horaire A0 -> A1 s'obtient en
  allant de A1 a A0 }
procedure TChartRendererGDI.SetVertex(var AV: TGradVertex; AX, AY: Integer; AColor: TColor);
var
  C: Longint;
begin
  C := ColorToRGB(AColor);
  AV.X := AX;
  AV.Y := AY;
  AV.R := Word(GetRValue(C)) shl 8;
  AV.G := Word(GetGValue(C)) shl 8;
  AV.B := Word(GetBValue(C)) shl 8;
  AV.A := 0;
end;

function TChartRendererGDI.NativeGradient: Boolean;
begin
  Result := True;
end;

{ degrade natif GDI (GradientFill de msimg32) : pas de bandes, transparence melangee au fond du calque }
procedure TChartRendererGDI.GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer;
  AVertical: Boolean; const AStroke: TChartStroke);
var
  V: array[0..1] of TGradVertex;
  M: array[0..1] of ULONG;
  X1, Y1, X2, Y2: Integer;
  Ok: Boolean;
begin
  if (AW <= 0) or (AH <= 0) then Exit;
  X1 := Round(AX);
  Y1 := Round(AY);
  X2 := Round(AX + AW);
  Y2 := Round(AY + AH);
  if (X2 <= X1) or (Y2 <= Y1) then Exit;
  SetVertex(V[0], X1, Y1, Mix(AFrom, AAlpha));
  SetVertex(V[1], X2, Y2, Mix(ATo, AAlpha));
  M[0] := 0;
  M[1] := 1;
  if AVertical then
    Ok := ChartGradientFill(FTarget.Canvas.Handle, @V[0], 2, @M[0], 1, GradModeRectV)
  else
    Ok := ChartGradientFill(FTarget.Canvas.Handle, @V[0], 2, @M[0], 1, GradModeRectH);
  if not Ok then
    inherited GradientRect(AX, AY, AW, AH, AFrom, ATo, AAlpha, AVertical, NoStroke);
  if AStroke.Width > 0 then Rectangle(AX, AY, AW, AH, NoFill, AStroke);
end;

{ polygone a degrade lineaire : zone de decoupe = polygone, puis bandes de triangles GradientFill
  (couleur unie avant le point 1 et apres le point 2, degrade entre les deux) }
procedure TChartRendererGDI.GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
var
  Q: TArray<TPoint>;
  Rgn: HRGN;
  I: Integer;
  DX, DY, Len, UX, UY, T, TMin, TMax, Ext, Pr: Double;
  C1, C2: TColor;

  procedure Band(AT0, AT1: Double; AC0, AC1: TColor);
  const
    TSel: array[0..3] of Integer = (0, 0, 1, 1);
    SSel: array[0..3] of Integer = (-1, 1, 1, -1);
  var
    V: array[0..3] of TGradVertex;
    M: array[0..5] of ULONG;
    K: Integer;
    TK: Double;
    CK: TColor;
  begin
    for K := 0 to 3 do
    begin
      if TSel[K] = 0 then
      begin
        TK := AT0;
        CK := AC0;
      end
      else
      begin
        TK := AT1;
        CK := AC1;
      end;
      SetVertex(V[K], Round(AX1 + UX * TK * Len - UY * SSel[K] * Ext),
        Round(AY1 + UY * TK * Len + UX * SSel[K] * Ext), CK);
    end;
    M[0] := 0;
    M[1] := 1;
    M[2] := 2;
    M[3] := 0;
    M[4] := 2;
    M[5] := 3;
    ChartGradientFill(FTarget.Canvas.Handle, @V[0], 4, @M[0], 2, GradModeTriangle);
  end;

begin
  if Length(AP) < 3 then Exit;
  DX := AX2 - AX1;
  DY := AY2 - AY1;
  Len := Hypot(DX, DY);
  if Len < 0.01 then
  begin
    inherited GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  UX := DX / Len;
  UY := DY / Len;
  SetLength(Q, Length(AP));
  TMin := 0;
  TMax := 1;
  Ext := 1;
  for I := 0 to High(AP) do
  begin
    Q[I] := Pt(AP[I].X, AP[I].Y);
    T := ((AP[I].X - AX1) * UX + (AP[I].Y - AY1) * UY) / Len;
    TMin := Min(TMin, T);
    TMax := Max(TMax, T);
    Pr := Abs(-(AP[I].X - AX1) * UY + (AP[I].Y - AY1) * UX);
    Ext := Max(Ext, Pr + 2);
  end;
  C1 := Mix(AFrom, AAlpha);
  C2 := Mix(ATo, AAlpha);
  Rgn := CreatePolygonRgn(Q[0], Length(Q), WINDING);
  if Rgn = 0 then Exit;
  try
    SelectClipRgn(FTarget.Canvas.Handle, Rgn);
    Band(TMin - 1 / Len, 1 / Len, C1, C1);
    Band(1 - 1 / Len, TMax + 1 / Len, C2, C2);
    Band(0, 1, C1, C2);
    SelectClipRgn(FTarget.Canvas.Handle, 0);
  finally
    DeleteObject(Rgn);
  end;
end;

procedure TChartRendererGDI.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
  const AStroke: TChartStroke);
var
  A0, A1: Double;
begin
  if (ARadius < 0.5) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) or (ASweepDeg = 0) then Exit;
  if Abs(ASweepDeg) >= 359.9 then
  begin
    Ellipse(ACX, ACY, ARadius, ARadius, NoFill, AStroke);
    Exit;
  end;
  if ASweepDeg > 0 then
  begin
    A0 := AStartDeg;
    A1 := AStartDeg + ASweepDeg;
  end
  else
  begin
    A0 := AStartDeg + ASweepDeg;
    A1 := AStartDeg;
  end;
  SetPen(AStroke);
  FTarget.Canvas.Brush.Style := bsClear;
  FTarget.Canvas.Arc(Round(ACX - ARadius), Round(ACY - ARadius), Round(ACX + ARadius), Round(ACY + ARadius),
    Round(ACX + ARadius * Cos(DegToRad(A1))), Round(ACY + ARadius * Sin(DegToRad(A1))),
    Round(ACX + ARadius * Cos(DegToRad(A0))), Round(ACY + ARadius * Sin(DegToRad(A0))));
end;

procedure TChartRendererGDI.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
  const AStroke: TChartStroke);
begin
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  SetPen(AStroke);
  FTarget.Canvas.PolyBezier([Pt(AX1, AY1), Pt(AX2, AY2), Pt(AX3, AY3), Pt(AX4, AY4)]);
end;

procedure TChartRendererGDI.Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor);
begin
  with FTarget.Canvas do
  begin
    Font.Assign(AFont);
    Font.Color := AColor;
    Brush.Style := bsClear;
    TextOut(Round(AX), Round(AY), AText);
  end;
end;

procedure TChartRendererGDI.TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont;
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
  RegisterChartRenderer(rsGDI, TChartRendererGDI);

end.
