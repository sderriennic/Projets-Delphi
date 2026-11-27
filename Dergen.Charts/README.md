# Dergen Charts (VCL, Delphi 10.2 minimum, pas testé davec des versions antérieurs)

<video src="Dergen.Chart.mp4" controls width="100%">
  Votre visionneuse ne gère pas la balise vidéo : <a href="Dergen.Chart.mp4">télécharger Dergen.Chart.mp4</a>.
</video>

69 composants graphiques, 5 moteurs (`RenderStyle` : GDIPlus / GDI (canvas VCL) / OpenGL / Direct2D / Vulkan expérimental ; `RenderEngine` donne le moteur réellement utilisé, avec repli GDI+), aucune bibliothèque externe.

## Composants par famille
| Je veux montrer… | Composants |
|---|---|
| Comparer des valeurs | Bar, Lollipop, Bullet, Dumbbell, Gauge, Pareto (barres triées + cumul), Tornado (dos à dos : pyramide, sensibilité) |
| Part d'un total, étapes d'un parcours | Pie (camembert / donut), Funnel (entonnoir), Marimekko, Waffle (gaufre), RadialBar (anneaux concentriques) |
| Évolution dans le temps | Line, Area, Bump, StreamGraph, Horizon, Candlestick, Renko, Kagi, Gantt, FanChart (prévision et incertitude), CalendarHeatmap, Timeline, Sparkline, ControlChart (carte de contrôle SPC) |
| Cumul et écarts | Waterfall |
| Distributions | Violin, Ridgeline, Beeswarm, BoxPlot, Histogram, Density |
| Nuages de points | Scatter, Bubble, Hexbin (densité), Contour (courbes de niveau), BlandAltman (accord de deux mesures), Ternary (3 proportions), Splom (matrice de nuages) |
| Ensembles et intersections | Venn, UpSet (plus de 3 ensembles) |
| Valeurs par pays | Choropleth (carte du monde intégrée) |
| Hiérarchies | Treemap, Icicle, Sunburst, CirclePacking, Dendrogram, SankeyTree, MindMap |
| Flux et relations | Sankey, SankeyTree, Alluvial, Chord, ArcDiagram, Network |
| Processus et organisation | Flowchart, OrgChart, Sequence, Pert (chemin critique) |
| Plusieurs variables par individu | Radar, Spider, ParallelCoords, Polar, WindRose |
| Matrices et champs 2D | Heatmap, Spectrogram, Voronoi, Smith (abaque de Smith) |
| Texte | WordCloud (nuage de mots) |

## Arborescence
- racine : packages (`.dpk`), `.groupproj`, README, scripts Python
- `Sources\` : toutes les unités `.pas`
- `Ressources\` : icônes de palette (`.dcr`), référencées par `Dergen.Chart.Register`
- `Demo\`, `DemoFireDAC\`, `DemoPerf\`, `Tests\` : démos et tests (Tests : ajouter `..\Sources` au chemin de recherche du projet)

## Installation
1. Ouvrir `Dergen.Chart.groupproj`.
2. Build `Dergen.Chart.Runtime` (inclut les sources TDataSet, CSV, JSON, XML et téléchargement HTTP ; requiert dbrtl, RTL seule pour le reste), `Dergen.Chart.FireDAC` (interface SQL seule), puis `Dergen.Chart.Design` ; Install.
3. Palettes : **Charts** (diagrammes) et **Charts Data** (alimentation).
4. Démos : `Demo` (tous les diagrammes), galerie unique : sélecteur de source Code / CSV / JSON / XML (SQL : voir `DemoFireDAC`), moteur, orientation, thème, `DemoFireDAC` (démo dédiée à FireDAC : requête SQL modifiable, résultat du TDataSet, mapping et code Delphi équivalent), `DemoPerf` (temps de rendu par moteur). Tests : `Tests` (DUnit).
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
`TChartDataFeed` (TDataSet), `TChartFireDAC` (SQL), `TChartCsvFeed` (CSV), `TChartJsonFeed` (JSON), `TChartXmlFeed` (XML) partagent (fichier, texte ou URL pour CSV/JSON/XML) :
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

### JSON et XML (`Dergen.Chart.Data.Docs`, RTL seule)
Le document est mis à plat en table (une ligne par enregistrement) puis traité comme un CSV : colonnes `a.b` pour les objets/éléments imbriqués, types nombre/date/texte détectés.
`FileName` ou `URL` (http/https ; en-têtes éventuels dans `Headers`, ex. `Authorization=Bearer …`), `RecordsPath` (ex. `data.items` ou `ventes/vente`), `LoadFromFile/URL/Text/Strings`, `Execute`, `RowCount`. `TChartCsvFeed` accepte aussi `URL`/`Headers`.
- **Démo** : chacun des 69 diagrammes dispose de 5 jeux (CSV, JSON, XML locaux dans `Demo/data/`, JSON et XML web depuis `demo_Delphi/`), générés par `make_demo_data.py`.
- **JSON** : tableau d'objets, ou objet contenant un tableau ; `ChildrenField = 'enfants'` lit un arbre imbriqué (colonnes `_id`/`_parent` ajoutées : `Layout = dlTree`, `KeyField = '_id'`, `ParentField = '_parent'`).
- **XML** : attributs et sous-éléments simples = colonnes (`_tag`, `_text` en plus) ; `Nested = True` lit un arbre d'éléments (mêmes colonnes `_id`/`_parent`). Analyseur intégré (pas de MSXML).

Statut : non compilé sous Delphi par l'auteur de cette livraison ; signaler les erreurs du compilateur.

Tableau d'API par composant et guide de choix : `API.md` (régénérer avec `python3 gen_api_table.py`).
