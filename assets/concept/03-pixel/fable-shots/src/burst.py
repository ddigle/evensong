"""구도 "마"의 부푼 자가 터지는 모습 (네 배로 잔 도트). build.py가 부른다.

땅을 30도로 내려다본다: 규칙의 반경 32 px(burst_radius_px) = 가로 128, 세로 64도트. 진물의 물결이 거기까지 간다.
자루가 찢기며 속의 보랏빛이 새고, 진물이 낮은 왕관처럼 퍼지고, 자루의 조각과 새끼줄이 날았다 떨어진다. 한가운데는 곧 비어 웅덩이(pool_f01)와 뒤에 선 사람이 보인다.
"""
import math
from PIL import Image
from smash import Sheet, ball, jet, rnd
SIDE = 288                    # 칸
FOOT = 188                    # 땅의 한가운데 (위에서). 게임의 Burst3D.OF = (FOOT - SIDE / 2) / 4
FRAMES = 8
REACH = 128                   # 규칙의 원 (도트)
MID = 42                      # 부푼 몸의 한가운데 (땅에서)
PUS = [(214, 222, 124), (150, 172, 62), (98, 122, 44), (62, 82, 34), (38, 50, 26)]      # 웅덩이의 색
PUS_LINE = (24, 32, 18)
CLOTH = [(206, 186, 148), (172, 148, 110), (132, 109, 80), (90, 72, 54)]                # 자루의 색
CLOTH_LINE = (44, 32, 28)
FLESH = [(196, 168, 156), (158, 118, 118), (112, 74, 86), (70, 44, 60)]
ROPE = [(196, 170, 118), (146, 118, 76), (92, 70, 46)]
VEIN = [(246, 238, 255), (190, 140, 255), (124, 72, 224), (72, 38, 142)]


def at(a, r, up):
    return SIDE / 2 + math.cos(a) * r, FOOT + math.sin(a) * r / 2 - up


