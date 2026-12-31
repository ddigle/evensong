"""구도 "마"의 물약이 깨지는 모습 (네 배로 잔 도트). build.py가 부른다.

그 구도는 땅을 30도로 내려다보므로 원이 반으로 눕는다: 반경 24 px(Config.THROW_SPLASH_RADIUS_PX) = 가로 96, 세로 48도트.
던진 물약의 색은 build.py의 병과 같다. 줄은 Potions.Effect의 차례(회복, 기운, 독)다.
"""
import math
from PIL import Image
W = H = 224                   # 칸
FOOT = 136                    # 땅의 한가운데 (위에서). 게임의 Splash3D.FOOT = (FOOT - H / 2) / 4
FRAMES = 8
INK = (25, 16, 15)
TONES = [
    [(255, 236, 214), (251, 176, 150), (232, 104, 92), (186, 58, 58), (124, 30, 38)],
    [(255, 226, 150), (251, 177, 58), (235, 118, 32), (190, 82, 18), (124, 46, 12)],
    [(244, 236, 140), (222, 204, 66), (190, 172, 36), (134, 128, 28), (84, 84, 24)],
]
GLASS = [(240, 248, 250), (176, 200, 208), (108, 134, 146)]
SIGNS = [
    ("plus", [(255, 250, 228), (255, 226, 130), (226, 166, 52)]),
    ("up", [(255, 246, 200), (255, 214, 92), (214, 140, 34)]),
    ("skull", [(250, 246, 226), (222, 208, 176), (150, 130, 104)]),
]
SHAPES = {
    "plus": ["....99999....", "....97775....", "....97775....", "....97775....", "9999977779999", "9777777777775", "9777777777775", "9777777777775", "9555577755555", "....97775....", "....97775....", "....97775....", "....55555...."],
    "up": ["......9......", ".....997.....", "....99775....", "...9977755...", "..997777555..", ".99777777555.", "9977777777555", "....99755....", "....99755....", "....99755....", "....95555...."],
    "skull": ["...9999999...", "..999777775..", ".99777777775.", ".97777777775.", ".97..777..75.", ".9...777...5.", ".97..7.7..75.", ".977775777755", "..5777777755.", "...97575755..", "...95.5.55...", "...95.5.5...."],
}
SHAPES["skull"][7] = ".97777577775."


def rnd(n):
    return math.modf(abs(math.sin(n * 12.9898 + 4.1) * 43758.5453))[0]


