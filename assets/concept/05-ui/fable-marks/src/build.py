# 2-3 새 화풍 표시(머리 위 효과 표시, 기도 표시, 든 제단). 손으로 찍은 글자 지도(아래 MARKS 등)가 원본이고 생성 도구는 쓰지 않았다.
# 실행: uv run -q --python 3.14.6 assets/concept/05-ui/fable-marks/src/build.py [--copy]
# 출력: ../marks_f01.png(효과 표시 8칸, 9x9), ../prayer_f01.png(기도 화살표 네 방향, 11x11), ../prompt_f01.png(HUD 차례 화살표 네 방향 x
# 누르기 전/보낸 뒤, 27x27), ../spark_f01.png(참여·떠남 반짝임, 9x9), ../altar_mark_f01.png(든 제단), ../contact_f01.png(대조표), ../measure_f01.txt.
# 게임에는 바이트 그대로 game/art/fable/marks/로 복사한다(--copy, test_mark_art가 md5 확인).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable marks (hand-placed pixels) and the old / new contact sheet."""
import re, shutil, subprocess, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SRC = Path(__file__).parent
OUT = SRC.parent
REPO = OUT.parents[3]
FABLE = REPO / "game" / "art" / "fable"
GAME = FABLE / "marks"
REF = REPO / "assets" / "concept" / "04-env" / "fable-draft" / "village_front_v01.png"
FONT = REPO / "game" / "art" / "fonts" / "Galmuri9.ttf"

# Every colour is one the new set already shows (the north star, the fable bodies, altar and item icons: checked by palette()).
K = "#19100f"                                                            # the outline of every fable figure and building
PAL = {
    "k": K,
    "G": "#fbe179", "g": "#f6bd13", "o": "#cc8630", "O": "#914207",      # faith gold, light to dark
    "i": "#f9edd5", "j": "#f1ddb3", "J": "#c7a482",                      # ivory
    "M": "#e6e5f4", "m": "#b7b9ba", "n": "#787980", "N": "#4d5051",      # iron
    "A": "#ffdd9f", "a": "#f8a102", "b": "#eb7620", "B": "#b54c0b",      # the buff potion's amber
    "Y": "#cfe3bb", "y": "#c9b625", "v": "#6a6c1a", "u": "#d84b0a",      # the poison herb's yellow-green, its rust spot
    "L": "#d7804e", "r": "#dd1923", "R": "#9a1310",                      # refusal red
    "w": "#ae7344", "W": "#613b18",                                      # wood
    "F": "#fbe179", "f": "#f8a102", "q": "#d84b0a",                      # the altar's flames
    "s": "#c7a482", "S": "#a08973", "t": "#827164", "T": "#6c5d58",      # the altar's stone
}

# EffectMarks.Kind order. 9x9: a 7 px drawing in the 1 px outline, lit from the top left.
MARKS = {
    "buff": [
        "....k....",
        "...kAk...",
        "..kAaak..",
        ".kAaaabk.",
        "kAaaaabbk",
        "kkkAabkkk",
        "..kAabk..",
        "..kabBk..",
        "..kkkkk..",
    ],
    "poison": [
        "....k....",
        "...kYk...",
        "..kYyyk..",
        ".kYyyyvk.",
        "kYyyyyyvk",
        "kYyuyyyvk",
        "kyyyyuyvk",
        ".kvyyvvk.",
        "..kkkkk..",
    ],
    "taunt": [
        "..kkkkk..",
        "..kGggk..",
        "..kGggk..",
        "..kGggk..",
        "..kGgok..",
        "...kgk...",
        "..kkkkk..",
        "..kGgok..",
        "..kkkkk..",
    ],
    "ward": [
        ".kkkkkkk.",
        "kGgGiggok",
        "kGggiggok",
        "kGiiiiiok",
        "kggjijgok",
        "kgggigook",
        ".kggiook.",
        "..kgook..",
        "...kkk...",
    ],
    "stun": [
        "....k....",
        "...kGk...",
        "..kGigk..",
        "kkkGigkkk",
        "kGGGgggok",
        ".kGgggok.",
        ".kGgogok.",
        "kGgkkkgok",
        "kkk...kkk",
    ],
    "slow": [
        "..kkkkk..",
        "..kMmnk..",
        "..kMmnk..",
        "kkkMmnkkk",
        "kMmmmmnnk",
        ".kmmmmnk.",
        "..kmmnk..",
        "...knk...",
        "....k....",
    ],
    "zeal": [
        "......kkk",
        ".....kMMk",
        "....kMmnk",
        ".kkkMmnk.",
        "kGgMmnk..",
        ".kggok...",
        ".kkogk...",
        "kWwkkok..",
        ".kk..kk..",
    ],
    "refused": [
        ".kk...kk.",
        "kLrk.kLrk",
        "krrrkrrRk",
        ".krrrrRk.",
        "..krrRk..",
        ".krrrrRk.",
        "krrRkrrRk",
        "krRk.krRk",
        ".kk...kk.",
    ],
}
KO = {"buff": "기운", "poison": "독", "taunt": "도발", "ward": "가호", "stun": "기절", "slow": "느려짐", "zeal": "열의", "refused": "듣지 않음"}

