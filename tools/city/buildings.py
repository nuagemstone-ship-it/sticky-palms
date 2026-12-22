"""Building grammar: walls made of rows of cells (windows, doors, shop fronts), plus ledges, pipes, balconies, awnings, fire escapes, roofs."""
from geo import *
FL, GF = 1.9, 2.3          # height of a storey, height of a shop floor
CREAM, WHITE, DARKW = "#fff0d6", "#fbf7ef", "#39415a"
PASTEL = ["#ffb59e", "#ffd894", "#a5e3d0", "#9fd3f2", "#ffa9c4", "#cdb8ee", "#fff0d6", "#ff9d76", "#b9e8a4", "#f6e3b4"]
rng = np.random.default_rng(11)
DOORS, PANES, SPOTS, PROPS = [], [], [], []     # things the game needs to know about
def prop(kind, x, y, z, yaw=0., s=1., **k): PROPS.append(dict(k=kind, p=[round(float(q), 3) for q in (x, y, z)], r=round(float(yaw), 3), s=round(float(s), 3), **k))
class Wall:
    """A flat wall from a to b (left to right seen from outside). u runs along it, v up, w outwards."""
    def __init__(s, G, a, b, y0, y1, far_only=False):
        s.G = G; s.a = np.array([a[0], y0, a[1]], float); d = np.array([b[0] - a[0], 0, b[1] - a[1]], float); s.W = float(np.linalg.norm(d)); s.d = d / s.W; s.n = np.cross(s.d, UP); s.H = y1 - y0; s.y0 = y0; s.yaw = float(np.arctan2(s.n[0], s.n[2])); s.ch = Chart(s.a, s.d, UP, s.W, s.H); s.tex = SMOOTH
    def P(s, u, v, w=0.): return s.a + s.d * u + UP * v + s.n * w
    def quad(s, u0, u1, v0, v1, col, w=0., mat=PAINT, uv=None, own=False, grad=True, tex=None):
        if u1 - u0 < 1e-3 or v1 - v0 < 1e-3: return
        c = hexc(col); g = lambda v: c * (1 - .22 * np.exp(-(v + s.y0) / .35)) if grad else c
        s.G.face([s.P(u0, v0, w), s.P(u1, v0, w), s.P(u1, v1, w), s.P(u0, v1, w)], c, mat, uv, None if own else s.ch, cols=[g(v0), g(v0), g(v1), g(v1)] if grad and mat == PAINT else None, tex=s.tex if tex is None else tex)
    def slab(s, u0, u1, v0, v1, w1, col, w0=0., ends=True, solid=True, top=None, under=True, tex=PLASTER):   # a box stuck to the wall
        F = lambda q, c: s.G.face(q, c, tex=tex); P = s.P; F([P(u0, v0, w1), P(u1, v0, w1), P(u1, v1, w1), P(u0, v1, w1)], col); F([P(u0, v1, w1), P(u1, v1, w1), P(u1, v1, w0), P(u0, v1, w0)], top or col)
        if under: F([P(u0, v0, w0), P(u1, v0, w0), P(u1, v0, w1), P(u0, v0, w1)], dark(col, .2))
        if ends: F([P(u1, v0, w1), P(u1, v0, w0), P(u1, v1, w0), P(u1, v1, w1)], col); F([P(u0, v0, w0), P(u0, v0, w1), P(u0, v1, w1), P(u0, v1, w0)], col)
        if solid: s.block(u0, u1, v0, v1, w0, w1)
    def block(s, u0, u1, v0, v1, w0, w1): s.G.solid(s.P((u0 + u1) / 2, (v0 + v1) / 2, (w0 + w1) / 2), (u1 - u0, v1 - v0, w1 - w0), s.yaw)
    def piece(s, name, u, v, w=0., scale=1., turn=0., tint=None): s.G.piece(name, s.P(u, v, w), s.yaw + turn, scale, tint)
    def hole(s, c, o, col, dep, rev=None):   # wall around an opening. c, o = (u0, u1, v0, v1) of the cell and of the opening
        s.quad(c[0], o[0], c[2], c[3], col); s.quad(o[1], c[1], c[2], c[3], col); s.quad(o[0], o[1], c[2], o[2], col); s.quad(o[0], o[1], o[3], c[3], col); r = rev if rev is not None else dark(col, .10); F = lambda q, k: s.G.face(q, k, tex=PLASTER); P = s.P; u0, u1, v0, v1 = o
        if dep > 0: F([P(u0, v0, -dep), P(u0, v0, 0), P(u0, v1, 0), P(u0, v1, -dep)][::-1], r); F([P(u1, v0, 0), P(u1, v0, -dep), P(u1, v1, -dep), P(u1, v1, 0)][::-1], r); F([P(u0, v1, -dep), P(u0, v1, 0), P(u1, v1, 0), P(u1, v1, -dep)][::-1], dark(r, .15)); F([P(u0, v0, 0), P(u0, v0, -dep), P(u1, v0, -dep), P(u1, v0, 0)][::-1], light(r, .1))
    def glass(s, u0, u1, v0, v1, w, lit=.36, frame=WHITE, bars=(1, 1), t=.055, goods=False):
        k = int(rng.integers(1, 60)) + (64 if goods else 0); m = LIT if rng.random() < lit else GLASS; s.quad(u0, u1, v0, v1, "#5fa9c9", w, m, [(k, 0), (k + .999, 0), (k + .999, 1), (k, 1)], own=True)
        if frame is not None:
            f = lambda a, b, c, d: s.quad(a, b, c, d, frame, w + .012, own=True, grad=False, tex=SMOOTH); f(u0, u0 + t, v0, v1); f(u1 - t, u1, v0, v1); f(u0 + t, u1 - t, v0, v0 + t); f(u0 + t, u1 - t, v1 - t, v1)
            for i in range(1, bars[0]): q = u0 + (u1 - u0) * i / bars[0]; f(q - t * .4, q + t * .4, v0 + t, v1 - t)
            for i in range(1, bars[1]): q = v0 + (v1 - v0) * i / bars[1]; f(u0 + t, u1 - t, q - t * .4, q + t * .4)
    def cell(s, k, c, st):
        """Draws one cell of the wall. See KINDS below for the letters."""
        u0, u1, v0, v1 = c; um, W, H = (u0 + u1) / 2, u1 - u0, v1 - v0; col, trim = st["wall"], st["trim"]
        if k == ".": s.quad(*c, col); return
        if k in "wasbB":
            w = min(.86, W * .62) if k != "b" else min(.60, W * .5); h = 1.02 if k not in "B" else 1.42; b = v0 + (.52 if k != "B" else .06); o = (um - w / 2, um + w / 2, b, min(b + h, v1 - .18)); s.hole(c, o, col, .07); s.glass(*o, -.07, st["lit"], trim, (2, 1) if k != "b" else (1, 2))
            if k != "B": s.slab(o[0] - .06, o[1] + .06, b - .085, b, .12, trim, solid=st["sills"])
            if k == "a": s.piece("wall_ac", um + .0, b + .14, -.02); s.block(um - .23, um + .23, b, b + .30, 0, .25)
            if k == "s": [s.slab(q, q + .20, b, o[3], .035, st["accent"], solid=False, under=False) for q in (o[0] - .235, o[1] + .035)]
            if k == "B": s.piece("balcony", um, v0 + .06, 0, (min(1.15, W * .60), 1, 1)); x = min(.86, W * .45); s.block(um - x, um + x, v0 - .02, v0 + .06, 0, .62); s.block(um - x, um + x, v0 + .47, v0 + .53, .57, .63)
        elif k == "W": o = (u0 + .16, u1 - .16, v0 + .50, v1 - .24); s.hole(c, o, col, .07); s.glass(*o, -.07, st["lit"], trim, (max(2, round((o[1] - o[0]) / .62)), 1)); s.slab(o[0] - .05, o[1] + .05, o[2] - .09, o[2], .13, trim, solid=st["sills"])
        elif k == "o":   # porthole
            r = .30; cy = v0 + H * .55; n = 10; s.quad(u0, um - r, v0, v1, col); s.quad(um + r, u1, v0, v1, col); s.quad(um - r, um + r, v0, cy - r, col); s.quad(um - r, um + r, cy + r, v1, col); A = [(np.cos(t), np.sin(t)) for t in np.arange(n) * 2 * np.pi / n + np.pi / n]; sq = lambda q: np.array(q) * r / max(abs(q[0]), abs(q[1]))
            for i in range(n):
                a, b = A[i], A[(i + 1) % n]; e, f = sq(a), sq(b); s.G.face([s.P(um + a[0] * r * .92, cy + a[1] * r * .92), s.P(um + e[0], cy + e[1]), s.P(um + f[0], cy + f[1]), s.P(um + b[0] * r * .92, cy + b[1] * r * .92)], col, chart=s.ch); s.G.face([s.P(um + a[0] * r * .80, cy + a[1] * r * .80, .03), s.P(um + a[0] * r, cy + a[1] * r, .03), s.P(um + b[0] * r, cy + b[1] * r, .03), s.P(um + b[0] * r * .80, cy + b[1] * r * .80, .03)], trim)
            s.G.face([s.P(um + a[0] * r * .9, cy + a[1] * r * .9, -.03) for a in A], "#5fa9c9", GLASS, [(3.5 + a[0] * .49, .5 + a[1] * .5) for a in A])
        elif k in "SED":   # shop window, shop door, plain door
            shop = k == "S"; w = W - .24 if shop else (.86 if k == "E" else .74); o = (um - w / 2, um + w / 2, v0 + (.26 if shop else 0), v0 + (GF - .62 if shop else (1.62 if k == "E" else 1.42))); s.hole(c, o, st["base"], .09, dark(st["base"], .12))
            if st["shell"] and k != "D": (PANES if shop else DOORS).append(dict(at=st["name"], p=[round(float(q), 3) for q in s.P(um, o[2], -.05)], r=round(s.yaw, 4), w=round(w, 3), h=round(o[3] - o[2], 3), k="glass"))
            elif shop: s.glass(*o, -.09, .75, st["frame"], (max(1, round(w / 1.3)), 1), .05, st["goods"])
            else: s.door(um, v0, w, o[3] - v0, st["accent"] if k == "D" else st["frame"], k == "E")
        elif k == "V": w = W - .24; o = (um - w / 2, um + w / 2, v0 + .14, v0 + 2.14); s.hole(c, o, st["base"], .09, dark(st["base"], .12)); PANES.append(dict(at=st["name"], p=[round(float(q), 3) for q in s.P(um, o[2], -.05)], r=round(s.yaw, 4), w=round(w, 3), h=2.0, k="view"))   # one huge window
        elif k in "GR":   # garage door, roller shutter
            w = W - .30; o = (um - w / 2, um + w / 2, v0, v0 + 1.72); s.hole(c, o, st["base"], .10); n = 7; gc = st["accent"] if k == "G" else "#c6d4e0"; [s.G.face([s.P(o[0], v0 + 1.72 * i / n, -.10), s.P(o[1], v0 + 1.72 * i / n, -.10), s.P(o[1], v0 + 1.72 * (i + .86) / n, -.075), s.P(o[0], v0 + 1.72 * (i + .86) / n, -.075)], gc) for i in range(n)]
        elif k == "L": s.quad(*c, col); [s.slab(um - .35, um + .35, v0 + .6 + .13 * i, v0 + .66 + .13 * i, .05, "#8d99ab", solid=False, ends=False) for i in range(6)]
    def door(s, u, v, w, h, col, glassy=False):
        s.quad(u - w / 2, u + w / 2, v, v + h, col, -.08, own=True, grad=False, tex=SMOOTH)
        if glassy: s.glass(u - w / 2 + .09, u + w / 2 - .09, v + .22, v + h - .10, -.07, .9, None)
        else: [s.quad(u - w / 2 + .10, u + w / 2 - .10, v + h * a, v + h * b, light(col, .22), -.068, own=True, grad=False, tex=SMOOTH) for a, b in ((.10, .46), (.54, .92))]
        s.G.box(s.P(u + w * .34, v + h * .47, -.04), (.05, .05, .05), "#ffd060", s.yaw)
