"""The Midnight Trench: a second world far below the Heart of the Sea.      python tools/trench.py   then   tools/bake.gd (ONLY=trench)
Same recipe as seagen.py (one distance field, big facets, one colour and one tone of light each), but its own volume, so nothing above it ever moves.
It also cuts the hole in the floor of the Heart of the Sea that leads down here."""
import numpy as np, json, os, time
from scipy.ndimage import gaussian_filter, map_coordinates, label, binary_dilation
from scipy.spatial import cKDTree
import fast_simplification
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/tools/raw/world"
T0 = time.time(); say = lambda *a: print("[%5.1f]" % (time.time() - T0), *a, flush=True)
rng = np.random.default_rng(23); V = .7
LO = np.array([-96., -135., -108.]); HI = np.array([84., -54.5, 112.]); N = np.ceil((HI - LO) / V).astype(int); ax = [(LO[i] + np.arange(N[i]) * V).astype(np.float32) for i in range(3)]
X, Y, Z = ax[0][:, None, None], ax[1][None, :, None], ax[2][None, None, :]; GX, GZ = np.meshgrid(ax[0], ax[2], indexing="ij")
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def noise3(s, seed): n = gaussian_filter(np.random.default_rng(seed).standard_normal(N).astype(np.float32), s / V, mode="wrap", truncate=3); return n / n.std()
# ---------------------------------------------------------------- places: middle, radii, floor, tones (light, mid, dark, grey), two ground colours
R_ = dict(
 star=((8, -90, -80), (24, 14, 22), -100, [(.44, .46, .78), (.30, .30, .62), (.17, .16, .42), (.46, .48, .66)], (.50, .56, .84), (.36, .38, .68)),
 bones=((-46, -98, -44), (28, 16, 23), -110, [(.50, .64, .72), (.32, .46, .58), (.19, .27, .41), (.58, .58, .56)], (.80, .84, .84), (.56, .66, .72)),
 vents=((40, -103, -34), (26, 18, 25), -117, [(.52, .32, .40), (.36, .21, .34), (.21, .13, .25), (.42, .36, .44)], (.44, .32, .40), (.68, .36, .24)),
 hollow=((0, -103, 4), (26, 16, 22), -115, [(.30, .52, .66), (.21, .37, .55), (.13, .22, .39), (.42, .50, .58)], (.50, .66, .74), (.34, .50, .62)),
 light=((-48, -98, 42), (28, 22, 28), -114, [(.32, .60, .56), (.21, .43, .48), (.12, .25, .35), (.48, .54, .48)], (.68, .76, .58), (.42, .60, .52)),
 dock=((54, -98, 36), (22, 14, 21), -108, [(.44, .52, .60), (.30, .37, .50), (.18, .22, .36), (.54, .50, .48)], (.66, .66, .62), (.48, .52, .56)),
 abyss=((6, -112, 78), (34, 18, 27), -127, [(.42, .30, .66), (.29, .19, .54), (.16, .10, .35), (.40, .36, .58)], (.44, .38, .72), (.30, .24, .56)),
 song=((-80, -100, 80), (9.5, 8, 9.5), -104.5, [(.74, .42, .66), (.54, .29, .58), (.31, .17, .42), (.58, .46, .60)], (.74, .52, .72), (.54, .38, .62)))
