"""Everything that grows in the sea. Painted nearly white: every copy gets its own colour. Foot at y = 0, grows along +Y. Few, big shapes with a dark outline."""
from kit import *
from things import T
def tips(y0, y1, foot=(.40, .33, .42), top=(1., 1., 1.), k=1.1): f, t = np.array(foot), np.array(top); return lambda p, n, c: (f + (t - f) * np.clip((p[1] - y0) / max(y1 - y0, 1e-6), 0, 1) ** k)
def P(o, fn=None, sway=None, glow=0., shine=0., ink=None, col="#ffffff", **k): return paint(o, col, wear=.3, dirt=.3, var=.10, fn=fn, sway=sway, glow=glow, shine=shine, ink=ink, **k)
def ring(r, y, n, x=0., z=0., a0=0., wob=None): return [(math.cos(t) * r * (1 if wob is None else 1 + wob * (i % 2)) + x, y, math.sin(t) * r * (1 if wob is None else 1 + wob * (i % 2)) + z) for i, t in enumerate(a0 + np.arange(n) * 2 * math.pi / n)]
def corals():
    M = Model("coral_branch", ink=.010); g = np.random.default_rng(4); fn = tips(0, .62)
    def br(a, d, r, L, k):
        a, d = np.array(a, float), np.array(d, float) / np.linalg.norm(d); b = a + d * L; end = k == 0
        M.add(P(loft([tuple(a - d * r * .4), tuple(b)] if not end else [tuple(a - d * r * .4), tuple(a + d * L * .75), tuple(b)], [r, r * .84] if not end else [r, r * .92, r * .50], n=5), fn))
        if end: return
        for s in ((-1, 1) if k == 1 else (-1, 0, 1)): t = g.uniform(0, 6.28); q = d + np.array([math.cos(t), .15, math.sin(t)]) * .75 * (1 if s else .5); q[1] = abs(q[1]) + .2; br(b, q, r * .80, L * g.uniform(.72, .95), k - 1)
    for a in (.2, 2.2, 4.3): br((math.cos(a) * .05, -.04, math.sin(a) * .05), (math.cos(a) * .75, 1, math.sin(a) * .75), .062, .20, 1)
    br((0, -.04, 0), (.05, 1, 0), .075, .22, 2); M.finish(ao=.15)
    M = Model("coral_brain", ink=.013); o = ball(None, sub=3)
    for v in o.data.vertices: a = math.atan2(v.co.z, v.co.x); h = v.co.y; k = math.sin(a * 5 + 2.2 * math.sin(h * 4)); v.co *= 1 + .045 * k; v.co.y = max(v.co.y, -.3); v.co = V((v.co.x * .44, v.co.y * .36, v.co.z * .42))
    o.data.update(); M.add(P(o, lambda p, n, c: np.array([1., 1., 1.]) * (.52 + .48 * (math.sin(math.atan2(p[2] / .42, p[0] / .44) * 5 + 2.2 * math.sin(p[1] / .36 * 4)) * .5 + .5)) * (.66 + .34 * np.clip(p[1] / .3, 0, 1)))); M.finish(ao=.12)
    M = Model("sponge_tube", ink=.010); g = np.random.default_rng(25)
    for i, (h, r) in enumerate(((.86, .105), (.60, .092), (.70, .080), (.42, .085), (.30, .070))):
        a, q = i * 2.4 + .4, 0. if i == 0 else .15 + .02 * i; b = np.array([math.cos(a), 0, math.sin(a)]); foot, mid_, top = b * q * .7 - [0, .05, 0], b * q * 1.1 + [0, h * .5, 0], b * q * 1.7 + [0, h, 0]
        M.add(P(loft([tuple(foot), tuple(mid_), tuple(top - [0, .05, 0]), tuple(top)], [r * .72, r * .90, r * 1.02, r * 1.22], n=8, caps=False), tips(0, .8, k=.8)))
        M.add(P(loft([tuple(top), tuple(top + [0, .004, 0]), tuple(top - [0, .16, 0])], [r * 1.22, r * .88, r * .50], n=8, caps=False), lambda p, n, c, h=h: np.array([.95, .9, .9]) * np.clip(1 - (h - p[1]) / .12, .12, 1), ink=0))
    M.finish(ao=.12)
    M = Model("coral_fan", ink=.009); n = 13; sw = lambda p: .035 * max(0., p[1]); vv = []; ws = np.linspace(-1.15, 1.15, n)
    for z in (-1, 1):
        for k, q in enumerate((.10, .45, .80, 1.)): vv += [(math.sin(a) * .62 * q * (1 + .07 * (i % 2) * (q > .5)), .02 + math.cos(a * .82) * .78 * q * (1 + .07 * (i % 2) * (q > .5)), z * .018 * (1.2 - q * .6) + .07 * math.sin(a * 2.2) * q) for i, a in enumerate(ws)]
    ff = []
    for s in (0, 1): b = s * 4 * n; ff += [[b + k * n + i, b + k * n + i + 1, b + (k + 1) * n + i + 1, b + (k + 1) * n + i][::1 if s else -1] for k in range(3) for i in range(n - 1)]
    ff += [[3 * n + i, 3 * n + i + 1, 7 * n + i + 1, 7 * n + i] for i in range(n - 1)] + [[k * n, (k + 1) * n, (k + 5) * n, (k + 4) * n] for k in range(3)] + [[k * n + n - 1, (k + 4) * n + n - 1, (k + 5) * n + n - 1, (k + 1) * n + n - 1] for k in range(3)]
    o = from_arrays(vv, ff); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
    M.add(P(o, lambda p, n_, c: np.array([1., 1., 1.]) * (.42 + .58 * min(1., math.hypot(p[0], p[1]) / .75)) * (.70 + .30 * math.cos(math.atan2(p[0], max(p[1], .02)) * 14.)), sway=sw)); M.add(P(tube((0, -.06, 0), (0, .12, 0), .040, .026, 6), tips(-.05, .4), sway=sw)); M.finish(ao=.08)
    M = Model("coral_shelf", ink=.010)
    for i, (y, r, dx) in enumerate(((-.02, .36, 0.), (.17, .48, .05), (.36, .32, -.05))):
        a_ = np.linspace(-1.5, 1.5, 9); q = lambda k, h, dz=0.: [(math.sin(a) * r * k * (1 + .08 * (j % 2)) + dx, y + h, dz + math.cos(a) * r * k * (1 + .08 * (j % 2))) for j, a in enumerate(a_)] + [(dx, y + h * .4, -.10)]
        M.add(P(rings([q(.55, -.055), q(1., .005), q(1.02, .045), q(.60, .040)], cap_lo=True), lambda p, n, c, r=r, dx=dx: np.array([1., 1., 1.]) * (.46 + .54 * min(1, math.hypot(p[0] - dx, p[2]) / r) ** 1.5) * (1 if n[1] > 0 else .62)))
    M.turn(xf((0, 0, 0), (-math.pi / 2, 0, 0))); M.finish(ao=.15)
    M = Model("coral_table", ink=.012); M.add(P(rings([ring(.20, -.10, 8), ring(.10, .12, 8), ring(.11, .30, 8), ring(.22, .40, 8)]), tips(0, .45))); n = 14
    M.add(P(rings([ring(.18, .34, n), ring(.70, .455, n, wob=.10), ring(.76, .50, n, wob=.10), ring(.66, .535, n, wob=.06), ring(.20, .475, n)], cap_lo=True), lambda p, nn, c: np.array([1., 1., 1.]) * (.50 + .50 * min(1, math.hypot(p[0], p[2]) / .75) ** 1.6) * (1 if nn[1] > 0 else .55)))
    for i in range(9): a, q = i * 2.4, .16 + .13 * math.sqrt(i); M.add(P(rings([ring(.050, .47, 5, math.cos(a) * q, math.sin(a) * q), ring(.030, .60 - .04 * (i % 3), 5, math.cos(a) * q, math.sin(a) * q)]), lambda p, nn, c: np.array([1., 1., 1.])))
    M.finish(ao=.2)
    M = Model("anemone", ink=.007); M.add(P(rings([ring(.17, -.05, 9), ring(.14, .07, 9), ring(.19, .15, 9), ring(.08, .16, 9)]), lambda p, n, c: np.array([.62, .42, .50])))
    for i in range(17):
        a, q = i * 2.4, .16 * math.sqrt((i + .6) / 17.); d = np.array([math.cos(a), 0, math.sin(a)]); L = .30 - .06 * (i % 3); b = d * q + [0, .13, 0]; o_ = .3 + q * 5; sw = lambda p: .16 * max(0, p[1] - .12)
        M.add(P(loft([tuple(b), tuple(b + d * L * .28 * o_ + [0, L * .55, 0]), tuple(b + d * L * .62 * o_ + [0, L * .88, 0])], [.024, .022, .030], n=4), tips(.14, .40, foot=(.55, .48, .52)), sway=sw))
    M.finish(ao=.08)
