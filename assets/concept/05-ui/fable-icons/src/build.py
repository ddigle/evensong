# 2-3 새 화풍 아이템 아이콘(● R70). 입력은 src/raw/(PixelLab 후보 a0..a63, b0..b63, c0..c63, id는 ../prompts.md)와 game/art/fable/
# (채집물 그림), 출력은 ../<item id>_f01.png (16x16).
# 실행: uv run -q --python 3.14.6 assets/concept/05-ui/fable-icons/src/build.py [icons|all] [--copy]   (all = 아이콘 + 대조표)
# 게임에는 출력 PNG를 바이트 그대로 game/art/fable/icons/로 복사한다(--copy, test_items가 md5 확인).
# sheet: 기존 아이콘(src/old/, game/tools/dump_item_icons.gd로 뽑음) 대 새 아이콘 대조표 ../contact_f01.png (HUD 칸 위 4배 + 1배, 이름).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable item icons (16x16) from the PixelLab candidates in src/raw/ and the fable gatherable pictures."""
import colorsys, shutil, sys
from collections import Counter
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SRC = Path(__file__).parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "icons"
FABLE = REPO / "game" / "art" / "fable"
REF = REPO / "assets" / "concept" / "04-env" / "fable-draft" / "village_front_v01.png"
FONT = REPO / "game" / "art" / "fonts" / "Galmuri9.ttf"
NAMES = REPO / "game" / "ui" / "names_ko.gd"
PIECES = REPO / "assets" / "concept" / "04-env" / "fable-stations"
S = 16

# Item ids in ItemDB table order (game/items/item_db.gd), each with where its icon comes from:
#   "piece"       = drawn with the thing that is put down itself: assets/concept/04-env/fable-stations/icon_<id>_f01.png (its src/icons.py)
#   "a12" / "b3"  = a PixelLab candidate (src/raw/<cell>.png), snapped to PAL (THREAT kept as drawn), NEEDS_OUTLINE outlined
#   "world"       = the fable world picture game/art/fable/item_<id>_f01.png byte for byte (the gatherables drawn in 2-2b)
#   "t1:<base>"   = the base weapon's icon made a tier better (tier1() below)
ICONS = {
    "pickaxe": "b0", "hoe": "c6", "sickle": "c33", "watering_can": "b12", "sword": "b6", "bow": "b10",
    "stone_block": "b56",
    "wild_healing": "b28", "wild_buff": "c45", "wild_poison": "b32", "herb_clump": "c28",
    "mushroom_a": "world", "mushroom_b": "world", "mushroom_c": "world", "mushroom_d": "world", "mushroom_ash": "world",
    "stone_a": "world", "stone_b": "world", "stone_c": "world", "stone_mossy": "world", "stone_veined": "world",
    "stone_mould": "world",
    "ore_copper": "a11", "ore_iron": "b34", "ore_silver": "d0",
    "torch": "piece", "holy_light": "b14",
    "potion_healing": "a24", "potion_buff": "a25", "potion_poison": "a26",
    "alchemy_table": "a32",
    "seed_healing": "a27", "seed_buff": "a28", "seed_poison": "a29",
    "holy_water": "c43",
    "log": "a15", "planks": "a16", "ingot_copper": "b58", "ingot_iron": "b59",
    "workbench": "b22", "anvil": "b24", "relic_bench": "c18", "storage_chest": "b53",
    "sword_t1": "t1:sword", "bow_t1": "t1:bow", "holy_light_t1": "t1:holy_light", "pickaxe_t1": "t1:pickaxe",
    "sickle_t1": "t1:sickle",
    "armor_t1": "b39",
    "axe": "b9",
    "stone_wall": "piece", "door": "piece", "stone_floor": "piece", "lantern": "piece",
    "money": "a41",
    "hide_fine": "b48", "hide_worn": "b49", "meat": "b46",
    "snare": "c16", "rare_essence": "a19", "armor_rare": "a53",
    "boss_relic": "a44", "saint_relic": "e0",
}
# Threat side (brief §5.6 R19): kept in their own colours (the boss relic's demon orange and clotted blood, the saint relic's bruise violet); not snapped.
THREAT = {"boss_relic", "saint_relic"}


