{******************************************************************************
 * Dergen.Chart.Render.OpenGL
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
unit Dergen.Chart.Render.OpenGL;

{ Moteur de rendu OpenGL (Delphi 10.2) pour Dergen.Chart.Render
  Fonctionnellement identique a Dergen.Chart.Render.GDIPlus (memes calques, memes primitives).

  Principe
    - un seul contexte OpenGL partage (fenetre cachee), cree a la demande
    - rendu hors ecran dans deux FBO : calque statique (cache) et image finale
      (statique recopie + calque dynamique)
    - anti-aliasing par sur-echantillonnage (Supersample, 2 par defaut) : le FBO fait
      Supersample x la taille du composant, puis est reduit (filtre boite) lors de la recopie
      dans un TBitmap utilise par Present / SaveToFile / CopyToClipboard
    - traits, tirets, jointures (onglet) et remplissages (triangulation) sont generes ici :
      aucune dependance a GLU ni aux lignes larges OpenGL
    - texte : rendu par GDI dans un masque, mis en cache comme texture (luminance/alpha)
    - fond transparent : SetBackdrop dessine l'image du fond du parent comme texture de fond
    - repli automatique sur GDI+ si OpenGL 2.0 / FBO indisponible (bureau distant, pilote
      logiciel GDI Generic, texture trop grande...)

  Reglage global : TChartRendererOpenGL.DefaultSupersample := 1..4 (avant creation des composants)
  Limite connue : un trait translucide (Alpha < 255) est legerement plus dense aux jointures }

interface

uses
  Winapi.Windows, Winapi.OpenGL,
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Math, System.Generics.Collections,
  Vcl.Graphics, Vcl.Clipbrd, Vcl.Imaging.pngimage,
  Dergen.Chart.Render, Dergen.Chart.Render.GDIPlus;

type
  TGLTextTex = record
    Tex: GLuint;
    W, H: Integer;
  end;

  TChartRendererOpenGL = class(TChartRenderer)
  private
    FFB: TChartRenderer;            { repli GDI+ }
    FUseFB: Boolean;
    FBackdrop: TBitmap;             { reference, non possede }
    FFrame, FMeasure: TBitmap;
    FSS, FEff, FW, FH: Integer;
    FStaticTex, FStaticFB, FFrameTex, FFrameFB: GLuint;
    FTexW, FTexH: Integer;
    FLayer: TChartLayer;
    FInGL, FAcquired: Boolean;
    FOldDC: HDC;
    FOldRC: HGLRC;
    FBuf: TBytes;
    FGradOn: Boolean;               { degrade en cours : couleur calculee a chaque sommet de FillPoly }
    FGradFrom, FGradTo: TColor;
    FGradAlpha: Integer;
    FGradX, FGradY, FGradUX, FGradUY, FGradLen: Single;
    procedure Vtx(AX, AY: Single);
    procedure SetSS(AValue: Integer);
    function Prepare(AW, AH: Integer): Boolean;
    function EnsureTargets(ATW, ATH: Integer): Boolean;
    function MakeTarget(ATW, ATH: Integer; var ATex, AFB: GLuint): Boolean;
    procedure FreeTargets;
    procedure SetupView;
    procedure DrawBackdrop;
    procedure DrawTexture(ATex: GLuint; AFlipV: Boolean);
    procedure ReadFrame;
    procedure SetColor(AC: TColor; AA: Integer);
    procedure FillPoly(const AP: array of TPointF);
    procedure StrokePath(const AP: array of TPointF; AClosed: Boolean; const AStroke: TChartStroke);
    procedure StrokeSolid(const AQ: TArray<TPointF>; AClosed: Boolean; const AStroke: TChartStroke);
    procedure StrokeDashed(const AQ: TArray<TPointF>; AClosed: Boolean; const AStroke: TChartStroke);
    function TextTexture(const AText: string; AFont: TFont): TGLTextTex;
    procedure UseFallback;
  public
    class var DefaultSupersample: Integer;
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
    procedure Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); override;
    procedure Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); override;
    procedure Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); override;
    function NativeGradient: Boolean; override;
    procedure GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer; AVertical: Boolean;
      const AStroke: TChartStroke); override;
    procedure GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); override;
    procedure Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor); override;
    procedure TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont; AColor: TColor;
      AAngleDeg: Single); override;
    { facteur de sur-echantillonnage 1..4 }
    property Supersample: Integer read FSS write SetSS;
  end;

implementation

{$POINTERMATH ON}

const
  cglBGR = $80E0;
  cglBGRA = $80E1;
  cglClampToEdge = $812F;
  cglFramebuffer = $8D40;
  cglColorAttachment0 = $8CE0;
  cglFramebufferComplete = $8CD5;