KINDS = {"w": "window", "a": "window with air conditioner", "s": "with shutters", "b": "small window", "B": "balcony door", "W": "wide", "o": "porthole", "S": "shop window", "E": "shop door", "D": "door", "G": "garage", "R": "roller shutter", "L": "vent"}
def style(**k): d = dict(wall=CREAM, tex=PLASTER, btex=None, rtex=GRAVEL, trim=WHITE, accent="#2f8f8a", base=None, frame="#2b3a67", lit=.36, sills=True, shell=False, name="", band=None, roof="#c9bfae", goods=True); d.update(k); d["btex"] = (d["tex"] if d["base"] is None else PLASTER) if d["btex"] is None else d["btex"]; d["base"] = d["base"] or d["wall"]; return d
def facade(G, a, b, y0, rows, st):
    """rows: from the ground up, (height, "letters"). Spaces between letters don't matter."""
    y1 = y0 + sum(r[0] for r in rows); w = Wall(G, a, b, y0, y1); v = 0.
    for i, (h, cells) in enumerate(rows):
        cells = cells.replace(" ", "") or "."; w.tex = st["tex"] if i else st["btex"]; s2 = st if i else {**st, "wall": st["base"]}; n = len(cells); wt = np.array([{"S": 1.5, "G": 1.5, "R": 1.5, "W": 1.25, "V": 3.4}.get(c, 1.) for c in cells]); e = np.concatenate([[0], np.cumsum(wt / wt.sum())]) * w.W
        j = 0
        while j < n:   # blank cells next to each other become one piece of wall
            k = j + 1
            while cells[j] == "." and k < n and cells[k] == ".": k += 1
            w.cell(cells[j], (e[j], e[k], v, v + h), s2); j = k
        v += h
        if st["band"] and i < len(rows) - 1: w.slab(0, w.W, v - .07, v + .05, .10, st["band"])
    far_wall(G, a, b, y0, rows, st); return w
