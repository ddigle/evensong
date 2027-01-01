# 새 구도(MapCam.dotted)의 날아가는 것들: 한 px이 네 도트인 화면이라 네 배 잘게 그린다. build.py가 부른다.
# 원본: 이 파일의 숫자와 그리는 규칙뿐이다(생성 0회). 출력: ../fine_f01.png = 칸 96x96 × 32칸 × 일곱 줄. 앞의 네 줄은 32방향(날아가는 화살, 석궁 화살, 땅에 선 화살, 땅에 선 석궁 화살),
# 다섯째 줄은 던진 병(회복, 기운, 독이 여덟 번씩 돌고, 화염병이 여덟 번 일렁인다), 여섯째 줄은 성광 탄 여덟 장과 떨어지는 돌(세 모양이 네 번씩 돈다)과 뿌리가 뱉은 진물 여덟 장(roots.py), 성자의 덩어리 넉 장. 일곱째 줄은 지도자의 불덩이 여덟 장(blaze.py).
# 뒤에 끌리는 것(꿰뚫는 화살, 성광, 화살비, 돌, 진물)은 그림이 없다: 게임의 셰이더(view3d/fine_tail.gdshaderinc)가 날아온 거리로 그린다.
"""The arrow and the crossbow's bolt at four dots to a px, for each of 32 ways; and each as it stands in the ground (Stuck3D). The thrown bottles, the holy light
and the rocks. What each leaves behind it in the air is the game's shader's."""
import math
import random
from PIL import Image
import blaze
import roots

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


# ---- the thrown bottles: build.py's, turning an eighth a frame, their liquid with them
TURNS = 8
LIGHT = (-0.64, -0.77)    # where it comes from in the picture
GLASS = [(226, 228, 238), (142, 146, 158), (98, 100, 114), (62, 62, 78)]    # darker than they are to look: the game's light nearly doubles them
CORK = [(251, 225, 121), (236, 176, 60), (170, 104, 40)]
LIQUIDS = [    # healing, buff, poison: pale, lit, plain, dark, deep; and its specks
    [(214, 72, 66), (184, 20, 30), (150, 6, 18), (106, 6, 18), (72, 6, 16), None],
    [(230, 156, 52), (212, 112, 12), (178, 70, 10), (132, 46, 10), (88, 30, 10), None],
    [(176, 192, 66), (124, 146, 26), (92, 114, 20), (62, 82, 20), (38, 52, 18), (112, 48, 14)],    # as green as what the roots spit (fine_tail.gdshaderinc, SLIME)
]
BELLY, WALL, LEVEL = 7.3, 1.3, 2.0    # its radius, its glass, how far up it is full (dots)
MIDDLE = 3.2    # how far from the belly's middle it turns about


def on(cell, dots, colour=INK):
    """`dots` with a dark line round them, in a cell of their own."""
    out = {(x + i, y + j): colour for x, y in dots for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))}
    out.update(dots)
    im = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    for (x, y), c in out.items():
        im.putpixel((CELL // 2 + x, CELL // 2 + y), tuple(c[:3]) + (255,))
    return im


def flask(of, k):
    """22 dots from its foot to its cork, a dark line round it and all."""
    a = math.tau * k / TURNS - math.pi / 2
    c, s = math.cos(a), math.sin(a)
    out = {}
    for y in range(-17, 17):
        for x in range(-17, 17):
            px, py = x + 0.5 + MIDDLE * c, y + 0.5 + MIDDLE * s    # from the belly's middle
            u, v = px * c + py * s, -px * s + py * c
            r = math.hypot(px, py)
            lit = (px * LIGHT[0] + py * LIGHT[1]) / BELLY
            aside = v * (-s * LIGHT[0] + c * LIGHT[1])    # of the neck: the half to the light is over 0
            col = None
            if 10.2 < u <= 13.4 and abs(v) <= 2.0:
                col = CORK[0 if aside > 0.7 else 1 if aside > -0.7 else 2]
            elif 8.9 < u <= 10.2 and abs(v) <= 3.0:    # the lip
                col = GLASS[0 if aside > 0.5 else 1 if aside > -1.4 else 2]
            elif 5.6 < u <= 8.9 and abs(v) <= 2.0:
                col = GLASS[0 if aside > 0.6 else 1 if aside > -0.8 else 2]
            if r <= BELLY:
                if r > BELLY - WALL:
                    col = GLASS[1 if lit > 0.45 else 2 if lit > -0.45 else 3]
                elif u > LEVEL + 1.0:
                    col = GLASS[1 if lit > 0.2 else 2]
                elif u > LEVEL:
                    col = of[0]    # the liquid's own face
                else:
                    col = of[1 if lit > 0.16 else 2 if lit > -0.30 else 3 if lit > -0.62 else 4]
                    if of[5] and any(math.hypot(u - p, v - q) <= w for p, q, w in ((-3.4, 1.8, 1.2), (-0.6, -2.8, 1.0), (-0.9, 3.3, 0.8))):
                        col = of[5]
                    elif math.hypot(px - 2.2, py - 3.6) <= 1.0:    # what light has gone through it
                        col = of[0]
                if math.hypot(px + 3.0, py + 3.5) <= 1.35 or math.hypot(px + 4.5, py + 1.1) <= 0.75:
                    col = (255, 255, 255)
            if col:
                out[(x, y)] = col
    alone = [q for q in out if sum((q[0] + i, q[1] + j) in out for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))) < 2]    # a dot that sticks out of the round
    for q in alone:
        del out[q]
    return on(CELL, out)


