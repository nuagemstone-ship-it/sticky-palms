"""The skeleton inside every body. Same rest pose and the same bones as body.py, every piece belongs to one bone.
Each joint also has a splintered end on both sides. You only see those once the joint is torn."""
import math
import numpy as np
from kit import Model, rgb
from body import frame

BONE, OLD, HOLE = "#e6e0d2", "#cfc7b6", "#17151a"


def on(b):
    return lambda p: (b, b, 0.0, 0)


def spine(m, y0, y1, n, b, r=0.017, z=0.035, back=1.0):
    for i in range(n):
        y = y0 + (y1 - y0) * (i + 0.5) / n
        h = (y1 - y0) / n
        m.cyl(r, r * 0.92, h * 0.72, (0, y, z), BONE, "y", 6, skin=on(b))
        m.box((0.012, h * 0.45, 0.030 * back), (0, y - h * 0.1, z + 0.011 + 0.015 * back), OLD, 0, r=(-25, 0, 0), skin=on(b), taper=(0.6, 0.6))
        for s in (-1, 1):
            m.box((0.026, h * 0.34, 0.010), (s * 0.022, y, z + 0.010), OLD, 0, r=(0, -20 * s, 10 * s), skin=on(b))


def pelvis(m):
    spine(m, 0.075, 0.178, 3, 0)
    for s in (-1, 1):
        # the wing: a curved plate
        for k, (x, y, z, w, h, a) in enumerate([(0.040, 0.088, 0.028, 0.046, 0.052, 18), (0.070, 0.092, 0.006, 0.040, 0.060, 48), (0.086, 0.090, -0.026, 0.034, 0.050, 78)]):
            m.box((w, h, 0.013), (s * x, y, z), BONE if k % 2 else OLD, 0, r=(-12, s * a, s * -10), skin=on(0), taper=(1.15, 1.0))
        m.tube([(s * 0.066, 0.064, 0.002), (s * 0.052, 0.040, -0.020), (s * 0.026, 0.036, -0.046), (0, 0.046, -0.056)], [0.013, 0.012, 0.010, 0.010], 6, BONE, skin=on(0))
        m.ring(0.018, 0.007, (s * 0.044, 0.030, -0.004), OLD, 9, 5, "x", (0, 0, s * 30), skin=on(0))
        m.ball(0.018, (s * 0.080, 0.058, -0.004), BONE, sub=1, skin=on(0))
    m.prism([(0.020, 0.080), (-0.020, 0.080), (-0.009, 0.018), (0.009, 0.018)], 0.016, (0, 0, 0.040), OLD, 0.004, plane="xy", skin=on(0))


def ribs(m):
    spine(m, 0.192, 0.402, 6, 1)
    rows = [(0.372, 0.066, 0.052, 0.006), (0.346, 0.094, 0.066, 0.014), (0.317, 0.110, 0.074, 0.022), (0.286, 0.116, 0.077, 0.030), (0.255, 0.112, 0.074, 0.036), (0.226, 0.098, 0.064, 0.040)]
    for i, (y, a, b, drop) in enumerate(rows):
        for s in (-1, 1):
            pts = []
            end = 1.0 if i < 5 else 0.62
            for k in range(6):
                t = k / 5 * end
                ang = math.radians(75 - 165 * t)       # from the spine round to the front
                pts.append((s * math.cos(ang) * a, y - drop * math.sin(t * math.pi * 0.62), math.sin(ang) * b + 0.004))
            pts[0] = (s * 0.014, y, 0.040)
            if i < 5:
                pts.append((s * 0.013, y - drop * 0.62, -b - 0.001))
            m.tube(pts, [0.0062, 0.0070, 0.0074, 0.0070, 0.0066, 0.0062, 0.0058][:len(pts)], 4, BONE if (i + (s > 0)) % 2 else OLD, skin=on(1))
    m.prism([(0.015, 0.372), (-0.015, 0.372), (-0.011, 0.320), (-0.013, 0.262), (0, 0.236), (0.013, 0.262), (0.011, 0.320)], 0.010, (0, 0, -0.078), BONE, 0.002, plane="xy", skin=on(1))
    for s in (-1, 1):
        m.tube([(s * 0.010, 0.374, -0.074), (s * 0.052, 0.384, -0.062), (s * 0.096, 0.374, -0.030), (s * 0.120, 0.364, -0.004)], [0.0080, 0.0072, 0.0075, 0.0085], 6, BONE, skin=on(1))
        m.prism([(0.002, 0.040), (-0.030, 0.034), (-0.018, -0.046), (0.004, -0.028)], 0.007, (s * 0.074, 0.318, 0.066), OLD, 0.002, r=(-4, s * 78, 0), skin=on(1))     # shoulder blade, flat under the skin


