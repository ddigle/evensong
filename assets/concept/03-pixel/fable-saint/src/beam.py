"""십자 빛기둥(cross) 그림. build.py가 부른다. 길이 128, 폭 16(규칙의 8 + 8)을 그대로 채운다.
beam = 동쪽, 시작이 왼쪽 끝(몸 쪽). 남·서·북은 90도 돌리기·뒤집기라 픽셀이 그대로다.
beam_diag = 같은 빛기둥을 남동 45도로 직접 그린 것(X 모양 차례용. 동쪽 그림을 45도 돌리면 픽셀이 깨진다). 나머지 대각선은 좌우·상하 뒤집기."""
import math
from PIL import Image

LENGTH, WIDTH, FRAMES = 128, 16, 6  # 6 frames x 3 ticks = the 18 ticks it is shown
DIAG, DIAG_AT = 104, (6, 6)  # the diagonal's cell, and the beam's start in it
#          half width, how deep the edge waves, half of the pale core
SHAPE = [(8.0, 0.0, 4.2), (8.0, 1.2, 3.2), (8.0, 2.0, 2.6), (7.0, 2.4, 1.8), (5.0, 2.4, 0.9), (3.0, 2.2, 0.0)]
RGB = {"k": (0x19, 0x10, 0x0f), "u": (0x3b, 0x1f, 0x4d), "v": (0x5e, 0x2d, 0x7a), "w": (0x8a, 0x5f, 0xb0), "h": (0x6f, 0x8f, 0x3a), "j": (0xa9, 0xc0, 0x4e),
       "J": (0xdc, 0xe8, 0x7a), "Y": (0xf4, 0xf3, 0xc0)}


def colour(u, v, f):
    """u px along the beam, v px off its line."""
    if not 0 <= u < LENGTH:
        return None
    half, wave, core = SHAPE[f]
    side = 1 if v >= 0 else -1
    s = math.sin(math.tau * (u / 21 - f * 0.37) + side) * 0.6 + math.sin(math.tau * (u / 9.5 - f * 0.61) + 2.1 * side) * 0.4
    half -= wave * (0.5 + 0.5 * s)
    d = math.hypot(max(0.0, u + 0.5 - (LENGTH - WIDTH / 2)), v)  # the far end is round
    if d > half:
        return None
    if f == 5 and math.sin(math.tau * (u / 26 + 0.2)) < -0.35:  # the last frame breaks up
        return None
    edge = half - d
    if edge < 1:
        return "k"
    strand = 4.6 * math.sin(math.tau * (u / 34 - f / 6)) * min(1, half / 8)
    if 1 <= f <= 4 and abs(v - strand) < 1.1 and d > core * 0.5:
        return "w" if math.cos(math.tau * (u / 34 - f / 6)) > 0 else "v"
    if edge < 2.2:
        return "v"
    if d < core * 0.5:
        return "Y"
    if d < core:
        return "J"
    return "j" if d < core + 1.4 else "h"


def strips():
    s = Image.new("RGBA", (LENGTH * FRAMES, WIDTH))
    g = Image.new("RGBA", (DIAG * FRAMES, DIAG))
    r = math.sqrt(0.5)
    for f in range(FRAMES):
        for y in range(WIDTH):
            for x in range(LENGTH):
                c = colour(x, y + 0.5 - WIDTH / 2, f)
                if c:
                    s.putpixel((f * LENGTH + x, y), RGB[c] + (255,))
        for y in range(DIAG):
            for x in range(DIAG):
                dx, dy = x + 0.5 - DIAG_AT[0], y + 0.5 - DIAG_AT[1]
                c = colour((dx + dy) * r, (dy - dx) * r, f)
                if c:
                    g.putpixel((f * DIAG + x, y), RGB[c] + (255,))
    return s, g
