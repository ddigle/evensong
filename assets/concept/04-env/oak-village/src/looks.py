"""What the oak village got for the 3D view (R105): things that are only looked at. They block nothing, they are in no flat picture, and the rules'
cells know nothing of them, so every oak village made before has them too. Each is one mesh; its foot is where it is put, heights from ground.lift."""
import functools, random
import ground
from nature import crown
from ray import *
from kit import *

ROCK = Ramp("c3ad8e", "a5917a", "867667", "6b5c52", "4a3d3a")
EARTH = Ramp("a98a68", "8d7055", "735844", "5a4437", "3f2f2a")
TURF = Ramp(*GRASS.name[:6])


@functools.lru_cache(1)
def land(): fd = ground.fields(); return fd, ground.lift(fd)


def z_at(x, y): t = land()[1]; return float(t[int(min(max(y, 0), t.shape[0] - 1)), int(min(max(x, 0), t.shape[1] - 1))])


class Spot:
    """village px -> the model's space round the foot (x, y)"""
    def __init__(s, x, y): s.x, s.y, s.z = x, y, z_at(x, y)
    def __call__(s, x, y, up=0., lie=None): return x - s.x, (y - s.y) / A, (z_at(x, y) if lie is None else lie) - s.z + up


def m_rock(seed):
    """broad planes with a crack here and there, moss from the top"""
    def f(fa, p, h):
        a, b = np.where(fa == 0, p[:, 1], p[:, 0]), np.where(fa == 2, p[:, 1], p[:, 2]); j = fl(b / 2.2 + 60 + hsh(fl(a / 2 + 70), seed) * .8); n = hsh(fl(a / 4.6 + 60 + hsh(j, seed) * 3), j, seed); w = fl(a + 60 + seed + b * .6)
        r = np.where(n > .82, -.6, np.where(n < .16, .6, 0)) + np.where((w % 11 == 0) & (hsh(fl(b / 4 + 40), w) > .4), 1.3, 0) + np.where(b < -h[2] + 1.4, .8, 0) * (fa != 2)
        return np.where(fa == 2, r - .5, r)
    return f


def m_turf(fa, p, h): n = hsh(fl(p[:, 0] + 80), fl(p[:, 1] / 2 + 80)); return np.where(n > .86, 1, np.where(n < .1, -1, 0)) + (fa != 2) * 1.2


def edges(i):
    """the south edge of rise i: (x, y) by px of its length, longest run"""
    fd = land()[0]; m = fd["inside"]; out = []
    for x in range(m.shape[1]):
        c = np.flatnonzero(m[:, x])
        if len(c) and (x < 380) == (i == 1) and fd["high"][x] >= 4: out.append((x, int(c[-1])))
    return out


