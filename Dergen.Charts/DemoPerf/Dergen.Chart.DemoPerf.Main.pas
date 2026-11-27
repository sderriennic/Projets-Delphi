{******************************************************************************
 * Dergen.Chart.DemoPerf.Main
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
﻿unit Dergen.Chart.DemoPerf.Main;

interface

uses
  System.SysUtils, System.Classes, System.Diagnostics, System.Math,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics,
  Dergen.Chart.Render, Dergen.Chart.Base, Dergen.Chart.Lollipop,
  Dergen.Chart.Candlestick, Dergen.Chart.Beeswarm;

type
  TPerfForm = class(TForm)
    PanelTop: TPanel;
    CmbChart: TComboBox;
    CmbCount: TComboBox;
    CmbEngine: TComboBox;
    CmbTheme: TComboBox;
    BtnRun: TButton;
    BtnAll: TButton;
    PanelChart: TPanel;
    MemoLog: TMemo;
    procedure FormCreate(ASender: TObject);
    procedure BtnRunClick(ASender: TObject);
    procedure BtnAllClick(ASender: TObject);
  private
    FChart: TChartBase;
    function Count: Integer;
    function EngineStyle(AIndex: Integer): TChartRenderStyle;
    procedure Fill(AKind, AN: Integer);
    procedure Measure(AKind, AN, AEngine: Integer);
  end;

var
  PerfForm: TPerfForm;

implementation

{$R *.dfm}

const
  RenderRuns = 5;

procedure TPerfForm.FormCreate(ASender: TObject);
begin
  CmbChart.ItemIndex := 0;
  CmbCount.ItemIndex := 1;
  CmbEngine.ItemIndex := 0;
  CmbTheme.ItemIndex := 0;
end;

function TPerfForm.Count: Integer;
begin
  Result := StrToInt(CmbCount.Items[CmbCount.ItemIndex]);
end;

function TPerfForm.EngineStyle(AIndex: Integer): TChartRenderStyle;
begin
  case AIndex of
    1: Result := rsOpenGL;
    2: Result := rsDirect2D;
    3: Result := rsGDI;
    4: Result := rsVulkan;
  else
    Result := rsGDIPlus;
  end;
end;

procedure TPerfForm.Fill(AKind, AN: Integer);
var
  I: Integer;
  V, P: Double;
begin
  RandSeed := 12345;
  FChart.BeginUpdate;
  try
    FChart.ClearItems;
    case AKind of
      0: with TLollipopCtrl(FChart) do
           for I := 1 to AN do
             AddItem(Sin(I / 40) * 50 + Random * 20, '');
      1: with TCandlestickCtrl(FChart) do
         begin
           P := 100;
           for I := 1 to AN do
           begin
             V := P + (Random - 0.5) * 4;
             AddItem(P, Max(P, V) + Random * 2, Min(P, V) - Random * 2, V, '');
             P := V;
           end;
         end;
      2: with TBeeswarmCtrl(FChart).AddItem('Valeurs') do
           for I := 1 to AN do
             AddData(50 + (Random + Random + Random - 1.5) * 20);
    end;
  finally
    FChart.EndUpdate;
  end;
end;

procedure TPerfForm.Measure(AKind, AN, AEngine: Integer);
var
  SW: TStopwatch;
  TBuild, TFirst, TAvg: Double;
  I: Integer;
begin
  FreeAndNil(FChart);
  case AKind of
    0: FChart := TLollipopCtrl.Create(Self);
    1: FChart := TCandlestickCtrl.Create(Self);
  else
    FChart := TBeeswarmCtrl.Create(Self);
  end;
  FChart.Parent := PanelChart;
  FChart.Align := alClient;
  FChart.Theme := TChartTheme(CmbTheme.ItemIndex);
  FChart.RenderStyle := EngineStyle(AEngine);
  FChart.ShowItemLabels := False;
  FChart.Update;

  SW := TStopwatch.StartNew;
  Fill(AKind, AN);
  TBuild := SW.Elapsed.TotalMilliseconds;

  SW := TStopwatch.StartNew;
  FChart.Update;
  TFirst := SW.Elapsed.TotalMilliseconds;

  SW := TStopwatch.StartNew;
  for I := 1 to RenderRuns do
  begin
    FChart.Invalidate;
    FChart.Update;
  end;
  TAvg := SW.Elapsed.TotalMilliseconds / RenderRuns;

  MemoLog.Lines.Add(Format('%-11s %7d pts | %-18s | donnees %7.1f ms | 1er rendu %7.1f ms | rendu moyen %7.1f ms',
    [CmbChart.Items[AKind], AN, FChart.RenderEngine, TBuild, TFirst, TAvg]));
  Application.ProcessMessages;
end;

procedure TPerfForm.BtnRunClick(ASender: TObject);
begin
  Measure(CmbChart.ItemIndex, Count, CmbEngine.ItemIndex);
end;

procedure TPerfForm.BtnAllClick(ASender: TObject);
var
  E: Integer;
begin
  { meme jeu de donnees, les 3 moteurs }
  for E := 0 to CmbEngine.Items.Count - 1 do
    Measure(CmbChart.ItemIndex, Count, E);
end;

end.