ZN = list(R_); PASS = [("star", "bones", 9, -2), ("star", "vents", 9, -3), ("star", "hollow", 8, 0), ("bones", "hollow", 8, 0), ("vents", "hollow", 8, 0), ("bones", "light", 9.5, 1), ("hollow", "light", 9, 0), ("hollow", "dock", 9, 0), ("vents", "dock", 9, 2), ("hollow", "abyss", 10, -3), ("light", "abyss", 9.5, -4), ("dock", "abyss", 9.5, -4)]
SHAFT = ((8, -56.4, -78), (8, -80, -78), 3.1); SONG = ((-66, -99.5, 64), (-76, -101, 76), 3.0); SUN = ((-68, -111.5, 33), (-86, -111.5, 31), 3.4)
big, mid = noise3(4.2, 5), noise3(1.7, 6); layer = (np.abs(((Y + big * .9) / 2.6) % 1 - .5) * 2).astype(np.float32)
def grid(w): return np.meshgrid(ax[0][w[0]], ax[1][w[1]], ax[2][w[2]], indexing="ij")
def win(c, r): a = np.clip(np.floor((np.array(c) - r - LO) / V).astype(int), 0, N - 1); b = np.clip(np.ceil((np.array(c) + r - LO) / V).astype(int) + 1, 1, N); return tuple(slice(i, j) for i, j in zip(a, b))
def seg(a, b, P): a = np.array(a, float); d = np.array(b, float) - a; t = np.clip(sum((P[i] - a[i]) * d[i] for i in range(3)) / (d @ d), 0, 1); return np.sqrt(sum((P[i] - a[i] - t * d[i]) ** 2 for i in range(3))), t
f = np.full(N, 30., np.float32); wsum = np.full(GX.shape, 1e-6); fl = np.zeros(GX.shape)
for k, (c, r, y, *_) in R_.items(): g = np.exp(-((GX - c[0]) ** 2 / (r[0] * .75) ** 2 + (GZ - c[2]) ** 2 / (r[2] * .75) ** 2)); wsum += g; fl += g * y
for a, b, r, dy in PASS: m = (np.array(R_[a][0]) + R_[b][0]) / 2; g = .5 * np.exp(-((GX - m[0]) ** 2 + (GZ - m[2]) ** 2) / (9. ** 2)); wsum += g; fl += g * ((R_[a][2] + R_[b][2]) / 2 + 2)
fl = gaussian_filter(fl / wsum, 2.); rough = (big * 1.25 + mid * .55 + (layer - .5) * 1.5).astype(np.float32)
for k, (c, r, y, *_) in R_.items(): w = win(c, np.array(r) + 7); P = grid(w); f[w] = smin(f[w], ((np.sqrt(sum(((p - q) / s) ** 2 for p, q, s in zip(P, c, r))) - 1) * min(r)).astype(np.float32), 4.)
for a, b, r, dy in PASS: p, q = np.array(R_[a][0], float) + [0, dy, 0], np.array(R_[b][0], float) + [0, dy, 0]; w = win((p + q) / 2, np.abs(p - q) / 2 + r + 6); d, _ = seg(p, q, grid(w)); f[w] = smin(f[w], (d - r).astype(np.float32), 5.)
f = np.maximum(f + rough, (fl[:, None, :] + big * .55 + mid * .16 - Y).astype(np.float32)); del rough
for a, b, r in (SHAFT, SONG, SUN): w = win((np.array(a) + b) / 2, np.linalg.norm(np.array(b) - a) / 2 + r + 3); d, _ = seg(a, b, grid(w)); f[w] = smin(f[w], (d - r + big[w] * .18 + mid[w] * .12).astype(np.float32), 1.2)
def solid(a, b, r0, r1, wob=.3, k=.6): c = (np.array(a, float) + b) / 2; w = win(c, np.linalg.norm(np.array(b, float) - a) / 2 + max(r0, r1) + 2.5); d, t = seg(a, b, grid(w)); f[w] = -smin(-f[w], (d - (r0 + (r1 - r0) * t) + mid[w] * wob).astype(np.float32), k)
samp = lambda F, P: map_coordinates(F, ((np.atleast_2d(P) - LO) / V).T, order=1, mode="nearest")
def march(p, d, mx=60): p = np.array(p, float); d = np.array(d, float) / np.linalg.norm(d); t = np.arange(0, mx, .15); s = samp(f, p + t[:, None] * d); i = np.flatnonzero(s > 0); return p + d * (t[i[0]] if len(i) else mx)
# where something is built nothing may grow. x, z, radius
SITE = dict(bell=(17, -70, 5.), plaza=(8, -79, 6.), tower=(-50, 46, 8.), whale=(0, 4, 11.), sub=(56, 38, 9.), giant=(6, 80, 9.), door=(-66.5, 64.5, 4.), sun=(-73.5, 32.4, 4.5), shells=(-58.5, 57., 5.), skull=(-46, -44, 9.))
SITE.update({f"m{i}": (x, z, 3.2) for i, (x, z) in enumerate(((-36, 34), (-34, 50), (-52, 60)))})
clear = lambda p, r: all(np.hypot(p[0] - s[0], p[2] - s[1]) > s[2] + r for s in SITE.values())
def spot(k, q=.85): c, r = R_[k][0], R_[k][1]; a = rng.uniform(0, 6.283); u = np.sqrt(rng.uniform(.05, 1)) * q; return np.array([c[0] + np.cos(a) * r[0] * u, c[1], c[2] + np.sin(a) * r[2] * u])
for k, (x, z, r) in SITE.items():   # level ground for the buildings
    if k in ("bell", "tower", "sub", "plaza", "sun", "shells") or k[0] == "m": g = march((x, -111 if k == "sun" else (-95 if k not in ("bell", "plaza") else -90), z), (0, -1, 0)); w = win(g, (r + 2, 5, r + 2)); P = grid(w); m = 1 - ss(r * .55, r * .95, np.hypot(P[0] - x, P[2] - z)); f[w] = f[w] * (1 - m) + (g[1] - P[1]).astype(np.float32) * .8 * m
G_ = {k: march((x, -95 if k != "sun" else -111, z), (0, -1, 0)) for k, (x, z, r) in SITE.items() if k in ("tower", "sun") or k[0] == "m"}; EYE = [G_["tower"] + [0, 16.4, 0]] + [G_[f"m{i}"] + [0, 1.9, 0] for i in range(3)] + [G_["sun"] + [1.2, 4.9, 0]]
def beamways():   # nothing may stand in the way of the light
    for a, b in zip(EYE, EYE[1:]): w = win((a + b) / 2, np.linalg.norm(b - a) / 2 + 3); d, _ = seg(a, b, grid(w)); f[w] = smin(f[w], (d - 1.25).astype(np.float32), .8)