# The prayer's turn: a key with the arrow on it (a key, so it is not the buff's arrow). Up; the other ways are drawn from it turned, then
# the key's light and shade put back (the light stays at the top left).
KEY_N = 11
KEY_ARROW = [                                                             # 7x7, on (2, 2)
    "...i...",
    "..iii..",
    ".iiiii.",
    "ii.i.ii",
    "...i...",
    "...i...",
    "...i...",
]
PROMPT_N = 27
PROMPT_ARROW = [                                                          # 15x15, on (6, 5)
    ".......i.......",
    "......iii......",
    ".....iiiii.....",
    "....iiiiiii....",
    "...iiiiiiiii...",
    "..iiiiiiiiiii..",
    ".iiiiiiiiiiiii.",
    "iiiiiiiiiiiiiii",
    "....iiiiiii....",
    "....iiiiiii....",
    "....iiiiiii....",
    "....iiiiiii....",
    "....iiiiiii....",
    "....iiiiiii....",
    "....iiiiiii....",
]
DIRS = ["up", "left", "down", "right"]                                    # Prayer.Dir order

SPARKS = {
    "joined": [
        "....k....",
        "...kgk...",
        "...kGk...",
        ".kkGiGkk.",
        "kgGiiiGgk",
        ".kkGiGkk.",
        "...kGk...",
        "...kgk...",
        "....k....",
    ],
}
LEFT = {"G": "m", "g": "n", "i": "M"}                                     # who left: the same spark gone to iron

ALTAR = [
    "..k...k...k..",
    ".kik.kik.kik.",
    ".kfk.kfk.kfk.",
    "kkqkkkqkkkqkk",
    "kGGgGGgGGgoOk",
    "kSSSSSSSStTTk",
    ".kkkkkkkkkkk.",
    "..kSSGGGtTk..",
    "..kSGGgGoTk..",
    "..kSStgtTTk..",
    ".kSSSStttTTk.",
    ".kkkkkkkkkkk.",
]


def rgba(h):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def image(rows, swap=None):
    w = len(rows[0])
    im = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        assert len(row) == w, row
        for x, ch in enumerate(row):
            if ch != ".":
                im.putpixel((x, y), rgba(PAL[(swap or {}).get(ch, ch)]))
    return im


def turned(rows, d):
    """The up map turned to face DIRS[d]."""
    n = len(rows)
    g = [list(r) for r in rows]
    if d == 1:
        return ["".join(g[x][y] for x in range(n)) for y in range(n)]
    if d == 2:
        return ["".join(g[n - 1 - y][x] for x in range(n)) for y in range(n)]
    if d == 3:
        return ["".join(g[n - 1 - x][y] for x in range(n)) for y in range(n)]
    return rows


