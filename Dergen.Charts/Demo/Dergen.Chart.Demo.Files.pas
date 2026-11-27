{******************************************************************************
 * Dergen.Chart.Demo.Files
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
unit Dergen.Chart.Demo.Files;

{ Sources de donnees de la demonstration : fichiers CSV, JSON et XML (dossier data\).
  Chaque jeu de donnees (scenario) est associe a une classe de diagramme et a un mapping de champs ;
  l'interface (TChartFeed) est la meme pour toutes les sources et tous les composants.
  Les sources SQL (FireDAC) sont dans la demonstration dediee : DemoFireDAC. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.StrUtils, System.Generics.Collections,
  Dergen.Chart.Base, Dergen.Chart.Data, Dergen.Chart.Data.Docs,
  Dergen.Chart.Lollipop, Dergen.Chart.Waterfall, Dergen.Chart.Gauge, Dergen.Chart.Pie,
  Dergen.Chart.Funnel, Dergen.Chart.Bullet, Dergen.Chart.Dumbbell, Dergen.Chart.Candlestick,
  Dergen.Chart.Radar, Dergen.Chart.Voronoi, Dergen.Chart.Gantt, Dergen.Chart.CalendarHeatmap,
  Dergen.Chart.Spider, Dergen.Chart.Bump, Dergen.Chart.Heatmap, Dergen.Chart.Horizon,
  Dergen.Chart.StreamGraph, Dergen.Chart.ParallelCoords, Dergen.Chart.WindRose,
  Dergen.Chart.Spectrogram, Dergen.Chart.Beeswarm, Dergen.Chart.Violin, Dergen.Chart.Ridgeline,
  Dergen.Chart.BoxPlot, Dergen.Chart.Histogram, Dergen.Chart.Density, Dergen.Chart.Polar,
  Dergen.Chart.Bubble, Dergen.Chart.Sankey, Dergen.Chart.Alluvial, Dergen.Chart.Chord,
  Dergen.Chart.ArcDiagram, Dergen.Chart.Network, Dergen.Chart.Flowchart, Dergen.Chart.Sequence,
  Dergen.Chart.Treemap, Dergen.Chart.Sunburst, Dergen.Chart.Icicle, Dergen.Chart.CirclePacking,
  Dergen.Chart.SankeyTree, Dergen.Chart.Dendrogram, Dergen.Chart.OrgChart, Dergen.Chart.MindMap,
  Dergen.Chart.Line, Dergen.Chart.Bar, Dergen.Chart.Area, Dergen.Chart.Scatter, Dergen.Chart.Venn,
  Dergen.Chart.Choropleth, Dergen.Chart.Pareto, Dergen.Chart.Marimekko, Dergen.Chart.Sparkline,
  Dergen.Chart.Hexbin, Dergen.Chart.Timeline, Dergen.Chart.Pert, Dergen.Chart.Tornado,
  Dergen.Chart.Waffle, Dergen.Chart.UpSet, Dergen.Chart.Contour, Dergen.Chart.ControlChart,
  Dergen.Chart.Renko, Dergen.Chart.Kagi, Dergen.Chart.RadialBar, Dergen.Chart.FanChart,
  Dergen.Chart.BlandAltman, Dergen.Chart.Ternary, Dergen.Chart.Splom, Dergen.Chart.Smith,
  Dergen.Chart.WordCloud;

const
  { dossier du site ou sont deposes les fichiers de la demonstration (voir demo_Delphi\LISEZMOI.txt) }
  DemoWebBase = 'https://www.derriennic.fr/demo_Delphi/';

type
  TChartClass = class of TChartBase;

  TFileScenario = record
    Name: string;
    ChartClass: TChartClass;
    Layout: TChartDataLayout;
    CsvFile: string;        // fichier source : .csv, .json ou .xml selon l'extension
    Path: string;           // JSON / XML : RecordsPath
    Children: string;       // JSON : ChildrenField ; XML : non vide = Nested
    CaptionField, ValueFields, SeriesField, StepField, KeyField, ParentField, TargetField: string;
    Title: string;
  end;

  TDemoFileSources = class(TComponent)
  private
    FCsv: TChartCsvFeed;
    FJson: TChartJsonFeed;
    FXml: TChartXmlFeed;
    FScenarios: TArray<TFileScenario>;
    procedure DefineScenarios;
    procedure AddCsvScenario(const AName, AFile: string; AClass: TChartClass;
      ALayout: TChartDataLayout; const ACaption, AValues: string; const ASeries: string = '';
      const AStep: string = ''; const AKey: string = ''; const AParent: string = '';
      const ATarget: string = ''; const ATitle: string = '');
    procedure AddDocScenario(const AName, AFile, APath, AChildren: string; AClass: TChartClass;
      ALayout: TChartDataLayout; const ACaption, AValues: string; const AKey: string = '';
      const AParent: string = ''; const ATarget: string = ''; const ATitle: string = '');
    procedure AddFileScenarios(AClass: TChartClass; const AName: string; ALayout: TChartDataLayout;
      const ACaption, AValues, ASeries, AStep, AKey, AParent, ATarget: string; ATree: Boolean;
      const ATitle: string);
    procedure ApplyMapping(AFeed: TChartFeed; AChart: TChartBase; const AStep: TFileScenario);
    function DataFile(const AName: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { indices des jeux de donnees compatibles avec AClass ; remplit AList avec leurs noms }
    procedure ListFor(AClass: TClass; AList: TStrings; AIndexes: TList<Integer>);
    { charge le jeu AIndex dans AChart ; AFile : chemin du fichier ("" = celui du jeu).
      Retourne un message d'etat }
    function Load(AChart: TChartBase; AIndex: Integer; const AFile: string): string;
    function DefaultText(AIndex: Integer): string;
  end;

implementation

constructor TDemoFileSources.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FCsv := TChartCsvFeed.Create(Self);
  FJson := TChartJsonFeed.Create(Self);
  FXml := TChartXmlFeed.Create(Self);
  DefineScenarios;
end;

destructor TDemoFileSources.Destroy;
begin
  FCsv.Chart := nil;
  FJson.Chart := nil;
  FXml.Chart := nil;
  inherited Destroy;
end;

procedure TDemoFileSources.DefineScenarios;
begin
  AddFileScenarios(TLollipopCtrl, 'Lollipop', dlRecords, 'pays', 'ca', '', '', '', '', '', False,
    'CA par pays (M€)');
  AddFileScenarios(TWaterfallCtrl, 'Waterfall', dlRecords, 'poste', 'montant', '', '', '', '', '', False,
    'Du chiffre d''affaires au résultat');
  AddFileScenarios(TGaugeCtrl, 'Gauge', dlRecords, 'indicateur', 'valeur', '', '', '', '', '', False,
    'Charge des ressources (%)');
  AddFileScenarios(TPieCtrl, 'Pie', dlRecords, 'region', 'ventes', '', '', '', '', '', False,
    'Ventes par région');
  AddFileScenarios(TFunnelCtrl, 'Funnel', dlRecords, 'etape', 'nombre', '', '', '', '', '', False,
    'Parcours de conversion');
  AddFileScenarios(TBulletCtrl, 'Bullet', dlRecords, 'indicateur', 'valeur,cible', '', '', '', '', '', False,
    'Objectifs atteints (%)');
  AddFileScenarios(TDumbbellCtrl, 'Dumbbell', dlRecords, 'pays', 'debut,fin', '', '', '', '', '', False,
    'Indice entre 2015 et 2025');
  AddFileScenarios(TCandlestickCtrl, 'Candlestick', dlRecords, 'seance', 'ouverture,haut,bas,cloture', '', '', '', '', '', False,
    'Cours sur 15 séances');
  AddFileScenarios(TRadarCtrl, 'Radar', dlRecords, 'cible', 'angle,distance', '', '', '', '', '', False,
    'Cibles détectées');
  AddFileScenarios(TVoronoiCtrl, 'Voronoi', dlRecords, 'site', 'x,y', '', '', '', '', '', False,
    'Zones d''influence');
  AddFileScenarios(TGanttCtrl, 'Gantt', dlRecords, 'tache', 'debut,fin', '', '', '', '', '', False,
    'Planning du projet');
  AddFileScenarios(TCalendarHeatmapCtrl, 'CalendarHeatmap', dlRecords, '', 'jour,activite', '', '', '', '', '', False,
    'Activité quotidienne');
  AddFileScenarios(TSpiderCtrl, 'Spider', dlSeries, 'produit', '', '', '', '', '', '', False,
    'Comparaison de produits');
  AddFileScenarios(TBumpCtrl, 'Bump', dlSeries, 'equipe', '', '', '', '', '', '', False,
    'Classement par journée');
  AddFileScenarios(THeatmapCtrl, 'Heatmap', dlSeries, 'jour', '', '', '', '', '', '', False,
    'Fréquentation par créneau');
  AddFileScenarios(THorizonCtrl, 'Horizon', dlSeries, 'station', '', '', '', '', '', '', False,
    'Écart de température (°C)');
  AddFileScenarios(TStreamGraphCtrl, 'StreamGraph', dlSeries, 'genre', '', '', '', '', '', '', False,
    'Écoutes par genre');
  AddFileScenarios(TParallelCoordsCtrl, 'ParallelCoords', dlSeries, 'modele', '', '', '', '', '', '', False,
    'Comparaison de modèles');
  AddFileScenarios(TWindRoseCtrl, 'WindRose', dlSeries, 'classe', '', '', '', '', '', '', False,
    'Rose des vents');
  AddFileScenarios(TSpectrogramCtrl, 'Spectrogram', dlSeries, 'trame', '', '', '', '', '', '', False,
    'Spectrogramme');
  AddFileScenarios(TBeeswarmCtrl, 'Beeswarm', dlGroups, 'groupe', 'valeur', '', '', '', '', '', False,
    'Températures estivales (°C)');
  AddFileScenarios(TViolinCtrl, 'Violin', dlGroups, 'groupe', 'valeur', '', '', '', '', '', False,
    'Distributions par groupe');
  AddFileScenarios(TRidgelineCtrl, 'Ridgeline', dlGroups, 'groupe', 'valeur', '', '', '', '', '', False,
    'Températures par mois');
  AddFileScenarios(TBoxPlotCtrl, 'BoxPlot', dlGroups, 'groupe', 'valeur', '', '', '', '', '', False,
    'Températures par région (°C)');
  AddFileScenarios(THistogramCtrl, 'Histogram', dlGroups, 'groupe', 'valeur', '', '', '', '', '', False,
    'Tailles (cm)');
  AddFileScenarios(TDensityCtrl, 'Density', dlGroups, 'groupe', 'valeur', '', '', '', '', '', False,
    'Scores avant / après');
  AddFileScenarios(TPolarCtrl, 'Polar', dlGroups, 'serie', 'angle,rayon', '', '', '', '', '', False,
    'Spirales');
  AddFileScenarios(TBubbleCtrl, 'Bubble', dlGroups, 'groupe', 'x,y,taille', '', '', 'nom', '', '', False,
    'Marchés : x, y, taille');
  AddFileScenarios(TSankeyCtrl, 'Sankey', dlLinks, 'source', 'valeur', '', '', '', '', 'cible', False,
    'Flux d''énergie');
  AddFileScenarios(TAlluvialCtrl, 'Alluvial', dlLinks, 'source', 'valeur', '', '', '', '', 'cible', False,
    'Parcours d''études');
  AddFileScenarios(TChordCtrl, 'Chord', dlLinks, 'source', 'valeur', '', '', '', '', 'cible', False,
    'Échanges entre régions');
  AddFileScenarios(TArcDiagramCtrl, 'ArcDiagram', dlLinks, 'source', 'valeur', '', '', '', '', 'cible', False,
    'Relations');
  AddFileScenarios(TNetworkCtrl, 'Network', dlLinks, 'source', 'valeur', '', '', '', '', 'cible', False,
    'Réseau de contacts');
  AddFileScenarios(TFlowchartCtrl, 'Flowchart', dlLinks, 'source', 'valeur', '', '', '', '', 'cible', False,
    'Processus de traitement');
  AddFileScenarios(TSequenceCtrl, 'Sequence', dlLinks, 'source', 'valeur', '', '', '', '', 'cible', False,
    'Requête client');
  AddFileScenarios(TTreemapCtrl, 'Treemap', dlTree, 'nom', 'valeur', '', '', 'id', 'parent', '', True,
    'Population (M)');
  AddFileScenarios(TSunburstCtrl, 'Sunburst', dlTree, 'nom', 'valeur', '', '', 'id', 'parent', '', True,
    'Budget annuel (k€)');
  AddFileScenarios(TIcicleCtrl, 'Icicle', dlTree, 'nom', 'valeur', '', '', 'id', 'parent', '', True,
    'Espace disque (Go)');
  AddFileScenarios(TCirclePackingCtrl, 'CirclePacking', dlTree, 'nom', 'valeur', '', '', 'id', 'parent', '', True,
    'Ventes par zone');
  AddFileScenarios(TSankeyTreeCtrl, 'SankeyTree', dlTree, 'nom', 'valeur', '', '', 'id', 'parent', '', True,
    'Sources d''énergie');
  AddFileScenarios(TDendrogramCtrl, 'Dendrogram', dlTree, 'nom', 'valeur', '', '', 'id', 'parent', '', True,
    'Classification');
  AddFileScenarios(TOrgChartCtrl, 'OrgChart', dlTree, 'nom', '', '', '', 'id', 'parent', '', True,
    'Organigramme');
  AddFileScenarios(TMindMapCtrl, 'MindMap', dlTree, 'nom', '', '', '', 'id', 'parent', '', True,
    'Projet de site web');
  AddFileScenarios(TLineCtrl, 'Line', dlSeries, 'ville', '', '', '', '', '', '', False,
    'Température moyenne par mois (°C)');
  AddFileScenarios(TBarCtrl, 'Bar', dlSeries, 'produit', '', '', '', '', '', '', False,
    'Chiffre d''affaires par trimestre (k€)');
  AddFileScenarios(TAreaCtrl, 'Area', dlSeries, 'source', '', '', '', '', '', '', False,
    'Production électrique par source (TWh)');
  AddFileScenarios(TScatterCtrl, 'Scatter', dlGroups, 'groupe', 'heures,note', '', '', 'nom', '', '', False,
    'Heures de révision et note obtenue');
  AddFileScenarios(TVennCtrl, 'Venn', dlRecords, 'ensemble', 'taille', '', '', '', '', '', False,
    'Compétences de l''équipe (personnes)');
  AddFileScenarios(TChoroplethCtrl, 'Choropleth', dlRecords, 'pays', 'population', '', '', '', '', '', False,
    'Population (millions)');
  AddFileScenarios(TParetoCtrl, 'Pareto', dlRecords, 'cause', 'incidents', '', '', '', '', '', False,
    'Causes d''arrêt de production (incidents)');
  AddFileScenarios(TMarimekkoCtrl, 'Marimekko', dlSeries, 'produit', '', '', '', '', '', '', False,
    'Chiffre d''affaires par région et par produit (M€)');
  AddFileScenarios(TSparklineCtrl, 'Sparkline', dlSeries, 'indicateur', '', '', '', '', '', '', False,
    'Indicateurs mensuels');
  AddFileScenarios(THexbinCtrl, 'Hexbin', dlGroups, 'groupe', 'x,y', '', '', '', '', '', False,
    'Densité de mesures');
  AddFileScenarios(TTimelineCtrl, 'Timeline', dlRecords, 'evenement', 'debut,fin', '', '', '', '', '', False,
    'Chronologie du projet');
  AddFileScenarios(TPertCtrl, 'Pert', dlLinks, 'predecesseur', 'duree', '', '', '', '', 'tache', False,
    'Réseau de tâches (jours)');
  AddFileScenarios(TTornadoCtrl, 'Tornado', dlSeries, 'sexe', '', '', '', '', '', '', False,
    'Pyramide des âges (millions)');
  AddFileScenarios(TWaffleCtrl, 'Waffle', dlRecords, 'appareil', 'part', '', '', '', '', '', False,
    'Visites par type d''appareil (%)');
  AddFileScenarios(TUpSetCtrl, 'UpSet', dlRecords, 'ensembles', 'effectif', '', '', '', '', '', False,
    'Compétences de l''équipe (personnes)');
  AddFileScenarios(TContourCtrl, 'Contour', dlGroups, 'groupe', 'x,y', '', '', '', '', '', False,
    'Densité de mesures');
  AddFileScenarios(TControlChartCtrl, 'ControlChart', dlSeries, 'serie', '', '', '', '', '', '', False,
    'Diamètre de pièces (mm)');
  AddFileScenarios(TRenkoCtrl, 'Renko', dlRecords, 'jour', 'cloture', '', '', '', '', '', False,
    'Cours de clôture (briques de 5 €)');
  AddFileScenarios(TKagiCtrl, 'Kagi', dlRecords, 'jour', 'cloture', '', '', '', '', '', False,
    'Cours de clôture (inversion de 5 €)');
  AddFileScenarios(TRadialBarCtrl, 'RadialBar', dlRecords, 'objectif', 'avancement', '', '', '', '', '', False,
    'Avancement des objectifs (%)');
  AddFileScenarios(TFanChartCtrl, 'FanChart', dlSeries, 'serie', '', '', '', '', '', '', False,
    'Prévision des ventes (k€) et incertitude');
  AddFileScenarios(TBlandAltmanCtrl, 'BlandAltman', dlGroups, 'groupe', 'methodeA,methodeB', '', '', 'patient', '', '', False,
    'Tension artérielle : tensiomètre A et B (mmHg)');
  AddFileScenarios(TTernaryCtrl, 'Ternary', dlGroups, 'groupe', 'sable,limon,argile', '', '', 'echantillon', '', '', False,
    'Texture des sols (sable / limon / argile, %)');
  AddFileScenarios(TSplomCtrl, 'Splom', dlSeries, 'plante', '', '', '', '', '', '', False,
    'Mesures de 60 plantes (cm), couleur = longueur du pétale');
  AddFileScenarios(TSmithCtrl, 'Smith', dlGroups, 'serie', 'r,x', '', '', 'frequence', '', '', False,
    'Impédance d''une antenne de 1 à 2 GHz (normalisée)');
  AddFileScenarios(TWordCloudCtrl, 'WordCloud', dlRecords, 'mot', 'poids', '', '', '', '', '', False,
    'Vocabulaire Delphi (fréquence relative)');
end;

{ 5 jeux par diagramme : CSV, JSON, XML locaux (data\) + JSON, XML depuis le web (demo_Delphi) }
procedure TDemoFileSources.AddFileScenarios(AClass: TChartClass; const AName: string;
  ALayout: TChartDataLayout; const ACaption, AValues, ASeries, AStep, AKey, AParent, ATarget: string;
  ATree: Boolean; const ATitle: string);
var
  DocKey, DocParent, Kids, Base: string;
  Kind, I: Integer;
begin
  AddCsvScenario('CSV', 'data\' + AName + '.csv', AClass, ALayout, ACaption, AValues, ASeries, AStep,
    AKey, AParent, ATarget, ATitle + ' (CSV)');
  if ATree then
  begin
    DocKey := '_id';
    DocParent := '_parent';
  end
  else
  begin
    DocKey := AKey;
    DocParent := AParent;
  end;
  for I := 0 to 3 do
  begin
    if I < 2 then Base := 'data\' else Base := DemoWebBase;
    Kind := I mod 2;  // 0 = JSON, 1 = XML
    if Kind = 0 then
    begin
      if ATree then Kids := 'enfants' else Kids := '';
      AddDocScenario(IfThen(I < 2, '', 'Web ') + 'JSON', Base + AName + '.json', '', Kids, AClass,
        ALayout, ACaption, AValues, DocKey, DocParent, ATarget, ATitle + ' (JSON)');
    end
    else
    begin
      if ATree then Kids := 'nested' else Kids := '';
      AddDocScenario(IfThen(I < 2, '', 'Web ') + 'XML', Base + AName + '.xml', '', Kids, AClass,
        ALayout, ACaption, AValues, DocKey, DocParent, ATarget, ATitle + ' (XML)');
    end;
  end;
end;

procedure TDemoFileSources.AddCsvScenario(const AName, AFile: string; AClass: TChartClass;
  ALayout: TChartDataLayout; const ACaption, AValues, ASeries, AStep, AKey, AParent, ATarget,
  ATitle: string);
var
  S: TFileScenario;
begin
  S.Name := AName;
  S.ChartClass := AClass;
  S.Layout := ALayout;
  S.CsvFile := AFile;
  S.CaptionField := ACaption;
  S.ValueFields := AValues;
  S.SeriesField := ASeries;
  S.StepField := AStep;
  S.KeyField := AKey;
  S.ParentField := AParent;
  S.TargetField := ATarget;
  if ATitle <> '' then S.Title := ATitle else S.Title := AName;
  SetLength(FScenarios, Length(FScenarios) + 1);
  FScenarios[High(FScenarios)] := S;
end;

procedure TDemoFileSources.AddDocScenario(const AName, AFile, APath, AChildren: string;
  AClass: TChartClass; ALayout: TChartDataLayout; const ACaption, AValues, AKey, AParent, ATarget,
  ATitle: string);
begin
  AddCsvScenario(AName, AFile, AClass, ALayout, ACaption, AValues, '', '', AKey, AParent, ATarget,
    ATitle);
  FScenarios[High(FScenarios)].Path := APath;
  FScenarios[High(FScenarios)].Children := AChildren;
end;

{ meme mapping pour toutes les sources : TChartFeed est l'interface commune }
procedure TDemoFileSources.ApplyMapping(AFeed: TChartFeed; AChart: TChartBase;
  const AStep: TFileScenario);
begin
  AFeed.Chart := AChart;
  AFeed.Layout := AStep.Layout;
  AFeed.CaptionField := AStep.CaptionField;
  AFeed.ValueFields.CommaText := AStep.ValueFields;
  AFeed.SeriesField := AStep.SeriesField;
  AFeed.StepField := AStep.StepField;
  AFeed.KeyField := AStep.KeyField;
  AFeed.ParentField := AStep.ParentField;
  AFeed.TargetField := AStep.TargetField;
end;

{ dossier data\ : a cote de l'executable, sinon deux niveaux au-dessus (Win32\Debug) }
function TDemoFileSources.DataFile(const AName: string): string;
var
  Base: string;
begin
  if (Pos(':', AName) > 0) or (Copy(AName, 1, 2) = '\\') then Exit(AName);
  Base := ExtractFilePath(ParamStr(0));
  Result := Base + AName;
  if not FileExists(Result) then Result := ExpandFileName(Base + '..\..\' + AName);
end;

procedure TDemoFileSources.ListFor(AClass: TClass; AList: TStrings; AIndexes: TList<Integer>);
var
  I: Integer;
begin
  AList.Clear;
  AIndexes.Clear;
  for I := 0 to High(FScenarios) do
    if FScenarios[I].ChartClass = AClass then
    begin
      AList.Add(FScenarios[I].Name);
      AIndexes.Add(I);
    end;
end;

function TDemoFileSources.DefaultText(AIndex: Integer): string;
begin
  Result := FScenarios[AIndex].CsvFile;
end;

{ nom du fichier, pour un chemin local comme pour une adresse web }
function ShortName(const ASource: string): string;
begin
  Result := Copy(ASource, LastDelimiter('/\', ASource) + 1, MaxInt);
end;

function IsWebAddress(const ASource: string): Boolean;
begin
  Result := SameText(Copy(ASource, 1, 7), 'http://') or SameText(Copy(ASource, 1, 8), 'https://');
end;

function TDemoFileSources.Load(AChart: TChartBase; AIndex: Integer; const AFile: string): string;
var
  S: TFileScenario;
  Txt, Name: string;
  Web: Boolean;
begin
  S := FScenarios[AIndex];
  Txt := Trim(AFile);
  if Txt = '' then Txt := DefaultText(AIndex);
  Web := IsWebAddress(Txt);
  Name := ShortName(Txt);
  try
    FCsv.Chart := nil;
    FJson.Chart := nil;
    FXml.Chart := nil;
    if SameText(ExtractFileExt(S.CsvFile), '.json') then
    begin
      ApplyMapping(FJson, AChart, S);
      FJson.RecordsPath := S.Path;
      FJson.ChildrenField := S.Children;
      if Web then
      begin
        FJson.FileName := '';
        FJson.URL := Txt;
      end
      else
      begin
        FJson.URL := '';
        FJson.FileName := DataFile(Txt);
      end;
      FJson.Execute;
      Result := Format('%d enregistrement(s) lu(s) dans %s', [FJson.RowCount, Name]);
    end
    else if SameText(ExtractFileExt(S.CsvFile), '.xml') then
    begin
      ApplyMapping(FXml, AChart, S);
      FXml.RecordsPath := S.Path;
      FXml.Nested := S.Children <> '';
      if Web then
      begin
        FXml.FileName := '';
        FXml.URL := Txt;
      end
      else
      begin
        FXml.URL := '';
        FXml.FileName := DataFile(Txt);
      end;
      FXml.Execute;
      Result := Format('%d enregistrement(s) lu(s) dans %s', [FXml.RowCount, Name]);
    end
    else
    begin
      ApplyMapping(FCsv, AChart, S);
      if Web then
      begin
        FCsv.FileName := '';
        FCsv.URL := Txt;
      end
      else
      begin
        FCsv.URL := '';
        FCsv.FileName := DataFile(Txt);
      end;
      FCsv.Execute;
      Result := Format('%d ligne(s) lue(s) dans %s', [FCsv.RowCount, Name]);
    end;
    AChart.Title := S.Title;
  except
    on E: Exception do
      Result := 'Erreur : ' + E.Message;
  end;
end;

end.
