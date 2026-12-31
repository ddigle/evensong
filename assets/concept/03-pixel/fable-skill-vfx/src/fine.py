# 새 구도(MapCam.dotted)에서 스킬의 위 그림: 옛 줄의 한 px이 네 도트라, 같은 칸과 같은 장 수로 네 배 잘게 다시 그린다.
# 원본은 이 파일의 규칙뿐이다(생성 0회). 출력: ../<이름>_fine_f01.png (--copy: game/art/fable/skills/vfx/에도)
#   crush, sweep, heavy   칼과 낫과 곡괭이의 자취: 바깥 날만 희고 안쪽은 결로 흩어진다(테가 없다. 옛 초승달은 앞의 적을 덮었다)
#   heal                  몸의 양옆으로 오르는 작은 십자 (옛 넷은 얼굴 앞에서 겹쳐 "#"로 보였다)
#   shield_break, daze    깨지는 방패의 조각, 머리에서 튀는 별
"""The skills' pictures over the ground at four dots to a px: by the cells and frames of SkillVfx.SHEETS."""
import math
import os
import shutil
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..")
GAME = os.path.join(HERE, "../../../../../game/art/fable/skills/vfx")
DOTS = 4
CELLS = {"crush": (6, 64, 64), "sweep": (6, 64, 64), "heavy": (6, 62, 62), "heal": (6, 32, 36), "shield_break": (6, 44, 44), "daze": (6, 36, 32)}
CREAM, GOLD, AMBER, RUST = (255, 250, 226), (252, 216, 118), (222, 160, 62), (150, 92, 36)
MILK, SAGE, MOSS, FERN = (250, 252, 238), (206, 226, 164), (140, 180, 92), (78, 122, 52)
STEEL = [(248, 250, 252), (196, 206, 216), (140, 152, 166)]
STONE = [(178, 170, 162), (134, 126, 120), (92, 84, 80), (52, 46, 46)]
VIOLET = [(250, 240, 255), (206, 176, 250), (150, 112, 214), (92, 62, 146)]


def chance(*of):
    h = 2166136261
    for n in of:
        h = ((h ^ (int(n) & 0xffffffff)) * 16777619) & 0xffffffff
        h ^= h >> 13
    return ((h * 2654435761) & 0xffffffff) / 2 ** 32


class Cell:
    def __init__(self, name):
        _, w, h = CELLS[name]
        self.im = Image.new("RGBA", (w * DOTS, h * DOTS), (0, 0, 0, 0))
        self.mid = (w * DOTS / 2 - 0.5, h * DOTS / 2 - 0.5)

    def dot(self, x, y, c):
        """From the middle of the cell."""
        x, y = math.floor(self.mid[0] + x + 0.5), math.floor(self.mid[1] + y + 0.5)
        if 0 <= x < self.im.width and 0 <= y < self.im.height:
            self.im.putpixel((x, y), c + (255,))

    def rows(self, x, y, rows, pal):
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch != ".":
                    self.dot(x + i - (len(r) - 1) / 2, y + j - (len(rows) - 1) / 2, pal[ch])


def band(cell, far, thick, start, end, tail, head, tones, seed=0, core=2.4):
    """A blade's way from `start` to `end` (degrees, down is over 0), of which it shows from `tail` to `head` (0 .. 1): bright along the outer edge and where it is
    newest, streaks inward that thin out behind it."""
    a0, a1 = math.radians(start), math.radians(end)
    w, h = cell.im.size
    for y in range(h):
        for x in range(w):
            dx, dy = x - cell.mid[0], y - cell.mid[1]
            r = math.hypot(dx, dy)
            if r > far or r < far - thick - 1:
                continue
            on = (math.atan2(dy, dx) - a0) / (a1 - a0)
            if not tail <= on <= head:
                continue
            u = (on - tail) / max(head - tail, 1e-6)
            wide = thick * u ** 0.75 * min(1.0, (1 - u) * (a1 - a0) * (head - tail) * far / 16) ** 0.5 + 1.2
            deep = far - r
            if deep > wide:
                continue
            lane = int(deep / 2)
            if deep < core * (0.45 + 0.55 * u):
                tone = 0 if u > 0.3 else 1
            elif deep < wide * 0.42:
                tone = 0 if u > 0.82 and deep < wide * 0.3 else 1
            else:
                if u < 0.25 + 0.65 * chance(lane, seed) * (deep / wide):
                    continue    # this streak has not come so far back
                tone = 2 if lane % 3 else 1
            cell.dot(dx, dy, tones[tone])


