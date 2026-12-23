"""Every sound of the game, made from scratch: noise, resonances and rooms. Writes .mdl/audio/*.wav,
tools/import_audio.gd turns them into audio/*.res."""
import os
import numpy as np
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve, lfilter
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".mdl", "audio")
os.makedirs(OUT, exist_ok=True)
R = np.random.default_rng(11)


def T(s): return np.arange(int(SR * s)) / SR
def noise(s): return R.normal(0, 1, int(SR * s))
def bp(x, lo, hi, n=2): return sosfilt(butter(n, [max(lo, 15) / (SR / 2), min(hi, 21500) / (SR / 2)], "band", output="sos"), x)
def lp(x, f, n=2): return sosfilt(butter(n, min(f, 21500) / (SR / 2), "low", output="sos"), x)
def hp(x, f, n=2): return sosfilt(butter(n, f / (SR / 2), "high", output="sos"), x)
def env(n, a, d, p=1.0):
    """fast attack a, then falls to -60 dB in d seconds."""
    t = np.arange(n) / SR
    return np.minimum(t / max(a, 1e-5), 1.0) * np.exp(-6.9 * (np.maximum(t - a, 0) / d) ** p)
def sat(x, k): return np.tanh(x * k) / np.tanh(k)
def fit(x, n):
    y = np.zeros(n); m = min(n, len(x)); y[:m] = x[:m]; return y
def mix(*p):
    n = max(len(a) + int(o * SR) for a, o, g in p); y = np.zeros(n)
    for a, o, g in p:
        i = int(o * SR); y[i:i + len(a)] += a * g
    return y
def ring(freqs, decs, s, amps=None, bend=0.0):
    t = T(s); y = np.zeros(len(t))
    for i, (f, d) in enumerate(zip(freqs, decs)):
        y += (amps[i] if amps is not None else 1.0) * np.sin(2 * np.pi * f * (t - bend * t * t) + R.uniform(0, 6.28)) * np.exp(-t * 6.9 / d)
    return y
def body(f0, f1, s, d, drop=0.03):
    """A thump: a low tone that falls quickly."""
    t = T(s); f = f1 + (f0 - f1) * np.exp(-t / drop)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(t), 0.0015, d)
def click(f, q, s=0.02):
    n = noise(s); return bp(n, f / q, f * q) * env(len(n), 0.0003, s * 0.8)
def room(x, s, dark, wet, pre=0.0):
    ir = noise(s) * env(int(SR * s), 0.001, s) ; ir = lp(ir, dark); ir /= np.sqrt((ir ** 2).sum())
    w = fftconvolve(x, ir); return mix((x, 0, 1.0), (w, pre, wet))
def heard(x):
    """How loud the small speakers of a headset play this (loudest 50 ms, dB): they do almost nothing under 200 Hz."""
    y = hp(x, 200, 3); w = int(SR * 0.05); y = np.pad(y, (0, w))
    return 20 * np.log10(np.sqrt(np.convolve(y ** 2, np.ones(w) / w, "valid").max()) + 1e-9)
def punch(x, want):
    """Deep thumps get overtones in the range small speakers can play, so the weight is still heard on them."""
    x = x / np.abs(x).max()
    if heard(x * 0.9) >= want:
        return x
    deep = lp(x, 170, 2); deep = deep / (np.abs(deep).max() + 1e-9)
    over = np.tanh(deep * 5.0) - 0.45 * np.abs(np.tanh(deep * 3.0))          # odd and even overtones
    over = bp(over, 190, 900, 2)
    more = bp(x, 190, 2600, 2)
    over = over / (np.abs(over).max() + 1e-9) + 0.8 * more / (np.abs(more).max() + 1e-9)
    best = x
    for g in np.linspace(0.1, 2.4, 24):
        y = np.tanh((x * 0.8 + over * g) * 1.25); y = y / np.abs(y).max(); best = y
        if heard(y * 0.9) >= want:
            break
    return best