def key(n, arrow, at, d, deep, sent=False):
    """A gold key cap n px square with its front edge `deep` px, and the ivory arrow with a dark drop line on it."""
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    p = im.putpixel
    gold = [PAL["G"], PAL["g"], PAL["o"], PAL["O"]]
    if sent:
        gold = [PAL["J"], PAL["S"], PAL["t"], PAL["T"]]
    for y in range(n):
        for x in range(n):
            edge = x in (0, n - 1) or y in (0, n - 1)
            corner = (x in (0, n - 1)) and (y in (0, n - 1))
            if corner:
                continue
            c = K
            if not edge:
                c = gold[2]
                if y >= n - 1 - deep:
                    c = gold[3]
                elif x == 1 or y == 1:
                    c = gold[0]
                elif x == n - 2 or y == n - 2 - deep:
                    c = gold[3] if deep > 1 else gold[2]
                else:
                    c = PAL["W"] if not sent else PAL["T"]
            p((x, y), rgba(c))
    rows = turned(arrow, d)
    m = len(rows)
    ax, ay = at
    ink = PAL["i"] if not sent else PAL["j"]
    body = {(ax + x, ay + y) for y in range(m) for x in range(m) if rows[y][x] != "."}
    for x, y in body:
        if (x, y + 1) not in body and 1 <= y + 1 < n - 1 - deep:
            p((x, y + 1), rgba(K))
    for x, y in body:
        lit = (x, y - 1) not in body or (x - 1, y) not in body
        shade = (x, y + 1) not in body
        c = ink
        if not sent and n > 20:
            c = PAL["i"] if lit else (PAL["J"] if shade else PAL["j"])
        p((x, y), rgba(c))
    return im


