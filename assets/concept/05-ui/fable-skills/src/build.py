# 2-3 새 화풍 스킬 아이콘(● R73 "아이콘은 새 화풍으로"). 입력은 src/raw/(PixelLab 후보 a0..a63, id는 ../prompts.md), 출력은 ../<skill id>_f01.png
# (16x16, 자물쇠는 lock_f01.png).
# 실행: uv run -q --python 3.14.6 assets/concept/05-ui/fable-skills/src/build.py [icons|choice|thief|all] [--copy]   (all = 아이콘 + 대조표)
# choice: 선택 스킬 열 개(3번 키)만. 손으로 찍은 지도 src/choice.py -> ../<skill id>_f01.png와 대조표 ../contact_choice_f01.png.
# thief: 시프의 스킬 다섯만(같은 src/choice.py의 THIEF: 1, 2, R과 3번에서 고를 둘). 대조표 ../contact_thief_f01.png(그의 스킬 줄, 전에 빌려 쓰던
#   그림과 나란히).
# 게임에는 출력 PNG를 바이트 그대로 game/art/fable/skills/로 복사한다(--copy, test_skill_art가 md5 확인).
# sheet: 클래스마다 HUD의 스킬 줄(1 2 3 R) 그대로, 기존(코드 지도, game/ui/skill_icons.gd) 대 새 아이콘 ../contact_f01.png (4배 + 1배).
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Build the fable skill icons (16x16) from the PixelLab candidates in src/raw/."""
import re, shutil, subprocess, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

from choice import CHOICE, THIEF

SRC = Path(__file__).parent
OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "skills"
FABLE = REPO / "game" / "art" / "fable"
FONT = REPO / "game" / "art" / "fonts" / "Galmuri9.ttf"
NAMES = REPO / "game" / "ui" / "names_ko.gd"
OLD_MAPS = "game/ui/skill_icons.gd"
OLD_PAL = "game/items/item_icons.gd"
S = 16

# Skill ids (Skills.ALL order) and the lock -> the PixelLab candidate (src/raw/<cell>.png), snapped to PAL.
ICONS = {
    "taunt": "hand", "piercing_arrow": "b4", "heal": "a50", "ground_slam": "hand", "potion_throw": "hand",
    "crushing_blow": "hand", "fan_shot": "hand", "holy_burst": "a39", "heavy_strike": "a56", "sweep": "hand",
    "guardian_oath": "hand", "arrow_rain": "hand", "blessing": "hand", "rockfall": "hand", "healing_mist": "hand",
    "lock": "b47",
}
# "hand" = drawn here: the ground slam, an earth block split by light with its stones thrown up (the generated ring b25 read as no thing).
# The taunt (the generated a16, a shield with a red mark, read as a compass): a helmed knight shouting, the mouth high enough to clear the key's plate.
# The crushing blow (a37, a sword and a spiked star, read as a fox): the sword struck down, bursting at its tip.
# Eight more that were read as other things (prompts.md §6): the flask leaves a way behind it, for it is thrown; the oath's shield, the blessing's sun and
# the mist's cloud each stand over two people, for those three are for everyone about. A hand-drawn map's bottom middle (x 4-10, y 11 on) is under the key's plate.
HAND = {"ground_slam": [
    ".kk.....kkk.....",
    "ksSk.kk.ksSk.kk.",
    "kSTkksSkkSTkksSk",
    ".kk.kSTk.kk.kSTk",
    "..k..kk.kGk..kk.",
    ".kGk.kkkGikk.k..",
    "..kkkjjkiGkskkGk",
    "kkjjjjskGiksssSk",
    "kjjsssskkiGkssSk",
    "kkksssSSkGikSkkk",
    "kttkkkSSkiGkkTTk",
    "kttttkkkGikTTTTk",
    "ktttttkaGkTTTTTk",
    ".kkttttkgakTTkk.",
    "...kktttkbkkk...",
    ".....kkkkk......",
], "taunt": [
    "..kkkkkk........",
    ".k111112kk...R..",
    "k11111122k....R.",
    "k11122222k.R..R.",
    "k11kkkkkkkk.R..R",
    "k12fkffffkk.R..R",
    "k12ffffkrrk.R..R",
    "k12ffffkrrk.R..R",
    "k32ffffkrrk.R..R",
    "k32ffffffkk.R..R",
    "k32fffffFk.R..R.",
    "k3FffffFFk....R.",
    ".kk3FFFFkk...R..",
    "kggggggggk......",
    "kghhhhhhhk......",
    "................",
], "crushing_blow": [
    ".............kk.",
    "............kSSk",
    ".......kk..kSnk.",
    "......kggkkSnk..",
    ".......kgggnk...",
    "...G....kggk....",
    "...G...ki1ggk...",
    "G..g..kii11kggk.",
    ".Ggggkii11kkkgk.",
    "..giiii11k...k..",
    "GGgiiii1k.......",
    "..giiiik........",
    ".GggggggG.......",
    "G..g..g..G......",
    "...G...G........",
    "...G............",
], "potion_throw": [
    "......kkkkk.....",
    "......kSssSk....",
    "......kkkkkk.pp.",
    ".....k1ik.....pp",
    ".....k1qk......p",
    "...kk1qqkk.....p",
    ".kk1iqqqq1kk....",
    "k1iqqqqqqq1k...p",
    "k1xxxxqqqq1k...p",
    "kxixxxxxxxyk....",
    "kxixxzxxxyyk..p.",
    "kxxxzxxzxyyk....",
    "kxxxxxxxyyck....",
    ".kyxxxxyyck..p..",
    "..kkyyyykk......",
    "....kkkk........",
], "sweep": [
    "...zz..kkkkkk...",
    "..zz..k111111kk.",
    ".zz..k11iii1111k",
    ".z...k1ikkkk111k",
    "zz....kk...kk11k",
    "z...........k11k",
    "z...........k12k",
    "z..........k112k",
    "z......k..k112kz",
    ".....kkSkk112kzz",
    "....kSSSk122k.z.",
    "...kSnSSkkkk.zz.",
    "..kSnkkk....zz..",
    ".kSnk......zz...",
    "kSnk......zz....",
    ".kk.............",
], "rockfall": [
    "..p..p....p..p..",
    "..p..p....p..p..",
    "..p.kkkkkkkk.p..",
    "...kk11111kkk...",
    "..k1111112222k..",
    ".k11i11122k222k.",
    ".k1i11122k2233k.",
    ".k1111222223k3k.",
    ".k112k222233k3k.",
    ".k12k2222333k3k.",
    "..k222k23333kk..",
    "...kk22333kkk...",
    "G....kkkkkk...G.",
    ".bG..........Gb.",
    "TTbb........bbTT",
    "kkkkkk....kkkkkk",
], "guardian_oath": [
    "...kkkkkkkkkk...",
    "...kGGGGggghk...",
    "...kGrriiRRhk...",
    "...kGrriiRRhk...",
    "kkkkGiiiiiihkkkk",
    "knnkGiiiiiphkddk",
    "kffkgrriiRRhkffk",
    "kffkgrriiRRhkffk",
    "kkkkkgriiRhkkkkk",
    "kqqkkgriiRhkkeek",
    "kqqlkkgiphkkeedk",
    "kqqlk.kghk.keedk",
    "kqqlk..kk..keedk",
    "kkkkk......kkkkk",
    "knnkk......kknnk",
    "kkkk........kkkk",
], "arrow_rain": [
    "...ii...ii...ii.",
    "..iSi..iSi..iSi.",
    "..Si...Si...Si..",
    ".kS...kS...kS...",
    ".S...S....S.....",
    "kS..kS...kS.....",
    "1k..1k...1k...ii",
    "11..11...11..iSi",
    "1...1....1...Si.",
    "...ii........S..",
    "..iSi..ii...kS..",
    "..Si..iSi...S...",
    ".kS...Si...kS...",
    ".S..........11..",
    "11..........1...",
    "1...............",
], "blessing": [
    "..G....GG....G..",
    "...G..gggg..G...",
    ".....giiiig.....",
    "....giizziig....",
    "GG..gizzzzig..GG",
    "....gizzzzig....",
    "....giizziig....",
    "kkkk.giiiig.kkkk",
    "knnkG.gggg.Gkddk",
    "kffk...GG...kffk",
    "kffk........kffk",
    "kqqk........keek",
    "kqqk........keek",
    "kqqk........keek",
    "knnk........knnk",
    "kkkk........kkkk",
], "fan_shot": [
    "......k11k......",
    "k11k.k1111k.k11k",
    "k111kk1ii1kk111k",
    "k1i1kkkSSkkk1i1k",
    ".k1SSk.SS.kSS1k.",
    "..kSSk.SS.kSSk..",
    "...kSSkSSkSSk...",
    "...kSSkSSkSSk...",
    "....kikSSkik....",
    "....iikiikii....",
    ".....ikiiki.....",
    "......kiik......",
    "....G..ii..G....",
    "......G..G......",
    "................",
    "................",
], "healing_mist": [
    "......kkkk......",
    ".....kiiiikk....",
    "..kkkiiiiiiik...",
    ".kiiiiizziiikk..",
    ".kiiiiizziiiiik.",
    "kiiiizzzzzziiiik",
    "kifiizzzzzziifik",
    "kfiiiiizziiiiifk",
    ".kffiffzzffiffk.",
    "..kkkkkkkkkkkk..",
    "kkkk........kkkk",
    "knnk.ff..ff.kddk",
    "kffk........kffk",
    "kqqk........keek",
    "kqqk........keek",
    "kkkk........kkkk",
]}
HAND_PAL = {"k": "#19100f", "j": "#e8c58c", "s": "#ce965e", "S": "#ae7344", "t": "#914d29", "T": "#613b18", "i": "#f9edd5", "G": "#fbe179",
            "g": "#f6bd13", "a": "#f8a102", "b": "#eb7620",
            "1": "#b9c0c6", "2": "#7f878f", "3": "#4b5058", "R": "#d8362a", "r": "#8f1f1c", "f": "#e9b48c", "F": "#b97a55", "h": "#b9820f",
            "n": "#7a4a26",
            "p": "#f1ddb3", "q": "#5d7b82", "x": "#dd1923", "y": "#a10f16", "z": "#7abe32", "c": "#5a0a0c", "d": "#4c7528", "e": "#679c36",
            "l": "#414e5e"}
# The HUD's rows (Config.SKILL_KITS: identity, weapon, the locked choice, signature).
KITS = {
    "paladin": ["taunt", "crushing_blow", "guardian_oath"], "archer": ["piercing_arrow", "fan_shot", "arrow_rain"],
    "cleric": ["heal", "holy_burst", "blessing"], "miner": ["ground_slam", "heavy_strike", "rockfall"],
    "herbalist": ["potion_throw", "sweep", "healing_mist"],
}
# What key 3 can hold (Config.CHOICE_SKILLS).
CHOICES = {
    "paladin": ["bulwark", "judgement"], "archer": ["spirit_herd", "star_rain"], "cleric": ["evening_bell", "rose_window"],
    "miner": ["upheaval", "bright_vein"], "herbalist": ["moon_caps", "night_forest"],
}
CLASS_KO = {"paladin": "성기사", "archer": "궁수", "cleric": "성직자", "miner": "광부", "herbalist": "약초사"}


# ---- palette: the north star's colours and the fable gatherables' and item icons' as they were when the icons were made (#139), kept in
# palette.txt: the icons folder has grown since, and a palette read from it would turn every icon's pixels a little at each rebuild
def _palette():
    return [tuple(bytes.fromhex(h)) for h in (SRC / "palette.txt").read_text(encoding="utf-8").split()]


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


def hand(sid, rows=None, pal=None):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    rows, pal = rows or HAND[sid], pal or HAND_PAL
    assert len(rows) == S, sid
    for y, r in enumerate(rows):
        assert len(r) == S, (sid, y)
        for x, ch in enumerate(r):
            if ch != ".":
                h = pal[ch]
                im.putpixel((x, y), (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255))
    return im


def icons():
    done = {}
    for sid, cell in ICONS.items():
        done[sid] = snap(hand(sid) if cell == "hand" else raw(cell))
        done[sid].save(OUT / f"{sid}_f01.png")
    print("wrote", len(done), "icons to", OUT.relative_to(REPO))
    return done


def choice_icons(maps=CHOICE):
    """The choice skills (or the thief's) in their own colours, not snapped to PAL."""
    done = {}
    for sid, (pal, rows) in maps.items():
        done[sid] = hand(sid, rows, pal)
        done[sid].save(OUT / f"{sid}_f01.png")
    print("wrote", len(done), "hand-drawn icons to", OUT.relative_to(REPO))
    return done


# ---- the old set: the 12x12 code maps of game/ui/skill_icons.gd in ItemIcons.PALETTE colours
def before(path):
    """a game file as it was while it still drew the old set (R101 took that out)"""
    return subprocess.run(["git", "show", f"2ef17005:{path}"], cwd=REPO, capture_output=True, check=True).stdout.decode("utf-8")


def old_icons():
    pal = {k: (int(r, 16), int(g, 16), int(b, 16)) for k, r, g, b in
           re.findall(r'"(\w)": Color8\(0x(\w\w), 0x(\w\w), 0x(\w\w)\)', before(OLD_PAL))}
    text = before(OLD_MAPS)
    out = {}
    for name, body in re.findall(r'&"(\w+)": \[(.*?)\]', text, re.S) + [("lock", text[text.index("LOCK_MAP"):].split("]")[0])]:
        rows = re.findall(r'"([.\w]{12})"', body)
        im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
        for y, row in enumerate(rows[:12]):
            for x, ch in enumerate(row):
                if ch in pal:
                    im.putpixel((x, y), pal[ch] + (255,))
        out[name] = im
    return out


# ---- contact sheet: per class its HUD row (1 2 lock R, the slot fill #2e2a26 with both frames, the key in the corner, slot 2 veiled
# half as when it cools down), old above new, at 4x and 1x
SLOT_FILL, FRAME_DARK, FRAME, LOCKED = (46, 42, 38), (26, 23, 20), (74, 66, 58), (26, 23, 20)
VEIL = (26, 23, 20, 184)
SWEEP = (244, 201, 93, 255)
DIGITS = {"1": ["010", "110", "010", "010", "111"], "2": ["111", "001", "111", "100", "111"],
          "3": ["111", "001", "011", "001", "111"], "R": ["110", "101", "110", "101", "101"]}


def slot(icon, key, locked=False, veil=0):
    im = Image.new("RGBA", (18, 18), FRAME_DARK + (255,))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 16, 16), fill=FRAME + (255,))
    d.rectangle((2, 2, 15, 15), fill=(LOCKED if locked else SLOT_FILL) + (255,))
    at = (3, 3) if icon.width == 12 else (1, 1)
    im.alpha_composite(icon, at)
    if veil:
        v = Image.new("RGBA", (14, veil), VEIL)
        im.alpha_composite(v, (2, 2))
        d.line((2, 2 + veil - 1, 15, 2 + veil - 1), fill=SWEEP)
    for passes, colour in ((1, FRAME_DARK + (255,)), (0, (239, 227, 198, 255))):
        for y, row in enumerate(DIGITS[key]):
            for x, ch in enumerate(row):
                if ch == "1":
                    im.putpixel((13 + x + passes, 11 + y + passes), colour) if 13 + x + passes < 18 and 11 + y + passes < 18 else None
    return im


