"""몸 13동작 x 3방향의 자세표. rig.py가 그린다.

자세 하나 = t 몸통 옮김, h 머리 옮김(없으면 t), legs 다리 격자, r·l 오른손·왼손 자리(없으면 늘어뜨린 팔, 숫자면 그만큼 낮게 늘어뜨린 팔,
목록이면 어깨에서 시작하지 않는 길, "hide"면 안 보임), tool (이름, 쥔 자리, 각도…), z 도구의 앞뒤(back 몸 뒤 / mid 몸통 앞·머리 뒤 / front 맨 앞),
rz·lz 팔의 앞뒤, under·over 맨 뒤·맨 앞의 점들(휘두른 자국, 물).
각도는 위가 0, 시계 방향. 남쪽을 볼 때 오른손은 그림의 왼쪽이고, 북쪽을 볼 때는 오른쪽이다(방패는 왼팔).
때리는 칸(0부터): 곡괭이·괭이·낫·도끼·마법·던지기 3, 검 4, 물주기 5, 활 6 (game/core/config.gd). 그 앞 칸은 들어 올려 멈춘 모습, 뒤는 남은 힘.
"""
from rig import lying, smear, water, water_away

ANIMS = {}


def f(**k):
    return k


# ---- walk and idle: the upper body never changes, it only dips 1 px when a foot lands; the arms swing against the legs
_WALK = [f(), f(t=(0, 1), legs="step_r", r=1, l=-1), f(legs="step_r", r=1, l=-1), f(), f(t=(0, 1), legs="step_l", r=-1, l=1), f(legs="step_l", r=-1, l=1)]
ANIMS["walk"] = {
    "south": _WALK,
    "north": [p | ({"r": p["l"], "l": p["r"]} if "r" in p else {}) for p in _WALK],
    "east": [f(), f(t=(0, 1), legs="step_a", r=(13, 27)), f(legs="step_a", r=(13, 26)), f(legs="pass"), f(t=(0, 1), legs="step_b", r=(19, 27)),
             f(legs="step_b", r=(19, 26))],
}
ANIMS["idle"] = {x: [f(), f(), f(t=(0, 1)), f(t=(0, 1))] for x in ("south", "east", "north")}

# ---- sword: one hand. South and north: a slash across the front from his right to his left; east: from over the shoulder down to the front
ANIMS["sword"] = {
    "south": [
        f(r=(9, 22), tool=("sword", (9, 22), -30), z="front"),
        f(r=(8, 20), tool=("sword", (8, 20), -8), z="front", l=1),
        f(t=(-1, 0), r=(7, 19), tool=("sword", (7, 19), -35), z="front", legs="wide", l=(22, 27)),
        f(t=(-1, 0), r=(7, 19), tool=("sword", (7, 19), -45), z="front", legs="wide", l=(22, 27)),
        f(t=(0, 1), r=(14, 29), tool=("sword", (14, 29), 175), z="front", legs="wide", l=(22, 25), under=[smear(15, 27, 17, 14, 290, 188)]),
        f(t=(1, 1), r=(19, 31), tool=("sword", (19, 31), 118), z="front", legs="wide"),
        f(t=(1, 0), r=(19, 30), tool=("sword", (19, 30), 104), z="front", legs="wide"),
        f(r=(14, 28), tool=("sword", (14, 28), 160), z="front"),
    ],
    "east": [
        f(r=(23, 26), tool=("sword", (23, 26), 40), z="mid"),
        f(r=(11, 21), tool=("sword", (11, 21), -15), z="back", legs="wide", l=(21, 25)),
        f(t=(-1, 0), r=(9, 21), tool=("sword", (9, 21), -50), z="back", legs="wide", l=(21, 24)),
        f(t=(-1, 0), r=(9, 21), tool=("sword", (9, 21), -60), z="back", legs="wide", l=(21, 24)),
        f(t=(1, 0), r=(24, 24), tool=("sword", (24, 24), 92), z="front", legs="step_a", l=(11, 25), under=[smear(19, 24, 18, 18, -15, 78)]),
        f(t=(1, 1), r=(24, 27), tool=("sword", (24, 27), 122), z="front", legs="step_a"),
        f(t=(1, 1), r=(23, 29), tool=("sword", (23, 29), 135), z="front", legs="step_a"),
        f(r=(21, 29), tool=("sword", (21, 29), 110), z="front"),
    ],
    "north": [
        f(r=(24, 22), tool=("sword", (24, 22), 30), z="front"),
        f(r=(24, 21), tool=("sword", (24, 21), 8), z="front", l=1),
        f(t=(1, 0), r=(25, 21), tool=("sword", (25, 21), 50), z="front", legs="wide", l=(10, 27)),
        f(t=(1, 0), r=(25, 22), tool=("sword", (25, 22), 65), z="front", legs="wide", l=(10, 27)),
        f(t=(0, -1), r=(22, 16), rz="back", tool=("sword", (22, 16), -8), z="back", legs="wide", l=(10, 25), under=[smear(17, 20, 17, 18, 100, 14)]),
        f(t=(-1, -1), r=[(14, 20), (10, 18)], rz="back", tool=("sword", (10, 18), -62), z="back", legs="wide"),
        f(t=(-1, 0), r=[(13, 22), (9, 19)], rz="back", tool=("sword", (9, 19), -80), z="back", legs="wide"),
        f(r=(24, 22), tool=("sword", (24, 22), 15), z="back"),
    ],
}

