{******************************************************************************
 * Dergen.Chart.Polar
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
unit Dergen.Chart.Polar;

{ TPolarCtrl - graphique polaire (Delphi 10.2) base sur Dergen.Chart.Base
  Items : series TPolarSeries (liste de points Angle en degres / Radius)
  Par defaut : angle 0 a droite (AngleStart = 90), sens anti-horaire }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TPolarPoint = record
    Angle, Radius: Double;
  end;

  TPolarFunc = reference to function(AAngleDeg: Double): Double;

  TPolarSeries = class(TChartItem)
  private
    FPoints: TList<TPolarPoint>;
    FLineWidth, FPointSize, FFillOpacity: Integer;
    FBools: array[0..5] of Boolean;
    FPointShape: TChartMarkerShape;
    function GetPoint(AIndex: Integer): TPolarPoint;
    procedure SetLineWidth(AValue: Integer);
    procedure SetPointSize(AValue: Integer);
    procedure SetFillOpacity(AValue: Integer);
    procedure SetPointShape(AValue: TChartMarkerShape);
    function GetBool(AIndex: Integer): Boolean;
    procedure SetBool(AIndex: Integer; AValue: Boolean);
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    function AddData(AAngleDeg, ARadius: Double): Integer;
    procedure ClearData; override;
    function DataCount: Integer; override;
    procedure Plot(const AF: TPolarFunc; AStartDeg, AEndDeg: Double; ASteps: Integer = 360);
    property Data[I: Integer]: TPolarPoint read GetPoint;
  published
    property LineWidth: Integer read FLineWidth write SetLineWidth default 2;
    property ShowLine: Boolean index 0 read GetBool write SetBool default True;
    property ShowPoints: Boolean index 1 read GetBool write SetBool default True;
    property Dashed: Boolean index 2 read GetBool write SetBool default False;
    property Closed: Boolean index 3 read GetBool write SetBool default False;
    property Fill: Boolean index 4 read GetBool write SetBool default False;
    property Smooth: Boolean index 5 read GetBool write SetBool default False;
    property FillOpacity: Integer read FFillOpacity write SetFillOpacity default 30;
    property PointSize: Integer read FPointSize write SetPointSize default 6;
    property PointShape: TChartMarkerShape read FPointShape write SetPointShape default msCircle;
  end;

  TPolarItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TPolarSeries;
    procedure SetItem(AIndex: Integer; AValue: TPolarSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TPolarSeries;
    property Items[Index: Integer]: TPolarSeries read GetItem write SetItem; default;
  end;

  TPolarCtrl = class(TRadialChart)
  private
    FItems: TPolarItems;
    procedure SetItems(AValue: TPolarItems);
    procedure DrawSeries(ARenderer: TChartRenderer; AStep: TPolarSeries);
    function PointText(AStep: TPolarSeries; APIdx: Integer): string;
  protected
    function ItemsCollection: TCollection; override;
    function DataMaxRadius: Double; override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TPolarSeries;
  published
    property Items: TPolarItems read FItems write SetItems;
  end;


implementation



procedure CatmullRom(const ASrc: TArray<TPointF>; AClosed: Boolean;
  out ADst: TArray<TPointF>);
const
  Sub = 8;
var
  N, Segs, I, K, D: Integer;
  P0, P1, P2, P3: TPointF;
  T, T2, T3: Single;

  function At(AIdx: Integer): TPointF;
  begin
    if AClosed then
      Result := ASrc[((AIdx mod N) + N) mod N]
    else
      Result := ASrc[EnsureRange(AIdx, 0, N - 1)];
  end;

begin
  N := Length(ASrc);
  if N < 3 then
  begin
    ADst := Copy(ASrc, 0, N);
    Exit;
  end;
  if AClosed then Segs := N else Segs := N - 1;
  SetLength(ADst, Segs * Sub + Ord(not AClosed));
  D := 0;
  for I := 0 to Segs - 1 do
  begin
    P0 := At(I - 1); P1 := At(I); P2 := At(I + 1); P3 := At(I + 2);
    for K := 0 to Sub - 1 do
    begin
      T := K / Sub; T2 := T * T; T3 := T2 * T;
      ADst[D].X := 0.5 * (2 * P1.X + (-P0.X + P2.X) * T +
        (2 * P0.X - 5 * P1.X + 4 * P2.X - P3.X) * T2 +
        (-P0.X + 3 * P1.X - 3 * P2.X + P3.X) * T3);
      ADst[D].Y := 0.5 * (2 * P1.Y + (-P0.Y + P2.Y) * T +
        (2 * P0.Y - 5 * P1.Y + 4 * P2.Y - P3.Y) * T2 +
        (-P0.Y + 3 * P1.Y - 3 * P2.Y + P3.Y) * T3);
      Inc(D);
    end;
  end;
  if not AClosed then ADst[D] := ASrc[N - 1];
end;

{ TPolarSeries }

constructor TPolarSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FPoints := TList<TPolarPoint>.Create;
  FColor := ChartItemColor(Self);
  FCaption := 'Series ' + IntToStr(Index + 1);
  FLineWidth := 2;
  FPointSize := 6;
  FFillOpacity := 30;
  FBools[0] := True;
  FBools[1] := True;
end;

destructor TPolarSeries.Destroy;
begin
  FPoints.Free;
  inherited Destroy;
end;

procedure TPolarSeries.Assign(ASource: TPersistent);
var
  S: TPolarSeries;
begin
  if ASource is TPolarSeries then
  begin
    S := TPolarSeries(ASource);
    FLineWidth := S.FLineWidth;
    FPointSize := S.FPointSize;
    FFillOpacity := S.FFillOpacity;
    FPointShape := S.FPointShape;
    FBools := S.FBools;
    FPoints.Clear;
    FPoints.AddRange(S.FPoints);
  end;
  inherited Assign(ASource);
end;

function TPolarSeries.DataCount: Integer;
begin
  Result := FPoints.Count;
end;

function TPolarSeries.GetPoint(AIndex: Integer): TPolarPoint;
begin
  Result := FPoints[AIndex];
end;

function TPolarSeries.AddData(AAngleDeg, ARadius: Double): Integer;
var
  P: TPolarPoint;
begin
  P.Angle := AAngleDeg;
  P.Radius := ARadius;
  Result := FPoints.Add(P);
  Changed(False);
end;

procedure TPolarSeries.ClearData;
begin
  FPoints.Clear;
  Changed(False);
end;

procedure TPolarSeries.Plot(const AF: TPolarFunc; AStartDeg, AEndDeg: Double; ASteps: Integer);
var
  I: Integer;
  P: TPolarPoint;
begin
  FPoints.Clear;
  if ASteps < 1 then ASteps := 1;
  for I := 0 to ASteps do
  begin
    P.Angle := AStartDeg + (AEndDeg - AStartDeg) * I / ASteps;
    P.Radius := AF(P.Angle);
    FPoints.Add(P);
  end;
  Changed(False);
end;

procedure TPolarSeries.SetLineWidth(AValue: Integer);
begin
  FLineWidth := EnsureRange(AValue, 1, 12);
  Changed(False);
end;

procedure TPolarSeries.SetPointSize(AValue: Integer);
begin
  FPointSize := EnsureRange(AValue, 2, 40);
  Changed(False);
end;

procedure TPolarSeries.SetFillOpacity(AValue: Integer);
begin
  FFillOpacity := EnsureRange(AValue, 0, 100);
  Changed(False);
end;

procedure TPolarSeries.SetPointShape(AValue: TChartMarkerShape);
begin
  FPointShape := AValue;
  Changed(False);
end;

function TPolarSeries.GetBool(AIndex: Integer): Boolean;
begin
  Result := FBools[AIndex];
end;

procedure TPolarSeries.SetBool(AIndex: Integer; AValue: Boolean);
begin
  FBools[AIndex] := AValue;
  Changed(False);
end;

{ TPolarItems }

constructor TPolarItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TPolarSeries);
end;

function TPolarItems.Add: TPolarSeries;
begin
  Result := TPolarSeries(inherited Add);
end;

function TPolarItems.GetItem(AIndex: Integer): TPolarSeries;
begin
  Result := TPolarSeries(inherited GetItem(AIndex));
end;

procedure TPolarItems.SetItem(AIndex: Integer; AValue: TPolarSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TPolarCtrl }

constructor TPolarCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TPolarItems.Create(Self);
  ShowLegend := True;
  ShowItemLabels := False;
  AngleStart := 90;
  AngleDirection := cdCounterClockwise;
end;

destructor TPolarCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TPolarCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TPolarCtrl.SetItems(AValue: TPolarItems);
begin
  FItems.Assign(AValue);
end;

function TPolarCtrl.AddItem(const ACaption: string; AColor: TColor): TPolarSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

function TPolarCtrl.DataMaxRadius: Double;
var
  I, J: Integer;
begin
  Result := -1;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
      for J := 0 to FItems[I].DataCount - 1 do
        if FItems[I].Data[J].Radius > Result then
          Result := FItems[I].Data[J].Radius;
end;

function TPolarCtrl.PointText(AStep: TPolarSeries; APIdx: Integer): string;
var
  P: TPolarPoint;
  A: string;
begin
  P := AStep.Data[APIdx];
  if AngleLabels = alRadians then
    A := FormatFloat('0.###', DegToRad(P.Angle)) + ' rad'
  else
    A := FormatFloat('0.##', P.Angle) + #176;
  Result := Format('%s  -  %s ; r = %s', [AStep.DisplayName, A, FormatFloat('0.###', P.Radius)]);
end;

function TPolarCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  if (ASub >= 0) and (ASub < FItems[AIdx].DataCount) then
    Result := PointText(FItems[AIdx], ASub)
  else
    Result := FItems[AIdx].DisplayName;
end;

function TPolarCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, J: Integer;
  S: TPolarSeries;
  PX, PY, Hit, D, Best: Single;
begin
  Result := False;
  AIdx := -1;
  ASub := -1;
  Best := MaxSingle;
  Prepare;
  for I := FItems.Count - 1 downto 0 do
  begin
    S := FItems[I];
    if not S.Visible then Continue;
    Hit := Max(S.PointSize / 2 + 4, 7);
    for J := 0 to S.DataCount - 1 do
    begin
      DataToPoint(S.Data[J].Angle, S.Data[J].Radius, PX, PY);
      D := Sqr(AX - PX) + Sqr(AY - PY);
      if (D <= Sqr(Hit)) and (D < Best) then
      begin
        Best := D;
        AIdx := I;
        ASub := J;
        Result := True;
      end;
    end;
  end;
end;

procedure TPolarCtrl.DrawSeries(ARenderer: TChartRenderer; AStep: TPolarSeries);
var
  Pts, Line: TArray<TPointF>;
  I, N: Integer;
  St: TChartStroke;
  Dash: TChartDash;
begin
  N := AStep.DataCount;
  if (N = 0) or not AStep.Visible then Exit;
  SetLength(Pts, N);
  for I := 0 to N - 1 do
    DataToPoint(AStep.Data[I].Angle, AStep.Data[I].Radius, Pts[I].X, Pts[I].Y);
  if AStep.Smooth and (N >= 3) then
    CatmullRom(Pts, AStep.Closed, Line)
  else
    Line := Pts;
  if AStep.Fill and (N >= 3) then
    ARenderer.Polygon(Line, ChartFill(AStep.Color, Round(255 * AStep.FillOpacity / 100)), NoStroke);
  if AStep.ShowLine and (N >= 2) then
  begin
    if AStep.Dashed then Dash := cdDash else Dash := cdSolid;
    St := ChartStroke(AStep.Color, AStep.LineWidth, 255, Dash);
    if AStep.Closed and (N >= 3) then
      ARenderer.Polygon(Line, NoFill, St)
    else
      ARenderer.Polyline(Line, St);
  end;
  if AStep.ShowPoints then
    for I := 0 to N - 1 do
      ARenderer.Marker(AStep.PointShape, Pts[I].X, Pts[I].Y, AStep.PointSize, AStep.Color, ColorBackCenter);
end;

procedure TPolarCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  I, TH: Integer;
  X, Y, H: Single;
  Pts: TArray<TPointF>;
  Rd, SD: Double;
  S: TPolarSeries;

  procedure Ring(AIdx, ASub: Integer; AColor: TColor; AWidth: Single);
  begin
    if (AIdx < 0) or (AIdx >= FItems.Count) then Exit;
    if (ASub < 0) or (ASub >= FItems[AIdx].DataCount) then Exit;
    DataToPoint(FItems[AIdx].Data[ASub].Angle, FItems[AIdx].Data[ASub].Radius, X, Y);
    H := FItems[AIdx].PointSize / 2 + 4;
    ARenderer.Ellipse(X, Y, H, H, NoFill, ChartStroke(AColor, AWidth));
  end;

begin
  for I := 0 to FItems.Count - 1 do
    DrawSeries(ARenderer, FItems[I]);
  if (csDesigning in ComponentState) and (FItems.Count = 0) then
  begin
    SetLength(Pts, 73);
    for I := 0 to 72 do
    begin
      Rd := FR * 0.45 * (1 + Cos(DegToRad(I * 5)));
      SD := AngleStart + DirSign * I * 5;
      Pts[I] := PointF(PolarX(SD, Rd), PolarY(SD, Rd));
    end;
    ARenderer.Polygon(Pts, ChartFill(PaletteColor(0), 60), ChartStroke(PaletteColor(0), 2));
  end;
  Ring(FSelIdx, FSelSub, ColorSelection, 2);
  if (FHoverIdx <> FSelIdx) or (FHoverSub <> FSelSub) then
    if (FHoverIdx >= 0) and (FHoverIdx < FItems.Count) then
      Ring(FHoverIdx, FHoverSub, FItems[FHoverIdx].Color, 2);

  if ShowItemLabels then
  begin
    TH := ARenderer.TextHeight('0', Font);
    for I := 0 to FItems.Count - 1 do
    begin
      S := FItems[I];
      if (not S.Visible) or (S.DataCount = 0) then Continue;
      DataToPoint(S.Data[S.DataCount - 1].Angle, S.Data[S.DataCount - 1].Radius, X, Y);
      ARenderer.LabelText(X + 6, Y - TH / 2, S.Caption, Font, S.Color);
    end;
  end;
end;

end.
