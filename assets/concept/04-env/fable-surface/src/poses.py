"""몸 13동작 x 3방향의 자세표. rig.py가 그린다.

자세 하나 = t 몸통 옮김, h 머리 옮김(없으면 t), legs 다리 격자, r·l 오른손·왼손 자리(없으면 늘어뜨린 팔, 숫자면 그만큼 낮게 늘어뜨린 팔, "back"·"fore"면 옆으로 걸으며 뒤나 앞으로 흔든 팔,
목록이면 어깨에서 시작하지 않는 길, "hide"면 안 보임), tool (이름, 쥔 자리, 각도…), z 도구의 앞뒤(back 몸 뒤 / mid 몸통 앞·머리 뒤 / front 맨 앞),
rz·lz 팔의 앞뒤, under·over 맨 뒤·맨 앞의 점들(휘두른 자국, 물).
각도는 위가 0, 시계 방향. 남쪽을 볼 때 오른손은 그림의 왼쪽이고, 북쪽을 볼 때는 오른쪽이다(방패는 왼팔).
때리는 칸(0부터): 검 2, 곡괭이·괭이·낫·도끼·마법·던지기 3, 물주기 5, 활 6 (game/core/config.gd). 그 앞 칸은 들어 올려 멈춘 모습, 뒤는 남은 힘.
"""
from rig import lying, smear, water, water_away

ANIMS = {}


def f(**k):
    return k


# ---- walk and idle: the upper body never changes, it only rises 1 px as he steps off (12-24: it used to dip 1 px when a foot landed and the
# tunic hid the lifted foot); the arms swing against the legs
_WALK = [f(), f(legs="step_r", r=1, l=-1), f(t=(0, -1), legs="step_r", r=1, l=-1), f(), f(legs="step_l", r=-1, l=1), f(t=(0, -1), legs="step_l", r=-1, l=1)]
ANIMS["walk"] = {
    "south": _WALK,
    "north": [p | ({"r": p["l"], "l": p["r"]} if "r" in p else {}) for p in _WALK],
    "east": [f(), f(legs="step_a", r="back"), f(t=(0, -1), legs="step_a", r="back"), f(legs="pass"), f(legs="step_b", r="fore"),
             f(t=(0, -1), legs="step_b", r="fore")],
}
ANIMS["idle"] = {x: [f(), f(), f(t=(0, 1)), f(t=(0, 1))] for x in ("south", "east", "north")}

# ---- sword: one hand. South and north: a slash across the front from his right to his left; east: from over the shoulder down to the front.
# The playtest of 12-24 ("it wobbles; one clean swing"): cocked, the whole arc in one frame, the blade held where it stopped, then back.
def _after(p, *trail):
    """The blow's end pose three times over, the last of the trail on the first."""
    return [p | f(under=[smear(*trail)]), p, p]


