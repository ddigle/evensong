# 시프 시안(R91, 1단계): 허리에 찬 쌍검, 쌍검 휘두르기 8장 x 3방향, 스킬 아이콘 여섯. 생성 0회, 손으로 찍은 점과 코드뿐이다.
# 몸은 새로 그리지 않는다: 04-env/fable-surface/src의 조각 인형(rig.py, poses.py)을 그대로 불러 자세만 더한다.
# 실행: uv run -q --python 3.14.6 assets/concept/03-pixel/thief-draft/src/thief.py [all|sheets|gifs|icons] [--copy]
#   sheets  ../sig_thief_blades_d01.png, ../body_d01_twin.png    gifs  ../thief_d01_*.gif, ../contact_d01.png    icons  ../icon_<id>_d01.png
#   --copy  시트 둘을 game/art/fable/draft/로(--test-look=thief가 읽는다)
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Draft pictures for the thief: worn twin blades, the twin-blade swing on the fable puppet, six skill icons."""
import shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
OUT = SRC.parent
REPO = OUT.parents[3]
FABLE = REPO / "assets" / "concept" / "04-env" / "fable-surface"
GAME = REPO / "game" / "art" / "fable" / "draft"
sys.path.insert(0, str(FABLE / "src"))
import rig  # noqa: E402
from rig import smear, turned, ring  # noqa: E402

rig.LAYOUT["twin"] = (8, 64, 1)  # the sword's layout, so the game can show it in the sword's place


def blade(u, v):
    """A short blade, two thirds of the paladin's sword: brass pommel, dark grip, a small brass guard."""
    if -2.6 <= u < -1.6 and abs(v) <= 0.9:
        return "9"
    if -1.6 <= u < 1.2 and abs(v) <= 0.75:
        return "7"
    if 1.2 <= u < 2.3 and abs(v) <= 1.9:
        return "9" if abs(v) > 0.9 else "8"
    if 2.3 <= u <= 9.8 and abs(v) <= min(1.2, (10.2 - u) * 0.7):
        return "1" if v < 0.15 else "2"


rig.TOOLS["blade"] = blade


def off(at, angle, **kw):
    """The other hand's blade as a layer of its own with its outline, the hand drawn over the grip (rig.compose holds one tool)."""
    la = turned(blade, at, angle, **kw)
    la = {p: "A" for p in ring(la)} | la
    x, y = round(at[0]), round(at[1])
    return la | {(x - 1, y - 1): "M", (x, y - 1): "I", (x - 1, y): "I", (x, y): "O"}


def f(**k):
    return k


def two(r, ra, l, la, rz="front", lz="front", trail=None, **k):
    """A pose with both blades: right hand r at angle ra, left hand l at la; z front or back of the body."""
    p = dict(k, r=r, l=l, tool=("blade", r[-1] if isinstance(r, list) else r, ra), z=rz)
    if rz == "back":
        p["rz"] = "back"
    if lz == "back":
        p["lz"] = "back"
    lay = off(l[-1] if isinstance(l, list) else l, la)
    under = [smear(*t) for t in (trail or [])]
    p["under"] = under + ([lay] if lz == "back" else [])
    p["over"] = [lay] if lz == "front" else []
    return p


def flip(p):
    """The same pose with the hands changed over (south and north: the shoulders stand evenly about x = 16)."""
    q = dict(p)
    q["r"], q["ra"], q["l"], q["la"] = _m(p["l"]), -p["la"], _m(p["r"]), -p["ra"]
    q["rz"], q["lz"] = p.get("lz", "front"), p.get("rz", "front")
    if "t" in p:
        q["t"] = (-p["t"][0], p["t"][1])
    if "trail" in p:
        q["trail"] = [(32 - t[0], t[1], t[2], t[3], -t[4], -t[5], *t[6:]) for t in p["trail"]]
    return q


def _m(at):
    return [_m(a) for a in at] if isinstance(at, list) else (32 - at[0], at[1])


