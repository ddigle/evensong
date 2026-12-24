"""The village's colours: ramps from light to dark in the fable palette, each colour a slot of the one palette the solids are printed in,
and the materials (steps along a ramp by place on a face)."""
import math
import numpy as np
SLOTS, SHINES = [(0, 0, 0)], [False]


def _slot(c, glow):
    for i in range(1, len(SLOTS)):
        if SLOTS[i] == c and SHINES[i] == glow: return i
    SLOTS.append(c); SHINES.append(glow); assert len(SLOTS) <= 256; return len(SLOTS) - 1


class Ramp:
    """light to dark; .slot palette slots, .glow the same colours' slots that shine by themselves at night, .rgb"""
    def __init__(s, *hexes, glow=False):
        s.rgb = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in hexes]); c = [tuple(int(v) for v in q) for q in s.rgb]
        s.slot = np.array([_slot(q, False) for q in c], np.uint8); s.glow = np.array([_slot(q, True) for q in c], np.uint8) if glow else None; s.name = hexes
    def __repr__(s): return f"Ramp{s.name}"


OUT = int(Ramp("2a1814").slot[0])
WOOD = Ramp("ae7344", "915c3e", "734430", "582e26", "3f221f")
PALE = Ramp("d09a63", "bd8450", "9e643c", "734430", "4a2a21")            # new boards, cut wood
PLAS = Ramp("e3c39b", "c7a482", "a08973", "827164", "3f221f")
STON = Ramp("bba58a", "a08973", "827164", "6c5d58", "534445")
RED = Ramp("e99e4d", "d7804e", "bf5e3d", "8a4032", "582e26")
BLUE = Ramp("a3b5b5", "7f969c", "5d7b82", "414e5e", "322f39")
HAY = Ramp("f6c567", "d8a943", "b6803a", "8c521d", "582e26")
PLUM = Ramp("c08a86", "a4625c", "84474a", "5f3239", "3f221f")
LEAF = Ramp("b6983e", "948134", "6d5924", "483b19", "322e1d")
CLOTH = Ramp("fff4dc", "f0dcc0", "c7a482", "a08973", "6c5d58")
GOLD = Ramp("fbe179", "e3b34c", "b6803a", "7d5426", "4c3220")
GLOW = Ramp("fbe179", "f6c567", "e99e4d", "cc8630", glow=True)
FIRE = Ramp("fff4dc", "fbe179", "f6c567", "e99e4d", "bf5e3d", "8a4032", glow=True)
SOOT = Ramp("6c5d58", "534445", "3f3036", "2a1e22", "19100f")
MARBLE = Ramp("d6c8ac", "bba58a", "a08973", "827164", "5b4d48")
BARK = Ramp("a8744c", "84543a", "623c2e", "462a24", "2e1d1c")
FALLS = [Ramp("e9b457", "d58f35", "a8642a", "6d5924", "3f3320", "2a2018"), Ramp("c9ad4a", "a8923c", "7f6c2c", "55481f", "37301c", "26201a"),
         Ramp("ef9a55", "cf6f38", "9a4a2c", "623426", "3b2420", "281a18"), Ramp("b9a648", "8f8636", "666228", "43431f", "2d2e1c", "20201a")]
GRASS = Ramp("c2a548", "a8923c", "948134", "82702d", "6d5924", "55431f", "3a2c18")
DIRT = Ramp("d09a63", "bd8450", "ae7344", "9e643c", "8a5334", "6b3d2b", "4a2a21")
PINK = Ramp("f7c3ac", "f0ae97", "e19a86", "c97f72", "a8625c", "7a4543", "4a2a2a")
WATER = Ramp("c4d4cf", "8fa9ab", "6f8e95", "5d7b82", "4d6974", "3f5662", "2f3f4c")
SHADE = ((0x2a, 0x18, 0x20), .36)


def hsh(*a):
    """0..1 by whole numbers"""
    h = np.zeros(np.broadcast(*a).shape, dtype=np.uint64) + np.uint64(1469598103)
    for v in a: h = (h ^ (np.asarray(v).astype(np.int64).astype(np.uint64))) * np.uint64(1099511628211); h ^= h >> np.uint64(29)
    return (h % np.uint64(1009)).astype(float) / 1009