ANIMS["sword"] = {
    "south": [
        f(t=(-1, 0), r=(7, 20), tool=("sword", (7, 20), -62), z="front", legs="wide", l=(22, 27)),
        f(t=(-1, 0), r=(7, 19), tool=("sword", (7, 19), -76), z="front", legs="wide", l=(22, 27)),
        f(t=(1, 1), r=(20, 30), tool=("sword", (20, 30), 112), z="front", legs="wide", under=[smear(16, 26, 18, 13.5, 285, 118, 5.5)]),
        *_after(f(t=(1, 1), r=(20, 29), tool=("sword", (20, 29), 98), z="front", legs="wide"), 17, 26, 17, 12, 215, 112, 2),
        f(r=(15, 29), tool=("sword", (15, 29), 160), z="front"),
        f(r=(9, 27), tool=("sword", (9, 27), 205), z="front"),
    ],
    "east": [
        f(t=(-1, 0), r=(9, 21), tool=("sword", (9, 21), -50), z="back", legs="wide", l=(21, 25)),
        f(t=(-1, 0), r=(9, 20), tool=("sword", (9, 20), -66), z="back", legs="wide", l=(21, 24)),
        f(t=(1, 0), h=(2, 0), r=(24, 26), tool=("sword", (24, 26), 116), z="front", legs="step_a", under=[smear(18, 25, 18, 17, -60, 106, 5.5)]),
        *_after(f(t=(1, 1), h=(2, 1), r=(24, 28), tool=("sword", (24, 28), 130), z="front", legs="step_a"), 18, 26, 18, 16, 20, 118, 2),
        f(r=(21, 29), tool=("sword", (21, 29), 140), z="front"),
        f(r=(16, 28), tool=("sword", (16, 28), 155), z="front"),
    ],
    "north": [
        f(t=(1, 0), r=(25, 22), tool=("sword", (25, 22), 62), z="front", legs="wide", l=(10, 27)),
        f(t=(1, 0), r=(25, 22), tool=("sword", (25, 22), 80), z="front", legs="wide", l=(10, 27)),
        f(t=(-1, -1), r=[(13, 21), (9, 16)], rz="back", tool=("sword", (9, 16), -62), z="back", legs="wide", under=[smear(15, 20, 18, 16, 95, -54, 5.5)]),
        *_after(f(t=(-1, -1), r=[(13, 21), (9, 17)], rz="back", tool=("sword", (9, 17), -76), z="back", legs="wide"), 15, 21, 18, 16, 20, -64, 2),
        f(r=(23, 18), rz="back", tool=("sword", (23, 18), 10), z="back"),
        f(r=(24, 23), tool=("sword", (24, 23), 40), z="front"),
    ],
}

# ---- pickaxe: the right hand lifts it (the left arm out, so the chest never goes under a sleeve), both bring it down on the tile in front.
# North: in front of him is up and half hidden by his head; it stands over his right shoulder and comes down in the middle, the arm kept inside the shoulders
ANIMS["pickaxe"] = {
    "south": [
        f(r=(9, 22), tool=("pickaxe", (9, 22), -25), z="front"),
        f(r=(8, 18), l=(22, 26), tool=("pickaxe", (8, 18), -8), z="back", legs="wide"),
        f(t=(0, -1), r=(8, 17), l=(22, 25), tool=("pickaxe", (8, 17), 8), z="back", legs="wide"),
        f(t=(0, 2), h=(0, 2), r=(14, 31), l=(18, 31), tool=("pickaxe", (16, 31), 180, dict(fs=0.95)), z="front", legs="wide"),
        f(t=(0, 1), h=(0, 1), r=(14, 30), l=(18, 30), tool=("pickaxe", (16, 30), 178, dict(fs=0.95)), z="front", legs="wide"),
        f(r=(14, 29), tool=("pickaxe", (14, 29), 208), z="front"),
    ],
    "east": [
        f(r=(11, 22), tool=("pickaxe", (11, 22), -52), z="back"),
        f(r=(10, 20), l=(21, 25), tool=("pickaxe", (10, 20), -28), z="back", legs="wide"),
        f(t=(-1, 0), r=(9, 20), l=(21, 24), tool=("pickaxe", (9, 20), -48), z="back", legs="wide"),
        f(t=(1, 1), h=(2, 1), r=(24, 26), l=(21, 26), tool=("pickaxe", (23, 26), 116), z="front", legs="step_a"),
        f(t=(1, 1), h=(1, 1), r=(24, 25), l=(21, 26), tool=("pickaxe", (23, 25), 110), z="front", legs="step_a"),
        f(r=(23, 26), l=(20, 27), tool=("pickaxe", (23, 26), 60), z="front"),
    ],
    "north": [
        f(r=(22, 24), l="hide", tool=("pickaxe", (22, 24), 28), z="front"),
        f(t=(0, 1), r=(22, 22), l="hide", tool=("pickaxe", (22, 22), 14), z="front", legs="wide"),
        f(t=(0, 1), r=(22, 21), l="hide", tool=("pickaxe", (22, 21), 34), z="front", legs="wide"),
        f(t=(0, -1), r=[(19, 22), (18, 15)], rz="back", l="hide", tool=("pickaxe", (18, 15), -8), z="back", legs="wide", under=[smear(16, 20, 17, 18, 78, 12)]),
        f(t=(0, -1), r=[(19, 22), (18, 16)], rz="back", l="hide", tool=("pickaxe", (18, 16), -6), z="back", legs="wide"),
        f(r=(21, 20), rz="back", l="hide", tool=("pickaxe", (21, 20), 12), z="back"),
    ],
}

