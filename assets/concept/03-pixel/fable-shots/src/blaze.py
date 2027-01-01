# 새 구도(MapCam.dotted)의 지도자의 불. build.py가 부른다. 원본: 이 파일의 규칙과 lights.py의 불꽃(tongue)뿐이다(생성 0회). 색은 이단의 불(lights.HERESY)에 밝은 속을 더한 것. 출력:
#   fine_f01.png의 일곱째 줄 앞 여덟 칸: 날아가는 불덩이 (fine.py, view3d/stuck3d.gd)
#   ../flare_f01.png   칸 144x144 × 8 × 2줄: 부딪혀 터지는 불, 끝까지 날아가 사그라지는 불 (view3d/burst3d.gd, 아래 둘도)
#   ../blaze_f01.png   칸 160x160 × 8 × 3줄: 불바닥이 터질 때 그 위에 하나씩 서는 불꽃, 높은 것과 중간 것과 사람 허리까지의 것
#   ../gather_f01.png  칸 160x160 × 8: 화로로 모이는 불티
"""The leader's fire at four dots to a px: what he shoots, where it bursts, the flames of a circle that goes up, and the sparks he gathers."""
import math
from lights import blank, chance, tongue

BLAZE = [(255, 220, 138), (255, 160, 62), (244, 112, 28), (206, 58, 26), (122, 26, 22)]
FRAMES = 8


def put(im, on):
    for (x, y), c in on.items():
        if 0 <= x < im.width and 0 <= y < im.height:
            im.putpixel((x, y), c + (255,))
    return im


def ball(k):
    """{(x, y): colour} round (0, 0): a ball of fire that turns as it flies: a pale heart, licks that go round it."""
    on, t = {}, k / FRAMES * math.tau
    for y in range(-20, 20):
        for x in range(-20, 20):
            px, py = x + .5, y + .5
            r, a = math.hypot(px, py), math.atan2(py, px)
            edge = 14.4 + 2.0 * math.sin(a * 3 - t) + 1.3 * math.sin(a * 5 - t * 2 + 1.1) + 0.9 * math.sin(a * 8 + t + 2)
            if r > edge:
                continue
            swirl = math.sin(a * 2 + r * 0.42 - t * 2)
            q = r / edge + 0.13 * swirl + 0.05 * (px + py) / 12
            on[(x, y)] = BLAZE[0 if q < 0.46 else 1 if q < 0.68 else 2 if q < 0.86 else 3 if q < 0.99 else 4]
    return on


def flare(k, cell=144):
    """It bursts on what it struck, as high as it flew: a star of fire, then licks that come loose and go out, embers that fall. Radius 48 dots."""
    im, c, f = blank(cell, cell), cell // 2, k / (FRAMES - 1)
    out = 50 * (1 - (1 - min(1.0, (k + 1) / 5)) ** 2.0)
    bare = 0 if k < 2 else 52 * (1 - (1 - (k - 1) / 7) ** 1.7)
    on = {}
    for y in range(-c, c):
        for x in range(-c, c):
            px, py = x + .5, y + .5
            r, a = math.hypot(px, py * 1.12), math.atan2(py, px)
            lick = 0.72 + 0.20 * math.sin(a * 7 + 1.3) + 0.13 * math.sin(a * 12 + 4 + f * 2) + 0.08 * math.sin(a * 19 + 2)
            edge = out * lick
            gone = bare * (0.80 + 0.22 * math.sin(a * 5 + 2.6) + 0.14 * math.sin(a * 9 + 0.6))
            if r > edge or r < gone:
                continue
            w = max(edge - gone, 1.0)
            q = (r - gone) / w if k >= 2 else r / edge
            q = abs(q - 0.42) * 1.5 + f * 0.5 if k >= 2 else q * 0.85
            if k > 3 and chance(round(a * 9) + 11) < (k - 3) * 0.17:
                continue
            on[(x + c, y + c)] = BLAZE[0 if q < 0.34 else 1 if q < 0.54 else 2 if q < 0.76 else 3 if q < 0.98 else 4]
    for j in range(13):
        a, s = j * 2.399963 + 0.4, 0.55 + 0.45 * chance(j + 3)
        go = (k + 0.6) / FRAMES
        x, y = math.cos(a) * 60 * s * (1 - (1 - go) ** 2), math.sin(a) * 52 * s * (1 - (1 - go) ** 2) + 26 * go * go
        size = 2.7 * (1 - go) * s + 0.5
        for yy in range(int(y - 4), int(y + 5)):
            for xx in range(int(x - 4), int(x + 5)):
                if abs(xx - x) + abs(yy - y) <= size:
                    on.setdefault((xx + c, yy + c), BLAZE[1 if go < 0.35 else 2 if go < 0.7 else 3])
    return put(im, on)


