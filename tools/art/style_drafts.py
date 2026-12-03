# /// script
# dependencies = ["pillow"]
# ///
"""PixelLab 19차 화풍 시안: 캐릭터를 내려받아 비교판(정렬·맵 목업·걷기)을 만든다.

쓰기: uv run --python 3.14.6 tools/art/style_drafts.py <작업 폴더> <게임 스크린샷 480x270>
작업 폴더에 ZIP을 풀고 drafts_*.png/gif를 쓴다. 스크린샷(1배, 제단 근처)에서 밝은 풀 한 칸 (300,196)을 떼어 배경으로 쓴다.
결과는 assets/concept/03-pixel/style_drafts_v01_*로 옮겼다.
"""
import io, os, sys, zipfile, urllib.request
from PIL import Image, ImageDraw, ImageFont

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
SHOT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "tf", "ours_altar.png")
OUT = os.path.join(ROOT, "drafts")
REPO = "C:/Dev/evensong"
FONT = ImageFont.truetype("C:/Windows/Fonts/malgunbd.ttf", 22)
FONT_S = ImageFont.truetype("C:/Windows/Fonts/malgun.ttf", 16)

DIRS = {
    "A": ("A 아기자기 정석", "키 ~22px · 2등신 · 밝은 채도", {
        "paladin": "b34cdd22-3232-4f36-8011-46570bbfc9d8",
        "cleric": "921f51f9-04cd-41f5-9cbc-0ee279aa2b88",
        "miner": "eb3b9435-c582-4076-babf-e2eca7058318"}),
    "B": ("B 땅딸막 협동", "키 ~30px · 큰 머리 · 굵은 외곽선", {
        "paladin": "1988762d-30a5-4d06-85b9-dae2af69e5ff",
        "cleric": "378bc967-886b-4bf8-b7ae-8f7c7ad7a955",
        "miner": "85cf14cc-9ee6-4223-91af-95a5f91473dc"}),
    "C": ("C 고밀도 따뜻함", "키 ~37px · 3등신 · 부드러운 명암", {
        "paladin": "26826cc0-1f2a-4cc2-93f4-2f102a6824f4",
        "cleric": "7cdda4b3-ebb5-42f6-ab22-2b96aeace666",
        "miner": "1a718d75-e4ab-48da-9687-14575093b85b"}),
    "D": ("D 음울한 중세", "키 ~33px · 3등신 · 탁한 흙빛", {
        "paladin": "c84fa3d2-9f99-4d57-8965-82fb20666122",
        "cleric": "fe1bd57b-ee4d-4255-af8b-5b439f9f667b",
        "miner": "0ae14f97-b5a0-4489-916d-7efe93b73d26"}),
    "E": ("E 망토 실루엣", "키 ~29px · 망토·두건 실루엣", {
        "paladin": "95c787e1-d280-483e-ae99-8559da2edda2",
        "cleric": "00e1b1d6-ddf6-4680-9f0b-3174a557bc9f",
        "miner": "e6873068-6e16-4544-ae97-5354f781a52e"}),
}
ROLES = ["paladin", "cleric", "miner"]
FACES = ["south", "east", "north"]


def fetch(cid):
    d = os.path.join(OUT, cid)
    if not os.path.isdir(d) or "--refresh" in sys.argv:
        data = urllib.request.urlopen(f"https://api.pixellab.ai/mcp/characters/{cid}/download").read()
        zipfile.ZipFile(io.BytesIO(data)).extractall(d)
    return d


def find(d, *parts):
    for r, _, fs in os.walk(d):
        p = r.replace("\\", "/")
        for f in fs:
            full = p + "/" + f
            if all(x in full for x in parts):
                yield full


def rotation(cid, face):
    d = fetch(cid)
    return Image.open(next(find(d, "rotations/", face + ".png"))).convert("RGBA")


def walk(cid, face):
    d = fetch(cid)
    fs = sorted(f for f in find(d, "animations/", f"/{face}/", "frame_"))
    return [Image.open(f).convert("RGBA") for f in fs]


def trim(img):
    bb = img.getbbox()
    return img.crop(bb) if bb else img


# ---- our current sprites (base body + signature layers), 1x
def ours():
    walk_sheet = Image.open(f"{REPO}/game/art/chars/base_body_v02_walk.png").convert("RGBA")
    shield = Image.open(f"{REPO}/game/art/chars/sig_paladin_shield_v01.png").convert("RGBA")
    pick = Image.open(f"{REPO}/game/art/chars/sig_miner_pickaxe_v01.png").convert("RGBA")
    halo = Image.open(f"{REPO}/game/art/chars/sig_cleric_halo_v01.png").convert("RGBA")
    res = {}
    for i, face in enumerate(FACES):
        body = walk_sheet.crop((0, i * 32, 32, i * 32 + 32))
        p = body.copy(); p.alpha_composite(shield.crop((0, i * 32, 32, i * 32 + 32)))
        c = Image.new("RGBA", (32, 38)); c.alpha_composite(body, (0, 6)); c.alpha_composite(halo, (10, 1))
        m = body.copy()
        layer = pick.crop((i * 32, 0, i * 32 + 32, 32))
        if face == "north":
            m.alpha_composite(layer)
        else:
            m2 = layer.copy(); m2.alpha_composite(m); m = m2
        res[face] = {"paladin": p, "cleric": c, "miner": m}
    frames = {f: [walk_sheet.crop((k * 32, i * 32, k * 32 + 32, i * 32 + 32)) for k in range(6)]
              for i, f in enumerate(FACES)}
    for f, i in (("south", 0), ("east", 1)):
        frames[f] = [fr.copy() for fr in frames[f]]
        for k, fr in enumerate(frames[f]):
            fr.alpha_composite(shield.crop((k * 32, i * 32, k * 32 + 32, i * 32 + 32)))
    return res, frames


