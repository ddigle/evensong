"""The crafting stations as solids: workbench, anvil, alchemy table, relic bench; after game/art/fable/stations/<key>_f01.png (48x48).

Origin: the ground at the bottom of row 45, column 24. Their tops lie level, their backs at Y = -15 to -21. Nothing here shines by itself; the
relic bench's candle burns with the game's own flame sprite, whose foot is FLAME."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, angle, fl, hsh  # noqa: E402
import dots  # noqa: E402

DEAL = Ramp("dfa565", "c98a50", "ae7344", "915c3e", "734430", "582e26", "3f221f")      # the workbench's boards
OAK = Ramp("d7804e", "ae7344", "915c3e", "734430", "582e26", "3f221f")
STEEL = Ramp("b9c6bd", "c4bbae", "9c948c", "77706c", "6c5d58", "534445")
IRON = Ramp("c4bbae", "9c948c", "77706c", "6c5d58", "534445", "322f39")
STUMP = Ramp("c7a482", "a08973", "ae7344", "915c3e", "734430", "582e26", "3f221f")        # sawn (0..3), bark (3..6)
COPPER = Ramp("f6c567", "e99e4d", "d7804e", "bf5e3d", "8a4032", "582e26")
REDS = Ramp("b9c6bd", "c4bbae", "9c948c", "d7804e", "bf5e3d", "8e2a22")        # glass (0..2) and what is in it (3..5)
AMBER = Ramp("b9c6bd", "e8d3ab", "9c948c", "f6c567", "e99e4d", "d7804e")
HERB = Ramp("6a8f3c", "46692e", "2f4a22")
WAX = Ramp("e8d3ab", "d8bf96", "c7a482")
GOLD = Ramp("f5d972", "f6c567", "d8a943", "cc8630", "ae7344", "582e26", "3f221f")
LIGHT = (9, .05), (6.4, .09), (4, .15)          # the rounds of its light on the cloth: how far, how bright
FLAME = (14, -12.7, 20.8)          # the foot of the relic bench's flame: sprite px (38, 19), the middle of the lower edge of its 4x7 frame at (36, 12)


def bx(s, x0, x1, y0, y1, z0, z1, pal, mat=plain, **k): return s.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2), pal, mat=mat, **k)


def uv(fa, p, h):
    """whole px along a face from its left end, down from its top, and its width"""
    hu = np.where(fa == 0, h[1], h[0]); hv = np.where(fa == 2, h[1], h[2]); return fl(np.where(fa == 0, p[:, 1], p[:, 0]) + hu), fl(hv - np.where(fa == 2, p[:, 1], p[:, 2])), fl(2 * hu)


def grain(seed=0, n=5, amt=1.):
    """wood along X or Y: now and then a streak one step off"""
    def f(fa, p, h): u, d, w = uv(fa, p, h); q = hsh(fl((u + 7 * d) / n), d, fa + seed); return np.where(q < .16, amt, np.where(q > .9, -amt, 0))
    return f


def board(seams, face, top=1., lip=-1.):
    """a table's top: seams (from its front edge, px deep, two wide), pale ends; its front edge by the rows of `face`"""
    def f(fa, p, h):
        u, d, w = uv(fa, p, h); e = h[1] - p[:, 1]; r = top + grain(3, 9)(fa, p, h) * (hsh(fl(u / 9), d) < .5); k = 0 * d
        for a in seams: k = np.maximum(k, (e >= a) & (e < a + 2))
        r = np.where(k > 0, top + 1, r); r = np.where((u == 0) | (u == w - 1), top + lip + k, r); return np.where(fa == 2, r, np.asarray(face)[np.clip(d, 0, len(face) - 1)])
    return f


def post(fa, p, h):
    """a leg: a long streak in it, its top dark under the board, its foot worn"""
    u, d, w = uv(fa, p, h); H = fl(2 * h[2]); return np.where(d < 3, 2, np.where((u == 1) & (d > 5) & (d < H - 1), 1, 0)) + (hsh(u, fl(d / 3), fa + 5) < .14) * 1.


def legs(s, pal, base, back, x=16.5, front=-.8, top=13.2, mat=post, g=100):
    for i, (a, y) in enumerate(((-1, back), (1, back), (-1, front), (1, front))): bx(s, a * x - 1.5, a * x + 1.5, y - 4, y, 0, top, pal, mat, base=base, g=g + i)


