{******************************************************************************
 * Dergen.Chart.Demo.Main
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
unit Dergen.Chart.Demo.Main;

{ Fiche de demonstration : controles dans le .dfm, un onglet par diagramme cree dans FormCreate }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, System.Math, System.DateUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.StdCtrls,
  Vcl.Dialogs, Vcl.Printers, Vcl.Themes, System.TypInfo, Dergen.Chart.Base, Dergen.Chart.Palette, Dergen.Chart.Render, Dergen.Chart.Radar,
  Dergen.Chart.Polar, Dergen.Chart.Voronoi, Dergen.Chart.WindRose,
  Dergen.Chart.Dendrogram, Dergen.Chart.Sunburst, Dergen.Chart.Network, Dergen.Chart.Chord,
  Dergen.Chart.Struct, Dergen.Chart.Spider, Dergen.Chart.Treemap, Dergen.Chart.Icicle, Dergen.Chart.ArcDiagram,
  Dergen.Chart.Cartesian, Dergen.Chart.Waterfall, Dergen.Chart.Lollipop, Dergen.Chart.Bump,
  Dergen.Chart.Gantt, Dergen.Chart.Beeswarm, Dergen.Chart.Alluvial,
  Dergen.Chart.Gauge, Dergen.Chart.Bullet, Dergen.Chart.Heatmap, Dergen.Chart.CalendarHeatmap,
  Dergen.Chart.Candlestick, Dergen.Chart.Stats, Dergen.Chart.Violin, Dergen.Chart.Ridgeline,
  Dergen.Chart.Spectrogram, Dergen.Chart.Dumbbell, Dergen.Chart.StreamGraph, Dergen.Chart.CirclePacking, Dergen.Chart.ParallelCoords, Dergen.Chart.Sankey, Dergen.Chart.Horizon,
  Dergen.Chart.SankeyTree, Dergen.Chart.OrgChart, Dergen.Chart.Flowchart, Dergen.Chart.Sequence,
  Dergen.Chart.Histogram, Dergen.Chart.Density, Dergen.Chart.Bubble,
  Dergen.Chart.Pie, Dergen.Chart.BoxPlot, Dergen.Chart.Funnel, Dergen.Chart.MindMap,
  Dergen.Chart.Series, Dergen.Chart.Line, Dergen.Chart.Bar, Dergen.Chart.Area, Dergen.Chart.Scatter,
  Dergen.Chart.Venn, Dergen.Chart.Choropleth, Dergen.Chart.Pareto, Dergen.Chart.Marimekko,
  Dergen.Chart.Sparkline, Dergen.Chart.Hexbin, Dergen.Chart.Timeline, Dergen.Chart.Pert,
  Dergen.Chart.Tornado, Dergen.Chart.Waffle, Dergen.Chart.UpSet, Dergen.Chart.Contour,
  Dergen.Chart.ControlChart, Dergen.Chart.Renko, Dergen.Chart.Kagi, Dergen.Chart.RadialBar, Dergen.Chart.FanChart, Dergen.Chart.BlandAltman, Dergen.Chart.Ternary, Dergen.Chart.Splom, Dergen.Chart.Smith, Dergen.Chart.WordCloud,
  Dergen.Chart.Demo.Files;

type
  TChartClass = class of TChartBase;
  TBuild = procedure of object;

  TDemoForm = class(TForm)
    MenuPages: TPageControl;
    TabView, TabExport, TabData: TTabSheet;
    ChkLabels: TCheckBox;
    ChkLegend: TCheckBox;
    CmbRender: TComboBox;
    CmbTheme: TComboBox;
    ChkTransparent: TCheckBox;
    ChkTransLabels: TCheckBox;
    ChkVertical: TCheckBox;
    LblEngine: TLabel;
    BtnExport: TButton;
    BtnSvg, BtnCsv, BtnCapture, BtnPrint: TButton;
    ChkAnim, ChkMulti, ChkLive: TCheckBox;
    CmbDesc, CmbPalette, CmbStyle: TComboBox;
    LblStyle: TLabel;
    LblSource: TLabel;
    CmbSource: TComboBox;
    BtnRunSource: TButton;
    MemoSource: TMemo;
    LiveTimer: TTimer;
    PanelUsage: TPanel;
    LblUsage: TLabel;
    Pages: TPageControl;
    ImgList: TImageList;
    StatusBar: TStatusBar;
    procedure FormCreate(ASender: TObject);
    procedure ExportClick(ASender: TObject);
    procedure OptionsClick(ASender: TObject);
    procedure PagesChange(ASender: TObject);
    procedure PagesSwitched(ASender: TObject);
    procedure SourceChange(ASender: TObject);
    procedure RunSourceClick(ASender: TObject);
    procedure OptionsClick2(ASender: TObject);
    procedure StyleChange(ASender: TObject);
    procedure LiveTick(ASender: TObject);
    procedure SvgClick(ASender: TObject);
    procedure CsvClick(ASender: TObject);
    procedure CaptureClick(ASender: TObject);
    procedure PrintClick(ASender: TObject);
  private
    FCharts: TArray<TChartBase>;
    FIconIdx: TDictionary<string, Integer>;
    FSources: TDemoFileSources;
    FSrcIdx: TList<Integer>;
    FSel: TArray<Integer>;
    FBuilders: TArray<TBuild>;
    FTick: Integer;
    procedure Reg(ABuild: TBuild);
    procedure FillSources;
    procedure LoadSource;
    procedure InitData;
    procedure ApplyHintColors;
    procedure FitDropDown(ACombo: TComboBox);
    procedure RebuildPage(AIndex: Integer);
    procedure EngineChanged(ASender: TObject);
    procedure ShowUsage(AChart: TChartBase);
    procedure GetHint(ASender: TObject; AItem: TChartItem; ASubIndex: Integer; var AText: string);
    function IconIndexOf(AClass: TChartClass): Integer;
    function AddChart(AClass: TChartClass; const ATab, ATitle: string): TChartBase;
    procedure BuildRadar;
    procedure BuildPolar;
    procedure BuildVoronoi;
    procedure BuildWindRose;
    procedure BuildDendrogram;
    procedure BuildSunburst;
    procedure BuildNetwork;
    procedure BuildChord;
    procedure BuildSpider;
    procedure BuildTreemap;
    procedure BuildIcicle;
    procedure BuildArcDiagram;
    procedure BuildWaterfall;
    procedure BuildLollipop;
    procedure BuildBump;
    procedure BuildGantt;
    procedure BuildBeeswarm;
    procedure BuildAlluvial;
    procedure BuildGauge;
    procedure BuildBullet;
    procedure BuildHeatmap;
    procedure BuildCalendar;
    procedure BuildCandlestick;
    procedure FillDistributions(AChart: TChartBase);
    procedure BuildViolin;
    procedure BuildRidgeline;
    procedure BuildSpectrogram;
    procedure BuildDumbbell;
    procedure BuildStreamGraph;
    procedure BuildCirclePacking;
    procedure BuildParallelCoords;
    procedure BuildSankey;
    procedure BuildHorizon;
    procedure BuildSankeyTree;
    procedure BuildOrgChart;
    procedure BuildFlowchart;
    procedure BuildSequence;
    procedure BuildHistogram;
    procedure BuildDensity;
    procedure BuildBubble;
    procedure BuildPie;
    procedure BuildBoxPlot;
    procedure BuildFunnel;
    procedure BuildMindMap;
    procedure BuildLine;
    procedure BuildBar;
    procedure BuildArea;
    procedure BuildScatter;
    procedure BuildVenn;
    procedure BuildChoropleth;
    procedure BuildPareto;
    procedure BuildMarimekko;
    procedure BuildSparkline;
    procedure BuildHexbin;
    procedure BuildTimeline;
    procedure BuildPert;
    procedure BuildTornado;
    procedure BuildWaffle;
    procedure BuildUpSet;
    procedure BuildContour;
    procedure BuildControlChart;
    procedure BuildRenko;
    procedure BuildKagi;
    procedure BuildRadialBar;
    procedure BuildFanChart;
    procedure BuildBlandAltman;
    procedure BuildTernary;
    procedure BuildSplom;
    procedure BuildSmith;
    procedure BuildWordCloud;
    procedure FillTree(ATree: TTreeChart);
    procedure FillWorld(ATree: TObject);
    procedure ItemClick(ASender: TObject; AItem: TChartItem; ASubIndex: Integer);
    procedure ItemHover(ASender: TObject; AItem: TChartItem; ASubIndex: Integer);
  end;

var
  DemoForm: TDemoForm;

implementation

{$R *.dfm}

type
  TUsageText = record
    Cls, Txt: string;
  end;

const
  UsageTexts: array[0..68] of TUsageText = (
  (Cls: 'TRadarCtrl'; Txt: 'Comparer le profil d''un élément sur 5 à 10 critères de même échelle (compétences, performances). Éviter au-delà de 3 séries : le dessin devient illisible.'),
  (Cls: 'TPolarCtrl'; Txt: 'Données naturellement angulaires : directionnalité d''une antenne, cycles, trajectoires en coordonnées polaires. Sinon préférer une courbe classique.'),
  (Cls: 'TVoronoiCtrl'; Txt: 'Délimiter la zone d''influence de chaque site : couverture de magasins, antennes, stations. Utile pour répartir un territoire.'),
  (Cls: 'TWindRoseCtrl'; Txt: 'Fréquence et intensité par direction (vents, courants, affluence par orientation). La longueur des pétales se lit par secteur angulaire.'),
  (Cls: 'TDendrogramCtrl'; Txt: 'Montrer une classification ou un regroupement hiérarchique (taxonomie, clustering). Se lit des feuilles vers la racine.'),
  (Cls: 'TSunburstCtrl'; Txt: 'Hiérarchie dont la part de chaque branche compte (budget, arborescence de fichiers). Plus lisible que l''arbre pour 2 à 4 niveaux.'),
  (Cls: 'TNetworkCtrl'; Txt: 'Relations entre entités (réseaux sociaux, dépendances) quand la structure du réseau importe plus que l''ordre. Au-delà de 100 nœuds, filtrer.'),
  (Cls: 'TChordCtrl'; Txt: 'Flux croisés entre un petit nombre de groupes (migrations, échanges commerciaux). À éviter au-delà d''une douzaine de groupes.'),
  (Cls: 'TSpiderCtrl'; Txt: 'Comparer plusieurs profils superposés sur les mêmes axes. Proche du Radar, avec une toile pour lire les niveaux.'),
  (Cls: 'TTreemapCtrl'; Txt: 'Part de chaque élément d''un tout hiérarchique, surtout avec beaucoup d''éléments (centaines). Compact, mais précis seulement à l''ordre de grandeur.'),
  (Cls: 'TIcicleCtrl'; Txt: 'Hiérarchie lue niveau par niveau, de haut en bas. Plus lisible que le Sunburst quand les libellés sont longs.'),
  (Cls: 'TArcDiagramCtrl'; Txt: 'Relations entre éléments alignés dans un ordre qui a un sens (chronologie, séquence). Les arcs montrent la distance entre éléments reliés.'),
  (Cls: 'TWaterfallCtrl'; Txt: 'Décomposer un total en gains et pertes successifs (du chiffre d''affaires au résultat, évolution d''un solde).'),
  (Cls: 'TLollipopCtrl'; Txt: 'Comparer des valeurs par catégorie quand un histogramme serait trop lourd, surtout avec de nombreuses catégories ou des classements.'),
  (Cls: 'TBumpCtrl'; Txt: 'Suivre l''évolution d''un classement dans le temps. Seul le rang compte, pas la valeur.'),
  (Cls: 'TGanttCtrl'; Txt: 'Planifier des tâches dans le temps avec leurs dates de début et de fin, et repérer les chevauchements ou les jalons.'),
  (Cls: 'TBeeswarmCtrl'; Txt: 'Voir chaque observation d''une distribution, sans la masquer derrière une moyenne. Bien adapté à moins d''un millier de points.'),
  (Cls: 'TAlluvialCtrl'; Txt: 'Suivre des populations qui changent de catégorie au fil des étapes (parcours clients, cohortes). Les rubans montrent qui va où.'),
  (Cls: 'TGaugeCtrl'; Txt: 'Afficher une seule valeur par rapport à ses seuils (vitesse, jauge, indicateur de santé). À réserver aux tableaux de bord.'),
  (Cls: 'TBulletCtrl'; Txt: 'Mesure face à un objectif et à des plages qualitatives. Alternative compacte à la jauge pour plusieurs indicateurs côte à côte.'),
  (Cls: 'THeatmapCtrl'; Txt: 'Repérer des motifs dans une matrice de valeurs (activité par heure et par jour, corrélations).'),
  (Cls: 'TCalendarHeatmapCtrl'; Txt: 'Visualiser une activité jour par jour sur une année (contributions, ventes, absences) et en voir la saisonnalité.'),
  (Cls: 'TCandlestickCtrl'; Txt: 'Cours financier avec ouverture, plus haut, plus bas et clôture de chaque période.'),
  (Cls: 'TViolinCtrl'; Txt: 'Comparer la forme de plusieurs distributions (densité) avec leurs quartiles. Plus riche qu''une boîte à moustaches.'),
  (Cls: 'TRidgelineCtrl'; Txt: 'Comparer de nombreuses distributions décalées en crêtes (par ville, par mois). Les crêtes se lisent mieux qu''une pile de courbes.'),
  (Cls: 'TSpectrogramCtrl'; Txt: 'Intensité selon deux dimensions continues, typiquement fréquence et temps (audio, vibrations, signaux).'),
  (Cls: 'TDumbbellCtrl'; Txt: 'Comparer deux valeurs pour chaque catégorie (avant/après, deux années). L''écart se lit directement sur le segment.'),
  (Cls: 'TStreamGraphCtrl'; Txt: 'Évolution de la composition d''un ensemble dans le temps quand la tendance globale compte plus que les valeurs exactes.'),
  (Cls: 'TCirclePackingCtrl'; Txt: 'Hiérarchie en cercles imbriqués : surface = valeur. Lisible pour regrouper, moins précis qu''un Treemap.'),
  (Cls: 'TParallelCoordsCtrl'; Txt: 'Individus décrits par plusieurs variables numériques : repérer des groupes ou des corrélations sur 4 à 10 axes.'),
  (Cls: 'TSankeyCtrl'; Txt: 'Bilan de flux avec conservation (énergie, budget, trafic) : la largeur de chaque bande est proportionnelle au flux, pertes comprises.'),
  (Cls: 'THorizonCtrl'; Txt: 'Comparer de nombreuses séries temporelles dans un espace réduit (stations, serveurs) grâce aux bandes superposées.'),
  (Cls: 'TSankeyTreeCtrl'; Txt: 'Montrer comment un total se répartit niveau par niveau (budget, ventes par région puis par produit). Hauteur d''un bloc = valeur ; les rubans relient chaque bloc à ses sous-blocs.'),
  (Cls: 'TOrgChartCtrl'; Txt: 'Représenter une structure hiérarchique (équipes, filiales). Caption au format "Nom|Fonction" pour afficher deux lignes ; décocher Visible sur un élément masque toute sa branche.'),
  (Cls: 'TFlowchartCtrl'; Txt: 'Décrire un processus ou un algorithme : Kind choisit la forme (début/fin, action, décision, données) ; la caption d''un lien étiquette la flèche (Oui / Non). Les retours en arrière contournent les boîtes.'),
  (Cls: 'THistogramCtrl'; Txt: 'Voir comment se répartit une mesure (notes, durées, tailles) : les observations sont rangées en classes ; BinCount/BinWidth règlent les classes, Normalize passe des effectifs aux pourcentages ou à la densité.'),
  (Cls: 'TDensityCtrl'; Txt: 'Comparer la forme de plusieurs distributions sans choisir de classes : courbe lissée par noyau gaussien (Bandwidth), ShowRug marque chaque observation.'),
  (Cls: 'TBubbleCtrl'; Txt: 'Relier trois variables : X et Y positionnent la bulle, la taille porte la troisième (SizeTitle la nomme dans la légende) ; une couleur par série.'),
  (Cls: 'TPieCtrl'; Txt: 'Montrer la part de chaque élément dans un total (5 à 8 parts au plus) : InnerRadius > 0 donne un donut avec le total au centre (ShowTotal) ; AngleSpan = 180 donne un demi-camembert ; SortOrder classe les parts.'),
  (Cls: 'TBoxPlotCtrl'; Txt: 'Comparer des distributions en un coup d''œil : la boîte va du 1er au 3e quartile, le trait est la médiane, les moustaches s''arrêtent à WhiskerFactor × l''écart interquartile ; les points isolés sont les valeurs extrêmes.'),
  (Cls: 'TFunnelCtrl'; Txt: 'Suivre un parcours en étapes (visiteurs, prospects, commandes) : la largeur est la valeur, le pourcentage est relatif à la première étape, ShowConversion affiche le taux de passage entre deux étapes.'),
  (Cls: 'TMindMapCtrl'; Txt: 'Organiser des idées autour d''un thème central (brainstorming, plan de projet) : les branches se répartissent des deux côtés, l''épaisseur du lien diminue avec le niveau ; LevelLimit limite la profondeur, décocher Visible masque une branche.'),
  (Cls: 'TSequenceCtrl'; Txt: 'Montrer qui échange quoi et dans quel ordre (appels de services, protocoles). Les messages suivent l''ordre des liens ; un retour (AddMessage avec AReply) est en pointillé.'),
  (Cls: 'TLineCtrl'; Txt: 'Suivre l''évolution de valeurs d''étape en étape (mois, années) : Smooth lisse les courbes, DistinctMarkers donne une forme par série, ZeroBased décoché resserre l''axe sur les données ; une valeur absente (NaN) interrompt la courbe.'),
  (Cls: 'TBarCtrl'; Txt: 'Comparer des valeurs par catégorie : BarMode choisit barres groupées, empilées (composition + total) ou empilées à 100 % (composition seule) ; l''orientation passe des colonnes aux barres horizontales.'),
  (Cls: 'TAreaCtrl'; Txt: 'Montrer évolution et cumul : AreaMode superpose les aires, les empile (total visible) ou les ramène à 100 % (parts) ; FillOpacity règle la transparence, Smooth lisse le contour.'),
  (Cls: 'TScatterCtrl'; Txt: 'Chercher une relation entre deux variables : un point par observation, une couleur par série ; ShowTrend trace la droite de régression de chaque série et affiche son R2 dans les repères.'),
  (Cls: 'TVennCtrl'; Txt: 'Visualiser des ensembles et leurs recoupements (2 ou 3) : la surface de chaque cercle est proportionnelle à sa taille, le recouvrement à l''intersection ; ShowValues affiche la taille de chaque zone seule.'),
  (Cls: 'TChoroplethCtrl'; Txt: 'Colorer les pays selon une valeur (population, ventes, taux) : AddItem avec le code ISO ou le nom du pays ; Classes donne une carte par classes, LoadGeoJSON remplace la carte par la vôtre.'),
  (Cls: 'TParetoCtrl'; Txt: 'Trouver les quelques causes qui produisent l''essentiel des effets (défauts, pannes, retours) : les barres sont triées automatiquement, la courbe donne le cumul en % et ThresholdPercent trace le seuil (80 %).'),
  (Cls: 'TMarimekkoCtrl'; Txt: 'Croiser deux dimensions avec une part de marché lisible : la largeur d''une colonne est son total, la hauteur des segments est leur part ; une ligne de AddItem = un segment, StepLabels = les colonnes.'),
  (Cls: 'TSparklineCtrl'; Txt: 'Insérer une tendance dans une grille ou un tableau de bord : SparkStyle choisit ligne, aire, colonnes ou gain/perte ; ShowExtremes marque le minimum et le maximum, ShowLast écrit la dernière valeur.'),
  (Cls: 'THexbinCtrl'; Txt: 'Lire la densité d''un grand nuage de points sans recouvrement : HexSize règle la taille des cellules, ColorLow / ColorHigh le dégradé, MinCount masque les cellules presque vides.'),
  (Cls: 'TTimelineCtrl'; Txt: 'Situer des événements (Finish = Start) et des périodes sur un axe du temps : les libellés se répartissent seuls sur plusieurs niveaux ; ShowItemLabels ajoute la date.'),
  (Cls: 'TTornadoCtrl'; Txt: 'Comparer deux populations dos à dos (Mode = tmPyramid, axe en valeurs absolues) ou montrer la sensibilité d''un résultat à ses paramètres (Mode = tmTornado, BaseValue = résultat de référence : série 0 = cas bas, série 1 = cas haut).'),
  (Cls: 'TWaffleCtrl'; Txt: 'Montrer une part de 100 % de façon lisible : une case = 1 % par défaut (UnitValue fixe la valeur d''une case). Columns et Rows règlent la grille, CellShape la forme des cases.'),
  (Cls: 'TUpSetCtrl'; Txt: 'Dénombrer les intersections de plus de trois ensembles (là où Venn s''arrête) : la légende de chaque élément liste les ensembles séparés par NameSeparator, la valeur est l''effectif exact. SortMode et MaxIntersections limitent la lecture.'),
  (Cls: 'TContourCtrl'; Txt: 'Repérer les zones de concentration d''un nuage de points : Bandwidth règle le lissage, Levels le nombre de niveaux ; FillBands et ShowLines choisissent bandes colorées et/ou isolignes.'),
  (Cls: 'TControlChartCtrl'; Txt: 'Surveiller un processus : les limites sont calculées sur BaselineCount premiers points (tous par défaut) ; un point hors limites est rouge, une série de RunLength points du même côté de la moyenne signale une dérive.'),
  (Cls: 'TRenkoCtrl'; Txt: 'Suivre une tendance de prix en filtrant le bruit : BrickSize fixe la taille d''une brique (0 = automatique), un retournement demande deux briques ; le temps n''est pas linéaire.'),
  (Cls: 'TKagiCtrl'; Txt: 'Repérer les retournements de tendance d''un prix : BrickSize fixe l''amplitude d''inversion ; trait épais = franchissement d''un sommet précédent, trait fin = cassure d''un creux.'),
  (Cls: 'TRadialBarCtrl'; Txt: 'Comparer quelques progressions ou objectifs sur un format compact : MaxValue fixe la valeur d''un arc plein, SweepAngle l''amplitude (270° par défaut), Orientation le point de départ.'),
  (Cls: 'TFanChartCtrl'; Txt: 'Présenter une prévision et son incertitude : série 0 = valeur centrale, puis des paires (bas, haut) de bandes de plus en plus larges ; Smooth lisse les courbes, BandOpacity règle les transparences.'),
  (Cls: 'TBlandAltmanCtrl'; Txt: 'Comparer deux instruments ou deux méthodes sur les mêmes sujets : biais (trait plein) et limites d''accord (pointillés) ; LimitFactor règle le niveau, Relative passe en écarts en %.'),
  (Cls: 'TTernaryCtrl'; Txt: 'Positionner des échantillons décrits par trois parts qui font 100 % : LabelA, LabelB et LabelC nomment les sommets, GridCount règle la grille ; seule la proportion compte, pas la somme.'),
  (Cls: 'TSplomCtrl'; Txt: 'Explorer les relations entre 3 à 8 variables mesurées sur les mêmes individus : chaque cellule est un nuage, la diagonale nomme la variable ; ColorMode = pcByAxis colore les points selon une variable (ColorAxis).'),
  (Cls: 'TSmithCtrl'; Txt: 'Lire et adapter des impédances en radiofréquence : X = résistance, Y = réactance normalisées (InputMode = smReflection pour saisir le coefficient de réflexion) ; ConnectPoints relie les points d''un balayage en fréquence ; survol : module et ROS.'),
  (Cls: 'TWordCloudCtrl'; Txt: 'Faire ressortir les termes dominants d''un texte ou d''une enquête : un mot par élément, taille proportionnelle au poids (MinFontSize / MaxFontSize). '+
    'Un mot trop grand est réduit puis omis s''il ne trouve pas de place.'),
  (Cls: 'TPertCtrl'; Txt: 'Planifier un projet : AddItem donne la durée, AddLink les précédences ; le contrôle calcule ES/EF/LS/LF et les marges, le chemin critique (marge nulle) est tracé en rouge.'));


procedure TDemoForm.FormCreate(ASender: TObject);
begin
  FIconIdx := TDictionary<string, Integer>.Create;
  Reg(BuildRadar);
  Reg(BuildPolar);
  Reg(BuildVoronoi);
  Reg(BuildWindRose);
  Reg(BuildDendrogram);
  Reg(BuildSunburst);
  Reg(BuildNetwork);
  Reg(BuildChord);
  Reg(BuildSpider);
  Reg(BuildTreemap);
  Reg(BuildIcicle);
  Reg(BuildArcDiagram);
  Reg(BuildWaterfall);
  Reg(BuildLollipop);
  Reg(BuildBump);
  Reg(BuildGantt);
  Reg(BuildBeeswarm);
  Reg(BuildAlluvial);
  Reg(BuildGauge);
  Reg(BuildBullet);
  Reg(BuildHeatmap);
  Reg(BuildCalendar);
  Reg(BuildCandlestick);
  Reg(BuildViolin);
  Reg(BuildRidgeline);
  Reg(BuildSpectrogram);
  Reg(BuildDumbbell);
  Reg(BuildStreamGraph);
  Reg(BuildCirclePacking);
  Reg(BuildParallelCoords);
  Reg(BuildSankey);
  Reg(BuildHorizon);
  Reg(BuildSankeyTree);
  Reg(BuildOrgChart);
  Reg(BuildFlowchart);
  Reg(BuildSequence);
  Reg(BuildHistogram);
  Reg(BuildDensity);
  Reg(BuildBubble);
  Reg(BuildPie);
  Reg(BuildBoxPlot);
  Reg(BuildFunnel);
  Reg(BuildMindMap);
  Reg(BuildLine);
  Reg(BuildBar);
  Reg(BuildArea);
  Reg(BuildScatter);
  Reg(BuildVenn);
  Reg(BuildChoropleth);
  Reg(BuildPareto);
  Reg(BuildMarimekko);
  Reg(BuildSparkline);
  Reg(BuildHexbin);
  Reg(BuildTimeline);
  Reg(BuildPert);
  Reg(BuildTornado);
  Reg(BuildWaffle);
  Reg(BuildUpSet);
  Reg(BuildContour);
  Reg(BuildControlChart);
  Reg(BuildRenko);
  Reg(BuildKagi);
  Reg(BuildRadialBar);
  Reg(BuildFanChart);
  Reg(BuildBlandAltman);
  Reg(BuildTernary);
  Reg(BuildSplom);
  Reg(BuildSmith);
  Reg(BuildWordCloud);
  InitData;
  OptionsClick(nil);
  PagesChange(nil);
end;

{ icone du composant : ressource bitmap portant le nom de la classe en majuscules (Dergen.Chart.Icons.res) ;
  -1 si absente ; chargee une seule fois par classe }
function TDemoForm.IconIndexOf(AClass: TChartClass): Integer;
var
  Key: string;
  Bmp: TBitmap;
begin
  Key := UpperCase(AClass.ClassName);
  if FIconIdx.TryGetValue(Key, Result) then Exit;
  Result := -1;
  if FindResource(HInstance, PChar(Key), RT_BITMAP) <> 0 then
  begin
    Bmp := TBitmap.Create;
    try
      Bmp.LoadFromResourceName(HInstance, Key);
      Result := ImgList.AddMasked(Bmp, clFuchsia);
    finally
      Bmp.Free;
    end;
  end;
  FIconIdx.Add(Key, Result);
end;

function TDemoForm.AddChart(AClass: TChartClass; const ATab, ATitle: string): TChartBase;
var
  Sheet: TTabSheet;
begin
  Sheet := TTabSheet.Create(Self);
  Sheet.PageControl := Pages;
  Sheet.Caption := ATab;
  Sheet.ImageIndex := IconIndexOf(AClass);
  Result := AClass.Create(Self);
  Result.Parent := Sheet;
  Result.Align := alClient;
  Result.Title := ATitle;
  Result.OnItemClick := ItemClick;
  Result.OnItemHover := ItemHover;
  Result.OnGetHint := GetHint;
  Result.OnEngineChanged := EngineChanged;
  SetLength(FCharts, Length(FCharts) + 1);
  FCharts[High(FCharts)] := Result;
end;

procedure TDemoForm.ItemClick(ASender: TObject; AItem: TChartItem; ASubIndex: Integer);
begin
  StatusBar.SimpleText := Format('Clic : %s (sous-indice %d)', [AItem.DisplayName, ASubIndex]);
end;

procedure TDemoForm.ItemHover(ASender: TObject; AItem: TChartItem; ASubIndex: Integer);
begin
  StatusBar.SimpleText := Format('Survol : %s (sous-indice %d)', [AItem.DisplayName, ASubIndex]);
end;

procedure TDemoForm.OptionsClick(ASender: TObject);
var
  C: TChartBase;
  I: Integer;
begin
  for I := 0 to High(FCharts) do
  begin
    C := FCharts[I];
    { coche = vertical, decoche = horizontal (etat de depart) }
    if IsPublishedProp(C, 'Orientation') then
      if ChkVertical.Checked then
        SetOrdProp(C, 'Orientation', Ord(coVertical))
      else
        SetOrdProp(C, 'Orientation', Ord(coHorizontal));
    C.ShowItemLabels := ChkLabels.Checked;
    C.ShowLegend := ChkLegend.Checked;
    C.Transparent := ChkTransparent.Checked;
    C.TransparentLabels := ChkTransLabels.Checked;
    { Tag = theme applique + 1 ; au demarrage, le theme Clair ne remplace pas le style propre du composant }
    if C.Tag <> CmbTheme.ItemIndex + 1 then
    begin
      if (C.Tag <> 0) or (CmbTheme.ItemIndex <> 0) then
        C.UseTheme(TChartTheme(CmbTheme.ItemIndex));
      C.Tag := CmbTheme.ItemIndex + 1;
    end;
    { demande ; le moteur reellement utilise (repli GDI+ possible) est affiche par LblEngine }
    case CmbRender.ItemIndex of
      1: C.RenderStyle := rsOpenGL;
      2: C.RenderStyle := rsDirect2D;
      3: C.RenderStyle := rsGDI;
      4: C.RenderStyle := rsVulkan;
    else
      C.RenderStyle := rsGDIPlus;
    end;
  end;
  PagesChange(nil);
end;

procedure TDemoForm.PagesChange(ASender: TObject);
var
  C: TChartBase;
begin
  if Pages.ActivePageIndex < 0 then Exit;
  C := FCharts[Pages.ActivePageIndex];
  C.Update;                       // force un rendu : le repli eventuel n'est connu qu'apres
  LblEngine.Caption := 'Rendu : ' + C.RenderEngine;
  ShowUsage(C);
end;

{ moteur reellement utilise (un repli GDI+ n'est connu qu'apres le premier rendu) }
procedure TDemoForm.EngineChanged(ASender: TObject);
begin
  if (Pages.ActivePageIndex >= 0) and (ASender = FCharts[Pages.ActivePageIndex]) then
    LblEngine.Caption := 'Rendu : ' + TChartBase(ASender).RenderEngine;
end;

procedure TDemoForm.ExportClick(ASender: TObject);
begin
  with TSaveDialog.Create(Self) do
  try
    Filter := 'PNG|*.png|Bitmap|*.bmp';
    DefaultExt := 'png';
    FileName := Pages.ActivePage.Caption + '.png';
    if Execute then
      FCharts[Pages.ActivePageIndex].ExportImage(FileName);
  finally
    Free;
  end;
end;

{ ---- sources de donnees : code / CSV / JSON / XML, interface TChartFeed commune (SQL : voir DemoFireDAC) ---- }

procedure TDemoForm.Reg(ABuild: TBuild);
begin
  SetLength(FBuilders, Length(FBuilders) + 1);
  FBuilders[High(FBuilders)] := ABuild;
  ABuild;
end;

procedure TDemoForm.InitData;
var
  StyleName: string;
begin
  FSrcIdx := TList<Integer>.Create;
  FSources := TDemoFileSources.Create(Self);
  SetLength(FSel, Length(FCharts));
  ChartPaletteNames(CmbPalette.Items);
  CmbPalette.Items.Insert(0, 'Palette du th'#232'me');
  CmbPalette.ItemIndex := 0;
  FitDropDown(CmbPalette);
  for StyleName in TStyleManager.StyleNames do      // styles choisis dans les options du projet (+ Windows)
    CmbStyle.Items.Add(StyleName);
  CmbStyle.ItemIndex := CmbStyle.Items.IndexOf(TStyleManager.ActiveStyle.Name);
  FitDropDown(CmbStyle);
  ApplyHintColors;
  FillSources;
end;

{ liste les jeux de donnees compatibles avec le diagramme de l'onglet actif }
procedure TDemoForm.FillSources;
var
  Names: TStringList;
  Idx: Integer;
begin
  if FSources = nil then Exit;                 // appel pendant la creation des onglets
  Idx := Pages.ActivePageIndex;
  if Idx < 0 then Exit;
  Names := TStringList.Create;
  try
    FSources.ListFor(FCharts[Idx].ClassType, Names, FSrcIdx);
    CmbSource.Items.Clear;
    CmbSource.Items.Add('Code (exemple int'#233'gr'#233')');
    CmbSource.Items.AddStrings(Names);
  finally
    Names.Free;
  end;
  FitDropDown(CmbSource);
  CmbSource.ItemIndex := Min(FSel[Idx], CmbSource.Items.Count - 1);
  CmbSource.Enabled := CmbSource.Items.Count > 1;
  BtnRunSource.Enabled := CmbSource.ItemIndex > 0;
  if CmbSource.ItemIndex > 0 then
    MemoSource.Lines.Text := FSources.DefaultText(Integer(FSrcIdx[CmbSource.ItemIndex - 1]))
  else
    MemoSource.Lines.Clear;
  LblSource.Caption := 'Source :';
end;

procedure TDemoForm.PagesSwitched(ASender: TObject);
begin
  PagesChange(ASender);
  FillSources;
end;

procedure TDemoForm.LoadSource;
var
  Idx: Integer;
begin
  Idx := Pages.ActivePageIndex;
  StatusBar.SimpleText := FSources.Load(FCharts[Idx], Integer(FSrcIdx[CmbSource.ItemIndex - 1]),
    MemoSource.Lines.Text);
end;

procedure TDemoForm.SourceChange(ASender: TObject);
var
  Idx: Integer;
begin
  Idx := Pages.ActivePageIndex;
  FSel[Idx] := CmbSource.ItemIndex;
  BtnRunSource.Enabled := CmbSource.ItemIndex > 0;
  if CmbSource.ItemIndex = 0 then
  begin
    MemoSource.Lines.Clear;
    RebuildPage(Idx);              // retour a l'exemple construit en code
  end
  else
  begin
    MemoSource.Lines.Text := FSources.DefaultText(Integer(FSrcIdx[CmbSource.ItemIndex - 1]));
    LoadSource;
  end;
end;

procedure TDemoForm.RunSourceClick(ASender: TObject);
begin
  if CmbSource.ItemIndex > 0 then LoadSource;
end;

{ reconstruit l'onglet AIndex avec son exemple en code, a la meme place }
procedure TDemoForm.RebuildPage(AIndex: Integer);
var
  N: Integer;
  OldSheet, NewSheet: TTabSheet;
  NewChart: TChartBase;
begin
  N := Length(FCharts);
  OldSheet := Pages.Pages[AIndex];
  FBuilders[AIndex];                                 // ajoute un onglet a la fin
  NewChart := FCharts[N];
  NewSheet := Pages.Pages[Pages.PageCount - 1];
  FCharts[AIndex] := NewChart;
  SetLength(FCharts, N);
  NewSheet.PageIndex := AIndex;
  OldSheet.Free;                                     // libere aussi l'ancien diagramme
  Pages.ActivePageIndex := AIndex;
  OptionsClick(nil);
  OptionsClick2(nil);
end;

{ ---- fonctions communes de TChartBase : animation, multi-selection, export, impression, temps reel ---- }

{ explication de l'usage du diagramme affiche : quand le choisir }
procedure TDemoForm.ShowUsage(AChart: TChartBase);
var
  I: Integer;
  Txt: string;
begin
  Txt := '';
  for I := Low(UsageTexts) to High(UsageTexts) do
    if SameText(UsageTexts[I].Cls, AChart.ClassName) then
    begin
      Txt := UsageTexts[I].Txt;
      Break;
    end;
  if Txt = '' then Txt := AChart.Description;
  LblUsage.Caption := 'Quand l''utiliser : ' + Txt;
end;

{ couleurs d'info-bulle du style actif (fond et texte) pour le cadre de description }
{ liste deroulante a la hauteur de son contenu : pas de defilement inutile }
procedure TDemoForm.FitDropDown(ACombo: TComboBox);
begin
  if ACombo.Items.Count > 0 then ACombo.DropDownCount := ACombo.Items.Count;
end;

procedure TDemoForm.ApplyHintColors;
begin
  PanelUsage.Color := TStyleManager.ActiveStyle.GetSystemColor(clInfoBk);
  LblUsage.Font.Color := TStyleManager.ActiveStyle.GetSystemColor(clInfoText);
end;

procedure TDemoForm.StyleChange(ASender: TObject);
begin
  TStyleManager.TrySetStyle(CmbStyle.Text, False);
  ApplyHintColors;
end;

procedure TDemoForm.OptionsClick2(ASender: TObject);
var
  C: TChartBase;
begin
  for C in FCharts do
  begin
    C.Animate := ChkAnim.Checked;
    C.MultiSelect := ChkMulti.Checked;
    C.DescriptionMode := TChartDescriptionMode(CmbDesc.ItemIndex);
    if CmbPalette.ItemIndex <= 0 then C.PaletteName := ''
    else C.PaletteName := CmbPalette.Items[CmbPalette.ItemIndex];
  end;
  LiveTimer.Enabled := ChkLive.Checked;
end;

procedure TDemoForm.GetHint(ASender: TObject; AItem: TChartItem; ASubIndex: Integer; var AText: string);
begin
  AText := AText + ' [#' + IntToStr(AItem.Index) + ']';
end;

{ flux simule : fenetre glissante sur la page active (StreamGraph, Horizon) }
procedure TDemoForm.LiveTick(ASender: TObject);
const
  N = 40;
var
  C: TChartBase;
  I, S, Cnt: Integer;

  function F(AK, AT: Integer): Double;
  begin
    Result := 30 + 18 * Sin((AT + AK * 5) / 6.0) + 8 * Sin((AT * (AK + 2)) / 4.0);
  end;

begin
  if Pages.ActivePageIndex < 0 then Exit;
  C := FCharts[Pages.ActivePageIndex];
  Inc(FTick);
  if C is TStreamGraphCtrl then
  begin
    C.BeginUpdate;
    try
      TStreamGraphCtrl(C).StepLabels.Clear;
      for S := 0 to N - 1 do
        TStreamGraphCtrl(C).StepLabels.Add(IntToStr(FTick + S));
      for I := 0 to C.ItemCount - 1 do
        with TStreamSeries(C.ItemByIndex(I)) do
        begin
          ClearData;
          for S := 0 to N - 1 do AddData(Max(F(I, FTick + S), 2));
        end;
    finally
      C.EndUpdate;
    end;
  end
  else if C is THorizonCtrl then
  begin
    { meme nombre de points que les donnees initiales : sinon la fin de l'axe reste vide }
    Cnt := N;
    if C.ItemCount > 0 then
      if THorizonSeries(C.ItemByIndex(0)).DataCount > 0 then Cnt := THorizonSeries(C.ItemByIndex(0)).DataCount;
    C.BeginUpdate;
    try
      for I := 0 to C.ItemCount - 1 do
        with THorizonSeries(C.ItemByIndex(I)) do
        begin
          ClearData;
          for S := 0 to Cnt - 1 do AddData(F(I, FTick + S) - 30);
        end;
    finally
      C.EndUpdate;
    end;
  end;
end;

procedure TDemoForm.SvgClick(ASender: TObject);
begin
  with TSaveDialog.Create(Self) do
  try
    Filter := 'SVG|*.svg';
    DefaultExt := 'svg';
    FileName := Pages.ActivePage.Caption + '.svg';
    if Execute then FCharts[Pages.ActivePageIndex].ExportSvg(FileName);
  finally
    Free;
  end;
end;

procedure TDemoForm.CsvClick(ASender: TObject);
begin
  with TSaveDialog.Create(Self) do
  try
    Filter := 'CSV|*.csv';
    DefaultExt := 'csv';
    FileName := Pages.ActivePage.Caption + '.csv';
    if Execute then FCharts[Pages.ActivePageIndex].SaveToCsv(FileName);
  finally
    Free;
  end;
end;

procedure TDemoForm.PrintClick(ASender: TObject);
begin
  with TPrintDialog.Create(Self) do
  try
    if Execute then FCharts[Pages.ActivePageIndex].PrintTo(Printer);
  finally
    Free;
  end;
end;

{ capture automatique : un PNG et un SVG par diagramme dans un dossier }
procedure TDemoForm.CaptureClick(ASender: TObject);
var
  Dir: string;
  I, Old: Integer;
begin
  Dir := ExtractFilePath(ParamStr(0)) + 'captures';
  if not InputQuery('Capture', 'Dossier de sortie', Dir) then Exit;
  ForceDirectories(Dir);
  Old := Pages.ActivePageIndex;
  try
    for I := 0 to High(FCharts) do
    begin
      Pages.ActivePageIndex := I;     // un controle masque n'a pas de taille valide
      Application.ProcessMessages;
      FCharts[I].ExportImage(IncludeTrailingPathDelimiter(Dir) + Pages.Pages[I].Caption + '.png');
      FCharts[I].ExportSvg(IncludeTrailingPathDelimiter(Dir) + Pages.Pages[I].Caption + '.svg');
    end;
  finally
    Pages.ActivePageIndex := Old;
  end;
  StatusBar.SimpleText := Format('%d diagrammes exportes dans %s', [Length(FCharts), Dir]);
end;

{ ---- Radar ---- }

procedure TDemoForm.BuildRadar;
var
  C: TRadarCtrl;
  I: Integer;
begin
  C := AddChart(TRadarCtrl, 'Radar', 'Radar anime') as TRadarCtrl;
  RandSeed := 11;
  C.RangeMax := 100;
  C.BeginUpdate;
  try
    for I := 1 to 18 do
      C.AddItem(Random(360), 15 + Random(80), 'Cible ' + IntToStr(I));
  finally
    C.EndUpdate;
  end;
  C.Active := True;
end;

{ ---- Polar ---- }

procedure TDemoForm.BuildPolar;
var
  C: TPolarCtrl;
  S: TPolarSeries;
  A: Integer;
begin
  C := AddChart(TPolarCtrl, 'Polar', 'Courbes polaires') as TPolarCtrl;
  C.ShowLegend := True;
  C.BeginUpdate;
  try
    S := C.AddItem('Rosace r = 80 |cos 2t|');
    S.Closed := True;
    S.Fill := True;
    S.Smooth := True;
    for A := 0 to 71 do
      S.AddData(A * 5, 80 * Abs(Cos(DegToRad(A * 10))));
    S := C.AddItem('Cardioide');
    S.Closed := True;
    S.Smooth := True;
    for A := 0 to 71 do
      S.AddData(A * 5, 45 * (1 + Cos(DegToRad(A * 5))));
  finally
    C.EndUpdate;
  end;
end;

{ ---- Voronoi ---- }

procedure TDemoForm.BuildVoronoi;
var
  C: TVoronoiCtrl;
begin
  C := AddChart(TVoronoiCtrl, 'Voronoi', 'Diagramme de Voronoi') as TVoronoiCtrl;
  C.AddRandomItems(45, 7);
  C.Relax(2);
  C.ColorMode := vcValue;
end;

{ ---- Rose des vents ---- }

procedure TDemoForm.BuildWindRose;
var
  C: TWindRoseCtrl;
  I: Integer;
  A: Double;
begin
  C := AddChart(TWindRoseCtrl, 'Rose des vents', 'Rose des vents') as TWindRoseCtrl;
  C.ShowLegend := True;
  C.BeginUpdate;
  try
    C.AddItem('Vent');
    C.AddItem('Rafales');
    RandSeed := 42;
    I := 0;
    while I < 500 do
    begin
      Inc(I);
      A := 235 + (Random + Random + Random - 1.5) * 90;
      C.AddSample(Frac((A + 360) / 360) * 360, 1 + Random * 2, 0);
      if Random < 0.35 then
        C.AddSample(Frac((A + 380) / 360) * 360, 1, 1);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- arbres (Dendrogramme, Sunburst) ---- }

procedure TDemoForm.FillWorld(ATree: TObject);
type
  TCountry = record N: string; V: Double; end;

  function Add(AParent: Integer; const ACaption: string; AValue: Double): Integer;
  begin
    if ATree is TDendrogramCtrl then
      Result := TDendrogramCtrl(ATree).AddItem(AParent, AValue, ACaption).Index
    else
      Result := TSunburstCtrl(ATree).AddItem(AParent, AValue, ACaption).Index;
  end;

  procedure Group(const AName: string; const ACountries: array of TCountry);
  var
    P, I: Integer;
  begin
    P := Add(-1, AName, 0);
    for I := 0 to High(ACountries) do
      Add(P, ACountries[I].N, ACountries[I].V);
  end;

  function Cn(const AName: string; AValue: Double): TCountry;
  begin
    Result.N := AName;
    Result.V := AValue;
  end;

begin
  Group('Europe', [Cn('France', 68), Cn('Allemagne', 84), Cn('Italie', 59), Cn('Espagne', 48), Cn('Pologne', 38)]);
  Group('Asie', [Cn('Chine', 1410), Cn('Inde', 1428), Cn('Japon', 124), Cn('Indonesie', 277)]);
  Group('Amerique', [Cn('Etats-Unis', 335), Cn('Bresil', 216), Cn('Mexique', 128), Cn('Canada', 40)]);
  Group('Afrique', [Cn('Nigeria', 224), Cn('Egypte', 112), Cn('Ethiopie', 126), Cn('Afrique du Sud', 60)]);
end;

procedure TDemoForm.BuildDendrogram;
var
  C: TDendrogramCtrl;
begin
  C := AddChart(TDendrogramCtrl, 'Dendrogramme', 'Dendrogramme radial') as TDendrogramCtrl;
  C.RangeUnit := 'M hab.';
  C.BorderWidth := 0;                 // pas de cercle exterieur
  FillWorld(C);
end;

procedure TDemoForm.BuildSunburst;
var
  C: TSunburstCtrl;
begin
  C := AddChart(TSunburstCtrl, 'Sunburst', 'Sunburst') as TSunburstCtrl;
  C.RangeUnit := 'M hab.';
  C.ShowPercent := True;
  FillWorld(C);
end;

{ ---- Reseau ---- }

procedure TDemoForm.BuildNetwork;
const
  Names: array[0..11] of string = ('Alice', 'Bob', 'Chloe', 'David', 'Emma', 'Farid',
    'Gabrielle', 'Hugo', 'Ines', 'Jules', 'Karim', 'Lea');
  Links: array[0..19, 0..2] of Integer = (
    (0, 1, 5), (0, 2, 3), (1, 2, 4), (2, 3, 2), (3, 4, 6), (4, 5, 3), (5, 3, 2),
    (6, 7, 5), (7, 8, 4), (8, 6, 3), (2, 6, 1), (9, 10, 5), (10, 11, 4), (11, 9, 3),
    (4, 9, 1), (0, 11, 2), (1, 7, 2), (5, 10, 2), (3, 8, 1), (6, 9, 2));
var
  C: TNetworkCtrl;
  I: Integer;
begin
  C := AddChart(TNetworkCtrl, 'Reseau', 'Reseau de relations') as TNetworkCtrl;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(1 + (I mod 3) * 0.4, Names[I]);
    for I := 0 to High(Links) do
      C.AddLink(Links[I, 0], Links[I, 1], Links[I, 2]);
  finally
    C.EndUpdate;
  end;
  C.Relax(100);
end;

{ ---- Chord ---- }

procedure TDemoForm.BuildChord;
const
  Names: array[0..4] of string = ('Paris', 'Lyon', 'Marseille', 'Lille', 'Bordeaux');
  Flows: array[0..8, 0..2] of Integer = (
    (0, 1, 40), (0, 2, 30), (0, 3, 25), (0, 4, 20), (1, 2, 22),
    (1, 3, 9), (2, 4, 12), (3, 4, 6), (1, 4, 10));
var
  C: TChordCtrl;
  I: Integer;
begin
  C := AddChart(TChordCtrl, 'Chord', 'Flux entre villes') as TChordCtrl;
  C.RangeUnit := 'k trajets';
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Names[I]);
    for I := 0 to High(Flows) do
      C.AddLink(Flows[I, 0], Flows[I, 1], Flows[I, 2]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Spider ---- }

procedure TDemoForm.BuildSpider;
var
  C: TSpiderCtrl;
begin
  C := AddChart(TSpiderCtrl, 'Spider', 'Comparaison de profils') as TSpiderCtrl;
  C.BeginUpdate;
  try
    C.Axes.CommaText := 'Vitesse,Force,Endurance,Technique,Mental,Souplesse';
    with C.AddItem('Alice') do
      SetData([9, 6, 7, 8, 5, 7]);
    with C.AddItem('Bruno') do
      SetData([6, 9, 8, 5, 7, 4]);
    with C.AddItem('Chloe') do
      SetData([7, 5, 6, 9, 9, 8]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Arbres (Treemap / Icicle) ---- }

procedure TDemoForm.FillTree(ATree: TTreeChart);
const
  Names: array[0..9] of string = ('Racine', 'Europe', 'Asie', 'Amerique',
    'France', 'Allemagne', 'Chine', 'Inde', 'USA', 'Bresil');
  Parents: array[0..9] of Integer = (-1, 0, 0, 0, 1, 1, 2, 2, 3, 3);
  Vals: array[0..9] of Double = (0, 0, 0, 0, 67, 83, 140, 140, 33, 21);
var
  I: Integer;
begin
  ATree.BeginUpdate;
  try
    for I := 0 to High(Names) do
      ATree.AddItem(Parents[I], Vals[I], Names[I]);
  finally
    ATree.EndUpdate;
  end;
end;

procedure TDemoForm.BuildTreemap;
begin
  FillTree(AddChart(TTreemapCtrl, 'Treemap', 'Population (M)') as TTreemapCtrl);
end;

procedure TDemoForm.BuildIcicle;
begin
  FillTree(AddChart(TIcicleCtrl, 'Icicle', 'Population (M)') as TIcicleCtrl);
end;

{ ---- Arc diagram ---- }

procedure TDemoForm.BuildArcDiagram;
const
  Names: array[0..6] of string = ('A', 'B', 'C', 'D', 'E', 'F', 'G');
  Links: array[0..7, 0..2] of Integer = (
    (0, 1, 3), (0, 3, 2), (1, 4, 4), (2, 6, 1), (3, 5, 2), (0, 6, 5), (4, 5, 1), (1, 2, 2));
var
  C: TArcDiagramCtrl;
  I: Integer;
begin
  C := AddChart(TArcDiagramCtrl, 'Arc diagram', 'Relations') as TArcDiagramCtrl;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Names[I]);
    for I := 0 to High(Links) do
      C.AddLink(Links[I, 0], Links[I, 1], Links[I, 2]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Waterfall ---- }

procedure TDemoForm.BuildWaterfall;
var
  C: TWaterfallCtrl;
begin
  C := AddChart(TWaterfallCtrl, 'Waterfall', 'Du CA au resultat') as TWaterfallCtrl;
  C.RangeUnit := 'k';
  C.ColorMode := wcByItem;
  C.BeginUpdate;
  try
    C.AddItem(500, wkTotal, 'CA');
    C.AddItem(-180, wkDelta, 'Achats');
    C.AddItem(-120, wkDelta, 'Salaires');
    C.AddItem(0, wkSubtotal, 'Marge');
    C.AddItem(40, wkDelta, 'Subventions');
    C.AddItem(-60, wkDelta, 'Impots');
    C.AddItem(0, wkSubtotal, 'Resultat');
  finally
    C.EndUpdate;
  end;
end;

{ ---- Lollipop ---- }

procedure TDemoForm.BuildLollipop;
const
  Names: array[0..6] of string = ('Python', 'Java', 'C#', 'Delphi', 'Go', 'Rust', 'PHP');
  Vals: array[0..6] of Double = (28, 17, 12, 5, 8, 9, 6);
var
  C: TLollipopCtrl;
  I: Integer;
begin
  C := AddChart(TLollipopCtrl, 'Lollipop', 'Popularite des langages') as TLollipopCtrl;
  C.RangeUnit := '%';
  C.SortOrder := lsDescending;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Vals[I], Names[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Bump ---- }

procedure TDemoForm.BuildBump;
var
  C: TBumpCtrl;
begin
  C := AddChart(TBumpCtrl, 'Bump', 'Classement par saison') as TBumpCtrl;
  C.Steps.CommaText := '2019,2020,2021,2022,2023';
  C.BeginUpdate;
  try
    C.AddItem('Lyon').SetData([1, 2, 3, 3, 4]);
    C.AddItem('Paris').SetData([2, 1, 1, 2, 3]);
    C.AddItem('Nice').SetData([3, 4, 2, 1, 1]);
    C.AddItem('Lille').SetData([4, 3, 4, 4, 2]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Gantt ---- }

procedure TDemoForm.BuildGantt;
var
  C: TGanttCtrl;
  D: TDateTime;
begin
  D := Trunc(Now) - 5;
  C := AddChart(TGanttCtrl, 'Gantt', 'Planning projet') as TGanttCtrl;
  C.BeginUpdate;
  try
    C.AddItem(D, D + 10, 'Analyse').Progress := 100;
    with C.AddItem(D + 10, D + 24, 'Conception') do
    begin
      Progress := 60;
      DependsOn := 0;
    end;
    with C.AddItem(D + 20, D + 45, 'Developpement') do
    begin
      Progress := 25;
      DependsOn := 1;
    end;
    with C.AddItem(D + 40, D + 55, 'Tests') do
    begin
      DependsOn := 2;
    end;
    with C.AddItem(D + 55, D + 55, 'Livraison') do
    begin
      Milestone := True;
      DependsOn := 3;
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Beeswarm ---- }

procedure TDemoForm.BuildBeeswarm;
var
  C: TBeeswarmCtrl;
  G, I: Integer;
  Mu: array[0..2] of Double;
begin
  RandSeed := 42;
  Mu[0] := 50;
  Mu[1] := 65;
  Mu[2] := 58;
  C := AddChart(TBeeswarmCtrl, 'Beeswarm', 'Notes par classe') as TBeeswarmCtrl;
  C.BeginUpdate;
  try
    for G := 0 to 2 do
      with C.AddItem('Classe ' + Chr(Ord('A') + G) ) do
        begin
          I := 0;
          while I < 60 do
          begin
            Inc(I);
            AddData(Mu[G] + (Random + Random + Random - 1.5) * 25);
          end;
        end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Alluvial ---- }

procedure TDemoForm.BuildAlluvial;
var
  C: TAlluvialCtrl;
  A18, A31, A50, Mob, Web, Mag, Oui, Non, Fid, Occ, Perdu: Integer;
begin
  { population constante (100) a chaque etape : chaque colonne est une partition complete }
  C := AddChart(TAlluvialCtrl, 'Alluvial', 'Parcours d''une cohorte de clients') as TAlluvialCtrl;
  C.StageTitles.CommaText := 'Age,Canal,Achat,Fidelite';
  C.RangeUnit := '%';
  C.BeginUpdate;
  try
    A18 := C.AddItem(0, '18-30 ans').Index;
    A31 := C.AddItem(0, '31-50 ans').Index;
    A50 := C.AddItem(0, '50 ans et +').Index;
    Mob := C.AddItem(1, 'Mobile').Index;
    Web := C.AddItem(1, 'Web').Index;
    Mag := C.AddItem(1, 'Magasin').Index;
    Oui := C.AddItem(2, 'Achat').Index;
    Non := C.AddItem(2, 'Sans achat').Index;
    Fid := C.AddItem(3, 'Fidele').Index;
    Occ := C.AddItem(3, 'Occasionnel').Index;
    Perdu := C.AddItem(3, 'Perdu').Index;
    C.AddLink(A18, Mob, 25); C.AddLink(A18, Web, 8);  C.AddLink(A18, Mag, 2);
    C.AddLink(A31, Mob, 10); C.AddLink(A31, Web, 22); C.AddLink(A31, Mag, 8);
    C.AddLink(A50, Mob, 2);  C.AddLink(A50, Web, 8);  C.AddLink(A50, Mag, 15);
    C.AddLink(Mob, Oui, 20); C.AddLink(Mob, Non, 17);
    C.AddLink(Web, Oui, 24); C.AddLink(Web, Non, 14);
    C.AddLink(Mag, Oui, 18); C.AddLink(Mag, Non, 7);
    C.AddLink(Oui, Fid, 30); C.AddLink(Oui, Occ, 25); C.AddLink(Oui, Perdu, 7);
    C.AddLink(Non, Occ, 10); C.AddLink(Non, Perdu, 28);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Gauge ---- }

procedure TDemoForm.BuildGauge;
var
  C: TGaugeCtrl;
begin
  C := AddChart(TGaugeCtrl, 'Gauge', 'Vitesse') as TGaugeCtrl;
  C.RangeMax := 200;
  C.RangeUnit := 'km/h';
  C.MajorTicks := 10;
  C.BeginUpdate;
  try
    C.AddZone(0, 120, clGreen);
    C.AddZone(120, 160, $0000B4FF);
    C.AddZone(160, 200, clRed);
    C.AddItem(135, 'Vitesse');
  finally
    C.EndUpdate;
  end;
end;

{ ---- Bullet ---- }

procedure TDemoForm.BuildBullet;
var
  C: TBulletCtrl;
begin
  C := AddChart(TBulletCtrl, 'Bullet', 'Indicateurs commerciaux') as TBulletCtrl;
  C.BeginUpdate;
  try
    with C.AddItem(275, 250, 'Chiffre d''affaires') do
    begin
      Range1 := 150;
      Range2 := 225;
      Range3 := 300;
    end;
    with C.AddItem(22, 27, 'Marge (%)') do
    begin
      Range1 := 20;
      Range2 := 25;
      Range3 := 30;
    end;
    with C.AddItem(3.2, 2.5, 'Satisfaction') do
    begin
      Range1 := 2;
      Range2 := 3.5;
      Range3 := 5;
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Heatmap ---- }

procedure TDemoForm.BuildHeatmap;
var
  C: THeatmapCtrl;
  R, K: Integer;
  Row: THeatmapRow;
begin
  RandSeed := 7;
  C := AddChart(THeatmapCtrl, 'Heatmap', 'Activite par heure') as THeatmapCtrl;
  C.Columns.CommaText := 'Lun,Mar,Mer,Jeu,Ven,Sam,Dim';
  C.RowColors := True;
  C.BeginUpdate;
  try
    for R := 8 to 19 do
    begin
      Row := C.AddItem(Format('%dh', [R]));
      for K := 0 to 6 do
        if K < 5 then Row.AddData(20 + Random(80))
        else Row.AddData(Random(30));
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Calendar heatmap ---- }

