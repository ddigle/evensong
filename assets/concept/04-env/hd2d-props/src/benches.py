"""The workbench and the anvil for the look whose picture is of whole dots, four to a px: models of their own under the key of the older one with "_ma" behind it
(Solids3D.mesh takes them there). The older ones (stations.py) are big plain shapes after a 48x48 sprite, their plane half as long as a man is tall; these are of a size
with the people and the village's own things, out of weathered boards, and everything on them is drawn in dots.

Their ground is the older ones': three cells and two. A material here gives a step of its ramp itself (base 0), not how far off one; where a ramp has a second colour
(rust, moss) it stands behind the dark end. Flat things (a saw, tongs) are sheets cut out of the picture, a dot thick each, one on the other (plate).

Colours: what lies level comes out warmer and brighter in the game by day than it is here, what faces the viewer a third darker (dots.py)."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402
from rough import soft  # noqa: E402

BOARD = Ramp("c2a48c", "a98a73", "8f715d", "765a4a", "5d453a", "44312c", "2c1f20")          # weathered boards: what is out in the rain all year
TIMBER = Ramp("a68a75", "8c6f5c", "73594a", "5c463b", "46342e", "332624", "231a1c")       # their posts and rails
HANDLE = Ramp("d9a87c", "b98259", "96623f", "714630", "4c2e25", "311f1e")       # wood that a hand has rubbed
SHAVING = Ramp("f0dcb8", "dcbf94", "b9966d", "8c6a4e")
STEEL = Ramp("f2f4ee", "cfd4d2", "a7adb0", "7f858c", "5d616b", "43454f", "2e2f39")
IRON = Ramp("c9cbc8", "9b9da0", "767880", "5a5b65", "44444f", "33323d", "24232d", "7a5340", "5a3c33")      # and its rust (7, 8)
SAWN = Ramp("dcbf9c", "c3a07c", "a68262", "87664d", "674b3b", "49342d")
BARK = Ramp("93796a", "77604f", "5e4a3f", "483832", "352928", "241c1f", "7f8c46", "5f7238", "44572f")     # and its moss (6..8)
WATER = Ramp("cfe3ea", "7fa3bd", "4c6f94", "33507a", "243a60", "1a2946")
RUST, MOSS = 7., 6.
ALONG = {0: (1, 2), 1: (0, 2), 2: (0, 1)}


def bx(s, x0, x1, y0, y1, z0, z1, pal, mat, **k): return s.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2), pal, mat=close(mat), base=0, **k)
def close(mat): mat.dots = mat; return mat                # it is the same in px and in dots
def speck(p, k=0, a=.25): return hsh(*(fl(p[:, i] / a + 400) for i in range(3)), k)
def level(v, low=0, high=6): return np.clip(v, low, high) + .15          # (.15: mesh3d.LIFT back)


def wood(k, way, tone=2., knots=1, worn=1.):
    """a board or a post whose grain runs along axis `way`: long streaks, a knot with the grain bent round it, splits from its ends, edges rubbed pale, the lower ones dark"""
    def f(fa, p, h):
        fa = np.asarray(fa); a = p[:, way]; v = np.full(len(p), tone); q = p + 37. * k
        for face in range(3):
            m = fa == face
            if not m.any(): continue
            u, w = ALONG[face]; e = np.minimum(h[u] - np.abs(p[m, u]), h[w] - np.abs(p[m, w])); n = soft(q[m], .9, 7)
            if face == way:          # the end of it: rings, a split from the middle
                r = np.hypot(p[m, u] + h[u] * .3, p[m, w] * 1.2 - h[w] * .4); x = tone + .5 + (np.sin(r * 5 + n * 3) > .2) * .9 + (np.abs(p[m, u] * .7 - p[m, w] + (n - .5)) < .16) * 1.6 - (e < .25) * .8
            else:
                c = p[m, w if u == way else u]; t = a[m]; bend = np.zeros(len(t)); ring = np.zeros(len(t))
                for i in range(knots):
                    if hsh(k, i, face) < .35: continue
                    ta = (hsh(k, i, 1) * 2 - 1) * h[way] * .8; ca = (hsh(k, i, 2) * 2 - 1) * (h[w] if u == way else h[u]) * .55; d = np.hypot((t - ta) / 1.9, c - ca)
                    bend += np.sign(c - ca + 1e-6) * .9 * np.exp(-(d / 1.1) ** 2); ring = np.where(d < .34, 2.6, np.where(d < .6, .9, ring))
                c = c + bend + .25 * np.sin(t * .35 + k); g = np.stack([t / 7.5, c / .62, np.full(len(t), face * 9.)], 1) + 37. * k; s = soft(g, 1, 3); s2 = soft(g * (.5, 2.1, 1), 1, 4)
                x = tone + (face != 2) * .5 + (s - .5) * 2.5 + (s2 - .5) * 1.5 + ring; x = np.where((s2 > .82) & (s > .45), x + 1.3, x)
                end = h[way] - np.abs(t); split = hsh(fl(c / .5 + 90), np.sign(t) + 2, k) < .22; x = np.where(split & (end < 1.2 + 2.6 * hsh(fl(c / .5 + 90), 3, k)), x + 1.7, x)
                edge = e < .2 + .5 * n * worn
                x = np.where(edge, x - 1.1 * worn, x) if face == 2 else np.where((h[2] - p[m, 2] < .2 + .35 * n) & (way != 2), x - 1.3 * worn, np.where((p[m, 2] + h[2] < .2 + .4 * n), x + 1.4, np.where(edge & (way == 2), x - .8 * worn, x)))
            v[m] = x
        return level(v)
    return f


def iron(k, tone=3.2, bright=1., rust=.2):
    """black iron from the hammer: dull planes, pits, its edges rubbed bright, rust in the hollows"""
    def f(fa, p, h):
        fa = np.asarray(fa); q = p + 23. * k; v = tone + (soft(q, 1.6, 2) - .5) * 1.7 + (soft(q, .55, 3) - .5) * 1.1; n = soft(q, .8, 5); e = np.full(len(p), 9.)
        for face in range(3):
            m = fa == face; u, w = ALONG[face]; e[m] = np.minimum(h[u] - np.abs(p[m, u]), h[w] - np.abs(p[m, w]))
        v = np.where(fa == 2, v - .9, v); v = np.where(e < .18 + .35 * n, v - 1.5 * bright, v); v = np.where((fa != 2) & (p[:, 2] + h[2] < .25), v + 1.2, v); v = np.where(speck(p, k) > .965, v + 1, v); red = (soft(q, 1.3, 9) < rust) & (e > .3)
        return np.where(red, RUST + .15 + (n > .5), level(v))
    return f


def face(k):
    """the anvil's face: ground steel, scuffed along it, its edges chipped and white"""
    def f(fa, p, h):
        fa = np.asarray(fa); n = soft(p + 7. * k, .7, 5); e = np.minimum(h[0] - np.abs(p[:, 0]), h[1] - np.abs(p[:, 1])); s = soft(np.stack([p[:, 0] / 3.2, p[:, 1] / .5, p[:, 2] * 0], 1) + k, 1, 3)
        top = 2.4 + (s - .5) * 2.2 + (soft(p, 1.8, 4) - .5) * 1.4; top = np.where(e < .2 + .3 * n, .8, top); return level(np.where(fa == 2, top, np.where(h[2] - p[:, 2] < .3, 1.4, 3.4 + (n - .5) * 1.6)))
    return f


