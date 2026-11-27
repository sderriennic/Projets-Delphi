{******************************************************************************
 * Dergen.Chart.FireDAC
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
unit Dergen.Chart.FireDAC;

{ TChartFireDAC - alimente un diagramme directement depuis une requete SQL FireDAC.
  Query (sous-composant TFDQuery) : Connection, SQL, Params comme un TFDQuery ordinaire.
  Execute : ferme/rouvre la requete puis reconstruit le diagramme (voir Dergen.Chart.Data pour
  les champs a renseigner : CaptionField, ValueFields, SeriesField, StepField, ...).
  Exemple :
    Feed.Query.Connection := FDConnection1;
    Feed.Query.SQL.Text := 'select pays, population from villes';
    Feed.Chart := Lollipop1;
    Feed.CaptionField := 'pays';
    Feed.ValueFields.Text := 'population';
    Feed.Execute; }

interface

uses
  System.SysUtils, System.Classes,
  FireDAC.Comp.Client,
  Dergen.Chart.Data;

type
  TChartFireDAC = class;

  TChartBeforeExecuteEvent = procedure(ASender: TChartFireDAC; AQuery: TFDQuery) of object;

  TChartFireDAC = class(TChartDataFeed)
  private
    FQuery: TFDQuery;
    FOnBeforeExecute: TChartBeforeExecuteEvent;
  public
    constructor Create(AOwner: TComponent); override;
    { ouvre la requete et reconstruit le diagramme }
    procedure Execute; override;
    { remplace le SQL puis execute }
    procedure ExecuteSQL(const ASQL: string);
  published
    property Query: TFDQuery read FQuery;
    property OnBeforeExecute: TChartBeforeExecuteEvent read FOnBeforeExecute write FOnBeforeExecute;
  end;

implementation

constructor TChartFireDAC.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FQuery := TFDQuery.Create(Self);
  FQuery.Name := 'Query';
  FQuery.SetSubComponent(True);
  DataSet := FQuery;
end;

procedure TChartFireDAC.Execute;
begin
  FQuery.Close;
  if Assigned(FOnBeforeExecute) then FOnBeforeExecute(Self, FQuery);
  FQuery.Open;
  Refresh;
end;

procedure TChartFireDAC.ExecuteSQL(const ASQL: string);
begin
  FQuery.Close;
  FQuery.SQL.Text := ASQL;
  Execute;
end;

end.
