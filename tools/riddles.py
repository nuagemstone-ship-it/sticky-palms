"""Turns the pictures from tests/riddles.tscn into old drawings on parchment with a red X:  python tools/riddles.py <folder with the pictures>"""
import sys, json, os, numpy as np, cv2
IN = sys.argv[1]; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "cave"); J = json.load(open(IN + "/riddles.json")); g = np.random.default_rng(5); W, H = 512, 448
paper = cv2.resize(g.normal(0, 1, (14, 16)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC) * .5 + cv2.resize(g.normal(0, 1, (60, 70)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC) * .3
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); e = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)); edge = np.clip(1 - e / 46, 0, 1) ** 1.6
base = np.array([238, 216, 168], np.float32) + paper[..., None] * np.array([7, 8, 9]) - edge[..., None] * np.array([70, 82, 84])
for n, (px, py) in J.items():
    a = cv2.cvtColor(cv2.imread(f"{IN}/{n}.png"), cv2.COLOR_BGR2RGB); a = cv2.resize(a, (W, H), interpolation=cv2.INTER_AREA); s = cv2.bilateralFilter(a, 9, 45, 9)
    l = cv2.cvtColor(s, cv2.COLOR_RGB2GRAY).astype(np.float32); lo, hi = np.percentile(l, (2, 98)); l = np.clip((l - lo) / max(hi - lo, 1), 0, 1) ** .75; tone = np.floor(l * 5 + .5) / 5   # five washes of ink
    hsv = cv2.cvtColor(s, cv2.COLOR_RGB2HSV); hsv[..., 1] = np.clip(hsv[..., 1].astype(np.float32) * .9, 0, 255); hsv[..., 2] = 230; hue = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB).astype(np.float32) / 255
    gx = sum(np.abs(cv2.Sobel(s[..., k].astype(np.float32), cv2.CV_32F, 1, 0, ksize=3)) + np.abs(cv2.Sobel(s[..., k].astype(np.float32), cv2.CV_32F, 0, 1, ksize=3)) for k in range(3)); line = np.clip((cv2.GaussianBlur(gx, (0, 0), .8) - 90) / 320, 0, 1) ** .8
    ink = np.array([74, 44, 30], np.float32); wash = .30 + .70 * tone; o = base * (wash[..., None] * .86 + .14) * (1 - .34 + .34 * hue / hue.mean(2, keepdims=True).clip(.3)); o = o * (1 - line[..., None] * .85) + ink * line[..., None] * .85
    fade = np.clip(e / 34 - .25 + paper * .16, 0, 1)[..., None]; o = o * fade + base * (1 - fade)
    x, y = int(px * W), int(py * H); r = 21; o = np.ascontiguousarray(np.clip(o, 0, 255).astype(np.uint8))
    for (dx, dy) in ((1, .82), (1, -.86)):
        for t, c in ((13, (110, 24, 16)), (8, (222, 48, 34))): cv2.line(o, (int(x - r * dx), int(y - r * dy)), (int(x + r * dx), int(y + r * dy)), c, t, cv2.LINE_AA)
    cv2.imwrite(f"{OUT}/{n}.png", cv2.cvtColor(o, cv2.COLOR_RGB2BGR))
print(len(J), "drawings")