def round_iron(k, tone=3.):
    """a horn or a rod: bright along its back, dark under it"""
    def f(fa, p, h):
        q = p + 11. * k; a = np.sin(angle(p)); return level(tone - a * 1.9 + (soft(q, 1.1, 2) - .5) * 1.4 - (speck(p, k) > .96) * 1.)
    return f


def stump(r):
    """a round of oak: rings on it with a split to the heart and the scars of the axe; its bark in plates with deep furrows, moss low on it"""
    def f(fa, p, h):
        fa = np.asarray(fa); x, y = p[:, 0], p[:, 1]; d = np.hypot(x + .5, y * 1.04 - .3); th = np.arctan2(y, x); n = soft(p, 1.1, 5); wob = soft(np.stack([np.cos(th) * 2, np.sin(th) * 2, th * 0], 1), 1, 6)
        top = 1.5 + (np.sin(d * 4.6 + wob * 3.5) > .25) * .9 + (n - .5) * 1.3 + (d / r) ** 3 * .6
        for t0, w, l in ((.5, .2, .1), (2.3, .15, .45), (4.4, .15, .4), (5.6, .2, .3)): c = np.abs(np.sin(th - t0) * d); top = np.where((np.cos(th - t0) > 0) & (c < w * (.4 + d / r)) & (d > r * l), 4.4, top)
        scar = np.abs(x * .5 + y * .87 - 4.9) < .16; top = np.where(scar & (np.abs(x - 1.5) < 2.4), 3.9, top); top = np.where(d > r - .75 - .3 * n, 2.9 + (n > .5), top); top = np.where(d > r - .3, .3, top)
        return level(top, 0, 5)
    return f


