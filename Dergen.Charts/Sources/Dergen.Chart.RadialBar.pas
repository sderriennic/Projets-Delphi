{******************************************************************************
 * Dergen.Chart.RadialBar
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
unit Dergen.Chart.RadialBar;

{ TRadialBarCtrl - barres radiales (anneaux concentriques) (Delphi 10.2), base sur Dergen.Chart.Base
  Items : un anneau par element (Value >= 0), le premier a l'exterieur ; AddItem(AValue, ACaption, AColor)
  MaxValue    : valeur d'un tour complet de l'arc (0 = automatique : la plus grande valeur)
  SweepAngle  : amplitude de l'arc en degres (defaut 270)
  InnerRadius : rayon du vide central en % du rayon (defaut 25)
  BarWidth    : epaisseur de l'anneau en % de la place disponible (defaut 70)
  Orientation : coVertical (defaut, depart en haut) ou coHorizontal (depart a gauche) ; sens horaire
  ShowItemLabels : valeur a l'extremite de chaque barre
  Survol : Idx = anneau, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TRadialBarItem = class(TChartItem)
  private
    FValue: Double;
    procedure SetValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Value: Double read FValue write SetValue;
  end;

  TRadialBarItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TRadialBarItem;
    procedure SetItem(AIndex: Integer; AValue: TRadialBarItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TRadialBarItem;
    property Items[Index: Integer]: TRadialBarItem read GetItem write SetItem; default;
  end;

  TRadialBarCtrl = class(TChartBase)
  private
    FItems: TRadialBarItems;
    FMaxValue: Double;
    FSweep, FInner, FBarWidth: Integer;
    FOrientation: TChartOrientation;
    FCx, FCy, FR, FPitch, FR0: Single;
    FMaxEff: Double;
    procedure SetItems(AValue: TRadialBarItems);
    procedure SetMaxValue(const AValue: Double);
    procedure SetSweep(AValue: Integer);
    procedure SetInner(AValue: Integer);
    procedure SetBarWidth(AValue: Integer);
    procedure SetOrientation(AValue: TChartOrientation);
    function StartAngle: Single;
    function VisibleRank(AIndex: Integer): Integer;
    function VisibleCount: Integer;
    function OuterOf(ARank: Integer): Single;
    function ThickOf: Single;
    procedure RingPoly(ARank: Integer; AFrac: Double; out AP: TArray<TPointF>);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure BeforeRender; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = ''; AColor: TColor = clNone): TRadialBarItem;
  published
    property Items: TRadialBarItems read FItems write SetItems;
    property MaxValue: Double read FMaxValue write SetMaxValue;
    property SweepAngle: Integer read FSweep write SetSweep default 270;
    property InnerRadius: Integer read FInner write SetInner default 25;
    property BarWidth: Integer read FBarWidth write SetBarWidth default 70;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
  end;

implementation

{ TRadialBarItem }

constructor TRadialBarItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TRadialBarItem.Assign(ASource: TPersistent);
begin
  if ASource is TRadialBarItem then
    FValue := TRadialBarItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TRadialBarItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TRadialBarItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TRadialBarItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TRadialBarItems }

constructor TRadialBarItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TRadialBarItem);
end;

function TRadialBarItems.Add: TRadialBarItem;
begin
  Result := TRadialBarItem(inherited Add);
end;

function TRadialBarItems.GetItem(AIndex: Integer): TRadialBarItem;
begin
  Result := TRadialBarItem(inherited GetItem(AIndex));
end;

procedure TRadialBarItems.SetItem(AIndex: Integer; AValue: TRadialBarItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TRadialBarCtrl }

constructor TRadialBarCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TRadialBarItems.Create(Self);
  FSweep := 270;
  FInner := 25;
  FBarWidth := 70;
  ShowItemLabels := True;
  Width := 360;
  Height := 320;
end;

destructor TRadialBarCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TRadialBarCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TRadialBarCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TRadialBarCtrl.SetItems(AValue: TRadialBarItems);
begin
  FItems.Assign(AValue);
end;

function TRadialBarCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TRadialBarItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TRadialBarCtrl.SetMaxValue(const AValue: Double);
begin
  FMaxValue := Max(AValue, 0);
  FStaticDirty := True;
  Redraw;
end;

procedure TRadialBarCtrl.SetSweep(AValue: Integer);
begin
  FSweep := EnsureRange(AValue, 90, 360);
  FStaticDirty := True;
  Redraw;
end;

procedure TRadialBarCtrl.SetInner(AValue: Integer);
begin
  FInner := EnsureRange(AValue, 0, 80);
  FStaticDirty := True;
  Redraw;
end;

procedure TRadialBarCtrl.SetBarWidth(AValue: Integer);
begin
  FBarWidth := EnsureRange(AValue, 20, 100);
  FStaticDirty := True;
  Redraw;
end;

procedure TRadialBarCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TRadialBarCtrl.StartAngle: Single;
begin
  if FOrientation = coVertical then Result := -90 else Result := 180;
end;

function TRadialBarCtrl.VisibleCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then Inc(Result);
end;

