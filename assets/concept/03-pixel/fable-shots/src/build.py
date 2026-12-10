# 2-3 새 화풍 투사체: 화살, 꿰뚫는 화살, 성광 탄, 던진 물약, 떨어지는 화살과 돌, 물약이 터지는 모습.
# 실행: uv run -q --python 3.14.6 assets/concept/03-pixel/fable-shots/src/build.py [--copy]
# 원본: 이 파일의 글자 지도와 그리는 규칙뿐이다(생성 0회).
# 출력: ../<이름>_f01.png, ../contact_f01.png, ../measure_f01.txt. 게임에는 바이트 그대로 game/art/fable/shots/로(--copy, test_mark_art가 md5 확인).
# 화살은 32방향을 하나씩 그린다(게임이 그림을 돌리지 않는다): 1 px 화살대는 돌리면 끊기고 외곽선이 뭉개진다. 첫 1/8바퀴만 그리고 나머지는
# 뒤집고 바꿔 만들어서 어느 쪽으로 날아도 같은 몸이다(measure가 칸마다 센다).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable projectiles and splashes (hand-placed pixels and drawing rules)."""
import math, shutil, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SRC = Path(__file__).parent
OUT = SRC.parent
REPO = OUT.parents[3]
FABLE = REPO / "game" / "art" / "fable"
GAME = FABLE / "shots"
FONT = REPO / "game" / "art" / "fonts" / "Galmuri9.ttf"

K = "#19100f"
PAL = {
    "k": K,
    "M": "#e6e5f4", "m": "#b7b9ba", "n": "#787980", "N": "#4d5051",      # iron
    "x": "#ce965e", "w": "#ae7344", "W": "#613b18",                      # wood
    "i": "#f9edd5", "j": "#f1ddb3", "J": "#c7a482",                      # ivory (the feathers, the light's core)
    "G": "#fbe179", "g": "#f6bd13", "o": "#cc8630", "O": "#914207",      # gold
    "a": "#f8a102", "b": "#eb7620", "B": "#b54c0b",                      # amber (the piercing arrow's comet)
    "c": "#b7b9ba", "C": "#e6e5f4",                                      # glass
    "s": "#a1a0a0", "S": "#787980", "t": "#5e5d5b", "T": "#3a2d24",      # rock
}
DIRS = 32


def rgba(h):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def blank(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def image(rows, pal=None):
    im = blank(len(rows[0]), len(rows))
    for y, r in enumerate(rows):
        assert len(r) == len(rows[0]), r
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x, y), rgba((pal or {}).get(ch) or PAL[ch]))
    return im


def outlined(body, colour=K, diagonal=False):
    """{(x, y): colour} with a 1 px outline round it."""
    near = [(1, 0), (-1, 0), (0, 1), (0, -1)] + ([(1, 1), (1, -1), (-1, 1), (-1, -1)] if diagonal else [])
    out = dict(body)
    for x, y in body:
        for a, b in near:
            out.setdefault((x + a, y + b), colour)
    return out


# ---- the arrows: a body in (u along, v across) for the first eighth of a turn, the other directions from it
def octant(k):
    """Direction k of DIRS -> (the first-octant step 0..4, how a first-octant pixel (x, y) is placed for k)."""
    k %= DIRS
    q = DIRS // 8
    turn, rest = divmod(k, 2 * q)
    swap = rest > q
    step = 2 * q - rest if swap else rest

    def place(x, y):
        if swap:
            x, y = y, x
        for _ in range(turn):
            x, y = -y, x
        return x, y
    return step, place


# The five drawn arrows (inside the outline, the middle of the map is the arrow's): 0, 1/32, 2/32, 3/32 and 4/32 of a turn from east.
ARROWS = [
    [
        ".............",
        "iii......m...",
        "wwwxxxxxxMMMM",
        "jjj......n...",
        ".............",
    ],
    [
        "iii..........",
        "wwww......m..",
        "jjj.xxxxx.M..",
        ".........xMMM",
        ".........n...",
    ],
    [
        ".............",
        "..ii.........",
        ".wwwi........",
        ".jj.xx.......",
        ".....xxx.m...",
        "........xMm..",
        "........nMMM.",
        "............M",
        ".............",
    ],
    [
        ".............",
        "..i..........",
        ".wii.........",
        ".jwwi........",
        "..jjxx.......",
        "......x..m...",
        ".......xxMm..",
        "........nMM..",
        ".......nnMMM.",
        ".............",
        ".............",
    ],
    [
        ".............",
        "...i.........",
        "...ii........",
        ".jjwi........",
        "..jjw........",
        ".....x.......",
        "......x......",
        ".......x.....",
        "........x.m..",
        ".........MM..",
        "........nMM..",
        ".............",
        ".............",
    ],
]


