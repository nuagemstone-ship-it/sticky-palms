"""Everything that grows in the sea. Painted nearly white: every copy gets its own colour. Foot at y = 0, grows along +Y. Few, big shapes with a dark outline."""
from kit import *
from things import T
def tips(y0, y1, foot=(.40, .33, .42), top=(1., 1., 1.), k=1.1): f, t = np.array(foot), np.array(top); return lambda p, n, c: (f + (t - f) * np.clip((p[1] - y0) / max(y1 - y0, 1e-6), 0, 1) ** k)
def P(o, fn=None, sway=None, glow=0., shine=0., ink=None, col="#ffffff", **k): return paint(o, col, wear=.3, dirt=.3, var=.10, fn=fn, sway=sway, glow=glow, shine=shine, ink=ink, **k)
def ring(r, y, n, x=0., z=0., a0=0., wob=None): return [(math.cos(t) * r * (1 if wob is None else 1 + wob * (i % 2)) + x, y, math.sin(t) * r * (1 if wob is None else 1 + wob * (i % 2)) + z) for i, t in enumerate(a0 + np.arange(n) * 2 * math.pi / n)]
W1 = lambda k: np.array([1., 1., 1.]) * k
def grad(y0, y1, foot, mid, tip, glow=.16, k=1.):   # dark foot, full colour, tips that shine a little
    foot, mid, tip = np.array(foot, float), np.array(mid, float), np.array(tip, float)
    def f(p, n, c):
        t = float(np.clip((p[1] - y0) / max(y1 - y0, 1e-6), 0, 1)) ** k; a = foot + (mid - foot) * min(1, t * 1.8) if t < .56 else mid + (tip - mid) * (t - .56) / .44
        return a, glow * max(0., t - .72) / .28
    return f
FT, MD, TP = (.40, .28, .46), (.90, .80, .88), (1., 1., .96)
def limb(M, pts, r, fn, n=5, sway=None, ink=None, cap=True):   # a smooth, round-ended branch
    pts = [np.array(p, float) for p in pts]; d = pts[-1] - pts[-2]; d /= np.linalg.norm(d) + 1e-9; r = list(r)
    if cap: pts += [pts[-1] + d * r[-1] * .75]; r += [r[-1] * .45]
    M.add(P(loft([tuple(p) for p in pts], r, n=n, up=(0, 0, 1) if abs(d[1]) > .8 else (0, 1, 0)), fn, sway=sway, ink=ink))