def plants():
    M = Model("seagrass", ink=.0045); g = np.random.default_rng(41)
    for i in range(8):
        a, q, h = i * 2.4, .13 * math.sqrt(i / 8.), .60 * (1. - .10 * (i % 4)); d, s = V((math.cos(a), 0, math.sin(a))), V((-math.sin(a + .6), 0, math.cos(a + .6))); w = .030; at = lambda t: d * (q + .20 * t * t) + V((0, h * t - .03, 0)); Q = lambda t, k: [tuple(at(t) + s * w * k), tuple(at(t) - s * w * k), tuple(at(t) + d * w * k * .55)]
        M.add(P(rings([Q(0, .9), Q(.35, 1.), Q(.72, .8), [tuple(at(1.))]]), tips(0, .6, foot=(.34, .42, .40), k=.9), sway=lambda p: .26 * max(0, p[1]) ** 1.5))
    M.finish(ao=.05)
    M = Model("kelp", ink=.011); H_ = 13.; cx = lambda y: V((.32 * math.sin(y * .5), y, .32 * math.cos(y * .43) - .32)); sw = lambda p: .055 * max(0, p[1]); M.add(P(loft([tuple(cx(y)) for y in np.linspace(-.3, H_, 11)], [.062] * 9 + [.05, .02], n=5), tips(0, 12, foot=(.46, .46, .34)), sway=sw))
    for i in range(23):
        y = .9 + i * .53; c = cx(y); a = i * 2.2; d = V((math.cos(a), 0, math.sin(a))); L = 1.05 - .25 * (i % 3) * .6; s = V((-d.z, 0, d.x)); at = lambda t: c + d * (.05 + L * .85 * t) + V((0, (.34 * t - .55 * t * t) * L, 0)); pts = [tuple(at(t)) for t in (0, .3, .7, 1.)]
        M.add(P(loft(pts, [(.03, .03), (.17, .022), (.15, .020), (.012, .01)], shape=[(-1, 0), (0, 1), (1, 0), (0, -1)], up=tuple(s + V((0, .5, 0)))), lambda p, n, k, y=y: np.array([.95, 1., .80]) * (.78 + .22 * min(1, y / 11)), sway=lambda p, y=y: .055 * y))
        if i % 3 == 0: M.add(P(ball(xf(tuple(c + d * .10 + V((0, .05, 0))), scale=.075), sub=1), lambda p, n, k: np.array([1., .92, .55]), sway=sw))
    M.finish(ao=.1)
