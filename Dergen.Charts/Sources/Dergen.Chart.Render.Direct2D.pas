{******************************************************************************
 * Dergen.Chart.Render.Direct2D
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
unit Dergen.Chart.Render.Direct2D;

{ Moteur de rendu Direct2D (Delphi 10.2) pour Dergen.Chart.Render
  Fonctionnellement identique a Dergen.Chart.Render.GDIPlus (memes calques, memes primitives).

  Principe
    - Vcl.Direct2D / Winapi.D2D1 (fournis avec Delphi, aucune bibliotheque externe)
    - chaque calque est dessine dans un TBitmap 32 bits par un rendu Direct2D lie au DC du bitmap
      (anti-aliasing, alpha et geometries accelerees par le processeur graphique)
    - traits, tirets (decoupes ici), polygones, ellipses, rectangles, arcs, courbes de Bezier :
      geometries Direct2D en coordonnees flottantes
    - texte : dessine par GDI sur le meme bitmap. Les textes sont mis en file et ecrits seulement
      quand une primitive ulterieure les recouvre (ou en fin de calque) : l'ordre de superposition
      est respecte sans vider le rendu a chaque libelle
    - repli automatique sur GDI+ si Direct2D n'est pas disponible ou en cas d'erreur }

interface

uses
  Winapi.Windows, Winapi.D2D1,
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Math, System.Generics.Collections,
  Vcl.Graphics, Vcl.Clipbrd, Vcl.Imaging.pngimage, Vcl.Direct2D,
  Dergen.Chart.Render, Dergen.Chart.Render.GDIPlus;

type
  TD2DQueuedText = record
    X, Y: Integer;            { coin haut-gauche ; centre si Rotated }
    S: string;
    FontName: string;
    FontHeight: Integer;
    FontStyle: TFontStyles;
    Color: TColor;
    Rotated: Boolean;
    Angle: Single;
    Bounds: TRect;
  end;

  TChartRendererDirect2D = class(TChartRenderer)
  private
    FFB: TChartRenderer;                { repli GDI+ }
    FUseFB, FFailed, FDrawing: Boolean;
    FBackdrop: TBitmap;                 { reference, non possede }
    FStatic, FFrame, FMeasure: TBitmap;
    FTarget: TBitmap;
    FD: TDirect2DCanvas;
    FRT: ID2D1RenderTarget;
    FFactory: ID2D1Factory;
    FBrush: ID2D1SolidColorBrush;
    FTexts: TList<TD2DQueuedText>;
    procedure UseFallback;
    function StartDraw(ABitmap: TBitmap): Boolean;
    procedure StopDraw;
    procedure PrepareBitmap(ABitmap: TBitmap; AWidth, AHeight: Integer);
    procedure FlushTexts(AResume: Boolean);
    procedure Touch(AL, AT, ARadius, AB: Single);
    procedure QueueText(const AItem: TD2DQueuedText);
    procedure PaintText(const AT: TD2DQueuedText);
    procedure SetBrush(AC: TColor; AAlpha: Integer);
    function MakePath(const AP: array of TPointF; AFigure: Boolean; AClosed: Boolean): ID2D1PathGeometry;
    procedure StrokeDirect(const AP: array of TPointF; AClosed: Boolean; const AStroke: TChartStroke);
    procedure StrokePath(const AP: array of TPointF; AClosed: Boolean; const AStroke: TChartStroke);
    procedure StrokeDashed(const AQ: TArray<TPointF>; AClosed: Boolean; const AStroke: TChartStroke);
    procedure FillPoly(const AP: array of TPointF; const AFill: TChartFill);
    function LinearBrush(AFrom, ATo: TColor; AAlpha: Integer; AX1, AY1, AX2, AY2: Single): ID2D1LinearGradientBrush;
    function RadialBrush(ACenter, AEdge: TColor; ACX, ACY, ARadius: Single): ID2D1RadialGradientBrush;
    procedure BoundsOf(const AP: array of TPointF; AWidth: Single);
    function RasterCopy: TBitmap;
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
    function NativeGradient: Boolean; override;
    procedure GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer; AVertical: Boolean;
      const AStroke: TChartStroke); override;
    procedure GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); override;
    procedure Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor); override;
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
    procedure TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont; AColor: TColor;
      AAngleDeg: Single); override;
  end;

