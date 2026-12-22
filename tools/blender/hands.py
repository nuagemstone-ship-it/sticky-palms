"""Your hands: slim, human-shaped, three fingers, in thin black gloves. Plus the hoodie sleeve and the smartwatch.
One smooth skin over ten bones, so it bends without gaps. a = towards the fingertips, s = towards the thumb side, p = towards the palm."""
from kit import *
from scipy.ndimage import gaussian_filter
F, S, N_ = V((0, -.92, -.39)).normalized(), V((0, .39, -.92)).normalized(), V((1, 0, 0))   # grip pose of the left controller
FR = np.array(Matrix((F, S, N_)).transposed()); C0 = np.array(N_ * -.022 - F * .014)
h2m = lambda P: C0 + np.asarray(P, float) @ FR.T
def unit(v): v = np.array(v, float); return v / np.linalg.norm(v)
# joints: where every finger starts, its direction, the length of its bones, how thick it is at each joint
def chain(b, d, L, bend, up=(0, 0, 1)):
    """Joints of a finger that curls a little towards the palm by itself."""
    P = [np.array(b, float)]; d = unit(d); up = np.array(up, float); side = unit(np.cross(up, d)); a = 0.
    for l, k in zip(L, bend): a += k; q = d * np.cos(a) + unit(up - d * (up @ d)) * np.sin(a); P.append(P[-1] + q * l)
    return P
FING = dict(th=(chain((-.052, .019, .010), (.82, .46, .36), (.040, .035, .027), (0, -.08, .08), (.3, -.75, .6)), (.0180, .0168, .0154, .0126)),
            ix=(chain((.018, .0182, -.001), (1, -.015, 0), (.044, .028, .022), (.10, .16, .12)), (.0166, .0158, .0148, .0124)),
            ou=(chain((.013, -.0180, 0), (1, .025, 0), (.043, .027, .022), (.12, .17, .13)), (.0172, .0163, .0152, .0128)))
def field(P):
    u = lambda a, b, k: smin(a, b, k); wr = lambda a, s, p: np.stack([P[..., 0] - a, (P[..., 1] - s), (P[..., 2] - p)], -1)
    d = cap(P, (-.052, .010, -.001), (.012, .0175, -.002), .0160, .0160); d = u(d, cap(P, (-.052, -.010, -.001), (.009, -.0172, -.001), .0160, .0166), .016)   # back of the hand
    d = u(d, ell(P, (-.022, .001, .000), (.044, .036, .0165)), .010); d = u(d, ell(P, (-.036, .019, .012), (.027, .0150, .0130)), .012); d = u(d, ell(P, (-.034, -.017, .009), (.030, .0140, .0115)), .012)
    q = wr(0, 0, 0); r = np.sqrt((q[..., 1] / .0275) ** 2 + (q[..., 2] / .0208) ** 2); w = np.maximum((r - 1) * .0215, np.maximum(-.098 - q[..., 0], q[..., 0] + .050)); d = u(d, w, .016)   # wrist
    fs = []
    for k, (J, R) in FING.items():
        f = cap(P, J[0], J[1], R[0], R[1]); f = np.minimum(f, np.minimum(cap(P, J[1], J[2], R[1], R[2]), cap(P, J[2], J[3], R[2], R[3]))); fs.append(f)
    d = u(d, fs[0], .014); d = u(d, np.minimum(fs[1], fs[2]), .009)
    for s, a in ((.0182, .016), (-.0180, .011)): d = u(d, np.linalg.norm(P - np.array([a, s, -.0100]), axis=-1) - .0080, .008)   # knuckles
    for s0, s1 in ((.0155, .0178), (.0005, .0008), (-.0150, -.0174)): d = u(d, cap(P, (-.044, s0 * .60, -.0160), (-.004, s1, -.0166), .0012, .0010), .0014)   # three stitched lines on the back, like on a leather glove
    cuff = np.maximum((np.sqrt((q[..., 1] / .0280) ** 2 + (q[..., 2] / .0215) ** 2) - 1) * .0235, np.abs(q[..., 0] + .083) - .0035); return u(d, cuff, .0015)
def write(name, v, n, c, uv, soft, f, b=None, w=None):
    dat = dict(v=v.astype("<f4"), n=n.astype("<f4"), c=c.astype("<f4"), uv=uv.astype("<f4"), i=np.asarray(f, "<i4")[:, ::-1].reshape(-1), t=np.stack([soft, soft * 0], 1).astype("<f4"))
    if b is not None: dat["b"] = b.astype("<i4"); dat["w"] = w.astype("<f4")
    with open(f"{OUT}/{name}.bin", "wb") as fh:
        j = json.dumps({k: a.size for k, a in dat.items()}).encode(); fh.write(np.array([len(j)], "<i4").tobytes() + j + b" " * (-len(j) % 4)); [fh.write(a.reshape(-1).tobytes()) for a in dat.values()]
    ALL[name] = dict(tris=len(f), ink=0, verts=len(v), size=[])
