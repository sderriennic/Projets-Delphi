{******************************************************************************
 * Dergen.Chart.Spectrogram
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
unit Dergen.Chart.Spectrogram;

{ TSpectrogramCtrl - spectrogramme / waterfall FFT (Delphi 10.2), base sur Dergen.Chart.Base
  Items : trames temporelles (colonnes) ; chaque trame contient les valeurs des bandes de frequence
          (AddItem puis AddData / SetData) ; Push(valeurs) ajoute une trame (defilement si MaxFrames > 0)
  SetSamples(echantillons, frequence d'echantillonnage, taille FFT, pas) calcule les trames par FFT
          (fenetre de Hann, valeurs en dB)
  FrameDuration : duree d'une trame (s) ; MaxFrequency : frequence de la derniere bande (Hz, 0 = indices)
  Palette : spViridis, spHot, spJet, spGray ; AutoRange ou RangeMin / RangeMax
  PointToData : A = temps, B = frequence ; Survol : Idx = trame, Sub = bande }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TSpectrogramPalette = (spViridis, spHot, spJet, spGray);

  TSpectrumFrame = class(TChartItem)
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

  TSpectrumFrames = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TSpectrumFrame;
    procedure SetItem(AIndex: Integer; AValue: TSpectrumFrame);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TSpectrumFrame;
    property Items[Index: Integer]: TSpectrumFrame read GetItem write SetItem; default;
  end;

  TSpectrogramCtrl = class(TChartBase)
  private
    FItems: TSpectrumFrames;
    FPalette: TSpectrogramPalette;
    FRangeMin, FRangeMax, FFrameDuration, FMaxFrequency: Double;
    FAutoRange, FShowScale: Boolean;
    FMaxFrames: Integer;
    FRangeFormat, FRangeUnit: string;
    FVersion, FCacheVer: Integer;
    FLo, FHi: Double;
    FFrames, FBins: Integer;
    FPlot: TRectF;
    FOrientation: TChartOrientation;
    procedure SetItems(AValue: TSpectrumFrames);
    procedure SetPalette(AValue: TSpectrogramPalette);
    procedure SetRangeMin(const AValue: Double);
    procedure SetRangeMax(const AValue: Double);
    procedure SetFrameDuration(const AValue: Double);
    procedure SetMaxFrequency(const AValue: Double);
    procedure SetAutoRange(AValue: Boolean);
    procedure SetShowScale(AValue: Boolean);
    procedure SetMaxFrames(AValue: Integer);
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    procedure SetOrientation(AValue: TChartOrientation);
    function Scr(AU, AValue: Single): TPointF;
    function ColorAt(AT: Double): TColor;
    function TimeOf(AFrame: Double): Double;
    function FreqOf(ABin: Double): Double;
    function FormatValue(const AValue: Double): string;
    function CellRect(AFrame, ABin: Integer): TRectF;
  protected
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string = ''; AColor: TColor = clNone): TSpectrumFrame;
    { ajoute une trame ; supprime les plus anciennes si MaxFrames > 0 }
    procedure Push(const AValues: array of Double);
    { calcule le spectrogramme d'un signal (FFT de taille AFFTSize, puissance de 2 ; AHop = 0 -> AFFTSize / 2) }
    procedure SetSamples(const ASamples: array of Double; ASampleRate: Double;
      AFFTSize: Integer = 512; AHop: Integer = 0);
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Items: TSpectrumFrames read FItems write SetItems;
    property Palette: TSpectrogramPalette read FPalette write SetPalette default spViridis;
    property RangeMin: Double read FRangeMin write SetRangeMin;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property AutoRange: Boolean read FAutoRange write SetAutoRange default True;
    property RangeFormat: string read FRangeFormat write SetRangeFormat;
    property RangeUnit: string read FRangeUnit write SetRangeUnit;
    property FrameDuration: Double read FFrameDuration write SetFrameDuration;
    property MaxFrequency: Double read FMaxFrequency write SetMaxFrequency;
    property MaxFrames: Integer read FMaxFrames write SetMaxFrames default 0;
    property ShowScale: Boolean read FShowScale write SetShowScale default True;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coHorizontal;
  end;


implementation


const
  ScaleW = 12;

type
  TStop = record
    R, G, B: Byte;
  end;

const
  Viridis: array[0..4] of TStop = ((R: 68; G: 1; B: 84), (R: 59; G: 82; B: 139),
    (R: 33; G: 145; B: 140), (R: 94; G: 201; B: 98), (R: 253; G: 231; B: 37));
  HotMap: array[0..3] of TStop = ((R: 0; G: 0; B: 0), (R: 230; G: 0; B: 0),
    (R: 255; G: 210; B: 0), (R: 255; G: 255; B: 255));
  JetMap: array[0..4] of TStop = ((R: 0; G: 0; B: 128), (R: 0; G: 128; B: 255),
    (R: 128; G: 255; B: 128), (R: 255; G: 200; B: 0), (R: 128; G: 0; B: 0));
  GrayMap: array[0..1] of TStop = ((R: 0; G: 0; B: 0), (R: 255; G: 255; B: 255));

function MapStops(const AStops: array of TStop; AT: Double): TColor;
var
  P, F: Double;
  I: Integer;
begin
  AT := EnsureRange(AT, 0, 1);
  P := AT * High(AStops);
  I := Min(Floor(P), High(AStops) - 1);
  F := P - I;
  Result := RGB(Round(AStops[I].R + (AStops[I + 1].R - AStops[I].R) * F),
                Round(AStops[I].G + (AStops[I + 1].G - AStops[I].G) * F),
                Round(AStops[I].B + (AStops[I + 1].B - AStops[I].B) * F));
end;

function NiceStep(AValue: Double): Double;
var
  E, F: Double;
begin
  if AValue <= 0 then Exit(1);
  E := Power(10, Floor(Log10(AValue)));
  F := AValue / E;
  if F <= 1 then F := 1
  else if F <= 2 then F := 2
  else if F <= 5 then F := 5
  else F := 10;
  Result := F * E;
end;

{ FFT radix-2 en place }
procedure FFT(var ARe, AIm: TArray<Double>);
var
  N, I, J, K, M, Half: Integer;
  TR, TI, WR, WI, AR, AI, Ang: Double;
begin
  N := Length(ARe);
  J := 0;
  for I := 0 to N - 2 do
  begin
    if I < J then
    begin
      TR := ARe[I]; ARe[I] := ARe[J]; ARe[J] := TR;
      TI := AIm[I]; AIm[I] := AIm[J]; AIm[J] := TI;
    end;
    K := N shr 1;
    while (K >= 1) and (J >= K) do
    begin
      J := J - K;
      K := K shr 1;
    end;
    J := J + K;
  end;
  M := 2;
  while M <= N do
  begin
    Half := M shr 1;
    Ang := -2 * Pi / M;
    WR := Cos(Ang);
    WI := Sin(Ang);
    I := 0;
    while I < N do
    begin
      AR := 1;
      AI := 0;
      for K := 0 to Half - 1 do
      begin
        TR := AR * ARe[I + K + Half] - AI * AIm[I + K + Half];
        TI := AR * AIm[I + K + Half] + AI * ARe[I + K + Half];
        ARe[I + K + Half] := ARe[I + K] - TR;
        AIm[I + K + Half] := AIm[I + K] - TI;
        ARe[I + K] := ARe[I + K] + TR;
        AIm[I + K] := AIm[I + K] + TI;
        TR := AR * WR - AI * WI;
        AI := AR * WI + AI * WR;
        AR := TR;
      end;
      Inc(I, M);
    end;
    M := M shl 1;
  end;
end;

{ TSpectrumFrame }

constructor TSpectrumFrame.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FValues := TList<Double>.Create;
end;

destructor TSpectrumFrame.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

procedure TSpectrumFrame.Assign(ASource: TPersistent);
begin
  if ASource is TSpectrumFrame then
  begin
    FValues.Clear;
    FValues.AddRange(TSpectrumFrame(ASource).FValues);
  end;
  inherited Assign(ASource);
end;

procedure TSpectrumFrame.ClearData;
begin
  FValues.Clear;
  Changed(False);
end;

function TSpectrumFrame.DataCount: Integer;
begin
  Result := FValues.Count;
end;

function TSpectrumFrame.GetValue(AIndex: Integer): Double;
begin
  if (AIndex >= 0) and (AIndex < FValues.Count) then Result := FValues[AIndex] else Result := NaN;
end;

function TSpectrumFrame.AddData(const AValue: Double): Integer;
begin
  Result := FValues.Add(AValue);
  Changed(False);
end;

procedure TSpectrumFrame.SetData(const AValues: array of Double);
var
  I: Integer;
begin
  FValues.Clear;
  for I := 0 to High(AValues) do
    FValues.Add(AValues[I]);
  Changed(False);
end;

{ TSpectrumFrames }

constructor TSpectrumFrames.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TSpectrumFrame);
end;

function TSpectrumFrames.Add: TSpectrumFrame;
begin
  Result := TSpectrumFrame(inherited Add);
end;

function TSpectrumFrames.GetItem(AIndex: Integer): TSpectrumFrame;
begin
  Result := TSpectrumFrame(inherited GetItem(AIndex));
end;

procedure TSpectrumFrames.SetItem(AIndex: Integer; AValue: TSpectrumFrame);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TSpectrogramCtrl }

