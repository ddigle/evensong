# R89 인챈트: 원소 결정 셋과 마법진. 생성 도구 없이 손으로 찍은 글자 그림(아래)이고, 색은 북극성 팔레트(04-env/fable-stations/src/kit.py).
# 출력: ../crystal_<원소>_f01.png, ../dust_<원소>_f01.png(가루), ../magic_circle_f01.png (16x16 아이콘), 04-env/fable-stations/magic_circle_f01.png (48x48, 바닥 줄 45).
# 실행: uv run -q assets/concept/05-ui/fable-icons/src/elements.py [--copy]   (--copy: 게임 폴더로 바이트 그대로)
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
import math, shutil, sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).parent.parent
REPO = OUT.parents[3]
STATIONS = REPO / "assets/concept/04-env/fable-stations"


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


K = rgb("19100f")
ST = [rgb(h) for h in ("322f39", "534445", "6c5d58", "827164", "a08973", "c7a482")]
# 어두움 → 밝음 (4단). 불은 등불의 주황, 얼음은 유리와 지붕의 푸른 회색, 땅은 약초의 풀빛.
RAMP = {
    "fire": [rgb(h) for h in ("7a2a1c", "c43a2c", "e0861a", "f5d972")],
    "ice": [rgb(h) for h in ("414e5e", "5d7b82", "8fb0b4", "d6e4e0")],
    "earth": [rgb(h) for h in ("2f4a22", "46692e", "6a8f3c", "b9c66a")],
}
# 가장 밝은 모서리(w): 원소마다 흰빛에 가까운 한 색
GLINT = {"fire": rgb("fff3c4"), "ice": rgb("f7fbf4"), "earth": rgb("eef2b0")}
# 양 끝이 뾰족한 여섯 모 기둥 하나와 앞에 겹친 작은 것 하나. 면마다 한 색으로 끊어 모나게 한다.
# (둥근 끝이 셋으로 갈라진 앞 그림은 초록일 때 선인장으로 읽혔다)
CRYSTAL = """
.......k........
......kwk.......
.....kw43k......
....kw4432k.....
...kw444322k....
...k34443221k...
...k34443221k...
...k34443221kk..
...k3444322kwk..
...k344432kw43k.
...k344432k4432k
...k333222k3321k
....k33221k3321k
.....k321k.k21k.
......k1k...kk..
.......k........
"""

# 가루 자루: 벌어진 아가리에 원소 색 가루, 왼쪽 발치에 흘린 것 한 줌(오른쪽 아래는 수량이 덮는다). a~e는 천
# (아가리를 묶은 둥근 주머니는 마개를 단 물약병으로 읽혔다)
CLOTH = {"a": rgb("3f221f"), "b": rgb("734430"), "c": rgb("bb8a58"), "d": rgb("dcb27c"), "e": rgb("94683f")}
DUST = """
................
......kkkkkk....
....kkd1111dkk..
...kd1134w311dk.
...kd13w43431dk.
...kcd113311dck.
...kecddddddcbk.
....kdceeceebk..
....kdceceeebk..
...kdceeceecebk.
...kdceceeecebk.
..1keeceeeecebk.
.1341kceeeeebbk.
.23w43keeeebbk..
.kkkkkkkkkkkkk..
................
"""


def dust(name):
    return crystal(name, DUST)


def crystal(name, art=CRYSTAL):
    im = Image.new("RGBA", (16, 16))
    for y, row in enumerate(art.split()):
        for x, ch in enumerate(row):
            if ch != ".":
                im.putpixel((x, y), K if ch == "k" else GLINT[name] if ch == "w" else CLOTH[ch] if ch in CLOTH else RAMP[name][int(ch) - 1])
    return im


def disc(im, cx, cy, rx, ry, colour):
    for y in range(im.height):
        for x in range(im.width):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                im.putpixel((x, y), colour(x, y) if callable(colour) else colour)


