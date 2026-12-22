"""Builds the whole city of Sticky Palms: python tools/citygen.py    (needs numpy scipy shapely mapbox_earcut embreex fonttools brotli fast_simplification, and tools/blender/build.py run first)
Then: godot --headless --path . --script res://tools/bake.gd
Edit tools/city/layout.py to move buildings, coast.py for the shore, streets.py for the streets."""
import sys, os, json, time; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "city"))
from light import *
import drains as D
from ink import edges as hard_edges, piece_edges
from rooms import *
import cv2
T0 = time.time(); say = lambda *a: print(f"[{time.time() - T0:5.1f}]", *a, flush=True); OUT = RAW + "/city"; QUICK = "quick" in sys.argv
[os.remove(f"{OUT}/{f}") for f in os.listdir(OUT)]
south(); middle(); north(); west(); east(); north_quay(); beach(); pier(); furniture(); wires(); lanes(); DWATER = D.make(); gr, boxes = make_ground(); build_rooms(); say("layout", len(PROPS), "props")
# ---------- things that move are left to the game, the rest becomes part of the city ----------
FREE = {"cone", "ball_beach", "trash", "crate"}; free = [p for p in PROPS if p["k"] in FREE]; PROPS[:] = [p for p in PROPS if p["k"] not in FREE]
SOL = dict(powerpole=[(0, 3.1, 0, .17, 6.2, .17), (0, 5.75, .09, 1.7, .12, .10)], hedge=[(0, .30, 0, 1.0, .60, .30)], flowers=[(0, .11, 0, .24, .22, .24)], tree_0=[(0, 1.7, 0, .22, 3.4, .22), (0, 2.55, 0, 1.3, .10, .10), (0, 2.75, 0, .10, .10, 1.3)], tree_1=[(0, 1.3, 0, .22, 2.6, .22), (0, 2.05, 0, 1.0, .10, .10), (0, 2.2, 0, .10, .10, 1.0)], bench=[(0, .15, 0, 1.1, .30, .34), (0, .45, -.2, 1.1, .3, .06)], bin=[(0, .29, 0, .36, .58, .36)], hydrant=[(0, .23, 0, .2, .46, .2)], mailbox=[(0, .33, 0, .36, .66, .32)], news_0=[(0, .28, 0, .3, .56, .27)], meter=[(0, .42, 0, .1, .84, .1)], busstop=[(0, 1.46, -.03, 2.35, .07, 1.05), (0, .86, -.42, 2.05, .95, .04), (1.05, .86, -.04, .09, .95, .62), (-.2, .30, -.22, 1.5, .05, .3)] + [(x, .7, z, .06, 1.4, .06) for x in (-1.05, 1.05) for z in (-.42, .34)],
    dumpster=[(0, .13, 0, 1.4, .08, .72), (0, .42, .42, 1.6, .60, .07), (0, .42, -.42, 1.6, .60, .07), (.77, .42, 0, .07, .60, .84), (-.77, .42, 0, .07, .60, .84), (.41, .755, -.02, .80, .04, .96)], barrier=[(0, .4, 0, 1.3, .5, .1)], atm=[(0, .475, 0, .46, .95, .34)], vending_0=[(0, .61, 0, .62, 1.22, .5)], table=[(0, .44, 0, .56, .05, .56), (0, .2, 0, .1, .4, .1)], chair=[(0, .25, 0, .27, .04, .27), (0, .42, -.13, .26, .24, .04)],
    parasol_0=[(0, .7, 0, .05, 1.4, .05), (0, 1.27, 0, 1.25, .08, 1.25)], lounger=[(0, .16, .15, .42, .05, .75), (0, .285, -.37, .42, .04, .46, 0, .62)], trampoline=[(np.cos(a) * .96, .43, np.sin(a) * .96, .10, .10, .54, 0, 0, -a) for a in np.arange(12) * np.pi / 6], hoop=[(0, .87, -.62, .1, 1.75, .1), (0, 1.98, -.06, 1.1, .72, .05)] + [(np.cos(a) * .19, 1.76, .17 + np.sin(a) * .19, .02, .025, .10, 0, 0, -a) for a in np.arange(8) * np.pi / 4], planter=[(0, .2, 0, .66, .4, .66)], post=[(0, 1.05, 0, .06, 2.1, .06), (0, 1.95, 0, 1.5, .26, .05)], pump=[(0, .55, 0, .42, 1.1, .34)], buoy=[(0, .1, 0, .4, .5, .4)])
