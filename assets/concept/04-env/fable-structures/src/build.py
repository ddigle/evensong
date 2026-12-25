# 2-3 새 화풍(● R70) 제단·던전 입구·작물 그림 만들기. 입력은 이 폴더(src/)의 PixelLab 결과(id는 ../prompts.md), 출력은 ../ 의 PNG.
# 실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-structures/src/build.py [altar|raise|tiers|entrance|crops|compare|all] [--copy]
# --copy: 게임 파일(GAME_FILES)을 바이트 그대로 game/art/fable/로 복사한다(test_actors가 md5를 비교). compare와 tiers는 비교 그림만 만든다.
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable altar (tier 0 / 1 / 2, lit / unlit) and its raise flare, the dungeon entrance and its ash decal, and the crop sheets (dry / wet)."""
import json, random, shutil, sys
from collections import Counter
from pathlib import Path
from PIL import Image

SRC = Path(__file__).parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable"
REF = OUT.parent / "fable-draft" / "village_front_v01.png"
GAME_FILES = ["altar_f01.png", "altar_f01_unlit.png", "altar_up1_f01.png", "altar_up1_f01_unlit.png", "altar_up2_f01.png",
              "altar_up2_f01_unlit.png", "altar_raise_f01.png", "entrance_f01.png",
              "entrance_debris_f01.png", "crops_f01_sheet.png", "crops_f01_sheet_wet.png"]

OUTLINE = (25, 16, 15)     # the north star's outline (#19100f)
MIN_LUMA = 148.0           # Config.FLAME_MIN_LUMA: a lit/unlit difference this bright is a flame (LightGen.emissive_mask)
LIFE_MAX = 215             # brief §5.7: life-side highlights at most this bright, so the altar's flames are the brightest


def luma(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


PAL = [c for c, _ in Counter(Image.open(REF).convert("RGB").get_flattened_data()).most_common()]


def nearest(c, pal=PAL):
    return min(pal, key=lambda p: 2 * (p[0] - c[0]) ** 2 + 4 * (p[1] - c[1]) ** 2 + 3 * (p[2] - c[2]) ** 2)


def snap(im, remap=None, pal=PAL):
    im = im.convert("RGBA")
    px = im.load()
    cache = {}
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3]:
                if c[:3] not in cache:
                    n = nearest(c[:3], pal)
                    cache[c[:3]] = (remap or {}).get(n, n)
                px[x, y] = cache[c[:3]] + (255,)
    return im


def save(im, name):
    p = OUT / name
    im.save(p)
    print("wrote", p.relative_to(REPO))
    return p


def put(im, x, y, c):
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), tuple(c) + (255,) if len(c) == 3 else tuple(c))


# ======================================================================================================================
# Altar. The same contract as altar_v04 / candA (game/world/altar.gd): tier 0 is 48x57 with its opaque rows 5..47 (the bottom
# outline on the footprint's last pixel row), the nine lamps' flames at LAMPS (Config.PRAYER_LAMP_FLAMES) 9 px each inside the 2 x 5,
# every lit/unlit difference inside BOX round its flame; tier 1 is 56x64 with the tier-0 body at (4, 7) and four candles whose flames
# are 4 px each in columns 5..8 / 46..49. Lit = unlit + flames (+ a warm glow kept under MIN_LUMA), stamped after the palette snap.
# The block: PixelLab candidate a0 (altar_raw/a0.png, 34x36) widened and deepened by repeating runs of its own columns and rows.
LAMPS = [(10, 8), (23, 8), (36, 8), (10, 18), (23, 18), (36, 18), (10, 28), (23, 28), (36, 28)]
BOX = (-4, -1, 9, 7)
# a0's pixels: x 7..40, y 6..41. Columns: a run copied in to widen it 34 -> 47; rows: the top outline, the top face (a run copied in
# to deepen it 18 -> 31 rows), then the front (17 rows of a0 cut to 11: the slab's edge, the dark line, the recessed panel, the gold
# base trim, the plinth, the outline).
A0_X0, A0_X1 = 7, 40
WIDEN_FROM, WIDEN_LEN = 14, 13
TOP_ROWS = list(range(6, 25))         # outline + top face
DEEPEN_FROM, DEEPEN_LEN = 11, 13
FRONT_ROWS = [25, 26, 29, 30, 31, 33, 36, 37, 38, 40, 41]
# After the snap: a0's light slab colour went to the reference's lightest stone; the top is the well's mid stone instead (so the lamps
# and the flames read on it and a warm glow fits under MIN_LUMA), and the gold's two brightest steps come down to LIFE_MAX.
ALTAR_REMAP = {(199, 164, 130): (160, 137, 115), (251, 225, 121): (246, 197, 103), (249, 237, 213): (246, 197, 103),
               (243, 174, 148): (246, 197, 103)}
STONE = (160, 137, 115)     # #a08973 the top
STONE_DARK = (130, 113, 100)  # #827164 seams, clusters
STONE_LIGHT = (199, 164, 130)  # #c7a482 a seam's lit lip, clusters
GLOW = (176, 136, 88)        # the stone warmed by a flame (luma 142, under MIN_LUMA)
# The lamp (a small terracotta oil lamp seen from the front), relative to its flame's top-left: rows +3..+8, columns -3..+4.
LAMP = [
    "..OrrO..",
    ".OhrrhO.",
    "OccccccO",
    "OdccccdO",
    ".OOOOOO.",
    "..ssss..",
]
LAMP_COL = {"O": (63, 34, 31), "r": (63, 34, 31), "c": (191, 94, 61), "h": (215, 128, 78), "d": (138, 64, 50)}
OIL = (63, 34, 31)           # the unlit lamp's oil (where the flame's base is when lit)
WICK = (25, 16, 15)
LIP_LIT = (204, 134, 48)     # #cc8630 the lip catching the flame (luma 145)
# The flame, 9 px of the 2 x 5 (column 0..1, row 0..4).
FLAME = {(0, 0): (246, 197, 103), (0, 1): (251, 225, 121), (1, 1): (246, 197, 103), (0, 2): (249, 237, 213), (1, 2): (249, 237, 213),
         (0, 3): (249, 237, 213), (1, 3): (251, 225, 121), (0, 4): (246, 197, 103), (1, 4): (216, 169, 67)}


def widen(im):
    """Columns: a0's own run WIDEN_FROM.. repeated once more right after it."""
    w = im.width + WIDEN_LEN
    out = Image.new("RGBA", (w, im.height))
    cut = WIDEN_FROM + WIDEN_LEN
    out.paste(im.crop((0, 0, cut, im.height)), (0, 0))
    out.paste(im.crop((WIDEN_FROM, 0, cut, im.height)), (cut, 0))
    out.paste(im.crop((cut, 0, im.width, im.height)), (cut + WIDEN_LEN, 0))
    return out