def bark(k, high):
    def f(fa, p, h):
        a = angle(p); r = h[0]; u = a * r; z = p[:, 2]; n = soft(np.stack([np.cos(a) * r, np.sin(a) * r, z], 1) + k, 1.2, 4); m = soft(np.stack([np.cos(a) * r, np.sin(a) * r, z * .45], 1) + 3. * k, 1.5, 8)
        x = u + (soft(np.stack([u * 0, z, u * 0], 1) + k, 1.7, 6) - .5) * 1.5; cell = fl(x / 1.45 + 60); f_ = x / 1.45 + 60 - cell; row = fl(z / (2.1 + 1.6 * hsh(cell, k)) + 9 * hsh(cell, k, 2) + 20); q = z / (2.1 + 1.6 * hsh(cell, k)) + 9 * hsh(cell, k, 2) + 20 - row
        v = 2.1 + (hsh(cell, row, k) - .5) * 1.3 + (n - .5) * 1.6; v = np.where(f_ < .2, 4.9, np.where(f_ < .36, v - 1.1, np.where(f_ > .86, v + 1., v))); v = np.where(q < .1, 4.3, v); v = np.where(h[2] - z < .5, 1.1, v)
        v = np.where(z + h[2] < .6 + .7 * n, 5, v); green = m + (z + h[2]) / (2 * h[2]) * .55 < .5; return np.where(green & (f_ > .2), MOSS + .15 + np.clip(1.2 - (n - .35) * 4, 0, 2), level(v, 0, 5))
    return f


def stave(k, r):
    """the bucket's staves, wet and dark at the foot"""
    def f(fa, p, h):
        a = angle(p); u = a / (2 * np.pi) * 13 + 20; i = fl(u); n = soft(np.stack([u * 3, p[:, 2] * .4, u * 0], 1) + k, 1, 3); v = 2.1 + (hsh(i % 13, k) - .5) * 1.5 + (n - .5) * 2.2; v = np.where(u - i < .13, 5, v); return level(np.where(p[:, 2] + h[2] < 1.2, v + 1.1, np.where(h[2] - p[:, 2] < .3, v - 1.4, v)))
    return f


def water(fa, p, h):
    d = np.hypot(p[:, 0], p[:, 1]); v = 3.2 + (soft(p * (1, 2.2, 1), 1.3, 2) - .5) * 2.4 + (d > h[0] - .6) * 1.3; return level(np.where((np.abs(p[:, 1] - .9 + .15 * p[:, 0]) < .2) & (np.abs(p[:, 0] + .5) < 1.1), 0, v), 0, 5)


def plain_(v): return lambda fa, p, h: np.full(len(p), v + .15)


def plate(s, x0, x1, y0, y1, z, f, n=2, pal=STEEL, **k):
    """n dots thick: f(x, y, i) -> (the step of `pal`, where there is anything) of layer i, the last the uppermost"""
    for i in range(n):
        def fine(o, axis, sign, p, shape, i=i):
            if (axis, sign) != (2, 1): return np.zeros((*shape, 4), np.uint8)
            q = (p - o["c"]) @ o["R"]; v, on = f(q[:, 0] + (x1 - x0) / 2, q[:, 1] + (y1 - y0) / 2, i); c = pal.rgb[np.clip(np.round(v), 0, len(pal.rgb) - 1).astype(int)]
            return np.dstack([c.reshape(*shape, 3), on.reshape(shape) * np.uint8(255)]).astype(np.uint8)
        bx(s, x0, x1, y0, y1, z + .25 * i, z + .25 * (i + 1), pal, plain_(2), **k); s.o[-1]["fine"] = fine


