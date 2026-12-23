"""The sounds of the speargun, the old stone and a scroll, all built from scratch. Run after make_sea_audio.py:  python tools/make_spear_audio.py"""
import numpy as np, wave, os, glob, json
from scipy.signal import butter, sosfilt
SR = 44100; OUT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/audio"; rng = np.random.default_rng(77)
T = lambda s: np.arange(int(s * SR)) / SR; nz = lambda n: rng.standard_normal(n)
def flt(a, kind, f): return sosfilt(butter(2, f, kind, fs=SR, output="sos"), a)
def save(n, a, peak):
    a = a / max(1e-9, np.abs(a).max()) * peak; k = int(.004 * SR); a[-k * 4:] *= np.linspace(1, 0, k * 4)
    with wave.open(f"{OUT}/{n}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(a, -1, 1) * 32767).astype("<i2").tobytes())
def drops(s, n, lo, hi, late=0.):   # single bubbles: short tones that rise
    o = np.zeros(int(s * SR))
    for _ in range(n):
        d = rng.uniform(.02, .07); t = T(d); f = rng.uniform(lo, hi); a = np.sin(2 * np.pi * (f * t + f * 1.6 * t * t)) * np.exp(-t / (d * .3)); i = int(rng.uniform(late, max(late + .01, s - d - .01)) * SR); o[i:i + len(a)] += a * rng.uniform(.3, 1.)
    return o
for i in range(2):   # rubber lets go, the shaft leaves, bubbles follow
    s = .75; t = T(s); f = 210 - 25 * i; tw = np.sin(2 * np.pi * (f * t - 70 * t * t) + 1.6 * np.sin(2 * np.pi * f * 2.02 * t) * np.exp(-t / .03)) * np.exp(-t / .055); wh = flt(nz(len(t)), "bandpass", (500, 2600)) * np.minimum(1, t / .012) * np.exp(-t / .11); th = np.sin(2 * np.pi * 78 * t) * np.exp(-t / .05)
    save(f"spear_fire_{i}", tw + .9 * wh + .9 * th + .30 * drops(s, 26, 500, 1700, .05) * np.exp(-t / .4), .62)
for i in range(3):   # a soft thump and a flutter of fins
    s = .55; t = T(s); th = np.sin(2 * np.pi * ((150 + 12 * i) * t - 90 * t * t)) * np.exp(-t / .045); sl = flt(nz(len(t)), "lowpass", 1500) * np.exp(-t / .03); fl = flt(nz(len(t)), "bandpass", (260, 1400)) * (np.sin(2 * np.pi * (24 + 3 * i) * t) > .1) * np.exp(-t / .16) * np.minimum(1, t / .05)
    save(f"spear_hit_{i}", th + .5 * sl + .45 * fl + .25 * drops(s, 10, 600, 1500, .05), .58)
s = 1.9; t = T(s); e = np.minimum(1, t / .15) * np.minimum(1, (s - t) / .5); g = flt(nz(len(t)), "lowpass", 110) * 5 + flt(nz(len(t)), "bandpass", (140, 620)) * .8 * (.6 + .4 * np.sin(2 * np.pi * 7.3 * t + 2 * np.sin(2 * np.pi * 1.3 * t))); hum = sum(np.sin(2 * np.pi * f * t) * a for f, a in ((98, .5), (147, .35), (196, .30), (294, .16))) * np.minimum(1, t / .8) * np.minimum(1, (s - t) / .7)
save("stone", g * e + .9 * hum, .60)
s = .50; t = T(s); cr = flt(nz(len(t)), "highpass", 1400) * (.25 + (flt(nz(len(t)), "lowpass", 60) * 40).clip(0, 1.4)) * np.sin(np.pi * t / s) ** .7; save("paper", cr + .3 * flt(nz(len(t)), "bandpass", (400, 1500)) * np.sin(np.pi * t / s) ** 2, .30)
[os.remove(f) for k in ("mole_hi", "mole_happy") for f in glob.glob(f"{OUT}/{k}_*.wav*")]
idx = {}
for f in glob.glob(OUT + "/*.wav"):
    n = os.path.basename(f)[:-4]; b = n.rsplit("_", 1); num = len(b) == 2 and b[1].isdigit(); k = b[0] if num else n; idx[k] = idx.get(k, 0) + 1 if num else 0
json.dump(idx, open(OUT + "/takes.json", "w"), indent=0, sort_keys=True); print(len(idx), [k for k in ("spear_fire", "spear_hit", "stone", "paper", "mole_hi") if k in idx])
