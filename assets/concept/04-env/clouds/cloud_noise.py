"""The clouds' shade that drifts over the land by day (R107, look lane): 128x128 seamless smooth noise, drawn by code. Read by view3d/zone.gdshaderinc.
Run: uv run --with pillow --with numpy python assets/concept/04-env/clouds/cloud_noise.py  ->  game/art/fable/cloud_noise_f01.png"""
from pathlib import Path

import numpy as np
from PIL import Image

N = 128
y, x = np.mgrid[0:N, 0:N].astype(float)
all_ = np.zeros((N, N))
for cells, share in ((3, 0.6), (7, 0.27), (15, 0.13)):
    g = np.random.default_rng(cells).random((cells, cells))
    u, v = x * cells / N, y * cells / N
    i, j = u.astype(int), v.astype(int)
    f, h = u - i, v - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    n = lambda a, b: g[b % cells, a % cells]
    all_ += share * ((n(i, j) * (1 - f) + n(i + 1, j) * f) * (1 - h) + (n(i, j + 1) * (1 - f) + n(i + 1, j + 1) * f) * h)
all_ = (all_ - all_.min()) / (all_.max() - all_.min())
Image.fromarray((all_ * 255).astype(np.uint8)).save(Path(__file__).resolve().parents[4] / "game/art/fable/cloud_noise_f01.png")