for a, b in (("news_1", "news_0"), ("vending_1", "vending_0"), ("parasol_1", "parasol_0"), ("parasol_2", "parasol_0")): SOL[a] = SOL[b]
for k, (h, lean) in enumerate(PALMS): f = lambda t: (lean * t ** 1.7, h * t); SOL[f"palm_{k}"] = [((f(a)[0] + f(b)[0]) / 2, (f(a)[1] + f(b)[1]) / 2, 0, .20 - .06 * a, h * (b - a) + .04, .20 - .06 * a, -np.arctan2(f(b)[0] - f(a)[0], f(b)[1] - f(a)[1]), 0) for a, b in ((0, .34), (.34, .67), (.67, .97))]
def turn(p, x, z): ca, sa = np.cos(p["r"]), np.sin(p["r"]); return p["p"][0] + (x * ca + z * sa) * p["s"], p["p"][2] + (-x * sa + z * ca) * p["s"]
for p in PROPS:
    for s in SOL.get(p["k"], []): x, z = turn(p, s[0], s[2]); g = at(p["p"][0], p["p"][2]); q = list(s[6:]) + [0, 0, 0]; g.solid((x, p["p"][1] + s[1] * p["s"], z), np.array(s[3:6]) * p["s"], p["r"] + q[2], q[0], q[1])
for a, b, sag, wire in LINES:   # ropes and power lines you can climb along
    a, b = np.array(a), np.array(b); n = max(1, round(np.linalg.norm(b - a) / 1.2)); P = [a + (b - a) * t - [0, 4 * sag * t * (1 - t), 0] for t in np.linspace(0, 1, n + 1)]; rad = .013 if wire else .026
    for p, q in zip(P, P[1:]):
        d = q - p; L = np.linalg.norm(d); m = (p + q) / 2; g = at(m[0], m[2]); yaw = np.arctan2(d[0], d[2]); pitch = -np.arcsin(d[1] / L); g.solid(m, (.05, .05, L), yaw, 0, pitch); f = d / L; s = np.cross(f, UP); s = s / np.linalg.norm(s) if np.linalg.norm(s) > .1 else np.array([1., 0, 0]); u = np.cross(s, f); c = [s * np.cos(t) * rad + u * np.sin(t) * rad for t in (np.pi / 2, np.pi * 7 / 6, np.pi * 11 / 6)]; [g.face([p + c[i], p + c[(i + 1) % 3], q + c[(i + 1) % 3], q + c[i]], "#26282b" if wire else "#a98a5e") for i in range(3)]
for x0, z0, x1, z1 in WALKWAYS: pass
for p in PROPS:   # far away, palms and stacked containers are just a few faces
    if p["k"].startswith(("palm", "container")):
        g = at(p["p"][0], p["p"][2])
        if p["k"].startswith("palm"): v, n, c, uv, soft, idx = prop_mesh({**p, "k": p["k"].replace("palm_", "palm_far_")}); [g.face(v[t], None, far=True, cols=c[t][:, :3] ** 2) for t in idx[:, ::-1]]
        else: x, y, z = p["p"]; k = "#f0503e #2f97e0 #ffc02e #25b070".split()[int(p["k"][-1])]; long = abs(np.cos(p["r"])) > .5; a_, b_ = (1.9, .75) if long else (.75, 1.9); [g.face(q, k, far=True) for q in ([(x - a_, y, z + b_), (x + a_, y, z + b_), (x + a_, y + 1.55, z + b_), (x - a_, y + 1.55, z + b_)], [(x + a_, y, z - b_), (x - a_, y, z - b_), (x - a_, y + 1.55, z - b_), (x + a_, y + 1.55, z - b_)], [(x + a_, y, z + b_), (x + a_, y, z - b_), (x + a_, y + 1.55, z - b_), (x + a_, y + 1.55, z + b_)], [(x - a_, y, z - b_), (x - a_, y, z + b_), (x - a_, y + 1.55, z + b_), (x - a_, y + 1.55, z - b_)], [(x - a_, y + 1.55, z + b_), (x + a_, y + 1.55, z + b_), (x + a_, y + 1.55, z - b_), (x - a_, y + 1.55, z - b_)])]
