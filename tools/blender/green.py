"""Palms and shrubs with real leaves. The trunks' height and lean are also in tools/city/geo.py (PALMS), so what you see is what you climb."""
from street import *
PALMS = ((5.2, 1.75), (3.9, .95), (6.5, 1.35))      # three palms: middle, small, tall
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
class Leaves:   # many small blades in one mesh
    def __init__(s): s.v, s.f, s.c = [], [], []
    def add(s, pts, faces, col): b = len(s.v); s.v += [np.asarray(p, float) for p in pts]; s.f += [[i + b for i in q] for q in faces]; s.c += [np.asarray(hexc(col), float)] * len(pts)
    def blade(s, root, d, side, L, w, col, bend=0., tip=None, both=False):   # a pointed leaf: root, widest place, tip
        root, d, side = np.asarray(root, float), unit(np.asarray(d, float)), unit(np.asarray(side, float)); n = np.cross(side, d); m = root + d * L * .42 + n * bend * .25 * L; q = [root, m - side * w / 2, m + side * w / 2, root + d * L + n * bend * L]; s.add(q, [[0, 1, 3], [0, 3, 2]] + ([[0, 3, 1], [0, 2, 3]] if both else []), col)
        if tip is not None: s.c[-1] = np.asarray(hexc(tip), float)
    def done(s, M, nf=None, sway=None, shine=.12, var=.22):
        o = from_arrays(s.v, s.f); C_ = np.array(s.c); V_ = np.array(s.v); look = {tuple(np.round(p, 4)): c for p, c in zip(V_, C_)}; fn = lambda p, n, c: look.get(tuple(np.round(p, 4)), C_[0]); M.add(paint(o, "#5f8436", shine=shine, wear=0, dirt=0, var=var, fn=fn, nf=nf, sway=sway)); return o
def bigleaf(M, top, a, up0, L, W, far=False, roll=0., col="#2c8a44", tipc="#3fa653", under="#2b7f49", sway=None):
    """One big thick palm leaf: it rises, bends over and hangs down. Folded along the middle, with two soft cuts on each side."""
    d = np.array([math.cos(a), 0, math.sin(a)]); n = 4 if far else 20; ts = np.linspace(0, 1, n + 1); p = np.array(top, float); th = lambda t: up0 - (up0 + 1.22) * t ** .95; P, F_ = [p.copy()], []
    for t0, t1 in zip(ts, ts[1:]): m = th((t0 + t1) / 2); p = p + (d * math.cos(m) + np.array([0, 1., 0]) * math.sin(m)) * L / n; P.append(p.copy())
    s0 = np.array([-math.sin(a), 0, math.cos(a)]); V_, Q = [], []; cut = lambda t, sg: sum(.34 * max(0., 1 - abs((t - c) / (.050 if t > c else .125))) ** 1.1 for c in ((.44, .70) if sg > 0 else (.52, .78))) if not far else 0.
    for t, q in zip(ts, P):
        m = th(t); f = d * math.cos(m) + np.array([0, 1., 0]) * math.sin(m); u = np.array([0, 1., 0]) * math.cos(m) - d * math.sin(m); s_ = s0 * math.cos(roll) + u * math.sin(roll); u = np.cross(f, s_) if np.cross(f, s_) @ u > 0 else np.cross(s_, f); w = W * (.20 + .80 * math.sin(math.pi * min(1., .06 + t * .98)) ** .62) * (1 - t ** 7 * .96); th_ = .060 * (1 - .75 * t); e = .016
        for sg in (-1, 1):
            wc = w * (1 - cut(t, sg)); ed = q + s_ * sg * wc * .90 - u * wc * .52; V_ += [ed + u * e, ed - u * e]
        V_ += [q + u * th_ * .5, q - u * th_]      # per ring: left top, left bottom, right top, right bottom, ridge, belly
    for i in range(n):
        b, c = i * 6, i * 6 + 6; Q += [[b + 0, c + 0, c + 4, b + 4], [b + 4, c + 4, c + 2, b + 2], [b + 1, b + 5, c + 5, c + 1], [b + 5, b + 3, c + 3, c + 5], [b + 0, b + 1, c + 1, c + 0], [b + 2, c + 2, c + 3, b + 3]]
    e = n * 6; Q += [[e + 0, e + 1, e + 5, e + 4], [e + 4, e + 5, e + 3, e + 2]]; o = from_arrays(V_, Q); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
    def look(p, n_, c): t = min(1., np.linalg.norm(np.asarray(p) - np.array(top)) / (L * .80)); k = max(0., n_[1]); return hexc(under) * (1 - min(1., k * 1.6 + .15)) + (hexc(col) * (1 - t * .7) + hexc(tipc) * t * .7) * min(1., k * 1.6 + .15)
    M.add(paint(o, col, wear=0, var=0, dirt=0, shine=.10, fn=look, sway=sway))
