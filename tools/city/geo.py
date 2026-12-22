"""Collects the faces of the city, unwraps them for the light map and writes them out.
Faces: corners go counter-clockwise when you look at the front. Colours are sRGB hex or linear triples.
mat says how the shader draws a face: PAINT, GLASS (dark at night), LIT (glass, lit at night), SIGN (lamp panels), NEON, GRID (rows of windows on a tower), FARW (a small house seen from far away)."""
import numpy as np, json, os, functools
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); RAW = ROOT + "/tools/raw"; os.makedirs(RAW + "/city", exist_ok=True); open(RAW + "/.gdignore", "w").close()
PAINT, GLASS, LIT, SIGN, NEON, GRID, FARW = range(7)
# what a painted face is made of: same order as tools/matter.py, 0 = smooth
SMOOTH, PLASTER, BRICK, CONC, ASPH, SLAB, RTILE, SAND, GRASS, PLANK, RIBS, TILE, BOARDS, GRAVEL, SETTS, MARBLE, WATER = range(17)
PALMS = ((5.2, 1.75), (3.9, .95), (6.5, 1.35))      # height and lean of the three palms, as in tools/blender/green.py
UP = np.array([0., 1, 0])
@functools.lru_cache(None)
def _hx(h): c = np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def hexc(h): return _hx(h) if isinstance(h, str) else np.asarray(h, float)
def mixc(a, b, t): return hexc(a) * (1 - t) + hexc(b) * t
def dark(c, k=.25): return mixc(c, "#232b48", k)
def light(c, k=.25): return mixc(c, "#ffffff", k)
class Chart:   # a flat piece of wall that shares one area of the light map
    def __init__(s, o, u, v, w, h): s.o, s.u, s.v, s.w, s.h = np.array(o, float), np.array(u, float), np.array(v, float), w, h; s.at = None
class Geo:
    """One area of the city."""
    def __init__(s): s.f = []; s.solids = []; s.far = []; s.pieces = []; s.tex = SMOOTH
    def face(s, pts, col, mat=PAINT, uv=None, chart=None, cols=None, far=False, tex=None):
        P = np.array(pts, float); n = np.cross(P[1] - P[0], P[2] - P[0]); L = np.linalg.norm(n)
        if L < 1e-9 and len(P) > 3: n = np.cross(P[2] - P[0], P[3] - P[0]); L = np.linalg.norm(n)
        if L < 1e-9: return
        n /= L; c = np.array([hexc(q) for q in cols]) if cols is not None else np.repeat(hexc(col)[None], len(P), 0)
        (s.far if far else s.f).append((P, n, c, mat, np.array(uv, float) if uv is not None else np.array([[(s.tex if tex is None else tex) if mat == PAINT else 0, 0]] * len(P), float), chart))
    def box(s, c, size, col, yaw=0., skip="", mat=PAINT, top=None, solid=False, chart=None, tex=SMOOTH):
        """A box around c. skip: faces to leave out, any of x X y Y z Z (small = negative side)."""
        h = np.array(size, float) / 2; c = np.array(c, float); ca, sa = np.cos(yaw), np.sin(yaw); M = np.array([[ca, 0, sa], [0, 1, 0], [-sa, 0, ca]])
        for ax, nm in enumerate("xyz"):
            for sg, ch in ((-1, nm), (1, nm.upper())):
                if ch in skip: continue
                u, v = (ax + 1) % 3, (ax + 2) % 3; q = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)) if sg > 0 else ((-1, -1), (-1, 1), (1, 1), (1, -1)): p = np.zeros(3); p[ax] = sg * h[ax]; p[u] = a * h[u]; p[v] = b * h[v]; q.append(c + M @ p)
                s.face(q, top if (top is not None and ch == "Y") else col, mat, chart=chart, tex=tex)
        if solid: s.solid(c, size, yaw)
    def solid(s, c, size, yaw=0., roll=0., pitch=0.):
        """A box you can touch. roll turns it around its own z (stairs), pitch around its own x (awnings)."""
        q = lambda ax, t: np.array([*(np.sin(t / 2) * np.array(ax, float)), np.cos(t / 2)]); mul = lambda a, b: np.array([a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]])
        r = mul(q((0, 1, 0), yaw), mul(q((0, 0, 1), roll), q((1, 0, 0), pitch))); s.solids.append([*map(float, c), *map(float, size), *map(float, r)])
    def piece(s, name, at, yaw=0., scale=1., tint=None, chart=None):
        """Adds a Blender model. It keeps its own smooth shading; tint colours it."""
        s.pieces.append(dict(k=name, p=[float(q) for q in at], r=float(yaw), s=[float(q) for q in scale] if hasattr(scale, "__len__") else [float(scale)] * 3, tint=None if tint is None else hexc(tint)))