for k, (up, down, cols, rocks, arch) in dict(star=(5, 9, 1, 4, 1), bones=(6, 8, 1, 4, 1), vents=(10, 6, 2, 5, 1), hollow=(6, 9, 2, 5, 1), light=(5, 8, 0, 6, 1), dock=(3, 6, 1, 4, 0), abyss=(12, 9, 3, 6, 2), song=(1, 4, 0, 1, 0)).items():
    for kind, num in (("up", up), ("down", down), ("col", cols), ("rock", rocks), ("arch", arch)):
        done = 0
        for _ in range(num * 14):
            if done >= num: break
            p = spot(k); r = rng.uniform(.8, 1.7)
            if kind != "down" and not clear(p, r + 1.): continue
            g, t = march(p, (0, -1, 0)), march(p, (0, 1, 0)); h = t[1] - g[1]; lean = rng.normal(0, .6, 3) * [1, 0, 1]
            if h < 6: continue
            if kind == "up": solid(g - [0, 1., 0], g + [0, rng.uniform(2.5, min(9, h * .5)), 0] + lean, r * 1.6, .25, .4)
            elif kind == "down": solid(t + [0, 1., 0], t - [0, rng.uniform(2., min(7.5, h * .36)), 0] + lean, r * 1.3, .2, .4)
            elif kind == "col": m = (g + t) / 2 + lean * 1.5; solid(g - [0, 1, 0], m, r * 2.6, r * 1.35, .6, 1.2); solid(m, t + [0, 1, 0], r * 1.35, r * 2.4, .6, 1.2)
            elif kind == "rock": solid(g + [0, .2, 0], g + [0, rng.uniform(.6, 2.2), 0] + lean, r * 1.9, r * 1.3, .6)
            else: R, yaw = rng.uniform(5.5, 8.), rng.uniform(0, 3.14); q = [g + np.array([np.cos(yaw) * R * np.cos(a), -.6 + R * 1.05 * np.sin(a), np.sin(yaw) * R * np.cos(a)]) for a in np.linspace(-.12, 3.26, 9)]; [solid(a, b, 1.5, 1.4, .5) for a, b in zip(q, q[1:])]
            done += 1
for k, y, ang, r in (("bones", -100, .6, 1.4), ("vents", -104, 2.1, 1.5), ("abyss", -113, .4, 1.7), ("dock", -94, 1.9, 1.2)):   # bridges from wall to wall
    c = np.array(R_[k][0], float); c[1] = y; d = np.array([np.cos(ang), 0, np.sin(ang)]); c += np.array([-d[2], 0, d[0]]) * R_[k][1][2] * .42; a, b = march(c, d), march(c, -d); m = (a + b) / 2 + [0, 1.6, 0]; solid(a + d, m, r * 1.5, r, .4); solid(m, b - d, r, r * 1.5, .4)
WAY = np.array([(4, -89, -72), (-20, -93, -62), (-42, -98, -42), (-50, -98, -18), (-48, -97, 6), (-33, -97, 28), (-30, -101, 52), (-14, -107, 70), (8, -110, 88), (28, -107, 74), (41, -100, 52), (44, -98, 26), (45, -99, 0), (38, -101, -28), (24, -95, -56)], float)
PATH = []   # the round trip of the whale and the best way for the submarine: kept free of rock
for i in range(len(WAY)):
    p0, p1, p2, p3 = (WAY[(i + q) % len(WAY)] for q in (-1, 0, 1, 2)); PATH += [.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3) for t in np.arange(0, 1, .25)]
PATH = np.array(PATH)
for a, b in zip(PATH, np.roll(PATH, -1, 0)): w = win((a + b) / 2, np.linalg.norm(b - a) / 2 + 9); d, _ = seg(a, b, grid(w)); f[w] = smin(f[w], (d - 5.6 + big[w] * .35).astype(np.float32), 1.6)
beamways(); f = gaussian_filter(f, .7); lab, _ = label(f >= 0); bc = np.bincount(lab.ravel()); bc[0] = 0; loose = (f >= 0) & (lab != bc.argmax()); f[binary_dilation(loose) & (lab != bc.argmax())] = -.4
lab, _ = label(f < 0); home = lab[tuple(np.round((np.array([8, -88, -78]) - LO) / V).astype(int))]; f[(f < 0) & (lab != home)] = .4; print("connected:", {k: bool(samp(f, np.array(v[0], float))[0] < 0) for k, v in R_.items()}, "shaft", bool(samp(f, [8., -60, -78])[0] < 0)); del lab, loose; f = gaussian_filter(f, .35); say("rock")
# ---------------------------------------------------------------- mesh: surface nets (as in seagen.py)
f0 = f; f = f.copy(); f[[0, -1]] = 1; f[:, 0] = 1; f[:, :, [0, -1]] = 1
ins = f < 0; C = [ins[i:N[0] - 1 + i, j:N[1] - 1 + j, k:N[2] - 1 + k] for i in (0, 1) for j in (0, 1) for k in (0, 1)]; cnt = sum(c.astype(np.int8) for c in C); act = (cnt > 0) & (cnt < 8); ids = np.full(act.shape, -1, np.int32); ids[act] = np.arange(act.sum()); cells = np.argwhere(act)
P = np.zeros((len(cells), 3)); cn = np.zeros(len(cells)); cor = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
for a in cor:
    for b in cor:
        if sum(b) - sum(a) == 1 and all(y >= x for x, y in zip(a, b)): fa, fb = f[tuple((cells + a).T)], f[tuple((cells + b).T)]; m = (fa < 0) != (fb < 0); t = np.where(m, fa / np.where(m, fa - fb, 1), 0); P[m] += (np.array(a) + t[:, None] * (np.array(b) - np.array(a)))[m]; cn[m] += 1
