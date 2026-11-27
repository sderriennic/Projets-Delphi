{******************************************************************************
 * Dergen.Chart.Render.SvgDoc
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
unit Dergen.Chart.Render.SvgDoc;

{ Serialisation SVG des primitives de Dergen.Chart.Render (Delphi 10.2), sans bibliotheque externe
  Classe de base de Dergen.Chart.Render.SVG (rasterisation par SVGIconImageList) et de
  Dergen.Chart.Render.HTML5 (SVG integre dans une page HTML, rasterisee par Delphi HTML Components).
  Utilisee seule (non enregistree), l'affichage est celui du moteur GDI+ de repli.
    - SaveToFile('x.svg') ecrit le document SVG (UTF-8) ; autre extension : image
    - AsSVG : le document sous forme de chaine
  Fond : rect de la couleur du composant, aucun si le composant est transparent }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Math, Vcl.Graphics,
  Dergen.Chart.Render, Dergen.Chart.Render.Mirror;

type
  TChartRendererSvgDoc = class(TChartRendererMirror)
  protected
    FGrad: Integer;
    function StrokeAttrs(const AStroke: TChartStroke): string;
    function FillAttrs(const AF: TChartFill): string;
    function Points(const AP: array of TPointF): string;
    function XmlEscape(const AText: string): string;
    function BuildLayerDocument(ALayer: TChartLayer): string; override;
    procedure DoBeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer); override;
    procedure DoLine(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke); override;
    procedure DoPolyline(const AP: array of TPointF; const AStroke: TChartStroke); override;
    procedure DoPolygon(const AP: array of TPointF; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure DoEllipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure DoRectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure DoArc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); override;
    procedure DoBezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); override;
    procedure DoText(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); override;
    procedure DoDisc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor); override;
    procedure DoGradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); override;
  public
    function BuildDocument: string; override;
    function AsSVG: string;
    procedure SaveToFile(const AFileName: string); override;
  end;

implementation