@functools.lru_cache(None)
def load_raw(name):
    d = open(f"{RAW}/models/{name}.bin", "rb").read(); n = int(np.frombuffer(d[:4], "<i4")[0]); h = json.loads(d[4:4 + n]); p = 4 + n + (-n % 4); r = {}
    for k, c in h.items(): r[k] = np.frombuffer(d[p:p + c * 4], "<i4" if k in "ib" else "<f4"); p += c * 4
    return r
@functools.lru_cache(None)
def load_piece(name):   # without the ink outline, corners counter-clockwise
    r = load_raw(name); uv = r["uv"].reshape(-1, 2); idx = r["i"].reshape(-1, 3); idx = idx[(uv[idx][:, :, 0] > -.5).all(1)][:, ::-1]; c = r["c"].reshape(-1, 4).copy(); c[:, :3] **= 2
    return r["v"].reshape(-1, 3).astype(float), r["n"].reshape(-1, 3), c, idx
# ---- signs: real letters cut from the game's font ----
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
from shapely.geometry import Polygon, MultiPolygon
from shapely.ops import unary_union
import mapbox_earcut as earcut
_fonts = {}; FONTS = dict(sans=("inter_700", 1.), tall=("bebas", 1.), script=("pacifico", .92), heavy=("anton", .86), bold=("oswald", .92), spray=("sedgwick", 1.1), fat=("titan", .86), slab=("bowlby", .74), comic=("bangers", 1.02)); FONT = ["fat"]   # name -> file in fonts/, size correction; FONT[0] is used when nothing else is asked for
def _glyph(ch, font):
    if font not in _fonts: f = TTFont(f"{ROOT}/fonts/{FONTS[font][0]}.woff2"); _fonts[font] = (f, f.getGlyphSet(), f.getBestCmap(), f["head"].unitsPerEm)
    f, gs, cm, em = _fonts[font]; g = cm.get(ord(ch))
    if g is None: return [], .3
    pen = DecomposingRecordingPen(gs); gs[g].draw(pen); cs = []; cur = []
    for op, a in pen.value:
        if op == "moveTo": cur = [a[0]]
        elif op == "lineTo": cur.append(a[0])
        elif op == "qCurveTo":
            pts = list(a)
            if pts[-1] is None: pts = pts[:-1]; m = ((pts[-1][0] + pts[0][0]) / 2, (pts[-1][1] + pts[0][1]) / 2); cur = [m]; pts.append(m)   # a loop made of curves only
            p0 = cur[-1]
            for i in range(len(pts) - 1):
                c1 = pts[i]; e = pts[i + 1] if i == len(pts) - 2 else ((pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2); cur += [tuple((1 - t) ** 2 * p0[k] + 2 * t * (1 - t) * c1[k] + t * t * e[k] for k in (0, 1)) for t in (.5, 1.)]; p0 = e
        elif op == "curveTo": p0 = cur[-1]; c1, c2, e = a; cur += [tuple((1 - t) ** 3 * p0[k] + 3 * t * (1 - t) ** 2 * c1[k] + 3 * t * t * (1 - t) * c2[k] + t ** 3 * e[k] for k in (0, 1)) for t in (.34, .67, 1.)]
        elif op in ("closePath", "endPath"): cs.append(cur); cur = []
    P = [Polygon(c).buffer(0) for c in cs if len(c) > 2]; P.sort(key=lambda p: -p.area); out = None
    for p in P: out = p if out is None else out.symmetric_difference(p)
    return ([q for q in (out.geoms if isinstance(out, MultiPolygon) else [out]) if isinstance(q, Polygon)] if out is not None else []), gs[g].width / em
def text_polys(s, size, gap=0., font=None): return _text(s, size, gap, font or FONT[0])
@functools.lru_cache(None)
def _text(s, size, gap, font):
    x = 0.; L = []; em = None; q = FONTS[font][1]; size = size * q
    for ch in s:
        polys, w = _glyph(ch, font); em = _fonts[font][3]; k = size / em * 1.36
        for p in polys: p = p.simplify(em * .006); L.append((np.array(p.exterior.coords[:-1]) * k + [x, 0], [np.array(r.coords[:-1]) * k + [x, 0] for r in p.interiors]))
        x += w * size * 1.36 + gap
    return L, x - gap
def cut_poly(ext, holes=()):   # -> points, triangles (counter-clockwise)
    ext = np.asarray(ext, float); ext = ext if Polygon(ext).exterior.is_ccw else ext[::-1]; hs = [np.asarray(h, float) for h in holes]; hs = [h[::-1] if Polygon(h).exterior.is_ccw else h for h in hs]
    V = np.concatenate([ext] + hs); ends = np.cumsum([len(ext)] + [len(h) for h in hs]).astype(np.uint32); T = earcut.triangulate_float64(V, ends).reshape(-1, 3).astype(int); A = V[T]; cr = (A[:, 1, 0] - A[:, 0, 0]) * (A[:, 2, 1] - A[:, 0, 1]) - (A[:, 1, 1] - A[:, 0, 1]) * (A[:, 2, 0] - A[:, 0, 0]); T[cr < 0] = T[cr < 0][:, ::-1]; return V, T
def text(G, s, at, right, size, col, mat=SIGN, depth=.05, side=None, up=UP, align=.5, gap=0., font=None):
    """Letters standing on a wall. at: middle of the baseline, right: direction of reading."""
    r = np.array(right, float); r /= np.linalg.norm(r); up = np.array(up, float); n = np.cross(r, up); L, w = text_polys(s, size, gap, font); o = np.array(at, float) - r * w * align
    P = lambda q, d: o + r * q[0] + up * q[1] + n * d
    for ext, holes in L:
        V, T = cut_poly(ext, holes); [G.face([P(V[i], depth) for i in t], col, mat) for t in T]
        if side is not None and depth > .02:
            for ring, inv in [(ext, 0)] + [(h, 1) for h in holes]:
                rr = np.asarray(ring); rr = rr if Polygon(rr).exterior.is_ccw != bool(inv) else rr[::-1]
                for a, b in zip(rr, np.roll(rr, -1, 0)): G.face([P(a, 0), P(b, 0), P(b, depth), P(a, depth)], side)
    return w
def ribbon(G, pts, right, at, width, col, mat=NEON, depth=.06, closed=False, up=UP):
    """A neon tube drawn on a wall: pts are 2D points."""
    r = np.array(right, float); r /= np.linalg.norm(r); up = np.array(up, float); n = np.cross(r, up); o = np.array(at, float); Q = [np.array(p, float) for p in pts]; Q = Q + [Q[0]] if closed else Q; W = lambda q, d: o + r * q[0] + up * q[1] + n * d
    for a, b in zip(Q, Q[1:]):
        d = b - a; L = np.hypot(*d)
        if L < 1e-6: continue
        d /= L; s = np.array([-d[1], d[0]]) * width / 2; a2, b2 = a - d * width * .3, b + d * width * .3; G.face([W(a2 - s, depth), W(b2 - s, depth), W(b2 + s, depth), W(a2 + s, depth)], col, mat); G.face([W(b2 + s, depth), W(b2 + s * .6, depth * .3), W(a2 + s * .6, depth * .3), W(a2 + s, depth)], col, mat); G.face([W(a2 - s, depth), W(a2 - s * .6, depth * .3), W(b2 - s * .6, depth * .3), W(b2 - s, depth)], col, mat)
