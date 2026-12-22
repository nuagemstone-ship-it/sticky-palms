"""Everybody in the city: one body with big head, hands and feet, and a wardrobe of parts (hair, hats, beards, skirts, bags, phones).
All of it is one mesh; the game hides the parts somebody doesn't wear and gives every part its colour. Two bones move every bit of skin.
People look along -Z. Their left is -X. The arms hang out at 45 degrees here, tools/acts.py bends them for every movement."""
from kit import *
import fast_simplification
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
BONES = ["hips", "chest", "head", "ual", "lal", "hal", "uar", "lar", "har", "thl", "shl", "ftl", "thr", "shr", "ftr", "prop"]
D45 = .70710678; UA, LA = .150, .140
JOINT = dict(hips=(0, .500, 0), chest=(0, .585, .004), head=(0, .822, .006), ual=(-.121, .748, .002), thl=(-.064, .465, 0), shl=(-.067, .265, -.004), ftl=(-.070, .068, .010))
JOINT["lal"] = (JOINT["ual"][0] - D45 * UA, JOINT["ual"][1] - D45 * UA, .002); JOINT["hal"] = (JOINT["lal"][0] - D45 * LA, JOINT["lal"][1] - D45 * LA, .002)
for a, b in (("ual", "uar"), ("lal", "lar"), ("hal", "har"), ("thl", "thr"), ("shl", "shr"), ("ftl", "ftr")): JOINT[b] = (-JOINT[a][0], *JOINT[a][1:])
JOINT["prop"] = JOINT["har"]
B = {n: i for i, n in enumerate(BONES)}
# what a part is painted with
FIXED, SKIN, TOP, BOTTOM, SHOE, HAIR, ACCENT, ARM, LEG, FACE, BEARD, SHINY, GLOW = range(13)
PARTS = ["body", "torso_m", "torso_f", "skirt", "dress", "crop", "quiff", "bob", "long", "tail", "afro", "bun", "spikes", "fringe", "beard", "tash", "cap", "straw", "beanie", "copcap", "shades", "glasses", "phone", "hood",
         "bag", "pack", "phones", "cup", "shopping", "belt", "badge", "tie", "collar", "apron"]
P_ = {n: i for i, n in enumerate(PARTS)}
ALLP = []
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def piece(part, slot, v, f, bones, n=None, col="#ffffff", uv=None, fat=None, name="", shade=None, keep=1.):
    """v, f: the shape. bones(v) -> first bone, second bone, how much of the first. fat(v): how much a big belly pushes it out. keep: how important it is far away."""
    v = np.asarray(v, float); f = np.asarray(f, int)
    if n is None: n = normals(v, f)
    b0, b1, w = bones(v); full = lambda a: np.broadcast_to(np.asarray(a, float), (len(v),)).copy()
    c = np.repeat(hexc(col)[None], len(v), 0) if not callable(col) else np.array(col(v, n), float)
    if shade is not None: c = c * np.asarray(shade(v, n))[:, None]
    ALLP.append(dict(part=P_[part], slot=slot, v=v, n=n, f=f, b0=full(b0), b1=full(b1), w=full(w), c=c, uv=np.zeros((len(v), 2)) if uv is None else np.asarray(uv(v, n), float), fat=full(0. if fat is None else fat(v)), name=name or part, keep=keep))
def normals(v, f):
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); n = np.zeros_like(v); [np.add.at(n, f[:, i], fn) for i in range(3)]; return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
def solid(fn, lo, hi, step, faces):
    """A soft shape from its distance field: exact, smooth normals and only as many triangles as asked for."""
    ax = [np.arange(l, h + step, step) for l, h in zip(lo, hi)]; F = fn(np.stack(np.meshgrid(*ax, indexing="ij"), -1)); v, f, _, _ = marching_cubes(F, 0, spacing=(step,) * 3); v = v + np.array(lo)
    if len(f) > faces: v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=faces); v = np.asarray(v, float)
    e = 1e-3; g = lambda q: np.stack([fn(q + np.eye(3)[i] * e) - fn(q - np.eye(3)[i] * e) for i in range(3)], -1) / (2 * e)
    for _ in range(2): G = g(v); v = v - G * (fn(v) / np.maximum((G * G).sum(-1), .2))[:, None]
    n = g(v); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]; fn_ = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); f = f if (fn_ * n[f].mean(1)).sum() > 0 else f[:, ::-1]; return v, n, f
def rows(R, sides, caps=(True, True), power=2.):
    """Rings on top of each other. R: list of (middle, x axis, z axis, half width, half depth). power > 2 = squarer."""
    t = (np.arange(sides) + .5) * 2 * np.pi / sides; c, s = np.cos(t), np.sin(t); k = (np.abs(c) ** power + np.abs(s) ** power) ** (-1 / power); V_ = [np.array(m, float) + np.outer(c * k * a, x) + np.outer(s * k * b, z) for m, x, z, a, b in R]; v = np.concatenate(V_); m = len(R); f = []
    for i in range(m - 1):
        for j in range(sides): p, q, r_, u = i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j; f += [(p, u, r_), (p, r_, q)]
    if caps[0]: v = np.vstack([v, V_[0].mean(0)]); f += [(len(v) - 1, j, (j + 1) % sides) for j in range(sides)]
    if caps[1]: v = np.vstack([v, V_[-1].mean(0)]); f += [(len(v) - 1, (m - 1) * sides + (j + 1) % sides, (m - 1) * sides + j) for j in range(sides)]
    f = np.array(f); n = normals(v, f); mid = v[:sides * m].reshape(m, sides, 3).mean(1).repeat(sides, 0); return (v, f) if ((v[:sides * m] - mid) * n[:sides * m]).sum() > 0 else (v, f[:, ::-1])
