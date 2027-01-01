"""구도 "마"에서 천장이나 기둥이 무너져 내린 자리의 먼지 (네 배로 잔 도트). build.py가 부른다.

roof, roof_big: 바닥을 치고 규칙의 원(반경 32, 40 px. 32 px = 가로 256, 세로 128도트)까지 굴러 나가는 먼지의 둘레. 가운데는 곧 비어서 뒤에 선 사람이 보인다.
깨지는 돌은 낙석의 것(lands.py의 shatter)을 게임이 떨어진 자리마다 놓는다.
rubble: 바닥에 남는 것. 큰 돌 셋, 중간 돌 둘, 부스러기 둘, 흘러내린 먼지 더미 하나(한 칸에 하나씩). 게임이 자리마다 흩어 놓는다(LooseRoofView.pieces).
"""
import math
from smash import Sheet, rnd
import fine
from lands import flake, done, STONE_LINE
FRAMES = 8
SIZES = {"roof_f01": (320, 208, 128), "roof_big_f01": (384, 248, 160)}        # 칸, 땅의 한가운데(위에서), 원의 반경. 게임의 Burst3D.OF와 같다
LIES = [(170, 156, 136), (142, 128, 110), (114, 101, 88), (88, 77, 69), (64, 56, 53)]
TONES = [tuple(round(v * 0.84) for v in t) for t in LIES]      # 공중의 먼지는 빛을 더 받는다


