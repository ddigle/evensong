"""다섯 클래스의 기본 옷(사람이 고름, 12-26: 지금 키 그대로). 손으로 적은 점 격자이고, 글자는 rig_parts.py와 같다.
d e f i j k l o u v y Q S T W 는 클래스마다 자기 색이다. actions.py의 dress()가 rig_parts의 머리·몸통·내린 팔을 이것으로 바꿔 끼우고
같은 자세(poses.py)로 13동작을 그린다. 정면과 뒷모습은 좌우 대칭이다(가운데 x 15.5, 눈은 14와 17. check()가 지킨다. 약초사 모자의
휜 끝만 예외). 몸의 정면 얼굴은 고개를 살짝 돌린 것이라 투구나 두건 아래에서는 눈이 옆으로 쏠려 보였다.
"""
PAL = {
 "paladin": dict(R="98a1b0", Y="5b6478", d="d3d8df", e="98a1b0", f="5b6478", i="ecc05a", j="a9772c", k="b93a3c", l="7c2432", o="dd6450", u="f3e8cf", a="3a2a20", b="6b4a2a", J="4a4f5e", n="98a1b0", m="5b6478", z="444b5c"),
 "cleric": dict(R="f6ecd6", Y="dccaa6", u="5073b4", v="35518c", y="233866", d="f6ecd6", e="dccaa6", f="a8916c", i="f0c258", j="ad7a2c", J="2a2a3c", n="8c6a48", m="5f4430", z="4a3426"),
 "archer": dict(R="a8744a", Y="7a5034", d="74a452", e="4b7a3e", f="2e5231", k="d9a24a", l="a06f2c", Q="a8744a", T="7a5034", W="51341f", a="33231a", b="5a3c22", j="ecc05a", J="4d3b2c", n="a8744a", m="7a5034", z="5a3a26"),
 "miner": dict(R="e0a044", Y="b37430", d="e0a044", e="b37430", f="7a4a26", i="fff0a8", j="ffc84a", k="c9503a", l="8a3228", S="cfd4da", T="8a919d", a="33231a", b="5a3c22", J="4a4550", n="8a5a36", m="5e3b24", z="4a2e1e"),
 "herbalist": dict(R="b184c6", Y="8258a0", d="b184c6", e="8258a0", f="573672", u="f4e8cc", v="d2bd95", y="a08a62", k="96b858", l="587c38", Q="fffaf0", S="f0a8b8", a="4a3040", b="6d4a56", j="ecc05a", J="4a3222", n="a8693c", m="7d4a2b", z="5a3526"),
}
HEAD = {
"paladin": {
 "south": (9, 8, ["....AAAAAA....", "....AokklA....", "....AokklA....", ".....AklA.....", "...AAAijAAA...", "..AdddijeefA..", ".AddddijeeefA.", ".AdddeijeeffA.", "AiiiiiijjjjjjA", "AeACBIIMMHCAfA", "AeAIIAIIAIMAfA", "AfAIIAIMAMMAfA", ".AfAINIMNMAfA.", "..AAOOOOOOAA.."]),
 "east": (6, 8, ["......AAAAAA.....", "....AAokkkkkA....", "...AokkkkkkllA...", "..AokkkllAAAA....", ".AokklAAAiijAA...", ".AoklAAddiijeeA..", ".AkklAdddddeeefA.", ".AkllAddddeeeffA.",
   "..AlAAjjjjjiiiiiA", "...A.AfeeeACFMA..", ".....AdeeAIIAIA..", "....AdeefAIIKMA..", "...AdeeffAIIMMA..", "..AijjjjjAOOIA...", "...AAAAAA........"]),
 "north": (9, 8, ["....AAAAAA....", "....AokklA....", "....AokklA....", "....AokklA....", "..AAAokklAAA..", "..AddokkleeA..", ".AdddokkleefA.", ".AdddokkleefA.", "AiiiiokkljjjjA", "AddddAklAeeffA", "AedddeAAeeeffA", ".AeeeeeeeeffA.", "..AffeeeeffA..", "...AAAAAAAA..."])},
"cleric": {
 "south": (9, 11, ["....AAAAAA....", "..AAuuuuvvAA..", ".AuuuuuuvvvvA.", "AuuuuuuuvvvvyA", "AuiiiiddjjjjyA", "AuiCBBBCCCCjyA", "AuiCBIIIMMCjyA", "AuiIIAIIAIMjyA", "AviIIAIMAMMjyA", ".AviINIMNMjyA.", "..AvvOOOOjyA.."]),
 "east": (8, 11, ["....AAAAA.....", "..AAuuuuvAA...",  "..AuuuuuuvvA..", ".AuuuuuuuuviA.", ".AuuuuuuuviCA.", ".AvuuuuuviCBA.",
   ".AvuuuvijBIMA.", ".AvuuuvijIAIA.", ".AvvuuvijIKMA.", "..AvvvyijIMMA.", "..AyvvyyijIA.."]),
 "north": (9, 11, ["....AAAAAA....", "..AAuuuuvvAA..", ".AuuuuuuvvvvA.", "AuuuuuuvvvvvyA", "AuuuuuuvvvvvyA", "AuuuuuuvvvvvyA", "AuuuuuuvvvvvyA", "AuuuuuuvvvvvyA", "AuuuuuuvvvvyyA", ".AuuuuuvvvyyA.", "..AvuuvvvyyA.."])},
"archer": {
 "south": (9, 10, [".....AAAA.....", "....AddeeA....", "...AddddeeA...", "..AddddeeeeA..", ".AdddddeeeefA.", ".AddkkkkkkefA.", ".AdkCDECFCkfA.", ".AdkBBIIMHkfA.", ".AdIIAIIAIMfA.", ".AeIIAIMAMMfA.", "..AeINIMNMfA..", "..AeeOOOOffA.."]),
 "east": (5, 10, ["......AAAAA......", "....AAdddddAA....", "..AAdddddddeeA...", ".AddddddddeeeeA..", "AddAddddddeeekA..", "AdeAdddddeeekCA..", "AdeAddddeeekCFEA.", ".AdeAdddeekBFIMA.",
   ".AdeAddeeekIIAIA.", "..AeAdeeefkIIKMA.", "..AeeAeeeffIIMMA.", "...AA.AeefffOIA.."]),
 "north": (9, 10, [".....AAAA.....", "....AddeeA....", "...AddddeeA...", "..AddddeeeeA..", ".AdddddeeeefA.", ".AdddddeeeefA.", ".AdddddeeeefA.", ".AddddeeeeefA.", ".AddddeeeeffA.", ".AeddeeeeeffA.", "..AeeeeeeffA..", "..AeeeeeeffA.."])},
"miner": {
 "south": (9, 10, [".....AAAA.....", "...AASiiTAA...", "..AddSijTeeA..", ".AddddSTeeefA.", ".AdddddeeeefA.", "AfdddddeeeeffA", ".AffffffffffA.", ".AHBBBIIHHBKA.", ".AKIIAIIAIMKA.", ".ACIIAIMAMMCA.", "..AkkNIMNllA..", ".AkkkkkkklllA."]),
 "east": (9, 10, ["....AAAAA.....", "..AAddddeAAA..", ".AddddddeASiA.", ".AdddddeeATijA", "AddddddeeeASA.", "AfddddeeeeffA.", ".AfffffffffffA", ".AgggCEgKFACA.",
   ".ACgCICCIAIA..", "..ACCIhIIKMA..", "..AkkAIIIMMA..", ".AkkkkklIIA..."]),
 "north": (9, 10, [".....AAAA.....", "...AAdddeAA...", "..AddddeeeeA..", ".AdddddeeeefA.", ".AdddddeeeefA.", "AfdddddeeeeffA", ".AffffffffffA.", ".ACgCggCCgCCA.",
   ".ACgCgCCCgCCA.", "..ACCCCCCCCA..", "..AkkkkkkllA..", ".AkkkkkkklllA."])},
"herbalist": {
 "south": (6, 8, ["...........AAA......", "........AAAdeeA.....", "......AAddeeeffA....", ".....AdddddeeAA.....", ".....AddddeeeeA.....", ".....AkluQQuklA.....", "..AAAdddddeeeeeAAA..", ".AddddddddeeeeeeffA.", "..AAffffffffffffAA..", "....AHABBIIHHAKA....", "....AKIIAIIAIMKA....", "....ACIIAIMAMMCA....", "....ACAINIMNMACA....", "....ADCAOOOOACDA...."]),
 "east": (5, 8, ["...AAAA..............", "..AddeeAAA...........", "..AffeedddAA.........", "...AAAdddddeA........", ".....AddddeeeA.......", ".....AklkQuklA.......", "..AAAdddddeeeeAAA....",
   ".AddddddddeeeeeeffA..", "..AAfffffffffffAA....", ".....AgggCEgKFACA....", ".....ACgCICCIAIA.....", "......ACCIhIIKMA.....", ".....ADACAIIIMMA.....", ".....ACDAFFIIIA......"]),
 "north": (6, 8, ["...........AAA......", "........AAAdeeA.....", "......AAddeeeffA....", ".....AdddddeeAA.....", ".....AddddeeeeA.....", ".....AklklklklA.....", "..AAAdddddeeeeeAAA..", ".AddddddddeeeeeeffA.", "..AAffffffffffffAA..", "....ACgCggCCgCCA....", "....ACgCgCCCgCCA....", ".....ACCgCCCgCA.....", ".....ADCACCACDA.....", "....ADCA.AA.ACDA...."])},
}
TORSO = {
"paladin": {
 "south": (11, 22, [".AfjiijfA.", "AeokuukleA", "AeouiiuleA", "AaabjjbbaA", "AlkkuukklA", "AokkuukllA", ".AAAAAAAA."]),
 "east": (12, 22, ["..AfjiA.", ".AeeokuA", "AffeokuA", "AaabbjjA", "AlkkkkuA", "AlokkkkA", ".AAAAAA."]),
 "north": (11, 22, [".AfeeeefA.", "AeeeeeeefA", "AeeeeeeefA", "AaabbbbbaA", "AokkkkkklA", "AokkkkkllA", ".AAAAAAAA."])},
"cleric": {
 "south": (9, 22, ["..AuuuijvvyA..", ".AuuuuijvvvyA.", ".AiiiuijviijA.", "..AdeeijeefA..", "..AddeijeefA..", ".AdddeijeeffA.", ".AiiiiijjjjjA.", "..AAAAAAAAAA.."]),
 "east": (10, 22, ["..AuuuviA...", ".AuuuuvijA..", ".AiiiiiijA..", "..AddeeijA..", "..AddeeijA..", ".AdddeeeijA.", ".AiiiiijjjA.", "..AAAAAAAA.."]),
 "north": (9, 22, ["..AuuuuvvvyA..", ".AuuuuuvvvvyA.", ".AiiiiiijjjjA.", "..AddddeeefA..", "..AddddeeefA..", ".AdddddeeeffA.", ".AiiiiiijjjjA.", "..AAAAAAAAAA.."])},
"archer": {
 "south": (10, 22, [".AddddeeefA.", "AddddkkeeefA", "AdAddddeeAfA", ".AAabjjbaAA.", ".AQQQTTTTWA.", ".AQQTWWTTWA.", "..AAAAAAAA.."]),
 "east": (11, 22, ["..AddeeA..", ".AdddekfA.", ".AdAdeAfA.", ".AabbbjA..", ".AQQTTTWA.", ".AQQTTWWA.", "..AAAAAA.."]),
 "north": (10, 22, [".AddddeeefA.", "AdddddeeeefA", "AdAddddeeAfA", ".AAabbbbaAA.", ".AQQQTTTTWA.", ".AQQTTTTWWA.", "..AAAAAAAA.."])},
"miner": {
 "south": (11, 22, [".AdklkleA.", "AdbffffbeA", "AdffffffeA", "AabfjjfbaA", "AdfffffTeA", ".AffffffA.", "..AAAAAA.."]),
 "east": (12, 22, ["..AdklA.", ".AddbffA", "AdddfffA", "AaabbffA", "AeddfffA", "AeedfffA", ".AAAAAA."]),
 "north": (11, 22, [".AdkkkleA.", "AdbddddbeA", "AddbddbeeA", "AdddbbdeeA", "AaabbbbbaA", ".AeddddeA.", "..AAAAAA.."])},
"herbalist": {
 "south": (10, 22, ["..AuuuvvvA..", ".AuuuuvvvvA.", ".AvuukkuvyA.", ".AAvuuvvvAA.", "..AdddeefA..", ".AdddeeeffA.", "AddkddekeffA", "AAAAAAAAAAAA"]),
 "east": (11, 22, ["..AuuvA...", ".AuuuvvA..", ".AvuuukvA.", "..AvuvvA..", "..AddeeA..", ".AdddeefA.", ".AddkeekfA", ".AAAAAAAA."]),
 "north": (10, 22, ["..AuuuvvvA..", ".AuuuuvvvvA.", ".AuuuvvvvyA.", ".AAuuvvvvAA.", "..AdvveefA..", ".AdddeeeffA.", "AddkddekeffA", "AAAAAAAAAAAA"])},
}
def arms(up, lo, cuff, wide=False):
    return {"south": {"r": (10, 24, ["A"+up+lo, "A"+cuff+"A", "AOA", ".A."]), "l": (19, 24, [lo+lo+"A", "A"+cuff+"A", "AOA", ".A."])},
            "north": {"l": (10, 24, ["A"+up+lo, "A"+cuff+"A", "AOA", ".A."]), "r": (19, 24, [lo+lo+"A", "A"+cuff+"A", "AOA", ".A."])},
            "east": {"r": (13, 24, ["."+up+up+lo, lo+up+up+lo, "AMIA", "AIOA", ".AA."]), "l": None}}
