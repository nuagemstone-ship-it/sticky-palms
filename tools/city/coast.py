"""The edges of the island: your boathouse, the harbour, the docks, the beach and the pier."""
from layout import *
def west():
    """Quay in the west with the old boathouse: your hideout."""
    a = (-117.2, -16.4, -108.9, -3.2); g = G_(a); st = S(wall="#74d2cc", tex=BOARDS, base="#3fb0aa", btex=BOARDS, rtex=RIBS, accent="#1f7f7a", trim="#fff6e4", roof="#ff7650", frame="#fff6e4", shell=True, name="hideout"); h = 3.1; x0, z0, x1, z1 = a
    W = around(g, *a, 0, dict(E=[(GF, "S E . R"), (h - GF, ". b . b .")], N=[(GF, ". ."), (h - GF, ". b .")], W=[(GF, ". . V ."), (h - GF, ". . . .")], S=[(GF, ". D"), (h - GF, ". b .")]), st); shell_walls(g, [(W["E"], "S E . R"), (W["N"], ". ."), (W["W"], ". . V ."), (W["S"], ". D")], st); used(*a, h + 1.6); [w.block(0, w.W, GF, h, -.16, 0) for w in W.values()]
    gable(g, *a, h, 1.5, st["roof"], st["wall"], "z", .4, rt=RIBS, wt=BOARDS); sign(W["E"], "BOB'S BOATS", W["E"].W * .5, h - .52, .50, "#fff0d2", dark("#fff0d2", .4), plate="#1f7f7a"); text(g, "CLOSED", W["E"].P(W["E"].W * .5 + 3.6, h - .95, .0), W["E"].d, .22, "#e8484a", SIGN, .03, up=np.array([-.0, .985, .17])); pipes(W["S"], [.25], 0, h); pipes(W["N"], [.25], 0, h)
    ground("concrete", -117.5, -106, -108.2, 53); ground("wood", -117.5, -2.6, -108.6, 12.0)
    for z, hh in ((-22, 2), (-26.2, 1), (15.5, 1)): [(prop(f"container_{(int(-z) + i) % 4}", -115.0, 0 + 1.56 * i, z, np.pi / 2), at(-115, z).solid((-115.0, .78 + 1.56 * i, z), (1.5, 1.55, 3.8))) for i in range(hh)]
    a = (-116.6, 22.0, -110.2, 29.0); shed(G_(a), *a, "E", S(wall="#ffd84e", tex=BOARDS, base="#f2503c", btex=BOARDS, accent="#c42f2a", roof="#58b8e6"), "CRAB SHACK", "D S S", 2.6, along="z"); [prop("table", -109.4, .0, z) for z in (31.4, 33.8)]; [prop("chair", -109.4 + s * .5, .0, z, -s * np.pi / 2) for z in (31.4, 33.8) for s in (-1, 1)]; [prop("parasol_0", -109.4, 0, z) for z in (31.4, 33.8)]
    jetty(-117.5, -121.8, -9.6, 2.4); jetty(-117.5, -124.5, 6.0, 2.0); jetty(-117.5, -124.5, 36.0, 2.0)
    for x, z, k, r in ((-120.6, -6.4, 0, 0), (-121.4, 9.0, 1, 0.1), (-121.0, 3.0, 0, 3.0), (-121.4, 39, 0, .1), (-121.0, 33, 1, 3.1)): boat(k, x, z, r)
    [prop("crate", x, 0, z, r) for x, z, r in ((-109.6, -17.6, .3), (-110.4, -17.9, .9), (-116.3, 1.0, .1), (-116.4, 1.8, .5), (-116.0, 20, .2))]; prop("crate", -110.0, .57, -17.75, .6); prop("dumpster", -109.4, 0, -20.2, np.pi / 2)
