"""The heretic shrine of the first dungeon as solids: whole, and broken down.

Model px X lies on column 24 + X of the 48x48 sprites, the ground at Y = 0 on their row 47. No fire here: FLAMES are the free flat places for it.
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "oak-village/src"))
from ray import *  # noqa: E402
from kit import Ramp, fl, hsh  # noqa: E402

STONE = Ramp("b5a184", "a4957d", "8c7b66", "76604c", "695545", "503f34", "38251c", "211513")
BONE = Ramp("e0ceaf", "d3bd9a", "bfac93", "9f8a73", "816f59", "604b3d", "3c2c22", "1a0e0a")
HORN = Ramp("d4c3a8", "a38f7f", "786a5e", "76604c", "695545", "503f34", "2a1a17")
CORE = Ramp("695545", "5d4c3a", "554636", "493f39", "332b28", "211513")
BLOOD = Ramp("94241f", "7b1c1a", "6e1919", "530e0f", "39070a", "2a0808")
PIT = Ramp("3c2c22", "2a1a17", "211513", "1a0e0a", "130e0c")
# where the flames stand (model px): left bowl, right bowl, the skull's crown
FLAMES = [(-15, -3.4, 17.2), (16, -3.4, 17.2), (.7, -4.4, 30.6)]


def _uv(fa, p, h):
    """whole px along a face and down from its top, its half width and height"""
    u = np.where(fa == 0, p[:, 1], p[:, 0]); v = np.where(fa == 2, p[:, 1], p[:, 2]); hu = np.where(fa == 0, h[1], h[0]); hv = np.where(fa == 2, h[1], h[2]); return u, fl(hv - v), hu, hv


def hewn(seed=0, worn=1., edge=-1.9, cracks=()):
    """old stone: a rubbed upper edge, blotches, pits; cracks: (x, w, z0, z1) dark on the front and the top"""
    def f(fa, p, h):
        u, d, hu, hv = _uv(fa, p, h); q = fl(u + 200); n = hsh(q // 2, d // 2, fa + seed); m = hsh(q, d, fa + seed + 9)
        r = np.where(n > .8, -.9, np.where(n < .2, .9, 0)) * worn + np.where(m < .05, 1.9, 0) * worn
        r = np.where((fa != 2) & (d == 0), edge + (hsh(q // 3, fa + seed) < .3) * .9, r); r = np.where((fa == 2) & ((hu - np.abs(u) < 1) | (hv - np.abs(p[:, 1]) < 1)), -1.2 + (hsh(q, d, fa * 0 + seed) < .3) * 1., r)
        for x, w, z0, z1 in cracks: j = np.where(fa == 2, fl(np.sin(p[:, 1] * 1.3) + .5), 0); r = np.where((fa != 0) & (p[:, 0] + j >= x) & (p[:, 0] + j < x + w) & ((fa == 2) & (z1 > h[2]) | (fa == 1) & (p[:, 2] >= z0) & (p[:, 2] < z1)), 3.6, r)
        return r
    return f


def recess(fa, p, h):
    """the block under the slab: darker to its top where the slab hangs over it"""
    u, d, hu, hv = _uv(fa, p, h); q = fl(u + 200); n = hsh(q // 3, d // 2, fa + 3); return np.where(fa == 2, 0, np.where(d < 2, 1.6 - (d == 1) * .5, np.where(n > .8, -.8, np.where(n < .15, .8, 0))))


def aged(seed=0):
    """old bone: paler on the crown, browner and pitted to its underside"""
    def f(fa, p, h):
        z = p[:, 2] / h[2]; n = hsh(fl(p[:, 0] + 90), fl(p[:, 2] * .8 + 90), fl(p[:, 1] * .5 + 90) + seed); return np.where(z > .72, -1, np.where(z > .3, 0, np.where(z > -.2, 1.2, 2.4))) + np.where(n < .14, 1.2, np.where(n > .85, -.7, 0))
    return f


def weave(seed=0):
    def f(fa, p, h): u, d, hu, hv = _uv(fa, p, h); q = fl(u + 200); return np.where(hsh(q, d // 5, fa * 0 + seed) < .25, .9, 0) - np.where((fa != 2) & (d < 3), .9, 0) + np.where((fa != 2) & (d > 2 * hv - 2), .8, 0)
    return f


def marrow(fa, p, h):
    """a heap's inside: old brown bones, dark between them"""
    n = hsh(fl(p[:, 0] / 1.7 + 90), fl(p[:, 2] / 1.4 + 90)); return np.where(n < .3, 2.4, np.where(n > .72, -1, 0))


