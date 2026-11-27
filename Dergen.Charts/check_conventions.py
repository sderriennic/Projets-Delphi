#!/usr/bin/env python3
"""Lint des conventions du projet Dergen.Chart (sans compilateur Delphi)."""
import re, glob, os, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))
err = []
units = {os.path.basename(f)[:-4] for f in glob.glob('Sources/Dergen.Chart.*.pas')}
for f in sorted([x for x in glob.glob('**/*.pas', recursive=True) + glob.glob('**/*.dpr', recursive=True)+ glob.glob('*.dpk') if not x.startswith('_')]):
    b = open(f, 'rb').read()
    if not b.startswith(b'\xef\xbb\xbf'): err.append(f'{f}: BOM UTF-8 manquant')
    t = b.decode('utf-8-sig', 'replace')
    if t.count('\r\n') != t.count('\n') and '\r\n' in t: err.append(f'{f}: fins de ligne mixtes')
    for m in re.finditer(r'(?im)^\s*(Dergen\.Chart\.[\w.]+)', t):
        pass
    # Delphi 10.2 : pas de var/const inline, ni for var (10.3+)
    for i, ln in enumerate(t.split('\n'), 1):
        code = re.sub(r"'[^']*'", "''", ln.split('//')[0])
        if re.match(r'^\s+var\s+\w+\s*(:[^;)]*)?:=', code) or re.match(r'^\s+const\s+\w+\s*=', code) or re.search(r'\bfor\s+(var|const)\s', code):
            err.append(f'{f}:{i}: declaration inline (non supportee en Delphi 10.2)')
    uses = re.findall(r'(?is)\buses\b(.*?);', t)
    for u in uses:
        for n in [x[:-4] if x.endswith('.pas') else x for x in re.findall(r'Dergen\.Chart\.[\w.]+', u)]:
            if n not in units and not n.startswith(('Dergen.Chart.Demo','Dergen.Chart.Tests','Dergen.Chart.Perf')): err.append(f'{f}: unité inconnue {n}')
    if f.startswith('Sources') and f.endswith('.pas'):
        f = os.path.basename(f)
        un = re.search(r'(?im)^unit\s+([\w.]+)', t)
        if not un or un.group(1)+'.pas' != f: err.append(f'{f}: nom d\'unité incohérent')
        if re.search(r'(?m)^procedure Register\b', t) and f != 'Dergen.Chart.Register.pas': err.append(f'{f}: Register hors unité centrale')
        if not f.startswith(('Dergen.Chart.Render','Dergen.Chart.Register')) and not re.search(r'\{\$R\s', t) and False: pass
# composants publiés : classes T*Ctrl / feeds
reg = open('Sources/Dergen.Chart.Register.pas', encoding='utf-8-sig').read()
for f in sorted(glob.glob('Sources/Dergen.Chart.*.pas')):
    t = open(f, encoding='utf-8-sig').read()
    for c in re.findall(r'(?m)^\s*(T\w+)\s*=\s*class\((?:TChartBase|TCartesianChart|TXYChart|TSeriesChart|TRadialChart|TAngularChart|TTreeChart|TGraphChart|TChartFeed|TChartDataFeed)\b', t):
        if c in ('TChartFeed','TDocFeed','TRadialChart','TCartesianChart','TXYChart','TSeriesChart','TAngularChart','TTreeChart','TGraphChart','TFlowChart') or c.endswith('Base'): continue
        if c not in reg and re.search(r'(?m)^\s*published', t): err.append(f'{f}: {c} absent de Register')
for r in re.findall(r"\{\$R '([^']+)'\}", reg):
    if not os.path.exists(r.replace('\\', '/')): err.append(f'Register: ressource introuvable {r}')
for dpk in glob.glob('*.dpk'):
    t = open(dpk, encoding='utf-8-sig').read()
    for n, pth in re.findall(r"(Dergen\.Chart\.[\w.]+)\s+in\s+'([^']+)'", t):
        if n not in units or not os.path.exists(pth.replace('\\', '/')): err.append(f'{dpk}: {pth} introuvable')
for dpr in glob.glob('*/*.dpr'):
    t = open(dpr, encoding='utf-8-sig').read()
    d = os.path.dirname(dpr)
    for pth in re.findall(r"\bin '([^']+\.pas)'", t):
        if not os.path.exists(os.path.normpath(os.path.join(d, pth.replace('\\', '/')))): err.append(f'{dpr}: {pth} introuvable')
# parametres de routines : prefixe A (ex. AValue, AX) - convention Delphi (FixInsight C107)
_hdr = re.compile(r'(?im)^[ \t]*(?:class\s+)?(?:procedure|function|constructor|destructor)\s+[\w.<>,]+\s*\(((?:[^()]|\([^()]*\))*)\)')
for f in sorted(glob.glob('Sources/*.pas') + glob.glob('Demo*/*.pas') + glob.glob('Tests/*.pas')):
    t = open(f, encoding='utf-8-sig').read()
    for m in _hdr.finditer(t):
        for grp in m.group(1).split(';'):
            if ':' not in grp: continue
            for nm in re.sub(r'^\s*(const|var|out)\s+', '', grp.split(':')[0].strip(), flags=re.I).split(','):
                nm = nm.strip()
                if nm and not re.match(r'^A[A-Z0-9_]', nm): err.append(f'{os.path.basename(f)}: parametre {nm} sans prefixe A')
print('\n'.join(err) or 'OK'); sys.exit(1 if err else 0)
