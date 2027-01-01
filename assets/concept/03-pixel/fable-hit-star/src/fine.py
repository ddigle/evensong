# 구도 "마"의 맞은 자리의 별: 화면의 도트에 하나씩 (hit_star_f01.png의 두 배로 잔 네 장, 52x54 칸, 가운데 (27, 29)).
# 첫 두 장은 옛 별만큼 크고 밝다: 닿은 순간이 옅어지면 안 된다. measure가 센다.
# 실행: uv run -q --no-project --with pillow python -B assets/concept/03-pixel/fable-hit-star/src/fine.py [--copy]
# 출력 ../hit_star_fine_f01.png (3x2 칸, 뒤 두 칸은 빔). --copy: game/art/vfx/hit_star_fine.png로 바이트 복사.
# 작은 별 ../hit_star_small_f01.png (26x27 칸, 가운데 (13, 14)): 돌이나 나무를 칠 때, 불과 독의 바닥에서 다칠 때, 날아온 것을 쳐 낼 때. game/art/vfx/hit_star_small.png
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""The star of a blow for the picture of whole dots: rays that thin toward their ends, a dark line of one dot."""
import math, shutil, sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent.parent
OUT = HERE / "hit_star_fine_f01.png"
GAME = OUT.parents[4] / "game" / "art" / "vfx" / "hit_star_fine.png"
SMALL = HERE / "hit_star_small_f01.png"
W, H, COLUMNS = 52, 54, 3
MID = (27.0, 29.0)            # hit_star_f01's (13, 14) is a px: its middle
INK, WHITE, PALE, GOLD, DEEP = (25, 12, 8), (255, 255, 255), (255, 232, 150), (255, 166, 58), (214, 98, 30)


def ray(on, turn, near, far, wide, end, hot):
    """From `near` to `far` dots off the middle, `wide` dots across at its thickest and `end` at its tip; white as far as `hot` of its length."""
    c, s = math.cos(turn), math.sin(turn)
    for y in range(H):
        for x in range(W):
            dx, dy = x + 0.5 - MID[0], y + 0.5 - MID[1]
            u, v = (dx * c + dy * s - near) / (far - near), abs(-dx * s + dy * c)
            if 0.0 <= u <= 1.0:
                half = (wide + (end - wide) * u) / 2 * min(1.0, (u + 0.12) / 0.25 if near > 3 else 1.0)
                if v <= max(half, 0.5):
                    k = u + 0.35 * v / max(half, 0.5)
                    c_ = WHITE if k < hot else PALE if k < hot + 0.24 else GOLD if k < hot + 0.55 else DEEP
                    if on.get((x, y), DEEP) != WHITE:
                        on[(x, y)] = c_


def dot(on, turn, r, big):
    x, y = MID[0] + math.cos(turn) * r, MID[1] + math.sin(turn) * r
    for j in range(H):
        for i in range(W):
            d = abs(i + 0.5 - x) + abs(j + 0.5 - y)
            if d <= big:
                on[(i, j)] = PALE if d <= big * 0.5 else GOLD


def frame(f):
    on = {}
    q = math.pi / 2
    if f == 0:                                      # the blow
        for i in range(4):
            ray(on, i * q, 0, 18, 6.0, 1.0, 0.68)
            ray(on, i * q + q / 2, 0, 11, 4.6, 1.0, 0.55)
    elif f == 1:                                    # its rays fly out
        for i in range(4):
            ray(on, i * q, 9.0, 23.5, 4.4, 1.0, 0.50)
            ray(on, i * q + q / 2, 11.5, 20, 3.4, 1.0, 0.42)
        for i in range(8):
            dot(on, i * q / 2 + q / 4 + 0.12 * (-1) ** i, 15 + 3 * (i % 3), 1.1)
    elif f == 2:
        for i in range(4):
            ray(on, i * q, 15.5, 24, 2.8, 1.0, 0.12)
            ray(on, i * q + q / 2, 16.5, 21.5, 2.0, 1.0, 0.0)
        for i in range(8):
            dot(on, i * q / 2 + q / 4 + 0.16 * (-1) ** i, 19 + 3 * (i % 3), 1.1)
    else:
        for i in range(4):
            ray(on, i * q, 21.5, 24, 1.2, 1.0, -0.2)
        for i in range(5):
            dot(on, i * 2.3 + 0.5, 21 + i % 3, 0.8)
    im = Image.new("RGBA", (W, H))
    for (x, y) in on:
        for p in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if p not in on and 0 <= p[0] < W and 0 <= p[1] < H:
                im.putpixel(p, INK + (255,))
    for p, c in on.items():
        im.putpixel(p, c + (255,))
    return im


def small(f):
    """The star of a chip: half as large, and not the large one made smaller, whose rays would be less than a dot."""
    global W, H, MID
    was, (W, H, MID) = (W, H, MID), (26, 27, (13.5, 14.5))
    on = {}
    q = math.pi / 2
    if f == 0:
        for i in range(4):
            ray(on, i * q, 0, 10, 4.4, 1.0, 0.62)
            ray(on, i * q + q / 2, 0, 6, 3.4, 1.0, 0.50)
    elif f == 1:
        for i in range(4):
            ray(on, i * q, 5.0, 12, 2.6, 1.0, 0.42)
            ray(on, i * q + q / 2, 6.5, 10, 1.8, 1.0, 0.25)
    elif f == 2:
        for i in range(4):
            ray(on, i * q, 9.0, 12, 1.4, 1.0, 0.0)
            dot(on, i * q + q / 2, 10.5, 0.8)
    else:
        for i in range(4):
            dot(on, i * q + 0.3, 11.5, 0.6)
    W, H, MID = was
    im = Image.new("RGBA", (26, 27))
    for (x, y) in on:
        for p in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if p not in on and 0 <= p[0] < 26 and 0 <= p[1] < 27:
                im.putpixel(p, INK + (255,))
    for p, c in on.items():
        im.putpixel(p, c + (255,))
    return im


def light(im):
    """How much light a frame gives (its dots by their brightness), and how wide it is."""
    px = [(x, y, im.getpixel((x, y))) for y in range(im.height) for x in range(im.width)]
    lit = [(x, y, (0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]) / 255) for x, y, c in px if c[3] and c[:3] != INK]
    return round(sum(b for _, _, b in lit)), max(x for x, _, _ in lit) - min(x for x, _, _ in lit) + 1


sheet = Image.new("RGBA", (W * COLUMNS, H * 2))
old = Image.open(HERE / "hit_star_f01.png").convert("RGBA").resize((W * COLUMNS, H * 2), 0)
for f in range(4):
    at = (f % COLUMNS * W, f // COLUMNS * H)
    sheet.paste(frame(f), at)
    print("frame", f, "light and width:", light(frame(f)), "was", light(old.crop((*at, at[0] + W, at[1] + H))))
sheet.save(OUT)
little = Image.new("RGBA", (26 * COLUMNS, 27 * 2))
for f in range(4):
    little.paste(small(f), (f % COLUMNS * 26, f // COLUMNS * 27))
little.save(SMALL)
if "--copy" in sys.argv:
    shutil.copyfile(OUT, GAME)
    shutil.copyfile(SMALL, GAME.with_name("hit_star_small.png"))
print("wrote", OUT.name)
