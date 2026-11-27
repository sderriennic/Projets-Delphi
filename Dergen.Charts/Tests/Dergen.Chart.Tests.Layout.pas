{******************************************************************************
 * Dergen.Chart.Tests.Layout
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
unit Dergen.Chart.Tests.Layout;

{ Tests DUnit : pivot du format long, hierarchie (arbre), disposition du Sankey / Alluvial, export SVG }

interface

uses
  System.SysUtils, System.Classes, System.Math, Vcl.Forms, TestFramework,
  Dergen.Chart.Base, Dergen.Chart.Struct, Dergen.Chart.Data, Dergen.Chart.Flow,
  Dergen.Chart.StreamGraph, Dergen.Chart.Treemap, Dergen.Chart.Sankey, Dergen.Chart.Alluvial,
  Dergen.Chart.Flowchart, Dergen.Chart.OrgChart, Dergen.Chart.SankeyTree, Dergen.Chart.Sequence,
  Dergen.Chart.Histogram, Dergen.Chart.Density, Dergen.Chart.Bubble,
  Dergen.Chart.Pie, Dergen.Chart.BoxPlot, Dergen.Chart.Funnel, Dergen.Chart.MindMap,
  Dergen.Chart.Series, Dergen.Chart.Line, Dergen.Chart.Bar, Dergen.Chart.Area, Dergen.Chart.Scatter,
  Dergen.Chart.Venn, Dergen.Chart.Choropleth, Dergen.Chart.Pareto, Dergen.Chart.Marimekko,
  Dergen.Chart.Sparkline, Dergen.Chart.Hexbin, Dergen.Chart.Timeline, Dergen.Chart.Pert,
  Dergen.Chart.ParallelCoords, Dergen.Chart.Splom, Dergen.Chart.Smith, Dergen.Chart.WordCloud, Dergen.Chart.FanChart, Dergen.Chart.BlandAltman, Dergen.Chart.Ternary,
  Dergen.Chart.Renko, Dergen.Chart.Kagi, Dergen.Chart.RadialBar, Dergen.Chart.Tornado, Dergen.Chart.Waffle, Dergen.Chart.UpSet, Dergen.Chart.Contour,
  Dergen.Chart.ControlChart;

type
  TLongFormatTests = class(TTestCase)
  private
    Chart: TStreamGraphCtrl;
    Feed: TChartCsvFeed;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure PivotsToSeries;
    procedure MissingStepKeepsSeriesAligned;
  end;

  TTreeLayoutTests = class(TTestCase)
  private
    Chart: TTreemapCtrl;
    Feed: TChartCsvFeed;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ParentLinksFromKeys;
    procedure RootHasNoParent;
  end;

  TFlowLayoutTests = class(TTestCase)
  private
    function SvgOf(AChart: TChartBase): string;
  published
    procedure SankeyColumnsFollowLinks;
    procedure AlluvialColumnsFollowStages;
    procedure SvgExportContainsDocument;
    procedure FlowchartLevelsIgnoreLoops;
    procedure OrgChartRenders;
    procedure SankeyTreeRenders;
    procedure SequenceRenders;
    procedure HistogramBinsCoverData;
    procedure DensityRenders;
    procedure BubbleRenders;
    procedure PieRenders;
    procedure BoxPlotRenders;
    procedure FunnelRenders;
    procedure MindMapRenders;
    procedure SeriesChartsRender;
    procedure StackedBarSpan;
    procedure ScatterRenders;
    procedure VennRenders;
    procedure ChoroplethRenders;
    procedure ParetoRenders;
    procedure MarimekkoSparklineRender;
    procedure TornadoWaffleUpSetRender;
    procedure RenkoKagiRadialBarRender;
    procedure FanBlandAltmanTernaryRender;
    procedure SplomSmithRender;
    procedure WordCloudRender;
    procedure ContourControlChartRender;
    procedure HexbinTimelineRender;
    procedure PertCriticalPath;
  end;

implementation

{ TLongFormatTests }

procedure TLongFormatTests.SetUp;
begin
  Chart := TStreamGraphCtrl.Create(nil);
  Feed := TChartCsvFeed.Create(nil);
  Feed.Chart := Chart;
  Feed.Layout := dlLong;
  Feed.SeriesField := 'serie';
  Feed.StepField := 'etape';
  Feed.ValueFields.Text := 'val';
end;

procedure TLongFormatTests.TearDown;
begin
  Feed.Free;
  Chart.Free;
end;

procedure TLongFormatTests.PivotsToSeries;
begin
  Feed.LoadFromText('serie;etape;val'#10'A;1;10'#10'A;2;20'#10'B;1;5'#10'B;2;7');
  CheckEquals(2, Chart.ItemCount, 'une serie par valeur de serie');
  CheckEquals('A', Chart.ItemByIndex(0).Caption);
  CheckEquals(2, TStreamSeries(Chart.ItemByIndex(0)).DataCount);
  CheckEquals(20, TStreamSeries(Chart.ItemByIndex(0)).Data[1], 0.0001);
  CheckEquals(7, TStreamSeries(Chart.ItemByIndex(1)).Data[1], 0.0001);
end;

procedure TLongFormatTests.MissingStepKeepsSeriesAligned;
begin
  { B n'a pas d'etape 2 : les deux series doivent garder la meme longueur }
  Feed.LoadFromText('serie;etape;val'#10'A;1;10'#10'A;2;20'#10'B;1;5');
  CheckEquals(2, Chart.ItemCount);
  CheckEquals(TStreamSeries(Chart.ItemByIndex(0)).DataCount,
    TStreamSeries(Chart.ItemByIndex(1)).DataCount, 'series alignees');
end;

{ TTreeLayoutTests }

procedure TTreeLayoutTests.SetUp;
begin
  Chart := TTreemapCtrl.Create(nil);
  Feed := TChartCsvFeed.Create(nil);
  Feed.Chart := Chart;
  Feed.Layout := dlTree;
  Feed.KeyField := 'id';
  Feed.ParentField := 'parent';
  Feed.CaptionField := 'nom';
  Feed.ValueFields.Text := 'val';
  Feed.LoadFromText('id;parent;nom;val'#10'1;;Racine;0'#10'2;1;A;10'#10'3;1;B;20');
end;

procedure TTreeLayoutTests.TearDown;
begin
  Feed.Free;
  Chart.Free;
end;

procedure TTreeLayoutTests.ParentLinksFromKeys;
begin
  CheckEquals(3, Chart.ItemCount);
  CheckEquals(0, TTreeItem(Chart.ItemByIndex(1)).ParentIndex, 'A a pour parent la racine');
  CheckEquals(0, TTreeItem(Chart.ItemByIndex(2)).ParentIndex, 'B a pour parent la racine');
end;

procedure TTreeLayoutTests.RootHasNoParent;
begin
  CheckEquals(-1, TTreeItem(Chart.ItemByIndex(0)).ParentIndex);
end;

{ TFlowLayoutTests }

{ l'export SVG force un rendu complet (topologie + geometrie) ; le composant a besoin d'une fenetre
  parente (jamais affichee), sinon la VCL leve "Le controle n'a pas de fenetre parente" }
function TFlowLayoutTests.SvgOf(AChart: TChartBase): string;
var
  FileName: string;
  L: TStringList;
  Host: TForm;
begin
  FileName := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) + 'dergen_test.svg';
  Host := TForm.CreateNew(nil);
  try
    Host.SetBounds(0, 0, 400, 300);
    AChart.Parent := Host;
    AChart.SetBounds(0, 0, 400, 300);
    AChart.ExportSvg(FileName);
  finally
    AChart.Parent := nil;      { le composant appartient au test : il ne doit pas etre libere avec la fiche }
    Host.Free;
  end;
  L := TStringList.Create;
  try
    L.LoadFromFile(FileName);
    Result := L.Text;
  finally
    L.Free;
    DeleteFile(FileName);
  end;
end;

procedure TFlowLayoutTests.SankeyColumnsFollowLinks;
var
  C: TSankeyCtrl;
begin
  C := TSankeyCtrl.Create(nil);
  try
    C.AddItem('A');
    C.AddItem('B');
    C.AddItem('C');
    C.AddLink(0, 1, 5);
    C.AddLink(1, 2, 3);
    SvgOf(C);
    CheckEquals(3, C.ColumnCount, 'A -> B -> C : trois colonnes');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.AlluvialColumnsFollowStages;
var
  C: TAlluvialCtrl;
begin
  C := TAlluvialCtrl.Create(nil);
  try
    C.AddItem(0, 'A1');
    C.AddItem(0, 'A2');
    C.AddItem(1, 'B1');
    C.AddItem(2, 'C1');
    C.AddLink(0, 2, 4);
    C.AddLink(1, 2, 6);
    C.AddLink(2, 3, 10);
    SvgOf(C);
    CheckEquals(3, C.ColumnCount, 'trois etapes');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.SvgExportContainsDocument;
var
  C: TSankeyCtrl;
  S: string;
begin
  C := TSankeyCtrl.Create(nil);
  try
    C.AddItem('A');
    C.AddItem('B');
    C.AddLink(0, 1, 1);
    S := SvgOf(C);
    CheckTrue(Pos('<svg', S) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.FlowchartLevelsIgnoreLoops;
var
  C: TFlowchartCtrl;
begin
  C := TFlowchartCtrl.Create(nil);
  try
    C.AddItem(fkTerminator, 'A');
    C.AddItem(fkProcess, 'B');
    C.AddItem(fkDecision, 'C');
    C.AddLink(0, 1);
    C.AddLink(1, 2);
    C.AddLink(2, 1, 1, 'retour');
    SvgOf(C);
    CheckEquals(3, C.LevelCount, 'A -> B -> C avec retour C -> B : trois niveaux');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.OrgChartRenders;
var
  C: TOrgChartCtrl;
begin
  C := TOrgChartCtrl.Create(nil);
  try
    C.AddItem(-1, 1, 'Chef|Directeur');
    C.AddItem(0, 1, 'A');
    C.AddItem(0, 1, 'B');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.SankeyTreeRenders;
var
  C: TSankeyTreeCtrl;
begin
  C := TSankeyTreeCtrl.Create(nil);
  try
    C.AddItem(-1, 0, 'Total');
    C.AddItem(0, 3, 'A');
    C.AddItem(0, 5, 'B');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.SequenceRenders;
var
  C: TSequenceCtrl;
begin
  C := TSequenceCtrl.Create(nil);
  try
    C.AddItem('Client');
    C.AddItem('Serveur');
    C.AddMessage(0, 1, 'requete');
    C.AddMessage(1, 0, 'reponse', True);
    C.AddMessage(1, 1, 'traitement');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.HistogramBinsCoverData;
var
  C: THistogramCtrl;
  I: Integer;
begin
  C := THistogramCtrl.Create(nil);
  try
    for I := 0 to 99 do
      C.AddItem('A').AddData(I);
    C.BinWidth := 10;
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
    CheckEquals(10, C.BinCountUsed, '0..99 par classes de 10 : 10 classes');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.DensityRenders;
var
  C: TDensityCtrl;
  I: Integer;
begin
  C := TDensityCtrl.Create(nil);
  try
    for I := 1 to 30 do
      C.AddItem('A').AddData(I mod 7);
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.BubbleRenders;
var
  C: TBubbleCtrl;
begin
  C := TBubbleCtrl.Create(nil);
  try
    C.AddItem('S1').AddPoint(1, 2, 10, 'a');
    C.Items[0].AddPoint(3, 5, 40, 'b');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.SeriesChartsRender;
var
  L: TLineCtrl;
  B: TBarCtrl;
  A: TAreaCtrl;
begin
  L := TLineCtrl.Create(nil);
  B := TBarCtrl.Create(nil);
  A := TAreaCtrl.Create(nil);
  try
    L.StepLabels.Text := 'a'#10'b'#10'c';
    L.Smooth := True;
    L.AddItem('S').SetData([1, 2, 3]);
    L.AddItem('T').SetData([3, NaN, 1]);
    CheckTrue(Pos('<svg', SvgOf(L)) > 0, 'ligne');
    B.AddItem('S').SetData([1, 2, 3]);
    B.AddItem('T').SetData([3, 2, 1]);
    B.BarMode := bmPercent;
    CheckTrue(Pos('<svg', SvgOf(B)) > 0, 'barres 100 %');
    A.AddItem('S').SetData([1, 2, 3]);
    A.AddItem('T').SetData([3, 2, 1]);
    A.AreaMode := amStacked;
    CheckTrue(Pos('<svg', SvgOf(A)) > 0, 'aires empilees');
  finally
    A.Free;
    B.Free;
    L.Free;
  end;
end;

procedure TFlowLayoutTests.StackedBarSpan;
var
  B: TBarCtrl;
begin
  B := TBarCtrl.Create(nil);
  try
    B.AddItem('S').SetData([2, 4]);
    B.AddItem('T').SetData([3, 1]);
    B.BarMode := bmStacked;
    SvgOf(B);
    CheckTrue(B.EffectiveRangeMax >= 5, 'axe couvre le cumul (5)');
    CheckTrue(B.EffectiveRangeMin <= 0, 'axe commence a 0');
  finally
    B.Free;
  end;
end;

procedure TFlowLayoutTests.ScatterRenders;
var
  C: TScatterCtrl;
begin
  C := TScatterCtrl.Create(nil);
  try
    C.ShowTrend := True;
    C.AddItem('S').AddPoint(1, 2, 'a');
    C.Items[0].AddPoint(2, 4.1, 'b');
    C.Items[0].AddPoint(3, 5.9, 'c');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.VennRenders;
var
  C: TVennCtrl;
begin
  C := TVennCtrl.Create(nil);
  try
    C.AddRegion('A', 40);
    C.AddRegion('B', 30);
    C.AddRegion('C', 20);
    C.AddRegion('A & B', 10);
    C.AddRegion('A & B & C', 3);
    CheckEquals(3, C.ItemCount, 'ensembles');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.ChoroplethRenders;
var
  C: TChoroplethCtrl;
begin
  C := TChoroplethCtrl.Create(nil);
  try
    C.AddRegion('FRA', 68);
    C.AddRegion('Germany', 83);
    C.AddRegion('Atlantide', 1);
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.ParetoRenders;
var
  C: TParetoCtrl;
begin
  C := TParetoCtrl.Create(nil);
  try
    C.AddItem(10, 'B');
    C.AddItem(60, 'A');
    C.AddItem(30, 'C');
    CheckEquals(3, C.ItemCount, 'causes');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.MarimekkoSparklineRender;
var
  M: TMarimekkoCtrl;
  S: TSparklineCtrl;
begin
  M := TMarimekkoCtrl.Create(nil);
  S := TSparklineCtrl.Create(nil);
  try
    M.StepLabels.Add('X');
    M.StepLabels.Add('Y');
    M.AddItem('A').AddData(3);
    M.Items[0].AddData(1);
    M.AddItem('B').AddData(2);
    M.Items[1].AddData(0);
    CheckEquals(2, M.ItemCount, 'segments');
    CheckTrue(Pos('<svg', SvgOf(M)) > 0, 'Marimekko : svg');
    S.StepLabels.Add('1');
    S.StepLabels.Add('2');
    S.AddItem('s').AddData(1);
    S.Items[0].AddData(4);
    CheckTrue(Pos('<svg', SvgOf(S)) > 0, 'Sparkline : svg');
  finally
    S.Free;
    M.Free;
  end;
end;

procedure TFlowLayoutTests.HexbinTimelineRender;
var
  H: THexbinCtrl;
  T: TTimelineCtrl;
  I: Integer;
begin
  H := THexbinCtrl.Create(nil);
  T := TTimelineCtrl.Create(nil);
  try
    with H.AddItem('P') do
      for I := 0 to 49 do
        AddPoint(I mod 10, I div 5);
    CheckTrue(Pos('<svg', SvgOf(H)) > 0, 'Hexbin : svg');
    T.AddItem(40000, 0, 'Jalon');
    T.AddItem(40010, 40050, 'Phase');
    T.AddItem(40012, 0, 'Autre jalon');
    CheckEquals(3, T.ItemCount, 'evenements');
    CheckTrue(Pos('<svg', SvgOf(T)) > 0, 'Timeline : svg');
  finally
    T.Free;
    H.Free;
  end;
end;

procedure TFlowLayoutTests.PertCriticalPath;
var
  C: TPertCtrl;
  A, B, D, E: Integer;
begin
  C := TPertCtrl.Create(nil);
  try
    A := C.AddItem('A', 3).Index;
    B := C.AddItem('B', 5).Index;
    D := C.AddItem('C', 4).Index;
    E := C.AddItem('D', 2).Index;
    C.AddLink(A, B);
    C.AddLink(A, D);
    C.AddLink(B, E);
    C.AddLink(D, E);
    CheckEquals(10, C.ProjectDuration, 0.001, 'duree du projet');
    CheckTrue(C.IsCritical(B), 'B critique');
    CheckFalse(C.IsCritical(D), 'C non critique');
    CheckEquals(1, C.Slack(D), 0.001, 'marge de C');
    CheckFalse(C.HasCycle, 'pas de cycle');
    C.AddLink(E, A);
    CheckTrue(C.HasCycle, 'cycle detecte');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.PieRenders;
var
  C: TPieCtrl;
begin
  C := TPieCtrl.Create(nil);
  try
    C.InnerRadius := 40;
    C.AddItem(60, 'A');
    C.AddItem(30, 'B');
    C.AddItem(2, 'C');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.BoxPlotRenders;
var
  C: TBoxPlotCtrl;
  I: Integer;
begin
  C := TBoxPlotCtrl.Create(nil);
  try
    C.AddItem('G');
    for I := 1 to 20 do
      C.Items[0].AddData(I);
    C.Items[0].AddData(90);
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.FunnelRenders;
var
  C: TFunnelCtrl;
begin
  C := TFunnelCtrl.Create(nil);
  try
    C.AddItem(100, 'Haut');
    C.AddItem(40, 'Milieu');
    C.AddItem(5, 'Bas');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.MindMapRenders;
var
  C: TMindMapCtrl;
  R, B: Integer;
begin
  C := TMindMapCtrl.Create(nil);
  try
    R := C.AddItem(-1, 1, 'Centre').Index;
    B := C.AddItem(R, 1, 'A').Index;
    C.AddItem(B, 1, 'A1');
    C.AddItem(B, 1, 'A2');
    C.AddItem(R, 1, 'B');
    C.AddItem(R, 1, 'C');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg (racine unique)');
    C.LevelLimit := 1;
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg (niveau limite)');
    C.ClearItems;
    C.AddItem(-1, 1, 'X');
    C.AddItem(-1, 1, 'Y');
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'balise svg (plusieurs racines)');
  finally
    C.Free;
  end;
end;

procedure TFlowLayoutTests.RenkoKagiRadialBarRender;
var
  R: TRenkoCtrl;
  K: TKagiCtrl;
  B: TRadialBarCtrl;
  I: Integer;
begin
  R := TRenkoCtrl.Create(nil);
  K := TKagiCtrl.Create(nil);
  B := TRadialBarCtrl.Create(nil);
  try
    for I := 0 to 29 do
    begin
      R.AddItem(100 + 10 * Sin(I / 3), 'J' + IntToStr(I));
      K.AddItem(100 + 10 * Sin(I / 3), 'J' + IntToStr(I));
    end;
    R.BrickSize := 2;
    K.BrickSize := 4;
    CheckTrue(Pos('<svg', SvgOf(R)) > 0, 'Renko : svg');
    CheckTrue(Pos('<svg', SvgOf(K)) > 0, 'Kagi : svg');
    R.Orientation := coHorizontal;
    CheckTrue(Pos('<svg', SvgOf(R)) > 0, 'Renko horizontal : svg');
    B.AddItem(70, 'A');
    B.AddItem(40, 'B');
    CheckTrue(Pos('<svg', SvgOf(B)) > 0, 'RadialBar : svg');
    B.Orientation := coHorizontal;
    B.SweepAngle := 360;
    CheckTrue(Pos('<svg', SvgOf(B)) > 0, 'RadialBar horizontal : svg');
  finally
    B.Free;
    K.Free;
    R.Free;
  end;
end;

procedure TFlowLayoutTests.FanBlandAltmanTernaryRender;
var
  F: TFanChartCtrl;
  B: TBlandAltmanCtrl;
  T: TTernaryCtrl;
  S: TScatterSeries;
  Q: TBubbleSeries;
  I: Integer;
begin
  F := TFanChartCtrl.Create(nil);
  B := TBlandAltmanCtrl.Create(nil);
  T := TTernaryCtrl.Create(nil);
  try
    F.AddItem('Prevision');
    F.AddItem('Bas');
    F.AddItem('Haut');
    for I := 0 to 5 do
    begin
      F.StepLabels.Add('M' + IntToStr(I));
      F.Items[0].AddData(10 + I);
      F.Items[1].AddData(8 + I);
      F.Items[2].AddData(12 + I);
    end;
    CheckTrue(Pos('<svg', SvgOf(F)) > 0, 'FanChart : svg');
    F.Smooth := False;
    F.Orientation := coHorizontal;
    CheckTrue(Pos('<svg', SvgOf(F)) > 0, 'FanChart horizontal : svg');
    S := B.AddItem('Patients');
    for I := 0 to 9 do
      S.AddPoint(50 + I * 3, 49 + I * 3 + (I mod 3));
    CheckTrue(Pos('<svg', SvgOf(B)) > 0, 'BlandAltman : svg');
    B.Relative := True;
    CheckTrue(Pos('<svg', SvgOf(B)) > 0, 'BlandAltman relatif : svg');
    Q := T.AddItem('Sols');
    Q.AddPoint(60, 30, 10);
    Q.AddPoint(20, 30, 50);
    Q.AddPoint(0, 0, 0);
    CheckTrue(Pos('<svg', SvgOf(T)) > 0, 'Ternary : svg');
    T.Orientation := coHorizontal;
    CheckTrue(Pos('<svg', SvgOf(T)) > 0, 'Ternary horizontal : svg');
  finally
    T.Free;
    B.Free;
    F.Free;
  end;
end;

procedure TFlowLayoutTests.SplomSmithRender;
var
  P: TSplomCtrl;
  M: TSmithCtrl;
  S: TScatterSeries;
  I: Integer;
begin
  P := TSplomCtrl.Create(nil);
  M := TSmithCtrl.Create(nil);
  try
    P.AddAxis('X');
    P.AddAxis('Y');
    P.AddAxis('Z');
    for I := 0 to 9 do
      P.AddItem('P' + IntToStr(I)).SetData([I, (I * I) mod 7, 10 - I]);
    CheckTrue(Pos('<svg', SvgOf(P)) > 0, 'Splom : svg');
    P.ColorMode := pcByAxis;
    P.Orientation := coHorizontal;
    CheckTrue(Pos('<svg', SvgOf(P)) > 0, 'Splom colore / transpose : svg');
    S := M.AddItem('S11');
    for I := 0 to 9 do
      S.AddPoint(1 + I * 0.2, 0.5 * I - 2);
    CheckTrue(Pos('<svg', SvgOf(M)) > 0, 'Smith : svg');
    M.InputMode := siReflection;
    M.Orientation := coVertical;
    CheckTrue(Pos('<svg', SvgOf(M)) > 0, 'Smith reflexion / tourne : svg');
  finally
    M.Free;
    P.Free;
  end;
end;

procedure TFlowLayoutTests.WordCloudRender;
var
  W: TWordCloudCtrl;
  I: Integer;
begin
  W := TWordCloudCtrl.Create(nil);
  try
    for I := 1 to 25 do
      W.AddItem(I * 4, 'mot' + IntToStr(I));
    CheckTrue(Pos('<svg', SvgOf(W)) > 0, 'WordCloud : svg');
    CheckTrue(Pos('mot25', SvgOf(W)) > 0, 'WordCloud : mot principal place');
  finally
    W.Free;
  end;
end;

procedure TFlowLayoutTests.TornadoWaffleUpSetRender;
var
  T: TTornadoCtrl;
  W: TWaffleCtrl;
  U: TUpSetCtrl;
begin
  T := TTornadoCtrl.Create(nil);
  W := TWaffleCtrl.Create(nil);
  U := TUpSetCtrl.Create(nil);
  try
    T.StepLabels.Add('0-9');
    T.StepLabels.Add('10-19');
    T.AddItem('H').SetData([3, 4]);
    T.AddItem('F').SetData([2, 5]);
    CheckTrue(Pos('<svg', SvgOf(T)) > 0, 'Tornado : svg');
    T.Mode := tmTornado;
    T.BaseValue := 3;
    CheckTrue(Pos('<svg', SvgOf(T)) > 0, 'Tornado (sensibilite) : svg');
    W.AddItem(60, 'A');
    W.AddItem(30, 'B');
    W.AddItem(10, 'C');
    CheckTrue(Pos('<svg', SvgOf(W)) > 0, 'Waffle : svg');
    U.AddItem(5, 'A');
    U.AddItem(3, 'B');
    U.AddItem(2, 'A+B');
    CheckTrue(Pos('<svg', SvgOf(U)) > 0, 'UpSet : svg');
  finally
    U.Free;
    W.Free;
    T.Free;
  end;
end;

procedure TFlowLayoutTests.ContourControlChartRender;
var
  C: TContourCtrl;
  K: TControlChartCtrl;
  S: TScatterSeries;
  I: Integer;
begin
  C := TContourCtrl.Create(nil);
  K := TControlChartCtrl.Create(nil);
  try
    S := C.AddItem('p');
    for I := 0 to 99 do
      S.AddPoint(I mod 10 + (I div 10) * 0.1, (I div 10) + (I mod 7) * 0.2);
    CheckTrue(Pos('<svg', SvgOf(C)) > 0, 'Contour : svg');
    K.AddItem('m');
    for I := 0 to 19 do
    begin
      K.StepLabels.Add(IntToStr(I));
      K.Items[0].AddData(10 + (I mod 3) * 0.1);
    end;
    K.Items[0].AddData(15);
    K.StepLabels.Add('x');
    CheckTrue(Pos('<svg', SvgOf(K)) > 0, 'ControlChart : svg');
  finally
    K.Free;
    C.Free;
  end;
end;

initialization
  RegisterTest('Layout', TLongFormatTests.Suite);
  RegisterTest('Layout', TTreeLayoutTests.Suite);
  RegisterTest('Layout', TFlowLayoutTests.Suite);

end.
