"""Builds the whole sea: python tools/worldgen.py [quick]      then: ONLY=world godot --headless --script res://tools/bake.gd
One smooth distance field (rock and sand solid, water empty) turned into a mesh, painted, and lit: sunlight that spreads out on its way down,
and the glow of every crystal, plant and lava pool, with real shadows. y = 0 is the surface of the sea. x east, z south."""
import numpy as np, json, sys, os, time
from scipy.ndimage import gaussian_filter, map_coordinates, label, zoom
from scipy.spatial import cKDTree
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/tools/raw/world"; os.makedirs(OUT, exist_ok=True)
QUICK = "quick" in sys.argv; V = 1.0 if QUICK else .65; T0 = time.time(); say = lambda *a: print("[%5.1f]" % (time.time() - T0), *a, flush=True)
rng = np.random.default_rng(11)
LO = np.array([-120., -66., -125.]); HI = np.array([120., 8., 125.]); N = np.ceil((HI - LO) / V).astype(int)
ax = [(LO[i] + np.arange(N[i]) * V).astype(np.float32) for i in range(3)]
GX, GZ = np.meshgrid(ax[0], ax[2], indexing="ij")
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
smin = lambda a, b, k: (lambda h: b * (1 - h) + a * h - k * h * (1 - h))(np.clip(.5 + .5 * (b - a) / k, 0, 1))
def noise2(s, seed): n = gaussian_filter(np.random.default_rng(seed).standard_normal(GX.shape).astype(np.float32), s / V, mode="wrap", truncate=3); return n / n.std()
def noise3(s, seed): n = gaussian_filter(np.random.default_rng(seed).standard_normal(N).astype(np.float32), s / V, mode="wrap", truncate=3); return n / n.std()
# ---------------------------------------------------------------- places
OPEN = dict(reef=((0, 0), 30, -12.0), meadow=((-62, 10), 36, -9.5), kelp=((-52, -62), 36, -22.), wreck=((66, -12), 34, -23.5), ruins=((8, -78), 36, -27.5))
ROOMS = [   # name, middle, radii, floor
 ("grotto", (0, -15, 47), (15, 9.5, 13), -21.5), ("crystal", (-37, -27, 69), (15.5, 12.5, 14), -36.5), ("glow", (37, -27, 69), (15.5, 11.5, 14), -35.5),
 ("ember", (0, -48, 86), (25, 13, 19), -56.0), ("vault", (-66, -37, 88), (7, 6, 7), -41.5), ("heart", (8, -49, -84), (27, 14, 23), -60.0)]
TUNNELS = [((0, -12.5, 18), (0, -15, 40), 5.4, "grotto"), ((3, -10, 49), (6, 9, 53), 3.4, "grotto"), ((-10, -17, 51), (-28, -25, 63), 3.4, "crystal"), ((10, -17, 51), (28, -25, 63), 3.4, "glow"),
 ((-33, -34, 77), (-14, -47, 85), 3.6, "ember"), ((33, -33, 77), (14, -47, 85), 3.6, "ember"), ((-44, -23, 66), (-82, -15, 58), 3.6, "crystal"), ((44, -22, 66), (82, -16, 58), 3.6, "glow"),
 ((-46, -33, 77), (-62, -37, 86), 2.1, "vault"), ((8, -24, -78), (8, -42, -80), 3.3, "heart")]
ZN = ["reef", "meadow", "kelp", "wreck", "ruins"] + [r[0] for r in ROOMS]
# ---------------------------------------------------------------- the sea floor
n20, n8, n3_ = noise2(13, 1), noise2(6, 2), noise2(2.6, 3)
W2 = {k: np.exp(-((GX - c[0]) ** 2 + (GZ - c[1]) ** 2) / (2 * (r * .62) ** 2)) for k, (c, r, _) in OPEN.items()}
tot = sum(W2.values()) + .06; H = (sum(W2[k] * OPEN[k][2] for k in OPEN) + .06 * -19) / tot
H += n20 * 1.7 + n8 * .55 + n3_ * .10
rim = np.maximum(np.abs(GX) / 118, np.maximum(-(GZ) / 122, GZ / 124)); H -= 30 * ss(.80, 1.0, rim) * (1 - ss(20, 45, GZ))
for (cx, cz), r, y in (((0, 0), 8., -12.4), ((8, -78), 13., -27.2)): k = 1 - ss(r * .8, r * 1.7, np.hypot(GX - cx, GZ - cz)); H = H * (1 - k) + (y + n8 * .08) * k   # level ground for the station and the plaza
q = np.sqrt((GX / (72 + 5 * n8)) ** 2 + ((GZ - 74) / (45 + 4 * n20)) ** 2); island = 1 - ss(.80, 1.06, q); H = H * (1 - island) + (3.2 + n8 * 1.3 - 2.5 * ss(.3, .9, q)) * island; H = np.minimum(H, 6.2)
gate = np.exp(-((GX) ** 2 / 60 + (GZ - 24) ** 2 / 90)); H = H * (1 - gate) + -16.8 * gate   # a wide mouth in front of the grotto
rocky = np.clip(island * 1.4 + .9 * ss(.5, 1.6, n20 + .3 * n8) * (1 - W2["meadow"]), 0, 1); rocky *= 1 - np.clip(1.4 * np.exp(-((GX - 8) ** 2 + (GZ + 78) ** 2) / 260) + 1.4 * np.exp(-(GX ** 2 + GZ ** 2) / 120), 0, 1)
f = np.empty(N, np.float32); big, mid = noise3(3.4, 5), noise3(1.6, 6); X = ax[0][:, None, None]; Y = ax[1][None, :, None]; Z = ax[2][None, None, :]
lay = ss(.30, .70, np.abs(((Y + big * .7) / 2.6) % 1 - .5) * 2)   # ledges: a flat step, then a wall
f[:] = (Y - H[:, None, :]) * .8 + (big * 1.35 + mid * .75 + (lay - .5) * 1.5) * rocky[:, None, :]
def win(c, r): a = np.clip(np.floor((np.array(c) - r - LO) / V).astype(int), 0, N - 1); b = np.clip(np.ceil((np.array(c) + r - LO) / V).astype(int) + 1, 1, N); return tuple(slice(i, j) for i, j in zip(a, b))
def grid(w): return np.meshgrid(ax[0][w[0]], ax[1][w[1]], ax[2][w[2]], indexing="ij")
def seg(a, b, P): a = np.array(a, float); d = np.array(b, float) - a; t = np.clip(sum((P[i] - a[i]) * d[i] for i in range(3)) / (d @ d), 0, 1); return np.sqrt(sum((P[i] - a[i] - t * d[i]) ** 2 for i in range(3))), t
def solid(a, b, r0, r1, wob=.35, k=.6):
    c = (np.array(a) + np.array(b)) / 2.; R = np.linalg.norm(np.array(b) - np.array(a)) / 2 + max(r0, r1); w = win(c, R + 2.5); P = grid(w); d, t = seg(a, b, P); d = d - (r0 + (r1 - r0) * t) + mid[w] * wob + (lay[w] - .5) * wob * 1.2; f[w] = smin(f[w], d.astype(np.float32), k)   # f > 0 water, f < 0 rock
