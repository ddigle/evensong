"""구도 "마"의 뿌리 아가리의 것들 (네 배로 잔 도트). build.py가 부른다.

clot: 타락한 성자가 던지는 덩어리 넉 장(그 줄의 끝). 커도 48도트 안이다: 사람이 86도트다.
spit: 뱉은 진물 덩이 여덟 장(fine_f01의 마지막 줄에 들어간다. 뒤에 끌리는 줄기는 셰이더 fine_tail.gdshaderinc). splat: 그것이 부딪혀 터지는 것, 한가운데는 땅에서 LIFT 위.
dug: 뿌리가 뽑히거나 땅에서 솟을 때 튀는 흙. 땅을 30도로 내려다보므로 반경 16 px = 가로 64, 세로 32도트.
"""
import math
from PIL import Image
from smash import Sheet, ball, rnd
from burst import PUS, PUS_LINE, puddle
FRAMES = 8
CELL = 192                    # splat과 dug의 칸
FOOT = 134                    # 땅의 한가운데 (위에서). 게임의 Burst3D.OF = (FOOT - CELL / 2) / 4
LIFT = 42                     # 날던 높이: Config.SHOT_DRAW_LIFT_PX * 4 * cos 30
GLOW = [(250, 250, 196), (226, 232, 128), (176, 196, 72), (120, 146, 50), (74, 98, 38)]      # 나는 것은 눈에 띄어야 한다: 웅덩이보다 한 단 밝다
GLOW_LINE = (30, 42, 20)
EARTH = [(170, 134, 98), (128, 96, 68), (92, 68, 50), (62, 46, 38)]
EARTH_LINE = (32, 24, 24)
ROOT = [(182, 142, 132), (136, 92, 92), (92, 58, 66)]
DUST = [(156, 138, 118), (128, 110, 94)]


def spit(k):
    """A clot that wobbles as it flies: {(x, y): colour} round (0, 0). Nothing dark in it: two spots made it a face."""
    w = math.tau * k / FRAMES
    out = {}
    for j in range(-20, 20):
        for i in range(-20, 20):
            x, y = i + 0.5, j + 0.5
            a, r = math.atan2(y, x), math.hypot(x, y)
            edge = 13.0 + 1.5 * math.sin(a * 2 + w) + 1.2 * math.sin(a * 3 - w * 2 + 1) + 0.6 * math.sin(a * 5 + w)
            if r > edge:
                continue
            q = (x * 0.62 + y * 0.78) / edge
            fold = math.sin(r * 0.62 + a * 2 - w)
            c = 1 if q < -0.42 else 2 if q < 0.18 else 3 if q < 0.62 else 4
            if fold > 0.86 and 1 < c < 4 and r > 4:
                c -= 1
            if math.hypot(x + 4.6, y + 5.2) < 2.7 or math.hypot(x + 0.2, y + 8.2) < 1.2:
                c = 0
            out[(i, j)] = GLOW[c]
    return out


CLOTS = 4


def clot(k):
    """What the corrupted saint throws: of the same stuff as spit, half as large again, and heavier: it sags and rolls over as it flies."""
    w = math.tau * k / CLOTS
    out = {}
    for j in range(-23, 23):
        for i in range(-23, 23):
            x, y = i + 0.5, j + 0.5
            a, r = math.atan2(y, x), math.hypot(x, y)
            edge = 18.6 + 1.9 * math.sin(a * 2 + w) + 1.5 * math.sin(a * 3 - w + 1) + 0.8 * math.sin(a * 5 + w * 2)
            if r > edge:
                continue
            q = (x * 0.62 + y * 0.78) / edge
            fold = math.sin(r * 0.5 + a * 2 - w)
            c = 1 if q < -0.44 else 2 if q < 0.14 else 3 if q < 0.6 else 4
            if fold > 0.84 and 1 < c < 4 and r > 5:
                c -= 1
            elif fold < -0.93 and c < 4 and r > 8:
                c += 1
            if math.hypot(x + 6.6, y + 7.6) < 3.4 or math.hypot(x + 0.4, y + 11.8) < 1.6:
                c = 0
            out[(i, j)] = GLOW[c]
    return out


def on_ground(a, r, up, cell=CELL):
    return cell / 2 + math.cos(a) * r, FOOT + math.sin(a) * r / 2 - up


def done(s):
    im = Image.new("RGBA", (s.w, s.h), (0, 0, 0, 0))
    for (x, y), c in s.on.items():
        im.putpixel((x, y), c + (255,))
    return im


