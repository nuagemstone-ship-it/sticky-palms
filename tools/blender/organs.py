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
    if name == "brain":
        import bmesh
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
        for v in bm.verts:
            x, y, z = v.co
            fold = 0.045 * math.sin(x * 9 + 2.2 * math.sin(z * 5)) * math.sin(z * 8 + 1.7 * math.sin(y * 7))
            split = -0.16 * math.exp(-(x / 0.10) ** 2) * (1 if y > -0.2 else 0)
            r = 1 + fold + split
            v.co = (x * r * 0.062 * s + at[0], (y * r * 0.050 + 0.004) * s + at[1], z * r * 0.076 * s + at[2])
        m.add(bm, lambda f: c if (f.calc_center_median().x * 700 + f.calc_center_median().z * 420) % 2 < 1.5 else "#8f8a89", **k)
        return
    if name == "heart":
        import bmesh
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        for v in bm.verts:
            x, y, z = v.co
            w = 1.0 - 0.42 * max(0.0, -y) ** 1.4
            v.co = P((x * w * 0.031) + y * 0.010, y * 0.040, z * w * 0.027)
        m.add(bm, c, **k)
        m.tube([P(0.004, 0.030, 0.002), P(0.006, 0.050, 0.004), P(-0.006, 0.062, 0.010), P(-0.022, 0.058, 0.018)], [0.0095 * s, 0.0090 * s, 0.0085 * s, 0.0075 * s], 6, "#8a8588", **k)
        m.tube([P(-0.012, 0.026, -0.006), P(-0.018, 0.048, -0.010)], [0.0075 * s, 0.0065 * s], 6, "#5c575b", **k)
        return
    if name in ("lung_l", "lung_r"):
        side = -1 if name == "lung_l" else 1
        prof = [(-0.066, 0.010, 0.014), (-0.056, 0.026, 0.038), (-0.020, 0.030, 0.043), (0.020, 0.026, 0.036), (0.050, 0.017, 0.024), (0.064, 0.006, 0.009)]
        import bmesh
        bm = bmesh.new()
        rings = []
        for y, a, b in prof:
            r = []
            for i in range(9):
                t = math.tau * i / 9
                x = math.cos(t) * a
                if x * side < 0:
                    x *= 0.55
                r.append(bm.verts.new(P(x - side * 0.004 * (y / 0.06), y, math.sin(t) * b)))
            rings.append(r)
        for a, b in zip(rings, rings[1:]):
            for i in range(9):
                bm.faces.new((a[i], a[(i + 1) % 9], b[(i + 1) % 9], b[i]))
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
        m.add(bm, c, **k)
        return
    pts = [P(-0.030, 0.034, 0.004), P(-0.020, 0.026, 0.0), P(0.004, 0.018, -0.004), P(0.026, -0.002, -0.006), P(0.018, -0.024, -0.004), P(-0.010, -0.030, 0.0), P(-0.034, -0.022, 0.004), P(-0.050, -0.026, 0.008)]
    m.tube(pts, [r * s for r in (0.008, 0.014, 0.023, 0.027, 0.024, 0.017, 0.010, 0.007)], 8, c, **k)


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
