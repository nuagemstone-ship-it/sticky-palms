"""The kinds of buildings in Sticky Palms. Each one is a footprint (x0, z0, x1, z1) and a side it faces."""
from buildings import *
from shapely.geometry import box as rect, Point, LineString, Polygon
TURN = dict(S="SENW", N="NWSE", E="ENWS", W="WSEN")   # front, right, back, left
NAV = []      # footprints people walk around
def dirs(front): return dict(zip("FRBL", TURN[front]))
def used(x0, z0, x1, z1, y1): NAV.append((x0, z0, x1, z1, y1))
def block(G, x0, z0, x1, z1, front, gf, up, floors, st, gh=GF, fh=FL, side=None, back=None, gside=None, gback=None, junk=3, par=.34, seed=0, shell=False, keep=()):
    """A plain building. gf / up: letters of the front. side, back: letters of the other walls."""
    D = dirs(front); side = side or "b . w . b"; back = back or side; gside = gside or ". . ."; gback = gback or ". D ."; rows = {D["F"]: [(gh, gf)] + [(fh, up)] * floors, D["R"]: [(gh, gside)] + [(fh, side)] * floors, D["L"]: [(gh, gside)] + [(fh, side)] * floors, D["B"]: [(gh, gback)] + [(fh, back)] * floors}
    W = around(G, x0, z0, x1, z1, 0, rows, st); top = gh + fh * floors; roof(G, x0, z0, x1, z1, top, st, par, junk, seed, keep); used(x0, z0, x1, z1, top)
    if shell: shell_walls(G, [(W[D["F"]], gf), (W[D["R"]], gside), (W[D["L"]], gside), (W[D["B"]], gback)], st); body(G, x0, z0, x1, z1, gh, top)
    else: body(G, x0, z0, x1, z1, 0, top)
    return {k: W[D[k]] for k in "FRBL"}, top
FIG = dict(burger=(2.2, 1.8, 2.1), pizza=(1.9, 2.3, .5), noodles=(2.1, 1.6, 2.1), fish=(2.4, 2.0, .8), coconut=(1.9, 2.1, 1.9), pole=(.75, 2.7, .75), ring=(1.7, 2.3, .8), popcorn=(1.5, 2.1, 1.5), pin=(1.05, 2.4, 1.05), gull=(1.3, 2.2, 1.7), boom=(2.6, 1.9, .5), bubbles=(1.4, 2.4, 1.1))   # width, height, depth
def figure(F, name, u, y, s=1.4, w=None, turn=0., col=WHITE, stand=.40):
    """A big funny figure on the edge of the roof, standing on a round-cornered box so you see it from the street."""
    a, h, d = np.array(FIG[name]) * s; w = -.12 - max(d, .9) / 2 if w is None else w; b, e = min(a, 1.3 * s) / 2, max(min(d, .9 * s), .7) / 2; F.slab(u - b, u + b, y, y + stand, w + e, col, w0=w - e); F.piece("fig_" + name, u, y + stand, w, s, turn); F.block(u - a / 2, u + a / 2, y + stand, y + stand + h, w - d / 2, w + d / 2)
def shop(G, x0, z0, x1, z1, front, name, st, floors=1, gf="S E S", up="s w s", aw=0, sg=("#fff0d2", None), corner=False, plate=None, font=None, edge=WHITE, fig=None, at=.5, size=.60, fs=1.4, **k):
    """fig: the funny figure on the roof, at: where along the front it stands (0 left, 1 right), fs: how big."""
    W, top = block(G, x0, z0, x1, z1, front, gf, up, floors, st, keep=[(*F0(x0, z0, x1, z1, front, at), 1.6)] if fig else (), **k); F = W["F"]; pl = plate or st["accent"]
    sign(F, name, F.W / 2, GF - .30, size, sg[0], dark(sg[0], .4) if sg[1] is None else sg[1], plate=pl, font=font, edge=edge)
    if aw is not None: awning(F, .10, F.W - .10, GF - .60, aw)
    if corner: s = W[corner]; sign(s, name, s.W * .5, GF - .30, size * .8, sg[0], dark(sg[0], .4), plate=pl, font=font, edge=edge)
    F.slab(-.06, F.W + .06, top - .02, top + .16, .16, st["band"] or st["trim"])
    if fig: figure(F, fig, F.W * at, top + .02, fs, col=pl)
    return W, top
