"""The stones and mushrooms that lie in the open, and the stones with a candle round the rare zone, as fine as the turned look's figures (64 dots to a tile). By code alone.

  python finds.py            -> finds_f01.png beside src/
  python finds.py --copy     -> and into game/art/fable/

Each is a small solid looked at as the game does (30 degrees down), a dot at a time, in the few tones of its own ramp, with an edge where it ends.
A cell is CELL dots, its foot FOOT dots above the lower edge. Columns: KINDS; rows: VARIANTS, each one of its own.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

CELL = 48
FOOT = 2
VARIANTS = 3
KINDS = ["stone_a", "stone_b", "stone_c", "stone_mossy", "stone_veined", "stone_mould", "mushroom_a", "mushroom_b", "mushroom_c", "mushroom_d", "mushroom_ash", "waystone"]
HERE = Path(__file__).resolve().parent.parent
MOST = 215  # as the plants: nothing alive is as bright as the altar's fire
DOWN = math.radians(30)
LIGHT = np.array([-0.55, -0.45, 0.70]) / math.hypot(0.55, 0.45, 0.70)  # from the upper left, as on the plants

EARTH = ["#2a211d", "#493b31", "#695747", "#89755f", "#a79278", "#c3b092"]
GREY = ["#1e2025", "#363941", "#545861", "#747880", "#96999d", "#b9bab6"]
SAND = ["#2c2521", "#4b4037", "#6f614e", "#918169", "#b2a186", "#cec1a5"]
NIGHT = ["#131118", "#25222c", "#3a3644", "#534e5e", "#706a7e", "#918a9f"]
DULL = ["#1f231d", "#383f34", "#565f50", "#77816f", "#98a18f", "#b8c0ac"]
MOSS = ["#18250d", "#2a3f14", "#43611b", "#628428", "#87a63d", "#adc55f"]
VIOLET = ["#3d1670", "#5a239a", "#7f38c8", "#a45be8", "#c48cf7", "#dcb8ff"]
MOULD = ["#3f5a41", "#5f8260", "#86ab83", "#acd0a4", "#c9e6bd", "#dcf2d0"]
CREAM = ["#4b3523", "#7b5d3f", "#a8865c", "#ccac7f", "#e4cca1", "#f1e2c2"]
BROWN = ["#27100a", "#48200f", "#6e3317", "#944e24", "#b8713c", "#d79a62"]
ORANGE = ["#54140a", "#8a270a", "#bf430c", "#e56519", "#f58c38", "#fcba70"]
TAN = ["#38261a", "#60442d", "#8a6643", "#b08a5e", "#cdaa7b", "#e3c89c"]
ASHEN = ["#24262c", "#454852", "#6e727e", "#989ca7", "#c0c3ca", "#dfe1e5"]
GILT = ["#3a2409", "#6b4413", "#a06c1c", "#cf9a2c", "#f0c74e", "#fbe179"]
WAX = ["#5a4630", "#8d7552", "#bda47a", "#dccaa2", "#efe3c2", "#f9edd5"]
STEM = ["#46382b", "#75624c", "#a38f72", "#c8b596", "#dfd0b4", "#ece2cc"]


def rgb(h):
    c = [int(h[i:i + 2], 16) for i in (1, 3, 5)]
    return tuple(round(v * min(1.0, MOST / max(c))) for v in c)


class Noise:
    """Soft blotches in space, -1..1."""

    def __init__(self, rng, size):
        self.v = rng.uniform(-1, 1, (16, 16, 16))
        self.size = size

    def at(self, p):
        q = p / self.size + 7.3
        i = np.floor(q).astype(int)
        f = q - i
        f = f * f * (3 - 2 * f)
        out = 0.0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = np.abs(1 - dx - f[..., 0]) * np.abs(1 - dy - f[..., 1]) * np.abs(1 - dz - f[..., 2])
                    out = out + w * self.v[(i[..., 0] + dx) % 16, (i[..., 1] + dy) % 16, (i[..., 2] + dz) % 16]
        return out


class Body:
    """inside(p) > 0 within; tone(p, n) -> (which ramp, how light 0..5)."""

    def __init__(self, inside, tone, ramps, sides=None):
        self.inside, self.tone, self.ramps, self.sides = inside, tone, ramps, sides


def rock(rng, at, size, faces=15, flat=0.0, top=None):
    """A stone with sides: what is left of a round (x, y, z half sizes) cut by planes."""
    size = np.array(size, float)
    ns, ds = [], []
    turn = rng.uniform(0, 6.3)
    for i in range(faces):
        z = 1 - (i + 0.5) / faces * 1.35
        a = turn + i * 2.39996 + rng.uniform(-0.3, 0.3)
        n = np.array([math.cos(a) * math.sqrt(max(1 - z * z, 0)), math.sin(a) * math.sqrt(max(1 - z * z, 0)), z])
        n = n / size
        n /= np.linalg.norm(n)
        ns.append(n)
        ds.append(np.linalg.norm(n * size) * rng.uniform(0.82, 0.98))
    if top is not None:
        ns.append(np.array([rng.uniform(-0.08, 0.08), -0.08, 1.0])), ds.append(top)
    ns, ds, at = np.array(ns), np.array(ds), np.array(at, float)
    ns /= np.linalg.norm(ns, axis=1)[:, None]

    def side(p):
        return ds - (p - at) @ ns.T

    return lambda p: np.minimum(side(p).min(-1), p[..., 2] + 0.01), lambda p: side(p).argmin(-1), ns


def stone(rng, at, size, ramp, faces=15, top=None, base=1.15, more=None, ramps=()):
    inside, side, ns = rock(rng, at, size, faces, top=top)
    blot, grain = Noise(rng, 5.0), Noise(rng, 1.7)
    own = rng.uniform(-0.35, 0.35, len(ns))

    def tone(p, n):
        k = side(p)
        lit = ns[k] @ LIGHT
        t = base + 2.9 * np.clip(lit, -0.25, 1) + own[k] + 0.55 * blot.at(p) + 0.35 * grain.at(p) - 0.9 * np.clip(1 - p[..., 2] / 3.0, 0, 1)
        which = np.zeros(t.shape, int)
        return more(p, ns[k], t, which) if more else (which, t)

    return Body(inside, tone, (ramp, *ramps), side)


def cap(rng, at, r, h, ramp, spots=None, lean=(0.0, 0.0), flat=1.0, base=1.5):
    """A dome of radius r and height h whose rim is at `at`; spots: how many."""
    at = np.array(at, float)
    blot = Noise(rng, 3.0)
    dots = []
    if spots:
        for i in range(spots):
            a, e = i * 2.39996 + rng.uniform(0, 0.8), math.acos(1 - 0.85 * (i + 0.5) / spots)
            dots.append((math.cos(a) * math.sin(e), math.sin(a) * math.sin(e), math.cos(e), rng.uniform(0.16, 0.27)))

    def local(p):
        q = p - at
        z = q[..., 2] - q[..., 0] * lean[0] - q[..., 1] * lean[1]
        return q[..., 0] / r, q[..., 1] / r, z / h

    def inside(p):
        x, y, z = local(p)
        under = z + 0.22 * np.clip(1 - (x * x + y * y), 0, 1)
        return np.where(under > -0.16, 1 - (x * x + y * y + np.abs(np.clip(z, 0, None)) ** (2.0 * flat)), -1)

    def tone(p, n):
        x, y, z = local(p)
        t = base - 0.5 + 3.9 * np.clip(n @ LIGHT, 0, 1) ** 1.25 + 0.3 * blot.at(p)
        which = np.zeros(t.shape, int)
        rim = z < 0.02
        t = np.where(rim, 0.6, t)
        for a, b, c, s in dots:
            l = np.sqrt(x * x + y * y + np.clip(z, 0, None) ** 2) + 1e-6
            near = (x - a * l) ** 2 + (y - b * l) ** 2 + (np.clip(z, 0, None) - c * l) ** 2 < s * s
            which = np.where(near & ~rim, 1, which)
            t = np.where(near & ~rim, t + 1.0, t)
        return which, t

    return Body(inside, tone, (ramp, STEM))


def stem(rng, foot, head, r0, r1, ramp=STEM, ring=None, base=1.4):
    foot, head = np.array(foot, float), np.array(head, float)
    blot = Noise(rng, 2.0)

    def inside(p):
        t = np.clip((p[..., 2] - foot[2]) / max(head[2] - foot[2], 0.1), 0, 1)
        c = foot + (head - foot) * t[..., None]
        r = r0 + (r1 - r0) * t ** 0.6
        if ring is not None:
            r = np.where(np.abs(t - ring) < 0.055, r + 1.5, r)
        d = np.hypot(p[..., 0] - c[..., 0], p[..., 1] - c[..., 1])
        return np.where((p[..., 2] >= foot[2]) & (p[..., 2] <= head[2]), r - d, -1)

    def tone(p, n):
        t = base + 2.6 * np.clip(n @ LIGHT, -0.3, 1) + 0.25 * blot.at(p) - 1.1 * np.clip(1 - (head[2] - p[..., 2]) / 3.0, 0, 1)
        return np.zeros(t.shape, int), t

    return Body(inside, tone, (ramp,))


def look(bodies):
    """The cell, its lowest dot FOOT above the lower edge, its middle in the middle."""
    n = CELL
    u, v = np.meshgrid(np.arange(n) + 0.5 - n / 2, n - 12 - (np.arange(n) + 0.5))
    steps = np.arange(-34.0, 34.0, 0.2)
    up, into = np.array([0, math.sin(DOWN), math.cos(DOWN)]), np.array([0, math.cos(DOWN), -math.sin(DOWN)])
    start = u[..., None] * np.array([1.0, 0, 0]) + v[..., None] * up
    best = np.full((n, n), np.inf)
    which = np.full((n, n), -1)
    for i, b in enumerate(bodies):
        for s in steps[::-1]:
            best_i = b.inside(start + s * into) > 0
            which = np.where(best_i & (s <= best), i, which)
            best = np.where(best_i & (s <= best), s, best)
    im = np.zeros((n, n, 4), np.uint8)
    tone, ramp, side = np.zeros((n, n)), np.zeros((n, n), int), np.zeros((n, n), int)
    p = start + np.where(np.isfinite(best), best, 0)[..., None] * into
    for i, b in enumerate(bodies):
        m = which == i
        if not m.any():
            continue
        q = p[m]
        g = np.stack([b.inside(q + e) - b.inside(q - e) for e in np.eye(3) * 0.35], -1)
        g = -g / (np.linalg.norm(g, axis=-1)[:, None] + 1e-9)
        ramp[m], tone[m] = b.tone(q, g)
        side[m] = b.sides(q) if b.sides else 0
    for y in range(n):
        for x in range(n):
            i = which[y, x]
            if i < 0:
                continue
            k = int(np.clip(round(tone[y, x]), 1, 5))
            around = {(dx, dy): which[y + dy, x + dx] if 0 <= x + dx < n and 0 <= y + dy < n else -1 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))}
            if any(w < 0 for w in around.values()):
                k = 0 if around[(1, 0)] < 0 or around[(0, 1)] < 0 or k < 3 else 1  # its edge, softer where the light falls
            elif any(w != i and best[y + dy, x + dx] < best[y, x] - 1.2 for (dx, dy), w in around.items()):
                k = max(k - 2, 0)  # behind another
            elif bodies[i].sides and side[y, x] != side[y + 1, x] and which[y + 1, x] == i and tone[y + 1, x] < tone[y, x] - 0.5:
                k = min(k + 1, 5)  # a side's upper edge catches the light
            edge = any(w < 0 for w in around.values()) and bodies[i].ramps[ramp[y, x]] is not MOSS
            im[y, x] = (*rgb(bodies[i].ramps[0 if edge else ramp[y, x]][k]), 255)
    for _ in range(3):  # no single dot hangs below
        a = np.pad(im[..., 3] > 0, 1)
        im[(a[1:-1, 1:-1] & ~a[2:, 1:-1] & ~(a[1:-1, 2:] & a[1:-1, :-2]))  & (a[1:-1, 2:] == a[1:-1, :-2])] = 0
    ys, xs = np.nonzero(im[..., 3])
    return np.roll(np.roll(im, n - FOOT - 1 - ys.max(), 0), n // 2 - (xs.min() + xs.max() + 1) // 2, 1)


def mossy(rng):
    edge, tuft = Noise(rng, 4.0), Noise(rng, 1.3)

    def more(p, n, t, which):
        on = n[..., 2] * 1.1 + 0.55 * edge.at(p) + 0.25 * tuft.at(p) + p[..., 2] * 0.035 > 0.85
        return np.where(on, 1, which), np.where(on, 1.2 + 2.3 * np.clip(n @ LIGHT, 0, 1) + 1.1 * tuft.at(p), t)

    return more


def veined(rng):
    a, b, w = Noise(rng, 9.0), Noise(rng, 9.0), Noise(rng, 2.5)

    def more(p, n, t, which):
        line = np.minimum(np.abs(a.at(p) + 0.05 * w.at(p)), np.abs(b.at(p) + 0.05 * w.at(p)) + 0.02)
        on = line < 0.058
        return np.where(on, 1, which), np.where(on, 2.6 + 1.3 * np.clip(n @ LIGHT, 0, 1) + 0.8 * w.at(p), t)

    return more


def mouldy(rng):
    a, w = Noise(rng, 4.2), Noise(rng, 1.2)

    def more(p, n, t, which):
        v = a.at(p) + 0.22 * w.at(p) + 0.18 * n[..., 2]
        on = v > 0.2
        return np.where(on, 1, which), np.where(on, 1.6 + 2.0 * np.clip(n @ LIGHT, 0, 1) + np.where(v < 0.3, -0.9, 0.0) + 0.5 * w.at(p), t)

    return more


def sign(rng, moss):
    """Moss about its foot and on its shoulders, and the lamp's sign cut in the side that is seen, gilt."""
    grow = mossy(rng)
    edge = Noise(rng, 3.0)

    def more(p, n, t, which):
        low = (p[..., 2] < 3.2 + 2.2 * edge.at(p)) | ((n[..., 2] > 0.5) & (edge.at(p) > 0.25 - moss))
        which, t = np.where(low, 1, which), np.where(low, 1.4 + 2.2 * np.clip(n @ LIGHT, 0, 1) + 0.8 * edge.at(p), t)
        across = (p[..., 0] * np.sign(n[..., 0]) + p[..., 1]) / math.sqrt(2)   # from the middle of the side, whichever of the two
        z = p[..., 2] - 12.5
        wide = np.where(z < 0, np.sqrt(np.clip(2.9 ** 2 - z * z, 0, None)), 2.9 * np.clip(1 - z / 6.5, 0, None))
        cut = (n[..., 1] < -0.3) & (np.abs(n[..., 0]) > 0.3) & (n[..., 2] < 0.5) & (np.abs(across) < wide)
        return np.where(cut, 2, which), np.where(cut, 4.0 - 1.3 * (n[..., 0] > 0) - 1.4 * (np.hypot(across, z + 0.4) < 1.1), t)

    return more


