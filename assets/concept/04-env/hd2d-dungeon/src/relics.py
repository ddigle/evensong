"""What lies on the first dungeon's floor and in its walls' faces: stones, bones, shards; what the niches hold, the cloth.

After game/art/fable/dungeon1/decor_floor_f01.png (16x16 each) and decor_face_f01.png (16x24 each). The things on the floor lie round 0, 0 and are at most
REACH px from it: the game turns each by its place. Those in a face hang on column 8 + X; the face is at Y = 0 (its rock behind it), its foot at Z = 0:
row r of the picture is z(r) high. The niches fallen in are not here: the game makes them out of the wall's own picture (Cave3D).
"""
import sys
from pathlib import Path
SRC = Path(__file__).resolve().parents[2]; sys.path.insert(0, str(SRC / "oak-village/src")); sys.path.append(str(SRC / "hd2d-props/src"))
from ray import *  # noqa: E402
from kit import Ramp, fl, hsh  # noqa: E402
from gather import crag, rock  # noqa: E402
import shrine  # noqa: E402

REACH = 8
FACE_PX = 21            # rows of a face that stand (Cave3D.RISE); those under them are its shadow on the floor
BONE = Ramp("cfc6a4", "beb695", "beae8d", "b39c7d", "a28964", "856448", "664e3b", "453832", "2c211a")
PEBBLE = Ramp("9d7d60", "8c6e4d", "826a51", "755a44", "624d3f", "503f34", "3f3028")
CLAYEY = Ramp("a88468", "98775c", "8f6a54", "806049", "664e3b", "503f34", "3f3028")
ROCK = Ramp("94806a", "85725b", "76604d", "6a5744", "5a493e", "4a3a2e", "3c332b")
RUBBLE = Ramp("8a6d56", "76604d", "6a544a", "5a4433", "4a3a2e", "3f3028", "2c2019")
ASH = Ramp("9d9a92", "8f8c84", "7e7269", "716254", "5f5147", "4f453e", "38302a")
CLAY = Ramp("b06c49", "996041", "8f5a3b", "7f513a", "6c3e2a", "5d3e2a", "402b1f")
HORN = Ramp("a28964", "856448", "6d533b", "554331", "453832", "2c211a")
FRAME = Ramp("c6a67c", "b3946a", "9d8059", "86694a", "6c543b", "54402d", "3a2a1e")
PIT = Ramp("4a3626", "3a2a1e", "2e2018", "241811", "1a100b", "120b08")
IRON = Ramp("7a776d", "66635a", "4c4942", "34312d", "221f1c")
RAG = Ramp("9a2821", "86201c", "781c19", "6b1817", "4a1010", "2e0a0a", "1d0a08")
z = lambda r: (FACE_PX - r) / BMID


def old(seed=0):
    """bone long in the earth: browner to the ground, pitted"""
    def f(fa, p, h): n = hsh(fl(p[:, 0] / 1.3 + 90), fl(p[:, 1] / 1.3 + 90), fl(p[:, 2] / 1.3 + 90) + seed); return np.where(n < .16, 1.3, np.where(n > .84, -.8, 0))
    return f


def bone(s, a, b, r=.8, knob=1.3, base=2.6, seed=0, two=True):
    """a long bone, two knobs at each end (5)"""
    g = len(s.o) + 500; a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); w = np.array([-d[1], d[0], 0]) * knob * .62; s.rod(a, b, r, BONE, base=base, mat=old(seed), g=g)
    for q in (a, b):
        for e in ((-1, 1) if two else (0,)): s.ball(q + w * e, (knob * .82,) * 3 if two else (knob,) * 3, BONE, base=base - .7, mat=old(seed + 1), g=g)


def splinter(s, x, y, d, n, r=.55, up=0., base=2.6, z0=None):
    """a small bone or a piece of one, lying at angle d"""
    c, q = math.cos(math.radians(d)), math.sin(math.radians(d)); h = r if z0 is None else z0; s.rod((x - c * n / 2, y - q * n / 2, h), (x + c * n / 2, y + q * n / 2, h + up), r, BONE, base=base, mat=old(int(x * 7 + y * 3) + 40))


