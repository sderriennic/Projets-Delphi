unit Dergen.Chart.Demo.Csv;

{ Sources de donnees de la demonstration : fichiers CSV (dossier data\).
  Chaque jeu de donnees (scenario) est associe a une classe de diagramme et a un mapping de champs ;
  l'interface (TChartFeed) est la meme pour toutes les sources et tous les composants.
  Les sources SQL (FireDAC) sont dans la demonstration dediee : DemoFireDAC. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes,
  Dergen.Chart.Base, Dergen.Chart.Data,
  Dergen.Chart.Lollipop, Dergen.Chart.Sankey, Dergen.Chart.Horizon, Dergen.Chart.Gantt;

type
  TChartClass = class of TChartBase;

  TCsvScenario = record
    Name: string;
    ChartClass: TChartClass;
    Layout: TChartDataLayout;
    CsvFile: string;
    CaptionField, ValueFields, SeriesField, StepField, KeyField, ParentField, TargetField: string;
    Title: string;
  end;

  TDemoCsvSources = class(TComponent)
  private
    FCsv: TChartCsvFeed;
    FScenarios: TArray<TCsvScenario>;
    procedure DefineScenarios;
    procedure AddCsvScenario(const AName, AFile: string; AClass: TChartClass;
      ALayout: TChartDataLayout; const ACaption, AValues: string; const ASeries: string = '';
      const AStep: string = ''; const AKey: string = ''; const AParent: string = '';
      const ATarget: string = ''; const ATitle: string = '');
    procedure ApplyMapping(AChart: TChartBase; const S: TCsvScenario);
    function DataFile(const AName: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { indices des jeux de donnees compatibles avec AClass ; remplit AList avec leurs noms }
    procedure ListFor(AClass: TClass; AList: TStrings; AIndexes: TList);
    { charge le jeu AIndex dans AChart ; AFile : chemin du fichier ("" = celui du jeu).
      Retourne un message d'etat }
    function Load(AChart: TChartBase; AIndex: Integer; const AFile: string): string;
    function DefaultText(AIndex: Integer): string;
  end;

implementation

constructor TDemoCsvSources.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FCsv := TChartCsvFeed.Create(Self);
  DefineScenarios;
end;

destructor TDemoCsvSources.Destroy;
begin
  FCsv.Chart := nil;
  inherited Destroy;
end;

procedure TDemoCsvSources.DefineScenarios;
begin
  AddCsvScenario('CSV - Lollipop', 'data\ventes.csv', TLollipopCtrl, dlRecords, 'Pays', 'CA', '', '',
    '', '', '', 'CA par pays (CSV ; virgule decimale)');
  AddCsvScenario('CSV - Sankey', 'data\flux.csv', TSankeyCtrl, dlLinks, 'source', 'valeur', '', '',
    '', '', 'cible', 'Flux (CSV UTF-8)');
  AddCsvScenario('CSV - Horizon (format long)', 'data\releves.csv', THorizonCtrl, dlLong, '',
    'ecart', 'station', 'jour', '', '', '', 'Releves (CSV , )');
  AddCsvScenario('CSV - Gantt (dates jj/mm/aaaa)', 'data\taches.csv', TGanttCtrl, dlRecords,
    'T'#226'che', 'D'#233'but,Fin', '', '', '', '', '', 'Planning (CSV)');
end;

procedure TDemoCsvSources.AddCsvScenario(const AName, AFile: string; AClass: TChartClass;
  ALayout: TChartDataLayout; const ACaption, AValues, ASeries, AStep, AKey, AParent, ATarget,
  ATitle: string);
var
  S: TCsvScenario;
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

procedure TDemoCsvSources.ApplyMapping(AChart: TChartBase; const S: TCsvScenario);
begin
  FCsv.Chart := AChart;
  FCsv.Layout := S.Layout;
  FCsv.CaptionField := S.CaptionField;
  FCsv.ValueFields.CommaText := S.ValueFields;
  FCsv.SeriesField := S.SeriesField;
  FCsv.StepField := S.StepField;
  FCsv.KeyField := S.KeyField;
  FCsv.ParentField := S.ParentField;
  FCsv.TargetField := S.TargetField;
end;

{ dossier data\ : a cote de l'executable, sinon deux niveaux au-dessus (Win32\Debug) }
function TDemoCsvSources.DataFile(const AName: string): string;
var
  Base: string;
begin
  if (Pos(':', AName) > 0) or (Copy(AName, 1, 2) = '\\') then Exit(AName);
  Base := ExtractFilePath(ParamStr(0));
  Result := Base + AName;
  if not FileExists(Result) then Result := ExpandFileName(Base + '..\..\' + AName);
end;

procedure TDemoCsvSources.ListFor(AClass: TClass; AList: TStrings; AIndexes: TList);
var
  I: Integer;
begin
  AList.Clear;
  AIndexes.Clear;
  for I := 0 to High(FScenarios) do
    if FScenarios[I].ChartClass = AClass then
    begin
      AList.Add(FScenarios[I].Name);
      AIndexes.Add(Pointer(I));
    end;
end;

function TDemoCsvSources.DefaultText(AIndex: Integer): string;
begin
  Result := FScenarios[AIndex].CsvFile;
end;

function TDemoCsvSources.Load(AChart: TChartBase; AIndex: Integer; const AFile: string): string;
var
  S: TCsvScenario;
  Txt: string;
begin
  S := FScenarios[AIndex];
  Txt := Trim(AFile);
  if Txt = '' then Txt := DefaultText(AIndex);
  try
    ApplyMapping(AChart, S);
    FCsv.FileName := DataFile(Txt);
    FCsv.Execute;
    Result := Format('%d ligne(s) lue(s) dans %s', [FCsv.RowCount, ExtractFileName(FCsv.FileName)]);
    AChart.Title := S.Title;
  except
    on E: Exception do
      Result := 'Erreur : ' + E.Message;
  end;
end;

end.