# ---- hoe: like the pickaxe, then it is drawn back through the soil
ANIMS["hoe"] = {
    "south": [
        f(r=(9, 22), tool=("hoe", (9, 22), -25, dict(flip=-1)), z="front"),
        f(r=(8, 18), l=(22, 26), tool=("hoe", (8, 18), -8, dict(flip=-1)), z="back", legs="wide"),
        f(t=(0, -1), r=(8, 17), l=(22, 25), tool=("hoe", (8, 17), 4, dict(flip=-1)), z="back", legs="wide"),
        f(t=(0, 1), h=(0, 2), r=(14, 31), l=(18, 30), tool=("hoe", (15, 31), 172), z="front", legs="wide"),
        f(t=(0, 0), h=(0, 1), r=(14, 28), l=(18, 28), tool=("hoe", (15, 28), 172), z="front", legs="wide"),
        f(r=(14, 28), tool=("hoe", (14, 28), 190), z="front"),
    ],
    "east": [
        f(r=(11, 22), tool=("hoe", (11, 22), -52), z="back"),
        f(r=(10, 20), l=(21, 25), tool=("hoe", (10, 20), -28), z="back", legs="wide"),
        f(t=(-1, 0), r=(9, 20), l=(21, 24), tool=("hoe", (9, 20), -48), z="back", legs="wide"),
        f(t=(1, 1), h=(2, 1), r=(25, 26), l=(22, 27), tool=("hoe", (24, 26), 112), z="front", legs="step_a"),
        f(t=(0, 1), h=(0, 1), r=(23, 27), l=(20, 28), tool=("hoe", (22, 27), 110), z="front", legs="step_a"),
        f(r=(22, 28), l=(19, 28), tool=("hoe", (21, 28), 105), z="front"),
    ],
    "north": [
        f(r=(22, 24), l="hide", tool=("hoe", (22, 24), 28, dict(flip=-1)), z="front"),
        f(t=(0, 1), r=(22, 22), l="hide", tool=("hoe", (22, 22), 14, dict(flip=-1)), z="front", legs="wide"),
        f(t=(0, 1), r=(22, 21), l="hide", tool=("hoe", (22, 21), 34, dict(flip=-1)), z="front", legs="wide"),
        f(t=(0, -1), r=[(19, 22), (18, 15)], rz="back", l="hide", tool=("hoe", (18, 15), -4, dict(flip=-1)), z="back", legs="wide", under=[smear(16, 20, 17, 18, 78, 12)]),
        f(t=(0, 0), r=[(19, 22), (18, 18)], rz="back", l="hide", tool=("hoe", (18, 18), -4, dict(flip=-1)), z="back", legs="wide"),
        f(r=(21, 21), rz="back", l="hide", tool=("hoe", (21, 21), 8, dict(flip=-1)), z="back"),
    ],
}

