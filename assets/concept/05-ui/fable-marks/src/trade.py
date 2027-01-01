# R124 상인의 말풍선을 화면의 도트로 다시 그린 것: 주민이 말할 때의 말풍선(ui/speech_bubble.gd)과 같은 꼴에 돈주머니와 은화 한 닢. 모두 코드로 그리고 생성 도구는 쓰지 않았다.
# 실행: uv run -q --python 3.14.6 assets/concept/05-ui/fable-marks/src/trade.py [--copy]
# 출력: ../trade_fine_f01.png. 게임에는 바이트 그대로 game/art/fable/marks/로 복사한다(--copy, test_mark_art가 md5 확인).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Draw the merchant's bubble in the picture's own dots: a purse and one of the game's silver coins (05-ui/fable-icons money)."""
import math, shutil, sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).parents[1]
GAME = OUT.parents[3] / "game" / "art" / "fable" / "marks"
NAME = "trade_fine_f01.png"
WIDE, HIGH, TAIL = 34, 27, 5


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


K, IVORY, EDGE = map(rgb, ("#1a1714", "#efe3c6", "#cdb994"))             # the speech bubble's
RIM, LIT, FACE, MID, LOW, DEEP = map(rgb, ("#f6f8fb", "#d5dae2", "#b4bac6", "#8f95a5", "#6b7082", "#4b4e5f"))
LEATHER = {"k": K, "a": rgb("#d09a5e"), "b": rgb("#a86f3c"), "c": rgb("#7d4c28"), "d": rgb("#55301b"), "y": rgb("#f0c65c"), "o": rgb("#b8862f")}
PURSE = ["....kk....kk....",
         "...kabk..kabk...",
         "....kabkkabk....",
         ".....kyyyyk.....",
         "....kkoyyokk....",
         "...kabkkkkbck...",
         "..kaabbbbbbbck..",
         ".kaabbbbbbbbcck.",
         ".kaabbbbbbbbcck.",
         "kaabbbbbbbbbccdk",
         "kabbbbbbbbbbccdk",
         "kabbbbbbbbbcccdk",
         "kbbbbbbbbbbccddk",
         ".kbbbbbbbccccdk.",
         "..kkccccccdddk..",
         "....kkkkkkkk...."]

im = Image.new("RGBA", (WIDE, HIGH + TAIL))


def bubble():
    for y in range(HIGH):
        for x in range(WIDE):
            cx, cy = min(x, WIDE - 1 - x), min(y, HIGH - 1 - y)
            if cx + cy >= 2:                 # the corners are cut
                im.putpixel((x, y), K if cx == 0 or cy == 0 or cx + cy == 2 else EDGE if y == HIGH - 2 else IVORY)
    m = WIDE // 2
    for j in range(TAIL):                    # it points at him
        half = TAIL - 1 - j
        for x in range(m - half - 1, m + half + 1):
            im.putpixel((x, HIGH - 1 + j), IVORY if m - half - 1 < x < m + half else K)
    for x in range(m - TAIL + 1, m + TAIL - 1):
        im.putpixel((x, HIGH - 2), IVORY)
    for x in (m - 1, m):
        im.putpixel((x, HIGH + TAIL - 1), K)


def coin(cx, cy, r):
    """One with the stroke it has in the bag; its middle is between dots."""
    for y in range(int(cy - r - 2), int(cy + r + 3)):
        for x in range(int(cx - r - 2), int(cx + r + 3)):
            dx, dy = x - cx, y - cy
            d = math.hypot(dx, dy)
            if d > r + 0.9:
                continue
            if d > r - 0.1:
                c = K
            elif d > r - 1.3:
                c = RIM if dx + dy < -r * 0.5 else LIT if dx + dy < r * 0.25 else MID
            elif d > r - 2.4:
                c = MID if dx + dy < r * 0.2 else LOW
            else:
                c = LIT if dx + dy < -1 else FACE
            im.putpixel((x, y), c)
    for y in range(int(cy - r / 2 + 0.5), int(cy + r / 2 + 0.5)):
        im.putpixel((int(cx), y), RIM)
        im.putpixel((int(cx) + 1, y), DEEP)


bubble()
for y, row in enumerate(PURSE):
    for x, ch in enumerate(row):
        if ch != ".":
            im.putpixel((6 + x, 4 + y), LEATHER[ch])
coin(22.5, 17.5, 5.2)
im.save(OUT / NAME)
print(NAME, im.size, len(im.getcolors()), "colours")
if "--copy" in sys.argv:
    shutil.copyfile(OUT / NAME, GAME / NAME)