def row(icons_by_id, kit, scale, third="lock", veil=7):
    keys = ["1", "2", "3", "R"]
    ids = [kit[0], kit[1], third, kit[2]]
    out = Image.new("RGBA", (4 * 18 + 3 * 2, 18), (0, 0, 0, 0))
    for i, sid in enumerate(ids):
        out.alpha_composite(slot(icons_by_id[sid], keys[i], sid == "lock", veil if i == 1 else 0), (i * 20, 0))
    return out.resize((out.width * scale, out.height * scale), Image.NEAREST)


def names_ko():
    text = NAMES.read_text(encoding="utf-8")
    block = text[text.index("const SKILLS"):text.index("}", text.index("const SKILLS"))]
    return dict(re.findall(r'&"(\w+)": "([^"]+)"', block))


def sheet(done):
    old = old_icons()
    names = names_ko()
    font = ImageFont.truetype(str(FONT), 12)
    grass = Image.open(FABLE / "tiles_grass_var_1_f01.png").convert("RGBA")
    w, rh = 78 * 4 + 78 + 40 + 330, 2 * 72 + 30
    out = Image.new("RGBA", (w, len(KITS) * rh + 26), (30, 28, 26, 255))
    d = ImageDraw.Draw(out)
    d.text((6, 4), "클래스마다 HUD 스킬 줄(1 2 3 R): 위 기존, 아래 새 화풍. 4배, 1배(어두운 칸 위와 풀 위). 2번 칸은 재사용 대기 가림",
           font=font, fill=(239, 227, 198, 255))
    for i, (cls, kit) in enumerate(KITS.items()):
        y = 26 + i * rh
        d.text((6, y), f"{CLASS_KO[cls]}: " + " / ".join(names.get(s, s) for s in kit), font=font, fill=(239, 227, 198, 255))
        for j, icons_by_id in enumerate((old, done)):
            yy = y + 16 + j * 74
            out.alpha_composite(row(icons_by_id, kit, 4), (6, yy))
            out.alpha_composite(row(icons_by_id, kit, 1), (6 + 78 * 4 + 12, yy))
            bg = Image.new("RGBA", (82, 22))
            for gx in range(0, 82, grass.width):
                for gy in range(0, 22, grass.height):
                    bg.alpha_composite(grass, (gx, gy))
            bg.alpha_composite(row(icons_by_id, kit, 1), (2, 2))
            out.alpha_composite(bg, (6 + 78 * 4 + 12, yy + 24))
            out.alpha_composite(bg.resize((164, 44), Image.NEAREST), (6 + 78 * 5 + 20, yy))
    p = OUT / "contact_f01.png"
    out.save(p)
    print("wrote", p.relative_to(REPO))


