"""The plate, the high building and every machine. Also bakes sun and shadow into the ground.
World layout: you start at (0, 14) and look towards -z. Dummies in the middle, the high building behind them,
machines left and right."""
import json, math, os, random, sys
import numpy as np
import kit                      # brings Blender with it
from kit import Model, rgb
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import Delaunay

SUN = Vector((-0.5012, 0.6923, -0.5191)).normalized()
X0, X1, Z0, Z1 = -34, 34, -40, 22
SAND, SAND2, PAD, LINE = "#b3a288", "#a39076", "#7f7470", "#ead9bd"
CREAM, BRICK, ROOF, GLASS = "#c8b08e", "#9c5a44", "#6a5a5c", "#39424f"
STEEL, DARK, HAZ, RUST, WOOD, CONC = "#666b75", "#3b3e47", "#d9a02e", "#8d4a32", "#7a5136", "#8f8880"

ITEMS = [["pistol", "revolver", "smg", "shotgun", "rifle", "nailgun", "launcher", "force"],
         ["knife", "machete", "sword", "axe", "bat", "crowbar", "hammer", "pan"],
         ["grenade", "charge", "thruster", "balloon"]]


def item_spot(r, i):
    n = len(ITEMS[r])
    return ((i - (n - 1) / 2) * 1.7, 9.6 - r * 1.75)


def wobble(x, z):
    """Slow, uneven waves: nothing on the ground is straight."""
    return (math.sin(x * 0.23 + 1.3 * math.sin(z * 0.19 + 0.7)) + math.sin(z * 0.27 + 1.1 * math.sin(x * 0.16 - 0.4)) + math.sin((x + z) * 0.11 + 2.0)) / 3