# ---- axe: lifted with the right hand, both hands at the blow: a heavy swing from the right into the trunk in front
ANIMS["axe"] = {
    "south": [
        f(r=(9, 22), tool=("axe", (9, 22), -35, dict(flip=-1)), z="front"),
        f(t=(-1, 0), r=(7, 20), l=(22, 26), tool=("axe", (7, 20), -25, dict(flip=-1)), z="front", legs="wide"),
        f(t=(-1, 0), r=(7, 19), l=(22, 26), tool=("axe", (7, 19), -42, dict(flip=-1)), z="front", legs="wide"),
        f(t=(0, 2), h=(0, 2), r=(14, 31), l=(18, 31), tool=("axe", (16, 31), 182, dict(flip=-1)), z="front", legs="wide",
          under=[smear(15, 29, 15, 13, 290, 200)]),
        f(t=(0, 1), r=(14, 30), l=(18, 30), tool=("axe", (16, 30), 178, dict(flip=-1)), z="front", legs="wide"),
        f(r=(14, 29), tool=("axe", (14, 29), 200, dict(flip=-1)), z="front"),
    ],
    "east": [
        f(r=(11, 22), tool=("axe", (11, 22), -52), z="back"),
        f(t=(-1, 0), r=(9, 21), l=(21, 25), tool=("axe", (9, 21), -45), z="back", legs="wide"),
        f(t=(-1, 0), r=(9, 21), l=(21, 24), tool=("axe", (9, 21), -62), z="back", legs="wide"),
        f(t=(1, 0), h=(2, 0), r=(24, 24), l=(21, 25), tool=("axe", (23, 24), 88), z="front", legs="step_a", under=[smear(18, 24, 15.5, 16, -20, 68)]),
        f(t=(1, 0), r=(24, 25), l=(21, 26), tool=("axe", (23, 25), 94), z="front", legs="step_a"),
        f(r=(23, 26), l=(20, 27), tool=("axe", (23, 26), 70), z="front"),
    ],
    "north": [
        f(r=(22, 24), l="hide", tool=("axe", (22, 24), 28, dict(flip=-1)), z="front"),
        f(t=(1, 0), r=(23, 22), l="hide", tool=("axe", (23, 22), 26, dict(flip=-1)), z="front", legs="wide"),
        f(t=(1, 0), r=(23, 21), l="hide", tool=("axe", (23, 21), 44, dict(flip=-1)), z="front", legs="wide"),
        f(t=(0, -1), r=[(19, 22), (18, 16)], rz="back", l="hide", tool=("axe", (18, 16), -4, dict(flip=-1)), z="back", legs="wide", under=[smear(17, 20, 16, 17, 84, 20)]),
        f(t=(0, -1), r=[(19, 22), (18, 17)], rz="back", l="hide", tool=("axe", (18, 17), 0, dict(flip=-1)), z="back", legs="wide"),
        f(r=(21, 21), rz="back", l="hide", tool=("axe", (21, 21), 12, dict(flip=-1)), z="back"),
    ],
}

# ---- sickle: one hand, low: he ducks and sweeps it round in front from his right to his left. The wind-up hand stays above the herbalist's pouch
ANIMS["sickle"] = {
    "south": [
        f(t=(0, 1), r=(8, 22), tool=("sickle", (8, 22), 285, dict(flip=-1)), z="front"),
        f(t=(-1, 1), r=(6, 21), tool=("sickle", (6, 21), 300, dict(flip=-1)), z="front", legs="knees", l=(22, 27)),
        f(t=(-1, 1), r=(6, 20), tool=("sickle", (6, 20), 315, dict(flip=-1)), z="front", legs="knees", l=(22, 27)),
        f(t=(0, 2), r=(14, 30), tool=("sickle", (14, 30), 185, dict(flip=-1)), z="front", legs="knees", l=(22, 26), under=[smear(16, 28, 15.5, 12, 300, 212)]),
        f(t=(1, 2), r=(20, 32), tool=("sickle", (20, 32), 112, dict(flip=-1)), z="front", legs="knees"),
        f(t=(0, 1), r=(19, 30), tool=("sickle", (19, 30), 95, dict(flip=-1)), z="front"),
    ],
    "east": [
        f(t=(0, 1), r=(22, 29), tool=("sickle", (22, 29), 70, dict(flip=-1)), z="front"),
        f(t=(-1, 1), r=(8, 22), tool=("sickle", (8, 22), 262, dict(flip=-1)), z="front", legs="knees", l=(21, 25)),
        f(t=(-1, 1), r=(7, 21), tool=("sickle", (7, 21), 280, dict(flip=-1)), z="front", legs="knees", l=(21, 25)),
        f(t=(1, 2), r=(24, 29), tool=("sickle", (24, 29), 108, dict(flip=-1)), z="front", legs="knees", under=[smear(17, 27, 16, 11, 260, 140)]),
        f(t=(1, 2), r=(24, 26), tool=("sickle", (24, 26), 62, dict(flip=-1)), z="mid", legs="knees"),
        f(t=(0, 1), r=(23, 27), tool=("sickle", (23, 27), 45, dict(flip=-1)), z="mid"),
    ],
    "north": [
        f(t=(0, 1), r=(25, 22), tool=("sickle", (25, 22), 75, dict(flip=-1)), z="front"),
        f(t=(1, 1), r=(27, 22), tool=("sickle", (27, 22), 95, dict(flip=-1)), z="front", legs="knees", l=(10, 27)),
        f(t=(1, 1), r=(27, 22), tool=("sickle", (27, 22), 112, dict(flip=-1)), z="front", legs="knees", l=(10, 27)),
        f(t=(0, 1), r=(23, 18), rz="back", tool=("sickle", (23, 18), 0, dict(flip=-1)), z="back", legs="knees", l=(10, 26), under=[smear(17, 23, 18, 16, 120, 32)]),
        f(t=(-1, 1), r=[(13, 24), (8, 23)], rz="back", tool=("sickle", (8, 23), -45, dict(flip=-1)), z="back", legs="knees"),
        f(t=(0, 1), r=[(13, 25), (8, 25)], rz="back", tool=("sickle", (8, 25), -75, dict(flip=-1)), z="back"),
    ],
}