implementation

{$POINTERMATH ON}

{ ---- petites fonctions d'adaptation a Winapi.D2D1 (seul endroit a corriger si un nom differe) ---- }

function P2(AX, AY: Single): TD2D1Point2F;
begin
  Result.x := AX;
  Result.y := AY;
end;

function Rc2(AL, AT, ARadius, AB: Single): TD2D1RectF;
begin
  Result.left := AL;
  Result.top := AT;
  Result.right := ARadius;
  Result.bottom := AB;
end;

{ ---- construction / destruction ---- }

constructor TChartRendererDirect2D.Create;
begin
  inherited Create;
  FStatic := TBitmap.Create;
  FStatic.PixelFormat := pf32bit;
  FFrame := TBitmap.Create;
  FFrame.PixelFormat := pf32bit;
  FMeasure := TBitmap.Create;
  FMeasure.PixelFormat := pf24bit;
  FMeasure.SetSize(8, 8);
  FTexts := TList<TD2DQueuedText>.Create;
end;

destructor TChartRendererDirect2D.Destroy;
begin
  StopDraw;
  FTexts.Free;
  FFB.Free;
  FStatic.Free;
  FFrame.Free;
  FMeasure.Free;
  inherited Destroy;
end;

procedure TChartRendererDirect2D.UseFallback;
begin
  if FFB = nil then FFB := TChartRendererGDIPlus.Create;
  FFB.SetBackdrop(FBackdrop);
end;

{ ---- surface ---- }

{ fond (parent ou couleur) puis canal alpha opaque : Direct2D melange en alpha premultiplie }
procedure TChartRendererDirect2D.PrepareBitmap(ABitmap: TBitmap; AWidth, AHeight: Integer);
var
  Y, X: Integer;
  P: PByte;
begin
  ABitmap.PixelFormat := pf32bit;
  ABitmap.AlphaFormat := afIgnored;
  ABitmap.SetSize(AWidth, AHeight);
  for Y := 0 to AHeight - 1 do
  begin
    P := ABitmap.ScanLine[Y];
    for X := 0 to AWidth - 1 do
      P[X * 4 + 3] := 255;
  end;
end;

function TChartRendererDirect2D.StartDraw(ABitmap: TBitmap): Boolean;
begin
  Result := False;
  try
    FTarget := ABitmap;
    FD := TDirect2DCanvas.Create(ABitmap.Canvas, Rect(0, 0, ABitmap.Width, ABitmap.Height));
    FRT := FD.RenderTarget;
    FRT.GetFactory(FFactory);
    if Failed(FRT.CreateSolidColorBrush(D2D1ColorF(clBlack), nil, FBrush)) then
      raise Exception.Create('Direct2D : brosse indisponible');
    FD.BeginDraw;
    FDrawing := True;
    Result := True;
  except
    StopDraw;
  end;
end;

procedure TChartRendererDirect2D.StopDraw;
begin
  FBrush := nil;
  FFactory := nil;
  FRT := nil;
  FDrawing := False;
  FreeAndNil(FD);
  FTarget := nil;
  FTexts.Clear;
end;

procedure TChartRendererDirect2D.BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
  ABack: TColor);
var
  Ok: Boolean;