def row(ims):
    w, h = ims[0].size
    out = Image.new("RGBA", (w * len(ims), h), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        out.paste(im, (i * w, 0))
    return out


def build():
    marks = [image(m) for m in MARKS.values()]
    prayer = [key(KEY_N, KEY_ARROW, (2, 2), d, 0) for d in range(4)]
    prompt = [key(PROMPT_N, PROMPT_ARROW, (6, 5), d, 3) for d in range(4)] + \
             [key(PROMPT_N, PROMPT_ARROW, (6, 5), d, 3, True) for d in range(4)]
    sparks = [image(SPARKS["joined"]), image(SPARKS["joined"], LEFT)]
    out = {"marks_f01": row(marks), "prayer_f01": row(prayer), "prompt_f01": row(prompt), "spark_f01": row(sparks),
           "altar_mark_f01": image(ALTAR)}
    for name, im in out.items():
        im.save(OUT / f"{name}.png")
    return out, marks, prayer, prompt, sparks


def palette():
    have = {c for c in Image.open(REF).convert("RGB").get_flattened_data()}
    for p in [FABLE / "altar_f01.png", FABLE / "body_f01_idle.png", *sorted((FABLE / "icons").glob("*_f01.png"))]:
        have |= {c[:3] for c in Image.open(p).convert("RGBA").get_flattened_data() if c[3]}
    return have


def lum(c):
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def measure(marks):
    """How each mark differs: its outline whole, its colours from the set, how many pixels two marks share in shape."""
    have = palette()
    missing = [k for k, h in PAL.items() if rgba(h)[:3] not in have]
    lines = ["fable-marks measure (src/build.py)", "colours not in the new set already: " + (", ".join(missing) or "none")]
    names = list(MARKS)
    shapes = []
    for n, im in zip(names, marks):
        px = im.load()
        body = {(x, y) for y in range(9) for x in range(9) if px[x, y][3] and px[x, y][:3] != rgba(K)[:3]}
        bare = [(x, y) for x, y in body if any(not (0 <= x + a < 9 and 0 <= y + b < 9) or not px[x + a, y + b][3]
                                             for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
        ls = [lum(px[p]) for p in body]
        shapes.append(body)
        lines.append(f"{n:8s} body {len(body):2d} px, brightness {sum(ls) / len(ls):5.1f}, body px without outline {len(bare)}")
    worst = max((len(a & b) / len(a | b), names[i], names[j]) for i, a in enumerate(shapes) for j, b in enumerate(shapes) if i < j)
    lines.append(f"closest two shapes: {worst[1]} / {worst[2]} share {worst[0] * 100:.0f}% of their pixels")
    (OUT / "measure_f01.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))


def before(path):
    """a game file as it was while it still drew the old set (R101 took that out)"""
    return subprocess.run(["git", "show", f"2ef17005:{path}"], cwd=REPO, capture_output=True, check=True).stdout.decode("utf-8")


def old_maps():
    text = before("game/items/item_icons.gd")
    pal = {k: (int(r, 16), int(g, 16), int(b, 16), 255) for k, r, g, b in
           re.findall(r'"(\w)": Color8\(0x(\w\w), 0x(\w\w), 0x(\w\w)\)', text)}

    def img(rows, swap=None):
        im = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                ch = (swap or {}).get(ch, ch)
                if ch in pal:
                    im.putpixel((x, y), pal[ch])
        return im
    t = before("game/actors/effect_marks.gd")
    body = t[t.index("const MAPS"):t.index("static var")]
    marks = [img(re.findall(r'"([.\w]{7})"', line)) for line in body.splitlines() if line.strip().startswith('["')]
    t = before("game/actors/prayer_mark.gd")
    arrow = img(re.findall(r'"([.\w]{9})"', t[t.index("const ARROW_MAP"):t.index("const SPARK_MAP")]))
    sp = re.findall(r'"([.\w]{5})"', t[t.index("const SPARK_MAP"):t.index("const ARROW_Y")])
    t = before("game/actors/altar_mark.gd")
    altar = img(re.findall(r'"([.\w]{9})"', t[t.index("const MAP"):t.index("const MARK_Y")]))
    return marks, arrow, [img(sp), img(sp, {"g": "m"})], altar


def tinted(im, by):
    r, g, b, a = im.split()
    return Image.merge("RGBA", [c.point(lambda v, m=m: int(v * m)) for c, m in zip((r, g, b), by)] + [a])


def contact(marks, prayer, prompt, sparks, altar):
    font = ImageFont.truetype(str(FONT), 12)
    om, oa, os_, oalt = old_maps()
    grass = Image.open(FABLE / "tiles_grass_var_1_f01.png").convert("RGBA")
    pairs = [(KO[n], om[i], marks[i]) for i, n in enumerate(MARKS)] + [("기도 차례", oa, prayer[0]), ("참여", os_[0], sparks[0]),
             ("떠남", os_[1], sparks[1]), ("든 제단", oalt, altar)]
    cw, ch = 132, 104
    cols = 6
    rows = (len(pairs) + cols - 1) // cols
    out = Image.new("RGBA", (cols * cw + 8, rows * ch + 110), (40, 36, 32, 255))
    d = ImageDraw.Draw(out)
    ink = (239, 227, 198, 255)
    d.text((6, 4), "머리 위 표시: 왼쪽 기존, 오른쪽 새 화풍. 위 5배, 아래 1배(풀, 밤 풀, 어두운 던전)", font=font, fill=ink)
    for i, (name, a, b) in enumerate(pairs):
        x, y = 6 + (i % cols) * cw, 24 + (i // cols) * ch
        d.text((x, y), name, font=font, fill=ink)
        for j, im in enumerate((a, b)):
            z = 4 if im.width > 11 else 5
            big = im.resize((im.width * z, im.height * z), Image.NEAREST)
            bg = Image.new("RGBA", (58, 58), (146, 128, 52, 255))
            bg.alpha_composite(big, ((58 - big.width) // 2, (58 - big.height) // 2))
            out.paste(bg, (x + j * 62, y + 16))
            for k, by in enumerate(((1, 1, 1), (0.24, 0.19, 0.12), None)):
                t = Image.new("RGBA", (18, 18), (14, 12, 11, 255))
                if by is not None:
                    g = tinted(grass.crop((0, 0, 16, 16)), by)
                    for at in ((0, 0), (16, 0), (0, 16), (16, 16)):
                        t.paste(g, at)
                t.alpha_composite(im, ((18 - im.width) // 2, (18 - im.height) // 2))
                out.paste(t, (x + j * 62 + k * 19, y + 78))
    y = 24 + rows * ch
    d.text((6, y), "HUD 차례 화살표(27x27): 누르기 전, 보낸 뒤(2배, 1배)", font=font, fill=ink)
    for i, im in enumerate(prompt):
        out.alpha_composite(im.resize((54, 54), Image.NEAREST), (6 + i * 60, y + 18))
        out.alpha_composite(im, (6 + 8 * 60 + (i % 4) * 30, y + 18 + (i // 4) * 30))
    out.save(OUT / "contact_f01.png")


if __name__ == "__main__":
    built, marks, prayer, prompt, sparks = build()
    measure(marks)
    contact(marks, prayer, prompt, sparks, built["altar_mark_f01"])
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for name in built:
            shutil.copyfile(OUT / f"{name}.png", GAME / f"{name}.png")
        print("copied", len(built), "files to", GAME.relative_to(REPO))
