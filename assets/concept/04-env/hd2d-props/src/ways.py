"""The ways down on the surface (three arches before a low mound, dark steps inside) and the heretics' small ash shrine in its three states.

After game/art/fable/entrance_f01.png, game/art/fable/dungeon2/entrance2_{sealed,open}_f01.png (48x48) and game/art/env/ash_shrine*_f01.png
(32x32). P(col, row, y) is the point at depth y that the sprite shows at (col, row); ORIGIN: the sprite px the model's 0, 0, 0 lies on."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402
import rough  # noqa: E402

ORIGIN = dict(entrance=(24, 43), entrance2_sealed=(24, 43), entrance2_open=(24, 43), entrance2_clean=(24, 43), ash_shrine=(16, 31), ash_shrine_cracked=(16, 31), ash_shrine_broken=(16, 30))
SLATE = Ramp("958e8c", "847c80", "706872", "605864", "544c5a", "3c3542", "2e2834", "19100f")
OLD = Ramp("a8977e", "857460", "6b5e4f", "5c4f48", "4a3f3c", "3a3030", "2e2a26", "19100f")
IRON = Ramp("d8d2c0", "a8a39c", "7a726c", "57504f", "19100f")
EARTH = Ramp("7d6652", "5f4c3e", "4a3a30", "382b24", "241a16")
DUSK = Ramp("605864", "544c5a", "3c3542", "2e2834", "241a16")          # the earth by the slate arch
MOSS = Ramp("4f5a2c", "3a3030")
ROOT = Ramp("7a3d74", "6a356c", "3b1f4d", "2b1638")
DEAD = Ramp("857460", "7a726c", "57504f", "2e2a26")          # the roots turned to ash
SEAL = Ramp("fef9c2", "ecb72f", "c8922f", "8d601f", "6b481a", glow=True)
BONE = Ramp("fff5dd", "e7d4bd", "d3bd9a", "b29876", "816f59", "3f322c", "130e0c")
CRAG = Ramp("b29876", "a4957d", "8a7e6c", "6e665a", "53463e", "3f322c", "272121", "130e0c")
RENT = Ramp("bda681", "a79375", "7f7162", "645648", "4d4137", "332e2d", "1a1615", "050101")
RUIN = Ramp("bca47b", "9d8d77", "6b5f51", "52493e", "3c352f", "282321", "1d1817", "100e08")
CLOTH = Ramp("a00d15", "7b0410", "59020c", "39070a", "1e0c0d")
GORE = Ramp("cd0005", "b80004", "460304", "280101", "050101")
FLAME = Ramp("fccf4d", "ffaf1e", "fe8809", "f83f02", "a00d15", glow=True)
EMBER = Ramp("fd000b", "e20008", "cd0005", glow=True)


def P(col, row, y, at=(24, 43)): return col - at[0], y, (at[1] + A * y - row) / BMID


def close(mat, dots): mat.dots = dots; return mat           # what the material paints in dots (rough.py); the px stay as they were


def uv(fa, p, h):
    """along a face, down from its top, its half width and half height"""
    return np.where(fa == 0, p[:, 1], p[:, 0]), np.where(fa == 2, h[1] - p[:, 1], h[2] - p[:, 2]), np.where(fa == 0, h[1], h[0]), np.where(fa == 2, h[1], h[2])


def hewn(k, rim=1.2):
    """a hewn stone: blotches, a rubbed upper edge, ragged dark rims, a crack in every third"""
    def f(fa, p, h):
        u, d, hu, hv = uv(fa, p, h); n = hsh(fl(u / 2.1 + 50), fl(d / 1.6 + 50), fa, k); m = hsh(fl(u + 90), fl(d + 90), fa, k + 7); r = np.where(n < .2, 1, np.where(n > .84, -.9, 0)) + (m < .05) * 1.6
        r = np.where(d < 1, np.where(n > .45, -1.5, 0), r); r = np.where((hu - np.abs(u) < .8) | (2 * hv - d < 1), r + rim * (m > .25), r)
        return np.where((k % 3 == 0) & (fa == 1) & (fl(u + d * .4 + 40) == 40 + k % 2) & (d < hv * 1.3), 3, r)
    return close(f, rough.cut(k, rim))


def crag(k, top=.6, cracks=0.):
    """rough rock: flakes of two px, a pale broken upper edge, dark hollows and foot; cracks: how much of it is split"""
    def f(fa, p, h):
        u, d, hu, hv = uv(fa, p, h); q, w = fl(u + 60), fl(d + 60); n = hsh((q + w // 3) // 2, w // 2, fa, k); m = hsh(q, w, fa, k + 5); r = np.where(n < .25, 1.2, np.where(n > .8, -1.1, 0)) + np.where(m < .1, 1.1, np.where(m > .93, -.9, 0))
        r = np.where(fa == 2, r - top, np.where(d < 1.2, r * .4 - 1 * (m > .5), np.where(2 * hv - d < 1.2, r + 1.7, r)))
        if cracks: t = fl(u * .8 + d * (.9 if k % 2 else -.7) + np.sin(d * 1.7) * .8 + 90) % 9; r = np.where((t == k % 9) & (hsh(w // 3, q // 5, k) < cracks), 6, r)
        return r
    return close(f, rough.rock(k, top, cracks))


def soil(k):
    """earth with pebbles in it"""
    def f(fa, p, h): a, b, c = (fl(p[:, i] + 70) for i in range(3)); n = hsh(a // 2, b // 2, c // 2, k); m = hsh(a, b, c, k + 3); return np.where(n > .86, -1.8, np.where(n < .24, .9, 0)) + (m < .12) * .9
    return close(f, rough.earth(k))


def gloom(fa, p, h):
    """a wall of the way in: black but for a few stones near its mouth"""
    y = h[1] - p[:, 1]; n = hsh(fl(y / 3 + 9), fl(p[:, 2] / 3 + 60), fa); return np.where(fa == 1, 9, np.clip(y * .7, 0, 9) + (n < .3) * 1.)


close(gloom, rough.dark)


def tread(k):
    """a step down: black under the edge of the one above, worn slabs behind"""
    def f(fa, p, h): d = h[1] - p[:, 1] - (k > 0) * 1.8; u = fl(p[:, 0] + 40); n = hsh(u // 4, u * 0 + k); return np.where(fa == 2, np.where((d < 1.4) & (k > 0), 9, np.where(d < 3, -.8, 0) + np.where((u % 7 == k * 3 % 7) & (d % 5 > 1), .8, 0) + np.where(n < .3, .4, 0)), (1.6 if k else .5) + (hsh(u // 3, fl(p[:, 2] + 9), k) < .3))
    return close(f, rough.step(k))


def slab(s, x0, x1, y0, y1, z0, z1, pal, **k): return s.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2), pal, **k)


def rock(s, c, h, d=0, tip=0, roll=0, pal=OLD, base=3., k=0, g=None, **q): return s.box(c, h, pal, base=base, R=Rz(d) @ Ry(tip) @ Rx(roll), mat=crag(k, **q), g=700 + k if g is None else g)


def boulder(s, c, h, d=0, tip=0, k=0, pal=CRAG, base=3., cracks=0.):
    """a rock with broken corners: two boxes of one middle, turned against each other"""
    w, e, z = h; rock(s, c, (w * .93, e, z * .86), d, tip, 0, pal, base, k, 700 + k, cracks=cracks); rock(s, c, (w * .86, e * .95, z), d + 24, -tip, 3, pal, base, k + 50, 700 + k, cracks=cracks)


# ---- the ways down
FRONT, BACK = -3., -19.5           # the arch's face; the end of the dark
ZS, TOPZ = 20.6, 34.4              # where the arch springs, its crown


def ring(s, a, b, th, cuts, y0, y1, pal, k0, tone, zs=ZS):
    """voussoirs round a half ellipse a x b (outside), th thick, a little less at the crown; dark mortar behind their joints"""
    cuts = [-c for c in cuts[::-1]] + list(cuts); o = lambda d, q: ((a - q) * math.sin(math.radians(d)), zs + (b - q) * math.cos(math.radians(d)))
    for i, (d0, d1) in enumerate(zip(cuts, cuts[1:])):
        t = th - 1.2 + 1.2 * abs(d0 + d1) / 155; (x0, z0), (x1, z1) = o(d0, t / 2), o(d1, t / 2); L = math.hypot(x1 - x0, z1 - z0) / 2; R = Ry(-math.degrees(math.atan2(z1 - z0, x1 - x0))); x, z = o((d0 + d1) / 2, t / 2); x, z = (x + (x0 + x1) / 2) / 2, (z + (z0 + z1) / 2) / 2; y = y1 + .4 * (i % 2)
        s.box((x, (y + y0) / 2, z), (L - .1, (y - y0) / 2, t / 2), pal, base=tone + (hsh(i, k0) - .5) * 1.2, mat=hewn(k0 + i), R=R, g=900 + k0); s.box((x, (y1 + y0) / 2 - .4, z), (L + .8, (y1 - y0) / 2 - .4, t / 2 - .5), pal, base=6.4, R=R, g=900 + k0)


def pier(s, x0, x1, cuts, y0, y1, pal, k0, tone):
    for i, (z0, z1) in enumerate(zip(cuts, cuts[1:])): j = (hsh(i, k0, 3) - .5) * .8; slab(s, x0 + min(j, 0), x1 + max(j, 0), y0, y1 + .4 * (i % 2), z0, z1 - .9, pal, base=tone + (hsh(i, k0) - .5) * 1.2, mat=hewn(k0 + i), g=900 + k0)
    slab(s, x0 + .5, x1 - .5, y0 + .5, y1 - .4, 0, cuts[-1], pal, base=6.4, g=900 + k0)


def down(s, pal, steps, tone=2.):
    """the dark behind the arch: black walls, roof and end, and steps: (half width, middle, y of the far edge, height)"""
    for a in (-1, 1):
        for y0, y1, z, b in ((-11.5, FRONT - 1.4, 22, 4), (BACK, -11.5, 20.6, 7)): s.box((a * 9.2, (y0 + y1) / 2, z / 2), (1.1, (y1 - y0) / 2, z / 2), pal, base=b, mat=gloom, g=950)
    s.box((0, -13, 23.4), (8.7, 8.6, .6), pal, base=7, R=Rx(30.5), g=950); slab(s, -10, 10, BACK - 1, BACK, 0, 20, pal, base=7, g=950); slab(s, -8.2, 8.2, BACK, FRONT - 1, 0, .3, pal, base=7, g=950)
    y = FRONT - .5
    for i, (w, x, far, z) in enumerate(steps): slab(s, x - w, x + w, far, y, 0, z, pal, base=tone + i * .9, mat=tread(i), g=950); y = far


def mound(s, pal, tone=3.4, k=0, earth=EARTH):
    """rough rocks and earth over and beside the way in, falling off to the back"""
    for a in (-1, 1):
        j = (a + 1) * 3 + k; s.ball((a * 11.8, -14.5, 5), (3.6, 9, 13), earth, base=1.6, mat=soil(j), g=960); rock(s, (a * 12.6, -11, 6), (2.6, 3, 6.6), a * 14, a * -6, 5, pal, tone, j + 1); rock(s, (a * 12.8, -16.6, 3.6), (2.8, 3.6, 4), a * -18, a * 8, 8, pal, tone + .3, j + 2)
        rock(s, (a * 10.8, -11, 20.6), (2, 3.6, 3.8), a * 8, a * -14, 24, pal, tone - .1, j + 3); rock(s, (a * 11.4, -22, 9), (2.6, 2.2, 4.6), a * 24, a * 10, 24, pal, tone + .3, j + 4)
    s.ball((0, -13, 25.2), (9.6, 9, 2.8), earth, base=1.4, mat=soil(k + 9), R=Rx(31), g=960); s.ball((0, -23, 7), (10.5, 3, 12.5), earth, base=1.8, mat=soil(k + 8), g=960)
    rock(s, (-4, -10.6, 27.2), (3.4, 2.6, 1.6), 16, -10, 30, pal, tone - .2, k + 21); rock(s, (4.6, -14.6, 25), (2.8, 3, 1.6), -18, 12, 32, pal, tone, k + 22); rock(s, (-1, -19.6, 20.6), (4, 2.6, 1.8), 10, 5, 38, pal, tone + .2, k + 23)


def skull(s, c, d=0, tilt=0, k=0, base=1., r=1.):
    """a small skull that looks out along Y: crown, jaw with its teeth, sockets, nose; r its size (5 px wide)"""
    g = len(s.o) + 500; old = close(lambda fa, p, h: np.where(p[:, 2] > h[2] * .45, -1, np.where(p[:, 2] < -h[2] * .4, 1, 0)) + (hsh(fl(p[:, 0] + 50), fl(p[:, 1] + 50), fl(p[:, 2] + 50) + k) < .15) * .8, rough.old_bone(k))
    with at(s, *c, R=Rz(d) @ Ry(tilt)):
        s.ball((0, -.5 * r, .6 * r), (2.5 * r, 2.4 * r, 2.1 * r), BONE, base=base, mat=old, g=g); s.box((0, .5 * r, -1.6 * r), (1.6 * r, 1.2 * r, .9 * r), BONE, base=base + .9, mat=close(lambda fa, p, h: (fl(p[:, 0] + h[0]) % 2 == 1) * (p[:, 2] < 0) * 1.3, rough.teeth), g=g)
        for x, y, z, w, e, b in ((-1, 1.25, .25, .5, .6, 6), (1, 1.25, .25, .5, .6, 6), (0, 1.5, -.75, .3, .35, 4.6)): s.box((x * r, y * r, z * r), (w * r, .4 * r, e * r), BONE, base=b, R=Rz(-26 * x), g=g)


def bone(s, a, b, r=.6, base=1.6):
    g = len(s.o) + 500; s.rod(a, b, r, BONE, base=base, g=g); [s.ball(q, (r + .35,) * 3, BONE, base=base - .6, g=g) for q in (a, b)]


def entrance(s):
    ring(s, 14, TOPZ - ZS, 6, (17, 41, 65, 90), -7.4, FRONT, SLATE, 10, 1.9)
    pier(s, -14, -8, (0, 5.4, 10.8, 16, 21), -8, FRONT, SLATE, 30, 1.9); pier(s, 8, 14, (0, 4.8, 10.4, 15.4, 21), -8, FRONT, SLATE, 40, 1.9)
    down(s, SLATE, ((8, 0, -7.6, 3.2), (6.4, .6, -13.4, 2.1), (4.6, 1, BACK, 1)), 2.6); mound(s, SLATE, earth=DUSK)
    for c, r, y, h, d, t, k in ((8.7, 36.4, -3.6, (1.9, 2, 3.2), 18, 10, 1), (11.8, 38.4, -1.6, (2.6, 1.3, 1.5), -12, 5, 2), (39.2, 36.8, -3.6, (2, 2, 3.2), -14, -8, 3), (36.8, 39.2, -1.6, (2.4, 1.5, 1.8), 16, -5, 4)): boulder(s, P(c, r, y), h, d, t, 30 + k, SLATE, 3.8)
    for c, r, w in ((18.6, 38.4, 1.4), (22, 39.5, 1), (20.5, 40.5, .5), (28.6, 39.4, 1.6), (25, 38.6, .7)): s.box(P(c, r, -1.4), (w, .7, .45), SLATE, base=3)
    bone(s, P(10.8, 36.6, .2), P(14.6, 39.5, .6)); s.ball(P(17.5, 37.5, -.6), (.8, .8, .7), BONE, base=2); skull(s, P(33.4, 39.6, -1.6), 14, 0, 6, 1.6, .92)


def root(s, pts, r0, r1, pal, vio=.5, k=0):
    """a root through (col, row, y), thinner toward its end, vio of it in the deep colour"""
    pts = [P(*q) for q in pts]; n = len(pts) - 1
    vein = close(lambda fa, p, h: np.where(hsh(fl(angle(p) * 1.1 + 9), fl(p[:, 2] / 2.6 + 50), k) < vio, 2, 0) + (hsh(fl(angle(p) * 2 + 9), fl(p[:, 2] / 2 + 50), k + 1) > .8) * 1., rough.bark(vio, k))
    for i, (a, b) in enumerate(zip(pts, pts[1:])): s.rod(a, b, r0 + (r1 - r0) * (i + .5) / n, pal, base=0, mat=vein, g=980)


def entrance2(s, sealed=False, clean=False):
    """an older arch with an inner one, its finial worn; the corruption's roots at both feet, or their ash"""
    moss, vine = (OLD, DEAD) if clean else (MOSS, ROOT)
    ring(s, 14, TOPZ - ZS - .4, 4.8, (17, 40, 64, 90), -7.4, FRONT, OLD, 11, 1.5); pier(s, -14, -10.4, (0, 5.4, 11.4, 16.2, 21), -8, FRONT, OLD, 31, 1.6); pier(s, 10.4, 14, (0, 6, 11, 15.6, 21), -8, FRONT, OLD, 41, 2)
    s.box((-.2, -5, TOPZ - .1), (2.3, 1.8, 1.1), OLD, base=1.4, mat=hewn(82, 0), g=911)      # what is left of a finial
    for a, k in ((-1, 50), (1, 60)): slab(s, min(a * 10.4, a * 8), max(a * 10.4, a * 8), -8, FRONT - 1, 0, 20.4, OLD, base=2, mat=hewn(k, .5), g=970); s.beam((a * 9.1, -5.4, 19.4), (a * 5.4, -5.4, 25.6), 2.6, OLD, base=1.8, g=970, mat=hewn(k + 1, .3)); s.beam((a * 5.6, -5.4, 25.2), (0, -5.4, 29), 2.6, OLD, base=1.6, g=970, mat=hewn(k + 2, .3))
    down(s, OLD, ((7.9, 0, -7.4, 3.4), (6.8, 0, -13.2, 2.3), (5, .5, BACK, 1.2)), 2.7); [s.box((x, -2.4, .7), (w, 1.4, z), OLD, base=b, mat=tread(0), R=Rz(d), g=950) for x, w, z, b, d in ((-4.8, 2.9, 1, 3, 3), (.8, 2.7, .7, 3.6, -4), (5.9, 2.4, 1.1, 2.7, 5))]; mound(s, OLD, 3.2, 40)
    for c, r, y, h in ((13, 17.4, FRONT + .1, (.9, .5, 1.8)), (23.4, 7.6, -3.2, (.6, .4, .5)), (30.6, 39.2, -.5, (.9, .4, .6))): s.box(P(c, r, y), h, moss, base=2.6 if clean else .2, mat=close(lambda fa, p, h: np.zeros(len(p)), rough.moss), g=990)
    for a, r in ((-9.6, 14.3), (9.6, 14.3), (-9.6, 36.4), (9.6, 36.4)): s.ball(P(24 + a, r, FRONT + .2), (1.4, 1, 1.4), IRON, base=1.6, mat=close(lambda fa, p, h: np.where(p[:, 2] > .3, -.8, np.where(p[:, 2] < -.6, 1, 0)), rough.metal), g=991)
    for q in (((8.6, 40, -1.6), (8.4, 34.4, -2), (9.4, 29.4, -2.4), (11.6, 26, -2.4)), 2.1, .8, .3, 1), (((10.4, 39.6, -1.2), (11, 35.4, -1.8), (9.8, 31, -2)), 1.3, .7, .8, 2), (((9.6, 37.4, -1), (6.6, 38.6, -.6), (4.6, 40, -.2)), 1.5, .8, .8, 3), (((9.6, 37.6, -.4), (9.8, 41.6, .6)), 1.2, .8, .2, 4), \
            (((11, 38, -1), (13.8, 39.4, -.6), (18, 40.2, -.2)), 1.2, .7, .7, 5), (((13.4, 25.6, -2.4), (13.6, 22.6, -2.6)), .6, .5, .1, 6), (((38, 39, -1.6), (38.4, 34, -2), (37.4, 29.4, -2.4)), 2, .9, .4, 7), (((36.8, 38.6, -1.4), (36.8, 33.6, -2), (38.4, 30, -2.2)), 1.2, .7, .5, 8), \
            (((38, 37, -1), (40.8, 38.4, -.6), (43, 40.6, -.2)), 1.3, .7, .7, 9), (((38, 38, -.4), (38.4, 41.6, .6)), 1.1, .8, .5, 10), (((37.4, 38, -1), (34.6, 39.2, -.6), (32, 41.4, 0)), 1.2, .7, .6, 11): root(s, *q[:3], vine, *q[3:])
    if sealed: seal(s)


