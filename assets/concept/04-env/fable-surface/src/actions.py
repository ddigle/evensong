# 새 화풍 몸(걷기·서기·동작 11종)과 상징 장비. 몸은 조각 인형이다: 조각 rig_parts.py, 자세 poses.py, 그리기 rig.py. 출력은 ../ 의 PNG.
# 실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-surface/src/actions.py <명령>
#   build [동작...]  body_f01_<동작>.png 13장과 body_f01_magic_light.png(성직자 손의 빛). 색 그룹(머리·옷)은 여기서 지켜지므로 swap_groups.py가 필요 없다
#   costumes [클래스...]  다섯 클래스의 옷 입은 몸 body_f02_<클래스>_<동작>.png (costumes.py의 조각을 같은 자세로)
#   sigs             상징 장비 sig_<직업>_f01.png 5장 (손으로 찍은 점)
#   copy             game/art/fable로 (그 뒤 --import, tools/build_rig_anchors.gd, measure.py)
#   gif              body_f01_actions_x2.gif 미리보기
#   fetch <name>...  (기록) 캐릭터 ZIP의 애니메이션을 src/actions/raw/로. 2-3까지 쓰던 생성 동작이고 지금 그림에는 쓰지 않는다(../prompts.md §5, §6)
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable body's sheets from the puppet (rig.py) and the signature layers; the same layout as style B."""
import io, json, shutil, sys, urllib.request, zipfile
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
sys.path.insert(0, str(SRC))
import costumes as C  # noqa: E402
import poses  # noqa: E402
import rig  # noqa: E402
import rig_parts as P  # noqa: E402
from rig import LAYOUT  # noqa: E402

RAW = SRC / "actions" / "raw"
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable"
CHAR = "fe8931d5-72c3-4e57-b018-056e8cc1c8b9"
FACES = rig.FACES
OUTLINE = rig.RGB["A"]


def build(anims):
    for a in anims:
        s = rig.sheet(a, poses.ANIMS[a])
        s.save(OUT / f"body_f01_{a}.png")
        print("wrote", f"body_f01_{a}.png", s.size)
    if "magic" in anims:
        s = rig.light_sheet("magic", poses.ANIMS["magic"], poses.LIGHT)
        s.save(OUT / "body_f01_magic_light.png")
        print("wrote body_f01_magic_light.png", s.size)


# ---- the five classes' costumes: the same poses with costumes.py's pieces in the puppet's place
BARE = (dict(rig.RGB), P.HEAD, P.SHUT, P.TORSO, P.REST_ARM, P.SWING_ARM)
FEET_ROW = 31


def dress(who):
    """The puppet wears `who`'s clothes; None: bare again."""
    colours, *pieces = BARE
    rig.RGB.clear()
    rig.RGB.update(colours)
    P.HEAD, P.SHUT, P.TORSO, P.REST_ARM, P.SWING_ARM = pieces
    if who:
        rig.RGB.update({k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in C.PAL[who].items()})
        P.HEAD, P.TORSO, P.REST_ARM, P.SWING_ARM = C.HEAD[who], C.TORSO[who], C.ARM[who], C.SWING[who]
        P.SHUT = {f: C.shut(f, g) for f, g in C.HEAD[who].items() if f != "north"}


