# Dergen Charts (VCL, Delphi 10.2+)

32 composants graphiques, 5 moteurs (`RenderStyle` : GDIPlus / GDI (canvas VCL) / OpenGL / Direct2D / Vulkan expérimental ; `RenderEngine` donne le moteur réellement utilisé, avec repli GDI+), aucune bibliothèque externe.

## Arborescence
- racine : packages (`.dpk`), `.groupproj`, README, scripts Python
- `Sources\` : toutes les unités `.pas`
- `Ressources\` : icônes de palette (`.dcr`), référencées par `Dergen.Chart.Register`
- `Demo\`, `DemoFireDAC\`, `DemoPerf\`, `Tests\` : démos et tests (Tests : ajouter `..\Sources` au chemin de recherche du projet)

## Installation
1. Ouvrir `Dergen.Chart.groupproj`.
2. Build `Dergen.Chart.Runtime` (inclut TDataSet et CSV, requiert dbrtl), `Dergen.Chart.FireDAC` (interface SQL seule), puis `Dergen.Chart.Design` ; Install.
3. Palettes : **Charts** (diagrammes) et **Charts Data** (alimentation).
4. Démos : `Demo` (tous les diagrammes), galerie unique : sélecteur de source Code / SQL (FireDAC + SQLite) / CSV, moteur, orientation, thème, `DemoFireDAC` (démo dédiée à FireDAC : requête SQL modifiable, résultat du TDataSet, mapping et code Delphi équivalent), `DemoPerf` (temps de rendu par moteur). Tests : `Tests` (DUnit).
5. `python3 check_conventions.py` : BOM, unités, Register, .dcr.

## API commune (tous les diagrammes)
| Membre | Rôle |
|---|---|
| `AddItem(<données>, ACaption, AColor)` | ajoute un élément |
| `AddData / SetData` | séries (StreamGraph, Horizon…) |
| `AddLink(De, Vers, Poids)` | graphes (Chord, Sankey, Network…) |
| `Items`, `ItemCount`, `ClearItems` | collection |
| `FindItem`, `IndexOfCaption` | recherche |
| `BeginUpdate / EndUpdate` | regroupe les mises à jour |
| `RenderStyle`, `RenderEngine` | moteur demandé / réellement utilisé |
| `Orientation` (cartésiens) | coDefault / coVertical / coHorizontal |
| `ShowLegend`, `LegendPosition` | légende : cartouche blanc translucide ; la zone de tracé est réduite pour ne pas être recouverte |
| `LabelFrame` (défaut False), `Transparent(Labels)` | cartouche optionnel derrière chaque libellé d'élément |
| `Theme` | Light/Dark/Pastel/Mono/ColorBlind (palette, fond, grille) |
| `PaletteName` | palette nommée du registre central (`Dergen.Chart.Palette`) ; vide = palette du thème. `UseColors([...])` : palette propre au diagramme, `ResetPalette` : retour au thème. Les couleurs saisies à la main sont conservées |
| `LegendColor` | fond du cartouche de légende (`clNone` = auto : fond du thème si `Transparent`). Les repères propres au diagramme (médiane, cible, plages) sont listés dans la légende, sous un filet, en italique |
| `SaveToCsv`, `SaveToStrings` | export des données (propriétés publiées des éléments ; `Dergen.Chart.Export`) |
| `ExportImage(.png/.bmp/.svg)`, `ExportSvg` | export image / vectoriel (sans bibliothèque) |
| `PrintTo(Printer)` | impression ajustée à la page |
| `OnGetHint` | info-bulle personnalisable |
| `MultiSelect`, `IsSelected`, `SelectionCount`, `ClearSelection`, `OnSelectionChange` | sélection multiple (Ctrl+clic) |
| `Animate`, `AnimationMs` | fondu enchaîné au changement de données (`Dergen.Chart.Animation`) |
| `ItemByIndex(I)` | élément générique |

## Alimentation (interface unique)
`TChartDataFeed` (TDataSet), `TChartFireDAC` (SQL), `TChartCsvFeed` (CSV) partagent :
`Chart`, `Layout` (dlAuto/Records/Series/Long/Groups/Tree/Links), `CaptionField`, `ColorField`, `ValueFields`,
`SeriesField`, `StepField`, `KeyField`, `ParentField`, `TargetField`, `ClearBefore`, `OnAfterFeed`,
`Execute`, `Refresh`.

| Layout | Champs utilisés |
|---|---|
| Records | CaptionField, ValueFields |
| Series | ValueFields (une colonne par série) |
| Long | SeriesField, StepField, ValueFields[0] |
| Groups | CaptionField, ValueFields (plusieurs valeurs) |
| Tree | KeyField, ParentField, CaptionField, ValueFields[0] |
| Links | CaptionField (source), TargetField, ValueFields[0] |

Statut : non compilé sous Delphi par l'auteur de cette livraison ; signaler les erreurs du compilateur.

Tableau d'API par composant et guide de choix : `API.md` (régénérer avec `python3 gen_api_table.py`).
