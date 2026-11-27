{******************************************************************************
 * Dergen.Chart.WordCloud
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
unit Dergen.Chart.WordCloud;

{ TWordCloudCtrl - nuage de mots (Delphi 10.2), base sur Dergen.Chart.Base
  Items : un mot par element (Caption = mot, Value >= 0 = poids) ; AddItem(AValue, ACaption, AColor)
  La taille du mot est proportionnelle a son poids, entre MinFontSize et MaxFontSize.
  Placement deterministe : les mots, du plus lourd au plus leger, sont poses en spirale depuis le centre ;
  un mot qui ne trouve pas de place est reduit (jusqu'a 3 fois) puis omis.
  Mots toujours ecrits a l'horizontale (pas de propriete Orientation)
  Survol : Idx = mot, Sub = 0 ; ShowLegend est faux par defaut }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render;

type
  TWordCloudItem = class(TChartItem)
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

  TWordCloudItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TWordCloudItem;
    procedure SetItem(AIndex: Integer; AValue: TWordCloudItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TWordCloudItem;
    property Items[Index: Integer]: TWordCloudItem read GetItem write SetItem; default;
  end;

  TWordPlace = record
    X, Y, W, H: Single;
    Size: Integer;
    Placed: Boolean;
  end;

  TWordCloudCtrl = class(TChartBase)
  private
    FItems: TWordCloudItems;
    FMinFont, FMaxFont: Integer;
    FWork: TFont;
    FPlace: array of TWordPlace;
    FL, FT, FRt, FB, FCx, FCy, FAspect: Single;
    procedure SetItems(AValue: TWordCloudItems);
    procedure SetMinFont(AValue: Integer);
    procedure SetMaxFont(AValue: Integer);
    function Overlaps(AX, AY, AW, AH: Single): Boolean;
    function FindSpot(AW, AH: Single; out AX, AY: Single): Boolean;
    procedure PlaceWords(ARenderer: TChartRenderer);
  protected
    function ItemsCollection: TCollection; override;
    procedure ItemsChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(AValue: Double; const ACaption: string = ''; AColor: TColor = clNone): TWordCloudItem;
  published
    property Items: TWordCloudItems read FItems write SetItems;
    property MinFontSize: Integer read FMinFont write SetMinFont default 10;
    property MaxFontSize: Integer read FMaxFont write SetMaxFont default 48;
  end;

implementation

{ TWordCloudItem }

constructor TWordCloudItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

procedure TWordCloudItem.Assign(ASource: TPersistent);
begin
  if ASource is TWordCloudItem then
    FValue := TWordCloudItem(ASource).FValue;
  inherited Assign(ASource);
end;

procedure TWordCloudItem.ClearData;
begin
  FValue := 0;
  Changed(False);
end;

function TWordCloudItem.DataCount: Integer;
begin
  Result := 1;
end;

procedure TWordCloudItem.SetValue(const AValue: Double);
begin
  FValue := Max(AValue, 0);
  Changed(False);
end;

{ TWordCloudItems }

constructor TWordCloudItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TWordCloudItem);
end;

function TWordCloudItems.Add: TWordCloudItem;
begin
  Result := TWordCloudItem(inherited Add);
end;

function TWordCloudItems.GetItem(AIndex: Integer): TWordCloudItem;
begin
  Result := TWordCloudItem(inherited GetItem(AIndex));
end;

procedure TWordCloudItems.SetItem(AIndex: Integer; AValue: TWordCloudItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TWordCloudCtrl }

constructor TWordCloudCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TWordCloudItems.Create(Self);
  FWork := TFont.Create;
  FMinFont := 10;
  FMaxFont := 48;
  ShowLegend := False;
  Width := 400;
  Height := 300;
end;

destructor TWordCloudCtrl.Destroy;
begin
  FWork.Free;
  FItems.Free;
  inherited Destroy;
end;

function TWordCloudCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TWordCloudCtrl.ItemsChanged;
begin
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TWordCloudCtrl.SetItems(AValue: TWordCloudItems);
begin
  FItems.Assign(AValue);
end;

function TWordCloudCtrl.AddItem(AValue: Double; const ACaption: string; AColor: TColor): TWordCloudItem;
begin
  Result := FItems.Add;
  Result.Value := AValue;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

procedure TWordCloudCtrl.SetMinFont(AValue: Integer);
begin
  FMinFont := EnsureRange(AValue, 6, 200);
  FStaticDirty := True;
  Redraw;
end;

procedure TWordCloudCtrl.SetMaxFont(AValue: Integer);
begin
  FMaxFont := EnsureRange(AValue, 6, 200);
  FStaticDirty := True;
  Redraw;
end;

function TWordCloudCtrl.Overlaps(AX, AY, AW, AH: Single): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(FPlace) do
    if FPlace[I].Placed and (AX < FPlace[I].X + FPlace[I].W + 2) and (AX + AW + 2 > FPlace[I].X) and
      (AY < FPlace[I].Y + FPlace[I].H + 2) and (AY + AH + 2 > FPlace[I].Y) then
    begin
      Result := True;
      Exit;
    end;
end;

{ spirale d'Archimede depuis le centre (pas d'environ 3 px), etiree a la forme de la zone }
function TWordCloudCtrl.FindSpot(AW, AH: Single; out AX, AY: Single): Boolean;
const
  Pitch = 1.6;
var
  T, TMax, R: Single;
begin
  Result := False;
  AX := 0;
  AY := 0;
  if (AW > FRt - FL) or (AH > FB - FT) then Exit;
  TMax := (FB - FT) * 0.75 / Pitch;
  T := 0;
  while T <= TMax do
  begin
    R := Pitch * T;
    AX := FCx + R * FAspect * Cos(T) - AW / 2;
    AY := FCy + R * Sin(T) - AH / 2;
    if (AX >= FL) and (AY >= FT) and (AX + AW <= FRt) and (AY + AH <= FB) and not Overlaps(AX, AY, AW, AH) then
    begin
      Result := True;
      Exit;
    end;
    T := T + Min(0.3, 3 / Max(R, 15));
  end;
end;

procedure TWordCloudCtrl.PlaceWords(ARenderer: TChartRenderer);
var
  Order: TArray<Integer>;
  N, I, J, K, Tmp, S, Attempt: Integer;
  VMin, VMax, W, H, X, Y: Single;
begin
  SetLength(FPlace, FItems.Count);
  for I := 0 to High(FPlace) do
    FPlace[I].Placed := False;
  SetLength(Order, FItems.Count);
  N := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible and (FItems[I].Value > 0) then
    begin
      Order[N] := I;
      Inc(N);
    end;
  SetLength(Order, N);
  if N = 0 then Exit;
  { tri decroissant sur le poids (insertion : stable et suffisant) }
  for I := 1 to N - 1 do
  begin
    Tmp := Order[I];
    J := I - 1;
    while (J >= 0) and (FItems[Order[J]].Value < FItems[Tmp].Value) do
    begin
      Order[J + 1] := Order[J];
      Dec(J);
    end;
    Order[J + 1] := Tmp;
  end;
  VMax := FItems[Order[0]].Value;
  VMin := FItems[Order[N - 1]].Value;
  FL := AreaLeft + 4;
  FRt := AreaRight - 4;
  FT := FTitleH + 4;
  FB := ClientHeight - 6;
  FCx := (FL + FRt) / 2;
  FCy := (FT + FB) / 2;
  FAspect := (FRt - FL) / Max(FB - FT, 1);
  FWork.Assign(Font);
  for K := 0 to N - 1 do
  begin
    I := Order[K];
    if VMax > VMin then
      S := Round(FMinFont + (Max(FMaxFont, FMinFont) - FMinFont) * (FItems[I].Value - VMin) / (VMax - VMin))
    else
      S := Max(FMaxFont, FMinFont);
    for Attempt := 0 to 3 do
    begin
      FWork.Size := Max(S, 6);
      W := ARenderer.TextWidth(FItems[I].DisplayName, FWork) + 4;
      H := ARenderer.TextHeight(FItems[I].DisplayName, FWork) + 2;
      if FindSpot(W, H, X, Y) then
      begin
        FPlace[I].X := X;
        FPlace[I].Y := Y;
        FPlace[I].W := W;
        FPlace[I].H := H;
        FPlace[I].Size := Max(S, 6);
        FPlace[I].Placed := True;
        Break;
      end;
      S := Round(S * 0.8);
    end;
  end;
end;

procedure TWordCloudCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I: Integer;
begin
  inherited PaintStatic(ARenderer);
  PlaceWords(ARenderer);
  for I := 0 to High(FPlace) do
  begin
    if not FPlace[I].Placed then Continue;
    FWork.Size := FPlace[I].Size;
    ARenderer.Text(FPlace[I].X + 2, FPlace[I].Y + 1, FItems[I].DisplayName, FWork, FItems[I].Color);
  end;
end;

procedure TWordCloudCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  M, G: Integer;
begin
  for M := 0 to 1 do
  begin
    if M = 0 then G := FSelIdx else G := FHoverIdx;
    if (G < 0) or (G > High(FPlace)) or not FPlace[G].Placed then Continue;
    ARenderer.Rectangle(FPlace[G].X, FPlace[G].Y, FPlace[G].W, FPlace[G].H, NoFill,
      ChartStroke(ColorSelection, 2));
  end;
end;

function TWordCloudCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I: Integer;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  for I := High(FPlace) downto 0 do
    if FPlace[I].Placed and (AX >= FPlace[I].X) and (AX <= FPlace[I].X + FPlace[I].W) and
      (AY >= FPlace[I].Y) and (AY <= FPlace[I].Y + FPlace[I].H) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
end;

function TWordCloudCtrl.HoverText(AIdx, ASub: Integer): string;
begin
  Result := FItems[AIdx].DisplayName + ' : ' + FormatFloat('0.##', FItems[AIdx].Value);
end;

end.