type
  TglGenFramebuffers = procedure(AN: GLsizei; AIds: PGLuint); stdcall;
  TglDeleteFramebuffers = procedure(AN: GLsizei; AIds: PGLuint); stdcall;
  TglBindFramebuffer = procedure(ATarget: GLenum; AFB: GLuint); stdcall;
  TglFramebufferTexture2D = procedure(ATarget, AAttachment, ATexTarget: GLenum; ATex: GLuint;
    ALevel: GLint); stdcall;
  TglCheckFramebufferStatus = function(ATarget: GLenum): GLenum; stdcall;

  { contexte OpenGL partage par tous les moteurs }
  TGLShared = class
  public
    Wnd: HWND;
    DC: HDC;
    RC: HGLRC;
    Ok: Boolean;
    Refs: Integer;
    MaxTex: GLint;
    GenFB: TglGenFramebuffers;
    DelFB: TglDeleteFramebuffers;
    BindFB: TglBindFramebuffer;
    FBTex2D: TglFramebufferTexture2D;
    CheckFB: TglCheckFramebufferStatus;
    Cache: TDictionary<string, TGLTextTex>;
    constructor Create;
    destructor Destroy; override;
    procedure Init;
    function Enter(out AOldDC: HDC; out AOldRC: HGLRC): Boolean;
    procedure Leave(AOldDC: HDC; AOldRC: HGLRC);
    procedure ClearCache;
  end;

var
  GShared: TGLShared;

function AcquireShared: TGLShared;
begin
  if GShared = nil then
  begin
    GShared := TGLShared.Create;
    GShared.Init;
  end;
  Inc(GShared.Refs);
  Result := GShared;
end;

procedure ReleaseShared;
begin
  if GShared = nil then Exit;
  Dec(GShared.Refs);
  if GShared.Refs <= 0 then FreeAndNil(GShared);
end;

{ TGLShared }

constructor TGLShared.Create;
begin
  inherited Create;
  Cache := TDictionary<string, TGLTextTex>.Create;
end;

destructor TGLShared.Destroy;
var
  OD: HDC;
  OR_: HGLRC;
begin
  if RC <> 0 then
  begin
    if Enter(OD, OR_) then
    begin
      ClearCache;
      Leave(OD, OR_);
    end;
    wglMakeCurrent(0, 0);
    wglDeleteContext(RC);
  end;
  if (Wnd <> 0) and (DC <> 0) then ReleaseDC(Wnd, DC);
  if Wnd <> 0 then DestroyWindow(Wnd);
  Cache.Free;
  inherited Destroy;
end;

function TGLShared.Enter(out AOldDC: HDC; out AOldRC: HGLRC): Boolean;
begin
  AOldDC := wglGetCurrentDC;
  AOldRC := wglGetCurrentContext;
  Result := wglMakeCurrent(DC, RC);
end;

procedure TGLShared.Leave(AOldDC: HDC; AOldRC: HGLRC);
begin
  wglMakeCurrent(AOldDC, AOldRC);
end;

procedure TGLShared.ClearCache;
var
  T: TGLTextTex;
begin
  for T in Cache.Values do
    glDeleteTextures(1, @T.Tex);
  Cache.Clear;
end;

procedure TGLShared.Init;
var
  PFD: TPixelFormatDescriptor;
  PF: Integer;
  OD: HDC;
  OR_: HGLRC;
  Renderer: string;
begin
  Wnd := CreateWindowEx(WS_EX_TOOLWINDOW, 'STATIC', nil, WS_POPUP, 0, 0, 1, 1, 0, 0,
    HInstance, nil);
  if Wnd = 0 then Exit;
  DC := GetDC(Wnd);
  if DC = 0 then Exit;
  FillChar(PFD, SizeOf(PFD), 0);
  PFD.nSize := SizeOf(PFD);
  PFD.nVersion := 1;
  PFD.dwFlags := PFD_DRAW_TO_WINDOW or PFD_SUPPORT_OPENGL;
  PFD.iPixelType := PFD_TYPE_RGBA;
  PFD.cColorBits := 32;
  PFD.cAlphaBits := 8;
  PFD.iLayerType := PFD_MAIN_PLANE;
  PF := ChoosePixelFormat(DC, @PFD);
  if (PF = 0) or not SetPixelFormat(DC, PF, @PFD) then Exit;
  RC := wglCreateContext(DC);
  if RC = 0 then Exit;
  if not Enter(OD, OR_) then Exit;
  try
    Renderer := string(AnsiString(glGetString(GL_RENDERER)));
    if Pos('GDI Generic', Renderer) > 0 then Exit;   { pilote logiciel OpenGL 1.1 }
    MaxTex := 0;
    glGetIntegerv(GL_MAX_TEXTURE_SIZE, @MaxTex);
    GenFB := TglGenFramebuffers(wglGetProcAddress('glGenFramebuffersEXT'));
    DelFB := TglDeleteFramebuffers(wglGetProcAddress('glDeleteFramebuffersEXT'));
    BindFB := TglBindFramebuffer(wglGetProcAddress('glBindFramebufferEXT'));
    FBTex2D := TglFramebufferTexture2D(wglGetProcAddress('glFramebufferTexture2DEXT'));
    CheckFB := TglCheckFramebufferStatus(wglGetProcAddress('glCheckFramebufferStatusEXT'));
    if not Assigned(GenFB) then
    begin
      GenFB := TglGenFramebuffers(wglGetProcAddress('glGenFramebuffers'));
      DelFB := TglDeleteFramebuffers(wglGetProcAddress('glDeleteFramebuffers'));
      BindFB := TglBindFramebuffer(wglGetProcAddress('glBindFramebuffer'));
      FBTex2D := TglFramebufferTexture2D(wglGetProcAddress('glFramebufferTexture2D'));
      CheckFB := TglCheckFramebufferStatus(wglGetProcAddress('glCheckFramebufferStatus'));
    end;
    Ok := Assigned(GenFB) and Assigned(DelFB) and Assigned(BindFB) and Assigned(FBTex2D) and
      Assigned(CheckFB) and (MaxTex >= 1024);
  finally
    Leave(OD, OR_);
  end;