def hand():
    lo, hi, st = np.array([-.104, -.048, -.030]), np.array([.124, .092, .078]), .0019; from skimage.measure import marching_cubes
    ax = [np.arange(l, h, st) for l, h in zip(lo, hi)]; G = np.stack(np.meshgrid(*ax, indexing="ij"), -1); D_ = field(G); v, f, _, _ = marching_cubes(D_, 0, spacing=(st,) * 3); v = v + lo; o = from_arrays(v, f[:, ::-1]); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free(); mod(o, "DECIMATE", ratio=4600 / len(o.data.polygons)); me = o.data; me.calc_loop_triangles(); v = np.array([q.co for q in me.vertices]); T = np.array([t.vertices for t in me.loop_triangles])
    e = 6e-4; g = np.stack([field(v + np.eye(3)[i] * e) - field(v - np.eye(3)[i] * e) for i in range(3)], 1); n = g / np.linalg.norm(g, axis=1)[:, None]   # normals straight from the shape, so it is perfectly smooth
    ao = np.clip(np.mean([np.clip(field(v + n * t) / t, 0, 1) for t in (.004, .008, .014)], 0), 0, 1); c = np.repeat(np.sqrt(np.array([[.0150, .0155, .0180]])), len(v), 0) * (.62 + .38 * ao[:, None]); c = np.concatenate([c, np.zeros((len(v), 1))], 1)
    # which bone moves which bit of skin
    names = ["th", "ix", "ou"]; dist = np.stack([np.min([cap(v, FING[k][0][i], FING[k][0][i + 1], FING[k][1][i], FING[k][1][i + 1]) for i in range(3)], 0) for k in names], 1); B = np.zeros((len(v), 10)); near = dist.argmin(1)
    ss = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    for i, k in enumerate(names):
        J, R = FING[k]; m = near == i; d = [unit(J[j + 1] - J[j]) for j in range(3)]; along = [((v - J[j]) * d[j]).sum(1) for j in range(3)]; w1 = ss((along[0] + (.004 if i else .010)) / (.016 if i else .026)); w2 = ss((along[1] + .007) / .014); w3 = ss((along[2] + .006) / .012); far = ss(1 - (dist[:, i] - .002) / .012); w1 = w1 * far; w2 = w2 * w1; w3 = w3 * w2; b0 = 1 + i * 3
        B[m, b0] = (w1 - w2)[m]; B[m, b0 + 1] = (w2 - w3)[m]; B[m, b0 + 2] = w3[m]; B[m, 0] = (1 - w1)[m]
    top = np.argsort(-B, 1)[:, :4]; w = np.take_along_axis(B, top, 1); w /= w.sum(1, keepdims=True); write("hand", h2m(v), n @ FR.T, c, np.stack([np.full(len(v), .30), np.zeros(len(v))], 1), np.ones(len(v)), T, top, w)
    json.dump({k: [[round(float(x), 5) for x in h2m(p)] for p in FING[k][0]] for k in names}, open(f"{OUT}/hand_joints.json", "w")); bpy.data.objects.remove(o, do_unlink=True)
