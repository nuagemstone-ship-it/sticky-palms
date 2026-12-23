"""Makes the whole world of Reefhaul: the sea, the island, and the caves inside it.      python tools/seagen.py   then   tools/bake.gd (ONLY=cave)
Same look as the caves of Molehaul: one smooth distance field, turned into big clean facets. Every facet gets ONE colour and ONE tone of light,
neighbours share a little light so the tones form calm patches, and a soft brush texture lies over it (scripts/cave.gdshader).
y = 0 is the surface of the sea, x east, z south, metres. f < 0 open, f > 0 rock."""
import numpy as np, json, sys, os, time
from scipy.ndimage import gaussian_filter, map_coordinates, label, shift, distance_transform_edt, binary_dilation
from scipy.spatial import cKDTree
import fast_simplification
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/tools/raw/world"; os.makedirs(OUT, exist_ok=True)
T0 = time.time(); say = lambda *a: print("[%5.1f]" % (time.time() - T0), *a, flush=True)
rng = np.random.default_rng(11); V = .6
LO = np.array([-112., -66., -112.]); HI = np.array([112., 22., 122.]); N = np.ceil((HI - LO) / V).astype(int)
ax = [(LO[i] + np.arange(N[i]) * V).astype(np.float32) for i in range(3)]; GX, GZ = np.meshgrid(ax[0], ax[2], indexing="ij")
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def noise2(s, seed): n = gaussian_filter(np.random.default_rng(seed).standard_normal(GX.shape).astype(np.float32), s / V, mode="wrap", truncate=3); return n / n.std()
def noise3(s, seed): n = gaussian_filter(np.random.default_rng(seed).standard_normal(N).astype(np.float32), s / V, mode="wrap", truncate=3); return n / n.std()
# ---------------------------------------------------------------- places. tones: light, mid, dark, grey (linear), then two ground colours
OPEN = dict(reef=((0, 0), 30, -12.0), meadow=((-62, 10), 36, -9.5), kelp=((-52, -62), 36, -22.), wreck=((66, -12), 34, -23.5), ruins=((8, -78), 36, -27.5))
SEATONE = dict(
 reef=([(.74, .40, .44), (.54, .27, .46), (.30, .17, .42), (.58, .46, .40)], (.92, .84, .74), (.82, .72, .64)), meadow=([(.66, .50, .36), (.48, .36, .36), (.30, .24, .34), (.54, .52, .46)], (.92, .86, .74), (.70, .72, .54)),
 kelp=([(.44, .46, .30), (.30, .36, .28), (.18, .25, .24), (.42, .42, .34)], (.62, .60, .38), (.42, .48, .30)), wreck=([(.40, .52, .60), (.28, .36, .52), (.18, .23, .40), (.58, .46, .34)], (.80, .74, .62), (.58, .58, .54)), ruins=([(.50, .50, .72), (.36, .34, .60), (.22, .21, .44), (.64, .54, .42)], (.82, .76, .66), (.58, .60, .58)))
ROOMS = [   # name, middle, radii, floor, water level, tones, ground, ground 2
 ("cove", (0, 2.5, 55), (18, 10, 17), .9, 0., [(.80, .47, .25), (.62, .34, .20), (.42, .20, .16), (.52, .44, .42)], (.84, .64, .38), (.70, .48, .29)),
 ("falls", (-42, -10, 70), (18, 11.5, 14), -19.5, -13.5, [(.50, .62, .62), (.34, .50, .54), (.22, .32, .42), (.62, .58, .50)], (.76, .70, .48), (.40, .56, .42)),
 ("glow", (42, -13.5, 72), (17, 11.5, 14.5), -21., -21.5, [(.30, .50, .52), (.22, .38, .46), (.16, .24, .38), (.36, .42, .44)], (.22, .52, .38), (.18, .38, .36)),
 ("crystal", (-34, -37.5, 94), (16, 13.5, 14), -48., -999, [(.58, .46, .72), (.42, .34, .62), (.27, .22, .46), (.48, .46, .58)], (.52, .44, .66), (.36, .36, .56)),
 ("ember", (10, -49.5, 91), (20, 11.5, 16), -58.5, -999, [(.50, .29, .28), (.36, .21, .25), (.24, .14, .21), (.45, .36, .38)], (.42, .27, .28), (.62, .31, .20)),
 ("vault", (-64, -32, 104), (6.5, 5, 6.5), -35.5, -999, [(.74, .54, .28), (.56, .36, .32), (.34, .20, .32), (.50, .42, .44)], (.74, .54, .30), (.52, .36, .34)),
 ("heart", (8, -44, -78), (24, 12.5, 20), -52.5, -53.2, [(.36, .44, .74), (.30, .28, .62), (.18, .16, .42), (.40, .44, .60)], (.40, .46, .74), (.34, .30, .60))]