# In the 3D view a picture sinks into the ground a few px under the feet: no blade points straight down, no trail goes under y 35.
# two cuts of four frames: right hand (blow on frame 1), left hand (blow on frame 5); frames 3 and 7 = the next hand already lifted
_S = [
    f(t=(-1, 0), r=(7, 20), ra=-58, l=(23, 28), la=128, legs="wide"),
    f(t=(1, 1), r=(20, 28), ra=108, l=(24, 25), la=60, legs="wide", trail=[(16, 23.5, 15.5, 11, 290, 118, 5)]),
    f(t=(1, 1), r=(20, 28), ra=98, l=(24, 23), la=52, legs="wide", trail=[(17, 24, 14.5, 10.5, 215, 112, 1.8)]),
    f(t=(1, 0), r=(11, 27), ra=238, l=(25, 21), la=50, legs="wide"),
]
_N = [
    f(t=(1, 0), r=(25, 21), ra=58, l=(9, 27), la=-125, legs="wide"),
    f(t=(-1, -1), r=[(13, 21), (9, 16)], ra=-58, rz="back", l=(8, 25), la=-70, legs="wide", trail=[(15, 20, 15.5, 14, 95, -54, 5)]),
    f(t=(-1, -1), r=[(13, 21), (9, 17)], ra=-72, rz="back", l=(8, 23), la=-58, legs="wide", trail=[(15, 21, 15, 14, 20, -64, 1.8)]),
    f(t=(-1, 0), r=(23, 27), ra=125, l=(7, 21), la=-52, legs="wide"),
]
_E = [
    f(t=(-1, 0), r=(9, 20), ra=-56, rz="back", l=(23, 26), la=70, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(24, 26), ra=112, l=(24, 21), la=20, lz="back", legs="step_a", trail=[(18, 25, 15.5, 14.5, -60, 104, 5)]),
    f(t=(1, 1), h=(2, 1), r=(24, 27), ra=116, l=(22, 21), la=-8, lz="back", legs="step_a", trail=[(18, 26, 15.5, 14, 20, 118, 1.8)]),
    f(t=(0, 0), r=(20, 28), ra=108, l=(21, 20), la=-28, lz="back", legs="wide"),
    f(t=(-1, 0), r=(12, 27), ra=246, l=(20, 19), la=-40, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(11, 26), ra=235, l=(27, 23), la=92, lz="back", legs="step_b", trail=[(19, 24, 16, 13, -50, 84, 5)]),
    f(t=(1, 1), h=(2, 1), r=(10, 24), ra=262, l=(27, 25), la=106, lz="back", legs="step_b", trail=[(19, 25, 16, 12.5, 20, 98, 1.8)]),
    f(t=(0, 0), r=(9, 22), ra=-72, rz="back", l=(24, 27), la=95, lz="back", legs="wide"),
]
POSES = {"south": _S + [flip(p) for p in _S], "east": _E, "north": _N + [flip(p) for p in _N]}
TWIN = {face: [two(**p) for p in ps] for face, ps in POSES.items()}


# ---- the worn blades (● R21: twin blades at the waist). A (recommended): bare at both hips, hilts at the belt, points down and out; B: crossed behind
# the waist, the hilts standing out at both sides. Sheathed ones read as leaves at 1x, so the steel shows. One 32 cell per direction, like sig_*_f01.png;
# (grip, angle, length) per blade
WORN = {
    "a": {"south": [((8.5, 24.5), 203, 0.75), ((23.5, 24.5), 157, 0.75)], "east": [((13.5, 25.5), 232, 0.85)],
          "north": [((8.5, 24.5), 203, 0.75), ((23.5, 24.5), 157, 0.75)]},
    "b": {"south": [((8, 23), 118, 1), ((24, 23), 242, 1)], "east": [((12, 24), 215, 0.8)], "north": [((8, 23), 118, 1), ((24, 23), 242, 1)]},
}


def worn(kind="a"):
    s = Image.new("RGBA", (96, 32))
    for i, face in enumerate(("south", "east", "north")):
        for at, angle, fs in WORN[kind][face]:
            la = turned(blade, at, angle, fs=fs)
            for (x, y), q in ({p: "A" for p in ring(la)} | la).items():
                assert 0 <= x < 32 and 0 <= y < 32, (kind, face, x, y)
                s.putpixel((i * 32 + x, y), rig.RGB[q] + (255,))
    return s


def sheets():
    worn().save(OUT / "sig_thief_blades_d01.png")
    worn("b").save(OUT / "sig_thief_blades_d01b.png")
    rig.sheet("twin", TWIN).save(OUT / "body_d01_twin.png")
    print("wrote sig_thief_blades_d01.png body_d01_twin.png")


