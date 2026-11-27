{******************************************************************************
 * Dergen.Chart.Data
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
unit Dergen.Chart.Data;

{ Alimentation standardisee des diagrammes Dergen.Chart depuis une source tabulaire.
  Meme interface, memes champs de mapping et meme comportement pour TOUS les composants,
  quelle que soit la source :
    TChartDataFeed   : un TDataSet quelconque (TFDQuery, TClientDataSet, ...)
    TChartFireDAC    : requete SQL FireDAC (unite Dergen.Chart.FireDAC)
    TChartCsvFeed    : fichier / URL / texte CSV
    TChartJsonFeed / TChartXmlFeed (Dergen.Chart.Data.Docs) : fichier / URL / texte JSON ou XML
  Interface commune (TChartFeed) :
    Chart, Layout, CaptionField, ColorField, ValueFields, SeriesField, StepField,
    KeyField, ParentField, TargetField, ClearBefore, OnAfterFeed
    Execute : (re)lit la source et reconstruit le diagramme
    Refresh : reconstruit le diagramme depuis la source deja ouverte / chargee

  Layout (dlAuto = choisi d'apres le composant) :
    dlRecords : un enregistrement = un element
                Lollipop/Gauge/Pie/Funnel : Valeur ; Waterfall : Valeur (delta) ; Bullet : Valeur, Cible ;
                Dumbbell : De, Vers ; Candlestick : Ouverture, Haut, Bas, Cloture ;
                Radar : Angle, Rayon ; Voronoi : X, Y ; Gantt : Debut, Fin ;
                Venn : CaptionField = 'A' (ensemble), 'A & B' (intersection), 'A & B & C' (triple), Valeur ;
                Choropleth : CaptionField = code ISO3 ou nom du pays, Valeur ;
                CalendarHeatmap : Date, [Valeur] ; Pareto, Waffle : Valeur ; Timeline : Debut, [Fin] ;
                UpSet : CaptionField = ensembles separes par NameSeparator ('A+B'), Valeur (effectif)
    dlSeries  : un enregistrement = une serie, une colonne de ValueFields = une etape / un axe (Splom : une variable)
                (Spider, Bump, Heatmap, Horizon, StreamGraph, ParallelCoords, WindRose, Spectrogram,
                Line, Bar, Area, Sparkline, Marimekko, Tornado, ControlChart) ;
                les noms des colonnes alimentent les etiquettes d'etapes / d'axes
    dlLong    : format long (SeriesField, StepField, ValueFields[0]) pivote en series
    dlGroups  : les valeurs des enregistrements sont ajoutees au groupe nomme par CaptionField
                (Beeswarm, Violin, Ridgeline, BoxPlot, Histogram, Density : 1 valeur ; Polar : angle, rayon ;
                Bubble, Ternary : X, Y, taille (A, B, C) ; Smith : r, x ; Scatter, Hexbin, Contour, BlandAltman : X, Y (A, B) ; libelle du point facultatif dans KeyField)
    dlTree    : KeyField, ParentField, CaptionField, ValueFields[0]
                (Treemap, Sunburst, Icicle, Dendrogram, CirclePacking, SankeyTree, OrgChart, MindMap)
    dlLinks   : CaptionField = source, TargetField = cible, ValueFields[0] = flux
                (Network, Chord, ArcDiagram, Sankey, Alluvial ; les etapes d'Alluvial sont calculees ;
                Flowchart : les types d'etape sont deduits (entree/sortie = debut/fin, plusieurs sorties =
                decision) ; Sequence : participants dans l'ordre d'apparition, messages dans l'ordre des
                enregistrements, une valeur <= 0 donne un retour en pointille ;
                Pert : CaptionField = predecesseur (vide pour une tache de depart), TargetField = tache,
                ValueFields[0] = duree de la tache ; chaque tache doit figurer au moins une fois en cible)
  CaptionField / ColorField sont facultatifs. ValueFields vide = tous les champs numeriques
  non utilises par ailleurs. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Generics.Collections,
  Data.DB, System.Net.HttpClient, Vcl.Graphics,
  Dergen.Chart.Base, Dergen.Chart.Struct, Dergen.Chart.Stats, Dergen.Chart.Cartesian,
  Dergen.Chart.Radar, Dergen.Chart.Polar, Dergen.Chart.Voronoi, Dergen.Chart.WindRose,
  Dergen.Chart.Network, Dergen.Chart.Sankey, Dergen.Chart.Alluvial, Dergen.Chart.Spider,
  Dergen.Chart.Waterfall, Dergen.Chart.Lollipop, Dergen.Chart.Bump, Dergen.Chart.Gantt,
  Dergen.Chart.Beeswarm, Dergen.Chart.Gauge, Dergen.Chart.Bullet, Dergen.Chart.Heatmap,
  Dergen.Chart.Spectrogram, Dergen.Chart.CalendarHeatmap, Dergen.Chart.Candlestick, Dergen.Chart.Dumbbell,
  Dergen.Chart.StreamGraph, Dergen.Chart.ParallelCoords, Dergen.Chart.Horizon,
  Dergen.Chart.Violin, Dergen.Chart.Ridgeline, Dergen.Chart.Chord, Dergen.Chart.ArcDiagram,
  Dergen.Chart.Histogram, Dergen.Chart.Density, Dergen.Chart.Bubble, Dergen.Chart.Flowchart,
  Dergen.Chart.Sequence, Dergen.Chart.Pie, Dergen.Chart.BoxPlot, Dergen.Chart.Funnel,
  Dergen.Chart.Series, Dergen.Chart.Line, Dergen.Chart.Bar, Dergen.Chart.Area, Dergen.Chart.Scatter,
  Dergen.Chart.Venn, Dergen.Chart.Choropleth, Dergen.Chart.Pareto, Dergen.Chart.Marimekko,
  Dergen.Chart.Sparkline, Dergen.Chart.Hexbin, Dergen.Chart.Timeline, Dergen.Chart.Pert,
  Dergen.Chart.Tornado, Dergen.Chart.Waffle, Dergen.Chart.UpSet, Dergen.Chart.Contour,
  Dergen.Chart.ControlChart, Dergen.Chart.Renko, Dergen.Chart.Kagi, Dergen.Chart.RadialBar, Dergen.Chart.FanChart, Dergen.Chart.BlandAltman, Dergen.Chart.Ternary, Dergen.Chart.Splom, Dergen.Chart.Smith, Dergen.Chart.WordCloud;

type
  TChartDataLayout = (dlAuto, dlRecords, dlSeries, dlLong, dlGroups, dlTree, dlLinks);

  { ---- sources de lignes : abstraction commune TDataSet / CSV ---- }

  TChartRowSource = class
  public
    function FieldCount: Integer; virtual; abstract;
    function FieldName(AIndex: Integer): string; virtual; abstract;
    function FieldLabel(AIndex: Integer): string; virtual;
    function IsNumeric(AIndex: Integer): Boolean; virtual; abstract;
    procedure First; virtual; abstract;
    procedure Next; virtual; abstract;
    function Eof: Boolean; virtual; abstract;
    function IsNull(AIndex: Integer): Boolean; virtual; abstract;
    function AsString(AIndex: Integer): string; virtual; abstract;
    function AsFloat(AIndex: Integer): Double; virtual; abstract;
    function IndexOf(const AName: string): Integer;
  end;

  TDataSetRowSource = class(TChartRowSource)
  private
    FDataSet: TDataSet;
  public
    constructor Create(ADataSet: TDataSet);
    function FieldCount: Integer; override;
    function FieldName(AIndex: Integer): string; override;
    function FieldLabel(AIndex: Integer): string; override;
    function IsNumeric(AIndex: Integer): Boolean; override;
    procedure First; override;
    procedure Next; override;
    function Eof: Boolean; override;
    function IsNull(AIndex: Integer): Boolean; override;
    function AsString(AIndex: Integer): string; override;
    function AsFloat(AIndex: Integer): Double; override;
  end;

  TCsvColumnKind = (ckText, ckNumber, ckDate);

  { table CSV en memoire }
  TCsvTable = class(TChartRowSource)
  private
    FNames: TStringList;
    FKinds: TList<TCsvColumnKind>;
    FRows: TList<TArray<string>>;
    FPos: Integer;
    function Cell(AIndex: Integer): string;
    procedure DetectKinds(AColumns: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure Parse(const AText: string; ADelimiter: Char; AHasHeader: Boolean);
    { table deja decoupee en lignes (JSON, XML...) ; les lignes plus courtes sont completees }
    procedure LoadRows(const ANames: TArray<string>; ARows: TList<TArray<string>>);
    function RowCount: Integer;
    function FieldCount: Integer; override;
    function FieldName(AIndex: Integer): string; override;
    function IsNumeric(AIndex: Integer): Boolean; override;
    procedure First; override;
    procedure Next; override;
    function Eof: Boolean; override;
    function IsNull(AIndex: Integer): Boolean; override;
    function AsString(AIndex: Integer): string; override;
    function AsFloat(AIndex: Integer): Double; override;
  end;

  { ---- composant de base : interface standard ---- }

  TChartFeed = class(TComponent)
  private
    FChart: TChartBase;
    FLayout: TChartDataLayout;
    FCaptionField, FColorField, FSeriesField, FStepField: string;
    FKeyField, FParentField, FTargetField: string;
    FValueFields: TStrings;
    FClearBefore, FBusy: Boolean;
    FOnAfterFeed: TNotifyEvent;
    FSrc: TChartRowSource;
    procedure SetChart(AValue: TChartBase);
    procedure SetValueFields(AValue: TStrings);
    function ResolveLayout: TChartDataLayout;
    function FieldOf(const AName: string; ARequired: Boolean): Integer;
    function ValueFieldList(ALayoutFields: Integer): TArray<Integer>;
    function Num(AIndex: Integer): Double;
    function Txt(AIndex: Integer): string;
    function ColorOf(AIndex: Integer): TColor;
    procedure FeedRecords;
    procedure FeedSeries;
    procedure FeedLong;
    procedure FeedGroups;
    procedure FeedTree;
    procedure FeedLinks;
    procedure FeedPert;
    function NewSeries(const ACaption: string; AColor: TColor): TChartItem;
    procedure SeriesAdd(AItem: TChartItem; const AValue: Double);
    procedure SetStepLabels(ALabels: TStrings);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    { source de lignes prete a etre lue ; liberee par CloseSource }
    function OpenSource: TChartRowSource; virtual; abstract;
    procedure CloseSource(ASource: TChartRowSource); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { reconstruit le diagramme depuis la source }
    procedure Refresh;
    { (re)lit la source puis reconstruit le diagramme }
    procedure Execute; virtual;
  published
    property Chart: TChartBase read FChart write SetChart;
    property Layout: TChartDataLayout read FLayout write FLayout default dlAuto;
    property CaptionField: string read FCaptionField write FCaptionField;
    property ColorField: string read FColorField write FColorField;
    property ValueFields: TStrings read FValueFields write SetValueFields;
    property SeriesField: string read FSeriesField write FSeriesField;
    property StepField: string read FStepField write FStepField;
    property KeyField: string read FKeyField write FKeyField;
    property ParentField: string read FParentField write FParentField;
    property TargetField: string read FTargetField write FTargetField;
    property ClearBefore: Boolean read FClearBefore write FClearBefore default True;
    property OnAfterFeed: TNotifyEvent read FOnAfterFeed write FOnAfterFeed;
  end;

  { ---- TDataSet ---- }

  TChartDataFeed = class;

  TChartFeedLink = class(TDataLink)
  private
    FOwner: TChartDataFeed;
  protected
    procedure ActiveChanged; override;
    procedure DataSetChanged; override;
  public
    constructor Create(AOwner: TChartDataFeed);
  end;

  TChartDataFeed = class(TChartFeed)
  private
    FSource: TDataSource;
    FLink: TChartFeedLink;
    FAutoRefresh: Boolean;
    function GetDataSet: TDataSet;
    procedure SetDataSet(AValue: TDataSet);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    function OpenSource: TChartRowSource; override;
    procedure CloseSource(ASource: TChartRowSource); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property DataSet: TDataSet read GetDataSet write SetDataSet;
    property AutoRefresh: Boolean read FAutoRefresh write FAutoRefresh default False;
  end;

  { ---- CSV ---- }

  TChartCsvEncoding = (ceAuto, ceUTF8, ceANSI);

  TChartCsvFeed = class(TChartFeed)
  private
    FTable: TCsvTable;
    FFileName: string;
    FDelimiter: string;
    FHasHeader: Boolean;
    FEncoding: TChartCsvEncoding;
    FURL: string;
    FHeaders: TStrings;
    procedure SetHeaders(AValue: TStrings);
  protected
    function OpenSource: TChartRowSource; override;
    procedure CloseSource(ASource: TChartRowSource); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { charge puis construit le diagramme }
    procedure LoadFromFile(const AFileName: string);
    procedure LoadFromURL(const AURL: string);
    procedure LoadFromBytes(const ABytes: TBytes);
    procedure LoadFromStrings(AStrings: TStrings);
    procedure LoadFromText(const AText: string);
    { URL renseignee : telechargement, sinon FileName }
    procedure Execute; override;
    function RowCount: Integer;
  published
    property FileName: string read FFileName write FFileName;
    property URL: string read FURL write FURL;
    { en-tetes HTTP, une ligne Nom=Valeur par en-tete }
    property Headers: TStrings read FHeaders write SetHeaders;
    { '' = detecte (; , tabulation |) }
    property Delimiter: string read FDelimiter write FDelimiter;
    property HasHeader: Boolean read FHasHeader write FHasHeader default True;
    property Encoding: TChartCsvEncoding read FEncoding write FEncoding default ceAuto;
  end;

{ ---- telechargement (CSV, JSON, XML) ---- }

{ corps de la reponse a un GET http/https ; AHeaders : lignes "Nom=Valeur" (ex. Authorization=Bearer ...) ;
  leve une exception si le code HTTP est >= 400 }
function ChartHttpGet(const AUrl: string; AHeaders: TStrings = nil): TBytes;

implementation

type
  TTreeRow = record
    Key, Parent, Caption: string;
    Value: Double;
    Color: TColor;
    Done: Boolean;
  end;

  TLinkEdge = record
    A, B: Integer;
    W: Double;
  end;

{ ======================= analyse de nombres / dates ======================= }

function TryParseNumber(const AText: string; out AValue: Double): Boolean;
var
  S: string;
  FS: TFormatSettings;
begin
  S := Trim(AText);
  if S = '' then Exit(False);
  FS := TFormatSettings.Create;
  FS.DecimalSeparator := '.';
  FS.ThousandSeparator := #0;
  S := StringReplace(S, #160, '', [rfReplaceAll]);
  S := StringReplace(S, ' ', '', [rfReplaceAll]);
  if (Pos(',', S) > 0) and (Pos('.', S) = 0) then
    S := StringReplace(S, ',', '.', [])
  else if (Pos(',', S) > 0) and (Pos('.', S) > 0) then
    S := StringReplace(S, ',', '', [rfReplaceAll]);
  Result := TryStrToFloat(S, AValue, FS);
end;

{ yyyy-mm-dd[ T]hh:nn[:ss]  ou  dd/mm/yyyy[ hh:nn[:ss]]  (jour en premier) }
function TryParseDate(const AText: string; out AD: TDateTime): Boolean;
var
  S, DatePart, TimePart: string;
  P, Y, M, Dd, H, N, Sec: Integer;
  Parts: TArray<string>;
  T: TDateTime;
begin
  Result := False;
  AD := 0;
  S := Trim(AText);
  if Length(S) < 8 then Exit;
  P := Pos('T', S);
  if P = 0 then P := Pos(' ', S);
  if P > 0 then
  begin
    DatePart := Copy(S, 1, P - 1);
    TimePart := Trim(Copy(S, P + 1, MaxInt));
  end
  else
  begin
    DatePart := S;
    TimePart := '';
  end;
  if Pos('-', DatePart) > 0 then
  begin
    Parts := DatePart.Split(['-']);
    if Length(Parts) <> 3 then Exit;
    if not (TryStrToInt(Parts[0], Y) and TryStrToInt(Parts[1], M) and TryStrToInt(Parts[2], Dd)) then Exit;
  end
  else if Pos('/', DatePart) > 0 then
  begin
    Parts := DatePart.Split(['/']);
    if Length(Parts) <> 3 then Exit;
    if not (TryStrToInt(Parts[0], Dd) and TryStrToInt(Parts[1], M) and TryStrToInt(Parts[2], Y)) then Exit;
  end
  else
    Exit;
  if (Y < 100) or not TryEncodeDate(Y, M, Dd, AD) then Exit;
  if TimePart <> '' then
  begin
    Parts := TimePart.Split([':']);
    H := 0;
    N := 0;
    Sec := 0;
    if Length(Parts) >= 1 then if not TryStrToInt(Parts[0], H) then Exit;
    if Length(Parts) >= 2 then if not TryStrToInt(Parts[1], N) then Exit;
    if Length(Parts) >= 3 then if not TryStrToInt(Copy(Parts[2], 1, 2), Sec) then Exit;
    if not TryEncodeTime(H, N, Sec, 0, T) then Exit;
    AD := AD + T;
  end;
  Result := True;
end;

{ ======================= TChartRowSource ======================= }

function TChartRowSource.FieldLabel(AIndex: Integer): string;
begin
  Result := FieldName(AIndex);
end;

function TChartRowSource.IndexOf(const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to FieldCount - 1 do
    if SameText(FieldName(I), AName) then Exit(I);
  Result := -1;
end;

{ ======================= TDataSetRowSource ======================= }

constructor TDataSetRowSource.Create(ADataSet: TDataSet);
begin
  inherited Create;
  FDataSet := ADataSet;
end;

function TDataSetRowSource.FieldCount: Integer;
begin
  Result := FDataSet.FieldCount;
end;

function TDataSetRowSource.FieldName(AIndex: Integer): string;
begin
  Result := FDataSet.Fields[AIndex].FieldName;
end;

function TDataSetRowSource.FieldLabel(AIndex: Integer): string;
begin
  Result := FDataSet.Fields[AIndex].DisplayLabel;
end;

function TDataSetRowSource.IsNumeric(AIndex: Integer): Boolean;
begin
  Result := FDataSet.Fields[AIndex].DataType in [ftSmallint, ftInteger, ftWord, ftFloat, ftCurrency,
    ftBCD, ftFMTBcd, ftLargeint, ftLongWord, ftShortint, ftByte, ftExtended, ftSingle, ftDate,
    ftTime, ftDateTime, ftTimeStamp];
end;

procedure TDataSetRowSource.First;
begin
  FDataSet.First;
end;

procedure TDataSetRowSource.Next;
begin
  FDataSet.Next;
end;

function TDataSetRowSource.Eof: Boolean;
begin
  Result := FDataSet.Eof;
end;

function TDataSetRowSource.IsNull(AIndex: Integer): Boolean;
begin
  Result := FDataSet.Fields[AIndex].IsNull;
end;

function TDataSetRowSource.AsString(AIndex: Integer): string;
begin
  Result := FDataSet.Fields[AIndex].AsString;
end;

function TDataSetRowSource.AsFloat(AIndex: Integer): Double;
begin
  if FDataSet.Fields[AIndex] is TDateTimeField then
    Result := FDataSet.Fields[AIndex].AsDateTime
  else
    Result := FDataSet.Fields[AIndex].AsFloat;
end;

{ ======================= TCsvTable ======================= }

constructor TCsvTable.Create;
begin
  inherited Create;
  FNames := TStringList.Create;
  FKinds := TList<TCsvColumnKind>.Create;
  FRows := TList<TArray<string>>.Create;
end;

destructor TCsvTable.Destroy;
begin
  FRows.Free;
  FKinds.Free;
  FNames.Free;
  inherited Destroy;
end;

procedure TCsvTable.Clear;
begin
  FNames.Clear;
  FKinds.Clear;
  FRows.Clear;
  FPos := 0;
end;

procedure TCsvTable.Parse(const AText: string; ADelimiter: Char; AHasHeader: Boolean);
var
  Records: TList<TArray<string>>;
  Cur: TList<string>;
  Field: TStringBuilder;
  I, C, R, N, Pass: Integer;
  Quoted, FieldStarted: Boolean;
  Ch: Char;
  Cnt: array[0..3] of Integer;
  Delims: string;
  FirstLine: string;
  InQ: Boolean;
  Row: TArray<string>;
begin
  Clear;
  if Trim(AText) = '' then Exit;
  { delimiteur : detecte sur la premiere ligne hors guillemets }
  if ADelimiter = #0 then
  begin
    Delims := ';,' + #9 + '|';
    for I := 0 to 3 do
      Cnt[I] := 0;
    InQ := False;
    for I := 1 to Length(AText) do
    begin
      Ch := AText[I];
      if Ch = '"' then InQ := not InQ
      else if (Ch = #10) or (Ch = #13) then
      begin
        if not InQ then Break;
      end
      else if not InQ then
        for C := 0 to 3 do
          if Ch = Delims[C + 1] then Inc(Cnt[C]);
    end;
    N := 0;
    ADelimiter := ';';
    for C := 0 to 3 do
      if Cnt[C] > N then
      begin
        N := Cnt[C];
        ADelimiter := Delims[C + 1];
      end;
  end;
  FirstLine := '';
  Records := TList<TArray<string>>.Create;
  Cur := TList<string>.Create;
  Field := TStringBuilder.Create;
  try
    Quoted := False;
    FieldStarted := False;
    I := 1;
    N := Length(AText);
    while I <= N do
    begin
      Ch := AText[I];
      if Quoted then
      begin
        if Ch = '"' then
        begin
          if (I < N) and (AText[I + 1] = '"') then
          begin
            Field.Append('"');
            Inc(I);
          end
          else
            Quoted := False;
        end
        else
          Field.Append(Ch);
      end
      else if Ch = '"' then
      begin
        Quoted := True;
        FieldStarted := True;
      end
      else if Ch = ADelimiter then
      begin
        Cur.Add(Field.ToString);
        Field.Clear;
        FieldStarted := True;
      end
      else if (Ch = #13) or (Ch = #10) then
      begin
        if (Ch = #13) and (I < N) and (AText[I + 1] = #10) then Inc(I);
        if FieldStarted or (Field.Length > 0) or (Cur.Count > 0) then
        begin
          Cur.Add(Field.ToString);
          Records.Add(Cur.ToArray);
        end;
        Cur.Clear;
        Field.Clear;
        FieldStarted := False;
      end
      else
      begin
        Field.Append(Ch);
        FieldStarted := True;
      end;
      Inc(I);
    end;
    if FieldStarted or (Field.Length > 0) or (Cur.Count > 0) then
    begin
      Cur.Add(Field.ToString);
      Records.Add(Cur.ToArray);
    end;
    if Records.Count = 0 then Exit;
    N := 0;
    for R := 0 to Records.Count - 1 do
      N := Max(N, Length(Records[R]));
    if AHasHeader then
    begin
      for C := 0 to N - 1 do
        if (C < Length(Records[0])) and (Trim(Records[0][C]) <> '') then
          FNames.Add(Trim(Records[0][C]))
        else
          FNames.Add('Col' + IntToStr(C + 1));
      Pass := 1;
    end
    else
    begin
      for C := 0 to N - 1 do
        FNames.Add('Col' + IntToStr(C + 1));
      Pass := 0;
    end;
    for R := Pass to Records.Count - 1 do
    begin
      SetLength(Row, N);
      for C := 0 to N - 1 do
        if C < Length(Records[R]) then Row[C] := Records[R][C] else Row[C] := '';
      FRows.Add(Row);
    end;
    DetectKinds(N);
  finally
    Field.Free;
    Cur.Free;
    Records.Free;
  end;
  FPos := 0;
end;

{ type de chaque colonne : nombre, date ou texte }
procedure TCsvTable.DetectKinds(AColumns: Integer);
var
  C, R: Integer;
  K: TCsvColumnKind;
  V: Double;
  D: TDateTime;
  AllNum, AllDate, Any: Boolean;
begin
  FKinds.Clear;
  for C := 0 to AColumns - 1 do
  begin
    AllNum := True;
    AllDate := True;
    Any := False;
    for R := 0 to FRows.Count - 1 do
    begin
      if Trim(FRows[R][C]) = '' then Continue;
      Any := True;
      if AllNum and not TryParseNumber(FRows[R][C], V) then AllNum := False;
      if AllDate and not TryParseDate(FRows[R][C], D) then AllDate := False;
      if not AllNum and not AllDate then Break;
    end;
    if Any and AllNum then K := ckNumber
    else if Any and AllDate then K := ckDate
    else K := ckText;
    FKinds.Add(K);
  end;
end;

procedure TCsvTable.LoadRows(const ANames: TArray<string>; ARows: TList<TArray<string>>);
var
  C, R, N: Integer;
  Row: TArray<string>;
begin
  Clear;
  N := Length(ANames);
  for C := 0 to N - 1 do
    if Trim(ANames[C]) <> '' then FNames.Add(ANames[C]) else FNames.Add('Col' + IntToStr(C + 1));
  for R := 0 to ARows.Count - 1 do
  begin
    SetLength(Row, N);
    for C := 0 to N - 1 do
      if C < Length(ARows[R]) then Row[C] := ARows[R][C] else Row[C] := '';
    FRows.Add(Row);
  end;
  DetectKinds(N);
  FPos := 0;
end;

function TCsvTable.RowCount: Integer;
begin
  Result := FRows.Count;
end;

function TCsvTable.FieldCount: Integer;
begin
  Result := FNames.Count;
end;

function TCsvTable.FieldName(AIndex: Integer): string;
begin
  Result := FNames[AIndex];
end;

function TCsvTable.IsNumeric(AIndex: Integer): Boolean;
begin
  Result := FKinds[AIndex] in [ckNumber, ckDate];
end;

procedure TCsvTable.First;
begin
  FPos := 0;
end;

procedure TCsvTable.Next;
begin
  Inc(FPos);
end;

function TCsvTable.Eof: Boolean;
begin
  Result := FPos >= FRows.Count;
end;

function TCsvTable.Cell(AIndex: Integer): string;
begin
  Result := FRows[FPos][AIndex];
end;

function TCsvTable.IsNull(AIndex: Integer): Boolean;
begin
  Result := Trim(Cell(AIndex)) = '';
end;

function TCsvTable.AsString(AIndex: Integer): string;
begin
  Result := Cell(AIndex);
end;

function TCsvTable.AsFloat(AIndex: Integer): Double;
var
  D: TDateTime;
begin
  if (FKinds[AIndex] = ckDate) and TryParseDate(Cell(AIndex), D) then
    Result := D
  else if not TryParseNumber(Cell(AIndex), Result) then
    Result := NaN;
end;

{ ======================= TChartFeed ======================= }

constructor TChartFeed.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FValueFields := TStringList.Create;
  FClearBefore := True;
end;

destructor TChartFeed.Destroy;
begin
  FValueFields.Free;
  inherited Destroy;
end;

procedure TChartFeed.CloseSource(ASource: TChartRowSource);
begin
  { source non possedee par defaut : rien a liberer }
  Exit;
end;

procedure TChartFeed.Execute;
begin
  Refresh;
end;

procedure TChartFeed.SetChart(AValue: TChartBase);
begin
  FChart := AValue;
  if AValue <> nil then AValue.FreeNotification(Self);
end;

procedure TChartFeed.SetValueFields(AValue: TStrings);
begin
  FValueFields.Assign(AValue);
end;

procedure TChartFeed.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);
  if (AOperation = opRemove) and (AComponent = FChart) then FChart := nil;
end;

{ ---- champs ---- }

function TChartFeed.FieldOf(const AName: string; ARequired: Boolean): Integer;
begin
  Result := -1;
  if AName = '' then
  begin
    if ARequired then raise Exception.Create('Dergen.Chart.Data : champ non renseigne');
    Exit;
  end;
  Result := FSrc.IndexOf(AName);
  if (Result < 0) and ARequired then
    raise Exception.CreateFmt('Dergen.Chart.Data : champ "%s" introuvable', [AName]);
end;

function TChartFeed.Num(AIndex: Integer): Double;
begin
  if (AIndex < 0) or FSrc.IsNull(AIndex) then Result := NaN else Result := FSrc.AsFloat(AIndex);
end;

function TChartFeed.Txt(AIndex: Integer): string;
begin
  if AIndex < 0 then Result := '' else Result := FSrc.AsString(AIndex);
end;

function TChartFeed.ColorOf(AIndex: Integer): TColor;
var
  V: Double;
begin
  Result := clNone;
  if (AIndex < 0) or FSrc.IsNull(AIndex) then Exit;
  V := FSrc.AsFloat(AIndex);
  if not IsNaN(V) then Result := TColor(Round(V));
end;

{ champs de valeurs : ValueFields, sinon les champs numeriques non utilises ailleurs }
function TChartFeed.ValueFieldList(ALayoutFields: Integer): TArray<Integer>;
var
  L: TList<Integer>;
  I: Integer;
  Used: TStringList;
begin
  L := TList<Integer>.Create;
  Used := TStringList.Create;
  try
    Used.CaseSensitive := False;
    Used.Add(FCaptionField);
    Used.Add(FColorField);
    Used.Add(FSeriesField);
    Used.Add(FStepField);
    Used.Add(FKeyField);
    Used.Add(FParentField);
    Used.Add(FTargetField);
    if FValueFields.Count > 0 then
      for I := 0 to FValueFields.Count - 1 do
        L.Add(FieldOf(Trim(FValueFields[I]), True))
    else
      for I := 0 to FSrc.FieldCount - 1 do
        if FSrc.IsNumeric(I) and (Used.IndexOf(FSrc.FieldName(I)) < 0) then
          L.Add(I);
    if (ALayoutFields > 0) and (L.Count < ALayoutFields) then
      raise Exception.CreateFmt('Dergen.Chart.Data : %d champ(s) de valeur requis, %d trouve(s)',
        [ALayoutFields, L.Count]);
    Result := L.ToArray;
  finally
    Used.Free;
    L.Free;
  end;
end;

function TChartFeed.ResolveLayout: TChartDataLayout;
begin
  Result := FLayout;
  if Result <> dlAuto then Exit;
  if (FChart is TTreeChart) then Exit(dlTree);
  if (FChart is TGraphChart) then Exit(dlLinks);
  if (FChart is TSpiderCtrl) or (FChart is TBumpCtrl) or (FChart is THeatmapCtrl) or
     (FChart is THorizonCtrl) or (FChart is TStreamGraphCtrl) or (FChart is TParallelCoordsCtrl) or
     (FChart is TWindRoseCtrl) or (FChart is TSpectrogramCtrl) or (FChart is TSeriesChart) or
     (FChart is TMarimekkoCtrl) or (FChart is TSplomCtrl) then
    Exit(dlSeries);
  if (FChart is TBeeswarmCtrl) or (FChart is TViolinCtrl) or (FChart is TRidgelineCtrl) or
     (FChart is TPolarCtrl) or (FChart is THistogramCtrl) or (FChart is TDensityCtrl) or
     (FChart is TBubbleCtrl) or (FChart is TBoxPlotCtrl) or (FChart is TScatterCtrl) or (FChart is TBlandAltmanCtrl) or
     (FChart is TTernaryCtrl) or (FChart is TSmithCtrl) or
     (FChart is THexbinCtrl) or (FChart is TContourCtrl) then
    Exit(dlGroups);
  Result := dlRecords;
end;

{ ---- series : creation et ajout de valeurs selon le composant ---- }

function TChartFeed.NewSeries(const ACaption: string; AColor: TColor): TChartItem;
begin
  if FChart is TSpiderCtrl then Result := TSpiderCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TBumpCtrl then Result := TBumpCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is THeatmapCtrl then Result := THeatmapCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is THorizonCtrl then Result := THorizonCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TStreamGraphCtrl then Result := TStreamGraphCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TParallelCoordsCtrl then Result := TParallelCoordsCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TSplomCtrl then Result := TSplomCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TWindRoseCtrl then Result := TWindRoseCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TSpectrogramCtrl then Result := TSpectrogramCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TBeeswarmCtrl then Result := TBeeswarmCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TViolinCtrl then Result := TViolinCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TRidgelineCtrl then Result := TRidgelineCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TPolarCtrl then Result := TPolarCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is THistogramCtrl then Result := THistogramCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TDensityCtrl then Result := TDensityCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TBubbleCtrl then Result := TBubbleCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TTernaryCtrl then Result := TTernaryCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TSmithCtrl then Result := TSmithCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TBoxPlotCtrl then Result := TBoxPlotCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TScatterCtrl then Result := TScatterCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TBlandAltmanCtrl then Result := TBlandAltmanCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is THexbinCtrl then Result := THexbinCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TContourCtrl then Result := TContourCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TMarimekkoCtrl then Result := TMarimekkoCtrl(FChart).AddItem(ACaption, AColor)
  else if FChart is TSeriesChart then Result := TSeriesChart(FChart).AddItem(ACaption, AColor)
  else
    raise Exception.Create('Dergen.Chart.Data : ce composant ne supporte pas ce layout');
end;

procedure TChartFeed.SeriesAdd(AItem: TChartItem; const AValue: Double);
begin
  if AItem is TSpiderSeries then TSpiderSeries(AItem).AddData(AValue)
  else if AItem is TBumpSeries then TBumpSeries(AItem).AddData(AValue)
  else if AItem is THeatmapRow then THeatmapRow(AItem).AddData(AValue)
  else if AItem is THorizonSeries then THorizonSeries(AItem).AddData(AValue)
  else if AItem is TStreamSeries then TStreamSeries(AItem).AddData(AValue)
  else if AItem is TParallelItem then TParallelItem(AItem).AddData(AValue)
  else if AItem is TWindRoseSeries then TWindRoseSeries(AItem).AddData(AValue)
  else if AItem is TSpectrumFrame then TSpectrumFrame(AItem).AddData(AValue)
  else if AItem is TBeeswarmGroup then TBeeswarmGroup(AItem).AddData(AValue)
  else if AItem is TDistributionGroup then TDistributionGroup(AItem).AddData(AValue)
  else if AItem is TValueSeries then TValueSeries(AItem).AddData(AValue);
end;

procedure TChartFeed.SetStepLabels(ALabels: TStrings);
begin
  if FChart is TSpiderCtrl then TSpiderCtrl(FChart).Axes := ALabels
  else if FChart is TBumpCtrl then TBumpCtrl(FChart).Steps := ALabels
  else if FChart is THeatmapCtrl then THeatmapCtrl(FChart).Columns := ALabels
  else if FChart is THorizonCtrl then THorizonCtrl(FChart).Steps := ALabels
  else if FChart is TStreamGraphCtrl then TStreamGraphCtrl(FChart).StepLabels := ALabels
  else if FChart is TMarimekkoCtrl then TMarimekkoCtrl(FChart).StepLabels := ALabels
  else if FChart is TSeriesChart then TSeriesChart(FChart).StepLabels := ALabels;
end;

{ ---- layouts ---- }

procedure TChartFeed.FeedRecords;
var
  FCap, FCol: Integer;
  V: TArray<Integer>;
  Cap: string;
  Col: TColor;
  N: Integer;
begin
  FCap := FieldOf(FCaptionField, False);
  FCol := FieldOf(FColorField, False);
  if (FChart is TCandlestickCtrl) then N := 4
  else if (FChart is TBulletCtrl) or (FChart is TDumbbellCtrl) or (FChart is TRadarCtrl) or
          (FChart is TVoronoiCtrl) or (FChart is TGanttCtrl) then N := 2
  else N := 1;
  V := ValueFieldList(N);
  FSrc.First;
  while not FSrc.Eof do
  begin
    Cap := Txt(FCap);
    Col := ColorOf(FCol);
    if FChart is TLollipopCtrl then TLollipopCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TWaterfallCtrl then TWaterfallCtrl(FChart).AddItem(Num(V[0]), wkDelta, Cap, Col)
    else if FChart is TGaugeCtrl then TGaugeCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TPieCtrl then TPieCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TFunnelCtrl then TFunnelCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TVennCtrl then TVennCtrl(FChart).AddRegion(Cap, Num(V[0]))
    else if FChart is TChoroplethCtrl then TChoroplethCtrl(FChart).AddRegion(Cap, Num(V[0]))
    else if FChart is TBulletCtrl then TBulletCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Cap, Col)
    else if FChart is TDumbbellCtrl then TDumbbellCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Cap, Col)
    else if FChart is TCandlestickCtrl then
      TCandlestickCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Num(V[2]), Num(V[3]), Cap, Col)
    else if FChart is TRadarCtrl then TRadarCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Cap, Col)
    else if FChart is TVoronoiCtrl then TVoronoiCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Cap, Col)
    else if FChart is TGanttCtrl then TGanttCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Cap, Col)
    else if FChart is TParetoCtrl then TParetoCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TWaffleCtrl then TWaffleCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TWordCloudCtrl then TWordCloudCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TRadialBarCtrl then TRadialBarCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TRenkoCtrl then TRenkoCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TUpSetCtrl then TUpSetCtrl(FChart).AddItem(Num(V[0]), Cap, Col)
    else if FChart is TTimelineCtrl then
    begin
      { V[0] = debut ; V[1] = fin facultative (evenement ponctuel si absente) }
      if Length(V) > 1 then
        TTimelineCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Cap, Col)
      else
        TTimelineCtrl(FChart).AddItem(Num(V[0]), 0, Cap, Col);
    end
    else if FChart is TCalendarHeatmapCtrl then
    begin
      { V[0] = date ; V[1] = valeur (1 par enregistrement si absente) }
      if Length(V) > 1 then
        TCalendarHeatmapCtrl(FChart).AddItem(Num(V[0]), Num(V[1]), Cap, Col)
      else
        TCalendarHeatmapCtrl(FChart).AddItem(Num(V[0]), 1, Cap, Col);
    end
    else
      raise Exception.Create('Dergen.Chart.Data : layout dlRecords non supporte par ce composant');
    FSrc.Next;
  end;