def carve(w, d, k): f[w] = -smin(-f[w], d.astype(np.float32), k)
hgt = lambda x, z: float(map_coordinates(H, [[(x - LO[0]) / V], [(z - LO[2]) / V]], order=1)[0])
# coral heads, arches, sea stacks
heads = []
for _ in range(900):
    if len(heads) >= 85: break
    a, d = rng.uniform(0, 2 * np.pi), 9.5 + 62 * rng.random() ** 1.0; x, z = np.cos(a) * d, np.sin(a) * d
    if z > 26 or np.hypot(x - 8, z + 78) < 18 or np.hypot(x - 66, z + 12) < 20 or np.hypot(x + 62, z - 10) < 26 or (abs(x) < 7 and z > 0) or any(np.hypot(x - q[0], z - q[1]) < q[2] + 2.2 for q in heads): continue
    heads.append((x, z, rng.uniform(1.6, 4.2)))
for x, z, r in heads: y = hgt(x, z); t = r * rng.uniform(.8, 1.7); solid((x, y - 1, z), (x + rng.normal(0, .5), min(y + t, -2.6), z + rng.normal(0, .5)), r, r * rng.uniform(.7, 1.05), .7, 1.0)
for (x, z), R, yaw, r in (((21, 10), 5.2, .5, 1.5), ((-22, -15), 6.0, 2.2, 1.7), ((41, -34), 6.5, .9, 1.8), ((-30, 22), 4.6, 1.3, 1.3), ((-8, -40), 7.5, .1, 2.0), ((66, 24), 6.5, 1.8, 1.9)):
    y = hgt(x, z); p = [np.array([x + np.cos(yaw) * R * np.cos(t), y - .5 + R * 1.05 * np.sin(t), z + np.sin(yaw) * R * np.cos(t)]) for t in np.linspace(-.1, np.pi + .1, 8)]; [solid(a, b, r * (1.25 if i in (0, 6) else 1.), r, .5) for i, (a, b) in enumerate(zip(p, p[1:]))]
for x, z, r, top in ((-36, -44, 4.2, -3.), (-66, -48, 3.6, -5.), (-46, -78, 4.4, -4.), (30, -52, 3.8, -9.), (92, -30, 4.5, -6.), (46, 14, 4.2, 1.5)): y = hgt(x, z); solid((x, y - 2, z), (x + 1, (y + top) / 2, z), r * 1.35, r * .8, .8); solid((x + 1, (y + top) / 2, z), (x, top, z + 1), r * .8, r, .8)
say("sea floor")
# caves
for name, c, r, fl in ROOMS:
    w = win(c, np.array(r) + 4); P = grid(w); d = (np.sqrt(sum(((p - q_) / s) ** 2 for p, q_, s in zip(P, c, r))) - 1) * min(r); d = d + big[w] * 1.3 + mid[w] * .75 + (lay[w] - .5) * 1.4; carve(w, np.maximum(d, (fl + big[w] * .35 + mid[w] * .06) - P[1]), 1.1)
for a, b, r, name in TUNNELS: c = (np.array(a) + b) / 2.; w = win(c, np.linalg.norm(np.array(b) - a) / 2 + r + 3); d, _ = seg(a, b, grid(w)); carve(w, d - r + big[w] * .45 + mid[w] * .22 + (lay[w] - .5) * .3, 1.0)
LAVA = -55.2
for (x, z), R in (((-13, 92), 6.5), ((11, 84), 6.), ((2, 98), 5.), ((-4, 77), 3.6), ((18, 95), 3.4)):   # lava pools and the river between them
    w = win((x, -56, z), (R + 2, 4, R + 2)); P = grid(w); d = (np.sqrt(((P[0] - x) / R) ** 2 + ((P[2] - z) / R) ** 2 + ((P[1] + 55) / 2.6) ** 2) - 1) * 2.4 + mid[w] * .15; carve(w, np.maximum(d, P[1] + 54.0), .5)
for a, b in (((-13, -55.4, 92), (2, -55.4, 98)), ((2, -55.4, 98), (11, -55.4, 84)), ((11, -55.4, 84), (-4, -55.4, 77)), ((11, -55.4, 84), (18, -55.4, 95))): w = win((np.array(a) + b) / 2., np.linalg.norm(np.array(b) - a) / 2 + 3); d, _ = seg(a, b, grid(w)); carve(w, d - 1.35 + mid[w] * .2, .5)
samp = lambda P: map_coordinates(f, ((np.atleast_2d(P) - LO) / V).T, order=1, mode="nearest")

