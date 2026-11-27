{******************************************************************************
 * Dergen.Chart.Gauge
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
unit Dergen.Chart.Gauge;

{ TGaugeCtrl - jauge circulaire (Delphi 10.2), base sur Dergen.Chart.Struct / TAngularChart
  Items : aiguilles ou valeurs (Value) ; AddItem(AValue, ACaption, AColor)
  Zones : plages colorees de l'echelle ; AddZone(AFrom, ATo, AColor)
  GaugeStyle : gsNeedle (cadran a aiguilles + zones) ou gsArc (arc de progression)
  RangeMin / RangeMax, MajorTicks, MinorTicks, ArcWidth (% du rayon)
  AngleStart (-135) et AngleSpan (270) : pour une demi-jauge, AngleStart = -90 et AngleSpan = 180
  Survol : Idx = element, Sub = 0 ; les aiguilles sont dessinees sur le calque dynamique
  (modifier Value ne reconstruit pas le cadran) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TGaugeStyle = (gsNeedle, gsArc);

  TGaugeItem = class(TChartItem)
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

  TGaugeItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TGaugeItem;
    procedure SetItem(AIndex: Integer; AValue: TGaugeItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TGaugeItem;
    property Items[Index: Integer]: TGaugeItem read GetItem write SetItem; default;
  end;

  TGaugeZone = class(TCollectionItem)
  private
    FFrom, FTo: Double;
    FColor: TColor;
    procedure SetFrom(const AValue: Double);
    procedure SetTo(const AValue: Double);
    procedure SetColor(AValue: TColor);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property FromValue: Double read FFrom write SetFrom;
    property ToValue: Double read FTo write SetTo;
    property Color: TColor read FColor write SetColor default clGreen;
  end;

  TGaugeZones = class(TOwnedCollection)
  private
    function GetItem(AIndex: Integer): TGaugeZone;
    procedure SetItem(AIndex: Integer; AValue: TGaugeZone);
  protected
    procedure Update(AItem: TCollectionItem); override;
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TGaugeZone;
    property Items[Index: Integer]: TGaugeZone read GetItem write SetItem; default;
  end;

  TGaugeCtrl = class(TAngularChart)
  private
    FItems: TGaugeItems;
    FZones: TGaugeZones;
    FRangeMin, FRangeMax: Double;
    FMajorTicks, FMinorTicks, FArcWidth: Integer;
    FStyle: TGaugeStyle;
    FShowValue: Boolean;
    procedure SetItems(AValue: TGaugeItems);
    procedure SetZones(AValue: TGaugeZones);
    procedure SetRangeMin(const AValue: Double);
    procedure SetRangeMax(const AValue: Double);
    procedure SetMajorTicks(AValue: Integer);
    procedure SetMinorTicks(AValue: Integer);
    procedure SetArcWidth(AValue: Integer);
    procedure SetStyle(AValue: TGaugeStyle);
    procedure SetShowValue(AValue: Boolean);
    function Fraction(const AValue: Double): Double;
    function OuterR: Single;
    function InnerR: Single;
    procedure Band(ARenderer: TChartRenderer; AR0, AR1, AD0, AD1: Double; AColor: TColor; AAlpha: Integer);
    function TipX(AIndex: Integer; ARadius: Single): Single;
    function TipY(AIndex: Integer; ARadius: Single): Single;
  protected
    function ItemsCollection: TCollection; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = '';
      AColor: TColor = clNone): TGaugeItem;
    function AddZone(AFrom, ATo: Double; AColor: TColor): TGaugeZone;
    procedure ClearZones;
    procedure ZonesChanged;
    { A = valeur sous le point, B = rayon normalise 0..1 }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Items: TGaugeItems read FItems write SetItems;
    property Zones: TGaugeZones read FZones write SetZones;
    property RangeMin: Double read FRangeMin write SetRangeMin;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property MajorTicks: Integer read FMajorTicks write SetMajorTicks default 5;
    property MinorTicks: Integer read FMinorTicks write SetMinorTicks default 4;
    property ArcWidth: Integer read FArcWidth write SetArcWidth default 12;
    property GaugeStyle: TGaugeStyle read FStyle write SetStyle default gsNeedle;
    property ShowValue: Boolean read FShowValue write SetShowValue default True;
    property AngleStart;
    property AngleSpan;
    property AngleDirection;
    property RangeFormat;
    property RangeUnit;
  end;


implementation



{ TGaugeItem }

constructor TGaugeItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TGaugeItem.Assign(ASource: TPersistent);
begin
  if ASource is TGaugeItem then
    FValue := TGaugeItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TGaugeItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TGaugeItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TGaugeItem.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

{ TGaugeItems }

constructor TGaugeItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TGaugeItem);
end;

function TGaugeItems.Add: TGaugeItem;
begin
  Result := TGaugeItem(inherited Add);
end;

function TGaugeItems.GetItem(AIndex: Integer): TGaugeItem;
begin
  Result := TGaugeItem(inherited GetItem(AIndex));
end;

procedure TGaugeItems.SetItem(AIndex: Integer; AValue: TGaugeItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TGaugeZone }

constructor TGaugeZone.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := clGreen;
  FTo := 100;
end;

procedure TGaugeZone.Assign(ASource: TPersistent);
begin
  if ASource is TGaugeZone then
  begin
    FFrom := TGaugeZone(ASource).FFrom;
    FTo := TGaugeZone(ASource).FTo;
    FColor := TGaugeZone(ASource).FColor;
    Changed(False);
  end
  else
    inherited Assign(ASource);
end;

procedure TGaugeZone.SetFrom(const AValue: Double);
begin
  FFrom := AValue;
  Changed(False);
end;

procedure TGaugeZone.SetTo(const AValue: Double);
begin
  FTo := AValue;
  Changed(False);
end;

procedure TGaugeZone.SetColor(AValue: TColor);
begin
  FColor := AValue;
  Changed(False);
end;

{ TGaugeZones }

constructor TGaugeZones.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TGaugeZone);
end;

