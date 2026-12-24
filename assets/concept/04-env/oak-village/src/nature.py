"""Trees, the oak, bushes, stones and what grows on them, as solids."""
import random
from ray import *
from kit import *


def m_leaves(seed=0):
    """single leaves: short strokes lit or dark"""
    def f(fa, p, h): a = hsh(fl(p[:, 0] / 2 + 90), fl(p[:, 1] / 2 + 90), fl(p[:, 2] / 1.6 + 90 + seed)); return np.where(a < .22, -1.05, np.where(a > .82, 1.0, (a - .5) * .5))
    return f


def crown(s, x, y, z, R_, pal, seed, n=26, flat=.8, g=3010, pal2=None, tuft=.36):
    """a clump of leaves: many small tufts on the skin of one round mass, lit as one"""
    r = random.Random(seed); nc = ((x, y, z), (R_, R_, R_ * flat), .72); s.ball((x, y, z), (R_ * .8, R_ * .78, R_ * flat * .8), pal, base=2.2, mat=m_leaves(seed), g=g, nc=nc)
    for k in range(n):
        u = 1 - 1.75 * (k + .5) / n; t = k * 2.39996 + seed; q = math.sqrt(max(0, 1 - u * u)); e = .78 + r.random() * .16; rr = R_ * tuft * (.75 + r.random() * .5)
        s.ball((x + math.cos(t) * q * R_ * e, y + math.sin(t) * q * R_ * e * .95, z + u * R_ * flat * e), (rr, rr * .95, rr * .72), pal2 if pal2 and r.random() < .1 else pal, base=1.25, mat=m_leaves(seed + k), g=g, nc=nc)


# crowns (x, y, height, radius) of a tree 1 high: round, tall, broad
BUILDS = [((0, -7, 53, 15), (-15, -2, 43, 13), (15, -3, 44, 13.5), (-1, 7, 42, 14), (-18, 7, 32, 10), (17, 8, 33, 10.5)),
          ((0, -5, 66, 12), (-9, -2, 55, 12.5), (10, -3, 54, 12.5), (0, 6, 50, 13.5), (-12, 6, 40, 11.5), (12, 7, 39, 11.5)),
          ((-6, -7, 50, 14.5), (11, -6, 49, 14), (-21, -1, 40, 13), (23, -1, 40, 13), (1, 7, 41, 15), (-15, 9, 32, 10.5), (17, 9, 32, 11))]
TREES = [(0, 1.0, 0), (1, 1.08, 1), (2, .92, 0), (3, 1.05, 2), (1, .95, 2), (0, 1.12, 1), (3, .94, 0), (1, 1.04, 0), (2, 1.06, 2), (0, .9, 0)]     # (colour, size, build)


def tree(s, n=0):
    v, z, build = TREES[n]; r = random.Random(n); g = 3000
    with at(s, 0, -8):
        s.cone((0, 0, 11 * z), 8 * z, 11 * z, BARK, base=1.4, g=g, mat=m_bark); s.cyl((0, 0, 16 * z), 3.6 * z, 16 * z, BARK, base=1.5, g=g, mat=m_bark)
        for k in range(6): t = k * 1.05 + r.random(); s.rod((0, 0, 5 * z), (math.cos(t) * 12 * z, math.sin(t) * 10 * z, -.5), 1.7 * z, BARK, base=1.4, g=g)
        for a in (-1, 1): s.rod((0, 0, 17 * z), (a * (10 if build == 1 else 13) * z, 2, 32 * z), 2 * z, BARK, base=1.8, g=g)
        for m, (x, y, h, R_) in enumerate(BUILDS[build]):
            j = lambda q: (r.random() - .5) * q
            q = v if r.random() < .74 else (v + 1) % 4; crown(s, (x + j(4)) * z, (y + j(3)) * z, h * z + j(4), R_ * z, FALLS[q], n * 9 + m, 22, .8, 3010 + m, FALLS[(q + 1) % 4])


def stump(s):
    with at(s, 0, -8):
        s.cone((0, 0, 4.4), 9.5, 4.4, BARK, base=1.4, g=3000, mat=m_bark); s.cyl((0, 0, 4.6), 5.6, 4.6, BARK, base=1.4, g=3000, mat=m_bark); s.cyl((0, 0, 9.4), 5.7, .35, PALE, base=.9, g=3001, mat=m_rings)
        for k in range(7): t = k * .9 + .4; s.rod((0, 0, 4.4), (math.cos(t) * 12, math.sin(t) * 10, -.5), 1.8, BARK, base=1.4, g=3000)


OAK = ((0, -20, 112, 28), (-31, -10, 101, 26), (32, -12, 102, 26), (-55, 0, 82, 22), (56, -2, 82, 22), (-14, 2, 121, 23), (18, 4, 119, 23), (1, 18, 94, 24), (-32, 18, 80, 21), (33, 18, 80, 21),
       (-58, 16, 64, 16), (59, 14, 64, 16), (-14, 30, 73, 17), (16, 30, 74, 17))


def oak(s):
    r = random.Random(3); k_ = dict(g=3000, mat=m_bark); s.cone((0, 0, 20), 21, 20, BARK, base=1.4, **k_); s.cyl((0, 0, 32), 9, 32, BARK, base=1.4, **k_)
    for k in range(11):
        t = k * .571 + .2; R_ = 26 + r.random() * 12; b = t + (r.random() - .5) * .6; m = (math.cos(t) * R_ * .55, math.sin(t) * R_ * .5, 5.5)
        s.rod((math.cos(t) * 6, math.sin(t) * 6, 13), m, 3.8, BARK, base=1.3, **k_); s.rod(m, (math.cos(b) * R_, math.sin(b) * R_ * .85, -.8), 2.4, BARK, base=1.4, **k_)
    for x, z in ((-36, 68), (34, 66), (-14, 78), (17, 80)): s.rod((0, 0, 40), (x, 3, z), 4.4, BARK, base=1.7, g=3002, mat=m_bark)
    for n, (x, y, h, R_) in enumerate(OAK): v = (0, 1, 1, 3, 0, 1, 0, 1, 3, 1, 0, 3, 1, 0)[n]; crown(s, x, y, h, R_, FALLS[v], n * 5, 38, .76, 3010 + n, FALLS[(v + 1) % 4], .27)


def bush(s, v=1, seed=0, bloom=None):
    r = random.Random(seed)
    for k, (x, y, R_) in enumerate(((-6, 0, 7), (5, -1, 8), (0, 4, 7), (10, 3, 5))): crown(s, x, y, R_ * .6, R_ * .95, FALLS[v], seed + k, 14, .85, 3100 + k, None, .42)
    if bloom:
        for _ in range(9): t = r.random() * 6.28; q = r.random() * 9; s.ball((math.cos(t) * q + 2, math.sin(t) * q * .7 + 3, 8 + r.random() * 3), (1.1, 1.1, 1.1), bloom, base=.8, g=3110)


def rocks(s, seed=0):
    r = random.Random(seed); moss = lambda fa, p, h: np.where((p[:, 2] > h[2] * .45) & (hsh(fl(p[:, 0] / 2 + 40), fl(p[:, 1] / 2 + 40)) > .55), 1.4, 0)
    for k in range(4): a = r.random() * 6.28; q = r.random() * 9; R_ = 3 + r.random() * 4; s.ball((math.cos(a) * q, math.sin(a) * q * .7, R_ * .35), (R_ * 1.2, R_, R_ * .85), STON, base=1.3, mat=moss)


ALL = dict(tree=tree, stump=stump, oak=oak, bush=bush, rocks=rocks)
