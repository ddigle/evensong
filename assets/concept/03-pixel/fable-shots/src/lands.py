"""구도 "마"에서 스킬이 땅을 치는 모습 (네 배로 잔 도트). build.py가 부른다.

heave: 땅 울리기의 흙마루 한 토막(네 모양). 게임이 원을 따라 둘러 놓고 규칙의 원까지 밀고 나간다. 치는 사람이 선 한가운데는 비어 있다.
kick: 화살비의 한 발이 꽂힌 자리. shatter: 낙석의 돌 하나가 깨진 자리. 게임이 떨어진 자리마다 하나씩 놓는다(CombatView.fall_spots).
cross, glint: 수호 서약. 발밑의 빛 십자와, 원의 가장자리에 둘러 놓는 빛의 티끌. holy: 성광이 터지는 모습(반경 24 px).
땅을 30도로 내려다보므로 원은 가로의 반이다. 어두운 외곽선은 흙과 돌덩이에만 1도트.
"""
import math
from PIL import Image
from smash import Sheet, rnd
from roots import EARTH, EARTH_LINE, DUST, clod, sheaf
FRAMES = 8
STONE = [(150, 147, 146), (116, 115, 120), (84, 82, 88), (58, 55, 60)]       # fine.py의 떨어지는 돌
STONE_LINE = (30, 27, 30)
SPARK = [(255, 246, 206), (255, 206, 96), (232, 128, 34)]
LUMP = (64, 44)               # 칸과 땅의 한가운데(위에서). 게임의 Burst3D.OF와 같다
SMALL = (96, 66)
CROSS = (128, 88)
GLINT = (48, 38)
HOLY = (240, 154)
LIGHT = [(255, 254, 244), (255, 238, 172), (250, 202, 92), (206, 142, 48)]


def grains(s, x, y, n, wide, high, seed, big=0.3):
    for g in range(n):
        q, w = rnd(seed * 31 + g * 7 + 3), rnd(seed * 17 + g * 5 + 2) - 0.5
        px, py = round(x + w * wide), round(y - q * q * high)
        s.dot(px, py, DUST[0 if q > 0.35 else 1])
        if rnd(seed + g * 11) < big:
            s.dot(px + 1, py, DUST[0])
            s.dot(px, py + 1, DUST[1])
            s.dot(px + 1, py + 1, DUST[1])


def flake(x, y, r, seed, t=STONE):
    """A sharp chip of stone: a few straight sides, one of them lit."""
    turn, on = rnd(seed) * math.tau, {}
    n = 3 + seed % 2
    corners = [(math.cos(turn + math.tau * k / n + rnd(seed + k) * 0.7) * r * (0.75 + 0.5 * rnd(seed + k * 3)), math.sin(turn + math.tau * k / n + rnd(seed + k) * 0.7) * r * 0.85) for k in range(n)]
    for j in range(-math.ceil(r) - 1, math.ceil(r) + 2):
        for i in range(-math.ceil(r) - 1, math.ceil(r) + 2):
            inside = all((corners[(k + 1) % n][0] - corners[k][0]) * (j + 0.5 - corners[k][1]) - (corners[(k + 1) % n][1] - corners[k][1]) * (i + 0.5 - corners[k][0]) >= 0 for k in range(n))
            if inside or (i, j) == (0, 0):
                q = (i * 0.6 + j * 0.8) / r
                on[(round(x) + i, round(y) + j)] = t[0 if q < -0.25 else 1 if q < 0.12 else 2 if q < 0.5 else 3]
    return on


