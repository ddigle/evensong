"""구도 "마"에서 천장이나 기둥이 무너져 내린 자리의 먼지 (네 배로 잔 도트). build.py가 부른다.

roof, roof_big: 바닥을 치고 규칙의 원(반경 32, 40 px. 32 px = 가로 256, 세로 128도트)까지 굴러 나가는 먼지의 둘레. 가운데는 곧 비어서 뒤에 선 사람이 보인다.
깨지는 돌은 낙석의 것(lands.py의 shatter)을 게임이 떨어진 자리마다 놓는다.
"""
import math
from smash import Sheet, rnd
from lands import flake, done, STONE_LINE
FRAMES = 8
SIZES = {"roof_f01": (320, 208, 128), "roof_big_f01": (384, 248, 160)}        # 칸, 땅의 한가운데(위에서), 원의 반경. 게임의 Burst3D.OF와 같다
TONES = [(170, 156, 136), (142, 128, 110), (114, 101, 88), (88, 77, 69), (64, 56, 53)]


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
        r = (full - 9) * (0.16 + 0.84 * out) * (0.74 + 0.26 * rnd(i + 9))
        size = (15, 18, 17, 15, 14, 12, 11, 9)[f] * (0.45 + 0.75 * rnd(i + 15) ** 1.5)
        lumps.append((math.sin(a) * r, math.cos(a) * r, size, i))
    if f < 3:                                                               # its middle, till it has rolled away
        for i in range(round(22 * more)):
            a, r = i * 2.4, (22, 50, 70)[f] * more * math.sqrt(rnd(i + 71))
            lumps.append((math.sin(a) * r, math.cos(a) * r, (20, 15, 11)[f] * (0.45 + 0.75 * rnd(i + 75)), 100 + i))
    thin = (0.10, 0.16, 0.26, 0.38, 0.52, 0.66, 0.80, 0.92)[f]
    for down, side, size, i in sorted(lumps):
        gone = thin if i < 100 else (0.10, 0.42, 0.70)[f]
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


def sheets():
    return {k: [[roof(f, *v) for f in range(FRAMES)]] for k, v in SIZES.items()}