def head(s, x, y, zz, r, d=0, tilt=0, back=0, seed=0, base=2.2):
    """a man's skull that looks out along Y: crown, cheeks, sockets, nose, teeth (6)"""
    turn = Rz(d) @ Ry(tilt) @ Rx(back); at_ = lambda *q: np.array([x, y, zz]) + turn @ (np.array(q) * r); g = len(s.o) + 500
    s.ball(at_(0, -.12, .16), (r, r * 1.04, r * .86), BONE, base=base, mat=old(seed), R=turn, g=g); s.box(at_(0, .55, -.62), (r * .56, r * .34, r * .34), BONE, base=base + .9, mat=shrine.teeth, R=turn, g=g)
    for a in (-1, 1): s.ball(at_(a * .42, .74, .06), (r * .29, r * .3, r * .27), PIT, base=3.4, R=turn, g=g)
    s.ball(at_(0, .9, -.24), (r * .13, r * .14, r * .16), PIT, base=2.6, R=turn, g=g)


# --- on the floor ---------------------------------------------------------------------------------------------------------------------------

def pebbles(s):
    for k, (x, y, r) in enumerate(((-3.4, .4, 2.3), (2.6, -2.6, 1.9), (2.8, 3.6, 1.9))): crag(s, (x, y, r * .45), (r, r * .9, r * .78), PEBBLE, rock(k + 11, foot=1.2), 1.8, k + 11, 4, 0, k=.9, g=k * 3 + 1, core=.96)


def flags(s):
    """flat red-brown stones and their chips"""
    for k, (x, y, a, b, h) in enumerate(((-3, -4.2, 3.3, 2.3, 1.5), (3.6, -2.2, 3.4, 2.9, 2), (-3.6, 2.6, 3.4, 2.7, 1.8), (2.6, 4.6, 2, 1.5, 1.2), (6.4, 2.6, .9, .8, .7))): crag(s, (x, y, h * .4), (a, b, h), CLAYEY, rock(k + 21, 1., 1.2), 1.6, k + 21, 5 if a > 1 else 0, 0, k=.88, g=k * 3 + 1, core=.95)


def boulders(s):
    crag(s, (-2.4, -2, 1.9), (4.7, 4.2, 3.9), ROCK, rock(31), 1.8, 31, 5, 4, k=.88, core=.94); crag(s, (4.1, 2.2, 1.6), (3.3, 2.9, 2.5), ROCK, rock(33), 1.2, 33, 5, 3, k=.88, g=4, core=.94); crag(s, (-1.6, 5, .5), (1.6, 1.3, 1.1), ROCK, rock(34), 2.6, 34, 0, 0, g=8)


def rubble(s):
    for k, (x, y, r, h) in enumerate(((-1.4, -1.6, 3.2, 3.6), (3.6, -.6, 2.9, 2.8), (-4.6, .8, 2.3, 1.9), (.8, 2.6, 2.6, 2.1), (4.9, 3.2, 1.7, 1.3), (-3.6, 4, 1.4, 1.1))): crag(s, (x, y, h * .4), (r, r * .85, h), RUBBLE, rock(k + 41), 1.9, k + 41, 5 if r > 2 else 3, 3 if r > 2.8 else 0, k=.88, g=k * 3 + 1, core=.94)
    splinter(s, -6, -2.4, 40, 2.4); splinter(s, -1.6, 5.4, -20, 2.6)


def grey(seed):
    def f(fa, p, h): n = hsh(fl(p[:, 0] / 1.2 + 90), fl(p[:, 1] / 1.2 + 90), fl(p[:, 2] + 90) + seed); return np.where(n > .8, -1.2, np.where(n < .24, 1.4, 0)) + np.clip(.5 - p[:, 2] / h[2], 0, 1) * 1.6
    return f


