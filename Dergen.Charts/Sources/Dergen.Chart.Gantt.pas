{******************************************************************************
 * Dergen.Chart.Gantt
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
unit Dergen.Chart.Gantt;

{ TGanttCtrl - diagramme de Gantt (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items : taches (Start, Finish en TDateTime, Progress 0..100, DependsOn = indice de la
          tache predecesseure ou -1, Milestone = jalon affiche en losange)
  Axe des valeurs = temps ; RangeFormat = format de date (FormatDateTime)
  Orientation : coHorizontal par defaut (taches de haut en bas)
  Survol : Idx = tache, Sub = 0 }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.DateUtils,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TGanttItem = class(TChartItem)
  private
    FStart, FFinish: TDateTime;
    FProgress, FDependsOn: Integer;
    FMilestone: Boolean;
    procedure SetStart(const AValue: TDateTime);
    procedure SetFinish(const AValue: TDateTime);
    procedure SetProgress(AValue: Integer);
    procedure SetDependsOn(AValue: Integer);
    procedure SetMilestone(AValue: Boolean);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function IsMilestone: Boolean;
  published
    property Start: TDateTime read FStart write SetStart;
    property Finish: TDateTime read FFinish write SetFinish;
    property Progress: Integer read FProgress write SetProgress default 0;
    property DependsOn: Integer read FDependsOn write SetDependsOn default -1;
    property Milestone: Boolean read FMilestone write SetMilestone default False;
  end;

  TGanttItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TGanttItem;
    procedure SetItem(AIndex: Integer; AValue: TGanttItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TGanttItem;
    property Items[Index: Integer]: TGanttItem read GetItem write SetItem; default;
  end;

  TGanttCtrl = class(TCartesianChart)
  private
    FItems: TGanttItems;
    FBarHeight: Integer;
    FShowToday, FShowProgress, FShowDependencies: Boolean;
    FTodayColor: TColor;
    procedure SetItems(AValue: TGanttItems);
    procedure SetBarHeight(AValue: Integer);
    procedure SetShowToday(AValue: Boolean);
    procedure SetShowProgress(AValue: Boolean);
    procedure SetShowDependencies(AValue: Boolean);
    procedure SetTodayColor(AValue: TColor);
    function BarRect(AIndex: Integer): TRectF;
    function ValueSign: Integer;
    procedure DrawDependency(ARenderer: TChartRenderer; AIndex: Integer);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure DataRange(out AMin, AMax: Double); override;
    function IncludeZero: Boolean; override;
    procedure CalcAxis; override;
    function FormatValue(const AValue: Double): string; override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AStart, AFinish: TDateTime; const ACaption: string = '';
      AColor: TColor = clNone): TGanttItem;
  published
    property Items: TGanttItems read FItems write SetItems;
    property BarHeight: Integer read FBarHeight write SetBarHeight default 60;
    property ShowToday: Boolean read FShowToday write SetShowToday default True;
    property ShowProgress: Boolean read FShowProgress write SetShowProgress default True;
    property ShowDependencies: Boolean read FShowDependencies write SetShowDependencies default True;
    property TodayColor: TColor read FTodayColor write SetTodayColor default clRed;
    property Orientation default coHorizontal;
    property RangeFormat;
  end;


implementation


const
  DayRaster: array[0..9] of Integer = (1, 2, 5, 7, 14, 30, 60, 91, 182, 365);

{ TGanttItem }

constructor TGanttItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FStart := Date;
  FFinish := Date + 1;
  FDependsOn := -1;
end;

procedure TGanttItem.Assign(ASource: TPersistent);
begin
  if ASource is TGanttItem then
  begin
    FStart := TGanttItem(ASource).FStart;
    FFinish := TGanttItem(ASource).FFinish;
    FProgress := TGanttItem(ASource).FProgress;
    FDependsOn := TGanttItem(ASource).FDependsOn;
    FMilestone := TGanttItem(ASource).FMilestone;
  end;
  inherited Assign(ASource);
end;

procedure TGanttItem.ClearData;
begin
  FProgress := 0;
  FDependsOn := -1;
  FMilestone := False;
  Changed(False);
end;

function TGanttItem.DataCount: Integer;
begin
  Result := 2;
end;

function TGanttItem.IsMilestone: Boolean;
begin
  Result := FMilestone or (FFinish <= FStart);
end;

procedure TGanttItem.SetStart(const AValue: TDateTime);
begin
  FStart := AValue;
  Changed(False);
end;

procedure TGanttItem.SetFinish(const AValue: TDateTime);
begin
  FFinish := AValue;
  Changed(False);
end;

procedure TGanttItem.SetProgress(AValue: Integer);
begin
  FProgress := EnsureRange(AValue, 0, 100);
  Changed(False);
end;

procedure TGanttItem.SetDependsOn(AValue: Integer);
begin
  FDependsOn := AValue;
  Changed(False);
end;

procedure TGanttItem.SetMilestone(AValue: Boolean);
begin
  FMilestone := AValue;
  Changed(False);
end;

{ TGanttItems }

constructor TGanttItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TGanttItem);
end;

function TGanttItems.Add: TGanttItem;
begin
  Result := TGanttItem(inherited Add);
end;

function TGanttItems.GetItem(AIndex: Integer): TGanttItem;
begin
  Result := TGanttItem(inherited GetItem(AIndex));
end;

procedure TGanttItems.SetItem(AIndex: Integer; AValue: TGanttItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TGanttCtrl }

constructor TGanttCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TGanttItems.Create(Self);
  FBarHeight := 60;
  FShowToday := True;
  FShowProgress := True;
  FShowDependencies := True;
  FTodayColor := clRed;
  Orientation := coHorizontal;
  RangeFormat := 'dd/mm/yy';
  Width := 480;
  Height := 280;
end;

destructor TGanttCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TGanttCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TGanttCtrl.SetItems(AValue: TGanttItems);
begin
  FItems.Assign(AValue);
end;

function TGanttCtrl.AddItem(AStart, AFinish: TDateTime; const ACaption: string;
  AColor: TColor): TGanttItem;
begin
  Result := FItems.Add;
  Result.Start := AStart;
  Result.Finish := AFinish;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TGanttCtrl.SetBarHeight(AValue: Integer);
begin
  FBarHeight := EnsureRange(AValue, 10, 100);
  Redraw;
end;

procedure TGanttCtrl.SetShowToday(AValue: Boolean);
begin
  FShowToday := AValue;
  Redraw;
end;

procedure TGanttCtrl.SetShowProgress(AValue: Boolean);
begin
  FShowProgress := AValue;
  Redraw;
end;

procedure TGanttCtrl.SetShowDependencies(AValue: Boolean);
begin
  FShowDependencies := AValue;
  Redraw;
end;

procedure TGanttCtrl.SetTodayColor(AValue: TColor);
begin
  FTodayColor := AValue;
  Redraw;
end;

procedure TGanttCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ ---- axe du temps ---- }

function TGanttCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TGanttCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
  First: Boolean;
begin
  First := True;
  AMin := Date;
  AMax := Date + 30;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      if First then
      begin
        AMin := FItems[I].Start;
        AMax := Max(FItems[I].Start, FItems[I].Finish);
        First := False;
      end
      else
      begin
        AMin := Min(AMin, FItems[I].Start);
        AMax := Max(AMax, Max(FItems[I].Start, FItems[I].Finish));
      end;
    end;
end;

procedure TGanttCtrl.CalcAxis;
var
  Lo, Hi, Pad: Double;
  I, St: Integer;
  HasMile: Boolean;
begin
  if AutoRange then
  begin
    DataRange(Lo, Hi);
    Lo := Floor(Lo);
    Hi := Ceil(Hi);
    { un jalon a une largeur : marge de part et d'autre pour qu'il ne sorte pas du cadre }
    HasMile := False;
    for I := 0 to FItems.Count - 1 do
      if FItems[I].Visible and FItems[I].IsMilestone then HasMile := True;
    if HasMile then
    begin
      Pad := Max(1, Ceil((Hi - Lo) * 0.07));
      Lo := Lo - Pad;
      Hi := Hi + Pad;
    end;
  end
  else
  begin
    Lo := RangeMin;
    Hi := RangeMax;
  end;
  if Hi - Lo < 1 then Hi := Lo + 1;
  St := DayRaster[High(DayRaster)];
  for I := 0 to High(DayRaster) do
    if (Hi - Lo) / DayRaster[I] <= GridCount * 2 then
    begin
      St := DayRaster[I];
      Break;
    end;
  SetAxis(Lo, Hi, St);
