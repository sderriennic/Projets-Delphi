{******************************************************************************
 * Dergen.Chart.Sequence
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
unit Dergen.Chart.Sequence;

{ TSequenceCtrl - diagramme de sequence (Delphi 10.2) base sur Dergen.Chart.Struct / TGraphChart
  Items : participants (acteurs, services), chacun avec sa ligne de vie
  Links : messages, dans l'ordre chronologique de la collection (AddLink(AFrom, ATo, 1, 'login()'))
          Weight > 0 : appel (trait plein) ; Weight <= 0 : retour / reponse (trait pointille)
          FromIndex = ToIndex : auto-message (boucle sur la ligne de vie)
  Orientation : coVertical (defaut : participants en haut, le temps descend) ou coHorizontal (participants a
                gauche, le temps va de gauche a droite ; augmenter MessageSpacing si les libelles se chevauchent)
  Les proprietes d'angle du socle ne sont pas utilisees (non republiees) }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Dergen.Chart.Base, Dergen.Chart.Render, Dergen.Chart.Struct;

type
  TSequenceItem = class(TChartItem)
  public
    constructor Create(ACollection: TCollection); override;
  end;

  TSequenceItems = class(TChartItems)
  private
    function GetItem(AIndex: Integer): TSequenceItem;
    procedure SetItem(AIndex: Integer; AValue: TSequenceItem);
  public
    constructor Create(AOwner: TPersistent); reintroduce;
    function Add: TSequenceItem;
    property Items[Index: Integer]: TSequenceItem read GetItem write SetItem; default;
  end;

  TSequenceCtrl = class(TGraphChart)
  private
    FItems: TSequenceItems;
    FBoxWidth, FBoxHeight, FSpacing: Integer;
    FShowNumbers, FDirty: Boolean;
    FOrientation: TChartOrientation;
    FPlot: TRectF;
    FRank: TArray<Integer>;          // participant -> rang d'affichage (-1 si masque)
    FRankCount: Integer;
    FRowH, FBoxW, FBoxHt: Single;
    procedure SetItems(AValue: TSequenceItems);
    procedure SetBoxWidth(AValue: Integer);
    procedure SetBoxHeight(AValue: Integer);
    procedure SetSpacing(AValue: Integer);
    procedure SetShowNumbers(AValue: Boolean);
    procedure SetOrientation(AValue: TChartOrientation);
    procedure EnsureGraph;
    function ScreenPt(AAcross, ATime: Single): TPointF;
    function LifeAt(AIndex: Integer): Single;
    function MsgAt(AK: Integer): Single;
    function TimeStart: Single;
    function MsgUsed(AK: Integer): Boolean;
    function MsgColor(AK: Integer): TColor;
    function MsgNumber(AK: Integer): Integer;
    function HeaderRect(AIndex: Integer): TRectF;
    procedure DrawMessage(ARenderer: TChartRenderer; AK: Integer; AWidth: Single);
  protected
    function ItemsCollection: TCollection; override;
    procedure DoLayout; override;
    procedure ItemsChanged; override;
    procedure LinksChanged; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure PaintDynamic(ARenderer: TChartRenderer); override;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; override;
    function HoverText(AIdx, ASub: Integer): string; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function AddItem(const ACaption: string; AColor: TColor = clNone): TSequenceItem;
    { message : AReply = True pour un retour (trait pointille) }
    function AddMessage(AFrom, ATo: Integer; const ACaption: string;
      AReply: Boolean = False): TChartLink;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
  published
    property Items: TSequenceItems read FItems write SetItems;
    property BoxWidth: Integer read FBoxWidth write SetBoxWidth default 120;
    property BoxHeight: Integer read FBoxHeight write SetBoxHeight default 30;
    property MessageSpacing: Integer read FSpacing write SetSpacing default 36;
    property ShowNumbers: Boolean read FShowNumbers write SetShowNumbers default False;
    property Orientation: TChartOrientation read FOrientation write SetOrientation default coVertical;
  end;

implementation

const
  LoopW = 30;

{ TSequenceItem }

constructor TSequenceItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := ChartItemColor(Self);
end;

{ TSequenceItems }

constructor TSequenceItems.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TSequenceItem);
end;

function TSequenceItems.Add: TSequenceItem;
begin
  Result := TSequenceItem(inherited Add);
end;

function TSequenceItems.GetItem(AIndex: Integer): TSequenceItem;
begin
  Result := TSequenceItem(inherited GetItem(AIndex));
end;

procedure TSequenceItems.SetItem(AIndex: Integer; AValue: TSequenceItem);
begin
  inherited SetItem(AIndex, AValue);
end;

{ TSequenceCtrl }

constructor TSequenceCtrl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TSequenceItems.Create(Self);
  FBoxWidth := 120;
  FBoxHeight := 30;
  FSpacing := 36;
  FDirty := True;
end;

destructor TSequenceCtrl.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TSequenceCtrl.ItemsCollection: TCollection;
begin
  Result := FItems;
end;

procedure TSequenceCtrl.SetItems(AValue: TSequenceItems);
begin
  FItems.Assign(AValue);
end;

function TSequenceCtrl.AddItem(const ACaption: string; AColor: TColor): TSequenceItem;
begin
  Result := FItems.Add;
  if ACaption <> '' then Result.Caption := ACaption;
  if AColor <> clNone then Result.Color := AColor;
end;

function TSequenceCtrl.AddMessage(AFrom, ATo: Integer; const ACaption: string;
  AReply: Boolean): TChartLink;
begin
  if AReply then
    Result := AddLink(AFrom, ATo, 0, ACaption)
  else
    Result := AddLink(AFrom, ATo, 1, ACaption);
end;

procedure TSequenceCtrl.SetBoxWidth(AValue: Integer);
begin
  FBoxWidth := EnsureRange(AValue, 40, 400);
  FDirty := True;
  Redraw;
end;

procedure TSequenceCtrl.SetBoxHeight(AValue: Integer);
begin
  FBoxHeight := EnsureRange(AValue, 20, 100);
  FDirty := True;
  Redraw;
end;

procedure TSequenceCtrl.SetSpacing(AValue: Integer);
begin
  FSpacing := EnsureRange(AValue, 16, 120);
  FDirty := True;
  Redraw;
end;

procedure TSequenceCtrl.SetShowNumbers(AValue: Boolean);
begin
  FShowNumbers := AValue;
  Redraw;
end;

procedure TSequenceCtrl.SetOrientation(AValue: TChartOrientation);
begin
  FOrientation := AValue;
  FDirty := True;
  FStaticDirty := True;
  Redraw;
end;

procedure TSequenceCtrl.ItemsChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited ItemsChanged;
end;

procedure TSequenceCtrl.LinksChanged;
begin
  FDirty := True;
  FStaticDirty := True;
  inherited LinksChanged;
end;

procedure TSequenceCtrl.DoLayout;
var
  M: Single;
begin
  M := BorderWidth + 8;
  FPlot := RectF(AreaLeft + M, FTitleH + M, AreaRight - M, ClientHeight - M);
  FDirty := True;
end;

{ ---- disposition ---- }

procedure TSequenceCtrl.EnsureGraph;
var
  K, I, Cnt: Integer;
begin
  if not FDirty and (Length(FRank) = FItems.Count) then Exit;
  FDirty := False;
  SetLength(FRank, FItems.Count);
  FRankCount := 0;
  for I := 0 to FItems.Count - 1 do
    if FItems[I].Visible then
    begin
      FRank[I] := FRankCount;
      Inc(FRankCount);
    end
    else
      FRank[I] := -1;
  Cnt := 0;
  for K := 0 to Links.Count - 1 do
    if MsgUsed(K) then Inc(Cnt);
  if FOrientation = coVertical then
  begin
    FBoxW := Max(Min(Double(FBoxWidth), Double(FPlot.Width / Max(FRankCount, 1) - 10)), 30.0);
    FBoxHt := FBoxHeight;
    FRowH := FSpacing;
    if Cnt > 0 then
      FRowH := Min(Double(FSpacing), Double((FPlot.Height - FBoxHt - 24) / Cnt));
  end
  else
  begin
    FBoxW := Max(Min(Double(FBoxWidth), Double(FPlot.Width * 0.3)), 30.0);
    FBoxHt := Max(Min(Double(FBoxHeight), Double(FPlot.Height / Max(FRankCount, 1) - 6)), 14.0);
    FRowH := FSpacing * 3;
    if Cnt > 0 then
      FRowH := Min(Double(FSpacing * 3), Double((FPlot.Width - FBoxW - 24) / Cnt));
  end;
end;

{ (position sur l'axe des participants, position dans le temps) -> point ecran }
function TSequenceCtrl.ScreenPt(AAcross, ATime: Single): TPointF;
begin
  if FOrientation = coVertical then Result := PointF(AAcross, ATime) else Result := PointF(ATime, AAcross);
end;

{ position de la ligne de vie sur l'axe des participants }
function TSequenceCtrl.LifeAt(AIndex: Integer): Single;
begin
  if FOrientation = coVertical then
    Result := FPlot.Left + (FRank[AIndex] + 0.5) * FPlot.Width / Max(FRankCount, 1)
  else
    Result := FPlot.Top + (FRank[AIndex] + 0.5) * FPlot.Height / Max(FRankCount, 1);
end;

{ debut de la zone des messages dans le temps (apres les en-tetes) }
function TSequenceCtrl.TimeStart: Single;
begin
  if FOrientation = coVertical then Result := FPlot.Top + FBoxHt + 18 else Result := FPlot.Left + FBoxW + 18;
end;

function TSequenceCtrl.MsgUsed(AK: Integer): Boolean;
begin
  Result := LinkValid(Links[AK]) and Links[AK].Visible and FItems[Links[AK].FromIndex].Visible and
    FItems[Links[AK].ToIndex].Visible;
end;

{ rang chronologique (1, 2, 3...) du message K parmi les messages affiches }
function TSequenceCtrl.MsgNumber(AK: Integer): Integer;
var
  J: Integer;
begin
  Result := 0;
  for J := 0 to AK do
    if MsgUsed(J) then Inc(Result);
end;

function TSequenceCtrl.MsgAt(AK: Integer): Single;
begin
  Result := TimeStart + (MsgNumber(AK) - 0.5) * FRowH;
end;

function TSequenceCtrl.MsgColor(AK: Integer): TColor;
begin
  if Links[AK].Color <> clNone then
    Result := Links[AK].Color
  else
    Result := FItems[Links[AK].FromIndex].Color;
end;

function TSequenceCtrl.HeaderRect(AIndex: Integer): TRectF;
var
  C: TPointF;
begin
  if FOrientation = coVertical then
    C := PointF(LifeAt(AIndex), FPlot.Top + FBoxHt / 2)
  else
    C := PointF(FPlot.Left + FBoxW / 2, LifeAt(AIndex));
  Result := RectF(C.X - FBoxW / 2, C.Y - FBoxHt / 2, C.X + FBoxW / 2, C.Y + FBoxHt / 2);
end;

{ ---- dessin ---- }

procedure TSequenceCtrl.DrawMessage(ARenderer: TChartRenderer; AK: Integer; AWidth: Single);
var
  U1, U2, V, Dir, LW: Single;
  Col: TColor;
  Txt: string;
  Dash: TChartDash;
  TH: Integer;
  Loop: array[0..3] of TPointF;
  A, B, P: TPointF;
begin
  U1 := LifeAt(Links[AK].FromIndex);
  U2 := LifeAt(Links[AK].ToIndex);
  V := MsgAt(AK);
  Col := MsgColor(AK);
  if Links[AK].Weight > 0 then Dash := cdSolid else Dash := cdDash;
  Txt := Links[AK].Caption;
  if FShowNumbers then Txt := IntToStr(MsgNumber(AK)) + '. ' + Txt;
  TH := ARenderer.TextHeight('Ag', Font);
  if Links[AK].FromIndex = Links[AK].ToIndex then
  begin
    if FOrientation = coVertical then
      LW := Min(Double(LoopW), Double(FPlot.Width / Max(FRankCount, 1) / 2 - 4))
    else
      LW := Min(Double(LoopW), Double(FPlot.Height / Max(FRankCount, 1) / 2 - 4));
    Loop[0] := ScreenPt(U1, V - 7);
    Loop[1] := ScreenPt(U1 + LW, V - 7);
    Loop[2] := ScreenPt(U1 + LW, V + 7);
    Loop[3] := ScreenPt(U1 + 2, V + 7);
    ARenderer.Polyline(Loop, ChartStroke(Col, AWidth, 255, Dash));
    P := ScreenPt(U1, V + 7);
    if FOrientation = coVertical then
      ArrowHead(ARenderer, P.X, P.Y, -1, 0, 8, Col)
    else
      ArrowHead(ARenderer, P.X, P.Y, 0, -1, 8, Col);
    if ShowItemLabels and (Txt <> '') then
    begin
      if FOrientation = coVertical then
        ARenderer.LabelText(U1 + LW + 4, V - TH / 2, Txt, Font, Font.Color)
      else
        ARenderer.LabelText(V + 11, U1 + LW - TH / 2, Txt, Font, Font.Color);
    end;
    Exit;
  end;
  if U2 >= U1 then Dir := 1 else Dir := -1;
  A := ScreenPt(U1, V);
  B := ScreenPt(U2 - Dir * 2, V);
  ARenderer.Line(A.X, A.Y, B.X, B.Y, ChartStroke(Col, AWidth, 255, Dash));
  P := ScreenPt(U2, V);
  if FOrientation = coVertical then
    ArrowHead(ARenderer, P.X, P.Y, Dir, 0, 9, Col)
  else
    ArrowHead(ARenderer, P.X, P.Y, 0, Dir, 9, Col);
  if ShowItemLabels and (Txt <> '') then
  begin
    if FOrientation = coVertical then
      ARenderer.LabelText((U1 + U2) / 2 - ARenderer.TextWidth(Txt, Font) / 2, V - TH - 3, Txt, Font, Font.Color)
    else
      ARenderer.LabelText(V + 5, (U1 + U2) / 2 - TH / 2, Txt, Font, Font.Color);
  end;
end;

procedure TSequenceCtrl.PaintStatic(ARenderer: TChartRenderer);
var
  I, K, TH: Integer;
  B: TRectF;
  Col: TColor;
  Cap: string;
begin
  ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, BackFill, NoStroke);
  EnsureGraph;
  if FRankCount = 0 then Exit;
  TH := ARenderer.TextHeight('Ag', Font);
  { lignes de vie }
  for I := 0 to FItems.Count - 1 do
    if FRank[I] >= 0 then
    begin
      if FOrientation = coVertical then
        ARenderer.Line(LifeAt(I), FPlot.Top + FBoxHt, LifeAt(I), FPlot.Bottom,
          ChartStroke(ColorGrid, 1.5, 255, cdDash))
      else
        ARenderer.Line(FPlot.Left + FBoxW, LifeAt(I), FPlot.Right, LifeAt(I),
          ChartStroke(ColorGrid, 1.5, 255, cdDash));
    end;
  for K := 0 to Links.Count - 1 do
    if MsgUsed(K) then DrawMessage(ARenderer, K, 1.6);
  { en-tetes par-dessus }
  for I := 0 to FItems.Count - 1 do
  begin
    if FRank[I] < 0 then Continue;
    B := HeaderRect(I);
    Col := FItems[I].Color;
    ARenderer.RoundRect(B.Left, B.Top, B.Width, B.Height, 6, ChartFill(Col),
      ChartStroke(ChartBlend(Col, clBlack, 0.3), 1));
    if ShowItemLabels then
    begin
      Cap := SplitLines(ARenderer, FItems[I].DisplayName, B.Width - 8, 1)[0];
      ARenderer.Text((B.Left + B.Right) / 2 - ARenderer.TextWidth(Cap, Font) / 2, (B.Top + B.Bottom) / 2 - TH / 2,
        Cap, Font, TextOn(Col));
    end;
  end;
  if BorderWidth > 0 then
    ARenderer.Rectangle(FPlot.Left, FPlot.Top, FPlot.Width, FPlot.Height, NoFill,
      ChartStroke(ColorBorder, BorderWidth));
end;

procedure TSequenceCtrl.PaintDynamic(ARenderer: TChartRenderer);
var
  K, Idx, Sub: Integer;
  B: TRectF;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then
    begin
      Idx := FSelIdx;
      Sub := FSelSub;
    end
    else
    begin
      Idx := FHoverIdx;
      Sub := FHoverSub;
    end;
    if (Idx < 0) or (Idx >= Length(FRank)) or (FRank[Idx] < 0) then Continue;
    if Sub > 0 then
    begin
      if (Sub - 1 < Links.Count) and MsgUsed(Sub - 1) then DrawMessage(ARenderer, Sub - 1, 3.2);
    end
    else
    begin
      B := HeaderRect(Idx);
      ARenderer.RoundRect(B.Left - 1, B.Top - 1, B.Width + 2, B.Height + 2, 6, NoFill,
        ChartStroke(ColorSelection, 2.5));
    end;
  end;
end;

{ ---- survol ---- }

function TSequenceCtrl.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
var
  I, K: Integer;
  B: TRectF;
  U1, U2, Vk, PU, PV: Single;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
  EnsureGraph;
  for I := 0 to FItems.Count - 1 do
  begin
    if FRank[I] < 0 then Continue;
    B := HeaderRect(I);
    if (AX >= B.Left) and (AX <= B.Right) and (AY >= B.Top) and (AY <= B.Bottom) then
    begin
      AIdx := I;
      ASub := 0;
      Result := True;
      Exit;
    end;
  end;
  for K := 0 to Links.Count - 1 do
  begin
    if not MsgUsed(K) then Continue;
    Vk := MsgAt(K);
    U1 := LifeAt(Links[K].FromIndex);
    U2 := LifeAt(Links[K].ToIndex);
    if Links[K].FromIndex = Links[K].ToIndex then U2 := U1 + LoopW;
    if FOrientation = coVertical then
    begin
      PU := AX;
      PV := AY;
    end
    else
    begin
      PU := AY;
      PV := AX;
    end;
    if (Abs(PV - Vk) <= 7) and (PU >= Min(U1, U2) - 2) and (PU <= Max(U1, U2) + 2) then
    begin
      AIdx := Links[K].FromIndex;
      ASub := K + 1;
      Result := True;
      Exit;
    end;
  end;
end;

function TSequenceCtrl.HoverText(AIdx, ASub: Integer): string;
var
  K: Integer;
begin
  if ASub > 0 then
  begin
    K := ASub - 1;
    Result := FItems[Links[K].FromIndex].DisplayName + ' -> ' + FItems[Links[K].ToIndex].DisplayName;
    if Links[K].Caption <> '' then Result := Result + ' : ' + Links[K].Caption;
  end
  else
    Result := FItems[AIdx].DisplayName;
end;

function TSequenceCtrl.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := (AX - FPlot.Left) / Max(FPlot.Width, 1);
  AB := (AY - FPlot.Top) / Max(FPlot.Height, 1);
  Result := (AA >= 0) and (AA <= 1) and (AB >= 0) and (AB <= 1);
end;

end.
