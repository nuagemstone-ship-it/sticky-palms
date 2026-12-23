"""Small modelling kit on top of Blender (bpy / bmesh).
Everything is modelled straight in the game's axes: x right, y up, -z forward, metres.
A Model collects pieces; save() triangulates, tints every facet, bakes corner darkness and writes a .mdl file
that tools/import_models.gd turns into models/<name>.res."""
import math, os, random, struct, zlib
import numpy as np
import bpy  # noqa: F401  (Blender as a Python module, it brings bmesh and mathutils)
import bmesh
from mathutils import Matrix, Vector, Euler
from mathutils.bvhtree import BVHTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".mdl")


FLESH = "#2a2529"     # the dark inside of a body: marked, so the shader can treat it differently


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return tuple(c)


def rot(r):
    return Euler([math.radians(a) for a in r], "XYZ").to_matrix().to_4x4()


class Model:
    def __init__(self, name, seed=None):
        self.name = name
        self.rng = random.Random(zlib.crc32(name.encode()) if seed is None else seed)
        self.tris = []      # (3 points, colour, glow, metal, skin or None)
        self.shade = 1.0
        self.shell = 0      # every closed piece gets a number, so a cut can be closed piece by piece
        self.solid = []     # boxes the game may use as collision: (centre, half size, basis)

    # --- pieces ---------------------------------------------------------------
    def add(self, bm, color, at=(0, 0, 0), r=(0, 0, 0), glow=0.0, metal=0.0, tint=0.05, skin=None, scale=None, pivot=None):
        m = Matrix.Translation(Vector(at)) @ rot(r)
        if scale is not None:
            m = m @ Matrix.Diagonal((*scale, 1.0))
        bm.transform(m)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bm.calc_volume(signed=True) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.faces.index_update()
        lay = {f: i for i, f in enumerate(bm.faces)}
        cl = [None] * len(bm.faces)
        for f in bm.faces:
            c = rgb(color(f) if callable(color) else color)
            k = 1.0 + self.rng.uniform(-tint, tint)
            cl[lay[f]] = tuple(min(1.0, max(0.0, x * k)) for x in c)
        for lt in bm.calc_loop_triangles():
            f = lt[0].face
            pts = [tuple(l.vert.co) for l in lt]
            sk = None if skin is None else [(*skin(Vector(p))[:3], self.shell, *(skin(Vector(p))[4:] or p)) for p in pts]
            self.tris.append((pts, cl[lay[f]], glow, metal, sk))
        bm.free()
        self.shell += 1
        return self

    def box(self, size, at=(0, 0, 0), color="#888888", bevel=0.0, r=(0, 0, 0), taper=None, seg=1, solid=False, cuts=0, **k):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        if cuts:
            bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=cuts, use_grid_fill=True)
        for v in bm.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
            if taper is not None and v.co.y > 0:
                v.co.x *= taper[0]
                v.co.z *= taper[1]
        if bevel > 0:
            sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > 0.5]
            bmesh.ops.bevel(bm, geom=sharp, offset=bevel, segments=seg, affect="EDGES", profile=0.5)
        if solid:
            self.solid.append((at, [s / 2 for s in size], r))
        return self.add(bm, color, at, r, **k)

    def cyl(self, r1, r2, h, at=(0, 0, 0), color="#888888", axis="y", seg=10, bevel=0.0, r=(0, 0, 0), turn=0.0, **k):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=h)
        bm.transform(Matrix.Rotation(math.radians(turn), 4, "Z"))
        if bevel > 0:
            es = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, affect="EDGES")
        bm.transform({"y": Matrix.Rotation(-math.pi / 2, 4, "X"), "z": Matrix.Identity(4), "x": Matrix.Rotation(math.pi / 2, 4, "Y")}[axis])
        return self.add(bm, color, at, r, **k)

    def ball(self, rad, at=(0, 0, 0), color="#888888", scale=(1, 1, 1), sub=1, r=(0, 0, 0), wob=0.0, **k):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=rad)
        for v in bm.verts:
            v.co *= 1.0 + self.rng.uniform(-wob, wob)
            v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
        return self.add(bm, color, at, r, **k)

    def prism(self, pts, width, at=(0, 0, 0), color="#888888", bevel=0.0, r=(0, 0, 0), plane="zy", **k):
        """A side-view outline (forward, up) with some width: guns, blades, handles. forward = -z."""
        bm = bmesh.new()
        vs = []
        for a, b in pts:
            vs.append(bm.verts.new((-width / 2, b, -a) if plane == "zy" else (a, b, -width / 2)))
        f = bm.faces.new(vs)
        ex = bmesh.ops.extrude_face_region(bm, geom=[f])
        mv = Vector((width, 0, 0)) if plane == "zy" else Vector((0, 0, width))
        bmesh.ops.translate(bm, vec=mv, verts=[g for g in ex["geom"] if isinstance(g, bmesh.types.BMVert)])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=bm.edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        return self.add(bm, color, at, r, **k)

    def lathe(self, prof, seg=10, at=(0, 0, 0), color="#888888", axis="y", r=(0, 0, 0), arc=360, **k):
        """prof = [(radius, height), ...] turned around the axis."""
        bm = bmesh.new()
        rings = []
        for rad, h in prof:
            ring = []
            if rad < 1e-5:
                ring = [bm.verts.new((0, h, 0))] * seg
            else:
                for i in range(seg):
                    a = math.tau * (i + 0.5) / seg
                    ring.append(bm.verts.new((math.cos(a) * rad, h, math.sin(a) * rad)))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                q = []
                for v in (a[i], a[j], b[j], b[i]):
                    if v not in q:
                        q.append(v)
                if len(q) >= 3:
                    bm.faces.new(q)
        for ring in (rings[0], rings[-1]):
            if len(set(ring)) > 2:
                try:
                    bm.faces.new(ring)
                except ValueError:
                    pass
        bm.transform({"y": Matrix.Identity(4), "z": Matrix.Rotation(-math.pi / 2, 4, "X"), "x": Matrix.Rotation(-math.pi / 2, 4, "Z")}[axis])
        return self.add(bm, color, at, r, **k)

    def tube(self, path, rad, seg=6, color="#888888", closed=False, **k):
        bm = bmesh.new()
        P = [Vector(p) for p in path]
        n = len(P)
        rings = []
        up = Vector((0.0123, 1, 0.0321)).normalized()
        for i, p in enumerate(P):
            t = (P[(i + 1) % n] - P[i - 1]) if closed else (P[min(i + 1, n - 1)] - P[max(i - 1, 0)])
            t.normalize()
            s = t.cross(up)
            if s.length < 0.1:
                s = t.cross(Vector((1, 0, 0)))
            s.normalize()
            u = s.cross(t)
            rr = rad[i] if isinstance(rad, (list, tuple)) else rad
            rings.append([bm.verts.new(p + (s * math.cos(math.tau * j / seg) + u * math.sin(math.tau * j / seg)) * rr) for j in range(seg)])
        pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
        for a, b in pairs:
            for j in range(seg):
                bm.faces.new((a[j], a[(j + 1) % seg], b[(j + 1) % seg], b[j]))
        if not closed:
            bm.faces.new(rings[0]); bm.faces.new(rings[-1])
        return self.add(bm, color, **k)

    def ring(self, R, rad, at=(0, 0, 0), color="#888888", seg=16, side=6, axis="y", r=(0, 0, 0), **k):
        pts = [(math.cos(math.tau * i / seg) * R, math.sin(math.tau * i / seg) * R) for i in range(seg)]
        m = {"y": lambda a, b: (a, 0, b), "z": lambda a, b: (a, b, 0), "x": lambda a, b: (0, a, b)}[axis]
        R_ = rot(r)
        return self.tube([tuple(R_ @ Vector(m(a, b)) + Vector(at)) for a, b in pts], rad, side, color, closed=True, **k)

    # --- finishing --------------------------------------------------------------
    def save(self, ao=0.55, reach=0.0, rays=40, ground=None, sun=None, keep=True):
        """ao = how dark corners get, reach = how far away something still darkens (0 = by size)."""
        T = self.tris
        if any(t[4] is not None for t in T):      # all of one body part in one stretch, so it can be cut on its own
            T = sorted(T, key=lambda t: {9: 5, 10: 5, 11: 5, 12: 8, 13: 8, 14: 8}.get(int(t[4][0][0]), int(t[4][0][0])))
        P = np.array([t[0] for t in T], dtype=np.float64)                   # n,3,3
        N = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        ln = np.linalg.norm(N, axis=1)
        good = ln > 1e-12
        P, N, ln = P[good], N[good], ln[good]
        T = [t for t, g in zip(T, good) if g]
        F = N / ln[:, None]
        # smooth normals for the outline: everything at the same spot moves the same way
        key = np.round(P.reshape(-1, 3), 4)
        _, inv = np.unique(key, axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        S = np.zeros((inv.max() + 1, 3))
        e1 = P[:, [1, 2, 0]] - P; e2 = P[:, [2, 0, 1]] - P
        ang = np.arccos(np.clip((e1 * e2).sum(-1) / np.maximum(np.linalg.norm(e1, axis=-1) * np.linalg.norm(e2, axis=-1), 1e-12), -1, 1))
        np.add.at(S, inv, (F[:, None, :] * ang[:, :, None]).reshape(-1, 3))
        S /= np.maximum(np.linalg.norm(S, axis=1), 1e-9)[:, None]
        S = S[inv]
        light = np.ones(len(P) * 3)
        if ao > 0:
            size = float(np.linalg.norm(P.reshape(-1, 3).max(0) - P.reshape(-1, 3).min(0)))
            rch = reach or size * 0.35
            tree = BVHTree.FromPolygons([tuple(p) for p in P.reshape(-1, 3)], [(i * 3, i * 3 + 1, i * 3 + 2) for i in range(len(P))])
            rr = random.Random(5)
            dirs = []
            for i in range(rays):
                z = 1 - (i + 0.5) / rays * 0.98
                a = i * 2.399963
                q = math.sqrt(1 - z * z)
                dirs.append(Vector((q * math.cos(a), q * math.sin(a), z)))
            light = self._ao(P, F, tree, dirs, rch, ao, ground)
        col = np.zeros((len(P) * 3, 4), np.float32)
        for i, t in enumerate(T):
            col[i * 3:i * 3 + 3, :3] = t[1]            # one colour, or one for each corner
        col[:, 3] = light
        uv = np.array([[t[2], v] for t in T for v in (t[3] if isinstance(t[3], tuple) else (t[3],) * 3)], np.float32)
        skin = any(t[4] is not None for t in T)
        os.makedirs(OUT, exist_ok=True)
        n = len(P) * 3
        # Godot wants the front side clockwise
        turn = (np.arange(len(P))[:, None] * 3 + np.array([0, 2, 1])).reshape(-1)
        P = P.reshape(-1, 3)[turn].reshape(-1, 3, 3); S = S[turn]; col = col[turn]; uv = uv[turn]
        with open(os.path.join(OUT, self.name + ".mdl"), "wb") as f:
            f.write(struct.pack("<4i", 0x4C444D31, n, 1 if skin else 0, len(self.solid)))
            f.write(P.reshape(-1, 3).astype("<f4").tobytes())
            f.write(np.repeat(F, 3, axis=0).astype("<f4").tobytes())
            f.write(S.astype("<f4").tobytes())
            f.write(col.astype("<f4").tobytes())
            f.write(uv.astype("<f4").tobytes())
            if skin:
                W = np.array([w for t in T for w in t[4]], np.float32)[turn]      # n, 7: main, other, blend, joint, centre xyz
                f.write(W.astype("<f4").tobytes())
            for c, h, r in self.solid:
                f.write(struct.pack("<9f", *c, *h, *[math.radians(a) for a in r]))
        print("%-16s %6d facets" % (self.name, len(P)))
        return self

    def _ao(self, P, F, tree, dirs, reach, ao, ground):
        out = np.ones(len(P) * 3)
        cache = {}
        for i in range(len(P)):
            n = Vector(F[i])
            q = n.to_track_quat("Z", "Y").to_matrix()
            c = Vector(P[i].mean(0))
            # one tone for the whole facet
            k = 0.0
            for d in dirs:
                w = q @ d
                h = tree.ray_cast(c + n * (reach * 0.004 + 1e-4), w, reach)
                if h[0] is not None:
                    k += 1.0 - h[3] / reach
                elif ground is not None and w.y < -0.02:
                    t = (c.y - ground) / -w.y
                    if t < reach:
                        k += 1.0 - max(t, 0.0) / reach
            out[i * 3:i * 3 + 3] = 1.0 - ao * min(1.0, k / len(dirs) * 1.7)
        return out


def loft(model, rings, skins, color, centres=None, cap0=None, cap1=None, tint=0.04, glow=0.0, metal=0.0):
    """Skin over rings of points. skins[i] = (main bone, other bone, blend, joint); centres[i] = middle of that ring."""
    n = len(rings[0])
    if centres is None:
        centres = [tuple(np.mean(np.array(r), axis=0)) for r in rings]
    faces = []
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n
            faces.append([(i, j), (i, k), (i + 1, k), (i + 1, j)])
    # make sure the outside is really outside
    Q = np.array(rings, dtype=float)
    mid = Q.reshape(-1, 3).mean(0)
    vol = 0.0
    for i in range(len(rings) - 1):
        for j in range(n):
            a, b, c_ = Q[i, j] - mid, Q[i, (j + 1) % n] - mid, Q[i + 1, j] - mid
            vol += float(np.dot(a, np.cross(b, c_)))
    if vol < 0:
        rings = [list(r)[::-1] for r in rings]
    P = lambda a: np.array(rings[a[0]][a[1]])
    W = lambda a: (*skins[a[0]][:3], model.shell, *centres[a[0]])
    whole = np.array([p for r in rings for p in r])
    def emit(pts, sk, col, raw=None):
        model.tris.append(([tuple(p) for p in pts], col, 1.0 if raw == FLESH else glow, metal, sk))
    def tone(c):
        k = 1.0 + model.rng.uniform(-tint, tint)
        return tuple(min(1.0, max(0.0, x * k)) for x in rgb(c))
    for f in faces:
        q = [P(a) for a in f]
        mid = sum(q) / 4
        nn = np.cross(q[1] - q[0], q[3] - q[0]) + np.cross(q[2] - q[1], q[0] - q[1])
        nn /= max(np.linalg.norm(nn), 1e-9)
        c = color(mid, nn, f[0][0]) if callable(color) else color
        sk = [W(a) for a in f]
        d = 0 if np.linalg.norm(q[0] - q[2]) < np.linalg.norm(q[1] - q[3]) else 1
        for t in (((0, 1, 2), (0, 2, 3)) if d == 0 else ((0, 1, 3), (1, 2, 3))):
            emit([q[a] for a in t], [sk[a] for a in t], tone(c), c)
    for which, cap in ((0, cap0), (len(rings) - 1, cap1)):
        if cap is None:
            continue
        tip, c = cap
        for j in range(n):
            k = (j + 1) % n
            a, b = (which, j), (which, k)
            pts = [np.array(tip), P(b), P(a)] if which == 0 else [np.array(tip), P(a), P(b)]
            emit(pts, [(*skins[which][:3], model.shell, *centres[which])] * 3, tone(c), c)
    _next_shell(model)


def _next_shell(model):
    model.shell += 1


def super_ring(centre, right, fwd, a, b, n, power=2.6, turn=0.5):
    """A rounded-square ring of n points."""
    out = []
    for i in range(n):
        t = math.tau * (i + turn) / n
        c, s = math.cos(t), math.sin(t)
        x = math.copysign(abs(c) ** (2 / power), c) * a
        y = math.copysign(abs(s) ** (2 / power), s) * b
        out.append(tuple(np.array(centre) + np.array(right) * x + np.array(fwd) * y))
    return out