def ground(m):
    rng = random.Random(8)
    # scattered points, never in rows
    pts, cell = [], {}
    r = 1.12
    for k in range(26000):
        x, z = rng.uniform(X0, X1), rng.uniform(Z0, Z1)
        c = (int(x // r), int(z // r))
        if any((x - q[0]) ** 2 + (z - q[1]) ** 2 < r * r for a in (-1, 0, 1) for b in (-1, 0, 1) for q in cell.get((c[0] + a, c[1] + b), ())):
            continue
        cell.setdefault(c, []).append((x, z)); pts.append((x, z))
    n = 44
    for i in range(n + 1):
        t = i / n
        pts += [(X0 + (X1 - X0) * t, Z0), (X0 + (X1 - X0) * t, Z1), (X0, Z0 + (Z1 - Z0) * t), (X1, Z0 + (Z1 - Z0) * t)]
    pts = sorted(set(pts))
    A = np.array(pts)
    warm, cool, worn, light = (np.array(rgb(c)) for c in (SAND, "#978776", PAD, "#c9b697"))
    shade = {}
    def tone(x, z):
        w = wobble(x, z)
        c = warm * (1 - max(0, w)) + light * max(0, w) if w > 0 else warm * (1 + w) + cool * -w
        for cx, cz, rad, k in ((0, -4, 8.2, 0.9), (19, -8, 4.0, 0.6), (19, 2, 4.2, 0.6), (-15.5, -13, 3.6, 0.7), (0, 9, 8.5, 0.35), (-26, 12, 3.6, 0.6), (0, -18.6, 5.2, 0.5)):
            d = math.hypot(x - cx, z - cz) + 1.6 * wobble(x * 2.3 + cx, z * 2.3)
            f = k * max(0.0, min(1.0, (rad - d) / 2.2))
            c = c * (1 - f) + worn * f
        return tuple(float(v) for v in np.clip(c * shade.setdefault((round(x, 3), round(z, 3)), rng.uniform(0.955, 1.045)), 0, 1))
    for t in Delaunay(A).simplices:
        p = [A[k] for k in t]
        ar = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (p[1][1] - p[0][1])
        if abs(ar) < 1e-4:
            continue
        if ar > 0:
            p = [p[0], p[2], p[1]]
        # a colour for every corner, not for every facet: the ground must not show straight lines
        m.tris.append(([(float(q[0]), 0.0, float(q[1])) for q in p], tuple(tone(float(q[0]), float(q[1])) for q in p), 0.0, 0.0, None))
    # the edge of the plate
    m.box((X1 - X0 + 0.6, 0.5, Z1 - Z0 + 0.6), ((X0 + X1) / 2, -0.262, (Z0 + Z1) / 2), CONC, 0.06, cuts=3)
    m.box((X1 - X0 - 6, 3.5, Z1 - Z0 - 6), ((X0 + X1) / 2, -2.2, (Z0 + Z1) / 2), ROOF, 0.4, cuts=2, r=(0, 0, 0))
    m.solid.append((((X0 + X1) / 2, -1.0, (Z0 + Z1) / 2), [(X1 - X0) / 2 + 0.3, 1.0, (Z1 - Z0) / 2 + 0.3], (0, 0, 0)))


def paint(m, x0, z0, x1, z1, c, y=0.008):
    n = max(1, int((x1 - x0) / 1.5)); k = max(1, int((z1 - z0) / 1.5))
    for i in range(n):
        for j in range(k):
            a = x0 + (x1 - x0) * i / n; b = x0 + (x1 - x0) * (i + 1) / n
            e = z0 + (z1 - z0) * j / k; f = z0 + (z1 - z0) * (j + 1) / k
            q = [(a, y, e), (b, y, e), (b, y, f), (a, y, f)]
            t = m.rng.uniform(0.94, 1.06)
            col = tuple(min(1, x * t) for x in rgb(c))
            m.tris.append(([q[0], q[2], q[1]], col, 0.0, 0.0, None))
            m.tris.append(([q[0], q[3], q[2]], col, 0.0, 0.0, None))


def frame_paint(m, x0, z0, x1, z1, w, c, y=0.008):
    paint(m, x0, z0, x1, z0 + w, c, y); paint(m, x0, z1 - w, x1, z1, c, y)
    paint(m, x0, z0 + w, x0 + w, z1 - w, c, y); paint(m, x1 - w, z0 + w, x1, z1 - w, c, y)


def ring_paint(m, x, z, r0, r1, c, n=28, y=0.009):
    for i in range(n):
        a, b = math.tau * i / n, math.tau * (i + 1) / n
        p = lambda r, t: (x + math.cos(t) * r, y, z + math.sin(t) * r)
        q = [p(r0, a), p(r1, a), p(r1, b), p(r0, b)]
        t = m.rng.uniform(0.94, 1.06)
        col = tuple(min(1, v * t) for v in rgb(c))
        m.tris.append(([q[0], q[2], q[1]], col, 0, 0, None)); m.tris.append(([q[0], q[3], q[2]], col, 0, 0, None))


def words(m, s, at, h, c, flat=True, r=(0, 0, 0), y=0.010, depth=0.0):
    """Painted letters. flat: on the ground, readable when you look towards -z."""
    import bpy, bmesh
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = s; cu.align_x = "CENTER"; cu.align_y = "CENTER"; cu.size = h; cu.resolution_u = 2; cu.offset = h * 0.018
    cu.extrude = depth
    o = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(o)
    dg = bpy.context.evaluated_depsgraph_get()
    me = o.evaluated_get(dg).to_mesh()
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
    bm.normal_update()
    if flat:
        for v in bm.verts:
            v.co = Vector((v.co.x, v.co.z, -v.co.y))
        bm.normal_update()
        for f in list(bm.faces):
            if f.normal.y < 0:
                f.normal_flip()
        for f in bm.faces:
            pass
    R = kit.rot(r)
    cl = rgb(c)
    for lt in bm.calc_loop_triangles():
        p = [R @ l.vert.co + Vector((at[0], (y if flat else 0) + at[1], at[2])) for l in lt]
        n = (p[1] - p[0]).cross(p[2] - p[0])
        want = Vector((0, 1, 0)) if flat else R @ Vector((0, 0, 1))
        if n.dot(want) < 0:
            p = [p[0], p[2], p[1]]
        m.tris.append(([tuple(q) for q in p], cl, 0.0, 0.0, None))
    bm.free()
    bpy.data.objects.remove(o); bpy.data.curves.remove(cu)


def building(m):
    cx, cz, w, d, H = 0.0, -27.0, 12.0, 10.0, 24.0
    m.box((w, H, d), (cx, H / 2, cz), CREAM, 0.05, solid=True, cuts=7)
    floors = 8
    fh = H / floors
    for f in range(floors):
        y = f * fh
        # a ledge you can hold on to
        m.box((w + 0.5, 0.16, d + 0.5), (cx, y + fh - 0.08, cz), BRICK if f % 2 else ROOF, 0.03, solid=True, cuts=2)
        for side in range(4):
            n = 5 if side in (0, 2) else 4
            L = w if side in (0, 2) else d
            for i in range(n):
                u = (i - (n - 1) / 2) * (L / n)
                if f == 0 and side == 0 and i == 2:
                    continue
                if side in (0, 2):
                    p = (cx + u, y + fh * 0.50, cz + (d / 2 + 0.01) * (1 if side == 0 else -1)); s = (1.15, 1.55, 0.10)
                else:
                    p = (cx + (w / 2 + 0.01) * (1 if side == 1 else -1), y + fh * 0.50, cz + u); s = (0.10, 1.55, 1.15)
                lit = m.rng.random() < 0.22
                fr = tuple(a + 0.22 if k != (2 if side in (0, 2) else 0) else a * 0.8 for k, a in enumerate(s))
                m.box(fr, p, ROOF, 0.0, tint=0.06)
                m.box(s, tuple(p[k] + (0.045 * (1 if (side in (0, 1)) else -1) if k == (2 if side in (0, 2) else 0) else 0) for k in range(3)), "#e8b765" if lit else GLASS, 0.0, glow=0.55 if lit else 0.0, tint=0.12)
                if m.rng.random() < 0.35 and side in (0, 2) and f > 0:   # a sill or a little balcony
                    m.box((1.5, 0.08, 0.45), (p[0], y + 0.42, p[2] + 0.22 * (1 if side == 0 else -1)), BRICK, 0.02, solid=True)
    m.box((1.9, 2.4, 0.2), (cx, 1.2, cz + d / 2 + 0.02), RUST, 0.03)
    m.box((2.3, 0.2, 0.5), (cx, 2.55, cz + d / 2 + 0.2), ROOF, 0.03, solid=True)
    # the roof
    m.box((w + 0.3, 0.3, d + 0.3), (cx, H + 0.02, cz), "#8d7f7c", 0.04, solid=True, cuts=5)
    top = H + 0.17
    for s in ((-1, 0), (1, 0), (0, -1)):
        if s[0] < 0:          # open where the lift stops
            m.box((0.3, 0.55, 2.4), (cx - w / 2, top + 0.27, cz - d / 2 + 1.05), BRICK, 0.03, solid=True, cuts=1)
            m.box((0.3, 0.55, 3.2), (cx - w / 2, top + 0.27, cz - 1.0), BRICK, 0.03, solid=True, cuts=1)
            m.box((0.3, 0.55, 1.9), (cx - w / 2, top + 0.27, cz + d / 2 - 0.8), BRICK, 0.03, solid=True, cuts=1)
        elif s[0]:
            m.box((0.3, 0.55, d + 0.3), (cx + s[0] * (w / 2), top + 0.27, cz), BRICK, 0.03, solid=True, cuts=2)
        else:
            m.box((w, 0.55, 0.3), (cx, top + 0.27, cz - d / 2), BRICK, 0.03, solid=True, cuts=2)
    for s in (-1, 1):           # the front has a gap in the middle
        m.box((3.6, 0.55, 0.3), (cx + s * 4.2, top + 0.27, cz + d / 2), BRICK, 0.03, solid=True, cuts=1)
    m.box((3.2, 2.2, 2.6), (cx - 3.4, top + 1.1, cz - 3.0), CREAM, 0.05, solid=True, cuts=1)
    m.box((3.5, 0.18, 2.9), (cx - 3.4, top + 2.25, cz - 3.0), ROOF, 0.03, solid=True)
    m.cyl(0.9, 0.9, 1.7, (cx + 3.6, top + 1.5, cz - 3.0), WOOD, "y", 10); m.cyl(1.0, 0.1, 0.8, (cx + 3.6, top + 2.7, cz - 3.0), ROOF, "y", 10)
    m.solid.append(((cx + 3.6, top + 1.4, cz - 3.0), [0.75, 1.4, 0.75], (0, 0, 0)))
    for a in range(4):
        m.box((0.12, 0.75, 0.12), (cx + 3.6 + (0.6 if a % 2 else -0.6), top + 0.35, cz - 3.0 + (0.6 if a > 1 else -0.6)), DARK)
    for x, z, s in ((0.6, -3.4, 0.9), (1.4, -0.6, 0.7)):
        m.box((s, s * 0.8, s), (cx + x, top + s * 0.4, cz + z), STEEL, 0.05, solid=True)
    # the plank out over the edge
    m.box((1.1, 0.10, 3.4), (cx, top + 0.05, cz + d / 2 + 1.1), WOOD, 0.012, solid=True, cuts=1)
    m.box((0.62, 0.10, 2.0), (-6.42, top - 0.05, cz + 2.0), WOOD, 0.01, solid=True)
    # lift shaft: rails on the left side of the front
    lx, lz = -7.6, cz + 2.0
    for s in (-1, 1):
        m.box((0.14, H + 2.4, 0.14), (lx + 0.95, H / 2 + 1.2, lz + s * 1.16), DARK, 0.01, solid=True, cuts=0)
    for k in range(9):
        m.box((0.10, 0.10, 2.0), (lx + 0.97, k * 3.1 + 0.4, lz), HAZ if k % 2 else DARK, 0.0)
    m.box((0.5, 0.3, 2.5), (lx + 0.9, H + 2.4, lz), HAZ, 0.03, solid=True)


def skyline(m):
    rng = random.Random(3)
    for i in range(46):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(95, 150)
        w, h = rng.uniform(7, 16), rng.uniform(18, 62)
        x, z = math.cos(a) * r, math.sin(a) * r - 8
        base = -46
        m.box((w, h + 10, w * rng.uniform(0.7, 1.3)), (x, base + h / 2, z), rng.choice([CREAM, BRICK, ROOF, "#8f7a6c", "#7d6d74"]), 0.0, r=(0, rng.uniform(0, 90), 0), cuts=1, tint=0.10)
        if rng.random() < 0.5:
            m.box((w * 0.5, 6, w * 0.5), (x, base + h + 7, z), ROOF, 0.0, tint=0.1)


def marks(m):
    for i in range(3):
        for j in range(3):
            ring_paint(m, (i - 1) * 3.4, -1.6 - j * 2.8, 0.60, 0.69, LINE, 22)
    # where they land
    for r, c in ((3.6, LINE), (3.0, "#a5432f"), (2.2, LINE), (1.4, "#a5432f"), (0.6, LINE)):
        ring_paint(m, 0, -18.6, max(0.0, r - (0.8 if r > 0.6 else 0.6)), r, c, 30, 0.008 + (4 - r) * 0.0004)
    names = json.load(open(os.path.join(os.path.dirname(__file__), "names.json")))
    for r, row in enumerate(ITEMS):
        for i, n in enumerate(row):
            x, z = item_spot(r, i)
            words(m, names[n], (x, 0, z + 0.62), 0.19, LINE)
    for x, z, s in ((0, 0.2, "DUMMIES"), (19, 5.4, "RIP RIG"), (19, -5.0, "PRESS"), (20.5, -18.5, "WRECKING BALL"), (-26, 17.4, "CANNON"), (-15.5, 17.2, "CRASH TRACK"), (28.5, 17.4, "RANGE"), (-7.6, -22.3, "LIFT")):
        words(m, s, (x, 0, z), 0.62 if len(s) < 9 else 0.5, LINE)
    for i in range(1, 9):
        words(m, "%d" % (i * 5), (-23.2, 0, 12 - i * 5), 0.5, LINE)


def machines(m):
    """Everything on the plate that never moves."""
    # --- press at (19, -8)
    x, z = 19.0, -8.0
    m.box((3.2, 0.35, 2.8), (x, 0.175, z), DARK, 0.04, solid=True, metal=0.3)
    for s in (-1, 1):
        m.box((0.42, 4.6, 0.7), (x + s * 1.38, 2.5, z), HAZ, 0.05, solid=True)
        m.box((0.46, 0.5, 0.74), (x + s * 1.38, 0.6, z), DARK, 0.04)
        m.cyl(0.10, 0.10, 3.9, (x + s * 1.02, 2.4, z), STEEL, "y", 8, metal=0.8)
    m.box((3.4, 0.7, 1.1), (x, 4.75, z), HAZ, 0.08, solid=True)
    m.cyl(0.42, 0.42, 0.9, (x, 5.3, z), DARK, "y", 10, 0.05, metal=0.4)
    for i in range(6):
        m.box((0.2, 0.36, 0.02), (x - 1.25 + i * 0.5, 4.75, z + 0.56), DARK, 0.0, r=(0, 0, 24))
    # --- rip rig at (19, 2)
    z = 2.0
    m.box((5.4, 0.16, 1.7), (x, 0.08, z), DARK, 0.03, solid=True, metal=0.3)
    for s in (-1, 1):
        m.box((0.3, 2.0, 0.3), (x + s * 2.45, 1.0, z), STEEL, 0.03, solid=True, metal=0.5)
        m.box((0.7, 0.5, 0.8), (x + s * 2.45, 0.36, z), RUST, 0.05, solid=True)
        m.tube([(x + s * 2.45, 1.95, z), (x + s * 1.5, 0.2, z + 0.7)], 0.05, 6, DARK)
        m.tube([(x + s * 2.45, 1.95, z), (x + s * 1.5, 0.2, z - 0.7)], 0.05, 6, DARK)
    m.box((5.2, 0.16, 0.18), (x, 1.96, z), STEEL, 0.02, solid=True, metal=0.5)
    # --- wrecking ball crane at (22, -24)
    x, z = 26.5, -24.0
    m.box((2.6, 0.5, 2.6), (x, 0.25, z), DARK, 0.06, solid=True)
    m.box((1.9, 1.7, 1.9), (x, 1.35, z), HAZ, 0.10, solid=True)
    m.box((1.0, 0.9, 0.06), (x - 0.2, 1.6, z + 0.96), GLASS, 0.02)
    for s in (-1, 1):
        m.tube([(x + 0.3, 1.8, z + s * 0.4), (x - 2.2, 6.6, z + s * 0.25), (x - 4.5, 9.2, z + s * 0.1)], 0.10, 6, HAZ)
        m.tube([(x - 0.4, 2.2, z + s * 0.4), (x - 2.4, 5.6, z + s * 0.25), (x - 4.4, 8.9, z + s * 0.1)], 0.07, 6, DARK)
    for i in range(6):
        t = (i + 0.5) / 6
        m.tube([(x + 0.2 - 4.6 * t, 1.9 + 7.2 * t, z - 0.38 * (1 - t * 0.7)), (x + 0.0 - 4.6 * (t + 0.05), 1.7 + 7.2 * (t + 0.05), z + 0.38 * (1 - t * 0.7))], 0.05, 5, DARK)
    m.cyl(0.35, 0.35, 0.3, (x - 4.5, 9.15, z), STEEL, "z", 10, 0.04, metal=0.6)
    m.box((1.1, 1.1, 1.6), (x + 1.3, 1.5, z), DARK, 0.08, solid=True)
    # --- cannon base at (-26, 13)
    x, z = -26.0, 13.0
    m.box((2.2, 0.30, 2.8), (x, 0.15, z), DARK, 0.05, solid=True)
    for s in (-1, 1):
        m.prism([(-0.9, 0.3), (0.9, 0.3), (0.35, 1.45), (-0.35, 1.45)], 0.18, (x + s * 0.72, 0, z), RUST, 0.03)
        m.solid.append(((x + s * 0.72, 0.85, z), [0.10, 0.55, 0.55], (0, 0, 0)))
    # the wall it shoots at
    m.box((7.0, 7.0, 0.8), (x, 3.5, -36.0), BRICK, 0.05, solid=True, cuts=4)
    m.box((7.4, 0.4, 1.1), (x, 7.1, -36.0), ROOF, 0.05, solid=True)
    # --- crash track at x -15.5: ramp, rails, block
    x = -15.5
    for s in (-1, 1):
        m.box((0.10, 0.10, 27.0), (x + s * 0.55, 0.05, 0.0), STEEL, 0.01, metal=0.7, solid=True)
    for i in range(18):
        m.box((1.7, 0.05, 0.28), (x, 0.025, 13 - i * 1.5), WOOD, 0.0)
    m.box((3.6, 2.6, 1.6), (x, 1.3, -14.6), CONC, 0.10, solid=True, cuts=2)
    for i in range(7):
        m.box((0.36, 2.2, 0.03), (x - 1.5 + i * 0.5, 1.3, -13.79), HAZ if i % 2 else DARK, 0.0, r=(0, 0, 0))
    m.box((2.2, 0.5, 0.5), (x, 0.25, 14.4), DARK, 0.04, solid=True)
    # --- range at x 28.5
    x = 28.5
    m.box((5.6, 0.95, 0.35), (x, 0.475, 13.6), WOOD, 0.03, solid=True, cuts=1)
    m.box((5.9, 0.08, 0.6), (x, 0.99, 13.6), ROOF, 0.02, solid=True)
    m.box((6.6, 4.0, 0.7), (x, 2.0, -37.5), CONC, 0.10, solid=True, cuts=3)
    for zz in (-2.0, -14.0, -28.0):
        m.box((5.8, 0.10, 0.12), (x, 0.05, zz), STEEL, 0.01, metal=0.7)
        for s in (-1, 1):
            m.box((0.3, 0.5, 0.4), (x + s * 2.95, 0.25, zz), DARK, 0.03, solid=True)
    # --- loose life: lamps, containers, pipes, fences
    for lx, lz in ((-9.5, 12.5), (9.5, 12.5), (-10.5, -10.5), (10.5, -10.5), (22.8, -1.5), (-20.5, 2.0), (-20.5, -20.0), (14.5, -31.0)):
        m.box((0.5, 0.24, 0.5), (lx, 0.12, lz), CONC, 0.04, solid=True)
        m.cyl(0.055, 0.045, 3.7, (lx, 2.0, lz), DARK, "y", 7, metal=0.4)
        m.solid.append(((lx, 2.0, lz), [0.05, 1.85, 0.05], (0, 0, 0)))
        m.box((0.55, 0.12, 0.30), (lx, 3.88, lz), DARK, 0.03)
        m.box((0.46, 0.05, 0.22), (lx, 3.80, lz), "#ffe3a6", 0.0, glow=1.0, tint=0.0)
    for cx_, cz_, ry, col in ((13.5, 16.5, 8, RUST), (-9.0, 18.6, -4, "#5f6b63"), (15.5, -34.5, 86, "#5f6b63"), (-16.0, -31.0, 10, RUST)):
        m.box((5.6, 2.3, 2.3), (cx_, 1.16, cz_), col, 0.05, r=(0, ry, 0), solid=True)
        for i in range(12):
            for s in (-1, 1):
                a = math.radians(ry)
                u, v = -2.6 + i * 0.47, s * 1.17
                m.box((0.22, 2.0, 0.06), (cx_ + math.cos(a) * u + math.sin(a) * v, 1.16, cz_ - math.sin(a) * u + math.cos(a) * v), col, 0.0, r=(0, ry, 0), tint=0.10)
    for i in range(5):
        m.ring(0.36, 0.13, (-20.2 + (i % 2) * 0.1, 0.13 + i * 0.24, -6.0), "#2b2b31", 12, 6)
    m.solid.append(((-20.15, 0.62, -6.0), [0.42, 0.62, 0.42], (0, 0, 0)))
    for i in range(3):
        m.ring(0.36, 0.13, (-20.9 + i * 0.05, 0.13 + i * 0.24, -5.2), "#2b2b31", 12, 6)
    m.solid.append(((-20.85, 0.38, -5.2), [0.42, 0.38, 0.42], (0, 0, 0)))
    # railing round the plate with gaps
    for side in range(4):
        L = (X1 - X0) if side % 2 == 0 else (Z1 - Z0)
        n = int(L / 4)
        for i in range(n):
            if i % 5 == 3:
                continue
            u = (i + 0.5) / n * L
            if side == 0: a, b, rr = X0 + u, Z1 - 0.15, 0
            elif side == 2: a, b, rr = X0 + u, Z0 + 0.15, 0
            elif side == 1: a, b, rr = X1 - 0.15, Z0 + u, 90
            else: a, b, rr = X0 + 0.15, Z0 + u, 90
            m.box((3.7, 0.07, 0.07), (a, 0.85, b), HAZ, 0.0, r=(0, rr, 0))
            m.box((3.7, 0.05, 0.05), (a, 0.45, b), DARK, 0.0, r=(0, rr, 0))
            for s in (-1, 1):
                o = s * 1.7
                m.box((0.08, 0.9, 0.08), (a + (o if rr == 0 else 0), 0.45, b + (o if rr else 0)), DARK, 0.0)
            m.solid.append(((a, 0.45, b), [1.85 if rr == 0 else 0.05, 0.45, 0.05 if rr == 0 else 1.85], (0, 0, 0)))


# --- parts that move or appear more than once ---------------------------------------------------------

def parts():
    m = Model("console")
    m.prism([(-0.34, 0.0), (0.30, 0.0), (0.26, 0.62), (-0.30, 0.86)], 1.9, (0, 0, 0), DARK, 0.03, metal=0.2)
    m.box((1.8, 0.05, 0.60), (0, 0.765, 0.01), STEEL, 0.015, r=(-23, 0, 0), metal=0.5)
    m.box((2.0, 0.12, 0.8), (0, 0.06, 0), HAZ, 0.02)
    m.solid = [((0, 0.36, 0), [0.95, 0.37, 0.30], (0, 0, 0))]
    m.save(ground=0)
    m = Model("button"); m.cyl(0.062, 0.056, 0.05, (0, 0.025, 0), "#a5432f", "y", 12, 0.010); m.save(ao=0.1)
    m = Model("button_grey"); m.cyl(0.062, 0.056, 0.05, (0, 0.025, 0), "#b9b2a4", "y", 12, 0.010); m.save(ao=0.1)
    m = Model("button_rim"); m.cyl(0.085, 0.078, 0.024, (0, 0.010, 0), "#25262c", "y", 12, 0.006, metal=0.4); m.save(ao=0.1)
    m = Model("lever_base")
    m.box((0.34, 0.80, 0.34), (0, 0.40, 0), DARK, 0.03, metal=0.2); m.box((0.42, 0.10, 0.42), (0, 0.05, 0), HAZ, 0.02)
    m.box((0.10, 0.10, 0.30), (0, 0.80, 0), "#1c1c21", 0.01)
    m.solid = [((0, 0.42, 0), [0.17, 0.42, 0.17], (0, 0, 0))]
    m.save(ground=0)
    m = Model("lever")
    m.cyl(0.020, 0.017, 0.40, (0, 0.20, 0), STEEL, "y", 8, metal=0.7); m.ball(0.052, (0, 0.42, 0), "#a5432f", sub=2); m.cyl(0.05, 0.05, 0.07, (0, 0, 0), DARK, "x", 10, 0.008, metal=0.5)
    m.save(ao=0.2)
    m = Model("board")
    m.box((2.5, 1.55, 0.09), (0, 1.35, 0), "#2c2b31", 0.02)
    for s in (-1, 1):
        m.box((0.12, 2.25, 0.12), (s * 1.30, 1.12, 0), WOOD, 0.015); m.box((0.32, 0.10, 0.7), (s * 1.30, 0.05, 0), WOOD, 0.015)
    m.box((2.75, 0.14, 0.16), (0, 2.18, 0), WOOD, 0.02); m.box((2.6, 0.10, 0.14), (0, 0.54, 0), WOOD, 0.015)
    m.solid = [((0, 1.2, 0), [1.36, 1.1, 0.07], (0, 0, 0))]
    m.save(ground=0)
    m = Model("tag")
    m.box((0.52, 0.30, 0.03), (0, 0.30, 0), "#2c2b31", 0.008, r=(-28, 0, 0)); m.box((0.05, 0.26, 0.05), (0, 0.12, -0.03), DARK, 0.005); m.box((0.24, 0.03, 0.18), (0, 0.015, -0.02), DARK, 0.005)
    m.save(ground=0)
    m = Model("lift")
    m.box((1.9, 0.14, 2.2), (0, -0.07, 0), STEEL, 0.02, metal=0.4)
    for i in range(6):
        m.box((0.18, 0.012, 2.0), (-0.78 + i * 0.31, 0.004, 0), DARK if i % 2 else HAZ, 0.0)
    for s in (-1, 1):
        m.box((1.8, 0.05, 0.05), (0, 0.72, s * 1.07), HAZ, 0.0); m.box((1.8, 0.04, 0.04), (0, 0.38, s * 1.07), DARK, 0.0)
        for t in (-1, 0, 1):
            m.box((0.05, 0.74, 0.05), (t * 0.88, 0.36, s * 1.07), DARK, 0.0)
    m.box((0.3, 0.5, 0.5), (0.9, 0.2, 0), DARK, 0.03)
    m.solid = [((0, -0.07, 0), [0.95, 0.07, 1.10], (0, 0, 0)), ((0, 0.37, 1.07), [0.92, 0.37, 0.03], (0, 0, 0)), ((0, 0.37, -1.07), [0.92, 0.37, 0.03], (0, 0, 0))]
    m.save()
    m = Model("press_head")
    m.box((1.75, 0.45, 1.5), (0, 0.225, 0), DARK, 0.04, metal=0.4)
    for i in range(7):
        m.box((0.14, 0.06, 1.4), (-0.72 + i * 0.24, -0.01, 0), STEEL, 0.015, metal=0.6)
    m.cyl(0.26, 0.26, 3.4, (0, 2.1, 0), STEEL, "y", 10, metal=0.85); m.box((0.9, 0.24, 0.9), (0, 0.55, 0), HAZ, 0.04)
    m.solid = [((0, 0.21, 0), [0.875, 0.23, 0.75], (0, 0, 0))]
    m.save()
    m = Model("clamp")
    m.box((0.16, 0.13, 0.16), (0, 0, 0), RUST, 0.02)
    for s in (-1, 1):
        m.box((0.05, 0.19, 0.12), (0.085 * s, -0.10, 0), STEEL, 0.012, metal=0.7)
    m.ring(0.05, 0.014, (0, 0.10, 0), STEEL, 10, 5, "z", metal=0.7)
    m.save()
    m = Model("link"); m.ring(0.036, 0.011, (0, 0, 0), STEEL, 8, 4, "z", metal=0.7); m.save(ao=0)
    m = Model("wball")
    m.ball(0.85, (0, 0, 0), DARK, sub=2, metal=0.35, wob=0.012); m.cyl(0.24, 0.20, 0.24, (0, 0.88, 0), STEEL, "y", 8, 0.03, metal=0.6); m.ring(0.15, 0.045, (0, 1.10, 0), STEEL, 10, 6, "z", metal=0.6)
    m.save(ao=0.2)
    m = Model("chain"); m.cyl(0.045, 0.045, 1.0, (0, 0.5, 0), STEEL, "y", 6, metal=0.6)
    for i in range(6):
        m.cyl(0.075, 0.075, 0.05, (0, 0.08 + i * 0.168, 0), DARK, "y", 6, metal=0.4)
    m.save(ao=0)
    m = Model("cannon")            # barrel along -z, turns around the origin
    m.lathe([(0.0, 0.95), (0.34, 0.90), (0.50, 0.72), (0.52, 0.30), (0.47, 0.26), (0.46, -0.6), (0.44, -1.2), (0.42, -1.75), (0.50, -1.80), (0.50, -2.02), (0.36, -2.04), (0.36, -0.9)][::-1], 12, (0, 0, 0), DARK, "z", r=(0, 180, 0), metal=0.45)
    for zz in (0.5, -0.1, -0.9):
        m.cyl(0.54, 0.54, 0.09, (0, 0, zz), HAZ, "z", 12, 0.015)
    m.cyl(0.13, 0.13, 1.7, (0, 0, 0), STEEL, "x", 10, 0.02, metal=0.6)
    m.save(ao=0.4)
    m = Model("cart")
    m.box((1.35, 0.20, 1.9), (0, 0.30, 0), RUST, 0.03); m.box((1.35, 0.42, 0.10), (0, 0.58, 0.90), RUST, 0.02)
    for s in (-1, 1):
        m.box((0.08, 0.26, 1.8), (s * 0.64, 0.50, 0), DARK, 0.015)
        for t in (-1, 1):
            m.cyl(0.20, 0.20, 0.08, (s * 0.56, 0.20, t * 0.62), STEEL, "x", 12, 0.02, metal=0.6)
    m.box((0.62, 0.12, 0.55), (0, 0.46, 0.35), DARK, 0.03); m.box((0.62, 0.55, 0.12), (0, 0.72, 0.68), DARK, 0.03)
    for i in range(5):
        m.box((0.16, 0.18, 0.03), (-0.54 + i * 0.27, 0.30, -0.96), HAZ if i % 2 else DARK, 0.0)
    m.save(ao=0.5)
    m = Model("crate"); m.box((0.6, 0.6, 0.6), (0, 0, 0), WOOD, 0.012)
    for s in (-1, 1):
        for t in (-1, 1):
            m.box((0.64, 0.09, 0.09), (0, s * 0.28, t * 0.28), "#5e3c27", 0.01); m.box((0.09, 0.64, 0.09), (s * 0.28, 0, t * 0.28), "#5e3c27", 0.01); m.box((0.09, 0.09, 0.64), (s * 0.28, t * 0.28, 0), "#5e3c27", 0.01)
    m.save()
    m = Model("barrel")
    m.lathe([(0.24, -0.40), (0.255, -0.36), (0.25, -0.15), (0.265, -0.13), (0.265, -0.10), (0.25, -0.08), (0.25, 0.12), (0.265, 0.14), (0.265, 0.17), (0.25, 0.19), (0.255, 0.36), (0.24, 0.40)], 11, (0, 0, 0), RUST, metal=0.2)
    m.cyl(0.253, 0.253, 0.10, (0, 0.02, 0), HAZ, "y", 11); m.save()
    m = Model("brick"); m.box((0.62, 0.30, 0.30), (0, 0, 0), BRICK, 0.02, tint=0.08); m.save(ao=0.2)
    m = Model("sled")
    m.box((0.62, 0.10, 0.42), (0, 0.11, 0), DARK, 0.02, metal=0.3); m.box((0.10, 0.55, 0.08), (0, 0.42, 0.16), STEEL, 0.01, metal=0.5); m.box((0.42, 0.06, 0.06), (0, 0.55, 0.14), STEEL, 0.01, metal=0.5)
    m.save()
    m = Model("chair"); m.box((0.5, 0.06, 0.5), (0, 0.30, 0), WOOD, 0.01); m.box((0.5, 0.5, 0.06), (0, 0.58, 0.22), WOOD, 0.01)
    for s in (-1, 1):
        for t in (-1, 1):
            m.box((0.05, 0.30, 0.05), (s * 0.21, 0.15, t * 0.21), "#5e3c27", 0.0)
    m.save()


def bake(models):
    """Sun or shadow for every facet of the ground and the building."""
    P, idx = [], []
    for m in models:
        for t in m.tris:
            k = len(P); P.extend(t[0]); idx.append((k, k + 1, k + 2))
    tree = BVHTree.FromPolygons(P, idx)
    soft = {}
    for m in models:
        out = []
        for t in m.tris:
            a = [Vector(p) for p in t[0]]
            n = (a[1] - a[0]).cross(a[2] - a[0])
            if n.length < 1e-10:
                out.append(t); continue
            n.normalize()
            if isinstance(t[1][0], tuple):          # the ground: soft shadows from corner to corner
                q = []
                for p in a:
                    key = (round(p.x, 3), round(p.z, 3))
                    if key not in soft:
                        soft[key] = sum(tree.ray_cast(p + n * 0.03 + Vector((math.cos(k * 2.4) * 0.07 * k, 0, math.sin(k * 2.4) * 0.07 * k)), SUN, 90.0)[0] is None for k in range(9)) / 9
                    q.append(soft[key])
                out.append((t[0], t[1], t[2], tuple(q), t[4])); continue
            s = 0
            if n.dot(SUN) > 0:
                for w in ((1/3, 1/3, 1/3), (.7, .15, .15), (.15, .7, .15), (.15, .15, .7), (.5, .5, 0), (0, .5, .5), (.5, 0, .5)):
                    p = a[0] * w[0] + a[1] * w[1] + a[2] * w[2]
                    if tree.ray_cast(p + n * 0.03, SUN, 90.0)[0] is None:
                        s += 1 / 7
            out.append((t[0], t[1], t[2], s, t[4]))
        m.tris = out


if __name__ == "__main__":
    g = Model("world"); ground(g); building(g); marks(g)
    k = Model("machines"); machines(k)
    keep = [t[3] for t in k.tris]
    bake([g, k])
    # machines use the shader with metal: their shadow goes into the corner darkness instead
    sun = [t[3] for t in k.tris]
    k.tris = [(t[0], tuple(c * (0.66 + 0.34 * s) for c in t[1]), t[2], q, t[4]) for t, s, q in zip(k.tris, sun, keep)]
    g.save(ao=0.55, reach=3.2, rays=26); k.save(ao=0.55, reach=1.6, rays=26)
    s = Model("skyline"); skyline(s)
    s.tris = [(t[0], t[1], t[2], 1.0, t[4]) for t in s.tris]
    s.save(ao=0)
    parts()
