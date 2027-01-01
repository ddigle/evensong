"""구도 "마"에서 벽 한 칸이 무너지는 모습 (네 배로 잔 도트). build.py가 부른다.

crumble: 벽이 있던 자리에서 덩어리들이 떨어져 바닥에 부딪혀 깨지고, 먼지가 바닥에 낮게 깔린다(사람의 무릎 아래. 벽 너머와 적이 가려지면 안 된다).
줄마다 돌빛이 다르다: 첫 던전의 바위, 둘째 던전의 바위, 사람이 쌓은 벽(Debris3D.STONES의 차례). 가운데 색은 그 벽의 색이고, 새로 깨진 윗면만 밝다.
그 아래 두 줄은 바위를 곡괭이로 깬 것: 잇달아 여러 칸을 캐므로 덩어리가 적고 낮고 짧다(Debris3D.picked).
"""
import math
from smash import Sheet, rnd
import fine
import falls
from lands import flake, done

FRAMES = 8
CELL, FOOT = 192, 140          # 칸, 벽이 땅에 닿던 자리(위에서). 게임의 Burst3D.OF와 같다
STONES = [
    ([(150, 116, 84), (112, 81, 58), (84, 58, 42), (60, 41, 33), (41, 29, 26)], (28, 20, 19)),
    ([(130, 128, 144), (90, 89, 107), (63, 62, 80), (45, 44, 59), (32, 31, 42)], (20, 19, 27)),
    ([(146, 135, 126), (102, 93, 91), (74, 66, 69), (54, 48, 52), (37, 33, 37)], (25, 21, 24)),
]
#        how far to the right, how high it was, how far before the wall it comes down, how large, its shape and turn
LUMPS = [(-28, 16, 10, 1.05, 0, 1), (6, 12, 14, 1.25, 1, 0), (34, 18, 8, 0.90, 2, 3), (-12, 40, 6, 1.15, 2, 1), (24, 44, 11, 1.10, 0, 3),
         (-36, 46, 4, 0.72, 1, 2), (6, 66, 9, 1.05, 0, 2), (-22, 72, 12, 0.92, 2, 0), (34, 72, 5, 0.70, 1, 3), (-4, 92, 7, 0.80, 1, 1),
         (20, 96, 3, 0.62, 2, 2), (-26, 100, 3, 0.52, 0, 0), (8, 114, 5, 0.46, 1, 3)]
PICKED = [(-20, 12, 10, 0.85, 0, 1), (8, 10, 14, 0.95, 1, 0), (28, 16, 7, 0.70, 2, 3), (-6, 36, 6, 0.80, 2, 1), (18, 44, 10, 0.66, 0, 2), (-22, 52, 5, 0.50, 1, 3)]
STEP = 5 / 60                  # s to a picture (Debris3D.FALL_TICKS; PICKED_TICKS of those a pickaxe brings down)
STEP_PICKED = 26 / 8 / 60
FALLS = 1750.0                 # dots / s2: quicker than it would, so that it is over soon


def stone(shape, turn, size, tones, line):
    of = dict(zip(fine.STONE, tones))
    im = fine.rock(shape, turn, size)
    return {(x - im.width // 2, y - im.height // 2): of.get(im.getpixel((x, y))[:3], line) for y in range(im.height) for x in range(im.width) if im.getpixel((x, y))[3]}


def crumble(f, tones, line, small=False):
    s, c, now = Sheet(CELL, CELL), CELL / 2, f * (STEP_PICKED if small else STEP)
    wide = 0.68 if small else 1.0    # the dust
    parts = []                 # (how near, its dots, whether it has a line of its own)
    for i, (right, high, near, size, shape, turn) in enumerate(PICKED if small else LUMPS):
        since = now - math.sqrt(2 * high / FALLS) - 0.008 * i
        side = 1 if right > 0 else -1
        if since < 0:
            t = max(now - 0.008 * i, 0.0)
            at = (c + right + side * 26 * t, FOOT + near / 2 - 6 - high + 0.5 * FALLS * t * t)
            parts.append((near, {(round(at[0]) + x, round(at[1]) + y): col for (x, y), col in stone(shape, turn + int(t * 9), size, tones, line).items()}, False))
        else:                  # it breaks: three larger pieces roll out, chips fly up
            b = min(since / 0.42, 1.0)
            for k in range(3):
                a = (k - 1) * 1.1 + 0.7 * (rnd(i * 7 + k) - 0.5) + side * 0.35
                r = (10 + 26 * rnd(i * 5 + k + 3)) * (1 - (1 - b) ** 2)
                up = 4 * (7 + 9 * rnd(i * 3 + k + 9)) * b * (1 - b)
                big = 8.0 * size * (0.55 + 0.45 * rnd(i + k * 11)) * (1.0 if b < 0.6 else 1.0 - 1.6 * (b - 0.6))
                if big > 1.5:
                    parts.append((near + math.cos(a) * r * 0.6, flake(c + right + math.sin(a) * r, FOOT + near / 2 + math.cos(a) * r * 0.35 - up - big * 0.4, big, i * 3 + k, tones), True))
            for k in range(4):
                a = math.tau * rnd(i * 13 + k + 40)
                r = (14 + 34 * rnd(i * 11 + k + 50)) * (1 - (1 - b) ** 1.6)
                up = 4 * (12 + 26 * rnd(i * 17 + k + 60)) * b * (1 - b)
                big = (1.5 + 1.7 * rnd(i + k * 5 + 70)) * (1 - 0.5 * b)
                if b < 0.95:
                    parts.append((near + math.sin(a) * r / 2, flake(c + right + math.cos(a) * r, FOOT + near / 2 + math.sin(a) * r / 3 - up, big, i * 4 + k + 30, tones), False))
    was, falls.TONES = falls.TONES, [tuple(round(0.5 * (a + b)) for a, b in zip(t, d)) for t, d in zip([tones[0], tones[0], tones[1], tones[2], tones[3]], falls.TONES)]
    dust = []
    for i in range((0 if small else 16) if f < 3 else 0):    # between the lumps, while they come down
        dust.append((-2, falls.puff(c + 84 * (rnd(i + 21) - 0.5), FOOT - 10 - (96 - 24 * f) * rnd(i + 22), 9 + 8 * rnd(i + 23), i + 40, (0.34, 0.52, 0.74)[f]), None))
    # and low along the floor, from the wall's foot outward
    if f > 0:
        b = (f - 0.4) / (FRAMES - 1)
        out = 1 - (1 - b) ** 2.2
        thin = (0.0, 0.30, 0.18, 0.16, 0.24, 0.40, 0.58, 0.80)[f]
        for i in range(36):
            a = (i + 0.9 * rnd(i + 5)) / 36 * math.tau
            r = wide * (20 + 62 * out) * (0.45 + 0.55 * rnd(i + 9))
            size = wide * (0, 9, 12, 13, 13, 12, 11, 9)[f] * (0.5 + 0.7 * rnd(i + 15) ** 1.4)
            down = math.sin(a) * r * 0.42 + 6
            dust.append((down * 2 + 4, falls.puff(c + math.cos(a) * r, FOOT + down - size * 0.2 - 5 * rnd(i + 33) * b, size, i, thin), None))
    falls.TONES = was
    for near, on, lined in sorted(parts + dust, key=lambda p: p[0]):
        s.blob(on, line if lined and len(on) > 14 else None)
    return done(s)


def sheets():
    return {"crumble_f01": [[crumble(f, *v) for f in range(FRAMES)] for v in STONES] + [[crumble(f, *v, True) for f in range(FRAMES)] for v in STONES[:2]]}