# ---- palette: the north star's 37 colours and the colours of the fable gatherables (fable-surface item_*_f01), the set the ground
# items on screen already use
def _palette():
    pal = [c for c, _ in Counter(Image.open(REF).convert("RGB").get_flattened_data()).most_common()]
    for p in sorted(FABLE.glob("item_*_f01.png")):
        for c in Image.open(p).convert("RGBA").get_flattened_data():
            if c[3] and c[:3] not in pal:
                pal.append(c[:3])
    return pal


PAL = _palette()
_near = {}


def nearest(c):
    if c not in _near:
        _near[c] = min(PAL, key=lambda p: 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2)
    return _near[c]


def snap(im):
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3]:
                px[x, y] = nearest(c[:3]) + (255,)
    return im


def raw(cell):
    im = Image.open(SRC / "raw" / f"{cell}.png").convert("RGBA")
    assert im.size == (S, S), cell
    px = im.load()
    for y in range(S):
        for x in range(S):
            c = px[x, y]
            px[x, y] = c[:3] + (255,) if c[3] >= 128 else (0, 0, 0, 0)
    return im


# ---- fixes
# Outline (brief §5.6: a dark warm-brown 1px line round objects, like the fable gatherables): the pickaxe's iron head came without one
# (the other tools have theirs), so a line of TOOL_OUTLINE (fable stone_c's dark brown) goes round it on the transparent side.
OUTLINE = (63, 34, 31)
TOOL_OUTLINE = (51, 33, 28)
NEEDS_OUTLINE = {"pickaxe"}


def outline_out(im, colour=TOOL_OUTLINE):
    im = im.copy()
    px = im.load()
    add = []
    for y in range(S):
        for x in range(S):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                X, Y = x + dx, y + dy
                if 0 <= X < S and 0 <= Y < S and px[X, Y][3]:
                    add.append((x, y))
                    break
    for q in add:
        px[q] = colour + (255,)
    return im


# Tier 1 (the anvil's 쇠 weapons, Config.GEAR_T1_BASE; ● R21 the body keeps the base's look, only the icon tells them apart): the base
# icon with its wood turned to iron and its iron brightened, and a small gold diamond at the top left like the old set's tier mark
# (holy light has no wood or iron: its gold goes a step lighter).
TIER_MARK = ["..k..", ".kgk.", "kgGgk", ".kgk.", "..k.."]
TIER_COLOURS = {"k": OUTLINE, "g": (246, 197, 103), "G": (251, 225, 121)}


def _hsv(c):
    return colorsys.rgb_to_hsv(*(v / 255 for v in c))


def _grey(lum):
    """The palette grey nearest a neutral of this brightness (a warm grey: the snap palette has no cool greys at these values)."""
    v = max(0, min(255, int(lum)))
    return nearest((v, v - 4, v - 10))


def tier1(base_id, base):
    im = base.copy()
    px = im.load()
    for y in range(S):
        for x in range(S):
            c = px[x, y]
            if not c[3]:
                continue
            h, s, v = _hsv(c[:3])
            lum = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
            if base_id == "holy_light":
                if s > 0.3 and v > 0.6:
                    px[x, y] = nearest(tuple(min(255, int(k + (255 - k) * 0.35)) for k in c[:3])) + (255,)
                continue
            if lum < 60:
                continue  # the outline stays
            if s < 0.25:
                px[x, y] = _grey(lum + (255 - lum) * 0.3) + (255,)  # iron, brighter
            elif 0.02 <= h <= 0.12 and not (v > 0.8 and s > 0.45):
                px[x, y] = _grey(lum * 1.15 + 10) + (255,)  # wood -> iron (gold stays)
    for my, row in enumerate(TIER_MARK):
        for mx, ch in enumerate(row):
            if ch in TIER_COLOURS:
                px[mx, my] = TIER_COLOURS[ch] + (255,)
    return im


def build_one(item, done):
    src = ICONS[item]
    if src == "piece":
        return Image.open(PIECES / f"icon_{item}_f01.png").convert("RGBA"), None
    if src == "world":
        return Image.open(FABLE / f"item_{item}_f01.png").convert("RGBA"), FABLE / f"item_{item}_f01.png"
    if src.startswith("t1:"):
        base = src[3:]
        return tier1(base, done[base]), None
    im = raw(src)
    if item not in THREAT:
        im = snap(im)
    if item in NEEDS_OUTLINE:
        im = outline_out(im)
    return im, None


