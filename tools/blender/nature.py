"""Everything that grows. Painted nearly white: every copy in the sea gets its own colour. Foot at y = 0, grows along +Y. UV.y = how far it moves with the swell."""
from kit import *
T = lambda o, at=(0, 0, 0), rot=(0, 0, 0), s=(1, 1, 1): put(o, xf(at, rot, s))
def tips(y0, y1, foot=(.42, .34, .40), top=(1., 1., 1.), k=1.2):   # darker foot, bright tips
    f, t = np.array(foot), np.array(top); return lambda p, n, c: f + (t - f) * np.clip((p[1] - y0) / (y1 - y0), 0, 1) ** k
def P(o, fn=None, col="#ffffff", sway=None, glow=0., shine=0.): return paint(o, col, wear=0, dirt=.2, var=.08, fn=fn, sway=sway, glow=glow, shine=shine)
def branch(M, g, a, d, r, L, depth, fn, sway=None, spread=.62, n=6):
    a, d = np.array(a, float), np.array(d, float) / np.linalg.norm(d); b = a + d * L; m = (a + b) / 2 + g.normal(0, .07 * L, 3); M.add(P(loft([a, m, b], [r, r * .9, r * .78 if depth else r * .55], n=4, shape=[(math.cos(t), math.sin(t)) for t in np.arange(n) * 6.2832 / n]), fn, sway=sway))
    if depth == 0: M.add(P(T(ball(None, sub=1), b, (0, 0, 0), (r * .62,) * 3), fn, sway=sway)); return
    for i in range(3 if depth > 1 else 2):
        q = d + g.normal(0, spread, 3); q[1] = abs(q[1]) * .8 + .25; branch(M, g, b, q, r * .74, L * g.uniform(.62, .86), depth - 1, fn, sway, spread, n)
