{******************************************************************************
 * Dergen.Chart.Register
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
unit Dergen.Chart.Register;

{ Package de conception (designtime) : enregistre tous les composants dans l'onglet "Charts"
  de la palette et porte leurs icones (.dcr). Les unites des composants ne referencent
  ni Register ni les ressources d'icones : elles restent utilisables en runtime seul. }

interface

procedure Register;

implementation

{$R 'Ressources\Dergen.Chart.Data.dcr'}
{$R 'Ressources\Dergen.Chart.FireDAC.dcr'}
{$R 'Ressources\Dergen.Chart.Csv.dcr'}
{$R 'Ressources\Dergen.Chart.Json.dcr'}
{$R 'Ressources\Dergen.Chart.Xml.dcr'}
{$R 'Ressources\Dergen.Chart.Radar.dcr'}
{$R 'Ressources\Dergen.Chart.Polar.dcr'}
{$R 'Ressources\Dergen.Chart.Voronoi.dcr'}
{$R 'Ressources\Dergen.Chart.WindRose.dcr'}
{$R 'Ressources\Dergen.Chart.Dendrogram.dcr'}
{$R 'Ressources\Dergen.Chart.Sunburst.dcr'}
{$R 'Ressources\Dergen.Chart.Network.dcr'}
{$R 'Ressources\Dergen.Chart.Chord.dcr'}
{$R 'Ressources\Dergen.Chart.Spider.dcr'}
{$R 'Ressources\Dergen.Chart.Treemap.dcr'}
{$R 'Ressources\Dergen.Chart.Icicle.dcr'}
{$R 'Ressources\Dergen.Chart.ArcDiagram.dcr'}
{$R 'Ressources\Dergen.Chart.Waterfall.dcr'}
{$R 'Ressources\Dergen.Chart.Lollipop.dcr'}
{$R 'Ressources\Dergen.Chart.Bump.dcr'}
{$R 'Ressources\Dergen.Chart.Gantt.dcr'}
{$R 'Ressources\Dergen.Chart.Beeswarm.dcr'}
{$R 'Ressources\Dergen.Chart.Alluvial.dcr'}
{$R 'Ressources\Dergen.Chart.Gauge.dcr'}
{$R 'Ressources\Dergen.Chart.Bullet.dcr'}
{$R 'Ressources\Dergen.Chart.Heatmap.dcr'}
{$R 'Ressources\Dergen.Chart.CalendarHeatmap.dcr'}
{$R 'Ressources\Dergen.Chart.Candlestick.dcr'}
{$R 'Ressources\Dergen.Chart.Violin.dcr'}
{$R 'Ressources\Dergen.Chart.Ridgeline.dcr'}
{$R 'Ressources\Dergen.Chart.Spectrogram.dcr'}
{$R 'Ressources\Dergen.Chart.Dumbbell.dcr'}
{$R 'Ressources\Dergen.Chart.StreamGraph.dcr'}
{$R 'Ressources\Dergen.Chart.CirclePacking.dcr'}
{$R 'Ressources\Dergen.Chart.ParallelCoords.dcr'}
{$R 'Ressources\Dergen.Chart.Sankey.dcr'}
{$R 'Ressources\Dergen.Chart.Horizon.dcr'}
{$R 'Ressources\Dergen.Chart.SankeyTree.dcr'}
{$R 'Ressources\Dergen.Chart.OrgChart.dcr'}
{$R 'Ressources\Dergen.Chart.Flowchart.dcr'}
{$R 'Ressources\Dergen.Chart.Sequence.dcr'}
{$R 'Ressources\Dergen.Chart.Histogram.dcr'}
{$R 'Ressources\Dergen.Chart.Density.dcr'}
{$R 'Ressources\Dergen.Chart.Bubble.dcr'}
{$R 'Ressources\Dergen.Chart.Pie.dcr'}
{$R 'Ressources\Dergen.Chart.BoxPlot.dcr'}
{$R 'Ressources\Dergen.Chart.Funnel.dcr'}
{$R 'Ressources\Dergen.Chart.MindMap.dcr'}
{$R 'Ressources\Dergen.Chart.Line.dcr'}
{$R 'Ressources\Dergen.Chart.Bar.dcr'}
{$R 'Ressources\Dergen.Chart.Area.dcr'}
{$R 'Ressources\Dergen.Chart.Scatter.dcr'}
{$R 'Ressources\Dergen.Chart.Venn.dcr'}
{$R 'Ressources\Dergen.Chart.Choropleth.dcr'}
{$R 'Ressources\Dergen.Chart.Pareto.dcr'}
{$R 'Ressources\Dergen.Chart.Marimekko.dcr'}
{$R 'Ressources\Dergen.Chart.Sparkline.dcr'}
{$R 'Ressources\Dergen.Chart.Hexbin.dcr'}
{$R 'Ressources\Dergen.Chart.Timeline.dcr'}
{$R 'Ressources\Dergen.Chart.Pert.dcr'}
{$R 'Ressources\Dergen.Chart.Tornado.dcr'}
{$R 'Ressources\Dergen.Chart.Waffle.dcr'}
{$R 'Ressources\Dergen.Chart.UpSet.dcr'}
{$R 'Ressources\Dergen.Chart.Contour.dcr'}
{$R 'Ressources\Dergen.Chart.ControlChart.dcr'}
{$R 'Ressources\Dergen.Chart.Renko.dcr'}
{$R 'Ressources\Dergen.Chart.Kagi.dcr'}
{$R 'Ressources\Dergen.Chart.RadialBar.dcr'}
{$R 'Ressources\Dergen.Chart.FanChart.dcr'}
{$R 'Ressources\Dergen.Chart.BlandAltman.dcr'}
{$R 'Ressources\Dergen.Chart.Ternary.dcr'}
{$R 'Ressources\Dergen.Chart.Splom.dcr'}
{$R 'Ressources\Dergen.Chart.Smith.dcr'}
{$R 'Ressources\Dergen.Chart.WordCloud.dcr'}

uses
  System.Classes,
  Dergen.Chart.Data, Dergen.Chart.Data.Docs, Dergen.Chart.FireDAC,
  Dergen.Chart.Radar,
  Dergen.Chart.Polar,
  Dergen.Chart.Voronoi,
  Dergen.Chart.WindRose,
  Dergen.Chart.Dendrogram,
  Dergen.Chart.Sunburst,
  Dergen.Chart.Network,
  Dergen.Chart.Chord,
  Dergen.Chart.Spider,
  Dergen.Chart.Treemap,
  Dergen.Chart.Icicle,
  Dergen.Chart.ArcDiagram,
  Dergen.Chart.Waterfall,
  Dergen.Chart.Lollipop,
  Dergen.Chart.Bump,
  Dergen.Chart.Gantt,
  Dergen.Chart.Beeswarm,
  Dergen.Chart.Alluvial,
  Dergen.Chart.Gauge,
  Dergen.Chart.Bullet,
  Dergen.Chart.Heatmap,
  Dergen.Chart.CalendarHeatmap,
  Dergen.Chart.Candlestick,
  Dergen.Chart.Violin,
  Dergen.Chart.Ridgeline,
  Dergen.Chart.Spectrogram,
  Dergen.Chart.Dumbbell,
  Dergen.Chart.StreamGraph,
  Dergen.Chart.CirclePacking,
  Dergen.Chart.ParallelCoords,
  Dergen.Chart.Sankey,
  Dergen.Chart.Horizon,
  Dergen.Chart.SankeyTree,
  Dergen.Chart.OrgChart,
  Dergen.Chart.Flowchart,
  Dergen.Chart.Sequence,
  Dergen.Chart.XY,
  Dergen.Chart.Histogram,
  Dergen.Chart.Density,
  Dergen.Chart.Bubble,
  Dergen.Chart.Pie,
  Dergen.Chart.BoxPlot,
  Dergen.Chart.Funnel,
  Dergen.Chart.MindMap,
  Dergen.Chart.Line,
  Dergen.Chart.Bar,
  Dergen.Chart.Area,
  Dergen.Chart.Scatter,
  Dergen.Chart.Venn,
  Dergen.Chart.Choropleth,
  Dergen.Chart.Pareto,
  Dergen.Chart.Marimekko,
  Dergen.Chart.Sparkline,
  Dergen.Chart.Hexbin,
  Dergen.Chart.Timeline,
  Dergen.Chart.Pert,
  Dergen.Chart.Tornado,
  Dergen.Chart.Waffle,
  Dergen.Chart.UpSet,
  Dergen.Chart.Contour,
  Dergen.Chart.ControlChart,
  Dergen.Chart.Renko,
  Dergen.Chart.Kagi,
  Dergen.Chart.RadialBar,
  Dergen.Chart.FanChart,
  Dergen.Chart.BlandAltman,
  Dergen.Chart.Ternary,
  Dergen.Chart.Splom,
  Dergen.Chart.Smith,
  Dergen.Chart.WordCloud;

procedure Register;
begin
  RegisterComponents('Charts Data', [TChartDataFeed, TChartFireDAC, TChartCsvFeed, TChartJsonFeed,
    TChartXmlFeed]);
  RegisterComponents('Charts', [
    TRadarCtrl,
    TPolarCtrl,
    TVoronoiCtrl,
    TWindRoseCtrl,
    TDendrogramCtrl,
    TSunburstCtrl,
    TNetworkCtrl,
    TChordCtrl,
    TSpiderCtrl,
    TTreemapCtrl,
    TIcicleCtrl,
    TArcDiagramCtrl,
    TWaterfallCtrl,
    TLollipopCtrl,
    TBumpCtrl,
    TGanttCtrl,
    TBeeswarmCtrl,
    TAlluvialCtrl,
    TGaugeCtrl,
    TBulletCtrl,
    THeatmapCtrl,
    TCalendarHeatmapCtrl,
    TCandlestickCtrl,
    TViolinCtrl,
    TRidgelineCtrl,
    TSpectrogramCtrl,
    TDumbbellCtrl,
    TStreamGraphCtrl,
    TCirclePackingCtrl,
    TParallelCoordsCtrl,
    TSankeyCtrl,
    THorizonCtrl,
    TSankeyTreeCtrl,
    TOrgChartCtrl,
    TFlowchartCtrl,
    TSequenceCtrl,
    THistogramCtrl,
    TDensityCtrl,
    TBubbleCtrl,
    TPieCtrl,
    TBoxPlotCtrl,
    TFunnelCtrl,
    TMindMapCtrl,
    TLineCtrl,
    TBarCtrl,
    TAreaCtrl,
    TScatterCtrl,
    TVennCtrl,
    TChoroplethCtrl,
    TParetoCtrl,
    TMarimekkoCtrl,
    TSparklineCtrl,
    THexbinCtrl,
    TTimelineCtrl,
    TPertCtrl,
    TTornadoCtrl,
    TWaffleCtrl,
    TUpSetCtrl,
    TContourCtrl,
    TControlChartCtrl,
    TRenkoCtrl,
    TKagiCtrl,
    TRadialBarCtrl,
    TFanChartCtrl,
    TBlandAltmanCtrl,
    TTernaryCtrl,
    TSplomCtrl,
    TSmithCtrl,
    TWordCloudCtrl]);
end;

end.