def arrow_body(step):
    """The arrow's inner pixels {(x, y): key} in the first eighth: a wooden shaft, an iron head, ivory feathers."""
    rows = ARROWS[step]
    return {(x - len(r) // 2, y - len(rows) // 2): ch for y, r in enumerate(rows) for x, ch in enumerate(r) if ch != "."}


def arrow(k, cell):
    step, place = octant(k)
    im = blank(cell, cell)
    c = cell // 2
    for (x, y), ch in outlined(arrow_body(step), "k").items():
        px, py = place(x, y)
        im.putpixel((c + px, c + py), rgba(PAL[ch] if len(ch) == 1 else ch))
    return im


TRAIL_FRAMES = 3


def pierce(k, f, cell):
    """The piercing arrow: the same arrow with a comet of amber light behind its head and back (its HUD icon's), flickering over f."""
    step, place = octant(k)
    a = 2 * math.pi * step / DIRS
    c, s = math.cos(a), math.sin(a)
    glow = {}
    long = [11.0, 13.5, 12.0][f]
    for y in range(-24, 25):
        for x in range(-24, 25):
            u, v = x * c + y * s, -x * s + y * c
            back = -(u + 2.0)
            if back < 0 or back > long + 2.5:
                continue
            side = {0: 0.0, 1: 0.7, 2: -0.7}[f] * math.sin(back * 0.75)
            wide = 2.7 * (1.0 - (back / (long + 2.5)) ** 1.5)
            d = abs(v - side * back / 12.0)
            if d <= wide:
                q = d / max(wide, 0.01) + back / (long + 2.5) * 0.9
                glow[(x, y)] = "G" if q < 0.55 else ("a" if q < 1.05 else "b")
    sparks = [(-17.0, 2.3), (-15.5, -2.6), (-18.5, -0.8)]
    su, sv = sparks[f]
    spark = (round(su * c - sv * s), round(su * s + sv * c))
    body = outlined(arrow_body(step), "k")
    im = blank(cell, cell)
    m = cell // 2
    whole = outlined(glow, "B")
    whole.setdefault(spark, "a")
    whole.update(body)
    for (x, y), ch in whole.items():
        px, py = place(x, y)
        if 0 <= m + px < cell and 0 <= m + py < cell:
            im.putpixel((m + px, m + py), rgba(PAL[ch]))
    return im


# ---- the holy light's bolt: one core that never changes, its four rays turning between + and x, motes behind it
BOLT_FRAMES = 4
BOLT_CORE = [
    "..ggg..",
    ".gGiGg.",
    "gGiiiGg",
    "giiiiig",
    "gGiiiGo",
    ".gGiGo.",
    "..ggo..",
]
BOLT_RAYS = [  # frame -> the rays' pixels from the middle {(x, y): key}, first quarter (turned four times)
    {(4, 0): "G", (5, 0): "g", (6, 0): "o"},
    {(4, 0): "G", (5, 0): "o", (3, 3): "g"},
    {(4, 0): "g", (3, 3): "G", (4, 4): "o"},
    {(4, 0): "G", (5, 0): "o", (3, 3): "g"},
]
MOTES = [  # frame -> (how far behind, across, size) of the motes
    [(8.5, 0.6, 2), (12.0, -1.2, 1), (15.0, 0.8, 1)],
    [(9.5, -0.6, 2), (13.0, 1.4, 1)],
    [(8.0, -1.0, 1), (10.5, 1.0, 2), (14.5, -0.6, 1)],
    [(9.0, 1.2, 1), (11.5, -0.6, 2), (15.5, 0.4, 1)],
]


def bolt(k, f, cell):
    step, place = octant(k)
    a = 2 * math.pi * step / DIRS
    c, s = math.cos(a), math.sin(a)
    im = blank(cell, cell)
    m = cell // 2
    tail = {}
    for far, across, size in MOTES[f]:
        x, y = round(-far * c - across * s), round(-far * s + across * c)
        for p in ([(0, 0)] if size == 1 else [(0, 0), (1, 0), (0, 1), (1, 1)]):
            tail[(x + p[0], y + p[1])] = "g" if size == 1 else "G"
    for (x, y), ch in outlined(tail, "O").items():
        px, py = place(x, y)
        im.putpixel((m + px, m + py), rgba(PAL[ch]))
    body = {}
    for (x, y), ch in BOLT_RAYS[f].items():
        for _ in range(4):
            x, y = -y, x
            body[(x, y)] = ch
    for y, r in enumerate(BOLT_CORE):
        for x, ch in enumerate(r):
            if ch != ".":
                body[(x - 3, y - 3)] = ch
    for (x, y), ch in outlined(body, "O").items():
        im.putpixel((m + x, m + y), rgba(PAL[ch]))
    return im


# ---- the thrown potion: one small bottle drawn upright and leaning, the other six eighths of a turn from those two
FLASK_FRAMES = 8
FLASK_UP = [
    "...kkkk...",
    "...kGgk...",
    "...kook...",
    "...kCck...",
    "..kkCckk..",
    "..kCCcnk..",
    ".kCCccnnk.",
    ".kELLLLdk.",
    "kELLLLLddk",
    "kLLLLLLddk",
    "kLLLddDDDk",
    ".kkkkkkkk.",
]
FLASK_LEAN = [
    ".........kk.",
    "........kGgk",
    "....kkkkCgok",
    "..kkCCCCcok.",
    ".kLLCCCcnk..",
    "kELLLCcnk...",
    "kLLLLLnnk...",
    "kdLLLLLdk...",
    ".kdLLLddk...",
    "..kdddDk....",
    "...kkkk.....",
]
LIQUIDS = [  # Potions.Effect order: healing, buff, poison -> the liquid's light, mid, dark, its glint
    {"L": "#dd1923", "d": "#bc010e", "D": "#9a1310", "E": "#f9edd5"},
    {"L": "#ff8f0d", "d": "#d84b0a", "D": "#b54c0b", "E": "#f9edd5"},
    {"L": "#c9b625", "d": "#d09902", "D": "#6a6c1a", "E": "#d84b0a"},
]


def flask(effect, f):
    """Frame f: the bottle turned f eighths clockwise, centred in the item icons' 16x16 cell (CombatView.flask_offset's)."""
    im = image(FLASK_LEAN if f % 2 else FLASK_UP, LIQUIDS[effect])
    for _ in range(f // 2):
        im = im.transpose(Image.ROTATE_270)
    out = blank(16, 16)
    out.alpha_composite(im, ((16 - im.width) // 2, (16 - im.height) // 2))
    return out


# ---- what falls in the strikes: arrows straight down with a streak, rocks (three shapes) with two speed lines
FALL_ARROW = [
    "..o..",
    "..o..",
    "..g..",
    "kkgkk",
    "kikik",
    "kjkjk",
    "kikjk",
    ".kwk.",
    ".kxk.",
    ".kxk.",
    ".kxk.",
    "kkxkk",
    "kMMmk",
    "kkMkk",
    "..k..",
]
ROCKS = [
    [
        "..k...k..",
        "..S...S..",
        "...kkkk..",
        "..kssSSk.",
        ".ksssSStk",
        "ksssSSttk",
        "ksSSStttk",
        ".kSSttTk.",
        "..kkkkk..",
    ],
    [
        "...k..k..",
        "...S..S..",
        "..kkkkk..",
        ".kssssSk.",
        "ksssSSStk",
        "kssSSSttk",
        ".kSSttTk.",
        "..kkkkk..",
        ".........",
    ],
    [
        ".........",
        "..k..k...",
        "..S..S...",
        "..kkkk...",
        ".kssSSk..",
        "ksssSttk.",
        "ksSSttTk.",
        ".kStTTk..",
        "..kkkk...",
    ],
]

# ---- the potion breaking: one splat of liquid thrown out to the splash radius (24 px, Config.THROW_SPLASH_RADIUS_PX), drawn by rule: arms at
# fixed angles that only get longer, a hole that opens behind them until the arms part into drops, glass shards flying, and the potion's own
# small sign rising (a plus, an up arrow, a skull), so healing red is not read as blood.
SPLASHES = ["healing", "buff", "poison"]
SPLASH_FRAMES = 6
SPLASH_HALF = 27
SPLASH_ARMS = [(8, 1.0), (43, 0.82), (72, 0.95), (110, 0.8), (139, 1.0), (176, 0.86), (205, 0.97), (238, 0.78), (268, 1.0), (301, 0.84), (333, 0.93)]
SPLASH_SIZE = [(4.5, 9.5, 0.0), (8.5, 18.0, 0.0), (11.5, 22.5, 7.5), (14.5, 24.0, 13.5), (12.0, 23.5, 18.0), (0.0, 0.0, 0.0)]  # body, arms, hole
SPLASH_DROPS = [(26, 0.9, 3), (57, 1.0, 2), (92, 0.95, 3), (124, 0.88, 2), (158, 1.0, 3), (190, 0.92, 2), (222, 1.0, 3), (252, 0.9, 2), (285, 1.0, 3), (317, 0.95, 2), (350, 0.9, 3)]
SPLASH_DROP_AT = [0.0, 13.0, 18.0, 21.0, 22.5, 23.0]
SPLASH_SHARDS = [(20, 1.0), (80, 0.7), (150, 0.95), (215, 0.75), (262, 1.0), (320, 0.8)]
SPLASH_SHARD_AT = [2.5, 8.0, 12.0, 14.5, 0.0, 0.0]
LIQUID_TONES = [  # light, mid, dark, specks (None = none)
    ("#eb5446", "#dd1923", "#9a1310", None),
    ("#fbb13a", "#eb7620", "#b54c0b", None),
    ("#e4d44e", "#c9b625", "#6a6c1a", "#b54c0b"),
]
SPLASH_SIGNS = [
    ["..k..", ".kik.", "kiiik", ".kik.", "..k.."],
    ["...k...", "..kGk..", ".kGGGk.", "kGGGGGk", "kkkgkkk", "..kgk..", "..kkk.."],
    [".kkkkk.", "kiiiiik", "kikikik", "kiiijjk", ".kikjk.", ".kkkkk."],
]
SIGN_AT = [(-9, 2), (8, -3), (0, 10)]


def splash(effect, f):
    light, mid, dark, speck = LIQUID_TONES[effect]
    c = SPLASH_HALF
    body_r, arm_r, hole_r = SPLASH_SIZE[f]
    body = set()
    if arm_r > 0:
        for y in range(-c, c + 1):
            for x in range(-c, c + 1):
                r = math.hypot(x, y)
                if r > arm_r:
                    continue
                th = math.degrees(math.atan2(y, x)) % 360
                arm = max(math.exp(-((min(abs(th - a), 360 - abs(th - a)) / (6.5 + 18.0 * (1 - r / 25.0))) ** 2)) * k for a, k in SPLASH_ARMS)
                out = body_r + (arm_r - body_r) * max(0.0, (arm - 0.3) / 0.7) ** 1.2
                hole = hole_r * (1.12 - 0.25 * arm)
                if r <= out and (hole_r == 0 or r >= hole):
                    body.add((x, y))
    if 0 < f:
        for a, k, size in SPLASH_DROPS:
            d = SPLASH_DROP_AT[f] * k
            if f == SPLASH_FRAMES - 1 and size == 2:
                continue
            px, py = round(d * math.cos(math.radians(a))), round(d * math.sin(math.radians(a)))
            s = size if f < 4 else size - 1
            for yy in range(s):
                for xx in range(s):
                    if s < 3 or (xx, yy) not in ((0, 0), (2, 0), (0, 2), (2, 2)):
                        body.add((px + xx - s // 2, py + yy - s // 2))
    # a pixel with no straight neighbour is a crumb: leave it out
    body = {q for q in body if any((q[0] + dx, q[1] + dy) in body for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    px = {}
    for x, y in body:
        tone = mid
        if (x - 1, y) not in body or (x, y - 1) not in body:
            tone = light
        if (x + 1, y) not in body or (x, y + 1) not in body:
            tone = dark if tone == mid else mid
        if speck and (x * 7 + y * 13) % 29 == 0 and tone == mid:
            tone = speck
        px[(x, y)] = tone
    if f == 0:     # the moment it breaks: an ivory star in the middle
        for x, y, ch in [(0, 0, "i"), (1, 0, "i"), (-1, 0, "i"), (0, 1, "i"), (0, -1, "i"), (2, 0, "j"), (-2, 0, "j"), (0, 2, "j"), (0, -2, "j"),
                         (1, 1, "j"), (-1, 1, "j"), (1, -1, "j"), (-1, -1, "j"), (3, 0, "j"), (-3, 0, "j"), (0, 3, "j"), (0, -3, "j")]:
            px[(x, y)] = PAL[ch]
    whole = outlined(px)
    if SPLASH_SHARD_AT[f] > 0 and f > 0:
        for i, (a, k) in enumerate(SPLASH_SHARDS):
            d = SPLASH_SHARD_AT[f] * k
            sx, sy = round(d * math.cos(math.radians(a))), round(d * math.sin(math.radians(a)))
            shape = [[(0, 0), (1, 0), (1, 1)], [(0, 0), (0, 1), (1, 1)], [(0, 0), (1, 0), (0, 1)], [(1, 0), (0, 1), (1, 1)]][(i + f) % 4]
            for q, col in outlined({(sx + u, sy + v): PAL["M" if n == 0 else "m"] for n, (u, v) in enumerate(shape)}).items():
                whole[q] = col
    if f >= 2:
        rows = SPLASH_SIGNS[effect]
        for i, (sx, sy) in enumerate(SIGN_AT):
            if f == SPLASH_FRAMES - 1 and i == 2:
                continue
            for y, r in enumerate(rows):
                for x, ch in enumerate(r):
                    if ch != ".":
                        whole[(sx + x - len(r) // 2, sy + y - 3 - 2 * (f - 2))] = PAL[ch]
    im = blank(2 * c + 1, 2 * c + 1)
    for (x, y), col in whole.items():
        if abs(x) <= c and abs(y) <= c:
            im.putpixel((c + x, c + y), rgba(col))
    return im


def grid(rows):
    w, h = rows[0][0].size
    out = blank(w * len(rows[0]), h * len(rows))
    for y, r in enumerate(rows):
        for x, im in enumerate(r):
            out.paste(im, (x * w, y * h))
    return out


ARROW_CELL, PIERCE_CELL, BOLT_CELL = 17, 47, 39


def build():
    sheets = {
        "arrow_f01": [[arrow(k, ARROW_CELL) for k in range(DIRS)]],
        "pierce_f01": [[pierce(k, f, PIERCE_CELL) for k in range(DIRS)] for f in range(TRAIL_FRAMES)],
        "bolt_f01": [[bolt(k, f, BOLT_CELL) for k in range(DIRS)] for f in range(BOLT_FRAMES)],
        "flask_f01": [[flask(e, f) for f in range(FLASK_FRAMES)] for e in range(3)],
        "fall_arrow_f01": [[image(FALL_ARROW)]],
        "fall_rock_f01": [[image(r) for r in ROCKS]],
        "splash_f01": [[splash(e, f) for f in range(SPLASH_FRAMES)] for e in range(3)],
    }
    for name, rows in sheets.items():
        grid(rows).save(OUT / f"{name}.png")
    return sheets


# ---- measure: the bodies that must not change between frames
def solid(im):
    px = im.load()
    return {(x, y): px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3]}


def measure(sheets):
    lines = ["fable-shots measure (src/build.py)"]
    n = [len(solid(im)) for im in sheets["arrow_f01"][0]]
    lines.append(f"arrow: 32 directions, opaque px {min(n)}..{max(n)}")
    wood = []
    for im in sheets["arrow_f01"][0]:
        s = solid(im)
        shaft = {p for p, c in s.items() if c in (rgba(PAL["x"])[:3], rgba(PAL["w"])[:3])}
        bare = [p for p in s if s[p] != rgba(K)[:3] and any((p[0] + a, p[1] + b) not in s for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
        wood.append((len(shaft), len(bare)))
    lines.append(f"arrow: shaft px {min(w for w, _ in wood)}..{max(w for w, _ in wood)}, body px without outline {sum(b for _, b in wood)}")
    c = PIERCE_CELL // 2 - ARROW_CELL // 2
    off = 0
    for k in range(DIRS):
        base = solid(sheets["arrow_f01"][0][k])
        for f in range(TRAIL_FRAMES):
            s = solid(sheets["pierce_f01"][f][k])
            off += sum(1 for (x, y), col in base.items() if s.get((x + c, y + c)) != col)
    lines.append(f"pierce: arrow px that differ from the plain arrow over {DIRS * TRAIL_FRAMES} cells: {off}")
    m = BOLT_CELL // 2
    off = 0
    for k in range(DIRS):
        for f in range(BOLT_FRAMES):
            s = solid(sheets["bolt_f01"][f][k])
            for y, r in enumerate(BOLT_CORE):
                for x, ch in enumerate(r):
                    if ch != "." and s.get((m + x - 3, m + y - 3)) != rgba(PAL[ch])[:3]:
                        off += 1
    lines.append(f"bolt: core px that differ over {DIRS * BOLT_FRAMES} cells: {off}")
    for e, name in enumerate(SPLASHES):
        counts = [len(solid(im)) for im in sheets["flask_f01"][e]]
        mids = []
        for im in sheets["flask_f01"][e]:
            s = solid(im)
            mids.append((sum(x for x, _ in s) / len(s) - 7.5, sum(y for _, y in s) / len(s) - 7.5))
        far = max(math.hypot(*q) for q in mids)
        lines.append(f"flask {name}: opaque px by frame {counts}, the middle never more than {far:.1f} px from the cell's")
    for e, name in enumerate(SPLASHES):
        reach = [max((math.hypot(x - SPLASH_HALF, y - SPLASH_HALF) for x, y in solid(im)), default=0) for im in sheets["splash_f01"][e]]
        lines.append(f"splash {name}: the farthest px by frame {[round(r, 1) for r in reach]} (the splash radius 24)")
    (OUT / "measure_f01.txt").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print("\n".join(lines))


def contact(sheets):
    font = ImageFont.truetype(str(FONT), 12)
    grass = Image.open(FABLE / "tiles_grass_var_1_f01.png").convert("RGBA").crop((0, 0, 16, 16))
    out = Image.new("RGBA", (1180, 1400), (40, 36, 32, 255))
    d = ImageDraw.Draw(out)
    ink = (239, 227, 198, 255)

    def ground(w, h, night):
        t = Image.new("RGBA", (w, h), (14, 12, 11, 255))
        g = grass if not night else Image.merge("RGBA", [c.point(lambda v, m=m: int(v * m)) for c, m in
                                                        zip(grass.split()[:3], (0.24, 0.19, 0.12))] + [grass.split()[3]])
        for y in range(0, h, 16):
            for x in range(0, w, 16):
                t.paste(g, (x, y))
        return t

    def put(title, ims, y, z, step=1):
        d.text((6, y), title, font=font, fill=ink)
        y += 16
        x = 6
        for im in ims[::step]:
            bg = ground(im.width, im.height, False)
            bg.alpha_composite(im)
            out.paste(bg.resize((im.width * z, im.height * z), Image.NEAREST), (x, y))
            x += im.width * z + 3
        return y + ims[0].height * z + 4

    y = put("화살 (32방향 중 16, 4배)", sheets["arrow_f01"][0], 4, 4, 2)
    y = put("꿰뚫는 화살 (세 칸 × 네 방향, 2배)", [sheets["pierce_f01"][f][k] for k in (0, 3, 6, 12) for f in range(3)], y, 2)
    y = put("성광 탄 (네 칸 × 세 방향, 2배)", [sheets["bolt_f01"][f][k] for k in (0, 5, 16) for f in range(4)], y, 2)
    for e, ko in enumerate(("회복", "기운", "독")):
        y = put(f"던진 물약: {ko} (4배)", sheets["flask_f01"][e], y, 4) if e == 0 else put(f"{ko} (2배)", sheets["flask_f01"][e], y, 2)
    y = put("떨어지는 돌 (4배)", sheets["fall_rock_f01"][0], y, 4)
    y = put("떨어지는 화살 (4배)", sheets["fall_arrow_f01"][0], y, 4)
    for e, ko in enumerate(("회복", "기운", "독")):
        y = put(f"물약이 터짐: {ko} (3배)", sheets["splash_f01"][e], y, 3)
    out.crop((0, 0, out.width, y)).save(OUT / "contact_f01.png")


if __name__ == "__main__":
    built = build()
    measure(built)
    contact(built)
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for name in built:
            shutil.copyfile(OUT / f"{name}.png", GAME / f"{name}.png")
        print("copied", len(built), "files to", GAME.relative_to(REPO))
