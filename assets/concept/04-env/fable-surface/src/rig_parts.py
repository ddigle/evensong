"""몸 인형의 조각(손으로 적은 점 격자)과 색. rig.py가 이것을 정수 px로만 옮겨 13동작을 만든다.

좌표는 32 프레임(x 0..31, y 0..31, 발 y 31). 글자 = 색, "." = 빈칸.
머리 3방향은 PixelLab 몸(fe8931d5…)의 걷기 첫 장 머리에서 왔다. 얼굴은 그대로고, 정수리와 뒤통수는 12-24에 둥글게 고쳤다.
몸통은 같은 그림에서 팔을 떼고 빈자리를 채운 것이다(남쪽 가슴은 옷 색으로: 전에는 어깨와 아랫단만 옷 색이 바뀌었다).
"""

PAL = {
    "A": "19100f",  # outline
    # hair (BodyColors.FABLE_HAIR): only the head piece may use these
    "B": "ae7344", "C": "734430", "D": "bf7460", "E": "8a4032", "F": "c97a4d", "G": "bf5e3d", "H": "d7804e", "g": "af6b44",
    # outfit (BodyColors.FABLE_OUTFIT): only the tunic and the sleeves
    "R": "5d7b82", "Y": "414e5e",
    # skin, eyes, hands (the eye and the chin sit 1 off the hair colours, so the swap skips them)
    "I": "e99e4d", "M": "edb864", "N": "f3ae94", "O": "c97a4e", "L": "8a4033", "h": "af6b45",
    "J": "3f221f", "K": "582e26",  # trousers and the collar
    "n": "a8693c", "m": "7d4a2b", "z": "5a3526",  # shoes: lit, plain, the far one
    "c": "322f39", "P": "3b383a",  # dark greys
    "U": "ab8d40", "V": "b6983e", "X": "6d5924", "a": "322e1d", "b": "483b19",  # olive shirt, belt
    # what the hands hold: the colours the item icons had (05-ui/fable-icons; their plain metal is bronze since 12-30, this is steel still)
    "1": "d3d5d8", "2": "a1a0a0", "3": "6f7171", "4": "453f4b",  # steel
    "5": "bc8440", "6": "8c521d", "7": "5d2708",  # wood
    "8": "d8a943", "9": "ad6500",  # brass
    "p": "d7a36b", "q": "bb6d25", "r": "7f3907", "s": "522103",  # the copper can
    "t": "d9c39a",  # bow string, fletching
    "w": "5b8db3", "x": "9cc7e3",  # water
}
HAIR = set("BCDEFGHg")
OUTFIT = set("RY")

# the head: x 10..22, y 13..21. 12-24 (사람이 고름, 시안 A): the crown is round and the back of the head draws in to the nape (it was a box: a
# straight top and sides); the front's and the side's crowns were rounded with it. The faces are as they were
HEAD = {
    "south": (10, 13, ["....AAAAA...",
                       "..AACFCEAAA.",
                       ".ABCDECFCEGA",
                       ".ABCDECFCEGA",
                       "AHABBIIJHAKA",
                       "AKILIAIMAIA.",
                       "ACIIIAMMJIA.",
                       ".AAIINMMIIA.",
                       "..AANOOOOA.."]),
    "east": (10, 13, ["....AAAA....",
                      "..AAECFCAA..",
                      ".AgCDECFCEA.",
                      "ACgCDECFCECA",
                      "AgggCEgKFACA",
                      "ACgCICCIAIA.",
                      ".ACCIhIIKMA.",
                      "..ACAIIIMMA.",
                      "...AFFIIIA.."]),
    "north": (10, 13, ["....AAAA....",
                       "..AAgCCgAA..",
                       ".ACggCCgCCA.",
                       "ACggCgCCgCCA",
                       "ACgCggCCgCCA",
                       "ACgCgCCCgCCA",
                       ".ACCCCCCCCA.",
                       "..ACCCCCCA..",
                       "...AACCAA..."]),
}

# the eyelids down (lying): the same head, only the eyes' pixels differ. The back of the head has none
SHUT = {
    "south": (10, 13, HEAD["south"][2][:5] + ["AKILIIIMMIA.", "ACIIAAMMAJA."] + HEAD["south"][2][7:]),
    "east": (10, 13, HEAD["east"][2][:5] + ["ACgCICCIIIA.", ".ACCIhIAKMA."] + HEAD["east"][2][7:]),
}

# the torso without arms, its own outline all round: y 22..28 (28 = the hem's outline)
TORSO = {
    "south": (11, 22, [".ARRKKJRA.",
                       "ARRRUUVRYA",
                       "ARRRXUURYA",
                       "AaabbbbbaA",
                       "AYRRRRRRYA",
                       ".ARRRRRYA.",
                       "..AAAAAA.."]),
    "east": (12, 22, ["..ARKKA.",
                      ".ARRRRUA",
                      "AYRRRRUA",
                      "AaabbbbA",
                      "AYRRRRRA",
                      "AYRRRRRA",
                      ".AAAAAA."]),
    "north": (11, 22, [".APKKKKPA.",
                       "ARRRRRRRRA",
                       "ARRRRRRRYA",
                       "ARRRRRRRYA",
                       "AaabbbbbaA",
                       ".AYRRRRYA.",
                       "..AAAAAA.."]),
}

