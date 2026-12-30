"""새 화풍 생물 다섯 f02의 손그림 조각(글자 격자)과 색. src/f02/의 PixelLab 회전 그림(색을 정해 준 것, id는 ../prompts.md)을 본으로
크기를 줄이고 잡티 없이 옮겨 적었다. build_f02.py가 이 조각을 정수 px로만 옮겨 서기·걷기·달리기를 만든다.

격자의 첫 글자가 (0, 0)이고 "."은 빈 칸. half()는 왼쪽 절반만 적고 거울로 나머지를 채운다(가운데 축은 절반의 오른쪽 끝).
"""

# ---- colours (one ramp per kind: the value and the hue tell them apart at dusk; O is the village's outline)
PAL = {
    # pale sandy fawn, the lightest of the small ones
    "hare": {"O": "#19100f", "k": "#3f221f", "u": "#8a6a4c", "t": "#a8845c", "b": "#cca87c", "l": "#e4cb9f", "C": "#f7efdc", "p": "#d48f81"},
    # chestnut, cream underneath, spots
    "deer": {"O": "#19100f", "k": "#3f221f", "u": "#6b3f2a", "b": "#8f552f", "m": "#b87540", "l": "#d79a5c", "c": "#efdcb8", "C": "#f7efdc"},
    # deep russet (dark at dusk) and the lamp (Y L I y: drawn unshaded, used nowhere else on it)
    "lamp_fox": {"O": "#19100f", "k": "#3f221f", "r": "#6e2419", "R": "#9c3518", "f": "#c9501f", "F": "#e8853a", "c": "#f0d9b7",
                 "y": "#f2a033", "Y": "#ffc94d", "L": "#ffe08a", "I": "#fff6cf"},
    # silver, an ivory ruff, antlers of pale gold (G g d: unshaded)
    "silver_stag": {"O": "#19100f", "k": "#3f221f", "S": "#6e7080", "s": "#a4a9b4", "w": "#d0d4da", "W": "#eef1f2", "i": "#efe8d6",
                    "j": "#d2c4a4", "D": "#55505f", "d": "#b0762c", "g": "#f2b94a", "G": "#ffe08a"},
    # ash and soot, amber eyes (Y y: unshaded)
    "ash_owl": {"O": "#19100f", "n": "#2e2834", "d": "#4a4250", "m": "#6e6670", "l": "#958e8c", "p": "#c4bcac", "Y": "#ffe08a", "y": "#f2a033",
                "z": "#a8702a", "a": "#d8953a"},
}
COAT = {"fawn": "deer"}  # whose colours it has
# the letters that glow (the _glow sheets): only these pixels, and a soft halo of the kind's halo colour round them
GLOW = {"lamp_fox": "yYLI", "silver_stag": "Gg", "ash_owl": "Yy"}


def grid(text, x0=0, y0=0):
    rows = [r for r in text.strip("\n").split("\n")]
    return {(x0 + x, y0 + y): c for y, r in enumerate(rows) for x, c in enumerate(r.strip() if "." in r else r) if c not in ". "}


def half(text, x0=0, y0=0):
    rows = [r.strip() for r in text.strip("\n").split("\n")]
    return grid("\n".join(r + r[::-1] for r in rows), x0, y0)


