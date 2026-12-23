"""Brain, heart, lungs, stomach: plain solid shapes in greys, like an anatomy model. They sit inside the skeleton
(rest pose, one shell each) and exist a second time around their own middle, to pick up."""
import math
import numpy as np
from kit import Model
from skeleton import on

GREY = {"brain": "#a9a4a2", "heart": "#6d686c", "lung_l": "#8b8688", "lung_r": "#8b8688", "stomach": "#7c777a"}
MID = {"brain": (0, 0.612, 0.014), "heart": (-0.014, 0.302, -0.030), "lung_l": (-0.060, 0.318, -0.004), "lung_r": (0.060, 0.318, -0.004), "stomach": (0.018, 0.222, -0.020)}


def shape(m, name, at, s, skin=None):
    k = dict(skin=skin, tint=0.05) if skin else dict(tint=0.05)
    P = lambda x, y, z: (at[0] + x * s, at[1] + y * s, at[2] + z * s)
    c = GREY[name]
    import bmesh
    if name == "brain":
        # two halves with deep winding folds, light on the ridges and dark between them
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
        deep = {}
        for v in bm.verts:
            x, y, z = v.co
            w = math.sin(8.5 * y + 2.6 * math.sin(2.6 * z + 1.2 * abs(x)) + 1.5 * math.sin(4.1 * z - 2.0 * abs(x) + 1.0) + 2.5 * abs(x))
            fold = min(1.0, abs(w) / 0.60)                       # 0 in a groove, 1 on a ridge
            gap = math.exp(-(x / 0.085) ** 2) * (1 if y > -0.35 else 0.3)
            r = 1.0 - 0.14 * (1 - fold) - 0.30 * gap
            deep[v] = fold * (1 - 0.8 * gap)
            v.co = P((x * r + (0.05 if x > 0 else -0.05) * (1 - gap)) * 0.058, y * r * 0.050 + 0.006, z * r * 0.075)
        dim = lambda f: sum(deep[v] for v in f.verts) / 3
        m.add(bm, lambda f: "#cfc8c3" if dim(f) > 0.72 else ("#8d8685" if dim(f) > 0.50 else "#38343a"), **k)
        m.ball(0.026 * s, P(0, -0.036, 0.046), "#8d8685", scale=(1.35, 0.72, 0.9), sub=2, **k)
        m.tube([P(0, -0.030, 0.020), P(0, -0.052, 0.026), P(0, -0.070, 0.024)], [0.014 * s, 0.011 * s, 0.008 * s], 7, "#b4adaa", **k)
        return
    if name == "heart":
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
        deep = {}
        for v in bm.verts:
            x, y, z = v.co
            w = 1.0 - 0.46 * max(0.0, -y) ** 1.3
            seam = math.exp(-((x * 0.8 + y * 0.45 - 0.05) / 0.09) ** 2) if z < 0.35 else 0.0       # between the two chambers
            belt = math.exp(-((y - 0.42 + 0.15 * x) / 0.10) ** 2)
            g = max(seam, belt)
            deep[v] = g
            r = 1.0 - 0.13 * g
            v.co = P((x * w * 0.034 * r) + y * 0.010, y * 0.042 * r, z * w * 0.029 * r)
        m.add(bm, lambda f: "#3d393d" if sum(deep[v] for v in f.verts) / 3 > 0.45 else ("#8b8588" if f.calc_center_median().x > at[0] else "#777175"), **k)
        m.tube([P(0.004, 0.030, 0.002), P(0.006, 0.052, 0.004), P(-0.006, 0.066, 0.010), P(-0.024, 0.060, 0.018)], [0.0110 * s, 0.0105 * s, 0.0095 * s, 0.0085 * s], 8, "#b3adaf", **k)
        m.tube([P(-0.014, 0.026, -0.006), P(-0.021, 0.050, -0.010)], [0.0085 * s, 0.0075 * s], 7, "#5c575b", **k)
        m.tube([P(0.019, 0.026, 0.004), P(0.030, 0.042, 0.006)], [0.0070 * s, 0.0058 * s], 7, "#5c575b", **k)
        return
    if name in ("lung_l", "lung_r"):
        # lobes with a deep slanted cut between them, and a stub of the windpipe
        side = -1 if name == "lung_l" else 1
        prof = [(-0.070, 0.012, 0.016), (-0.064, 0.027, 0.036), (-0.048, 0.034, 0.046), (-0.026, 0.034, 0.046), (-0.006, 0.032, 0.043), (0.000, 0.026, 0.036), (0.006, 0.031, 0.041),
            (0.026, 0.027, 0.036), (0.046, 0.020, 0.027), (0.061, 0.011, 0.015), (0.068, 0.004, 0.006)]
        bm = bmesh.new()
        rings, deep = [], {}
        n = 14
        for y, a, b in prof:
            r = []
            for i in range(n):
                t = math.tau * i / n
                x, z = math.cos(t) * a, math.sin(t) * b
                if x * side < 0:
                    x *= 0.42                                        # flat towards the heart
                lean = z * 0.62 * math.exp(-(y / 0.045) ** 2)       # the cut runs down to the front
                v = bm.verts.new(P(x - side * 0.004 * (y / 0.06), y - lean, z))
                deep[v] = 1.0 if y == 0.0 else 0.0
                r.append(v)
            rings.append(r)
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
        m.add(bm, lambda f: "#47434a" if sum(deep[v] for v in f.verts) / len(f.verts) > 0.36 else "#a09a9d", **k)
        m.tube([P(-side * 0.010, 0.020, 0.002), P(-side * 0.024, 0.034, 0.002)], [0.0075 * s, 0.0065 * s], 7, "#c2bcb8", **k)
        return
    pts = [P(-0.030, 0.034, 0.004), P(-0.020, 0.026, 0.0), P(0.004, 0.018, -0.004), P(0.026, -0.002, -0.006), P(0.018, -0.024, -0.004), P(-0.010, -0.030, 0.0), P(-0.034, -0.022, 0.004), P(-0.050, -0.026, 0.008)]
    m.tube(pts, [r * s for r in (0.008, 0.014, 0.023, 0.027, 0.024, 0.017, 0.010, 0.007)], 9, c, **k)
    for i in (2, 3, 4):              # folds round the belly of it
        m.ring(0.0245 * s, 0.0032 * s, pts[i], "#524d52", seg=10, side=4, axis="y", r=(0, 0, [35, 75, 120][i - 2]), **k)


def build():
    m = Model("organs")
    for n in ("brain", "heart", "lung_l", "lung_r", "stomach"):
        k = m.shell
        shape(m, n, MID[n], 1.0, on(2 if n == "brain" else 1))
        # everything of one organ counts as one shell
        number = ["brain", "heart", "lung_l", "lung_r", "stomach"].index(n)
        m.tris = [(t[0], t[1], t[2], t[3], [(*w[:3], number, *w[4:]) if w[3] >= k and w[3] < 900 and not getattr(t, "done", 0) else w for w in t[4]]) if t[4][0][3] >= k else t for t in m.tris]
        m.shell = 100 + number * 10
    m.save(ao=0.35, reach=0.05)
    for n in ("brain", "heart", "lung_l", "stomach"):
        a = Model("organ_" + n)
        shape(a, n, (0, 0, 0), 1.0)
        a.save(ao=0.35, reach=0.05)


if __name__ == "__main__":
    build()