function TGaugeZones.Add: TGaugeZone;
begin
  Result := TGaugeZone(inherited Add);
end;

function TGaugeZones.GetItem(AIndex: Integer): TGaugeZone;
begin
  Result := TGaugeZone(inherited GetItem(AIndex));
end;

procedure TGaugeZones.SetItem(AIndex: Integer; AValue: TGaugeZone);
begin
  inherited SetItem(AIndex, AValue);
end;

procedure TGaugeZones.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);
  if GetOwner is TGaugeCtrl then
    TGaugeCtrl(GetOwner).ZonesChanged;
end;

{ TGaugeCtrl }

constructor TGaugeCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TGaugeItems.Create(Self);
  FZones := TGaugeZones.Create(Self);
  FRangeMin := 0;
  FRangeMax := 100;
  FMajorTicks := 5;
  FMinorTicks := 4;
  FArcWidth := 12;
  FStyle := gsNeedle;
  FShowValue := True;
  AngleStart := -135;
  AngleSpan := 270;
  RangeFormat := '0.##';
end;

destructor TGaugeCtrl.Destroy;
begin
  FZones.Free;
  FItems.Free;
  inherited Destroy;
end;

function TGaugeCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TGaugeCtrl.SetItems(AValue: TGaugeItems);
begin
  FItems.Assign(AValue);
end;

procedure TGaugeCtrl.SetZones(AValue: TGaugeZones);
begin
  FZones.Assign(AValue);
end;

function TGaugeCtrl.AddItem(AValue: Double; const ACaption: string;
  AColor: TColor): TGaugeItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

function TGaugeCtrl.AddZone(AFrom, ATo: Double; AColor: TColor): TGaugeZone;
begin
  Result := FZones.Add;
  Result.FromValue := AFrom;
  Result.ToValue := ATo;
  Result.Color := AColor;
end;

procedure TGaugeCtrl.ClearZones;
begin
  FZones.Clear;
end;

procedure TGaugeCtrl.ZonesChanged;
begin
  if csDestroying in ComponentState then Exit;
  Redraw;
end;

procedure TGaugeCtrl.SetRangeMin(const AValue: Double);
begin
  FRangeMin := AValue;
  Redraw;
end;

procedure TGaugeCtrl.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  Redraw;
end;

procedure TGaugeCtrl.SetMajorTicks(AValue: Integer);
begin
  FMajorTicks := EnsureRange(AValue, 1, 50);
  Redraw;
end;

procedure TGaugeCtrl.SetMinorTicks(AValue: Integer);
begin
  FMinorTicks := EnsureRange(AValue, 0, 20);
  Redraw;
end;

procedure TGaugeCtrl.SetArcWidth(AValue: Integer);
begin
  FArcWidth := EnsureRange(AValue, 3, 40);
  Redraw;
