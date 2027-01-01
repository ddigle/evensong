# 밤에 이단이 지니는 숯불(Embers3D)의 새 구도판: 사슬에 매단 쇠향로에 숯이 달아오르고 작은 불꽃이 핀다. 원본은 이 파일의 규칙뿐이다(생성 0회).
# 옛 것은 셰이더가 그 자리에서 찍는 다섯 px짜리 잔이라, 새 구도에서는 몸보다 네 배 굵은 네모였다.
# 출력: ../coal_f01.png (--copy: game/art/fable/shots/에도). 한 줄에 여덟 장, 한 장이 24 x 44 도트, 숯의 한가운데가 (11.5, 27.5).
"""The coal a heretic is seen by at night, at four dots to a px: eight pictures in a row."""
import math
import os
import shutil
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../coal_f01.png")
GAME = os.path.join(HERE, "../../../../../game/art/fable/shots/coal_f01.png")
W, H, N, MID = 24, 44, 8, (11.5, 27.5)
IRON, EDGE, LIT, GLINT = (22, 15, 17), (44, 32, 34), (104, 34, 28), (126, 50, 38)
LINK, LINK2 = (126, 113, 105), (90, 76, 72)    # the chains by night: dark ones were not seen, and the bowl hung on nothing
CORE, HOT, RED, DIM = (255, 176, 104), (255, 112, 58), (232, 52, 30), (150, 26, 20)    # what is redder than GLINT shines (embers.gdshader)

LUMPS = ((4.5, 28.6), (8.0, 28.0), (11.8, 29.0), (15.3, 28.2), (18.8, 28.8), (6.4, 25.4), (10.2, 24.9), (13.6, 25.3), (16.9, 25.2), (12.0, 22.4), (8.6, 22.6))


def chance(*of):
    h = 2166136261
    for n in of:
        h = ((h ^ (int(n) & 0xffffffff)) * 16777619) & 0xffffffff
        h ^= h >> 13
    return ((h * 2654435761) & 0xffffffff) / 2 ** 32


def draw(f):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    def dot(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            im.putpixel((int(x), int(y)), c + (255,))

    turn = math.tau * f / N
    # the chains, from a ring to the bowl's brim: every other link catches the light
    for side, foot in ((-1, 3), (1, 20)):
        for k in range(17):
            t = k / 16
            x = 11.5 + side * 0.5 + (foot - 11.5) * t ** 0.8
            dot(math.floor(x + 0.5), 9 + k, (GLINT if k > 11 else LINK) if k % 3 == 1 else LINK2 if k % 3 == 2 else EDGE)
    for x, y in ((10, 6), (11, 5), (12, 5), (13, 6), (13, 7), (12, 8), (11, 8), (10, 7)):
        dot(x, y, LINK if y < 7 else LINK2)
    for x, y, c in ((11, 4, LINK2), (12, 4, LINK), (12, 3, LINK), (12, 2, LINK2), (11, 1, LINK2)):    # the hook it hangs by
        dot(x, y, c)
    # tongues of fire: each leans and stretches on its own
    for i, (x, tall, wide) in enumerate(((6.5, 10, 2.3), (11, 15, 3.2), (16, 11, 2.5))):
        high = tall * (0.72 + 0.28 * math.sin(turn + i * 2.3) + 0.2 * math.sin(2 * turn + i * 4.1))
        for k in range(round(high) + 1):
            u = min(k / max(high, 1), 1.0)
            lean = 1.5 * u * math.sin(turn + i * 1.7 + u * 2.0)
            half = wide * (1 - u) ** 0.7
            for x2 in range(math.floor(x + lean - half + 0.5), math.floor(x + lean + half + 0.5) + 1):
                off = abs(x2 - x - lean) / max(half, 0.6)
                dot(x2, 24 - k, CORE if u < 0.35 and off < 0.5 else HOT if u < 0.62 and off < 0.85 else RED)
    # the heap of coals: lumps, some brighter now, some then
    for y in range(22, 30):
        half = 8.6 * math.sqrt(max(0.0, 1 - ((29.5 - y) / 8.0) ** 2))
        for x in range(math.ceil(11.5 - half), math.floor(11.5 + half) + 1):
            near = sorted((math.hypot(x - lx, (y - ly) * 1.15), i) for i, (lx, ly) in enumerate(LUMPS))
            lx, ly = LUMPS[near[0][1]]
            rim = near[1][0] - near[0][0] < 1.1 and (x - lx) * 0.5 + (y - ly) > 0.55    # dark below each, not all round
            heat = 0.55 + 0.45 * math.sin(turn + math.tau * chance(near[0][1], 3)) - 0.045 * abs(x - 11.5)
            dot(x, y, DIM if rim else RED if heat < 0.3 else HOT if heat < 0.72 or near[0][0] > 1.6 else CORE)
    # the bowl: its brim lit from within, three slits of fire in its side
    for x in range(2, 22):
        dot(x, 29, GLINT if 6 <= x <= 17 and (x + f // 2) % 5 else LIT)
        dot(x, 30, EDGE)
    for y, half in ((31, 8.5), (32, 8.5), (33, 7.5), (34, 6.5), (35, 5.5), (36, 3.5)):
        for x in range(math.ceil(11.5 - half), math.floor(11.5 + half) + 1):
            dot(x, y, EDGE if x <= 11.5 - half + 1.5 else IRON)
    for i, x in enumerate((7, 11, 16)):
        for y in (32, 33):
            dot(x, y, HOT if math.sin(turn + i * 2.0) > 0.2 else RED)
    for x in range(9, 15):
        dot(x, 37, EDGE if x < 11 else IRON)
    return im


if __name__ == "__main__":
    sheet = Image.new("RGBA", (W * N, H), (0, 0, 0, 0))
    for f in range(N):
        sheet.paste(draw(f), (f * W, 0))
    sheet.save(OUT)
    print(os.path.basename(OUT), sheet.size)
    if "--copy" in sys.argv:
        shutil.copyfile(OUT, GAME)
