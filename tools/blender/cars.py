"""Chunky cartoon cars: a small car, a van and a police car. Front looks along +Z, wheels stand on y = 0. White paint (tint = 1) gets each car's own colour in the game."""
from street import *
from green import slope, unit
GLASS_, LIGHT_, TAIL = "#4fb4e8", "#fff6d0", "#ff3a34"
WHEEL = {}
def patch(M, fn, at, look, up, w, h, r, col, off=.016, rings=(0, .55, 1.), n=18, bow=0., shine=0., glow=0., top=None, tint=0, skew=0.):
    """A rounded piece (window, lamp, sign) that lies on the body. at: where to start looking from, look: the way it looks out."""
    look, up = unit(look), np.asarray(up, float); u = unit(np.cross(up, look)); v = np.cross(look, u); at = np.asarray(at, float); P, F_, N_ = [], [], []
    def edge(t):   # rounded rectangle, seen from its middle
        c, s = math.cos(t), math.sin(t); a, b = w / 2, h / 2; k = 2 / max(.05, min(1., r / min(a, b))) if r < min(a, b) else 2.; m = (abs(c / a) ** k + abs(s / b) ** k) ** (-1 / k); return c * m, s * m
    def on(x, y):
        p = at + u * (x + skew * y) + v * y + look * .9; d = -look
        for _ in range(70):
            q = float(fn(p)); p = p + d * max(q, .002) * .85
            if q < .0015: break
        nn = slope(fn, p, .01); return p + nn * off, nn
    c0, n0 = on(0, 0); P.append(c0); N_.append(n0)
    for q in rings[1:]:
        for i in range(n): x, y = edge(i * 2 * math.pi / n); a, b = on(x * q, y * q); P.append(a); N_.append(b)
    for i in range(n): F_.append([0, 1 + i, 1 + (i + 1) % n])
    for k in range(len(rings) - 2):
        for i in range(n): a, b = 1 + k * n + i, 1 + k * n + (i + 1) % n; F_.append([a, a + n, b + n, b])
    look_ = {tuple(np.round(p, 4)): m for p, m in zip(P, N_)}; M.add(paint(from_arrays(P, F_), col, top=top or col, low=col, wear=0, var=0, dirt=0, shine=shine, glow=glow, tint=tint, nf=lambda p, nn: look_.get(tuple(np.round(p, 4)), nn)))
def wheel(M, x, z, r=.245, w=.20):
    s = 1 if x > 0 else -1; o = T(rings([R(r * .80, 0, 8), R(r, .035, 8), R(r, w - .035, 8), R(r * .82, w, 8)], cap_lo=True), (x - s * w / 2, r, z), (0, 0, -s * math.pi / 2)); M.add(paint(o, "#343a4a", top="#434a5c", low="#262b38", wear=0, var=0, dirt=0))
    for q, d, c in ((.58, .004, "#e9eef4"), (.24, .016, "#aab4c4")): M.add(paint(T(rings([R(r * q, 0, 8), R(r * q * .9, d + .012, 8)], cap_lo=False), (x + s * (w / 2 - .004), r, z), (0, 0, -s * math.pi / 2)), c, wear=0, var=0, dirt=0, shine=.3))
def body(kind):
    if kind == "small":
        def f(P):
            y = P[..., 1]; z = P[..., 2]; Q = P.copy(); Q[..., 0] = P[..., 0] * (1 + .16 * np.clip(y - .62, 0, 1)); d = rbox(P, (0, .43, 0), (.655, .245, 1.36), .20); d = smin(d, rbox(P, (0, .56, .84), (.58, .16, .50), .15), .10)   # hood
            Q[..., 2] = z + .10 + np.where(z > -.1, .42, -.12) * np.clip(y - .62, 0, 1); return smin(d, rbox(Q, (0, .80, .0), (.565, .325, .80), .20), .055)
        return f, 1.36, .86
    if kind == "van":
        def f(P):
            y = P[..., 1]; z = P[..., 2]; Q = P.copy(); Q[..., 0] = P[..., 0] * (1 + .07 * np.clip(y - .7, 0, 1)); Q[..., 2] = z + np.where(z > 0, .34, -.03) * np.clip(y - .66, 0, 1); d = rbox(P, (0, .46, 0), (.675, .27, 1.50), .17); return smin(d, rbox(Q, (0, .90, -.10), (.65, .54, 1.36), .17), .05)
        return f, 1.50, .98
    def f(P):   # police: long and low with a proper trunk
        y = P[..., 1]; z = P[..., 2]; Q = P.copy(); Q[..., 0] = P[..., 0] * (1 + .18 * np.clip(y - .60, 0, 1)); d = rbox(P, (0, .43, 0), (.665, .235, 1.50), .18); d = smin(d, rbox(P, (0, .56, 0), (.60, .13, 1.40), .13), .08); Q[..., 2] = z + .06 + np.where(z > -.06, .50, -.42) * np.clip(y - .60, 0, 1); return smin(d, rbox(Q, (0, .78, .0), (.565, .30, .74), .18), .05)
    return f, 1.50, .95