# ==================================================================== the silver stag (30 px tall, cell 32 x 36)
STAG_S_HEAD = half("""
..OOO....
.OGGO.OO.
.OGO.OGGO
OGGO.OGO.
OGgO.OGO.
OgGOOGgO.
OgGGGgO..
.OgGgO...
..OggGO..
...OgGOOO
.OO.OdOwW
OssOOwWWW
.OwsOWWWW
..OOOwOWW
.....OWWW
.....OswW
......OsO
""")
STAG_S_BODY = half("""
......OOO
.....OiiO
....Oiiii
...OwWiii
...OwWWij
...OwwWWi
...OswwWW
...OssssS
....OSSSS
""")
STAG_N_HEAD = half("""
..OOO....
.OGGO.OO.
.OGO.OGGO
OGGO.OGO.
OGgO.OGO.
OgGOOGgO.
OgGGGgO..
.OgGgO...
..OggGO..
...OgGOOO
.OO.OdOwW
OsSOOwWWW
.OssOwWWW
..OOOwWWW
.....OwWW
.....OsWW
.....OswW
""")
STAG_N_BODY = half("""
.....OswW
....OswWW
...OwWWWW
...OwWWWw
...OwWwwW
...OwwwOW
...OswsOW
...OsssSO
....OSSSO
""")
STAG_E_HEAD = grid("""
...OO...OO.......
..OGGO.OGGO.OO...
..OGO..OGO.OGGO..
.OGGO.OGGO.OGO...
.OGgO.OGgOOGGO...
.OgGgOOgGOOGO....
..OgGGGgOOGgO....
...OOgGgGGgO.....
.....OOgGgO......
......OOgGO......
.....OOOOdGOO....
....OsWsOwWWwO...
.....OOswWWWWWO..
......OswWOWWWwO.
......OiwWWWWWsO.
.....OiijwWwsOO..
.....OiiijwwO....
""")
STAG_E_BODY = grid("""
..OO.OOOOOOOOiiijwwO.
.OWwOwWWWWWWWwiiiijO.
.OwWOWWWWWWWWWwiiiiO.
..OOwWWWWWWWWWwwiijO.
...OwwwWWWWWwwwwwiO..
...OsswwwssssswwwsO..
...OSsssSSSSSSsssO...
....OSssOOOOOOssSO...
""")

# ==================================================================== the deer (23 px tall, cell 32 x 24)
DEER_S_HEAD = half("""
OOO....
OmcOO..
.OccmOO
..OOmmm
..Ommmm
..OmOmm
..OOmml
...OmlO
....OcC
""")
DEER_S_BODY = half("""
....OOc
...Omcc
..OmmcC
..OmmcC
..ObmcC
..ObbcC
..Obbcc
...Obbb
""")
DEER_N_HEAD = half("""
OOO....
ObmOO..
.ObmbOO
..OOmmm
...Ommm
...Ommm
...Obmm
....Obm
....Obm
""")
DEER_N_BODY = half("""
....Obm
...Ommm
..Ommmm
..OmlmC
..Ommmm
..ObmcC
..ObcCb
..ObbCb
...ObbO
""")
DEER_E_HEAD = grid("""
.OO.......
OmcO..OO..
OmcO.OmO..
OmccOmmO..
.OmmmmmmO.
.OmmmOmmmO
.OmmmmmmmO
.OmmmmmccO
OmmlccOOO.
OmmlcO....
""")
DEER_E_BODY = grid("""
..O.........OmmlcO
.OCOOOOOOOOOmmmlcO
OCCOmlmmmlmmmmmlcO
OcCOmmmlmmmlmmmlO.
.OObmmmmmmmmmmmmO.
..ObbmmmmmmmmmmmO.
..ObbbmmmmmmmmbO..
...ObbbccccccbbO..
...ObbOOOOOOObbO..
""")
# grazing: the body without the raised neck, and the neck and head down to the grass
DEER_E_LOW = grid("""
..O...............
.OCOOOOOOOOOOOOO..
OCCOmlmmmlmmmmmmO.
OcCOmmmlmmmlmmmmmO
.OObmmmmmmmmmmmmmO
..ObbmmmmmmmmmmmmO
..ObbbmmmmmmmmbcO.
...ObbbccccccbbO..
...ObbOOOOOOObbO..
""")
DEER_E_GRAZE = grid("""
.OOO........
.mmmOO......
.mmmmmO.....
.lmmmmmO....
..cllmmmO...
..OcclmmO.OO
...OOclmmOmO
.....OcmmmcO
......OmmmmO
......OmOmmO
......OmmmO.
......OcmO..
.......OO...
""")
DEER_F_HUMP = half("""
....OOO
...Obmm
..Obmmm
..Omlmm
..Ommmm
..Obmlm
..Obbmm
..Obbbb
..Obbbb
..Obbbb
""")
DEER_S_DOWN = half("""
....uuu
OOO.Omm
OmccOmm
.OOOmmm
...OmOm
...Ommm
....Oml
....OlO
.....Oc
""")
# from behind a lowered head would be hidden by the rump: it flicks an ear, then turns its head and looks about, chewing
DEER_N_FLICK = grid("""
...........OOO
OOOOO....OObmO
ObmmbOOOObmbO.
.OOOmmmmmmOO..
...OmmmmmmO...
...OmmmmmmO...
...ObmmmmbO...
....ObmmbO....
....ObmmbO....
""")
DEER_N_TURN = grid("""
.OO.......
OmcO..OO..
OmcO.OmO..
OmccOmmO..
.OmmmmmmO.
.OmmmOmmmO
.OmmmmmmmO
.ObmmmmccO
.ObmmbOOO.
""")
DEER_N_TURN_EAR = grid("""
..........
OOO...OO..
OmmOOOmO..
.OmcOmmO..
..OmmmmmO.
.OmmmOmmmO
.OmmmmmmmO
.ObmmmmccO
.ObmmbOOO.
""")