def icons():
    done = {}
    for item in ICONS:
        if not ICONS[item].startswith("t1:"):
            done[item], copy_of = build_one(item, done)
    for item in ICONS:
        if ICONS[item].startswith("t1:"):
            done[item], _ = build_one(item, done)
    for item in ICONS:
        p = OUT / f"{item}_f01.png"
        if ICONS[item] == "world":
            shutil.copyfile(FABLE / f"item_{item}_f01.png", p)  # byte for byte: the icon is the ground picture
        else:
            done[item].save(p)
    print("wrote", len(ICONS), "icons to", OUT.relative_to(REPO))
    return done


# ---- contact sheet: per item its name, the old icon and the new one on a HUD slot (fill #2e2a26 with both frames) at 4x and 1x,
# and the new one at 1x on the fable grass (how a drop lies on the ground)
SLOT_FILL, FRAME_DARK, FRAME = (46, 42, 38), (26, 23, 20), (74, 66, 58)


def names_ko():
    import re
    text = NAMES.read_text(encoding="utf-8")
    block = text[text.index("const ITEMS"):text.index("}", text.index("const ITEMS"))]
    return dict(re.findall(r'&"(\w+)": "([^"]+)"', block))


def slot(icon, scale):
    n = 18 * scale
    im = Image.new("RGBA", (n, n), FRAME_DARK + (255,))
    d = ImageDraw.Draw(im)
    d.rectangle((scale, scale, n - scale - 1, n - scale - 1), fill=FRAME + (255,))
    d.rectangle((2 * scale, 2 * scale, n - 2 * scale - 1, n - 2 * scale - 1), fill=SLOT_FILL + (255,))
    im.alpha_composite(icon.resize((16 * scale, 16 * scale), Image.NEAREST), (scale, scale))
    return im


def sheet(done):
    names = names_ko()
    font = ImageFont.truetype(str(FONT), 12)
    grass = Image.open(FABLE / "tiles_grass_var_1_f01.png").convert("RGBA")
    cell_w, cell_h, cols = 300, 90, 4
    items = list(ICONS)
    rows = (len(items) + cols - 1) // cols
    out = Image.new("RGBA", (cols * cell_w, rows * cell_h + 24), (30, 28, 26, 255))
    d = ImageDraw.Draw(out)
    d.text((6, 4), "기존(왼쪽) → 새 화풍(오른쪽). 4배·1배는 HUD 칸 위, 끝은 1배 풀 위(바닥에 떨어진 모습)", font=font, fill=(239, 227, 198, 255))
    for i, item in enumerate(items):
        x, y = (i % cols) * cell_w + 6, (i // cols) * cell_h + 26
        old_p = SRC / "old" / f"{item}.png"  # items newer than the old set (ore_silver) have none
        old = Image.open(old_p).convert("RGBA") if old_p.exists() else Image.new("RGBA", (S, S))
        new = done[item]
        d.text((x, y), f"{names.get(item, item)} ({item})", font=font, fill=(239, 227, 198, 255))
        out.alpha_composite(slot(old, 4), (x, y + 16))
        out.alpha_composite(slot(new, 4), (x + 80, y + 16))
        out.alpha_composite(slot(old, 1), (x + 162, y + 16))
        out.alpha_composite(slot(new, 1), (x + 184, y + 16))
        g = grass.copy()
        g.alpha_composite(new)
        out.alpha_composite(g, (x + 208, y + 17))
        out.alpha_composite(g.resize((32, 32), Image.NEAREST), (x + 230, y + 17))
    p = OUT / "contact_f01.png"
    out.save(p)
    print("wrote", p.relative_to(REPO))


def copy():
    """Byte copies of the icons into game/art/fable/icons/ (test_items compares md5)."""
    GAME.mkdir(parents=True, exist_ok=True)
    for item in ICONS:
        shutil.copyfile(OUT / f"{item}_f01.png", GAME / f"{item}_f01.png")
    print("copied", len(ICONS), "icons to", GAME.relative_to(REPO))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    built = icons()
    if what in ("sheet", "all"):
        sheet(built)
    if "--copy" in sys.argv:
        copy()
