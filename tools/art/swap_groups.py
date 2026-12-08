# /// script
# requires-python = ">=3.14"
# dependencies = ["pillow"]
# ///
"""2-2: make the body sheets' colour-swap groups exclusive (concept-art-brief §5.6: per-player colours by palette swap, R64).

The game swaps exact colours (actors/body_colors.gd): HAIR and OUTFIT below. The 2-1c sheets reuse some of those colours outside the
hair and the shirt (boot soles, the belt, tool handles, the pickaxe head, the bow string). This tool finds, per frame, the hair (the
largest 8-connected patch of hair colours, the darkest hair shade HAIR_LINK joining strands but never swapped) and the shirt (the largest
patch of outfit colours and the patches touching its box), and moves every other pixel of a group colour by 1 in blue so the swap
skips it (a change no eye sees). Run it again on its own output: nothing changes.

    uv run --python 3.14.6 tools/art/swap_groups.py game/art/chars [--check] [--review <dir>]

2-3 `--fable`: the front-village body (body_f01_*.png, BodyColors.FABLE_HAIR / FABLE_OUTFIT; its eyes are a hair colour between skin):
    uv run --python 3.14.6 tools/art/swap_groups.py assets/concept/04-env/fable-surface --fable
"""
import sys, os
from PIL import Image

HAIR = {(0x6d, 0x35, 0x2a), (0xab, 0x5e, 0x37), (0x79, 0x3f, 0x2d), (0x52, 0x26, 0x25)}
HAIR_LINK = (0x41, 0x1a, 0x26)
OUTFIT = {(0xf1, 0xe3, 0xc5), (0xb6, 0x99, 0x8a), (0xbb, 0xa1, 0x8e), (0xa1, 0x7d, 0x7b), (0xaa, 0x88, 0x81), (0x97, 0x71, 0x72)}
EYE_WHITE = (0xfe, 0xff, 0xfe)
SKIRT = 6
SKIN = (0xf1, 0xa4, 0x6d)
## The shirt's box in a 32 cell (x0, y0, x1, y1): the body stands at x 16, feet on y 31; a 64 cell adds 16, 16. Death lies down: None.
TORSO32 = (7, 12, 25, 28)
CELL = {"walk": 32, "idle": 32, "hurt": 32, "throw": 32}  # the rest 64 (game/actors/rig_data.gd CELLS)
ANIMS = ["walk", "idle", "hurt", "death", "throw", "pickaxe", "hoe", "sickle", "axe", "watering", "sword", "bow", "magic"]
NAME = "base_body_v03_%s.png"
FABLE_SKIN = {(0xe9, 0x9e, 0x4d), (0xed, 0xb8, 0x64), (0xf3, 0xae, 0x94)}


def use_fable():
    """2-3: the front-village body's groups (game/actors/body_colors.gd FABLE_HAIR / FABLE_OUTFIT). Its darkest hair #582e26 is
    the boots' too: a link, never swapped. The tunic stands on rows 22..28 of the 32 cell, x 8..24 with the arms."""
    global HAIR, HAIR_LINK, OUTFIT, TORSO32, NAME, is_iris
    HAIR = {(0xd7, 0x80, 0x4e), (0xc9, 0x7a, 0x4d), (0xbf, 0x74, 0x60), (0xbf, 0x5e, 0x3d), (0xaf, 0x6b, 0x44), (0xae, 0x73, 0x44),
            (0x8a, 0x40, 0x32), (0x73, 0x44, 0x30)}
    HAIR_LINK = (0x58, 0x2e, 0x26)
    OUTFIT = {(0x5d, 0x7b, 0x82), (0x41, 0x4e, 0x5e)}
    TORSO32 = (8, 21, 24, 29)
    NAME = "body_f01_%s.png"
    is_iris = is_iris_fable


def is_iris_fable(px, c):
    """The front-village eye: a hair-coloured pixel with skin left and right."""
    return px.get((c[0] - 1, c[1])) in FABLE_SKIN and px.get((c[0] + 1, c[1])) in FABLE_SKIN


