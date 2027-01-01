"""The meadow where the picture is of whole dots (view "ma", MapCam.dotted): one seamless 2048x1024 painting, a dot of it to a dot of the screen, drawn as the
camera has it (4 dots to a px of the ground across, 2 toward the camera), so its blades stand up. In the olive of the flat game's meadow
(game/art/oak_village/grass_macro.png), which the river village's fields turn green (zone.gdshaderinc, leafy), and as light as that in the mean.
Run: uv run --with pillow --with numpy python assets/concept/04-env/meadow/meadow_dots.py [--copy]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE / "meadow_dots_f01.png"
GAME = HERE.parents[3] / "game/art/fable/meadow_dots_f01.png"
W, H, PX = 2048, 1024, 512
# dark to light: the shade between the blades, the turf's four tones, its lit tips
TONES = np.array([(92, 84, 30), (112, 101, 37), (129, 115, 44), (143, 126, 50), (156, 138, 55), (170, 151, 60), (188, 170, 68), (208, 192, 84)], float)
PETAL, PETAL_LOW = np.array((244, 240, 226), float), np.array((196, 190, 178), float)
EYE = np.array((240, 132, 36), float)    # so red that the shaders do not take it for a leaf (leafy, zone.gdshaderinc)
rnd = np.random.default_rng(127)
yy, xx = np.mgrid[0:H, 0:W]
gx, gy = (xx + 0.5) / 4.0, (yy + 0.5) / 2.0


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


def even(a):
    """`a` by rank: as much of every value, 0..1."""
    r = np.empty(a.size)
    r[np.argsort(a, axis=None)] = np.linspace(0.0, 1.0, a.size)
    return r.reshape(a.shape)


# --- where it is light and where dark, and where it stands thick. Every edge of these is cut into blades: each column of dots has it a little higher or lower
column = np.random.default_rng(13).random(W)
cut = gy + 9.0 * (column[xx] * 0.6 + np.random.default_rng(14).random(W // 4)[xx // 4] * 0.4)
light = even(noise(84, 1, gx, cut) + 0.6 * noise(36, 2, gx, cut) + 0.45 * noise(13, 3, gx, cut) + 0.3 * noise(5, 15, gx, cut))
thick = even(noise(52, 4) + 0.8 * noise(19, 5) + 0.4 * noise(8, 6))
bloom = even(noise(72, 7) + 0.9 * noise(16, 8))
tone = 1.9 + 2.6 * light  # the turf's tone, in TONES
img = np.round(tone - 0.5).astype(int)
petals = np.zeros((H, W), int)


def dab(n, wide, by, high=1):
    """Short strokes across, a tone over or under what is there, as the camera sees turf that is trodden down."""
    x, y, w = rnd.integers(0, W, n), rnd.integers(0, H, n), rnd.integers(wide[0], wide[1] + 1, n)
    bend = rnd.integers(2, 5, n)
    for k in range(wide[1]):
        on = k < w
        r, c = np.mod(y - k // bend, H)[on], np.mod(x + k, W)[on]
        img[r, c] = np.round(tone[y[on], x[on]] - 0.5 + by).astype(int)


dab(21000, (3, 9), -1)
dab(17000, (3, 9), 1)
dab(3500, (3, 7), -2)
dab(3000, (2, 5), 2)

# --- the tufts, from the back to the front: each a fan of blades out of one foot, dark there and light at the tips
n = 9000
ty, tx = np.sort(rnd.integers(-24, H, n)), rnd.integers(0, W, n)
for y, x in zip(ty, tx):
    r = y % H
    much = thick[r, x]
    if rnd.random() > 0.09 + 0.8 * max(much - 0.4, 0.0) / 0.6:
        continue
    half = rnd.integers(3, 6 + int(9 * much * much))
    tall = rnd.integers(4, 7 + int(9 * much * much))
    base = tone[r, x] - 0.5 + rnd.normal(0.0, 0.3)
    for c in range(-half, half + 2):  # its shade on the turf
        for d in (1, 2) if abs(c) < half - 1 else (1,):
            img[(r + d) % H, (x + c) % W] = int(round(base - 1.2))
    for c in rnd.permutation(np.arange(-half, half + 1)):
        if rnd.random() < 0.12:
            continue
        side = c / (half + 0.5)
        high = max(int(round(tall * (1.0 - 0.55 * side * side) * rnd.uniform(0.55, 1.1))), 2)
        lean = 0.6 * side + rnd.uniform(-0.15, 0.15)
        shade = base + rnd.choice((-0.8, 0.0, 0.8)) - 0.6 * side
        for k in range(high):
            q = (r - k) % H, int(x + c + round(lean * k)) % W
            img[q] = int(round(shade - 1.9 + 3.9 * (k + 1) / high))

# --- daisies in small groups, each with its eye and leaves under it: single dots looked like stuck ones
DAISIES = ((".11.", "1331", ".22.", "gddg"), (".1.", "131", ".2.", "gdg"), (".11.", "1331", "1221", ".dd."))
for y0, x0 in zip(rnd.integers(0, H, 900), rnd.integers(0, W, 900)):
    if bloom[y0, x0] < 0.9 or rnd.random() > 0.34:
        continue
    for k in range(rnd.integers(2, 6)):
        y, x = y0 + int(rnd.normal(0, 7)), x0 + int(rnd.normal(0, 15))
        for dy, row in enumerate(DAISIES[rnd.integers(0, 3)]):
            for dx, what in enumerate(row):
                at = (y + dy) % H, (x + dx) % W
                if what in "123":
                    petals[at] = int(what)
                elif what != "." and petals[at] == 0:
                    img[at] = 6 if what == "g" else 1

img = np.clip(img, 0, len(TONES) - 1)
out = TONES[img]
out[petals == 1], out[petals == 2], out[petals == 3] = PETAL, PETAL_LOW, EYE
if __name__ == "__main__":
    print("mean", out.reshape(-1, 3).mean(0).round(1), "sd", out.reshape(-1, 3).std(0).round(1))
    Image.fromarray(out.astype(np.uint8)).quantize(32).save(OUT, optimize=True)
    if "--copy" in sys.argv:
        GAME.write_bytes(OUT.read_bytes())