TUNNELS = [   # from, to, radius, belongs to (sea = full of water)
 ((0, -9.5, 20), (0, -5.0, 43), 3.7, "sea"), ((5, 9, 58), (8, 25, 61), 3.5, "cove"),
 ((-13, 3.4, 62), (-20, 1.0, 66), 2.5, "falls"), ((-20, 1.0, 66), (-31, -7.4, 69), 2.5, "falls"), ((13, 3.4, 62), (20, 1.0, 66), 2.5, "glow"), ((20, 1.0, 66), (32, -9.0, 70), 2.5, "glow"),
 ((-46, -18, 60), (-66, -20, 50), 3.1, "sea"), ((-66, -20, 50), (-88, -15, 40), 3.3, "sea"), ((47, -26, 64), (64, -26, 52), 3.0, "sea"), ((64, -26, 52), (88, -17, 42), 3.3, "sea"),
 ((-52, -8.6, 78), (-58, -10.2, 84), 2.4, "crystal"), ((-58, -10.2, 84), (-61, -22, 90), 2.4, "crystal"), ((-61, -22, 90), (-46, -33, 93), 2.5, "crystal"), ((-22, -43, 94), (-7, -48, 92), 2.6, "ember"),
 ((50, -17.5, 82), (56, -30, 92), 2.5, "ember"), ((56, -30, 92), (42, -43, 95), 2.5, "ember"), ((42, -43, 95), (26, -49, 93), 2.5, "ember"),
 ((-42, -30, 99), (-60, -32, 104), 1.5, "vault"), ((8, -22, -78), (8, -36, -78), 3.0, "sea")]
