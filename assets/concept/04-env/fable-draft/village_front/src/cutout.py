# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Outline-bounded cut-out from our own reference image.

Flood-fills from the crop border (4-connected) through pixels that are NOT dark outline pixels,
clears them, then keeps the largest 8-connected opaque component (plus components that touch it).
Usage: cutout.py <ref.png> <out_dir> <spec.json>
spec: {"name": {"box": [x0,y0,x1,y1], "dark": 70, "erase": [[x0,y0,x1,y1],...] (crop coords),
        "seeds": [[x,y],...] extra flood seeds in crop coords, "keep_all": false}}
"""
import json, sys
from collections import deque
from pathlib import Path
from PIL import Image

ref = Image.open(sys.argv[1]).convert("RGBA"); out = Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
spec = json.loads(Path(sys.argv[3]).read_text(encoding="utf-8"))

def lum(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]

for name, s in spec.items():
    x0, y0, x1, y1 = s["box"]
    im = ref.crop((x0, y0, x1, y1)); w, h = im.size; px = im.load()
    dark = s.get("dark", 70)
    for (a, b, c, d) in s.get("erase", []):
        for y in range(max(0, b), min(h, d)):
            for x in range(max(0, a), min(w, c)):
                px[x, y] = (0, 0, 0, 0)
    is_out = [[lum(px[x, y]) < dark for x in range(w)] for y in range(h)]
    cleared = [[False] * w for _ in range(h)]
    q = deque()
    seeds = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
    seeds += [tuple(p) for p in s.get("seeds", [])]
    for (x, y) in seeds:
        if 0 <= x < w and 0 <= y < h and not is_out[y][x] and not cleared[y][x]:
            cleared[y][x] = True; q.append((x, y))
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not cleared[ny][nx] and not is_out[ny][nx]:
                cleared[ny][nx] = True; q.append((nx, ny))
    from PIL import ImageDraw
    def poly_mask(polys):
        m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m)
        for p in polys:
            d.polygon([(a - x0, b - y0) for a, b in p], fill=255, outline=255)
        return m.load()
    protect = poly_mask(s["protect"]) if s.get("protect") else None
    limit = poly_mask(s["limit"]) if s.get("limit") else None
    orig = im.copy().load()
    for y in range(h):
        for x in range(w):
            if cleared[y][x] or (limit is not None and not limit[x, y]):
                px[x, y] = (0, 0, 0, 0)
            if protect is not None and protect[x, y]:
                px[x, y] = orig[x, y]
    # keep the largest 8-connected component unless keep_all
    if not s.get("keep_all", False):
        seen = [[False] * w for _ in range(h)]; comps = []
        for y in range(h):
            for x in range(w):
                if px[x, y][3] and not seen[y][x]:
                    st = [(x, y)]; seen[y][x] = True; c = []
                    while st:
                        cx, cy = st.pop(); c.append((cx, cy))
                        for dx in (-1, 0, 1):
                            for dy in (-1, 0, 1):
                                nx, ny = cx + dx, cy + dy
                                if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3]:
                                    seen[ny][nx] = True; st.append((nx, ny))
                    comps.append(c)
        comps.sort(key=len, reverse=True)
        keep = set(map(tuple, comps[0])) if comps else set()
        min_keep = s.get("min_keep", 10**9)
        for c in comps[1:]:
            if len(c) >= min_keep:
                keep |= set(c)
        for y in range(h):
            for x in range(w):
                if px[x, y][3] and (x, y) not in keep:
                    px[x, y] = (0, 0, 0, 0)
    im.save(out / f"{name}.png")
    bb = im.getbbox()
    print(name, im.size, "bbox", bb)
