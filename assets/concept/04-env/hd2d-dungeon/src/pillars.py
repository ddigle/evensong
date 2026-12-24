"""The cracked support pillars of the two boss rooms as solids: whole, cracked, badly cracked, broken; the saint's with thorned vines.

After game/art/fable/{leader,saint}/pillar_f01.png (32x64 a cell). Origin: the ground at the bottom of row 61, column 16. The cracks are sheets
through the stone, written by the sprite's own rows: a point's row and column in the middle view say whether it lies in one."""
import math, sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import *  # noqa: E402

STONE = Ramp("d2c8b2", "bbae98", "9f917d", "857765", "6b5e4f", "54473b", "3f342c", "2e241f", "19100f")
DULL = Ramp("bbae98", "9f917d", "857765", "6b5e4f", "54473b", "3f342c", "2e241f", "19100f")      # the foot and the rubble
VINE = Ramp("8a5fb0", "5e2d7a", "3b1f4d")
Y0, ROW, COL, Q = -13.4, 62, 16, math.sqrt(.5)      # the axis; the sprite cell's foot row and middle column
FOOT, STEP, TOP = 4.8, 9.2, 50.7                      # heights: the lower step's top, the upper's, the capital's
JOINT = (17.4, 27.4, 37.4); R0 = 6.4                # the drums' joints, their radius
# cracks: first row, then (column, width) a row; the pale ledge is the px to the right of it
C1 = [(4, "11,1 11,2 12,2 13,2 14,1 13,2 13,1 13,1 13,1 12,2 12,1 12,1"), (13, "18,1 18,1 17,2 17,1 17,1 17,2 18,1 19,1 19,1 18,2 18,1 18,1 17,2 17,1 17,1 17,1 17,2 17,1 17,1"),
      (30, "13,1 13,1 12,2 12,1 12,1 12,2 13,1 13,2 14,1 14,1 13,2 13,1 13,1")]
C2 = [(3, "13,1 13,2 13,3 14,3 15,2 15,2 14,3 14,2 14,2 13,2 13,3 14,2 13,2"), (2, "20,1 20,1 20,1 20,1 20,2 21,1 21,1 21,1 20,2 20,1 19,2"),
      (13, "18,3 19,3 18,4 18,2 18,2 18,3 19,2 18,3 19,2 18,3 18,2 18,2 17,3 17,2 17,3 17,3 17,3 17,3 18,2"), (18, "11,3 11,2 11,3 11,3 11,3 11,2 11,2 11,2 10,2"),
      (30, "13,4 13,2 12,3 12,2 12,2 11,4 13,2 13,3 14,2 14,3 13,3 13,2 13,2"), (32, "20,3 20,1 19,2 19,1 18,2 18,1 18,1 18,2 19,1 19,1")]
# what fell out of state 2's shaft: first row, end row, columns (the shaft reaches from 9.6 to 22.4)
GONE = [(17.6, 26, 8, 12.4), (12, 16.5, 21, 24), (13, 26.5, 18, 20.2), (26.5, 31.8, 17.2, 24), (34, 39.4, 8, 11.6)]


def cracked(x, r, cracks, wide=.1):
    """2 in a crack, 1 on its ledge, 0 elsewhere; x, r: column and row in the sprite; wide: how much wider (texels askew would break a thin line)"""
    out = np.zeros(len(x), int); i = fl(r)
    for r0, t in cracks:
        t = np.array([[float(v) for v in q.split(",")] for q in t.split()]); on = (i >= r0) & (i < r0 + len(t)); k = np.clip(i - r0, 0, len(t) - 1); a, b = t[k, 0] - wide, t[k, 0] + t[k, 1] + wide
        out = np.maximum(out, np.where(on & (x >= a) & (x < b), 2, np.where(on & (x >= b) & (x < b + 1), 1, 0)))
    return out


def worn(seed=0, k=1., top=1.5, low=1.4):
    """dressed stone: patches of two px, tops worn paler, the upper edges chipped"""
    def f(fa, p, h):
        u, v = np.where(fa == 0, p[:, 1], p[:, 0]), np.where(fa == 2, p[:, 1], p[:, 2]); n = hsh(fl(u / 2 + 40), fl(v / 2 + 40), fa + seed); r = np.where(n > .8, -.9, np.where(n < .24, .9, 0)) * k
        return np.where(fa == 2, (n < .34) * .9 * k - top, np.where(p[:, 2] > h[2] - 1, np.where(n > .3, -1.3, 0), np.where(p[:, 2] < -h[2] + 1, r * .5 + low, r)))
    return f