end;

{ TChartRendererOpenGL }

constructor TChartRendererOpenGL.Create;
begin
  inherited Create;
  FSS := EnsureRange(DefaultSupersample, 1, 4);
  FFrame := TBitmap.Create;
  FFrame.PixelFormat := pf24bit;
  FMeasure := TBitmap.Create;
  FMeasure.PixelFormat := pf24bit;
  FMeasure.SetSize(8, 8);
end;

destructor TChartRendererOpenGL.Destroy;
var
  OD: HDC;
  OR_: HGLRC;
begin
  if FAcquired and (GShared <> nil) then
  begin
    if GShared.Ok and GShared.Enter(OD, OR_) then
    begin
      FreeTargets;
      GShared.Leave(OD, OR_);
    end;
    ReleaseShared;
  end;
  FFB.Free;
  FFrame.Free;
  FMeasure.Free;
  inherited Destroy;
end;

procedure TChartRendererOpenGL.SetSS(AValue: Integer);
begin
  FSS := EnsureRange(AValue, 1, 4);
end;

procedure TChartRendererOpenGL.UseFallback;
begin
  if FFB = nil then FFB := TChartRendererGDIPlus.Create;
  FFB.SetBackdrop(FBackdrop);
end;

{ ---- cibles (FBO) ---- }

function TChartRendererOpenGL.MakeTarget(ATW, ATH: Integer; var ATex, AFB: GLuint): Boolean;
begin
  glGenTextures(1, @ATex);
  glBindTexture(GL_TEXTURE_2D, ATex);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, cglClampToEdge);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, cglClampToEdge);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, ATW, ATH, 0, GL_RGBA, GL_UNSIGNED_BYTE, nil);
  GShared.GenFB(1, @AFB);
  GShared.BindFB(cglFramebuffer, AFB);
  GShared.FBTex2D(cglFramebuffer, cglColorAttachment0, GL_TEXTURE_2D, ATex, 0);
  Result := GShared.CheckFB(cglFramebuffer) = cglFramebufferComplete;
  GShared.BindFB(cglFramebuffer, 0);
end;

procedure TChartRendererOpenGL.FreeTargets;
begin
  if FStaticFB <> 0 then GShared.DelFB(1, @FStaticFB);
  if FFrameFB <> 0 then GShared.DelFB(1, @FFrameFB);
  if FStaticTex <> 0 then glDeleteTextures(1, @FStaticTex);
  if FFrameTex <> 0 then glDeleteTextures(1, @FFrameTex);
  FStaticFB := 0;
  FFrameFB := 0;
  FStaticTex := 0;
  FFrameTex := 0;
  FTexW := 0;
  FTexH := 0;
end;

function TChartRendererOpenGL.EnsureTargets(ATW, ATH: Integer): Boolean;
begin
  Result := True;
  if (FStaticTex <> 0) and (ATW = FTexW) and (ATH = FTexH) then Exit;
  FreeTargets;
  Result := MakeTarget(ATW, ATH, FStaticTex, FStaticFB) and MakeTarget(ATW, ATH, FFrameTex, FFrameFB);
  if Result then
  begin
    FTexW := ATW;
    FTexH := ATH;
  end
  else
    FreeTargets;
end;

function TChartRendererOpenGL.Prepare(AW, AH: Integer): Boolean;
begin
  Result := False;
  if not FAcquired then
  begin
    AcquireShared;
    FAcquired := True;
  end;
  if (GShared = nil) or not GShared.Ok then Exit;
  if not GShared.Enter(FOldDC, FOldRC) then
  begin
    GShared.Leave(FOldDC, FOldRC);
    Exit;
  end;
  FInGL := True;
  FEff := Min(FSS, GShared.MaxTex div Max(AW, AH));
  if (FEff >= 1) and EnsureTargets(AW * FEff, AH * FEff) then
    Result := True
  else
  begin
    GShared.Leave(FOldDC, FOldRC);
    FInGL := False;
  end;
end;

procedure TChartRendererOpenGL.SetupView;
begin
  glViewport(0, 0, FW * FEff, FH * FEff);
  glMatrixMode(GL_PROJECTION);
  glLoadIdentity;
  glOrtho(0, FW, FH, 0, -1, 1);
  glMatrixMode(GL_MODELVIEW);
  glLoadIdentity;
  glDisable(GL_DEPTH_TEST);
  glDisable(GL_CULL_FACE);
  glDisable(GL_TEXTURE_2D);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
end;

procedure TChartRendererOpenGL.SetColor(AC: TColor; AA: Integer);
var
  V: Cardinal;
begin
  V := ColorToRGB(AC);
  glColor4ub(GetRValue(V), GetGValue(V), GetBValue(V), EnsureRange(AA, 0, 255));
