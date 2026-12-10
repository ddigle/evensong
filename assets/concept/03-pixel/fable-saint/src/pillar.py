"""보스 2 방의 기둥 4상태(32x64씩 한 줄: 성함, 금 감, 크게 금 감, 밑동 + 잔해). build.py가 부른다. 원본 pillar_raw_b.png(id는 ../prompts.md).
보스 1 기둥(game/world/pillar_art.gd)과 같은 칸·발점: 불투명한 맨 아랫줄 y 61, 가운데 x 16. 상태는 모두 성한 그림 하나에서 만든다.
glint = 빛이 없을 때 금을 읽게 하는 밝은 턱과 깨진 면만 남긴 같은 배치의 그림(보스 1은 이것을 불투명도 0.55로 덧그린다)."""
from pathlib import Path
from PIL import Image

SRC = Path(__file__).resolve().parent
W, H = 32, 64
HEX = {"k": "#19100f", "K": "#2e241f", "O": "#3f342c", "N": "#54473b", "R": "#6b5e4f", "P": "#857765", "L": "#9f917d", "M": "#bbae98", "Q": "#d2c8b2",
       "u": "#3b1f4d", "v": "#5e2d7a", "w": "#8a5fb0", "g": "#4f5a2c", "h": "#6f8f3a"}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for k, v in HEX.items()}
KEY = {v: k for k, v in RGB.items()}
SIDES = ((1, 0), (-1, 0), (0, 1), (0, -1))

ROOTS = [[(4, 56), (6, 55), (7, 52), (10, 51), (11, 48), (14, 47), (16, 44), (18, 44), (20, 40)],
         [(27, 57), (25, 56), (24, 53), (21, 53), (20, 50), (18, 49)]]
CRACKS_1 = [[(18, 13), (17, 17), (19, 21), (17, 26), (18, 31)], [(12, 4), (14, 7), (13, 11)], [(13, 30), (12, 34), (14, 38), (13, 42)]]
CRACKS_2 = [[(11, 17), (13, 21), (11, 26)], [(20, 33), (18, 37), (19, 41)], [(19, 3), (20, 8)]]  # and CRACKS_1 2 px wide
CHIPS = [(9, 21, 2, 5), (20, 27, 3, 5), (7, 5, 3, 4), (21, 14, 2, 3), (9, 35, 2, 4), (23, 4, 2, 3)]  # x, y, w, h knocked out of the edges
STUB_TOP = {9: 44, 10: 41, 11: 38, 12: 36, 13: 37, 14: 39, 15: 41, 16: 40, 17: 38, 18: 41, 19: 43, 20: 42, 21: 44, 22: 45}
RUBBLE = [(1, 47, [".kkkkk..", "kQMLLPk.", "kMLLPRNk", "kLPPRNNk", ".kRRNNk.", "..kkkk.."]),
          (18, 54, ["...kkkkkk...", ".kkQMMMMLkk.", "kQMMLLLLPPNk", "kLPPPRRRNNNk", "kPRRRRNNNNOk", ".kkRNNNNOkk.", "...kkkkkk..."]),
          (25, 45, [".kkk.", "kMLPk", "kLRNk", ".kkk."]), (0, 56, [".kkk.", "kMLPk", "kPRNk", ".kkk."]), (8, 57, [".kk.", "kMPk", "kRNk", ".kk."]),
          (27, 51, ["kkk", "kLk", "kkk"])]