P = LO + (cells + P / cn[:, None] + rng.uniform(-.10, .10, P.shape)) * V; T = []
for d in range(3):
    s, e = [slice(None)] * 3, [slice(None)] * 3; s[d] = slice(0, -1); e[d] = slice(1, None); ch = np.argwhere(ins[tuple(s)] != ins[tuple(e)]); u, v = [(1, 2), (2, 0), (0, 1)][d]; ch = ch[(ch[:, u] > 0) & (ch[:, v] > 0) & (ch[:, u] < N[u] - 1) & (ch[:, v] < N[v] - 1)]; eu, ev = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
    q = np.stack([ids[tuple(p.T)] for p in (ch - eu - ev, ch - ev, ch, ch - eu)], 1); o_ = ins[tuple(ch.T)]; q[o_] = q[o_][:, ::-1]; T += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
del ins, C, cnt, act, ids; f = f0; T = np.concatenate(T); A = P[T]; n = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); ln = np.linalg.norm(n, axis=1); T = T[ln > 1e-6]; T = T[(P[T].max(1)[:, 1] < HI[1] - 2.2) & (P[T].min(1) > LO + 1.6).all(1)]
u_, T = np.unique(T, return_inverse=True); T = T.reshape(-1, 3); P = P[u_]; P, T = fast_simplification.simplify(P.astype(np.float32), T.astype(np.int32), target_count=int(os.environ.get("TRIS", "112000")), agg=4); P = P.astype(float)
_, fi, inv = np.unique(np.round(P / .02).astype(int), axis=0, return_index=True, return_inverse=True); P = P[fi]; T = inv.reshape(-1)[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
def facets(): A = P[T]; n = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); ln = np.linalg.norm(n, axis=1); return A, n / np.maximum(ln, 1e-9)[:, None], ln
A, n, ln = facets(); T = T[ln > 2e-4]; A, n, ln = facets(); cen = A.mean(1); bad = (samp(f, cen + n * .35) + samp(f, cen + n * .14)) > (samp(f, cen - n * .35) + samp(f, cen - n * .14)); T[bad] = T[bad][:, ::-1]; A, n, ln = facets(); cen = A.mean(1); vn = np.zeros_like(P); [np.add.at(vn, T[:, i], n) for i in range(3)]; vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-9)[:, None]; say("triangles", len(T), "turned", int(bad.sum()))
# ---------------------------------------------------------------- colours
def zones(Q): D = np.stack([np.maximum((np.sqrt(sum(((Q[:, i] - c[i]) / r[i]) ** 2 for i in range(3))) - 1) * min(r), 0) for c, r, *_ in R_.values()], 1); w = 1 / (D + .7) ** 3; return w / w.sum(1, keepdims=True)
w = zones(cen); own = w.argmax(1); TN = np.array([v[3] for v in R_.values()]); g1 = w @ np.array([v[4] for v in R_.values()]); g2 = w @ np.array([v[5] for v in R_.values()]); n1, n2 = samp(big, cen), samp(mid, cen); n3 = rng.normal(0, 1, len(cen)); lay = np.sin(cen[:, 1] * 1.5 + n1 * 1.3) + .5 * np.sin(cen[:, 1] * 3.3 + n2)
mw = np.stack([np.clip(.55 + .5 * n2 + .45 * lay, .02, None), np.full(len(cen), .9), np.clip(.35 - .55 * n2 + .3 * n3, .02, None), np.clip(.55 * n1 - .35, .0, None) * 1.6], 1) ** 1.6; mw /= mw.sum(1, keepdims=True); rock = np.einsum("ir,rtc,it->ic", w, TN, mw); gm = np.clip(.5 + .9 * n2, 0, 1)[:, None]; k = np.clip((n[:, 1] - .55) / .3, 0, 1)[:, None]
col = rock * (1 - k) + (g1 * gm + g2 * (1 - gm)) * k; col = np.clip(col * (1 + rng.normal(0, .04, (len(col), 1))), 0, 1); soft = k[:, 0]
# ---------------------------------------------------------------- what stands where
taken = np.zeros((0, 3)); Rd = lambda v: [round(float(x), 3) for x in v]
def take(p): global taken; taken = np.vstack([taken, np.array(p, float)[None]])
def pick(room, num, kind, gap, lift=.8, foot=0., site=True):
    m = own == ZN.index(room); c, r = R_[room][0], R_[room][1]; m &= (((cen - np.array(c)) / (np.array(r) + 3)) ** 2).sum(1) < 1.5; ny = n[:, 1]; h = cen[:, 1] - R_[room][2]
    m &= {"floor": ny > .84, "low": (ny > .86) & (h < 3), "wall": np.abs(ny) < .6, "roof": ny < -.6, "up": ny > .4, "side": (ny > -.2) & (ny < .75), "shelf": (ny > .5) & (h > 3)}[kind]; i_ = rng.permutation(np.flatnonzero(m)); out = []
    for i in i_:
        if len(out) >= num: break
        u = rng.random(3) + .15; p = A[i].T @ (u / u.sum())
        if (site and kind != "roof" and not clear(p, .4)) or (len(taken) and ((taken - p) ** 2).sum(1).min() < gap * gap) or samp(f, p + n[i] * lift)[0] > -.3: continue
        if foot:
            t = np.cross(n[i], [0, 1, 0] if abs(n[i][1]) < .9 else [1, 0, 0]); t /= np.linalg.norm(t); b = np.cross(n[i], t); s = samp(f, np.array([p + foot * (np.cos(a) * t + np.sin(a) * b) for a in np.arange(8) * .7854]))
            if s.min() < -.24 or s.max() > .5: continue
        take(p); out.append((p, n[i]))
    if len(out) < num: print("only", len(out), "of", num, room, kind)
    return out