def ridge(x, y, dx, high, wide, seed):
    """A heap thrown up at (x, y): broad, its top broken and never in its middle."""
    on = {}
    top = 0.5 + 0.7 * (rnd(seed + 60) - 0.5)
    for i in range(math.floor(-wide), math.ceil(wide) + 1):
        u = (i + wide) / (2 * wide)
        h = high * (u / top if u < top else (1 - u) / (1 - top)) ** 0.7 if 0 <= u <= 1 else 0
        h *= 0.78 + 0.4 * rnd(seed * 7 + i // 2)
        for k in range(round(h) + 1):
            q = k / max(high, 1)
            px = round(x + i + dx * q)
            steep = u < top
            on[(px, round(y - k))] = EARTH[(0 if k > h - 2 else 1) if steep else (1 if k > h - 2 else 2 if k > h * 0.3 else 3)]
    return on


def lay(s, parts, line):
    for _, on in sorted(parts, key=lambda p: p[0]):
        s.blob(on, line if len(on) > 14 else None)      # a crumb with a line round it was a bead


def heave(kind, f):
    """One heap of the ridge that runs out with the blow (the game sets them round the circle and moves them): up, over, and down in crumbs."""
    cell, foot = LUMP
    s, c, b = Sheet(cell, cell), cell / 2, (f + 0.5) / FRAMES
    seed = kind * 40 + 3
    if 1 <= f < 7:
        grains(s, c, foot + 1, (0, 5, 9, 10, 8, 5, 3)[f], 22 + 4 * f, 6 + 3 * f, seed + f)
    parts = []
    tall = (12, 21, 20, 12, 6, 0, 0, 0)[f]
    if tall:
        for i in range(3):
            k = 0.45 + 0.75 * rnd(seed + i * 9 + 1)
            parts.append((i, ridge(c + (i - 1) * 7 + 4 * (rnd(seed + i) - 0.5), foot + (0, 2, 1)[i], 7 * (rnd(seed + i + 5) - 0.5), tall * k, 5.0 + 4.5 * rnd(seed + i + 7), seed + i)))
    for i in range(5):
        a = rnd(seed + i + 11) * math.tau
        r = 5 + 19 * rnd(seed + i + 12) * (1 - (1 - b) ** 1.7)
        up = 4 * (10 + 20 * rnd(seed + i + 13)) * b * (1 - b)
        size = (1.8 + 3.0 * rnd(seed + i + 14) ** 2) * (1.0 if b < 0.7 else 1.0 - 2.2 * (b - 0.7))
        if size > 0.8:
            parts.append((4 + i, clod(c + math.cos(a) * r, foot + math.sin(a) * r / 2 - up, size, seed + i)))
    lay(s, parts, EARTH_LINE)
    return done(s)


def kick(f):
    """Where an arrow of the rain goes in: a small fan of earth, a spark at first."""
    cell, foot = SMALL
    s, c, b = Sheet(cell, cell), cell / 2, (f + 0.5) / FRAMES
    if f < 6:
        grains(s, c, foot, (10, 16, 14, 10, 6, 3)[f], 14 + 5 * f, 8 + 4 * f, 5 + f)
    parts = []
    if f < 3:
        for i in range(5):
            a = (i + 0.5) / 5 * math.pi + math.pi * 0.0
            tall = (12, 17, 9)[f] * (0.6 + 0.6 * rnd(i + 7))
            parts.append((0, sheaf(c + math.cos(a) * (4 + 3 * f), foot + 1.5 * math.sin(a), math.cos(a) * tall * 0.8, tall, (3.0, 3.2, 2.4)[f], i)))
    for i in range(8):
        a = (i + 0.7 * rnd(i + 21)) / 8 * math.tau
        r = 4 + 26 * (0.4 + 0.6 * rnd(i + 22)) * (1 - (1 - b) ** 1.7)
        up = 4 * (9 + 14 * rnd(i + 23)) * b * (1 - b)
        size = (1.6 + 2.0 * rnd(i + 24) ** 1.5) * (1 - 0.6 * b)
        if size > 0.9:
            parts.append((math.sin(a), clod(c + math.cos(a) * r, foot + math.sin(a) * r / 2 - up, size, i)))
    lay(s, parts, EARTH_LINE)
    if f < 2:
        for k in range((7, 4)[f]):
            for dx, dy in ((k, 0), (-k, 0), (0, -k)):
                s.dot(round(c + dx), round(foot - 5 + dy), SPARK[0 if k < 2 else 1 if k < 4 else 2])
    return done(s)


def shatter(f):
    """Where a rock comes down: it goes to pieces, the large ones low, chips over them, and grit."""
    cell, foot = SMALL
    s, c, b = Sheet(cell, cell), cell / 2, (f + 0.5) / FRAMES
    if f < 7:
        grains(s, c, foot + 2, (12, 22, 22, 16, 10, 6, 3)[f], 24 + 6 * f, 10 + 4 * f, 11 + f)
    parts = []
    for i in range(6):                              # its large pieces roll apart and lie
        a = (i + 0.6 * rnd(i + 31)) / 6 * math.tau
        r = 5 + 21 * (0.5 + 0.5 * rnd(i + 32)) * (1 - (1 - b) ** 2.0)
        up = 4 * (5 + 6 * rnd(i + 33)) * b * (1 - b)
        size = (7.4 - 3.0 * rnd(i + 34)) * (1.0 if b < 0.6 else 1.0 - 1.7 * (b - 0.6))
        if size > 1.6:
            parts.append((math.sin(a) + 0.2, flake(c + math.cos(a) * r, foot + math.sin(a) * r / 2 - up - size * 0.4, size, i + 3)))
    for i in range(11):
        a = (i + 0.7 * rnd(i + 51)) / 11 * math.tau
        r = 6 + 32 * (0.35 + 0.65 * rnd(i + 52)) * (1 - (1 - b) ** 1.6)
        up = 4 * (12 + 22 * rnd(i + 53)) * b * (1 - b)
        size = (2.0 + 1.9 * rnd(i + 54)) * (1 - 0.5 * b)
        if not (f == FRAMES - 1 and i % 2):
            parts.append((math.sin(a), flake(c + math.cos(a) * r, foot + math.sin(a) * r / 2 - up, size, i + 20)))
    lay(s, parts, STONE_LINE)
    return done(s)


def ray(s, x, y, a, near, far, wide, squash=1.0):
    """A ray that is widest near its root and thins to a dot."""
    for k in range(round(near), round(far)):
        u = (k - near) / max(far - near, 1)
        w = wide * (1 - u) ** 1.4
        px, py = x + math.cos(a) * k, y + math.sin(a) * k * squash
        nx, ny = -math.sin(a), math.cos(a) * squash
        for q in range(-math.ceil(w), math.ceil(w) + 1):
            if abs(q) <= w:
                p = (round(px + nx * q), round(py + ny * q))
                t = LIGHT[0 if abs(q) < w * 0.5 and u < 0.5 else 1 if u < 0.7 else 2]
                if s.on.get(p) is None or LIGHT.index(t) < (LIGHT.index(s.on[p]) if s.on[p] in LIGHT else 9):
                    s.dot(p[0], p[1], t)


def star(s, x, y, size, tones=LIGHT):
    x, y = round(x), round(y)
    for k in range(size + 1):
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
            s.dot(x + dx, y + dy, tones[0 if k <= size * 0.4 else 1 if k < size else 2])


def cross(f):
    """It stands over his feet, thin and tall, and goes out from its ends in."""
    cell, foot = CROSS
    s, c = Sheet(cell, cell), cell / 2
    size = (0.7, 1.0, 1.0, 0.94, 0.82, 0.62, 0.38, 0.16)[f]
    thick = (3.0, 2.6, 2.2, 1.8, 1.5, 1.2, 0.8, 0.5)[f]
    for a, far in ((-math.pi / 2, 50), (math.pi / 2, 30), (0, 31), (math.pi, 31)):
        ray(s, c, foot - 22, a, 0, far * size, thick)
    if f < 5:
        for a in range(4):
            ray(s, c, foot - 22, math.pi / 4 + a * math.pi / 2, 3, 15 * size, 0.6)
    return done(s)


def glint(kind, f):
    """A mote on the circle's rim: it lights, rises and is gone, not all at one time."""
    cell, foot = GLINT
    s, c = Sheet(cell, cell), cell / 2
    age = f - (0, 1.2, 0.5, 1.8)[kind]
    if 0 <= age < 5.2:
        size = max(0, round((5, 6, 4, 5)[kind] * math.sin(math.pi * min((age + 0.8) / 5.6, 1))))
        star(s, c, foot - 3 - age * (3.2, 4.4, 2.6, 3.8)[kind], size)
        if age > 1.5:
            star(s, c + (5, -6, 4, -4)[kind], foot - age * 2, 0 if age > 3 else 1)
    return done(s)


def holy(f):
    """The light breaks on the ground: a star for a moment, its rays run out to the circle, motes go up."""
    cell, foot = HOLY
    s, c, full = Sheet(cell, cell), cell / 2, 96
    if f < 5:
        for i in range(14):
            a = (i + 0.35 * rnd(i + 3)) / 14 * math.tau
            far = full * (0.42, 0.80, 0.98, 1.0, 1.0)[f] * (0.72 + 0.28 * rnd(i + 13))
            near = full * (0.0, 0.10, 0.42, 0.68, 0.86)[f] * (0.72 + 0.28 * rnd(i + 13))
            ray(s, c, foot, a, near, far, (3.2, 3.0, 2.2, 1.4, 0.7)[f], 0.5)
    if f < 4:
        up = foot - 14
        for a, far in ((-math.pi / 2, 58), (math.pi / 2, 20), (0, 42), (math.pi, 42)):
            ray(s, c, up, a, 0, far * (1.0, 0.82, 0.5, 0.22)[f], (5.5, 4.0, 2.2, 1.0)[f])
        r = (11, 8, 4, 0)[f]
        for j in range(-r, r + 1):
            for i in range(-r, r + 1):
                if i * i + j * j <= r * r:
                    s.dot(round(c) + i, round(up) + j, LIGHT[0 if i * i + j * j <= r * r * 0.5 else 1])
    for i in range(22):
        a, k, born = i * 2.4, 0.25 + 0.7 * math.sqrt(rnd(i + 31)), 0.8 + 2.4 * rnd(i + 41)
        age = f - born
        if 0 <= age < 5:
            star(s, c + math.cos(a) * full * k, foot + math.sin(a) * full * k / 2 - age * (6 + 6 * rnd(i + 51)), max(0, round((2 + 2 * rnd(i + 61)) * (1 - age / 4))))
    return done(s)


def done(s):
    im = Image.new("RGBA", (s.w, s.h), (0, 0, 0, 0))
    for (x, y), c in s.on.items():
        im.putpixel((x, y), c + (255,))
    return im


def sheets():
    one = {"kick": kick, "shatter": shatter, "cross": cross, "holy": holy}
    return {f"{k}_f01": [[d(f) for f in range(FRAMES)]] for k, d in one.items()} | {f"{k}_f01": [[d(v, f) for f in range(FRAMES)] for v in range(4)] for k, d in (("heave", heave), ("glint", glint))}
