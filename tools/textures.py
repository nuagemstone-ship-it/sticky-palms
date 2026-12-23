"""Paints the few pictures the sea needs: dancing sunlight, rock and sand, light shafts. python tools/textures.py"""
import numpy as np, os
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
OUT = os.path.dirname(os.path.abspath(__file__)) + "/raw/world"; os.makedirs(OUT, exist_ok=True); r = np.random.default_rng(4); S = 512
nz = lambda s, sd=0: (lambda z: (z - np.percentile(z, 1)) / (np.percentile(z, 99) - np.percentile(z, 1)))(gaussian_filter(np.random.default_rng(sd + 50).standard_normal((S, S)), s, mode="wrap")).clip(0, 1)
def cells(n, seed, warp=0.):   # distance to the nearest and second nearest of n points, tiling
    k = int(round(np.sqrt(n))); g_ = np.random.default_rng(seed); p = (np.stack(np.meshgrid(np.arange(k), np.arange(k)), -1).reshape(-1, 2) + .5 + g_.uniform(-.38, .38, (k * k, 2))) / k * S; q = np.concatenate([p + [i * S, j * S] for i in (-1, 0, 1) for j in (-1, 0, 1)]); y, x = np.mgrid[:S, :S].astype(float); x += (nz(22, seed) - .5) * warp; y += (nz(22, seed + 1) - .5) * warp; d, _ = cKDTree(q).query(np.stack([x, y], -1), k=2); return d[..., 0], d[..., 1]
# sunlight on the sea floor: thin bright lines between soft cells
a, b = cells(49, 3, 60); e = (b - a) / (S / np.sqrt(49)); c1 = np.exp(-(e / .10) ** 1.1); a, b = cells(121, 9, 40); e = (b - a) / (S / np.sqrt(121)); c2 = np.exp(-(e / .12) ** 1.1); cau = gaussian_filter(c1 * .8 + c2 * .35, 1.0, mode="wrap"); cau = (cau / cau.max()) ** .9
# r, b, a: soft clouds of three sizes (lava), g: ripples in sand
y, x = np.mgrid[:S, :S] / S * 2 * np.pi; w = nz(40, 7) * 7 + nz(16, 8) * 2.2; rip = .5 + .5 * np.sin(x * 14 + w); rip = rip ** 1.4 * (.45 + .55 * nz(30, 9))
np.stack([nz(34, 2), rip, nz(20, 7), nz(60, 9)], -1).clip(0, 1).__mul__(255).astype(np.uint8).tofile(OUT + "/ground.rgba"); (cau.clip(0, 1) * 255).astype(np.uint8).tofile(OUT + "/caustic.r8")
from PIL import Image; Image.fromarray((np.concatenate([cau, rip, nz(34, 2), nz(20, 7)], 1) * 255).clip(0, 255).astype(np.uint8)).save(OUT + "/look.png")
