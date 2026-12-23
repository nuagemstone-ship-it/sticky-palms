# second half of seagen.py: everything that stands in the world, the light, and writing it all down
taken = np.zeros((0, 3)); Rd = lambda v: [round(float(x), 3) for x in v]
def take(p):
    global taken
    taken = np.vstack([taken, np.array(p, float)[None]])
far = lambda p, d: not len(taken) or ((taken - p) ** 2).sum(1).min() > d * d
def slope(p, e=.6): g = np.array([samp(f, p + e * np.eye(3)[i])[0] - samp(f, p - e * np.eye(3)[i])[0] for i in range(3)]); return -g / max(np.linalg.norm(g), 1e-6)
def sits(p, q, r): t = np.cross(q, [0, 1, 0] if abs(q[1]) < .9 else [1, 0, 0]); t /= np.linalg.norm(t); b = np.cross(q, t); v = samp(f, np.array([p + r * (np.cos(a) * t + np.sin(a) * b) for a in np.arange(8) * np.pi / 4])); return v.min() > -.20 and v.max() < .45
def ledge(p, q):   # is there ground within reach to stand on, in front of it?
    for d in (.7, 1.0, 1.4):
        g = p + q * d; t = np.arange(0, 2.3, .15); v = samp(f, g - t[:, None] * np.array([0, 1, 0])); i = np.flatnonzero(v > 0)
        if samp(f, g)[0] < -.25 and len(i) and t[i[0]] > .35: return True
    return False
ENDS = [(np.array(e, float), r) for a, b, r, _ in TUNNELS for e in (a, b)]; tsky = sky(cen + n * .8); tsand = k[:, 0]
patch = samp(big, cen) * .8 + samp(mid, cen) * .5
CAMP = [((0, .9, 61), 11.)]; PLAZA = [((8, -27, -78), 7.)]; WRECK = [((66, -23, -12), 9.)]
def pick(room, num, kind, gap, avoid=(), lift=.7, foot=0., ore=False, lit=None, dense=None, ylo=None, yhi=None):
    sea_ = room in SEAS; o = ZN.index(room); fl = FLOOR[room]; h = cen[:, 1] - (fl if room not in ("falls",) else -13.5); m = own == o
    if not sea_: r = R_[room]; m &= (((cen - np.array(r[1])) / np.array(r[2])) ** 2).sum(1) < 1.5
    else: m &= (cen[:, 1] < -1.6) & (np.abs(cen[:, 0]) < 100) & (cen[:, 2] > -101) & (cen[:, 2] < 112)
    ny = n[:, 1]; m &= {"floor": (ny > .86) & (sea_ | (h > -1)), "low": (ny > .88) & (h > -1) & (h < 2.2), "wall": (np.abs(ny) < .6) & ((h < 1.7) & (h > .3) | sea_), "climb": (np.abs(ny) < .6) & (h > 2.5) & (h < 22), "shelf": (ny > -.30) & (ny < .97) & (h > 2.2) & (h < 16), "high": (np.abs(ny) < .6) & (h < 4.6) & (h > 2.0), "roof": ny < -.6, "up": ny > .35, "side": (ny > -.25) & (ny < .75), "sand": (ny > .93) & (tsand > .75), "rock": (ny > .3) & (tsand < .5), "bed": (ny > .8) & (cen[:, 1] < LEVEL.get(room, 0) - 1.0)}[kind]
    if lit: m &= tsky > lit
    if ylo is not None: m &= cen[:, 1] > ylo
    if yhi is not None: m &= cen[:, 1] < yhi
    i_ = np.flatnonzero(m); out = []
    if not len(i_): print("nowhere for", room, kind); return out
    i_ = i_[np.argsort(-np.log(rng.random(len(i_))) / (np.exp(dense * patch[i_]) if dense else 1.))] if dense else rng.permutation(i_)
    for i in i_:
        u = rng.random(3) + .15; p = A[i].T @ (u / u.sum())
        if any(np.linalg.norm(p - np.array(a[0])) < a[1] for a in avoid) or not far(p, gap) or samp(f, p + n[i] * lift)[0] > -.3: continue
        q = slope(p) if foot else n[i]
        if foot and (q @ n[i] < .80 or not sits(p, q, foot)): continue
        if ore and (any(np.linalg.norm(p - e) < r + .7 for e, r in ENDS) or q[1] < -.30 or not (sea_ or ledge(p, q))): continue
        take(p); out.append((p, q))
        if len(out) == num: break
    if len(out) < num: print("only", len(out), "of", num, room, kind)
    return out
J = dict(ores=[], stones=[], lanterns=[], basalt=[], shrooms=[], crystals=[], plants=[], falls=FALLS, flora=[], digs=[], clams=[], altars=[], chests=[], ropes=[], water=[], suns=[],
 rooms={r[0]: dict(c=r[1], r=r[2], floor=r[3], level=r[4]) for r in ROOMS}, seas={k_: dict(c=[v[0][0], v[2], v[0][1]], r=v[1]) for k_, v in OPEN.items()}, zones=ZN, pillar=[8, -78, 2.6], bodies=dict(lo=LO.tolist(), cell=V * st_, n=list(B.shape)))