end;

procedure TGaugeCtrl.SetStyle(AValue: TGaugeStyle);
begin
  FStyle := AValue;
  Redraw;
end;

procedure TGaugeCtrl.SetShowValue(AValue: Boolean);
begin
  FShowValue := AValue;
  Invalidate;
end;

{ ---- geometrie ---- }

function TGaugeCtrl.Fraction(const AValue: Double): Double;
begin
  if FRangeMax <= FRangeMin then Exit(0);
  Result := EnsureRange((AValue - FRangeMin) / (FRangeMax - FRangeMin), 0, 1);
end;

function TGaugeCtrl.OuterR: Single;
begin
  Result := FR * 0.92;
end;

function TGaugeCtrl.InnerR: Single;
begin
  Result := OuterR - FR * FArcWidth / 100;
end;

function TGaugeCtrl.TipX(AIndex: Integer; ARadius: Single): Single;
begin
  Result := PolarX(ScreenAngle(Fraction(FItems[AIndex].Value) * AngleSpan), ARadius);
end;

function TGaugeCtrl.TipY(AIndex: Integer; ARadius: Single): Single;
begin
  Result := PolarY(ScreenAngle(Fraction(FItems[AIndex].Value) * AngleSpan), ARadius);
end;

procedure TGaugeCtrl.Band(ARenderer: TChartRenderer; AR0, AR1, AD0, AD1: Double; AColor: TColor;
  AAlpha: Integer);
var
  N, I: Integer;
  P: TArray<TPointF>;
  D: Double;
begin
  N := Max(2, Ceil(Abs(AD1 - AD0) / 3));
  SetLength(P, 2 * (N + 1));
  for I := 0 to N do
  begin
    D := ScreenAngle(AD0 + (AD1 - AD0) * I / N);
    P[I] := PointF(PolarX(D, AR1), PolarY(D, AR1));
    P[2 * N + 1 - I] := PointF(PolarX(D, AR0), PolarY(D, AR0));
  end;
  ARenderer.Polygon(P, ChartFill(AColor, AAlpha), NoStroke);
end;

{ ---- dessin ---- }

procedure TGaugeCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, J, M, TH, W: Integer;
  Z: TGaugeZone;
  D0, D1, SA, RL, MajLen, MinLen: Double;
  Txt: string;
  Tick: TChartStroke;
begin
  inherited PaintStatic(ARenderer);
  if FStyle = gsArc then
    Band(ARenderer, InnerR, OuterR, 0, AngleSpan, ColorGrid, 255)
  else if FZones.Count = 0 then
    Band(ARenderer, InnerR, OuterR, 0, AngleSpan, ColorGrid, 255)
  else
    for I := 0 to FZones.Count - 1 do
    begin
      Z := FZones[I];
      D0 := Fraction(Min(Z.FromValue, Z.ToValue)) * AngleSpan;
      D1 := Fraction(Max(Z.FromValue, Z.ToValue)) * AngleSpan;
      if D1 > D0 then Band(ARenderer, InnerR, OuterR, D0, D1, Z.Color, 255);
    end;
  if not ShowTicks then Exit;
  TH := ARenderer.TextHeight('0', Font);
  MajLen := FR * 0.08;
  MinLen := FR * 0.04;
  Tick := ChartStroke(ColorBorder, 1.5);
  for I := 0 to FMajorTicks do
  begin
    SA := ScreenAngle(I / FMajorTicks * AngleSpan);
    ARenderer.Line(PolarX(SA, InnerR - 2), PolarY(SA, InnerR - 2),
      PolarX(SA, InnerR - 2 - MajLen), PolarY(SA, InnerR - 2 - MajLen), Tick);
    Txt := FormatValue(FRangeMin + (FRangeMax - FRangeMin) * I / FMajorTicks);
    W := ARenderer.TextWidth(Txt, Font);
    RL := InnerR - 2 - MajLen - 4 - Max(W, TH) / 2;
    ARenderer.Text(PolarX(SA, RL) - W / 2, PolarY(SA, RL) - TH / 2, Txt, Font, Font.Color);
    if (I < FMajorTicks) and (FMinorTicks > 0) then
      for J := 1 to FMinorTicks do
      begin
        M := I * (FMinorTicks + 1) + J;
        SA := ScreenAngle(M / (FMajorTicks * (FMinorTicks + 1)) * AngleSpan);
        ARenderer.Line(PolarX(SA, InnerR - 2), PolarY(SA, InnerR - 2),
          PolarX(SA, InnerR - 2 - MinLen), PolarY(SA, InnerR - 2 - MinLen),
          ChartStroke(ColorBorder, 1));
      end;
  end;
