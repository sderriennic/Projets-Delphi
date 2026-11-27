{******************************************************************************
 * Dergen.Chart.Data.Docs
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
unit Dergen.Chart.Data.Docs;

{ Alimentation des diagrammes depuis du JSON ou du XML (Delphi 10.2, RTL seule : System.JSON,
  analyseur XML integre, aucune bibliotheque externe).
  TChartJsonFeed et TChartXmlFeed derivent de TChartFeed : memes champs de mapping, memes layouts,
  memes composants que TChartCsvFeed / TChartDataFeed. Le document est mis a plat en table
  (une ligne par enregistrement), puis traite comme un CSV (types nombre / date / texte detectes).

  Proprietes communes : FileName ou URL (http/https, en-tetes dans Headers), RecordsPath (chemin des
  enregistrements, segments separes par '.' ou '/')
  Methodes : LoadFromFile, LoadFromURL, LoadFromText, LoadFromStrings, Execute, RowCount

  JSON
    - tableau d'objets : un enregistrement par objet ; objet racine : premier tableau trouve
      (ou RecordsPath = 'data.items') ; les objets imbriques sont mis a plat : colonne 'adresse.ville'
    - ChildrenField = 'enfants' : arbre imbrique -> colonnes '_id' et '_parent' ajoutees
      (Layout dlTree, KeyField '_id', ParentField '_parent')
  XML
    - un enregistrement par element : attributs et sous-elements simples deviennent des colonnes
      (colonne '_tag' = nom de l'element, '_text' = texte d'un element sans sous-element)
    - RecordsPath = 'ventes/vente' (ou 'vente') ; vide : les elements enfants de la racine
    - Nested = True : arbre ; chaque element avec attributs ou sous-elements devient une ligne,
      colonnes '_id' et '_parent' ajoutees (Layout dlTree, KeyField '_id', ParentField '_parent') }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.IOUtils, System.JSON,
  Dergen.Chart.Data;

type
  TDocFeed = class(TChartFeed)
  private
    FTable: TCsvTable;
    FFileName, FRecordsPath, FURL: string;
    FHeaders: TStrings;
    procedure SetHeaders(AValue: TStrings);
  protected
    function OpenSource: TChartRowSource; override;
    procedure CloseSource(ASource: TChartRowSource); override;
    { remplit ATable depuis le texte du document }
    procedure BuildTable(const AText: string; ATable: TCsvTable); virtual; abstract;
    function DefaultEncoding(const ABytes: TBytes): TEncoding; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure LoadFromFile(const AFileName: string);
    procedure LoadFromURL(const AURL: string);
    procedure LoadFromBytes(const ABytes: TBytes);
    procedure LoadFromStrings(AStrings: TStrings);
    procedure LoadFromText(const AText: string);
    procedure Execute; override;
    function RowCount: Integer;
  published
    property FileName: string read FFileName write FFileName;
    property RecordsPath: string read FRecordsPath write FRecordsPath;
    { URL renseignee : telechargement (http/https), sinon FileName }
    property URL: string read FURL write FURL;
    { en-tetes HTTP, une ligne Nom=Valeur par en-tete }
    property Headers: TStrings read FHeaders write SetHeaders;
  end;

  TChartJsonFeed = class(TDocFeed)
  private
    FChildrenField: string;
  protected
    procedure BuildTable(const AText: string; ATable: TCsvTable); override;
  published
    property ChildrenField: string read FChildrenField write FChildrenField;
  end;

  TChartXmlFeed = class(TDocFeed)
  private
    FNested: Boolean;
  protected
    procedure BuildTable(const AText: string; ATable: TCsvTable); override;
    function DefaultEncoding(const ABytes: TBytes): TEncoding; override;
  published
    property Nested: Boolean read FNested write FNested default False;
  end;

implementation

{ ======================= table a plat ======================= }

type
  TDocRows = class
  private
    FCols: TStringList;
    FRows: TObjectList<TDictionary<string, string>>;
    FCur: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure NewRow;
    procedure SetCell(const AName, AValue: string);
    procedure ToTable(ATable: TCsvTable);
  end;

constructor TDocRows.Create;
begin
  inherited Create;
  FCols := TStringList.Create;
  FCols.CaseSensitive := False;
  FRows := TObjectList<TDictionary<string, string>>.Create(True);
end;

destructor TDocRows.Destroy;
begin
  FRows.Free;
  FCols.Free;
  inherited Destroy;
end;

procedure TDocRows.NewRow;
begin
  FCur := TDictionary<string, string>.Create;
  FRows.Add(FCur);
end;

procedure TDocRows.SetCell(const AName, AValue: string);
var
  I: Integer;
begin
  if FCur = nil then NewRow;
  I := FCols.IndexOf(AName);
  if I < 0 then I := FCols.Add(AName);
  FCur.AddOrSetValue(FCols[I], AValue);
end;

procedure TDocRows.ToTable(ATable: TCsvTable);
var
  Names: TArray<string>;
  List: TList<TArray<string>>;
  R, C: Integer;
  Row: TArray<string>;
  S: string;
begin
  SetLength(Names, FCols.Count);
  for C := 0 to FCols.Count - 1 do
    Names[C] := FCols[C];
  List := TList<TArray<string>>.Create;
  try
    for R := 0 to FRows.Count - 1 do
    begin
      SetLength(Row, FCols.Count);
      for C := 0 to FCols.Count - 1 do
        if FRows[R].TryGetValue(FCols[C], S) then Row[C] := S else Row[C] := '';
      List.Add(Row);
    end;
    ATable.LoadRows(Names, List);
  finally
    List.Free;
  end;
end;

function PathSegments(const APath: string): TArray<string>;
var
  Parts: TArray<string>;
  I, N: Integer;
begin
  Parts := Trim(APath).Split(['.', '/']);
  SetLength(Result, Length(Parts));
  N := 0;
  for I := 0 to High(Parts) do
    if Trim(Parts[I]) <> '' then
    begin
      Result[N] := Trim(Parts[I]);
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ ======================= JSON ======================= }