def choice_sheet(done):
    """Per class its HUD row with each of its two choice skills on key 3, at 5x and 1x."""
    known = {sid: Image.open(OUT / f"{sid}_f01.png").convert("RGBA") for sid in ICONS} | done
    text = NAMES.read_text(encoding="utf-8")
    text = text[text.index("const CHOICE_SKILLS"):]
    names = dict(re.findall(r'&"(\w+)": "([^"]+)"', text[:text.index("}")]))
    classes = dict(re.findall(r'"(\w+)": "([^"]+)"', NAMES.read_text(encoding="utf-8").split("const CLASSES")[1].split("}")[0]))
    font = ImageFont.truetype(str(FONT), 12)
    wide = 78 * 5 + 78 + 30
    out = Image.new("RGBA", (wide * 2, len(KITS) * 116 + 6), (30, 28, 26, 255))
    d = ImageDraw.Draw(out)
    for i, (cls, kit) in enumerate(KITS.items()):
        for j, sid in enumerate(CHOICES[cls]):
            x, y = 6 + j * wide, 6 + i * 116
            d.text((x, y), f"{classes[cls]} 3: {names[sid]}", font=font, fill=(239, 227, 198, 255))
            out.alpha_composite(row(known, kit, 5, sid, 0), (x, y + 16))
            out.alpha_composite(row(known, kit, 1, sid, 0), (x + 78 * 5 + 10, y + 16))
    p = OUT / "contact_choice_f01.png"
    out.save(p)
    print("wrote", p.relative_to(REPO))


