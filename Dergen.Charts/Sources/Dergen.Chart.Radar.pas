{******************************************************************************
 * Dergen.Chart.Radar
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
unit Dergen.Chart.Radar;

{ TRadarCtrl - radar anime (Delphi 10.2) base sur Dergen.Chart.Base
  Items : cibles TRadarItem (Angle en degres, Radius dans l'unite de RangeMax)
  AngleStart/AngleDirection definissent ou se trouve l'angle 0 et le sens de rotation }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TRadarBlipMode = (bmFade, bmAlways);

  TRadarItem = class(TChartItem)
  private
    FAngle, FRadius: Double;
    FSize: Integer;
    FShape: TChartMarkerShape;
    FLastSeen: UInt64;
    FSeen: Boolean;
    procedure SetAngle(const AValue: Double);
    procedure SetRadius(const AValue: Double);
    procedure SetSize(AValue: Integer);
    procedure SetShape(AValue: TChartMarkerShape);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property Angle: Double read FAngle write SetAngle;
    property Radius: Double read FRadius write SetRadius;
    property Size: Integer read FSize write SetSize default 8;
    property Shape: TChartMarkerShape read FShape write SetShape default msCircle;
  end;

  TRadarItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TRadarItem;
    procedure SetItem(AIndex: Integer; AValue: TRadarItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TRadarItem;
    property Items[Index: Integer]: TRadarItem read GetItem write SetItem; default;
  end;

  TRadarItemEvent = procedure(ASender: TObject; AItem: TRadarItem) of object;

  TRadarCtrl = class(TRadialChart)
  private
    FItems: TRadarItems;
    FInts: array[0..5] of Integer;
    FFlags: array[0..2] of Boolean;
    FSweepSpeed, FSweepAngle: Double;
    FSweepDir: TChartDirection;
    FBlipMode: TRadarBlipMode;
    FActive: Boolean;
    FColorSweep: TColor;
    FLastTick: UInt64;
    FOnItemDetected: TRadarItemEvent;
    FOnSweepComplete: TNotifyEvent;
    function GetRInt(AIndex: Integer): Integer;
    procedure SetRInt(AIndex, AValue: Integer);
    function GetRFlag(AIndex: Integer): Boolean;
    procedure SetRFlag(AIndex: Integer; AValue: Boolean);
    procedure SetSweepSpeed(const AValue: Double);
    procedure SetSweepAngle(const AValue: Double);
    procedure SetSweepDir(AValue: TChartDirection);
    procedure SetBlipMode(AValue: TRadarBlipMode);
    procedure SetActive(AValue: Boolean);
    procedure SetColorSweep(AValue: TColor);
    procedure SetItems(AValue: TRadarItems);
    procedure UpdateTimer;
    function BlipAlpha(AT: TRadarItem): Double;
    procedure Step;
    procedure WMTimer(var AMsg: TWMTimer); message WM_TIMER;
  protected
    function ItemsCollection: TCollection; override;
    function DataMaxRadius: Double; override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AAngle, ARadius: Double; const ACaption: string = '';
      AColor: TColor = clNone): TRadarItem;
    property SweepAngle: Double read FSweepAngle write SetSweepAngle;
  published
    property Items: TRadarItems read FItems write SetItems;
    property Active: Boolean read FActive write SetActive default True;
    property SweepSpeed: Double read FSweepSpeed write SetSweepSpeed;
    property SweepDirection: TChartDirection read FSweepDir write SetSweepDir default cdClockwise;
    property SweepWidth: Integer index 0 read GetRInt write SetRInt default 2;
    property ShowSweepLine: Boolean index 0 read GetRFlag write SetRFlag default True;
    property TrailAngle: Integer index 1 read GetRInt write SetRInt default 70;
    property TrailOpacity: Integer index 2 read GetRInt write SetRInt default 60;
    property FrameInterval: Integer index 5 read GetRInt write SetRInt default 33;
    property BlipMode: TRadarBlipMode read FBlipMode write SetBlipMode default bmFade;
    property FadeTime: Integer index 3 read GetRInt write SetRInt default 3000;
    property ShowGlow: Boolean index 1 read GetRFlag write SetRFlag default True;
    property ShowCenterMarker: Boolean index 2 read GetRFlag write SetRFlag default True;
    property CenterMarkerSize: Integer index 4 read GetRInt write SetRInt default 4;
    property ColorSweep: TColor read FColorSweep write SetColorSweep;
    property OnItemDetected: TRadarItemEvent read FOnItemDetected write FOnItemDetected;
    property OnSweepComplete: TNotifyEvent read FOnSweepComplete write FOnSweepComplete;
  end;


implementation


const
  TimerID = 1;

{ TRadarItem }

constructor TRadarItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := clYellow;
  FSize := 8;
  FShape := msCircle;
end;

procedure TRadarItem.Assign(ASource: TPersistent);
begin
  if ASource is TRadarItem then
  begin
    FAngle := TRadarItem(ASource).FAngle;
    FRadius := TRadarItem(ASource).FRadius;
    FSize := TRadarItem(ASource).FSize;
    FShape := TRadarItem(ASource).FShape;
  end;
  inherited Assign(ASource);
end;

procedure TRadarItem.SetAngle(const AValue: Double);
begin
  FAngle := Wrap360(AValue);
  Changed(False);
end;

procedure TRadarItem.SetRadius(const AValue: Double);
begin
  FRadius := Max(AValue, 0);
  Changed(False);
end;

procedure TRadarItem.SetSize(AValue: Integer);
begin
  FSize := EnsureRange(AValue, 2, 64);
  Changed(False);
end;

procedure TRadarItem.SetShape(AValue: TChartMarkerShape);
begin
  FShape := AValue;
  Changed(False);
end;

{ TRadarItems }

constructor TRadarItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TRadarItem);
end;

function TRadarItems.Add: TRadarItem;
begin
  Result := TRadarItem(inherited Add);
end;

function TRadarItems.GetItem(AIndex: Integer): TRadarItem;
begin
  Result := TRadarItem(inherited GetItem(AIndex));
end;

procedure TRadarItems.SetItem(AIndex: Integer; AValue: TRadarItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TRadarCtrl }

constructor TRadarCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TRadarItems.Create(Self);
  Width := 260;
  Height := 260;
  Color := clBlack;
  Font.Color := $0060E060;
  TitleFont.Color := Font.Color;
  ColorBackCenter := $00143014;
  ColorBackEdge := $00061006;
  ColorGrid := $0000A800;
  ColorBorder := $0000C000;
  ColorSelection := $0000FFFF;
  BorderWidth := 2;
  AutoRange := False;
  RangeMax := 100;
  RangeUnit := 'm';
  RingCount := 4;
  RingLabelAngle := 0;
  AngleLabels := alCompass;
  FInts[0] := 2;      // SweepWidth
  FInts[1] := 70;     // TrailAngle
  FInts[2] := 60;     // TrailOpacity
  FInts[3] := 3000;   // FadeTime
  FInts[4] := 4;      // CenterMarkerSize
  FInts[5] := 33;     // FrameInterval
  FFlags[0] := True;  // ShowSweepLine
  FFlags[1] := True;  // ShowGlow
  FFlags[2] := True;  // ShowCenterMarker
  FColorSweep := $0040FF40;
  FSweepSpeed := 90;
  FSweepDir := cdClockwise;
  FBlipMode := bmFade;
  FActive := True;
  FLastTick := GetTickCount64;
end;

destructor TRadarCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TRadarCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TRadarCtrl.CreateWnd;
begin
  inherited CreateWnd;
  UpdateTimer;
end;

procedure TRadarCtrl.DestroyWnd;
begin
  KillTimer(Handle, TimerID);
  inherited DestroyWnd;
end;

procedure TRadarCtrl.UpdateTimer;
begin
  if not HandleAllocated then Exit;
  KillTimer(Handle, TimerID);
  if FActive then
  begin
    FLastTick := GetTickCount64;
    SetTimer(Handle, TimerID, FInts[5], nil);
  end;
end;

procedure TRadarCtrl.WMTimer(var AMsg: TWMTimer);
begin
  if AMsg.TimerID = TimerID then
    Step
  else
    inherited;
end;

function TRadarCtrl.GetRInt(AIndex: Integer): Integer;
begin
  Result := FInts[AIndex];
end;

procedure TRadarCtrl.SetRInt(AIndex, AValue: Integer);
begin
  case AIndex of
    0: AValue := EnsureRange(AValue, 1, 10);
    1: AValue := EnsureRange(AValue, 0, 360);
    2: AValue := EnsureRange(AValue, 0, 100);
    3: AValue := EnsureRange(AValue, 0, 600000);
    4: AValue := EnsureRange(AValue, 0, 30);
    5: AValue := EnsureRange(AValue, 10, 1000);
  end;
  if FInts[AIndex] = AValue then Exit;
  FInts[AIndex] := AValue;
  if AIndex = 5 then UpdateTimer;
  Invalidate;
end;

function TRadarCtrl.GetRFlag(AIndex: Integer): Boolean;
begin
  Result := FFlags[AIndex];
end;

procedure TRadarCtrl.SetRFlag(AIndex: Integer; AValue: Boolean);
begin
  if FFlags[AIndex] = AValue then Exit;
  FFlags[AIndex] := AValue;
  Invalidate;
end;

procedure TRadarCtrl.SetSweepSpeed(const AValue: Double);
begin
  FSweepSpeed := Max(AValue, 0);
end;

procedure TRadarCtrl.SetSweepAngle(const AValue: Double);
begin
  FSweepAngle := Wrap360(AValue);
  Invalidate;
end;

procedure TRadarCtrl.SetSweepDir(AValue: TChartDirection);
begin
  FSweepDir := AValue;
  Invalidate;
end;

procedure TRadarCtrl.SetBlipMode(AValue: TRadarBlipMode);
begin
  FBlipMode := AValue;
  Invalidate;
end;

procedure TRadarCtrl.SetActive(AValue: Boolean);
begin
  if FActive = AValue then Exit;
  FActive := AValue;
  UpdateTimer;
end;

procedure TRadarCtrl.SetColorSweep(AValue: TColor);
begin
  FColorSweep := AValue;
  Invalidate;
end;

procedure TRadarCtrl.SetItems(AValue: TRadarItems);
begin
  FItems.Assign(AValue);
end;

function TRadarCtrl.AddItem(AAngle, ARadius: Double; const ACaption: string;
  AColor: TColor): TRadarItem;
begin
  Result := FItems.Add;
  Result.Angle := AAngle;
  Result.Radius := ARadius;
  Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

function TRadarCtrl.DataMaxRadius: Double;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible and (FItems[I].Radius > Result) then
      Result := FItems[I].Radius;
end;

function TRadarCtrl.BlipAlpha(AT: TRadarItem): Double;
var
  Age: Double;
begin
  Result := 0;
  if (not AT.Visible) or (AT.Radius > FEffMax) or (AT.Radius < FEffMin) then Exit;
  if FBlipMode = bmAlways then
    Result := 1
  else if AT.FSeen and (FInts[3] > 0) then
  begin
    Age := GetTickCount64 - AT.FLastSeen;
    if Age < FInts[3] then
      Result := 1 - Age / FInts[3];
  end;
end;

function TRadarCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  PX, PY, Hit: Single;
  T: TRadarItem;
begin
  Result := False;
  AIdx := -1;
  ASub := -1;
  Prepare;
  for I := FItems.Count - 1 downto 0 do
  begin
    T := FItems[I];
    if BlipAlpha(T) <= 0 then Continue;
    DataToPoint(T.Angle, T.Radius, PX, PY);
    Hit := Max(T.Size / 2 + 3, 6);
    if Sqr(AX - PX) + Sqr(AY - PY) <= Sqr(Hit) then
    begin
      AIdx := I;
      Exit(True);
    end;
  end;
end;

function TRadarCtrl.HoverText(AIdx, ASub: Integer): string;
var
  T: TRadarItem;
begin
  T := FItems[AIdx];
  Result := Format('%s  -  %s%s ; r = %s%s', [T.DisplayName,
    FormatFloat('0.##', T.Angle), #176, FormatFloat('0.###', T.Radius), RangeUnit]);
end;

procedure TRadarCtrl.Step;
var
  Now_: UInt64;
  Delta, Prev, Nxt, TA, D: Double;
  I: Integer;
  T: TRadarItem;
  CW, Wrapped: Boolean;
begin
  Now_ := GetTickCount64;
  Delta := (Now_ - FLastTick) / 1000;
  FLastTick := Now_;
  if Delta > 0.25 then Delta := 0.25;
  Delta := FSweepSpeed * Delta;
  CW := FSweepDir = cdClockwise;
  Prev := FSweepAngle;
  if CW then Nxt := Prev + Delta else Nxt := Prev - Delta;
  for I := 0 to FItems.Count - 1 do
  begin
    T := FItems[I];
    if T.Visible and (T.Radius <= FEffMax) and (T.Radius >= FEffMin) then
    begin
      TA := Wrap360(AngleStart + DirSign * T.Angle);
      if CW then D := Wrap360(TA - Prev) else D := Wrap360(Prev - TA);
      if ((D > 0) and (D <= Delta)) or (Delta >= 360) then
      begin
        T.FLastSeen := Now_;
        T.FSeen := True;
        if Assigned(FOnItemDetected) then FOnItemDetected(Self, T);
      end;
    end;
  end;
  Wrapped := (Nxt >= 360) or (Nxt < 0);
  FSweepAngle := Wrap360(Nxt);
  if Wrapped and Assigned(FOnSweepComplete) then FOnSweepComplete(Self);
  Invalidate;
end;

procedure TRadarCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  I, N, A, TH: Integer;
  Ext, St, Al, H, X, Y: Single;
  T: TRadarItem;
begin
  if (FInts[1] > 0) and (FInts[2] > 0) then
  begin
    N := 48;
    A := Max(Round(255 * (1 - Power(1 - FInts[2] / 100, 1 / N))), 1);
    for I := 1 to N do
    begin
      Ext := FInts[1] * I / N;
      if FSweepDir = cdClockwise then
        St := FSweepAngle - Ext - 90
      else
        St := FSweepAngle - 90;
      ARenderer.Pie(FCx, FCy, FR, St, Ext, ChartFill(FColorSweep, A));
    end;
  end;
  if FFlags[0] then
    ARenderer.Line(FCx, FCy, PolarX(FSweepAngle, FR), PolarY(FSweepAngle, FR),
      ChartStroke(FColorSweep, FInts[0]));
  for I := 0 to FItems.Count - 1 do
  begin
    T := FItems[I];
    Al := BlipAlpha(T);
    if Al <= 0 then Continue;
    DataToPoint(T.Angle, T.Radius, X, Y);
    H := T.Size / 2;
    A := Round(255 * Al);
    if FFlags[1] then
      ARenderer.Ellipse(X, Y, T.Size, T.Size, ChartFill(T.Color, Round(A * 0.3)), NoStroke);
    ARenderer.Marker(T.Shape, X, Y, T.Size, T.Color, T.Color, A);
    if (I = FSelIdx) or (I = FHoverIdx) then
    begin
      if I = FSelIdx then A := 255 else A := 150;
      ARenderer.Ellipse(X, Y, H + 4, H + 4, NoFill, ChartStroke(ColorSelection, 1.5, A));
    end;
  end;
  if FFlags[2] and (FInts[4] > 0) then
    ARenderer.Ellipse(FCx, FCy, FInts[4] / 2, FInts[4] / 2, ChartFill(FColorSweep), NoStroke);

  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('0', Font);
    for I := 0 to FItems.Count - 1 do
    begin
      T := FItems[I];
      Al := BlipAlpha(T);
      if (Al <= 0) or (T.Caption = '') then Continue;
      DataToPoint(T.Angle, T.Radius, X, Y);
      ARenderer.LabelText(X + T.Size / 2 + 4, Y - TH / 2, T.Caption, Font,
        Blend(ColorBackCenter, Font.Color, Al));
    end;
  end;
end;

end.
