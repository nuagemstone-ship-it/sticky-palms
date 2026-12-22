"""Draws the leaf picture used on trees, bushes and hedges: python tools/leaves.py  -> tools/raw/leaves.rgba (512 x 512 with all its smaller sizes)
Few, big, round leaves in clean greens. Four fields: broad leaves, small leaves, flowers, grass. The left bottom corner is plain, for trunks."""
import cairocffi as cairo, numpy as np, math, os, cv2
RAW = os.path.dirname(os.path.abspath(__file__)) + "/raw"; N = 1024; im = cairo.ImageSurface(cairo.FORMAT_ARGB32, N, N); c = cairo.Context(im); r = np.random.default_rng(4); H = N // 2
def leaf(x, y, a, L, w, col, k=1.):   # a fat rounded leaf in one colour, a touch lighter to the tip
    c.save(); c.translate(x, y); c.rotate(a); c.move_to(0, 0); c.curve_to(L * .10, w * .62, L * .72, w * .66, L, 0); c.curve_to(L * .72, -w * .66, L * .10, -w * .62, 0, 0); c.close_path(); g = cairo.LinearGradient(0, 0, L, 0); [g.add_color_stop_rgba(t, *(np.clip(np.array(col) * k * m, 0, 1)), 1) for t, m in ((0, .84), (.45, 1.), (1, 1.10))]; c.set_source(g); c.fill(); c.restore()
def field(ix, iy, fn): c.save(); c.rectangle(ix * H + 6, iy * H + 6, H - 12, H - 12); c.clip(); c.translate(ix * H + H / 2, iy * H + H / 2); fn(); c.restore()
def cluster(rings_, L, w, cols):   # rows of big leaves from the outside in, like a round cushion
    def f():
        for n, d, k in rings_:
            for q in range(n): a = (q + .5 * (k > .9)) * 2 * math.pi / n + r.normal(0, .10); leaf(math.cos(a) * d, math.sin(a) * d, a + r.normal(0, .16), L * r.uniform(.92, 1.08), w * r.uniform(.94, 1.06), cols[int(r.integers(len(cols)))], k)
    return f
G1 = ((.40, .64, .24), (.44, .68, .26)); field(0, 0, cluster(((11, 118, .80), (10, 66, .93), (6, 14, 1.08)), 122, 104, G1)); field(1, 0, cluster(((16, 142, .80), (13, 92, .92), (9, 44, 1.03), (5, 4, 1.13)), 92, 78, G1))
def flowers():
    cluster(((14, 138, .80), (11, 84, .93), (6, 24, 1.05)), 100, 86, G1)()
    for x, y, k in ((-120, -60, 0), (30, -130, 1), (128, 10, 0), (-20, 30, 1), (-100, 104, 0), (76, 120, 1), (-150, 30, 1), (60, -50, 0)):
        col = np.array(((1., .30, .56), (1., .42, .64))[k]); a0 = r.uniform(0, 6)
        for q in range(5): c.set_source_rgba(*col, 1); c.arc(x + math.cos(a0 + q * 1.2566) * 21, y + math.sin(a0 + q * 1.2566) * 21, 19, 0, 7); c.fill()
        c.set_source_rgba(1., .88, .35, 1); c.arc(x, y, 12, 0, 7); c.fill()
field(1, 1, flowers)
def grass():
    for i, (x, a, L) in enumerate(((-120, -.50, 300), (120, .50, 300), (-70, -.28, 380), (70, .28, 380), (-150, -.72, 210), (150, .72, 210), (-24, -.10, 430), (30, .12, 420), (0, .0, 330))): leaf(x * .62, H / 2 - 8, -math.pi / 2 + a, L, 62, ((.42, .68, .26), (.48, .74, .30))[i % 2], .84 + .03 * i)
field(0, 1, grass)
a = np.frombuffer(im.get_data(), np.uint8).reshape(N, im.get_stride() // 4, 4)[:, :N].astype(np.float32) / 255.; al = a[..., 3]; rgb = np.where(al[..., None] > 0, a[..., [2, 1, 0]] / np.maximum(al[..., None], 1e-3), 0)
m = (al > .5).astype(np.uint8); fill = rgb.copy()   # colour keeps going behind the edges, so nothing gets a dark rim
for _ in range(24): k = cv2.blur(m.astype(np.float32), (5, 5)); b = cv2.blur(fill * m[..., None], (5, 5)); new = (m == 0) & (k > 0); fill[new] = (b[new] / k[new][:, None]); m[new] = 1
fill[m == 0] = (.40, .64, .24); rgb = fill; S = 512; q = cv2.resize(np.dstack([rgb, al]), (S, S), interpolation=cv2.INTER_AREA); q[S - 24:, :24] = (.7071, .7071, .7071, 1); cover = [(q[(k // 2) * 256:(k // 2) * 256 + 256, (k % 2) * 256:(k % 2) * 256 + 256, 3] > .5).mean() for k in range(4)]; out = []
while S >= 1:   # smaller sizes keep the same amount of leaf
    t = q.copy()
    if 1 < S < 512:
        h = S // 2
        for k in range(4):
            sl = (slice((k // 2) * h, (k // 2) * h + h), slice((k % 2) * h, (k % 2) * h + h), 3); A = t[sl]; lo, hi = .2, 8.
            for _ in range(18): mid = (lo + hi) / 2; lo, hi = (mid, hi) if (np.clip(A * mid, 0, 1) > .5).mean() < cover[k] else (lo, mid)
            t[sl] = np.clip(A * hi, 0, 1)
        e = max(1, S * 24 // 512); t[S - e:, :e] = (.7071, .7071, .7071, 1)
    out.append((np.clip(t, 0, 1) * 255 + .5).astype(np.uint8).tobytes()); q = cv2.resize(q, (max(1, S // 2), max(1, S // 2)), interpolation=cv2.INTER_AREA) if S > 1 else q; S //= 2
open(RAW + "/leaves.rgba", "wb").write(b"".join(out)); p = np.frombuffer(out[0], np.uint8).reshape(512, 512, 4); bg = np.full((512, 512, 3), (235, 206, 185), np.float32); w = p[..., 3:] / 255.; cv2.imwrite("/tmp/leaves.png", (p[..., [2, 1, 0]] * w + bg * (1 - w)).astype(np.uint8)); print("leaves", [round(float(v), 2) for v in cover])
