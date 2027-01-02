# 새 구도(MapCam.dotted)의 빛나는 것들: 한 px이 네 도트인 화면이라 네 배 잘게 그린다. build.py가 부른다.
# 원본: 이 파일의 글자 지도와 그리는 규칙뿐이다(생성 0회). 출력:
#   ../fire_f01.png  칸 64x64 × 16 × 6줄: 횃불의 불꽃 여덟 장, 던진 횃불이 도는 여덟 장; 이단의 큰 불과 작은 불; 아궁이와 초; 기도의 등불(켜짐, 지금 답하는 불씨),
#                    (꺼지며 흔들림, 꺼진 심지의 연기), 그 등잔 둘(켜진 것, 꺼진 것)과 빈 칸 열넷 (view3d/flames3d.gd)
#   ../star_f01.png  칸 41x41 × 5: 재능의 별, 살이 긴 것부터 (actors/talent_light.gd)
#   ../call_f01.png  칸 192x192 × 8: 도발하는 칼끝의 빛 (actors/tall/tall_figure.gd)
#   ../bits_f01.png  칸 15x15 × 8 × 17줄: 도는 잎, 십자, 빛 알, 작은 별, 회복하는 자리의 십자, 반딧불이, 먼지, 재, 흙먼지, 돌 셋, 빛 조각 셋, 바람이 모는 잎 둘. 밝기만 있고 색은 게임이 준다 (view3d/speck.gdshader)
#   ../lamp_f01.png  12x22: 순례자가 든 등불 (world/pilgrim_view.gd)
# 게임이 밤에 빛나는 것의 색을 거의 두 배로 올린다. 그래서 불의 색은 보이려는 것보다 어둡다.
"""What shines, at four dots to a px: a torch's flame and a torch in the air, the talents' star, the light at the end of a blade held up, loose bits, a lamp."""
import math
from PIL import Image

INK = (25, 16, 15)
ROSE = [(255, 250, 255), (255, 196, 234), (255, 143, 208)]
GOLD = [(255, 250, 228), (255, 236, 160), (251, 214, 96)]
FIRE = [(255, 243, 200), (255, 210, 98), (240, 150, 44), (204, 92, 22), (140, 44, 16)]    # the first two as the old flame's
HEARTH = [(255, 214, 124), (234, 146, 44), (190, 80, 18), (136, 44, 14), (86, 27, 14)]    # darker: it is so wide that by night the other was one yellow patch
HERESY = [(255, 158, 62), (255, 104, 30), (222, 66, 26), (170, 36, 26), (98, 20, 20)]    # the heretics' fire: redder than the torch's, by night too, when all of it is twice as light
CANDLE = [(255, 246, 220), (244, 201, 93), (201, 147, 43)]
WOOD = [(128, 84, 58), (94, 60, 44), (64, 40, 34)]    # as dark as the one in his hand
WRAP = [(84, 72, 66), (52, 44, 44)]    # charred
SMOKE = (78, 74, 84)    # as dark as it may be and be seen: it is lit as the fire is
FIRE_CELL, STAR_CELL, CALL_CELL, BIT_CELL = 64, 41, 192, 15
FRAMES = 8
RAYS = (17, 14, 11, 8, 5)


def chance(n):
    return math.modf(abs(math.sin(n * 12.9898) * 43758.5453))[0]


