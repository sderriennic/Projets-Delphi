{******************************************************************************
 * Dergen.Chart.Tests.Data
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
unit Dergen.Chart.Tests.Data;

{ Tests DUnit : alimentation CSV (TCsvTable, TChartCsvFeed) }

interface

uses
  System.SysUtils, System.Classes, TestFramework,
  Dergen.Chart.Data, Dergen.Chart.Palette, Dergen.Chart.Base, Dergen.Chart.Lollipop, Dergen.Chart.Sankey,
  Dergen.Chart.Histogram, Dergen.Chart.Bubble, Dergen.Chart.Flowchart,
  Dergen.Chart.Pie, Dergen.Chart.BoxPlot, Dergen.Chart.Funnel, Dergen.Chart.Data.Docs,
  Dergen.Chart.Treemap, Dergen.Chart.Series, Dergen.Chart.Line, Dergen.Chart.Scatter,
  Dergen.Chart.Venn, Dergen.Chart.Choropleth, Dergen.Chart.Pareto, Dergen.Chart.Timeline,
  Dergen.Chart.Pert;

type
  TCsvTableTests = class(TTestCase)
  private
    T: TCsvTable;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure HeaderAndCount;
    procedure ColumnKinds;
    procedure DecimalComma;
    procedure QuotedDelimiter;
    procedure NoHeader;
    procedure EmptyCellIsNull;
  end;

  TDocFeedTests = class(TTestCase)
  published
    procedure JsonRecords;
    procedure JsonNestedObjectsAndPath;
    procedure JsonTree;
    procedure XmlRecords;
    procedure XmlNestedTree;
    procedure InvalidDocumentsRaise;
  end;

  TBaseApiTests = class(TTestCase)
  private
    Chart: TLollipopCtrl;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SaveToStringsHeaderAndRows;
    procedure SaveToStringsQuotesDelimiter;
    procedure FindAndIndexOfCaption;
    procedure ClearSelectionEmpty;
    procedure PaletteRegistry;
    procedure PaletteNameRecolors;
    procedure UseColorsAndReset;
  end;

  TCsvFeedTests = class(TTestCase)
  private
    Feed: TChartCsvFeed;
    Chart: TLollipopCtrl;
    Sankey: TSankeyCtrl;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure RecordsLayout;
    procedure ClearBeforeReplaces;
    procedure LinksLayout;
    procedure NewComponentsAcceptFeed;
    procedure ParetoTimelinePertAcceptFeed;
    procedure SeriesAndRegionsAcceptFeed;
    procedure UnknownFieldRaises;
  end;

implementation

{ TCsvTableTests }

procedure TCsvTableTests.SetUp;
begin
  T := TCsvTable.Create;
end;

procedure TCsvTableTests.TearDown;
begin
  T.Free;
end;

procedure TCsvTableTests.HeaderAndCount;
begin
  T.Parse('Pays;CA'#13#10'France;820,5'#13#10'Italie;410', ';', True);
  CheckEquals(2, T.FieldCount);
  CheckEquals('Pays', T.FieldName(0));
  CheckEquals(2, T.RowCount);
end;

procedure TCsvTableTests.ColumnKinds;
begin
  T.Parse('a;b'#10'x;1'#10'y;2', ';', True);
  CheckFalse(T.IsNumeric(0), 'texte');
  CheckTrue(T.IsNumeric(1), 'nombre');
end;

procedure TCsvTableTests.DecimalComma;
begin
  T.Parse('a;b'#10'x;1,5', ';', True);
  T.First;
  CheckEquals(1.5, T.AsFloat(1), 0.0001);
end;

procedure TCsvTableTests.QuotedDelimiter;
begin
  T.Parse('a;b'#10'"x;y";3', ';', True);
  T.First;
  CheckEquals('x;y', T.AsString(0));
  CheckEquals(3, T.AsFloat(1), 0.0001);
end;

procedure TCsvTableTests.NoHeader;
begin
  T.Parse('x;1'#10'y;2', ';', False);
  CheckEquals(2, T.RowCount);
  CheckEquals(2, T.FieldCount);
end;

procedure TCsvTableTests.EmptyCellIsNull;
begin
  T.Parse('a;b'#10'x;'#10'y;2', ';', True);
  T.First;
  CheckTrue(T.IsNull(1));
  T.Next;
  CheckFalse(T.IsNull(1));
end;

{ TBaseApiTests }

procedure TBaseApiTests.PaletteRegistry;
var
  P: TChartPalette;
  L: TStringList;
begin
  CheckTrue(FindChartPalette('viridis', P), 'insensible a la casse');
  CheckEquals(8, Length(P));
  CheckFalse(FindChartPalette('inconnue', P));
  L := TStringList.Create;
  try
    ChartPaletteNames(L);
    CheckTrue(L.IndexOf('Clair') >= 0, 'palettes des themes enregistrees');
    CheckTrue(L.IndexOf('Chaud') >= 0);
  finally
    L.Free;
  end;
  CheckEquals(Integer(clRed), Integer(ChartPaletteColor('inconnue', 0, clRed)));
end;

procedure TBaseApiTests.PaletteNameRecolors;
var
  P: TChartPalette;
begin
  Chart.AddItem(1, 'A');
  Chart.AddItem(2, 'B');
  Chart.PaletteName := 'Chaud';
  FindChartPalette('Chaud', P);
  CheckEquals(Integer(P[0]), Integer(Chart.PaletteColor(0)));
  CheckEquals(Integer(P[1]), Integer(Chart.ItemByIndex(1).Color), 'element recolore');
  Chart.ItemByIndex(1).Color := clBlue;   // couleur manuelle : preservee
  Chart.PaletteName := 'Foret';
  CheckEquals(Integer(clBlue), Integer(Chart.ItemByIndex(1).Color));
end;

procedure TBaseApiTests.UseColorsAndReset;
begin
  Chart.AddItem(1, 'A');
  Chart.UseColors([clRed, clLime]);
  CheckEquals(Integer(clLime), Integer(Chart.PaletteColor(1)));
  CheckTrue(Chart.PaletteColor(2) <> clRed, 'variante generee, pas de repetition');
  CheckTrue(Chart.PaletteColor(2) <> Chart.PaletteColor(3), 'variantes distinctes');
  Chart.ResetPalette;
  CheckEquals(Integer(ChartThemePalette(ctLight, 0)), Integer(Chart.PaletteColor(0)));
  CheckEquals(Integer(ChartThemePalette(ctLight, 0)), Integer(Chart.ItemByIndex(0).Color));
end;

procedure TBaseApiTests.SetUp;
begin
  Chart := TLollipopCtrl.Create(nil);
end;

procedure TBaseApiTests.TearDown;
begin
  Chart.Free;
end;

procedure TBaseApiTests.SaveToStringsHeaderAndRows;
var
  L: TStringList;
begin
  Chart.AddItem(5, 'A');
  Chart.AddItem(7, 'B');
  L := TStringList.Create;
  try
    Chart.SaveToStrings(L);
    CheckEquals(3, L.Count, 'en-tete + 2 lignes');
    CheckTrue(Pos('Caption', L[0]) > 0);
    CheckTrue(Pos('B', L[2]) > 0);
  finally
    L.Free;
  end;
end;

procedure TBaseApiTests.SaveToStringsQuotesDelimiter;
var
  L: TStringList;
begin
  Chart.AddItem(1, 'x;y');
  L := TStringList.Create;
  try
    Chart.SaveToStrings(L);
    CheckTrue(Pos('"x;y"', L[1]) > 0);
  finally
    L.Free;
  end;
end;

procedure TBaseApiTests.FindAndIndexOfCaption;
begin
  Chart.AddItem(1, 'A');
  Chart.AddItem(2, 'B');
  CheckEquals(1, Chart.IndexOfCaption('b'));
  CheckTrue(Chart.FindItem('A') = Chart.ItemByIndex(0));
  CheckEquals(-1, Chart.IndexOfCaption('Z'));
end;

procedure TBaseApiTests.ClearSelectionEmpty;
begin
  Chart.ClearSelection;
  CheckEquals(0, Chart.SelectionCount);
end;

{ TCsvFeedTests }

procedure TCsvFeedTests.SetUp;
begin
  Chart := TLollipopCtrl.Create(nil);
  Sankey := TSankeyCtrl.Create(nil);
  Feed := TChartCsvFeed.Create(nil);
  Feed.Chart := Chart;
end;

procedure TCsvFeedTests.TearDown;
begin
  Feed.Free;
  Sankey.Free;
  Chart.Free;
end;

procedure TCsvFeedTests.RecordsLayout;
begin
  Feed.Delimiter := ';';
  Feed.CaptionField := 'Pays';
  Feed.ValueFields.Text := 'CA';
  Feed.LoadFromText('Pays;CA'#10'France;820,5'#10'Italie;410');
  CheckEquals(2, Chart.ItemCount);
  CheckEquals('France', Chart.Items[0].Caption);
end;

procedure TCsvFeedTests.ClearBeforeReplaces;
begin
  Feed.CaptionField := 'Pays';
  Feed.ValueFields.Text := 'CA';
  Feed.LoadFromText('Pays;CA'#10'A;1'#10'B;2');
  Feed.LoadFromText('Pays;CA'#10'C;3');
  CheckEquals(1, Chart.ItemCount);
end;

procedure TCsvFeedTests.LinksLayout;
begin
  Feed.Chart := Sankey;
  Feed.Layout := dlLinks;
  Feed.CaptionField := 'source';
  Feed.TargetField := 'cible';
  Feed.ValueFields.Text := 'valeur';
  Feed.LoadFromText('source;cible;valeur'#10'A;B;5'#10'B;C;3');
  CheckEquals(3, Sankey.ItemCount, 'noeuds uniques');
  CheckEquals(2, Sankey.LinkCount);
end;

procedure TCsvFeedTests.ParetoTimelinePertAcceptFeed;
var
  P: TParetoCtrl;
  T: TTimelineCtrl;
  G: TPertCtrl;
begin
  P := TParetoCtrl.Create(nil);
  T := TTimelineCtrl.Create(nil);
  G := TPertCtrl.Create(nil);
  try
    Feed.Delimiter := ';';
    Feed.Chart := P;
    Feed.CaptionField := 'cause';
    Feed.ValueFields.Text := 'n';
    Feed.LoadFromText('cause;n'#10'A;10'#10'B;5');
    CheckEquals(2, P.ItemCount, 'Pareto : causes');
    Feed.Chart := T;
    Feed.CaptionField := 'ev';
    Feed.ValueFields.Text := 'd';
    Feed.LoadFromText('ev;d'#10'X;40000'#10'Y;40020');
    CheckEquals(2, T.ItemCount, 'Timeline : evenements ponctuels');
    Feed.Chart := G;
    Feed.CaptionField := 'pred';
    Feed.TargetField := 'tache';
    Feed.ValueFields.Text := 'duree';
    Feed.LoadFromText('pred;tache;duree'#10';A;3'#10'A;B;2');
    CheckEquals(2, G.ItemCount, 'Pert : taches');
    CheckEquals(1, G.LinkCount, 'Pert : precedences');
    CheckEquals(5, G.ProjectDuration, 0.001, 'Pert : duree');
  finally
    G.Free;
    T.Free;
    P.Free;
  end;
end;

procedure TCsvFeedTests.SeriesAndRegionsAcceptFeed;
var
  L: TLineCtrl;
  S: TScatterCtrl;
  V: TVennCtrl;
  M: TChoroplethCtrl;
begin
  L := TLineCtrl.Create(nil);
  S := TScatterCtrl.Create(nil);
  V := TVennCtrl.Create(nil);
  M := TChoroplethCtrl.Create(nil);
  try
    Feed.Delimiter := ';';
    Feed.Chart := L;
    Feed.CaptionField := 's';
    Feed.ValueFields.Clear;
    Feed.LoadFromText('s;m1;m2;m3'#10'A;1;2;3'#10'B;3;2;1');
    CheckEquals(2, L.ItemCount, 'courbes : series');
    CheckEquals(3, L.Items[0].DataCount, 'courbes : etapes');
    CheckEquals(3, L.StepLabels.Count, 'courbes : libelles d''etapes');
    Feed.Chart := S;
    Feed.CaptionField := 'g';
    Feed.KeyField := 'nom';
    Feed.ValueFields.Text := 'x'#10'y';
    Feed.LoadFromText('g;nom;x;y'#10'S;a;1;2'#10'S;b;3;4');
    CheckEquals(2, S.Items[0].DataCount, 'nuage : points');
    Feed.Chart := V;
    Feed.CaptionField := 'e';
    Feed.KeyField := '';
    Feed.ValueFields.Text := 'n';
    Feed.LoadFromText('e;n'#10'A;10'#10'B;8'#10'A & B;3');
    CheckEquals(2, V.ItemCount, 'Venn : ensembles');
    Feed.Chart := M;
    Feed.CaptionField := 'p';
    Feed.LoadFromText('p;n'#10'FRA;10'#10'DEU;8');
    CheckEquals(2, M.ItemCount, 'carte : pays');
  finally
    M.Free;
    V.Free;
    S.Free;
    L.Free;
  end;
end;

procedure TCsvFeedTests.NewComponentsAcceptFeed;
var
  H: THistogramCtrl;
  B: TBubbleCtrl;
  F: TFlowchartCtrl;
  P: TPieCtrl;
  X: TBoxPlotCtrl;
  U: TFunnelCtrl;
begin
  P := TPieCtrl.Create(nil);
  X := TBoxPlotCtrl.Create(nil);
  U := TFunnelCtrl.Create(nil);
  H := THistogramCtrl.Create(nil);
  B := TBubbleCtrl.Create(nil);
  F := TFlowchartCtrl.Create(nil);
  try
    Feed.Delimiter := ';';
    Feed.Chart := H;
    Feed.CaptionField := 'groupe';
    Feed.ValueFields.Text := 'v';
    Feed.LoadFromText('groupe;v'#10'A;1'#10'A;2'#10'B;3');
    CheckEquals(2, H.ItemCount, 'histogramme : groupes');
    CheckEquals(2, H.Items[0].DataCount, 'histogramme : valeurs du groupe A');
    Feed.Chart := B;
    Feed.CaptionField := 'serie';
    Feed.KeyField := 'nom';
    Feed.ValueFields.Text := 'x'#10'y'#10't';
    Feed.LoadFromText('serie;nom;x;y;t'#10'S;a;1;2;3'#10'S;b;4;5;6');
    CheckEquals(1, B.ItemCount, 'bulles : series');
    CheckEquals(2, B.Items[0].DataCount, 'bulles : points');
    CheckEquals('b', B.Items[0][1].Caption, 'bulles : libelle de point');
    Feed.Chart := F;
    Feed.Layout := dlLinks;
    Feed.CaptionField := 'de';
    Feed.TargetField := 'vers';
    Feed.ValueFields.Clear;
    Feed.LoadFromText('de;vers'#10'Debut;Test'#10'Test;Oui'#10'Test;Non');
    CheckEquals(4, F.ItemCount, 'processus : etapes');
    CheckTrue(F.Items[0].Kind = fkTerminator, 'entree = debut');
    CheckTrue(F.Items[1].Kind = fkDecision, 'plusieurs sorties = decision');
    Feed.Chart := P;
    Feed.Layout := dlAuto;
    Feed.CaptionField := 'nom';
    Feed.ValueFields.Text := 'v';
    Feed.LoadFromText('nom;v'#10'A;60'#10'B;40');
    CheckEquals(2, P.ItemCount, 'camembert : parts');
    CheckEquals(40, P.Items[1].Value, 0.001, 'camembert : valeur');
    Feed.Chart := U;
    Feed.LoadFromText('nom;v'#10'Haut;100'#10'Bas;20');
    CheckEquals(2, U.ItemCount, 'entonnoir : etapes');
    Feed.Chart := X;
    Feed.LoadFromText('nom;v'#10'A;1'#10'A;2'#10'A;3'#10'B;5');
    CheckEquals(2, X.ItemCount, 'box plot : groupes');
    CheckEquals(3, X.Items[0].DataCount, 'box plot : valeurs du groupe A');
  finally
    U.Free;
    X.Free;
    P.Free;
    F.Free;
    B.Free;
    H.Free;
  end;
end;

procedure TCsvFeedTests.UnknownFieldRaises;
begin
  Feed.CaptionField := 'Inconnu';
  Feed.ValueFields.Text := 'CA';
  try
    Feed.LoadFromText('Pays;CA'#10'A;1');
    Fail('exception attendue');
  except
    on Exception do ; // OK
  end;
end;

procedure TDocFeedTests.JsonRecords;
var
  F: TChartJsonFeed;
  C: TLollipopCtrl;
begin
  C := TLollipopCtrl.Create(nil);
  F := TChartJsonFeed.Create(nil);
  try
    F.Chart := C;
    F.CaptionField := 'pays';
    F.ValueFields.Text := 'ca';
    F.LoadFromText('[{"pays":"France","ca":820.5},{"pays":"Italie","ca":610}]');
    CheckEquals(2, C.ItemCount, 'json : elements');
    CheckEquals(820.5, C.Items[0].Value, 0.001, 'json : valeur');
    CheckEquals('Italie', C.Items[1].Caption, 'json : libelle');
  finally
    F.Free;
    C.Free;
  end;
end;

procedure TDocFeedTests.JsonNestedObjectsAndPath;
var
  F: TChartJsonFeed;
  C: TLollipopCtrl;
begin
  C := TLollipopCtrl.Create(nil);
  F := TChartJsonFeed.Create(nil);
  try
    F.Chart := C;
    F.RecordsPath := 'data.items';
    F.CaptionField := 'nom';
    F.ValueFields.Text := 'stats.total';
    F.LoadFromText('{"data":{"items":[{"nom":"A","stats":{"total":3}},{"nom":"B","stats":{"total":7}}]}}');
    CheckEquals(2, C.ItemCount, 'json chemin : elements');
    CheckEquals(7, C.Items[1].Value, 0.001, 'json objet imbrique');
  finally
    F.Free;
    C.Free;
  end;
end;

procedure TDocFeedTests.JsonTree;
var
  F: TChartJsonFeed;
  C: TTreemapCtrl;
begin
  C := TTreemapCtrl.Create(nil);
  F := TChartJsonFeed.Create(nil);
  try
    F.Chart := C;
    F.ChildrenField := 'enfants';
    F.Layout := dlTree;
    F.KeyField := '_id';
    F.ParentField := '_parent';
    F.CaptionField := 'nom';
    F.ValueFields.Text := 'valeur';
    F.LoadFromText('{"nom":"Monde","enfants":[{"nom":"Europe","enfants":[{"nom":"France","valeur":67}]},' +
      '{"nom":"Asie","valeur":10}]}');
    CheckEquals(4, C.ItemCount, 'json arbre : noeuds');
  finally
    F.Free;
    C.Free;
  end;
end;

procedure TDocFeedTests.XmlRecords;
var
  F: TChartXmlFeed;
  C: TLollipopCtrl;
begin
  C := TLollipopCtrl.Create(nil);
  F := TChartXmlFeed.Create(nil);
  try
    F.Chart := C;
    F.CaptionField := 'pays';
    F.ValueFields.Text := 'ca';
    F.LoadFromText('<?xml version="1.0"?><!-- c --><ventes><vente pays="France" ca="820.5"/>' +
      '<vente><pays>Italie &amp; co</pays><ca>610</ca></vente></ventes>');
    CheckEquals(2, C.ItemCount, 'xml : elements');
    CheckEquals(820.5, C.Items[0].Value, 0.001, 'xml : attribut');
    CheckEquals(610, C.Items[1].Value, 0.001, 'xml : sous-element');
    CheckEquals('Italie & co', C.Items[1].Caption, 'xml : entite');
  finally
    F.Free;
    C.Free;
  end;
end;

procedure TDocFeedTests.XmlNestedTree;
var
  F: TChartXmlFeed;
  C: TTreemapCtrl;
begin
  C := TTreemapCtrl.Create(nil);
  F := TChartXmlFeed.Create(nil);
  try
    F.Chart := C;
    F.Nested := True;
    F.Layout := dlTree;
    F.KeyField := '_id';
    F.ParentField := '_parent';
    F.CaptionField := 'nom';
    F.ValueFields.Text := 'valeur';
    F.LoadFromText('<n nom="Monde"><n nom="Europe"><n nom="France" valeur="67"/></n>' +
      '<n nom="Asie" valeur="10"/></n>');
    CheckEquals(4, C.ItemCount, 'xml arbre : noeuds');
  finally
    F.Free;
    C.Free;
  end;
end;

procedure TDocFeedTests.InvalidDocumentsRaise;
var
  J: TChartJsonFeed;
  X: TChartXmlFeed;
  Raised: Boolean;
begin
  J := TChartJsonFeed.Create(nil);
  X := TChartXmlFeed.Create(nil);
  try
    Raised := False;
    try
      J.LoadFromText('{ pas du json');
    except
      Raised := True;
    end;
    CheckTrue(Raised, 'json invalide');
    Raised := False;
    try
      X.LoadFromText('pas de xml');
    except
      Raised := True;
    end;
    CheckTrue(Raised, 'xml invalide');
  finally
    X.Free;
    J.Free;
  end;
end;

initialization
  RegisterTest('CSV', TCsvTableTests.Suite);
  RegisterTest('CSV', TCsvFeedTests.Suite);
  RegisterTest('JSON/XML', TDocFeedTests.Suite);
  RegisterTest('Base', TBaseApiTests.Suite);

end.