# ==================================================================== the fawn (14 px tall, the deer's cell and colours: a head as big as its body, white spots)
FAWN_S_HEAD = half("""
.OO....
OmcOOOO
.Occmmm
..OmOmm
..OmOmm
...Omml
....OcO
....OcC
""")
FAWN_S_BODY = half("""
...OmcC
...OCmC
...OmmC
...Obbc
""")
# its head down, seen from before: the spotted back over it
FAWN_S_GRAZE = half("""
.....OO
...OOmC
...OCmm
.OOmmmC
OmcObbb
.Occmmm
..OmOmm
..OmOmm
...Omml
....OcO
....OcC
""")
FAWN_N_HEAD = half("""
.OO....
ObmOOOO
.Obbmmm
...Ommm
...Obmm
....Obb
""")
FAWN_N_BODY = half("""
....Omm
...OmCm
...OCmm
...OmmC
...ObCC
...ObbC
""")
FAWN_N_TURN = grid("""
.OO.....
OmcO.OO.
OmccOmO.
.OmmmmO.
.OmmOmmO
.OmmOmmk
.ObmmccO
""")
FAWN_E_HEAD = grid("""
.OO.....
OmcO.OO.
OmccOmO.
.OmmmmO.
.OmmOmmO
.OmmOmmk
.OmmmccO
..OccOO.
""")
FAWN_E_BODY = grid("""
.OO.........
OCCOOOOOOmm.
OCCmCmmCmmmc
.OOmmCmmCmmc
..ObmmmmmmcO
..ObbcccbbO.
""")
FAWN_E_LOW = grid("""
.OO.........
OCCOOOOOOOO.
OCCmCmmCmmmO
.OOmmCmmCmmm
..ObmmmmmmmO
..ObbcccbbO.
""")

FAWN_E_GRAZE = grid("""
.OOO.......
.mmmO......
.CmmOO.....
.mmOmcO.OO.
.mmOmccOmO.
.cmmmmmmmO.
..cmmmmOmmO
...cmmmOmmk
....OmmmccO
.....OccOO.
""")

