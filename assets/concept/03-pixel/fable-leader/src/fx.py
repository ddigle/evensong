"""보스 1의 효과 띠. build.py가 부른다. 규칙의 반경(game/core/config.gd BOSS_*)으로 픽셀마다 계산해 그린다: 난수는 씨앗을 고정해 늘 같은 그림이다.
칸은 가로로 한 줄(휘두르기만 방향이 줄). 모든 픽셀은 불투명하거나 투명하다. 기준점(anchor)이 규칙의 자리에 놓인다."""
import math, random
from PIL import Image

HEX = {"H": "#ffe08a", "G": "#ffb347", "F": "#ff7a1a", "S": "#c8321f", "R": "#8f1a1a", "r": "#5c1010",  # fire, hot to cold
       "k": "#19100f", "O": "#3f342c", "N": "#54473b", "P": "#857765", "L": "#9f917d", "M": "#bbae98", "Q": "#d2c8b2"}  # the pillar's stone
RGBA = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in HEX.items()}
FIRE = "rRSFGH"  # by heat

CLEAVE_REACH, CLEAVE_ARC = 36, 150
CIRCLE_R, CIRCLE_SHOW = 18, 24
FALL_R, FALL_SHOW = 32, 30
SWEEP_ROWS = 9  # the cleave's direction in steps of 11.25 degrees, -45..45: the other quarters are exact quarter turns of these


def hot(v):
    """Heat 0..1 -> a colour letter, or None when it is out."""
    return None if v <= 0.06 else FIRE[min(int(v * 6), 5)]


def noise(seed):
    """Smooth value noise over the plane."""
    rnd = random.Random(seed)
    grid = [[rnd.random() for _ in range(64)] for _ in range(64)]

    def at(x, y):
        xi, yi = math.floor(x), math.floor(y)
        fx, fy = x - xi, y - yi
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a, b = grid[yi % 64][xi % 64], grid[yi % 64][(xi + 1) % 64]
        c, d = grid[(yi + 1) % 64][xi % 64], grid[(yi + 1) % 64][(xi + 1) % 64]
        return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy
    return at


class Strip:
    def __init__(self, w, h, frames, rows=1):
        self.w, self.h, self.frames, self.rows = w, h, frames, rows
        self.im = Image.new("RGBA", (w * frames, h * rows))

    def put(self, f, x, y, c, row=0):
        x, y = math.floor(x), math.floor(y)
        if c and 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((f * self.w + x, row * self.h + y), RGBA[c])

    def get(self, f, x, y, row=0):
        return self.im.getpixel((f * self.w + x, row * self.h + y))[3] > 0


def sweep():
    """The cleave's fire: a crescent running clockwise over the fan, its outer edge on the reach, burning inwards and out. 6 frames."""
    c = 40
    s = Strip(2 * c, 2 * c, 6, SWEEP_ROWS)
    n, half = noise(7), CLEAVE_ARC / 2
    for row in range(SWEEP_ROWS):
        base = math.radians(-45 + 11.25 * row)
        for f in range(6):
            head = (0.62, 1.12, 1.6, 2.1, 2.6, 3.1)[f]  # how far the swing has come (1 = the far edge of the fan)
            for y in range(2 * c):
                for x in range(2 * c):
                    dx, dy = x + 0.5 - c, y + 0.5 - c
                    r = math.hypot(dx, dy)
                    if not 7 <= r <= CLEAVE_REACH:
                        continue
                    a = math.degrees((math.atan2(dy, dx) - base + math.pi) % (2 * math.pi) - math.pi)
                    if abs(a) > half:
                        continue
                    u = (a + half) / CLEAVE_ARC
                    age = head - u  # since the brazier passed here
                    if age < 0:
                        continue
                    ends = min(1.0, (half - abs(a)) / 9 + 0.25)
                    wob = n(a / 9 + f * 0.7, r / 5 - f * 0.9) - 0.5
                    thick = (5 + 15 * min(age / 0.5, 1.0) * max(1.0 - max(age - 0.5, 0) / 1.6, 0.0)) * ends + wob * 9
                    depth = (CLEAVE_REACH - r) / max(thick, 0.1)
                    if depth > 1 or thick < 1.5:
                        # what is left inside the crescent: a few embers on the ground
                        if age > 0.4 and n(x / 1.6 + 11, y / 1.6 + 3 * row) > 0.80 + 0.045 * f:
                            s.put(f, x, y, "S" if f < 3 else "R", row)
                        continue
                    heat = (1.25 - age * 0.42) * (1.0 - depth ** 1.7 * 0.75) + wob * 0.5
                    if f >= 3 and n(x / 2.2 + f * 5, y / 2.2 + row) > 1.18 - 0.14 * f:
                        continue
                    s.put(f, x, y, hot(min(heat, 0.99)), row)
    return s, dict(anchor=(c, c), radius=CLEAVE_REACH)