def jetty(xa, xb, z, w):
    g = at((xa + xb) / 2, z); x0, x1 = min(xa, xb), max(xa, xb); n = max(2, round((x1 - x0) / .42)); [g.box((x0 + (i + .5) * (x1 - x0) / n, -.06, z), ((x1 - x0) / n * .93, .10, w), "#dba86c" if i % 3 else "#cc9658") for i in range(n)]; g.solid(((x0 + x1) / 2, -.06, z), (x1 - x0, .10, w)); [g.box((x, -2.2, z + s * (w / 2 - .12)), (.20, 4.6, .20), "#a8744a", solid=True, skip="y") for x in np.linspace(x0 + .3, x1 - .3, max(2, round((x1 - x0) / 3))) for s in (-1, 1)]
    e = xb + (.05 if xb < xa else -.05); g.piece("ladder", (e, -2.9, z), np.pi / 2 * (-1 if xb < xa else 1), (1, 1.52, 1)); g.solid((e + (-.12 if xb < xa else .12), -1.45, z), (.08, 2.9, .38)); WALKWAYS.append((x0, z - w / 2, x1, z + w / 2))
WALKWAYS = []
def boat(k, x, z, r): prop(f"boat_{k}", x, SEA + .12, z, r); g = at(x, z); g.solid((x, SEA + .28, z), (1.5 + .4 * k, .5 + .2 * k, 3.1 + 1.6 * k), r); (g.solid((x, SEA + .95, z), (1.2, .42, 1.6), r), g.solid((x + np.sin(r) * .55, SEA + 3.2, z + np.cos(r) * .55), (.09, 5.0, .09))) if k else None
def east():
    ground("tiles", 102.2, -97, 108.5, 47); [tree(104.6, z) for z in np.arange(-90, 46, 9.5)]; [prop("bench", 107.2, WALK, z, np.pi / 2) for z in np.arange(-85, 45, 14)]
    fence("railing", (108.3, -96), (108.3, 46), gap=None) if False else [fence("railing", (108.3, a), (108.3, b)) for a, b in ((-96, -61), (-57.6, -27.4), (-24.6, 5.6), (8.4, 32.6), (35.4, 46))]
    for i, z in enumerate((-59.3, -26, 7, 34)): jetty(108.4, 123.5, z, 2.2); [boat((i + j) % 2, 113.5 + 5.6 * j, z + 2.9 * s, np.pi * (s > 0) + .05 * j) for j in range(2) for s in (-1, 1) if (i * 3 + j + s) % 4]
    # kiosks on the promenade
    for z, nm, c in ((-42, "ICE ICE", "#ff9cc8"), (20, "COCO LOCO", "#ffd84e")): a = (104.6, z - 1.5, 107.4, z + 1.5); g = G_(a); st = S(wall=c, base=c, accent=C2, trim=WHITE); W, t = block(g, *a, "W", "S", ".", 0, st, 2.1, junk=0, par=.2, gside=".", gback="."); awning(W["F"], .1, 2.9, 1.98, 1); sign(W["F"], nm, 1.5, 2.12, .36, "#ffffff", plate=C2)
    lighthouse(104.8, -101.6)
