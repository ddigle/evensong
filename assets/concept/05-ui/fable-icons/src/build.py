# 2-3 새 화풍 아이템 아이콘(● R70). 입력은 src/raw/(PixelLab 후보 a0..a63, b0..b63, c0..c63, id는 ../prompts.md)와 game/art/fable/
# (채집물 그림), 출력은 ../<item id>_f01.png (16x16).
# 실행: uv run -q --python 3.14.6 assets/concept/05-ui/fable-icons/src/build.py [icons|all] [--copy]   (all = 아이콘 + 대조표)
# 게임에는 출력 PNG를 바이트 그대로 game/art/fable/icons/로 복사한다(--copy, test_items가 md5 확인).
# sheet: 기존 아이콘(src/old/, 지금은 없는 도구로 뽑아 둔 것) 대 새 아이콘 대조표 ../contact_f01.png (HUD 칸 위 4배 + 1배, 이름).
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
#   "hand"        = drawn by hand in redrawn.py, which writes it: left as it is
#   "t1:<base>"   = the base weapon's icon made a tier better (tier1() below)
#   "t2:<base>"   = the base weapon's icon in silver (tier2() below)
ICONS = {
    "pickaxe": "b0", "hoe": "c6", "sickle": "c33", "watering_can": "b12", "sword": "b6", "bow": "b10",
    "stone_block": "hand",
    "wild_healing": "hand", "wild_buff": "c45", "wild_poison": "b32", "herb_clump": "c28",
    "mushroom_a": "world", "mushroom_b": "world", "mushroom_c": "world", "mushroom_d": "hand", "mushroom_ash": "world",
    "stone_a": "world", "stone_b": "world", "stone_c": "world", "stone_mossy": "world", "stone_veined": "world",
    "stone_mould": "world",
    "ore_copper": "a11", "ore_iron": "b34", "ore_silver": "d0",
    "torch": "piece", "holy_light": "b14",
    "potion_healing": "a24", "potion_buff": "hand", "potion_poison": "hand",
    "alchemy_table": "a32",
    "seed_healing": "a27", "seed_buff": "a28", "seed_poison": "a29",
    "holy_water": "hand",
    "log": "a15", "planks": "hand", "ingot_copper": "b58", "ingot_iron": "b59",
    "workbench": "b22", "anvil": "b24", "relic_bench": "c18", "storage_chest": "b53",
    "sword_t1": "t1:sword", "bow_t1": "t1:bow", "holy_light_t1": "t1:holy_light", "pickaxe_t1": "t1:pickaxe",
    "sickle_t1": "t1:sickle",
    "armor_t1": "hand",
    "axe": "b9",
    "stone_wall": "piece", "door": "piece", "stone_floor": "piece", "lantern": "piece",
    "money": "hand",
    "hide_fine": "b48", "hide_worn": "hand", "meat": "b46",
    "snare": "hand", "rare_essence": "a19", "armor_rare": "a53",
    "boss_relic": "a44", "saint_relic": "e0",
    "ingot_silver": "f27", "sword_t2": "t2:sword", "bow_t2": "t2:bow", "holy_light_t2": "t2:holy_light",
    "pickaxe_t2": "t2:pickaxe", "sickle_t2": "t2:sickle", "armor_t2": "f22",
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


def _dist(p, c):
    return 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2


def nearest(c):
    if c not in _near:
        _near[c] = min(PAL, key=lambda p: _dist(p, c))
    return _near[c]


# Silver (R79, gear tier 2): PAL's greys are neutral or warm, so silver sent through them comes out as iron. Its own cool ramp, dark to
# light, picked from batch f's own colours; the silver things (SILVER_ITEMS) snap to PAL + SILVER.
SILVER = [(31, 36, 50), (53, 57, 85), (80, 93, 124), (105, 116, 144), (135, 146, 180), (167, 182, 209), (205, 219, 234), (242, 251, 254)]
SILVER_ITEMS = {"ingot_silver", "armor_t2"}


def nearest_silver(c):
    return min(PAL + SILVER, key=lambda p: _dist(p, c))


def snap(im, pick=nearest):
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3]:
                px[x, y] = pick(c[:3]) + (255,)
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