J = {k: [] for k in ("ores", "digs", "rocks", "clams", "chests", "flora", "crystals", "worms", "smokers", "lamps", "fish", "sites")}
J["zones"] = {k: dict(c=list(v[0]), r=list(v[1]), floor=v[2]) for k, v in R_.items()}
for k, (x, z, r) in SITE.items(): g = march((x, -111 if k == "sun" else (-95 if k not in ("bell", "plaza") else -88), z), (0, -1, 0)); J["sites"].append(dict(k=k, p=Rd(g)))
J["sites"] = {s["k"]: s["p"] for s in J["sites"]}
J["smokers"] = [dict(p=Rd(p), s=round(float(rng.uniform(.8, 1.6)), 2), r=round(float(rng.uniform(0, 6.28)), 2)) for p, q in pick("vents", 13, "low", 5.0, 9., .6)] + [dict(p=Rd(p), s=round(float(rng.uniform(.7, 1.1)), 2), r=0.) for p, q in pick("abyss", 4, "low", 9., 8., .6)]
for room, o in dict(star=dict(aurora=2, opal=3, moon=1), bones=dict(moon=4, ruby=2, aurora=2), vents=dict(ruby=6, star=4, aurora=2), hollow=dict(star=2, opal=3, aurora=2), light=dict(moon=3, opal=3, aurora=2), dock=dict(gold=5, iron=4, star=2), abyss=dict(aurora=6, moon=4, star=4), song=dict(aurora=2)).items():
    for t_, num in o.items(): J["ores"] += [dict(t=t_, p=Rd(p), n=Rd(q), b=int(rng.random() < .6)) for p, q in pick(room, num, "side", 2.2, 1.7, .36) if samp(f, p + q * 1.0 + [0, .8, 0])[0] < -.5]
for room, num in dict(star=2, bones=3, vents=2, hollow=2, light=3, dock=2, abyss=4).items(): J["digs"] += [dict(p=Rd(p), z=room) for p, q in pick(room, num, "low", 5., 2., .6)]
for room, num in dict(star=1, bones=2, vents=1, hollow=1, light=1, dock=1, abyss=1).items(): J["rocks"] += [dict(p=Rd(p), z=room) for p, q in pick(room, num, "low", 5., 2., .6)]
for room, num in dict(bones=2, light=2, abyss=2).items(): J["clams"] += [dict(p=Rd(p), r=round(float(rng.uniform(0, 6.28)), 2), s=round(float(rng.uniform(1., 1.5)), 2)) for p, q in pick(room, num, "low", 4., 1.5, .5)]
for room, num in dict(bones=1, vents=1, dock=1, abyss=2, song=2).items(): J["chests"] += [dict(p=Rd(p), r=round(float(rng.uniform(0, 6.28)), 2), z=room) for p, q in pick(room, num, "floor", 3., 1.6, .6)]
for room, num in dict(star=70, bones=34, vents=14, hollow=56, light=30, dock=14, abyss=44, song=16).items(): J["worms"] += [dict(p=Rd(p), s=round(float(rng.uniform(.7, 1.9)), 2)) for p, q in pick(room, num, "roof", 1.0, 2.)]   # stars on the roof
for room, num, a, b in (("star", 17, 1.1, 3.2), ("bones", 9, .9, 2.2), ("hollow", 18, 1.1, 3.2), ("light", 13, 1., 2.6), ("dock", 7, .8, 1.8), ("abyss", 24, 1.3, 4.0), ("song", 3, .7, 1.1), ("vents", 4, .8, 1.4)): J["lamps"] += [dict(p=Rd(p), s=round(float(rng.uniform(a, b)), 2), r=round(float(rng.uniform(0, 6.28)), 2), k=int(rng.integers(3))) for p, q in pick(room, num, "floor", 3.2, 4.4, .4)]
for room, kind, num, a, b in (("star", "floor", 5, .8, 2.), ("vents", "floor", 5, .8, 1.8), ("abyss", "floor", 9, 1., 3.2), ("abyss", "roof", 8, 1., 2.6), ("song", "roof", 7, .7, 1.5), ("song", "floor", 5, .6, 1.2), ("hollow", "roof", 5, .8, 1.8)): J["crystals"] += [dict(p=Rd(p), n=Rd(q), s=round(float(rng.uniform(a, b)) * 1.5, 2), c=str(rng.choice(["frost", "violet", "star"] if room != "vents" else ["star"]))) for p, q in pick(room, num, kind, 2.4, 1.6)]
COL = dict(star=("8f8cff", "6ab0ff", "ff8ae0", "52dce0"), bones=("9ae8ff", "ffffff", "b8c8ff", "8af0d8"), vents=("ff6a4a", "ffa24a", "ff5a7a", "ffd060"), hollow=("5ad0ff", "7a9aff", "6affd8", "ff9ae0"), light=("6affc0", "b8ff8a", "5ae0d0", "ffe08a"), dock=("8ab8d8", "a8d0c0", "ffb46a"), abyss=("b06aff", "ff5ad0", "6a7aff", "5affe8"), song=("ff8ad8", "ffb0f0", "c08aff"))
for room, L_ in dict(star=dict(seapen=26, deepgrass=70, coral_soft=16, glowbell=20, coral_bubble=8, urchin=8), bones=dict(seapen=16, deepgrass=60, coral_fan=12, tubeworm=8, urchin=16, coral_rose=10), vents=dict(tubeworm=46, coral_bubble=12, sponge_barrel=8, urchin=8), hollow=dict(seapen=30, deepgrass=90, glowbell=26, coral_soft=20, coral_fan=14, anemone=12), light=dict(deepgrass=110, seapen=18, coral_branch=18, coral_fan=16, coral_table=5, anemone=16, sponge_tube=12), dock=dict(deepgrass=40, sponge_tube=10, coral_rose=10, tubeworm=8), abyss=dict(glowbell=44, seapen=34, tubeworm=16, coral_soft=22, coral_bubble=14, deepgrass=60, anemone=14), song=dict(glowbell=14, coral_bubble=8, coral_rose=6)).items():
    for m_, num in ((q_, int(v * 1.75)) for q_, v in L_.items()): J["flora"] += [dict(m=m_, p=Rd(p), n=Rd(q), s=round(float(rng.uniform(1.0, 2.6)) * (1.35 if room == "abyss" else 1.), 2), t=str(rng.choice(COL[room])), y=round(float(rng.uniform(0, 6.28)), 2)) for p, q in pick(room, num, "floor" if m_ in ("deepgrass", "seapen", "coral_table") else "up", .7 if m_ != "deepgrass" else .42, 1.2)]