constructor TSpectrogramCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TSpectrumFrames.Create(Self);
  FPalette := spViridis;
  FRangeMin := -100;
  FRangeMax := 0;
  FFrameDuration := 0.01;
  FAutoRange := True;
  FShowScale := True;
  FOrientation := coHorizontal;
  FRangeFormat := '0';
  FRangeUnit := 'dB';
  FCacheVer := -1;
  FHi := 1;
  Width := 480;
  Height := 300;
end;

destructor TSpectrogramCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TSpectrogramCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TSpectrogramCtrl.SetItems(AValue: TSpectrumFrames);
begin
  FItems.Assign(AValue);
end;

function TSpectrogramCtrl.AddItem(const ACaption: string; AColor: TColor): TSpectrumFrame;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TSpectrogramCtrl.Push(const AValues: array of Double);
begin
  BeginUpdate;
  try
    AddItem.SetData(AValues);
    if FMaxFrames > 0 then
      while FItems.Count > FMaxFrames do
        FItems.Delete(0);
  finally
    EndUpdate;
  end;
end;

procedure TSpectrogramCtrl.SetSamples(const ASamples: array of Double; ASampleRate: Double;
  AFFTSize: Integer; AHop: Integer);
var
  N, Hop, NF, F, I, K: Integer;
  Re, Im, Win: TArray<Double>;
  Frame: TArray<Double>;
  SumW, Mag: Double;
