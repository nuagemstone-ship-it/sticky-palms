"""The storm drains under the streets: straight concrete tunnels with a gutter of shallow water, grates, pipes, lamps and graffiti."""
from streets import *
from shapely.geometry import MultiPolygon
FLOOR, TOP, CHAM = -2.35, -.60, .32; WATER_Y, DRAIN_Y = -2.41, -.55
TUN = [((-117.5, -6), (108.5, -6), 1.45), ((-4, -71), (-4, 53), 1.45), ((-54, -50), (-54, -6), 1.30), ((-54, -50), (44, -50), 1.30), ((44, -50), (44, -6), 1.30), ((44, -6), (44, 16), 1.25), ((44, 16), (-4, 16), 1.25), ((-54, -6), (-54, 16), 1.25), ((-54, 16), (-4, 16), 1.25)]
ROOMS = [(-54, -6, 2.9), (-4, -6, 3.4), (44, -6, 2.9), (-4, -50, 2.9), (-4, 16, 2.8), (76, -6, 2.6), (-86, -6, 2.6)]      # wider chambers with a basin
SHAFTS = [(-30.0, -28.0, "Noodle alley"), (-29.0, 16.0, "Barber alley"), (24.5, 16.0, "Cinema alley"), (57.0, -28.6, "Tower alley"), (-90.5, -26.5, "Donut alley"), (-8.4, -71.0, "Mango Park"), (12.0, -76.5, "Police yard"), (80.5, 15.6, "Bowling alley"), (-110.6, -11.4, "Bob's boats")]
LINKS = [((-30, -28), (-30, -6)), ((57, -28.6), (57, -6)), ((-90.5, -26.5), (-90.5, -6)), ((-8.4, -71), (-4, -71)), ((12, -76.5), (12, -71)), ((12, -71), (-4, -71)), ((80.5, 15.6), (80.5, -6)), ((-110.6, -11.4), (-110.6, -6))]
for x, z, nm in SHAFTS: HOLES.append((x, z, .56))
BEACH_OUT, SEA_OUT, EAST_OUT = (-4, 53), (-117.5, -6), (108.5, -6)
DR = Geo(); DLIGHT, ART = [], []
CON, CON2, DAMP = "#d6dbe4", "#b4c0d6", "#27a89a"
def strip(a, b, w, e=None): (x0, z0), (x1, z1) = a, b; e = w if e is None else e; return rbox(min(x0, x1) - (e if z0 == z1 else w), min(z0, z1) - (e if x0 == x1 else w), max(x0, x1) + (e if z0 == z1 else w), max(z0, z1) + (e if x0 == x1 else w))
def rects(shape):   # a right-angled shape as a few rectangles
    ps = [g for g in (shape.geoms if hasattr(shape, "geoms") else [shape]) if g.geom_type == "Polygon"]; out = []
    for p in ps:
        c = np.concatenate([np.array(r.coords) for r in [p.exterior] + list(p.interiors)]); xs, zs = np.unique(c[:, 0].round(4)), np.unique(c[:, 1].round(4)); row = {}
        for z0, z1 in zip(zs, zs[1:]):
            run = None
            for x0, x1 in zip(xs, xs[1:]):
                if p.contains(Point((x0 + x1) / 2, (z0 + z1) / 2)): run = [run[0] if run else x0, x1]
                elif run: out.append((run[0], z0, run[1], z1)); run = None
            if run: out.append((run[0], z0, run[1], z1))
    return out