J["path"] = [Rd(p) for p in PATH]; print("path: closest to rock %.1f m" % float((-samp(f, PATH)).min()))
say({k: len(v) for k, v in J.items() if isinstance(v, list)})
# ---------------------------------------------------------------- light
hx = lambda h: np.array([int(h[i:i + 2], 16) / 255. for i in (0, 2, 4)]) ** 1.6; L = []; LC = [(.25, .95, 1.), (.55, .6, 1.), (1., .5, .95)]
for q in J["lamps"]: L.append((np.array(q["p"]) + [0, 2.3 * q["s"], 0], LC[q["k"]], 8 + 6 * q["s"], 1.7 + .60 * q["s"]))
for q in J["smokers"]: L.append((np.array(q["p"]) + [0, 1.2, 0], (1., .42, .14), 11 + 5 * q["s"], 3.0)); L.append((np.array(q["p"]) + [0, 5.5 * q["s"], 0], (1., .5, .25), 9, .8))
CRY = dict(frost=(.45, .8, 1), star=(1, .5, .88), violet=(.72, .5, 1.))
for c in J["crystals"]: L.append((np.array(c["p"]) + np.array(c["n"]) * (.6 + .6 * c["s"]), CRY[c["c"]], 6 + 4 * c["s"], 1.6 + .40 * c["s"]))
for o in J["ores"]: L.append((np.array(o["p"]) + np.array(o["n"]) * .7, dict(aurora=(.4, 1., .85), moon=(.9, .9, 1), star=(.66, .4, 1), ruby=(1, .35, .3), opal=(.5, 1, .6)).get(o["t"], (.8, .8, .7)), 4.0 if o["t"] == "aurora" else 2.6, .7 if o["t"] == "aurora" else .25))
wm = np.array([q["p"] for q in J["worms"]]); L += [(p + np.array([0, -1.2, 0]), (.45, .85, 1.), 9, 1.0) for p in wm]
FL = [q for q in J["flora"] if q["m"] in ("glowbell", "seapen", "tubeworm")]; L += [(np.array(q["p"]) + np.array(q["n"]) * .5 * q["s"], tuple(hx(q["t"])), 4.2, .95) for q in FL]
S_ = J["sites"]; L += [(np.array(S_["tower"]) + [0, 17, 0], (1., .92, .62), 34, 3.4), (np.array(S_["tower"]) + [6, 3, -6], (1., .85, .55), 14, 1.6), (np.array(S_["sun"]) + [-10, 2.0, -1], (1., .80, .42), 13, 4.2), (np.array(S_["shells"]) + [0, 3., 0], (1., .6, .95), 13, 1.8), (np.array(S_["bell"]) + [0, 3.4, 0], (1., .78, .42), 15, 2.4), (np.array(S_["sub"]) + [0, 7, 0], (1., .80, .46), 22, 2.8), (np.array(S_["sub"]) + [-8, 4, 6], (1., .75, .4), 13, 1.6), (np.array([0., -92, 4]), (.4, .8, 1.), 34, 1.9), (np.array([8., -70, -78]), (.45, .75, 1.), 22, 1.6), (np.array([8., -61, -78]), (.45, .75, 1.), 14, 1.4)]
AMB = np.array([dict(star=(.34, .38, .62), bones=(.36, .48, .56), vents=(.42, .28, .34), hollow=(.30, .44, .58), light=(.32, .50, .50), dock=(.42, .46, .52), abyss=(.30, .24, .52), song=(.48, .34, .52))[k] for k in ZN]) * 1.12
def light(P_, N_=None, off=.35):
    lit = np.zeros_like(P_); tree = cKDTree(P_)
    for p, c, r, s_ in L:
        p = np.array(p, float); i = np.array(tree.query_ball_point(p, r), int)
        if not len(i): continue
        d = p - P_[i]; di = np.linalg.norm(d, axis=1)[:, None]; lam = np.clip((N_[i] * d / np.maximum(di, .05)).sum(1) * .75 + .25, 0, 1) if N_ is not None else np.full(len(i), .62); st = P_[i] + (FN[i] * off if N_ is not None else 0); vis = np.zeros(len(i))
        for t in np.linspace(0, .94, 10): vis = np.maximum(vis, samp(f, st + (p - st) * t))
        lit[i] += (lam * np.clip(1 - vis / .4, .05, 1) * (1 - di[:, 0] / r) ** 2 * s_)[:, None] * np.array(c)
    return lit
