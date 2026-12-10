"""던전 1의 벽·바닥 칸을 그린다(build.py가 부른다). 칸은 이중 격자의 모서리 값(W 벽, f 벽 앞면, F 바닥)만으로 정해지고, 무늬가 모두 16 px 주기라 이웃이 늘 맞는다.

  바닥      밟아 다진 마른 무덤 흙(build.py의 EARTH와 변형)
  벽 윗면   던전 2 벽 윗면의 바위 무늬(fable-dungeon2 t1_5)에서 보라 뿌리를 빼고 갈색으로 옮긴 것
  벽 앞면   새로 그린 돌쌓기(STONES: 크기가 다른 돌, 위는 밝고 아래로 갈수록 어둡다). 세로 24 px, 벽 윗면 끝에서 시작(Config.FACE_TOP_PX, FACE_HEIGHT_PX)
  가장자리  벽 둘레의 다듬은 테두리 돌과 바깥 어두운 선, 앞면 발치와 벽 동쪽의 그늘
"""
from PIL import Image

T = 16
FACE_TOP = 3      # Config.FACE_TOP_PX: the face starts this far below the wall tile's centre row (y = 3 of the display cell)
FACE_H = 24       # Config.FACE_HEIGHT_PX
NORTH = 11        # where a wall's top starts below the floor north of it (8 + FACE_TOP)


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))


# ramps, dark to light. The floor's steps are half steps near its base, so trodden earth stays quiet.
FLOOR = [hexc(h) for h in ("#32261f", "#3f3128", "#4d3d31", "#5a4839", "#655241", "#6d5947", "#745f4c", "#7b6652", "#846e59", "#937c65", "#a89278")]
TOP = [hexc(h) for h in ("#1f1611", "#2a1f18", "#36291f", "#433327", "#523f30")]
ROCK = [hexc(h) for h in ("#1f1611", "#33261c", "#473525", "#5c4530", "#73573b", "#8b6c49", "#a5845a", "#c0a274")]
LINE = ROCK[0]
F_BASE = 6        # the floor's main step in FLOOR

# wobble of the edges, 16 px long so every neighbour fits
WX = [0, 0, 0, 1, 1, 1, 0, 0, 0, -1, -1, -1, 0, 0, 0, 0]
WY = [0, 0, 0, 0, 1, 1, 0, 0, 0, 0, -1, -1, -1, 0, 0, 0]
FOOT = [0, 0, 1, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1, 1, 1, 0]
JOINTS = {2, 8, 13}  # where the rim stones meet, along an edge

# the face: a bright lip, then rough stones of different sizes: (x, y, width, height, main step in ROCK), 16 px round. The last column and
# row of each is its joint.
STONES = [(0, 3, 9, 7, 5), (9, 3, 7, 5, 4), (9, 8, 7, 6, 5), (0, 10, 4, 4, 4), (4, 10, 5, 4, 3), (2, 14, 8, 5, 4), (10, 14, 8, 5, 3),
          (0, 19, 6, 4, 3), (6, 19, 7, 4, 2), (13, 19, 3, 4, 3)]
# single pixels on top: chips, pits and worn edges (x, y, step)
CHIPS = [(3, 6, 4), (4, 6, 4), (6, 4, 6), (12, 5, 3), (13, 10, 4), (11, 11, 6), (6, 16, 3), (7, 16, 3), (13, 16, 2), (5, 11, 4), (3, 21, 2),
         (9, 20, 3), (1, 12, 3), (14, 9, 6), (8, 15, 5)]


def _face():
    f = [[1] * T for _ in range(FACE_H)]
    for x in range(T):
        f[0][x] = 7 if x not in (3, 4, 9, 14) else 6
        f[1][x] = 5 if x not in (4, 9, 10) else 4
        f[2][x] = 2
    for x0, y0, w, h, m in STONES:
        r, b = w - 2, h - 2  # the last column and row of the stone itself
        for j in range(h):
            for i in range(w):
                if i > r or j > b:
                    s = 1 if m > 2 else 0
                elif (i, j) in ((0, 0), (r, 0), (0, b), (r, b)) and w > 4:
                    s = max(m - 2, 1)
                elif j == 0:
                    s = m + 1
                elif j == b or i == r:
                    s = m - 1
                else:
                    s = m
                f[y0 + j][(x0 + i) % T] = s
    for x, y, s in CHIPS:
        f[y][x] = s
    f[FACE_H - 1] = [0] * T
    return f


FACE = _face()