begin
  N := 16;
  while (N < AFFTSize) and (N < 65536) do N := N shl 1;
  if AHop <= 0 then Hop := N div 2 else Hop := AHop;
  SetLength(Win, N);
  SumW := 0;
  for I := 0 to N - 1 do
  begin
    Win[I] := 0.5 - 0.5 * Cos(2 * Pi * I / N);
    SumW := SumW + Win[I];
  end;
  BeginUpdate;
  try
    FItems.Clear;
    if Length(ASamples) >= N then
    begin
      NF := (Length(ASamples) - N) div Hop + 1;
      SetLength(Re, N);
      SetLength(Im, N);
      SetLength(Frame, N div 2);
      for F := 0 to NF - 1 do
      begin
        for I := 0 to N - 1 do
        begin
          Re[I] := ASamples[F * Hop + I] * Win[I];
          Im[I] := 0;
        end;
        FFT(Re, Im);
        for K := 0 to N div 2 - 1 do
        begin
          Mag := 2 * Sqrt(Re[K] * Re[K] + Im[K] * Im[K]) / SumW;
          Frame[K] := 20 * Log10(Max(Mag, 1E-10));
        end;
        AddItem.SetData(Frame);
      end;
    end;
    if ASampleRate > 0 then
    begin
      FFrameDuration := Hop / ASampleRate;
      FMaxFrequency := ASampleRate / 2 * (N / 2 - 1) / (N / 2);
    end;
  finally
    EndUpdate;
  end;
end;

procedure TSpectrogramCtrl.SetPalette(AValue: TSpectrogramPalette);
begin
  FPalette := AValue;
  Redraw;
end;

procedure TSpectrogramCtrl.SetRangeMin(const AValue: Double);
begin
  FRangeMin := AValue;
  Inc(FVersion);
  Redraw;
end;

procedure TSpectrogramCtrl.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  Inc(FVersion);
  Redraw;
end;

procedure TSpectrogramCtrl.SetFrameDuration(const AValue: Double);
begin
  FFrameDuration := Max(AValue, 1E-9);
  Redraw;
end;

procedure TSpectrogramCtrl.SetMaxFrequency(const AValue: Double);
begin
  FMaxFrequency := Max(AValue, 0);
  Redraw;
end;

procedure TSpectrogramCtrl.SetAutoRange(AValue: Boolean);
begin
  FAutoRange := AValue;
  Inc(FVersion);
  Redraw;
end;

