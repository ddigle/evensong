"""Tilled soil where the picture is of whole dots (view "ma", MapCam.dotted): four tiles by four, 64 dots to a tile, that go on into each other; dry ones above,
watered ones below. Three furrows to a tile along the map's x, as in the river village's garden, a ridge under the plant in the middle. The edges are not in it
(game/world/wild_edge.gdshader). Run: uv run --with pillow --with numpy python assets/concept/04-env/meadow/soil_dots.py [--copy]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE / "soil_dots_f01.png"
GAME = HERE.parents[3] / "game/art/fable/soil_dots_f01.png"
N, TILE = 256, 64
DRY = np.array([(58, 41, 36), (74, 53, 43), (91, 67, 52), (108, 81, 60), (122, 93, 67), (138, 106, 75), (158, 126, 90)], float)
WET = np.array([(38, 25, 20), (50, 33, 25), (62, 42, 30), (74, 50, 35), (85, 58, 40), (98, 69, 48), (122, 94, 74)], float)
rnd = np.random.default_rng(41)
yy, xx = np.mgrid[0:N, 0:N].astype(float)


def noise(over, seed, x=None, y=None):
    """Smooth noise -1..1 that wraps, a knot every `over` dots."""
    x, y = xx if x is None else x, yy if y is None else y
    nx, ny = (max(int(round(N / o)), 2) for o in (over if isinstance(over, tuple) else (over, over)))
    g = np.random.default_rng(seed).random((ny, nx))
    x, y = np.mod(x, N) * nx / N, np.mod(y, N) * ny / N
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[y0 % ny, x0 % nx], g[y0 % ny, (x0 + 1) % nx]
    c, d = g[(y0 + 1) % ny, x0 % nx], g[(y0 + 1) % ny, (x0 + 1) % nx]
    return ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy) * 2 - 1


# --- how high it lies (dots): the ridges, which wander a little, and the clods on them
step = TILE / 3.0
ridge = np.cos((yy + 0.5 - TILE / 2 + 2.6 * noise(42, 1) + 1.2 * noise(13, 2)) * 2 * np.pi / step)
high = 3.1 * ridge + 1.3 * noise((18, 8), 3) + 0.8 * noise((7, 5), 4)
for _ in range(520):
    x, y, r = rnd.uniform(0, N), rnd.uniform(0, N), rnd.choice((2.2, 2.8, 3.6, 5.0), p=(0.4, 0.3, 0.2, 0.1))
    dx, dy = (xx - x + N / 2) % N - N / 2, (yy - y + N / 2) % N - N / 2
    d = (dx / (1.25 * r)) ** 2 + (dy / r) ** 2
    high = np.maximum(high, np.where(d < 1, high + 0.55 * r * np.sqrt(np.maximum(1 - d, 0)), high))

# --- the light: from the map's west (the picture's upper left), and what faces the camera (south) is lighter than what turns from it
east = (np.roll(high, -1, 1) - np.roll(high, 1, 1)) / 2
south = (np.roll(high, -1, 0) - np.roll(high, 1, 0)) / 2
tone = 3.1 + 0.34 * high + 1.15 * east - 0.95 * south + 0.5 * noise(30, 5)
index = np.clip(np.round(tone), 0, 5).astype(int)
# small stones, and a dark dot under each
for _ in range(26):
    x, y = rnd.integers(0, N), rnd.integers(0, N)
    for dx, dy, v in ((0, 0, 6), (1, 0, 6), (0, 1, 6), (1, 1, 5), (2, 1, 1), (1, 2, 1), (2, 2, 1)):
        index[(y + dy) % N, (x + dx) % N] = v
if __name__ == "__main__":
    out = np.concatenate([DRY[index], WET[index]])
    print("tones", np.bincount(index.ravel(), minlength=7) / index.size)
    print("mean dry", DRY[index].reshape(-1, 3).mean(0).round(), "wet", WET[index].reshape(-1, 3).mean(0).round())
    Image.fromarray(out.astype(np.uint8)).quantize(16).save(OUT, optimize=True)
    if "--copy" in sys.argv:
        GAME.write_bytes(OUT.read_bytes())