for room, c in (("crystal", "violet"), ("glow", "green"), ("ember", "red")): J["altars"] += [dict(p=Rd(p), c=c) for p, q in pick(room, 1, "low" if room != "glow" else "floor", 3.0, [(e, 5.) for e, _ in ENDS], lift=2.5, foot=.8)]
for room, num in dict(cove=9, falls=8, glow=5, crystal=8, ember=6, vault=2, heart=4).items(): J["lanterns"] += [dict(p=Rd(p), n=Rd(q)) for p, q in pick(room, num, "high", 3.6 if num < 3 else 5, foot=.2)]
def ores(room, kind, o, gap):
    for t, num in o.items(): J["ores"] += [dict(t=t, p=Rd(p), n=Rd(q), b=int(room == "vault" or rng.random() < .58)) for p, q in pick(room, num, kind, gap, CAMP if room == "cove" else (PLAZA if room == "ruins" else ()), foot=.34, ore=True)]
O = dict(cove=dict(copper=5, iron=1), falls=dict(iron=5, frost=6, copper=6), glow=dict(amber=10, iron=4, opal=4), crystal=dict(frost=6, opal=6, gold=4, ruby=3), ember=dict(ruby=9, moon=6, star=4, gold=4), vault=dict(star=3, moon=2, gold=2), heart=dict(star=5, moon=4, opal=4),
 reef=dict(copper=13, amber=6, iron=3), meadow=dict(copper=5, amber=6), kelp=dict(iron=9, amber=5, gold=2), wreck=dict(iron=6, gold=7), ruins=dict(gold=5, frost=6, opal=3))
for room, o in O.items(): ores(room, "wall" if room not in SEAS else "side", o, 1.3 if room == "vault" else (1.9 if room not in SEAS else 3.0))
for room, o in (("crystal", dict(frost=4, opal=4, gold=3, ruby=2)), ("glow", dict(amber=4, opal=2)), ("falls", dict(frost=3, gold=2)), ("ember", dict(moon=2, ruby=3, star=1)), ("heart", dict(star=3, moon=2))): ores(room, "shelf", o, 2)
for room, num in dict(cove=6, falls=7, glow=8, crystal=6, ember=5, vault=3, heart=5, reef=9, meadow=8, kelp=6, wreck=7, ruins=7).items():
    for p, q in pick(room, num, "floor" if room not in SEAS else "sand", 1.1, CAMP if room == "cove" else ()): J["stones"].append(dict(t="geode" if rng.random() < (.8 if room == "vault" else .15) else ("smooth" if rng.random() < .45 else "pebble"), p=Rd(p)))
for room, num in dict(reef=15, meadow=20, kelp=9, wreck=12, ruins=10).items(): J["digs"] += [dict(p=Rd(p), z=room) for p, q in pick(room, num, "sand", 4.6, PLAZA + WRECK + [((0, -12, 0), 3.)], foot=.5)]
for room, num in dict(cove=3, falls=1, glow=2, vault=1).items(): J["digs"] += [dict(p=Rd(p), z=room) for p, q in pick(room, num, "floor", 2.4, [((0, .9, 61), 6.5)], foot=.5)]
for room, num in dict(reef=7, meadow=4, kelp=2, ruins=3).items(): J["clams"] += [dict(p=Rd(p), r=round(float(rng.uniform(0, 6.28)), 2), s=round(float(rng.uniform(.8, 1.25)), 2)) for p, q in pick(room, num, "sand", 3.2, PLAZA, lift=1.2, foot=.4)]
for room, num in dict(falls=1, glow=1, crystal=1, ember=1, vault=1, heart=2, kelp=1, ruins=1).items(): J["chests"] += [dict(p=Rd(p), r=round(float(rng.uniform(0, 6.28)), 2), z=room) for p, q in pick(room, num, "low" if room not in SEAS + ["falls", "glow"] else "floor", 2.2, PLAZA + [(e, 4.) for e, _ in ENDS], lift=1.2, foot=.5)]
# --- the glow cave: big mushrooms to jump on, small ones between them
J["shrooms"] += [dict(p=Rd(p), s=round(float(rng.uniform(2.8, 5.4)), 2), k=int(rng.integers(3))) for p, q in pick("glow", 9, "floor", 3.1, [((45, -21.5, 65), 6.)], lift=2.)]
for room, kind, num, a, b in (("glow", "floor", 34, .35, 1.3), ("falls", "floor", 6, .3, .7), ("crystal", "floor", 6, .3, .7), ("heart", "floor", 16, .4, 1.6), ("kelp", "up", 12, .4, 1.0)): J["shrooms"] += [dict(p=Rd(p), s=round(float(rng.uniform(a, b)), 2), k=int(rng.integers(3))) for p, q in pick(room, num, kind, .8)]
for room, num, a, b in (("ember", 17, .8, 2.1),): J["basalt"] += [dict(p=Rd(p), s=round(float(rng.uniform(a, b)), 2)) for p, q in pick(room, num, "low", 2.4)]
for room, kind, num, a, b, c in (("crystal", "roof", 15, .9, 2.2, None), ("crystal", "floor", 12, .9, 2.8, None), ("crystal", "climb", 14, .7, 1.7, None), ("falls", "roof", 8, .7, 1.4, "frost"), ("vault", "roof", 4, .4, .8, "star"), ("heart", "roof", 14, .9, 2.0, None), ("heart", "floor", 8, .8, 2.0, "frost"), ("heart", "climb", 8, .7, 1.4, "violet"), ("ruins", "rock", 6, .5, .9, "frost"), ("glow", "roof", 6, .6, 1.2, "opal")):
    for p, q in pick(room, num, kind, 1.8, PLAZA): J["crystals"].append(dict(p=Rd(p), n=Rd(q), s=round(float(rng.uniform(a, b)), 2), c=c or str(rng.choice(["frost", "opal", "star", "violet"]))))