class Sheet:
    def __init__(self, w=W, h=H):
        self.on, self.w, self.h = {}, w, h

    def dot(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.on[(x, y)] = c

    def blob(self, on, ink=INK):
        """The dots `on`, over all that is there, with a dark line round them."""
        if ink:
            for (x, y) in on:
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if q not in on:
                        self.dot(q[0], q[1], ink)
        for (x, y), c in on.items():
            self.dot(x, y, c)


def ball(x, y, r, t, tall=1.0):
    """A round drop, its light from above and the left."""
    on = {}
    for j in range(int(y - r * tall - 1), int(y + r * tall + 2)):
        for i in range(int(x - r - 1), int(x + r + 2)):
            u, v = (i + 0.5 - x) / r, (j + 0.5 - y) / (r * tall)
            if u * u + v * v <= 1.0:
                k = u * 0.6 + v * 0.8
                on[(i, j)] = t[0] if (u + 0.35) ** 2 + (v + 0.4) ** 2 < 0.10 and r > 2.2 else t[1] if k < -0.35 else t[2] if k < 0.35 else t[3]
    return on


def jet(x, y, dx, high, wide, t):
    """A tongue of liquid from (x, y) that bends over by dx, thins, and lets a drop go. Its foot is as wide as a wave: it comes out of the ring."""
    on = {}
    n = max(int(high * 1.5), 1)
    for j in range(n + 1):
        u = j / n
        w = wide * (1.5 * (1 - u) ** 4 + 0.62 * (1 - u) + 0.20)
        cx, cy = x + dx * u ** 1.9, y - high * (1.18 * u - 0.18 * u * u)
        for i in range(math.floor(cx - w), math.ceil(cx + w) + 1):
            d = (i + 0.5 - cx) / w
            if abs(d) <= 1.0:
                on[(i, round(cy))] = t[1] if d < -0.5 else t[2] if d < 0.45 else t[3]
    on.update(ball(x + dx, y - high, wide * 0.32 + 1.1, t, 1.25))
    return on


def ring(f, outer, inner, t, seed, speck=None):
    """The liquid on the ground: a lying ring with a lively edge."""
    on = {}
    for j in range(-54, 55):
        for i in range(-108, 109):
            a = math.atan2(j * 2.0, i)
            r = math.hypot(i + 0.5, (j + 0.5) * 2.0)
            lump = 1.0 + 0.05 * math.sin(a * 7 + seed) + 0.05 * math.sin(a * 11 + seed * 2.3) + 0.03 * math.sin(a * 17 + seed * 0.7)
            o, n = outer * lump, inner * (1.0 + 0.10 * math.sin(a * 6 + seed * 1.7) + 0.06 * math.sin(a * 13 + seed))
            if n <= r <= o:
                on[(W // 2 + i, FOOT + j)] = (a, r, n, o)
    out = {}
    for (x, y), (a, r, n, o) in on.items():
        above, below = (x, y - 1) not in on or (x, y - 2) not in on, (x, y + 1) not in on or (x, y + 2) not in on
        c = t[1] if above else t[3] if below else t[2]
        if not above and not below and (x * 5 + y * 11) % 43 == 0:
            c = t[1]
        if speck and c == t[2] and (x * 7 + y * 13) % 61 < 2:
            c = speck
        out[(x, y)] = c
    return out


def sign(sheet, which, x, y, size=1.0):
    name, tones = SIGNS[which]
    rows = SHAPES[name]
    on = {}
    for j, r in enumerate(rows):
        for i, ch in enumerate(r):
            if ch != ".":
                on[(round(x) + i - len(r) // 2, round(y) + j - len(rows) // 2)] = tones[{"9": 0, "7": 1, "5": 2}[ch]]
    sheet.blob(on)
    if name == "skull":     # the eyes are dark
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                q = (round(x) + i - len(r) // 2, round(y) + j - len(rows) // 2)
                if ch == "." and q not in on and 2 < j < 10 and 1 < i < len(r) - 2:
                    sheet.dot(q[0], q[1], INK)


def splash(which, f):
    s, t, u, m = Sheet(), TONES[which], f / (FRAMES - 1), W // 2
    out = 1 - (1 - min(u * 1.25, 1.0)) ** 2.4      # how far it has gone
    late = max(0.0, (u - 0.45) / 0.55)
    if which:
        o, n = 18 + 78 * out, (0 if f < 2 else (18 + 78 * out) * (0.42 + 0.50 * u))
        wet = ring(f, o, n, t, 2.0 + which, (176, 80, 20) if which == 2 else None) if f < FRAMES - 1 else {}
    else:
        for i in range(300):                        # a ring of light runs out over the ground, and thins
            a = i / 300 * math.tau
            r = 14 + 82 * out
            wide = (5, 5, 4, 3, 2, 2, 1, 0)[f]
            for q in range(wide):
                if u > 0.6 and math.sin(a * 9 + 1) < (u - 0.6) * 3.5 - 0.6:
                    continue
                x, y = m + math.cos(a) * (r - q), FOOT + math.sin(a) * (r - q) / 2
                s.dot(round(x), round(y), SIGNS[0][1][0 if q == 0 and u < 0.6 else 1 if q < 3 and u < 0.8 else 2])
    parts = []                                      # (how near, what draws it)
    if which:
        count = 11
        for i in range(count):
            a = (i + 0.8 * rnd(i + which * 20)) / count * math.tau
            r = 8 + 68 * out
            tall = (0.35 + 0.85 * rnd(i + 7 + which)) * (24, 42, 44, 33, 18, 7, 0, 0)[f]
            x, y = m + math.cos(a) * r, FOOT + math.sin(a) * r / 2
            if tall > 4:
                parts.append((math.sin(a), jet(x, y, math.cos(a) * (tall * 0.7 + 4), tall, (4.4, 5.0, 4.6, 4.0, 3.2, 2.6, 0, 0)[f] * (0.75 + 0.5 * rnd(i + 3)), t)))
        parts.sort(key=lambda p: p[0])
        far = {}
        for k, on in parts:
            if k < 0:
                far.update(on)
        for q, c in wet.items():                    # the far tongues stand behind the ring's near side, the near ones before it: one body, one line round it
            if q not in far or q[1] > FOOT:
                far[q] = c
        for k, on in parts:
            if k >= 0:
                far.update(on)
        s.blob(far)
        parts = []
    n = 15 if which else 17
    for i in range(n):                              # the drops: up and out, and down again
        a = (i + 0.6 * rnd(i + 40)) / n * math.tau
        r = (18 + 76 * out) * (0.72 + 0.34 * rnd(i + 11))
        up = (78 if which else 62) * (0.55 + 0.7 * rnd(i + 23))
        b = min(u * 1.12, 1.0)
        z = 4 * up * b * (1 - b) + 4 * (1 - b)
        size = (4.6 if not which else 3.5) * (0.7 + 0.6 * rnd(i + 31)) * (1.0 - 0.55 * late)
        if f and size > 1.0 and not (f == FRAMES - 1 and i % 2):
            parts.append((math.sin(a), ball(m + math.cos(a) * r, FOOT + math.sin(a) * r / 2 - z, size, t)))
    parts.sort(key=lambda p: p[0])
    for _, on in parts:
        s.blob(on)
    for i in range(8):                              # the glass
        a = (i + 0.5 * rnd(i + 61)) / 8 * math.tau
        b = u * 1.5
        if not 0 < b < 1:
            continue
        r = 74 * b * (0.6 + 0.5 * rnd(i + 71))
        x, y = m + math.cos(a) * r, FOOT + math.sin(a) * r / 2 - 4 * (34 + 26 * rnd(i + 5)) * b * (1 - b) - 6
        turn = rnd(i) * 6 + b * 9
        c, q = math.cos(turn), math.sin(turn)
        on = {}
        for jj in range(-5, 6):
            for ii in range(-5, 6):
                p, v = ii * c + jj * q, -ii * q + jj * c
                if -3.4 <= p <= 4.2 and abs(v) <= (4.2 - p) * 0.36:
                    on[(round(x) + ii, round(y) + jj)] = GLASS[0 if v < -0.4 else 1 if v < 0.8 else 2]
        s.blob(on)
    if f < 2:                                       # the moment it breaks
        ray = (22, 14)[f]
        for j in range(-ray, ray + 1):
            for i in range(-ray, ray + 1):
                a, b = abs(i), abs(j)
                if min(a, b) * (2.6 + 3.4 * max(a, b) / ray) + max(a, b) <= ray:
                    s.dot(m + i, FOOT - 10 + j, (255, 252, 236) if a + b < ray * 0.5 else SIGNS[0][1][0])
    if f >= 2:                                      # what it does, above it
        for i, (sx, sy) in enumerate(((-46, -6), (40, -22), (-4, 20)) if which else ((-52, -4), (46, -20), (-6, 22), (-14, -30), (54, 16))):
            if f == FRAMES - 1 and i in (2, 3):
                continue
            sign(s, which, m + sx * (0.8 + 0.2 * out), FOOT + sy - 20 - 34 * u)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for (x, y), c in s.on.items():
        im.putpixel((x, y), c + (255,))
    return im


def sheets():
    return {"smash_f01": [[splash(e, f) for f in range(FRAMES)] for e in range(3)]}