def hung(who, face, pose, sway=0):
    """`pose` with the cape or the hood's tail: behind the body facing south and east, over it facing north."""
    piece = C.CLOTH.get(who, {}).get(face)
    if not piece:
        return pose
    x, y, rows = piece
    tx, ty = pose.get("t", (0, 0))
    la = {(x + k + tx + (sway if j >= (len(rows) - 2 if face == "south" else len(rows) // 2) else 0), y + j + ty): q for j, r in enumerate(rows) for k, q in enumerate(r)
          if q != "."}
    key = "over" if face == "north" else "under"
    return pose | {key: [*pose.get(key, []), on_ground(la)]}


def on_ground(c):
    """What a lying hat or a kneeling robe would put under the ground is cut off at the feet row, with an outline there."""
    out = {p: q for p, q in c.items() if p[1] <= FEET_ROW}
    out.update({(x, FEET_ROW): "A" for x, y in c if y == FEET_ROW + 1 and (x, FEET_ROW) in out})
    return out


def costumes(names):
    for who in names:
        dress(who)
        for a in LAYOUT:
            art = {}
            for face, frames in poses.ANIMS[a].items():
                art[face] = [{"px": on_ground(rig.lying(face, p["at"], **hung(who, face, p["lie"])))} if "px" in p else
                             {"px": on_ground(rig.compose(face, hung(who, face, p))[0])} if p.get("legs") == "knees" else
                             hung(who, face, p, C.SWAY[face][i] if a == "walk" else 0) for i, p in enumerate(frames)]
            rig.sheet(a, art, {face: hung(who, face, {}) for face in FACES}).save(OUT / f"body_f02_{who}_{a}.png")
        if who == "cleric":  # the light in the hands is drawn over this body too: it may not touch the wider hood and robe either
            rig.light_sheet("magic", poses.ANIMS["magic"], poses.LIGHT)
        print("wrote", f"body_f02_{who}_*.png", len(LAYOUT))
    dress(None)


def gifs(scale=2, ms=110):
    """Preview: every action (rows) facing south, east, north, west (west = east mirrored, as the game draws it), each looping
    its own frames; 2x, on grass. ../body_f01_actions_x2.gif."""
    anims = list(LAYOUT)
    sheets = {a: Image.open(OUT / f"body_f01_{a}.png").convert("RGBA") for a in anims}
    cells = {a: LAYOUT[a][1] for a in anims}
    counts = {a: sheets[a].width // cells[a] for a in anims}
    frames = []
    for t in range(max(counts.values())):
        g = Image.new("RGBA", (4 * 48, len(anims) * 48), (92, 120, 64, 255))
        for r, a in enumerate(anims):
            c = cells[a]
            k = t % counts[a]
            for col, row in enumerate([0, 1, 2, 1]):
                f = sheets[a].crop((k * c, row * c, k * c + c, row * c + c))
                if col == 3:
                    f = f.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                box = Image.new("RGBA", (48, 48))  # the 32 frame at (8, 16): feet on the box's last row
                if c == 32:
                    box.alpha_composite(f, (8, 16))
                else:
                    box.alpha_composite(f.crop((8, 0, 56, 48)))
                g.alpha_composite(box, (col * 48, r * 48))
        frames.append(g.resize((g.width * scale, g.height * scale), Image.NEAREST).convert("P", palette=Image.Palette.ADAPTIVE))
    p = OUT / "body_f01_actions_x2.gif"
    frames[0].save(p, save_all=True, append_images=frames[1:], duration=ms, loop=0, disposal=2)
    print("wrote", p.relative_to(REPO), len(frames), "frames")


# ---- signature layers (● R21) at the new size, drawn here pixel by pixel: one 32 cell per direction (south, east, north) on walk
# frame 0, like the v03 layers (game/actors/rig_data.gd fable_signature_for). Letters = fill colours; "." = empty; the outline is
# added around every fill pixel ("auto"), except the bow string's.
SIG_COLOURS = {
    "L": (166, 168, 170), "M": (118, 122, 130), "D": (74, 76, 86),  # steel (the tools' grey)
    "G": (216, 169, 67), "g": (182, 152, 62),  # brass (north star #d8a943, body #b6983e)
    "w": (174, 115, 68), "W": (115, 68, 48),  # wood (#ae7344, #734430)
    "s": (199, 164, 130),  # bow string (#c7a482)
    "l": (109, 89, 36), "k": (72, 59, 25), "y": (171, 141, 64),  # leather, its shade, the tie
    "e": (148, 129, 52), "E": (132, 107, 42),  # sprout (north star olive #948134, #846b2a)
    "Q": (211, 222, 236), "q": (139, 163, 201), "x": (90, 111, 156),  # the staff's pale stone
}
NO_OUTLINE = {"s"}

# R85 (사람이 정함; brief ○: no coat of arms until the faith's symbol is decided): plain steel, the brass cross taken off
SHIELD_FRONT = ["LLLMM",
                "LLLMM",
                "LLLMM",
                "LLMMD",
                ".LMM.",
                ".MMD.",
                "..D.."]
SHIELD_SIDE = ["LM",
               "LD",
               "LM",
               "LM",
               "LD",
               "MD"]
SHIELD_BACK = ["DMMMD",
               "DlllD",
               "DkkkD",
               "DlllD",
               ".DlD.",
               ".DDD.",
               "..D.."]
PICK = [".LLLLM.",
        "L..w.MD",
        "...W...",
        "..W....",
        "..W....",
        ".W.....",
        ".W....."]
POUCH = [".e.e.",
         "..E..",
         ".yyy.",
         "lllll",
         "llllk",
         ".llk."]
# the head of the cleric's staff: a fork round a pale stone, as in his hand and his bag (05-ui/fable-icons src/staffs.py)
FORK = ["..Q..",
        "wQQqW",
        "wQqxW",
        "w.q.W",
        ".wWW.",
        "..W.."]


def mirror(art):
    return [r[::-1] for r in art]


def paint(cell, art, x0, y0, outline=True):
    """Fill pixels of `art` at (x0, y0) in the 32 cell, then (outline) the body's outline on every empty 4-neighbour."""
    px = cell.load()
    pts = [(x0 + x, y0 + y, ch) for y, r in enumerate(art) for x, ch in enumerate(r) if ch != "."]
    for x, y, ch in pts:
        px[x, y] = SIG_COLOURS[ch] + (255,)
    if outline:
        for x, y, ch in pts:
            if ch in NO_OUTLINE:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < cell.width and 0 <= ny < cell.height and px[nx, ny][3] == 0:
                    px[nx, ny] = OUTLINE + (255,)


def line(a, b):
    """8-connected pixels from a to b."""
    (x0, y0), (x1, y1) = a, b
    n = max(abs(x1 - x0), abs(y1 - y0))
    return [(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)) for i in range(n + 1)]


def bow_art(a, b, bulge, string=True):
    """A bow from end a to end b bowed `bulge` px to the left of a->b, as (art rows, x0, y0): wood limbs (light outer half
    of the length, dark the rest), the string straight from end to end."""
    (ax, ay), (bx, by) = a, b
    mx, my = (ax + bx) / 2, (ay + by) / 2
    dx, dy = bx - ax, by - ay
    ln = (dx * dx + dy * dy) ** 0.5
    cx, cy = mx + dy / ln * bulge * 2, my - dx / ln * bulge * 2  # control point (quadratic: the curve reaches half of it)
    pts = []
    for i in range(41):
        t = i / 40
        x = (1 - t) ** 2 * ax + 2 * (1 - t) * t * cx + t * t * bx
        y = (1 - t) ** 2 * ay + 2 * (1 - t) * t * cy + t * t * by
        p = (round(x), round(y))
        if not pts or pts[-1] != p:
            pts.append(p)
    xs = [p[0] for p in pts] + [ax, bx]
    ys = [p[1] for p in pts] + [ay, by]
    x0, y0 = min(xs), min(ys)
    grid = [["."] * (max(xs) - x0 + 1) for _ in range(max(ys) - y0 + 1)]
    if string:
        for x, y in line(a, b):
            grid[y - y0][x - x0] = "s"
    for i, (x, y) in enumerate(pts):
        grid[y - y0][x - x0] = "w" if abs(i - len(pts) / 2) < len(pts) / 4 else "W"
    return ["".join(r) for r in grid], x0, y0


def sigs():
    out = {}
    # paladin: the large shield on the left arm, in front (south: the image's right; east: held before the chest; north: its back, the image's left:
    # the sword hand is on the right)
    c = Image.new("RGBA", (96, 32))
    for i, (art, x, y) in enumerate([(SHIELD_FRONT, 19, 21), (SHIELD_SIDE, 19, 21), (SHIELD_BACK, 8, 21)]):
        cell = Image.new("RGBA", (32, 32))
        paint(cell, art, x, y)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_paladin_shield_f01.png"] = c
    # miner: the pickaxe on the back (behind the body facing south / east, so only the head over the shoulder shows; across the
    # back facing north). Playtest p2-start-3: facing south its head sits beside the hair and the handle runs down to the shoulder (at (18, 11)
    # it floated over the head like a second halo)
    c = Image.new("RGBA", (96, 32))
    for i, (art, x, y) in enumerate([(PICK, 20, 16), (mirror(PICK), 6, 12), (None, 0, 0)]):
        cell = Image.new("RGBA", (32, 32))
        if art is None:
            head = [".LLLLM.", "L..w.MD"]  # over the right shoulder, the handle down across the back
            stick = [["."] * 32 for _ in range(32)]
            for x, y in line((11, 29), (20, 19)):
                stick[y][x] = "W" if y > 24 else "w"
            paint(cell, ["".join(r) for r in stick], 0, 0)
            paint(cell, head, 17, 17)
            paint(cell, head, 17, 17, outline=False)
        else:
            paint(cell, art, x, y)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_miner_pickaxe_f01.png"] = c
    # archer: the big bow slung across the back (south / east behind the body: the ends show over one shoulder and past the other hip; north: whole).
    # Playtest of 12-24: upright beside the ear it read as a pole
    c = Image.new("RGBA", (96, 32))
    for i, (a, b, bulge, string) in enumerate([((23, 30), (8, 12), -2, True), ((11, 30), (15, 10), 2, True),
                                               ((9, 30), (24, 12), 2, True)]):
        cell = Image.new("RGBA", (32, 32))
        art, x0, y0 = bow_art(a, b, bulge, string)
        paint(cell, art, x0, y0)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_archer_bow_f01.png"] = c
    # cleric: a staff slung across the back like the bow, its forked head over the shoulder (the user's pick of 12-24: the ring over the head read as
    # dead; R134: no lamp on it any more). The head is on the other shoulder than the bow's upper end facing north, beside the casting hand facing south
    c = Image.new("RGBA", (96, 32))
    for i, (a, b) in enumerate([((10, 29), (23, 15)), ((11, 30), (7, 14)), ((21, 29), (8, 15))]):
        cell = Image.new("RGBA", (32, 32))
        stick = [["."] * 32 for _ in range(32)]
        for px, py in line(a, b):
            stick[py][px] = "W" if py > 24 else "w"
        paint(cell, ["".join(r) for r in stick], 0, 0)
        paint(cell, FORK, b[0] - 2, b[1] - 5)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_cleric_staff_f01.png"] = c
    # herbalist: the seed pouch at the right hip, in front (south: the image's left; east: the back hip; north: the image's right)
    c = Image.new("RGBA", (96, 32))
    for i, (x, y) in enumerate([(7, 24), (10, 24), (20, 24)]):
        cell = Image.new("RGBA", (32, 32))
        paint(cell, POUCH, x, y)
        c.alpha_composite(cell, (i * 32, 0))
    out["sig_herbalist_pouch_f01.png"] = c
    for name, im in out.items():
        im.save(OUT / name)
        print("wrote", (OUT / name).relative_to(REPO), im.size)


# What the game loads (game/art/fable): tests/test_actors.gd checks these are byte copies of the files here.
GAME_FILES = [f"body_f01_{a}.png" for a in LAYOUT] + [f"body_f02_{w}_{a}.png" for w in C.PAL for a in LAYOUT] + ["body_f01_magic_light.png", "sig_paladin_shield_f01.png", "sig_miner_pickaxe_f01.png",
    "sig_archer_bow_f01.png", "sig_cleric_staff_f01.png", "sig_herbalist_pouch_f01.png"]


def copy():
    for n in GAME_FILES:
        shutil.copyfile(OUT / n, GAME / n)
        print("copied", n)


def get(url):
    """urllib with a plain client name (the file host refuses urllib's default one)."""
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "evensong-art/1.0"})).read()