def blank(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def lined(on, w, h):
    """The dots `on` {(x, y): colour}, a dark line round all of them."""
    im = blank(w, h)
    for (x, y), c in on.items():
        for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if q not in on and 0 <= q[0] < w and 0 <= q[1] < h:
                im.putpixel(q, INK + (255,))
    for (x, y), c in on.items():
        if 0 <= x < w and 0 <= y < h:
            im.putpixel((x, y), c + (255,))
    return im


def star(ray, tones, cell, side=0.42):
    """Four long rays that thin out, four short ones between them."""
    m, on = cell // 2, {}
    for y in range(cell):
        for x in range(cell):
            a, b = abs(x - m), abs(y - m)
            r = math.hypot(a, b)
            long_ = min(a, b) * (2.6 + 3.4 * max(a, b) / ray) + max(a, b)
            p, q = abs(a - b) / math.sqrt(2), (a + b) / math.sqrt(2)
            k = min(long_ / ray, (min(p, q) * 4.0 + max(p, q)) / (ray * side))
            if k <= 1.0 or r <= 1.5:
                on[(x, y)] = tones[0 if r < ray * 0.16 + 0.8 else 1 if k < 0.62 and r < ray * 0.42 else 2]
    return on


# ---- fire
def tongue(foot, mid, k, big=1.0, tones=FIRE):
    """{(x, y): colour} of a flame that stands on (mid, foot): a round foot, a leaning tip, two tongues beside it, and what comes loose of it. Loops."""
    t, on = k / FRAMES * math.tau, {}
    tall = (33 + 3.0 * math.sin(t) + 1.6 * math.sin(2 * t + 1.0)) * big

    def body(x, y, tall, wide, lean, ph):
        u = (foot - y) / tall
        if u < -0.05 or u > 1 or y > foot + 1:
            return 9.0
        sway = (lean * u * u + 1.6 * u * math.sin(u * 6.0 - t + ph)) * big
        half = wide * (math.sqrt(max(0.0, 1 - (1 - (u + 0.06) / 0.32) ** 2)) if u < 0.26 else max(0.0, 1 - (u - 0.26) / 0.74) ** 0.92)
        return abs(x - mid - sway) / max(half, 0.01) + max(0.0, u - 0.15) * 0.42

    for y in range(int(foot - 42 * big), int(foot) + 2):
        for x in range(int(mid - 18 * big), int(mid + 18 * big) + 1):
            d = min(body(x, y, tall, 11.0 * big, 5.0 * math.sin(t + 0.6), 0.0),
                    body(x + 5.0 * big, y, tall * (0.56 + 0.1 * math.sin(t + 2.4)), 6.4 * big, -4.0, 1.7) + 0.16,
                    body(x - 5.4 * big, y, tall * (0.5 + 0.12 * math.sin(t + 4.4)), 6.0 * big, 4.0, 3.1) + 0.16)
            if d > 1.0:
                continue
            core = body(x, y - 1, tall * 0.62, 6.4 * big, 2.4 * math.sin(t + 0.6), 0.4)
            tone = 4 if d > 0.86 else 3 if d > 0.66 else 2 if d > 0.42 else 1
            if core < 0.5 and y < foot - 1:
                tone = 0
            elif core < 0.95:
                tone = min(tone, 1)
            on[(x, y)] = tones[tone]
    for j in range(2):
        f = (k / FRAMES + j * 0.5) % 1.0
        x, y = mid + ((4.0 if j else -3.0) + 3.0 * math.sin(f * 5 + j * 2)) * big, foot - tall * 0.86 - f * 13 * big
        r = 2.6 * (1 - f) + 0.3
        for yy in range(int(y - 4), int(y + 5)):
            for xx in range(int(x - 4), int(x + 5)):
                if abs(xx - x) * 1.3 + abs(yy - y) * 0.75 <= r:
                    on.setdefault((xx, yy), tones[2 if f < 0.4 else 3])
    return on


FOOT = 20    # Flames3D.FOOT: so many dots under the cell's middle the flame stands
STICK = (-20, 11)    # along it, from the middle it turns about: its lower end, where the wrapping ends


def shown(on):
    im = blank(FIRE_CELL, FIRE_CELL)
    for (x, y), c in on.items():
        if 0 <= x < FIRE_CELL and 0 <= y < FIRE_CELL:
            im.putpixel((x, y), c + (255,))
    return im


def flame(k, big=1.0, tones=FIRE):
    return shown(tongue(FIRE_CELL // 2 + FOOT, FIRE_CELL / 2 - 0.5, k, big, tones))


def hearth(k):
    """Under a pot: tongues out of the logs, the nearer ones lower, and between their feet the logs and a few embers. On one bed with a level edge it lay before the stones."""
    foot, on = FIRE_CELL // 2 + FOOT, {}
    for i, (x, up, big) in enumerate(((-3, 5, 0.74), (6, 5, 0.58), (-12, 3, 0.50), (13, 2, 0.40), (-5, 0, 0.36), (4, -1, 0.42))):
        for q, c in tongue(foot - up, FIRE_CELL / 2 - 0.5 + x, (k + i * 3) % FRAMES, big, HEARTH).items():
            if q not in on or HEARTH.index(c) < HEARTH.index(on[q]):
                on[q] = c
    for i, (x, up) in enumerate(((-17, 2), (-10, 0), (-1, -2), (9, -1), (17, 1))):
        glow = HEARTH[2 if (k + i * 3) % FRAMES < 4 else 3]
        for d in range(-1, 2):
            on.setdefault((FIRE_CELL // 2 + x + d, foot - up), glow)
        on.setdefault((FIRE_CELL // 2 + x, foot - up - 1), HEARTH[2])
    return shown(on)


PYRE = ((-2, 1, 0.84), (4, 1, 0.68), (-6, 2, 0.48), (7, 2, 0.38), (1, 0, 0.44), (-3, 0, 0.34))    # its tongues: from the middle, over the foot, how big
PYRE_SMALL = ((0, 1, 0.56), (-4, 0, 0.34), (4, 0, 0.30))


def pyre(k, tongues):
    """The heretics' bowl: two tongues that rise by turns, lower ones before them. One tongue with a dark line round it was the picture of a flame on a button."""
    foot, on = FIRE_CELL // 2 + FOOT, {}
    for i, (x, up, big) in enumerate(tongues):
        for q, c in tongue(foot - up, FIRE_CELL / 2 - 0.5 + x, (k + i * 3) % FRAMES, big, HERESY).items():
            if q[1] <= foot and (q not in on or HERESY.index(c) < HERESY.index(on[q])):
                on[q] = c
    return shown(on)


def candle(k):
    """A small still flame that only leans a little and grows and shrinks."""
    t, foot, on = k / FRAMES * math.tau, FIRE_CELL // 2 + FOOT, {}
    tall, lean = 19 + 2.0 * math.sin(t) + 1.0 * math.sin(2 * t + 1), 1.8 * math.sin(t + 0.7)
    for y in range(foot - 24, foot + 1):
        u = (foot - y) / tall
        if u > 1:
            continue
        half = 4.4 * (math.sqrt(max(0.0, 1 - (1 - (u + 0.08) / 0.36) ** 2)) if u < 0.28 else (1 - (u - 0.28) / 0.72) ** 0.9)
        for x in range(-7, 8):
            d = abs(x + 0.5 - lean * u * u) / max(half, 0.01)
            if d <= 1:
                on[(FIRE_CELL // 2 + x, y)] = CANDLE[2 if d > 0.78 and u > 0.12 else 0 if d < 0.62 and u < 0.62 else 1]
    return shown(on)


def thrown(k):
    """A burning stick, `k` eighths of a turn (clockwise) from upright; its fire goes up whatever way it points."""
    a = k / FRAMES * math.tau - math.pi / 2
    c, s, h = math.cos(a), math.sin(a), FIRE_CELL // 2
    up = 1 if c > 0 or (abs(c) < 1e-6 and s > 0) else -1
    on = {}
    for y in range(-h, h):
        for x in range(-h, h):
            px, py = x + 0.5, y + 0.5
            u, v = px * c + py * s, (-px * s + py * c) * up
            if STICK[0] <= u <= STICK[1] and abs(v) <= (1.9 if u < 3 else 3.1):
                on[(x + h, y + h)] = (WOOD[0 if v < -0.6 else 1 if v < 0.8 else 2] if u < 3 else WRAP[0 if v < 0 else 1])
    im = lined(on, FIRE_CELL, FIRE_CELL)
    head = (h + c * 8.0, h + s * 8.0)
    for (x, y), col in tongue(round(head[1] + 5), head[0] - 0.5, k, 0.62).items():
        if 0 <= x < FIRE_CELL and 0 <= y < FIRE_CELL:
            im.putpixel((x, y), col + (255,))
    return im


# ---- the call: from the end of the blade, which is the middle of the cell
def call(k):
    """A star that opens at once, rays let go up and to the sides, sparks that fall. Under the hand is nothing but them: the face stays free."""
    f, m = k / (FRAMES - 1), CALL_CELL // 2
    size = (10, 26, 34, 30, 22, 14, 8, 4)[k]
    on = star(size, GOLD, CALL_CELL, 0.55)
    im = lined(on, CALL_CELL, CALL_CELL)

    def dot(x, y, tone):
        if 0 <= x < CALL_CELL and 0 <= y < CALL_CELL:
            im.putpixel((x, y), GOLD[tone] + (255,))

    for i in range(13) if 0 < k < FRAMES - 1 else ():
        a = math.radians(-90 + (i - 6) * 16 + chance(i) * 6)
        far, long_, wide = (18 + 58 * (1 - (1 - f) ** 2.2)) * (0.8 + 0.35 * chance(i + 3)), (15 * (1 - f) + 2) * (0.7 + 0.6 * chance(i + 9)), 2.2 * (1 - f) + 0.5
        for q in range(int(long_ * 2)):
            r = far - q * 0.5
            for o in (-1, 0, 1):
                if abs(o) <= wide / 2 + 0.2:
                    dot(round(m + math.cos(a) * r - math.sin(a) * o), round(m + math.sin(a) * r + math.cos(a) * o), 0 if q < 3 else 1 if q < long_ else 2)
    for i in range(9):
        b = f * 1.15 - chance(i) * 0.25
        if not 0.05 < b < 1:
            continue
        a, r = math.radians(-90 + (i - 4) * 34), 20 + 30 * chance(i + 5)
        x, y, z = m + math.cos(a) * r * b * 1.6, m + math.sin(a) * r * b * 1.3 + 38 * b * b, (1 - b) * 3.8
        for yy in range(int(y - 4), int(y + 5)):
            for xx in range(int(x - 4), int(x + 5)):
                u, v = abs(xx - x), abs(yy - y)
                if min(u * 3 + v, u + v * 3) <= z:
                    dot(xx, yy, 0 if u + v < 1.2 else 2)
    return im


# ---- loose bits: how light each dot is ("5" as light as the colour the game gives it)
TONES = {"9": 255, "7": 228, "5": 200, "P": 172, "3": 124, "0": 44}
LEAF = [
    ["...77.", "..755.", ".7553.", ".553..", "3....."],
    ["..775.", ".75553", "3553.."],
    [".75553", "3....."],
    ["75....", ".755..", "..5553", "...33."],
    [".77...", ".557..", ".3557.", "..355.", ".....3"],
    ["..7..", ".75..", ".755.", ".553.", "..3..", "..3.."],
    [".7.", ".5.", ".5.", ".3.", ".3."],
    ["....75", "..755.", "3555..", ".33..."],
]
CROSS = [
    ["5"],
    [".5.", "575", ".5."],
    ["..5..", "..7..", "57975", "..7..", "..5.."],
    ["...5...", "...7...", "...9...", "5799975", "...9...", "...7...", "...5..."],
    ["...5...", "...7...", "...9...", "5799975", "...9...", "...7...", "...5..."],
    ["..5..", "..7..", "57975", "..7..", "..5.."],
    [".5.", "575", ".5."],
    ["5"],
]
GRAIN = [
    ["5"],
    ["75", "55"],
    [".5.", "597", ".5."],
    [".55.", "5975", "5775", ".55."],
    [".55.", "5975", "5775", ".55."],
    [".5.", "597", ".5."],
    ["75", "55"],
    ["5"],
]
SPARK = [
    ["..7..", "..9..", "79997", "..9..", "..7.."],
    ["..7..", ".797.", "79997", ".797.", "..7.."],
    [".7.", "797", ".7."],
    [".7..", "797.", ".795", "..5."],
    [".7.", "795", ".5."],
    ["75", "5."],
    ["7"],
    ["5"],
]


def plus(arm):
    """So many dots from the middle to the end of each arm, three wide, a dark line round it."""
    n = 2 * arm + 3
    on = {(x, y) for x in range(n) for y in range(n) if min(abs(x - arm - 1), abs(y - arm - 1)) <= 1 and max(abs(x - arm - 1), abs(y - arm - 1)) <= arm}
    near = {(x + a, y + b) for x, y in on for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))} - on
    return ["".join("." if (x, y) not in on | near else "0" if (x, y) in near else "9" if min(abs(x - arm - 1), abs(y - arm - 1)) == 0 and max(abs(x - arm - 1), abs(y - arm - 1)) < arm
            else "5" for x in range(n)) for y in range(n)]


PLUS = [plus(a) for a in (2, 4, 6, 6, 6, 5, 3, 2)]


FLY_FAR = ["...3...", "...5...", "..393..", "3599953", "..393..", "...5...", "...3..."]
FLY = [["7"], [".3.", "393", ".3."], ["..3..", ".353.", "35953", ".353.", "..3.."], FLY_FAR, FLY_FAR, ["..3..", ".353.", "35953", ".353.", "..3.."], [".3.", "393", ".3."], ["7"]]
MOTE = [["5"], ["53"], ["5"], ["3", "5"], ["5"], ["35"], ["7"], ["5", "3"]]
ASH = [
    [".55.", "5533", ".3.."],
    ["555.", ".553"],
    ["55553"],
    ["..55", "553."],
    [".55.", "3553", "..3."],
    ["553", ".55", "..3"],
    [".5.", "55.", ".53", "..3"],
    ["55.", "553", ".33"],
]


# What breaks off and flies, over and over itself: a lump, a splinter, a stone. Light on the side that is up, whichever that is by now.
CHIP = [
    [".77.", "7553", ".533"],
    ["77.", "755", "533", ".3."],
    [".75.", "7553", "3330"],
    [".7.", "755", "553", "330"],
    ["775.", "5553", ".330"],
    [".77", "755", "533", "30."],
    ["7755", "5530"],
    ["77.", "553", "533", ".0."],
]
SPLINTER = [["75", "53"], ["753"], [".7", "53"], ["7", "5", "3"], ["75", "30"], ["553"], ["7.", "53"], ["75", ".3"]]
LUMP = [
    [".777..", "755553", "555330", ".3300."],
    [".77..", "75553", "75533", "55330", ".330."],
    ["..77.", ".7555", "75553", "55330", ".300."],
    [".777.", "75553", "55533", ".5330", "..00."],
    [".7775.", "755533", "553330", "..300."],
    ["..77.", "77553", "75533", "55330", ".00.."],
    [".77.", "7553", "7553", "5533", "5330", ".30."],
    [".777.", "77553", "75533", ".5330", "..30."],
]
# What breaks off light: a shard that is bright as it leaves and burns down.
EMBER = [
    ["..7..", ".797.", "79997", ".797.", "..7.."],
    [".77.", "7997", "7997", ".77."],
    [".7.", "797", "797", ".7."],
    [".7.", "797", ".7."],
    ["77", "97"],
    ["7", "7"],
    ["5"],
    ["3"],
]
GLEED = [["797", "797"], [".7", "97", "7."], ["97", "7."], ["77"], ["7", "5"], ["5"], ["5"], ["3"]]
STREAK = [
    ["....7", "..797", ".797.", "797..", "7...."],
    ["...7", ".797", "797.", "7..."],
    ["..7", "797", "7.."],
    [".79", "97."],
    ["97"],
    ["75"],
    ["5"],
    ["3"],
]


def puff(k, big, worn, seed):
    """Dust at eighth `k` of its life, up to `big` dots wide: balls that part as it grows, light from the upper left, and from `worn` on holes in it."""
    t = k / (FRAMES - 1)
    wide = big * (0.45 + 0.55 * math.sqrt(t))
    balls = []
    for i in range(5):
        a = math.tau * (i / 5 + chance(seed + i) * 0.12)
        r = wide * (0.24 + 0.08 * chance(seed + 7 + i))
        far = (wide / 2 - r) * (0.75 + 0.25 * chance(seed + 13 + i))
        balls.append((BIT_CELL / 2 + math.cos(a) * far, BIT_CELL / 2 + math.sin(a) * far * 0.85, r))
    im = blank(BIT_CELL, BIT_CELL)
    for y in range(BIT_CELL):
        for x in range(BIT_CELL):
            best = None
            for cx, cy, r in balls:
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                if dx * dx + dy * dy <= r * r and (best is None or r * r - dx * dx - dy * dy > best[0]):
                    best = (r * r - dx * dx - dy * dy, 0.35 * (dx + dy) / r + 0.8 * (x + y + 1 - BIT_CELL) / wide)
            if best is None:
                continue
            edge = best[0] / (wide * wide / 16)
            if t > worn and edge < (t - worn) / (1 - worn) * 1.3 and chance(x // 2 * 7 + y // 2 * 131 + seed) < 0.35 + 0.6 * (t - worn) / (1 - worn):
                continue
            im.putpixel((x, y), (TONES["7" if best[1] < -0.55 else "5" if best[1] < 0.5 else "P"],) * 3 + (255,))
    return im


def bit(rows):
    im = blank(BIT_CELL, BIT_CELL)
    left, top = (BIT_CELL - len(rows[0])) // 2, (BIT_CELL - len(rows)) // 2
    for y, r in enumerate(rows):
        assert len(r) == len(rows[0]), r
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((left + x, top + y), (TONES[ch],) * 3 + (255,))
    return im


def blown(k, long, wide):
    """A leaf the wind drives, at eighth `k` of its roll: half so `long`, half so `wide` (dots). It turns over once: its back is dull, its edge thin."""
    im, m = blank(BIT_CELL, BIT_CELL), BIT_CELL / 2
    roll, turn = math.tau * (k + 0.5) / FRAMES, 0.5 + 0.75 * math.sin(math.tau * k / FRAMES)
    c, s, flat = math.cos(turn), math.sin(turn), max(abs(math.cos(roll)), 0.3)
    back = math.cos(roll) < 0
    for y in range(BIT_CELL):
        for x in range(BIT_CELL):
            dx, dy = x + 0.5 - m, y + 0.5 - m
            u = (dx * c + dy * s) / long
            v = (-dx * s + dy * c) / wide + 0.35 * (u * u - 0.3) * math.sin(roll)    # it is bent
            half = (1 - abs(u) ** 1.8) * flat if abs(u) < 1 else 0
            if abs(v) >= half:
                if -1.5 < u < -0.7 and abs(v) * wide < 0.55:
                    im.putpixel((x, y), (TONES["3"],) * 3 + (255,))
                continue
            rib = flat > 0.5 and abs(v) * wide < 0.5 and u < 0.7
            ch = "P" if rib and not back else "3" if v > half - 0.9 / wide and half * wide > 1.2 else "P" if back else "7" if v < 0 else "5"
            im.putpixel((x, y), (TONES[ch],) * 3 + (255,))
    return im


# ---- the nine lamps of a prayer: eight dots from one to the next, so none is wider than seven
CUP = ["kmmmmmk", "konnnnk", "kommnnk", ".komnk.", "..kkk.."]
CUP_LIT = {"k": INK, "o": (236, 178, 84), "m": (190, 126, 52), "n": (126, 78, 34)}
CUP_OUT = {"k": INK, "o": (74, 64, 62), "m": (58, 48, 48), "n": (40, 33, 35)}


def cup(pal):
    im, foot = blank(FIRE_CELL, FIRE_CELL), FIRE_CELL // 2 + FOOT
    for y, r in enumerate(CUP):
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((FIRE_CELL // 2 - 3 + x, foot - len(CUP) + 1 + y), pal[ch] + (255,))
    return im


def small(k, tall, wide, tones):
    """{(x, y): colour} of a flame `tall` dots high and about `wide` wide, its foot on the cell's: a drop that leans."""
    t, foot, mid, on = k / FRAMES * math.tau, FIRE_CELL // 2 + FOOT, FIRE_CELL // 2, {}
    high = tall * (1 + 0.1 * math.sin(t) + 0.06 * math.sin(2 * t + 1))
    for y in range(int(foot - high), foot + 1):
        u = (foot - y) / high
        half = wide / 2 * (math.sqrt(max(0.0, 1 - ((0.3 - u) / 0.38) ** 2)) if u < 0.3 else max(0.0, 1 - (u - 0.3) / 0.7) ** 0.8)
        c = mid + 1.3 * u * u * math.sin(t + 0.7)
        for x in range(mid - 5, mid + 6):
            d = abs(x - c) / max(half, 0.01)
            if d <= 1.0 or abs(x - c) <= 0.5:
                on[(x, y)] = tones[0 if d < 0.45 and u < 0.5 else 1 if d < 0.8 and u < 0.78 else 2]
    return on


def smoke(k, on, tone, thin=1.0):
    """A thread that rises from the wick and parts."""
    foot, mid = FIRE_CELL // 2 + FOOT, FIRE_CELL // 2
    for j in range(15):
        f = (j / 15 + k / FRAMES) % 1.0
        x, y = mid + (0.6 + 2.2 * f) * math.sin(f * 7.0 - k / FRAMES * math.tau), foot - 2 - 17 * f
        if f < 0.72 * thin or (j + k) % 2 == 0 and f < 0.95 * thin:
            on.setdefault((round(x), round(y)), tone)
    return on


def asked(k):
    """The wick of the one whose turn it is: it glows, swells, and sends up sparks."""
    foot, mid, on = FIRE_CELL // 2 + FOOT, FIRE_CELL // 2, {}
    much = 0.5 - 0.5 * math.cos(k / FRAMES * math.tau)
    r = 1.3 + 1.5 * much
    for y in range(-4, 1):
        for x in range(-4, 5):
            d = math.hypot(x, (y + 1.5) * 1.1) / r
            if d <= 1:
                on[(mid + x, foot + y)] = FIRE[1 if d < 0.45 else 2 if d < 0.85 else 3]
    for j in range(3):
        f = (k / FRAMES + j / 3) % 1.0
        on.setdefault((mid + round(2.6 * math.sin(f * 4 + j * 2.1)), foot - 4 - round(11 * f)), FIRE[1 if f < 0.35 else 2 if f < 0.7 else 3])
    return on


LAMP = [
    "....kkkk....",
    "...kmmmmk...",
    "..kmk..kmk..",
    "..km....mk..",
    "...k....k...",
    "...kkkkkk...",
    "..kommnnnk..",
    ".kommmmnnnk.",
    ".kkkkkkkkkk.",
    ".kbbkbbkbbk.",
    ".kbakaakabk.",
    ".kaakyykaak.",
    ".kaykwwkyak.",
    ".kaykwwkyak.",
    ".kaykwwkyak.",
    ".kaakyykaak.",
    ".kbakaakabk.",
    ".kkkkkkkkkk.",
    ".kommmmnnnk.",
    "..kommnnnk..",
    "..kk....kk..",
    "............",
]
LAMP_PAL = {"k": INK, "o": (214, 170, 92), "m": (156, 112, 54), "n": (98, 66, 34), "b": FIRE[3], "a": FIRE[2], "y": FIRE[1], "w": FIRE[0]}


def lamp():
    im = blank(len(LAMP[0]), len(LAMP))
    for y, r in enumerate(LAMP):
        assert len(r) == len(LAMP[0]), r
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x, y), LAMP_PAL[ch] + (255,))
    return im


def sheets():
    return {
        "fire_f01": [[flame(k) for k in range(FRAMES)] + [thrown(k) for k in range(FRAMES)],
                     [pyre(k, PYRE) for k in range(FRAMES)] + [pyre(k, PYRE_SMALL) for k in range(FRAMES)],
                     [hearth(k) for k in range(FRAMES)] + [candle(k) for k in range(FRAMES)],
                     [shown(small(k, 11, 5.4, CANDLE)) for k in range(FRAMES)] + [shown(asked(k)) for k in range(FRAMES)],
                     [shown(smoke(k, small(k, (6, 3, 7, 4, 2, 6, 3, 5)[k], 4.4, FIRE[2:]), SMOKE, 0.7)) for k in range(FRAMES)] + [shown(smoke(k, {}, SMOKE)) for k in range(FRAMES)],
                     [cup(CUP_LIT), cup(CUP_OUT)] + [blank(FIRE_CELL, FIRE_CELL)] * 14],
        "star_f01": [[lined(star(r, ROSE, STAR_CELL), STAR_CELL, STAR_CELL) for r in RAYS]],
        "call_f01": [[call(k) for k in range(FRAMES)]],
        "bits_f01": [[bit(r) for r in rows] for rows in (LEAF, CROSS, GRAIN, SPARK, PLUS, FLY, MOTE, ASH)]
                    + [[puff(k, 11, 0.45, 3) for k in range(FRAMES)]]
                    + [[bit(r) for r in rows] for rows in (CHIP, SPLINTER, LUMP, EMBER, GLEED, STREAK)]
                    + [[blown(k, 5.0, 2.9) for k in range(FRAMES)], [blown(k, 3.9, 2.3) for k in range(FRAMES)]],
        "lamp_f01": [[lamp()]],
    }
