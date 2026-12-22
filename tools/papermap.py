"""Draws the paper map of the city, the posters and the pin board for the hideout: python tools/papermap.py   (after tools/citygen.py)
The map comes from the city's own plan, so it is always right.   -> tools/raw/screens/papermap.rgb, wallart.rgb"""
import sys, os, json, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "city"))
import numpy as np, cairocffi as cairo
import importlib.util
sp = importlib.util.spec_from_file_location("scr", os.path.join(os.path.dirname(os.path.abspath(__file__)), "screens.py")); scr = importlib.util.module_from_spec(sp); sys.argv = ["x", "none"]; sp.loader.exec_module(scr); Art, hx = scr.Art, scr.hx
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); J = json.load(open(ROOT + "/tools/raw/city/city.json")); r = np.random.default_rng(3)
AX, SZ, L = J["ax"], J["sz"], J["land"]; SEA = J["sea"]
def beach_y(x, z): t = (z - 53) / 27; return -1.62 - 1.02 * np.clip(t, 0, 1) ** 1.15 - np.clip(z - 80, 0, 40) * .16 + (.10 * np.sin(x * .31 + z * .2) + .07 * np.sin(x * .83 - z * .37)) * np.clip((z - 53) / 5, 0, 1) * np.clip((84 - z) / 8, .2, 1)
INK, RED, BLUE = "#5a4636", "#e0362f", "#2f6fd8"; FAT, HAND = "Titan One", "Sedgwick Ave Display"
def papermap():
    W, H = 2048, 1600; A = Art(W, H, "#f8efd6"); c = A.c; K = 7.1; X = lambda x: W / 2 + (x + 1.5) * K; Y = lambda z: H / 2 + (z + 9.0) * K; P = lambda p: (X(p[0]), Y(p[1]))
    def shake(pts, k=1.6): return [(x + r.normal(0, k), y + r.normal(0, k)) for x, y in pts]
    def shape(pts, col, line=INK, w=3.): c.new_path(); c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]; c.close_path(); (A.col(col), c.fill_preserve()) if col else None; (A.col(line), c.set_line_width(w), c.set_line_join(cairo.LINE_JOIN_ROUND), c.stroke()) if line else c.new_path()
    def rect(a, b, d, e, col, line=INK, w=3., k=1.2): shape(shake([(X(a), Y(b)), (X(d), Y(b)), (X(d), Y(e)), (X(a), Y(e))], k), col, line, w)
    def words(t, x, y, size, col=INK, font=HAND, align=.5, rot=0.): c.save(); c.translate(x, y); c.rotate(rot); A.text(t, 0, 0, size, col, font, align); c.restore()
    A.box(34, 34, W - 68, H - 68, 26, "#aee3e0"); A.box(34, 34, W - 68, H - 68, 26, INK, 1, 6)
    for _ in range(150):   # little waves on the sea
        x, y = r.uniform(70, W - 90), r.uniform(70, H - 70)
        if X(L[0]) - 40 < x < X(L[2]) + 20 and Y(L[1]) - 20 < y < Y(86): continue
        c.set_line_width(3.2); A.col("#74c4c8"); c.new_path(); c.arc(x, y, 9, math.pi, 0); c.stroke(); c.arc(x + 18, y, 9, math.pi, 0); c.stroke()
    edge = [(x, 53 + next((i * .25 for i in range(160) if beach_y(np.array(x), np.array(53 + i * .25)) < SEA), 40.)) for x in np.arange(L[0], L[2] + .1, 2.)]
    shape([P((L[0], 52))] + [P(p) for p in edge] + [P((L[2], 52))], "#fbe3a0", "#d8b468", 4.); [A.dot(X(r.uniform(L[0] + 2, L[2] - 2)), Y(r.uniform(56, 72)), 2.4, "#dcb666") for _ in range(260)]
    rect(L[0], L[1], L[2], L[3], "#fffaf0", INK, 5.)
    for i in range(4):   # blocks
        for j in range(4 - 1): rect(AX[i] + 3.4, SZ[j] + 3.4, AX[i + 1] - 3.4, SZ[j + 1] - 3.4, ("#f4e6c8", "#f7ead0")[(i + j) % 2], "#cdb893", 2.4)
    for q in J["grass"]: rect(*q, "#bfe39a", "#8fbf6a", 2.4)
    for q in J["pools"]: a = q["r"]; rect(*a, "#7fdcea", "#4aa9bd", 2.4)
    for a in AX: [A.line([(X(a), Y(z)), (X(a), Y(z + 2.6))], 3.4, "#e2cfa6") for z in np.arange(L[1] + 6, 50, 5.4)]
    for s in SZ: [A.line([(X(x), Y(s)), (X(x + 2.6), Y(s))], 3.4, "#e2cfa6") for x in np.arange(L[0] + 6, L[2] - 6, 5.4)]
    COLS = ["#ffb59e", "#ffd894", "#a5e3d0", "#9fd3f2", "#ffb6cc", "#cdb8ee", "#ffe2b0"]
    for i, (a, b, d, e, h) in enumerate(q for q in J["nav"] if q[1] < 90): rect(a + .7, b + .9, d + .7, e + .9, "#d9c7a2", None); rect(a, b, d, e, COLS[(i * 5 + int(h)) % 7], INK, 3.2)
    for p in J["palms"]:
        x, y = X(p["p"][0]), Y(p["p"][2]); [A.line([(x, y), (x + math.cos(q) * 9, y + math.sin(q) * 9)], 3.2, "#4fa24a") for q in np.arange(6) * math.pi / 3]
    [(A.dot(X(x), Y(z), 13, "#79c25c"), c.new_path(), c.arc(X(x), Y(z), 13, 0, 7), A.col("#4a8f40"), c.set_line_width(2.6), c.stroke()) for x, z in ((-46, -74), (-37, -75), (-24, -66), (-14, -68), (-24, -78), (-36, -64), (-27, -84), (-12, -60), (-46, -66), (-33, -58))]
    rect(41.6, 53, 46.4, 96, "#dcae72", INK, 3.2); rect(36, 84, 56, 104 if False else 98, "#dcae72", INK, 3.2)   # the pier with its wheel
    c.new_path(); c.arc(X(46), Y(91), 40, 0, 7); A.col(RED); c.set_line_width(6); c.stroke(); [A.line([(X(46), Y(91)), (X(46) + math.cos(q) * 40, Y(91) + math.sin(q) * 40)], 3, RED) for q in np.arange(8) * math.pi / 4]
    c.new_path(); c.arc(X(104.8), Y(-101.6), 15, 0, 7); A.col("#ffffff"); c.fill_preserve(); A.col(RED); c.set_line_width(5); c.stroke()
    for a, n in zip(AX, ("Harbor Road", "Mango Avenue", "Pelican Avenue", "Guava Avenue", "Marina Way")): words(n, X(a) + 7, Y(-71 if a in (-54., -4.) else -40), 24, "#a08a68", "Inter700", .5, -math.pi / 2)
    for s, n in zip(SZ, ("Dock Street", "Papaya Street", "Coral Street", "Flamingo Drive")): words(n, X(-79 if s != 42. else -30), Y(s) + 8, 24, "#a08a68", "Inter700")
    for x, z, n, k in ((-92, 10, "GAS", 26), (-67, 6.6, "TYRES", 22), (-82, 22.6, "MAMBO MOTEL", 24), (-29.6, 4.8, "PIZZA", 22), (-17, 5, "BARBER", 22), (21, 5.4, "CAFE", 20), (33.2, 5.2, "MOVIES", 22), (55.4, 4.8, "BURGER", 22), (77.4, 4.6, "PAWN", 20), (84.7, 29, "BOWLING", 26), (-92, -16.6, "BAIT", 22), (-80.6, -16.6, "CLINIC", 22), (-66, -16.6, "DONUTS", 24), (-42.8, -17, "NOODLES", 21), (-31, -71, "PARK", 34), (59.4, -69.5, "PARKING", 30), (62, 28.4, "GRAND GUAVA", 28), (57, -19, "TOWER", 24)): words(n, X(x), Y(z) + k * .36, k, "#4a3a2c", FAT)
    def circle(x, z, rx, rz, col=RED, w=8): c.save(); c.translate(X(x), Y(z)); c.rotate(-.06); c.scale(rx * K, rz * K); c.new_path(); c.arc(0, 0, 1, .25, 2 * math.pi + .05); c.arc(.02, .03, 1.03, 0, 1.0); c.restore(); A.col(col); c.set_line_width(w); c.set_line_cap(cairo.LINE_CAP_ROUND); c.stroke()
    def arrow(pts, col=RED, w=8): A.line(pts, w, col); (x0, y0), (x1, y1) = pts[-2:]; q = math.atan2(y1 - y0, x1 - x0); [A.line([(x1, y1), (x1 - math.cos(q + s) * 26, y1 - math.sin(q + s) * 26)], w, col) for s in (.55, -.55)]
    words("COCONUT", X(-15.3), Y(-18.3), 22, "#4a3a2c", FAT); words("STORE", X(-15.3), Y(-14.6), 22, "#4a3a2c", FAT); circle(-15.3, -17, 8.6, 7.6); words("easy!", X(-15), Y(-26.2), 46, RED)
    words("GUNS", X(-42.8), Y(5.6), 26, "#4a3a2c", FAT); circle(-42.8, 5, 8.4, 7.2); words("bring money", X(-43), Y(16.4), 38, RED)
    words("JEWELS", X(7.7), Y(5.8), 26, "#4a3a2c", FAT); circle(7.7, 5.2, 9, 8); words("SHINY!", X(7.4), Y(17.6), 48, RED)
    words("DRIP DRY", X(-29), Y(-16.4), 21, "#4a3a2c", FAT); None
    words("BANK", X(10.7), Y(-19.8), 40, "#4a3a2c", FAT); circle(10.7, -21.2, 12, 10.6, w=11); words("THE BIG ONE", X(12), Y(-34.6), 56, RED)
    words("POLICE", X(10.8), Y(-63), 38, "#23407e", FAT); [A.line([(X(10.8 - 9 * s), Y(-64 - 7.6)), (X(10.8 + 9 * s), Y(-64 + 7.6))], 9, RED, .85) for s in (1, -1)]; words("nope", X(26), Y(-52.6), 48, RED)
    x, y = X(-113.2), Y(-9.8); st = [(x + math.sin(k * math.pi / 5) * (40 if k % 2 == 0 else 17), y - math.cos(k * math.pi / 5) * (40 if k % 2 == 0 else 17)) for k in range(10)]; shape(st, "#ffd24a", INK, 5.); words("HOME", x - 4, y + 84, 46, RED)
    c.save(); c.set_dash([16, 15])   # the real tunnels under the streets, and every hole you can climb out of
    for a, b in (((-117.5, -6), (108.5, -6)), ((-4, -71), (-4, 53)), ((-54, -50), (-54, 16)), ((-54, -50), (44, -50)), ((44, -50), (44, 16)), ((-54, 16), (44, 16)), ((-30, -28), (-30, -6)), ((57, -28.6), (57, -6)), ((-90.5, -26.5), (-90.5, -6)), ((-8.4, -71), (12, -71)), ((12, -76.5), (12, -71)), ((80.5, 15.6), (80.5, -6)), ((-110.6, -11.4), (-110.6, -6))): A.line([P(a), P(b)], 5, BLUE, .62)
    c.restore(); [(A.dot(X(x), Y(z), 11, "#ffffff"), c.new_path(), c.arc(X(x), Y(z), 11, 0, 7), A.col(BLUE), c.set_line_width(5), c.stroke()) for x, z in ((-30, -28), (-29, 16), (24.5, 16), (57, -28.6), (-90.5, -26.5), (-8.4, -71), (12, -76.5), (80.5, 15.6))]; words("tunnels (stinks)", X(66), Y(-8.6), 34, BLUE)
    arrow([(X(60), Y(66)), (X(52), Y(62)), (X(46), Y(56))], BLUE, 6); words("fries here", X(70), Y(68.5), 42, BLUE)
    A.c.save(); A.c.translate(430, H - 78); A.c.rotate(-.03); A.line([(-300, -34), (300, -34)], 96, "#fffaf0", .0); A.text("Sticky Palms", 0, 0, 96, "#ff4f6e", "Pacifico", .5); A.c.restore(); A.text("free tourist map", 930, H - 66, 46, "#2f8f9c", HAND, .5)
    cx, cy = W - 170, H - 190; [shape([(cx + math.sin(q) * R_, cy - math.cos(q) * R_), (cx + math.sin(q + .35) * 24, cy - math.cos(q + .35) * 24), (cx, cy), (cx + math.sin(q - .35) * 24, cy - math.cos(q - .35) * 24)], k, INK, 3.) for q, R_, k in ((0, 92, RED), (math.pi / 2, 66, "#ffffff"), (math.pi, 66, "#ffffff"), (-math.pi / 2, 66, "#ffffff"))]; A.text("N", cx, cy - 104, 44, INK, FAT, .5)
    a = np.array(A.rgba()[..., :3], float); u = np.arange(W) / W; v = np.arange(H) / H; f = np.ones((H, W))   # folded twice each way
    for k in (.25, .5, .75): f *= 1 - .10 * np.exp(-np.abs(u - k) / .004)[None] ; f *= 1 + .035 * np.sign(u - k)[None] * np.exp(-np.abs(u - k) / .05)[None]
    for k in (1 / 3, 2 / 3): f *= 1 - .10 * np.exp(-np.abs(v - k) / .005)[:, None]; f *= 1 + .03 * np.sign(k - v)[:, None] * np.exp(-np.abs(v - k) / .06)[:, None]
    a = np.clip(a * f[..., None], 0, 255).astype(np.uint8); a.tofile(scr.RAW + "/papermap.rgb"); from PIL import Image; Image.fromarray(a).save("/tmp/papermap.jpg", quality=90)
