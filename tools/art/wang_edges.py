"""Straight edge variants of a PixelLab Wang tileset (polish 3 of art review 2026-12-11 (1)): a long straight border drawn with one 16 px
edge tile repeats its teeth every 16 px.

A tile is named by its corners NW NE SW SE, 'L' lower and 'U' upper ground ('LLUU': lower on top). edge_variant lays another band into a
straight edge tile (STRAIGHT): 'mirror' the tile's own band the other way round along the edge (its teeth stand where the gaps were),
'sibling' the band of the tile across the diagonal (EDGE_SIBLING: the same two grounds drawn by PixelLab with other teeth, transposed, so
the light still falls from the upper left), R85 'shift<N>' the tile's own band turned N px along its inner lines 2..13 (its teeth moved
along; the field soil's, whose long top edge still beat every 16 px). Lines 0, 1, 14 and 15 along the edge (EDGE_KEEP) and the two lines next to the pure tiles
stay the tile's own, so a variant joins any neighbour as the tile does, and the laid band is moved across by a ramp (whole px) that meets
the kept lines' split at both ends. The pure parts are refilled from the set's pure tiles at the same pixel (PixelLab cuts the edge tiles
from them, so the texture stays put); the band is every pixel that is not its side's pure tile.

Used by assets/concept/04-env/start-village/src/build.py (the village's ground sets) and fable-surface/src/build.py (the field soil).
"""
from PIL import Image

STRAIGHT = ("LLUU", "UULL", "ULUL", "LULU")
EDGE_SIBLING = {"LLUU": "LULU", "LULU": "LLUU", "UULL": "ULUL", "ULUL": "UULL"}
EDGE_VARIANTS = ["mirror", "sibling"]
EDGE_KEEP = (0, 1, 14, 15)


def edge_px(kind):
    """(along, across) -> pixel of a straight edge tile of `kind`: across is y for a top/bottom border."""
    return (lambda a, b: (a, b)) if kind in ("LLUU", "UULL") else (lambda a, b: (b, a))


def edge_split(tile, kind, lower, upper):
    """The split per line across the edge (most pixels equal to the near pure tile before it, the far one after) and each pixel's side
    ('n' near, 'f' far, None the band) by (along, across); near is the top / left side's pure tile. `lower`, `upper`: the pure tiles' pixel
    access."""
    t, px = tile.load(), edge_px(kind)
    near, far = (lower, upper) if kind[0] == "L" else (upper, lower)
    split, side = [], {}
    for a in range(16):
        s = max(range(17), key=lambda s: sum(t[px(a, b)] == near[px(a, b)] for b in range(s))
                + sum(t[px(a, b)] == far[px(a, b)] for b in range(s, 16)))
        split.append(s)
        for b in range(16):
            p = px(a, b)
            side[(a, b)] = "n" if b < s and t[p] == near[p] else "f" if b >= s and t[p] == far[p] else None
    return split, side


def edge_variant(cut, kind, how, reach=None):
    """Straight edge tile `kind` of a set (`cut(name)`: its 16x16 tiles by corners) with the band of `how` (EDGE_VARIANTS) laid in.
    `reach`: band pixels on the lower ground's side farther than this from the split are refilled with the lower pure tile too (a ground
    with a direction, the field's furrows: its texture near the edge must not be turned or flipped with the band). None: all of the band."""
    lower, upper = cut("LLLL").load(), cut("UUUU").load()
    near, far = (lower, upper) if kind[0] == "L" else (upper, lower)
    tile, skind = cut(kind), EDGE_SIBLING[kind] if how == "sibling" else kind
    src = cut(skind)
    split = edge_split(tile, kind, lower, upper)[0]
    ssplit, sside = edge_split(src, skind, lower, upper)
    if reach is not None:  # the lower side is the near one for both (a sibling keeps the corners' order)
        for (a, b), k in list(sside.items()):
            if k is None and (ssplit[a] - 1 - b if kind[0] == "L" else b - ssplit[a]) >= reach:
                sside[(a, b)] = "n" if kind[0] == "L" else "f"
    if how == "mirror":
        line = lambda a: 15 - a  # noqa: E731
    elif how.startswith("shift"):
        n = int(how[5:])
        line = lambda a: 2 + (a - 2 + n) % 12 if 2 <= a <= 13 else a  # noqa: E731
    else:
        line = lambda a: a  # noqa: E731
    d0, d1 = split[1] - ssplit[line(2)], split[14] - ssplit[line(13)]  # the ramp across: meets line 1's split and line 14's
    t, s, px, spx = tile.load(), src.load(), edge_px(kind), edge_px(skind)
    out = Image.new("RGBA", (16, 16))
    o = out.load()
    for a in range(16):
        shift = round(d0 + (d1 - d0) * (a - 2) / 11)
        for b in range(16):
            p = px(a, b)
            if a in EDGE_KEEP or b in (0, 15):
                o[p] = t[p]
                continue
            sa, sb = line(a), min(15, max(0, b - shift))
            k = sside[(sa, sb)]
            o[p] = near[p] if k == "n" else far[p] if k == "f" else s[spx(sa, sb)]
    return out
