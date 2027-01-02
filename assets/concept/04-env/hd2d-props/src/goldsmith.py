"""The relic bench for the look whose picture is of whole dots: a place where something holy is being made. Nobody who saw the older one (stations.py) without its name took
it for that: a white cloth, a chalice, a casket and a candle are an altar. So the cloth lies over one half only, and on it stands a saint's halo with half of its rays set,
the others laid out before it; the other half is a smith's bare boards: a small anvil with the strip of gold that is being beaten, a hammer, pincers, and a rack of files
and gravers along its back. The candle stands where it stood: the game's flame burns there (stations.FLAME, Cards3D.FIRES).

It stands on the older one's ground and is made as the other two of that look are (benches.py); its cloth is dots.py's."""
import math
import numpy as np
from benches import ALONG, BOARD, HANDLE, IRON, SAWN, STEEL, TIMBER, at, angle, bark, bx, close, fl, hsh, iron, level, plain_, plate, round_iron, soft, speck, wood
from kit import Ramp
from stations import DRAPE, FLAME, WAX
import dots

GOLD = Ramp("fff0b0", "f5d972", "dca945", "b98230", "8a5a2c", "5c3a26", "3b2520")
LEATHER = Ramp("a5694c", "874f3b", "693c30", "4c2c27", "332021")
LIGHT = (9, .05), (6.4, .09), (4, .15)          # the rounds of its light on the cloth: how far, how bright
LEFT = -3.          # the cloth's left edge; it goes on to the table's right end
TOP = 12.85          # the boards; the cloth's top is at 13.1
HALO = (4.6, -13.2)          # the foot of the halo's stand


def gold(k, tone=1.9, worn=1.):
    """beaten gold: the hammer's small round marks, its edges bright"""
    def f(fa, p, h):
        fa = np.asarray(fa); q = p + 17. * k; v = tone + (soft(q, .55, 3) - .5) * 2.2; e = np.full(len(p), 9.)
        for face in range(3): m = fa == face; u, w = ALONG[face]; e[m] = np.minimum(h[u] - np.abs(p[m, u]), h[w] - np.abs(p[m, w]))
        return level(np.where(e < .22, v - 1.2 * worn, v) + (fa != 2) * .6)
    return f


def round_gold(k, tone=2.):
    def f(fa, p, h): return level(tone - np.sin(angle(p)) * 1.7 + (soft(p + 9. * k, .8, 2) - .5) * 1.5)
    return f


def relic_bench(s):
    table(s); cloth(s); rack(s); smithy(s); halo(s); candle(s)


def table(s):
    for i, (x, y) in enumerate(((-17.4, -17.2), (17.2, -17.2), (-17.4, -2.6), (17.2, -2.6))): bx(s, x - 1.5, x + 1.5, y - 1.5, y + 1.5, 0, 11, TIMBER, wood(120 + i, 2, 2.1), g=300 + i)
    for i, y in enumerate((-17.2, -2.4)): bx(s, -18.6, 18.4, y - .8, y + .8, 8, 11, TIMBER, wood(126 + i, 0, 2.3), g=310)
    for i, x in enumerate((-17.4, 17.2)): bx(s, x - .8, x + .8, -16, -3.6, 2.6, 4.4, TIMBER, wood(130 + i, 1, 2.4), g=311)
    for i, (y0, y1, a, b) in enumerate(((-19.6, -14.8, -20, 20), (-14.5, -10, -20.3, 20), (-9.7, -5, -19.8, 20), (-4.7, -.4, -20.2, 20))): bx(s, a, b, y0, y1, 11, TOP - .1 * (i % 2), BOARD, wood(134 + i, 0, 2.5 + .3 * (i % 2)), g=320 + i)
    bx(s, -19.4, 19.4, -19, -1, 11.1, TOP - .6, BOARD, plain_(5.8), g=324)
    # a drawer under the bare half, not quite shut
    bx(s, -14.8, -5.2, -4, .1, 7.9, 10.8, TIMBER, plain_(5.6), g=325); bx(s, -14.4, -5.6, -3, .9, 8.1, 10.7, HANDLE, wood(140, 0, 2.9, 1, 1.2), g=326); s.ball((-10, 1.2, 9.3), (.7, .6, .7), GOLD, base=0, mat=close(lambda fa, p, h: level(2. - p[:, 2] * 2.4)), g=327)


def cloth(s):
    def sheet(*a, fine, glow=False): bx(s, *a, DRAPE, plain_(1), glow=glow, g=330); s.o[-1].update(fine=fine, left=LEFT, only=True)
    sheet(LEFT, 20.2, -19.8, .2, 12.9, 13.1, fine=dots.lies); sheet(LEFT, 20.2, 0, .2, 0, 13.1, fine=dots.hangs); sheet(20, 20.2, -19.8, .2, 0, 13.1, fine=dots.hangs)
    x, y, _ = FLAME
    for k, (r, glow) in enumerate(LIGHT): sheet(x - r - 1, min(x + r + 1, 20.2), max(y - r - 1, -19.8), min(y + r + 1, .2), 13.1, 13.13 + .03 * k, fine=dots.lit(FLAME, r), glow=glow)