# The three metals (12-30, read blind by five): a weapon's step shows in its colour, not only in its stars. What everyone starts with is
# bronze, tier 1 the iron armour's grey, tier 2 silver's blue. (The plain ones were steel too: only the star told iron from them.)
# Tier 1 (the anvil's 쇠 weapons, Config.GEAR_T1_BASE; ● R21 the body keeps the base's look, only the icon tells them apart): the base
# icon with its metal and its wood on IRON, a few gold fittings (GOLD1), and a small gold diamond at the top left like the old set's
# tier mark. Holy light has no metal: its eight rays (_ray) are taken for it, round a gold heart that stays.
IRON = [(50, 45, 45), (81, 77, 73), (111, 113, 113), (152, 154, 150), (183, 185, 186), (230, 229, 224)]  # src/redrawn.py's armor_t1
GOLD1 = {"pickaxe": {(10, 3): (208, 153, 2), (11, 3): (246, 189, 19), (12, 3): (208, 153, 2)},
         "bow": {(4, 1): (208, 153, 2), (5, 1): (246, 189, 19), (4, 13): (208, 153, 2), (4, 14): (168, 122, 8), (10, 7): (246, 189, 19),
                 (10, 8): (208, 153, 2)}}
TIER_MARK = ["..k..", ".kgk.", "kgGgk", ".kgk.", "..k.."]
TIER_COLOURS = {"k": OUTLINE, "g": (246, 197, 103), "G": (251, 225, 121)}


def _hsv(c):
    return colorsys.rgb_to_hsv(*(v / 255 for v in c))


def _ramp(ramp, t):
    return ramp[max(0, min(len(ramp) - 1, int(t * len(ramp))))]


def _lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def _is_metal(c):
    return _lum(c) >= 42 and _hsv(c[:3])[1] < 0.25


def _is_wood(c):
    h, s, v = _hsv(c[:3])
    return 0.02 <= h <= 0.12 and not (v > 0.8 and s > 0.45)  # gold is none


def _brightest_metal(im):
    return max([_lum(c) for c in im.get_flattened_data() if c[3] and _is_metal(c)] or [255])


def _ray(x, y):
    return max(abs(x - 7.5), abs(y - 7.5)) > 2.6


def tier1(base_id, base):
    im = base.copy()
    px = im.load()
    top = _brightest_metal(base)
    for y in range(S):
        for x in range(S):
            c = px[x, y]
            if not c[3]:
                continue
            lum = _lum(c)
            if base_id == "holy_light":
                if _ray(x, y):
                    px[x, y] = _ramp(IRON, (lum - 30) / 200) + (255,)
            elif lum < 42:
                pass  # the outline stays
            elif _is_metal(c):
                px[x, y] = _ramp(IRON, (lum - 20) / (top - 20) * 0.99) + (255,)
            elif base_id == "bow":
                px[x, y] = _ramp(IRON, (lum - 10) / 190) + (255,)
            elif _is_wood(c):
                px[x, y] = _ramp(IRON[:4], (lum - 25) / 130) + (255,)
    for q, c in GOLD1.get(base_id, {}).items():
        px[q] = c + (255,)
    for my, row in enumerate(TIER_MARK):
        for mx, ch in enumerate(row):
            if ch in TIER_COLOURS:
                px[mx, my] = TIER_COLOURS[ch] + (255,)
    return im


# The plain weapons and tools: their metal on BRONZE with one line of light (GLEAM: a blade's middle line, FULLER, and these dots), the
# grip of a blade darker (GRIP0: tan on orange wood was one brown tangle). Drawn last: the tiers are made from the metal as it came.
BRONZE = [(52, 28, 20), (85, 57, 35), (114, 78, 56), (156, 108, 75), (206, 150, 94), (199, 164, 130)]
GLEAM = (241, 221, 179)
GLEAMS = {"sword": [], "dagger": [], "pickaxe": [(7, 2), (9, 3), (12, 6)], "sickle": [(13, 5), (13, 6), (13, 7)],
          "axe": [(13, 5), (13, 6), (13, 7), (12, 8)], "hoe": [(9, 3), (10, 3), (10, 4), (10, 5)], "holy_light": []}
GRIP0 = {"sword": [(52, 28, 20), (68, 31, 14), (93, 39, 8), (127, 57, 7)], "sickle": [(52, 28, 20), (101, 49, 10), (127, 57, 7), (145, 66, 7)]}
GRIP0["dagger"] = GRIP0["sword"]


