"""Lamps, palms, benches, parked cars and signs along the streets, plus the ground itself: roads, kerbs, lawns, pools."""
from coast import *
from shapely.ops import unary_union
from shapely.geometry import MultiPolygon, GeometryCollection, box as rbox
PARKED, LANES = [], []
XS, XE, ZS, ZE = AX[0], AX[-1], SZ[0], SZ[-1]
ROADS = unary_union([rect(a - HR, ZS - HR, a + HR, ZE + HR) for a in AX] + [rect(XS - HR, s - HR, XE + HR, s + HR) for s in SZ]).buffer(1.3, join_style=1, quad_segs=4).buffer(-1.3, join_style=1, quad_segs=4)
s0z = lambda z: z > -3.   # palms south of Coral Street, mostly broad trees north of it
def furniture():
    r = np.random.default_rng(21); seq = ["palm", "bin", "palm", "bench", "palm", "news", "palm", "meter", "palm", "planter", "palm", "mailbox"]
    def side(px, pz, dx, dz, L, inward, busy, k0):
        """One pavement edge from (px, pz) along (dx, dz). inward: yaw that looks at the road."""
        ax, az = np.cos(inward), -np.sin(inward); s = 7.6; k = k0; lamp = True
        while s < L - 7.0:
            x, z = px + dx * s, pz + dz * s; g = at(x, z)
            if lamp: prop("lamp", x, WALK, z, inward); g.solid((x, 1.6, z), (.13, 3.2, .13)); s += 3.0
            else:
                it = seq[k % len(seq)]; k += 1; back = inward + np.pi
                if it == "palm": (tree if s0z(z) or r.random() < .30 else (lambda a_, b_: leafy(a_, b_, 1, s=.80)))(x, z)
                elif it == "bench": prop("bench", x, WALK, z, back if busy else inward)
                elif it == "news": prop(f"news_{k % 2}", x, WALK, z, back); prop("bin", x + dx * .55, WALK, z + dz * .55, back)
                elif it == "meter": [prop("meter", x + dx * q, WALK, z + dz * q, inward) for q in (-1.5, 1.5)]
                else: prop(it, x, WALK, z, back)
                s += 3.0
            lamp = not lamp
    n = 0
    for i, a in enumerate(AX):
        for s0, s1 in zip(SZ, SZ[1:]):
            n += 1; side(a - 3.38, s0, 0, 1, s1 - s0, np.pi / 2, True, n * 3) if True else None; side(a + 3.38, s0, 0, 1, s1 - s0, -np.pi / 2, True, n * 3 + 5)
    for j, s in enumerate(SZ):
        for a0, a1 in zip(AX, AX[1:]): n += 1; side(a0, s - 3.38, 1, 0, a1 - a0, 0., True, n * 5); (side(a0, s + 3.38, 1, 0, a1 - a0, np.pi, True, n * 5 + 3))
    for i, a in enumerate(AX):   # corners
        for j, s in enumerate(SZ):
            big = 0 < i < 4 and 0 < j
            for sx, sz, yaw in ((-1, -1, np.pi / 2), (1, -1, 0.), (1, 1, -np.pi / 2), (-1, 1, np.pi)):
                x, z = a + sx * 3.55, s + sz * 3.55
                if big: prop("signal", x, WALK, z, yaw); at(x, z).solid((x, 1.35, z), (.12, 2.7, .12)); at(x, z).solid((x + np.sin(yaw) * .9, 2.52, z + np.cos(yaw) * .9), (.10, .10, 1.8), yaw)
                elif (sx, sz) in ((-1, -1), (1, 1)): prop("stopsign", x, WALK, z, np.pi * (sz < 0)); at(x, z).solid((x, .8, z), (.08, 1.6, .08))
            prop("hydrant", a + 5.0, WALK, s + 3.5, 0)
    [signpost(a - 3.7, s - 4.6, 0, STREETS[j]) for j, s in enumerate(SZ) for i, a in enumerate(AX) if (i + j) % 2 == 0]; [signpost(a + 4.6, s + 3.7, np.pi / 2, AVENUES[i], "#2b3a67") for j, s in enumerate(SZ) for i, a in enumerate(AX) if (i + j) % 2 == 1]
    [prop("busstop", x, WALK, z, y) for x, z, y in ((-30, 46.4, np.pi), (68, -10.0, 0) if False else (24, -1.9 - .0, np.pi), (-76, -45.8, np.pi), (70, 37.8, 0) if False else (66, -54.6, 0))]; [prop("atm", x, WALK, z, y) for x, z, y in ((20.1, -14.4, np.pi / 2), (-22.0, -11.9, 0), (39.0, 6.0, np.pi / 2))]
    for x, z in ((-38.6, -27), (-26, -24.2), (-13, -30), (-46.8, 17), (-29.5, 12.0), (-12, 15), (4, 16.8), (25, 12.2), (36.5, 17), (53, 16), (71, 12), (88, 14), (-96, -26), (-70, -27.5), (52, -28.6), (90, -27.4), (3.4, -30.6), (22, -73.6), (70.4, -72)): prop("dumpster", x, WALK, z, (0., np.pi / 2, np.pi)[int(r.integers(3))]); (prop("trash", x + 1.35, WALK, z + .3, r.uniform(0, 6)) if r.random() < .7 else None)
    for x, z in ((-44, -24.5), (-18, -25), (-40, 12), (-18, 19), (9, 13), (33, 13.6), (60, 18), (84, 19), (-90, -29.5), (30, -72), (86, -72.6), (55, -84.5)): prop("crate", x, WALK, z, r.uniform(0, 1.5)); (prop("crate", x + .1, WALK + .57, z, r.uniform(0, 1.5)), prop("crate", x + .72, WALK, z + .1, r.uniform(0, 1.5))) if r.random() < .6 else None
    [prop("vending_0" if i % 2 else "vending_1", x, WALK, z, y) for i, (x, z, y) in enumerate(((-9.1, -18, np.pi / 2), (-22.0, .3, np.pi), (38.9, -40, np.pi / 2), (-59.0, -40, np.pi / 2), (70.9, .2, np.pi), (92.4, 28, np.pi / 2), (-98.4, 30, -np.pi / 2)))]
    # cafe tables, plaza, hotel terraces
    for x, z in [(17.6, -1.6), (20.4, -1.6), (23.2, -1.6), (24.4, -16.5), (27.4, -16.5), (24.4, -20), (-32, -1.7), (-28.6, -1.7), (-45.5, -10.3), (-42, -10.3)] + [(x, 36.9) for x in (-46.4, -43.6, -40, -37.2, -31.8, -24, -18.6, -11.4, 3.4, 6, 10.2, 12.8, 18, 25, 30.4, 36.6, 52.4, 56, 59.2, 65, 68.4, 71.8)]: prop("table", x, WALK, z); [prop("chair", x + s * .52, WALK, z, -s * np.pi / 2) for s in (-1, 1)]; (prop(f"parasol_{int(r.integers(3))}", x, WALK, z) if r.random() < .6 else None)
    fountain(31.6, -20.4, 2.6); [prop("bench", 31.6 + np.cos(q) * 4.3, WALK, -20.4 + np.sin(q) * 4.3, -q + np.pi / 2) for q in (0.4, 1.6, 2.8, 4.2, 5.4)]; [tree(x, z) for x, z in ((22.4, -27.2), (37.2, -27.2), (37.2, -13), (22.6, -13.2), (68, -40), (73.8, -36), (68, -20), (73.6, -15), (70.8, -27))]; [prop("planter", x, WALK, z) for x, z in ((21.2, -23), (21.2, -17.6), (34, -12.6), (28, -12.6), (66.4, -31), (75.4, -31), (66.4, -22), (75.4, -22), (70.8, -43), (70.8, -13))]; [prop("bench", x, WALK, z, y) for x, z, y in ((70.8, -34, 0), (70.8, -20, np.pi))]
    # ropes between the roofs
    for a, b in (((-37.2, 6.0, -17), (-34.8, 4.2, -17)), ((-48.0, 9.8, -34.2), (-47.2, 6.0, -22.8)), ((-28, 8.0, -34.0), (-28, 4.1, -22.6)), ((-15, 11.8, -34.0), (-15, 4.2, -22.6)), ((-42, 4.2, 9.9), (-42, 9.9, 23.4)), ((-17, 6.1, 9.9), (-16, 11.8, 23.8)), ((7, 6.1, 10.6), (8, 11.8, 23.4)), ((33, 6.1, 10.4), (33, 9.9, 23.4)), ((20.6, 11.8, -38), (23.6, 14.0, -38)), ((64.6, 21.4, -20), (77.4, 9.9, -20)), ((64.2, 11.8, -38), (77.0, 16.0, -38)), ((61.2, 4.2, 6), (61.4, 6.1, 6)) if False else ((66, 6.1, 9.0), (64, 13.7, 22.0)), ((88, 4.2, 9.4), (86, 6.1, 23.2)), ((30, 9.9, -66.6), (30, 11.8, -75.8)), ((38.3, 4.2, -.2) if False else (13.7, 6.1, 5), (15.9, 4.2, 5)), ((19.7, 5.0, -20), (23.8, 9.0, -31.0)), ((-23.2, 4.2, -14), (-20.9, 4.2, -14))): rope(a, b, .35 if np.hypot(a[0] - b[0], a[2] - b[2]) > 5 else .08)