begin
  AWidth := Max(AWidth, 1);
  AHeight := Max(AHeight, 1);
  if ALayer = clyStatic then
    FUseFB := FFailed or not TDirect2DCanvas.Supported;
  if not FUseFB then
  begin
    if ALayer = clyStatic then
    begin
      FStatic.PixelFormat := pf32bit;
      FStatic.SetSize(AWidth, AHeight);
      if Assigned(FBackdrop) and (FBackdrop.Width = AWidth) and (FBackdrop.Height = AHeight) then
        FStatic.Canvas.Draw(0, 0, FBackdrop)
      else
      begin
        FStatic.Canvas.Brush.Style := bsSolid;
        FStatic.Canvas.Brush.Color := ABack;
        FStatic.Canvas.FillRect(Rect(0, 0, AWidth, AHeight));
      end;
      PrepareBitmap(FStatic, AWidth, AHeight);
      Ok := StartDraw(FStatic);
    end
    else
    begin
      FFrame.PixelFormat := pf32bit;
      FFrame.SetSize(FStatic.Width, FStatic.Height);
      FFrame.Canvas.Draw(0, 0, FStatic);
      PrepareBitmap(FFrame, FStatic.Width, FStatic.Height);
      Ok := StartDraw(FFrame);
    end;
    if not Ok then
    begin
      FFailed := True;
      FUseFB := True;
    end;
  end;
  if FUseFB then
  begin
    UseFallback;
    FFB.BeginLayer(ALayer, AWidth, AHeight, ABack);
    SetSize(AWidth, AHeight);
    Exit;
  end;
  SetSize(AWidth, AHeight);
end;

procedure TChartRendererDirect2D.EndLayer;
begin
  if FUseFB then
  begin
    FFB.EndLayer;
    Exit;
  end;
  if not FDrawing then Exit;
  if FTexts.Count > 0 then
    FlushTexts(False)          { EndDraw puis texte GDI }
  else
    FD.EndDraw;
  FDrawing := False;
  StopDraw;
end;

function TChartRendererDirect2D.EngineName: string;
begin
  if FUseFB then
    Result := 'GDI+ (repli depuis Direct2D)'
  else
    Result := 'Direct2D';
end;

procedure TChartRendererDirect2D.Present(ACanvas: TCanvas);
begin
  if FUseFB then
    FFB.Present(ACanvas)
  else
    ACanvas.Draw(0, 0, FFrame);
end;

procedure TChartRendererDirect2D.SetBackdrop(ABackdrop: TBitmap);
begin
  FBackdrop := ABackdrop;
  if FFB <> nil then FFB.SetBackdrop(ABackdrop);
end;