end;

procedure TChartFeed.FeedSeries;
var
  FCap, FCol, I: Integer;
  V: TArray<Integer>;
  Item: TChartItem;
  Labels: TStringList;
begin
  FCap := FieldOf(FCaptionField, False);
  FCol := FieldOf(FColorField, False);
  V := ValueFieldList(1);
  Labels := TStringList.Create;
  try
    for I := 0 to High(V) do
      Labels.Add(FSrc.FieldLabel(V[I]));
    if FChart is TParallelCoordsCtrl then
    begin
      if TParallelCoordsCtrl(FChart).Axes.Count = 0 then
        for I := 0 to High(V) do
          TParallelCoordsCtrl(FChart).AddAxis(Labels[I]);
    end
    else if FChart is TSplomCtrl then
    begin
      if TSplomCtrl(FChart).Axes.Count = 0 then
        for I := 0 to High(V) do
          TSplomCtrl(FChart).AddAxis(Labels[I]);
    end
    else
      SetStepLabels(Labels);
  finally
    Labels.Free;
  end;
  FSrc.First;
  while not FSrc.Eof do
  begin
    Item := NewSeries(Txt(FCap), ColorOf(FCol));
    for I := 0 to High(V) do
      SeriesAdd(Item, Num(V[I]));
    FSrc.Next;
  end;
