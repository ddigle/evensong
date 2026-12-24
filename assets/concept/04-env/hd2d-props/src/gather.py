"""What lies on the surface to be picked up: stones and mushrooms, as solids of at most 14 parts.

After game/art/fable/item_<key>_f01.png (16x16). The game turns each one by its place on the map, so nothing here has a front: tones go by
height and by the way a face looks, never by left or right. TURN: the point (x, y) each one is to be turned about
(the origin lies at its front edge: turned about that it would swing round it).
"""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402

EARTH = Ramp("a18e7e", "93836b", "887b69", "705d4c", "534445", "43332b", "2e1d1c")
GREY = Ramp("989a96", "878578", "756e75", "5e5d5b", "4d5051", "363237", "2a2529")
NIGHT = Ramp("756e75", "5e5d5b", "4d5051", "453f4b", "363237", "2a2529", "1a1319")
VEIN = Ramp("b76aeb", "9a55cb", "6d3796", "2a2529", glow=True)
MOSS = Ramp("74892a", "62771c", "4f610f", "42500e", "334a13", "223009")
MOULD = Ramp("e2efd2", "cfe3bb", "a7b097", "878578", "756e75", "5e5d5b", "453f4b")
CREAM = Ramp("f7ebcd", "f1ddb3", "e3c39b", "dcb88b", "a78a5c", "87683d", "6a462c")
BROWN = Ramp("a8663a", "8b4b28", "78341b", "5d2708", "481a06", "351103")
FLAME = Ramp("f7cb93", "f58a2a", "ef6d14", "d84b0a", "b54c0b", "8b2804", "6d1a06")
STEM = Ramp("f7cb93", "dcb88b", "d09a63", "87683d", "6a462c", "50280a")
ASH = Ramp("e6e5f4", "b7b9ba", "989a96", "878578", "5e5d5b", "453f4b", "363237", "2a2529")


def look(o, p, fa):
    """a part's own points -> which way they look, model space"""
    n = np.zeros(p.shape); h = o["h"]
    if o["k"] == "ball": n = p / (h * h)
    else: n[np.arange(len(p)), fa] = np.sign(p[np.arange(len(p)), fa])
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9) @ o["R"].T


def put(s, kind, c, h, pal, base, tone, R=None, g=1, **k):
    """a part whose tone goes by where it lies and looks: tone(model points, normals, local points, half sizes)"""
    Q, T = s.R.copy(), s.T.copy(); s.add(kind, c, h, pal, base=base, R=R, g=g, **k); o = s.o[-1]
    o["mat"] = lambda fa, p, hh: tone((p @ o["R"].T + o["c"] - T) @ Q, look(o, p, fa) @ Q, p, hh)


def rock(seed=0, up=1.2, foot=1.6, sides=.5):
    """stone: paler upward, darker to the ground, a few blotches; sides: how much one way of looking differs from the next"""
    def f(w, n, p, h):
        b = hsh(fl(w[:, 0] / 2 + 60), fl(w[:, 1] / 2 + 60), fl(w[:, 2] / 1.6 + 60) + seed); q = hsh(fl(n[:, 0] * 2 + 9.5), fl(n[:, 1] * 2 + 9.5), fl(n[:, 2] * 2 + 9.5) + seed)
        return -n[:, 2] * up + (q - .5) * 2 * sides + np.clip(1 - w[:, 2] / 2.6, 0, 1) * foot + np.where(b > .92, -.7, np.where(b < .08, .7, 0))
    return f


def turned(d=0, tilt=0, roll=0): return Rz(d) @ Ry(tilt) @ Rx(roll)


def plate(s, c, h, az, el, a, b, pal, tone, base, out=.92, g=1):
    """one flat side of a stone: a slab let into the round (c, h) where it looks to (az, el), a and b its half width and height"""
    t, e = math.radians(az), math.radians(el); u = np.array([math.cos(t) * math.cos(e), math.sin(t) * math.cos(e), math.sin(e)]); c, h = np.array(c, float), np.array(h, float)
    n = u / h; n /= np.linalg.norm(n); x = np.cross([0, 0, 1.], n) if abs(n[2]) < .97 else np.array([1., 0, 0]); x /= np.linalg.norm(x); y = np.cross(n, x)
    put(s, "box", c + u * h * out - n, (a, b, 1), pal, base, lambda w, m, p, hh: tone(w, m, p, hh) - (p[:, 1] > hh[1] - 1) * .8 + (p[:, 1] < 1 - hh[1]) * .5, np.stack([x, y, n], 1), g)