# ---- the workbench
def workbench(s):
    with at(s, -.5): legs(s, DEAL, 1.6, -13.5, 17)
    bx(s, -21, 20, -18, 0, 13.2, 16.2, DEAL, board((2, 11, 14), (0, 2, 2)), base=0, g=110)
    shelf = lambda fa, p, h: np.where(fa == 2, 3 + (hsh(fl(p[:, 0] / 6 + 50), fl(p[:, 1] / 4 + 50)) < .3), np.where(p[:, 2] > 0, 0, 2 + (hsh(fl(p[:, 0] / 5 + 50), fa) < .4)))
    bx(s, -16.5, 15.5, -14, -1.5, 3.4, 5.4, OAK, shelf, base=0, g=111); bx(s, -16.5, 15.5, -8, -7, 5.4, 13.2, OAK, lambda fa, p, h: 4 + (fl(p[:, 0] + 50) % 5 == 0), base=0, g=112)
    # the tools: handles down from the rail, each with its bright end
    def tool(k, t):
        def f(fa, p, h): u, d, w = uv(fa, p, h); H = fl(2 * h[2]); return np.where(d >= H - t, 0, np.where(d >= H - t - 1, 2, 3 - (hsh(u, fl(d / 6), k) < .35)))
        return f
    for k, (c0, c1, z, y, t) in enumerate(((11, 14, 6.6, -3, 1), (15, 18, 6.8, -3.4, 1), (18, 21, 6.6, -2.6, 1), (25, 26, 5.4, -3, 2), (27, 30, 5.4, -2.6, 2), (31, 33, 5.4, -3.4, 2), (34, 37, 5.4, -2.8, 1))): bx(s, c0 - 24, c1 - 24, y - 1.5, y, z, 13.2, OAK, tool(k, t), base=0, g=120 + k)
    for a, b in ((-15, -14), (-2, 0)): bx(s, a, b, -4, -2.4, 5.4, 13.2, OAK, base=4, g=130)
    plane(s); saw(s)
    for x, y, d in ((-8, -5.4, 20), (-16.4, -5.4, -50), (.2, -14, -15)):      # shavings: a coil and its loose end
        with at(s, x, y, 16.2, d): s.rod((0, -.8, .8), (0, .8, .8), .8, DEAL, base=0, mat=lambda fa, p, h: (np.hypot(p[:, 0], p[:, 1]) < .75) * (fa == 2) * 3., g=160); bx(s, 0, 2.6, -.8, .8, 0, .3, DEAL, base=0, g=160)


def plane(s):
    """sole, stock, knob, the tote behind, the iron leaning in the mouth"""
    bx(s, -16.5, -1, -12.2, -8.2, 16.2, 17.7, STEEL, lambda fa, p, h: np.where(fa == 2, 2, 3 + (hsh(fl(p[:, 0] / 5 + 50), fa) < .5)), base=0, g=140)
    bx(s, -15.5, -12.5, -11.7, -8.7, 17.7, 19.2, OAK, grain(2, 3), base=3, g=141); bx(s, -7.5, -1.5, -11.7, -8.7, 17.7, 19.7, OAK, grain(4, 3), base=3, g=141)
    s.cyl((-14, -10.2, 19.6), .9, .6, OAK, base=3, g=141); s.ball((-14, -10.2, 20.8), (1.7, 1.6, 1.2), OAK, base=1, mat=lambda fa, p, h: np.where(p[:, 2] > .3, -1, 1), g=141)
    s.beam((-3, -10.2, 19.4), (-2.6, -10.2, 21), 1.9, OAK, base=2, mat=grain(6, 2), g=142); s.ball((-3, -10.2, 21.2), (1.6, 1.1, 1.1), OAK, base=1, g=142)
    s.beam((-11.6, -10.2, 17.6), (-7.4, -10.2, 21.8), 1.6, STEEL, base=2, mat=lambda fa, p, h: np.where(p[:, 2] < -h[2] + 2, -2, (p[:, 2] > 1) * 1.), g=143); s.beam((-9, -10.2, 17.8), (-6.6, -10.2, 20.2), 2, OAK, base=4, g=143)