end;

{ format long : (serie, etape, valeur) -> series pivotees }
procedure TChartFeed.FeedLong;
var
  FSer, FStep, FCol: Integer;
  V: TArray<Integer>;
  Names, Steps: TStringList;
  Cells: TObjectList<TDictionary<Integer, Double>>;
  S, K, I: Integer;
  Item: TChartItem;
  D: Double;
  Cols: TList<TColor>;
begin
  FSer := FieldOf(FSeriesField, True);
  FStep := FieldOf(FStepField, True);
  FCol := FieldOf(FColorField, False);
  V := ValueFieldList(1);
  Names := TStringList.Create;
  Steps := TStringList.Create;
  Cols := TList<TColor>.Create;
  Cells := TObjectList<TDictionary<Integer, Double>>.Create(True);
  try
    FSrc.First;
    while not FSrc.Eof do
    begin
      S := Names.IndexOf(FSrc.AsString(FSer));
      if S < 0 then
      begin
        S := Names.Add(FSrc.AsString(FSer));
        Cells.Add(TDictionary<Integer, Double>.Create);
        Cols.Add(ColorOf(FCol));
      end;
      K := Steps.IndexOf(FSrc.AsString(FStep));
      if K < 0 then K := Steps.Add(FSrc.AsString(FStep));
      Cells[S].AddOrSetValue(K, Num(V[0]));
      FSrc.Next;
    end;
    SetStepLabels(Steps);
    for S := 0 to Names.Count - 1 do
    begin
      Item := NewSeries(Names[S], Cols[S]);
      for I := 0 to Steps.Count - 1 do
        if Cells[S].TryGetValue(I, D) then SeriesAdd(Item, D) else SeriesAdd(Item, NaN);
    end;
  finally
    Cells.Free;
    Cols.Free;
    Steps.Free;
    Names.Free;
  end;