def march(p, d, mx=45): p = np.array(p, float); d = np.array(d, float) / np.linalg.norm(d); t = np.arange(0, mx, .2); s = samp(p + t[:, None] * d); i = np.flatnonzero(s <= 0); return p + d * (t[i[0]] if len(i) else mx)
R_ = {r[0]: r for r in ROOMS}
def spot(name, k=.8): c, r = R_[name][1], R_[name][2]; a = rng.uniform(0, 2 * np.pi); q = np.sqrt(rng.uniform(.08, 1)) * k; return np.array([c[0] + np.cos(a) * r[0] * q, c[1], c[2] + np.sin(a) * r[2] * q])
ends = [np.array(e, float) for a, b, r, _ in TUNNELS for e in (a, b)]; free = lambda p, r: all(np.linalg.norm((p - e) * [1, .5, 1]) > r for e in ends)
for name, up, down, cols in (("grotto", 3, 9, 2), ("crystal", 5, 10, 2), ("glow", 6, 14, 3), ("ember", 5, 12, 3), ("heart", 5, 26, 3)):
    for kind, num in (("up", up), ("down", down), ("col", cols)):
        done = 0
        for _ in range(num * 12):
            if done >= num: break
            p = spot(name, .9); r = rng.uniform(.5, 1.15)
            if not free(p, 5.5) or (name == "ember" and kind != "down" and np.hypot(p[0], p[2] - 88) < 9) or (name == "heart" and np.hypot(p[0] - 8, p[2] + 84) < 9): continue
            g, t = march(p, (0, -1, 0)), march(p, (0, 1, 0)); h = t[1] - g[1]; lean = rng.normal(0, .5, 3) * [1, 0, 1]
            if h < 6: continue
            if kind == "up": solid(g - [0, .8, 0], g + [0, rng.uniform(1.8, h * .4), 0] + lean, r * 1.5, .22, .3)
            elif kind == "down": solid(t + [0, .8, 0], t - [0, rng.uniform(1.8, h * .42), 0] + lean, r * 1.2, .16, .25)
            else: solid(g - [0, .8, 0], t + [0, .8, 0] + lean * 2, r * 2.0, r * 1.4, .5)
            done += 1
f = gaussian_filter(f, .8)
lab, _ = label(f > 0); home = lab[tuple(np.round((np.array([0, -5, 0]) - LO) / V).astype(int))]; f[(f > 0) & (lab != home)] = -.2; lab, _ = label(f <= 0); bc = np.bincount(lab.ravel()); bc[0] = 0; f[(f <= 0) & (lab != bc.argmax())] = .2; f = gaussian_filter(f, .4); del lab
# ---------------------------------------------------------------- mesh
from skimage.measure import marching_cubes; import fast_simplification
g_ = f.copy(); g_[[0, -1]] = np.minimum(g_[[0, -1]], 9); P, T, _, _ = marching_cubes(g_, 0., spacing=(V,) * 3); P = P + LO; del g_; say("mesh", len(T))
T = T[(P[T][:, :, 1].min(1) < 6.8)]; keep_, T = np.unique(T, return_inverse=True); T = T.reshape(-1, 3); P = P[keep_]
P, T = fast_simplification.simplify(P.astype(np.float32), T.astype(np.int32), target_count=min(int(os.environ.get("TRIS", "190000")), int(len(T) * .72)), agg=5); P = P.astype(float)
def grad(P, e=.7): return np.stack([samp(P + e * np.eye(3)[i]) - samp(P - e * np.eye(3)[i]) for i in range(3)], 1)
A = P[T]; fn = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); L_ = np.linalg.norm(fn, axis=1); T = T[L_ > 1e-5]; A = P[T]; fn = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); area = np.linalg.norm(fn, axis=1) / 2; fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-9)[:, None]
flip = (fn * grad(A.mean(1))).sum(1) < 0; T[flip] = T[flip][:, ::-1]; fn[flip] *= -1
nv = np.zeros_like(P); [np.add.at(nv, T[:, i], fn * area[:, None]) for i in range(3)]; nv /= np.maximum(np.linalg.norm(nv, axis=1), 1e-9)[:, None]; ng = grad(P); ng /= np.maximum(np.linalg.norm(ng, axis=1), 1e-9)[:, None]; nv = nv * .6 + ng * .4; nv /= np.linalg.norm(nv, axis=1)[:, None]
print('faces against their corners:', int(((fn * nv[T].mean(1)).sum(1) < 0).sum())); say("simplified", len(T), "triangles", len(P), "points")
tri_ = P[T]; e_ = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); u_, n__ = np.unique(e_, axis=0, return_counts=True); op = P[u_[n__ == 1]].mean(1); op = op[(np.abs(op[:, 0]) < 117) & (op[:, 1] < 6) & (np.abs(op[:, 2]) < 122)]; print('open edges', len(op), op[:6].round(1).tolist())
# ---------------------------------------------------------------- how much sky every place sees: light spreads out as it sinks
from scipy.ndimage import shift
S = np.zeros(N, np.float32); cur = np.ones((N[0], N[2]), np.float32); sun = (.30, .22)
for j in range(N[1] - 1, -1, -1):
    if ax[1][j] < 0: cur = shift(gaussian_filter(cur, .55), (-sun[0], -sun[1]), order=1, mode="nearest") * np.clip(f[:, j] / .5 + .5, 0, 1)
    S[:, j] = cur