def shells():
    n = 15; ks = 5
    for up in (0, 1):   # giant clam: hinge at z = 0, opens towards +Z
        M = Model("clam_up" if up else "clam_low", ink=.012); s_ = -1 if up else 1; vv = []
        for inner in (0, 1):
            for k in range(ks):
                t = k / (ks - 1.)
                for i in range(n): a = math.pi * i / (n - 1); w = .60 * math.sin(t * math.pi / 2) ** .9 * (1 - .07 * inner); zig = (1 if i % 2 else -1); vv.append((math.cos(a) * w * (1 + .05 * zig * t), -s_ * .30 * math.cos(t * math.pi / 2) ** .8 * (1 - .25 * inner) + .055 * zig * t ** 2, .03 + math.sin(a) ** .8 * w * (1 + .05 * zig * t)))
        ff = []
        for inner in (0, 1): b = inner * ks * n; ff += [[b + k * n + i, b + k * n + i + 1, b + (k + 1) * n + i + 1, b + (k + 1) * n + i][::-1 if bool(inner) ^ bool(up) else 1] for k in range(ks - 1) for i in range(n - 1)]
        q = (ks - 1) * n; ff += [[q + i, q + i + 1, q + ks * n + i + 1, q + ks * n + i][::-1 if up else 1] for i in range(n - 1)]
        inside = lambda p, nn: (nn[1] * s_ > .15); o = from_arrays(vv, ff); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.normal_update(); bm.to_mesh(o.data); bm.free(); probe = sum(p_.normal.y * p_.area for p_ in o.data.polygons if abs(p_.center.x) < .2 and .1 < p_.center.z < .3 and abs(p_.center.y) == max(abs(q_.center.y) for q_ in o.data.polygons if abs(q_.center.x) < .2 and .1 < q_.center.z < .3)); o.data.flip_normals() if probe * -s_ < 0 else None; M.add(paint(o, "#e6d2b8", wear=.3, var=.08, shine=.25, fn=lambda p, nn, c: (hexc("#b58ae8") * (.55 + .7 * np.clip(p[2] / .6, 0, 1))) if inside(p, nn) else hexc("#e8d4bc") * (.7 + .3 * abs(math.cos(math.atan2(p[2], p[0]) * 7)))))
        if not up: M.add(paint(put(wobble(ball(None, 9, 6), .10, 3, 2), xf((0, -.10, .30), (0, 0, 0), (.42, .13, .27))), "#3fb8d8", top="#8ff0ff", low="#5a3ac0", wear=.3, shine=.4, glow=.10))
        M.finish(ao=.15)
    M = Model("starfish", ink=.007); vv = [(0, .06, 0)] + [(math.cos(i * math.pi / 5) * (.21 if i % 2 == 0 else .085), .014 if i % 2 == 0 else .024, math.sin(i * math.pi / 5) * (.21 if i % 2 == 0 else .085)) for i in range(10)] + [(0, -.012, 0)]; M.add(P(from_arrays(vv, [[0, 1 + (i + 1) % 10, 1 + i] for i in range(10)] + [[11, 1 + i, 1 + (i + 1) % 10] for i in range(10)]), lambda p, n, c: np.array([1., 1., 1.]) * (.8 + .2 * (p[1] > .04)))); M.finish(ao=.05)
    M = Model("mound", ink=.010); o = rings([ring(.42, -.05, 10), ring(.34, .05, 10, wob=.08), ring(.17, .13, 10, wob=.10), [(0, .16, 0)]]); M.add(paint(o, "#e6c78a", top="#f4dfae", low="#c9a468", wear=.2, var=.12)); M.finish(ao=.1)
    M = Model("hole", ink=.009); M.add(paint(rings([ring(.46, -.04, 11), ring(.40, .09, 11, wob=.10), ring(.27, .07, 11), ring(.20, -.02, 11), [(0, -.03, 0)]]), "#dcbc80", top="#f0d8a4", low="#c39c60", wear=.2, var=.12, fn=lambda p, n, c: np.asarray(c) * (.45 if math.hypot(p[0], p[2]) < .24 else 1.))); M.finish(ao=.1)
    for k in range(3):   # shipwreck bits: planks in the sand
        M = Model(f"plank_{k}", ink=.009); g = np.random.default_rng(k + 3)
        for i in range(3 - k // 2): M.add(paint(box((g.uniform(.9, 1.7), .055, .20), xf((g.uniform(-.2, .2), .04 + .05 * i, (i - 1) * .24), (g.uniform(-.1, .1), g.uniform(-.5, .5), g.uniform(-.05, .15))), bev=.012), "#8a5c3a", top="#b58352", low="#5a3a26", wear=.4))
        M.finish(ao=.1)
def all_sea(): corals(); plants(); shells()