end;

procedure TGaugeCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  I, K, TH, ShowIdx: Integer;
  SA, HubR: Double;
  P: array[0..2] of TPointF;
  Txt: string;
  Hov: Boolean;
begin
  ShowIdx := -1;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    if ShowIdx < 0 then ShowIdx := I;
    Hov := (I = FHoverIdx) or (I = FSelIdx);
    if FStyle = gsArc then
    begin
      Band(ARenderer, InnerR, OuterR, 0, Fraction(FItems[I].Value) * AngleSpan, FItems[I].Color, 255);
      if Hov then
        Band(ARenderer, OuterR, OuterR + 3, 0, Fraction(FItems[I].Value) * AngleSpan, ColorSelection, 255);
    end
    else
    begin
      SA := ScreenAngle(Fraction(FItems[I].Value) * AngleSpan);
      P[0] := PointF(PolarX(SA, OuterR - 2), PolarY(SA, OuterR - 2));
      P[1] := PointF(PolarX(SA + 90, 4), PolarY(SA + 90, 4));
      P[2] := PointF(PolarX(SA - 90, 4), PolarY(SA - 90, 4));
      ARenderer.Polygon(P, ChartFill(FItems[I].Color), ChartStroke(ChartBlend(FItems[I].Color, clBlack, 0.4), 1));
      if Hov then
        ARenderer.Ellipse(P[0].X, P[0].Y, 5, 5, NoFill, ChartStroke(ColorSelection, 2.5));
    end;
  end;
  if FStyle = gsNeedle then
  begin
    HubR := Max(FR * 0.06, 5);
    ARenderer.Ellipse(FCx, FCy, HubR, HubR, ChartFill(ColorBorder), ChartStroke(ColorGrid, 1));
  end;
  if FShowValue and (ShowIdx >= 0) then
  begin
    if (FHoverIdx >= 0) and (FHoverIdx < FItems.Count) then K := FHoverIdx else K := ShowIdx;
    Txt := FormatValue(FItems[K].Value);
    TH := ARenderer.TextHeight(Txt, TitleFont);
    if FStyle = gsNeedle then
      ARenderer.Text(FCx - ARenderer.TextWidth(Txt, TitleFont) / 2, FCy + FR * 0.45 - TH / 2, Txt,
        TitleFont, TitleFont.Color)
    else
      ARenderer.Text(FCx - ARenderer.TextWidth(Txt, TitleFont) / 2, FCy - TH / 2, Txt, TitleFont, TitleFont.Color);
  end;
end;

{ ---- survol ---- }

function TGaugeCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  RR, TX, TY, DX, DY, L2, T, PX, PY: Double;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for I := FItems.Count - 1 downto 0 do
  begin
    if not FItems[I].Visible then Continue;
    if FStyle = gsArc then
    begin
      RR := RadiusAt(AX, AY);
      if (RR >= InnerR) and (RR <= OuterR) and
         (DataAngleAt(AX, AY) <= Fraction(FItems[I].Value) * AngleSpan) then
      begin
        AIdx := I;
        ASub := 0;
        Result := True;
        Exit;
      end;
    end
    else
    begin
      TX := TipX(I, OuterR - 2);
      TY := TipY(I, OuterR - 2);
      DX := TX - FCx;
      DY := TY - FCy;
      L2 := DX * DX + DY * DY;
      if L2 < 1 then Continue;
      T := EnsureRange(((AX - FCx) * DX + (AY - FCy) * DY) / L2, 0, 1);
      PX := FCx + T * DX;
      PY := FCy + T * DY;
      if Sqr(AX - PX) + Sqr(AY - PY) <= 49 then
      begin
        AIdx := I;
        ASub := 0;
        Result := True;
        Exit;
      end;
    end;
  end;
end;

function TGaugeCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(FItems[AIdx].Value);
end;

function TGaugeCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
var
  D: Double;
begin
  D := DataAngleAt(AX, AY);
  AA := FRangeMin + (FRangeMax - FRangeMin) * Min(D / Max(AngleSpan, 0.0001), 1);
  AB := RadiusAt(AX, AY) / Max(FR, 1);
  Result := (AB <= 1) and (D <= AngleSpan);
end;

end.