def post(rng, half, high, ramp, moss, lean):
    """A standing stone, narrower to its top, its edges broken."""
    faces = [(-1, -1, 0.10), (1, -1, 0.10), (-1, 1, 0.10), (1, 1, 0.10), (lean, -0.06, 1.0), (-0.6, -0.6, 0.75), (0.6, -0.6, 0.75), (-1, 0, 0.10), (1, 0, 0.10), (0, -1, 0.10)]
    ns = np.array([np.array(v, float) / np.linalg.norm(v) for v in faces])
    ds = np.array([half] * 4 + [high, high * 0.66 + half * 0.66, high * 0.66 + half * 0.66] + [half * 1.3] * 3) + rng.uniform(-0.4, 0.4, len(faces))
    blot, grain, chip = Noise(rng, 5.0), Noise(rng, 1.7), Noise(rng, 3.4)
    own = rng.uniform(-0.25, 0.25, len(ns))
    side = lambda p: ds - p @ ns.T + 0.5 * chip.at(p)[..., None]
    more = sign(rng, moss)

    def tone(p, n):
        k = side(p).argmin(-1)
        t = 1.25 + 2.9 * np.clip(ns[k] @ LIGHT, -0.25, 1) + own[k] + 0.5 * blot.at(p) + 0.4 * grain.at(p) - 0.9 * np.clip(1 - p[..., 2] / 3.0, 0, 1)
        return more(p, ns[k], t, np.zeros(t.shape, int))

    return Body(lambda p: np.minimum(side(p).min(-1), p[..., 2] + 0.01), tone, (ramp, MOSS, GILT), lambda p: side(p).argmin(-1))


