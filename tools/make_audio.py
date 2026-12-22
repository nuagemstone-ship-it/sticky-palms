"""Mixes the game's sounds from real recordings by Kenney (kenney.nl, public domain / CC0), layered so every hit has a body,
a texture and a tail, with several takes each so nothing sounds like a machine gun. Water, wind and fire are built from noise and bubbles.
    python tools/make_audio.py <folder with the Kenney packs>      (needs numpy, scipy, ffmpeg)"""
import numpy as np, subprocess, sys, os, glob, wave
from scipy.signal import butter, sosfilt, fftconvolve, resample
SR = 44100; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/audio"; SRC = sys.argv[1] if len(sys.argv) > 1 else "/tmp/snd"
rng = np.random.default_rng(12); os.makedirs(OUT, exist_ok=True); [os.remove(f) for f in glob.glob(OUT + "/*.wav")]
FILES = {os.path.splitext(os.path.basename(p))[0]: p for e in ("ogg", "wav") for p in glob.glob(f"{SRC}/**/*.{e}", recursive=True)}; CACHE = {}
def rec(n):   # one recording, mono, trimmed, peak 1
    if n not in CACHE:
        a = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", FILES[n], "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, "<f4").astype(float); a = a / max(1e-9, np.abs(a).max()); i = np.flatnonzero(np.abs(a) > .012); CACHE[n] = a[max(0, i[0] - 40):i[-1] + 400] if len(i) else a
    return CACHE[n]
def lp(a, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), a)
def hp(a, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), a)
def bp(a, lo, hi, o=2): return sosfilt(butter(o, (lo, hi), "band", fs=SR, output="sos"), a)
def pit(a, k): n = max(8, int(len(a) / k)); return np.interp(np.linspace(0, len(a) - 1, n), np.arange(len(a)), a)   # k > 1 = higher
def env(a, att=.001, rel=.05, hold=None):
    n = len(a) if hold is None else min(len(a), int(hold * SR)); a = a[:n].copy(); k = int(att * SR) + 1; a[:k] *= np.linspace(0, 1, k); r = min(n, int(rel * SR)); a[-r:] *= np.linspace(1, 0, r) ** 1.5; return a
def dec(a, t): return a * np.exp(-np.arange(len(a)) / (t * SR))
def mix(*L):   # (sound, volume, start in seconds)
    n = max(int(s * SR) + len(a) for a, v, s in L); o = np.zeros(n)
    for a, v, s in L: i = int(s * SR); o[i:i + len(a)] += a * v
    return o
def warm(a, drive=1.6): return np.tanh(a / max(1e-9, np.abs(a).max()) * drive) / np.tanh(drive)   # soft glue, no harsh peaks
def room(a, secs=.35, wet=.12, dark=3200): t = np.arange(int(secs * SR)); ir = rng.normal(size=len(t)) * np.exp(-t / (secs * .28 * SR)); ir = lp(ir, dark); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(a, ir); o = np.zeros(len(w)); o[:len(a)] += a; return o + w * wet
def tame(a, loud=.21):
    """Nothing may hurt your ears: too much hiss gets rolled off, clicks are rounded, and everything ends up equally loud."""
    F = np.abs(np.fft.rfft(a)) ** 2; fr = np.fft.rfftfreq(len(a), 1 / SR); hf = F[fr > 5200].sum() / F.sum()
    if hf > .10: k = min(1., (hf - .10) / .35); a = a * (1 - k) + lp(a, 4600, 1) * k
    a = lp(a, 10500, 2); w = int(.030 * SR); e = np.sqrt(np.convolve(a * a, np.ones(w) / w, "same").max()) if len(a) > w else np.sqrt((a * a).mean()); a = a / max(e, 1e-9) * loud; return .86 * np.tanh(a / .86)