def fetch(names):
    """The character's ZIP (every animation) -> one horizontal strip per animation name and direction."""
    data = get(f"https://api.pixellab.ai/mcp/characters/{CHAR}/download")
    z = zipfile.ZipFile(io.BytesIO(data))
    RAW.mkdir(parents=True, exist_ok=True)
    files = z.namelist()
    for name in names:
        for face in FACES:
            fr = sorted(f for f in files if f"/animations/{name}/{face}/" in f and f.endswith(".png"))
            if not fr:
                continue
            ims = [Image.open(io.BytesIO(z.read(f))).convert("RGBA") for f in fr]
            w, h = ims[0].size
            strip = Image.new("RGBA", (w * len(ims), h))
            for i, im in enumerate(ims):
                strip.alpha_composite(im, (i * w, 0))
            p = RAW / f"{name}_{face}.png"
            strip.save(p)
            note_frames(f"{name}_{face}", len(ims))
            print("wrote", p.relative_to(REPO), len(ims), "frames", (w, h))


def note_frames(key, n):
    p = RAW / "frames.json"
    d = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}
    d[key] = n
    p.write_text(json.dumps(dict(sorted(d.items())), indent=1), encoding="utf-8")


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "build":  # build [anim ...]
        build([a for a in sys.argv[2:] if not a.startswith("--")] or list(LAYOUT))
    elif cmd == "fetch":
        fetch(sys.argv[2:])
    elif cmd == "costumes":
        costumes(sys.argv[2:] or list(C.PAL))
    elif cmd == "sigs":
        sigs()
    elif cmd == "copy":
        copy()
    elif cmd == "gif":
        gifs()
    else:
        raise SystemExit("unknown command " + cmd)