sky = lambda Q: map_coordinates(S, ((Q - LO) / V).T, order=1, mode="nearest")
# ---------------------------------------------------------------- paint
def zones(Q):   # soft share of every place at a point
    D = []
    for k in OPEN: c, r, fl = OPEN[k]; D.append(np.maximum(np.hypot(Q[:, 0] - c[0], Q[:, 2] - c[1]) - r * .55, 0) * .6 + np.maximum(-Q[:, 1] + fl - 8, 0) * 2)
    for name, c, r, fl in ROOMS:
        d = np.maximum((np.sqrt(sum(((Q[:, i] - c[i]) / r[i]) ** 2 for i in range(3))) - 1) * min(r), 0)
        for a, b, R, n in TUNNELS:
            if n == name: q_ = seg(a, b, (Q[:, 0], Q[:, 1], Q[:, 2]))[0]; d = np.minimum(d, np.maximum(q_ - R, 0) + 1.5)
        D.append(d * 1.0 + sky(Q) * 14 * (name != "grotto"))
    w = 1 / (np.stack(D, 1) + .8) ** 3; return w / w.sum(1, keepdims=True)
c_ = lambda *h: np.array([[int(q[i:i + 2], 16) / 255. for i in (0, 2, 4)] for q in h]) ** 2.2
PAL = dict(  # four rock colours, ground
 reef=("9a6f8c", "d4608c", "e08a4c", "4fa89c", "f2ddb0"), meadow=("9a8a80", "c98a72", "b8a47c", "7fa58c", "f6e3b6"), kelp=("5a7a5c", "7a9a44", "a08448", "3f8a80", "b9b482"), wreck=("5f7f94", "8c8a6c", "c07850", "4a94a0", "cfc6a0"), ruins=("7c8ca8", "c0ac80", "6aa892", "a884c0", "d6ccac"),
 grotto=("4f8fa0", "7f78b0", "5fb0a8", "9a6fa8", "bfe0cc"), crystal=("6a4a9c", "a04c9c", "4c5cae", "c86ab0", "8a6ab8"), glow=("2f6f74", "3f8f6c", "2c5080", "6c9f58", "3f7f70"), ember=("5a4454", "6e3844", "3e3a52", "7c4a48", "4e3840"), vault=("a8854c", "7c5c58", "c8a45c", "6c5488", "c8a870"), heart=("4a58a0", "7a4ca0", "3a8098", "a85c9c", "6a78b8"))
RK = np.stack([c_(*PAL[k][:4]) for k in ZN]); GR = np.stack([c_(PAL[k][4])[0] for k in ZN])
def paint(Q, n):
    w = zones(Q); b, m = map_coordinates(big, ((Q - LO) / V).T, order=1), map_coordinates(mid, ((Q - LO) / V).T, order=1); g3 = map_coordinates(np.roll(mid, 31, 0), ((Q - LO) / V).T, order=1); ly = np.sin(Q[:, 1] * 1.9 + b * 1.6)
    mw = np.stack([np.full(len(Q), .9), np.clip(b * .9 + .25 * ly - .1, 0, None) * 1.3, np.clip(m * .9 - .25, 0, None) * 1.2, np.clip(-b * .7 + g3 * .7 - .1, 0, None) * 1.2], 1) ** 2.6; mw /= mw.sum(1, keepdims=True); rock = np.einsum("ij,jkc,ik->ic", w, RK, mw)
    hx = map_coordinates(H, [(Q[:, 0] - LO[0]) / V, (Q[:, 2] - LO[2]) / V], order=1); rk = map_coordinates(rocky, [(Q[:, 0] - LO[0]) / V, (Q[:, 2] - LO[2]) / V], order=1); cave = w[:, 5:].sum(1)
    sand = ss(.62, .86, n[:, 1]) * np.where(cave > .5, .85, (1 - rk) * (np.abs(Q[:, 1] - hx) < 1.6)); sand = np.clip(sand, 0, 1); land = ss(.2, 1.2, Q[:, 1]); green = ss(.55, .8, n[:, 1])
    col = rock * (1 - sand[:, None]) + (w @ GR) * (1 + .05 * m[:, None]) * sand[:, None]; col = col * (1 - land[:, None]) + (c_("c9b48a")[0] * (1 - green[:, None]) + c_("6fae4a")[0] * green[:, None]) * land[:, None]; return np.clip(col * (1 + .05 * g3[:, None]), 0, 1), sand, w