WANT = {"shot_shotgun": -9.0, "shot_rifle": -9.5, "shot_revolver": -9.5, "shot_pistol": -10.5, "shot_launcher": -11.0, "boom": -9.0, "shot_smg": -11.5,
    "hit_deep": -12.5, "smack": -11.5, "thud": -13.0, "stab": -13.0, "press_hit": -9.5, "wreck_hit": -9.0, "crash": -9.0, "force_shoot": -11.0, "force_on": -15.0,
    "clank_flesh": -16.0, "grab_body": -17.0, "take_flesh": -20.0, "spawn": -14.0, "no": -16.0, "lift_stop": -17.0, "step": -19.0, "slow_in": -15.0, "slow_out": -16.0}
def save(name, x, peak=0.89, fade=0.012, trim=True):
    x = np.asarray(x, float)
    for k, v in WANT.items():
        if name.startswith(k):
            x = punch(hp(x, 24), v)
    x = hp(np.asarray(x, float), 24)
    if trim:
        e = np.abs(x) > np.abs(x).max() * 0.0012
        x = x[:len(x) - np.argmax(e[::-1])]
    n = int(SR * fade); x[-n:] *= np.linspace(1, 0, n) ** 1.5
    x = x / np.abs(x).max() * peak
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (x * 32767).astype(np.int16))


# --- guns -------------------------------------------------------------------------------------------
def shot(crack, lowf, low, mid, length, snap=1.0, bite=3.0, mech=True):
    """crack: how bright the bang is, lowf/low: the punch in the chest, mid: the roar behind it."""
    n = int(SR * length)
    a = np.zeros(n); a[:40] = np.linspace(1, -0.8, 40) * R.uniform(0.9, 1.1)               # the pressure wave
    a[40:120] = np.linspace(-0.8, 0, 80)
    b = hp(noise(length), 1400) * env(n, 0.0004, 0.055 * snap) * crack
    c = bp(noise(length), 180, 2600) * env(n, 0.001, 0.16 * snap) * mid
    d = fit(body(lowf * 3.2, lowf, length, 0.22 * snap, 0.018), n) * low
    e = lp(noise(length), 420) * env(n, 0.002, 0.34 * snap) * low * 1.3
    x = sat(a * 2.2 + b * 0.9 + c * 0.8 + d * 1.5 + e * 0.9, bite)
    if mech:
        x = mix((x, 0, 1.0), (click(3200, 1.5, 0.018), 0.028, 0.10), (ring([2100, 3400, 5200], [0.03, 0.02, 0.02], 0.05), 0.045, 0.03))
    return room(x, 0.30, 5200, 0.20)


for i in range(3):
    save(f"shot_pistol_{i}", shot(1.0, 92, 0.75, 0.8, 0.45, 0.85, 3.2))
    save(f"shot_smg_{i}", shot(0.95, 105, 0.55, 0.75, 0.30, 0.55, 3.0))
for i in range(2):
    save(f"shot_revolver_{i}", shot(1.15, 66, 1.15, 1.0, 0.75, 1.35, 4.0, False))
    save(f"shot_rifle_{i}", shot(1.35, 74, 1.0, 0.95, 0.60, 1.0, 4.2))
    save(f"shot_shotgun_{i}", shot(0.95, 50, 1.55, 1.35, 0.95, 1.75, 4.6, False))
    save(f"shot_launcher_{i}", room(sat(mix((body(210, 58, 0.5, 0.30, 0.03), 0, 1.4), (lp(noise(0.4), 900) * env(int(SR * 0.4), 0.002, 0.18), 0, 0.8), (click(1500, 2), 0, 0.5)), 2.6), 0.3, 2500, 0.25))
    x = mix((bp(noise(0.12), 900, 9000) * env(int(SR * 0.12), 0.0004, 0.06), 0, 1.0), (body(300, 120, 0.12, 0.07, 0.01), 0, 0.9), (hp(noise(0.22), 3000) * env(int(SR * 0.22), 0.01, 0.16), 0.03, 0.22), (ring([2600, 4100], [0.05, 0.03], 0.08), 0.004, 0.25))
    save(f"shot_nail_{i}", sat(x, 2.2))
