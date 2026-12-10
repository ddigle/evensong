"""The build pieces' item icons (16x16, 1 px clear around), drawn small in the pieces' own colours so the thing in the hotbar is the thing that
goes down: icon_<id>_f01.png, which assets/concept/05-ui/fable-icons/src/build.py takes as they are ("piece")."""
from PIL import Image
from kit import OUTL, ST, WD, rgb, save, solid

COL = {"O": OUTL, "L": ST[5], "T": rgb("b6987b"), "M": ST[4], "N": ST[3], "G": ST[2], "D": ST[1], "a": WD[0], "b": WD[1], "c": WD[2], "d": WD[3],
       "e": WD[4], "y": rgb("f5d972"), "g": rgb("f6c567"), "o": rgb("e99e4d"), "i": rgb("77706c"), "j": rgb("534445"), "h": rgb("9c948c")}
ICONS = {
    # the light top over the darker courses, the plinth under its ledge
    "stone_wall": """
................
.OOOOOOOOOOOOOO.
.OLLLLLMLLLLLLO.
.OLTTTTMLTTTTTO.
.OTTTTTMTTTTTMO.
.OLLLLLLLLLLLLO.
.ODDDDDDDDDDDDO.
.OMMNDLLMMDMMNO.
.ONNGDMNNGDNNGO.
.ODDDDDDDDDDDDO.
.OLMDMMNNDLLMMO.
.ONGDNNGGDMNNGO.
.OLLLLLLLLLLLLO.
.OGGGGDGGGGDGGO.
.OOOOOOOOOOOOOO.
................
""",
    # the plank leaf under the stone arch
    "door": """
................
...OOOOOOOOOO...
..OMLLLMMLLLMO..
.OMLLOOOOOOLLMO.
.OLLOabbabbOLLO.
.OMOabccbccbOMO.
.OGObcdbcdcbOGO.
.OLOiiiiiiijOLO.
.OLObcdbcdcbOLO.
.OMObcdbccLbOMO.
.OGObcdbcdcbOGO.
.OLOiiiiiiijOLO.
.OLObcdbcdcbOLO.
.OMObcdbccbbOMO.
.OOOOOOOOOOOOOO.
................
""",
    # four flags of different size
    "stone_floor": """
................
.OOOOOOOOOOOOOO.
.OMMMMMMDMMMMMO.
.OMNNNNNDMNNNGO.
.OMNGNNNDMNNGGO.
.OMNNNNNDDDDDDO.
.OMNNNNGDMMMMMO.
.ONNNGGGDMNNNNO.
.ODDDDDDDMNNGNO.
.OMMMMMDMMNNNNO.
.OMNNNNDMNNNNNO.
.OMNGNNDMNNNNGO.
.OMNNNNDMNNNGGO.
.ONNNGGDNNGGGGO.
.OOOOOOOOOOOOOO.
................
""",
    # the post with its lamp on top and its stone foot, cut short
    "lantern": """
......OOOO......
.....OihhiO.....
....OjjiijjO....
...OiihhhiijO...
...OOOOOOOOOO...
....OoyyyyoO....
....OgyyyygO....
....OgyyyygO....
....OogyygoO....
....OOjiijOO....
......OecO......
......OecO......
......OdbO......
.....OLMNGO.....
....OLMNNGDO....
....OOOOOOOO....
""",
}


def icons():
    for name, art in ICONS.items():
        rows = art.strip().split("\n")
        assert len(rows) == 16 and all(len(r) == 16 for r in rows), (name, len(rows), [len(r) for r in rows])
        im = Image.new("RGBA", (16, 16))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != ".":
                    im.putpixel((x, y), solid(COL[ch]))
        save(im, f"icon_{name}_f01.png")