def bronze(item, im):
    im = im.copy()
    px = im.load()
    top = _brightest_metal(im)
    for y in range(S):
        for x in range(S):
            c = px[x, y]
            if not c[3]:
                continue
            if item == "holy_light":
                if _ray(x, y):
                    px[x, y] = _ramp(BRONZE, (_lum(c) - 20) / 190) + (255,)
            elif c[:3] in FULLER and item != "axe":
                px[x, y] = GLEAM + (255,)
            elif _is_metal(c):
                px[x, y] = _ramp(BRONZE, (_lum(c) - 20) / (top - 20) * 0.99) + (255,)
            elif item in GRIP0 and _is_wood(c) and _lum(c) >= 30:
                px[x, y] = _ramp(GRIP0[item], (_lum(c) - 20) / 150) + (255,)
    for q in GLEAMS[item]:
        px[q] = GLEAM + (255,)
    return im


# Tier 2 (R79, the anvil's 은 weapons): the base icon again, its metal on the SILVER ramp stretched to near white by the icon's own
# brightest metal (cool blue-white against iron's neutral grey), a blade's middle line darker (FULLER),
# the wooden handle wrapped in slate blue (GRIP), a bow's limbs silver, holy light's rays silver round its gold heart, a few gold
# fittings (GOLD2); and its own mark: two of tier 1's gold stars, one over the other at the top left. (They were silver: a gold one over
# two silver ones is how medals go, and silver on silver could not be counted.)
MARK2 = ["..k..", ".kSk.", "kSWSk", ".kSk.", "..k..", ".kSk.", "kSWSk", ".kSk.", "..k.."]
MARK2_COLOURS = {"k": SILVER[0], "S": TIER_COLOURS["g"], "W": TIER_COLOURS["G"]}
GRIP = [(31, 36, 50), (45, 54, 84), (64, 82, 128), (92, 114, 162), (135, 158, 200)]
FULLER = {(207, 227, 187): SILVER[4]}
GOLD2 = {"pickaxe": {(10, 3): (216, 169, 67), (11, 3): (246, 197, 103), (12, 3): (216, 169, 67)},
         "bow": {(10, 7): (246, 197, 103), (10, 8): (216, 169, 67), (4, 1): (216, 169, 67), (5, 1): (246, 197, 103),
                 (4, 13): (216, 169, 67), (4, 14): (216, 169, 67)}}


def tier2(base_id, base):
    im = base.copy()
    px = im.load()
    top = _brightest_metal(base)
    for y in range(S):
        for x in range(S):
            c = px[x, y]
            if not c[3]:
                continue
            lum = _lum(c)
            if base_id == "holy_light":
                if _ray(x, y):
                    px[x, y] = _ramp(SILVER, (lum - 60) / 175) + (255,)
            elif base_id == "bow":
                px[x, y] = (_ramp(SILVER, (lum + 25) / 185) if lum >= 45 else SILVER[0]) + (255,)
            elif lum < 42:
                pass  # the outline stays
            elif c[:3] in FULLER:
                px[x, y] = FULLER[c[:3]] + (255,)
            elif _is_metal(c):
                px[x, y] = _ramp(SILVER, (lum - 20) / (top - 20) * 0.99) + (255,)
            elif _is_wood(c):
                px[x, y] = _ramp(GRIP, (lum - 25) / 120) + (255,)
    for q, c in GOLD2.get(base_id, {}).items():
        px[q] = c + (255,)
    for my, row in enumerate(MARK2):
        for mx, ch in enumerate(row):
            # its dark line only on the empty side, but on holy light over the rays too (silver on silver)
            if ch in MARK2_COLOURS and (ch != "k" or not px[mx, my][3] or base_id == "holy_light"):
                px[mx, my] = MARK2_COLOURS[ch] + (255,)
    return im


DERIVED = {"t1:": tier1, "t2:": tier2}


# Quality pass 1211 (art review #10: on the HUD slot's dark grey at 1x the hoe's thin dark handle and the iron ore's grey were lost; the ash
# mushroom's caps are lit in its world picture, fable-surface ash_caps_lit). All colours from PAL.
HANDLE_LIGHT = [(188, 132, 64), (174, 115, 68), (174, 115, 68), (174, 115, 68), (155, 102, 58), (155, 102, 58), (155, 102, 58),
                (155, 102, 58)]                                    # #bc8440 #ae7344 #9b663a: the pickaxe handle's own lights
RUST = [(120, 52, 27), (175, 89, 33), (215, 128, 78)]             # #78341b #af5921 #d7804e