procedure TSpectrogramCtrl.SetShowScale(AValue: Boolean);
begin
  FShowScale := AValue;
  Redraw;
end;

procedure TSpectrogramCtrl.SetMaxFrames(AValue: Integer);
begin
  FMaxFrames := Max(AValue, 0);
end;

procedure TSpectrogramCtrl.SetRangeFormat(const AValue: string);
begin
  FRangeFormat := AValue;
  Redraw;
end;

procedure TSpectrogramCtrl.SetRangeUnit(const AValue: string);
begin
  FRangeUnit := AValue;
  Redraw;
end;

procedure TSpectrogramCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FStaticDirty := True;
  Redraw;
end;

{ U : fraction du temps (0..1), V : fraction de la frequence (0..1) }
function TSpectrogramCtrl.Scr(AU, AValue: Single): TPointF;
begin
  if FOrientation = coVertical then
    Result := PointF(FPlot.Left + AValue * FPlot.Width, FPlot.Top + AU * FPlot.Height)
  else
    Result := PointF(FPlot.Left + AU * FPlot.Width, FPlot.Bottom - AValue * FPlot.Height);
end;

procedure TSpectrogramCtrl.ItemsChanged;
begin
  Inc(FVersion);
  FStaticDirty := True;
  inherited ItemsChanged;
end;

function TSpectrogramCtrl.FormatValue(const AValue: Double): string;
begin
  Result := Trim(FormatFloat(FRangeFormat, AValue) + ' ' + FRangeUnit);
end;

{ ---- donnees ---- }

procedure TSpectrogramCtrl.BeforeRender;
var
  I, J: Integer;
  V: Double;
  First: Boolean;
begin
  if FCacheVer = FVersion then Exit;
  FFrames := FItems.Count;
  FBins := 0;
  for I := 0 to FItems.Count - 1 do
    FBins := Max(FBins, FItems[I].DataCount);
  if FAutoRange then
  begin
    First := True;
    FLo := 0;
    FHi := 1;
    for I := 0 to FItems.Count - 1 do
      for J := 0 to FItems[I].DataCount - 1 do
      begin
        V := FItems[I].Data[J];
        if IsNaN(V) then Continue;
        if First then
        begin
          FLo := V;
          FHi := V;
          First := False;
        end
        else
        begin
          FLo := Min(FLo, V);
          FHi := Max(FHi, V);
        end;
      end;
  end
  else
  begin
    FLo := FRangeMin;
    FHi := FRangeMax;
  end;
  if FHi <= FLo then FHi := FLo + 1;
  FCacheVer := FVersion;
end;

function TSpectrogramCtrl.ColorAt(AT: Double): TColor;
begin
  case FPalette of
    spHot: Result := MapStops(HotMap, AT);
    spJet: Result := MapStops(JetMap, AT);
    spGray: Result := MapStops(GrayMap, AT);
  else
    Result := MapStops(Viridis, AT);
  end;
end;

function TSpectrogramCtrl.TimeOf(AFrame: Double): Double;
begin
  Result := AFrame * FFrameDuration;
end;

function TSpectrogramCtrl.FreqOf(ABin: Double): Double;
begin
  if (FMaxFrequency > 0) and (FBins > 1) then
    Result := ABin * FMaxFrequency / (FBins - 1)
  else
    Result := ABin;
end;

{ ---- mise en page ---- }

procedure TSpectrogramCtrl.DoLayout;
var
  M, TH, SW, LW: Integer;
  L, T, Rt, Bt: Single;
begin
  M := BorderWidth + 6;
  TH := FRenderer.TextHeight('Ag', Font);
  if FOrientation = coVertical then
    LW := FRenderer.TextWidth(FormatFloat('0.##', TimeOf(FFrames)) + ' s', Font)
  else
    LW := FRenderer.TextWidth(FormatFloat('0', Max(FreqOf(Max(FBins - 1, 1)), 1)) + ' Hz', Font);
  SW := 0;
  if FShowScale then
    SW := ScaleW + 14 + Max(FRenderer.TextWidth(FormatValue(FLo), Font),
      FRenderer.TextWidth(FormatValue(FHi), Font));
  L := AreaLeft + M + LW + 8;
  T := FTitleH + M;
  Rt := AreaRight - M - SW;
  Bt := ClientHeight - M - TH - 8;
  if Rt - L < 20 then Rt := L + 20;
  if Bt - T < 20 then Bt := T + 20;
  FPlot := RectF(L, T, Rt, Bt);
end;

