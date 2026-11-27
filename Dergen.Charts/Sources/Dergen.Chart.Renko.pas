{******************************************************************************
 * Dergen.Chart.Renko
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
unit Dergen.Chart.Renko;

{ TRenkoCtrl - graphique Renko (Delphi 10.2), base sur Dergen.Chart.Cartesian
  Items     : une cotation par element ; AddItem(AValue, ACaption, AColor) (la legende sert d'etiquette, par ex. la date)
              Seules les variations de prix comptent : le temps n'a pas d'echelle lineaire
  BrickSize : taille d'une brique en unites de prix (0 = automatique, environ 1/12 de l'amplitude)
              Une brique est ajoutee quand le prix s'eloigne d'une brique ; un retournement demande deux briques
  BrickWidth: largeur de la brique en % de la colonne (defaut 90)
  ColorIncrease / ColorDecrease : briques hausse / baisse (memes couleurs que Candlestick)
  Orientation : coVertical (defaut, prix en Y) ou coHorizontal (prix en X)
  Survol : Idx = cotation qui a cree la brique, Sub = numero de la brique }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Cartesian;

type
  TRenkoItem = class(TChartItem)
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

  TRenkoItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TRenkoItem;
    procedure SetItem(AIndex: Integer; AValue: TRenkoItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TRenkoItem;
    property Items[Index: Integer]: TRenkoItem read GetItem write SetItem; default;
  end;

  { colonne calculee : brique Renko ou trait Kagi (de Y0 a Y1) }
  TRenkoCol = record
    Y0, Y1: Double;
    Src: Integer;
    Split: Double;            // Kagi : prix ou le trait change d'epaisseur (NaN : aucun)
    Thick0, Thick1: Boolean;  // Kagi : epaisseur avant / apres Split
  end;

  TRenkoCtrl = class(TCartesianChart)
  private
    FItems: TRenkoItems;
    FBrickSize: Double;
    FBrickWidth: Integer;
    FUpColor, FDownColor: TColor;
    procedure SetItems(AValue: TRenkoItems);
    procedure SetBrickSize(const AValue: Double);
    procedure SetBrickWidth(AValue: Integer);
    procedure SetUpColor(AValue: TColor);
    procedure SetDownColor(AValue: TColor);
  protected
    FCols: TList<TRenkoCol>;
    FColsDirty: Boolean;
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    { taille effective de la brique / de l'inversion }
    function StepSize: Double; virtual;
    function LegendHasItems: Boolean; override;
    procedure CollectNotes(var ANotes: TArray<TChartNote>); override;
    procedure AddCol(AY0, AY1: Double; ASrc: Integer);
    procedure Rebuild; virtual;
    procedure EnsureCols;
    function ColCount: Integer;
    function Col(AIndex: Integer): TRenkoCol;
    function ColColor(AIndex: Integer): TColor;
    function ColRect(AIndex: Integer): TRectF;
    function CategoryCount: Integer; override;
    function CategoryLabel(AIndex: Integer): string; override;
    function IncludeZero: Boolean; override;
    procedure DataRange(out AMin, AMax: Double); override;
    procedure PaintData(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = ''; AColor: TColor = clNone): TRenkoItem;
  published
    property Items: TRenkoItems read FItems write SetItems;
    property BrickSize: Double read FBrickSize write SetBrickSize;
    property BrickWidth: Integer read FBrickWidth write SetBrickWidth default 90;
    property ColorIncrease: TColor read FUpColor write SetUpColor;
    property ColorDecrease: TColor read FDownColor write SetDownColor;
  end;

implementation

{ TRenkoItem }

constructor TRenkoItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TRenkoItem.Assign(ASource: TPersistent);
begin
  if ASource is TRenkoItem then
    FValue := TRenkoItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TRenkoItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TRenkoItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TRenkoItem.SetValue(const AValue: Double);
begin
  FValue := AValue;
  Changed(False);
end;

{ TRenkoItems }

constructor TRenkoItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TRenkoItem);
end;

function TRenkoItems.Add: TRenkoItem;
begin
  Result := TRenkoItem(inherited Add);
end;

function TRenkoItems.GetItem(AIndex: Integer): TRenkoItem;
begin
  Result := TRenkoItem(inherited GetItem(AIndex));
end;

procedure TRenkoItems.SetItem(AIndex: Integer; AValue: TRenkoItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TRenkoCtrl }

constructor TRenkoCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TRenkoItems.Create(Self);
  FCols := TList<TRenkoCol>.Create;
  FColsDirty := True;
  FBrickWidth := 90;
  FUpColor := $0050AF4C;
  FDownColor := $003643F4;
  RangeFormat := '0.00';
  ShowLegend := False;
  Width := 480;
  Height := 300;
end;

destructor TRenkoCtrl.Destroy;
begin
  FCols.Free;
  FItems.Free;
  inherited Destroy;
end;

function TRenkoCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TRenkoCtrl.ItemsChanged;
begin
  FColsDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TRenkoCtrl.SetItems(AValue: TRenkoItems);
begin
  FItems.Assign(AValue);
end;

function TRenkoCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TRenkoItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TRenkoCtrl.SetBrickSize(const AValue: Double);
begin
  FBrickSize := Max(AValue, 0);
  FColsDirty := True;
  FStaticDirty := True;
  Redraw;
end;

procedure TRenkoCtrl.SetBrickWidth(AValue: Integer);
begin
  FBrickWidth := EnsureRange(AValue, 20, 100);
  Redraw;
end;

procedure TRenkoCtrl.SetUpColor(AValue: TColor);
begin
  FUpColor := AValue;
  FStaticDirty := True;
  Redraw;
end;

procedure TRenkoCtrl.SetDownColor(AValue: TColor);
begin
  FDownColor := AValue;
  FStaticDirty := True;
  Redraw;
end;

function TRenkoCtrl.StepSize: Double;
var
  I: Integer;
  Lo, Hi: Double;
  Any: Boolean;
begin
  Result := FBrickSize;
  if Result > 0 then Exit;
  Any := False;
  Lo := 0;
  Hi := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      if not Any then
      begin
        Lo := FItems[I].Value;
        Hi := Lo;
        Any := True;
      end
      else
      begin
        Lo := Min(Lo, FItems[I].Value);
        Hi := Max(Hi, FItems[I].Value);
      end;
    end;
  if Hi - Lo < 1E-12 then Result := 1 else Result := NiceStep((Hi - Lo) / 12);
end;

procedure TRenkoCtrl.AddCol(AY0, AY1: Double; ASrc: Integer);
var
  C: TRenkoCol;
begin
  C.Y0 := AY0;
  C.Y1 := AY1;
  C.Src := ASrc;
  C.Split := NaN;
  C.Thick0 := False;
  C.Thick1 := False;
  FCols.Add(C);
end;

{ briques : une par ecart d'une brique ; le retournement demande deux briques }
procedure TRenkoCtrl.Rebuild;
var
  I, Dir: Integer;
  B, L, P: Double;
  Moved, Started: Boolean;
begin
  FColsDirty := False;
  FCols.Clear;
  B := StepSize;
  L := 0;
  Dir := 0;
  Started := False;
  for I := 0 to FItems.Count - 1 do
  begin
    if not FItems[I].Visible then Continue;
    P := FItems[I].Value;
    if not Started then
    begin
      L := Floor(P / B) * B;
      Started := True;
    end;
    repeat
      Moved := False;
      if FCols.Count >= 20000 then Break;
      if (Dir >= 0) and (P >= L + B) then
      begin
        AddCol(L, L + B, I);
        L := L + B;
        Dir := 1;
        Moved := True;
      end
      else if (Dir <= 0) and (P <= L - B) then
      begin
        AddCol(L, L - B, I);
        L := L - B;
        Dir := -1;
        Moved := True;
      end
      else if (Dir = 1) and (P <= L - 2 * B) then
      begin
        AddCol(L - B, L - 2 * B, I);
        L := L - 2 * B;
        Dir := -1;
        Moved := True;
      end
      else if (Dir = -1) and (P >= L + 2 * B) then
      begin
        AddCol(L + B, L + 2 * B, I);
        L := L + 2 * B;
        Dir := 1;
        Moved := True;
      end;
    until not Moved;
  end;
end;

procedure TRenkoCtrl.EnsureCols;
begin
  if FColsDirty then Rebuild;
end;

function TRenkoCtrl.ColCount: Integer;
begin
  EnsureCols;
  Result := FCols.Count;
end;

function TRenkoCtrl.Col(AIndex: Integer): TRenkoCol;
begin
  EnsureCols;
  Result := FCols[AIndex];
end;

function TRenkoCtrl.ColColor(AIndex: Integer): TColor;
begin
  if Col(AIndex).Y1 >= Col(AIndex).Y0 then Result := FUpColor else Result := FDownColor;
end;

function TRenkoCtrl.ColRect(AIndex: Integer): TRectF;
var
  C, H: Single;
  Cl: TRenkoCol;
begin
  Cl := Col(AIndex);
  C := CatCenter(AIndex);
  H := CatBand * FBrickWidth / 200;
  Result := AxisRect(C - H, C + H, ValuePix(Min(Cl.Y0, Cl.Y1)), ValuePix(Max(Cl.Y0, Cl.Y1)));
end;

function TRenkoCtrl.CategoryCount: Integer;
begin
  Result := ColCount;
end;

function TRenkoCtrl.CategoryLabel(AIndex: Integer): string;
begin
  Result := FItems[Col(AIndex).Src].DisplayName;
end;

function TRenkoCtrl.IncludeZero: Boolean;
begin
  Result := False;
end;

procedure TRenkoCtrl.DataRange(out AMin, AMax: Double);
var
  I: Integer;
begin
  AMin := 0;
  AMax := 1;
  for I := 0 to ColCount - 1 do
  begin
    if I = 0 then
    begin
      AMin := Min(Col(I).Y0, Col(I).Y1);
      AMax := Max(Col(I).Y0, Col(I).Y1);
    end
    else
    begin
      AMin := Min(AMin, Min(Col(I).Y0, Col(I).Y1));
      AMax := Max(AMax, Max(Col(I).Y0, Col(I).Y1));
    end;
  end;
end;

procedure TRenkoCtrl.PaintData(ARenderer: TChartRenderer);
var
  I: Integer;
  Rc: TRectF;
  Cl: TColor;
begin
  for I := 0 to ColCount - 1 do
  begin
    Rc := ColRect(I);
    Cl := ColColor(I);
    FillBar(ARenderer, Rc.Left, Rc.Top, Rc.Width, Rc.Height, Cl, ChartStroke(ChartBlend(Cl, clBlack, 0.3), 1));
  end;
end;

procedure TRenkoCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, S: Integer;
  Rc: TRectF;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then S := FSelSub else S := FHoverSub;
    if (S < 0) or (S >= ColCount) then Continue;
    Rc := ColRect(S);
    ARenderer.Rectangle(Rc.Left - 2, Rc.Top - 2, Rc.Width + 4, Rc.Height + 4, NoFill, ChartStroke(ColorSelection, 2.5));
  end;
end;

function TRenkoCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  A, B: Double;
  S: Integer;
  Cl: TRenkoCol;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  if ColCount = 0 then Exit;
  PointToData(AX, AY, A, B);
  S := Round(A);
  if (S < 0) or (S >= ColCount) then Exit;
  Cl := Col(S);
  if (B < Min(Cl.Y0, Cl.Y1)) or (B > Max(Cl.Y0, Cl.Y1)) then Exit;
  AIdx := Cl.Src;
  ASub := S;
  Result := True;
end;

{ la legende donne le sens des couleurs (hausse / baisse), pas une ligne par cours }
function TRenkoCtrl.LegendHasItems: Boolean;
begin
  Result := False;
end;

procedure TRenkoCtrl.CollectNotes(var ANotes: TArray<TChartNote>);
begin
  AddNote(ANotes, 'Hausse', ColorIncrease, nkBand);
  AddNote(ANotes, 'Baisse', ColorDecrease, nkBand);
end;

function TRenkoCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatValue(Col(ASub).Y0) + ' > ' + FormatValue(Col(ASub).Y1);
end;

end.
