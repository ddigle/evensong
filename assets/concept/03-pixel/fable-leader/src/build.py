# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""보스 1 이단의 지도자 새 화풍 시트 만들기.
입력: src/parts.py(글자 격자 조각), src/heap_raw_b.png(쓰러진 몸), ../../fable-saint/src/pillar.py(기둥, 뿌리 없이). id는 ../prompts.md.
출력: ../leader_f01_<동작>.png(+ _emissive), pillar_f01.png(+ _glint), vfx/, 대조·미리보기·measure_f01.txt. --copy면 game/art/fable/leader/로 바이트 복사.
실행: uv run -q --python 3.13 assets/concept/03-pixel/fable-leader/src/build.py [--copy]

칸과 열은 기존 시트(boss_leader_v03)와 같다: 몸 칸 56x48(발점 (28, 48)), 공격·시전 칸 64x64(몸 칸이 (4, 6)에), 줄 = 남·동·북(서 = 동 반전).
장마다 몸이 바뀌지 않게(사람의 지적, PR #141) 몸은 조각 하나씩을 정수 px로 옮기기만 한다:
  화로(뒤) < 예복(탄 밑단은 땅에 붙어 있다: 몸이 낮아지면 그 위의 민무늬 줄이 밑단 뒤로 들어간다) < 화로(앞) < 팔 < 얼굴·관 < 앞 팔
팔과 불꽃만 장마다 다르다. 죽음의 뒤 장면만 생성 그림(쓰러진 몸)이다. measure()가 잰다.
"""
import importlib.util, shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(SRC))
import fx  # noqa: E402
import parts as P  # noqa: E402

OUT = SRC.parent
SAINT = OUT.parent / "fable-saint"
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "leader"
FACES = ["south", "east", "north"]
BODY, ACTION, AT = (56, 48), (64, 64), (4, 6)
OFF_X = {"south": 16, "east": 1, "north": 2}  # a view's x -> the body cell's: the body and its staff together fill the 26 px hit box
OFF_Y = 3  # row 44 of a view is the feet row 47
BOX = (15, 40)  # the hit box (Config.BOSS r 13) in body cell x
GROUND = 44
HEM_Y = 37  # from here down the robe stands on the ground: a lowered body loses plain rows above it, the charred edge stays as it is
# frames, columns before them (the start picture), the blow's column (south, east, north; BossSim.HIT_COLUMN_*), a fitting fps
ANIMS = {"walk": (6, 0, None, 9), "idle": (4, 0, None, 5), "attack": (8, 1, (5, 3, 3), 10), "hurt": (6, 0, None, 30), "death": (7, 0, None, 10),
         "cast": (8, 1, (3, 3, 3), 10)}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for k, v in P.PAL.items()}
KEY = {v: k for k, v in RGB.items()}
FIRE = "FGH"
STRONG, WEAK = 255, 140  # _emissive: A 255 = glows; RGB = strength: the brazier's fire (the light sits on it), the eyes and the burnt mitre


# ---- layers: dict (x, y) -> colour letter; a lower case "f", "g", "h" is the weak glow's colour (eyes, burnt edge)
def part(p, weak=False):
    x0, y0, rows = p
    assert len({len(r) for r in rows}) == 1, [(i, len(r)) for i, r in enumerate(rows)]
    return {(x0 + i, y0 + j): (c.lower() if weak and c in FIRE else c) for j, r in enumerate(rows) for i, c in enumerate(r) if c not in " ."}


def cloth(p):
    """A part of him that is not the staff's fire: what smoulders on it glows weakly, its brightest red is the cloth's (T), not the fire's (S)."""
    return {q: "T" if c == "S" else c for q, c in part(p, weak=True).items()}


def move(layer, dx, dy):
    return {(x + dx, y + dy): c for (x, y), c in layer.items()}


def over(*layers):
    out = {}
    for la in layers:
        out.update(la)
    return out


SWAP = {"T": "R", "R": "R", "r": "r"}


def flip(layer, axis, relight=True):
    """Mirrored left to right (x -> axis - x). The light stays on the upper left: the bright edge that would come to the right goes."""
    out = {(axis - x, y): (SWAP.get(c, c) if relight else c) for (x, y), c in layer.items()}
    if relight:
        for (x, y), c in list(out.items()):
            if c == "R" and out.get((x - 1, y)) == "k" and out.get((x, y - 1)) in ("k", "T"):
                out[(x, y)] = "T"
            elif c == "R" and out.get((x + 1, y)) == "k":
                out[(x, y)] = "r"
    return out


# ---- the staff: a shaft drawn from `butt` to `bowl`, the basket (always the same pixels, turned by quarters) and what burns in it
def line(a, b):
    n = max(abs(b[0] - a[0]), abs(b[1] - a[1]), 1)
    return [(round(a[0] + (b[0] - a[0]) * i / n), round(a[1] + (b[1] - a[1]) * i / n)) for i in range(n + 1)]


def shaft(bowl, butt):
    core = line(bowl, butt)
    out = {}
    for i, p in enumerate(core):
        for q in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            out.setdefault((p[0] + q[0], p[1] + q[1]), "k")
    for i, p in enumerate(core[:-1]):
        out[p] = "4" if i < 5 else ("2" if i % 9 == 8 else "3")
    out[core[-1]] = "k"
    return out


TURN = {0: lambda x, y: (x, y), 1: lambda x, y: (-y, x), -1: lambda x, y: (y, -x), 2: lambda x, y: (-x, -y)}
SPILL = {0: (0, 0), 1: (6, 8), -1: (-6, 8), 2: (0, 14)}
FLAMES = {"flame": P.FLAMES, "flare": P.FLARES, "gutter": P.GUTTERS}


def head_of_staff(bowl, turn=0, flame=("flame", 0)):
    b = {TURN[turn](x, y): c for (x, y), c in part(P.BOWL).items()}
    f = move(part(FLAMES[flame[0]][flame[1] % len(FLAMES[flame[0]])]), *SPILL[turn]) if flame else {}
    if not flame:
        b = {p: ({"F": "r", "G": "S", "H": "S"}.get(c, c)) for p, c in b.items()}
    return move(over(b, f) if turn == 0 else over(f, b), *bowl)


# ---- the views' pieces. MID: x -> MID - x mirrors a view about its body's middle line
MID = {"south": 27, "north": 47}
HEAD = {"south": P.HEAD_S, "east": P.HEAD_E, "north": P.HEAD_N}
ROBE = {"south": P.ROBE_S, "east": P.ROBE_E, "north": P.ROBE_N}
HEMS = {"south": P.HEM_S, "east": P.HEM_E, "north": P.HEM_N}
BRIM = 14  # the mitre's last row in HEAD_*


def make_pieces(face):
    robe, head = cloth(ROBE[face]), cloth(HEAD[face])
    return {"robe": {p: c for p, c in robe.items() if p[1] < HEM_Y}, "face": {p: c for p, c in head.items() if p[1] > BRIM},
            "mitre": {p: c for p, c in head.items() if p[1] <= BRIM}, "hem": [over({p: c for p, c in robe.items() if p[1] >= HEM_Y}, cloth((ROBE[face][0], GROUND - 2, h))) for h in HEMS[face]]}


ARMS = {k: cloth(getattr(P, k)) for k in dir(P) if k.startswith(("ARM_", "PALM_", "FAR_"))}
S_TO_N = 10  # the south body's x 3 is the north body's x 13
for k in ("ARM_UP", "PALM_UP", "ARM_LOW", "ARM_BACK", "ARM_CROSS", "ARM_DOWN", "ARM_OUT"):
    ARMS[k + "_S_FLIP"] = flip(ARMS[k + "_S"], MID["south"])
    ARMS[k + "_N"] = move(ARMS[k + "_S_FLIP"], S_TO_N, 0)  # from behind the same arm is on the other side of the picture
    ARMS[k + "_N_FLIP"] = move(ARMS[k + "_S"], S_TO_N, 0)


def arm(a):
    """An arm by name, or (name, dx, dy) on top of the body's move."""
    n, dx, dy = a if isinstance(a, tuple) else (a, 0, 0)
    return move(ARMS[n], dx, dy)


def compose(pc, face, staff=None, arms=(), front=(), body=(0, 0), head=(0, 0), mitre=(0, 0), hem=0, hem_dx=None, orb=None, behind=False, dead=False):
    """One pose. staff: dict(bowl, butt, turn, flame) in view coordinates (it does not move with the body). arms under the head, front arms over it."""
    sh = shaft(staff["bowl"], staff["butt"]) if staff else {}
    hd = head_of_staff(staff["bowl"], staff.get("turn", 0), staff.get("flame", ("flame", 0))) if staff else {}
    under, mid, top = {}, {}, {}
    if behind:
        under = over(sh, hd)
    elif staff and staff.get("over"):
        top = over(sh, hd)
    else:
        mid = over(sh, hd)
    fc, mt = pc["face"], pc["mitre"]
    if dead:
        fc = {p: ("k" if c in "fgh" else c) for p, c in fc.items()}
    hx, hy = body[0] + head[0], body[1] + head[1]
    robe = {p: c for p, c in move(pc["robe"], *body).items() if p[1] < HEM_Y}  # a lowered body goes down behind its hem
    out = over(under, robe, move(pc["hem"][hem], body[0] if hem_dx is None else hem_dx, 0), mid,
               *[move(arm(a), *body) for a in arms], move(fc, hx, hy), move(mt, hx + mitre[0], hy + mitre[1]), top, *[move(arm(a), *body) for a in front],
               move(part(P.ORB, weak=True), *orb) if orb else {})  # weak: the light and the gathering sparks stay on the brazier
    return out


def grounded(g, last=GROUND):
    return {p: c for p, c in g.items() if p[1] <= last}


# ---- the poses
REST = {"south": dict(bowl=(2, 16), butt=(2, 44)), "east": dict(bowl=(36, 16), butt=(36, 44)), "north": dict(bowl=(35, 16), butt=(35, 44))}
REST_ARMS = {"south": ["ARM_HANG_S", "ARM_STAFF_S"], "east": ["ARM_STAFF_E"], "north": ["ARM_HANG_N", "ARM_STAFF_N"]}


def st(face, dy=0, flame=("flame", 0), **more):
    r = REST[face]
    return dict(bowl=(r["bowl"][0], r["bowl"][1] + dy), butt=(r["butt"][0], r["butt"][1] + dy), flame=flame, **more)


def at(bowl, butt, flame=("flare", 0), turn=0, **more):
    return dict(bowl=bowl, butt=butt, flame=flame, turn=turn, **more)


def rest_arms(face, staff_dy=0):
    """The resting arms; the hand on the staff goes with it."""
    return [(a, 0, staff_dy) if "STAFF" in a else a for a in REST_ARMS[face]]


def common(face):
    walk, idle = [], []
    # six steps: the robe bobs 1 px, a boot shows under the hem on either side, the staff is lifted and planted once
    for k, (dy, hem, sy) in enumerate([(0, 0, 0), (1, 1, 0), (0, 1, -1), (0, 0, -2), (1, 2, -1), (0, 2, 0)]):
        walk.append(dict(staff=st(face, sy, ("flame", k)), arms=rest_arms(face, sy - dy), body=(0, dy), hem=hem))
    for k in range(4):
        idle.append(dict(staff=st(face, 0, ("flame", k)), arms=rest_arms(face, -(k // 2)), body=(0, k // 2)))
    b = {"south": 1, "east": -1, "north": 1}[face]
    # a hit plays frames 0-2 and goes back to standing: a flinch of 2 px at most, or a party's blows would make him bob (the saint's is 3).
    # a stun holds frame 3 (LeaderArt.STUN_FRAME): the head hanging, the mitre slipped; the robe stays up, only the head goes down over it
    hurt = [dict(staff=st(face, 0, ("gutter", 0)), arms=rest_arms(face), body=(b, 1), head=(b, 0)),
            dict(staff=st(face, 0, ("gutter", 1)), arms=rest_arms(face, -1), body=(b, 2), head=(b, 0)),
            dict(staff=st(face, 0, ("gutter", 0)), arms=rest_arms(face), body=(b, 1), mitre=(b, 0)),
            dict(staff=st(face, 0, ("gutter", 1)), arms=rest_arms(face, -2), body=(b, 2), head=(0, 4), mitre=(b, 1)),
            dict(staff=st(face, 0, ("flame", 1)), arms=rest_arms(face), body=(0, 1), head=(0, 1)), dict(staff=st(face, 0, ("flame", 0)), arms=rest_arms(face))]
    return walk, idle, hurt


def rest(face, k=0):
    return dict(staff=st(face, 0, ("flame", k)), arms=rest_arms(face))


def attack(face):
    """The cleave (staff swung over the fan). Every column up to the blow only draws it back; the blow is the first one where it is out and low."""
    r = rest(face)
    if face == "south":
        back = dict(arms=["ARM_LOW_S", "ARM_BACK_S"])
        hold = [dict(back, staff=at((21, 19), (0, 40), ("flame", 1)), body=(-2, 2)), dict(back, staff=at((20, 17), (0, 41), ("flare", 1)), body=(-3, 3)),
                dict(back, staff=at((20, 17), (0, 42), ("flare", 2)), body=(-3, 4))]
        low = dict(arms=["ARM_CROSS_S"], front=["ARM_DOWN_S"], staff=at((29, 37), (16, 27), ("flare", 0), 1), body=(2, 2), head=(1, 1), hem=2)
        swept = dict(arms=["ARM_CROSS_S_FLIP"], front=["ARM_DOWN_S_FLIP"], staff=at((-2, 38), (11, 27), ("flame", 2), -1), body=(-1, 2), head=(-1, 1), hem=1)
        home = dict(arms=["ARM_HANG_S", ("ARM_STAFF_S", -1, 2)], staff=at((-3, 24), (4, 44), ("flame", 3)), body=(0, 1))
        return [r, dict(staff=st(face, -1, ("flame", 2)), arms=rest_arms(face, -2), body=(0, 1)), *hold, low, swept, home, r]
    if face == "east":
        hold = dict(arms=[], front=["ARM_BACK_E"], staff=at((19, 18), (38, 40), ("flare", 1)), body=(4, 4), behind=True)
        low = dict(front=["ARM_FWD_E"], staff=at((45, 36), (33, 26), ("flare", 0), 1, over=False), body=(3, 2), head=(2, 1), hem=1)
        after = dict(front=[("ARM_FWD_E", 0, 1)], staff=at((44, 40), (32, 28), ("flame", 2), 1), body=(3, 4), head=(2, 1), hem=1)
        home = dict(arms=["ARM_STAFF_E"], staff=at((39, 20), (35, 44), ("flame", 3)), body=(1, 1))
        return [r, dict(staff=st(face, -1, ("flame", 2)), arms=rest_arms(face, -2), body=(0, 1)), hold, low, after, home, r, r, r]
    hold = dict(arms=["ARM_LOW_N", "ARM_BACK_N"], staff=at((17, 17), (38, 40), ("flare", 1)), body=(3, 4), behind=True)
    low = dict(arms=["ARM_LOW_N"], front=["ARM_OUT_N"], staff=at((1, 19), (8, 33), ("flare", 0)), body=(-1, 1), head=(-1, 1), hem=1, behind=True)
    swept = dict(arms=["ARM_LOW_N_FLIP"], front=["ARM_OUT_N_FLIP"], staff=at((46, 20), (39, 34), ("flame", 2)), body=(0, 2), head=(1, 0), hem=2, behind=True)
    return [r, dict(staff=st(face, -1, ("flame", 2)), arms=rest_arms(face, -2), body=(0, 1)), hold, low, swept,
            dict(staff=st(face, 0, ("flame", 3)), arms=rest_arms(face, -1), body=(0, 1)), r, r, r]


def cast(face):
    """The volley and the burning ground: crouched under the flaring staff with the fire gathering in the free hand, then up and thrown out."""
    r = rest(face)
    if face == "east":
        up = dict(staff=at((35, 17), (35, 43), ("flare", 1)), arms=[("PALM_E", -2, 8), "ARM_UP_E"], body=(0, 5), head=(0, 1))
        first = dict(up, staff=st(face, 0, ("flame", 2)), body=(0, 2), head=(0, 0))
        out = dict(staff=st(face, 0, ("gutter", 0)), arms=["FAR_OUT_E", ("ARM_STAFF_E", -2, 0)], body=(2, 0), hem=1)
        return [r, first, dict(up, orb=(31, 33)), out, dict(out, staff=st(face, 0, ("gutter", 1)), arms=["FAR_OUT_E", ("ARM_STAFF_E", -1, -1)], body=(1, 1)),
                dict(r, body=(0, 1), arms=rest_arms(face, -1)), r, r, r]
    s = face == "south"
    x = 2 if s else 35
    d = 1 if s else -1
    up_arm, palm = ("ARM_UP_S", "PALM_UP_S") if s else ("ARM_UP_N", "PALM_UP_N")
    up = dict(staff=at((x + d, 17), (x + d, 43), ("flare", 1)), arms=[(up_arm, d, 0)], front=[(palm, d, 0)], body=(-d, 5), head=(0, 1), orb=(21 if s else 16, 21))
    first = dict(staff=st(face, 0, ("flame", 2)), arms=[(up_arm, 0, 0)], front=[palm], body=(0, 2))
    thrown = "ARM_OUT_S" if s else "ARM_OUT_N"
    hold = [a for a in REST_ARMS[face] if "STAFF" in a]
    out = dict(staff=st(face, 0, ("gutter", 0)), arms=[*hold, thrown], body=(0, 0), hem=1)
    return [r, first, up, out, dict(out, staff=st(face, 0, ("gutter", 1)), body=(0, 1)), dict(r, body=(0, 1), arms=rest_arms(face, -1)), r, r, r]


def heap(face):
    """The generated heap (heap_raw_b.png): its own pixels on our palette, as sooty as he was. North is the same body the other way round."""
    im = Image.open(SRC / "heap_raw_b.png").convert("RGBA")
    pal = [RGB[k] for k in "kDrRT12345"]

    def near(c):
        c = [v * 0.8 for v in c]
        return KEY[min(pal, key=lambda q: (q[0] - c[0]) ** 2 * 3 + (q[1] - c[1]) ** 2 * 4 + (q[2] - c[2]) ** 2 * 2)]
    g = {(x, y): near(im.getpixel((x, y))[:3]) for y in range(im.height) for x in range(im.width) if im.getpixel((x, y))[3] >= 128}
    x0, x1, y1 = min(x for x, _ in g), max(x for x, _ in g), max(y for _, y in g)
    mid = 28 - OFF_X[face]  # the feet
    g = move(g, mid - (x0 + x1 + 1) // 2 + 2, GROUND - y1 - 1)
    return flip(g, 2 * mid - 1, relight=False) if face == "north" else g


FALL_RIGHT = ("east", "north")  # the staff stood on that side: it falls there
FALL_PAL = "kDrRTS12345FGH"
# R85 (사람이 정함, art review 12-11): the east and north pitch-over frames' bone colours (the stole and trim, seen edge-on or from behind)
# read as a bone-rimmed oval and as ribs; above the staff lying on the ground (its rows: FALL_STAFF_ROWS) they go to the robe's reds.
FALL_DULL_FACES = ("east", "north")
FALL_DULL = {"5": "R", "4": "r", "3": "D"}
FALL_STAFF_ROWS = 3


def fall(face):
    """The pitch-over between the knees (column 2) and the heap: two generated frames (fall_raw_<face>.png, animate_image from column 2 to
    column 3, its frames 2 and 3; job ids in ../prompts.md), each pixel the nearest palette colour, in view coordinates. Before them the
    kneeling body jumped to the heap in one frame (2026-12-11 animation pass)."""
    im = Image.open(SRC / f"fall_raw_{face}.png").convert("RGBA")
    pal = [RGB[k] for k in FALL_PAL]

    def near(c):
        return KEY[min(pal, key=lambda q: (q[0] - c[0]) ** 2 * 3 + (q[1] - c[1]) ** 2 * 4 + (q[2] - c[2]) ** 2 * 2)]
    ox, oy = origin("death", face)
    out = []
    for i in range(im.width // BODY[0]):
        g = {}
        for y in range(BODY[1]):
            for x in range(BODY[0]):
                p = im.getpixel((i * BODY[0] + x, y))
                if p[3] >= 128:
                    g[(x - ox, y - oy)] = near(p[:3])
        # the light stays on the brazier: its flame (the biggest patch of fire) glows strong, the embers the model drew on the
        # mitre and robe weak, as in the hand-built frames
        fire = {q for q, c in g.items() if c in FIRE}
        patches = []
        while fire:
            todo, patch = [fire.pop()], set()
            while todo:
                q = todo.pop()
                patch.add(q)
                for n in ((q[0] + 1, q[1]), (q[0] - 1, q[1]), (q[0], q[1] + 1), (q[0], q[1] - 1)):
                    if n in fire:
                        fire.remove(n)
                        todo.append(n)
            patches.append(patch)
        for patch in sorted(patches, key=len)[:-1]:
            for q in patch:
                g[q] = g[q].lower()
        g = move(g, 0, GROUND - max(y for _, y in g))  # on the feet row (the model left some 1-2 px up)
        if face in FALL_DULL_FACES:  # R85: the robe's bone bands read as a bone-rimmed oval (east) and ribs (north)
            g = {q: FALL_DULL.get(c, c) if q[1] < GROUND - FALL_STAFF_ROWS else c for q, c in g.items()}
        out.append(grounded(g))
    return out


def death(pc, face):
    """Staggers, sinks to its knees on its own pixels, pitches over (fall()); then the heap with the mitre beside it and the staff fallen across
    the front, its embers going out."""
    s = -1 if face != "south" else 1  # the side the staff falls to: away from the body
    bx, by = REST[face]["bowl"]
    w = {"south": -1, "east": 1, "north": 1}[face]
    seq = [compose(pc, face, staff=st(face, 0, ("gutter", 0)), arms=rest_arms(face), body=(-w, 2), head=(-w, 1)),
           compose(pc, face, staff=at((bx + w, 18), (bx, 44), ("gutter", 1)), arms=rest_arms(face, -3), body=(-w, 8), head=(0, 3), mitre=(-w, 0)),
           compose(pc, face, staff=at((bx + 4 * w, 23), (bx - w, 44), ("gutter", 0)), arms=[], body=(-w, 15), head=(0, 4), mitre=(-2 * w, 1), dead=True)]
    seq = [grounded(g) for g in seq]
    h = heap(face)
    mid = 28 - OFF_X[face]
    left = min(x for x, _ in h)
    right = max(x for x, _ in h)
    if face in FALL_RIGHT:
        b, e, t = (right - 5, GROUND - 2), (right - 30, GROUND - 2), 1
    else:
        b, e, t = (left + 5, GROUND - 2), (left + 30, GROUND - 2), -1
    seq += fall(face)
    for k in range(2, 4):
        staff = over(shaft(b, e), head_of_staff(b, t, None))
        if k < 3:
            embers = part(P.GUTTERS[k % 2])
            staff = over(move(embers, b[0] + (4 if t > 0 else -4), b[1] + 5), staff)
        else:
            staff.update({(b[0] + 4 * t, b[1] - 1): "F", (b[0] + 4 * t, b[1]): "G", (b[0] + 4 * t, b[1] + 1): "F"})
        seq.append(grounded(over(h, staff)))
    return seq


def build_frames():
    sheets, pieces = {}, {}
    for face in FACES:
        pc = pieces[face] = make_pieces(face)
        walk, idle, hurt = common(face)
        poses = {"walk": walk, "idle": idle, "hurt": hurt, "attack": attack(face), "cast": cast(face)}
        sheets[face] = {a: [compose(pc, face, **p) for p in v] for a, v in poses.items()}
        sheets[face] = {a: [grounded(g) for g in v] for a, v in sheets[face].items()}
        sheets[face]["death"] = death(pc, face)
    return pieces, sheets


# ---- output
def cell(a):
    return ACTION if a in ("attack", "cast") else BODY


def origin(a, face):
    """View (0, 0) in a cell of sheet a."""
    dx, dy = AT if a in ("attack", "cast") else (0, 0)
    return OFF_X[face] + dx, OFF_Y + dy


def to_image(layer, a, face, j, i):
    w, h = cell(a)
    im, em = Image.new("RGBA", (w, h)), Image.new("RGBA", (w, h))
    ox, oy = origin(a, face)
    for (x, y), c in layer.items():
        q = (x + ox, y + oy)
        assert 0 <= q[0] < w and 0 <= q[1] < h, (a, face, i, q)
        im.putpixel(q, RGB[c.upper() if c in "fgh" else c] + (255,))
        if c.upper() in FIRE and c.isalpha():
            em.putpixel(q, ((WEAK,) if c in "fgh" else (STRONG,)) * 3 + (255,))
    return im, em


def save(im, name):
    (OUT / name).parent.mkdir(parents=True, exist_ok=True)
    im.save(OUT / name, optimize=True)


def measure(pieces):
    """On the saved sheets, every frame against the rest picture: the figure's box (px), what leaves the 26 px hit box, and how many pixels of the
    mitre, the face and the robe are found unchanged at the best whole-pixel offset (an arm or the hem may cover some, none may be redrawn)."""
    lines, bad = [], []
    tallest = 0
    for j, face in enumerate(FACES):
        for a, (n, first, hit, _) in ANIMS.items():
            im = Image.open(OUT / f"leader_f01_{a}.png").convert("RGBA")
            w, h = cell(a)
            ox, oy = origin(a, face)
            feet = oy + GROUND + 1
            pc = {k: {(x + ox, y + oy): RGB[c.upper() if c in "fgh" else c] for (x, y), c in pieces[face][k].items()} for k in ("mitre", "face", "robe")}
            for i in range(n + first):
                c = im.crop((i * w, j * h, (i + 1) * w, (j + 1) * h))
                px, b = c.load(), c.getbbox()
                lo, hi = BOX[0] + (w - BODY[0]) // 2, BOX[1] + (w - BODY[0]) // 2
                out_l, out_r = max(lo - b[0], 0), max(b[2] - 1 - hi, 0)
                got = {}
                for k, la in pc.items():
                    best = (-1, None)
                    for dy in range(-1, 22):
                        for dx in range(-5, 6):
                            m = sum(1 for (x, y), q in la.items() if 0 <= x + dx < w and 0 <= y + dy < h and px[x + dx, y + dy] == q + (255,))
                            if m > best[0]:
                                best = (m, (dx, dy))
                    got[k] = (round(100 * best[0] / len(la)), best[1])
                height = feet - b[1]
                tallest = max(tallest, height)
                mark = " <- held" if hit and i == hit[j] - 1 else (" <- blow" if hit and i == hit[j] else "")
                lines.append(f"{face:5} {a:6} {i}  {b[2] - b[0]:2}x{height:2}  over the box {out_l},{out_r}  " +
                             "  ".join(f"{k} {v[0]:3}% {v[1]}" for k, v in got.items()) + mark)
                if a != "death":
                    if got["mitre"][0] < 90 or got["face"][0] < 55:
                        bad.append(lines[-1])
                    if height > 45:
                        bad.append("too tall: " + lines[-1])
                    if (a in ("walk", "idle", "hurt") or (hit and (i < hit[j]))) and max(out_l, out_r) > 1:
                        bad.append("leaves the hit box: " + lines[-1])
    lines.append(f"tallest {tallest}")
    (OUT / "measure_f01.txt").write_text("\n".join(lines) + "\n", encoding="utf8", newline="\n")
    print("\n".join(bad) or "measure: nothing out of line", f"| tallest {tallest}")


# the broken pillar: its lowest drum cut through on a slant (the flat grey of the break, no peaks: upright splinters over round stones looked like a
# campfire in his light), its capital lying before it, and square-edged pieces. Letters: fable-saint/src/pillar.py HEX
BREAK = (9, 36, [".kkkk.........",
                 "kLMMMkkk......",
                 "kMLMMMMLkkk...",
                 "kPMMLMMMMMMkk.",
                 "KPPLMMLMMMLMMk",
                 "KPLPPLMMMMMMLk",
                 "KPLLLPPPLMMPNK",
                 "KPLLLLPRPPPNNk"])
PIECES = [(16, 50, ["......kkkkk.....",
                    "...kkkMMMMLkk...",
                    ".kkQMMMMMMMMLkk.",
                    "kQMMMMLMMMMMMMLk",
                    "kPLMMMMMMMMLLNNk",
                    "kPPPLMMMMLLNNNOk",
                    "kRPPPPLLNNNNOOkk",
                    ".kkRPPPNNNOkkk..",
                    "...kkRPNkkk.....",
                    ".....kkk........"]),
          (0, 44, ["...kkkk..",
                   ".kkQMMMkk",
                   "kMMMMMMLk",
                   "kPPMMMLNk",
                   "kPPPPNNNk",
                   "kRPPPNNOk",
                   ".kkRPNkk.",
                   "...kkk..."]),
          (1, 57, ["..kkk.", ".kMMLk", "kLMLNk", "kPRNOk", ".kkkk."]), (8, 59, ["kkkk", "kMLk", "kkkk"])]


def broken(whole):
    g = {q: c for q, c in whole.items() if q[1] >= BREAK[1] + 4}
    x0, y0, rows = BREAK
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            g.pop((x0 + i, y0 + j), None)
            if c != ".":
                g[(x0 + i, y0 + j)] = c
    lit = {(10, 37), (11, 37), (12, 37), (10, 38), (12, 38), (13, 38)}
    for x, y, rows in PIECES:
        for j, r in enumerate(rows):
            for i, c in enumerate(r):
                if c != ".":
                    g[(x + i, y + j)] = c
                    if c == "Q":
                        lit.add((x + i, y + j))
    return g, lit


def pillars():
    """Boss 2's pillar (fable-saint/src/pillar.py, drawn to boss 1's cell and foot point) without its roots and the last of their violet and moss; the
    broken one is our own."""
    sp = importlib.util.spec_from_file_location("saint_pillar", SAINT / "src" / "pillar.py")
    m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m)
    m.ROOTS = []
    whole = m.intact
    m.intact = lambda: {p: {"u": "K", "v": "O", "w": "N", "g": "N", "h": "R"}.get(c, c) for p, c in whole().items()}
    three = m.states()[:3]
    m.states = lambda: [*three, broken(m.intact())]
    return m.sheets()


def effects():
    out = {}
    for name, (s, m) in fx.strips().items():
        save(s.im, f"vfx/{name}_f01.png")
        out[name] = (s, m)
        px = s.im.load()
        r = 0.0
        if "radius" in m:  # how far it reaches on the ground from its place, against the rule (upwards a flame or a stone stands over it)
            ax, ay = m["anchor"]
            for j in range(s.rows):
                for f in range(s.frames):
                    for y in range(0 if name == "sweep" else ay, s.h):
                        for x in range(s.w):
                            if px[f * s.w + x, j * s.h + y][3]:
                                r = max(r, ((x + 0.5 - ax) ** 2 + (y + 0.5 - ay) ** 2) ** 0.5)
        print(f"fx {name:7} {s.w}x{s.h} x{s.frames}{f' x{s.rows} rows' if s.rows > 1 else ''} anchor {m['anchor']}" + (f" reaches {r:.1f} of {m['radius']}" if r else ""))
    return out


def compare(ims):
    """At 1x and 3x on one floor: the saint and the leader (idle, the held cleave, the blow, the held cast), a pillar."""
    g = floor(336, 72)
    x = 4
    body = REPO / "game" / "art" / "fable"

    def put(im, feet_y):
        nonlocal x
        g.alpha_composite(im, (x, 66 - feet_y))
        x += im.width - 8
    put(Image.open(body / "saint" / "saint_f01_idle.png").convert("RGBA").crop((0, 0, 64, 64)), 58)
    put(ims["idle"].crop((0, 0, 56, 48)), 48)
    for a, i in (("attack", 4), ("attack", 5), ("cast", 2)):
        put(ims[a].crop((i * 64, 0, i * 64 + 64, 60)), 54)
    put(Image.open(OUT / "pillar_f01.png").crop((0, 0, 32, 64)), 62)
    t = Image.new("RGB", (g.width * 3, g.height * 4))
    t.paste(g.convert("RGB"), (0, 0))
    t.paste(g.resize((g.width * 3, g.height * 3), Image.NEAREST).convert("RGB"), (0, g.height))
    save(t, "compare_f01.png")


def gifs(sheets_im):
    """Each sheet's south, east and north rows playing at 3x, at the game's pace."""
    for a, (n, first, _, fps) in ANIMS.items():
        w, h = cell(a)
        frames = []
        for i in range(first, n + first):
            g = floor(w * 3, h)
            for j in range(3):
                g.alpha_composite(sheets_im[a].crop((i * w, j * h, (i + 1) * w, (j + 1) * h)), (j * w, 0))
            frames.append(g.resize((g.width * 3, g.height * 3), Image.NEAREST).convert("RGB"))
        (OUT / "preview").mkdir(exist_ok=True)
        frames[0].save(OUT / "preview" / f"{a}.gif", save_all=True, append_images=frames[1:], duration=1000 // fps, loop=0)


def floor(w, h):
    g = Image.new("RGBA", (w, h), (62, 54, 48, 255))
    for y in range(0, h, 16):
        for x in range(0, w, 16):
            for i in range(16):
                g.putpixel((min(x + i, w - 1), y), (52, 45, 40, 255))
                g.putpixel((x, min(y + i, h - 1)), (52, 45, 40, 255))
    return g


def contact(sheets_im):
    """Every sheet at 1x, then at 3x, on the dungeon's brown."""
    for scale, name in ((1, "contact_1x.png"), (3, "contact_3x.png")):
        wide = max(i.width for i in sheets_im.values()) * scale
        tall = sum(i.height * scale + 6 for i in sheets_im.values())
        g = floor(wide, tall)
        y = 0
        for im in sheets_im.values():
            g.alpha_composite(im.resize((im.width * scale, im.height * scale), Image.NEAREST), (0, y))
            y += im.height * scale + 6
        save(g.convert("RGB"), name)


def main():
    pieces, sheets = build_frames()
    files, ims = [], {}
    for a, (n, first, _, _) in ANIMS.items():
        w, h = cell(a)
        sheet, mask = Image.new("RGBA", (w * (n + first), h * 3)), Image.new("RGBA", (w * (n + first), h * 3))
        for j, face in enumerate(FACES):
            fr = sheets[face][a]
            assert len(fr) == n + first, (a, face, len(fr))
            for i, g in enumerate(fr):
                im, em = to_image(g, a, face, j, i)
                sheet.paste(im, (i * w, j * h))
                mask.paste(em, (i * w, j * h))
        ims[a] = sheet
        save(sheet, f"leader_f01_{a}.png")
        save(mask, f"leader_f01_{a}_emissive.png")
        files += [f"leader_f01_{a}.png", f"leader_f01_{a}_emissive.png"]
    stone, glint = pillars()
    save(stone, "pillar_f01.png")
    save(glint, "pillar_f01_glint.png")
    files += ["pillar_f01.png", "pillar_f01_glint.png"] + [f"vfx/{n}_f01.png" for n in effects()]
    contact({**ims, "pillar": stone, "glint": glint})
    compare(ims)
    gifs(ims)
    measure(pieces)
    if "--copy" in sys.argv:
        for f in files:
            (GAME / f).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(OUT / f, GAME / f)
        print("copied", len(files), "files to", GAME.relative_to(REPO))


if __name__ == "__main__":
    main()