def saw(s):
    with at(s, .8, -3.6, 16.2, -30):
        n = 5; L = 11.8
        for i in range(n):
            w = 2.8 + i * .75; bx(s, i * L / n, (i + 1) * L / n, -3 - .12 * i, w - 3 - .12 * i, 0, .8, STEEL, (lambda i: lambda fa, p, h: np.where(fa == 2, np.where(h[1] - p[:, 1] < 1, np.where(fl(p[:, 0] + i * 2.6 + 50) % 2 == 0, 5, 2), (1 if i < 2 else 2) - (p[:, 1] < -h[1] + 1) * 1), 4))(i), base=0, g=150)
        wood = lambda fa, p, h: (hsh(fl(p[:, 0] + 50), fl(p[:, 2] / 2 + 50), fa) < .25) * 1.
        bx(s, 11.4, 13.4, -4, 3.6, 0, 1.6, OAK, wood, base=2, g=151)
        for a, b, k in (((13, -3.3), (18.6, -3.3), 1), ((19, -4), (18.2, 2.8), 1), ((13, 2.7), (18.4, 2), 2)): s.beam((*a, .9), (*b, .9), 1.6, OAK, base=k, mat=wood, g=151)
        [s.cyl((12.4, y, 1.7), .5, .12, STUMP, base=0, g=152) for y in (-2, 1.6)]


# ---- the anvil on its stump
def anvil(s):
    X, Y, Z = 1, -10.2, 6.8
    def wood(dx):
        def f(fa, p, h):
            x, y = p[:, 0] + dx, p[:, 1]; e = np.sqrt((x / 12) ** 2 + (y / 8.9) ** 2); u = fl(x + 50); z = fl(p[:, 2] + h[2]); n = hsh(u, fl(z / 3))
            top = np.where(e > .86, (hsh(fl(np.arctan2(y, x) * 5 + 40)) < .3) * 1., np.where(fl(e * 7.5) % 2 == 0, 2, 3) - (hsh(fl(x / 3 + 50), fl(y / 2 + 50)) < .1) * 1)
            side = np.where((x > 2.6) & (x < 4.4) & (y > 0) & (z < 5), 6, np.where(z > 2 * h[2] - 1.4, hsh(u) < .3, np.where(np.abs(x) > 8, 5, 3 + (n < .6) + (n < .25)))); return np.where(fa == 2, top, side)
        return f
    for i, (dx, r) in enumerate(((-5.4, 6.6), (5.4, 6.6), (-3, 8.25), (3, 8.25), (0, 8.9))):
        z = Z - .4 + i * .1; s.cyl((X + dx, Y, z / 2), r, z / 2, STUMP, base=0, g=200, mat=wood(dx))
    for x, y, k in ((-11, .8, 5), (-7.4, 5.8, 4), (7.6, 5.8, 4), (11, .6, 5), (-6, -6.6, 5), (7, -6.4, 5)): s.beam((X + x * .84, Y + y * .84, 3.4), (X + x * 1.1, Y + y * 1.1, .2), 2.6, STUMP, base=k, mat=lambda fa, p, h: (hsh(fl(p[:, 0] + 50), fl(p[:, 1] + 50), fa) < .35) * 1., g=200)
    iron = lambda k, lit=1., b=4, top=2: lambda fa, p, h: (lambda u, d, w: np.where(fa == 2, top - (hsh(fl(u / 2), fl(d / 2), k) < .12), np.where(d == 0, lit, b + (hsh(fl(u / 3), fl(d / 2), k + fa) < .6))))(*uv(fa, p, h))
    # feet, base, waist, up to the face
    for x0, x1 in ((-6, -1.5), (3.5, 8)): bx(s, x0, x1, -13, -7.4, Z, Z + 1.5, IRON, iron(1, 4), base=0, g=210)
    for k, (x0, x1, y, z0, z1, lit) in enumerate(((-6, 8, 2.8, 8.3, 9.8, 3), (-4.5, 7, 2.4, 9.8, 11, 4), (-3, 5.5, 2.1, 11, 12.4, 4), (-2, 5, 1.9, 12.4, 14.4, 4), (-3, 6.5, 2, 14.4, 15.8, 5), (-4, 8, 2.2, 15.8, 17.2, 5))): bx(s, x0, x1, Y - y, Y + y, z0, z1, IRON, iron(k + 2, lit, 4, 3 + (k > 1)), base=0, g=210)
    bx(s, -4, 9, -12.6, -7.6, 17.2, 21, IRON, iron(9), base=0, g=211); bx(s, 9, 14, -12.1, -8.9, 18.6, 21, IRON, iron(10), base=0, g=211); bx(s, 9, 12, -11.6, -9.4, 17.2, 18.6, IRON, iron(11, 5), base=0, g=211)
    bx(s, -7, -4, -12, -8.4, 17.4, 20.4, IRON, lambda fa, p, h: np.where(np.abs(p[:, 0] - .5) < .5, 5, iron(12, 2)(fa, p, h)), base=0, g=212)
    horn = lambda fa, p, h: (lambda n, q: np.where(q > .5, 1 + (n < .5) - (n > .85), np.where(q > .1, 3, 4 + (n < .5))))(hsh(fl(p[:, 0] / 2 + 50), fl(p[:, 2] / 2 + 50)), np.sin(angle(p)))
    s._span("cone", (-3.6, -10.2, 17.4), (-15.4, -10.2, 20.1), 3.5, IRON, dict(base=0, mat=horn, g=213)); s._span("cyl", (-6.5, -10.2, 18.6), (-14.4, -10.2, 20), 1.3, IRON, dict(base=0, mat=horn, g=213)); s.ball((-14.4, -10.2, 20), (1.3, 1.2, 1.2), IRON, base=1, g=213)