def crag(s, c, h, pal, tone, base=2.6, seed=0, low=5, high=4, top=None, k=1., out=.89, g=1, core=.88):
    """a faceted stone: a round core, `low` sides near the ground, `high` ones leaning in over them, a top (1 + low + high + 1)"""
    put(s, "ball", c, np.array(h) * core, pal, base + .5, tone, None, g); w = (h[0] + h[1]) / 2; j = lambda i, q: float(hsh(np.array([i]), q, seed)[0]) - .5
    for i in range(low): plate(s, c, h, 360 * (i + j(i, 1) * .5) / low + seed * 37, 2 + j(i, 2) * 14, w * (.5 + j(i, 3) * .16) * k, h[2] * .44 * k, pal, tone, base + j(i, 4) * .9, out, g)
    for i in range(high): plate(s, c, h, 360 * (i + .5 + j(i, 5) * .5) / high + seed * 37, 42 + j(i, 6) * 14, w * (.46 + j(i, 7) * .16) * k, h[2] * .46 * k, pal, tone, base + j(i, 8) * .9, out, g)
    plate(s, c, h, *(top or (seed * 50, 80)), w * .46 * k, w * .4 * k, pal, tone, base, out + .02, g)


def vein(s, c, h, az, el, off=0., wide=1.2, out=1.045, pal=VEIN, base=.5):
    """a thin disc through the stone (c, h) across (az, el), `off` px from its middle: its rim comes out as a line
    round it, gone out here and there and near the ground"""
    t, e = math.radians(az), math.radians(el); n = np.array([math.cos(t) * math.cos(e), math.sin(t) * math.cos(e), math.sin(e)]); h2 = np.array(h, float) ** 2; q = n @ (h2 * n)
    x = np.cross([0, 0, 1.], n); x /= np.linalg.norm(x); E = np.stack([x, np.cross(n, x)], 1); v, V = np.linalg.eigh(E.T @ np.diag(1 / h2) @ E); E = E @ V; r = np.sqrt((1 - off * off / q) / v) * out
    tone = lambda w, m, p, hh: np.where((w[:, 2] < 1.6) | (hsh(fl(w[:, 0] / 2.4 + 60), fl(w[:, 1] / 2.4 + 60), fl(w[:, 2] / 2.4 + 60)) < .3), 9, (hsh(fl(w[:, 0] + 60), fl(w[:, 1] + 60), fl(w[:, 2] + 60)) > .6) * .9)
    put(s, "ball", np.array(c, float) + h2 * n * off / q, (r[0], r[1], wide), pal, base, tone, np.stack([E[:, 0], E[:, 1], np.cross(E[:, 0], E[:, 1])], 1), glow=True)


def stone_a(s): crag(s, (0, -4.4, 3.2), (6.9, 5.4, 5.6), EARTH, rock(3), seed=3, k=.8, core=.95)


def stone_b(s):
    """two pebbles"""
    crag(s, (-2.7, -6.4, 2.3), (4.6, 4.1, 3.6), GREY, rock(2, foot=1.4), 2.2, 2, 3, 3, k=.84, core=.95); crag(s, (4, -2, 1.3), (3.1, 2.8, 2.5), GREY, rock(5, foot=1.4), 2.2, 5, 3, 0, (200, 60), k=.84, g=2, core=.95)


def stone_c(s):
    """a broken slab, high at one end"""
    m = rock(3, sides=.3); f = lambda w, n, p, h: m(w, n, p, h) - (p[:, 2] > h[2] - 1) * 1.8 * (np.abs(n[:, 2]) < .5)
    for c, h, r in (((-.2, -4.6, 4), (5.6, 3.6, 2.2), (-12, -17, 7)), ((-.9, -4, 1.7), (4.6, 3.3, 1.8), (-18, -4, 0)), ((3.6, -5.2, 4.6), (2.9, 2.7, 2.3), (16, -15, 0))): put(s, "box", c, h, EARTH, 2.6, f, turned(*r))