def corals():
    # --- staghorn: thin antlers that fork again and again
    M = Model("coral_branch", ink=.0075); g = np.random.default_rng(12); fn = grad(0, .66, FT, MD, TP, .22)
    def stag(a, d, r, L, k):
        a, d = np.array(a, float), np.array(d, float) / np.linalg.norm(d); m = a + d * L * .5 + g.normal(0, .012, 3); up = d + [0, .22, 0]; up /= np.linalg.norm(up); b = m + up * L * .5; limb(M, [a - d * r * .6, m, b], [r, r * .88, r * .74], fn, n=5 if k > 1 else 4, cap=k == 0)
        if k == 0: return
        t0 = g.uniform(0, 6.28)
        for s in range(2 if k > 1 else int(g.integers(2, 4))): t = t0 + s * (3.14 if k > 1 else 2.2) + g.normal(0, .3); q = up + np.array([math.cos(t), .10, math.sin(t)]) * g.uniform(.62, .85); br_ = stag(b - up * r * .3, q, r * .72, L * g.uniform(.74, .92), k - 1)
    for i, a in enumerate((.3, 1.9, 3.3, 4.9)): stag((math.cos(a) * .045, -.05, math.sin(a) * .045), (math.cos(a) * .62, 1, math.sin(a) * .62), .042, .20, 2)
    stag((0, -.05, 0), (.06, 1, -.04), .046, .24, 2); M.finish(ao=.12)
    # --- cauliflower coral: a tight bunch of round fingers
    M = Model("coral_finger", ink=.0085); g = np.random.default_rng(5)
    for i in range(17):
        a, q = i * 2.39996, math.sqrt((i + .3) / 17.); d = np.array([math.cos(a) * q * .95, 1.05 - .35 * q, math.sin(a) * q * .95]); d /= np.linalg.norm(d); L = (.40 - .10 * q) * g.uniform(.85, 1.12); b = np.array([math.cos(a) * q * .13, -.03, math.sin(a) * q * .13]); r = g.uniform(.046, .060)
        limb(M, [b, b + d * L * .5, b + d * L], [r * .72, r * .95, r * 1.12], grad(.02, .44, (.42, .28, .44), (.86, .74, .84), (1., 1., .95), .20), n=6)
    M.finish(ao=.12)
    # --- brain coral: real winding grooves
    M = Model("coral_brain", ink=.011); o = ball(None, sub=4); dl = []
    for v in o.data.vertices:
        p = v.co.copy(); q = V((noise.noise(p * 1.7 + V((3, 1, 7))), noise.noise(p * 1.7 + V((9, 4, 2))), noise.noise(p * 1.7 + V((5, 8, 1))))); w_ = p * 2.9 + q * 2.2; k = math.sin(w_.x * 1.9 + 1.3 * math.sin(w_.y * 1.7)) * math.cos(w_.z * 1.8 + 1.1 * math.sin(w_.x * 1.3)); h = np.clip((abs(k) - .16) / .26, 0, 1); h = float(h * h * (3 - 2 * h)); dl.append(h); s = 1 - .11 * (1 - h); v.co = V((p.x * .45 * s, max(p.y, -.32) * .38 * s, p.z * .43 * s))
    o.data.update(); mod(o, "DECIMATE", ratio=.72)
    def bfn(p, n, c): r = math.sqrt((p[0] / .45) ** 2 + (p[1] / .38) ** 2 + (p[2] / .43) ** 2); t = float(np.clip((r - .905) / .07, 0, 1)); y = float(np.clip((p[1] + .06) / .34, 0, 1)); return (np.array([.30, .18, .36]) * (1 - t) + np.array([1., .98, .92]) * t) * (.62 + .38 * y), .10 * t * y
    M.add(P(o, bfn)); M.finish(ao=.05, ao_k=.4)
    # --- bubble coral: a heap of glassy bubbles
    M = Model("coral_bubble", ink=.0065); g = np.random.default_rng(3)
    for i, d in enumerate(fib(46)):
        if d[1] < -.05: continue
        d = np.array(d) * [1., .78, 1.]; r = g.uniform(.062, .092); c = d * g.uniform(.21, .25); M.add(P(put(ball(None, sub=1), xf(tuple(c), (i, i * 2, 0), (r, r * 1.08, r))), lambda p, n, q, c=c, r=r: (W1(1.) * (.52 + .48 * float(np.clip((np.dot(np.array(p) - c, c / (np.linalg.norm(c) + 1e-6)) / r + .4) / 1.3, 0, 1))) * np.array([1., .96, 1.]), .10), shine=.7))
    M.add(P(rings([ring(.20, -.06, 9), ring(.22, .04, 9), ring(.12, .14, 9)]), lambda p, n, c: np.array([.42, .30, .46]))); M.finish(ao=.08)
    # --- tube sponges: smooth pipes with a soft rim and a dark inside
    M = Model("sponge_tube", ink=.009); g = np.random.default_rng(25)
    for i, (h, r) in enumerate(((.86, .100), (.66, .088), (.74, .078), (.46, .084), (.34, .072), (.55, .064), (.24, .058))):
        a, q = i * 2.4 + .4, 0. if i == 0 else .13 + .022 * i; b = np.array([math.cos(a), 0, math.sin(a)]); at = lambda t: b * q * (.62 + 1.05 * t ** 1.5) + np.array([0, -.05 + (h + .05) * t, 0]); T_ = (0, .22, .48, .74, .93, 1.); R_ = (.66, .92, .84, .94, 1.12, 1.20)
        M.add(P(loft([tuple(at(t)) for t in T_], [r * k for k in R_], n=9, caps=False), grad(0, .86, (.44, .30, .42), (.88, .80, .86), (1., 1., .96), .14, .8))); top = at(1.); u = at(1.) - at(.93); u /= np.linalg.norm(u)
        M.add(P(loft([tuple(top - u * .012), tuple(top + u * .016), tuple(top + u * .010)], [r * 1.20, r * 1.10, r * .86], n=9, caps=False), lambda p, n, c: (np.array([1., 1., .95]), .22), ink=0)); M.add(P(loft([tuple(top + u * .010), tuple(top - u * .10), tuple(top - u * .19)], [r * .86, r * .74, r * .30], n=9, caps=False), lambda p, n, c, y=top[1]: np.array([.62, .42, .56]) * float(np.clip(1 - (y - p[1]) / .11, .10, 1)), ink=0))
    M.finish(ao=.12)
    # --- barrel sponge: one big ribbed pot
    M = Model("sponge_barrel", ink=.011); n = 20; rb = lambda r, y, w=.10: [(math.cos(t) * r * (1 + w * (1 if i % 2 else -1)), y, math.sin(t) * r * (1 + w * (1 if i % 2 else -1))) for i, t in enumerate(np.arange(n) * 6.2832 / n)]
    rib = lambda p, nn, c: ((np.array([.46, .30, .42]) + np.array([.54, .68, .52]) * float(np.clip((math.hypot(p[0], p[2]) / (.20 + .55 * max(0., p[1] + .1) * (1.2 - p[1])) - .62) / .4, 0, 1))) * (.62 + .38 * float(np.clip(p[1] / .6, 0, 1))), .0)
    M.add(P(rings([rb(.20, -.08), rb(.30, .12), rb(.35, .34), rb(.31, .56), rb(.27, .68, .06)], cap_hi=False), rib)); M.add(P(rings([rb(.27, .68, .06), rb(.245, .72, .05), rb(.20, .69, .04)], cap_hi=False), lambda p, nn, c: (np.array([1., 1., .95]), .18), ink=0)); o = rings([rb(.20, .69, .04), rb(.17, .50, .02), rb(.10, .34, 0)], cap_hi=True); M.add(P(o, lambda p, nn, c: np.array([.50, .30, .44]) * float(np.clip((p[1] - .30) / .4, .12, 1)), ink=0)); M.finish(ao=.15)
    # --- sea fan: lace, grown like a flat tree
    M = Model("coral_fan", ink=.0052); g = np.random.default_rng(7); sw = lambda p: .040 * max(0., p[1]); bend = lambda x, y: .10 * math.sin(x * 2.6) * min(1, y * 2) + .02 * math.sin(y * 9 + x * 5); seg = []
    def vein(x, y, a, r, L, k):
        if k < 0 or len(seg) > 150: return
        x2, y2 = x + math.sin(a) * L, y + math.cos(a) * L; seg.append((x, y, x2, y2, r)); lim = lambda v: float(np.clip(v, -1.45, 1.45))
        if k > 0: s = g.uniform(.24, .40); vein(x2, y2, lim(a + s), r * .80, L * g.uniform(.80, .96), k - 1); vein(x2, y2, lim(a - s * g.uniform(.8, 1.1)), r * .80, L * g.uniform(.80, .96), k - 1)
    for a0 in (-.72, -.24, .24, .72): vein(0, .07, a0, .0165, .165, 4)
    for x, y, x2, y2, r in seg: r = max(r, .0068); M.add(P(loft([(x, y, bend(x, y)), (x2, y2, bend(x2, y2))], [(r * 1.5, r * .9), (r * 1.2, r * .75)], n=4, up=(0, 0, 1)), grad(.0, .82, (.50, .30, .46), (.92, .82, .88), (1., 1., .95), .16), sway=sw))
    E_ = np.array([(s[2], s[3]) for s in seg]); done = set()   # cross threads close the net
    for i in range(len(E_)):
        for j in np.argsort(((E_ - E_[i]) ** 2).sum(1))[1:4]:
            d_ = np.linalg.norm(E_[i] - E_[j]); kk = (min(i, j), max(i, j))
            if .04 < d_ < .125 and kk not in done and len(done) < 95: done.add(kk); (x, y), (x2, y2) = E_[i], E_[j]; M.add(P(loft([(x, y, bend(x, y)), (x2, y2, bend(x2, y2))], [(.0075, .0050)] * 2, n=3, shape=[(1, 0), (-.5, .9), (-.5, -.9)], up=(0, 0, 1)), grad(.0, .82, (.50, .30, .46), (.84, .72, .80), (.98, .96, .92), .08), sway=sw, ink=0))
    M.add(P(tube((0, -.07, 0), (0, .10, 0), .046, .024, 7), tips(-.05, .3), sway=sw)); M.finish(ao=.05)
    # --- plate coral: thin ruffled shelves, one above the other (grows out of a wall)
    M = Model("coral_shelf", ink=.0085)
    for i, (y, r, dx, ph) in enumerate(((-.10, .34, .03, 0.), (.06, .50, -.04, 1.3), (.22, .42, .07, 2.6), (.36, .27, -.03, 4.))):
        a_ = np.linspace(-1.62, 1.62, 15); wv = lambda a, k: .030 * math.sin(a * 5 + ph) * k ** 2; q = lambda k, h, dz=0.: [(math.sin(a) * r * k * (1 + .07 * math.sin(a * 7 + ph)) + dx, y + h + wv(a, k) + .05 * k, dz + math.cos(a) * r * k * (1 + .07 * math.sin(a * 7 + ph))) for a in a_] + [(dx, y + h * .4, -.10)]
        M.add(P(rings([q(.42, -.045), q(.99, -.004), q(1.03, .012), q(.97, .022), q(.45, .020)], cap_lo=True), lambda p, n, c, r=r, dx=dx: (lambda t: ((np.array([.44, .30, .46]) * (1 - t) + np.array([1., .98, .94]) * t) * (1 if n[1] > 0 else .66), .20 * max(0., t - .86) / .14))(min(1., math.hypot(p[0] - dx, max(p[2], 0)) / r) ** 1.4)))
    M.turn(xf((0, 0, 0), (-math.pi / 2, 0, 0))); M.finish(ao=.14)
    # --- lettuce coral: ruffled leaves in a rosette
    M = Model("coral_rose", ink=.0075); g = np.random.default_rng(9)
    for i in range(9):
        a0, q = i * 2.4, .035 + .034 * i; H_ = .40 - .022 * i; wd = .62 - .02 * i; vv = []; nx = 8
        for s in (1, -1):
            for t in (0., .45, .85, 1.):
                for j in range(nx + 1): u = j / nx * 2 - 1; a = a0 + u * wd * (.55 + .75 * t); rr = q * (.6 + .6 * t) + .20 * t ** 1.6 + .030 * t * math.sin(u * 9 + i); vv.append((math.cos(a) * rr + s * .006 * math.cos(a), -.03 + H_ * t * (1 - .30 * u * u) + .022 * t * math.sin(u * 11 + i * 2), math.sin(a) * rr + s * .006 * math.sin(a)))
        W_ = nx + 1; ff = []
        for s in (0, 1): b = s * 4 * W_; ff += [[b + k * W_ + j, b + k * W_ + j + 1, b + (k + 1) * W_ + j + 1, b + (k + 1) * W_ + j][::1 if s else -1] for k in range(3) for j in range(nx)]
        ff += [[3 * W_ + j, 3 * W_ + j + 1, 7 * W_ + j + 1, 7 * W_ + j] for j in range(nx)] + [[k * W_, (k + 1) * W_, (k + 5) * W_, (k + 4) * W_] for k in range(3)] + [[k * W_ + nx, (k + 4) * W_ + nx, (k + 5) * W_ + nx, (k + 1) * W_ + nx] for k in range(3)]
        o = from_arrays(vv, ff); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free(); M.add(P(o, grad(-.02, H_ * .95, (.34, .30, .46), (.80, .78, .84), (1., 1., .94), .26, 1.3)))
    M.finish(ao=.10)
    # --- table coral: a wide plate full of little branches
    M = Model("coral_table", ink=.010); n = 22; g = np.random.default_rng(6); wo = lambda r, y, w: [(math.cos(t) * r * (1 + w * math.sin(t * 5 + 1) + w * .6 * math.sin(t * 9)), y + .018 * math.sin(t * 4), math.sin(t) * r * (1 + w * math.sin(t * 5 + 1) + w * .6 * math.sin(t * 9))) for t in np.arange(n) * 6.2832 / n]
    M.add(P(rings([ring(.24, -.12, 9), ring(.12, .08, 9), ring(.10, .24, 9), ring(.17, .36, 9), ring(.36, .44, 9)]), tips(-.1, .45, foot=(.42, .30, .44)))); M.add(P(rings([wo(.20, .38, 0), wo(.62, .455, .04), wo(.78, .490, .05), wo(.79, .510, .05), wo(.60, .505, .03), wo(.10, .480, 0)], cap_lo=True), lambda p, nn, c: ((np.array([.46, .32, .46]) + np.array([.54, .66, .48]) * min(1, math.hypot(p[0], p[2]) / .78) ** 1.5) * (1 if nn[1] > 0 else .52), .0)))
    for i in range(46): a, q = i * 2.39996, .70 * math.sqrt((i + .5) / 46.); h = .085 + .05 * g.random(); x, z = math.cos(a) * q, math.sin(a) * q; limb(M, [(x, .47, z), (x * 1.05, .50 + h * .6, z * 1.05), (x * 1.10 + g.normal(0, .012), .50 + h, z * 1.10 + g.normal(0, .012))], [.026, .022, .017], lambda p, nn, c, h=h: (lambda t: (np.array([.62, .46, .58]) * (1 - t) + np.array([1., 1., .95]) * t, .24 * t * t))(float(np.clip((p[1] - .49) / h, 0, 1))), n=4, ink=.0045)
    M.finish(ao=.12)
    # --- anemone: a wreath of soft arms that wave
    M = Model("anemone", ink=.0058); M.add(P(rings([ring(.18, -.05, 11), ring(.145, .05, 11), ring(.19, .13, 11), ring(.175, .155, 11), ring(.06, .135, 11)]), lambda p, n, c: (np.array([.62, .36, .50]) if p[1] < .145 else np.array([.95, .70, .72]), 0.))); g = np.random.default_rng(4); sw = lambda p: .20 * max(0, p[1] - .12)
    for i in range(38):
        a, q = i * 2.39996, math.sqrt((i + .5) / 38.); d = np.array([math.cos(a), 0, math.sin(a)]); L = .32 - .05 * (i % 3) - .04 * (1 - q); o_ = .15 + q * 1.15; b = d * (.025 + .14 * q) + [0, .135, 0]; pt = [b, b + d * L * .20 * o_ + [0, L * .40, 0], b + d * L * .52 * o_ + [0, L * .74, 0], b + d * L * .86 * o_ + [0, L * (.98 - .22 * q), 0]]
        limb(M, pt, [.0165, .0150, .0135, .0200], lambda p, n, c, y0=b[1], L=L: (lambda t: (np.array([.56, .44, .60]) * (1 - t) + np.array([1., 1., .96]) * t, .42 * max(0., t - .80) / .20))(float(np.clip((p[1] - y0) / (L * .86), 0, 1))), n=4, sway=sw)
    M.finish(ao=.06)
    # --- soft coral: a pale trunk with clouds of polyps
    M = Model("coral_soft", ink=.0062); g = np.random.default_rng(14); sw = lambda p: .085 * max(0., p[1]); limb(M, [(0, -.05, 0), (.02, .20, .01), (-.02, .42, 0), (.02, .62, .01)], [.060, .050, .040, .026], lambda p, n, c: (np.array([1., .92, .94]) * .92, .06), n=7, sway=sw)
    for i in range(11):
        y = .16 + .046 * i; a = i * 2.39996; d = np.array([math.cos(a), .55, math.sin(a)]); L = .26 - .014 * i; b = np.array([0, y, 0]); e = b + d * L; limb(M, [b, b + d * L * .55 + [0, -.01, 0], e], [.022, .017, .013], lambda p, n, c: (np.array([1., .92, .94]) * .9, .05), n=4, sway=sw)
        for j in range(4): c_ = e + g.normal(0, .036, 3) * [1, .8, 1]; r = g.uniform(.030, .046); M.add(P(put(wobble(ball(None, sub=1), .22, j + i * 4, 3), xf(tuple(c_), (j, i, 0), r)), lambda p, n, q, c_=c_, r=r: (W1(1.) * (.60 + .40 * float(np.clip((p[1] - c_[1]) / r * .5 + .6, 0, 1))), .16), sway=sw))
    M.finish(ao=.08)
    # --- sea urchin
    M = Model("urchin", ink=.0045); M.add(P(ball(xf((0, .055, 0), (0, 0, 0), (.075, .062, .075)), sub=1), lambda p, n, c: np.array([.42, .26, .46])))
    for d in fib(54):
        if d[1] > -.35: d = np.array(d); M.add(P(tube(tuple(d * [.068, .056, .068] + [0, .055, 0]), tuple(d * [.20, .19, .20] + [0, .055, 0]), .0068, 0., 3), lambda p, n, c: (np.array([.52, .34, .56]) + np.array([.48, .60, .40]) * float(np.clip((math.hypot(p[0], p[2], p[1] - .055) - .08) / .12, 0, 1)), .05), ink=.0026))
    M.finish(ao=.04)