def teeth(fa, p, h): return np.where(fl(p[:, 0] + 60) % 2 == 0, 2.4, -.4)


def bone(s, a, b, r=.9, base=1.6, knob=1.5):
    """a long bone: a shaft with a knob at each end"""
    g = len(s.o) + 500; s.rod(a, b, r, BONE, base=base, g=g); [s.ball(q, (knob,) * 3, BONE, base=base - .5, g=g) for q in (a, b)]


def skull(s, x, y, z, r=3., d=0, base=2.6, seed=0, tilt=0, jaw=True):
    """a man's skull that looks out along Y: crown, sockets, the jaw with its teeth (4)"""
    with at(s, x, y, z, R=Rz(d) @ Ry(tilt)):
        g = len(s.o) + 500; k = r / 3; s.ball((0, 0, .5 * k), (r, r * .9, 2.4 * k), BONE, base=base, mat=aged(seed), g=g)
        if jaw: s.box((0, 1.2 * k, -1.7 * k), (1.8 * k, 1.5 * k, 1 * k), BONE, base=base + 1, mat=teeth, g=g)
        for a in (-1, 1): s.ball((a * 1.3 * k, 2.05 * k, .75 * k), (.8 * k, .85 * k, .72 * k), PIT, base=1.6, g=g)


def lump(s, x, y, z, w, h, d=0, tilt=0, seed=0, base=3.2):
    """a broken stone, rounded by its fall: a cobble and a smaller, paler one leaning on it (2)"""
    g = len(s.o) + 500; m = lambda k: lambda fa, p, h_: np.where(hsh(fl(p[:, 0] / 1.5 + 60), fl(p[:, 2] / 1.3 + 60), fl(p[:, 1] / 2 + 60) + k) < .26, 1.1, 0) - (p[:, 2] > h_[2] * .5) * 1.
    with at(s, x, y, z, R=Rz(d) @ Ry(tilt)): s.ball((0, 0, 0), (w, w * .85, h * 1.15), STONE, base=base + .4, mat=m(seed), g=g); s.ball((w * .62, w * .35, -h * .3), (w * .55, w * .5, h * .75), STONE, base=base - .3, mat=m(seed + 1), g=g + 1)


def horned(s, x, y, z, horns=(1, 1), up=0):
    """the beast's skull: crown, brow, long nose, sockets; its horns bend out and up; up: degrees it looks up"""
    with at(s, x, y, z, R=Rx(up)):
        g = len(s.o) + 500; s.ball((0, 0, 0), (3.5, 3, 3), BONE, base=2.6, mat=aged(4), g=g); s.cyl((-.2, .2, 2.6), 1.9, .35, BONE, base=1, g=g) if any(horns) else None
        s.beam((0, 1.9, 1.7), (0, 3.4, -1.5), 2.2, BONE, base=.8, g=g); s.beam((0, .8, -.4), (0, 2, -2.8), 4.4, BONE, base=2.8, mat=aged(6), g=g); s.box((0, 2.2, -3.5), (2, 1.5, .8), BONE, base=3.2, mat=teeth, g=g)
        for a in (-1, 1): s.ball((a * 2.1, 2.3, -.4), (.9, .9, .85), PIT, base=1.4, g=g)
        for a, on in zip((-1, 1), horns):
            if not on: continue
            q = [(2.8, 1.4), (5, 2.2), (6, 4.6), (5.6, 7), (4.4, 8.2)]; w = (1.15, 1.15, .95, .65)
            for i in range(4): s.rod((a * q[i][0], 0, q[i][1]), (a * q[i + 1][0], 0, q[i + 1][1]), w[i], HORN, base=(3.4, 3.4, 3, 1)[i], g=g + 1 + a)


