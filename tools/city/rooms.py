"""Rooms you can walk into. Each has its own mesh and light, and is only drawn when you are close.
THINGS lists what the game has to put there: beds, buttons, doors, loot, people."""
from light import *
RM, RLIGHT, THINGS = {}, {}, {}
T_ = .16          # thickness of outside walls
class Room:
    def __init__(s, name, x0, z0, x1, z1, h):
        s.name, s.G, s.h = name, Geo(), h; RM[name] = s.G; RLIGHT[name] = []; THINGS[name] = dict(rect=[x0, z0, x1, z1], h=h, things=[]); s.x0, s.z0, s.x1, s.z1 = x0 + T_, z0 + T_, x1 - T_, z1 - T_; s.holes = [d for d in PANES + DOORS if d["at"] == name]
    def thing(s, kind, x, z, yaw=0., y=WALK, **k): THINGS[s.name]["things"].append(dict(k=kind, p=[round(float(q), 3) for q in (x, y, z)], r=round(float(yaw), 3), **k))
    def lamp(s, x, y, z, col="#ffc987", reach=6., power=1.5, model=None, aim=(0, -1, 0)):
        RLIGHT[s.name].append((np.array([x, y - .72 if model else y, z], float), hexc(col), reach, power, None if aim is None else np.array(aim, float)))
        if model: s.G.piece(model, (x, y, z))
    def put(s, name, x, z, yaw=0., y=WALK, scale=1., solid=None, tint=None):
        s.G.piece(name, (x, y, z), yaw, scale, tint)
        if solid is None: v = load_piece(name)[0] * (np.array(scale) if hasattr(scale, "__len__") else scale); lo, hi = v.min(0), v.max(0); c = (lo + hi) / 2; ca, sa = np.cos(yaw), np.sin(yaw); s.G.solid((x + c[0] * ca + c[2] * sa, y + c[1], z - c[0] * sa + c[2] * ca), hi - lo, yaw)
        elif solid: [s.G.solid((x + b[0] * np.cos(yaw) + b[2] * np.sin(yaw), y + b[1], z - b[0] * np.sin(yaw) + b[2] * np.cos(yaw)), b[3:6], yaw) for b in solid]
    def inner(s, a, b, col, base=None, h=None, stripe=None, y0=WALK, skirt=None, tex=PLASTER):
        """An inside wall from a to b, seen with a on the left. Leaves the doors and windows of the building open."""
        w = Wall(s.G, a, b, y0, h or s.h); w.tex = tex; cuts = []
        for d in s.holes:
            p = np.array([d["p"][0], 0, d["p"][2]]); q = p - w.a * [1, 0, 1]
            if abs(q @ w.n) < .45 and -.1 < q @ w.d < w.W + .1: u = q @ w.d; cuts.append((u - d["w"] / 2, u + d["w"] / 2, d["p"][1] - y0, d["p"][1] - y0 + d["h"]))
        cuts.sort(); u = 0.; H = (h or s.h) - y0; f = lambda u0, u1, v0, v1: [w.quad(u0, u1, max(v0, lo), min(v1, hi), c, own=False, grad=False) for lo, hi, c in (((0, stripe[0], stripe[1]), (stripe[0], H, col)) if stripe else ((0, H, col),))]
        for c in cuts: f(u, c[0], 0, H); f(c[0], c[1], 0, max(0, c[2])); f(c[0], c[1], c[3], H); r = dark(col, .15); P = w.P; [s.G.face(q, r) for q in ([P(c[0], c[2], 0), P(c[0], c[2], -T_), P(c[0], c[3], -T_), P(c[0], c[3], 0)], [P(c[1], c[2], -T_), P(c[1], c[2], 0), P(c[1], c[3], 0), P(c[1], c[3], -T_)], [P(c[0], c[3], 0), P(c[0], c[3], -T_), P(c[1], c[3], -T_), P(c[1], c[3], 0)], [P(c[0], c[2], -T_), P(c[0], c[2], 0), P(c[1], c[2], 0), P(c[1], c[2], -T_)])]; u = c[1]
        f(u, w.W, 0, H)
        if skirt: [w.slab(a_, b_, 0, .10, .025, skirt, solid=False, under=False, ends=False) for a_, b_ in zip([0] + [c[1] for c in cuts if c[2] < .1], [c[0] for c in cuts if c[2] < .1] + [w.W])]
        return w
    def floor(s, col, col2=None, step=.8, holes=(), wood=False, tex=CONC):
        xs = np.arange(s.x0, s.x1 + step * .5, step); xs[-1] = s.x1; zs = np.arange(s.z0, s.z1 + step * .5, step); zs[-1] = s.z1; cut = [(a - .56, b - .56, a + .56, b + .56) for a, b in holes]; ch = Chart((s.x0, WALK, s.z1), (1, 0, 0), (0, 0, -1), s.x1 - s.x0, s.z1 - s.z0)
        for x in range(len(xs) - 1) if not wood else [0]:
            for z in range(len(zs) - 1):
                q0 = (xs[x], zs[z], s.x1 if wood else xs[x + 1], zs[z + 1]); c = (col if (x + z) % 2 or col2 is None else col2) if not wood else mixc(col, col2, float(rng.random()))
                for q in rects_minus(q0, cut): s.G.face([(q[0], WALK, q[3]), (q[2], WALK, q[3]), (q[2], WALK, q[1]), (q[0], WALK, q[1])], c, chart=ch, tex=tex)
    def ceiling(s, col): s.G.face([(s.x0, s.h, s.z0), (s.x1, s.h, s.z0), (s.x1, s.h, s.z1), (s.x0, s.h, s.z1)], col, tex=PLASTER)
    def walls(s, col, **k): c = [(s.x0, s.z0), (s.x1, s.z0), (s.x1, s.z1), (s.x0, s.z1)]; return [s.inner(a, b, col, **k) for a, b in zip(c, c[1:] + c[:1])]
