"""The sparrows of the surface, as fine as the turned look's figures (64 dots to a tile). By code alone.

  python sparrow.py           -> sparrow_fine_f01.png beside src/
  python sparrow.py --copy    -> and into game/art/fable/

Each is a few flat shapes drawn large and taken down to one tone a dot, with a dark edge only where it ends against the ground. They look to the right; a cell is
CELL dots, its foot on the lower edge. Columns: POSES; rows: BIRDS.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

CELL = (40, 32)
HERE = Path(__file__).resolve().parent.parent
K = 12  # how much larger it is drawn
POSES = ["stand", "look", "peck", "pick", "hop", "up", "level", "down"]
# edge, cap, back, streak on it, light of the wing, cheek, belly, its shade, bib, beak, leg
BIRDS = {
    "cock": dict(edge="#3a241d", cap="#7a5a4a", nape="#8f4a2a", back="#7d4b2f", dark="#4b2c20", light="#b98150", bar="#dfcdb0", cheek="#e2d6c4", belly="#cbbba6", shade="#9a8878",
                 bib="#2b2024", beak="#4a3c38", leg="#a8705a", eye="#1a1216"),
    "hen": dict(edge="#3d2a20", cap="#8a6846", nape="#8a6846", back="#8a6544", dark="#553a28", light="#bd9261", bar="#d9c7a8", cheek="#cdb695", belly="#c9b597", shade="#9b866d",
                bib="#b9a383", beak="#a87a4c", leg="#a8705a", eye="#1a1216"),
}


class Board:
    def __init__(self, c):
        self.c = c
        self.im = Image.new("RGBA", (CELL[0] * K, CELL[1] * K))
        self.d = ImageDraw.Draw(self.im)
        self.turns = []  # (about, how far), the innermost last

    def at(self, p):
        x, y = p
        for (ax, ay), a in reversed(self.turns):
            x, y = ax + (x - ax) * math.cos(a) - (y - ay) * math.sin(a), ay + (x - ax) * math.sin(a) + (y - ay) * math.cos(a)
        return ((CELL[0] / 2 + x) * K, (CELL[1] - y) * K)

    def poly(self, tone, pts):
        self.d.polygon([self.at(p) for p in pts], fill=self.c[tone])

    def oval(self, tone, mid, r, tilt=0.0, clip=None):
        a = math.radians(tilt)
        pts = []
        for i in range(48):
            t = i / 48 * math.tau
            x, y = math.cos(t) * r[0], math.sin(t) * r[1]
            if clip is not None and y < clip:
                y = clip
            pts.append((mid[0] + x * math.cos(a) - y * math.sin(a), mid[1] + x * math.sin(a) + y * math.cos(a)))
        self.poly(tone, pts)

    def line(self, tone, a, b, wide=1.0):
        self.d.line([self.at(a), self.at(b)], fill=self.c[tone], width=round(wide * K))


def head(b, mid, tilt, back=False):
    """A round head, looking along `tilt`; `back`: over its shoulder."""
    s = -1 if back else 1
    b.turns.append((mid, math.radians(tilt)))
    x, y = mid
    b.poly("beak", [(x + 2.8 * s, y + 1.2), (x + 6.2 * s, y - 0.5), (x + 2.8 * s, y - 1.3)])
    b.oval("cheek", mid, (3.7, 3.5))
    b.oval("nape", (x - 1.2 * s, y + 0.4), (3.2, 3.4))
    b.oval("cheek", (x + 0.9 * s, y - 0.7), (2.6, 2.2))
    b.oval("cap", (x + 0.1, y + 0.9), (3.5, 2.7), 0, 0.1)
    b.poly("bib", [(x + 3.4 * s, y - 0.8), (x + 1.6 * s, y - 1.5), (x + 1.2 * s, y - 3.6), (x + 3.2 * s, y - 2.9)])
    ex, ey = b.at((x + 1.7 * s, y + 0.5))
    ex, ey = int(ex // K) * K, int(ey // K) * K
    b.d.rectangle([ex, ey, ex + K - 1, ey + K - 1], fill=b.c["eye"])
    b.turns.pop()


def wing(b, mid, tilt):
    """Folded, along the side."""
    b.turns.append((mid, math.radians(tilt)))
    x, y = mid
    b.poly("dark", [(x + 4.4, y + 0.6), (x + 2.4, y + 2.6), (x - 2.0, y + 2.4), (x - 8.4, y - 0.4), (x - 3.0, y - 2.0), (x + 2.6, y - 2.2)])
    b.poly("back", [(x + 4.2, y + 0.8), (x + 2.2, y + 2.6), (x - 2.0, y + 2.4), (x - 5.0, y + 1.0), (x - 0.6, y - 0.2), (x + 3.0, y - 0.6)])
    b.line("light", (x + 1.6, y + 1.6), (x - 3.4, y + 1.2), 0.9)
    b.line("bar", (x + 3.4, y - 0.9), (x + 0.6, y - 0.9), 0.9)
    b.line("light", (x - 0.6, y - 1.0), (x - 6.2, y - 0.5), 0.8)
    b.turns.pop()


def legs(b, lift=0.0, spread=1.6):
    for x in (-0.6, -0.6 + spread * 1.5):
        b.line("leg", (x, 4.4 + lift), (x + 0.3, 0.9 + lift), 1.0)
        b.line("leg", (x - 0.2, 0.5 + lift), (x + 1.9, 0.5 + lift), 1.0)


def sitting(b, pose):
    lift = 3.0 if pose == "hop" else 0.0
    low = {"stand": 0.0, "look": 0.0, "peck": -42.0, "pick": -22.0, "hop": 8.0}[pose]
    legs(b, lift, 1.6 if pose != "hop" else 1.1)
    b.turns = [((0.0, 5.0 + lift), math.radians(low))]
    y = lift
    b.poly("dark", [(-4.0, 8.4 + y), (-11.4, 7.0 + y), (-11.8, 5.6 + y), (-4.0, 5.2 + y)])  # the tail
    b.line("back", (-4.0, 7.6 + y), (-11.0, 6.5 + y), 0.9)
    b.oval("belly", (0.4, 7.4 + y), (6.1, 4.3), 14)
    b.oval("shade", (-0.4, 5.9 + y), (5.2, 2.7), 12)
    b.oval("belly", (2.0, 7.6 + y), (4.4, 3.6), 14)
    b.oval("back", (-0.9, 8.6 + y), (5.6, 3.3), 16, -0.6)
    wing(b, (-1.0, 8.2 + y), 14)
    mid = (4.5, 12.1 + y)
    head(b, mid, {"stand": 0.0, "look": 4.0, "peck": -14.0, "pick": -2.0, "hop": -6.0}[pose], pose == "look")


def flying(b, pose):
    y = 2.0
    b.turns = [((0.0, 7.0), math.radians(8))]
    far = {"up": [(2.6, 9), (-0.4, 9), (-4.6, 17.5), (-1.0, 17.2), (2.6, 13.6)], "level": [(3.0, 9.4), (-1.6, 9.2), (-7.4, 12.6), (-3.2, 12.8), (1.6, 11.6)], "down": [(3.4, 7), (-0.6, 7), (1.2, 1.6), (3.6, 2.6)]}[pose]
    b.poly("dark", [(px + 1.8, py + y) for px, py in far])
    b.poly("dark", [(-5.0, 8.0 + y), (-12.6, 9.4 + y), (-13.0, 6.0 + y), (-5.0, 5.8 + y)])
    b.line("back", (-5.0, 7.4 + y), (-12.2, 8.2 + y), 0.9)
    b.oval("belly", (0.2, 7.0 + y), (6.8, 3.5), 4)
    b.oval("shade", (-0.8, 5.6 + y), (5.2, 1.9), 4)
    b.oval("back", (-0.4, 7.7 + y), (6.4, 3.0), 4, -0.2)
    head(b, (6.2, 8.8 + y), -6)
    near = {"up": [(3.0, 8.2), (-2.6, 7.6), (-9.6, 17.2), (-5.4, 18.6), (-1.0, 16.2), (2.4, 12.4)],
            "level": [(3.0, 8.6), (-2.8, 7.6), (-12.6, 10.4), (-9.6, 12.0), (-3.6, 11.8), (1.6, 10.8)],
            "down": [(3.2, 8.4), (-3.0, 8.0), (-4.8, 1.2), (-1.8, -0.8), (1.0, 0.8), (3.2, 4.4)]}[pose]
    near = [(px, py + y) for px, py in near]
    b.poly("dark", near)
    mid = (sum(p[0] for p in near) / len(near), sum(p[1] for p in near) / len(near))
    lead = [near[0], near[-1], near[-2], ((near[-2][0] * 0.35 + mid[0] * 0.65), (near[-2][1] * 0.35 + mid[1] * 0.65)), ((near[0][0] + near[1][0]) / 2, (near[0][1] + near[1][1]) / 2)]
    b.poly("back", lead)
    b.line("light", lead[0], ((lead[2][0] + lead[3][0]) / 2, (lead[2][1] + lead[3][1]) / 2), 0.9)
    b.line("bar", ((near[0][0] + near[1][0]) / 2, (near[0][1] + near[1][1]) / 2), mid, 0.9)


def down(im):
    """One tone a dot: the one most of it has."""
    a = np.array(im)
    out = np.zeros((CELL[1], CELL[0], 4), np.uint8)
    for y in range(CELL[1]):
        for x in range(CELL[0]):
            v, n = np.unique(a[y * K:y * K + K, x * K:x * K + K].reshape(-1, 4), axis=0, return_counts=True)
            solid = v[:, 3] > 0
            if n[solid].sum() * 2 >= K * K:
                out[y, x] = v[solid][n[solid].argmax()]
    return out


def edged(a, c):
    """The dark line round it, a dot wide; none round the legs and the beak."""
    tone = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)] + [255], np.uint8)
    thin = (a[..., :3] == tone(c["leg"])[:3]).all(-1) | (a[..., :3] == tone(c["beak"])[:3]).all(-1)
    near = np.pad((a[..., 3] > 0).astype(int), 1)
    a[~thin & (near[:-2, 1:-1] + near[2:, 1:-1] + near[1:-1, :-2] + near[1:-1, 2:] < 2)] = 0  # no dot that sticks out by itself
    solid = a[..., 3] > 0
    body = solid & ~thin
    grown = np.zeros_like(solid)
    grown[:, 1:] |= body[:, :-1]
    grown[:, :-1] |= body[:, 1:]
    grown[1:] |= body[:-1]
    grown[:-1] |= body[1:]
    out = a.copy()
    out[grown & ~solid] = tone(c["edge"])
    return out


def main():
    sheet = np.zeros((CELL[1] * len(BIRDS), CELL[0] * len(POSES), 4), np.uint8)
    for r, c in enumerate(BIRDS.values()):
        for i, pose in enumerate(POSES):
            b = Board(c)
            (flying if pose in ("up", "level", "down") else sitting)(b, pose)
            sheet[r * CELL[1]:(r + 1) * CELL[1], i * CELL[0]:(i + 1) * CELL[0]] = edged(down(b.im), c)
    im = Image.fromarray(sheet)
    im.save(HERE / "sparrow_fine_f01.png")
    if "--copy" in sys.argv:
        (HERE.parents[3] / "game/art/fable/sparrow_fine_f01.png").write_bytes((HERE / "sparrow_fine_f01.png").read_bytes())


if __name__ == "__main__":
    main()