def polys(s): return [g for g in (s.geoms if hasattr(s, "geoms") else [s]) if g.geom_type == "Polygon" and g.area > 1e-4]
def flat_(shape, y, col, up=True, mat=PAINT):   # floors and ceilings, in pieces of 6 m so every piece gets its own bit of light map
    x0, z0, x1, z1 = shape.bounds
    for x in np.arange(np.floor(x0 / 6) * 6, x1, 6.):
        for z in np.arange(np.floor(z0 / 6) * 6, z1, 6.):
            for p in polys(shape.intersection(rbox(x, z, x + 6, z + 6))):
                a, b, c, d = p.bounds; ch = Chart((a, y, d) if up else (a, y, b), (1, 0, 0), (0, 0, -1) if up else (0, 0, 1), c - a, d - b); V, T = cut_poly(np.array(p.exterior.coords[:-1]), [np.array(r.coords[:-1]) for r in p.interiors]); k = col if isinstance(col, str) else col[int(abs(x + z) // 6) % len(col)]; [DR.face([(V[i][0], y, V[i][1]) for i in (t[::-1] if up else t)], k, mat, chart=ch, tex=CONC) for t in T]
def make():
    r = np.random.default_rng(12); allt = TUN + [(a, b, 1.05) for a, b in LINKS]; ends = lambda a, b, w: w if not (abs(a[0]) > 108 and a[1] == -6 and b[1] == -6 or b[1] == 53) else 0.
    tube_ = []
    for a, b, w in allt:
        s = strip(a, b, w); x0, z0, x1, z1 = s.bounds; tube_.append(rbox(max(x0, -117.5), z0, min(x1, 108.5), min(z1, 53.)))
    room = [rbox(x - q, z - q, x + q, z + q) for x, z, q in ROOMS]; U = unary_union(tube_ + room); basin = unary_union([rbox(x - q + .95, z - q + .95, x + q - .95, z + q - .95) for x, z, q in ROOMS]); gut = unary_union([strip(a, b, .42 if w > 1.2 else .30, .0).intersection(U) for a, b, w in allt]).difference(basin); walk = U.difference(gut).difference(basin); holes = unary_union([rbox(x - s, z - s, x + s, z + s) for x, z, n in SHAFTS for s in (.56,)])
    H = TOP - FLOOR; Hw = H - CHAM; flat_(walk, FLOOR, (CON, CON2)); flat_(gut, FLOOR - .20, DAMP); flat_(basin, FLOOR - 1.2, DAMP)
    # walls: every straight piece of the outline, looking inwards
    walls = []; tops = []
    for p in polys(U):
        for ring in [p.exterior] + list(p.interiors):
            c = np.array(ring.simplify(1e-3).coords)[:-1]; n = len(c); dirs_ = [c[(i + 1) % n] - c[i] for i in range(n)]; nin = []
            for i in range(n): d = dirs_[i] / np.hypot(*dirs_[i]); q = np.array([-d[1], d[0]]); m = (c[i] + c[(i + 1) % n]) / 2; nin.append(q if U.contains(Point(*(m + q * .05))) else -q)
            t = [c[i] + (nin[i] + nin[i - 1]) * CHAM for i in range(n)]; op = []
            for i in range(n):
                a, b = c[i], c[(i + 1) % n]; op.append((a[0] == b[0] and (abs(a[0] + 117.5) < .01 or abs(a[0] - 108.5) < .01)) or (a[1] == b[1] and abs(a[1] - 53.) < .01))
            for i in range(n):
                if op[i]: continue
                a, b = c[i], c[(i + 1) % n]; ta, tb = t[i].copy(), t[(i + 1) % n].copy(); (ta.__setitem__(slice(None), a + nin[i] * CHAM) if op[i - 1] else None); (tb.__setitem__(slice(None), b + nin[i] * CHAM) if op[(i + 1) % n] else None); d = b - a; w3 = np.cross(np.array([d[0], 0, d[1]]), UP); fwd = w3[0] * nin[i][0] + w3[2] * nin[i][1] > 0; P0, P1, Q0, Q1 = (a, b, ta, tb) if fwd else (b, a, tb, ta); walls.append((P0, P1, Q0, Q1, nin[i]))
            tops.append([a + nin[i] * CHAM if False else t[i] for i, a in enumerate(c)] if not any(op) else [q for i in range(n) for q in ([c[i] + nin[i - 1] * CHAM] if op[i] else ([c[i] + nin[i] * CHAM] if op[i - 1] else [t[i]]))])
    ceil = Polygon(tops[0], tops[1:]).buffer(0); flat_(ceil.difference(holes), TOP, (CON2, CON), up=False); W = []
    for P0, P1, Q0, Q1, nn in walls:
        w = Wall(DR, P0, P1, FLOOR, TOP); w.tex = CONC; W.append(w); L = w.W; n = max(1, round(L / 2.4))
        for i in range(n): u0, u1 = L * i / n, L * (i + 1) / n; w.quad(u0, u1, 0, .34, DAMP, grad=False); w.quad(u0, u1, .34, Hw, CON if i % 2 else CON2, grad=False)
        q = lambda p, y: (p[0], y, p[1]); DR.face([q(P0, TOP - CHAM), q(P1, TOP - CHAM), q(Q1, TOP), q(Q0, TOP)], CON2, tex=CONC)
        if L > 1.6: [w.slab(u - .07, u + .07, 0, Hw, .035, "#d6d8d2", solid=False, under=False) for u in [L * i / n for i in range(n + 1)] if .5 < u < L - .5]
        DR.solid(w.P(L / 2, H / 2 - .6, -.20), (L + .1, H + 1.6, .40), w.yaw); DR.solid(w.P(L / 2, H - CHAM / 2 + .03, CHAM / 2 - .03), (L, .06, CHAM * 1.5), w.yaw, 0, .785)
    for x, z, nm in SHAFTS:
        s = .56; g_ = at(x, z); inside_ = nm.startswith("Bob")
        for a, b, u in ((1, 0, (0, 0, 1)), (-1, 0, (0, 0, -1)), (0, 1, (-1, 0, 0)), (0, -1, (1, 0, 0))): c0 = np.array([x + a * s, 0, z + b * s]); u = np.array(u, float); DR.face([c0 - u * s + [0, .085, 0], c0 - u * s + [0, TOP, 0], c0 + u * s + [0, TOP, 0], c0 + u * s + [0, .085, 0]], CON2, tex=CONC); DR.solid(c0 + np.array([a, 0, b]) * .15 - [0, .27, 0], (.3 if a else 2 * s + .6, .70, .3 if b else 2 * s + .6)); (g_.box((x + a * (s + .06), .10, z + b * (s + .06)), (.12 if a else 2 * s + .24, .05, .12 if b else 2 * s + .24), "#6d747c", skip="y", solid=True))
        DR.piece("ladder", (x, FLOOR, z - s - .02), 0, (1, 1.30, 1)); DR.solid((x, FLOOR / 2 + .05, z - s + .10), (.38, 2.45, .08)); DLIGHT.append((np.array([x, -.35, z]), hexc("#e6f1ff"), 6.5, 2.6, np.array([0, -1., 0])))
    # the gutter: low sides, now and then a grate to cross it; the basins get a railing-free edge and a grate bridge
    for shape, dep in ((gut, .20), (basin, 1.2)):
        for p in polys(shape):
            for ring in [p.exterior] + list(p.interiors):
                c = np.array(ring.coords)
                for a, b in zip(c, c[1:]):
                    m = (a + b) / 2; d = b - a; q = np.array([-d[1], d[0]]) / max(np.hypot(*d), 1e-9); q = q if shape.contains(Point(*(m + q * .03))) else -q; w3 = np.cross(np.array([d[0], 0, d[1]]), UP); f = w3[0] * q[0] + w3[2] * q[1] > 0; e = LineString([a - q * .02, b - q * .02])
                    for beside, top in ((walk, FLOOR),) + (((gut, FLOOR - .20),) if dep > 1 else ()):   # up to the walkway, or up to the bed of the gutter that runs in
                        cut_ = e.intersection(beside)
                        for g_ in (cut_.geoms if hasattr(cut_, "geoms") else [cut_]):
                            if g_.geom_type != "LineString" or g_.length < .03: continue
                            u, v = np.array(g_.coords[0]) + q * .02, np.array(g_.coords[-1]) + q * .02; u, v = (u, v) if (v - u) @ d > 0 else (v, u); Wall(DR, u if f else v, v if f else u, FLOOR - dep, top).quad(0, np.hypot(*(v - u)), 0, top - FLOOR + dep, DAMP, grad=False, tex=CONC)
    [DR.solid(((a + c) / 2, FLOOR - .15, (b + d) / 2), (c - a, .30, d - b)) for a, b, c, d in rects(walk)]; [DR.solid(((a + c) / 2, FLOOR - .35, (b + d) / 2), (c - a, .30, d - b)) for a, b, c, d in rects(gut)]; [DR.solid(((a + c) / 2, FLOOR - 1.35, (b + d) / 2), (c - a, .30, d - b)) for a, b, c, d in rects(basin)]; [DR.solid(((a + c) / 2, -.54, (b + d) / 2), (c - a, .12, d - b)) for a, b, c, d in rects(U.difference(holes))]
    for x, z, q in ROOMS:
        k = q - .95; along = 0 if x in (-86, 76, -54, 44, -4) else 1; n = round(2 * k / 1.0); s = 2 * k / n
        for i in range(n): p = (x - k + s * (i + .5), z) if not along else (x, z - k + s * (i + .5)); DR.piece("grate", (p[0], FLOOR + .005, p[1]), 0, (s, 1, .9)); 
        DR.solid((x, FLOOR - .01, z), (2 * k, .05, .86)); [DR.box((x + a * (q - .5), (FLOOR + TOP) / 2, z + b * (q - .5)), (.30, H, .30), CON2, skip="yY", solid=True, tex=CONC) for a in (-1, 1) for b in (-1, 1)]
    # what hangs on the walls
    cross = lambda x, z, m=.9: any(abs(x - a) < q + m and abs(z - b) < q + m for a, b, q in ROOMS)
    for k, (a, b, w) in enumerate(allt):
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.hypot(*d); d = d / L; s = np.array([-d[1], d[0]]); yaw = np.arctan2(d[0], d[1])
        for i, m in enumerate(np.arange(3.6, L - 1.5, 6.4)):   # lamps, left and right in turn
            for sd in ((-1) ** i, -(-1) ** i):
                p = a + d * m + s * sd * w
                if U.contains(Point(*(p + s * sd * .2))) or cross(*(a + d * m), -.6): continue
                n3 = np.array([-s[0] * sd, 0, -s[1] * sd]); y = -1.02; DR.piece("bulkhead", (p[0], y, p[1]), float(np.arctan2(n3[0], n3[2]))); DLIGHT.append((np.array([p[0], y - .02, p[1]]) + n3 * .24, hexc("#ffdca8"), 7.8, 2.5, None)); break
        for i, m in enumerate(np.arange(8.0, L - 4, 15.5)):   # street gullies: slits of daylight
            p = a + d * m
            if cross(p[0], p[1], .6) or any(np.hypot(p[0] - x, p[1] - z) < 2 for x, z, _ in SHAFTS) or w < 1.2: continue
            DR.face([(p[0] - .42, TOP - .012, p[1] - .22), (p[0] + .42, TOP - .012, p[1] - .22), (p[0] + .42, TOP - .012, p[1] + .22), (p[0] - .42, TOP - .012, p[1] + .22)], "#f2fbff", GLASS); [DR.box((p[0] + x, TOP - .03, p[1]), (.035, .05, .46), "#4a5056") for x in np.linspace(-.40, .40, 9)]; DLIGHT.append((np.array([p[0], TOP - .25, p[1]]), hexc("#d3e8ff"), 5.6, 1.9, np.array([0, -1., 0]))); DR.piece("grate", (p[0], FLOOR + .005, p[1]), yaw + np.pi / 2 if False else yaw, (.96 if w > 1.2 else .7, 1, .8)); DR.solid((p[0], FLOOR - .01, p[1]), (.96, .05, .8), yaw)
        if L < 9: continue
        for sd, kind in ((1, "fat"), (-1, "thin")) if k % 2 == 0 else ((-1, "fat"), (1, "thin")):   # pipes along the walls, stopping before every opening
            run = []; ms = np.arange(.6, L - .6, 1.0)
            ok_ = lambda m: not any(U.contains(Point(*(a + d * (m + e) + s * sd * (w + .15)))) for e in (-.15, .5, 1.15)) and not cross(*(a + d * (m + .5)), .1) and not any(np.hypot(*(a + d * (m + .5) - np.array([x, z]))) < 1.2 for x, z, _ in SHAFTS)
            for m in ms:   # as long as possible in one go, 4 m at most
                if ok_(m) and run and m - run[-1][1] < .01 and run[-1][1] - run[-1][0] < 3.9: run[-1][1] = m + 1.
                elif ok_(m): run.append([m, m + 1.])
            for m, me in run:
                ln = me - m
                for y, nm, rr in ((-1.42, "tube_fat", .10),) if kind == "fat" else ((-1.28, "tube_thin", .045), (-1.44, "tube_thin", .045)): p = a + d * m + s * sd * (w - rr - .05); DR.piece(nm, (p[0], y, p[1]), yaw, (1, 1, ln)); q = a + d * (m + ln / 2) + s * sd * (w - rr - .05); DR.solid((q[0], y, q[1]), (rr * 1.8, rr * 1.8, ln), yaw)
                if True: p = a + d * (m + .06) + s * sd * (w - .06); DR.box((p[0], -1.36, p[1]), (.05, .34, .10), "#5a6168", yaw)
                if kind == "fat" and int(m) % 4 == 1: p = a + d * (m + 1.0) + s * sd * (w - .16); DR.piece("valve", (p[0], -1.42, p[1]), float(np.arctan2(-s[0] * sd, -s[1] * sd)))
        for i, m in enumerate(np.arange(12.5 + 3 * (k % 3), L - 5, 23.)):   # side inlets behind round grates
            sd = 1 if (i + k) % 2 else -1; p = a + d * m + s * sd * w
            if not U.contains(Point(*(p + s * sd * .3))) and not cross(*(a + d * m), .8): DR.piece("grate_round", (p[0], -1.55, p[1]), float(np.arctan2(-s[0] * sd, -s[1] * sd)), (.86, .86, 1))
        for i, m in enumerate(np.arange(5.5 + 2.1 * (k % 4), L - 4, 13.5)):   # graffiti
            sd = -1 if (i + k) % 2 else 1; p = a + d * m + s * sd * (w - .012); n3 = np.array([-s[0] * sd, 0, -s[1] * sd]); c = int((i * 3 + k * 2) % 8); wd = 2.2
            if any(U.contains(Point(*(a + d * (m + e) + s * sd * (w + .2)))) for e in (-1.3, 0, 1.3)) or cross(*(a + d * m), 1.4): continue
            ART.append((c, np.array([p[0], -2.12, p[1]]), np.cross(UP, n3), wd))
    # stencilled signs: where each way leads and where each ladder comes out
    say = lambda t, x, z, nx, nz, size=.24, c="#e8c440": text(DR, t, (x + nx * .012, -1.02 - .10, z + nz * .012), (nz, 0, -nx), size, c, PAINT, .004, font="tall")
    for x, z, nx, nz, t, w in ((-5.45 + 0, 34, 1, 0, "BEACH  >", 0), (-5.45, -20, 1, 0, "<  PARK", 0), (-20, -7.45, 0, 1, "<  HARBOR", 0), (22, -7.45, 0, 1, "MARINA  >", 0), (-70, -7.45, 0, 1, "<  BOB'S BOATS", 0), (62, -7.45, 0, 1, "MARINA  >", 0)): say(t, x, z, nx, nz)
    for x, z, nm in SHAFTS: say(nm.upper(), x, z - (1.05 if (x, z) not in ((-29., 16.), (24.5, 16.)) else 1.25), 0, 1, .15, "#f2f2ec")
    for p in (BEACH_OUT, SEA_OUT, EAST_OUT): DLIGHT.append((np.array([p[0], -1.3, p[1]]), hexc("#e2f0ff"), 12., 2.8, None))
    return unary_union([gut, basin])
