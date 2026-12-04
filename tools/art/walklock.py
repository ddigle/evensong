# /// script
# dependencies = ["pillow"]
# ///
"""Lock the head (or head+torso) of AI walk frames to the base sprite's exact pixels.

Legs come from the AI frames (quantised to the base palette, aligned to the base body, orphans cleaned);
everything above `cut` is the base sprite, raised 1px on the passing frames (narrowest legs), like the
pack's measured walk (head pixels 0% change, 1px bob on 2 of 6 frames).
"""
from PIL import Image


def opaque(p):
    return p[3] >= 128


def palette_of(img):
    return sorted({p[:3] for p in img.getdata() if opaque(p)})


def quantise(img, pal):
    out = img.copy()
    px = out.load()
    cache = {}
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if not opaque(p):
                px[x, y] = (0, 0, 0, 0)
                continue
            c = p[:3]
            if c not in cache:
                cache[c] = min(pal, key=lambda q: (q[0] - c[0]) ** 2 * 3 + (q[1] - c[1]) ** 2 * 4 + (q[2] - c[2]) ** 2 * 2)
            px[x, y] = cache[c] + (255,)
    return out


def shift(img, dx, dy):
    out = Image.new("RGBA", img.size)
    out.alpha_composite(img, (dx, dy)) if dx >= 0 and dy >= 0 else out.paste(img, (dx, dy), img)
    return out


def band_diff(a, b, y0, y1, dx, dy):
    pa, pb = a.load(), b.load()
    d = 0
    for y in range(y0, y1):
        for x in range(a.width):
            p = pa[x, y]
            X, Y = x - dx, y - dy
            q = pb[X, Y] if 0 <= X < b.width and 0 <= Y < b.height else (0, 0, 0, 0)
            if opaque(p) != opaque(q) or (opaque(p) and p[:3] != q[:3]):
                d += 1
    return d


def leg_width(img, y0):
    bb = img.crop((0, y0, img.width, img.height)).getbbox()
    return (bb[2] - bb[0]) if bb else 0