end;

procedure TChartFeed.FeedGroups;
var
  FCap, FCol, FKey: Integer;
  V: TArray<Integer>;
  Item: TChartItem;
  Cap: string;
begin
  FCap := FieldOf(FCaptionField, False);
  FCol := FieldOf(FColorField, False);
  FKey := FieldOf(FKeyField, False);
  if FChart is TPolarCtrl then V := ValueFieldList(2)
  else if (FChart is TBubbleCtrl) or (FChart is TTernaryCtrl) then V := ValueFieldList(3)
  else if (FChart is TScatterCtrl) or (FChart is THexbinCtrl) or (FChart is TContourCtrl) or (FChart is TBlandAltmanCtrl) or
          (FChart is TSmithCtrl) then
    V := ValueFieldList(2)
  else V := ValueFieldList(1);
  FSrc.First;
  while not FSrc.Eof do
  begin
    Cap := Txt(FCap);
    Item := FChart.FindItem(Cap);
    if Item = nil then Item := NewSeries(Cap, ColorOf(FCol));
    if Item is TPolarSeries then
      TPolarSeries(Item).AddData(Num(V[0]), Num(V[1]))
    else if Item is TBubbleSeries then
      TBubbleSeries(Item).AddPoint(Num(V[0]), Num(V[1]), Num(V[2]), Txt(FKey))
    else if Item is TScatterSeries then
      TScatterSeries(Item).AddPoint(Num(V[0]), Num(V[1]), Txt(FKey))
    else
      SeriesAdd(Item, Num(V[0]));
    FSrc.Next;
  end;
