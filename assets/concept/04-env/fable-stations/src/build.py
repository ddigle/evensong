# 새 화풍(● R67·R70) 제작 설비·창고 상자·랜턴·자루·건설 조각 만들기. 입력은 raw/의 PixelLab 결과(id는 ../prompts.md), 출력은 ../ 의 PNG.
# 실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-stations/src/build.py [stations|small|pieces|icons|all] [--copy]
# --copy: ../*_f01*.png을 바이트 그대로 game/art/fable/stations/로 복사한다(test_actors가 md5를 비교).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable stations, the storage chest (closed / open), the ground lantern, the lantern post, the sack and the build sheet."""
import shutil, sys
from PIL import Image
import icons, pieces
from kit import OUT, OUTL, REPO, THINGS, luma, raw, rgb, save, snap, solid

GAME = REPO / "game" / "art" / "fable" / "stations"
GAME_FILES = ["workbench_f01.png", "anvil_f01.png", "relic_bench_f01.png", "alchemy_table_f01.png", "storage_chest_f01.png",
              "storage_chest_open_f01.png", "lantern_f01.png", "lantern_f01_emissive.png", "lantern_post_f01.png", "lantern_post_f01_emissive.png",
              "sack_f01.png", "build_f01.png"]


# ---- tools
def drop_rows(im, rows):
    """The picture without these rows (a piece made shorter without a resize, so every pixel left is the drawn one)."""
    keep = [y for y in range(im.height) if y not in rows]
    out = Image.new("RGBA", (im.width, len(keep)))
    for i, y in enumerate(keep):
        out.paste(im.crop((0, y, im.width, y + 1)), (0, i))
    return out


def widen(im, at, n):
    """Column `at` repeated n more times."""
    out = Image.new("RGBA", (im.width + n, im.height))
    out.paste(im.crop((0, 0, at, im.height)), (0, 0))
    for i in range(n + 1):
        out.paste(im.crop((at, 0, at + 1, im.height)), (at + i, 0))
    out.paste(im.crop((at + 1, 0, im.width, im.height)), (at + 1 + n, 0))
    return out


def stamp(im, x0, y0, rows, colours):
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                im.putpixel((x0 + x, y0 + y), solid(colours[ch]))


# The generated oranges come down to the village's wood (its bench, its crates): less red, and no plank as bright as the lamps.
WOOD = {rgb("bf5e3d"): rgb("ae7344"), rgb("8a4032"): rgb("734430"), rgb("e99e4d"): rgb("c98a50"), rgb("f6c567"): rgb("dfa565"),
        rgb("cc8630"): rgb("ae7344"), rgb("d8a943"): rgb("c98a50")}

RED = {rgb("8a4032"): rgb("734430")}

# ---- stations: one canvas for all (CANVAS, the picture centred, its opaque bottom row on BOTTOM), so FixtureView.furniture_origin stands
# them on the old footprints with the bottom outline on the footprint's last pixel row.
CANVAS = (48, 48)
BOTTOM = 45


