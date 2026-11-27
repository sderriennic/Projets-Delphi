{******************************************************************************
 * Dergen.Chart.Horizon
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
unit Dergen.Chart.Horizon;

{ THorizonCtrl - horizon chart (Delphi 10.2), base sur TChartBase
  Items : une bande par serie ; AddData(valeur) par etape (NaN = trou)
  Steps : etiquettes des etapes (axe du temps, TStrings)
  Baseline : valeur de reference ; au-dessus = ColorIncrease, en dessous = ColorDecrease
  Bands : nombre de tranches repliees (l'amplitude max est divisee en Bands tranches
          superposees, intensite croissante)
  ScaleMode : hmGlobal = meme echelle pour toutes les series ; hmEach = echelle par serie
  Mirror : valeurs negatives repliees a l'oppose (sinon, depuis la meme base que les positives)
  Orientation : coHorizontal = bandes empilees, temps vers la droite ;
                coVertical = bandes cote a cote, temps vers le bas
  Survol : Idx = serie, Sub = etape }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  THorizonScale = (hmGlobal, hmEach);

  THorizonSeries = class(TChartItem)
  private
    FValues: TList<Double>;
    function GetValue(AIndex: Integer): Double;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
    function AddData(const AValue: Double): Integer;
    procedure SetData(const AValues: array of Double);
    property Data[I: Integer]: Double read GetValue;
  end;

  THorizonItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): THorizonSeries;
    procedure SetItem(AIndex: Integer; AValue: THorizonSeries);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: THorizonSeries;
    property Items[Index: Integer]: THorizonSeries read GetItem write SetItem; default;
  end;

  THorizonCtrl = class(TChartBase)
  private
    FItems: THorizonItems;
    FSteps: TStringList;
    FOrientation: TChartOrientation;
    FBaseline: Double;
    FBands: Integer;
    FScaleMode: THorizonScale;
    FMirror, FUseItemColors: Boolean;
    FColorIncrease, FColorDecrease: TColor;
    FValueFormat: string;
    FPlot: TRectF;
    FAmp: TArray<Double>;       // amplitude par serie
    FNameW: Integer;
    procedure SetItems(AValue: THorizonItems);
    procedure SetSteps(AValue: TStrings);
    function GetSteps: TStrings;
    procedure StepsChange(ASender: TObject);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure SetBaseline(const AValue: Double);
    procedure SetBands(AValue: Integer);
    procedure SetScaleMode(AValue: THorizonScale);
    procedure SetMirror(AValue: Boolean);
    procedure SetUseItemColors(AValue: Boolean);
    procedure SetColorIncrease(AValue: TColor);
    procedure SetColorDecrease(AValue: TColor);
    procedure SetValueFormat(const AValue: string);
    function StepCount: Integer;
    function VisibleCount: Integer;
    function VisibleRank(AK: Integer): Integer;
    function StepText(AStep: Integer): string;
    function BandSize: Single;
    function PointOf(ARank: Integer; AStep: Double; AH: Single; AFlip: Boolean): TPointF;
    function ShadeColor(ABase: TColor; ALevel: Integer): TColor;
    procedure DrawBand(ARenderer: TChartRenderer; AK, ARank: Integer);
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function LegendSwatch(AIndex: Integer): TColor; override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): THorizonSeries;
  published
    property Items: THorizonItems read FItems write SetItems;
    property Steps: TStrings read GetSteps write SetSteps;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
    property Baseline: Double read FBaseline write SetBaseline;
    property Bands: Integer read FBands write SetBands default 3;
    property ScaleMode: THorizonScale read FScaleMode write SetScaleMode default hmGlobal;
    property Mirror: Boolean read FMirror write SetMirror default False;
    property UseItemColors: Boolean read FUseItemColors write SetUseItemColors default False;
    property ColorIncrease: TColor read FColorIncrease write SetColorIncrease default $00B4771F;
    property ColorDecrease: TColor read FColorDecrease write SetColorDecrease default $002827D6;
    property ValueFormat: string read FValueFormat write SetValueFormat;
  end;


