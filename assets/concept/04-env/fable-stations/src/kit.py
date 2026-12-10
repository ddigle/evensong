"""Shared by build.py and pieces.py: the north star's palette, the snap to it, reading raw/ and writing ../."""
from collections import Counter
from pathlib import Path
from PIL import Image

SRC = Path(__file__).parent
OUT = SRC.parent
REPO = OUT.parents[3]
REF = OUT.parent / "fable-draft" / "village_front_v01.png"


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# The north star's 37 colours, its stone and wood ramps by name (dark to light).
PAL = [c for c, _ in Counter(Image.open(REF).convert("RGB").get_flattened_data()).most_common()]
OUTL = rgb("19100f")
ST = [rgb(h) for h in ("322f39", "534445", "6c5d58", "827164", "a08973", "c7a482")]
WD = [rgb(h) for h in ("3f221f", "582e26", "734430", "915c3e", "ae7344", "d7804e")]

# The stations' palette: the north star without its black, its pinks (the plaza's stones) and its roof blues, which steel, wax and glass went
# to in a plain snap, and with warm steel, cream, glass, potion red and herb green, which it has no match for. Its lightest cream (#f9edd5,
# luma 237) and lamp yellow (#fbe179, 220; here #f5d972, 213) are out too: brief §5.7 keeps life-side highlights under 215, so the altar's
# flames stay the brightest.
NOT_HERE = {rgb(h) for h in ("000000", "f3ae94", "d48f81", "a46258", "bf7460", "7f969c", "5d7b82", "414e5e", "f9edd5", "fbe179")}
EXTRA = [rgb(h) for h in ("f5d972", "c4bbae", "9c948c", "77706c", "e8d3ab", "d8bf96", "b9c6bd", "c43a2c", "8e2a22", "2f4a22", "46692e", "6a8f3c")]
THINGS = [c for c in PAL if c not in NOT_HERE] + EXTRA


def luma(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def nearest(c, pal=PAL):
    return min(pal, key=lambda p: 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2)


def snap(im, remap=None, pal=THINGS):
    """Every opaque pixel to the nearest colour of `pal`, alpha to 0 / 255."""
    im = im.convert("RGBA")
    px = im.load()
    cache = {}
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            if c[:3] not in cache:
                n = nearest(c[:3], pal)
                cache[c[:3]] = (remap or {}).get(n, n)
            px[x, y] = cache[c[:3]] + (255,)
    return im


def raw(cell):
    return Image.open(SRC / "raw" / f"{cell}.png").convert("RGBA")


def solid(c):
    return tuple(c) + (255,)


def save(im, name):
    im.save(OUT / name)
    b = im.getbbox()
    print("wrote %-28s %s opaque x %d..%d y %d..%d" % (name, im.size, b[0], b[2] - 1, b[1], b[3] - 1))
