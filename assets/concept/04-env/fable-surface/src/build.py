# 2-2b 새 화풍 지상 한 화면(R67)의 그림 만들기. 입력은 이 폴더(src/)의 PixelLab 결과(id는 ../prompts.md), 출력은 ../ 의 PNG·JSON.
# 실행: uv run --python 3.14.6 assets/concept/04-env/fable-surface/src/build.py [tiles|body|objects|all] [--copy]
# 게임에는 출력 PNG·JSON을 바이트 그대로 game/art/fable/로 복사한다(--copy).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable surface art (tiles, gatherables, tree + stump, player body) from the PixelLab downloads in src/."""
import json, shutil, sys
from collections import Counter
from pathlib import Path
from PIL import Image

SRC = Path(__file__).parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable"
REF = OUT.parent / "fable-draft" / "village_front_v01.png"

# ---- palette snap, the same rule as fable-draft/village_front/src/compose.py (nearest of the reference's 37 colours,
# then REMAP: lift the tiles' grass one step to the reference's main olive)
PAL = [c for c, _ in Counter(Image.open(REF).convert("RGB").get_flattened_data()).most_common()]
REMAP = {(233, 158, 77): (174, 115, 68), (215, 128, 78): (145, 92, 62), (109, 89, 36): (148, 129, 52),
         (88, 77, 35): (109, 89, 36), (72, 59, 25): (88, 77, 35), (132, 107, 42): (182, 152, 62),
         (191, 116, 96): (174, 115, 68), (164, 98, 88): (115, 68, 48)}
_cache = {}


def nearest(c):
    return min(PAL, key=lambda p: 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2)


def snap(im, remap=True):
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3]:
                k = c[:3]
                if k not in _cache:
                    _cache[k] = nearest(k)
                px[x, y] = (REMAP.get(_cache[k], _cache[k]) if remap else _cache[k]) + (255,)
    return im


def save(im, name):
    p = OUT / name
    im.save(p)
    print("wrote", p.relative_to(REPO))
    return p


# ---- tiles
def tile_of(sheet, meta, corners):
    """The 16x16 tile whose corners (NW, NE, SW, SE) are all `corners` ('lower' / 'upper')."""
    for t in meta["tileset_data"]["tiles"]:
        c = t["corners"]
        if all(c[k] == corners for k in ("NW", "NE", "SW", "SE")):
            bb = t["bounding_box"]
            return sheet.crop((bb["x"], bb["y"], bb["x"] + bb["width"], bb["y"] + bb["height"]))
    raise SystemExit("no all-%s tile" % corners)


# Watered soil (brief §5.7 R29: the soil pixels of each soil tile darkened; the grass pixels kept): the soil colours are the
# colours of the all-soil tile that the all-grass tile does not use, each multiplied by WET.
WET = (0.70, 0.66, 0.64)


def watered(im, soil_colours):
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] and c[:3] in soil_colours:
                px[x, y] = tuple(int(round(v * w)) for v, w in zip(c[:3], WET)) + (255,)
    return im


# Ash (threat side, brief §5.6 R19: grey, bone, thin violet veins): the reference has no such greys and the snapped ash came
# out slate blue like the stream, so the ash-only colours (in the all-ash tile, not in the all-grass tile) go onto this ramp
# by brightness, darkest first. Art review 2026-12-11 (8): the cool violet-grey ramp read as asphalt; the three colours are now the
# brief §4 base row (cracks, dust, flecks), and the three inner variants get ASH_MARKS.
ASH_RAMP = [(0x2E, 0x2A, 0x26), (0x4A, 0x42, 0x3A), (0x6B, 0x5E, 0x4F)]
# Veins and specks on the three inner variants (before each one's flip), recolouring pixels of the all-ash tile so no shape moves: a thin
# violet vein (§4 corruption #5e2d7a) along part of a crack, bone (§4 #d8d2c0) or a dull ember (§4 demon #8f1a1a) on a fleck. Each variant
# gets its own, so the 3/7 of the ash cells they cover (Config.VARIANT_WEIGHT) do not stamp one mark; the Wang set and its all-ash tile
# stay plain (fixed numbers, by eye).
VEIN, BONE, EMBER = (0x5E, 0x2D, 0x7A), (0xD8, 0xD2, 0xC0), (0x8F, 0x1A, 0x1A)
ASH_MARKS = [
    {VEIN: [(4, 3), (5, 4), (5, 5), (6, 6), (7, 7), (8, 7), (9, 8)], BONE: [(11, 3)]},
    {VEIN: [(5, 11), (6, 11), (4, 12), (5, 12), (4, 13)], EMBER: [(9, 12)], BONE: [(3, 8)]},
    {VEIN: [(13, 7), (14, 7), (14, 8)], BONE: [(8, 13), (10, 4)]},
]


def ash_marks(dust, marks):
    """The all-ash tile with `marks` ({colour: [(x, y)]}): a vein only on a crack pixel, a speck only on a fleck."""
    im = dust.copy()
    px = im.load()
    for colour, pts in marks.items():
        for p in pts:
            assert px[p][:3] == (ASH_RAMP[0] if colour == VEIN else ASH_RAMP[2]), (colour, p, px[p])
            px[p] = colour + (255,)
    return im


