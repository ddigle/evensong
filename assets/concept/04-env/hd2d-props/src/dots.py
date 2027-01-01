"""What the relic bench's cloth and the magic circle's line are in fine dots, mesh3d.FINE to a px: pictures of their own for props_fine.png (mesh3d.drawn), which only
the look of whole dots shows. In props.png, for the older look, the same models stay as they were. Every function here is a box's "fine": (the box, the side's axis
and sign, the dots' places in the model, the picture's shape) -> rgba.

The colours are paler and cooler than they look in the game: its sun turns a white a deep cream, and what lies level takes twice the light of the side in the shade."""
import numpy as np
import finer, mesh3d
from kit import fl, hsh

rgb = lambda *h: np.array([[int(q[i:i + 2], 16) for i in (0, 2, 4)] for q in h], np.uint8)
TOP = rgb("dccfbd", "cfc1ad", "c0b09b", "ab9a86")          # the cloth where it lies
FRONT = rgb("ecdcc2", "e0cdae", "cdb797", "b09879", "8f7862")       # where it hangs: the front, and the side away from the sun
SIDE = rgb("f2e2c6", "e9d6b6", "d8c19f", "bca383", "9a836a")
THREAD = rgb("f0cf74", "d8a943", "b57f3a", "8a5a34")         # its gold
WOOD = rgb("a06a45", "875539", "6c4130", "4d2d26")
CHALK = rgb("c9beac", "b0a492", "948776")
HALF, BACK = 20.2, -19.8          # the cloth: X to both sides, Y to the back; its front edge is at .2, its top at 13
HEM, FRINGE = 5.9, 1.5            # how high over the ground its hem is, and how long the threads under it
GATHERS = (-15.5, -9.4, -3.1, 3.6, 9.8, 15.2), (-17.2, -11.8, -6.1, -2.1)      # where it hangs in folds, along X and along Y


def rgba(shape, colours, on=None): return np.dstack([colours.reshape(*shape, 3), (np.ones(shape, bool) if on is None else on.reshape(shape)) * np.uint8(255)]).astype(np.uint8)
def nothing(o, axis, sign, p, shape): return np.zeros((*shape, 4), np.uint8)
def level(ramp, v): return ramp[np.clip(np.round(v), 0, len(ramp) - 1).astype(int)]
def speck(p, a=1., k=0): return hsh(*(fl(p[:, i] * 4 / a + 400) for i in range(3)), k)       # a number for every `a` dots of the model


def hem(u, ends):
    """how high its lower edge is at u: a little up at every fold, down to a point where two sides meet"""
    low = np.min([np.abs(u - e) for e in ends], 0); return HEM + .35 * np.cos(u * 1.02) - 3.1 * np.clip(1 - low / 5.5, 0, 1) ** 1.6


def hangs(o, axis, sign, p, shape):
    if (axis, sign) not in ((1, 1), (0, 1)): return nothing(o, axis, sign, p, shape)
    front = axis == 1; u, z = p[:, 0] if front else p[:, 1], p[:, 2]; ends = (-HALF, HALF) if front else (BACK, .2); ramp = FRONT if front else SIDE
    low = hem(u, ends); up = z - low; down = 13 - z; v = np.full(len(p), 1.1)
    for k, at in enumerate(GATHERS[0 if front else 1]):      # a fold: a lit ridge with a shade beside it, from a little under the edge, wider and deeper toward the hem
        deep = np.clip((down - .5 - .8 * (k % 3)) / 4, 0, 1); x = u - at - .05 * down * (-1) ** k; wide = .5 + .9 * deep
        v += deep * (2.8 * np.exp(-((x - wide * .6) / wide) ** 2) - 1.3 * np.exp(-((x + wide * 1.1) / wide) ** 2))
    for e in ends:       # and the one that falls from each corner
        x = np.abs(u - e) - .28 * down; deep = np.clip((down - 1) / 4, 0, 1); v += deep * (2. * np.exp(-((x - .8) / .8) ** 2) - 1. * np.exp(-((x + .7) / .9) ** 2))
    v += (down < .6) * -.8; c = level(ramp, v)
    dark = v > 2.2; q = fl(u * 4 + 400)       # two gold lines along the hem and a row of lozenges between them
    line = ((up > .1) & (up < .75)) | ((up > 2.5) & (up < 3)); cross = np.abs(q % 16 - 7.5) / 1.5 + np.abs((up - 1.62) * 4) < 3
    gold = line | cross; c = np.where(gold[:, None], level(THREAD, 1 + dark * 1. - (hsh(fl(q / 5), axis, 9) < .3) * .8), c)
    n = hsh(fl(q / 6), axis, 5); long = FRINGE + .25 * fl(n * 3 - 1); thread = (up <= .1) & (up > .1 - long) & (q % 6 < 4); c = np.where(thread[:, None], level(THREAD, .6 + (q % 6 == 3) * 1. + (up < .35 - long) * 1 + dark * .7), c)
    return rgba(shape, c, (up > .1) | thread)