end;

procedure TChartFeed.FeedTree;
var
  Rows: TList<TTreeRow>;
  R: TTreeRow;
  FKey, FPar, FCap, FCol: Integer;
  V: TArray<Integer>;
  Map: TDictionary<string, Integer>;
  I, Added, P: Integer;
  Tree: TTreeChart;
  Known: TStringList;
begin
  Tree := TTreeChart(FChart);
  FKey := FieldOf(FKeyField, True);
  FPar := FieldOf(FParentField, True);
  FCap := FieldOf(FCaptionField, False);
  FCol := FieldOf(FColorField, False);
  V := ValueFieldList(0);
  Rows := TList<TTreeRow>.Create;
  Map := TDictionary<string, Integer>.Create;
  Known := TStringList.Create;
  try
    FSrc.First;
    while not FSrc.Eof do
    begin
      R.Key := FSrc.AsString(FKey);
      if FSrc.IsNull(FPar) then R.Parent := '' else R.Parent := FSrc.AsString(FPar);
      if FCap >= 0 then R.Caption := FSrc.AsString(FCap) else R.Caption := R.Key;
      if Length(V) > 0 then R.Value := Num(V[0]) else R.Value := 1;
      if IsNaN(R.Value) then R.Value := 0;
      R.Color := ColorOf(FCol);
      R.Done := False;
      Rows.Add(R);
      Known.Add(R.Key);
      FSrc.Next;
    end;
    repeat
      Added := 0;
      for I := 0 to Rows.Count - 1 do
      begin
        R := Rows[I];
        if R.Done then Continue;
        if (R.Parent = '') or (Known.IndexOf(R.Parent) < 0) then P := -1
        else if not Map.TryGetValue(R.Parent, P) then Continue;
        Map.AddOrSetValue(R.Key, Tree.AddItem(P, R.Value, R.Caption, R.Color).Index);
        R.Done := True;
        Rows[I] := R;
        Inc(Added);
      end;
    until Added = 0;
    { cycles : le reste est rattache a la racine }
    for I := 0 to Rows.Count - 1 do
      if not Rows[I].Done then
        Tree.AddItem(-1, Rows[I].Value, Rows[I].Caption, Rows[I].Color);
  finally
    Known.Free;
    Map.Free;
    Rows.Free;
  end;