def F0(x0, z0, x1, z1, front, at): return dict(S=(x0 + (x1 - x0) * at, z1 - 1.2), N=(x1 - (x1 - x0) * at, z0 + 1.2), E=(x1 - 1.2, z1 - (z1 - z0) * at), W=(x0 + 1.2, z0 + (z1 - z0) * at))[front]
def hotel(G, x0, z0, x1, z1, floors, st, name, neon, up="w B w w B w", gf="S S E S S", c=.9, fin=1.3, seed=0, eyebrow=True):
    """Beach hotel: soft corners, sun ledges over the windows, a tall fin with the name in neon, a terrace roof to climb on. Faces the sea."""
    top = GF + FL * floors; st = {**st, "band": None, "goods": False}; f = lambda a, b, g, u: facade(G, a, b, 0, [(GF, g)] + [(FL, u)] * floors, st)
    F = f((x0 + c, z1), (x1 - c, z1), gf, up); E1 = f((x1 - c, z1), (x1, z1 - c), ".", "o"); W1 = f((x0, z1 - c), (x0 + c, z1), ".", "o"); E = f((x1, z1 - c), (x1, z0), ". L .", "w . w . w"); N = f((x1, z0), (x0, z0), ". D . R", "b w . w b"); W = f((x0, z0), (x0, z1 - c), ". . .", "w . w . w")
    body(G, x0, z0, x1, z1 - c, 0, top); body(G, x0 + c, z1 - c, x1 - c, z1, 0, top); q = c * 2 ** .5; [G.solid((x, top / 2, z1 - c), (q, top, q), np.pi / 4) for x in (x0 + c, x1 - c)]; used(x0, z0, x1, z1, top)
    if eyebrow:
        for i in range(floors):
            v = GF + FL * i + 1.66
            for w in (F, E1, W1): w.slab(-.02, w.W + .02, v, v + .10, .30, st["trim"], ends=w is F)
            for w in (E, W): w.slab(0, 3.2 if w is E else 0, v, v + .10, .30, st["trim"]) if w is E else w.slab(w.W - 3.2, w.W, v, v + .10, .30, st["trim"])
    for i in range(3): [w.slab(-.02, w.W + .02, top - .16 - .20 * i, top - .08 - .20 * i, .06, st["accent"], ends=False, solid=False) for w in (F, E1, W1)]
    Q = [(x0, top, z1 - c), (x0 + c, top, z1), (x1 - c, top, z1), (x1, top, z1 - c), (x1, top, z0), (x0, top, z0)]; G.face(Q, st["roof"], chart=Chart((x0, top, z1), (1, 0, 0), (0, 0, -1), x1 - x0, z1 - z0), tex=CONC); G.face(Q, st["roof"], far=True, tex=CONC)
    for a, b in zip(Q, Q[1:] + Q[:1]): w = Wall(G, (a[0], a[2]), (b[0], b[2]), top, top + .34); w.quad(0, w.W, 0, .34, st["wall"], grad=False); w.quad(0, w.W, 0, .34, st["wall"], -.14, grad=False) if False else None; G.face([w.P(0, .34), w.P(w.W, .34), w.P(w.W, .34, -.14), w.P(0, .34, -.14)], st["trim"]); G.face([w.P(w.W, 0, -.14), w.P(0, 0, -.14), w.P(0, .34, -.14), w.P(w.W, .34, -.14)], st["wall"]); w.block(0, w.W, 0, .34, -.14, 0)
    m = F.W / 2; hi = top - GF + 1.3   # the fin
    F.slab(m - fin / 2, m + fin / 2, GF + .1, top + 1.3, .46, st["accent"], w0=-.14); F.slab(m - fin / 2 - .22, m - fin / 2, GF + .1, top + .7, .30, light(st["accent"], .35), w0=-.14); F.slab(m + fin / 2, m + fin / 2 + .22, GF + .1, top + .7, .30, light(st["accent"], .35), w0=-.14); F.quad(m + fin / 2, m - fin / 2, GF + .1, top + 1.3, st["accent"], -.14, own=True, grad=False) if False else G.face([F.P(m + fin / 2, top - GF + GF, -.14), F.P(m - fin / 2, top, -.14), F.P(m - fin / 2, top + 1.3, -.14), F.P(m + fin / 2, top + 1.3, -.14)], st["accent"])
    G.face([F.P(m - fin / 2, GF, .46), F.P(m + fin / 2, GF, .46), F.P(m + fin / 2, top + 1.3, .46), F.P(m - fin / 2, top + 1.3, .46)], st["accent"], far=True); G.face([F.P(m - .20, GF + .5, .50), F.P(m + .20, GF + .5, .50), F.P(m + .20, top + 1.0, .50), F.P(m - .20, top + 1.0, .50)], neon, NEON, far=True)
    word = name.replace(" ", ""); sz = min(.62, (hi - .5) / len(word) / .86); y = top + 1.12
    for ch in word: y -= sz * .86; text(G, ch, F.P(m, y + sz * .04, .47), F.d, sz * .80, neon, NEON, .06, dark(neon, .3))
    ribbon(G, [(-fin / 2 + .07, GF + .2), (-fin / 2 + .07, top + 1.22), (fin / 2 - .07, top + 1.22), (fin / 2 - .07, GF + .2)], F.d, F.P(m, 0, .46), .045, neon, depth=.05)
    F.slab(.3, F.W - .3, GF - .12, GF + .04, 1.55, st["trim"], top=st["roof"]); ribbon(G, [(.32, GF - .04), (F.W - .32, GF - .04)], F.d, F.P(0, 0, 1.55), .05, neon, depth=.04)
    for u in np.linspace(.5, F.W - .5, 5):
        if abs(u - m) > .7: p = F.P(u, 0, 1.40); G.box((p[0], (GF - .12) / 2, p[2]), (.14, GF - .12, .14), st["trim"], skip="yY", solid=True)
    r = np.random.default_rng(seed + 5); used_ = []
    for k, s in (("roof_hatch", (1.25, 1.45, 1.35)), ("roof_ac", (.95, .7, .72)), ("roof_vent", (.3, .5, .3)), ("skylight", (1.4, .3, 1.))):
        for _ in range(20):
            px, pz = r.uniform(x0 + 1.2, x1 - 1.2), r.uniform(z0 + 1.2, z1 - 2.6)
            if all(np.hypot(px - a, pz - b) > 1.9 for a, b in used_): used_.append((px, pz)); G.piece(k, (px, top, pz)); G.solid((px, top + s[1] / 2, pz), s); break
    pipes(E, [E.W - .25], 0, top); pipes(W, [.25], 0, top); return F, top