def circle():
    """A low round stone with a ring cut in its top, the three elements' stones on the ring and light in the cuts."""
    im = Image.new("RGBA", (48, 48))
    cx, top, rx, ry, deep = 24, 32, 21.5, 8.5, 5
    for d in range(deep + 1):
        disc(im, cx, top + d, rx + 0.5, ry, K)
    for d in range(deep, 0, -1):
        disc(im, cx, top + d - 0.5, rx, ry - 0.5, lambda x, y: ST[1] if x < 12 or x > 36 else ST[2])
    for x in range(4, 45, 7):  # joints in the side
        for y in range(top + 5, top + 14):
            if im.getpixel((x, y))[:3] in (ST[1][:3], ST[2][:3]) and ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - top) / ry) ** 2 > 1.0:
                im.putpixel((x, y), ST[0])
    disc(im, cx, top, rx, ry - 0.5, K)
    disc(im, cx, top, rx - 1, ry - 1.3, lambda x, y: ST[4] if y < top - 3 else ST[3])
    glow = rgb("e8d3ab")
    for step in range(720):
        a = step * math.pi / 360
        for r, c in ((0.80, ST[1]), (0.46, ST[1])):
            im.putpixel((int(cx + math.cos(a) * (rx - 1) * r), int(top + math.sin(a) * (ry - 1.3) * r)), c)
    pts = [(cx + math.cos(a) * (rx - 1) * 0.63, top + math.sin(a) * (ry - 1.3) * 0.63) for a in (math.pi * 1.5, math.pi / 6, math.pi * 5 / 6)]
    for i in range(3):  # the triangle between them
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % 3]
        for t in range(60):
            im.putpixel((int(x0 + (x1 - x0) * t / 59), int(y0 + (y1 - y0) * t / 59)), glow)
    for (x, y), name in zip(pts, ("fire", "ice", "earth")):
        x, y = int(x), int(y)
        for dx, dy, c in ((-1, 0, K), (2, 0, K), (0, 1, K), (1, 1, K), (0, -4, K), (1, -4, K), (-1, -1, K), (2, -1, K), (-1, -2, K), (2, -2, K),
                          (-1, -3, K), (2, -3, K), (0, 0, 1), (1, 0, 0), (0, -1, 2), (1, -1, 1), (0, -2, 3), (1, -2, 2), (0, -3, 3), (1, -3, 2)):
            im.putpixel((x + dx, y + dy), c if isinstance(c, tuple) else RAMP[name][c])
    box = im.getbbox()
    out = Image.new("RGBA", (48, 48))
    part = im.crop(box)
    out.paste(part, (24 - part.width // 2, 46 - part.height))
    return out


# The icon looks straight down on it: lying, as it does on the ground, 16 dots of it were a face with three jewels.
CIRCLE = """
................
.....kkkkkk.....
...kkvvoovvkk...
..kvvsgrrgsvvk..
..kvsuguugusvk..
.kvsuuguuguusvk.
.kvsuguuuugusvk.
.kvsuguuuugusvk.
.kvsguuuuuugsvk.
.kvEeuuuuuuIisk.
.ksEeggggggIitk.
..ksssuuuusstk..
..kksstttssttk..
...kkttttttkk...
.....kkkkkk.....
................"""
CIRCLE_INK = {"k": "1b1311", "v": "a48c76", "s": "8a7668", "t": "6c5a54", "u": "514245", "g": "f4c95d", "o": "ff9a3c", "r": "e5401f", "E": "a8d05a", "e": "5f9a34", "I": "e2f4f6", "i": "8fc3d6"}


def circle_icon():
    im = Image.new("RGBA", (16, 16))
    for y, row in enumerate(CIRCLE.split()):
        for x, c in enumerate(row):
            if c != ".":
                im.putpixel((x, y), (*bytes.fromhex(CIRCLE_INK[c]), 255))
    return im


for n in RAMP:
    crystal(n).save(OUT / f"crystal_{n}_f01.png")
    dust(n).save(OUT / f"dust_{n}_f01.png")
circle_icon().save(OUT / "magic_circle_f01.png")
circle().save(STATIONS / "magic_circle_f01.png")
if "--copy" in sys.argv:
    art = REPO / "game/art"
    for n in list(RAMP):
        for kind in ("crystal", "dust"):
            shutil.copyfile(OUT / f"{kind}_{n}_f01.png", art / f"fable/icons/{kind}_{n}_f01.png")
            shutil.copyfile(OUT / f"{kind}_{n}_f01.png", art / f"items/item_{kind}_{n}_f01.png")
    shutil.copyfile(OUT / "magic_circle_f01.png", art / "fable/icons/magic_circle_f01.png")
    shutil.copyfile(STATIONS / "magic_circle_f01.png", art / "fable/stations/magic_circle_f01.png")
    shutil.copyfile(STATIONS / "magic_circle_f01.png", art / "env/magic_circle_f01.png")
sheet = Image.new("RGBA", (16 * 4 * 8 + 48 * 8, 48 * 8), (90, 110, 60, 255))
for i, p in enumerate([OUT / f"dust_{n}_f01.png" for n in RAMP] + [OUT / "magic_circle_f01.png"]):
    b = Image.open(p).resize((128, 128), Image.NEAREST)
    sheet.alpha_composite(b, (i * 128, 100))
sheet.alpha_composite(Image.open(STATIONS / "magic_circle_f01.png").resize((384, 384), Image.NEAREST), (512, 0))
if "--sheet" in sys.argv:
    sheet.save(sys.argv[sys.argv.index("--sheet") + 1])