end;

procedure TChartFeed.FeedLinks;
var
  ColSrc, ColDst: Integer;
  V: TArray<Integer>;
  Names: TStringList;
  Edges: TList<TLinkEdge>;
  Stage: TArray<Integer>;
  E: TLinkEdge;
  I, Pass: Integer;
  Changed: Boolean;
  Graph: TGraphChart;
  Idx, OutN, InN: TArray<Integer>;

  function NodeId(const AName: string): Integer;
  begin
    Result := Names.IndexOf(AName);
    if Result < 0 then Result := Names.Add(AName);
  end;

  function Make(const ACaption: string; AStage: Integer): Integer;
  begin
    if FChart is TAlluvialCtrl then Result := TAlluvialCtrl(FChart).AddItem(AStage, ACaption).Index
    else if FChart is TNetworkCtrl then Result := TNetworkCtrl(FChart).AddItem(1, ACaption).Index
    else if FChart is TChordCtrl then Result := TChordCtrl(FChart).AddItem(ACaption).Index
    else if FChart is TArcDiagramCtrl then Result := TArcDiagramCtrl(FChart).AddItem(ACaption).Index
    else if FChart is TSankeyCtrl then Result := TSankeyCtrl(FChart).AddItem(ACaption).Index
    else if FChart is TFlowchartCtrl then Result := TFlowchartCtrl(FChart).AddItem(fkProcess, ACaption).Index
    else if FChart is TSequenceCtrl then Result := TSequenceCtrl(FChart).AddItem(ACaption).Index
    else raise Exception.Create('Dergen.Chart.Data : layout dlLinks non supporte par ce composant');
  end;

