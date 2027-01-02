"""Fallen leaves on the grass as fine as the turned look's figures (64 dots to a tile), for decor_f01_12.png's three large ones, which looked like fishes there and
were always the same: ROWS of IN_ROW single ones, which the game strews (decor3d.gd). By code alone. Cells of CELL dots, the foot on the lower edge.

  uv run --with pillow --with numpy python assets/concept/04-env/meadow/leaves_dots.py [--copy]   ->  decor_leaves_fine_f01.png beside this, --copy: and into game/art/fable/
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
NAME = "decor_leaves_fine_f01.png"
CELL = (24, 24)
IN_ROW, ROWS = 8, 2
FLAT = 0.5      # the ground seen from 30 degrees above it
# dark edge, shade, leaf, lit, rib
RAMPS = [("#3f261d", "#74402a", "#a5602f", "#c98643", "#7f4a2b"), ("#43301c", "#7c5a29", "#ad8138", "#d0a954", "#8a6530"),
         ("#3b201d", "#6a3128", "#934532", "#b9654a", "#6f362b"), ("#37341c", "#625c2a", "#8b843b", "#b0a656", "#6c662f")]


def rgb(h): return (*(int(h[i:i + 2], 16) for i in (1, 3, 5)), 255)


def leaf(a, x, y, turn, long, wide, ramp, curl):
    """One that lies round (x, y), its tip `turn` from the right: a lens with a rib and a stalk; `curl`: how far its tip is lifted off the ground (dots)"""
    c, s = math.cos(turn), math.sin(turn)
    for py in range(int(y - long - 3), int(y + long + 3)):
        for px in range(int(x - long - 3), int(x + long + 3)):
            dx, dy = px + .5 - x, (py + .5 - y)
            for _ in range(2): t = (dx * c + dy / FLAT * s) / long; dy = py + .5 - y + curl * max(t, 0) ** 2
            u, v = (dx * c + dy / FLAT * s) / long, (-dx * s + dy / FLAT * c) / wide
            if not (0 <= px < CELL[0] and 0 <= py < CELL[1]): continue
            half = (1 - u * u) * (1 + .25 * math.sin(u * 9)) if abs(u) < 1 else 0
            if u < -.9 or abs(v) > half:
                if -1.45 < u < -.6 and abs(v * wide * FLAT) < .6: a[py, px] = rgb(ramp[0])    # its stalk, and as far into the leaf as that is thinner
                continue
            k = 3 if v * c < -.1 else 2
            if abs(v) > half - .45 and v * c > 0 or u > .8: k = 1
            if abs(v) < .2 and -.8 < u < .7: k = 4
            a[py, px] = rgb(ramp[k])
    return a


def one(n):
    """Leaf `n` of the sheet, whole, on the lower edge of its cell: every fourth is larger than the rest."""
    r = random.Random(40 + n); a = np.zeros((CELL[1], CELL[0], 4), np.uint8)
    long = r.uniform(6.4, 7.4) if n % 4 == 3 else r.uniform(4.0, 5.8)
    leaf(a, CELL[0] / 2, CELL[1] / 2, (n * 0.381966 + r.uniform(-.04, .04)) * math.tau, long, long * r.uniform(.5, .66), RAMPS[(0, 0, 1, 0, 2, 0, 1, 3)[(n * 3) % 8]], r.choice((0, 0, 1.5, 2.5)))
    ys = np.nonzero(a[..., 3].any(1))[0]; return np.roll(a, CELL[1] - 1 - ys.max(), 0)


def main():
    im = Image.fromarray(np.vstack([np.hstack([one(y * IN_ROW + x) for x in range(IN_ROW)]) for y in range(ROWS)])); im.save(HERE / NAME)
    if "--copy" in sys.argv: (HERE.parents[3] / "game/art/fable" / NAME).write_bytes((HERE / NAME).read_bytes())


if __name__ == "__main__": main()
