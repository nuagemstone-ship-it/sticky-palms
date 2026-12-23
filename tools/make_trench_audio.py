"""The sounds and the six songs of the Midnight Trench, all written and built from scratch here. Run last:  python tools/make_trench_audio.py  (needs ffmpeg for the songs)"""
import numpy as np, wave, os, glob, json, subprocess
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; OUT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/audio"; rng = np.random.default_rng(303)
T = lambda s, r=SR: np.arange(int(s * r)) / r; nz = lambda n: rng.standard_normal(n); TAU = 2 * np.pi
def flt(a, kind, f, r=SR): return sosfilt(butter(2, f, kind, fs=r, output="sos"), a)
def write(p, a, r=SR):
    with wave.open(p, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(r); w.writeframes((np.clip(a, -1, 1) * 32767).astype("<i2").tobytes())
def save(n, a, peak, r=SR):
    a = a / max(1e-9, np.abs(a).max()) * peak; k = int(.004 * r); a[-k * 4:] *= np.linspace(1, 0, k * 4); write(f"{OUT}/{n}.wav", a, r)
def room(a, secs, wet, dull=3200):   # a big soft echo
    n = int(secs * SR); ir = flt(nz(n), "lowpass", dull) * np.exp(-np.arange(n) / (n * .22)); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(a, ir)[:len(a)]; return a + wet * w
def sweep(fs, s):   # frequency moving through the points fs, smooth
    t = np.linspace(0, len(fs) - 1, int(s * SR)); i = np.minimum(t.astype(int), len(fs) - 2); u = t - i; u = u * u * (3 - 2 * u); f = np.array(fs, float); return f[i] * (1 - u) + f[i + 1] * u
def call(fs, s, breath=.05):
    f = sweep(fs, s); ph = TAU * np.cumsum(f) / SR; t = T(s)[:len(f)]; vib = .05 * np.sin(TAU * 5.1 * t); a = sum(np.sin(ph * k + vib * k * 3 + k) * g for k, g in ((1, 1.), (2, .42), (3, .20), (4, .08), (5, .04))); e = np.minimum(1, t / .35) * np.minimum(1, (s - t) / .7) * (.75 + .25 * np.sin(TAU * .9 * t + 1)); return (a + breath * flt(nz(len(a)), "bandpass", (200, 900)) * 4) * e
def pad_(a, s): return np.concatenate([a, np.zeros(int(s * SR))])
for i, (fs, s) in enumerate((((92, 150, 172, 128, 104), 2.8), ((180, 146, 210, 290, 240), 2.4), ((70, 82, 124, 118, 78), 3.2))): save(f"whale_{i}", room(pad_(call(fs, s), 1.6), 2.6, .8, 1400), .62)
s = .7; t = T(s); save("snap", np.sin(TAU * (260 * t - 330 * t * t)) * np.exp(-t / .05) + .9 * flt(nz(len(t)), "bandpass", (700, 4200)) * np.exp(-t / .03) + .5 * flt(nz(len(t)), "bandpass", (200, 900)) * np.exp(-t / .12), .62)
s = 1.7; t = T(s); f = 400.; v = 1 + .004 * np.sin(TAU * 5.4 * t) * np.minimum(1, t / .4); ph = TAU * f * np.cumsum(v) / SR; e = np.minimum(1, t / .025) * np.exp(-t / .55)   # a shell that sings: half bell, half voice
save("sing", room((np.sin(ph) + .34 * np.sin(2 * ph) * np.exp(-t / .3) + .22 * np.sin(3 * ph) * np.exp(-t / .2) + .16 * np.sin(5.02 * ph) * np.exp(-t / .07) + .10 * flt(nz(len(t)), "bandpass", (700, 1600)) * np.exp(-t / .3)) * e, 1.2, .35), .60)
def ambience(n, s, build):   # seamless: the end melts into the start
    r = 22050; x = 2.; a = build(T(s + x, r), r); k = int(x * r); u = np.linspace(0, 1, k); a[:k] = a[:k] * np.sqrt(u) + a[-k:] * np.sqrt(1 - u); a = a[:-k]; write(f"{OUT}/{n}.wav", a / np.abs(a).max() * .42, r)
def deep_(t, r):
    a = flt(nz(len(t)), "lowpass", 90, r) * 9 * (.7 + .3 * np.sin(TAU * t / 9)) + flt(nz(len(t)), "bandpass", (160, 420), r) * .35 * (.5 + .5 * np.sin(TAU * t / 6 + 1)); a += .55 * np.sin(TAU * 55 * t + .6 * np.sin(TAU * t / 9)) + .30 * np.sin(TAU * 82.6 * t) * (.5 + .5 * np.sin(TAU * t / 18))
    for at, f0, g in ((3., 190, .32), (9.5, 240, .22), (14., 160, .28)): u = t - at; m = (u > 0) & (u < 2.6); a[m] += g * np.sin(TAU * (f0 * u[m] + 16 * u[m] ** 2 - 7 * u[m] ** 3)) * np.sin(np.pi * u[m] / 2.6) ** 2
    return a
def glow_(t, r):
    a = flt(nz(len(t)), "lowpass", 130, r) * 4; [a.__iadd__(g * np.sin(TAU * f * t + p) * (.55 + .45 * np.sin(TAU * t * k / 18 + p))) for f, g, k, p in ((110, .6, 1, 0), (164.8, .4, 2, 1), (220, .28, 3, 2), (277.2, .20, 2, 3), (329.6, .16, 4, 4), (440, .10, 5, 5))]
    for _ in range(16): at = rng.uniform(0, t[-1] - 1.6); f = rng.choice([880, 987.8, 1108.7, 1318.5, 1661.2]); u = t - at; m = (u > 0) & (u < 1.5); a[m] += .10 * np.sin(TAU * f * u[m]) * np.exp(-u[m] / .4) * np.minimum(1, u[m] / .01)
    return a
ambience("amb_trench", 18., deep_); ambience("amb_hollow", 18., glow_)

# ---- songs: written as notes. A melody is "degree:beats"; degree 1 = the key note, 8 = an octave up, 0 = rest
MAJ = (0, 2, 4, 5, 7, 9, 11); DOR = (0, 2, 3, 5, 7, 9, 10); MIN = (0, 2, 3, 5, 7, 8, 10)
def hz(key, scale, d): d -= 1; return 440. * 2 ** ((key + scale[d % 7] + 12 * (d // 7) - 69) / 12)
def pluck(f, s, bright=1.): t = T(min(s * 1.6 + .5, 2.6)); return (np.sin(TAU * f * t) * np.exp(-t / .55) + .30 * bright * np.sin(TAU * f * 3.0 * t) * np.exp(-t / .10) + .16 * bright * np.sin(TAU * f * 5.4 * t) * np.exp(-t / .045)) * np.minimum(1, t / .003)
def mbox(f, s): t = T(2.2); return (np.sin(TAU * f * 2 * t) * np.exp(-t / .7) + .4 * np.sin(TAU * f * 4.01 * t) * np.exp(-t / .3) + .2 * np.sin(TAU * f * 8.2 * t) * np.exp(-t / .08)) * np.minimum(1, t / .002)
def harp(f, s): t = T(2.4); return sum(np.sin(TAU * f * k * t) * np.exp(-t * (1.6 + 1.3 * k)) / k ** 1.15 for k in range(1, 8)) * np.minimum(1, t / .002)
def flute(f, s): t = T(s * 1.02 + .12); e = np.minimum(1, t / .07) * np.minimum(1, (t[-1] - t) / .13); v = np.cumsum(1 + .006 * np.sin(TAU * 4.9 * t) * np.minimum(1, t / .35)) / SR; return (np.sin(TAU * f * v) + .20 * np.sin(TAU * 2 * f * v) + .07 * np.sin(TAU * 3 * f * v) + .045 * flt(nz(len(t)), "bandpass", (f, f * 2.4)) * 2) * e
def bow(f, s): t = T(s + .35); e = np.minimum(1, t / .22) * np.minimum(1, (t[-1] - t) / .35); v = np.cumsum(1 + .005 * np.sin(TAU * 4.4 * t)) / SR; return sum(np.sin(TAU * f * k * v) / k ** 1.5 for k in range(1, 9)) * e * .8
def warm(f, s): t = T(s + .8); e = np.minimum(1, t / .6) * np.minimum(1, (t[-1] - t) / .8); return sum(np.sin(TAU * f * d * t + p) + .30 * np.sin(TAU * 2 * f * d * t + p) for d, p in ((1., 0), (1.004, 1), (.996, 2))) * e / 3
def bass(f, s): t = T(s * .95 + .1); return (np.sin(TAU * f * t) + .3 * np.sin(TAU * 2 * f * t)) * np.minimum(1, t / .012) * np.exp(-t / (s * .9 + .2)) * np.minimum(1, (t[-1] - t) / .06)
def tick(k): t = T(.12); return flt(nz(len(t)), "highpass", 5200) * np.exp(-t / (.018 if k else .035))
def knock(): t = T(.25); return np.sin(TAU * (170 * t - 160 * t * t)) * np.exp(-t / .06)
def drop(): t = T(.10); f = rng.uniform(500, 1100); return np.sin(TAU * (f * t + f * 2.2 * t * t)) * np.exp(-t / .03)
def song(n, bpm, key, scale, per_bar, chords, tune, lead, arp, arp_steps, beat=(), pad=.20, low=.55, second=None, extra=None):
    q = 60 / bpm; notes = []; at = 0.
    for part in tune:
        for w in part.split(): d, b = w.split(":"); d = int(d); b = float(b); notes.append((at, d, b)); at += b
    bars = int(np.ceil(at / per_bar)); L = int((bars * per_bar * q + 3.) * SR); mix = np.zeros(L)
    def lay(a, when, g):
        i = int(max(0, when) * SR); m = min(len(a), L - i)
        if m > 0: mix[i:i + m] += a[:m] * g
    for b, d, l in notes:
        if d: lay(lead(hz(key, scale, d), l * q), b * q + rng.uniform(-.006, .006), .50 * rng.uniform(.88, 1.)); second and b >= at / 2 and lay(second(hz(key, scale, d + 2), l * q), b * q, .16)
    for b in range(bars):
        c = chords[b % len(chords)]; w = b * per_bar * q; tri = (c, c + 2, c + 4); [lay(warm(hz(key - 12, scale, d), per_bar * q), w, pad) for d in tri]; lay(bass(hz(key - 24, scale, c), per_bar * q * .55), w, low); lay(bass(hz(key - 24, scale, c + 4), per_bar * q * .35), w + q * per_bar * .62, low * .55)
        for k, s_ in enumerate(arp_steps): lay(arp(hz(key, scale, tri[s_ % 3] + 7 * (s_ // 3)), .3), w + k * per_bar * q / len(arp_steps), .15 * (1. if k % 2 == 0 else .75) * (1 if b >= 2 else .7))
        if b >= 2:
            for k, g in beat: lay(tick(k % 1 != 0) if g > 0 else knock(), w + k * q, abs(g))
        if rng.random() < .7: lay(drop(), w + rng.uniform(0, per_bar * q), .07)
    if extra is not None: extra(lay, q, bars, per_bar)
    mix = room(mix, 2.4, .42, 4200); mix = flt(mix, "highpass", 45); mix = np.tanh(mix / np.abs(mix).max() * 1.5) * .72; k = int(1.8 * SR); mix[-k:] *= np.linspace(1, 0, k) ** 1.5; p = f"/tmp/song_{n}.wav"; write(p, mix); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "3.5", f"{OUT}/song_{n}.ogg"], check=True); os.remove(p); print("song", n, round(L / SR, 1), "s", os.path.getsize(f"{OUT}/song_{n}.ogg") // 1024, "KB")
# 0 Low Tide: easy, sunny, thumb piano
A = "3:1 5:1 6:1.5 5:.5  3:1 2:1 1:2  6:1 8:1 9:1.5 8:.5  6:1 5:1 5:2"; B = "8:1.5 9:.5 10:1 8:1  6:1.5 8:.5 6:1 5:1  3:1 5:1 6:1 5:.5 3:.5  2:3 0:1"; C = "10:1 9:.5 8:.5 9:2  8:1 6:.5 5:.5 6:2  5:1 3:1 2:1 3:1  1:3 0:1"
song(0, 88, 60, MAJ, 4, (1, 6, 4, 5), ("0:8", A, B, A, C), pluck, pluck, (0, 1, 2, 3, 2, 1, 2, 1), ((0, -.35), (1, .10), (1.5, .06), (2, -.25), (3, .10), (3.5, .06)), second=flute)
# 1 Kelp Lullaby: a slow waltz for a music box
A = "5:2 3:1  5:2 3:1  6:1 5:1 3:1  2:3  4:2 2:1  4:2 2:1  5:1 4:1 2:1  3:3"; B = "8:2 7:1  6:2 5:1  4:1 5:1 6:1  5:3  6:2 5:1  4:2 3:1  2:1 3:1 2:1  1:3"
song(1, 104, 67, MAJ, 3, (1, 1, 4, 5, 2, 5, 5, 1), ("0:12", A, B, A, B), mbox, harp, (0, 1, 2), (), pad=.24, low=.40, second=warm)
# 2 Old Stones: a flute between the columns
A = "1:1.5 2:.5 3:1 5:1  4:1.5 3:.5 2:2  1:1 3:1 5:1 7:1  5:4"; B = "8:1.5 7:.5 5:1 4:1  5:1.5 4:.5 3:2  4:1 3:1 2:1 0:1  1:4"
song(2, 74, 62, DOR, 4, (1, 7, 4, 1), ("0:8", A, B, A, B), flute, harp, (0, 2, 3, 4, 3, 2), ((0, -.40), (2.5, -.22)), pad=.22, second=bow)
# 3 Whale Road: slow and wide, the whales sing along
A = "1:3 5:3 4:2  3:4 2:4  1:3 3:3 5:2  4:4 0:4"; B = "8:3 7:3 5:2  6:4 5:4  4:3 3:3 2:2  1:6 0:2"
def whales(lay, q, bars, per_bar): [lay(call(fs, s_, .02) * .5, at * q, .20) for fs, s_, at in (((165, 247, 220, 196), 3.2, 1), ((196, 247, 330, 247), 3., 17), ((147, 220, 196, 165), 3.4, 33), ((247, 330, 294, 247), 3., 49), ((165, 196, 247, 165), 3.6, 61))]
song(3, 66, 64, MIN, 4, (1, 1, 6, 7, 1, 3, 4, 5), (A, B, A, B), bow, harp, (0, 1, 2, 3, 4, 3, 2, 1), (), pad=.30, low=.60, extra=whales)
# 4 The Old Light: a wheel that turns and turns
A = "5:1 5:.5 6:.5 8:1 6:1  5:1 3:.5 5:.5 3:2  6:1 6:.5 8:.5 9:1 8:1  6:1 5:.5 6:.5 5:2"; B = "10:1 9:.5 8:.5 9:1 6:1  8:1.5 6:.5 5:2  4:1 5:.5 6:.5 8:1 5:1  3:1 2:1 1:2"
song(4, 108, 57, MAJ, 4, (1, 5, 6, 4), ("0:8", A, B, A, B, A), pluck, pluck, (0, 2, 3, 2, 1, 2, 3, 4), ((0, -.40), (.5, .06), (1, .09), (1.5, .06), (2, -.30), (2.5, .06), (3, .09), (3.5, .06)), pad=.18, second=mbox)
# 5 Five Shells: hop and clap
A = "1:.5 3:.5 5:.5 3:.5 6:1 5:1  5:.5 6:.5 8:.5 6:.5 5:2  3:.5 5:.5 6:.5 5:.5 3:1 2:1  1:.5 2:.5 3:.5 2:.5 1:2"; B = "8:.5 8:.5 9:1 8:.5 6:.5 5:1  6:.5 6:.5 8:1 6:.5 5:.5 3:1  5:.5 6:.5 5:.5 3:.5 2:.5 3:.5 5:1  1:1 1:1 1:2"
song(5, 118, 65, MAJ, 4, (1, 4, 6, 5), ("0:8", A, B, A, B, A), mbox, pluck, (0, 2, 1, 2, 0, 2, 1, 2), ((0, -.45), (1, .14), (1.75, -.20), (2, -.35), (3, .14), (3.5, .07)), pad=.14, low=.60, second=pluck)
idx = {}
for f in glob.glob(OUT + "/*.wav"):
    n = os.path.basename(f)[:-4]; b = n.rsplit("_", 1); num = len(b) == 2 and b[1].isdigit(); k = b[0] if num else n; idx[k] = idx.get(k, 0) + 1 if num else 0
json.dump(idx, open(OUT + "/takes.json", "w"), indent=0, sort_keys=True); print(len(idx), [k for k in ("whale", "snap", "sing", "amb_trench", "amb_hollow") if k in idx])
