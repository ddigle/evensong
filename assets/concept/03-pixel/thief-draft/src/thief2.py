# 시프 시안 2차 (사람: 1A 2A RA 칼B + 검을 거꾸로 쥐고, 칼은 더 얇게, 등의 두 칼은 더 X자로). 생성 0회, thief.py와 같은 조각 인형.
# 실행: uv run -q --python 3.14.6 assets/concept/03-pixel/thief-draft/src/thief2.py [--copy]
#   멘 모습 셋 (a 낮은 X / b 높은 X, 칼자루 위 / c 높은 X, 칼자루 아래), 칼 셋 (a 곧은 / b 휜 / c 가장 가는), 휘두르기 둘 (a 감아 베기 / b 내리찍기)
#   ../sig_thief_blades_d02<멘 모습>_<칼>.png  ../body_d02_twin_<휘두르기>_<칼>.png  ../thief_d02_*.gif  ../contact_d02.png
#   --copy  묶음 셋(SETS)을 game/art/fable/draft/로 (--test-look=thief-<a|b|c>가 읽는다)
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Second drafts for the thief: thin blades held in reverse, crossed on the back."""
import math, shutil, sys
from PIL import Image
import thief as T
from thief import f, flip, rig, ring, turned, smear, OUT, GAME, FABLE, GRASS, cell_of


# ---- the blades: the steel is one pixel across (-0.5 < v <= 0.5 takes exactly one of the pixels on both sides of a line between them; d01: two to
# three). u from the grip to the point, v to its edge side
def hilt(u, v, guard):
    if -2.6 <= u < 1 and abs(v) <= 0.7:
        return "9" if u < -1.7 else "7"
    if 1 <= u < 2 and abs(v) <= guard:
        return "8"


def straight(u, v):
    return "1" if 2 <= u <= 11.4 and -0.5 < v <= 0.5 else hilt(u, v, 1.5)


def curved(u, v):
    w = v - 0.034 * (u - 2) ** 2  # it bends towards the edge side; its belly is two pixels
    if 2 <= u <= 11.4 and (-0.5 < w <= 0.5 or 4.5 < u < 8 and -1.2 < w <= 0.5):
        return "1" if w > -0.5 else "2"
    return hilt(u, v, 0.7)


def needle(u, v):
    return "1" if 1.6 <= u <= 12.2 and -0.5 < v <= 0.5 else "7" if -2.2 <= u < 1.6 and -0.5 < v <= 0.5 else None


def edged(blade, la):
    """With its outline; the needle's only below and to the right (the light comes from the upper left), so the whole of it is two pixels."""
    out = ring(la)
    if blade is needle:
        out = {(x, y) for x, y in out if (x, y - 1) in la or (x - 1, y) in la}
    return {p: "A" for p in out} | la


BLADES = {"a": straight, "b": curved, "c": needle}


# ---- the swing: reverse grip, so the blade leaves the little finger's side and lies back along the forearm, the fist leads the cut
GROUND = 34  # the lowest row the 3D view shows whole; below it a picture sinks into the ground (seen on the desktop), so a blade is foreshortened


def two(blade, r, ra, l, la, rz="front", lz="front", trail=None, rf=1, lf=-1, rs=1, ls=1, **k):
    """A pose with both blades, each a layer of its own with the hand over the grip; rf, lf: which way its edge faces, rs, ls: foreshortened."""
    p = dict(k, r=r, l=l, under=[smear(*t) for t in (trail or [])], over=[])
    for side, at, angle, z, fl, fs in (("r", r, ra, rz, rf, rs), ("l", l, la, lz, lf, ls)):
        x, y = at[-1] if isinstance(at, list) else at
        lay = edged(blade, turned(blade, (x, y), angle, flip=fl, fs=fs))
        while max(row for _, row in lay) > GROUND:
            fs -= 0.02
            lay = edged(blade, turned(blade, (x, y), angle, flip=fl, fs=fs))
        lay |= {(x - 1, y - 1): "M", (x, y - 1): "I", (x - 1, y): "I", (x, y): "O"}
        p["under" if z == "back" else "over"].append(lay)
        if z == "back":
            p[side + "z"] = "back"
    return p


