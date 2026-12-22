"""Bakes sunlight, soft shade and the lights of the night for the whole city by tracing rays (Embree)."""
from streets import *
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, binary_dilation
SUN = np.array([.42, .78, .46]); SUN = SUN / np.linalg.norm(SUN); DENS, TOPN, TOPS = 6., 2048, 256.   # texels per metre on walls; size of the map seen from above and how many metres it covers
R_ = np.random.default_rng(3)
def prop_mesh(p):   # triangles of one placed model: positions, normals, colours, uv, soft, index
    r = load_raw(p["k"]); sc = np.array(p["s"] if hasattr(p["s"], "__len__") else [p["s"]] * 3, float); v = r["v"].reshape(-1, 3) * sc; n = r["n"].reshape(-1, 3) / sc; n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]; col = r["c"].reshape(-1, 4)
    if p.get("tint") is not None: col = col.copy(); col[:, :3] *= np.sqrt(p["tint"])
    ca, sa = np.cos(p["r"]), np.sin(p["r"]); M = np.array([[ca, 0, sa], [0, 1, 0], [-sa, 0, ca]]); return v @ M.T + np.array(p["p"]), n @ M.T, col, r["uv"].reshape(-1, 2), r["t"].reshape(-1, 2), r["i"].reshape(-1, 3)
class Rays:
    def __init__(s, tris): s.sc = rtcs.EmbreeScene(); s.m = TriangleMesh(s.sc, tris.astype(np.float32)); s.n = 0
    def blocked(s, o, d, far=1e4):
        """True where something is in the way. far: how far to look (a number, or one per ray)."""
        o, d = np.asarray(o, np.float32), np.broadcast_to(np.asarray(d, np.float32), np.shape(o)).copy(); s.n += len(o); out = np.empty(len(o), bool)
        for i in range(0, len(o), 1 << 19):
            j = slice(i, i + (1 << 19)); f = far if np.isscalar(far) else far[j]; out[j] = s.sc.run(np.ascontiguousarray(o[j]), np.ascontiguousarray(d[j]), dists=np.broadcast_to(np.float32(f), (len(o[j]),)).astype(np.float32).copy(), query="OCCLUDED") >= 0
        return out
def shadow_of(p):   # what a model blocks the light with. Leaf cards let part of it through: every other twig, a little smaller
    v, n, c, uv, t, idx = prop_mesh(p); T = v[idx]
    if p["k"].startswith(("tree", "bush", "hedge", "flowers", "planter")):
        card = ~((np.abs(t[idx] - [.010, .990]) < 1e-3).all((1, 2))); A = T[card]; m = A.mean(1, keepdims=True); k = R_.random(len(A)) < .62; T = np.concatenate([T[~card], (m + (A - m) * .72)[k]])
    return T
def occluders():
    T = []
    for g in CH.values():
        for P, *_ in g.f: [T.append((P[0], P[i], P[i + 1])) for i in range(1, len(P) - 1)]
    T = [np.array(T)]
    for p in PROPS + [q for g in CH.values() for q in g.pieces]: T.append(shadow_of(p))
    T.append(np.array([[[-117.5, 0, -106], [-117.5, 0, 53], [108.5, 0, 53]], [[-117.5, 0, -106], [108.5, 0, 53], [108.5, 0, -106]]], float)); gx, gz = np.arange(-130, 131, 2.), np.arange(53, 112, 2.)
    B_ = [[(x, beach_y(x, z), z), (x, beach_y(x, z + 2), z + 2), (x + 2, beach_y(x + 2, z + 2), z + 2)] for x in gx[:-1] for z in gz[:-1]] + [[(x, beach_y(x, z), z), (x + 2, beach_y(x + 2, z + 2), z + 2), (x + 2, beach_y(x + 2, z), z)] for x in gx[:-1] for z in gz[:-1]]; T.append(np.array(B_)); return np.concatenate(T)