# ==================================================================== the lamp fox (20 px to the lamp's top, 15 to the ears; cell 40 x 24)
FOX_LAMP = grid("""
..OOOO..
.OYLLYO.
OYLIILYO
OYLIILYO
OyYLLYyO
.OyYYyO.
..OOOO..
""")
FOX_E_HEAD = grid("""
.OO..OO....
OkkOOkO....
OfkfOfO....
OfffffO....
OFfffffO...
OFffOfffOO.
OFffffffccO
.OffcccccOO
.OfcccccO..
..OccOOO...
""")
FOX_E_TAIL = grid("""
OFfRO....
OFfRO....
OFffRO...
OfffRO...
.OfffRO..
.OffffROO
..OffffRf
..ORffffR
...ORRRRR
....OOOOO
""")
FOX_E_BODY = grid("""
....OOOOOffffO.
.OOOFffffffffcO
OFfffffffffffcO
OffffffffffffcO
ORffffffffffRcO
.ORRRfffffRRRO.
..ORROOOOOORRO.
""")
FOX_S_HEAD = half("""
.OO..
OkkO.
OfkOO
Offff
OFfff
OfOff
OcccF
.OccO
..Occ
...OO
""")
FOX_S_BODY = half("""
..OOO
.OfOc
.Offc
.Offc
.ORfc
.ORRc
""")
FOX_S_TAIL = grid("""
...OFfRO
...OFfRO
..OFffRO
..OfffRO
.OfffRO.
.OffRRO.
OffRRO..
OfRRO...
ORRO....
""")
FOX_N_HEAD = half("""
.OO..
OkkO.
OfkOO
Offff
OFfff
Offff
ORfff
.ORff
...RR
""")
FOX_N_BODY = half("""
..OfF
.OfFf
.Offf
.Offf
.ORff
.ORRf
.ORRR
""")
FOX_N_TAIL = grid("""
ORfFO....
ORfFO....
ORffFO...
ORfffO...
.ORfffO..
.ORffffO.
..ORfffFO
..OORfffO
....ORRRO
.....OOO.
""")

# ==================================================================== the hare (14 px tall, cell 24 x 16)
HARE_E_HEAD = grid("""
OOO.....
OkuO....
.OubO...
.OpbO...
..OpbO..
..OubOO.
.OObbbbO
tbbbbObO
tbbbbblp
tbbbllO.
.bbllO..
""")
HARE_E_BODY = grid("""
....OOOOO...
..OObbbbbOO.
.Obbllbbbbbb
.Obllllbbbbb
Obbllllbbbbb
ObbbllbbbbbC
OtbbbbtbbblC
.OttbbttblO.
""")
HARE_TAIL = grid("""
.OO
OCC
OCC
.OO
""")
HARE_S_HEAD = half("""
OOO..
OubO.
OpbO.
OpbO.
ObbOO
Obbbb
ObOlb
ObOlb
OblCk
.OllC
""")
HARE_S_BODY = half("""
..ObCC
.OtblC
OtObCC
OtObCC
OttOlC
""")
HARE_N_HEAD = half("""
OOO..
OkuO.
OubO.
OubO.
.ObOO
.Obbb
.Obbb
.Obbb
.Otbb
""")
HARE_N_BODY = half("""
..Obbb
.Obbbl
Obbbll
ObbtCC
OtbtCC
OttttC
""")

# ==================================================================== the ash owl (14 px tall, 16 in its hop, cell 24 x 20)
OWL_S_BODY = half("""
.OO...
.OdO..
.OmdOO
.Olmmd
Olppld
OpyYpl
OpyOpz
Omlppz
.Olllm
.Olmll
.Omlll
..Omml
...OOO
""")
OWL_S_WING = grid("""
.O
Od
Od
On
On
.O
""")
OWL_N_BODY = half("""
.OO...
.OdO..
.OmdOO
.Ommmm
Olmmmm
Ommlmm
Ommmml
Omlmmm
.Ommlm
.Odmml
.Odmmm
..Oddm
...Odd
""")
# what still smoulders in the ash of its back (and one on the wing)
OWL_N_EMBERS = {(8, 6): "y", (7, 7): "Y", (7, 8): "y", (4, 10): "y"}
OWL_E_BODY = grid("""
......OO.OO...
.....OdO.OdO..
.....OmdOmdO..
...OOmmmmmlO..
..OmmmmmlppplO
..OmmmmlpyYppO
..OmmmmlpyOpzO
.OmmmmmllppzO.
.OmmmmmmlllO..
..OmmmmllmlO..
..OdmmmmllO...
...OddmmlO....
....OOOOO.....
""")
OWL_E_TAIL = grid("""
..OO
.Odd
Ondd
OnnO
.OO.
""")
OWL_E_WING = grid("""
..OOOO.
.OdddmO
OddddmO
Odnyddo
OnddnO.
OnnnO..
.OOO...
""".replace("o", "O"))