col, sand, w = paint(P, nv); own = w.argmax(1); say("painted", {k: int((own == i).sum()) for i, k in enumerate(ZN)})
# ---------------------------------------------------------------- where things stand
cen = P[T].mean(1); tz = own[T[:, 0]]; tsand = sand[T].mean(1); tsky = sky(cen + fn * .8); taken = {}; patch = np.exp(1.5 * map_coordinates(big, ((cen - LO) / V).T, order=1) + .8 * map_coordinates(mid, ((cen - LO) / V).T, order=1))
J = dict(zones={**{k: dict(c=[c[0], fl + 6, c[1]], r=[r, 14, r]) for k, (c, r, fl) in OPEN.items()}, **{n: dict(c=list(c), r=list(r)) for n, c, r, _ in ROOMS}}, ores=[], digs=[], clams=[], chests=[], hearts=[], lava=LAVA, crystals=[], vents=[])
def scatter(num, zone, kind, gap, layer="a", lift=1.0, near=None, ymax=-2.2, soil=None, lit=None):
    m = np.isin(tz, [ZN.index(z) for z in zone.split()]) & (cen[:, 1] < ymax) & {"floor": fn[:, 1] > .82, "up": fn[:, 1] > .35, "wall": np.abs(fn[:, 1]) < .5, "roof": fn[:, 1] < -.6, "side": (fn[:, 1] > -.3) & (fn[:, 1] < .75)}[kind]
    if soil == "sand": m &= tsand > .75
    if soil == "rock": m &= tsand < .35
    if lit is not None: m &= tsky > lit
    if near: m &= np.linalg.norm(cen - near[0], axis=1) < near[1]
    i = np.flatnonzero(m); out = []
    if not len(i): print("nothing for", zone, kind); return out
    p_ = area[i] * (patch[i] if layer == 'flora' else 1); p_ = p_ / p_.sum(); pts = taken.setdefault(layer, []); K = rng.choice(i, min(len(i) * 3, num * 14), p=p_); r1, r2 = np.sqrt(rng.random(len(K))), rng.random(len(K)); Q = P[T[K, 0]] * (1 - r1)[:, None] + P[T[K, 1]] * (r1 * (1 - r2))[:, None] + P[T[K, 2]] * (r1 * r2)[:, None]; ok = samp(Q + fn[K] * lift) > .25 * lift; cell = {}
    for q in pts: cell.setdefault(tuple(np.floor(q / 3).astype(int)), []).append(q)
    for q, k, o in zip(Q, K, ok):
        if not o or np.hypot(q[0], q[2]) < 9 and zone.startswith("reef") or np.hypot(q[0] - 8, q[2] + 78) < 11.5 and q[1] > -40: continue
        b = np.floor(q / 3).astype(int); s_ = int(np.ceil(gap / 3))
        if any(np.linalg.norm(q - e) < gap for x in range(-s_, s_ + 1) for y in range(-s_, s_ + 1) for z in range(-s_, s_ + 1) for e in cell.get((b[0] + x, b[1] + y, b[2] + z), ())): continue
        cell.setdefault(tuple(b), []).append(q); pts.append(q); n_ = nv[T[k, 0]] * .5 + fn[k] * .5; out.append((q, n_ / np.linalg.norm(n_)))
        if len(out) >= num: break
    return out
r3 = lambda v: [round(float(x), 3) for x in v]
for k, z, num, gap in (("m", "meadow", 20, 7), ("r", "reef", 8, 8), ("w", "wreck", 10, 6), ("u", "ruins", 9, 7), ("k", "kelp", 4, 9)): J["digs"] += [dict(p=r3(p), z=z) for p, n in scatter(num, z, "floor", gap, "dig", 1.4, soil="sand")]
for z, num in (("reef", 5), ("meadow", 3), ("kelp", 3), ("glow", 3), ("grotto", 2)): J["clams"] += [dict(p=r3(p), n=r3(n)) for p, n in scatter(num, z, "floor", 5, "dig", 1.2)]
for z, num in (("grotto", 1), ("vault", 2), ("ember", 1), ("glow", 1), ("crystal", 1), ("heart", 2), ("ruins", 2)): J["chests"] += [dict(p=r3(p), n=r3(n), z=z) for p, n in scatter(num, z, "floor", 6, "dig", 1.4)]
for z, o in dict(reef=dict(copper=7), kelp=dict(iron=7, copper=3), wreck=dict(iron=4), grotto=dict(copper=9, iron=7, amber=5), crystal=dict(opal=10, frost=9, amber=3, gold=3), glow=dict(amber=9, frost=5, gold=5, iron=4), ember=dict(ruby=12, gold=8, moon=6), vault=dict(gold=5, star=2), heart=dict(star=11, moon=6, opal=5)).items():
    for t, num in o.items(): J["ores"] += [dict(t=t, p=r3(p), n=r3(n), b=int(rng.random() < .62)) for p, n in scatter(num, z, "side", 2.0, "ore", .9, soil="rock")]
# plants and corals: model, places, how many, where, distance, sizes, colours
C1 = ("ff7a6b", "ff9f5a", "ff6fa8", "c77dff", "ffd166", "6be3c0", "ff5c7a", "8fb4ff"); FL = []
def grow(model, zone, num, kind, gap, a, b, tints=("ffffff",), glow=None, layer="flora", **k):
    o = scatter(num, zone, kind, gap, layer, **k)
    for p, n in o: s_ = float(a + (b - a) * rng.random() ** 1.6) * BIG.get(model, 1.); t_ = tints[int(rng.integers(len(tints)))]; FL.append((model, p, n, float(rng.uniform(0, 6.283)), s_, t_, glow))