begin
  Graph := TGraphChart(FChart);
  ColSrc := FieldOf(FCaptionField, True);
  ColDst := FieldOf(FTargetField, True);
  V := ValueFieldList(0);
  Names := TStringList.Create;
  Edges := TList<TLinkEdge>.Create;
  try
    FSrc.First;
    while not FSrc.Eof do
    begin
      E.A := NodeId(FSrc.AsString(ColSrc));
      E.B := NodeId(FSrc.AsString(ColDst));
      if Length(V) > 0 then E.W := Num(V[0]) else E.W := 1;
      if IsNaN(E.W) then E.W := 0;
      Edges.Add(E);
      FSrc.Next;
    end;
    SetLength(Stage, Names.Count);
    { etape = plus long chemin depuis une source (relaxation bornee : cycles toleres) }
    Pass := 0;
    while Pass < Names.Count do
    begin
      Inc(Pass);
      Changed := False;
      for I := 0 to Edges.Count - 1 do
        if (Edges[I].A <> Edges[I].B) and (Stage[Edges[I].B] < Stage[Edges[I].A] + 1) and
           (Stage[Edges[I].A] + 1 < Names.Count) then
        begin
          Stage[Edges[I].B] := Stage[Edges[I].A] + 1;
          Changed := True;
        end;
      if not Changed then Break;
    end;
    SetLength(Idx, Names.Count);
    for I := 0 to Names.Count - 1 do
      Idx[I] := Make(Names[I], Stage[I]);
    for I := 0 to Edges.Count - 1 do
      Graph.AddLink(Idx[Edges[I].A], Idx[Edges[I].B], Edges[I].W);
    { diagramme de processus : types d'etape deduits de la structure du graphe }
    if FChart is TFlowchartCtrl then
    begin
      SetLength(OutN, Names.Count);
      SetLength(InN, Names.Count);
      for I := 0 to Names.Count - 1 do
      begin
        OutN[I] := 0;
        InN[I] := 0;
      end;
      for I := 0 to Edges.Count - 1 do
      begin
        Inc(OutN[Edges[I].A]);
        Inc(InN[Edges[I].B]);
      end;
      for I := 0 to Names.Count - 1 do
        if (OutN[I] = 0) or (InN[I] = 0) then
          TFlowchartCtrl(FChart).Items[Idx[I]].Kind := fkTerminator
        else if OutN[I] > 1 then
          TFlowchartCtrl(FChart).Items[Idx[I]].Kind := fkDecision;
    end;
  finally
    Edges.Free;
    Names.Free;
  end;
end;

procedure TChartFeed.FeedPert;
var
  ColSrc, ColDst, I, A, B: Integer;
  V: TArray<Integer>;
  Names: TStringList;
  Durs: TList<Double>;
  Edges: TList<TLinkEdge>;
  Idx: TArray<Integer>;
  Src: string;
  D: Double;
  E: TLinkEdge;

  function NodeId(const AName: string): Integer;
  begin
    Result := Names.IndexOf(AName);
    if Result < 0 then
    begin
      Result := Names.Add(AName);
      Durs.Add(0);
    end;
  end;

begin
  ColSrc := FieldOf(FCaptionField, False);
  ColDst := FieldOf(FTargetField, True);
  V := ValueFieldList(0);
  Names := TStringList.Create;
  Durs := TList<Double>.Create;
  Edges := TList<TLinkEdge>.Create;
  try
    FSrc.First;
    while not FSrc.Eof do
    begin
      B := NodeId(FSrc.AsString(ColDst));
      if Length(V) > 0 then D := Num(V[0]) else D := 1;
      if IsNaN(D) then D := 0;
      Durs[B] := D;
      if ColSrc >= 0 then Src := Trim(FSrc.AsString(ColSrc)) else Src := '';
      if Src <> '' then
      begin
        A := NodeId(Src);
        E.A := A;
        E.B := B;
        E.W := 1;
        Edges.Add(E);
      end;
      FSrc.Next;
    end;
    SetLength(Idx, Names.Count);
    for I := 0 to Names.Count - 1 do
      Idx[I] := TPertCtrl(FChart).AddItem(Names[I], Durs[I]).Index;
    for I := 0 to Edges.Count - 1 do
      TPertCtrl(FChart).AddLink(Idx[Edges[I].A], Idx[Edges[I].B]);
  finally
    Edges.Free;
    Durs.Free;
    Names.Free;
  end;
end;

procedure TChartFeed.Refresh;
begin
  if FBusy then Exit;
  if FChart = nil then raise Exception.Create('Dergen.Chart.Data : Chart non renseigne');
  FBusy := True;
  FSrc := OpenSource;
  try
    FChart.BeginUpdate;
    try
      if FClearBefore then FChart.ClearItems;
      case ResolveLayout of
        dlAuto: ;  { deja resolu par ResolveLayout }
        dlRecords: FeedRecords;
        dlSeries: FeedSeries;
        dlLong: FeedLong;
        dlGroups: FeedGroups;
        dlTree: FeedTree;
        dlLinks:
          if FChart is TPertCtrl then FeedPert else FeedLinks;
      end;
    finally
      FChart.EndUpdate;
    end;
  finally
    CloseSource(FSrc);
    FSrc := nil;
    FBusy := False;
  end;
  if Assigned(FOnAfterFeed) then FOnAfterFeed(Self);
end;

{ ======================= TDataSet ======================= }

constructor TChartFeedLink.Create(AOwner: TChartDataFeed);
begin
  inherited Create;
  FOwner := AOwner;
  VisualControl := True;
end;

procedure TChartFeedLink.ActiveChanged;
begin
  if FOwner.FAutoRefresh and Active then FOwner.Refresh;
end;

procedure TChartFeedLink.DataSetChanged;
begin
  if FOwner.FAutoRefresh and Active then FOwner.Refresh;
end;

constructor TChartDataFeed.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSource := TDataSource.Create(Self);
  FLink := TChartFeedLink.Create(Self);
  FLink.DataSource := FSource;
end;

destructor TChartDataFeed.Destroy;
begin
  FLink.DataSource := nil;
  FLink.Free;
  inherited Destroy;
end;

function TChartDataFeed.GetDataSet: TDataSet;
begin
  Result := FSource.DataSet;
end;

procedure TChartDataFeed.SetDataSet(AValue: TDataSet);
begin
  FSource.DataSet := AValue;
  if AValue <> nil then AValue.FreeNotification(Self);
end;

procedure TChartDataFeed.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);
  if (AOperation = opRemove) and (FSource <> nil) and (AComponent = FSource.DataSet) then
    FSource.DataSet := nil;
