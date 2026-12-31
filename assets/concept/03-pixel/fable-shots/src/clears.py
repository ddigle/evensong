"""구도 "마"에서 걷히는 것들 (네 배로 잔 도트). build.py가 부른다.

clear_small, clear, clear_big: 정화된 진물 웅덩이(반경 16, 22, 34 px)가 가장자리부터 빛에 타며 오므라들고, 빛의 고리가 규칙의 원까지 한 번 퍼지고, 티끌과 가는 김이 오른다.
doused: 꺼진 불바닥(반경 20 px). 불꽃이 주저앉아 불씨가 되고, 연기 몇 가닥이 가늘게 오른다. 땅을 30도로 내려다보므로 원은 가로의 반이다.
"""
import math
from PIL import Image
from smash import Sheet, rnd
FRAMES = 8
SIZES = {"clear_small_f01": (176, 118, 16), "clear_f01": (224, 150, 22), "clear_big_f01": (320, 208, 34)}      # 칸, 땅의 한가운데(위에서), 반경(px). 게임의 Burst3D.OF와 같다
DOUSED = (224, 150, 20)
POOL = [(169, 192, 78), (111, 143, 58), (70, 92, 38), (43, 58, 27)]                      # pool_f01의 색
GOLD = [(255, 252, 228), (255, 232, 146), (246, 190, 66), (190, 124, 40)]
STEAM = [(226, 222, 204), (186, 184, 172), (142, 142, 138)]
SMOKE = [(150, 142, 142), (112, 104, 108), (78, 72, 80)]
FIRE = [(255, 246, 206), (255, 214, 96), (255, 156, 30), (232, 92, 20), (150, 44, 16)]
ASH = [(74, 62, 62), (52, 42, 46), (36, 28, 34)]


def shore(a, seed):
    return 1 + 0.07 * math.sin(a * 3 + seed) + 0.05 * math.sin(a * 5 + seed * 2.1) + 0.03 * math.sin(a * 9 + seed * 0.7)


def wisp(s, x, y, high, wide, seed, tones, gone):
    """A thread of steam that rises and curls, thicker in its middle, in crumbs where it ends; `gone`: how much of its foot has left already."""
    n = int(high)
    for k in range(int(n * gone), n):
        u = k / n
        cx = x + math.sin(u * 5.2 + seed) * wide * (0.25 + u) + (u * u) * wide * (rnd(seed) - 0.4)
        w = 1.7 * math.sin(math.pi * min(max((u - gone) / max(1 - gone, 0.01), 0.0), 1.0)) ** 0.7 + 0.3
        for i in range(math.floor(cx - w), math.ceil(cx + w) + 1):
            d = (i + 0.5 - cx) / w
            if abs(d) <= 1 and (u < 0.6 or (i + k) % 2 or rnd(i * 3 + k * 7 + seed) > (u - 0.6) * 2.2):
                s.dot(i, round(y - k), tones[0 if d < -0.1 and u < 0.75 else 1 if d < 0.55 else 2])


def mote(s, x, y, size, tones=GOLD):
    x, y = round(x), round(y)
    s.dot(x, y, tones[0])
    for r in range(1, size + 1):
        for dx, dy in ((r, 0), (-r, 0), (0, r), (0, -r)):
            s.dot(x + dx, y + dy, tones[1 if r == 1 else 2])


def ring(s, foot, r, thick, tones, broken=0.0):
    c = s.w / 2
    for y in range(int(foot - r / 2 - 3), int(foot + r / 2 + 4)):
        for x in range(int(c - r - 3), int(c + r + 4)):
            a, k = math.atan2((y + 0.5 - foot) * 2, x + 0.5 - c), math.hypot(x + 0.5 - c, (y + 0.5 - foot) * 2)
            if r - thick * 2 <= k <= r and 0.5 + 0.5 * math.sin(a * 14 + r) >= broken:
                s.dot(x, y, tones[0 if k > r - thick else 1])