def corals():
    M = Model("coral_branch"); g = np.random.default_rng(3); fn = tips(0, .75)
    for a in (0, 1.6, 3.3, 4.7): branch(M, g, (0, -.05, 0), (math.cos(a) * .7, 1, math.sin(a) * .7), .055, .22, 2, fn, n=5)
    M.finish(ao=.15)
    M = Model("coral_finger"); g = np.random.default_rng(5); fn = tips(0, .55, k=1.)
    for i in range(12): a, q = i * 2.4, .24 * math.sqrt(i / 12.); h = .60 - q * .9 + g.uniform(-.06, .08); b = V((math.cos(a) * q * 1.9, h, math.sin(a) * q * 1.9)); M.add(P(wobble(loft([(math.cos(a) * q, -.05, math.sin(a) * q), (math.cos(a) * q * 1.5, h * .5, math.sin(a) * q * 1.5), b, b + V((0, .05, 0))], [.055, .062, .066, .03], n=7), .012, 7, i), fn))
    M.finish(ao=.15)
    M = Model("coral_table"); g = np.random.default_rng(7); n = 26; M.add(P(wobble(loft([(0, -.08, 0), (.02, .16, 0), (0, .34, .02)], [.13, .075, .15], n=9), .02, 5, 1), tips(0, .4)))
    R = []
    for r, y in ((.10, .30), (.34, .36), (.60, .42), (.74, .47), (.72, .50), (.55, .46), (.28, .42), (.05, .40)): R.append([(math.cos(t) * r * (1 + .10 * math.sin(3 * t + 1) + .05 * math.sin(7 * t)), y + .03 * math.sin(2 * t + 1) * r * 2, math.sin(t) * r * (1 + .10 * math.sin(3 * t + 1) + .05 * math.sin(7 * t))) for t in np.arange(n) * 6.2832 / n])
    M.add(P(rings(R, cap_lo=True), lambda p, nn, c: np.array([1., 1., 1.]) * (.42 + .58 * min(1, (p[0] ** 2 + p[2] ** 2) ** .5 / .7) ** .8) * (1 if nn[1] > 0 else .55)))
    for i in range(34): a, q = i * 2.4, .66 * math.sqrt((i + .5) / 34); M.add(P(T(ball(None, sub=1), (math.cos(a) * q, .455 + .02 * math.sin(i), math.sin(a) * q), (0, 0, 0), (.036, .05, .036)), lambda p, nn, c: np.array([1., .98, .94])))
    M.finish(ao=.2)
    M = Model("coral_brain"); o = ball(None, sub=4)
    def groove(p): q = p * 5.2; return math.sin(q[0] * 1.6 + 2.6 * noise.noise(V(q * .55)) * 2 + 1.2 * math.sin(q[2] * 1.3 + 2 * noise.noise(V(q * .5 + 9)))) 
    for v in o.data.vertices: k = groove(np.array(v.co)); v.co *= 1 + .035 * k; v.co.y = max(v.co.y, -.25); v.co = V((v.co.x * .42, v.co.y * .34, v.co.z * .40))
    o.data.update(); M.add(P(o, lambda p, nn, c: np.array([1., 1., 1.]) * (.50 + .50 * np.clip(groove(np.array(p) / [.42, .34, .40]) * .7 + .5, 0, 1)) * (.62 + .38 * np.clip(p[1] / .3, 0, 1)))); M.finish(ao=.1)
    M = Model("coral_fan"); g = np.random.default_rng(12); fn = tips(0, .9, foot=(.45, .30, .42)); sw = lambda p: .05 * max(0, p[1])
    def fan(a, ang, r, L, d):
        b = a + np.array([math.sin(ang), math.cos(ang)]) * L; z = lambda q: .06 * math.sin(q[0] * 4) * 1.; M.add(P(loft([(a[0], a[1], z(a)), ((a + b)[0] / 2, (a + b)[1] / 2 + .01, z((a + b) / 2)), (b[0], b[1], z(b))], [(r, r * .5), (r * .9, r * .45), (r * .75, r * .4)], n=4, shape=[(1, 0), (0, 1), (-1, 0), (0, -1)]), fn, sway=sw))
        if d: [fan(b, ang * .82 + s * g.uniform(.24, .42), r * .74, L * g.uniform(.78, .95), d - 1) for s in ((-1, 1) if d < 4 else (-1, 0, 1))]
    fan(np.array([0., -.05]), 0., .034, .19, 4); M.finish(ao=.1)
    M = Model("coral_plate"); g = np.random.default_rng(15)
    for i, (y, r) in enumerate(((-.05, .36), (.12, .48), (.30, .34), (.42, .22))):
        n = 15; q = [[(math.sin(t) * rr * (1 + .08 * math.sin(4 * t + i)), y + yy + .03 * math.sin(5 * t + i), .02 + math.cos(t) * rr * .95 * (1 + .08 * math.sin(4 * t + i))) for t in np.linspace(-1.65, 1.65, n)] for rr, yy in ((.02, -.05), (r * .7, .0), (r, .055), (r * .97, .075), (r * .6, .04), (.02, .02))]; vv = [p for w in q for p in w]; ff = [[a * n + b, a * n + b + 1, (a + 1) * n + b + 1, (a + 1) * n + b] for a in range(5) for b in range(n - 1)]; o = from_arrays(vv, ff); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free(); M.add(P(o, lambda p, nn, c, r=r: np.array([1., 1., 1.]) * (.40 + .60 * min(1, (p[0] ** 2 + p[2] ** 2) ** .5 / r) ** 1.3)))
    M.turn(xf((0, 0, 0), (-math.pi / 2, 0, 0))); M.finish(ao=.12)
    M = Model("coral_soft"); g = np.random.default_rng(21); sw = lambda p: .13 * max(0, p[1]) ** 1.3
    for i in range(9):
        a, h = i * .74, g.uniform(.42, .72); lean = g.uniform(.10, .30); top = np.array([math.cos(a) * lean, h, math.sin(a) * lean]); path = [np.array([math.cos(a) * .05, -.04, math.sin(a) * .05]) * (1 - t) + top * t + np.array([math.cos(a), 0, math.sin(a)]) * .10 * math.sin(t * 3) for t in np.linspace(0, 1, 5)]; M.add(P(loft(path, [.020, .017, .014, .011, .006], n=4, shape=[(1, 0), (0, 1), (-1, 0), (0, -1)]), tips(0, .7), sway=sw)); vv, ff = [], []
        for t in np.linspace(.18, .98, 13):
            k = t * 4; j = min(3, int(k)); c = path[j] + (path[j + 1] - path[j]) * (k - j); L = .13 * math.sin(min(1, t * 1.25) * 2.4) + .03
            for s in (-1, 1): d = np.array([-math.sin(a) * s, .55, math.cos(a) * s]); d /= np.linalg.norm(d); e = np.array([0, .018, 0]); b = len(vv); vv += [c - e, c + e, c + d * L + np.array([math.cos(a), 0, math.sin(a)]) * .02]; ff.append([b, b + 1, b + 2])
        M.add(P(from_arrays(vv, ff), tips(.05, .7, foot=(.55, .5, .55)), sway=sw))
    M.finish(ao=.08)
    M = Model("sponge_tube"); g = np.random.default_rng(25)
    for i in range(6):
        a, q, h, r = i * 2.4, .05 + .05 * i, g.uniform(.38, .85) * (1 - .06 * i), g.uniform(.065, .095); top = V((math.cos(a) * q * 1.6, h, math.sin(a) * q * 1.6)); path = [(math.cos(a) * q * .7, -.05, math.sin(a) * q * .7), V((math.cos(a) * q, h * .5, math.sin(a) * q)), top]; M.add(P(wobble(loft(path, [r * .7, r * .92, r * 1.12], n=10, caps=False), .010, 8, i), tips(0, .7, k=.8))); M.add(P(wobble(loft([top, top - V((0, .02, 0)), top - V((0, .20, 0))], [r * 1.12, r * .82, r * .5], n=10, caps=False), .004, 8, i), lambda p, n, c, h=h: np.array([.9, .85, .85]) * np.clip(1 - (h - p[1]) / .10, .10, 1)))
    M.finish(ao=.12)
    M = Model("anemone"); M.add(P(wobble(rings([[(math.cos(t) * r, y, math.sin(t) * r) for t in np.arange(12) * 6.2832 / 12] for r, y in ((.15, -.04), (.13, .08), (.17, .16), (.10, .17))]), .01, 6), tips(-.02, .2, foot=(.5, .28, .36), top=(.85, .6, .7)))); g = np.random.default_rng(31)
    for i in range(38): a, q = i * 2.4, .15 * math.sqrt((i + 1) / 38.); d = np.array([math.cos(a), 0, math.sin(a)]); L = g.uniform(.20, .30); b = d * q + [0, .14, 0]; o_ = .35 + q * 5; M.add(P(loft([b, b + d * L * .25 * o_ + [0, L * .5, 0], b + d * L * .6 * o_ + [0, L * .85, 0]], [.017, .015, .017], n=4, shape=[(math.cos(t), math.sin(t)) for t in np.arange(4) * 1.5708]), tips(.14, .40, foot=(.55, .5, .5)), sway=lambda p: .16 * max(0, p[1] - .12)))
    M.finish(ao=.06)