def farther(names, ratio):
    """Simple copies for things too far away to see their details: fewer facets, no outline."""
    import fast_simplification; from scipy.spatial import cKDTree
    for nm in names:
        d = open(f"{OUT}/{nm}.bin", "rb").read(); hl = int(np.frombuffer(d[:4], "<i4")[0]); h = json.loads(d[4:4 + hl]); p = 4 + hl + (-hl % 4); r = {}
        for k, c in h.items(): r[k] = np.frombuffer(d[p:p + c * 4], "<i4" if k in "ib" else "<f4"); p += c * 4
        v, c, uv, t = r["v"].reshape(-1, 3), r["c"].reshape(-1, 4), r["uv"].reshape(-1, 2), r["t"].reshape(-1, 2); f = r["i"].reshape(-1, 3); f = f[(uv[f][:, :, 0] > -.5).all(1)][:, ::-1]; key, inv = np.unique(np.round(v / 2e-4).astype(int), axis=0, return_inverse=True); w = np.zeros((len(key), 3)); w[inv.reshape(-1)] = v; g = inv.reshape(-1)[f]; g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])]
        k = ratio.get(nm, .4) if isinstance(ratio, dict) else ratio; P2, T2 = fast_simplification.simplify(w.astype(np.float32), g.astype(np.int32), target_count=int(len(g) * k), agg=6) if len(g) > 80 else (w, g); A = P2[T2]; n = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); ln = np.linalg.norm(n, axis=1); ok = ln > 1e-9; A, n = A[ok], n[ok] / ln[ok][:, None]
        tree = cKDTree(v[f].mean(1)); j = tree.query(A.mean(1))[1]; cc = c[f[j]].mean(1); tt = t[f[j]].mean(1); m = len(A); vv = A.reshape(-1, 3); write_bin(nm + "_far", vv, n.repeat(3, 0), cc.repeat(3, 0), np.zeros((m * 3, 2)), tt.repeat(3, 0), np.arange(m * 3).reshape(-1, 3)[:, ::-1]); ALL[nm + "_far"] = dict(tris=m, ink=0, verts=m * 3, size=[])