def thief_sheet(done):
    """The thief's HUD row at 8x, 3x and 1x: the pictures he borrowed at first, and his own with each of the two to choose from on key 3."""
    lent = {i: Image.open(OUT / f"{i}_f01.png").convert("RGBA") for i in ("piercing_arrow", "crushing_blow", "judgement", "lock")}
    kit, choice = list(done)[:3], list(done)[3:]
    rows = [(lent, ["piercing_arrow", "crushing_blow", "judgement"], "lock")] + [(lent | done, kit, third) for third in choice]
    out = Image.new("RGBA", (78 * 12 + 40, len(rows) * 154), (30, 28, 26, 255))
    for i, (known, ids, third) in enumerate(rows):
        for scale, x in ((8, 5), (3, 78 * 8 + 15), (1, 78 * 11 + 25)):
            out.alpha_composite(row(known, ids, scale, third, 0), (x, 5 + i * 154))
    p = OUT / "contact_thief_f01.png"
    out.save(p)
    print("wrote", p.relative_to(REPO))


def copy(ids):
    """Byte copies of the icons into game/art/fable/skills/ (test_skill_art compares md5)."""
    GAME.mkdir(parents=True, exist_ok=True)
    for sid in ids:
        shutil.copyfile(OUT / f"{sid}_f01.png", GAME / f"{sid}_f01.png")
    print("copied", len(ids), "icons to", GAME.relative_to(REPO))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    built = icons() if what not in ("choice", "thief") else {}
    if what in ("sheet", "all"):
        sheet(built)
    chosen = choice_icons() if what in ("choice", "all") else {}
    if chosen:
        choice_sheet(chosen)
    his = choice_icons(THIEF) if what in ("thief", "all") else {}
    if his:
        thief_sheet(his)
    if "--copy" in sys.argv:
        copy([*built, *chosen, *his])