def label(draw, xy, text, sub=None, fill=(240, 230, 210)):
    draw.text(xy, text, font=FONT, fill=fill)
    if sub:
        draw.text((xy[0], xy[1] + 28), sub, font=FONT_S, fill=(190, 180, 160))


def lineup(cur):
    S = 4
    cell = 44 * S
    labw = 260
    rows = [("현재", "키 ~30px · 모두 같은 몸", None)] + [(v[0], v[1], v[2]) for v in DIRS.values()]
    W = labw + cell * 9 + 40
    H = 50 + len(rows) * (cell + 16)
    img = Image.new("RGBA", (W, H), (34, 30, 28, 255))
    d = ImageDraw.Draw(img)
    for j, role in enumerate(["팔라딘", "성직자", "광부"]):
        d.text((labw + j * cell * 3 + cell * 1.2, 12), role, font=FONT, fill=(240, 220, 160))
    for r, (name, sub, ids) in enumerate(rows):
        y0 = 50 + r * (cell + 16)
        d.rectangle((0, y0 - 6, W, y0 + cell + 6), fill=(44, 40, 36) if r % 2 else (38, 34, 31))
        label(d, (16, y0 + cell // 2 - 26), name, sub)
        for j, role in enumerate(ROLES):
            for k, face in enumerate(FACES):
                spr = cur[face][role] if ids is None else rotation(ids[role], face)
                spr = trim(spr)
                big = spr.resize((spr.width * S, spr.height * S), Image.NEAREST)
                x = labw + (j * 3 + k) * cell + (cell - big.width) // 2
                y = y0 + cell - big.height
                img.alpha_composite(big, (x, y))
    img.save(os.path.join(ROOT, "drafts_lineup_4x.png"))


def background(w, h):
    shot = Image.open(SHOT).convert("RGBA")
    patch = shot.crop((300, 196, 316, 212))
    bg = Image.new("RGBA", (w, h))
    for x in range(0, w, 16):
        for y in range(0, h, 16):
            bg.alpha_composite(patch, (x, y))
    altar = Image.open(f"{REPO}/game/art/env/altar_v04.png").convert("RGBA")
    bg.alpha_composite(altar, (w // 2 - altar.width // 2, 6))
    return bg


def mockups(cur):
    S = 3
    w, h = 160, 96
    tiles = []
    rows = [("현재", None)] + [(v[0], v[2]) for v in DIRS.values()]
    for name, ids in rows:
        bg = background(w, h)
        spots = [(30, 90), (62, 92), (100, 90), (130, 92)]
        sprites = [cur["south"][r] for r in ROLES] if ids is None else [rotation(ids[r], "south") for r in ROLES]
        sprites.append(cur["south"]["paladin"] if ids is not None else None)
        for (x, fy), spr in zip(spots, sprites):
            if spr is None:
                continue
            t = trim(spr)
            bg.alpha_composite(t, (x - t.width // 2, fy - t.height))
        big = bg.resize((w * S, h * S), Image.NEAREST)
        c = Image.new("RGBA", (big.width, big.height + 40), (34, 30, 28, 255))
        c.alpha_composite(big, (0, 40))
        ImageDraw.Draw(c).text((8, 6), name + ("" if ids is None else "  (오른쪽 끝 = 현재 팔라딘, 크기 비교)"), font=FONT_S, fill=(240, 230, 210))
        tiles.append(c)
    cols = 2
    tw, th = tiles[0].size
    sheet = Image.new("RGBA", (tw * cols + 12, th * 3 + 12), (20, 18, 16, 255))
    for i, t in enumerate(tiles):
        sheet.alpha_composite(t, ((i % cols) * (tw + 12), (i // cols) * (th + 6)))
    sheet.save(os.path.join(ROOT, "drafts_map_3x.png"))


def walks(cur_frames):
    S = 4
    cell = 44 * S
    labw = 260
    rows = [("현재", cur_frames)]
    for v in DIRS.values():
        cid = v[2]["paladin"]
        rows.append((v[0], {f: walk(cid, f) for f in ("south", "east")}))
    n = 6
    frames = []
    for k in range(n):
        img = Image.new("RGBA", (labw + cell * 2 + 20, 20 + len(rows) * cell), (34, 30, 28, 255))
        d = ImageDraw.Draw(img)
        for r, (name, fr) in enumerate(rows):
            y0 = 10 + r * cell
            d.text((16, y0 + cell // 2 - 14), name, font=FONT, fill=(240, 230, 210))
            for j, face in enumerate(("south", "east")):
                seq = fr[face]
                if not seq:
                    continue
                f = seq[k % len(seq)]
                # keep a fixed crop box across frames so motion is visible
                box = Image.new("RGBA", f.size); box.alpha_composite(f)
                big = box.resize((box.width * S, box.height * S), Image.NEAREST)
                if big.width > cell:
                    off = (big.width - cell) // 2
                    big = big.crop((off, big.height - cell, off + cell, big.height))
                img.alpha_composite(big, (labw + j * cell + (cell - big.width) // 2, y0 + cell - big.height))
        frames.append(img.convert("P", palette=Image.ADAPTIVE))
    frames[0].save(os.path.join(ROOT, "drafts_walk_4x.gif"), save_all=True, append_images=frames[1:], duration=120, loop=0, disposal=2)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    cur, cur_frames = ours()
    lineup(cur)
    mockups(cur)
    walks(cur_frames)
    print("ok")