def drum(seed=0, lo=True):
    """a drum's side: long flakes, its lower rim dark in the joint, its upper one rubbed"""
    def f(fa, p, h):
        u = fl((angle(p) + math.pi) * R0 / 1.6); z = p[:, 2] + h[2]; n = hsh(u, fl(z / 4), u * 0 + seed); r = np.where(n > .8, -.8, np.where(n < .2, .8, 0))
        return np.where(fa == 2, 4, np.where(z < 1, 1.4 if lo else r, np.where(z > 2 * h[2] - 1, np.where(n > .5, -.8, 0), r)))
    return f


class Pillar:
    def __init__(q, s, cracks=()): q.s, q.cracks = s, cracks
    def add(q, kind, c, h, base=3., mat=plain, pal=STONE, **k):
        """a part whose material also knows where on the pillar it is, so the cracks run on from part to part"""
        s = q.s; R, T = s.R.copy(), s.T.copy(); s.add(kind, c, h, pal, base=base, **k); o = s.o[-1]
        def f(fa, p, hh):
            r = mat(fa, p, hh)
            if not q.cracks: return r
            w = (p @ o["R"].T + o["c"] - T) @ R; y = Y0 + np.abs(w[:, 1] - Y0); m = cracked(w[:, 0] + COL, ROW + A * y - BMID * w[:, 2], q.cracks, np.where(fa == 2, -.12, .1)); return np.where(m == 2, 20, np.where(m == 1, -base, r))
        o["mat"] = f; return q
    def box(q, c, h, d=0, R=None, **k): return q.add("box", c, h, R=Rz(d) if R is None else R, **k)
    def cyl(q, c, r, hz, **k): return q.add("cyl", c, (r, r, hz), **k)
    def cone(q, c, r, hz, **k): return q.add("cone", c, (r, r, hz), **k)


def foot(q):
    q.box((0, Y0, FOOT / 2), (12.2 * Q, 12.2 * Q, FOOT / 2), 45, base=2.4, pal=DULL, mat=worn(1, top=.9, low=0), g=1); q.box((0, Y0, (FOOT + STEP) / 2), (9.2 * Q, 9.2 * Q, (STEP - FOOT) / 2), 45, base=2.2, pal=DULL, mat=worn(2, top=.9, low=3.4), g=2)
    q.cyl((0, Y0, STEP + .3), R0 + .5, .3, base=6, g=3)


def joints(q, r=5.3):
    for z in JOINT: q.cyl((0, Y0, z), r, .6, base=7, g=3)
    q.cyl((0, Y0, TOP - 4), 6.1, .9, base=6, g=3)


def shaft(q):
    joints(q)
    for i, (a, b) in enumerate(zip((STEP,) + JOINT, JOINT + (TOP - 4.4,))): q.cyl((0, Y0, (a + b) / 2), R0, (b - a) / 2 - .6, mat=drum(i, i > 0), g=3)


def capital(q): q.box((0, Y0, TOP - 1.9), (8.6 * Q, 8.6 * Q, 1.9), 45, mat=worn(5), g=4)


def broken_capital(q):
    """its left corner gone, the rest slipped to the right"""
    h, n = 8.6 * Q, 4; c, R = np.array([.9, Y0, TOP - 1.9]), Rz(45) @ Rx(-2)
    for x0, x1, y0, y1, z0, z1, k in ((-h + n, h, -h, h, -1.9, 1.9, 0), (-h, -h + n, -h, h - n, -1.9, 1.7, 5)):
        q.box(c + R @ np.array([x0 + x1, y0 + y1, z0 + z1]) / 2, np.array([x1 - x0, y1 - y0, z1 - z0]) / 2, R=R, mat=worn(5 + k), g=4)


def gone(x, z, y): r = ROW + A * (Y0 + y) - BMID * z; return any(a <= r < b and c <= x + COL < d for a, b, c, d in GONE)