POOLS = [("glow", (45, -21.5, 65), (8.5, 6.5, 6.5), -21.5), ("heart", (8, -53.4, -78), (9.5, 3.6, 8.5), -53.2), ("lava", (4, -59, 97), (7.5, 3, 5.5), -59.3), ("lava", (17, -59, 87), (6.5, 3, 5.), -59.3), ("lava", (6, -59, 83), (4., 2.6, 3.6), -59.3)]
LAVA_RUN = [((4, -59.6, 97), (6, -59.6, 83)), ((6, -59.6, 83), (17, -59.6, 87))]
LEVEL = {r[0]: r[4] for r in ROOMS}; SEAS = list(OPEN); ZN = SEAS + [r[0] for r in ROOMS]; R_ = {r[0]: r for r in ROOMS}
FLOOR = {**{k: v[2] for k, v in OPEN.items()}, **{r[0]: r[3] for r in ROOMS}}
# ---------------------------------------------------------------- the sea floor and the island
n20, n8, n3_ = noise2(13, 1), noise2(6, 2), noise2(2.6, 3)
W2 = {k: np.exp(-((GX - c[0]) ** 2 + (GZ - c[1]) ** 2) / (2 * (r * .62) ** 2)) for k, (c, r, _) in OPEN.items()}
tot = sum(W2.values()) + .06; H = (sum(W2[k] * OPEN[k][2] for k in OPEN) + .06 * -19) / tot + n20 * 1.7 + n8 * .55 + n3_ * .12
rim = np.maximum(np.abs(GX) / 110, np.maximum(-GZ / 119, GZ / 124)); H -= 34 * ss(.84, 1.0, rim) * (1 - ss(20, 45, GZ))
for (cx, cz), r, y in (((0, 0), 7., -12.4), ((8, -78), 13., -27.2)): k = 1 - ss(r * .8, r * 1.7, np.hypot(GX - cx, GZ - cz)); H = H * (1 - k) + (y + n8 * .08) * k
q = np.sqrt((GX / (88 + 5 * n8)) ** 2 + ((GZ - 80) / (48 + 3.5 * n20)) ** 2); island = 1 - ss(.80, 1.06, q); hill = lambda x, z, s, h: h * np.exp(-((GX - x) ** 2 + (GZ - z) ** 2) / (2 * s * s))
H = H * (1 - island) + (3.0 + n8 * 1.0 - 2.4 * ss(.35, .9, q) + hill(0, 60, 15, 15.5) + hill(-42, 72, 13, 5.5) + hill(42, 74, 13, 3.5)) * island; H = np.minimum(H, 19.5)
gate = np.exp(-(GX ** 2 / 70 + (GZ - 21) ** 2 / 80)); H = H * (1 - gate) + -14.2 * gate
rocky = np.clip(island * 1.3 + .9 * ss(.5, 1.6, n20 + .3 * n8) * (1 - W2["meadow"]), 0, 1); rocky *= 1 - np.clip(1.4 * np.exp(-((GX - 8) ** 2 + (GZ + 78) ** 2) / 260) + 1.4 * np.exp(-(GX ** 2 + GZ ** 2) / 120), 0, 1)
big, mid = noise3(3.0, 5), noise3(1.45, 6); X = ax[0][:, None, None]; Y = ax[1][None, :, None]; Z = ax[2][None, None, :]
layer = (np.abs(((Y + big * .7) / 1.6) % 1 - .5) * 2).astype(np.float32)   # soft rock layers, good to grab
f = np.empty(N, np.float32); f[:] = (H[:, None, :] - Y) * .8 + (big * 1.25 + mid * .8 + (layer - .5) * .45) * rocky[:, None, :]
def win(c, r): a = np.clip(np.floor((np.array(c) - r - LO) / V).astype(int), 0, N - 1); b = np.clip(np.ceil((np.array(c) + r - LO) / V).astype(int) + 1, 1, N); return tuple(slice(i, j) for i, j in zip(a, b))
def grid(w): return np.meshgrid(ax[0][w[0]], ax[1][w[1]], ax[2][w[2]], indexing="ij")
def seg(a, b, P): a = np.array(a, float); d = np.array(b, float) - a; t = np.clip(sum((P[i] - a[i]) * d[i] for i in range(3)) / (d @ d), 0, 1); return np.sqrt(sum((P[i] - a[i] - t * d[i]) ** 2 for i in range(3))), t
def solid(a, b, r0, r1, wob=.24, k=.35):   # tapered rock from a to b
    c = (np.array(a) + np.array(b)) / 2.; w = win(c, np.linalg.norm(np.array(b) - np.array(a)) / 2 + max(r0, r1) + 2.); d, t = seg(a, b, grid(w)); d = d - (r0 + (r1 - r0) * t) + mid[w] * wob; f[w] = -smin(-f[w], d.astype(np.float32), k)
def carve(w, d, k): f[w] = smin(f[w], d.astype(np.float32), k)
hgt = lambda x, z: float(map_coordinates(H, [[(x - LO[0]) / V], [(z - LO[2]) / V]], order=1)[0])
heads = []
for _ in range(900):
    if len(heads) >= 78: break
    a, d = rng.uniform(0, 2 * np.pi), 9.5 + 62 * rng.random(); x, z = np.cos(a) * d, np.sin(a) * d
    if z > 24 or np.hypot(x - 8, z + 78) < 18 or np.hypot(x - 66, z + 12) < 20 or np.hypot(x + 62, z - 10) < 26 or (abs(x) < 7 and z > 0) or any(np.hypot(x - q[0], z - q[1]) < q[2] + 2.6 for q in heads): continue
    heads.append((x, z, rng.uniform(1.6, 4.0)))
for x, z, r in heads: y = hgt(x, z); t = r * rng.uniform(.8, 1.8); solid((x, y - 1, z), (x + rng.normal(0, .6), min(y + t, -2.6), z + rng.normal(0, .6)), r, r * rng.uniform(.6, .95), .55, .9)
ARCH = (((21, 10), 5.2, .5, 1.5), ((-22, -15), 6.0, 2.2, 1.7), ((41, -34), 6.5, .9, 1.8), ((-30, 22), 4.6, 1.3, 1.3), ((-8, -40), 7.5, .1, 2.0), ((66, 24), 6.5, 1.8, 1.9))
for (x, z), R, yaw, r in ARCH:
    y = hgt(x, z); p = [np.array([x + np.cos(yaw) * R * np.cos(t), y - .5 + R * 1.05 * np.sin(t), z + np.sin(yaw) * R * np.cos(t)]) for t in np.linspace(-.1, np.pi + .1, 8)]; [solid(a, b, r * (1.25 if i in (0, 6) else 1.), r, .45) for i, (a, b) in enumerate(zip(p, p[1:]))]