def trunk(M, k, h, lean, col, dark_, far):
    tr = lambda t: (lean * t ** 1.7, h * t, 0.); n = 5 if far else 12; ts = np.linspace(0, 1, n); g = np.random.default_rng(k); r = {0: lambda t: .150 - .045 * t + .09 * max(0, 1 - t * 6) ** 2, 1: lambda t: .165 - .030 * t + .06 * max(0, 1 - t * 6), 2: lambda t: .140 + .050 * math.sin(min(1, t * 1.5) * math.pi) - .03 * t + .06 * max(0, 1 - t * 9)}[k]; ns = 5 if far else 12; sh = [(math.cos(q), math.sin(q)) for q in np.arange(ns) * 2 * math.pi / ns]
    M.add(paint(loft([tr(t) for t in ts], [r(t) for t in ts], shape=sh, caps=False, up=(0, 0, 1)), col, low=dark_, wear=0, var=0, sway=lambda p: .05 * max(0., p[1] / h) ** 2))
    if not far:   # a few fat rings
        for t in np.linspace(.10, .92, 7 if k != 2 else 3): c, c2 = np.array(tr(t)), np.array(tr(t + .012)); M.add(paint(loft([tuple(c - (c2 - c) * 2), tuple(c), tuple(c2), tuple(c2 + (c2 - c) * 1)], [r(t) * .98, r(t) * 1.10, r(t) * 1.10, r(t) * .98], shape=sh, caps=False, up=(0, 0, 1)), mix(col, dark_, .5), wear=0, var=0, sway=lambda p: .05 * max(0., p[1] / h) ** 2))
    return np.array(tr(1.))
def palms():
    for k, (h, lean) in enumerate(PALMS):
        for far in (False, True):
            g = np.random.default_rng(k + 3); M = Model(f"palm{'_far' if far else ''}_{k}"); top = trunk(M, k, h, lean, ("#a8734a", "#96623f", "#b07d54")[k], ("#7c5030", "#6f472c", "#84573a")[k], far); sw = lambda p, top=top: .05 + .12 * float(np.linalg.norm(np.array(p) - top)) / 2.; L, W = ((2.15, .40), (1.80, .38), (2.0, .38))[k]
            for i in range(8): hi = i % 2; bigleaf(M, top + np.array([0, .02, 0]), i * math.pi / 4 + g.uniform(-.10, .10) + k * .3, (.62, 1.12)[hi] + g.uniform(-.06, .06), L * (1.04, .90)[hi] * g.uniform(.95, 1.05), W * (1., .94)[hi], far, g.uniform(-.12, .12), sway=sw)
            M.add(paint(T(ball(None, 6 if far else 12, 4 if far else 8), top + np.array([0, .02, 0]), scale=(.17, .15, .17)), "#2c8a44", top="#3fa653", low="#7c5030", wear=0, var=0, dirt=0, sway=lambda p: .05))
            if not far and k < 2: [M.add(paint(T(ball(None, 10, 7), top + np.array([math.cos(q) * .18, -.13, math.sin(q) * .18]), scale=.115), "#8a5630", top="#a8703f", wear=0, var=0, dirt=0, sway=lambda p: .05)) for q in (.4, 2.5, 4.6)]
            M.finish(ao=.03)
