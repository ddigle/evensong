# /// script
# dependencies = ["pillow"]
# ///
"""2-1c 화풍 B 캐릭터 세트 (PixelLab 21차): 내려받기, 얼굴 고정, 시트 만들기.

쓰기: uv run --python 3.14.6 tools/art/style_b.py <작업 폴더> <명령> [인자...]
  fetch <character id>...       ZIP을 <작업 폴더>/<id>/에 푼다
  lineup <out.png> <id>...      회전 그림 남·동·북을 4배로 나란히
  walks <out.gif> <id>...       후보마다 걷기 얼굴 고정 + 비교 GIF (첫 줄은 지금 몸)
  walk <id>                     고른 몸의 걷기 walk.png
  poses <id> idle hurt death throw    skeleton-v3 자세 pose_<이름>.png
  actions <id> pickaxe hoe ...  v3 도구 동작 act_<이름>.png (start64_<방향>.png = 걷기 첫 장을 64칸에)
  final <id> <out dir>          base_body_v03_<동작>.png + 표식 레이어 (한 팔레트, 따뜻한 외곽선)
  gifs <sheet dir> <out dir>    미리보기 GIF
작업 폴더는 저장소 밖(스크래치)이다. 결과 시트만 assets/concept/03-pixel로 옮긴다.
"""
import io, json, os, sys, zipfile, urllib.request
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

WORK = sys.argv[1]
FACES = ["south", "east", "north"]


def fetch(cid, force=False):
    d = os.path.join(WORK, cid)
    if force or not os.path.isdir(d):
        data = urllib.request.urlopen(f"https://api.pixellab.ai/mcp/characters/{cid}/download").read()
        zipfile.ZipFile(io.BytesIO(data)).extractall(d)
    return d


def state_dir(cid):
    d = fetch(cid)
    for root, dirs, files in os.walk(d):
        if os.path.basename(root) == "rotations":
            return os.path.dirname(root)
    raise SystemExit(f"no rotations in {d}")


def rotation(cid, face):
    return Image.open(os.path.join(state_dir(cid), "rotations", f"{face}.png")).convert("RGBA")


def anim_frames(cid, name, face):
    d = os.path.join(state_dir(cid), "animations")
    for n in os.listdir(d):
        if n == name:
            fd = os.path.join(d, n, face)
            files = sorted(f for f in os.listdir(fd) if f.endswith(".png"))
            return [Image.open(os.path.join(fd, f)).convert("RGBA") for f in files]
    raise SystemExit(f"no animation {name} in {d}: {os.listdir(d)}")


def grass(w, h):
    img = Image.new("RGBA", (w, h), (92, 120, 64, 255))
    px = img.load()
    for y in range(h):
        for x in range(w):
            if (x * 7 + y * 13) % 11 == 0:
                px[x, y] = (104, 134, 72, 255)
    return img


def lineup(out, ids, scale=4):
    rows = [[rotation(c, f) for f in FACES] for c in ids]
    cw = max(i.width for r in rows for i in r) + 4
    ch = max(i.height for r in rows for i in r) + 4
    sheet = grass(cw * 3, ch * len(rows))
    for y, r in enumerate(rows):
        for x, i in enumerate(r):
            sheet.alpha_composite(i, (x * cw + 2, y * ch + 2))
    sheet = sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST)
    sheet.save(out)


def crop32(frames, row_y=31, size=32):
    """Cut a direction's frames to size x size: horizontally centred on the canvas, frame 0's lowest opaque row on
    row_y (● R26 feet y=31). Every frame of the direction gets the same cut, so the bob survives."""
    W, H = frames[0].size
    bottom = frames[0].getbbox()[3] - 1
    x0, y0 = (W - size) // 2, bottom - row_y
    out = []
    for f in frames:
        o = Image.new("RGBA", (size, size))
        o.alpha_composite(f.crop((x0, y0, x0 + size, y0 + size)))
        out.append(o)
    return out


def cut_by_rot(frames, base, rot, size=32, feet_y=31):
    """Cut every frame so the rotation picture (placed in the canvas as `base`) lands where it stands in a cell: its
    32 image at (pad, pad) with its lowest row on feet_y. All animations share this, so switching never jumps."""
    rb, bb = rot.getbbox(), base.getbbox()
    px, py = bb[0] - rb[0], bb[1] - rb[1]
    pad = (size - 32) // 2
    x0, y0 = px - pad, py - (feet_y - (rb[3] - 1))
    out = []
    for f in frames:
        o = Image.new("RGBA", (size, size))
        o.alpha_composite(f.crop((x0, y0, x0 + size, y0 + size)))
        out.append(o)
    return out