end;

function TGanttCtrl.FormatValue(const AValue: Double): string;
begin
  try
    Result := Trim(FormatDateTime(RangeFormat, AValue) + ' ' + RangeUnit);
  except
    Result := FloatToStr(AValue);
  end;
end;

{ ---- geometrie ---- }

function TGanttCtrl.ValueSign: Integer;
begin
  if ValuePix(FEffMax) >= ValuePix(FEffMin) then Result := 1 else Result := -1;
end;

function TGanttCtrl.BarRect(AIndex: Integer): TRectF;
var
  C, H, S: Single;
begin
  C := CatCenter(AIndex);
  H := CatBand * FBarHeight / 200;
  if FItems[AIndex].IsMilestone then
  begin
    { le jalon ne grandit pas avec la bande : 6 a 18 pixels de demi-diagonale }
    S := EnsureRange(H, 6, 18);
    Result := AxisRect(C - S, C + S, ValuePix(FItems[AIndex].Start) - S, ValuePix(FItems[AIndex].Start) + S);
  end
  else
    Result := AxisRect(C - H, C + H, ValuePix(FItems[AIndex].Start), ValuePix(FItems[AIndex].Finish));
end;

procedure TGanttCtrl.DrawDependency(ARenderer: TChartRenderer; AIndex: Integer);
var
  Pr: Integer;
  VF, VS, VE, Sg: Single;
  CP, CT, CM, VB, Hw: Single;
  A, A1, A2, B, T1, T2: TPointF;
  Col: TColor;
  Pts: array[0..2] of TPointF;
  Dir: Single;
begin
  Pr := FItems[AIndex].DependsOn;
  if (Pr < 0) or (Pr >= FItems.Count) or (Pr = AIndex) or not FItems[Pr].Visible then Exit;
  Sg := ValueSign;
  if FItems[Pr].IsMilestone then VF := ValuePix(FItems[Pr].Start)
  else VF := ValuePix(FItems[Pr].Finish);
  VS := ValuePix(FItems[AIndex].Start);
  VE := VF + Sg * 8;
  CP := CatCenter(Pr);
  CT := CatCenter(AIndex);
  Col := ChartBlend(Font.Color, Color, 0.15);
  A := PointAt(CP, VF);
  A1 := PointAt(CP, VE);
  B := PointAt(CT, VS);
  if Sg * (VS - VE) >= 6 then
  begin
    { assez de place : sortie de la tache precedente, descente, entree dans la suivante }
    A2 := PointAt(CT, VE);
    ARenderer.Polyline([A, A1, A2, B], ChartStroke(Col, 1.2));
    VB := VE;
  end
  else
  begin
    { la suivante commence avant la fin de la precedente : on passe entre les deux lignes, on revient
      en arriere, puis on entre par la gauche de la tache (Z avec deux prolongements) }
    CM := (CP + CT) / 2;
    VB := VS - Sg * 8;
    ARenderer.Polyline([A, A1, PointAt(CM, VE), PointAt(CM, VB), PointAt(CT, VB), B], ChartStroke(Col, 1.2));
  end;
  if VS >= VB then Dir := 1 else Dir := -1;
  Hw := 3;
  T1 := PointAt(CT - Hw, VS - Dir * 6);
  T2 := PointAt(CT + Hw, VS - Dir * 6);
  Pts[0] := B;
  Pts[1] := T1;
  Pts[2] := T2;
  ARenderer.Polygon(Pts, ChartFill(Col), NoStroke);
end;

{ ---- dessin ---- }