def hideout():
    """Bob's old boathouse, rebuilt inside as a bright loft: white walls, flat ceiling with light strips, concrete floor, one huge window to the sea."""
    r = Room("hideout", -117.2, -16.4, -108.9, -3.2, 2.86); G = r.G; WHT = "#f0eee9"; X0, Z0, X1, Z1 = r.x0, r.z0, r.x1, r.z1; r.floor("#d9d2c6", "#cfc7ba", 1.6, [(-110.6, -11.4)]); r.ceiling("#fffaf0"); c_ = [(X0, Z0), (X1, Z0), (X1, Z1), (X0, Z1)]; [r.inner(a, b, k, skirt="#fff6e6") for a, b, k in zip(c_, c_[1:] + c_[:1], ("#4cc0b4", "#ffe2b4", "#ff9c80", "#fff0dc"))]; PZ = -12.4
    G.box(((X0 - 112.0) / 2, r.h / 2 + .04, PZ), (-112.0 - X0, r.h - .08, .14), "#3a3f78", skip="yYx", solid=True, tex=PLASTER)   # the screen wall
    led = lambda x0, z0, x1, z1, n: (G.box(((x0 + x1) / 2, r.h - .012, (z0 + z1) / 2), (max(abs(x1 - x0), .045), .024, max(abs(z1 - z0), .045)), "#fff4e2", skip="Y", mat=NEON), [r.lamp(x0 + (x1 - x0) * (i + .5) / n, r.h - .10, z0 + (z1 - z0) * (i + .5) / n, "#fff1dc", 5.4, 1.02) for i in range(n)])
    led(-115.2, Z0 + .8, -115.2, PZ - .5, 3); led(-111.0, Z0 + .8, -111.0, Z1 - .8, 9); led(-115.2, PZ + .6, -115.2, Z1 - .8, 6); led(-115.2, Z1 - .8, -111.0, Z1 - .8, 4); led(-115.2, PZ + .6, -111.0, PZ + .6, 4)
    G.box(((X0 - 112.0) / 2, r.h - .06, PZ + .10), (-112.2 - X0, .02, .02), "#43d3ff", mat=NEON); [r.lamp(X0 + .8 + 1.2 * i, r.h - .16, PZ + .22, "#7fdcff", 2.6, .42) for i in range(4)]
    r.put("bed", -115.98, -4.32, np.pi / 2, solid=[(0, .2, 0, 1.12, .40, 1.86), (0, .34, -.93, 1.12, .60, .06)]); r.thing("bed", -115.98, -4.32, np.pi / 2); r.put("floorlamp", -116.7, -5.35, np.pi / 2, solid=[(0, .7, 0, .06, 1.4, .06)]); r.lamp(-116.4, 1.25, -5.35, "#ffd9a0", 2.6, .8)
    r.put("rug", -115.2, -8.7, 0., solid=False); r.put("sofa", -113.9, -8.7, -np.pi / 2, solid=[(0, .22, 0, 2.2, .44, .78), (0, .46, -.31, 2.1, .44, .20)]); r.put("coffee", -115.3, -8.7, np.pi / 2, solid=[(0, .29, 0, 1.0, .05, .56)]); r.put("monstera", -116.55, -11.75, .3, solid=[(0, .17, 0, .36, .34, .36)]); r.put("monstera", -109.5, -7.75, 2.1, scale=.86, solid=[(0, .17, 0, .32, .34, .32)])
    r.put("kitchen", -111.55, Z1 - .29, np.pi, solid=[(0, .31, 0, 2.74, .62, .60), (0, 1.36, -.14, 2.7, .42, .30)]); r.put("fridge", -113.35, Z1 - .30, np.pi); [r.lamp(-112.3 + .75 * i, 1.10, Z1 - .30, "#ffeccc", 1.5, .55) for i in range(3)]; [r.put("stool", x, -4.75, 0) for x in (-112.0, -111.2)]
    r.put("desk", -109.42, -5.55, -np.pi / 2, solid=[(0, .53, 0, 1.7, .04, .66), (0, .80, -.10, 1.5, .32, .05)]); r.put("office_chair", -110.15, -5.55, np.pi / 2 + .4)
    r.put("wardrobe", -116.2, PZ - .32, np.pi); r.thing("wardrobe", -116.2, PZ - .32, np.pi); r.put("rack", -114.7, PZ - .34, np.pi, solid=[(0, 1.27, 0, .98, .04, .04)]); r.put("steelbench", -112.9, Z0 + .36, 0., solid=[(0, .56, 0, 2.0, .06, .64), (.6, .38, 0, .62, .3, .5)]); r.thing("workbench", -112.9, Z0 + .36, 0.); r.put("steelshelf", X0 + .24, -14.9, np.pi / 2)
    [G.box((-110.8 + x, WALK + .003, z), (w, .004, d), "#e8c440", skip="y") for x, z, w, d in ((-1.0, -14.4, .05, 3.2), (1.0, -14.4, .05, 3.2), (0, -12.82, 2.05, .05))]   # where your car will stand
    r.thing("papermap", X1 - .012, -11.30, -np.pi / 2, 1.34); r.put("board_0", X1 - .16, -9.98, -np.pi / 2 + .2, solid=False); r.put("cactus", -109.45, -10.35, .4)
    r.thing("pinboard", -115.32, Z1 - .012, np.pi, 1.62); r.thing("poster_0", -116.62, Z1 - .012, np.pi, 1.60); r.thing("poster_2", -114.04, Z1 - .012, np.pi, 1.60); r.thing("poster_1", -113.5, Z0 + .012, 0., 1.62); r.thing("poster_2", -112.7, Z0 + .012, 0., 1.62); r.thing("poster_0", -111.9, Z0 + .012, 0., 1.62)
    r.put("beanbag", -116.3, -7.25, 1.9); r.put("beanbag", -116.25, -10.35, 1.2, tint="#ffa8b8"); r.put("boombox", -113.1, -10.15, .5); r.put("skateboard", -112.5, -7.0, .7); r.put("pizza", -115.45, -9.02, .3, WALK + .31, solid=False)
    text(G, "Sticky Palms", (-114.6, 2.06, PZ + .072), (1, 0, 0), .44, "#ff6fb4", NEON, .03, dark("#ff6fb4", .3), font="script"); [r.lamp(-115.7 + 1.1 * i, 2.1, PZ + .30, "#ff8fc4", 2.4, .40) for i in range(3)]
    for x_, za, zb, n_ in ((X0 + .10, -12.1, -5.3, 15), (X1 - .10, -9.7, -3.5, 14)):   # coloured bulbs over the windows
        P_ = [np.array([x_, 2.62 - .16 * abs(np.sin(i / (n_ - 1) * np.pi * 3)), za + (zb - za) * i / (n_ - 1)]) for i in range(n_)]; [G.piece(f"bulb_{i % 4}", p_) for i, p_ in enumerate(P_)]; [G.box((a + b) / 2, (.010, .010, np.hypot(b[1] - a[1], b[2] - a[2])), "#3a3f58", 0.) for a, b in zip(P_, P_[1:])] if False else [G.face([a + [0, .006, 0], a - [0, .006, 0], b - [0, .006, 0], b + [0, .006, 0]][::1 if x_ > -112 else -1], "#3a3f58") for a, b in zip(P_, P_[1:])]
    r.thing("screen_help", -115.85, PZ + .086, 0., 1.28); r.thing("screen_move", -114.10, PZ + .086, 0., 1.25); r.thing("screen_fps", -112.78, PZ + .086, 0., 1.44); r.thing("screen_bed", X0 + .012, -4.32, np.pi / 2, 1.22)
    [G.box((-110.6 + a * .62, WALK + .012, -11.4 + b * .62), (.10 if a else 1.34, .024, .10 if b else 1.34), "#6d747c", skip="y", solid=True) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))]; text(G, "WAY OUT", (-110.6, WALK + .02, -10.52), (1, 0, 0), .16, "#3b424d", PAINT, .001, up=(0, 0, -1), font="tall")