# ---------- the sea walls, with openings where the drains come out ----------
for a, b in (((-117.5, 53), (-117.5, -106)), ((-117.5, -106), (108.5, -106)), ((108.5, -106), (108.5, 53)), ((108.5, 53), (-117.5, 53))):
    tmp = Geo(); w = Wall(tmp, b, a, -5.4, 0.); (a, b) = (b, a) if w.n @ np.array([(a[0] + b[0]) / 2 + 4.5, 0, (a[1] + b[1]) / 2 + 26.5]) > 0 else (a, b); d_ = np.array(b, float) - np.array(a, float); L_ = np.hypot(*d_); d_ /= L_
    outs = sorted((np.array(o) - np.array(a)) @ d_ for o in (D.BEACH_OUT, D.SEA_OUT, D.EAST_OUT) if abs((o[0] - a[0]) * d_[1] - (o[1] - a[1]) * d_[0]) < .6); edges = sorted({0., L_, *np.arange(12., L_ - 6, 12.)} | {v_ for o in outs for v_ in (o - 1.45, o + 1.45)}); edges = [e for i, e in enumerate(edges) if (i == 0 or e - edges[i - 1] > .05) and not any(abs(e - o) < 1.4 for o in outs)]
    for u0, u1 in zip(edges, edges[1:]):
        p, q = np.array(a) + d_ * u0, np.array(a) + d_ * u1; g = at(*((p + q) / 2)); w = Wall(g, p, q, -5.4, WALK); w.tex = CONC; hole = any(abs((u0 + u1) / 2 - o) < .1 for o in outs); lo_, hi_ = np.minimum(w.P(0, 0, -.9), w.P(w.W, 0, 0)), np.maximum(w.P(0, 0, -.9), w.P(w.W, 0, 0))
        if not hole: w.quad(0, w.W, 0, 5.4 + WALK, "#e6dcc8", grad=False); g.face([w.P(0, 2.6), w.P(w.W, 2.6), w.P(w.W, 5.4 + WALK), w.P(0, 5.4 + WALK)], "#e6dcc8", far=True, tex=CONC); boxes.append((lo_[0], lo_[2], hi_[0], hi_[2], -7., 0.)); [w.slab(u - .11, u + .11, 5.4 + WALK - 2.9, 5.4 + WALK - .3, .16, "#a8744a", solid=False) for u in np.arange(1.5, w.W - .5, 4.)]
        else: w.quad(0, w.W, 0, 5.4 + D.FLOOR, "#e6dcc8", grad=False); w.quad(0, w.W, 5.4 + D.TOP, 5.4 + WALK, "#e6dcc8", grad=False); [w.slab(u, u + .22, 5.4 + D.FLOOR - .2, 5.4 + D.TOP + .22, .16, "#cfc4b0", solid=False, tex=CONC) for u in (-.22, w.W)]; w.slab(-.22, w.W + .22, 5.4 + D.TOP, 5.4 + D.TOP + .24, .16, "#cfc4b0", solid=False, tex=CONC); boxes.append((lo_[0], lo_[2], hi_[0], hi_[2], -7., D.FLOOR)); boxes.append((lo_[0], lo_[2], hi_[0], hi_[2], D.TOP, 0.))
