{******************************************************************************
 * Dergen.Chart.Demo.Sources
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
unit Dergen.Chart.Demo.Sources;

{ Sources de donnees de la demonstration : base SQLite 3 (FireDAC) et fichiers CSV.
  Chaque jeu de donnees (scenario) est associe a une classe de diagramme et a un mapping de champs ;
  l'interface (TChartFeed) est la meme pour toutes les sources et tous les composants.
  La base "demo.sqlite3" est creee a cote de l'executable au premier appel. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, System.Variants, System.Math, System.DateUtils,
  Vcl.Graphics, Vcl.Forms,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.UI.Intf,
  FireDAC.Phys.Intf, FireDAC.Stan.Def, FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Phys,
  FireDAC.Phys.SQLite, FireDAC.Phys.SQLiteDef, FireDAC.Stan.ExprFuncs,
  FireDAC.Phys.SQLiteWrapper, FireDAC.VCLUI.Wait, FireDAC.Stan.Param, FireDAC.DatS,
  FireDAC.DApt.Intf, FireDAC.DApt, FireDAC.Comp.DataSet, FireDAC.Comp.Client, FireDAC.Comp.UI,
  Dergen.Chart.Base, Dergen.Chart.Data, Dergen.Chart.FireDAC,
  Dergen.Chart.Lollipop, Dergen.Chart.Dumbbell, Dergen.Chart.Treemap, Dergen.Chart.Sunburst,
  Dergen.Chart.CirclePacking, Dergen.Chart.Sankey, Dergen.Chart.Horizon,
  Dergen.Chart.StreamGraph, Dergen.Chart.ParallelCoords, Dergen.Chart.Candlestick,
  Dergen.Chart.Gantt, Dergen.Chart.Violin, Dergen.Chart.Spider;

type
  TChartClass = class of TChartBase;

  TScenario = record
    Name: string;
    ChartClass: TChartClass;
    Layout: TChartDataLayout;
    SQL: string;
    CaptionField, ValueFields, SeriesField, StepField, KeyField, ParentField, TargetField: string;
    Title: string;
    CsvFile: string;     // non vide : source CSV (sinon SQL)
  end;

  TDemoSources = class(TComponent)
  private
    FConn: TFDConnection;
    FWait: TFDGUIxWaitCursor;
    FFeed: TChartFireDAC;
    FCsv: TChartCsvFeed;
    FScenarios: TArray<TScenario>;
    procedure CreateDatabase;
    procedure DefineScenarios;
    procedure AddScenario(const AName: string; AClass: TChartClass; ALayout: TChartDataLayout;
      const ASQL, ACaption, AValues: string; const ASeries: string = ''; const AStep: string = '';
      const AKey: string = ''; const AParent: string = ''; const ATarget: string = '';
      const ATitle: string = '');
    procedure AddCsvScenario(const AName, AFile: string; AClass: TChartClass;
      ALayout: TChartDataLayout; const ACaption, AValues: string; const ASeries: string = '';
      const AStep: string = ''; const AKey: string = ''; const AParent: string = '';
      const ATarget: string = ''; const ATitle: string = '');
    procedure ApplyMapping(AFeed: TChartFeed; AChart: TChartBase; const AScenario: TScenario);
    function DataFile(const AName: string): string;
    function GetCount: Integer;
    function GetScenario(AIndex: Integer): TScenario;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { (re)cree la base SQLite }
    procedure ResetDatabase;
    { indices des jeux de donnees compatibles avec AClass ; remplit AList avec leurs noms }
    procedure ListFor(AClass: TClass; AList: TStrings; AIndexes: TList<Integer>);
    { charge le jeu AIndex dans AChart ; ASQL : requete eventuellement modifiee ("" = celle du jeu,
      pour un CSV : chemin du fichier). Retourne un message d'etat }
    function Load(AChart: TChartBase; AIndex: Integer; const ASQLOrFile: string): string;
    function DefaultText(AIndex: Integer): string;
    property Count: Integer read GetCount;
    { composants FireDAC utilises (demo FireDAC : affichage du resultat et des parametres) }
    property Feed: TChartFireDAC read FFeed;
    property Connection: TFDConnection read FConn;
    property Scenarios[I: Integer]: TScenario read GetScenario;
  end;

implementation

const
  DbFileName = 'demo.sqlite3';

function DbPath: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + DbFileName;
end;

constructor TDemoSources.Create(AOwner: TComponent);
var
  Fresh: Boolean;
begin
  inherited Create(AOwner);
  FWait := TFDGUIxWaitCursor.Create(Self);
  FWait.Provider := 'Forms';
  FConn := TFDConnection.Create(Self);
  FConn.Params.Add('DriverID=SQLite');
  FConn.LoginPrompt := False;
  FFeed := TChartFireDAC.Create(Self);
  FFeed.Query.Connection := FConn;
  FCsv := TChartCsvFeed.Create(Self);
  Fresh := not FileExists(DbPath);
  FConn.Params.Values['Database'] := DbPath;
  FConn.Open;
  if Fresh then CreateDatabase;
  DefineScenarios;
end;

destructor TDemoSources.Destroy;
begin
  FFeed.Chart := nil;
  FCsv.Chart := nil;
  inherited Destroy;
end;

procedure TDemoSources.ResetDatabase;
begin
  FFeed.Query.Close;
  FConn.Close;
  DeleteFile(DbPath);
  FConn.Params.Values['Database'] := DbPath;
  FConn.Open;
  CreateDatabase;
end;

function TDemoSources.GetCount: Integer;
begin
  Result := Length(FScenarios);
end;

function TDemoSources.GetScenario(AIndex: Integer): TScenario;
begin
  Result := FScenarios[AIndex];
end;

procedure TDemoSources.CreateDatabase;
const
  Pays: array[0..7] of string = ('France', 'Allemagne', 'Espagne', 'Italie', 'Belgique',
    'Suisse', 'Portugal', 'Pays-Bas');
  CA: array[0..7] of Double = (820, 910, 540, 610, 230, 280, 150, 330);
  Villes: array[0..9] of string = ('Paris', 'Lyon', 'Marseille', 'Toulouse', 'Nantes',
    'Bordeaux', 'Lille', 'Rennes', 'Strasbourg', 'Nice');
  V2010: array[0..9] of Double = (2150, 1240, 980, 1020, 870, 760, 680, 640, 590, 720);
  V2020: array[0..9] of Double = (2260, 1310, 950, 1100, 930, 820, 640, 710, 610, 700);
  Cats: array[0..9] of string = ('Racine', 'Europe', 'Asie', 'Amerique', 'France', 'Allemagne',
    'Chine', 'Inde', 'USA', 'Bresil');
  CatParent: array[0..9] of Integer = (0, 1, 1, 1, 2, 2, 3, 3, 4, 4);
  CatVal: array[0..9] of Double = (0, 0, 0, 0, 67, 83, 140, 140, 33, 21);
  Genres: array[0..5] of string = ('Rock', 'Jazz', 'Pop', 'Classique', 'Rap', 'Electro');
  Stations: array[0..4] of string = ('Nord', 'Sud', 'Est', 'Ouest', 'Centre');
  Groupes: array[0..3] of string = ('Groupe A', 'Groupe B', 'Groupe C', 'Groupe D');
  Taches: array[0..5] of string = ('Cadrage', 'Conception', 'Developpement', 'Tests', 'Recette',
    'Deploiement');
  TDeb: array[0..5] of Integer = (0, 10, 25, 55, 75, 90);
  TDur: array[0..5] of Integer = (12, 20, 35, 25, 18, 8);
var
  I, K, S, G: Integer;
  V, Price, O, H, L, C: Double;
  D0: TDateTime;
begin
  RandSeed := 2024;
  FConn.StartTransaction;
  try
    FConn.ExecSQL('create table ventes_pays (pays text, ca real)');
    for I := 0 to High(Pays) do
      FConn.ExecSQL('insert into ventes_pays values (?, ?)', [Pays[I], CA[I]]);

    FConn.ExecSQL('create table villes (ville text, an2010 real, an2020 real)');
    for I := 0 to High(Villes) do
      FConn.ExecSQL('insert into villes values (?, ?, ?)', [Villes[I], V2010[I], V2020[I]]);

    FConn.ExecSQL('create table categories (id integer, parent_id integer, nom text, valeur real)');
    for I := 0 to High(Cats) do
      if I = 0 then
        FConn.ExecSQL('insert into categories values (?, null, ?, ?)',
          [I + 1, Cats[I], CatVal[I]])
      else
        FConn.ExecSQL('insert into categories values (?, ?, ?, ?)',
          [I + 1, CatParent[I] + 1, Cats[I], CatVal[I]]);

    FConn.ExecSQL('create table flux (source text, cible text, valeur real)');
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Charbon', 'Electricite', 60]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Gaz', 'Electricite', 90]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Gaz', 'Chaleur', 120]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Nucleaire', 'Electricite', 280]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Renouvelables', 'Electricite', 110]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Renouvelables', 'Chaleur', 40]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Electricite', 'Industrie', 150]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Electricite', 'Residentiel', 170]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Electricite', 'Transports', 20]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Electricite', 'Pertes', 200]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Chaleur', 'Industrie', 70]);
    FConn.ExecSQL('insert into flux values (?, ?, ?)', ['Chaleur', 'Residentiel', 90]);

    { format long : (serie, etape, valeur) }
    FConn.ExecSQL('create table ecoutes (genre text, mois integer, nb real)');
    for K := 0 to High(Genres) do
      for S := 1 to 24 do
        FConn.ExecSQL('insert into ecoutes values (?, ?, ?)',
          [Genres[K], S, Max(2.0, 20 + 15 * Sin((S + K * 4) / 3.5) +
            12 * Exp(-Sqr(S - (K * 4 + 2)) / 18.0))]);

    FConn.ExecSQL('create table releves (station text, jour integer, ecart real)');
    for K := 0 to High(Stations) do
      for S := 1 to 60 do
        FConn.ExecSQL('insert into releves values (?, ?, ?)',
          [Stations[K], S, 10 * Sin((S + K * 5) / (4 + K)) + (Random - 0.5) * 6]);

    FConn.ExecSQL('create table voitures (modele text, puissance real, poids real, ' +
      'conso real, prix real, coffre real)');
    for I := 0 to 35 do
    begin
      G := I mod 3;
      V := 60 + G * 50 + Random * 40;
      FConn.ExecSQL('insert into voitures values (?, ?, ?, ?, ?, ?)',
        ['Modele ' + IntToStr(I + 1), V, 900 + G * 350 + Random * 250, 4 + V / 40 + Random * 1.5,
         10 + V / 4 + Random * 8, 250 + G * 150 + Random * 150]);
    end;

    FConn.ExecSQL('create table cours (jour text, ouv real, haut real, bas real, clot real)');
    D0 := EncodeDate(2024, 1, 2);
    Price := 100;
    for I := 0 to 39 do
    begin
      O := Price;
      C := O + (Random - 0.47) * 6;
      H := Max(O, C) + Random * 3;
      L := Min(O, C) - Random * 3;
      Price := C;
      FConn.ExecSQL('insert into cours values (?, ?, ?, ?, ?)',
        [FormatDateTime('dd/mm', D0 + I), O, H, L, C]);
    end;

    FConn.ExecSQL('create table taches (nom text, debut date, fin date)');
    D0 := EncodeDate(2024, 3, 1);
    for I := 0 to High(Taches) do
      FConn.ExecSQL('insert into taches values (?, ?, ?)',
        [Taches[I], FormatDateTime('yyyy-mm-dd', D0 + TDeb[I]),
         FormatDateTime('yyyy-mm-dd', D0 + TDeb[I] + TDur[I])]);

    FConn.ExecSQL('create table mesures (groupe text, valeur real)');
    for G := 0 to High(Groupes) do
      for I := 1 to 80 do
      begin
        V := 0;
        for K := 1 to 6 do
          V := V + Random;
        FConn.ExecSQL('insert into mesures values (?, ?)',
          [Groupes[G], 40 + G * 8 + (V - 3) * (6 + G * 2)]);
      end;
    FConn.Commit;
  except
    FConn.Rollback;
    raise;
  end;