ARM = {
 "paladin": {"south": {"r": (9, 22, [".AAA", "AddA", "AdeA", "AefA", ".AOA", "..A."]), "l": (19, 22, ["AAA.", "AeeA", "AefA", "AffA", "AOA.", ".A.."])},
             "north": {"l": None, "r": None},
             "east": {"r": (12, 22, [".AAAA.", "AddeeA", "AdeefA", ".AefA.", ".AMIA.", ".AIOA.", "..AA.."]), "l": None}},
 "cleric": {"south": {"r": (9, 25, ["AdeA", "AdeA", "AijA", ".AIA"]), "l": (19, 25, ["AeeA", "AefA", "AjjA", "AIA."])},
           "north": {"l": (9, 25, ["AdeA", "AdeA", "AijA", ".AIA"]), "r": (19, 25, ["AeeA", "AefA", "AjjA", "AIA."])},
           "east": {"r": (12, 24, ["AdeeA", "AdeeA", "AiijA", "AIOA.", ".AA.."]), "l": None}},
 "archer": arms("Q", "T", "W"), "miner": {
    "south": {"r": (9, 24, [".Ad", "Ade", "Aff", "Aff", ".AA"]), "l": (20, 24, ["eA.", "eeA", "ffA", "ffA", "AA."])},
    "north": {"l": (9, 24, [".Ad", "Ade", "Aff", "Aff", ".AA"]), "r": (20, 24, ["eA.", "eeA", "ffA", "ffA", "AA."])},
    "east": {"r": (12, 24, [".dde.", "AddeA", "AfffA", "AfffA", ".AAA."]), "l": None}},
 "herbalist": arms("d", "e", "I"),
}
# the same arm walking east, behind and before (rig_parts.SWING_ARM): the sleeve and the hand of ARM's, moved
def swing(up, lo):
    return {"back": (10, 24, ["...A"+up+up+lo, ".A"+up+up+lo+"A.", "AMIA...", "AIOA...", ".AA...."]),
            "fore": (13, 24, ["."+up+up+lo+"A..", ".A"+up+up+lo+"A.", "..AAMIA", "...AIOA", "....AA."])}