def rack(s):
    """a rail along the back of the boards with what a goldsmith reaches for: handles up, their blades behind it"""
    bx(s, -19, -4.4, -19.2, -17.6, TOP, TOP + 2.6, TIMBER, wood(150, 0, 1.6, 1, 1.2), g=340)
    for i, x in enumerate((-17.8, -15.7, -13.8, -11.6, -9.6, -7.7, -5.7)):
        high, r, pal = ((3.6, .62, HANDLE), (2.7, .5, LEATHER), (4.2, .55, HANDLE), (3, .7, HANDLE), (3.9, .5, LEATHER), (2.6, .6, HANDLE), (3.4, .55, LEATHER))[i]; z = TOP + 2.6
        s.rod((x, -18.4, z - .2), (x + .12 * (i % 3 - 1), -18.4 - .1 * (i % 2), z + high), r, pal, base=0, mat=close(lambda fa, p, h: level(1.4 - np.sin(angle(p)) * 1.5 + (np.abs(p[:, 2] + h[2] - .7) < .2) * 1.6, 0, 4)), g=341 + i)
        s.cyl((x, -18.4, z + .1), r + .1, .22, GOLD, base=0, mat=close(round_gold(i, 2.6)), g=341 + i)


def smithy(s):
    X, Y = -12.2, -12.2; B = TOP + 2.2
    s.cyl((X, Y, TOP + 1.1), 3., 1.1, SAWN, base=0, mat=close(lambda fa, p, h: np.where(np.asarray(fa) == 2, 1.5 + (np.sin(np.hypot(p[:, 0], p[:, 1]) * 5) > .2), 3. + (soft(p, .8, 3) - .5) * 2.4) + .15), g=350)
    for i, (x0, x1, y, z0, z1) in enumerate(((-1.9, 1.9, 1.4, 0, .6), (-1.1, 1.1, .9, .6, 1.5))): bx(s, X + x0, X + x1, Y - y, Y + y, B + z0, B + z1, IRON, iron(31 + i, 3.6, .8, .08), g=351)
    bx(s, X - 2.4, X + 3, Y - 1.3, Y + 1.3, B + 1.5, B + 2.4, IRON, iron(35, 3.4, .8, 0), g=352); bx(s, X - 2.4, X + 3.1, Y - 1.35, Y + 1.35, B + 2.4, B + 2.8, STEEL, iron(36, 2.3, 1., 0), g=352); s._span("cone", (X - 2.3, Y, B + 2.05), (X - 6.4, Y, B + 2.7), .85, IRON, dict(base=0, mat=close(round_iron(4, 2.6)), g=352))
    # the strip on it: one end still straight, the other beaten into a bow
    Z = B + 2.9; way = [(-.6, 0), (2.4, 0), (3.9, .5), (5, 1.5), (5.5, 2.8)]
    for a, b in zip(way, way[1:]): s.beam((X + a[0], Y + .2, Z + a[1]), (X + b[0], Y + .2, Z + b[1]), .8, GOLD, base=0, mat=close(gold(2, 1.5)), g=353)
    with at(s, -14.2, -7.2, TOP, 6):          # the hammer
        bx(s, -1.15, 1.15, -2.2, 2.2, 0, 2.1, IRON, iron(41, 2.6, 1.3, 0), g=355); s.rod((1, 0, 1.1), (8.6, 0, .75), .55, HANDLE, base=0, mat=close(lambda fa, p, h: level(1.3 - np.sin(angle(p)) * 1.5 + (p[:, 2] > 1.2) * .6, 0, 5)), g=356)

    def pincers(x, y, i):
        d = np.abs(y - 2.6); c = np.where(x < 3, 1.25 * np.sin(np.clip(x / 3, 0, 1) * np.pi), (x - 3) * .2); grip = x > 5.6
        on = (np.abs(d - c) < np.where(grip, .55, .45)) | (np.hypot(x - 3, d) < .95); v = np.where(d < c, 2.8, 1.4) + (i == 0) * 2.4; v = np.where(np.hypot(x - 3, d) < .4, 4.6, v)
        return np.where(grip, 7 + np.where(d < c, 2, 1) + (i == 0), v), on & (x > .15) & (x < 9.6)
    both = type("P", (), {})(); both.rgb = np.concatenate([STEEL.rgb, LEATHER.rgb]); both.slot = np.zeros(len(both.rgb), np.uint8)
    with at(s, -17.6, -3.1, TOP, -5): plate(s, -.5, 9.5, -2.6, 2.6, 0, pincers, 3, both, g=357)
    for i, (x, y, z, d) in enumerate(((-5.6, -14.6, 0, 20), (-5.4, -12.4, 0, 8), (-5.5, -13.5, 1.15, 62))):          # three small bars of gold
        with at(s, x, y, TOP + z, d): bx(s, -1.7, 1.7, -.85, .85, 0, 1.1, GOLD, gold(50 + i, 1.9), g=360 + i)