def lanes():
    r = np.random.default_rng(33); cols = 9
    for i, a in enumerate(AX):
        for s0, s1 in zip(SZ, SZ[1:]):
            for sd in (-1, 1):
                for z in np.arange(s0 + 9.5, s1 - 9.0, 3.6):
                    if r.random() < (.30 if 0 < i < 4 else .18): PARKED.append(dict(k=int(r.random() < .22), p=[round(a + sd * 2.32, 2), 0, round(float(z + r.uniform(-.25, .25)), 2)], r=round(float(np.pi * (sd < 0) + r.normal(0, .02)), 3), c=int(r.integers(cols))))
    for j, s in enumerate(SZ):
        for a0, a1 in zip(AX, AX[1:]):
            for sd in (-1, 1):
                for x in np.arange(a0 + 9.5, a1 - 9.0, 3.6):
                    if r.random() < (.34 if j in (2, 3) else .2) and not (j == 2 and a0 == -103 and sd > 0 and x < -74): PARKED.append(dict(k=int(r.random() < .22), p=[round(float(x + r.uniform(-.25, .25)), 2), 0, round(s + sd * 2.32, 2)], r=round(float(np.pi / 2 * -sd + np.pi * 0 + r.normal(0, .02)), 3), c=int(r.integers(cols))))
    [PARKED.append(dict(k=k, p=[x, WALK, z], r=y, c=c)) for k, x, z, y, c in ((2, 5.0, -83, 0, 0), (2, 8.2, -83, 0, 0), (2, 14.6, -83, 0, 0), (0, -61.8, -74.6, np.pi / 2, 3), (1, 86, -72, np.pi / 2, 1), (1, -20, 13.2, np.pi / 2, 6), (0, 62, 13, -np.pi / 2, 2), (0, -84.5, 2.4 - 1.35, np.pi / 2, 4))]
    [PARKED.append(dict(k=int(r.random() < .2), p=[round(float(x), 2), round(2.0 * lv + .0, 2) if lv else WALK, z], r=0 if z < -70 else np.pi, c=int(r.integers(cols)))) for lv in range(4) for z in (-79.4, -59.4) for x in np.arange(55.2, 67.6, 1.9) if r.random() < .42]