procedure TDemoForm.BuildCalendar;
var
  C: TCalendarHeatmapCtrl;
  D: TDateTime;
  I: Integer;
begin
  RandSeed := 11;
  C := AddChart(TCalendarHeatmapCtrl, 'Calendrier', 'Contributions') as TCalendarHeatmapCtrl;
  C.BeginUpdate;
  try
    D := EncodeDate(YearOf(Date), 1, 1);
    for I := 0 to 364 do
      if Random(100) < 55 then
        C.AddItem(D + I, 1 + Random(10));
  finally
    C.EndUpdate;
  end;
end;

{ ---- Candlestick ---- }

procedure TDemoForm.BuildCandlestick;
var
  C: TCandlestickCtrl;
  I: Integer;
  O, Cl, H, L: Double;
begin
  RandSeed := 5;
  C := AddChart(TCandlestickCtrl, 'Candlestick', 'Cours (30 seances)') as TCandlestickCtrl;
  C.ColorMode := ccByItem;
  C.BeginUpdate;
  try
    Cl := 100;
    for I := 1 to 30 do
    begin
      O := Cl;
      Cl := O + (Random - 0.48) * 6;
      H := Max(O, Cl) + Random * 2.5;
      L := Min(O, Cl) - Random * 2.5;
      C.AddItem(O, H, L, Cl, 'J' + IntToStr(I));
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Violin / Ridgeline ---- }