function TChartRendererSvgDoc.XmlEscape(const AText: string): string;
begin
  Result := StringReplace(AText, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
end;

function TChartRendererSvgDoc.StrokeAttrs(const AStroke: TChartStroke): string;
var
  W: Single;
begin
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then
    Exit(' stroke="none"');
  Result := ' stroke="' + Hex(AStroke.Color) + '"';
  if AStroke.Alpha < 255 then Result := Result + ' stroke-opacity="' + Opacity(AStroke.Alpha) + '"';
  Result := Result + ' stroke-width="' + Num(AStroke.Width) + '"';
  W := Max(AStroke.Width, 1);
  case AStroke.Dash of
    cdDot: Result := Result + ' stroke-dasharray="' + Num(W) + ',' + Num(W) + '"';
    cdDash: Result := Result + ' stroke-dasharray="' + Num(3 * W) + ',' + Num(W) + '"';
  end;
end;

function TChartRendererSvgDoc.FillAttrs(const AF: TChartFill): string;
begin
  if AF.Alpha = 0 then
    Exit(' fill="none"');
  Result := ' fill="' + Hex(AF.Color) + '"';
  if AF.Alpha < 255 then Result := Result + ' fill-opacity="' + Opacity(AF.Alpha) + '"';
end;

function TChartRendererSvgDoc.Points(const AP: array of TPointF): string;
var
  I: Integer;
  SB: TStringBuilder;
begin
  SB := TStringBuilder.Create;
  try
    for I := 0 to High(AP) do
    begin
      if I > 0 then SB.Append(' ');
      SB.Append(Num(AP[I].X)).Append(',').Append(Num(AP[I].Y));
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure TChartRendererSvgDoc.DoBeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer);
begin
  if ALayer <> clyStatic then Exit;
  FGrad := 0;
  if not Transparent then
    Doc.Append('<rect width="').Append(AWidth).Append('" height="').Append(AHeight)
      .Append('" fill="').Append(Hex(BackColor)).Append('"/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoLine(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke);
begin
  Doc.Append('<line x1="').Append(Num(AX1)).Append('" y1="').Append(Num(AY1))
    .Append('" x2="').Append(Num(AX2)).Append('" y2="').Append(Num(AY2)).Append('"')
    .Append(StrokeAttrs(AStroke)).Append('/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoPolyline(const AP: array of TPointF; const AStroke: TChartStroke);
begin
  Doc.Append('<polyline fill="none" points="').Append(Points(AP)).Append('"')
    .Append(StrokeAttrs(AStroke)).Append('/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoPolygon(const AP: array of TPointF; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  Doc.Append('<polygon points="').Append(Points(AP)).Append('"').Append(FillAttrs(AFill))
    .Append(StrokeAttrs(AStroke)).Append('/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoEllipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  Doc.Append('<ellipse cx="').Append(Num(ACX)).Append('" cy="').Append(Num(ACY))
    .Append('" rx="').Append(Num(ARX)).Append('" ry="').Append(Num(ARY)).Append('"')
    .Append(FillAttrs(AFill)).Append(StrokeAttrs(AStroke)).Append('/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoRectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  Doc.Append('<rect x="').Append(Num(AX)).Append('" y="').Append(Num(AY))
    .Append('" width="').Append(Num(AW)).Append('" height="').Append(Num(AH)).Append('"')
    .Append(FillAttrs(AFill)).Append(StrokeAttrs(AStroke)).Append('/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoArc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
  const AStroke: TChartStroke);
var
  A0, A1: Double;
  Large, Sweep: Integer;
begin
  if Abs(ASweepDeg) >= 360 then
  begin
    Doc.Append('<circle cx="').Append(Num(ACX)).Append('" cy="').Append(Num(ACY))
      .Append('" r="').Append(Num(ARadius)).Append('" fill="none"').Append(StrokeAttrs(AStroke))
      .Append('/>').AppendLine;
    Exit;
  end;
  A0 := DegToRad(AStartDeg);
  A1 := DegToRad(AStartDeg + ASweepDeg);
  if Abs(ASweepDeg) > 180 then Large := 1 else Large := 0;
  if ASweepDeg > 0 then Sweep := 1 else Sweep := 0;
  Doc.Append('<path fill="none" d="M').Append(Num(ACX + ARadius * Cos(A0))).Append(' ')
    .Append(Num(ACY + ARadius * Sin(A0))).Append(' A').Append(Num(ARadius)).Append(' ').Append(Num(ARadius))
    .Append(' 0 ').Append(Large).Append(' ').Append(Sweep).Append(' ')
    .Append(Num(ACX + ARadius * Cos(A1))).Append(' ').Append(Num(ACY + ARadius * Sin(A1))).Append('"')
    .Append(StrokeAttrs(AStroke)).Append('/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoBezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
  const AStroke: TChartStroke);
begin
  Doc.Append('<path fill="none" d="M').Append(Num(AX1)).Append(' ').Append(Num(AY1))
    .Append(' C').Append(Num(AX2)).Append(' ').Append(Num(AY2)).Append(' ')
    .Append(Num(AX3)).Append(' ').Append(Num(AY3)).Append(' ')
    .Append(Num(AX4)).Append(' ').Append(Num(AY4)).Append('"')
    .Append(StrokeAttrs(AStroke)).Append('/>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoText(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor);
var
  Asc, Em, Cell: Single;
  Deco: string;
begin
  FontInfo(AFont, Asc, Em, Cell);
  Doc.Append('<text x="').Append(Num(AX)).Append('" y="').Append(Num(AY + Asc))
    .Append('" font-family="''').Append(XmlEscape(AFont.Name)).Append(''',sans-serif"')
    .Append(' font-size="').Append(Num(Em)).Append('" fill="').Append(Hex(AColor)).Append('"');
  if fsBold in AFont.Style then Doc.Append(' font-weight="bold"');
  if fsItalic in AFont.Style then Doc.Append(' font-style="italic"');
  Deco := '';
  if fsUnderline in AFont.Style then Deco := 'underline';
  if fsStrikeOut in AFont.Style then Deco := Trim(Deco + ' line-through');
  if Deco <> '' then Doc.Append(' text-decoration="').Append(Deco).Append('"');
  Doc.Append(' xml:space="preserve">').Append(XmlEscape(AText)).Append('</text>').AppendLine;
end;

procedure TChartRendererSvgDoc.DoDisc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor);
begin
  Inc(FGrad);
  Doc.Append('<radialGradient id="g').Append(FGrad).Append('" gradientUnits="userSpaceOnUse" cx="')
    .Append(Num(ACX)).Append('" cy="').Append(Num(ACY)).Append('" r="').Append(Num(ARadius))
    .Append('"><stop offset="0" stop-color="').Append(Hex(ACenter))
    .Append('"/><stop offset="1" stop-color="').Append(Hex(AEdge)).Append('"/></radialGradient>')
    .AppendLine;
  Doc.Append('<circle cx="').Append(Num(ACX)).Append('" cy="').Append(Num(ACY)).Append('" r="')
    .Append(Num(ARadius)).Append('" fill="url(#g').Append(FGrad).Append(')"/>').AppendLine;
end;

{ degrade lineaire SVG : linearGradient en coordonnees utilisateur, opacite portee par les arrets }
procedure TChartRendererSvgDoc.DoGradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
begin
  Inc(FGrad);
  Doc.Append('<linearGradient id="g').Append(FGrad).Append('" gradientUnits="userSpaceOnUse" x1="')
    .Append(Num(AX1)).Append('" y1="').Append(Num(AY1)).Append('" x2="').Append(Num(AX2))
    .Append('" y2="').Append(Num(AY2)).Append('"><stop offset="0" stop-color="').Append(Hex(AFrom))
    .Append('" stop-opacity="').Append(Opacity(AAlpha)).Append('"/><stop offset="1" stop-color="')
    .Append(Hex(ATo)).Append('" stop-opacity="').Append(Opacity(AAlpha)).Append('"/></linearGradient>')
    .AppendLine;
  Doc.Append('<polygon points="').Append(Points(AP)).Append('" fill="url(#g').Append(FGrad)
    .Append(')"/>').AppendLine;
end;

function TChartRendererSvgDoc.BuildLayerDocument(ALayer: TChartLayer): string;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + sLineBreak +
    '<svg xmlns="http://www.w3.org/2000/svg" width="' + IntToStr(Width) + '" height="' +
    IntToStr(Height) + '" viewBox="0 0 ' + IntToStr(Width) + ' ' + IntToStr(Height) + '">' +
    sLineBreak + '<g stroke-miterlimit="10">' + sLineBreak + LayerText(ALayer) + '</g>' +
    sLineBreak + '</svg>' + sLineBreak;
end;

function TChartRendererSvgDoc.BuildDocument: string;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + sLineBreak +
    '<svg xmlns="http://www.w3.org/2000/svg" width="' + IntToStr(Width) + '" height="' +
    IntToStr(Height) + '" viewBox="0 0 ' + IntToStr(Width) + ' ' + IntToStr(Height) + '">' +
    sLineBreak + '<g stroke-miterlimit="10">' + sLineBreak +
    '<g id="static">' + sLineBreak + StaticText + '</g>' + sLineBreak;
  if IncludeDynamic then
    Result := Result + '<g id="dynamic">' + sLineBreak + DynamicText + '</g>' + sLineBreak;
  Result := Result + '</g>' + sLineBreak + '</svg>' + sLineBreak;
end;

function TChartRendererSvgDoc.AsSVG: string;
begin
  Result := BuildDocument;
end;

procedure TChartRendererSvgDoc.SaveToFile(const AFileName: string);
begin
  if SameText(ExtractFileExt(AFileName), '.svg') then
    SaveText(AFileName, BuildDocument)
  else
    SaveRaster(AFileName);
end;

end.