def bolt():
    """A fire bolt's ball: 4 frames (looping), the middle pixel on its place."""
    s = Strip(13, 13, 4)
    n = noise(3)
    for f in range(4):
        for y in range(13):
            for x in range(13):
                dx, dy = x - 6, y - 6
                r, a = math.hypot(dx, dy), math.atan2(dy, dx)
                lick = 4.3 + 1.9 * (n(math.cos(a) * 1.6 + 9 + f * 3.1, math.sin(a) * 1.6 + 9) - 0.35)
                if r <= lick:
                    s.put(f, x, y, "H" if r < 2.3 else ("G" if r < 3.2 else ("F" if r < 4.2 else "S")))
    return s, dict(anchor=(6, 6))


def tail():
    """What trails behind it: puffs big to small (frames 0-3), then the same puffs half out (4-7)."""
    s = Strip(9, 9, 8)
    for f in range(8):
        size, out = (3.6, 2.6, 2.1, 1.1)[f % 4], f >= 4
        for y in range(9):
            for x in range(9):
                r = math.hypot(x - 4, y - 4)
                if r <= size and not (out and (x + y) % 2 and r > size - 1.6):
                    ramp = ("G", "F", "S", "R")[f % 4]
                    cold = {"G": "F", "F": "S", "S": "R", "R": "r"}[ramp]
                    s.put(f, x, y, ramp if r < size - 1.3 else cold)
    return s, dict(anchor=(4, 4))


def impact():
    """A bolt bursting (on a body, a wall, or at the end of its way): 6 frames."""
    c = 16
    s = Strip(2 * c, 2 * c, 6)
    rnd = random.Random(21)
    sparks = [(2 * math.pi * (i + rnd.random() * 0.7) / 11, 5 + rnd.random() * 5, rnd.random()) for i in range(11)]
    n = noise(13)
    for f in range(6):
        big, inner = (5.5, 8.5, 10.5, 11.5, 12, 12.5)[f], (0, 0, 4.5, 8, 10.2, 13)[f]
        for y in range(2 * c):
            for x in range(2 * c):
                dx, dy = x + 0.5 - c, y + 0.5 - c
                r, a = math.hypot(dx, dy), math.atan2(dy, dx)
                w = (n(math.cos(a) * 2.2 + 7, math.sin(a) * 2.2 + 7 + f * 0.6) - 0.5) * 5
                if inner + w * 0.6 <= r <= big + w:
                    t = (r - inner) / max(big - inner, 1)
                    s.put(f, x, y, hot(min(1.1 - f * 0.15 - abs(t - 0.35) * 0.5, 0.99)))
        for a, v, p in sparks:
            d = 4 + v * (f + 0.6) * 0.42
            if f < 4 + (p > 0.5):
                s.put(f, c + math.cos(a) * d, c + math.sin(a) * d - f * p, "HGFSRr"[min(f + (p > 0.6), 5)])
    return s, dict(anchor=(c, c))


def tongue(s, f, bx, by, h, w, lean, heat):
    """A flame standing on (bx, by): `h` high, `w` wide, round at the foot, its tip blown over by `lean`."""
    if h < 2:
        return
    for j in range(int(h) + 1):
        t = j / h
        half = w / 2 * (1 - t) ** 0.75 * min(0.72 + t * 2.2, 1.0)
        mid = bx + lean * t * t
        for x in range(math.floor(mid - half), math.ceil(mid + half) + 1):
            d = abs(x + 0.5 - mid) / max(half, 0.5)
            if d <= 1.0 or (half < 0.6 and x == math.floor(mid)):
                v = heat * (1.22 - 0.62 * d * d - 0.62 * t)
                s.put(f, x, by - j, hot(min(max(v, 0.2), 0.99)))