for x, z, r, top in ((-36, -44, 4.2, -3.), (-66, -48, 3.6, -5.), (-46, -78, 4.4, -4.), (30, -52, 3.8, -9.), (90, -30, 4.5, 2.6), (46, 14, 4.2, 3.4), (-20, 14, 3., 1.8)): y = hgt(x, z); solid((x, y - 2, z), (x + 1, (y + top) / 2, z), r * 1.35, r * .8, .6); solid((x + 1, (y + top) / 2, z), (x, top, z + 1), r * .8, r * .85, .6)
say("sea floor")
# ---------------------------------------------------------------- the caves
for name, c, r, fl, *_ in ROOMS:
    w = win(c, np.array(r) + 4); P = grid(w); d = (np.sqrt(sum(((p - q_) / s) ** 2 for p, q_, s in zip(P, c, r))) - 1) * min(r); d = d + big[w] * .95 * (.75 if name == "cove" else 1) + mid[w] * .46 + (layer[w] - .5) * .5
    g = fl if name != "cove" else fl - 8.6 * (1 - ss(43.5, 51.5, P[2] + big[w] * .7)); carve(w, np.maximum(d, g + (.35 if name == "cove" else 1.) * (big[w] * .16 + mid[w] * .03) - P[1]), .9)
for a, b, r, name in TUNNELS: c = (np.array(a) + b) / 2.; w = win(c, np.linalg.norm(np.array(b) - a) / 2 + r + 3); d, _ = seg(a, b, grid(w)); carve(w, d - r + big[w] * .32 + mid[w] * .18 + (layer[w] - .5) * .26, .9)
for n_, c, r, lv in POOLS: w = win(c, max(r) + 2.); P = grid(w); d = (np.sqrt(sum(((p - q_) / s) ** 2 for p, q_, s in zip(P, c, r))) - 1) * min(r) + mid[w] * .14; carve(w, np.maximum(d, P[1] - (lv + 1.1)), .4)
for a, b in LAVA_RUN: w = win((np.array(a) + b) / 2., np.linalg.norm(np.array(b) - a) / 2 + 3); d, _ = seg(a, b, grid(w)); carve(w, d - 1.3 + mid[w] * .2, .4)
del layer
samp = lambda F, P: map_coordinates(F, ((np.atleast_2d(P) - LO) / V).T, order=1, mode="nearest")
def march(p, d, mx=45): p = np.array(p, float); d = np.array(d, float) / np.linalg.norm(d); t = np.arange(0, mx, .15); s = samp(f, p + t[:, None] * d); i = np.flatnonzero(s > 0); return p + d * (t[i[0]] if len(i) else mx)
def spot(name, k=.8): c, r = R_[name][1], R_[name][2]; a = rng.uniform(0, 2 * np.pi); q = np.sqrt(rng.uniform(.08, 1)) * k; return np.array([c[0] + np.cos(a) * r[0] * q, c[1], c[2] + np.sin(a) * r[2] * q])
keep = [(e, r + 1.6) for a, b, r, _ in TUNNELS for e in (a, b)] + [((0, 1, 61), 11.5), ((0, 0, 50), 5.), ((8, 0, -78), 6.)]
clear = lambda p, r: all(np.hypot(p[0] - k[0][0], p[2] - k[0][2]) > k[1] + r for k in keep)
feat = dict(cove=(0, 14, 0, 3), falls=(3, 16, 4, 5), glow=(5, 13, 2, 5), crystal=(7, 14, 2, 5), ember=(8, 12, 3, 7), heart=(6, 22, 5, 5))
for name, (up, down, cols, rocks) in feat.items():
    for kind, num in (("up", up), ("down", down), ("col", cols), ("rock", rocks)):
        done = 0
        for _ in range(num * 9):
            if done >= num: break
            p = spot(name, .95 if kind == "down" else .85); r = rng.uniform(.5, 1.1)
            if kind != "down" and not clear(p, r + .5): continue
            if kind == "down" and name == "cove" and np.hypot(p[0] - 5, p[2] - 59) < 5: continue
            if name == "heart" and np.hypot(p[0] - 8, p[2] + 78) < 6: continue
            g, t = march(p, (0, -1, 0)), march(p, (0, 1, 0)); h = t[1] - g[1]; lean = rng.normal(0, .35, 3) * [1, 0, 1]
            if h < 4 or h > 40: continue
            if kind == "up": solid(g - [0, .6, 0], g + [0, rng.uniform(1.4, min(5, h * .45)), 0] + lean, r * 1.25, .16)
            elif kind == "down": solid(t + [0, .6, 0], t - [0, rng.uniform(1.2, min(4.5, h * .36)), 0] + lean, r * .95, .12)
            elif kind == "col": solid(g - [0, .6, 0], t + [0, .6, 0] + lean * 2, r * 1.9, r * 1.3, .4)
            else: b = g + rng.normal(0, .8, 3) * [1, 0, 1]; solid(g + [0, .2, 0], b + [0, rng.uniform(.4, 1.4), 0], r * 1.5, r * 1.1, .4)
            done += 1