def flats(G, x0, z0, x1, z1, front, floors, st, up="w s B s w", gf="b D b", esc="B", side="w . b . w", seed=0, junk=4, at=None, tank=False, **k):
    W, top = block(G, x0, z0, x1, z1, front, gf, up, floors, st, side=side, junk=junk, seed=seed, keep=[((x0 + x1) / 2, (z0 + z1) / 2, 1.2)] if tank else (), **k); F = W["F"]; F.slab(F.W / 2 - .8, F.W / 2 + .8, 1.75, 1.85, .55, st["trim"])
    for w in (F,): w.slab(-.05, w.W + .05, top - .05, top + .13, .14, st["trim"])
    if esc: w = W[esc]; escape(w, at if at is not None else w.W * .5, GF + .05, floors + 1 if False else floors)
    [pipes(W[s], [.22, W[s].W - .22], 0, top) for s in "RL"]
    if tank: G.piece("watertank", ((x0 + x1) / 2, top, (z0 + z1) / 2)); G.solid(((x0 + x1) / 2, top + 1.9, (z0 + z1) / 2), (1.7, 1.5, 1.7)); [G.solid(((x0 + x1) / 2 + a, top + .6, (z0 + z1) / 2 + b), (.12, 1.2, .12)) for a in (-.66, .66) for b in (-.66, .66)]
    return W, top