end;

procedure TChartRendererOpenGL.DrawTexture(ATex: GLuint; AFlipV: Boolean);
var
  V0, V1: Single;
begin
  if AFlipV then
  begin
    V0 := 1;
    V1 := 0;
  end
  else
  begin
    V0 := 0;
    V1 := 1;
  end;
  glDisable(GL_BLEND);
  glEnable(GL_TEXTURE_2D);
  glBindTexture(GL_TEXTURE_2D, ATex);
  glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_REPLACE);
  glColor4f(1, 1, 1, 1);
  glBegin(GL_QUADS);
  glTexCoord2f(0, V0);
  glVertex2f(0, 0);
  glTexCoord2f(1, V0);
  glVertex2f(FW, 0);
  glTexCoord2f(1, V1);
  glVertex2f(FW, FH);
  glTexCoord2f(0, V1);
  glVertex2f(0, FH);
  glEnd;
  glDisable(GL_TEXTURE_2D);
  glEnable(GL_BLEND);
end;

procedure TChartRendererOpenGL.DrawBackdrop;
var
  Tmp: TBitmap;
  Buf: TBytes;
  Y, RowBytes: Integer;
  Tex: GLuint;
begin
  Tmp := TBitmap.Create;
  try
    Tmp.PixelFormat := pf24bit;
    Tmp.SetSize(FW, FH);
    Tmp.Canvas.Draw(0, 0, FBackdrop);
    RowBytes := FW * 3;
    SetLength(Buf, RowBytes * FH);
    for Y := 0 to FH - 1 do
      Move(Tmp.ScanLine[Y]^, Buf[Y * RowBytes], RowBytes);
  finally
    Tmp.Free;
  end;
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  glGenTextures(1, @Tex);
  glBindTexture(GL_TEXTURE_2D, Tex);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, cglClampToEdge);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, cglClampToEdge);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGB, FW, FH, 0, cglBGR, GL_UNSIGNED_BYTE, @Buf[0]);
  DrawTexture(Tex, False);
  glDeleteTextures(1, @Tex);
end;

{ ---- surface ---- }

procedure TChartRendererOpenGL.BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
  ABack: TColor);
var
  V: Cardinal;
begin
  AWidth := Max(AWidth, 1);
  AHeight := Max(AHeight, 1);
  FLayer := ALayer;
  if ALayer = clyStatic then
    FUseFB := not Prepare(AWidth, AHeight)
  else if not FUseFB then
    FUseFB := not Prepare(AWidth, AHeight);
  if FUseFB then
  begin
    UseFallback;
    FFB.BeginLayer(ALayer, AWidth, AHeight, ABack);
    SetSize(AWidth, AHeight);
    Exit;
  end;
  FW := AWidth;
  FH := AHeight;
  SetSize(AWidth, AHeight);
  if ALayer = clyStatic then
  begin
    GShared.BindFB(cglFramebuffer, FStaticFB);
    SetupView;
    if Assigned(FBackdrop) and (FBackdrop.Width = FW) and (FBackdrop.Height = FH) then
      DrawBackdrop
    else
    begin
      V := ColorToRGB(ABack);
      glClearColor(GetRValue(V) / 255, GetGValue(V) / 255, GetBValue(V) / 255, 1);
      glClear(GL_COLOR_BUFFER_BIT);
    end;
  end
  else
  begin
    GShared.BindFB(cglFramebuffer, FFrameFB);
    SetupView;
    DrawTexture(FStaticTex, True);
  end;
end;

procedure TChartRendererOpenGL.ReadFrame;
var
  SW, SH, X, Y, K, L, S0, S1, S2, Dv: Integer;
  Dst, Src: PByte;
begin
  SW := FW * FEff;
  SH := FH * FEff;
  if Length(FBuf) < SW * SH * 4 then SetLength(FBuf, SW * SH * 4);
  glPixelStorei(GL_PACK_ALIGNMENT, 1);
  glReadPixels(0, 0, SW, SH, cglBGRA, GL_UNSIGNED_BYTE, @FBuf[0]);
  FFrame.SetSize(FW, FH);
  Dv := FEff * FEff;
  for Y := 0 to FH - 1 do
  begin
    Dst := FFrame.ScanLine[Y];
    for X := 0 to FW - 1 do
    begin
      S0 := 0;
      S1 := 0;
      S2 := 0;
      for K := 0 to FEff - 1 do
      begin
        Src := @FBuf[((SH - 1 - (Y * FEff + K)) * SW + X * FEff) * 4];
        L := 0;
        while L < FEff do
        begin
          Inc(L);
          Inc(S0, Src^);
          Inc(Src);
          Inc(S1, Src^);
          Inc(Src);
          Inc(S2, Src^);
          Inc(Src, 2);
        end;
      end;
      Dst^ := (S0 + Dv div 2) div Dv;
      Inc(Dst);
      Dst^ := (S1 + Dv div 2) div Dv;
      Inc(Dst);
      Dst^ := (S2 + Dv div 2) div Dv;
      Inc(Dst);
    end;
  end;
end;