def lighthouse(x, z):
    """The landmark in the north-east corner. You can climb all the way up."""
    g = at(x, z); n = 10; A = np.arange(n) * 2 * np.pi / n; H = 13.5; r = lambda y: 2.1 - .72 * y / H; d = 2 * np.pi / n; q = lambda a, rr, y: (x + np.cos(a) * rr, y, z + np.sin(a) * rr); used(x - 2, z - 2, x + 2, z + 2, H)
    for i in range(6):
        y0, y1 = H * i / 6, H * (i + 1) / 6; c = "#e8484a" if i % 2 else "#fbf7ef"; [[g.face([q(a + d, r(y0), y0), q(a, r(y0), y0), q(a, r(y1), y1), q(a + d, r(y1), y1)], c, far=f) for f in (0, 1)] for a in A]; g.solid((x, (y0 + y1) / 2, z), (r(y0) * 1.86, y1 - y0, r(y0) * 1.86), .31); g.solid((x, (y0 + y1) / 2, z), (r(y0) * 1.86, y1 - y0, r(y0) * 1.86), .31 + np.pi / 4)
        if i in (1, 3): g.box((x - r(y0 + 1) + .02, y0 + 1.1, z), (.1, .8, .5), "#5fa9c9", mat=LIT)
    for rr, y, h, c in ((2.35, H, .22, "#fbf7ef"), (1.5, H + 2.3, .2, "#e8484a")): [(g.face([q(a + d, rr, y), q(a, rr, y), q(a, rr, y + h), q(a + d, rr, y + h)], c), g.face([q(a + d, rr, y + h), q(a, rr, y + h), (x, y + h, z)], c), g.face([q(a, rr, y), q(a + d, rr, y), (x, y, z)], dark(c, .2))) for a in A]; g.solid((x, y + h / 2, z), (rr * 1.86, h, rr * 1.86), .31); g.solid((x, y + h / 2, z), (rr * 1.86, h, rr * 1.86), .31 + np.pi / 4)
    [g.face([q(a + d, 1.0, H + .2), q(a, 1.0, H + .2), q(a, 1.0, H + 2.3), q(a + d, 1.0, H + 2.3)], "#fff3b8", NEON, far=f) for a in A for f in (0, 1)]; g.solid((x, H + 1.2, z), (1.9, 2.1, 1.9)); [g.face([q(a + d, 1.5, H + 2.5), q(a, 1.5, H + 2.5), (x, H + 3.6, z)], "#e8484a", far=f) for a in A for f in (0, 1)]; g.solid((x, H + 2.9, z), (1.6, .8, 1.6))
    for a in A: p, p2 = q(a, 2.25, H + .22), q(a + d, 2.25, H + .22); g.box((p[0], H + .5, p[2]), (.05, .56, .05), WHITE, skip="yY"); m = [(p[i] + p2[i]) / 2 for i in range(3)]; g.box((m[0], H + .78, m[2]), (.05, .05, 2.25 * d + .04), WHITE, -a - d / 2, solid=True)
    [g.piece("ladder", (x + (r(1.9 * i + .9) + .02), 1.9 * i, z), np.pi / 2) for i in range(7)]; g.solid((x + 1.95, 6.7, z), (.10, 13.4, .38), 0, .053); SPOTS.append(dict(k="beacon", p=[x, H + 1.3, z])); g.box((x - 2.0, .8, z), (.12, 1.5, .8), "#2b3a67")
def north_quay():
    ground("concrete", -117.5, -106, 101, -97.2); r = np.random.default_rng(4)
    for x in np.arange(-88, 92, 5.4):
        if abs(x - 1) < 5 or r.random() < .16: continue
        for zz in (-103.6, -100.6):
            if r.random() < .24: continue
            for i in range(int(r.integers(1, 4))): xx = x + r.uniform(-.25, .25); prop(f"container_{int(r.integers(4))}", xx, 1.56 * i, zz, 0 if r.random() < .5 else np.pi); at(xx, zz).solid((xx, .78 + 1.56 * i, zz), (3.8, 1.55, 1.5))
    # the big crane
    g = at(1, -104); Y = "#ffb52e"
    for sx in (-3.4, 3.4):
        for z in (-105.2, -99.4): g.box((1 + sx, 4.6, z), (.42, 9.2, .42), Y, skip="y", solid=True); g.face([(1 + sx - .2, 0, z + .21), (1 + sx + .2, 0, z + .21), (1 + sx + .2, 9.2, z + .21), (1 + sx - .2, 9.2, z + .21)], Y, far=True)
        [g.box((1 + sx, y, -102.3), (.30, .30, 5.8), Y, solid=True) for y in (3.2, 9.2)]; g.piece("ladder", (1 + sx + .22 * np.sign(sx), 0, -99.4), np.pi / 2 * np.sign(sx), (1, 1, 1)); [g.piece("ladder", (1 + sx + .22 * np.sign(sx), 1.9 * i, -99.4), np.pi / 2 * np.sign(sx)) for i in range(1, 5)]
    [g.box((1, y, z), (7.2, .34, .34), Y, solid=True) for y, z in ((9.2, -105.2), (9.2, -99.4))]; [g.box((1 + sx, 9.7, -107.0), (.36, .5, 24.0), Y, solid=True) for sx in (-1.3, 1.3)]; [g.box((1, 9.6, z), (2.4, .12, .16), Y) for z in np.arange(-118.5, -95.5, 1.6)]; g.face([(-.4, 9.5, -95), (2.4, 9.5, -95), (2.4, 9.95, -95), (-.4, 9.95, -95)], Y, far=True); [g.face([(1 + s * 1.5, 9.45, -95 if s > 0 else -119), (1 + s * 1.5, 9.45, -119 if s > 0 else -95), (1 + s * 1.5, 9.95, -119 if s > 0 else -95), (1 + s * 1.5, 9.95, -95 if s > 0 else -119)], Y, far=True) for s in (-1, 1)]
    g.box((1, 8.75, -101.5), (1.5, 1.2, 1.6), "#e8f0f6", solid=True); g.box((1, 8.8, -100.68), (1.3, .7, .06), "#5fa9c9", mat=GLASS); prop("container_1", 1, 3.4, -112.0, 0); at(1, -112).solid((1, 4.18, -112), (3.8, 1.55, 1.5)); [rope((1 + a, 4.95, -112 + b), (1 + a * .3, 9.4, -112), 0) for a in (-1.6, 1.6) for b in (-.6, .6)]
    [prop("dumpster", x, 0, -98.2, 0) for x in (-60, 45)]; [prop("barrier", x, 0, -98.4) for x in (-6, -4.4, 6.5)]; [prop("cone", x, 0, -98.9) for x in (-3, 5.2, 8)]
