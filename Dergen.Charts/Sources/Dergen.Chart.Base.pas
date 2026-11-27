{******************************************************************************
 * Dergen.Chart.Base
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
unit Dergen.Chart.Base;

{ Socle commun des composants graphiques (Delphi 10.2)
  TChartBase  : titre, couleurs, legende, survol/selection, export ; AUCUN dessin direct :
                tout passe par TChartRenderer (Dergen.Chart.Render), moteur choisi par RenderStyle
  TRadialChart: base des graphiques radiaux (TRadarCtrl, TPolarCtrl)

  CONVENTION D'API COMMUNE (tous les composants)
    Donnees   : Items, AddItem, ClearItems, DeleteItem, ItemCount, ItemAt, SelectedItem, SelectedIndex
    AddItem   : parametres de donnees d'abord, puis ACaption: string = '', puis AColor: TColor = clNone
    Item      : ClearData, DataCount, AddData(...), Data[I]  (donnees internes d'un element)
    Mise a jour: BeginUpdate / EndUpdate
    Conversion: PointToData(X, Y, out A, out B)
    Export    : ExportImage(fichier .png/.bmp), CopyToClipboard
    Evenements: OnItemClick, OnItemHover (Item, SubIndex), OnChartClick (A, B)
    Apparence : Title, TitleFont, BorderWidth, ShowTicks, DashedGrid, ShowItemLabels,
                ShowHoverInfo, ShowLegend, LegendPosition, Color*, }

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math, System.Types,
  System.Generics.Collections, System.TypInfo, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.ExtCtrls,
  Vcl.Printers, Dergen.Chart.Render, Dergen.Chart.Animation, Dergen.Chart.Export, Dergen.Chart.Palette;

type
  TChartLegendPos = (lpTopRight, lpTopLeft, lpBottomRight, lpBottomLeft);
  { repere propre au diagramme (mediane, cible, plages...) : presente dans la legende, dans une zone
    "Reperes" separee des donnees de l'utilisateur }
  TChartNoteKind = (nkLine, nkBand);
  TChartNote = record
    Caption: string;
    Color: TColor;
    Kind: TChartNoteKind;
  end;
  TChartAngleLabels = (alNone, alDegrees, alRadians, alCompass);
  TChartDirection = (cdClockwise, cdCounterClockwise);
  { coVertical : axe principal vertical (ex. categories en X, valeurs en Y) ; coHorizontal : l'inverse }
  TChartOrientation = (coVertical, coHorizontal);

  { themes : couleurs de fond/grille/bordure/selection/texte + palette de 8 couleurs de series }
  TChartTheme = (ctLight, ctDark, ctPastel, ctMono, ctColorBlind);

  TChartBase = class;

  TChartItem = class(TCollectionItem)
  protected
    FCaption: string;
    FColor: TColor;
    FVisible: Boolean;
    FTag: Integer;
    procedure SetCaption(const AValue: string);
    procedure SetColor(AValue: TColor);
    procedure SetVisible(AValue: Boolean);
    function GetDisplayName: string; override;
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure ClearData; virtual;
    function DataCount: Integer; virtual;
  published
    property Caption: string read FCaption write SetCaption;
    property Color: TColor read FColor write SetColor;
    property Visible: Boolean read FVisible write SetVisible default True;
    property Tag: Integer read FTag write FTag default 0;
  end;

  TChartItems = class(TOwnedCollection)
  protected
    procedure Update(AItem: TCollectionItem); override;
  end;

  TChartItemEvent = procedure(ASender: TObject; AItem: TChartItem; ASubIndex: Integer) of object;
  TChartClickEvent = procedure(ASender: TObject; AA, AB: Double) of object;
  { info-bulle personnalisable : modifier AText (vide = pas d'info-bulle) }
  { description du type de diagramme : aucune, sous le titre (dans le dessin) ou en info-bulle du controle }
  TChartDescriptionMode = (dmNone, dmCanvas, dmHint);
  TChartHintEvent = procedure(ASender: TObject; AItem: TChartItem; ASubIndex: Integer;
    var AText: string) of object;

  TChartBase = class(TCustomControl)
  private
    FUpdateCount: Integer;
    FTitle: string;
    FTitleFont: TFont;
    FBorderWidth: Integer;
    FCols: array[0..4] of TColor;
    FFlags: array[0..4] of Boolean;
    FLegendPos: TChartLegendPos;
    FRenderStyle: TChartRenderStyle;
    FTransparent, FTransparentLabels, FLabelFrame, FItemGradient: Boolean;
    FDescMode: TChartDescriptionMode;
    FDescription, FLastEngine: string;
    FOnEngineChanged: TNotifyEvent;
    FTheme: TChartTheme;
    FPaletteName: string;
    FLegendColor: TColor;
    FCustomPal: TArray<TColor>;
    FBackdrop, FBackdropNew: TBitmap;
    FOnItemClick, FOnItemHover: TChartItemEvent;
    FOnChartClick: TChartClickEvent;
    FOnGetHint: TChartHintEvent;
    FOnSelectionChange: TNotifyEvent;
    FMultiSelect, FAnimate: Boolean;
    FAnimMs: Integer;
    FFade: TChartCrossFade;
    FSelection: TList<Integer>;
    procedure SetAnimate(AValue: Boolean);
    procedure SelectItem(AIdx: Integer; AToggle: Boolean);
    function GetSelectionCount: Integer;
    function GetChartColor(AIndex: Integer): TColor;
    procedure SetChartColor(AIndex: Integer; AValue: TColor);
    function GetFlag(AIndex: Integer): Boolean;
    procedure SetFlag(AIndex: Integer; AValue: Boolean);
    procedure SetTitle(const AValue: string);
    procedure SetTitleFont(AValue: TFont);
    procedure SetBorderWidth(AValue: Integer);
    procedure SetLegendPos(AValue: TChartLegendPos);
    procedure SetRenderStyle(AValue: TChartRenderStyle);
    procedure SetTransparent(AValue: Boolean);
    procedure SetTransparentLabels(AValue: Boolean);
    procedure SetLabelFrame(AValue: Boolean);
    procedure SetItemGradient(AValue: Boolean);
    procedure SetLegendColor(AValue: TColor);
    procedure SetDescriptionMode(AValue: TChartDescriptionMode);
    procedure SetDescription(const AValue: string);
    function GetDescription: string;
    function StoreDescription: Boolean;
    procedure SetTheme(AValue: TChartTheme);
    procedure SetPaletteName(const AValue: string);
    function SnapshotColors: TArray<TColor>;
    procedure RecolorFrom(const AOld: TArray<TColor>);
    procedure PaintParentBackground(ADC: HDC);
    procedure UpdateBackdrop;
    procedure SetSelIdx(AValue: Integer);
    procedure TitleFontChanged(ASender: TObject);
    procedure BuildStatic;
    procedure DrawTitle(ARenderer: TChartRenderer);
    procedure DrawLegend(ARenderer: TChartRenderer);
    procedure DrawTooltip(ARenderer: TChartRenderer);
    procedure WMEraseBkgnd(var AMsg: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
    procedure CMFontChanged(var AMsg: TMessage); message CM_FONTCHANGED;
    procedure CMColorChanged(var AMsg: TMessage); message CM_COLORCHANGED;
    procedure WMWindowPosChanged(var AMsg: TWMWindowPosChanged); message WM_WINDOWPOSCHANGED;
  protected
    FRenderer: TChartRenderer;
    FStaticDirty: Boolean;
    FTitleH: Integer;
    { largeur reservee a la legende (0 si masquee) : les composants dessinent entre AreaLeft et AreaRight }
    FLegW: Integer;
    FNoteFont: TFont;
    FMeasureDirty: Boolean;      { largeur de legende / hauteur de titre a remesurer (jamais pendant un simple survol) }
    FTitleBaseH: Integer;
    FLinkOpacity: Integer;       { propose aux composants a liens : a publier avec 'property LinkOpacity default N' }
    FHoverIdx, FHoverSub, FSelIdx, FSelSub: Integer;
    FMouse: TPoint;
    { rectangle plein d'un element : degrade clair -> fonce si ItemGradient, sinon aplat }
    procedure FillBar(ARenderer: TChartRenderer; AX, AY, AW, AH: Single; AColor: TColor;
      const AStroke: TChartStroke; AAlpha: Integer = 255);
    { reflet clair d'un disque de rayon ARad (si ItemGradient) : a appeler apres le disque }
    procedure GlowDot(ARenderer: TChartRenderer; ACX, ACY, ARad: Single; AAlpha: Integer = 255);
    { R.Marker + reflet pour les marqueurs ronds (si ItemGradient) }
    procedure DrawMarker(ARenderer: TChartRenderer; AShape: TChartMarkerShape; AX, AY, ASize: Single;
      AFill, AOutline: TColor; AAlpha: Integer = 255);
    { pointe de fleche en (X, Y), orientee selon le vecteur (DX, DY) }
    procedure ArrowHead(ARenderer: TChartRenderer; AX, AY, ADX, ADY, ASize: Single; AColor: TColor;
      AAlpha: Integer = 255);
    { noir ou blanc selon la luminance du fond AFill }
    function TextOn(AFill: TColor): TColor;
    { coupe S en au plus AMaxLines lignes de largeur <= AMaxW (retour aux espaces, ellipse si trop long) }
    function SplitLines(ARenderer: TChartRenderer; const AText: string; AMaxW: Single;
      AMaxLines: Integer): TArray<string>;
    procedure SetLinkOpacity(AValue: Integer);
    function AreaLeft: Integer;
    function AreaRight: Integer;
    function LegendWidth(ARenderer: TChartRenderer): Integer;
    function ItemsCollection: TCollection; virtual; abstract;
    property LinkOpacity: Integer read FLinkOpacity write SetLinkOpacity;
    { remplissage du fond de la zone de trace : aucun si Transparent }
    function BackFill: TChartFill;
    procedure DoLayout; virtual;
    procedure PaintStatic(ARenderer: TChartRenderer); virtual;
    procedure PaintDynamic(ARenderer: TChartRenderer); virtual;
    { couleur du repere de legende de l'element I (par defaut sa couleur ; a surcharger si le dessin utilise une autre) }
    function LegendSwatch(AIndex: Integer): TColor; virtual;
    { False : la legende ne liste pas les elements (seuls les reperes de CollectNotes sont affiches) }
    function LegendHasItems: Boolean; virtual;
    { reperes du diagramme a expliquer dans la legende (par defaut aucun) }
    procedure CollectNotes(var ANotes: TArray<TChartNote>); virtual;
    procedure AddNote(var ANotes: TArray<TChartNote>; const ACaption: string; AColor: TColor;
      AKind: TChartNoteKind = nkLine);
    procedure BeforeRender; virtual;
    function ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean; virtual;
    function HoverText(AIdx, ASub: Integer): string; virtual;
    procedure ItemsChanged; virtual;
    procedure CalcGeometry;
    procedure Prepare;
    procedure Render;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Invalidate; override;
    procedure BeginUpdate;
    procedure EndUpdate;
    procedure ClearItems; virtual;
    procedure DeleteItem(AIndex: Integer);
    function ItemCount: Integer;
    { element generique par indice (a transtyper vers la classe d'element du composant) }
    function ItemByIndex(AIndex: Integer): TChartItem;
    function IndexOfCaption(const ACaption: string): Integer;
    function FindItem(const ACaption: string): TChartItem;
    function ItemAt(AX, AY: Integer): TChartItem;
    function SelectedItem: TChartItem;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; virtual;
    { force un nouveau calcul de mise en page et un repaint complet }
    procedure Redraw;
    function RenderEngine: string;
    { couleur de serie I (modulo la taille) : couleurs perso (UseColors), sinon palette nommee
      (PaletteName), sinon palette du theme }
    function PaletteColor(AIndex: Integer): TColor;
    { palette perso propre a ce diagramme ; recolore les elements a couleur de palette }
    procedure UseColors(const AColors: array of TColor);
    { retire la palette perso et le nom de palette : retour a la palette du theme }
    procedure ResetPalette;
    { applique un theme meme s'il est deja courant : rend fond, grille, textes et palette du theme
      (remplace les couleurs propres au composant, ex. l'ecran sombre du Radar) }
    procedure UseTheme(ATheme: TChartTheme);
    { applique un theme : couleurs du diagramme + recolore les elements a couleur de palette }
    procedure ApplyTheme(ATheme: TChartTheme);
    { .svg : document vectoriel (sans bibliotheque), sinon image rasterisee }
    procedure ExportImage(const AFileName: string);
    procedure ExportSvg(const AFileName: string);
    procedure CopyToClipboard;
    { export des donnees : proprietes publiees de chaque element, une ligne par element (CSV UTF-8) }
    procedure SaveToStrings(AStrings: TStrings; ADelimiter: Char = ';');
    procedure SaveToCsv(const AFileName: string; ADelimiter: Char = ';');
    { impression : le diagramme est ajuste a la largeur de la page }
    procedure PrintTo(APrinter: TPrinter; const ADocTitle: string = '');
    { selection multiple (MultiSelect) : Ctrl+clic ajoute/retire }
    function IsSelected(AIdx: Integer): Boolean;
    procedure ClearSelection;
    property SelectionCount: Integer read GetSelectionCount;
    property SelectedIndex: Integer read FSelIdx write SetSelIdx;
    property SelectedSubIndex: Integer read FSelSub;
  published
    property Theme: TChartTheme read FTheme write SetTheme default ctLight;
    { nom d'une palette du registre (Dergen.Chart.Palette) ; vide = palette du theme }
    property PaletteName: string read FPaletteName write SetPaletteName;
    property Title: string read FTitle write SetTitle;
    property TitleFont: TFont read FTitleFont write SetTitleFont;
    property BorderWidth: Integer read FBorderWidth write SetBorderWidth;
    property ColorBackCenter: TColor index 0 read GetChartColor write SetChartColor;
    property ColorBackEdge: TColor index 1 read GetChartColor write SetChartColor;
    property ColorGrid: TColor index 2 read GetChartColor write SetChartColor;
    property ColorBorder: TColor index 3 read GetChartColor write SetChartColor;
    property ColorSelection: TColor index 4 read GetChartColor write SetChartColor;
    property ShowTicks: Boolean index 0 read GetFlag write SetFlag;
    property DashedGrid: Boolean index 1 read GetFlag write SetFlag;
    property ShowItemLabels: Boolean index 2 read GetFlag write SetFlag;
    property ShowHoverInfo: Boolean index 3 read GetFlag write SetFlag;
    property ShowLegend: Boolean index 4 read GetFlag write SetFlag;
    property LegendPosition: TChartLegendPos read FLegendPos write SetLegendPos;
    property RenderStyle: TChartRenderStyle read FRenderStyle write SetRenderStyle default rsGDIPlus;
    property Transparent: Boolean read FTransparent write SetTransparent default False;
    property TransparentLabels: Boolean read FTransparentLabels write SetTransparentLabels default False;
    { cartouche optionnel derriere chaque libelle d element (desactive par defaut) ; ne concerne pas la legende }
    property LabelFrame: Boolean read FLabelFrame write SetLabelFrame default False;
    { remplissages en degrade (barres, tuiles, noeuds) pour un rendu epure ; False = aplats }
    property ItemGradient: Boolean read FItemGradient write SetItemGradient default True;
    { fond du cartouche de la legende ; clNone = auto (fond du theme si Transparent, sinon fond du diagramme) }
    property LegendColor: TColor read FLegendColor write SetLegendColor default clNone;
    { role habituel du type de diagramme ; vide = texte par defaut du composant }
    property Description: string read GetDescription write SetDescription stored StoreDescription;
    property DescriptionMode: TChartDescriptionMode read FDescMode write SetDescriptionMode default dmNone;
    { moteur de rendu reellement utilise (repli GDI+ possible) ; declenche apres un changement }
    property OnEngineChanged: TNotifyEvent read FOnEngineChanged write FOnEngineChanged;
    property OnItemClick: TChartItemEvent read FOnItemClick write FOnItemClick;
    property OnItemHover: TChartItemEvent read FOnItemHover write FOnItemHover;
    property OnChartClick: TChartClickEvent read FOnChartClick write FOnChartClick;
    property OnGetHint: TChartHintEvent read FOnGetHint write FOnGetHint;
    property OnSelectionChange: TNotifyEvent read FOnSelectionChange write FOnSelectionChange;
    property MultiSelect: Boolean read FMultiSelect write FMultiSelect default False;
    { fondu enchaine de AnimationMs ms quand les donnees changent }
    property Animate: Boolean read FAnimate write SetAnimate default False;
    property AnimationMs: Integer read FAnimMs write FAnimMs default 300;
    property Align;
    property Anchors;
    property Color;
    property Constraints;
    property Cursor;
    property Enabled;
    property Font;
    property Hint;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property Visible;
    property OnClick;
    property OnContextPopup;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnResize;
  end;

  { Base des graphiques radiaux : echelle radiale, anneaux, rayons, angles }
  TChartBaseClass = class of TChartBase;

  TRadialChart = class(TChartBase)
  private
    FRangeMin, FRangeMax, FAngleStart, FRingLabelAngle: Double;
    FAutoRange, FShowRingLabels: Boolean;
    FRangeUnit, FRangeFormat: string;
    FAngleDir: TChartDirection;
    FAngleLabels: TChartAngleLabels;
    FRingCount, FSpokeCount: Integer;
    procedure SetRangeMin(const AValue: Double);
    procedure SetRangeMax(const AValue: Double);
    procedure SetAngleStart(const AValue: Double);
    procedure SetRingLabelAngle(const AValue: Double);
    procedure SetAutoRange(AValue: Boolean);
    procedure SetShowRingLabels(AValue: Boolean);
    procedure SetRangeUnit(const AValue: string);
    procedure SetRangeFormat(const AValue: string);
    procedure SetAngleDir(AValue: TChartDirection);
    procedure SetAngleLabels(AValue: TChartAngleLabels);
    procedure SetRingCount(AValue: Integer);
    procedure SetSpokeCount(AValue: Integer);
  protected
    FCx, FCy, FR: Single;
    FEffMin, FEffMax: Double;
    procedure DoLayout; override;
    procedure PaintStatic(ARenderer: TChartRenderer); override;
    procedure BeforeRender; override;
    function DataMaxRadius: Double; virtual;
    { cercle exterieur (disque de fond, graduations, bordure) ; False pour les graphiques a grille polygonale }
    function OuterCircle: Boolean; virtual;
    function DirSign: Integer;
    function PolarX(ADeg, ARadius: Double): Single;
    function PolarY(ADeg, ARadius: Double): Single;
    procedure DataToPoint(AAngle, ARadius: Double; out AX, AY: Single);
    function AngleLabelText(AIndex, AN: Integer): string; virtual;
    procedure PaintRings(ARenderer: TChartRenderer; const AStroke: TChartStroke); virtual;
    { rayon ou se trouve la ligne de l'anneau ARing dans la direction ADeg (cercle : FR * ARing / n) }
    function RingLabelRadius(ARing: Integer; ADeg: Double): Single; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    function PointToData(AX, AY: Integer; out AA, AB: Double): Boolean; override;
    property EffectiveRangeMin: Double read FEffMin;
    property EffectiveRangeMax: Double read FEffMax;
  published
    property RangeMin: Double read FRangeMin write SetRangeMin;
    property RangeMax: Double read FRangeMax write SetRangeMax;
    property AutoRange: Boolean read FAutoRange write SetAutoRange;
    property RangeUnit: string read FRangeUnit write SetRangeUnit;
    property RangeFormat: string read FRangeFormat write SetRangeFormat;
    property RingCount: Integer read FRingCount write SetRingCount;
    property ShowRingLabels: Boolean read FShowRingLabels write SetShowRingLabels;
    property RingLabelAngle: Double read FRingLabelAngle write SetRingLabelAngle;
    property SpokeCount: Integer read FSpokeCount write SetSpokeCount;
    property AngleStart: Double read FAngleStart write SetAngleStart;
    property AngleDirection: TChartDirection read FAngleDir write SetAngleDir;
    property AngleLabels: TChartAngleLabels read FAngleLabels write SetAngleLabels;
  end;

{ palette du theme ; au-dela de 8 elements, des variantes distinctes sont generees (ChartPaletteAt) }
function ChartThemePalette(ATheme: TChartTheme; AIndex: Integer): TColor;
{ couleur initiale d'un element : palette du theme du diagramme proprietaire }
function ChartItemColor(AItem: TCollectionItem): TColor;

function Wrap360(AA: Double): Double;
function Blend(AC1, AC2: TColor; AT: Double): TColor;
function NiceCeil(AValue: Double): Double;

implementation

uses
  Dergen.Chart.Render.GDIPlus, Dergen.Chart.Render.SvgDoc;   { moteur par defaut ; les autres moteurs s'enregistrent dans Dergen.Chart.Render }

type
  TThemeDef = record
    Back0, Back1, Grid, Border, Select, Text: TColor;
    Pal: array[0..7] of TColor;
  end;

const
  ThemeDefs: array[TChartTheme] of TThemeDef = (
    (Back0: $00FFFFFF; Back1: $00F4EFEA; Grid: $00C8C8C8; Border: $00808080;
     Select: $0000A0FF; Text: $00505050;
     Pal: ($00B4771F, $000E7FFF, $002CA02C, $002827D6, $00BD6794, $004B568C, $00C277E3, $007F7F7F)),
    (Back0: $002B2B2B; Back1: $001E1E1E; Grid: $00505050; Border: $00707070;
     Select: $0000C0FF; Text: $00D0D0D0;
     Pal: ($00E89B4C, $00429EF5, $006BC85C, $005A5AEB, $00E07FB3, $006C8CC0, $00C88CF0, $00A0A0A0)),
    (Back0: $00FFFFFF; Back1: $00FAF6F2; Grid: $00DCDCDC; Border: $00B0B0B0;
     Select: $0078BBFF; Text: $00606060;
     Pal: ($00E8C7AE, $0078BBFF, $008ADF98, $009698FF, $00D5B0C5, $00949CC4, $00D2B6F7, $00C7C7C7)),
    (Back0: $00FFFFFF; Back1: $00F7EBDE; Grid: $00D0D0D0; Border: $00808080;
     Select: $0000A0FF; Text: $00505050;
     Pal: ($006B3008, $009C5108, $00B57121, $00C69242, $00D6AE6B, $00E1CA9E, $00EFDBC6, $00F7EBDE)),
    (Back0: $00FFFFFF; Back1: $00F4EFEA; Grid: $00C8C8C8; Border: $00808080;
     Select: $0000A0FF; Text: $00505050;
     Pal: ($00009FE6, $00E9B456, $00739E00, $0042E4F0, $00B27200, $00005ED5, $00A779CC, $00999999))
  );

type
  TPersistentCracker = class(TPersistent);

function ChartThemePalette(ATheme: TChartTheme; AIndex: Integer): TColor;
begin
  Result := ChartPaletteAt(ThemeDefs[ATheme].Pal, AIndex);
end;

function ChartItemColor(AItem: TCollectionItem): TColor;
var
  O: TPersistent;
begin
  { remonte la chaine element -> collection -> proprietaire jusqu'au diagramme }
  O := AItem.Collection;
  while (O <> nil) and not (O is TChartBase) do
    O := TPersistentCracker(O).GetOwner;
  if O is TChartBase then
    Result := TChartBase(O).PaletteColor(AItem.Index)
  else
    Result := ChartThemePalette(ctLight, AItem.Index);
end;

function Wrap360(AA: Double): Double;
begin
  Result := AA - 360 * Floor(AA / 360);
end;

function Blend(AC1, AC2: TColor; AT: Double): TColor;
var
  A, B: Cardinal;
begin
  AT := EnsureRange(AT, 0, 1);
  A := ColorToRGB(AC1);
  B := ColorToRGB(AC2);
  Result := RGB(Round(GetRValue(A) + (GetRValue(B) - GetRValue(A)) * AT),
                Round(GetGValue(A) + (GetGValue(B) - GetGValue(A)) * AT),
                Round(GetBValue(A) + (GetBValue(B) - GetBValue(A)) * AT));
end;

function NiceCeil(AValue: Double): Double;
var
  E, F: Double;
begin
  if AValue <= 0 then Exit(1);
  E := Power(10, Floor(Log10(AValue)));
  F := AValue / E;
  if F <= 1 then F := 1
  else if F <= 2 then F := 2
  else if F <= 2.5 then F := 2.5
  else if F <= 5 then F := 5
  else F := 10;
  Result := F * E;
end;

function GCD(AA, AB: Integer): Integer;
var
  T: Integer;
begin
  while AB <> 0 do
  begin
    T := AA mod AB;
    AA := AB;
    AB := T;
  end;
  Result := AA;
end;

{ TChartItem }

constructor TChartItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);
  FColor := clYellow;
  FVisible := True;
end;

procedure TChartItem.Assign(ASource: TPersistent);
begin
  if ASource is TChartItem then
  begin
    FCaption := TChartItem(ASource).FCaption;
    FColor := TChartItem(ASource).FColor;
    FVisible := TChartItem(ASource).FVisible;
    FTag := TChartItem(ASource).FTag;
    Changed(False);
  end
  else
    inherited Assign(ASource);
end;

procedure TChartItem.ClearData;
begin
end;

function TChartItem.DataCount: Integer;
begin
  Result := 0;
end;

function TChartItem.GetDisplayName: string;
begin
  if FCaption <> '' then
    Result := FCaption
  else
    Result := Format('Item %d', [Index]);
end;

procedure TChartItem.SetCaption(const AValue: string);
begin
  FCaption := AValue;
  Changed(False);
end;

procedure TChartItem.SetColor(AValue: TColor);
begin
  FColor := AValue;
  Changed(False);
end;

procedure TChartItem.SetVisible(AValue: Boolean);
begin
  FVisible := AValue;
  Changed(False);
end;

{ TChartItems }

procedure TChartItems.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);
  if GetOwner is TChartBase then
    TChartBase(GetOwner).ItemsChanged;
end;

{ TChartBase }

constructor TChartBase.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  Width := 320;
  Height := 320;
  Color := clWhite;
  Font.Name := 'Segoe UI';
  Font.Size := 8;
  Font.Color := $00505050;
  FNoteFont := TFont.Create;
  FTitleFont := TFont.Create;
  FTitleFont.Assign(Font);
  FTitleFont.Size := 11;
  FTitleFont.Style := [fsBold];
  FTitleFont.OnChange := TitleFontChanged;
  FRenderStyle := rsGDIPlus;
  FRenderer := CreateChartRenderer(FRenderStyle);
  FBorderWidth := 1;
  FCols[0] := $00FFFFFF;
  FCols[1] := $00F4EFEA;
  FCols[2] := $00C8C8C8;
  FCols[3] := $00808080;
  FCols[4] := $0000A0FF;
  FLabelFrame := False;
  FTheme := ctLight;
  FItemGradient := True;
  FLegendColor := clNone;
  FAnimMs := 300;
  FMeasureDirty := True;
  FLinkOpacity := 60;
  FSelection := TList<Integer>.Create;
  FFlags[0] := True;   // ShowTicks
  FFlags[2] := True;   // ShowItemLabels
  FFlags[3] := True;   // ShowHoverInfo
  FLegendPos := lpTopRight;
  FHoverIdx := -1;
  FHoverSub := -1;
  FSelIdx := -1;
  FSelSub := -1;
  FStaticDirty := True;
end;

destructor TChartBase.Destroy;
begin
  FFade.Free;
  FNoteFont.Free;
  FSelection.Free;
  FTitleFont.Free;
  FRenderer.Free;
  FBackdrop.Free;
  FBackdropNew.Free;
  inherited Destroy;
end;

procedure TChartBase.Invalidate;
begin
  if FUpdateCount = 0 then
    inherited Invalidate;
end;

procedure TChartBase.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TChartBase.EndUpdate;
begin
  if FUpdateCount > 0 then Dec(FUpdateCount);
  if FUpdateCount = 0 then Redraw;
end;

procedure TChartBase.Redraw;
begin
  FStaticDirty := True;
  Invalidate;
end;

procedure TChartBase.Resize;
begin
  FStaticDirty := True;
  inherited Resize;
end;

procedure TChartBase.WMEraseBkgnd(var AMsg: TWMEraseBkgnd);
begin
  AMsg.Result := 1;
end;

procedure TChartBase.CMMouseLeave(var AMsg: TMessage);
begin
  inherited;
  if (FHoverIdx <> -1) or (FHoverSub <> -1) then
  begin
    FHoverIdx := -1;
    FHoverSub := -1;
    Invalidate;
  end;
end;

procedure TChartBase.CMFontChanged(var AMsg: TMessage);
begin
  inherited;
  Redraw;
end;

procedure TChartBase.CMColorChanged(var AMsg: TMessage);
begin
  inherited;
  Redraw;
end;

procedure TChartBase.TitleFontChanged(ASender: TObject);
begin
  Redraw;
end;

function TChartBase.GetChartColor(AIndex: Integer): TColor;
begin
  Result := FCols[AIndex];
end;

procedure TChartBase.SetChartColor(AIndex: Integer; AValue: TColor);
begin
  if FCols[AIndex] = AValue then Exit;
  FCols[AIndex] := AValue;
  Redraw;
end;

function TChartBase.GetFlag(AIndex: Integer): Boolean;
begin
  Result := FFlags[AIndex];
end;

procedure TChartBase.SetFlag(AIndex: Integer; AValue: Boolean);
begin
  if FFlags[AIndex] = AValue then Exit;
  FFlags[AIndex] := AValue;
  Redraw;
end;

procedure TChartBase.SetTitle(const AValue: string);
begin
  FTitle := AValue;
  Redraw;
end;

procedure TChartBase.SetTitleFont(AValue: TFont);
begin
  FTitleFont.Assign(AValue);
end;

procedure TChartBase.SetBorderWidth(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 0, 20);
  if AValue = FBorderWidth then Exit;
  FBorderWidth := AValue;
  Redraw;
end;

procedure TChartBase.SetLegendPos(AValue: TChartLegendPos);
begin
  FLegendPos := AValue;
  Redraw;
end;

procedure TChartBase.SetRenderStyle(AValue: TChartRenderStyle);
begin
  if AValue = FRenderStyle then Exit;
  FRenderer.Free;
  FRenderer := nil;
  FRenderStyle := AValue;
  FRenderer := CreateChartRenderer(AValue);
  Redraw;
end;

procedure TChartBase.SetTransparent(AValue: Boolean);
begin
  if AValue = FTransparent then Exit;
  FTransparent := AValue;
  if AValue then
    ControlStyle := ControlStyle - [csOpaque]
  else
    ControlStyle := ControlStyle + [csOpaque];
  if not AValue then
  begin
    FRenderer.SetBackdrop(nil);
    FreeAndNil(FBackdrop);
  end;
  Redraw;
end;

procedure TChartBase.SetLabelFrame(AValue: Boolean);
begin
  FLabelFrame := AValue;
  Invalidate;
end;

function TChartBase.PaletteColor(AIndex: Integer): TColor;
var
  P: TChartPalette;
begin
  P := FCustomPal;
  if (Length(P) = 0) and (FPaletteName <> '') then FindChartPalette(FPaletteName, P);
  if Length(P) > 0 then
    Result := ChartPaletteAt(P, AIndex)
  else
    Result := ChartThemePalette(FTheme, AIndex);
end;

function TChartBase.SnapshotColors: TArray<TColor>;
var
  I: Integer;
begin
  if ItemsCollection = nil then Exit(nil);
  SetLength(Result, ItemsCollection.Count);
  for I := 0 to High(Result) do
    Result[I] := PaletteColor(I);
end;

{ recolore les elements dont la couleur etait celle de l'ancienne palette }
procedure TChartBase.RecolorFrom(const AOld: TArray<TColor>);
var
  I: Integer;
  It: TChartItem;
begin
  BeginUpdate;
  try
    for I := 0 to High(AOld) do
    begin
      if I >= ItemsCollection.Count then Break;
      It := TChartItem(ItemsCollection.Items[I]);
      if It.Color = AOld[I] then It.Color := PaletteColor(I);
    end;
  finally
    EndUpdate;
  end;
  Redraw;
end;

procedure TChartBase.SetPaletteName(const AValue: string);
var
  Old: TArray<TColor>;
begin
  if AValue = FPaletteName then Exit;
  Old := SnapshotColors;
  FPaletteName := AValue;
  RecolorFrom(Old);
end;

procedure TChartBase.UseColors(const AColors: array of TColor);
var
  Old: TArray<TColor>;
  I: Integer;
begin
  Old := SnapshotColors;
  SetLength(FCustomPal, Length(AColors));
  for I := 0 to High(AColors) do
    FCustomPal[I] := AColors[I];
  RecolorFrom(Old);
end;

procedure TChartBase.UseTheme(ATheme: TChartTheme);
begin
  ApplyTheme(ATheme);
end;

procedure TChartBase.ResetPalette;
var
  Old: TArray<TColor>;
begin
  Old := SnapshotColors;
  FCustomPal := nil;
  FPaletteName := '';
  RecolorFrom(Old);
end;

procedure TChartBase.SetTheme(AValue: TChartTheme);
begin
  if AValue = FTheme then Exit;
  ApplyTheme(AValue);
end;

procedure TChartBase.ApplyTheme(ATheme: TChartTheme);
var
  Old: TArray<TColor>;
  D: TThemeDef;
begin
  Old := SnapshotColors;
  FTheme := ATheme;
  D := ThemeDefs[ATheme];
  FCols[0] := D.Back0;
  FCols[1] := D.Back1;
  FCols[2] := D.Grid;
  FCols[3] := D.Border;
  FCols[4] := D.Select;
  Color := D.Back0;
  Font.Color := D.Text;
  FTitleFont.Color := D.Text;
  RecolorFrom(Old);
end;

function TChartBase.IndexOfCaption(const ACaption: string): Integer;
var
  I: Integer;
begin
  for I := 0 to ItemsCollection.Count - 1 do
    if SameText(TChartItem(ItemsCollection.Items[I]).Caption, ACaption) then Exit(I);
  Result := -1;
end;

function TChartBase.FindItem(const ACaption: string): TChartItem;
var
  I: Integer;
begin
  I := IndexOfCaption(ACaption);
  if I < 0 then Result := nil else Result := TChartItem(ItemsCollection.Items[I]);
end;

procedure TChartBase.SetTransparentLabels(AValue: Boolean);
begin
  FTransparentLabels := AValue;
  Invalidate;
end;

function TChartBase.BackFill: TChartFill;
begin
  if FTransparent then Result := NoFill else Result := ChartFill(FCols[0]);
end;

{ peint le fond du parent (et ses controles non fenetres) dans DC, aligne sur ce controle }
procedure TChartBase.PaintParentBackground(ADC: HDC);
var
  Saved: Integer;
  Org: TPoint;
begin
  if Parent = nil then Exit;
  Saved := SaveDC(ADC);
  try
    GetViewportOrgEx(ADC, Org);
    SetViewportOrgEx(ADC, Org.X - Left, Org.Y - Top, nil);
    IntersectClipRect(ADC, 0, 0, Parent.ClientWidth, Parent.ClientHeight);
    Parent.Perform(WM_ERASEBKGND, WPARAM(ADC), 0);
    Parent.Perform(WM_PAINT, WPARAM(ADC), 0);
  finally
    RestoreDC(ADC, Saved);
  end;
end;

{ capture le fond du parent ; le calque statique est reconstruit si ce fond a change }
procedure TChartBase.UpdateBackdrop;
var
  W, H, Y: Integer;
  Same: Boolean;
  Tmp: TBitmap;
begin
  W := Max(ClientWidth, 1);
  H := Max(ClientHeight, 1);
  if FBackdropNew = nil then
  begin
    FBackdropNew := TBitmap.Create;
    FBackdropNew.PixelFormat := pf24bit;
  end;
  FBackdropNew.SetSize(W, H);
  FBackdropNew.Canvas.Brush.Color := Color;
  FBackdropNew.Canvas.FillRect(Rect(0, 0, W, H));
  PaintParentBackground(FBackdropNew.Canvas.Handle);
  Same := Assigned(FBackdrop) and (FBackdrop.Width = W) and (FBackdrop.Height = H);
  if Same then
    for Y := 0 to H - 1 do
      if not CompareMem(FBackdrop.ScanLine[Y], FBackdropNew.ScanLine[Y], W * 3) then
      begin
        Same := False;
        Break;
      end;
  if not Same then
  begin
    Tmp := FBackdrop;
    FBackdrop := FBackdropNew;
    FBackdropNew := Tmp;
    FStaticDirty := True;
  end;
  FRenderer.SetBackdrop(FBackdrop);
end;

procedure TChartBase.WMWindowPosChanged(var AMsg: TWMWindowPosChanged);
begin
  inherited;
  if FTransparent then Invalidate;
end;

procedure TChartBase.SetSelIdx(AValue: Integer);
begin
  FSelIdx := AValue;
  FSelSub := -1;
  Invalidate;
end;

{ ---- API de donnees ---- }

procedure TChartBase.ClearItems;
begin
  FSelIdx := -1;
  FSelSub := -1;
  FHoverIdx := -1;
  FHoverSub := -1;
  ItemsCollection.Clear;
end;

procedure TChartBase.DeleteItem(AIndex: Integer);
begin
  ItemsCollection.Delete(AIndex);
end;

function TChartBase.ItemCount: Integer;
begin
  Result := ItemsCollection.Count;
end;

function TChartBase.ItemByIndex(AIndex: Integer): TChartItem;
begin
  Result := TChartItem(ItemsCollection.Items[AIndex]);
end;

function TChartBase.ItemAt(AX, AY: Integer): TChartItem;
var
  I, S: Integer;
begin
  if ItemHitTest(AX, AY, I, S) then
    Result := TChartItem(ItemsCollection.Items[I])
  else
    Result := nil;
end;

function TChartBase.SelectedItem: TChartItem;
begin
  if (FSelIdx >= 0) and (FSelIdx < ItemsCollection.Count) then
    Result := TChartItem(ItemsCollection.Items[FSelIdx])
  else
    Result := nil;
end;

function TChartBase.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
begin
  AA := 0;
  AB := 0;
  Result := False;
end;

function TChartBase.RenderEngine: string;
begin
  Result := FRenderer.EngineName;
end;

{ ---- selection multiple ---- }

procedure TChartBase.SetLinkOpacity(AValue: Integer);
begin
  FLinkOpacity := EnsureRange(AValue, 5, 100);
  Redraw;
end;

procedure TChartBase.SetAnimate(AValue: Boolean);
begin
  FAnimate := AValue;
  if AValue and (FFade = nil) and not (csDesigning in ComponentState) then
    FFade := TChartCrossFade.Create(Self);
  if not AValue and Assigned(FFade) then FFade.Cancel;
end;

procedure TChartBase.SelectItem(AIdx: Integer; AToggle: Boolean);
var
  P: Integer;
begin
  P := FSelection.IndexOf(AIdx);
  if AToggle then
  begin
    if P >= 0 then FSelection.Delete(P) else FSelection.Add(AIdx);
  end
  else
  begin
    FSelection.Clear;
    FSelection.Add(AIdx);
  end;
  if Assigned(FOnSelectionChange) then FOnSelectionChange(Self);
end;

function TChartBase.IsSelected(AIdx: Integer): Boolean;
begin
  Result := FSelection.IndexOf(AIdx) >= 0;
end;

procedure TChartBase.ClearSelection;
begin
  if FSelection.Count = 0 then Exit;
  FSelection.Clear;
  if Assigned(FOnSelectionChange) then FOnSelectionChange(Self);
  Invalidate;
end;

function TChartBase.GetSelectionCount: Integer;
begin
  Result := FSelection.Count;
end;

{ ---- animation : fondu enchaine entre l'ancienne et la nouvelle image ---- }

{ ---- export des donnees / impression ---- }

procedure TChartBase.SaveToStrings(AStrings: TStrings; ADelimiter: Char);
begin
  ChartItemsToStrings(ItemsCollection, AStrings, ADelimiter);
end;

procedure TChartBase.SaveToCsv(const AFileName: string; ADelimiter: Char);
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    SaveToStrings(L, ADelimiter);
    L.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    L.Free;
  end;
end;

procedure TChartBase.PrintTo(APrinter: TPrinter; const ADocTitle: string);
var
  Bmp: TBitmap;
begin
  Render;
  if not FRenderer.CanPresent then Exit;
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(Max(ClientWidth, 1), Max(ClientHeight, 1));
    FRenderer.Present(Bmp.Canvas);
    if ADocTitle <> '' then
      ChartPrintBitmap(APrinter, Bmp, ADocTitle)
    else
      ChartPrintBitmap(APrinter, Bmp, Title);
  finally
    Bmp.Free;
  end;
end;

procedure TChartBase.ExportImage(const AFileName: string);
begin
  if SameText(ExtractFileExt(AFileName), '.svg') then
  begin
    ExportSvg(AFileName);
    Exit;
  end;
  Render;
  FRenderer.SaveToFile(AFileName);
end;

procedure TChartBase.ExportSvg(const AFileName: string);
var
  Old: TChartRenderer;
  Doc: TChartRendererSvgDoc;
begin
  Old := FRenderer;
  Doc := TChartRendererSvgDoc.Create;
  try
    Doc.IncludeDynamic := False;   { pas d'info-bulle ni de survol dans le fichier }
    FRenderer := Doc;
    FStaticDirty := True;
    Render;
    Doc.SaveToFile(AFileName);
  finally
    FRenderer := Old;
    FStaticDirty := True;
    Doc.Free;
    Invalidate;
  end;
end;

procedure TChartBase.CopyToClipboard;
begin
  Render;
  FRenderer.CopyToClipboard;
end;

{ ---- points d'extension ---- }

procedure TChartBase.DoLayout;
begin
end;

procedure TChartBase.PaintStatic(ARenderer: TChartRenderer);
begin
end;

procedure TChartBase.PaintDynamic(ARenderer: TChartRenderer);
begin
end;

procedure TChartBase.BeforeRender;
begin
end;

function TChartBase.ItemHitTest(AX, AY: Integer; out AIdx, ASub: Integer): Boolean;
begin
  AIdx := -1;
  ASub := -1;
  Result := False;
end;

function TChartBase.HoverText(AIdx, ASub: Integer): string;
begin
  Result := TChartItem(ItemsCollection.Items[AIdx]).DisplayName;
end;

procedure TChartBase.ItemsChanged;
var
  N: Integer;
begin
  if csDestroying in ComponentState then Exit;
  if FAnimate and Assigned(FFade) then FFade.Restart;
  N := ItemsCollection.Count;
  while (FSelection.Count > 0) and (FSelection.Last >= N) do
    FSelection.Delete(FSelection.Count - 1);
  if FHoverIdx >= N then
  begin
    FHoverIdx := -1;
    FHoverSub := -1;
  end;
  if FSelIdx >= N then
  begin
    FSelIdx := -1;
    FSelSub := -1;
  end;
  Invalidate;
end;

{ ---- rendu ---- }

type
  TChartTypeText = record
    Cls, Txt: string;
  end;

const
  ChartTypeTexts: array[0..68] of TChartTypeText = (
  (Cls: 'TAlluvialCtrl'; Txt: 'Parcours d''une population a travers des etapes : ruban = effectif, couleur = strate d''origine'),
  (Cls: 'TArcDiagramCtrl'; Txt: 'Relations entre elements alignes : un arc relie deux noeuds, epaisseur = poids'),
  (Cls: 'TBeeswarmCtrl'; Txt: 'Distribution de valeurs individuelles : chaque point est une observation, sans recouvrement'),
  (Cls: 'TBulletCtrl'; Txt: 'Valeur mesuree face a une cible et des plages qualitatives (mauvais / correct / bon)'),
  (Cls: 'TBumpCtrl'; Txt: 'Evolution du classement de plusieurs series au fil du temps'),
  (Cls: 'TCalendarHeatmapCtrl'; Txt: 'Intensite d''une activite jour par jour sur un calendrier'),
  (Cls: 'TCandlestickCtrl'; Txt: 'Cours financier : ouverture, plus haut, plus bas et cloture de chaque periode'),
  (Cls: 'TChordCtrl'; Txt: 'Flux croises entre groupes : la largeur d''une corde = intensite du lien'),
  (Cls: 'TCirclePackingCtrl'; Txt: 'Hierarchie en cercles imbriques : surface = valeur'),
  (Cls: 'TDendrogramCtrl'; Txt: 'Arbre hierarchique ou regroupement : les branches relient parents et enfants'),
  (Cls: 'TDumbbellCtrl'; Txt: 'Comparaison avant / apres : deux points relies, l''ecart se lit sur le segment'),
  (Cls: 'TGanttCtrl'; Txt: 'Planning : chaque barre est une tache entre une date de debut et de fin'),
  (Cls: 'TGaugeCtrl'; Txt: 'Une valeur unique sur un cadran, avec zones de seuil'),
  (Cls: 'THeatmapCtrl'; Txt: 'Matrice de valeurs : l''intensite de la couleur code la valeur de chaque cellule'),
  (Cls: 'THorizonCtrl'; Txt: 'Series temporelles compactes : bandes superposees pour lire beaucoup de courbes'),
  (Cls: 'TIcicleCtrl'; Txt: 'Hierarchie en bandes empilees : largeur = valeur, niveaux de haut en bas'),
  (Cls: 'TLollipopCtrl'; Txt: 'Comparaison de valeurs par categorie : tige et pastille, plus legere qu''un histogramme'),
  (Cls: 'TNetworkCtrl'; Txt: 'Reseau de relations : noeuds et liens, disposes par simulation de forces'),
  (Cls: 'TParallelCoordsCtrl'; Txt: 'Individus decrits par plusieurs variables : une ligne traverse tous les axes'),
  (Cls: 'TPolarCtrl'; Txt: 'Valeurs selon un angle et un rayon (coordonnees polaires)'),
  (Cls: 'TRadarCtrl'; Txt: 'Profil multi-criteres d''un element sur des axes en etoile'),
  (Cls: 'TRidgelineCtrl'; Txt: 'Distributions de plusieurs groupes en crêtes decalees, faciles a comparer'),
  (Cls: 'THistogramCtrl'; Txt: 'Repartition d''une variable en classes : hauteur de barre = effectif (ou % / densite) de chaque classe'),
  (Cls: 'TDensityCtrl'; Txt: 'Forme de la distribution d''une variable par estimation de densite (noyau gaussien), courbes superposables'),
  (Cls: 'TLineCtrl'; Txt: 'Evolution de une ou plusieurs valeurs d''etape en etape : courbes (droites ou lissees), marqueurs facultatifs'),
  (Cls: 'TBarCtrl'; Txt: 'Comparaison de valeurs par categorie : barres groupees, empilees ou empilees a 100 %'),
  (Cls: 'TAreaCtrl'; Txt: 'Evolution et cumul de valeurs : aires superposees, empilees ou empilees a 100 %'),
  (Cls: 'TScatterCtrl'; Txt: 'Relation entre deux variables : un point par observation, une couleur par serie, droite de regression facultative'),
  (Cls: 'TVennCtrl'; Txt: 'Ensembles et intersections : cercles dont la surface est proportionnelle a la taille de chaque ensemble'),
  (Cls: 'TChoroplethCtrl'; Txt: 'Carte du monde coloree selon une valeur par pays (degrade ou classes)'),
  (Cls: 'TParetoCtrl'; Txt: 'Priorites : barres triees par importance decroissante et courbe du cumul en pourcentage (principe 80/20)'),
  (Cls: 'TMarimekkoCtrl'; Txt: 'Repartition sur deux dimensions : la largeur de chaque colonne est son total, la hauteur des segments leur part'),
  (Cls: 'TSparklineCtrl'; Txt: 'Mini-courbes sans axes, une par serie, a placer dans une grille ou a cote d''un texte : tendance, extremes, derniere valeur'),
  (Cls: 'THexbinCtrl'; Txt: 'Densite d''un nuage de points : le plan est decoupe en hexagones colores selon le nombre d''observations'),
  (Cls: 'TTimelineCtrl'; Txt: 'Evenements et periodes sur un axe du temps, libelles repartis automatiquement pour ne pas se recouvrir'),
  (Cls: 'TTornadoCtrl'; Txt: 'Comparaison dos a dos : pyramide des ages (deux populations) ou tornado de sensibilite (cas bas / cas haut autour d''une valeur de reference)'),
  (Cls: 'TWaffleCtrl'; Txt: 'Part de chaque element dans un total sur une grille de cases : une case = 1 % (ou une valeur fixe) ; plus lisible qu''un camembert'),
  (Cls: 'TUpSetCtrl'; Txt: 'Intersections de plus de trois ensembles : effectif de chaque combinaison, matrice des ensembles concernes et taille de chaque ensemble'),
  (Cls: 'TContourCtrl'; Txt: 'Courbes de niveau de la densite d''un nuage de points : bandes colorees et isolignes pour lire les zones de concentration'),
  (Cls: 'TControlChartCtrl'; Txt: 'Suivi d''un processus : mesures, ligne centrale, limites de controle (moyenne +/- k sigma), points hors limites et derives signales'),
  (Cls: 'TRenkoCtrl'; Txt: 'Evolution d''un prix par briques de taille fixe : une brique est ajoutee quand le prix s''eloigne d''une brique, le temps n''a pas d''echelle (filtre le bruit)'),
  (Cls: 'TKagiCtrl'; Txt: 'Evolution d''un prix par traits verticaux qui changent de sens a chaque retournement d''amplitude fixe ; trait epais quand le prix franchit un sommet, fin quand il casse un creux'),
  (Cls: 'TRadialBarCtrl'; Txt: 'Valeurs comparees sur des anneaux concentriques : chaque element est un arc dont la longueur est proportionnelle a sa valeur (progressions, objectifs)'),
  (Cls: 'TFanChartCtrl'; Txt: 'Prevision avec bandes d''incertitude : valeur centrale et intervalles de confiance emboites qui s''elargissent avec l''horizon'),
  (Cls: 'TBlandAltmanCtrl'; Txt: 'Accord entre deux methodes de mesure : difference de chaque paire en fonction de sa moyenne, avec le biais et les limites d''accord (biais +/- 1,96 ecart-type)'),
  (Cls: 'TTernaryCtrl'; Txt: 'Proportions de trois composantes dont la somme vaut 100 % : chaque point est place dans un triangle selon la part de A, B et C (textures de sol, alliages, mix energetique)'),
  (Cls: 'TSplomCtrl'; Txt: 'Relations deux a deux entre plusieurs variables : chaque cellule croise deux variables en nuage de points, la diagonale porte leur nom ; un coup d''oeil sur toutes les correlations'),
  (Cls: 'TSmithCtrl'; Txt: 'Abaque de Smith : impedances ou coefficients de reflexion dans le disque unite, avec les cercles de resistance constante et les arcs de reactance constante (radiofrequence, adaptation d''antenne)'),
  (Cls: 'TWordCloudCtrl'; Txt: 'Nuage de mots : chaque mot a une taille proportionnelle a son poids, poses en spirale depuis le centre sans chevauchement ; apercu immediat des termes dominants d''un texte'),
  (Cls: 'TPertCtrl'; Txt: 'Reseau de taches : dates au plus tot / au plus tard, marges et chemin critique mis en evidence'),
  (Cls: 'TBubbleCtrl'; Txt: 'Nuage de points a trois variables : position X / Y et taille de la bulle, couleur = serie'),
  (Cls: 'TPieCtrl'; Txt: 'Part de chaque element dans un total : camembert, ou donut si InnerRadius > 0'),
  (Cls: 'TBoxPlotCtrl'; Txt: 'Resume d''une distribution par groupe : mediane, quartiles, moustaches et valeurs isolees'),
  (Cls: 'TFunnelCtrl'; Txt: 'Etapes successives d''un parcours avec leur deperdition et le taux de passage entre etapes'),
  (Cls: 'TMindMapCtrl'; Txt: 'Carte mentale : une idee centrale, des branches qui se ramifient de part et d''autre'),
  (Cls: 'TFlowchartCtrl'; Txt: 'Diagramme de processus : etapes, decisions et fleches, disposees automatiquement par niveaux'),
  (Cls: 'TOrgChartCtrl'; Txt: 'Organigramme : chaque boite est reliee a son responsable, lecture de haut en bas'),
  (Cls: 'TSankeyTreeCtrl'; Txt: 'Repartition hierarchique d''un total : un bloc se divise en sous-blocs niveau par niveau, hauteur = valeur'),
  (Cls: 'TSequenceCtrl'; Txt: 'Echanges dans le temps entre participants : lignes de vie et messages, de haut en bas'),
  (Cls: 'TSankeyCtrl'; Txt: 'Bilan de flux : la largeur des bandes est proportionnelle au flux, pertes comprises'),
  (Cls: 'TSpectrogramCtrl'; Txt: 'Intensite selon deux dimensions (par ex. frequence et temps) en couleurs'),
  (Cls: 'TSpiderCtrl'; Txt: 'Comparaison de plusieurs profils sur des axes radiaux (toile d''araignee)'),
  (Cls: 'TStreamGraphCtrl'; Txt: 'Evolution de la composition d''un ensemble au fil du temps, en flux organique'),
  (Cls: 'TSunburstCtrl'; Txt: 'Hierarchie en anneaux concentriques : angle = valeur, niveau = profondeur'),
  (Cls: 'TTreemapCtrl'; Txt: 'Hierarchie en rectangles emboites : surface = valeur'),
  (Cls: 'TViolinCtrl'; Txt: 'Distribution d''un groupe : forme (densite) + quartiles'),
  (Cls: 'TVoronoiCtrl'; Txt: 'Partition de l''espace : chaque cellule regroupe les points les plus proches d''un site'),
  (Cls: 'TWaterfallCtrl'; Txt: 'Decomposition d''un total : gains et pertes successifs depuis une valeur de depart'),
  (Cls: 'TWindRoseCtrl'; Txt: 'Frequence et intensite par direction (ex. vents) sur une rose'));

function ChartTypeDescription(AClass: TClass): string;
var
  I: Integer;
begin
  Result := '';
  while Assigned(AClass) and (Result = '') do
  begin
    for I := Low(ChartTypeTexts) to High(ChartTypeTexts) do
      if SameText(ChartTypeTexts[I].Cls, AClass.ClassName) then
      begin
        Result := ChartTypeTexts[I].Txt;
        Break;
      end;
    AClass := AClass.ClassParent;
  end;
end;

function TChartBase.GetDescription: string;
begin
  if FDescription <> '' then Result := FDescription else Result := ChartTypeDescription(ClassType);
end;

function TChartBase.StoreDescription: Boolean;
begin
  Result := FDescription <> '';
end;

procedure TChartBase.SetDescription(const AValue: string);
begin
  FDescription := AValue;
  SetDescriptionMode(FDescMode);
end;

procedure TChartBase.SetDescriptionMode(AValue: TChartDescriptionMode);
begin
  FDescMode := AValue;
  if AValue = dmHint then
  begin
    Hint := GetDescription;
    ShowHint := True;
  end;
  Redraw;
end;

procedure TChartBase.SetLegendColor(AValue: TColor);
begin
  if AValue = FLegendColor then Exit;
  FLegendColor := AValue;
  Redraw;
end;

procedure TChartBase.SetItemGradient(AValue: Boolean);
begin
  if AValue = FItemGradient then Exit;
  FItemGradient := AValue;
  Redraw;
end;

procedure TChartBase.FillBar(ARenderer: TChartRenderer; AX, AY, AW, AH: Single; AColor: TColor;
  const AStroke: TChartStroke; AAlpha: Integer);
begin
  if FItemGradient and (AW >= 3) and (AH >= 3) then
    ARenderer.GradientRect(AX, AY, AW, AH, ChartBlend(AColor, clWhite, 0.34), ChartBlend(AColor, clBlack, 0.08),
      AAlpha, True, AStroke)
  else
    ARenderer.Rectangle(AX, AY, AW, AH, ChartFill(AColor, AAlpha), AStroke);
end;

procedure TChartBase.GlowDot(ARenderer: TChartRenderer; ACX, ACY, ARad: Single; AAlpha: Integer);
begin
  { reflet discret : au plus 4 px de rayon, quelle que soit la taille du disque }
  if FItemGradient and (ARad >= 3.5) then
    ARenderer.Ellipse(ACX - ARad * 0.28, ACY - ARad * 0.30, Min(ARad * 0.40, 4.0), Min(ARad * 0.40, 4.0),
      ChartFill(clWhite, Round(AAlpha * 0.38)), NoStroke);
end;

procedure TChartBase.DrawMarker(ARenderer: TChartRenderer; AShape: TChartMarkerShape; AX, AY, ASize: Single;
  AFill, AOutline: TColor; AAlpha: Integer);
begin
  ARenderer.Marker(AShape, AX, AY, ASize, AFill, AOutline, AAlpha);
  if AShape = msCircle then GlowDot(ARenderer, AX, AY, ASize / 2, AAlpha);
end;

procedure TChartBase.ArrowHead(ARenderer: TChartRenderer; AX, AY, ADX, ADY, ASize: Single; AColor: TColor;
  AAlpha: Integer);
var
  Len, Ux, Uy: Single;
  Tri: array[0..2] of TPointF;
begin
  Len := Sqrt(ADX * ADX + ADY * ADY);
  if Len < 0.001 then Exit;
  Ux := ADX / Len;
  Uy := ADY / Len;
  Tri[0] := PointF(AX, AY);
  Tri[1] := PointF(AX - Ux * ASize - Uy * ASize * 0.45, AY - Uy * ASize + Ux * ASize * 0.45);
  Tri[2] := PointF(AX - Ux * ASize + Uy * ASize * 0.45, AY - Uy * ASize - Ux * ASize * 0.45);
  ARenderer.Polygon(Tri, ChartFill(AColor, AAlpha), NoStroke);
end;

function TChartBase.TextOn(AFill: TColor): TColor;
var
  C: Cardinal;
begin
  C := Cardinal(ColorToRGB(AFill));
  if (((C and $FF) * 299 + ((C shr 8) and $FF) * 587 + ((C shr 16) and $FF) * 114) div 1000) > 150 then
    Result := clBlack
  else
    Result := clWhite;
end;

function TChartBase.SplitLines(ARenderer: TChartRenderer; const AText: string; AMaxW: Single;
  AMaxLines: Integer): TArray<string>;
var
  Words: TArray<string>;
  Cur, Try1, Rest: string;
  I, K: Integer;

  function Ellipsize(const AT: string): string;
  var
    N: Integer;
  begin
    Result := AT;
    if ARenderer.TextWidth(Result, Font) <= AMaxW then Exit;
    N := Length(AT);
    while N > 1 do
    begin
      Dec(N);
      Result := Copy(AT, 1, N) + #8230;
      if ARenderer.TextWidth(Result, Font) <= AMaxW then Exit;
    end;
  end;

begin
  begin
    Words := Trim(AText).Split([' ']);
    SetLength(Result, 0);
    Cur := '';
    for I := 0 to High(Words) do
    begin
      if Cur = '' then Try1 := Words[I] else Try1 := Cur + ' ' + Words[I];
      if (ARenderer.TextWidth(Try1, Font) <= AMaxW) or (Cur = '') then
        Cur := Try1
      else
      begin
        if Length(Result) = AMaxLines - 1 then
        begin
          { derniere ligne autorisee : tout le reste y est condense }
          Rest := Cur;
          for K := I to High(Words) do
            Rest := Rest + ' ' + Words[K];
          Cur := Rest;
          Break;
        end;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := Words[I];
      end;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Ellipsize(Cur);
  end;
end;

function TChartBase.LegendWidth(ARenderer: TChartRenderer): Integer;
var
  I, MaxW: Integer;
  It: TChartItem;
  Notes: TArray<TChartNote>;
begin
  Result := 0;
  if not FFlags[4] then Exit;
  MaxW := -1;
  CollectNotes(Notes);
  for I := 0 to High(Notes) do
    MaxW := Max(MaxW, ARenderer.TextWidth(Notes[I].Caption, Font));
  if LegendHasItems then
    for I := 0 to ItemsCollection.Count - 1 do
    begin
      It := TChartItem(ItemsCollection.Items[I]);
      if It.Visible and (It.Caption <> '') then
        MaxW := Max(MaxW, ARenderer.TextWidth(It.Caption, Font));
    end;
  if MaxW >= 0 then Result := MaxW + 34;
end;

function TChartBase.AreaLeft: Integer;
begin
  if (FLegW > 0) and (FLegendPos in [lpTopLeft, lpBottomLeft]) then
    Result := FLegW + 12
  else
    Result := 0;
end;

function TChartBase.AreaRight: Integer;
begin
  if (FLegW > 0) and (FLegendPos in [lpTopRight, lpBottomRight]) then
    Result := ClientWidth - FLegW - 12
  else
    Result := ClientWidth;
end;

procedure TChartBase.CalcGeometry;
begin
  { mesures de texte : seulement quand le contenu change (Render positionne FMeasureDirty) }
  if FMeasureDirty then
  begin
    FLegW := LegendWidth(FRenderer);
    FTitleBaseH := 0;
    if FTitle <> '' then
      FTitleBaseH := FRenderer.TextHeight(FTitle, FTitleFont) + 10;
    if (FDescMode = dmCanvas) and (GetDescription <> '') then
      FTitleBaseH := Max(FTitleBaseH, 5) + FRenderer.TextHeight('Ag', Font) + 4;
    FMeasureDirty := False;
  end;
  FTitleH := FTitleBaseH;
  if FTransparentLabels then
    FRenderer.SetLabelPlate(FLabelFrame, Color, 55, FCols[2], 80)
  else
    FRenderer.SetLabelPlate(FLabelFrame, Color, 150, FCols[2], 160);
  DoLayout;
end;

procedure TChartBase.Prepare;
begin
  BeforeRender;
  CalcGeometry;
end;

procedure TChartBase.BuildStatic;
begin
  CalcGeometry;
  FRenderer.BeginLayer(clyStatic, Max(ClientWidth, 1), Max(ClientHeight, 1), Color);
  try
    PaintStatic(FRenderer);
    DrawTitle(FRenderer);
  finally
    FRenderer.EndLayer;
  end;
  FStaticDirty := False;
end;

procedure TChartBase.DrawTitle(ARenderer: TChartRenderer);
var
  S: string;
  Y: Single;
  F: TFont;
begin
  Y := 5;
  if FTitle <> '' then
  begin
    ARenderer.Text((ARenderer.Width - ARenderer.TextWidth(FTitle, FTitleFont)) / 2, Y, FTitle, FTitleFont, FTitleFont.Color);
    Y := Y + ARenderer.TextHeight(FTitle, FTitleFont) + 2;
  end;
  if (FDescMode = dmCanvas) and (GetDescription <> '') then
  begin
    S := GetDescription;
    F := TFont.Create;
    try
      F.Assign(Font);
      F.Style := [fsItalic];
      F.Color := ChartBlend(Font.Color, clGray, 0.45);
      while (Length(S) > 4) and (ARenderer.TextWidth(S, F) > ARenderer.Width - 16) do
        S := Copy(S, 1, Length(S) - 2);
      if S <> GetDescription then S := S + '...';
      ARenderer.Text((ARenderer.Width - ARenderer.TextWidth(S, F)) / 2, Y, S, F, F.Color);
    finally
      F.Free;
    end;
  end;
end;

procedure TChartBase.CollectNotes(var ANotes: TArray<TChartNote>);
begin
end;

procedure TChartBase.AddNote(var ANotes: TArray<TChartNote>; const ACaption: string; AColor: TColor;
  AKind: TChartNoteKind);
begin
  SetLength(ANotes, Length(ANotes) + 1);
  ANotes[High(ANotes)].Caption := ACaption;
  ANotes[High(ANotes)].Color := AColor;
  ANotes[High(ANotes)].Kind := AKind;
end;

function TChartBase.LegendSwatch(AIndex: Integer): TColor;
begin
  Result := TChartItem(ItemsCollection.Items[AIndex]).Color;
end;

function TChartBase.LegendHasItems: Boolean;
begin
  Result := True;
end;

procedure TChartBase.DrawLegend(ARenderer: TChartRenderer);
var
  I, TH, W, MaxW, H, X0, Y0, N: Integer;
  It: TChartItem;
  Col: TCollection;
  Plate, TxtCol, Rgb: TColor;
  Lum: Integer;
  Notes: TArray<TChartNote>;
  Nn: Integer;
begin
  { fond et texte du cartouche : independants des couleurs propres au composant (ex. Radar sombre) }
  if FLegendColor <> clNone then
  begin
    Plate := FLegendColor;
    Rgb := ColorToRGB(Plate);
    Lum := ((Rgb and $FF) * 299 + ((Rgb shr 8) and $FF) * 587 + ((Rgb shr 16) and $FF) * 114) div 1000;
    if Lum > 150 then TxtCol := clBlack else TxtCol := clWhite;
  end
  else if FTransparent then
  begin
    Plate := ThemeDefs[FTheme].Back0;
    TxtCol := ThemeDefs[FTheme].Text;
  end
  else
  begin
    Plate := FCols[0];
    TxtCol := Font.Color;
  end;
  Col := ItemsCollection;
  TH := ARenderer.TextHeight('0', Font);
  MaxW := 0;
  N := 0;
  if LegendHasItems then
    for I := 0 to Col.Count - 1 do
    begin
      It := TChartItem(Col.Items[I]);
      if It.Visible and (It.Caption <> '') then
      begin
        MaxW := Max(MaxW, ARenderer.TextWidth(It.Caption, Font));
        Inc(N);
      end;
    end;
  CollectNotes(Notes);
  Nn := Length(Notes);
  if N + Nn = 0 then Exit;
  W := FLegW;
  H := (N + Nn) * (TH + 4) + 8;
  if (Nn > 0) and (N > 0) then Inc(H, 8);          { filet de separation }
  case FLegendPos of
    lpTopRight:    begin X0 := ClientWidth - W - 6; Y0 := FTitleH + 6; end;
    lpTopLeft:     begin X0 := 6; Y0 := FTitleH + 6; end;
    lpBottomRight: begin X0 := ClientWidth - W - 6; Y0 := ClientHeight - H - 6; end;
  else
    begin X0 := 6; Y0 := ClientHeight - H - 6; end;
  end;
  { cadre arrondi translucide : le fond reste visible, la liste ressort }
  { blanc translucide (couleur de fond du theme), meme avec TransparentLabels }
  ARenderer.RoundRect(X0, Y0, W, H, 8, ChartFill(Plate, 215), ChartStroke(FCols[2], 1, 230));
  Inc(Y0, 4);
  for I := 0 to Col.Count - 1 do
  begin
    It := TChartItem(Col.Items[I]);
    if not (LegendHasItems and It.Visible and (It.Caption <> '')) then Continue;
    { element survole ou selectionne : sa ligne de legende est mise en surbrillance }
    if (I = FHoverIdx) or (I = FSelIdx) then
      ARenderer.RoundRect(X0 + 3, Y0 - 2, W - 6, TH + 4, 4, ChartFill(LegendSwatch(I), 70),
        ChartStroke(LegendSwatch(I), 1, 220));
    ARenderer.Rectangle(X0 + 6, Y0 + TH / 2 - 3, 16, 6, ChartFill(LegendSwatch(I)), ChartStroke(LegendSwatch(I)));
    ARenderer.Text(X0 + 28, Y0, It.Caption, Font, TxtCol);
    Inc(Y0, TH + 4);
  end;
  if Nn > 0 then
  begin
    { reperes du diagramme : en italique attenue, apres un filet, distincts des donnees }
    if N > 0 then
    begin
      ARenderer.Line(X0 + 6, Y0 + 2, X0 + W - 6, Y0 + 2, ChartStroke(FCols[2], 1, 255, cdDot));
      Inc(Y0, 8);
    end;
    FNoteFont.Assign(Font);
    FNoteFont.Style := [fsItalic];
    FNoteFont.Color := ChartBlend(TxtCol, Plate, 0.25);
    for I := 0 to Nn - 1 do
    begin
      case Notes[I].Kind of
        nkLine:
          ARenderer.Line(X0 + 6, Y0 + TH / 2, X0 + 22, Y0 + TH / 2, ChartStroke(Notes[I].Color, 3));
        nkBand:
          ARenderer.Rectangle(X0 + 6, Y0 + TH / 2 - 4, 16, 8, ChartFill(Notes[I].Color, 90),
            ChartStroke(Notes[I].Color, 1, 180, cdDash));
      end;
      ARenderer.Text(X0 + 28, Y0, Notes[I].Caption, FNoteFont, FNoteFont.Color);
      Inc(Y0, TH + 4);
    end;
  end;
end;

procedure TChartBase.DrawTooltip(ARenderer: TChartRenderer);
var
  Txt: string;
  W, H, X, Y, Lum: Integer;
  Plate, TxtCol, Accent, Rgb: TColor;
begin
  Txt := HoverText(FHoverIdx, FHoverSub);
  if Assigned(FOnGetHint) then
    FOnGetHint(Self, TChartItem(ItemsCollection.Items[FHoverIdx]), FHoverSub, Txt);
  if Txt = '' then Exit;
  W := ARenderer.TextWidth(Txt, Font) + 12;
  H := ARenderer.TextHeight(Txt, Font) + 8;
  X := Max(Min(FMouse.X + 14, ClientWidth - W - 8), 2);
  Y := Max(Min(FMouse.Y + 14, ClientHeight - H - 2), 2);
  if FTransparentLabels then
    ARenderer.Text(X + 6, Y + 4, Txt, Font, Font.Color)
  else
  begin
    { info-bulle a fort contraste : inverse du fond du diagramme, liseré a la couleur de l'element,
      ombre portee }
    Rgb := ColorToRGB(FCols[0]);
    Lum := ((Rgb and $FF) * 299 + ((Rgb shr 8) and $FF) * 587 + ((Rgb shr 16) and $FF) * 114) div 1000;
    if Lum > 128 then
    begin
      Plate := $00322A26;
      TxtCol := clWhite;
    end
    else
    begin
      Plate := $00FAF8F6;
      TxtCol := $00201A16;
    end;
    if FHoverIdx < ItemsCollection.Count then
      Accent := TChartItem(ItemsCollection.Items[FHoverIdx]).Color
    else
      Accent := FCols[2];
    ARenderer.RoundRect(X + 2, Y + 3, W + 4, H, 6, ChartFill(clBlack, 70), NoStroke);
    ARenderer.RoundRect(X, Y, W + 4, H, 6, ChartFill(Plate, 245), ChartStroke(Accent, 2, 255));
    ARenderer.Text(X + 8, Y + 4, Txt, Font, TxtCol);
  end;
end;

procedure TChartBase.Render;
begin
  if FTransparent then UpdateBackdrop;
  BeforeRender;
  if (FRenderer.Width <> Max(ClientWidth, 1)) or (FRenderer.Height <> Max(ClientHeight, 1)) then
    FStaticDirty := True;
  if FStaticDirty then
  begin
    FMeasureDirty := True;
    BuildStatic;
  end
  else
    CalcGeometry;
  FRenderer.BeginLayer(clyDynamic, FRenderer.Width, FRenderer.Height, Color);
  try
    PaintDynamic(FRenderer);
    if FFlags[4] then DrawLegend(FRenderer);
    if FFlags[3] and (FHoverIdx >= 0) and (FHoverIdx < ItemsCollection.Count) then
      DrawTooltip(FRenderer);
  finally
    FRenderer.EndLayer;
  end;
end;

procedure TChartBase.Paint;
begin
  Render;
  if FRenderer.CanPresent then
  begin
    if FAnimate and Assigned(FFade) then
    begin
      FFade.Duration := FAnimMs;
      FFade.Present(FRenderer, Canvas, ClientWidth, ClientHeight);
    end
    else
      FRenderer.Present(Canvas);
    if FRenderer.EngineName <> FLastEngine then
    begin
      FLastEngine := FRenderer.EngineName;
      if Assigned(FOnEngineChanged) then FOnEngineChanged(Self);
    end;
  end
  else
  begin
    Canvas.Brush.Color := Color;
    Canvas.FillRect(ClientRect);
  end;
end;

{ ---- souris ---- }

procedure TChartBase.MouseMove(AShift: TShiftState; AX, AY: Integer);
var
  I, S: Integer;
begin
  inherited MouseMove(AShift, AX, AY);
  FMouse := Point(AX, AY);
  if not ItemHitTest(AX, AY, I, S) then
  begin
    I := -1;
    S := -1;
  end;
  if (I <> FHoverIdx) or (S <> FHoverSub) then
  begin
    FHoverIdx := I;
    FHoverSub := S;
    if (I >= 0) and Assigned(FOnItemHover) then
      FOnItemHover(Self, TChartItem(ItemsCollection.Items[I]), S);
    Invalidate;
  end
  else if (I >= 0) and FFlags[3] then
    Invalidate;
end;

procedure TChartBase.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
var
  I, S: Integer;
  A, B: Double;
begin
  inherited MouseUp(AButton, AShift, AX, AY);
  if AButton <> mbLeft then Exit;
  if ItemHitTest(AX, AY, I, S) then
  begin
    FSelIdx := I;
    FSelSub := S;
    if FMultiSelect then SelectItem(I, ssCtrl in AShift);
    Invalidate;
    if Assigned(FOnItemClick) then
      FOnItemClick(Self, TChartItem(ItemsCollection.Items[I]), S);
  end
  else
  begin
    if FMultiSelect and not (ssCtrl in AShift) then ClearSelection;
    if PointToData(AX, AY, A, B) and Assigned(FOnChartClick) then
      FOnChartClick(Self, A, B);
  end;
end;

{ TRadialChart }

constructor TRadialChart.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRangeMin := 0;
  FRangeMax := 100;
  FAutoRange := True;
  FRangeFormat := '0.##';
  FRingCount := 5;
  FSpokeCount := 12;
  FShowRingLabels := True;
  FRingLabelAngle := 45;
  FAngleStart := 0;
  FAngleDir := cdClockwise;
  FAngleLabels := alDegrees;
  FEffMin := 0;
  FEffMax := 1;
end;

procedure TRadialChart.SetRangeMin(const AValue: Double);
begin
  FRangeMin := AValue;
  Redraw;
end;

procedure TRadialChart.SetRangeMax(const AValue: Double);
begin
  FRangeMax := AValue;
  Redraw;
end;

procedure TRadialChart.SetAngleStart(const AValue: Double);
begin
  FAngleStart := AValue;
  Redraw;
end;

procedure TRadialChart.SetRingLabelAngle(const AValue: Double);
begin
  FRingLabelAngle := AValue;
  Redraw;
end;

procedure TRadialChart.SetAutoRange(AValue: Boolean);
begin
  FAutoRange := AValue;
  Redraw;
end;

procedure TRadialChart.SetShowRingLabels(AValue: Boolean);
begin
  FShowRingLabels := AValue;
  Redraw;
end;

procedure TRadialChart.SetRangeUnit(const AValue: string);
begin
  FRangeUnit := AValue;
  Redraw;
end;

procedure TRadialChart.SetRangeFormat(const AValue: string);
begin
  FRangeFormat := AValue;
  Redraw;
end;

procedure TRadialChart.SetAngleDir(AValue: TChartDirection);
begin
  FAngleDir := AValue;
  Redraw;
end;

procedure TRadialChart.SetAngleLabels(AValue: TChartAngleLabels);
begin
  FAngleLabels := AValue;
  Redraw;
end;

procedure TRadialChart.SetRingCount(AValue: Integer);
begin
  FRingCount := EnsureRange(AValue, 1, 50);
  Redraw;
end;

procedure TRadialChart.SetSpokeCount(AValue: Integer);
begin
  FSpokeCount := EnsureRange(AValue, 0, 72);
  Redraw;
end;

function TRadialChart.DataMaxRadius: Double;
begin
  Result := -1;
end;

procedure TRadialChart.BeforeRender;
var
  Mx, NMin, NMax: Double;
begin
  NMin := FRangeMin;
  if FAutoRange then
  begin
    Mx := DataMaxRadius;
    if Mx > NMin then NMax := NMin + NiceCeil(Mx - NMin) else NMax := NMin + 1;
  end
  else
    NMax := FRangeMax;
  if NMax <= NMin then NMax := NMin + 1;
  if (NMin <> FEffMin) or (NMax <> FEffMax) then
  begin
    FEffMin := NMin;
    FEffMax := NMax;
    FStaticDirty := True;
  end;
end;

procedure TRadialChart.DoLayout;
var
  M, TH, AreaH: Integer;
begin
  TH := FRenderer.TextHeight('0', Font);
  M := BorderWidth + 8;
  if FAngleLabels <> alNone then Inc(M, TH + 8);
  AreaH := ClientHeight - FTitleH;
  FCx := (AreaLeft + AreaRight) / 2;
  FCy := FTitleH + AreaH / 2;
  FR := Max(Min(AreaRight - AreaLeft, AreaH) / 2 - M, 10);
end;

function TRadialChart.DirSign: Integer;
begin
  if FAngleDir = cdClockwise then Result := 1 else Result := -1;
end;

function TRadialChart.PolarX(ADeg, ARadius: Double): Single;
begin
  Result := FCx + ARadius * Sin(DegToRad(ADeg));
end;

function TRadialChart.PolarY(ADeg, ARadius: Double): Single;
begin
  Result := FCy - ARadius * Cos(DegToRad(ADeg));
end;

procedure TRadialChart.DataToPoint(AAngle, ARadius: Double; out AX, AY: Single);
var
  R, SD: Double;
begin
  R := (EnsureRange(ARadius, FEffMin, FEffMax) - FEffMin) / (FEffMax - FEffMin) * FR;
  SD := FAngleStart + DirSign * AAngle;
  AX := PolarX(SD, R);
  AY := PolarY(SD, R);
end;

function TRadialChart.PointToData(AX, AY: Integer; out AA, AB: Double): Boolean;
var
  DX, DY, D: Double;
begin
  Prepare;
  DX := AX - FCx;
  DY := FCy - AY;
  D := Sqrt(DX * DX + DY * DY);
  AA := Wrap360((RadToDeg(ArcTan2(DX, DY)) - FAngleStart) * DirSign);
  AB := FEffMin + D / FR * (FEffMax - FEffMin);
  Result := D <= FR;
end;

function TRadialChart.RingLabelRadius(ARing: Integer; ADeg: Double): Single;
begin
  Result := FR * ARing / FRingCount;
end;

procedure TRadialChart.PaintRings(ARenderer: TChartRenderer; const AStroke: TChartStroke);
var
  I: Integer;
  RR: Single;
begin
  for I := 1 to FRingCount do
  begin
    RR := FR * I / FRingCount;
    ARenderer.Ellipse(FCx, FCy, RR, RR, NoFill, AStroke);
  end;
end;

function TRadialChart.AngleLabelText(AIndex, AN: Integer): string;
const
  Names: array[0..7] of string = ('N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW');
var
  D, Num, Den, G: Integer;
begin
  case FAngleLabels of
    alDegrees:
      Result := IntToStr(Round(360 * AIndex / AN)) + #176;
    alCompass:
      begin
        D := Round(360 * AIndex / AN);
        if D mod 45 = 0 then
          Result := Names[(D div 45) mod 8]
        else
          Result := IntToStr(D) + #176;
      end;
    alRadians:
      begin
        Num := 2 * AIndex;
        Den := AN;
        if Num = 0 then Exit('0');
        G := GCD(Num, Den);
        Num := Num div G;
        Den := Den div G;
        if Den = 1 then
        begin
          if Num = 1 then Result := #960 else Result := IntToStr(Num) + #960;
        end
        else
        begin
          if Num = 1 then Result := #960 + '/' + IntToStr(Den)
          else Result := IntToStr(Num) + #960 + '/' + IntToStr(Den);
        end;
      end;
  else
    Result := '';
  end;
end;

function TRadialChart.OuterCircle: Boolean;
begin
  Result := True;
end;

procedure TRadialChart.PaintStatic(ARenderer: TChartRenderer);
var
  I, TH, Len: Integer;
  RR: Single;
  SD, V: Double;
  Txt: string;
  GS, TS: TChartStroke;
begin
  if not Transparent and OuterCircle then
    ARenderer.Disc(FCx, FCy, FR, ColorBackCenter, ColorBackEdge);
  if DashedGrid then GS := ChartStroke(ColorGrid, 1, 190, cdDot)
  else GS := ChartStroke(ColorGrid, 1, 190);
  PaintRings(ARenderer, GS);
  for I := 0 to FSpokeCount - 1 do
  begin
    SD := FAngleStart + DirSign * 360 * I / FSpokeCount;
    ARenderer.Line(FCx, FCy, PolarX(SD, FR), PolarY(SD, FR), GS);
  end;
  if ShowTicks and OuterCircle then
  begin
    TS := ChartStroke(ColorBorder, 1, 200);
    for I := 0 to 71 do
    begin
      SD := FAngleStart + DirSign * I * 5;
      if I mod 6 = 0 then Len := 8 else if I mod 2 = 0 then Len := 5 else Len := 3;
      ARenderer.Line(PolarX(SD, FR), PolarY(SD, FR), PolarX(SD, FR - Len), PolarY(SD, FR - Len), TS);
    end;
  end;
  if (BorderWidth > 0) and OuterCircle then
    ARenderer.Ellipse(FCx, FCy, FR, FR, NoFill, ChartStroke(ColorBorder, BorderWidth));

  TH := ARenderer.TextHeight('0', Font);
  if (FAngleLabels <> alNone) and (FSpokeCount > 0) then
    for I := 0 to FSpokeCount - 1 do
    begin
      Txt := AngleLabelText(I, FSpokeCount);
      SD := FAngleStart + DirSign * 360 * I / FSpokeCount;
      RR := FR + BorderWidth / 2 + TH / 2 + 5;
      ARenderer.Text(PolarX(SD, RR) - ARenderer.TextWidth(Txt, Font) / 2, PolarY(SD, RR) - TH / 2,
        Txt, Font, Font.Color);
    end;
  if FShowRingLabels then
  begin
    SD := FAngleStart + DirSign * FRingLabelAngle;
    for I := 1 to FRingCount do
    begin
      V := FEffMin + (FEffMax - FEffMin) * I / FRingCount;
      Txt := FormatFloat(FRangeFormat, V) + FRangeUnit;
      RR := RingLabelRadius(I, SD);
      { le libelle se place au-dessus et a droite du croisement anneau / rayon : il ne chevauche ni
        l'anneau ni le rayon, sans avoir besoin de fond (donc compatible avec un fond transparent) }
      ARenderer.Text(PolarX(SD, RR) + 4, PolarY(SD, RR) - TH - 1, Txt, Font, Font.Color);
    end;
  end;
end;

initialization
  { les palettes des themes rejoignent le registre central }
  RegisterChartPalette('Clair', ThemeDefs[ctLight].Pal);
  RegisterChartPalette('Sombre', ThemeDefs[ctDark].Pal);
  RegisterChartPalette('Pastel', ThemeDefs[ctPastel].Pal);
  RegisterChartPalette('Mono', ThemeDefs[ctMono].Pal);
  RegisterChartPalette('Daltonien', ThemeDefs[ctColorBlind].Pal);

end.
