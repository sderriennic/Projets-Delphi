# Genere Sources/Dergen.Chart.GeoData.pas : contours simplifies du monde (donnees johan/world.geo.json)
import json, math, sys
SRC = sys.argv[1] if len(sys.argv) > 1 else '/tmp/geo/world.json'
TOL = float(sys.argv[2]) if len(sys.argv) > 2 else 0.30
MINAREA = 0.25   # deg2 : on ecarte les micro-iles

def dp(pts, tol):
    if len(pts) < 3: return pts
    keep = [False]*len(pts); keep[0] = keep[-1] = True
    st = [(0, len(pts)-1)]
    while st:
        a, b = st.pop()
        ax, ay = pts[a]; bx, by = pts[b]
        dx, dy = bx-ax, by-ay; L = math.hypot(dx, dy)
        best, bi = -1, -1
        for i in range(a+1, b):
            px, py = pts[i]
            d = math.hypot(px-ax, py-ay) if L == 0 else abs(dy*(px-ax)-dx*(py-ay))/L
            if d > best: best, bi = d, i
        if best > tol:
            keep[bi] = True; st.append((a, bi)); st.append((bi, b))
    return [p for p, k in zip(pts, keep) if k]

def area(r):
    return abs(sum(r[i][0]*r[(i+1) % len(r)][1]-r[(i+1) % len(r)][0]*r[i][1] for i in range(len(r))))/2

d = json.load(open(SRC))
recs = []
for f in d['features']:
    iso = f.get('id') or ''; name = f['properties']['name']
    if iso == 'ATA': continue
    g = f['geometry']
    polys = g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]
    rings = []
    for poly in polys:
        r = poly[0]
        if area(r) < MINAREA and len(polys) > 1: continue
        s = dp(r[:-1] if r[0] == r[-1] else r, TOL)
        if len(s) < 3: continue
        rings.append(s)
    if not rings:   # petit pays : garder le plus grand anneau
        r = max((p[0] for p in polys), key=area)
        rings = [dp(r[:-1], TOL/3) or r]
    recs.append((iso, name, rings))

def enc(ring):
    q = [(round((x+180)*10), round((y+90)*10)) for x, y in ring]
    out = [str(q[0][0]), str(q[0][1])]
    for i in range(1, len(q)):
        out += [str(q[i][0]-q[i-1][0]), str(q[i][1]-q[i-1][1])]
    return ','.join(out)

lines = []
npts = 0
for iso, name, rings in recs:
    name = name.replace("'", "''").replace('|', '/')
    txt = iso + '|' + name + '|' + ';'.join(enc(r) for r in rings)
    npts += sum(len(r) for r in rings)
    first = True
    while txt:
        chunk, txt = txt[:200], txt[200:]
        lines.append(('' if first else '+') + chunk)
        first = False

def lit(s):  # name may contain non-ascii: keep (BOM utf-8)
    return "'" + s + "'"
with open('Sources/Dergen.Chart.GeoData.pas', 'w', encoding='utf-8-sig', newline='\n') as o:
    o.write("unit Dergen.Chart.GeoData;\n\n")
    o.write("{ Contours simplifies des pays du monde (Delphi 10.2) - genere par make_geodata.py, ne pas modifier\n")
    o.write("  Source : johan/world.geo.json (domaine public) ; simplification Douglas-Peucker (%.2f deg)\n" % TOL)
    o.write("  Format d'une ligne : 'ISO3|Nom|anneau;anneau' ; anneau = x,y,dx,dy,dx,dy... (dixiemes de degre,\n")
    o.write("  x = lon + 180, y = lat + 90, premiers x,y absolus puis ecarts) ; '+' en tete = suite de la ligne precedente }\n\n")
    o.write("interface\n\nconst\n  ChartGeoLineCount = %d;\n\n  ChartGeoLines: array[0..%d] of string = (\n" % (len(lines), len(lines)-1))
    for i, l in enumerate(lines):
        o.write("    " + lit(l) + (",\n" if i < len(lines)-1 else "\n"))
    o.write("  );\n\nimplementation\n\nend.\n")
print(len(recs), 'pays', npts, 'points', len(lines), 'lignes')