def plants():
    for name, num, H_, wide, sw in (("grass", 15, .62, .024, .30),):
        M = Model(name); g = np.random.default_rng(41)
        for i in range(num):
            a, q, h = i * 2.4, .16 * math.sqrt(i / num), H_ * g.uniform(.6, 1.1); d, s = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a + 1), 0, math.cos(a + 1)]); vv = []
            for t in np.linspace(0, 1, 5): c = d * (q + .16 * t * t) + np.array([0, h * t - .03, 0]); w = wide * (1 - t ** 2 * .9); vv += [c - s * w, c + s * w]
            M.add(P(from_arrays(vv, [[2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2] for k in range(4)]), tips(0, .6, foot=(.30, .36, .34), k=.9), sway=lambda p: .30 * max(0, p[1]) ** 1.5))
        M.finish(ao=.03)
    M = Model("kelp"); g = np.random.default_rng(43); H_ = 13.5; cx = lambda y: np.array([.28 * math.sin(y * .55), y, .28 * math.cos(y * .47) - .28]); sw = lambda p: .06 * max(0, p[1]); M.add(P(loft([cx(y) for y in np.linspace(-.2, H_, 15)], [.032] * 14 + [.012], n=4, shape=[(1, 0), (0, 1), (-1, 0), (0, -1)]), tips(0, 12, foot=(.42, .40, .30)), sway=sw))
    for i in range(34):
        y = .7 + i * .38; c = cx(y); a = i * 2.2; d, up = np.array([math.cos(a), 0, math.sin(a)]), np.array([0, 1., 0]); L = g.uniform(.65, 1.05); s = np.cross(d, up); vv = []; M.add(P(T(ball(None, sub=1), c + d * .07, (0, 0, 0), (.035, .055, .035)), lambda p, n, k: np.array([1., .95, .6]), sway=sw))
        for t in np.linspace(0, 1, 5): p = c + d * (.09 + L * t * .85) + up * (.25 * t - .42 * t * t) * L; w = .095 * math.sin(min(1, .14 + t * .95) * math.pi) ** .7 + .004; tw = up * math.sin(t * 7 + i) * .3; q = s + tw; q /= np.linalg.norm(q); vv += [p - q * w, p + q * w]
        M.add(P(from_arrays(vv, [[2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2] for k in range(4)]), lambda p, n, k, y=y: np.array([.72, .74, .62]) + np.array([.28, .26, .2]) * min(1, y / 11), sway=lambda p, y=y: .06 * y))
    M.finish(ao=.05)
    M = Model("glowcap"); g = np.random.default_rng(51)
    for i, (x, z, h, r) in enumerate(((0, 0, .62, .23), (.24, .10, .38, .15), (-.18, .17, .30, .12), (.04, -.23, .24, .10))):
        M.add(P(loft([(x, -.04, z), (x + .02, h * .5, z), (x, h, z)], [.045 * r / .2, .03 * r / .2, .035 * r / .2], n=7), tips(0, h, foot=(.18, .20, .30), top=(.75, .85, .9)), sway=lambda p: .05 * p[1])); n = 16
        R = [[(x + math.cos(t) * q * r, h + y * r, z + math.sin(t) * q * r) for t in np.arange(n) * 6.2832 / n] for q, y in ((.10, -.02), (.55, .02), (.98, -.10), (1.0, .02), (.80, .34), (.45, .58), (.06, .66))]
        def cap_(p, nn, c, x=x, z=z, h=h, r=r): q = math.hypot(p[0] - x, p[2] - z) / r; under = nn[1] < -.1; dots = max(0, noise.noise(V(np.array(p) * 26 + 3)) - .12) * 3; return (np.array([.85, .95, 1.]) * (.9 if under else .42 + .5 * q), (.55 if under else .10 + .30 * q ** 3 + .5 * min(1, dots)))
        M.add(P(rings(R, cap_lo=True), cap_, sway=lambda p: .05 * p[1]))
    M.finish(ao=.1)
    M = Model("glowvine"); g = np.random.default_rng(55)
    for i in range(7):
        a, q, L = i * 2.4, .05 + .035 * i, g.uniform(.45, 1.25); pts = [(math.cos(a) * q + .05 * math.sin(t * 6 + i), t * L - .03, math.sin(a) * q + .05 * math.cos(t * 5 + i)) for t in np.linspace(0, 1, 6)]; sw = lambda p: .10 * max(0, p[1]); M.add(P(loft(pts, [.010] * 5 + [.004], n=4, shape=[(1, 0), (0, 1), (-1, 0), (0, -1)]), lambda p, n, c: (np.array([.45, .6, .6]), .12), sway=sw))
        for t in np.linspace(.25, 1, 5): p = V(pts[int(round(t * 5))]); s = .016 + .020 * t; M.add(P(T(ball(None, sub=1), p, (0, 0, 0), (s, s * 1.3, s)), lambda p, n, c: (np.array([.9, 1., 1.]), .8), sway=sw))
    M.finish(ao=.04)
