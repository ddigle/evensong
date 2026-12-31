"""The bell tower the villagers build with the player (● R126), at each of its stages: belfry_0 the plot staked out, _1 the ground dug and the first
stones laid, _2 the walls half up and the frame over them, scaffolded, _3 under its roof, the scaffold still about it, _4 done. The bell of _4 is a
model of its own, belfry_bell, round the point it swings from: HANGS, px over the plot's middle. The plot is 3 x 2 cells, (0, 0) its middle."""
import random
from houses import door, window
from ray import *
from kit import *
from things import stakes

TURN = 9; W, D = 13.5, 12.5         # half its breadth and depth over the stone foot
FOOT, STONE, LOFT, PLATE, TIP = 4, 29, 47, 75, 98        # heights: the foot's top, the stone's, the bell floor, the plate under the roof, the roof's tip
BACK = 4                            # the tower stands so far back in its plot: the bell waits before it
HANGS = (-2.5, 2.5 - BACK, PLATE - 6.5)       # low enough to be seen under the eaves, and beside the near post from a corner
HX, HY = 19.8, 20.8                 # the stakes: the plot is 24 px and 25.8 to each side (its depth is the map's over ray.A), and the model stands turned in it


CORD = 9.5         # so high the cord runs from stake to stake


def pegs(s, sag=.9):
    """stakes and a cord, with strips of cloth on it: the site is seen from across the square, over what the villagers lay before it"""
    c = [(-HX, -HY), (HX, -HY), (HX, HY), (-HX, HY)]
    for i, (x, y) in enumerate(c):
        s.beam((x, y, 0), (x + .5, y, CORD + 2.6), 2, base=.9); s.box((x + .5, y, CORD + 1.8), (1.4, 1.4, .8), RED, base=1.6); q = c[(i + 1) % 4]; m = ((x + q[0]) / 2, (y + q[1]) / 2, CORD - sag)
        s.beam((x, y, CORD), m, .85, CLOTH, base=1.4, g=1100); s.beam(m, (*q, CORD), .85, CLOTH, base=1.4, g=1100)
        for k in range(5):
            t = (k + .5) / 5; h = 2.1 + (k * 7 + i * 3) % 3 * .25; flat = (1.5, .35, h) if i % 2 == 0 else (.35, 1.5, h)
            s.box((x + (q[0] - x) * t, y + (q[1] - y) * t, CORD - sag * (1 - abs(2 * t - 1)) - h), flat, (CLOTH, BLUE)[(k + i) % 2], base=.4, g=1101 + k % 2)


def boards(s, x, y, n=4, d=8, long=9):
    for k in range(n): s.box((x + k * .4, y + (k % 2) * .8, 1 + k * 1.7), (long, 3.4, .8), PALE, base=1, R=Rz(d - k * 6), mat=m_plank(3, 1))


def heap(s, x, y, n=9, seed=5, wide=6):
    r = random.Random(seed)
    for k in range(n): a = r.random() * 6.28; q = r.random() * wide * (.5 if k > n * .6 else 1); s.box((x + math.cos(a) * q, y + math.sin(a) * q * .8, 1.7 + (k > n * .6) * 3), (2.8, 2.3, 1.8), STON, base=1 + r.random() * .5, mat=m_stone(9, 9), R=Rz(r.random() * 90))


def plot(s): pegs(s); heap(s, -9, 2); boards(s, 9, -2)


def shears(s):
    """three poles tied at the top, and a stone on a rope: what tells the second stage from the first"""
    top = (-6, -5, 35)
    for x, y in ((-15, -12), (5, -13), (-6, 9)): s.rod((x, y, 0), (top[0] + (top[0] - x) * .10, top[1] + (top[1] - y) * .10, top[2] + 3.4), 1.25, PALE, base=1, g=1990)
    s.box((*top, ), (1.9, 1.9, 1.2), CLOTH, base=1.8); s.rod((top[0], top[1], 18), (top[0], top[1], top[2]), .6, CLOTH, base=1.6)
    s.box((top[0], top[1], 15.4), (3.6, 3.1, 2.7), STON, base=.9, mat=m_stone(9, 9)); s.box((top[0], top[1], 15.4), (.6, 3.4, 3), CLOTH, base=1.6)


