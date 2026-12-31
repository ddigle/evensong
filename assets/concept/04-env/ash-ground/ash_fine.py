"""What stands on the corrupted land as fine as the turned look's figures (64 dots to a tile): ash_growth.py's dead grass, thorns and ribs, several of each.
By code alone. A row a kind, IN_ROW cells of CELL dots, the foot on the lower edge, each about its own middle.

  uv run --with pillow --with numpy python assets/concept/04-env/ash-ground/ash_fine.py   ->  decor_ash_fine_f01.png beside this, and into game/art/fable/
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
CELL = (72, 56)
IN_ROW = 8
STRAW = ["#241d20", "#3d3230", "#5d4e45", "#7d6b5c", "#a08c74", "#c2ae8f"]
PALE = ["#2b2426", "#4a3f3b", "#6f6056", "#94826f", "#b7a387", "#d2c1a2"]
CANE = ["#120e14", "#1d1720", "#2c232f", "#41353f", "#5d4e58", "#7d6c72"]
BONE = ["#3c322f", "#6d5e54", "#9a8976", "#bfae95", "#d6c8ae", "#d7cdb8"]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


class Cell:
    def __init__(self):
        self.a = np.zeros((CELL[1], CELL[0], 4), np.uint8)

    def put(self, x, y, ramp, k):
        x, y = math.floor(x), math.floor(y)
        if 0 <= x < CELL[0] and 0 <= y < CELL[1]:
            self.a[y, x] = (*rgb(ramp[max(0, min(len(ramp) - 1, k))]), 255)

    def way(self, pts, wide, ramp, light=0, edge=True):
        """Along `pts` (close together), wide(t) dots across: lit from the upper left, dark below and to the right, where it is broad enough for that."""
        n = len(pts)
        xs, ys = np.array([p[0] for p in pts]), np.array([p[1] for p in pts])
        ws = np.array([wide(i / max(n - 1, 1)) for i in range(n)])
        for y in range(int(ys.min() - 4), int(ys.max() + 5)):
            for x in range(int(xs.min() - 4), int(xs.max() + 5)):
                d = np.hypot(xs - x - 0.5, ys - y - 0.5) - ws / 2
                i = int(d.argmin())
                if d[i] > 0.12:
                    continue
                if ws[i] < 1.8:
                    k = 3 + (1 if i > n * 0.55 else 0) - (2 if i < n * 0.16 else 0)
                else:
                    up = (-(x + 0.5 - xs[i]) * 0.55 - (y + 0.5 - ys[i]) * 0.83) / (ws[i] / 2)
                    k = 2 + (2 if up > 0.45 else 1 if up > 0.0 else 0) - (1 if up < -0.45 and edge else 0) - (1 if i < n * 0.1 else 0)
                self.put(x, y, ramp, k + light)


def blade(r, x, tall, lean, break_at):
    """A dead blade from its foot up: it leans more and more, and from break_at on it hangs."""
    pts, turn, px, py = [], lean * 0.35, x, CELL[1] - 1.0
    for i in range(int(tall * 2)):
        t = i / (tall * 2)
        if t > break_at:
            turn += (math.copysign(150.0, lean) - turn) * 0.09
        else:
            turn += lean * 0.03
        px += math.sin(math.radians(turn)) * 0.5
        py -= math.cos(math.radians(turn)) * 0.5
        if py > CELL[1] - 0.6:
            break
        pts.append((px, py))
    return pts


def grass(seed, thick):
    r, c = random.Random(seed), Cell()
    mid = CELL[0] / 2
    for back in (True, False):
        for i in range(thick if back else thick * 3 // 4):
            off = r.gauss(0.0, 0.42) * 15
            tall = r.uniform(17, 38) * (1.0 - abs(off) / 44) * (1.0 if back else 0.72)
            lean = off * 1.5 + r.uniform(-24, 24)
            pts = blade(r, mid + off * 0.8, tall, lean, r.choice((0.45, 0.6, 0.72, 1.1, 1.1)))
            if len(pts) > 4:
                c.way(pts, lambda t: 1.0, STRAW if back or r.random() < 0.5 else PALE, -1 if back else 0)
    for i in range(r.randint(2, 4)):  # a stalk that kept its husk
        off = r.uniform(-9, 9)
        pts = blade(r, mid + off, r.uniform(30, 44), off * 1.2 + r.uniform(-12, 12), 0.8)
        c.way(pts, lambda t: 1.0, PALE)
        for k in range(4, 13, 2):
            if len(pts) > k + 2:
                x, y = pts[-k]
                c.put(x + (1 if k % 4 else -1), y, PALE, 4)
                c.put(x + (1 if k % 4 else -1), y + 1, PALE, 2)
    foot(c, r)
    return c


def foot(c, r):
    """Where it goes into the ground: broken, no straight line."""
    for x in range(CELL[0]):
        if c.a[-1, x, 3] and r.random() < 0.4:
            c.a[-1, x] = 0


def thorns(seed, canes, long):
    r, c = random.Random(seed), Cell()
    mid = CELL[0] / 2
    made = []
    for i in range(canes):
        side = (i / max(canes - 1, 1) * 2 - 1) + r.uniform(-0.25, 0.25)
        turn, px, py, pts = side * 28 + r.uniform(-14, 14), mid + side * 7 + r.uniform(-3, 3), CELL[1] - 0.5, []
        size, bend, wave = long * r.uniform(0.75, 1.15), side * r.uniform(0.8, 1.9) + r.uniform(-0.5, 0.5), r.uniform(0, 6)
        for k in range(int(size * 2)):
            turn += bend * 0.9 + math.sin(k * 0.17 + wave) * 2.6
            px += math.sin(math.radians(turn)) * 0.5
            py -= math.cos(math.radians(turn)) * 0.5
            if py > CELL[1] - 2 and k > 10 or not 3 < px < CELL[0] - 3 or py < 3:
                break
            pts.append((px, py))
        made.append(pts)
    for i, pts in enumerate(made):
        back = i % 2 == 0
        thick = r.uniform(3.0, 4.2)
        c.way(pts, lambda t, w=thick: max(w * (1 - t) ** 0.7, 1.0), CANE, -1 if back else 0)
        for k in range(12, len(pts) - 3, r.randint(9, 12)):  # its thorns, by turns to either side
            (ax, ay), (bx, by) = pts[k - 1], pts[k + 1]
            nx, ny = by - ay, -(bx - ax)
            far = math.hypot(nx, ny) or 1.0
            way = 1 if (k // 5) % 2 else -1
            out = thick * (1 - k / len(pts)) ** 0.7 / 2
            for s in range(4):
                c.put(pts[k][0] + nx / far * way * (out + s * 0.8), pts[k][1] + ny / far * way * (out + s * 0.8) - s * 0.3, CANE, (1 if back else 2) + s // 2)
        if len(pts) > 40 and r.random() < 0.8:  # a side shoot
            k = r.randint(len(pts) // 3, len(pts) * 2 // 3)
            turn = r.choice((-1, 1)) * r.uniform(35, 70)
            px, py = pts[k]
            shoot = []
            for j in range(r.randint(16, 30)):
                turn += r.uniform(-7, 7)
                px += math.sin(math.radians(turn)) * 0.5
                py -= math.cos(math.radians(turn)) * 0.5
                shoot.append((px, py))
            c.way(shoot, lambda t: 1.0, CANE, 0 if back else 1)
    foot(c, r)
    return c


def ribs(seed, n):
    r, c = random.Random(seed), Cell()
    side = r.choice((-1, 1))
    for i in range(n):
        x = CELL[0] / 2 + (i - (n - 1) / 2) * 11.0 + r.uniform(-1.5, 1.5)
        tall = (30 - abs(i - (n - 1) / 2) * 6 + r.uniform(-3, 3)) * (0.5 if r.random() < 0.22 else 1.0)  # one is broken off
        pts = [(x + side * (t * t * 11.0 - t * 2.5), CELL[1] - 0.5 - tall * math.sin(t * 1.42)) for t in np.linspace(0, 1, 60)]
        c.way(pts, lambda t: 4.4 - 2.6 * t, BONE)
        for k in range(3):  # stained where the ground has it
            for x2 in range(int(x) - 4, int(x) + 5):
                if c.a[-1 - k, x2, 3]:
                    c.put(x2, CELL[1] - 1 - k, BONE, 0 if k < 2 else 1)
    for i in range(r.randint(3, 5)):  # small ones beside
        x, y = CELL[0] / 2 + r.uniform(-22, 22), CELL[1] - r.uniform(1.5, 4)
        way = r.uniform(-0.5, 0.5)
        c.way([(x + k * 0.5, y + k * 0.5 * way) for k in range(r.randint(6, 13))], lambda t: 1.9, BONE, -1)
    return c


def main():
    rows = [[grass(700 + i, 15 + i % 4 * 5) for i in range(IN_ROW)], [thorns(40 + i, 5 + i % 3, 34 + i % 4 * 3) for i in range(IN_ROW)],
        [ribs(90 + i, 3 + i % 2) for i in range(IN_ROW)]]
    sheet = np.vstack([np.hstack([c.a for c in row]) for row in rows])
    for to in (HERE, HERE.parents[3] / "game/art/fable"):
        Image.fromarray(sheet).save(to / "decor_ash_fine_f01.png", optimize=True)


if __name__ == "__main__":
    main()