end;

procedure TDemoSources.AddScenario(const AName: string; AClass: TChartClass;
  ALayout: TChartDataLayout; const ASQL, ACaption, AValues, ASeries, AStep, AKey, AParent,
  ATarget, ATitle: string);
var
  S: TScenario;
begin
  S.Name := AName;
  S.ChartClass := AClass;
  S.Layout := ALayout;
  S.SQL := ASQL;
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

procedure TDemoSources.DefineScenarios;
begin
  AddScenario('SQL - Lollipop - CA par pays', TLollipopCtrl, dlRecords,
    'select pays, ca from ventes_pays order by ca desc', 'pays', 'ca', '', '', '', '', '',
    'Chiffre d''affaires par pays (M)');
  AddScenario('SQL - Dumbbell - population', TDumbbellCtrl, dlRecords,
    'select ville, an2010, an2020 from villes', 'ville', 'an2010,an2020', '', '', '', '', '',
    'Population des villes (milliers)');
  AddScenario('SQL - Treemap - arbre', TTreemapCtrl, dlTree,
    'select id, parent_id, nom, valeur from categories', 'nom', 'valeur', '', '', 'id', 'parent_id', '',
    'Population (M)');
  AddScenario('SQL - Circle packing - arbre', TCirclePackingCtrl, dlTree,
    'select id, parent_id, nom, valeur from categories', 'nom', 'valeur', '', '', 'id', 'parent_id', '',
    'Population (M)');
  AddScenario('SQL - Sunburst - arbre', TSunburstCtrl, dlTree,
    'select id, parent_id, nom, valeur from categories', 'nom', 'valeur', '', '', 'id', 'parent_id', '',
    'Population (M)');
  AddScenario('SQL - Sankey - flux', TSankeyCtrl, dlLinks,
    'select source, cible, valeur from flux', 'source', 'valeur', '', '', '', '', 'cible',
    'Flux d''energie (TWh)');
  AddScenario('SQL - StreamGraph - format long', TStreamGraphCtrl, dlLong,
    'select genre, mois, nb from ecoutes order by genre, mois', '', 'nb', 'genre', 'mois', '', '', '',
    'Ecoutes par genre');
  AddScenario('SQL - Horizon - format long', THorizonCtrl, dlLong,
    'select station, jour, ecart from releves order by station, jour', '', 'ecart', 'station', 'jour',
    '', '', '', 'Ecarts a la moyenne');
  AddScenario('SQL - Coordonnees paralleles', TParallelCoordsCtrl, dlSeries,
    'select modele, puissance, poids, conso, prix, coffre from voitures', 'modele',
    'puissance,poids,conso,prix,coffre', '', '', '', '', '', 'Vehicules');
  AddScenario('SQL - Spider - format large', TSpiderCtrl, dlSeries,
    'select modele, puissance, poids, conso, prix, coffre from voitures limit 4', 'modele',
    'puissance,poids,conso,prix,coffre', '', '', '', '', '', 'Comparatif');
  AddScenario('SQL - Candlestick - cours', TCandlestickCtrl, dlRecords,
    'select jour, ouv, haut, bas, clot from cours', 'jour', 'ouv,haut,bas,clot', '', '', '', '', '',
    'Cours boursier');
  AddScenario('SQL - Gantt - planning', TGanttCtrl, dlRecords,
    'select nom, debut, fin from taches', 'nom', 'debut,fin', '', '', '', '', '', 'Planning projet');
  AddScenario('SQL - Violin - distributions', TViolinCtrl, dlGroups,
    'select groupe, valeur from mesures', 'groupe', 'valeur', '', '', '', '', '', 'Mesures par groupe');
  { memes composants, meme mapping, source CSV (TChartCsvFeed) }
  AddCsvScenario('CSV - Lollipop', 'data\ventes.csv', TLollipopCtrl, dlRecords, 'Pays', 'CA', '', '',
    '', '', '', 'CA par pays (CSV ; virgule decimale)');
  AddCsvScenario('CSV - Sankey', 'data\flux.csv', TSankeyCtrl, dlLinks, 'source', 'valeur', '', '',
    '', '', 'cible', 'Flux (CSV UTF-8)');
  AddCsvScenario('CSV - Horizon (format long)', 'data\releves.csv', THorizonCtrl, dlLong, '',
    'ecart', 'station', 'jour', '', '', '', 'Releves (CSV , )');
  AddCsvScenario('CSV - Gantt (dates jj/mm/aaaa)', 'data\taches.csv', TGanttCtrl, dlRecords,
    'Tâche', 'Début,Fin', '', '', '', '', '', 'Planning (CSV)');