def wave(outer, inner, seed, broken):
    """The liquid that runs out over the ground, low and with holes in it; `broken`: how much of it is gone."""
    on = {}
    for j in range(-70, 71):
        for i in range(-140, 141):
            a, r = math.atan2(j * 2.0, i), math.hypot(i + 0.5, (j + 0.5) * 2.0)
            lump = 1.0 + 0.035 * math.sin(a * 9 + seed) + 0.03 * math.sin(a * 15 + seed * 2.3) + 0.02 * math.sin(a * 23 + seed * 0.7)
            o = outer * lump
            n = inner * (1.0 + 0.09 * math.sin(a * 7 + seed * 1.7) + 0.06 * math.sin(a * 17 + seed))
            gone = 0.5 + 0.28 * math.sin(a * 5 + seed * 3.1) + 0.22 * math.sin(a * 11 + seed * 1.3)
            if n <= r <= o and gone >= broken:
                on[(SIDE // 2 + i, FOOT + j)] = a
    out = {}
    for (x, y), a in on.items():
        above, below = (x, y - 1) not in on, (x, y + 1) not in on or (x, y + 2) not in on
        r = math.hypot(x - SIDE // 2 + 0.5, (y - FOOT + 0.5) * 2.0) / outer
        k = math.sin(r * 34 + 2.2 * math.sin(a * 6 + seed) + 1.1 * math.sin(a * 13))      # folds that run round with it
        c = PUS[1] if above else PUS[4] if below else PUS[1] if k > 0.93 else PUS[2] if k > -0.1 else PUS[3]
        if above and math.sin(a * 21 + seed) > 0.55:
            c = PUS[0]
        out[(x, y)] = c
    return out


def scrap(x, y, long, wide, turn, bend, seed):
    """A torn flap of the sack: a strip that bends as it flies, its ends in shreds, darker where it turns away."""
    on = {}
    n = int(long * 2.4)
    for k in range(-n, n + 1):
        u = k / n                                   # along it
        w = wide * (1 - 0.35 * u * u) * (1 + 0.22 * math.sin(u * 5 + seed))
        cu, cv = u * long, bend * long * (u * u - 0.4)
        slope = 2 * bend * u
        for q in range(-int(w * 2) - 1, int(w * 2) + 2):
            v = q / 2
            if abs(v) > w or abs(u) > 0.72 + 0.28 * rnd(seed * 7 + round(v * 0.8)):      # shreds
                continue
            pu, pv = cu - v * slope * 0.5, cv + v
            px, py = x + pu * math.cos(turn) - pv * math.sin(turn), y + pu * math.sin(turn) + pv * math.cos(turn)
            t = 0.9 + slope * 0.9 + 0.75 * v / w
            t += 0.55 if (math.floor(pu) + 40) % 4 == 0 or (math.floor(pv) + 40) % 4 == 0 else 0.0      # the weave
            on[(math.floor(px), math.floor(py))] = CLOTH[max(0, min(3, int(t)))]
    return on


def puddle(x, y, r, seed):
    """What has come down: a small flat splash."""
    on = {}
    for j in range(-math.ceil(r), math.ceil(r) + 1):
        for i in range(-math.ceil(r * 2), math.ceil(r * 2) + 1):
            a, k = math.atan2(j * 2, i), math.hypot(i, j * 2) / (r * 2)
            if k <= 0.88 + 0.09 * math.sin(a * 3 + seed) + 0.05 * math.sin(a * 5 + seed * 2):
                on[(round(x) + i, round(y) + j)] = PUS[1] if -r * 0.75 < j < -r * 0.2 and i < r * 0.7 else PUS[2] if j < r * 0.35 else PUS[3]
    return on


def rope(x, y, long, turn, seed):
    on = {}
    for k in range(-long, long + 1):
        bend = math.sin(k / long * 2.4 + seed) * long * 0.32
        px, py = x + k * math.cos(turn) - bend * math.sin(turn), y + k * math.sin(turn) + bend * math.cos(turn)
        on[(round(px), round(py))] = ROPE[0 if k % 3 else 2]
        on[(round(px), round(py) + 1)] = ROPE[1 if k % 3 else 2]
    return on


def spark(sheet, x, y, long, turn, seed, pale):
    """A vein's light, let out: a crooked thread that thins toward its end."""
    px, py = x, y
    n = max(int(long / 5), 1)
    for k in range(n):
        w = turn + (rnd(seed + k * 3) - 0.5) * 1.9
        for q in range(6):
            ex, ey = px + math.cos(w) * q, py + math.sin(w) * q * 0.8
            core = VEIN[0 if k < n * 0.45 and pale else 1 if k < n * 0.75 else 2]
            sheet.dot(round(ex), round(ey), core)
            if k < n * 0.5:
                for dx, dy in ((0, 1), (1, 0)):
                    p = (round(ex) + dx, round(ey) + dy)
                    if sheet.on.get(p) not in VEIN[:2]:
                        sheet.dot(p[0], p[1], VEIN[2])
        px, py = px + math.cos(w) * 5, py + math.sin(w) * 5 * 0.8


def burst(f):
    s, u = Sheet(SIDE, SIDE), f / (FRAMES - 1)
    out = 1 - (1 - min(u * 1.3, 1.0)) ** 2.3
    edge = 26 + (REACH - 28) * out
    if f == 0:
        wet = {}
    else:
        wet = wave(edge, edge * (0.30, 0.52, 0.72, 0.84, 0.90, 0.93, 0.95, 0.96)[f], 1.7, (0, 0, 0.05, 0.26, 2, 2, 2, 2)[f]) if f < 4 else {}
    far, near = {}, {}
    count = 17
    for i in range(count):                          # its low crown
        a = (i + 0.8 * rnd(i + 5)) / count * math.tau
        r = edge * (0.86 + 0.1 * rnd(i + 90))
        tall = (0.45 + 0.8 * rnd(i + 17)) * (26, 38, 33, 22, 0, 0, 0, 0)[f] * (0.8 if math.sin(a) < 0 else 1.0)
        x, y = at(a, r if f else 20, 0 if f else 16)
        if tall > 4:
            on = jet(x, y, math.cos(a) * (tall * 0.75 + 5), tall, (3.6, 4.2, 3.6, 3.0, 2.4, 1.8, 0, 0)[f] * (0.7 + 0.5 * rnd(i + 3)), PUS)
            (far if math.sin(a) < 0 else near).update(on)
    for q, c in wet.items():
        if q not in far or q[1] > FOOT:
            far[q] = c
    far.update(near)
    s.blob(far, PUS_LINE)
    if f >= 3:
        for i in range(22):
            a, k = (i + 0.8 * rnd(i + 5)) / 22 * math.tau, rnd(i + 95)
            r = (7.0 * (0.45 + 0.75 * k)) * (0.7, 1.0, 0.85, 0.6, 0.32)[f - 3]
            if r > 1.3:
                x, y = at(a, REACH * (0.80 + 0.17 * rnd(i + 96)), 0)
                s.blob(puddle(x, y, r, i), PUS_LINE)
    parts = []
    b = min((u + 0.06) * 1.12, 1.0)
    for i in range(11):                             # the sack: big flaps first off, all of them down again
        a = (i + 0.7 * rnd(i + 21)) / 11 * math.tau
        r = 34 + (REACH - 46) * (0.42 + 0.58 * rnd(i + 33)) * (1 - (1 - b) ** 1.7)
        up = MID * (1 - b) * (1.3 - 0.7 * rnd(i + 44)) + 4 * (13 + 26 * rnd(i + 47)) * b * (1 - b) - 12 * math.sin(a) * (1 - b)
        size = (1.0 if u < 0.6 else 1.0 - 0.8 * (u - 0.6)) * (1.25 - 0.35 * min(u * 2, 1.0))
        x, y = at(a, r, up)
        if not (f == FRAMES - 1 and i % 2):
            lies = max(0.0, (b - 0.8) / 0.2)        # flat on the ground at last
            turn = math.atan2(math.sin(a) * 0.5, math.cos(a)) + math.pi / 2 + (rnd(i) - 0.5) * 1.2 + b * 3.0 * (rnd(i + 9) - 0.5)
            turn = turn * (1 - lies) + round(turn / math.pi) * math.pi * lies
            on = scrap(x, y, (9 + 6 * rnd(i + 25)) * size, (4.6 + 2.6 * rnd(i + 26)) * size * (1 - 0.45 * lies), turn, 0.55 * math.sin(i * 1.7 + b * 6), i * 5)
            parts.append((math.sin(a), on, CLOTH_LINE))
    for i in range(5):
        a = (i + 0.6 * rnd(i + 63)) / 5 * math.tau + 0.4
        r = 18 + 88 * (0.6 + 0.4 * rnd(i + 64)) * (1 - (1 - b) ** 1.7)
        x, y = at(a, r, MID * (1 - b) + 4 * 34 * b * (1 - b))
        if f < FRAMES - 1:
            parts.append((math.sin(a), rope(x, y, 6 + int(4 * rnd(i + 66)), rnd(i + 67) * 3 + b * 5, i), CLOTH_LINE))
    for i in range(9):                              # and what filled it
        a = (i + 0.7 * rnd(i + 71)) / 9 * math.tau
        r = 16 + 96 * (0.5 + 0.5 * rnd(i + 72)) * (1 - (1 - b) ** 1.7)
        x, y = at(a, r, MID * (1 - b) + 4 * (22 + 26 * rnd(i + 73)) * b * (1 - b))
        size = (3.4 + 2.2 * rnd(i + 74)) * (1 - 0.6 * u)
        if size > 1.5:
            parts.append((math.sin(a), ball(x, y, size, FLESH, 0.85), (40, 24, 34)))
    for i in range(20):                             # drops
        a = (i + 0.6 * rnd(i + 40)) / 20 * math.tau
        r = (20 + (REACH - 20) * out) * (0.62 + 0.42 * rnd(i + 11))
        z = 4 * 48 * (0.5 + 0.7 * rnd(i + 23)) * b * (1 - b) + 14 * (1 - b)
        size = 3.0 * (0.6 + 0.7 * rnd(i + 31)) * (1.0 - 0.5 * u)
        if f and size > 0.9 and not (f == FRAMES - 1 and i % 3):
            x, y = at(a, r, z)
            parts.append((math.sin(a), ball(x, y, size, PUS), PUS_LINE))
    parts.sort(key=lambda p: p[0])
    for k, on, line in parts:
        if k < 0:
            s.blob(on, line)
    if f < 2:                                       # what was in it: light, through the rents
        for i in range((13, 11)[f]):
            a = (i + 0.7 * rnd(i + 51)) / (13, 11)[f] * math.tau
            r = (4, 20)[f]
            spark(s, SIDE / 2 + math.cos(a) * r, FOOT - MID + math.sin(a) * r * 0.8, (58, 40)[f] * (0.6 + 0.6 * rnd(i + 58)), a, i * 7 + f, f == 0)
    if f == 0:
        for j in range(-17, 18):
            for i in range(-19, 20):
                r = math.hypot(i / 19, j / 17) + 0.16 * math.sin(math.atan2(j, i) * 7 + 1)
                if r < 0.86:
                    s.dot(SIDE // 2 + i, FOOT - MID + j, VEIN[0] if r < 0.42 else VEIN[1] if r < 0.66 else VEIN[2])
    for k, on, line in parts:
        if k >= 0:
            s.blob(on, line)
    if f >= 1:                                      # the last of its light goes up and out
        for i in range(14):
            a, k = i * 2.4 + 0.5, rnd(i + 81)
            x, y = at(a, 20 + 84 * k * out, 20 + 40 * u * (0.5 + k) + 10 * k)
            if u < 0.5 + 0.5 * k:
                big = u < 0.45 + 0.3 * k
                for dx, dy in (((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)) if big else ((0, 0),)):
                    s.dot(round(x) + dx, round(y) + dy, VEIN[0] if (dx, dy) == (0, 0) else VEIN[1])
    im = Image.new("RGBA", (SIDE, SIDE), (0, 0, 0, 0))
    for (x, y), c in s.on.items():
        im.putpixel((x, y), c + (255,))
    return im


def sheets():
    return {"sack_f01": [[burst(f) for f in range(FRAMES)]]}
