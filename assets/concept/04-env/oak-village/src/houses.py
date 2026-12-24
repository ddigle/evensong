"""The village's buildings as solids. Every model draws round (0, 0) on the ground; build.py turns it."""
from ray import *
from kit import *

ROOF = {"hay": (HAY, m_thatch, 1.35), "red": (RED, m_tile(), 1.5), "plum": (PLUM, m_tile(), 1.5), "blue": (BLUE, m_tile(), 1.4)}
WALL = {"plaster": (PLAS, m_plaster, .8), "stone": (STON, m_stone(), 1.3)}


def door(s, x, y, h=13, w=5, d=0, arch=False):
    with at(s, x, y, 0, d):
        s.box((0, .3, h / 2 + 3), (w + 1.3, 1.1, h / 2 + 3), WOOD, base=1, g=1820); s.box((0, 1.1, h / 2 + 2.5), (w - .2, 1, h / 2 + 1.8), WOOD, base=2.1, mat=m_plank(3, 0), g=1821)
        if arch: s.add("cyl", (0, .3, h + 4), (w + 1.3, w + 1.3, 1.1), WOOD, base=1, R=Rx(90), g=1820); s.add("cyl", (0, 1.2, h + 3.6), (w - .2, w - .2, 1), WOOD, base=2.1, R=Rx(90), mat=lambda fa, p, h_: (fl(p[:, 0] + 60) % 3 == 0) * 1.4, g=1821)
        s.box((w - 2.2, 2.3, h / 2 + 3), (.7, .4, .8), GOLD, base=.6, g=1821); s.box((0, 3, 1.1), (w + 2, 3, 1.2), STON, base=1.1)
        for z in (6, h): s.box((-1, 2.2, z), (w - 1.6, .2, .6), BLUE, base=3, g=1821)


def pane(fa, p, h): u = p[:, 0] + p[:, 2]; return np.where(u > 1.5, -.9, np.where(u < -3, .7, 0))


def window(s, x, y, z, d=0, r=3.8, box=False, arch=False, shut=None):
    v = 1.4 if arch else 1
    with at(s, x, y, 0, d):
        g = 1850 + len(s.o); s.box((0, .2, z), (r + 1.3, .9, (r + 1.3) * v), WOOD, base=1.2, g=g); s.box((0, 1.2, z), (r, .4, r * v), FIRE, base=2.1, glow=True, mat=pane, g=g)
        s.box((0, 1.7, z), (.62, .3, r * v), WOOD, base=2.2, g=g); s.box((0, 1.7, z), (r, .3, .62), WOOD, base=2.2, g=g); s.box((0, 1.4, z - r * v - 1.6), (r + 2.2, 1.7, .8), WOOD, base=.6, g=g)
        if shut:
            for a in (-1, 1): s.box((a * (r + 3.7), .7, z), (2.1, .7, r + 1), shut, base=1.7, mat=m_plank(2, 2), g=g + 2)
        if box:
            s.box((0, 2.4, z - r - 3.4), (r + 1.6, 1.8, 1.6), WOOD, base=1.7, g=g + 1)
            for k in range(5): s.ball((-r + k * r / 2, 2.6, z - r - 1.2), (1.5, 1.5, 1.4), (RED, LEAF, HAY, LEAF, PLUM)[k], base=1, g=g + 1)


def chimney(s, x, y, top, r=4, z0=10):
    s.box((x, y, (top + z0) / 2), (r, r * .9, (top - z0) / 2), STON, base=1.6, mat=m_stone(5, 4), g=1840); s.box((x, y, top - 4), (r + .7, r * .9 + .7, .7), STON, base=1.1, g=1841)
    s.box((x, y, top + 1), (r + 1.3, r * .9 + 1.3, 1.4), STON, base=.8, g=1841); s.box((x, y, top + 2.5), (r - .8, r * .9 - .8, .1), SOOT, base=3, g=1841)
    s.cyl((x, y, top + 4), r * .62, 2.4, RED, base=2.2, g=1842); s.cyl((x, y, top + 6), r * .72, .6, RED, base=1.6, g=1842); s.cyl((x, y, top + 6.62), r * .45, .05, SOOT, base=3.4, g=1842)


