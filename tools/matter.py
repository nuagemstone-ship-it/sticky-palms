"""Paints the sixteen materials of the city, simple and cartoony: python tools/matter.py    -> tools/raw/matter.rgba (16 layers of 512 x 512), preview in /tmp/matter.jpg
Clean, almost flat colours with a few big soft shapes. No grain, dirt or cracks.
Every layer repeats seamlessly. r, g = soft bumps (how the surface leans), b = lighter or darker, a = how much of the second colour (joints, tufts) is there.
The order is the same as in scripts/matter.gdshaderinc and tools/city/geo.py."""
import numpy as np, os, sys
from scipy.ndimage import gaussian_filter
N = 512; RAW = os.path.dirname(os.path.abspath(__file__)) + "/raw"; os.makedirs(RAW, exist_ok=True)
Y, X = np.meshgrid((np.arange(N) + .5) / N, (np.arange(N) + .5) / N, indexing="ij"); f = np.fft.fftfreq(N) * N; FR = np.hypot(*np.meshgrid(f, f, indexing="ij")); blur = lambda a, s: gaussian_filter(np.asarray(a, float), s, mode="wrap")
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); LAY = []
def noise(seed, lo, hi, beta=1.):
    a = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(N, N))) * np.where((FR >= lo) & (FR <= hi), 1 / np.maximum(FR, .5) ** beta, 0)).real; return (a - a.mean()) / a.std()
def shapes(seed, n=2.4, edge=.22, at=.35): return ss(at - edge, at + edge, noise(seed, 1, n, 1.2))      # a few big soft patches
def layer(name, h=0., k=.4, tone=0., second=0.):
    h = np.broadcast_to(np.asarray(h, float), (N, N)); gx, gy = -(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5 * k, -(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5 * k; s = np.maximum(1, np.hypot(gx, gy) / .8); LAY.append((name, np.stack([.5 + .5 * gx / s, .5 + .5 * gy / s, np.broadcast_to(np.clip(.5 + tone, 0, 1), h.shape), np.broadcast_to(np.clip(second, 0, 1), h.shape)], -1)))
def rounded(cx, cy, w, h, r):   # distance inside a rounded rectangle, in pixels; positive inside
    dx = np.abs((X - cx + .5) % 1 - .5) - (w / 2 - r); dy = np.abs((Y - cy + .5) % 1 - .5) - (h / 2 - r); return (r - (np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0))) * N
def blocks(nx, ny, gap, r, seed, shift=0.):   # rows of rounded blocks -> distance inside, a number for each
    row = np.floor(Y * ny).astype(int) % ny; x = X * nx + (row % 2) * shift; col = np.floor(x).astype(int) % nx; fx, fy = (x % 1 - .5) / nx, (Y * ny % 1 - .5) / ny; w, h = 1 / nx - gap, 1 / ny - gap; dx, dy = np.abs(fx) - (w / 2 - r), np.abs(fy) - (h / 2 - r); d = (r - (np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0))) * N; return d, np.random.default_rng(seed).random((ny, nx))[row, col]
bevel = lambda d, w: ss(0, w, d)
layer("plaster", 0, .4, (shapes(1) - .4) * .030)
# a wall in one colour, with a few single bricks showing
t, h = np.zeros((N, N)), np.zeros((N, N)); r = np.random.default_rng(12)
for cx, cy, n in ((1, 2, 2), (5, 3, 1), (3.5, 7, 3), (0, 9, 1), (6, 11, 2), (2, 13, 1), (4.5, 14, 1)):
    for q in range(n): d = rounded((cx + q * 1.0 + .5) / 8, (cy + .5) / 16, .118, .054, .012); m = ss(-1, 2, d); t += m * (-.105 + .05 * r.random()); h += bevel(d, 9) * 4
    if n > 1: d = rounded((cx + 1.0) / 8, (cy + 1.5) / 16, .118, .054, .012); t += ss(-1, 2, d) * -.075; h += bevel(d, 9) * 4
layer("brick", h, .30, t + (shapes(13) - .4) * .025)
layer("concrete", 0, .4, (shapes(21) - .4) * .030)
layer("asphalt", 0, .4, (shapes(31, 3.) - .4) * .036)
d, id_ = blocks(2, 2, .020, .020, 41); layer("slabs", bevel(d, 9) * 5, .30, (id_ - .5) * .030 + (shapes(42) - .4) * .015, 1 - ss(-2, 3, d))
# round tiles, one row over the other
nx, ny = 5, 5; row = np.floor(Y * ny); fy = Y * ny % 1; x = X * nx + (row % 2) * .5; fx = x % 1 - .5; id_ = np.random.default_rng(51).random((ny + 1, nx))[row.astype(int) % ny if False else row.astype(int) % ny, np.floor(x).astype(int) % nx]; edge = fy - .30 * (1 - np.sqrt(np.clip(1 - (fx * 1.92) ** 2, 0, 1))); layer("rooftiles", blur(np.where(edge > 0, 1 - fy * .55, .0) * 16 + np.sqrt(np.clip(1 - (fx * 1.7) ** 2, 0, 1)) * 5, 2.4), .26, (id_ - .5) * .07, blur(1 - ss(-.03, .06, edge), 1.2) * .9)
w = np.sin(2 * np.pi * (Y * 3 + .16 * np.sin(2 * np.pi * X) + .05 * np.sin(2 * np.pi * 2 * X + 1))); layer("sand", w * 5, .10, w * .012 + (shapes(61) - .4) * .024)
# grass: one green, soft lighter patches and a few tufts
t = np.zeros((N, N)); r = np.random.default_rng(71)
for q in range(15):
    cx, cy = r.uniform(0, 1, 2)
    for a, L in ((-.42, .040), (0., .056), (.42, .040)):
        for s in np.linspace(0, 1, 26): px, py = cx + np.sin(a) * L * s, cy + np.cos(a) * L * s; dd = np.hypot((X - px + .5) % 1 - .5, (Y - py + .5) % 1 - .5) * N; t = np.maximum(t, 1 - ss(3.4 * (1 - s) + .6, 3.4 * (1 - s) + 2.2, dd))