def ashes(s):
    s.ball((0, .4, 0), (6.9, 5.4, 2.5), ASH, base=2, mat=grey(1), g=1); s.ball((-1.2, -.4, .8), (4.2, 3.6, 3), ASH, base=1.7, mat=grey(2), g=1); s.ball((2.8, .6, .4), (3, 2.6, 2.2), ASH, base=2.2, mat=grey(3), g=1)
    s.rod((2, -.6, 1.6), (5, -2.4, 6), .7, BONE, base=2.8, mat=old(3)); s.ball((5, -2.4, 6), (1, 1, .9), BONE, base=2, mat=old(4)); splinter(s, -3.6, 1.4, 30, 3, .5, .8, z0=2); splinter(s, 1.2, 3.4, -24, 2.8, .5, .3, z0=1.7); splinter(s, -4.4, -2.4, 70, 2.4, .5, 1.6, z0=1.8)


def thigh(s): bone(s, (-4.2, 3.9, 1.1), (4.2, -3.9, 1.1), .95, 1.75, 2.8, 5)


def fingers(s):
    for x, y, d, n in ((-1.2, -5, 35, 3.6), (1.7, -2, -40, 4), (-4.4, -1.4, 20, 3), (5.4, 1, 80, 3.8), (-3, 4, -42, 4.4), (3.4, 5.2, 24, 2.6)): c, q = math.cos(math.radians(d)) * n / 2, math.sin(math.radians(d)) * n / 2; bone(s, (x - c, y - q, .7), (x + c, y + q, .7), .5, .78, 2, int(n * 9), False)


def spine(s):
    """a back with its ribs"""
    a, b = np.array([-4.6, 5, 0]), np.array([4.4, -5, 0]); d = (b - a) / np.linalg.norm(b - a); w = np.array([-d[1], d[0], 0])
    for k in range(7): q = a + (b - a) * k / 6; s.ball(q + (0, 0, 1.5), (1.15, 1.15, 1.25), BONE, base=1.6 + k % 2 * .6, mat=old(k), g=k)
    s.rod(a + (0, 0, 1.1), b + (0, 0, 1.1), .6, BONE, base=5, g=20)
    for k in range(1, 6):
        for e in (-1, 1):
            q = a + (b - a) * k / 6 + (0, 0, 1.5); n = 3.1 - abs(k - 3) * .4; m = q + w * e * n * .6 + (0, 0, 1.1); s.rod(q, m, .5, BONE, base=2.8, mat=old(k + 9), g=30 + k); s.rod(m, q + w * e * n - d * .8 + (0, 0, -1.1), .5, BONE, base=3.6, mat=old(k + 19), g=30 + k)


def jaw(s):
    q = [(-5.4, -4, 3), (-5, .4, 1.4), (-2.8, 3.6, 1.2), (0, 4.6, 1.2), (2.8, 3.6, 1.2), (5, .4, 1.4), (5.4, -4, 3)]
    for k in range(6): s.beam(q[k], q[k + 1], 2.1, BONE, base=3.3, mat=old(k), g=1)
    for k in (0, 6): s.ball(q[k], (1.3, 1.2, 1.3), BONE, base=2, mat=old(k), g=1)
    for k in range(9): t = math.pi * (k + 1) / 10; s.box((-4.3 * math.cos(t), .1 + 4 * math.sin(t), 2.7), (.5, .5, .8), BONE, base=1.6 + (k * 5 % 3) * .5, g=2 + k) if k not in (2, 6) else None