function TSpectrogramCtrl.CellRect(AFrame, ABin: Integer): TRectF;
var
  P, Q: TPointF;
  NF, NB: Single;
begin
  NF := Max(FFrames, 1);
  NB := Max(FBins, 1);
  P := Scr(AFrame / NF, ABin / NB);
  Q := Scr((AFrame + 1) / NF, (ABin + 1) / NB);
  Result := RectF(Min(P.X, Q.X), Min(P.Y, Q.Y), Max(P.X, Q.X), Max(P.Y, Q.Y));
end;

{ ---- dessin ---- }

procedure TSpectrogramCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  NX, NY, I, J, F, B, F0, F1, B0, B1, TH, N: Integer;
  V, Best, Total, MaxF, Step, T: Double;
  X, Y, SX, SY: Single;
  Txt: string;
  W: Integer;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  TH := ARenderer.TextHeight('Ag', Font);
  if (FFrames > 0) and (FBins > 0) then
  begin
    if FOrientation = coVertical then
    begin
      NX := Max(1, Min(FFrames, Trunc(FPlot.Height / 2)));
      NY := Max(1, Min(FBins, Trunc(FPlot.Width / 2)));
    end
    else
    begin
      NX := Max(1, Min(FFrames, Trunc(FPlot.Width / 2)));
      NY := Max(1, Min(FBins, Trunc(FPlot.Height / 2)));
    end;
    for I := 0 to NX - 1 do
    begin
      F0 := I * FFrames div NX;
      F1 := Max(F0, ((I + 1) * FFrames + NX - 1) div NX - 1);
      for J := 0 to NY - 1 do
      begin
        B0 := J * FBins div NY;
        B1 := Max(B0, ((J + 1) * FBins + NY - 1) div NY - 1);
        Best := NaN;
        for F := F0 to Min(F1, FFrames - 1) do
          for B := B0 to Min(B1, FBins - 1) do
          begin
            V := FItems[F].Data[B];
            if IsNaN(V) then Continue;
            if IsNaN(Best) or (V > Best) then Best := V;
          end;
        if IsNaN(Best) then Continue;
        if FOrientation = coVertical then
          ARenderer.Rectangle(FPlot.Left + J * FPlot.Width / NY, FPlot.Top + I * FPlot.Height / NX,
            FPlot.Width / NY + 0.7, FPlot.Height / NX + 0.7,
            ChartFill(ColorAt((Best - FLo) / (FHi - FLo))), NoStroke)
        else
          ARenderer.Rectangle(FPlot.Left + I * FPlot.Width / NX, FPlot.Bottom - (J + 1) * FPlot.Height / NY,
            FPlot.Width / NX + 0.7, FPlot.Height / NY + 0.7,
            ChartFill(ColorAt((Best - FLo) / (FHi - FLo))), NoStroke);
      end;
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
  if ShowTicks then
  begin
    MaxF := FreqOf(Max(FBins - 1, 1));
    Step := NiceStep(MaxF / 5);
    T := 0;
    while T <= MaxF + Step * 1E-6 do
    begin
      Txt := FormatFloat('0.##', T);
      if FMaxFrequency > 0 then Txt := Txt + ' Hz';
      W := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coVertical then
      begin
        X := FPlot.Left + T / Max(MaxF, 1E-9) * FPlot.Width;
        ARenderer.Line(X, FPlot.Bottom, X, FPlot.Bottom + 3, ChartStroke(ColorBorder, 1));
        ARenderer.Text(X - W / 2, FPlot.Bottom + 5, Txt, Font, Font.Color);
      end
      else
      begin
        Y := FPlot.Bottom - T / Max(MaxF, 1E-9) * FPlot.Height;
        ARenderer.Line(FPlot.Left - 3, Y, FPlot.Left, Y, ChartStroke(ColorBorder, 1));
        ARenderer.Text(FPlot.Left - 6 - W, Y - TH / 2, Txt, Font, Font.Color);
      end;
      T := T + Step;
    end;
    Total := TimeOf(FFrames);
    Step := NiceStep(Total / 6);
    T := 0;
    N := 0;
    while (T <= Total + Step * 1E-6) and (N < 100) do
    begin
      Txt := FormatFloat('0.##', T) + ' s';
      W := ARenderer.TextWidth(Txt, Font);
      if FOrientation = coVertical then
      begin
        Y := FPlot.Top + T / Max(Total, 1E-9) * FPlot.Height;
        ARenderer.Line(FPlot.Left - 3, Y, FPlot.Left, Y, ChartStroke(ColorBorder, 1));
        ARenderer.Text(FPlot.Left - 6 - W, Y - TH / 2, Txt, Font, Font.Color);
      end
      else
      begin
        X := FPlot.Left + T / Max(Total, 1E-9) * FPlot.Width;
        ARenderer.Line(X, FPlot.Bottom, X, FPlot.Bottom + 3, ChartStroke(ColorBorder, 1));
        ARenderer.Text(X - W / 2, FPlot.Bottom + 5, Txt, Font, Font.Color);
      end;
      T := T + Step;
      Inc(N);
    end;
  end;
  if FShowScale then
  begin
    SX := FPlot.Right + 10;
    N := Max(40, Min(256, Round(FPlot.Height)));
    for I := 0 to N - 1 do
    begin
      SY := FPlot.Top + FPlot.Height * I / N;
      ARenderer.Rectangle(SX, SY, ScaleW, FPlot.Height / N + 0.6,
        ChartFill(ColorAt(1 - (I + 0.5) / N)), NoStroke);
    end;
    ARenderer.Rectangle(SX, FPlot.Top, ScaleW, FPlot.Height, NoFill, ChartStroke(ColorBorder, 1));
    ARenderer.Text(SX + ScaleW + 4, FPlot.Top - TH / 2, FormatValue(FHi), Font, Font.Color);
    ARenderer.Text(SX + ScaleW + 4, FPlot.Bottom - TH / 2, FormatValue(FLo), Font, Font.Color);
  end;