def stand(im, canvas=CANVAS, bottom=BOTTOM):
    """The picture's opaque box centred on the canvas, standing on row `bottom`."""
    im = im.crop(im.getbbox())
    out = Image.new("RGBA", canvas)
    out.paste(im, ((canvas[0] - im.width) // 2, bottom + 1 - im.height))
    return out


def workbench():
    return stand(drop_rows(snap(raw("a1"), WOOD), {30, 31}))


def anvil():
    """The hammer leaning on the right went over the two tiles' edge: the stump's right side is its left side mirrored, a step darker."""
    im = snap(raw("a13"), {**RED, rgb("c43a2c"): rgb("915c3e"), rgb("8e2a22"): rgb("582e26"), rgb("bf5e3d"): rgb("915c3e")})
    darker = {rgb("c7a482"): rgb("a08973"), rgb("ae7344"): rgb("915c3e"), rgb("915c3e"): rgb("734430"), rgb("734430"): rgb("582e26"),
              rgb("d7804e"): rgb("ae7344"), rgb("d8bf96"): rgb("c7a482"), rgb("e8d3ab"): rgb("c7a482")}
    for y in range(26, im.height):
        for x in range(33, im.width):
            m = 49 - x
            c = im.getpixel((m, y)) if m >= 0 else (0, 0, 0, 0)
            if y <= 32 and x == 33:
                c = solid(rgb("ae7344")) if y > 27 else im.getpixel((x, y))
            im.putpixel((x, y), solid(darker.get(c[:3], c[:3])) if c[3] else c)
    return stand(drop_rows(im, {37, 38, 40, 41, 42}))


CANDLE = ["..kkkk..", "..kwwk..", "..kwsk..", "..kwsk..", "..kwsk..", "..kwsk..", "..kwsk..", "..kssk..", ".kgssgk.", "kgGggddk", ".kkkkkk."]
CANDLE_COL = {"k": OUTL, "w": rgb("e8d3ab"), "s": rgb("c7a482"), "g": rgb("d8a943"), "G": rgb("f6c567"), "d": rgb("cc8630")}


def relic_bench():
    """The drawn candle was grey on the cream cloth: a wax candle in a gold dish in its place (its flame is FixtureView's)."""
    im = snap(raw("a4"))
    cloth, hem = im.getpixel((32, 18)), im.getpixel((32, 14))
    for y in range(9, 22):
        for x in range(34, 42):
            im.putpixel((x, y), (0, 0, 0, 0) if y < 14 else hem if y == 14 else cloth)
    stamp(im, 34, 11, CANDLE, CANDLE_COL)
    return stand(drop_rows(im, {29, 30, 33}))


# The drawn still stood 20 px high and hid whoever was behind the table's left half: a squat one in its place, no higher than the bottles, in red
# copper instead of the wood's and the hair's brown. From column 6, row 16; v and w are the table's top behind it, f H i the flask's neck.
STILL = """
.....OOO..........
....OhamOOOOOOOOO.
....OamnaaaaaammnO
OOOOOmmnOOOOOOOaaO
wwOaaammnnOwwwOffO
wOaHhaammmnOwwOiiO
wOahhaammmnOwwOHfO
vOaaaammmnnOvOffff
wOnnnnnnnneOO.....
wOmammmmnneOO.....
wvOmmmnnneOwO.....
wwvOnnneeOwwvO....
wwwvOOOOOvwwwvOOOO
"""
STILL_COL = {"O": OUTL, "H": rgb("e8d3ab"), "h": rgb("e99e4d"), "a": rgb("d7804e"), "m": rgb("bf5e3d"), "n": rgb("8a4032"), "e": rgb("582e26"),
             "w": rgb("ae7344"), "v": rgb("734430"), "f": rgb("b9c6bd"), "i": rgb("9c948c")}


def alchemy_table():
    im = stand(drop_rows(snap(raw("a7"), RED), {26, 41}))
    im.paste((0, 0, 0, 0), (7, 0, 24, 19))
    stamp(im, 6, 16, STILL.strip("\n").split("\n"), STILL_COL)
    return stand(drop_rows(im, {32, 44}))      # as high as the relic bench: the front board and the legs a row shorter


def chest_parts():
    """a10 in two: the lid (rows 15..31) and the box (32..45), both a little lower than drawn."""
    im = snap(raw("a10"), RED)
    return drop_rows(im.crop((0, 15, 48, 32)), {8, 9, 10}), drop_rows(im.crop((0, 32, 48, 46)), {8, 9})


def stack(*ims):
    out = Image.new("RGBA", (48, sum(i.height for i in ims)))
    y = 0
    for im in ims:
        out.paste(im, (0, y))
        y += im.height
    return out


def chest():
    return stand(stack(*chest_parts()))


def chest_open():
    """The same box, pixel for pixel, with a12's goods and raised lid behind it (a12 is 3 px narrower: its middle column is repeated). The lid
    lies far back (7 of its 17 rows) and the goods sit behind the front rim, so the picture is only 2 px taller than the shut chest: whoever
    opens it from the north stays in sight (with the lid as drawn, 13 px taller, the player was gone)."""
    box = chest_parts()[1]
    im = snap(raw("a12"), RED)
    lid = drop_rows(widen(im.crop((0, 5, 45, 22)), 24, 3), {4, 5, 6, 8, 9, 10, 11, 13, 14, 15})
    inside = drop_rows(widen(im.crop((0, 22, 45, 35)), 24, 3), {1, 8, 9, 10})
    return stand(stack(lid, inside, box))


def stations():
    for name, make in (("workbench", workbench), ("anvil", anvil), ("relic_bench", relic_bench), ("alchemy_table", alchemy_table),
                       ("storage_chest", chest), ("storage_chest_open", chest_open)):
        save(make(), f"{name}_f01.png")
    a, b = chest(), chest_open()
    rows = [y for y in range(48) if a.crop((0, y, 48, y + 1)).tobytes() == b.crop((0, y, 48, y + 1)).tobytes() and a.crop((0, y, 48, y + 1)).getbbox()]
    print("chest closed / open: same pixels in rows %d..%d (the box)" % (rows[0], rows[-1]))


# ---- small things
# The lamps' glass: what the snap made grey or cream goes back to light.
GLASS = {rgb("c4bbae"): rgb("f5d972"), rgb("e8d3ab"): rgb("f5d972"), rgb("d8bf96"): rgb("f6c567"), rgb("b9c6bd"): rgb("f5d972"),
         rgb("c7a482"): rgb("f6c567")}


# The sack: burlap steps in place of the stone and steel greys.
GREYS = {rgb(h) for h in ("c4bbae", "9c948c", "77706c", "827164", "6c5d58", "a08973", "c7a482", "534445")}
BURLAP = [rgb(h) for h in ("d9b381", "bb905f", "916a45")]


def glass(im, box):
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            c = im.getpixel((x, y))
            if c[3] and c[:3] in GLASS:
                im.putpixel((x, y), solid(GLASS[c[:3]]))
    return im


def emissive(im, box):
    """White where the lamp's glass shines (warm and bright, inside `box`), for the unshaded glow."""
    out = Image.new("RGBA", im.size)
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            c = im.getpixel((x, y))
            if c[3] and luma(c) >= 140 and c[0] > c[2] + 60:
                out.putpixel((x, y), (255, 255, 255, 255))
    return out


def grounded(im):
    """The bottom row closed with the outline, and the dark pixels of the silhouette in its colour (drawn open, or in brown, on the post and the
    sack)."""
    out = im.copy()
    bottom = im.getbbox()[3] - 1
    for y in range(im.height):
        for x in range(im.width):
            c = im.getpixel((x, y))
            edge = any(im.getpixel((x + dx, y + dy))[3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) if c[3] else False
            if c[3] and (y == bottom or edge and luma(c) < 50):
                out.putpixel((x, y), solid(OUTL))
    return out


def small():
    lantern = glass(stand(snap(raw("b0")), (24, 24), 21), (8, 10, 16, 19))
    save(lantern, "lantern_f01.png")
    save(emissive(lantern, (8, 10, 16, 19)), "lantern_f01_emissive.png")
    post = raw("a15")
    box = post.getbbox()
    post.paste((0, 0, 0, 0), (0, box[3] - 1, 48, box[3]))  # one stray pixel under the stone foot
    post = grounded(glass(stand(snap(post), (32, 48), 46), (12, 9, 20, 18)))
    save(post, "lantern_post_f01.png")
    save(emissive(post, (12, 9, 20, 18)), "lantern_post_f01_emissive.png")
    save(grounded(stand(snap(raw("b10"), pal=[c for c in THINGS if c not in GREYS] + BURLAP), (24, 24), 20)), "sack_f01.png")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")] or ["all"]
    for name, make in (("stations", stations), ("small", small), ("pieces", pieces.build), ("icons", icons.icons)):
        if name in args or "all" in args:
            make()
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for f in GAME_FILES:
            shutil.copyfile(OUT / f, GAME / f)
        print("copied", len(GAME_FILES), "files")


main()