fl = lambda v: np.floor(v).astype(int)
angle = lambda p: np.arctan2(p[:, 1], p[:, 0])


def m_plank(w=4, ax=None):
    def f(fa, p, h):
        r = np.zeros(p.shape[0])
        for a in range(3):
            q = fa == a; o = [k for k in range(3) if k != a]; c = ax if ax is not None and ax != a else (o[0] if h[o[0]] <= h[o[1]] else o[1])
            u = fl(p[q, c] + h[c]); i = u // w; r[q] = np.where((u % w == w - 1) & (2 * h[c] > w + 1), 1.6, (hsh(i, i * 0 + a) > .72) * .8 - .2)
        return r
    return f


def m_tile(tw=7, th=5, ax=(0, 1)):
    def f(fa, p, h):
        u = fl(p[:, ax[0]] + 500); v = fl(p[:, ax[1]] + h[ax[1]]); r = v // th; t = v % th; uu = u + (r % 2) * (tw // 2); i = uu // tw; a = uu % tw; n = hsh(r, i)
        k = np.where(t == th - 1, 1.5, np.where(a == 0, .9, np.where(n > .82, -.6, np.where(n < .12, .6, 0)))); return np.where((t == 0) & (a > 0), k - .5, k)
    return f


def m_thatch(fa, p, h):
    u = fl(p[:, 0] + 500); v = p[:, 1] + h[1]; n = hsh(u, (v + hsh(u, u * 0) * 6) // 5); lay = (v + hsh(u, u * 0 + 1) * 2.5) % 11
    return np.where(lay > 9.2, 1.5, np.where(n < .33, -.7, np.where(n > .82, .9, 0)))


def m_stone(bw=8, bh=5):
    def f(fa, p, h):
        z = np.where(fa == 2, fl(p[:, 1] + h[1]), fl(p[:, 2] + h[2])); u = fl(np.where(fa == 0, p[:, 1], p[:, 0]) + 300)
        r = z // bh; uu = u + (r % 2) * (bw // 2); n = hsh(r, uu // bw, fa); return np.where((z % bh == 0) | (uu % bw == 0), 1.3, np.where(n > .78, -.8, np.where(n < .2, .7, 0)))
    return f


def m_ring(bw=7, bh=4):
    def f(fa, p, h):
        u = fl((angle(p) + math.pi) * h[0]); z = fl(p[:, 2] + h[2]); r = z // bh; uu = u + (r % 2) * (bw // 2); n = hsh(r, uu // bw)
        return np.where(fa == 2, (u % bw == 0) * 1., np.where((z % bh == 0) | (uu % bw == 0), 1.3, np.where(n > .75, -.7, np.where(n < .2, .6, 0))))
    return f


def m_plaster(fa, p, h): n = hsh(fl((np.where(fa == 0, p[:, 1], p[:, 0]) + 200) / 4), fl((p[:, 2] + 200) / 3)); return np.where(n > .84, -.7, np.where(n < .1, .7, 0))
def m_straw(fa, p, h): n = hsh(fl(p[:, 0] + 99), fl(p[:, 1] + 99) // 2, fl(p[:, 2] + 99) // 2); return np.where(n < .25, -.9, np.where(n > .75, .9, 0))
def m_rings(fa, p, h): r = np.hypot(p[:, 0], p[:, 1]); return np.where(fa == 2, np.where(r > h[0] - 1.3, 1.2, np.where(r < h[0] * .35, .6, -.9)), (hsh(fl(angle(p) * 3), fl(p[:, 2] / 3)) > .6) * .8)
def m_bark(fa, p, h): return (fl(angle(p) * 3.4 + np.sin(p[:, 2] * .35) * .5) % 2 == 0) * 1.1
def back(f): return lambda fa, p, h: f(fa, p * np.array([1, -1, 1]), h)     # a roof's other slope