# ---- previews on grass: the body's own sheets with the worn blades, as the game puts them together
GRASS = (92, 120, 64, 255)
BOB = {"walk": [0, 0, -1, 0, 0, -1], "idle": [0, 0, 1, 1]}  # RigAnchorsFable.TORSO


def cell_of(sheet, c, row, col):
    return sheet.crop((col * c, row * c, col * c + c, row * c + c))


def dressed(anim, row, i, kind=""):
    """One 64 cell of walk / idle with the worn blades on it (kind "b": behind the body but facing north)."""
    body = Image.open(FABLE / f"body_f01_{anim}.png").convert("RGBA")
    sig = Image.open(OUT / f"sig_thief_blades_d01{kind}.png")
    out = Image.new("RGBA", (64, 64))
    layers = [(cell_of(body, 32, row, i), 0), (sig.crop((row * 32, 0, row * 32 + 32, 32)), BOB[anim][i])]
    for la, dy in reversed(layers) if kind == "b" and row == 0 else layers:
        out.alpha_composite(la, (16, 16 + dy))
    return out


def strip(cells, scale):
    """Cells side by side on grass: south, east, north, west (the east one mirrored)."""
    cells = cells + [cells[1].transpose(Image.Transpose.FLIP_LEFT_RIGHT)]
    g = Image.new("RGBA", (len(cells) * 56, 52), GRASS)
    for k, c in enumerate(cells):
        g.alpha_composite(c.crop((4, 8, 60, 60)), (k * 56, 0))
    return g.resize((g.width * scale, g.height * scale), Image.NEAREST)


def gif(name, frames, ms):
    ims = [i.convert("RGB").convert("P", palette=Image.Palette.ADAPTIVE) for i in frames]
    ims[0].save(OUT / name, save_all=True, append_images=ims[1:], duration=ms, loop=0, disposal=2)
    print("wrote", name)


def gifs():
    twin = Image.open(OUT / "body_d01_twin.png")
    gif("thief_d01_walk.gif", [strip([dressed("walk", r, i) for r in range(3)], 4) for i in range(6)], 120)
    gif("thief_d01b_walk.gif", [strip([dressed("walk", r, i, "b") for r in range(3)], 4) for i in range(6)], 120)
    gif("thief_d01_twin.gif", [strip([cell_of(twin, 64, r, i + 1) for r in range(3)], 4) for i in range(8)], 100)
    sheet = Image.new("RGBA", (9 * 64, 4 * 64), GRASS)
    for r in range(3):
        sheet.alpha_composite(dressed("walk", r, 0), (0, r * 64))
        for i in range(8):
            sheet.alpha_composite(cell_of(twin, 64, r, i + 1), ((i + 1) * 64, r * 64))
    sig = {c: Image.open(FABLE / f"sig_{c}_f01.png").convert("RGBA") for c in
           ("paladin_shield", "miner_pickaxe", "archer_bow", "cleric_lamp", "herbalist_pouch")}
    body = Image.open(FABLE / "body_f01_walk.png").convert("RGBA")
    for k, im in enumerate(sig.values()):  # beside the five, facing south
        c = Image.new("RGBA", (32, 32))
        back = k in (1, 2, 3)
        for la in ((im.crop((0, 0, 32, 32)), cell_of(body, 32, 0, 0)) if back else (cell_of(body, 32, 0, 0), im.crop((0, 0, 32, 32)))):
            c.alpha_composite(la)
        sheet.alpha_composite(c, (16 + 48 * (k + 1), 208))
    sheet.alpha_composite(dressed("walk", 0, 0).crop((16, 16, 48, 48)), (16, 208))
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(OUT / "contact_d01.png")
    print("wrote contact_d01.png")


if __name__ == "__main__":
    what = [a for a in sys.argv[1:] if not a.startswith("--")] or ["all"]
    if what[0] in ("all", "sheets"):
        sheets()
    if what[0] in ("all", "gifs"):
        gifs()
    if what[0] in ("all", "icons"):
        import icons
        icons.build(OUT)
    if "--copy" in sys.argv:
        GAME.mkdir(parents=True, exist_ok=True)
        for n in ("sig_thief_blades_d01.png", "body_d01_twin.png"):
            shutil.copyfile(OUT / n, GAME / n)
            print("copied", n)