def altar_body():
    a0 = Image.open(SRC / "altar_raw" / "a0.png").convert("RGBA")
    rows = TOP_ROWS[:]
    k = rows.index(DEEPEN_FROM)
    rows = rows[:k + DEEPEN_LEN] + rows[k:k + DEEPEN_LEN] + rows[k + DEEPEN_LEN:]
    rows += FRONT_ROWS
    assert len(rows) == 43, len(rows)
    tall = Image.new("RGBA", (A0_X1 - A0_X0 + 1, len(rows)))
    for i, y in enumerate(rows):
        tall.paste(a0.crop((A0_X0, y, A0_X1 + 1, y + 1)), (0, i))
    body = snap(widen(tall), ALTAR_REMAP)
    assert body.size == (47, 43), body.size
    canvas = Image.new("RGBA", (48, 57))
    canvas.paste(body, (0, 5))
    return canvas


# Quality pass 1211 (art review #7: the altar read as a tray): the slabs are laid in three courses with their joints staggered (not the lamp
# grid), each slab one of three stones (SLABS); the 1 px gold trim (a0's gold, #f6c567, near white under the altar's light) is ochre and worn
# through in places (TRIM_HI on the lit north and west runs and the front's top, TRIM_LO on the shaded ones); the nine lamps differ a little
# (LAMP_LOOKS). All of it in the unlit picture, so lit = unlit + flames as before.
SLAB_B = (151, 129, 108)     # a slab a half step darker (luma 133)
SLAB_C = (171, 147, 122)     # and one a half step lighter (luma 151)
SLABS = [STONE, SLAB_B, SLAB_C]
TRIM_HI, TRIM_LO = (201, 147, 43), (156, 106, 31)   # #c9932b, #9c6a1f (brief §4 faith ochres)
TRIM_DK = (111, 74, 24)
A0_GOLD = (246, 197, 103)
# The courses (rows y0..y1 of the top face) and where their slabs end (a joint column); the courses' joints run on rows 17 and 27.
COURSES = [(8, 16, [13, 27, 38]), (18, 26, [8, 19, 31, 41]), (28, 36, [15, 24, 35])]


def stone_at(im, x, y):
    c = im.getpixel((x, y))
    return c[3] and c[:3] in (STONE, STONE_DARK, STONE_LIGHT, SLAB_B, SLAB_C)


def seams(im):
    """The top as three courses of slabs of uneven width, each slab its own stone, a dark joint between (a lit lip under the course
    joints), broken here and there."""
    rnd = random.Random(7)
    k = 0
    for y0, y1, joints in COURSES:
        edges = [4] + joints + [44]
        for i in range(len(edges) - 1):
            tone = SLABS[(k * 2 + i) % 3]
            k += 1
            for y in range(y0, y1 + 1):
                for x in range(edges[i], edges[i + 1]):
                    if im.getpixel((x, y))[3] and im.getpixel((x, y))[:3] == STONE:
                        put(im, x, y, tone)
        for sx in joints:
            for y in range(y0, y1 + 1):
                if stone_at(im, sx, y) and rnd.random() > 0.12:
                    put(im, sx, y, STONE_DARK)
    for sy in (17, 27):
        for x in range(4, 44):
            if stone_at(im, x, sy) and rnd.random() > 0.12:
                put(im, x, sy, STONE_DARK)
                if stone_at(im, x, sy + 1) and rnd.random() > 0.3:
                    put(im, x, sy + 1, STONE_LIGHT)


def trim(im):
    """a0's gold trim in ochre: the light one on the top's north and west runs and on the front, the dark one on its east and south runs;
    about one pixel in seven worn through to the stone under it."""
    rnd = random.Random(13)
    cells = [(x, y) for y in range(im.height) for x in range(im.width) if im.getpixel((x, y))[3] and im.getpixel((x, y))[:3] == A0_GOLD]
    top = [q for q in cells if q[1] < 38]
    x0, x1 = min(x for x, _ in top), max(x for x, _ in top)
    y0, y1 = min(y for _, y in top), max(y for _, y in top)
    for x, y in cells:
        if y >= 38:
            c = TRIM_HI if (x * 5 + y) % 11 else TRIM_LO
        elif x >= x1 - 1 or y >= y1 - 1:
            c = TRIM_LO
        else:
            c = TRIM_HI if x <= x0 + 1 or y <= y0 + 1 else TRIM_LO
        if rnd.random() < 0.14 and y < 38:
            c = STONE_DARK if x >= x1 - 1 or y >= y1 - 1 else STONE
        put(im, x, y, c)


def clusters(im, boxes):
    """A few small clusters of darker / lighter stone on the slabs (chunky texture), away from the lamps."""
    rnd = random.Random(11)
    shapes = [[(0, 0), (1, 0)], [(0, 0), (1, 0), (0, 1)], [(0, 0), (0, 1)], [(0, 0)]]
    n = 0
    while n < 14:
        x, y = rnd.randint(4, 43), rnd.randint(8, 36)
        if any(bx - 1 <= x <= bx + bw and by - 1 <= y <= by + bh for bx, by, bw, bh in boxes):
            continue
        col = STONE_DARK if n % 3 else STONE_LIGHT
        cells = [(x + dx, y + dy) for dx, dy in rnd.choice(shapes)]
        if all(im.getpixel(p)[:3] in SLABS and im.getpixel(p)[3] for p in cells):
            for p in cells:
                put(im, p[0], p[1], col)
            n += 1


def lamp_boxes(shift=(0, 0)):
    return [(fx + shift[0] + BOX[0], fy + shift[1] + BOX[1], BOX[2], BOX[3]) for fx, fy in LAMPS]


# Quality pass 1211: the nine lamps differ a little: their clay (one of three), which side of the lip catches the light, a chipped rim.
LAMP_CLAYS = [(191, 94, 61), (176, 84, 56), (199, 110, 66)]
LAMP_LOOKS = [(0, "lr", False), (1, "l", False), (2, "r", True), (1, "lr", False), (0, "l", False), (2, "", False), (0, "r", False),
              (2, "lr", True), (1, "l", False)]   # (clay, lit lip sides, chipped), lamp by lamp in LAMPS order


