{******************************************************************************
 * Dergen.Chart.Struct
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
unit Dergen.Chart.Struct;

{ Socles intermediaires bases sur Dergen.Chart.Base
  TAngularChart : geometrie circulaire (AngleStart, AngleDirection, AngleSpan)
  TTreeChart    : hierarchie (Items avec ParentIndex/Value)  -> Dendrogramme, Sunburst
  TGraphChart   : liens entre elements (Links)               -> Reseau, Chord
  Les noms publics du socle (Items, AddItem, ClearItems, PointToData...) restent inchanges.
  Graphe : AddLink(AFrom, ATo, AWeight, ACaption, AColor), ClearLinks, DeleteLink, LinkCount }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  { ---- geometrie circulaire ---- }
  TAngularChart = class(TChartBase)
  private
    FAngleStart, FAngleSpan: Double;
    FAngleDir: TChartDirection;
    FRangeFormat, FRangeUnit: string;
    procedure SetRangeFormat(const AValue: string);
    procedure SetRangeUnit(const AValue: string);
    procedure SetAngleStart(const AValue: Double);
    procedure SetAngleSpan(const AValue: Double);
    procedure SetAngleDir(AValue: TChartDirection);
  protected
    FCx, FCy, FR: Single;
    function LabelMargin: Integer; virtual;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    function DirSign: Integer;
    function PolarX(ADeg, ARadius: Double): Single;
    function PolarY(ADeg, ARadius: Double): Single;
    function ScreenAngle(ADataDeg: Double): Double;
    function DataAngleAt(AX, AY: Integer): Double;
    function RadiusAt(AX, AY: Integer): Double;
    function FormatValue(const AValue: Double): string;
  public
    constructor Create(AOwner: TComponent); override;
    { A = angle de donnee (degres), B = rayon normalise 0..1 }
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    property RangeFormat: string read FRangeFormat write SetRangeFormat;
    property RangeUnit: string read FRangeUnit write SetRangeUnit;
    property AngleStart: Double read FAngleStart write SetAngleStart;
    property AngleSpan: Double read FAngleSpan write SetAngleSpan;
    property AngleDirection: TChartDirection read FAngleDir write SetAngleDir;
  end;

  { ---- hierarchie ---- }
  TTreeColorMode = (tcItem, tcInherit);

  TTreeItem = class(TChartItem)
  private
    FParentIndex: Integer;
    FValue: Double;
    procedure SetParentIndex(AValue: Integer);
    procedure SetValue(const AValue: Double);
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property ParentIndex: Integer read FParentIndex write SetParentIndex default -1;
    property Value: Double read FValue write SetValue;
  end;

  TTreeItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TTreeItem;
    procedure SetItem(AIndex: Integer; AValue: TTreeItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TTreeItem;
    property Items[Index: Integer]: TTreeItem read GetItem write SetItem; default;
  end;

  TTreeChart = class(TAngularChart)
  private
    FItems: TTreeItems;
    FTreeDirty: Boolean;
    procedure SetItems(AValue: TTreeItems);
    procedure RebuildTree;
  protected
    FParent, FDepth: TArray<Integer>;
    FActive: TArray<Boolean>;
    FSub: TArray<Double>;
    FChildren: TArray<TArray<Integer>>;   // index N = racines
    FMaxDepth: Integer;
    function ItemsCollection: TCollection; override;
    procedure BeforeRender; override;
    procedure ItemsChanged; override;
    procedure TreeChanged; virtual;
    procedure EnsureTree;
    function NodeColor(AIndex: Integer; AMode: TTreeColorMode): TColor;
    { couleur de la branche eclaircie : plus clair avec la profondeur, nuance differente par frere }
    function NodeShade(AIndex: Integer): TColor;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AParentIndex: Integer; AValue: Double = 1;
      const ACaption: string = ''; AColor: TColor = clNone): TTreeItem;
  published
    property Items: TTreeItems read FItems write SetItems;
  end;

  { ---- graphe ---- }
  TChartLink = class(TCollectionItem)
  private
    FFrom, FTo: Integer;
    FWeight: Double;
    FColor: TColor;
    FCaption: string;
    FVisible: Boolean;
    procedure SetFrom(AValue: Integer);
    procedure SetTo(AValue: Integer);
    procedure SetWeight(const AValue: Double);
    procedure SetColor(AValue: TColor);
    procedure SetCaption(const AValue: string);
    procedure SetVisible(AValue: Boolean);
  protected
    function GetDisplayName: string; override;
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
  published
    property FromIndex: Integer read FFrom write SetFrom;
    property ToIndex: Integer read FTo write SetTo;
    property Weight: Double read FWeight write SetWeight;
    property Caption: string read FCaption write SetCaption;
    property Color: TColor read FColor write SetColor default clNone;
    property Visible: Boolean read FVisible write SetVisible default True;
  end;

  TChartLinks = class(TOwnedCollection)
  private
    function GetItem(AIndex: Integer): TChartLink;
    procedure SetItem(AIndex: Integer; AValue: TChartLink);
  protected
    procedure Update(AItem: TCollectionItem); override;
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TChartLink;
    property Items[Index: Integer]: TChartLink read GetItem write SetItem; default;
  end;

  TGraphChart = class(TAngularChart)
  private
    FLinks: TChartLinks;
    procedure SetLinks(AValue: TChartLinks);
  protected
    procedure LinksChanged; virtual;
    function LinkValid(AL: TChartLink): Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddLink(AFrom, ATo: Integer; AWeight: Double = 1;
      const ACaption: string = ''; AColor: TColor = clNone): TChartLink;
    procedure ClearLinks;
    procedure DeleteLink(AIndex: Integer);
    function LinkCount: Integer;
  published
    property Links: TChartLinks read FLinks write SetLinks;
  end;

implementation


{ TAngularChart }

constructor TAngularChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FAngleStart := 0;
  FAngleSpan := 360;
  FAngleDir := cdClockwise;
  FRangeFormat := '0.##';
end;

function TAngularChart.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := DataAngleAt(AX, AY);
  AB := RadiusAt(AX, AY) / Max(FR, 1);
  Result := (AB <= 1) and (AA <= FAngleSpan);
end;

procedure TAngularChart.SetRangeFormat(const AValue: string);
begin
  FRangeFormat := AValue;
  Redraw;
end;

procedure TAngularChart.SetRangeUnit(const AValue: string);
begin
  FRangeUnit := AValue;
  Redraw;
end;

function TAngularChart.FormatValue(const AValue: Double): string;
begin
  Result := Trim(FormatFloat(FRangeFormat, AValue) + ' ' + FRangeUnit);
end;

procedure TAngularChart.SetAngleStart(const AValue: Double);
begin
  FAngleStart := AValue;
  Redraw;
end;

procedure TAngularChart.SetAngleSpan(const AValue: Double);
begin
  FAngleSpan := EnsureRange(AValue, 10, 360);
  Redraw;
end;

procedure TAngularChart.SetAngleDir(AValue: TChartDirection);
begin
  FAngleDir := AValue;
  Redraw;
end;

function TAngularChart.LabelMargin: Integer;
begin
  Result := 0;
end;

procedure TAngularChart.DoLayout;
var
  M, AreaH: Integer;
begin
  M := BorderWidth + 8 + LabelMargin;
  AreaH := ClientHeight - FTitleH;
  FCx := (AreaLeft + AreaRight) / 2;
  FCy := FTitleH + AreaH / 2;
  FR := Max(Min(AreaRight - AreaLeft, AreaH) / 2 - M, 10);
end;

function TAngularChart.DirSign: Integer;
begin
  if FAngleDir = cdClockwise then Result := 1 else Result := -1;
end;

function TAngularChart.PolarX(ADeg, ARadius: Double): Single;
begin
  Result := FCx + ARadius * Sin(DegToRad(ADeg));
end;

function TAngularChart.PolarY(ADeg, ARadius: Double): Single;
begin
  Result := FCy - ARadius * Cos(DegToRad(ADeg));
end;

function TAngularChart.ScreenAngle(ADataDeg: Double): Double;
begin
  Result := FAngleStart + DirSign * ADataDeg;
end;

function TAngularChart.DataAngleAt(AX, AY: Integer): Double;
begin
  Result := Wrap360((RadToDeg(ArcTan2(AX - FCx, FCy - AY)) - FAngleStart) * DirSign);
end;

function TAngularChart.RadiusAt(AX, AY: Integer): Double;
begin
  Result := Sqrt(Sqr(AX - FCx) + Sqr(AY - FCy));
end;

procedure TAngularChart.PaintStatic(ARenderer: TChartRenderer);
begin
  if not Transparent then
    ARenderer.Disc(FCx, FCy, FR, ColorBackCenter, ColorBackEdge);
  if BorderWidth > 0 then
    ARenderer.Ellipse(FCx, FCy, FR, FR, NoFill, ChartStroke(ColorBorder, BorderWidth));
end;

{ TTreeItem }

constructor TTreeItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
  FParentIndex := -1;
  FValue := 1;
end;

procedure TTreeItem.Assign(ASource: TPersistent);
begin
  if ASource is TTreeItem then
  begin
    FParentIndex := TTreeItem(ASource).FParentIndex;
    FValue := TTreeItem(ASource).FValue;
  end;
  inherited Assign(ASource);
end;

procedure TTreeItem.SetParentIndex(AValue: Integer);
begin
  FParentIndex := AValue;
  Changed(False);
end;

procedure TTreeItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TTreeItems }