# what rolls away over the plate, and what the city sends back
for i in range(2):
    n = int(SR * 2.4)
    x = lp(noise(2.4), 1500) * env(n, 0.012, 1.5, 0.75) + lp(noise(2.4), 260) * env(n, 0.02, 2.0, 0.8) * 1.6
    x *= 1.0 + 0.45 * lp(noise(2.4), 7) / 0.02 * 0.02
    save(f"tail_{i}", x, 0.6)
    n = int(SR * 1.7)
    x = lp(noise(1.7), 1000) * env(n, 0.035, 0.9, 0.8) + lp(noise(1.7), 220) * env(n, 0.04, 1.2) * 1.5
    x = mix((x, 0, 1.0), (x, 0.11, 0.5), (x, 0.19, 0.3))
    save(f"echo_{i}", x, 0.6)
n = int(SR * 2.6)
for i in range(2):
    x = sat(mix((body(130, 27, 1.6, 1.0, 0.05), 0, 2.0), (lp(noise(2.6), 700) * env(n, 0.002, 1.2, 0.7), 0, 1.7), (hp(noise(0.3), 900) * env(int(SR * 0.3), 0.0005, 0.12), 0, 1.0), (bp(noise(2.2), 300, 3000) * env(int(SR * 2.2), 0.05, 1.3) * (R.random(int(SR * 2.2)) > 0.97), 0.12, 1.6)), 3.4)
    save(f"boom_{i}", x, 0.95)

# --- the metal of the guns -----------------------------------------------------------------------------
def clack(f, s=0.07, d=0.035, g=1.0, low=180):
    fs = [f * k for k in (1.0, 1.47, 2.09, 2.71, 3.62)]
    return mix((click(f * 1.6, 2.2, 0.016), 0, 1.0), (ring(fs, [d * k for k in (1.2, 1.0, 0.8, 0.6, 0.4)], s, [0.5, 0.4, 0.3, 0.22, 0.16]), 0.0006, 0.55 * g), (body(low * 2, low, s, 0.03, 0.006), 0, 0.7))
def scrape(s, lo, hi, a=0.2): 
    n = noise(s); m = 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * np.cumsum(np.linspace(170, 240, len(n))) / SR))
    return bp(n, lo, hi) * np.sin(np.linspace(0, np.pi, len(n))) ** 0.6 * m * a
save("dry", clack(2900, 0.05, 0.018, 0.7, 320), 0.55)
save("mag_out", mix((clack(1500), 0, 0.8), (scrape(0.10, 900, 5000, 0.35), 0.03, 1.0), (clack(900, 0.06, 0.02), 0.12, 0.5)), 0.75)
save("mag_in", mix((scrape(0.09, 700, 4200, 0.35), 0, 1.0), (clack(1050, 0.10, 0.04, 1.2, 140), 0.085, 1.3), (clack(2300, 0.05, 0.02), 0.105, 0.6)), 0.9)
save("slide_open", mix((scrape(0.07, 1100, 6500, 0.5), 0, 1.0), (clack(1700, 0.08, 0.035, 1.1), 0.06, 1.1)), 0.85)
save("slide_close", mix((scrape(0.035, 1300, 7000, 0.4), 0, 0.8), (clack(1350, 0.12, 0.05, 1.3, 130), 0.028, 1.5), (clack(2700, 0.05, 0.02), 0.04, 0.5)), 0.95)
save("pump_back", mix((scrape(0.09, 600, 4200, 0.55), 0, 1.0), (clack(820, 0.12, 0.05, 1.3, 105), 0.082, 1.6)), 0.95)
save("pump_front", mix((scrape(0.08, 700, 4600, 0.5), 0, 0.9), (clack(960, 0.13, 0.055, 1.3, 100), 0.072, 1.7), (clack(2100, 0.05, 0.02), 0.09, 0.5)), 0.95)
save("shell_in", mix((scrape(0.06, 500, 3000, 0.4), 0, 0.8), (clack(1250, 0.06, 0.022, 0.8, 210), 0.055, 1.0)), 0.75)
save("drum_open", mix((clack(1900, 0.06, 0.025), 0, 1.0), *[(click(3600, 1.6, 0.01), 0.03 + i * 0.021, 0.4 * (1 - i / 9)) for i in range(8)]), 0.7)
save("drum_close", mix((scrape(0.03, 900, 5000, 0.3), 0, 0.6), (clack(1180, 0.10, 0.045, 1.2, 150), 0.026, 1.4)), 0.88)
for i in range(3):
    f = R.uniform(4300, 5600)
    p = ring([f, f * 1.51, f * 2.33], [0.16, 0.11, 0.06], 0.22, [1, 0.6, 0.35]); q = [(p, 0, 1.0)]
    t = 0
    for k in range(3):
        t += [0.085, 0.055, 0.035][k] * R.uniform(0.85, 1.2); q.append((ring([f * R.uniform(0.97, 1.03), f * 1.53], [0.10, 0.06], 0.14, [1, 0.5]), t, 0.55 ** (k + 1)))
    save(f"casing_{i}", mix(*q), 0.5)
