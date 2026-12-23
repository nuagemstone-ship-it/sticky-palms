"""The black and white body: used for every dummy and for the player.
Bones: 0 hips 1 chest 2 head 3/6 upper arm 4/7 forearm 5/8 hand 9..11 / 12..14 fingers (first, second, thumb), left / right.
Every limb is its own closed shell. Its first rings sit inside the parent and follow it (blend 1 -> 0),
so pulling a limb out stretches that part like taffy, and a torn limb is still a closed shape."""
import math
import numpy as np
from kit import Model, loft, super_ring

BLACK, WHITE, INNER = "#3a3a44", "#fbf8f2", "#2a2529"
SHOULDER, ELBOW, WRIST = 0.0, 0.27, 0.53


def smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def torso(m):
    X, Z, n = (1, 0, 0), (0, 0, 1), 14
    # hips: a rounded block that can sit on its own
    prof = [(0.004, 0.085, 0.060), (0.018, 0.112, 0.082), (0.06, 0.128, 0.094), (0.11, 0.130, 0.096), (0.150, 0.129, 0.095), (0.172, 0.116, 0.083)]
    rings = [super_ring((0, y, 0), X, Z, a, b, n) for y, a, b in prof]
    loft(m, rings, [(0, 0, 0, 0)] * len(rings), BLACK, cap0=((0, 0.0, 0), BLACK), cap1=((0, 0.180, 0), INNER))
    # chest, with a white plate on the front
    prof = [(0.105, 0.100, 0.068), (0.128, 0.114, 0.080), (0.150, 0.122, 0.088), (0.172, 0.128, 0.094), (0.195, 0.132, 0.097), (0.225, 0.137, 0.100),
            (0.275, 0.146, 0.103), (0.325, 0.152, 0.102), (0.370, 0.144, 0.094), (0.400, 0.110, 0.076), (0.418, 0.070, 0.056)]
    def skin(y):
        b = 1.0 - smooth((y - 0.105) / 0.115)
        return (1, 0, b, 1)
    rings = [super_ring((0, y, 0), X, Z, a, b, n) for y, a, b in prof]
    def col(p, nn, i):
        if i < 2:
            return INNER
        return BLACK
    loft(m, rings, [skin(p[0]) for p in prof], col, cap0=((0, 0.100, 0), INNER), cap1=((0, 0.424, 0), INNER))


def head(m):
    X, Z, n = (1, 0, 0), (0, 0, 1), 16
    prof = [(0.375, 0.040, 0.036, 0.0), (0.392, 0.046, 0.042, 0.0), (0.408, 0.052, 0.047, 0.0), (0.422, 0.066, 0.058, -0.002), (0.436, 0.098, 0.084, -0.006),
            (0.462, 0.126, 0.114, -0.010), (0.510, 0.140, 0.128, -0.010), (0.570, 0.143, 0.132, -0.006), (0.625, 0.136, 0.127, -0.002),
            (0.670, 0.112, 0.108, 0.002), (0.700, 0.074, 0.074, 0.004)]
    rings = [super_ring((0, y, z), X, Z, a, b, n, 2.9) for y, a, b, z in prof]
    def col(p, nn, i):
        if i < 3:
            return INNER
        return BLACK
    sk = [(2, 1, 1.0 - smooth((p[0] - 0.375) / 0.062), 2) for p in prof]
    loft(m, rings, sk, col, cap0=((0, 0.372, 0), INNER), cap1=((0, 0.712, 0.004), BLACK))
    # the face: a white mask, broad at the brow, running to a point at the chin
    def front(x, y, lift):
        best = -0.13
        for (y0, a0, b0, z0), (y1, a1, b1, z1) in zip(prof, prof[1:]):
            if y0 <= y <= y1:
                t = (y - y0) / (y1 - y0)
                a, b, z = a0 + (a1 - a0) * t, b0 + (b1 - b0) * t, z0 + (z1 - z0) * t
                k = max(0.0, 1.0 - abs(x / a) ** 2.9) ** (1 / 2.9)
                best = z - b * k
        return best - lift
    outline = [(0.0, 0.438), (0.030, 0.462), (0.064, 0.504), (0.090, 0.556), (0.096, 0.602), (0.078, 0.634), (0.042, 0.640), (0.0, 0.628)]
    pts = outline + [(-x, y) for x, y in outline[-2:0:-1]]
    rings = []
    for k, lift in ((1.0, -0.010), (1.0, 0.0065), (0.90, 0.0105), (0.55, 0.0115)):
        cx, cy = 0.0, 0.560
        rings.append([(cx + (x - cx) * k, cy + (y - cy) * k, front((x - cx) * k, cy + (y - cy) * k, lift)) for x, y in pts])
    loft(m, rings, [(2, 2, 0, 2)] * 4, WHITE, centres=[(0, 0.56, 0)] * 4, cap1=((0, 0.560, front(0, 0.560, 0.0115)), WHITE), tint=0.03)
    # eyes: slanted black slits
    for s in (-1, 1):
        ring = []
        for r, lift in ((1.0, 0.0090), (0.90, 0.0150), (0.45, 0.0165)):
            q = []
            for i in range(10):
                a = math.tau * i / 10
                u, v = math.cos(a) * 0.0275 * r, math.sin(a) * 0.0125 * r * (1.0 if math.sin(a) < 0 else 0.55)
                t = math.radians(24) * s
                x, y = s * 0.043 + u * math.cos(t) - v * math.sin(t), 0.578 + u * math.sin(t) + v * math.cos(t)
                q.append((x, y, front(x, y, lift)))
            ring.append(q)
        loft(m, ring, [(2, 2, 0, 2)] * 3, "#0c0c10", centres=[(0, 0.566, 0)] * 3, cap1=((s * 0.043, 0.578, front(s * 0.043, 0.578, 0.017)), "#0c0c10"), metal=0.8, tint=0.0)