def wallart():
    """Three posters (640 x 960 each) and the pin board (1920 x 800) on one sheet of 2048 x 1792."""
    A = Art(2048, 1792, "#202634"); c = A.c
    def clip(x, y, w, h): c.save(); c.rectangle(x, y, w, h); c.clip(); c.translate(x, y)
    def grad(w, h, *st): g = cairo.LinearGradient(0, 0, 0, h); [g.add_color_stop_rgba(t, *hx(k), 1) for t, k in st]; c.set_source(g); c.rectangle(0, 0, w, h); c.fill()
    def palm(x, y, s, col, lean=.2):
        c.save(); c.translate(x, y); c.scale(s, s); A.col(col); c.new_path(); c.move_to(-9, 0); c.curve_to(-6, -90, lean * 60, -170, lean * 170, -250); c.line_to(lean * 170 + 9, -250); c.curve_to(lean * 60 + 16, -170, 12, -90, 11, 0); c.close_path(); c.fill()
        for q in (-2.9, -2.45, -1.9, -1.25, -.7, -.25, .15, -3.3): c.save(); c.translate(lean * 170 + 3, -250); c.rotate(q); c.new_path(); c.move_to(0, 0); c.curve_to(40, -34, 92, -30, 128, 26); c.curve_to(90, 8, 44, 12, 0, 8); c.close_path(); c.fill(); c.restore()
        c.restore()
    # 1: the beach
    clip(0, 0, 640, 960); grad(640, 960, (0, "#3a2a78"), (.35, "#e0488c"), (.62, "#ff9a4a"), (.7, "#ffd06a"))
    c.new_path(); c.arc(320, 560, 190, 0, 7); g = cairo.LinearGradient(0, 370, 0, 750); g.add_color_stop_rgba(0, *hx("#fff0a0"), 1); g.add_color_stop_rgba(1, *hx("#ff6a5c"), 1); c.set_source(g); c.fill(); [(A.col("#f08a55"), c.rectangle(100, 600 + i * 34, 440, 6 + i * 3), c.fill()) for i in range(4)]; A.col("#1c2a5c"); c.rectangle(0, 730, 640, 230); c.fill(); [A.line([(x, y), (x + w, y)], 5, "#ff9a6a", .8) for x, y, w in ((210, 760, 220), (250, 790, 150), (160, 820, 120), (330, 822, 130), (280, 856, 90))]; palm(120, 960, 1.9, "#181640", .35); palm(560, 960, 1.5, "#181640", -.3)
    A.text("Sticky Palms", 320, 170, 98, "#fff3d0", "Pacifico", .5); A.text("STAY A WHILE. YOU'LL HAVE TO.", 320, 236, 28, "#ffe0b0", "Inter700", .5); c.restore()
    # 2: the film
    clip(660, 0, 640, 960); grad(640, 960, (0, "#0d2f55"), (.6, "#1c7fae"), (1, "#0c2440")); c.save(); c.translate(320, 470)
    A.col("#ffffff"); c.new_path(); c.arc(0, 20, 210, math.pi, 0); c.curve_to(214, 190, 160, 300, 190, 520); c.line_to(-190, 520); c.curve_to(-160, 300, -214, 190, -210, 20); c.close_path(); c.fill(); [(A.dot(s * 88, -20, 58, "#ffffff"), c.new_path(), c.arc(s * 88, -20, 58, 0, 7), A.col("#10203c"), c.set_line_width(7), c.stroke(), A.dot(s * 80, -10, 30, "#10203c"), A.dot(s * 80 - 9, -20, 10, "#ffffff"), A.line([(s * 34, -96), (s * 148, -72 - 34)], 20, "#10203c")) for s in (-1, 1)]
    c.new_path(); c.move_to(-74, 60); c.curve_to(-40, 20, 40, 20, 74, 60); c.curve_to(60, 130, 20, 176, 0, 196); c.curve_to(-20, 176, -60, 130, -74, 60); c.close_path(); A.col("#ffb02e"); c.fill(); [A.box(x - 9, 120 + y, 18, 96, 5, "#ffd86a") for x, y in ((-46, 8), (-16, 36), (18, 34), (48, 6))]; c.restore()
    A.text("GULLS 2", 320, 170, 132, "#ffd24a", "Titan One", .5); A.text("THIS TIME THEY WANT THE WHOLE LUNCH", 320, 226, 26, "#ffffff", "Inter700", .5); c.restore()
    # 3: the band
    clip(1320, 0, 640, 960); grad(640, 960, (0, "#ffcf4a"), (1, "#ff8a5c")); [(A.col("#ffdd72" if i % 2 else "#ff9f4e"), c.new_path(), c.move_to(320, 560), c.arc(320, 560, 900, i * math.pi / 12, (i + 1) * math.pi / 12), c.close_path(), c.fill()) for i in range(24)]
    for x, k, s in ((170, "#8f5a34", .86), (470, "#8f5a34", .86), (320, "#a0653c", 1.12)): c.save(); c.translate(x, 600 if s > 1 else 640); c.scale(s, s); A.dot(0, 0, 122, k); A.box(-92, -44, 80, 48, 16, "#181c2c"); A.box(12, -44, 80, 48, 16, "#181c2c"); A.line([(-14, -28), (14, -28)], 10, "#181c2c"); c.new_path(); c.arc(0, 26, 54, .35, math.pi - .35); A.col("#fff6e8"); c.set_line_width(15); c.set_line_cap(cairo.LINE_CAP_ROUND); c.stroke(); [A.line([(q * 26, -116), (q * 44, -160)], 10, "#5a3820") for q in (-1, 0, 1)]; c.restore()
    A.text("THE", 320, 130, 60, "#b3265e", "Titan One", .5); A.text("COCONUTS", 320, 240, 108, "#b3265e", "Titan One", .5); A.text("Live at Neon Lanes", 320, 850, 50, "#5a1f3c", "Pacifico", .5); A.text("BRING YOUR OWN SPOON", 320, 906, 28, "#5a1f3c", "Inter700", .5); c.restore()
    # the pin board
    clip(0, 980, 1920, 800); A.col("#d9a066"); c.rectangle(0, 0, 1920, 800); c.fill(); [A.dot(r.uniform(0, 1920), r.uniform(0, 800), r.uniform(3, 7), ("#c78d55", "#e6b47c")[i % 2], .8) for i in range(500)]; at = []
    def photo(x, y, rot, word, bg, fn, note=None):
        c.save(); c.translate(x, y); c.rotate(rot); A.box(-124, -120, 248, 286, 6, "#b08050", .55) ; A.box(-130, -128, 248 + 12, 290, 6, "#ffffff"); A.box(-112, -110, 224, 200, 4, bg); c.save(); c.rectangle(-112, -110, 224, 200); c.clip(); fn(); c.restore(); A.text(word, 0, 140, 38, "#3a3346", HAND, .5); A.dot(0, -124, 13, RED); A.dot(-4, -128, 4, "#ffffff"); c.restore(); at.append((x + math.sin(rot) * 124, y - math.cos(rot) * 124))
    def store(): A.box(-86, -30, 172, 100, 6, "#ffd84e"); A.box(-94, -58, 188, 34, 10, "#22ab54"); [A.box(-86 + i * 24.6, -26, 12.3, 26, 0, "#ffffff") for i in range(7)]; A.box(-20, 10, 40, 60, 3, "#6fc0dc"); A.box(-74, 10, 42, 34, 3, "#6fc0dc"); A.box(32, 10, 42, 34, 3, "#6fc0dc")
    def gem(): A.c.new_path(); [c.line_to(*p) for p in ((-70, -26), (-38, -62), (38, -62), (70, -26), (0, 62))]; c.close_path(); A.col("#7fe8ff"); c.fill(); A.line([(-70, -26), (70, -26)], 5, "#ffffff"); A.line([(-30, -26), (0, 60), (30, -26), (0, -60), (-30, -26)], 5, "#ffffff")
    def bank(): c.new_path(); [c.line_to(*p) for p in ((-92, -20), (0, -74), (92, -20))]; c.close_path(); A.col("#fff0d0"); c.fill(); [A.box(-78 + i * 44, -12, 24, 74, 3, "#fff0d0") for i in range(4)]; A.box(-92, 62, 184, 16, 3, "#fff0d0"); A.text("$", 0, -28, 40, "#c08a20", FAT, .5)
    def cam(): A.box(-66, -36, 112, 52, 14, "#dfe6ee"); A.box(40, -26, 26, 32, 6, "#2a3342"); A.dot(-46, -10, 9, RED); A.line([(-20, 16), (-20, 60), (30, 60)], 12, "#aab4c2")
    def cop(): A.dot(0, 10, 58, "#ffcfa0"); A.box(-64, -52, 128, 34, 14, "#2347a8"); A.box(-74, -24, 148, 14, 7, "#16307a"); A.dot(0, -36, 11, "#ffd24a"); [A.dot(s * 22, 6, 9, "#20263a") for s in (-1, 1)]; A.line([(-26, 42), (0, 32), (26, 42)], 9, "#5a3a28")
    photo(230, 300, -.07, "monday", "#8fdcff", store); photo(590, 250, .05, "wednesday", "#5a3f9a", gem); photo(1330, 330, -.04, "THE BIG ONE", "#6fc0a0", bank); photo(960, 420, .06, "watches you", "#ffb59e", cam); photo(1690, 270, .08, "likes donuts", "#ffd894", cop)
    for x, y, rot, k, L_ in ((230, 640, .04, "#fff27a", ("cameras see faces", "mask = smart")), (590, 610, -.05, "#ff9fc4", ("gloves ON", "music OFF")), (1330, 670, .05, "#9ff0c0", ("cans of spray: 6", "duffel: 2")), (1680, 640, -.06, "#8fd8ff", ("run first", "wave later"))): c.save(); c.translate(x, y); c.rotate(rot); A.box(-134, -72, 268, 160, 4, "#b08050", .5); A.box(-140, -80, 268, 160, 4, k); [A.text(t, -6, -14 + i * 54, 32, "#3a3346", HAND, .5) for i, t in enumerate(L_)]; A.dot(-6, -74, 12, BLUE); c.restore()
    for a, b in ((0, 3), (1, 3), (3, 2), (2, 4)): m = ((at[a][0] + at[b][0]) / 2, (at[a][1] + at[b][1]) / 2 + 26); c.new_path(); c.move_to(*at[a]); c.curve_to(*m, *m, *at[b]); A.col("#d8262f"); c.set_line_width(6); c.stroke()
    [(A.dot(x, y, 13, RED), A.dot(x - 4, y - 4, 4, "#ffffff")) for x, y in at]; A.c.restore(); a = A.rgba()[..., :3]; a.tofile(scr.RAW + "/wallart.rgb"); from PIL import Image; Image.fromarray(a).save("/tmp/wallart.jpg", quality=88)
if __name__ == "__main__": papermap(); wallart(); print("paper map and posters drawn")