def beach_y(x, z):   # height of the sand
    t = (z - 53) / 27; return -1.62 - 1.02 * np.clip(t, 0, 1) ** 1.15 - np.clip(z - 80, 0, 40) * .16 + (.10 * np.sin(x * .31 + z * .2) + .07 * np.sin(x * .83 - z * .37)) * np.clip((z - 53) / 5, 0, 1) * np.clip((84 - z) / 8, .2, 1)
def beach():
    ground("wood", -108.2, 47.2, 108.5, 53); r = np.random.default_rng(8); [tree(x, 48.3) for x in np.arange(-104, 108, 8.6) if abs(x - 44) > 5]
    stairs = [-92, -58, -24, 10, 66, 94]; ends = [-108] + [q for s in stairs for q in (s - 1.6, s + 1.6)]; ends = ends[:9] + [39.8, 48.2] + ends[9:] + [108]
    for a, b in zip(ends[::2], ends[1::2]): fence("railing", (a, 52.8), (b, 52.8))
    for s in stairs:
        g = at(s, 54); n = 8; hh = -beach_y(s, 56.2) + .0
        for i in range(n): y = -hh * (i + 1) / n; g.box((s, y + .5 * hh / n - .3, 53.15 + .36 * i), (3.0, hh / n + .6, .36), "#e6d8c0" if i % 2 else "#d8c8ae", skip="y", solid=True)
    for x in (-74, -14, 78): y = beach_y(x, 66); prop("lifeguard", x, y - .05, 66, 0); g = at(x, 66); g.solid((x, y + 1.47, 66), (1.9, .08, 1.9)); g.solid((x, y + 2.1, 65.75), (1.25, 1.2, 1.1)); g.solid((x, y + 2.72, 65.95), (1.6, .07, 1.7), 0, 0, .10); g.solid((x, y + .74, 68.06), (.60, .06, 2.7), 0, 0, .592); [g.solid((x + a, y + .75, 66 + b), (.10, 1.5, .10)) for a in (-.8, .8) for b in (-.75, .75)]
    y = beach_y(-46, 62); prop("net", -46, y, 62.5, np.pi / 2); at(-46, 62).solid((-46, y + 1.0, 62.5), (.05, .66, 4.4)); prop("ball_beach", -44.4, beach_y(-44.4, 61) + .17, 61)
    for i in range(34):   # little camps of towels, loungers and parasols
        x, z = r.uniform(-104, 104), r.uniform(58.5, 74)
        if any(np.hypot(x - a, z - b) < 4.4 for a, b in TAKEN) or abs(x - 44) < 7 or np.hypot(x + 46, z - 62.5) < 6 or any(abs(x - q) < 2.6 and abs(z - 66) < 4 for q in (-74, -14, 78)) or any(abs(x - q) < 2.4 and z < 60 for q in stairs): continue
        TAKEN.append((x, z)); f = lambda k, dx, dz, yaw, dy=0.: prop(k, x + dx, beach_y(x + dx, z + dz) + dy, z + dz, yaw); c = int(r.integers(3)); f(f"parasol_{c}", 0, 0, 0, -.12); (f("lounger", -.75, .2, np.pi), f("lounger", .75, .2, np.pi)) if r.random() < .5 else (f(f"towel_{int(r.integers(3))}", -.7, .3, r.uniform(-.3, .3)), f(f"towel_{int(r.integers(3))}", .65, .4, r.uniform(-.3, .3))); f("ball_beach", 1.4, 1.2, 0, .16) if r.random() < .3 else None
    [prop(f"board_{i % 3}", 16.5 + .8 * i, beach_y(16.5 + .8 * i, 57.3) - .12, 57.3, .1 * i) for i in range(5)]
    a = (19.5, 56.6, 25.6, 61.0); hut(a, "SURF'S UP", "#a5e3d0", "#ff7a5c", 2); a = (-94.5, 59.0, -86.5, 63.8); hut(a, "THE SAND BAR", "#ffd894", "#2f9a8f", 1); [prop("table", x, beach_y(x, z), z) for x, z in ((-84.5, 61), (-84.8, 64), (-88, 66))]; [prop(f"parasol_{i}", x, beach_y(x, z), z) for i, (x, z) in enumerate(((-84.5, 61), (-84.8, 64), (-88, 66)))]; [prop("chair", x + s * .5, beach_y(x, z), z, -s * np.pi / 2) for x, z in ((-84.5, 61), (-84.8, 64), (-88, 66)) for s in (-1, 1)]
    [tree(x, z, None, beach_y(x, z) - .1) for x, z in ((-99, 57), (-82, 56.5), (-66, 58), (-35, 57), (-4, 58), (30.5, 57.5), (57, 57), (72, 60), (88, 57), (102, 60))]; [prop("buoy", x, SEA + .05, 100 + 4 * np.sin(x * .1), 0) for x in np.arange(-110, 116, 12.5)]