save("pin", mix((ring([3900, 6100, 8200], [0.12, 0.08, 0.05], 0.16), 0, 0.5), (click(4200, 1.6), 0, 1.0), (clack(2400, 0.05, 0.02), 0.06, 0.7)), 0.7)
save("tick", mix((click(2600, 1.3, 0.012), 0, 1.0), (ring([1850], [0.03], 0.04), 0, 0.5)), 0.5)
save("click", clack(2200, 0.05, 0.016, 0.7, 260), 0.6)

# --- bodies: dry, heavy, no gloss ---------------------------------------------------------------------------
def crackle(s, n, lo, hi, shape=1.0):
    y = np.zeros(int(SR * s))
    for k in range(n):
        t = R.random() ** shape * s * 0.8; f = np.exp(R.uniform(np.log(lo), np.log(hi)))
        c = bp(noise(0.012), f * 0.7, f * 1.5) * env(int(SR * 0.012), 0.0002, R.uniform(0.003, 0.010)) * R.uniform(0.2, 1.0)
        i = int(t * SR); y[i:i + len(c)] += c[:len(y) - i]
    return y
def snapb(f, s=0.16):
    """A bone giving way: one hard, woody break and splinters after it."""
    a = mix((click(f, 1.9, 0.02), 0, 1.6), (ring([f * 0.42, f * 0.71, f * 1.18, f * 1.9], [0.040, 0.030, 0.018, 0.010], 0.08, [0.9, 0.8, 0.6, 0.4]), 0, 0.9), (body(260, 105, 0.12, 0.06, 0.008), 0, 1.0))
    return sat(mix((a, 0, 1.0), (crackle(s, 16, 900, 6500, 1.6), 0.006, 0.8)), 2.4)
for i in range(4):
    save(f"crack_{i}", snapb(R.uniform(1300, 2300)), 0.85)
for i in range(3):
    save(f"snap_{i}", room(sat(mix((snapb(R.uniform(850, 1250), 0.22), 0, 1.0), (snapb(R.uniform(1400, 2000), 0.12), R.uniform(0.018, 0.035), 0.7), (body(150, 52, 0.25, 0.14, 0.012), 0, 1.5)), 2.6), 0.16, 3000, 0.22), 0.95)
for i in range(4):
    x = mix((body(170, 58, 0.24, 0.12, 0.010), 0, 1.7), (lp(noise(0.16), 900) * env(int(SR * 0.16), 0.001, 0.07), 0, 1.4), (bp(noise(0.05), 1200, 5200) * env(int(SR * 0.05), 0.0004, 0.018), 0, 0.55), (crackle(0.12, 7, 500, 2600), 0.01, 0.35))
    save(f"hit_deep_{i}", sat(x, 2.3), 0.92)