for room, num, kinds in (("falls", 46, (0, 0, 1, 2, 3)), ("glow", 76, (0, 1, 1, 2, 2, 3)), ("cove", 22, (0, 1, 3, 3)), ("crystal", 14, (3,)), ("ember", 18, (3,)), ("vault", 4, (3,)), ("heart", 16, (3, 1))): J["plants"] += [dict(p=Rd(p), n=Rd(q), s=round(float(rng.uniform(.6, 1.4)), 2), k=int(rng.choice(kinds))) for p, q in pick(room, num, "floor", .42, CAMP if room == "cove" else (), .4)]
J["palms"] = []; i_ = np.flatnonzero((grass > .7) & (n[:, 1] > .8)); i_ = i_[rng.permutation(len(i_))]
for i in i_:   # green on top of the island
    if len(J["palms"]) < 15 and far(cen[i], 5.): take(cen[i]); J["palms"].append(dict(p=Rd(cen[i]), r=round(float(rng.uniform(0, 6.28)), 2), s=round(float(rng.uniform(.8, 1.35)), 2)))
tw_ = [i for i in i_[:4000] if far(cen[i], 1.1)][:170]; J["plants"] += [dict(p=Rd(cen[i]), n=Rd(n[i]), s=round(float(rng.uniform(1.6, 3.4)), 2), k=int(rng.choice((0, 0, 1, 1, 2, 3)))) for i in tw_]
# --- gardens of the sea: thick patches with open sand between them
CORAL = ("ff7a6a", "ff9ac2", "ffb24a", "c78aff", "ffd86a", "6adfd0", "ff6a9a", "9ab8ff"); GREEN = ("8fd06a", "6ac08a", "b8d86a"); KELP = ("a8b84a", "8aa844", "c0b050")
def garden(room, m, num, kind, gap, a, b, cols, lit=.12, dense=1.6, lift=.7, yhi=None):
    for p, q in pick(room, num, kind, gap, CAMP + PLAZA + WRECK + [((0, -12, 0), 5.), ((0, -9, 24), 5.)] + [((d["p"]), 1.3) for d in J["digs"]], lift, lit=lit, dense=dense, yhi=yhi): J["flora"].append(dict(m=m, p=Rd(p), n=Rd(q), s=round(float(rng.uniform(a, b)), 2), t=str(rng.choice(cols)), y=round(float(rng.uniform(0, 6.28)), 2)))