def halo(s):
    """leaning on a wedge of wood, toward who looks at it from the front: a ring, its upper left half with its rays on, the sockets of the others empty"""
    X, Y = HALO; R = 3.1; lean = math.radians(35); face = math.radians(-38); u = np.array([math.cos(face), math.sin(face), 0]); n = np.array([-math.sin(face), math.cos(face), 0])          # along the ring, and out of it
    up = np.array([-n[0] * math.sin(lean), -n[1] * math.sin(lean), math.cos(lean)]); mid = np.array([X, Y, 13.2]) + up * (R + .6)
    on = lambda a, r, out=0.: tuple(mid + (u * math.cos(a) + up * math.sin(a)) * r + np.cross(u, up) * out)
    for i in range(18):
        a, b = math.tau * i / 18, math.tau * (i + 1.12) / 18; s.rod(on(a, R), on(b, R), .62, GOLD, base=0, mat=close(round_gold(3, 1.9)), g=370)
    for i in range(12):
        a = math.tau * (i + .5) / 12; made = 75 < math.degrees(a) < 260
        if made: s._span("cone", on(a, R + .2), on(a, R + (2.6 if i % 2 else 1.9)), .95, GOLD, dict(base=0, mat=close(round_gold(5, 1.3)), g=371))
        else: s.ball(on(a, R + .55, .1), (.42, .42, .42), GOLD, base=0, mat=close(plain_(4.6)), g=372)
    foot = np.array([X, Y, 13.1]) - n * 3.6; s.beam(tuple(foot), tuple(mid + up * 1.6 - n * .9), 1.1, HANDLE, base=0, mat=close(wood(160, 2, 2.2, 0)), g=373)          # what it leans on
    a, b = np.array([X, Y, 13.6]) - u * 2.6 + n * .5, np.array([X, Y, 13.6]) + u * 2.6 + n * .5; s.beam(tuple(a), tuple(b), 1., HANDLE, base=0, mat=close(wood(161, 2, 1.8, 0)), g=373)
    for i in range(4):          # the rays that are not on yet
        with at(s, .6 + 2.4 * i, -5.6 - .3 * (i % 2), 13.1, 86 + 5 * (i % 3)): s._span("cone", (-1.5, 0, .6), (1.7, 0, .3), .85, GOLD, dict(base=0, mat=close(round_gold(6 + i, 1.7)), g=375 + i))
    with at(s, 11.2, -5.3, 13.1, -14):          # a file
        bx(s, -2.2, 4.4, -.65, .65, 0, .5, STEEL, lambda fa, p, h: 2.4 + ((fl(p[:, 0] * 4) + fl(p[:, 1] * 4)) % 2) * 1.2 + (h[1] - np.abs(p[:, 1]) < .25) * -1.4 + .15, g=380); s.rod((4.3, 0, .62), (7.7, 0, .62), .68, HANDLE, base=0, mat=close(lambda fa, p, h: level(1.3 - np.sin(angle(p)) * 1.6, 0, 5)), g=381)

    def dust(x, y, i): m = hsh(fl(x * 4), fl(y * 4), 77); return 1. + hsh(fl(x * 4), fl(y * 4), 5) * 2, m < .16 * np.exp(-((x - 5) / 3.4) ** 2 - ((y - 2.6) / 1.5) ** 2)
    plate(s, -.5, 10.5, -11, -5, 13.1, dust, 1, GOLD, g=385)


def candle(s):
    x, y, z = FLAME; dish = lambda fa, p, h: np.where(np.asarray(fa) == 2, np.where(np.hypot(p[:, 0], p[:, 1]) > 2.5, .6, np.where(np.hypot(p[:, 0], p[:, 1]) > 2.1, 3.2, 1.7)), 2.6) + .15
    for at_, r, half, pal, mat, glow in ((13.45, 3.1, .35, GOLD, dish, .12), (14.2, 1.8, .45, GOLD, round_gold(8, 2.4), .2)): s.cyl((x, y, at_), r, half, pal, base=0, mat=close(mat), glow=glow, g=390); s.o[-1]["only"] = True
    for z0, z1, glow in ((14.6, z - 2.9, .07), (z - 2.9, z - 1.4, .17), (z - 1.4, z, .36)): s.cyl((x, y, (z0 + z1) / 2), 1.2, (z1 - z0) / 2, WAX, base=0, mat=close(lambda fa, p, h: np.where(np.asarray(fa) == 2, 0., np.clip(1.1 - np.sin(angle(p)) * .9 + (hsh(fl(angle(p) * 3 + 20), 8) < .2) * -.8, 0, 2)) + .15), glow=glow, g=391); s.o[-1]["only"] = True


ALL = {"relic_bench_ma": relic_bench}
ORIGIN = {k: (24, 46) for k in ALL}