X, Y, Z = np.eye(3)
stack = lambda L, sides=16, power=2.4, caps=(True, True): rows([((0, y, zo), X, Z, a, b) for y, a, b, zo in L], sides, caps, power)
def flip(v, f, n=None): m = np.array([-1, 1, 1]); return v * m, f[:, ::-1], None if n is None else n * m
R_ = {"l": "r"}
def both(part, slot, v, f, bones, n=None, uv=None, **kw):
    """The left one, and the same mirrored for the right."""
    piece(part, slot, v, f, bones, n, uv=uv, **kw); v2, f2, n2 = flip(v, f, n); m = np.array([-1, 1, 1]); sw = {B[a]: B[b] for a, b in (("ual", "uar"), ("lal", "lar"), ("hal", "har"), ("thl", "thr"), ("shl", "shr"), ("ftl", "ftr"))}
    def right(q): b0, b1, w = bones(q * m); g = np.vectorize(lambda b: sw.get(int(b), int(b))); return g(b0), g(b1), w
    piece(part, slot, v2, f2, right, n2, uv=None if uv is None else lambda q, k: uv(q * m, k * m), **kw)
def segs(*S):
    """Bones along a line: S = (bone, bone, how much of the first) picked where the last mask is true."""
    def go(b0, b1, w, m, new): b0[m], b1[m], w[m] = new[0], new[1], np.broadcast_to(new[2], m.shape)[m]
    return go
belly = lambda v: np.exp(-((v[:, 1] - .585) / .070) ** 2) * np.clip(.55 - v[:, 2] * 9, 0, 1.35)

# ---------- the head ----------
CHIN, TOPH = .826, 1.092
def skull(P, r=0.): return smin(ell(P, (0, .985, .008), (.114 + r, .108 + r, .122 + r)), ell(P, (0, .905, -.012), (.094 + r, .082 + r, .096 + r)), .05)
def head(P):
    d = skull(P); d = smin(d, ell(P, (0, .862, -.040), (.056, .036, .050)), .035)                      # chin
    for s in (-1, 1): d = smin(d, ell(P, (s * .058, .912, -.062), (.036, .032, .030)), .03); d = smax(d, -ell(P, (s * .046, .962, -.132), (.034, .030, .024)), .030)   # cheeks, soft hollows for the eyes
    d = smin(d, ell(P, (0, .936, -.121), (.0215, .0200, .0260)), .016); d = smin(d, cap(P, (0, .940, -.118), (0, .975, -.106), .013, .008), .02)   # nose
    for s in (-1, 1): e = ell(P, (s * .112, .940, .012), (.018, .036, .026)); e = smax(e, -ell(P, (s * .127, .942, .004), (.012, .022, .015)), .006); d = smin(d, e, .012)
    return d
on_head = lambda v: (B["head"], B["head"], 1.)
face_uv = lambda v, n: np.stack([v[:, 0], v[:, 1] - .935], 1) * 4.
def make_head():
    v, n, f = solid(head, (-.15, .81, -.16), (.15, 1.11, .15), .0065, 900); ao = lambda q, k: np.clip(np.mean([np.clip(head(q + k * t) / t, 0, 1) for t in (.008, .016, .03)], 0), 0, 1) * .45 + .55
    piece("body", FACE, v, f, on_head, n, uv=face_uv, name="head", shade=ao, keep=1.4)
    v, f = rows([((0, y, .010 - (y - .77) * .06), X, Z, r, r) for y, r in ((.745, .062), (.775, .050), (.800, .0455), (.830, .0455), (.865, .050))], 12, (False, False)); piece("body", SKIN, v, f, lambda q: (B["head"], B["chest"], ss(q[:, 1], .785, .845)), name="neck", shade=lambda q, k: .74 + .26 * ss(-q[:, 1], -.86, -.79))
# ---------- hair, hats, glasses: they sit on the skull ----------
def on(P, r): return skull(P, r)
half = lambda P, p, n: (P - np.array(p, float)) @ (np.array(n, float) / np.linalg.norm(n))   # above zero in front of the plane
def cut(d, *planes, k=.012):
    for q in planes: d = smax(d, q, k)
    return d