def flop(p):
    q = flip(p)
    q["rf"], q["lf"], q["rs"], q["ls"] = -p.get("lf", -1), -p.get("rf", 1), p.get("ls", 1), p.get("rs", 1)
    return q


# a: hooked cuts, the fist sweeping across and the blade following it
_AS = [
    f(t=(-1, 0), r=(6, 21), ra=205, l=(23, 27), la=75, legs="wide"),
    f(t=(1, 1), r=(21, 28), ra=258, l=(26, 23), la=140, legs="wide", trail=[(16, 23.5, 15.5, 11, 290, 118, 4.2)]),
    f(t=(1, 1), r=(22, 27), ra=250, l=(26, 22), la=145, legs="wide", trail=[(17, 24, 14.5, 10.5, 215, 112, 1.8)]),
    f(t=(1, 0), r=(12, 27), ra=262, l=(26, 21), la=152, legs="wide"),
]
_AN = [
    f(t=(1, 0), r=(26, 21), ra=155, l=(9, 27), la=285, legs="wide"),
    f(t=(-1, -1), r=[(13, 21), (9, 16)], ra=222, rz="back", l=(6, 25), la=205, legs="wide", trail=[(15, 20, 15.5, 14, 95, -54, 4.2)]),
    f(t=(-1, -1), r=[(13, 21), (9, 17)], ra=232, rz="back", l=(6, 24), la=205, legs="wide", trail=[(15, 21, 15, 14, 20, -64, 1.8)]),
    f(t=(-1, 0), r=(23, 27), ra=75, l=(6, 21), la=205, legs="wide"),
]
_AE = [
    f(t=(-1, 0), r=(8, 21), ra=205, rz="back", l=(23, 26), la=240, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(25, 24), ra=222, l=(23, 21), la=130, lz="back", legs="step_a", trail=[(18, 25, 15.5, 14.5, -60, 104, 4.2)]),
    f(t=(1, 1), h=(2, 1), r=(25, 26), ra=236, l=(23, 21), la=140, lz="back", legs="step_a", trail=[(18, 26, 15.5, 14, 20, 118, 1.8)]),
    f(t=(0, 0), r=(20, 27), ra=250, l=(23, 20), la=150, lz="back", legs="wide"),
    f(t=(-1, 0), r=(12, 27), ra=262, l=(22, 19), la=150, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(10, 25), ra=238, l=(27, 23), la=205, lz="back", legs="step_b", trail=[(19, 24, 16, 13, -50, 84, 4.2)]),
    f(t=(1, 1), h=(2, 1), r=(9, 24), ra=225, l=(27, 25), la=222, lz="back", legs="step_b", trail=[(19, 25, 16, 12.5, 20, 98, 1.8)]),
    f(t=(0, 0), r=(8, 22), ra=210, rz="back", l=(24, 26), la=235, lz="back", legs="wide"),
]
# b: stabs from above, the point coming down first
_BS = [
    f(t=(-1, -1), r=(7, 15), ra=200, l=(23, 27), la=75, legs="wide"),
    f(t=(1, 1), r=(16, 24), ra=146, l=(26, 23), la=140, legs="wide", trail=[(20, 17, 16, 17, 290, 172, 4.2)]),
    f(t=(1, 1), r=(17, 25), ra=134, l=(26, 22), la=145, legs="wide", trail=[(20, 18, 15, 16, 235, 172, 1.8)]),
    f(t=(1, 0), r=(12, 27), ra=262, l=(26, 17), la=158, legs="wide"),
]
_BN = [
    f(t=(1, -1), r=(25, 15), ra=160, l=(9, 27), la=285, legs="wide"),
    f(t=(-1, -1), r=[(19, 22), (22, 14)], ra=-25, rz="back", rs=0.75, l=(6, 25), la=205, legs="wide", trail=[(17, 20, 14, 15, 100, -10, 4.2)]),
    f(t=(-1, -1), r=[(19, 22), (22, 15)], ra=-35, rz="back", rs=0.65, l=(6, 24), la=205, legs="wide", trail=[(17, 20, 13, 14, 40, -20, 1.8)]),
    f(t=(-1, 0), r=(23, 27), ra=75, l=(7, 17), la=202, legs="wide"),
]
_BE = [
    f(t=(-1, -1), r=(9, 16), ra=212, rz="back", l=(23, 26), la=240, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(25, 23), ra=142, l=(22, 21), la=215, lz="back", legs="step_a", trail=[(16, 25, 16, 16, -40, 84, 4.2)]),
    f(t=(1, 1), h=(2, 1), r=(25, 25), ra=134, l=(22, 21), la=215, lz="back", legs="step_a", trail=[(16, 26, 16, 15, 20, 88, 1.8)]),
    f(t=(0, 0), r=(20, 27), ra=250, l=(23, 17), la=150, lz="back", legs="wide"),
    f(t=(-1, -1), r=(12, 27), ra=262, l=(20, 15), la=130, lz="back", legs="wide"),
    f(t=(1, 0), h=(2, 0), r=(10, 25), ra=238, l=(26, 22), la=140, lz="back", legs="step_b", trail=[(17, 24, 16, 16, -30, 82, 4.2)]),
    f(t=(1, 1), h=(2, 1), r=(9, 24), ra=225, l=(26, 24), la=132, lz="back", legs="step_b", trail=[(17, 25, 16, 15, 20, 86, 1.8)]),
    f(t=(0, 0), r=(8, 19), ra=210, rz="back", l=(24, 26), la=235, lz="back", legs="wide"),
]
SWINGS = {"a": {"south": _AS + [flop(p) for p in _AS], "east": _AE, "north": _AN + [flop(p) for p in _AN]},
          "b": {"south": _BS + [flop(p) for p in _BS], "east": _BE, "north": _BN + [flop(p) for p in _BN]}}