layer("grass", 0, .4, (shapes(72, 3.) - .4) * .050, t * .85)
nb = 6; x = X * nb; col = np.floor(x).astype(int); r = np.random.default_rng(81); off, id_ = r.random(nb)[col], r.random((nb, 2)); yy = (Y + off) % 1; half = (yy * 2).astype(int) % 2; ex, ey = np.minimum(x % 1, 1 - x % 1) / nb * N, np.minimum(yy * 2 % 1, 1 - yy * 2 % 1) / 2 * N; d = np.minimum(ex, ey); layer("planks", bevel(d - 1.5, 7) * 4, .30, (id_[col, half] - .5) * .13, 1 - ss(1., 3.6, d))
p = np.sin(2 * np.pi * X * 5); layer("ribs", np.sign(p) * np.abs(p) ** .6 * 9, .26, p * .030)
d, id_ = blocks(4, 4, .014, .014, 101); layer("tiles", bevel(d, 8) * 4, .28, (id_ - .5) * .035, 1 - ss(-1.5, 2.5, d))
ny = 4; fy = Y * ny % 1; layer("boards", blur(fy * -15, 1.6), .22, (.5 - fy) * .03, blur(ss(.945, .985, fy), 1.0) * .75)
t = np.zeros((N, N)); r = np.random.default_rng(121)
for q in range(22): cx, cy, rr = r.uniform(0, 1), r.uniform(0, 1), r.uniform(5, 12); dd = np.hypot(((X - cx + .5) % 1 - .5) * N, ((Y - cy + .5) % 1 - .5) * N * 1.15); t += (1 - ss(rr - 1.5, rr + 1.5, dd)) * r.choice((-1, 1)) * .055
layer("gravel", 0, .4, t + (shapes(122) - .4) * .030)
d, id_ = blocks(4, 6, .020, .034, 131, .5); layer("setts", bevel(d, 12) * 6, .30, (id_ - .5) * .060, 1 - ss(-2, 3, d))
v = np.abs(noise(141, 1, 3.2, 1.6)); layer("marble", 0, .1, -.060 * (1 - ss(.02, .22, v)))
def cells(seed, n):
    r = np.random.default_rng(seed); P = np.stack([(np.arange(n)[:, None] + .5 + .7 * r.uniform(-.5, .5, (n, n))) / n, (np.arange(n)[None] + .5 + .7 * r.uniform(-.5, .5, (n, n))) / n], -1); d1 = np.full((N, N), 9.); d2 = d1.copy(); iy, ix = np.floor(Y * n).astype(int), np.floor(X * n).astype(int)
    for a in (-2, -1, 0, 1, 2):
        for b in (-2, -1, 0, 1, 2): q = P[(iy + a) % n, (ix + b) % n]; dy = Y - q[..., 0]; dx = X - q[..., 1]; dy -= np.round(dy); dx -= np.round(dx); d = np.hypot(dy, dx) * n; c = d < d1; d2 = np.where(c, d1, np.minimum(d2, d)); d1 = np.where(c, d, d1)
    return d2 - d1
c = blur(cells(153, 5), 3); layer("water", noise(151, 1, 9, 1.5) * 11, .16, noise(155, 1, 4, 1.4) * .06, 1 - ss(.05, .20, c))
A = np.stack([(np.clip(q, 0, 1) * 255 + .5).astype(np.uint8) for _, q in LAY]); assert len(A) == 16; A.tofile(RAW + "/matter.rgba"); print("materials:", " ".join(n for n, _ in LAY))
if len(sys.argv) > 1:   # a picture of all of them, lit from the side
    from PIL import Image
    C = dict(plaster="#ffe2b8", brick="#d9694c", concrete="#cfcac0", asphalt="#7d8088", slabs="#ded5c4", rooftiles="#e2643f", sand="#f6e0ae", grass="#6cbf45", planks="#c99762", ribs="#9fc4d2", tiles="#e8f2f4", boards="#bfe3ee", gravel="#c9c1b2", setts="#e2cfae", marble="#f2ece2", water="#2fb8c4"); S_ = dict(slabs=.62, rooftiles=.52, planks=.50, tiles=.66, boards=.62, setts=.62); lin = lambda h: (np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.) ** 2; W = Image.new("RGB", (2048, 2048)); L = np.array([.55, .45, .70]); L = L / np.linalg.norm(L)
    for k, (n, q) in enumerate(LAY): nx, ny_ = q[..., 0] * 2 - 1, q[..., 1] * 2 - 1; nz = np.sqrt(np.maximum(0, 1 - nx * nx - ny_ * ny_)); c = lin(C[n]); c2 = c * S_.get(n, 1.) if n not in ("grass", "water") else c * 1.35 + .05; c = c * (1 - q[..., 3:]) + c2 * q[..., 3:]; c = c * (.5 + q[..., 2:3]) * (.30 + 1.0 * np.maximum(0, nx * L[0] + ny_ * L[1] + nz * L[2])[..., None]); W.paste(Image.fromarray((np.clip(np.sqrt(c), 0, 1) * 255).astype(np.uint8)[::-1]), ((k % 4) * N, (k // 4) * N))
    W.resize((1400, 1400), Image.LANCZOS).save("/tmp/matter.jpg", quality=90)
