#!/usr/bin/env python3
"""Genere API.md : tableau composant x (AddItem, AddData, AddLink, orientation, base) depuis les sources."""
import re, glob, os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
BASES = r'TChartBase|TCartesianChart|TRadialChart|TAngularChart|TTreeChart|TGraphChart|TFlowChart|TXYChart|TSeriesChart'
rows = []
for f in sorted(glob.glob('Sources/Dergen.Chart.*.pas')):
    t = open(f, encoding='utf-8-sig').read()
    for m in re.finditer(r'(?m)^\s*(T\w+Ctrl)\s*=\s*class\((%s)\)' % BASES, t):
        c, base = m.group(1), m.group(2)
        body = t[m.end():m.end() + 6000]
        end = re.search(r'(?m)^  end;', body)
        body = body[:end.start()] if end else body
        ai = re.search(r'function AddItem\(([^)]*)\)', body)
        ai = re.sub(r'\s+', ' ', ai.group(1)).replace('const ', '') if ai else '(herite)'
        orient = 'oui' if (base in ('TCartesianChart', 'TXYChart', 'TSeriesChart') or 'Orientation' in body) else ''
        if base == 'TTreeChart' or base == 'TGraphChart':
            ai = ai if ai != '(herite)' else 'ACaption, AColor'
        hasdata = 'oui' if re.search(r'AddData', t) else ''
        link = 'oui' if (base == 'TGraphChart' or 'AddLink' in body) else ''
        rows.append((c, os.path.basename(f)[13:-4], base, ai, hasdata, link, orient))
out = ['# Tableau d\'API (genere par gen_api_table.py)', '',
       '| Composant | Unité | Base | AddItem | AddData (éléments) | AddLink | Orientation |',
       '|---|---|---|---|---|---|---|']
for r in rows: out.append('| ' + ' | '.join(x.replace('|', '/') for x in r) + ' |')
out += ['', '## Choisir le bon diagramme', '',
'| Je veux montrer… | Diagrammes |', '|---|---|',
'| Comparer des valeurs | Bar, Lollipop, Bullet, Dumbbell, Gauge |',
'| Part d\'un total / étapes d\'un parcours | Pie, Funnel |',
'| Évolution dans le temps | Line, Area, Bump, StreamGraph, Horizon, Candlestick, Gantt, CalendarHeatmap |',
'| Cumul / écarts | Waterfall |',
'| Répartition d\'une distribution | Violin, Ridgeline, Beeswarm, BoxPlot, Histogram, Density |',
'| Nuages de points | Scatter, Bubble |',
'| Ensembles et intersections | Venn |',
'| Valeurs par pays / territoire | Choropleth |',
'| Parties d\'un tout hiérarchique | Treemap, Icicle, Sunburst, CirclePacking, Dendrogram, SankeyTree, MindMap |',
'| Flux et relations | Sankey, SankeyTree, Alluvial, Chord, ArcDiagram, Network |',
'| Processus et organisation | Flowchart, OrgChart, Sequence |',
'| Plusieurs variables par individu | Radar, Spider, ParallelCoords, Polar, WindRose |',
'| Matrices / champs 2D | Heatmap, Spectrogram, Voronoi |']
open('API.md', 'w', encoding='utf-8-sig').write('\n'.join(out) + '\n')
print(len(rows), 'composants')