def skull(m):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        k = 1.0 - 0.36 * max(0.0, -y) ** 1.3                                   # narrow towards the teeth
        px, py, pz = x * 0.096 * k, y * 0.104 + 0.598, z * 0.106 + 0.006
        if z < 0:
            pz = max(pz, -0.090 + 0.35 * abs(px) ** 1.25 - 0.10 * max(0.0, -y) * 0.1)
            for s in (-1, 1):                                                   # two round eye sockets, pressed in
                d = math.hypot((px - s * 0.036) / 0.0285, (py - 0.572) / 0.0270)
                if d < 1.25:
                    pz += 0.040 * max(0.0, min(1.0, (1.25 - d) / 0.42))
        v.co = (px, py, pz)
    def tone(f):
        c = f.calc_center_median()
        for s in (-1, 1):
            if c.z < 0.0 and math.hypot((c.x - s * 0.036) / 0.0285, (c.y - 0.572) / 0.0270) < 0.93:
                return HOLE
        return BONE
    m.add(bm, tone, skin=on(2), tint=0.03)
    for s in (-1, 1):                                                           # clean, dark sockets
        ring = [(s * 0.036 + math.cos(math.tau * i / 12) * 0.0262, 0.572 + math.sin(math.tau * i / 12) * 0.0248, -0.0800 + 0.10 * abs(math.cos(math.tau * i / 12) * 0.0262 + s * 0.036) - 0.0036) for i in range(12)]
        c = np.mean(np.array(ring), axis=0) + np.array([0, 0, 0.012])
        for i in range(12):
            a, b = ring[i], ring[(i + 1) % 12]
            m.tris.append(([a, tuple(c), b], rgb(HOLE), 0.0, 0.0, [(2, 2, 0.0, m.shell, *q) for q in (a, tuple(c), b)]))
        m.shell += 1
        m.tube([(s * 0.058, 0.541, -0.066), (s * 0.080, 0.545, -0.036), (s * 0.084, 0.556, 0.004)], [0.0080, 0.0070, 0.0050], 5, BONE, skin=on(2))
    m.prism([(0.0085, 0.0), (0.0, 0.006), (-0.0085, 0.0), (-0.002, 0.024), (0.002, 0.024)], 0.010, (0, 0.531, -0.088), HOLE, 0.0, plane="xy", skin=on(2), tint=0.0)
    m.box((0.052, 0.020, 0.030), (0, 0.514, -0.071), BONE, 0.005, skin=on(2))
    for i in range(6):                                                          # teeth
        x = -0.0210 + i * 0.0084
        for y in (0.5015, 0.4905):
            m.box((0.0070, 0.0098, 0.007), (x, y, -0.0855 + abs(x) * 0.30), "#f4f0e6", 0, skin=on(2), tint=0.02)
    pts = [(-0.064, 0.532, 0.004), (-0.061, 0.505, -0.010), (-0.042, 0.482, -0.050), (-0.016, 0.476, -0.076), (0.016, 0.476, -0.076), (0.042, 0.482, -0.050), (0.061, 0.505, -0.010), (0.064, 0.532, 0.004)]
    m.tube(pts, [0.0070, 0.0085, 0.0088, 0.0105, 0.0105, 0.0088, 0.0085, 0.0070], 6, OLD, skin=on(2))
    spine(m, 0.412, 0.500, 3, 2, 0.0145, 0.020, 0.55)


def long_bone(m, a, b, r, bone, knob=1.7, col=BONE):
    a, b = np.array(a, float), np.array(b, float)
    P = [a, a + (b - a) * 0.06, a + (b - a) * 0.16, a + (b - a) * 0.5, a + (b - a) * 0.84, a + (b - a) * 0.94, b]
    m.tube([tuple(p) for p in P], [r * knob * 0.75, r * knob, r * 1.12, r * 0.95, r * 1.10, r * knob * 0.95, r * knob * 0.70], 6, col, skin=on(bone))


