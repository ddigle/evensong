"""The dungeons' floors and the second one's corruption (R107, look lane): seamless 512x512 paintings drawn by code in the colours of the tiles
they stand in for (tiles_dungeon1_f01, tiles_dungeon2_f01, tiles_corrupt_f01_overlay), so that no two pieces of a floor look alike.
Run: uv run --with pillow --with numpy python assets/concept/04-env/cave-ground/cave_macros.py  ->  game/art/fable/{cave1,cave2,corrupt}_macro_f01.png"""
from pathlib import Path

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[4] / "game/art/fable"
N = 512
yy, xx = np.mgrid[0:N, 0:N].astype(float)


def noise(cells, seed, x=xx, y=yy):
    g = np.random.default_rng(seed).random((cells, cells))
    u, v = (x % N) * cells / N, (y % N) * cells / N
    i, j = u.astype(int), v.astype(int)
    f, h = u - i, v - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    n = lambda a, b: g[b % cells, a % cells]
    return (n(i, j) * (1 - f) + n(i + 1, j) * f) * (1 - h) + (n(i, j + 1) * (1 - f) + n(i + 1, j + 1) * f) * h


def line(n):
    """How many px each place of noise `n` is from the line where it crosses its middle: a line of one width wherever it runs."""
    m = n - 0.5
    slope = np.hypot(np.roll(m, -1, 1) - np.roll(m, 1, 1), np.roll(m, -1, 0) - np.roll(m, 1, 0)) / 2
    return np.abs(m) / np.maximum(slope, 0.006)


def stones(step, bend, seed):
    """Per px: how far from its stone's border, and which stone."""
    r = np.random.default_rng(seed)
    k = N // step
    pts = [((i + r.uniform(0.15, 0.85)) * N / k, (j + r.uniform(0.15, 0.85)) * N / k) for j in range(k) for i in range(k)]
    x, y = xx + (noise(32, seed + 1) - 0.5) * bend, (yy + (noise(32, seed + 2) - 0.5) * bend) * 1.35
    high = N * 1.35
    one, two, who = np.full((N, N), 1e9), np.full((N, N), 1e9), np.zeros((N, N), int)
    for n, (px, py) in enumerate(pts):
        dx, dy = np.abs(x - px) % N, np.abs(y - py * 1.35) % high
        d = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, high - dy))
        two = np.where(d < one, one, np.minimum(two, d))
        who = np.where(d < one, n, who)
        one = np.minimum(one, d)
    return two - one, who


def slabs(seed):
    """Laid slabs in uneven rows: distance to the seam, which slab."""
    r = np.random.default_rng(seed)
    edge, who, y, n = np.zeros((N, N)), np.zeros((N, N), int), 0, 0
    while y < N:
        high = int(r.integers(12, 19))
        high = N - y if N - y < high + 12 else high
        cuts = [int(r.integers(0, 24))]
        while cuts[-1] < cuts[0] + N - 34:
            cuts.append(cuts[-1] + int(r.integers(16, 31)))
        for a, b in zip(cuts, cuts[1:] + [cuts[0] + N]):
            for px in range(a, b):
                for py in range(y, y + high):
                    corner = min(px - a, b - 1 - px) + min(py - y, y + high - 1 - py)
                    edge[py, px % N] = 0 if corner < 2 else min(px - a, py - y)
                    who[py, px % N] = n
            n += 1
        y += high
    return edge, who


def paint(floor, name, seed, laid, base, low, high, seam, bit, moss=None):
    r = np.random.default_rng(seed)
    img = np.zeros((N, N, 3), np.uint8)
    img[:] = base
    grain, tone = r.random((N, N)), noise(8, seed + 3) * 0.6 + noise(21, seed + 4) * 0.4
    img[(tone < 0.42) & (grain < (0.44 - tone) * 5)] = low
    img[(tone > 0.58) & (grain < (tone - 0.56) * 5)] = high
    edge, who = floor
    ids = who.max() + 1
    mid = np.zeros(ids)
    np.add.at(mid, who.ravel(), (noise(7, seed + 5) * 0.75 + r.random(ids)[who] * 0.25).ravel())
    mid /= np.maximum(np.bincount(who.ravel(), minlength=ids), 1)
    here = mid[who] > laid  # the slabs that still show; earth over the others
    shade = np.random.default_rng(seed + 9).random(ids)[who]
    img[here & (shade > 0.66)] = high
    img[here & (shade < 0.22)] = low
    border = (edge < 1) if edge.max() < 40 and name.startswith("cave2") else (edge < 1.5)
    worn = noise(26, seed + 6) > 0.3
    img[here & border & worn] = seam
    under = np.roll(here & border & worn, 1, 0) & here & ~border
    img[under & (grain > 0.35)] = high
    crack = (line(noise(11, seed + 7)) < 0.6) & (noise(13, seed + 8) > 0.64)
    img[crack] = seam
    if moss:
        img[(noise(10, seed + 11) > 0.66) & here & (border | (grain > 0.9))] = moss
    for _ in range(420):
        x, y, w = r.integers(N), r.integers(N), r.integers(1, 4)
        for i in range(w):
            img[y, (x + i) % N] = bit if r.random() < 0.5 else low
    Image.fromarray(img).save(ART / name)


paint(stones(24, 12, 40), "cave1_macro_f01.png", 41, 0.56, (116, 95, 76), (109, 89, 71), (123, 102, 82), (92, 72, 54), (139, 116, 92))
paint(slabs(50), "cave2_macro_f01.png", 51, 0.47, (107, 94, 79), (101, 88, 75), (113, 100, 83), (80, 69, 61), (122, 106, 88), (84, 86, 57))

# the corruption: roots over a dark skin, swollen where they meet
img = np.zeros((N, N, 4), np.uint8)
img[:] = (46, 34, 48, 255)
g = np.random.default_rng(60).random((N, N))
bx, by = xx + (noise(18, 61) - 0.5) * 34, (yy + (noise(18, 62) - 0.5) * 34) * 1.0
skin = noise(30, 63)
img[(skin > 0.5) & (g < (skin - 0.46) * 5)] = (58, 42, 64, 255)
near = np.full((N, N), 1e9)
for cells, seed, wide in ((13, 64, 2.8), (24, 65, 2.0), (40, 66, 1.3)):
    d = line(noise(cells, seed, bx, by))
    w = wide * (0.45 + 1.1 * noise(24, seed + 40))
    on = noise(12, seed + 20) > (0.2 if cells < 30 else 0.42)
    near = np.where(on, np.minimum(near, d), near)
    img[(d < w) & on] = (67, 41, 79, 255)
    core = (d < w * 0.5) & on
    img[core] = (94, 58, 107, 255)
    img[core & ~np.roll(core, 1, 0) & (g > 0.3) & (noise(14, seed + 30) > 0.45)] = (125, 80, 144, 255)
img[(near > 2.5) & (near < 6) & (noise(20, 67) > 0.66) & (g < 0.4)] = (79, 90, 44, 255)
r = np.random.default_rng(68)
for _ in range(110):
    img[r.integers(N), r.integers(N)] = (196, 188, 172, 255)
Image.fromarray(img).save(ART / "corrupt_macro_f01.png")