# ---- pickaxe: the right hand lifts it (the left arm out, so the chest never goes under a sleeve), both bring it down on the tile in front.
# North: in front of him is up and half hidden by his head, so it is cocked back low at his right and comes over to the front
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
        f(r=(24, 23), l="hide", tool=("pickaxe", (24, 23), 55), z="front"),
        f(t=(0, 1), r=(25, 21), l="hide", tool=("pickaxe", (25, 21), 100), z="front", legs="wide"),
        f(t=(0, 1), r=(26, 20), l="hide", tool=("pickaxe", (26, 20), 128), z="front", legs="wide"),
        f(t=(0, -1), r=(21, 15), rz="back", l="hide", tool=("pickaxe", (21, 15), -18), z="back", legs="wide", under=[smear(16, 20, 18, 18, 125, 20)]),
        f(t=(0, -1), r=(21, 16), rz="back", l="hide", tool=("pickaxe", (21, 16), -15), z="back", legs="wide"),
        f(r=(23, 20), l="hide", tool=("pickaxe", (23, 20), 25), z="back"),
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
        f(r=(24, 23), l="hide", tool=("hoe", (24, 23), 55, dict(flip=-1)), z="front"),
        f(t=(0, 1), r=(25, 21), l="hide", tool=("hoe", (25, 21), 100, dict(flip=-1)), z="front", legs="wide"),
        f(t=(0, 1), r=(26, 20), l="hide", tool=("hoe", (26, 20), 128, dict(flip=-1)), z="front", legs="wide"),
        f(t=(0, -1), r=(21, 15), rz="back", l="hide", tool=("hoe", (21, 15), -12, dict(flip=-1)), z="back", legs="wide", under=[smear(16, 20, 18, 18, 125, 20)]),
        f(t=(0, 0), r=(22, 18), rz="back", l="hide", tool=("hoe", (22, 18), -12, dict(flip=-1)), z="back", legs="wide"),
        f(r=(23, 21), l="hide", tool=("hoe", (23, 21), 8, dict(flip=-1)), z="back"),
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
        f(r=(23, 23), l="hide", tool=("axe", (23, 23), 40, dict(flip=-1)), z="front"),
        f(t=(1, 0), r=(25, 22), l="hide", tool=("axe", (25, 22), 62, dict(flip=-1)), z="front", legs="wide"),
        f(t=(1, 0), r=(26, 22), l="hide", tool=("axe", (26, 22), 82, dict(flip=-1)), z="front", legs="wide"),
        f(t=(0, -1), r=(22, 17), rz="back", l="hide", tool=("axe", (22, 17), -4, dict(flip=-1)), z="back", legs="wide", under=[smear(17, 20, 16, 17, 105, 24)]),
        f(t=(0, -1), r=(22, 18), rz="back", l="hide", tool=("axe", (22, 18), 0, dict(flip=-1)), z="back", legs="wide"),
        f(r=(23, 22), l="hide", tool=("axe", (22, 22), 14, dict(flip=-1)), z="back"),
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

# ---- bow: the left hand holds it out, the right draws; let go on frame 6
def _bow(face, draw, arrow, r="nock", t=(0, 0), out=0):
    if face == "south":  # held flat before the belly, the arrow towards us
        return f(t=t, r=r, l=(17, 29 + out), tool=("bow", (15.5, 28.5 + out), 180, draw, arrow, 1, 0.7), z="front", legs="wide")
    if face == "east":
        return f(t=t, r=r, l=(26 + out, 23), tool=("bow", (26 + out, 22.5), 90, draw, arrow), z="front", legs="wide")
    elbow = {0.1: (23, 22), 0.5: (24, 22), 0.8: (24, 23), 1: (24, 24)}.get(draw)
    r = [(19.5, 24 + t[1]), elbow, (21, 19 + t[1])] if r == "nock" else r
    return f(t=t, r=r, rz="back", l=[(14, 16), (15, 9 - out)], lz="back", tool=("bow", (15.5, 8 - out), 0, draw, arrow, 1, 0.8), z="back", legs="wide")