# ---- the workbench
def workbench(s):
    T, H = 10.2, 12.2                  # the boards' underside and their top: as high as a man's hip (a px of height is 1.17 of one along the ground in the game)
    for i, (x, y) in enumerate(((-17.4, -15.2), (16.2, -15.2), (-17.4, -4), (16.2, -4))):
        bx(s, x - 1.6, x + 1.6, y - 1.5, y + 1.5, 0, T, TIMBER, wood(20 + i, 2, 1.9), g=100 + i)
    for i, y in enumerate((-15.4, -3.8)): bx(s, -19, 18, y - .8, y + .8, T - 2.4, T - .1, TIMBER, wood(30 + i, 0, 2.2), g=110)           # the rails under the top
    for i, x in enumerate((-17.4, 16.2)): bx(s, x - .8, x + .8, -14, -5, 2.4, 4.2, TIMBER, wood(34 + i, 1, 2.4), g=111)
    for i, y in enumerate((-14.4, -11.4, -8.2, -5.2)): bx(s, -16 + .5 * (i % 2), 15 - .7 * (i % 3), y - 1.35, y + 1.3, 4.2, 5, BOARD, wood(40 + i, 0, 3.6, worn=.3), g=112)        # the shelf
    for i, (y0, y1, a, b) in enumerate(((-17.6, -13.5, -20.4, 19.8), (-13.1, -9.3, -21, 19.2), (-8.9, -5.1, -20.2, 20), (-4.7, -1.2, -20.8, 19.5))):        # the top: four boards, no two as long
        bx(s, a, b, y0, y1, T, H + .12 * (i % 2), BOARD, wood(50 + i, 0, 1.7 + .35 * (i % 2)), g=120 + i)
    bx(s, -19.5, 18.6, -17, -1.8, T + .1, T + .8, BOARD, plain_(5.6), g=124)            # what is dark between them
    for x in (-17.4, 16.2):          # nails
        for y in (-15.5, -11.2, -7, -3): s.box((x + .3 * (y > -8), y, H + .2), (.38, .38, .1), IRON, base=0, mat=close(lambda fa, p, h: np.where((p[:, 0] < 0) & (p[:, 1] < 0), 1., 5) + .15), g=125)
    below(s); vise(s, H); tools(s, H + .15)


def below(s):
    """on the shelf: boards put by, a keg of nails, a folded sack"""
    for i, (a, b, y, z) in enumerate(((-14.6, 3, -10.6, 5), (-13.8, 4.4, -8.8, 6), (-15, 1.6, -11.2, 7))): bx(s, a, b, y - 2.6, y + 2.6, z, z + 1, BOARD, wood(60 + i, 0, 1.5 + .4 * i), g=130 + i)
    s.cyl((10.4, -7.8, 6.8), 2.5, 1.8, HANDLE, base=0, mat=close(stave(5, 2.5)), g=133)
    for z in (5.6, 7.9): s.cyl((10.4, -7.8, z), 2.62, .25, IRON, base=0, mat=close(round_iron(3, 3.4)), g=134)
    s.cyl((10.4, -7.8, 8.66), 2.1, .08, IRON, base=0, mat=close(lambda fa, p, h: np.where(speck(p, 4, .5) < .3, 1.6, np.where(speck(p, 5) < .3, 3., 5.6)) + .15), g=135)