def moss(seed=0):
    def f(w, n, p, h): b = hsh(fl(w[:, 0] + 60), fl(w[:, 1] / 1.5 + 60), fl(w[:, 2] / 1.5 + 60) + seed); return -n[:, 2] * 1.2 + np.where(b > .72, -.8, np.where(b < .26, 1.3, 0)) + np.clip(1 - w[:, 2] / 3, 0, 1)
    return f


def stone_mossy(s):
    crag(s, (0, -5, 3), (6.7, 5.4, 4.6), GREY, rock(4), 2.8, 4, 5, 0, k=.94); put(s, "ball", (.8, -5.3, 6.1), (4.8, 4.4, 4.7), MOSS, 2.8, moss(1), None, 2)
    for x, y, z, a, b, c in ((3.6, -3.4, 4, 2.7, 2.7, 3.4), (-3.2, -7.4, 4.6, 2.55, 2.4, 2.55), (.4, -1.6, 2.6, 1.7, 1.5, 2.2)): put(s, "ball", (x, y, z), (a, b, c), MOSS, 2.9, moss(2), None, 2)
    for x, y, a, b in ((-5.4, -1.4, 1.9, 1.3), (5.2, -1.2, 2, 1.3)): put(s, "ball", (x, y, .3), (a, b, 1), MOSS, 2, moss(3), None, 3)


def stone_veined(s):
    c, h = (0, -4.6, 4.7), (6.8, 5.3, 6.4); crag(s, c, h, NIGHT, rock(6, 1.1), 3.2, 6, 5, 4, k=.9)
    for q in ((38, -34, .3), (-30, 32, -.6), (98, 24, -1.2)): vein(s, c, h, *q)


def mouldy(seed=0):
    """a crust with holes in it, through which the stone shows"""
    m = rock(seed)
    def f(w, n, p, h): u = lambda k, q: hsh(fl(w[:, 0] / k + 60), fl(w[:, 1] / k + 60), fl(w[:, 2] / k + 60) + q); return np.where(u(2.2, seed) + u(1, 7) * .5 + np.clip(w[:, 2] / 9, 0, .6) > .9, -2.9 + (n[:, 2] < .3) * .6 + (u(1, 3) > .8) * .8, np.maximum(m(w, n, p, h) * .7, -1))
    return f


def stone_mould(s): crag(s, (0, -4.4, 3.2), (6.9, 5.4, 5.6), MOULD, mouldy(5), 4, seed=5, k=.88, core=.95)


def gilled(seed=0, up=1.4, rim=2.2, patch=.8):
    """a cap: paler on its crown, dark round and under its rim"""
    def f(w, n, p, h): b = hsh(fl(w[:, 0] / 1.6 + 60), fl(w[:, 1] / 1.6 + 60), fl(w[:, 2] / 1.6 + 60) + seed); return .4 - n[:, 2] * up + np.where(p[:, 2] < -h[2] * .1, rim, 0) + np.where(b > .8, -patch, np.where(b < .14, patch, 0))
    return f


def cap(s, x, y, z, h, pal, base, tone, stem, r, foot=None, spal=STEM, sbase=1.2, g=1):
    """a mushroom: a cap, its stem from the ground at `stem`, a thicker foot (3)"""
    put(s, "ball", (x, y, z), h, pal, base, tone, None, g); a, b = np.array([*stem, 0.]), np.array([x, y, z]); m = lambda fa, p, hh: np.where(p[:, 2] > hh[2] - 1.6, 1.6, 0) + (fl((angle(p) + math.pi) * 1.3) % 3 == 0) * .9
    s.rod(a, b, r, spal, base=sbase, mat=m, g=g + 1); foot and s.ball((*stem, foot * .7), (foot, foot, foot * .95), spal, base=sbase - .5, g=g + 1, mat=lambda fa, p, hh: np.where(p[:, 2] < -.2, 1.6, 0))


def mushroom_a(s):
    for k, q in enumerate((((.5, -5, 8.7), (4.4, 3.7, 2.4), (.6, -5), 1.2, 1.5), ((-3.8, -2.4, 6), (3.2, 2.8, 2.2), (-3.2, -2.2), 1.2, 1.6), ((4.3, -2, 4.3), (2.7, 2.4, 1.8), (3.6, -1.7), 1, 1.4))): cap(s, *q[0], q[1], CREAM, 1.9, gilled(k, 1.3, 3), *q[2:], spal=CREAM, sbase=2.4, g=k * 4)


