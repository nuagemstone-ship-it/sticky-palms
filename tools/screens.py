"""Draws what is on the screens in the hideout and the graffiti in the storm drains: python tools/screens.py   (needs cairocffi, numpy and the fonts in ~/.fonts)
Everything here is our own design. Font: Inter; graffiti: Sedgwick Ave Display and Rubik Bubbles (all SIL Open Font License)."""
import cairocffi as cairo, numpy as np, math, os
RAW = os.path.dirname(os.path.abspath(__file__)) + "/raw/screens"; os.makedirs(RAW, exist_ok=True)
hx = lambda h: tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
BG, CARD, INK, SUB, CORAL, CYAN, GOLD, GREEN = "#0b0f16", "#151c27", "#f3f6fa", "#93a1b5", "#ff6b57", "#43d3ff", "#ffc94d", "#4be08a"
class Art:
    def __init__(s, w, h, bg=None):
        s.w, s.h = w, h; s.im = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); s.c = cairo.Context(s.im)
        if bg: s.col(bg); s.c.paint()
    def col(s, h, a=1.): s.c.set_source_rgba(*hx(h), a)
    def rr(s, x, y, w, h, r): c = s.c; c.new_sub_path(); c.arc(x + w - r, y + r, r, -math.pi / 2, 0); c.arc(x + w - r, y + h - r, r, 0, math.pi / 2); c.arc(x + r, y + h - r, r, math.pi / 2, math.pi); c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi); c.close_path()
    def box(s, x, y, w, h, r, col, a=1., line=0): s.rr(x, y, w, h, r); s.col(col, a); (s.c.set_line_width(line), s.c.stroke()) if line else s.c.fill()
    def text(s, t, x, y, size, col=INK, font="Inter500", align=0., a=1.):
        c = s.c; c.select_font_face(font); c.set_font_size(size); e = c.text_extents(t); s.col(col, a); c.move_to(x - (e[4]) * align, y); c.show_text(t); return e[4]
    def line(s, pts, w, col, a=1., close=False): c = s.c; c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_width(w); s.col(col, a); c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]; (c.close_path() if close else None); c.stroke()
    def dot(s, x, y, r, col, a=1.): s.col(col, a); s.c.arc(x, y, r, 0, 2 * math.pi); s.c.fill()
    def rgba(s): a = np.frombuffer(s.im.get_data(), np.uint8).reshape(s.h, s.im.get_stride() // 4, 4)[:, :s.w].astype(float); al = np.maximum(a[..., 3:], 1) / 255.; return np.concatenate([np.clip(a[..., [2, 1, 0]] / al, 0, 255), a[..., 3:]], -1).astype(np.uint8)
    def save(s, name, alpha=False): d = s.rgba(); (d if alpha else d[..., :3]).tofile(f"{RAW}/{name}.{'rgba' if alpha else 'rgb'}"); s.im.write_to_png(f"{RAW}/{name}.png"); print(name, s.w, s.h)
def glove(A, x, y, k, rot, bend=0., col="#2a3342", edge="#7f90a8"):   # our three-fingered glove as a sign
    c = A.c; c.save(); c.translate(x, y); c.rotate(rot); c.scale(k, k)
    for st in (1, 0):
        def part(px, py, w, h, r, a): c.save(); c.translate(px, py); c.rotate(a); A.rr(-w / 2, -h, w, h, r); (A.col(edge), c.set_line_width(7), c.set_line_join(cairo.LINE_JOIN_ROUND), c.stroke()) if st else (A.col(col), c.fill()); c.restore()
        part(-14, -34, 26, 62 * (1 - .55 * bend), 13, -.02); part(15, -32, 27, 58 * (1 - .55 * bend), 13, .04); part(-30, -4, 24, 46, 12, -.85); part(0, 24, 58, 66, 20, 0); part(0, 48, 46, 30, 7, 0)
    c.restore()
def help_screen():
    W, H = 1600, 900; A = Art(W, H, BG); g = cairo.LinearGradient(0, 0, W, H); g.add_color_stop_rgba(0, *hx("#1b2a3f"), .9); g.add_color_stop_rgba(.55, *hx(BG), 0); A.c.set_source(g); A.c.paint()
    A.text("How it works", 70, 118, 64, INK, "Inter700");
    cards = [("Push", "off the ground to run and jump", CYAN), ("Grip", "walls, pipes and ropes to climb", CYAN), ("A or X", "tool on your belt or in your hand", CORAL), ("Shoulder", "reach back and grip for your bag", CORAL), ("Your watch", "tap it to open the map", GOLD), ("Your stars", "", GOLD)]
    for i, (big, small, col) in enumerate(cards):
        x, y = 70 + (i % 3) * 492, 178 + (i // 3) * 336; w, h = 468, 312; A.box(x, y, w, h, 28, CARD); A.box(x, y, w, h, 28, "#2a3546", 1, 2); cx, cy = x + w / 2, y + 104
        if i < 5: A.text(big, x + 34, y + 238, 46, INK, "Inter700"); A.text(small, x + 34, y + 278, 25, SUB)
        if i == 0: A.line([(cx - 130, cy + 66), (cx + 130, cy + 66)], 8, "#3a475a"); glove(A, cx - 26, cy - 8, .92, 2.62); A.line([(cx + 60, cy + 34), (cx + 108, cy - 20), (cx + 128, cy - 62)], 8, col); A.line([(cx + 100, cy - 44), (cx + 129, cy - 66), (cx + 144, cy - 32)], 8, col)
        if i == 1: A.box(cx + 26, cy - 84, 26, 168, 13, "#55657c"); A.box(cx + 18, cy - 50, 42, 16, 6, "#3a475a"); A.box(cx + 18, cy + 46, 42, 16, 6, "#3a475a"); glove(A, cx - 8, cy + 14, .92, .5, 1.); A.line([(cx + 110, cy + 40), (cx + 110, cy - 44)], 8, col); A.line([(cx + 86, cy - 20), (cx + 110, cy - 48), (cx + 134, cy - 20)], 8, col)
        if i == 2: A.c.new_path(); [(A.dot(cx - 60 + q * 120, cy, 52, "#2a3342"), A.c.new_path(), A.c.arc(cx - 60 + q * 120, cy, 54, 0, 7), A.col("#7f90a8"), A.c.set_line_width(5), A.c.stroke(), A.text("AX"[q], cx - 60 + q * 120, cy + 21, 58, col, "Inter700", .5)) for q in range(2)]
        if i == 3:   # the duffel
            bx, by = cx, cy + 26; A.box(bx - 116, by - 42, 232, 88, 40, "#2a3342"); A.box(bx - 116, by - 42, 232, 88, 40, "#7f90a8", 1, 5); A.line([(bx - 72, by - 40), (bx - 52, by - 78), (bx + 52, by - 78), (bx + 72, by - 40)], 9, "#7f90a8"); A.line([(bx - 78, by - 18), (bx + 78, by - 18)], 4, "#7f90a8"); glove(A, bx + 96, by - 58, .66, -.9, .7); A.line([(bx - 128, by - 96), (bx - 96, by - 122), (bx - 60, by - 112)], 8, col)
        if i == 4:   # watch with a map floating over it
            A.box(cx - 150, cy + 26, 300, 46, 20, "#2a3342"); A.box(cx - 54, cy + 6, 108, 86, 20, "#0b0f16"); A.box(cx - 54, cy + 6, 108, 86, 20, "#7f90a8", 1, 5); [A.line([(cx - 92 + q * 46, cy - 26), (cx - 64 + q * 32, cy - 84)], 3, CYAN, .9) for q in range(5)]; [A.line([(cx - 92 + q * 9.4, cy - 26 - q * 19.4), (cx + 92 - q * 9.4, cy - 26 - q * 19.4)], 3, CYAN, .9) for q in range(4)]; [A.box(cx + px, cy - ph - 30 - pz, 16, ph, 2, CYAN, .55) for px, ph, pz in ((-58, 30, 4), (-22, 20, 22), (24, 38, 6), (44, 18, 26))]; A.c.move_to(cx - 4, cy - 44); A.c.line_to(cx + 10, cy - 26); A.c.line_to(cx - 4, cy - 31); A.c.line_to(cx - 18, cy - 26); A.c.close_path(); A.col(GOLD); A.c.fill()
        if i == 5:   # what the stars say
            A.text(big, x + 34, y + 62, 40, INK, "Inter700")
            for q, (word, kind) in enumerate((("reported, not known it's you", 0), ("they see you", 1), ("they lost you, now searching", 2), ("you got away, area still hot", 3))):
                sx, sy = x + 58, y + 112 + q * 52; P = [(sx + math.sin(k * math.pi / 5) * (22 if k % 2 == 0 else 10), sy - math.cos(k * math.pi / 5) * (22 if k % 2 == 0 else 10)) for k in range(10)]
                if kind == 2: A.line(P, 3, INK, 1, True); A.c.save(); A.c.rectangle(sx - 26, sy - 26, 26, 52); A.c.clip()
                if kind == 0: A.line(P, 3, INK, 1, True)
                else: A.c.new_path(); [A.c.line_to(*p) for p in P]; A.c.close_path(); A.col({1: INK, 2: INK, 3: "#ff4a45"}[kind]); A.c.fill()
                if kind == 2: A.c.restore(); [A.line([(sx + a * 28, sy + b * 28), (sx + a * 34, sy + b * 34)], 3, INK) for a, b in ((.7, -.7), (.95, .2), (-.7, -.7), (-.95, .2))]
                A.text(word, x + 104, sy + 9, 23.5, SUB)
    A.save("help")
def move_screen():
    W, H = 1500, 840; A = Art(W, H, BG); g = cairo.LinearGradient(0, 0, W, H); g.add_color_stop_rgba(0, *hx("#1b2a3f"), .9); g.add_color_stop_rgba(.55, *hx(BG), 0); A.c.set_source(g); A.c.paint(); A.text("How you move", 66, 112, 60, INK, "Inter700"); A.text("Tap a bar. The middle one feels like real life. Smaller size: a huge city. Bigger size: you are a giant.", 66, 160, 27, SUB)
    for i, n in enumerate(("Your size", "Speed", "Jump", "Gravity", "Turning")): x = 56 + i * 278; A.box(x, 210, 264, 560, 26, CARD); A.box(x, 210, 264, 560, 26, "#2a3546", 1, 2); A.text(n, x + 132, 286, 38, INK, "Inter700", .5)
    A.save("move")
def fps_screen():
    W, H = 720, 420; A = Art(W, H, BG); A.text("Frames per second", 40, 66, 32, SUB); A.text("now", 190, 330, 28, SUB, align=.5); A.text("lowest", 530, 330, 28, SUB, align=.5); A.line([(360, 110), (360, 300)], 2, "#2a3546"); A.save("fps")
def bed_screen():
    W, H = 720, 420; A = Art(W, H, BG); g = cairo.RadialGradient(360, 118, 10, 360, 118, 300); g.add_color_stop_rgba(0, *hx("#24406a"), .9); g.add_color_stop_rgba(1, *hx(BG), 0); A.c.set_source(g); A.c.paint(); A.dot(360, 112, 54, GOLD); A.dot(384, 96, 48, "#1c3355"); [A.dot(x, y, r, INK, .8) for x, y, r in ((210, 70, 3), (268, 140, 2), (478, 62, 3), (520, 128, 2), (560, 80, 2), (160, 130, 2))]; A.save("bed")
# ---------------- graffiti: eight pieces on one sheet ----------------
def piece(A, x, y, w, h, words, font, fill, edge, glow, size, drip=True, tilt=0.):
    c = A.c; c.save(); c.translate(x + w / 2, y + h / 2); c.rotate(tilt); c.select_font_face(font); c.set_font_size(size); e = c.text_extents(words); k = min(1., (w - 50) / e[2]); c.scale(k, k); px, py = -e[2] / 2 - e[0], e[3] / 2 * .8
    for lw, col, a in ((46, glow, .25), (30, glow, 1.), (17, edge, 1.)): c.move_to(px, py); c.text_path(words); c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_width(lw); A.col(col, a); c.stroke()
    g = cairo.LinearGradient(0, py - e[3], 0, py); [g.add_color_stop_rgba(t, *hx(q), 1) for t, q in zip(np.linspace(0, 1, len(fill)), fill)]; c.move_to(px, py); c.text_path(words); c.set_source(g); c.fill_preserve(); c.save(); c.clip(); A.col("#ffffff", .35); r = np.random.default_rng(len(words)); [(c.arc(px + e[2] * r.random(), py - e[3] * r.uniform(.55, .95), r.uniform(3, 11), 0, 7), c.fill()) for _ in range(16)]; c.restore(); c.new_path()
    if drip:
        for _ in range(7): dx = px + e[2] * r.uniform(.05, .95); L = r.uniform(24, 92); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_width(r.uniform(3, 6)); A.col(edge, .9); c.move_to(dx, py - 4); c.line_to(dx, py + L); c.stroke()
    c.restore()
def graffiti():
    A = Art(2048, 1024); BUB, SCR = "Rubik Bubbles", "Sedgwick Ave Display"; cw, ch = 1024, 256; cell = lambda i: ((i % 2) * cw, (i // 2) * ch)
    piece(A, *cell(0), cw, ch, "STICKY", BUB, ("#ffe15a", "#ff8a3d", "#ff4f81"), "#1a1030", "#6fe3ff", 190); piece(A, *cell(1), cw, ch, "TIDE RATS", BUB, ("#b6ff6e", "#2fd07a", "#1287a8"), "#0c1a2c", "#f4f4f4", 160); piece(A, *cell(2), cw, ch, "Bob owes me 20", SCR, ("#ffffff", "#dfe8f2"), "#20242c", "#ff5f7e", 118, False, -.03); piece(A, *cell(3), cw, ch, "NO SHARKS (maybe)", SCR, ("#ffd24a", "#ffb02e"), "#2a1c10", "#2f8fff", 112, True, .02); piece(A, *cell(4), cw, ch, "PALMS UP", BUB, ("#ffa8e0", "#c86bff", "#5a5cff"), "#160c2e", "#ffe15a", 170); piece(A, *cell(5), cw, ch, "gulls run this town", SCR, ("#8ff5ff", "#43d3ff"), "#0c2030", "#f4f4f4", 112, False, -.02)
    x, y = cell(6); c = A.c   # a crown, a fish and a wink
    P = [(90, 190), (70, 80), (130, 130), (180, 52), (230, 130), (290, 80), (270, 190)]; A.line([(x + a, y + b) for a, b in P], 26, "#1a1030", 1, True); c.move_to(x + P[0][0], y + P[0][1]); [c.line_to(x + a, y + b) for a, b in P[1:]]; c.close_path(); A.col("#ffd24a"); c.fill(); [A.dot(x + a, y + b, 13, "#ff5f7e") for a, b in (P[1], P[3], P[5])]
    fx, fy = x + 560, y + 130; c.save(); c.translate(fx, fy); c.scale(1.7, 1.); [(c.arc(0, 0, r, 0, 7), A.col(q), c.fill()) for r, q in ((84, "#1a1030"), (72, "#43d3ff"))]; c.restore(); A.line([(fx + 118, fy), (fx + 190, fy - 58), (fx + 190, fy + 58)], 24, "#1a1030", 1, True); c.move_to(fx + 118, fy); c.line_to(fx + 190, fy - 58); c.line_to(fx + 190, fy + 58); c.close_path(); A.col("#43d3ff"); c.fill(); A.dot(fx - 66, fy - 18, 17, "#ffffff"); A.dot(fx - 70, fy - 18, 8, "#1a1030"); A.line([(fx - 104, fy + 22), (fx - 70, fy + 36), (fx - 40, fy + 24)], 8, "#1a1030"); [A.dot(fx - 150 - 26 * i, fy - 30 - 22 * i, 11 - 2 * i, "#dff8ff") for i in range(3)]
    x, y = cell(7); [(A.line([(x + 80 + 300 * i, y + 128), (x + 270 + 300 * i, y + 128)], q[0], q[1]), A.line([(x + 205 + 300 * i, y + 62), (x + 278 + 300 * i, y + 128), (x + 205 + 300 * i, y + 194)], q[0], q[1])) for i in range(3) for q in ((54, "#1a1030"), (32, ("#ff5f7e", "#ffd24a", "#4be08a")[i]))]; A.save("graffiti", True)
def guns_screen():
    """How to reload with your own hands, and what the second hand is for."""
    W, H = 1500, 840; A = Art(W, H, BG); g = cairo.LinearGradient(0, 0, W, H); g.add_color_stop_rgba(0, *hx("#1b2a3f"), .9); g.add_color_stop_rgba(.55, *hx(BG), 0); A.c.set_source(g); A.c.paint(); A.text("Reload it yourself", 66, 112, 60, INK, "Inter700"); c = A.c; MET, DK, ED = "#55657c", "#2a3342", "#7f90a8"
    def poly(P, col, line=0): c.new_path(); [c.line_to(*q) for q in P]; c.close_path(); A.col(col); c.set_line_join(cairo.LINE_JOIN_ROUND); (c.set_line_width(line), c.stroke()) if line else c.fill()
    def pistol(x, y, k=1., back=0., mag=None):
        c.save(); c.translate(x, y); c.scale(k, k)
        grip = [(28, 8), (76, 8), (104, 118), (56, 118)]
        if mag is not None: m = [(px + mag * .25, py + mag) for px, py in ((40, 60), (76, 60), (96, 132), (58, 132))]; poly(m, CORAL)
        poly([(-96, -4), (84, -4), (84, 26), (20, 26), (-10, 26), (-96, 22)], DK); poly(grip, DK); poly(grip, ED, 4); c.new_path(); c.arc(4, 40, 22, 0, 7); A.col(ED); c.set_line_width(6); c.stroke()
        A.box(-96, -34, 60, 20, 5, ED) if back else None; A.box(-100 + back, -44, 192, 42, 8, MET); A.box(-100 + back, -44, 192, 42, 8, ED, 1, 4); [A.line([(58 + back + 9 * q, -36), (58 + back + 9 * q, -10)], 3, DK) for q in range(3)]
        c.restore()
    def arrow(x0, y0, x1, y1, col=CORAL): d = np.array([x1 - x0, y1 - y0]); d = d / np.hypot(*d); n = np.array([-d[1], d[0]]); A.line([(x0, y0), (x1, y1)], 9, col); e = np.array([x1, y1]); A.line([tuple(e - d * 24 + n * 20), (x1, y1), tuple(e - d * 24 - n * 20)], 9, col)
    for i, (big, small) in enumerate((("B or Y", "the magazine drops out"), ("Your belt", "grip a full one in front"), ("Push it in", "from below, until it clicks"), ("Pull the slide", "back and let go: loaded"))):
        x, y = 56 + i * 350, 170; A.box(x, y, 336, 372, 26, CARD); A.box(x, y, 336, 372, 26, "#2a3546", 1, 2); cx, cy = x + 168, y + 128; A.text(big, x + 28, y + 306, 40, INK, "Inter700"); A.text(small, x + 28, y + 344, 22, SUB)
        if i == 0: pistol(cx - 26, cy - 34, .84, 0, 66); [(A.dot(x + 58 + q * 62, y + 236, 24, "#2a3342"), A.c.new_path(), A.c.arc(x + 58 + q * 62, y + 236, 25, 0, 7), A.col(ED), A.c.set_line_width(4), A.c.stroke(), A.text("BY"[q], x + 58 + q * 62, y + 247, 29, CORAL, "Inter700", .5)) for q in range(2)]
        if i == 1: A.box(cx - 130, cy + 2, 260, 40, 12, DK); A.box(cx - 130, cy + 2, 260, 40, 12, ED, 1, 4); A.box(cx - 44, cy - 14, 88, 92, 14, DK); A.box(cx - 44, cy - 14, 88, 92, 14, ED, 1, 5); [poly([(cx - 32 + 24 * q, cy - 14), (cx - 14 + 24 * q, cy - 14), (cx - 14 + 24 * q, cy - 50), (cx - 32 + 24 * q, cy - 50)], CORAL) for q in range(3)]; glove(A, cx + 34, cy - 72, .62, 2.9, .6)
        if i == 2: pistol(cx - 26, cy - 34, .84, 0, 52); arrow(cx + 96, cy + 96, cx + 74, cy + 18)
        if i == 3: pistol(cx - 40, cy + 6, .84, 40); arrow(cx + 14, cy - 66, cx + 118, cy - 66)
    for i, (big, small) in enumerate((("Second hand", "on the gun, the front grip or the pump:|it kicks only half as much"), ("Pump shotgun", "push the shells in one by one from below,|and pump after every shot"))):
        x, y = 56 + i * 700, 560; A.box(x, y, 686, 226, 26, CARD); A.box(x, y, 686, 226, 26, "#2a3546", 1, 2); A.text(big, x + 34, y + 92, 42, INK, "Inter700"); [A.text(l_, x + 34, y + 136 + 36 * q, 25, SUB) for q, l_ in enumerate(small.split("|"))]
    A.save("guns")
help_screen(); move_screen(); fps_screen(); bed_screen(); guns_screen(); graffiti()
# ---------------- the round signs on the wrist map ----------------
def icons():
    """4 x 4 round badges of 256 pixels: home, coconut store, gas, jewels, guns, clothes, bank, police, car, bag, waypoint, cop."""
    A = Art(1024, 1024); c = A.c
    def badge(i, col, fn): x, y = (i % 4) * 256 + 128, (i // 4) * 256 + 128; A.dot(x, y, 118, "#0b1220"); A.dot(x, y, 108, "#ffffff"); A.dot(x, y, 92, col); c.save(); c.translate(x, y); fn(); c.restore()
    W_ = "#ffffff"; poly = lambda P, col=W_: (c.new_path(), [c.line_to(*p) for p in P], c.close_path(), A.col(col), c.fill())
    def home(): poly([(-58, 4), (0, -56), (58, 4), (40, 4), (40, 50), (-40, 50), (-40, 4)]); A.box(-14, 12, 28, 38, 4, "#ff4f8f")
    def coco(): A.dot(0, 6, 48, "#8a5630"); A.box(-40, -14, 34, 22, 8, "#141a28"); A.box(6, -14, 34, 22, 8, "#141a28"); A.line([(-8, -6), (8, -6)], 6, "#141a28"); c.new_path(); c.arc(0, 16, 22, .3, math.pi - .3); A.col(W_); c.set_line_width(8); c.stroke(); A.line([(20, -40), (40, -66), (54, -62)], 8, "#ff5a8c")
    def gas(): A.box(-40, -52, 56, 104, 8, W_); A.box(-30, -42, 36, 30, 4, "#ff5a43"); A.line([(16, -30), (40, -14), (40, 30), (28, 36), (22, 20)], 9, W_)
    def gem(): poly([(-56, -16), (-30, -46), (30, -46), (56, -16), (0, 54)]); A.line([(-56, -16), (56, -16)], 5, "#7a4fd0"); A.line([(-22, -16), (0, 52), (22, -16)], 5, "#7a4fd0")
    def gun(): poly([(-58, -30), (54, -30), (54, 0), (4, 0), (-4, 20), (-20, 20), (-28, 50), (-58, 50), (-46, 0), (-58, 0)])
    def shirt(): poly([(-26, -48), (26, -48), (62, -20), (44, 6), (32, -4), (32, 50), (-32, 50), (-32, -4), (-44, 6), (-62, -20)]); c.new_path(); c.arc(0, -50, 17, 0, math.pi); A.col("#18b8a6"); c.fill()
    def bank(): A.text("$", 0, 46, 128, W_, "Inter700", .5)
    def police(): poly([(0, -58), (50, -38), (46, 14), (0, 58), (-46, 14), (-50, -38)]); P = [(math.sin(k * math.pi / 5) * (27 if k % 2 == 0 else 11), -4 - math.cos(k * math.pi / 5) * (27 if k % 2 == 0 else 11)) for k in range(10)]; poly(P, "#2f6fe0")
    def car(): poly([(-60, 26), (-60, 0), (-38, -6), (-22, -34), (26, -34), (44, -6), (62, 2), (62, 26)]); [(A.dot(x, 28, 17, "#141a28"), A.dot(x, 28, 8, W_)) for x in (-32, 34)]; A.box(-14, -26, 34, 18, 3, "#ff8a2e")
    def bag(): A.box(-58, -14, 116, 58, 24, W_); c.new_path(); c.arc(0, -12, 28, math.pi, 0); A.col(W_); c.set_line_width(10); c.stroke(); A.line([(-44, 8), (44, 8)], 6, "#30384c")
    def pin(): c.new_path(); c.arc(0, -14, 38, 0, 7); A.col(W_); c.fill(); poly([(-30, 8), (30, 8), (0, 62)]); A.dot(0, -14, 16, "#ffb400")
    def cop(): A.box(-54, -34, 108, 34, 14, W_); A.box(-62, 0, 124, 16, 8, W_); A.dot(0, -16, 12, "#ffc93c"); A.dot(0, 34, 26, "#ffd2a8")
    for i, (k, f) in enumerate((("#ff4f8f", home), ("#2fb45a", coco), ("#ff5a43", gas), ("#7a4fd0", gem), ("#b5482f", gun), ("#18b8a6", shirt), ("#e0a01e", bank), ("#2f6fe0", police), ("#ff8a2e", car), ("#30384c", bag), ("#ffb400", pin), ("#d02a3a", cop))): badge(i, k, f)
    A.save("icons", True)
icons()