def lies(o, axis, sign, p, shape):
    if (axis, sign) != (2, 1): return nothing(o, axis, sign, p, shape)
    x, y = p[:, 0], p[:, 1]; edge = np.minimum(np.minimum(x + HALF, HALF - x), np.minimum(y - BACK, .2 - y)); v = np.full(len(p), .8)
    for at, along in ((-10.2, x), (.1, x), (10.3, x), (-9.8, y)):      # how it lay folded: a crease, one side of it lit, the other not
        d = along - at - .12 * np.sin((x + y) * .5); v += ((d > 0) & (d < .5)) * .9 - ((d < 0) & (d > -.5)) * .8
    v += (edge < .5) * 1.2; c = level(TOP, v)
    line = ((edge > 1.5) & (edge < 2.1)) | ((edge > 3.9) & (edge < 4.3)); return rgba(shape, np.where(line[:, None], level(THREAD, 1 - (hsh(fl(x * .8 + 90), fl(y * .8 + 90), 13) < .3) * .8), c))


def lit(candle, r0):
    """the cloth round a candle again, for a round of light on it: as it is by day"""
    def f(o, axis, sign, p, shape):
        a = lies(o, axis, sign, p, shape); d = np.hypot(p[:, 0] - candle[0], p[:, 1] - candle[1]) + .5 * hsh(fl(p[:, 0] * 2 + 99), fl(p[:, 1] * 2 + 99), 3)
        a[..., 3] *= ((d < r0) & (np.abs(p[:, 0]) < HALF) & (p[:, 1] < .2) & (p[:, 1] > BACK)).reshape(shape); return a
    return f


def leg(o, axis, sign, p, shape):
    """turned wood: a streak or two down it, its edge worn bright, a darker foot, and the shade of the cloth over it"""
    u = p[:, 0] if axis == 1 else p[:, 1]; w = u - o["c"][0 if axis == 1 else 1]; z = p[:, 2]; n = hsh(fl(u * 2 + 90), fl(z / 2.3 + hsh(fl(u * 2 + 90), 4) * 3), axis)
    v = 1 + (n < .3) * .9 - (n > .88) * .7 + (w * (1 if axis == 1 else -1) > o["h"][0 if axis == 1 else 1] - .5) * -1. + (z > 4.4) * 1.2 + (z < .9) * 1. + ((z > .9) & (z < 1.2)) * -1.
    return rgba(shape, level(WOOD, v))


def chalked(plain, corners):
    """the circle's stone as `plain` has it, and the triangle drawn on it from crystal to crystal: two or three dots wide in the picture whichever way it runs, worn
    thin and broken where the stone is rough"""
    a = np.array(corners, float)
    def f(o, axis, sign, p, shape):
        nv, nu = shape; h, c = o["h"], o["c"]; mesh3d_p = p.reshape(nv, nu, 3)[2::4, 2::4].reshape(-1, 3) - .125 - c
        out = finer.finer(mesh3d.paint(dict(o, mat=plain), np.full(len(mesh3d_p), axis), mesh3d_p, (nv // 4, nu // 4)))
        if axis != 2: return out
        for i in range(3):
            q0, q1 = a[i], a[(i + 1) % 3]; e = q1 - q0; L = np.hypot(*e); e = e / L; d = p[:, :2] - q0; t = d @ e; s = d @ np.array([-e[1], e[0]])
            wide = np.hypot(2.83 * (e[0] - e[1]), 1.41 * (e[0] + e[1])) / 8 * 3 / 2          # half of it, px: three dots as the turned camera sees it
            rough = hsh(fl(t * 1.3 + 50), i, 21); tooth = speck(p, 2, 22); on = (np.abs(s + .25 * np.sin(t * .7 + i)) < wide * (1.05 - .4 * (rough < .22))) & (t > 1.6) & (t < L - 1.6) & (tooth > np.where(rough < .22, .3, .04)) & (hsh(fl(t * .9 + 70), i, 23) > .05)
            out.reshape(-1, 4)[on, :3] = level(CHALK, (tooth < .25) * 1. + (rough < .22) * .8)[on]
        return out
    return f