def classify(cols, x, y):
    """The kind of pixel (x, y) of a display cell whose columns are cols = (left, right), each (upper, lower) corner: 'T' wall top, 'A' wall
    face (with its row), 'F' floor. Works a few pixels outside the cell too (the corners go on)."""
    c = cols[0] if x < 8 + WX[y % T] else cols[1]
    up, down = c
    if up == "W":
        if down == "W" or y < FACE_TOP:
            return "T"
        return ("A", y - FACE_TOP)
    if up == "f":
        v = y + T - FACE_TOP
        if v < FACE_H + (FOOT[x % T] if down == "F" else 0):
            return ("A", min(v, FACE_H - 1))
        return "T" if down == "W" else "F"
    if down == "W" and y >= NORTH + WY[x % T]:
        return "T"
    return "F"


def cell(corners, floor, top):
    """A 16x16 tile: corners = 'NW NE SW SE' letters (W f F), floor / top = 16x16 index pictures (steps of FLOOR / TOP)."""
    nw, ne, sw, se = corners
    cols = ((nw, sw), (ne, se))
    lo, hi = -4, T + 4
    m = {(x, y): classify(cols, x, y) for x in range(lo, hi) for y in range(lo, hi)}

    def kind(x, y):
        return m.get((x, y), "F")[0]
    for _ in range(2):  # worn corners: a top's or a face's pixel with floor on two sides goes
        cut = [(x, y) for x in range(lo + 1, hi - 1) for y in range(lo + 1, hi - 1) if
               (kind(x, y) == "T" and kind(x, y - 1) == "F" and (kind(x - 1, y) == "F" or kind(x + 1, y) == "F"))
               or (kind(x, y) == "A" and kind(x, y + 1) == "F" and (kind(x - 1, y) == "F" or kind(x + 1, y) == "F"))]
        for q in cut:
            m[q] = "F"
    img = Image.new("RGBA", (T, T))
    for y in range(T):
        for x in range(T):
            k = kind(x, y)
            if k == "F":
                c = floor_colour(kind, floor, x, y)
            elif k == "T":
                c = top_colour(kind, top, x, y)
            else:
                c = face_colour(kind, m[(x, y)][1], x, y)
            img.putpixel((x, y), c + (255,))
    return img


def floor_colour(kind, floor, x, y):
    if kind(x - 1, y) != "F" or kind(x + 1, y) != "F" or kind(x, y + 1) == "T":
        return LINE  # the dark line round a wall
    if kind(x, y - 1) != "F":
        return FLOOR[0]  # right under a face
    s = floor[y][x]
    if kind(x, y - 2) == "A":
        s -= 4
    elif kind(x, y - 3) == "A" or kind(x - 2, y) != "F":
        s -= 2  # the shade at a face's foot and east of a wall
    return FLOOR[max(s, 1)]


def top_colour(kind, top, x, y):
    """A rim of dressed stones round the wall's top, then the rock."""
    def gap(dx, dy):
        for i in range(1, 4):
            if kind(x + dx * i, y + dy * i) != "T":
                return i - 1
        return 9
    n, w, e, s = gap(0, -1), gap(-1, 0), gap(1, 0), gap(0, 1)
    d = min(n, w, e, s)
    if d > 2:
        return TOP[top[y][x]]
    along = x if min(n, s) <= min(w, e) else y
    joint = along % T in JOINTS
    if d == 2:
        return TOP[0] if (along % T) not in (5, 6, 11) else TOP[1]
    step = (4 if d == 0 else 3) if e == d and d not in (n, w) else (5 if d == 0 else 4)
    if s == d and s <= 1:  # the lip above a face: the face's own first rows are the bright ones
        step = 4 if d == 0 else 3
    return ROCK[max(step - (2 if joint else 0), 1)]


def face_colour(kind, v, x, y):
    s = FACE[v][x % T]
    if kind(x - 1, y) == "T" or kind(x - 2, y) == "T":
        s -= 1  # the wall beside it stands out: its shade
    if kind(x - 1, y) == "F":
        s += 1 if s > 1 else 0
    if kind(x + 1, y) == "F":
        s -= 1
    return ROCK[min(max(s, 0), len(ROCK) - 1)]


COLUMNS = [("F", "F"), ("W", "W"), ("W", "f"), ("f", "F"), ("f", "W"), ("F", "W")]
KEYS = [a[0] + b[0] + a[1] + b[1] for a in COLUMNS for b in COLUMNS]  # every corner key a cave can make (36), as NW NE SW SE
