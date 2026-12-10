# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==13.0.0"]
# ///
"""재기(../measure_f01.txt): 불꽃 밑동, 그림 자리, 바닥이 격자로 보이는 정도, 등불 아래 구리와 철.

실행: uv run -q --python 3.13 assets/concept/04-env/fable-dungeon1/src/measure.py <stage.gd가 새 그림으로 찍은 폴더> <옛 그림(--old)으로 찍은 폴더>
"""
import colorsys, sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent
REPO = OUT.parents[3]
TILES = REPO / "game" / "art" / "tiles"
lines = []


def say(text):
    lines.append(text)
    print(text)


def lum(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]


say("불꽃: 도는 네 칸에서 똑같은 아래 줄 수 / 칸 높이, 칸마다 보이는 픽셀 수, 밑줄의 왼쪽~오른쪽 (다섯째 칸은 꺼진 불씨)")
for name in ("flame_heretic_large_f01", "flame_heretic_small_f01", "flame_torch_f01"):
    im = Image.open(OUT / f"{name}.png").convert("RGBA")
    w, h = im.width // 5, im.height
    f = [im.crop((i * w, 0, i * w + w, h)) for i in range(5)]
    same = 0
    while same < h and len({c.crop((0, h - 1 - same, w, h - same)).tobytes() for c in f[:4]}) == 1:
        same += 1
    count = [sum(1 for p in c.getchannel("A").tobytes() if p) for c in f]
    base = [c.crop((0, h - 1, w, h)).getchannel("A").getbbox() for c in f[:4]]
    say(f"  {name}: {same}/{h}줄, 픽셀 {count}, 밑줄 {[(b[0], b[2] - 1) for b in base]}")

say("그림: 캔버스, 보이는 상자 (마지막 줄 = 닿는 줄)")
for name in ("heretic_shrine_f01", "heretic_shrine_broken_f01", "exit_f01", "exit2_f01", "wall_torch_f01"):
    im = Image.open(OUT / f"{name}.png").convert("RGBA")
    b = im.getchannel("A").getbbox()
    alpha = set(im.getchannel("A").tobytes())
    say(f"  {name}: {im.size[0]}x{im.size[1]}, x {b[0]}-{b[2] - 1}, y {b[1]}-{b[3] - 1}, 알파 {sorted(alpha)}")


def hash01(x, y):  # WangTable.hash01
    h = (x * 374761393 + y * 668265263) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
    h ^= h >> 16
    return (h & 0xffffff) / 16777216.0


def room(sheet, at, var):
    """15x11칸 바닥: 바탕 4/7, 변형 셋 1/7씩 (fable-dungeon2 prompts.md와 같은 재기)."""
    base = sheet.crop((at[0], at[1], at[0] + 16, at[1] + 16))
    pics = [base] + [var.crop((i * 16, 0, i * 16 + 16, 16)) for i in range(3)]
    out = Image.new("RGB", (15 * 16, 11 * 16))
    for y in range(11):
        for x in range(15):
            r = hash01(x, y) * 7
            out.paste(pics[0 if r < 4 else int(r) - 3].convert("RGB"), (x * 16, y * 16))
    return out


def self_corr(im, dx, dy):
    g = [[lum(im.getpixel((x, y))) for x in range(im.width)] for y in range(im.height)]
    a = [g[y][x] for y in range(im.height - dy) for x in range(im.width - dx)]
    b = [g[y + dy][x + dx] for y in range(im.height - dy) for x in range(im.width - dx)]
    ma, mb = sum(a) / len(a), sum(b) / len(b)
    cov = sum((p - ma) * (q - mb) for p, q in zip(a, b))
    return cov / (sum((p - ma) ** 2 for p in a) * sum((q - mb) ** 2 for q in b)) ** 0.5


def floor_at(json_path):
    import json
    for t in json.loads(json_path.read_text(encoding="utf8"))["tileset_data"]["tiles"]:
        if set(t["corners"].values()) == {"lower"}:
            b = t["bounding_box"]
            return b["x"], b["y"]


say("바닥이 격자로 보이는 정도: 15x11칸을 게임과 같은 해시로 깔고 16px 옆 / 아래의 자기 자신과 견준 상관(1 = 완전한 격자), 명암 표준편차")
for label, folder, stem, boxes in (("옛 던전 1", TILES, "tiles_dungeon_v02", "tiles_dungeon_v01"), ("새 던전 1", OUT, "tiles_dungeon1_f01", "tiles_dungeon1_f01")):
    im = room(Image.open(folder / f"{stem}.png"), floor_at(folder / f"{boxes}.json"), Image.open(folder / f"{stem}_var.png"))
    g = [lum(p) for p in zip(*[iter(im.tobytes())] * 3)]
    m = sum(g) / len(g)
    say(f"  {label}: {self_corr(im, 16, 0):.2f} / {self_corr(im, 0, 16):.2f}, 표준편차 {(sum((v - m) ** 2 for v in g) / len(g)) ** 0.5:.1f}, 평균 {m:.0f}")

if len(sys.argv) > 2:
    say("광맥: 등불 하나(38, 39)를 놓은 게임 화면(1배, 던전 어둠)에서 칸마다(벽 윗면의 밝은 테 아래) 가장 밝은 픽셀 20개의 평균. 세 곳 모두 등불에서 4칸쯤")
    for label, folder in (("옛 그림", sys.argv[2]), ("새 그림", sys.argv[1])):
        im = Image.open(Path(folder) / "ore_lantern.png").convert("RGB")
        for ore, cells in (("구리", [(34, 41), (35, 41), (36, 41)]), ("철", [(42, 39), (42, 40), (42, 41)]), ("그냥 벽", [(35, 42), (36, 42), (41, 42)])):
            px = []
            for cx, cy in cells:
                x0, y0 = (cx - 38) * 16 + im.width // 2, (cy - 38) * 16 + im.height // 2
                tile = [im.getpixel((x, y)) for y in range(y0 + 5, y0 + 16) for x in range(x0, x0 + 16)]
                px += sorted(tile, key=lum, reverse=True)[:20]
            mean = [sum(p[i] for p in px) / len(px) for i in range(3)]
            h, s, v = colorsys.rgb_to_hsv(*[c / 255 for c in mean])
            say(f"  {label} {ore}: RGB {[round(c) for c in mean]}, 밝기 {lum(mean):.0f}, 색상 {h * 360:.0f}도, 채도 {s:.2f}")

(OUT / "measure_f01.txt").write_text("\n".join(lines) + "\n", encoding="utf8", newline="\n")