# ---- watering can: lifted, tipped, the water falls on the tile in front (most of it on frame 5)
_CAN = {  # face: (carried, lifted, pouring, where the drops fall: x, from, to)
    # held out low before the legs: clear of the pouch on the right hip and the shield on the left arm
    "south": (f(r=(14, 29), l=(18, 29), tool=("can", (14, 28), "level"), z="front"), f(r=(14, 28), l=(18, 28), tool=("can", (14, 27), "level"), z="front"),
              f(t=(0, 1), r=(14, 29), l=(17, 29), tool=("can", (14, 28), "tip"), z="front", legs="wide"), (21, 37, 43)),
    "east": (f(r=(22, 28), tool=("can", (22, 27), "level"), z="front"), f(r=(23, 24), l=(21, 25), tool=("can", (23, 23), "level"), z="front"),
             f(t=(1, 0), r=(24, 23), l=(22, 24), tool=("can", (24, 22), "tip"), z="front"), (31, 31, 37)),
    # seen from behind, the spout away from us: it goes up past the head, the water over the hair onto the tile in front
    "north": (f(r=(24, 23), rz="back", l="hide", tool=("can", (24, 23), "away"), z="back"), f(r=(24, 19), rz="back", l="hide", tool=("can", (24, 19), "away"), z="back"),
              f(t=(0, -1), r=(24, 16), rz="back", l="hide", tool=("can", (24, 15), "away"), z="back"), None),
}


def _pour(face):
    carry, lift, tip, fall = _CAN[face]
    if fall is None:
        return [carry, lift, tip] + [tip | f(under=[water_away(26, 9, n)]) for n in range(3)] + [lift | f(under=[water_away(26, 9, 3)]), carry]
    x, y0, y1 = fall
    half = (y0 + y1) // 2
    return [carry, lift, tip, tip | f(under=[water(x, y0, half, 0)]), tip | f(under=[water(x, y0, y1, 1, 1)]), tip | f(under=[water(x, y0, y1, 2, 2)]),
            lift | f(under=[water(x, half + 1, y1, 1, 3)]), carry]


ANIMS["watering"] = {x: _pour(x) for x in _CAN}

# ---- bow: the left hand holds it out, the right draws; let go on frame 6. South and north the bow is canted and the
# arrow lies on the body's middle line (the playtest of 12-24). Facing north the bow is before him: his head hides its lower limb
_AIM = {"south": ((16, 28), 180, 1, 0.8, -38), "north": ((16, 12), 0, 1, 0.8, -40)}  # grip, the arrow's angle, foreshortening (across, along), the cant
# the arrow runs down the middle of a pixel column (x + 0.5), as it runs along a row facing east: one pixel thick every way