squash = lambda lit: (lambda mx: lit * 1.75 * (1 - np.exp(-mx / 1.75)) / mx)(np.maximum(lit.max(1, keepdims=True), 1e-6))
Q = (A * .6 + cen[:, None] * .4).reshape(-1, 3); FN = n.repeat(3, 0); QN = n.repeat(3, 0) * .72 + vn[T].reshape(-1, 3) * .38; QN /= np.linalg.norm(QN, axis=1)[:, None]; lit = light(Q, QN); ao = np.ones(len(Q))
for t, k_ in ((.5, .35), (1.4, .4), (3.4, .40)): ao *= 1 - k_ * np.clip(1 + samp(f, Q + FN * t) / (t * .8), 0, 1)
lit = ((lit + w.repeat(3, 0) @ AMB) * ao[:, None]).reshape(-1, 3, 3).mean(1); lit = squash(lit); E2 = np.sort(np.concatenate([T[:, [1, 2]], T[:, [2, 0]], T[:, [0, 1]]]), 1); fa_ = np.tile(np.arange(len(T)), 3); o_ = np.lexsort((E2[:, 1], E2[:, 0])); same_ = (E2[o_][1:] == E2[o_][:-1]).all(1); pa, pb = fa_[o_][:-1][same_], fa_[o_][1:][same_]
for _ in range(2): acc = lit.copy(); c_ = np.ones(len(T)); np.add.at(acc, pa, lit[pb]); np.add.at(acc, pb, lit[pa]); np.add.at(c_, pa, 1); np.add.at(c_, pb, 1); lit = .45 * lit + .55 * acc / c_[:, None]
v_ = lit.max(1); LV = np.array([.17, .27, .40, .57, .78, 1.04, 1.36]); q = LV[np.abs(np.log(np.maximum(v_, .02))[:, None] - np.log(LV)).argmin(1)]; tone = (.8 * q + .2 * v_) * 1.06; emi = col * lit / np.maximum(v_, 1e-6)[:, None] * tone[:, None]; say("light from", len(L), "lights")
for k_ in ("flora", "crystals", "lamps", "smokers"):
    if J[k_]:
        p = np.array([q["p"] for q in J[k_]], float) + (np.array([q["n"] for q in J[k_]], float) * .5 if "n" in J[k_][0] else [0, .8, 0]); l = squash(light(p) * 1.15 + zones(p) @ AMB * 1.25)
        for q, c in zip(J[k_], l): q["l"] = [round(float(x), 2) for x in c]
# ---------------------------------------------------------------- write, and open the floor above
C3 = lambda a: a.repeat(3, 0); Q = A.reshape(-1, 3); key = np.floor((cen - LO) / 18).astype(int); ks = key[:, 0] * 10000 + key[:, 1] * 100 + key[:, 2]; heads, blob = [], []
for kk in np.unique(ks): g_ = ks == kk; m = np.repeat(g_, 3); heads.append([int(m.sum())] + Rd(LO + key[g_][0] * 18) + [["trench"] + (["heart"] if cen[g_][:, 1].max() > -80 and np.hypot(cen[g_][:, 0] - 8, cen[g_][:, 2] + 78).min() < 6 else [])]); blob.append(np.concatenate([Q[m], C3(n)[m], np.sqrt(C3(col)[m]), C3(soft)[m][:, None], C3(emi)[m], np.zeros((int(m.sum()), 1))], 1).astype("<f4").tobytes())
open(f"{OUT}/trench.bin", "wb").write(b"".join(blob)); json.dump(heads, open(f"{OUT}/trench_chunks.json", "w")); json.dump(J, open(f"{ROOT}/cave/trench.json", "w"))
hd = json.load(open(f"{OUT}/cave_chunks.json")); src = OUT + "/cave_whole.bin"
if not os.path.exists(src): os.rename(OUT + "/cave.bin", src); json.dump(hd, open(OUT + "/cave_whole.json", "w"))
hd = json.load(open(OUT + "/cave_whole.json")); d = np.fromfile(src, "<f4").reshape(-1, 14); o = 0; keep = []; hs = []; rim = []
for h in hd:
    b = d[o:o + h[0]]; o += h[0]; t = b.reshape(-1, 3, 14); c = t[:, :, :3].mean(1); cut = (np.hypot(c[:, 0] - 8, c[:, 2] + 78) < 3.1) & (c[:, 1] < -54) & (c[:, 1] > -62); rim += list(c[cut][:, 1]); t = t[~cut]; keep.append(t.reshape(-1, 14)); hs.append([len(t) * 3] + h[1:])