def seal(s):
    """four chains from the arch's rings to the seal: links of two bars, held together by the ones on edge between them"""
    c = np.array(P(24, 25.2, -2.6)); bar = close(lambda fa, p, h: np.zeros(len(p)), rough.link)
    for a, r in ((-9.4, 14.6), (9.4, 14.6), (-9.4, 36), (9.4, 36)):
        e = np.array(P(24 + a, r, -2.6)); d = c - e; L = np.linalg.norm(d); d /= L; q = np.array([d[2], 0, -d[0]]); R = Ry(math.degrees(math.atan2(d[0], d[2])))
        for t in (3.4, 8.6): [s.box(e + d * t + q * o, (.5, .5, 1.5), IRON, base=b, mat=bar, R=R, g=992) for o, b in ((-1.45, .2), (1.45, .9))]
        for t, w in ((6, 1.1), (10.8, 1)): s.box(e + d * t, (w, .6, 1.1), IRON, base=.4, mat=bar, R=R, g=992)
    hot = lambda fa, p, h: np.clip(np.hypot(p[:, 0], p[:, 1]) - 1.2, 0, 9) * 1.7; hot.dots = hot
    s.cyl(c, 3.1, .8, SEAL, base=.4, glow=True, R=Rx(90), mat=hot, g=993); s.ball(c + [0, .9, 0], (1.5, .7, 1.7), SEAL, base=0, glow=True, g=993)