def ground_row(frames):
    """Lowest opaque canvas row over a direction's frames (the stride foot in the side view sits a row lower)."""
    return max(f.getbbox()[3] for f in frames) - 1


def cut_fixed(frames, ground, size=32, feet_y=31):
    """skeleton-v3 keeps the character at one canvas place for every template, so every animation gets the same cut:
    horizontally centred, `ground` on feet_y (● R26). Same cut in every frame, so the bob survives."""
    W = frames[0].width
    pad = (size - 32) // 2
    x0, y0 = (W - 32) // 2 - pad, ground - feet_y
    out = []
    for f in frames:
        o = Image.new("RGBA", (size, size))
        o.alpha_composite(f.crop((x0, y0, x0 + size, y0 + size)))
        out.append(o)
    return out


def walk_ground(cid):
    return {face: ground_row(anim_frames(cid, "walk", face)) for face in FACES}


def walk_rows(cid, name="walk"):
    import walklock
    rows = []
    for face in FACES:
        rot = rotation(cid, face)
        frames = anim_frames(cid, name, face)
        base, locked = walklock.skel_lock(rot, frames)
        locked = walklock.add_bob(locked, base)
        rows.append(cut_fixed(locked, ground_row(frames)))
    return rows


def stats_rows(label, rows):
    import walkstats
    for face, seq in zip(FACES, rows):
        fc, bm, fe, bob = walkstats.stats(seq)
        print(f"{label:10} {face:5} face {fc*100:4.0f}%  body-motion {bm*100:4.0f}%  feet-spread {fe}px  bob-frames {bob}")


def sheet(rows, cell=32):
    n = max(len(r) for r in rows)
    s = Image.new("RGBA", (cell * n, cell * len(rows)))
    for y, r in enumerate(rows):
        for x, f in enumerate(r):
            s.alpha_composite(f, (x * cell, y * cell))
    return s


def preview(rows, out, scale=4):
    cw, ch = rows[0][0].size
    n = max(len(r) for r in rows)
    g = grass((cw + 2) * n, (ch + 2) * len(rows))
    for y, r in enumerate(rows):
        for x, f in enumerate(r):
            g.alpha_composite(f, (x * (cw + 2) + 1, y * (ch + 2) + 1))
    g.resize((g.width * scale, g.height * scale), Image.NEAREST).save(out)


def old_walk_rows():
    s = Image.open("C:/Dev/evensong/game/art/chars/base_body_v02_walk.png").convert("RGBA")
    return [[s.crop((k * 32, r * 32, k * 32 + 32, r * 32 + 32)) for k in range(6)] for r in range(3)]