constructor TTreeItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TTreeItem);
end;

function TTreeItems.Add: TTreeItem;
begin
  Result := TTreeItem(inherited Add);
end;

function TTreeItems.GetItem(AIndex: Integer): TTreeItem;
begin
  Result := TTreeItem(inherited GetItem(AIndex));
end;

procedure TTreeItems.SetItem(AIndex: Integer; AValue: TTreeItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TTreeChart }

constructor TTreeChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TTreeItems.Create(Self);
  FTreeDirty := True;
end;

destructor TTreeChart.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TTreeChart.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TTreeChart.SetItems(AValue: TTreeItems);
begin
  FItems.Assign(AValue);
end;

function TTreeChart.AddItem(AParentIndex: Integer; AValue: Double;
  const ACaption: string; AColor: TColor): TTreeItem;
begin
  Result := FItems.Add;
  Result.ParentIndex := AParentIndex;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TTreeChart.ItemsChanged;
begin
  FTreeDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TTreeChart.BeforeRender;
begin
  if FTreeDirty then RebuildTree;
end;

procedure TTreeChart.TreeChanged;
begin
end;

procedure TTreeChart.EnsureTree;
begin
  if FTreeDirty then RebuildTree;
end;

function TTreeChart.NodeShade(AIndex: Integer): TColor;
var
  Target, P, K, N, L: Integer;
  F, Rank: Double;
  Sib: TArray<Integer>;