def sparks(cell, n, near, far, start, end, tones, seed, long=5):
    """Short lines that fly off outward, each along its own way."""
    for i in range(n):
        a = math.radians(start + (end - start) * (i + chance(i, seed)) / n)
        r = near + (far - near) * chance(i, seed, 1)
        m = max(1, round(long * (0.4 + 0.6 * chance(i, seed, 2))))
        for k in range(m):
            cell.dot(math.cos(a) * (r + k), math.sin(a) * (r + k), tones[min(len(tones) - 1, 0 if k == m - 1 else 1 + (k < m // 2))])


def crush(f):
    c = Cell("crush")
    tones = [CREAM, GOLD, AMBER]
    way = [(0.0, 0.42), (0.0, 1.0), (0.38, 1.0), (0.74, 1.0)]
    if f < 4:
        band(c, 106, (20, 25, 19, 11)[f], -58, 56, *way[f], tones, 3)
    if f in (1, 2, 3, 4):
        sparks(c, (5, 9, 9, 6)[f - 1], 94 - 3 * f, 99 + 3 * f, 0 if f < 3 else -20, 58, tones if f < 4 else [GOLD, AMBER, RUST], 11, (6, 7, 5, 3)[f - 1])
    if f == 5:
        sparks(c, 4, 108, 118, -10, 60, [AMBER, RUST, RUST], 11, 2)
    return c.im


LEAF = [["..gg", ".gmg", "gmf.", "f..."], ["gg..", "gmgg", ".fmf"], [".g.", "gmg", "gmf", ".f."], ["ggmg", ".fmf"]]


def sweep(f):
    c = Cell("sweep")
    tones = [MILK, SAGE, MOSS]
    way = [(0.0, 0.3), (0.0, 0.72), (0.12, 1.0), (0.55, 1.0), (0.84, 1.0)]
    if f < 5:
        band(c, 104, (13, 19, 20, 14, 8)[f], -118, 118, *way[f], tones, 7, 2.0)
    for i in range(12):
        at = i / 12
        born = 0 if at < 0.3 else 1 if at < 0.7 else 2
        age = f - born
        if age < 0 or age > 4 or (age == 4 and i % 2):
            continue
        a = math.radians(-112 + 224 * at + 9 * chance(i, 5) + 5 * age)
        r = 78 + 12 * chance(i, 6) + 6 * age - 0.8 * age * age
        c.rows(math.cos(a) * r, math.sin(a) * r, LEAF[(i + age) % 4], {"g": MOSS, "m": SAGE if i % 3 else MOSS, "f": FERN})
    return c.im


ROCKS = [[".lll..", "llmmm.", "lmmmdd", "mmmddk", ".mddk.", "..kk.."], ["..ll..", ".lmmd.", "llmmdd", "lmmddk", ".ddkk."], [".lm.", "lmmd", "mddk", ".kk."], ["lmm", "mdd", ".dk"],
    ["..lll...", ".lllmmd.", "llmmmmdd", "lmmmmddk", "mmmdddk.", ".mddkkk.", "..kk...."]]
ROCK_PAL = {"l": STONE[0], "m": STONE[1], "d": STONE[2], "k": STONE[3]}
LANDS = 60    # where it comes down, dots along the aim (SkillVfx.GROUND: 15 px)


def ray(c, cx, cy, a, near, far, wide, tones):
    """One ray of a flash, thick near its root and a point at its end; hottest inside."""
    ca, sa = math.cos(a), math.sin(a)
    for y in range(-int(far) - 2, int(far) + 3):
        for x in range(-int(far) - 2, int(far) + 3):
            along, off = x * ca + y * sa, abs(-x * sa + y * ca)
            if not near <= along <= far:
                continue
            half = wide * (1 - (along - near) / max(far - near, 1)) ** 0.8 + 0.35
            if off <= half:
                heat = off / half * 0.6 + (along - near) / max(far - near, 1) * 0.75
                c.dot(cx + x, cy + y, tones[0 if heat < 0.42 else 1 if heat < 0.82 else 2])


def heavy(f):
    c = Cell("heavy")
    if f == 0:
        band(c, 78, 12, -82, 2, 0.0, 1.0, STEEL, 5, 2.0)
        return c.im
    fire = [CREAM, GOLD, (240, 140, 48)]
    if f in (1, 2, 3):
        near, far, wide = [(0, 34, 7.5), (7, 40, 4.0), (20, 42, 1.8)][f - 1]
        for i in range(4):
            ray(c, LANDS, 0, math.pi / 2 * i, near, far, wide, fire)
            ray(c, LANDS, 0, math.pi / 2 * i + math.pi / 4, near * 0.9, far * 0.58, wide * 0.7, fire)
    for i in range(11):
        a = math.tau * (i + 0.5 * chance(i, 21)) / 11
        t = f / 5
        r = (12 + 40 * (1 - (1 - t) ** 2)) * (0.7 + 0.5 * chance(i, 22))
        if f < 5 or i % 2 == 0:
            c.rows(LANDS + math.cos(a) * r, math.sin(a) * r, ROCKS[(4 if i % 4 == 0 else (i + f) % 4) if f < 4 else (i + f) % 4 if i % 3 else 3], ROCK_PAL)
    if f in (2, 3, 4):
        for i in range(9):
            a = math.tau * (i + chance(i, 31)) / 9
            r = (24, 38, 46)[f - 2] * (0.75 + 0.5 * chance(i, 32))
            for k in range((5, 3, 1)[f - 2]):
                c.dot(LANDS + math.cos(a) * (r + k), math.sin(a) * (r + k), fire[min(2, (f - 2) + (k == 0))])
    return c.im


def cross(c, x, y, arm, tones):
    """A cross as thick as a sign is, cream with a golden edge: thin ones were a glitter, not a cure. The smallest are thin."""
    for b in range(-arm, arm + 1):
        for a in range(-arm, arm + 1):
            near, far = min(abs(a), abs(b)), max(abs(a), abs(b))
            if near > (1 if arm > 2 else 0):
                continue
            c.dot(x + a, y + b, tones[2] if near and far == arm else tones[1] if near and far > 1 or far == arm else tones[0])


# where each rises (dots from the body's middle), when it is born (frames), how large
CROSSES = [(-34, 22, 0, 6), (37, 10, 0, 7), (-44, -6, 1, 5), (30, -22, 1, 5), (-27, -30, 2, 6), (45, -8, 2, 4), (-38, 34, 2, 4), (24, 34, 1, 4)]


def heal(f):
    c = Cell("heal")
    for i, (x, y, born, arm) in enumerate(CROSSES):
        age = f - born
        if not 0 <= age <= 3:
            continue
        big = max(1, round(arm * (0.6, 1.0, 0.85, 0.4)[age]))
        cross(c, x + round(1.5 * math.sin(age + i)), y - 7 * age, big, [CREAM, GOLD, AMBER])
        if age > 0:
            c.dot(x, y - 7 * age + big + 5, AMBER)
            if age < 3:
                c.dot(x, y - 7 * age + big + 8, RUST)
    return c.im


SHARDS = [["...a", "..ab", ".abc", "bbc.", "c..."], ["aab", ".bc", "..c"], [".a.", "abb", "bbc", ".c."], ["ab..", ".bbc", "..cd"], ["a.", "bb", "bc", ".d"]]


def shield_break(f):
    c = Cell("shield_break")
    pal = {"a": VIOLET[0], "b": VIOLET[1], "c": VIOLET[2], "d": VIOLET[3]}
    if f < 2:    # the round of it, cracked and then in pieces
        far = 40 + 5 * f
        for y in range(-52, 53):
            for x in range(-52, 53):
                r = math.hypot(x, y)
                a = math.atan2(y, x)
                part = int((a + math.pi) / math.tau * 12 + 0.35 * chance(int(r / 9), 41))
                gap = abs(((a + math.pi) / math.tau * 12 + 0.35 * chance(int(r / 9), 41)) % 1 - 0.5) > 0.5 - (0.05 + 0.16 * f)
                if abs(r - far) < 2.6 - 0.8 * f and not gap:
                    c.dot(x, y, VIOLET[0 if r > far else 1])
                elif f == 0 and r < far and gap and r > 8 and chance(int(r / 4), part, 43) < 0.7:
                    c.dot(x, y, VIOLET[1 if r > 22 else 0])
    for i in range(16):
        a = math.tau * (i + 0.6 * chance(i, 44)) / 16
        t = f / 5
        r = 30 + 48 * (1 - (1 - t) ** 2) * (0.6 + 0.5 * chance(i, 45))
        if f and (f < 4 or i % 2) and (f < 5 or i % 4 == 1):
            x, y = math.cos(a) * r, math.sin(a) * r + 20 * t * t
            if f < 4:
                c.rows(x, y, SHARDS[(i + f) % 5], pal)
            else:
                c.rows(x, y, ["bc", ".d"] if f == 4 else ["c"], pal)
    return c.im


STAR = [
    ["....a....", "....a....", "...aba...", "aaabbbaaa", ".abbbbba.", "..abbba..", "..abbba..", ".aba.aba.", ".a.....a."],
    ["...a...", "...a...", "aaabaaa", ".abbba.", ".abbba.", ".aa.aa."],
    ["..a..", ".aba.", "aabaa", ".a.a."],
    [".a.", "aba", ".a."],
]
STAR_PAL = {"a": GOLD, "b": CREAM}


def edged(c):
    """One dark dot round what is small and stands before anything."""
    im = c.im
    was = im.copy()
    for y in range(im.height):
        for x in range(im.width):
            if was.getpixel((x, y))[3] == 0 and any(0 <= x + a < im.width and 0 <= y + b < im.height and was.getpixel((x + a, y + b))[3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                im.putpixel((x, y), (66, 36, 24, 255))
    return im


def daze(f):
    c = Cell("daze")
    for i in range(6):
        a = math.radians(-168 + 156 * i / 5 + 6 * chance(i, 51))
        r = (10, 26, 38, 46, 51, 54)[f] * (0.85 + 0.25 * chance(i, 52))
        big = [1, 0, 0, 1, 2, 3][f] if i % 2 == 0 else [2, 1, 1, 2, 3, 3][f]
        if f == 5 and i % 2:
            continue
        c.rows(math.cos(a) * r, math.sin(a) * r * 0.8 + 10 + 2.2 * f * f * 0.4, STAR[big], STAR_PAL)
    return edged(c)


def main():
    for name, (n, w, h) in CELLS.items():
        out = Image.new("RGBA", (n * w * DOTS, h * DOTS), (0, 0, 0, 0))
        for f in range(n):
            out.paste(globals()[name](f), (f * w * DOTS, 0))
        path = os.path.join(OUT, name + "_fine_f01.png")
        out.save(path)
        if "--copy" in sys.argv:
            shutil.copyfile(path, os.path.join(GAME, name + "_fine_f01.png"))
        print(name, out.size)


main()