def tower(G, x0, z0, x1, z1, front, floors, st, name=None, cols=1.05, lobby="S S E S S", rib=3, neon=None, crown=1.0, seed=0, helipad=False):
    """Glass tower: rows of windows drawn by the shader, real ledges every second floor so you can climb and rest."""
    gh = 2.9; fh = 1.9; top = gh + fh * floors; D = dirs(front); C = dict(S=((x0, z1), (x1, z1)), E=((x1, z1), (x1, z0)), N=((x1, z0), (x0, z0)), W=((x0, z0), (x0, z1))); body(G, x0, z0, x1, z1, 0, top); used(x0, z0, x1, z1, top); out = {}
    for f in "SENW":
        a, b = C[f]; w = Wall(G, a, b, 0, top); n = max(2, round(w.W / cols)); front_ = f == D["F"]; cells = lobby if front_ else (". L ." if f == D["B"] else ". S S ."); g = facade(G, a, b, 0, [(gh, cells)], st); out[f] = w; k = int(rng.integers(1, 6))
        w.quad(0, w.W, gh, top, st["wall"], 0, GRID, [(k * 16, 0), (k * 16 + n, 0), (k * 16 + n, floors), (k * 16, floors)]); G.face([w.P(0, gh), w.P(w.W, gh), w.P(w.W, top), w.P(0, top)], st["wall"], GRID, [(k * 16, 0), (k * 16 + n, 0), (k * 16 + n, floors), (k * 16, floors)], w.ch, far=True)
        w.slab(-.05, w.W + .05, gh - .16, gh + .10, .34, st["trim"])
        for i in range(2, floors, 2): w.slab(-.04, w.W + .04, gh + fh * i - .06, gh + fh * i + .06, .22, st["trim"])
        for u in [0.] + [w.W * i / rib for i in range(1, rib)] + [w.W]: w.slab(max(0, u - .13), min(w.W, u + .13), gh, top + .35, .14, st["accent"], w0=0, solid=True)
    roof(G, x0, z0, x1, z1, top, st, .45, 2 if helipad else 5, seed, keep=[((x0 + x1) / 2, (z0 + z1) / 2, 3.2)] if helipad or crown else ()); cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    if helipad:
        A = np.arange(16) * np.pi / 8; [G.face([(cx + np.cos(a) * r, top + .02, cz + np.sin(a) * r) for r, a in ((2.6, a0), (2.3, a0), (2.3, a0 + np.pi / 8), (2.6, a0 + np.pi / 8))], "#ffe9a0") for a0 in A]; [G.box((cx + x, top + .02, cz), (.32, .03, 2.2), "#ffe9a0", skip="y") for x in (-.75, .75)]; G.box((cx, top + .02, cz), (1.3, .03, .32), "#ffe9a0", skip="y"); [G.piece("cone", (cx + np.cos(a) * 3.1, top, cz + np.sin(a) * 3.1)) for a in (.8, 2.4, 3.9, 5.5)]
    elif crown: s = min(x1 - x0, z1 - z0) * .5; G.box((cx, top + crown, cz), (s, 2 * crown, s), st["accent"], skip="y", solid=True, top=st["trim"]); G.box((cx, top + crown, cz), (s, 2 * crown, s), st["accent"], skip="y") if False else None; [G.face([w.P(w.W / 2 - s / 2, top, -w0), w.P(w.W / 2 + s / 2, top, -w0), w.P(w.W / 2 + s / 2, top + 2 * crown, -w0), w.P(w.W / 2 - s / 2, top + 2 * crown, -w0)], st["accent"], far=True) for f, w in out.items() for w0 in [((x1 - x0) if f in "EW" else (z1 - z0)) / 2 - s / 2]]; G.piece("antenna", (cx + s * .3, top + 2 * crown, cz))
    if name:
        w = out[D["F"]]; sz = min(1.0, w.W * .8 / text_polys(name, 1.)[1]); text(G, name, w.P(w.W / 2, top - .2 - sz * .9, .16), w.d, sz, neon or "#ffffff", NEON, .12, dark(neon or "#ffffff", .4)); G.face([w.P(w.W * .15, top - .15 - sz * .8, .2), w.P(w.W * .85, top - .15 - sz * .8, .2), w.P(w.W * .85, top - .3, .2), w.P(w.W * .15, top - .3, .2)], neon or "#ffffff", NEON, far=True)
        b = out[D["B"]]; text(G, name, b.P(b.W / 2, top - .2 - sz * .9, .16), b.d, sz, neon or "#ffffff", NEON, .12, dark(neon or "#ffffff", .4))
    return out, top