implementation



{ THorizonSeries }

constructor THorizonSeries.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
  FColor := ChartItemColor(Self);
end;

destructor THorizonSeries.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure THorizonSeries.Assign(ASource: TPersistent);
begin
  if ASource is THorizonSeries then
  begin
    FValues.Clear;
    FValues.AddRange(THorizonSeries(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure THorizonSeries.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function THorizonSeries.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function THorizonSeries.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := NaN;
end;

function THorizonSeries.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure THorizonSeries.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

{ THorizonItems }

constructor THorizonItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, THorizonSeries);
end;

function THorizonItems.Add: THorizonSeries;
begin
  Result := THorizonSeries(inherited Add);
end;

function THorizonItems.GetItem(AIndex: Integer): THorizonSeries;
begin
  Result := THorizonSeries(inherited GetItem(AIndex));
end;

procedure THorizonItems.SetItem(AIndex: Integer; AValue: THorizonSeries);
begin
  inherited SetItem(AIndex, AValue);
end;

{ THorizonCtrl }

constructor THorizonCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := THorizonItems.Create(Self);
  FSteps := TStringList.Create;
  FSteps.OnChange := StepsChange;
  FOrientation := coHorizontal;
  FBands := 3;
  FColorIncrease := $00B4771F;
  FColorDecrease := $002827D6;
  FValueFormat := '0.##';
end;

destructor THorizonCtrl.Destroy;
begin
  FSteps.OnChange := nil;
  FSteps.Free;
  FItems.Free;
  inherited Destroy;
end;

function THorizonCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure THorizonCtrl.SetItems(AValue: THorizonItems);
begin
  FItems.Assign(AValue);
end;

function THorizonCtrl.GetSteps: TStrings;
begin
  Result := FSteps;
end;

procedure THorizonCtrl.SetSteps(AValue: TStrings);
begin
  FSteps.Assign(AValue);
end;

procedure THorizonCtrl.StepsChange(ASender: TObject);
begin
  FStaticDirty := True;
  Redraw;
end;

function THorizonCtrl.AddItem(const ACaption: string; AColor: TColor): THorizonSeries;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure THorizonCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetBaseline(const AValue: Double);
begin
  FBaseline := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetBands(AValue: Integer);
begin
  FBands := EnsureRange(AValue, 1, 8);
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetScaleMode(AValue: THorizonScale);
begin
  FScaleMode := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetMirror(AValue: Boolean);
begin
  FMirror := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetUseItemColors(AValue: Boolean);
begin
  FUseItemColors := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetColorIncrease(AValue: TColor);
begin
  FColorIncrease := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetColorDecrease(AValue: TColor);
begin
  FColorDecrease := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.SetValueFormat(const AValue: string);
begin
  FValueFormat := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure THorizonCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

{ ---- donnees ---- }

function THorizonCtrl.StepCount: Integer;
var
  I: Integer;
begin
  Result := FSteps.Count;
  for I := 0 to FItems.Count - 1 do
    Result := Max(Result, FItems[I].DataCount);
end;

function THorizonCtrl.VisibleCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then Inc(Result);
end;

function THorizonCtrl.VisibleRank(AK: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to AK - 1 do
    if FItems[I].Visible then Inc(Result);
end;

function THorizonCtrl.StepText(AStep: Integer): string;
begin
  if AStep < FSteps.Count then Result := FSteps[AStep] else Result := IntToStr(AStep + 1);
end;

procedure THorizonCtrl.BeforeRender;
var
  K, S: Integer;
  V, D, Glob: Double;
begin
  SetLength(FAmp, FItems.Count);
  Glob := 0;
  for K := 0 to FItems.Count - 1 do
  begin
    FAmp[K] := 0;
    if not FItems[K].Visible then Continue;
    for S := 0 to StepCount - 1 do
    begin
      V := FItems[K].Data[S];
      if IsNaN(V) then Continue;
      D := Abs(V - FBaseline);
      if D > FAmp[K] then FAmp[K] := D;
    end;
    Glob := Max(Glob, FAmp[K]);
  end;
  for K := 0 to FItems.Count - 1 do
  begin
    if FScaleMode = hmGlobal then FAmp[K] := Glob;
    if FAmp[K] <= 0 then FAmp[K] := 1;
  end;
end;

{ ---- mise en page ---- }

procedure THorizonCtrl.DoLayout;
var
  M, TH, I, StepW: Integer;
  L, T, Rt, Bt: Single;
begin
  M := BorderWidth + 6;
  TH := FRenderer.TextHeight('Ag', Font);
  FNameW := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
      FNameW := Max(FNameW, FRenderer.TextWidth(FItems[I].DisplayName, Font));
  StepW := 0;
  for I := 0 to StepCount - 1 do
    StepW := Max(StepW, FRenderer.TextWidth(StepText(I), Font));
  if FOrientation = coHorizontal then
  begin
    L := AreaLeft + M + FNameW + 10;
    T := FTitleH + M;
    Rt := AreaRight - M - 6;
    Bt := ClientHeight - M - TH - 6;
  end
  else
  begin
    L := AreaLeft + M + StepW + 8;
    T := FTitleH + M + TH + 6;
    Rt := AreaRight - M;
    Bt := ClientHeight - M;
  end;
  if Rt - L < 20 then Rt := L + 20;
  if Bt - T < 20 then Bt := T + 20;
  FPlot := RectF(L, T, Rt, Bt);
end;

function THorizonCtrl.BandSize: Single;
begin
  if FOrientation = coHorizontal then
    Result := FPlot.Height / Max(VisibleCount, 1)
  else
    Result := FPlot.Width / Max(VisibleCount, 1);
end;

{ point : bande Rank, etape (fractionnaire), hauteur H (pixels depuis le bord de base de la bande),
  AFlip : la base est le bord oppose (negatifs en mode miroir) }
function THorizonCtrl.PointOf(ARank: Integer; AStep: Double; AH: Single; AFlip: Boolean): TPointF;
var
  Pos, Edge: Single;
  N: Integer;
begin
  N := Max(StepCount - 1, 1);
  Pos := AStep / N;
  if FOrientation = coHorizontal then
  begin
    if AFlip then Edge := FPlot.Top + ARank * BandSize + AH
    else Edge := FPlot.Top + (ARank + 1) * BandSize - AH;
    Result := PointF(FPlot.Left + Pos * FPlot.Width, Edge);
  end
  else
  begin
    if AFlip then Edge := FPlot.Left + (ARank + 1) * BandSize - AH
    else Edge := FPlot.Left + ARank * BandSize + AH;
    Result := PointF(Edge, FPlot.Top + Pos * FPlot.Height);
  end;
end;

function THorizonCtrl.ShadeColor(ABase: TColor; ALevel: Integer): TColor;
begin
  if FBands <= 1 then
    Result := ABase
  else
    Result := ChartBlend(ABase, clWhite, 0.62 * (1 - ALevel / (FBands - 1)));
end;

{ ---- dessin ---- }

procedure THorizonCtrl.DrawBand(ARenderer: TChartRenderer; AK, ARank: Integer);
var
  Lv, S, N: Integer;
  Sign: Integer;
  Slice, V, D, F: Double;
  BS: Single;
  P: TArray<TPointF>;
  Flip: Boolean;
  Col: TColor;
begin
  N := StepCount;
  if N < 2 then Exit;
  BS := BandSize;
  Slice := FAmp[AK] / FBands;
  for Sign := 1 downto -1 do
  begin
    if Sign = 0 then Continue;
    if Sign = 1 then
    begin
      if FUseItemColors then Col := FItems[AK].Color else Col := FColorIncrease;
      Flip := False;
    end
    else
    begin
      { couleurs par station : le negatif reprend la teinte de la station, en plus sombre (plus de rouge commun) }
      if FUseItemColors then Col := ChartBlend(FItems[AK].Color, clBlack, 0.5) else Col := FColorDecrease;
      Flip := FMirror;
    end;
    for Lv := 0 to FBands - 1 do
    begin
      SetLength(P, N + 2);
      P[0] := PointOf(ARank, 0, 0, Flip);
      for S := 0 to N - 1 do
      begin
        V := FItems[AK].Data[S];
        if IsNaN(V) then D := 0 else D := Sign * (V - FBaseline);
        F := EnsureRange((D - Lv * Slice) / Slice, 0, 1);
        P[S + 1] := PointOf(ARank, S, F * BS, Flip);
      end;
      P[N + 1] := PointOf(ARank, N - 1, 0, Flip);
      ARenderer.Polygon(P, ChartFill(ShadeColor(Col, Lv)), NoStroke);
    end;
  end;
end;

procedure THorizonCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  K, Rank, S, N, TH, W, Every: Integer;
  Pt: TPointF;
  Txt: string;
  Mx, Mn, V: Double;
  BS: Single;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  TH := ARenderer.TextHeight('Ag', Font);
  N := StepCount;
  BS := BandSize;
  Rank := 0;
  for K := 0 to FItems.Count - 1 do
  begin
    if not FItems[K].Visible then Continue;
    DrawBand(ARenderer, K, Rank);
    { separation des bandes }
    if FOrientation = coHorizontal then
      ARenderer.Line(FPlot.Left, FPlot.Top + (Rank + 1) * BS, FPlot.Right, FPlot.Top + (Rank + 1) * BS,
        ChartStroke(ColorGrid, 1))
    else
      ARenderer.Line(FPlot.Left + (Rank + 1) * BS, FPlot.Top, FPlot.Left + (Rank + 1) * BS, FPlot.Bottom,
        ChartStroke(ColorGrid, 1));
    Txt := FItems[K].DisplayName;
    W := ARenderer.TextWidth(Txt, Font);
    if FOrientation = coHorizontal then
      ARenderer.Text(FPlot.Left - 8 - W, FPlot.Top + (Rank + 0.5) * BS - TH / 2, Txt, Font, Font.Color)
    else if W <= BS then
      ARenderer.Text(FPlot.Left + (Rank + 0.5) * BS - W / 2, FPlot.Top - TH - 4, Txt, Font, Font.Color);
    if ShowItemLabels then
    begin
      Mx := -MaxDouble;
      Mn := MaxDouble;
      for S := 0 to N - 1 do
      begin
        V := FItems[K].Data[S];
        if IsNaN(V) then Continue;
        Mx := Max(Mx, V);
        Mn := Min(Mn, V);
      end;
      if Mx >= Mn then
      begin
        Txt := FormatFloat(FValueFormat, Mn) + ' .. ' + FormatFloat(FValueFormat, Mx);
        if FOrientation = coHorizontal then
          ARenderer.LabelText(FPlot.Left + 4, FPlot.Top + Rank * BS + 3, Txt, Font, Font.Color)
        else if ARenderer.TextWidth(Txt, Font) <= BS - 6 then
          ARenderer.LabelText(FPlot.Left + Rank * BS + 3, FPlot.Top + 3, Txt, Font, Font.Color);
      end;
    end;
    Inc(Rank);
  end;
  { axe des etapes }
  if N > 0 then
  begin
    if FOrientation = coHorizontal then
      Every := Max(1, Ceil(N / Max(1, Floor(FPlot.Width / 70))))
    else
      Every := Max(1, Ceil(N / Max(1, Floor(FPlot.Height / (TH + 6)))));
    S := 0;
    while S < N do
    begin
      Pt := PointOf(0, S, 0, False);
      Txt := StepText(S);
      W := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coHorizontal then
      begin
        ARenderer.Line(Pt.X, FPlot.Bottom, Pt.X, FPlot.Bottom + 3, ChartStroke(ColorBorder, 1));
        ARenderer.Text(Pt.X - W / 2, FPlot.Bottom + 5, Txt, Font, Font.Color);
      end
      else
      begin
        ARenderer.Line(FPlot.Left - 3, Pt.Y, FPlot.Left, Pt.Y, ChartStroke(ColorBorder, 1));
        ARenderer.Text(FPlot.Left - 6 - W, Pt.Y - TH / 2, Txt, Font, Font.Color);
      end;
      Inc(S, Every);
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

{ la legende reprend la couleur reellement dessinee }
function THorizonCtrl.LegendSwatch(AIndex: Integer): TColor;
begin
  if FUseItemColors then
    Result := FItems[AIndex].Color
  else
    Result := FColorIncrease;
end;

procedure THorizonCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Rank: Integer;
  P: TPointF;
  BS: Single;
begin
  if (FHoverIdx < 0) or (FHoverIdx >= FItems.Count) or not FItems[FHoverIdx].Visible then
  begin
    if (FSelIdx < 0) or (FSelIdx >= FItems.Count) or not FItems[FSelIdx].Visible then Exit;
    K := FSelIdx;
  end
  else
    K := FHoverIdx;
  Rank := VisibleRank(K);
  BS := BandSize;
  if FOrientation = coHorizontal then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top + Rank * BS, FPlot.Width, BS, NoFill,
      ChartStroke(ColorSelection, 2))
  else
    ARenderer.Rectangle(FPlot.Left + Rank * BS, FPlot.Top, BS, FPlot.Height, NoFill,
      ChartStroke(ColorSelection, 2));
  if (FHoverSub >= 0) and (FHoverIdx = K) then
  begin
    P := PointOf(0, FHoverSub, 0, False);
    if FOrientation = coHorizontal then
      ARenderer.Line(P.X, FPlot.Top, P.X, FPlot.Bottom, ChartStroke(ColorSelection, 1, 200, cdDash))
    else
      ARenderer.Line(FPlot.Left, P.Y, FPlot.Right, P.Y, ChartStroke(ColorSelection, 1, 200, cdDash));
  end;
end;

{ ---- interaction ---- }

function THorizonCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  Rank, K, I, N: Integer;
  Pos, Cross, BS: Single;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  N := StepCount;
  if (N < 1) or (VisibleCount = 0) then Exit;
  if (AX < FPlot.Left) or (AX > FPlot.Right) or (AY < FPlot.Top) or (AY > FPlot.Bottom) then Exit;
  BS := BandSize;
  if FOrientation = coHorizontal then
  begin
    Pos := (AX - FPlot.Left) / Max(FPlot.Width, 1);
    Cross := (AY - FPlot.Top) / BS;
  end
  else
  begin
    Pos := (AY - FPlot.Top) / Max(FPlot.Height, 1);
    Cross := (AX - FPlot.Left) / BS;
  end;
  Rank := EnsureRange(Trunc(Cross), 0, VisibleCount - 1);
  K := -1;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      if Rank = 0 then
      begin
        K := I;
        Break;
      end;
      Dec(Rank);
    end;
  if K < 0 then Exit;
  AIdx := K;
  ASub := EnsureRange(Round(Pos * Max(N - 1, 1)), 0, N - 1);
  Result := True;
end;

function THorizonCtrl.HoverText(AIdx, ASub: Integer): string;
var
  V: Double;
begin
  Result := FItems[AIdx].DisplayName;
  if ASub >= 0 then
  begin
    V := FItems[AIdx].Data[ASub];
    Result := Result + ' - ' + StepText(ASub) + ' : ';
    if IsNaN(V) then Result := Result + '-' else Result := Result + FormatFloat(FValueFormat, V);
  end;
end;

end.