def build_rooms(): hideout()
def bake_rooms(rays, quick=False, geos=None, lights=None, dens=7., width=1024, amb=(.40, .38, .37), ao_far=1.6):
    """Light inside: lamps with their shadows, plus the daylight that really falls in through windows and gratings."""
    faces, UV, P, N, IX, (w, h) = unwrap(geos or RM, dens, width); out = np.zeros((w * h, 4), np.uint8); sun = sunlight(rays, P, N, 4, .05); ao = calm(openness(rays, P, N, 24 if quick else 48, ao_far), IX, P, (w, h), 3); sky = calm(openness(rays, P, N, 32 if quick else 96, 60.), IX, P, (w, h), 5); lit = night(rays, P, N, lights if lights is not None else [l for L in RLIGHT.values() for l in L], .12); lit = np.stack([calm(lit[:, i].astype(np.float32), IX, P, (w, h), 1) for i in range(3)], 1); c = (lit + np.array(amb)) * (.35 + .65 * ao)[:, None]
    out[IX, :3] = (np.clip(np.sqrt(c / 4.), 0, 1) * 255).astype(np.uint8); out[IX, 3] = np.clip(np.clip(sky * 2.2, 0, 1) * 127 * (sun < .5) + (sun >= .5) * (140 + 115 * sun), 0, 255).astype(np.uint8); return faces, UV, out, (w, h)