begin
  Result := NodeColor(AIndex, tcInherit);
  if Length(FChildren[FItems.Count]) = 1 then Target := 1 else Target := 0;
  L := FDepth[AIndex] - Target;
  if L <= 0 then Exit;
  P := FParent[AIndex];
  if P < 0 then Sib := FChildren[FItems.Count] else Sib := FChildren[P];
  N := Length(Sib);
  Rank := 0.5;
  if N > 1 then
    for K := 0 to N - 1 do
      if Sib[K] = AIndex then
      begin
        Rank := K / (N - 1);
        Break;
      end;
  F := 0.10 * L + 0.22 * Rank;
  Result := ChartBlend(Result, clWhite, EnsureRange(F, 0, 0.75));
end;

function TTreeChart.NodeColor(AIndex: Integer; AMode: TTreeColorMode): TColor;
var
  P, Target: Integer;
begin
  Result := FItems[AIndex].Color;
  if AMode = tcItem then Exit;
  if Length(FChildren[FItems.Count]) = 1 then Target := 1 else Target := 0;
  P := AIndex;
  while (FParent[P] >= 0) and (FDepth[P] > Target) do
    P := FParent[P];
  Result := FItems[P].Color;
end;

procedure TTreeChart.RebuildTree;
var
  N, I, P, Steps, D: Integer;
  A: Boolean;
begin
  N := FItems.Count;
  SetLength(FParent, N);
  SetLength(FDepth, N);
  SetLength(FActive, N);
  SetLength(FSub, N);
  SetLength(FChildren, N + 1);
  for I := 0 to N do FChildren[I] := nil;
  for I := 0 to N - 1 do
  begin
    P := FItems[I].ParentIndex;
    if (P < 0) or (P >= N) or (P = I) then P := -1;
    FParent[I] := P;
  end;
  for I := 0 to N - 1 do
  begin
    P := FParent[I];
    Steps := 0;
    while (P >= 0) and (Steps <= N) do
    begin
      if P = I then
      begin
        FParent[I] := -1;
        Break;
      end;
      P := FParent[P];
      Inc(Steps);
    end;
  end;
  FMaxDepth := 0;
  for I := 0 to N - 1 do
  begin
    D := 0;
    A := True;
    P := I;
    while P >= 0 do
    begin
      if not FItems[P].Visible then A := False;
      if P <> I then Inc(D);
      P := FParent[P];
    end;
    FDepth[I] := D;
    FActive[I] := A;
    if A and (D > FMaxDepth) then FMaxDepth := D;
  end;
  for I := 0 to N - 1 do
    if FActive[I] then
    begin
      if FParent[I] >= 0 then P := FParent[I] else P := N;
      SetLength(FChildren[P], Length(FChildren[P]) + 1);
      FChildren[P][High(FChildren[P])] := I;
    end;
  for I := 0 to N - 1 do
    if FActive[I] and (Length(FChildren[I]) = 0) then
      FSub[I] := Max(FItems[I].Value, 0)
    else
      FSub[I] := 0;
  for D := FMaxDepth downto 1 do
    for I := 0 to N - 1 do
      if FActive[I] and (FDepth[I] = D) then
        FSub[FParent[I]] := FSub[FParent[I]] + FSub[I];
  FTreeDirty := False;
  FStaticDirty := True;
  TreeChanged;
