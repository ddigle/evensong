"""The floor pieces where the picture is of whole dots (view "ma"), four dots to a px: the last 16 rows of build_fine_f01.png. Broad worn slabs, a round of 4 x 4 tiles
(BuildView.FLOOR_PHASES), and for each side where the paving ends a line of trodden earth.
Run after walls_fine.py: uv run --with pillow --with numpy python assets/concept/04-env/fable-stations/src/floors_fine.py [--copy]"""
import sys

import numpy as np
from PIL import Image
from walls_fine import GAME, GAP, MORTAR, SHEET, STONE, T, moss, noise

Y = 704
N = 4 * T
EARTH = [np.array(c, float) for c in ((58, 46, 38), (78, 62, 48), (98, 79, 58))]


def slabs(seed):
    """Cells of a 8 x 8 grid (32 dots each) joined into slabs of 1x1 to 2x2 of them, then their borders moved a little: (x0, y0, x1, y1) that wrap."""
    r = np.random.default_rng(seed)
    n = 8; own = -np.ones((n, n), int); out = []
    for y in range(n):
        for x in range(n):
            if own[y, x] >= 0:
                continue
            for w, h in [((2, 2), (2, 1), (1, 2), (1, 1)), ((2, 1), (1, 2), (1, 1)), ((1, 2), (2, 1), (1, 1))][r.integers(0, 3)]:
                cells = [((y + j) % n, (x + i) % n) for j in range(h) for i in range(w)]
                if all(own[c] < 0 for c in cells):
                    for c in cells: own[c] = len(out)
                    out.append((x, y, w, h)); break
    return out


def paving():
    r = np.random.default_rng(8)
    cell = N / 8
    wx = np.round(r.uniform(-4, 4, 8)); wy = np.round(r.uniform(-4, 4, 8))   # where the grid's lines lie
    line = lambda i, w: i * cell + w[i % 8]
    yy, xx = np.mgrid[0:N, 0:N].astype(float) + 0.5
    wob = (noise(N, N, 9, 1) - 0.5) * 2.0 + (noise(N, N, 4, 2) - 0.5) * 1.4
    grain = (noise(N, N, 3, 3) - 0.5) * 1.1 + (noise(N, N, 10, 4) - 0.5) * 1.6
    img = np.zeros((N, N, 3)); img[:] = MORTAR; best = np.full((N, N), -9.0)
    for k, (x, y, w, h) in enumerate(slabs(21)):
        x0, x1, y0, y1 = line(x, wx), line(x + w, wx), line(y, wy), line(y + h, wy)
        tone = r.choice([-0.7, -0.3, 0.0, 0.0, 0.3, 0.7]); tilt = r.uniform(-0.5, 0.5, 2)
        crack = r.random() < 0.3 and w * h > 1; steep = r.choice([-0.9, -0.5, -0.2, 0.2, 0.45])
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                cx, cy, hw, hh = (x0 + x1) / 2 + ox, (y0 + y1) / 2 + oy, (x1 - x0) / 2 - 1.3, (y1 - y0) / 2 - 1.3
                if abs(cx - N / 2) > N / 2 + hw + 2 or abs(cy - N / 2) > N / 2 + hh + 2: continue
                dx, dy = xx - cx, yy - cy; s = 3.5
                qx, qy = np.abs(dx) - hw + s, np.abs(dy) - hh + s
                inside = s - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - np.minimum(np.maximum(qx, qy), 0) + wob
                on = (inside > 0) & (inside > best); best[on] = inside[on]
                lv = 3.35 + tone + grain * 0.7 + tilt[0] * dx / hw + tilt[1] * dy / hh
                lv = lv + np.where((inside < 2.0) & ((dx < -hw + 2.5) | (dy < -hh + 2.5)), 1.1, 0) - np.where((inside < 2.0) & ((dx > hw - 2.5) | (dy > hh - 2.5)), 1.0, 0)
                if crack:
                    path = dx - hw * 0.15 + np.cumsum(noise(N, N, 5, 300 + k)[:, k:k + 1] - 0.5, 0) * 1.5 + steep * dy
                    c = (np.abs(path) < 0.8); lv = np.where(c, 0.6, np.where((path >= 0.8) & (path < 1.9), lv + 0.8, lv))
                img[on] = np.array(STONE)[np.clip(np.round(lv), 0, 6).astype(int)][on]
    img[(best < -0.5) & (np.roll(best, 1, 0) > -0.5)] = GAP
    r2 = np.random.default_rng(77).random((N, N))
    for y, x in np.argwhere((r2 > 0.9982) & (best > 4)):
        n = int(3 + r2[y, x] * 1e5 % 4)
        for i in range(n): img[y, (x + i) % N] = STONE[1]; img[(y + 1) % N, (x + i) % N] = STONE[5]
    moss(img, best, np.clip(1.25 - best / 3.5, 0.3, 1.0), 40, 0.36)
    return img, best


def rows():
    img, _ = paving()
    out = np.zeros((16 * T, 16 * T, 4)); out[..., 3] = 255
    yy, xx = np.mgrid[0:T, 0:T]
    edge = (noise(N, N, 8, 51) - 0.5) * 5 + (noise(N, N, 3, 52) - 0.5) * 2.5
    dirt = noise(N, N, 2.5, 53)
    for p in range(16):
        px, py = (p % 4) * T, (p // 4) * T
        for m in range(16):
            one = img[py:py + T, px:px + T].copy(); e = edge[py:py + T, px:px + T]; g = dirt[py:py + T, px:px + T]
            far = np.full((T, T), 99.0)
            for bit, d in ((1, yy), (2, T - 1 - xx), (4, T - 1 - yy), (8, xx)):
                if not m & bit: far = np.minimum(far, d)
            on = far + e < 2.6
            one[on] = np.array(EARTH)[np.clip((g * 3).astype(int), 0, 2)][on]
            lip = (far + e >= 2.6) & (far + e < 4.0); one[lip] = one[lip] * 0.55 + STONE[1] * 0.45
            out[p * T:(p + 1) * T, m * T:(m + 1) * T, :3] = one
    return out


if __name__ == "__main__":
    im = np.array(Image.open(SHEET).convert("RGBA")).astype(float)
    im[Y:Y + 16 * T] = rows()
    Image.fromarray(np.clip(np.round(im), 0, 255).astype(np.uint8)).save(SHEET, optimize=True)
    if "--copy" in sys.argv:
        GAME.write_bytes(SHEET.read_bytes())