def m_dug(fa, p, h): n = hsh(fl(p[:, 0] / 2 + 60), fl(p[:, 1] / 2 + 60)); return np.where(n > .8, -.8, np.where(n < .24, .9, 0))


def dug(s):
    pegs(s); r = random.Random(3)
    s.box((0, 0, .25), (17.4, 17.6, .5), DIRT, base=1.6, mat=m_dug, g=1103); [s.box((r.uniform(-15, 15), a * 17.6, .2), (r.uniform(2, 4), 1.4, .45), DIRT, base=1.6, mat=m_dug, g=1103) for a in (-1, 1) for _ in range(4)]
    # the first course, not yet closed on the near right
    for a, b, u in ((-1, 0, 5), (0, -1, 6), (1, 0, 2), (0, 1, 3)):
        for k in range(u):
            t = -14 + 5.6 * k + r.uniform(-.3, .3); x, y = (a * 16, -t) if a > 0 else (a * 16, t) if a else (t, b * 15.4); s.box((x, y, 2.3), (2.6, 2.5, 2.2 + r.uniform(-.2, .5)), STON, base=1.1 + r.random() * .5, mat=m_stone(7, 9), R=Rz(r.uniform(-5, 5)))
    heap(s, -5, 1, 7, 8, 4.4); [s.rod((-1 + r_ * 1.2, -8 + i * 4.8 + r_ * 2.4, 2.8 + r_ * 4.2), (14, -8 + i * 4.8 + r_ * 2.4, 2.8 + r_ * 4.2), 2.3, WOOD, base=.9, g=3400 + r_ * 5 + i, mat=m_rings) for r_ in range(2) for i in range(3 - r_)]
    s.beam((9, 12, 0), (11, 11, 15), 1.5, PALE, base=1); s.box((9, 12, 2.4), (2.2, .6, 2.6), BLUE, base=2.4, R=Rz(20)); s.beam((9.4, 10.6, 15), (12.6, 11.4, 15), 1.3, PALE, base=.8)
    shears(s)


def foot(s):
    s.box((0, 0, FOOT / 2), (W + 4, D + 4.4, FOOT / 2), STON, base=1.5, mat=m_stone(9, 4), g=1900); s.box((0, D + 7, 1), (7, 3.2, 1), STON, base=1.1, mat=m_stone(9, 9), g=1901)


