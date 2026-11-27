{******************************************************************************
 * Dergen.Chart.Export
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
unit Dergen.Chart.Export;

{ Export de donnees (CSV) et impression d'un diagramme (Delphi 10.2).
  Extrait de TChartBase, qui garde SaveToStrings / SaveToCsv / PrintTo comme facade. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.TypInfo, System.Variants,
  Vcl.Graphics, Vcl.Printers;

{ une ligne d'en-tete (noms des proprietes publiees de la classe d'element) puis une ligne par element }
procedure ChartItemsToStrings(ACol: TCollection; AStrings: TStrings; ADelimiter: Char = ';');

{ imprime ABmp ajuste a la page (largeur, puis hauteur si necessaire) }
procedure ChartPrintBitmap(APrinter: TPrinter; ABmp: TBitmap; const ATitle: string);

implementation

function CsvCell(const AText: string; ADelimiter: Char): string;
begin
  Result := AText;
  if (Pos(ADelimiter, AText) > 0) or (Pos('"', AText) > 0) or (Pos(#10, AText) > 0) or (Pos(#13, AText) > 0) then
    Result := '"' + StringReplace(AText, '"', '""', [rfReplaceAll]) + '"';
end;

procedure ChartItemsToStrings(ACol: TCollection; AStrings: TStrings; ADelimiter: Char);
const
  Kinds = [tkInteger, tkChar, tkFloat, tkString, tkLString, tkWString, tkUString, tkEnumeration];
var
  PL: PPropList;
  N, I, J: Integer;
  Line: string;
begin
  AStrings.BeginUpdate;
  try
    AStrings.Clear;
    N := GetPropList(ACol.ItemClass.ClassInfo, Kinds, nil);
    if N = 0 then Exit;
    GetMem(PL, N * SizeOf(Pointer));
    try
      GetPropList(ACol.ItemClass.ClassInfo, Kinds, PL, False);
      Line := '';
      for J := 0 to N - 1 do
      begin
        if J > 0 then Line := Line + ADelimiter;
        Line := Line + CsvCell(string(PL^[J]^.Name), ADelimiter);
      end;
      AStrings.Add(Line);
      for I := 0 to ACol.Count - 1 do
      begin
        Line := '';
        for J := 0 to N - 1 do
        begin
          if J > 0 then Line := Line + ADelimiter;
          Line := Line + CsvCell(VarToStr(GetPropValue(ACol.Items[I], string(PL^[J]^.Name), True)), ADelimiter);
        end;
        AStrings.Add(Line);
      end;
    finally
      FreeMem(PL);
    end;
  finally
    AStrings.EndUpdate;
  end;
end;

procedure ChartPrintBitmap(APrinter: TPrinter; ABmp: TBitmap; const ATitle: string);
var
  W, H: Integer;
begin
  APrinter.Title := ATitle;
  APrinter.BeginDoc;
  try
    W := APrinter.PageWidth;
    H := MulDiv(W, ABmp.Height, ABmp.Width);
    if H > APrinter.PageHeight then
    begin
      H := APrinter.PageHeight;
      W := MulDiv(H, ABmp.Width, ABmp.Height);
    end;
    APrinter.Canvas.StretchDraw(Rect(0, 0, W, H), ABmp);
  finally
    APrinter.EndDoc;
  end;
end;

end.