def vise(s, H):
    """a leg vise on the front of it: the jaw, its screw and the bar through that"""
    bx(s, -13.4, -9.8, -1.1, .3, 1.6, H + .2, HANDLE, wood(70, 2, 2.4, worn=1.3), g=140); bx(s, -13.2, -10, -1.2, -.6, H - 2.6, H + .3, IRON, iron(7, 3), g=141)
    s.rod((-11.6, .3, 8), (-11.6, 1.3, 8), .75, IRON, base=0, mat=close(round_iron(5, 2.6)), g=142); s.rod((-14.2, 1, 6.9), (-9, 1, 9.1), .36, IRON, base=0, mat=close(round_iron(6, 2.4)), g=142)
    for p in ((-14.3, 1, 6.85), (-8.9, 1, 9.15)): s.ball(p, (.6, .6, .6), IRON, base=0, mat=close(lambda fa, p, h: level(2.6 - p[:, 2] * 3)), g=142)


def tools(s, Z):
    # a board being planed, and the plane on it
    bx(s, -9, 8.6, -14.6, -11.2, Z - .1, Z + .9, SHAVING, wood(80, 0, 1.1, 0, .7), g=150)
    with at(s, 2.2, -12.9, Z + .9, 4):
        bx(s, -3.6, 3.6, -1, 1, 0, 1.5, HANDLE, wood(81, 0, 2.2, 0, 1.2), g=151); bx(s, -3.7, 3.7, -1.05, 1.05, 0, .3, STEEL, iron(8, 2.4, 1, 0), g=151)
        s.beam((-.3, 0, 1.2), (.9, 0, 3.1), 1.3, STEEL, base=0, mat=close(iron(9, 1.6, 1, 0)), g=152); s.ball((-2.5, 0, 2.1), (.75, .75, .75), HANDLE, base=0, mat=close(lambda fa, p, h: level(1.6 - p[:, 2] * 2.2 + p[:, 0] * .8, 0, 5)), g=152)
        s.beam((2.2, 0, 1.4), (2.9, 0, 3.2), .9, HANDLE, base=0, mat=close(wood(82, 2, 1.9, 0)), g=153)

    def saw(x, y, i):
        t = x / 8.6; top, low = 1.35 - .75 * (1 - t) * (x < 8.6), 2.7 + .3 * t; tooth = (fl(x * 4) % 3 == 0) * .25; blade = (x > .2) & (x < 8.8) & (y > 2.2 - 1.15 * t - .35) & (y < 3.1 - tooth)
        grip = (x >= 8.4) & (x < 12.3) & (y > .5) & (y < 3.9) & ~((x > 9.7) & (x < 11.2) & (y > 1.5) & (y < 2.9)) & ~((x > 11.5) & ((y < .9) | (y > 3.5))) & ~((x < 9) & (y > 3.5)); n = soft(np.stack([x / 2.5, y / .6, x * 0], 1), 1, 3)
        v = np.where(y > 2.8 - tooth, .2, np.where(y < 2.2 - 1.15 * t - .1, 1.1, 2 + (n - .5) * 2)) + (i == 0) * 2.6; return np.where(grip, np.where(i == 0, 11, np.where((y < .8) | ((y > 2.9) & (y < 3.15)), 7.2, 8.6 + (n - .5) * 2)), v), blade | grip
    both = type("P", (), {})(); both.rgb = np.concatenate([STEEL.rgb, HANDLE.rgb]); both.slot = np.zeros(len(both.rgb), np.uint8)
    with at(s, 3.4, -5.4, Z, -17): plate(s, -2, 10.6, -2.1, 2.1, 0, saw, 3, both, g=154)
    # a mallet, two chisels, a square
    with at(s, -5, -5.2, Z, 24):
        bx(s, -1.5, 1.5, -1.9, 1.9, 0, 2.3, HANDLE, wood(83, 1, 1.9, 1, 1.3), g=155); s.rod((1.4, 0, 1.1), (7.2, 0, .55), .5, HANDLE, base=0, mat=close(lambda fa, p, h: level(1.8 - np.sin(angle(p)) * 1.5, 0, 5)), g=155)
    for i, (x, y, d) in enumerate(((-16.4, -13.8, 8), (-16, -11, -6))):
        with at(s, x, y, Z, d):
            s.rod((0, 0, .6), (2.7, 0, .6), .62, HANDLE, base=0, mat=close(lambda fa, p, h: level(1.5 - np.sin(angle(p)) * 1.6 + (np.abs(p[:, 2]) > 1.1) * 1.5, 0, 5)), g=156)
            bx(s, 2.7, 6, -.42, .42, .3, .6, STEEL, lambda fa, p, h: np.where(p[:, 0] > 1.2, 0., 2.) + (p[:, 1] > .1) * 1. + .15, g=156)
    # shavings: curls, and crumbs of them
    for i, (x, y, d, r) in enumerate(((-11, -9.6, 30, .8), (-2.4, -9.3, -40, .65), (11.6, -12.6, 70, .8), (14, -9.8, 10, .6), (-8.3, -15.9, -20, .65), (9.4, -15.8, 60, .6))):
        with at(s, x, y, Z, d): s.rod((0, -.7, r), (0, .7, r), r, SHAVING, base=0, mat=close(lambda fa, p, h: np.where(np.asarray(fa) == 2, np.where(np.hypot(p[:, 0], p[:, 1]) < h[0] * .55, 3., 1.), 1. - np.sin(angle(p)) * .9 + (fl(p[:, 2] * 4) % 3 == 0) * .6) + .15), g=160 + i)
    def crumbs(x, y, i): n = hsh(fl(x * 4 / 3), fl(y * 2), 77); near_ = np.exp(-((x - 20) / 15) ** 2 - ((y - 5) / 5) ** 2); return hsh(fl(x * 4), fl(y * 4), 5) * 2.4, n < .09 * near_
    plate(s, -20, 19, -17, -1.6, Z - .02, crumbs, 1, SHAVING, g=170)