boxes.append((-240., -240., 240., 240., -9., -6.5))   # the bottom of the sea
# ---------- light ----------
tris = np.concatenate([occluders()] + [np.array([(f[0][0], f[0][i], f[0][i + 1]) for g in list(RM.values()) + [D.DR] for f in g.f for i in range(1, len(f[0]) - 1)])] + [shadow_of(p) for g in list(RM.values()) + [D.DR] for p in g.pieces]); rays = Rays(tris); say("rays ready:", len(tris), "triangles in the way"); LT = lamps(); say(len(LT), "lights at night")
faces, UV, P, N, IX, (AW, AH) = unwrap(); sun = sunlight(rays, P, N, 4, .07); ao = calm(openness(rays, P, N, 12 if QUICK else 40, 3.6), IX, P, (AW, AH), 3); nt = night(rays, P, N, LT); day = np.zeros((AW * AH, 2), np.uint8); day[IX, 0] = (np.clip(sun, 0, 1) * 255).astype(np.uint8); day[IX, 1] = (np.clip(ao, 0, 1) * 255).astype(np.uint8); ngt = np.zeros((AW * AH, 3), np.uint8); enc = lambda c: (np.clip(np.sqrt(np.clip(c, 0, None) / 4.), 0, 1) * 255).astype(np.uint8); ngt[IX] = enc(nt)
rf, ruv, rl, (RW, RHH) = bake_rooms(rays, QUICK)
for c, p, u, wd in D.ART: h_ = wd / 4.; q = [p - u * wd / 2, p + u * wd / 2, p + u * wd / 2 + UP * h_, p - u * wd / 2 + UP * h_]; cx, cy = (c % 2) * .5, (c // 2) * .25; D.DR.face(q, "#ffffff", FARW, [(cx, cy + .25), (cx + .5, cy + .25), (cx + .5, cy), (cx, cy)], Chart(q[0], u, UP, wd, h_))
df, duv, dl, (DW, DH) = bake_rooms(rays, QUICK, {"drains": D.DR}, D.DLIGHT, 5., 2048, (.27, .29, .33), 1.2); dl.tofile(f"{OUT}/drain_light.rgba"); rl.tofile(f"{OUT}/room_light.rgba"); day.tofile(f"{OUT}/wall_day.rg"); ngt.tofile(f"{OUT}/wall_night.rgb"); say("walls lit:", len(P), "texels", (AW, AH))
# the city seen from above
K = TOPN / TOPS; HG = np.full((TOPN, TOPN), SEA, np.float32); half = TOPS / 2; I = lambda v: int(round((v + half) * K)); xs = (np.arange(TOPN) + .5) / K - half; GX, GZ = np.meshgrid(xs, xs); m = GZ >= 53; HG[m] = np.maximum(beach_y(GX[m], GZ[m]), SEA)
def fill(shape, y):
    for g in (shape.geoms if hasattr(shape, "geoms") else [shape]):
        if g.geom_type != "Polygon": continue
        cv2.fillPoly(HG, [np.round((np.array(r.coords) + half) * K - .5).astype(np.int32) for r in [g.exterior] + list(g.interiors)], float(y))
fill(LAND, WALK); fill(ROADS, 0.); [cv2.rectangle(HG, (I(a), I(b)), (I(c) - 1, I(d) - 1), .07, -1) for a, b, c, d in WALKWAYS]; [cv2.rectangle(HG, (I(p["r"][0]), I(p["r"][1])), (I(p["r"][2]) - 1, I(p["r"][3]) - 1), -.10, -1) for p in POOLS]
RH = np.zeros((TOPN, TOPN), np.float32); [cv2.rectangle(RH, (I(a), I(b)), (I(c) - 1, I(d) - 1), float(h), -1) for a, b, c, d, h in NAV if h > 0]
flat = np.array([[0, 1., 0]]); use = (RH == 0) & (np.abs(GX) < 127); q = np.stack([GX[use], HG[use] + .01, GZ[use]], 1); Nq = np.broadcast_to(flat, q.shape); S_ = np.zeros((TOPN, TOPN), np.float32); S_[use] = sunlight(rays, q, Nq, 2 if QUICK else 4, .04)
far_ = cv2.dilate(S_, np.ones((9, 9))); S_[RH > 0] = far_[RH > 0] * 0   # nothing under the houses
sm = 4; sub = lambda a: a[sm // 2::sm, sm // 2::sm]; hq = np.stack([sub(GX).ravel(), sub(HG).ravel() + .02, sub(GZ).ravel()], 1); free_ = sub(RH).ravel() == 0; A_ = np.zeros(len(hq), np.float32); A_[free_] = openness(rays, hq[free_], np.broadcast_to(flat, (free_.sum(), 3)), 12 if QUICK else 40, 3.2); A_ = A_.reshape(TOPN // sm, -1); w_ = free_.reshape(A_.shape).astype(np.float32); A_ = np.where(w_ > 0, gaussian_filter(A_ * w_, .7) / np.maximum(gaussian_filter(w_, .7), 1e-3), 0); A_ = cv2.resize(A_, (TOPN, TOPN), interpolation=cv2.INTER_CUBIC)
sm = 2; hq = np.stack([sub(GX).ravel(), sub(HG).ravel() + .02, sub(GZ).ravel()], 1); free_ = sub(RH).ravel() == 0; NG = np.zeros((len(hq), 3), np.float32); NG[free_] = night(rays, hq[free_], np.broadcast_to(flat, (free_.sum(), 3)), LT); NG = NG.reshape(TOPN // sm, TOPN // sm, 3); NG = cv2.GaussianBlur(NG, (0, 0), .7)
np.stack([np.clip(S_, 0, 1) * 255, np.clip(A_, 0, 1) * 255], -1).astype(np.uint8).tofile(f"{OUT}/top_day.rg"); enc(NG).tofile(f"{OUT}/top_night.rgb")
sm = 4; r4 = sub(RH); q = np.stack([sub(GX).ravel(), r4.ravel() + .05, sub(GZ).ravel()], 1); on = r4.ravel() > 0; RS = np.zeros(len(q), np.float32); RS[on] = sunlight(rays, q[on], np.broadcast_to(flat, (on.sum(), 3)), 4, .1); np.stack([np.clip(r4 * 8, 0, 255), RS.reshape(r4.shape) * 255], -1).astype(np.uint8).tofile(f"{OUT}/roofs.rg"); say("ground lit")
if "pictures" in sys.argv: cv2.imwrite("/tmp/top_day.png", np.stack([S_ * 255, A_ * 255, RH * 8], -1)[::2, ::2]); cv2.imwrite("/tmp/top_night.png", enc(NG)[..., ::-1])
# metres to the edge of the water, seen from above: above zero in the sea, below zero on land
wet_ = ((GX < LAND.bounds[0]) | (GX > LAND.bounds[2]) | (GZ < LAND.bounds[1]) | (GZ >= 53)) & ~((GZ >= 53) & (np.abs(GX) < 126) & (beach_y(GX, GZ) > SEA)); dist_ = lambda m_: cv2.distanceTransform(m_.astype(np.uint8), cv2.DIST_L2, cv2.DIST_MASK_PRECISE); sd_ = np.where(wet_, dist_(wet_), -dist_(~wet_)) / K; sd_ = cv2.GaussianBlur(cv2.resize(np.clip(sd_, -6, 60).astype(np.float32), (512, 512), interpolation=cv2.INTER_AREA), (0, 0), .9); sd_.astype("<f2").tofile(f"{OUT}/shore.rh")
# ---------- meshes ----------
heads = []; blob = open(f"{OUT}/mesh.bin", "wb")
def write(kind, key, v, n, c, uv, uv2, idx, extra=None):   # everything as floats, colours stored as square roots
    c = np.asarray(c, float).copy(); c[:, :3] = np.sqrt(np.clip(c[:, :3], 0, 1)); a = np.concatenate([v, n, c, uv, uv2] + ([extra] if extra is not None else []), 1).astype("<f4"); idx = np.asarray(idx, "<i4").reshape(-1, 3)[:, ::-1]; heads.append(dict(kind=kind, key=list(map(int, key)), v=len(a), i=idx.size, w=a.shape[1])); blob.write(a.tobytes()); blob.write(idx.tobytes())
bag = {}
for (ck, lod, f, ch), u2 in zip(faces, UV): bag.setdefault((ck, lod), []).append((f, u2))
for (ck, lod), L in sorted(bag.items()):
    V, NN, C_, U1, U2, ID = [], [], [], [], [], []; b = 0
    for (p, n, c, m, uv, ch), u2 in L: k = len(p); V.append(p); NN.append(np.repeat(n[None], k, 0)); C_.append(np.concatenate([c, np.full((k, 1), m / 8.)], 1)); U1.append(uv); U2.append(u2); ID += [(b, b + i, b + i + 1) for i in range(1, k - 1)]; b += k
    write("far" if lod else "near", ck, np.concatenate(V), np.concatenate(NN), np.concatenate(C_), np.concatenate(U1), np.concatenate(U2), ID)
names = list(RM)
for i, nm in enumerate(names):
    V, NN, C_, U1, U2, ID = [], [], [], [], [], []; b = 0
    for (ck, lod, (p, n, c, m, uv, ch), _), u2 in zip(rf, ruv):
        if ck == nm: k = len(p); V.append(p); NN.append(np.repeat(n[None], k, 0)); C_.append(np.concatenate([c, np.full((k, 1), m / 8.)], 1)); U1.append(uv); U2.append(u2); ID += [(b, b + q, b + q + 1) for q in range(1, k - 1)]; b += k
    write("room", (i, 0), np.concatenate(V), np.concatenate(NN), np.concatenate(C_), np.concatenate(U1), np.concatenate(U2), ID)
for ck, L in sorted(gr.items()):
    V = np.concatenate([t.reshape(-1, 3) for t, c, k in L]); C_ = np.concatenate([np.repeat(np.array([[*c, k / 64.]]), t.size // 3, 0) for t, c, k in L]); nn = np.cross(V[1::3] - V[::3], V[2::3] - V[::3]); nn = np.repeat(nn / np.maximum(np.linalg.norm(nn, axis=1), 1e-9)[:, None], 3, 0); write("ground", ck, V, nn, C_, np.zeros((len(V), 2)), np.zeros((len(V), 2)), np.arange(len(V)))
# props that never move, one mesh per area; palms are copies so they stay cheap
GREEN = ("tree_", "bush_0", "bush_2", "hedge", "planter", "flowers"); REACH = dict(bush_1=.7, fig_=2.4); palm = [p for p in PROPS if p["k"].startswith("palm")]; cell = lambda p: (int(np.floor(p["p"][0] / CELL)), int(np.floor(p["p"][2] / CELL))); byc = {}
for p in PROPS: byc.setdefault(cell(p), []).append(p) if not p["k"].startswith("palm") else None
for k_, g in CH.items(): byc.setdefault(k_, []).extend(g.pieces)
def models(kind, key, L, lights=None, amb=None):
    """Many placed models as one mesh, every corner lit. lights: the lamps of a room, for things that stand inside."""
    if not L: return
    V, NN, C_, U1, T2, ID = [], [], [], [], [], []; b = 0
    for p in L: v, n, c, uv, t2, idx = prop_mesh(p); V.append(v); NN.append(n); C_.append(c); U1.append(uv); T2.append(t2); ID.append(idx + b); b += len(v)
    sizes = V; V, NN, C_, U1, T2, ID = map(np.concatenate, (V, NN, C_, U1, T2, ID)); c2 = C_.copy(); c2[:, :3] **= 2; c2[:, 3] = np.minimum(c2[:, 3], 2) * .5; reach = np.concatenate([np.full(len(q), next((r_ * np.mean(p["s"]) for k_, r_ in REACH.items() if p["k"].startswith(k_)), 0.)) for q, p in zip(sizes, L)])
    sun_ = np.maximum(sunlight(rays, V, NN, 3, .03), 0); far_ = reach > 0
    if far_.any(): sun_[far_] = sum(~rays.blocked(V[far_] + SUN * reach[far_][:, None] + R_.normal(0, .14, (far_.sum(), 3)), np.broadcast_to(SUN, (far_.sum(), 3))) for _ in range(6)) / 6.   # a crown doesn't throw shadows on itself
    leafy = kind.endswith("leaves")
    if leafy: sun_ = sum(~rays.blocked(V + SUN * .10 + R_.normal(0, .10, V.shape), np.broadcast_to(SUN, V.shape)) for _ in range(4)) / 4.   # light and shade inside the crown
    if lights is None: lamp_ = night(rays, V + NN * .02, NN, LT, .7 if leafy else .5); uv2 = T2 if leafy else np.zeros((len(V), 2))
    else: ao_ = openness(rays, V, NN, 24, .8); sk = openness(rays, V, NN, 48, 60.); lamp_ = (night(rays, V + NN * .02, NN, lights, .30) + np.array(amb)) * (.40 + .60 * ao_)[:, None]; uv2 = np.stack([np.clip(sk * 2.2, 0, 1), np.zeros(len(V))], 1)
    write(kind, key, V, NN, c2, U1, uv2, ID[:, ::-1], np.concatenate([np.sqrt(np.clip(lamp_ / 4., 0, 1)), sun_[:, None]], 1))
for ck, L in sorted(byc.items()):
    models("props", ck, [p for p in L if not p["k"].startswith(GREEN)]); models("leaves", ck, [p for p in L if p["k"].startswith(GREEN)]); models("farleaves", ck, [{**p, "k": p["k"].replace("tree_", "tree_far_")} for p in L if p["k"].startswith("tree_")]); models("farprops", ck, [{**p, "k": p["k"].replace("fig_", "fig_far_")} for p in L if p["k"].startswith("fig_")])
def inked(kind, key, L):   # lines along the edges, two points each
    if not L: return
    V = np.array([p for a, b, c in L for p in (a, b)]); C_ = np.array([[*c, 1.] for a, b, c in L for _ in (0, 1)]); write(kind, key, V, np.broadcast_to(flat, V.shape), C_, np.zeros((len(V), 2)), np.zeros((len(V), 2)), np.zeros((0, 3), int))
kerb = {}
for ring in [r for g in (ROADS.geoms if hasattr(ROADS, "geoms") else [ROADS]) for r in [g.exterior] + list(g.interiors)]:
    q_ = np.array(ring.simplify(.02).coords)
    for a, b in zip(q_, q_[1:]):
        n_ = max(1, int(np.hypot(*(b - a)) // 8)); [kerb.setdefault((int(np.floor((a + (b - a) * (i + .5) / n_)[0] / CELL)), int(np.floor((a + (b - a) * (i + .5) / n_)[1] / CELL))), []).append((np.array([*(a + (b - a) * i / n_)[:1], WALK, (a + (b - a) * i / n_)[1]]), np.array([(a + (b - a) * (i + 1) / n_)[0], WALK, (a + (b - a) * (i + 1) / n_)[1]]), hexc("#d8cfbc"))) for i in range(n_)]
for ck in sorted(set(CH) | set(byc) | set(kerb)): inked("lines", ck, (hard_edges(CH[ck].f) if ck in CH else []) + [e for p in byc.get(ck, []) for e in piece_edges(p)] + kerb.get(ck, []))
for i, nm in enumerate(names): inked("roomlines", (i, 0), hard_edges(RM[nm].f, .05) + [e for p in RM[nm].pieces for e in piece_edges(p)])
say("outlines", sum(h["v"] // 2 for h in heads if h["kind"].endswith("lines")))
for i, nm in enumerate(names): models("roomprops", (i, 0), RM[nm].pieces, RLIGHT[nm], (.40, .38, .37))
dcell = {}; [dcell.setdefault((int(np.floor(p["p"][0] / 24)), int(np.floor(p["p"][2] / 24))), []).append(p) for p in D.DR.pieces]
for ck, L in sorted(dcell.items()): models("drainprops", ck, L, D.DLIGHT, (.17, .18, .20))
if palm:
    q = np.array([p["p"] for p in palm], float); crown = q + np.array([[PALMS[int(p["k"][-1])][1] * np.cos(p["r"]) * p["s"], (PALMS[int(p["k"][-1])][0] + .2) * p["s"] + .4, -PALMS[int(p["k"][-1])][1] * np.sin(p["r"]) * p["s"]] for p in palm]); up = np.broadcast_to(flat, crown.shape); s_ = np.zeros(len(palm)); [s_.__iadd__(sunlight(rays, crown + np.array(d) * .9 + [0, 1.2, 0], up, 2, .1) / 4) for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1))]; n_ = night(rays, crown - [0, 1.9, 0], np.broadcast_to(np.array([[0, -1., 0]]), crown.shape), LT, .7)
    for p, a, b_ in zip(palm, s_, n_): p["l"] = [round(float(x), 3) for x in (*b_, a)]
cells_ = {}
for (ck, lod, f, _), u2 in zip(df, duv): m = f[0].mean(0); cells_.setdefault(("graffiti" if f[3] == FARW else "drain", int(np.floor(m[0] / 24)), int(np.floor(m[2] / 24))), []).append((f, u2))
for (kind, kx, kz), L in sorted(cells_.items()):
    V, NN, C_, U1, U2, ID = [], [], [], [], [], []; b = 0
    for (p, n, c, m, uv, ch), u2 in L: k = len(p); V.append(p); NN.append(np.repeat(n[None], k, 0)); C_.append(np.concatenate([c, np.full((k, 1), m / 8.)], 1)); U1.append(uv); U2.append(u2); ID += [(b, b + q, b + q + 1) for q in range(1, k - 1)]; b += k
    write(kind, (kx, kz), np.concatenate(V), np.concatenate(NN), np.concatenate(C_), np.concatenate(U1), np.concatenate(U2), ID)
V, ID = [], []; b = 0
for a, c, d, e in D.rects(DWATER): V += [(a, D.WATER_Y, c), (a, D.WATER_Y, e), (d, D.WATER_Y, e), (d, D.WATER_Y, c)]; ID += [(b, b + 1, b + 2), (b, b + 2, b + 3)]; b += 4
write("drainwater", (0, 0), np.array(V, float), np.broadcast_to(flat, (len(V), 3)), np.ones((len(V), 4)), np.zeros((len(V), 2)), np.zeros((len(V), 2)), ID)
# beach, sea floor and sea
gx, gz = np.arange(-126, 127, 2.), np.concatenate([np.arange(52.8, 84, 1.2), np.arange(85, 128, 4.)]); X_, Z_ = np.meshgrid(gx, gz, indexing="ij"); jit = np.random.default_rng(1); X_[1:-1, 1:-1] += jit.uniform(-.5, .5, X_[1:-1, 1:-1].shape); Y_ = beach_y(X_, Z_); BP = np.stack([X_, Y_, Z_], -1); q = lambda i, j: BP[i, j]; BT = [t for i in range(len(gx) - 1) for j in range(len(gz) - 1) for t in ((q(i, j), q(i, j + 1), q(i + 1, j + 1)), (q(i, j), q(i + 1, j + 1), q(i + 1, j)))]; BT = np.array(BT); bv = BT.reshape(-1, 3); e_ = .4; gx_, gz_ = (beach_y(bv[:, 0] + e_, bv[:, 2]) - beach_y(bv[:, 0] - e_, bv[:, 2])) / (2 * e_), (beach_y(bv[:, 0], bv[:, 2] + e_) - beach_y(bv[:, 0], bv[:, 2] - e_)) / (2 * e_); nn = np.stack([-gx_, np.ones(len(bv)), -gz_], 1); nn /= np.linalg.norm(nn, axis=1)[:, None]; bc = np.repeat(hexc("#ecdcb2")[None], len(bv), 0); write("beach", (0, 0), bv, nn, np.concatenate([bc, np.full((len(bv), 1), SAND / 64.)], 1), np.zeros((len(BT) * 3, 2)), np.zeros((len(BT) * 3, 2)), np.arange(len(BT) * 3)); BT.astype("<f4").tofile(f"{OUT}/beach_solid.bin")
lim = 190.; sx = np.unique(np.concatenate([np.linspace(-lim, lim, 39), np.arange(-126, 127, 3.)])); sz = np.unique(np.concatenate([np.linspace(-lim, lim, 39), np.arange(48, 100, 1.5), np.arange(-126, 48, 4.)])); SX, SZ_ = np.meshgrid(sx, sz, indexing="ij"); inside = lambda x, z: (x > LAND.bounds[0] + .5) & (x < LAND.bounds[2] - .5) & (z > LAND.bounds[1] + .5) & (z < 52.5); dx = np.maximum(np.maximum(LAND.bounds[0] - SX, SX - LAND.bounds[2]), 0); dz = np.maximum(np.maximum(LAND.bounds[1] - SZ_, SZ_ - 53), 0); shore = np.hypot(dx, dz); by = np.where(SZ_ >= 53, beach_y(SX, SZ_), -6.); depth = np.where((SZ_ >= 53) & (np.abs(SX) < 126), SEA - by, np.where(shore > .2, 3.4, 3.4)); edge = np.where((SZ_ >= 53) & (np.abs(SX) < 126), np.maximum(depth, 0) / .16, shore + .3); V, ID, U = [], [], []; b = 0
for i in range(len(sx) - 1):
    for j in range(len(sz) - 1):
        c4 = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
        if all(inside(SX[k], SZ_[k]) for k in c4) or all(depth[k] < -.25 for k in c4): continue
        V += [(SX[k], SEA, SZ_[k]) for k in c4]; U += [(depth[k], edge[k]) for k in c4]; ID += [(b, b + 1, b + 2), (b, b + 2, b + 3)]; b += 4
V = np.array(V, float); write("sea", (0, 0), V, np.broadcast_to(flat, V.shape), np.ones((len(V), 4)), np.array(U), np.zeros((len(V), 2)), ID); blob.close(); say("meshes written")
# ---------- what you can touch, and everything the game wants to know ----------
sol = {f"{k[0]},{k[1]}": np.array(g.solids, "<f4").reshape(-1, 10) for k, g in CH.items() if g.solids}; sol["ground"] = np.array([[(a + c) / 2, (y0 + y1) / 2, (b + d) / 2, c - a, y1 - y0, d - b, 0, 0, 0, 1] for a, b, c, d, y0, y1 in boxes], "<f4"); [sol.__setitem__("room_" + n, np.array(g.solids, "<f4").reshape(-1, 10)) for n, g in RM.items()]; sol["drain"] = np.array(D.DR.solids, "<f4").reshape(-1, 10); np.concatenate(list(sol.values())).tofile(f"{OUT}/solids.bin")
far_box = {}
for p in PROPS:
    if p["k"].startswith("container"): far_box.setdefault("container", []).append(p)
R3 = lambda L: [[round(float(x), 3) for x in r] for r in L]
json.dump(dict(cell=CELL, atlas=[AW, AH], room_atlas=[RW, RHH], drain_atlas=[DW, DH], room_names=names, rooms=THINGS, grass=[[round(float(v), 2) for v in p.bounds] for k, p in GROUND if k == "grass"], heads=heads, solids={k: len(v) for k, v in sol.items()}, palms=palm, free=free, doors=DOORS, panes=PANES, spots=SPOTS, parked=PARKED, pools=POOLS, nav=[[round(float(x), 2) for x in q] for q in NAV], walkways=[[round(float(x), 2) for x in q] for q in WALKWAYS], ax=AX, sz=SZ, sea=SEA, holes=HOLES, shafts=[[x, z, n] for x, z, n in D.SHAFTS], drain=dict(y=D.WATER_Y, floor=D.FLOOR, tunnels=[[*a, *b, w] for a, b, w in D.TUN + [(a, b, 1.05) for a, b in D.LINKS]], rooms=D.ROOMS), land=list(LAND.bounds),
    seats=[dict(k=p["k"], p=p["p"], r=p["r"]) for p in PROPS if p["k"] in ("bench", "chair", "lounger") or p["k"].startswith("towel")], tramps=[p["p"] for p in PROPS if p["k"] == "trampoline"], signals=[dict(p=p["p"], r=p["r"]) for p in PROPS if p["k"] == "signal"], vending=[dict(p=p["p"], r=p["r"], k=p["k"]) for p in PROPS if p["k"].startswith(("vending", "atm", "news", "meter"))], dumpsters=[dict(p=p["p"], r=p["r"]) for p in PROPS if p["k"] == "dumpster"], lamps=[p["p"] + [p["r"]] for p in PROPS if p["k"] == "lamp"]), open(f"{OUT}/city.json", "w"), default=float)
say("done", {k: sum(h["i"] // 3 for h in heads if h["kind"] == k) for k in dict.fromkeys(h["kind"] for h in heads)}, os.path.getsize(f"{OUT}/mesh.bin") // 1000000, "MB raw")