procedure TDemoForm.FillDistributions(AChart: TChartBase);
const
  Names: array[0..3] of string = ('Paris', 'Lyon', 'Lille', 'Nice');
  Mu: array[0..3] of Double = (14, 15.5, 12, 17.5);
  Sd: array[0..3] of Double = (6, 5, 5.5, 5);
var
  G, I: Integer;
  Grp: TDistributionGroup;
begin
  RandSeed := 21;
  AChart.BeginUpdate;
  try
    for G := 0 to 3 do
    begin
      if AChart is TViolinCtrl then
        Grp := TViolinCtrl(AChart).AddItem(Names[G])
      else
        Grp := TRidgelineCtrl(AChart).AddItem(Names[G]);
      I := 0;
      while I < 150 do
      begin
        Inc(I);
        Grp.AddData(Mu[G] + (Random + Random + Random + Random - 2) * Sd[G] * 1.7);
      end;
    end;
  finally
    AChart.EndUpdate;
  end;
end;

procedure TDemoForm.BuildViolin;
var
  C: TViolinCtrl;
begin
  C := AddChart(TViolinCtrl, 'Violin', 'Temperatures par ville') as TViolinCtrl;
  C.RangeUnit := 'C';
  FillDistributions(C);
end;

procedure TDemoForm.BuildRidgeline;
var
  C: TRidgelineCtrl;
