#!/usr/bin/env python3
# Genere les jeux de donnees de la demo (CSV, JSON, XML) pour les 55 diagrammes,
# le dossier demo_Delphi (JSON + XML, a deposer sur le site) et les scenarios Pascal
# (bloc DefineScenarios + uses de Demo\Dergen.Chart.Demo.Files.pas).
# Usage : python3 make_demo_data.py
import csv, datetime, io, json, math, os, random, re
from xml.sax.saxutils import escape, quoteattr

ROOT = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(ROOT, 'Demo', 'data')
WEB = os.path.join(ROOT, 'demo_Delphi')
rnd = random.Random(42)


def gauss(mu, sd, n):
    return [round(rnd.gauss(mu, sd), 2) for _ in range(n)]


def D(y, m, d):
    return datetime.date(y, m, d)


# ----------------------------------------------------------------------------
# Specifications : name, classe, layout, mapping, colonnes, lignes
# ----------------------------------------------------------------------------
SPECS = []


def table(name, layout, cols, rows, caption='', values='', key='', target='', title=''):
    SPECS.append(dict(name=name, layout=layout, cols=cols, rows=rows, caption=caption,
                      values=values, key=key, parent='', target=target, title=title or name, tree=None))


def tree(name, root, title, caption='nom', values='valeur'):
    SPECS.append(dict(name=name, layout='dlTree', cols=None, rows=None, caption=caption,
                      values=values, key='id', parent='parent', target='', title=title, tree=root))


# ---- enregistrements --------------------------------------------------------
table('Lollipop', 'dlRecords', ['pays', 'ca'],
      [['France', 820.5], ['Allemagne', 910.2], ['Espagne', 540], ['Italie', 610.8], ['Belgique', 230],
       ['Suisse', 280.4], ['Portugal', 150], ['Pays-Bas', 330.7]],
      'pays', 'ca', title='CA par pays (M€)')
table('Waterfall', 'dlRecords', ['poste', 'montant'],
      [['Ventes', 520], ['Services', 180], ['Coûts', -240], ['Salaires', -310], ['Impôts', -60],
       ['Subventions', 40], ['Divers', -25]], 'poste', 'montant', title='Du chiffre d\'affaires au résultat')
table('Gauge', 'dlRecords', ['indicateur', 'valeur'],
      [['Processeur', 62], ['Mémoire', 48], ['Disque', 81], ['Réseau', 27]], 'indicateur', 'valeur',
      title='Charge des ressources (%)')
table('Pie', 'dlRecords', ['region', 'ventes'],
      [['Europe', 28], ['Asie', 34], ['Amérique du Nord', 18], ['Amérique du Sud', 9], ['Afrique', 8],
       ['Océanie', 3]], 'region', 'ventes', title='Ventes par région')
table('Funnel', 'dlRecords', ['etape', 'nombre'],
      [['Visiteurs', 12000], ['Inscrits', 4800], ['Essais', 2100], ['Abonnés', 900], ['Fidèles', 540]],
      'etape', 'nombre', title='Parcours de conversion')
table('Bullet', 'dlRecords', ['indicateur', 'valeur', 'cible'],
      [['Ventes', 72, 80], ['Marge', 18, 22], ['Qualité', 91, 90], ['Délais', 64, 75], ['Satisfaction', 84, 85]],
      'indicateur', 'valeur,cible', title='Objectifs atteints (%)')
table('Dumbbell', 'dlRecords', ['pays', 'debut', 'fin'],
      [['France', 62, 71], ['Allemagne', 70, 76], ['Espagne', 48, 66], ['Italie', 55, 63],
       ['Pologne', 38, 61], ['Suède', 74, 79], ['Grèce', 45, 52], ['Irlande', 52, 78]],
      'pays', 'debut,fin', title='Indice entre 2015 et 2025')
price = 100.0
rows = []
for i in range(15):
    o = price
    c = round(o + rnd.uniform(-4, 4.5), 2)
    h = round(max(o, c) + rnd.uniform(0.3, 2.5), 2)
    l = round(min(o, c) - rnd.uniform(0.3, 2.5), 2)
    rows.append(['S%02d' % (i + 1), round(o, 2), h, l, c])
    price = c
table('Candlestick', 'dlRecords', ['seance', 'ouverture', 'haut', 'bas', 'cloture'], rows, 'seance',
      'ouverture,haut,bas,cloture', title='Cours sur 15 séances')
table('Radar', 'dlRecords', ['cible', 'angle', 'distance'],
      [['C%02d' % (i + 1), (i * 30 + rnd.randint(0, 15)) % 360, round(rnd.uniform(15, 95), 1)] for i in range(12)],
      'cible', 'angle,distance', title='Cibles détectées')
table('Voronoi', 'dlRecords', ['site', 'x', 'y'],
      [['Site %d' % (i + 1), round(rnd.uniform(5, 95), 1), round(rnd.uniform(5, 95), 1)] for i in range(14)],
      'site', 'x,y', title='Zones d\'influence')