def calm(img, IX, P, size, passes=2):
    """Smooths a baked value inside its own piece of wall, so there is no speckle and nothing leaks into the neighbours."""
    w, h = size; a = np.zeros(w * h, np.float32); m = np.zeros(w * h, np.float32); q = np.full((w * h, 3), 1e6, np.float32); a[IX] = img; m[IX] = 1; q[IX] = P; a, m, q = a.reshape(h, w), m.reshape(h, w), q.reshape(h, w, 3)
    for _ in range(passes):
        s, k = a * m * 2, m * 2
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)): b, n_, p = np.roll(a, (dy, dx), (0, 1)), np.roll(m, (dy, dx), (0, 1)), np.roll(q, (dy, dx), (0, 1)); c = n_ * (np.abs(p - q).max(-1) < .34); s += b * c; k += c
        a = np.where(m > 0, s / np.maximum(k, 1e-6), a)
    return a.reshape(-1)[IX]
def basis(n):
    a = np.where(np.abs(n[:, 1:2]) < .9, np.array([[0, 1., 0]]), np.array([[1., 0, 0]])); t = np.cross(a, n); t /= np.linalg.norm(t, axis=1)[:, None]; return t, np.cross(n, t)
def sunlight(rays, P, N, k=4, spread=.0):   # share of the sun each point sees
    f = N @ SUN; ok = f > .02; out = np.zeros(len(P), np.float32); i = np.flatnonzero(ok); t, b = basis(N[i]); acc = np.zeros(len(i), np.float32)
    for q in range(k): a = 2 * np.pi * (q + .5) / k; o = P[i] + N[i] * .03 + (t * np.cos(a) + b * np.sin(a)) * spread; d = SUN + R_.normal(0, .004, (len(i), 3)); acc += ~rays.blocked(o, d)
    out[i] = acc / k; return out
def openness(rays, P, N, k=24, far=4.):   # how much of the sky around a point is free
    t, b = basis(N); acc = np.zeros(len(P), np.float32); g = (np.arange(k) + .5) / k; ph = np.pi * (1 + 5 ** .5) * np.arange(k)
    for q in range(k): r, z = np.sqrt(g[q]), np.sqrt(1 - g[q]); a = ph[q] + R_.uniform(0, 6.28, len(P)); d = t * (np.cos(a) * r)[:, None] + b * (np.sin(a) * r)[:, None] + N * z; acc += ~rays.blocked(P + N * .03, d, far)
    return acc / k
def lamps():
    """Every light of the night: position, colour, reach, strength, direction it shines at (or None)."""
    L = [(np.array(p["p"]) + np.array([np.sin(p["r"]) * .86, 3.05, np.cos(p["r"]) * .86]), hexc("#ffb866"), 8.5, 2.3, np.array([0, -1., 0])) for p in PROPS if p["k"] == "lamp"]
    seen = []
    for g in CH.values():   # neon and lit signs
        grp = {}
        for P, n, c, m, uv, ch in g.f:
            if m in (NEON, SIGN): a = np.linalg.norm(np.cross(P[1] - P[0], P[2] - P[0])) * (.5 if len(P) == 3 else 1.); k = tuple(np.round(P.mean(0) / 2.2).astype(int)) + tuple(np.round(n * 1.4).astype(int)); q = grp.setdefault(k, [0., np.zeros(3), np.zeros(3), n]); w = a * (1. if m == NEON else .35); q[0] += w; q[1] += P.mean(0) * w; q[2] += c.mean(0) * w
        for a, p, c, n in grp.values():
            if a > .03: s = c / a; s = s / max(s.max(), 1e-6); L.append((p / a + n * .45, s, 3.6 + 3.4 * min(1., a), min(2.6, .5 + 2.2 * a ** .6), n))
    for g in CH.values():   # light falling out of shop windows
        for P, n, c, m, uv, ch in g.f:
            if m == LIT and P[:, 1].min() < .6 and abs(n[1]) < .1 and len(P) == 4: L.append((P.mean(0) + n * .35 + [0, .1, 0], hexc("#ffd08a"), 5.0, 1.0, n))
    for p in PANES + DOORS: n = np.array([np.sin(p["r"]), 0, np.cos(p["r"])]); L.append((np.array(p["p"]) + n * .4 + [0, p["h"] * .6, 0], hexc("#ffd08a") if p["at"] not in ("hideout",) else hexc("#ffb060"), 4.6, .8 if p["at"] != "bank" else .5, n))
    return L