begin
  C := AddChart(TRidgelineCtrl, 'Ridgeline', 'Temperatures par ville') as TRidgelineCtrl;
  C.RangeUnit := 'C';
  FillDistributions(C);
end;

{ ---- Spectrogram ---- }

procedure TDemoForm.BuildSpectrogram;
var
  C: TSpectrogramCtrl;
  S: array of Double;
  I: Integer;
  T, F: Double;
const
  Rate = 8000;
begin
  C := AddChart(TSpectrogramCtrl, 'Spectrogramme', 'Balayage de frequence') as TSpectrogramCtrl;
  SetLength(S, Rate * 2);
  for I := 0 to High(S) do
  begin
    T := I / Rate;
    F := 300 + 1500 * (T / 2);                 // balayage 300 Hz -> 1800 Hz
    S[I] := 0.8 * Sin(2 * Pi * (300 * T + 1500 * T * T / 4)) + 0.3 * Sin(2 * Pi * 3000 * T) +
      (Random - 0.5) * 0.02 + 0 * F;
  end;
  C.SetSamples(S, Rate, 512, 128);
  C.AutoRange := False;
  C.RangeMin := -90;
  C.RangeMax := 0;
end;

{ ---- Dumbbell ---- }

procedure TDemoForm.BuildDumbbell;
const
  Names: array[0..10] of string = ('Paris', 'Lyon', 'Marseille', 'Toulouse', 'Nantes', 'Bordeaux',
    'Lille', 'Rennes', 'Strasbourg', 'Nice', 'Montpellier');
  Avant: array[0..10] of Double = (2150, 1240, 980, 1020, 870, 760, 680, 640, 590, 720, 540);
  Apres: array[0..10] of Double = (2260, 1310, 950, 1100, 930, 820, 640, 710, 610, 700, 610);
