# Tableau d'API (genere par gen_api_table.py)

| Composant | Unité | Base | AddItem | AddData (éléments) | AddLink | Orientation |
|---|---|---|---|---|---|---|
| TAlluvialCtrl | Alluvial | TFlowChart | AStage: Integer; ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| TArcDiagramCtrl | ArcDiagram | TGraphChart | ACaption: string = ''; AColor: TColor = clNone |  | oui | oui |
| TAreaCtrl | Area | TSeriesChart | (herite) | oui |  | oui |
| TBarCtrl | Bar | TSeriesChart | (herite) | oui |  | oui |
| TBeeswarmCtrl | Beeswarm | TCartesianChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TBlandAltmanCtrl | BlandAltman | TXYChart | ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TBoxPlotCtrl | BoxPlot | TCartesianChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TBubbleCtrl | Bubble | TXYChart | ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TBulletCtrl | Bullet | TCartesianChart | AValue, ATarget: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TBumpCtrl | Bump | TCartesianChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TCalendarHeatmapCtrl | CalendarHeatmap | TChartBase | ADate: TDateTime; AValue: Double = 1; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TCandlestickCtrl | Candlestick | TCartesianChart | AOpen, AHigh, ALow, AClose: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TChordCtrl | Chord | TGraphChart | ACaption: string = ''; AColor: TColor = clNone |  | oui |  |
| TChoroplethCtrl | Choropleth | TChartBase | ARegion: string; AValue: Double; AColor: TColor = clNone |  |  |  |
| TCirclePackingCtrl | CirclePacking | TTreeChart | ACaption, AColor |  |  |  |
| TContourCtrl | Contour | TXYChart | ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TControlChartCtrl | ControlChart | TSeriesChart | (herite) | oui |  | oui |
| TDendrogramCtrl | Dendrogram | TTreeChart | ACaption, AColor |  |  |  |
| TDensityCtrl | Density | TXYChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TDumbbellCtrl | Dumbbell | TCartesianChart | AFrom, ATo: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TFanChartCtrl | FanChart | TSeriesChart | (herite) | oui |  | oui |
| TFlowchartCtrl | Flowchart | TGraphChart | AKind: TFlowchartKind; ACaption: string; AColor: TColor = clNone |  | oui | oui |
| TFunnelCtrl | Funnel | TChartBase | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TGanttCtrl | Gantt | TCartesianChart | AStart, AFinish: TDateTime; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TGaugeCtrl | Gauge | TAngularChart | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| THeatmapCtrl | Heatmap | TChartBase | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| THexbinCtrl | Hexbin | TXYChart | ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| THistogramCtrl | Histogram | TCartesianChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| THorizonCtrl | Horizon | TChartBase | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TIcicleCtrl | Icicle | TTreeChart | ACaption, AColor |  |  | oui |
| TLineCtrl | Line | TSeriesChart | (herite) | oui |  | oui |
| TLollipopCtrl | Lollipop | TCartesianChart | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TMarimekkoCtrl | Marimekko | TChartBase | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TMindMapCtrl | MindMap | TTreeChart | ACaption, AColor |  |  | oui |
| TNetworkCtrl | Network | TGraphChart | ASize: Double = 1; ACaption: string = ''; AColor: TColor = clNone |  | oui |  |
| TOrgChartCtrl | OrgChart | TTreeChart | ACaption, AColor |  |  | oui |
| TParallelCoordsCtrl | ParallelCoords | TChartBase | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TParetoCtrl | Pareto | TCartesianChart | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TPertCtrl | Pert | TGraphChart | ACaption: string; ADuration: Double; AColor: TColor = clNone |  | oui | oui |
| TPieCtrl | Pie | TAngularChart | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| TPolarCtrl | Polar | TRadialChart | ACaption: string = ''; AColor: TColor = clNone | oui |  |  |
| TRadarCtrl | Radar | TRadialChart | AAngle, ARadius: Double; ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| TRadialBarCtrl | RadialBar | TChartBase | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TRenkoCtrl | Renko | TCartesianChart | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TRidgelineCtrl | Ridgeline | TCartesianChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TSankeyCtrl | Sankey | TFlowChart | ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| TSankeyTreeCtrl | SankeyTree | TTreeChart | ACaption, AColor |  |  | oui |
| TScatterCtrl | Scatter | TXYChart | ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TSequenceCtrl | Sequence | TGraphChart | ACaption: string; AColor: TColor = clNone |  | oui | oui |
| TSmithCtrl | Smith | TChartBase | ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TSparklineCtrl | Sparkline | TSeriesChart | (herite) | oui |  | oui |
| TSpectrogramCtrl | Spectrogram | TChartBase | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TSpiderCtrl | Spider | TRadialChart | ACaption: string = ''; AColor: TColor = clNone | oui |  |  |
| TSplomCtrl | Splom | TChartBase | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TStreamGraphCtrl | StreamGraph | TCartesianChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TSunburstCtrl | Sunburst | TTreeChart | ACaption, AColor |  |  | oui |
| TTernaryCtrl | Ternary | TChartBase | ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TTimelineCtrl | Timeline | TCartesianChart | AStart, AFinish: TDateTime; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TTornadoCtrl | Tornado | TSeriesChart | (herite) | oui |  | oui |
| TTreemapCtrl | Treemap | TTreeChart | ACaption, AColor |  |  |  |
| TUpSetCtrl | UpSet | TChartBase | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| TVennCtrl | Venn | TChartBase | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| TViolinCtrl | Violin | TCartesianChart | ACaption: string = ''; AColor: TColor = clNone | oui |  | oui |
| TVoronoiCtrl | Voronoi | TChartBase | AX, AY: Double; ACaption: string = ''; AColor: TColor = clNone |  |  |  |
| TWaffleCtrl | Waffle | TChartBase | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TWaterfallCtrl | Waterfall | TCartesianChart | AValue: Double; AKind: TWaterfallKind = wkDelta; ACaption: string = ''; AColor: TColor = clNone |  |  | oui |
| TWindRoseCtrl | WindRose | TRadialChart | ACaption: string = ''; AColor: TColor = clNone | oui |  |  |
| TWordCloudCtrl | WordCloud | TChartBase | AValue: Double; ACaption: string = ''; AColor: TColor = clNone |  |  |  |

## Choisir le bon diagramme

| Je veux montrer… | Diagrammes |
|---|---|
| Comparer des valeurs | Bar, Lollipop, Bullet, Dumbbell, Gauge |
| Part d'un total / étapes d'un parcours | Pie, Funnel |
| Évolution dans le temps | Line, Area, Bump, StreamGraph, Horizon, Candlestick, Gantt, CalendarHeatmap |
| Cumul / écarts | Waterfall |
| Répartition d'une distribution | Violin, Ridgeline, Beeswarm, BoxPlot, Histogram, Density |
| Nuages de points | Scatter, Bubble |
| Ensembles et intersections | Venn |
| Valeurs par pays / territoire | Choropleth |
| Parties d'un tout hiérarchique | Treemap, Icicle, Sunburst, CirclePacking, Dendrogram, SankeyTree, MindMap |
| Flux et relations | Sankey, SankeyTree, Alluvial, Chord, ArcDiagram, Network |
| Processus et organisation | Flowchart, OrgChart, Sequence |
| Plusieurs variables par individu | Radar, Spider, ParallelCoords, Polar, WindRose |
| Matrices / champs 2D | Heatmap, Spectrogram, Voronoi |