def walk_gif(out, sets, scale=4, ms=120):
    """sets = [rows per character]; columns = characters, rows = south/east/west(mirror)/north."""
    order = [(0, False), (1, False), (1, True), (2, False)]
    frames = []
    for k in range(6):
        g = grass(40 * len(sets), 36 * len(order))
        for cx, rows in enumerate(sets):
            for ry, (r, mir) in enumerate(order):
                f = rows[r][k % len(rows[r])]
                if mir:
                    f = f.transpose(Image.FLIP_LEFT_RIGHT)
                g.alpha_composite(f, (cx * 40 + 4, ry * 36 + 2))
        frames.append(g.resize((g.width * scale, g.height * scale), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=ms, loop=0, disposal=2)


TOL = 60  # sum of RGB differences under which an AI pixel counts as the reference colour (RigData.ANCHOR_TOLERANCE)


def head_box(img, frac=0.5):
    bb = img.getbbox(); h = bb[3] - bb[1]
    return (bb[0], bb[1], bb[2], bb[1] + int(round(h * frac)))


def find_offset(part, f, x0, y0, search):
    """Best move of `part` (pasted at x0, y0) inside frame f: fewest opaque part pixels without a close colour."""
    pts = [(x, y, p) for y in range(part.height) for x in range(part.width) if (p := part.getpixel((x, y)))[3] >= 128]
    pf = f.load(); W, H = f.size
    best = None
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            miss = 0
            for x, y, p in pts:
                X, Y = x0 + x + dx, y0 + y + dy
                q = pf[X, Y] if 0 <= X < W and 0 <= Y < H else (0, 0, 0, 0)
                if q[3] < 128 or abs(q[0] - p[0]) + abs(q[1] - p[1]) + abs(q[2] - p[2]) >= TOL:
                    miss += 1
            key = (miss, abs(dx) + abs(dy))
            if best is None or key < best[0]:
                best = (key, dx, dy)
    return best[1], best[2], best[0][0] / max(len(pts), 1)


def clear_ghost(o, part, x0, y0, rows=4):
    """The AI head can be taller than the pasted one: clear AI pixels in the head's own colours just above the pasted
    head's outline (within `rows` px), so no second hairline shows. Sideways is left alone (raised hands are skin)."""
    pp, po = part.load(), o.load()
    cols = {pp[x, y][:3] for y in range(part.height) for x in range(part.width) if pp[x, y][3] >= 128}
    mask = {(x0 + x, y0 + y) for y in range(part.height) for x in range(part.width) if pp[x, y][3] >= 128}
    near = set()
    for (x, y) in mask:
        for d in range(1, rows + 1):
            c = (x, y - d)
            if c not in mask:
                near.add(c)
    for (x, y) in near:
        if not (0 <= x < o.width and 0 <= y < o.height) or y >= y0 + part.height - 2:
            continue
        q = po[x, y]
        if q[3] >= 128 and any(abs(q[0] - c[0]) + abs(q[1] - c[1]) + abs(q[2] - c[2]) < 24 for c in cols):
            po[x, y] = (0, 0, 0, 0)


def head_lock(ref, frames, search=6, max_miss=0.5, frac=0.5):
    """Paste the reference head's exact pixels where the head is found in each frame (● R63 face lock). A frame whose
    best match still misses more than max_miss of the head (a falling body) keeps the AI head."""
    box = head_box(ref, frac)
    part = ref.crop(box)
    out, log = [], []
    for f in frames:
        dx, dy, miss = find_offset(part, f, box[0], box[1], search)
        o = f.copy()
        if miss <= max_miss:
            o.alpha_composite(part, (box[0] + dx, box[1] + dy))
            clear_ghost(o, part, box[0] + dx, box[1] + dy)
            log.append((dx, dy, round(miss, 2)))
        else:
            log.append(None)
        out.append(o)
    return out, log


# Pose cell and head-lock threshold: death lies wider than 32 (64 cell, feet y=47 like the actions);
# idle every frame; hurt, throw and death keep the AI head on a frame where the head tilts (a pasted upright head doubles).
POSE_CELL = {"death": (64, 47)}
POSE_MISS = {"idle": 1.0}


def pose_rows(cid, name):
    """skeleton-v3 template poses (idle, hurt, death, throw): head lock against the rotation, then the cell cut."""
    import walklock
    rows, logs = [], []
    size, feet = POSE_CELL.get(name, (32, 31))
    for face in FACES:
        frames = anim_frames(cid, name, face)
        rot = rotation(cid, face)
        base = walklock.place(rot, frames[0].size, frames[0])
        locked, log = head_lock(base, frames, max_miss=POSE_MISS.get(name, 0.5))
        # the walk's ground for this direction; a pose whose foot reaches lower lifts by at most 1 px (cut, not jump)
        g = walk_ground(cid)[face]
        g = min(max(g, ground_row(frames) if size == 32 else g), g + 1)
        rows.append(cut_fixed(locked, g, size, feet)); logs.append(log)
    return rows, logs


# Adopted animation per action and direction (PixelLab animation names, prompts.md 21차); missing = "<action>_<s|e|n>".
CHOICE = {
    "pickaxe": {"south": "pickaxe2_s", "east": "pickaxe2_e", "north": "pickaxe2_n"},
    "hoe": {"south": "hoe2_s"},
    "watering": {"south": "watering2_s"},
    "sword": {"north": "sword2_n"},
}


def action_rows(cid, name, starts):
    """v3 custom actions (64 cells, ● R26): frame 0 is our start picture; align it to the cell, head lock, keep the
    exact start picture as column 0. `name` = action name, starts = {face: 64x64 start image}."""
    rows, logs = [], []
    for face in FACES:
        frames = anim_frames(cid, CHOICE.get(name, {}).get(face, f"{name}_{face[0]}"), face)
        st = starts[face]
        bb = st.getbbox()
        part = st.crop(bb)
        # where does the start picture sit in the stored canvas?
        best = None
        W, H = frames[0].size
        for oy in range(0, H - part.height + 1):
            for ox in range(0, W - part.width + 1):
                c = Image.new("RGBA", frames[0].size); c.alpha_composite(part, (ox, oy))
                import walklock
                d = walklock.band_diff(c, frames[0], 0, H, 0, 0)
                if best is None or d < best[0]:
                    best = (d, ox, oy)
        ox, oy = best[1] - bb[0], best[2] - bb[1]
        cells = []
        for f in frames:
            c = Image.new("RGBA", (64, 64)); c.paste(f, (-ox, -oy), f)
            cells.append(c)
        cells[0] = st.copy()
        locked, log = head_lock(st, cells[1:])
        rows.append([cells[0]] + locked); logs.append([("start", best[0])] + log)
    return rows, logs


# --- final sheets (base_body_v03_<anim>.png) ---------------------------------------------------------------------
ANIMS = ["walk", "idle", "pickaxe", "hoe", "sickle", "watering", "sword", "bow", "magic", "throw", "hurt", "death", "axe"]


def body_palette(cid):
    pal = set()
    for face in FACES:
        pal |= {p[:3] for p in rotation(cid, face).getdata() if p[3] >= 128}
    return sorted(pal)


def dist(a, b):
    return (a[0] - b[0]) ** 2 * 3 + (a[1] - b[1]) ** 2 * 4 + (a[2] - b[2]) ** 2 * 2


OUTLINE = (34, 20, 22)  # brief §5.6 ● warm brown-black 1px outline; PixelLab draws pure black


def warm_outline(img):
    """Near-black pixels (R+G+B < 16) -> OUTLINE."""
    out = img.copy(); px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] >= 128 and p[0] + p[1] + p[2] < 16:
                px[x, y] = OUTLINE + (255,)
    return out