# ---------- bushes and flowers ----------
def field(balls, k): return lambda P: __import__("functools").reduce(lambda a, b: smin(a, b, k), [ell(P, c, r) for c, r in balls])
def slope(fn, p, e=.012): p = np.asarray(p, float); q = np.array([fn(p + d * e) - fn(p - d * e) for d in np.eye(3)]); return unit(q)
def sway_(y0, h, k): return lambda p: k * max(0., (p[1] - y0) / h)
def on_skin(fn, c, d, far):   # walk from outside towards the middle until the surface
    p = np.asarray(c, float) + d * far
    for _ in range(60):
        q = float(fn(p)); p = p - d * max(q, .004) * .8
        if q < .006: break
    return p
def blooms(M, fn, c, half, n, size, cols, g, sway=None, low=-.1):
    """Fat five-leaved flowers on a bush."""
    v, f, cc, nn = [], [], [], []
    for i, d in enumerate(fib(n)):
        if d[1] < low: continue
        d = unit(d + g.normal(0, .15, 3)); p = on_skin(fn, c, d, float(max(half)) * 1.6); up = slope(fn, p); a = unit(np.cross(up, g.normal(0, 1, 3))); b_ = np.cross(up, a); r = size * g.uniform(.85, 1.15) / 2; col = hexc(cols[i % len(cols)]); q = lambda t, k, h: p + (a * math.cos(t) + b_ * math.sin(t)) * r * k + up * (h + .006 + .10 * r * k)
        for j_ in range(5): t = j_ * 2 * math.pi / 5; b = len(v); v += [q(t, .10, .016), q(t - .42, .72, .030), q(t - .16, 1.0, .036), q(t + .16, 1.0, .036), q(t + .42, .72, .030)]; f += [[b, b + 1, b + 2], [b, b + 2, b + 3], [b, b + 3, b + 4]]; cc += [col * .82] + [col] * 4; nn += [up] * 5
        b = len(v); v += [p + up * (.045 + r * .10)] + [q(t, .30, .034) for t in np.arange(6) * math.pi / 3]; f += [[b, b + 1 + k, b + 1 + (k + 1) % 6] for k in range(6)]; cc += [hexc("#ffd23c")] * 7; nn += [up] * 7
    look = {tuple(np.round(a, 4)): (k, m) for a, k, m in zip(v, cc, nn)}; near = lambda p: look.get(tuple(np.round(p, 4)), (cc[0], nn[0])); M.add(plain(paint(from_arrays(v + v, f + [[i + len(v) for i in q[::-1]] for q in f]), cols[0], wear=0, var=0, dirt=0, fn=lambda p, n, c_: near(p)[0], nf=lambda p, n: near(p)[1], sway=sway)))
def balls_(M, balls, seg, rings_, col, top, low, nf, sway, cut=.02):
    """Smooth round green shapes, a bit darker at the bottom, without the parts that are hidden inside each other."""
    f_ = lambda P, k: np.min([ell(P, c, r) for i, (c, r, _) in enumerate(balls) if i != k], 0) if len(balls) > 1 else np.full(np.shape(P)[:-1], 9.)
    y0 = min(c[1] - r[1] for c, r, _ in balls); y1 = max(c[1] + r[1] for c, r, _ in balls)
    for k, (c, r, tone) in enumerate(balls):
        o = T(ball(None, seg, rings_), tuple(c), scale=tuple(r)); bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); inside = f_(np.array([v.co for v in bm.verts]), k) < -cut; dead = [f for f in bm.faces if all(inside[v.index] for v in f.verts)]; bmesh.ops.delete(bm, geom=dead, context="FACES"); bm.to_mesh(o.data); bm.free()
        def look(p, n, c_, tone=tone): t = (p[1] - y0) / (y1 - y0); q = hexc(low) * (1 - t * 2) + hexc(col) * t * 2 if t < .5 else hexc(col) * (2 - 2 * t) + hexc(top) * (2 * t - 1); return np.clip(q * tone, 0, 1)
        M.add(plain(paint(o, col, wear=0, var=0, dirt=0, fn=look, nf=(lambda p, n, c=np.array(c), r=np.array(r): unit(nf(p) * .40 + unit((np.asarray(p) - c) / (r * r)) * .60)), sway=sway)))