var
  C: TDumbbellCtrl;
  I: Integer;
begin
  C := AddChart(TDumbbellCtrl, 'Dumbbell', 'Population des villes (en milliers)') as TDumbbellCtrl;
  C.FromCaption := '2010';
  C.ToCaption := '2020';
  C.SortOrder := dsDeltaDesc;
  C.ColorMode := dcItem;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Avant[I], Apres[I], Names[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- StreamGraph ---- }

procedure TDemoForm.BuildStreamGraph;
const
  Names: array[0..5] of string = ('Rock', 'Jazz', 'Pop', 'Classique', 'Rap', 'Electro');
var
  C: TStreamGraphCtrl;
  K, S: Integer;
  V: Double;
  Item: TStreamSeries;
begin
  C := AddChart(TStreamGraphCtrl, 'StreamGraph', 'Ecoutes par genre') as TStreamGraphCtrl;
  C.BeginUpdate;
  try
    for S := 0 to 23 do
      C.StepLabels.Add('M' + IntToStr(S + 1));
    for K := 0 to 5 do
    begin
      Item := C.AddItem(Names[K]);
      for S := 0 to 23 do
      begin
        V := 20 + 15 * Sin((S + K * 4) / 3.5) + 12 * Exp(-Sqr(S - (K * 4 + 2)) / 18.0);
        Item.AddData(Max(V, 2));
      end;
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Circle packing ---- }