# Signature layers (R21, R27): the 5차~7차 layers fit the B body's 32 frame as drawn (same frame, same body height;
# overlay check 2026-12-05), so they are kept and only get the warm outline. New names, old files stay in 03-pixel.
SIGS = {"sig_paladin_shield_v01": "sig_paladin_shield_v02", "sig_miner_pickaxe_v01": "sig_miner_pickaxe_v02",
        "sig_archer_bow_v01": "sig_archer_bow_v02", "sig_cleric_halo_v01": "sig_cleric_halo_v02",
        "sig_herbalist_pouch_v02": "sig_herbalist_pouch_v03"}


# Retime inside a sheet so the contact lands on the column config.gd expects (impact frame, 0-based after the start
# column: pickaxe / hoe / sickle / axe / magic / throw 3, sword 4 (RigData.OLD_SWORD_FRAMES plays it on frame 2 since 12-24), watering 5, bow 6). Same frame count; an order lists
# which generated frame plays at each position (holds repeat a frame, the dropped ones are follow-through).
RETIME = {
    "sword": {"south": [0, 1, 1, 2, 3, 4, 5, 6]},
    "watering": {f: [0, 1, 1, 2, 3, 4, 6, 7] for f in FACES},
    "bow": {"south": [0, 1, 2, 2, 3, 3, 4, 7], "east": [0, 1, 2, 3, 3, 4, 5, 7], "north": [0, 1, 2, 3, 3, 4, 5, 7]},
    "magic": {f: [0, 1, 1, 2, 3, 4] for f in FACES},
}


def retime(s, anim, cell=64):
    if anim not in RETIME:
        return s
    out = s.copy()
    for r, face in enumerate(FACES):
        order = RETIME[anim].get(face)
        if not order:
            continue
        for i, k in enumerate(order):  # column 0 is the start picture; played frames start at column 1
            fr = s.crop(((k + 1) * cell, r * cell, (k + 2) * cell, (r + 1) * cell))
            out.paste(fr, ((i + 1) * cell, r * cell))
    return out


def finalize(cid, out_dir, extra_per_sheet=8):
    """Snap every opaque pixel to the body's own colours (the rotations), plus up to `extra_per_sheet` tool / effect
    colours per sheet for pixels far from every body colour; alpha becomes 0 or 255. Same body colours in every
    frame of every animation, so nothing flickers (2026-12-04 ref rule)."""
    import walklock
    body = body_palette(cid)
    report = {}
    for anim in ANIMS:
        src = os.path.join(WORK, "walk.png" if anim == "walk" else (f"pose_{anim}.png" if os.path.exists(os.path.join(WORK, f"pose_{anim}.png")) else f"act_{anim}.png"))
        s = retime(Image.open(src).convert("RGBA"), anim)
        far = [p[:3] for p in s.getdata() if p[3] >= 128 and min(dist(p[:3], c) for c in body) > 1800]
        extra = []
        if far:
            strip = Image.new("RGB", (len(far), 1)); strip.putdata(far)
            q = strip.quantize(colors=min(extra_per_sheet, len(set(far))), method=Image.Quantize.MEDIANCUT)
            p = q.getpalette()[: 3 * len(q.getcolors())]
            extra = [tuple(p[i:i + 3]) for i in range(0, len(p), 3)]
        out = warm_outline(walklock.quantise(s, body + extra))
        out.save(os.path.join(out_dir, f"base_body_v03_{anim}.png"))
        report[anim] = (len(walklock.palette_of(out)), len(extra), out.size)
    for old, new in SIGS.items():
        warm_outline(Image.open(f"C:/Dev/evensong/assets/concept/03-pixel/{old}.png").convert("RGBA")).save(
            os.path.join(out_dir, f"{new}.png"))
    return report


