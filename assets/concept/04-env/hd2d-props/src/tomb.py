"""The sealed tomb of the second dungeon, before it is opened and after: a stone chest on two steps. Shut: chains run from its lid to the sun's seal
(the second entrance's: ways.py), its four candles burn low. Open: the lid is thrust off to the back, the chains lie torn, the seal is broken in two,
the candles are out, and what came up through it has left its roots.

As fine as tales.py: 32 dots to a tile (FINE; bake.py halves them). X right, Y toward the viewer, Z up, in dots; the lowest step's front at Y = 0."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402

FINE = 2
STONE = Ramp("eee8dc", "d2cabd", "b3aaa0", "928985", "716a6b", "524c51", "38343b", "201d24")
STEP = Ramp("a9a19a", "8c8480", "706a69", "575255", "413d43", "2d2a31", "19161c")
IRON = Ramp("d5d6cf", "8f9293", "5a5c62", "3a3a42", "24242b", "141318")
SEAL = Ramp("fef9c2", "ecb72f", "c8922f", "8d601f", "6b481a", glow=True)
DULL = Ramp("ffdf80", "e2ab42", "b57f2c", "7f5520", "4b3217")
FIRE = Ramp("fff0b0", "fccf4d", "ffaf1e", "fe8809", glow=True)
WAX = Ramp("fff1d2", "e3cfa9", "c0a581", "8f775f", "5f4d41")
ROOT = Ramp("d088c4", "a4559e", "7a3d80", "552a62", "381c46", "20102a")
DARK = Ramp("2a2024", "1d161a", "120d11", "0a070a")
BONE = Ramp("fff5dd", "e7d4bd", "d3bd9a", "b29876", "816f59", "3f322c")
MOSS = Ramp("8c9a52", "6a7a3c", "4c5a2e", "343f26")
X, Y0, Y1, Z0, Z1 = 33., -36., -9., 8., 26.          # the chest: half its length, its back, its front, its foot, its rim


def bx(s, x0, x1, y0, y1, z0, z1, pal, **k): return s.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2), pal, **k)


def uv(fa, p, h):
    hu, hv = np.where(fa == 0, h[1], h[0]), np.where(fa == 2, h[1], h[2]); return np.where(fa == 0, p[:, 1], p[:, 0]) + hu, hv - np.where(fa == 2, p[:, 1], p[:, 2]), 2 * hu, 2 * hv


def hewn(k, joints=0, crack=False):
    """old stone: blotches, pits, a rubbed upper edge, a dark foot; joints: how far apart its blocks meet along X"""
    def f(fa, p, h):
        u, v, w, t = uv(fa, p, h); n = hsh(fl(u / 4 + 50), fl(v / 3 + 50), fa, k); m = hsh(fl(u + 90), fl(v + 90), fa, k + 7); r = np.where(n < .2, .7, np.where(n > .84, -.6, 0)) + (m < .05) * 1.4 - (m > .965) * .9
        r = np.where((v < 1) & (n > .25), r - 1, r); r = np.where((t - v < 1.2) & (fa != 2), r + 1.2, r)
        if joints: q = (u + (k * 5) % joints) % joints; r = np.where((q < 1) & (u > 3) & (w - u > 3) & (fa != 0), 4, np.where((q >= 1) & (q < 2) & (fa != 0), r - .7, r))
        if crack: c = np.abs(u - w * .63 - np.sin(v * .8) * 1.8 - v * .3); r = np.where(c < .6, 4.4, np.where(c < 1.5, r - .5, r))
        return r
    return f


def skull(s, x, y, z, r=1., tilt=0, d=0):
    g = len(s.o) + 7000
    with at(s, x, y, z, R=Rz(d) @ Rx(tilt)):
        s.ball((0, -.6 * r, .8 * r), (3.2 * r, 3 * r, 2.9 * r), BONE, base=1.1, mat=lambda fa, p, h: (hsh(fl(p[:, 0] + 50), fl(p[:, 2] + 50)) < .15) * .8, g=g); s.box((0, 1 * r, -2 * r), (1.9 * r, 1.4 * r, 1.2 * r), BONE, base=2, mat=lambda fa, p, h: ((fl(p[:, 0] + 40) % 2 == 0) & (p[:, 2] < .4)) * 1.4, g=g)
        for a, b, e, f in ((-1.35, .5, .85, .8), (1.35, .5, .85, .8), (0, -.9, .4, .5)): s.box((a * r, 2.1 * r, b * r), (e * r, .5, f * r), BONE, base=5, g=g)


def link(s, c, d, k, pal=IRON, r=1.):
    """a link of a chain at c along d, flat or on edge by turns"""
    d = np.array(d, float); d /= np.linalg.norm(d); up = np.array((0, 0, 1.)) if abs(d[2]) < .8 else np.array((0, 1., 0)); q = np.cross(d, up); q /= np.linalg.norm(q); n = np.cross(q, d); c = np.array(c, float); R = np.stack([q, n, d], 1)
    if k % 2: s.box(c, (.5 * r, 1.1 * r, 1.5 * r), pal, base=3.6, R=R, g=7100); return
    for a in (-1, 1): s.box(c + q * a * 1.35 * r, (.6 * r, .6 * r, 2.3 * r), pal, base=.6 + (a > 0) * 1.2, R=R, g=7100); s.box(c + d * a * 2.1 * r, (1.6 * r, .6 * r, .6 * r), pal, base=1, R=R, g=7100)


def chain(s, pts, step=3.3, pal=IRON, r=1.5):
    pts = [np.array(q, float) for q in pts]; L = [np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])]; t = step / 2; i = k = 0
    while i < len(L):
        if t > L[i]: t -= L[i]; i += 1; continue
        d = (pts[i + 1] - pts[i]) / L[i]; link(s, pts[i] + d * t, d, k, pal, r); t += step * r; k += 1


def candle(s, x, y, z, h, lit, k=0):
    s.cyl((x, y, z + .5), 3.1 - k * .2, .5, WAX, base=2, mat=lambda fa, p, h_: (hsh(fl(angle(p) * 2 + 9), k) < .4) * .9, g=7200 + k); s.cyl((x, y, z + h / 2), 1.7, h / 2, WAX, base=.8, mat=lambda fa, p, h_: np.where(fa == 2, 1.6, (hsh(fl(angle(p) * 1.8 + 9), fl(p[:, 2] / 3 + 40), k) < .3) * .9), g=7200 + k); s.box((x, y, z + h + .7), (.4, .4, .9), DARK, base=0, g=7201 + k)
    if lit: s.cone((x, y, z + h + 3.6), 1.5, 2.6, FIRE, base=0, glow=True, mat=lambda fa, p, h_: np.clip(1.6 + p[:, 2] * .9, 0, 3), g=7220 + k); s.ball((x, y, z + h + 1.9), (1.3, 1.3, 1.2), FIRE, base=.4, glow=True, g=7220 + k)


CANDLES = ((-39, -4.4, 5, 7.5), (39, -4.2, 5, 5.2), (-39.4, -39, 5, 5.6), (39.2, -39.4, 5, 8))


def arch(s, x, w, k):
    """a round-headed blind arch in the front, dark, a lit sill, a border"""
    y = Y1 + .1; bx(s, x - w, x + w, y - 1, y + .1, Z0 + 3.4, Z0 + 10, STONE, base=5, g=7300 + k); s.cyl((x, y - .4, Z0 + 10), w, .52, STONE, base=5, R=Rx(90), g=7300 + k)
    for a in (-1, 1): bx(s, x + a * (w + .8) - .8, x + a * (w + .8) + .8, y - 1, y + .9, Z0 + 2.4, Z0 + 10, STONE, base=1.1, mat=hewn(k), g=7320 + k); bx(s, x + a * (w + .8) - 1.2, x + a * (w + .8) + 1.2, y - 1, y + 1.2, Z0 + 9.4, Z0 + 10.8, STONE, base=.7, g=7321 + k)
    for i in range(7):
        a = math.radians(-78 + i * 26); s.box((x + math.sin(a) * (w + .8), y, Z0 + 10.4 + math.cos(a) * (w + .8)), (1.5, .9, .8), STONE, base=1 + (i % 2) * .7, R=Ry(math.degrees(a)), g=7340 + k)
    bx(s, x - w - 1.6, x + w + 1.6, y - 1, y + 1.4, Z0 + 1.8, Z0 + 3.4, STONE, base=.6, g=7322 + k)


def chest(s, open_):
    bx(s, -46, 46, -46, 0, 0, 2.6, STEP, base=1.8, mat=hewn(1, 17), g=7000); bx(s, -42.4, 42.4, -43, -2.8, 2.6, 5, STEP, base=1.2, mat=hewn(2, 21), g=7001)
    bx(s, -X - 2.6, X + 2.6, Y0 - 2.4, Y1 + 2.4, 5, Z0, STONE, base=1.9, mat=hewn(3), g=7002)
    if not open_: bx(s, -X, X, Y0, Y1, Z0, Z1, STONE, base=2.1, mat=hewn(4), g=7003)
    else:      # four walls round the dark
        bx(s, -X, X, Y1 - 3, Y1, Z0, Z1, STONE, base=2.1, mat=hewn(4), g=7003); bx(s, -X, X, Y0, Y0 + 3, Z0, Z1, STONE, base=2.1, mat=hewn(5), g=7003)
        for a in (-1, 1): bx(s, min(a * X, a * (X - 3)), max(a * X, a * (X - 3)), Y0, Y1, Z0, Z1, STONE, base=2.1, mat=hewn(6 + a), g=7003)
        bx(s, -X + 3, X - 3, Y0 + 3, Y1 - 3, Z0, 13, DARK, base=1.4, g=7004); bx(s, -X + 3, X - 3, Y0 + 3, Y0 + 3.4, 13, Z1 - 3, DARK, base=.6, g=7004)
    bx(s, -X - 1.2, X + 1.2, Y1 - 2, Y1 + 1.2, Z1 - 3, Z1, STONE, base=1.1, mat=hewn(9), g=7005)
    for a in (-1, 1):      # the corners: a round shaft each
        for y in (Y0 + .6, Y1 - .6): s.cyl((a * (X - .4), y, (Z0 + Z1) / 2), 2.7, (Z1 - Z0) / 2, STONE, base=1.6, mat=lambda fa, p, h: np.where(np.abs(np.abs(p[:, 2]) - h[2] + 1.6) < .8, -1.1, (fl(p[:, 2] + 40) % 9 == 0) * 1.4), g=7010)
    for i, x in enumerate((-21.6, -10.8, 0, 10.8, 21.6)): arch(s, x, 3.6, 50 * i)
    for x in (-21.6, 21.6): skull(s, x, Y1 - .4, Z0 + 8, .86)
    for i, x in enumerate((-10.8, 10.8)): bx(s, x - .8, x + .8, Y1 - .6, Y1 + .5, Z0 + 4.4, Z0 + 12, STONE, base=2, g=7350 + i); bx(s, x - 2.4, x + 2.4, Y1 - .6, Y1 + .5, Z0 + 8.4, Z0 + 10, STONE, base=1.7, g=7350 + i)


def lid(s):
    """about 0, 0, 0 = the middle of its underside: three slabs, each smaller than the last, a sword carved along the top one"""
    bx(s, -X - 3.4, X + 3.4, -16.6, 16.6, 0, 3.4, STONE, base=1.2, mat=hewn(20, crack=True), g=7400); bx(s, -X - .4, X + .4, -13.4, 13.4, 3.4, 6, STONE, base=1, mat=hewn(21, crack=True), g=7401); bx(s, -X + 3.4, X - 3.4, -10, 10, 6, 7, STONE, base=1.9, mat=hewn(22), g=7402)
    bx(s, -12, 21, -1.2, 1.2, 7, 8.8, STONE, base=.4, g=7403); bx(s, -15, -12.4, -6, 6, 7, 8.8, STONE, base=.4, g=7403); bx(s, -21.6, -15, -.9, .9, 7, 8.6, STONE, base=.8, g=7403); s.cyl((-23, 0, 7.8), 2, .9, STONE, base=.4, g=7403); s.box((22, 0, 7.8), (1.4, 1.4, .8), STONE, base=.6, R=Rz(45), g=7403)


def moss(s, spots):
    for i, (x, y, z, a, b) in enumerate(spots): s.ball((x, y, z), (a, b, .9), MOSS, base=1 + (i % 2) * .6, mat=lambda fa, p, h: (hsh(fl(p[:, 0] + 50), fl(p[:, 1] + 50)) < .35) * 1., g=7500)


def sun(s, c, R, pal, glow):
    """the seal: a disc, a ring, eight rays"""
    hot = lambda fa, p, h: np.clip(np.hypot(p[:, 0], p[:, 1]) - 2.6, 0, 9) * .8
    with at(s, *c, R=R):
        s.cyl((0, 0, 0), 5.4, .9, pal, base=1, glow=glow, mat=lambda fa, p, h: np.where(np.abs(np.hypot(p[:, 0], p[:, 1]) - 3.8) < .6, 1.8, hot(fa, p, h) * .4), g=7600); s.ball((0, 0, .8), (2.4, 2.4, 1), pal, base=0, glow=glow, g=7600)
        for i in range(8):
            a = math.radians(45 * i)
            s.box((math.cos(a) * 6.6, math.sin(a) * 6.6, 0), (1.9 if i % 2 == 0 else 1.3, .8, .6), pal, base=1, glow=glow, R=Rz(45 * i), g=7600)


def half_sun(s, c, R, side, pal):
    """one half of the seal, broken across: the disc in strips from the break to its rim, the rays on that side"""
    with at(s, *c, R=R):
        for j in range(6):
            q = .45 + j * .92; w = math.sqrt(max(.5, 5.6 ** 2 - q * q)); s.box(((.5 if j % 2 else -.4) if j < 2 else 0, side * q, 0), (w, .5, .9), pal, base=.8, mat=lambda fa, p, h, q=q: np.where(fa != 2, 1.6, np.where(np.abs(np.hypot(p[:, 0], q) - 3.9) < .6, 2, np.where(np.hypot(p[:, 0], q) < 2.4, -.8, 0))), g=7600)
        for i in range(4):
            a = side * math.radians(22.5 + 45 * i); s.box((math.cos(a) * 7, math.sin(a) * 7, 0), (2.1, 1, .7), pal, base=1, R=Rz(math.degrees(a)), g=7600)


def tomb_sealed(s):
    chest(s, False); M = (Y0 + Y1) / 2
    with at(s, 0, M, Z1): lid(s)
    c = np.array((0, Y1 + 4.4, Z1 - 1.6)); top = Z1 + 8; f = Y1 + 5.2
    for a in (-1, 1):      # from the bolts on the lid down its front edge to the seal; and from the seal to the rings at the foot
        chain(s, [(a * 20.4, M - 6.4, top + .2), (a * 15, M + 10.6, top + .2), (a * 13.6, M + 14, top - 2.6), (a * 12, f - .4, Z1 + 4), (a * 5, f, Z1)], 3.4); chain(s, [(a * 5, f, Z1 - 4), (a * 17, f - 1, Z0 + 8.6), (a * 30.4, f - 1.4, Z0 + 2.6)], 3.4)
        s.cyl((a * 31.6, Y1 + 2.8, Z0 + 2), 2.2, .7, IRON, base=1.4, R=Rx(90), mat=lambda fa, p, h: np.where(np.hypot(p[:, 0], p[:, 1]) < 1, 4, 0), g=7610); s.cyl((a * 20.8, M - 7.6, top - .4), 3.2, .7, IRON, base=2.4, g=7610); s.ball((a * 20.8, M - 7.6, top + .6), (1.6, 1.6, 1.2), IRON, base=.6, g=7611)
    sun(s, c, Rx(-90) @ Rz(22.5), SEAL, True); [candle(s, x, y, z, h, True, i) for i, (x, y, z, h) in enumerate(CANDLES)]
    moss(s, ((-30, -2.6, 5.2, 4, 2), (-26, -.6, 2.8, 3, 1.4), (33, -40, 5.2, 4, 2.4), (-34, M - 10, Z1 + 3.6, 3, 3.4)))


def root(s, pts, r0, r1, k=0):
    pts = [np.array(q, float) for q in pts]; n = len(pts) - 1; vein = lambda fa, p, h: np.where(hsh(fl(angle(p) * 1.4 + 9), fl(p[:, 2] / 4 + 50), k) < .42, 1.6, 0) - (hsh(fl(angle(p) * 2 + 9), fl(p[:, 2] / 2 + 50), k + 1) > .86) * 1.4
    for i, (a, b) in enumerate(zip(pts, pts[1:])): r = r0 + (r1 - r0) * (i + .5) / n; s.rod(a, b, r, ROOT, base=1, mat=vein, g=7700); s.ball(b, (r, r, r), ROOT, base=1.2, g=7700)


def tomb_open(s):
    chest(s, True); M = (Y0 + Y1) / 2
    with at(s, 5, Y0 - 9.6, 21, R=Rz(4) @ Ry(3) @ Rx(-66)): lid(s)      # it stands on its long edge behind the chest, its carving to the front
    # what came up has gone; its roots hang over the rim
    for i, (q, a, b) in enumerate(((((-14, M, 14), (-15, Y1 - 5, 25), (-16.4, Y1 - .4, Z1 + 1.8), (-17.6, Y1 + 3, 20), (-16, Y1 + 4.4, 11), (-20, -2.6, 6.4), (-27, 1, 3)), 2.6, .9), (((-6, M, 13), (-4, Y1 - 5, 24), (-3, Y1, Z1 + 1.4), (-4.4, Y1 + 3, 18.6), (-1.6, Y1 + 3.8, 11)), 1.9, .8),
            (((15, M, 14), (18, Y1 - 6, 25), (20, Y1 - .4, Z1 + 1.7), (21.6, Y1 + 3.2, 19), (18.6, Y1 + 4.6, 10), (23, -2.4, 6), (32, -.4, 3.4)), 2.4, .8), (((-22, M - 2, 14), (-29, M, 25), (-X - .4, M + 1, Z1 + 1.6), (-X - 4, M + 2, 17), (-X - 4.6, M + 5, 6)), 2.1, .9), (((2, M - 4, 13), (6, M - 6, 23), (3, M - 3, 31), (8, M - 1, 36)), 2, .6), (((-9, M - 3, 13), (-11, M - 5, 27), (-7, M - 4, 33)), 1.6, .6))): root(s, q, a, b, i)
    chain(s, [(-40, -9, 5.8), (-35.4, -4.4, 5.8), (-30, -5, 5.8)], 3.3); chain(s, [(27, 3, 1), (33, 3.6, 1), (40, 2, 1.2)], 3.3); chain(s, [(31, Y1 + 4, Z0 + 1.4), (33.4, -3.6, 5.8), (38, -5.4, 5.8)], 3.3); chain(s, [(-24, Y1 + 1.8, Z1 - .4), (-24.6, Y1 + 3.4, 19), (-23.8, Y1 + 3.6, 13)], 3.3)
    for a in (-1, 1): s.cyl((a * 31.6, Y1 + 2.8, Z0 + 2), 2.2, .7, IRON, base=1.4, R=Rx(90), mat=lambda fa, p, h: np.where(np.hypot(p[:, 0], p[:, 1]) < 1, 4, 0), g=7610)
    half_sun(s, (-3.4, 1.4, 1.4), Rx(-62) @ Rz(-9), -1, DULL); half_sun(s, (16.6, 5, 1.2), Rx(-8) @ Rz(38), 1, DULL); [candle(s, x, y, z, h - 1.4, False, i) for i, (x, y, z, h) in enumerate(CANDLES)]
    for i, (x, y, z, w, d) in enumerate(((-9, .8, 1.2, 2, 20), (-34, 2, 1, 1.6, 50), (36, -1, 3.6, 1.8, 10), (13, -3.4, 5.6, 1.3, 35))): s.box((x, y, z), (w, w * .8, w * .6), STONE, base=1.6, mat=hewn(30 + i), R=Rz(d) @ Ry(9), g=7800 + i)
    moss(s, ((33, -40, 5.2, 4, 2.4), (28, -1.6, 2.8, 3, 1.4)))


ORIGIN = dict(tomb_sealed=(32, 40), tomb_open=(32, 40))
ALL = {"tomb_sealed": tomb_sealed, "tomb_open": tomb_open}