# ---- the alchemy table
def fill(*z):
    """glass by height: the px up from the bottom at which each next colour of the ramp begins, as (height, step)"""
    def f(fa, p, h):
        q = p[:, 2] + h[2]; r = np.zeros(len(p))
        for a, k in z: r = np.where(q >= a, k, r)
        return r
    return f


def spill(f, k=1):
    """small bright px where it bulges, all round it"""
    return lambda fa, p, h: np.where((np.abs(p[:, 2] / h[2] - .3) < .2) & (fl(angle(p) * 7 / math.pi + 20) % 4 == 0), k, f(fa, p, h))


def alchemy_table(s):
    legs(s, OAK, 2.2, -10.3, 16.5); bx(s, -20, 20, -15, 0, 13.2, 16.2, OAK, board((8, 0), (3, 0, 3)), base=0, g=300)
    [bx(s, -15.5, 15.5, y - 1, y, 11.4, 13.2, OAK, base=4, mat=grain(8, 4), g=301) for y in (-2, -12)]
    # the still, its pipe, the flask it drips into
    pot = lambda fa, p, h: (lambda z, n: np.where(np.abs(z + .12) < .11, 3.6, np.where(z > .45, 2.4, np.where(z > -.55, 2.9, 3.7))) + (n > .9) * .5)(p[:, 2] / h[2], hsh(fl(angle(p) * 3 + 20), fl(p[:, 2] + 50)))
    s.ball((-11.5, -3.9, 20.5), (4.8, 3.8, 4.4), COPPER, base=0, mat=spill(pot, k=2), g=310); s.cone((-11.5, -3.9, 25.2), 2.9, 1.6, COPPER, base=3, mat=lambda fa, p, h: (hsh(fl(angle(p) * 2 + 9)) < .3) * 1., g=310); s.cyl((-11.5, -3.9, 25.6), 1.6, 1.3, COPPER, base=2, mat=lambda fa, p, h: (hsh(fl(angle(p) * 2 + 9)) < .4) * 1., g=310)
    pipe = lambda fa, p, h: (hsh(fl(p[:, 2] / 3 + 50)) < .3) * 1. + (np.abs(np.abs(p[:, 2]) - h[2] + 1.5) < .5)
    s.rod((-11, -3.9, 25.6), (-2.4, -3.3, 25.4), 1.1, COPPER, base=2, mat=pipe, g=311); s.ball((-2.2, -3.3, 25.3), (1.35,) * 3, COPPER, base=3, g=311); s.rod((-2.1, -3.3, 25.2), (-2, -3.3, 22.8), 1.1, COPPER, base=3, g=311)
    s.ball((-2, -3.3, 19), (3.2, 3, 2.9), REDS, base=0, mat=spill(fill((0, 5), (2.2, 4), (4.4, 0)), k=3), g=320); s.cyl((-2, -3.3, 22.4), 1.3, 1.4, REDS, base=0, mat=fill((0, 1), (1.2, 2), (2, 0)), g=320)
    # a stoppered cone of red, a small round flask, a bottle of amber
    s.cyl((4.5, -7.6, 17.2), 2.7, 1, REDS, base=2, mat=fill((0, 0), (1, 3)), g=330); s.cone((4.5, -7.6, 20.6), 2.7, 2.4, REDS, base=0, mat=fill((0, 5), (1, 4), (2, 0)), g=330); s.cyl((4.5, -7.6, 22.6), 1, 1.6, REDS, base=0, mat=fill((0, 1), (1.6, 2)), g=330); s.cyl((4.5, -7.6, 24.4), 1.7, .5, REDS, base=0, g=330); s.cyl((4.5, -7.6, 25.6), .8, .8, OAK, base=1, g=331)
    s.ball((9.5, -2.8, 18.6), (2.6, 2.4, 2.5), AMBER, base=0, mat=spill(fill((0, 4), (1, 5), (2.4, 4), (3, 3), (3.9, 0)), k=3), g=340); s.cyl((9.5, -2.8, 21.7), .8, 1.3, AMBER, base=1, g=340); s.cyl((9.5, -2.8, 23.3), 1.7, .4, AMBER, base=0, g=340)
    s.ball((15, -6.4, 19.1), (3.2, 3, 3), AMBER, base=0, mat=spill(fill((0, 3), (1.4, 5), (2.6, 3), (4.4, 0)), k=1), g=350); s.cyl((15, -6.4, 23), 1.2, 1.6, AMBER, base=0, mat=fill((0, 1), (1, 2), (2, 0)), g=350); s.cyl((15, -6.4, 25.5), 1.1, .9, OAK, base=3, g=351)
    herbs(s)