def bowl(s, x, y, z, r=3.3):
    """a stone bowl for fire: a dark floor within a rim (10)"""
    g = len(s.o) + 500; s.cyl((x, y, z + .45), r - .3, .45, PIT, base=.8, g=g); p = lambda k: (x + (r - .3) * math.cos(math.pi * (k + .5) / 4), y + (r - .3) * math.sin(math.pi * (k + .5) / 4), z + .8)
    for k in range(8): s.beam(p(k), p(k + 1), 1.3, STONE, base=2.4 + (k * 5 % 3) * .5, g=g)


def post(s, x, seed=0):
    """a corner post: foot and shaft, up to the slab's underside at 11.4"""
    s.box((x, -3.2, 1.65), (4.5, 3.2, 1.65), STONE, base=3.3, mat=hewn(seed, .8), g=300 + seed); s.box((x, -4.2, 3.9), (3.5, 3, .7), STONE, base=3.8, mat=hewn(seed + 1), g=300 + seed); s.box((x, -4.5, 7.8), (3, 3, 3.7), STONE, base=3.3, mat=hewn(seed + 2, .9, 1.4), g=301 + seed)


def shrine(s):
    for x, k in ((-13.5, 10), (14.5, 20)): post(s, x, k)
    s.box((.5, -6.2, 5.7), (10, 2.8, 5.7), CORE, base=2, mat=recess, g=330)
    s.box((.5, -4.3, 13.9), (18.5, 4.3, 2.4), STONE, base=3, mat=hewn(31, .5, cracks=((10.5, 1, -.6, 9), (9.5, 1, -9, -.6))), g=331)
    for x, y, z in FLAMES[:2]: bowl(s, x, y, 16.3)
    cloth(s); heap(s); horned(s, .9, -4.4, 27.7)


def cloth(s):
    """over the slab's edge and down its front: strips with folds between, torn at the foot"""
    for x, w, y, z, b in ((-4.5, .5, .4, 5.2, 4), (-3.5, .5, .7, 5, 1.6), (-2.5, .5, .4, 5.6, 3), (-1.5, .5, .8, 3.4, 1.8), (0, 1, 1, 1.4, .9), (1.5, .5, 1.1, .4, .6), (2.5, .5, .8, 1.6, 1.6), (3.5, .5, .4, 5.8, 3), (4.5, .5, .7, 5.4, 1.4), (5.5, .5, .4, 5, 4)):
        s.box((x, y / 2, (16.6 + z) / 2), (w, y / 2 + .1, (16.6 - z) / 2), BLOOD, base=b, mat=weave(int(x * 2)), g=340)
    s.box((.5, -1.1, 16.45), (5, 1.4, .25), BLOOD, base=1.4, mat=weave(7), g=340)


def heap(s):
    s.ball((.5, -5, 18), (8.4, 3.4, 4.6), BONE, base=5, mat=marrow, g=360); s.ball((.7, -5, 21.8), (5.8, 2.8, 3.6), BONE, base=4.6, mat=marrow, g=360)
    skull(s, -6.2, -3.6, 18.8, 3.1, -8, 3.3, 1); skull(s, .6, -2.8, 18.5, 2.7, 0, 3, 2); skull(s, 7, -3.6, 18.7, 3, 10, 3.3, 3)
    skull(s, -4.4, -4.4, 23.4, 2.5, -14, 3, 5); skull(s, 5.7, -4.6, 23, 2.4, 16, 3.8, 6); bone(s, (-2.6, -2, 21.9), (4.2, -1.8, 22.3), .7, 2.8, 1); bone(s, (-9.8, -2.2, 19.6), (-7.8, -1.2, 16.9), .9, .8, 1.1)


