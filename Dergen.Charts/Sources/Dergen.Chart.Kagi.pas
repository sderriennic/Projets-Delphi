{******************************************************************************
 * Dergen.Chart.Kagi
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
unit Dergen.Chart.Kagi;

{ TKagiCtrl - graphique Kagi (Delphi 10.2), derive de TRenkoCtrl (memes items : AddItem(AValue, ACaption, AColor))
  BrickSize : amplitude d'inversion en unites de prix (0 = automatique, environ 1/10 de l'amplitude)
              Le trait change de sens quand le prix recule d'au moins cette amplitude
  Trait epais (couleur ColorIncrease) : le prix franchit le sommet precedent ; trait fin (ColorDecrease) : il
  casse le creux precedent
  BrickWidth : largeur de la zone de survol en % de la colonne
  Orientation : coVertical (defaut, prix en Y) ou coHorizontal (prix en X)
  Survol : Idx = cotation qui a termine le trait, Sub = numero du trait }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian,
  Dergen.Chart.Renko;

type
  TKagiCtrl = class(TRenkoCtrl)
  private
    procedure DrawPiece(ARenderer: TChartRenderer; AIndex: Integer; AY0, AY1: Double; AThick: Boolean);
  protected
    function StepSize: Double; override;
    procedure CollectNotes(var ANotes: TArray<TChartNote>); override;
    procedure Rebuild; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
  end;

implementation

{ amplitude d'inversion : 1/10 de l'amplitude des prix si automatique }
function TKagiCtrl.StepSize: Double;
var
  I: Integer;
  Lo, Hi: Double;
  Any: Boolean;
begin
  Result := BrickSize;
  if Result > 0 then Exit;
  Any := False;
  Lo := 0;
  Hi := 0;
  for I := 0 to Items.Count - 1 do
    if Items[I].Visible then
    begin
      if not Any then
      begin
        Lo := Items[I].Value;
        Hi := Lo;
        Any := True;
      end
      else
      begin
        Lo := Min(Lo, Items[I].Value);
        Hi := Max(Hi, Items[I].Value);
      end;
    end;
  if Hi - Lo < 1E-12 then Result := 1 else Result := NiceStep((Hi - Lo) / 10);
end;

procedure TKagiCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
begin
  AddNote(ANotes, 'Trait épais (yang) : hausse', ColorIncrease, nkLine);
  AddNote(ANotes, 'Trait fin (yin) : baisse', ColorDecrease, nkLine);
end;

procedure TKagiCtrl.Rebuild;
var
  I, Dir, Src: Integer;
  R, P, Start, Cur, PrevPeak, PrevTrough: Double;
  Thick, First, Started: Boolean;

  { termine le trait courant (de Start a Cur) et fixe son epaisseur }
  procedure CloseSeg;
  var
    C: TRenkoCol;
  begin
    AddCol(Start, Cur, Src);
    C := FCols[FCols.Count - 1];
    if First then
    begin
      Thick := Cur > Start;
      First := False;
    end;
    C.Thick0 := Thick;
    C.Thick1 := Thick;
    if Cur > Start then
    begin
      if (not Thick) and (not IsNaN(PrevPeak)) and (Cur > PrevPeak) then
      begin
        C.Split := Max(PrevPeak, Start);
        C.Thick0 := False;
        C.Thick1 := True;
        Thick := True;
      end;
      PrevPeak := Cur;
    end
    else
    begin
      if Thick and (not IsNaN(PrevTrough)) and (Cur < PrevTrough) then
      begin
        C.Split := Min(PrevTrough, Start);
        C.Thick0 := True;
        C.Thick1 := False;
        Thick := False;
      end;
      PrevTrough := Cur;
    end;
    FCols[FCols.Count - 1] := C;
  end;

begin
  FColsDirty := False;
  FCols.Clear;
  R := StepSize;
  Dir := 0;
  Src := 0;
  Start := 0;
  Cur := 0;
  PrevPeak := NaN;
  PrevTrough := NaN;
  Thick := True;
  First := True;
  Started := False;
  for I := 0 to Items.Count - 1 do
  begin
    if not Items[I].Visible then Continue;
    P := Items[I].Value;
    if not Started then
    begin
      Start := P;
      Cur := P;
      Started := True;
      Continue;
    end;
    if Dir = 0 then
    begin
      if P >= Start + R then
        Dir := 1
      else if P <= Start - R then
        Dir := -1;
      if Dir <> 0 then
      begin
        Cur := P;
        Src := I;
      end;
    end
    else if Dir = 1 then
    begin
      if P > Cur then
      begin
        Cur := P;
        Src := I;
      end
      else if P <= Cur - R then
      begin
        CloseSeg;
        Dir := -1;
        Start := Cur;
        Cur := P;
        Src := I;
      end;
    end
    else
    begin
      if P < Cur then
      begin
        Cur := P;
        Src := I;
      end
      else if P >= Cur + R then
      begin
        CloseSeg;
        Dir := 1;
        Start := Cur;
        Cur := P;
        Src := I;
      end;
    end;
    if FCols.Count >= 20000 then Break;
  end;
  if Dir <> 0 then CloseSeg;
end;

procedure TKagiCtrl.DrawPiece(ARenderer: TChartRenderer; AIndex: Integer; AY0, AY1: Double; AThick: Boolean);
var
  P0, P1: TPointF;
  Cl: TColor;
begin
  if AThick then Cl := ColorIncrease else Cl := ColorDecrease;
  P0 := PointAt(CatCenter(AIndex), ValuePix(AY0));
  P1 := PointAt(CatCenter(AIndex), ValuePix(AY1));
  if AThick then
    ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(Cl, 4))
  else
    ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(Cl, 1.8));
end;

procedure TKagiCtrl.PaintData(ARenderer: TChartRenderer);
var
  I: Integer;
  C: TRenkoCol;
  P0, P1: TPointF;
  Cl: TColor;
begin
  for I := 0 to ColCount - 1 do
  begin
    C := Col(I);
    if IsNaN(C.Split) then
      DrawPiece(ARenderer, I, C.Y0, C.Y1, C.Thick0)
    else
    begin
      DrawPiece(ARenderer, I, C.Y0, C.Split, C.Thick0);
      DrawPiece(ARenderer, I, C.Split, C.Y1, C.Thick1);
    end;
    { liaison horizontale vers le trait suivant, au prix du retournement }
    if I < ColCount - 1 then
    begin
      if C.Thick1 then Cl := ColorIncrease else Cl := ColorDecrease;
      P0 := PointAt(CatCenter(I), ValuePix(C.Y1));
      P1 := PointAt(CatCenter(I + 1), ValuePix(C.Y1));
      if C.Thick1 then
        ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(Cl, 4))
      else
        ARenderer.Line(P0.X, P0.Y, P1.X, P1.Y, ChartStroke(Cl, 1.8));
    end;
  end;
end;

end.
