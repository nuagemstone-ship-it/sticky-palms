"""Weapons, bangs, bells and cars: python tools/make_shots.py     Adds to the sounds of make_audio.py (which needs the Kenney packs); this one builds everything from scratch,
from noise, thumps and rings, and from a few of the finished sounds in audio/."""
import numpy as np, os, json, wave, glob
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + "/audio"; rng = np.random.default_rng(5); T = json.load(open(OUT + "/takes.json"))
def flt(a, f, kind, o=2): return sosfilt(butter(o, f, kind, fs=SR, output="sos"), a)
lp = lambda a, f, o=2: flt(a, f, "low", o); hp = lambda a, f, o=2: flt(a, f, "high", o); bp = lambda a, lo, hi, o=2: flt(a, (lo, hi), "band", o)
n_ = lambda s: rng.normal(size=int(s * SR)); t_ = lambda s: np.arange(int(s * SR)) / SR
def dec(a, tau, att=.0004): t = np.arange(len(a)) / SR; return a * np.exp(-t / tau) * np.clip(t / att, 0, 1)
def mix(*L): n = max(int(s * SR) + len(a) for a, v, s in L); o = np.zeros(n); [o.__setitem__(slice(int(s * SR), int(s * SR) + len(a)), o[int(s * SR):int(s * SR) + len(a)] + a * v) for a, v, s in L]; return o
def unit(a): return a / max(1e-9, np.abs(a).max())
def sweep(f0, f1, tau, secs, bend=.03): t = t_(secs); f = f1 + (f0 - f1) * np.exp(-t / bend); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / tau)
def ring(fs, taus, secs, amps=None): t = t_(secs); return sum((1 if amps is None else amps[i]) * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / ta) for i, (f, ta) in enumerate(zip(fs, taus)))
def load(n):
    with wave.open(f"{OUT}/{n}.wav") as w: return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768