def shell(q, n=16):
    """the shaft as staves round a dark core, each cut where stone fell out"""
    for a, b, r, x in ((9, 21.5, 4.2, 0), (21, 29, 3, -1.4), (28.6, TOP - 4, 4.2, 0)): q.cyl((x, Y0, (a + b) / 2), r, (b - a) / 2, base=7.6, g=3)
    w = R0 * math.tan(math.pi / n)
    for i in range(n):
        t = 2 * math.pi * i / n; x, y = math.cos(t) * R0, math.sin(t) * R0; back = y < 0 and abs(x) < 3
        for k, (a, b) in enumerate([(STEP, TOP - 4.4)] if back else zip((STEP,) + JOINT, JOINT + (TOP - 4.4,))):
            zs = np.arange(a + .6, b - .55, .2); on = [back or not gone(x, z, y) for z in zs]; j = 0
            while j < len(zs):
                e = j
                while e < len(zs) and on[e] == on[j]: e += 1
                if on[j] and zs[e - 1] - zs[j] > .9: lo, hi = zs[j], zs[e - 1]; q.box((x * .87, Y0 + y * .87, (lo + hi) / 2), (R0 * .13, w, (hi - lo) / 2), math.degrees(t), mat=stave_(i * 5 + k, lo < a + 1, hi > b - 1), g=3)
                j = e


def stave_(seed, whole_lo, whole_hi, end=-.6):
    """as drum(), on a stave: a dark lower rim in a joint, a pale broken end elsewhere"""
    def f(fa, p, h):
        z = p[:, 2] + h[2]; n = hsh(fl(z / 4), fl(z / 4) * 0 + seed); r = np.where(n > .85, -.7, np.where(n < .2, .7, 0)); return np.where(fa == 2, 4 if whole_hi else end, np.where((z < 1) & whole_lo, 1.4, r))
    return f


def rubble(q, x, y, z, h, d=0, tip=0, roll=0, seed=0, g=20): q.box((x, y, z), h, R=Rz(d) @ Ry(tip) @ Rx(roll), base=2.2, pal=DULL, mat=worn(seed, top=1.6), g=g)


def at3(px, row, y): return (px - COL, y, (ROW + A * y - row) / BMID)


VA = [at3(21, 39.6, Y0 + 1), at3(21.3, 40.6, Y0 + 4.4), at3(19.6, 42.2, Y0 + 6), at3(16.5, 44.2, Y0 + 7.3), at3(13, 46.5, Y0 + 6.6), at3(10, 48.7, Y0 + 4), at3(8, 51.2, Y0 + 2.6), at3(6.2, 54, Y0 + 3.4), at3(4.4, 56.6, -7.4)]
VB = [at3(18.4, 48, Y0 + 7), at3(21.4, 50.5, Y0 + 5), at3(23.4, 53.3, Y0 + 5.6), at3(25.4, 55.8, -8.2), at3(27.8, 57.2, -6.2)]


def vines(q, a=VA, b=VB):
    """two thorned runners: one round the shaft and down the left, one down the right"""
    bark = lambda k: lambda fa, p, h: np.where(hsh(fl(angle(p) * 1.2), fl(p[:, 2] / 2 + 30), fa * 0 + k) > .7, -1, np.where(p[:, 2] < -h[2] + 1.2, .6, 0))
    for v, base in ((a, 1.1), (b, .35)):
        for i in range(len(v) - 1): q.s.rod(v[i], v[i + 1], 1.25, VINE, base=base, mat=bark(i), g=30)
        for i in range(1, len(v) - 1):
            m = np.array(v[i]); d = np.array([.55 if i % 2 else -.5, .3, .8]); q.s._span("cone", m + d * .7, m + d * 3.1, .9, VINE, dict(base=.4, g=30))


def pillar(s, state=0, saint=False):
    q = Pillar(s, {1: C1, 2: C2}.get(state, ())); foot(q)
    if state < 2: shaft(q); capital(q)
    elif state == 2: joints(q, 4.2); shell(q); broken_capital(q)
    elif saint: spikes(q)
    else: stump(q)
    if saint and state < 3: vines(q)
    elif saint: vines(q, [at3(17.6, 44.2, Y0 + 6.6)] + VA[4:], VB[:4])