def far_wall(G, a, b, y0, rows, st):   # the same wall seen from far away: one face, windows drawn by the shader
    a, b = np.array([a[0], y0, a[1]], float), np.array([b[0], y0, b[1]], float); w = Wall(G, (a[0], a[2]), (b[0], b[2]), y0, y0 + sum(r[0] for r in rows)); v = 0.; k = 0
    while k < len(rows):
        q = k + 1; name = rows[k][1].replace(" ", ""); has = [c for c in name if c not in ".DLGR"]
        while q < len(rows) and k > 0 and rows[q][0] == rows[k][0] and bool([c for c in rows[q][1] if c not in " .DLGR"]) == bool(has): q += 1
        h = sum(r[0] for r in rows[k:q]); n = max(1, len(name)); shop = "S" in name; col = st["base"] if k == 0 else st["wall"]
        if has: G.face([w.P(0, v), w.P(w.W, v), w.P(w.W, v + h), w.P(0, v + h)], col, FARW, [(0, 0), (n, 0), (n, q - k), (0, q - k)] if not shop else [(.2, .2), (n * .55 + .2, .2), (n * .55 + .2, .95), (.2, .95)], w.ch, far=True)
        else: G.face([w.P(0, v), w.P(w.W, v), w.P(w.W, v + h), w.P(0, v + h)], col, PAINT, None, w.ch, far=True, tex=st["btex"] if k == 0 else st["tex"])
        v += h; k = q