def clear(f, cell, foot, px):
    s, full, u = Sheet(cell, cell), px * 4.0, f / (FRAMES - 1)
    c, seed = cell / 2, 1.3 + px
    left = full * (0.97, 0.84, 0.64, 0.42, 0.20, 0, 0, 0)[f]
    if left:
        on = {}
        for y in range(int(foot - full / 2 - 4), int(foot + full / 2 + 5)):
            for x in range(int(c - full - 4), int(c + full + 5)):
                a, k = math.atan2((y + 0.5 - foot) * 2, x + 0.5 - c), math.hypot(x + 0.5 - c, (y + 0.5 - foot) * 2)
                edge = left * shore(a, seed + f * 0.35)
                if k > edge:
                    continue
                deep = edge - k
                burnt = 5 + 2.5 * math.sin(a * 8 + f)      # its rim is light by now
                if deep < burnt * 0.45:
                    col = GOLD[0]
                elif deep < burnt:
                    col = GOLD[1]
                elif deep < burnt + 3:
                    col = GOLD[2]
                else:
                    inside = deep - burnt - 3 + 2.0 * math.sin(a * 11 + seed)      # as the pool that lay there has it: paler toward its rim
                    col = POOL[0 if inside < 4 else 1 if inside < 9 else 2 if inside < full * 0.34 else 3]
                on[(x, y)] = col
        for i in range(px // 5):                    # what still boils in it
            a, k = i * 2.4 + 1, left * 0.62 * math.sqrt(rnd(i + 71))
            x, y, size = c + math.cos(a) * k, foot + math.sin(a) * k / 2, 2 + (i + f) % 4
            for q in range(24):
                p = (round(x + math.cos(q / 24 * math.tau) * size), round(y + math.sin(q / 24 * math.tau) * size * 0.8))
                if on.get(p) in POOL:
                    on[p] = POOL[0]
        s.blob(on, GOLD[3])
    if 1 <= f <= 5:
        ring(s, foot, full * (0, 0.62, 0.86, 1.0, 1.06, 1.09)[f], (0, 2.0, 1.8, 1.4, 1.0, 0.8)[f], [GOLD[1], GOLD[2]] if f < 4 else [GOLD[2], GOLD[3]], (0, 0, 0, 0.1, 0.4, 0.72)[f])
    count = round(px * 0.3)
    for i in range(count):
        a, k = (i + 0.7 * rnd(i + 3)) / count * math.tau, 0.25 + 0.6 * rnd(i + 13)
        born = 1 + 2.4 * rnd(i + 23)
        age = f - born
        if age > 0:
            wisp(s, c + math.cos(a) * full * k, foot + math.sin(a) * full * k / 2, min(age * 17, 58) * (0.7 + 0.5 * rnd(i + 33)), 6, i * 1.7, STEAM, min(max((age - 1.6) / 4.2, 0), 0.9))
    for i in range(px):
        a, k = i * 2.4, math.sqrt(rnd(i + 41)) * 0.95
        born = 4.5 * (1 - k) * 0.9 + rnd(i + 51)       # let go where the light has come to
        age = f - born
        if 0 <= age < 3.6:
            mote(s, c + math.cos(a) * full * k + 3 * math.sin(age * 2 + i), foot + math.sin(a) * full * k / 2 - age * (9 + 6 * rnd(i + 61)), 2 if age < 1.2 and i % 3 == 0 else 1 if age < 2.4 else 0)
    return done(s)


def tongue(s, x, y, high, wide, seed):
    n = max(int(high), 1)
    for k in range(n):
        u = k / n
        w = wide * (1 - u) ** 0.8 * (1 + 0.15 * math.sin(u * 7 + seed))
        cx = x + math.sin(u * 3 + seed) * 3 * u
        for i in range(math.floor(cx - w), math.ceil(cx + w) + 1):
            d = abs(i + 0.5 - cx) / max(w, 0.3)
            if d <= 1:
                q = d * 0.6 + u * 0.7
                s.dot(i, round(y - k), FIRE[0 if q < 0.25 else 1 if q < 0.5 else 2 if q < 0.8 else 3])


def doused(f):
    cell, foot, px = DOUSED
    s, full, c = Sheet(cell, cell), px * 4.0, cell / 2
    for i in range(150):                            # what is burnt, in crumbs: the game's own stain is under it
        a, k = i * 2.4, math.sqrt(rnd(i + 7)) * 0.96
        if rnd(i + 17) > f / 9.5:
            x, y = round(c + math.cos(a) * full * k), round(foot + math.sin(a) * full * k / 2)
            hot = 1.0 - f / 6.0 - 0.4 * rnd(i + 27)
            for dx in range(1 + i % 3):
                s.dot(x + dx, y, FIRE[2 if hot > 0.55 else 3 if hot > 0.3 else 4] if hot > 0.05 else ASH[(i + dx) % 3])
    order = sorted(range(16), key=lambda i: math.sin((i + 0.7 * rnd(i + 3)) / 16 * math.tau))
    for i in order:
        a, k = (i + 0.7 * rnd(i + 3)) / 16 * math.tau, 0.2 + 0.72 * rnd(i + 13)
        x, y = c + math.cos(a) * full * k, foot + math.sin(a) * full * k / 2
        high = (20, 11, 5, 0, 0, 0, 0, 0)[f] * (0.7 + 0.8 * rnd(i + 23))
        if high > 2:
            tongue(s, x, y, high, (5.0, 4.6, 3.8)[f] * (0.7 + 0.4 * rnd(i + 43)), i)
        age = f - 0.4 - 1.6 * rnd(i + 53)
        if age > 0 and i % 2:
            wisp(s, x, y - 2, min(age * 18, 66) * (0.65 + 0.5 * rnd(i + 33)), 7, i * 1.9, SMOKE, min(max((age - 1.9) / 4.4, 0), 0.9))
    if f == 0:
        ring(s, foot, full * 1.0, 1.5, [STEAM[0], STEAM[1]], 0.35)
    if f == 1:
        ring(s, foot, full * 1.1, 1.0, [STEAM[1], STEAM[2]], 0.6)
    return done(s)


def done(s):
    im = Image.new("RGBA", (s.w, s.h), (0, 0, 0, 0))
    for (x, y), c in s.on.items():
        im.putpixel((x, y), c + (255,))
    return im


def sheets():
    return {k: [[clear(f, *v) for f in range(FRAMES)]] for k, v in SIZES.items()} | {"doused_f01": [[doused(f) for f in range(FRAMES)]]}