def pitch(a, k): m = max(8, int(len(a) / k)); return np.interp(np.linspace(0, len(a) - 1, m), np.arange(len(a)), a)
def save(n, a, peak=.9, loud=None):
    a = a - np.mean(a); a = unit(a); i = np.flatnonzero(np.abs(a) > .002); a = a[:i[-1] + 300]; k = min(600, len(a) // 4); a[-k:] *= np.linspace(1, 0, k); a = unit(a) * peak
    with wave.open(f"{OUT}/{n}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((a * 32767).astype("<i2").tobytes())
def takes(n, k, fn, peak=.9): [save(f"{n}_{i}", fn(i), peak) for i in range(k)]; T[n] = k
# ---------- bangs ----------
def street(a, wet=.30, secs=.9, dark=2600, slaps=((.085, .34), (.150, .20), (.235, .12))):
    """The bang comes back from the houses across the street."""
    ir = dec(n_(secs), secs * .24, .012); ir = lp(ir, dark); ir /= np.sqrt((ir ** 2).sum()); w = fftconvolve(a, ir); o = np.zeros(len(w)); o[:len(a)] += a; o += w * wet
    for d, v in slaps: i = int(d * SR); q = lp(a, 1900) * v; m = min(len(q), len(o) - i); o[i:i + m] += q[:m]
    return o
def bang(crack, body, thump, tail, f0, f1, hard, bright):
    c = dec(hp(n_(.05), 2400), .0032) * crack; b = dec(bp(n_(.35), 180, bright), .032) * body; m = dec(lp(n_(.4), 900), .060) * body * .9; s = sweep(f0, f1, thump[1], .5, .022) * thump[0]; a = mix((c, 1, 0), (b, 1, 0), (m, 1, .0006), (s, 1, .0004)); a = np.tanh(a / np.abs(a).max() * hard) / np.tanh(hard); return street(a, *tail)
takes("shot_pistol", 4, lambda i: bang(1.3, 1.0, (1.5, .055), (.26, .75, 2700), 210 * rng.uniform(.95, 1.05), 62, 3.4, 5200), .92)
takes("shot_smg", 5, lambda i: bang(1.25, .85, (1.1, .038), (.17, .5, 3000), 240 * rng.uniform(.94, 1.06), 78, 3.2, 6000), .80)
takes("shot_shotgun", 3, lambda i: bang(1.0, 1.5, (2.3, .110), (.40, 1.25, 2100), 150 * rng.uniform(.95, 1.05), 40, 4.6, 3800), .97)
takes("shot_rifle", 4, lambda i: bang(1.7, 1.15, (1.7, .070), (.36, 1.2, 3300), 190 * rng.uniform(.95, 1.05), 52, 4.0, 7200), .95)
def zap(i):   # crackle of the taser
    t = t_(1.0); g = np.zeros(len(t)); k = 0.
    while k < .95: j = int(k * SR); q = dec(hp(n_(.012), 1800), .0022) * rng.uniform(.6, 1); g[j:j + len(q)] += q[:len(g) - j]; k += rng.uniform(.012, .026)
    buzz = np.sign(np.sin(2 * np.pi * 58 * t)) * .22 * np.exp(-t / .5); return mix((dec(hp(n_(.03), 1500), .004), 1.2, 0), (g, 1., .01), (lp(buzz, 2400), .6, .01))
takes("shot_taser", 2, zap, .7)
takes("blast", 2, lambda i: street(np.tanh(mix((dec(lp(n_(1.4), 700), .30), 1.6, 0), (sweep(110, 28, .34, 1.4, .05), 2., 0), (dec(bp(n_(.7), 300, 3000), .10), 1., 0)) * 2.2), .55, 1.8, 1500), .97)
# ---------- mechanics: steel on steel ----------
def click(f, tau=.012, body=.5, hiss=.35): return mix((ring([f, f * 1.51, f * 2.37, f * 3.1], [tau, tau * .8, tau * .5, tau * .4], .12, [1, .7, .5, .3]), .55, 0), (dec(hp(n_(.02), 2500), .0022), hiss, 0), (sweep(f * .32, f * .16, tau * 1.2, .08, .01), body, 0))
scrape = lambda s, lo=1800, hi=6500, up=True: bp(n_(s), lo, hi) * np.sin(np.linspace(0, np.pi, int(s * SR))) ** .7 * (np.linspace(.5, 1, int(s * SR)) if up else np.linspace(1, .5, int(s * SR)))
r = lambda a, b: rng.uniform(a, b)
takes("slide_back", 3, lambda i: mix((scrape(.060), .16, 0), (click(1150 * r(.95, 1.05), .012, .7), 1., .055)), .62); takes("slide_fwd", 3, lambda i: mix((scrape(.030), .13, 0), (click(860 * r(.95, 1.05), .018, 1.1, .5), 1., .026), (click(1900 * r(.95, 1.05), .008, .2), .4, .034)), .75)
takes("mag_out", 3, lambda i: mix((click(1500 * r(.95, 1.05), .008, .4), .6, 0), (scrape(.080, 900, 4200), .20, .018)), .5); takes("mag_in", 3, lambda i: mix((scrape(.045, 900, 4200), .20, 0), (click(620 * r(.95, 1.05), .020, 1.3, .3), 1., .042), (click(1700, .007, .2), .4, .050)), .72)
takes("pump_back", 3, lambda i: mix((scrape(.075, 700, 4600), .28, 0), (click(560 * r(.95, 1.05), .022, 1.2, .45), 1., .070)), .8); takes("pump_fwd", 3, lambda i: mix((scrape(.060, 700, 4600), .25, 0), (click(470 * r(.95, 1.05), .026, 1.4, .5), 1., .055), (click(1300, .010, .3), .4, .066)), .85)
takes("shell_in", 3, lambda i: mix((scrape(.05, 600, 3000), .18, 0), (click(980 * r(.93, 1.07), .012, .8, .2), .9, .045)), .55); takes("dry", 3, lambda i: click(2100 * r(.95, 1.05), .006, .35, .3), .42)
takes("casing", 4, lambda i: mix(*[(ring([k * r(.97, 1.03) for k in (4300, 6100, 8700)], [.035, .024, .016], .16, [1, .8, .5]), .8 * .62 ** j, .0 + .115 * j * r(.85, 1.1) * .9 ** j) for j in range(4)]), .30); takes("ricochet", 4, lambda i: mix((dec(hp(n_(.03), 2000), .004), .8, 0), ((lambda t: np.sin(2 * np.pi * np.cumsum(r(2300, 3300) * np.exp(-t / .38) + 500) / SR) * np.exp(-t / .11))(t_(.45)), .45, .004)), .45)
takes("hit_wall", 4, lambda i: mix((dec(bp(n_(.12), 400, 4200), .018), 1., 0), (sweep(260 * r(.9, 1.1), 90, .030, .14, .012), .9, 0), (dec(hp(n_(.25), 3000), .06), .10, .02)), .6)
takes("bonk", 3, lambda i: mix((ring([410 * r(.96, 1.04), 640, 1210], [.09, .06, .03], .4, [1, .55, .3]), .8, 0), (sweep(190, 70, .05, .2, .015), 1., 0), (dec(bp(n_(.05), 600, 3000), .008), .7, 0)), .85); takes("punch", 4, lambda i: mix((dec(lp(n_(.14), 1300), .022), 1., 0), (sweep(150 * r(.9, 1.1), 55, .045, .2, .015), 1.3, 0), (dec(bp(n_(.03), 1200, 5000), .005), .35, 0)), .8)
# ---------- shop, money, alarms ----------
def bell(i): return mix((ring([2093, 4190, 5290], [.34, .16, .08], 1.1, [1, .35, .2]), .7, 0), (ring([1661, 3320, 4400], [.42, .2, .09], 1.2, [1, .35, .2]), .75, .17))
takes("door_bell", 1, bell, .42)
takes("till", 2, lambda i: mix((click(700, .02, 1.), .7, 0), (ring([2637, 3951, 5274], [.30, .16, .1], 1., [1, .5, .3]), .6, .055), (scrape(.16, 300, 2400), .22, .10), (click(420, .03, 1.4), .8, .26)), .62)
def siren(secs, f): t = t_(secs); p = np.cumsum(f(t)) / SR; a = np.sign(np.sin(2 * np.pi * p)) * .5 + np.sin(2 * np.pi * p) * .5 + .3 * np.sin(4 * np.pi * p); return bp(a, 350, 3600)
def loop(n, a, peak): save(n, a, peak); T[n] = 0
def seam(a, k=1200): a = a.copy(); w = np.linspace(0, 1, k); a[:k] = a[:k] * w + a[-k:] * (1 - w); return a[:-k]
loop("alarm", seam(siren(2.0, lambda t: np.where((t * 4).astype(int) % 2 == 0, 930., 1240.))), .5); loop("car_alarm", seam(siren(2.4, lambda t: 620 + 420 * np.abs(((t * 1.25) % 1) * 2 - 1)) * np.where((t_(2.4) * 5).astype(int) % 2 == 0, 1., .25)), .5); loop("police_siren", seam(siren(4.0, lambda t: 900 + 480 * np.sin(2 * np.pi * t / 4.0 * 1. - 1.57))), .45)
takes("zip", 2, lambda i: mix((bp(n_(.28), 1500, 6000) * (np.sin(np.linspace(0, 60 * np.pi, int(.28 * SR))) * .5 + .5) * np.linspace(.3, 1, int(.28 * SR)), .5, 0)), .4); takes("star", 1, lambda i: mix((ring([523, 784], [.20, .16], .5), .6, 0), (ring([698, 1047], [.30, .22], .7), .7, .13)), .5); takes("star_gone", 1, lambda i: mix((ring([784, 1175], [.2, .15], .5), .6, 0), (ring([1047, 1568], [.4, .3], .9), .7, .12)), .45)
takes("handcuffs", 1, lambda i: mix(*[(click(1900 * r(.9, 1.1), .006, .3), .5, .028 * j) for j in range(7)], (click(900, .02, 1.), 1., .24)), .7); takes("swallow", 2, lambda i: mix(*[(dec(bp(n_(.09), 500, 2600), .018), .7, .16 * j) for j in range(3)], (sweep(240, 420, .05, .2, .05), .5, .52)), .5)
json.dump(T, open(OUT + "/takes.json", "w")); print(len([1 for f in glob.glob(OUT + "/*.wav")]), "sounds")