def splinter(m, at, way, r, bone, n=5, L=0.034):
    """A broken end: a short stump with jagged spikes."""
    way = np.array(way, float) / np.linalg.norm(way)
    s = np.cross(way, (0.3, 0.2, 0.93)); s /= np.linalg.norm(s)
    u = np.cross(s, way)
    at = np.array(at, float)
    m.tube([tuple(at - way * 0.030), tuple(at + way * L * 0.30)], [r * 1.05, r], 6, BONE, skin=on(bone))
    m.cyl(r * 0.55, r * 0.55, 0.003, tuple(at + way * (L * 0.30 + 0.001)), HOLE, "y", 6, skin=on(bone), tint=0)
    for i in range(n):
        a = math.tau * (i + m.rng.uniform(-0.2, 0.2)) / n
        o = s * math.cos(a) * r * 0.78 + u * math.sin(a) * r * 0.78
        k = m.rng.uniform(0.35, 1.0) * L
        m.tube([tuple(at + o), tuple(at + o * 0.95 + way * (L * 0.30 + k * 0.5)), tuple(at + o * 0.80 + way * (L * 0.30 + k))], [r * 0.42, r * 0.30, r * 0.05], 4, BONE, skin=on(bone))


def arm(m, s):
    o, d, z, side = frame(s)
    b = 3 if s < 0 else 6
    P = lambda t, x=0.0, zz=0.0: o + d * t + side * x + z * zz
    m.ball(0.021, tuple(P(0.004)), BONE, sub=1, skin=on(b))
    long_bone(m, P(0.010), P(0.262), 0.0112, b, 1.65)
    long_bone(m, P(0.276, 0.004, -0.011), P(0.520, 0.002, -0.013), 0.0078, b + 1, 1.6)
    long_bone(m, P(0.262, -0.002, 0.012), P(0.518, 0.0, 0.013), 0.0074, b + 1, 1.7, OLD)
    for i, (zz, x) in enumerate([(-0.018, 0.0), (0.0, 0.003), (0.018, 0.0), (-0.009, -0.004), (0.010, -0.004)]):
        m.ball(0.0105, tuple(P(0.540 if i < 3 else 0.553, x, zz)), OLD if i % 2 else BONE, (1, 0.9, 1), 1, skin=on(b + 2), wob=0.08)
    for zz, zz2 in ((-0.020, -0.027), (-0.006, -0.012), (0.008, 0.012), (0.021, 0.027)):
        long_bone(m, P(0.558, 0, zz), P(0.606, 0, zz2), 0.0050, b + 2, 1.5)
    f0 = 9 if s < 0 else 12
    for k, (zz, dz) in enumerate(((-0.027, -0.10), (0.027, 0.10))):
        w = d + np.array([0, 0, 1.0]) * dz
        a = P(0.605, 0, zz)
        long_bone(m, a + w * 0.006, a + w * 0.036, 0.0058, f0 + k, 1.45)
        long_bone(m, a + w * 0.039, a + w * 0.064, 0.0050, f0 + k, 1.4, OLD)
    t = P(0.545, 0, -0.036); w = d * 0.62 + np.array([0, 0, -0.78])
    long_bone(m, P(0.548, 0, -0.022), t, 0.0055, b + 2, 1.4)
    long_bone(m, t + w * 0.004, t + w * 0.028, 0.0058, f0 + 2, 1.4)
    long_bone(m, t + w * 0.031, t + w * 0.053, 0.0050, f0 + 2, 1.4, OLD)
    # broken ends: shoulder, elbow, wrist, on both sides of each
    splinter(m, P(0.004), d, 0.0125, 1)
    splinter(m, P(0.012), -d, 0.0115, b)
    splinter(m, P(0.262), d, 0.0115, b)
    splinter(m, P(0.276, 0, -0.010), -d, 0.0085, b + 1, 4, 0.030)
    splinter(m, P(0.274, 0, 0.012), -d, 0.0080, b + 1, 4, 0.024)
    splinter(m, P(0.520, 0, -0.012), d, 0.0080, b + 1, 4, 0.028)
    splinter(m, P(0.518, 0, 0.012), d, 0.0076, b + 1, 4, 0.022)
    splinter(m, P(0.545), -d, 0.0100, b + 2, 4, 0.022)


def build():
    m = Model("skeleton")
    pelvis(m); ribs(m); skull(m); arm(m, -1); arm(m, 1)
    splinter(m, (0, 0.176, 0.035), (0, 1, -0.1), 0.0150, 0)
    splinter(m, (0, 0.198, 0.035), (0, -1, 0.0), 0.0145, 1)
    splinter(m, (0, 0.404, 0.028), (0, 1, 0.0), 0.0130, 1)
    splinter(m, (0, 0.420, 0.024), (0, -1, 0.1), 0.0125, 2)
    m.save(ao=0.62, reach=0.07, rays=30)


if __name__ == "__main__":
    build()