def gable(G, x0, z0, x1, z1, y, h, col, wall, along="x", o=.38, under=True, rt=RTILE, wt=PLASTER):
    """A roof with two slopes: tiles or sheet metal."""
    f = (lambda x, yy, z: (x, yy, z)) if along == "x" else (lambda x, yy, z: (z, yy, -x)); X0, X1, Z0, Z1 = (x0, x1, z0, z1) if along == "x" else (-z1, -z0, x0, x1); zm = (Z0 + Z1) / 2; half = (Z1 - Z0) / 2; dy = h * o / half; A = lambda x, yy, z: f(x, yy, z); t = .09
    for s in (1, -1):
        e = zm + s * (half + o); q = [A(X0 - o, y - dy, e), A(X1 + o, y - dy, e), A(X1 + o, y + h, zm), A(X0 - o, y + h, zm)]; q = q if s > 0 else [q[1], q[0], q[3], q[2]]; G.face(q, col, tex=rt)
        G.face(q, col, far=True, tex=rt); G.face([tuple(np.array(p) - [0, t, 0]) for p in (q[1], q[0], q[3], q[2])], "#fff4e0", tex=BOARDS); G.face([tuple(np.array(q[0]) - [0, t, 0]), tuple(np.array(q[1]) - [0, t, 0]), q[1], q[0]], WHITE)
        L_ = np.hypot(half + o, h + dy); ang = np.arctan2(h + dy, half + o); c = A((X0 + X1) / 2, y + (h - dy) / 2 - .03, zm + s * (half + o) / 2); G.solid(c, (X1 - X0 + 2 * o, .10, L_), 0 if along == "x" else np.pi / 2, 0, ang * s)
    for x, s in ((X1, 1), (X0, -1)):
        T = [A(x, y, Z1), A(x, y, Z0), A(x, y + h, zm)]; T = T if s > 0 else T[::-1]; G.face(T, wall, tex=wt); G.face(T, wall, far=True, tex=wt); G.solid(A(x - s * .06, y + h * .3, zm), (.12, h * .6, half * 1.1), 0 if along == "x" else np.pi / 2)
    G.face([A(X0 - o, y + h + .05, zm + .10), A(X1 + o, y + h + .05, zm + .10), A(X1 + o, y + h + .05, zm - .10), A(X0 - o, y + h + .05, zm - .10)], light(col, .2))
def house(G, x0, z0, x1, z1, front, st, tiles, floors=1, garage=True, along=None, gf=None, seed=0, porch=True, hgt=1.15):
    D = dirs(front); h = 2.05; wide = (x1 - x0) if front in "SN" else (z1 - z0); gf = gf or ("w D w G" if garage else "w D W"); rows = lambda c, u: [(h, c)] + [(FL, u)] * (floors - 1); W = around(G, x0, z0, x1, z1, 0, {D["F"]: rows(gf, "w w w"), D["R"]: rows("w . w", "w . w"), D["B"]: rows("w D W", "w w w"), D["L"]: rows("w . b", "b . w")}, st); top = h + FL * (floors - 1); body(G, x0, z0, x1, z1, 0, top + .1); used(x0, z0, x1, z1, top + hgt); along = along or ("x" if front in "SN" else "z"); gable(G, x0, z0, x1, z1, top, hgt, tiles, st["wall"], along, rt=st["rtex"], wt=st["tex"]); F = W[D["F"]]
    if porch:
        n = len(gf.replace(" ", "")); wt = np.array([{"G": 1.5, "W": 1.25}.get(c, 1.) for c in gf.replace(" ", "")]); e = np.concatenate([[0], np.cumsum(wt / wt.sum())]) * F.W; j = gf.replace(" ", "").index("D"); u = (e[j] + e[j + 1]) / 2; F.slab(u - 1.0, u + 1.0, 1.66, 1.76, 1.10, st["trim"], top=tiles); [G.box(F.P(u + s * .9, .83, 1.0), (.10, 1.66, .10), st["trim"], F.yaw, skip="yY", solid=True) for s in (-1, 1)]; G.box(F.P(u, .05, .55), (2.0, .10, 1.1), "#efe2c8", F.yaw, skip="y", solid=True, tex=CONC)
    cx, cz = (x0 * .75 + x1 * .25, z0 * .35 + z1 * .65); G.box((cx, top + hgt * .75, cz), (.42, 1.5, .42), "#ee7a56", skip="y", solid=True, top="#5a4a52", tex=BRICK); return W, top