for i in range(3):
    x = mix((body(140, 46, 0.32, 0.17, 0.014), 0, 2.0), (lp(noise(0.2), 620) * env(int(SR * 0.2), 0.001, 0.10), 0, 1.6), (bp(noise(0.06), 700, 3200) * env(int(SR * 0.06), 0.0004, 0.022), 0, 0.8), (crackle(0.16, 8, 400, 2200), 0.012, 0.4))
    save(f"smack_{i}", sat(x, 2.6), 0.95)
    x = mix((body(95, 38, 0.40, 0.24, 0.02), 0, 2.0), (lp(noise(0.3), 380) * env(int(SR * 0.3), 0.003, 0.16), 0, 1.6), (bp(noise(0.25), 200, 1500) * env(int(SR * 0.25), 0.004, 0.11), 0.004, 0.35))
    save(f"thud_{i}", sat(x, 1.9), 0.92)
    # tearing: thick cloth and dry fibers going one after another, then the break
    n = int(SR * 0.42); t = np.arange(n) / SR
    rate = np.cumsum(60 + 900 * (t / 0.42) ** 1.6) / SR
    g = (np.mod(rate, 1.0) < 0.35) * (0.35 + 0.65 * R.random(n).repeat(1))
    x = bp(noise(0.42), 260, 3400) * lp(g.astype(float), 1800) * (t / 0.42) ** 0.7 * np.exp(-np.maximum(t - 0.33, 0) * 26)
    save(f"rip_{i}", sat(mix((x, 0, 2.6), (crackle(0.40, 60, 500, 4200, 0.7), 0, 0.9), (body(130, 50, 0.25, 0.14, 0.012), 0.31, 1.5), (snapb(1250, 0.12), 0.315, 0.8)), 2.2)[int(SR * 0.10):], 0.95)
    x = sum(bp(noise(0.26), f, f * 1.12) * np.abs(np.sin(2 * np.pi * np.cumsum(np.linspace(a, b, int(SR * 0.26))) / SR)) ** 6 for f, a, b in ((310, 34, 58), (520, 41, 66), (900, 47, 73)))
    save(f"creak_{i}", x * np.sin(np.linspace(0, np.pi, len(x))) ** 0.5, 0.7)
for i in range(2):
    n = int(SR * 0.34); t = np.arange(n) / SR
    whoosh = bp(noise(0.34), 900, 7500) * np.exp(-((t - 0.05) / 0.045) ** 2)
    x = mix((whoosh, 0, 1.3), (ring([3300, 4900, 7400], [0.14, 0.10, 0.06], 0.2, [0.3, 0.22, 0.15]), 0.03, 0.25), (sat(mix((body(180, 60, 0.2, 0.09, 0.01), 0, 1.5), (lp(noise(0.14), 1500) * env(int(SR * 0.14), 0.001, 0.07), 0, 1.6), (crackle(0.15, 24, 700, 4200, 1.3), 0, 0.9)), 2.2), 0.055, 1.0))
    save(f"slice_{i}", x, 0.95)
    n = int(SR * 0.13)
    save(f"slice_soft_{i}", bp(noise(0.13), 700, 4200) * np.sin(np.linspace(0, np.pi, n)) ** 0.8 * (0.6 + 0.4 * lp(noise(0.13), 90) / 0.06 * 0.06) + fit(crackle(0.12, 8, 700, 2600) * 0.5, n), 0.6)
    save(f"stab_{i}", sat(mix((bp(noise(0.07), 800, 5200) * env(int(SR * 0.07), 0.004, 0.04), 0, 0.9), (body(190, 62, 0.2, 0.09, 0.01), 0.012, 1.8), (lp(noise(0.12), 800) * env(int(SR * 0.12), 0.001, 0.06), 0.012, 1.3), (crackle(0.1, 8, 800, 3000), 0.02, 0.4)), 2.0), 0.92)
    save(f"blade_out_{i}", mix((bp(noise(0.16), 900, 6000) * np.linspace(0.2, 1, int(SR * 0.16)) ** 1.5 * np.exp(-np.maximum(T(0.16) - 0.13, 0) * 90), 0, 1.0), (ring([3600, 5300, 7900], [0.25, 0.18, 0.1], 0.3, [0.4, 0.3, 0.2]), 0.12, 0.25)), 0.7)
    save(f"blade_wall_{i}", mix((clack(1250, 0.12, 0.06, 1.0, 120), 0, 1.4), (ring([410, 1130, 2270, 3700], [0.35, 0.28, 0.18, 0.1], 0.4, [0.5, 0.4, 0.3, 0.2]) * (1 + 0.6 * np.sin(2 * np.pi * 23 * T(0.4))), 0.003, 0.5)), 0.85)
    save(f"grab_body_{i}", sat(mix((lp(noise(0.10), 700) * env(int(SR * 0.10), 0.004, 0.06), 0, 1.4), (body(120, 60, 0.12, 0.06, 0.01), 0, 1.0), (bp(noise(0.08), 500, 2400) * env(int(SR * 0.08), 0.006, 0.05), 0.005, 0.4)), 1.6), 0.7)