def hoe_handle(im):
    """A 1px light line down the hoe's handle (its right column, rows 5-12), like the pickaxe's lit handle."""
    im = im.copy()
    for i, c in enumerate(HANDLE_LIGHT):
        assert im.getpixel((6, 5 + i))[3], "the hoe's handle moved"
        im.putpixel((6, 5 + i), c + (255,))
    return im


def iron_rust(im):
    """The iron ore's brown specks (inside the lump, not its outline) in rust: dark, mid, light by their brightness."""
    src = im.copy()
    for y in range(1, S - 1):
        for x in range(1, S - 1):
            r, g, b, a = src.getpixel((x, y))
            inside = all(src.getpixel((x + dx, y + dy))[3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if a and inside and r - b > 45 and r > g + 25:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                im.putpixel((x, y), RUST[0 if lum < 62 else 1 if lum < 100 else 2] + (255,))
    return im


FIXES = {"hoe": hoe_handle, "ore_iron": iron_rust}


def build_one(item, done):
    src = ICONS[item]
    if src == "hand":
        return Image.open(OUT / f"{item}_f01.png").convert("RGBA"), None
    if src == "piece":
        return Image.open(PIECES / f"icon_{item}_f01.png").convert("RGBA"), None
    if src == "world":
        return Image.open(FABLE / f"item_{item}_f01.png").convert("RGBA"), FABLE / f"item_{item}_f01.png"
    if src[:3] in DERIVED:
        base = src[3:]
        return DERIVED[src[:3]](base, done[base]), None
    im = raw(src)
    if item in SILVER_ITEMS:
        im = snap(im, nearest_silver)
    elif item not in THREAT:
        im = snap(im)
    if item in NEEDS_OUTLINE:
        im = outline_out(im)
    if item in FIXES:
        im = FIXES[item](im)
    return im, None


def icons():
    done = {}
    for item in ICONS:
        if ICONS[item][:3] not in DERIVED:
            done[item], copy_of = build_one(item, done)
    for item in ICONS:
        if ICONS[item][:3] in DERIVED:
            done[item], _ = build_one(item, done)
    for item in GLEAMS:
        if item in ICONS:
            done[item] = bronze(item, done[item])
    for item in ICONS:
        p = OUT / f"{item}_f01.png"
        if ICONS[item] == "world":
            shutil.copyfile(FABLE / f"item_{item}_f01.png", p)  # byte for byte: the icon is the ground picture
        elif ICONS[item] != "hand":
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


# ---- tier sheet (R79): what a player must tell apart, side by side on HUD slots, 1x (a plain row as in the hotbar) and 6x: per weapon
# base / tier 1 / tier 2, the ingots and the ores, the three armours; and the same at 1x on the fable grass.
TIER_ROWS = [["sword", "sword_t1", "sword_t2"], ["bow", "bow_t1", "bow_t2"], ["holy_light", "holy_light_t1", "holy_light_t2"],
             ["pickaxe", "pickaxe_t1", "pickaxe_t2"], ["sickle", "sickle_t1", "sickle_t2"], ["armor_t1", "armor_t2", "armor_rare"],
             ["ingot_iron", "ingot_silver", "ingot_copper"], ["ore_iron", "ore_silver", "ore_copper"]]


def tier_sheet(done):
    grass = Image.open(FABLE / "tiles_grass_var_1_f01.png").convert("RGBA")
    k = 6
    col = 3 * 18 * k + 18
    out = Image.new("RGBA", (2 * col + 18, 4 * (18 * k + 12) + 12 + 2 * 24), (30, 28, 26, 255))
    for i, row in enumerate(TIER_ROWS):
        for j, item in enumerate(row):
            out.alpha_composite(slot(done[item], k), (12 + (i % 2) * col + j * 18 * k, 12 + (i // 2) * (18 * k + 12)))
    y = out.height - 2 * 24
    for n, item in enumerate(item for row in TIER_ROWS for item in row):  # 1x: the hotbar's row, and dropped on the grass
        out.alpha_composite(slot(done[item], 1), (12 + n * 18 + (n // 3) * 6, y))
        g = grass.copy()
        g.alpha_composite(done[item])
        out.alpha_composite(g, (13 + n * 18 + (n // 3) * 6, y + 22))
    p = OUT / "contact_t2_f01.png"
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
        tier_sheet(built)
    if "--copy" in sys.argv:
        copy()