procedure TChartRendererOpenGL.EndLayer;
begin
  if FUseFB then
  begin
    FFB.EndLayer;
    Exit;
  end;
  if not FInGL then Exit;
  if FLayer = clyDynamic then ReadFrame;
  GShared.BindFB(cglFramebuffer, 0);
  GShared.Leave(FOldDC, FOldRC);
  FInGL := False;
end;

function TChartRendererOpenGL.EngineName: string;
begin
  if FUseFB then
    Result := 'GDI+ (repli depuis OpenGL)'
  else
    Result := 'OpenGL';
end;

procedure TChartRendererOpenGL.Present(ACanvas: TCanvas);
begin
  if FUseFB then
    FFB.Present(ACanvas)
  else
    ACanvas.Draw(0, 0, FFrame);
end;

procedure TChartRendererOpenGL.SetBackdrop(ABackdrop: TBitmap);
begin
  FBackdrop := ABackdrop;
  if FFB <> nil then FFB.SetBackdrop(ABackdrop);
end;

procedure TChartRendererOpenGL.SaveToFile(const AFileName: string);
var
  Png: TPngImage;
begin
  if FUseFB then
  begin
    FFB.SaveToFile(AFileName);
    Exit;
  end;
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

procedure TChartRendererOpenGL.CopyToClipboard;
begin
  if FUseFB then
    FFB.CopyToClipboard
  else
    Clipboard.Assign(FFrame);
end;