procedure TGanttCtrl.PaintData(ARenderer: TChartRenderer);
var
  I, J, Off, TH: Integer;
  B: TRectF;
  Col: TColor;
  P, Q1, Q2: TPointF;
  Txt: string;
  Done: Double;
  PR: TRectF;
  C: Single;
begin
  TH := ARenderer.TextHeight('Ag', Font);
  if FShowToday and (Now >= FEffMin) and (Now <= FEffMax) then
  begin
    Q1 := PointAt(CatStart, ValuePix(Now));
    Q2 := PointAt(CatStart + CatLength, ValuePix(Now));
    ARenderer.Line(Q1.X, Q1.Y, Q2.X, Q2.Y, ChartStroke(FTodayColor, 1.5, 255, cdDash));
  end;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    Col := FItems[I].Color;
    B := BarRect(I);
    C := CatCenter(I);
    if FItems[I].IsMilestone then
    begin
      P := PointAt(C, ValuePix(FItems[I].Start));
      ARenderer.Marker(msDiamond, P.X, P.Y, Max(B.Width, B.Height), Col, ChartBlend(Col, clBlack, 0.3));
      Continue;
    end;
    if FShowProgress then
    begin
      FillBar(ARenderer, B.Left, B.Top, B.Width, B.Height, ChartBlend(Col, clWhite, 0.6), ChartStroke(Col, 1));
      Done := FItems[I].Progress / 100;
      if Done > 0 then
      begin
        PR := AxisRect(C - CatBand * FBarHeight / 200, C + CatBand * FBarHeight / 200,
          ValuePix(FItems[I].Start),
          ValuePix(FItems[I].Start + (FItems[I].Finish - FItems[I].Start) * Done));
        FillBar(ARenderer, PR.Left, PR.Top, PR.Width, PR.Height, Col, ChartStroke(Col, 1));
      end;
    end
    else
      FillBar(ARenderer, B.Left, B.Top, B.Width, B.Height, Col, ChartStroke(ChartBlend(Col, clBlack, 0.25), 1));
    if ShowItemLabels and (Orientation = coHorizontal) then
    begin
      if FShowProgress then Txt := IntToStr(FItems[I].Progress) + ' %'
      else Txt := FormatValue(FItems[I].Finish);
      { une tache suivie d'une liaison : la liaison sort a 8 px de la barre, le libelle se place apres }
      Off := 4;
      if FShowDependencies then
        for J := 0 to FItems.Count - 1 do
          if FItems[J].Visible and (FItems[J].DependsOn = I) then
          begin
            Off := 14;
            Break;
          end;
      ARenderer.LabelText(B.Right + Off, C - TH / 2, Txt, Font, Font.Color);
    end;
  end;
  if FShowDependencies then
    for I := 0 to FItems.Count - 1 do
      if FItems[I].Visible then DrawDependency(ARenderer, I);
end;

procedure TGanttCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx: Integer;
  B: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then Idx := FSelIdx else Idx := FHoverIdx;
    if (Idx < 0) or (Idx >= FItems.Count) or not FItems[Idx].Visible then Continue;
    B := BarRect(Idx);
    ARenderer.Rectangle(B.Left - 1, B.Top - 1, B.Width + 2, B.Height + 2, NoFill,
      ChartStroke(ColorSelection, 2.5));
  end;
end;

function TGanttCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
  B: TRectF;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for I := FItems.Count - 1 downto 0 do
  begin
    if not FItems[I].Visible then Continue;
    B := BarRect(I);
    if (AX >= B.Left - 2) and (AX <= B.Right + 2) and (AY >= B.Top - 2) and (AY <= B.Bottom + 2) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
end;

function TGanttCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatDateTime('dd/mm/yyyy', FItems[AIdx].Start);
  if FItems[AIdx].IsMilestone then
    Result := Result + ' (jalon)'
  else
    Result := Result + ' > ' + FormatDateTime('dd/mm/yyyy', FItems[AIdx].Finish) +
      ' (' + IntToStr(Round(FItems[AIdx].Finish - FItems[AIdx].Start)) + ' j, ' +
      IntToStr(FItems[AIdx].Progress) + ' %)';
end;

end.
