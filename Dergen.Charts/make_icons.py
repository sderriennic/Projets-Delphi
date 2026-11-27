import math, struct, zlib

W = H = 24
C = 11.5
BG = (255, 0, 255)  # couleur transparente (pixel bas-gauche)


def build(fn):
    px = [[BG] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            dx, dy = x - C, C - y
            rho = math.hypot(dx, dy)
            comp = math.degrees(math.atan2(dx, dy)) % 360  # 0 = nord, sens horaire
            px[y][x] = fn(x, y, rho, comp, dx, dy)
    return px


def radar(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (0, 210, 0)
    col = (8, 36, 10)
    sw = 40.0
    diff = (sw - comp) % 360  # retard derriere le balayage
    if diff <= 60:
        col = (0, 105, 20) if diff > 18 else (0, 150, 30)
    if abs(rho - 7) < 0.55 or abs(rho - 3.4) < 0.55:
        col = (0, 170, 0)
    if abs(dx) < 0.6 or abs(dy) < 0.6:
        col = (0, 150, 0)
    # ligne de balayage
    a = math.radians(sw)
    dist = abs(dx * math.cos(a) - dy * math.sin(a))
    along = dx * math.sin(a) + dy * math.cos(a)
    if dist < 0.7 and 0 <= along <= 10.3:
        col = (150, 255, 150)
    # cibles
    if (x, y) in ((8, 6), (9, 6), (8, 7), (9, 7)):
        col = (255, 225, 0)
    if (x, y) in ((14, 14), (15, 14), (14, 15), (15, 15)):
        col = (255, 60, 40)
    return col


def polar(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (110, 110, 110)
    col = (250, 250, 250)
    if abs(rho - 7) < 0.55 or abs(rho - 3.4) < 0.55:
        col = (195, 195, 195)
    if abs(dx) < 0.55 or abs(dy) < 0.55 or abs(abs(dx) - abs(dy)) < 0.55:
        col = (215, 215, 215)
    phi = math.radians(comp)
    r = 9.6 * abs(math.sin(2 * phi))
    if rho < r:
        col = (165, 198, 232)
    if abs(rho - r) < 0.75 and rho > 0.5:
        col = (31, 100, 180)
    return col



SITES = [(5, 6), (16, 4), (19, 14), (8, 16), (12, 11)]
CELLCOL = [(165, 198, 232), (250, 214, 165), (181, 226, 190), (233, 189, 215), (255, 241, 168)]


def voronoi(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (110, 110, 110)
    d = sorted((math.hypot(x - sx, y - sy), i) for i, (sx, sy) in enumerate(SITES))
    if d[1][0] - d[0][0] < 1.1:
        return (70, 70, 70)
    for sx, sy in SITES:
        if math.hypot(x - sx, y - sy) < 1.6:
            return (40, 40, 40)
    return CELLCOL[d[0][1]]


WR_LEN = [9.6, 6, 8, 4, 7.5, 5, 9, 6.5]


def windrose(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (110, 110, 110)
    sec = int(round(comp / 45.0)) % 8
    off = abs(comp - sec * 45.0)
    off = min(off, 360 - off)
    L = WR_LEN[sec]
    if off <= 17 and rho <= L:
        if rho <= L * 0.5:
            return (49, 130, 189)
        return (158, 202, 225)
    if abs(rho - 7) < 0.55 or abs(rho - 3.4) < 0.55:
        return (200, 200, 200)
    return (250, 250, 250)

def _seg_pts(p0, p1, n=60):
    return [(p0[0] + (p1[0] - p0[0]) * t / n, p0[1] + (p1[1] - p0[1]) * t / n) for t in range(n + 1)]


def _quad_pts(p0, c, p1, n=80):
    out = []
    for i in range(n + 1):
        t = i / n
        out.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * c[0] + t * t * p1[0],
                    (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * c[1] + t * t * p1[1]))
    return out


def _near(pts, x, y, d):
    return any(math.hypot(x - px_, y - py_) <= d for px_, py_ in pts)


def _pol(ang, r):
    a = math.radians(ang)
    return (C + r * math.sin(a), C - r * math.cos(a))


DEND_LINES = []
for _a in (45, 135, 225, 315):
    DEND_LINES += _seg_pts(_pol(_a, 4.2), _pol(_a, 9.2))
DEND_LINES += _seg_pts(_pol(90, 0.5), _pol(90, 4.2)) + _seg_pts(_pol(270, 0.5), _pol(270, 4.2))
for _a0, _a1 in ((45, 135), (225, 315)):
    DEND_LINES += [_pol(_a0 + (_a1 - _a0) * i / 40, 4.2) for i in range(41)]
DEND_NODES = [_pol(a, 9.2) for a in (45, 135, 225, 315)] + [(C, C)]


def dendrogram(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (110, 110, 110)
    for nx, ny in DEND_NODES:
        if math.hypot(x - nx, y - ny) < 1.4:
            return (255, 127, 14)
    if _near(DEND_LINES, x, y, 0.75):
        return (31, 119, 180)
    if abs(rho - 4.2) < 0.45 or abs(rho - 9.2) < 0.45:
        return (225, 225, 225)
    return (250, 250, 250)


SB_C1 = [(31, 119, 180), (255, 127, 14), (44, 160, 44), (214, 39, 40)]
SB_C2 = [(158, 202, 225), (255, 187, 120), (152, 223, 138), (255, 152, 150)]


def sunburst(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (110, 110, 110)
    if rho < 3.2:
        return (250, 250, 250)
    if 3.2 <= rho <= 6.6:
        k = int(comp // 90) % 4
        edge = min(comp % 90, 90 - comp % 90) * rho * math.pi / 180
        return (255, 255, 255) if edge < 0.55 or abs(rho - 3.2) < 0.4 else SB_C1[k]
    k = int(comp // 45) % 8
    edge = min(comp % 45, 45 - comp % 45) * rho * math.pi / 180
    if edge < 0.55 or abs(rho - 6.6) < 0.5:
        return (255, 255, 255)
    return SB_C2[(k // 2) % 4] if k % 2 == 0 else SB_C1[(k // 2) % 4]


NET_NODES = [(6, 6), (17, 5), (12, 12), (5, 16), (18, 17)]
NET_EDGES = [(0, 1), (0, 2), (1, 2), (2, 3), (2, 4), (3, 0)]
NET_PTS = []
for _a, _b in NET_EDGES:
    NET_PTS += _seg_pts(NET_NODES[_a], NET_NODES[_b])


def network(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (110, 110, 110)
    for i, (nx, ny) in enumerate(NET_NODES):
        if math.hypot(x - nx, y - ny) < (2.3 if i == 2 else 1.8):
            return [(31, 119, 180), (255, 127, 14), (214, 39, 40), (44, 160, 44), (148, 103, 189)][i]
    if _near(NET_PTS, x, y, 0.6):
        return (150, 150, 150)
    return (250, 250, 250)


CH_COL = [(31, 119, 180), (255, 127, 14), (44, 160, 44), (214, 39, 40)]
CH_RIB = []
CH_RIB.append((_quad_pts(_pol(20, 8.2), (C, C), _pol(150, 8.2)), 0))
CH_RIB.append((_quad_pts(_pol(60, 8.2), (C, C), _pol(250, 8.2)), 1))
CH_RIB.append((_quad_pts(_pol(120, 8.2), (C, C), _pol(300, 8.2)), 2))
CH_RIB.append((_quad_pts(_pol(200, 8.2), (C, C), _pol(340, 8.2)), 3))


def chord(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.3:
        return (110, 110, 110)
    if rho >= 8.7:
        k = int(((comp + 15) % 360) // 90)
        gap = min((comp + 15) % 90, 90 - (comp + 15) % 90) * rho * math.pi / 180
        return (255, 255, 255) if gap < 0.5 else CH_COL[k]
    for pts, k in CH_RIB:
        if _near(pts, x, y, 0.95):
            c = CH_COL[k]
            return tuple((v + 255 * 2) // 3 for v in c) if False else tuple(int(v * 0.6 + 255 * 0.4) for v in c)
    return (250, 250, 250)


def _inpoly(pts, x, y):
    ins = False
    j = len(pts) - 1
    for i in range(len(pts)):
        if ((pts[i][1] > y) != (pts[j][1] > y)) and \
           (x < (pts[j][0] - pts[i][0]) * (y - pts[i][1]) / (pts[j][1] - pts[i][1]) + pts[i][0]):
            ins = not ins
        j = i
    return ins


def _pent(comp, R):
    a = math.radians(comp % 72)
    return R * math.cos(math.radians(36)) / math.cos(a - math.radians(36))


SP_VALS = [9.0, 6.0, 8.2, 4.5, 7.0]
SP_PTS = [_pol(i * 72, SP_VALS[i]) for i in range(5)]


def spider(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.8:
        return (110, 110, 110)
    for f in (1.0, 0.66, 0.33):
        if abs(rho - _pent(comp, 10.0 * f)) < 0.5 and rho < 10.6:
            return (190, 190, 190)
    for i in range(5):
        a = math.radians(i * 72)
        dist = abs(dx * math.cos(a) - dy * math.sin(a))
        along = dx * math.sin(a) + dy * math.cos(a)
        if dist < 0.5 and 0 <= along <= 10:
            return (190, 190, 190)
    for px_, py_ in SP_PTS:
        if math.hypot(x - px_, y - py_) < 1.3:
            return (31, 119, 180)
    edge = [(SP_PTS[i], SP_PTS[(i + 1) % 5]) for i in range(5)]
    for p0, p1 in edge:
        if _near(_seg_pts(p0, p1, 30), x, y, 0.7):
            return (31, 119, 180)
    if _inpoly(SP_PTS, x, y):
        return (170, 205, 235)
    return (252, 252, 252)


def _sq(fn):
    def g(x, y, rho, comp, dx, dy):
        if x < 1 or x > 22 or y < 1 or y > 22:
            return BG
        if x in (1, 22) or y in (1, 22):
            return (110, 110, 110)
        return fn(x, y)
    return g


TM_RECTS = [((2, 2, 11, 21), (31, 119, 180)), ((12, 2, 21, 11), (255, 127, 14)),
            ((12, 12, 16, 21), (44, 160, 44)), ((17, 12, 21, 16), (214, 39, 40)),
            ((17, 17, 21, 21), (148, 103, 189))]


def _treemap(x, y):
    for (x0, y0, x1, y1), col in TM_RECTS:
        if x0 <= x <= x1 and y0 <= y <= y1:
            if x == x1 and x1 < 21 or y == y1 and y1 < 21:
                return (255, 255, 255)
            return col
    return (255, 255, 255)


IC_ROWS = [(2, 6, [(2, 21, (31, 119, 180))]),
           (7, 11, [(2, 11, (255, 127, 14)), (12, 21, (44, 160, 44))]),
           (12, 16, [(2, 6, (255, 187, 120)), (7, 11, (255, 187, 120)), (12, 16, (152, 223, 138)), (17, 21, (152, 223, 138))]),
           (17, 21, [(2, 4, (255, 220, 180)), (5, 8, (255, 220, 180)), (12, 14, (200, 240, 190)), (15, 21, (200, 240, 190))])]


def _icicle(x, y):
    for y0, y1, segs in IC_ROWS:
        if y0 <= y <= y1:
            if y == y1 and y1 < 21:
                return (255, 255, 255)
            for x0, x1, col in segs:
                if x0 <= x <= x1:
                    return (255, 255, 255) if x == x1 and x1 < 21 else col
    return (255, 255, 255)


AD_NODES = [4, 8, 12, 16, 20]
AD_ARCS = [(4, 12, (31, 119, 180)), (8, 20, (255, 127, 14)), (12, 16, (44, 160, 44)), (4, 8, (214, 39, 40))]
AD_PTS = []
for _a, _b, _c in AD_ARCS:
    _cx, _r = (_a + _b) / 2, (_b - _a) / 2
    AD_PTS.append(([(_cx - _r * math.cos(math.pi * i / 60), 17 - _r * math.sin(math.pi * i / 60)) for i in range(61)], _c))


def _arcdiag(x, y):
    for x0 in AD_NODES:
        if math.hypot(x - x0, y - 17.5) < 1.6:
            return (60, 60, 60)
    for pts, col in AD_PTS:
        if _near(pts, x, y, 0.8):
            return col
    if y == 18 or y == 17:
        return (200, 200, 200) if y == 18 else (255, 255, 255)
    return (255, 255, 255)


treemap = _sq(_treemap)
icicle = _sq(_icicle)
arcdiagram = _sq(_arcdiag)


WH, GR = (255, 255, 255), (200, 200, 200)


def _waterfall(x, y):
    bars = [(2, 6, 4, 20, (96, 125, 139)), (7, 11, 4, 12, (76, 175, 80)),
            (12, 16, 8, 12, (244, 67, 54)), (17, 21, 8, 20, (96, 125, 139))]
    # barres : (x0, x1, ytop, ybot, couleur) ; y vers le bas
    for x0, x1, y0, y1, col in bars:
        if x0 <= x <= x1 and y0 <= y <= y1:
            return col
    if y == 21:
        return (150, 150, 150)
    return WH


def _lollipop(x, y):
    for cx, top in ((5, 8), (10, 4), (15, 11), (20, 6)):
        if math.hypot(x - cx, y - top) < 2.6:
            return (31, 119, 180)
        if abs(x - cx) < 0.7 and top <= y <= 20:
            return (31, 119, 180)
    if y == 21:
        return (150, 150, 150)
    return WH


BP = [[(4, 6), (11, 15), (18, 10)], [(4, 12), (11, 7), (18, 16)], [(4, 18), (11, 19), (18, 20)]]
BC = [(31, 119, 180), (255, 127, 14), (44, 160, 44)]


def _bump(x, y):
    for pts, col in zip(BP, BC):
        for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
            for i in range(41):
                t = i / 40.0
                s = t * t * (3 - 2 * t)
                if math.hypot(x - (xa + (xb - xa) * t), y - (ya + (yb - ya) * s)) < 1.0:
                    return col
        for px_, py_ in pts:
            if math.hypot(x - px_, y - py_) < 2.3:
                return col
    return WH


def _gantt(x, y):
    rows = [(2, 4, 12, (31, 119, 180)), (9, 8, 17, (255, 127, 14)), (14, 12, 21, (44, 160, 44))]
    for x0, y0, x1, col in rows:
        if x0 <= x <= x1 and y0 <= y <= y0 + 3:
            return col
    if x == 21 and False:
        return GR
    if x in (6, 12, 18) and y < 21:
        return (225, 225, 225)
    if y == 21:
        return (150, 150, 150)
    return WH


BEE = [(5, 17), (4, 15), (6, 15), (5, 13), (3, 13), (7, 13), (5, 11),
       (12, 18), (11, 16), (13, 16), (12, 14), (12, 12), (11, 10), (13, 10), (12, 8), (12, 6),
       (19, 14), (18, 12), (20, 12), (19, 10), (19, 8), (18, 16), (20, 16)]


def _bee(x, y):
    for i, (px_, py_) in enumerate(BEE):
        if math.hypot(x - px_, y - py_) < 1.4:
            return (31, 119, 180) if px_ < 9 else ((255, 127, 14) if px_ < 16 else (44, 160, 44))
    if y == 21:
        return (150, 150, 150)
    return WH


waterfall = _sq(_waterfall)
lollipop = _sq(_lollipop)
bump = _sq(_bump)
gantt = _sq(_gantt)
beeswarm = _sq(_bee)


AL_NODES = [(2, 3, 9, (31, 119, 180)), (2, 11, 20, (255, 127, 14)),
            (10, 3, 12, (44, 160, 44)), (10, 14, 20, (148, 103, 189)),
            (19, 3, 20, (214, 39, 40))]
AL_BANDS = [(5, 8, 3, 8, (31, 119, 180)), (12, 15, 8, 12, (255, 127, 14)),
            (9, 12, 12, 16, (255, 127, 14)), (3, 4, 14, 17, (31, 119, 180))]


def _alluvial(x, y):
    for x0, y0, y1, col in AL_NODES:
        if x0 <= x < x0 + 3 and y0 <= y <= y1:
            return col
    # bandes : (xa,xb) bord haut a gauche -> droite
    for ya, yb, ta, tb, col in [(3, 4, 9, 13, (31, 119, 180)), (4, 7, 15, 13, (31, 119, 180)),
                                (11, 5, 3, 1, (255, 127, 14))]:
        pass
    for (y0a, y0b, y1a, y1b, col) in [(3, 6, 4, 8, (170, 205, 235)), (11, 13, 8, 10, (255, 200, 140)),
                                      (15, 18, 15, 19, (255, 200, 140)), (7, 9, 16, 18, (170, 205, 235))]:
        if 5 <= x <= 9:
            t = (x - 5) / 4.0
            s_ = t * t * (3 - 2 * t)
            top = y0a + (y1a - y0a) * s_
            bot = y0b + (y1b - y0b) * s_
            if top <= y <= bot:
                return col
        if 13 <= x <= 18:
            t = (x - 13) / 5.0
            s_ = t * t * (3 - 2 * t)
            top = y0a + 1 + (y1a - y0a) * s_ * 0.8
            bot = top + (y0b - y0a)
            if top <= y <= bot and y1a > 6:
                return col
    return WH


alluvial = _sq(_alluvial)


def _gauge(x, y, rho, comp, dx, dy):
    if rho > 11.6:
        return BG
    if rho > 10.6:
        return (110, 110, 110)
    cx, cy = dx, -dy                       # y vers le bas, centre (0,0)
    ang = math.degrees(math.atan2(dx, dy)) # 0 = nord
    # secteur utile -135..135
    if 7.0 <= rho <= 10.0 and -135 <= ang <= 135:
        if ang < -45:
            return (44, 160, 44)
        if ang < 45:
            return (255, 187, 20)
        return (214, 39, 40)
    # aiguille vers 40 degres
    a = math.radians(40)
    dist = abs(dx * math.cos(a) - dy * math.sin(a))
    along = dx * math.sin(a) + dy * math.cos(a)
    if dist < 0.9 and 0 <= along <= 8.5:
        return (40, 40, 40)
    if rho < 2.0:
        return (40, 40, 40)
    return (252, 252, 252)


def _bullet(x, y):
    rows = [(4, 9, 20, (170, 170, 170), 13, (226, 226, 226), 17), (14, 19, 12, (170, 170, 170), 9, (226, 226, 226), 18)]
    for ytop, ybot, xb, c1, xr, c2, xt in rows:
        if ytop <= y <= ybot:
            if x == xt:
                return (0, 0, 0)
            if ytop + 2 <= y <= ybot - 2 and 2 <= x <= xb:
                return (64, 64, 64)
            if 2 <= x <= 21:
                return (196, 196, 196) if x <= xr + 4 else (226, 226, 226)
    return (255, 255, 255)


HM = [[0.1, 0.3, 0.6, 0.9, 0.5], [0.4, 0.8, 0.2, 0.1, 0.7], [0.9, 0.5, 0.3, 0.6, 0.2],
      [0.2, 0.1, 0.8, 0.4, 0.9], [0.6, 0.7, 0.5, 0.2, 0.3]]


def _heat(x, y):
    if 2 <= x <= 21 and 2 <= y <= 21:
        cx, cy = (x - 2) // 4, (y - 2) // 4
        if (x - 2) % 4 == 3 or (y - 2) % 4 == 3:
            return (255, 255, 255)
        t = HM[cy][cx]
        return (int(235 - 227 * t), int(245 - 197 * t), int(255 - 148 * t))
    return (255, 255, 255)


CAL = [[0, 1, 3, 0, 2, 4], [2, 0, 1, 4, 3, 1], [0, 3, 2, 1, 0, 3], [1, 4, 0, 2, 3, 0],
       [3, 1, 4, 0, 1, 2], [0, 2, 1, 3, 0, 4], [1, 0, 3, 1, 2, 0]]
CALC = [(235, 237, 240), (155, 233, 168), (64, 196, 99), (48, 161, 78), (33, 110, 57)]


def _cal(x, y):
    if 2 <= x <= 19 and 2 <= y <= 21:
        cx, cy = (x - 2) // 3, (y - 2) // 3
        if (x - 2) % 3 == 2 or (y - 2) % 3 == 2:
            return (255, 255, 255)
        if cy < 7:
            return CALC[CAL[cy][cx]]
    return (255, 255, 255)


CND = [(5, 8, 16, 9, 14, True), (9, 6, 12, 7, 11, False), (13, 9, 18, 11, 16, True), (17, 4, 15, 5, 13, False)]


def _candle(x, y):
    for cx, hi, lo, bt, bb, up in CND:
        col = (76, 175, 80) if up else (244, 67, 54)
        if abs(x - cx) < 0.6 and 3 <= y <= 20 and hi - 2 <= y <= lo + 2 + 4:
            return col
        if abs(x - cx) <= 1.6 and bt <= y <= bb:
            return col
    return (255, 255, 255)


gauge = _gauge
bullet = _sq(_bullet)
heatmap = _sq(_heat)
calheat = _sq(_cal)
candle = _sq(_candle)


def _violin(x, y):
    for cx, w0, ytop, ybot, col in ((7, 4.5, 3, 20, (31, 119, 180)), (16, 3.8, 5, 20, (255, 127, 14))):
        if ytop <= y <= ybot:
            t = (y - ytop) / (ybot - ytop)
            w = w0 * math.exp(-((t - 0.55) ** 2) / 0.08)
            if abs(x - cx) <= w:
                return col if abs(x - cx) < w - 0.9 else tuple(max(0, c - 70) for c in col)
            if abs(x - cx) < 0.6:
                return (50, 50, 50)
    if y == 21:
        return (150, 150, 150)
    return (255, 255, 255)


def _ridge(x, y):
    for base, col in ((8, (31, 119, 180)), (13, (255, 127, 14)), (19, (44, 160, 44))):
        h = 6.5 * math.exp(-((x - 9 - base * 0.35) ** 2) / 14.0)
        top = base - h
        if top <= y <= base:
            return tuple(int(c * 0.55 + 255 * 0.0) for c in col) if y - top < 1.1 else col
    if y == 21:
        return (150, 150, 150)
    return (255, 255, 255)


def _spectro(x, y):
    if 2 <= x <= 21 and 2 <= y <= 21:
        f = 1 - (y - 2) / 19.0
        v = 0.1 + 0.25 * f
        v += 0.7 * math.exp(-((f - (0.3 + 0.35 * math.sin((x - 2) / 3.2))) ** 2) / 0.012)
        v += 0.4 * math.exp(-((f - 0.8) ** 2) / 0.004) * (1 if (x // 4) % 2 == 0 else 0.3)
        v = min(max(v, 0), 1)
        stops = [(68, 1, 84), (59, 82, 139), (33, 145, 140), (94, 201, 98), (253, 231, 37)]
        p = v * 4
        i = min(int(p), 3)
        fr = p - i
        return tuple(int(stops[i][k] + (stops[i + 1][k] - stops[i][k]) * fr) for k in range(3))
    return (255, 255, 255)


violin = _sq(_violin)
ridgeline = _sq(_ridge)
spectrogram = _sq(_spectro)


def _dumbbell(x, y):
    for yy, a, b, up in ((6, 4, 15, True), (11, 7, 19, True), (16, 10, 5, False)):
        col = (44, 160, 44) if up else (214, 39, 40)
        if abs(y - yy) < 0.7 and min(a, b) <= x <= max(a, b):
            return col
        if math.hypot(x - a, y - yy) < 2.2:
            return (150, 150, 150)
        if math.hypot(x - b, y - yy) < 2.2:
            return col
    return WH


def _stream(x, y):
    cols = [(31, 119, 180), (255, 127, 14), (44, 160, 44), (214, 39, 40)]
    edges = []
    base = 0.0
    for k, w in enumerate((3.0, 4.5, 3.0, 2.0)):
        edges.append((base, base + w))
        base += w
    for xi in range(1):
        pass
    t = (x - 2) / 19.0
    mid = 11.5 + 3.0 * math.sin(t * 6.0)
    scale = 0.7 + 0.5 * math.sin(t * 3.14159)
    top = mid - 6.0 * scale
    for (a, b), col in zip(edges, cols):
        if top + a * scale <= y <= top + b * scale:
            return col
    return WH


def _circles(x, y):
    if math.hypot(x - 11.5, y - 11.5) > 10:
        return WH
    for cx, cy, r, col in ((7, 9, 4.2, (31, 119, 180)), (16, 8, 3.2, (255, 127, 14)),
                           (14, 16, 4.2, (44, 160, 44)), (6, 17, 2.4, (214, 39, 40))):
        if math.hypot(x - cx, y - cy) < r:
            return col
    return (225, 232, 240)


def _parallel(x, y):
    for ax in (4, 10, 16, 21):
        if x == ax and 3 <= y <= 20:
            return (110, 110, 110)
    lines = (((4, 6), (10, 15), (16, 8), (21, 12)), ((4, 14), (10, 7), (16, 17), (21, 6)),
             ((4, 18), (10, 11), (16, 5), (21, 16)))
    for pts, col in zip(lines, ((31, 119, 180), (255, 127, 14), (44, 160, 44))):
        for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
            for i in range(31):
                t = i / 30.0
                if math.hypot(x - (xa + (xb - xa) * t), y - (ya + (yb - ya) * t)) < 0.9:
                    return col
    return WH


def _sankey(x, y):
    for x0, x1, y0, y1 in ((2, 4, 3, 10), (2, 4, 13, 20), (19, 21, 3, 8), (19, 21, 11, 20)):
        if x0 <= x <= x1 and y0 <= y <= y1:
            return (96, 125, 139)
    for (ya, yb, col) in ((6, 5, (31, 119, 180)), (16, 15, (255, 127, 14)), (7, 15, (44, 160, 44))):
        if 5 <= x <= 18:
            t = (x - 5) / 13.0
            s = t * t * (3 - 2 * t)
            c = ya + (yb - ya) * s
            if abs(y - c) <= 2.0:
                return col
    return WH


def _horizon(x, y):
    for y0, col in ((2, (31, 119, 180)), (8, (31, 119, 180)), (14, (214, 39, 40))):
        if y0 <= y <= y0 + 5:
            t = (x - 2) / 19.0
            h = abs(math.sin(t * 7 + y0)) * 5
            lvl = (y0 + 5 - y)
            if lvl <= h:
                k = 0.0 if lvl < 2.5 else 0.45
                return tuple(int(c + (255 - c) * k) for c in col)
            return WH
    return WH


def _sankeytree(x, y):
    for x0, x1, y0, y1 in ((2, 4, 6, 16), (11, 13, 3, 9), (11, 13, 12, 19), (19, 21, 2, 5), (19, 21, 6, 9), (19, 21, 12, 15), (19, 21, 16, 19)):
        if x0 <= x <= x1 and y0 <= y <= y1:
            return (96, 125, 139)
    for xa, xb, ya, yb, ya2, yb2, col in ((5, 10, 7, 4, 7, 4, (31, 119, 180)), (5, 10, 14, 15, 14, 15, (255, 127, 14)),
                                           (14, 18, 4, 3, 4, 3, (31, 119, 180)), (14, 18, 8, 7, 8, 7, (31, 119, 180)),
                                           (14, 18, 14, 13, 14, 13, (255, 127, 14)), (14, 18, 17, 17, 17, 17, (255, 127, 14))):
        if xa <= x <= xb:
            t = (x - xa) / float(max(xb - xa, 1))
            s = t * t * (3 - 2 * t)
            c = ya + (yb - ya) * s
            if abs(y - c) <= 1.6:
                return col
    return WH


def _orgchart(x, y):
    def box(x0, y0, x1, y1, col):
        return x0 <= x <= x1 and y0 <= y <= y1
    if box(8, 3, 15, 7, 0): return (31, 119, 180)
    for bx in (2, 9, 16):
        if box(bx, 15, bx + 5, 20, 0): return (255, 127, 14) if bx != 9 else (44, 160, 44)
    if y == 11 and 4 <= x <= 19: return (110, 110, 110)
    if x == 11 and 8 <= y <= 11: return (110, 110, 110)
    if x in (4, 11, 18) and 11 <= y <= 14: return (110, 110, 110)
    return WH


def _flowchart(x, y):
    if 7 <= x <= 16 and 2 <= y <= 5: return (44, 160, 44)
    if 7 <= x <= 16 and 17 <= y <= 21: return (214, 39, 40)
    if abs(x - 11.5) + abs(y - 11) * 1.6 <= 4.5: return (255, 127, 14)
    if x in (11, 12) and (6 <= y <= 7 or 15 <= y <= 16): return (110, 110, 110)
    if y == 11 and 16 <= x <= 20: return (110, 110, 110)
    if x == 20 and 11 <= y <= 19: return (110, 110, 110)
    if y == 19 and 17 <= x <= 20: return (110, 110, 110)
    return WH


def _sequence(x, y):
    for lx, col in ((5, (31, 119, 180)), (12, (255, 127, 14)), (19, (44, 160, 44))):
        if lx - 2 <= x <= lx + 2 and 2 <= y <= 5: return col
        if x == lx and y > 5 and y % 3 != 0: return (160, 160, 160)
    if y == 9 and 6 <= x <= 11: return (31, 119, 180)
    if y == 9 and x == 11 or (y in (8, 10) and x == 10): return (31, 119, 180)
    if y == 14 and 13 <= x <= 18: return (255, 127, 14)
    if (y in (13, 15) and x == 17) or (y == 14 and x == 18): return (255, 127, 14)
    if y == 19 and 6 <= x <= 11 and x % 2 == 0: return (110, 110, 110)
    return WH


def _histogram(x, y):
    for x0, x1, top, col in ((2, 5, 14, (31, 119, 180)), (6, 9, 8, (31, 119, 180)), (10, 13, 3, (31, 119, 180)),
                             (14, 17, 9, (31, 119, 180)), (18, 21, 16, (31, 119, 180))):
        if x0 <= x <= x1 and top <= y <= 20:
            return col
    if y == 21 and 1 <= x <= 22:
        return (110, 110, 110)
    return WH


def _density(x, y):
    import math
    def curve(mu, sd, amp):
        return 20 - amp * math.exp(-((x - mu) ** 2) / (2 * sd * sd))
    c1 = curve(8, 3.2, 16)
    c2 = curve(15, 3.8, 12)
    if abs(y - c1) <= 0.9 and 1 <= x <= 22: return (31, 119, 180)
    if abs(y - c2) <= 0.9 and 1 <= x <= 22: return (255, 127, 14)
    if c1 < y <= 20 and 1 <= x <= 22 and y > c2: return (190, 215, 235)
    if y == 21 and 1 <= x <= 22: return (110, 110, 110)
    return WH


def _bubble(x, y):
    for cx, cy, r, col in ((7, 14, 5, (31, 119, 180)), (16, 8, 4, (255, 127, 14)), (15, 17, 2.5, (44, 160, 44)), (6, 5, 2, (214, 39, 40))):
        if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
            return col
    return WH


def _pie(x, y):
    import math
    dx, dy = x - 11.5, y - 11.5
    r = math.hypot(dx, dy)
    if r > 9.5 or r < 3.2:
        return WH
    a = (math.degrees(math.atan2(dx, -dy)) + 360) % 360
    if a < 130: return (31, 119, 180)
    if a < 230: return (255, 127, 14)
    if a < 300: return (44, 160, 44)
    return (214, 39, 40)


def _boxplot(x, y):
    for cx, q1, q3, md, lo, hi, col in ((6, 9, 16, 12, 4, 19, (31, 119, 180)), (17, 6, 13, 9, 3, 17, (255, 127, 14))):
        if abs(x - cx) < 0.6 and (lo <= y <= q1 or q3 <= y <= hi):
            return (80, 80, 80)
        if abs(x - cx) <= 3 and y in (lo, hi):
            return (80, 80, 80)
        if abs(x - cx) <= 3.5 and q1 <= y <= q3:
            return (60, 60, 60) if abs(y - md) < 0.7 else col
    return WH


def _funnel(x, y):
    if y < 3 or y > 20:
        return WH
    half = 9.5 - (y - 3) * 0.45
    if abs(x - 11.5) <= half:
        return ((31, 119, 180), (255, 127, 14), (44, 160, 44), (214, 39, 40))[min(int((y - 3) / 4.4), 3)]
    return WH


def _mindmap(x, y):
    import math
    if (x - 11.5) ** 2 / 9.0 + (y - 11.5) ** 2 / 5.0 <= 1.0:
        return (31, 119, 180)
    for ex, ey, col in ((3, 4, (255, 127, 14)), (3, 19, (44, 160, 44)), (20, 4, (214, 39, 40)), (20, 19, (148, 103, 189))):
        if (x - ex) ** 2 + (y - ey) ** 2 <= 2.6:
            return col
        # lien : segment du centre vers le noeud
        t = ((x - 11.5) * (ex - 11.5) + (y - 11.5) * (ey - 11.5)) / ((ex - 11.5) ** 2 + (ey - 11.5) ** 2)
        if 0.2 < t < 0.85:
            px, py = 11.5 + t * (ex - 11.5), 11.5 + t * (ey - 11.5)
            if math.hypot(x - px, y - py) < 0.8:
                return col
    return WH


def _seg(x, y, x0, y0, x1, y1, w=0.9):
    import math
    dx, dy = x1 - x0, y1 - y0
    t = max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)))
    return math.hypot(x - (x0 + t * dx), y - (y0 + t * dy)) < w


def _line(x, y):
    for pts, col in ((((3, 17), (8, 11), (13, 14), (20, 5)), (31, 119, 180)), (((3, 20), (8, 17), (13, 18), (20, 12)), (255, 127, 14))):
        for i in range(len(pts) - 1):
            if _seg(x, y, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]):
                return col
    return WH


def _bar(x, y):
    for x0, x1, top, col in ((3, 6, 12, (31, 119, 180)), (7, 10, 6, (255, 127, 14)), (12, 15, 15, (31, 119, 180)), (16, 19, 9, (255, 127, 14))):
        if x0 <= x <= x1 and top <= y <= 20:
            return col
    return WH


def _area(x, y):
    import math
    top = 9 + 4 * math.sin(x / 3.0)
    top2 = 14 + 3 * math.sin(x / 3.0 + 1)
    if 2 <= x <= 21 and y <= 20:
        if y >= top2:
            return (255, 127, 14)
        if y >= top:
            return (31, 119, 180)
    return WH


def _scatter(x, y):
    for cx, cy, col in ((5, 17, (31, 119, 180)), (8, 13, (31, 119, 180)), (11, 14, (31, 119, 180)), (13, 9, (255, 127, 14)), (17, 7, (255, 127, 14)), (19, 4, (255, 127, 14)), (15, 12, (255, 127, 14))):
        if (x - cx) ** 2 + (y - cy) ** 2 <= 2.6:
            return col
    return WH


def _venn(x, y):
    a = (x - 8.5) ** 2 + (y - 12) ** 2 <= 38
    b = (x - 15) ** 2 + (y - 12) ** 2 <= 38
    if a and b:
        return (120, 140, 140)
    if a:
        return (31, 119, 180)
    if b:
        return (255, 127, 14)
    return WH


def _choro(x, y):
    cont = ((3, 5, 9, 9, (31, 119, 180)), (10, 4, 20, 9, (8, 81, 156)), (11, 10, 15, 20, (107, 174, 214)), (4, 11, 8, 17, (198, 219, 239)), (16, 11, 20, 14, (158, 202, 225)))
    for x0, y0, x1, y1, col in cont:
        if x0 <= x <= x1 and y0 <= y <= y1:
            return col
    return (232, 242, 250)


def _db(x, y):
    if (x - 11.5) ** 2 / 90.0 + 0 > 1.0:
        return WH
    for top in (4, 10, 16):
        ell = ((x - 11.5) / 8.5) ** 2 + ((y - top) / 2.4) ** 2
        if ell <= 1.0:
            return (110, 150, 200) if top == 4 else (150, 180, 220)
        if top < 16 and top + 2.4 < y < top + 7.6 and abs(x - 11.5) <= 8.5:
            return (60, 110, 170)
    if 18 < y < 18.5:
        pass
    return WH


def _fd(x, y):
    c = _db(x, y)
    if x >= 15 and y >= 15 and (x - 18) ** 2 + (y - 18) ** 2 <= 9:
        return (230, 120, 20)
    return c


def _csv(x, y):
    if 4 <= x <= 19 and 3 <= y <= 20:
        if y == 3 or y == 20 or x == 4 or x == 19:
            return (90, 90, 90)
        if y in (8, 13) or x in (9, 14):
            return (150, 150, 150)
        if y < 8:
            return (46, 125, 50)
        return (245, 245, 245)
    return WH


def _docfeed(color):
    def f(x, y):
        if 4 <= x <= 19 and 3 <= y <= 20:
            if y == 3 or y == 20 or x == 4 or x == 19:
                return (90, 90, 90)
            if y < 8:
                return color
            if y in (11, 14, 17) and 7 <= x <= 16:
                return (150, 150, 150)
            return (245, 245, 245)
        return WH
    return f


def write_dcr(name, px, path):
    pal = []
    idx = {}
    pal.append(BG)
    idx[BG] = 0
    for row in px:
        for c in row:
            if c not in idx:
                idx[c] = len(pal)
                pal.append(c)
    assert len(pal) <= 256
    # DIB 8 bits, bas-haut
    data = bytearray()
    for y in range(H - 1, -1, -1):
        for x in range(W):
            data.append(idx[px[y][x]])
    hdr = struct.pack('<IiiHHIIiiII', 40, W, H, 1, 8, 0, len(data), 0, 0, len(pal), 0)
    palbytes = b''.join(struct.pack('<BBBB', c[2], c[1], c[0], 0) for c in pal)
    dib = hdr + palbytes + bytes(data)
    nm = (name.upper() + '\0').encode('utf-16-le')
    head_wo_size = struct.pack('<HH', 0xFFFF, 0x0002) + nm
    while (8 + len(head_wo_size)) % 4:
        head_wo_size += b'\0'
    tail = struct.pack('<IHHII', 0, 0x0030, 0x0409, 0, 0)
    header_size = 8 + len(head_wo_size) + len(tail)
    res = struct.pack('<II', 0, 32) + struct.pack('<HHHH', 0xFFFF, 0, 0xFFFF, 0) + b'\0' * 16
    entry = struct.pack('<II', len(dib), header_size) + head_wo_size + tail + dib
    while len(entry) % 4:
        entry += b'\0'
    open(path, 'wb').write(res + entry)


def write_png(px, path, scale=12):
    raw = bytearray()
    for y in range(H * scale):
        raw.append(0)
        for x in range(W * scale):
            c = px[y // scale][x // scale]
            raw += bytes(c)

    def chunk(t, d):
        b = struct.pack('>I', len(d)) + t + d
        return b + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)

    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', W * scale, H * scale, 8, 2, 0, 0, 0)) \
        + chunk(b'IDAT', zlib.compress(bytes(raw))) + chunk(b'IEND', b'')
    open(path, 'wb').write(png)


r = build(radar)
p = build(polar)
write_dcr('TRadarCtrl', r, 'Ressources/Dergen.Chart.Radar.dcr')
write_dcr('TPolarCtrl', p, 'Ressources/Dergen.Chart.Polar.dcr')
v = build(voronoi)
write_dcr('TVoronoiCtrl', v, 'Ressources/Dergen.Chart.Voronoi.dcr')
w = build(windrose)
write_dcr('TWindRoseCtrl', w, 'Ressources/Dergen.Chart.WindRose.dcr')
d = build(dendrogram)
write_dcr('TDendrogramCtrl', d, 'Ressources/Dergen.Chart.Dendrogram.dcr')
sb = build(sunburst)
write_dcr('TSunburstCtrl', sb, 'Ressources/Dergen.Chart.Sunburst.dcr')
nw = build(network)
write_dcr('TNetworkCtrl', nw, 'Ressources/Dergen.Chart.Network.dcr')
ch = build(chord)
write_dcr('TChordCtrl', ch, 'Ressources/Dergen.Chart.Chord.dcr')
sp = build(spider)
write_dcr('TSpiderCtrl', sp, 'Ressources/Dergen.Chart.Spider.dcr')
tm = build(treemap)
write_dcr('TTreemapCtrl', tm, 'Ressources/Dergen.Chart.Treemap.dcr')
ic = build(icicle)
write_dcr('TIcicleCtrl', ic, 'Ressources/Dergen.Chart.Icicle.dcr')
ad = build(arcdiagram)
write_dcr('TArcDiagramCtrl', ad, 'Ressources/Dergen.Chart.ArcDiagram.dcr')
def _pareto(x, y):
    for x0, x1, top, col in ((3, 6, 7, (31, 119, 180)), (7, 10, 12, (31, 119, 180)), (11, 14, 16, (31, 119, 180)), (15, 18, 19, (31, 119, 180))):
        if x0 <= x <= x1 and top <= y <= 20:
            return col
    pts = ((4, 6), (8, 4), (12, 3), (17, 3))
    for i in range(len(pts) - 1):
        if _seg(x, y, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]):
            return (214, 39, 40)
    return WH


def _marimekko(x, y):
    cols = ((3, 9, (8, 14)), (10, 15, (6, 12)), (16, 20, (9, 15)))
    pal = ((31, 119, 180), (255, 127, 14), (44, 160, 44))
    for x0, x1, cuts in cols:
        if x0 <= x <= x1 and 3 <= y <= 20:
            if y < cuts[0] - 3:
                return pal[0]
            if y < cuts[1] - 3 + 3:
                return pal[1]
            return pal[2]
    return WH


def _sparkline(x, y):
    import math
    for base, col in ((6, (31, 119, 180)), (15, (255, 127, 14))):
        ty = base + 2.5 * math.sin(x / 2.2 + base)
        if 3 <= x <= 20 and abs(y - ty) < 0.9:
            return col
    return WH


def _hexbin(x, y):
    hexes = ((8, 8, 0.2), (12, 8, 0.45), (16, 8, 0.15), (6, 12, 0.35), (10, 12, 1.0), (14, 12, 0.7), (18, 12, 0.25), (8, 16, 0.4), (12, 16, 0.6), (16, 16, 0.2))
    for cx, cy, t in hexes:
        if abs(x - cx) <= 2.0 and abs(y - cy) <= 2.0 and abs(x - cx) + abs(y - cy) * 0.6 <= 2.6:
            a = (222, 235, 247)
            b = (8, 42, 90)
            return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
    return WH


def _timeline(x, y):
    if 2 <= x <= 21 and 11 <= y <= 12:
        return (110, 110, 110)
    for cx, up, col in ((5, True, (31, 119, 180)), (10, False, (255, 127, 14)), (15, True, (44, 160, 44)), (19, False, (214, 39, 40))):
        if (x - cx) ** 2 + (y - 11.5) ** 2 <= 3.2:
            return col
        if x == cx and ((up and 5 <= y <= 10) or (not up and 13 <= y <= 18)):
            return col
        if (up and 3 <= y <= 5 and cx - 2 <= x <= cx + 2) or (not up and 18 <= y <= 20 and cx - 2 <= x <= cx + 2):
            return col
    return WH


def _pert(x, y):
    boxes = ((2, 9, 7, 14, (214, 39, 40)), (9, 3, 14, 8, (214, 39, 40)), (9, 15, 14, 20, (110, 110, 110)), (16, 9, 21, 14, (214, 39, 40)))
    for x0, y0, x1, y1, col in boxes:
        if x0 <= x <= x1 and y0 <= y <= y1:
            if x in (x0, x1) or y in (y0, y1):
                return col
            return (253, 240, 238) if col[0] == 214 else (240, 240, 240)
    for pts, col in ((((7, 11), (9, 6)), (214, 39, 40)), (((14, 6), (16, 11)), (214, 39, 40)), (((7, 12), (9, 17)), (110, 110, 110)), (((14, 17), (16, 12)), (110, 110, 110))):
        if _seg(x, y, pts[0][0], pts[0][1], pts[1][0], pts[1][1]):
            return col
    return WH



def _tornado(x, y):
    rows = ((4, 6, 7, 3), (8, 10, 5, 7), (12, 14, 3, 5), (16, 18, 2, 3))
    for y0, y1, left, right in rows:
        if y0 <= y <= y1:
            if 12 - left <= x <= 11:
                return (31, 119, 180)
            if 12 <= x <= 12 + right - 1 + 0:
                return (255, 127, 14)
    if x == 12 and 3 <= y <= 19:
        return (110, 110, 110)
    return WH


def _waffle(x, y):
    for r in range(5):
        for c in range(5):
            x0 = 3 + 4 * c
            y0 = 3 + 4 * r
            if x0 <= x <= x0 + 2 and y0 <= y <= y0 + 2:
                n = (4 - r) * 5 + c
                if n < 12:
                    return (31, 119, 180)
                if n < 19:
                    return (255, 127, 14)
                if n < 23:
                    return (44, 160, 44)
                return (210, 210, 210)
    return WH


def _upset(x, y):
    for cx, top in ((5, 4), (9, 6), (13, 8), (17, 10)):
        if cx <= x <= cx + 1 and top <= y <= 10:
            return (31, 119, 180)
    cols = ((5, (0, 1)), (9, (1, 2)), (13, (0, 2)), (17, (2,)))
    for cx, members in cols:
        if x in (cx, cx + 1) and 12 + 3 * min(members) <= y <= 13 + 3 * max(members) and len(members) > 1:
            return (31, 119, 180)
        for r in range(3):
            if (x - cx - 0.5) ** 2 + (y - (13 + 3 * r)) ** 2 <= 1.6:
                return (31, 119, 180) if r in members else (210, 210, 210)
    return WH


def _contour(x, y):
    d = ((x - 11.5) / 9.0) ** 2 + ((y - 11.5) / 7.0) ** 2
    for lim, col in ((0.1, (8, 42, 90)), (0.3, (33, 113, 181)), (0.55, (107, 174, 214)), (0.85, (198, 219, 239))):
        if d < lim:
            return col
    return WH


def _control(x, y):
    for ly, col in ((6, (214, 39, 40)), (17, (214, 39, 40)), (11, (110, 110, 110))):
        if y == ly and 2 <= x <= 21 and (ly == 11 or x % 3 != 0):
            return col
    pts = ((3, 11), (6, 9), (9, 13), (12, 10), (15, 4), (18, 12), (21, 10))
    for i in range(len(pts) - 1):
        if _seg(x, y, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]):
            return (31, 119, 180)
    for px, py in pts:
        if (x - px) ** 2 + (y - py) ** 2 <= 1.5:
            return (214, 39, 40) if py < 6 else (31, 119, 180)
    return WH


RK = [(3, 15, 0), (6, 12, 0), (9, 9, 0), (12, 12, 1), (12, 15, 1), (15, 9, 0), (18, 6, 0), (15, 12, 1)]


def _renko(x, y):
    for bx, by, dn in RK:
        if bx <= x <= bx + 2 and by <= y <= by + 2:
            return (214, 39, 40) if dn else (44, 160, 44)
    return WH


def _kagi(x, y):
    for x0, ya, yb, thick in ((4, 14, 6, 0), (9, 6, 17, 0), (14, 17, 5, 1), (19, 5, 10, 1)):
        if x0 - thick <= x <= x0 + thick + (1 if thick else 0) and min(ya, yb) <= y <= max(ya, yb):
            return (44, 160, 44) if thick else (214, 39, 40)
    for xa, xb, yy, thick in ((4, 9, 6, 0), (9, 14, 17, 0), (14, 19, 5, 1)):
        if xa <= x <= xb and (y == yy or (thick and y == yy + 1)):
            return (44, 160, 44) if thick else (214, 39, 40)
    return WH


def _radialbar(x, y):
    dx, dy = x - 11.5, y - 11.5
    r = math.hypot(dx, dy)
    a = math.degrees(math.atan2(dx, -dy)) % 360
    for r0, r1, f, col in ((8, 10.5, 0.85, (31, 119, 180)), (5, 7.5, 0.65, (255, 127, 14)), (2, 4.5, 0.45, (44, 160, 44))):
        if r0 <= r <= r1 and a <= 270:
            return col if a <= 270 * f else (225, 225, 225)
    return WH


def _fanchart(x, y):
    if 3 <= x <= 20:
        c = 15 - (x - 3) * 0.4
        s = 1 + (x - 3) * 0.45
        if abs(y - c) <= 0.8:
            return (31, 119, 180)
        if abs(y - c) <= s:
            return (150, 190, 225)
        if abs(y - c) <= s * 1.9:
            return (212, 228, 242)
    return WH


def _blandaltman(x, y):
    for ly, dash in ((6, True), (11, False), (16, True)):
        if y == ly and 3 <= x <= 20 and (not dash or x % 3 != 0):
            return (110, 110, 110) if not dash else (214, 39, 40)
    for px, py in ((5, 9), (7, 12), (9, 8), (11, 13), (13, 10), (15, 12), (17, 9), (19, 11), (8, 15), (14, 7)):
        if (x - px) ** 2 + (y - py) ** 2 <= 1.6:
            return (31, 119, 180)
    return WH


def _ternary(x, y):
    for p, q in (((11.5, 3), (3, 19)), ((3, 19), (20, 19)), ((20, 19), (11.5, 3))):
        if _seg(x, y, p[0], p[1], q[0], q[1]):
            return (110, 110, 110)
    for p, q in (((7.2, 11), (15.8, 11)), ((9.3, 7), (12.7, 19)), ((13.7, 7), (9.3, 19))):
        if _seg(x, y, p[0], p[1], q[0], q[1], 0.5):
            return (210, 210, 210)
    for px, py, col in ((10, 13, (31, 119, 180)), (13, 15, (31, 119, 180)), (11, 9, (255, 127, 14)), (8, 16, (255, 127, 14)), (15, 17, (44, 160, 44))):
        if (x - px) ** 2 + (y - py) ** 2 <= 1.6:
            return col
    return WH


def _splom(x, y):
    if x in (2, 8, 14, 20) and 2 <= y <= 20 or y in (2, 8, 14, 20) and 2 <= x <= 20:
        return (150, 150, 150)
    if 2 < x < 20 and 2 < y < 20:
        cx, cy = (x - 3) // 6, (y - 3) // 6
        if cx == cy:
            return (190, 215, 240)
        for px, py in ((1, 2), (3, 4), (4, 1), (5, 5), (2, 3)):
            if (x - (3 + cx * 6 + px)) ** 2 + (y - (3 + cy * 6 + py)) ** 2 <= 0.8:
                return (31, 119, 180) if (cx + cy) % 2 else (214, 39, 40)
    return WH


def _smith(x, y):
    dx, dy = x - 11.5, y - 11.5
    d = math.hypot(dx, dy)
    if abs(d - 9.5) <= 0.8:
        return (110, 110, 110)
    if d < 9.5:
        if abs(dy) < 0.5:
            return (200, 200, 200)
        if abs(math.hypot(x - 16.25, y - 11.5) - 4.75) <= 0.6:
            return (200, 200, 200)
        for cy in (2, 21):
            if abs(math.hypot(x - 21, y - cy) - 9.5) <= 0.6:
                return (200, 200, 200)
        for px, py in ((7, 12), (9, 9), (12, 8), (15, 10), (15, 13)):
            if (x - px) ** 2 + (y - py) ** 2 <= 1.5:
                return (214, 39, 40)
    return WH


def _wordcloud(x, y):
    for x0, x1, y0, y1, col in ((3, 17, 8, 13, (31, 119, 180)), (1, 9, 3, 6, (214, 39, 40)), (11, 21, 3, 6, (44, 160, 44)),
                                (2, 10, 15, 18, (255, 127, 14)), (12, 21, 15, 18, (148, 103, 189)), (5, 17, 19, 21, (140, 140, 140))):
        if x0 <= x <= x1 and y0 <= y <= y1:
            return col
    return WH


for _n, _f in (('Waterfall', waterfall), ('Lollipop', lollipop), ('Bump', bump), ('Gantt', gantt), ('Beeswarm', beeswarm), ('Alluvial', alluvial), ('Gauge', gauge), ('Bullet', bullet), ('Heatmap', heatmap), ('CalendarHeatmap', calheat), ('Candlestick', candle), ('Violin', violin), ('Ridgeline', ridgeline), ('Spectrogram', spectrogram), ('Dumbbell', _sq(_dumbbell)), ('StreamGraph', _sq(_stream)), ('CirclePacking', _sq(_circles)), ('ParallelCoords', _sq(_parallel)), ('Sankey', _sq(_sankey)), ('Horizon', _sq(_horizon)), ('SankeyTree', _sq(_sankeytree)), ('OrgChart', _sq(_orgchart)), ('Flowchart', _sq(_flowchart)), ('Sequence', _sq(_sequence)), ('Histogram', _sq(_histogram)), ('Density', _sq(_density)), ('Bubble', _sq(_bubble)), ('Pie', _sq(_pie)), ('BoxPlot', _sq(_boxplot)), ('Funnel', _sq(_funnel)), ('MindMap', _sq(_mindmap)), ('Line', _sq(_line)), ('Bar', _sq(_bar)), ('Area', _sq(_area)), ('Scatter', _sq(_scatter)), ('Venn', _sq(_venn)), ('Choropleth', _sq(_choro)), ('Pareto', _sq(_pareto)), ('Marimekko', _sq(_marimekko)), ('Sparkline', _sq(_sparkline)), ('Hexbin', _sq(_hexbin)), ('Timeline', _sq(_timeline)), ('Pert', _sq(_pert)), ('Tornado', _sq(_tornado)), ('Waffle', _sq(_waffle)), ('UpSet', _sq(_upset)), ('Contour', _sq(_contour)), ('ControlChart', _sq(_control)), ('Renko', _sq(_renko)), ('Kagi', _sq(_kagi)), ('RadialBar', _sq(_radialbar)), ('FanChart', _sq(_fanchart)), ('BlandAltman', _sq(_blandaltman)), ('Ternary', _sq(_ternary)), ('Splom', _sq(_splom)), ('Smith', _sq(_smith)), ('WordCloud', _sq(_wordcloud))):
    _px = build(_f)
    write_dcr('T%sCtrl' % _n, _px, 'Ressources/Dergen.Chart.%s.dcr' % _n)
    globals()['ic_' + _n] = _px
# apercu cote a cote

icons = [r, p, v, w, d, sb, nw, ch, sp, tm, ic, ad, ic_Waterfall, ic_Lollipop, ic_Bump, ic_Gantt, ic_Beeswarm, ic_Alluvial, ic_Gauge, ic_Bullet, ic_Heatmap, ic_CalendarHeatmap, ic_Candlestick, ic_Violin, ic_Ridgeline, ic_Spectrogram, ic_Dumbbell, ic_StreamGraph, ic_CirclePacking, ic_ParallelCoords, ic_Sankey, ic_Horizon, ic_SankeyTree, ic_OrgChart, ic_Flowchart, ic_Sequence, ic_Histogram, ic_Density, ic_Bubble, ic_Pie, ic_BoxPlot, ic_Funnel, ic_MindMap, ic_Line, ic_Bar, ic_Area, ic_Scatter, ic_Venn, ic_Choropleth, ic_Pareto, ic_Marimekko, ic_Sparkline, ic_Hexbin, ic_Timeline, ic_Pert, ic_Tornado, ic_Waffle, ic_UpSet, ic_Contour, ic_ControlChart, ic_Renko, ic_Kagi, ic_RadialBar, ic_FanChart, ic_BlandAltman, ic_Ternary, ic_Splom, ic_Smith, ic_WordCloud]
sep = [(255, 255, 255)] * 2
both = []
for y in range(H):
    row = []
    for i, ic in enumerate(icons):
        if i:
            row += sep
        row += ic[y]
    both.append(row)
W = W * len(icons) + 2 * (len(icons) - 1)
write_png(both, 'preview.png')
write_dcr('TChartDataFeed', build(_sq(_db)), 'Ressources/Dergen.Chart.Data.dcr')
write_dcr('TChartFireDAC', build(_sq(_fd)), 'Ressources/Dergen.Chart.FireDAC.dcr')
write_dcr('TChartCsvFeed', build(_sq(_csv)), 'Ressources/Dergen.Chart.Csv.dcr')
write_dcr('TChartJsonFeed', build(_sq(_docfeed((240, 160, 0)))), 'Ressources/Dergen.Chart.Json.dcr')
write_dcr('TChartXmlFeed', build(_sq(_docfeed((30, 100, 200)))), 'Ressources/Dergen.Chart.Xml.dcr')

# ressource combinee pour la demo : toutes les icones (nom de ressource = nom de classe en majuscules)
import glob
_parts = [open(f, 'rb').read()[32:] for f in sorted(glob.glob('Ressources/Dergen.Chart.*.dcr'))]
open('Ressources/Dergen.Chart.Icons.res', 'wb').write(struct.pack('<II', 0, 32) + struct.pack('<HHHH', 0xFFFF, 0, 0xFFFF, 0) + b'\0' * 16 + b''.join(_parts))
