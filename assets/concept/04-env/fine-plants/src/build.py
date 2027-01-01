"""What grows on a field and what is picked in the open, as fine as the turned look's figures (64 dots to a tile). By code alone.

  python build.py            -> plants_f01.png beside src/
  python build.py --copy     -> and into game/art/fable/

A cell is CELL dots, its foot on the lower edge, the plant about its middle column. Three rows a kind (healing, buff, poison), each a plant of its own;
columns: the stages 0..4, withered, the wild one, and the seed's mound on watered soil.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

CELL = 80
COLS = 8
VARIANTS = 3
HERE = Path(__file__).resolve().parent.parent
GREEN = ["#16270f", "#23401a", "#34601f", "#4c8429", "#6ba53a", "#93c457"]
BLADE = ["#142512", "#1f3f1d", "#2f5e2a", "#457f3a", "#639f4d", "#8cbf68"]
GOLD = ["#352408", "#5b3f0c", "#856011", "#ad841a", "#cfa72e", "#ecd062"]
DRY = ["#29230f", "#443b1d", "#625631", "#81744a", "#a09365", "#bfb488"]
RED = ["#4a0c12", "#7d1218", "#b01d1f", "#d93a2e", "#f47a5c", "#ffd0b0"]
ORANGE = ["#6a2106", "#a83c08", "#d9640f", "#f38a1c", "#ffb347", "#ffe08e"]
WINE = ["#3a0c10", "#611216", "#8c1d1a", "#b03320", "#cf5a34", "#e8936a"]
SOIL = ["#3a2924", "#4a352b", "#5b4334", "#6c513c", "#836447", "#9d7b57"]    # the tilled ground's own (../../meadow/soil_dots.py), dry and watered
WET = ["#261914", "#322119", "#3e2a1e", "#4a3223", "#5a3e2c", "#6c4e37"]


MOST = 215  # as on the older sheets: nothing alive is as bright as the altar's fire


def rgb(h):
    c = [int(h[i:i + 2], 16) for i in (1, 3, 5)]
    return tuple(round(v * min(1.0, MOST / max(c))) for v in c)


class Cell:
    """Dots painted from the back to the front; every shape has a dark edge where it lies on another."""

    def __init__(self):
        self.a = np.zeros((CELL, CELL, 4), np.uint8)

    def put(self, x, y, ramp, k):
        if 0 <= x < CELL and 0 <= y < CELL:
            self.a[y, x] = (*rgb(ramp[max(0, min(len(ramp) - 1, k))]), 255)

    def leaf(self, x, y, turn, long, wide, ramp, bend=0.0, light=0, point=0.62, rib=True, teeth=0.0):
        """From (x, y) on, `turn` degrees from straight up (right is +), bending `bend` degrees over its length."""
        n = max(int(long * 4), 8)
        ts = np.linspace(0.0, 1.0, n)
        an = np.radians(turn + bend * ts)
        xs = x + np.cumsum(np.sin(an)) * long / n
        ys = y - np.cumsum(np.cos(an)) * long / n
        x0, x1 = int(xs.min() - wide - 2), int(xs.max() + wide + 3)
        y0, y1 = int(ys.min() - wide - 2), int(ys.max() + wide + 3)
        for py in range(max(y0, 0), min(y1, CELL)):
            for px in range(max(x0, 0), min(x1, CELL)):
                d = (xs - px - 0.5) ** 2 + (ys - py - 0.5) ** 2
                i = int(d.argmin())
                t = ts[i]
                side = (px + 0.5 - xs[i]) * math.cos(an[i]) + (py + 0.5 - ys[i]) * math.sin(an[i])
                w = wide * math.sin(math.pi * t ** point) ** 0.8 if 0 < t < 1 else 0.35
                if teeth:
                    w *= 1.0 - teeth * ((t * long / 4.0) % 1.0)
                w = max(w, 0.55 if t < 0.97 else 0.4)
                far = math.sqrt(d[i])
                if far > w:
                    continue
                up = (-(px + 0.5 - xs[i]) * 0.6 - (py + 0.5 - ys[i]) * 0.8) / max(w, 1.0)  # lit from the upper left
                k = 2 + light + (1 if up > 0.25 else 0) - (1 if up < -0.35 else 0) + (1 if t > 0.55 else 0)
                if far > w - 0.95 and up < 0.2:
                    k = max(0, k - 2)
                elif rib and wide > 2.4 and abs(side) < 0.55 and 0.08 < t < 0.86:
                    k = k - 1 if up > -0.2 else k + 1
                self.put(px, py, ramp, k)

    def stem(self, pts, ramp, wide=1.0, light=0):
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = int(max(abs(bx - ax), abs(by - ay)) * 2) + 1
            for i in range(n + 1):
                px, py = ax + (bx - ax) * i / n, ay + (by - ay) * i / n
                for o in range(int(round(wide))):
                    self.put(int(px) + o, int(py), ramp, 3 + light - 2 * o)

    def ball(self, x, y, r, ramp, shine=True):
        for py in range(int(y - r - 1), int(y + r + 2)):
            for px in range(int(x - r - 1), int(x + r + 2)):
                dx, dy = px + 0.5 - x, py + 0.5 - y
                far = math.hypot(dx, dy)
                if far > r:
                    continue
                up = (-dx * 0.6 - dy * 0.8) / r
                k = 2 + (1 if up > 0.1 else 0) - (1 if up < -0.4 else 0)
                if far > r - 0.9 and up < 0.35:
                    k -= 1
                self.put(px, py, ramp, k)
        if shine:
            self.put(int(x - r * 0.45), int(y - r * 0.5), ramp, 5)

    def under(self, foot, wide):
        """Where it goes into the ground: a few dark dots, no hard line."""
        rng = np.random.default_rng(int(foot * 7 + wide))
        for px in range(int(CELL / 2 - wide), int(CELL / 2 + wide)):
            if rng.random() < 0.55 and self.a[foot - 1, px, 3] == 0 and self.a[foot - 4:foot - 1, max(px - 2, 0):px + 3, 3].any():
                self.a[foot - 1, px] = (*rgb("#1c1a10"), 150)


def mound(c, rng, ramp, seed):
    """A low heap: round below as well, where it runs out on the ground before it, with no line under it."""
    wide, high, base = 20.5 + rng.uniform(-1, 1), 9.0, 73.5
    waves = rng.uniform(0, 6.3, 3)
    for px in range(CELL):
        dx = (px + 0.5 - 40.0) / wide
        if abs(dx) >= 1:
            continue
        round_ = (1 - dx * dx) ** 0.55
        top = base - high * round_ - 0.8 * math.sin(px * 0.8 + waves[0]) - 0.5 * math.sin(px * 1.9 + waves[1])
        low = base + 5.0 * round_ - 0.7 + 0.7 * math.sin(px * 1.1 + waves[2])
        for y in range(int(round(top)), int(round(low))):
            if not 0 <= y < CELL:
                continue
            up = (low - y) / max(low - top, 1.0)    # 1 along its ridge, 0 where it runs out
            k = 0.7 + 3.4 * up ** 0.9 - 1.0 * dx + 0.45 * math.sin(px * 0.55 + y * 1.3 + waves[0]) + 0.35 * math.sin(px * 0.9 - y * 0.8 + waves[1])
            if up < 0.13 and rng.random() < 0.4:
                continue    # crumbs, and the ground between them
            c.put(px, y, ramp, int(round(k)))
    for _ in range(15):  # clods
        dx = rng.uniform(-0.85, 0.85)
        round_ = (1 - dx * dx) ** 0.55
        x, y, r = 40 + dx * wide, base + 3.0 * round_ - rng.uniform(0.05, 0.95) * (high + 2.0) * round_, rng.uniform(1.1, 2.2)
        for py in range(int(y - r), int(y + r + 1)):
            for px in range(int(x - r), int(x + r + 1)):
                if math.hypot(px + 0.5 - x, py + 0.5 - y) < r and 0 <= py < CELL and c.a[py, px, 3]:
                    c.put(px, py, ramp, (5 if dx < 0.2 else 4) if py < y - 0.2 else 1)
    for i in range(3):  # and the seeds that lie open
        x, y = 34 + i * 6 + int(rng.integers(-1, 2)), 67 + int(rng.integers(0, 4))
        c.put(x, y, seed, 4), c.put(x + 1, y, seed, 3), c.put(x, y + 1, seed, 2), c.put(x + 1, y + 1, seed, 1)


def bush(c, rng, ramp, stage, berries=None, droop=0.0):
    """Round leaves on short stems, the lower and the farther ones first."""
    n, wide, high, size = {1: (2, 8, 13, 6.2), 2: (7, 13, 28, 6.0), 3: (26, 22, 40, 6.4), 4: (30, 24, 44, 6.4)}[stage]
    foot = 76
    if stage <= 2:
        tops = [(40 + s * wide * f, foot - high * h) for s, f, h in ([(-1, .8, .8), (1, .8, 1.0)] if stage == 1 else
                [(-1, .9, .38), (1, .95, .34), (-1, .7, .66), (1, .75, .7), (-1, .25, .95), (1, .35, 1.05), (0, 0, .7)])]
        c.stem([(40, foot), (40 + rng.uniform(-1.5, 1.5), foot - high * 0.75)], ramp, 2)
        for x, y in tops:
            y += droop * 6
            c.stem([(40, min(y + 8, foot - 2)), (x, y + 2)], ramp, 1)
        for x, y in tops:
            side = (x - 40) / max(wide, 1)
            c.leaf(x - side * 4, y + droop * 6 + 3, side * 62 + rng.uniform(-9, 9) + droop * side * 60, 11 + stage, size - (1.6 if stage == 1 else 1.0), ramp, side * 22, point=0.72)
        return
    spots = []
    for i in range(n):
        ring = math.sqrt((i + 0.6) / n)
        an = i * 2.39996 + rng.uniform(-0.25, 0.25)
        spots.append((40 + math.cos(an) * ring * wide * (0.94 + 0.1 * rng.random()), foot - high * 0.5 - math.sin(an) * ring * high * 0.46))
    for px in range(int(40 - wide * 0.7), int(40 + wide * 0.7)):  # the dark inside
        for py in range(int(foot - high * 0.86), foot - 1):
            if ((px - 40) / (wide * 0.8)) ** 2 + ((py - foot + high * 0.48) / (high * 0.46)) ** 2 < 1:
                c.put(px, py, ramp, 0 if (px * 3 + py * 5) % 7 else 1)
    for s in (-1, 0, 1):
        c.stem([(40 + s * 3, foot), (40 + s * wide * 0.45, foot - high * 0.4)], ramp, 2, -1)
    spots.sort(key=lambda p: -math.hypot((p[0] - 40) / wide, (p[1] - foot + high * 0.5) / high))
    for i, (x, y) in enumerate(spots):
        dx, dy = (x - 40) / wide, (foot - high * 0.42 - y) / (high * 0.5)
        turn = math.degrees(math.atan2(dx, dy * 0.8 + 0.35)) + rng.uniform(-14, 14)
        turn += droop * (150 if dx > 0 else -150) * (1 - abs(turn) / 180)
        far = math.hypot(dx, dy)
        long = rng.uniform(12.0, 14.5) * (1 - 0.18 * droop)
        s = math.radians(turn)
        c.leaf(x - math.sin(s) * long * 0.5, y + math.cos(s) * long * 0.5, turn, long, size * (1 - 0.45 * droop), ramp, rng.uniform(-14, 14),
               light=(1 if dy > 0.35 and dx < 0.4 else 0) - (1 if dy < -0.5 else 0), point=0.74)
    if berries and stage == 4:
        first = rng.uniform(0, 6.28)
        for i in range(8):
            an = i * 2.39996 + first + rng.uniform(-0.2, 0.2)
            ring = 0.22 + 0.6 * math.sqrt((i + 0.5) / 8)
            x, y = 40 + math.cos(an) * ring * wide, foot - high * 0.55 - math.sin(an) * ring * high * 0.42
            for ox, oy in ((-2.4, 1.0), (2.3, 1.4), (0.0, -2.0))[:3 if i % 3 else 2]:
                c.ball(x + ox, y + oy, 2.7, berries)


def blades(c, rng, ramp, stage, flowers=None, droop=0.0):
    n, high, spread = {1: (4, 24, 26), 2: (9, 34, 46), 3: (15, 46, 54), 4: (17, 44, 58)}[stage]
    foot = 76
    order = sorted(range(n), key=lambda i: -abs(i - (n - 1) / 2) + rng.uniform(0, 1.5), reverse=False)
    stalks = []
    if stage >= 3:
        for i, s in enumerate((-0.62, 0.7, 0.08) if stage == 4 else (-0.5, 0.55)):
            top = (40 + s * 23, foot - (52 + 6 * (1 - abs(s))) + rng.uniform(-2, 2) + droop * 20)
            top = (top[0] + rng.uniform(-3, 3), top[1] + rng.uniform(-3, 2))
            stalks.append(top)
            c.stem([(40 + s * 4, foot), (40 + s * 13, foot - 28), top], ramp, 2)
    for i in order:
        s = (i - (n - 1) / 2) / max((n - 1) / 2, 1)
        turn = s * spread * 0.55 + rng.uniform(-5, 5)
        long = high * (1.0 - 0.28 * abs(s)) * rng.uniform(0.86, 1.08)
        bend = s * spread * 0.9 + rng.uniform(-8, 8)
        if droop:
            way = 1 if s + rng.uniform(-0.3, 0.3) > 0 else -1
            bend = way * rng.uniform(95, 150) * droop
            long *= 0.95
        c.leaf(40 + s * 7, foot, turn, long, 2.7 if stage > 1 else 2.3, ramp, bend, light=0 if abs(s) > 0.6 else 1 if i % 3 == 0 else 0, point=0.5, rib=False)
    if stage == 3 and not droop:
        for x, y in stalks:
            c.leaf(x, y + 3, (x - 40) * 1.2, 10, 2.6, ramp, light=1, rib=False)
            c.leaf(x, y - 3, (x - 40) * 1.2, 5, 1.6, flowers, light=1, rib=False)
    if stage == 4 and not droop:
        for x, y in stalks:
            lily(c, rng, x, y, flowers, (x - 40) * 1.1)


def lily(c, rng, x, y, ramp, turn, long=11.0, wide=3.0):
    for a in (-86, 88, -50, 52, -16, 20):
        c.leaf(x, y + 2, turn + a + rng.uniform(-5, 5), long * (0.86 if abs(a) > 80 else 1.0), wide, ramp, (1 if a > 0 else -1) * 34, light=1 if abs(a) < 60 else 0, point=0.6)
    for a in (-12, 6, 22):
        r = math.radians(turn + a)
        for h in range(3, 8):
            c.put(int(x + math.sin(r) * h), int(y - math.cos(r) * h), ORANGE, 5 if h > 5 else 1)


def fronds(c, rng, ramp, stage, bells=None, droop=0.0):
    """Toothed leaves in a loose bundle, bells hanging from the tips once ripe."""
    n, high, spread = {1: (2, 21, 92), 2: (6, 27, 104), 3: (12, 41, 120), 4: (13, 43, 124)}[stage]
    foot = 76
    tips = []
    order = sorted(range(n), key=lambda i: -abs(i - (n - 1) / 2))
    for i in order:
        s = (i - (n - 1) / 2) / max((n - 1) / 2, 1)
        turn = s * spread * 0.42 + rng.uniform(-6, 6)
        long = high * (1.0 - 0.2 * abs(s)) * rng.uniform(0.86, 1.05)
        bend = s * 44 + rng.uniform(-9, 9)
        if droop:
            bend = (1 if s + rng.uniform(-0.2, 0.2) > 0 else -1) * rng.uniform(110, 165) * droop
        c.leaf(40 + s * 5, foot, turn, long, (5.4 if stage > 1 else 4.4) * (1 - 0.4 * droop), ramp, bend, light=1 if i % 3 == 1 else 0, point=0.8, teeth=0.42 if stage > 1 else 0.0)
        a = math.radians(turn + bend * 0.6)
        tips.append((40 + s * 5 + math.sin(a) * long * 0.9, foot - math.cos(a) * long * 0.9))
    if stage == 3 and not droop:  # the bells to come
        for s, h in ((-0.4, 44), (0.45, 46)):
            c.stem([(40 + s * 8, foot - h * 0.6), (40 + s * 22, foot - h)], ramp, 1, -2)
            c.leaf(40 + s * 22, foot - h, 180, 7, 2.2, WINE, rib=False)
    if bells and stage == 4 and not droop:
        for s, h in ((-0.72, 34), (0.74, 36), (-0.3, 49), (0.36, 47), (0.02, 33)):
            s, h = s + rng.uniform(-0.09, 0.09), h + rng.integers(-4, 2)
            x, y = 40 + s * 25, foot - h
            c.stem([(40 + s * 8, foot - h * 0.6), (x - (2 if s < 0 else -2), y - 3), (x, y)], ramp, 1, -2)
            bell(c, x, y, bells)


def bell(c, x, y, ramp):
    for h in range(12):
        w = 1.6 + 3.6 * (h / 11.0) ** 0.8 + (0.8 if h > 9 else 0)
        for px in range(int(x - w), int(x + w + 1)):
            dx = (px + 0.5 - x) / max(w, 0.1)
            if abs(dx) > 1 or h == 11 and (px - int(x)) % 3 == 0:
                continue
            c.put(px, int(y) + h, ramp, 1 if dx > 0.45 or abs(dx) > 0.86 else 4 if -0.6 < dx < -0.15 and h > 2 else 3 if dx < 0.1 else 2)
    c.put(int(x), int(y) + 12, GOLD, 5), c.put(int(x), int(y) + 11, GOLD, 4)


def wild(c, rng, kind):
    foot = 76
    if kind == 0:  # low round leaves in threes, two red berries over them
        for s, h in ((-1, 12), (1, 11), (-0.45, 20), (0.5, 21), (0, 13), (-0.95, 5), (0.95, 5)):
            x, y = 40 + s * 17 + rng.uniform(-1, 1), foot - h
            c.stem([(40, foot), (x, y)], GREEN, 1, -1)
            for a in (-74, 74, 0):
                c.leaf(x, y, a + s * 26 + rng.uniform(-8, 8), 9.5, 4.4, GREEN, 0, light=1 if h > 11 else 0, point=0.85)
        for s, h in ((-0.5, 37), (0.62, 35)):
            s, h = s + rng.uniform(-0.14, 0.14), h + int(rng.integers(-3, 3))
            x = 40 + s * 20
            c.stem([(40 + s * 5, foot - 14), (x, foot - h)], GREEN, 1, -2)
            c.leaf(x, foot - h + 2, s * 100, 6, 2.0, GREEN, rib=False)
            c.ball(x, foot - h, 4.0, RED)
    elif kind == 1:  # a tuft of narrow leaves, orange stars
        blades(c, rng, BLADE, 2)
        for s, h in ((-0.6, 38), (0.7, 41)) if rng.random() < 0.6 else ((-0.7, 36), (0.6, 41), (0.0, 30)):
            x, y = 40 + s * 19, foot - h
            c.stem([(40 + s * 4, foot - 10), (x, y)], BLADE, 1)
            for a in range(0, 360, 60):
                c.leaf(x, y, a + 12 + rng.uniform(-6, 6), 8.0, 2.3, ORANGE, 0, light=1 if a in (0, 300, 240) else 0, rib=False)
            c.ball(x + 0.5, y + 0.5, 2.2, GOLD)
    else:  # hanging golden fronds
        for i in range(9):
            s = (i - 4) / 4.0
            c.leaf(40 + s * 5, foot, s * 26 + rng.uniform(-5, 5), 38 * (1 - 0.18 * abs(s)) * rng.uniform(0.85, 1.05), 2.9, GOLD,
                   (1 if s + rng.uniform(-0.2, 0.2) > 0 else -1) * rng.uniform(70, 120), light=1 if i % 2 else 0, point=0.7, teeth=0.35, rib=False)
        for s in (-0.8, 0.75):
            bell(c, 40 + s * 18, foot - 29, WINE) if rng.random() < 0.7 else None


def cell(kind, v, col):
    c = Cell()
    rng = np.random.default_rng([kind, v, 4 if col == 5 else col, 11])
    grow, ramp, fruit = (bush, GREEN, RED), (blades, BLADE, ORANGE), (fronds, GOLD, WINE)
    draw, ramp, fruit = (grow, ramp, fruit)[kind]
    if col in (0, 7):
        mound(c, np.random.default_rng([kind, v, 0, 11]), WET if col else SOIL, (RED, ORANGE, GOLD)[kind])
    elif col == 5:
        draw(c, rng, DRY, 4 if kind == 0 else 3, None, 1.0)
        c.under(76, 14)
    elif col == 6:
        wild(c, rng, kind)
        c.under(76, 10)
    else:
        draw(c, rng, ramp, col, fruit)
        c.under(76, 4 + col * 4)
    return c.a


def main():
    sheet = np.zeros((CELL * 3 * VARIANTS, CELL * COLS, 4), np.uint8)
    for kind in range(3):
        for v in range(VARIANTS):
            for col in range(COLS):
                y = (kind * VARIANTS + v) * CELL
                sheet[y:y + CELL, col * CELL:(col + 1) * CELL] = cell(kind, v, col)
    out = [HERE / "plants_f01.png"]
    if "--copy" in sys.argv:
        out.append(HERE.parents[3] / "game/art/fable/plants_f01.png")
    for p in out:
        Image.fromarray(sheet).save(p, optimize=True)
        print(p, sheet.shape[1], sheet.shape[0])


if __name__ == "__main__":
    main()