# stepping stones in the lake, shelves up the walls and bridges across, to climb out of anywhere
for x, z, r, top in ((-34, 68, 1.9, -12.9), (-39, 63, 1.6, -12.6), (-43, 74, 2.2, -12.4), (-50, 67, 1.7, -12.9), (-33, 76, 2.4, -12.2), (-52, 76, 2.6, -11.6), (-28.5, 70, 2.6, -10.8)): solid((x, -21, z), (x, top - .6, z), r * 1.35, r, .3)
def across(name, y, ang, r): c = np.array(R_[name][1], float); c[1] = y; d = np.array([np.cos(ang), 0, np.sin(ang)]); a, b = march(c, d), march(c, -d); solid(a + d * .6, (a + b) / 2 + [0, .9, 0], r * 1.25, r, .3); solid((a + b) / 2 + [0, .9, 0], b - d * .6, r, r * 1.25, .3)
for a in [("falls", -6.5, 1.9, .8), ("glow", -14.5, .5, .85), ("glow", -9.5, 2.1, .75), ("crystal", -43, .7, .85), ("crystal", -35.5, 2.3, .8), ("crystal", -30.5, 1.2, .7), ("ember", -52, .5, .9), ("ember", -47.5, 2.0, .85), ("heart", -46, 1.0, .9)]: across(*a)
for name, num, lo, hi in [("cove", 6, 3, 8), ("falls", 13, -12.6, -3), ("glow", 13, -19.5, -7), ("crystal", 15, -46, -28), ("ember", 10, -56, -43), ("heart", 12, -51, -38)]:
    for i in range(num):
        c = np.array(R_[name][1], float); c[1] = lo + (hi - lo) * (i + .5) / num; a = 2.4 * i + rng.uniform(-.3, .3); w_ = march(c, (np.cos(a), 0, np.sin(a)))
        if clear(w_, 0) or name == "cove": t = np.array([-np.sin(a), 0, np.cos(a)]); solid(w_ - t * 1.15, w_ + t * 1.15, .66, .52, .2)
FALLS = []
def fall(start, d, rise, out, lv, wide, lava=0): d = np.array(d, float); d /= np.linalg.norm(d); w_ = march(start, d); top = w_ - d * out + [0, rise, 0]; FALLS.append(dict(p=[round(float(x), 3) for x in top], b=lv, w=wide, d=[round(float(-x), 3) for x in d], lava=lava))
fall((-46, -5.5, 70), (-1, 0, -.12), 1.0, .3, -13.5, 3.6); fall((42, -12, 66), (.15, 0, -1), 1.2, .2, -21.5, 1.9); fall((-8, 5.0, 47), (-1, 0, -.35), .6, .2, 0., 1.5)
fall((4, -51, 98), (.05, 0, 1), 1.0, .25, -59.3, 2.8, 1); fall((18, -51, 86), (.9, 0, -.45), 1.0, .25, -59.3, 2.3, 1)
for q in FALLS:   # clear space in front, leave rock behind
    top = np.array(q["p"]); d = -np.array(q["d"]); lv, wide = q["b"], q["w"]; k = np.arange(0, top[1] - lv + .4, .45)
    for y in k: c = np.array([top[0], top[1] - y, top[2]]) - d * (.8 + .5 * np.sqrt(y / max(k[-1], 1))); r = wide * .58 + .6; w = win(c, r + 1); P = grid(w); carve(w, np.sqrt(sum((P[i] - c[i]) ** 2 for i in range(3))) - r, .3)