save("nail_body", sat(mix((clack(1500, 0.06, 0.02), 0, 0.7), (body(200, 70, 0.16, 0.08, 0.01), 0.003, 1.5), (snapb(1700, 0.08), 0.003, 0.5)), 2), 0.85)
save("nail_wall", mix((clack(1900, 0.10, 0.05, 1.1, 170), 0, 1.0), (crackle(0.12, 8, 1500, 6000), 0.01, 0.4)), 0.8)

# --- the world ------------------------------------------------------------------------------------------------
for i in range(4):
    x = mix((crackle(0.10, 9, 900, 6000, 1.8), 0, 1.0), (lp(noise(0.07), 1200) * env(int(SR * 0.07), 0.002, 0.04), 0, 1.0), (body(170, 85, 0.08, 0.05, 0.008), 0, 0.9))
    save(f"step_{i}", sat(x, 1.4), 0.6)
    x = mix((bp(noise(0.09), 700, 8000) * env(int(SR * 0.09), 0.0003, 0.035), 0, 1.3), (body(260, 110, 0.09, 0.05, 0.006), 0, 0.9), (crackle(0.22, 18, 1200, 7000, 1.4), 0.008, 0.6))
    if i % 2:
        n = int(SR * 0.28); f = np.linspace(R.uniform(2600, 3300), R.uniform(1100, 1500), n)
        x = mix((x, 0, 1.0), (np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.004, 0.20) * 0.5 + bp(noise(0.28), 1500, 4000) * env(n, 0.004, 0.14) * 0.4, 0.004, 0.45))
    save(f"hit_wall_{i}", x, 0.8)
for i in range(3):
    fs = np.array([1, 1.58, 2.41, 3.33, 4.6]) * R.uniform(620, 900)
    save(f"clank_metal_{i}", mix((click(2600, 2, 0.012), 0, 1.0), (ring(fs, [0.16, 0.13, 0.10, 0.07, 0.04], 0.22, [0.5, 0.45, 0.35, 0.25, 0.2]), 0, 0.6), (body(240, 130, 0.06, 0.03, 0.006), 0, 0.8)), 0.75)
    fs = np.array([1, 1.9, 2.8, 4.3]) * R.uniform(330, 460)
    save(f"clank_wood_{i}", mix((click(1500, 2, 0.010), 0, 0.9), (ring(fs, [0.055, 0.040, 0.028, 0.02], 0.10, [0.9, 0.6, 0.4, 0.25]), 0, 0.9), (body(210, 110, 0.07, 0.04, 0.006), 0, 0.8)), 0.75)
    fs = np.array([1, 1.51, 2.29, 3.11, 4.02, 5.2]) * R.uniform(470, 560)
    save(f"clank_pan_{i}", mix((click(2200, 2, 0.012), 0, 0.8), (ring(fs, [0.55, 0.42, 0.33, 0.25, 0.18, 0.1], 0.7, [0.6, 0.5, 0.4, 0.35, 0.25, 0.2]), 0, 0.8)), 0.75)
    n = int(SR * 0.26)
    save(f"swing_{i}", bp(noise(0.26), 260, 2300) * np.exp(-((np.arange(n) / n - 0.45) / 0.19) ** 2) * (0.75 + 0.25 * np.sin(np.linspace(0, 40, n))), 0.6)
for i in range(3):
    save(f"clank_flesh_{i}", sat(mix((body(150, 62, 0.14, 0.07, 0.01), 0, 1.6), (lp(noise(0.09), 700) * env(int(SR * 0.09), 0.001, 0.045), 0, 1.4), (crackle(0.06, 4, 400, 1600), 0.004, 0.3)), 1.7), 0.7)
save("take_flesh", mix((lp(noise(0.08), 900) * env(int(SR * 0.08), 0.005, 0.05), 0, 1.0), (body(120, 70, 0.1, 0.05, 0.01), 0, 0.7)), 0.55)
for n_, f, g in (("take_metal", 1300, 1.0), ("take_wood", 520, 0.6), ("take_pan", 700, 1.3), ("holster", 600, 0.5), ("grab", 420, 0.3), ("stick", 800, 0.5)):
    save(n_, mix((lp(noise(0.06), 1800) * env(int(SR * 0.06), 0.003, 0.035), 0, 0.9), (clack(f, 0.09, 0.03, g, 150), 0.008, 0.8)), 0.6)
