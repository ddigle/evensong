# 시프 시안 3차 (사람: "검을 좀 짧게, 단검으로. 검이 기니까 모션도 전반적으로 다 어색함"). 생성 0회, thief.py와 같은 조각 인형.
# 실행: uv run -q --python 3.14.6 assets/concept/03-pixel/thief-draft/src/thief3.py [--copy]
#   멘 모습 둘 (a 칼자루가 어깨 옆으로 보임 / b 손에 든 길이 그대로), 단검 셋 (a 곧은 / b 휜 / c 조금 긴), 휘두르기 셋 (a 엇갈려 베기 / b 찍기 / c 가위 베기)
#   ../sig_thief_blades_d03<멘 모습>_<칼>.png  ../body_d03_twin_<휘두르기>_<칼>.png  ../thief_d03_*.gif  ../contact_d03.png
#   --copy  묶음 셋(SETS)을 game/art/fable/draft/로 (--test-look=thief-<a|b|c>가 읽는다)
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Third drafts for the thief: daggers. Every length comes from STEEL; the trails are worked out from where the point is."""
import math, shutil, sys
from PIL import Image
import thief as T
import thief2 as B
from thief import f, rig, ring, turned, smear, OUT, GAME, FABLE, GRASS, cell_of

STEEL = {"a": 5, "b": 5.5, "c": 7}  # px of steel in the hand (second drafts: 9.4); the hilt is 3.7 more
FOOT, BACK = 2, -1.7  # where the steel begins and the pommel ends, along u


def hilt(u, v, guard):
    if BACK <= u < 1 and abs(v) <= 0.7:
        return "9" if u < -0.8 else "7"
    if 1 <= u < FOOT and abs(v) <= guard:
        return "8"


def straight(steel):
    def shape(u, v):
        return "1" if FOOT <= u <= FOOT + steel and -0.5 < v <= 0.5 else hilt(u, v, 1.5)
    return shape


def bend(steel):
    return 0.42 * steel  # how far the claw's point stands off its line


def claw(steel):
    def shape(u, v):
        s = (u - FOOT) / steel
        w = v - bend(steel) * s * s
        if 0 <= s <= 1 and (-0.6 < w <= 0.6 or 0.2 < s < 0.7 and -1.2 < w <= 0.6):
            return "1" if w > -0.6 else "2"
        return hilt(u, v, 0.7)
    return shape


KIND = {"a": straight, "b": claw, "c": straight}


def tip(b, at, angle, fl=1, steel=None):
    """Where the point is, at the grip `at` and the angle."""
    steel = steel or STEEL[b]
    a, u, v = math.radians(angle), FOOT + steel, fl * bend(steel) if b == "b" else 0
    return at[0] + math.sin(a) * u + math.cos(a) * v, at[1] - math.cos(a) * u + math.sin(a) * v


# ---- worn: (where they cross, angle from hilt to point, steel, how far along pommel-to-point they cross)
def crossed(b, mid, angle, steel, share):
    out = {}
    for turn, fl in ((-angle, -1), (angle, 1)):
        dv = fl * bend(steel) if b == "b" else 0
        lean = math.degrees(math.atan2(dv, FOOT + steel - BACK))
        a = math.radians(turn - lean)
        u = BACK + (FOOT + steel - BACK) * share
        grip = (mid[0] - math.sin(a) * u - math.cos(a) * dv * share, mid[1] + math.cos(a) * u - math.sin(a) * dv * share)
        la = turned(KIND[b](steel), grip, turn - lean, flip=fl)
        out |= {p: "A" for p in ring(la)} | la
    assert all(0 <= x < 32 and 0 <= y < 32 for x, y in out), (mid, angle, steel)
    return out


WORN = {  # face: (where they cross, angle, steel more than in the hand, how far along they cross)
    "a": {"front": ((16, 25), 122, 2, 0.62), "east": ((11, 25), 150, 1, 0.55)},  # the hilts stand out beside both shoulders
    "b": {"front": ((16, 25), 135, 0, 0.5), "east": ((11.5, 25), 152, 0, 0.5)},  # the hand's length, a square X: facing south the body hides it
}


def worn(kind, b):
    s = Image.new("RGBA", (96, 32))
    for i, face in enumerate(("south", "east", "north")):
        mid, angle, more, share = WORN[kind]["east" if face == "east" else "front"]
        for (x, y), q in crossed(b, mid, angle, STEEL[b] + more, share).items():
            s.putpixel((i * 32 + x, y), rig.RGB[q] + (255,))
    return s


# ---- the swing. Reverse grip: the blade leaves the little finger's side. With the palm down that is outwards behind a drawn-back fist, forwards in front
# of the chest, so it stands out from the body all the way round and the point draws the arc. The other hand waits at the chest, not out at the side.
# A blow is one frame, its end is held for two more (the playtest of 12-24: one clean swing, no wobble).
GROUND = B.GROUND


def two(b, r, ra, l, la, rz="front", lz="front", trail=(), rf=1, lf=-1, **k):
    """trail: (whose point, middle, height / width, degrees back from the point, width): the ellipse goes through the point, so it always meets the blade."""
    p = dict(k, r=r, l=l, under=[], over=[])
    ends, layers = {}, []
    for side, at, angle, z, fl in (("r", r, ra, rz, rf), ("l", l, la, lz, lf)):
        x, y = at[-1] if isinstance(at, list) else at
        steel = STEEL[b]
        while True:
            lay = turned(KIND[b](steel), (x, y), angle, flip=fl)
            lay = {p: "A" for p in ring(lay)} | lay
            if max(row for _, row in lay) <= GROUND:
                break
            steel -= 0.1
        ends[side] = tip(b, (x, y), angle, fl, steel)
        lay |= {(x - 1, y - 1): "M", (x, y - 1): "I", (x - 1, y): "I", (x, y): "O"}
        layers.append((z, lay))
        if z == "back":
            p[side + "z"] = "back"
    for who, (cx, cy), tall, sweep, w in trail:
        dx, dy = ends[who][0] - cx, ends[who][1] - cy
        rx = math.hypot(dx, dy / tall) + 0.5
        a1 = math.degrees(math.atan2(dx, -dy / tall))
        p["under"].append(smear(cx, cy, rx, rx * tall, a1 - sweep, a1, w))
    for z, lay in layers:
        p["under" if z == "back" else "over"].append(lay)
    return p


def flop(p):
    q = dict(p, r=T._m(p["l"]), ra=-p["la"], l=T._m(p["r"]), la=-p["ra"], rz=p.get("lz", "front"), lz=p.get("rz", "front"))
    if "t" in p:
        q["t"] = (-p["t"][0], p["t"][1])
    if "trail" in p:
        q["trail"] = [("l" if t[0] == "r" else "r", (32 - t[1][0], t[1][1]), t[2], -t[3], t[4]) for t in p["trail"]]
    return q


def both(ps):
    return ps + [flop(p) for p in ps]


# The blade never runs on along the forearm (that is a blade held the usual way): it stands across it, see spans().
# a: one hand after the other, across the front
_AS = [
    f(t=(-1, 0), r=(7, 21), ra=205, l=(21, 26), la=170, legs="wide"),
    f(t=(1, 1), r=(21, 27), ra=195, l=(24, 23), la=165, legs="wide", trail=[("r", (15.5, 24), 0.85, -130, 3.4)]),
    f(t=(1, 1), r=(21, 27), ra=195, l=(24, 22), la=162, legs="wide", trail=[("r", (15.5, 24), 0.85, -62, 1.4)]),
    f(t=(1, 0), r=(18, 27), ra=192, l=(25, 21), la=158, legs="wide"),
]
_AN = [
    f(t=(1, 0), r=(25, 22), ra=165, l=(10, 26), la=190, legs="wide"),
    f(t=(-1, -1), r=[(13, 20), (7, 17)], ra=18, rz="back", l=(9, 25), la=195, legs="wide", trail=[("r", (15.5, 21), 0.95, -125, 3.4)]),
    f(t=(-1, -1), r=[(13, 20), (7, 17)], ra=18, rz="back", l=(8, 24), la=195, legs="wide", trail=[("r", (15.5, 21), 0.95, -60, 1.4)]),
    f(t=(-1, 0), r=[(13, 22), (8, 19)], ra=15, rz="back", l=(7, 23), la=195, legs="wide"),
]
_AE = [
    f(t=(-1, 0), r=(9, 20), ra=205, rz="back", l=(22, 25), la=175, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(25, 25), ra=172, l=(23, 21), la=165, lz="back", legs="step_a", trail=[("r", (16.5, 24), 1, 140, 3.4)]),
    f(t=(1, 0), h=(2, 0), r=(25, 25), ra=172, l=(23, 20), la=160, lz="back", legs="step_a", trail=[("r", (16.5, 24), 1, 65, 1.4)]),
    f(t=(1, 0), h=(1, 0), r=(22, 26), ra=180, l=(24, 19), la=150, lz="back", legs="step_a"),
    f(t=(0, 0), r=(17, 27), ra=195, l=(23, 17), la=130, lz="back", legs="wide"),
    f(t=(2, 0), h=(3, 0), r=(12, 25), ra=185, l=(26, 25), la=165, lz="back", legs="step_b", trail=[("l", (18, 24), 1, 125, 3.4)]),
    f(t=(2, 0), h=(3, 0), r=(11, 24), ra=190, l=(26, 25), la=165, lz="back", legs="step_b", trail=[("l", (18, 24), 1, 58, 1.4)]),
    f(t=(0, 0), h=(1, 0), r=(10, 22), ra=200, l=(24, 25), la=170, lz="back", legs="step_b"),
]
# b: stabs from over the head, point first
_BS = [
    f(t=(-1, -1), r=(8, 15), ra=200, l=(21, 26), la=170, legs="wide"),
    f(t=(0, 1), h=(0, 2), r=(18, 26), ra=200, l=(24, 23), la=170, legs="wide", trail=[("r", (16, 22.5), 1.15, -115, 3)]),
    f(t=(0, 1), h=(0, 2), r=(18, 26), ra=200, l=(24, 21), la=165, legs="wide", trail=[("r", (16, 22.5), 1.15, -60, 1.4)]),
    f(t=(0, 0), r=(16, 26), ra=200, l=(24, 18), la=162, legs="wide"),
]
_BN = [
    f(t=(1, 0), r=(25, 17), ra=165, l=(10, 26), la=190, legs="wide"),
    f(t=(0, -1), h=(0, -2), r=[(20, 21), (24, 13)], ra=-52, rz="back", l=(9, 24), la=195, legs="wide", trail=[("r", (15, 20), 1.05, -100, 4.2)]),
    f(t=(0, -1), h=(0, -2), r=[(20, 21), (24, 13)], ra=-52, rz="back", l=(8, 22), la=195, legs="wide", trail=[("r", (15, 20), 1.05, -44, 1.4)]),
    f(t=(0, 0), r=[(20, 22), (24, 16)], ra=-40, rz="back", l=(7, 19), la=195, legs="wide"),
]
_BE = [
    f(t=(-1, 0), r=(8, 17), ra=205, rz="back", l=(22, 25), la=175, lz="back", legs="wide"),
    f(t=(1, 1), h=(3, 1), r=(25, 24), ra=158, l=(22, 21), la=150, lz="back", legs="step_a", trail=[("r", (16, 24), 1.1, 125, 3)]),
    f(t=(1, 1), h=(3, 1), r=(25, 24), ra=158, l=(22, 20), la=145, lz="back", legs="step_a", trail=[("r", (16, 24), 1.1, 62, 1.4)]),
    f(t=(0, 0), h=(1, 0), r=(22, 26), ra=170, l=(23, 17), la=135, lz="back", legs="step_a"),
    f(t=(-1, 0), r=(17, 27), ra=190, l=(22, 16), la=125, lz="back", legs="wide"),
    f(t=(2, 1), h=(4, 1), r=(12, 25), ra=185, l=(27, 24), la=158, lz="back", legs="step_b", trail=[("l", (17, 24), 1.1, 115, 3)]),
    f(t=(2, 1), h=(4, 1), r=(11, 24), ra=190, l=(27, 24), la=158, lz="back", legs="step_b", trail=[("l", (17, 24), 1.1, 56, 1.4)]),
    f(t=(0, 0), h=(1, 0), r=(9, 20), ra=200, l=(24, 25), la=170, lz="back", legs="step_b"),
]
# c: both hands at once: closed across the chest, then thrown open
_CS = [
    f(r=(8, 22), ra=195, l=(24, 22), la=165, legs="wide"),
    f(t=(0, 1), r=(19, 27), ra=208, l=(13, 27), la=152, legs="wide", trail=[("r", (16, 24), 0.8, -125, 3), ("l", (16, 24), 0.8, 125, 3)]),
    f(t=(0, 1), r=(19, 27), ra=208, l=(13, 27), la=152, legs="wide"),
    f(t=(0, 1), r=(19, 27), ra=208, l=(13, 27), la=152, legs="wide"),
    f(t=(0, 1), r=(20, 26), ra=205, l=(12, 26), la=155, legs="wide"),
    f(r=(7, 24), ra=190, l=(25, 24), la=170, legs="wide", trail=[("r", (16, 24), 0.8, 78, 3), ("l", (16, 24), 0.8, -78, 3)]),
    f(r=(7, 24), ra=190, l=(25, 24), la=170, legs="wide"),
    f(r=(7, 23), ra=192, l=(25, 23), la=168, legs="wide"),
]
_CN = [
    f(r=(24, 24), ra=172, l=(8, 24), la=188, legs="wide"),
    f(t=(0, -1), r=[(13, 20), (9, 15)], ra=42, rz="back", l=[(19, 20), (23, 15)], la=-42, lz="back", legs="wide",
      trail=[("r", (16, 21), 1, -95, 3), ("l", (16, 21), 1, 95, 3)]),
    f(t=(0, -1), r=[(13, 20), (9, 15)], ra=42, rz="back", l=[(19, 20), (23, 15)], la=-42, lz="back", legs="wide"),
    f(t=(0, -1), r=[(13, 20), (9, 15)], ra=42, rz="back", l=[(19, 20), (23, 15)], la=-42, lz="back", legs="wide"),
    f(r=[(13, 22), (8, 18)], ra=30, rz="back", l=[(19, 22), (24, 18)], la=-30, lz="back", legs="wide"),
    f(r=(25, 23), ra=10, l=(7, 23), la=-10, legs="wide", trail=[("r", (16, 22), 0.95, 58, 3), ("l", (16, 22), 0.95, -58, 3)]),
    f(r=(25, 23), ra=10, l=(7, 23), la=-10, legs="wide"),
    f(r=(25, 24), ra=150, l=(7, 24), la=-150, legs="wide"),
]
_CE = [
    f(t=(-1, 0), r=(10, 23), ra=195, rz="back", l=(23, 17), la=140, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(25, 26), ra=168, l=(24, 20), la=140, lz="back", legs="step_a", trail=[("r", (17, 24), 0.95, -95, 3), ("l", (16, 24), 0.95, 95, 3)]),
    f(t=(1, 0), h=(2, 0), r=(25, 26), ra=168, l=(24, 20), la=140, lz="back", legs="step_a"),
    f(t=(1, 0), h=(2, 0), r=(25, 26), ra=168, l=(24, 20), la=140, lz="back", legs="step_a"),
    f(t=(1, 0), h=(1, 0), r=(23, 26), ra=172, l=(24, 19), la=145, lz="back", legs="step_a"),
    f(t=(0, 0), r=(9, 24), ra=185, l=(25, 19), la=140, lz="back", legs="wide", trail=[("r", (17, 24), 0.85, 85, 3)]),
    f(t=(0, 0), r=(9, 24), ra=185, l=(25, 19), la=140, lz="back", legs="wide"),
    f(t=(0, 0), r=(9, 24), ra=190, l=(25, 19), la=140, lz="back", legs="wide"),
]
SWINGS = {"a": {"south": both(_AS), "east": _AE, "north": both(_AN)}, "b": {"south": both(_BS), "east": _BE, "north": both(_BN)},
          "c": {"south": _CS, "east": _CE, "north": _CN}}


def sig(kind, b):
    return f"sig_thief_blades_d03{kind}_{b}.png"


def twin(swing, b):
    return f"body_d03_twin_{swing}_{b}.png"


SETS = {"a": ("a", "a", "a"), "b": ("b", "b", "b"), "c": ("a", "c", "c")}  # shown in the game: worn, blade, swing


def dressed(anim, row, i, kind, b):
    body = Image.open(FABLE / f"body_f01_{anim}.png").convert("RGBA")
    s = Image.open(OUT / sig(kind, b))
    out = Image.new("RGBA", (64, 64))
    layers = [(s.crop((row * 32, 0, row * 32 + 32, 32)), T.BOB[anim][i]), (cell_of(body, 32, row, i), 0)]
    for la, dy in reversed(layers) if row == 2 else layers:
        out.alpha_composite(la, (16, 16 + dy))
    return out


def contact():
    rows = [[dressed("walk", r, 0, k, b) for b in "abc" for r in range(3)] for k in WORN]
    rows += [[cell_of(Image.open(OUT / twin(w, b)), 64, r, i + 1) for i in range(8)] for w, b in (("a", "a"), ("b", "a"), ("c", "a"), ("a", "b"), ("a", "c")) for r in range(3)]
    s = Image.new("RGBA", (9 * 52, len(rows) * 42), GRASS)
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            s.alpha_composite(c.crop((6, 11, 58, 53)), (x * 52, y * 42))
    s.resize((s.width * 3, s.height * 3), Image.NEAREST).save(OUT / "contact_d03.png")


def spans():
    """Pommel to point, and how wide the figure is with its arms and blades (the trail left out), frame by frame."""
    print("pommel to point: second drafts 14.0 px,", ", ".join(f"{b} {FOOT + s - BACK:.1f}" for b, s in STEEL.items()))

    def wide(pose):
        q = dict(pose, under=[la for la in pose["under"] if "A" in la.values()])
        xs = [x for x, _ in rig.compose(face, q)[0]]
        return max(xs) - min(xs) + 1
    for face in rig.FACES:
        print(f"{face:5} width, second a:", *(wide(B.two(B.BLADES["a"], **p)) for p in B.SWINGS["a"][face]),
              *(f"| {w}: " + " ".join(str(wide(two("a", **p))) for p in SWINGS[w][face]) for w in SWINGS))

        for w in SWINGS:
            print(f"      {w}: blade off the forearm's line (0 = the usual grip):", *(f"{bent(face, p, 'r'):.0f}/{bent(face, p, 'l'):.0f}" for p in SWINGS[w][face]))


def bent(face, p, side):
    """Degrees between the forearm (shoulder or elbow to the hand) and the blade."""
    at, (sx, sy), t = p[side], rig.SHOULDER[face][side], p.get("t", (0, 0))
    (x0, y0), (x1, y1) = at if isinstance(at, list) else ((sx + t[0], sy + t[1]), at)
    return abs((math.degrees(math.atan2(x1 - x0, y0 - y1)) - p[side + "a"] + 180) % 360 - 180)


def main():
    spans()
    for b in KIND:
        la = turned(KIND[b](STEEL[b]), (4, 5), 90)
        im = Image.new("RGBA", (18, 10))
        for (x, y), q in ({p: "A" for p in ring(la)} | la).items():
            im.putpixel((x, y), rig.RGB[q] + (255,))
        im.resize((180, 100), Image.NEAREST).save(OUT / f"blade_d03_{b}.png")
        for k in WORN:
            worn(k, b).save(OUT / sig(k, b))
        for w, faces in SWINGS.items():
            rig.sheet("twin", {face: [two(b, **p) for p in ps] for face, ps in faces.items()}).save(OUT / twin(w, b))
    contact()
    for b in KIND:
        for k in WORN:
            T.gif(f"thief_d03_worn_{k}_{b}.gif", [T.strip([dressed("walk", r, i, k, b) for r in range(3)], 4) for i in range(6)], 120)
        for w in SWINGS:
            im = Image.open(OUT / twin(w, b))
            T.gif(f"thief_d03_twin_{w}_{b}.gif", [T.strip([cell_of(im, 64, r, i + 1) for r in range(3)], 4) for i in range(8)], 100)
    if "--copy" in sys.argv:
        for n, (k, b, w) in SETS.items():
            shutil.copyfile(OUT / sig(k, b), GAME / f"sig_thief_blades_d03_{n}.png")
            shutil.copyfile(OUT / twin(w, b), GAME / f"body_d03_twin_{n}.png")
            print("copied set", n)


if __name__ == "__main__":
    main()