def _bow(face, draw, arrow, r="nock", t=(0, 0), out=0):
    if face == "east":
        return f(t=t, r=r, l=(26 + out, 23), tool=("bow", (26 + out, 22.5), 90, draw, arrow), z="front", legs="wide")
    (x, y), angle, *thin = _AIM[face]
    if face == "south":
        return f(t=t, r=r, l=(x, y + out), tool=("bow", (x + 0.5, y + out), angle, draw, arrow, *thin), z="front", legs="wide")
    r = [(19.5, 24 + t[1]), (19.5, 22), (17, 20 + t[1])] if r == "nock" else r  # both hands are before him: the drawing arm keeps inside the shoulders
    return f(t=t, r=r, rz="back", l=(14.5, 17 + t[1]), lz="back", tool=("bow", (x + 0.5, y - out), angle, draw, arrow, *thin), z="back", legs="wide")


_PULL = {"south": (0, -1), "east": (-1, 0), "north": (0, 1)}  # leaning back into the draw
_OPEN = {"south": (10, 24), "east": (11, 23), "north": (22, 25)}  # the string hand after the shot
_REST = {"south": (12, 26), "east": (19, 26), "north": (22, 26)}  # and before the draw
ANIMS["bow"] = {x: [_bow(x, 0, False, r=_REST[x]), _bow(x, 0.1, True), _bow(x, 0.5, True), _bow(x, 0.8, True, t=_PULL[x]), _bow(x, 1, True, t=_PULL[x]),
                    _bow(x, 1, True, t=_PULL[x]), _bow(x, 0, False, r=_OPEN[x], out=1), _bow(x, 0, False, r=_REST[x])] for x in ("south", "east", "north")}

# ---- prayer and healing: the right hand alone (the playtest of 12-24; the shield is on the left arm): it comes up with the light in it and
# reaches forward on frame 3 (the light is its own sheet)
ANIMS["magic"] = {
    "south": [
        f(r=(11, 25)),
        f(r=(8, 23)),
        f(t=(0, -1), r=(8, 21), legs="wide"),
        f(t=(0, 1), r=(15, 32), legs="wide"),
        f(t=(0, 1), r=(15, 31), legs="wide"),
        f(r=(12, 28)),
    ],
    "east": [
        f(r=(19, 25)),
        f(r=(21, 24)),
        f(t=(-1, 0), r=(20, 23), legs="wide"),
        f(t=(1, 0), r=(25, 22), legs="step_a"),
        f(t=(1, 0), r=(25, 23), legs="step_a"),
        f(r=(20, 26)),
    ],
    "north": [
        f(r=(22, 25)),
        f(r=(23, 23)),
        f(t=(0, 1), r=(23, 22), legs="wide"),
        f(t=(0, -1), r=[(20, 19), (18, 11)], rz="back", legs="wide"),
        f(t=(0, -1), r=[(20, 19), (18, 12)], rz="back", legs="wide"),
        f(r=(23, 24)),
    ],
}

# the light in the cleric's hand, frame by frame: (x, y, radius, diagonal rays). Outside the head and the torso (rig.light_sheet checks).
LIGHT = {
    "south": [[], [(7, 20, 1.2)], [(5, 17, 2.1)], [(15, 36, 3.1)], [(15, 36, 2.1, 1)], [(11, 32, 1.2)]],
    "east": [[], [(25, 22, 1.2)], [(25, 20, 2.1)], [(31, 21, 3.1)], [(31, 22, 2.1, 1)], [(25, 25, 1.2)]],
    "north": [[], [(25, 20, 1.2)], [(27, 18, 2.1)], [(18, 5, 3.1)], [(18, 7, 2.1, 1)], [(25, 21, 1.2)]],
}

