"""The corrupted's pool, painted over the workbench's strips (their outline, size and frames stay): dark inside, bubbles that swell and burst, a bright rim 3 px wide, cream to olive.
Its own flat olive was close to the floor's mould (prompts.md §4). `paint` for the pool lying there, `clearing` for the one that is cleaned away."""
import random
from PIL import Image

EDGE, HOT, RIM, UNDER = "#19100f", "#f4f3c0", "#dce87a", "#a9c04e"
SHALLOW, BODY, DEEP = "#6f8f3a", "#465c26", "#2b3a1b"
LIT = {HOT: 255, RIM: 255, UNDER: 205}  # what glows, and how much
SEED = 7
SIDES = ((1, 0), (-1, 0), (0, 1), (0, -1))
CORNERS = ((1, 1), (-1, 1), (1, -1), (-1, -1))


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def _border(area, near=SIDES):
    return {p for p in area if any((p[0] + x, p[1] + y) not in area for x, y in near)}


def _depth(area):
    """How many pixels in from its border each pixel of `area` lies (1: on it)."""
    d, k = {}, 0
    area = set(area)
    while area:
        k += 1
        ring = _border(area, SIDES + (CORNERS if k % 2 == 0 else ()))
        d.update(dict.fromkeys(ring, k))
        area -= ring
    return d


def _shade(p, k):
    k -= (p[0] * 7 + p[1] * 13) % 5 == 0 and k > 3  # the bands' edges are not even
    return rgb(HOT if k <= 1 else RIM if k <= 2 else UNDER if k <= 3 else SHALLOW if k <= 4 else BODY if k <= 8 else DEEP)


def _cells(strip, w):
    return [strip.crop((x, 0, x + w, strip.height)) for x in range(0, strip.width, w)]


def _joined(cells, size):
    out = Image.new("RGBA", size)
    for i, c in enumerate(cells):
        out.paste(c, (i * c.width, 0))
    return out


def paint(strip, w):
    frames, common = [], None
    for im in _cells(strip, w):
        px = im.load()
        full = {(x, y) for y in range(im.height) for x in range(w) if px[x, y][3]}
        rim = _border(full)
        d = _depth(full - rim)
        frames.append((rim, d))
        deep = {p for p, k in d.items() if k >= 6}
        common = deep if common is None else common & deep
    rng = random.Random(SEED)
    free, spots = sorted(common), []  # where bubbles come up: far from each other, each in its own time
    rng.shuffle(free)
    for p in free:
        if len(spots) < (4 if w < 60 else 9) and all((p[0] - q[0]) ** 2 + ((p[1] - q[1]) * 1.2) ** 2 > 62 for q in spots):
            spots.append(p)
    cells = []
    for f, (rim, d) in enumerate(frames):
        im = Image.new("RGBA", (w, strip.height))
        px = im.load()
        for p in rim:
            px[p] = rgb(EDGE)
        for p, k in d.items():
            px[p] = _shade(p, k)

        def put(x, y, c):
            if d.get((x, y), 0) >= 4:  # never over the rim
                px[x, y] = rgb(c)
        for i, (x, y) in enumerate(spots):
            t = (f + i * 3) % len(frames)
            if t < 5:  # it swells
                r = (1, 1, 2, 3, 3)[t]
                for yy in range(-r, r + 1):
                    for xx in range(-r, r + 1):
                        far = xx * xx + yy * yy
                        if far <= r * r + r * 0.7:
                            skin = far > (r - 1) * (r - 1) + (r - 1) * 0.7
                            put(x + xx, y + yy, (RIM if yy < 0 or t == 4 else UNDER) if skin else BODY if r > 1 else HOT)
                if r > 1:
                    put(x - 1, y - 1, HOT)
            elif t == 5:  # and bursts
                for xx, yy in ((-4, 0), (4, 0), (0, -4), (0, 4), (-3, -3), (3, -3), (-3, 3), (3, 3)):
                    put(x + xx, y + yy, HOT)
            elif t == 6:
                for xx, yy in ((-5, -1), (5, 0), (-1, -5), (1, 5)):
                    put(x + xx, y + yy, UNDER)
        cells.append(im)
    return _joined(cells, strip.size)


def clearing(strip, w):
    """What is left of the pool while it is cleaned away, shaded alike; the light and the dust over it stay."""
    cells = _cells(strip, w)
    for im in cells:
        px = im.load()
        full = {(x, y) for y in range(im.height) for x in range(w) if px[x, y][3]}
        body = {p for p in full if px[p] == rgb(SHALLOW)}
        for p, k in _depth(full - _border(full)).items():
            if p in body:
                px[p] = _shade(p, k)
    return _joined(cells, strip.size)