function TChartRendererOpenGL.TextWidth(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextWidth(AText);
end;

function TChartRendererOpenGL.TextHeight(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextHeight(AText);
end;

{ ---- remplissage : triangulation par ears ---- }

function Cr(const AA, AB, AC: TPointF): Double;
begin
  Result := (AB.X - AA.X) * (AC.Y - AA.Y) - (AB.Y - AA.Y) * (AC.X - AA.X);
end;

procedure TChartRendererOpenGL.FillPoly(const AP: array of TPointF);
var
  N, I, Cnt, Cur, Guard, Pv, Nx, J, Q: Integer;
  Area, Sg: Double;
  Convex, Ear: Boolean;
  Idx: TArray<Integer>;
begin
  N := Length(AP);
  if N < 3 then Exit;
  Area := 0;
  for I := 0 to N - 1 do
    Area := Area + AP[I].X * AP[(I + 1) mod N].Y - AP[(I + 1) mod N].X * AP[I].Y;
  if Abs(Area) < 1E-9 then Exit;
  if Area > 0 then Sg := 1 else Sg := -1;
  Convex := True;
  for I := 0 to N - 1 do
    if Cr(AP[(I + N - 1) mod N], AP[I], AP[(I + 1) mod N]) * Sg < -1E-6 then
    begin
      Convex := False;
      Break;
    end;
  if Convex or (N > 2500) then
  begin
    glBegin(GL_TRIANGLE_FAN);
    for I := 0 to N - 1 do
      Vtx(AP[I].X, AP[I].Y);
    glEnd;
    Exit;
  end;
  SetLength(Idx, N);
  for I := 0 to N - 1 do
    Idx[I] := I;
  Cnt := N;
  Cur := 0;
  Guard := 0;
  glBegin(GL_TRIANGLES);
  while Cnt > 3 do
  begin
    Pv := Idx[(Cur + Cnt - 1) mod Cnt];
    Nx := Idx[(Cur + 1) mod Cnt];
    Ear := Cr(AP[Pv], AP[Idx[Cur]], AP[Nx]) * Sg > 1E-9;
    if Ear then
      for J := 0 to Cnt - 1 do
      begin
        Q := Idx[J];
        if (Q = Pv) or (Q = Idx[Cur]) or (Q = Nx) then Continue;
        if ((AP[Q].X = AP[Pv].X) and (AP[Q].Y = AP[Pv].Y)) or
           ((AP[Q].X = AP[Idx[Cur]].X) and (AP[Q].Y = AP[Idx[Cur]].Y)) or
           ((AP[Q].X = AP[Nx].X) and (AP[Q].Y = AP[Nx].Y)) then Continue;
        if (Cr(AP[Pv], AP[Idx[Cur]], AP[Q]) * Sg >= 0) and
           (Cr(AP[Idx[Cur]], AP[Nx], AP[Q]) * Sg >= 0) and
           (Cr(AP[Nx], AP[Pv], AP[Q]) * Sg >= 0) then
        begin
          Ear := False;
          Break;
        end;
      end;
    if Ear then
    begin
      Vtx(AP[Pv].X, AP[Pv].Y);
      Vtx(AP[Idx[Cur]].X, AP[Idx[Cur]].Y);
      Vtx(AP[Nx].X, AP[Nx].Y);
      for J := Cur to Cnt - 2 do
        Idx[J] := Idx[J + 1];
      Dec(Cnt);
      Cur := (Cur + Cnt - 1) mod Cnt;
      Guard := 0;
    end
    else
    begin
      Cur := (Cur + 1) mod Cnt;
      Inc(Guard);
      if Guard > Cnt then
      begin
        { aucun ear (sommets alignes / polygone degenere) : on elimine le sommet courant }
        for J := Cur to Cnt - 2 do
          Idx[J] := Idx[J + 1];
        Dec(Cnt);
        Cur := Cur mod Cnt;
        Guard := 0;
      end;
    end;
  end;
  if Cnt = 3 then
  begin
    Vtx(AP[Idx[0]].X, AP[Idx[0]].Y);
    Vtx(AP[Idx[1]].X, AP[Idx[1]].Y);
    Vtx(AP[Idx[2]].X, AP[Idx[2]].Y);
  end;
  glEnd;
end;

{ ---- traits ---- }

procedure TChartRendererOpenGL.StrokeSolid(const AQ: TArray<TPointF>; AClosed: Boolean;
  const AStroke: TChartStroke);
var
  N, Segs, I, V, A, B: Integer;
  H, L, Sg, Dt, Cx: Single;
  U, Nm: TArray<TPointF>;
  P1, P2, PA, PB, M: TPointF;
begin
  N := Length(AQ);
  if N < 2 then Exit;
  if AClosed then Segs := N else Segs := N - 1;
  H := AStroke.Width / 2;
  SetLength(U, Segs);
  SetLength(Nm, Segs);
  for I := 0 to Segs - 1 do
  begin
    P1 := AQ[I];
    P2 := AQ[(I + 1) mod N];
    L := Hypot(P2.X - P1.X, P2.Y - P1.Y);
    if L < 1E-6 then L := 1E-6;
    U[I] := PointF((P2.X - P1.X) / L, (P2.Y - P1.Y) / L);
    Nm[I] := PointF(-U[I].Y * H, U[I].X * H);
  end;
  SetColor(AStroke.Color, AStroke.Alpha);
  glBegin(GL_TRIANGLES);
  for I := 0 to Segs - 1 do
  begin
    P1 := AQ[I];
    P2 := AQ[(I + 1) mod N];
    glVertex2f(P1.X + Nm[I].X, P1.Y + Nm[I].Y);
    glVertex2f(P2.X + Nm[I].X, P2.Y + Nm[I].Y);
    glVertex2f(P2.X - Nm[I].X, P2.Y - Nm[I].Y);
    glVertex2f(P1.X + Nm[I].X, P1.Y + Nm[I].Y);
    glVertex2f(P2.X - Nm[I].X, P2.Y - Nm[I].Y);
    glVertex2f(P1.X - Nm[I].X, P1.Y - Nm[I].Y);
  end;
  { jointures : onglet (limite 10) ou biseau, cote exterieur du virage }
  for V := 0 to N - 1 do
  begin
    if AClosed then
    begin
      A := (V + Segs - 1) mod Segs;
      B := V mod Segs;
    end
    else
    begin
      if (V = 0) or (V = N - 1) then Continue;
      A := V - 1;
      B := V;
    end;
    Cx := U[A].X * U[B].Y - U[A].Y * U[B].X;
    Dt := U[A].X * U[B].X + U[A].Y * U[B].Y;
    if (Abs(Cx) < 1E-5) and (Dt > 0) then Continue;
    if Cx > 0 then Sg := -1 else Sg := 1;
    P1 := AQ[V];
    PA := PointF(P1.X + Sg * Nm[A].X, P1.Y + Sg * Nm[A].Y);
    PB := PointF(P1.X + Sg * Nm[B].X, P1.Y + Sg * Nm[B].Y);
    if 1 + Dt > 0.02 then
    begin
      M := PointF(P1.X + Sg * (Nm[A].X + Nm[B].X) / (1 + Dt),
                  P1.Y + Sg * (Nm[A].Y + Nm[B].Y) / (1 + Dt));
      glVertex2f(P1.X, P1.Y);
      glVertex2f(PA.X, PA.Y);
      glVertex2f(M.X, M.Y);
      glVertex2f(P1.X, P1.Y);
      glVertex2f(M.X, M.Y);
      glVertex2f(PB.X, PB.Y);
    end
    else
    begin
      glVertex2f(P1.X, P1.Y);
      glVertex2f(PA.X, PA.Y);
      glVertex2f(PB.X, PB.Y);
    end;
  end;
  glEnd;
end;

procedure TChartRendererOpenGL.StrokeDashed(const AQ: TArray<TPointF>; AClosed: Boolean;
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
          StrokeSolid(Cur.ToArray, False, AStroke);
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
    if Active and (Cur.Count > 1) then StrokeSolid(Cur.ToArray, False, AStroke);
  finally
    Cur.Free;
  end;
end;

procedure TChartRendererOpenGL.StrokePath(const AP: array of TPointF; AClosed: Boolean;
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
    StrokeSolid(Arr, AClosed, AStroke)
  else
    StrokeDashed(Arr, AClosed, AStroke);
end;

{ ---- primitives ---- }

procedure TChartRendererOpenGL.Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke);
begin
  if FUseFB then
  begin
    FFB.Line(AX1, AY1, AX2, AY2, AStroke);
    Exit;
  end;
  StrokePath([PointF(AX1, AY1), PointF(AX2, AY2)], False, AStroke);
end;

procedure TChartRendererOpenGL.Polyline(const AP: array of TPointF; const AStroke: TChartStroke);
begin
  if FUseFB then
  begin
    FFB.Polyline(AP, AStroke);
    Exit;
  end;
  if Length(AP) < 2 then Exit;
  StrokePath(AP, False, AStroke);
end;

procedure TChartRendererOpenGL.Polygon(const AP: array of TPointF; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if FUseFB then
  begin
    FFB.Polygon(AP, AFill, AStroke);
    Exit;
  end;
  if Length(AP) < 3 then Exit;
  if AFill.Alpha > 0 then
  begin
    SetColor(AFill.Color, AFill.Alpha);
    FillPoly(AP);
  end;
  StrokePath(AP, True, AStroke);
end;

procedure TChartRendererOpenGL.Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
var
  N, I: Integer;
  A: Double;
  P: TArray<TPointF>;
begin
  if FUseFB then
  begin
    FFB.Ellipse(ACX, ACY, ARX, ARY, AFill, AStroke);
    Exit;
  end;
  if (ARX <= 0) or (ARY <= 0) then Exit;
  N := EnsureRange(Ceil(Sqrt(Max(ARX, ARY)) * 6), 24, 400);
  SetLength(P, N);
  for I := 0 to N - 1 do
  begin
    A := 2 * Pi * I / N;
    P[I] := PointF(ACX + ARX * Cos(A), ACY + ARY * Sin(A));
  end;
  if AFill.Alpha > 0 then
  begin
    SetColor(AFill.Color, AFill.Alpha);
    glBegin(GL_TRIANGLE_FAN);
    glVertex2f(ACX, ACY);
    for I := 0 to N - 1 do
      glVertex2f(P[I].X, P[I].Y);
    glVertex2f(P[0].X, P[0].Y);
    glEnd;
  end;
  StrokePath(P, True, AStroke);
end;

procedure TChartRendererOpenGL.Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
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
  if AFill.Alpha > 0 then
  begin
    SetColor(AFill.Color, AFill.Alpha);
    glBegin(GL_QUADS);
    glVertex2f(AX, AY);
    glVertex2f(AX + AW, AY);
    glVertex2f(AX + AW, AY + AH);
    glVertex2f(AX, AY + AH);
    glEnd;
  end;
  StrokePath([PointF(AX, AY), PointF(AX + AW, AY), PointF(AX + AW, AY + AH), PointF(AX, AY + AH)],
    True, AStroke);
end;

procedure TChartRendererOpenGL.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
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
  StrokePath(P, Full, AStroke);
end;

procedure TChartRendererOpenGL.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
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
  StrokePath(P, False, AStroke);
end;

{ ---- texte (masque GDI -> texture luminance/alpha, mis en cache) ---- }

function TChartRendererOpenGL.TextTexture(const AText: string; AFont: TFont): TGLTextTex;
var
  Key: string;
  Bmp: TBitmap;
  Buf: TBytes;
  X, Y, W, H: Integer;
  Row: PByte;
  Tex: GLuint;

  procedure ApplyFont;
  begin
    Bmp.Canvas.Font.Assign(AFont);
    Bmp.Canvas.Font.Height := AFont.Height * FEff;
  end;

begin
  Key := AFont.Name + '|' + IntToStr(AFont.Height) + '|' + IntToStr(Byte(AFont.Style)) + '|' +
    IntToStr(FEff) + '|' + AText;
  if GShared.Cache.TryGetValue(Key, Result) then Exit;
  if GShared.Cache.Count > 1500 then GShared.ClearCache;
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(1, 1);
    ApplyFont;
    W := Bmp.Canvas.TextWidth(AText) + 2;
    H := Bmp.Canvas.TextHeight(AText);
    Bmp.SetSize(W, H);
    ApplyFont;
    Bmp.Canvas.Brush.Style := bsSolid;
    Bmp.Canvas.Brush.Color := clBlack;
    Bmp.Canvas.FillRect(Rect(0, 0, W, H));
    Bmp.Canvas.Font.Color := clWhite;
    Bmp.Canvas.Brush.Style := bsClear;
    Bmp.Canvas.TextOut(0, 0, AText);
    SetLength(Buf, W * H * 2);
    for Y := 0 to H - 1 do
    begin
      Row := Bmp.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Buf[(Y * W + X) * 2] := 255;
        Buf[(Y * W + X) * 2 + 1] := (Row[X * 3] + Row[X * 3 + 1] + Row[X * 3 + 2]) div 3;
      end;
    end;
  finally
    Bmp.Free;
  end;
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  glGenTextures(1, @Tex);
  glBindTexture(GL_TEXTURE_2D, Tex);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, cglClampToEdge);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, cglClampToEdge);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_LUMINANCE_ALPHA, W, H, 0, GL_LUMINANCE_ALPHA,
    GL_UNSIGNED_BYTE, @Buf[0]);
  Result.Tex := Tex;
  Result.W := W;
  Result.H := H;
  GShared.Cache.Add(Key, Result);
end;

procedure TChartRendererOpenGL.Text(AX, AY: Single; const AText: string; AFont: TFont;
  AColor: TColor);
var
  T: TGLTextTex;
  RX, RY, QW, QH: Single;
begin
  if FUseFB then
  begin
    FFB.Text(AX, AY, AText, AFont, AColor);
    Exit;
  end;
  if AText = '' then Exit;
  T := TextTexture(AText, AFont);
  RX := Round(AX);
  RY := Round(AY);
  QW := T.W / FEff;
  QH := T.H / FEff;
  glEnable(GL_TEXTURE_2D);
  glBindTexture(GL_TEXTURE_2D, T.Tex);
  glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE);
  SetColor(AColor, 255);
  glBegin(GL_QUADS);
  glTexCoord2f(0, 0);
  glVertex2f(RX, RY);
  glTexCoord2f(1, 0);
  glVertex2f(RX + QW, RY);
  glTexCoord2f(1, 1);
  glVertex2f(RX + QW, RY + QH);
  glTexCoord2f(0, 1);
  glVertex2f(RX, RY + QH);
  glEnd;
  glDisable(GL_TEXTURE_2D);