FIELD = dict(broad=(0, 0), small=(1, 0), grass=(0, 1), flowers=(1, 1)); PLAIN = (.010, .990)      # where things are on tools/leaves.py's picture
class Cards:   # pictures of twigs, standing in all directions
    def __init__(s): s.v, s.f, s.t, s.c = [], [], [], []
    def add(s, p, u, v, size, field, col): b = len(s.v); h = size / 2; s.v += [p - u * h - v * h, p + u * h - v * h, p + u * h + v * h, p - u * h + v * h]; s.f.append([b, b + 1, b + 2, b + 3]); x, y = FIELD[field]; e = .008; s.t += [((x + a) * .5 + e * (1 - 2 * a), (y + 1 - b_) * .5 - e * (1 - 2 * b_)) for a, b_ in ((0, 0), (1, 0), (1, 1), (0, 1))]; s.c += [np.clip(np.asarray(col, float) * .5, 0, 1)] * 4
    def done(s, M, nf, sway=None):
        o = from_arrays(s.v, s.f); look = dict(zip([tuple(np.round(p, 4)) for p in s.v], s.c)); M.add(paint(o, "#808080", shine=.10, wear=0, dirt=0, var=0, fn=lambda p, n, c: look.get(tuple(np.round(p, 4)), s.c[0]), nf=nf, sway=sway)); TX[o.name] = s.t; return o
def clump(K, c, r, n, size, field, g, tone=1., flat=.75):   # a ball of twigs around c
    for d in fib(n):
        d = unit(d + g.normal(0, .25, 3)); p = np.asarray(c) + d * np.array([r, r * flat, r]) * g.uniform(.55, .95); u = unit(np.cross(d + g.normal(0, .45, 3), g.normal(0, 1, 3))); K.add(p, u, unit(np.cross(d + g.normal(0, .35, 3), u)), size * g.uniform(.82, 1.18), field, np.array([1., 1., .94]) * tone * (.62 + .42 * (d[1] * .5 + .5)) * g.uniform(.88, 1.12))
def plain(o): TX[o.name] = [PLAIN] * len(o.data.vertices); return o
LEAF3 = ("#48a83e", "#5cba48", "#2e7f36"); MARK = ("#6acb48", "#a8ec68")
def leafy_(M, balls, nf, sway, g, n, size, field_="small", tone=1.06):   # bunches of leaves all around, like on the trees
    K = Cards(); [clump(K, c, max(r) * 1.12, n, size, field_, g, tone * k, .86) for c, r, k in balls]; K.done(M, lambda p, n_: nf(p), sway)