TAKEN = [(-90, 62), (22, 59), (-86, 64)]
def hut(a, name, wall, acc, aw):   # a bar on low stilts with a palm leaf roof
    x0, z0, x1, z1 = a; g = G_(a); y = beach_y((x0 + x1) / 2, z1) + .35; g.box(((x0 + x1) / 2, y - .1, (z0 + z1) / 2), (x1 - x0 + 1.2, .2, z1 - z0 + 1.6), "#b98450", solid=True); [g.box((x, y - .6, z), (.16, 1., .16), "#a8744a", skip="yY") for x in (x0, x1) for z in (z0, z1)]; used(x0, z0, x1, z1, 0); 
    g.box(((x0 + x1) / 2, y + .32, z1 - .3), (x1 - x0, .64, .5), wall, skip="y", solid=True, top="#d8a868"); g.box(((x0 + x1) / 2, y + .85, z0 + .1), (x1 - x0, 1.7, .16), wall, skip="y", solid=True); [g.box((x, y + .85, z0 + .9), (.16, 1.7, 1.7), wall, skip="y", solid=True) for x in (x0 + .08, x1 - .08)]; [g.box((x, y + .85, z1 - .1), (.13, 1.7, .13), "#8b5c36", skip="yY", solid=True) for x in (x0 + .1, (x0 + x1) / 2, x1 - .1)]; [g.box((x, y + 1.0 + .3 * k, z0 + .3), (.9, .05, .22), "#8b5c36") for x in np.linspace(x0 + .9, x1 - .9, 3) for k in range(2)]; [g.box((x + d, y + 1.12 + .3 * k, z0 + .32), (.07, .2, .07), c) for x in np.linspace(x0 + .9, x1 - .9, 3) for k in range(2) for d, c in ((-.3, "#e8484a"), (-.1, "#43b05c"), (.1, "#ffc540"), (.3, "#66c3ea"))]
    gable(g, x0, z0, x1, z1, y + 1.7, .8, "#d8b060", wall, "x", .5); w = Wall(g, (x0, z1 + .42), (x1, z1 + .42), y + 1.35, y + 2.0); sign(w, name, w.W / 2, .12, .42, "#ffffff", plate=acc); SPOTS.append(dict(k="bar", p=[(x0 + x1) / 2, round(float(y), 2), z1 + .7]))
