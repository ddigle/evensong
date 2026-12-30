# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""타락 3종(R75: 사냥개·팽창체·뿌리 입) 새 화풍 시트와 효과 줄 만들기.
입력은 src/<종류>/(PixelLab 캐릭터 ZIP)와 src/vfx/(vfx_workbench 내보내기), id는 ../prompts.md.
출력은 ../(시트·효과·대조 그림), --copy면 game/art/fable/corrupted/로 바이트 복사.

실행: uv run -q --python 3.13 assets/concept/03-pixel/fable-corrupted/src/build.py [--copy]
배치는 이단 5종 시트(fable-heretics)와 같다: 줄 = 남·동·북(서 = 동 반전), 32칸(발 y 31), 공격은 64칸(32칸 그림을 (16, 16)에, 발 y 47).
움직임 중 몸이 바뀌면 안 되는 곳(사냥개의 달리기·공격·피격, 뿌리 입의 흔들기·공격·피격, 팽창체의 부풀기·피격, 쉬는 숨)은 생성하지 않고 그림 하나의 픽셀을
옮겨 만든다(사냥개 동쪽은 hound_parts.py). measure()가 시트에서 다시 잰다(measure_f01.txt).
대조 그림의 바닥은 fable-dungeon2의 타일이므로 그쪽 build.py --copy를 먼저 돌린다.
"""
import json, math, shutil, sys
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
sys.path.insert(0, str(SRC))
import hound_parts as hp  # noqa: E402
import pool_paint  # noqa: E402

OUT = SRC.parent
REPO = OUT.parents[3]
GAME = REPO / "game" / "art" / "fable" / "corrupted"
FACES = ["south", "east", "north"]
CLEAR = (0, 0, 0, 0)
M = 16  # margin of the 64 working canvas around PixelLab's 32 canvas


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))


def hexs(c):
    return "#%02x%02x%02x" % c


OUTLINE = hexc("#19100f")


def dist(a, b):
    return (a[0] - b[0]) ** 2 * 3 + (a[1] - b[1]) ** 2 * 4 + (a[2] - b[2]) ** 2 * 2


# ---- kinds. The colour maps run last, on the finished sheet.
KINDS = {
    # violet fur lifted one step (a pack has to read on the dark floor), bone spikes along the mane (hound_spikes)
    "hound": {"recolour": {"#4a3550": "#5f4468", "#5f4468": "#7f5c88", "#7a5a82": "#9a7ba0", "#9a7ba0": "#b493b8"},
              # elite: pale ash coat, dark mane, bloody muzzle (a red coat read as the lamp fox)
              "elite": {"#5f4468": "#3a3436", "#7f5c88": "#958e8c", "#9a7ba0": "#c4bcac", "#b493b8": "#d8d2c0",
                        "#d8d2c0": "#8f1a1a", "#a39c8c": "#5c1010"}},
    "bloated": {"recolour": {},  # elite: bruise-violet skin, olive sores
                "elite": {"#b4bf6e": "#b493cf", "#8ea64c": "#8a5fb0", "#6f8f3a": "#5e2d7a", "#4f5a2c": "#3b1f4d",
                          "#8a5fb0": "#a9c04e", "#b493cf": "#dce87a", "#5e2d7a": "#4f5a2c", "#dce87a": "#e2c6f0"}},
    # the bulb's browns sat in the floor's colours: mauve flesh (bulb only, RECOLOUR_BULB); the roots stay brown
    "root": {"recolour": {"#3a2a22": "#19100f"},
             "elite": {"#a87098": "#c8321f", "#84527a": "#8f1a1a", "#5c3a58": "#5c1010", "#6a2f6e": "#3a1414"}},  # blood-red bulb
}
RECOLOUR_BULB = {"#8c6e52": "#a87098", "#6f5540": "#84527a", "#54402f": "#5c3a58", "#7a3d74": "#6a2f6e"}
# glow strength per colour for the _emissive masks (A=255 where it glows, RGB = strength: the heretic / boss format)
GLOW = {"hound": {"#dce87a": 255, "#a9c04e": 205},
        "bloated": {"#b493cf": 150, "#dce87a": 130},
        "root": {"#dce87a": 255, "#a9c04e": 205, "#6f8f3a": 110}}


def rot(kind, face):
    return Image.open(SRC / kind / "Idle" / "rotations" / f"{face}.png").convert("RGBA")


def palette(kind):
    return sorted({p[:3] for f in FACES for p in rot(kind, f).get_flattened_data() if p[3] >= 128} | {OUTLINE})


def quantise(img, pal):
    out, cache = img.copy(), {}
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] < 128:
                px[x, y] = CLEAR
                continue
            c = p[:3]
            if c not in cache:
                cache[c] = min(pal, key=lambda q: dist(q, c))
            px[x, y] = cache[c] + (255,)
    return out


def frames(kind, anim, face):
    """The stored frames on the 64 working canvas: PixelLab grows a clip's canvas around the character's own 32, centred."""
    pal, out = palette(kind), []
    for f in sorted((SRC / kind / "Idle" / "animations" / anim / face).glob("*.png")):
        im = Image.open(f).convert("RGBA")
        c = Image.new("RGBA", (64, 64))
        c.alpha_composite(im, ((64 - im.width) // 2, (64 - im.height) // 2))
        out.append(quantise(c, pal))
    return out


def rest(kind, face):
    if kind == "hound" and face in TURN:
        return turn_rest(face)
    c = Image.new("RGBA", (64, 64))
    c.alpha_composite(rot(kind, face), (M, M))
    return quantise(c, palette(kind))


# ---- the hound's south and north (quality pass 1211, art review #6: they were a small cat standing up, its walk hardly moving): one
# four-legged picture each from PixelLab (src/hound_turn/, ids in ../prompts.md §6), quantised to the hound's own palette (palette() still
# reads the character's rotations, so the colours stay the east's). Every row is that picture moved by whole pixels, like the east.
# Review of the quality pass: the front-on south read as a small hooded figure (its tail curled over the head) and the north as a rearing
# one, so both rows are the same character's three-quarter turns (south-east, north-east), as the review proposed. The front-on pictures
# stay in src/hound_turn/ (south_07e88aa4.png, north_36b7cffb.png): putting their names back here (with their old TURN_* values in git)
# brings them back.
TURN = {"south": "south-east_07e88aa4.png", "north": "north-east_07e88aa4.png"}
# in the raw picture: the first row of the legs left of the split column, of those right of it, and the split column (south: the hind leg |
# both front legs; north: the hind legs under the rump | the far front leg)
TURN_LEGS = {"south": (22, 24, 14), "north": (25, 20, 19)}
TURN_HEAD = {"south": 22, "north": 12}  # the raw's last row of the head
TURN_MUZZLE = {"south": (18, 19, 27, 23), "north": (22, 8, 28, 12)}  # the muzzle's box (x0, y0, x1, y1) in the raw: its light stays muzzle


def turn_rest(face):
    raw = Image.open(SRC / "hound_turn" / TURN[face]).convert("RGBA")
    px = raw.load()
    for y in range(raw.height - 2, raw.height):  # rotate_image's grey ground strip
        for x in range(raw.width):
            r, g, b, a = px[x, y]
            if a and abs(r - g) < 14 and abs(g - b) < 14 and g > 60:
                px[x, y] = CLEAR
    c = Image.new("RGBA", (64, 64))
    c.alpha_composite(raw, (M, M))
    q = quantise(c, palette("hound"))
    po = q.load()
    mx0, my0, mx1, my1 = TURN_MUZZLE[face]
    for y in range(64):
        for x in range(64):
            p = po[x, y]
            if not p[3]:
                continue
            # the light patches off the muzzle (the mane's spikes): the spikes' bone (the elite turns the muzzle's colour to blood)
            if p[:3] == hexc("#d8d2c0") and not (M + mx0 <= x < M + mx1 and M + my0 <= y < M + my1):
                po[x, y] = hexc("#efe8d6") + (255,)
            elif p[:3] == hexc("#a9c04e"):
                po[x, y] = hexc("#dce87a") + (255,)  # the eyes as bright as the east's (glow 255)
    return q


def moved(im, dx, dy):
    out = Image.new("RGBA", im.size)
    out.paste(im, (dx, dy), im)
    return out


def remap(img, m, box=None):
    """Exact colour swap (hex -> hex), all at once, inside box (x0, y0, x1, y1) or everywhere."""
    mm = {hexc(a): hexc(b) for a, b in m.items()}
    x0, y0, x1, y1 = box or (0, 0, img.width, img.height)
    out = img.copy()
    px = out.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            p = px[x, y]
            if p[3] and p[:3] in mm:
                px[x, y] = mm[p[:3]] + (255,)
    return out


def drop_specks(im, upto=3):
    """Clears loose islands of at most `upto` px (a spit drop, a stray pixel)."""
    out = im.copy()
    px = out.load()
    seen = set()
    for y in range(out.height):
        for x in range(out.width):
            if px[x, y][3] and (x, y) not in seen:
                st, isl = [(x, y)], []
                seen.add((x, y))
                while st:
                    cx, cy = st.pop()
                    isl.append((cx, cy))
                    for nx in range(max(0, cx - 1), min(out.width, cx + 2)):
                        for ny in range(max(0, cy - 1), min(out.height, cy + 2)):
                            if px[nx, ny][3] and (nx, ny) not in seen:
                                seen.add((nx, ny))
                                st.append((nx, ny))
                if len(isl) <= upto:
                    for q in isl:
                        px[q] = CLEAR
    return out


def inflate(im, n, y0, y1, mid, xl, xr):
    """Swells the rows y0..y1 by up to n px on each side: columns xl and xr repeat, so the outline, the arms and what lies between the
    two (sores, the mouth) keep their own pixels. Everything above row mid rises (n + 1) / 2 px (mid repeats)."""
    W = im.width
    up = (n + 1) // 2
    tall = im.copy()
    tall.paste(im.crop((0, up, W, mid)), (0, 0))
    for k in range(up + 1):
        tall.paste(im.crop((0, mid, W, mid + 1)), (0, mid - up + k))
    top = y0 - up
    out = tall.copy()
    for y in range(top, y1 + 1):
        t = (y - top + 0.5) / (y1 - top + 1)
        e = round(n * (1 - (2 * t - 1) ** 2) ** 0.5)
        if e <= 0:
            continue
        row = tall.crop((0, y, W, y + 1))
        new = Image.new("RGBA", (W, 1))
        new.paste(row.crop((e, 0, xl, 1)), (0, 0))
        new.paste(row.crop((xl, 0, xl + 1, 1)).resize((e, 1)), (xl - e, 0))
        new.paste(row.crop((xl, 0, xr + 1, 1)), (xl, 0))
        new.paste(row.crop((xr, 0, xr + 1, 1)).resize((e, 1)), (xr + 1, 0))
        new.paste(row.crop((xr + 1, 0, W - e, 1)), (xr + 1 + e, 0))
        out.paste(new, (0, y))
    return out


def row0(kind, face):
    """The working canvas' row of the 32 cell's row 0 (to_cell puts the ground on the cell's last row)."""
    return ground(kind, face) - 32


def bands(im, top, cuts):
    """The picture cut into bands of rows, each moved by whole pixels: cuts = [(last row in the 32 cell, dx, dy), ...] from the top, the rest
    stays. An upper band lies over the lower ones. top = row0()."""
    parts, y = [], 0
    for last, dx, dy in cuts + [(63 - top, 0, 0)]:
        band = Image.new("RGBA", im.size)
        band.paste(im.crop((0, y, 64, top + last + 1)), (0, y))
        parts.append(moved(band, dx, dy))
        y = top + last + 1
    out = Image.new("RGBA", im.size)
    for b in reversed(parts):
        out.alpha_composite(b)
    return out


def breath(base, frac):
    """The heretics' idle: the head and shoulders 1 px down on columns 2-3."""
    b = base.getbbox()
    cut = b[1] + round((b[3] - b[1]) * frac)
    low = Image.new("RGBA", base.size)
    low.alpha_composite(base.crop((0, cut, base.width, base.height)), (0, cut))
    low.alpha_composite(base.crop((0, 0, base.width, cut)), (0, 1))
    return [base, base, low, low]


# ---- hound: one body per view (head, mane with its spikes, trunk), moved by whole pixels; only the legs and the tail differ from column to
# column. East = letter grids (hound_parts.py); south and north = the picture of turn_rest() cut into body and legs (hound_turned).
def hound_spikes(im):
    """Bone spikes out of the east's mane: on a generated frame (the death)."""
    mane, bone, dark = hexc("#4a3550"), hexc("#efe8d6") + (255,), hexc("#a39c8c") + (255,)
    out = im.copy()
    px, po = im.load(), out.load()
    cells = [(x, y) for y in range(64) for x in range(64) if px[x, y][3] and px[x, y][:3] == mane]
    x0 = min(x for x, _ in cells)
    edge = []
    for x in range(x0, 64):
        ys = [y for y in range(64) if px[x, y][3]]
        if ys and px[x, ys[0]][:3] == OUTLINE and px[x, ys[0] + 1][:3] == mane and px[x, ys[0] + 2][:3] == mane:
            edge.append((x, ys[0]))
    for x, y in edge[-2::-3][:3]:  # from the neck down to the back
        po[x, y], po[x - 1, y - 1], po[x, y + 1] = bone, bone, dark
    return out


def put(out, piece, face, dx=0, dy=0):
    """A letter piece of hound_parts, (x, y, rows) in the 32 cell, onto the working canvas."""
    for y, r in enumerate(piece[2], piece[1] + row0("hound", face) + dy):
        for x, c in enumerate(r, piece[0] + M + dx):
            if c != ".":
                out.putpixel((x, y), hexc(hp.PAL[c]) + (255,))


def hound_rest(face):
    base = rest("hound", face)
    if face == "east":
        put(base, hp.REST_SPIKES_E, face)
    return base


def turn_pose(base, face, lift_l=0, lift_r=0, dy=0, dx=0):
    """South / north: the standing picture with its left and right legs lifted (the foot off the ground, the leg shorter under the body)
    and the body above the legs dy lower (over the legs' tops) and dx aside. Each side of the split column has its own first leg row (a
    three-quarter view: the far legs start higher)."""
    first_l, first_r, split = TURN_LEGS[face]
    sx = M + split
    out = Image.new("RGBA", (64, 64))
    body = Image.new("RGBA", (64, 64))
    for x0, x1, y0, lift in ((0, sx, M + first_l, lift_l), (sx, 64, M + first_r, lift_r)):
        leg = base.crop((x0, y0 + lift, x1, 64))
        out.alpha_composite(leg, (x0, y0))
        body.paste(base.crop((x0, 0, x1, y0)), (x0, 0))
    out.alpha_composite(moved(body, dx, dy))
    return out


def put_raw(out, piece, dy=0):
    """A letter piece (x, y, rows) in the coordinates of a raw south / north picture onto the working canvas."""
    for y, r in enumerate(piece[2], piece[1] + M + dy):
        for x, c in enumerate(r, piece[0] + M):
            if c != ".":
                out.putpixel((x, y), hexc(hp.PAL[c]) + (255,))


def hound_turned(anim, face):
    """South and north: walk = the legs lifted by turns with the body bobbing; idle = the body breathing over the legs; hurt = the body
    thrown aside over planted feet; attack = crouch 1-2, held 3-4 (trembling), leap 5 (key), bite 6, land 7, stand; death = the legs fold
    under the sinking body, it slumps aside and the eyes go out."""
    base, top = hound_rest(face), row0("hound", face)
    first = min(TURN_LEGS[face][:2])
    neck = M + first - 1 - top  # the body's last row in the 32 cell
    side = -1  # both turns face right: thrown back, slumping, to the left
    if anim == "walk":
        return [turn_pose(base, face, *p) for p in hp.TURN_WALK]
    if anim == "idle":
        b = base.getbbox()
        return breath(base, (M + first - b[1]) / (b[3] - b[1]))
    if anim == "hurt":
        return [bands(base, top, [(neck, side * d, dy), (neck + 1, side * max(0, d - 1), 0), (neck + 2, side * max(0, d - 2), 0)])
                for d, dy in ((1, 0), (2, 1), (2, 1), (1, 1), (0, 1))] + [base]
    if anim == "attack":
        def crouch(d, dx=0):
            return turn_pose(base, face, 0, 0, d, dx)
        if face == "south":
            bite = crouch(1)
            put_raw(bite, hp.JAW_TURN_S, 1)
        else:  # from behind: the head ducks into the bite
            bite = bands(base, top, [(M + TURN_HEAD[face] - top, 0, 2)])
        return [base, crouch(1), crouch(2), crouch(2, 1), crouch(2, -1), moved(base, 0, -3), bite, crouch(1), base]
    # death: struck, the legs folding under the body (4 rows), lying with the body tipped aside; the eyes go out from the fourth column
    seq = [bands(base, top, [(neck, side, 0)])] + [turn_pose(base, face, 0, 0, d) for d in (1, 2, 3, 4)] + [turn_pose(base, face, 0, 0, 4, side)] * 2
    return seq[:3] + [remap(f, {"#dce87a": "#4a3550"}) for f in seq[3:]]


def hound_east(legs, dx=0, dy=0, tail=0, jaw=False):
    """The gallop's body at (dx, dy) on a set of legs; the tail's outer half `tail` px lower."""
    out = Image.new("RGBA", (64, 64))
    x, y, rows = hp.TAIL_E
    put(out, (x, y + tail, [r[:4] for r in rows]), "east", dx, dy)
    put(out, (x + 4, y, [r[4:] for r in rows]), "east", dx, dy)
    put(out, (1, 26, legs), "east", dx, dy)
    put(out, hp.BODY_E, "east", dx, dy)
    if jaw:
        put(out, hp.JAW_E, "east", dx, dy)
    return out


def hound_crouch(i, dx, tail):
    """The same body with its rump, loin and front at their own heights, on folded legs that stay on the ground."""
    (rump, loin, front), legs = hp.CROUCH_E[i]
    out = Image.new("RGBA", (64, 64))
    body = hound_east([], 0, 0, tail)
    put(out, (1, 26, legs), "east", dx)
    for x0, x1, dy in ((0, hp.CUTS_E[0], rump), (hp.CUTS_E[0], hp.CUTS_E[1], loin), (hp.CUTS_E[1], 48, front)):
        out.alpha_composite(body.crop((M + x0, 0, M + x1, 60)), (M + x0 + dx, dy))
    return out


def hound(anim, face):
    if face != "east":
        return hound_turned(anim, face)
    base, top = hound_rest(face), row0("hound", face)
    if anim == "idle":
        return breath(base, 0.6)
    if anim == "death":
        return [hound_spikes(s) for s in frames("hound", anim, face)]
    if anim == "hurt":  # the head and the mane thrown back and down, the feet stay
        side, far, neck = -1, 3, 20
        return [bands(base, top, [(neck, side * d, dy), (neck + 1, side * max(0, d - 1), 0), (neck + 2, side * max(0, d - 2), 0)])
                for d, dy in ((1, 0), (far, 1), (far, 1), (far - 1, 1), (0, 1))] + [base]
    if anim == "walk":
        return [hound_east(hp.LEGS_E[i], 0, hp.GALLOP_DY[i], hp.TAIL_DY[i]) for i in range(6)]
    # crouch 1-2, held 3-4 (trembling), leap 5 (key), bite 6, land 7-8
    return [base, hound_crouch(0, -1, 0), hound_crouch(1, -2, -1), hound_crouch(2, -3, -1), hound_crouch(2, -2, -2),
            hound_east(hp.LEGS_E[0], 1, -5, -1), hound_east(hp.LEGS_E[1], 3, 0, 0, True), hound_east(hp.STAND_E, 1, 1), base]


# ---- bloated: walk = skeleton-v3 template; swell, hurt = script; death = v3 "deflate" (the burst itself is fx burst)
# the last rows (32 cell) of the head and of the belly: the hurt throws them back by whole pixels, the generated one redrew the body turning away
FLESH = {"south": (16, 24, -1), "east": (16, 24, -1), "north": (13, 22, 1)}  # and the side it goes to
# rows that swell, the row that repeats, the two columns that repeat (beside the sores)
SWELL = {f: tuple(v + M for v in t) for f, t in {"south": (12, 21, 14, 11, 20), "east": (11, 20, 13, 12, 18), "north": (9, 18, 14, 13, 18)}.items()}
FLASH = {"#8ea64c": "#b4bf6e", "#b4bf6e": "#dce87a", "#6f8f3a": "#8ea64c", "#8a5fb0": "#b493cf"}


def bloated(anim, face):
    base = rest("bloated", face)

    def fat(n):
        return inflate(base, n, *SWELL[face])
    if anim == "idle":
        return breath(base, 0.5)
    if anim == "attack":  # 1, 2, 3 px wider, then two held columns flash, the widest one bursts (key)
        return [frames("bloated", "walk", face)[0], fat(1), fat(2), fat(3), remap(fat(3), FLASH), fat(4), remap(fat(5), FLASH)]
    if anim == "death":
        f = frames("bloated", "deflate", face)
        if face == "south":  # the model gave the sinking head wide white eyes: the standing head instead
            head = base.crop((11 + M, 6 + M, 21 + M, 13 + M))
            for k, (dx, dy) in {5: (2, 1), 6: (2, 2)}.items():
                f[k].alpha_composite(head, (11 + M + dx, 6 + M + dy))
        return [f[k] for k in {"south": [5, 6, 7, 7, 8, 8, 8], "east": [3, 5, 6, 7, 8, 8, 8], "north": [4, 5, 6, 7, 8, 8, 8]}[face]]
    if anim == "hurt":
        neck, belt, side = FLESH[face]
        return [bands(base, row0("bloated", face), [(neck, side * h, dy), (belt, side * b, 0), (belt + 1, side * (b // 2), 0)])
                for h, dy, b in ((2, 0, 1), (4, 1, 3), (3, 1, 2), (1, 1, 1), (-1, 0, -1))] + [base]
    return frames("bloated", anim, face)


# ---- root maw: only the death is generated motion. Bulb = rows up to BULB, the stalk leans under it, the roots never move.
BULB = {"south": 18 + M, "east": 17 + M, "north": 17 + M}
PUFF = {f: tuple(v + M for v in t) for f, t in {"south": (6, 17, 14, 13, 17), "east": (5, 16, 9, 12, 14), "north": (5, 16, 10, 13, 18)}.items()}
BACK = {"south": (0, -1), "east": (-1, 0), "north": (0, 1)}  # away from where it aims


def throat(im):
    """The wide-open mouth's black inside: dim olive at the rim, bright in the middle (the spit about to leave)."""
    out = im.copy()
    px, po = im.load(), out.load()
    inside = {(x, y) for y in range(9 + M, 17 + M) for x in range(12 + M, 21 + M) if px[x, y][3] and px[x, y][:3] in (OUTLINE, hexc("#3a2a22"))}
    for x, y in inside:
        def ring(r):
            return all((x + dx, y + dy) in inside for dx in range(-r, r + 1) for dy in range(-r, r + 1) if abs(dx) + abs(dy) <= r)
        po[x, y] = hexc("#dce87a" if ring(3) else "#a9c04e" if ring(2) else "#6f8f3a" if ring(1) else "#4f5a2c") + (255,)
    return out


# from behind the mouth never shows, so its lips fold back: its teeth come up behind the bulb's upper edge and fan out, the throat's light
# between them, and the bulb's rim catches it. (x, y in the 32 cell for a bulb at rest, rows); the bulb lies over them.
LIPS = {"k": "#19100f", "P": "#a87098", "i": "#a9c04e", "J": "#dce87a", "g": "#6f8f3a", "b": "#a39c8c", "c": "#d8d2c0"}
FAN = {"bud": (7, 5, [".......kkkk.......",
                      "...kk.kckkck.kk...",
                      "..kckgkckkckgkck..",
                      "..kcckiccccikcck..",
                      "...kbkiiJJiikbk...",
                      "....kPiiiiiiPk...."]),
       "open": (4, 3, ["...........kk...........",
                       "......kk..kcck..kk......",
                       ".....kcckgkcckgkcck.....",
                       "..kk.kcckikcckikcck.kk..",
                       ".kcckgkccikcckicckgkcck.",
                       ".kccckikbciJJicbkikccck.",
                       "..kbcckiiiJJJJiiikccbk..",
                       "...kbbkiJJJJJJJJikbbk...",
                       "....kPiJJJJJJJJJJiPk....",
                       "...kPPPiiJJJJJJiiPPPk...",
                       "...kPPPPPPPPPPPPPPPPk..."]),
       "spit": (3, 3, ["...........J..J...........",
                       "......kk..JJ..JJ..kk......",
                       "..kk..kck..JJJJ..kck..kk..",
                       ".kcckkkcckiJJJJikcckkkcck.",
                       "..kbcckkbciJJJJicbkkccbk..",
                       "....kbbkiiJJJJJJiikbbk....",
                       "......kPiiJJJJJJiiPk......",
                       ".....kPPPiiiiiiiiPPPk....."])}
RIM = {"dim": ("#6f8f3a", None), "lit": ("#a9c04e", "#6f8f3a"), "bright": ("#dce87a", "#a9c04e")}


def lit_rim(bulb, rim):
    """The light over the bulb's upper edge: its outline there and, when strong, the pixels under it."""
    edge, under = RIM[rim]
    out = bulb.copy()
    px, po = bulb.load(), out.load()
    b = bulb.getbbox()
    upper = [(x, y) for y in range(b[1], (b[1] + b[3]) // 2 - 1) for x in range(b[0], b[2]) if px[x, y][3]]
    line = {(x, y) for x, y in upper if not px[x, y - 1][3] or not px[x - 1, y][3] or not px[x + 1, y][3]}
    for x, y in line:
        po[x, y] = hexc(edge) + (255,)
        if under and (x, y + 1) not in line and px[x, y + 1][3]:
            po[x, y + 1] = hexc(under) + (255,)
    return out


def maw(face, dx=0, dy=0, swell=0, mouth="rest", fan=None, rim=None):
    """The plant with its bulb moved by (dx, dy). mouth: rest / closed / open (the generated attack's mouth on the same bulb; the
    back view never shows one)."""
    base, b = rest("root", face), BULB[face]
    src = base
    if mouth != "rest" and face != "north":
        src = drop_specks(frames("root", "attack_" + face[0], face)[{"closed": 2, "open": 8}[mouth]])
        if mouth == "open" and face == "south":
            src = throat(src)
            src.paste(base.crop((0, b - 1, 64, b + 1)), (0, b - 1))  # the open chin dripped two rows down
    bulb = Image.new("RGBA", (64, 64))
    bulb.alpha_composite(remap(src, RECOLOUR_BULB).crop((0, 0, 64, b + 1)))
    if swell:
        bulb = inflate(bulb, swell, *PUFF[face])
    if rim:
        bulb = lit_rim(bulb, rim)
    if fan:
        x0, y0, rows = FAN[fan]
        back = Image.new("RGBA", (64, 64))
        for y, r in enumerate(rows, y0 + row0("root", face) - (swell + 1) // 2):
            for x, c in enumerate(r, x0 + M):
                if c != ".":
                    back.putpixel((x, y), hexc(LIPS[c]) + (255,))
        back.alpha_composite(bulb)
        bulb = back
    out = Image.new("RGBA", (64, 64))
    for y in range(b + 1, 64):  # the stalk leans: the full shift right under the bulb, none from the fifth row down
        out.paste(base.crop((0, y, 64, y + 1)), (round(dx * max(0.0, 1 - (y - b - 1) / 4)), y))
    for y in range(b + 1 + dy, b + 1):  # raised bulb: the stalk's top row fills the gap
        out.paste(base.crop((0, b + 1, 64, b + 2)), (dx, y))
    out.alpha_composite(moved(bulb, dx, dy))
    return out


def root(anim, face):
    bx, by = BACK[face]
    ax, ay = (1, 0) if by else (0, 1)  # the held shake runs across the aim
    if anim == "idle":
        return [maw(face, d) for d in (0, 1, 0, -1)]
    if anim == "walk":  # it never walks: the same sway in six columns, so a shared walk index never runs out
        return [maw(face, d) for d in (0, 1, 1, 0, -1, -1)]
    if anim == "attack" and face == "north":  # the same beats from behind: the teeth fan out 2-4, the rim flickers in the hold
        return [maw(face), maw(face, 0, 1, 0, rim="dim"), maw(face, 0, 2, 1, fan="bud", rim="lit"),
                maw(face, 1, 2, 2, fan="open", rim="bright"), maw(face, -1, 2, 2, fan="open", rim="lit"),
                maw(face, 0, -2, fan="spit", rim="bright"), maw(face, 0, -2, fan="bud", rim="lit"), maw(face, 0, -1, rim="dim"), maw(face)]
    if anim == "attack":  # lean back 1, swell 2, held 3-4 (shaking), spit 5 (key), 6, back to rest 7-8
        return [maw(face), maw(face, bx, by, 0, "closed"), maw(face, 2 * bx, 2 * by, 1, "closed"),
                maw(face, 2 * bx + ax, 2 * by + ay, 2, "closed"), maw(face, 2 * bx - ax, 2 * by - ay, 2, "closed"),
                maw(face, -2 * bx, -2 * by, 0, "open"), maw(face, -2 * bx, -2 * by, 0, "open"), maw(face, -bx, -by), maw(face)]
    if anim == "hurt":
        return [maw(face, bx, by, 0, "closed"), maw(face, 2 * bx, 2 * by, 0, "closed"), maw(face, 2 * bx, 2 * by, 0, "closed"),
                maw(face, -bx, -by), maw(face, bx, by), maw(face)]
    f = frames("root", "death", face)
    fall = [bulb_fallen(f[k], face, i) for i, k in enumerate([2, 3, 4, 5, 5, 7, 7])]
    if face == "east":  # the drooping mouth turned into an eye: the bulb sinks by script, then lies on its teeth
        fall = [maw(face, 1, 0, 0, "closed"), maw(face, 2, 1, 0, "closed"), maw(face, 3, 3, 0, "closed")] + [fall[3]] * 4
    return fall


def bulb_fallen(im, face, i):
    """The death's bulb in mauve: above the stalk in column 0, then everything right of the neck."""
    if i == 0:
        return remap(im, RECOLOUR_BULB, (0, 0, 64, BULB[face] + 1))
    x = {1: 14, 2: 15}.get(i, 16) + M
    y = {1: 20, 2: 22}.get(i, 31) + M
    return remap(im, RECOLOUR_BULB, (x, 0, 64, y))


MAKERS = {"hound": hound, "bloated": bloated, "root": root}
ANIMS = {"walk": (6, 32), "idle": (4, 32), "hurt": (6, 32), "death": (7, 32), "attack": (None, 64)}
# HereticArt jumps from the hold to the key: the hound's key is the leap (5), the bite is the next column
KEYS = {"hound": ({"lunge": 5}, [3, 4]), "bloated": ({"burst": 6}, [4, 5]), "root": ({"release": 5}, [3, 4])}


def ground(kind, face):
    """Lowest row + 1 the standing / walking figure reaches: every animation of a direction is cut on this one."""
    b = rest(kind, face).getbbox()[3]
    if kind == "root" or kind == "hound" and face in TURN:  # the hound's south and north: every column stands on the picture's feet
        return b
    return max([b] + [f.getbbox()[3] for f in frames(kind, "walk", face)])


def to_cell(im, kind, face, cell):
    """The working canvas into the cell: x kept, the ground on feet_y. A lying body that would leave a 32 cell moves up just enough."""
    im = moved(im, 0, 48 - ground(kind, face))
    if cell == 64:
        return im
    im = moved(im, 0, min(0, 48 - im.getbbox()[3]))
    b = im.getbbox()
    assert b[0] >= M and b[2] <= 48 and b[1] >= M, ("clipped", kind, face, b)
    return im.crop((M, M, 48, 48))


def sheet(rows, cell):
    n = len(rows[0])
    s = Image.new("RGBA", (cell * n, cell * 3))
    for y, r in enumerate(rows):
        assert len(r) == n, (len(r), n)
        for x, f in enumerate(r):
            s.alpha_composite(f, (x * cell, y * cell))
    return s


def emissive(img, glow):
    g = {hexc(k): v for k, v in glow.items()}
    out = Image.new("RGBA", img.size)
    px, po = img.load(), out.load()
    for y in range(img.height):
        for x in range(img.width):
            if px[x, y][3] and px[x, y][:3] in g:
                po[x, y] = (g[px[x, y][:3]],) * 3 + (255,)
    return out


# R84 (사람이 정함, art review 12-11: the violets and pastels read as cute; brief §4: no bright violet): every violet or mauve pixel that does
# not glow (hue MURK_HUE, saturation at least MURK_MIN_S) goes darker and muddier, on the plain and the elite sheets alike. The glowing ones
# (the _emissive mask, made before this) and the bone, olive and blood colours stay.
MURK_HUE = (250.0, 345.0)
MURK_MIN_S = 0.12
MURK_S = 0.7
MURK_V = 0.8


def murk(img, mask):
    import colorsys
    out = img.copy()
    px, pm = out.load(), mask.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if not p[3] or pm[x, y][3]:
                continue
            h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in p[:3]))
            if MURK_HUE[0] <= h * 360 <= MURK_HUE[1] and s >= MURK_MIN_S:
                r, g, b = colorsys.hsv_to_rgb(h, s * MURK_S, v * MURK_V)
                px[x, y] = (round(r * 255), round(g * 255), round(b * 255), 255)
    return out


def save(img, name):
    (OUT / name).parent.mkdir(exist_ok=True)
    img.save(OUT / name)


def report(kind, anim, rows):
    """Opaque pixels of every column against the standing figure: no column may grow or lose the body (the swell only grows)."""
    for face, r in zip(FACES, rows):
        n0 = sum(p[3] > 0 for p in rest(kind, face).get_flattened_data())
        print(f"  {kind:8}{anim:7}{face:6}", " ".join(f"{100 * sum(p[3] > 0 for p in f.get_flattened_data()) // n0:4}%" for f in r))


# ---- measure: the pieces that must not change, as boxes (x0, y0, x1, y1) of the 32 cell in the sheet's own column 0 of idle or walk
PIECES = {("hound", "south"): {"head": ("idle", (18, 13, 27, 24))},  # the south-east turn's head (review of the quality pass)
          ("hound", "east"): {"head": ("idle", (20, 9, 28, 19)), "spikes+mane": ("walk", (14, 11, 23, 24)), "trunk": ("walk", (8, 21, 22, 25))},
          ("hound", "north"): {"head+spikes": ("idle", (14, 5, 28, 15))},  # the north-east turn's
          ("bloated", "south"): {"head": ("idle", (11, 10, 20, 17)), "belly": ("idle", (11, 18, 20, 25))},
          ("bloated", "east"): {"head": ("idle", (9, 9, 22, 17)), "belly": ("idle", (19, 18, 24, 24))},
          ("bloated", "north"): {"head": ("idle", (10, 8, 22, 14)), "back": ("idle", (11, 15, 20, 22))},
          ("root", "south"): {"bulb": ("idle", (8, 8, 24, 21)), "roots": ("idle", (4, 26, 30, 32))},
          ("root", "east"): {"bulb": ("idle", (8, 8, 24, 20)), "roots": ("idle", (4, 26, 30, 32))},
          ("root", "north"): {"bulb": ("idle", (8, 8, 24, 20)), "roots": ("idle", (4, 26, 30, 32))}}
# meant to change: the bloated one swells and flashes, the root's bulb closes its mouth, swells and spits, the crouching hound's trunk bends
# (rump, loin and front are the same pixels at their own heights), a breath covers the belly's top row
MEANT = {("hound", "attack"): ("trunk",), ("bloated", "idle"): ("belly", "back"), ("bloated", "attack"): ("head", "belly", "back"),
         ("root", "attack"): ("bulb",), ("root", "hurt"): ("bulb",)}


def measure(folder=OUT):
    """Per column of walk, idle, hurt and attack: how much of each piece is found unchanged at its best whole-pixel offset, and that offset. Then
    per attack how many pixels of the silhouette, and how many glowing ones, differ from standing in the second held column. Writes
    measure_f01.txt; measure(Path(...)) runs on another folder (an older set) and writes nothing."""
    lines, bad = [], []

    def cell(im, size, i, j):
        o = (size - 32) // 2
        c = Image.new("RGBA", (96, 96))
        c.paste(im.crop((i * size, j * size, (i + 1) * size, (j + 1) * size)), (32 - o, 32 - o))
        return c
    for kind in KINDS:
        sh = {a: Image.open(folder / f"{kind}_f01_{a}.png").convert("RGBA") for a in ("walk", "idle", "hurt", "attack")}
        for j, face in enumerate(FACES):
            for name, (ref, box) in PIECES[kind, face].items():
                px = cell(sh[ref], 32, 0, j).load()
                piece = {(x + 32, y + 32): px[x + 32, y + 32] for x in range(box[0], box[2]) for y in range(box[1], box[3]) if px[x + 32, y + 32][3]}
                for a, im in sh.items():
                    size, got = ANIMS[a][1], []
                    if ref == "walk" and a in ("idle", "hurt"):
                        continue  # another pose: the standing body
                    for i in range(im.width // size):
                        q = cell(im, size, i, j).load()
                        got.append(max((sum(q[x + dx, y + dy] == c for (x, y), c in piece.items()), -abs(dx) - abs(dy), dx, dy)
                                       for dx in range(-7, 8) for dy in range(-7, 10)))
                    share = [100 * g[0] // len(piece) for g in got]
                    meant = name in MEANT.get((kind, a), ())
                    if a == "attack":
                        check = share[1:KEYS[kind][1][1] + 1] if ref == "walk" else share[:KEYS[kind][1][1] + 1]
                    else:
                        check = share
                    line = f"{kind:8}{face:6}{a:7}{name:12}" + " ".join(f"{s:3}%({g[2]:+},{g[3]:+})" for s, g in zip(share, got)) + (" meant" if meant else "")
                    lines.append(line)
                    if not meant and min(check) < 95:
                        bad.append(line)
            hold = KEYS[kind][1][1]
            glow = Image.open(folder / f"{kind}_f01_attack_emissive.png").convert("RGBA")
            at = [list(cell(im, 64, i, j).get_flattened_data()) for im in (sh["attack"], glow) for i in (0, hold)]
            shape = sum((p[3] > 0) != (q[3] > 0) for p, q in zip(at[0], at[1]))
            light = sum(q[3] > 0 and p != q for p, q in zip(at[2], at[3]))
            lines.append(f"{kind:8}{face:6}warning column {hold}: {shape} px of the silhouette, {light} glowing px differ from standing")
    if folder == OUT:
        (OUT / "measure_f01.txt").write_text("\n".join(lines) + "\n", encoding="utf8", newline="\n")
    print(len(lines), "lines measured,", len(bad), "with a piece under 95%")
    print("\n".join(bad))
    return lines


# ---- vfx strips: vfx_workbench grids (src/vfx/<name>.png + .json) -> one row
FX = {"pool": {"loop": True, "fps": 10, "radius": 20, "anchor": [24, 22], "layer": "ground"},
      "pool_big": {"loop": True, "fps": 10, "radius": 34, "anchor": [38, 34], "layer": "ground"},  # an elite's
      "pool_clear": {"loop": False, "fps": 20, "radius": 20, "anchor": [28, 32], "layer": "ground"},
      "pool_clear_big": {"loop": False, "fps": 20, "radius": 34, "anchor": [42, 44], "layer": "ground"},
      "burst": {"loop": False, "fps": 20, "radius": 32, "anchor": [46, 43], "layer": "air"},
      "root_dug": {"loop": False, "fps": 20, "radius": 16, "anchor": [24, 26], "layer": "air"},
      "spit": {"loop": True, "fps": 10, "anchor": [15, 8], "points": "east", "layer": "air"},
      "spit_hit": {"loop": False, "fps": 20, "anchor": [18, 16], "layer": "air"}}

POOL_FX = ("pool", "pool_big")
# The burst's ring by the frame: how far out (px), how wide, its colour as the bought strip had it. That one was drawn as seen aslant from above (BOUGHT_RING, its
# half width and height with the dark line): on the ground, which the game's camera sees aslant itself, it is a circle, and ends where the burst does
# (Config.HERETIC_KINDS, burst_radius_px).
BURST_RING = [None, (21, 3, "#dce87a"), (28, 3, "#dce87a"), (32, 2, "#a9c04e"), None, None, None, None]
BOUGHT_RING = [None, (22, 20), (29, 27), (33, 30)]
BURST_RING_CELL = 68


def ringless(cell, half):
    """A frame of the burst without its ring, a line of a px with a dark one on either side. What it touched keeps its own dark edge."""
    out = cell.copy()
    w, h = cell.size
    mx, my = FX["burst"]["anchor"]
    dark = hexc("#19100f")

    def body(x, y):
        return 0 <= x < w and 0 <= y < h and out.getpixel((x, y))[3] > 0 and out.getpixel((x, y))[:3] != dark

    ring = [(x, y) for x in range(w) for y in range(h) if math.hypot((x + 0.5 - mx) / half[0], (y + 0.5 - my) / half[1]) > 1 - 3 / half[1]]
    for q in ring:
        out.putpixel(q, (0, 0, 0, 0))
    edge = [(x, y) for x, y in ring if body(x + 1, y) or body(x - 1, y) or body(x, y + 1) or body(x, y - 1)]
    for q in edge:
        out.putpixel(q, dark + (255,))
    for x, y in [(x, y) for x in range(w) for y in range(h) if out.getpixel((x, y)) == dark + (255,)]:
        if not any(body(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
            out.putpixel((x, y), (0, 0, 0, 0))
    return out


def burst_ring():
    s = Image.new("RGBA", (BURST_RING_CELL * len(BURST_RING), BURST_RING_CELL))
    mid = (BURST_RING_CELL - 1) / 2
    for k, fr in enumerate(BURST_RING):
        if fr is None:
            continue
        r, wide, colour = fr
        for y in range(BURST_RING_CELL):
            for x in range(BURST_RING_CELL):
                d = r + 0.5 - math.hypot(x - mid, y - mid)      # px in from the ring's outer edge
                if -1 <= d < wide + 1:
                    s.putpixel((k * BURST_RING_CELL + x, y), hexc(colour if 0 <= d < wide else "#19100f") + (255,))
    return s


def fx_strips():
    out = {}
    for name, m in FX.items():
        meta = json.loads((SRC / "vfx" / f"{name}.json").read_text(encoding="utf8"))
        img = Image.open(SRC / "vfx" / f"{name}.png").convert("RGBA")
        cells = [f["frame"] for f in meta["frames"]]
        w, h, n = cells[0]["w"], cells[0]["h"], len(cells)
        s = Image.new("RGBA", (w * n, h))
        for k, c in enumerate(cells):
            s.alpha_composite(img.crop((c["x"], c["y"], c["x"] + w, c["y"] + h)), (k * w, 0))
        if name == "burst":  # the gore chunks start stacked on one spot: the flash covers them in the first frame
            s.paste(remap(s.crop((0, 0, w, h)), {c: "#f4f3c0" for c in ("#3b1f4d", "#5e2d7a", "#8a5fb0", "#b493cf")}), (0, 0))
        s.putalpha(s.getchannel("A").point(lambda a: 255 if a >= 128 else 0))
        if name == "burst":
            for k, half in enumerate(BOUGHT_RING):
                if half is not None:
                    s.paste(ringless(s.crop((k * w, 0, k * w + w, h)), half), (k * w, 0))
            save(burst_ring(), "vfx/burst_ground_f01.png")
            out["burst_ground"] = {"file": "vfx/burst_ground_f01.png", "frame": [BURST_RING_CELL] * 2, "frames": n, "loop": False, "fps": m["fps"],
                                   "radius": m["radius"], "anchor": [BURST_RING_CELL // 2] * 2, "layer": "ground"}
        if name in POOL_FX:
            s = pool_paint.paint(s, w)
        elif name.startswith("pool_clear"):
            s = pool_paint.clearing(s, w)
        save(s, f"vfx/{name}_f01.png")
        out[name] = {"file": f"vfx/{name}_f01.png", "frame": [w, h], "frames": n, **m}
        if name in POOL_FX:  # the rim and the bubbles read in the dark (how far it hurts), like the burning ground
            save(emissive(s, pool_paint.LIT), f"vfx/{name}_f01_emissive.png")
            out[name]["emissive"] = f"vfx/{name}_f01_emissive.png"
    return out


def build():
    man = {"_": "타락 3종 새 화풍 f01 (R75). 배치는 heretics_f01.json과 같다: 줄 = south, east, north; west = east 좌우 반전. 64칸 동작: (16, 16)에 32칸, "
                "칸 0 = 걷기 첫 장, 재생은 first_column부터. key = 게임이 행동하는 칸(0부터 센 칸 번호), hold = 겨누는 동안 반복해도 되는 칸. 사냥개의 key는 도약(5), bite = 무는 칸(6). elite = 같은 배치의 정예 색. "
                "emissive = 빛 마스크(A 255 = 빛남, RGB = 세기). 뿌리 입은 걷지 않는다(walk = 흔들기). fx의 anchor = 그 칸에서 바닥(맞는) 자리. 만든 곳: "
                "assets/concept/03-pixel/fable-corrupted/src/build.py",
           "rows": FACES, "west": "mirror east", "kinds": {}, "fx": {}}
    for kind, cfg in KINDS.items():
        anims, cols = {}, set()
        for anim, (count, cell) in ANIMS.items():
            rows = [MAKERS[kind](anim, face) for face in FACES]
            report(kind, anim, rows)
            s = remap(sheet([[to_cell(f, kind, face, cell) for f in r] for face, r in zip(FACES, rows)], cell), cfg["recolour"])
            n = s.width // cell
            assert count in (None, n), (kind, anim, n)
            name = f"{kind}_f01_{anim}"
            glow = emissive(s, GLOW[kind])
            save(murk(s, glow), name + ".png")  # R84
            save(murk(remap(s, cfg["elite"]), glow), name + "_elite.png")
            save(glow, name + "_emissive.png")
            first = 1 if cell == 64 else 0
            anims[anim] = {"file": name + ".png", "elite": name + "_elite.png", "emissive": name + "_emissive.png", "cell": cell,
                           "columns": n, "first_column": first, "frames": n - first, "feet_y": 47 if cell == 64 else 31,
                           "loop": anim in ("walk", "idle")}
            if anim == "attack":
                anims[anim]["key"], anims[anim]["hold"] = KEYS[kind]
                if kind == "hound":
                    anims[anim]["bite"] = 6
            cols |= {p[:3] for p in murk(s, glow).get_flattened_data() if p[3]}
        man["kinds"][kind] = {"anims": anims}
        print(kind, len(cols), "colours", " ".join(sorted(map(hexs, cols))))
    man["fx"] = fx_strips()
    (OUT / "corrupted_f01.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n", encoding="utf8", newline="\n")


def contact():
    """contact_<kind>.png (and _elite): every sheet at 3x on the dungeon 2 floor."""
    tile = Image.open(REPO / "game" / "art" / "fable" / "dungeon2" / "tiles_dungeon2_f01.png").convert("RGBA").crop((32, 32, 48, 48))
    for kind in KINDS:
        for suffix in ("", "_elite"):
            ims = [Image.open(OUT / f"{kind}_f01_{a}{suffix}.png") for a in ANIMS]
            g = Image.new("RGBA", (max(i.width for i in ims), sum(i.height for i in ims)))
            for y in range(0, g.height, 16):
                for x in range(0, g.width, 16):
                    g.paste(tile, (x, y))
            y = 0
            for i in ims:
                g.alpha_composite(i, (0, y))
                y += i.height
            save(g.resize((g.width * 3, g.height * 3), Image.NEAREST), f"contact_{kind}{suffix}.png")


def contact_1x():
    """contact_f01_1x.png: every sheet (left plain, right elite) and every effect strip at 1x on the floor; contact_vfx.png: the strips at 3x."""
    tile = Image.open(REPO / "game" / "art" / "fable" / "dungeon2" / "tiles_dungeon2_f01.png").convert("RGBA").crop((32, 32, 48, 48))

    def floor(w, h):
        g = Image.new("RGBA", (w, h))
        for y in range(0, h, 16):
            for x in range(0, w, 16):
                g.paste(tile, (x, y))
        return g
    strips = [Image.open(OUT / f"vfx/{n}_f01.png") for n in FX]
    fx = floor(max(s.width for s in strips), sum(s.height + 4 for s in strips))
    y = 0
    for s in strips:
        fx.alpha_composite(s, (0, y))
        y += s.height + 4
    save(fx.resize((fx.width * 3, fx.height * 3), Image.NEAREST), "contact_vfx.png")
    small, big = [a for a in ANIMS if a != "attack"], 576
    kh = 96 * len(small) // 2 + 192  # the four 32 px sheets two by two, the attack below
    g = floor(big * 2, kh * len(KINDS) + fx.height)
    for i, kind in enumerate(KINDS):
        for e, suffix in enumerate(("", "_elite")):
            for j, a in enumerate(small):
                g.alpha_composite(Image.open(OUT / f"{kind}_f01_{a}{suffix}.png"), (big * e + 240 * (j % 2), kh * i + 96 * (j // 2)))
            g.alpha_composite(Image.open(OUT / f"{kind}_f01_attack{suffix}.png"), (big * e, kh * i + 96 * len(small) // 2))
    g.alpha_composite(fx, (0, kh * len(KINDS)))
    save(g, "contact_f01_1x.png")


def gifs():
    """preview_<kind>.gif: walk, idle, attack (held columns twice) and hurt, rows south / east / north, 2x, 10 fps on the floor."""
    tile = Image.open(REPO / "game" / "art" / "fable" / "dungeon2" / "tiles_dungeon2_f01.png").convert("RGBA").crop((32, 32, 48, 48))
    for kind in KINDS:
        s = {a: Image.open(OUT / f"{kind}_f01_{a}.png") for a in ANIMS}
        h0, h1 = KEYS[kind][1]
        n = s["attack"].width // 64
        play = {"walk": [0, 1, 2, 3, 4, 5], "idle": [0, 1, 2, 3], "hurt": [0, 1, 2, 3, 4, 5],
                "attack": list(range(1, h0)) + [h0, h1] * 3 + list(range(h1 + 1, n)) + [0] * 4}
        out = []
        for k in range(36):
            g = Image.new("RGBA", (160, 144))
            for y in range(0, g.height, 16):
                for x in range(0, g.width, 16):
                    g.paste(tile, (x, y))
            for i, a in enumerate(("walk", "idle", "attack", "hurt")):
                cell, x = (64, 64) if a == "attack" else (32, {"walk": 0, "idle": 32, "hurt": 128}[a])
                seq = play[a]
                c = seq[(k // (2 if a == "idle" else 1)) % len(seq)]
                for r in range(3):
                    f = s[a].crop((c * cell, r * cell, c * cell + cell, r * cell + cell))
                    if cell == 64:
                        f = f.crop((0, 4, 64, 52))
                    g.alpha_composite(f, (x, r * 48 + (0 if cell == 64 else 12)))
            out.append(g.resize((320, 288), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
        out[0].save(OUT / f"preview_{kind}.gif", save_all=True, append_images=out[1:], duration=100, loop=0, disposal=2)


def copy_game():
    (GAME / "vfx").mkdir(parents=True, exist_ok=True)
    names = ["corrupted_f01.json"] + [f"{k}_f01_{a}{s}.png" for k in KINDS for a in ANIMS for s in ("", "_elite", "_emissive")]
    names += [f"vfx/{n}_f01.png" for n in [*FX, "burst_ground"]] + [f"vfx/{n}_f01_emissive.png" for n in POOL_FX]
    for n in names:
        shutil.copyfile(OUT / n, GAME / n)
    print("copied", len(names), "files to", GAME.relative_to(REPO))


if __name__ == "__main__":
    build()
    measure()
    contact()
    contact_1x()
    gifs()
    if "--copy" in sys.argv:
        copy_game()