def line(path):
    """The pixels of a polyline, joined only through the four sides."""
    out = [path[0]]
    for a, b in zip(path, path[1:]):
        x, y = a
        n = abs(b[0] - a[0]) + abs(b[1] - a[1])
        for i in range(1, n + 1):
            want = (a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
            if abs(want[0] - x) > abs(want[1] - y):
                x += 1 if want[0] > x else -1
            else:
                y += 1 if want[1] > y else -1
            out.append((x, y))
    return out


def intact():
    im = Image.open(SRC / "pillar_raw_b.png").convert("RGBA")
    rows = [[KEY[im.getpixel((x, y))[:3]] if im.getpixel((x, y))[3] >= 128 else None for x in range(W)] for y in range(H)]
    for y, k in zip(range(42, 49), (22, 23, 24, 25, 26, 25, 26)):  # the lowest drum as plain as the others (the generated one was fluted and speckled)
        rows[y][9:23] = rows[k][9:23]
    for y in range(37, 49):
        for x in [*range(0, 9), *range(23, W)]:
            if y < 48 or not 7 <= x <= 24:
                rows[y][x] = None
    g = {}
    for y, r in enumerate([r for i, r in enumerate(rows) if i not in (15, 24, 34)]):  # 64 rows -> the 61 of boss 1's pillar
        g.update({(x, y + 1): c for x, c in enumerate(r) if c})
    for path in ROOTS:
        body = line(path)
        thick = {q for x, y in body for q in ((x, y), (x + 1, y), (x, y + 1))}
        for x, y in thick:
            for i, j in SIDES:
                if (x + i, y + j) in g and (x + i, y + j) not in thick:
                    g[(x + i, y + j)] = "k"
        for p in thick:
            g[p] = "u"
        for i, p in enumerate(body):
            g[p] = "w" if i % 6 < 2 else "v"
    return {p: c for p, c in g.items() if p[1] <= 61}


def rim(g, holes):
    """The edge of what was knocked out, outlined again."""
    for x, y in holes:
        for i, j in SIDES:
            if (x + i, y + j) in g and (x + i, y + j) not in holes:
                g[(x + i, y + j)] = "k"


def cracked(g, paths, glint, wide=1):
    for path in paths:
        px = [(x + i, y) for x, y in line(path) for i in range(wide)]
        for p in px:
            if p in g:
                g[p] = "k"
        for x, y in px:  # the ledge on the side away from the light catches it
            q = (x + 1, y)
            if q in g and q not in px and g[q] != "k":
                g[q] = "Q" if y % 5 < 2 else "M"
                glint.add(q)


def states():
    whole = intact()
    out = [(whole, set())]
    one, lit = dict(whole), set()
    cracked(one, CRACKS_1, lit)
    out.append((one, lit))
    two, lit = dict(whole), set()
    cracked(two, CRACKS_1, lit, 2)
    cracked(two, CRACKS_2, lit)
    holes = {(x + i, y + j) for x, y, w, h in CHIPS for i in range(w) for j in range(h)}
    for p in holes:
        two.pop(p, None)
    rim(two, holes)
    cut = 19  # the joint under the first drum: what is above it has slipped 1 px
    two = {**{p: c for p, c in two.items() if p[1] > cut}, **{(x + 1, y): c for (x, y), c in two.items() if y <= cut}}
    out.append((two, {((x + 1) if y <= cut else x, y) for x, y in lit}))
    stub, lit = {}, set()
    for (x, y), c in whole.items():
        top = STUB_TOP.get(x, 47)
        if y >= top:
            stub[(x, y)] = "k" if y == top and x in STUB_TOP else c
            if x in STUB_TOP and top < y <= top + 3 and x not in (9, 22):
                stub[(x, y)] = "QML"[y - top - 1]
                lit.add((x, y))
    for x0, y0, rows in RUBBLE:
        for j, r in enumerate(rows):
            for i, c in enumerate(r):
                if c != ".":
                    stub[(x0 + i, y0 + j)] = c
                    lit.discard((x0 + i, y0 + j))
                    if c == "Q":
                        lit.add((x0 + i, y0 + j))
    out.append((stub, lit))
    return out


def sheets():
    s, glint = Image.new("RGBA", (W * 4, H)), Image.new("RGBA", (W * 4, H))
    for n, (g, lit) in enumerate(states()):
        for (x, y), c in g.items():
            assert 0 <= x < W and 1 <= y <= 61, (n, x, y)
            s.putpixel((n * W + x, y), RGB[c] + (255,))
        for x, y in lit:
            if g.get((x, y), "k") != "k":
                glint.putpixel((n * W + x, y), RGB[g[(x, y)]] + (255,))
    return s, glint
