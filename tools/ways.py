"""Where people can walk: python tools/ways.py   (after tools/citygen.py). Looks at everything solid at body height, keeps a shoulder's width away from it and
cuts the free ground into rectangles that touch each other exactly. The game finds every path on them (people, cops)."""
import numpy as np, cv2, json, os, sys, subprocess, ctypes, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/tools/raw/city"; sys.path.insert(0, ROOT + "/tools/city")
j = json.load(open(OUT + "/city.json")); S = np.fromfile(OUT + "/solids.bin", "<f4").reshape(-1, 10); AX, SZ = j["ax"], j["sz"]; HR = 3.0; C = .1; X0, Z0, X1, Z1 = -125., -106., 125., 110.; W, H = round((X1 - X0) / C), round((Z1 - Z0) / C)
def beach_y(x, z): t = (z - 53) / 27; return -1.62 - 1.02 * np.clip(t, 0, 1) ** 1.15 - np.clip(z - 80, 0, 40) * .16 + (.10 * np.sin(x * .31 + z * .2) + .07 * np.sin(x * .83 - z * .37)) * np.clip((z - 53) / 5, 0, 1) * np.clip((84 - z) / 8, .2, 1)
xs = X0 + (np.arange(W) + .5) * C; zs = Z0 + (np.arange(H) + .5) * C; GX, GZ = np.meshgrid(xs, zs); rng = lambda a, b, o: slice(max(0, int(round((a - o) / C))), max(0, int(round((b - o) / C))))
def rect(m, a, b, c, d, v): m[rng(b, d, Z0), rng(a, c, X0)] = v
STAIRS = [-92, -58, -24, 10, 66, 94]
def surface(x, z, beach):
    """Height of the ground, used for the corners too."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    if not beach: return np.full(np.broadcast(x, z).shape, .05)
    y = beach_y(x, z)
    for s in STAIRS: on = (np.abs(x - s) < 1.51) & (z < 56.1); y = np.where(on, np.clip((z - 52.97) / 3.06, 0, 1) * beach_y(s, 56.2), y)
    return y
# ---------- free ground ----------
free = [np.zeros((H, W), np.uint8) for _ in (0, 1)]; a, b, c, d = j["land"]; rect(free[0], a + .1, b + .1, c - .1, d, 1); [rect(free[0], *q, 1) for q in j["walkways"]]; [rect(free[0], *p["r"], 0) for p in j["pools"]]; [rect(free[0], h[0] - .62, h[1] - .62, h[0] + .62, h[1] + .62, 0) for h in j["holes"]]
free[1][(GZ > 53.0) & (surface(GX, GZ, True) > -2.72) & (np.abs(GX) < 108)] = 1; free[1][(GZ < 53.3) & (np.min([np.abs(GX - s) for s in STAIRS], 0) > 1.45)] = 0
SURF = [surface(GX, GZ, False), surface(GX, GZ, True)]
def quat(q): x, y, z, w = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
K = np.array([[a, b, c] for a in (-.5, .5) for b in (-.5, .5) for c in (-.5, .5)])
def block(mid, size, R):
    P = np.array(mid) + (K * size) @ R.T; y0, y1 = P[:, 1].min(), P[:, 1].max()
    if y1 < -2.6 or y0 > 1.3: return
    h = cv2.convexHull(((P[:, [0, 2]] - [X0, Z0]) / C).astype(np.float32)); lo = np.floor(h.min(0)[0]).astype(int) - 1; hi = np.ceil(h.max(0)[0]).astype(int) + 2; lo = np.maximum(lo, 0); hi = np.minimum(hi, [W, H])
    if (hi <= lo).any(): return
    m = np.zeros((hi[1] - lo[1], hi[0] - lo[0]), np.uint8); cv2.fillPoly(m, [np.round((h - lo - .5) * 16).astype(np.int32)], 1, cv2.LINE_8, 4); sl = (slice(lo[1], hi[1]), slice(lo[0], hi[0]))
    for k in (0, 1): s = SURF[k][sl]; free[k][sl][(m > 0) & (y1 > s + .36) & (y0 < s + 1.12)] = 0
o = 0
for k, n in j["solids"].items():
    if k not in ("ground", "drain"): [block(q[:3], q[3:6], quat(q[6:])) for q in S[o:o + n]]
    o += n
ry = lambda t: np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
for q in j["parked"]: L = (2.74, 3.02, 3.02)[int(q["k"])]; block((q["p"][0], q["p"][1] + .5, q["p"][2]), (1.34, .8, L), ry(q["r"]))
for q in j["doors"] + [dict(p_, pane=1) for p_ in j["panes"]]:   # shop windows, and the doors of places that aren't open yet
    if "pane" in q or q["at"] not in j["rooms"]: block((q["p"][0], q["p"][1] + q["h"] / 2, q["p"][2]), (q["w"] + .2, q["h"], .2), ry(q["r"]))
ker = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)); free = [1 - cv2.dilate(1 - f, ker, borderType=cv2.BORDER_CONSTANT, borderValue=1) for f in free]; free[1][(GZ < 53.35)] = ((np.min([np.abs(GX - s) for s in STAIRS], 0) < 1.3) & (GZ > 53.0))[GZ < 53.35]
free[0][rng(52.6, 53.0, Z0)] |= (np.min([np.abs(GX - s) for s in STAIRS], 0) < 1.3).astype(np.uint8)[rng(52.6, 53.0, Z0)]
def gate(x, z, along_x):   # a doorway people fit through although their shoulders nearly touch the frame
    s_ = lambda v, o, r, f: f((v + r - o) / .2) * .2 + o; q = (s_(x, X0, -.21, np.floor), z - .8, s_(x, X0, .21, np.ceil), z + .8) if along_x else (x - .8, s_(z, Z0, -.21, np.floor), x + .8, s_(z, Z0, .21, np.ceil)); rect(free[0], *q, 1)
[gate(q["p"][0], q["p"][2], abs(np.cos(q["r"])) > .5) for q in j["doors"] if q["at"] in j["rooms"]]; [gate(*q, True) for q in ((-11.8, -19.0), (8.2, -65.6), (7.35, -68.0))]   # front doors, the back room of the store, the way to the cells and the open cell
road = np.zeros((H, W), bool); [rect(road, x - HR, SZ[0] - HR, x + HR, SZ[-1] + HR, True) for x in AX]; [rect(road, AX[0] - HR, z - HR, AX[-1] + HR, z + HR, True) for z in SZ]
for i, x in enumerate(AX):
    for k, z in enumerate(SZ):
        for g in (-1, 1):
            if 0 <= k + g < len(SZ): rect(road, x - HR, *sorted((z + g * 3.4, z + g * 5.2))[:1], x + HR, sorted((z + g * 3.4, z + g * 5.2))[1], False)
            if 0 <= i + g < len(AX): u = sorted((x + g * 3.4, x + g * 5.2)); rect(road, u[0], z - HR, u[1], z + HR, False)
# ---------- cut into rectangles ----------
src = r'''
#include <string.h>
#include <stdlib.h>
/* biggest rectangle of one kind first, tile by tile */
int cut(unsigned char *m, int w, int h, int tile, int *out, int max) {
  int n = 0; int *up = malloc(sizeof(int) * (tile + 1)), *st = malloc(sizeof(int) * (tile + 2));
  for (int ty = 0; ty < h; ty += tile) for (int tx = 0; tx < w; tx += tile) { int tw = tx + tile > w ? w - tx : tile, th = ty + tile > h ? h - ty : tile;
    for (;;) { int best = 0, bx = 0, by = 0, bw = 0, bh = 0;
      for (int kind = 1; kind < 4; kind++) { memset(up, 0, sizeof(int) * (tile + 1));
        for (int y = 0; y < th; y++) { for (int x = 0; x < tw; x++) up[x] = m[(ty + y) * w + tx + x] == kind ? up[x] + 1 : 0; int s = 0; up[tw] = 0;
          for (int x = 0; x <= tw; x++) { while (s && up[st[s - 1]] >= up[x]) { int hh = up[st[--s]]; int l = s ? st[s - 1] + 1 : 0; int ww = x - l; int sc = hh * ww; if (hh > 1 && ww > 1) sc += (hh < ww ? hh : ww) * 2; if (hh && sc > best) { best = sc; bx = l; by = y - hh + 1; bw = ww; bh = hh; } } st[s++] = x; } } }
      if (!best || n >= max) break; int k = m[(ty + by) * w + tx + bx]; for (int y = 0; y < bh; y++) memset(m + (ty + by + y) * w + tx + bx, 0, bw); int *o = out + n++ * 5; o[0] = tx + bx; o[1] = ty + by; o[2] = tx + bx + bw; o[3] = ty + by + bh; o[4] = k; } }
  return n; }
'''
t = tempfile.mkdtemp(); open(t + "/c.c", "w").write(src); subprocess.run(["gcc", "-O3", "-march=native", "-shared", "-fPIC", "-o", t + "/c.so", t + "/c.c"], check=True); lib = ctypes.CDLL(t + "/c.so"); D = .2; polys = []; KEEP = []
for lay in (0, 1):
    f = free[lay].reshape(H // 2, 2, W // 2, 2).min((1, 3)); r = road.reshape(H // 2, 2, W // 2, 2).max((1, 3)); m = np.where(f > 0, np.where(r & (lay == 0), 2, 1), 0).astype(np.uint8)
    q_ = m > 0; e_ = np.zeros_like(q_); e_[:-1, :-1] = q_[:-1, :-1] & q_[1:, :-1] & q_[:-1, 1:] & q_[1:, 1:]; ok = e_.copy(); ok[1:] |= e_[:-1]; ok[:, 1:] |= e_[:, :-1]; ok[1:, 1:] |= e_[:-1, :-1]   # nothing thinner than two cells
    m[ok == 0] = 0; n_, lab = cv2.connectedComponents((m > 0).astype(np.uint8), connectivity=4); size = np.bincount(lab.ravel()); size[0] = 0; m[lab != size.argmax()] = 0; KEEP.append(np.repeat(np.repeat(m > 0, 2, 0), 2, 1))   # only what you can reach from the street
    out = np.zeros((40000, 5), np.int32); m = np.ascontiguousarray(m); n = lib.cut(m.ctypes.data_as(ctypes.c_void_p), W // 2, H // 2, 64, out.ctypes.data_as(ctypes.c_void_p), 40000); polys += [(lay, *map(int, q)) for q in out[:n]]
# the way down to the beach: the last row of the land and the first of the stairs meet at z = 53
def corners(p): lay, x0, z0, x1, z1, k = p; return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
hgt = lambda lay, x, z: 0. if lay == 1 and abs(z * D + Z0 - 53) < .01 else float(surface(x * D + X0, z * D + Z0, bool(lay)))
on = {}   # corner points along every line, so neighbours share exactly the same points
for p in polys:
    for x, z in corners(p): L = 0 if abs(z * D + Z0 - 53) < .01 and any(abs(x * D + X0 - s) < 1.6 for s in STAIRS) else p[0]; [on.setdefault(key, set()).add(v) for key, v in ((("x", q, x), z) for q in {L, p[0], 1 if L == 0 and p[0] == 0 and abs(z * D + Z0 - 53) < .01 else p[0]})]; [on.setdefault(("z", q, z), set()).add(x) for q in {L, p[0], 1 if abs(z * D + Z0 - 53) < .01 else p[0]}]
V, idx, P = [], {}, []
def vert(lay, x, z):
    edge = abs(z * D + Z0 - 53) < .01; y = .05 if edge else hgt(lay, x, z); k = (x, z, 0 if edge else lay)
    if k not in idx: idx[k] = len(V); V.append((x * D + X0, y, z * D + Z0))
    return idx[k]
for p in polys:
    lay, x0, z0, x1, z1, k = p; ring = [(x0, z0)] + [(x, z0) for x in sorted(on[("z", lay, z0)]) if x0 < x < x1] + [(x1, z0)] + [(x1, z) for z in sorted(on[("x", lay, x1)]) if z0 < z < z1] + [(x1, z1)] + [(x, z1) for x in sorted(on[("z", lay, z1)], reverse=True) if x0 < x < x1] + [(x0, z1)] + [(x0, z) for z in sorted(on[("x", lay, x0)], reverse=True) if z0 < z < z1]
    i = ring.index((x1, z0)); ring = ring[i - 1:] + ring[:i - 1]; P.append((k, [vert(lay, *q) for q in ring]))   # the second point is a corner, so the first three never lie on a line
# places to stand or stroll to: about one in every 2.4 m, each with how far the nearest wall or thing is and which way it lies
rn = np.random.default_rng(3); spots = []
for lay in (0, 1):
    f = (free[lay] & KEEP[lay]) * (1 - road.astype(np.uint8)) if lay == 0 else free[1] & KEEP[1]; dist = cv2.distanceTransform(f, cv2.DIST_L2, 5) * C; g = int(2.4 / C)
    for y in range(0, H - g, g):
        for x in range(0, W - g, g):
            q = np.argwhere(dist[y:y + g, x:x + g] > .25)
            if len(q) < 60: continue
            a, b = q[rn.integers(len(q))] + [y, x]; px, pz = xs[b], zs[a]; 
            if any(r_["rect"][0] < px < r_["rect"][2] and r_["rect"][1] < pz < r_["rect"][3] for r_ in j["rooms"].values()): continue   # nobody strolls through your hideout
            spots.append((px, surface(px, pz, bool(lay)), pz, min(3., dist[a, b])))
np.array(spots, "<f4").tofile(OUT + "/spots.bin"); print(len(spots), "places to go")
json.dump(dict(v=[[round(c, 3) for c in q] for q in V], walk=[q for k, q in P if k == 1], road=[q for k, q in P if k == 2]), open(OUT + "/ways.json", "w"), separators=(",", ":")); print("free ground in", len(P), "rectangles,", len(V), "corners; walk", sum(k == 1 for k, _ in P), "road", sum(k == 2 for k, _ in P), "most corners", max(len(q) for _, q in P))
if "picture" in sys.argv:
    im = np.zeros((H, W, 3), np.uint8); [cv2.rectangle(im, (p[1] * 2, p[2] * 2), (p[3] * 2 - 1, p[4] * 2 - 1), [(90 + 60 * p[0], 160, 90), (60, 90, 200)][p[5] - 1], -1) for p in polys]; [cv2.rectangle(im, (p[1] * 2, p[2] * 2), (p[3] * 2, p[4] * 2), (20, 20, 20), 1) for p in polys]; cv2.imwrite("/tmp/ways.png", im)