def roof(G, x0, z0, x1, z1, y, st, par=.34, junk=3, seed=0, keep=()):
    """Flat roof with a wall around it and things standing on it."""
    r = np.random.default_rng((seed, int(x0 * 10) & 0xffff, int(z0 * 10) & 0xffff)); c = st["roof"]; t = .16; tr = st["band"] or st["trim"]; Q = [(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)]; G.face(Q, c, chart=Chart((x0, y, z1), (1, 0, 0), (0, 0, -1), x1 - x0, z1 - z0), tex=st["rtex"]); G.face(Q, c, far=True, tex=st["rtex"])
    if par:
        for (a, b, c_, d) in ((x0, z0, x1, z0 + t), (x0, z1 - t, x1, z1), (x0, z0 + t, x0 + t, z1 - t), (x1 - t, z0 + t, x1, z1 - t)): G.box(((a + c_) / 2, y + par / 2, (b + d) / 2), (c_ - a, par, d - b), st["wall"], skip="y", top=tr, solid=True, tex=st["tex"])
        for (a, b, c_, d) in ((x0, z1, x1, z1), (x1, z1, x1, z0), (x1, z0, x0, z0), (x0, z0, x0, z1)): G.face([(a, y, b), (c_, y, d), (c_, y + par, d), (a, y + par, b)], st["wall"], far=True, tex=st["tex"])
    kinds = ["roof_ac", "roof_vent", "roof_vent", "roof_ac", "dish", "skylight"]; size = dict(roof_ac=(.95, .70, .72), roof_vent=(.30, .5, .30), dish=(.3, .8, .3), skylight=(1.4, .3, 1.)); used = list(keep)
    for i in range(junk):
        for _ in range(12):
            k = kinds[r.integers(len(kinds))]; s = size[k]; px, pz = r.uniform(x0 + .9, x1 - .9), r.uniform(z0 + .9, z1 - .9)
            if all(np.hypot(px - a, pz - b) > q + .8 for a, b, q in used): used.append((px, pz, .8)); yaw = r.integers(4) * np.pi / 2; G.piece(k, (px, y, pz), yaw); G.solid((px, y + s[1] / 2, pz), s, yaw); break