def erupt():
    """The burning ground going up: 8 frames over its show ticks. A flash to the circle's edge (r 18), then flames standing round the edge and a
    column in the middle over scorched ground, dying down to embers."""
    w, h, ax, ay = 48, 64, 24, 42
    s = Strip(w, h, 8)
    n = noise(31)
    rnd = random.Random(5)
    ring = [(2 * math.pi * (i + 0.5 * rnd.random()) / 11, rnd.random()) for i in range(11)]
    flames = sorted([(math.cos(a) * 14.2, math.sin(a) * 14.2, 6.2 + 1.6 * q, 13 + 6 * q, q) for a, q in ring]
                    + [(-5, 1, 8, 24, 0.1), (5.5, -1, 8, 26, 0.5), (0, 5, 10, 33, 0.3)], key=lambda q: q[1])
    grow = (0.35, 0.85, 1.0, 0.95, 0.78, 0.52, 0.28, 0.1)
    for f in range(8):
        for y in range(h):
            for x in range(w):
                dx, dy = x + 0.5 - ax, y + 0.5 - ay
                r = math.hypot(dx, dy)
                if r > CIRCLE_R:
                    continue
                v = n(x / 3.0, y / 3.0 + f * 0.5)
                if f == 0:
                    c = "H" if r < 13 + 4 * v else "G"
                elif r > CIRCLE_R - 2.2:  # the edge burns to the end: the ground it took is seen while it hurts and after
                    c = "GFFSSRRr"[f] if v > 0.12 * f - 0.25 else None
                else:
                    c = ("G" if v > 0.62 else "F") if f == 1 else ("F" if v > 0.6 + 0.04 * f else ("R" if v > 0.36 + 0.05 * f else ("r" if f < 6 or v > 0.3 else None)))
                s.put(f, x, y, c)
        for i, (x, y, wide, tall, q) in enumerate(flames):
            size = grow[min(max(f - (q > 0.6), 0), 7)] if f else 0.35
            tongue(s, f, ax + x, ay + y, tall * size, wide * (0.55 + 0.45 * size), math.sin(f * 1.9 + i * 2.1) * 3.2, 1.2 - 0.085 * f)
        for i in range(10):  # sparks flying up
            a, q = i * 2.4, (i * 0.37) % 1
            up = 10 + f * 5.2 + q * 12
            if 1 <= f <= 6 and up < 41:
                s.put(f, ax + math.cos(a) * (4 + 9 * q) + math.sin(f + i) * 1.5, ay - up, "HGFSR"[min(f // 2 + (q > 0.6), 4)])
    return s, dict(anchor=(ax, ay), radius=CIRCLE_R)


def embers():
    """The warning's ground: hot cracks opening from the middle of the circle to its edge (8 frames over the telegraph), drawn over the fill."""
    c = 20
    s = Strip(2 * c, 2 * c, 8)
    rnd = random.Random(17)
    cracks = []
    for i in range(6):
        a, path = 2 * math.pi * (i + 0.25) / 6, []
        for r in (2.5, 7.5, 12.5, CIRCLE_R - 1.5):
            path.append((c + math.cos(a) * r, c + math.sin(a) * r))
            a += rnd.choice((-1, 1)) * rnd.uniform(0.12, 0.34)
        for p, q in zip(path, path[1:]):
            k = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
            cracks += [(p[0] + (q[0] - p[0]) * j / k, p[1] + (q[1] - p[1]) * j / k) for j in range(k + 1)]
    for f in range(8):
        reach = 3 + (CIRCLE_R - 3) * (f + 1) / 8
        for x, y in cracks:
            d = reach - math.hypot(x - c, y - c)
            if d >= 0:
                s.put(f, x, y, "H" if d < 1.6 else ("G" if f == 7 else ("F" if d < 6 else "S")))
    return s, dict(anchor=(c, c), radius=CIRCLE_R)


def gather():
    """Sparks drawn in to the fire while it is held for a blow: 8 frames, looping."""
    c = 18
    s = Strip(2 * c, 2 * c, 8)
    for i in range(14):
        a0, start = i * 2 * math.pi / 14, (i * 3 + (i // 7) * 2) % 8
        for f in range(8):
            t = ((f + start) % 8) / 8
            for back, ramp in ((0.13, "rRSF"), (0.0, "SFGH")):
                u = max(t - back, 0)
                r, a = 16.5 * (1 - u) ** 1.2 + 2.5, a0 + u * 1.1
                s.put(f, c + math.cos(a) * r, c + math.sin(a) * r, ramp[min(int(t * 4), 3)])
    return s, dict(anchor=(c, c))


ROCKS = [["..kkkk...", ".kQMLLkk.", "kQMLLPPNk", "kMLLPPNNk", "kLPPNNNOk", ".kPNNNOk.", "..kkkkk.."],
         [".kkkkk...", "kQMMLLkk.", "kMLLLPPNk", "kMLPPPNNk", "kLPPNNNk.", ".kNNNOk..", "..kkkk..."],
         [".kkkk..", "kQMLPk.", "kMLPNNk", "kLPNNOk", ".kkkkk."], ["..kkk..", ".kQMLk.", "kMLPNNk", "kLPNOk.", ".kkkk.."],
         [".kkk.", "kMLPk", "kLPNk", ".kkk."], [".kkk.", "kQLNk", "kLPOk", ".kkk."]]


def rock():
    """The stones that come down: three sizes, each turned twice (frames 0-1 big, 2-3 middle, 4-5 small)."""
    s = Strip(11, 9, 6)
    for f, g in enumerate(ROCKS):
        ox, oy = (11 - len(g[0])) // 2, (9 - len(g)) // 2
        for j, r in enumerate(g):
            for i, ch in enumerate(r):
                s.put(f, ox + i, oy + j, ch if ch != "." else None)
    return s, dict(anchor=(5, 4))


def puff(s, f, x, y, r, tone):
    """A dust cloud: lit from the upper left, `tone` steps darker as it thins (its shaded side open first, so it ends as dust, not as a stone)."""
    ramp = "MLPNOO"
    for j in range(math.floor(y - r), math.ceil(y + r) + 1):
        for i in range(math.floor(x - r), math.ceil(x + r) + 1):
            if math.hypot(i + 0.5 - x, j + 0.5 - y) > r:
                continue
            d = math.hypot(i + 0.5 - x + r * 0.34, j + 0.5 - y + r * 0.42) / r
            k = tone + (0 if d < 0.62 else (1 if d < 1.14 else 2))
            if k < 6 and not (tone >= 2 and d >= (1.0 if tone == 2 else 0.62) and (i + j) % 2):
                s.put(f, i, j, ramp[k])


def debris():
    """The pillar's stones landing: dust rolling out to the fall circle's edge (r 32), stones hopping. 10 frames over DEBRIS_SHOW_TICKS."""
    c = 42
    s = Strip(2 * c, 2 * c, 10)
    rnd = random.Random(41)
    ring = [(2 * math.pi * (i + rnd.uniform(-0.3, 0.3)) / 15, rnd.uniform(0.78, 1.0), rnd.random()) for i in range(15)]
    inner = [(rnd.uniform(0, 2 * math.pi), rnd.uniform(0.1, 0.6), rnd.random()) for _ in range(9)]
    chips = [(2 * math.pi * (i + rnd.random()) / 8, rnd.uniform(0.45, 0.95), i % 3) for i in range(8)]
    for f in range(10):
        t = (f + 1) / 10
        out = 1 - (1 - t) ** 2.2
        clouds = []
        for a, reach, p in ring:
            size = (6.2 + 2.2 * p) * (math.sin(min(t * 1.5 + 0.28, 1) * math.pi * 0.5) if t < 0.5 else max(1.0 - (t - 0.5) * (1.75 + 0.5 * p), 0))
            d = max((FALL_R - 5.5) * reach * (0.35 + 0.65 * out), 0)
            clouds.append((c + math.cos(a) * d, c + math.sin(a) * d - 4 * t * p, size, min(int(t * 3.4), 3)))
        for a, reach, p in inner:
            size = (7.5 + 2 * p) * max(1 - t * 1.6, 0)
            clouds.append((c + math.cos(a) * FALL_R * reach * (0.5 + 0.5 * out), c + math.sin(a) * FALL_R * reach * (0.5 + 0.5 * out), size, min(int(t * 4), 3)))
        for x, y, r, tone in sorted(clouds, key=lambda q: q[1]):
            if r >= 1:
                puff(s, f, x, y, r, tone)
        for a, reach, k in chips:
            d, up = (FALL_R - 3) * reach * min(0.4 + t, 1), abs(math.sin(min(t * 1.5, 1) * math.pi)) * (9 - 2 * k) if t < 0.67 else 0
            g = ROCKS[4 + k % 2] if k else ROCKS[2]
            if f < 9 or k == 0:
                for j, r in enumerate(g):
                    for i, ch in enumerate(r):
                        s.put(f, c + math.cos(a) * d + i - len(r) // 2, c + math.sin(a) * d - up + j - len(g) // 2, ch if ch != "." else None)
        # nothing past the circle the rules hurt in (a cloud's soft edge would claim more ground than the fall does)
        for y in range(2 * c):
            for x in range(2 * c):
                if math.hypot(x + 0.5 - c, y + 0.5 - c) > FALL_R + 1 and y >= c:
                    s.im.putpixel((f * s.w + x, y), (0, 0, 0, 0))
    return s, dict(anchor=(c, c), radius=FALL_R)


ALL = {"sweep": sweep, "bolt": bolt, "tail": tail, "impact": impact, "erupt": erupt, "embers": embers, "gather": gather, "rock": rock, "debris": debris}


def strips():
    return {name: make() for name, make in ALL.items()}