def disc(rng, z, r, h, ramp, base=1.9):
    def inside(p):
        return np.minimum(r - np.hypot(p[..., 0], p[..., 1]), np.minimum(p[..., 2] - z, z + h - p[..., 2]))
    return Body(inside, lambda p, n: (np.zeros(p.shape[:-1], int), base + 2.6 * np.clip(n @ LIGHT, -0.3, 1)), (ramp,))


def waystone(v):
    rng = np.random.default_rng([41, v])
    u = rng.uniform
    high = [23.0, 21.0, 24.0][v]
    out = [post(rng, [6.4, 7.0, 6.0][v], high, GREY, [0.0, 0.25, 0.1][v], [0.05, -0.08, 0.02][v])]
    out.append(disc(rng, high - 0.6, 4.6, 1.6, GILT))
    out.append(disc(rng, high + 1.0, 1.9, 5.0, WAX, 2.2))
    s = [-1, 1, -1][v]
    out.append(stone(rng, (s * 8.5, -5, 1), (4.2, 3.6, 3.8), GREY, 11))
    if v != 1:
        out.append(stone(rng, (-s * 8, -3, 0.5), (3.2, 2.8, 2.6), GREY, 11))
    return look(out)


def find(kind, v):
    if kind == "waystone":
        return waystone(v)
    rng = np.random.default_rng([KINDS.index(kind), v, 7])
    u = rng.uniform
    if kind == "stone_a":
        out = [stone(rng, (0, 0, 4), (14 + u(-1, 1), 11, 11 + u(-1, 1.5)), EARTH)]
        return look(out + ([stone(rng, (13 * (1 if v == 1 else -1), -8, 1), (5, 4.5, 4.5), EARTH, 11)] if v else []))
    if kind == "stone_b":
        spots = [((-7, 1, 2), 7.5), ((6, -4, 1.5), 6), ((3, 7, 1), 4.5), ((-4, -9, 1), 4)][:3 + v % 2]
        return look([stone(rng, (x + u(-1, 1), y + u(-1, 1), z), (r * 1.15, r, r * 0.85), GREY, 13, base=1.25) for (x, y, z), r in spots])
    if kind == "stone_c":
        slabs = [stone(rng, (0, 0, 1), (15, 11, 7), SAND, 13, top=3.6), stone(rng, (u(-3, 3), 1, 6.4), (11.5, 8.5, 6), SAND, 13, top=3.2)]
        return look(slabs + ([stone(rng, (u(-2, 2), 1, 11), (7, 5.5, 4), SAND, 12, top=2.3)] if v == 1 else []))
    if kind == "stone_mossy":
        return look([stone(rng, (0, 0, 4), (14, 11, 11 + u(-1, 1)), GREY, more=mossy(rng), ramps=(MOSS,)), stone(rng, (12 if v % 2 else -12, -7, 1), (5.5, 5, 5), GREY, 11, more=mossy(rng), ramps=(MOSS,))])
    if kind == "stone_veined":
        return look([stone(rng, (0, 0, 4), (12.5, 10.5, 14 + u(-1, 1)), NIGHT, 14, more=veined(rng), ramps=(VIOLET,), base=1.3)])
    if kind == "stone_mould":
        return look([stone(rng, (0, 0, 4), (14, 11.5, 10 + u(-1, 1)), DULL, 16, more=mouldy(rng), ramps=(MOULD,))])
    places = [[(-7, 2, 1.0), (5, 4, 0.8), (3, -7, 0.62)], [(6, 2, 1.0), (-6, 3, 0.7), (-2, -7, 0.78)], [(0, 4, 1.0), (-10, -2, 0.66), (9, -3, 0.74), (1, -9, 0.5)]][v]
    out = []
    for x, y, big in places:
        x, y, big = x + u(-1, 1), y + u(-1, 1), big * u(0.94, 1.05)
        dx, dy, lean = u(-1.5, 1.5), u(-0.5, 0.5), (u(-0.16, 0.16), u(0.0, 0.14))
        if kind == "mushroom_a":     # field mushrooms: pale round caps, close together
            out += [stem(rng, (x, y, 0), (x + dx, y + dy, 11 * big), 2.6 * big, 2.1 * big), cap(rng, (x + dx, y + dy, 10.5 * big), 7.4 * big, 5.6 * big, CREAM, lean=lean, base=1.9)]
        elif kind == "mushroom_b":   # thick brown caps on stout feet
            out += [stem(rng, (x, y, 0), (x + dx, y + dy, 11 * big), 3.9 * big, 2.9 * big), cap(rng, (x + dx, y + dy, 10.5 * big), 8.0 * big, 6.0 * big, BROWN, lean=lean, flat=1.15)]
        elif kind == "mushroom_c":   # orange with pale warts
            out += [stem(rng, (x, y, 0), (x + dx, y + dy, 13.5 * big), 2.9 * big, 1.9 * big, ring=0.6), cap(rng, (x + dx, y + dy, 13 * big), 7.8 * big, 6.0 * big, ORANGE, max(int(9 * big), 5), lean)]
        elif kind == "mushroom_d":   # flat caps on long stems
            tall = 16 * big * u(0.9, 1.1)
            out += [stem(rng, (x, y, 0), (x + dx * 1.6, y + dy, tall), 1.9 * big + 0.4, 1.2 * big + 0.3, TAN, 0.62), cap(rng, (x + dx * 1.6, y + dy, tall - 0.5), 7.8 * big, 3.0 * big, TAN, lean=lean, base=1.9)]
        else:                        # ashen: pointed caps, thin
            tall = 14 * big
            out += [stem(rng, (x, y, 0), (x + dx * 1.4, y + dy, tall), 1.8 * big + 0.3, 1.4 * big + 0.2, ASHEN), cap(rng, (x + dx * 1.4, y + dy, tall - 1.0), 6.2 * big, 7.6 * big, ASHEN, lean=lean, flat=0.62, base=1.7)]
    return look(out)


def main():
    sheet = np.zeros((CELL * VARIANTS, CELL * len(KINDS), 4), np.uint8)
    for i, kind in enumerate(KINDS):
        for v in range(VARIANTS):
            sheet[v * CELL:(v + 1) * CELL, i * CELL:(i + 1) * CELL] = find(kind, v)
    out = [HERE / "finds_f01.png"]
    if "--copy" in sys.argv:
        out.append(HERE.parents[3] / "game/art/fable/finds_f01.png")
    for p in out:
        Image.fromarray(sheet).save(p, optimize=True)
        print(p, sheet.shape[1], sheet.shape[0])


if __name__ == "__main__":
    main()