D = .35 if QUICK else 1.; BIG = dict(coral_table=2.0, coral_brain=1.7, coral_branch=1.7, coral_finger=1.6, coral_fan=1.7, coral_plate=1.7, coral_soft=1.6, sponge_tube=1.6, anemone=1.5, grass=1.7, glowcap=1.7, glowvine=1.6, kelp=1.)
for m, z, num, kind, gap, a, b, t, k in (
 ("coral_table", "reef", 190, "up", 1.6, .8, 1.7, C1, dict(soil="rock")), ("coral_brain", "reef", 230, "up", 1.3, .6, 1.5, ("ffd166", "8fd18a", "ff9f7a", "d79bff"), dict(soil="rock")), ("coral_branch", "reef", 420, "up", 1.0, .6, 1.4, C1, {}), ("coral_finger", "reef", 380, "up", .9, .6, 1.4, C1, {}), ("coral_fan", "reef", 260, "side", 1.2, .8, 1.8, ("c77dff", "ff6fa8", "ff8a4c", "ffd166"), dict(soil="rock")), ("sponge_tube", "reef", 200, "up", 1.1, .7, 1.5, ("ffb347", "b57bff", "ff6f91", "58c9ff"), dict(soil="rock")), ("coral_plate", "reef", 220, "side", 1.2, .7, 1.5, C1, dict(soil="rock")), ("coral_soft", "reef", 330, "up", 1.0, .7, 1.5, ("ff8fc0", "ffb27a", "e59bff", "fff0a8"), {}), ("anemone", "reef", 150, "up", 1.0, .8, 1.5, ("ff9ecb", "b6ff9e", "9ee7ff", "ffd59e"), {}), ("grass", "reef", 260, "floor", .5, .5, .9, ("7fce5a", "5fbf7a"), dict(soil="sand")),
 ("grass", "meadow", 2600, "floor", .42, .7, 1.5, ("7fce5a", "5fbf7a", "a8d85a"), dict(soil="sand")), ("coral_soft", "meadow", 60, "up", 1.4, .7, 1.4, ("ff8fc0", "ffb27a", "fff0a8"), {}), ("coral_brain", "meadow", 36, "up", 2, .5, 1.1, ("ffd166", "8fd18a", "ff9f7a"), {}), ("coral_branch", "meadow", 40, "up", 1.6, .6, 1.1, C1, {}), ("anemone", "meadow", 26, "up", 1.6, .8, 1.3, ("ff9ecb", "9ee7ff"), {}),
 ("kelp", "kelp", 330, "up", 1.5, .75, 1.15, ("9fbf3a", "7fae3f", "c0b83a"), dict(lift=2.0, lit=.3)), ("grass", "kelp", 420, "floor", .6, .7, 1.5, ("6f9f4a", "4f8f5a"), {}), ("coral_fan", "kelp", 50, "side", 1.6, .7, 1.4, ("ff8a4c", "ffd166"), {}), ("sponge_tube", "kelp", 46, "up", 1.8, .7, 1.3, ("ffb347", "ff6f91"), {}), ("coral_soft", "kelp", 60, "up", 1.4, .7, 1.4, ("ffb27a", "e59bff"), {}),
 ("coral_branch", "wreck", 60, "up", 1.5, .6, 1.2, C1, {}), ("coral_fan", "wreck", 40, "side", 1.5, .8, 1.5, ("c77dff", "ff8a4c"), {}), ("sponge_tube", "wreck", 40, "up", 1.8, .7, 1.4, ("ffb347", "58c9ff", "b57bff"), {}), ("grass", "wreck", 260, "floor", .8, .6, 1.2, ("6f9f4a", "4f8f6a"), dict(soil="sand")), ("coral_brain", "wreck", 30, "up", 2, .6, 1.2, ("8fd18a", "d79bff"), {}),
 ("coral_fan", "ruins", 60, "side", 1.6, .8, 1.7, ("c77dff", "ff6fa8", "ffd166"), {}), ("coral_soft", "ruins", 90, "up", 1.4, .7, 1.5, ("ff8fc0", "e59bff", "fff0a8"), {}), ("coral_finger", "ruins", 70, "up", 1.4, .6, 1.3, C1, {}), ("grass", "ruins", 330, "floor", .7, .6, 1.3, ("7fae5a", "5f9f7a"), dict(soil="sand")), ("anemone", "ruins", 34, "up", 1.6, .8, 1.4, ("9ee7ff", "ffd59e"), {}),
 ("coral_fan", "grotto", 34, "side", 1.4, .7, 1.4, ("58c9ff", "c77dff"), {}), ("sponge_tube", "grotto", 26, "up", 1.4, .6, 1.1, ("58c9ff", "b57bff"), {}), ("coral_soft", "grotto", 40, "up", 1.1, .6, 1.2, ("9ee7ff", "e59bff"), {}), ("coral_plate", "heart", 40, "side", 1.5, .8, 1.6, ("8f9bff", "c77dff", "6be3e0"), {}), ("coral_fan", "heart", 46, "up", 1.5, 1., 2.2, ("8f9bff", "ff8fd8", "6be3e0"), {})): grow(m, z, max(3, int(num * D)), kind, gap, a, b, t, None, **k)
for m, z, num, kind, gap, a, b, t, g in (
 ("glowcap", "glow", 260, "up", 1.0, .7, 2.4, ("5affc8", "7ae0ff", "b8ff6a"), 1), ("glowvine", "glow", 150, "roof", 1.2, .8, 1.8, ("7affb0", "7ae0ff"), 1), ("glowcap", "grotto", 26, "up", 1.8, .6, 1.4, ("7ae0ff", "b09aff"), 1), ("glowvine", "grotto", 26, "roof", 1.8, .6, 1.3, ("7ae0ff",), 1), ("glowcap", "heart", 110, "up", 1.8, 1., 2.8, ("7ae0ff", "ff9af0", "a8a0ff"), 1), ("glowvine", "heart", 150, "roof", 1.1, .9, 2.4, ("9ad8ff", "c8a8ff", "ffb0f0"), 1), ("glowcap", "vault", 12, "up", 1.4, .5, 1.1, ("ffd87a",), 1)): grow(m, z, max(3, int(num * D)), kind, gap, a, b, t, g)
CR = dict(frost=("7ad8ff", 1), opal=("8affa8", 1), star=("ff7ad0", 1), violet=("b888ff", 1))
for z, kind, num, a, b, cs in (("crystal", "up", 60, 2.2, 13., ("violet", "star", "frost", "violet")), ("crystal", "roof", 46, 2., 9., ("violet", "frost", "star")), ("crystal", "wall", 44, 1.8, 7., ("violet", "star", "frost")), ("grotto", "side", 14, 1.2, 3., ("frost",)), ("heart", "up", 34, 2., 10., ("frost", "star", "violet", "opal")), ("heart", "wall", 30, 2., 7., ("frost", "violet", "star")), ("vault", "side", 12, 1., 3., ("opal", "star"))):
    for p, n in scatter(max(3, int(num * D)), z, kind, 2.6, "crys", 1.4): c = str(rng.choice(cs)); s_ = float(a + (b - a) * rng.random() ** 2.2); FL.append(("crys_" + c, p, n, float(rng.uniform(0, 6.283)), s_, dict(violet="b98cff", star="ff86cf", frost="86d8ff", opal="8dffb8")[c], CR[c][0]))