f = gaussian_filter(f, .72); lab, _ = label(f >= 0); bc = np.bincount(lab.ravel()); bc[0] = 0; loose_ = (f >= 0) & (lab != bc.argmax()); f[binary_dilation(loose_) & (lab != bc.argmax())] = -.35
lab, _ = label(f < 0); home = lab[tuple(np.round((np.array([0, -5, 0]) - LO) / V).astype(int))]; f[(f < 0) & (lab != home)] = .35; print("everything connected:", {r[0]: bool(samp(f, np.array(r[1], float) - [0, 1, 0])[0] < 0) for r in ROOMS}); del lab, loose_; f = gaussian_filter(f, .35)
say("rock")
# ---------------------------------------------------------------- water: which body of water (or air) every spot belongs to
st_ = 2; bx = [a[::st_] for a in ax]; B = np.zeros([len(a) for a in bx], np.uint8); PB = np.meshgrid(*bx, indexing="ij")
D2 = np.stack([((PB[0] - OPEN[k][0][0]) ** 2 + (PB[2] - OPEN[k][0][1]) ** 2) / OPEN[k][1] ** 2 for k in SEAS]); B[:] = D2.argmin(0); B[D2.min(0) > 1.3] = 255; del D2   # 255 = the open blue
for name, c, r, *_ in ROOMS: B[(np.sqrt(sum(((p - q_) / (s + (3.6 if name == 'cove' else 4.8 if name in ('falls', 'glow') else 6.5))) ** 2 for p, q_, s in zip(PB, c, r)))) < 1] = ZN.index(name)
core = np.zeros(B.shape, bool)
for name, c, r, *_ in ROOMS: core |= np.sqrt(sum(((p - q_) / (s + .3)) ** 2 for p, q_, s in zip(PB, c, r))) < 1
for a, b, r, name in TUNNELS:
    d, _ = seg(a, b, PB)
    if name != "sea": B[(d < r + 1.6) & ~core] = ZN.index(name)