n = int(SR * 0.42)
save("whoosh", bp(noise(0.42), 200, 1700) * np.exp(-((np.arange(n) / n - 0.4) / 0.22) ** 2), 0.55)
save("pop", sat(mix((hp(noise(0.05), 600) * env(int(SR * 0.05), 0.0002, 0.02), 0, 1.4), (body(420, 160, 0.08, 0.04, 0.005), 0, 1.0)), 2.5), 0.8)
save("button", mix((clack(1000, 0.05, 0.02, 0.8, 170), 0, 1.0), (clack(1500, 0.04, 0.014, 0.6, 240), 0.055, 0.6)), 0.7)
save("ratchet", clack(1800, 0.04, 0.014, 0.8, 230), 0.5)
save("no", mix((body(150, 104, 0.12, 0.09, 0.01), 0, 1.0), (body(150, 98, 0.14, 0.10, 0.01), 0.12, 1.0), (clack(700, 0.05, 0.02), 0, 0.3), (clack(700, 0.05, 0.02), 0.12, 0.3)), 0.7)
def bell(f, s, g=1.0): return ring([f, f * 2.0, f * 2.76, f * 5.4], [s, s * 0.6, s * 0.4, s * 0.15], s, [1.0 * g, 0.4 * g, 0.25 * g, 0.1 * g])
save("buy", mix((clack(1100, 0.10, 0.05, 1.2, 130), 0, 1.0), (bell(392, 0.7), 0.05, 0.30), (bell(587, 0.8), 0.13, 0.30)), 0.7)
save("job", room(mix((body(110, 55, 0.3, 0.2, 0.02), 0, 1.0), (bell(294, 1.1), 0.0, 0.30), (bell(440, 1.1), 0.11, 0.30), (bell(587, 1.4), 0.22, 0.34)), 0.9, 3200, 0.25), 0.75)
save("spawn", sat(mix((scrape(0.12, 300, 2200, 0.5), 0, 0.7), (body(110, 50, 0.24, 0.14, 0.014), 0.10, 1.6), (clack(640, 0.10, 0.04, 1.0, 100), 0.10, 0.7)), 1.6), 0.8)
save("lift_stop", mix((clack(520, 0.16, 0.08, 1.4, 80), 0, 1.4), (body(90, 44, 0.25, 0.14, 0.02), 0, 1.0)), 0.8)
save("press_hit", sat(mix((body(80, 30, 0.6, 0.36, 0.03), 0, 2.2), (clack(420, 0.25, 0.13, 1.6, 70), 0, 1.5), (lp(noise(0.4), 700) * env(int(SR * 0.4), 0.002, 0.2), 0, 1.4)), 2.6), 0.98)
save("wreck_hit", room(sat(mix((body(120, 34, 0.6, 0.34, 0.02), 0, 2.2), (ring([210, 333, 540, 815], [0.8, 0.6, 0.4, 0.25], 0.9, [0.5, 0.5, 0.35, 0.25]), 0, 0.7), (lp(noise(0.3), 1200) * env(int(SR * 0.3), 0.001, 0.12), 0, 1.4)), 2.4), 0.5, 2000, 0.3), 0.98)
save("crash", room(sat(mix((body(110, 32, 0.6, 0.36, 0.02), 0, 2.0), (crackle(0.7, 90, 400, 6000, 1.7), 0, 1.4), (ring([310, 470, 760, 1190, 1720], [0.5, 0.4, 0.3, 0.2, 0.15], 0.6, [0.4] * 5), 0.004, 0.7), (lp(noise(0.5), 1800) * env(int(SR * 0.5), 0.001, 0.22), 0, 1.6)), 2.8), 0.5, 2400, 0.3), 0.98)
n = int(SR * 0.5); t = T(0.5)
save("slow_in", (lp(noise(0.5), 500) * 1.2 + np.sin(2 * np.pi * np.cumsum(np.linspace(240, 48, n)) / SR)) * np.sin(np.linspace(0, np.pi, n)) ** 0.7, 0.6)
save("slow_out", (lp(noise(0.5), 700) * 1.2 + np.sin(2 * np.pi * np.cumsum(np.linspace(50, 230, n)) / SR)) * np.sin(np.linspace(0, np.pi, n)) ** 0.7, 0.55)
save("xray_on", mix((bell(880, 0.35), 0, 0.3), (bp(noise(0.3), 2500, 9000) * np.linspace(0, 1, int(SR * 0.3)) ** 2, 0, 0.25), (np.sin(2 * np.pi * np.cumsum(np.linspace(300, 900, int(SR * 0.3))) / SR) * np.sin(np.linspace(0, np.pi, int(SR * 0.3))), 0, 0.5)), 0.5)
save("force_on", mix((np.sin(2 * np.pi * np.cumsum(np.linspace(70, 210, int(SR * 0.35))) / SR) * np.sin(np.linspace(0, np.pi, int(SR * 0.35))) ** 0.6, 0, 1.0), (bp(noise(0.35), 600, 3500) * np.linspace(0, 1, int(SR * 0.35)) ** 2, 0, 0.5)), 0.65)
save("force_shoot", sat(mix((body(260, 40, 0.5, 0.32, 0.04), 0, 2.0), (bp(noise(0.4), 300, 4000) * env(int(SR * 0.4), 0.002, 0.2), 0, 1.0)), 2.2), 0.9)