def pipes(w, us, v0, v1):   # drainpipes to climb
    for u in us:
        n = max(1, round((v1 - v0) / 1.9)); k = (v1 - v0) / n / 1.9; [w.piece("pipe", u, v0 + i * 1.9 * k, 0, (1, k, 1)) for i in range(n)]; w.block(u - .045, u + .045, v0, v1, .02, .115)
def escape(w, u, v0, floors, h=FL):   # fire escape: platforms with stairs between them, a ladder at the bottom
    for i in range(floors):
        y = v0 + i * h; w.piece("fireescape", u, y, 0, (1, h / 1.9, 1)); w.block(u - 1.25, u + 1.25, y - .03, y + .03, .02, .82); w.block(u - 1.25, u + 1.25, y + .52, y + .58, .79, .83)
        if i < floors: L = np.hypot(1.75, 1.86 * h / 1.9); p = w.P(u - .075, y + .95 * h / 1.9, .30); w.G.solid(p, (L, .05, .36), w.yaw, np.arctan2(1.86 * h / 1.9, 1.75))
    w.piece("ladder", u + .95, v0 - 1.55, .58, (1, .86, 1)); w.block(u + .78, u + 1.12, v0 - 1.55, v0, .66, .72); SPOTS.append(dict(k="escape", p=[round(float(q), 2) for q in w.P(u + .95, 0, 1.2)], top=round(float(w.y0 + v0 + (floors - 1) * h), 2)))
def awning(w, u0, u1, v, kind, n=None):
    n = n or max(1, round((u1 - u0) / 1.05)); k = (u1 - u0) / n; [w.piece(f"awning_{kind}", u0 + (i + .5) * k, v, 0, (k, 1, 1)) for i in range(n)]; w.G.solid(w.P((u0 + u1) / 2, v - .20, .40), (u1 - u0, .03, .88), w.yaw, 0, .49); w.G.face([w.P(u0, v, .02), w.P(u0, v - .5, .8), w.P(u1, v - .5, .8), w.P(u1, v, .02)][::-1], ("#ff7a5c", "#2f9a8f", "#2b3a67", "#ffc540", "#ff8fb3")[kind], far=True)
