# /// script
# dependencies = ["pillow"]
# ///
"""Walk from the base sprite alone: head/torso exact, the two legs moved by a fixed 6-frame cycle
(pack-measured: feet stay on the baseline, 1px body bob on the two passing frames)."""
from PIL import Image

# per frame: (lift_left, lift_right, dx_left, dx_right, bob)
SOUTH = [(0, 0, 0, 0, 0), (1, 0, 0, 0, 0), (2, 0, 0, 0, -1), (0, 0, 0, 0, 0), (0, 1, 0, 0, 0), (0, 2, 0, 0, -1)]
EAST = [(0, 0, 1, -1, 0), (1, 0, 0, 0, 0), (2, 0, -1, 1, -1), (0, 0, -1, 1, 0), (0, 1, 0, 0, 0), (0, 2, 1, -1, -1)]


def leg_columns(base, top):
    """Columns of the feet: opaque runs on the two lowest rows that sit under the head's centre (+-7px)."""
    bb = base.getbbox(); px = base.load()
    head = base.crop((0, bb[1], base.width, bb[1] + 6)).getbbox()
    cx = (head[0] + head[2]) / 2
    cols = set()
    for y in (bb[3] - 1, bb[3] - 2):
        x = 0
        while x < base.width:
            if px[x, y][3] > 128:
                x0 = x
                while x < base.width and px[x, y][3] > 128: x += 1
                if abs((x0 + x - 1) / 2 - cx) <= 7 and x - x0 <= 12: cols.update(range(x0, x))
            x += 1
    if not cols:
        return 0, base.width
    return min(cols) - 1, max(cols) + 2


def split_legs(base, leg_frac):
    bb = base.getbbox(); h = bb[3] - bb[1]
    top = bb[3] - max(4, int(round(h * leg_frac)))
    c0, c1 = leg_columns(base, top)
    legs = base.crop((0, top, base.width, base.height))
    pz = legs.load()
    for y in range(legs.height):
        for x in range(legs.width):
            if not (c0 <= x < c1): pz[x, y] = (0, 0, 0, 0)
    # split column: the emptiest column near the middle of the leg box
    lb = legs.getbbox()
    px = legs.load()
    mid = (lb[0] + lb[2]) // 2
    def col_fill(x):
        return sum(1 for y in range(legs.height) if px[x, y][3] > 128)
    split = min(range(mid - 2, mid + 3), key=lambda x: (col_fill(x), abs(x - mid)))
    left = legs.copy(); right = legs.copy()
    pl, pr = left.load(), right.load()
    for y in range(legs.height):
        for x in range(legs.width):
            if x >= split: pl[x, y] = (0, 0, 0, 0)
            else: pr[x, y] = (0, 0, 0, 0)
    return top, left, right


def walk(base, cycle, leg_frac=0.22):
    base = base.convert("RGBA")
    top, left, right = split_legs(base, leg_frac)
    upper = base.copy()  # everything that is not a leg stays rigid with the body (sword tip, shield rim)
    pu = upper.load(); pl = left.load(); pr = right.load()
    for y in range(top, base.height):
        for x in range(base.width):
            if pl[x, y - top][3] > 128 or pr[x, y - top][3] > 128: pu[x, y] = (0, 0, 0, 0)
    out = []
    for ll, lr, dl, dr, bob in cycle:
        o = Image.new("RGBA", base.size)
        for leg, lift, dx in ((left, ll, dl), (right, lr, dr)):
            # lifted foot: shift the leg up; its top rows go under the body
            o.alpha_composite(leg, (max(0, dx), top - lift)) if dx >= 0 else o.paste(leg, (dx, top - lift), leg)
        if bob:
            o.paste(upper, (0, bob), upper)
            seam = base.crop((0, top - 1, base.width, top))
            o.paste(seam, (0, top - 1), seam)
        else:
            o.alpha_composite(upper, (0, 0))
        out.append(o)
    return out