def stone(s, top=STONE, ragged=False):
    s.box((0, 0, (FOOT + top) / 2), (W, D, (top - FOOT) / 2), STON, base=1.35, mat=m_stone(8, 5), g=1902)
    for a in (-1, 1):       # quoins
        for b in (-1, 1):
            for k in range(int((top - FOOT) // 5)): w = 2.6 if k % 2 else 3.6; s.box((a * (W - w + .7), b * (D - 2), FOOT + 2.5 + k * 5), (w, 2.7, 2.2), STON, base=.7, g=1903 + k)
    if ragged:
        r = random.Random(4); s.box((0, 0, top + .06), (W - 3, D - 3, .1), SOOT, base=2, g=1902)
        for k in range(9): u = -W + 2 + k * 2.9; s.box((u, D - 1.6, top + 1.2 + (k * 7 % 4) * .5), (1.3, 1.5, 1.4 + (k * 7 % 4) * .5), STON, base=1 + r.random() * .5, g=1920 + k) if k % 3 else None
        for k in range(5): s.box((W - 1.6, -D + 3 + k * 4, top + 1.6), (1.5, 1.7, 1.8), STON, base=1 + r.random() * .5, g=1930 + k) if k != 2 else None
    else: s.box((0, 0, top + .4), (W + 1.4, D + 1.4, 1.1), WOOD, base=1.1, mat=m_plank(5, 2), g=1904)


def way_in(s): door(s, 0, D, h=14, w=5.2, arch=True)


def frame(s, pal=WOOD, base=1.2):
    w, d = W - .6, D - .6
    for a in (-w, w):
        for b in (-d, d): s.beam((a, b, STONE), (a, b, PLATE), 3, pal, base=base, g=1905)
        for z in (LOFT, PLATE): s.beam((a, -d, z), (a, d, z), 2.6, pal, base=base + .1, g=1905)
        for b in (-1, 1): s.beam((a, b * d, PLATE - 7), (a, b * (d - 6), PLATE - .6), 1.7, pal, base=base + .3, g=1905)
    for b in (-d, d):
        for z in (LOFT, PLATE): s.beam((-w, b, z), (w, b, z), 2.6, pal, base=base + .1, g=1905)
        for a in (-1, 1): s.beam((a * w, b, PLATE - 7), (a * (w - 6), b, PLATE - .6), 1.7, pal, base=base + .3, g=1905)


def loft(s, rail=True):
    """the timbered storey under the bell, the bell's floor and its rail"""
    w, d = W - 1, D - 1; m = (STONE + LOFT) / 2; h = (LOFT - STONE) / 2; s.box((0, 0, m), (w, d, h), PLAS, base=.8, mat=m_plaster, g=1906)
    for b in (-1, 1):
        for a in (-1, 1): s.beam((a * w * .92, b * (d + .3), STONE + 2), (a * w * .52, b * (d + .3), LOFT - 1), 1.7, base=1.5, g=1905); s.beam((b * (w + .3), a * d * .92, STONE + 2), (b * (w + .3), a * d * .5, LOFT - 1), 1.7, base=1.5, g=1905)
    window(s, 0, d, m + .6, r=3.1, arch=True); window(s, w, 0, m + .6, d=-90, r=3.1, arch=True); window(s, -w, 0, m + .6, d=90, r=3.1, arch=True)
    s.box((0, 0, LOFT + .6), (W + .6, D + .6, .8), WOOD, base=1.7, mat=m_plank(3, 0), g=1907)
    if not rail: return
    for b in (-1, 1):
        s.beam((-W, b * (D - .4), LOFT + 5.4), (W, b * (D - .4), LOFT + 5.4), 1.5, base=.9, g=1908); s.beam((b * (W - .4), -D, LOFT + 5.4), (b * (W - .4), D, LOFT + 5.4), 1.5, base=.9, g=1908)
        for k in range(-2, 3): s.beam((k * 4.3, b * (D - .4), LOFT + 1), (k * 4.3, b * (D - .4), LOFT + 5.4), 1, base=1.6, g=1908); s.beam((b * (W - .4), k * 4, LOFT + 1), (b * (W - .4), k * 4, LOFT + 5.4), 1, base=1.6, g=1908)


def roof(s, tip=True):
    """four slopes, each a stack of boards that grow shorter; without `tip` the last rows are still open"""
    ew, ed = W + 3.4, D + 3.4; H = TIP - PLATE; n = 11; r = random.Random(6)
    s.beam((HANGS[0], -D + 1, PLATE - .2), (HANGS[0], D - 1, PLATE - .2), 2.4, base=1.5, g=1909)      # what the bell hangs from
    for k in range(n):
        t = k / n; q = 1 - t ** .86; z = PLATE + 1 + H * t
        if not tip and k > 7: break
        s.box((0, 0, z + H / n / 2), (ew * q + .5, ed * q + .5, H / n / 2 + .35), RED, base=1.5 + (k % 2) * .25, mat=m_tile(5, 9), g=1910)
        s.box((0, 0, z + .25), (ew * q + 1.1, ed * q + 1.1, .55), RED, base=.9 + .6 * (k % 2), mat=lambda fa, p, h: (fl(np.where(fa == 0, p[:, 1], p[:, 0]) + 300) % 5 == 0) * 1.4, g=1911)
    s.box((0, 0, PLATE + .8), (ew + .4, ed + .4, .8), WOOD, base=1.7, g=1912)
    if tip: s.cyl((0, 0, TIP + 1), .8, 3, WOOD, base=1.6); s.ball((0, 0, TIP + 4.6), (1.9, 1.9, 1.9), GOLD, base=.8); s.cone((0, 0, TIP + 8.6), 1.3, 2.8, GOLD, base=.6); return
    for a in (-1, 1):
        for b in (-1, 1): q = 1 - (8 / n) ** .86; s.beam((a * ew * q, b * ed * q, PLATE + 1 + H * 8 / n), (0, 0, TIP - 1), 1.5, PALE, base=1, g=1913)


def scaffold(s, high):
    """poles and boards on the west and the near side"""
    X, Y = W + 6, D + 7.6; levels = (24, 46, 66)[:3 if high else 2]; top = levels[-1] + 12
    for x, y in ((-X, -D), (-X, Y), (0, Y), (X, Y)): s.rod((x, y, 0), (x + .4, y, top), 1.1, PALE, base=1, g=1980)
    for z in levels:
        s.rod((-X - 1.4, Y, z - 1.4), (X + 1.4, Y, z - 1.4), .9, PALE, base=1.4, g=1981); s.rod((-X, -D - 2, z - 1.4), (-X, Y + 2, z - 1.4), .9, PALE, base=1.4, g=1981)
        s.box((-X + 3, (Y - D) / 2, z), (3, (Y + D) / 2, .7), PALE, base=1, mat=m_plank(3, 0), g=1982)
        if z != levels[0]: s.box((0, Y - 3, z), (X, 3, .7), PALE, base=1.2, mat=m_plank(3, 1), g=1983)
    s.rod((0, Y, 26), (X, Y, levels[1] - 3), .9, PALE, base=1.7, g=1984)
    for a in (-1.8, 1.8): s.rod((5 - X + a, Y + 5, 0), (5 - X + a, Y - 1, levels[1] + 6), .8, base=1.1, g=1985)       # the ladder
    for k in range(int(levels[1] // 5)): t = (k * 5 + 4) / (levels[1] + 6); s.rod((3 - X, Y + 5 - 6 * t, k * 5 + 4), (7 - X, Y + 5 - 6 * t, k * 5 + 4), .6, base=1.3, g=1985)


def bell(s, straps=5):
    """round the point it swings from; its straps go so far up"""
    s.free = True
    s.box((0, 0, (straps - 3.4) / 2), (.8, 1.4, (straps + 3.4) / 2), SOOT, base=1.6, g=1914); s.ball((0, 0, -5), (4.4, 4.4, 2.6), GOLD, base=.8, g=1915); s.cyl((0, 0, -7.4), 4.7, 2.2, GOLD, base=1, g=1915, mat=lambda fa, p, h: (np.abs(p[:, 2]) < .5) * 1.2)
    s.cyl((0, 0, -10.6), 5.4, 1.3, GOLD, base=1.3, g=1915); s.cyl((0, 0, -12.4), 6.6, .8, GOLD, base=.6, g=1915); s.ball((0, 0, -13.6), (1.4, 1.4, 1.5), SOOT, base=1.4, g=1916)


def laid_bell(s, x, y):
    with at(s, x, y, 14.4, 0): bell(s, 0)
    s.free = False; s.box((x, y - 3, .8), (7, 1.4, .8), PALE, base=1.2); s.box((x, y + 3, .8), (7, 1.4, .8), PALE, base=1)


def belfry(s, stage=4):
    if stage == 0: return plot(s)
    if stage == 1: return dug(s)
    with at(s, 0, -BACK):
        foot(s)
        if stage == 2:
            stone(s, STONE - 8, True); frame(s, PALE, 1); scaffold(s, False); heap(s, 15, 17, 6, 9, 3)
            for a in (-1, 1): [s.beam((a * (W - .6), b * (D - .6), STONE - 9), (a * (W - .6), b * (D - .6), STONE + 1), 3, PALE, base=1, g=1905) for b in (-1, 1)]
            return
        stone(s); way_in(s); frame(s); loft(s, stage == 4); roof(s, stage == 4)
        if stage == 3: scaffold(s, True); laid_bell(s, 10.4, D + 10); return
        s.box((-11, D + 6.4, 5), (5.4, 1.7, .8), WOOD, base=1); [s.box((-11 + a, D + 6.4, 2.2), (.9, 1.6, 2.2), WOOD, base=2) for a in (-4, 4)]      # a bench beside the door
        s.beam((9, D, 24), (9, D + 5, 24), 1.4, base=1.2); s.box((9, D + 4.4, 19.6), (1.5, 1.5, 2.2), FIRE, base=1.2, glow=True, g=1917); s.box((9, D + 4.4, 22.4), (2.2, 2.2, .7), BLUE, base=2.8, g=1918); s.box((9, D + 4.4, 17), (1.9, 1.9, .6), BLUE, base=3, g=1918)


ALL = dict(belfry=belfry, belfry_bell=bell)
