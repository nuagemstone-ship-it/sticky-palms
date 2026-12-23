"""The sounds of the sea, all made from scratch: bubbles are thousands of tiny rising tones, bells and thumb pianos are struck bars, pads are slow choirs.
Adds to what tools/make_audio.py made.      python tools/make_sea_audio.py   (needs numpy, scipy)"""
import numpy as np, wave, os, glob, json
from scipy.signal import butter, sosfilt, fftconvolve, resample
SR = 44100; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/audio"; rng = np.random.default_rng(21); r = lambda a, b: rng.uniform(a, b)
flt = lambda a, f, kind, o=2: sosfilt(butter(o, f, kind, fs=SR, output="sos"), a); lp = lambda a, f, o=2: flt(a, f, "low", o); hp = lambda a, f, o=2: flt(a, f, "high", o); bp = lambda a, lo, hi, o=2: flt(a, (lo, hi), "band", o)
noise = lambda s: rng.normal(size=int(s * SR)); nz = lambda a, v: a / max(1e-9, np.abs(a).max()) * v; T = lambda s: np.arange(int(s * SR)) / SR
def put(o, a, t, v=1.): i = int(t * SR); k = min(len(a), len(o) - i); o[i:i + k] += a[:k] * v; return o
def wrap(o, a, t, v=1.):   # like put, but what runs over the end comes back at the start: seamless loops
    i = (int(t * SR) + np.arange(len(a))) % len(o); np.add.at(o, i, a * v); return o
def bar(f, s=1.6, bright=1.):   # a struck metal or wooden bar: thumb piano
    t = T(s); return (np.sin(2 * np.pi * f * t) * np.exp(-t / (.42 * s)) + .34 * bright * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / .10) + .12 * bright * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / .035) + .25 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t / .25)) * np.minimum(1, t / .003)
def bell(f, s=4.): t = T(s); return sum(v * np.sin(2 * np.pi * f * k * t + p) * np.exp(-t / d) for k, v, d, p in ((.5, .5, 1.6, 0), (1, 1., 1.4, .3), (1.19, .4, .9, 1.), (2, .5, .7, 2.), (2.74, .25, .4, .5), (4.1, .12, .2, 1.))) * np.minimum(1, t / .004)
def pad(freqs, s, att=2.2, dark=1500):   # a slow choir of slightly different voices
    t = T(s); o = np.zeros(len(t))
    for f in freqs:
        for d in (-.32, -.11, .13, .34): vib = 1 + .0016 * np.sin(2 * np.pi * r(.10, .22) * t + r(0, 6)); ph = 2 * np.pi * np.cumsum(f * (1 + d / 100) * vib) / SR; o += (np.sin(ph) + .35 * np.sin(2 * ph) + .14 * np.sin(3 * ph) + .06 * np.sin(4 * ph)) * r(.7, 1.)
    e = np.minimum(1, t / att) * np.minimum(1, (s - t) / att); return lp(o, dark) * np.sin(e * np.pi / 2) ** 2
def bubbles(s, rate, lo, hi):
    n = int(s * SR); o = np.zeros(n)
    for _ in range(int(s * rate)): f = np.exp(r(np.log(lo), np.log(hi))); d = r(.010, .05) * (900 / f) ** .4; k = int(d * 5 * SR); t = np.arange(k) / SR; a = np.sin(2 * np.pi * (f * t * (1 + r(.3, 2.2) * t / (d * 5)))) * np.exp(-t / d) * rng.random() ** 2.2; wrap(o, a * np.minimum(1, t / .0015), r(0, s - .01))
    return o
def room(a, secs=1.2, wet=.3, dark=3000, ring=False):
    t = T(secs); ir = lp(rng.normal(size=len(t)), dark) * np.exp(-t / (secs * .24)); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(a, ir)
    if ring: o = a.copy(); n = len(a); w2 = w[:n].copy(); w2[:len(w) - n] += w[n:]; return o + w2 * wet
    o = np.zeros(len(w)); o[:len(a)] = a; return o + w * wet