def entrance2_sealed(s): entrance2(s, True)
def entrance2_open(s): entrance2(s)
def entrance2_clean(s): entrance2(s, clean=True)


# ---- the ash shrine
def weave(k): return close(lambda fa, p, h: np.where(hsh(fl(p[:, 0] + 40), fl((p[:, 1] - p[:, 2]) / 4 + 40), k) < .3, 1, 0) - (hsh(fl(p[:, 0] + 40), fl(p[:, 1] - p[:, 2] + 40), k + 1) > .92) * 1., rough.cloth(k))


def blocks(s, pal, base, q, cracks=0.):
    for i, (x, y, z, w, d, h, a, t) in enumerate(q): boulder(s, (x, y, z), (w, d, h), a, t, i + 1, pal, base, cracks)


SLABS = ((-7, -6.3, 2.2, 6.1, 4.2, 2.2, 18, 0), (-7.1, -6.6, 6.9, 6.3, 4.3, 2.3, 21, 1), (-7.6, -6.8, 6.7, 5, 4.9, 2.2, 12, -2), (-4.6, -5.2, 2.4, 4, 4, 2.3, 26, 2))      # the block on the left: two courses, its corner to the viewer
RIGHT = ((10.2, -10, 2.4, 2.8, 3.8, 2.4, -14, 0), (10.4, -10.6, 7, 2.9, 3.6, 2.5, -8, 5))