for p, n in scatter(int(52 * D) + 3, "ember", "floor", 2.6, "crys", 1.2): k_ = float(1. + 2.6 * rng.random() ** 1.5); FL.append((f"magma_{int(rng.integers(3))}", p - np.array([0, .22 * k_, 0]), np.array([0, 1., 0]), float(rng.uniform(0, 6.283)), k_, "ffffff", None))
J["vents"] = [r3(p) for p, n in scatter(9, "ember", "floor", 4.5, "crys", 1.2)] + [r3(p) for p, n in scatter(5, "reef", "floor", 12, "crys", 1.2, soil="sand")]
def floor_at(p): return march(p, (0, -1, 0))
J["hearts"] = [dict(c="violet", p=r3(floor_at((-37, -28, 70)))), dict(c="green", p=r3(floor_at((38, -28, 71)))), dict(c="red", p=r3(floor_at((2, -48, 89))))]
say("things", {k: len(v) for k, v in J.items() if isinstance(v, list)}, "plants", len(FL))
# lava falls down the walls of the ember hall
falls = []
for a in (2.3, .75, -2.2, 1.5): d = np.array([np.cos(a), 0, np.sin(a)]); top = march((0, -42.5, 86), d); falls.append((top - d * .15, d))
J["falls"] = [dict(p=r3(p), d=r3(-d), b=LAVA) for p, d in falls]
# ---------------------------------------------------------------- light
hx = lambda h: np.array([int(h[i:i + 2], 16) / 255. for i in (0, 2, 4)]) ** 1.6
L = []
for m, p, n, yaw, s_, t, g in FL:
    if g is None: continue
    if m.startswith("crys"): L.append((p + n * (.6 + .16 * s_), hx(g), 5 + 1.1 * s_, .9 + .17 * s_))
    elif s_ > (2.0 if m == "glowcap" else 2.4): L.append((p + n * .7 * s_, hx(t), 3.5 + 1.6 * s_, .5 + .18 * s_))
GEM = dict(gold="ffcf4a", amber="ffa42a", frost="7ad8ff", opal="8affa8", ruby="ff5a4a", star="c88aff", moon="f0e8ff")
for o in J["ores"]:
    if o["t"] in GEM: L.append((np.array(o["p"]) + np.array(o["n"]) * .6, hx(GEM[o["t"]]), 3.0, .35))
for c in J["hearts"]: L.append((np.array(c["p"]) + [0, 1.4, 0], hx(dict(violet="c88aff", green="6affa0", red="ff7a4a")[c["c"]]), 9, 2.0))
for x, z in ((-13, 92), (11, 84), (2, 98), (-4, 77), (18, 95), (-6, 95), (7, 91), (4, 80), (15, 89)): L.append(((x, -53.6, z), (1., .30, .07), 19, 2.5))
for p, d in falls: L += [(p - d * 1.2 + [0, -2, 0], (1., .34, .08), 13, 2.2), (p - d * 1.4 + [0, -7, 0], (1., .34, .08), 13, 2.2)]
L += [((0, -14, 47), (.35, .75, 1.), 20, .9), ((-37, -24, 69), (.62, .36, 1.), 22, .8), ((37, -24, 69), (.25, .9, .75), 22, .7), ((0, -44, 86), (1., .42, .2), 26, .7), ((8, -44, -84), (.45, .55, 1.), 32, 1.3), ((8, -57, -84), (.8, .5, 1.), 22, 1.0), ((-66, -36, 88), (1., .75, .35), 11, 1.3)]
for a, b, r, n in TUNNELS[2:9]: L.append((np.array(a) * .5 + np.array(b) * .5, hx(dict(crystal="a890ff", glow="6af0d0", ember="ff8a5a", vault="ffd08a")[n]), 12, .7))
AMB = np.array([dict(grotto=(.10, .22, .30), crystal=(.20, .12, .34), glow=(.06, .22, .22), ember=(.26, .09, .07), vault=(.22, .15, .08), heart=(.14, .16, .36)).get(k, (0., 0., 0.)) for k in ZN])
def light(Q, n=None):
    lit = np.zeros((len(Q), 3), np.float32); tree = cKDTree(Q)
    for p, c, r, s_ in L:
        p = np.array(p, float); i = np.array(tree.query_ball_point(p, r), int)
        if not len(i): continue
        d = p - Q[i]; di = np.linalg.norm(d, axis=1); lam = np.clip((n[i] * d).sum(1) / np.maximum(di, .05) * .75 + .25, 0, 1) if n is not None else .62; st = Q[i] + (n[i] * .7 if n is not None else 0); vis = np.full(len(i), 9.)
        for t in np.linspace(0, .92, 12): vis = np.minimum(vis, samp(st + (p - st) * t))
        lit[i] += ((lam * np.clip(vis / .35 + 1, .06, 1) * (1 - di / r) ** 2 * s_)[:, None] * np.array(c)).astype(np.float32)
    return lit