def shells():
    n = 24
    for up in (0, 1):   # giant clam: hinge at z = 0, opens towards +Z
        M = Model("clam_up" if up else "clam_low"); vv = []; ks = 9; s_ = -1 if up else 1
        for k in range(ks):
            t = k / (ks - 1.)
            for i in range(n + 1): a = math.pi * i / n; w = .62 * math.sin(t * math.pi / 2) ** .9; rib = 1 + .06 * math.cos(a * 14) * t; wav = .07 * math.cos(a * 7) * t ** 3; vv.append((math.cos(a) * w * rib, -s_ * (.30 * math.cos(t * math.pi / 2) ** .8 - wav * s_), .03 + math.sin(a) ** .75 * w * rib * 1.02))
        ff = [[k * (n + 1) + i, k * (n + 1) + i + 1, (k + 1) * (n + 1) + i + 1, (k + 1) * (n + 1) + i] for k in range(ks - 1) for i in range(n)]
        for inner in (0, 1):
            o = from_arrays([(x * (1 - .06 * inner), y * (1 - .20 * inner), .03 + (z - .03) * (1 - .06 * inner)) for x, y, z in vv], [q[::-1] if bool(inner) ^ bool(up) else q for q in ff]); M.add(paint(o, "#c9a4e8" if inner else "#e9d3b4", wear=0, var=.1, shine=.35 if inner else .05, fn=(lambda p, nn, c: np.array([.62, .30, .85]) * (.6 + .9 * np.clip(p[2] / .6, 0, 1))) if inner else (lambda p, nn, c: np.array([.86, .74, .56]) * (.65 + .35 * abs(math.cos(math.atan2(p[2], p[0]) * 7))))))
        if not up: M.add(paint(T(wobble(ball(None, 14, 9), .10, 3, 2), (0, -.10, .32), (0, 0, 0), (.44, .13, .28)), "#7a3fd0", top="#38d6e8", wear=0, shine=.25, glow=.10, fn=lambda p, nn, c: (np.array([.30, .22, .85]) + np.array([.0, .6, .35]) * max(0, noise.noise(V(np.array(p) * 14))) * 2, .12)))
        M.finish(ao=.15)
    M = Model("starfish"); vv = [(0, .05, 0)]; g = np.random.default_rng(3)
    for i in range(10): a = i * math.pi / 5; r = .22 if i % 2 == 0 else .075; vv.append((math.cos(a) * r, .012 if i % 2 == 0 else .02, math.sin(a) * r))
    M.add(P(wobble(mod(from_arrays(vv + [(0, -.01, 0)], [[0, 1 + (i + 1) % 10, 1 + i] for i in range(10)] + [[11, 1 + i, 1 + (i + 1) % 10] for i in range(10)]), "SUBSURF", levels=2, render_levels=2), .004, 9), lambda p, n, c: np.array([1., 1., 1.]) * (.7 + .5 * max(0, noise.noise(V(np.array(p) * 40)))))); M.finish(ao=.05)
