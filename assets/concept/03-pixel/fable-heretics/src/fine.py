"""The priest's shield and heal as the turned look shows them (MapCam.dotted): four dots to a px of fx_shield_f01 and fx_heal_f01, drawn by rule, nothing
generated. The ring is as wide as the one that breaks (fable-skill-vfx/src/fine.py: shield_break, 40 dots), so one goes over into the other.

python3 fine.py [--copy]: ../fx_<name>_fine_f01.png, and with --copy to game/art/enemies too.
"""
import math
import os
import shutil
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..")
GAME = os.path.join(HERE, "../../../../../game/art/enemies")
SIZE = 96
FRAMES = {"shield": 12, "heal": 8}
PALE, LIGHT, VIOLET, DEEP, DARK = (226, 208, 246), (184, 150, 224), (138, 98, 190), (86, 54, 126), (40, 22, 54)
RING = 40
# of the heal's crosses: how far to the side and how high over the middle each sets out (dots), when (0 .. 1 of the round), how long its arms are
CROSSES = [(-30, -12, 0.0, 5), (32, 0, 0.35, 5), (-22, 16, 0.55, 4), (24, -20, 0.75, 4), (41, 18, 0.1, 2), (-41, 8, 0.85, 2)]
RISES = 26


class Cell:
    def __init__(self):
        self.im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

    def dot(self, x, y, c, under=False):
        x, y = math.floor(SIZE / 2 + x), math.floor(SIZE / 2 + y)
        if 0 <= x < SIZE and 0 <= y < SIZE and not (under and self.im.getpixel((x, y))[3]):
            self.im.putpixel((x, y), c + (255,))

    def edged(self):
        """One dark dot round all of it."""
        was = self.im.copy()
        for y in range(SIZE):
            for x in range(SIZE):
                if was.getpixel((x, y))[3] == 0 and any(0 <= x + a < SIZE and 0 <= y + b < SIZE and was.getpixel((x + a, y + b))[3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    self.im.putpixel((x, y), DARK + (255,))
        return self.im


def shield(f):
    """A thin ring with a stud on each of four sides, two glints going round it, and a broken line inside."""
    c = Cell()
    turn = math.pi * f / FRAMES["shield"]    # half a round: there are two of them
    for y in range(-SIZE // 2, SIZE // 2):
        for x in range(-SIZE // 2, SIZE // 2):
            r, a = math.hypot(x + 0.5, y + 0.5), math.atan2(y + 0.5, x + 0.5)
            if abs(r - RING) < 1.0:
                off = abs((a - turn + math.pi / 2) % math.pi - math.pi / 2)
                c.dot(x, y, PALE if off < 0.16 else LIGHT if off < 0.5 else VIOLET)
    for i in range(4):
        a = math.pi / 2 * i
        for y in range(-3, 3):
            for x in range(-3, 3):
                if abs(x + 0.5) + abs(y + 0.5) <= 3:
                    c.dot(x + round(math.cos(a) * RING), y + round(math.sin(a) * RING), PALE if abs(x + 0.5) + abs(y + 0.5) <= 1 else LIGHT)
    c.edged()
    for y in range(-SIZE // 2, SIZE // 2):
        for x in range(-SIZE // 2, SIZE // 2):
            r, a = math.hypot(x + 0.5, y + 0.5), math.atan2(y + 0.5, x + 0.5)
            if abs(r - RING + 5) < 0.5 and (a / math.tau * 16 + 0.5) % 1 < 0.6:
                c.dot(x, y, DEEP, True)
    return c.im


def heal(f):
    c = Cell()
    for x, y, when, arm in CROSSES:
        t = (f / FRAMES["heal"] + when) % 1.0
        far = arm if 0.12 < t < 0.7 else arm - 1 if t < 0.88 else arm - 2
        if far < 1:
            continue
        up = y + RISES / 2 - RISES * t
        thick = 1 if arm > 3 and far > 3 else 0
        for k in range(-far, far + 1):
            for w in range(-thick, thick + 1):
                tone = PALE if w == 0 and abs(k) < far and t < 0.7 else LIGHT if w == 0 or t < 0.35 else VIOLET
                c.dot(x + k, up + w, tone)
                c.dot(x + w, up + k, tone)
        for k in range(1 - far, far) if t < 0.7 else ():    # the other bar's sides lay over it
            c.dot(x + k, up, PALE)
            c.dot(x, up + k, PALE)
    return c.edged()


def main():
    for name, n in FRAMES.items():
        out = Image.new("RGBA", (n * SIZE, SIZE), (0, 0, 0, 0))
        for f in range(n):
            out.paste(globals()[name](f), (f * SIZE, 0))
        path = os.path.join(OUT, "fx_%s_fine_f01.png" % name)
        out.save(path)
        if "--copy" in sys.argv:
            shutil.copyfile(path, os.path.join(GAME, os.path.basename(path)))
        print(name, out.size)


main()
