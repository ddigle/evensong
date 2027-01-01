"""The built walls and doors where the picture is of whole dots (view "ma", MapCam.dotted), four dots to a px: the tops, the faces and the doors of
build_fine_f01.png drawn anew, and the grass at a wall's foot (after the faces: Walls3D.GRASS). Its floors stay finer.py's (hd2d-dungeon/src). The sheet's layout is build_f01.png's (game/world/build_view.gd).
A wall has no black line round it: its edges are its own stones, some chipped. Every pattern comes round after 3 tiles across (the tops' after 2 down).
Run after finer.py: uv run --with pillow --with numpy python assets/concept/04-env/fable-stations/src/walls_fine.py [--copy]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
SHEET = HERE.parent / "build_fine_f01.png"
GAME = HERE.parents[4] / "game/art/fable/stations/build_fine_f01.png"
T = 64  # a tile, dots
TOPS, FACES, DOORS = 0, 512, 608
EDGE = 0.55  # dots of a tile's edge that Walls3D cuts off (its -0.13 px): the joints that lie there are as much broader
STONE = [np.array(c, float) for c in ((66, 52, 50), (84, 68, 63), (101, 84, 76), (118, 100, 88), (136, 117, 101), (156, 136, 115), (178, 157, 130))]
MORTAR, GAP = np.array((70, 56, 53), float), np.array((48, 37, 38), float)
GRASS = [np.array(c, float) for c in ((60, 62, 25), (82, 84, 32), (106, 108, 41), (130, 132, 51), (160, 162, 66))]
# What is greener than it is red has the meadow's tint in the game (zone.gdshaderinc leafy(), Walls3D's `reddest`): the grass, whose middle is the meadow's own, not the moss.
MOSS = [np.array(c, float) for c in ((74, 72, 40), (96, 93, 49), (122, 117, 62))]
WOOD = [np.array(c, float) for c in ((58, 32, 28), (82, 46, 34), (104, 61, 40), (126, 78, 48), (150, 98, 60))]
IRON = [np.array(c, float) for c in ((44, 42, 48), (72, 70, 76), (106, 104, 108), (146, 142, 140))]


def noise(w, h, over, seed):
    """Smooth noise 0..1, w x h dots, a knot every `over` of them, that wraps."""
    nx, ny = max(round(w / over), 1), max(round(h / over), 1)
    g = np.random.default_rng(seed).random((ny, nx))
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x, y = (x + 0.5) * nx / w, (y + 0.5) * ny / h
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b, c, d = g[y0 % ny, x0 % nx], g[y0 % ny, (x0 + 1) % nx], g[(y0 + 1) % ny, x0 % nx], g[(y0 + 1) % ny, (x0 + 1) % nx]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def lay(w, h, stones, seed, base, gap=1.5, soft=4.0):
    """Stones (x0, y0, x1, y1, tone) on mortar: each rounded and worn, lit from its upper left, dark at its lower right. They go on over the picture's right edge."""
    r = np.random.default_rng(seed)
    out = np.zeros((h, w, 3)); out[:] = MORTAR
    wob = (noise(w, h, 9, seed + 1) - 0.5) * 2.2 + (noise(w, h, 4, seed + 2) - 0.5) * 1.3
    grain = (noise(w, h, 3, seed + 3) - 0.5) * 1.5 + (noise(w, h, 7, seed + 4) - 0.5) * 1.3
    yy, xx = np.mgrid[0:h, 0:w].astype(float) + 0.5
    best = np.full((h, w), -9.0)
    for x0, y0, x1, y1, tone in stones:
        for off in (-w, 0, w):
            cx, cy, hw, hh = (x0 + x1) / 2 + off, (y0 + y1) / 2, (x1 - x0) / 2 - gap, (y1 - y0) / 2 - gap
            dx, dy = xx - cx, yy - cy
            if y0 % T == 0:  # a tile's edge: the same joint on both sides of it
                cy, hh = cy + EDGE / 2, hh - EDGE / 2; dy = yy - cy
            if y1 % T == 0:
                cy, hh = cy - EDGE / 2, hh - EDGE / 2; dy = yy - cy
            if cx + hw < -3 or cx - hw > w + 3:
                continue
            k = min(soft, hw, hh)
            qx, qy = np.abs(dx) - hw + k, np.abs(dy) - hh + k
            inside = k - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - np.minimum(np.maximum(qx, qy), 0) + wob
            on = (inside > 0) & (inside > best)
            best[on] = inside[on]
            light = np.where((inside < 2.6) & (-dx / hw - dy / hh * 1.3 > 0.25) & (qx + k > k - 3.0) | (inside < 2.6) & (dy < -hh + 3.4), 1.25, 0.0)
            shade = np.where((inside < 2.8) & (dx / hw + dy / hh * 1.3 > 0.55), -1.2, 0.0)
            level = base + tone + light + shade + grain * 0.62 - 0.35 * (dy / hh)
            idx = np.clip(np.round(level), 0, 6).astype(int)
            out[on] = np.array(STONE)[idx[on]]
    edge = (best > -0.2) & (best < 0.8)
    out[edge & (np.roll(best, -1, 0) < 0)] = STONE[0]
    dent = r.random((h, w))
    for y, x in np.argwhere((dent > 0.9978) & (best > 5)):  # chips, each with its lit lip
        n = r.integers(3, 7)
        for i in range(n):
            out[y, (x + i) % w] = STONE[1]
            out[min(y + 1, h - 1), (x + i) % w] = STONE[min(int(base) + 2, 6)]
        out[max(y - 1, 0), (x + 1 + np.arange(max(n - 3, 1))) % w] = STONE[0]
    deep = best < -0.6
    out[deep & (np.roll(best, 1, 0) > -0.6)] = GAP
    return out, best


