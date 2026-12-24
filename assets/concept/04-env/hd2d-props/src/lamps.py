"""The lamps the player places and the dungeon's wall torch as solids, after game/art/fable/stations/lantern_post_f01.png and
game/art/fable/dungeon1/{floor,wall}_torch_f01.png. No fire here: FLAMES are the places its sprites stand on.

wall_torch is a relief: the wall's face is Y = -1, everything lies between it and Y = +6; Y = 0 is its origin's plane, as the ways out have it."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, fl, hsh, angle  # noqa: E402

SAND = Ramp("c7a482", "a08973", "827164", "6c5d58", "534445", "3f221f")           # the post's stone foot
CAP = Ramp("a08973", "827164", "6c5d58", "534445", "3f221f", "19100f")            # the lamp house's old iron
RUST = Ramp("734430", "582e26", "3f221f", "19100f")
POST = Ramp("ae7344", "915c3e", "8a4032", "734430", "582e26", "3f221f")
PANE = Ramp("f5d972", "f6c567", "d8a943", glow=True)
ROCK = Ramp("baada1", "978d83", "817c7b", "60544c", "423b38", "242424")
POLE = Ramp("915c3e", "7e4930", "643726", "532e1e", "331e19", "090807")
RAG = Ramp("d9b582", "caa176", "b6875b", "916554", "604234", "331e19", "090807")
WRAP = Ramp("cdaf7b", "a07f5f", "6a5342", "3a2419", "160d09")
SHAFT = Ramp("8a5632", "6b3f2c", "4a2b1d", "3a2419", "160d09")
IRON = Ramp("7a776d", "4f4d47", "34312d", "160d09")
FLAMES = {"floor_torch": (0, -2.6, 14.4), "wall_torch": (0, 3.2, 19.7)}            # the foot of the flame, on the charred head


def side(fa, p, h):
    """whole px along a face, px down from its top, its width"""
    u = np.where(fa == 0, p[:, 1], p[:, 0]); hu = np.where(fa == 0, h[1], h[0]); return fl(u + hu), fl(h[2] - p[:, 2]), fl(2 * hu + .01)


def slab(k=0, lip=-1., low=0.):
    """dressed stone or beaten iron: a rubbed upper rim, blotches of two px, the lower rim darker by low"""
    def f(fa, p, h):
        u, d, w = side(fa, p, h); n = hsh(fl(p[:, 0] / 2 + 40), fl(np.where(fa == 2, p[:, 1], p[:, 2]) / 2 + 40), fa + k); r = np.where(n > .8, -.8, np.where(n < .24, .9, 0))
        rim = np.maximum(np.abs(p[:, 0]) - h[0], np.abs(p[:, 1]) - h[1]) > -1; return np.where(fa == 2, r * .8 - rim * .6 - .3, np.where(d == 0, lip + (n < .25), np.where(p[:, 2] < 1 - h[2], r * .4 + low, r)))
    return f


def grain(top=0):
    """a squared post: a worn ridge between redder arrises, long flakes; darker over its uppermost px"""
    def f(fa, p, h):
        u, d, w = side(fa, p, h); n = hsh(u, (d + u * 3) // 6, fa); return np.where((u > 0) & (u < w - 1), 0, 2.2) + np.where(n > .84, -.8, np.where(n < .24, 1, 0)) + np.clip(top - d, 0, 3)
    return f


def pane(fa, p, h): u, d, w = side(fa, p, h); return np.where((u == 0) | (u >= w - 1), 2, np.where(d == 0, 1, 0))


def lantern_post(s):
    y = -4.4; b = lambda z0, z1, w, d, pal, base, mat=plain, g=1: s.box((0, y, (z0 + z1) / 2), (w, d, (z1 - z0) / 2), pal, base=base, mat=mat, g=g)
    b(0, 2.5, 4.5, 4, SAND, 1, slab(1, -.6, 1.4)); b(2.5, 3.5, 4.35, 3.95, RUST, 1); b(3.5, 5.7, 4.4, 3.9, SAND, 2.2, slab(2, -.8)); b(5.7, 7.4, 3.4, 3, SAND, 1.1, slab(3, -1.2)); b(7.4, 7.7, 1.9, 1.9, RUST, 1.6)
    b(7, 29.6, 1.55, 1.55, POST, .2, grain(3)); b(28, 29.5, 1.9, 1.9, CAP, 4, g=2)
    b(29.4, 30.7, 2.6, 2.6, CAP, 4.4, g=2); b(30.7, 31.8, 3.7, 3.3, CAP, .4, slab(4, 0), 2); b(31.8, 38, 2.9, 2.6, PANE, 0, pane, 3); s.o[-1]["glow"] = True
    for a in (-1, 1):
        for c in (-1, 1):
            q = lambda z0, z1, i, w, pal, base: s.box((a * (3.2 - i), y + c * (2.9 - i), (z0 + z1) / 2), (w, w, (z1 - z0) / 2), pal, base=base, g=2)
            q(31.8, 38, 0, .55, CAP, 4.2); q(31.8, 33.6, .5, .8, CAP, 3); q(31.8, 32.6, 1.1, 1, RUST, 1.4)
    b(38, 39.1, 3.6, 3.1, CAP, 5, g=2); b(39.1, 40.3, 4.5, 3.9, CAP, .4, slab(5, -.4), 2); b(40.3, 41.2, 4.1, 3.4, RUST, 1, g=2)
    b(41.2, 42.2, 3.6, 2.6, CAP, 1.8, slab(6, 0), 2); b(42.2, 42.9, 2.6, 1.8, CAP, 3, slab(7, -.6), 2); b(42.9, 43.4, 1.7, 1.2, CAP, 4, g=2); b(43.4, 45.2, 1.1, 1, CAP, .9, slab(8, 0, 1), 2)

def rag(k=0):
    """cloth wound about a head: slanting turns, frayed, scorched px"""
    def f(fa, p, h):
        u = angle(p) * h[0]; n = hsh(fl(u / 1.5 + 40), fl(p[:, 2] / 1.2 + 40), k); return np.where(n < .2, 1.4, np.where(n > .7, -1, 0)) + np.where(fl(p[:, 2] + u * .35 + 40) % 3 == 0, 1, 0)
    return f


def wound(k=0, w=5):
    """the same on a squared head: slanting turns of cloth w px wide, a dark fold between them"""
    def f(fa, p, h):
        u, d, _ = side(fa, p, h); u = fl(np.where(fa == 0, p[:, 1], p[:, 0]) + 40); v = (u + d + fa) % w; n = hsh((u + d + fa) // w, fa, k); return np.where(v == 0, .9, np.where(v == 2, -.8, 0)) + np.where(n > .6, .5, 0)
    return f


def char(fa, p, h):
    """burnt cloth: black, with brown threads"""
    return (hsh(fl(p[:, 0] + 40), fl(p[:, 1] + 40), fl(p[:, 2] + 40)) > .72) * -1.


def strap(k=0):
    """beaten iron: its upper half paler, a rivet by either end"""
    def f(fa, p, h):
        e = h[2] - np.abs(p[:, 2]); r = np.where(p[:, 1] < 0, 1, 0) + np.where(hsh(fl(p[:, 2] / 2 + 40), k) > .8, -.5, 0); return np.where(fa == 0, r - ((e > .9) & (e < 2) & (p[:, 1] > 0) & (h[2] > 2)) * 1., np.where(fa == 1, -.2, r))
    return f


def shelf(fa, p, h):
    """a beaten plate: paler to its front edge, dark by the wall, a rivet by either end"""
    n = hsh(fl(p[:, 0] / 2 + 40), fl(p[:, 1] + 40)); return np.where(fa == 2, np.where(p[:, 1] < -.6, 1.7, 1), np.where((h[0] - np.abs(p[:, 0]) < 2) & (h[0] - np.abs(p[:, 0]) > 1) & (p[:, 2] > 0), -1., .1)) + (n > .75) * .6


def bark(k=0): return lambda fa, p, h: np.where(hsh(fl(angle(p) * h[0] + 40), fl(p[:, 2] / 3 + 40), k) < .4, 1, 0) - (hsh(fl(angle(p) * h[0] + 40), fl(p[:, 2] / 2 + 40), k + 1) > .8) * .8


def pebble(k): return lambda fa, p, h: np.where(hsh(fl(p[:, 0] / 1.4 + 40), fl(p[:, 2] / 1.2 + 40), fl(p[:, 1] / 2 + 40) + k) < .25, 1, 0) + np.where(p[:, 2] < -h[2] * .2, .9, 0) - (p[:, 2] > h[2] * .5) * .8


def floor_torch(s):
    y = -3.4; s.cyl((0, y, .8), 2.6, .8, ROCK, base=3.6, g=1)
    for i, (d, r, w, h, b) in enumerate(((90, 1.5, 2.2, 1, .7), (30, 2, 1.5, 1.6, 1.7), (-30, 2, 1.4, 1.7, 1.8), (-90, 2, 1.6, 1.8, 2), (210, 2, 1.5, 1.6, 1.8), (150, 2, 1.6, 1.6, 1.2))): t = math.radians(d); s.ball((r * math.cos(t), y + r * math.sin(t), h * .8), (w, w, h), ROCK, base=b, mat=pebble(i), g=2 + i)
    s.rod((0, y, 1), (0, y, 10), 1.45, POLE, base=.8, mat=bark(3), g=9); s.cyl((0, y, 9.9), 1.8, .4, POLE, base=5, g=10)
    s.cyl((0, y, 11.6), 2.45, 1.4, RAG, base=1.2, mat=lambda fa, p, h: np.where(fa == 2, 4.6 - (hsh(fl(p[:, 0] + 40), fl(p[:, 1] + 40)) > .75) * 1.6, rag(2)(fa, p, h)), g=10)
    s.cyl((0, y, 13.6), 1.5, .8, RAG, base=5, mat=lambda fa, p, h: np.where(fa == 2, -1.8 + (hsh(fl(p[:, 0] + 40), fl(p[:, 1] + 40)) > .6) * .9, char(fa, p, h)), g=10)


def wall_torch(s):
    A0, A1 = np.array([0, .5, 1.2]), np.array([0, 2.3, 17]); on = lambda z: A0 + (A1 - A0) * (z - A0[2]) / (A1[2] - A0[2])
    s.box((0, -.7, 10.6), (1.5, .3, 7), IRON, base=1.6, mat=slab(9), g=1)
    s.rod(A0 + (A1 - A0) * .12, A1, 1.4, SHAFT, base=.7, mat=bark(1), g=2); s.rod(A0, A0 + (A1 - A0) * .13, 1, SHAFT, base=1.6, g=2)
    s.box((0, 1, 6.6), (3.9, 2, .8), IRON, base=1, mat=shelf, g=20); s.box((0, .9, 5.6), (3, 1.7, .3), IRON, base=2.8, g=20)       # the lower strap: a plate with the shaft through it
    q = [(-4.2, -1), (-4.2, 3.9), (-3.2, 5), (3.2, 5), (4.2, 3.9), (4.2, -1)]      # the upper one: a ring from wall to wall
    for i, (a, b) in enumerate(zip(q, q[1:])): s.beam((*a, 14.8 - i % 2 * .06), (*b, 14.8 - i % 2 * .06), 1.6, IRON, base=1 + (i in (0, 4)) * .9, mat=strap(i), g=30)
    for i, (w, d) in enumerate(((3.9, 1.7), (3.1, 2.7))): s.box(on(17.4), (w, d, 1.9 - i * .06), WRAP, base=.6, mat=wound(i), g=3); s.box(on(15), (w - .6, d - .3, .6 - i * .06), WRAP, base=2.2, g=3); s.box(on(19.4) - (0, .45, 0), (w - .1, d - .4, .25 - i * .06), WRAP, base=2.9, mat=char, g=3)


ALL = {f.__name__: f for f in (lantern_post, floor_torch, wall_torch)}
ORIGIN = {"lantern_post": (16, 47), "floor_torch": (12, 22), "wall_torch": (16, 28)}