def leafy(k): return lambda fa, p, h: (lambda n: np.where(n < .44, 0, np.where(n < .78, 1, 2)))(hsh(fl(p[:, 0] + 50), fl(p[:, 2] + 50), p[:, 1] > 0, k))


def herbs(s):
    """four bundles that hang from the front edge: stems, a tie, the leaves below, ragged"""
    H = lambda c, r, y=.5: (c - 24, y, (46 + A * y - r) / BMID)
    for i, (stem, tie, leaves) in enumerate(((((12, 32.4), (12, 37)), 35.4, ((12, 38.6, 2.6, 2.2), (10.8, 40, 2, 1.9), (13.2, 40.2, 2, 2), (12.2, 42, 1.1, 2))), (((20.6, 32.4), (20.8, 37)), 35.4, ((20.6, 38.4, 2.4, 2.2), (19.4, 40.4, 2, 2.3), (22, 40.4, 2.1, 2), (21, 42.8, 1.2, 1.9))),
                                          (((30.4, 33), (30, 38)), 0, ((30.4, 36, 1.1, 2), (29.6, 38.6, 1.9, 1.8), (30.2, 40.6, 1.8, 1.6), (29.4, 42, 1.1, 1.9))), (((34.4, 32.4), (35, 38)), 0, ((35, 35.4, 1, 1.9), (35, 38, 1.5, 1.7), (34.4, 40, 1.9, 1.5), (34.4, 41.6, 1, 1.6))))):
        s.rod(H(*stem[0]), H(*stem[1]), .8, HERB, base=0, mat=leafy(60 + i), g=360 + i)
        if tie: s.cyl(H(stem[0][0], tie), 1.3, .55, STUMP, base=3 if i == 0 else 1, g=360 + i)
        for k, (c, r, w, hh) in enumerate(leaves): s.ball(H(c, r, (k % 2) * .5), (w, min(w, 1.7), hh), HERB, base=0, mat=leafy(i * 9 + k), g=360 + i)
        for k in range(5 if tie else 3): a = k * (1.257 if tie else 2.1) + i; c, r, w, hh = leaves[k % 3]; q = np.array(H(c, r + .6, 0)); s._span("cone", q, q + (math.cos(a) * (3.3 if tie else 2.3), math.sin(a) * .6, -1.6 - k % 2), 1.3, HERB, dict(base=k % 2, mat=leafy(40 + k), g=360 + i))      # loose leaves


# ---- the relic bench
DRAPE = Ramp("e8d3ab", "d8bf96", "c7a482", "a08973", "f5d972", "d8a943", "cc8630", "ae7344")      # the cloth (0..3) and its gold (4..7)
CASK = Ramp("f5d972", "d8a943", "e99e4d", "d7804e", "915c3e", "734430", "582e26", "3f221f")         # its gilt (0..2), its wood (3..7)
FOLDS = (-18, -12, -6, 6, 12, 18)      # where the cloth's front is gathered (X)