end;

procedure TChartRendererOpenGL.TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont;
  AColor: TColor; AAngleDeg: Single);
var
  T: TGLTextTex;
  HW, HH: Single;
begin
  if FUseFB then
  begin
    FFB.TextRotated(ACX, ACY, AText, AFont, AColor, AAngleDeg);
    Exit;
  end;
  if AText = '' then Exit;
  T := TextTexture(AText, AFont);
  HW := T.W / FEff / 2;
  HH := T.H / FEff / 2;
  glPushMatrix;
  glTranslatef(ACX, ACY, 0);
  glRotatef(AAngleDeg, 0, 0, 1);
  glEnable(GL_TEXTURE_2D);
  glBindTexture(GL_TEXTURE_2D, T.Tex);
  glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE);
  SetColor(AColor, 255);
  glBegin(GL_QUADS);
  glTexCoord2f(0, 0);
  glVertex2f(-HW, -HH);
  glTexCoord2f(1, 0);
  glVertex2f(HW, -HH);
  glTexCoord2f(1, 1);
  glVertex2f(HW, HH);
  glTexCoord2f(0, 1);
  glVertex2f(-HW, HH);
  glEnd;
  glDisable(GL_TEXTURE_2D);
  glPopMatrix;
end;

{ ---- compose : degrade radial en un seul eventail ---- }