def drop(x, y, r, long, turn, t):
    """A drop drawn out along `turn`, its thin end behind."""
    on = {}
    n = max(int(long * 2), 1)
    for k in range(n + 1):
        u = k / n
        on.update(ball(x - math.cos(turn) * long * u, y - math.sin(turn) * long * u, max(r * (1 - u) ** 0.7, 0.55), [t[1], t[1], t[2], t[3]]))
    on.update(ball(x, y, r, t))
    return on


def splat(f):
    """It breaks: a star of thick tongues at once, open in the middle by the third picture, and drops off its tips that fall and lie."""
    s, b = Sheet(CELL, CELL), (f + 0.6) / FRAMES
    mx, my = CELL / 2, FOOT - LIFT
    parts = []
    count = 15
    for i in range(count):
        a = (i + 0.75 * rnd(i + 3)) / count * math.tau
        k = rnd(i + 33) ** 2.2                      # few are large
        fast = 0.45 + 0.55 * rnd(i + 13)
        far = 10 + 56 * fast * (1 - (1 - b) ** 1.7)
        lift = 14 + 34 * rnd(i + 23) - 10 * math.sin(a)
        up = LIFT * (1 - b * b) + 4 * lift * b * (1 - b) - 20 * rnd(i + 53) * b
        size = (2.1 + 4.2 * k) * (1 - 0.35 * b)
        x, y = on_ground(a, far, max(up, 0))
        if up < 2.0:
            parts.append((-2 + math.sin(a), puddle(x, y, (size + 1.4) * (1.0 if f < 7 else 0.7), i)))
        elif f:
            falls = 4 * lift * (1 - 2 * b) - 2 * LIFT * b
            turn = math.atan2(math.sin(a) * 28 * fast - falls * 0.35, math.cos(a) * 56 * fast)
            parts.append((math.sin(a), drop(x, y, size, (9, 11, 9, 7, 5, 4, 3, 2)[f] * (0.6 + 0.6 * k), turn, GLOW if f < 5 else PUS)))
    parts.sort(key=lambda p: p[0])
    for k, on in parts:
        if k < 0:
            s.blob(on, GLOW_LINE if f < 5 else PUS_LINE)
    if f < 4:
        on = {}
        reach, hole, broken = (21, 33, 37, 39)[f], (0, 8, 21, 30)[f], (0, 0, 0.36, 0.66)[f]
        for j in range(-44, 45):
            for i in range(-46, 47):
                a, r = math.atan2(j, i), math.hypot(i + 0.5, j + 0.5)
                tongue = max(0.0, math.cos(a * 4.5 + 0.8 * math.sin(a * 2 + 0.6) + 0.4)) ** 2 ** (0.4 + 0.5 * f) * (0.65 + 0.35 * math.sin(a * 3 + 2))
                edge = reach * ((0.70, 0.50, 0.60, 0.74)[f] + (0.30, 0.55, 0.42, 0.26)[f] * tongue)
                inner = hole * (1 + 0.16 * math.sin(a * 5 + 1) + 0.1 * math.sin(a * 9))
                if inner <= r <= edge and 0.5 + 0.5 * math.sin(a * 5 + 1.3 * math.sin(a * 3) + 0.7) >= broken:
                    q = (r - inner) / max(edge - inner, 1.0)
                    lit = (i * 0.6 + j * 0.8) / reach
                    on[(int(mx) + i, int(my) + j)] = GLOW[(0 if q < 0.4 else 1 if q < 0.74 else 2) if f == 0 else max(0, min(4, int(1.55 + 1.5 * lit + (0.5 if q > 0.72 else 0) + (0.7 if q < 0.2 else 0))))]
        s.blob(on, GLOW_LINE)
    for k, on in parts:
        if k >= 0:
            s.blob(on, GLOW_LINE if f < 5 else PUS_LINE)
    return done(s)