# legs: y 27..31 (27 and 28 lie under the torso: they show only when it rises). Names: the poses' "legs". 12-24 (사람이 고름, 발 시안 B): small
# leather shoes straight under the legs (they were trouser-dark and splayed outward, and read as flippers); z = the far shoe facing east
_F = {  # front and back views
    "stand": (12, 27, [".AJJJJA.",
                       ".AJJJJA.",
                       ".AJJJJA.",
                       ".AnmnmA.",
                       "..AAAA.."]),
    "step_l": (12, 27, [".AJJJJA.",   # the image's left foot forward (lower), the right one lifted
                        ".AJJJJA.",
                        ".AJJnmA.",
                        ".AnmAA..",
                        "..AA...."]),
    "step_r": (12, 27, [".AJJJJA.",
                        ".AJJJJA.",
                        ".AnmJJA.",
                        "..AAnmA.",
                        "....AA.."]),
    "wide": (10, 27, ["...AJJJJA...",
                      "...AJJJJA...",
                      "..AJJAAJJA..",
                      "..AnmAAnmA..",
                      "...AA..AA..."]),
    "knees": (11, 27, ["..AJJJJA..",
                       "..AJJJJA..",
                       ".AJJJJJJA.",
                       ".AnmJJnmA.",
                       "..AAAAAA.."]),
}
_E = {
    "stand": (12, 27, ["..AJJJA.",
                       "..AJJJA.",
                       "..AJJA..",
                       "..AnmmA.",
                       "..AAAA.."]),
    "step_a": (10, 27, ["....AJJJA...",   # the near leg forward
                        "....AJJJA...",
                        "...AzAJJA...",
                        "..AzzAAnmmA.",
                        "...AA..AAA.."]),
    "step_b": (10, 27, ["....AJJJA...",   # the near leg back, its heel up
                        "....AJJJA...",
                        "...AJJAzA...",
                        "..AnmAAzzzA.",
                        "...AA..AAA.."]),
    "pass": (12, 27, ["..AJJJA.",
                      "..AJJJA.",
                      "..AJJA..",
                      "..AnmmA.",
                      "..AAAA.."]),
    "wide": (10, 27, ["....AJJJA...",
                      "....AJJJA...",
                      "...AJJAJJA..",
                      "..AnmA.AnmmA",
                      "...AA...AAA."]),
    "knees": (11, 27, ["...AJJJA..",
                       "..AJJJJA..",
                       ".AJJJJJJA.",
                       ".AmAAnmmA.",
                       "..A..AAA.."]),
}
LEGS = {"south": _F, "north": _F, "east": _E}

# arms hanging at the side: the sleeve on the torso's outline, its own outline outside, a fold between it and the tunic
_L = (10, 24, ["ARY",
               "AIA",
               "AOA",
               ".A."])
_R = (19, 24, ["YYA",
               "AIA",
               "AOA",
               ".A."])
REST_ARM = {
    "south": {"r": _L, "l": _R},
    "north": {"l": _L, "r": _R},
    "east": {"r": (13, 24, [".RRY",
                            "YRRY",
                            "AMIA",
                            "AIOA",
                            ".AA."]),
             "l": None},
}
# the same arm swinging as he walks east: behind him and before him. The sleeve and the hand are as big as the hanging arm's, so that nothing of it
# grows or shrinks on the way (12-26, the user: the hand got small half-way)
SWING_ARM = {
    "back": (10, 24, ["...ARRY",
                      ".ARRYA.",
                      "AMIA...",
                      "AIOA...",
                      ".AA...."]),
    "fore": (13, 24, [".RRYA..",
                      ".ARRYA.",
                      "..AAMIA",
                      "...AIOA",
                      "....AA."]),
}

# the watering can (copper, as its icon): from the side level and tipped (the spout to the right), from the front level and pouring.
# (x, y) = where it is held, the top of its handle.
CAN = {
    "level": ((4, 0), ["...sss......",
                       "..s...s.....",
                       ".sqpqqrs..pt",
                       "s.qpqqqr.qq.",
                       "s.qpqqqrqq..",
                       ".sqpqqrrr...",
                       "..qqqrrs...."]),
    "tip": ((4, 0), ["...sss......",
                     "..s..qp.....",
                     "..s.qpqq....",
                     "..sqpqqqr...",
                     "...qqqqrrq..",
                     "....qqrr.qq.",
                     ".....rs...qt",
                     "..........t."]),
    # seen from behind, the spout away from us and up (north); held by the handle at its left
    "away": ((1, 4), ["....tt...",
                      "....qp...",
                      "....qq...",
                      ".sssqpqs.",
                      "s.qpqqqr.",
                      "s.qpqqqrr",
                      ".sqpqqqrr",
                      "..qpqqrr.",
                      "...qrrs.."]),
}