# ---------------------------------------------------------------- the ground
COL = dict(asphalt="#838994", walk="#eadfca", curb="#fbf4e4", concrete="#e2dac9", alley="#bdbab4", grass="#88c86a", plaza="#f4dcb2", path="#f6e2b0", tiles="#dcf3f4", wood="#dcae72", court="#ff8a5c", mark="#ffffff", yellow="#ffc936", line="#ffffff", pool="#74e0ee")
CODE = dict(asphalt=ASPH, walk=SLAB, curb=CONC, concrete=CONC, alley=CONC, grass=GRASS, plaza=SETTS, path=GRAVEL, tiles=TILE, wood=PLANK, court=ASPH, mark=ASPH + 32, yellow=ASPH + 32, line=ASPH + 32)   # + 32: worn paint
def rects_minus(R, holes):   # cut rectangles out of a rectangle
    out = [R]
    for h in holes:
        nx = []
        for r in out:
            if h[0] >= r[2] or h[2] <= r[0] or h[1] >= r[3] or h[3] <= r[1]: nx.append(r); continue
            a, b, c, d = max(h[0], r[0]), max(h[1], r[1]), min(h[2], r[2]), min(h[3], r[3]); nx += [q for q in ((r[0], r[1], a, r[3]), (c, r[1], r[2], r[3]), (a, r[1], c, b), (a, d, c, r[3])) if q[2] - q[0] > 1e-3 and q[3] - q[1] > 1e-3]
        out = nx
    return out