def shards(s):
    """a burial urn: its foot and belly still stand, the rest lies round it"""
    def glaze(seed): return lambda fa, p, h: np.where(hsh(fl(p[:, 0] / 1.6 + 90), fl(p[:, 2] / 1.4 + 90) + seed) < .25, 1.2, 0) + (fl(p[:, 2] + 40) % 4 == 0) * .9
    s.cyl((-2.4, -1.4, .6), 1.8, .6, CLAY, base=3.4, g=1); s.ball((-2.4, -1.4, 3), (3.3, 3, 2.7), CLAY, base=1.5, mat=glaze(1), g=1); s.ball((-2.2, -1.2, 4.5), (2.6, 2.3, 1.4), PIT, base=2.4, g=2)
    for k in range(5): t = math.radians(150 + k * 42); s.box((-2.4 + 2.7 * math.cos(t), -1.4 + 2.4 * math.sin(t), 4.8 + (k * 3 % 4) * .5), (.45, 1.15, 1.3 + (k * 3 % 4) * .3), CLAY, base=1.4, mat=glaze(k), R=Rz(math.degrees(t)), g=1)
    for k, (x, y, a, b, d, t) in enumerate(((4.4, -.6, 1.7, 2.3, 20, 24), (4.4, 4, 1.9, 1.3, -30, -10), (-3.6, 4.4, 1.7, 1.2, 14, 12), (.6, 4.6, 1, .8, 50, 0))): s.box((x, y, .6 + abs(t) * .035), (a, b, .5), CLAY, base=1.6 + k % 2 * .8, mat=glaze(k + 9), R=Rz(d) @ Ry(t), g=10 + k)


def ossuary(s):
    """a heap of bones, a skull on it"""
    s.ball((0, -.4, .4), (5, 4, 2.4), BONE, base=5, mat=shrine.marrow, g=1); head(s, 1.6, .6, 4.2, 3.2, 14, 8, -8, 2, 1.6)
    for k, (a, b) in enumerate((((-6, 4.4, 1), (.6, 3.2, 1.6)), ((-5.6, -3.4, 1.2), (-1, .8, 3.2)), ((3.4, 4.6, 1), (6.4, .2, 1.2)), ((-3, -4.8, 1.2), (4.4, -4.6, 1.4)))): bone(s, a, b, .65, 1.05, 2.6, k)
    splinter(s, -4.4, 1.4, 70, 3, .5, .8, z0=1.8)


def beast(s):
    """a horned skull on the ground, one horn up"""
    with at(s, .2, .6, 2.9, R=Rx(12) @ Ry(-7)):
        s.ball((0, -1.4, .4), (3.4, 3.2, 2.8), BONE, base=1.6, mat=old(1), g=1); s.beam((0, .4, -.1), (0, 5, -1.7), 3.5, BONE, base=2, mat=old(2), g=1); s.box((0, 5, -1.9), (1.4, 1, .9), BONE, base=2.8, mat=shrine.teeth, g=1)
        for a in (-1, 1): s.ball((a * 1.9, 1.3, .5), (.9, 1.05, .9), PIT, base=3.2, g=1); s.ball((a * .7, 5.7, -1.2), (.4, .5, .4), PIT, base=3, g=1)
        for a, q in ((1, ((2.6, -1.8, 1), (5, -2.2, 1.8), (6.2, -2, 4), (5.8, -1.6, 6.2))), (-1, ((-2.6, -1.8, 1), (-4.8, -2.2, 1.5), (-5.8, -2, 3.2)))):
            for k in range(len(q) - 1): s.rod(q[k], q[k + 1], (1.15, .95, .6)[k], HORN, base=(1.4, 2, 2.8)[k], g=5 + a)


# --- in the walls' faces --------------------------------------------------------------------------------------------------------------------

DEEP = 6.5              # how far a niche goes into the rock (the rock there is more than 17 px thick)


def worn(seed=0):
    def f(fa, p, h): n = hsh(fl(p[:, 0] / 1.6 + 90), fl(p[:, 2] / 1.6 + 90), fa + seed); return np.where(n < .2, 1.1, np.where(n > .84, -.8, 0))
    return f