def courses(w, rows, seed, long):
    """A running bond: rows of (y0, y1), stones about `long` dots, no joint over another."""
    r = np.random.default_rng(seed)
    out, last = [], []
    for y0, y1 in rows:
        for _ in range(200):
            n = max(round(w / (long * r.uniform(0.85, 1.15))), 2)
            cut = np.cumsum(r.uniform(0.65, 1.35, n)); cut = cut / cut[-1] * w + r.uniform(0, w)
            cut = np.sort(cut % w)
            if all(min(abs((a - b + w / 2) % w - w / 2) for b in last) > 6 for a in cut) if last else True:
                break
        last = list(cut)
        for a, b in zip(cut, np.append(cut[1:], cut[0] + w)):
            out.append((a, y0, b, y1, r.choice([-0.9, -0.4, 0.0, 0.0, 0.5, 1.0])))
    return out


def moss(img, best, where, seed, much):
    """Moss in the joints and over the stones' feet where `where` (0..1) is high."""
    h, w = best.shape
    n = noise(w, h, 11, seed) * 0.6 + noise(w, h, 4, seed + 1) * 0.4
    on = n * where > 1 - much
    fine = noise(w, h, 2, seed + 2)
    img[on] = np.array(MOSS)[np.clip((fine[on] * 3.2).astype(int), 0, 2)]
    img[on & ~np.roll(on, 1, 0)] = MOSS[2]
    img[~on & np.roll(on, 1, 0)] *= 0.72