# ---- worn on the back, both blades through one point: (middle, angle from the hilt to the point, how much longer than in the hand)
WORN = {
    "a": {"front": ((16, 24.5), 125, 1.8), "east": ((11, 24.5), 140, 1.1)},    # low, the head free of it: hilts over the elbows, points at the feet
    "b": {"front": ((16, 22), 135, 2.0), "east": ((11.5, 21.5), 158, 1.5)},    # hilts over the shoulders
    "c": {"front": ((16, 22), 45, 2.0), "east": ((11.5, 21.5), 22, 1.5)},    # hilts at the hips, points up
}


def crossed(kind, blade, face):
    """The two blades as one layer {(x, y): letter}: only the steel is longer than in the hand (the hilt keeps its size), the straight line from
    pommel to point goes through the middle at the angle, and it is the longest that stays in the 32 cell."""
    mid, angle, fs = WORN[kind]["east" if face == "east" else "front"]
    while True:
        def shape(u, v):
            return BLADES[blade](u if u < 2 else 2 + (u - 2) / fs, v)
        u0, u1, v1 = -2.6, 2 + 9.4 * fs, 3.0 if blade == "b" else 0  # pommel, point (thief2.curved bends 3 px)
        lean = math.degrees(math.atan2(v1, u1 - u0))
        out = {}
        for turn, fl in ((-angle, -1), (angle, 1)):
            a = math.radians(turn - fl * lean)
            du, dv = (u0 + u1) / 2, fl * v1 / 2
            grip = (mid[0] - math.sin(a) * du - math.cos(a) * dv, mid[1] + math.cos(a) * du - math.sin(a) * dv)
            la = turned(shape, grip, turn - fl * lean, flip=fl)
            out |= edged(BLADES[blade], la)
        if all(0 <= x < 32 and 0 <= y < 32 for x, y in out):
            return out
        fs -= 0.02


def worn(kind, blade):
    s = Image.new("RGBA", (96, 32))
    for i, face in enumerate(("south", "east", "north")):
        for (x, y), q in crossed(kind, blade, face).items():
            s.putpixel((i * 32 + x, y), rig.RGB[q] + (255,))
    return s


