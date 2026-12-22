"""Things you carry. The black duffel bag comes in five stages, from nearly empty to stuffed full. Its opening looks up (+Y), its front is +Z."""
from kit import *
BLK, STRAP, STEEL = "#1a1b1f", "#24262c", "#a9afb8"
def P_(o, c, **k): k.setdefault("wear", 0); k.setdefault("var", .02); k.setdefault("dirt", .3); return paint(o, c, top=mix(c, "#ffffff", .06), low=mix(c, "#000000", .15), ink=0, **k)
def duffel(stage):
    k = stage / 4.; L, D, H = .50, .245 + .02 * k, .150 + .125 * k; M = Model(f"duffel_{stage}", ink=0); nu, nv = 21, 36; us = np.linspace(-1, 1, nu); th = np.arange(nv) * 2 * math.pi / nv; se = lambda q, e: math.copysign(abs(q) ** e, q); g = np.random.default_rng(4); SX = .19
    def pt(u, t, off=0.):
        end = (1 - abs(u) ** 6) ** .5; x = u * L / 2 * (1 - .02 * (1 - k)); w = (.90 + .10 * end); y = se(math.sin(t), .80) * (H / 2 - off) * w; z = se(math.cos(t), .80) * (D / 2 - off) * w; sag = (1 - k) * .30 * H * math.cos(u * 1.35) ** 2 * max(0., math.sin(t)); y = max(y, -H / 2 * .90) - sag; wr = (.0065 * (1 - .7 * k)) * (math.sin(u * 9 + t * 2.2) * .6 + math.sin(u * 17 - t * 3.1 + 1) * .4) * (1 - abs(u) ** 8); return (x, y + wr * math.sin(t), z + wr * math.cos(t))
    slit = lambda i, j: abs((us[i] + us[i + 1]) / 2) * L / 2 < SX and abs(((th[j] + math.pi / nv) - math.pi / 2)) < .30
    for inner in (0, 1):
        bm = bmesh.new(); V_ = [[bm.verts.new(pt(u, t, .012 * inner)) for t in th] for u in us]
        for i in range(nu - 1):
            for j in range(nv):
                if slit(i, j): continue
                q = (V_[i][j], V_[i][(j + 1) % nv], V_[i + 1][(j + 1) % nv], V_[i + 1][j]); bm.faces.new(q if not inner else q[::-1])
        if not inner: bm.faces.new(V_[0][::-1]); bm.faces.new(V_[-1])
        else: bm.faces.new(V_[0]); bm.faces.new(V_[-1][::-1])
        o = obj(bm); c = sum((f.center.dot(f.normal) for f in o.data.polygons)); (o.data.flip_normals() if (c < 0) != bool(inner) else None); M.add(P_(o, BLK if not inner else "#0a0a0c"))
    e0, e1 = [j for j in range(nv) if slit(nu // 2, j)][0], [j for j in range(nv) if slit(nu // 2, j)][-1] + 1; iu = [i for i in range(nu) if abs(us[i]) * L / 2 <= SX + .001]
    for j in (e0, e1 % nv): path = [V(pt(us[i], th[j])) + V((0, .002, 0)) for i in iu]; M.add(P_(loft(path, [(.0085, .0022)] * len(path), shape=[(-1, -1), (-1, 1), (1, 1), (1, -1)], up=(0, 1, 0)), "#2c2e35")); M.add(P_(loft([p + V((0, .0026, (-.0065 if th[j] < math.pi / 2 else .0065))) for p in path], .0022, n=5), STEEL, shine=.9))
    a = V(pt(us[iu[-1]], math.pi / 2)); M.add(P_(box((.016, .006, .011), xf(a + V((.004, .004, 0))), .002), STEEL, shine=1.)); M.add(P_(box((.024, .0025, .007), xf(a + V((.022, .003, 0)))), STRAP))
    top = pt(0, math.pi / 2)[1]; hy = top + .105 + .02 * (1 - k)
    for s in (-1, 1):   # two handles meeting in a soft grip
        j0 = pt(.42, .62 if s > 0 else math.pi - .62); b = lambda x: V((x, j0[1], s * abs(j0[2]))); low = lambda x: V((x, -H / 2 * .7, s * D / 2 * .99)); path = [low(-.105), b(-.105), V((-.085, hy - .035, s * .026)), V((-.045, hy, s * .010)), V((.045, hy, s * .010)), V((.085, hy - .035, s * .026)), b(.105), low(.105)]; M.add(P_(loft(path, [(.0125, .0022)] * 8, shape=[(-1, -1), (-1, 1), (1, 1), (1, -1)], up=(1, 0, 0.001)), STRAP))
    M.add(P_(tube((-.047, hy, 0), (.047, hy, 0), .0145, .0145, 12, .003), "#2c2e35"))
    for s in (-1, 1): e = V((s * L / 2, H * .18, 0)); M.add(P_(put(loft([(0, math.cos(t) * .013, math.sin(t) * .013) for t in np.arange(12) * math.pi / 6], .0022, n=5, closed=True, up=(1, 0, 0)), xf(e + V((s * .008, 0, 0)))), STEEL, shine=1.)); M.add(P_(box((.006, .05, .16), xf((s * L / 2 * .985, 0, 0)), .002), STRAP))
    x = np.linspace(-1, 1, 15); path = [V((q * (L / 2 + .012), H * .18 - .012 - (1 - q * q) * H * .62, (D / 2 + .012) * (1 - abs(q) ** 5) ** .5)) for q in x]; M.add(P_(loft(path, [(.0160, .0020)] * 15, shape=[(-1, -1), (-1, 1), (1, 1), (1, -1)], up=(0, 1, 0)), STRAP)); M.add(P_(box((.030, .040, .006), xf(path[4] + V((0, 0, .003)), (0, 0, .25)), .002), STEEL, shine=.8)); M.add(P_(box((.105, .034, .002), xf((.10, H * .10, D / 2 * .985), (-.10, 0, 0)), .0008), "#e9e9ea")); M.finish(ao=.05, ao_k=.5); json_[f"duffel_{stage}"] = dict(w=L, h=H, d=D, hy=hy)
json_ = {}
def all_gear(): [duffel(i) for i in range(5)]; json.dump(json_, open(f"{OUT}/bags.json", "w"))