def save(n, a, peak=None, tail=.02):
    a = tame(np.asarray(a, float)); peak = min(.86, np.abs(a).max()) if peak is None else peak; a = a - a.mean() if len(a) > SR else a; i = np.flatnonzero(np.abs(a) > .004 * np.abs(a).max()); a = a[:i[-1] + 200]; a = env(a, .0008, min(tail, len(a) / SR * .3)); a = a / np.abs(a).max() * peak
    with wave.open(f"{OUT}/{n}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((a * 32767).astype("<i2").tobytes())
def takes(n, k, fn, **kw): [save(f"{n}_{i}", fn(i), **kw) for i in range(k)]
R = lambda f, i, k=5, z=3: rec(f"{f}_{i % k:0{z}d}"); r = lambda a, b: rng.uniform(a, b)
# ---- small helpers ----
thump = lambda i, k=.62: dec(lp(pit(R("impactPunch_heavy", i), k), 420), .09)
takes("break_glass", 3, lambda i: room(warm(mix((R("impactGlass_heavy", i), 1., 0), (dec(R("impactGlass_medium", i + 1), .22), .6, .03), *[(dec(pit(R("impactGlass_light", rng.integers(5)), r(1.0, 1.9)), .09), r(.14, .36), .05 + .5 * (j / 11) ** 1.2) for j in range(11)]), 1.6), .5, .14, 6000))
# ---- hands and feet ----
def step(src, lo, i, v=.8): return mix((lp(R("impactSoft_medium", i), 1100), v, 0), (R(src, i), lo, 0), (thump(i, .8), .25, 0))
takes("step_hard", 5, lambda i: step("footstep_concrete", .75, i)); takes("step_grass", 5, lambda i: step("footstep_grass", .9, i, .55)); takes("step_sand", 5, lambda i: lp(step("footstep_snow", 1., i, .5), 3600)); takes("step_wood", 5, lambda i: step("footstep_wood", .85, i, .5))
takes("grab", 4, lambda i: mix((dec(pit(R("footstep_concrete", i), 1.3), .07), .8, 0), (lp(R("impactSoft_medium", i), 1800), .7, 0), (hp(rec(f"cloth{i % 4 + 1}")[:int(.16 * SR)], 500), .25, .01)))
# ---- things you carry ----
takes("bag_in", 4, lambda i: mix((env(rec(f"cloth{i % 4 + 1}"), .004, .08, .22), .55, 0), (lp(R("impactSoft_medium", i), 1500), .9, .03), (dec(pit(rec(f"die-throw-{i % 4 + 1}"), .85), .06), .45, .05), (rec(f"handleSmallLeather{'2' if i % 2 else ''}")[:int(.25 * SR)], .30, .02))) if "handleSmallLeather" in FILES else None
takes("clack", 5, lambda i: mix((dec(pit(R("impactMining", i), 1.45), .045), .7, 0), (dec(pit(rec(f"die-throw-{i % 4 + 1}"), r(.7, .9)), .07), .6, .002))); takes("pick_up", 3, lambda i: mix((dec(pit(R("impactMining", i), 1.2), .05), .5, 0), (lp(R("impactSoft_medium", i), 2200), .8, 0)))
LE = [n for n in ("handleSmallLeather", "handleSmallLeather2", "dropLeather", "beltHandle1", "beltHandle2", "clothBelt", "clothBelt2") if n in FILES]; takes("leather", 4, lambda i: mix((env(rec(LE[i % len(LE)]), .002, .1, .5), .9, 0), (env(rec(f"cloth{i % 4 + 1}"), .004, .1, .35), .4, .02)))
takes("tool_out", 3, lambda i: mix((env(rec(f"drawKnife{i + 1}"), .002, .12, .42), .55, 0), (rec("beltHandle1" if "beltHandle1" in FILES else LE[0]), .5, 0), (R("impactWood_light", i), .5, .10))); takes("tool_away", 3, lambda i: mix((R("impactWood_light", i + 1), .6, 0), (rec("metalLatch"), .35, .05), (env(rec(LE[-1]), .002, .1, .3), .5, .01))); takes("tool_grab", 3, lambda i: mix((R("impactWood_medium", i), .8, 0), (lp(R("impactSoft_medium", i), 2000), .6, 0)))
takes("thud_soft", 3, lambda i: mix((lp(R("impactSoft_heavy", i), 1400), 1., 0), (env(rec(f"cloth{i + 1}"), .002, .1, .3), .35, .01))); takes("thud_metal", 4, lambda i: mix((R("impactPlank_medium", i), .8, 0), (dec(R("impactMetal_medium", i), .12), .42, .003), (dec(R("impactMining", i), .05), .3, 0)))
# ---- money and buttons ----
chip = lambda i: rec(["chip-lay-1", "chip-lay-2", "chip-lay-3", "chips-collide-1", "chips-collide-2"][i % 5]); coins = lambda i: rec("handleCoins" if i % 2 == 0 else "handleCoins2")
takes("coin", 3, lambda i: lp(env(coins(i), .001, .15, .6), 5200)); takes("coin_drop", 4, lambda i: lp(mix((chip(i + 1), 1., 0), (dec(pit(R("impactMetal_light", i), 1.3), .05), .2, 0)), 4800))
wood = lambda semis, i=0: dec(pit(R("impactWood_light", i), 2 ** (semis / 12)), .13); note = lambda semis: mix((wood(semis), .8, 0), (dec(pit(R("impactGlass_light", 1), .7 * 2 ** (semis / 12)), .14), .20, 0))
save("no", mix((dec(pit(R("impactWood_medium", 0), .80), .07), 1., 0), (dec(pit(R("impactWood_medium", 1), .68), .09), 1., .13))); takes("click", 3, lambda i: mix((rec(f"switch{[2, 7, 12][i]}") if f"switch{[2, 7, 12][i]}" in FILES else rec("metalClick"), .7, 0), (dec(pit(R("impactPlank_medium", i), 1.3), .04), .7, 0), (dec(lp(R("impactSoft_medium", i), 1500), .05), .6, 0)))
# ---- things flying through the air, and the trampolines ----
noise = lambda s: rng.normal(size=int(s * SR)); sweep = lambda a, f0, f1, q=.5: sum(bp(a, f0 * (f1 / f0) ** (j / 7) * (1 - q * .4), f0 * (f1 / f0) ** (j / 7) * (1 + q * .5)) * np.exp(-((np.linspace(0, 1, len(a)) - j / 7) / .11) ** 2) for j in range(8))
takes("whoosh", 3, lambda i: sweep(noise(.42), 380 + 80 * i, 1500, .8) * np.sin(np.linspace(0, np.pi, int(.42 * SR))) ** 2)
def springy(i):   # tight canvas and a ring of steel springs
    t = np.arange(int(.75 * SR)) / SR; k = 1 + .05 * i; ring = sum(a * np.sin(2 * np.pi * f * k * (t + .010 * (1 - np.exp(-t * 14)))) * np.exp(-t / d) for f, a, d in ((104, 1., .20), (171, .55, .15), (263, .34, .11), (418, .20, .08), (655, .10, .05))); return warm(mix((lp(R("impactSoft_heavy", i), 620), 1., 0), (ring * np.minimum(1, t / .012), .55, .010), (env(rec(f"cloth{i + 1}"), .002, .1, .25), .25, .0)), 1.5)
takes("bounce", 3, springy)
# ---- water: thousands of tiny bubbles, each a short rising tone, which is what water really is ----
def bubbles(secs, rate, lo, hi, loud=1., loop=False):
    n = int(secs * SR); o = np.zeros(n + SR); m = int(secs * rate)
    for _ in range(m):
        f = np.exp(r(np.log(lo), np.log(hi))); d = r(.010, .05) * (900 / f) ** .4; k = int(d * 5 * SR); t = np.arange(k) / SR; a = np.sin(2 * np.pi * (f * t * (1 + r(.3, 2.2) * t / (d * 5)))) * np.exp(-t / d) * rng.random() ** 2.2; s = rng.integers(0, n); o[s:s + k] += a * np.minimum(1, t / .0015)
    if loop: o[:SR] += o[n:n + SR]
    return o[:n] * loud
splash_n = lambda s, t: bp(noise(s), 350, 5200) * np.exp(-np.linspace(0, s, int(s * SR)) / t); takes("splash", 3, lambda i: warm(mix((splash_n(.9, .16), .16, 0), (lp(R("impactSoft_heavy", i), 600), .8, 0), (dec(bubbles(1.1, 420, 380, 2600), .4), .42, .03), (dec(bubbles(1.2, 90, 160, 700), .5), .7, .08)), 1.5)); takes("paddle", 4, lambda i: mix((splash_n(.4, .10) * np.sin(np.linspace(0, np.pi, int(.4 * SR))), .10, 0), (bubbles(.42, 260, 300, 1700) * np.sin(np.linspace(0, np.pi, int(.42 * SR))), .5, 0)))
def loop(a, x=.6):   # crossfade the ends so it repeats without a seam
    k = int(x * SR); f = np.sqrt(np.linspace(0, 1, k)); b = a[:-k].copy(); b[:k] = a[:k] * f + a[-k:] * f[::-1]; return b
def savel(n, a, peak): a = np.asarray(a); a = a / np.abs(a).max() * peak; w = wave.open(f"{OUT}/{n}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050); w.writeframes((resample(a, len(a) // 2) * 32767).clip(-32767, 32767).astype("<i2").tobytes()); w.close()
slow = lambda s, k, lo=.6: np.interp(np.arange(int(s * SR)), np.linspace(0, s * SR, k), rng.uniform(lo, 1, k)); wind = lambda s, lo, hi: bp(noise(s), lo, hi) * slow(s, int(s * 1.2), .25)
# ---- the storm drains: a low hum, running water, drops with a short concrete echo ----
def hall(a, secs, dark): t = np.arange(int(secs * SR)); ir = lp(rng.normal(size=len(t)), dark) * np.exp(-t / (secs * .22 * SR)); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(a, ir); n = len(a); o = a * .35 + w[:n]; k = min(n, len(w) - n); o[:k] += w[n:n + k]; return o
def drips(s, num, lo, hi, dark=2600, echo=2.6):
    o = np.zeros(int(s * SR))
    for t in rng.uniform(0, s - .6, num): f = r(lo, hi); k = int(.22 * SR); q = np.arange(k) / SR; d = np.sin(2 * np.pi * f * q * (1 + 1.6 * q)) * np.exp(-q / r(.012, .035)); i = int(t * SR); o[i:i + k] += d * r(.3, 1.)
    return hall(o, echo, dark)
nz = lambda a, v: a / max(1e-9, np.abs(a).max()) * v
savel("amb_drain", loop(nz(bubbles(16, 420, 420, 2400) * slow(16, 24, .5), .34) + nz(lp(noise(16), 105), .40) + nz(np.sin(2 * np.pi * 50 * np.arange(16 * SR) / SR) * slow(16, 9, .7), .06) + nz(drips(16, 7, 700, 1500, 2200, 1.1), .20) + nz(bp(noise(16), 180, 700) * slow(16, 14, .3), .10)), .75)
# ---- the air of the city: far traffic, birds, waves, crickets ----
def put(o, a, t, v=1.): i = int(t * SR); k = min(len(a), len(o) - i); o[i:i + k] += a[:k] * v
def glide(f, amp, harm=(1., .5, .25)): ph = 2 * np.pi * np.cumsum(f) / SR; return sum(h * np.sin(ph * (k + 1)) for k, h in enumerate(harm)) * amp
def gull(k=1.): n = int(.34 * SR / k); t = np.linspace(0, 1, n); return glide((900 + 620 * np.sin(np.pi * t ** .7) - 180 * t) * k, np.sin(np.pi * t) ** .6 * (1 + .25 * np.sin(2 * np.pi * 38 * t)), (1., .75, .5, .3))
def gulls(s, num):
    o = np.zeros(int(s * SR))
    for t in rng.uniform(0, s - 2.4, num): k = r(.85, 1.15); v = r(.3, 1.); [put(o, gull(k * (1 - .02 * j)), t + .42 * j / k, v * (.9 ** j)) for j in range(int(rng.integers(2, 6)))]
    return hall(lp(o, 4200), 1.6, 3000)
def birds(s, num):
    o = np.zeros(int(s * SR))
    for t in rng.uniform(0, s - 1.2, num):
        f0, f1, v, m = r(2100, 3400), r(1700, 3800), r(.2, 1.), int(rng.integers(2, 7)); [put(o, (lambda n: glide(np.linspace(f0, f1, n) + 260 * np.sin(np.linspace(0, r(6, 20), n)), np.sin(np.linspace(0, np.pi, n)) ** 1.4, (1., .15)))(int(r(.05, .11) * SR)), t + .13 * j, v) for j in range(m)]
    return hall(lp(o, 5200), 1.0, 4200)
def passing(s, num):   # cars far away
    o = np.zeros(int(s * SR))
    for t in rng.uniform(0, s - 4.5, num): n = int(r(3., 4.4) * SR); e = np.sin(np.linspace(0, np.pi, n)) ** 2.4; put(o, (bp(noise(n / SR)[:n], 180, 900) + .8 * lp(noise(n / SR)[:n], 160)) * e, t, r(.4, 1.))
    return o
def waves(s, every):
    o = lp(noise(s), 900) * .10; k = int(s / every)
    for i in range(k): n = int(every * 1.25 * SR); t = np.linspace(0, 1, n); e = np.where(t < .35, (t / .35) ** 2.2, np.exp(-(t - .35) * 4.2)); a = bp(noise(n / SR)[:n], 220, 3000) * e + lp(noise(n / SR)[:n], 260) * e * 1.6; i0 = int(i * every * SR); m = min(n, len(o) - i0); o[i0:i0 + m] += a[:m] * r(.75, 1.)
    return o
def crickets(s):
    o = np.zeros(int(s * SR)); tt = np.arange(len(o)) / SR
    for f, p, v in ((3300, .62, .5), (3650, .81, .35), (2950, 1.13, .3)): o += np.sin(2 * np.pi * f * tt) * np.clip(np.sin(2 * np.pi * 26 * tt), 0, 1) * (((tt + f * .001) % p) < p * .42) * v * slow(s, 9, .2)
    return hall(o, .8, 5000)
hum = lambda s: nz(lp(noise(s), 150), .5) + nz(bp(noise(s), 150, 520) * slow(s, 12, .35), .22)
savel("amb_street", loop(hum(18) * .8 + nz(passing(18, 5), .34) + nz(birds(18, 9), .16) + nz(wind(18, 500, 1500), .06)), .72); savel("amb_street_night", loop(hum(18) * .7 + nz(passing(18, 3), .28) + nz(crickets(18), .10)), .70)
savel("amb_beach", loop(nz(waves(18, 6.), .62) + nz(gulls(18, 4), .22) + hum(18) * .15), .75); savel("amb_beach_night", loop(nz(waves(18, 6.), .60) + nz(crickets(18), .06) + hum(18) * .15), .72); savel("amb_room", loop(nz(lp(noise(12), 110), .45) + nz(np.sin(2 * np.pi * 100 * np.arange(12 * SR) / SR) * slow(12, 9, .7), .05) + nz(waves(12, 6.), .06)), .40)
save("morning", room(mix((note(0), .8, 0), (note(4), .8, .22), (note(7), .9, .44), (note(12), 1., .66), (birds(1.6, 3), .4, .5)), .8, .2), tail=.3); save("evening", room(mix((note(12), .8, 0), (note(7), .8, .24), (note(3), .9, .48), (note(0), 1., .74)), .9, .22), tail=.3)
import json; TK = {}; [TK.__setitem__(n.rsplit("_", 1)[0] if n.rsplit("_", 1)[-1].isdigit() else n, TK.get(n.rsplit("_", 1)[0], 0) + 1 if n.rsplit("_", 1)[-1].isdigit() else 0) for n in (os.path.splitext(os.path.basename(p))[0] for p in sorted(glob.glob(OUT + "/*.wav")))]; json.dump(TK, open(OUT + "/takes.json", "w")); print(len(TK), "sounds", sum(os.path.getsize(p) for p in glob.glob(OUT + "/*.wav")) // 1024, "KB")