def relic_bench(s):
    """its cloth is in there twice: as these boxes for the older look, and for that of whole dots as three sheets with pictures of their own (dots.py)"""
    legs(s, OAK, 4, -15.5, 16.5, -1.2, 11, mat=lambda fa, p, h: (hsh(fl(p[:, 0] + 50), fl(p[:, 2] / 3 + 50)) < .3) * 1., g=400); bx(s, -19.6, 19.6, -21, -1.5, 11, 12.4, OAK, base=4, mat=grain(1), g=404)
    bx(s, -20, 20, -19.6, 0, 12, 13, DRAPE, lambda fa, p, h: np.where((fa == 2) & (np.abs(p[:, 0]) < h[0] - 1), hsh(fl(p[:, 0] / 3 + 50), fl(p[:, 1] + 50), 4) < .05, 1), base=0, g=410); n = len(s.o); hang(s)
    for o in s.o[:4]: o["fine"] = dots.leg
    for o in s.o[4:n] + [o for o in s.o[n:] if max(o["c"][0], o["c"][1] + 18) > 17.5]: o["fine"] = dots.nothing      # (the sides nobody sees still throw the shadow)
    def sheet(*a, fine, glow=False): bx(s, *a, DRAPE, glow=glow, g=410); s.o[-1].update(fine=fine, only=True)
    sheet(-20.2, 20.2, -19.8, .2, 12.9, 13.1, fine=dots.lies); sheet(-20.2, 20.2, 0, .2, 0, 13.1, fine=dots.hangs); sheet(20, 20.2, -19.8, .2, 0, 13.1, fine=dots.hangs)
    chalice(s); n = len(s.o); casket(s); x, y, z = FLAME
    for k, (r, glow) in enumerate(LIGHT): sheet(x - r - 1, x + r + 1, y - r - 1, y + r + 1, 13.1, 13.13 + .03 * k, fine=dots.lit(FLAME, r), glow=glow)
    sheet(5, 6.04, -14.7, -9.7, 13.4, 18.4, fine=dots.again(s.o[n], (x, y, z + 2), 12.6), glow=.1); sheet(5, 6.24, -15, -9.4, 15.4, 21, fine=dots.disc((-12.2, 18.2), 2.7, CASK.rgb[:2], (x, y, z + 2), 12.6), glow=.1)      # the casket's end
    dish = lambda fa, p, h: np.where(fa == 2, np.where(np.hypot(p[:, 0], p[:, 1]) > 2.2, 1, 3), 2)
    for at_, r, half, pal, base, mat, glow in ((13.4, 3.23, .43, GOLD, 0, dish, .12), (14.3, 1.93, .53, GOLD, 2, plain, .2), (z - .7, 1.24, .72, WAX, 0, plain, .36), (z - 2.2, 1.23, .8, WAX, 0, plain, .17), (z - 3.9, 1.22, .9, WAX, 0, plain, .07)):
        s.cyl((x, y, at_), r, half, pal, base=base, mat=mat, glow=glow, g=431); s.o[-1]["only"] = True      # (its dish and its wax have the light too)
    s.cyl((x, y, 13.4), 3.2, .4, GOLD, base=0, mat=dish, g=430); s.cyl((x, y, 14.3), 1.9, .5, GOLD, base=2, g=430)
    s.cyl((x, y, (14.4 + z) / 2), 1.2, (z - 14.4) / 2, WAX, base=0, mat=lambda fa, p, h: np.where(fa == 2, 0, np.where(fl(angle(p) * 2 + 9) % 4 == 0, 2, 0)), g=431)


def drape(k, fold=False, pale=0):
    """hanging cloth, its hem gold, two px high; fold: gathered in its middle, the deeper the nearer to the hem"""
    def f(fa, p, h):
        u, d, w = uv(fa, p, h); H = np.round(2 * h[2]).astype(int); n = hsh(u, d, fa, k * 7); m = np.abs(u + .5 - w / 2); c = 1 - pale - (n < .05) + (fold * (fa != 2)) * np.where(m < .6, (d > 0) * 1 + (d > 1), (d > 2) * 1)
        return np.where(d >= H - 2, np.where(d == H - 1, 4, 5) + (n < .35), np.clip(c, 0, 3))
    return f


