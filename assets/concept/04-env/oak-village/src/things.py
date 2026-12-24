"""The things of the yards, the square and the pond, and the altar in its three tiers, as solids."""
import random
from ray import *
from kit import *


def stave(fa, p, h): return np.where(fa == 2, np.where(np.hypot(p[:, 0], p[:, 1]) > h[0] - 1.1, 1.3, (fl(p[:, 0] + 50) % 3 == 0) * .9 - .2), np.where(fl((angle(p) + math.pi) * h[0]) % 4 == 0, 1.1, 0))
def cobble(n): return lambda fa, p, h: (hsh(fl(p[:, 0] / n + 50), fl(p[:, 1] / n + 50)) - .5) * 1.2


def crate(s, x=0, y=0, d=0, k=6, z=0, goods=None):
    with at(s, x, y, z, d):
        g = len(s.o) + 900; s.box((0, 0, k), (k - .6, k - .6, k - .4), WOOD, base=1.6 if not goods else 3.6, mat=m_plank(4), g=g)
        for a in (-1, 1):
            for b in (-1, 1): s.box((a * (k - 1), b * (k - 1), k), (1.2, 1.2, k), WOOD, base=.9, g=g)
            for z_ in (1.1, 2 * k - 1): s.box((a * (k - 1), 0, z_), (1.2, k, 1.1), WOOD, base=.9, g=g); s.box((0, a * (k - 1), z_), (k, 1.2, 1.1), WOOD, base=.9, g=g)
        for i in range(9 if goods else 0): s.ball((-3 + i % 3 * 3, -3 + i // 3 * 3, 2 * k), (1.9, 1.9, 1.8), goods, base=1 + (i * 5 % 3) * .3, g=g + 1)


def barrel(s, x=0, y=0, z=0, lying=None):
    g = len(s.o) + 900; R = None if lying is None else Rz(lying) @ Rx(90); q = math.radians(lying or 0)
    c = (lambda zz: (x, y, zz + z)) if lying is None else (lambda zz: (x + math.sin(q) * (zz - 8), y - math.cos(q) * (zz - 8), 6 + z))
    s.cyl(c(8), 5.3, 8, WOOD, mat=stave, base=1.2, R=R, g=g); s.cyl(c(8), 5.9, 5.6, WOOD, mat=stave, base=1.1, R=R, g=g); s.cyl(c(8), 6.3, 3, WOOD, mat=stave, base=1, R=R, g=g)
    for v in (3, 13): s.cyl(c(v), 6.05, .75, BLUE, base=1.9, R=R, g=g)
    for v in (.12, 15.95): s.cyl(c(v), 4.5, .12, PALE, base=1.1, R=R, g=g, mat=lambda fa, p, h: (fl(p[:, 0] + 50) % 3 == 0) * 1.1)      # the lids


def crates(s): crate(s, -8, 0, 12, 7); crate(s, 9, 3, -22, 6, goods=RED); crate(s, -6, -1, -14, 5.4, 14)
def barrels(s): barrel(s, -7, -4); barrel(s, 7, -5); barrel(s, 1, 9, lying=62)
def barrel_one(s): barrel(s)


def wheel(s, x, y, r):
    g = len(s.o) + 900; n = 12; p = lambda t, q=1: (x + r * q * math.cos(t), y, r + 1 + r * q * math.sin(t))
    for k in range(n):
        s.beam(p(2 * math.pi * k / n), p(2 * math.pi * (k + 1) / n), 2.2, base=1, g=g)
        if k % 2 == 0: s.beam((x, y, r + 1), p(2 * math.pi * k / n), 1.4, base=1.5, g=g)
    s.ball((x, y, r + 1), (2.2, 2.2, 2.2), WOOD, base=.8, g=g)


def cart(s, load="hay"):
    s.box((0, 0, 10), (15, 8.5, 1.2), WOOD, base=1.5, mat=m_plank(4, 1))
    for a in (-1, 1):
        for z in (12.6, 16): s.box((0, a * 8.5, z), (15, .9, 1.5), WOOD, base=1.2); s.box((a * 15, 0, z), (.9, 8.5, 1.5), WOOD, base=1.2)
        for x in (-14, 0, 14): s.beam((x, a * 8.9, 10), (x, a * 9.6, 18.6), 1.6, base=1)
        s.beam((15, a * 5, 10), (31, a * 4, 5), 2, base=1.2); wheel(s, -3, a * 11.4, 8)
    s.beam((-13, 0, 10), (-14, 0, 0), 2, base=1.8)
    s.block((0, 0, 4), (15, 9, 4))
    if load == "hay": s.ball((0, 0, 15), (14, 8, 8), HAY, mat=m_straw, base=1.2); s.ball((-5, 1, 18), (7, 6, 6), HAY, mat=m_straw, base=1)
    else: [barrel(s, x, 0, 11.4) for x in (-8, 6)]


def bench(s):
    for a in (-11, 11): s.box((a, 0, 3), (1.4, 4, 3), WOOD, base=1.8); s.beam((a, -4, 6), (a, -6, 16), 2, base=1.4)
    for k in (-3, 0, 3): s.box((0, k, 6.6), (14, 1.35, .9), WOOD, base=.8)
    for z in (10.5, 14.5): s.box((0, -5.2 - (z - 10) * .18, z), (14, .7, 1.6), WOOD, base=1)


def stall(s, pal=0):
    """a counter with goods in front, the striped cloth high over it"""
    c = (RED, BLUE)[pal]; ang = math.degrees(math.atan2(7, 21))
    for a in (-18, 18): s.beam((a, 6, 0), (a, 6, 32), 2.4, base=1.2); s.beam((a, -10, 0), (a, -10, 37), 2.4, base=1.5)
    s.box((0, 11, 5.4), (18.4, 4, 5.4), WOOD, base=1.4, mat=m_plank(5, 0)); s.box((0, 11, 11.6), (20, 6, .9), PALE, base=1, mat=m_plank(4, 1)); s.box((0, -8, 7), (17, 2.4, .9), WOOD, base=1.4); [s.beam((a, -8, 0), (a, -8, 7), 1.6, base=2) for a in (-15, 15)]
    for i, (p, b) in enumerate(((RED, 1.2), (HAY, 1), (LEAF, .8), (PLUM, 1.2)) if pal == 0 else ((CLOTH, 1.6), (HAY, 1.8), (RED, 1.4), (LEAF, .9))):
        x = -14 + i * 9.3
        if pal and i == 0: [s.cyl((x - 2.4 + q % 2 * 4.8, 8.6 + q // 2 * 4.4, 14.4), 1.9, 2, (STON, PLUM)[q % 3 == 0], base=1.1, g=720 + q) for q in range(4)]        # jugs
        elif pal and i == 1: [s.ball((x, 8.4 + q * 3.2, 13.8), (3.8, 1.7, 1.8), p, base=1.6 + (q == 1) * .4, g=720 + i) for q in range(3)]      # loaves
        else: s.box((x, 11, 13.4), (4.1, 4.7, 1.3), WOOD, base=1.5, g=710 + i); [s.ball((x - 2.6 + (q % 3) * 2.6, 8.4 + (q // 3) * 2.7, 15.2), (1.8, 1.8, 1.7), p, base=b + (q * 5 % 3) * .25, g=720 + i) for q in range(9)]
    for i in range(8):
        p = c if i % 2 == 0 else CLOTH; x = -19.25 + i * 5.5; s.box((x, -2.4, 35.6), (2.8, 12.4, .7), p, base=1.6 if p is c else .9, R=Rx(-ang), g=777)
        s.box((x, 9.2, 30.2), (2.8, .5, 1.8), p, base=2 if p is c else 1.6, g=778); s.add("cyl", (x, 9.2, 28.4), (2.6, 2.6, .5), p, base=2 if p is c else 1.6, R=Rx(90), g=778)


LINE = ((-16, 9, 13, CLOTH), (-4, 7, 10, BLUE), (8, 8, 14, PLUM), (18, 5, 9, CLOTH))


def laundry(s, ph=0, half=0):
    """a line with washing; it comes in two halves, each its own piece with its own sort line"""
    mid = -12 if half == 0 else 12; s.T = -(s.R @ np.array([mid, 0, 0.])); ph *= 2 * math.pi; a = -24 if half == 0 else 24
    s.beam((a, 0, 0), (a, 0, 27), 2.4, base=1.1); s.beam((a, -4, 25), (a, 4, 25), 1.6, base=1.1); s.beam((a, 0, 18), (a, 3, 24), 1.2, base=1.6); z = lambda q: 25 - 2.6 * (1 - (q / 24) ** 2)
    for x in range(-24 if half == 0 else 0, 0 if half == 0 else 24, 3): s.beam((x, 0, z(x)), (x + 3, 0, z(x + 3)), .8, pal=CLOTH, base=2.2, g=700)
    for x, w, h, p in LINE[half * 2:half * 2 + 2]:
        for k in range(w):
            X = x - w / 2 + k; sw = math.sin(ph + X * .35)
            for j in range(4): s.box((X + .5, sw * (j + .4) * .8 + .5, z(X) - h * (j + .5) / 4), (.62, .5, h / 8 + .2), p, base=1.1 + (.7 if k % 3 == 2 else 0) - sw * .5, g=600 + x)
        for k in (-1, 1): s.box((x + k * w * .36, .9, z(x) + .4), (.6, .8, 1.2), PALE, base=.4, g=701)


def fence(s, n=1, broken=0):
    """n spans of a rail fence; n < 0: without the last post (the next piece has it)"""
    end = n > 0; n = abs(n); L = 16 * n
    for k in range(n + end): x = 16 * k - L / 2; s.beam((x, 0, 0), (x + (1 if k % 2 else 0), 0, 13 + k % 2), 3, base=1.1); s.box((x + (k % 2), 0, 13.6 + k % 2), (1.9, 1.9, .7), WOOD, base=.6)
    for k in range(n):
        for z in (4.5, 9.5):
            x = 16 * k - L / 2
            if broken and k == n - 1 and z > 9: s.beam((x, 1.4, z), (x + 13, 1.4, 1), 2, base=1); continue
            s.beam((x, 1.4, z + (k % 2) * .8), (x + 16, 1.4, z - (k % 2) * .6), 2, base=1, mat=lambda fa, p, h: (hsh(fl(p[:, 2] / 3 + 50)) > .75) * .8)


def well(s):
    dark = lambda fa, p, h: np.where(p[:, 1] > 2.5, 0, -1.) + np.where((fl(p[:, 1]) == 5) & (fl(p[:, 0] + 40) % 9 < 4), -1.6, 0)
    s.cyl((0, 0, 5), 13, 5, STON, base=1.3, mat=m_ring()); s.cyl((0, 0, 9.8), 13.4, 1, STON, base=.7, mat=m_ring()); s.cyl((0, 0, 10.9), 9.6, .1, BLUE, base=4, mat=dark)
    for a in (-12.5, 12.5): s.beam((a, 0, 4), (a, 0, 33), 2.8, base=1); s.box((a, 0, 24), (1.8, 2.4, .8), WOOD, base=.8)
    s.rod((-14, 0, 23), (15, 0, 23), 1.4, base=1); s.beam((15, 0, 23), (15, 3, 19), 1.4, base=1); s.cyl((0, 0, 23), 2.6, 3.4, CLOTH, base=2, R=Ry(90), mat=lambda fa, p, h: (fl(p[:, 2] + 40) % 2 == 0) * .9); s.beam((0, 1, 22), (0, 1, 15), .9, pal=CLOTH, base=1.8)
    s.cyl((0, 1, 13.4), 3, 2.6, WOOD, base=1.2, mat=stave); s.cyl((0, 1, 16.02), 2.1, .06, BLUE, base=3)
    ang = 32
    for b in (-1, 1): s.box((0, b * 4.6, 35), (17, 5.8, .9), RED, base=1.5, mat=m_tile(6, 4) if b > 0 else back(m_tile(6, 4)), R=Rx(-b * ang), g=1700 + b)
    s.beam((-17.6, 0, 38.4), (17.6, 0, 38.4), 2, pal=RED, base=.8)


def notice(s):
    for a in (-13, 13): s.beam((a, 0, 0), (a, 0, 26), 2.6, base=1.1); s.box((a, 0, 1), (2.2, 2.2, 1), STON, base=1.4)
    s.box((0, .4, 15.5), (12.4, .8, 7.6), WOOD, base=1.5, mat=m_plank(4, 2)); [s.box((0, 1, z), (13, .8, .8), WOOD, base=.8) for z in (7.6, 23.2)]
    line = lambda fa, p, h: ((fl(p[:, 2] + 40) % 2 == 0) & (np.abs(p[:, 0]) < h[0] - 1)) * 1.6
    for x, z, w, h, p in ((-7.4, 16.5, 3, 4, CLOTH), (0, 17.4, 2.8, 3.4, CLOTH), (1, 11, 3.4, 1.9, PLAS), (7.6, 15.2, 3, 4.6, CLOTH), (-6.6, 10.2, 2.6, 1.5, HAY)): s.box((x, 1.5, z), (w, .25, h), p, base=.8, mat=line, g=1600 + int(x * 3)); s.box((x, 1.9, z + h - .7), (.6, .3, .6), RED, base=2, g=1600 + int(x * 3))
    for b in (-1, 1): s.box((0, b * 2.6, 27.8), (16, 3.6, .8), PLUM, base=1.6, mat=m_tile(6, 4) if b > 0 else back(m_tile(6, 4)), R=Rx(-b * 30), g=1620 + b)
    s.beam((-16.4, 0, 29.8), (16.4, 0, 29.8), 1.8, pal=PLUM, base=.8)


def sign(s):
    s.beam((0, 0, 0), (0, 0, 29), 2.6, base=1.1); s.box((0, 0, 29.6), (1.9, 1.9, .8), WOOD, base=.6)
    text = lambda fa, p, h: ((np.abs(p[:, 2]) < .6) & (np.abs(p[:, 0]) < h[0] - 2.5) & (hsh(fl(p[:, 0] + 60)) > .25)) * 1.9
    for d, x, z in ((18, 5, 23.4), (-24, -5, 16.8)):
        with at(s, 0, 0, 0, d): s.box((x, 1.7, z), (9, .8, 2.7), WOOD, base=.7, mat=text, g=1500 + z); s.box((x + 9 * (1 if x > 0 else -1), 1.7, z), (1.9, .8, 1.9), WOOD, base=.7, R=Ry(45), g=1500 + z)
    for x, y in ((-3, 2), (3, 1), (0, 4)): s.ball((x, y, .8), (2.6, 2, 1.7), STON, base=1.3)


def lamp(s):
    s.box((0, 0, 2), (3.6, 3.6, 2), STON, base=1.1); s.box((0, 0, 5), (2.5, 2.5, 1.2), STON, base=.9); s.beam((0, 0, 5), (0, 0, 38), 2.6, base=1.1); s.beam((-1, 0, 36), (9, 0, 36), 2, base=1); s.beam((0, 0, 29), (6, 0, 35), 1.4, base=1.6); s.box((0, 0, 38.6), (1.8, 1.8, .8), WOOD, base=.6)
    s.box((8, 0, 33.8), (.5, .5, 1.6), BLUE, base=3.4); s.cone((8, 0, 32.2), 3.8, 1.3, BLUE, base=2.4); s.box((8, 0, 30.8), (3, 3, .6), BLUE, base=2.4); s.box((8, 0, 27), (2.3, 2.3, 3.3), FIRE, base=1.5, glow=True, mat=lambda fa, p, h: np.where(np.abs(p[:, 2]) < 1.4, -1.1, .5)); s.box((8, 0, 23.2), (3, 3, .7), BLUE, base=2.2)
    for a in (-2.5, 2.5):
        for b in (-2.5, 2.5): s.beam((8 + a, b, 23.4), (8 + a, b, 30.6), 1, BLUE, base=3)


LAMP_AT = (8, 0, 27)


def bales(s):
    for x, y, z, d in ((-8, 0, 0, 8), (9, 2, 0, -14), (0, -1, 11, 24)):
        with at(s, x, y, z, d): s.box((0, 0, 5.5), (8, 5.4, 5.4), HAY, base=1.2, mat=m_straw); [s.box((a, 0, 5.6), (.65, 5.8, 5.8), WOOD, base=1.3) for a in (-4, 4)]


def logpile(s):
    for r_ in range(3):
        for i in range(4 - r_): s.rod((-9 + i * 6 + r_ * 3, -9, 3 + r_ * 5.1), (-9 + i * 6 + r_ * 3, 9, 3 + r_ * 5.1), 2.9, WOOD, base=.9, g=3400 + r_ * 5 + i, mat=m_rings)
    for a in (-13, 13): s.beam((a, 7, 0), (a, 7, 9), 1.8, base=1.4)


def chop(s): s.cyl((0, 0, 4.5), 6.4, 4.5, WOOD, base=1.2, mat=m_rings); s.beam((1, 0, 9), (9, -3, 20), 1.8, base=.6); s.box((1.6, 0, 10.4), (1.2, 1.4, 3.2), BLUE, base=1); s.rod((-12, 5, 2), (-4, 9, 2), 2.1, base=.9, mat=m_rings); s.rod((10, 7, 1.7), (15, 2, 1.7), 1.7, base=.9, mat=m_rings); s.rod((-10, -3, 1.7), (-12, 3, 1.7), 1.7, base=1, mat=m_rings)
def anvil(s): s.cyl((0, 0, 3.6), 5.6, 3.6, WOOD, base=1.3, mat=m_rings); s.box((0, 0, 8.6), (3, 2.2, 1.6), BLUE, base=2.6); s.box((0, 0, 11.4), (6.4, 3, 1.7), BLUE, base=1.7); s.cone((8.8, 0, 11.6), 2.4, 3.6, BLUE, base=1.7, R=Ry(90)); s.beam((-4, 1, 13.8), (4, -2, 13.8), 1.4, base=.8); s.box((4, -2, 14.6), (1.4, 2.4, 1.4), BLUE, base=2.2)


def ripple(fa, p, h): return np.where(fl(p[:, 0] * .7 + p[:, 1] * 2 + 60) % 9 < 2, -1.3, 0)
def trough(s): s.box((0, 0, 5.4), (14, 5, 2.6), WOOD, base=1.4, mat=m_plank(4, 2)); s.box((0, 0, 8.02), (12.6, 3.6, .12), BLUE, base=2.2, mat=ripple); [s.box((a, 0, 1.8), (1.3, 5, 1.8), WOOD, base=1.8) for a in (-10, 10)]; [s.box((0, b, 8), (14, .8, .8), WOOD, base=.8) for b in (-4.4, 4.4)]; [s.box((a, 0, 8), (.8, 4.4, .8), WOOD, base=.8) for a in (-13.4, 13.4)]


def table(s):
    """a trestle table with two benches, a jug, mugs and a loaf"""
    s.box((0, 0, 10.4), (14, 6.4, .9), PALE, base=1.2, mat=m_plank(4, 1), g=1400); [s.box((a, 0, 5), (1.2, 4.6, 5), WOOD, base=1.7) for a in (-9.5, 9.5)]
    for b in (-11.5, 11.5): s.box((0, b, 5.6), (13, 2.1, .8), PALE, base=1.6, mat=m_plank(4, 1), g=1401); [s.box((a, b, 2.6), (1, 1.7, 2.6), WOOD, base=1.8) for a in (-9.5, 9.5)]
    for x, y in ((-8, 2), (3, -2.4), (8.6, 2.6)): s.cyl((x, y, 12.9), 1.6, 1.7, HAY, base=1.7, g=1410 + x); s.cyl((x, y, 14.7), 1.7, .3, CLOTH, base=.4, g=1410 + x)
    s.cyl((-2.6, -1, 13.6), 2.2, 2.4, STON, base=1.3); s.cyl((-2.6, -1, 16.6), 1.3, .8, STON, base=.8); s.ball((3, 2.6, 12.4), (3.2, 1.8, 1.5), HAY, base=1.6)


def hive(s):
    s.box((0, 0, 4), (6.4, 5.4, .8), WOOD, base=1); [s.beam((a, b, 0), (a, b, 4), 1.3) for a in (-4, 4) for b in (-3, 3)]
    for k, r_ in enumerate((5.6, 6, 5.6, 4.6, 3)): s.ball((0, 0, 6 + k * 2.3), (r_, r_, 1.9), HAY, base=1, g=3500 + k)
    s.ball((0, 5.5, 6.8), (1.7, 1, 1.6), SOOT, base=2.4)


def grave(s, h=9):
    """a stone with a round head, lines cut in it, a tended bed before it"""
    s.box((0, 0, h / 2), (4.2, 1.6, h / 2), STON, base=1.3, mat=lambda fa, p, h_: (hsh(fl(p[:, 0] / 2 + 60), fl(p[:, 2] / 2 + 60)) > .84) * .8, g=1300); s.add("cyl", (0, 0, h), (4.2, 4.2, 1.6), STON, base=1.2, R=Rx(90), g=1300)
    [s.box((0, 1.7, h * v), (2.2 - (i == 1) * .6, .25, .45), STON, base=3.2, g=1300) for i, v in enumerate((.95, .7, .45))]; s.box((0, 5.6, .7), (4.6, 4, .8), GRASS, base=3, mat=cobble(1.5))
    [s.ball((-2.4 + i * 2.4, 4.4 + i % 2 * 2, 2), (1.2, 1.2, 1.2), (PLUM, CLOTH, PLUM)[i], base=.6) for i in range(3)]


def sacks(s):
    for x, y, p in ((-6, 0, CLOTH), (6, -2, CLOTH), (0, 6, HAY)): s.ball((x, y, 5), (5.6, 5, 5.6), p, base=1.8, mat=lambda fa, q, h: (fl(angle(q) * 3) % 2 == 0) * .5); s.cyl((x, y, 10.4), 1.9, 1.3, p, base=2.2); s.ball((x, y, 12), (2.6, 2.4, 1), p, base=1.2)


def pumpkins(s):
    for x, y, r_ in ((-8, 0, 5.4), (3, 3, 6), (11, -3, 4.2), (-1, -7, 4)): s.ball((x, y, r_ * .75), (r_, r_, r_ * .78), RED, base=.9, mat=lambda fa, q, h: (fl(angle(q) * 2.4) % 2 == 0) * .9); s.beam((x, y, r_ * 1.4), (x + 1, y, r_ * 1.4 + 2.4), 1.3, LEAF, base=2)


def barrow(s):
    s.block((0, 0, 4), (13, 6, 4))
    s.box((0, 0, 8), (9, 5.4, .9), WOOD, base=1.2, mat=m_plank(3, 1)); [s.box((0, b * 5.4, 10.4), (9, .8, 2.8), WOOD, base=1.1) for b in (-1, 1)]; [s.box((a * 9, 0, 10.4), (.8, 5.4, 2.8), WOOD, base=1.1) for a in (-1, 1)]
    s.ball((0, 0, 11), (8, 4.6, 3.6), BARK, base=1.6, mat=m_straw); [s.beam((-9, b * 4, 8), (-21, b * 4.6, 9.6), 1.6, base=.9) for b in (-1, 1)]; [s.beam((-6, b * 4, 7), (-8, b * 4, 0), 1.4) for b in (-1, 1)]; wheel(s, 12, 0, 4)


def basket(s, p=RED): s.cyl((0, 0, 3.4), 5, 3.4, HAY, base=2, mat=lambda fa, q, h: ((fl(q[:, 2] + 40) + fl(angle(q) * 5)) % 2 == 0) * .9); s.cyl((0, 0, 6.4), 5.4, .7, HAY, base=1.2); [s.ball((x, y, 7.2), (2.3, 2.3, 2.1), p, base=1) for x, y in ((-2.4, -1.5), (2.2, -1.8), (0, 1.8), (-3, 1.6), (3, 1.4))]


def scare(s):
    s.beam((0, 0, 0), (0, 0, 22), 1.7); s.beam((-10, 0, 16), (10, 0, 17), 1.7); s.box((0, 0, 14), (3.6, 2.2, 4.6), RED, base=1.8, mat=m_plank(4, 0)); [s.box((a * 6, 0, 16.4), (3, 1.7, 1.6), RED, base=1.6) for a in (-1, 1)]; [s.ball((a * 10, 0, 16.4), (2, 1.6, 1.8), HAY, base=1) for a in (-1, 1)]
    s.ball((0, 0, 22), (3, 3, 3.2), CLOTH, base=1.6); [s.box((a, 3, 22), (.6, .5, .6), SOOT, base=3) for a in (-1.3, 1.3)]; s.cyl((0, 0, 24.4), 5.4, .7, HAY, base=1); s.cone((0, 0, 27), 3.2, 2.4, HAY, base=1); s.ball((0, 0, 9), (2.6, 2, 1.6), HAY, base=1)


def hen(s, ph=0, c=0):
    """phases: stands, looks, pecks, pecks"""
    p = (CLOTH, RED)[c]; peck = ph >= .5; hz, hx = (3.6, 6) if peck else (8.8, 3.8); s.ball((0, 0, 4.6), (4, 2.7, 2.9), p, base=.8 + c); s.ball((-3.6, 0, 6.8), (1.8, 1.2, 2.4), p, base=1.2 + c); s.ball((-.6, 2.3, 4.8), (2.4, .9, 1.7), p, base=1.4 + c)
    s.ball(((3.8 + hx) / 2 - .4, 0, (5.4 + hz) / 2), (1.5, 1.3, 1.9), p, base=.9 + c); dy = .7 if ph == .25 else 0; s.ball((hx, dy, hz), (1.7, 1.5, 1.8), p, base=.7 + c); s.ball((hx, dy, hz + 1.9), (1, .7, 1), RED, base=2 if c == 0 else 3); s.box((hx + 2, dy * 1.6, hz - .2), (.9, .6, .6), GOLD, base=1); [s.beam((0, b, 0), (0, b, 2.4), .9, GOLD, base=2) for b in (-1.2, 1.2)]


def cat(s, ph=0):
    """sits; the tail's tip goes from side to side"""
    t = math.sin(ph * 2 * math.pi); s.ball((0, 0, 3.6), (3.4, 2.8, 3.6), STON, base=2.6, g=1200); s.ball((0, 1.6, 6), (2.2, 1.9, 3), STON, base=2.2, g=1200); s.ball((0, 2.2, 9.6), (2.6, 2.3, 2.3), STON, base=2, g=1201)
    [s.cone((a * 1.6, 2.2, 12), .95, 1.2, STON, base=2.2, g=1201) for a in (-1, 1)]; [s.box((a * 1.1, 4.4, 9.8), (.5, .3, .5), GOLD, base=.5, g=1201) for a in (-1, 1)]; s.ball((0, 3.6, 5.4), (1.2, .7, 1.8), CLOTH, base=1, g=1200); [s.ball((a * 1.3, 3.4, .8), (1, 1.4, .8), CLOTH, base=1.2, g=1200) for a in (-1, 1)]
    s.rod((2.6, -1, 1.2), (6.4, .6, 1.2), 1.1, STON, base=2.6, g=1200); s.rod((6.4, .6, 1.2), (7.4 + t * .6, 1.4 + t, 3.4 + abs(t)), 1.1, STON, base=2.2, g=1200)


def jetty(s, L=38):
    """planks on posts, from its foot out over the water"""
    for k in range(L // 4): j = ((k * 37) % 5 - 2) * .35; s.box((j, k * 4 + 2, 1.6), (9 + abs(j), 1.8, .8), WOOD, base=.8 + (k * 7 % 3) * .35)
    for y in (3, L // 2, L - 3): [s.cyl((a, y, 3), 1.7, 5, WOOD, base=1.3, mat=m_rings) for a in (-9.4, 9.4)]
    s.rod((9.4, L - 3, 5), (9.4, L // 2, 4), .7, CLOTH, base=2)


def boat(s, ph=0):
    w = math.sin(ph * 2 * math.pi) * .8
    for k in range(17):
        x = -15 + k * 1.9; wd = 6.8 * math.sqrt(max(.03, 1 - (x / 17.4) ** 2)); s.box((x, 0, 1.6 + w), (1.05, max(.4, wd - .6), .8), WOOD, base=2.2, g=3601)
        for b in (-1, 1): s.box((x, b * wd, 3.4 + w + x * x * .009), (1.1, .8, 2.4), WOOD, base=1.1, g=3600); s.box((x, b * (wd + .3), 6 + w + x * x * .009), (1.1, 1, .5), PALE, base=1, g=3602)
    [s.box((x, 0, 4.4 + w), (1.4, 5.6, .6), PALE, base=1.2) for x in (-6, 5)]; s.beam((-10, 4, 6.4 + w), (12, -7.4, 8 + w), 1.4, PALE, base=1); s.box((14, -8.4, 8.4 + w), (2.6, 1.5, .5), PALE, base=1, R=Rz(-27))


def stakes(s, W=20, DD=14):
    """a plot waiting: pegs, string, a heap of stones, boards"""
    c = [(-W, -DD), (W, -DD), (W, DD), (-W, DD)]
    for i, (x, y) in enumerate(c):
        s.beam((x, y, 0), (x + .6, y, 10), 2.2, base=.9); s.box((x + .6, y, 9), (1.5, 1.5, .7), RED, base=1.6); q = c[(i + 1) % 4]; m = ((x + q[0]) / 2, (y + q[1]) / 2, 6.4); s.beam((x, y, 7.6), m, .85, CLOTH, base=1.4, g=1100); s.beam(m, (*q, 7.6), .85, CLOTH, base=1.4, g=1100)
    r = random.Random(5)
    for k in range(9): a = r.random() * 6.28; q = r.random() * 7; s.box((-W * .4 + math.cos(a) * q, math.sin(a) * q * .7, 1.8 + (k > 5) * 3), (2.8, 2.2, 1.8), STON, base=1.1, R=Rz(r.random() * 90))
    for k in range(4): s.box((W * .42 + k * .4, -1 + k * 1.2, 1 + k * 1.7), (9, 3.4, .8), PALE, base=1, R=Rz(8 - k * 6), mat=m_plank(3, 1))


def pots(s):
    for x, y, r_, h, p in ((-6, 0, 3.6, 3.4, LEAF), (2, 2, 3, 2.8, HAY), (8, -1, 3.8, 3.8, PLUM)): s.cyl((x, y, h), r_, h, RED, base=2); s.cyl((x, y, 2 * h), r_ + .6, .8, RED, base=1.4); s.ball((x, y, 2 * h + 2), (r_, r_, 2.6), LEAF, base=1.6, mat=cobble(1)); [s.ball((x + a, y + 1, 2 * h + 4), (1.2, 1.2, 1.2), p, base=.7) for a in (-1.6, 1.4)]


def rack(s):
    """the smith's finished things: a rail with tools hung on it"""
    for a in (-13, 13): s.beam((a, -4, 0), (a, 0, 18), 2, base=1.2); s.beam((a, 4, 0), (a, 0, 18), 2, base=1)
    s.beam((-15, 0, 17.4), (15, 0, 17.4), 2, base=.8)
    for x, k in ((-9, 0), (-3, 1), (3.4, 2), (9.4, 0)):
        s.beam((x, 1.6, 17), (x, 2, 4.6), 1.3, PALE, base=1, g=1050 + x)
        if k == 0: s.box((x, 2, 5), (2.6, .7, 2.2), BLUE, base=1.4, g=1060 + x)
        elif k == 1: s.beam((x - 3.4, 2, 6), (x + 3.4, 2, 4.4), 1.6, BLUE, base=1.4, g=1060 + x)
        else: s.box((x + 1.6, 2, 6), (2, .6, 1.8), BLUE, base=1.2, g=1060 + x)


def grind(s): [s.beam((a, b, 0), (a * .7, 0, 10), 1.8, base=1.2) for a in (-6, 6) for b in (-5, 5)]; s.add("cyl", (0, 0, 10.4), (6, 6, 1.7), STON, base=1.1, R=Ry(90) @ Rz(0), mat=m_ring(9, 9)); s.rod((-6.4, 0, 10.4), (7.4, 0, 10.4), 1, BLUE, base=2); s.beam((7.4, 0, 10.4), (7.4, 3, 7.4), 1.3, base=1); s.box((0, 6.6, 3.2), (4.4, 2.6, 2.4), WOOD, base=1.5)


def coal(s):
    r = random.Random(2); s.box((0, 0, 2.6), (8.4, 6.4, 2.6), WOOD, base=1.6, mat=m_plank(3, 2)); s.box((0, 0, 5), (7.4, 5.4, .4), SOOT, base=3)
    for _ in range(16): x, y = r.uniform(-6, 6), r.uniform(-4, 4); s.ball((x, y, 5.6 + r.random() * 2.2 * (1 - abs(x) / 8)), (1.9, 1.8, 1.5), SOOT, base=1.6)


def hay(s): s.ball((0, 0, 7), (11, 9.6, 10), HAY, base=1.1, mat=m_straw, g=1000); s.cone((0, 0, 14), 9, 6.4, HAY, base=1.1, mat=m_straw, g=1000); s.beam((0, 0, 12), (0, 0, 23), 1.6, base=1); [s.ball((math.cos(t) * 11, math.sin(t) * 9.6, .8), (3.4, 2.8, 1.5), HAY, base=1.4, mat=m_straw, g=1000) for t in (.4, 1.5, 2.6, 4)]


# ---- the altar: 48 px wide on its 3 x 3 cells, foot point = the middle of their bottom edge
ALTAR_D = 27.          # half depth of its lowest step
LAMPS = [(x, -ALTAR_D + y, 23.4) for y in (-16.5, -2, 12.5) for x in (-12.5, 0, 12.5)]
CANDLES = {1: [(a * 20.6, -ALTAR_D + y, 35.6) for y in (-17, 17) for a in (-1, 1)], 2: [(a * 20.6, -ALTAR_D + y, 38.6) for y in (-17, 17) for a in (-1, 1)]}


def altar(s, tier=0):
    line = lambda n: lambda fa, p, h: np.where(fa == 2, m_stone(12, 9)(fa, p, h) * .55, m_stone(9, 6)(fa, p, h) * .8)
    with at(s, 0, -ALTAR_D):
        s.box((0, 0, 1.7), (24, ALTAR_D, 1.7), MARBLE, base=1.5, mat=line(1), g=3200); s.box((0, 0, 5), (22, ALTAR_D - 2.4, 1.7), MARBLE, base=1.2, mat=line(1), g=3201)
        s.box((0, -.6, 12.6), (18.6, ALTAR_D - 6, 6), MARBLE, base=1.9, mat=line(1), g=3202); s.box((0, -.4, 20), (20.4, ALTAR_D - 4.4, 1.7), MARBLE, base=.9, mat=line(1), g=3203)
        s.box((0, -.4, 21.75), (18.8, ALTAR_D - 6, .12), GOLD, base=1.6, g=3203); s.box((0, -.4, 21.9), (17.8, ALTAR_D - 7, .12), MARBLE, base=1.1, mat=line(1), g=3203)      # the gold line round its top
        f = ALTAR_D - 4.7; s.box((0, f - 1.8, 12.4), (15, .5, 4), SOOT, base=1.2, g=3202)
        for x in (-16.8, 16.8): s.box((x, f - 1.4, 12.6), (1.9, .9, 6), MARBLE, base=1.1, g=3204)
        for x, y, z in LAMPS: s.cyl((x, y + ALTAR_D, 22.6), 2.7, .7, RED, base=2.4, g=3250); s.cyl((x, y + ALTAR_D, 23.5), 3.4, .5, RED, base=1.5, g=3250); s.cyl((x, y + ALTAR_D, 24.02), 2.3, .06, SOOT, base=2.2, g=3250)
        if tier:
            cloth = lambda fa, p, h: np.where(np.abs(p[:, 0]) > h[0] - 1.4, 1.6, np.where(p[:, 2] < -h[2] + 1.4, np.where(fl(p[:, 0] + 50) % 2 == 0, 1.8, 3), np.where(fl(p[:, 0] + 50) % 6 == 0, .9, 0)))
            w = 11 if tier == 1 else 13; s.box((0, f + .2, 14.6), (w, .6, 6.2), CLOTH, base=1, mat=cloth, g=3210); s.box((0, f - .6, 21.95), (w, 1.6, .2), CLOTH, base=1, g=3210); [s.box((a * (w - .5), f + .7, 14.6), (.55, .3, 6), GOLD, base=1, g=3210) for a in (-1, 1)]
            top, met = (31, GOLD) if tier == 1 else (34, BLUE)
            for x, y, z in CANDLES[tier]:
                y += ALTAR_D; s.cyl((x, y, 7.4), 2.7, .8, met, base=1.6, g=3220); s.cyl((x, y, 15), 1.1, 8, GOLD, base=1.2, g=3220); s.ball((x, y, 14.5), (1.9, 1.9, 1.4), met, base=1.2, g=3220); s.cyl((x, y, 23.4), 2.7, .7, met, base=1.1, g=3220)
                s.cyl((x, y, (24 + z) / 2), 1.6, (z - 24) / 2, CLOTH, base=.7, g=3221); s.cyl((x, y, z + .1), .5, .5, SOOT, base=3, g=3221)
        if tier == 2:
            for a in (-1, 1):
                for b in (-1, 1): s.box((a * 22.6, b * (ALTAR_D - 1.6), 1.9), (1.9, 2, 2.1), GOLD, base=1.4, g=3230)
            s.box((0, ALTAR_D + .1, 1.8), (15, .3, 1), BLUE, base=1.4, mat=lambda fa, p, h: (fl(p[:, 0] + 48) % 6 == 0) * 1.6, g=3231)
            n, R_ = 28, 17.5; p = lambda t: (R_ * math.cos(t), -ALTAR_D + 7, 39 + R_ * math.sin(t))
            for k in range(n): m = (k + 2) % 7 in (0, 1); s.beam(p(2 * math.pi * k / n), p(2 * math.pi * (k + 1) / n), 3.2 if m else 2.5, BLUE if m else GOLD, base=.9, g=3240)      # the saint's ring, stood behind the lamps
            e = lambda t: (4 * math.cos(t), f + 1.1, 14.6 + 4 * math.sin(t)); [s.beam(e(2 * math.pi * k / 12), e(2 * math.pi * (k + 1) / 12), 1.3, GOLD, base=.9 + (k % 3 == 0) * .8, g=3211) for k in range(12)]


def flame(s, ph=0):
    """a lamp's or a candle's flame, foot = where it burns"""
    a = 2 * math.pi * ph; w, h = math.sin(a) * .8, 1 + .16 * math.sin(a + 1.3); s.bare = s.free = True
    s.ball((0, 0, 1.6), (2.05, 2.05, 1.9), FIRE, base=3.4, glow=True, g=1); s.cone((w * .5, 0, 2.2 + 2.4 * h), 1.8, 2.4 * h, FIRE, base=3, glow=True, g=1, mat=lambda fa, p, h_: (p[:, 2] > h_[2] * .3) * 1.); s.ball((w * .2, 2, 1.7), (1.1, 1, 1.9), FIRE, base=.6, glow=True, g=1)


ALL = {k: v for k, v in list(globals().items()) if callable(v) and getattr(v, "__module__", "") == __name__ and k not in ("stave", "cobble", "ripple", "wheel")}