def mushroom_b(s): cap(s, 0, -2.4, 7.5, (5.1, 4.2, 3), BROWN, 1.9, gilled(1, 1.5, 2.4), (-.4, -1.6), 1.6, 2.1)


DOTS = [(.1, .2), (.2, .75), (.42, .05), (.4, .38), (.42, .7), (.62, .2), (.62, .53), (.64, .87), (.8, .36), (.8, .02), (.8, .69)]      # how far from the crown, round it


def dotted(seed):
    """orange with pale warts"""
    m = gilled(seed, 1.2, 2.2, patch=.5)
    def f(w, n, p, h):
        out = np.maximum(m(w, n, p, h), -1.1)
        for a, b in DOTS[::seed]: t, e = 2 * math.pi * (b + seed * .13), a * math.pi / 2; out = np.where(((p - np.array([math.cos(t) * math.sin(e), math.sin(t) * math.sin(e), math.cos(e)]) * h) ** 2).sum(1) < .6, -9, out)
        return out
    return f


def mushroom_c(s):
    cap(s, -2, -3.8, 7.9, (5.1, 4.1, 3), FLAME, 2.7, dotted(1), (-2.6, -1.2), 1.3, 1.8); cap(s, 3.5, -2.4, 5.2, (3.5, 3, 2.1), FLAME, 2.7, dotted(2), (2.6, -.8), 1.1, 1.4, g=5)


def mushroom_d(s):
    def f(w, n, p, h): r = np.hypot(p[:, 0] / h[0], p[:, 1] / h[1]); return np.where(p[:, 2] < -.1, 3, np.where(r > .82, 2.2, np.where(r < .3, .9, np.where(hsh(fl(p[:, 0] + 60), fl(p[:, 1] / 2 + 60)) > .8, .7, 0))))
    put(s, "ball", (0, -2.6, 10.6), (6, 4.2, 1.6), CREAM, 2.1, f, None, 1); s.cone((0, -2.6, 12.2), 1.9, .5, CREAM, base=3, g=1); s.rod((0, -1.8, 0), (0, -2.6, 10.4), .95, STEM, base=3.1, g=2)
    s.cyl((0, -2.5, 6), 1.8, .45, CREAM, base=2.6, g=3); s.ball((0, -1.7, 1.6), (1.9, 1.7, 1.8), STEM, base=1.3, g=2, mat=lambda fa, p, h: np.where(p[:, 2] < -.4, 1.5, 0))


def mushroom_ash(s):
    def f(w, n, p, h): b = hsh(fl(w[:, 0] / 1.5 + 60), fl(w[:, 1] / 1.5 + 60), fl(w[:, 2] + 60)); return np.where(p[:, 2] < -h[2] * .15, 3.6, np.where(b > .55, -1, np.where(b < .16, 3, 1.4)))
    for k, q in enumerate((((.4, -4.6, 8.6), (4.4, 3.6, 2.5), (.4, -4.4), 1.2, 1.7), ((-3.3, -3.4, 5.9), (2.7, 2.4, 1.9), (-2.2, -2.4), 1.1, 1.5), ((3.5, -2.2, 4.3), (2.7, 2.4, 1.8), (2.8, -1.4), 1.1, 1.5))): cap(s, *q[0], q[1], ASH, .7, f, *q[2:], spal=ASH, sbase=1.6, g=k * 4)


KEYS = "stone_a stone_b stone_c stone_mossy stone_veined stone_mould mushroom_a mushroom_b mushroom_c mushroom_d mushroom_ash".split()
ALL = {k: globals()[k] for k in KEYS}
ORIGIN = dict(stone_a=(8, 14), stone_b=(8, 13), stone_c=(8, 14), stone_mossy=(8, 15), stone_veined=(8, 15), stone_mould=(8, 14), mushroom_a=(8, 15), mushroom_b=(8, 14), mushroom_c=(8, 15), mushroom_d=(8, 15), mushroom_ash=(8, 15))
TURN = dict(stone_a=(0, -4.4), stone_b=(0, -4.6), stone_c=(.6, -4.4), stone_mossy=(0, -5), stone_veined=(0, -4.6), stone_mould=(0, -4.4), mushroom_a=(0, -3), mushroom_b=(-.2, -2), mushroom_c=(0, -2), mushroom_d=(0, -2), mushroom_ash=(0, -3))