def car(kind, name):
    M = Model(name); base, L, wz = body(kind)
    def f(P):   # wheel arches cut out
        d = base(P)
        for z in (-wz, wz): c = np.maximum(np.hypot(P[..., 1] - .25, P[..., 2] - z) - .305, .40 - np.abs(P[..., 0])); d = smax(d, -c, .02)
        return smax(d, -(P[..., 1] - .155), .03)
    white = "#ffffff"; hi = 1.62 if kind == "van" else 1.30
    def look(p, n, c): s = min(1., max(0., (p[1] - .16) / .10)); return hexc("#3a4152") * (1 - s) + hexc(white) * (.86 + .14 * max(0., n[1])) * s
    M.add(paint(sculpt(f, (-.80, .08, -L - .12), (.80, hi, L + .12), .050, 1250, 1), white, wear=0, var=0, dirt=0, shine=.34, tint=1, fn=look, nf=lambda p, n: slope(f, p, .012)))
    sides = [(s, np.array([s, .12, 0.])) for s in (-1, 1)]; G_ = dict(col=GLASS_, shine=.5, top="#9fe0ff")
    if kind == "small": wins = [((0, .86, .55), (0, .62, 1), .80, .33, .10, 0.), ((0, .86, -.80), (0, .45, -1), .74, .29, .10, 0.)]; doors = [((.0, .86, .20), .56, .29, .10, -.20), ((.0, .86, -.43), .50, .29, .10, .10)]
    elif kind == "van": wins = [((0, 1.06, 1.05), (0, .42, 1), 1.06, .44, .10, 0.), ((0, 1.10, -1.5), (0, .05, -1), .96, .36, .10, 0.)]; doors = [((.0, 1.08, .66), .54, .40, .10, -.16), ((.0, 1.08, -.02), .62, .40, .10, 0.)]
    else: wins = [((0, .84, .52), (0, .66, 1), .80, .31, .10, 0.), ((0, .84, -.66), (0, .62, -1), .76, .29, .10, 0.)]; doors = [((.0, .84, .20), .54, .27, .10, -.22), ((.0, .84, -.40), .50, .27, .10, .22)]
    for at, lk, w, h, r, sk in wins: patch(M, f, at, lk, (0, 1, 0), w, h, r, skew=sk, **G_)
    for s, lk in sides:
        for at, w, h, r, sk in doors: patch(M, f, at, lk, (0, 1, 0), w, h, r, skew=sk * -s, **G_)
        z0 = dict(small=.02, van=.40).get(kind, -.02); patch(M, f, (0, .60, z0), lk, (0, 1, 0), .16, .045, .02, "#dfe6ee", off=.022, shine=.4)      # door handle
        M.add(paint(T(box((.12, .10, .07), bev=.03), (s * (.665 if kind != "van" else .735), .74 if kind != "van" else .90, .50 if kind != "van" else .98)), white, wear=0, var=0, dirt=0, shine=.3, tint=1))      # mirror
        for z in (-wz, wz): wheel(M, s * .585, z)
    yl = .56 if kind != "van" else .52
    for s in (-1, 1): patch(M, f, (s * .43, yl, L - .2), (s * .18, .10, 1), (0, 1, 0), .25, .20, .10, LIGHT_, off=.016, shine=.4, glow=NIGHT(.9)); patch(M, f, (s * .45, yl + .02, -L + .2), (s * .16, .06, -1), (0, 1, 0), .20, .15, .06, TAIL, off=.014, glow=NIGHT(.7))
    patch(M, f, (0, .50, L - .2), (0, 0, 1), (0, 1, 0), .44, .11, .05, "#2e3446", off=.012)
    for z, s in ((L + .02, 1), (-L - .02, -1)): M.add(paint(T(box((1.26, .13, .15), bev=.055), (0, .29, z - s * .05)), "#dfe5ec", top="#f4f7fa", low="#b4bdca", wear=0, var=0, dirt=0, shine=.4)); M.add(paint(T(box((.34, .11, .02), bev=.008), (0, .30, z + s * .035)), "#fff8e6", wear=0, var=0))
    if kind == "police":
        for s, lk in sides: patch(M, f, (0, .52, -.06), lk, (0, 1, 0), 1.10, .20, .06, "#2458d8", off=.013, shine=.3); P5 = [(math.sin(k * math.pi / 5) * (.075 if k % 2 == 0 else .032), math.cos(k * math.pi / 5) * (.075 if k % 2 == 0 else .032)) for k in range(10)]
        patch(M, f, (0, .60, .98), (0, 1, .18), (0, 0, -1), .80, .30, .10, "#2458d8", off=.012, shine=.3)
        M.add(paint(T(box((.86, .05, .20), bev=.02), (0, 1.095, -.10)), "#2e3446", wear=0, var=0)); [M.add(paint(T(box((.34, .11, .17), bev=.045), (s * .235, 1.155, -.10)), k, wear=0, var=0, shine=.4, glow=NIGHT(.6))) for s, k in ((-1, "#ff3440"), (1, "#2f78ff"))]
    if kind == "van": [M.add(paint(T(tube((0, 0, -.9), (0, 0, .55), .022, .022, 8), (s * .44, 1.475, 0)), "#aab4c4", wear=0, var=0, shine=.4)) for s in (-1, 1)]; [M.add(paint(T(tube((-.44, 0, 0), (.44, 0, 0), .018, .018, 8), (0, 1.475, z)), "#aab4c4", wear=0, var=0, shine=.4)) for z in (-.7, -.1, .4)]
    M.finish(ao=.14)
def all_cars():
    [car(k, n) for k, n in (("small", "car_0"), ("van", "car_1"), ("police", "car_2"))]; [far_copy(f"car_{i}", f"car_far_{i}", 420) for i in range(3)]