slow = lambda s, k, lo=.5: (lambda p: np.interp(T(s), np.linspace(0, s, k + 1), np.r_[p, p[0]]))(rng.uniform(lo, 1, k))
def save(n, a, loud=.21, half=False):
    w = int(.030 * SR); e = np.sqrt(np.convolve(a * a, np.ones(w) / w, "same").max()); a = .86 * np.tanh(a / max(e, 1e-9) * loud / .86); i = np.flatnonzero(np.abs(a) > .003); a = a[:i[-1] + 300]; k = min(len(a) // 4, int(.03 * SR)); a[-k:] *= np.linspace(1, 0, k); out(n, a, SR)
def out(n, a, sr):
    with wave.open(f"{OUT}/{n}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((np.clip(a, -1, 1) * 32767).astype("<i2").tobytes())
loop = lambda n, a, peak: out(n, resample(nz(a, peak), len(a) // 2), SR // 2)
hz = lambda k: 220. * 2 ** (k / 12)      # half steps above the low A
# ---- finding things
t = T(.13); save("beep", (np.sin(2 * np.pi * 620 * t) + .3 * np.sin(2 * np.pi * 1240 * t)) * np.exp(-t / .030) * np.minimum(1, t / .004), .15)
for i in range(4): s = .34; n_ = noise(s); e = np.exp(-T(s) / .07) * np.minimum(1, T(s) / .012); save(f"dig_{i}", lp(n_, 1500 + 300 * i) * e + .35 * bp(noise(s), 1800, 5200) * e * (rng.random(len(e)) > .5) + .8 * lp(noise(s), 160) * np.exp(-T(s) / .05), .20)
for i in range(3): save(f"bubbles_{i}", nz(bubbles(1.3, 70 + 30 * i, 240, 1500) * np.exp(-T(1.3) / .45), 1), .16)
def tune(notes, step, s=1.8, v=1., b=1.): o = np.zeros(int((step * len(notes) + s + .2) * SR)); [put(o, bar(hz(k), s, b), i * step, v * (1 + .06 * i)) for i, k in enumerate(notes)]; return o
save("found", room(tune((12, 16, 19, 24), .085), 1.3, .30)); save("discover", room(tune((7, 14, 19), .22, 2.6, 1., .7) + 0, 2.2, .45, 2600), .15); save("chest", room(tune((0, 7, 12, 16, 19, 24, 28), .075, 2.2), 1.8, .40), .22)
o = np.zeros(int(6 * SR)); [put(o, bell(hz(k), 4.), t_, v) for k, t_, v in ((-12, 0, 1.), (0, .06, .7), (7, .30, .5), (12, .55, .45), (19, .85, .3))]; save("heart", room(o + .35 * np.r_[pad([hz(0), hz(7), hz(12)], 5., 1.2), np.zeros(SR)], 2.6, .5, 2600), .22)
for i in range(3): s = .3; save(f"clam_{i}", lp(noise(s), 420) * np.exp(-T(s) / .04) + .5 * np.sin(2 * np.pi * (150 - 20 * i) * T(s)) * np.exp(-T(s) / .05), .18)
for i in range(2):   # wood that sticks and slips
    s = .5; f = np.interp(T(s), (0, .2, .5), (70 + 20 * i, 120, 82)); ph = np.cumsum(f * (1 + .25 * lp(noise(s), 30) / .02 * .02)) / SR; save(f"creak_{i}", bp(((ph % 1) < .08).astype(float) - .08, 380, 2600) * np.sin(np.pi * np.minimum(1, T(s) / s)) ** .6, .10)
s = 8.; e = np.minimum(1, T(s) / .6) * np.minimum(1, (s - T(s)) / 1.4); g = lp(noise(s), 90) * 3. * slow(s, 40, .4) + bp(noise(s), 120, 520) * .5 * slow(s, 70, .1); g *= e; [put(g, lp(noise(.5), 260) * np.exp(-T(.5) / .08) * 1.6, t_) for t_ in np.arange(.1, 7., .34) + rng.uniform(-.05, .05, 21)]; put(g, lp(noise(1.), 120) * np.exp(-T(1.) / .25) * 5., 6.9); save("gate", room(g, 1.6, .35, 1200), .30)
s = 4.; t = T(s); m = np.sin(2 * np.pi * 88 * t) + .5 * np.sin(2 * np.pi * 176 * t + .4 * np.sin(2 * np.pi * 22 * t)) + .22 * np.sin(2 * np.pi * 264 * t); loop("loop_scooter", nz(lp(m, 900), .7) * (1 + .12 * np.sin(2 * np.pi * 22 * t)) + nz(bubbles(s, 160, 260, 900), .35) + nz(lp(noise(s), 700), .10), .7)
# ---- the sea around you: soft waves above, bubbles, and slow music that never gets in the way
def sea(name, s, chords, scale, plucks, waves, bub, dark, peak=.62, whale=0):
    o = np.zeros(int(s * SR)); step = s / len(chords); [wrap(o, pad([hz(k) for k in c], step + 4.5, 2.6, dark), i * step - 2.2 + s) for i, c in enumerate(chords)]; o = nz(o, .50); p = np.zeros(len(o))
    for i in range(plucks):   # a thumb piano, now and then: two or three notes, then silence
        t0 = (i + .5 * rng.random()) * s / plucks; k = int(rng.integers(len(scale)))
        for j in range(int(rng.integers(2, 5))): wrap(p, bar(hz(scale[k]), 2.2, .5), t0 + j * .36, .5 + .5 * rng.random()); k = int(np.clip(k + rng.integers(-2, 3), 0, len(scale) - 1))
    if plucks: o += nz(room(p, 2.6, .6, 2400, True), .36)
    for i in range(whale):    # something very large, very far away
        d = r(2.6, 4.); t = T(d); f0, f1, f2 = r(90, 140), r(170, 250), r(80, 130); f = np.interp(t, (0, d * .4, d), (f0, f1, f2)); ph = 2 * np.pi * np.cumsum(f) / SR; a = (np.sin(ph) + .4 * np.sin(2 * ph) + .2 * np.sin(3 * ph)) * np.sin(np.pi * t / d) ** 1.4; wrap(o, room(a, 3.4, 1.2, 900)[:int(6.5 * SR)], (i + r(.1, .7)) * s / whale, .085)
    return loop(name, o + nz(lp(noise(s), 420) * slow(s, int(s / 2.6), .1), waves) + (nz(bubbles(s, bub, 220, 1100) * slow(s, 24, .05), .16) if bub else 0), peak)
MAJ = (0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24); MIN = (0, 3, 5, 7, 10, 12, 15, 17, 19, 22, 24)
sea("amb_reef", 32., ((-12, -5, 0, 4), (-15, -3, 0, 7), (-19, -7, -3, 5), (-17, -5, 2, 7)), MAJ, 7, .22, 16, 1500); sea("amb_kelp", 32., ((-10, -3, 2, 5), (-14, -2, 2, 7), (-15, -3, 0, 5), (-12, -5, 0, 5)), (2, 5, 7, 9, 12, 14, 17, 19, 21), 5, .24, 22, 1200)
sea("amb_wreck", 32., ((-15, -8, 0, 4), (-19, -12, -3, 0), (-22, -10, -5, 2), (-17, -10, -5, -1)), (0, 3, 5, 7, 10, 12), 3, .26, 12, 950, whale=3); sea("amb_ruins", 32., ((-12, -5, 0, 3), (-16, -4, 0, 3), (-14, -2, 3, 5), (-17, -5, 2, 7)), MIN, 6, .22, 10, 1300, whale=2); sea("amb_heart", 32., ((-12, 0, 7, 14), (-16, -4, 8, 12), (-9, 3, 7, 15), (-14, -2, 7, 10)), (0, 2, 3, 7, 12, 14, 15, 19, 24), 9, .12, 6, 2000)
names = [os.path.basename(f)[:-4] for f in glob.glob(OUT + "/*.wav")]; idx = {}
for n in names: b = n.rsplit("_", 1); idx[b[0] if b[1:] and b[1].isdigit() else n] = idx.get(b[0], 0) + 1 if b[1:] and b[1].isdigit() else 0
json.dump(idx, open(OUT + "/takes.json", "w"), indent=0, sort_keys=True); print("sounds:", len(names), "%.1f MB" % (sum(os.path.getsize(f) for f in glob.glob(OUT + "/*.wav")) / 1e6))
