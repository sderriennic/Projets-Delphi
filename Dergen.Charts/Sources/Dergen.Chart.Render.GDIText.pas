{******************************************************************************
 * Dergen.Chart.Render.GDIText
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
unit Dergen.Chart.Render.GDIText;

{ Texte pivote GDI centre sur son ENCRE, Delphi 10.2
  GDI place un texte pivote par le coin de sa cellule ; la cellule inclut de l'espace au-dessus des
  capitales et sous la ligne de base, donc le texte visible n'est pas au centre de sa cellule. La
  position est donc calculee d'apres le dessin reel : le texte est trace une fois sur une image de
  travail, on mesure la boite de l'encre, et on en deduit l'origine qui place le centre de l'encre
  exactement en (CX, CY). Utilise par les moteurs GDI+ et GDI. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, System.Types, Vcl.Graphics;

{ origine (coin haut gauche de la cellule, a passer a TextOut) pour que l'encre de S, tracee avec AFont
  pivotee de AAngleDeg (sens horaire), soit centree en (CX, CY) }
function ChartRotatedTextOrigin(AFont: TFont; const AText: string; ACX, ACY, AAngleDeg: Single): TPoint;

{ cree le HFONT pivote correspondant a AFont (a affecter a Canvas.Font.Handle) }
function ChartRotatedFontHandle(AFont: TFont; ACanvas: TCanvas; AAngleDeg: Single): HFONT;

implementation

function ChartRotatedFontHandle(AFont: TFont; ACanvas: TCanvas; AAngleDeg: Single): HFONT;
var
  LF: TLogFont;
begin
  ACanvas.Font.Assign(AFont);
  GetObject(ACanvas.Font.Handle, SizeOf(LF), @LF);
  LF.lfEscapement := Round(-AAngleDeg * 10);
  LF.lfOrientation := LF.lfEscapement;
  LF.lfQuality := ANTIALIASED_QUALITY;
  Result := CreateFontIndirect(LF);
end;

function ChartRotatedTextOrigin(AFont: TFont; const AText: string; ACX, ACY, AAngleDeg: Single): TPoint;
var
  Bmp: TBitmap;
  W, H, Sz, X, Y, MinX, MaxX, MinY, MaxY, Ox, Oy: Integer;
  Th, C, Sn, InkX, InkY: Double;
  Row: PByte;
begin
  Th := DegToRad(AAngleDeg);
  C := Cos(Th);
  Sn := Sin(Th);
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.Canvas.Font.Assign(AFont);
    W := Bmp.Canvas.TextWidth(AText);
    H := Bmp.Canvas.TextHeight(AText);
    Sz := Ceil(Sqrt(W * W + H * H)) + 12;
    Bmp.SetSize(Sz, Sz);
    Bmp.Canvas.Brush.Color := clWhite;
    Bmp.Canvas.FillRect(Rect(0, 0, Sz, Sz));
    Bmp.Canvas.Font.Handle := ChartRotatedFontHandle(AFont, Bmp.Canvas, AAngleDeg);
    Bmp.Canvas.Font.Color := clBlack;
    Bmp.Canvas.Brush.Style := bsClear;
    { origine theorique (cellule centree) dans l'image de travail }
    Ox := Round(Sz / 2 - (W / 2 * C - H / 2 * Sn));
    Oy := Round(Sz / 2 - (W / 2 * Sn + H / 2 * C));
    Bmp.Canvas.TextOut(Ox, Oy, AText);
    MinX := Sz;
    MinY := Sz;
    MaxX := -1;
    MaxY := -1;
    for Y := 0 to Sz - 1 do
    begin
      Row := Bmp.ScanLine[Y];
      for X := 0 to Sz - 1 do
        if PByte(NativeUInt(Row) + NativeUInt(X * 3))^ < 170 then   { pixel assez sombre : encre }
        begin
          if X < MinX then MinX := X;
          if X > MaxX then MaxX := X;
          if Y < MinY then MinY := Y;
          if Y > MaxY then MaxY := Y;
        end;
    end;
    if MaxX < 0 then
    begin
      { rien de visible : repli sur le centrage de la cellule }
      Result.X := Round(ACX - (W / 2 * C - H / 2 * Sn));
      Result.Y := Round(ACY - (W / 2 * Sn + H / 2 * C));
      Exit;
    end;
    InkX := (MinX + MaxX + 1) / 2;
    InkY := (MinY + MaxY + 1) / 2;
    { decalage encre / origine mesure, applique a la cible }
    Result.X := Round(ACX - (InkX - Ox));
    Result.Y := Round(ACY - (InkY - Oy));
  finally
    Bmp.Free;
  end;
end;

end.