procedure TDemoForm.BuildCirclePacking;
begin
  FillTree(AddChart(TCirclePackingCtrl, 'Circle packing', 'Population (M)') as TCirclePackingCtrl);
end;

{ ---- Coordonnees paralleles ---- }

procedure TDemoForm.BuildParallelCoords;
const
  Groups: array[0..2] of string = ('Citadine', 'Berline', 'SUV');
var
  C: TParallelCoordsCtrl;
  I, G: Integer;
  It: TParallelItem;
  P: Double;
begin
  C := AddChart(TParallelCoordsCtrl, 'Coord. paralleles', 'Vehicules : 5 dimensions') as TParallelCoordsCtrl;
  C.BeginUpdate;
  try
    C.AddAxis('Puissance (ch)');
    C.AddAxis('Poids (kg)');
    C.AddAxis('Conso (L/100)', NaN, NaN, True);
    C.AddAxis('Prix (k)');
    C.AddAxis('Coffre (L)');
    RandSeed := 42;
    for I := 0 to 39 do
    begin
      G := I mod 3;
      P := 60 + G * 50 + Random * 40;
      It := C.AddItem(Groups[G] + ' ' + IntToStr(I + 1));
      It.AddData(P);
      It.AddData(900 + G * 350 + Random * 250);
      It.AddData(4 + P / 40 + Random * 1.5);
      It.AddData(10 + P / 4 + Random * 8);
      It.AddData(250 + G * 150 + Random * 150);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Sankey ---- }

procedure TDemoForm.BuildSankey;
var
  C: TSankeyCtrl;
  Charbon, Gaz, Nucl, Renouv, Elec, Chaleur, Ind, Res, Transp, Pertes: Integer;
begin
  C := AddChart(TSankeyCtrl, 'Sankey', 'Flux d''energie (TWh)') as TSankeyCtrl;
  C.BeginUpdate;
  try
    Charbon := C.AddItem('Charbon').Index;
    Gaz := C.AddItem('Gaz').Index;
    Nucl := C.AddItem('Nucleaire').Index;
    Renouv := C.AddItem('Renouvelables').Index;
    Elec := C.AddItem('Electricite').Index;
    Chaleur := C.AddItem('Chaleur').Index;
    Ind := C.AddItem('Industrie').Index;
    Res := C.AddItem('Residentiel').Index;
    Transp := C.AddItem('Transports').Index;
    Pertes := C.AddItem('Pertes').Index;
    C.AddLink(Charbon, Elec, 60);
    C.AddLink(Gaz, Elec, 90);
    C.AddLink(Gaz, Chaleur, 120);
    C.AddLink(Nucl, Elec, 280);
    C.AddLink(Renouv, Elec, 110);
    C.AddLink(Renouv, Chaleur, 40);
    C.AddLink(Elec, Ind, 150);
    C.AddLink(Elec, Res, 170);
    C.AddLink(Elec, Transp, 20);
    C.AddLink(Elec, Pertes, 200);
    C.AddLink(Chaleur, Ind, 70);
    C.AddLink(Chaleur, Res, 90);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Horizon ---- }

procedure TDemoForm.BuildHorizon;
var
  C: THorizonCtrl;
  K, S: Integer;
  It: THorizonSeries;
begin
  C := AddChart(THorizonCtrl, 'Horizon', 'Ecarts a la moyenne par station') as THorizonCtrl;
  C.UseItemColors := True;
  C.BeginUpdate;
  try
    for S := 0 to 59 do
      C.Steps.Add('J' + IntToStr(S + 1));
    RandSeed := 7;
    for K := 0 to 7 do
    begin
      It := C.AddItem('Station ' + IntToStr(K + 1));
      for S := 0 to 59 do
        It.AddData(10 * Sin((S + K * 5) / (4 + K)) + (Random - 0.5) * 6);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Sankey hierarchique ---- }

procedure TDemoForm.BuildSankeyTree;
var
  C: TSankeyTreeCtrl;
  Tot, Fr, Be, Ext, Web, Mag, Ser: Integer;

  function Grp(AParent: Integer; const ACaption: string): Integer;
  begin
    Result := C.AddItem(AParent, 0, ACaption).Index;
  end;

  procedure Leaf(AParent: Integer; const ACaption: string; AValue: Double);
  begin
    C.AddItem(AParent, AValue, ACaption);
  end;

begin
  C := AddChart(TSankeyTreeCtrl, 'Sankey hierarchique', 'Chiffre d''affaires par zone, canal et gamme') as TSankeyTreeCtrl;
  C.RangeUnit := 'k';
  C.BeginUpdate;
  try
    Tot := Grp(-1, 'CA total');
    Fr := Grp(Tot, 'France');
    Be := Grp(Tot, 'Benelux');
    Ext := Grp(Tot, 'Export');
    Web := Grp(Fr, 'Web');
    Mag := Grp(Fr, 'Magasins');
    Leaf(Web, 'Mobilier', 420);
    Leaf(Web, 'Deco', 260);
    Leaf(Mag, 'Mobilier', 380);
    Leaf(Mag, 'Deco', 180);
    Ser := Grp(Be, 'Web');
    Leaf(Ser, 'Mobilier', 210);
    Leaf(Ser, 'Deco', 130);
    Leaf(Be, 'Magasins', 160);
    Leaf(Ext, 'Web', 340);
    Leaf(Ext, 'Distributeurs', 220);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Organigramme ---- }

procedure TDemoForm.BuildOrgChart;
var
  C: TOrgChartCtrl;
  Dg, Dt, Dc, Df, Ed, Ops: Integer;
begin
  C := AddChart(TOrgChartCtrl, 'Organigramme', 'Organisation de la société') as TOrgChartCtrl;
  C.BeginUpdate;
  try
    Dg := C.AddItem(-1, 1, 'Claire Martin|Directrice générale').Index;
    Dt := C.AddItem(Dg, 1, 'Paul Durand|Technique').Index;
    Dc := C.AddItem(Dg, 1, 'Sofia Rossi|Commercial').Index;
    Df := C.AddItem(Dg, 1, 'Marc Lefèvre|Finance').Index;
    Ed := C.AddItem(Dt, 1, 'Léa Bernard|Développement').Index;
    Ops := C.AddItem(Dt, 1, 'Omar Haddad|Infrastructure').Index;
    C.AddItem(Ed, 1, 'Tom|Développeur');
    C.AddItem(Ed, 1, 'Inès|Développeuse');
    C.AddItem(Ops, 1, 'Karim|Administrateur');
    C.AddItem(Dc, 1, 'Julie|Ventes France');
    C.AddItem(Dc, 1, 'Hugo|Ventes export');
    C.AddItem(Df, 1, 'Nadia|Comptabilité');
  finally
    C.EndUpdate;
  end;
end;

{ ---- Diagramme de processus ---- }

procedure TDemoForm.BuildFlowchart;
var
  C: TFlowchartCtrl;
  Deb, Saisie, Verif, Ok, Acces, Err, Fin: Integer;
begin
  C := AddChart(TFlowchartCtrl, 'Flowchart', 'Authentification d''un utilisateur') as TFlowchartCtrl;
  C.BeginUpdate;
  try
    Deb := C.AddItem(fkTerminator, 'Début').Index;
    Saisie := C.AddItem(fkData, 'Saisie identifiant et mot de passe').Index;
    Verif := C.AddItem(fkProcess, 'Vérifier les identifiants').Index;
    Ok := C.AddItem(fkDecision, 'Identifiants valides ?').Index;
    Acces := C.AddItem(fkProcess, 'Ouvrir la session').Index;
    Err := C.AddItem(fkProcess, 'Afficher une erreur').Index;
    Fin := C.AddItem(fkTerminator, 'Fin').Index;
    C.AddLink(Deb, Saisie);
    C.AddLink(Saisie, Verif);
    C.AddLink(Verif, Ok);
    C.AddLink(Ok, Acces, 1, 'Oui');
    C.AddLink(Ok, Err, 1, 'Non');
    C.AddLink(Err, Saisie, 1, 'Réessayer');
    C.AddLink(Acces, Fin);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Diagramme de sequence ---- }

procedure TDemoForm.BuildSequence;
var
  C: TSequenceCtrl;
  Nav, Api, Auth, Bdd: Integer;
begin
  C := AddChart(TSequenceCtrl, 'Séquence', 'Connexion d''un utilisateur') as TSequenceCtrl;
  C.BeginUpdate;
  try
    Nav := C.AddItem('Navigateur').Index;
    Api := C.AddItem('API').Index;
    Auth := C.AddItem('Service Auth').Index;
    Bdd := C.AddItem('Base de données').Index;
    C.AddMessage(Nav, Api, 'POST /login');
    C.AddMessage(Api, Auth, 'verifier(identifiants)');
    C.AddMessage(Auth, Bdd, 'SELECT utilisateur');
    C.AddMessage(Bdd, Auth, 'utilisateur', True);
    C.AddMessage(Auth, Auth, 'comparer le hash');
    C.AddMessage(Auth, Api, 'jeton', True);
    C.AddMessage(Api, Nav, '200 OK + jeton', True);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Histogramme / Densite ---- }

procedure TDemoForm.BuildHistogram;
var
  C: THistogramCtrl;
  G, I: Integer;
  Grp: TDistributionGroup;
begin
  C := AddChart(THistogramCtrl, 'Histogramme', 'Temps de reponse (ms)') as THistogramCtrl;
  C.GroupMode := hmOverlay;
  C.CategoryTitle := 'Classe (ms)';
  C.ValueTitle := 'Effectif';
  RandSeed := 33;
  C.BeginUpdate;
  try
    for G := 0 to 1 do
    begin
      Grp := C.AddItem(Format('Serveur %s', [Chr(Ord('A') + G)]));
      I := 0;
      while I < 400 do
      begin
        Inc(I);
        Grp.AddData(90 + G * 35 + (Random + Random + Random + Random - 2) * 38);
      end;
    end;
  finally
    C.EndUpdate;
  end;
end;

procedure TDemoForm.BuildDensity;
const
  Names: array[0..2] of string = ('Debutants', 'Confirmes', 'Experts');
  Mu: array[0..2] of Double = (62, 74, 85);
  Sd: array[0..2] of Double = (9, 7, 5);
var
  C: TDensityCtrl;
  G, I: Integer;
  Grp: TDistributionGroup;
begin
  C := AddChart(TDensityCtrl, 'Densite', 'Scores par niveau') as TDensityCtrl;
  C.CategoryTitle := 'Score';
  C.ValueTitle := 'Densite';
  C.ShowRug := True;
  RandSeed := 77;
  C.BeginUpdate;
  try
    for G := 0 to 2 do
    begin
      Grp := C.AddItem(Names[G]);
      I := 0;
      while I < 120 do
      begin
        Inc(I);
        Grp.AddData(Mu[G] + (Random + Random + Random + Random - 2) * Sd[G] * 1.7);
      end;
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Pie / Donut ---- }

procedure TDemoForm.BuildPie;
const
  Names: array[0..5] of string = ('Europe', 'Asie', 'Amerique du Nord', 'Amerique du Sud', 'Afrique', 'Oceanie');
  Vals: array[0..5] of Double = (28, 34, 18, 9, 8, 3);
var
  C: TPieCtrl;
  I: Integer;
begin
  C := AddChart(TPieCtrl, 'Camembert / donut', 'Ventes par region') as TPieCtrl;
  C.RangeUnit := 'M';
  C.InnerRadius := 45;
  C.ShowTotal := True;
  C.SortOrder := psDescending;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Vals[I], Names[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Box plot ---- }

procedure TDemoForm.BuildBoxPlot;
var
  C: TBoxPlotCtrl;
begin
  C := AddChart(TBoxPlotCtrl, 'Box plot', 'Temperatures par ville') as TBoxPlotCtrl;
  C.RangeUnit := 'C';
  FillDistributions(C);
end;

{ ---- Funnel ---- }

procedure TDemoForm.BuildFunnel;
const
  Names: array[0..4] of string = ('Visiteurs', 'Inscrits', 'Essais', 'Abonnes', 'Fideles');
  Vals: array[0..4] of Double = (12000, 4800, 2100, 900, 540);
var
  C: TFunnelCtrl;
  I: Integer;
begin
  C := AddChart(TFunnelCtrl, 'Funnel', 'Parcours de conversion') as TFunnelCtrl;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Vals[I], Names[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Mind map ---- }

procedure TDemoForm.BuildMindMap;
const
  Branches: array[0..4] of string = ('Contenu', 'Technique', 'Marketing', 'Equipe', 'Budget');
  Leaves: array[0..4] of string = ('Textes|Images|Videos', 'Frontend|Backend|Hebergement',
    'SEO|Reseaux|Newsletter', 'Design|Developpement', 'Licences|Prestataires');
var
  C: TMindMapCtrl;
  Root, Br, I, J: Integer;
  L: TStringList;