{ rang d'affichage (0 = anneau exterieur) ; -1 si l'element est masque }
function TRadialBarCtrl.VisibleRank(AIndex: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  if (AIndex < 0) or (AIndex >= FItems.Count) or not FItems[AIndex].Visible then Exit;
  Result := 0;
  for I := 0 to AIndex - 1 do
    if FItems[I].Visible then Inc(Result);
end;

procedure TRadialBarCtrl.BeforeRender;
var
  I: Integer;
begin
  FMaxEff := FMaxValue;
  if FMaxEff <= 0 then
    for I := 0 to FItems.Count - 1 do
      if FItems[I].Visible then FMaxEff := Max(FMaxEff, FItems[I].Value);
  if FMaxEff <= 0 then FMaxEff := 1;
end;

procedure TRadialBarCtrl.DoLayout;
var
  M: Single;
  N: Integer;
begin
  M := BorderWidth + 10;
  FCx := (AreaLeft + AreaRight) / 2;
  FCy := FTitleH + (ClientHeight - FTitleH) / 2;
  FR := Min(AreaRight - AreaLeft, ClientHeight - FTitleH) / 2 - M;
  if FR < 20 then FR := 20;
  FR0 := FR * FInner / 100;
  N := Max(VisibleCount, 1);
  FPitch := (FR - FR0) / N;
end;

function TRadialBarCtrl.OuterOf(ARank: Integer): Single;
begin
  Result := FR - ARank * FPitch - (FPitch - ThickOf) / 2;
end;

function TRadialBarCtrl.ThickOf: Single;
begin
  Result := FPitch * FBarWidth / 100;
end;

{ secteur annulaire de l'anneau ARank, de 0 a AFrac de l'arc }
procedure TRadialBarCtrl.RingPoly(ARank: Integer; AFrac: Double; out AP: TArray<TPointF>);
var
  N, I: Integer;
  A0, A1, Ro, Ri, A: Single;
begin
  Ro := OuterOf(ARank);
  Ri := Ro - ThickOf;
  A0 := StartAngle;
  A1 := A0 + FSweep * AFrac;
  N := Max(2, Ceil(FSweep * AFrac / 3));
  SetLength(AP, 2 * (N + 1));
  for I := 0 to N do
  begin
    A := DegToRad(A0 + (A1 - A0) * I / N);
    AP[I] := PointF(FCx + Ro * Cos(A), FCy + Ro * Sin(A));
    AP[2 * N + 1 - I] := PointF(FCx + Ri * Cos(A), FCy + Ri * Sin(A));
  end;
end;

procedure TRadialBarCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, R, TW, TH: Integer;
  P: TArray<TPointF>;
  Col: TColor;
  Fr: Double;
  Txt: string;
  A: Single;
begin
  inherited PaintStatic(ARenderer);
  TH := ARenderer.TextHeight('Ag', Font);
  for I := 0 to FItems.Count - 1 do
  begin
    R := VisibleRank(I);
    if R < 0 then Continue;
    Col := FItems[I].Color;
    RingPoly(R, 1, P);
    ARenderer.Polygon(P, ChartFill(ColorGrid, 110), NoStroke);
    Fr := EnsureRange(FItems[I].Value / FMaxEff, 0, 1);
    if Fr <= 0 then Continue;
    RingPoly(R, Fr, P);
    ARenderer.Polygon(P, ChartFill(Col), ChartStroke(ChartBlend(Col, clBlack, 0.25), 1));
    if ShowItemLabels and (ThickOf >= TH) then
    begin
      Txt := FormatFloat('0.##', FItems[I].Value);
      TW := ARenderer.TextWidth(Txt, Font);
      { au debut de l'arc, a l'interieur de la barre }
      A := DegToRad(StartAngle + 4 + TW / (OuterOf(R) - ThickOf / 2) * 180 / Pi / 2);
      ARenderer.LabelText(FCx + (OuterOf(R) - ThickOf / 2) * Cos(A) - TW / 2,
        FCy + (OuterOf(R) - ThickOf / 2) * Sin(A) - TH / 2, Txt, Font, TextOn(Col));
    end;
  end;
end;

procedure TRadialBarCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G, R: Integer;
  P: TArray<TPointF>;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then G := FSelIdx else G := FHoverIdx;
    R := VisibleRank(G);
    if R < 0 then Continue;
    RingPoly(R, 1, P);
    ARenderer.Polygon(P, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TRadialBarCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  D, A, S: Double;
  R, I: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  D := Sqrt(Sqr(AX - FCx) + Sqr(AY - FCy));
  if (D > FR) or (D < FR0) or (FPitch <= 0) then Exit;
  R := Trunc((FR - D) / FPitch);
  { angle depuis le depart, dans [0, 360[ }
  A := RadToDeg(ArcTan2(AY - FCy, AX - FCx)) - StartAngle;
  A := A - Floor(A / 360) * 360;
  S := FSweep;
  if A > S then Exit;
  for I := 0 to FItems.Count - 1 do
    if VisibleRank(I) = R then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
end;

function TRadialBarCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatFloat('0.##', FItems[AIdx].Value) +
    ' (' + FormatFloat('0.#', FItems[AIdx].Value / FMaxEff * 100) + ' %)';
end;

end.
