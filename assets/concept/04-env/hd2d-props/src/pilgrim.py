"""What a pilgrim who went before left by a wall of the second dungeon: a pack stood upright, strapped shut, a blanket rolled on it, his staff leaning on it
with a kerchief tied to it, a gourd at the pack's side. Nothing of it is thrown down or open: somebody set it here, and the dead one's sack (stores.py) looks otherwise.
It leans on nothing but itself, so it stands by any wall.

Carved as fine as the villagers' things (tales.py): 32 dots to a tile (FINE; bake.py halves them). X right, Y toward the viewer, Z up, in dots."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402

FINE = 2
HIDE = Ramp("d9a566", "bb8450", "99663f", "754a32", "523227", "33201d")
STRAP = Ramp("8d6147", "6b4434", "4c2f28", "33201d", "211517")
BRASS = Ramp("ffe39a", "e0b04e", "a97a34", "6d4a28")
WOOL = Ramp("a9c3f2", "7d9fe0", "567bc6", "3f5ea2", "2f477c", "20305a")      # blue enough to stay it by a torch
CREAM = Ramp("fff2d4", "e8d3ac", "c0a680", "8f785f", "5e4d43")
STAFF = Ramp("d9ac74", "b8875a", "936445", "6e4636", "4a2e29", "2e1d1d")
GOURD = Ramp("e8b25a", "c78a40", "9a642f", "6a4327", "42291f")
Y = -11.                    # how far back the middle of the pack stands


def hide(k):
    """worn leather: rubbed pale along its upper edges, dark at the foot"""
    def f(fa, p, h):
        n = hsh(fl(p[:, 0] / 2.4 + 60), fl(p[:, 2] / 2.4 + 60), k); return np.where(n < .12, -.7, np.where(n > .86, .8, 0)) + (p[:, 2] < -h[2] + 2.2) * 1. - ((np.abs(p[:, 0]) > h[0] - 1.1) & (fa != 2)) * .6
    return f


def weave(fa, p, h):
    """a blanket rolled up: stripes round it, and at its ends the windings"""
    n = angle(p); ends = np.where(fl(np.hypot(p[:, 0], p[:, 1]) + n / 6.3) % 2 == 0, -1., 1.6); return np.where(np.abs(p[:, 2]) > h[2] - .2, ends, np.where(hsh(fl(n * h[0] / 2 + 40), fl(p[:, 2] / 2 + 40)) < .2, .7, 0))


def grain(fa, p, h): return np.where(hsh(fl(angle(p) * h[0] + 40), fl(p[:, 2] / 5 + 40)) < .3, .9, 0)


def band(s, x, w, k):
    """a strap over the front and the top, with its buckle"""
    s.box((x, Y + 6.9, 9), (w, .6, 8.6), STRAP, base=.8, g=910 + k); s.box((x, Y + 7.6, 10.6), (w + .9, .5, 1.5), BRASS, base=.8, g=920 + k); s.box((x, Y + 8.1, 10.6), (w - .3, .3, .6), STRAP, base=2, g=930 + k)


def pilgrim_load(s):
    s.box((0, Y, 9), (9.4, 6.4, 9), HIDE, base=1.3, mat=hide(1), g=900)                          # the pack
    s.box((0, Y + .5, 16.4), (10, 6.9, 2.4), HIDE, base=.5, mat=hide(2), g=901)                   # its flap, down over the front
    s.box((0, Y + 7, 12.6), (9.2, .5, 2.6), HIDE, base=.7, mat=hide(3), g=901)
    s.box((0, Y + 7.2, 4.6), (4.2, 1.5, 3.4), HIDE, base=1., mat=hide(4), g=902); s.box((0, Y + 7.4, 7.6), (4.5, 1.7, .8), HIDE, base=.4, g=903)      # a pocket
    [band(s, x, 1.1, i) for i, x in enumerate((-6, 6))]
    for x, w, r, c in ((-10.2, 2.2, 4.5, WOOL), (-7.6, 1., 4.7, CREAM), (0, 6.6, 4.5, WOOL), (7.6, 1., 4.7, CREAM), (10.2, 2.2, 4.5, WOOL)):       # the blanket, striped at its ends
        s.rod((x - w, Y - .4, 22.6), (x + w, Y - .4, 22.6), r, c, base=1., mat=weave, g=904)
    for x in (-5.2, 5.2): s.rod((x - .9, Y - .4, 22.6), (x + .9, Y - .4, 22.6), 5.1, STRAP, base=.6, g=905)
    # the staff, from the floor before the pack's right side up across its corner; a kerchief and a gourd at its top
    a, b = np.array((15.4, Y + 9.4, 0.)), np.array((9.2, Y - 5., 47.)); u = (b - a) / np.linalg.norm(b - a); on = lambda t: tuple(a + (b - a) * t)
    s.rod(tuple(a), tuple(b), 1.35, STAFF, base=.9, mat=grain, g=906); s.ball(tuple(b + u * .8), (2.2, 2.2, 2.), STAFF, base=.4, g=907)
    s.cyl(on(.90), 1.9, 1.1, CREAM, base=.8, g=908); s.beam(tuple(np.array(on(.90)) + (1.2, .6, 0)), tuple(np.array(on(.80)) + (5., .4, 0)), 2.3, CREAM, base=.7, g=909); s.beam(tuple(np.array(on(.90)) + (1.2, -.4, .4)), tuple(np.array(on(.84)) + (5.6, -.8, 0)), 1.7, CREAM, base=1.5, g=909)
    g = np.array((-12.6, Y + 1.4, 8.6)); s.rod(tuple(g + (0, 0, 5.4)), (-9.6, Y + 1.4, 17.4), .5, STRAP, base=1, g=912); s.ball(tuple(g), (3.1, 2.9, 3.2), GOURD, base=.8, g=913); s.ball(tuple(g + (0, 0, 3.7)), (1.9, 1.8, 1.8), GOURD, base=.5, g=913); s.cyl(tuple(g + (0, 0, 5.7)), .9, .8, STRAP, base=1, g=914)


ALL = {"pilgrim_load": pilgrim_load}
ORIGIN = {"pilgrim_load": (12, 32)}