def draw_lamp(im, fx, fy, look=(0, "lr", False)):
    clay, lips, chipped = look
    cols = dict(LAMP_COL, c=LAMP_CLAYS[clay])
    for r, line in enumerate(LAMP):
        for c, ch in enumerate(line):
            if ch == ".":
                continue
            x, y = fx - 3 + c, fy + 3 + r
            if ch == "s":
                if stone_at(im, x, y):
                    put(im, x, y, STONE_DARK)  # its shadow on the slab
                continue
            if ch == "h" and "lr"[c > 3] not in lips:
                ch = "c"
            if chipped and (r, c) == (1, 6):
                ch = "c"  # a chip out of the rim's right shoulder
            put(im, x, y, cols[ch])
    for dx in (0, 1):
        put(im, fx + dx, fy + 3, OIL)
        put(im, fx + dx, fy + 4, OIL)
    put(im, fx, fy + 3, WICK)


def light_lamp(im, fx, fy):
    """The lit lamp over the unlit one: the flame, the lip catching it, the stone warmed round it (all inside BOX)."""
    for (dx, dy), c in FLAME.items():
        put(im, fx + dx, fy + dy, c)
    for x in (fx - 1, fx + 2):  # the lip's inner pixels beside the flame base
        put(im, x, fy + 3, LIP_LIT)
    for dx, dy in [(-1, 1), (2, 1), (-1, 2), (2, 2), (0, -1), (1, -1), (-2, 2), (3, 2)]:
        if stone_at(im, fx + dx, fy + dy):
            put(im, fx + dx, fy + dy, GLOW)


def check_pair(lit, unlit, boxes, flames, extra_flame_cols=()):
    """The contract: every difference inside one box (or an extra flame column), flames >= MIN_LUMA exactly on the flame cells."""
    bright = 0
    for y in range(lit.height):
        for x in range(lit.width):
            a, b = lit.getpixel((x, y)), unlit.getpixel((x, y))
            if a == b or a[3] < 128 or b[3] < 128:  # LightGen.emissive_mask: opaque in both
                continue
            inside = sum(1 for bx, by, bw, bh in boxes if bx <= x < bx + bw and by <= y < by + bh)
            if luma(a) >= MIN_LUMA:
                bright += 1
                on = any(fx <= x < fx + 2 and fy <= y < fy + 5 for fx, fy in flames) or x in extra_flame_cols
                assert on, ("a bright difference off the flames", x, y)
            assert inside == 1 or x in extra_flame_cols, ("a difference outside the lamp boxes", x, y)
    return bright


def altar_tier0():
    unlit = altar_body()
    seams(unlit)
    trim(unlit)
    clusters(unlit, lamp_boxes())
    for (fx, fy), look in zip(LAMPS, LAMP_LOOKS):
        draw_lamp(unlit, fx, fy, look)
    lit = unlit.copy()
    for fx, fy in LAMPS:
        light_lamp(lit, fx, fy)
    n = check_pair(lit, unlit, lamp_boxes(), LAMPS)
    assert n == 81, n
    return lit, unlit


# Tier 1 (● R49 candA): a stone plinth under the tier-0 body (at (4, 7)), four gold candlesticks with ivory candles on its corners,
# an ivory cloth with a gold band and fringe over the front.
UP_BODY = (4, 7)
PLINTH = (1, 9, 54, 54)        # x0, y0 (its back edge above the body), x1, y_top_end: the top face rows y0..56, the front 57..62
WAX = (220, 204, 176)          # ivory wax (luma 206)
WAX_SHADE = (199, 164, 130)
GOLD = [(132, 107, 42), (182, 152, 62), (216, 169, 67), (246, 197, 103)]  # dark .. light
# Quality pass 1211: the cloth one step darker (its light was #dcccb0, near white #fff0cd under the altar's light by day); its light now
# luma 178, about 209 lit (under LIFE_MAX). Its bands and fringe in the trim's ochre (TRIM_*), not bright gold.
IVORY = [(150, 128, 107), (178, 152, 124), (196, 175, 147)]               # cloth shade .. light
CANDLE_FLAME = {(1, 0): (251, 225, 121), (0, 1): (249, 237, 213), (1, 1): (249, 237, 213), (0, 2): (251, 225, 121)}  # 4 px, no colour of the body
# A candlestick, 4 wide, standing on a corner of the altar's top (as in candA): the flame (rows 0..2 over columns 1..2), the ivory
# candle, the gold cup, the stem, the foot. Lit / unlit differ only in the flame (and the wick it hides).
STICK = [
    "OwWO",
    "OwWO",
    "OwWO",
    "OwWO",
    "OLgO",
    ".Od.",
    ".Lg.",
    "OLgO",
    "LggD",
    "OOOO",
]