def pier():
    x0, x1 = 40.2, 47.8; g0 = 53.; end = 98.; planks = lambda xa, xb, za, zb: [at((xa + xb) / 2, z).box(((xa + xb) / 2, .0, z), (xb - xa, .14, .47), "#c08f58" if i % 3 else "#ab7a46", skip="y" if i % 4 else "") for i, z in enumerate(np.arange(za + .25, zb, .5))]
    planks(x0, x1, g0, end); planks(33.0, 57.0, end, 109.5); [at(44, z + 7).solid((44, 0, z + 7.5), (x1 - x0, .14, 15)) for z in np.arange(g0, end - 1, 15)]; at(45, 104).solid((45, 0, (end + 109.5) / 2), (24, .14, 109.5 - end)); WALKWAYS.append((x0, g0, x1, end)); WALKWAYS.append((33, end, 57, 109.5))
    for z in np.arange(g0 + 3, end, 6): [(at(x, z).box((x, -3.2, z), (.34, 6.3, .34), "#a8744a", skip="yY", solid=True)) for x in (x0 + .5, x1 - .5)]; at(44, z).box((44, -.25, z), (x1 - x0, .26, .26), "#a8744a")
    [at(x, z).box((x, -3.6, z), (.40, 7.1, .40), "#a8744a", skip="yY", solid=True) for x in np.linspace(33.6, 56.4, 5) for z in (98.6, 104, 109)]
    for s, x in ((-1, x0 + .1), (1, x1 - .1)): fence("railing", (x, 53.4), (x, end - .2), .07); [prop("lamp", x, .07, z, s * -np.pi / 2) for z in np.arange(58, end, 9)]; [prop("bench", x - s * .55, .07, z, -s * np.pi / 2) for z in np.arange(62.5, end, 9)]
    fence("railing", (33.1, end + .1), (33.1, 109.4), .07); fence("railing", (33.1, 109.4), (56.9, 109.4), .07); fence("railing", (56.9, 109.4), (56.9, end + .1), .07); fence("railing", (33.1, end + .1), (x0, end + .1), .07); fence("railing", (x1, end + .1), (56.9, end + .1), .07)
    g = at(44, 55); [g.box((x, 1.7, 54), (.3, 3.4, .3), C1, skip="y", solid=True) for x in (x0 + .2, x1 - .2)]; g.box((44, 3.6, 54), (8.2, 1.1, .3), C2, solid=True); [(text(g, "PIXEL PIER", (44, 3.32, 54 + s * .16), (s, 0, 0), .66, "#fff3b0", NEON, .05), ribbon(g, [(-3.9, -.45), (3.9, -.45), (3.9, .45), (-3.9, .45)], (s, 0, 0), (44, 3.6, 54 + s * .15), .06, "#ff5fa8", closed=True)) for s in (-1, 1)]; g.face([(40, 3.1, 53.8), (48, 3.1, 53.8), (48, 4.1, 53.8), (40, 4.1, 53.8)][::-1], "#fff3b0", NEON, far=True)
    a = (34.2, 99.4, 39.8, 104.4); st = S(wall="#b06cf2", tex=BOARDS, base="#5c36b0", btex=BOARDS, accent="#ffc02e", frame="#38e4ff", trim="#ffc02e", lit=.9); W, t = block(G_(a), *a, "S", "S E", "o o", 1, st, junk=1); sign(W["F"], "ARCADE", W["F"].W / 2, GF - .40, .42, "#ffe05a", plate="#ff3f8c"); [prop(f"vending_{i}", 40.6 + .7 * i, .07, 100.1, 0) for i in range(2)]
    wheel(50.4, 8.4, 103.6, 7.0)
