# 새 구도(MapCam.dotted)의 화살과 석궁 화살: 한 px이 네 도트인 화면이라 네 배 잘게 그린다. build.py가 부른다.
# 원본: 이 파일의 숫자와 그리는 규칙뿐이다(생성 0회). 출력: ../fine_f01.png = 칸 96x96 × 32방향 × 네 줄(날아가는 화살, 석궁 화살, 땅에 선 화살, 땅에 선 석궁 화살).
"""The arrow and the crossbow's bolt at four dots to a px, for each of 32 ways; and each as it stands in the ground (Stuck3D)."""
import math
from PIL import Image

DIRS, CELL = 32, 96
INK = (25, 16, 15)
WOOD = [(222, 176, 120), (190, 136, 86), (132, 84, 48)]    # lit, plain, away from the light
IRON = [(240, 240, 250), (183, 185, 190), (104, 108, 118)]
IVORY = [(255, 246, 224), (236, 218, 180), (184, 156, 118)]
RED = [(224, 74, 58), (176, 34, 32), (112, 20, 24)]
DARKWOOD = [(168, 122, 84), (120, 78, 50), (74, 46, 32)]
DARKIRON = [(214, 208, 214), (138, 134, 146), (74, 72, 84)]
# along: dots from the middle toward the point
ARROW = dict(tail=-29, neck=17, point=30, shaft=1.55, barb=4.6, fletch=(-27, -9), vane=5.9, cuts=(5, 10), wood=WOOD, iron=IRON, feather=IVORY)
BOLT = dict(tail=-22, neck=9, point=25, shaft=2.1, barb=5.4, fletch=(-20, -6), vane=6.0, cuts=(4, 8), wood=DARKWOOD, iron=DARKIRON, feather=RED)
BACK = 32    # Stuck3D.BACK in dots: from where one goes in to the cell's middle
SEEN = {id(ARROW): 45, id(BOLT): 31}    # how much of one in the ground is seen
DARK, FAINT = 178, 76    # the dark line round one in the ground, below and above it (Stuck3D says why it has less of it)


def tone(tones, lit):
    return tones[0 if lit > 0.35 else 1 if lit > -0.45 else 2]


def dots(kind, a, at=(0.0, 0.0), upto=99.0):
    """{(x, y): colour} of `kind` pointing `a` (radians, clockwise from the right), its middle at `at` from the cell's; only so far along as `upto`."""
    c, s = math.cos(a), math.sin(a)
    up = 1 if -(s * 0.45 + c * 0.89) > 0 else -1    # which of its sides looks up and left, where the light is
    out = {}
    h = CELL // 2
    for y in range(-h, h):
        for x in range(-h, h):
            px, py = x + 0.5 - at[0], y + 0.5 - at[1]
            u, v = px * c + py * s, -px * s + py * c
            if u > upto or abs(v) > 7:
                continue
            col = None
            if kind["tail"] <= u <= kind["neck"] + 1 and abs(v) <= kind["shaft"]:
                col = tone(kind["wood"], -v / kind["shaft"] * up)
            f0, f1 = kind["fletch"]
            over = abs(v) - kind["shaft"]
            if over > 0 and f0 - over * 0.9 <= u <= f1:    # a vane: low before, high behind, its hind edge swept back; two cuts in it
                if over <= (kind["vane"] - kind["shaft"]) * min(1.0, (f1 - u) / ((f1 - f0) * 0.6)):
                    cut = math.floor(u + over * 0.9 - f0) in kind["cuts"]
                    col = kind["feather"][(1 if v * up > 0 else 0) + (1 if cut else 0)]
            if kind["neck"] <= u <= kind["point"]:
                k = (u - kind["neck"]) / (kind["point"] - kind["neck"])
                w = kind["barb"] * (0.55 + 0.45 * k / 0.12) if k < 0.12 else kind["barb"] * (1.0 - k) + 0.35
                if abs(v) <= w:
                    col = kind["iron"][0 if abs(v) < 0.75 else 2 if v * up > 0 else 1]
            if col:
                out[(x, y)] = col + (255,)
    return out


def flying(kind, k):
    d = dots(kind, math.tau * k / DIRS)
    out = {(x + i, y + j): INK + (255,) for x, y in d for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))}
    out.update(d)
    return out


def standing(kind, k):
    """It points down `k`'s way into the ground: its shaft and feathers stand out of a small hole, and its shade lies to the right."""
    a = math.tau * k / DIRS
    way = (math.cos(a), math.sin(a))
    foot = (way[0] * BACK, way[1] * BACK)
    seen = SEEN[id(kind)]
    d = dots(kind, a, (foot[0] - way[0] * (seen + kind["tail"]), foot[1] - way[1] * (seen + kind["tail"])), seen + kind["tail"])
    out = {}

    def dark(x, y, much):
        if out.get((x, y), (0, 0, 0, 0))[3] < much:
            out[(x, y)] = INK + (much,)

    h = CELL // 2
    for y in range(-h, h):
        for x in range(-h, h):
            i, j = x + 0.5 - foot[0], y + 0.5 - foot[1]
            if 0 <= i <= 26 and abs(j - i * 0.30) <= 1.9 - i * 0.03:
                dark(x, y, FAINT)
            if (i / 5.6) ** 2 + ((j - 0.6) / 3.0) ** 2 <= 1.0:
                dark(x, y, DARK)
    for x, y in d:
        for i, j in ((1, 0), (0, 1), (-1, 0), (0, -1)):
            if (x + i, y + j) not in d:
                dark(x + i, y + j, DARK if i + j > 0 else FAINT)
    out.update(d)
    return out


def rows():
    out = []
    for draw in (flying, standing):
        for kind in (ARROW, BOLT):
            row = []
            for k in range(DIRS):
                im = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
                for (x, y), col in draw(kind, k).items():
                    assert -CELL // 2 <= x < CELL // 2 and -CELL // 2 <= y < CELL // 2, (k, x, y)
                    im.putpixel((CELL // 2 + x, CELL // 2 + y), col)
                row.append(im)
            out.append(row)
    return out