table('Gantt', 'dlRecords', ['tache', 'debut', 'fin'],
      [['Cadrage', D(2026, 1, 5), D(2026, 1, 16)], ['Conception', D(2026, 1, 12), D(2026, 2, 6)],
       ['Développement', D(2026, 2, 2), D(2026, 3, 27)], ['Tests', D(2026, 3, 16), D(2026, 4, 10)],
       ['Documentation', D(2026, 3, 2), D(2026, 4, 3)], ['Formation', D(2026, 4, 6), D(2026, 4, 17)],
       ['Mise en production', D(2026, 4, 20), D(2026, 4, 24)]],
      'tache', 'debut,fin', title='Planning du projet')
rows = []
for i in range(70):
    day = D(2026, 1, 1) + datetime.timedelta(days=i)
    rows.append([day, max(0, int(rnd.gauss(6, 4)) + (3 if day.weekday() < 5 else -3))])
table('CalendarHeatmap', 'dlRecords', ['jour', 'activite'], rows, '', 'jour,activite',
      title='Activité quotidienne')

# ---- series (une ligne = une serie, une colonne = une etape / un axe) ---------
table('Spider', 'dlSeries', ['produit', 'Qualite', 'Prix', 'Delai', 'Service', 'Image', 'Innovation'],
      [['Produit A', 8, 6, 7, 9, 7, 5], ['Produit B', 6, 9, 5, 6, 8, 7], ['Produit C', 9, 4, 8, 7, 6, 9]],
      'produit', title='Comparaison de produits')
table('Bump', 'dlSeries', ['equipe', 'J1', 'J2', 'J3', 'J4', 'J5', 'J6'],
      [['Lions', 1, 2, 2, 1, 1, 1], ['Aigles', 2, 1, 1, 3, 4, 2], ['Loups', 3, 3, 4, 2, 2, 3],
       ['Ours', 4, 4, 3, 4, 3, 4]], 'equipe', title='Classement par journée')