def wheel(x, y, z, r):
    """The big wheel at the end of the pier. Climb it!"""
    g = at(x, z); n = 20; A = np.arange(n) * 2 * np.pi / n; P = lambda a, rr, w: np.array([x + np.cos(a) * rr, y + np.sin(a) * rr, z + w])
    for w in (-.55, .55):
        for a, b in zip(A, np.roll(A, -1)):
            for rr, c in ((r, C1), (r * .82, WHITE)): p, q = P(a, rr, w), P(b, rr, w); L = np.linalg.norm(q - p); m = (p + q) / 2; ang = np.arctan2(q[1] - p[1], q[0] - p[0]); beam(g, m, L * 1.02, .13, ang, c)
            p = P(a, r + .09, w); g.box(p, (.16, .16, .16), "#ffe28a", mat=NEON)
        for a in A[::2]: p, q = P(a, .3, w), P(a, r, w); beam(g, (p + q) / 2, r - .3, .09, a, WHITE)
        [beam(g, (np.array([x + s * 3.2, 0, z + w * 1.9]) + np.array([x, y, z + w])) / 2, np.hypot(3.2, y), .26, np.arctan2(y, -s * 3.2), C2) for s in (-1, 1)]
    for i, a in enumerate(A[::2]):
        [g.box(P(a, rr, 0), (.09, .09, 1.1), WHITE, solid=False) for rr in (r, r * .82)]; p = P(a, r, 0) - [0, .75, 0]; c = [C1, C4, C2, C5, "#66c3ea"][i % 5]; g.box(p + [0, -.18, 0], (1.05, .40, .86), c, solid=True); g.box(p + [0, .62, 0], (1.15, .10, .96), c, solid=True); [g.box(p + [dx, .22, 0], (.05, .75, .05), WHITE) for dx in (-.48, .48)]; g.box(p + [0, .72, 0], (.06, .2, .9), WHITE)
        g.face([p + np.array(q) for q in ((-.5, -.4, .45), (.5, -.4, .45), (.5, .6, .45), (-.5, .6, .45))], c, far=True); g.face([p + np.array(q) for q in ((.5, -.4, -.45), (-.5, -.4, -.45), (-.5, .6, -.45), (.5, .6, -.45))], c, far=True)
    g.box((x, y, z), (.7, .7, 1.7), C4, solid=True); [[g.face([P(a, r + .1, w), P(b, r + .1, w), P(b, r * .8, w), P(a, r * .8, w)][:: (1 if w > 0 else -1)], "#ffb0a0", NEON if i % 2 else PAINT, far=True) for i, (a, b) in enumerate(zip(A, np.roll(A, -1)))] for w in (-.6, .6)]; SPOTS.append(dict(k="wheel", p=[x, .07, z + 2]))
def beam(g, c, L, t, ang, col): ca, sa = np.cos(ang), np.sin(ang); c = np.array(c); X, Y_, Z = np.array([ca, sa, 0]) * L / 2, np.array([-sa, ca, 0]) * t / 2, np.array([0, 0, t / 2]); [g.face([c + a - b + d, c + a + b + d, c - a + b + d, c - a - b + d] if s > 0 else [c - a - b - d, c - a + b - d, c + a + b - d, c + a - b - d], col) for a, b, d, s in ((X, -Y_, Z, 1),)] if False else None; F = g.face; F([c - X - Y_ + Z, c + X - Y_ + Z, c + X + Y_ + Z, c - X + Y_ + Z], col); F([c + X - Y_ - Z, c - X - Y_ - Z, c - X + Y_ - Z, c + X + Y_ - Z], col); F([c - X + Y_ + Z, c + X + Y_ + Z, c + X + Y_ - Z, c - X + Y_ - Z], col); F([c - X - Y_ - Z, c + X - Y_ - Z, c + X - Y_ + Z, c - X - Y_ + Z], col); g.solid(c, (L, t, t), 0, ang)