def bank(s, i, at_):
    """the rise's face: courses of rock set in the slope, turf over its lip, rubble and leaves at its foot"""
    at_ = Spot(*at_); fd = land()[0]; r = random.Random(40 + i); line = edges(i); k = 3
    while k < len(line) - 4:
        ex, ey = line[k]; a, b = line[max(0, k - 5)], line[min(len(line) - 1, k + 5)]; run = math.hypot(b[0] - a[0], (b[1] - a[1]) / A); d = math.degrees(math.atan2((b[1] - a[1]) / A, b[0] - a[0])); w = r.uniform(4.6, 8.4); hop = max(1, round(w * 1.72 * (b[0] - a[0]) / run)); k += hop
        h = float(fd["high"][ex]); H = h * ground.RISE; near = fd["slope"][max(0, ey):ey + 18, max(0, ex - 5):ex + 6].any()
        if near and r.random() < .75 or fd["slope"][ey + 3, ex]: continue
        big = H > 11; pal = lambda: EARTH if r.random() < .2 else ROCK; g = 5000 + k
        for q in range(2 if big else 1):       # the lower course stands out, the upper one lies back
            t = (.5, .24)[q] if big else .4; hz = H * ((.36, .3)[q] if big else .52) * r.uniform(.88, 1.12); cx = ex + r.uniform(-2, 2) + q * hop * .5; X, Y, _ = at_(cx, ey + h * t)
            zz = (hz - 1.5 if q == 0 else H * .92 - hz) + z_at(cx, ey + h + 3) - at_.z; tilt = Rz(d + r.uniform(-13, 13)) @ Rx(r.uniform(-14, -3)) @ Ry(r.uniform(-5, 5))
            s.box((X, Y, zz), (w * r.uniform(.94, 1.12), r.uniform(4.2, 5.6), hz), pal(), base=1.25 + r.uniform(-.25, .45), mat=m_rock(k + q * 50), R=tilt, g=g + q * 1000)
        X, Y, Z = at_(ex, ey + .5); s.box((X, Y + 1.6, Z - .95), (w * 1.1, 2.7, 1.1), TURF, base=2.1, mat=m_turf, R=Rz(d + r.uniform(-4, 4)) @ Rx(-9), g=g + 3000)       # the lip
        for _ in range(7): u = r.uniform(-w, w); up = r.random() < .4; s.box((X + u, Y + (1.5 if up else 4.3) + u * math.sin(math.radians(d)), Z + (1 if up else -1.7)), (.5, .5, r.uniform(1.2, 2.8)), TURF, base=1.2 + r.random() * 2, g=g + 3000)
        if big and r.random() < .55:
            X, Y, Z = at_(ex + r.uniform(-5, 5), ey + h * r.uniform(.8, .98)); R_ = r.uniform(1.6, 3.2); s.ball((X, Y, Z + R_ * .3), (R_ * 1.25, R_, R_ * .85), pal(), base=1.2, mat=m_rock(k + 9), g=g + 4000)
        if big and r.random() < .22: X, Y, Z = at_(ex, ey + h * .82); crown(s, X, Y, Z + 2.2, r.uniform(3.6, 5.2), FALLS[r.choice((0, 1, 1, 3, 2))], k, 9, .8, g + 5000, None, .46)


def stairs(s, i, at_):
    """broad worn stones where road i climbs its rise"""
    at_ = Spot(*at_); c = ground.curve(ground.ROADS[i][0]); fine = np.concatenate([np.linspace(a, b, 12, endpoint=False) for a, b in zip(c[:-1], c[1:])]); fd, T = land(); r = random.Random(i)
    on = [q for q in range(3, len(fine) - 3) if 0 <= fine[q][0] < T.shape[1] and 0 <= fine[q][1] < T.shape[0] and fd["slope"][max(0, int(fine[q][1]) - 9):int(fine[q][1]) + 10, max(0, int(fine[q][0]) - 6):int(fine[q][0]) + 7].any()]; last = None
    for q in on:
        z = z_at(*fine[q])
        p = np.array([fine[q][0], fine[q][1] / A])
        if last is not None and np.hypot(*(p - last)) < 8.4 or not .8 < z < 17.6: continue
        last = p; v = fine[q + 3] - fine[q - 3]; d = math.degrees(math.atan2(v[1] / A, v[0])) + 90; X, Y, Z = at_(*fine[q])
        for side in (-1, 1): w = r.uniform(4.2, 5.4); o = side * (w + .25); a = math.radians(d); s.box((X + o * math.cos(a), Y + o * math.sin(a), Z - .5), (w, r.uniform(3.3, 3.8), 1.8), ROCK, base=.75 + r.random() * .5, mat=m_rock(q + side), R=Rz(d + r.uniform(-5, 5)), g=6000 + q + side)


def lantern(s, x, y, z, k, cord=2.):
    s.box((x, y, z - cord / 2), (.3, .3, cord / 2), SOOT, base=1); z -= cord; p = (GLOW, FIRE)[k % 2]; g = 7000 + k * 3 + round(x)
    s.cyl((x, y, z - .5), 1.5, .5, WOOD, base=2, g=g); s.ball((x, y, z - 3.4), (2.7, 2.7, 2.9), p, base=(1.5, 2.6)[k % 2], glow=True, mat=lambda fa, q, h: (fl(q[:, 2] + 40) % 2 == 0) * 1.1, g=g + 1); s.cyl((x, y, z - 6.4), 1.3, .45, WOOD, base=2, g=g)