CORAL = ("ff6a5a", "ff8ac0", "ffaa3a", "b87aff", "ffd24a", "52dcc8", "ff5a92", "7aa2ff"); BLUE = ("6ab0ff", "8f8cff", "52dce0", "b87aff", "ff8ac0")
for m, num, kind, gap, a, b, cols in (("coral_table", 26, "rock", 2.6, 1.4, 2.7, CORAL[:5]), ("coral_brain", 84, "up", 1.1, .9, 2.4, CORAL), ("coral_branch", 250, "up", .62, 1.0, 2.5, CORAL), ("sponge_tube", 130, "up", .75, 1.0, 2.2, CORAL), ("coral_fan", 100, "up", .8, 1.1, 2.4, CORAL), ("coral_shelf", 120, "side", .8, .9, 1.9, CORAL), ("anemone", 74, "up", .7, 1.0, 2.0, CORAL), ("seagrass", 130, "sand", .45, 1.0, 2.0, GREEN), ("starfish", 26, "sand", 1.4, 1.0, 1.8, CORAL)): garden("reef", m, num, kind, gap, a, b, cols, dense=2.1)
for m, num, kind, gap, a, b, cols in (("seagrass", 480, "sand", .40, 1.1, 2.6, GREEN), ("coral_brain", 26, "up", 1.4, .8, 2.2, CORAL), ("coral_branch", 60, "up", .8, .9, 2.0, CORAL), ("coral_fan", 30, "up", 1.0, 1.0, 2.0, CORAL), ("anemone", 34, "up", .9, .9, 1.8, CORAL), ("starfish", 26, "sand", 1.4, .9, 1.7, CORAL), ("sponge_tube", 34, "up", 1.0, .9, 1.9, CORAL)): garden("meadow", m, num, kind, gap, a, b, cols, dense=2.0)
garden("kelp", "kelp", 120, "floor", 1.25, .72, 1.2, KELP, lit=.2, lift=7., yhi=-13., dense=1.0)
for m, num, kind, gap, a, b, cols in (("seagrass", 200, "floor", .5, .9, 2.1, KELP), ("sponge_tube", 50, "up", 1.0, .9, 2.0, ("e0a040", "b8c860", "f08a50")), ("coral_shelf", 60, "side", .9, .8, 1.8, ("f08a50", "d0b040", "5abca0")), ("coral_brain", 26, "up", 1.4, .8, 2.0, ("a8c050", "d89a50"))): garden("kelp", m, num, kind, gap, a, b, cols, lit=.05)
for m, num, kind, gap, a, b in (("coral_fan", 60, "up", .9, 1.0, 2.2), ("coral_branch", 80, "up", .8, .9, 2.1), ("sponge_tube", 54, "up", .9, .9, 2.0), ("seagrass", 120, "sand", .5, .9, 1.8), ("coral_shelf", 50, "side", .9, .8, 1.7), ("anemone", 34, "up", .9, .9, 1.8), ("coral_brain", 24, "up", 1.4, .8, 2.0)): garden("wreck", m, num, kind, gap, a, b, BLUE if m != "seagrass" else GREEN, lit=.05)
for m, num, kind, gap, a, b in (("coral_fan", 56, "up", .9, 1.0, 2.2), ("coral_branch", 90, "up", .8, .9, 2.1), ("coral_brain", 34, "up", 1.3, .8, 2.1), ("seagrass", 120, "sand", .5, .9, 1.8), ("coral_shelf", 50, "side", .9, .8, 1.7), ("anemone", 34, "up", .9, .9, 1.8), ("sponge_tube", 34, "up", 1.0, .9, 1.9)): garden("ruins", m, num, kind, gap, a, b, BLUE + ("ffd24a",) if m != "seagrass" else GREEN, lit=.05)
for m, num, a, b in (("seagrass", 40, .6, 1.3), ("anemone", 10, .8, 1.3), ("starfish", 8, .8, 1.4), ("coral_branch", 12, .7, 1.4), ("coral_brain", 6, .7, 1.4)):
    for room in ("cove", "falls"): [J["flora"].append(dict(m=m, p=Rd(p), n=Rd(q), s=round(float(rng.uniform(a, b)), 2), t=str(rng.choice(GREEN if m == "seagrass" else CORAL)), y=round(float(rng.uniform(0, 6.28)), 2))) for p, q in pick(room, num, "bed", .6)]
# --- ropes and vines: from the roof down to just above the ground (or the water)
for name, num in dict(cove=2, falls=7, glow=7, crystal=8, ember=6, heart=5).items():
    done = 0
    for _ in range(400):
        if done == num: break
        p = spot(name, .82); t, g = march(p, (0, 1, 0)), march(p, (0, -1, 0)); g[1] = max(g[1], R_[name][4]); h = t[1] - g[1]
        if h < 5.5 or h > 19 or not far(g, 2.5) or (name == "cove" and np.hypot(p[0], p[2] - 61) < 9) or (name == "heart" and np.hypot(p[0] - 8, p[2] + 78) < 6): continue
        take(g); J["ropes"].append(dict(t=Rd(t + [0, .3, 0]), h=round(float(h - rng.uniform(.3, 1.0)), 2), v=int(name in ("falls", "glow", "cove")))); done += 1
