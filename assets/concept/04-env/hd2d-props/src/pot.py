"""The pot the villagers hang before the altar on an evening when everybody's asking was met: three poles lashed at the top, an iron pot of stew on its
chain, a small fire under it.

Carved as fine as the villagers' things (tales.py): 32 dots to a tile (FINE; bake.py halves them). X right, Y toward the viewer, Z up, in dots. The fire here
is wood and embers alone: its flames are a strip of their own (FIRE), whose lowest row stands on FLAMES."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402

FINE = 2
WOOD = Ramp("c08a56", "a8744c", "8a5a3a", "734430", "582e26", "3f221f")
BARK = Ramp("a8744c", "84543a", "623c2e", "462a24", "2e1d1c")
CHAR = Ramp("6c5d58", "4b3f40", "33292e", "231b20", "17110f")
ROPE = Ramp("ecd09a", "caa176", "a07f5f", "6a5342", "3a2419")
IRON = Ramp("aab4b4", "74797c", "50535a", "393a43", "282931", "1a1a20")
STEW = Ramp("e2a052", "c27a3c", "98582e", "744025", "4e2a1e")
ROCK = Ramp("cfc4b0", "b3a795", "978b7e", "7a7069", "5e5652", "433d3d", "2c2628")
HERB = Ramp("c9cf72", "93a04c", "64763c")
ROOT = Ramp("f6a04e", "d2703a", "9a4428")
EMBER = Ramp("ffe08a", "f8a94a", "e0692c", "a83c22", "5c2424", glow=True)
AXIS = -13.                 # how far back the pot hangs
TOP = (0, AXIS, 50.)        # where the poles cross
FEET = ((-20.4, AXIS + 8.4), (20.4, AXIS + 7.6), (2.4, AXIS - 13.))
POT = 17.4                  # the height of the pot's middle
FLAMES = {"evening_pot": (.4, AXIS + 7.6, 2.)}      # the middle of the flames' foot, before the logs, in dots
# the flames, a px to a letter, in the torches' colours: four frames that loop, their lower rows the same, and the embers
FIRE = """
......a...... ............. .......a..... ............. .............
..a..oo...... .....a....a.. ...a...o..... ..a...a...... .............
..o..oyo...a. .a...oo...o.. ...o..oo..... ..oo..oo...a. .............
.oo.ooyo..oo. .oo..oyo.oo.. a.oo..oyo.oa. ..oyo.oyo..o. .............
.oyooyyoo.oo. .oyo.oyooyo.. o.oyo.oyo.oo. .ooyo.oyooyo. .............
ooyyyycyyyyoo oyyyyycyyyyoo oyyyyycyyyyoo ooyyyycyyyyyo ....a...a....
oyyccccccyyyo oyyccccccyyyo oyyccccccyyyo oyyccccccyyyo ...aoa.aoa...
.oyyccccyyyo. .oyyccccyyyo. .oyyccccyyyo. .oyyccccyyyo. ..aooaaooaa..
"""
FIRE_INK = {"a": (0xa8, 0x68, 0x1f), "o": (0xed, 0xa2, 0x33), "y": (0xff, 0xd2, 0x62), "c": (0xff, 0xf3, 0xc8)}


def bark(k=0): return lambda fa, p, h: np.where(hsh(fl(angle(p) * h[0] + 40), fl(p[:, 2] / 4 + 40), k) < .3, .9, 0) - (hsh(fl(angle(p) * h[0] + 40), fl(p[:, 2] / 3 + 40), k + 1) > .84) * .8


def wind(fa, p, h):
    """rope wound round: a dark line between the turns"""
    return np.where(fl(p[:, 2] + angle(p) * .35 + 60) % 2 == 0, 1.3, 0)


def iron(k=0):
    """cast iron over a fire: soot below, a rubbed band above"""
    def f(fa, p, h):
        n = hsh(fl(angle(p) * h[0] / 1.6 + 60), fl(p[:, 2] / 1.6 + 60), k); return np.where(n < .14, -.7, np.where(n > .88, .8, 0)) + np.clip(-p[:, 2] / h[2], 0, 1) * 1.3
    return f


def broth(fa, p, h):
    r = np.hypot(p[:, 0], p[:, 1]); n = hsh(fl(p[:, 0] / 1.5 + 40), fl(p[:, 1] / 1.5 + 40), 5); return np.where(r > h[0] - 1.1, 1.6, np.where(n < .2, -.9, np.where(n > .82, .9, 0)))


def burnt(k): return lambda fa, p, h: np.where(hsh(fl(angle(p) * h[0] + 40), fl(p[:, 2] / 2 + 40), k) < .3, 1, 0)


def evening_pot(s):
    x, y, z = TOP; c = np.array(TOP)
    # the poles, a little past where they cross, and the lashing
    for i, (a, b) in enumerate(FEET):
        f = np.array((a, b, 0.)); u = (c - f) / np.linalg.norm(c - f); s.rod(tuple(f), tuple(c + u * (11, 9.4, 8)[i]), 1.35, WOOD, base=1.2, mat=bark(i), g=800 + i)
    s.cyl((x, y, z - .6), 2.9, 2.2, ROPE, base=1.1, mat=wind, g=805); s.rod((x + 2.2, y + 2.2, z - 2), (x + 3.4, y + 3, z - 6.6), .55, ROPE, base=1.6, g=806)
    # the chain: links turned by turns
    for i, q in enumerate(np.arange(z - 3.6, POT + 16, -2.6)): s.box((x, y, q), ((1.1, .5, 1.5) if i % 2 else (.5, 1.1, 1.5)), IRON, base=.6, g=808 + i % 2)
    # its handle, from lug to lug
    P = [(-8.6, POT + 5), (-8, POT + 10.6), (-4.8, POT + 14.6), (0, POT + 16), (4.8, POT + 14.6), (8, POT + 10.6), (8.6, POT + 5)]
    for (a, q), (b, w) in zip(P, P[1:]): s.beam((a, y, q), (b, y, w), 1.3, IRON, base=.8, g=812)
    # the pot: a belly, a neck, a rim turned out, stew to the brim, three feet
    s.ball((0, y, POT), (9.4, 9.4, 7.8), IRON, base=2.1, mat=iron(1), g=820); s.cyl((0, y, POT + 5.4), 7.8, 1.5, IRON, base=2.4, mat=iron(2), g=820)
    s.cyl((0, y, POT + 7), 9., .8, IRON, base=.7, mat=lambda fa, p, h: np.where(fa == 2, 0, .8), g=822)
    s.cyl((0, y, POT + 7.75), 7.4, .3, STEW, base=1.6, mat=broth, g=824)
    for a, b, r in ((-3.6, 2, 1.5), (2.8, -2.4, 1.3), (1.4, 3.6, 1.2)): s.ball((a, y + b, POT + 8), (r, r, .8), ROOT, base=.4, g=825)
    for a, b in ((-1.2, -1.4), (4.4, 1.6), (-4.4, -2.4)): s.box((a, y + b, POT + 8.3), (1.1, .6, .35), HERB, base=.6, R=Rz(a * 31), g=826)
    for a in (-1, 1): s.box((a * 8.8, y, POT + 4.8), (1.1, 1.2, 1.4), IRON, base=1.2, g=828)
    # the fire: stones round it, logs that meet in the middle, embers
    for i in range(9):
        a = 6.283 * i / 9 + .35; r = 1.9 + .8 * float(hsh(i, 4)); s.ball((math.cos(a) * 11, y + math.sin(a) * 8.8, .9), (r, r * .9, r * .8), ROCK, base=1.5 + 1.2 * float(hsh(i, 6)), g=840 + i)
    s.cyl((0, y, .3), 9.4, .3, CHAR, base=1.4, mat=lambda fa, p, h: np.where(hsh(fl(p[:, 0] / 1.4 + 40), fl(p[:, 1] / 1.4 + 40)) < .3, -1, 0), g=850)
    for i, d in enumerate((24, 98, 163, 238, 312)):
        a = math.radians(d); s.rod((math.cos(a) * 9.6, y + math.sin(a) * 8, 1.6), (math.cos(a) * 1.4, y + math.sin(a) * 1.4, 4.2), 1.6, BARK if i % 2 else CHAR, base=1.3, mat=burnt(i), g=852 + i)
    for i in range(12):
        a = 6.283 * i / 12; r = 3 + 4 * float(hsh(i, 8)); s.ball((math.cos(a) * r, y + math.sin(a) * r * .9, 1.8 + .9 * float(hsh(i, 9))), (1.6, 1.4, 1.2), EMBER, base=.2 + 1.6 * float(hsh(i, 7)), glow=True, g=860)


def fire():
    """the strip of the flames: 5 frames side by side"""
    rows = [q.replace(" ", "") for q in FIRE.split("\n") if q]; assert len({len(q) for q in rows}) == 1 and len(rows[0]) % 5 == 0
    return np.array([[(*FIRE_INK[c], 255) if c != "." else (0, 0, 0, 0) for c in q] for q in rows], np.uint8)


PICTURES = {"evening_pot_fire": fire}
ORIGIN = dict(evening_pot=(24, 45))
ALL = {"evening_pot": evening_pot}