{ sommet de FillPoly : en mode degrade, couleur interpolee selon la projection sur l'axe (Gouraud, continu) }
procedure TChartRendererOpenGL.Vtx(AX, AY: Single);
begin
  if FGradOn then
    SetColor(ChartBlend(FGradFrom, FGradTo,
      EnsureRange(((AX - FGradX) * FGradUX + (AY - FGradY) * FGradUY) / FGradLen, 0, 1)), FGradAlpha);
  glVertex2f(AX, AY);
end;

function TChartRendererOpenGL.NativeGradient: Boolean;
begin
  Result := True;
end;

procedure TChartRendererOpenGL.GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
var
  Len: Single;
begin
  if FUseFB then
  begin
    FFB.GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  if Length(AP) < 3 then Exit;
  Len := Hypot(AX2 - AX1, AY2 - AY1);
  if Len < 0.01 then
  begin
    inherited GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  FGradFrom := AFrom;
  FGradTo := ATo;
  FGradAlpha := AAlpha;
  FGradX := AX1;
  FGradY := AY1;
  FGradUX := (AX2 - AX1) / Len;
  FGradUY := (AY2 - AY1) / Len;
  FGradLen := Len;
  FGradOn := True;
  try
    FillPoly(AP);
  finally
    FGradOn := False;
  end;
end;

procedure TChartRendererOpenGL.GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer;
  AVertical: Boolean; const AStroke: TChartStroke);
var
  Q: array[0..3] of TPointF;
begin
  if FUseFB then
  begin
    FFB.GradientRect(AX, AY, AW, AH, AFrom, ATo, AAlpha, AVertical, AStroke);
    Exit;
  end;
  if (AW <= 0) or (AH <= 0) then Exit;
  Q[0] := PointF(AX, AY);
  Q[1] := PointF(AX + AW, AY);
  Q[2] := PointF(AX + AW, AY + AH);
  Q[3] := PointF(AX, AY + AH);
  if AVertical then
    GradientPolygon(Q, AFrom, ATo, AAlpha, AX, AY, AX, AY + AH)
  else
    GradientPolygon(Q, AFrom, ATo, AAlpha, AX, AY, AX + AW, AY);
  if AStroke.Width > 0 then Rectangle(AX, AY, AW, AH, NoFill, AStroke);
end;

procedure TChartRendererOpenGL.Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor);
var
  N, I: Integer;
  A: Double;
begin
  if FUseFB then
  begin
    FFB.Disc(ACX, ACY, ARadius, ACenter, AEdge);
    Exit;
  end;
  if ARadius <= 0 then Exit;
  N := EnsureRange(Ceil(Sqrt(ARadius) * 6), 24, 400);
  glBegin(GL_TRIANGLE_FAN);
  SetColor(ACenter, 255);
  glVertex2f(ACX, ACY);
  SetColor(AEdge, 255);
  for I := 0 to N do
  begin
    A := 2 * Pi * I / N;
    glVertex2f(ACX + ARadius * Cos(A), ACY + ARadius * Sin(A));
  end;
  glEnd;
end;

initialization
  TChartRendererOpenGL.DefaultSupersample := 2;
  RegisterChartRenderer(rsOpenGL, TChartRendererOpenGL);

finalization
  FreeAndNil(GShared);

end.