function JsonScalar(AValue: TJSONValue): string;
begin
  if (AValue = nil) or (AValue is TJSONNull) then
    Result := ''
  else if AValue is TJSONString then
    Result := TJSONString(AValue).Value
  else if AValue is TJSONBool then
  begin
    if TJSONBool(AValue).AsBoolean then Result := 'true' else Result := 'false';
  end
  else
    Result := AValue.ToString;
end;

{ tableau de valeurs simples : elements separes par " ; " }
function JsonArrayText(AA: TJSONArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to AA.Count - 1 do
    if not ((AA.Items[I] is TJSONObject) or (AA.Items[I] is TJSONArray)) then
    begin
      if Result <> '' then Result := Result + ' ; ';
      Result := Result + JsonScalar(AA.Items[I]);
    end;
end;

procedure JsonFlatten(AObj: TJSONObject; const APrefix, AChildren: string; ARows: TDocRows);
var
  I: Integer;
  V: TJSONValue;
  Key: string;
begin
  for I := 0 to AObj.Count - 1 do
  begin
    Key := AObj.Pairs[I].JsonString.Value;
    V := AObj.Pairs[I].JsonValue;
    if (AChildren <> '') and SameText(Key, AChildren) and (V is TJSONArray) then Continue;
    if V is TJSONObject then
      JsonFlatten(TJSONObject(V), APrefix + Key + '.', AChildren, ARows)
    else if V is TJSONArray then
      ARows.SetCell(APrefix + Key, JsonArrayText(TJSONArray(V)))
    else
      ARows.SetCell(APrefix + Key, JsonScalar(V));
  end;
end;

procedure JsonAddRecord(AValue: TJSONValue; const AChildren: string; AParent: Integer;
  var ANext: Integer; ARows: TDocRows);
var
  Id, K: Integer;
  Ch: TJSONValue;
begin
  ARows.NewRow;
  Id := ANext;
  Inc(ANext);
  if AChildren <> '' then
  begin
    ARows.SetCell('_id', IntToStr(Id));
    if AParent >= 0 then ARows.SetCell('_parent', IntToStr(AParent))
    else ARows.SetCell('_parent', '');
  end;
  if AValue is TJSONObject then
    JsonFlatten(TJSONObject(AValue), '', AChildren, ARows)
  else
    ARows.SetCell('value', JsonScalar(AValue));
  if (AChildren <> '') and (AValue is TJSONObject) then
  begin
    Ch := TJSONObject(AValue).GetValue(AChildren);
    if Ch is TJSONArray then
      for K := 0 to TJSONArray(Ch).Count - 1 do
        JsonAddRecord(TJSONArray(Ch).Items[K], AChildren, Id, ANext, ARows);
  end;
end;

procedure TChartJsonFeed.BuildTable(const AText: string; ATable: TCsvTable);
var
  Root, Cur: TJSONValue;
  Seg: TArray<string>;
  Rows: TDocRows;
  Txt: string;
  I, Next: Integer;
begin
  Txt := AText;
  if (Txt <> '') and (Txt[1] = #$FEFF) then Delete(Txt, 1, 1);
  Root := TJSONObject.ParseJSONValue(Txt);
  if Root = nil then raise Exception.Create('Dergen.Chart.Data.Docs : JSON invalide');
  Rows := TDocRows.Create;
  try
    Cur := Root;
    Seg := PathSegments(RecordsPath);
    for I := 0 to High(Seg) do
    begin
      if Cur is TJSONObject then Cur := TJSONObject(Cur).GetValue(Seg[I]) else Cur := nil;
      if Cur = nil then
        raise Exception.Create('Dergen.Chart.Data.Docs : chemin JSON introuvable : ' + RecordsPath);
    end;
    { objet sans chemin : premier tableau qu'il contient (sauf arbre : l'objet est la racine) }
    if (Length(Seg) = 0) and (FChildrenField = '') and (Cur is TJSONObject) then
      for I := 0 to TJSONObject(Cur).Count - 1 do
        if TJSONObject(Cur).Pairs[I].JsonValue is TJSONArray then
        begin
          Cur := TJSONObject(Cur).Pairs[I].JsonValue;
          Break;
        end;
    Next := 0;
    if Cur is TJSONArray then
    begin
      for I := 0 to TJSONArray(Cur).Count - 1 do
        JsonAddRecord(TJSONArray(Cur).Items[I], FChildrenField, -1, Next, Rows);
    end
    else
      JsonAddRecord(Cur, FChildrenField, -1, Next, Rows);
    Rows.ToTable(ATable);
  finally
    Rows.Free;
    Root.Free;
  end;
end;

{ ======================= XML : analyseur minimal ======================= }

type
  TXmlNode = class
  public
    Name, Text: string;
    Attrs: TStringList;       // Nom=Valeur
    Kids: TObjectList<TXmlNode>;
    constructor Create(const AName: string);
    destructor Destroy; override;
  end;

  TXmlReader = class
  private
    FS: string;
    FPos: Integer;
    procedure SkipWs;
    function ReadName: string;
    function Decode(const AText: string): string;
    procedure SkipPast(const AMarker: string);
    procedure ReadContent(ANode: TXmlNode);
    function ReadElement: TXmlNode;
  public
    constructor Create(const AText: string);
    function ReadDocument: TXmlNode;
  end;

constructor TXmlNode.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
  Attrs := TStringList.Create;
  Kids := TObjectList<TXmlNode>.Create(True);
end;

destructor TXmlNode.Destroy;
begin
  Kids.Free;
  Attrs.Free;
  inherited Destroy;
end;

constructor TXmlReader.Create(const AText: string);
begin
  inherited Create;
  FS := AText;
  FPos := 1;
end;

procedure TXmlReader.SkipWs;
begin
  while (FPos <= Length(FS)) and (FS[FPos] <= ' ') do
    Inc(FPos);
end;

function TXmlReader.ReadName: string;
var
  Start: Integer;
begin
  Start := FPos;
  while (FPos <= Length(FS)) and not CharInSet(FS[FPos], [#0..' ', '=', '/', '>', '<', '"', '''']) do
    Inc(FPos);
  Result := Copy(FS, Start, FPos - Start);
end;

{ avance apres la prochaine occurrence de AMarker }
procedure TXmlReader.SkipPast(const AMarker: string);
var
  P: Integer;
begin
  P := Pos(AMarker, Copy(FS, FPos, MaxInt));
  if P = 0 then FPos := Length(FS) + 1 else FPos := FPos + P - 1 + Length(AMarker);
end;

function TXmlReader.Decode(const AText: string): string;
var
  I, J, Code: Integer;
  Ent: string;
begin
  if Pos('&', AText) = 0 then Exit(AText);
  Result := '';
  I := 1;
  while I <= Length(AText) do
  begin
    if AText[I] = '&' then
    begin
      J := I + 1;
      while (J <= Length(AText)) and (AText[J] <> ';') and (J - I < 12) do
        Inc(J);
      if (J <= Length(AText)) and (AText[J] = ';') then
      begin
        Ent := Copy(AText, I + 1, J - I - 1);
        if Ent = 'lt' then Result := Result + '<'
        else if Ent = 'gt' then Result := Result + '>'
        else if Ent = 'amp' then Result := Result + '&'
        else if Ent = 'quot' then Result := Result + '"'
        else if Ent = 'apos' then Result := Result + ''''
        else if (Length(Ent) > 1) and (Ent[1] = '#') then
        begin
          if CharInSet(Ent[2], ['x', 'X']) then Code := StrToIntDef('$' + Copy(Ent, 3, MaxInt), 63)
          else Code := StrToIntDef(Copy(Ent, 2, MaxInt), 63);
          Result := Result + Char(Code);
        end
        else
          Result := Result + '&' + Ent + ';';
        I := J + 1;
        Continue;
      end;
    end;
    Result := Result + AText[I];
    Inc(I);
  end;
end;

procedure TXmlReader.ReadContent(ANode: TXmlNode);
var
  Start: Integer;
begin
  while FPos <= Length(FS) do
  begin
    if FS[FPos] <> '<' then
    begin
      Start := FPos;
      while (FPos <= Length(FS)) and (FS[FPos] <> '<') do
        Inc(FPos);
      ANode.Text := ANode.Text + Decode(Copy(FS, Start, FPos - Start));
    end
    else if Copy(FS, FPos, 2) = '</' then
    begin
      SkipPast('>');
      Exit;
    end
    else if Copy(FS, FPos, 4) = '<!--' then
      SkipPast('-->')
    else if Copy(FS, FPos, 9) = '<![CDATA[' then
    begin
      Inc(FPos, 9);
      Start := FPos;
      SkipPast(']]>');
      ANode.Text := ANode.Text + Copy(FS, Start, FPos - 3 - Start);
    end
    else if Copy(FS, FPos, 2) = '<?' then
      SkipPast('?>')
    else if Copy(FS, FPos, 2) = '<!' then
      SkipPast('>')
    else
      ANode.Kids.Add(ReadElement);
  end;
end;

function TXmlReader.ReadElement: TXmlNode;
var
  AName, Val: string;
  Q: Char;
  Start: Integer;
begin
  Inc(FPos);                       // '<'
  Result := TXmlNode.Create(ReadName);
  try
    while FPos <= Length(FS) do
    begin
      SkipWs;
      if FPos > Length(FS) then Break;
      if Copy(FS, FPos, 2) = '/>' then
      begin
        Inc(FPos, 2);
        Exit;
      end;
      if FS[FPos] = '>' then
      begin
        Inc(FPos);
        ReadContent(Result);
        Exit;
      end;
      AName := ReadName;
      SkipWs;
      Val := '';
      if (FPos <= Length(FS)) and (FS[FPos] = '=') then
      begin
        Inc(FPos);
        SkipWs;
        if (FPos <= Length(FS)) and CharInSet(FS[FPos], ['"', '''']) then
        begin
          Q := FS[FPos];
          Inc(FPos);
          Start := FPos;
          while (FPos <= Length(FS)) and (FS[FPos] <> Q) do
            Inc(FPos);
          Val := Decode(Copy(FS, Start, FPos - Start));
          Inc(FPos);
        end;
      end;
      if AName = '' then
        raise Exception.Create('Dergen.Chart.Data.Docs : XML invalide (attribut)');
      Result.Attrs.Add(AName + '=' + Val);
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ saute le prologue (<?xml?>, commentaires, DOCTYPE) puis lit l'element racine }
function TXmlReader.ReadDocument: TXmlNode;
begin
  Result := nil;
  while FPos <= Length(FS) do
  begin
    SkipWs;
    if FPos > Length(FS) then Break;
    if Copy(FS, FPos, 4) = '<!--' then SkipPast('-->')
    else if Copy(FS, FPos, 2) = '<?' then SkipPast('?>')
    else if Copy(FS, FPos, 2) = '<!' then SkipPast('>')
    else if FS[FPos] = '<' then
    begin
      Result := ReadElement;
      Exit;
    end
    else
      Inc(FPos);
  end;
end;

function LocalName(const AName: string): string;
var
  P: Integer;
begin
  P := Pos(':', AName);
  if P > 0 then Result := Copy(AName, P + 1, MaxInt) else Result := AName;
end;

function NameMatches(AN: TXmlNode; const ASeg: string): Boolean;
begin
  Result := SameText(AN.Name, ASeg) or SameText(LocalName(AN.Name), ASeg);
end;

{ colonne simple : sous-element sans attribut ni sous-element }
function IsSimple(AN: TXmlNode): Boolean;
begin
  Result := (AN.Kids.Count = 0) and (AN.Attrs.Count = 0);
end;

procedure XmlFlatten(AN: TXmlNode; const APrefix: string; ANested: Boolean; ARows: TDocRows);
var
  I, K: Integer;
  Kid: TXmlNode;
begin
  for I := 0 to AN.Attrs.Count - 1 do
    ARows.SetCell(APrefix + LocalName(AN.Attrs.Names[I]), AN.Attrs.ValueFromIndex[I]);
  for I := 0 to AN.Kids.Count - 1 do
  begin
    Kid := AN.Kids[I];
    if ANested then
    begin
      if IsSimple(Kid) then ARows.SetCell(APrefix + LocalName(Kid.Name), Trim(Kid.Text));
    end
    else if Kid.Kids.Count = 0 then
    begin
      ARows.SetCell(APrefix + LocalName(Kid.Name), Trim(Kid.Text));
      for K := 0 to Kid.Attrs.Count - 1 do
        ARows.SetCell(APrefix + LocalName(Kid.Name) + '.' + LocalName(Kid.Attrs.Names[K]),
          Kid.Attrs.ValueFromIndex[K]);
    end
    else
      XmlFlatten(Kid, APrefix + LocalName(Kid.Name) + '.', ANested, ARows);
  end;
end;

procedure XmlAddRecord(AN: TXmlNode; ANested: Boolean; AParent: Integer; var ANext: Integer;
  ARows: TDocRows);
var
  Id, I: Integer;
begin
  ARows.NewRow;
  Id := ANext;
  Inc(ANext);
  if ANested then
  begin
    ARows.SetCell('_id', IntToStr(Id));
    if AParent >= 0 then ARows.SetCell('_parent', IntToStr(AParent))
    else ARows.SetCell('_parent', '');
  end;
  ARows.SetCell('_tag', LocalName(AN.Name));
  XmlFlatten(AN, '', ANested, ARows);
  if (AN.Kids.Count = 0) and (Trim(AN.Text) <> '') then ARows.SetCell('_text', Trim(AN.Text));
  if ANested then
    for I := 0 to AN.Kids.Count - 1 do
      if not IsSimple(AN.Kids[I]) then
        XmlAddRecord(AN.Kids[I], ANested, Id, ANext, ARows);
end;

procedure TChartXmlFeed.BuildTable(const AText: string; ATable: TCsvTable);
var
  Reader: TXmlReader;
  Root: TXmlNode;
  Seg: TArray<string>;
  Cur, Nxt: TList<TXmlNode>;
  Rows: TDocRows;
  Txt: string;
  I, J, K, FirstSeg, Next: Integer;
begin
  Txt := AText;
  if (Txt <> '') and (Txt[1] = #$FEFF) then Delete(Txt, 1, 1);
  Reader := TXmlReader.Create(Txt);
  try
    Root := Reader.ReadDocument;
  finally
    Reader.Free;
  end;
  if Root = nil then raise Exception.Create('Dergen.Chart.Data.Docs : XML invalide');
  Rows := TDocRows.Create;
  Cur := TList<TXmlNode>.Create;
  Nxt := TList<TXmlNode>.Create;
  try
    Seg := PathSegments(RecordsPath);
    FirstSeg := 0;
    Cur.Add(Root);
    if (Length(Seg) > 0) and NameMatches(Root, Seg[0]) then FirstSeg := 1;
    for I := FirstSeg to High(Seg) do
    begin
      Nxt.Clear;
      for J := 0 to Cur.Count - 1 do
        for K := 0 to Cur[J].Kids.Count - 1 do
          if NameMatches(Cur[J].Kids[K], Seg[I]) then Nxt.Add(Cur[J].Kids[K]);
      Cur.Clear;
      Cur.AddRange(Nxt);
    end;
    { sans chemin : les elements enfants de la racine (arbre : la racine elle-meme) }
    if (Length(Seg) = 0) and not FNested then
    begin
      Cur.Clear;
      for K := 0 to Root.Kids.Count - 1 do
        Cur.Add(Root.Kids[K]);
    end;
    if Cur.Count = 0 then
      raise Exception.Create('Dergen.Chart.Data.Docs : aucun element XML pour ' + RecordsPath);
    Next := 0;
    for I := 0 to Cur.Count - 1 do
      XmlAddRecord(Cur[I], FNested, -1, Next, Rows);
    Rows.ToTable(ATable);
  finally
    Nxt.Free;
    Cur.Free;
    Rows.Free;
    Root.Free;
  end;
end;

{ ======================= TDocFeed ======================= }

constructor TDocFeed.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTable := TCsvTable.Create;
  FHeaders := TStringList.Create;
end;

destructor TDocFeed.Destroy;
begin
  FHeaders.Free;
  FTable.Free;
  inherited Destroy;
end;

function TDocFeed.OpenSource: TChartRowSource;
begin
  if FTable.FieldCount = 0 then
    raise Exception.Create('Dergen.Chart.Data.Docs : aucun document charge');
  FTable.First;
  Result := FTable;
end;

procedure TDocFeed.CloseSource(ASource: TChartRowSource);
begin
  { la table reste chargee : on se contente de revenir au debut }
  if Assigned(ASource) then ASource.First;
end;

function TDocFeed.DefaultEncoding(const ABytes: TBytes): TEncoding;
begin
  Result := TEncoding.UTF8;
end;

function TDocFeed.RowCount: Integer;
begin
  Result := FTable.RowCount;
end;

procedure TDocFeed.LoadFromText(const AText: string);
begin
  BuildTable(AText, FTable);
  if Chart <> nil then Refresh;
end;

procedure TDocFeed.LoadFromStrings(AStrings: TStrings);
begin
  LoadFromText(AStrings.Text);
end;

procedure TDocFeed.SetHeaders(AValue: TStrings);
begin
  FHeaders.Assign(AValue);
end;

procedure TDocFeed.LoadFromBytes(const ABytes: TBytes);
var
  Enc: TEncoding;
  Offset: Integer;
begin
  Enc := nil;
  Offset := TEncoding.GetBufferEncoding(ABytes, Enc, DefaultEncoding(ABytes));
  LoadFromText(Enc.GetString(ABytes, Offset, Length(ABytes) - Offset));
end;

procedure TDocFeed.LoadFromFile(const AFileName: string);
begin
  FFileName := AFileName;
  LoadFromBytes(TFile.ReadAllBytes(AFileName));
end;

procedure TDocFeed.LoadFromURL(const AURL: string);
begin
  FURL := AURL;
  LoadFromBytes(ChartHttpGet(AURL, FHeaders));
end;

procedure TDocFeed.Execute;
begin
  if FURL <> '' then LoadFromURL(FURL)
  else if FFileName <> '' then LoadFromFile(FFileName)
  else raise Exception.Create('Dergen.Chart.Data.Docs : FileName ou URL non renseigne');
end;

{ XML : encodage deduit de la declaration (<?xml ... encoding="ISO-8859-1"?>), UTF-8 sinon }
function TChartXmlFeed.DefaultEncoding(const ABytes: TBytes): TEncoding;
var
  Head: string;
  N: Integer;
begin
  N := Length(ABytes);
  if N > 120 then N := 120;
  Head := LowerCase(TEncoding.ANSI.GetString(ABytes, 0, N));
  if (Pos('encoding="iso-8859', Head) > 0) or (Pos('encoding="windows-125', Head) > 0) or
     (Pos('encoding=''iso-8859', Head) > 0) or (Pos('encoding=''windows-125', Head) > 0) then
    Result := TEncoding.ANSI
  else
    Result := TEncoding.UTF8;
end;

end.
