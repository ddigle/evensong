"""Chest (shut, open), magic circle and the dead player's sack as solids, after game/art/fable/stations/<key>_f01.png.

Model px X lies on the sprite's column ORIGIN x + X; the ground at Y = 0 on its lowest row's lower edge."""
import math, sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
import dots  # noqa: E402
from kit import Ramp, fl, hsh, angle  # noqa: E402

IRON = Ramp("7d7671", "77706c", "6c5d58", "534445", "322f39", "19100f")
BODY = Ramp("ae7344", "915c3e", "734430", "582e26", "3f221f", "19100f")
LID = Ramp("e99e4d", "d7804e", "bf5e3d", "734430", "582e26", "3f221f")
GOLD = Ramp("e8d3ab", "f5d972", "f6c567", "e99e4d", "cc8630", "8c521d", "3f221f", "19100f")
TAN = Ramp("d8bf96", "c7a482", "a08973", "827164", "534445", "3f221f")
MOSSY = Ramp("6a8f3c", "46692e", "2f4a22")
CLAY = Ramp("ae7344", "915c3e", "734430", "582e26", "3f221f")
ROLL = Ramp("d8bf96", "bf5e3d", "8e2a22", "582e26", "3f221f")
STONE = Ramp("a08973", "827164", "6c5d58", "534445", "322f39")
CHALK = Ramp("e8d3ab", "a08973", "827164", "6c5d58", "534445", "322f39")
EMBER, LEAFY, ICE = Ramp("f5d972", "e0861a", "c43a2c", "7a2a1c"), Ramp("b9c66a", "6a8f3c", "46692e", "2f4a22"), Ramp("d6e4e0", "8fb0b4", "5d7b82", "414e5e")
LINEN = Ramp("d8bf96", "d9b381", "bb905f", "916a45", "734430", "582e26", "3f221f")
SCARF = Ramp("bf5e3d", "8e2a22", "582e26", "3f221f")

M = -.5                                               # the chest's middle
BACK, FRONT, H = -15., -2.6, 12.                      # its box
ARCH = [(-2.4, 14), (-2.9, 16.6), (-5.2, 18.3), (-8.6, 19), (-12, 18.3), (-14.3, 16.6), (-14.8, 14)]      # the lid's section: (Y, Z)
BANDS = 9.5                                           # the iron bands' middles, left and right of M


def placed(c, f): c = np.array(c, float); return lambda fa, p, h: f(fa, p + c)      # a material that knows the model's own px
def span(s, a, b, pal, mat=lambda fa, q: 0 * q[:, 0], **k): a, b = np.array(a, float), np.array(b, float); c = (a + b) / 2; return s.box(c, np.abs(b - a) / 2, pal, mat=placed(c, mat), **k)
def by_band(x): return np.abs(np.abs(x) - BANDS)      # px from the nearer band's middle


def iron(k=0, rivets=False):
    """old iron: worn patches, a blue-black stain here and there"""
    def f(fa, q):
        u = np.where(fa == 0, q[:, 1], q[:, 0]); n = hsh(fl(u / 2 + 60), fl(q[:, 2] / 2 + 60), fl(q[:, 1] / 3 + 60), k); m = hsh(fl(u + 60), fl(q[:, 2] + 60), fl(q[:, 1] + 60), k + 3)
        r = np.where(m < .05, 1.1, np.where(n < .14, 1, np.where(n > .86, -1, 0))); return np.where((fl(q[:, 2]) % 6 == 1) & (fl(u) % 2 == 0), -1.6, r) if rivets else r
    return f


def rimmed(fa, q): n = hsh(fl(q[:, 0] / 2 + 60), fl(q[:, 1] / 2 + 60)); return np.where((fa != 2) & (q[:, 2] < 13), 2, np.where(fa == 2, np.where(q[:, 1] < -13, 3, 1), 0)) + np.where(n < .16, 1, np.where((n > .86) & (fa != 2), 1.6, 0))


