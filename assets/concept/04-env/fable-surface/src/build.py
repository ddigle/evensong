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
# by brightness, darkest first.
ASH_RAMP = [(46, 40, 52), (74, 66, 80), (110, 102, 112), (149, 142, 140), (196, 188, 172)]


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


def tiles():
    meta_s = json.loads((SRC / "ts_soil.json").read_text(encoding="utf-8"))
    meta_a = json.loads((SRC / "ts_ash.json").read_text(encoding="utf-8"))
    soil = snap(Image.open(SRC / "ts_soil.png"))
    ash = ash_ramp(snap(Image.open(SRC / "ts_ash.png")), meta_a)
    save(soil, "tiles_grass-soil_f01.png")
    save(ash, "tiles_grass-ash_f01.png")
    (OUT / "tiles_grass-soil_f01.json").write_text(json.dumps(meta_s, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / "tiles_grass-ash_f01.json").write_text(json.dumps(meta_a, ensure_ascii=False, indent=1), encoding="utf-8")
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
    for i, im in enumerate([dust, dust.transpose(fl), dust.transpose(ft)], 1):
        save(im, f"tiles_ash_var_{i}_f01.png")
    soil_colours = {c[:3] for c in dirt.get_flattened_data()} - {c[:3] for c in grass.get_flattened_data()}
    save(watered(soil, soil_colours), "tiles_grass-soil_f01_watered.png")
    for i, im in enumerate(soil_vars, 1):
        save(watered(im, soil_colours), f"tiles_soil_var_{i}_f01_watered.png")


# ---- player body (character fe8931d5…, src/body/ = its ZIP): walk 6 and idle 4, rows south / east / north, 32 cells
BODY = SRC / "body" / "Idle"
DIRS = ["south", "east", "north"]
# The south walk drew the reference villager's held bundle as an unoutlined grey blob left of the body: in each row, opaque
# pixels left of the first outline pixel are cleared when they are these greys.
BLOB = {(108, 93, 88), (130, 113, 100)}


def dark(c):
    return c[3] and sum(c[:3]) < 120


def strip_blob(im):
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if not c[3]:
                continue
            if dark(c):
                break
            if c[:3] in BLOB:
                px[x, y] = (0, 0, 0, 0)
    return im


def drop_specks(im):
    """Clears every opaque island (8-connected) but the largest: what is left of the blob after strip_blob."""
    px = im.load()
    seen, islands = set(), []
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] and (x, y) not in seen:
                stack, island = [(x, y)], []
                seen.add((x, y))
                while stack:
                    cx, cy = stack.pop()
                    island.append((cx, cy))
                    for nx in (cx - 1, cx, cx + 1):
                        for ny in (cy - 1, cy, cy + 1):
                            if 0 <= nx < im.width and 0 <= ny < im.height and px[nx, ny][3] and (nx, ny) not in seen:
                                seen.add((nx, ny))
                                stack.append((nx, ny))
                islands.append(island)
    islands.sort(key=len)
    for island in islands[:-1]:
        for q in island:
            px[q] = (0, 0, 0, 0)
    return im


def head_rows(base):
    """Rows of the head: from the top of the figure to just under the chin (half the figure's height)."""
    l, t, r, b = base.getbbox()
    return t, t + (b - t) // 2


def lock_head(base, f):
    """The base picture's head pasted into frame f at the shift that matches it best (face pixels stay the same)."""
    t, m = head_rows(base)
    bp, fp = base.load(), f.load()
    best = None
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            n = sum(1 for y in range(t, m) for x in range(32) if bp[x, y][3] and 0 <= x + dx < 32
                    and fp[x + dx, y + dy] != bp[x, y])
            if best is None or n < best[0]:
                best = (n, dx, dy)
    _, dx, dy = best
    out = f.copy()
    op = out.load()
    for y in range(t, m):
        for x in range(32):
            X, Y = x + dx, y + dy
            if 0 <= X < 32 and 0 <= Y < 32:
                op[X, Y] = bp[x, y]
    return out


def body():
    sheets = {"walk": (6, "walk6"), "idle": (4, "idle")}
    for name, (n, folder) in sheets.items():
        sheet = Image.new("RGBA", (32 * n, 32 * len(DIRS)), (0, 0, 0, 0))
        for row, d in enumerate(DIRS):
            base = Image.open(BODY / "rotations" / f"{d}.png").convert("RGBA")
            frames = [Image.open(BODY / "animations" / folder / d / f"frame_{i:03d}.png").convert("RGBA") for i in range(n)]
            frames = [drop_specks(lock_head(base, strip_blob(f))) for f in frames]
            # feet on row 31 (● R26), the lowest row of this direction's walk and idle frames
            bottoms = [Image.open(p).getbbox()[3] for p in (BODY / "animations").glob(f"*/{d}/*.png")]
            dy = 32 - max(bottoms)
            for i, f in enumerate(frames):
                sheet.alpha_composite(f, (32 * i, 32 * row + dy), (0, 0, 32, 32 - dy))
        save(sheet, f"body_f01_{name}.png")


# ---- gatherables and decor (16px object batch b37210a5…, frames in src/obj16/f<i>.png), tree (fable-draft l0) and stump
# (32px batch 7b0d8fc4…, src/obj/f14.png). The gatherables keep their 16x16 canvas (drawn like the old 16x16 world pictures);
# the decor is trimmed to its opaque box.
ITEMS = {0: "wild_healing", 1: "wild_buff", 2: "wild_poison", 3: "mushroom_a", 4: "mushroom_b", 5: "mushroom_c",
         6: "mushroom_d", 7: "stone_a", 8: "stone_b", 9: "stone_c", 10: "stone_mossy", 11: "mushroom_ash", 12: "stone_veined",
         13: "stone_mould"}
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


def objects():
    for i, name in ITEMS.items():
        im = Image.open(SRC / "obj16" / f"f{i}.png").convert("RGBA")
        if name == "stone_veined":
            im = violet_veins(im)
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


def copy():
    """Byte copies of the outputs into game/art/fable/ (test_actors compares md5)."""
    GAME.mkdir(parents=True, exist_ok=True)
    for p in sorted(OUT.iterdir()):
        if p.is_file() and p.suffix in (".png", ".json"):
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