def shrine_broken(s):
    """one post still stands; the slab lies on the rubble, skulls and the cloth before it"""
    with at(s, 0, -3.5):
        post(s, 14.5, 20); s.box((15, -2.9, 13.9), (4, 3, 2.4), STONE, base=3, mat=hewn(41, .8), g=331); bowl(s, 15.1, -1.7, 16.2, 3.8)
    s.box((8.8, -7.4, 5.2), (1.8, 2, 5.2), CORE, base=2.6, mat=recess, g=330); s.box((9.9, -7.4, 11.2), (.9, 1.8, 1.8), CORE, base=2.4, mat=recess, g=330); s.box((7, -6.8, 4), (1.4, 2, 4), CORE, base=1.4, mat=recess, R=Ry(-12), g=332)     # what is left of the block
    s.box((-12.8, -6.8, 9), (6.7, 3.1, 2.2), STONE, base=3, mat=hewn(51, .7, cracks=((1.5, 1, 0, 9),)), R=Rz(-27) @ Ry(-3), g=335)
    for x, y, z, w, d, h, a, k in ((-15, -6, 3.4, 3.6, 2.6, 3.4, 12, 1), (-8.6, -7, 4.6, 3.4, 2.4, 4.6, -10, 2), (-2, -7.2, 3, 5, 2.4, 3, 6, 3), (3.4, -7, 2.6, 4, 2.2, 2.6, -8, 4), (17.4, -4, 1.4, 2, 1.8, 1.4, 20, 5), (-18, -4.4, 1.5, 2.2, 1.8, 1.5, -20, 6)):
        s.box((x, y, z), (w, d, h), CORE, base=1.8, mat=hewn(60 + k, .8, .4), R=Rz(a), g=340 + k)
    horned(s, -3.7, -4, 8.8, (0, 0), 36)
    q = [(2.2, 9.2), (3.6, 11.4), (3.7, 13.6), (2.4, 15.2)]
    for i in range(3): s.rod((q[i][0], -4.4, q[i][1]), (q[i + 1][0], -4.4, q[i + 1][1]), (1.3, 1.1, .8)[i], HORN, base=(3.6, 3.4, 3)[i], g=350)
    skull(s, 4.6, -4, 6.4, 3.3, 8, 3, 11); skull(s, 6.8, -1.6, 2, 2.5, 14, 3.2, 12, 10, False); skull(s, -12.8, -4, 4.4, 2.6, -6, 3.6, 16); skull(s, -14.2, -.8, 1, 2.1, 0, 3.2, 17, 0, False)
    skull(s, 11.2, -2, 2.4, 2.3, -10, 3.4, 13, 8, False); lump(s, 14.8, -2.8, 2.1, 2.2, 1.8, -16, -10, 71); lump(s, 18.6, -2.8, 1.6, 2.1, 1.4, 24, 8, 73); lump(s, -18.2, -2.8, 1.6, 2.1, 1.4, -160, -8, 75); lump(s, 12.4, -.4, .8, 1.5, .8, 40, 0, 77, 3.8); lump(s, -9.6, -1.4, 1.2, 1.7, 1, 30, 10, 79, 3.8)
    bone(s, (-9.6, -2.6, 7.6), (-6.6, -1.2, 4), .9, .8, 1.1); bone(s, (6.4, -4.4, 9.6), (9.4, -4, 6), .7, 2.6, 1); bone(s, (7, .3, .8), (10, .1, .8), .6, 2.6, .8)
    # the cloth, flung over the rubble and down to the ground
    for x, y, z, w, d, a, e, b in ((-4, -1.6, 1.6, 3.6, 2.9, 20, 0, 1), (-1.4, -1.8, 2.4, 2.4, 3.2, 26, 0, .7), (.9, -2.4, 2.8, 1.9, 2.4, 26, 5, 1.7), (3.4, -2.6, 2.5, 1.9, 1.5, 26, 8, 1.2), (-7.6, -2.4, 1.6, 1.9, 1.8, 18, 0, 1.6), (-1.4, .2, .4, 1.6, 1.4, 8, 0, 1.4), (-6, .4, .3, 1.2, .8, 4, 0, 3.4)):
        s.box((x, y, z), (w, d, .45), BLOOD, base=b, mat=weave(int(x * 3) + 40), R=Ry(e) @ Rx(-a), g=360)


ALL = {"shrine": shrine, "shrine_broken": shrine_broken}
