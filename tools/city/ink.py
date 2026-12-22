"""The thin outline: lines along the edges of buildings and boxy things. Round things get theirs from scripts/ink.gdshader."""
from light import *
import math
SKIP = ("tree", "bush", "hedge", "planter", "flowers", "palm", "fig_", "fence_wire", "monstera", "rug", "dish", "antenna", "pipe", "ladder", "fireescape", "balcony", "railing")
def edges(faces, least=.095):
    """faces -> lines (from, to, colour). An edge counts when the surface really ends or turns a corner there."""
    G = {}
    for P, n, c, mat, uv, ch in faces:
        if mat in (NEON, GLASS, LIT) or (mat == SIGN and len(P) == 3): continue
        E = np.roll(P, -1, 0) - P; L = np.sqrt((E * E).sum(1)); col = c.mean(0)
        for i in range(len(P)):
            if L[i] < .035: continue
            d = E[i] / L[i]; s = np.array((n[1] * d[2] - n[2] * d[1], n[2] * d[0] - n[0] * d[2], n[0] * d[1] - n[1] * d[0]))
            if ((P - P[i]) @ s).max() < least: continue
            q = d if (d[0] > 1e-6 or (abs(d[0]) <= 1e-6 and (d[1] > 1e-6 or (abs(d[1]) <= 1e-6 and d[2] > 0)))) else -d; p = P[i]; m = (p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0]); t0 = float(p @ q); t1 = float((p + E[i]) @ q)
            G.setdefault((math.floor(q[0] * 300 + .37), math.floor(q[1] * 300 + .37), math.floor(q[2] * 300 + .37), math.floor(m[0] * 45 + .37), math.floor(m[1] * 45 + .37), math.floor(m[2] * 45 + .37)), []).append((min(t0, t1), max(t0, t1), n, s, col, q, p - q * t0))
    out = []
    for L in G.values():
        if len(L) == 1: a, b, n, s, c, q, o = L[0]; out.append((o + q * a, o + q * b, c)); continue
        cut = sorted({round(x, 3) for l in L for x in l[:2]}); q, o = L[0][5], L[0][6]; run = None
        for a, b in zip(cut, cut[1:]):
            m = (a + b) / 2; S = [l for l in L if l[0] <= m <= l[1]]; ink = False
            for l in S:
                if not any(k is not l and l[2] @ k[2] > .69 and l[3] @ k[3] < -.5 for k in S): ink = True; break
            if ink and b - a > .012: run = (run[0], b, run[2]) if run else (a, b, S[0][4])
            elif run: out.append((o + q * run[0], o + q * run[1], run[2])); run = None
        if run: out.append((o + q * run[0], o + q * run[1], run[2]))
    return [l for l in out if np.linalg.norm(l[1] - l[0]) > .05]
_cache = {}
def model_edges(name):   # the hard edges of a model, once per kind
    if name not in _cache:
        r = load_raw(name); v = r["v"].reshape(-1, 3).astype(float); c = r["c"].reshape(-1, 4)[:, :3] ** 2; idx = r["i"].reshape(-1, 3); w, inv = np.unique(np.round(v, 3), axis=0, return_inverse=True); inv = inv.reshape(-1); T = inv[idx]; n = np.cross(v[idx[:, 2]] - v[idx[:, 0]], v[idx[:, 1]] - v[idx[:, 0]]); A = np.linalg.norm(n, axis=1); ok = A > 1e-9; T, n, idx = T[ok], n[ok] / A[ok][:, None], idx[ok]; E = {}
        for t, (a, b_, c_) in enumerate(T): [E.setdefault((min(p, q), max(p, q)), []).append(t) for p, q in ((a, b_), (b_, c_), (c_, a))]
        out = []
        for (a, b_), L in E.items():
            if a != b_ and np.linalg.norm(w[a] - w[b_]) > .07 and len(L) == 2 and n[L[0]] @ n[L[1]] < .5: out.append((a, b_, c[idx[L[0]]].mean(0)))
        _cache[name] = (w, out)
    return _cache[name]
def piece_edges(p):
    if p["k"].startswith(SKIP): return []
    w, L = model_edges(p["k"]); sc = np.array(p["s"] if hasattr(p["s"], "__len__") else [p["s"]] * 3, float); ca, sa = np.cos(p["r"]), np.sin(p["r"]); M = np.array([[ca, 0, sa], [0, 1, 0], [-sa, 0, ca]]); V = (w * sc) @ M.T + np.array(p["p"]); tint = 1. if p.get("tint") is None else p["tint"]; return [(V[a], V[b], c * tint) for a, b, c in L]
