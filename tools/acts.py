"""Every movement of the people in the city, worked out joint by joint: python tools/acts.py  (after tools/blender/build.py people)
Walking and running plant their feet with two-bone legs, so nobody slides. Writes tools/raw/city/acts.bin (three texels per bone, one row per frame) and acts.json."""
import numpy as np, json, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); RAW = ROOT + "/tools/raw"
F = json.load(open(RAW + "/models/folk.json")); BONES = F["bones"]; J = np.array(F["joints"], float); B = {n: i for i, n in enumerate(BONES)}; NB = len(BONES); FPS = 30
PARENT = dict(chest="hips", head="chest", ual="chest", lal="ual", hal="lal", uar="chest", lar="uar", har="lar", thl="hips", shl="thl", ftl="shl", thr="hips", shr="thr", ftr="shr", prop="har")
THIGH, SHIN = np.linalg.norm(J[B["shl"]] - J[B["thl"]]), np.linalg.norm(J[B["ftl"]] - J[B["shl"]])
def rx(a): a = np.asarray(a, float); c, s, o, z = np.cos(a), np.sin(a), np.ones_like(a), np.zeros_like(a); return np.stack([np.stack([o, z, z], -1), np.stack([z, c, -s], -1), np.stack([z, s, c], -1)], -2)
def ry(a): a = np.asarray(a, float); c, s, o, z = np.cos(a), np.sin(a), np.ones_like(a), np.zeros_like(a); return np.stack([np.stack([c, z, s], -1), np.stack([z, o, z], -1), np.stack([-s, z, c], -1)], -2)
def rz(a): a = np.asarray(a, float); c, s, o, z = np.cos(a), np.sin(a), np.ones_like(a), np.zeros_like(a); return np.stack([np.stack([c, -s, z], -1), np.stack([s, c, z], -1), np.stack([z, z, o], -1)], -2)
class Act:
    """All angles in radians, as arrays over time. Arms: up = forwards and up, out = sideways, twist, bend = elbow. Legs by where the feet are, or by angles."""
    def __init__(s, secs, loop=True): s.n = max(2, round(secs * FPS)); s.loop = loop; s.t = np.arange(s.n + (1 if loop else 0)) / s.n; s.secs = secs; m = len(s.t); z = np.zeros(m); s.hip = np.tile(J[0], (m, 1)); s.a = {k: z.copy() for k in ("hx", "hy", "hz", "cx", "cy", "cz", "nx", "ny", "nz")}; s.arm = {k: [z + .06, z + .10, z.copy(), z + .28, z.copy(), z.copy()] for k in "lr"}; s.foot = {k: None for k in "lr"}; s.leg = {k: [z.copy(), z + .03, z.copy(), z + .04, z.copy()] for k in "lr"}
    def wave(s, k=1, ph=0.): return np.sin(2 * np.pi * (s.t * k + ph))
    def set(s, **k):
        for n, v in k.items():
            if n in ("x", "y", "z"): s.hip[:, "xyz".index(n)] = J[0]["xyz".index(n)] + v
            else: s.a[n] = s.a[n] * 0 + v
        return s
    def arms(s, side, up=None, out=None, twist=None, bend=None, wx=None, wz=None):
        for q in side:
            for i, v in enumerate((up, out, twist, bend, wx, wz)):
                if v is not None: s.arm[q][i] = s.t * 0 + v
        return s
    def legs(s, side, up=None, out=None, twist=None, bend=None, toe=None):
        for q in side:
            for i, v in enumerate((up, out, twist, bend, toe)):
                if v is not None: s.leg[q][i] = s.t * 0 + v
        return s
    def feet(s, side, x=None, y=0., z=0., pitch=0., turn=0.):
        """Where the ankle is: x sideways, y above standing, z backwards. The knee follows."""
        for q in side: sg = -1 if q == "l" else 1; s.foot[q] = [s.t * 0 + (abs(J[B["ftl"]][0]) if x is None else x) * sg, s.t * 0 + y, s.t * 0 + z, s.t * 0 + pitch, s.t * 0 + turn * -sg]
        return s
    def solve(s):
        m = len(s.t); G = np.zeros((m, NB, 3, 3)); P = np.zeros((m, NB, 3)); a = s.a
        G[:, 0] = ry(a["hy"]) @ rx(a["hx"]) @ rz(a["hz"]); P[:, 0] = s.hip
        def hang(b, R): p = B[PARENT[b]]; i = B[b]; P[:, i] = P[:, p] + np.einsum("tij,j->ti", G[:, p], J[i] - J[p]); G[:, i] = G[:, p] @ R
        hang("chest", ry(a["cy"]) @ rx(a["cx"]) @ rz(a["cz"])); hang("head", ry(a["ny"]) @ rx(a["nx"]) @ rz(a["nz"]))
        for q, sg in (("l", -1), ("r", 1)):
            up, out, tw, be, wx, wz = s.arm[q]; bind = rz(np.full(m, -sg * np.pi / 4)); u = B["ua" + q]; p = B["chest"]; P[:, u] = P[:, p] + np.einsum("tij,j->ti", G[:, p], J[u] - J[p]); A = G[:, p] @ rz(sg * out) @ rx(up) @ ry(-sg * tw); G[:, u] = A @ bind
            l, h = B["la" + q], B["ha" + q]; ln = lambda a_, b_: np.linalg.norm(J[b_] - J[a_]); P[:, l] = P[:, u] - A[..., 1] * ln(u, l); E = A @ rx(be); G[:, l] = E @ bind; P[:, h] = P[:, l] - E[..., 1] * ln(l, h); G[:, h] = E @ rx(wx) @ rz(sg * wz) @ bind
        P[:, B["prop"]] = P[:, B["har"]]; G[:, B["prop"]] = G[:, B["har"]]
        for q, sg in (("l", -1), ("r", 1)):
            t, k, f = B["th" + q], B["sh" + q], B["ft" + q]; P[:, t] = P[:, 0] + np.einsum("tij,j->ti", G[:, 0], J[t] - J[0])
            if s.foot[q] is not None:
                x, y, z, pitch, turn = s.foot[q]; goal = np.stack([x, J[f][1] + y, J[f][2] + z], 1); d = goal - P[:, t]; L = np.linalg.norm(d, axis=1); Lm = np.minimum(L, (THIGH + SHIN) * .998); u = d / L[:, None]; fwd = np.stack([np.sin(turn) * 0 + sg * .10, np.zeros(m), -np.ones(m)], 1) @ np.eye(3); fwd = np.einsum("tij,tj->ti", ry(turn), fwd); side = np.cross(u, fwd); side /= np.linalg.norm(side, axis=1)[:, None]; fw = np.cross(side, u); ca = np.clip((THIGH ** 2 + Lm ** 2 - SHIN ** 2) / (2 * THIGH * Lm), -1, 1); sa = np.sqrt(1 - ca ** 2); knee = P[:, t] + u * (THIGH * ca)[:, None] + fw * (THIGH * sa)[:, None]; ank = P[:, t] + u * Lm[:, None]
                def frame(p_, q_, j0, j1):   # turns the bone from how it was built to where it should point
                    y1 = (q_ - p_) / np.linalg.norm(q_ - p_, axis=1)[:, None]; x1 = side; z1 = np.cross(x1, y1); z1 /= np.linalg.norm(z1, axis=1)[:, None]; x1 = np.cross(y1, z1); M1 = np.stack([x1, y1, z1], -1); y0 = (J[j1] - J[j0]) / np.linalg.norm(J[j1] - J[j0]); x0 = np.array([1., 0, 0]); z0 = np.cross(x0, y0); z0 /= np.linalg.norm(z0); x0 = np.cross(y0, z0); M0 = np.stack([x0, y0, z0], -1); return M1 @ M0.T
                P[:, k] = knee; P[:, f] = ank; G[:, t] = frame(P[:, t], knee, t, k); G[:, k] = frame(knee, ank, k, f); G[:, f] = ry(turn) @ rx(pitch)
            else:
                up, out, tw, be, toe = s.leg[q]; G[:, t] = G[:, 0] @ rz(sg * out) @ rx(up) @ ry(-sg * tw); P[:, k] = P[:, t] + np.einsum("tij,j->ti", G[:, t], J[k] - J[t]); G[:, k] = G[:, t] @ rx(-be); P[:, f] = P[:, k] + np.einsum("tij,j->ti", G[:, k], J[f] - J[k]); G[:, f] = G[:, k] @ rx(toe)
        T = P - np.einsum("tbij,bj->tbi", G, J); return np.concatenate([G, T[..., None]], -1), P