_PULL = {"south": (0, -1), "east": (-1, 0), "north": (0, 1)}  # leaning back into the draw
_OPEN = {"south": (10, 22), "east": (11, 23), "north": (25, 24)}  # the string hand after the shot
_CARRY = {"south": f(l=(22, 27), tool=("bow", (22, 26.5), 90, 0, False), z="mid"), "east": f(l=(23, 26), tool=("bow", (23, 26.5), 90, 0, False), z="mid", r=(19, 27)),
          "north": f(l=(9, 27), tool=("bow", (9, 26.5), 270, 0, False), z="mid")}
ANIMS["bow"] = {x: [_CARRY[x], _bow(x, 0.1, True), _bow(x, 0.5, True), _bow(x, 0.8, True, t=_PULL[x]), _bow(x, 1, True, t=_PULL[x]), _bow(x, 1, True, t=_PULL[x]),
                    _bow(x, 0, False, r=_OPEN[x], out=1), _CARRY[x]] for x in ("south", "east", "north")}

# ---- prayer and healing: the hands come together, open out with the light in them, and reach forward on frame 3 (the light is its own sheet)
ANIMS["magic"] = {
    "south": [
        f(r=(14, 25), l=(18, 25)),
        f(t=(0, 0), r=(8, 22), l=(23, 22)),
        f(t=(0, -1), r=(8, 20), l=(23, 20)),
        f(t=(0, 1), r=(8, 28), l=(23, 28), legs="wide"),
        f(t=(0, 1), r=(8, 27), l=(23, 27), legs="wide"),
        f(r=(10, 27), l=(21, 27)),
    ],
    "east": [
        f(r=(19, 25), l=(20, 25)),
        f(r=(21, 24), l=(22, 23)),
        f(t=(-1, 0), r=(20, 24), l=(21, 23), legs="wide"),
        f(t=(1, 0), r=(24, 23), l=(25, 22), legs="step_a"),
        f(t=(1, 0), r=(24, 24), l=(25, 23), legs="step_a"),
        f(r=(20, 26), l=(20, 26)),
    ],
    "north": [
        f(r="hide", l="hide"),
        f(r=(23, 22), l=(8, 22)),
        f(t=(0, 1), r=(23, 21), l=(8, 21)),
        f(t=(0, -1), r=(23, 15), l=(8, 15), rz="back", lz="back", legs="wide"),
        f(t=(0, -1), r=(23, 16), l=(8, 16), rz="back", lz="back", legs="wide"),
        f(r=(22, 24), l=(9, 24)),
    ],
}

# the light in the cleric's hands, frame by frame: (x, y, radius, diagonal rays). Outside the head and the torso (rig.light_sheet checks).
LIGHT = {
    "south": [[], [(7, 19, 1.2), (24, 19, 1.2)], [(6, 16, 2.1), (26, 16, 2.1)], [(5, 31, 3.1), (26, 31, 3.1)], [(5, 31, 2.1, 1), (26, 31, 2.1, 1)], [(8, 31, 1.2), (23, 31, 1.2)]],
    "east": [[], [(25, 22, 1.2)], [(25, 21, 2.1)], [(30, 21, 3.1)], [(30, 22, 2.1, 1)], [(25, 25, 1.2)]],
    "north": [[], [(24, 19, 1.2), (7, 19, 1.2)], [(26, 17, 2.1), (6, 17, 2.1)], [(25, 10, 3.1), (6, 10, 3.1)], [(25, 11, 2.1, 1), (6, 11, 2.1, 1)], [(24, 20, 1.2), (7, 20, 1.2)]],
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
        f(t=(0, 1), r=(24, 20), l=(10, 24), legs="step_r"),
        f(t=(0, 1), r=(25, 19), l=(9, 21), legs="step_r"),
        f(t=(0, -1), r=(23, 14), rz="back", l=(9, 26), legs="step_l"),
        f(t=(0, -1), r=(22, 15), rz="back", l=(9, 26), legs="step_l"),
        f(r=(22, 22), rz="back"),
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