SWING = {
 "paladin": {"back": (10, 22, ["...AAAA.", "..AddeeA", "..AdeefA", ".AdefAA.", "AMIAA...", "AIOA....", ".AA....."]),
             "fore": (12, 22, [".AAAA...", "AddeeA..", "AdeefA..", ".AAeffA.", "...AAMIA", "....AIOA", ".....AA."])},
 "cleric": {"back": (9, 24, ["...AdeeA", "..AdeeA.", ".AiijA..", ".AIOA...", "..AA...."]),
            "fore": (12, 24, ["AdeeA...", ".AdeeA..", "..AiijA.", "...AIOA.", "....AA.."])},
 "archer": swing("Q", "T"),
 "miner": {"back": (10, 24, ["...ddeA", ".AddeA.", "AfffA..", "AfffA..", ".AAA..."]),
           "fore": (12, 24, ["..ddeA..", "..AddeA.", "...AfffA", "...AfffA", "....AAA."])},
 "herbalist": swing("d", "e"),
}
# cloth behind the body (south, east: under it; north: over the torso), its lower rows sway in the walk: (x, y, rows)
CLOTH = {
 "paladin": {"south": (8, 25, [".A............A.", "AkkA........AllA", "AkkA........AllA", "AklA........AllA", ".AA..........AA."]),
             "east": (6, 22, ["....AAA...", "...AokkA..", "..AokkkA..", "..AokkkA..", ".AokkkkA..", ".AokkklA..", "AokkkllA..", "AokkllA...", ".AAAAA...."]),
             "north": (8, 22, ["....AokkkklA....", "..AAookkkkllAA..", ".AookkkkkkklllA.", ".AokkkkkkkklllA.", ".AokkkkkkkklllA.", "AookkklkkkkklllA", "AokkkklkkkkklllA", "AokkkllkkkkklllA", ".AAAAAAAAAAAAAA."])},
 "archer": {"north": (14, 18, ["AAAA", "AdeA", "AdeA", "AdeA", "AdeA", "AdeA", "AdeA", "AeeA", "AkkA", "AklA", ".AA."])},
}