np.concatenate(keep).astype("<f4").tofile(OUT + "/cave.bin"); json.dump(hs, open(OUT + "/cave_chunks.json", "w")); J["hole"] = [8., round(float(np.median(rim)), 2) if rim else -57., -78.]; json.dump(J, open(f"{ROOT}/cave/trench.json", "w")); say("hole at", J["hole"], "facets cut", len(rim), "chunks", len(heads), "sites", J["sites"])
# ---------------------------------------------------------------- the paper map of the trench (hangs at both diving bells)
from PIL import Image, ImageDraw, ImageFont; import io
from scipy.ndimage import zoom
from fontTools.ttLib import TTFont
W_, H_ = 900, int(900 * (HI[2] - LO[2]) / (HI[0] - LO[0])); w_ = f < 0; big_, n_ = label(w_); w_ = big_ == np.argmax(np.bincount(big_.ravel())[1:]) + 1; w_[:, ax[1] > -72] = False
open_ = w_.sum(1) * V; low = np.where(w_.any(1), ax[1][np.argmax(w_, 1)], -66.); sm = lambda a, s: gaussian_filter(zoom(a.astype(np.float32), (W_ / a.shape[0], H_ / a.shape[1]), order=1), s).T
op = sm(np.clip(open_ / 3, 0, 1), 2.5); deep_ = sm(low, 3.0); inside = op > .5; t_ = np.clip((deep_ + 128) / 34, 0, 1); bands = np.floor(t_ * 9) / 9
img = np.array([58, 62, 116.]) + (np.array([132, 176, 190.]) - np.array([58, 62, 116.])) * bands[..., None] ** 1.1; gz, gx = np.gradient(deep_); img *= np.clip(1 + (gx + gz) * .9, .72, 1.25)[..., None]
e_ = (np.abs(np.diff(bands, axis=0, prepend=bands[:1])) + np.abs(np.diff(bands, axis=1, prepend=bands[:, :1]))) > 0; img[e_] *= .84; rock_ = np.array([196, 166, 122.]) * np.clip(.80 + .5 * op, .8, 1.02)[..., None]; img = np.where(inside[..., None], img, rock_)
rim_ = gaussian_filter(inside.astype(np.float32), 1.6); img = np.where(((rim_ > .12) & (rim_ < .88))[..., None], np.array([74, 44, 34.]), img); g_ = np.random.default_rng(4); pap = gaussian_filter(g_.standard_normal((H_, W_)), 24); pap /= pap.std(); fib = gaussian_filter(g_.standard_normal((H_, W_)), 1.1); img *= (1 + .035 * pap + .06 * fib)[..., None]
yy_, xx_ = np.mgrid[0:H_, 0:W_]; d_ = np.minimum(np.minimum(xx_, W_ - xx_), np.minimum(yy_, H_ - yy_)); img = np.where((d_ < 14 + 5 * pap)[..., None], np.array([222, 190, 134.]) * (1 + .03 * pap[..., None]), img)
im = Image.fromarray(img.clip(0, 255).astype(np.uint8)); d = ImageDraw.Draw(im); px = lambda x, z: ((x - LO[0]) / (HI[0] - LO[0]) * W_, (z - LO[2]) / (HI[2] - LO[2]) * H_); b_ = io.BytesIO(); f_ = TTFont(ROOT + "/fonts/lilita.woff2"); f_.flavor = None; f_.save(b_); font = lambda s: ImageFont.truetype(io.BytesIO(b_.getvalue()), s)
def word(t, x, z, s=34): d.multiline_text(px(x, z), t, font=font(s), fill=(70, 44, 30), anchor="mm", align="center", stroke_width=5, stroke_fill=(238, 220, 178), spacing=0)
for t, x, z in (("The Star\nRoof", 6, -88), ("Bone Garden", -46, -52), ("The Chimneys", 42, -40), ("Whale Hollow", 0, -8), ("Drowned\nLighthouse", -46, 24), ("The Old Dock", 55, 24), ("The Abyss", 8, 86), ("Singing\nCave", -80, 92)): word(t, x, z)
INKC = (80, 50, 34); c = px(*np.array(J["sites"]["tower"])[[0, 2]]); d.polygon([(c[0] - 9, c[1] + 18), (c[0] + 9, c[1] + 18), (c[0] + 6, c[1] - 22), (c[0] - 6, c[1] - 22)], fill=(200, 70, 56), outline=INKC, width=3); d.ellipse([c[0] - 9, c[1] - 36, c[0] + 9, c[1] - 18], fill=(255, 226, 130), outline=INKC, width=3)
c = px(*np.array(J["sites"]["bell"])[[0, 2]]); d.pieslice([c[0] - 17, c[1] - 20, c[0] + 17, c[1] + 20], 180, 360, fill=(232, 160, 60), outline=INKC, width=4); d.rectangle([c[0] - 17, c[1], c[0] + 17, c[1] + 11], fill=(232, 160, 60), outline=INKC, width=4)
c = px(*np.array(J["sites"]["sub"])[[0, 2]]); d.ellipse([c[0] - 24, c[1] - 11, c[0] + 24, c[1] + 11], fill=(214, 72, 52), outline=INKC, width=4); d.rectangle([c[0] - 7, c[1] - 20, c[0] + 7, c[1] - 9], fill=(214, 72, 52), outline=INKC, width=3)
c = px(-46, -36); d.arc([c[0] - 22, c[1] - 12, c[0] + 22, c[1] + 22], 200, 340, fill=(238, 226, 196), width=6)
im.save(ROOT + "/cave/map_trench.png"); print("map", im.size)