end;

function TChartDataFeed.OpenSource: TChartRowSource;
begin
  if (DataSet = nil) or not DataSet.Active then
    raise Exception.Create('Dergen.Chart.Data : jeu de donnees non ouvert');
  DataSet.DisableControls;
  Result := TDataSetRowSource.Create(DataSet);
end;

procedure TChartDataFeed.CloseSource(ASource: TChartRowSource);
begin
  if DataSet <> nil then
  begin
    DataSet.First;
    DataSet.EnableControls;
  end;
  ASource.Free;
end;

{ ======================= CSV ======================= }

function ReadFileBytes(const AFileName: string): TBytes;
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then FS.ReadBuffer(Result[0], FS.Size);
  finally
    FS.Free;
  end;
end;


function ChartHttpGet(const AUrl: string; AHeaders: TStrings): TBytes;
var
  Client: THTTPClient;
  Resp: IHTTPResponse;
  MS: TBytesStream;
  I: Integer;
begin
  Client := THTTPClient.Create;
  MS := TBytesStream.Create;
  try
    if AHeaders <> nil then
      for I := 0 to AHeaders.Count - 1 do
        if AHeaders.Names[I] <> '' then
          Client.CustomHeaders[AHeaders.Names[I]] := AHeaders.ValueFromIndex[I];
    Resp := Client.Get(AUrl, MS);
    if Resp.StatusCode >= 400 then
      raise Exception.CreateFmt('Dergen.Chart.Data : HTTP %d %s (%s)',
        [Resp.StatusCode, Resp.StatusText, AUrl]);
    Result := Copy(MS.Bytes, 0, MS.Size);
  finally
    MS.Free;
    Client.Free;
  end;
end;

constructor TChartCsvFeed.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTable := TCsvTable.Create;
  FHeaders := TStringList.Create;
  FHasHeader := True;
end;

destructor TChartCsvFeed.Destroy;
begin
  FHeaders.Free;
  FTable.Free;
  inherited Destroy;
end;

function TChartCsvFeed.OpenSource: TChartRowSource;
begin
  if FTable.FieldCount = 0 then
    raise Exception.Create('Dergen.Chart.Data : aucun CSV charge');
  FTable.First;
  Result := FTable;
end;

procedure TChartCsvFeed.CloseSource(ASource: TChartRowSource);
begin
  { la table reste chargee : on se contente de revenir au debut }
  if Assigned(ASource) then ASource.First;
end;

function TChartCsvFeed.RowCount: Integer;
begin
  Result := FTable.RowCount;
end;

procedure TChartCsvFeed.LoadFromText(const AText: string);
var
  D: Char;
begin
  if FDelimiter = '' then D := #0
  else if SameText(FDelimiter, '\t') then D := #9
  else D := FDelimiter[1];
  FTable.Parse(AText, D, FHasHeader);
  if FChart <> nil then Refresh;
end;

procedure TChartCsvFeed.LoadFromStrings(AStrings: TStrings);
begin
  LoadFromText(AStrings.Text);
end;

procedure TChartCsvFeed.SetHeaders(AValue: TStrings);
begin
  FHeaders.Assign(AValue);
end;

procedure TChartCsvFeed.LoadFromFile(const AFileName: string);
begin
  FFileName := AFileName;
  LoadFromBytes(ReadFileBytes(AFileName));
end;

procedure TChartCsvFeed.LoadFromURL(const AURL: string);
begin
  FURL := AURL;
  LoadFromBytes(ChartHttpGet(AURL, FHeaders));
end;

procedure TChartCsvFeed.LoadFromBytes(const ABytes: TBytes);
var
  Bytes: TBytes;
  Enc: TEncoding;
  Offset: Integer;
  Utf8Ok: Boolean;
begin
  Bytes := ABytes;
  Enc := nil;
  Offset := TEncoding.GetBufferEncoding(Bytes, Enc, TEncoding.Default);
  if Offset = 0 then
    case FEncoding of
      ceUTF8: Enc := TEncoding.UTF8;
      ceANSI: Enc := TEncoding.ANSI;
    else
      Utf8Ok := (Length(Bytes) = 0) or
        (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, @Bytes[0], Length(Bytes), nil, 0) > 0);
      if Utf8Ok then Enc := TEncoding.UTF8 else Enc := TEncoding.ANSI;
    end;
  LoadFromText(Enc.GetString(Bytes, Offset, Length(Bytes) - Offset));
end;

procedure TChartCsvFeed.Execute;
begin
  if FURL <> '' then LoadFromURL(FURL)
  else if FFileName <> '' then LoadFromFile(FFileName)
  else raise Exception.Create('Dergen.Chart.Data : FileName ou URL non renseigne');
end;

end.