# ---- the anvil on its stump, its bucket and its tongs
def anvil(s):
    X, Y, B = -5, -9.6, 6; R = 7.3
    s.cyl((X, Y, B / 2), R, B / 2, BARK, base=0, mat=close(lambda fa, p, h: np.where(np.asarray(fa) == 2, 3., bark(3, B)(fa, p, h))), g=200); s.cyl((X, Y, B + .06), R - .25, .08, SAWN, base=0, mat=close(stump(R - .25)), g=201)
    for a, l, w in ((.3, 2.6, 2.2), (1.35, 2.2, 2.6), (2.5, 2.8, 2.2), (3.7, 2, 2.4), (5.4, 2.2, 2.2)): c, n = math.cos(a), math.sin(a); s.beam((X + c * (R - 1), Y + n * (R - 1), 1.7), (X + c * (R + l - .6), Y + n * (R + l - .6), .1), w, BARK, base=0, mat=close(wood_bark(a)), g=202)
    s.cyl((X, Y, B - 1.5), R + .18, .55, IRON, base=0, mat=close(lambda fa, p, h: np.where(hsh(fl(angle(p) * 1.9 + 9), 3) > .5, 0, .8) + np.where(np.abs(p[:, 2]) > .3, 1.6, 3.2) + .15), g=203)         # the band that holds it
    Z = B + .1
    for k, (x0, x1, y, z0, z1) in enumerate(((-4.6, 5, 2.9, 0, .8), (-4, 4.4, 2.5, .8, 1.3), (-3.2, 3.6, 2, 1.3, 1.8), (-2.5, 2.9, 1.65, 1.8, 2.4), (-2.1, 2.5, 1.45, 2.4, 3.2), (-2.5, 2.9, 1.6, 3.2, 3.7), (-3.1, 3.9, 1.8, 3.7, 4.2), (-3.5, 5, 2, 4.2, 4.7))): bx(s, X + x0, X + x1, Y - y, Y + y, Z + z0, Z + z1, IRON, iron(k + 2, 4.5 - .08 * k, .9 if k in (0, 7) else .2, .2), g=210)
    bx(s, X - 3.6, X + 5.6, Y - 2.1, Y + 2.1, Z + 4.7, Z + 6.2, IRON, iron(21, 4.3, .5, .14), g=211); bx(s, X - 3.5, X + 8.4, Y - 2, Y + 2, Z + 6.2, Z + 7, STEEL, face(1), g=211); bx(s, X + 5.6, X + 8.3, Y - 1.8, Y + 1.8, Z + 5.1, Z + 6.2, IRON, iron(22, 4.5, .5, .14), g=211)
    bx(s, X - 5, X - 3.5, Y - 1.7, Y + 1.7, Z + 4.9, Z + 6.5, IRON, iron(23, 3.5, .8, 0), g=212)
    s._span("cone", (X - 4.6, Y, Z + 5.1), (X - 11.4, Y, Z + 6.5), 1.85, IRON, dict(base=0, mat=close(round_iron(2, 3.9)), g=213)); s._span("cyl", (X - 6, Y, Z + 5.6), (X - 9.6, Y, Z + 6.2), .8, IRON, dict(base=0, mat=close(round_iron(4, 3.1)), g=213))
    bx(s, X + 6.6, X + 7.4, Y - .4, Y + .4, Z + 7, Z + 7.04, IRON, plain_(6), g=214)      # the hardy hole
    # the hammer, on the stump before it: on the anvil's face its head and the iron were one grey heap
    with at(s, X - 3.6, Y + 4.5, Z, 8):
        bx(s, -1, 1, -1.9, 1.7, 0, 1.7, IRON, iron(31, 2.9, 1.2, 0), g=215); s.rod((.6, 0, .9), (7.4, 0, 1.3), .42, HANDLE, base=0, mat=close(lambda fa, p, h: level(1.6 - np.sin(angle(p)) * 1.5, 0, 5)), g=216)
    bucket(s, 10.4, -7.6)
    # tongs hung over the band by their jaws: two legs side by side, their ends bent apart
    for d in (-1, 1):
        s.rod((X + 4.5 + .45 * d, Y + 6.9, B + .5), (X + 4.5 + .5 * d, Y + 7.2, B - 2.6), .32, IRON, base=0, mat=close(round_iron(8, 3.6)), g=220); s.rod((X + 4.5 - .5 * d, Y + 7.2, B - 2.6), (X + 4.5 - .95 * d, Y + 7.9, .5), .32, IRON, base=0, mat=close(round_iron(9, 3.6)), g=220)
    s.cyl((X + 4.5, Y + 7.3, B - 2.6), .6, .3, IRON, base=0, mat=close(round_iron(9, 2.6)), g=220, R=np.array([[1., 0, 0], [0, 0, -1.], [0, 1., 0]]))