def hollow(s, x0, x1, r0, r1):
    """the inside of a hole in the face: columns x0 .. x1 (from the middle), rows r0 .. r1"""
    mid, w, lo, hi = (x0 + x1) / 2, (x1 - x0) / 2, z(r1), z(r0); c, h = (lo + hi) / 2, (hi - lo) / 2; soot = lambda fa, p, hh: np.where(hsh(fl(p[:, 0] / 2 + 90), fl(p[:, 1] / 2 + 90), fl(p[:, 2] / 2 + 90)) < .25, .9, 0)
    s.box((mid, -DEEP - .5, c), (w + 1, .5, h + 1), PIT, base=3, mat=soot, g=1); s.box((mid, -DEEP / 2 - .1, lo - .6), (w + 1, DEEP / 2, .5), PIT, base=.6, mat=soot, g=1); s.box((mid, -DEEP / 2 - .1, hi + .5), (w + 1, DEEP / 2, .5), PIT, base=4, g=1)
    for x in (x0 - .5, x1 + .5): s.box((x, -DEEP / 2 - .1, c), (.5, DEEP / 2, h), PIT, base=1.6, mat=soot, g=1)


def slab(s, c0, c1, r0, r1, base=1.4, out=.9, seed=0, back=1.):
    """a dressed stone over columns c0 .. c1 and rows r0 .. r1 of the picture, `out` px before the face (two that overlap differ in it, or they flicker)"""
    s.box(((c0 + c1) / 2 - 8, (out - back) / 2, (z(r0) + z(r1)) / 2), ((c1 - c0) / 2, (out + back) / 2, (z(r0) - z(r1)) / 2), FRAME, base=base, mat=worn(seed), g=100)


def arch(s, seed=0):
    hollow(s, -5, 5, 3, 17); slab(s, 2, 3, 4, 17, 1.6, seed=seed); slab(s, 13, 14, 4, 17, 4, seed=seed + 1); slab(s, 4, 12, 2, 3, 1.1, seed=seed + 2)
    for a in (0, 1): slab(s, *((3, 5) if a == 0 else (11, 13)), 2.6, 4, 1.6 + a, 1.05, seed + 3 + a); slab(s, *((2.6, 4) if a == 0 else (12, 13.4)), 3.5, 5, 1.8 + a * 1.4, 1.2, seed + 5 + a)
    slab(s, 1, 15, 17, 18, 1, 2.2, seed + 7); slab(s, 2, 14, 18, 19, 4.6, 1.2, seed + 8)


def niche_skull(s): arch(s); head(s, -.2, -2.6, z(17) + 2.7, 3.1, 4, 0, -4, 3, 1); bone(s, (-3.8, -1, z(17) + .8), (3.8, -1.4, z(17) + .8), .6, 1, 2.6, 3)


def niche_skulls(s):
    arch(s, 10); f = z(17)
    for x, y, h, r, d, k in ((-3, -2.4, 2, 2.1, 14, 1), (2.6, -2, 2, 2.1, -10, 2), (-.4, -3.8, 2.2, 2.1, 2, 3), (-1.6, -3.4, 5.4, 2, -8, 4), (2.2, -3.6, 5, 1.9, 16, 5)): head(s, x, y, f + h, r, d, 0, 0, k, 1.2)


def niche_empty(s):
    arch(s, 20); f = z(17)
    for k, (x, y, r, h) in enumerate(((2.2, -3, 2.3, 2.6), (-1.6, -2.4, 2, 1.7), (-3.6, -3.6, 1.3, 1.1), (3.6, -1, 1, .9))): crag(s, (x, y, f + h * .4), (r, r * .85, h), RUBBLE, rock(k + 61), 1.8, k + 61, 4, 0, k=.9, g=200 + k * 3, core=.95)


def dead(s, f, a=1, seed=0):
    """one laid on a shelf, his head at side -a (left for 1)"""
    head(s, -3.7 * a, -2.6, f + 1.7, 1.75, 10 * a, 0, 0, seed, 1.2); s.rod((-1.8 * a, -3, f + .9), (4.6 * a, -3, f + .8), .6, BONE, base=4, mat=old(seed), g=300)
    for k in range(4): x = (-1.2 + k * 1.1) * a; s.rod((x, -4.4, f + .5), (x, -2.8, f + 2.2 - k * .2), .42, BONE, base=2.2, g=301 + k); s.rod((x, -2.8, f + 2.2 - k * .2), (x, -1.4, f + .5), .42, BONE, base=2.4, g=301 + k)
    bone(s, (2.6 * a, -2, f + .6), (5 * a, -1.6, f + .6), .45, .7, 2.4, seed, False)