begin
  C := AddChart(TMindMapCtrl, 'Mind map', 'Projet de site web') as TMindMapCtrl;
  L := TStringList.Create;
  C.BeginUpdate;
  try
    L.Delimiter := '|';
    L.StrictDelimiter := True;
    Root := C.AddItem(-1, 1, 'Site web').Index;
    for I := 0 to High(Branches) do
    begin
      Br := C.AddItem(Root, 1, Branches[I]).Index;
      L.DelimitedText := Leaves[I];
      for J := 0 to L.Count - 1 do
        C.AddItem(Br, 1, L[J]);
    end;
  finally
    C.EndUpdate;
    L.Free;
  end;
end;

{ ---- Bubble chart ---- }

procedure TDemoForm.BuildBubble;
const
  Names: array[0..3] of string = ('Europe', 'Asie', 'Amerique', 'Afrique');
  Pays: array[0..11] of string = ('FR', 'DE', 'IT', 'CN', 'IN', 'JP', 'US', 'BR', 'MX', 'NG', 'EG', 'ZA');
  PIB: array[0..11] of Double = (42, 48, 36, 12, 2.5, 39, 65, 9, 10, 2.1, 3.6, 6.9);
  Esp: array[0..11] of Double = (82.5, 81, 83, 78, 70, 84.5, 78.5, 75.5, 75, 54, 72, 64);
  Pop: array[0..11] of Double = (68, 83, 59, 1410, 1430, 124, 335, 215, 128, 223, 112, 60);
var
  C: TBubbleCtrl;
  S: array[0..3] of TBubbleSeries;
  I: Integer;
begin
  C := AddChart(TBubbleCtrl, 'Bubble chart', 'Richesse, esperance de vie et population') as TBubbleCtrl;
  C.CategoryTitle := 'PIB par habitant (k$)';
  C.ValueTitle := 'Esperance de vie (ans)';
  C.SizeTitle := 'population (M)';
  C.BeginUpdate;
  try
    for I := 0 to 3 do
      S[I] := C.AddItem(Names[I]);
    S[0].AddPoint(PIB[0], Esp[0], Pop[0], Pays[0]);
    S[0].AddPoint(PIB[1], Esp[1], Pop[1], Pays[1]);
    S[0].AddPoint(PIB[2], Esp[2], Pop[2], Pays[2]);
    S[1].AddPoint(PIB[3], Esp[3], Pop[3], Pays[3]);
    S[1].AddPoint(PIB[4], Esp[4], Pop[4], Pays[4]);
    S[1].AddPoint(PIB[5], Esp[5], Pop[5], Pays[5]);
    S[2].AddPoint(PIB[6], Esp[6], Pop[6], Pays[6]);
    S[2].AddPoint(PIB[7], Esp[7], Pop[7], Pays[7]);
    S[2].AddPoint(PIB[8], Esp[8], Pop[8], Pays[8]);
    S[3].AddPoint(PIB[9], Esp[9], Pop[9], Pays[9]);
    S[3].AddPoint(PIB[10], Esp[10], Pop[10], Pays[10]);
    S[3].AddPoint(PIB[11], Esp[11], Pop[11], Pays[11]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Line chart ---- }

procedure TDemoForm.BuildLine;
const
  Names: array[0..2] of string = ('Paris', 'Madrid', 'Oslo');
  Months: array[0..11] of string = ('Jan', 'Fev', 'Mar', 'Avr', 'Mai', 'Juin', 'Juil', 'Aout', 'Sep', 'Oct', 'Nov', 'Dec');
  Base: array[0..2] of Double = (12, 16, 6);
  Amp: array[0..2] of Double = (8, 10, 11);
var
  C: TLineCtrl;
  K, S: Integer;
  Item: TValueSeries;
begin
  C := AddChart(TLineCtrl, 'Line chart', 'Temperature moyenne par mois') as TLineCtrl;
  C.Smooth := True;
  C.ZeroBased := False;
  C.ValueTitle := 'Temperature (°C)';
  C.BeginUpdate;
  try
    for S := 0 to 11 do
      C.StepLabels.Add(Months[S]);
    for K := 0 to 2 do
    begin
      Item := C.AddItem(Names[K]);
      for S := 0 to 11 do
        Item.AddData(Base[K] - Amp[K] * Cos((S + 0.5) * Pi / 6));
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Bar chart ---- }

procedure TDemoForm.BuildBar;
const
  Names: array[0..2] of string = ('Logiciels', 'Services', 'Materiel');
  Vals: array[0..2, 0..3] of Double = ((120, 135, 150, 180), (80, 85, 95, 100), (60, 55, 70, 90));
var
  C: TBarCtrl;
  K, S: Integer;
  Item: TValueSeries;
begin
  C := AddChart(TBarCtrl, 'Bar chart', 'Chiffre d''affaires par trimestre (k€)') as TBarCtrl;
  C.BeginUpdate;
  try
    C.StepLabels.Add('T1');
    C.StepLabels.Add('T2');
    C.StepLabels.Add('T3');
    C.StepLabels.Add('T4');
    for K := 0 to 2 do
    begin
      Item := C.AddItem(Names[K]);
      for S := 0 to 3 do
        Item.AddData(Vals[K, S]);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Area chart ---- }

procedure TDemoForm.BuildArea;
const
  Names: array[0..3] of string = ('Solaire', 'Eolien', 'Hydraulique', 'Nucleaire');
var
  C: TAreaCtrl;
  K, S: Integer;
  Item: TValueSeries;
  V: Double;
begin
  C := AddChart(TAreaCtrl, 'Area chart', 'Production electrique par source (TWh)') as TAreaCtrl;
  C.AreaMode := amStacked;
  C.FillOpacity := 85;
  C.BeginUpdate;
  try
    for S := 0 to 11 do
      C.StepLabels.Add(IntToStr(2013 + S));
    for K := 0 to 3 do
    begin
      Item := C.AddItem(Names[K]);
      for S := 0 to 11 do
      begin
        case K of
          0: V := 2 + S * 2.2;
          1: V := 10 + S * 3;
          2: V := 55 + 6 * Sin(S / 1.7);
        else
          V := 400 - S * 3.5;
        end;
        Item.AddData(V);
      end;
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Scatter plot ---- }

procedure TDemoForm.BuildScatter;
const
  Names: array[0..1] of string = ('Debutants', 'Confirmes');
var
  C: TScatterCtrl;
  K, I: Integer;
  S: TScatterSeries;
  X, Y: Double;
begin
  C := AddChart(TScatterCtrl, 'Scatter plot', 'Heures de revision et note obtenue') as TScatterCtrl;
  C.CategoryTitle := 'Heures de revision';
  C.ValueTitle := 'Note /20';
  C.ShowTrend := True;
  C.BeginUpdate;
  try
    for K := 0 to 1 do
    begin
      S := C.AddItem(Names[K]);
      for I := 0 to 24 do
      begin
        X := 2 + I * 0.9 + 3 * Sin(I * 1.7 + K);
        Y := 4 + K * 3 + 0.45 * X + 1.8 * Sin(I * 2.3 + K * 2);
        S.AddPoint(X, Min(Y, 20));
      end;
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Venn ---- }

procedure TDemoForm.BuildVenn;
var
  C: TVennCtrl;
begin
  C := AddChart(TVennCtrl, 'Venn', 'Competences de l''equipe (personnes)') as TVennCtrl;
  C.BeginUpdate;
  try
    C.AddItem(40, 'Delphi');
    C.AddItem(30, 'SQL');
    C.AddItem(24, 'Web');
    C.AddOverlap(0, 1, 16);
    C.AddOverlap(0, 2, 8);
    C.AddOverlap(1, 2, 9);
    C.AddTriple(5);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Choropleth ---- }

procedure TDemoForm.BuildChoropleth;
const
  Codes: array[0..23] of string = ('FRA', 'DEU', 'ITA', 'ESP', 'GBR', 'PRT', 'NLD', 'BEL', 'CHE', 'SWE',
    'NOR', 'POL', 'USA', 'CAN', 'MEX', 'BRA', 'ARG', 'CHN', 'IND', 'JPN', 'AUS', 'ZAF', 'EGY', 'RUS');
  Pop: array[0..23] of Double = (68, 83, 59, 48, 67, 10, 18, 12, 9, 10, 5, 38, 335, 40, 128, 215, 46,
    1410, 1430, 124, 26, 60, 112, 144);
var
  C: TChoroplethCtrl;
  I: Integer;
begin
  C := AddChart(TChoroplethCtrl, 'Choropleth', 'Population (millions)') as TChoroplethCtrl;
  C.RangeUnit := 'M';
  C.BeginUpdate;
  try
    for I := 0 to 23 do
      C.AddItem(Codes[I], Pop[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Pareto ---- }

procedure TDemoForm.BuildPareto;
const
  Causes: array[0..6] of string = ('Mauvais réglage', 'Panne capteur', 'Erreur de saisie', 'Usure outil',
    'Coupure réseau', 'Poussière', 'Autres');
  Counts: array[0..6] of Double = (128, 74, 45, 31, 19, 11, 9);
var
  C: TParetoCtrl;
  I: Integer;
begin
  C := AddChart(TParetoCtrl, 'Pareto', 'Causes d''arrêt de production') as TParetoCtrl;
  C.ValueTitle := 'Incidents';
  C.BeginUpdate;
  try
    for I := 0 to High(Causes) do
      C.AddItem(Counts[I], Causes[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Marimekko ---- }

procedure TDemoForm.BuildMarimekko;
const
  Names: array[0..2] of string = ('Logiciels', 'Services', 'Matériel');
  Regions: array[0..3] of string = ('Europe', 'Amérique', 'Asie', 'Afrique');
  Vals: array[0..2, 0..3] of Double = ((180, 220, 140, 20), (120, 90, 110, 30), (60, 40, 150, 25));
var
  C: TMarimekkoCtrl;
  K, S: Integer;
  Item: TValueSeries;
begin
  C := AddChart(TMarimekkoCtrl, 'Marimekko', 'Chiffre d''affaires par région et par produit (M€)') as TMarimekkoCtrl;
  C.ShowItemLabels := True;
  C.BeginUpdate;
  try
    for S := 0 to 3 do
      C.StepLabels.Add(Regions[S]);
    for K := 0 to 2 do
    begin
      Item := C.AddItem(Names[K]);
      for S := 0 to 3 do
        Item.AddData(Vals[K, S]);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Sparkline ---- }

procedure TDemoForm.BuildSparkline;
const
  Names: array[0..3] of string = ('Visites', 'Ventes', 'Marge', 'Retours');
  Base: array[0..3] of Double = (50, 30, 20, 8);
  Amp: array[0..3] of Double = (12, 9, 5, 4);
var
  C: TSparklineCtrl;
  K, S: Integer;
  Item: TValueSeries;
begin
  C := AddChart(TSparklineCtrl, 'Sparkline', 'Indicateurs mensuels') as TSparklineCtrl;
  C.ShowItemLabels := True;
  C.BeginUpdate;
  try
    for S := 1 to 12 do
      C.StepLabels.Add(IntToStr(S));
    for K := 0 to 3 do
    begin
      Item := C.AddItem(Names[K]);
      for S := 0 to 11 do
        Item.AddData(Base[K] + Amp[K] * Sin((S + K) / 1.8));
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Hexbin ---- }

procedure TDemoForm.BuildHexbin;
var
  C: THexbinCtrl;
  S: TScatterSeries;
  I: Integer;
  X, Y: Double;

  function Gauss: Double;
  var
    J: Integer;
  begin
    Result := -6;
    for J := 1 to 12 do
      Result := Result + Random;
  end;

begin
  C := AddChart(THexbinCtrl, 'Hexbin', 'Densité de mesures') as THexbinCtrl;
  C.CategoryTitle := 'X';
  C.ValueTitle := 'Y';
  RandSeed := 42;
  C.BeginUpdate;
  try
    S := C.AddItem('Mesures');
    for I := 1 to 600 do
    begin
      if I mod 2 = 0 then
      begin
        X := 30 + 9 * Gauss;
        Y := 35 + 7 * Gauss;
      end
      else
      begin
        X := 62 + 12 * Gauss;
        Y := 58 + 10 * Gauss;
      end;
      S.AddPoint(X, Y);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Timeline ---- }

procedure TDemoForm.BuildTimeline;
var
  C: TTimelineCtrl;
  D: TDateTime;
begin
  D := EncodeDate(2026, 1, 5);
  C := AddChart(TTimelineCtrl, 'Timeline', 'Chronologie du projet') as TTimelineCtrl;
  C.BeginUpdate;
  try
    C.AddItem(D + 7, 0, 'Lancement du projet');
    C.AddItem(D + 7, D + 46, 'Phase d''analyse');
    C.AddItem(D + 49, D + 88, 'Prototype');
    C.AddItem(D + 64, 0, 'Revue de conception');
    C.AddItem(D + 91, D + 186, 'Développement');
    C.AddItem(D + 147, 0, 'Version bêta');
    C.AddItem(D + 189, D + 214, 'Recette');
    C.AddItem(D + 239, 0, 'Mise en production');
    C.AddItem(D + 239, D + 270, 'Support renforcé');
  finally
    C.EndUpdate;
  end;
end;

{ ---- Pert ---- }

