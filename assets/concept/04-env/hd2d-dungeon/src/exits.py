"""The ways out of the dungeons: an arch standing out of a wall's face, steps going up inside it into the light. Reliefs: everything lies between
Y = -1 (the wall's face) and Y = +7. Origin = the middle of the arch's foot line on the wall; it is px (24, ROW) of the 48 x 48 sprites."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import *  # noqa: E402

ROW = 38            # the sprites' row the origin lies on
WARM = Ramp("b99d7b", "a3876a", "8a7056", "755d46", "66503d", "47362a", "34271e", "1f140f")
GREY = Ramp("a8977e", "857460", "6b5e4f", "5c4f48", "4a3f3c", "3a3030", "2e2a26", "19100f")
STAIR = Ramp("e2c795", "c7a67b", "a98863", "8c6e50", "70563f", "57412f", "402e22", "2e2018", "1f140f", glow=True)
BONE = Ramp("e3d2ab", "cdb894", "a98863", "66503d", "150d0a")
MOSS = Ramp("66713a", "4f5a2c", "3d4624", "2e2a26")
ROOT = Ramp("7a3d74", "6a356c", "4c275c", "3b1f4d", "2a1638", "19100f")


def P(col, row, y): return col - 24, y, (ROW + A * y - row) / BMID       # the point at depth y that the sprite shows at (col, row)


def hewn(k):
    """a hewn stone: ragged dark rims, chips light and dark, a crack in every third"""
    def f(fa, p, h):
        r = np.zeros(len(p))
        for a in range(3):
            q = fa == a; i, j = [(1, 2), (0, 2), (0, 1)][a]; u, v = p[q, i], p[q, j]; n = hsh(fl(u / 2.1 + 50), fl(v / 1.5 + 50), a, k)
            rim = (np.abs(u) > h[i] - .7) | (np.abs(v) > h[j] - .7); t = np.where(n < .1, 1.1, np.where(n > .87, -1.2, 0)) + rim * np.where(n > .2, 1.2, 0) + (a == 1) * (v < .7 - h[j]) * 1.6
            r[q] = np.where((k % 3 == 0) & (a == 1) & (fl(u + v * .45 + 40.4) == 40 + k % 2) & (v > -h[2] * .4), 2, t)
        return r
    return f


def tread(k):
    """a step: its worn edge light, its riser darker toward the foot"""
    return lambda fa, p, h: np.where(fa == 2, 0, np.minimum(fl(h[2] - p[:, 2]), 3)) + (hsh(fl(p[:, 0] / 2 + 50), fl(p[:, 2] + 50), k) > .96) * 1.


def slab(s, x0, x1, z0, z1, y, pal, y0=-1., **k): return s.box(((x0 + x1) / 2, (y0 + y) / 2, (z0 + z1) / 2), ((x1 - x0) / 2, (y - y0) / 2, (z1 - z0) / 2), pal, **k)


def ring(s, a, zs, b, th, cuts, y, pal, k0, tone=2., key=0.):
    """voussoirs from the spring at height zs round a half ellipse a x b (outside), th thick (less at the crown); dark mortar behind their joints"""
    cuts = [-c for c in cuts[::-1]] + list(cuts); o = lambda d, q=0.: ((a - q) * math.sin(math.radians(d)), zs + (b - q) * math.cos(math.radians(d)))
    for i, (d0, d1) in enumerate(zip(cuts, cuts[1:])):
        t = th - 1.6 + 1.6 * abs(d0 + d1) / 155; (x0, z0), (x1, z1) = o(d0, t / 2), o(d1, t / 2); L = math.hypot(x1 - x0, z1 - z0) / 2; R = Ry(-math.degrees(math.atan2(z1 - z0, x1 - x0))); mid = (d0 + d1) / 2; top = key if abs(mid) < 1 else 0.
        x, z = o(mid, t / 2); x, z = (x + (x0 + x1) / 2) / 2, (z + (z0 + z1) / 2) / 2; yy = y + (.6 if top else .35 * (i % 2)); n = R @ np.array([0, 0, 1.])
        s.box((x + n[0] * top / 2, (yy - 1) / 2, z + n[2] * top / 2), (L - .1, (yy + 1) / 2, t / 2 + top / 2), pal, base=tone + (hsh(i, k0) - .5) * 1.4, mat=hewn(k0 + i), R=R, g=900 + k0)
        s.box((x, (y - 1.35) / 2, z), (L + .9, (y + .65) / 2, t / 2 - .5), pal, base=6.4, R=R, g=900 + k0)


def pier(s, x0, x1, cuts, y, pal, k0, tone=2.):
    for i, (z0, z1) in enumerate(zip(cuts, cuts[1:])):
        j = (hsh(i, k0, 3) - .5) * .7; slab(s, x0 + min(j, 0), x1 + max(j, 0), z0, z1 - .9, y + .35 * (i % 2), pal, base=tone + (hsh(i, k0) - .5) * 1.4, mat=hewn(k0 + i), g=900 + k0)
    slab(s, x0 + .5, x1 - .5, 0, cuts[-1], y - .35, pal, base=6.4, g=900 + k0)


def stairs(s, bottom, light, back):
    """six steps up, each narrower, lighter and less far out than the one below, on a dark back plate; the light from outside over the last"""
    r = bottom; top = 0
    slab(s, -9, 9, 0, P(0, light, 0)[2], -.6, STAIR, base=7, g=950) if back is None else slab(s, -11.4, 11.4, 0, P(0, light - 1.6, 0)[2], -.6, back, base=7, g=950)
    for i, h in enumerate((4, 4, 3, 3, 3, 3)):
        r -= h; y = 1.9 - i * .3; z = P(0, r, y)[2]; w = 8.2 - (i // 2 + (i > 4)); slab(s, -w, w, top, z, y, STAIR, base=5 - i, mat=tread(i), glow=i == 5, g=950); top = z
    slab(s, -5, 5, top, P(0, light, -.1)[2], -.1, STAIR, base=1, glow=True, g=950)


def lump(s, col, row, y, h, pal, base=3., k=0, **kw): return s.ball(P(col, row, y), h, pal, base=base, mat=lambda fa, p, h_: np.where(hsh(fl(p[:, 0] + 50), fl(p[:, 2] + 50), k) > .8, -1.1, (p[:, 2] < -h_[2] * .3) * 1.4), **kw)


def root(s, pts, r0, r1, dark=.5, k=0, g=980):
    """a root through the points (col, row, y), thinner toward its end; plum, with `dark` of it purple"""
    pts = [P(*q) for q in pts]; n = len(pts) - 1; w = lambda i: r0 + .25 + (r1 - r0) * i / n
    def vein(fa, p, h): u, v = fl(angle(p) * 1.1 + 9), fl(p[:, 2] / 2.6 + 50); return np.where(hsh(u, v, k) < dark, 3, 0) + (hsh(fl(angle(p) * 2 + 9), v, k + 1) > .7) * 1.
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        s.rod(a, b, w(i + .5), ROOT, base=0, mat=vein, g=g)
        if i: s.ball(a, (w(i) + .1,) * 3, ROOT, base=0, mat=vein, g=g)


def exit_1(s):
    """dungeon 1: a round arch of brown stones, rubble at its feet, a bone and a skull"""
    stairs(s, 38, 13, None); ring(s, 14, 20.6, 12.4, 5.8, (18, 41, 66, 90), 3.6, WARM, 10)
    pier(s, -14, -8, (0, 5.2, 11, 16.2, 21), 3.9, WARM, 30); pier(s, 8, 14, (0, 4.6, 10, 15.8, 21), 3.9, WARM, 40)
    for q in ((8.4, 36.6, 2.4, (2.2, 2.6, 2.4), 4.4), (11, 38.6, 4.8, (3, 1.7, 1.6), 5), (39, 36.2, 2.4, (2.4, 2.6, 2.6), 4.2), (39, 39.2, 4.4, (2.4, 2, 1.6), 5), (30.4, 40.6, 5.4, (2, 1.2, .8), 5)): lump(s, *q[:3], q[3], WARM, q[4], int(q[0]))
    s.rod(P(10.6, 36.8, 5), P(15, 39.4, 5.6), .75, BONE, base=.4, g=960); s.ball(P(10.6, 36.6, 5), (1, .9, .9), BONE, base=0, g=960); s.ball(P(15.2, 39.4, 5.6), (1.1, .9, 1), BONE, base=.8, g=960)
    s.ball(P(33, 38.9, 5.3), (2.2, 1.3, 2.1), BONE, base=0, g=961); s.box(P(32.4, 40.7, 5.5), (1.3, .9, .7), BONE, base=1, g=961); s.box(P(33.6, 39.4, 6.5), (.6, .4, .6), BONE, base=4, g=961); s.box(P(31.8, 39.5, 6.2), (.4, .4, .5), BONE, base=3, g=961)
    for c, r, w in ((19.5, 38.6, .7), (22, 39.6, 1.1), (20.6, 40.4, .6), (25.5, 38.7, 1.6), (28.6, 39.4, .8), (27.4, 40.5, .6)): s.box(P(c, r, 3 if r < 39.6 else 5), (w, .5, .4), WARM, base=4)


def exit_2(s):
    """dungeon 2: an older grey arch with an inner one, moss on its shoulder, the corruption's roots at both feet"""
    stairs(s, 39, 15, GREY); ring(s, 14, 20.6, 12.4, 4.6, (15, 38, 63, 90), 3.6, GREY, 11, 1.7, key=.4)
    pier(s, -14, -10.9, (0, 5.4, 11.6, 16.2, 21), 3.9, GREY, 31, 1.7); pier(s, 10.9, 14, (0, 6, 11, 15.4, 21), 3.9, GREY, 42, 2.8)
    # the inner arch, and the sill
    pier(s, -10, -8, (0, 7, 13.6, 19.4), 2.7, GREY, 50, 2.2); pier(s, 8, 10, (0, 6, 12.4, 19.4), 2.7, GREY, 60, 2.2)
    for a in (-1, 1): s.beam((a * 9, .8, 18.8), (a * 5.6, .8, 24.2), 2, GREY, base=2.2, g=970, mat=hewn(70 + a)); s.beam((a * 5.8, .8, 23.8), (0, .8, 27.4), 2, GREY, base=2, g=970, mat=hewn(73 + a))
    slab(s, -8, 8, 0, 1.3, 4.2, GREY, y0=2, base=5, mat=hewn(7))
    s.box((-.8, 1.2, 33.7), (2, 2.2, .7), GREY, base=2, mat=hewn(82), g=911)      # what is left of a finial
    for c, r, y, h in ((14.9, 13.8, 3.7, (1.6, .4, 1.4)), (13.4, 15, 3.75, (.9, .4, 1)), (12.4, 17.8, 3.8, (1, .4, 1.8)), (23.4, 7.3, 1.8, (.8, 1.7, .35)), (32, 39.4, 4.3, (.8, .5, .6))): s.box(P(c, r, y), h, MOSS, base=.6, mat=hewn(4), g=990)
    # the corruption's roots, climbing the feet
    for q in (((13.4, 26, 4.2), (13.4, 22.6, 4)), .7, .6, .1), (((8.2, 38, 4.8), (7.2, 34.4, 4.6), (8.1, 30.4, 4.3)), 1.7, .8, .8), (((9.7, 38.2, 5.2), (9, 34, 5.1), (9.4, 30, 4.8), (11.6, 26, 4.4)), 1.5, .8, .1), \
            (((8.4, 37.4, 5), (6, 38.4, 5.2), (4.6, 40, 5.4)), 1.4, .8, .9), (((9, 37.4, 5.4), (8.6, 39.6, 5.6), (9.2, 41.6, 5.8)), 1.2, .7, .1), (((10, 36.8, 5.3), (13.2, 38.2, 5.4), (15, 40.2, 5.6)), 1.3, .8, .1), (((11.8, 38.8, 5), (14.4, 40, 5.1), (18.6, 41, 5.3)), 1.1, .8, .9), \
            (((38.9, 37.6, 4.7), (38.4, 33.4, 4.5), (37.2, 29.4, 4.2)), 1.4, .8, .8), (((37.9, 37.8, 5.2), (38.1, 34, 5), (36.6, 30.4, 4.6)), 1.3, .8, .1), (((38.6, 36.4, 4.8), (40.6, 38, 5.1), (42.6, 40.6, 5.3)), 1.3, .7, .9), \
            (((37.8, 37.6, 5.4), (38.3, 39.6, 5.6), (37.7, 41.6, 5.8)), 1.1, .7, .1), (((37.6, 36.8, 5.2), (35, 38.4, 5.4), (32.4, 40.8, 5.6)), 1.2, .7, .3): root(s, *q, k=int(q[0][0][0] * 7))


ALL = {"exit_1": exit_1, "exit_2": exit_2}