def niche_shelves(s):
    hollow(s, -6, 6, 3, 18); slab(s, 1, 15, 2, 3, 1.1, seed=31); slab(s, 1, 2, 3, 18, 1.6, .8, 32); slab(s, 14, 15, 3, 18, 4, .8, 33); slab(s, 1, 15, 9, 10, 1, 1.6, 34, DEEP); slab(s, 2, 14, 10, 11, 4.4, .6, 35, DEEP); slab(s, 1, 15, 11, 12, 1.3, 1.05, 36, DEEP); slab(s, 1, 15, 18, 19, 1, 1.6, 37)
    dead(s, z(9), 1, 5); dead(s, z(18), -1, 6)


# how far down each column of the cloth goes (row), and its fold: how far out, how dark
WHOLE = {2: (13, .5, 4.4), 3: (15, .9, 3.2), 4: (15.6, 1.6, 1.4), 5: (14.4, 1.9, .8), 6: (13.4, 1.4, 2.4), 7: (14.6, .9, 3.6), 8: (16, 1.7, 1.2), 9: (17.6, 2.1, .4), 10: (18, 1.6, 1.8), 11: (16.4, 1, 3.4), 12: (15, 1.7, 1.6), 13: (13.6, .7, 4)}
TORN = {2: (7, .5, 4.2), 3: (8.2, .9, 2.4), 4: (6.8, 1.5, 1.2), 5: (5.6, 1.1, 2.6), 6: (4.4, .6, 4), 11: (4.4, .6, 3.6), 12: (5.6, 1.3, 1.4), 13: (6.8, .8, 3)}


def hung(s, cols):
    s.rod((-6.6, .9, z(1.6)), (6.6, .9, z(1.6)), .62, IRON, base=1.6, g=1)
    for x in (-5.6, 5.6): s.box((x, .3, z(1.6)), (.6, .9, .8), IRON, base=.8, g=2); s.ball((x * 1.18, .9, z(1.6)), (.95, .95, .95), IRON, base=.6, g=2)
    thread = lambda k: lambda fa, p, h: (hsh(fl(p[:, 2] / 2 + 90), fa * 0 + k) < .25) * .8 + (p[:, 2] < 1 - h[2]) * 1.4
    for c, (r, y, b) in cols.items():
        top, mid, low = z(2), z((2 + r) / 2), z(r); s.box((c - 7.5, y * .4 + .2, (top + mid) / 2), (.56, .35 + y * .15, (top - mid) / 2), RAG, base=b, mat=thread(c), g=3); s.box((c - 7.5, y * .7 + .2, (mid + low) / 2), (.56, .35 + y * .25, (mid - low) / 2 + .1), RAG, base=b, mat=thread(c + 20), g=3)


def cloth(s): hung(s, WHOLE)
def cloth_torn(s): hung(s, TORN)


def smaller(f, k):
    def g(s):
        f(s)
        for o in s.o: o["c"], o["h"], o["q"] = o["c"] * k, o["h"] * k, o["q"] * k
    return g


SIZE = dict(flags=.97, fingers=.97, ossuary=.92)            # to stay within REACH
FLOOR = [pebbles, flags, boulders, rubble, ashes, thigh, fingers, spine, jaw, shards, ossuary, beast]        # in the order of the sheet's pictures
FACE = [niche_skull, niche_skulls, niche_empty, niche_shelves, cloth, cloth_torn]
ALL = {f"relic_{f.__name__}": smaller(f, SIZE.get(f.__name__, 1)) for f in FLOOR} | {f"face_{f.__name__}": f for f in FACE}
