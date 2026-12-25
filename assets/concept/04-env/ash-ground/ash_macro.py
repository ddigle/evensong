"""The corrupted land's ground (R107, look lane): one seamless 512x512 painting drawn by code in the colours of the ash tiles
(game/art/fable/tiles_grass-ash_f01.png), so that no two pieces of it look alike, as the meadow's (oak-village/src/ground.py).
Run: uv run --with pillow --with numpy python assets/concept/04-env/ash-ground/ash_macro.py  ->  game/art/fable/ash_macro_f01.png"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[4] / "game/art/fable/ash_macro_f01.png"
N = 512
BASE, DUST, PALE = (75, 65, 60), (84, 73, 67), (102, 88, 80)
SCORCH, CRACK = (63, 54, 52), (43, 37, 38)
VIOLET, VIOLET_HI = (92, 42, 138), (126, 62, 184)
BONE, EMBER = (206, 196, 180), (150, 58, 40)
rnd = np.random.default_rng(107)
yy, xx = np.mgrid[0:N, 0:N].astype(float)


def noise(cells, seed):
    """Smooth noise 0..1 that wraps, `cells` of it across the picture."""
    g = np.random.default_rng(seed).random((cells, cells))
    x, y = xx * cells / N, yy * cells / N
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[y0 % cells, x0 % cells], g[y0 % cells, (x0 + 1) % cells]
    c, d = g[(y0 + 1) % cells, x0 % cells], g[(y0 + 1) % cells, (x0 + 1) % cells]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def cracks(step, bend, seed):
    """How far each px is from the border of its piece, for pieces about `step` px wide."""
    r = np.random.default_rng(seed)
    k = N // step
    pts = [((i + r.uniform(0.16, 0.84)) * N / k, (j + r.uniform(0.16, 0.84)) * N / k) for j in range(k) for i in range(k) if r.random() > 0.18]
    x = xx + (noise(32, seed + 1) - 0.5) * bend
    y = (yy + (noise(32, seed + 2) - 0.5) * bend) * 1.35  # seen from the camera's angle the pieces lie flatter
    high = N * 1.35
    one, two = np.full((N, N), 1e9), np.full((N, N), 1e9)
    for px, py in pts:
        dx = np.abs(x - px) % N
        dy = np.abs(y - py * 1.35) % high
        d = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, high - dy))
        two = np.where(d < one, one, np.minimum(two, d))
        one = np.minimum(one, d)
    return two - one


img = np.zeros((N, N, 3), np.uint8)
img[:] = BASE
grain = rnd.random((N, N))
tone = noise(9, 1) * 0.6 + noise(23, 2) * 0.4
img[(tone > 0.56) & (grain < (tone - 0.54) * 9)] = DUST
img[(tone < 0.42) & (grain < (0.44 - tone) * 9)] = SCORCH
wide, fine = cracks(34, 26, 20), cracks(13, 14, 30)
broken = noise(14, 5)
img[(fine < 1.1) & (tone < 0.47) & (broken > 0.45)] = SCORCH
img[(fine < 0.8) & (tone < 0.40) & (broken > 0.5)] = CRACK
line = (wide < 1.7) & (noise(20, 6) > 0.34)
lit = np.roll(np.roll(line, 1, 0), 1, 1) & ~line & (grain > 0.45)  # the lower edge of a crack catches the light
img[lit] = DUST
img[line] = CRACK
for _ in range(1500):  # pebbles and flakes, as on the tiles
    x, y, w = rnd.integers(N), rnd.integers(N), rnd.integers(2, 5)
    c = PALE if rnd.random() < 0.6 else SCORCH
    for i in range(w):
        img[(y - i // 2) % N, (x + i) % N] = c
vein = np.abs(noise(6, 7) - 0.5) < 0.05
img[line & vein] = VIOLET
img[line & vein & (grain > 0.6)] = VIOLET_HI
for c, n in ((BONE, 90), (EMBER, 60)):
    for _ in range(n):
        x, y = rnd.integers(N), rnd.integers(N)
        img[y, x] = c
        if rnd.random() < 0.4:
            img[y, (x + 1) % N] = c
Image.fromarray(img).save(OUT)