def night(rays, P, N, lights, wrap=.0):
    out = np.zeros((len(P), 3), np.float32); tree = cKDTree(P)
    for p, c, reach, s, n in lights:
        i = np.array(tree.query_ball_point(p, reach), int)
        if not len(i): continue
        d = p - P[i]; L = np.linalg.norm(d, axis=1); d /= np.maximum(L, .05)[:, None]; k = np.clip((N[i] * d).sum(1) * (1 - wrap) + wrap, 0, 1) * (1 - (L / reach) ** 2) ** 2 / (1 + .25 * L * L) * s
        if n is not None: k = k * np.clip(-(d @ n) * .8 + .45, 0, 1)
        j = k > .004; i, d, L, k = i[j], d[j], L[j], k[j]
        if len(i): k = k * ~rays.blocked(P[i] + N[i] * .04 + d * .02, d, np.maximum(L - .30, .01)); out[i] += k[:, None] * c
    return out
class Atlas:   # shelves of light map areas
    def __init__(s, w=2048): s.w, s.x, s.y, s.h = w, 0, 0, 0
    def add(s, w, h):
        if s.x + w > s.w: s.x, s.y, s.h = 0, s.y + s.h, 0
        r = (s.x, s.y); s.x += w; s.h = max(s.h, h); return r
def unwrap(CHS=None, DENS=DENS, width=2048):
    """Gives every face its place on the light map. -> texel positions, normals, pixel index, atlas height; sets the uv2 of all faces."""
    charts, singles, faces = {}, [], []
    for ck, g in (CHS or CH).items():
        for lod in (0, 1):
            for f in (g.far if lod else g.f):
                P, n, c, m, uv, ch = f
                if ch is None:
                    A = .5 * np.linalg.norm(sum(np.cross(P[i] - P[0], P[i + 1] - P[0]) for i in range(1, len(P) - 1)))
                    if A > .45: u = P[1] - P[0]; u = u / np.linalg.norm(u); v = np.cross(n, u); q = np.stack([(P - P[0]) @ u, (P - P[0]) @ v], 1); lo, hi = q.min(0), q.max(0); ch = Chart(P[0] + u * lo[0] + v * lo[1], u, v, *(hi - lo))
                if ch is not None: key = tuple(np.round(np.concatenate([ch.o, ch.u, ch.v, [ch.w, ch.h]]), 2)); ch = charts.setdefault(key, ch); ch.n = n
                faces.append((ck, lod, f, ch)); (singles.append(len(faces) - 1) if ch is None else None)
    L = sorted(charts.values(), key=lambda c: -c.h); A = Atlas(width); PP, NN, IX = [], [], []
    for c in L:
        w, h = int(np.ceil(c.w * DENS)) + 1, int(np.ceil(c.h * DENS)) + 1; w = min(w, width - 8); c.px = A.add(w + 1, h + 1); c.k = ((w - 1) / max(c.w, 1e-3), (h - 1) / max(c.h, 1e-3)); gx, gy = np.meshgrid(np.arange(w), np.arange(h), indexing="ij"); u, v = np.clip(gx.ravel() / c.k[0], .02, c.w - .02 if c.w > .05 else .02), np.clip(gy.ravel() / c.k[1], .02, c.h - .02 if c.h > .05 else .02); PP.append(c.o + u[:, None] * c.u + v[:, None] * c.v); NN.append(np.repeat(c.n[None], w * h, 0)); IX.append((c.px[1] + gy.ravel()) * A.w + c.px[0] + gx.ravel())
    y0 = A.y + A.h; pos = np.array([faces[i][2][0].mean(0) for i in singles]).reshape(-1, 3); nor = np.array([faces[i][2][1] for i in singles]).reshape(-1, 3); k = np.arange(len(singles)); PP.append(pos); NN.append(nor); IX.append(y0 * A.w + k); H = y0 + (len(singles) + A.w - 1) // A.w + 1; H = int(np.ceil(H / 64) * 64); UV = [None] * len(faces)
    for j, i in enumerate(singles): UV[i] = np.repeat([[(j % A.w + .5) / A.w, (y0 + j // A.w + .5) / H]], len(faces[i][2][0]), 0)
    for i, (ck, lod, f, ch) in enumerate(faces):
        if ch is not None: q = f[0] - ch.o; UV[i] = np.stack([(ch.px[0] + .5 + np.clip(q @ ch.u, 0, ch.w) * ch.k[0]) / A.w, (ch.px[1] + .5 + np.clip(q @ ch.v, 0, ch.h) * ch.k[1]) / H], 1)
    return faces, UV, np.concatenate(PP), np.concatenate(NN), np.concatenate(IX), (A.w, H)