def sheet_gif(out, anims, sheet_dir, scale=2, ms=130):
    """Preview: one column per animation, rows south / east / west (mirror) / north, frames looped to the longest."""
    rows_of = {}
    for a in anims:
        s = Image.open(os.path.join(sheet_dir, f"base_body_v03_{a}.png")).convert("RGBA")
        c = s.height // 3
        rows_of[a] = [[s.crop((k * c, r * c, k * c + c, r * c + c)) for k in range(s.width // c)] for r in range(3)]
    cell = max(r[0][0].width for r in rows_of.values())
    n = max(len(r[0]) for r in rows_of.values())
    order = [(0, False), (1, False), (1, True), (2, False)]
    frames = []
    for k in range(n):
        g = grass(cell * len(anims), cell * 4)
        for x, a in enumerate(anims):
            for y, (r, mir) in enumerate(order):
                seq = rows_of[a][r]
                f = seq[k % len(seq)]
                if mir:
                    f = f.transpose(Image.FLIP_LEFT_RIGHT)
                off = (cell - f.width) // 2
                g.alpha_composite(f, (x * cell + off, y * cell + (cell - f.height)))
        frames.append(g.resize((g.width * scale, g.height * scale), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=ms, loop=0, disposal=2)



if __name__ == "__main__":
    cmd, args = sys.argv[2], sys.argv[3:]
    if cmd == "fetch":
        for c in args:
            print(fetch(c, force=True))
    elif cmd == "lineup":
        lineup(args[0], args[1:])
    elif cmd == "walk":  # walk <id>: the adopted body's walk sheet walk.png + stats
        rows = walk_rows(args[0])
        stats_rows("walk", rows)
        sheet(rows).save(os.path.join(WORK, "walk.png"))
        preview(rows, os.path.join(WORK, "prev_walk.png"))
    elif cmd == "final":  # final <id> <out dir>: base_body_v03_<anim>.png for every animation
        for k, v in finalize(args[0], args[1]).items():
            print(k, "colours", v[0], "extra", v[1], "size", v[2])
    elif cmd == "gifs":  # gifs <sheet dir> <out dir>: base_body_v03_anims.gif and base_body_v03_actions.gif
        sheet_gif(os.path.join(args[1], "base_body_v03_anims.gif"), ["walk", "idle", "hurt", "death", "throw"], args[0])
        sheet_gif(os.path.join(args[1], "base_body_v03_actions.gif"),
                  ["pickaxe", "hoe", "sickle", "watering", "sword", "bow", "magic", "axe"], args[0])
    elif cmd == "walks":  # walks <out.gif> <id>...: lock + bob each candidate's skeleton-v3 walk, print stats, GIF with the old body first
        sets = [old_walk_rows()]
        stats_rows("old", sets[0])
        for c in args[1:]:
            rows = walk_rows(c)
            stats_rows(c[:8], rows)
            sheet(rows).save(os.path.join(WORK, f"walk_{c[:8]}.png"))
            sets.append(rows)
        walk_gif(args[0], sets)
    elif cmd == "poses":  # poses <id> <name>...: head-locked 32 sheets pose_<name>.png + 4x preview
        for n in args[1:]:
            rows, logs = pose_rows(args[0], n)
            for f, l in zip(FACES, logs):
                print(n, f, l)
            sheet(rows, rows[0][0].width).save(os.path.join(WORK, f"pose_{n}.png"))
            preview(rows, os.path.join(WORK, f"prev_{n}.png"))
    elif cmd == "actions":  # actions <id> <name>...: head-locked 64 sheets act_<name>.png
        starts = {f: Image.open(os.path.join(WORK, f"start64_{f}.png")).convert("RGBA") for f in FACES}
        for n in args[1:]:
            rows, logs = action_rows(args[0], n, starts)
            for f, l in zip(FACES, logs):
                print(n, f, l)
            sheet(rows, 64).save(os.path.join(WORK, f"act_{n}.png"))
            preview(rows, os.path.join(WORK, f"prev_{n}.png"), scale=3)
    else:
        raise SystemExit(f"unknown command {cmd}")

