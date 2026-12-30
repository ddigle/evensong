# 2-3 새 화풍 스킬 효과(● R73). 입력은 src/raw/<이름>.png|.json(PixelLab vfx_workbench 내보내기, 칸 격자 + 칸 목록. id·레시피는 ../prompts.md),
# 출력은 ../<이름>_f01.png: 칸을 순서대로 가로 한 줄로 이어 붙인 띠(칸 크기 그대로, 픽셀은 바이트 그대로 옮긴다).
# 실행: uv run -q --python 3.14.6 assets/concept/03-pixel/fable-skill-vfx/src/build.py [strips|all] [--copy]   (all = 띠 + 대조표)
# heavy_ground(내리찍기가 가른 땅)만 여기서 그린다(CRACKS): 금의 픽셀은 칸마다 같고 색만 식는다. 게임은 몸들 아래에, 돌리지 않고 그린다.
# 낙석 둘은 색을 옮기고(EARTH), 착탄의 고리는 떼어 rocks_land_ground로 여기서 그린다: 녹색 고리가 적의 불처럼 보였다.
# 퍼지는 고리 여섯(RINGED)은 고리의 픽셀만 <이름>_ground로 떼어 낸다: 게임이 바닥에 눕혀 그린다. 나머지(번쩍임, 빛살, 먼지, 반짝이)는 <이름>에 남는다.
# 게임에는 출력 PNG를 바이트 그대로 game/art/fable/skills/vfx/로 복사한다(--copy, test_skill_art가 md5와 칸 수를 확인).
# sheet: 효과마다 칸을 1배(어두운 바닥과 풀밭)와 3배로 ../contact_f01.png.
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable skill effect strips from the PixelLab vfx_workbench exports in src/raw/."""
import json, math, shutil, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SRC = Path(__file__).parent
RAW = SRC / "raw"
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "skills" / "vfx"
FONT = REPO / "game" / "art" / "fonts" / "Galmuri9.ttf"
# Strip name -> what it is (the order of the contact sheet; SkillVfx.SHEETS in game/combat/skill_vfx.gd has the same names).
EFFECTS = {
    "taunt": "도발 r64", "taunt_ground": "도발의 고리(몸 아래)", "taunt_wide": "도발 r112 (이단 무리)", "taunt_wide_ground": "도발 r112의 고리(몸 아래)",
    "slam": "땅 울리기 r40", "slam_ground": "땅 울리기의 고리(몸 아래)", "heal": "치유", "oath": "수호의 맹세 r64", "oath_ground": "수호의 맹세의 고리(몸 아래)",
    "holy": "성광 폭발 r24", "holy_ground": "성광 폭발의 고리(몸 아래)", "rain_land": "화살비 착탄 r32", "rain_land_ground": "화살비 착탄의 고리(몸 아래)", "rocks_land": "낙석 착탄 r28 (돌과 먼지)", "rocks_land_ground": "낙석 착탄의 고리(몸 아래)", "crush": "내려치기 28/120",
    "heavy": "내리찍기 24/90", "heavy_ground": "내리찍기가 가른 땅(몸 아래)", "sweep": "휩쓸기 26/240", "shield_break": "보호막 깨짐", "fire_out": "불 꺼짐 r20",
    "daze": "긴 기절", "stun_stars": "기절 별(반복)", "rain_warn": "화살비 예고 r32", "rocks_warn": "낙석 예고 r28",
    "blessing": "축복 r64(반복)", "mist": "회복 안개 r32(반복)",
}
# The ground the heavy strike splits: cracks out from the blow (px from it, lying flat: wider than deep), the same px in every frame. They open
# in two frames, then only cool from the tips in: the colour is a px's heat, its frame's less a step per HEAT_PX along its crack.
CRACK_CELL = (36, 26)
CRACKS = [
    [(0, 0), (5, -2), (8, -6), (14, -7)], [(8, -6), (7, -10)], [(0, 0), (6, 2), (10, 0), (15, 3)], [(0, 0), (2, 4), (7, 5), (8, 9)],
    [(0, 0), (-4, 3), (-5, 7), (-10, 9)], [(0, 0), (-6, 1), (-9, -1), (-15, 1)], [(-9, -1), (-12, -5)], [(0, 0), (-3, -4), (-4, -9)],
]
CRACK_BRANCH = {1: 10.4, 6: 8.9}                                # a branch -> how far along it starts (its parent's px up to there)
CRACK_WIDE = 6.0                                                # two px wide up to here
CRACK_HEAT = ["#3a2d24", "#613b18", "#b54c0b", "#f8a102", "#fbe179", "#f9edd5"]
CRACK_FRAMES = [None, (9.0, 6.4), (99.0, 6.4), (99.0, 5.2), (99.0, 3.9), (99.0, 2.4)]     # (open to, the heat in the middle); frame 0: the swing
HEAT_PX = 5.0
# The rockfall's rust ramp was the foes' own fire (five in the crowd read its thick ring as a danger): its px go over to the dust's ramp of the same
# recipe. The warning's rim is that ramp's palest with a dark line inside it, or it was lost on the village's stones by day. The blow's ring lies on the
# ground under everybody, drawn here as the recipe has it (24 to 29 px, 2 px wide, then 1).
EARTH = {"#8f3a22": "#6b5e4f", "#b8432f": "#9a8670", "#df7a4a": "#e6d6b0", "#f4b07a": "#fff4d6", "#1a0b09": "#1a1510"}
RIM_LINE = (24.6, 26.6)                                         # px from the middle, where nothing else is drawn
ROCK_RING = [(25, 2, "#c8b48f"), (27, 2, "#c8b48f"), (28, 1, "#9a8670"), (29, 1, "#9a8670"), (29, 1, "#6b5e4f"), None]
# The rings that run over the ground: for every frame the bands (px from the middle, first to last) its rings fill in the export. In the game they lie
# there, under everybody; standing up they reached twice as far north and south as the blow does.
RINGED = {
    "taunt": [[(11, 16)], [(7, 8), (29, 34)], [(24, 25), (43, 48)], [(35, 36), (54, 57)], [(60, 63)], [(62, 65)]],
    "taunt_wide": [[(17, 22)], [(9, 10), (50, 55)], [(40, 41), (76, 80)], [(61, 62), (95, 99)], [(106, 110)], [(110, 113)]],
    "slam": [[(3, 8)], [(16, 20)], [(26, 29)], [(33, 35)], [(37, 39)], [(39, 40)]],
    "oath": [[(63, 64)], [(60, 65)], [(56, 57), (61, 66)], [(48, 49), (62, 65)], [(36, 37), (62, 65)], [(63, 64)]],
    "holy": [[], [(10, 14)], [(15, 19)], [(19, 22)], [(22, 24)], [(23, 24)]],
    "rain_land": [[(26, 29)], [(28, 31)], [(30, 32)], [(31, 33)], [(32, 33)], []],
}
DARK = (26, 23, 20, 255)
GRASS = (92, 122, 54, 255)


def crack_px():
    """{(x, y): how far along its crack}."""
    out = {}
    for i, line in enumerate(CRACKS):
        far = CRACK_BRANCH.get(i, 0.0)
        for (ax, ay), (bx, by) in zip(line, line[1:]):
            n = max(abs(bx - ax), abs(by - ay))
            for k in range(n + 1):
                x, y = round(ax + (bx - ax) * k / n), round(ay + (by - ay) * k / n)
                d = far + math.hypot(bx - ax, by - ay) * k / n
                wide = [(x, y)] + ([(x, y + 1) if abs(bx - ax) >= abs(by - ay) else (x + 1, y)] if d < CRACK_WIDE else [])
                for q in wide:
                    out[q] = min(out.get(q, 99.0), d)
            far += math.hypot(bx - ax, by - ay)
    return out


def ground_frames():
    w, h = CRACK_CELL
    px = crack_px()
    out = []
    for fr in CRACK_FRAMES:
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        if fr is not None:
            open_to, heat = fr
            seen = {q: d for q, d in px.items() if d <= open_to}
            for x, y in seen:                                   # the split's dark edge
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if (x + dx, y + dy) not in seen:
                        im.putpixel((w // 2 + x + dx, h // 2 + y + dy), (0x19, 0x10, 0x0f, 255))
            for (x, y), d in seen.items():
                c = CRACK_HEAT[max(0, min(len(CRACK_HEAT) - 1, int(heat - d / HEAT_PX)))]
                im.putpixel((w // 2 + x, h // 2 + y), (int(c[1:3], 16), int(c[3:5], 16), int(c[5:7], 16), 255))
        out.append(im)
    return out


def rgba(c):
    return (int(c[1:3], 16), int(c[3:5], 16), int(c[5:7], 16), 255)


def ring_frames():
    out = []
    for fr in ROCK_RING:
        im = Image.new("RGBA", (68, 68), (0, 0, 0, 0))
        if fr is not None:
            r, wide, colour = fr
            for y in range(68):
                for x in range(68):
                    d = r + 0.5 - math.hypot(x - 33.5, y - 33.5)     # px in from the ring's outer edge
                    if 0 <= d < wide:
                        im.putpixel((x, y), rgba(colour))
                    elif -1 <= d < wide + 1:
                        im.putpixel((x, y), rgba(EARTH["#1a0b09"]))
        out.append(im)
    return out


def earthen(im, ringless):
    """`im` in EARTH's colours, the warning's with RIM_LINE; `ringless`: the blow's without its ring, which is the px of the rust ramp and the dark ones
    that only edge them."""
    w, h = im.size
    px = im.load()
    rust = {rgba(c): rgba(e) for c, e in EARTH.items()}
    edge = rgba("#1a0b09")
    ring = {(x, y) for x in range(w) for y in range(h) if px[x, y] in rust and px[x, y] != edge} if ringless else set()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for x in range(w):
        for y in range(h):
            if (x, y) in ring or px[x, y][3] == 0:
                continue
            near = [(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= x + dx < w and 0 <= y + dy < h]
            if ringless and px[x, y] == edge and not any(px[q][3] and px[q] != edge and q not in ring for q in near):
                continue
            out.putpixel((x, y), rust.get(px[x, y], px[x, y]))
    if not ringless:
        for x in range(w):
            for y in range(h):
                if RIM_LINE[0] <= math.hypot(x - (w - 1) / 2, y - (h - 1) / 2) < RIM_LINE[1] and px[x, y][3] == 0:
                    out.putpixel((x, y), rgba(EARTH["#1a0b09"]))
    return out


def ring_apart(im, bands, dark):
    """(`im` without the rings that fill `bands`, those rings alone). A ring is the same in all its eight mirrored places: what most of them have (or
    three of them: one that fades has two colours by turns) is the ring's, and a px that has something else there is of what covers it."""
    w, h = im.size
    px = im.load()
    rest, ring = im.copy(), Image.new("RGBA", (w, h), (0, 0, 0, 0))
    of = {}
    for x in range(w):
        for y in range(h):
            d = int(math.hypot(x - (w - 1) / 2, y - (h - 1) / 2))
            if any(a - 1 <= d <= b + 1 for a, b in bands):
                a, b = w - 1 - x, h - 1 - y
                eight = [px[q] for q in sorted({(x, y), (a, y), (x, b), (a, b), (y, x), (b, x), (y, a), (b, a)})]
                most = px[x, y] if eight.count(px[x, y]) >= 3 else max(sorted(set(eight)), key=eight.count)
                if most[3]:
                    of[(x, y)] = most
    body = {q for q, c in of.items() if c != dark}

    def beside(x, y):
        return [(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= x + dx < w and 0 <= y + dy < h]

    for (x, y), c in of.items():
        if c != dark or any(q in body for q in beside(x, y)):
            ring.putpixel((x, y), c)
    gone = {q for q in body if px[q] == of[q]}
    while True:                                                 # a spark's px of the ring's own colour: shut in by its others
        kept = {q for q in gone if sum(n not in gone and px[n][3] > 0 and px[n] != dark for n in beside(*q)) >= 3}
        if not kept:
            break
        gone -= kept
    for q in gone:
        rest.putpixel(q, (0, 0, 0, 0))
    left = rest.copy().load()
    for x in range(w):
        for y in range(h):
            if left[x, y] == dark and not any(left[q][3] and left[q] != dark for q in beside(x, y)):
                rest.putpixel((x, y), (0, 0, 0, 0))              # it edged the ring alone
    return rest, ring


def edge_of(name):
    """The dark line the export draws round everything."""
    seen = {}
    im = Image.open(RAW / f"{name}.png").convert("RGBA")
    for n, c in im.getcolors(1 << 20):
        if c[3] and max(c[:3]) < 0x3a:
            seen[c] = n
    return max(seen, key=seen.get)


def frames_of(name):
    if name == "heavy_ground":
        return ground_frames()
    if name == "rocks_land_ground":
        return ring_frames()
    if name.endswith("_ground"):
        return apart(name.removesuffix("_ground"), 1)
    if name in RINGED:
        return apart(name, 0)
    return exported(name)


def apart(name, which):
    dark = edge_of(name)
    return [ring_apart(f, bands, dark)[which] if bands else [f, Image.new("RGBA", f.size, (0, 0, 0, 0))][which]
            for f, bands in zip(exported(name), RINGED[name], strict=True)]


def exported(name):
    meta = json.loads((RAW / f"{name}.json").read_text(encoding="utf-8"))
    sheet = Image.open(RAW / f"{name}.png").convert("RGBA")
    out = []
    for f in meta["frames"]:
        r = f["frame"]
        out.append(sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"])))
    return [earthen(f, name == "rocks_land") for f in out] if name in ("rocks_land", "rocks_warn") else out


def strip(name):
    fr = frames_of(name)
    w, h = fr[0].size
    img = Image.new("RGBA", (w * len(fr), h), (0, 0, 0, 0))
    for i, f in enumerate(fr):
        img.paste(f, (i * w, 0))
    return img, len(fr), w, h


def build_strips(copy):
    rows = []
    for name in EFFECTS:
        img, n, w, h = strip(name)
        dst = OUT / f"{name}_f01.png"
        img.save(dst)
        rows.append((name, n, w, h))
        if copy:
            GAME.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(dst, GAME / dst.name)
    for name, n, w, h in rows:
        print(f"{name}: {n} frames, cell {w}x{h}")


def contact():
    font = ImageFont.truetype(str(FONT), 12)
    blocks = []
    for name, label in EFFECTS.items():
        fr = frames_of(name)
        w, h = fr[0].size
        z = 3 if w <= 80 else (2 if w <= 150 else 1)
        bw = max(len(fr) * (w + 4), len(fr) * (w * z + 4))
        block = Image.new("RGBA", (bw + 8, 16 + h + 4 + h + 4 + h * z + 8), (40, 36, 32, 255))
        d = ImageDraw.Draw(block)
        d.text((4, 2), f"{name}  {label}  ({len(fr)}x {w}x{h})", font=font, fill=(239, 227, 198, 255))
        y = 16
        for bg in (DARK, GRASS):
            for i, f in enumerate(fr):
                tile = Image.new("RGBA", (w, h), bg)
                tile.alpha_composite(f)
                block.paste(tile, (4 + i * (w + 4), y))
            y += h + 4
        for i, f in enumerate(fr):
            tile = Image.new("RGBA", (w, h), DARK)
            tile.alpha_composite(f)
            block.paste(tile.resize((w * z, h * z), Image.NEAREST), (4 + i * (w * z + 4), y))
        blocks.append(block)
    W = max(b.width for b in blocks)
    H = sum(b.height + 4 for b in blocks)
    sheet = Image.new("RGBA", (W, H), (20, 18, 16, 255))
    y = 0
    for b in blocks:
        sheet.paste(b, (0, y))
        y += b.height + 4
    sheet.save(OUT / "contact_f01.png")
    print("contact", sheet.size)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "all"
    build_strips("--copy" in sys.argv)
    if what == "all":
        contact()