ACTS = {}
def act(name, secs, loop=True, speed=0., **kw): a = Act(secs, loop); a.name = name; a.speed = speed; ACTS[name] = a; return a
smooth = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
def keys(a, *K):
    """Smooth way through (time 0..1, value) points."""
    t, v = zip(*K); o = np.full(len(a.t), float(v[0]))
    for (t0, v0), (t1, v1) in zip(K, K[1:]): m = a.t >= t0; o[m] = v0 + (v1 - v0) * smooth((a.t[m] - t0) / max(1e-6, t1 - t0))
    return o
def gait(a, speed, lift, stance=.60, wide=.052, heel=.30, toe=.70, bounce=.028, sink=.030, lean=0., out=.0):
    """Steps: each foot stands still on the ground while the body moves over it, then swings forwards in a bow."""
    step = speed * a.secs * stance
    for q, ph in (("l", 0.), ("r", .5)):
        p = (a.t + ph) % 1.; st = p < stance; u = p / stance; w = (p - stance) / (1 - stance); z = np.where(st, -step / 2 + step * u, step / 2 - step * smooth(w)); y = np.where(st, 0., np.sin(np.pi * np.clip(w, 0, 1)) ** .8 * lift); pitch = np.where(st, heel * (1 - smooth(u / .22)) - toe * smooth((u - .62) / .38), -toe * (1 - smooth(w / .55)) + heel * smooth((w - .5) / .5)); y = y + np.where(st, .055 * smooth((u - .62) / .38) * toe, .055 * toe * (1 - smooth(w / .5))); a.feet(q, wide, y, z, pitch, out)
    a.set(y=-sink + bounce * np.cos(4 * np.pi * (a.t - stance / 2 - .02)) * -1); a.speed = speed; return a