def hang(s):
    """the cloth's sides, strip by strip: gathered at FOLDS, a gold hem, tassels under it; the corners reach down almost to the ground"""
    fold = lambda x: min(abs(x - q) for q in FOLDS); g = 410
    def tassel(x, y, z, k): bx(s, x - .5, x + .5, y - .5, y + .5, z - 1.7, z, GOLD, base=(0, 2, 0, 3, 1)[k % 5], g=g)
    for i in range(13):
        x = -18 + 3 * i; q = fold(x) < 1.6; z = 4.6 if abs(x) > 17 else 6.8 if q else 6.1; bx(s, x - 1.5, x + 1.5, -1, .1 if q else .7, z, 12.6, DRAPE, drape(i, q), base=0, g=g)
    for i in range(17): tassel(-16 + 2 * i, 0, 6.6 - (abs(i - 8) == 8) * 1.4, i)
    for a in (-1, 1):
        for i in range(6): y = -18 + 3 * i; q = i % 3 == 1; w = 19.6 if q else 20.1; bx(s, *sorted((a * 18.6, a * w)), y - 1.5, y + 1.5, 6.8 if q else 6.1, 12.6, DRAPE, drape(20 + i, q), base=0, g=g); tassel(a * 19.6, y, 6.4, i)
        for y in (-18.4, -.4): bx(s, *sorted((a * 18.7, a * 20.2)), y - 1, y + 1, 9, 12.6, DRAPE, base=1, g=g); bx(s, *sorted((a * 18.7, a * (21.3 if y > -9 else 20.2))), y - 1.3, y + 1.3, 2.8, 10.6, DRAPE, drape(30, pale=1), base=0, g=g)
    bx(s, -19, 19, -20.2, -19, 6.4, 12.6, DRAPE, drape(40), base=0, g=g)


def chalice(s):
    x, y, g = -13, -12.2, 440; gild = lambda k: lambda fa, p, h: (hsh(fl(angle(p) * 2 + 9), fl(p[:, 2] + 50), k) < .35) * 2.
    s.cyl((x, y, 13.4), 2.4, .4, GOLD, base=1, mat=gild(1), g=g); s.cone((x, y, 14.4), 1.7, .7, GOLD, base=0, mat=gild(2), g=g); s.cyl((x, y, 15.4), .7, 1.2, GOLD, base=4, g=g)
    s.ball((x, y, 18), (3.1, 3.1, 2.2), GOLD, base=0, mat=lambda fa, p, h: gild(3)(fa, p, h) + (p[:, 2] < -.8) * 2, g=g); s.cyl((x, y, 19.3), 3.1, 1.1, GOLD, base=0, mat=lambda fa, p, h: np.where(fa == 2, np.where(np.hypot(p[:, 0], p[:, 1]) > 2, 0, 6 - (p[:, 1] < -.6)), gild(4)(fa, p, h)), g=g)


def casket(s):
    x, y, g = .5, -12.2, 450
    def chest(fa, p, h): u, d, w = uv(fa, p, h); H = np.round(2 * h[2]).astype(int); e = (u == 0) | (u >= w - 1); return np.where(d == 0, 2, np.where(d >= H - 1, 2, np.where(e, 1, np.where(u % 3 == 1, 6, 5))))
    lid = lambda fa, p, h: (lambda t: np.where(fa == 2, 5, np.where(t < .45, 6, np.where(t < .8, 4, np.where(t < 1.4, 3, np.where(t < 2.2, 4, 5))))))(np.arctan2(p[:, 1], p[:, 0]))
    bx(s, x - 5.5, x + 5.5, y - 2.5, y + 2.5, 13.4, 18.4, CASK, chest, base=0, g=g); s.rod((x - 5, y, 18.2), (x + 5, y, 18.2), 2.5, CASK, base=0, mat=lid, g=g); [s.rod((x + a - .7, y, 18.2), (x + a + .7, y, 18.2), 2.7, CASK, base=0, g=g) for a in (-5, 5)]
    bx(s, x - 1.5, x + 1.5, y + 2, y + 3, 15.6, 18.6, CASK, lambda fa, p, h: np.where((np.abs(p[:, 0]) < .5) & (np.abs(p[:, 2]) < .5) & (fa == 1), 7, np.where(p[:, 2] < -.5, 2, 0)), base=0, g=g + 1); [bx(s, x + a - .5, x + a + .5, y - 2.5, y + 2.5, 13, 13.5, CASK, base=6, g=g) for a in (-5, 5)]


ALL = {"workbench": workbench, "anvil": anvil, "alchemy_table": alchemy_table, "relic_bench": relic_bench}
ORIGIN = {k: (24, 46) for k in ALL}