def ash_ramp(im, meta):
    grass = {c[:3] for c in tile_of(im, meta, "upper").get_flattened_data()}
    own = sorted({c[:3] for c in tile_of(im, meta, "lower").get_flattened_data()} - grass, key=lambda c: sum(c))
    to = {c: ASH_RAMP[min(len(ASH_RAMP) - 1, i * len(ASH_RAMP) // len(own))] for i, c in enumerate(own)}
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] and c[:3] in to:
                px[x, y] = to[c[:3]] + (255,)
    return im


# Art review 2026-12-11 (1): the reference holds pure black (#000000, 514 px), so 37 px of the soil's edge snapped to it beside the
# #19100f outline; on the ground they become the soft brown outline (brief §0; the start village's tiles do the same)
GROUND_OUTLINE = (0x3F, 0x22, 0x1F)


def outline_ground(im):
    im.putdata([GROUND_OUTLINE + (255,) if c == (0, 0, 0, 255) else c for c in im.get_flattened_data()])
    return im


# Polish 3 (art review 2026-12-11 (1)'s rest): a field's long straight edge repeated one 16 px edge tile. Under the Wang set's 4x4 tiles
# go SOIL_EDGE_BLOCKS more 4x4 blocks holding only its four straight edges with other teeth (tools/art/wang_edges.py: the tile's own band
# laid the other way round along the edge, then its sibling's across the diagonal), the rest of each block empty; TilesetBuilder adds
# each as another candidate of its tile's corners (game/world/tileset_builder.gd _add_wang_variants), the JSON stays the 16 tiles. The
# soil's furrows run across, so on the soil's side only SOIL_REACH px of a laid band are taken, the rest is the all-soil tile at that pixel.
sys.path.insert(0, str(REPO / "tools" / "art"))
from wang_edges import STRAIGHT, EDGE_VARIANTS, edge_variant  # noqa: E402
SOIL_REACH = 2  # by eye: the edge's dark rim and the clods against the grass
# R85 (사람이 정함: the field's long top edge still beat every 16 px): two more blocks, the tile's own band turned 5 and 11 px along it
SOIL_EDGE_VARIANTS = EDGE_VARIANTS + ["shift5", "shift11"]


def soil_edges(sheet, meta):
    at = {}
    for t in meta["tileset_data"]["tiles"]:
        c, bb = t["corners"], t["bounding_box"]
        at["".join("L" if c[k] == "lower" else "U" for k in ("NW", "NE", "SW", "SE"))] = (bb["x"], bb["y"])
    def cut(name):
        x, y = at[name]
        return sheet.crop((x, y, x + 16, y + 16))
    out = Image.new("RGBA", (sheet.width, sheet.height * (1 + len(SOIL_EDGE_VARIANTS))))
    out.paste(sheet, (0, 0))
    for n, how in enumerate(SOIL_EDGE_VARIANTS, 1):
        for kind in STRAIGHT:
            out.paste(edge_variant(cut, kind, how, SOIL_REACH), (at[kind][0], at[kind][1] + sheet.height * n))
    return out


def tiles():
    meta_s = json.loads((SRC / "ts_soil.json").read_text(encoding="utf-8"))
    meta_a = json.loads((SRC / "ts_ash.json").read_text(encoding="utf-8"))
    soil = soil_edges(outline_ground(snap(Image.open(SRC / "ts_soil.png"))), meta_s)
    ash = ash_ramp(snap(Image.open(SRC / "ts_ash.png")), meta_a)
    save(soil, "tiles_grass-soil_f01.png")
    save(ash, "tiles_grass-ash_f01.png")
    (OUT / "tiles_grass-soil_f01.json").write_text(json.dumps(meta_s, ensure_ascii=False, indent=1), encoding="utf-8", newline="\n")
    (OUT / "tiles_grass-ash_f01.json").write_text(json.dumps(meta_a, ensure_ascii=False, indent=1), encoding="utf-8", newline="\n")
    grass = tile_of(soil, meta_s, "upper")
    dirt = tile_of(soil, meta_s, "lower")
    dust = tile_of(ash, meta_a, "lower")
    # variants = the pure tile and its mirror images (the furrows run across, so the soil only flips left-right)
    fl, ft = Image.Transpose.FLIP_LEFT_RIGHT, Image.Transpose.FLIP_TOP_BOTTOM
    for i, im in enumerate([grass, grass.transpose(fl), grass.transpose(ft), grass.transpose(fl).transpose(ft)], 1):
        save(im, f"tiles_grass_var_{i}_f01.png")
    soil_vars = [dirt, dirt.transpose(fl)]
    for i, im in enumerate(soil_vars, 1):
        save(im, f"tiles_soil_var_{i}_f01.png")
    for i, (marks, flip) in enumerate(zip(ASH_MARKS, [None, fl, ft]), 1):
        im = ash_marks(dust, marks)
        save(im.transpose(flip) if flip is not None else im, f"tiles_ash_var_{i}_f01.png")
    soil_colours = {c[:3] for c in dirt.get_flattened_data()} - {c[:3] for c in grass.get_flattened_data()}
    save(watered(soil, soil_colours), "tiles_grass-soil_f01_watered.png")
    for i, im in enumerate(soil_vars, 1):
        save(watered(im, soil_colours), f"tiles_soil_var_{i}_f01_watered.png")


# ---- player body: the puppet (actions.py build: rig.py, rig_parts.py, poses.py). Until 2-3 walk and idle came from src/body/ (../prompts.md §2)
def body():
    sys.path.insert(0, str(SRC.resolve()))
    import actions
    actions.build(list(actions.LAYOUT))


# ---- gatherables and decor (16px object batch b37210a5…, frames in src/obj16/f<i>.png), tree (fable-draft l0) and stump
# (32px batch 7b0d8fc4…, src/obj/f14.png). The gatherables keep their 16x16 canvas (drawn like the old 16x16 world pictures);
# the decor is trimmed to its opaque box.
ITEMS = {0: "wild_healing", 1: "wild_buff", 2: "wild_poison", 3: "mushroom_a", 4: "mushroom_b", 5: "mushroom_c",
         6: "mushroom_d", 7: "stone_a", 8: "stone_b", 10: "stone_mossy", 11: "mushroom_ash", 12: "stone_veined"}
# 9 and 13 were stone_c and stone_mould: drawn by hand since (05-ui/fable-icons/src/redrawn.py --copy writes them here and into the game).
# Ground decor (view only, world/decor_view.gd): grass tufts first (decor_f01_1..2), then a pebble, flowers, leaves, a fern;
# snapped to the reference palette like the tiles (the dark grass clump f16 and the twig f28 stood out, so they are left out).
DECOR = [14, 15, 26, 17, 18, 19, 20, 21, 24, 25, 29, 22, 23]
TREE_SRC = OUT.parent / "fable-draft" / "props_large" / "l0.png"
# The oak's trunk base in its 96x96 canvas (measured: lowest opaque row 92, the trunk's middle at the ground column 57).
TREE_BOTTOM, TREE_CENTRE = 92, 57


def trim(im):
    return im.crop(im.getbbox())


def violet_veins(im):
    """The veined stone's veins came out blue; brief §5.6 R19 / §4 corruption = thin violet veins."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and b > r + 30 and b > g + 20:
                px[x, y] = (int(b * 0.78), int(g * 0.55), b, a)
    return im


# Quality pass 1211 (art review #10: the ash mushroom was grey on the HUD slot's grey; its icon is this picture, R70): the caps' upper
# edge (a light cap pixel under the outline or the air) in a pale cool white, so the three caps read at 1x.
CAP_EDGE = (230, 229, 244)   # #e6e5f4, the pale of item_stone_mould (in the icons' palette already)


def ash_caps_lit(im):
    src = im.copy().load()
    px = im.load()

    def luma(c):
        return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]

    for y in range(1, im.height):
        for x in range(im.width):
            c, up = src[x, y], src[x, y - 1]
            if c[3] and luma(c) >= 140 and (up[3] < 128 or luma(up) < 60):
                px[x, y] = CAP_EDGE + (c[3],)
    return im


def objects():
    for i, name in ITEMS.items():
        im = Image.open(SRC / "obj16" / f"f{i}.png").convert("RGBA")
        if name == "stone_veined":
            im = violet_veins(im)
        if name == "mushroom_ash":
            im = ash_caps_lit(im)
        save(im, f"item_{name}_f01.png")
    # snapped without REMAP: the ground's grass is lifted one step, so the tufts stay a step darker than it, as in the reference
    decor = [snap(trim(Image.open(SRC / "obj16" / f"f{i}.png").convert("RGBA")), remap=False) for i in DECOR]
    for n, im in enumerate(decor, 1):
        save(im, f"decor_f01_{n}.png")
    tree = Image.open(TREE_SRC).convert("RGBA")
    save(tree, "tree_f01.png")
    stump_art = trim(Image.open(SRC / "obj" / "f14.png").convert("RGBA"))
    stump = Image.new("RGBA", tree.size, (0, 0, 0, 0))
    stump.alpha_composite(stump_art, (TREE_CENTRE - stump_art.width // 2, TREE_BOTTOM + 1 - stump_art.height))
    save(stump, "stump_f01.png")


PREVIEWS = {"ingame_f01.png"}  # a game screen kept for the record (prompts.md §6), not an art file of the game


def copy():
    """Byte copies of the outputs into game/art/fable/ (test_actors compares md5), the previews left out."""
    GAME.mkdir(parents=True, exist_ok=True)
    for p in sorted(OUT.iterdir()):
        if p.is_file() and p.suffix in (".png", ".json") and p.name not in PREVIEWS:
            shutil.copyfile(p, GAME / p.name)
            print("copied", p.name)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("tiles", "all"):
        tiles()
    if what in ("body", "all"):
        body()
    if what in ("objects", "all"):
        objects()
    if "--copy" in sys.argv:
        copy()