def boards(fa, q):
    """the box: two boards high, dark under the rim, beside the irons and inside"""
    x, y, z = q[:, 0] - M, q[:, 1], q[:, 2]; u = fl(np.where(fa == 0, y, x) + 60); r = np.where(hsh(u // 2, fl(z), fa) < .07, 1, np.where(hsh(u // 4, fl(z), fa, 8) < .05, -.6, 0))
    r = np.where((fl(z) == 6) & (hsh(u // 2, fa) > .25), 1, r); r = np.where(z > 10, 2.4, r)
    if_front = (by_band(x) < 2) | (np.abs(x) > 15.5) | ((np.abs(x) > 14.4) & (z < 2)) | ((np.abs(x) < 3.5) & (z > 5)); r = np.where((fa != 0) & if_front, 2, r)
    inner = ((fa == 1) & (y < -4) & (y > BACK + .5)) | ((fa == 0) & (np.abs(x) < 17.9)) | (fa == 2); return np.where(inner, 9, r)


def box_(s):
    """the box itself, open at the top; the irons round it; the lock (18)"""
    x = 18.3; g = 40
    span(s, (M - x, BACK, 0), (M + x, FRONT, 8), BODY, boards, base=.9, g=g)
    for a, b in (((-x, FRONT - 1.2), (x, FRONT)), ((-x, BACK), (x, BACK + 1.2)), ((-x, BACK + 1.2), (1.2 - x, FRONT - 1.2)), ((x - 1.2, BACK + 1.2), (x, FRONT - 1.2))): span(s, (M + a[0], a[1], 8), (M + b[0], b[1], H), BODY, boards, base=.9, g=g)
    for a in (-1, 1):
        for y in (BACK, FRONT - 2): span(s, (M + a * 18.6, y - .3, 0), (M + a * 16.5, y + 2.3, H), IRON, iron(3 + a), base=1.9, g=g + 1)
        for y0, y1 in ((FRONT - .5, FRONT + 1), (BACK - .8, BACK + .5)): span(s, (M + a * BANDS - 1, y0, 0), (M + a * BANDS + 1, y1, H), IRON, iron(7 + a, True), base=1.9, g=g + 1)
        span(s, (M + a * 19.5, BACK + 1, H), (M + a * 18, FRONT - .4, H + 2), IRON, rimmed, base=0, g=g + 1)
    for y, w in ((BACK - .8, 2), (FRONT - .4, 1.4)): span(s, (M - 19.5, y, H), (M + 19.5, y + w, H + 2.1), IRON, rimmed, base=0, g=g + 1)
    pic = ("47774", "00111", "05772", "12722", "32223"); K = np.array([[int(c) for c in r] for r in pic])
    def lock(fa, p, h): return np.where(fa == 1, K[np.clip(fl((h[2] - p[:, 2]) / (2 * h[2]) * 5), 0, 4), np.clip(fl(p[:, 0] + h[0]), 0, 4)], np.where(fa == 2, 4, 3))
    s.box((M, -1.1, 9), (2.5, .8, 2.7), GOLD, base=-1, mat=lock, g=g + 2)


TONE = {False: (2.1, .6, .5), True: (.6, 0, .5)}         # by face, shut and raised: 0 the upright one, 1 the shoulder, 2 the top


def arch(s, x0, x1, out, thick, pal, mat, g, tone, inset=0.):
    """boards or an iron along the lid's section, their outer side `out` above it; mat(i) for the i-th face (6)"""
    for i, (a, b) in enumerate(zip(ARCH, ARCH[1:])):
        dy, dz = a[0] - b[0], a[1] - b[1]; L = math.hypot(dy, dz) / 2; t = math.atan2(dz, dy); q = out - thick / 2; j = inset * min(i, 5 - i, 2) * (1 if x0 + x1 < 0 else -1); X0, X1 = x0 + j, x1 + j
        s.box((M + (X0 + X1) / 2, (a[0] + b[0]) / 2 - math.sin(t) * q, (a[1] + b[1]) / 2 + math.cos(t) * q), ((X1 - X0) / 2, L + out * .3, thick / 2), pal, base=1 + tone[min(i, 5 - i)], mat=mat(i), R=Rx(math.degrees(t)), g=g)


def slat(i):
    k = min(i, 5 - i)
    def f(fa, p, h):
        x, v = p[:, 0], fl(h[1] + (p[:, 1] if i < 3 else -p[:, 1])); q = fl(x + 60); e = v == 0       # v: rows down from the board's upper edge
        n = hsh(q // 3, i); r = np.where((n < .08) & (i < 3) & (v == 2), 1, 0) if k else np.where(hsh(q // 2, v, i) < .12, 1, 0); r = np.where(e & (k > 0) & (i < 3), 3 - k, r)
        return np.where(fa == 2, np.where((by_band(x) < 2) | (np.abs(x) > 15.5), np.maximum(r, 2 + (by_band(x) < 2)), r), 2)
    return f


def worn_iron(k): return lambda i: lambda fa, p, h: iron(k + i)(fa, p + 30)


def lid(s, raised=False):
    g, t = 50, TONE[raised]; arch(s, -17.5, 17.5, 0, 1.2, LID, slat, g, t)
    for a in (-1, 1):
        arch(s, a * BANDS - 1, a * BANDS + 1, .7 if raised else 1, 1.6, IRON, worn_iron(9 + a), g + 1, t); arch(s, *sorted((a * 19.5, a * 17.2)), .6, 1.8, IRON, worn_iron(20 + a), g + 1, t, .6)
    for y0, y1, z0, z1 in ((-14.2, -3, 14.9 if raised else 14, 16.6), (-12, -5.2, 16.6, 18)): span(s, (M - 17.7, y0, z0), (M + 17.7, y1, z1), BODY, lambda fa, q: np.where(fa == 2, np.where(q[:, 1] > -5.4, 1.2, 0), (fl(q[:, 2]) == 16) * 1.), base=2, g=g)
    if raised:
        for y in (-3.2, -14.8): span(s, (M - 19.2, y, 13.9), (M + 19.2, y + 1.1, 15), IRON, iron(31), base=.4, g=g + 1)
        for a in (-1, 1): span(s, (M + a * 19.2, -13.7, 13.9), (M + a * 17.6, -3.2, 15), IRON, iron(33), base=1, g=g + 1)


def storage_chest(s):
    box_(s); lid(s); hasp = lambda fa, q: np.where(q[:, 2] < 12.4, 3, np.where(q[:, 2] < 13.4, 1, 0)); span(s, (M - 1.5, -1.8, 11.8), (M + 1.5, -1.3, 14.2), BODY, base=4, g=60); span(s, (M - .5, -1.7, 11.6), (M + .5, -.8, 14.4), GOLD, hasp, base=-.6, g=42)


def storage_chest_open(s):
    box_(s); span(s, (M - 2.5, -1.8, 11.8), (M + 2.5, -1.1, 13), GOLD, base=2.4, g=42)
    with at(s, 0, -15.4, 10, R=Rx(56)):
        with at(s, 0, 14.8, -14): lid(s, True)
    goods(s)


def goods(s):
    """a bale with a green strap on a box, a jar, a roll of red cloth, an iron pot, two sacks (13)"""
    cloth = lambda k: lambda fa, p, h: np.where(hsh(fl(p[:, 0] + 50), fl(p[:, 2] / 2 + 50), fl(p[:, 1] / 2 + 50), k) < .25, 1, 0) + (p[:, 2] < -h[2] * .3) * 1.
    s.box((-13, -9.4, 11.6), (3.1, 2.7, 3), TAN, base=.8, mat=cloth(1), g=70); s.box((-13, -9.4, 11.6), (1, 2.9, 3.2), MOSSY, base=.4, mat=cloth(2), g=71); s.box((-12.6, -5, 10.4), (3.2, 1.3, 2), TAN, base=2, mat=lambda fa, p, h: (fa != 2) * 1., g=72)
    s.cyl((-6.6, -10.6, 12.4), 1.9, 2.2, CLAY, base=1.4, mat=lambda fa, p, h: (fl(p[:, 2]) == 0) * 1.2, g=73); s.cyl((-6.6, -10.6, 14.8), 1.4, .4, CLAY, base=1, g=73)
    coil = lambda fa, p, h: np.where(fa == 2, np.where(fl(np.hypot(p[:, 0], p[:, 1]) + angle(p) / 6.3) % 2 == 1, -2, 1), (fl(p[:, 2] + 40) % 4 == 0) * 1.); s.rod((-4.4, -12.4, 12), (-4.4, -5.8, 13.2), 2.5, ROLL, base=1.8, mat=coil, g=74)
    rim = lambda fa, p, h: np.where(fa == 2, np.where(np.hypot(p[:, 0], p[:, 1]) > h[0] - 1, -1, 3), (fl(p[:, 2] + h[2]) % 3 == 0) * 1.5); s.cyl((5, -7.6, 11.6), 3, 2, IRON, base=2, mat=rim, g=75); s.beam((2.2, -7.6, 13.2), (2.2, -6, 11), 1, IRON, base=1, g=75)
    s.ball((11.2, -10.6, 12.8), (3.6, 2.6, 2.3), CLAY, base=1.2, mat=cloth(4), g=76); s.ball((11, -10.4, 15), (1.5, 1.2, .8), CLAY, base=.4, g=76); s.cyl((11, -10.4, 14.5), 1, .4, BODY, base=4, g=76)
    s.ball((10.8, -5.8, 11.4), (3.5, 2.2, 2.3), TAN, base=.4, mat=cloth(5), g=77); s.ball((14.6, -7, 11.2), (1.6, 1.6, 2), CLAY, base=2, mat=cloth(6), g=78)


# ---- the magic circle: an oval dais; the sprite shows a flat one
RX, RY, YC, TOP = 21., 11.3, -12.9, 5.4
GEMS = ((0, -18.8, EMBER), (-11, -8.6, LEAFY), (12, -8.6, ICE))


def sigil(fa, q, drawn=True):
    """the dais' top: worn stone, a groove, a thinner one in it, the pale triangle between the crystals (drawn: with it; in fine dots it is dots.cut's)"""
    x, y = q[:, 0], q[:, 1] - YC; n = hsh(fl(x / 3 + 60), fl(y / 2 + 60)); m = hsh(fl(x + 60), fl(y + 60), 5); r = np.where(n < .2 - y * .025, 1, 2.) + np.where(m < .05, 1, 0)
    a, b = np.hypot(x / 15.6, y / 8.7), np.hypot(x / 10.4, y / 6); r = np.where(np.abs(a - 1) < .06, 4, r); r = np.where((np.abs(b - 1) < .085) & (hsh(fl(angle(np.stack([x / RX, y / RY], 1)) * 2.2 + 9)) > .3), 3.4, r)
    tri = np.array([(g[0], g[1] - YC) for g in GEMS]); d = np.full(len(x), 1e9)
    for i in range(3):
        (ax, ay), (bx, by) = tri[i], tri[(i + 1) % 3]; t = np.clip(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1); d = np.minimum(d, np.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)))
    return np.where(fa == 2, np.where((d < .95) & drawn, 0, r), 4)


def magic_circle(s):
    """a ring of hewn blocks round a slab laid in strips (one drawing runs over them), and the crystals in their sockets (32 + 10 + 9)"""
    X = [-20.6, -19, -12.5, -5.5, 1.5, 8.5, 15.5, 20.6]; rim = lambda x, b: (x, YC + b * RY * math.sqrt(max(0, 1 - (x / RX) ** 2))); P = [rim(x, 1) for x in X] + [rim(x, -1) for x in X[::-1]]
    def hewn(k, cap): return lambda fa, p, h: np.where(p[:, 0] > h[0] - 1, 1 if cap else 2, np.where(hsh(fl(p[:, 0] / 2 + 60), fl(p[:, 2] / 1.5 + 60), k) < .11, .8, 0) + ((fa == 1) & (p[:, 2] > h[2] - 1)) * (0. if cap else 1.) + ((fa == 1) & cap) * .8)
    for i, (a, b) in enumerate(zip(P, P[1:] + P[:1])):
        dx, dy = b[0] - a[0], b[1] - a[1]; L = math.hypot(dx, dy); top = TOP + .1 + .04 * (i % 2); R = Rz(math.degrees(math.atan2(dy, dx))); mid = (np.array(a) + b) / 2; n = np.array([dy, -dx]) / L; n = n * (1 if np.dot(n, mid - (0, YC)) > 0 else -1)
        for z0, z1, w, inn, cap in ((0, 4.2, 1.6, .3, False), (4.2, top, .9, 0, True)): s.box((*(mid - n * (inn + w)), (z0 + z1) / 2), (L / 2 + .1, w, (z1 - z0) / 2), STONE, base=1 if cap else 1.7, mat=hewn(i + 20 * cap, cap), R=R, g=80)
    E = [-10.6, -9.6, -8, -6, -4, 0, 4, 6, 8, 9.6, 10.6]
    for a, b in zip(E, E[1:]): w = (RX - .8) * math.sqrt(1 - (max(abs(a), abs(b)) / (RY + .1)) ** 2); span(s, (-round(w), YC + a, 4), (round(w), YC + b, TOP), CHALK, sigil, base=0, g=80); s.o[-1]["fine"] = dots.cut(placed(s.o[-1]["c"], lambda fa, q: sigil(fa, q, False)), [g[:2] for g in GEMS])
    s.box((0, YC, TOP + .02), (14, 7, .02), CHALK, glow=4., g=80); s.o[-1].update(fine=dots.glows([g[:2] for g in GEMS], dots.HUES), only=True)
    for x, y, pal in GEMS:
        cut = lambda fa, p, h: np.where(fl((angle(p) + math.pi) / math.pi * 3) % 2 == 0, -.5, .5) + np.where(p[:, 2] < -h[2] * .3, 1, 0)
        s.cyl((x, y, TOP + .1), 1.9, .12, STONE, base=4, g=81); s.cyl((x, y, TOP + 1.7), 1.45, 1.7, pal, base=1, mat=cut, g=82); s.cone((x, y, TOP + 4.1), 1.45, .7, pal, base=.3, g=82)


# ---- the sack
def sack(s):
    """a full linen sack, slumped, its mouth gathered over a checked red cloth"""
    crease = lambda p, z, k: (hsh(fl((angle(p) + 4 + np.sin(z * .5 + k) * .1) * 3.2), k) < .4) * (hsh(fl((angle(p) + 4) * 3.2), k + 3) * 5 + 3 < z) * .9      # drawn together up to the neck
    def linen(k, z0=0.): return lambda fa, p, h: (lambda z, n: np.where(z < 1.6, 1.4, np.where(z < 4 + n * 1.4, .7, 0)) + np.where(n < .1, 1, np.where(n > .93, -1, 0)) + crease(p, z, k))(p[:, 2] + z0, hsh(fl((angle(p) + 4) * 3), fl(p[:, 2] / 2 + 60), k))
    y = -7.1; s.ball((0, y, 2.9), (7.4, 5.4, 5.2), LINEN, base=.8, mat=linen(1, 2.9), g=1); s.ball((-.3, y, 6.4), (5, 4.1, 4.2), LINEN, base=.8, mat=linen(2, 6.4), g=1)
    s.ball((0, y + .4, .3), (8, 5, 2.4), LINEN, base=1, mat=linen(3, .3), g=1); [s.ball((a * 6.3, y + 2.2, .8), (1.9, 1.7, 1.2), LINEN, base=2.4, mat=linen(4, 1.6), g=1) for a in (-1, 1)]
    s.cyl((-.2, y, 10.3), 2.4, 1, SCARF, base=1, mat=check, g=2)
    fold = lambda fa, p, h: (fl((angle(p) + 4) * 2.6) % 2 == 0) * 1.2 + (p[:, 2] < 0) * .6; s.cone((-.4, y, 11.1), 4, 2.4, LINEN, base=1, mat=fold, R=Rx(180), g=3)
    with at(s, -.4, y, 12.6, R=Rx(9) @ Ry(-5)):          # the gathered mouth, open a little toward the viewer
        s.ball((0, 0, 0), (4.4, 3.9, 1.5), LINEN, base=.8, mat=fold, g=3); s.cyl((.1, -.1, 1.1), 2.7, .4, LINEN, base=5, mat=lambda fa, p, h: (np.hypot(p[:, 0], p[:, 1]) < 1.6) * 1., g=3)
        for x, y_, w in ((-2.7, 1.7, 1.9), (1.2, 2.5, 2), (3, -1, 1.7), (-1, -2.6, 1.9)): s.ball((x, y_, .3), (w, w * .8, 1.3), LINEN, base=.8 if y_ > 0 else 2, mat=fold, g=3)
    s.ball((2.6, y + 2.4, 10.3), (1.3, 1.2, 1.2), SCARF, base=1.2, mat=check, g=4); s.beam((2.8, y + 2.8, 10), (4.6, y + 4.2, 6.8), 2.2, SCARF, base=.8, mat=check, g=4); s.beam((2, y + 3, 9.8), (1.3, y + 4.6, 6), 1.8, SCARF, base=1.2, mat=check, g=4)


def check(fa, p, h): u = np.where(fa == 0, p[:, 1], p[:, 0]); u = np.where(h[2] < 1.1, angle(p) * h[0], u); return np.where((fl(u + 60) + fl(p[:, 2] + 60)) % 2 == 0, 0, np.where(hsh(fl(u + 60), fl(p[:, 2] + 60)) < .4, -1, 2))


ALL = {"storage_chest": storage_chest, "storage_chest_open": storage_chest_open, "magic_circle": magic_circle, "sack": sack}
ORIGIN = {"storage_chest": (24, 46), "storage_chest_open": (24, 46), "magic_circle": (24, 46), "sack": (12, 21)}
