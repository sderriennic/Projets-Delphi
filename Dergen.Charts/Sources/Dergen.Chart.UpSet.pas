{******************************************************************************
 * Dergen.Chart.UpSet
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
unit Dergen.Chart.UpSet;

{ TUpSetCtrl - diagramme UpSet : intersections d'ensembles (Delphi 10.2), base sur Dergen.Chart.Base
  Items : une intersection par element ; Caption = ensembles concernes separes par NameSeparator
          (ex. "A+B+C") ; Value = effectif exact de l'intersection ; AddItem(AValue, ACaption, AColor)
  Les ensembles sont deduits des legendes (32 au plus, dans l'ordre d'apparition)
  Couleurs : chaque intersection a sa couleur (celle de la legende) pour la colonne, ses points et sa liaison ;
  les tailles d'ensembles sont en gris neutre
  Haut : effectif de chaque intersection ; milieu : matrice (points relies = ensembles de l'intersection) ;
  gauche : taille totale de chaque ensemble
  NameSeparator : separateur des noms d'ensembles (defaut '+')
  SortMode     : usBySize (effectif decroissant, defaut), usByDegree (nombre d'ensembles puis effectif), usNone
  MaxIntersections : nombre maximal de colonnes affichees (0 = toutes)
  ShowItemLabels : effectifs au-dessus des colonnes et a gauche des ensembles
  Survol : Idx = element (intersection), Sub = colonne }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TUpSetSort = (usBySize, usByDegree, usNone);

  TUpSetItem = class(TChartItem)
  private
    FValue: Double;
    procedure SetValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; override;
    function DataCount: Integer; override;
  published
    property Value: Double read FValue write SetValue;
  end;

  TUpSetItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TUpSetItem;
    procedure SetItem(AIndex: Integer; AValue: TUpSetItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TUpSetItem;
    property Items[Index: Integer]: TUpSetItem read GetItem write SetItem; default;
  end;

  TUpSetCtrl = class(TChartBase)
  private
    FItems: TUpSetItems;
    FSeparator: string;
    FSort: TUpSetSort;
    FMax: Integer;
    FPlot: TRectF;
    FSets: TArray<string>;
    FSetTotal: TArray<Double>;
    FMask: TArray<Cardinal>;       // element -> ensembles
    FOrder: TArray<Integer>;       // colonne -> element
    FBarsH, FRowH, FColW, FMatrixX: Single;
    FMaxValue, FMaxTotal: Double;
    procedure SetItems(AValue: TUpSetItems);
    procedure SetSeparator(const AValue: string);
    procedure SetSort(AValue: TUpSetSort);
    procedure SetMax(AValue: Integer);
    function Degree(AMask: Cardinal): Integer;
    function SetIndex(const AName: string): Integer;
    function MembersText(AItem: Integer): string;
    function ColX(ACol: Integer): Single;
    function RowY(ASet: Integer): Single;
    function MatrixTop: Single;
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure BeforeRender; override;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = ''; AColor: TColor = clNone): TUpSetItem;
  published
    property Items: TUpSetItems read FItems write SetItems;
    property NameSeparator: string read FSeparator write SetSeparator;
    property SortMode: TUpSetSort read FSort write SetSort default usBySize;
    property MaxIntersections: Integer read FMax write SetMax default 0;
  end;

implementation

{ TUpSetItem }

constructor TUpSetItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TUpSetItem.Assign(ASource: TPersistent);
begin
  if ASource is TUpSetItem then
    FValue := TUpSetItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TUpSetItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TUpSetItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TUpSetItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TUpSetItems }

constructor TUpSetItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TUpSetItem);
end;

function TUpSetItems.Add: TUpSetItem;
begin
  Result := TUpSetItem(inherited Add);
end;

function TUpSetItems.GetItem(AIndex: Integer): TUpSetItem;
begin
  Result := TUpSetItem(inherited GetItem(AIndex));
end;

procedure TUpSetItems.SetItem(AIndex: Integer; AValue: TUpSetItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TUpSetCtrl }

constructor TUpSetCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TUpSetItems.Create(Self);
  FSeparator := '+';
  ShowLegend := False;
  ShowItemLabels := True;
end;

destructor TUpSetCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TUpSetCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TUpSetCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TUpSetCtrl.SetItems(AValue: TUpSetItems);
begin
  FItems.Assign(AValue);
end;

function TUpSetCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TUpSetItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TUpSetCtrl.SetSeparator(const AValue: string);
begin
  if AValue = '' then FSeparator := '+' else FSeparator := AValue;
  FStaticDirty := True;
  Invalidate;
end;

procedure TUpSetCtrl.SetSort(AValue: TUpSetSort);
begin
  FSort := AValue;
  FStaticDirty := True;
  Invalidate;
end;

procedure TUpSetCtrl.SetMax(AValue: Integer);
begin
  FMax := EnsureRange(AValue, 0, 500);
  FStaticDirty := True;
  Invalidate;
end;

function TUpSetCtrl.Degree(AMask: Cardinal): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to 31 do
    if (AMask shr I) and 1 = 1 then Inc(Result);
end;

function TUpSetCtrl.SetIndex(const AName: string): Integer;
begin
  Result := 0;
  while (Result < Length(FSets)) and not SameText(FSets[Result], AName) do
    Inc(Result);
  if Result >= Length(FSets) then Result := -1;
end;

{ noms des ensembles d'une intersection, relies par " & " }
function TUpSetCtrl.MembersText(AItem: Integer): string;
var
  S: Integer;
begin
  Result := '';
  for S := 0 to High(FSets) do
    if (FMask[AItem] shr S) and 1 = 1 then
    begin
      if Result <> '' then Result := Result + ' & ';
      Result := Result + FSets[S];
    end;
end;

{ ensembles, masques, ordre des colonnes et totaux (independant de la mise en page) }
procedure TUpSetCtrl.BeforeRender;
var
  I, J, P, N, S, Cnt: Integer;
  Cap, Part: string;
  Tmp: Integer;
  Before: Boolean;
begin
  N := FItems.Count;
  SetLength(FSets, 0);
  SetLength(FMask, N);
  for I := 0 to N - 1 do
  begin
    FMask[I] := 0;
    Cap := FItems[I].Caption;
    while Cap <> '' do
    begin
      P := Pos(FSeparator, Cap);
      if P > 0 then
      begin
        Part := Trim(Copy(Cap, 1, P - 1));
        Cap := Copy(Cap, P + Length(FSeparator), MaxInt);
      end
      else
      begin
        Part := Trim(Cap);
        Cap := '';
      end;
      if Part = '' then Continue;
      S := SetIndex(Part);
      if S < 0 then
      begin
        if Length(FSets) >= 32 then Continue;
        SetLength(FSets, Length(FSets) + 1);
        FSets[High(FSets)] := Part;
        S := High(FSets);
      end;
      FMask[I] := FMask[I] or (Cardinal(1) shl S);
    end;
  end;
  SetLength(FSetTotal, Length(FSets));
  for S := 0 to High(FSets) do
  begin
    FSetTotal[S] := 0;
    for I := 0 to N - 1 do
      if FItems[I].Visible and ((FMask[I] shr S) and 1 = 1) then FSetTotal[S] := FSetTotal[S] + FItems[I].Value;
  end;
  FMaxTotal := 0;
  for S := 0 to High(FSets) do
    FMaxTotal := Max(FMaxTotal, FSetTotal[S]);
  { colonnes : elements visibles et non vides, tries }
  SetLength(FOrder, 0);
  for I := 0 to N - 1 do
    if FItems[I].Visible and (FMask[I] <> 0) then
    begin
      SetLength(FOrder, Length(FOrder) + 1);
      FOrder[High(FOrder)] := I;
    end;
  if FSort <> usNone then
    for I := 1 to High(FOrder) do
    begin
      J := I;
      while J > 0 do
      begin
        if FSort = usBySize then
          Before := FItems[FOrder[J]].Value > FItems[FOrder[J - 1]].Value
        else
        begin
          Cnt := Degree(FMask[FOrder[J]]) - Degree(FMask[FOrder[J - 1]]);
          Before := (Cnt < 0) or ((Cnt = 0) and (FItems[FOrder[J]].Value > FItems[FOrder[J - 1]].Value));
        end;
        if not Before then Break;
        Tmp := FOrder[J];
        FOrder[J] := FOrder[J - 1];
        FOrder[J - 1] := Tmp;
        Dec(J);
      end;
    end;
  if (FMax > 0) and (Length(FOrder) > FMax) then SetLength(FOrder, FMax);
  FMaxValue := 0;
  for I := 0 to High(FOrder) do
    FMaxValue := Max(FMaxValue, FItems[FOrder[I]].Value);
end;

procedure TUpSetCtrl.DoLayout;
var
  M, SetBarsW, NamesW, MatrixH: Single;
  TH, S: Integer;
begin
  M := BorderWidth + 8;
  TH := FRenderer.TextHeight('Ag', Font);
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  NamesW := 40;
  for S := 0 to High(FSets) do
    NamesW := Max(NamesW, FRenderer.TextWidth(FSets[S], Font) + 8);
  SetBarsW := Min(110, FPlot.Width * 0.2);
  FMatrixX := FPlot.Left + SetBarsW + NamesW + 6;
  FRowH := EnsureRange(TH + 8, 14, 26);
  MatrixH := FRowH * Max(Length(FSets), 1);
  if MatrixH > FPlot.Height * 0.5 then
  begin
    FRowH := Max(FPlot.Height * 0.5 / Max(Length(FSets), 1), 10);
    MatrixH := FRowH * Max(Length(FSets), 1);
  end;
  FBarsH := Max(FPlot.Height - MatrixH - 8, 40);
  FColW := (FPlot.Right - FMatrixX) / Max(Length(FOrder), 1);
  FColW := EnsureRange(FColW, 4, 44);
end;

function TUpSetCtrl.MatrixTop: Single;
begin
  Result := FPlot.Top + FBarsH + 8;
end;

function TUpSetCtrl.ColX(ACol: Integer): Single;
begin
  Result := FMatrixX + (ACol + 0.5) * FColW;
end;

function TUpSetCtrl.RowY(ASet: Integer): Single;
begin
  Result := MatrixTop + (ASet + 0.5) * FRowH;
end;

procedure TUpSetCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  S, C, TH, TW, First, Last: Integer;
  X, H, D, BarMax, SetBarsRight, BarLen: Single;
  Txt: string;
  ColBar, ColSet: TColor;
begin
  inherited PaintStatic(ARenderer);
  if (Length(FOrder) = 0) or (Length(FSets) = 0) then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  ColSet := ChartBlend(ColorBorder, ColorBackCenter, 0.25);
  D := Min(FRowH, FColW) * 0.55;
  { bandes alternees de la matrice }
  for S := 0 to High(FSets) do
    if S mod 2 = 0 then
      ARenderer.Rectangle(FPlot.Left, MatrixTop + S * FRowH, FColW * Length(FOrder) + (FMatrixX - FPlot.Left),
        FRowH, ChartFill(ColorGrid, 70), NoStroke);
  { effectifs des intersections }
  ARenderer.Line(FMatrixX, FPlot.Top + FBarsH, FMatrixX + FColW * Length(FOrder), FPlot.Top + FBarsH,
    ChartStroke(ColorBorder, 1));
  for C := 0 to High(FOrder) do
  begin
    X := ColX(C);
    ColBar := FItems[FOrder[C]].Color;
    if FMaxValue > 0 then H := FItems[FOrder[C]].Value / FMaxValue * (FBarsH - TH - 8) else H := 0;
    FillBar(ARenderer, X - FColW * 0.3, FPlot.Top + FBarsH - H, FColW * 0.6, H, ColBar,
      ChartStroke(ChartBlend(ColBar, clBlack, 0.3), 1));
    if ShowItemLabels then
    begin
      Txt := FormatFloat('0.##', FItems[FOrder[C]].Value);
      TW := ARenderer.TextWidth(Txt, Font);
      if TW <= FColW then ARenderer.Text(X - TW / 2, FPlot.Top + FBarsH - H - TH - 2, Txt, Font, Font.Color);
    end;
  end;
  { matrice : points et liaisons }
  for C := 0 to High(FOrder) do
  begin
    X := ColX(C);
    ColBar := FItems[FOrder[C]].Color;
    First := -1;
    Last := -1;
    for S := 0 to High(FSets) do
      if (FMask[FOrder[C]] shr S) and 1 = 1 then
      begin
        if First < 0 then First := S;
        Last := S;
      end;
    if Last > First then
      ARenderer.Line(X, RowY(First), X, RowY(Last), ChartStroke(ColBar, 3));
    for S := 0 to High(FSets) do
      if (FMask[FOrder[C]] shr S) and 1 = 1 then
        ARenderer.Ellipse(X, RowY(S), D / 2, D / 2, ChartFill(ColBar), ChartStroke(ChartBlend(ColBar, clBlack, 0.3), 1))
      else
        ARenderer.Ellipse(X, RowY(S), D / 2, D / 2, ChartFill(ColorGrid), NoStroke);
  end;
  { ensembles : taille totale et nom }
  SetBarsRight := FMatrixX - 6;
  for S := 0 to High(FSets) do
  begin
    TW := ARenderer.TextWidth(FSets[S], Font);
    SetBarsRight := Min(SetBarsRight, FMatrixX - 6 - TW - 6);
  end;
  BarMax := SetBarsRight - FPlot.Left - ARenderer.TextWidth(FormatFloat('0.##', FMaxTotal), Font) - 6;
  for S := 0 to High(FSets) do
  begin
    if FMaxTotal > 0 then BarLen := FSetTotal[S] / FMaxTotal * Max(BarMax, 4) else BarLen := 0;
    FillBar(ARenderer, SetBarsRight - BarLen, RowY(S) - FRowH * 0.3, BarLen, FRowH * 0.6, ColSet,
      ChartStroke(ChartBlend(ColSet, clBlack, 0.3), 1));
    if ShowItemLabels then
    begin
      Txt := FormatFloat('0.##', FSetTotal[S]);
      TW := ARenderer.TextWidth(Txt, Font);
      ARenderer.Text(SetBarsRight - BarLen - TW - 3, RowY(S) - TH / 2, Txt, Font, Font.Color);
    end;
    ARenderer.Text(SetBarsRight + 6, RowY(S) - TH / 2, FSets[S], Font, Font.Color);
  end;
end;

procedure TUpSetCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G, S, C: Integer;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then
    begin
      G := FSelIdx;
      S := FSelSub;
    end
    else
    begin
      G := FHoverIdx;
      S := FHoverSub;
    end;
    if (G < 0) or (S < 0) or (S > High(FOrder)) then Continue;
    C := S;
    ARenderer.Rectangle(ColX(C) - FColW / 2, FPlot.Top, FColW, MatrixTop + FRowH * Length(FSets) - FPlot.Top,
      NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TUpSetCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  C: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if (Length(FOrder) = 0) or (FColW <= 0) or (AX < FMatrixX) or (AY < FPlot.Top) or
    (AY > MatrixTop + FRowH * Length(FSets)) then Exit;
  C := Trunc((AX - FMatrixX) / FColW);
  if (C < 0) or (C > High(FOrder)) then Exit;
  AIdx := FOrder[C];
  ASub := C;
  Result := True;
end;

function TUpSetCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := MembersText(AIdx) + ' : ' + FormatFloat('0.##', FItems[AIdx].Value);
end;

end.