def plinth(im):
    x0, y0, x1, _ = PLINTH
    top0, top1, f1 = y0, 56, 62
    for y in range(top0, f1 + 1):
        for x in range(x0, x1 + 1):
            if y in (top0, f1) or x in (x0, x1):
                c = OUTLINE
            elif y <= top1:
                c = (199, 164, 130) if y == top0 + 1 else (160, 137, 115)
            elif y == top1 + 1:
                c = TRIM_LO if (x - x0) % 7 else TRIM_DK  # an ochre band along the plinth's top edge (quality pass 1211: was gold)
            elif y == f1 - 1:
                c = (83, 68, 69)
            else:
                c = (108, 93, 88) if (x + y // 2) % 9 else (83, 68, 69)  # the front: dark stone with joints
            put(im, x, y, c)
    put(im, x0, top0, (0, 0, 0, 0))
    put(im, x1, top0, (0, 0, 0, 0))


def candlestick(im, x, y_flame, lit):
    """A candlestick whose flame starts at row y_flame (the candle's top at y_flame + 3); its foot on row y_flame + 12."""
    cols = {"O": OUTLINE, "w": WAX, "W": WAX_SHADE, "L": GOLD[3], "g": GOLD[2], "d": GOLD[1], "D": GOLD[0]}
    for r, line in enumerate(STICK):
        for c, ch in enumerate(line):
            if ch != ".":
                put(im, x + c, y_flame + 3 + r, cols[ch])
    # The unlit picture keeps the flame's 4 cells opaque (a dark wick), so the game's mask (LightGen.emissive_mask: opaque in both)
    # counts them: the game shows only the lit picture outside the lamp boxes, so this wick is never seen.
    for (dx, dy), c in CANDLE_FLAME.items():
        put(im, x + 1 + dx, y_flame + dy, c if lit else WICK)


def cloth(im):
    """The ivory cloth over the front face: the gold band on top, the fringe at the bottom (rows 44..54 of the tier-1 picture)."""
    x0, x1, y0, y1 = 14, 41, 43, 53
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if x in (x0, x1) or y == y0:
                c = OUTLINE
            elif y in (y0 + 1, y0 + 2):
                c = TRIM_HI if y == y0 + 1 else TRIM_LO
            elif y == y1:
                c = TRIM_LO if x % 2 else OUTLINE  # the fringe
            elif y == y1 - 1:
                c = TRIM_DK
            else:
                c = IVORY[2] if x - x0 > 2 and x1 - x > 3 else IVORY[1]
                if (x - x0) % 7 == 0:
                    c = IVORY[1]  # its folds
            put(im, x, y, c)
    for x in (x0, x1):
        put(im, x, y1, (0, 0, 0, 0))


def altar_tier1(lit0, unlit0):
    out = []
    for body, lit in ((unlit0, False), (lit0, True)):
        im = Image.new("RGBA", (56, 64))
        plinth(im)
        im.alpha_composite(body.crop((0, 0, 48, 57)), UP_BODY)
        cloth(im)
        # the four candles on the corners of the altar's top: the back pair's feet on its back rim, the front pair's on its front edge
        for x in (4, 46):
            candlestick(im, x, 3, lit)
            candlestick(im, x, 30, lit)
        out.append(im)
    unlit, lit = out
    shifted = [(fx + UP_BODY[0], fy + UP_BODY[1]) for fx, fy in LAMPS]
    n = check_pair(lit, unlit, lamp_boxes(UP_BODY), shifted, extra_flame_cols=tuple(range(5, 9)) + tuple(range(46, 50)))
    assert n == 97, n
    return lit, unlit


# Tier 2 (R79: the saint's relic raises tier 1): tier 1's plinth in pale stone with a metal edge and gold corner plates, a wider cloth with the
# mended halo on it, four taller candles in metal sticks, and behind the lamps the saint's halo: the thick gold ring of the boss and of
# its relic (fable-saint, saint_relic_f01), whole again, its breaks closed with metal clamps, standing on the plinth as an arch. The
# canvas grows upward only (UP2_GROW rows): the same columns and the same bottom row as tier 1. The ring is open and wide enough (26 px inside)
# that a body standing right behind the altar's middle is seen whole through it. Polish 3: where the ring crosses a building drawn behind the
# altar (the chapel's door in the start village) the game draws its rows above the plinth (HALO_ROWS) see-through (world/altar.gd).
UP2_GROW = 23
UP2_BODY = (UP_BODY[0], UP_BODY[1] + UP2_GROW)
PALE = [(108, 93, 88), (130, 113, 100), (174, 154, 132), (199, 178, 150)]
# Polish 3 (1211, art review #7's rest): the plinth's 1 px near-white silver rim (#d0d8da on its north and west edges, #acb8c0 along the front)
# read as a UI selection frame round the base. The rim is now the altar's stone and metal in the north star's values: coping stones on the
# lip (lit #c7a482 / mid #a08973 by turns, a #827164 joint between, the east run in shade), an iron strap with rivets along the front's top,
# and the candlesticks', the clamps' and the cloth halo's silver the north star's slate iron (its lamp post and roof metal), lightest #7f969c.
IRON = [(50, 47, 57), (65, 78, 94), (93, 123, 130), (127, 150, 156)]  # #322f39 #414e5e #5d7b82 #7f969c, dark .. light
LIP = [(199, 164, 130), (160, 137, 115)]   # #c7a482 / #a08973: the coping stones on the lit north and west runs, by turns
LIP_SHADE = [(130, 113, 100), (108, 93, 88)]  # #827164 / #6c5d58: the east run, by turns
JOINT = (130, 113, 100)       # #827164 between two coping stones (#534445 in the shade)
JOINT_SHADE = (83, 68, 69)
LIP_STONE = 9                 # px a coping stone runs
ARCH_C = (27, 22)             # the ring's centre
ARCH_R = 19.4                 # its outer radius
ARCH_BAND = 4                 # px: an outline, two of gold, a dark gold inner edge
ARCH_CLAMPS = (14, 68, 122, 166)  # degrees round it (0 = right, 90 = up): where the ring was broken
ARCH_EDGE = (88, 62, 30)
HALO_ROWS = PLINTH[1] + UP2_GROW  # rows 0..31: above the plinth's back edge only the ring and the back candles' tops (Altar.HALO_ROWS)
STICK2 = [
    "OwwWO",
    "OwwWO",
    "OwwWO",
    "OwwWO",
    "OwwWO",
    "OwwWO",
    "OwwWO",
    "LLggD",
    "OdgdO",
    ".OsO.",
    ".OsO.",
    "OSsmO",
    "SSsmM",
    "OOOOO",
]
FLAME2 = {(2, 0): (251, 225, 121), (2, 1): (249, 237, 213), (1, 2): (251, 225, 121), (2, 2): (249, 237, 213), (3, 2): (251, 225, 121),
          (1, 3): (249, 237, 213), (2, 3): (249, 237, 213), (3, 3): (251, 225, 121)}
# (column, flame row, rows of wax taken out): the back pair (low, so it hides little of someone behind), the front pair
CANDLES2 = [(4, UP2_GROW, 2), (46, UP2_GROW, 2), (4, UP2_GROW + 24, 0), (46, UP2_GROW + 24, 0)]


def arch(im):
    import math
    cx, cy = ARCH_C
    inner = ARCH_R - ARCH_BAND
    for y in range(0, UP2_BODY[1] + 5):  # its foot hidden behind the plinth's back edge and the body
        for x in range(im.width):
            r = math.hypot(x - cx, y - cy)
            ang = math.degrees(math.atan2(cy - y, x - cx))
            clamp = min(abs(ang - a) for a in ARCH_CLAMPS) * math.pi / 180 * (ARCH_R - 2)  # px along the ring
            grip = clamp < 2.1  # the clamps stand a pixel proud of the gold
            out = ARCH_R + (1 if grip else 0)
            if not inner < r <= out:
                continue
            side = math.cos(math.radians(ang - 125))   # the light from the upper left
            if r > out - 1.05:
                c = OUTLINE
            elif clamp < 2.6:
                t = (r - inner) / (out - 1.05 - inner)
                c = IRON[0] if not grip else IRON[3] if t > 0.6 else IRON[2] if t > 0.3 else IRON[1]
            elif r <= inner + 1:
                c = ARCH_EDGE if side > -0.2 else GOLD[1]
            else:
                outer = r > inner + 2
                c = (GOLD[3] if outer else GOLD[2]) if side > 0.35 else GOLD[2] if side > -0.45 and not outer else GOLD[1 if outer else 2]
            put(im, x, y, c)


def plinth2(im):
    x0, x1 = PLINTH[0], PLINTH[2]
    top0, top1, f1 = PLINTH[1] + UP2_GROW, 56 + UP2_GROW, 62 + UP2_GROW
    def coping(k, shade=False):
        """The lip's pixel `k` px along its run: a coping stone (the two tones by turns) or the joint between two."""
        if k % LIP_STONE == LIP_STONE - 1:
            return JOINT_SHADE if shade else JOINT
        return (LIP_SHADE if shade else LIP)[k // LIP_STONE % 2]

    for y in range(top0, f1 + 1):
        for x in range(x0, x1 + 1):
            edge = x in (x0 + 1, x1 - 1)
            if y in (top0, f1) or x in (x0, x1):
                c = OUTLINE
            elif y <= top1:
                if x == x1 - 1:
                    c = coping(y - top0 + 3, True)
                elif y == top0 + 1:
                    c = coping(x - x0 + 2)
                elif x == x0 + 1:
                    c = coping(y - top0 + 5)
                else:
                    c = PALE[2]
            elif y == top1 + 1:
                c = TRIM_HI if (x - x0) % 9 else TRIM_DK
            elif y == f1 - 1:
                c = PALE[0]
            elif y == top1 + 2:  # the iron strap: dark at its ends, a rivet every 9 px
                c = IRON[0] if edge else IRON[2] if (x - x0) % 9 == 4 else IRON[1]
            else:
                c = PALE[2] if (x - x0) % 9 else PALE[0]
            put(im, x, y, c)
    put(im, x0, top0, (0, 0, 0, 0))
    put(im, x1, top0, (0, 0, 0, 0))
    for side in (0, 1):  # gold plates on the front corners
        for y in range(top1 - 4, f1):
            for k in range(1, 5):
                if y <= top1 and k > 2:
                    continue
                x = x0 + k if side == 0 else x1 - k
                put(im, x, y, TRIM_HI if k == 1 and side == 0 or y == top1 + 1 else TRIM_LO if k < 4 else TRIM_DK)


def candlestick2(im, x, y_flame, cut, lit):
    cols = {"O": OUTLINE, "w": WAX, "W": WAX_SHADE, "L": GOLD[3], "g": GOLD[2], "d": GOLD[1], "D": GOLD[0],
            "S": IRON[3], "s": IRON[2], "m": IRON[1], "M": IRON[0]}
    for r, line in enumerate(STICK2[cut:]):
        for c, ch in enumerate(line):
            if ch != ".":
                put(im, x + c, y_flame + 4 + r, cols[ch])
    for (dx, dy), c in FLAME2.items():
        put(im, x + dx, y_flame + dy, c if lit else WICK)  # (candlestick's rule: dark but opaque when unlit)


HALO = [
    "..LLLLg..",
    ".LL...gg.",
    "SL.....gd",
    "L.......d",
    "L.......S",
    "Lg.....dd",
    ".gg...dd.",
    "..gdSdd..",
]


def cloth2(im):
    x0, x1, y0, y1 = 11, 43, 43 + UP2_GROW, 57 + UP2_GROW
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if x in (x0, x1) or y == y0:
                c = OUTLINE
            elif y == y0 + 1:
                c = TRIM_HI
            elif y == y1:
                c = TRIM_LO if x % 2 else OUTLINE
            elif y == y1 - 1:
                c = TRIM_DK
            elif x in (x0 + 1, x1 - 1):
                c = TRIM_LO
            else:
                c = IVORY[2] if 3 < x - x0 and x1 - x > 4 else IVORY[1]
                if (x - x0) in (8, 24):
                    c = IVORY[1]
            put(im, x, y, c)
    for x in (x0, x1):
        put(im, x, y1, (0, 0, 0, 0))
    cols = {"L": TRIM_HI, "g": TRIM_LO, "d": TRIM_DK, "S": IRON[3]}
    for r, line in enumerate(HALO):
        for c, ch in enumerate(line):
            if ch != ".":
                put(im, 23 + c, y0 + 3 + r, cols[ch])


def altar_tier2(lit0, unlit0):
    out = []
    for body, lit in ((unlit0, False), (lit0, True)):
        im = Image.new("RGBA", (56, 64 + UP2_GROW))
        plinth2(im)
        arch(im)
        im.alpha_composite(body.crop((0, 0, 48, 57)), UP2_BODY)
        cloth2(im)
        for x, y, cut in CANDLES2:
            candlestick2(im, x, y, cut, lit)
        out.append(im)
    unlit, lit = out
    shifted = [(fx + UP2_BODY[0], fy + UP2_BODY[1]) for fx, fy in LAMPS]
    cols = tuple(sorted({x + dx for x, _, _ in CANDLES2 for dx, _ in FLAME2}))
    n = check_pair(lit, unlit, lamp_boxes(UP2_BODY), shifted, extra_flame_cols=cols)
    want = 81 + len(CANDLES2) * len(FLAME2)
    assert n == want, (n, want)
    # nothing that is not a flame is brighter than LIFE_MAX (the flames stay the brightest)
    top = max(luma(c) for c in unlit.get_flattened_data() if c[3])
    assert top <= LIFE_MAX + 0.5, top
    # polish 3: nothing that is not the ring or a back candle above HALO_ROWS (the game ghosts those rows over a building), and no near-white
    # cool rim (the silver frame that read as a UI selection frame): every bluish pixel at most the north star's lightest slate
    assert all(lit.getpixel((x, HALO_ROWS))[3] for x in range(PLINTH[0] + 1, PLINTH[2])), "the plinth's back edge on row HALO_ROWS"
    cool = [c for c in unlit.get_flattened_data() if c[3] and c[2] > c[0] and luma(c) > luma(IRON[3]) + 0.5]
    assert not cool, cool[:4]
    print("tier 2:", lit.size, "body at", UP2_BODY, "flame px", n, "candle flame columns", cols, "bottom row", lit.getbbox()[3] - 1,
          "brightest but flames", round(top))
    return lit, unlit


def altar():
    lit, unlit = altar_tier0()
    save(lit, "altar_f01.png")
    save(unlit, "altar_f01_unlit.png")
    lit1, unlit1 = altar_tier1(lit, unlit)
    save(lit1, "altar_up1_f01.png")
    save(unlit1, "altar_up1_f01_unlit.png")
    lit2, unlit2 = altar_tier2(lit, unlit)
    save(lit2, "altar_up2_f01.png")
    save(unlit2, "altar_up2_f01_unlit.png")


# ======================================================================================================================
# Dungeon entrance (threat side, R19: ash, bone, dark stone). PixelLab candidate e0 (entrance_raw/e0.png, 48x48: the arch with its
# steps drawn in, a bone and a skull at its base). Its warm greys go onto the fable ash ramp (fable-surface ASH_RAMP, stretched to
# nine steps) so it matches the ash ground and stays apart from the altar's warm stone; the bone comes down to LIFE_MAX.
ASH = {(46, 40, 52): (46, 40, 52), (50, 47, 57): (60, 53, 66), (74, 66, 80): (74, 66, 80), (83, 68, 69): (84, 76, 90),
       (108, 93, 88): (96, 88, 100), (130, 113, 100): (112, 104, 114), (160, 137, 115): (132, 124, 128),
       (149, 142, 140): (149, 142, 140), (196, 188, 172): (196, 188, 172), (232, 224, 204): (214, 206, 188)}
E0_SRC = {(0x2e, 0x28, 0x34): (46, 40, 52), (0x32, 0x2f, 0x39): (50, 47, 57), (0x4a, 0x42, 0x50): (74, 66, 80),
          (0x53, 0x44, 0x45): (83, 68, 69), (0x6c, 0x5d, 0x58): (108, 93, 88), (0x82, 0x71, 0x64): (130, 113, 100),
          (0xa0, 0x89, 0x73): (160, 137, 115), (0x95, 0x8e, 0x8c): (149, 142, 140), (0xc4, 0xbc, 0xac): (196, 188, 172),
          (0xe8, 0xe0, 0xcc): (232, 224, 204)}


def entrance():
    e = Image.open(SRC / "entrance_raw" / "e0.png").convert("RGBA")
    px = e.load()
    for y in range(e.height):
        for x in range(e.width):
            c = px[x, y]
            if c[3] and c[:3] in E0_SRC:
                px[x, y] = ASH[E0_SRC[c[:3]]] + (255,)
    save(e, "entrance_f01.png")
    bb = e.getbbox()
    print("entrance opaque box", bb, "bottom row", bb[3] - 1)
    # The ground decal: ash dust thinning out round the base (96 x 40, the entrance picture's top-left at DEBRIS_AT).
    d = Image.new("RGBA", (96, 40))
    rnd = random.Random(5)
    cx, cy = 48, 26
    dust = [(74, 66, 80), (96, 88, 100), (112, 104, 114), (132, 124, 128)]
    for y in range(d.height):
        for x in range(d.width):
            r = ((x - cx) / 40.0) ** 2 + ((y - cy) / 12.0) ** 2
            if r < 1 and rnd.random() < (1 - r) ** 1.6 * 0.55:
                put(d, x, y, rnd.choice(dust))
    for _ in range(14):  # pebbles: a dark outline pixel under a stone pixel
        x, y = rnd.randint(14, 82), rnd.randint(18, 36)
        if ((x - cx) / 40.0) ** 2 + ((y - cy) / 12.0) ** 2 < 0.8:
            put(d, x, y, (149, 142, 140))
            put(d, x + 1, y, (112, 104, 114))
            put(d, x, y + 1, OUTLINE)
            put(d, x + 1, y + 1, OUTLINE)
    save(d, "entrance_debris_f01.png")
    print("debris: the entrance picture's top-left at", (cx - 24, cy - (bb[3] - 1) + 4))


# ======================================================================================================================
# Crops (● R28 three kinds, R29 colours): the 112 x 48 layout of crops_v03 (rows healing / buff / poison; columns stage 0..4, the
# harvest bunch, withered). Stage 0 is a seed mound drawn here in the fable soil's colours; the rest are PixelLab candidates of one
# batch (crops_raw/c<i>.png, 16 x 16, style = the three fable wild herbs), as they came but for cap(). The wet sheet has the mound in
# the watered soil's colours (the soil tile's dry -> watered pixel pairs).
CROP_CELLS = {  # row -> [stage 1, 2, 3, 4, harvest, withered] candidate indices
    0: [0, 2, 6, 10, 14, 12],
    1: [16, 18, 22, 25, 29, 27],
    2: [30, 33, 36, 40, 44, 42],
}
SEED = {0: [(138, 64, 50), (191, 94, 61)], 1: [(140, 82, 29), (204, 134, 48)], 2: [(132, 107, 42), (216, 169, 67)]}
MOUND = [
    "....OOOO....",
    "..OOhHHhOO..",
    ".OhhhssmmmO.",
    "OmmmmmmmmddO",
    "OddddddddddK",
    ".KKKKKKKKKK.",
]
SOIL = {"O": (63, 34, 31), "K": (25, 16, 15), "H": (212, 143, 129), "h": (174, 115, 68), "m": (145, 92, 62), "d": (115, 68, 48)}


def cap(im):
    """Brief §5.7: a life-side pixel brighter than LIFE_MAX is scaled down to it (the poison herb's lemon came out at 255)."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            l = luma(c)
            if c[3] and l > LIFE_MAX:
                px[x, y] = tuple(int(v * LIFE_MAX / l) for v in c[:3]) + (c[3],)
    return im


def wet_map():
    dry = Image.open(GAME / "tiles_soil_var_1_f01.png").convert("RGBA")
    wet = Image.open(GAME / "tiles_soil_var_1_f01_watered.png").convert("RGBA")
    m = {}
    for y in range(dry.height):
        for x in range(dry.width):
            m[dry.getpixel((x, y))[:3]] = wet.getpixel((x, y))[:3]
    return m


def mound(kind, wet):
    im = Image.new("RGBA", (16, 16))
    for r, line in enumerate(MOUND):
        for c, ch in enumerate(line):
            if ch == ".":
                continue
            col = SEED[kind][c % 2] if ch == "s" else SOIL[ch]
            if ch != "s" and wet:
                col = wet[col]
            put(im, 2 + c, 9 + r, col)
    return im


def crops():
    wet = wet_map()
    for key, name in ((None, "crops_f01_sheet.png"), (wet, "crops_f01_sheet_wet.png")):
        sheet = Image.new("RGBA", (112, 48))
        for row, cells in CROP_CELLS.items():
            sheet.alpha_composite(mound(row, key), (0, row * 16))
            for col, idx in enumerate(cells, start=1):
                c = cap(Image.open(SRC / "crops_raw" / f"c{idx}.png").convert("RGBA"))
                assert c.size == (16, 16)
                sheet.alpha_composite(c, (col * 16, row * 16))
        bright = max(luma(p) for p in sheet.get_flattened_data() if p[3])
        print(name, "brightest", round(bright))
        save(sheet, name)


# ======================================================================================================================
# The comparison for the person (not a game file): the old pictures (game/art/env, as the old set draws them) above the new ones, each on
# the fable ground (grass; the crops on the dry and the watered soil tile), 3x: the altar, the altar with lamps 0..4 lit (the game's
# rule: the unlit picture's BOX over each lamp not lit), tier 1, the entrance with its decal, the crop sheet.
OLD = REPO / "assets" / "concept" / "04-env"
OLD_DEBRIS_AT = (24, 12)      # FixtureView.DEBRIS_ARCH_AT
NEW_DEBRIS_AT = (24, -12)     # FixtureView.FABLE_DEBRIS_AT
FONT = REPO / "game" / "art" / "fonts" / "Galmuri9.ttf"


def ground(w, h, tile):
    t = Image.open(GAME / tile).convert("RGBA")
    g = Image.new("RGBA", (w, h))
    for y in range(0, h, 16):
        for x in range(0, w, 16):
            g.paste(t, (x, y))
    return g


def lamps_lit(lit, unlit, n, shift=(0, 0)):
    im = lit.copy()
    for i, (bx, by, bw, bh) in enumerate(lamp_boxes(shift)):
        if i >= n:
            im.paste(unlit.crop((bx, by, bx + bw, by + bh)), (bx, by))
    return im


def entrance_panel(arch, extra, debris, at):
    p = ground(96, 72, "tiles_grass_var_1_f01.png")
    p.alpha_composite(debris, (0, 0))
    ox, oy = at[0], at[1]
    if oy < 0:  # the new decal sits below the arch's top: shift both down so the arch fits
        p = ground(96, 72, "tiles_grass_var_1_f01.png")
        p.alpha_composite(debris, (0, 72 - debris.height))
        ox, oy = at[0], 72 - debris.height + at[1]
    p.alpha_composite(arch, (ox, oy))
    if extra is not None:
        p.alpha_composite(extra, (ox, oy))
    return p


def crops_panel(sheet):
    p = Image.new("RGBA", (112 * 2 + 8, 48))
    for k, tile in enumerate(("tiles_soil_var_1_f01.png", "tiles_soil_var_1_f01_watered.png")):
        g = ground(112, 48, tile)
        g.alpha_composite(sheet[k], (0, 0))
        p.alpha_composite(g, (k * 120, 0))
    return p


def compare():
    from PIL import ImageDraw, ImageFont
    font = ImageFont.truetype(str(FONT), 10)
    old_lit, old_unlit = Image.open(OLD / "altar_v04.png").convert("RGBA"), Image.open(OLD / "altar_v04_unlit.png").convert("RGBA")
    old_up = Image.open(OLD / "altar_up1_candA_v02.png").convert("RGBA")
    new_lit, new_unlit = Image.open(OUT / "altar_f01.png").convert("RGBA"), Image.open(OUT / "altar_f01_unlit.png").convert("RGBA")
    new_up = Image.open(OUT / "altar_up1_f01.png").convert("RGBA")
    old_crops = Image.open(OLD / "crops_v03_sheet.png").convert("RGBA")
    rows = [
        ("기존", [old_lit, lamps_lit(old_lit, old_unlit, 5), old_up],
         entrance_panel(Image.open(OLD / "dungeon_entrance_v02.png").convert("RGBA"),
                        Image.open(OLD / "dungeon_entrance_stairs_v01.png").convert("RGBA"),
                        Image.open(OLD / "dungeon_entrance_debris_v01.png").convert("RGBA"), OLD_DEBRIS_AT),
         crops_panel([old_crops, old_crops])),
        ("새 화풍", [new_lit, lamps_lit(new_lit, new_unlit, 5), new_up],
         entrance_panel(Image.open(OUT / "entrance_f01.png").convert("RGBA"), None,
                        Image.open(OUT / "entrance_debris_f01.png").convert("RGBA"), NEW_DEBRIS_AT),
         crops_panel([Image.open(OUT / "crops_f01_sheet.png").convert("RGBA"),
                      Image.open(OUT / "crops_f01_sheet_wet.png").convert("RGBA")])),
    ]
    heads = [(40, "제단"), (112, "등잔 5개 켜짐"), (184, "1단계 (candA)"), (256, "던전 입구"), (360, "작물: 마른 흙"),
             (480, "물 준 흙")]
    W, rowh, top = 600, 92, 14
    sheet = Image.new("RGBA", (W, top + rowh * 2 + 14), (34, 30, 26, 255))
    d = ImageDraw.Draw(sheet)
    xs = [40, 112, 184, 256, 360]
    for x, h in heads:
        d.text((x, 1), h, font=font, fill=(236, 226, 200, 255))
    for r, (name, altars, ent, crops_p) in enumerate(rows):
        y = top + r * rowh
        d.text((4, y + 34), name, font=font, fill=(236, 226, 200, 255))
        for k, a in enumerate(altars):
            g = ground(64, 80, "tiles_grass_var_1_f01.png")
            g.alpha_composite(a, (4, 13) if a.width == 56 else (8, 20))  # the footprint at (8, 20); tier 1 at (-4, -7) from it
            sheet.alpha_composite(g, (xs[k], y))
        sheet.alpha_composite(ent, (xs[3], y + 8))
        sheet.alpha_composite(crops_p, (xs[4], y + 16))
    d.text((40, top + rowh * 2), "작물 열: 씨앗, 성장 1~4, 수확, 시듦 / 줄: 회복, 버프, 독초", font=font, fill=(236, 226, 200, 255))
    sheet = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
    save(sheet, "compare_f01.png")


# ======================================================================================================================
# The flare when the altar is raised (R79): a one-shot strip over tier 2's picture. PixelLab vfx_workbench (raise_raw/recipe.json), exported in
# two pieces on a 144 x 176 canvas whose centre is the altar footprint's centre: behind.png (the ground ring) and front.png (the rest).
# The ring lies on the ground, so it is cut where tier 2's picture stands; the pieces then make one strip, the frames in one row.
RAISE_RAW = SRC / "raise_raw"
FOOT_C = (24, 24)  # the footprint's centre from its top-left (3 x 3 tiles of 16)


def up2_in_cell(cell):
    """Tier 2's top-left in a flare cell."""
    return cell[0] // 2 - FOOT_C[0] - UP2_BODY[0], cell[1] // 2 - FOOT_C[1] - UP2_BODY[1]


def raise_frames():
    meta = json.loads((RAISE_RAW / "manifest.json").read_text(encoding="utf-8"))
    cell = (meta["canvas"]["w"], meta["canvas"]["h"])
    assert (meta["anchor"]["x"], meta["anchor"]["y"]) == (cell[0] // 2, cell[1] // 2)
    altar2 = Image.new("RGBA", cell)
    altar2.alpha_composite(Image.open(OUT / "altar_up2_f01.png").convert("RGBA"), up2_in_cell(cell))
    frames = [Image.new("RGBA", cell) for _ in range(meta["frames"])]
    clips = {c["name"]: c for c in meta["clips"]}
    for name in ("behind", "front"):
        c = clips[name]
        sheet = Image.open(RAISE_RAW / c["sheets"][0]["file"]).convert("RGBA")
        w, h, cols = c["frame"]["w"], c["frame"]["h"], c["sheets"][0]["columns"]
        at = (cell[0] // 2 + c["offset"]["x"], cell[1] // 2 + c["offset"]["y"])
        for i in range(c["frames"]):
            piece = Image.new("RGBA", cell)
            piece.paste(sheet.crop((i % cols * w, i // cols * h, i % cols * w + w, i // cols * h + h)), at)
            if name == "behind":
                piece.paste((0, 0, 0, 0), (0, 0), altar2.getchannel("A"))
            frames[c["start_frame"] + i].alpha_composite(piece)
    return frames, meta["fps"]


def raise_flare():
    frames, fps = raise_frames()
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h))
    for i, f in enumerate(frames):
        assert f.getbbox(), ("an empty frame", i)
        strip.paste(f, (i * w, 0))
    assert set(strip.getchannel("A").get_flattened_data()) == {0, 255}
    save(strip, "altar_raise_f01.png")
    print("raise:", len(frames), "frames", (w, h), fps, "fps, tier 2's picture at", up2_in_cell((w, h)), "in the cell")


# The tiers side by side (not a game file), all on the fable grass: tiers 0 / 1 / 2 lit, 2 unlit, 2 with five lamps; a body standing right
# behind tiers 1 and 2 at five places (how much each hides); the flare over tier 2. Each band at 1x, then enlarged.
BEHIND_AT = (-16, -8, 0, 8, 16)  # px from the altar's middle


def tiers():
    def load(name):
        return Image.open(OUT / name).convert("RGBA")

    lit = [load("altar_f01.png"), load("altar_up1_f01.png"), load("altar_up2_f01.png")]
    unlit2 = load("altar_up2_f01_unlit.png")
    at = [(0, 0), (-UP_BODY[0], -UP_BODY[1]), (-UP2_BODY[0], -UP2_BODY[1])]  # the picture from the footprint's top-left
    grass = "tiles_grass_var_1_f01.png"
    body = Image.open(GAME / "body_f01_idle.png").convert("RGBA").crop((0, 0, 32, 32))
    foot = (12, 40)

    def panel(pic, shift, who=None):
        g = ground(72, 104, grass)
        if who is not None:  # the feet 1 px north of the footprint (y-sorted behind the altar)
            g.alpha_composite(body, (foot[0] + FOOT_C[0] + who - 16, foot[1] - 1 - 32))
        g.alpha_composite(pic, (foot[0] + shift[0], foot[1] + shift[1]))
        return g

    def hidden(pic, shift, who):
        n = k = 0
        for y in range(32):
            for x in range(32):
                if body.getpixel((x, y))[3]:
                    n += 1
                    px, py = FOOT_C[0] + who - 16 + x - shift[0], y - 33 - shift[1]
                    k += 0 <= px < pic.width and 0 <= py < pic.height and pic.getpixel((px, py))[3] > 0
        return round(100 * k / n)

    bands = [[panel(p, s) for p, s in zip(lit, at)] + [panel(unlit2, at[2]), panel(lamps_lit(lit[2], unlit2, 5, UP2_BODY), at[2])]]
    for t in (1, 2):
        print("tier", t, "hides of a body right behind it, % at", BEHIND_AT, [hidden(lit[t], at[t], who) for who in BEHIND_AT])
        bands.append([panel(lit[t], at[t], who) for who in BEHIND_AT])
    frames, _ = raise_frames()
    w, h = frames[0].size
    flare = []
    for f in frames:
        g = ground(w, h, grass)
        g.alpha_composite(lit[2], up2_in_cell((w, h)))
        g.alpha_composite(f)
        flare.append(g.crop((0, 0, w, 152)))
    bands += [flare[:5], flare[5:]]
    rows = [(b, k) for b in bands for k in (1, 3 if b[0].width < 100 else 2)]
    out = Image.new("RGBA", (max(sum(p.width * k + 4 for p in b) for b, k in rows) + 4,
                             sum(b[0].height * k + 4 for b, k in rows) + 4), (34, 30, 26, 255))
    y = 4
    for b, k in rows:
        x = 4
        for p in b:
            out.paste(p.resize((p.width * k, p.height * k), Image.NEAREST), (x, y))
            x += p.width * k + 4
        y += b[0].height * k + 4
    save(out, "tiers_f01.png")


# ======================================================================================================================
def copy():
    GAME.mkdir(parents=True, exist_ok=True)
    for name in GAME_FILES:
        shutil.copyfile(OUT / name, GAME / name)
        print("copied", name)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("altar", "all"):
        altar()
    if what in ("altar", "raise", "all"):  # the flare's ring is cut by tier 2's picture
        raise_flare()
    if what in ("altar", "raise", "tiers", "all"):
        tiers()
    if what in ("entrance", "all"):
        entrance()
    if what in ("crops", "all"):
        crops()
    if what in ("compare", "all"):
        compare()
    if "--copy" in sys.argv:
        copy()