def garland(s, to, n=4, sag=9., seed=0):
    """a line from the oak (height to[0]) to (to[1], to[2]) at height to[3]: small flags, and a paper lantern between them"""
    z0, x1, y1, z1 = to; m = max(12, round(math.hypot(x1, y1) / 5)); r = random.Random(seed); p = lambda t: np.array([x1 * t, y1 * t, z0 + (z1 - z0) * t - sag * 4 * t * (1 - t)]); d = math.degrees(math.atan2(y1, x1)); lit = {round((k + 1) * m / (n + 1)) for k in range(n)}
    for k in range(m):
        s.beam(p(k / m), p((k + 1) / m), .7, CLOTH, base=2.4, g=7100); q = p((k + .5) / m)
        if k in lit: lantern(s, *q, k); continue
        c = (RED, HAY, CLOTH, BLUE, PLUM)[(k * 2 + seed) % 5]
        for j, w in enumerate((1.7, 1.15, .55)): s.box(q - (0, 0, 1 + j * 1.3), (w, .25, .7), c, base=.8, R=Rz(d + r.uniform(-9, 9)) @ Rx(6), g=7200 + k)


def oaklight(s):
    """lanterns on cords under the oak's crown"""
    for k, (x, y, z, c) in enumerate(((-40, 24, 66, 9), (-22, 36, 66, 17), (24, 36, 68, 12), (43, 23, 66, 16), (-57, 10, 58, 7), (60, 10, 58, 10))): lantern(s, x, y, z, k, c)


def climber(s, v, stems, seed=0, R_=4.6):
    """leaves up a wall: stems (x, y, from, to, lean)"""
    r = random.Random(seed)
    for a, (x, y, z0, z1, lean) in enumerate(stems):
        n = max(2, round((z1 - z0) / 4.4))
        for k in range(n + 1): t = k / n; crown(s, x + lean * t + r.uniform(-1, 1), y, z0 + (z1 - z0) * t, R_ * (1.05 - .4 * t) * r.uniform(.85, 1.1), FALLS[v if r.random() < .8 else (v + 1) % 4], seed + a * 20 + k, 8, .85, 7400 + a, None, .44)


IVY = {"inn": (2, ((-43, 21, 2, 29, 5), (-37, 21, 2, 15, -2), (27, 21, 3, 26, -3), (44, 21, 3, 17, 0))), "smithy": (1, ((-41, 18, 2, 24, 3), (-36, 18, 2, 12, 0))), "cottage": (1, ((28, 18, 2, 22, -3), (-29, 18, 2, 14, 2))),
       "small": (3, ((-19, 16, 2, 20, 2), (19, 16, 2, 13, -1))), "chapel": (3, ((21, -30, 2, 26, 0), (21, -20, 2, 15, 0), (11, 30, 2, 34, -1))), "mill": (1, ((-15, 16, 2, 30, 3), (-19, 11, 2, 16, 1)))}


def ivy(s, of): v, stems = IVY[of]; climber(s, v, stems, len(of) * 7)


def reeds(s, at_):
    """cattails in the wet round the pond"""
    at_ = Spot(*at_); r = random.Random(9); fd = land()[0]; pond = fd["pond"]; n = 0; a, b, c, d = ground.REEDS
    for _ in range(4000):
        px, py = r.uniform(a * 16, c * 16), r.uniform(b * 16, d * 16); v = pond[int(py), int(px)]
        if not -4 < v < 3 or fd["dirt"][int(py), int(px)] < 8 or hsh(int(px / 26), int(py / 22)) < .42: continue
        X, Y, Z = at_(px, py); h = r.uniform(8, 17); lean = r.uniform(-1.6, 1.6); s.beam((X, Y, Z - 2), (X + lean, Y, Z + h), .9, TURF, base=1 + r.random() * 1.6, g=7600 + n); n += 1
        if n % 3 == 0: s.cyl((X + lean, Y, Z + h), .95, 2, BARK, base=1.2, g=7600 + n)
        if n > 95: break


ALL = dict(bank=bank, stairs=stairs, garland=garland, oaklight=oaklight, ivy=ivy, reeds=reeds)