def house(s, W, DD, Hh, roof="red", wall="plaster", frame=True, over=5, rise=None, chim=None, studs=2, gables=(-1, 1)):
    """the ridge along X; walls Hh high"""
    pal, mat, rb = ROOF[roof]; wp, wm, wb = WALL[wall]; rh = rise or DD * 1.02
    s.box((0, 0, 3), (W + .9, DD + .9, 3), STON, base=1.5, mat=m_stone(), g=1800); s.box((0, 0, Hh / 2), (W, DD, Hh / 2), wp, base=wb, mat=wm, g=1800); n = int(rh // 2)
    for a in gables:
        for k in range(n): s.box((a * (W - 1), 0, Hh + k * 2 + 1), (1, DD * (1 - (k + .4) / n), 1.05), wp, base=wb, mat=wm if wall == "plaster" else plain, g=1800)
    if frame:
        for a in (-W, W):
            for b in (-DD, DD): s.beam((a, b, 5), (a, b, Hh), 2.4, base=1.3, g=1801)
            s.beam((a, -DD, Hh - 1), (a, DD, Hh - 1), 2.2, base=1.4, g=1801); s.beam((a, 0, Hh), (a, 0, Hh + rh - 3), 2, base=1.4, g=1801); s.beam((a, -DD, 7), (a, DD, 7), 1.8, base=1.5, g=1801)
            for b in (-1, 1): s.beam((a, b * DD * .55, Hh), (a, 0, Hh + rh * .45), 1.7, base=1.5, g=1801)
        for b in (-DD, DD):
            s.beam((-W, b, Hh - 1), (W, b, Hh - 1), 2.2, base=1.4, g=1801); s.beam((-W, b, 7), (W, b, 7), 1.8, base=1.5, g=1801)
            for i in range(1, studs + 1): x = -W + 2 * W * i / (studs + 1); s.beam((x, b, 6), (x, b, Hh), 1.8, base=1.5, g=1801)
    run = DD + over; rr = rh * run / DD; ln = math.hypot(run, rr) / 2; ang = math.degrees(math.atan2(rr, run)); zt = Hh + rh + 1.5
    for b in (-1, 1):
        s.box((0, b * run / 2, zt - rr / 2), (W + over, ln, 1.5), pal, base=rb, mat=mat if b > 0 else back(mat), R=Rx(-b * ang), g=1810 + b)
        for a in (-1, 1): s.beam((a * (W + over + .6), b * run, zt - rr - .6), (a * (W + over + .6), 0, zt - .2), 2.2, base=1.0, g=1812)
    s.beam((-W - over - 1, 0, zt + 1), (W + over + 1, 0, zt + 1), 3, pal=pal, base=.7, mat=lambda fa, p, h: (fl(p[:, 2] + 300) % 6 == 0) * 1.3, g=1813)
    if chim: chimney(s, chim[0], chim[1], zt + chim[2])


def dormer(s, x, DD, Hh, roof):
    pal, mat, rb = ROOF[roof]
    with at(s, x, DD * .52, Hh, 90):
        s.box((0, 0, 5), (7, 5, 6), PLAS, base=1, g=1860); [s.box((6, 0, 11 + k * 1.6), (1, 4.4 - k * 1.4, .9), PLAS, base=1, g=1860) for k in range(3)]
        for b in (-1, 1): s.box((-2, b * 3.6, 12.6), (10, 5.4, 1.2), pal, base=rb + (.9 if b > 0 else .2), R=Rx(-b * 42), g=1861 + b); s.beam((8.2, b * 7.6, 8.6), (8.2, 0, 16.4), 1.8, base=1, g=1864)
        window(s, 7, 0, 6, d=-90, r=2.6)


def cottage(s):
    house(s, 30, 17, 24, "hay", chim=(16, -6, 5)); door(s, 0, 17); dormer(s, -12, 17, 24, "hay")
    for x in (-18, 18): window(s, x, 17, 15, box=True, shut=RED)
    window(s, 30, 6, 15, d=-90, r=3.2); window(s, -30, 6, 15, d=90, r=3.2)
    # a wood store under the west gable's eave
    for r_ in range(3): [s.rod((-32.6, -12 + i * 4.4 + r_ * 2.2, 2.2 + r_ * 3.7), (-39, -12 + i * 4.4 + r_ * 2.2, 2.2 + r_ * 3.7), 2.1, WOOD, base=1.2, g=1880 + r_ * 5 + i, mat=m_rings) for i in range(3 - r_)]


def small(s, roof="plum"):
    house(s, 20, 15, 22, roof, chim=(-10, -5, 4), studs=0); door(s, 8, 15); window(s, -8.5, 15, 14, box=True, shut=BLUE); window(s, 20, 0, 14, d=-90); window(s, -20, 0, 14, d=90)
    s.box((8, 20.5, 25.5), (7.5, 5, 1), ROOF[roof][0], base=2, mat=m_tile(5, 4), R=Rx(-28), g=1870); [s.beam((8 + a * 6.6, 16, 19), (8 + a * 6.6, 23, 23), 1.4, base=1.3, g=1871) for a in (-1, 1)]     # a little roof over the door


def inn(s):
    house(s, 46, 20, 31, "red", chim=(-32, -7, 7), studs=5)
    with at(s, 8, 16, 0, 90): house(s, 16, 17, 31, "red", studs=1, gables=(1,)); window(s, 16, 0, 40, d=-90, r=3.2)
    door(s, 8, 32, h=15, w=6)
    for x in (-34, -20, 34): window(s, x, 20, 20, box=True)
    for x in (-32, 34): dormer(s, x, 20, 31, "red")
    for x, d in ((46, -90), (-46, 90)): window(s, x, 7, 20, d=d); window(s, x, 0, 39, d=d, r=2.8)
    window(s, -3, 32, 20); window(s, 19, 32, 20)
    # the board with the jug on it, and a lantern by the door
    s.beam((29, 31, 0), (29, 31, 31), 2.4, base=1.1); s.beam((29, 31, 29), (41, 31, 29), 1.8, base=1); s.beam((29, 31, 23), (34, 31, 28.6), 1.3, base=1.5); [s.box((x, 31, 27.4), (.5, .5, 1.2), SOOT, base=2) for x in (33.4, 39.4)]
    s.box((36.4, 31, 21.2), (5, .9, 5.2), WOOD, base=.8, g=1881); s.box((36.4, 32, 20.6), (2.2, .4, 2.6), GOLD, base=1, g=1881); s.box((39.4, 32, 20.8), (.7, .4, 1.6), GOLD, base=1.6, g=1881); s.box((36.4, 32, 23.6), (2.4, .4, .7), CLOTH, base=.4, g=1881)
    s.box((-.6, 33.6, 21), (1.6, 1.6, 2.4), FIRE, base=1.2, glow=True, g=1882); s.box((-.6, 33.6, 24), (2.3, 2.3, .8), BLUE, base=2.8, g=1883); s.box((-.6, 33.6, 18.2), (2, 2, .6), BLUE, base=3, g=1883)
    s.box((-27, 23.4, 4.2), (11, 1.7, .8), WOOD, base=1); [s.box((-27 + a, 23.4, 1.8), (1, 1.6, 1.8), WOOD, base=2) for a in (-9, 9)]      # a bench at the wall


def smithy(s):
    """the house to the left, the open forge under its own roof to the right; part "fire" is the hearth's fire"""
    X = -20
    with at(s, X): house(s, 22, 17, 26, "blue", wall="stone", frame=False, chim=None); door(s, -8, 17); window(s, 10, 17, 16, shut=WOOD); window(s, -22, 0, 16, d=90)
    with at(s, X + 43):
        s.block((0, 0, 4), (20, 16, 4))
        for a in (-18.5, 18.5):
            for b in (-14, 16): s.beam((a, b, 0), (a, b, 37 if b > 0 else 47), 2.9, base=1.4); s.box((a, b, 1.2), (2.4, 2.4, 1.2), STON, base=1.3)
            s.beam((a, 16, 29), (a * .62, 16, 36), 1.6, base=1.5)
        s.beam((-20, 16, 37), (20, 16, 37), 2.6, base=1.3); s.box((0, -1.4, 44), (22.5, 19, 1.4), BLUE, base=1.5, mat=m_tile(), R=Rx(-18), g=1890); s.box((0, -15, 19), (19, 1.2, 19), STON, base=2.2, mat=m_stone(), g=1889)
        # the hearth: a stone breast with a mouth, the fire on its bed
        s.box((1, -12, 9.5), (13, 1, 9.5), SOOT, base=2.2, g=1891); [s.box((1 + a * 11.4, -4, 9), (2.6, 9, 9), STON, base=1.2, mat=m_stone(6, 4), g=1891) for a in (-1, 1)]
        s.box((1, -4, 2.2), (9, 8.6, 2.2), STON, base=1.5, mat=m_stone(6, 4), g=1891); s.box((1, -4, 19.4), (14.8, 9.8, 1.7), STON, base=.6, mat=m_stone(7, 9), g=1892); s.box((1, -5, 23.4), (11.6, 7.4, 2.6), STON, base=1.4, mat=m_stone(6, 4), g=1891); s.box((1, -7, 27.6), (8.4, 5.4, 2), STON, base=1.3, mat=m_stone(6, 4), g=1891)
        chimney(s, 1, -9, 60, 5.5, 28)
    return s


def fire(s, ph=0):
    """the fire in the smithy's hearth (drawn within the smithy, only its own px kept)"""
    smithy(s); s.part = "fire"; w = lambda k, a: math.sin(ph * 2 * math.pi + k * 2.1) * a
    with at(s, 22, 3):
        s.box((1, -4, 5), (8.6, 8.4, .8), FIRE, base=4, glow=True, g=1895, mat=lambda fa, p, h: -2.6 * (hsh(fl(p[:, 0] / 2 + 40), fl(p[:, 1] / 2.6 + 40), p[:, 0] * 0 + round(ph * 5)) > .45))
        s.box((1, -11, 11), (8.8, .3, 6.6), FIRE, base=5.2, glow=True, g=1895, mat=lambda fa, p, h: np.where((np.abs(p[:, 0]) < 5) & (p[:, 2] < 1), -.9, 0))
        for k, (x, y, r_, h) in enumerate(((-4.6, -6, 2.1, 7.5), (-1.4, -5, 2.6, 10), (2.2, -6, 3, 12), (5.6, -5, 2.2, 8), (.2, -2, 1.9, 6), (3.8, -1.4, 1.7, 5))):
            H = h * (.84 + .24 * abs(w(k, 1))); s.cone((x + w(k, .6), y, 5.6 + H / 2), r_, H / 2, FIRE, base=2.2 + (k < 4) * .5, glow=True, g=1896 + k, mat=lambda fa, p, h_: np.clip(p[:, 2] / h_[2], -1, 1) * 1.7)


def chapel(s):
    """parts: "nave" and "tower", each a piece of its own: a walker may stand between their fronts"""
    s.part = "nave"
    with at(s, 0, -10, 0, 90):
        house(s, 34, 20, 30, "blue", wall="stone", frame=False, rise=26)
        for y, d in ((20, 0), (-20, 180)):
            for x in (-20, 0, 20): window(s, x, y, 18, d=d, arch=True, r=3.4)
            for x in (-10, 10, 32): b = 1 if y > 0 else -1; s.box((x, y + b * 1.6, 11), (1.9, 2, 11), STON, base=1.1, mat=m_stone(6, 5)); s.box((x, y + b * 1.2, 23), (1.6, 1.4, 1.6), STON, base=.8)
    s.part = "tower"
    with at(s, 0, 30):
        s.box((0, 0, 24), (9.8, 9, 24), STON, base=1.2, mat=m_stone(), g=1900); s.box((0, 0, 3), (11, 10.2, 3), STON, base=1.4, mat=m_stone(), g=1901); s.box((0, 0, 48.4), (11.2, 10.4, 1.4), STON, base=.7, g=1902); s.box((0, 0, 30), (10.4, 9.6, .9), STON, base=.8, g=1902)
        # the belfry, open on four sides, the bell in it
        for a in (-8.6, 8.6):
            for b in (-7.8, 7.8): s.beam((a, b, 49), (a, b, 69), 2.7, base=1)
        for b in (-7.8, 7.8): s.beam((-8.6, b, 69), (8.6, b, 69), 2.2, base=1.2)
        for a in (-8.6, 8.6): s.beam((a, -7.8, 69), (a, 7.8, 69), 2.2, base=1.2)
        s.box((0, -7, 57), (7.4, .5, 7), SOOT, base=2.6, g=1903); s.beam((-8.6, 0, 66), (8.6, 0, 66), 1.8, base=1.4)
        s.cyl((0, 1, 55.4), 5.6, .9, GOLD, base=1.7, g=1904); s.cyl((0, 1, 58), 4.4, 2.6, GOLD, base=.9, g=1904); s.ball((0, 1, 60.6), (4.4, 4.4, 3.4), GOLD, base=.7, g=1904); s.ball((0, 1.4, 53.8), (1.3, 1.3, 1.5), SOOT, base=1.4)
        for k in range(14): s.box((0, 0, 70.6 + k * 1.9), (11.4 * (1 - k / 14.4), 10.8 * (1 - k / 14.4), 1), BLUE, base=1.3 + (k % 3 == 2) * .9, g=1905)
        s.ball((0, 0, 98), (1.7, 1.7, 2.6), GOLD, base=.6)
        door(s, 0, 9, h=15, w=5.6, arch=True)
        s.add("cyl", (0, 9.1, 38.5), (5, 5, .9), WOOD, base=1.1, R=Rx(90), g=1906); s.add("cyl", (0, 9.6, 38.5), (3.8, 3.8, .9), FIRE, base=2, glow=True, R=Rx(90), g=1906, mat=lambda fa, p, h: np.where(np.hypot(p[:, 0], p[:, 1]) < 1.2, -1.4, np.where(fl(angle(p) * 8 / 6.2832 + .5) % 2 == 0, 1.2, 0)))
    # steps before the door
    s.box((0, 43, .9), (9, 4.4, .9), STON, base=1.2, mat=m_stone(9, 9))


HUB = (0, 27, 52)       # the middle of the mill's wheel


def mill(s):
    for k in range(12): s.cyl((0, 0, 2 + k * 4), 21.4 - k * .62, 2.1, STON if k < 4 else PLAS, base=1.3 if k < 4 else .8, mat=m_ring(8, 5) if k < 4 else (lambda fa, p, h, k=k: (hsh(fl(angle(p) * 5), fl(angle(p) * 0 + k // 2)) > .8) * -.6 + (hsh(fl(angle(p) * 7), fl(angle(p) * 0 + k)) < .08) * .8), g=1950 + (k > 3))
    s.cyl((0, 0, 17.6), 20.6, 1.1, WOOD, base=1.2); s.cyl((0, 0, 48.6), 16.6, 1.5, WOOD, base=1.1); s.cyl((0, 0, 49.4), 14.6, 3, WOOD, base=1.8, mat=m_plank(4, 0))
    s.cone((0, 0, 63), 18.6, 12.4, RED, base=1.5, mat=lambda fa, p, h: (fl(p[:, 2] + 50) % 5 == 0) * 1.4 + (hsh(fl(angle(p) * 5 + fl((p[:, 2] + 50) / 5) * .5), fl((p[:, 2] + 50) / 5)) > .7) * -.7 + (hsh(fl(angle(p) * 5 + fl((p[:, 2] + 50) / 5) * .5), fl((p[:, 2] + 50) / 5)) < .15) * .7)
    s.ball((0, 0, 75.6), (1.7, 1.7, 2.2), GOLD, base=.8); door(s, 0, 20.4, h=15, arch=True); window(s, 0, 17.4, 35, r=3.2)
    for d in (62, -62): window(s, 17.6 * math.sin(math.radians(d)), 17.6 * math.cos(math.radians(d)), 32, d=-d, r=2.8)
    s.rod((0, 8, 52), (0, 25.4, 52), 2.4, base=1.2)


def sails(s, ph=0):
    """the wheel round its own hub: phases are steps of a quarter turn"""
    s.free = True
    for q in range(4):
        t = math.radians(20 + 90 * ph + 90 * q); u = np.array([math.cos(t), 0, math.sin(t)]); v = np.array([-u[2], 0, u[0]])
        s.beam((0, 0, 0), u * 49, 2.2, base=1, g=1960); R = np.stack([u, np.array([0, 1., 0]), v], 1)
        s.box(u * 30 + v * 5.6, (17.4, .4, 5.2), CLOTH, base=1.05, R=R, g=1961, mat=lambda fa, p, h: ((fl(p[:, 0] + 60) % 6 == 0) | (np.abs(p[:, 2]) < .5) | (np.abs(p[:, 0]) > h[0] - 1) | (np.abs(p[:, 2]) > h[2] - 1)) * 2.3)
    s.ball((0, 1.4, 0), (3.2, 2, 3.2), WOOD, base=.8)


ALL = dict(cottage=cottage, small=small, inn=inn, smithy=smithy, fire=fire, chapel=chapel, mill=mill, sails=sails)