end;

{ TChartLink }

constructor TChartLink.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FWeight := 1;
  FColor := clNone;
  FVisible := True;
end;

procedure TChartLink.Assign(ASource: TPersistent);
begin
  if ASource is TChartLink then
  begin
    FFrom := TChartLink(ASource).FFrom;
    FTo := TChartLink(ASource).FTo;
    FWeight := TChartLink(ASource).FWeight;
    FColor := TChartLink(ASource).FColor;
    FCaption := TChartLink(ASource).FCaption;
    FVisible := TChartLink(ASource).FVisible;
    Changed(False);
  end
  else
    inherited Assign(ASource);
end;

function TChartLink.GetDisplayName: string;
begin
  Result := Format('%d -> %d', [FFrom, FTo]);
end;

procedure TChartLink.SetFrom(AValue: Integer);
begin
  FFrom := AValue;
  Changed(False);
end;

procedure TChartLink.SetTo(AValue: Integer);
begin
  FTo := AValue;
  Changed(False);
end;

procedure TChartLink.SetWeight(const AValue: Double);
begin
  FWeight := Max(AValue, 0);
  Changed(False);
end;

procedure TChartLink.SetColor(AValue: TColor);
begin
  FColor := AValue;
  Changed(False);
end;

procedure TChartLink.SetCaption(const AValue: string);
begin
  FCaption := AValue;
  Changed(False);
end;

procedure TChartLink.SetVisible(AValue: Boolean);
begin
  FVisible := AValue;
  Changed(False);
end;

{ TChartLinks }

constructor TChartLinks.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TChartLink);
end;

function TChartLinks.Add: TChartLink;
begin
  Result := TChartLink(inherited Add);
end;

function TChartLinks.GetItem(AIndex: Integer): TChartLink;
begin
  Result := TChartLink(inherited GetItem(AIndex));
end;

procedure TChartLinks.SetItem(AIndex: Integer; AValue: TChartLink);
begin
  inherited SetItem(AIndex, AValue);
end;

procedure TChartLinks.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);
  if GetOwner is TGraphChart then
    TGraphChart(GetOwner).LinksChanged;
end;

{ TGraphChart }

constructor TGraphChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLinks := TChartLinks.Create(Self);
end;

destructor TGraphChart.Destroy;
begin
  FLinks.Free;
  inherited Destroy;
end;

procedure TGraphChart.SetLinks(AValue: TChartLinks);
begin
  FLinks.Assign(AValue);
end;

procedure TGraphChart.LinksChanged;
begin
  if csDestroying in ComponentState then Exit;
  Redraw;
end;

function TGraphChart.LinkValid(AL: TChartLink): Boolean;
var
  N: Integer;
begin
  N := ItemsCollection.Count;
  Result := AL.Visible and (AL.Weight > 0) and (AL.FromIndex <> AL.ToIndex) and
    (AL.FromIndex >= 0) and (AL.FromIndex < N) and (AL.ToIndex >= 0) and (AL.ToIndex < N) and
    TChartItem(ItemsCollection.Items[AL.FromIndex]).Visible and
    TChartItem(ItemsCollection.Items[AL.ToIndex]).Visible;
end;

function TGraphChart.AddLink(AFrom, ATo: Integer; AWeight: Double;
  const ACaption: string; AColor: TColor): TChartLink;
begin
  Result := FLinks.Add;
  Result.FromIndex := AFrom;
  Result.ToIndex := ATo;
  Result.Weight := AWeight;
  Result.Caption := ACaption;
  Result.Color := AColor;
end;

procedure TGraphChart.ClearLinks;
begin
  FLinks.Clear;
end;

procedure TGraphChart.DeleteLink(AIndex: Integer);
begin
  FLinks.Delete(AIndex);
end;

function TGraphChart.LinkCount: Integer;
begin
  Result := FLinks.Count;
end;

end.
