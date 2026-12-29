#!/usr/bin/env python3
"""The iron and the silver hat's icons (hat_t1, hat_t2; docs/design/gear.md 10), drawn by hand: no generation.
Run: python3 assets/concept/05-ui/fable-icons/src/hats.py [--copy], then Godot --import.
16x16 with an empty edge of 1px, in the metals of armor_t1 and armor_t2. The two part by shape: a round one with a ridge, gold rivets and
a straight brim, a pointed one with a brim whose ends turn up. The element's stone lies on x 12-15, y 8-12 and the durability on y 13-14."""
import shutil
import sys

from slots import GAME, OUT, S, png

HATS = {
    "hat_t1": ({"k": "1a1319", "W": "e6e5e0", "w": "b7b9ba", "l": "989a96", "m": "6f7171", "d": "514d49", "n": "322d2d", "y": "f6bd13", "g": "d09902"}, """
................
.......kk.......
.....kkWdkk.....
...kkwwWdmmkk...
...kwwlWdmmdk...
..kwwllWdmmddk..
..kwlllWdmmddk..
..kylnylngmngk..
..kwwlllmmmddk..
.kwwlllllmmmddk.
.kkknnnnnnnnkkk.
...kkkkkkkkkk...
................
................
................
................"""),
    "hat_t2": ({"k": "0b050e", "W": "f2fbfe", "w": "e6e5f4", "s": "cddbea", "a": "a7b6d1", "m": "8792b4", "d": "505d7c", "Y": "f4d720", "y": "d09902", "o": "914207"}, """
................
.......kk.......
......kWak......
.....kkWakk.....
....kwsWamdk....
...kwwsWammdk...
...kwssWammdk...
.kkkwssWammdkkk.
.kWkwsoYyomdkak.
.kswkkoYyokkadk.
..kswwssaammdk..
...kksssaamkk...
.....kkkkkk.....
................
................
................"""),
}


def grid(name: str, pal: dict[str, str], text: str) -> list[str]:
    rows = text.strip("\n").split("\n")
    assert len(rows) == S and all(len(r) == S for r in rows), name
    assert all(c == "." or c in pal for r in rows for c in r), name + ": a letter without a colour"
    assert all(c == "." for c in rows[0] + rows[-1]) and all(r[0] == "." == r[-1] for r in rows), name + ": one dot of edge is empty (the slot's inner frame)"
    return rows


def draw(icons: dict[str, tuple[dict[str, str], str]]) -> None:
    """Each icon as <name>_f01.png, and with --copy the game's too. All are read first: a typo in the last writes nothing."""
    if any(a != "--copy" for a in sys.argv[1:]):
        sys.exit("only: [--copy]")
    grids = {name: grid(name, *icon) for name, icon in icons.items()}
    for name, rows in grids.items():
        ink = {c: tuple(bytes.fromhex(h)) + (255,) for c, h in icons[name][0].items()} | {".": (0, 0, 0, 0)}
        file = f"{name}_f01.png"
        png(OUT / file, S, S, lambda x, y: ink[rows[y][x]])
        if "--copy" in sys.argv:
            shutil.copyfile(OUT / file, GAME / file)


if __name__ == "__main__":
    draw(HATS)