def rounded(u0, u1, v0, v1, r, n=3):   # a rectangle with round corners, counter-clockwise
    r = min(r, (u1 - u0) / 2, (v1 - v0) / 2); return [(cu + r * np.cos(a0 + i * np.pi / 2 / n), cv + r * np.sin(a0 + i * np.pi / 2 / n)) for cu, cv, a0 in ((u1 - r, v1 - r, 0.), (u0 + r, v1 - r, np.pi / 2), (u0 + r, v0 + r, np.pi), (u1 - r, v0 + r, np.pi * 1.5)) for i in range(n + 1)]
def board(w, u0, u1, v0, v1, col, edge=None, d=.12, r=None, w0=0., solid=True):
    """A fat board with round corners, with a coloured rim if you like."""
    r = r or min(.26, (v1 - v0) * .42)
    for g, dd, c in ([(.07, d - .05, edge)] if edge else []) + [(0., d, col)]:
        Q = rounded(u0 - g, u1 + g, v0 - g, v1 + g, r + g); w.G.face([w.P(a, b, w0 + dd) for a, b in Q], c); [w.G.face([w.P(*a, w0), w.P(*b, w0), w.P(*b, w0 + dd), w.P(*a, w0 + dd)], dark(c, .12)) for a, b in zip(Q, Q[1:] + Q[:1])]
    w.G.face([w.P(u0, v0, w0 + d), w.P(u1, v0, w0 + d), w.P(u1, v1, w0 + d), w.P(u0, v1, w0 + d)], col, far=True)
    if solid: w.block(u0, u1, v0, v1, w0, w0 + d)
def sign(w, s, u, v, size, col, side=None, mat=SIGN, plate=None, depth=.06, font=None, edge=None):   # words on the wall, with a board behind them if you like
    L, wd = text_polys(s, size, 0., font); k = min(1., (w.W - .7) / wd)
    if plate is not None: board(w, u - wd * k / 2 - .24, u + wd * k / 2 + .24, v - size * k * .34, v + size * k * 1.24, plate, edge)
    text(w.G, s, w.P(u, v, .12 if plate is not None else .0), w.d, size * k, col, mat, depth, side, font=font)
def body(G, x0, z0, x1, z1, y0, y1): G.solid(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))
def around(G, x0, z0, x1, z1, y0, faces, st):   # faces: rows for S, E, N, W
    c = dict(S=((x0, z1), (x1, z1)), E=((x1, z1), (x1, z0)), N=((x1, z0), (x0, z0)), W=((x0, z0), (x0, z1))); return {k: facade(G, *c[k], y0, faces[k], st) for k in faces}
def shell_walls(G, W, st, t=.16):
    """Walls you can walk between: leaves gaps where the doors and shop windows are."""
    for w, cells in W:
        cells = cells.replace(" ", ""); wt = np.array([{"S": 1.5, "G": 1.5, "R": 1.5, "W": 1.25, "V": 3.4}.get(c, 1.) for c in cells]); e = np.concatenate([[0], np.cumsum(wt / wt.sum())]) * w.W
        for k, a, b in zip(cells, e, e[1:]):
            um = (a + b) / 2
            if k in "SEV": q = (b - a - .24) if k in "SV" else .86; lo, hi = (.26, GF - .62) if k == "S" else ((.14, 2.14) if k == "V" else (0., 1.62)); w.block(a, um - q / 2, 0, GF, -t, 0); w.block(um + q / 2, b, 0, GF, -t, 0); w.block(um - q / 2, um + q / 2, hi, GF, -t, 0); (w.block(um - q / 2, um + q / 2, 0, lo, -t, 0) if lo > 0 else None)
            else: w.block(a, b, 0, GF, -t, 0)