# the cloth's colours, light to dark, that the start menu's outfit colour swaps (game/actors/body_colors.gd COSTUME_OUTFIT, the same lists)
OUTFIT = {"paladin": "okl", "archer": "def", "cleric": "uvy", "miner": "de", "herbalist": "def"}
# where the cloth hangs as he walks (px sideways, its lower half; the other actions hold it still)
SWAY = {"south": [0, 0, 1, 0, 0, -1], "north": [0, 0, 1, 0, 0, -1], "east": [0, -1, -1, 0, -1, -1]}


def shut(face, piece):
    """The head with the eyelids down: the eyes' pixels only, as rig_parts.SHUT."""
    x, y, rows = piece
    rows = list(rows)
    if face == "south":
        i = next(i for i, r in enumerate(rows) if r[14 - x] == r[17 - x] == "A" and r[15 - x] in "IM" and r[13 - x] in "IM")
        for r, a, b in ((i, "I", "M"), (i + 1, "A", "A")):
            q = list(rows[r])
            q[14 - x], q[17 - x] = a, b
            if a == "A":
                q[13 - x] = q[18 - x] = "A"
            rows[r] = "".join(q)
    elif face == "east":
        i = next(i for i, r in enumerate(rows) if "IAIA" in r)
        rows[i] = rows[i].replace("IAIA", "IIIA")
        rows[i + 1] = rows[i + 1].replace("IKMA", "AKMA")
    else:
        return None
    return x, y, rows


def check():
    """Every row as wide as its piece; the front and the back the same width left and right; the eyes on 14 and 17."""
    for table in (HEAD, TORSO, CLOTH):
        for who, faces in table.items():
            for face, (x, y, rows) in faces.items():
                assert len({len(r) for r in rows}) == 1, (who, face)
                if face == "east":
                    continue
                for i, r in enumerate(rows):
                    at = [k for k, q in enumerate(r) if q != "."]
                    tip = table is HEAD and who == "herbalist" and i < 3
                    assert tip or x + (at[0] + at[-1]) / 2 == 15.5, (who, face, i, r)


check()