def write_bin(name, v, n, c, uv, t, i):
    dat = dict(v=np.asarray(v, "<f4"), n=np.asarray(n, "<f4"), c=np.asarray(c, "<f4"), uv=np.asarray(uv, "<f4"), i=np.asarray(i, "<i4").reshape(-1), t=np.asarray(t, "<f4"), e=np.full((len(v), 3), 9., "<f4"))
    with open(f"{OUT}/{name}.bin", "wb") as fh: j = json.dumps({k: a.size for k, a in dat.items()}).encode(); fh.write(np.array([len(j)], "<i4").tobytes() + j + b" " * (-len(j) % 4)); [fh.write(a.reshape(-1).tobytes()) for a in dat.values()]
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
    M = Model("starfish", ink=.0055); fn = lambda p, n, c: (np.array([.72, .56, .66]) + np.array([.28, .44, .28]) * float(np.clip((p[1] - .008) / .035, 0, 1)), .04)   # five plump arms with a row of dots
    for i in range(5): a = i * 2 * math.pi / 5; d = np.array([math.cos(a), 0, math.sin(a)]); s_ = np.array([-math.sin(a), 0, math.cos(a)]); M.add(P(loft([tuple(d * r + s_ * b + [0, .012, 0]) for r, b in ((0., 0.), (.07, 0.), (.14, .010), (.205, .026))], [(.050, .034), (.044, .030), (.030, .021), (.010, .008)], n=6, up=(0, 1, 0)), fn)); [M.add(P(ball(xf(tuple(d * r + s_ * b + [0, h, 0]), scale=.0095 - .0012 * j), sub=1), lambda p, n, c: (np.array([1., 1., .92]), .22), ink=0)) for j, (r, b, h) in enumerate(((.045, .0, .044), (.090, .003, .039), (.135, .009, .032)))]
    M.finish(ao=.05)
    M = Model("mound", ink=.010); o = rings([ring(.42, -.05, 10), ring(.34, .05, 10, wob=.08), ring(.17, .13, 10, wob=.10), [(0, .16, 0)]]); M.add(paint(o, "#e6c78a", top="#f4dfae", low="#c9a468", wear=.2, var=.12)); M.finish(ao=.1)
    M = Model("hole", ink=.009); M.add(paint(rings([ring(.46, -.04, 11), ring(.40, .09, 11, wob=.10), ring(.27, .07, 11), ring(.20, -.02, 11), [(0, -.03, 0)]]), "#dcbc80", top="#f0d8a4", low="#c39c60", wear=.2, var=.12, fn=lambda p, n, c: np.asarray(c) * (.45 if math.hypot(p[0], p[2]) < .24 else 1.))); M.finish(ao=.1)
    for k in range(3):   # shipwreck bits: planks in the sand
        M = Model(f"plank_{k}", ink=.009); g = np.random.default_rng(k + 3)
        for i in range(3 - k // 2): M.add(paint(box((g.uniform(.9, 1.7), .055, .20), xf((g.uniform(-.2, .2), .04 + .05 * i, (i - 1) * .24), (g.uniform(-.1, .1), g.uniform(-.5, .5), g.uniform(-.05, .15))), bev=.012), "#8a5c3a", top="#b58352", low="#5a3a26", wear=.4))
        M.finish(ao=.1)
GROWS = ("coral_branch", "coral_finger", "coral_brain", "coral_bubble", "sponge_tube", "sponge_barrel", "coral_fan", "coral_shelf", "coral_rose", "coral_table", "anemone", "coral_soft", "urchin", "seagrass", "kelp", "starfish")
def all_sea(): corals(); plants(); shells(); farther(GROWS, dict(seagrass=.6, kelp=.42, starfish=.7, coral_branch=.30, coral_fan=.20, anemone=.28, coral_soft=.26, coral_table=.22, coral_bubble=.28, coral_brain=.22, urchin=.35, coral_rose=.35))