table('Heatmap', 'dlSeries', ['jour', 'h08', 'h10', 'h12', 'h14', 'h16', 'h18', 'h20'],
      [[j] + [rnd.randint(2, 40) + (25 if 2 <= k <= 4 else 0) for k in range(7)]
       for j in ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi']],
      'jour', title='Fréquentation par créneau')
table('Horizon', 'dlSeries', ['station'] + ['h%02d' % h for h in range(24)],
      [[s] + [round(math.sin((h + k * 3) / 3.0) * 6 + rnd.uniform(-1.5, 1.5), 1) for h in range(24)]
       for k, s in enumerate(['Station 1', 'Station 2', 'Station 3'])],
      'station', title='Écart de température (°C)')
mois = ['Jan', 'Fev', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aou', 'Sep', 'Oct', 'Nov', 'Dec']
table('StreamGraph', 'dlSeries', ['genre'] + mois,
      [[g] + [round(max(1, a + b * math.sin((m + k) / 2.0) + rnd.uniform(-1, 1)), 1) for m in range(12)]
       for k, (g, a, b) in enumerate([('Rock', 8, 3), ('Jazz', 5, 2), ('Pop', 10, 4), ('Classique', 4, 1.5)])],
      'genre', title='Écoutes par genre')
table('ParallelCoords', 'dlSeries', ['modele', 'Puissance', 'Poids', 'Conso', 'Prix', 'Vitesse'],
      [['Modèle %s' % c] + [round(rnd.uniform(20, 95), 1) for _ in range(5)] for c in 'ABCDEFGH'],
      'modele', title='Comparaison de modèles')
table('WindRose', 'dlSeries', ['classe', 'N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'],
      [['0-5 m/s'] + [rnd.randint(3, 12) for _ in range(8)],
       ['5-10 m/s'] + [rnd.randint(2, 9) for _ in range(8)],
       ['10+ m/s'] + [rnd.randint(0, 5) for _ in range(8)]], 'classe', title='Rose des vents')
bands = ['f%02d' % b for b in range(1, 17)]
table('Spectrogram', 'dlSeries', ['trame'] + bands,
      [['t%02d' % (t + 1)] + [round(-60 + 55 * math.exp(-((b - (3 + t * 0.5)) ** 2) / 4.0) + rnd.uniform(-4, 4), 1)
                              for b in range(16)] for t in range(24)],
      'trame', title='Spectrogramme')

# ---- groupes (une ligne = une valeur ajoutee au groupe nomme par la colonne caption) ----
def groups(spec, defs, n, name_col='groupe'):
    rows = []
    for g, mu, sd in defs:
        for v in gauss(mu, sd, n):
            rows.append([g, v])
    return rows


table('Beeswarm', 'dlGroups', ['groupe', 'valeur'], groups(None, [('Paris', 22, 5), ('Lyon', 19, 4), ('Nice', 26, 6)], 25),
      'groupe', 'valeur', title='Températures estivales (°C)')
table('Violin', 'dlGroups', ['groupe', 'valeur'], groups(None, [('A', 50, 10), ('B', 62, 14), ('C', 45, 7)], 60),
      'groupe', 'valeur', title='Distributions par groupe')
table('Ridgeline', 'dlGroups', ['groupe', 'valeur'],
      groups(None, [('Jan', 4, 3), ('Avr', 12, 4), ('Jul', 24, 4), ('Oct', 13, 5)], 80),
      'groupe', 'valeur', title='Températures par mois')
rows = groups(None, [('Nord', 20, 4), ('Sud', 28, 5), ('Est', 24, 4), ('Ouest', 22, 6)], 30)
rows += [['Nord', 38.5], ['Sud', 12.0], ['Est', 40.0]]
table('BoxPlot', 'dlGroups', ['groupe', 'valeur'], rows, 'groupe', 'valeur', title='Températures par région (°C)')
table('Histogram', 'dlGroups', ['groupe', 'valeur'], groups(None, [('Hommes', 178, 7), ('Femmes', 165, 6.5)], 120),
      'groupe', 'valeur', title='Tailles (cm)')
table('Density', 'dlGroups', ['groupe', 'valeur'],
      groups(None, [('Avant', 50, 12), ('Après', 62, 8), ('Témoin', 55, 15)], 100),
      'groupe', 'valeur', title='Scores avant / après')
rows = []
for g, off in (('Serie A', 0), ('Serie B', 1)):
    for i in range(18):
        a = i * 20 + off * 10
        rows.append([g, a % 360, round(20 + i * 4 + off * 8 + rnd.uniform(-3, 3), 1)])
table('Polar', 'dlGroups', ['serie', 'angle', 'rayon'], rows, 'serie', 'angle,rayon', title='Spirales')
rows = []
for g, cx, cy in (('Europe', 30, 70), ('Asie', 70, 60), ('Amérique', 45, 25)):
    for i in range(6):
        rows.append([g, round(cx + rnd.uniform(-18, 18), 1), round(cy + rnd.uniform(-18, 18), 1),
                     round(rnd.uniform(5, 60), 1), '%s %d' % (g[:3], i + 1)])
table('Bubble', 'dlGroups', ['groupe', 'x', 'y', 'taille', 'nom'], rows, 'groupe', 'x,y,taille', key='nom',
      title='Marchés : x, y, taille')

# ---- liens (source, cible, valeur) -------------------------------------------
def links(name, rows, title):
    table(name, 'dlLinks', ['source', 'cible', 'valeur'], rows, 'source', 'valeur', target='cible', title=title)


links('Sankey', [['Charbon', 'Électricité', 60], ['Gaz', 'Électricité', 90], ['Gaz', 'Chaleur', 120],
                 ['Nucléaire', 'Électricité', 280], ['Renouvelables', 'Électricité', 110],
                 ['Renouvelables', 'Chaleur', 40], ['Électricité', 'Industrie', 150],
                 ['Électricité', 'Résidentiel', 170], ['Chaleur', 'Industrie', 70],
                 ['Chaleur', 'Résidentiel', 90]], 'Flux d\'énergie')
links('Alluvial', [['Écoles', 'Licence', 400], ['Écoles', 'BTS', 250], ['Licence', 'Master', 220],
                   ['Licence', 'Emploi', 150], ['BTS', 'Emploi', 190], ['BTS', 'Licence pro', 60],
                   ['Master', 'Emploi', 180], ['Master', 'Doctorat', 30], ['Licence pro', 'Emploi', 55]],
      'Parcours d\'études')
links('Chord', [['Europe', 'Asie', 30], ['Europe', 'Amérique', 45], ['Asie', 'Europe', 25],
                ['Asie', 'Amérique', 35], ['Amérique', 'Europe', 40], ['Amérique', 'Asie', 20],
                ['Afrique', 'Europe', 50], ['Europe', 'Afrique', 12], ['Asie', 'Afrique', 18]],
      'Échanges entre régions')
links('ArcDiagram', [['Alice', 'Bruno', 3], ['Alice', 'Claire', 2], ['Bruno', 'David', 4], ['Claire', 'David', 1],
                     ['David', 'Emma', 5], ['Emma', 'Alice', 2], ['Bruno', 'Emma', 1], ['Claire', 'Félix', 3],
                     ['Félix', 'Emma', 2]], 'Relations')
links('Network', [['Alice', 'Bruno', 3], ['Alice', 'Claire', 2], ['Bruno', 'David', 4], ['Claire', 'David', 1],
                  ['David', 'Emma', 5], ['Emma', 'Alice', 2], ['Bruno', 'Emma', 1], ['Claire', 'Félix', 3],
                  ['Félix', 'Emma', 2], ['Gaëlle', 'Alice', 1]], 'Réseau de contacts')
links('Flowchart', [['Début', 'Saisie', 1], ['Saisie', 'Validation', 1], ['Validation', 'Accepté ?', 1],
                    ['Accepté ?', 'Traitement', 1], ['Accepté ?', 'Rejet', 1], ['Traitement', 'Archivage', 1],
                    ['Rejet', 'Saisie', 1], ['Archivage', 'Fin', 1]], 'Processus de traitement')
links('Sequence', [['Client', 'Serveur', 1], ['Serveur', 'Base', 1], ['Base', 'Serveur', 0],
                   ['Serveur', 'Cache', 1], ['Cache', 'Serveur', 0], ['Serveur', 'Client', 0]],
      'Requête client')

# ---- arbres ------------------------------------------------------------------
def N(nom, valeur=None, kids=None, **extra):
    return dict(nom=nom, valeur=valeur, enfants=kids or [], extra=extra)


tree('Treemap', N('Monde', None, [
    N('Europe', None, [N('France', 67), N('Allemagne', 83), N('Espagne', 48), N('Italie', 59)]),
    N('Asie', None, [N('Chine', 140), N('Inde', 140), N('Japon', 124)]),
    N('Amérique', None, [N('États-Unis', 33), N('Brésil', 21), N('Mexique', 13)]),
    N('Afrique', None, [N('Nigeria', 22), N('Égypte', 11)])]), 'Population (M)')
tree('Sunburst', N('Budget', None, [
    N('Personnel', None, [N('Salaires', 400), N('Formation', 40), N('Primes', 60)]),
    N('Fonctionnement', None, [N('Loyers', 120), N('Énergie', 45), N('Fournitures', 30)]),
    N('Investissement', None, [N('Matériel', 150), N('Logiciels', 80)])]), 'Budget annuel (k€)')
tree('Icicle', N('Disque', None, [
    N('Documents', None, [N('Rapports', 12), N('Tableurs', 8), N('Archives', 25)]),
    N('Médias', None, [N('Photos', 60), N('Vidéos', 140), N('Musique', 35)]),
    N('Système', None, [N('Programmes', 55), N('Données', 20)])]), 'Espace disque (Go)')
tree('CirclePacking', N('Ventes', None, [
    N('Nord', None, [N('Produit A', 40), N('Produit B', 25), N('Produit C', 12)]),
    N('Sud', None, [N('Produit A', 30), N('Produit B', 45)]),
    N('Ouest', None, [N('Produit A', 18), N('Produit C', 28), N('Produit D', 9)])]), 'Ventes par zone')
tree('SankeyTree', N('Énergie', None, [
    N('Électricité', None, [N('Nucléaire', 280), N('Renouvelables', 110), N('Gaz', 90)]),
    N('Chaleur', None, [N('Gaz', 120), N('Bois', 40)]),
    N('Transport', None, [N('Pétrole', 200), N('Biocarburants', 20)])]), 'Sources d\'énergie')
tree('Dendrogram', N('Vivant', None, [
    N('Animaux', None, [N('Mammifères', None, [N('Chat', 1), N('Chien', 1), N('Cheval', 1)]),
                        N('Oiseaux', None, [N('Aigle', 1), N('Moineau', 1), N('Pingouin', 1)])]),
    N('Végétaux', None, [N('Arbres', None, [N('Chêne', 1), N('Pin', 1)]),
                         N('Fleurs', None, [N('Rose', 1), N('Tulipe', 1)])])]), 'Classification')
tree('OrgChart', N('Direction générale', None, [
    N('Finance', None, [N('Comptabilité'), N('Contrôle de gestion')]),
    N('Technique', None, [N('Développement'), N('Infrastructure'), N('Support')]),
    N('Commercial', None, [N('France'), N('Export')])]), 'Organigramme', values='')
tree('MindMap', N('Site web', None, [
    N('Contenu', None, [N('Textes'), N('Images'), N('Vidéos')]),
    N('Technique', None, [N('Frontend'), N('Backend'), N('Hébergement')]),
    N('Marketing', None, [N('SEO'), N('Réseaux'), N('Newsletter')]),
    N('Équipe', None, [N('Design'), N('Développement')]),
    N('Budget', None, [N('Licences'), N('Prestataires')])]), 'Projet de site web', values='')

# ---- nouveaux types (Line, Bar, Area, Scatter, Venn, Choropleth) ------------------
table('Line', 'dlSeries', ['ville'] + mois,
      [[v] + [round(b - a * math.cos((m + 0.5) * math.pi / 6) + rnd.uniform(-0.8, 0.8), 1) for m in range(12)]
       for v, b, a in (('Paris', 12, 8), ('Madrid', 16, 10), ('Oslo', 6, 11))],
      'ville', title='Température moyenne par mois (°C)')
table('Bar', 'dlSeries', ['produit', 'T1', 'T2', 'T3', 'T4'],
      [['Logiciels', 120, 135, 150, 180], ['Services', 80, 85, 95, 100], ['Matériel', 60, 55, 70, 90]],
      'produit', title='Chiffre d\'affaires par trimestre (k€)')
table('Area', 'dlSeries', ['source'] + [str(2013 + k) for k in range(12)],
      [['Solaire'] + [round(2 + k * 2.2, 1) for k in range(12)],
       ['Éolien'] + [round(10 + k * 3, 1) for k in range(12)],
       ['Hydraulique'] + [round(55 + 6 * math.sin(k / 1.7), 1) for k in range(12)],
       ['Nucléaire'] + [round(400 - k * 3.5, 1) for k in range(12)]],
      'source', title='Production électrique par source (TWh)')
rows = []
for g, off in (('Débutants', 0), ('Confirmés', 3)):
    for i in range(25):
        x = round(2 + i * 0.9 + 3 * math.sin(i * 1.7 + off), 1)
        rows.append([g, x, round(min(20, 4 + off + 0.45 * x + 1.8 * math.sin(i * 2.3 + off * 2)), 1), '%s %d' % (g[:3], i + 1)])
table('Scatter', 'dlGroups', ['groupe', 'heures', 'note', 'nom'], rows, 'groupe', 'heures,note', key='nom',
      title='Heures de révision et note obtenue')
table('Venn', 'dlRecords', ['ensemble', 'taille'],
      [['Delphi', 40], ['SQL', 30], ['Web', 24], ['Delphi & SQL', 16], ['Delphi & Web', 8], ['SQL & Web', 9],
       ['Delphi & SQL & Web', 5]], 'ensemble', 'taille', title='Compétences de l\'équipe (personnes)')
table('Choropleth', 'dlRecords', ['pays', 'population'],
      [['FRA', 68], ['DEU', 83], ['ITA', 59], ['ESP', 48], ['GBR', 67], ['PRT', 10], ['NLD', 18], ['BEL', 12],
       ['CHE', 9], ['SWE', 10], ['NOR', 5], ['POL', 38], ['USA', 335], ['CAN', 40], ['MEX', 128], ['BRA', 215],
       ['ARG', 46], ['CHN', 1410], ['IND', 1430], ['JPN', 124], ['AUS', 26], ['ZAF', 60], ['EGY', 112],
       ['RUS', 144]], 'pays', 'population', title='Population (millions)')

# ---- nouveaux types (Pareto, Marimekko, Sparkline, Hexbin, Timeline, Pert) ---------
table('Pareto', 'dlRecords', ['cause', 'incidents'],
      [['Mauvais réglage', 128], ['Panne capteur', 74], ['Erreur de saisie', 45], ['Usure outil', 31],
       ['Coupure réseau', 19], ['Poussière', 11], ['Autres', 9]],
      'cause', 'incidents', title='Causes d\'arrêt de production (incidents)')
table('Marimekko', 'dlSeries', ['produit', 'Europe', 'Amérique', 'Asie', 'Afrique'],
      [['Logiciels', 180, 220, 140, 20], ['Services', 120, 90, 110, 30], ['Matériel', 60, 40, 150, 25]],
      'produit', title='Chiffre d\'affaires par région et par produit (M€)')
table('Sparkline', 'dlSeries', ['indicateur'] + mois,
      [[v] + [round(b + a * math.sin((m + k) / 1.8) + rnd.uniform(-2, 2), 1) for m in range(12)]
       for k, (v, b, a) in enumerate((('Visites', 50, 12), ('Ventes', 30, 9), ('Marge', 20, 5), ('Retours', 8, 4)))],
      'indicateur', title='Indicateurs mensuels')
rows = []
for g, cx, cy, sx, sy in (('Groupe A', 30, 35, 9, 7), ('Groupe B', 62, 58, 12, 10)):
    for i in range(300):
        rows.append([g, round(rnd.gauss(cx, sx), 1), round(rnd.gauss(cy, sy) + 0.15 * (rnd.gauss(cx, sx) - cx), 1)])
table('Hexbin', 'dlGroups', ['groupe', 'x', 'y'], rows, 'groupe', 'x,y', title='Densité de mesures')
table('Timeline', 'dlRecords', ['evenement', 'debut', 'fin'],
      [['Lancement du projet', D(2026, 1, 12), D(2026, 1, 12)], ['Phase d\'analyse', D(2026, 1, 12), D(2026, 2, 20)],
       ['Prototype', D(2026, 2, 23), D(2026, 4, 3)], ['Revue de conception', D(2026, 3, 10), D(2026, 3, 10)],
       ['Développement', D(2026, 4, 6), D(2026, 7, 10)], ['Version bêta', D(2026, 6, 1), D(2026, 6, 1)],
       ['Recette', D(2026, 7, 13), D(2026, 8, 7)], ['Mise en production', D(2026, 9, 1), D(2026, 9, 1)],
       ['Support renforcé', D(2026, 9, 1), D(2026, 10, 2)]],
      'evenement', 'debut,fin', title='Chronologie du projet')
table('Pert', 'dlLinks', ['predecesseur', 'tache', 'duree'],
      [['', 'Cadrage', 3], ['Cadrage', 'Conception', 5], ['Cadrage', 'Maquettes', 4],
       ['Conception', 'Développement', 10], ['Maquettes', 'Développement', 10],
       ['Développement', 'Tests', 4], ['Conception', 'Documentation', 6],
       ['Tests', 'Formation', 3], ['Documentation', 'Formation', 3], ['Formation', 'Livraison', 1]],
      'predecesseur', 'duree', target='tache', title='Réseau de tâches (jours)')

# ---- nouveaux types (Tornado, Waffle, UpSet, Contour, ControlChart) --------------
ages = ['0-9', '10-19', '20-29', '30-39', '40-49', '50-59', '60-69', '70-79', '80+']
table('Tornado', 'dlSeries', ['sexe'] + ages,
      [['Hommes', 3.9, 4.1, 4.0, 4.2, 4.3, 4.2, 3.8, 2.7, 1.2], ['Femmes', 3.7, 3.9, 3.9, 4.2, 4.4, 4.4, 4.2, 3.4, 2.1]],
      'sexe', title='Pyramide des âges (millions)')
table('Waffle', 'dlRecords', ['appareil', 'part'],
      [['Mobile', 54], ['Ordinateur', 33], ['Tablette', 9], ['Autres', 4]],
      'appareil', 'part', title='Visites par type d\'appareil (%)')
table('UpSet', 'dlRecords', ['ensembles', 'effectif'],
      [['Delphi', 12], ['SQL', 9], ['Web', 14], ['Python', 7], ['Delphi+SQL', 8], ['SQL+Web', 6], ['Delphi+Web', 3],
       ['SQL+Python', 4], ['Web+Python', 5], ['Delphi+SQL+Web', 5], ['SQL+Web+Python', 2]],
      'ensembles', 'effectif', title='Compétences de l\'équipe (personnes)')
rows = []
for g, cx, cy, sx, sy in (('Groupe A', 30, 35, 9, 7), ('Groupe B', 62, 58, 12, 10)):
    for i in range(250):
        rows.append([g, round(rnd.gauss(cx, sx), 1), round(rnd.gauss(cy, sy), 1)])
table('Contour', 'dlGroups', ['groupe', 'x', 'y'], rows, 'groupe', 'x,y', title='Densité de mesures')
table('ControlChart', 'dlSeries', ['serie'] + [str(i) for i in range(1, 37)],
      [['Mesure'] + [round(10 + rnd.gauss(0, 0.05) + (0.2 if i == 24 else 0) + (0.06 if i > 28 else 0), 3)
                     for i in range(1, 37)]],
      'serie', title='Diamètre de pièces (mm)')

table('Renko', 'dlRecords', ['jour', 'cloture'],
      [['J%d' % (i + 1), round(100 + 14 * math.sin(i / 5) + 6 * math.sin(i / 1.7) + i * 0.25, 2)] for i in range(80)],
      'jour', 'cloture', title='Cours de clôture (briques de 5 €)')
table('Kagi', 'dlRecords', ['jour', 'cloture'],
      [['J%d' % (i + 1), round(100 + 12 * math.sin(i / 6) + 7 * math.sin(i / 1.9) - i * 0.1, 2)] for i in range(80)],
      'jour', 'cloture', title='Cours de clôture (inversion de 5 €)')
table('RadialBar', 'dlRecords', ['objectif', 'avancement'],
      [['Ventes', 82], ['Marketing', 68], ['Support', 54], ['R&D', 41], ['Qualité', 27]],
      'objectif', 'avancement', title='Avancement des objectifs (%)')
table('FanChart', 'dlSeries', ['serie'] + ['M%d' % (i + 1) for i in range(12)],
      [['Prévision'] + [round(100 + 3 * i + 2 * math.sin(i / 2), 1) for i in range(12)],
       ['Bas 80 %'] + [round(100 + 3 * i + 2 * math.sin(i / 2) - (3 + 1.6 * i), 1) for i in range(12)],
       ['Haut 80 %'] + [round(100 + 3 * i + 2 * math.sin(i / 2) + (3 + 1.6 * i), 1) for i in range(12)],
       ['Bas 95 %'] + [round(100 + 3 * i + 2 * math.sin(i / 2) - (5 + 2.8 * i), 1) for i in range(12)],
       ['Haut 95 %'] + [round(100 + 3 * i + 2 * math.sin(i / 2) + (5 + 2.8 * i), 1) for i in range(12)]],
      'serie', title='Prévision des ventes (k€) et incertitude')
rows = []
for i in range(30):
    a = 100 + i * 2.5 + 4 * math.sin(i * 1.3)
    rows.append(['Patients', round(a, 1), round(a - 1.5 + 3 * math.sin(i * 2.1 + 1), 1), 'P%d' % (i + 1)])
table('BlandAltman', 'dlGroups', ['groupe', 'methodeA', 'methodeB', 'patient'], rows, 'groupe', 'methodeA,methodeB',
      key='patient', title='Tension artérielle : tensiomètre A et B (mmHg)')
rows = []
for gi, (g, ca, cb) in enumerate((('Cultures', 45, 35), ('Forêts', 25, 40), ('Prairies', 15, 50))):
    for i in range(8):
        a = ca + 6 * math.sin(i * 1.9 + gi)
        b = cb + 6 * math.sin(i * 2.7 + gi * 2)
        rows.append([g, round(a, 1), round(b, 1), round(100 - a - b, 1), '%s %d' % (g[:3], i + 1)])
table('Ternary', 'dlGroups', ['groupe', 'sable', 'limon', 'argile', 'echantillon'], rows, 'groupe', 'sable,limon,argile',
      key='echantillon', title='Texture des sols (sable / limon / argile, %)')
rows = []
for i in range(60):
    g = i // 20
    rows.append(['P%d' % (i + 1), round(5 + 0.8 * g + 0.5 * math.sin(i * 1.3), 2), round(3.4 - 0.3 * g + 0.3 * math.sin(i * 2.1 + g), 2),
                 round(1.5 + 2.2 * g + 0.4 * math.sin(i * 1.7), 2), round(0.3 + 0.7 * g + 0.15 * math.sin(i * 2.9), 2)])
table('Splom', 'dlSeries', ['plante', 'Sépale long.', 'Sépale larg.', 'Pétale long.', 'Pétale larg.'], rows, 'plante',
      title='Mesures de 60 plantes (cm), couleur = longueur du pétale')
rows = []
for g, f0 in (('Avant adaptation', 0), ('Après adaptation', 1)):
    for i in range(21):
        f = i / 20
        if f0 == 0:
            r, x = 1.2 + 0.9 * math.cos(f * 5), 1.6 * math.sin(f * 5.5)
        else:
            r, x = 1 + 0.25 * math.cos(f * 5), 0.4 * math.sin(f * 5.5)
        rows.append([g, round(r, 3), round(x, 3), '%.2f GHz' % (1 + f)])
table('Smith', 'dlGroups', ['serie', 'r', 'x', 'frequence'], rows, 'serie', 'r,x', key='frequence',
      title='Impédance d\'une antenne de 1 à 2 GHz (normalisée)')
table('WordCloud', 'dlRecords', ['mot', 'poids'],
      [['Delphi', 100],
       ['VCL', 85],
       ['FireMonkey', 60],
       ['Component', 70],
       ['Object Pascal', 55],
       ['Unit', 40],
       ['Package', 38],
       ['Form', 45],
       ['Event', 42],
       ['Property', 48],
       ['Class', 52],
       ['Record', 30],
       ['Generics', 36],
       ['Thread', 33],
       ['FireDAC', 58],
       ['DataSet', 44],
       ['Grid', 28],
       ['Chart', 50],
       ['Canvas', 35],
       ['Bitmap', 26],
       ['Registry', 18],
       ['Compiler', 32],
       ['Debugger', 30],
       ['IDE', 34],
       ['Style', 22],
       ['Interface', 31],
       ['Exception', 24],
       ['Stream', 20],
       ['Message', 16],
       ['Handle', 12]],
      'mot', 'poids', title='Vocabulaire Delphi (fréquence relative)')
assert len(SPECS) == 69, len(SPECS)

# ----------------------------------------------------------------------------
# Ecriture des fichiers
# ----------------------------------------------------------------------------
def fmt_csv(v, french):
    if isinstance(v, datetime.date):
        return v.strftime('%d/%m/%Y')
    if isinstance(v, float) and french:
        return repr(v).replace('.', ',')
    return v


def jsonable(v):
    return v.isoformat() if isinstance(v, datetime.date) else v


def xmlval(v):
    return v.isoformat() if isinstance(v, datetime.date) else str(v)


def flat_tree(node, parent, out):
    idx = len(out) + 1
    out.append([idx, parent if parent else '', node['nom'], node['valeur'] if node['valeur'] is not None else ''])
    for k in node['enfants']:
        flat_tree(k, idx, out)


def json_node(n, with_value):
    d = {'nom': n['nom']}
    d.update(n['extra'])
    if with_value and n['valeur'] is not None:
        d['valeur'] = n['valeur']
    if n['enfants']:
        d['enfants'] = [json_node(k, with_value) for k in n['enfants']]
    return d


def xml_node(n, with_value, depth):
    pad = '  ' * depth
    attrs = ' nom=%s' % quoteattr(n['nom'])
    for k, v in n['extra'].items():
        attrs += ' %s=%s' % (k, quoteattr(str(v)))
    if with_value and n['valeur'] is not None:
        attrs += ' valeur=%s' % quoteattr(str(n['valeur']))
    if not n['enfants']:
        return '%s<n%s/>\n' % (pad, attrs)
    s = '%s<n%s>\n' % (pad, attrs)
    for k in n['enfants']:
        s += xml_node(k, with_value, depth + 1)
    return s + '%s</n>\n' % pad


def write(path, text, bom=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8-sig' if bom else 'utf-8', newline='\n') as f:
        f.write(text)


for old in os.listdir(DATA) if os.path.isdir(DATA) else []:
    os.remove(os.path.join(DATA, old))
if os.path.isdir(WEB):
    for old in os.listdir(WEB):
        if old.endswith(('.json', '.xml')):
            os.remove(os.path.join(WEB, old))

for i, s in enumerate(SPECS):
    name = s['name']
    french = (i % 2 == 0)
    delim = ';' if french else ','
    if s['tree'] is not None:
        with_value = bool(s['values'])
        flat = []
        flat_tree(s['tree'], 0, flat)
        extra_cols = []
        buf = io.StringIO()
        w = csv.writer(buf, delimiter=delim, lineterminator='\n')
        w.writerow(['id', 'parent', 'nom'] + (['valeur'] if with_value else []))
        for r in flat:
            w.writerow(r[:3] + ([r[3]] if with_value else []))
        js = json.dumps(json_node(s['tree'], with_value), ensure_ascii=False, indent=2) + '\n'
        xm = '<?xml version="1.0" encoding="UTF-8"?>\n' + xml_node(s['tree'], with_value, 0)
    else:
        cols, rows = s['cols'], s['rows']
        buf = io.StringIO()
        w = csv.writer(buf, delimiter=delim, lineterminator='\n')
        w.writerow(cols)
        for r in rows:
            w.writerow([fmt_csv(v, french) for v in r])
        js = '[\n' + ',\n'.join('  ' + json.dumps({c: jsonable(v) for c, v in zip(cols, r)}, ensure_ascii=False)
                                for r in rows) + '\n]\n'
        attr_style = (i % 2 == 0)
        xm = '<?xml version="1.0" encoding="UTF-8"?>\n<donnees>\n'
        for r in rows:
            if attr_style:
                xm += '  <ligne %s/>\n' % ' '.join('%s=%s' % (c, quoteattr(xmlval(v))) for c, v in zip(cols, r))
            else:
                xm += '  <ligne>%s</ligne>\n' % ''.join('<%s>%s</%s>' % (c, escape(xmlval(v)), c)
                                                         for c, v in zip(cols, r))
        xm += '</donnees>\n'
    write(os.path.join(DATA, name + '.csv'), buf.getvalue(), bom=True)
    write(os.path.join(DATA, name + '.json'), js)
    write(os.path.join(DATA, name + '.xml'), xm)
    write(os.path.join(WEB, name + '.json'), js)
    write(os.path.join(WEB, name + '.xml'), xm)

# ----------------------------------------------------------------------------
# LISEZMOI du dossier web
# ----------------------------------------------------------------------------
lines = ['Dossier demo_Delphi : fichiers JSON et XML lus par la démo Dergen Charts',
         '(scénarios "Web JSON" et "Web XML" de chaque diagramme). Fichiers générés par make_demo_data.py.', '',
         'A déposer sur le site, dans :  https://www.derriennic.fr/demo_Delphi/',
         '(adresse définie par la constante DemoWebBase de Demo\\Dergen.Chart.Demo.Files.pas ;',
         ' l\'adresse complète reste modifiable dans la démo, zone "source").', '',
         'Pour chaque diagramme X : X.json et X.xml (UTF-8). Les mêmes fichiers, plus X.csv, sont dans Demo\\data\\.',
         'Le serveur doit les servir en accès direct (GET, sans authentification) ; HTTPS : certificat valide.', '',
         'Diagramme        | Layout      | Mapping (CaptionField ; ValueFields)', '-' * 70]
for s in SPECS:
    lines.append('%-16s | %-11s | %s ; %s' % (s['name'], s['layout'], s['caption'] or '-', s['values'] or '-'))
lines += ['', 'Arbres (Treemap, Sunburst, Icicle, CirclePacking, SankeyTree, Dendrogram, OrgChart, MindMap) :',
          '  JSON : objets imbriqués (propriété "enfants"), lus avec ChildrenField = enfants',
          '  XML  : éléments <n nom=".." valeur=".."> imbriqués, lus avec Nested = True',
          '  CSV  : table à plat (id, parent, nom, valeur), lue avec KeyField = id et ParentField = parent']
write(os.path.join(WEB, 'LISEZMOI.txt'), '\n'.join(lines) + '\n')

# ----------------------------------------------------------------------------
# Pascal : uses + DefineScenarios
# ----------------------------------------------------------------------------
def pas_str(t):
    return "'" + t.replace("'", "''") + "'"


calls = []
for s in SPECS:
    calls.append("  AddFileScenarios(T%sCtrl, %s, %s, %s, %s, '', '', %s, %s, %s, %s,\n    %s);" % (
        s['name'], pas_str(s['name']), s['layout'], pas_str(s['caption']), pas_str(s['values']),
        pas_str(s['key']), pas_str(s['parent']), pas_str(s['target']),
        'True' if s['tree'] is not None else 'False', pas_str(s['title'])))
units = ', '.join('Dergen.Chart.%s' % s['name'] for s in SPECS)
units_wrapped = re.sub(r'(.{1,96})(, |$)', lambda m: m.group(1) + (',\n  ' if m.group(2) else ''), units).rstrip(',\n ')

path = os.path.join(ROOT, 'Demo', 'Dergen.Chart.Demo.Files.pas')
src = open(path, encoding='utf-8-sig').read()
a = src.index('procedure TDemoFileSources.DefineScenarios;')
b = src.index('\nend;\n', a) + len('\nend;\n')
src = src[:a] + 'procedure TDemoFileSources.DefineScenarios;\nbegin\n' + '\n'.join(calls) + '\nend;\n' + src[b:]
u0 = src.index('uses\n')
u1 = src.index(';\n', u0) + 2
src = src[:u0] + 'uses\n  Winapi.Windows, System.SysUtils, System.Classes, System.StrUtils, System.Generics.Collections,\n  Dergen.Chart.Base, Dergen.Chart.Data, Dergen.Chart.Data.Docs,\n  ' + units_wrapped + ';\n' + src[u1:]
open(path, 'w', encoding='utf-8-sig', newline='\n').write(src)
print(len(SPECS), 'diagrammes,', len(os.listdir(DATA)), 'fichiers dans Demo/data')