def line(P, front=1.022, side=.962, back=.880):
    """The hairline: below zero where hair grows. High on the forehead, down in front of the ears, low in the neck."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]; a = np.where(z < 0, np.clip(-z / .10, 0, 1), 0.); h = side + (front - side) * a ** .7; b = np.clip(z / .09, 0, 1); h = h * (1 - b) + back * b; return h - y
def hair():
    def add(name, fn, tris, lo=(-.24, .72, -.22), hi=(.24, 1.26, .26), step=.009, bones=on_head, slot=HAIR, **kw):
        v, n, f = solid(fn, lo, hi, step, tris); y0, y1 = v[:, 1].min(), v[:, 1].max(); piece(name, slot, v, f, bones, n, shade=lambda q, k: (.80 + .20 * ss(q[:, 1], y0, y0 + .7 * (y1 - y0))) * (.84 + .16 * np.clip(k[:, 1] * .5 + .5, 0, 1)), **kw)
    crop_ = lambda P, r=.011, f=1.022, b=.880: smax(on(P, r), line(P, f, .965, b), .014)
    add("crop", lambda P: smin(crop_(P), ell(P, (0, 1.052, -.030), (.080, .042, .078)), .03), 330)
    add("quiff", lambda P: smin(smin(crop_(P, .012), ell(P, (.010, 1.078, -.062), (.086, .046, .066)), .035), ell(P, (.050, 1.092, -.086), (.048, .036, .042)), .03), 380)
    def bob(P):
        d = smin(on(P, .021), ell(P, (0, .900, .034), (.128, .098, .098)), .05); d = smax(d, .836 - P[..., 1], .02); d = smax(d, -rbox(P, (0, .900, -.150), (.088, .118, .100), .05), .022); return smin(d, smax(ell(P, (-.022, 1.030, -.068), (.092, .050, .062)), -rbox(P, (0, .900, -.150), (.086, .108, .100), .04), .012), .014)
    add("bob", bob, 430)
    body = lambda q: (B["head"], B["chest"], ss(q[:, 1], .74, .86))
    def long(P):
        d = smin(on(P, .020), ell(P, (0, .860, .052), (.122, .150, .078)), .06); d = smin(d, ell(P, (0, .755, .078), (.096, .080, .042)), .05); d = smax(d, -rbox(P, (0, .880, -.150), (.086, .140, .112), .05), .022); return smin(d, smax(ell(P, (.024, 1.030, -.066), (.092, .050, .062)), -rbox(P, (0, .900, -.150), (.086, .108, .100), .04), .012), .014)
    add("long", long, 470, lo=(-.22, .64, -.22), bones=body)
    def tail(P):
        d = smin(crop_(P, .013, 1.018, .895), ell(P, (0, 1.018, .118), (.030, .030, .026)), .02); q = [(0, 1.022, .130), (0, 1.030, .172), (0, .985, .206), (0, .920, .214), (0, .862, .196)]; t = np.min([cap(P, a, b, r, s) for (a, b), (r, s) in zip(zip(q, q[1:]), ((.024, .034), (.034, .038), (.038, .034), (.034, .014)))], 0); return smin(d, t, .012)
    add("tail", tail, 480)
    rng = np.random.default_rng(4); K = [np.array(p) * (.150, .138, .150) + (0, 1.018, .018) for p in fib(26)]
    def afro(P):
        d = np.min([np.linalg.norm(P - k, axis=-1) - .052 for k in K], 0); d = smin(d, ell(P, (0, 1.018, .018), (.160, .146, .158)), .03); return smax(smax(d, -rbox(P, (0, .905, -.170), (.092, .108, .120), .05), .02), .876 - P[..., 1], .02)
    add("afro", afro, 520, lo=(-.26, .82, -.24), hi=(.26, 1.28, .28))
    add("bun", lambda P: smin(crop_(P, .013, 1.018, .890), ell(P, (0, 1.128, .046), (.052, .044, .050)), .010), 400)
    S = [(x * .034, z * .044 - .012, abs(x)) for x in (-2, -1, 0, 1, 2) for z in (-1.6, -.5, .6, 1.7)]
    add("spikes", lambda P: np.minimum(crop_(P, .012), np.min([cap(P, (x, 1.060 - ax * .012, z), (x * 1.55, 1.142 - ax * .020, z * 1.35 - .016), .026, .004) for x, z, ax in S], 0)), 520)
    def fringe(P): d = smax(on(P, .013), P[..., 1] - 1.000, .012); d = smax(d, line(P, .990, .985, .892), .010); return smax(d, -.010 - P[..., 2] * 1., .012)   # bald on top
    add("fringe", fringe, 260)
    def beard(P):
        d = smin(smin(on(P, .0125), ell(P, (0, .848, -.046), (.064, .046, .060)), .02), ell(P, (0, .826, -.030), (.050, .030, .046)), .02); cutoff = P[..., 1] - (.905 + .45 * np.clip(np.abs(P[..., 0]) - .050, 0, 1)); d = smax(d, cutoff, .010); return smax(d, P[..., 2] - .020, .012)
    v, n, f = solid(beard, (-.15, .77, -.17), (.15, 1.0, .06), .007, 300); piece("beard", BEARD, v, f, on_head, n, uv=face_uv, shade=lambda q, k: .86 + .14 * np.clip(k[:, 1] + .6, 0, 1))
    v, n, f = solid(lambda P: smin(cap(P, (-.006, .9035, -.122), (-.044, .895, -.101), .0125, .006), cap(P, (.006, .9035, -.122), (.044, .895, -.101), .0125, .006), .008), (-.07, .87, -.15), (.07, .93, -.07), .004, 130); piece("tash", HAIR, v, f, on_head, n)
def hats():
    up = lambda q: 0
    dome = lambda P, r, y: smax(on(P, r), y - P[..., 1], .008)
    def add(part, slot, fn, tris, lo=(-.26, .90, -.30), hi=(.26, 1.24, .28), step=.008, **kw): v, n, f = solid(fn, lo, hi, step, tris); piece(part, slot, v, f, on_head, n, **{**dict(shade=lambda q, k: .86 + .14 * np.clip(k[:, 1] * .7 + .6, 0, 1)), **kw})
    add("cap", ACCENT, lambda P: smin(dome(P, .020, 1.010), ell(P, (0, 1.116, .008), (.012, .008, .012)), .004), 260); add("cap", ACCENT, lambda P: smax(ell(P, (0, 1.018, -.130), (.088, .013, .095)), P[..., 2] + .070, .01), 120, name="peak", col="#e8e8e8")
    def straw(P):
        q = np.hypot(P[..., 0], P[..., 2] - .008); y = 1.022 + .020 * np.cos(np.arctan2(P[..., 2], P[..., 0]) * 2) * ss(q, .12, .23); brim = np.maximum(np.abs(P[..., 1] - y) - .007, q - .228); return smin(dome(P, .024, 1.018), brim, .018)
    add("straw", ACCENT, straw, 420, step=.0085); v, f = stack([(1.026, .143, .150, .008), (1.032, .1445, .1515, .008), (1.050, .1405, .1475, .008), (1.054, .138, .145, .008)], 18, 2., (False, False)); piece("straw", TOP, v, f, on_head, name="band")
    add("beanie", ACCENT, lambda P: smin(dome(P, .021, .998), np.maximum(np.abs(on(P, .026)) - .007, np.abs(P[..., 1] - .1 * (P[..., 2] - .0) - 1.010) - .021), .006), 330)
    # a police cap: band, wide flat top, shiny peak
    v, f = stack([(1.008, .137, .144, .006), (1.012, .140, .147, .006), (1.044, .141, .148, .006), (1.056, .150, .158, .004), (1.080, .182, .186, -.004), (1.092, .186, .190, -.006), (1.104, .176, .180, -.008), (1.112, .120, .124, -.004)], 20, 2.); piece("copcap", ACCENT, v, f, on_head, shade=lambda q, k: np.where((q[:, 1] > 1.009) & (q[:, 1] < 1.05), .55, 1.)); add("copcap", FIXED, lambda P: smax(ell(P, (0, 1.006, -.134), (.092, .012, .074)), P[..., 2] + .095, .01), 110, name="peak", col="#14161c", shade=None)
    v, n, f = solid(lambda P: ell(P, (0, 1.062, -.170), (.020, .024, .010)), (-.03, 1.03, -.19), (.03, 1.09, -.15), .004, 60); piece("copcap", FIXED, v, f, on_head, n, col="#f2b92a", name="star")
    # sunglasses and round glasses
    def shades(P): d = np.min([rbox(P, (s * .046, .953, -.1235), (.036, .0215, .012), .010) for s in (-1, 1)], 0); return smin(d, cap(P, (-.014, .960, -.131), (.014, .960, -.131), .005), .004)
    v, n, f = solid(shades, (-.10, .92, -.16), (.10, .99, -.09), .0045, 210); piece("shades", SHINY, v, f, on_head, n, col="#12141b"); arms = lambda P: np.min([cap(P, (s * .080, .962, -.116), (s * .1175, .962, .012), .0048) for s in (-1, 1)], 0)
    v, n, f = solid(arms, (-.14, .94, -.14), (.14, .98, .03), .004, 70); piece("shades", FIXED, v, f, on_head, n, col="#12141b", name="arms"); piece("glasses", FIXED, v, f, on_head, n, col="#2a2026", name="arms")
    for s in (-1, 1):
        t = np.arange(14) * 2 * np.pi / 14; ring = [np.stack([s * .046 + np.cos(t) * r, .955 + np.sin(t) * r, np.full(14, z)], 1) for r, z in ((.0310, -.137), (.0360, -.139), (.0360, -.133), (.0310, -.131))]; v = np.concatenate(ring); f = np.array([q for i in range(4) for j in range(14) for q in ((i * 14 + j, (i + 1) % 4 * 14 + j, (i + 1) % 4 * 14 + (j + 1) % 14), (i * 14 + j, (i + 1) % 4 * 14 + (j + 1) % 14, i * 14 + (j + 1) % 14))]); c_ = v.mean(0); rad = v - c_; core = c_ + rad * (np.array([1, 1, 0]) * .0335 / np.linalg.norm(rad * [1, 1, 0], axis=1)[:, None]); n_ = normals(v, f); f = f if ((v - core) * n_).sum() > 0 else f[:, ::-1]; piece("glasses", FIXED, v, f, on_head, col="#2a2026", name="ring")
    # headphones
    v, n, f = solid(lambda P: np.minimum(np.maximum(np.abs(np.hypot(P[..., 0] / 1.0, (P[..., 1] - .955)) - .146) - .007, np.maximum(np.abs(P[..., 2] - .012) - .013, .945 - P[..., 1])), np.min([ell(P, (s * .134, .942, .012), (.020, .040, .038)) for s in (-1, 1)], 0)), (-.17, .88, -.05), (.17, 1.13, .07), .007, 260); piece("phones", ACCENT, v, f, on_head, n)
# ---------- the body ----------
def torso():
    hc = lambda q: (B["hips"], B["chest"], 1 - ss(q[:, 1], .535, .635)); sh = lambda q, k: .80 + .20 * ss(q[:, 1], .45, .60)
    for part, H, T in (("torso_m", [(.420, .030, .034, 0), (.436, .078, .062, .002), (.462, .104, .077, .003), (.505, .109, .080, .004), (.548, .102, .075, .003), (.575, .090, .066, .003)],
                        [(.500, .108, .080, .004), (.490, .1175, .0885, .004), (.497, .1190, .0900, .004), (.545, .1120, .0840, .003), (.600, .1140, .0840, .002), (.655, .1230, .0890, .001), (.700, .1300, .0900, 0), (.735, .1280, .0800, .001), (.762, .1060, .0660, .003), (.783, .0720, .0570, .005), (.795, .0540, .0510, .007), (.791, .044, .044, .008)]),
                       ("torso_f", [(.420, .030, .034, 0), (.436, .082, .064, .004), (.462, .112, .084, .007), (.500, .114, .086, .008), (.545, .098, .073, .004), (.575, .080, .060, .003)],
                        [(.500, .112, .086, .007), (.490, .1210, .0930, .007), (.497, .1220, .0940, .007), (.542, .1040, .0790, .004), (.588, .0890, .0690, .002), (.635, .0980, .0780, -.003), (.680, .1090, .0890, -.008), (.716, .1130, .0790, -.003), (.746, .1020, .0640, .002), (.774, .0700, .0550, .005), (.792, .0530, .0495, .007), (.789, .043, .043, .008)])):
        v, f = stack(H, 18, 2.3, (True, False)); lg = lambda q: (np.where(q[:, 1] < .47, np.where(q[:, 0] < 0, B["thl"], B["thr"]), B["chest"]), np.full(len(q), B["hips"]), np.where(q[:, 1] < .47, .45 * ss(-q[:, 1], -.47, -.43) * ss(np.abs(q[:, 0]), .01, .05), ss(q[:, 1], .535, .635))); piece(part, BOTTOM, v, f, lg, fat=belly, name="hips", shade=sh)
        v, f = stack(T, 20, 2.3, (False, False)); piece(part, TOP, v, f, hc, fat=belly, name="shirt", uv=lambda q, k: np.stack([q[:, 0], q[:, 1]], 1), shade=lambda q, k: .84 + .16 * ss(q[:, 1], .50, .62), keep=1.2)
    def cloth(L, part, sides=20):
        """Skirts swing with both legs."""
        v, f = stack(L, sides, 2.1, (False, False)); y0 = L[-1][0]; y1 = L[0][0]
        def b(q): k = np.clip((.47 - q[:, 1]) / .12, 0, 1) * .80; s = ss(np.abs(q[:, 0]), .0, .05); return np.where(q[:, 0] < 0, B["thl"], B["thr"]), np.full(len(q), B["hips"]), k * (.45 + .55 * s)
        piece(part, BOTTOM if part == "skirt" else TOP, v, f, b, fat=lambda q: belly(q) * .6, uv=lambda q, k: np.stack([q[:, 0], q[:, 1]], 1), shade=lambda q, k: .80 + .20 * ss(q[:, 1], y1, y0)); v2, f2, _ = v * .97 + np.array([0, .012, 0]), f[:, ::-1], 0; piece(part, BOTTOM if part == "skirt" else TOP, v2, f2, b, name="inside", shade=lambda q, k: np.full(len(q), .45), keep=.4)
    cloth([(.288, .176, .148, .004), (.292, .178, .150, .004), (.350, .160, .134, .006), (.420, .138, .110, .007), (.480, .121, .094, .007), (.535, .101, .077, .005)], "skirt"); cloth([(.200, .190, .164, .004), (.204, .192, .166, .004), (.290, .172, .146, .006), (.390, .146, .118, .007), (.470, .124, .098, .007), (.530, .108, .082, .005)], "dress")
def limbs():
    d = np.array([-D45, -D45, 0]); u = np.array([D45, -D45, 0]); O = np.array(JOINT["ual"]); s_ = lambda q: (q - O) @ d
    def arm(q):
        s = s_(q); up = s < .075; lo = s >= .215; b0 = np.where(up, B["chest"], np.where(lo, B["hal"], B["lal"])); b1 = np.where(up, B["ual"], np.where(lo, B["lal"], B["ual"])); w = np.where(up, 1 - ss(s, -.045, .035), np.where(lo, ss(s, UA + LA - .014, UA + LA + .010), ss(s, UA - .026, UA + .026))); return b0, b1, w
    A = [(-.036, .020, .024), (-.027, .036, .038), (-.010, .0450, .0455), (.018, .0465, .0465), (.050, .0445, .0445), (.084, .0415, .0420), (.118, .0390, .0390), (.140, .0375, .0385), (.160, .0375, .0385), (.182, .0390, .0385), (.215, .0370, .0365), (.255, .0315, .0320), (.284, .0290, .0305), (.300, .0280, .0300)]
    v, f = rows([(O + d * s, u, Z, a, b) for s, a, b in A], 12, (True, False)); both("body", ARM, v, f, arm, uv=lambda q, k: np.stack([s_(q) / (UA + LA), np.zeros(len(q))], 1), name="arm", shade=lambda q, k: .86 + .14 * np.clip(k[:, 1] + .9, 0, 1), keep=1.1)
    # the hand: big, soft, three fingers and a thumb. a = along, t = towards the thumb (forwards), p = towards the palm
    W = np.array(JOINT["hal"]); loc = lambda P: np.stack([(P - W) @ d, -(P[..., 2] - W[2]), (P - W) @ u], -1)
    def hand(P):
        q = loc(P); h = rbox(q, (.040, 0, .001), (.034, .0345, .0165), .0160); h = smin(h, cap(q, (-.012, 0, 0), (.022, 0, 0), .0275, .026), .014)
        for t, L in ((.0245, .050), (.0005, .055), (-.0235, .047)): m_ = (.068 + L * .55, t * 1.10, .008); h = smin(h, np.minimum(cap(q, (.062, t, .001), m_, .0135, .0132), cap(q, m_, (.068 + L * .92, t * 1.08, .025), .0132, .0118)), .005)
        return smin(h, np.minimum(cap(q, (.018, .024, .006), (.042, .051, .016), .0148, .0140), cap(q, (.042, .051, .016), (.066, .056, .024), .0140, .0122)), .008)
    c = W + d * .05; v, n, f = solid(hand, c - .095, c + .095, .0048, 420); both("body", SKIN, v, f, lambda q: (B["hal"], B["lal"], ss((q - W) @ d, -.016, .010)), n, name="hand", shade=lambda q, k: np.clip(np.mean([np.clip(hand(q * np.where(q[:, :1] > 0, [-1, 1, 1], [1, 1, 1]) + k * np.where(q[:, :1] > 0, [-1, 1, 1], [1, 1, 1]) * t) / t, 0, 1) for t in (.006, .014)], 0), 0, 1) * .4 + .6, keep=1.1)
    H, K, F_ = (np.array(JOINT[k]) for k in ("thl", "shl", "ftl")); a_ = lambda q: (H[1] - q[:, 1]) / (H[1] - F_[1])
    def leg(q):
        y = q[:, 1]; up = y > .37; lo = y < .13; b0 = np.where(up, B["hips"], np.where(lo, B["ftl"], B["shl"])); b1 = np.where(up, B["thl"], np.where(lo, B["shl"], B["thl"])); w = np.where(up, ss(y, .440, .505) * .8, np.where(lo, 1 - ss(y, .050, .086), 1 - ss(y, K[1] - .034, K[1] + .034))); return b0, b1, w
    L = [(.500, .046, .052, 0), (.480, .058, .064, 0), (.445, .0610, .0680, 0), (.400, .0590, .0640, 0), (.350, .0545, .0580, 0), (.305, .0500, .0530, 0), (.282, .0485, .0515, 0), (.262, .0480, .0510, 0), (.240, .0475, .0500, .002), (.200, .0480, .0505, .006), (.155, .0440, .0450, .008), (.115, .0390, .0400, .010), (.085, .0370, .0390, .010), (.060, .0370, .0400, .008)]
    v, f = rows([((np.interp(-y, [-H[1], -K[1], -F_[1]], [H[0], K[0], F_[0]]), y, z), X, Z, a, b) for y, a, b, z in L], 12, (True, False)); both("body", LEG, v, f, leg, uv=lambda q, k: np.stack([a_(q), np.zeros(len(q))], 1), name="leg", shade=lambda q, k: .82 + .18 * np.clip(.4 + np.abs(q[:, 0]) * 8, 0, 1), keep=1.1)
    ft = lambda q: (B["ftl"], B["shl"], np.clip(1.25 - q[:, 1] * 6, .35, 1.)); fx = F_[0] - .006
    shoe = lambda P: smax(smin(smin(ell(P, (fx, .034, -.070), (.0440, .0400, .0560)), ell(P, (fx, .036, .024), (.0385, .0480, .0420)), .05), cap(P, (F_[0], .050, .012), (F_[0], .078, .013), .040, .0395), .02), .016 - P[..., 1], .006)
    v, n, f = solid(shoe, (fx - .07, 0, -.15), (fx + .07, .13, .09), .0065, 230); both("body", SHOE, v, f, ft, n, name="shoe", shade=lambda q, k: .80 + .20 * ss(q[:, 1], .015, .06)); t = (np.arange(16) + .5) * 2 * np.pi / 16; R = []
    for y, g in ((.0, .92), (.004, 1.), (.018, 1.02), (.023, .96)): R.append(np.stack([fx + np.cos(t) * .0455 * g * (1 + .10 * np.clip(-np.sin(t), -1, 1)), np.full(16, y), -.022 + np.sin(t) * .106 * g], 1))
    v = np.vstack([np.concatenate(R), [fx, 0, -.022], [fx, .023, -.022]]); f = [q for i in range(3) for j in range(16) for q in ((i * 16 + j, (i + 1) * 16 + j, (i + 1) * 16 + (j + 1) % 16), (i * 16 + j, (i + 1) * 16 + (j + 1) % 16, i * 16 + (j + 1) % 16))] + [(64, j, (j + 1) % 16) for j in range(16)] + [(65, 48 + (j + 1) % 16, 48 + j) for j in range(16)]; f = np.array(f); n = normals(v, f); f = f if ((v - v.mean(0)) * n).sum() > 0 else f[:, ::-1]; both("body", FIXED, v, f, ft, col="#f3efe6", name="sole", keep=.7)
# ---------- things people wear and carry ----------
def extras():
    d = np.array([D45, -D45, 0]); u = np.array([-D45, -D45, 0]); W = np.array(JOINT["har"]); hold = lambda q: (B["har"], B["har"], 1.); chest = lambda q: (B["chest"], B["chest"], 1.); hips = lambda q: (B["hips"], B["hips"], 1.)
    def bx(c, ax, h, r=.004, seg=1):   # a small rounded box: middle, three axes, half sizes
        o = box((2 * h[0], 2 * h[1], 2 * h[2]), bev=r); me = o.data; me.calc_loop_triangles(); v = np.array([q.co for q in me.vertices]); f = np.array([t.vertices for t in me.loop_triangles]); bpy.data.objects.remove(o, do_unlink=True); return np.array(c) + v @ np.array(ax), f
    sharp = lambda v, f: (v[f].reshape(-1, 3), np.arange(len(f) * 3).reshape(-1, 3))
    # the phone lies in the right palm: screen towards the thumb side of the palm
    ax = [Z, d, u]; c = W + d * .066 + u * .030; v, f = sharp(*bx(c, ax, (.026, .046, .0052), .003)); piece("phone", FIXED, v, f, hold, col="#1b1d26", name="phone"); q = [c + u * .0060 + Z * a * .0215 + d * b * .0405 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; f = np.array([(0, 1, 2), (0, 2, 3)]); n = np.repeat(u[None], 4, 0); f = f if np.cross(q[1] - q[0], q[2] - q[0]) @ u > 0 else f[:, ::-1]; piece("phone", GLOW, q, f, hold, n, col="#bfe6ff", name="screen")
    v, f = rows([(W + d * .045 + u * .030 + Z * z, d, u, r, r) for z, r in ((.034, .021), (.030, .022), (-.034, .027), (-.038, .0285), (-.044, .0285), (-.046, .020))], 12, (True, True)); piece("cup", FIXED, v, f, hold, col=lambda q, k: np.where((q[:, 2] < -.033)[:, None], hexc("#5b3a28"), hexc("#fbf6ec")), name="cup")
    v, f = bx(W + d * .200, [Z, d, u], (.075, .085, .030), .006); v, f = sharp(v, f); piece("shopping", ACCENT, v, f, hold, name="shopping"); v, n, f = solid(lambda P: np.min([cap(P, W + d * .118 + Z * s * .034, W + d * .050 + Z * s * .010, .005) for s in (-1, 1)], 0), W + d * .08 - .06, W + d * .08 + .06, .005, 90); piece("shopping", FIXED, v, f, hold, n, col="#f3efe6", name="handles")
    # a shoulder bag on the left hip with its strap, and a backpack
    v, n, f = solid(lambda P: rbox(P, (-.150, .500, .030), (.028, .052, .064), .022), (-.20, .42, -.06), (-.09, .58, .12), .008, 170); piece("bag", ACCENT, v, f, hips, n, shade=lambda q, k: .85 + .15 * ss(q[:, 1], .45, .54)); S = [(-.142, .545, .012), (-.100, .640, -.086), (-.020, .730, -.092), (.066, .794, -.052), (.074, .806, .004), (.040, .770, .072), (-.050, .660, .092), (-.128, .560, .056)]
    v, n, f = solid(lambda P: np.min([cap(P, a, b, .0085) for a, b in zip(S, S[1:])], 0), (-.17, .52, -.12), (.11, .83, .12), .0065, 230); piece("bag", ACCENT, v, f, lambda q: (B["chest"], B["hips"], ss(q[:, 1], .535, .62)), n, name="strap", col="#b0b0b0", fat=lambda q: belly(q) * .9)
    v, n, f = solid(lambda P: smin(rbox(P, (0, .665, .128), (.088, .098, .048), .036), rbox(P, (0, .632, .172), (.062, .050, .018), .016), .008), (-.11, .54, .06), (.11, .79, .22), .009, 260); piece("pack", ACCENT, v, f, chest, n, shade=lambda q, k: .82 + .18 * ss(q[:, 1], .56, .72)); v, n, f = solid(lambda P: np.min([np.min([cap(P, (s * a[0], a[1], a[2]), (s * b[0], b[1], b[2]), .011) for a, b in zip(T_, T_[1:])], 0) for s in (-1, 1) for T_ in ([(.082, .600, -.060), (.086, .690, -.090), (.078, .765, -.056), (.072, .788, .010), (.070, .745, .080)],)], 0), (-.12, .57, -.12), (.12, .82, .12), .0075, 260); piece("pack", ACCENT, v, f, chest, n, name="straps", col="#9a9a9a")
    v, n, f = solid(lambda P: smax(smin(np.abs(ell(P, (0, .800, .046), (.088, .040, .062))) - .010, ell(P, (0, .772, .094), (.062, .050, .034)), .02), -ell(P, (0, .835, -.02), (.062, .06, .075)), .01), (-.12, .70, -.05), (.12, .87, .15), .008, 260); piece("hood", TOP, v, f, chest, n, shade=lambda q, k: .80 + .20 * ss(q[:, 1], .73, .82))
    # belt with pouches and a radio, badge: for the police
    v, f = stack([(.520, .1195, .0905, .004), (.523, .1215, .0925, .004), (.547, .1175, .0885, .004), (.550, .1150, .086, .004)], 20, 2.3, (False, False)); piece("belt", FIXED, v, f, hips, col="#17181d", name="belt", fat=belly)
    for x, z, s, c_ in ((-.112, -.040, (.018, .026, .020), "#1c1d23"), (.118, -.012, (.018, .040, .024), "#1c1d23"), (.092, .066, (.022, .022, .016), "#24262e"), (-.090, .070, (.022, .024, .016), "#24262e")): v, f = sharp(*bx((x, .528, z), [X, Y, Z], s, .005)); piece("belt", FIXED, v, f, hips, col=c_, name="pouch")
    v, f = sharp(*bx((0, .535, -.0905), [X, Y, Z], (.017, .014, .004), .002)); piece("belt", FIXED, v, f, hips, col="#d8b04a", name="buckle", fat=belly); v, f = sharp(*bx((.098, .722, -.080), [X, Y, Z], (.014, .026, .012), .003)); piece("belt", FIXED, v, f, chest, col="#1c1d23", name="radio")
    star = [(math.cos(t) * r, math.sin(t) * r) for i in range(5) for t, r in ((math.pi / 2 + i * 2 * math.pi / 5, .021), (math.pi / 2 + (i + .5) * 2 * math.pi / 5, .011))]; ring = lambda k, z: [(-.058 + x * k, .705 + y * k, z) for x, y in star]; v = np.array(ring(1, -.080) + ring(1, -.0935) + [(-.058, .705, -.0990)]); f = np.array([q for j in range(10) for q in ((j, (j + 1) % 10, 10 + (j + 1) % 10), (j, 10 + (j + 1) % 10, 10 + j))] + [(20, 10 + j, 10 + (j + 1) % 10) for j in range(10)]); n = normals(v, f); f = f if n[20, 2] < 0 else f[:, ::-1]; v, f = sharp(v, f); piece("badge", FIXED, v, f, chest, col="#ffc531", name="badge")
    v, f = rows([((0, y, z), X, Z, a, .004) for y, z, a in ((.560, -.0880, .004), (.580, -.0905, .017), (.660, -.0965, .014), (.740, -.0900, .009), (.752, -.0860, .012), (.776, -.0720, .013), (.786, -.0600, .008))], 8, (True, True), 3.); piece("tie", ACCENT, v, f, chest, fat=belly)
    v, n, f = solid(lambda P: smax(np.abs(ell(P, (0, .795, .006), (.066, .034, .066))) - .0065, -ell(P, (0, .800, -.082), (.024, .05, .05)), .006), (-.09, .74, -.09), (.09, .84, .10), .007, 240); piece("collar", TOP, v, f, chest, n)
    v, f = rows([((0, y, z), X, Z, a, .003) for y, z, a in ((.330, -.112, .098), (.420, -.108, .096), (.500, -.0985, .094), (.560, -.0930, .086), (.640, -.0935, .070), (.720, -.0945, .058))], 8, (True, True), 6.); piece("apron", ACCENT, v, f, lambda q: (np.where(q[:, 1] > .5, B["chest"], np.where(q[:, 0] < 0, B["thl"], B["thr"])), np.full(len(q), B["hips"]), np.where(q[:, 1] > .5, ss(q[:, 1], .52, .62), .5 * ss(-q[:, 1], -.47, -.34))), fat=belly)
# ---------- writing it down ----------
def light(q):   # how open every corner is, so arms, chins and folds sit softly
    pv, pf, k = [], [], 0
    for p in q: pv += [V(x) for x in p["v"]]; pf += [[int(i) + k for i in t] for t in p["f"]]; k += len(p["v"])
    return BVHTree.FromPolygons(pv, pf)
def shaded():
    base = [p for p in ALLP if p["part"] in (P_["body"], P_["torso_m"])]; tree = light(base); dirs = fib(28)
    for p in ALLP:
        if p["slot"] in (GLOW,) or (p["slot"] == FACE): continue
        for i in range(len(p["v"])):
            a, n = V(p["v"][i]), V(p["n"][i]); h = w = 0.
            for d in dirs:
                c = n.dot(V(d))
                if c < .1: continue
                w += c; r = tree.ray_cast(a + n * .006, V(d), .07); h += c * (1 - r[3] / .07) if r[0] is not None else 0
            p["c"][i] *= 1 - .42 * h / max(w, 1e-6)
def write(name, share, least=0, skip=()):
    """share: which part of the triangles to keep."""
    L = {k: [] for k in ("v", "n", "c", "uv", "i", "t", "k")}; base = 0; tris = 0
    for p in ALLP:
        if p["name"] in skip: continue
        v, n, f = p["v"], p["n"], p["f"]; idx = np.arange(len(v)); want = int(len(f) * min(1., share * p["keep"]))
        if share < 1 and len(f) > least and want < len(f):
            w_, inv = np.unique(np.round(v, 5), axis=0, return_inverse=True); t = inv.reshape(-1)[f]; t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]; v2, f2 = fast_simplification.simplify(w_.astype(np.float32), t.astype(np.int32), target_count=max(want, min(least, len(t) - 1)))
            if len(f2) >= 4: v2 = np.asarray(v2, float); idx = cKDTree(v).query(v2)[1]; v, f = v2, np.asarray(f2); n = n[idx] if p["slot"] not in (FIXED,) else normals(v, f)
        m = len(v); L["v"].append(v); L["n"].append(n); L["c"].append(np.concatenate([np.sqrt(np.clip(p["c"][idx], 0, 1)), np.full((m, 1), p["slot"] / 7.5)], 1)); L["uv"].append(p["uv"][idx]); L["t"].append(np.stack([np.full(m, float(p["part"])), p["fat"][idx]], 1)); L["k"].append(np.stack([p["b0"][idx] + 16 * p["b1"][idx], p["w"][idx]], 1)); L["i"].append(f + base); base += m; tris += len(f)
    dat = {k: np.concatenate(a) for k, a in L.items()}; dat["i"] = dat["i"][:, ::-1]
    with open(f"{OUT}/{name}.bin", "wb") as fh:
        j = json.dumps({k: int(a.size) for k, a in dat.items()}).encode(); fh.write(np.array([len(j)], "<i4").tobytes() + j + b" " * (-len(j) % 4)); [fh.write(np.ascontiguousarray(a).astype("<i4" if k == "i" else "<f4").tobytes()) for k, a in dat.items()]
    ALL[name] = dict(tris=tris); print(name, "triangles", tris, "corners", base)
def all_people():
    ALLP.clear(); make_head(); hair(); hats(); torso(); limbs(); extras(); shaded(); write("folk_near", 1.); write("folk_mid", .36, 20, ("inside",)); write("folk_far", .12, 12, ("inside", "ring", "arms", "handles", "strap", "straps", "pouch", "buckle", "radio", "star", "screen", "band", "collar"))
    json.dump(dict(bones=BONES, joints=[list(JOINT[b]) for b in BONES], parts=PARTS), open(f"{OUT}/folk.json", "w")); use = {}; [use.__setitem__(PARTS[p["part"]], use.get(PARTS[p["part"]], 0) + len(p["f"])) for p in ALLP]; print(use)
