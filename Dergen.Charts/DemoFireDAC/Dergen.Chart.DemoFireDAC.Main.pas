{******************************************************************************
 * Dergen.Chart.DemoFireDAC.Main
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
unit Dergen.Chart.DemoFireDAC.Main;

{ Demonstration FireDAC : une requete SQL (TFDQuery dans TChartFireDAC) alimente n'importe quel diagramme.
  A gauche : les jeux de donnees SQL. Au centre : le diagramme et, dessous, le resultat de la meme requete
  dans une grille (meme TDataSet). A droite : la requete modifiable, le mapping des champs et le code
  Delphi equivalent. La base SQLite est creee a cote de l'executable. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, System.TypInfo, Data.DB,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids, Vcl.DBGrids,
  Dergen.Chart.Base, Dergen.Chart.Data, Dergen.Chart.FireDAC, Dergen.Chart.Demo.Sources;

type
  TFireDemoForm = class(TForm)
    procedure FormCreate(ASender: TObject);
  private
    FSources: TDemoSources;
    FChart: TChartBase;
    FIndexes: TList<Integer>;
    FCurrent: Integer;
    PanelTop, PanelLeft, PanelRight, PanelChart, PanelGrid: TPanel;
    LblTitle, LblIntro, LblConn, LblStatus, LblGrid: TLabel;
    BtnReset, BtnRun: TButton;
    List: TListBox;
    MemoSql, MemoMap, MemoCode: TMemo;
    Grid: TDBGrid;
    Source: TDataSource;
    Splitter: TSplitter;
    function AddMemoBox(const ACaption: string; AHeight: Integer; AReadOnly: Boolean): TMemo;
    procedure BuildUI;
    procedure FillList;
    procedure ListClick(ASender: TObject);
    procedure RunClick(ASender: TObject);
    procedure ResetClick(ASender: TObject);
    procedure ShowScenario(AListIndex: Integer; ARunSql: Boolean);
    procedure ShowMapping(const AScenario: TScenario);
    procedure ShowCode(const AScenario: TScenario; const ASql: string);
  public
    destructor Destroy; override;
  end;

var
  FireDemoForm: TFireDemoForm;

implementation

{$R *.dfm}

function QuoteSql(const ASql: string): string;
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    L.Text := Trim(ASql);
    Result := '';
    for I := 0 to L.Count - 1 do
    begin
      if I > 0 then Result := Result + ' +'#13#10'    ';
      Result := Result + QuotedStr(Trim(L[I]) + ' ');
    end;
  finally
    L.Free;
  end;
end;

procedure TFireDemoForm.FormCreate(ASender: TObject);
begin
  FIndexes := TList<Integer>.Create;
  FSources := TDemoSources.Create(Self);
  FCurrent := -1;
  BuildUI;
  FillList;
  if List.Items.Count > 0 then
  begin
    List.ItemIndex := 0;
    ShowScenario(0, False);
  end;
end;

destructor TFireDemoForm.Destroy;
begin
  FIndexes.Free;
  inherited Destroy;
end;

function TFireDemoForm.AddMemoBox(const ACaption: string; AHeight: Integer; AReadOnly: Boolean): TMemo;
var
  Box: TPanel;
  Cap: TLabel;
begin
  Box := TPanel.Create(Self);
  Box.Parent := PanelRight;
  Box.Align := alTop;
  Box.Height := AHeight;
  Box.BevelOuter := bvNone;
  Box.Top := 10000;
  Cap := TLabel.Create(Self);
  Cap.Parent := Box;
  Cap.Align := alTop;
  Cap.Caption := ' ' + ACaption;
  Cap.Font.Style := [fsBold];
  Cap.Height := 20;
  Result := TMemo.Create(Self);
  Result.Parent := Box;
  Result.Align := alClient;
  Result.ReadOnly := AReadOnly;
  Result.ScrollBars := ssBoth;
  Result.WordWrap := False;
  Result.Font.Name := 'Consolas';
  Result.Font.Size := 9;
  if AReadOnly then Result.Color := $00F6F2EE;
end;

procedure TFireDemoForm.BuildUI;
begin
  PanelTop := TPanel.Create(Self);
  PanelTop.Parent := Self;
  PanelTop.Align := alTop;
  PanelTop.Height := 82;
  PanelTop.BevelOuter := bvNone;
  PanelTop.ParentBackground := False;
  PanelTop.Color := $00F4EFEA;

  LblTitle := TLabel.Create(Self);
  LblTitle.Parent := PanelTop;
  LblTitle.SetBounds(14, 8, 400, 24);
  LblTitle.Caption := 'Dergen Charts : FireDAC';
  LblTitle.Font.Size := 14;
  LblTitle.Font.Style := [fsBold];

  LblIntro := TLabel.Create(Self);
  LblIntro.Parent := PanelTop;
  LblIntro.SetBounds(14, 36, 900, 18);
  LblIntro.Caption := 'Une requ'#234'te SQL, un TChartFireDAC, n''importe quel diagramme : ' +
    'on nomme les champs, on appelle ExecuteSQL, le graphique se remplit.';

  LblConn := TLabel.Create(Self);
  LblConn.Parent := PanelTop;
  LblConn.SetBounds(14, 58, 900, 16);
  LblConn.Font.Color := clGrayText;
  LblConn.Caption := 'Connexion : FireDAC / SQLite - ' + FSources.Connection.Params.Database;

  BtnReset := TButton.Create(Self);
  BtnReset.Parent := PanelTop;
  BtnReset.SetBounds(1000, 28, 160, 28);
  BtnReset.Anchors := [akTop, akRight];
  BtnReset.Caption := 'R'#233'g'#233'n'#233'rer la base';
  BtnReset.OnClick := ResetClick;

  PanelLeft := TPanel.Create(Self);
  PanelLeft.Parent := Self;
  PanelLeft.Align := alLeft;
  PanelLeft.Width := 230;
  PanelLeft.BevelOuter := bvNone;
  List := TListBox.Create(Self);
  List.Parent := PanelLeft;
  List.Align := alClient;
  List.Style := lbStandard;
  List.ItemHeight := 18;
  List.OnClick := ListClick;

  PanelRight := TPanel.Create(Self);
  PanelRight.Parent := Self;
  PanelRight.Align := alRight;
  PanelRight.Width := 460;
  PanelRight.BevelOuter := bvNone;
  MemoSql := AddMemoBox('1. Requ'#234'te SQL (modifiable)', 190, False);
  BtnRun := TButton.Create(Self);
  BtnRun.Parent := MemoSql.Parent;
  BtnRun.Align := alBottom;
  BtnRun.Height := 28;
  BtnRun.Caption := 'Ex'#233'cuter';
  BtnRun.OnClick := RunClick;
  LblStatus := TLabel.Create(Self);
  LblStatus.Parent := MemoSql.Parent;
  LblStatus.Align := alBottom;
  LblStatus.AlignWithMargins := True;
  LblStatus.WordWrap := True;
  LblStatus.Height := 32;
  MemoMap := AddMemoBox('2. Mapping des champs', 150, True);
  MemoCode := AddMemoBox('3. Code Delphi '#233'quivalent', 300, True);
  MemoCode.Parent.Align := alClient;

  PanelChart := TPanel.Create(Self);
  PanelChart.Parent := Self;
  PanelChart.Align := alClient;
  PanelChart.BevelOuter := bvNone;

  PanelGrid := TPanel.Create(Self);
  PanelGrid.Parent := PanelChart;
  PanelGrid.Align := alBottom;
  PanelGrid.Height := 200;
  PanelGrid.BevelOuter := bvNone;
  LblGrid := TLabel.Create(Self);
  LblGrid.Parent := PanelGrid;
  LblGrid.Align := alTop;
  LblGrid.Caption := ' R'#233'sultat de la m'#234'me requ'#234'te (TDataSet) : c''est ce que re'#231'oit le diagramme';
  LblGrid.Font.Style := [fsBold];
  LblGrid.Height := 20;
  Source := TDataSource.Create(Self);
  Source.DataSet := FSources.Feed.Query;
  Grid := TDBGrid.Create(Self);
  Grid.Parent := PanelGrid;
  Grid.Align := alClient;
  Grid.DataSource := Source;
  Grid.ReadOnly := True;
  Grid.Options := Grid.Options - [dgEditing] + [dgRowLines, dgColLines];
  Splitter := TSplitter.Create(Self);
  Splitter.Parent := PanelChart;
  Splitter.Align := alBottom;
  Splitter.Top := PanelGrid.Top - 1;
  Splitter.Height := 5;
end;

procedure TFireDemoForm.FillList;
var
  I: Integer;
begin
  List.Items.Clear;
  FIndexes.Clear;
  for I := 0 to FSources.Count - 1 do
    if FSources.Scenarios[I].CsvFile = '' then
    begin
      List.Items.Add(FSources.Scenarios[I].Name);
      FIndexes.Add(I);
    end;
end;

procedure TFireDemoForm.ShowMapping(const AScenario: TScenario);
begin
  MemoMap.Lines.Clear;
  MemoMap.Lines.Add('Composant    : ' + AScenario.ChartClass.ClassName);
  MemoMap.Lines.Add('Layout       : ' + GetEnumName(TypeInfo(TChartDataLayout), Ord(AScenario.Layout)));
  if AScenario.CaptionField <> '' then MemoMap.Lines.Add('CaptionField : ' + AScenario.CaptionField);
  if AScenario.ValueFields <> '' then MemoMap.Lines.Add('ValueFields  : ' + StringReplace(AScenario.ValueFields, ',', ', ', [rfReplaceAll]));
  if AScenario.SeriesField <> '' then MemoMap.Lines.Add('SeriesField  : ' + AScenario.SeriesField);
  if AScenario.StepField <> '' then MemoMap.Lines.Add('StepField    : ' + AScenario.StepField);
  if AScenario.KeyField <> '' then MemoMap.Lines.Add('KeyField     : ' + AScenario.KeyField);
  if AScenario.ParentField <> '' then MemoMap.Lines.Add('ParentField  : ' + AScenario.ParentField);
  if AScenario.TargetField <> '' then MemoMap.Lines.Add('TargetField  : ' + AScenario.TargetField);
end;

procedure TFireDemoForm.ShowCode(const AScenario: TScenario; const ASql: string);
var
  Nm: string;
begin
  Nm := AScenario.ChartClass.ClassName;
  Delete(Nm, 1, 1);
  if SameText(Copy(Nm, Length(Nm) - 3, 4), 'Ctrl') then Delete(Nm, Length(Nm) - 3, 4);
  MemoCode.Lines.Clear;
  MemoCode.Lines.Add('ChartFireDAC1.Query.Connection := FDConnection1;');
  MemoCode.Lines.Add('ChartFireDAC1.Chart  := ' + Nm + '1;');
  MemoCode.Lines.Add('ChartFireDAC1.Layout := ' + GetEnumName(TypeInfo(TChartDataLayout), Ord(AScenario.Layout)) + ';');
  if AScenario.CaptionField <> '' then MemoCode.Lines.Add('ChartFireDAC1.CaptionField := ' + QuotedStr(AScenario.CaptionField) + ';');
  if AScenario.ValueFields <> '' then MemoCode.Lines.Add('ChartFireDAC1.ValueFields.CommaText := ' + QuotedStr(AScenario.ValueFields) + ';');
  if AScenario.SeriesField <> '' then MemoCode.Lines.Add('ChartFireDAC1.SeriesField := ' + QuotedStr(AScenario.SeriesField) + ';');
  if AScenario.StepField <> '' then MemoCode.Lines.Add('ChartFireDAC1.StepField := ' + QuotedStr(AScenario.StepField) + ';');
  if AScenario.KeyField <> '' then MemoCode.Lines.Add('ChartFireDAC1.KeyField := ' + QuotedStr(AScenario.KeyField) + ';');
  if AScenario.ParentField <> '' then MemoCode.Lines.Add('ChartFireDAC1.ParentField := ' + QuotedStr(AScenario.ParentField) + ';');
  if AScenario.TargetField <> '' then MemoCode.Lines.Add('ChartFireDAC1.TargetField := ' + QuotedStr(AScenario.TargetField) + ';');
  MemoCode.Lines.Add('ChartFireDAC1.ExecuteSQL(' + QuoteSql(ASql) + ');');
end;

procedure TFireDemoForm.ShowScenario(AListIndex: Integer; ARunSql: Boolean);
var
  Idx: Integer;
  S: TScenario;
  Sql: string;
begin
  if (AListIndex < 0) or (AListIndex >= FIndexes.Count) then Exit;
  Idx := Integer(FIndexes[AListIndex]);
  S := FSources.Scenarios[Idx];
  if (FChart = nil) or (FCurrent <> AListIndex) then
  begin
    FChart.Free;
    FChart := S.ChartClass.Create(Self);
    FChart.Parent := PanelChart;
    FChart.Align := alClient;
    FCurrent := AListIndex;
    MemoSql.Text := FSources.DefaultText(Idx);
  end;
  if ARunSql then Sql := MemoSql.Text else Sql := '';
  LblStatus.Caption := FSources.Load(FChart, Idx, Sql);
  if Sql = '' then Sql := MemoSql.Text;
  ShowMapping(S);
  ShowCode(S, Sql);
end;

procedure TFireDemoForm.ListClick(ASender: TObject);
begin
  ShowScenario(List.ItemIndex, False);
end;

procedure TFireDemoForm.RunClick(ASender: TObject);
begin
  ShowScenario(List.ItemIndex, True);
end;

procedure TFireDemoForm.ResetClick(ASender: TObject);
begin
  FSources.ResetDatabase;
  FCurrent := -1;
  ShowScenario(List.ItemIndex, False);
end;

end.
