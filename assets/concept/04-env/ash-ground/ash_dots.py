"""The corrupted land's ground where the picture is of whole dots (view "ma", MapCam.dotted): one seamless 2048x1024 painting, a dot of it to a dot of the
screen. It is drawn as the camera has it: 4 dots to a px across, 2 to a px toward the camera, so a crack shows its far wall and the lit lip on its near side.
In the colours of ash_macro.py. Run: uv run --with pillow --with numpy --with scipy python assets/concept/04-env/ash-ground/ash_dots.py [--copy]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
OUT = HERE / "ash_dots_f01.png"
GAME = HERE.parents[3] / "game/art/fable/ash_dots_f01.png"
W, H, PX = 2048, 1024, 512  # dots; px of the ground either way
DEEP, CRACK, SCORCH, LOW, BASE, DUST, PALE, LIGHT = [np.array(c, float) for c in (
    (30, 26, 29), (43, 37, 38), (58, 50, 48), (67, 58, 54), (75, 65, 60), (84, 73, 66), (96, 83, 74), (116, 101, 89))]
STEPS = np.array([SCORCH, LOW, BASE, DUST, PALE])
V_DARK, VIOLET, V_HIGH, V_CORE = [np.array(c, float) for c in ((54, 36, 66), (92, 42, 138), (126, 62, 184), (170, 104, 222))]
EMBER, EMBER_HIGH = np.array((150, 58, 40), float), np.array((206, 104, 52), float)
rnd = np.random.default_rng(1207)
yy, xx = np.mgrid[0:H, 0:W]
gx, gy = (xx + 0.5) / 4.0, (yy + 0.5) / 2.0  # px on the ground


def noise(over, seed, x=None, y=None):
    """Smooth noise 0..1 that wraps, a knot every `over` px of the ground."""
    x, y = gx if x is None else x, gy if y is None else y
    n = max(int(round(PX / over)), 2)
    g = np.random.default_rng(seed).random((n, n))
    x, y = np.mod(x, PX) * n / PX, np.mod(y, PX) * n / PX
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[y0 % n, x0 % n], g[y0 % n, (x0 + 1) % n]
    c, d = g[(y0 + 1) % n, x0 % n], g[(y0 + 1) % n, (x0 + 1) % n]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def plates(step, warp, seed):
    """The ground broken into pieces about `step` px wide: how far each dot is from the nearest border (px), which piece it is in, and which two share that border."""
    r = np.random.default_rng(seed)
    k = PX // step
    pts = np.array([((i + r.uniform(0.08, 0.92)) * PX / k, (j + r.uniform(0.08, 0.92)) * PX / k) for j in range(k) for i in range(k) if r.random() > 0.12])
    x, y = gx.copy(), gy.copy()
    for over, much in warp:
        x += (noise(over, seed + int(over * 7) + 1) - 0.5) * 2 * much
        y += (noise(over, seed + int(over * 7) + 2) - 0.5) * 2 * much
    at = np.stack([np.mod(x, PX), np.mod(y, PX)], -1).reshape(-1, 2)
    _, near = cKDTree(pts, boxsize=PX).query(at, k=5)

    def off(i):
        d = pts[near[:, i]] - at
        return d - np.round(d / PX) * PX
    own = off(0)
    best, who = np.full(len(at), 1e9), np.zeros(len(at), int)
    for i in range(1, 5):
        o = off(i)
        d = ((o ** 2).sum(1) - (own ** 2).sum(1)) / (2 * np.sqrt(((o - own) ** 2).sum(1)) + 1e-9)
        who = np.where(d < best, near[:, i], who)
        best = np.minimum(best, d)
    lo, hi = np.minimum(near[:, 0], who), np.maximum(near[:, 0], who)
    return best.reshape(H, W), near[:, 0].reshape(H, W), (lo * 4099 + hi).reshape(H, W)


def by_edge(edge, seed):
    """A number 0..1 for each border, the same all along it."""
    return np.random.default_rng(seed).random(1 << 16)[(edge * 40503) % (1 << 16)]


def down(a, n=1):
    return np.roll(a, n, 0)


img = np.zeros((H, W, 3))
# --- the bare earth: a tone for each piece, one that drifts, and short dabs of both ------------------------------------------------------
far, piece, edge = plates(30, ((26.0, 4.0), (6.0, 1.3)), 20)
small, bit, seam = plates(11, ((12.0, 2.2), (4.0, 0.8)), 31)
tone = (noise(57, 1) * 0.55 + noise(22, 2) * 0.45 - 0.5) * 1.9 + (by_edge(piece, 3) - 0.5) * 0.34 + (by_edge(bit, 4) - 0.5) * 0.16
dry = noise(41, 5) * 0.6 + noise(15, 6) * 0.4  # where the small cracks are
crumbs = (noise(2.3, 22) - 0.5) * 1.5 + (noise(4.7, 23) - 0.5) * 1.1  # clods, a hand's breadth wide and less
level = np.clip(np.round(2.0 + tone * 2.0 + crumbs), 0, 4).astype(int)
img[:] = STEPS[level]
for n, (lo_w, hi_w), to in ((15000, (2, 7), 1), (15000, (2, 6), -1), (4000, (2, 4), 2)):  # the dabs: a step lighter or darker than what is there
    xs, ys, ws = rnd.integers(0, W, n), rnd.integers(0, H, n), rnd.integers(lo_w, hi_w, n)
    thick = rnd.random(n) < 0.3
    for x, y, w, t in zip(xs, ys, ws, thick):
        here = level[y, x]
        c = STEPS[min(max(here + to, 0), 4)] if 0 <= here + to <= 4 else STEPS[here]
        img[y, (x + np.arange(w)) % W] = c
        if t:
            img[(y + 1) % H, (x + 1 + np.arange(max(w - 3, 1))) % W] = c
# --- hairlines round the small bits, where it is driest ------------------------------------------------------------------------------------
hair = (small < 0.17 + 0.10 * noise(7, 8)) & (dry > 0.5) & (by_edge(seam, 9) > 0.28)
img[down(hair) & ~hair] = PALE
img[hair] = SCORCH
worn = hair & (noise(9, 10) > 0.52)
img[worn] = CRACK
# --- the cracks: wide and narrow ones, each thinning out somewhere -----------------------------------------------------------------------------
live = noise(73, 11) * 0.65 + noise(31, 12) * 0.35  # where the land is corrupted to the bone: whole stretches of cracks burn there
own = by_edge(edge, 13)
wide = np.where(own < 0.2, 0.0, 0.16 + 0.95 * own ** 2) * np.clip((noise(17, 14) - 0.22) * 2.6, 0, 1.25)
burn = np.clip((live - 0.54) * 6.5, 0, 1)
wide += burn * (0.36 + 0.80 * noise(19, 15) ** 1.5 - wide)  # there a crack is as wide as the next one it runs into: by the place, not by which border it is
crack = far < wide
deep = far < wide - 0.34
lip = (down(crack) | down(crack, 2) & (noise(5, 16) > 0.5)) & ~crack  # the near side catches the light
near = np.roll(crack, -1, 0) & ~crack  # and the far side falls off toward it
img[near] = img[near] * 0.86
img[lip] = PALE
img[down(crack) & ~crack & (noise(4, 17) > 0.45)] = LIGHT
img[crack] = CRACK
img[deep] = DEEP
img[crack & ~down(crack)] = SCORCH  # its far wall
# --- and what burns in them --------------------------------------------------------------------------------------------------------------------------
hot = burn > 0.35
glow = (far < wide + 0.55) & ~crack & hot & (rnd.random((H, W)) < 0.62)
img[glow] = img[glow] * 0.45 + V_DARK * 0.55
img[crack & hot] = V_DARK
live_on = np.clip((burn - 0.35) / 0.5, 0, 1)  # it thins out and darkens toward its ends
heart = (far < np.maximum((wide - 0.12) * live_on, 0.13)) & (burn > 0.45)
img[heart] = VIOLET
heart2 = (far < np.maximum((wide - 0.36) * live_on, 0.09)) & (burn > 0.7) & (noise(6, 18) > 0.34)
img[heart2 & (wide > 0.42)] = V_HIGH
img[(far < wide * live_on - 0.62) & hot & (noise(5, 19) > 0.5)] = V_CORE
# --- pebbles and cinders, each with its light side and its shade --------------------------------------------------------------------------------
STONES = ["""
.LL.
LPPD
SDDS
.ss.""", """
.LPD.
LPPDD
PPDDS
SDDSS
.sss.""", """
LP
DS
ss""", """
..LLP..
.LPPPD.
LPPPDDS
PPDDDSS
.SSSSSs
..ssss."""]
INKS = {"L": LIGHT + 12, "P": PALE, "D": DUST, "S": SCORCH}
where = noise(37, 21)
n = 0
while n < 900:
    x, y = rnd.integers(0, W), rnd.integers(0, H)
    if where[y, x] < 0.42 + 0.2 * rnd.random() or crack[y, x]:
        continue
    n += 1
    dark = rnd.random() < 0.35  # a cinder
    rows = STONES[rnd.choice(4, p=(0.3, 0.17, 0.48, 0.05))].strip("\n").split("\n")
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == ".":
                continue
            p = ((y + j) % H, (x + i) % W)
            img[p] = img[p] * 0.72 if ch == "s" else INKS[ch] * (0.56 if dark else 1.0)
for _ in range(150):  # what still glimmers
    x, y = rnd.integers(0, W), rnd.integers(0, H)
    img[y, x] = EMBER_HIGH
    img[y, (x + 1) % W] = EMBER
    if rnd.random() < 0.4:
        img[(y + 1) % H, x] = EMBER
out = Image.fromarray(np.clip(np.round(img), 0, 255).astype(np.uint8))
out.save(OUT, optimize=True)
if "--copy" in sys.argv:
    GAME.write_bytes(OUT.read_bytes())
print(OUT.stat().st_size, len(np.unique(np.asarray(out).reshape(-1, 3), axis=0)), "colours; mean", np.asarray(out).reshape(-1, 3).mean(0).round(1))