procedure TDemoForm.BuildPert;
var
  C: TPertCtrl;
  Cad, Conc, Maq, Dev, Tst, Doc, Form, Liv: Integer;
begin
  C := AddChart(TPertCtrl, 'Pert', 'Réseau de tâches (jours)') as TPertCtrl;
  C.BeginUpdate;
  try
    Cad := C.AddItem('Cadrage', 3).Index;
    Conc := C.AddItem('Conception', 5).Index;
    Maq := C.AddItem('Maquettes', 4).Index;
    Dev := C.AddItem('Développement', 10).Index;
    Tst := C.AddItem('Tests', 4).Index;
    Doc := C.AddItem('Documentation', 6).Index;
    Form := C.AddItem('Formation', 3).Index;
    Liv := C.AddItem('Livraison', 1).Index;
    C.AddLink(Cad, Conc);
    C.AddLink(Cad, Maq);
    C.AddLink(Conc, Dev);
    C.AddLink(Maq, Dev);
    C.AddLink(Dev, Tst);
    C.AddLink(Conc, Doc);
    C.AddLink(Tst, Form);
    C.AddLink(Doc, Form);
    C.AddLink(Form, Liv);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Tornado ---- }

procedure TDemoForm.BuildTornado;
const
  Ages: array[0..8] of string = ('0-9', '10-19', '20-29', '30-39', '40-49', '50-59', '60-69', '70-79', '80+');
  Men: array[0..8] of Double = (3.9, 4.1, 4.0, 4.2, 4.3, 4.2, 3.8, 2.7, 1.2);
  Women: array[0..8] of Double = (3.7, 3.9, 3.9, 4.2, 4.4, 4.4, 4.2, 3.4, 2.1);
var
  C: TTornadoCtrl;
  I: Integer;
  M, W: TValueSeries;
begin
  C := AddChart(TTornadoCtrl, 'Tornado', 'Pyramide des âges (millions)') as TTornadoCtrl;
  C.Mode := tmPyramid;
  C.CategoryTitle := 'Âge';
  C.BeginUpdate;
  try
    M := C.AddItem('Hommes');
    W := C.AddItem('Femmes');
    for I := 0 to High(Ages) do
    begin
      C.StepLabels.Add(Ages[I]);
      M.AddData(Men[I]);
      W.AddData(Women[I]);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Waffle ---- }

procedure TDemoForm.BuildWaffle;
const
  Names: array[0..3] of string = ('Mobile', 'Ordinateur', 'Tablette', 'Autres');
  Share: array[0..3] of Double = (54, 33, 9, 4);
var
  C: TWaffleCtrl;
  I: Integer;
begin
  C := AddChart(TWaffleCtrl, 'Waffle', 'Visites par type d''appareil') as TWaffleCtrl;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Share[I], Names[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- UpSet ---- }

procedure TDemoForm.BuildUpSet;
const
  Combos: array[0..10] of string = ('Delphi', 'SQL', 'Web', 'Python', 'Delphi+SQL', 'SQL+Web', 'Delphi+Web',
    'SQL+Python', 'Web+Python', 'Delphi+SQL+Web', 'SQL+Web+Python');
  Counts: array[0..10] of Double = (12, 9, 14, 7, 8, 6, 3, 4, 5, 5, 2);
var
  C: TUpSetCtrl;
  I: Integer;
begin
  C := AddChart(TUpSetCtrl, 'UpSet', 'Compétences de l''équipe (personnes)') as TUpSetCtrl;
  C.BeginUpdate;
  try
    for I := 0 to High(Combos) do
      C.AddItem(Counts[I], Combos[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- Contour ---- }

procedure TDemoForm.BuildContour;
var
  C: TContourCtrl;
  S: TScatterSeries;
  I: Integer;

  function Gauss: Double;
  var
    J: Integer;
  begin
    Result := -6;
    for J := 1 to 12 do
      Result := Result + Random;
  end;

begin
  C := AddChart(TContourCtrl, 'Contour', 'Densité de mesures') as TContourCtrl;
  C.CategoryTitle := 'X';
  C.ValueTitle := 'Y';
  RandSeed := 42;
  C.BeginUpdate;
  try
    S := C.AddItem('Mesures');
    for I := 1 to 500 do
      if I mod 2 = 0 then
        S.AddPoint(30 + 9 * Gauss, 35 + 7 * Gauss)
      else
        S.AddPoint(62 + 12 * Gauss, 58 + 10 * Gauss);
  finally
    C.EndUpdate;
  end;
end;

{ ---- ControlChart ---- }

procedure TDemoForm.BuildControlChart;
var
  C: TControlChartCtrl;
  S: TValueSeries;
  I: Integer;
  V: Double;
begin
  C := AddChart(TControlChartCtrl, 'ControlChart', 'Diamètre de pièces (mm)') as TControlChartCtrl;
  C.ValueTitle := 'Diamètre';
  C.BaselineCount := 20;
  RandSeed := 7;
  C.BeginUpdate;
  try
    S := C.AddItem('Mesure');
    for I := 1 to 36 do
    begin
      C.StepLabels.Add(IntToStr(I));
      V := 10 + 0.05 * (Random + Random + Random + Random - 2);
      if I = 24 then V := V + 0.2;
      if I > 28 then V := V + 0.06;
      S.AddData(V);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Renko ---- }

procedure TDemoForm.BuildRenko;
var
  C: TRenkoCtrl;
  I: Integer;
begin
  C := AddChart(TRenkoCtrl, 'Renko', 'Cours de clôture (briques de 5 €)') as TRenkoCtrl;
  C.BrickSize := 5;
  C.BeginUpdate;
  try
    for I := 0 to 79 do
      C.AddItem(Round((100 + 14 * Sin(I / 5) + 6 * Sin(I / 1.7) + I * 0.25) * 100) / 100, 'J' + IntToStr(I + 1));
  finally
    C.EndUpdate;
  end;
end;

{ ---- Kagi ---- }

procedure TDemoForm.BuildKagi;
var
  C: TKagiCtrl;
  I: Integer;
begin
  C := AddChart(TKagiCtrl, 'Kagi', 'Cours de clôture (inversion de 5 €)') as TKagiCtrl;
  C.BrickSize := 5;
  C.BeginUpdate;
  try
    for I := 0 to 79 do
      C.AddItem(Round((100 + 12 * Sin(I / 6) + 7 * Sin(I / 1.9) - I * 0.1) * 100) / 100, 'J' + IntToStr(I + 1));
  finally
    C.EndUpdate;
  end;
end;

{ ---- RadialBar ---- }

procedure TDemoForm.BuildRadialBar;
const
  Names: array[0..4] of string = ('Ventes', 'Marketing', 'Support', 'R&D', 'Qualité');
  Vals: array[0..4] of Double = (82, 68, 54, 41, 27);
var
  C: TRadialBarCtrl;
  I: Integer;
begin
  C := AddChart(TRadialBarCtrl, 'RadialBar', 'Avancement des objectifs (%)') as TRadialBarCtrl;
  C.MaxValue := 100;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddItem(Vals[I], Names[I]);
  finally
    C.EndUpdate;
  end;
end;

{ ---- FanChart ---- }

procedure TDemoForm.BuildFanChart;
var
  C: TFanChartCtrl;
  I: Integer;
  B, S80, S95: Double;
begin
  C := AddChart(TFanChartCtrl, 'FanChart', 'Prévision des ventes (k€) et incertitude') as TFanChartCtrl;
  C.AddItem('Prévision');
  C.AddItem('Bas 80 %');
  C.AddItem('Haut 80 %');
  C.AddItem('Bas 95 %');
  C.AddItem('Haut 95 %');
  C.BeginUpdate;
  try
    for I := 0 to 11 do
    begin
      B := 100 + 3 * I + 2 * Sin(I / 2);
      S80 := 3 + 1.6 * I;
      S95 := 5 + 2.8 * I;
      C.StepLabels.Add('M' + IntToStr(I + 1));
      C.Items[0].AddData(B);
      C.Items[1].AddData(B - S80);
      C.Items[2].AddData(B + S80);
      C.Items[3].AddData(B - S95);
      C.Items[4].AddData(B + S95);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- BlandAltman ---- }

procedure TDemoForm.BuildBlandAltman;
var
  C: TBlandAltmanCtrl;
  S: TScatterSeries;
  I: Integer;
  A: Double;
begin
  C := AddChart(TBlandAltmanCtrl, 'BlandAltman', 'Tension artérielle : tensiomètre A et B (mmHg)') as TBlandAltmanCtrl;
  C.CategoryTitle := 'Moyenne (A + B) / 2';
  C.ValueTitle := 'Écart A - B';
  C.BeginUpdate;
  try
    S := C.AddItem('Patients');
    for I := 0 to 29 do
    begin
      A := 100 + I * 2.5 + 4 * Sin(I * 1.3);
      S.AddPoint(A, A - 1.5 + 3 * Sin(I * 2.1 + 1));
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Ternary ---- }

procedure TDemoForm.BuildTernary;
const
  Names: array[0..2] of string = ('Cultures', 'Forêts', 'Prairies');
  CA: array[0..2] of Double = (45, 25, 15);
  CB: array[0..2] of Double = (35, 40, 50);
var
  C: TTernaryCtrl;
  K, I: Integer;
  S: TBubbleSeries;
  A, B: Double;
begin
  C := AddChart(TTernaryCtrl, 'Ternary', 'Texture des sols (sable / limon / argile, %)') as TTernaryCtrl;
  C.LabelA := 'Sable';
  C.LabelB := 'Limon';
  C.LabelC := 'Argile';
  C.BeginUpdate;
  try
    for K := 0 to 2 do
    begin
      S := C.AddItem(Names[K]);
      for I := 0 to 7 do
      begin
        A := CA[K] + 6 * Sin(I * 1.9 + K);
        B := CB[K] + 6 * Sin(I * 2.7 + K * 2);
        S.AddPoint(A, B, 100 - A - B);
      end;
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Splom ---- }

procedure TDemoForm.BuildSplom;
const
  Names: array[0..3] of string = ('Sépale long.', 'Sépale larg.', 'Pétale long.', 'Pétale larg.');
var
  C: TSplomCtrl;
  I, G: Integer;
begin
  C := AddChart(TSplomCtrl, 'Splom', 'Mesures de 60 plantes (cm), couleur = longueur du pétale') as TSplomCtrl;
  C.ColorMode := pcByAxis;
  C.ColorAxis := 2;
  C.BeginUpdate;
  try
    for I := 0 to High(Names) do
      C.AddAxis(Names[I]);
    for I := 0 to 59 do
    begin
      G := I div 20;
      C.AddItem('P' + IntToStr(I + 1)).SetData([5 + 0.8 * G + 0.5 * Sin(I * 1.3), 3.4 - 0.3 * G + 0.3 * Sin(I * 2.1 + G),
        1.5 + 2.2 * G + 0.4 * Sin(I * 1.7), 0.3 + 0.7 * G + 0.15 * Sin(I * 2.9)]);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- Smith ---- }

procedure TDemoForm.BuildSmith;
var
  C: TSmithCtrl;
  A, B: TScatterSeries;
  I: Integer;
  F: Double;
  Cap: string;
begin
  C := AddChart(TSmithCtrl, 'Smith', 'Impédance d''une antenne de 1 à 2 GHz (normalisée)') as TSmithCtrl;
  C.BeginUpdate;
  try
    A := C.AddItem('Avant adaptation');
    B := C.AddItem('Après adaptation');
    for I := 0 to 20 do
    begin
      F := I / 20;
      Cap := FormatFloat('0.00', 1 + F) + ' GHz';
      A.AddPoint(1.2 + 0.9 * Cos(F * 5), 1.6 * Sin(F * 5.5), Cap);
      B.AddPoint(1 + 0.25 * Cos(F * 5), 0.4 * Sin(F * 5.5), Cap);
    end;
  finally
    C.EndUpdate;
  end;
end;

{ ---- WordCloud ---- }

procedure TDemoForm.BuildWordCloud;
const
  Words: array[0..29] of string = ('Delphi', 'VCL', 'FireMonkey', 'Component', 'Object Pascal', 'Unit', 'Package',
    'Form', 'Event', 'Property', 'Class', 'Record', 'Generics', 'Thread', 'FireDAC', 'DataSet', 'Grid', 'Chart',
    'Canvas', 'Bitmap', 'Registry', 'Compiler', 'Debugger', 'IDE', 'Style', 'Interface', 'Exception', 'Stream',
    'Message', 'Handle');
  Weights: array[0..29] of Double = (100, 85, 60, 70, 55, 40, 38, 45, 42, 48, 52, 30, 36, 33, 58, 44, 28, 50,
    35, 26, 18, 32, 30, 34, 22, 31, 24, 20, 16, 12);
var
  C: TWordCloudCtrl;
  I: Integer;
begin
  C := AddChart(TWordCloudCtrl, 'WordCloud', 'Vocabulaire Delphi (fréquence relative)') as TWordCloudCtrl;
  C.BeginUpdate;
  try
    for I := 0 to High(Words) do
      C.AddItem(Weights[I], Words[I]);
  finally
    C.EndUpdate;
  end;
end;

end.