def shrubs():
    g = np.random.default_rng(5); w = sway_(0, 1, .02); up = lambda c: (lambda p: unit(unit(np.asarray(p) - np.array(c)) + np.array([0, .35, 0])))
    for k in (0, 2):
        M = Model(f"bush_{k}"); B_ = [((0, .27, 0), (.26, .25, .25), 1.02), ((.21, .19, .07), (.19, .18, .18), .96), ((-.20, .20, -.05), (.19, .18, .18), 1.0), ((.02, .17, -.20), (.18, .16, .17), .94), ((-.03, .17, .20), (.19, .16, .17), .98)]; nf = up((0, .10, 0)); balls_(M, B_, 10, 7, *LEAF3, nf, w); leafy_(M, B_, nf, w, g, 7, .34)
        if k == 2: fn = field([(c, tuple(np.array(r) * 1.10)) for c, r, _ in B_], .05); blooms(M, fn, np.array([0, .24, 0]), np.array([.45, .35, .45]), 16, .18, ("#ff5fa2", "#ff8fc4", "#ffffff"), g, w)
        M.finish(ao=.02)
    M = Model("bush_1"); L_ = Leaves()   # a full tuft of broad blades
    for i in range(20):
        a = i * 2.399; q = i / 20.; d = np.array([math.cos(a), 0, math.sin(a)]); s_ = np.array([-math.sin(a), 0, math.cos(a)]); lean = .05 + .40 * q; H = .60 - .26 * q; P = [d * (lean * t ** 1.8 + .02 + .05 * q) + np.array([0, H * t, 0]) for t in (0, .4, .75, 1.)]; wd = (.042, .058, .046, .012); col = mix("#3fae3c", "#8fe052", q)
        for (p, w0), (q_, w1) in zip(zip(P, wd), list(zip(P, wd))[1:]): L_.add([p - s_ * w0, p + s_ * w0, q_ + s_ * w1, q_ - s_ * w1], [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]], col)
    L_.done(M, lambda p, n: unit(np.array([p[0] * .8, .8, p[2] * .8])), lambda p: .05 * p[1], .05, 0.); M.finish(ao=.02)
    M = Model("hedge"); wh = sway_(0, 1, .012); B_ = [((x, y, z), (.21, .23, .18), k_) for x, y, z, k_ in ((-.40, .30, .0, 1.), (-.14, .33, .02, .97), (.13, .31, -.02, 1.02), (.39, .32, .01, .98), (-.28, .17, .04, .95), (.0, .17, -.03, .95), (.27, .17, .03, .95))]; nf = lambda p: unit(np.array([0, .5 + p[1] * .5, p[2] * 5])); balls_(M, B_, 10, 7, *LEAF3, nf, wh); leafy_(M, B_, nf, wh, g, 6, .34); M.finish(ao=.02)
    pot = lambda M, r, h, col: M.add(plain(paint(rings([R(r * .72, 0, 8), R(r * .94, h * .80, 8), R(r, h * .82, 8), R(r, h, 8), R(r * .84, h, 8), R(r * .80, h * .84, 8)], cap_lo=True), col, wear=0, var=0, dirt=0, shine=.1)))
    M = Model("planter"); pot(M, .36, .42, "#fff0dc"); wp_ = sway_(.3, 1, .02); B_ = [((0, .57, 0), (.29, .23, .29), 1.02), ((.17, .52, .10), (.18, .17, .18), .96), ((-.17, .54, -.08), (.19, .18, .18), .98)]; nf = up((0, .35, 0)); balls_(M, B_, 10, 7, *LEAF3, nf, wp_); leafy_(M, B_, nf, wp_, g, 8, .34); fn = field([(c, tuple(np.array(r) * 1.10)) for c, r, _ in B_], .05); blooms(M, fn, np.array([0, .56, 0]), np.array([.40, .32, .40]), 14, .19, ("#ff5a43", "#ffb02e", "#ff7fb4"), g, wp_, .05); M.finish(ao=.03)
    M = Model("flowers"); pot(M, .14, .22, "#ff7a50"); B_ = [((0, .31, 0), (.15, .13, .15), 1.), ((.07, .28, .05), (.10, .09, .10), .95)]; nf = up((0, .2, 0)); balls_(M, B_, 9, 6, *LEAF3, nf, wp_); leafy_(M, B_, nf, wp_, g, 6, .22); fn = field([(c, tuple(np.array(r) * 1.12)) for c, r, _ in B_], .04); blooms(M, fn, np.array([0, .30, 0]), np.array([.18, .16, .18]), 11, .14, ("#ffffff", "#ff6aa8", "#ffc93c"), g, wp_, 0.); M.finish(ao=.03)