def sheaf(x, y, dx, high, wide, seed):
    """Earth that goes up from (x, y) and leans over by dx: broad at its foot, in crumbs at its end."""
    on = {}
    n = max(int(high * 1.4), 1)
    for k in range(n + 1):
        u = k / n
        w = wide * (1.25 - 0.95 * u)
        cx, cy = x + dx * u ** 1.6, y - high * u
        for i in range(math.floor(cx - w), math.ceil(cx + w) + 1):
            d = (i + 0.5 - cx) / w
            if abs(d) <= 1.0 and rnd(seed * 13 + (i // 2) * 7 + round(cy) // 2 * 31) > (u - 0.35) * 1.15:
                on[(i, round(cy))] = EARTH[0 if d < -0.55 else 1 if d < 0.1 else 2 if d < 0.65 else 3]
    return on


def clod(x, y, r, seed):
    """A lump of earth, broken off: flat sides, light from above and the left."""
    n = 5 + seed % 3
    on = {}
    for j in range(-math.ceil(r) - 1, math.ceil(r) + 2):
        for i in range(-math.ceil(r) - 1, math.ceil(r) + 2):
            a = math.atan2(j + 0.5, i + 0.5)
            k = (a / math.tau * n + rnd(seed)) % 1.0
            edge = r * math.cos(math.pi / n) / math.cos((k - 0.5) * math.tau / n) * (0.84 + 0.22 * rnd(seed + int((a / math.tau * n + rnd(seed)) % n)))
            if math.hypot(i + 0.5, j + 0.5) <= edge:
                q = (i * 0.6 + j * 0.8) / r
                c = 0 if q < -0.45 else 1 if q < 0.0 else 2 if q < 0.5 else 3
                on[(round(x) + i, round(y) + j)] = EARTH[c]
    return on


def dug(f):
    """The ground breaks open: earth goes up in a crown, lumps and torn roots over it, all of it down again; what dust there is stays low and is gone first."""
    s, b = Sheet(CELL, CELL), (f + 0.5) / FRAMES
    out = 1 - (1 - b) ** 2.2
    if f < 5:
        for i in range(16):                         # dust, in small grains that thin out
            a = (i + rnd(i + 200)) / 16 * math.tau
            for g in range((13, 12, 9, 6, 3)[f]):
                q, w = rnd(i * 31 + g + 7), rnd(i * 17 + g * 5 + 2) - 0.5
                x, y = on_ground(a + w * 0.5, 22 + 46 * out * (0.6 + 0.5 * q), 5 + 15 * b * rnd(i + g * 9))
                for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)) if g % 3 else ((0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (1, -1)):
                    s.dot(round(x) + dx, round(y) + dy, DUST[0 if dy < 1 else 1])
    far, near = {}, {}
    if f < 3:
        for i in range(13):                         # the crown
            a = (i + 0.7 * rnd(i + 5)) / 13 * math.tau
            tall = (26, 40, 26)[f] * (0.5 + 0.7 * rnd(i + 17)) * (0.85 if math.sin(a) < 0 else 1)
            x, y = on_ground(a, 16 + 26 * out, 0)
            on = sheaf(x, y, math.cos(a) * (tall * 0.6 + 4), tall, (7.0, 6.6, 5.4)[f] * (0.75 + 0.5 * rnd(i + 3)), i)
            (far if math.sin(a) < 0 else near).update(on)
    s.blob(far, EARTH_LINE)
    parts = []
    for i in range(20):
        a = (i + 0.8 * rnd(i + 41)) / 20 * math.tau
        r = 12 + 54 * (0.35 + 0.65 * rnd(i + 42)) * (1 - (1 - b) ** 1.7)
        up = 4 * (16 + 40 * rnd(i + 43)) * b * (1 - b)
        size = (3.0 + 3.6 * rnd(i + 44) ** 2) * (1 if b < 0.75 else 1 - 1.6 * (b - 0.75))
        if not (f == FRAMES - 1 and i % 2):
            x, y = on_ground(a, r, up)
            parts.append((math.sin(a), clod(x, y, size, i)))
    for i in range(6):                              # torn roots
        a = (i + 0.6 * rnd(i + 61)) / 6 * math.tau + 0.5
        r = 10 + 44 * (0.5 + 0.5 * rnd(i + 62)) * (1 - (1 - b) ** 1.7)
        up = 4 * (30 + 22 * rnd(i + 63)) * b * (1 - b)
        if f < FRAMES - 1:
            x, y = on_ground(a, r, up)
            on, long, turn = {}, 9 + int(5 * rnd(i + 64)), rnd(i + 65) * 3 + b * 4
            for k in range(-long, long + 1):
                bend = math.sin(k / long * 2.2 + i) * long * 0.4
                px, py = x + k * math.cos(turn) - bend * math.sin(turn), y + k * math.sin(turn) + bend * math.cos(turn)
                thick = 2 if k < 0 else 1
                for q in range(thick + 1):
                    on[(round(px), round(py) + q)] = ROOT[min(q, 2) if k < long * 0.5 else 2]
            parts.append((math.sin(a), on))
    parts.sort(key=lambda p: p[0])
    for k, on in parts:
        if k < 0:
            s.blob(on, EARTH_LINE)
    s.blob(near, EARTH_LINE)
    for k, on in parts:
        if k >= 0:
            s.blob(on, EARTH_LINE)
    return done(s)


def sheets():
    return {"splat_f01": [[splat(f) for f in range(FRAMES)]], "dug_f01": [[dug(f) for f in range(FRAMES)]]}