def sig(kind, blade):
    return "sig_thief_blades_d02%s_%s.png" % (kind, blade)


def twin(swing, blade):
    return "body_d02_twin_%s_%s.png" % (swing, blade)


SETS = {"a": ("a", "a", "a"), "b": ("b", "b", "b"), "c": ("c", "c", "a")}  # the bundles shown in the game: worn, blade, swing


def dressed(anim, row, i, kind, blade):
    body = Image.open(FABLE / f"body_f01_{anim}.png").convert("RGBA")
    s = Image.open(OUT / sig(kind, blade))
    out = Image.new("RGBA", (64, 64))
    layers = [(s.crop((row * 32, 0, row * 32 + 32, 32)), T.BOB[anim][i]), (cell_of(body, 32, row, i), 0)]
    for la, dy in reversed(layers) if row == 2 else layers:
        out.alpha_composite(la, (16, 16 + dy))
    return out


def contact():
    body = {k: Image.open(OUT / twin(*k)) for k in (("a", "a"), ("a", "b"), ("b", "c"), ("b", "a"))}
    rows = [[dressed("walk", r, 0, k, b) for b in "abc" for r in range(3)] for k in "abc"]
    rows += [[cell_of(im, 64, r, i + 1) for i in range(8)] for im in body.values() for r in range(3)]
    s = Image.new("RGBA", (9 * 60, len(rows) * 48), GRASS)
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            s.alpha_composite(c.crop((2, 8, 62, 56)), (x * 60, y * 48))
    s.resize((s.width * 3, s.height * 3), Image.NEAREST).save(OUT / "contact_d02.png")


def thickness():
    """Steel pixels per pixel of length, over all angles (what "thinner" comes to)."""
    for n, shape in ({"0": T.blade} | BLADES).items():
        steel, whole = 0, 0
        for a in range(0, 360, 5):
            la = turned(shape, (20, 20), a)
            steel += sum(q in "12" for q in la.values())
            whole += len(edged(shape, {p: q for p, q in la.items() if q in "12"}))
        long = {"0": 7.5, "a": 9.4, "b": 9.9, "c": 10.6}[n]
        print(f"blade {n}: steel {steel / 72 / long:.2f} px, with its outline {whole / 72 / long:.2f} px")


def blade_pictures():
    """Each blade lying flat with its outline, blade_d02_<x>.png; x = "0": the first round's."""
    for n, shape in ({"0": T.blade} | BLADES).items():
        la = turned(shape, (4, 5), 90)
        im = Image.new("RGBA", (18, 10))
        for (x, y), q in edged(shape, la).items():
            im.putpixel((x, y), rig.RGB[q] + (255,))
        im.resize((180, 100), Image.NEAREST).save(OUT / f"blade_d02_{n}.png")


def main():
    blade_pictures()
    thickness()
    for b, shape in BLADES.items():
        for k in WORN:
            worn(k, b).save(OUT / sig(k, b))
        for w, faces in SWINGS.items():
            rig.sheet("twin", {face: [two(shape, **p) for p in ps] for face, ps in faces.items()}).save(OUT / twin(w, b))
    contact()
    for k in WORN:
        for b in BLADES:
            T.gif("thief_d02_worn_%s_%s.gif" % (k, b), [T.strip([dressed("walk", r, i, k, b) for r in range(3)], 4) for i in range(6)], 120)
    for w in SWINGS:
        for b in BLADES:
            im = Image.open(OUT / twin(w, b))
            T.gif("thief_d02_twin_%s_%s.gif" % (w, b), [T.strip([cell_of(im, 64, r, i + 1) for r in range(3)], 4) for i in range(8)], 100)
    if "--copy" in sys.argv:
        for n, (k, b, w) in SETS.items():
            shutil.copyfile(OUT / sig(k, b), GAME / f"sig_thief_blades_d02_{n}.png")
            shutil.copyfile(OUT / twin(w, b), GAME / f"body_d02_twin_{n}.png")
            print("copied set", n)


if __name__ == "__main__":
    main()