# ---- throw: an empty hand (what flies is drawn by the game), cocked behind the head, let go on frame 3
ANIMS["throw"] = {
    "south": [
        f(r=(8, 25)),
        f(t=(0, -1), r=(8, 18), l=(21, 27), legs="step_l"),
        f(t=(0, -1), r=(7, 17), l=(21, 28), legs="step_l"),
        f(t=(0, 1), h=(0, 2), r=(14, 30), rz="front", l=(22, 24), legs="step_r"),
        f(t=(0, 1), r=(16, 29), rz="front", l=(22, 25), legs="step_r"),
        f(r=(14, 27)),
        f(),
    ],
    "east": [
        f(r=(12, 25)),
        f(t=(-1, 0), r=(8, 19), l=(22, 25), legs="step_b"),
        f(t=(-1, 0), r=(7, 18), l=(22, 24), legs="step_b"),
        f(t=(1, 0), h=(2, 0), r=(25, 22), rz="front", l=(12, 25), legs="step_a"),
        f(t=(1, 1), r=(23, 27), rz="front", legs="step_a"),
        f(r=(19, 27)),
        f(),
    ],
    "north": [
        f(r=(23, 25)),
        f(t=(0, 1), r=(23, 21), l=(10, 27), legs="step_r"),
        f(t=(0, 1), r=(23, 20), l=(10, 26), legs="step_r"),
        f(t=(0, -1), r=[(20, 19), (19, 11)], rz="back", l=(10, 26), legs="step_l"),
        f(t=(0, -1), r=[(20, 19), (18, 12)], rz="back", l=(10, 26), legs="step_l"),
        f(r=(21, 22), rz="back"),
        f(),
    ],
}

# ---- hurt: knocked back from where he looks, the arms fly out, he catches himself
ANIMS["hurt"] = {
    "south": [
        f(t=(0, 0), h=(0, 1), r=(9, 26), l=(22, 26)),
        f(t=(0, -1), h=(0, 0), r=(7, 23), l=(24, 23), legs="wide"),
        f(t=(0, -1), h=(0, -1), r=(7, 24), l=(24, 24), legs="wide"),
        f(t=(0, 1), h=(0, 1), r=(8, 27), l=(23, 27), legs="wide"),
        f(t=(0, 1)),
        f(),
    ],
    "east": [
        f(t=(0, 0), h=(1, 1), r=(19, 25)),
        f(t=(-1, 0), h=(-2, 0), r=(20, 22), l=(22, 23), legs="step_a"),
        f(t=(-2, 0), h=(-3, 0), r=(18, 22), l=(21, 23), legs="step_a"),
        f(t=(-1, 1), h=(-2, 1), r=(18, 25), legs="step_a"),
        f(t=(0, 1)),
        f(),
    ],
    "north": [
        f(t=(0, 0), h=(0, 1), r=(22, 26), l=(9, 26)),
        f(t=(0, 1), h=(0, 2), r=(24, 23), l=(7, 23), legs="wide"),
        f(t=(0, 1), h=(0, 1), r=(24, 24), l=(7, 24), legs="wide"),
        f(t=(0, 1), h=(0, 1), r=(23, 27), l=(8, 27), legs="wide"),
        f(t=(0, 1)),
        f(),
    ],
}

# ---- death: the knees give way, he tips over (the same head and torso turned a quarter, still 3 px up) and lies on his side, the eyes shut
_DOWN = {"south": f(r="hide", legs="step_l"), "east": f(r=(18, 21), legs="pass"), "north": f(l="hide", legs="step_l")}
_REEL = {"south": f(h=(0, 1), r=(9, 26), l=(22, 26)), "east": f(h=(1, 1), r=(19, 25)), "north": f(h=(0, 1), r=(22, 26), l=(9, 26))}
ANIMS["death"] = {
    x: [_REEL[x], f(t=(0, 2), h=(0, 3), legs="knees"), f(t=(1, 3), h=(2, 5), legs="knees"), f(px=lying(x, (0, -3), **_DOWN[x]), lie=_DOWN[x], at=(0, -3))]
       + [f(px=lying(x, eyes="shut", **_DOWN[x]), lie=_DOWN[x] | f(eyes="shut"), at=(0, 0))] * 3 for x in ("south", "east", "north")
}