POOLS = []
def make_ground():
    """-> list of (cell, triangles, colours, code) plus the boxes you stand on."""
    marks = []; M = lambda a, b, c, d, k="mark": marks.append((k, rbox(min(a, c), min(b, d), max(a, c), max(b, d))))
    for a in AX:
        for s0, s1 in zip(SZ, SZ[1:]): [M(a - .05, z, a + .05, z + 1.1, "yellow") for z in np.arange(s0 + 6.6, s1 - 7.2, 2.2)]
    for s in SZ:
        for a0, a1 in zip(AX, AX[1:]): [M(x, s - .05, x + 1.1, s + .05, "yellow") for x in np.arange(a0 + 6.6, a1 - 7.2, 2.2)]
    for i, a in enumerate(AX):
        for j, s in enumerate(SZ):
            for sg in (-1, 1):
                if 0 <= j + sg < 4: [M(x, s + sg * 3.55, x + .34, s + sg * 5.05) for x in np.arange(a - 2.72, a + 2.5, .68)]; M(a - 2.85 if sg < 0 else a + .10, s + sg * 5.45, a - .10 if sg < 0 else a + 2.85, s + sg * 5.65)
                if 0 <= i + sg < 5: [M(a + sg * 3.55, z, a + sg * 5.05, z + .34) for z in np.arange(s - 2.72, s + 2.5, .68)]; M(a + sg * 5.45, s + .10 if sg < 0 else s - 2.85, a + sg * 5.65, s + 2.85 if sg < 0 else s - .10)
    pats = [(k, p) for k, p in GROUND if k != "pool"]; pools = [p for k, p in GROUND if k == "pool"]; pats.append(("curb", LAND.difference(ROADS).intersection(ROADS.buffer(.17))))
    for x0, z0, x1, z1 in ((-20.5, -85.6, -10.4, -73.4),):   # basketball lines
        L = lambda a, b, c, d: pats.append(("line", rbox(min(a, c), min(b, d), max(a, c), max(b, d)))); m, c = (z0 + z1) / 2, (x0 + x1) / 2; [L(*q) for q in ((x0 + .3, z0 + .3, x1 - .3, z0 + .38), (x0 + .3, z1 - .38, x1 - .3, z1 - .3), (x0 + .3, z0 + .3, x0 + .38, z1 - .3), (x1 - .38, z0 + .3, x1 - .3, z1 - .3), (x0 + .3, m - .04, x1 - .3, m + .04))]; pats.append(("line", Point(c, m).buffer(1.5).difference(Point(c, m).buffer(1.42)))); [pats.append(("line", rbox(c - 1.4, z0 + .3 if s < 0 else z1 - 3.3, c + 1.4, z0 + 3.3 if s < 0 else z1 - .3).difference(rbox(c - 1.32, z0 if s < 0 else z1 - 3.22, c + 1.32, z0 + 3.22 if s < 0 else z1)))) for s in (-1, 1)]
    for lx in np.arange(4.0, 18.5, 1.9): pats.append(("line", rbox(lx - .04, -86.0, lx + .04, -81.4)))
    solid_b = unary_union([rbox(a + .05, b + .05, c - .05, d - .05) for a, b, c, d, h in NAV if h > 0]); holes = unary_union([rbox(x - s, z - s, x + s, z + s) for x, z, s in HOLES] + [p for p in pools]); walk = LAND.difference(ROADS).difference(solid_b).difference(holes); layers = []; rest = walk
    for k, p in reversed(pats): q = rest.intersection(p); rest = rest.difference(p); layers.append((k, q, WALK))
    layers.append(("walk", rest, WALK)); road = ROADS; mk = {}
    for k, p in marks: mk.setdefault(k, []).append(p)
    for k, L in mk.items(): u = unary_union(L).intersection(ROADS); layers.append((k, u, 0.)); road = road.difference(u)
    layers.append(("asphalt", road, 0.)); out = {}
    for k, shape, y in layers:
        x0, z0, x1, z1 = shape.bounds if not shape.is_empty else (0, 0, 0, 0)
        for cx in range(int(np.floor(x0 / 40)), int(np.floor(x1 / 40)) + 1):
            for cz in range(int(np.floor(z0 / 40)), int(np.floor(z1 / 40)) + 1):
                p = shape.intersection(rbox(cx * 40, cz * 40, cx * 40 + 40, cz * 40 + 40)); polys = [g for g in (p.geoms if hasattr(p, "geoms") else [p]) if g.geom_type == "Polygon" and g.area > 1e-4]
                for g in polys: V, T = cut_poly(np.array(g.exterior.coords[:-1]), [np.array(r.coords[:-1]) for r in g.interiors]); out.setdefault((cx, cz), []).append((np.stack([V[T][..., 0], np.full(T.shape, y), V[T][..., 1]], -1)[:, ::-1], hexc(COL[k]), CODE[k]))
    for ring in [r for g in (ROADS.geoms if hasattr(ROADS, "geoms") else [ROADS]) for r in [g.exterior] + list(g.interiors)]:   # kerb sides, looking at the road
        c = np.array(ring.coords)
        for a, b in zip(c, c[1:]):
            m = (a + b) / 2; d = b - a; n = np.array([-d[1], d[0]]); n = n / (np.linalg.norm(n) + 1e-9); q = [a, b] if ROADS.contains(Point(*(m + n * .05))) else [b, a]; A = [(q[0][0], 0, q[0][1]), (q[1][0], 0, q[1][1]), (q[1][0], WALK, q[1][1]), (q[0][0], WALK, q[0][1])]; T = np.array([[A[0], A[1], A[2]], [A[0], A[2], A[3]]]); nn = np.cross(T[0, 1] - T[0, 0], T[0, 2] - T[0, 0]); w = np.array([n[0], 0, n[1]]) * (1 if q[0] is a else -1); T = T if nn @ w > 0 else T[:, ::-1]; out.setdefault((int(np.floor(m[0] / 40)), int(np.floor(m[1] / 40))), []).append((T, hexc("#d8cfbc"), CONC))
    # what you stand on: road level everywhere, pavements on top
    cut = [(x - s, z - s, x + s, z + s) for x, z, s in HOLES] + [p.bounds for p in pools]; boxes = [(*r, -.50, 0.) for r in rects_minus(LAND.bounds, cut)]; X = [LAND.bounds[0]] + [v for a in AX for v in (a - HR, a + HR)] + [LAND.bounds[2]]; Z = [LAND.bounds[1]] + [v for s in SZ for v in (s - HR, s + HR)] + [LAND.bounds[3]]
    for x0, x1 in zip(X[::2], X[1::2]):
        for z0, z1 in zip(Z[::2], Z[1::2]): boxes += [(*r, 0., WALK) for r in rects_minus((x0, z0, x1, z1), cut)]
    for p in pools:   # pool: walls, floor and water
        x0, z0, x1, z1 = p.bounds; g = at((x0 + x1) / 2, (z0 + z1) / 2); D = 1.25; POOLS.append(dict(y=-.10, r=[x0, z0, x1, z1], d=D)); boxes += [(x0 - .3, z0 - .3, x1 + .3, z1 + .3, -D - .4, -D), (x0 - .4, z0 - .4, x0, z1 + .4, -D, -.4), (x1, z0 - .4, x1 + .4, z1 + .4, -D, -.4), (x0, z0 - .4, x1, z0, -D, -.4), (x0, z1, x1, z1 + .4, -D, -.4)]; c = np.array(p.exterior.coords); c = c if p.exterior.is_ccw else c[::-1]
        for a, b in zip(c, c[1:]): [g.face([(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])], k) if False else g.face([(b[0], y0, b[1]), (a[0], y0, a[1]), (a[0], y1, a[1]), (b[0], y1, b[1])][::-1] if True else [], k) for y0, y1, k in ((-D, -.16, "#8fe8f2"), (-.16, WALK, "#4fc3dc"))]
        V, T = cut_poly(c[:-1]); [g.face([(V[i][0], -D, V[i][1]) for i in t[::-1]], "#7fe2ee", tex=TILE) for t in T]
    return out, boxes
SHELLS = [(-97.2, 6.6), (-48.3, -.3), (1.7, -.3), (-34.8, -22.4), (-20.9, -22.4), (1.7, -28.8), (1.7, -71.8), (-117.2, -16.4)]