B[(PB[1] > H[::st_, ::st_][:, None, :] - 1.5) & (B != ZN.index('cove')) & (B >= 5)] = 255
WET = np.zeros(B.shape, bool)   # sea water even inside the shape of a room: the shaft and the pillar of water in the Heart
WET |= (np.hypot(PB[0] - 8, PB[2] + 78) < 2.6 + V) & (PB[1] < -22) & (PB[1] > -58); B[WET] = 254   # 254 = the pillar
lvl = np.zeros(256); [lvl.__setitem__(ZN.index(r[0]), r[4]) for r in ROOMS]; F2 = f[::st_, ::st_, ::st_]; wet = (F2 < 0) & (PB[1] < lvl[B]); air = (F2 < 0) & ~wet
for ax_, nm in ((0, "x"), (2, "z")):
    s0, s1 = [slice(None)] * 3, [slice(None)] * 3; s0[ax_], s1[ax_] = slice(0, -1), slice(1, None); bad = np.argwhere((wet[tuple(s0)] & air[tuple(s1)]) | (air[tuple(s0)] & wet[tuple(s1)])); bad = [b for b in bad if B[tuple(b)] != 254 and B[tuple(b + np.eye(3, dtype=int)[ax_])] != 254]
    print("water standing next to air along", nm, len(bad), [[round(float(bx[i][b[i]]), 1) for i in range(3)] for b in bad[:: max(1, len(bad) // 6)]])
B.tofile(OUT + "/bodies.bin"); del PB, wet, air, F2, WET; say("water")
# ---------------------------------------------------------------- mesh: surface nets
f0 = f; f = f.copy(); f[[0, -1]] = 1; f[:, 0] = 1; f[:, :, [0, -1]] = 1
ins = f < 0; C = [ins[i:N[0] - 1 + i, j:N[1] - 1 + j, k:N[2] - 1 + k] for i in (0, 1) for j in (0, 1) for k in (0, 1)]; cnt = sum(c.astype(np.int8) for c in C); act = (cnt > 0) & (cnt < 8); ids = np.full(act.shape, -1, np.int32); ids[act] = np.arange(act.sum()); cells = np.argwhere(act)
P = np.zeros((len(cells), 3)); cn = np.zeros(len(cells)); cor = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
for a in cor:
    for b in cor:
        if sum(b) - sum(a) == 1 and all(y >= x for x, y in zip(a, b)): fa, fb = f[tuple((cells + a).T)], f[tuple((cells + b).T)]; m = (fa < 0) != (fb < 0); t = np.where(m, fa / np.where(m, fa - fb, 1), 0); P[m] += (np.array(a) + t[:, None] * (np.array(b) - np.array(a)))[m]; cn[m] += 1
P = LO + (cells + P / cn[:, None] + rng.uniform(-.10, .10, P.shape)) * V; T = []
for d in range(3):
    s, e = [slice(None)] * 3, [slice(None)] * 3; s[d] = slice(0, -1); e[d] = slice(1, None); ch = np.argwhere(ins[tuple(s)] != ins[tuple(e)]); u, v = [(1, 2), (2, 0), (0, 1)][d]; ch = ch[(ch[:, u] > 0) & (ch[:, v] > 0) & (ch[:, u] < N[u] - 1) & (ch[:, v] < N[v] - 1)]; eu, ev = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
    q = np.stack([ids[tuple(p.T)] for p in (ch - eu - ev, ch - ev, ch, ch - eu)], 1); o_ = ins[tuple(ch.T)]; q[o_] = q[o_][:, ::-1]
    def nn(a, b, c): m = np.cross(P[q[:, b]] - P[q[:, a]], P[q[:, c]] - P[q[:, a]]); return m / np.maximum(np.linalg.norm(m, axis=1), 1e-9)[:, None]
    alt = (nn(1, 2, 3) * nn(1, 3, 0)).sum(1) > (nn(0, 1, 2) * nn(0, 2, 3)).sum(1) + 1e-6; T += [q[~alt][:, [0, 1, 2]], q[~alt][:, [0, 2, 3]], q[alt][:, [1, 2, 3]], q[alt][:, [1, 3, 0]]]
del ins, C, cnt, act, ids; f = f0
T = np.concatenate(T); A = P[T]; n = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); ln = np.linalg.norm(n, axis=1); ok = ln > 1e-6; T, A, n = T[ok], A[ok], n[ok] / ln[ok][:, None]
if np.mean(samp(f, A.mean(1) + n * .3) < 0) < .5: T = T[:, ::-1]
mn, mx = P[T].min(1), P[T].max(1); edge = (mx[:, 0] < LO[0] + 1.3) | (mn[:, 0] > HI[0] - 1.9) | (mx[:, 2] < LO[2] + 1.3) | (mn[:, 2] > HI[2] - 1.9) | (mx[:, 1] < LO[1] + 1.3); T = T[~edge]
u_, T = np.unique(T, return_inverse=True); T = T.reshape(-1, 3); P = P[u_]; say("before clean-up", len(T), "triangles")
P, T = fast_simplification.simplify(P.astype(np.float32), T.astype(np.int32), target_count=int(os.environ.get("TRIS", "175000")), agg=4); P = P.astype(float)
key_ = np.round(P / .02).astype(int); _, fi, inv = np.unique(key_, axis=0, return_index=True, return_inverse=True); P = P[fi]; T = inv.reshape(-1)[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
def facets(): A = P[T]; n = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); ln = np.linalg.norm(n, axis=1); return A, n / np.maximum(ln, 1e-9)[:, None], ln
A, n, ln = facets(); T = T[ln > 2e-4]; A, n, ln = facets(); cen = A.mean(1); bad = (samp(f, cen + n * .3) + samp(f, cen + n * .12)) > (samp(f, cen - n * .3) + samp(f, cen - n * .12)); print('turned round:', int(bad.sum())); T[bad] = T[bad][:, ::-1]; A, n, ln = facets(); cen = A.mean(1)
print("triangles", len(A), "facing open", round(float(np.mean(samp(f, cen + n * .3) < 0)), 4), "mean size %.2f m2" % (ln.mean() / 2)); vn = np.zeros_like(P); [np.add.at(vn, T[:, i], n) for i in range(3)]; vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-9)[:, None]
# ---------------------------------------------------------------- how much sky every place sees: light spreads out as it sinks
S = np.zeros(N, np.float32); cur = np.ones((N[0], N[2]), np.float32); sun_ = (.30, .22)
for j in range(N[1] - 1, -1, -1): cur = shift(gaussian_filter(cur, .5), (-sun_[0], -sun_[1]), order=1, mode="nearest") * np.clip(-f[:, j] / .5 + .5, 0, 1); S[:, j] = cur
sky = lambda Q: samp(S, Q); SUN = np.array([.28, .93, .21]); SUN /= np.linalg.norm(SUN)
# ---------------------------------------------------------------- colours
def zones(Q):
    D = []; under = np.maximum(samp(H[:, None, :].repeat(2, 1), np.stack([Q[:, 0], np.full(len(Q), LO[1]), Q[:, 2]], 1)) - Q[:, 1] - 3.5, 0)
    for k in SEAS: c, r, fl = OPEN[k]; D.append(np.maximum(np.hypot(Q[:, 0] - c[0], Q[:, 2] - c[1]) - r * .55, 0) * .6 + under * 3)
    for name, c, r, *_ in ROOMS:
        d = np.maximum((np.sqrt(sum(((Q[:, i] - c[i]) / r[i]) ** 2 for i in range(3))) - 1) * min(r), 0)
        for a, b, R, n_ in TUNNELS:
            if n_ == name: d = np.minimum(d, np.maximum(seg(a, b, (Q[:, 0], Q[:, 1], Q[:, 2]))[0] - R, 0) + (1.5 if name != "cove" else 4))
        D.append(d)
    w = 1 / (np.stack(D, 1) + .5) ** 3; return w / w.sum(1, keepdims=True)
w = zones(cen); own = w.argmax(1); tones = np.array([SEATONE[k][0] for k in SEAS] + [r[5] for r in ROOMS]); g1 = w @ np.array([SEATONE[k][1] for k in SEAS] + [r[6] for r in ROOMS]); g2 = w @ np.array([SEATONE[k][2] for k in SEAS] + [r[7] for r in ROOMS])
n1, n2 = samp(big, cen), samp(mid, cen); n3 = rng.normal(0, 1, len(cen)); lay = np.sin(cen[:, 1] * 2.1 + n1 * 1.3) + .5 * np.sin(cen[:, 1] * 4.7 + n2)
mixw = np.stack([np.clip(.55 + .5 * n2 + .35 * lay, .02, None), np.full(len(cen), .9), np.clip(.35 - .55 * n2 + .3 * n3, .02, None), np.clip(.55 * n1 - .35, .0, None) * 1.6], 1); mixw = mixw ** 1.6; mixw /= mixw.sum(1, keepdims=True); rock = np.einsum("ir,rtc,it->ic", w, tones, mixw)
gm = np.clip(.5 + .9 * n2, 0, 1)[:, None]; insea = w[:, :5].sum(1) > .5; ground = g1 * gm + g2 * (1 - gm); flat = np.clip((n[:, 1] - np.where(insea, .62, .42)) / .3, 0, 1)
MOSS = np.array([.35, .5, .9, .2, .55, .12, .7, 1., .1, .1, .1, .35]); mossc_ = np.array([(.62, .34, .52), (.46, .60, .30), (.34, .50, .22), (.36, .54, .48), (.32, .56, .48), (.46, .52, .24), (.34, .56, .36), (.16, .54, .40), (.4, .4, .6), (.66, .30, .18), (.5, .4, .36), (.30, .60, .80)])
moss = np.clip(n2 * .9 + n1 * .5 - .55 + (n[:, 1] - .1) * .9, 0, 1) * (w @ MOSS); c0_, r0_ = np.array(R_['cove'][1]), np.array(R_['cove'][2]); land = (cen[:, 1] > .35) & (sky(cen + n * .8) > .30) & (insea | ((((cen - c0_) / (r0_ + .6)) ** 2).sum(1) > 1.0)); grass = np.clip((n[:, 1] - .55) / .2, 0, 1) * ss(1.2, 2.4, cen[:, 1] + .5 * n2) * land
k = np.maximum(flat * np.where(insea & ~land, ss(-.4, .4, -samp(np.repeat(rocky[:, None, :], 2, 1), np.stack([cen[:, 0], np.full(len(cen), LO[1]), cen[:, 2]], 1)) + .5 + .25 * n2), 1.), moss * .85)[:, None]; mossc = w @ mossc_
col = rock * (1 - k) + (ground * (1 - moss[:, None] * .7) + mossc * moss[:, None] * .7) * k; drock = np.array([(.74, .56, .36), (.60, .42, .28)])[(n2 > 0).astype(int)]; col = np.where(land[:, None], drock * (1 - .5 * k) + .5 * k * np.array([.88, .74, .48]), col); col = col * (1 - grass[:, None]) + np.array([.40, .62, .20]) * (1 + .12 * n2[:, None]) * grass[:, None]; col *= 1 + rng.normal(0, .035, (len(col), 1)); soft = np.maximum(k[:, 0], grass)
say("painted", {z: int((own == i).sum()) for i, z in enumerate(ZN)})
exec(open(os.path.dirname(os.path.abspath(__file__)) + "/seaprops.py").read())