def stump(q):
    n, w, slope, back, high = 16, R0 * math.tan(math.pi / 16), .3, .28, 14.6      # it broke off falling to the right and backward
    for i in range(n):
        t = 2 * math.pi * i / n; x, y = math.cos(t) * R0 * .87, math.sin(t) * R0 * .87; top = high - x * slope + y * back + (.7 if i % 5 == 2 else 0)
        q.box((x, Y0 + y, (STEP + top) / 2), (R0 * .13, w, (top - STEP) / 2), math.degrees(t), mat=stave_(i * 5, False, False, -1.4), g=3)
    q.cyl((0, Y0, high - .5), 6, .9, R=Ry(math.degrees(math.atan(slope))) @ Rx(math.degrees(math.atan(back))), base=2.4, mat=worn(7, top=1.7), g=3)
    q.add("ball", (-11.5, -19, 2.4), (3.3, 2.6, 2.4), base=2.2, pal=DULL, mat=worn(3), g=20); rubble(q, -12.5, -4, 1.6, (1.7, 1.5, 1.6), 30, 12, 0, 4, 21); rubble(q, -6, -2.6, .8, (1.2, 1, .9), 20, 0, 0, 5, 22)
    rubble(q, 8.4, -7.2, 4.4, (5.4, 4.4, 1.5), 38, 5, 0, 6, 23)


def torn(seed): m = stave_(seed, False, False, -1.6); return lambda fa, p, h: m(fa, p, h) + ((fa == 0) & (p[:, 0] < 0)) * 1.4      # its inner face lies in the dark of the hollow


SPIKES = np.array([(9, 46), (10.4, 43), (12.4, 41.4), (14, 44), (15.4, 44.8), (17, 43.6), (18.4, 46), (20.3, 45.6), (21.4, 47.4), (23, 48.4)])      # column, row of the shaft's torn edge


def spikes(q, n=16):
    q.cyl((0, Y0, 10), 5, 1.2, base=4, mat=worn(3), g=3); w = R0 * math.tan(math.pi / n)
    for i in range(n):
        t = 2 * math.pi * i / n; x, y = math.cos(t) * 5.5, math.sin(t) * 5.5; top = (ROW + A * (Y0 + y) - np.interp(x + COL, *SPIKES.T) - (4 if y < 0 else 0)) / BMID
        q.box((x, Y0 + y, (STEP + top) / 2), (R0 * .14, w, (top - STEP) / 2), math.degrees(t), mat=torn(i * 5), base=2.4, g=3)
    flake = lambda k: lambda fa, p, h: np.where(hsh(fl(angle(p) * 1.6), fl(p[:, 2] / 5 + 9), fa * 0 + k) > .5, 1.2, 0) - (p[:, 2] > h[2] * .3) * .8
    for px, row, y, r, d in ((12.2, 36, 1.4, 4.6, -1), (14.6, 38, 3, 3.6, 2), (17.4, 37.4, 1.6, 3.2, 2), (20, 40.8, 1.8, 2.4, 3), (22, 44, 1.2, 1.6, 4), (16, 41, 4, 2.4, -3), (10.4, 40.6, 2, 2.4, -6), (18.6, 42.4, 3.4, 2, 3)):
        x, yy, z = at3(px, row, Y0 + y); m = 5.4; q.cone((x - m * math.sin(math.radians(d)), yy, z - m), r, m, R=Ry(d), base=1.1, mat=flake(int(px)), g=3)
    for i, (c, h) in enumerate((((-11.2, -17.4, 1.7), (3.3, 2, 1.7)), ((-13.6, -6, 1.3), (2, 1.6, 1.5)), ((-6.6, -5, 1), (1.4, 1.2, 1.1)), ((11.5, -21.6, 1.4), (1.7, 1.3, 1.4)), ((13, -14, .9), (.9, .9, .9)))): q.add("ball", c, h, base=2.2, pal=DULL, mat=worn(i, .8), g=50 + i)
    for r, hz in ((2.7, 4.7), (2, 5.5)): q.cyl((7.6, -5.8, 2.7), r, hz, R=Rz(4) @ Ry(90), base=2.4, mat=lambda fa, p, h: np.where(fa == 2, 1.4, drum(9, False)(fa, p, h)), g=23)


def _state(name, i, saint):
    def f(s): pillar(s, i, saint)
    f.__name__ = f.__qualname__ = name; return f


ALL = {k: _state(k, i, w == "saint") for w in ("leader", "saint") for i in range(4) for k in [f"pillar_{w}_{i}"]}
globals().update(ALL)       # pillars.pillar_leader_0(s) ... pillars.pillar_saint_3(s)