def sleeve():
    """A soft hoodie sleeve: ribbed cuff, a few folds, dark inside. White here, the game gives it the colour of your clothes."""
    n = 40; A = np.arange(n) * 2 * np.pi / n; rows = []
    prof = [(-.0865, .84, 0), (-.0865, .98, 0), (-.0880, 1.03, 1), (-.096, 1.05, 1), (-.106, 1.05, 1), (-.114, 1.04, 1), (-.117, 1.02, .5), (-.121, 1.12, 0), (-.128, 1.24, 0), (-.140, 1.27, 0), (-.154, 1.24, 0), (-.168, 1.29, 0), (-.184, 1.30, 0), (-.200, 1.34, 0), (-.218, 1.36, 0), (-.236, 1.38, 0), (-.250, 1.36, 0), (-.254, 1.28, 0), (-.252, 1.10, 0), (-.248, .4, 0)]
    prof = [(a, 1 + (k - 1) * .58 if k > 1.1 else k, r) for a, k, r in prof]; body_ = [q for q in prof if q[0] < -.119]; keep = [q for q in prof if q[0] >= -.119]; tail = body_[-4:]; body_ = body_[:-3]; xs = np.linspace(body_[0][0], body_[-1][0], 34); prof = keep + [(float(x), float(np.interp(-x, [-q[0] for q in body_], [q[1] for q in body_])), 0) for x in xs] + tail[1:]
    for a, k, rib in prof:
        r = []; fold = 0 if rib or a > -.119 or k < 1.12 else .8
        for t in A: q = k * (1 + rib * .014 * np.cos(t * 20) + fold * (.034 * np.sin(t * 2 + a * 70) + .022 * np.sin(t * 3 - a * 120 + 1) + .020 * np.sin(a * 260 + np.sin(t) * 2.4) * (.5 + .5 * np.sin(t + 1)))); r.append((a + fold * .003 * np.sin(t * 2 + 1), np.cos(t) * .0300 * q, np.sin(t) * .0245 * q + .001))
        rows.append(r)
    v = np.array(rows).reshape(-1, 3); m = len(prof); idx = lambda i, j: i * n + j % n; f = np.array([t for i in range(m - 1) for j in range(n) for t in ((idx(i, j), idx(i + 1, j), idx(i + 1, j + 1)), (idx(i, j), idx(i + 1, j + 1), idx(i, j + 1)))]); A_ = v[f]; fn = np.cross(A_[:, 1] - A_[:, 0], A_[:, 2] - A_[:, 0]); mid = A_.mean(1); out = np.stack([np.zeros(len(mid)), mid[:, 1], mid[:, 2]], 1); s = np.sign((fn * out).sum(1).sum()); f = f if s > 0 else f[:, ::-1]; fn = fn * s; vn = np.zeros_like(v); [np.add.at(vn, f[:, i], fn) for i in range(3)]; vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-9)[:, None]
    sh = np.array([.86 if rib else 1. for _, k, rib in prof]).repeat(n); sh[:n] = .15; sh[-2 * n:] = .10; crease = np.clip(1 + np.gradient(np.linalg.norm(v.reshape(m, n, 3)[..., 1:], axis=-1), axis=1).reshape(-1) * 120, .8, 1.1); c = np.concatenate([np.repeat(np.sqrt(np.clip(sh * crease, 0, 1))[:, None], 3, 1), np.zeros((len(v), 1))], 1); write("sleeve", h2m(v), vn @ FR.T, c, np.zeros((len(v), 2)), np.ones(len(v)), f)
def watch():
    """A slim smartwatch on the back of the wrist: metal case, dark glass, a soft strap. The screen itself is drawn by the game."""
    M = Model("watch", ink=0); K = Matrix.Translation(C0) @ Matrix(FR).to_4x4(); a0 = -.0765; add = lambda o, col, **k: M.add(paint(put(o, K), col, wear=0, var=0, dirt=.1, **k))
    strap = [(math.cos(t) * .0300, math.sin(t) * .0238) for t in np.linspace(-1.02 * math.pi, .02 * math.pi, 22)]; strap = [(math.cos(t) * .0296, math.sin(t) * .0236) for t in np.arange(26) * 2 * math.pi / 26]; add(loft([(a0, s, p) for s, p in strap], [(.0016, .0100)] * 26, shape=[(-.4, -1), (1, -.85), (1, .85), (-.4, 1), (-1, .85), (-1, -.85)], closed=True, up=(1, 0, 0)), "#1d1f25", low="#15171c", top="#24272e")
    rr = lambda w, h, r, z, k=5: [(a0 + sx * (w - r) + math.cos(t) * r, sy * (h - r) + math.sin(t) * r, z) for sx, sy, t0 in ((1, 1, 0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)) for t in np.linspace(t0 * math.pi / 2, (t0 + 1) * math.pi / 2, k)]
    add(rings([rr(.0165, .0200, .0060, -.0225), rr(.0175, .0210, .0066, -.0240), rr(.0175, .0210, .0066, -.0285), rr(.0166, .0201, .0060, -.0297)], cap_lo=True), "#8f959e", top="#b4bac2", low="#5a5f68", shine=1.); add(rings([rr(.0160, .0195, .0056, -.0296), rr(.0156, .0191, .0053, -.0302)]), "#07090d", top="#07090d", low="#07090d", shine=.6); add(tube((a0 + .004, -.0208, -.0262), (a0 + .004, -.0228, -.0262), .0026, .0024, 12), "#a9afb8", shine=1.)
    M.finish(ao=.008, ao_k=.4); json.dump(dict(at=[round(float(x), 5) for x in h2m((a0, 0, -.0304))], right=list(map(float, FR[:, 0])), up=list(map(float, -FR[:, 1] * -1)), out=list(map(float, -FR[:, 2])), w=.0300, h=.0370), open(f"{OUT}/watch.json", "w"))
def all_hands(): hand(); sleeve(); watch()