for q in FALLS: top = np.array(q["p"], float); d = -np.array(q["d"], float); t = np.arange(0, 4, .1); v = samp(f, top + t[:, None] * d); i = np.flatnonzero(v > .05); q["k"] = round(float(t[i[0]] + .5 if len(i) else 1.5), 2)
say("props", {k_: len(v) for k_, v in J.items() if isinstance(v, list)})
# ---------------------------------------------------------------- water surfaces: grid with real depth and distance to shore
wb = []
for nm, lv, c, r in [("falls", -13.5, R_["falls"][1], 20)] + [(a, d, b, max(c) + 1.6) for a, b, c, d in POOLS]:
    st = .8 if r > 10 else .5; gx, gz = np.arange(c[0] - r, c[0] + r, st), np.arange(c[2] - r, c[2] + r, st); G = np.stack(np.meshgrid(gx, gz, indexing="ij"), -1); Q = np.concatenate([G[..., :1], np.full(G.shape[:2] + (1,), lv), G[..., 1:]], -1).reshape(-1, 3); s = samp(f, Q).reshape(G.shape[:2]); dep = np.zeros(s.shape); al = s < 0
    for t in np.arange(.2, 8, .2): al &= samp(f, Q - [0, t, 0]).reshape(s.shape) < 0; dep[al] = t
    inner = np.abs(((Q - np.array(c)) / (np.array(max(R_[nm][2][0], R_[nm][2][2]) + 3) if nm in R_ else r))).max(1).reshape(s.shape) < 1; q = []
    hole = np.hypot(Q[:, 0] - 8, Q[:, 2] + 78).reshape(s.shape) < 1.6 if nm == "heart" else np.zeros(s.shape, bool)
    for i in range(len(gx) - 1):
        for j in range(len(gz) - 1):
            if min(s[i, j], s[i + 1, j], s[i, j + 1], s[i + 1, j + 1]) < .1 and inner[i, j]:
                for a, b in ((0, 0), (1, 0), (1, 1), (0, 0), (1, 1), (0, 1)): q += [gx[i + a], lv, gz[j + b], dep[i + a, j + b], max(0, -s[i + a, j + b])]
    wb.append(np.array(q, "<f4").tobytes()); J["water"].append(dict(name=nm, lava=int(nm == "lava"), y=lv, c=Rd(c), r=float(r), n=len(q) // 5, x0=round(float(gx[0]), 3), z0=round(float(gz[0]), 3), st=st, nx=len(gx), nz=len(gz), d=[round(float(v), 1) for v in dep.ravel()] if nm == "lava" else []))
M = 384; mx_, mz_ = np.linspace(LO[0], HI[0], M), np.linspace(LO[2], HI[2], M); Q = np.stack([*np.meshgrid(mx_, mz_, indexing="ij")], -1).reshape(-1, 2); s = samp(f, np.stack([Q[:, 0], np.zeros(len(Q)), Q[:, 1]], 1)).reshape(M, M); shore = distance_transform_edt(s < 0) * (HI[0] - LO[0]) / M; dep = np.clip(-map_coordinates(H, [(Q[:, 0] - LO[0]) / V, (Q[:, 1] - LO[2]) / V], order=1), 0, 30).reshape(M, M)
lab0 = B[np.clip(np.round((Q[:, 0] - LO[0]) / (V * st_)).astype(int), 0, B.shape[0] - 1), int(round(-LO[1] / (V * st_))), np.clip(np.round((Q[:, 1] - LO[2]) / (V * st_)).astype(int), 0, B.shape[2] - 1)].reshape(M, M); dry = (s < .5) & np.isin(lab0, [ZN.index(z) for z in ("falls", "glow", "crystal", "ember", "vault")]); dry = binary_dilation(dry, iterations=3) & ~((s < 0) & ~dry); print("dry under the sea's level:", int(dry.sum()))   # tunnels that go below 0: no sea surface in there
np.stack([np.clip(shore / 6, 0, 1), np.where(dry, 1., np.clip(dep / 30, 0, .9))], -1).transpose(1, 0, 2).__mul__(255).astype(np.uint8).tofile(OUT + "/shore.rg"); J["shore"] = dict(n=M, x0=LO[0], z0=LO[2], w=HI[0] - LO[0], d=HI[2] - LO[2])
# ---------------------------------------------------------------- baked light with real shadows
hx = lambda h: np.array([int(h[i:i + 2], 16) / 255. for i in (0, 2, 4)]) ** 1.6; L = []
for l in J["lanterns"]: L.append((np.array(l["p"]) + np.array(l["n"]) * .5, (1., .70, .38), 12.5, 2.3))
L += [((4, 3.0, 61.5), (1., .62, .28), 11, 2.2), ((3, 8.6, 58), (1., .92, .76), 27, 3.4), ((0, 6.5, 46), (.85, .95, .95), 20, 1.6)]
for x_ in (-12, -4, 4, 12): L.append(((x_, -1.5, 47), (.25, .85, .95), 11, .8))
for s_ in J["shrooms"]: L.append((np.array(s_["p"]) + [0, s_["s"] * .8, 0], [(.25, 1., .85), (.35, .75, 1.), (.75, .5, 1.)][s_["k"]], 2.6 + 2.2 * s_["s"], .55 + .18 * s_["s"]))
GEM = dict(gold=(1, .8, .3), amber=(1, .65, .15), frost=(.45, .8, 1), opal=(.5, 1, .6), ruby=(1, .35, .3), star=(.66, .4, 1), moon=(.95, .9, 1), violet=(.72, .5, 1.)); CRY = dict(GEM, star=(1, .5, .88))
for c in J["crystals"]: L.append((np.array(c["p"]) + np.array(c["n"]) * (.5 + .5 * c["s"]), CRY[c["c"]], 4 + 3.2 * c["s"], .8 + .35 * c["s"]))
for o in J["ores"]:
    if o["t"] in GEM: L.append((np.array(o["p"]) + np.array(o["n"]) * .6, GEM[o["t"]], 2.6, .25))
for c in J["altars"]: L.append((np.array(c["p"]) + [0, 1.5, 0], dict(violet=(.75, .5, 1.), green=(.4, 1., .65), red=(1., .42, .26))[c["c"]], 8, 1.7))
L += [((x_, -16, z_), (.25, .85, .95), 12, .9) for x_, z_ in ((-52, 66), (-42, 64), (-34, 72), (-44, 76))] + [((-42, -3, 70), (.75, .92, 1.), 24, 2.6), ((45, -23, 65), (.2, .95, .9), 12, 1.1), ((42, -6, 72), (.35, .8, .75), 22, .9), ((-34, -30, 94), (.66, .5, 1.), 22, .9)]
L += [((x_, -57.6, z_), (1., .42, .12), 16, 2.8) for x_, z_ in ((4, 97), (17, 87), (6, 83), (10, 91))] + [(np.array(q["p"]) + np.array(q["d"]) * 1.4 + [0, -3, 0], (1., .44, .14), 12, 1.9) for q in FALLS if q["lava"]]
L += [((8, y_, -78), (.45, .80, 1.), 26, 1.5) for y_ in (-51, -46, -40)] + [((-64, -31, 104), (1., .75, .35), 10, 1.1)] + [((np.array(a) + b) / 2., dict(falls=(.7, .75, .8), glow=(.45, .8, .75), crystal=(.6, .6, 1.), ember=(1., .5, .3), vault=(1., .75, .4), cove=(1, .8, .5), sea=(.3, .8, .95))[z_], 13, .9) for a, b, r, z_ in TUNNELS]
AMB = np.array([(0, 0, 0)] * 5 + [(.52, .44, .40), (.40, .54, .60), (.34, .52, .56), (.52, .47, .68), (.74, .46, .42), (.58, .48, .50), (.40, .46, .74)]); SEAMB = np.array([(.42, .56, .62), (.44, .58, .60), (.34, .52, .44), (.32, .46, .60), (.32, .46, .62)] + [(.45, .52, .56)] * 7)
def daylight(Q, wq, ndl): s_ = sky(Q)[:, None]; dep_ = np.maximum(-Q[:, 1:2], 0); sun = np.array([1.25, 1.12, .92]) * np.exp(-dep_ * np.array([.040, .016, .011])); return s_ * (sun * (.10 + .95 * ndl[:, None]) + wq @ SEAMB * .85) + wq[:, :5] @ SEAMB[:5] * .20 * (1 - np.clip(s_, 0, 1))
def light(P_, N_=None, off=.35):
    lit = np.zeros_like(P_); tree = cKDTree(P_)
    for p, c, r, s_ in L:
        p = np.array(p, float); i = np.array(tree.query_ball_point(p, r), int)
        if not len(i): continue
        d = p - P_[i]; di = np.linalg.norm(d, axis=1)[:, None]; lam = np.clip((N_[i] * d / np.maximum(di, .05)).sum(1) * .75 + .25, 0, 1) if N_ is not None else np.full(len(i), .62); st = P_[i] + (FN[i] * off if N_ is not None else 0); vis = np.zeros(len(i))
        for t in np.linspace(0, .94, 14): vis = np.maximum(vis, samp(f, st + (p - st) * t))
        lit[i] += (lam * np.clip(1 - vis / .35, .05, 1) * (1 - di[:, 0] / r) ** 2 * s_)[:, None] * np.array(c)
    return lit
squash = lambda lit: (lambda mx: lit * 1.75 * (1 - np.exp(-mx / 1.75)) / mx)(np.maximum(lit.max(1, keepdims=True), 1e-6))
Q = (A * .6 + cen[:, None] * .4).reshape(-1, 3); FN = n.repeat(3, 0); QN = n.repeat(3, 0) * .72 + vn[T].reshape(-1, 3) * .38; QN /= np.linalg.norm(QN, axis=1)[:, None]; w3 = w.repeat(3, 0)
lit = light(Q, QN); ao = np.ones(len(Q))
for t, k_ in ((.45, .35), (1.1, .4), (2.6, .38)): ao *= 1 - k_ * np.clip(1 + samp(f, Q + FN * t) / (t * .8), 0, 1)
lit = ((lit + w3 @ AMB + daylight(Q + FN * .8, w3, np.clip(QN @ SUN, 0, 1))) * ao[:, None]).reshape(-1, 3, 3).mean(1); lit = squash(lit)
E2 = np.sort(np.concatenate([T[:, [1, 2]], T[:, [2, 0]], T[:, [0, 1]]]), 1); fa_ = np.tile(np.arange(len(T)), 3); o_ = np.lexsort((E2[:, 1], E2[:, 0])); same_ = (E2[o_][1:] == E2[o_][:-1]).all(1); pa, pb = fa_[o_][:-1][same_], fa_[o_][1:][same_]
for _ in range(2): acc = lit.copy(); cnt_ = np.ones(len(T)); np.add.at(acc, pa, lit[pb]); np.add.at(acc, pb, lit[pa]); np.add.at(cnt_, pa, 1); np.add.at(cnt_, pb, 1); lit = .45 * lit + .55 * acc / cnt_[:, None]
v_ = lit.max(1); LV = np.array([.17, .27, .40, .56, .76, 1.0, 1.30]); q = LV[np.abs(np.log(np.maximum(v_, .02))[:, None] - np.log(LV)).argmin(1)]; tone = (.8 * q + .2 * v_) * 1.04; tint = lit / np.maximum(v_, 1e-6)[:, None]
sh = np.clip((v_ - .25) / .5, 0, 1)[:, None]; sh = sh * sh * (3 - 2 * sh); shade = np.array([.76, .78, 1.10]) * (1 - sh) + sh; col = np.clip(col, 0, 1); emi = col * tint * tone[:, None] * shade; say("light on the rock from", len(L), "lights")
for k_ in ("shrooms", "crystals", "plants", "basalt", "flora", "clams"):
    if J[k_]:
        p = np.array([q["p"] for q in J[k_]], float) + (np.array([q["n"] for q in J[k_]], float) * .5 if "n" in J[k_][0] else [0, .35, 0]); wz = zones(p); l = squash(light(p) + wz @ AMB + daylight(p, wz, np.full(len(p), .62)) * (1.45 if k_ == 'flora' else 1.))
        for q, c in zip(J[k_], l): q["l"] = [round(float(x), 2) for x in c]
        if k_ == "flora": sk_ = sky(p); [q.__setitem__("k", round(float(x), 2)) for q, x in zip(J[k_], sk_)]
# ---------------------------------------------------------------- write
C3 = lambda a: a.repeat(3, 0); Q = A.reshape(-1, 3); sk3 = np.clip(sky(Q + FN * .8), 0, 1)[:, None]; NM = ["sea"] * 5 + [r[0] for r in ROOMS]
key = np.floor((cen - LO) / 16).astype(int); ks = key[:, 0] * 10000 + key[:, 1] * 100 + key[:, 2]; heads_, blob = [], []
for kk in np.unique(ks):
    g_ = ks == kk; in_ = np.bincount(own[g_], minlength=len(ZN)); in_ = sorted({NM[i] for i in np.flatnonzero(in_ > max(4, .015 * in_.sum()))}); m = np.repeat(g_, 3); lo_ = LO + key[g_][0] * 16; heads_.append([int(m.sum())] + [round(float(x), 1) for x in lo_] + [in_]); blob.append(np.concatenate([Q[m], C3(n)[m], np.sqrt(C3(col)[m]), C3(soft)[m][:, None], C3(emi)[m], sk3[m]], 1).astype("<f4").tobytes())
open(f"{OUT}/cave.bin", "wb").write(b"".join(blob)); json.dump(heads_, open(f"{OUT}/cave_chunks.json", "w")); open(f"{OUT}/water.bin", "wb").write(b"".join(wb)); json.dump(J, open(f"{ROOT}/cave/props.json", "w")); np.savez_compressed(OUT + "/field.npz", f=f[::2, ::2, ::2].astype(np.float16), lo=LO, v=V * 2)
print("chunks", len(heads_), {k_: len(v) for k_, v in J.items() if isinstance(v, list)})
S_ = 256; r2 = np.random.default_rng(5); gn = lambda s: (lambda z: (z - np.percentile(z, 1)) / (np.percentile(z, 99) - np.percentile(z, 1)))(gaussian_filter(r2.standard_normal((S_, S_)), s, mode="wrap"))   # brush texture: soft patches, smaller strokes, grain
post = lambda z, k: (np.floor(np.clip(z, 0, .999) * k) + np.clip((np.clip(z, 0, .999) * k % 1 - .42) / .16, 0, 1)) / k; RR = post(.75 * gn((16, 24)) + .25 * gn((5, 9)), 5); GG = post(gn((3.2, 9)), 4); BB = gn((.8, 2.2)); np.stack([RR, GG, BB], -1).clip(0, 1).__mul__(255).astype(np.uint8).tofile(f"{OUT}/paint.rgb"); say("done")
# ---------------------------------------------------------------- the paper map in camp
from PIL import Image, ImageDraw, ImageFilter
W_, H_ = 1024, int(1024 * 234 / 224); mx_, mz_ = np.linspace(LO[0], HI[0], W_), np.linspace(LO[2], HI[2], H_); XX, ZZ = np.meshgrid(mx_, mz_); hh = map_coordinates(H, [(XX - LO[0]) / V, (ZZ - LO[2]) / V], order=1); hh = np.where(hh > 0, np.maximum(hh, .3), hh)
top = np.full(hh.shape, -99.)   # the real top of the rock, so arches, stacks and coral heads show up too
for y in np.arange(-34, 20, .6): s = samp(f, np.stack([XX.ravel(), np.full(XX.size, y), ZZ.ravel()], 1)).reshape(hh.shape); top[s > 0] = y
top = gaussian_filter(np.where(top < -90, -36, top), 2.2); bands = np.clip(np.floor((top + 34) / 4.2) / 8, 0, 1); deep_, shal = np.array([92, 140, 150.]), np.array([196, 214, 190.]); img = deep_ + (shal - deep_) * bands[..., None] ** 1.2; img[top > .2] = (222, 190, 128); img[top > 2.2] = (168, 184, 104); img[top > 7] = (140, 160, 92)
gx, gz = np.gradient(top); shade_ = np.clip(1 + (gx * .35 + gz * .35), .74, 1.22); img = img * shade_[..., None]; edge = (np.abs(np.diff(bands, axis=0, prepend=bands[:1])) + np.abs(np.diff(bands, axis=1, prepend=bands[:, :1]))) > 0; img[edge] *= .86; coast = (top > .2) ^ binary_dilation(top > .2, iterations=3); img[coast] = (92, 66, 44)
pap = gaussian_filter(np.random.default_rng(1).standard_normal(hh.shape), 26); pap = pap / pap.std(); fib = gaussian_filter(np.random.default_rng(2).standard_normal(hh.shape), 1.1); img = img * (1 + .035 * pap + .05 * fib)[..., None] * np.array([1.05, .98, .86]); ed = np.minimum.reduce([XX - LO[0], HI[0] - XX, ZZ - LO[2], HI[2] - ZZ]) + 1.2 * pap; img = np.where((ed < 3.4)[..., None], np.array([214, 188, 140]) * (1 + .05 * fib + .04 * pap)[..., None], img); img[(ed > 3.4) & (ed < 4.1)] = (110, 78, 50)
im = Image.fromarray(img.clip(0, 255).astype(np.uint8)); d = ImageDraw.Draw(im); px = lambda x, z: ((x - LO[0]) / (HI[0] - LO[0]) * W_, (z - LO[2]) / (HI[2] - LO[2]) * H_)
from PIL import ImageFont; import io
try:
    from fontTools.ttLib import TTFont; b_ = io.BytesIO(); f_ = TTFont(ROOT + "/fonts/lilita.woff2"); f_.flavor = None; f_.save(b_); font = lambda s: ImageFont.truetype(io.BytesIO(b_.getvalue()), s)
except Exception as e: print("map font:", e); font = lambda s: ImageFont.load_default(s)
def word(t, x, z, s=34, c=(70, 44, 30)): p = px(x, z); d.multiline_text(p, t, font=font(s), fill=c, anchor="mm", align="center", stroke_width=5, stroke_fill=(238, 220, 178), spacing=0)
for t, x, z in (("Coral\nGardens", 0, -4), ("Seagrass\nMeadow", -64, 10), ("Kelp\nForest", -52, -62), ("The Wreck", 66, 6), ("Sunken City", 8, -98), ("HOME COVE", 0, 58), ("Echo Falls", -44, 72), ("Glow Grotto", 44, 74), ("Crystal Hall", -36, 97), ("Ember Deep", 16, 100)): word(t, x, z, 38 if t.isupper() else 32)
c = px(0, 24); [d.line([px(0, 40 - i * 4), px(0, 38 - i * 4)], fill=(190, 60, 40), width=7) for i in range(8)]
c = px(66, -12); d.line([c[0] - 34, c[1], c[0] - 22, c[1] + 16, c[0] + 22, c[1] + 16, c[0] + 34, c[1] - 4, c[0] - 34, c[1]], fill=(80, 50, 34), width=6); d.line([c[0], c[1], c[0] + 5, c[1] - 40], fill=(80, 50, 34), width=6); c = px(8, -78); d.ellipse([c[0] - 20, c[1] - 20, c[0] + 20, c[1] + 20], outline=(80, 60, 90), width=6); [d.ellipse([c[0] + 44 * np.cos(a) - 5, c[1] + 44 * np.sin(a) - 5, c[0] + 44 * np.cos(a) + 5, c[1] + 44 * np.sin(a) + 5], fill=(80, 60, 90)) for a in np.arange(10) * .628]
c = px(92, 104); [d.polygon([(c[0] + 46 * np.sin(a), c[1] - 46 * np.cos(a)), (c[0] + 9 * np.sin(a + 1.57), c[1] - 9 * np.cos(a + 1.57)), (c[0] - 9 * np.sin(a + 1.57), c[1] + 9 * np.cos(a + 1.57))], fill=(150, 50, 36) if i == 0 else (90, 62, 42)) for i, a in enumerate(np.arange(4) * 1.5708)]; word("N", 92, 91, 30)
im.save(ROOT + "/cave/map.png"); say("map")