def grain(x, y):
    """How soon a dot of the dust is gone, 0 .. 1: in crumbs of two or three, not one by one."""
    a = rnd((x // 3) * 57 + (y // 2) * 131 + 7)
    b = rnd((x + y // 2) // 7 * 91 + (y // 5) * 37 + 3)
    return 0.45 * a + 0.55 * b


def puff(x, y, r, seed, thin):
    """A lump of dust, round above and flat below, its light from above and the left; `thin`: how much of it is gone, from its edge in."""
    on = {}
    for j in range(math.floor(-r), math.ceil(r * 0.5) + 1):
        for i in range(math.floor(-r * 1.25), math.ceil(r * 1.25) + 1):
            a = math.atan2(j, i)
            edge = 1.0 + 0.10 * math.sin(a * 3 + seed) + 0.07 * math.sin(a * 7 + seed * 2.1)
            d = math.hypot((i + 0.5) / 1.25, (j + 0.5) * (1.0 if j < 0 else 2.0)) / (r * edge)
            px, py = round(x) + i, round(y) + j
            if d <= 1.0 and grain(px, py) > thin * (0.55 + 0.75 * d):
                q = (i * 0.55 + j * 0.95) / r + 0.20 * (rnd(px // 2 * 13 + py // 2 * 7 + seed) - 0.5) + 0.16 * (rnd(seed * 3) - 0.5)
                on[(px, py)] = TONES[0 if q < -0.66 else 1 if q < -0.34 else 2 if q < 0.06 else 3 if q < 0.42 else 4]
    return on


def roof(f, cell, foot, full):
    s, c, b, more = Sheet(cell, cell), cell / 2, (f + 0.5) / FRAMES, full / 128
    n = round(44 * more)
    out = 1 - (1 - b) ** 2.3
    lumps = []
    for i in range(n):
        a = (i + 0.9 * rnd(i + 5)) / n * math.tau
        r = (full - 9) * (0.24 + 0.76 * out) * (0.74 + 0.26 * rnd(i + 9))
        size = (15, 18, 17, 15, 14, 12, 11, 9)[f] * (0.45 + 0.75 * rnd(i + 15) ** 1.5)
        lumps.append((math.sin(a) * r, math.cos(a) * r, size, i))
    if f < 3:                                                               # its middle, till it has rolled away
        for i in range(round(22 * more)):
            a, r = i * 2.4, (34, 56, 72)[f] * more * math.sqrt(rnd(i + 71))
            lumps.append((math.sin(a) * r, math.cos(a) * r, (20, 15, 11)[f] * (0.45 + 0.75 * rnd(i + 75)), 100 + i))
    thin = (0.24, 0.22, 0.26, 0.38, 0.52, 0.66, 0.80, 0.92)[f]
    for down, side, size, i in sorted(lumps):
        gone = thin if i < 100 else (0.26, 0.46, 0.70)[f]
        s.blob(puff(c + side, foot + down / 2 - size * 0.25 - (4 + 8 * rnd(i + 33)) * b, size, i, gone), None)
    for i in range(18):                                                     # chips that fly out of it
        a = (i + 0.7 * rnd(i + 91)) / 18 * math.tau
        r = 20 + (full - 28) * (0.4 + 0.6 * rnd(i + 92)) * (1 - (1 - b) ** 1.6)
        up = 4 * (16 + 38 * rnd(i + 93)) * b * (1 - b)
        size = (1.8 + 2.6 * rnd(i + 94) ** 2) * (1 - 0.45 * b)
        if not (f == FRAMES - 1 and i % 2):
            on = flake(c + math.cos(a) * r, foot + math.sin(a) * r / 2 - up, size, i + 60)
            s.blob(on, STONE_LINE if len(on) > 14 else None)
    return done(s)


LIE, LIE_FOOT = 96, 66
SHADE = (24, 19, 20)
#        what lies in each: (shape, turn, how large, how far to the right, how far toward the camera)
PIECES = [
    [(0, 1, 1.05, 0, 0), (2, 0, 0.42, -19, 7), (1, 2, 0.32, 17, 9)],
    [(1, 0, 1.0, 2, 0), (0, 2, 0.45, 18, 6)],
    [(2, 3, 0.95, -4, 1), (1, 3, 0.6, 14, 5), (0, 1, 0.3, -18, 9)],
    [(1, 1, 0.62, -7, 0), (2, 2, 0.5, 9, 4)],
    [(0, 3, 0.66, 0, 0), (2, 1, 0.28, 13, 4)],
    [(0, 0, 0.34, -12, 0), (1, 2, 0.26, 6, -3), (2, 1, 0.3, 14, 5), (1, 0, 0.2, -2, 7)],
    [(2, 2, 0.3, 0, 0), (0, 1, 0.22, 11, 3), (1, 3, 0.22, -11, 5)],
]


def lying(i):
    """Stones that lie: each cut off flat where it touches the floor, the dark of it under that and to its right."""
    s = Sheet(LIE, LIE)
    c, foot = LIE // 2, LIE_FOOT - 4
    for shape, k, size, right, near in sorted(PIECES[i], key=lambda p: p[4]):
        im = fine.rock(shape, k, size)
        base = round(9 * size)
        at = {(x - im.width // 2, y - im.height // 2): im.getpixel((x, y))[:3] for y in range(im.height // 2 + base + 1) for x in range(im.width) if im.getpixel((x, y))[3]}
        half = max(x for x, y in at if y > base - 3)
        for y in range(-2, max(3, round(5 * size)) + 1):
            for x in range(-half, half + round(6 * size) + 1):
                if ((x - 3 * size) / (half + 3 * size)) ** 2 + (y / max(5 * size, 2)) ** 2 <= 1:
                    s.dot(c + right + x, foot + near + y, SHADE)
        for (x, y), col in at.items():
            s.dot(c + right + x, foot + near + y - base, col)
    return done(s)


def heap():
    """What has trickled down: a low cone, pale on top, its foot in grains."""
    s, c = Sheet(LIE, LIE), LIE / 2
    for y in range(-18, 13):
        for x in range(-44, 45):
            px, py = round(c) + x, LIE_FOOT + y
            r = math.hypot(x / 38, (y / 11) if y > 0 else y / (17 - abs(x) * 0.22))
            if r + 0.5 * (grain(px, py) - 0.5) < 0.86:
                q = x * 0.012 + y * 0.05 + 0.3 * (rnd(px // 2 * 13 + py * 7) - 0.5)
                s.dot(px, py, LIES[0 if q < -0.42 else 1 if q < -0.08 else 2 if q < 0.28 else 3])
    return done(s)


def sheets():
    return {"rubble_f01": [[lying(i) for i in range(len(PIECES))] + [heap()]]} | {k: [[roof(f, *v) for f in range(FRAMES)]] for k, v in SIZES.items()}