TONGUE, TONGUE_FOOT = 160, 144    # Burst3D.OF: 64 dots under the cell's middle
HIGH = (0.38, 0.80, 1.0, 0.93, 0.74, 0.53, 0.33, 0.17)
TALL = (2.8, 1.9, 1.02)    # the last to the waist of whoever stands behind it (86 dots high), and no higher


def blaze(row, k):
    """One flame of a circle that goes up (the game stands them all over it, Burst3D.BLAZE): it shoots up, and dies down. What comes off it goes on up."""
    im, c = blank(TONGUE, TONGUE), TONGUE // 2
    put(im, tongue(TONGUE_FOOT, c - 0.5, (k + row * 3) % FRAMES, TALL[row] * HIGH[k], BLAZE))
    for j in range(5 if row < 2 else 2):
        go = (k + 0.5) / FRAMES * 1.2 + chance(j + row * 5) * 0.3 - 0.15
        if 0 < go < 1:
            x = c + (chance(j + 9 + row) - 0.5) * 34 + 6 * math.sin(go * 7 + j)
            y = TONGUE_FOOT - 16 * TALL[row] - go * 92 * (0.6 + 0.4 * chance(j + 4)) * (1 if row < 2 else 0.3)
            size = 2.6 * (1 - go) + 0.4
            put(im, {(xx, yy): BLAZE[1 if go < 0.5 else 2] for yy in range(int(y - 3), int(y + 4)) for xx in range(int(x - 3), int(x + 4)) if abs(xx - x) + abs(yy - y) <= size})
    return im


def spent(k, cell=144):
    """One that came to the end of its range: the ball falls in on itself, a curl of smoke and a few embers."""
    im, c, f = blank(cell, cell), cell // 2, (k + 0.5) / FRAMES
    on = {}
    for j in range(7):
        a, far = j * 2.399963, 11 * (1 - (1 - f) ** 2) + 2
        x, y = math.cos(a) * far * (0.5 + chance(j)), math.sin(a) * far * (0.5 + chance(j + 3)) - 16 * f * f
        size = (7.5 if j < 3 else 5.0) * (1 - f) ** 0.8
        for yy in range(-9, 10):
            for xx in range(-9, 10):
                r = math.hypot(xx, yy)
                if r <= size:
                    q = r / max(size, 1) * 0.5 + f * 0.9
                    p = (int(x + xx) + c, int(y + yy) + c)
                    tone = 0 if q < 0.3 else 1 if q < 0.55 else 2 if q < 0.8 else 3 if q < 1.05 else 4
                    if p not in on or BLAZE.index(on[p]) > tone:
                        on[p] = BLAZE[tone]
    return put(im, on)


def gather(k, cell=160):
    """Sparks that come in to his fire from all round, each with a short tail; loops."""
    im, c = blank(cell, cell), cell // 2
    for j in range(26):
        go = (k / FRAMES + chance(j * 1.7)) % 1.0
        a = j * 2.399963 + go * 0.9
        far = 74 * (1 - go) ** 1.4 * (0.6 + 0.4 * chance(j + 20)) + 5
        for s in range(5):
            d = far + s * (1.4 + 2.2 * (1 - go))
            x, y = math.cos(a - s * 0.02) * d, math.sin(a - s * 0.02) * d * 0.8
            tone = (0 if s == 0 else 1 if s < 2 else 2 if s < 4 else 3) + (1 if go < 0.3 else 0)
            if go < 0.15 and s > 1:
                continue
            on = {(int(x) + c, int(y) + c): BLAZE[min(tone, 4)]}
            if s == 0:
                on |= {(int(x) + c + 1, int(y) + c): BLAZE[min(tone + 1, 4)], (int(x) + c, int(y) + c + 1): BLAZE[min(tone + 1, 4)]} | ({(int(x) + c - 1, int(y) + c): BLAZE[min(tone + 1, 4)], (int(x) + c, int(y) + c - 1): BLAZE[min(tone + 1, 4)]} if go > 0.45 else {})
            put(im, on)
    return im


def sheets():
    return {
        "flare_f01": [[flare(k) for k in range(FRAMES)], [spent(k) for k in range(FRAMES)]],
        "blaze_f01": [[blaze(row, k) for k in range(FRAMES)] for row in range(len(TALL))],
        "gather_f01": [[gather(k) for k in range(FRAMES)]],
    }