def frame(s):
    """Shoulder point and arm direction for side s (-1 left, 1 right) in the rest pose."""
    d = np.array([s * 0.60, -0.80, 0.0])
    return np.array([s * 0.128, 0.352, 0.0]), d, np.array([0.0, 0.0, 1.0]), np.cross(d, (0, 0, 1)) * s


def limb(m, s, bone, parent, prof, col, n=10, cap1=None):
    """prof = (how far down the arm, half width, half thickness, blend)."""
    o, d, z, side = frame(s)
    rings, cen = [], []
    for t, a, b, _ in prof:
        c = o + d * t
        r = super_ring(c, side * s, z, a, b, n, 2.3)
        rings.append(r if s > 0 else r[::-1])
        cen.append(tuple(c))
    # arms run away from the body: rings must turn the right way round
    rings = [r[::-1] for r in rings]
    sk = [(bone, parent, p[3], bone) for p in prof]
    loft(m, rings, sk, col, centres=cen, cap0=(tuple(o + d * (prof[0][0] - 0.004)), INNER), cap1=(tuple(o + d * (prof[-1][0] + (cap1 or 0.010))), BLACK))


def arm(m, s):
    b = 3 if s < 0 else 6
    B = lambda t, a, c: 1.0 - smooth((t - a) / (c - a))
    p = [(-0.035, 0.036, 0.040), (-0.018, 0.046, 0.050), (0.0, 0.052, 0.056), (0.020, 0.055, 0.058), (0.045, 0.055, 0.057), (0.075, 0.052, 0.054),
         (0.13, 0.048, 0.049), (0.20, 0.045, 0.045), (0.255, 0.045, 0.044), (0.283, 0.038, 0.037)]
    limb(m, s, b, 1, [(*q, B(q[0], -0.035, 0.085)) for q in p], lambda c, n, i: INNER if i < 1 else BLACK)
    p = [(0.215, 0.030, 0.029), (0.232, 0.037, 0.036), (0.250, 0.0415, 0.040), (0.268, 0.0445, 0.0435), (0.290, 0.0455, 0.0445), (0.320, 0.045, 0.044),
         (0.360, 0.0440, 0.0425), (0.366, 0.0462, 0.0447), (0.392, 0.0456, 0.0440), (0.398, 0.0430, 0.0412), (0.408, 0.0428, 0.0410), (0.414, 0.0450, 0.0428), (0.440, 0.0442, 0.0418), (0.446, 0.0415, 0.0388), (0.505, 0.040, 0.035), (0.522, 0.034, 0.029)]
    limb(m, s, b + 1, b, [(*q, B(q[0], 0.215, 0.325)) for q in p], lambda c, n, i: INNER if i < 2 else (WHITE if i in (6, 7, 8, 10, 11, 12) else BLACK))
    # the hand: one chunky block, three round fingers
    p = [(0.478, 0.026, 0.022), (0.492, 0.031, 0.026), (0.508, 0.035, 0.029), (0.526, 0.040, 0.031), (0.552, 0.048, 0.033), (0.585, 0.053, 0.034), (0.612, 0.050, 0.032), (0.622, 0.040, 0.025)]
    o, d, z, side = frame(s)
    palm = lambda c, n, i: INNER if i < 2 else BLACK
    limb(m, s, b + 2, b + 1, [(*q, B(q[0], 0.478, 0.545)) for q in p], palm)
    f0 = 9 if s < 0 else 12
    # hand space: down = d, thumb side = forward (-z), palm = towards the body
    def finger(k, base, way, length, r):
        way = np.array(way) / np.linalg.norm(way)
        u = np.cross(way, side); u /= np.linalg.norm(u)
        v = np.cross(way, u)
        rings, cen, sk = [], [], []
        for t, rr, bl in ((-0.022, 0.80, 1.0), (-0.004, 0.98, 0.75), (0.014, 1.0, 0.25), (length * 0.55, 1.02, 0.0), (length * 0.82, 0.90, 0.0), (length * 0.97, 0.55, 0.0)):
            c = np.array(base) + way * t
            rings.append([tuple(c + (u * math.cos(math.tau * i / 8) + v * math.sin(math.tau * i / 8)) * r * rr) for i in range(8)])
            cen.append(tuple(c)); sk.append((f0 + k, b + 2, bl, b + 2))
        loft(m, rings, sk, lambda c, n, i: WHITE if i >= 3 else BLACK, centres=cen, cap0=(tuple(np.array(base) - way * 0.024), INNER), cap1=(tuple(np.array(base) + way * length), WHITE))
        return [float(x) for x in base], [float(x) for x in way]
    c = o + d * 0.605
    out = [finger(0, c + z * -0.027, d + z * -0.10, 0.078, 0.0225), finger(1, c + z * 0.027, d + z * 0.10, 0.074, 0.0230)]
    t = o + d * 0.545 + z * -0.036
    out.append(finger(2, t, d * 0.62 + z * -0.78, 0.064, 0.0215))
    return out


def build():
    m = Model("body")
    torso(m); head(m)
    print("fingers L", arm(m, -1)); print("fingers R", arm(m, 1))
    m.save(ao=0.30, reach=0.12)


if __name__ == "__main__":
    build()
