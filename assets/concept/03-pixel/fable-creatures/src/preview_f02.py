# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""f02 대조 그림·움직임 미리보기·수치. build_f02.py 다음에 돌린다.
출력: ../creatures_f02_compare.png(줄 1 f01, 줄 2 f02, 줄 3 f02 + 규칙의 맞는 상자 점선, 줄 4 밤의 f01, 줄 5 밤의 f02. 동·남 서기, 3배),
../creatures_f02_preview.gif(걷기 남·동·북, 달리기 동, 서기 동. 위는 낮, 아래는 밤, 2배), ../measure_f02_size.txt(그림 크기 대 맞는 상자, 밤의 밝기).
실행: uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/preview_f02.py
"""
import sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
sys.path.insert(0, str(SRC))
sys.argv = sys.argv[:1] + ["preview_f02"]  # build.py reads its command at import
from build import GAME, HIT, RARE, ground, marks  # noqa: E402
from build_f02 import CELLS, KINDS, OUT  # noqa: E402

F01 = {"hare": (16, 16), "deer": (24, 24), "lamp_fox": (32, 20), "silver_stag": (24, 32), "ash_owl": (12, 16)}
NIGHT = (0.28, 0.23, 0.20)  # Config.NIGHT_COLOR
PLAY = [0, 0, 1, 1, 2, 3, 3, 4, 4, 3, 5, 0]  # the gif's idle order (the game's: CreatureView.IDLE_PLAY)


def cell(kind, tag, sheet, col, row, size):
    im = Image.open(OUT / f"{kind}_{tag}_{sheet}.png").convert("RGBA")
    w, h = size
    return im.crop((col * w, row * h, col * w + w, row * h + h))


def night(im):
    r, g, b, a = im.split()
    r, g, b = (c.point(lambda v, k=k: int(v * k)) for c, k in zip((r, g, b), NIGHT))
    return Image.merge("RGBA", (r, g, b, a))


def lum(c):
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def height(kind, tag, size, sheets):
    top = size[1]
    for s, cols, rows in sheets:
        for r in range(rows):
            for c in range(cols):
                top = min(top, cell(kind, tag, s, c, r, size).getbbox()[1])
    return size[1] - top


def compare():
    body = Image.open(GAME / "body_f01_idle.png").convert("RGBA").crop((0, 32, 32, 64))
    body = body.crop(body.getbbox())
    slot, band = 72, 48
    w = 30 + slot * len(KINDS)
    can = Image.new("RGBA", (w, band * 5))
    for b in range(5):
        tag = "f01" if b in (0, 3) else "f02"
        g = ground((w, band))
        y = band - 6
        g.alpha_composite(body, (6, y - body.height + 1))
        shine = []
        for i, kind in enumerate(KINDS):
            size = F01[kind] if tag == "f01" else CELLS[kind]
            tall = height(kind, tag, size, (("rotations", 4, 1), ("walk", 6, 3)))
            for col, fx in ((1, 30 + i * slot + 22), (0, 30 + i * slot + 54)):
                at = (fx - size[0] // 2, y + 1 - size[1])
                g.alpha_composite(cell(kind, tag, "rotations", col, 0, size), at)
                if tag == "f02" and kind in RARE:
                    shine.append((cell(kind, tag, "rotations_glow", col, 0, size), at))
                if b < 3 and col == 1:
                    marks(g, kind, (fx, y), tall, box=b == 2)
        if b > 2:
            g = night(g)
        for im, at in shine:
            g.alpha_composite(im, at)
        can.paste(g, (0, b * band))
    can.resize((can.width * 3, can.height * 3), Image.NEAREST).save(OUT / "creatures_f02_compare.png")


def gif():
    slot = 44
    cols = [("walk", 0), ("walk", 1), ("walk", 2), ("run", 1), ("idle", 1)]
    w, h = slot * len(cols), slot * len(KINDS)
    bg = ground((w, h))
    frames = []
    for t in range(24):
        day, shine = bg.copy(), []
        for k, kind in enumerate(KINDS):
            size = CELLS[kind]
            for c, (sheet, row) in enumerate(cols):
                f = PLAY[t // 2] if sheet == "idle" else t % 6
                at = (c * slot + (slot - size[0]) // 2, k * slot + slot - 4 - size[1])
                day.alpha_composite(cell(kind, "f02", sheet, f, row, size), at)
                if kind in RARE:
                    shine.append((cell(kind, "f02", sheet + "_glow", f, row, size), at))
        dark = night(day)
        for im, at in shine:
            day.alpha_composite(im, at)
            dark.alpha_composite(im, at)
        fr = Image.new("RGB", (w * 2, h))
        fr.paste(day.convert("RGB"), (0, 0))
        fr.paste(dark.convert("RGB"), (w, 0))
        frames.append(fr.resize((w * 4, h * 2), Image.NEAREST))
    frames[0].save(OUT / "creatures_f02_preview.gif", save_all=True, append_images=frames[1:], duration=110, loop=0)


def numbers():
    out = ["picture (standing, w x h px) against the rules' hit box (Config.CREATURES: 2 x radius, height), f02"]
    for kind in KINDS:
        size = CELLS[kind]
        r, tall = HIT[kind]
        line = f"{kind:12s} box {2 * r:2d} x {tall:2d}"
        for col, face in ((0, "south"), (1, "east"), (2, "north")):
            x0, y0, x1, y1 = cell(kind, "f02", "rotations", col, 0, size).getbbox()
            line += f"   {face} {x1 - x0:2d} x {y1 - y0:2d} ({round(100 * (x1 - x0) * (y1 - y0) / (2 * r * tall)):3d} % of the box)"
        out.append(line)
    out.append("")
    out.append("value at night (standing east, mean luminance 0-255 of the drawn px without the outline, times Config.NIGHT_COLOR; the glow unshaded)")
    grass = night(ground((64, 64)))
    out.append(f"grass        {sum(lum(p) for p in grass.get_flattened_data()) / 4096:5.1f}")
    for kind in KINDS:
        line = f"{kind:12s}"
        for tag, size in (("f01", F01[kind]), ("f02", CELLS[kind])):
            im = cell(kind, tag, "rotations", 1, 0, size)
            px = [p for p in im.get_flattened_data() if p[3] > 127 and sum(p[:3]) > 120]
            dark = [lum([v * k for v, k in zip(p, NIGHT)]) for p in px]
            line += f" {tag} body {sum(dark) / len(dark):5.1f} brightest {max(dark):5.1f}"
            if tag == "f02" and kind in RARE:
                g = cell(kind, tag, "rotations_glow", 1, 0, size)
                lit = [lum(p) for p in g.get_flattened_data() if p[3] == 255]
                line += f" | glow {len(lit)} px, {sum(lit) / len(lit):5.1f}"
        out.append(line)
    text = "\n".join(out) + "\n"
    (OUT / "measure_f02_size.txt").write_text(text, encoding="utf-8", newline="\n")
    print(text)


if __name__ == "__main__":
    compare()
    gif()
    numbers()