CLAY = [(112, 70, 46), (86, 48, 33), (62, 32, 24), (45, 22, 18), (31, 16, 15)]    # the game's light nearly doubles them by night
RAG = [(156, 138, 106), (118, 100, 72), (80, 64, 46)]
FLAME = [(255, 246, 206), (255, 214, 96), (255, 156, 30), (232, 92, 20), (150, 44, 16)]
POT = 9.4    # its belly (dots): under a head's breadth
NECK, TOP = 11.6, 25.0    # how far over the belly's middle the rag is bound, and its flame ends

ENDS = [(2, -8, 1), (3, -8, 0), (3, -7, 0), (4, -7, 1), (4, -6, 0), (5, -6, 1), (4, -5, 0), (5, -5, 1), (5, -4, 1), (3, -6, 3), (3, -5, 3), (4, -4, 3), (5, -3, 3),
    (-2, -8, 0), (-3, -7, 0), (-2, -7, 1), (-3, -6, 1), (-2, -6, 3), (-3, -5, 3)]    # of the rag, hanging, and what they shade (from the belly's middle)


def bomb(k):
    """The heretics': a clay pot, upright, whose rag burns."""
    w = math.tau * k / TURNS
    grain = random.Random(7)
    fire, out = {}, {}
    for y in range(-CELL // 2, CELL // 2):
        for x in range(-CELL // 2, CELL // 2):
            px, py = x + 0.5, y + 0.5 - 6
            rough = grain.random()
            r = math.hypot(px, py * 1.04)
            col = None
            t = (-py - NECK) / (TOP - NECK)    # how far up its flame
            if -0.1 <= t <= 1.0:
                t = max(t, 0.0)
                mid = 2.6 * math.sin(w + t * 3.2) * t
                wide = (4.7 * (1.0 - t) ** 0.85 + 0.7 * math.sin(2 * w + t * 7)) * min(1.0, 0.72 + t * 2.2)
                d = abs(px - mid) / max(wide, 0.3)
                if d <= 1.0:
                    q = d * 0.6 + t * 0.72
                    fire[(x, y)] = FLAME[0 if q < 0.3 else 1 if q < 0.55 else 2 if q < 0.85 else 3]
            if r <= POT:
                lit = -(px * 0.64 + py * 0.77) / POT + 0.22 * (rough - 0.5)
                tone = 0 if lit > 0.62 else 1 if lit > 0.18 else 2 if lit > -0.28 else 3 if lit > -0.66 else 4
                if abs(py - 2.0 + px * px * 0.035) < 0.6:    # a line scratched round it
                    tone = min(tone + 1, 4)
                if px > 0.0 and r > POT - 1.6 and py < -2.0:    # its own fire on its shoulder
                    tone = max(tone - 1, 1)
                col = CLAY[tone]
            if 7.6 < -py <= NECK and abs(px) <= (3.6 if -py < 9.6 else 4.8):    # the rag, bound round its neck
                col = RAG[2 if 8.6 < -py <= 9.6 else 0 if px < -1.2 else 1]
            if col:
                out[(x, y)] = col
    for x, y, tone in ENDS:
        out[(x, y + 6)] = RAG[tone] if tone < 3 else CLAY[4]
    im = on(CELL, fire, FLAME[4])
    im.alpha_composite(on(CELL, out))
    return im


# ---- the holy light: a core that never changes, its four rays and the four between them by turns
CORE = [(255, 255, 252), (255, 240, 196), (253, 214, 104), (244, 170, 34)]
GLOW_LINE = (150, 74, 14)


def light(k):
    beat = math.cos(math.tau * k / TURNS)
    out = {}
    for y in range(-CELL // 2, CELL // 2):
        for x in range(-CELL // 2, CELL // 2):
            px, py = x + 0.5, y + 0.5
            r = math.hypot(px, py)
            col = None
            for turned, far, wide in ((0.0, 23.0 + 5.0 * beat, 4.2), (math.pi / 4, 15.5 - 4.0 * beat, 3.6)):
                c, s = math.cos(turned), math.sin(turned)
                u, v = abs(px * c + py * s), abs(-px * s + py * c)
                u, v = max(u, v), min(u, v)
                w = wide * max(0.0, 1.0 - u / far) ** 1.3
                if v <= w and u < far:
                    q = v / max(w, 0.01) * 0.5 + u / far
                    new = CORE[1 if q < 0.62 else 2 if q < 0.92 else 3]
                    col = new if col is None or sum(new) > sum(col) else col
            if r <= 9.4:
                col = CORE[0 if r <= 5.4 else 1 if r <= 7.6 else 2]
            if col:
                out[(x, y)] = col
    return on(CELL, out, GLOW_LINE)


# ---- the rocks out of the sky: many-sided, each side as much to the light as it looks there
STONE = [(150, 147, 146), (116, 115, 120), (84, 82, 88), (58, 55, 60), (40, 36, 40)]    # the game's light nearly doubles them by night
SHAPES = [    # (how far to each corner, by equal turns), how wide and high; where its ridges meet
    ([17, 15, 17.5, 14.5, 16.5, 15, 17, 14], 1.05, 0.92, (-3.0, -3.5)),
    ([15, 17.5, 14, 17, 15.5, 13.5, 17], 1.12, 0.84, (2.5, -3.0)),
    ([14, 15.5, 13, 15, 13.5, 15.5], 1.0, 0.95, (-1.5, -2.0)),
]


def rock(shape, k, size=1.0):
    far, wide, high, ridge = SHAPES[shape]
    far, ridge = [f * size for f in far], tuple(r * size for r in ridge)
    turned = math.tau * k / 4 / len(far) * 1.7 + k * math.pi / 2
    n = len(far)
    corners = [(f * wide * math.cos(turned + math.tau * i / n), f * high * math.sin(turned + math.tau * i / n)) for i, f in enumerate(far)]
    out = {}
    for y in range(-CELL // 2, CELL // 2):
        for x in range(-CELL // 2, CELL // 2):
            px, py = x + 0.5, y + 0.5
            for i in range(n):
                (ax, ay), (bx, by) = corners[i], corners[(i + 1) % n]
                rx, ry = ridge
                area = (ax - rx) * (by - ry) - (bx - rx) * (ay - ry)
                p = ((px - rx) * (by - ry) - (bx - rx) * (py - ry)) / area
                q = ((ax - rx) * (py - ry) - (px - rx) * (ay - ry)) / area
                if p >= 0 and q >= 0 and p + q <= 1:
                    mx, my = (ax + bx) / 2, (ay + by) / 2
                    m = math.hypot(mx, my)
                    lit = (mx * LIGHT[0] + my * LIGHT[1]) / m
                    if p + q < 0.46:    # its top, that lies to the light
                        lit = lit * 0.35 + 0.42
                    tone = 0 if lit > 0.62 else 1 if lit > 0.18 else 2 if lit > -0.3 else 3 if lit > -0.75 else 4
                    if (x * 7 + y * 13 + shape * 5) % 41 == 0 and tone < 4:
                        tone += 1
                    out[(x, y)] = STONE[tone]
                    break
    return on(CELL, out)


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
    out.append([flask(LIQUIDS[e], k) for e in range(3) for k in range(TURNS)] + [bomb(k) for k in range(TURNS)])
    last = [light(k) for k in range(TURNS)] + [rock(e, k) for e in range(3) for k in range(4)] + [on(CELL, roots.spit(k), roots.GLOW_LINE) for k in range(roots.FRAMES)] \
            + [on(CELL, roots.clot(k), roots.GLOW_LINE) for k in range(roots.CLOTS)]
    none = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    out.append(last + [none] * (DIRS - len(last)))
    balls = [blaze.put(none.copy(), {(CELL // 2 + x, CELL // 2 + y): c for (x, y), c in blaze.ball(k).items()}) for k in range(blaze.FRAMES)]
    out.append(balls + [none] * (DIRS - len(balls)))
    return out