end;

procedure TDemoSources.AddCsvScenario(const AName, AFile: string; AClass: TChartClass;
  ALayout: TChartDataLayout; const ACaption, AValues, ASeries, AStep, AKey, AParent, ATarget,
  ATitle: string);
begin
  AddScenario(AName, AClass, ALayout, '', ACaption, AValues, ASeries, AStep, AKey, AParent,
    ATarget, ATitle);
  FScenarios[High(FScenarios)].CsvFile := AFile;
end;

{ meme mapping pour toutes les sources : TChartFeed est l'interface commune }
procedure TDemoSources.ApplyMapping(AFeed: TChartFeed; AChart: TChartBase; const AScenario: TScenario);
begin
  AFeed.Chart := AChart;
  AFeed.Layout := AScenario.Layout;
  AFeed.CaptionField := AScenario.CaptionField;
  AFeed.ValueFields.CommaText := AScenario.ValueFields;
  AFeed.SeriesField := AScenario.SeriesField;
  AFeed.StepField := AScenario.StepField;
  AFeed.KeyField := AScenario.KeyField;
  AFeed.ParentField := AScenario.ParentField;
  AFeed.TargetField := AScenario.TargetField;
end;

{ dossier data\ : a cote de l'executable, sinon deux niveaux au-dessus (Win32\Debug) }
function TDemoSources.DataFile(const AName: string): string;
var
  Base: string;
begin
  if (Pos(':', AName) > 0) or (Copy(AName, 1, 2) = '\\') then Exit(AName);
  Base := ExtractFilePath(ParamStr(0));
  Result := Base + AName;
  if not FileExists(Result) then Result := ExpandFileName(Base + '..\..\' + AName);
end;

procedure TDemoSources.ListFor(AClass: TClass; AList: TStrings; AIndexes: TList<Integer>);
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

function TDemoSources.DefaultText(AIndex: Integer): string;
begin
  if FScenarios[AIndex].CsvFile <> '' then
    Result := FScenarios[AIndex].CsvFile
  else
    Result := FScenarios[AIndex].SQL;
end;

function TDemoSources.Load(AChart: TChartBase; AIndex: Integer; const ASQLOrFile: string): string;
var
  S: TScenario;
  Txt: string;
begin
  S := FScenarios[AIndex];
  Txt := Trim(ASQLOrFile);
  if Txt = '' then Txt := DefaultText(AIndex);
  try
    if S.CsvFile <> '' then
    begin
      FFeed.Chart := nil;
      ApplyMapping(FCsv, AChart, S);
      FCsv.FileName := DataFile(Txt);
      FCsv.Execute;
      Result := Format('%d ligne(s) lue(s) dans %s', [FCsv.RowCount, ExtractFileName(FCsv.FileName)]);
    end
    else
    begin
      FCsv.Chart := nil;
      ApplyMapping(FFeed, AChart, S);
      FFeed.ExecuteSQL(Txt);
      Result := Format('%d ligne(s) lue(s) (SQL)', [FFeed.Query.RecordCount]);
    end;
    AChart.Title := S.Title;
  except
    on E: Exception do
      Result := 'Erreur : ' + E.Message;
  end;
end;

end.