def shrine(s, pal, rag, base=3.4, cracks=0.):
    [rock(s, q[:3], q[3:6], q[6], q[7], 0, pal, base - .2, 20 + i, cracks=cracks, top=1.3) for i, q in enumerate(SLABS)]; blocks(s, pal, base, RIGHT + ((3.4, -10.4, 4, 4.6, 3.8, 4, -8, 0), (-3, -13.6, 7.8, 5.4, 3.2, 8, -5, -1), (-3.1, -13.6, 13.4, 4.9, 3, 2.6, -2, -2), (1.5, -14, 13.2, 1.2, 2.2, 3.2, -4, 3), (-3.5, -14.8, 17, 1.9, 1.5, 2.5, -4, -4)), cracks)
    skull(s, (-1.7, -11.6, 18.4), 0, 0, 4, 1.8, .82)
    # the cloth: over the block, down its front in folds, torn at the foot
    s.box((3, -8.7, 8.9), (4.4, 3.4, .45), rag, base=.2, mat=weave(1), g=720); s.box((-2.4, -7.9, 9.3), (2.2, 1.5, .4), rag, base=1, mat=weave(2), R=Rz(-14) @ Ry(2), g=720)
    for x, z, y, b in ((.5, 1, .2, 3.4), (1.5, .6, .7, .1), (2.5, 1.4, .3, 1.7), (3.5, 1, .6, .3), (4.5, .2, .7, .8), (5.5, 1.4, .4, 1.8), (6.5, 2.6, .7, 0), (7.4, 3.4, .2, 3.4)): s.box((x, -6 + y / 2, (9.3 + z) / 2), (.5, .5 + y / 2, (9.3 - z) / 2), rag, base=b, mat=weave(int(x * 3)), g=720)
    # the hollow for the fire: stones round a black floor
    s.cyl((7.6, -13, 11.6), 2.7, .4, pal, base=7, g=730)
    for x, y, h, a, k in ((7.6, -10.2, 1.2, 0, 1), (5.2, -11.6, 1.5, -50, 2), (10, -11.8, 1.6, 52, 3), (9.4, -14.6, 1.4, -32, 4), (5.9, -14.6, 1.3, 34, 5)): rock(s, (x, y, 10.2 + h), (2, 1, h), a, 0, 0, pal, base + .4, 40 + k, 730)