def wood_bark(k):
    def f(fa, p, h): a = np.where(np.asarray(fa) == 0, p[:, 1], p[:, 0]); n = soft(p + 9. * k, 1.1, 3); return level(2.2 + (hsh(fl(a / .5 + 90), fl(p[:, 2] / 2.2 + 50), 3) - .5) * 2 + (n - .5) * 2, 0, 5)
    return f


def bucket(s, x, y):
    R, H = 4.3, 6.4
    s.cyl((x, y, H / 2), R, H / 2, TIMBER, base=0, mat=close(lambda fa, p, h: np.where(np.asarray(fa) == 2, np.where(np.hypot(p[:, 0], p[:, 1]) > R - .75, .8, 5.) + .15, stave(2, R)(fa, p, h))), g=230)
    for z in (1.4, 4.8): s.cyl((x, y, z), R + .14, .42, IRON, base=0, mat=close(lambda fa, p, h: level(2.9 + (np.abs(p[:, 2]) > .25) * 1.1 - (hsh(fl(angle(p) * 3 + 20), 4) > .7) * 1.3)), g=231)
    s.cyl((x, y, H + .03), R - .72, .05, WATER, base=0, mat=close(water), g=232)
    for a in (-1, 1): bx(s, x + a * (R - .4) - .5, x + a * (R - .4) + .5, y - .8, y + .8, H - .5, H + 1.7, TIMBER, wood(91 + a, 2, 1.8, 0), g=233)
    s.rod((x - R + .4, y, H + 1.1), (x + R - .4, y, H + 1.1), .4, HANDLE, base=0, mat=close(lambda fa, p, h: level(1.9 - np.sin(angle(p)) * 1.5, 0, 5)), g=233)


ALL = {"workbench_ma": workbench, "anvil_ma": anvil}
ORIGIN = {k: (24, 46) for k in ALL}