def volcanic():   # sharp faceted shards that lean out of the ground, hot at the foot
    flat = lambda p, n: n
    for k in range(3):
        M = Model(f"magma_{k}"); g = np.random.default_rng(60 + k)
        for i in range((4, 6, 3)[k]):
            a = i * 2.4 + k; q = .0 if i == 0 else g.uniform(.26, .50); h = (1.0 if i == 0 else g.uniform(.35, .72)) * (1.15, .85, .7)[k]; r = (.30, .24, .42)[k] * (1. if i == 0 else g.uniform(.55, .8)); lean = np.array([math.cos(a), 0, math.sin(a)]) * (g.uniform(.10, .28) if i else .06); n = int(g.integers(5, 7)); t = np.arange(n) * 6.2832 / n + g.uniform(-.25, .25, n); foot = np.array([math.cos(a) * q, -.15, math.sin(a) * q]); pts = []
            for y, w in ((0, 1.), (.38, .92), (.74, .58)): pts += [foot + lean * y + [math.cos(b) * r * w * g.uniform(.82, 1.12), h * y * g.uniform(.86, 1.12), math.sin(b) * r * w * g.uniform(.82, 1.12)] for b in t]
            pts += [foot + lean + [r * g.uniform(-.2, .2), h, r * g.uniform(-.2, .2)], foot + lean + [r * g.uniform(-.25, .25), h * .93, r * g.uniform(-.25, .25)]]
            def col(p, n, c): e = np.clip(1 - (p[1] + .02) / .26, 0, 1); return np.array([.185, .125, .20]) * (.72 + .42 * max(0, n[1])) + np.array([.75, .10, .01]) * e ** 2, .42 * e ** 2
            M.add(paint(hull(pts), "#40304a", wear=0, dirt=0, var=.02, fn=col, nf=flat))
        M.finish(ao=.25, ao_k=.4)
def all_nature(): corals(); plants(); shells(); volcanic()