def shed(G, x0, z0, x1, z1, front, st, name=None, gf="R D R", h=3.4, along=None, big=None, seed=0, up=None):
    """Warehouse: tall blank walls with ribs, roller doors, a low roof."""
    D = dirs(front); W = around(G, x0, z0, x1, z1, 0, {D["F"]: [(GF, gf), (h - GF, up or ". b . b .")], D["R"]: [(GF, "."), (h - GF, "b . b . b")], D["B"]: [(GF, ". D ."), (h - GF, ".")], D["L"]: [(GF, "."), (h - GF, "b . b . b")]}, st); body(G, x0, z0, x1, z1, 0, h); used(x0, z0, x1, z1, h + .9)
    gable(G, x0, z0, x1, z1, h, .9, st["roof"], st["wall"], along or ("x" if front in "SN" else "z"), .22, rt=RIBS, wt=st["tex"])
    if name: F = W[D["F"]]; sign(F, name, F.W / 2, h - .72, .52, "#fff0d2", dark("#fff0d2", .4), plate=st["accent"])
    pipes(W[D["R"]], [.3, W[D["R"]].W - .3], 0, h); return W, h
def deck_garage(G, x0, z0, x1, z1, st, name, decks=3):
    """Open car park: three decks, ramps, low walls. Good cover and easy to climb."""
    h = 2.0; used(x0, z0, x1, z1, 0); cx = (x0 + x1) / 2
    for i in range(1, decks + 1):
        y = h * i; rx0, rx1, rz0, rz1 = (x0 + .4, x0 + 3.2, z0 + 3.4, z1 - 3.4) if i <= decks - 0 else (0, 0, 0, 0)
        parts = [(x0, z0, x1, rz0), (x0, rz1, x1, z1), (rx1, rz0, x1, rz1), (x0, rz0, rx0, rz1)]
        for a, b, c, d in parts: G.box(((a + c) / 2, y - .09, (b + d) / 2), (c - a, .18, d - b), "#efe4d0", solid=True, top="#c6c2ba", tex=CONC)
        G.face([(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)], "#c6c2ba", far=True, tex=CONC)
        L = np.hypot(rz1 - rz0, h); a = np.arctan2(h, rz1 - rz0) * (1 if i % 2 else -1); zz = (rz0, rz1) if i % 2 else (rz1, rz0)   # ramp: up towards zz[0]
        P = [(rx0, y - h, zz[1]), (rx1, y - h, zz[1]), (rx1, y, zz[0]), (rx0, y, zz[0])]; P = P if i % 2 else [P[1], P[0], P[3], P[2]]; G.face(P, "#b4b0a8", tex=CONC); G.face([tuple(np.array(p) - [0, .16, 0]) for p in (P[1], P[0], P[3], P[2])], "#d8d0c0", tex=CONC); G.solid(((rx0 + rx1) / 2, y - h / 2 - .08, (rz0 + rz1) / 2), (rx1 - rx0, .16, L), 0, 0, a); G.solid((rx1 + .05, y - h / 2 + .0, (rz0 + rz1) / 2), (.10, .3, rz1 - rz0)) if False else None
        for (a_, b_, c_, d_) in ((x0, z1 - .14, x1, z1), (x0, z0, x1, z0 + .14), (x0, z0, x0 + .14, z1), (x1 - .14, z0, x1, z1)): G.box(((a_ + c_) / 2, y + .24, (b_ + d_) / 2), (c_ - a_, .48, d_ - b_), st["wall"], top=st["trim"], solid=True, tex=CONC); 
        for q in (((x0, z1), (x1, z1)), ((x1, z1), (x1, z0)), ((x1, z0), (x0, z0)), ((x0, z0), (x0, z1))): G.face([(q[0][0], y - .18, q[0][1]), (q[1][0], y - .18, q[1][1]), (q[1][0], y + .48, q[1][1]), (q[0][0], y + .48, q[0][1])], st["wall"], far=True)
    for x in np.linspace(x0 + .2, x1 - .2, 4):
        for z in np.linspace(z0 + .2, z1 - .2, 4):
            if x > x0 + 3.4 or z in (z0 + .2, z1 - .2) or abs(z - z0 - .2) < .1 or abs(z - z1 + .2) < .1 or x < x0 + .3: G.box((x, h * decks / 2, z), (.32, h * decks, .32), st["trim"], skip="yY", solid=True, tex=CONC)
    w = Wall(G, (x0, z1), (x1, z1), 0, h * decks); sign(w, name, w.W * .62, h * decks - .15, .55, "#ffffff", dark("#ffffff", .4), plate=st["accent"]); [ribbon(G, [(0, y), (w.W, y)], w.d, w.P(0, 0, .0), .05, "#ffd060", depth=.03) for y in (h + .1,)]
    return w