def build():
    P2 = 2 * np.pi
    # ---- standing about ----
    a = act("idle", 4.); w = a.wave(); b = a.wave(2); a.set(x=.012 * w, y=-.006 + .003 * b, hz=.03 * w, cz=-.05 * w, cx=.02 * b, nz=.03 * w, ny=.10 * a.wave(1, .2)).arms("lr", up=.02 + .03 * b, out=.13, bend=.30 + .05 * b).feet("l", .075, turn=.12).feet("r", .075, turn=.12)
    a = act("wait", 5.); w = a.wave(); a.set(x=.030 + .004 * w, y=-.010, hz=.10, cz=-.12, cx=.03, nz=.06, ny=.35 * a.wave(1, .1)).arms("l", up=-.10, out=.62, twist=.9, bend=1.65, wx=.3).arms("r", up=.05, out=.12, bend=.25).feet("l", .105, z=-.03, turn=.35).feet("r", .068, turn=.05)
    a = act("cross", 5.); w = a.wave(2); a.set(y=-.006, cx=.03 + .015 * w, nx=-.02, ny=.22 * a.wave(1, .3)).arms("l", up=.62, out=-.05, twist=-.75, bend=1.62 + .02 * w).arms("r", up=.70, out=-.10, twist=-.80, bend=1.50 + .02 * w).feet("lr", .085, turn=.2)
    a = act("phone", 4.); b = a.wave(2); a.set(y=-.006, x=.01 * a.wave(), cx=-.08, nx=-.40 + .02 * b, ny=-.10).arms("r", up=.72, out=.02, twist=-.35, bend=1.62 + .03 * a.wave(7) * (.5 + .5 * a.wave()), wx=.15).arms("l", up=.05, out=.12, bend=.30).feet("lr", .072, turn=.12)
    a = act("call", 5.); g = a.wave(3) * (.5 + .5 * a.wave(1, .25)); a.set(y=-.006, x=.014 * a.wave(), hz=.03 * a.wave(), cy=.10 * a.wave(1, .1), nz=-.12, ny=-.08 + .12 * a.wave(1, .4), nx=.04 * a.wave(2)).arms("r", up=.95, out=.40, twist=-.2, bend=2.42, wx=.2).arms("l", up=.40 + .25 * g, out=.22 + .12 * g, twist=.2, bend=1.15 + .45 * g).feet("lr", .078, turn=.15)
    a = act("talk", 4.); g = a.wave(2); h = a.wave(3, .2); a.set(y=-.005, x=.012 * a.wave(), cy=.10 * a.wave(1, .3), cx=.03 * g, nx=.08 * h, ny=.10 * a.wave(1, .1), nz=.05 * g).arms("r", up=.55 + .30 * g, out=.28 + .15 * h, twist=.3, bend=1.25 + .35 * h, wx=.2 * g).arms("l", up=.35 + .28 * h, out=.24 + .12 * g, twist=.3, bend=1.05 + .40 * g, wx=.2 * h).feet("lr", .078, turn=.16)
    a = act("laugh", 3.); h = np.abs(a.wave(4)); a.set(y=-.012 - .008 * h, cx=.10 + .10 * h, nx=.16 + .10 * h, cz=.03 * a.wave()).arms("l", up=.55, out=.05, twist=-.6, bend=1.7).arms("r", up=.25, out=.25, bend=.7 + .2 * h).feet("lr", .08, turn=.15)
    a = act("wave", 1.6); a.set(y=-.004, cz=-.05).arms("r", up=.35, out=2.35 + .10 * a.wave(3), twist=.2, bend=.45 + .38 * a.wave(3), wz=.2 * a.wave(3)).arms("l", up=.04, out=.12, bend=.3).feet("lr", .075, turn=.12)
    a = act("clap", 1.0); k = .5 + .5 * a.wave(2); a.set(y=-.006 + .006 * k, cx=.05).arms("lr", up=1.05, out=-.12 + .24 * k, twist=-.45, bend=1.10).feet("lr", .078, turn=.12)
    a = act("dance", 2.); w = a.wave(); b = a.wave(2); a.set(x=.040 * w, y=-.030 + .018 * a.wave(4, .1), hz=.16 * w, hy=.18 * b, cz=-.18 * w, cy=-.24 * b, nz=.10 * w, ny=.12 * b).arms("l", up=1.0 + .65 * b, out=.45, twist=.2, bend=1.45).arms("r", up=1.0 - .65 * b, out=.45, twist=.2, bend=1.45).feet("l", .105, y=.02 * np.clip(b, 0, 1), turn=.2).feet("r", .105, y=.02 * np.clip(-b, 0, 1), turn=.2)
    a = act("dance2", 1.6); b = a.wave(2); h = np.abs(a.wave(2)); a.set(y=-.035 + .035 * h, hy=.30 * a.wave(), cy=-.12 * a.wave(), nx=.10 * b).arms("lr", up=.30, out=2.55 + .25 * b, twist=.1, bend=.55 + .25 * b).feet("lr", .095, y=.035 * h, turn=.2)
    # ---- walking ----
    def walk(name, secs, speed, lift=.055, bounce=.020, swing=.62, **kw):
        a = gait(act(name, secs), speed, lift, bounce=bounce, **kw); s = np.sin(P2 * (a.t - .05)); a.set(hy=.12 * s, cy=-.24 * s, hz=.05 * a.wave(1, .25), cz=-.06 * a.wave(1, .25), cx=-.03 + .03 * a.wave(2, .1), nx=.03 - .05 * a.wave(2, .15), ny=.10 * s, nz=.04 * a.wave(1, .3), x=.010 * a.wave(1, .25)); a.arms("l", up=-swing * s, out=.14, bend=.42 + .26 * np.clip(-s, 0, 1)).arms("r", up=swing * s, out=.14, bend=.42 + .26 * np.clip(s, 0, 1)); return a
    walk("walk", .92, .78); a = walk("stroll", 1.16, .60, .045, .024, .42); a.set(cx=.05, nx=.03); a = walk("strut", .86, .92, .07, .034, .80); a.set(cx=.06 + .03 * a.wave(2), hz=.10 * a.wave(1, .25)); a.arms("lr", out=.28)
    a = walk("walkphone", 1.06, .62, .042, .016, .3); a.set(cx=-.08, nx=-.42).arms("r", up=.72, out=.02, twist=-.35, bend=1.62, wx=.15)
    a = walk("walkcall", 1.0, .68, .05, .018, .45); a.set(nz=-.12).arms("r", up=.95, out=.40, twist=-.2, bend=2.42, wx=.2)
    a = walk("carry", .98, .70, .05, .018, .35); a.arms("r", up=.10, out=.16, bend=.35)
    def run(name, secs, speed, lift=.15, bounce=.05, **kw): a = gait(act(name, secs), speed, lift, stance=.40, heel=.25, toe=.95, bounce=bounce, sink=.045, wide=.042); s = np.sin(P2 * (a.t - .03)); a.set(hy=.16 * s, cy=-.34 * s, cx=-.16, nx=.12, ny=.16 * s, hz=.05 * a.wave(1, .25)); a.arms("l", up=-.95 * s + .10, out=.20, bend=1.55).arms("r", up=.95 * s + .10, out=.20, bend=1.55); return a
    run("jog", .62, 1.7); run("run", .48, 3.1, .17, .055)
    a = run("panic", .44, 2.9, .19, .065); w = a.wave(2); a.set(cx=-.05, nx=.20, nz=.14 * a.wave()).arms("l", up=.3 + .30 * a.wave(1, .2), out=2.55 + .25 * w, bend=.55 + .45 * a.wave(1, .1)).arms("r", up=.3 - .30 * a.wave(1, .2), out=2.55 - .25 * w, bend=.55 - .45 * a.wave(1, .1))
    a = run("panic2", .46, 2.8, .17, .06); a.set(cx=-.26, nx=.06, ny=.10 * a.wave()).arms("lr", up=1.9, out=.55, twist=-.55, bend=2.15)
    # ---- sitting and lying ----
    def sit(name, secs, h=.300): a = act(name, secs); a.set(y=h + .075 - J[0][1], z=.03, hx=.10, cx=-.02).feet("l", .066, z=-.200, turn=.10).feet("r", .066, z=-.185, turn=.10).arms("lr", up=.50, out=.10, twist=-.15, bend=.62); return a
    a = sit("sit", 5.); a.set(cx=.03 + .02 * a.wave(2), ny=.35 * a.wave(1, .1), nx=.03, cz=.02 * a.wave())
    a = sit("sitphone", 4.); a.set(cx=-.12, nx=-.40 + .02 * a.wave(2)).arms("r", up=.75, out=.02, twist=-.4, bend=1.45 + .03 * a.wave(7)).arms("l", up=.62, out=.04, twist=-.5, bend=.95)
    a = sit("sittalk", 4.); g = a.wave(2); a.set(cx=.02, cy=.25 + .05 * g, ny=.40 + .06 * a.wave(3), nx=.07 * a.wave(3)).arms("r", up=.75 + .25 * g, out=.24, twist=.2, bend=1.25 + .3 * a.wave(3)).arms("l", up=.5, out=.12, bend=.7)
    a = act("lie", 5.); a.set(y=.125 - J[0][1], hx=1.52, cx=-.22 + .015 * a.wave(), nx=-.22, ny=.12 * a.wave(1, .2)).arms("lr", up=2.75, out=.35, twist=.2, bend=1.75).legs("l", up=.03, out=.08, bend=.06).legs("r", up=.52, out=.06, bend=1.02, toe=.35)
    a = act("lounge", 5.); a.set(y=.250 - J[0][1], z=.02, hx=.86, cx=-.10 + .012 * a.wave(), nx=-.18, ny=.18 * a.wave(1, .3)).arms("l", up=2.6, out=.45, twist=.2, bend=1.95).arms("r", up=.25, out=.15, bend=.55).legs("lr", up=.90, out=.05, bend=.10, toe=.15)
    a = act("behind", 5.); a.set(y=-.004, cx=-.05 + .015 * a.wave(2), ny=.22 * a.wave(1, .2), nx=-.03).arms("lr", up=.62, out=.16, twist=-.25, bend=.70 + .02 * a.wave(2)).feet("lr", .078, turn=.12)
    # ---- trouble ----
    a = act("handsup", 1.2); w = a.wave(4); a.set(y=-.030 + .004 * w, cx=.05, nx=.02, nz=.02 * w).arms("lr", up=.25, out=2.35 + .035 * w, twist=.1, bend=.62 + .05 * a.wave(3)).feet("lr", .085, turn=.15)
    a = act("cower", 1.0); w = a.wave(5); a.set(y=-.215 + .004 * w, z=.02, hx=-.25, cx=-.62, nx=-.35, x=.004 * w).arms("lr", up=2.05, out=.30, twist=-.55, bend=2.10).feet("l", .080, z=-.03, turn=.2).feet("r", .080, z=.09, pitch=-.6, turn=.1)
    a = act("film", 3.); w = a.wave(2); a.set(y=-.014, x=.008 * a.wave(), cx=.03, nx=.02 + .01 * w).arms("r", up=1.32 + .02 * w, out=-.08, twist=-.1, bend=.62, wx=.35).arms("l", up=1.12 + .02 * w, out=-.22, twist=-.35, bend=.90).feet("l", .085, z=-.05, turn=.1).feet("r", .080, z=.06, turn=.25)
    a = act("point", 2.); w = a.wave(3); a.set(y=-.012, cy=.12, cx=-.06, nx=.03).arms("r", up=1.42 + .10 * w, out=.05, bend=.12 + .10 * w).arms("l", up=-.1, out=.6, twist=.9, bend=1.6).feet("l", .080, z=-.07, turn=.1).feet("r", .085, z=.07, turn=.3)
    a = act("angry", 1.4); w = a.wave(2); a.set(y=-.012 + .010 * np.abs(w), cx=-.10 + .04 * w, nx=.05 * w, cz=.05 * a.wave()).arms("r", up=1.05 + .40 * w, out=.18, bend=1.35 - .30 * w).arms("l", up=.55 - .2 * w, out=.35, bend=1.3).feet("l", .09, z=-.05, turn=.1).feet("r", .085, z=.05, turn=.2)
    a = act("guard", .7); w = a.wave(2); a.set(y=-.040 + .012 * w, cy=-.35, cx=-.10, ny=.32, nx=-.05).arms("l", up=1.10, out=.10, twist=-.2, bend=1.75 + .08 * w).arms("r", up=.85, out=.20, twist=-.2, bend=2.05 + .08 * w).feet("l", .075, z=-.11, turn=.1).feet("r", .085, z=.10, turn=.6)
    a = act("punch", .62, False); k = keys(a, (0, 0), (.22, -.4), (.42, 1), (.60, .9), (1, 0)); a.set(y=-.040, cy=-.35 + .85 * np.clip(k, -.4, 1), cx=-.10 - .10 * k, ny=.32 - .60 * k, z=-.05 * k).arms("r", up=.85 + .70 * k, out=.20 - .22 * k, twist=-.2, bend=2.05 - 1.90 * np.clip(k, 0, 1)).arms("l", up=1.10 - .3 * k, out=.15, twist=-.2, bend=1.75).feet("l", .075, z=-.11, turn=.1).feet("r", .085, z=.10, pitch=-.4 * np.clip(k, 0, 1), turn=.4)
    a = act("stumble", .70, False); k = keys(a, (0, 0), (.25, 1), (.6, .5), (1, 0)); a.set(y=-.03 * k, z=.05 * k, hx=.16 * k, cx=.20 * k, nx=-.14 * k).arms("lr", up=.2 + .9 * k, out=.2 + .9 * k, bend=.5).feet("l", .08, y=.05 * keys(a, (0, 0), (.2, 1), (.4, 0), (1, 0)), z=.10 * keys(a, (0, 0), (.35, 1), (1, 0))).feet("r", .08, y=.05 * keys(a, (.4, 0), (.6, 1), (.8, 0), (1, 0)), z=.02)
    # getting up: off your back, or off your belly. The game blends into the first frame from however they fell.
    a = act("upback", 1.7, False); r = keys(a, (0, 1.50), (.30, .62), (.62, -.30), (1, 0)); a.set(y=keys(a, (0, -.385), (.30, -.375), (.60, -.225), (1, -.004)), z=keys(a, (0, .0), (1, 0)), hx=r, cx=keys(a, (0, 0), (.30, -.35), (.65, -.55), (1, 0)), nx=keys(a, (0, -.1), (.35, -.2), (.7, .25), (1, 0)), hy=.15 * a.wave(1)).arms("lr", up=keys(a, (0, .2), (.30, -.75), (.62, .55), (1, .06)), out=keys(a, (0, .6), (.3, .35), (.62, .35), (1, .12)), bend=keys(a, (0, .3), (.3, .25), (.62, .3), (1, .3))); f = a.t > .30
    for q, z0 in (("l", -.02), ("r", .05)): a.feet(q, .08, y=keys(a, (0, .0), (.2, .03), (.45, 0), (1, 0)), z=keys(a, (0, -.36), (.45, -.13 + z0), (.75, z0), (1, 0)), turn=.12)
    a = act("upfront", 1.6, False); a.set(y=keys(a, (0, -.385), (.30, -.30), (.62, -.20), (1, -.004)), hx=keys(a, (0, -1.50), (.35, -1.15), (.65, -.45), (1, 0)), cx=keys(a, (0, .05), (.35, -.10), (.65, -.45), (1, 0)), nx=keys(a, (0, .1), (.4, .3), (1, 0))).arms("lr", up=keys(a, (0, 2.4), (.18, 1.5), (.40, 1.62), (.65, .8), (1, .06)), out=keys(a, (0, .4), (.4, .25), (1, .12)), bend=keys(a, (0, .8), (.18, 1.5), (.42, .25), (1, .3)))
    for q, z0 in (("l", -.02), ("r", .06)): a.feet(q, .08, y=keys(a, (0, .02), (.35, .02), (.6, 0), (1, 0)), z=keys(a, (0, .38), (.35, .24), (.68, z0), (1, 0)), pitch=keys(a, (0, -1.2), (.4, -.9), (.7, -.2), (1, 0)), turn=.1)
    a = act("dizzy", 2.); w = a.wave(); b = a.wave(1, .25); a.set(y=-.02, x=.02 * w, hz=.08 * w, hx=.06 * b, cz=.06 * b, nx=.12 * b, nz=.18 * w).arms("r", up=1.8, out=.5, twist=-.4, bend=2.2).arms("l", up=.2, out=.35 + .1 * w, bend=.5).feet("lr", .095, turn=.2)
    # ---- the police, and anybody with a weapon ----
    a = act("aim", 2.); w = a.wave(2); a.set(y=-.028 + .003 * w, cx=-.05, cy=.02, nx=.02).arms("r", up=1.50 + .012 * w, out=-.10, twist=-.05, bend=.10).arms("l", up=1.38 + .012 * w, out=-.42, twist=-.25, bend=.42).feet("l", .085, z=-.07, turn=.1).feet("r", .090, z=.08, turn=.35)
    a = gait(act("aimwalk", .80), .95, .05, bounce=.010, sink=.040); a.set(cx=-.06, nx=.02).arms("r", up=1.50, out=-.10, twist=-.05, bend=.12).arms("l", up=1.38, out=-.42, twist=-.25, bend=.45)
    a = run("gunrun", .46, 3.2, .16, .05); s = np.sin(P2 * a.t); a.arms("r", up=1.05 + .15 * s, out=.05, twist=-.2, bend=1.05).arms("l", up=.90 + .15 * s, out=-.15, twist=-.4, bend=1.25)
    a = act("radio", 3.); a.set(y=-.006, x=.008 * a.wave(), nz=.16, nx=-.10, ny=.18 + .10 * a.wave(1, .2), cy=.06).arms("r", up=.95, out=.02, twist=-.75, bend=2.20).arms("l", up=-.05, out=.55, twist=.9, bend=1.6).feet("lr", .085, turn=.2)
    a = act("lookout", 3.); a.set(y=-.010, cy=.35 * a.wave(1), ny=.60 * a.wave(1, .02), nx=.02).arms("r", up=-.02, out=.38, twist=.6, bend=1.05).arms("l", up=1.55, out=.55, twist=-.5, bend=1.95 + .03 * a.wave(2)).feet("lr", .085, turn=.2)
    a = act("arrest", .9, False); k = keys(a, (0, 0), (.35, 1), (.75, 1), (1, .2)); a.set(y=-.03 * k, cx=-.30 * k, z=-.04 * k).arms("lr", up=.1 + 1.25 * k, out=.25 - .30 * k, bend=.4 + .15 * k).feet("l", .08, z=-.08, turn=.1).feet("r", .085, z=.08, turn=.3)
def main():
    build(); rows, info, at = [], {}, 0
    for n, a in ACTS.items():
        M, P = a.solve(); lo = P[..., 1].min(); m = len(M); rows.append(M.reshape(m, NB * 3, 4)); info[n] = dict(at=at, n=a.n, loop=a.loop, secs=a.secs, speed=round(a.speed, 3)); at += m
    R = np.concatenate(rows).astype("<f2"); os.makedirs(RAW + "/city", exist_ok=True); R.tofile(RAW + "/city/acts.bin"); json.dump(dict(w=NB * 3, h=int(at), fps=FPS, bones=BONES, joints=F["joints"], parts=F["parts"], acts=info), open(RAW + "/city/acts.json", "w")); print(len(ACTS), "movements,", at, "frames,", R.nbytes // 1024, "KB")
if __name__ == "__main__": main()