def tree(name, h, spread, tall, field, tone, seed, far=False, split=.38):
    """THE tree: the owner picked this one from a photo. Don't change it."""
    g = np.random.default_rng(seed); M = Model(name); f0 = h * split; bark = "#a8754c"; fn = None; ns = 4 if far else 7; sh = [(math.cos(q), math.sin(q)) for q in np.arange(ns) * 2 * math.pi / ns]; branch = lambda P, rad: M.add(plain(paint(loft([tuple(p) for p in P], rad, shape=sh, caps=False, up=(0, 0, 1)), bark, wear=0, var=.1, fn=fn)))
    branch([(0, 0, 0), (.02, .12, 0), (.03, f0 * .5, .02), (.0, f0, .0)], [.26, .18, .155, .150]); m = 3 if far else 6
    for i in range(m): a = i * 2 * math.pi / m + g.uniform(-.3, .3); r = spread * g.uniform(.50, .72); e = np.array([math.cos(a) * r, h * g.uniform(.66, .84), math.sin(a) * r]); mid = np.array([e[0] * .42, f0 + (e[1] - f0) * .62, e[2] * .42]); branch([(0, f0 - .05, 0), mid, e], [.115, .080, .035])
    c0 = np.array([0, h * .74, 0]); K = Cards(); balls = []
    for i, d in enumerate(fib(6 if far else 11)):
        if d[1] < -.60: continue
        c = c0 + d * np.array([spread, tall, spread]) * g.uniform(.52, .66); q = spread * g.uniform(.44, .54); k_ = tone * (.78 + .30 * (d[1] * .5 + .5)); balls.append((c, q, k_)); clump(K, c, q * 1.06, 2 if far else 13, 1.3 if far else .66, field, g, k_, .78)
    nf = lambda p, n_: unit(unit((np.array(p) - c0) / np.array([spread, tall, spread])) * .85 + np.array([0, .30, 0])); K.done(M, nf, lambda p: .035 * max(0., (p[1] - f0) / h)); [M.add(plain(paint(T(ball(None, sub=1 if far else 2), tuple(c), scale=(q, q * .74, q)), np.clip(hexc('#4aa83c') * k_, 0, 1), top=np.clip(hexc('#5cba46') * k_, 0, 1), wear=0, var=0, dirt=0, nf=nf, sway=lambda p: .035 * max(0., (p[1] - f0) / h)))) for c, q, k_ in balls]; M.finish(ao=.02)
def trees():
    for k, (h, sp, tl, field, tone) in enumerate(((4.7, 1.80, 1.20, "broad", .98), (3.7, 1.50, 1.00, "small", 1.04))): [tree(f"tree{'_far' if far else ''}_{k}", h, sp, tl, field, tone, 11 + k, far) for far in (False, True)]
def pole():   # a wooden power pole with a crossbar, insulators and a transformer
    M = Model("powerpole"); wood = "#a57a54"; fn = None; M.add(paint(tube((0, 0, 0), (0, 6.2, 0), .105, .075, 10), wood, wear=0, fn=fn)); M.add(paint(T(box((1.70, .10, .085), bev=.01), (0, 5.75, .09)), wood, wear=0, fn=fn)); [M.add(C(tube((x, 5.80, .09), (x, 5.93, .09), .030, .022, 8), "#6f7d86", shine=.6)) for x in (-.76, -.38, .38, .76)]; M.add(C(tube((.0, 4.62, .20), (.0, 5.18, .20), .135, .135, 14, bev=.02), "#8d9498", shine=.4)); [M.add(C(T(box((.05, .03, .14)), (0, y, .10)), METAL)) for y in (4.74, 5.06)]; [M.add(C(tube((s * .06, .5 + .32 * i, 0), (s * .19, .5 + .32 * i, 0), .011, .011, 6), "#7a8288", shine=.5)) for i, s in ((i, (-1, 1)[i % 2]) for i in range(16))]; M.finish(ao=.06)
def all_green(): palms(); shrubs(); trees(); pole()