lit = light(P, nv) + w @ AMB; ao = np.ones(len(P))
for t, k_ in ((.7, .30), (1.6, .35), (3.2, .30)): ao *= 1 - k_ * np.clip(1 - samp(P + nv * t) / (t * .8), 0, 1)
lit *= ao[:, None]; sk = sky(P + nv * .9) * (.55 + .45 * ao); lit = lit / (1 + lit.max(1, keepdims=True) * .22); say("light on", len(P), "points from", len(L), "lights")
VC = 2.5; vn_ = np.ceil((HI - LO) / VC).astype(int); q = np.stack(np.meshgrid(*[LO[i] + (np.arange(vn_[i]) + .5) * VC for i in range(3)], indexing="ij"), -1).reshape(-1, 3); vs = samp(q); wet = vs > .15; vl = np.zeros((len(q), 4), np.float32); vl[wet, :3] = light(q[wet]) + zones(q[wet]) @ AMB; vl[wet, 3] = sky(q[wet]); vl = vl.reshape(*vn_, 4); m_ = wet.reshape(vn_).astype(np.float32)
for _ in range(3): b_ = gaussian_filter(vl * m_[..., None], (.8, .8, .8, 0)); g_ = gaussian_filter(m_, .8); fill = (m_ < .5) & (g_ > .02); vl[fill] = (b_ / np.maximum(g_, 1e-4)[..., None])[fill]; m_[fill] = 1
vl[..., :3] = vl[..., :3] / (1 + vl[..., :3].max(-1, keepdims=True) * .22); np.sqrt(np.clip(vl / [2, 2, 2, 1], 0, 1)).__mul__(255).astype(np.uint8).transpose(1, 2, 0, 3)[:, :, :].tofile(OUT + "/light.rgba")   # layers = y, rows = z, columns = x
J["light"] = dict(lo=LO.tolist(), cell=VC, n=vn_.tolist()); say("light in the water")
# ---------------------------------------------------------------- write
CH = 24.; kk = np.floor((cen - LO) / CH).astype(int); key = kk[:, 0] * 10000 + kk[:, 1] * 100 + kk[:, 2]; heads_, blob = [], []
# rock: every facet has one colour and one step of light. sand stays soft.
tri = lambda a: a[T].reshape(-1, a.shape[1] if a.ndim > 1 else 1); st = sand[T].mean(1); soft_ = ss(.45, .75, st)[:, None]; fc, fl_, fs, fa = col[T].mean(1), lit[T].mean(1), sk[T].mean(1), ao[T].mean(1)
g_ = np.random.default_rng(8); band = np.sin(cen[:, 1] * 2.4 + map_coordinates(big, ((cen - LO) / V).T, order=1) * 1.2); fc = fc * (1 + .07 * np.sign(band) * (np.abs(band) > .25) + g_.normal(0, .045, len(fc)))[:, None] * (.86 + .22 * np.clip(fn[:, 1], -.6, 1))[:, None]
STEP = np.array([.06, .13, .22, .34, .50, .72, 1.0, 1.4]); m_ = fl_.max(1); q_ = STEP[np.abs(np.log(np.maximum(m_, .03))[:, None] - np.log(STEP)).argmin(1)]; fl_ = fl_ * (.75 * q_ + .25 * m_)[:, None] / np.maximum(m_, 1e-4)[:, None]
sm = lambda f_, v_: (f_[:, None, :] * (1 - soft_[:, None]) + v_[T] * soft_[:, None]).reshape(-1, f_.shape[1]); VC_ = sm(fc.clip(0, 1), col); VN_ = sm(fn, nv); VN_ /= np.linalg.norm(VN_, axis=1)[:, None]; crev = (ao[T] / np.maximum(fa, .2)[:, None]).clip(.72, 1.12).reshape(-1, 1); VL_ = sm(fl_, lit) * (1 + (crev - 1) * (1 - np.repeat(soft_, 3, 0)) * .8); VK_ = sm(fs[:, None], sk[:, None]) * (1 + (crev - 1) * (1 - np.repeat(soft_, 3, 0)) * .8); VS_ = np.repeat(ss(.25, .75, st), 3)[:, None] * (1 - np.repeat(soft_, 3, 0)) + tri(sand) * np.repeat(soft_, 3, 0)
C8 = (np.concatenate([np.sqrt(VC_.clip(0, 1)), VS_], 1).clip(0, 1) * 255).round().astype(np.uint8); L8 = (np.concatenate([np.sqrt(np.clip(VL_ / 2, 0, 1)), VK_.clip(0, 1)], 1) * 255).round().astype(np.uint8); PP = P[T].reshape(-1, 3)
for q_ in np.unique(key):
    t = np.flatnonzero(key == q_); ii = (t[:, None] * 3 + np.arange(3)).reshape(-1); dat = np.concatenate([np.round(PP[ii] * 1000), np.round(VN_[ii] * 100), C8[ii], L8[ii]], 1).astype(np.int64); _, u, inv = np.unique(dat, axis=0, return_index=True, return_inverse=True); u = ii[u]; heads_.append([len(u), len(t)]); blob += [PP[u].astype("<f4").tobytes(), VN_[u].astype("<f4").tobytes(), C8[u].tobytes(), L8[u].tobytes(), inv.reshape(-1, 3)[:, ::-1].astype("<i4").tobytes()]
print("points", sum(h[0] for h in heads_))
open(OUT + "/sea.bin", "wb").write(b"".join(blob)); J["chunks"] = heads_
FC = 32.; g = {}
for m, p, n, yaw, s_, t, _ in FL: g.setdefault((m, *np.floor((p - LO) / FC).astype(int)), []).append([*p, *n, yaw, s_, *[int(t[i:i + 2], 16) / 255. for i in (0, 2, 4)]])
J["flora"] = [[k[0], len(v)] for k, v in g.items()]; np.concatenate([np.array(v, "<f4") for v in g.values()]).tofile(OUT + "/flora.bin")
json.dump(J, open(ROOT + "/world/world.json", "w")); np.savez_compressed(OUT + "/field.npz", f=f[::2, ::2, ::2].astype(np.float16), lo=LO, v=V * 2)
say("chunks", len(heads_), "flora groups", len(g))
print("connected:", {r[0]: bool(samp(np.array(r[1], float))[0] > 0) for r in ROOMS})