def flame(s, x, y, z, r, h, pal, base=0.): s.cone((x, y, z + h / 2), r, h / 2, pal, base=base, glow=True, mat=lambda fa, p, q: np.clip((p[:, 2] + q[2]) / 2 / q[2] * 3.4, 0, 3), g=740)


def ash_shrine(s):
    shrine(s, CRAG, CLOTH); flame(s, 7.4, -12.4, 12, 2.7, 6.2, FLAME); flame(s, 6, -13, 12, 1.6, 4, FLAME, 2); flame(s, 9.2, -13, 12, 1.5, 4.4, FLAME, 2.3); s.ball((7.5, -11.6, 12.6), (1.4, 1, 1.2), FLAME, base=0, glow=True, g=740)


def ash_shrine_cracked(s):
    shrine(s, RENT, GORE, 3.4, .75); s.ball((7.8, -11.8, 13.6), (1.2, 1.1, 1.6), EMBER, base=.3, glow=True, g=740); s.ball((6.5, -11.6, 12.9), (.8, .8, .7), EMBER, base=1.6, glow=True, g=740)


def ash_shrine_broken(s):
    """fallen in: the peak's stones lie low, the skull before them, the cloth flung out over the ground; cold"""
    o = (16, 30)
    blocks(s, RUIN, 3., ((-9.4, -11, 2, 3.3, 2.4, 2.1, 6, 0), (-9.2, -12, 5.4, 3.6, 2.4, 2.2, -14, 5), (-4.2, -9, 2, 3.6, 2.6, 2.2, -12, 0), (-4, -10, 5.6, 3.5, 2.6, 2.1, 5, -4), (10, -13.6, 2, 2.7, 2.6, 2.1, -14, 0), (10, -14, 5.1, 2.4, 2.2, 1.8, -8, 10),
        (3, -13, 2.4, 4.4, 2.7, 2.5, -8, 0), (-4.8, -16.6, 4.4, 2.9, 2, 4.4, 6, 6), (1.3, -16.6, 4.6, 1.5, 1.9, 5, -14, -8), (6.4, -16.6, 3.2, 2, 2, 3.4, 12, 7)), .3)
    skull(s, P(6.5, 26.6, -3.4, o), -10, 0, 5, 1.9, .86); bone(s, P(10.4, 29.2, -.8, o), P(11.8, 28.2, -1.8, o), .4, .4)
    for x, y, z, w, d, a, e, b, k in ((-1.6, -9.6, 7.7, 1.8, 1, 8, 6, .6, 1), (1.8, -11, 5.7, 2.4, 1.8, 14, 8, 0, 2), (3.2, -9.7, 3.3, 2.7, 2.5, 60, 4, .3, 3), (5, -7.4, 1.4, 3, 1.7, 26, 4, 0, 4), (8.2, -6.6, .5, 2.8, 1, 4, 3, .8, 5), (4.4, -5, .3, 1.4, .8, 0, 0, 1.6, 6), (10.6, -4.8, .3, 1.8, .7, 0, 0, 0, 7), (7.6, -4.2, .3, .9, .5, 0, 0, 1.8, 8)): s.box((x, y, z), (w, d, .3), CLOTH, base=b, mat=weave(k), R=Rz(10) @ Ry(e) @ Rx(a), g=720)
    for c, r, y in ((21.8, 13.7, -16.4), (24.4, 14.8, -14.4)): s.box(P(c, r, y, o), (.8, .8, .8), IRON, base=.6, R=Rz(20), g=708)


ALL = {"entrance": entrance, "entrance2_sealed": entrance2_sealed, "entrance2_open": entrance2_open, "entrance2_clean": entrance2_clean,
       "ash_shrine": ash_shrine, "ash_shrine_cracked": ash_shrine_cracked, "ash_shrine_broken": ash_shrine_broken}
