"""What the four villagers' stories bring to the village: the farmer's scarecrow, the innkeeper's long table, the smith's grindstone, the miller's pinwheel.

Carved twice as fine as the other props: 32 dots to a tile (FINE; bake.py halves them). X right, Y toward the viewer, Z up, in dots; the front of each
stands at Y = 0 or a little behind it. The pinwheel's sails are a model of their own round their hub (HUB of the pole's), for the game to turn."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402

FINE = 2
HUB = (0, -5.2, 50)
WHEELS = "pinwheel_sails",
WOOD = Ramp("c08a56", "a8744c", "8a5a3a", "734430", "582e26", "3f221f")
DEAL = Ramp("dfa565", "c98a50", "ae7344", "915c3e", "734430", "582e26", "3f221f")
HAY = Ramp("fbe08a", "f0c45c", "d8a943", "b6803a", "8c521d", "5e3820")
SACK = Ramp("e8d3ab", "d3b98c", "b99b70", "957650", "6d5238", "3f2f26")
COAT = Ramp("9db4bb", "7f9aa6", "5f7d8c", "48626f", "364a56", "263239")
REDS = Ramp("ef8a62", "d2603f", "ad4233", "85302a", "5c2424", "3a1a1c")
CREAM = Ramp("fff4dc", "f0dcc0", "d9bd98", "b0957a", "806a5c", "4e3f3a")
ROCK = Ramp("cfc4b0", "b3a795", "978b7e", "7a7069", "5e5652", "433d3d", "2c2628")
STEEL = Ramp("f2f4ec", "c9d3d0", "9fabad", "78848a", "566068", "363c44")
GOLD = Ramp("fbe179", "f0bf52", "c8922f", "8d601f", "5a3a1a")
SOIL = Ramp("8a6a4c", "6f523c", "573e30", "432f27", "2e201d")
GREEN = Ramp("a9b45a", "7f9145", "5c7038", "42532e", "2c3a24")
LOAF = Ramp("eab568", "d0914a", "a8683a", "7b452c", "4f2b22")
SOUP = Ramp("e99e4d", "c9743a", "9a4d2c", "6a3324")
PAPER = Ramp("fffbe8", "f4e6c4", "d9c39c", "a68d6e", "6c5640")
WATER = Ramp("cfe2e2", "8fb0b8", "5d828f", "3f5f6e", "2c424f")
BIRD = Ramp("fff2da", "a8683a", "7b4a2e", "4a2f26", "241a1a")
IRON = Ramp("9aa0a0", "62686c", "44484e", "2e3036", "1e1f25", "141419")


def bx(s, x0, x1, y0, y1, z0, z1, pal, **k): return s.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2), pal, **k)


def uv(fa, p, h):
    """dots along a face from its left end, down from its top; its width, its height"""
    hu, hv = np.where(fa == 0, h[1], h[0]), np.where(fa == 2, h[1], h[2])
    return np.where(fa == 0, p[:, 1], p[:, 0]) + hu, hv - np.where(fa == 2, p[:, 1], p[:, 2]), 2 * hu, 2 * hv


def grain(k=0, long=9, amt=1., up=False):
    """wood along the face (up: from top to bottom): long streaks a step off, worn ends, a knot here and there"""
    def f(fa, p, h):
        u, v, w, t = uv(fa, p, h); u, v, w, t = (v, u, t, w) if up else (u, v, w, t); n = hsh(fl((u + 5 * fl(v)) / long + 40), fl(v), fa + k); m = hsh(fl(u / 5 + 40), fl(v / 3), fa + k + 9)
        r = np.where(n < .22, amt, np.where(n > .86, -amt, 0)) + (m < .045) * 1.6; return np.where((u < 1) | (w - u < 1), r + .8, r)
    return f


def boards(cuts, k=0, top=0., pins=()):
    """a top of boards that run along X: dark joints at the depths `cuts` from its front edge, nail heads at the columns `pins`"""
    g = grain(k, 13)
    def f(fa, p, h):
        u, v, w, t = uv(fa, p, h); e = np.where(fa == 2, h[1] - p[:, 1], 0); r = g(fa, p, h) + top; q = np.zeros(len(p))
        for i, a in enumerate(cuts): q = np.where((fa == 2) & (e >= a) & (e < a + 1), 2.6, q); r = np.where((fa == 2) & (e > a + 1), r + (.35 if i % 2 else -.2), r)
        for c in pins: r = np.where((fa == 2) & (fl(u) == c) & (fl(e) % 9 == 4), 3, r)
        return np.where(fa == 2, r + q, r + 1.1)
    return f


def weave(k=0, amt=.8):
    """coarse cloth: threads, now and then a pulled one, folds that fall from the top"""
    def f(fa, p, h):
        a, b = fl(p[:, 0] + 60), fl(p[:, 2] + 60); n = hsh(a, b, k); d = hsh(a // 2, b // 5, k + 3)
        return np.where((a + b) % 2 == 0, .25, -.15) + np.where(n < .08, amt, 0) + np.where(d < .2, .7, np.where(d > .88, -.6, 0))
    return f


def tuft(s, c, n, long, spread, k, down=.2, pal=HAY, r=.55):
    """straws that stand out of `c` to all sides"""
    for i in range(n):
        a = 6.283 * (i + hsh(i, k)) / n; q = long * (.7 + .5 * float(hsh(i, k + 1))); z = -down * q + (float(hsh(i, k + 2)) - .5) * q * .5
        s.rod(c, (c[0] + math.cos(a) * q * spread, c[1] + math.sin(a) * q * spread * .8, c[2] + z), r, pal, base=.4 + 1.8 * float(hsh(i, k + 3)), g=300 + k)


# ---- the farmer: a scarecrow in his old coat, and the sparrow it does not scare
def scarecrow(s):
    y = -9.
    s.ball((0, y, 0), (9, 7, 2.6), SOIL, base=1.2, mat=lambda fa, p, h: np.where(hsh(fl(p[:, 0] + 40), fl(p[:, 1] + 40), 3) < .2, 1.2, np.where(hsh(fl(p[:, 0] / 2 + 40), fl(p[:, 1] / 2 + 40), 4) > .8, -.9, 0)), g=200)
    for x, q, a in ((-6, 2, 18), (7, -3, -26)): s.ball((x, y + q, 1.2), (2.4, 2, 1.7), ROCK, base=1.8, g=201 + int(a))
    s.rod((0, y, 0), (.4, y, 47), 1.7, WOOD, base=1.8, mat=grain(1, 8, up=True), g=203); s.rod((-21.5, y, 35.2), (21.5, y, 37), 1.4, WOOD, base=1.5, mat=grain(2, 8, up=True), g=204)
    tuft(s, (.4, y, 19), 13, 8, .75, 5, .8); tuft(s, (0, y, 1.5), 9, 7, .9, 6, .05)
    # the coat: chest, two tails with torn hems, sleeves that hang from the arms, a patch, the collar
    s.box((0, y + .2, 30.6), (7, 3.9, 6.8), COAT, base=1.5, mat=weave(1), g=210); s.box((0, y + 4.2, 30.6), (.5, .3, 6.6), COAT, base=4, g=210)
    for z in (27.4, 31.6): s.ball((1.6, y + 4.5, z), (.9, .5, .9), GOLD, base=1, g=211)
    for i in range(8):
        x = -7.4 + i * 2.11; L = (7.5, 9.4, 8, 10.6, 9, 11.2, 8.4, 6.8)[i]; q = abs(i - 3.5) / 3.5
        s.box((x, y + .3 + (i % 2) * .5, 24.6 - L / 2), (1.12, 4.3 - q * .6, L / 2), COAT, base=1.5 + (i % 3) * .55, mat=weave(20 + i), g=210)
    for a in (-1, 1):
        for i in range(5):
            x = a * (8.2 + i * 2.2); L = (8.6, 7.8, 8.8, 7.2, 8)[i]; z = 36.4 + x * .042 + 1.9; s.box((x, y + .1, z - L / 2), (1.16, 3.1 - i * .12, L / 2), COAT, base=1.4 + ((i + a) % 3) * .5, mat=weave(40 + i + a), g=212 + a)
        tuft(s, (a * 19, y, 36.4 + a * .8), 8, 6, .85, 11 + a, .35)
    s.box((-3.7, y + 4.4, 28), (2.4, .4, 2.6), REDS, base=1.2, mat=lambda fa, p, h: np.where((np.abs(p[:, 0]) > h[0] - 1) & (fl(p[:, 2] + 40) % 2 == 0), -2, 0), R=Ry(7), g=214)
    s.box((12.6, y + 3.2, 34.4), (1.9, .4, 2), CREAM, base=1.7, mat=lambda fa, p, h: np.where((np.abs(p[:, 2]) > h[2] - 1) & (fl(p[:, 0] + 40) % 2 == 0), 2, 0), R=Ry(-9), g=215)
    tuft(s, (0, y + .8, 38.6), 10, 6.4, .95, 7, .3); s.cyl((0, y, 39), 3.4, 1, WOOD, base=1, mat=lambda fa, p, h: (fl(angle(p) * 4 + p[:, 2]) % 2) * 1.3, g=216)
    # the head: a sack, its eyes two buttons, its mouth sewn
    def face(fa, p, h):
        r = weave(9, .7)(fa, p, h); x, z = p[:, 0], p[:, 2]; front = p[:, 1] > 1; m = front & (np.abs(z + 1.9 - .06 * x * x) < .55) & (np.abs(x) < 3.6)
        r = np.where(m, 3, r); r = np.where(front & (np.abs(z + 1.9 - .06 * x * x) < 1.4) & (np.abs(x) < 3.6) & (fl(x + 40.5) % 2 == 0), 3, r); return np.where((z > 3) & (hsh(fl(x + 50), 2) < .5), r + .6, r)
    s.ball((.3, y + 1, 45), (6.2, 5.6, 6.4), SACK, base=.9, mat=face, g=220)
    for x, r in ((-2.3, 1.), (2.5, 1.1)): s.ball((.3 + x, y + 6.1, 45.6), (r, .8, r), COAT, base=4.6, g=221); s.ball((.1 + x, y + 6.8, 46), (.45, .3, .45), CREAM, base=0, g=221)
    for x in (-3.9, 4.3): s.ball((.3 + x, y + 5, 43.4), (1.3, .9, 1), REDS, base=.6, g=222)
    # his straw hat, pushed back a little, its rim frayed
    with at(s, .6, y - 1.6, 50.4, R=Ry(-7) @ Rx(24)):
        ringed = lambda fa, p, h: np.where(fa == 2, (fl(np.hypot(p[:, 0], p[:, 1]) * 1.0) % 2) * .9, 1) + (hsh(fl(angle(p) * 5 + 30), fl(np.hypot(p[:, 0], p[:, 1]) / 3)) < .2) * .9
        s.cyl((0, 0, 0), 10.4, .7, HAY, base=.8, mat=ringed, g=230)
        for i in range(17):
            a = 6.283 * i / 17 + .1; s.box((math.cos(a) * 10.6, math.sin(a) * 10.6, -.2 - .3 * (i % 2)), (1.4, .7, .5), HAY, base=1 + (i % 3) * .7, R=Rz(math.degrees(a)), g=230)
        s.cyl((0, 0, 2.6), 5.7, 2.4, HAY, base=1, mat=lambda fa, p, h: (fl(p[:, 2] + 40) % 2) * .8 + (hsh(fl(angle(p) * 6 + 30), fl(p[:, 2] + 40)) < .2) * .8, g=231); s.ball((0, 0, 5), (5.5, 5.5, 2.6), HAY, base=.7, mat=lambda fa, p, h: (fl(np.hypot(p[:, 0], p[:, 1])) % 2) * .8, g=231)
        s.cyl((0, 0, 1.5), 6, .95, REDS, base=1.1, g=232)
    # the sparrow on its right arm
    with at(s, -16, y + .6, 39.4, -20):
        s.ball((0, 0, 2.6), (3.9, 2.8, 2.8), BIRD, base=1.3, mat=lambda fa, p, h: np.where((p[:, 2] < .9) & (p[:, 0] < 2.6), -9, np.where((fl(p[:, 0] + 40) % 2 == 0) & (p[:, 2] > .9), 1.2, 0)), g=240); s.ball((-3.2, 0, 5.6), (2.2, 2, 2.1), BIRD, base=1.2, mat=lambda fa, p, h: np.where(p[:, 2] < .5, -9, 0), g=240)
        s.box((4.8, 0, 3.8), (2.6, 1, .5), BIRD, base=2.4, R=Ry(-20), g=240); s.cone((-5.8, 0, 5.5), .8, 1.1, GOLD, base=1, R=Ry(-90), g=241); s.ball((-3.9, 1.7, 6.1), (.55, .5, .55), BIRD, base=5, g=242)
        for x in (-.6, .9): s.rod((x, .4, .7), (x, .4, -.8), .3, BIRD, base=3, g=243)


# ---- the innkeeper: a long table with its benches, laid for whoever comes
def trestle(s, x, y0, y1, top, w=1.7, k=0):
    """an end of the table: a foot along Y, a post, a head, two braces"""
    m = (y0 + y1) / 2; bx(s, x - w, x + w, y0, y1, 0, 2.6, WOOD, base=1.7, mat=grain(k), g=400 + k); bx(s, x - w - .4, x + w + .4, y0 + 1.5, y1 - 1.5, top - 2.6, top, WOOD, base=2.2, mat=grain(k + 1), g=401 + k); bx(s, x - w - .6, x + w + .6, m - 3.4, m + 3.4, 2.6, top - 2.6, WOOD, base=1.8, mat=grain(k + 2, 7, up=True), g=402 + k)
    for a in (-1, 1): s.beam((x, m + a * (y1 - y0) * .4, 3), (x, m + a * 2.6, top * .62), 2, WOOD, base=2.3, g=403 + k)


def bench(s, y0, y1, k):
    for a in (-1, 1):
        for y in (y0 + 1.4, y1 - 1.4): s.beam((a * 33.6, y, 9), (a * 35.4, y + (1 if y > (y0 + y1) / 2 else -1) * .7, 0), 2.4, WOOD, base=1.9, mat=grain(k, 6, up=True), g=420 + k)
    bx(s, -34, 34, (y0 + y1) / 2 - .8, (y0 + y1) / 2 + .8, 4, 5.8, WOOD, base=2.8, g=421 + k); bx(s, -42.6, 42.6, y0, y1, 9, 11.2, DEAL, base=1.1, mat=boards((4.3,), k, .1, (7, 77)), g=422 + k)


def bowl(s, x, y, z, r=3.6, pal=WOOD, inner=SOUP): s.cyl((x, y, z + 1.2), r, 1.2, pal, base=1.4, mat=lambda fa, p, h: np.where(fa == 2, 1.2, (p[:, 2] < 0) * .8), g=450); s.cyl((x, y, z + 2.42), r - .9, .06, inner, base=.7, mat=lambda fa, p, h: (hsh(fl(p[:, 0] + 40), fl(p[:, 1] + 40)) < .25) * -1., g=451)


def mug(s, x, y, z, a=1):
    s.cyl((x, y, z + 2.6), 2.2, 2.6, STEEL, base=1.4, mat=lambda fa, p, h: np.where((fa != 2) & (np.abs(np.abs(p[:, 2]) - 1.7) < .5), 1.4, 0), g=452); s.cyl((x, y, z + 5.24), 1.5, .06, CREAM, base=.2, g=453)
    for u, v in (((1.9, 4.2), (3.8, 3.8)), ((3.7, 4), (3.5, 1.8)), ((3.6, 1.8), (1.9, 1.5))): s.beam((x + a * u[0], y, z + u[1]), (x + a * v[0], y, z + v[1]), .9, STEEL, base=2.6, g=452)


def long_table(s):
    T = 20.6; bench(s, -56, -47.4, 0); [trestle(s, x, -43, -15, T - 2.4, k=10 * i) for i, x in enumerate((-33, 33))]; bx(s, -32, 32, -30, -28, 7, 10, WOOD, base=2.2, mat=grain(8), g=430)
    bx(s, -46, 46, -44, -14, T - 2.4, T, DEAL, base=.8, mat=boards((7, 14.6, 22), 3, 0., (4, 13, 78, 87)), g=431)
    # the runner: cream, a red stripe at each end, its ends hang down
    stripe = lambda fa, p, h: np.where(np.abs(np.abs(p[:, 0]) - 38) < 1.2, 9, 0) + weave(5, .5)(fa, np.stack([p[:, 0], p[:, 2], p[:, 1]], 1), h)
    bx(s, -46.4, 46.4, -34.4, -23.6, T, T + .5, CREAM, base=.7, mat=lambda fa, p, h: np.minimum(stripe(fa, p, h), 1.6), g=432)
    for a in (-1, 1):
        bx(s, min(a * 46, a * 46.7), max(a * 46, a * 46.7), -34.4, -23.6, T - 7.4, T + .4, CREAM, base=1.1, g=432); [bx(s, a * q - 1, a * q + 1, -34.4, -23.6, T + .5, T + .62, REDS, base=1.1, g=433) for q in (36.4, 40)]
        [bx(s, min(a * 46.1, a * 46.9), max(a * 46.1, a * 46.9), y, y + 1, T - 9.2, T - 7.4, REDS, base=1.3, g=434) for y in (-33.6, -31, -28.4, -25.8)]
    # a plaited mat in the middle, where the evening's pot goes
    s.cyl((0, -29, T + 1), 5.8, .6, HAY, base=1, mat=lambda fa, p, h: np.where(fa == 2, (fl(np.hypot(p[:, 0], p[:, 1]) + .4) % 2) * 1.5 + (fl(angle(p) * 5 + 40) % 2) * .5, 1.6), g=440)
    # bread on its board, bowls, mugs, a candle in a dish, and the day's askings, held down by a stone
    with at(s, 17.6, -28.4, T + .5, -9):
        bx(s, -7.6, 7.6, -3.8, 3.8, 0, 1.2, WOOD, base=1.1, mat=grain(31), g=441); s.ball((-1.4, 0, 2.6), (5.2, 3.1, 2.9), LOAF, base=.9, mat=lambda fa, p, h: np.where((fl(p[:, 0] - p[:, 1] * .5 + 40.5) % 3 == 0) & (p[:, 2] > .6), -1, (p[:, 2] < -.4) * .9), g=442)
        s.cyl((5.2, .4, 1.6), 2.2, .5, LOAF, base=0, mat=lambda fa, p, h: np.where(np.hypot(p[:, 0], p[:, 1]) > 1.4, 2, 0), g=443)
    for x, y, r in ((-14, -38.6, 0), (12.4, -39.4, 0), (-6.4, -19.2, 0), (31.6, -20.2, 1)): bowl(s, x, y, T, 3.7, WOOD, SOUP if not r else GREEN)
    for x, y, a in ((-21.4, -39, -1), (20, -20, 1), (2.6, -18.6, 1), (28.6, -39.2, 1)): mug(s, x, y, T, a)
    s.cyl((-15.6, -28.6, T + 1), 3, .5, GOLD, base=1.4, g=444); s.cyl((-15.6, -28.6, T + 4.2), 1.4, 2.9, CREAM, base=.3, mat=lambda fa, p, h: (hsh(fl(angle(p) * 2 + 9), fl(p[:, 2] / 2 + 9)) < .3) * .9, g=445); s.box((-15.6, -28.6, T + 7.6), (.35, .35, .7), SOIL, base=4, g=445)
    ink = lambda k: lambda fa, p, h: np.where((fa == 2) & (fl(p[:, 1] + 40) % 2 == 0) & (np.abs(p[:, 0]) < h[0] - 1.2) & (np.abs(p[:, 1]) < h[1] - 1) & (hsh(fl(p[:, 0] + 40), fl(p[:, 1] + 40), k) < .8), 2.6, 0)
    for x, y, d, k in ((-38.6, -19.4, 12, 1), (-31.2, -19, -9, 2), (-23.4, -19.2, 5, 3)): s.box((x, y, T + .7 + k * .22), (3.1, 4, .12), PAPER, base=.5 + (k == 1) * .5, mat=ink(k), R=Rz(d), g=446 + k)
    s.ball((-34.8, -21.6, T + 2.2), (2, 1.6, 1.4), ROCK, base=2, g=449); bench(s, -9, -.4, 5)


# ---- the smith: a grindstone in its frame, the last blade beside it
def grindstone(s):
    y, z = -17., 23.4; d = 24
    with at(s, -3, y, 0, d):
        # the frame: two rails either side of the wheel on splayed legs
        for a in (-1, 1):
            bx(s, -17.4, 17.4, a * 5.6 - 1.4, a * 5.6 + 1.4, 16.4, 19.6, WOOD, base=1.3, mat=grain(3 + a), g=500 + a)
            for x in (-13.4, 13.4): s.beam((x, a * 5.6, 17), (x * 1.18, a * 8.6, 0), 3, WOOD, base=1.7, mat=grain(9 + a, 7, up=True), g=503 + a)
            bx(s, -14, 14, a * 7.4 - .9, a * 7.4 + .9, 5.2, 7.2, WOOD, base=2.3, g=506 + a); s.box((0, a * 5.6, 21.6), (2.8, 1.5, 2.4), WOOD, base=2.4, g=508 + a)
        for x in (-15.6, 15.6): bx(s, x - 1.2, x + 1.2, -7, 7, 16.8, 19, WOOD, base=2, g=510)
        # the trough under it, water in it
        bx(s, -10.6, 10.6, -4, 4, 5.4, 6.4, WOOD, base=3, g=512)
        for a in (-1, 1): bx(s, -10.8, 10.8, a * 4 - .7, a * 4 + .7, 5.6, 10, DEAL, base=2, mat=grain(20 + a), g=513 + a); bx(s, a * 10.6 - .7, a * 10.6 + .7, -4, 4, 5.6, 10, DEAL, base=2.3, g=516 + a)
        bx(s, -10, 10, -3.3, 3.3, 8.4, 8.7, WATER, base=2, mat=lambda fa, p, h: np.where(hsh(fl(p[:, 0] / 3 + 40), fl(p[:, 1] + 40)) < .2, -1.4, 0), g=518)
        def stone(fa, p, h):
            r = np.hypot(p[:, 0], p[:, 1]); n = hsh(fl(p[:, 0] + 60), fl(p[:, 1] + 60), fl(p[:, 2] + 60)); t = np.where(n < .14, .9, np.where(n > .9, -.8, 0)); q = fl(angle(p) * 7 + 60)
            side = np.where(r > h[0] - 1.2, -.9, np.where(np.abs(r - 8.4) < .5, .9, 0)) + np.where(r < 3.4, 1.6, 0); return np.where(fa == 2, side + t, .5 + (hsh(q, 3) < .25) * .8 + t * .6)
        s.cyl((0, 0, z), 13, 3, ROCK, base=1.2, mat=stone, R=Rx(90), g=520); s.cyl((0, 0, z), 2.6, 8.2, IRON, base=.8, R=Rx(90), g=521); s.box((0, 0, z), (1.6, 3.4, 1.6), WOOD, base=3, g=522)
        # the crank toward the viewer
        with at(s, 0, 8.4, z, R=Ry(-52)): s.box((0, .4, 4), (.9, .7, 5), IRON, base=2.2, g=523); s.cyl((0, 3, 8.6), 1.4, 2.8, DEAL, base=.2, R=Rx(90), g=524)
    # the last blade he forged, leaning on the frame
    a, b = np.array((17.4, -.4, .6)), np.array((8., -5.2, 31)); u = (b - a) / np.linalg.norm(b - a); P = lambda t: tuple(a + u * t)
    s.beam(P(0), P(21.4), 3, STEEL, base=1.1, mat=lambda fa, p, h: np.where(np.abs(p[:, 0]) < .55, 1.5, np.where(p[:, 0] < 0, -1, .3)), g=530); s.beam(P(-1.6), P(.2), 1.6, STEEL, base=1.4, g=530); s.beam(P(23), P(28), 1.8, WOOD, base=3, mat=lambda fa, p, h: (fl(p[:, 2] + 40) % 2) * 1.2, g=531); s.ball(P(29), (1.5, 1.4, 1.5), GOLD, base=1, g=532)
    q = np.array((.97, 0, .22)); s.beam(tuple(np.array(P(22)) - q * 4.6), tuple(np.array(P(22)) + q * 4.6), 1.9, GOLD, base=1, g=533)
    # sparks' ash and chips under it
    for x, q, r in ((-20, -5, 1.6), (4, -1.6, 1.1), (-9, -2.6, 1.3)): s.ball((x, q, .4), (r, r * .8, r * .6), ROCK, base=2.2, g=540)


# ---- the miller: a pinwheel on a pole, the still days cut into it
def pinwheel(s):
    x, y, z = HUB; y -= 5
    for i, (a, q, r) in enumerate(((-4.6, 3, 2.8), (3.8, 4.2, 3.1), (5.6, -1.6, 2.6), (-5, -2.6, 2.9), (-.4, 5.4, 2.4), (.6, -4.6, 2.7))): s.ball((a, y + q, 1.2), (r, r * .85, r * .72), ROCK, base=1.3 + (i % 3) * .4, mat=lambda fa, p, h: np.where(hsh(fl(p[:, 0] + 40), fl(p[:, 1] + 40), fl(p[:, 2] + 40)) < .18, .9, 0), g=600 + i)
    def cut(fa, p, h):
        r = grain(4, 8, .8, up=True)(fa, p, h); t = fl(p[:, 2] + h[2]); front = (fa == 1) & (p[:, 1] > 0); u = fl(p[:, 0] + h[0]); days = front & (t > 11) & (t < 34) & (t % 9 < 6) & (t % 2 == 0) & (u > 1); return np.where(days, 3.4, r)
    s.box((0, y, z / 2 - .5), (2, 1.9, z / 2 - .5), WOOD, base=2, mat=cut, g=610); s.box((0, y, z - .4), (2.6, 2.5, 1.2), WOOD, base=1.3, g=611)
    s.rod((0, y + 1, z), (0, HUB[1], z), .8, STEEL, base=3, g=613)


def pinwheel_sails(s):
    """four folded sails about 0, 0, 0, red and cream; they turn in the plane of X and Z"""
    for i in range(4):
        pal = REDS if i % 2 == 0 else CREAM
        with at(s, R=Ry(90 * i + 14)):
            # a kite folded to the hub: each strip a dot and a half high, its lit fold in front, its shaded back behind
            for j in range(9):
                z = 1.6 + j * 1.75; w = 1.6 + j * 1.05 if j < 7 else (8.4 - (j - 6) * 3.1); s.box((w * .5 - .4, .5 - j * .1, z), (w * .55 + .4, .45, .95), REDS if i % 2 and j == 6 else pal, base=.8 + (j < 2) * .8, mat=lambda fa, p, h, j=j: np.where(p[:, 0] > h[0] - 1, 1.3, np.where(p[:, 0] < -h[0] + 1, -.8, 0)), g=620 + i)
                if j < 7: s.box((-.6 - (6 - j) * .12, -.6, z), (.9 + j * .1, .4, .95), pal, base=2.6, g=630 + i)
            s.beam((0, -1.2, 1), (0, -1.2, 15.4), .9, WOOD, base=3, g=640 + i)
    s.cyl((0, .8, 0), 2.6, 1, GOLD, base=1, R=Rx(90), mat=lambda fa, p, h: np.where(np.hypot(p[:, 0], p[:, 1]) < 1.1, 2, 0), g=650)


ORIGIN = dict(scarecrow=(24, 45), long_table=(32, 45), grindstone=(24, 45), pinwheel=(24, 45), pinwheel_sails=(24, 24))
ALL = {"scarecrow": scarecrow, "long_table": long_table, "grindstone": grindstone, "pinwheel": pinwheel, "pinwheel_sails": pinwheel_sails}
