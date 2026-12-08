# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""재 구역의 작은 이단 사당(2-3, R70) 그림 만들기. 입력은 src/(PixelLab 결과 그대로, id는 ../prompts.md), 출력은 ../와
game/art/env/(바이트 복사, --copy).

실행: uv run -q --python 3.13 assets/concept/04-env/heretic-shrine/src/build.py [--copy]
  ash_shrine_f01.png            서 있는 사당 (src/intact.png)
  ash_shrine_cracked_f01.png    금 간 사당, 체력 절반 이하 (src/cracked.png)
  ash_shrine_broken_f01.png     무너진 사당 (src/broken.png)
  *_emissive.png                불 그릇 칸(FIRE_BOX)의 불빛 마스크: A=255인 곳이 빛나고 RGB는 세기(보스·이단 불과 같은 형식)
반투명 가장자리는 알파 128을 기준으로 0/255로 자른다. 색은 생성 그대로 둔다.
"""
import colorsys, shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "env"
# the fire bowl on the shrine's right shoulder (x0, y0, x1, y1 inclusive): the only place that glows (the blood-red cloth must not)
FIRE_BOX = (19, 4, 28, 13)
SHEETS = {"intact": "ash_shrine_f01", "cracked": "ash_shrine_cracked_f01", "broken": "ash_shrine_broken_f01"}
GLOWS = ("intact", "cracked")


def hard_alpha(im):
    out = im.convert("RGBA")
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return out


def glow_strength(r, g, b):
    """Fire and ember colours glow (demon orange to yellow, and hot red), by brightness; None for anything else."""
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    if s < 0.45 or v < 0.55:
        return None
    if 0.02 < h < 0.17:  # orange .. yellow flame
        return int(150 + 105 * v)
    if h <= 0.02 or h >= 0.97:  # a red-hot ember
        return int(60 + 100 * v)
    return None


def emissive(im):
    out = Image.new("RGBA", im.size)
    pi, po = im.load(), out.load()
    x0, y0, x1, y1 = FIRE_BOX
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            r, g, b, a = pi[x, y]
            if a < 128:
                continue
            gl = glow_strength(r, g, b)
            if gl is not None:
                po[x, y] = (gl, gl, gl, 255)
    return out


def main():
    made = []
    for key, name in SHEETS.items():
        im = hard_alpha(Image.open(SRC / f"{key}.png"))
        im.save(OUT / f"{name}.png", optimize=True)
        made.append(f"{name}.png")
        if key in GLOWS:
            em = emissive(im)
            n = sum(1 for y in range(em.height) for x in range(em.width) if em.getpixel((x, y))[3] == 255)
            em.save(OUT / f"{name}_emissive.png", optimize=True)
            made.append(f"{name}_emissive.png")
            print(f"{name}: {n} glowing pixels")
    if "--copy" in sys.argv:
        for f in made:
            shutil.copyfile(OUT / f, GAME / f)
        print(f"copied {len(made)} files to {GAME}")


if __name__ == "__main__":
    main()