# --- sounds that go on: seamless loops ----------------------------------------------------------------------------
def loop(name, x, peak=0.7):
    n = len(x); f = int(SR * 0.25); y = x[:n - f].copy(); w = np.linspace(0, 1, f)
    y[:f] = y[:f] * np.sqrt(w) + x[n - f:] * np.sqrt(1 - w)
    y = y - y.mean(); wavfile.write(os.path.join(OUT, name + ".wav"), SR, (y / np.abs(y).max() * peak * 32767).astype(np.int16))
def hum(s, parts): 
    t = T(s); return sum(a * np.sin(2 * np.pi * f * t + R.uniform(0, 6)) for f, a in parts)
s = 2.25
g = np.abs(np.sin(2 * np.pi * np.cumsum(38 + 9 * lp(noise(s), 3) / 0.01 * 0.01) / SR)) ** 8
loop("strain", bp(noise(s), 240, 1500) * (0.25 + g) + crackle(s, 70, 500, 3200) * 0.7 + bp(noise(s), 90, 260) * 0.6)
loop("loop_lift", hum(s, [(48, 1), (96, .7), (144, .35), (288, .2), (415, .12)]) * (1 + 0.15 * np.sin(2 * np.pi * 7 * T(s))) * 0.4 + lp(noise(s), 700) * 0.9 + bp(noise(s), 1500, 4000) * 0.12)
loop("loop_press", hum(s, [(55, 1), (110, .6), (165, .5), (330, .15)]) * 0.5 + bp(noise(s), 900, 5000) * 0.35 + lp(noise(s), 300) * 1.2)
loop("loop_rocket", lp(noise(s), 1400) * 1.5 + bp(noise(s), 2000, 8000) * 0.5 + lp(noise(s), 120) * 2.5)
loop("loop_force", hum(s, [(62, 1), (93.5, .6), (187, .4), (374.6, .2)]) * (1 + 0.35 * np.sin(2 * np.pi * 11 * T(s))) + bp(noise(s), 1500, 5000) * 0.12)
loop("loop_roll", lp(noise(s), 420) * 1.6 + bp(noise(s), 500, 2400) * (0.3 + 0.7 * (np.mod(T(s) * 9, 1) < 0.12)) * 0.7)
s = 9.25                                                                       # the wind up here
a = lp(noise(s), 0.35, 1); a = 0.55 + 0.45 * a / np.abs(a).max(); b = lp(noise(s), 0.6, 1); b = 0.5 + 0.5 * b / np.abs(b).max()
loop("wind", lp(noise(s), 330) * a * 1.6 + bp(noise(s), 380, 900) * b * 0.45, 0.5)
print(len(os.listdir(OUT)), "sounds")