def clean_orphans(img, y0):
    px = img.load()
    for y in range(y0, img.height):
        for x in range(img.width):
            p = px[x, y]
            if not opaque(p):
                continue
            ns = [px[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                  if 0 <= x + dx < img.width and 0 <= y + dy < img.height]
            if any(not opaque(q) for q in ns):
                continue
            if all(q[:3] != p[:3] for q in ns):
                counts = {}
                for q in ns:
                    counts[q[:3]] = counts.get(q[:3], 0) + 1
                px[x, y] = max(counts, key=counts.get) + (255,)
    return img


def lock(base, frames, cut_frac=0.5, bob=True):
    base = base.convert("RGBA")
    pal = palette_of(base)
    bb = base.getbbox()
    h = bb[3] - bb[1]
    cut = bb[1] + int(round(h * cut_frac))
    t0, t1 = bb[1] + int(h * 0.45), bb[1] + int(h * 0.8)
    aligned = []
    for f in frames:
        f = quantise(f.convert("RGBA"), pal)
        best = min(((band_diff(base, f, t0, t1, dx, dy), dx, dy) for dx in range(-2, 3) for dy in range(-2, 3)))
        aligned.append(shift(f, -best[1], -best[2]))
    widths = [leg_width(f, cut) for f in aligned]
    n = len(aligned)
    ups = set()
    if bob and len(set(widths)) > 1:
        order = sorted(range(n), key=lambda i: (widths[i], i))
        first = order[0]
        ups.add(first)
        # second passing frame: half a cycle away (pack walk: frames 2 and 5 of 6)
        ups.add((first + n // 2) % n)
    out = []
    for i, (f, w) in enumerate(zip(aligned, widths)):
        up = -1 if i in ups else 0
        o = Image.new("RGBA", base.size)
        legs = f.crop((0, cut, f.width, f.height))
        o.alpha_composite(legs, (0, cut))
        top = base.crop((0, 0, base.width, cut))
        o.alpha_composite(top, (0, up)) if up >= 0 else o.paste(top.crop((0, -up, top.width, top.height)), (0, 0), top.crop((0, -up, top.width, top.height)))
        if up < 0:  # fill the 1px seam under the raised top with the base row at the cut
            seam = base.crop((0, cut - 1, base.width, cut))
            o.alpha_composite(seam, (0, cut - 1))
        out.append(clean_orphans(o, cut))
    return out


def track_lock(base, frames, box, search=4):
    """Rigid part (e.g. the head in an attack): find the base box contents in each frame within +-search px,
    then paste the exact base pixels there. Pixels the part covers in the base are replaced; the rest stays."""
    base = base.convert("RGBA")
    part = base.crop(box)
    pal = palette_of(base)
    out = []
    for f in frames:
        f = quantise(f.convert("RGBA"), pal)
        best = None
        for dx in range(-search, search + 1):
            for dy in range(-search, search + 1):
                d = 0
                pp, pf = part.load(), f.load()
                for y in range(part.height):
                    for x in range(part.width):
                        p = pp[x, y]
                        if not opaque(p):
                            continue
                        X, Y = box[0] + x + dx, box[1] + y + dy
                        q = pf[X, Y] if 0 <= X < f.width and 0 <= Y < f.height else (0, 0, 0, 0)
                        if not opaque(q) or q[:3] != p[:3]:
                            d += 1
                if best is None or d < best[0]:
                    best = (d, dx, dy)
        o = f.copy()
        o.alpha_composite(part, (box[0] + best[1], box[1] + best[2]))
        out.append(o)
    return out


def component_mask(base, pick="right", min_size=15):
    """Largest light, low-saturation (steel) 4-connected component on one side: the shield."""
    import colorsys
    px = base.load()
    W, H = base.size
    ok = set()
    for y in range(H):
        for x in range(W):
            p = px[x, y]
            if not opaque(p):
                continue
            h, l, s = colorsys.rgb_to_hls(*(c / 255 for c in p[:3]))
            if l > 0.35 and s < 0.3:
                ok.add((x, y))
    seen, comps = set(), []
    for start in ok:
        if start in seen:
            continue
        stack, comp = [start], []
        seen.add(start)
        while stack:
            x, y = stack.pop()
            comp.append((x, y))
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n in ok and n not in seen:
                    seen.add(n); stack.append(n)
        if len(comp) >= min_size:
            comps.append(comp)
    if not comps:
        return None
    key = (lambda c: sum(p[0] for p in c) / len(c)) if pick == "right" else (lambda c: -sum(p[0] for p in c) / len(c))
    comp = max(comps, key=key)
    # grow by 1px to include the shield's own outline
    grown = set(comp)
    for x, y in comp:
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= n[0] < W and 0 <= n[1] < H and opaque(px[n]):
                grown.add(n)
    return grown


def attack_lock(base, frames, shield_side=None):
    base = base.convert("RGBA")
    bb = base.getbbox(); h = bb[3] - bb[1]
    head = (bb[0], bb[1], bb[2], bb[1] + int(h * 0.5))
    out = track_lock(base, frames, head, 6)
    if shield_side:
        mask = component_mask(base, shield_side)
        if mask:
            part = Image.new("RGBA", base.size)
            pp, pb = part.load(), base.load()
            for x, y in mask:
                pp[x, y] = pb[x, y]
            t0, t1 = bb[1] + int(h * 0.45), bb[1] + int(h * 0.85)
            res = []
            for f in out:
                best = min(((band_diff(base, f, t0, t1, dx, dy), dx, dy) for dx in range(-2, 3) for dy in range(-2, 3)))
                o = Image.new("RGBA", f.size)  # shield behind: fills frames where the AI lost it, the swing stays in front
                o.paste(part, (best[1], best[2]), part)
                o.alpha_composite(f)
                res.append(o)
            out = res
    return out


def lock_head(base, frames, head_frac=0.5, cut_frac=0.72, shield_side=None, shield_front=True):
    """Natural variant: arms and torso stay from the AI frames (they swing like the pack's walk);
    only the head (and an optional rigid shield) is the exact base pixels. Bob as in lock()."""
    base = base.convert("RGBA")
    pal = palette_of(base)
    bb = base.getbbox(); h = bb[3] - bb[1]
    hcut = bb[1] + int(round(h * head_frac))
    cut = bb[1] + int(round(h * cut_frac))
    t0, t1 = bb[1] + int(h * 0.45), bb[1] + int(h * 0.8)
    aligned = []
    for f in frames:
        f = quantise(f.convert("RGBA"), pal)
        best = min(((band_diff(base, f, t0, t1, dx, dy), dx, dy) for dx in range(-2, 3) for dy in range(-2, 3)))
        aligned.append(clean_orphans(shift(f, -best[1], -best[2]), 0))
    widths = [leg_width(f, cut) for f in aligned]
    n = len(aligned)
    first = sorted(range(n), key=lambda i: (widths[i], i))[0]
    ups = {first, (first + n // 2) % n} if len(set(widths)) > 1 else set()
    head = base.crop((0, 0, base.width, hcut))
    shield = None
    if shield_side:
        m = component_mask(base, shield_side)
        if m:
            shield = Image.new("RGBA", base.size)
            ps, pb = shield.load(), base.load()
            for x, y in m:
                ps[x, y] = pb[x, y]
    out = []
    for i, f in enumerate(aligned):
        up = -1 if i in ups else 0
        o = Image.new("RGBA", f.size)
        legs = f.crop((0, cut, f.width, f.height))
        upper = f.crop((0, 0, f.width, cut))
        o.paste(upper, (0, up), upper)
        if up:
            o.alpha_composite(f.crop((0, cut - 1, f.width, cut)), (0, cut - 1))
        o.alpha_composite(legs, (0, cut))
        # clear the AI head area, then the exact base head
        po = o.load()
        for y in range(0, hcut + up):
            for x in range(o.width):
                po[x, y] = (0, 0, 0, 0)
        o.paste(head, (0, up), head)
        if shield is not None:
            if shield_front:
                o.paste(shield, (0, up), shield)
            else:
                b2 = Image.new("RGBA", o.size); b2.paste(shield, (0, up), shield); b2.alpha_composite(o); o = b2
        out.append(o)
    return out


def place(rot, canvas_size, ref):
    """Put the rotation sprite into a larger animation canvas where it best matches the reference frame."""
    rot = rot.convert("RGBA")
    W, H = canvas_size
    best = None
    for ox in range(0, W - rot.width + 1):
        for oy in range(0, H - rot.height + 1):
            c = Image.new("RGBA", canvas_size); c.alpha_composite(rot, (ox, oy))
            bb = rot.getbbox()
            d = band_diff(c, ref, oy + bb[1], oy + bb[3], 0, 0)
            if best is None or d < best[0]:
                best = (d, ox, oy)
    c = Image.new("RGBA", canvas_size); c.alpha_composite(rot, (best[1], best[2]))
    return c


def skel_lock(rot, frames, head_frac=0.5, search=3):
    """skeleton-v3 walk keeps the design and swings the arms; lock only the head to the exact rotation pixels."""
    base = place(rot, frames[0].size, frames[0].convert("RGBA"))
    bb = base.getbbox(); h = bb[3] - bb[1]
    head = (bb[0], bb[1], bb[2], bb[1] + int(round(h * head_frac)))
    return base, track_lock(base, frames, head, search)


def add_bob(frames, base, cut_frac=0.72):
    """Raise everything above the legs by 1px on the two passing frames (narrowest feet, then half a cycle later)."""
    bb = base.getbbox(); h = bb[3] - bb[1]
    cut = bb[1] + int(round(h * cut_frac))
    feet0 = bb[3] - 3
    import legrig
    c0, c1 = legrig.leg_columns(base, feet0)
    widths = []
    for f in frames:
        b = f.crop((c0, feet0, c1, f.height)).getbbox()
        widths.append((b[2] - b[0]) if b else 0)
    n = len(frames)
    if len(set(widths)) < 2:
        ups = {2 % n, (2 + n // 2) % n}  # no visible leg change: the pack's own passing frames (3rd and 6th of 6)
    else:
        first = sorted(range(n), key=lambda i: (widths[i], i))[0]
        ups = {first, (first + n // 2) % n}
    out = []
    for i, f in enumerate(frames):
        if i not in ups:
            out.append(f); continue
        o = Image.new("RGBA", f.size)
        o.alpha_composite(f.crop((0, cut, f.width, f.height)), (0, cut))
        up = f.crop((0, 0, f.width, cut))
        o.paste(up.crop((0, 1, up.width, up.height)), (0, 0), up.crop((0, 1, up.width, up.height)))
        seam = f.crop((0, cut - 1, f.width, cut))
        o.paste(seam, (0, cut - 1), seam)
        out.append(o)
    return out


def head_columns(base, box):
    """x-range of the head itself: the opaque run through the head centre at about eye level (40% down the box),
    widened to the widest such run over the lower half of the box. Items beside the head (pickaxe, staff) fall outside."""
    px = base.load()
    x0b, y0b, x1b, y1b = box
    top_run = base.crop((x0b, y0b, x1b, y0b + 3)).getbbox()
    cx = x0b + (top_run[0] + top_run[2]) // 2 if top_run else (x0b + x1b) // 2
    lo, hi = cx, cx
    for y in range(y0b + (y1b - y0b) * 2 // 5, y1b):
        if px[cx, y][3] < 128:
            continue
        a = cx
        while a - 1 >= x0b and px[a - 1, y][3] >= 128: a -= 1
        b = cx
        while b + 1 < x1b and px[b + 1, y][3] >= 128: b += 1
        if b - a > hi - lo: lo, hi = a, b
    return lo, hi + 1


def skel_lock2(rot, frames, head_frac=0.5, search=3):
    """Like skel_lock, but only the head's own columns are replaced, and the AI pixels there are cleared first,
    so a swinging item next to the head is not doubled."""
    base = place(rot, frames[0].size, frames[0].convert("RGBA"))
    bb = base.getbbox(); h = bb[3] - bb[1]
    box = (bb[0], bb[1], bb[2], bb[1] + int(round(h * head_frac)))
    c0, c1 = head_columns(base, box)
    hbox = (c0, box[1], c1, box[3])
    part = base.crop(hbox)
    pal = palette_of(base)
    out = []
    for f in frames:
        f = quantise(f.convert("RGBA"), pal)
        best = None
        pp, pf = part.load(), f.load()
        for dx in range(-search, search + 1):
            for dy in range(-search, search + 1):
                d = 0
                for y in range(part.height):
                    for x in range(part.width):
                        p = pp[x, y]
                        if not opaque(p):
                            continue
                        X, Y = hbox[0] + x + dx, hbox[1] + y + dy
                        q = pf[X, Y] if 0 <= X < f.width and 0 <= Y < f.height else (0, 0, 0, 0)
                        if not opaque(q) or q[:3] != p[:3]:
                            d += 1
                if best is None or d < best[0]:
                    best = (d, dx, dy)
        o = f.copy(); po = o.load()
        ox, oy = hbox[0] + best[1], hbox[1] + best[2]
        for y in range(part.height):
            for x in range(part.width):
                X, Y = ox + x, oy + y
                if 0 <= X < o.width and 0 <= Y < o.height:
                    po[X, Y] = pp[x, y] if opaque(pp[x, y]) else (0, 0, 0, 0)
        out.append(o)
    return base, out, hbox