def patches(px, cells, members):
    """8-connected patches of the cells whose colour is in `members` (list of sets of (x, y))."""
    seen, out = set(), []
    for c in cells:
        if c in seen or px[c] not in members:
            continue
        stack, patch = [c], set()
        seen.add(c)
        while stack:
            x, y = stack.pop()
            patch.add((x, y))
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    n = (x + dx, y + dy)
                    if n in px and n not in seen and px[n] in members:
                        seen.add(n)
                        stack.append(n)
        out.append(patch)
    return out


def keep_set(px, cell, torso):
    """The pixels of one frame that the swap may recolour. `torso`: the shirt's box in the cell (None: the largest patch's box)."""
    cells = sorted(px)
    keep = set()
    hair = patches(px, cells, HAIR | {HAIR_LINK})
    hair = [p for p in hair if any(px[c] in HAIR for c in p)]
    if hair:
        big = max(hair, key=lambda p: sum(1 for c in p if px[c] in HAIR))
        keep |= {c for c in big if px[c] in HAIR and not is_iris(px, c)}
    shirt = patches(px, cells, OUTFIT)
    if shirt:
        big = max(shirt, key=len)
        if torso is None:
            x0, x1 = min(x for x, _ in big) - 1, max(x for x, _ in big) + 1
            y0, y1 = min(y for _, y in big) - 1, max(y for _, y in big) + SKIRT  # the tunic's lower half below the belt
        else:
            x0, y0, x1, y1 = torso
        for p in shirt:
            inside = sum(1 for x, y in p if x0 <= x <= x1 and y0 <= y <= y1)
            if p is big or inside * 2 >= len(p):
                keep |= p
    return keep


def is_iris(px, c):
    """A hair-coloured pixel between skin and the eye's white (cream on the side view): an eye, which keeps its colour."""
    near = [px.get((c[0] + dx, c[1] + dy)) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    return EYE_WHITE in near or (SKIN in near and (0xf1, 0xe3, 0xc5) in near)


def process(path, cell, lying=False):
    im = Image.open(path).convert("RGBA")
    out = im.copy()
    moved = 0
    marks = []
    off = (cell - 32) // 2
    torso = None if lying else (TORSO32[0] + off, TORSO32[1] + off, TORSO32[2] + off, TORSO32[3] + off)
    for oy in range(0, im.height, cell):
        for ox in range(0, im.width, cell):
            px = {}
            for y in range(cell):
                for x in range(cell):
                    r, g, b, a = im.getpixel((ox + x, oy + y))
                    if a:
                        px[(x, y)] = (r, g, b)
            keep = keep_set(px, cell, torso)
            for c, col in px.items():
                if (col in HAIR or col in OUTFIT) and c not in keep:
                    r, g, b = col
                    out.putpixel((ox + c[0], oy + c[1]), (r, g, b + 1 if b < 255 else b - 1, 255))
                    moved += 1
                marks.append(((ox + c[0], oy + c[1]), "hair" if c in keep and col in HAIR else "outfit" if c in keep else ""))
    return im, out, moved, marks


def review(im, marks, path):
    o = Image.new("RGBA", im.size, (70, 90, 70, 255))
    for (x, y), kind in marks:
        r, g, b, _ = im.getpixel((x, y))
        o.putpixel((x, y), (255, 40, 40, 255) if kind == "hair" else (60, 120, 255, 255) if kind == "outfit"
                   else (int(r * .35 + 60), int(g * .35 + 60), int(b * .35 + 60), 255))
    o.resize((im.width * 3, im.height * 3), Image.NEAREST).save(path)


def main():
    root = sys.argv[1]
    check = "--check" in sys.argv
    rdir = sys.argv[sys.argv.index("--review") + 1] if "--review" in sys.argv else ""
    if "--fable" in sys.argv:
        use_fable()
    total = 0
    for a in ANIMS:
        path = os.path.join(root, NAME % a)
        if not os.path.exists(path):
            print("%-9s missing" % a)
            total += 1
            continue
        im, out, moved, marks = process(path, CELL.get(a, 64), a == "death")
        total += moved
        print("%-9s moved %d" % (a, moved))
        if rdir:
            review(out, marks, os.path.join(rdir, "swap_%s.png" % a))
        if moved and not check:
            out.save(path)
    print("total moved %d" % total)
    sys.exit(1 if check and total else 0)


if __name__ == "__main__":
    main()