end;

procedure TSpectrogramCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, Idx, Sub: Integer;
  B: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then
    begin
      Idx := FSelIdx;
      Sub := FSelSub;
    end
    else
    begin
      Idx := FHoverIdx;
      Sub := FHoverSub;
    end;
    if (Idx < 0) or (Idx >= FFrames) or (Sub < 0) or (Sub >= FBins) then Continue;
    B := CellRect(Idx, Sub);
    ARenderer.Rectangle(B.Left - 1, B.Top - 1, Max(B.Width, 3) + 2, Max(B.Height, 3) + 2, NoFill,
      ChartStroke(ColorSelection, 2));
  end;
end;

{ ---- survol ---- }

function TSpectrogramCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  F, B: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (FFrames = 0) or (FBins = 0) then Exit;
  if (AX < FPlot.Left) or (AX >= FPlot.Right) or (AY < FPlot.Top) or (AY >= FPlot.Bottom) then Exit;
  if FOrientation = coVertical then
  begin
    F := Trunc((AY - FPlot.Top) / (FPlot.Height / FFrames));
    B := Trunc((AX - FPlot.Left) / (FPlot.Width / FBins));
  end
  else
  begin
    F := Trunc((AX - FPlot.Left) / (FPlot.Width / FFrames));
    B := Trunc((FPlot.Bottom - AY) / (FPlot.Height / FBins));
  end;
  if (F < 0) or (F >= FFrames) or (B < 0) or (B >= FBins) then Exit;
  if IsNaN(FItems[F].Data[B]) then Exit;
  AIdx := F;
  ASub := B;
  Result := True;
end;

function TSpectrogramCtrl.HoverText(AIdx, ASub: Integer): string;
var
  Fq: string;
begin
  Fq := FormatFloat('0.##', FreqOf(ASub));
  if FMaxFrequency > 0 then Fq := Fq + ' Hz' else Fq := 'bande ' + Fq;
  Result := FormatFloat('0.###', TimeOf(AIdx)) + ' s, ' + Fq + ' : ' +
    FormatValue(FItems[AIdx].Data[ASub]);
end;

function TSpectrogramCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  if FOrientation = coVertical then
  begin
    AA := TimeOf((AY - FPlot.Top) / Max(FPlot.Height / Max(FFrames, 1), 0.0001));
    AB := FreqOf((AX - FPlot.Left) / Max(FPlot.Width / Max(FBins, 1), 0.0001));
  end
  else
  begin
    AA := TimeOf((AX - FPlot.Left) / Max(FPlot.Width / Max(FFrames, 1), 0.0001));
    AB := FreqOf((FPlot.Bottom - AY) / Max(FPlot.Height / Max(FBins, 1), 0.0001));
  end;
  Result := (AX >= FPlot.Left) and (AX <= FPlot.Right) and (AY >= FPlot.Top) and (AY <= FPlot.Bottom);
end;

end.
