# R124 든 제단의 표시를 화면의 도트로 다시 그린 것: 땅을 45도 돌리고 30도로 내려다본 작은 제단(좌우의 기울기 2:1). 모두 코드로 그리고 생성 도구는 쓰지 않았다.
# 실행: uv run -q --python 3.14.6 assets/concept/05-ui/fable-marks/src/fine.py [--copy]
# 출력: ../altar_mark_fine_f01.png, 두 칸: 돌(사람과 같은 빛을 받는다), 불꽃(스스로 빛난다). 게임에는 바이트 그대로 game/art/fable/marks/로 복사한다(--copy, test_mark_art가 md5 확인).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Draw the carried altar's mark in the picture's own dots."""
import shutil, sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).parents[1]
GAME = OUT.parents[3] / "game" / "art" / "fable" / "marks"
NAME = "altar_mark_fine_f01.png"
WIDE, HIGH = 46, 50
MID = 22.5                                   # between two dots: both sides are alike


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


K = rgb("#19100f")
IVORY, SAND, STONE, SHADE, DARK, DEEP = map(rgb, ("#f9edd5", "#f1ddb3", "#c7a482", "#a08973", "#827164", "#6c5d58"))
LIGHT, GOLD, OCHRE, BROWN = map(rgb, ("#fbe179", "#f6bd13", "#cc8630", "#914207"))
AMBER, EMBER = map(rgb, ("#f8a102", "#d84b0a"))

im = Image.new("RGBA", (WIDE, HIGH))
fire = Image.new("RGBA", (WIDE, HIGH))


def put(x, y, c, on=None):
    if 0 <= x < WIDE and 0 <= y < HIGH:
        (on or im).putpixel((int(x), int(y)), c)


def block(half, top, high, lid, left, right, edge=None, edge_right=None):
    """A square block `half` wide to either side, its lid's middle on row `top`, `high` dots of wall: its lid and the two walls seen."""
    for x in range(WIDE):
        d = abs(x - MID)
        if d >= half:
            continue
        reach = int((half - d) // 2)         # two dots a step
        for y in range(top - reach, top + reach + 1):
            put(x, y, lid)
        for k in range(1, high + 1):
            put(x, top + reach + k, left if x < MID else right)
        if edge is not None:
            put(x, top + reach + 1, edge if x < MID else edge_right)
            put(x, top + reach, LIGHT if x < MID else GOLD)


def candle(x, y):
    """One at (x, y), its foot: wax three wide, a flame over it."""
    for k in range(4):
        for i, c in zip((-1, 0, 1), (IVORY, SAND, STONE)):
            put(x + i, y - k, c)
    flame = ["..o..", "..o..", ".oa..", ".oao.", "oaLo.", "oaLao", "oLIao", ".oIo."]
    key = {"o": EMBER, "a": AMBER, "L": LIGHT, "I": IVORY}
    for j, row in enumerate(flame):
        for i, ch in enumerate(row):
            if ch != ".":
                put(x - 2 + i, y - 11 + j, key[ch], fire)


def sign(x, y, lean, tone, low):
    """The cross on a wall, its arms leaning with it."""
    for j in range(6):
        put(x, y + j, tone)
        put(x + 1, y + j, low)
    for i, k in ((-2, -1), (-1, -1), (2, 1), (3, 1)):
        put(x + i, y + 2 + (k * lean - 1) // 2 + 1, tone if i < 0 else low)


block(22, 35, 3, SAND, STONE, DARK)          # the step it stands on
for x in range(WIDE):                        # the body's shade on it
    d = abs(x - MID)
    if d < 18:
        put(x, 35 + int((18 - d) // 2), SHADE)
block(16, 25, 10, SHADE, STONE, DARK)        # the body
for x in range(WIDE):                        # the shade under the lid
    d = abs(x - MID)
    if d < 16:
        for k in (1, 2):
            put(x, 21 + 4 + int((16 - d) // 2) + k, SHADE if x < MID else DEEP)
sign(14, 32, 1, LIGHT, GOLD)
sign(30, 32, -1, GOLD, OCHRE)
block(20, 21, 3, SAND, STONE, DARK, GOLD, OCHRE)     # the lid, a gold rim round it
for x in range(WIDE):                        # a cloth's line on it
    d = abs(x - MID)
    if d < 15:
        r = int((15 - d) // 2)
        put(x, 21 - r, IVORY)
        put(x, 21 + r, STONE)
for x, y in ((22, 17), (11, 21), (34, 21), (22, 26)):
    candle(x, y)

both = Image.alpha_composite(im, fire)
edge = Image.new("RGBA", im.size)            # one dot of outline round all of it
for y in range(HIGH):
    for x in range(WIDE):
        if both.getpixel((x, y))[3] == 0 and any(0 <= x + i < WIDE and 0 <= y + j < HIGH and both.getpixel((x + i, y + j))[3]
                                                 for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            edge.putpixel((x, y), K)
edge.alpha_composite(im)
box = edge.getbbox()
out = Image.new("RGBA", (WIDE * 2, box[3] - box[1]))
out.paste(edge, (0, -box[1]))
out.paste(fire, (WIDE, -box[1]))
out.save(OUT / NAME)
print(NAME, out.size, box, len(out.getcolors()), "colours")
if "--copy" in sys.argv:
    shutil.copyfile(OUT / NAME, GAME / NAME)
