 {******************************************************************************
 * Dergen.Chart.Demo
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
program Dergen.Chart.Demo;

{ Projet de demonstration VCL (Delphi 10.2) : un exemple de chaque diagramme.
  Les unites sont referencees directement (pas besoin d'installer le package) ;
  les icones (.dcr) sont portees par le package de conception (Dergen.Chart.Design). }





uses
  Vcl.Forms,
  Dergen.Chart.Render in '..\Sources\Dergen.Chart.Render.pas',
  Dergen.Chart.Render.GDIPlus in '..\Sources\Dergen.Chart.Render.GDIPlus.pas',
  Dergen.Chart.Render.GDIText in '..\Sources\Dergen.Chart.Render.GDIText.pas',
  Dergen.Chart.Render.GDI in '..\Sources\Dergen.Chart.Render.GDI.pas',
  Dergen.Chart.Render.Mirror in '..\Sources\Dergen.Chart.Render.Mirror.pas',
  Dergen.Chart.Render.SvgDoc in '..\Sources\Dergen.Chart.Render.SvgDoc.pas',
  Dergen.Chart.Render.OpenGL in '..\Sources\Dergen.Chart.Render.OpenGL.pas',
  Dergen.Chart.Render.Direct2D in '..\Sources\Dergen.Chart.Render.Direct2D.pas',
  Dergen.Chart.Render.Vulkan in '..\Sources\Dergen.Chart.Render.Vulkan.pas',
  Dergen.Chart.Base in '..\Sources\Dergen.Chart.Base.pas',
  Dergen.Chart.Palette in '..\Sources\Dergen.Chart.Palette.pas',
  Dergen.Chart.Animation in '..\Sources\Dergen.Chart.Animation.pas',
  Dergen.Chart.Export in '..\Sources\Dergen.Chart.Export.pas',
  Dergen.Chart.Struct in '..\Sources\Dergen.Chart.Struct.pas',
  Dergen.Chart.Flow in '..\Sources\Dergen.Chart.Flow.pas',
  Dergen.Chart.Radar in '..\Sources\Dergen.Chart.Radar.pas',
  Dergen.Chart.Polar in '..\Sources\Dergen.Chart.Polar.pas',
  Dergen.Chart.Voronoi in '..\Sources\Dergen.Chart.Voronoi.pas',
  Dergen.Chart.WindRose in '..\Sources\Dergen.Chart.WindRose.pas',
  Dergen.Chart.Dendrogram in '..\Sources\Dergen.Chart.Dendrogram.pas',
  Dergen.Chart.Sunburst in '..\Sources\Dergen.Chart.Sunburst.pas',
  Dergen.Chart.Network in '..\Sources\Dergen.Chart.Network.pas',
  Dergen.Chart.Chord in '..\Sources\Dergen.Chart.Chord.pas',
  Dergen.Chart.Spider in '..\Sources\Dergen.Chart.Spider.pas',
  Dergen.Chart.Treemap in '..\Sources\Dergen.Chart.Treemap.pas',
  Dergen.Chart.Icicle in '..\Sources\Dergen.Chart.Icicle.pas',
  Dergen.Chart.ArcDiagram in '..\Sources\Dergen.Chart.ArcDiagram.pas',
  Dergen.Chart.Cartesian in '..\Sources\Dergen.Chart.Cartesian.pas',
  Dergen.Chart.Waterfall in '..\Sources\Dergen.Chart.Waterfall.pas',
  Dergen.Chart.Lollipop in '..\Sources\Dergen.Chart.Lollipop.pas',
  Dergen.Chart.Bump in '..\Sources\Dergen.Chart.Bump.pas',
  Dergen.Chart.Gantt in '..\Sources\Dergen.Chart.Gantt.pas',
  Dergen.Chart.Beeswarm in '..\Sources\Dergen.Chart.Beeswarm.pas',
  Dergen.Chart.Alluvial in '..\Sources\Dergen.Chart.Alluvial.pas',
  Dergen.Chart.Gauge in '..\Sources\Dergen.Chart.Gauge.pas',
  Dergen.Chart.Bullet in '..\Sources\Dergen.Chart.Bullet.pas',
  Dergen.Chart.Heatmap in '..\Sources\Dergen.Chart.Heatmap.pas',
  Dergen.Chart.CalendarHeatmap in '..\Sources\Dergen.Chart.CalendarHeatmap.pas',
  Dergen.Chart.Candlestick in '..\Sources\Dergen.Chart.Candlestick.pas',
  Dergen.Chart.Stats in '..\Sources\Dergen.Chart.Stats.pas',
  Dergen.Chart.Violin in '..\Sources\Dergen.Chart.Violin.pas',
  Dergen.Chart.Ridgeline in '..\Sources\Dergen.Chart.Ridgeline.pas',
  Dergen.Chart.Spectrogram in '..\Sources\Dergen.Chart.Spectrogram.pas',
  Dergen.Chart.Dumbbell in '..\Sources\Dergen.Chart.Dumbbell.pas',
  Dergen.Chart.StreamGraph in '..\Sources\Dergen.Chart.StreamGraph.pas',
  Dergen.Chart.CirclePacking in '..\Sources\Dergen.Chart.CirclePacking.pas',
  Dergen.Chart.ParallelCoords in '..\Sources\Dergen.Chart.ParallelCoords.pas',
  Dergen.Chart.Sankey in '..\Sources\Dergen.Chart.Sankey.pas',
  Dergen.Chart.Horizon in '..\Sources\Dergen.Chart.Horizon.pas',
  Dergen.Chart.SankeyTree in '..\Sources\Dergen.Chart.SankeyTree.pas',
  Dergen.Chart.OrgChart in '..\Sources\Dergen.Chart.OrgChart.pas',
  Dergen.Chart.Flowchart in '..\Sources\Dergen.Chart.Flowchart.pas',
  Dergen.Chart.Sequence in '..\Sources\Dergen.Chart.Sequence.pas',
  Dergen.Chart.XY in '..\Sources\Dergen.Chart.XY.pas',
  Dergen.Chart.Histogram in '..\Sources\Dergen.Chart.Histogram.pas',
  Dergen.Chart.Density in '..\Sources\Dergen.Chart.Density.pas',
  Dergen.Chart.Bubble in '..\Sources\Dergen.Chart.Bubble.pas',
  Dergen.Chart.Pie in '..\Sources\Dergen.Chart.Pie.pas',
  Dergen.Chart.BoxPlot in '..\Sources\Dergen.Chart.BoxPlot.pas',
  Dergen.Chart.Funnel in '..\Sources\Dergen.Chart.Funnel.pas',
  Dergen.Chart.MindMap in '..\Sources\Dergen.Chart.MindMap.pas',
  Dergen.Chart.Series in '..\Sources\Dergen.Chart.Series.pas',
  Dergen.Chart.Line in '..\Sources\Dergen.Chart.Line.pas',
  Dergen.Chart.Bar in '..\Sources\Dergen.Chart.Bar.pas',
  Dergen.Chart.Area in '..\Sources\Dergen.Chart.Area.pas',
  Dergen.Chart.Scatter in '..\Sources\Dergen.Chart.Scatter.pas',
  Dergen.Chart.Venn in '..\Sources\Dergen.Chart.Venn.pas',
  Dergen.Chart.GeoData in '..\Sources\Dergen.Chart.GeoData.pas',
  Dergen.Chart.Choropleth in '..\Sources\Dergen.Chart.Choropleth.pas',
  Dergen.Chart.Pareto in '..\Sources\Dergen.Chart.Pareto.pas',
  Dergen.Chart.Marimekko in '..\Sources\Dergen.Chart.Marimekko.pas',
  Dergen.Chart.Sparkline in '..\Sources\Dergen.Chart.Sparkline.pas',
  Dergen.Chart.Hexbin in '..\Sources\Dergen.Chart.Hexbin.pas',
  Dergen.Chart.Timeline in '..\Sources\Dergen.Chart.Timeline.pas',
  Dergen.Chart.Pert in '..\Sources\Dergen.Chart.Pert.pas',
  Dergen.Chart.Tornado in '..\Sources\Dergen.Chart.Tornado.pas',
  Dergen.Chart.Waffle in '..\Sources\Dergen.Chart.Waffle.pas',
  Dergen.Chart.UpSet in '..\Sources\Dergen.Chart.UpSet.pas',
  Dergen.Chart.Contour in '..\Sources\Dergen.Chart.Contour.pas',
  Dergen.Chart.ControlChart in '..\Sources\Dergen.Chart.ControlChart.pas',
  Dergen.Chart.Renko in '..\Sources\Dergen.Chart.Renko.pas',
  Dergen.Chart.Kagi in '..\Sources\Dergen.Chart.Kagi.pas',
  Dergen.Chart.RadialBar in '..\Sources\Dergen.Chart.RadialBar.pas',
  Dergen.Chart.FanChart in '..\Sources\Dergen.Chart.FanChart.pas',
  Dergen.Chart.BlandAltman in '..\Sources\Dergen.Chart.BlandAltman.pas',
  Dergen.Chart.Ternary in '..\Sources\Dergen.Chart.Ternary.pas',
  Dergen.Chart.Splom in '..\Sources\Dergen.Chart.Splom.pas',
  Dergen.Chart.Smith in '..\Sources\Dergen.Chart.Smith.pas',
  Dergen.Chart.WordCloud in '..\Sources\Dergen.Chart.WordCloud.pas',
  Dergen.Chart.Data in '..\Sources\Dergen.Chart.Data.pas',
  Dergen.Chart.Data.Docs in '..\Sources\Dergen.Chart.Data.Docs.pas',
  Dergen.Chart.Demo.Files in 'Dergen.Chart.Demo.Files.pas',
  Dergen.Chart.Demo.Main in 'Dergen.Chart.Demo.Main.pas' {DemoForm},
  Vcl.Themes,
  Vcl.Styles;

{$R *.res}
{$R '..\Ressources\Dergen.Chart.Icons.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;

//  if not TStyleManager.TrySetStyle('Obsidian', False) then   // déjà enregistré par l'IDE ?
//  begin
//    TStyleManager.LoadFromResource(HInstance, 'OBSIDIAN', 'VCLSTYLE');
//    TStyleManager.TrySetStyle('Obsidian');
//  end;

  Application.CreateForm(TDemoForm, DemoForm);
  Application.Run;
end.