# --- the tops -------------------------------------------------------------------------------------------------------------------------------------
def tops():
    w, h = 3 * T, 2 * T
    rows = ((0, 30), (30, 64), (64, 92), (92, 128))
    img, best = lay(w, h, courses(w, rows, 5, 46), 50, 4.1, 1.4, 5.0)
    moss(img, best, np.ones((h, w)), 60, 0.24)
    out = np.zeros((6 * T, 16 * T, 4)); out[..., 3] = 255
    yy, xx = np.mgrid[0:T, 0:T]
    for p in range(6):
        px, py = (p % 3) * T, (p // 3) * T  # BuildView.phase_of: x + y * 3
        for m in range(16):
            one = img[py:py + T, px:px + T].copy()
            r = np.random.default_rng(700 + p)
            worn = (noise(w, h, 7, 71)[py:py + T, px:px + T] - 0.5) * 5 + 1.6  # how deep the edge is worn
            far = np.full((T, T), 99.0)
            for bit, d in ((1, yy), (2, T - 1 - xx), (4, T - 1 - yy), (8, xx)):
                if not m & bit:
                    far = np.minimum(far, d)
            one[far < 5 + worn * 0.4] = one[far < 5 + worn * 0.4] * 0.45 + STONE[6] * 0.55  # the lit arris
            chip = (far < np.clip(worn - 1.2, 0, 3.0)) | (far < 1)
            one[chip] = STONE[2]
            one[chip & (far < 1) & (worn > 2.2)] = STONE[1]
            out[p * T:(p + 1) * T, m * T:(m + 1) * T, :3] = one
    return out


# --- the faces ------------------------------------------------------------------------------------------------------------------------------------
ROWS = ((0, 15), (15, 32), (32, 48), (48, 65), (65, 80), (80, 97))


def quoins(img, best, left, w, seed):
    """Corner stones up the left or the right edge of a picture, long and short by turns, paler than the wall."""
    st = []
    for i, (y0, y1) in enumerate(ROWS):
        long = 27 if i % 2 else 18
        st.append((-2, y0, long, y1, 0.9 + 0.3 * (i % 3 == 0)) if left else (w - long, y0, w + 2, y1, 0.7 + 0.3 * (i % 3 == 0)))
    q, b = lay(w * 3, 96, [(a + w, c, d + w, e, f) for a, c, d, e, f in st], seed, 3.5, 1.3, 3.0)
    q, b = q[:, w:2 * w], b[:, w:2 * w]
    xx = np.mgrid[0:96, 0:w][1]
    for i, (y0, y1) in enumerate(ROWS):
        long = 27 if i % 2 else 18
        on = (xx < long) if left else (xx >= w - long)
        on[:y0] = False; on[y1:] = False
        img[on] = q[on]; best[on] = b[on]
    line = slice(0, 2) if left else slice(w - 2, w)
    img[:, line] = img[:, line] * 0.5 + STONE[6 if left else 2] * 0.5
    img[:, 0 if left else w - 1] = STONE[5 if left else 1]


def finish(img, best, seed):
    """The light down a face: a lip under the top, damp and moss toward the ground, dark where it stands on it."""
    h, w = best.shape
    yy = np.mgrid[0:h, 0:w][0]
    img[:2] = img[:2] * 0.35 + STONE[6] * 0.65
    img[2] = STONE[4]
    img[3:5] *= np.array([0.62, 0.72])[:, None, None]
    damp = np.clip((yy - 52) / 44, 0, 1)
    img *= (1 - 0.26 * np.round(damp * 5) / 5)[..., None]
    moss(img, best, np.clip((yy - 46) / 50, 0, 1) ** 0.8, seed, 0.40)
    foot = (noise(w, h, 5, seed + 9)[0] * 3 + 1.5).astype(int)
    for x in range(w):
        img[h - foot[x]:, x] = img[h - foot[x]:, x] * 0.5
    img[h - 1] = GAP


def faces():
    w = 3 * T
    out = np.zeros((96, 12 * T, 4)); out[..., 3] = 255
    for kind in range(4):  # BuildView.Face: LONE, LEFT_END, MIDDLE, RIGHT_END
        img, best = lay(w, 96, courses(w, ROWS, 11, 38), 110, 2.6, 1.25, 4.0)
        parts = []
        for k in range(3):
            one, b = img[:, k * T:(k + 1) * T].copy(), best[:, k * T:(k + 1) * T].copy()
            if kind in (0, 1):
                quoins(one, b, True, T, 130)
            if kind in (0, 3):
                quoins(one, b, False, T, 140)
            parts.append((one, b))
        whole, b = np.concatenate([p[0] for p in parts], 1), np.concatenate([p[1] for p in parts], 1)
        finish(whole, b, 150)
        out[:, kind * w:(kind + 1) * w, :3] = whole
    return out


def grass():
    """Blades in tufts at a wall's foot, a round of 3 tiles, seen through between them."""
    w = 3 * T
    out = np.zeros((96, w, 4))
    r = np.random.default_rng(31)
    thick = noise(w, 1, 15, 32)[0]
    for _ in range(330):
        x = int(r.integers(0, w))
        if thick[x] < r.uniform(0.28, 0.75):
            continue
        tall, lean, tone = r.uniform(4, 9) + 9 * max(thick[x] - 0.45, 0) * r.uniform(0.4, 1.8), r.uniform(-0.32, 0.32), r.integers(0, 2)
        for i in range(int(tall)):
            y, at = 95 - i, int(np.floor(x + lean * i * (0.5 + i / tall) + 0.5)) % w
            c = GRASS[min(int(tone + i / tall * 3.2), 4)]
            out[y, at, :3], out[y, at, 3] = c, 255
            if i < tall * 0.45:
                out[y, (at + 1) % w, :3], out[y, (at + 1) % w, 3] = GRASS[max(int(tone + i / tall * 3.2) - 1, 0)], 255
    return out


# --- the doors --------------------------------------------------------------------------------------------------------------------------------------
def arch(x, y):
    """How far inside the doorway a dot is (under 0: outside): 40 wide, 84 high, its head a flat arch."""
    dx = np.abs(x - 31.5)
    top = 12 + 9 * (dx / 20) ** 2.2
    return np.minimum(20 - dx, y - top)


def doors():
    w = 3 * T
    out = np.zeros((96, 8 * T, 4))
    walls = faces()
    yy, xx = np.mgrid[0:96, 0:T].astype(float)
    a = arch(xx, yy)
    planks = [12, 20, 27, 36, 43, 52]
    for kind in range(4):
        one = walls[:, kind * w + T:kind * w + 2 * T, :3].copy()
        # the stones round it, set like the arch
        ang = np.arctan2(xx - 31.5, 44 - yy)
        key = np.where(yy < 30, np.floor((ang + np.pi) / 0.27), 100 + np.floor((yy - 30) / 13.5) + 50 * (xx > 31))
        frame = (a <= 0) & (a > -8.5)
        r = np.random.default_rng(90)
        tone = {k: r.choice([4, 4, 5, 5]) for k in np.unique(key)}
        t = np.vectorize(tone.get)(key) + np.where(a > -2, -1, 0) + np.round((noise(T, 96, 4, 91) - 0.5) * 1.6).astype(int)
        joint = (key != np.roll(key, 1, 1)) & (yy < 30) | (key != np.roll(key, 1, 0)) & (yy >= 30)
        one[frame] = np.array(STONE)[np.clip(t, 1, 6)][frame]
        one[frame & joint] = MORTAR
        one[(a <= -8.5) & (a > -10)] = MORTAR
        one[frame & (a > -1.0)] = GAP
        # the leaf
        leaf = a > 0
        for i in range(5):
            on = leaf & (xx >= planks[i]) & (xx < planks[i + 1])
            g = noise(T, 96 * 1, 3, 200 + i) * 0.5 + np.repeat(noise(T, 96, 2.2, 220 + i)[40:41], 96, 0) * 0.9 + noise(T, 96, 20, 240 + i) * 0.4
            lv = np.clip(np.round(0.4 + g * 2.0 + (0.5 if i % 2 else 0)), 0, 4).astype(int)
            one[on] = np.array(WOOD)[lv][on]
            one[on & (xx == planks[i])] = WOOD[0]
            one[on & (xx == planks[i] + 1)] = WOOD[3]
        one[leaf & (a < 2.2)] = WOOD[0] * 0.7
        one[leaf & (a >= 2.2) & (a < 3.4) & (yy < 24)] = WOOD[0]
        for y in (32, 68):  # iron bands, nailed
            band = leaf & (yy >= y) & (yy < y + 6) & (a > 1)
            one[band] = IRON[1]
            one[band & (yy == y)] = IRON[2]
            one[band & (yy == y + 5)] = IRON[0]
            one[leaf & (yy == y + 6)] *= 0.6
            for i in range(5):
                x = (planks[i] + planks[i + 1]) // 2
                one[y + 2:y + 4, x:x + 2] = IRON[3]
                one[y + 4, x:x + 2] = IRON[0]
        for y in range(46, 58):  # a ring to pull it by
            for x in range(40, 50):
                d = np.hypot(x - 44.5, y - 52)
                if 3.0 < d < 5.0:
                    one[y, x] = IRON[3] if x + y < 96 else IRON[2]
                elif 2.0 < d <= 3.0 and y > 52:
                    one[y, x] *= 0.6
        one[45:48, 43:47] = IRON[2]; one[45, 43:47] = IRON[3]
        one[92:95][leaf[92:95]] = WOOD[0] * 0.6
        out[:, kind * T:(kind + 1) * T, :3] = one; out[:, kind * T:(kind + 1) * T, 3] = 255
        # open: the leaf folded against the near jamb; the rest is the opening
        o = np.zeros((96, T, 4))
        fold = (xx >= 9) & (xx < 20) & (yy >= 12 - (xx - 9) * 0.5 + 6) & (yy < 94)
        lv = np.clip(np.round(1.0 + noise(T, 96, 3, 260) * 1.5 + np.where(xx < 13, 1, 0) - np.where(xx > 17, 1, 0)), 0, 4).astype(int)
        o[fold, :3] = np.array(WOOD)[lv][fold]; o[fold, 3] = 255
        o[fold & ((xx == 9) | (xx == 19)), :3] = WOOD[0] * 0.7
        for y in (32, 68):
            b = fold & (yy >= y) & (yy < y + 6)
            o[b, :3] = IRON[1]; o[b & (yy == y), :3] = IRON[2]; o[b & (yy == y + 5), :3] = IRON[0]
        jamb = xx < 8
        jl = np.clip(4 + np.round((noise(T, 96, 4, 91) - 0.5) * 2).astype(int), 2, 6)
        o[jamb, :3] = np.array(STONE)[jl][jamb]; o[jamb, 3] = 255
        o[jamb & (np.mod(yy, 14) < 1.5), :3] = MORTAR
        o[jamb & (xx == 7), :3] = GAP
        right = xx >= 62
        o[right, :3] = STONE[2]; o[right, 3] = 255
        out[:, (4 + kind) * T:(5 + kind) * T] = o
    return out


if __name__ == "__main__":
    im = np.array(Image.open(SHEET).convert("RGBA")).astype(float)
    im[TOPS:TOPS + 6 * T] = tops()
    im[FACES:FACES + 96, :12 * T] = faces()
    im[FACES:FACES + 96, 12 * T:15 * T] = grass()
    im[DOORS:DOORS + 96, :8 * T] = doors()
    Image.fromarray(np.clip(np.round(im), 0, 255).astype(np.uint8)).save(SHEET, optimize=True)
    if "--copy" in sys.argv:
        GAME.write_bytes(SHEET.read_bytes())