{ copie 24 bits de l'image finale (PNG, presse-papiers) }
function TChartRendererDirect2D.RasterCopy: TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(FFrame.Width, FFrame.Height);
  Result.Canvas.Draw(0, 0, FFrame);
end;

procedure TChartRendererDirect2D.SaveToFile(const AFileName: string);
var
  Bmp: TBitmap;
  Png: TPngImage;
begin
  if FUseFB then
  begin
    FFB.SaveToFile(AFileName);
    Exit;
  end;
  Bmp := RasterCopy;
  try
    if SameText(ExtractFileExt(AFileName), '.png') then
    begin
      Png := TPngImage.Create;
      try
        Png.Assign(Bmp);
        Png.SaveToFile(AFileName);
      finally
        Png.Free;
      end;
    end
    else
      Bmp.SaveToFile(AFileName);
  finally
    Bmp.Free;
  end;
end;

procedure TChartRendererDirect2D.CopyToClipboard;
var
  Bmp: TBitmap;
begin
  if FUseFB then
  begin
    FFB.CopyToClipboard;
    Exit;
  end;
  Bmp := RasterCopy;
  try
    Clipboard.Assign(Bmp);
  finally
    Bmp.Free;
  end;
end;

function TChartRendererDirect2D.TextWidth(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextWidth(AText);
end;

function TChartRendererDirect2D.TextHeight(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextHeight(AText);
end;

{ ---- texte differe ---- }

procedure TChartRendererDirect2D.PaintText(const AT: TD2DQueuedText);
var
  LF: TLogFont;
  W, H: Integer;
  Th, C, Sn: Double;
begin
  with FTarget.Canvas do
  begin
    Font.Name := AT.FontName;
    Font.Height := AT.FontHeight;
    Font.Style := AT.FontStyle;
    Font.Color := AT.Color;
    Brush.Style := bsClear;
    if not AT.Rotated then
      TextOut(AT.X, AT.Y, AT.S)
    else
    begin
      Th := DegToRad(AT.Angle);
      C := Cos(Th);
      Sn := Sin(Th);
      W := TextWidth(AT.S);
      H := TextHeight(AT.S);
      GetObject(Font.Handle, SizeOf(LF), @LF);
      LF.lfEscapement := Round(-AT.Angle * 10);
      LF.lfOrientation := LF.lfEscapement;
      LF.lfQuality := ANTIALIASED_QUALITY;
      Font.Handle := CreateFontIndirect(LF);
      Font.Color := AT.Color;
      Brush.Style := bsClear;
      TextOut(Round(AT.X - (W / 2 * C - H / 2 * Sn)), Round(AT.Y - (W / 2 * Sn + H / 2 * C)), AT.S);
    end;
  end;
end;

{ AResume : reprendre le dessin Direct2D apres l'ecriture GDI }
procedure TChartRendererDirect2D.FlushTexts(AResume: Boolean);
var
  I: Integer;
begin
  if FTexts.Count = 0 then Exit;
  FD.EndDraw;
  FDrawing := False;
  for I := 0 to FTexts.Count - 1 do
    PaintText(FTexts[I]);
  FTexts.Clear;
  if AResume then
  begin
    FD.BeginDraw;
    FDrawing := True;
  end;
end;

{ une primitive de boite (L,T,R,B) va etre dessinee : ecrire d'abord les textes qu'elle recouvrirait }
procedure TChartRendererDirect2D.Touch(AL, AT, ARadius, AB: Single);
var
  I: Integer;
  Bd: TRect;
begin
  for I := 0 to FTexts.Count - 1 do
  begin
    Bd := FTexts[I].Bounds;
    if (AL < Bd.Right) and (ARadius > Bd.Left) and (AT < Bd.Bottom) and (AB > Bd.Top) then
    begin
      FlushTexts(True);
      Exit;
    end;
  end;
end;

procedure TChartRendererDirect2D.BoundsOf(const AP: array of TPointF; AWidth: Single);
var
  I: Integer;
  L, T, R, B: Single;
begin
  if Length(AP) = 0 then Exit;
  L := AP[0].X;
  R := L;
  T := AP[0].Y;
  B := T;
  for I := 1 to High(AP) do
  begin
    L := Min(L, AP[I].X);
    R := Max(R, AP[I].X);
    T := Min(T, AP[I].Y);
    B := Max(B, AP[I].Y);
  end;
  Touch(L - AWidth, T - AWidth, R + AWidth, B + AWidth);
end;

procedure TChartRendererDirect2D.QueueText(const AItem: TD2DQueuedText);
begin
  FTexts.Add(AItem);
end;

procedure TChartRendererDirect2D.Text(AX, AY: Single; const AText: string; AFont: TFont;
  AColor: TColor);
var
  Q: TD2DQueuedText;
begin
  if FUseFB then
  begin
    FFB.Text(AX, AY, AText, AFont, AColor);
    Exit;
  end;
  if AText = '' then Exit;
  Q.X := Round(AX);
  Q.Y := Round(AY);
  Q.S := AText;
  Q.FontName := AFont.Name;
  Q.FontHeight := AFont.Height;
  Q.FontStyle := AFont.Style;
  Q.Color := AColor;
  Q.Rotated := False;
  Q.Angle := 0;
  Q.Bounds := Rect(Q.X, Q.Y, Q.X + TextWidth(AText, AFont) + 2, Q.Y + TextHeight(AText, AFont) + 2);
  QueueText(Q);
end;

procedure TChartRendererDirect2D.TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont;
  AColor: TColor; AAngleDeg: Single);
var
  Q: TD2DQueuedText;
  Rd: Integer;
begin
  if FUseFB then
  begin
    FFB.TextRotated(ACX, ACY, AText, AFont, AColor, AAngleDeg);
    Exit;
  end;
  if AText = '' then Exit;
  Q.X := Round(ACX);
  Q.Y := Round(ACY);
  Q.S := AText;
  Q.FontName := AFont.Name;
  Q.FontHeight := AFont.Height;
  Q.FontStyle := AFont.Style;
  Q.Color := AColor;
  Q.Rotated := True;
  Q.Angle := AAngleDeg;
  Rd := (TextWidth(AText, AFont) + TextHeight(AText, AFont)) div 2 + 2;
  Q.Bounds := Rect(Q.X - Rd, Q.Y - Rd, Q.X + Rd, Q.Y + Rd);
  QueueText(Q);
end;

{ ---- geometries ---- }

procedure TChartRendererDirect2D.SetBrush(AC: TColor; AAlpha: Integer);
begin
  FBrush.SetColor(D2D1ColorF(AC, EnsureRange(AAlpha, 0, 255) / 255));
end;

function TChartRendererDirect2D.MakePath(const AP: array of TPointF; AFigure: Boolean;
  AClosed: Boolean): ID2D1PathGeometry;
var
  Sink: ID2D1GeometrySink;
  I: Integer;
begin
  FFactory.CreatePathGeometry(Result);
  Result.Open(Sink);
  if AFigure then
    Sink.BeginFigure(P2(AP[0].X, AP[0].Y), D2D1_FIGURE_BEGIN_FILLED)
  else
    Sink.BeginFigure(P2(AP[0].X, AP[0].Y), D2D1_FIGURE_BEGIN_HOLLOW);
  for I := 1 to High(AP) do
    Sink.AddLine(P2(AP[I].X, AP[I].Y));
  if AClosed then
    Sink.EndFigure(D2D1_FIGURE_END_CLOSED)
  else
    Sink.EndFigure(D2D1_FIGURE_END_OPEN);
  Sink.Close;
end;

procedure TChartRendererDirect2D.FillPoly(const AP: array of TPointF; const AFill: TChartFill);
begin
  if (AFill.Alpha = 0) or (Length(AP) < 3) then Exit;
  SetBrush(AFill.Color, AFill.Alpha);
  FRT.FillGeometry(MakePath(AP, True, True), FBrush);
end;

procedure TChartRendererDirect2D.StrokeDirect(const AP: array of TPointF; AClosed: Boolean;
  const AStroke: TChartStroke);
begin
  SetBrush(AStroke.Color, AStroke.Alpha);
  if (Length(AP) = 2) and not AClosed then
    FRT.DrawLine(P2(AP[0].X, AP[0].Y), P2(AP[1].X, AP[1].Y), FBrush, AStroke.Width)
  else
    FRT.DrawGeometry(MakePath(AP, False, AClosed), FBrush, AStroke.Width);
end;

{ traits pointilles : decoupes ici (meme principe que GDI+ : point = 1 largeur, tiret = 3) }
procedure TChartRendererDirect2D.StrokeDashed(const AQ: TArray<TPointF>; AClosed: Boolean;
  const AStroke: TChartStroke);
var
  Pts: TArray<TPointF>;
  I: Integer;
  Wd, DashL, GapL, Rem, Len, Used: Single;
  Active: Boolean;
  Cur: TList<TPointF>;
  A, B, M: TPointF;
begin
  Pts := Copy(AQ);
  if AClosed then
  begin
    SetLength(Pts, Length(Pts) + 1);
    Pts[High(Pts)] := Pts[0];
  end;
  Wd := Max(AStroke.Width, 1);
  if AStroke.Dash = cdDot then DashL := Wd else DashL := 3 * Wd;
  GapL := Wd;
  Active := True;
  Rem := DashL;
  Cur := TList<TPointF>.Create;
  try
    Cur.Add(Pts[0]);
    for I := 0 to High(Pts) - 1 do
    begin
      A := Pts[I];
      B := Pts[I + 1];
      Len := Hypot(B.X - A.X, B.Y - A.Y);
      Used := 0;
      while Len - Used > Rem do
      begin
        Used := Used + Rem;
        M := PointF(A.X + (B.X - A.X) * Used / Len, A.Y + (B.Y - A.Y) * Used / Len);
        if Active then
        begin
          Cur.Add(M);
          if Cur.Count > 1 then StrokeDirect(Cur.ToArray, False, AStroke);
          Cur.Clear;
          Rem := GapL;
        end
        else
        begin
          Cur.Clear;
          Cur.Add(M);
          Rem := DashL;
        end;
        Active := not Active;
      end;
      Rem := Rem - (Len - Used);
      if Active then Cur.Add(B);
    end;
    if Active and (Cur.Count > 1) then StrokeDirect(Cur.ToArray, False, AStroke);
  finally
    Cur.Free;
  end;
end;

procedure TChartRendererDirect2D.StrokePath(const AP: array of TPointF; AClosed: Boolean;
  const AStroke: TChartStroke);
var
  Q: TList<TPointF>;
  I: Integer;
  Arr: TArray<TPointF>;
begin
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Q := TList<TPointF>.Create;
  try
    for I := 0 to High(AP) do
      if (Q.Count = 0) or (Hypot(AP[I].X - Q.Last.X, AP[I].Y - Q.Last.Y) > 1E-4) then
        Q.Add(AP[I]);
    if AClosed and (Q.Count > 1) and
       (Hypot(Q.First.X - Q.Last.X, Q.First.Y - Q.Last.Y) <= 1E-4) then
      Q.Delete(Q.Count - 1);
    if Q.Count < 2 then Exit;
    if Q.Count < 3 then AClosed := False;
    Arr := Q.ToArray;
  finally
    Q.Free;
  end;
  if AStroke.Dash = cdSolid then
    StrokeDirect(Arr, AClosed, AStroke)
  else
    StrokeDashed(Arr, AClosed, AStroke);
end;

{ ---- primitives ---- }

procedure TChartRendererDirect2D.Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke);
var
  P: array[0..1] of TPointF;
begin
  if FUseFB then
  begin
    FFB.Line(AX1, AY1, AX2, AY2, AStroke);
    Exit;
  end;
  P[0] := PointF(AX1, AY1);
  P[1] := PointF(AX2, AY2);
  BoundsOf(P, AStroke.Width);
  StrokePath(P, False, AStroke);
end;

procedure TChartRendererDirect2D.Polyline(const AP: array of TPointF; const AStroke: TChartStroke);
begin
  if FUseFB then
  begin
    FFB.Polyline(AP, AStroke);
    Exit;
  end;
  if Length(AP) < 2 then Exit;
  BoundsOf(AP, AStroke.Width);
  StrokePath(AP, False, AStroke);
end;

procedure TChartRendererDirect2D.Polygon(const AP: array of TPointF; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if FUseFB then
  begin
    FFB.Polygon(AP, AFill, AStroke);
    Exit;
  end;
  if Length(AP) < 3 then Exit;
  BoundsOf(AP, AStroke.Width + 1);
  FillPoly(AP, AFill);
  StrokePath(AP, True, AStroke);
end;

procedure TChartRendererDirect2D.Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
var
  E: TD2D1Ellipse;
  Pts: TArray<TPointF>;
  N, I: Integer;
begin
  if FUseFB then
  begin
    FFB.Ellipse(ACX, ACY, ARX, ARY, AFill, AStroke);
    Exit;
  end;
  if (ARX <= 0) or (ARY <= 0) then Exit;
  Touch(ACX - ARX - AStroke.Width, ACY - ARY - AStroke.Width, ACX + ARX + AStroke.Width,
    ACY + ARY + AStroke.Width);
  E.point := P2(ACX, ACY);
  E.radiusX := ARX;
  E.radiusY := ARY;
  if AFill.Alpha > 0 then
  begin
    SetBrush(AFill.Color, AFill.Alpha);
    FRT.FillEllipse(E, FBrush);
  end;
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
  begin
    SetBrush(AStroke.Color, AStroke.Alpha);
    if AStroke.Dash = cdSolid then
      FRT.DrawEllipse(E, FBrush, AStroke.Width)
    else
    begin
      N := EnsureRange(Ceil(Max(ARX, ARY) * 2), 24, 720);
      SetLength(Pts, N);
      for I := 0 to N - 1 do
        Pts[I] := PointF(ACX + ARX * Cos(2 * Pi * I / N), ACY + ARY * Sin(2 * Pi * I / N));
      StrokePath(Pts, True, AStroke);
    end;
  end;
end;

{ ---- degrades natifs Direct2D (pinceaux lineaire et radial, continus, sans bandes) ---- }

function TChartRendererDirect2D.LinearBrush(AFrom, ATo: TColor; AAlpha: Integer;
  AX1, AY1, AX2, AY2: Single): ID2D1LinearGradientBrush;
var
  Stops: array[0..1] of TD2D1GradientStop;
  Coll: ID2D1GradientStopCollection;
  Props: TD2D1LinearGradientBrushProperties;
  Al: Single;
begin
  Result := nil;
  Al := EnsureRange(AAlpha, 0, 255) / 255;
  Stops[0].position := 0;
  Stops[0].color := D2D1ColorF(AFrom, Al);
  Stops[1].position := 1;
  Stops[1].color := D2D1ColorF(ATo, Al);
  if Failed(FRT.CreateGradientStopCollection(@Stops[0], 2, D2D1_GAMMA_2_2, D2D1_EXTEND_MODE_CLAMP, Coll)) then Exit;
  Props.startPoint := P2(AX1, AY1);
  Props.endPoint := P2(AX2, AY2);
  if Failed(FRT.CreateLinearGradientBrush(Props, nil, Coll, Result)) then Result := nil;
end;

function TChartRendererDirect2D.RadialBrush(ACenter, AEdge: TColor; ACX, ACY, ARadius: Single): ID2D1RadialGradientBrush;
var
  Stops: array[0..1] of TD2D1GradientStop;
  Coll: ID2D1GradientStopCollection;
  Props: TD2D1RadialGradientBrushProperties;
begin
  Result := nil;
  Stops[0].position := 0;
  Stops[0].color := D2D1ColorF(ACenter, 1);
  Stops[1].position := 1;
  Stops[1].color := D2D1ColorF(AEdge, 1);
  if Failed(FRT.CreateGradientStopCollection(@Stops[0], 2, D2D1_GAMMA_2_2, D2D1_EXTEND_MODE_CLAMP, Coll)) then Exit;
  Props.center := P2(ACX, ACY);
  Props.gradientOriginOffset := P2(0, 0);
  Props.radiusX := ARadius;
  Props.radiusY := ARadius;
  if Failed(FRT.CreateRadialGradientBrush(Props, nil, Coll, Result)) then Result := nil;
end;

function TChartRendererDirect2D.NativeGradient: Boolean;
begin
  Result := True;
end;

procedure TChartRendererDirect2D.GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
var
  Br: ID2D1LinearGradientBrush;
begin
  if FUseFB then
  begin
    FFB.GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  if Length(AP) < 3 then Exit;
  if (Abs(AX2 - AX1) < 0.01) and (Abs(AY2 - AY1) < 0.01) then
  begin
    inherited GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  BoundsOf(AP, 1);
  Br := LinearBrush(AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
  if Br = nil then
    inherited GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2)
  else
    FRT.FillGeometry(MakePath(AP, True, True), Br);
end;

procedure TChartRendererDirect2D.GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer;
  AVertical: Boolean; const AStroke: TChartStroke);
begin
  if FUseFB then
  begin
    FFB.GradientRect(AX, AY, AW, AH, AFrom, ATo, AAlpha, AVertical, AStroke);
    Exit;
  end;
  if (AW <= 0) or (AH <= 0) then Exit;
  if AVertical then
    GradientPolygon([PointF(AX, AY), PointF(AX + AW, AY), PointF(AX + AW, AY + AH), PointF(AX, AY + AH)],
      AFrom, ATo, AAlpha, AX, AY, AX, AY + AH)
  else
    GradientPolygon([PointF(AX, AY), PointF(AX + AW, AY), PointF(AX + AW, AY + AH), PointF(AX, AY + AH)],
      AFrom, ATo, AAlpha, AX, AY, AX + AW, AY);
  if AStroke.Width > 0 then Rectangle(AX, AY, AW, AH, NoFill, AStroke);
end;

procedure TChartRendererDirect2D.Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor);
var
  E: TD2D1Ellipse;
  Br: ID2D1RadialGradientBrush;
begin
  if FUseFB then
  begin
    FFB.Disc(ACX, ACY, ARadius, ACenter, AEdge);
    Exit;
  end;
  if ARadius <= 0 then Exit;
  Touch(ACX - ARadius, ACY - ARadius, ACX + ARadius, ACY + ARadius);
  Br := RadialBrush(ACenter, AEdge, ACX, ACY, ARadius);
  if Br = nil then
  begin
    inherited Disc(ACX, ACY, ARadius, ACenter, AEdge);
    Exit;
  end;
  E.point := P2(ACX, ACY);
  E.radiusX := ARadius;
  E.radiusY := ARadius;
  FRT.FillEllipse(E, Br);
end;

procedure TChartRendererDirect2D.Rectangle(AX, AY: Single; AW, AH: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if FUseFB then
  begin
    FFB.Rectangle(AX, AY, AW, AH, AFill, AStroke);
    Exit;
  end;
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
  Touch(AX - AStroke.Width, AY - AStroke.Width, AX + AW + AStroke.Width, AY + AH + AStroke.Width);
  if AFill.Alpha > 0 then
  begin
    SetBrush(AFill.Color, AFill.Alpha);
    FRT.FillRectangle(Rc2(AX, AY, AX + AW, AY + AH), FBrush);
  end;
  if (AStroke.Width > 0) and (AStroke.Alpha > 0) then
  begin
    if AStroke.Dash = cdSolid then
    begin
      SetBrush(AStroke.Color, AStroke.Alpha);
      FRT.DrawRectangle(Rc2(AX, AY, AX + AW, AY + AH), FBrush, AStroke.Width);
    end
    else
      StrokePath([PointF(AX, AY), PointF(AX + AW, AY), PointF(AX + AW, AY + AH), PointF(AX, AY + AH)],
        True, AStroke);
  end;
end;

procedure TChartRendererDirect2D.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
  const AStroke: TChartStroke);
var
  N, I: Integer;
  A: Double;
  P: TArray<TPointF>;
  Full: Boolean;
begin
  if FUseFB then
  begin
    FFB.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg, AStroke);
    Exit;
  end;
  if (ARadius < 0.5) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Full := Abs(ASweepDeg) >= 360;
  if Full then ASweepDeg := 360;
  N := EnsureRange(Ceil(Abs(DegToRad(ASweepDeg)) * ARadius / 3), 4, 1440);
  if Full then SetLength(P, N) else SetLength(P, N + 1);
  for I := 0 to High(P) do
  begin
    A := DegToRad(AStartDeg + ASweepDeg * I / N);
    P[I] := PointF(ACX + ARadius * Cos(A), ACY + ARadius * Sin(A));
  end;
  BoundsOf(P, AStroke.Width);
  StrokePath(P, Full, AStroke);
end;

procedure TChartRendererDirect2D.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
  const AStroke: TChartStroke);
var
  N, I: Integer;
  T, U: Double;
  P: TArray<TPointF>;
begin
  if FUseFB then
  begin
    FFB.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4, AStroke);
    Exit;
  end;
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  N := EnsureRange(Ceil((Hypot(AX2 - AX1, AY2 - AY1) + Hypot(AX3 - AX2, AY3 - AY2) +
    Hypot(AX4 - AX3, AY4 - AY3)) / 4), 8, 256);
  SetLength(P, N + 1);
  for I := 0 to N do
  begin
    T := I / N;
    U := 1 - T;
    P[I] := PointF(
      U * U * U * AX1 + 3 * U * U * T * AX2 + 3 * U * T * T * AX3 + T * T * T * AX4,
      U * U * U * AY1 + 3 * U * U * T * AY2 + 3 * U * T * T * AY3 + T * T * T * AY4);
  end;
  BoundsOf(P, AStroke.Width);
  StrokePath(P, False, AStroke);
end;

initialization
  RegisterChartRenderer(rsDirect2D, TChartRendererDirect2D);

end.
