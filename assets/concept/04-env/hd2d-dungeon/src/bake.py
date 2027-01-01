# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow", "numpy"]
# ///
"""HD-2D: the dungeons' solids (pillars, shrine, ways out, what lies on the floor and in the walls) as meshes with pixel textures, for game/view3d (Solids3D, file "dungeon").

  uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/hd2d-dungeon/src/bake.py

The meshes and textures are made by oak-village/src/mesh3d.py; out come game/art/hd2d/dungeon.{png,bin,json}, laid out as solids.* is, without
the heights, and dungeon_fine.png, the same atlas four times as fine (finer.py). The keys are those of the modules' ALL.
"""
import gzip, json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent; sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE.parents[1] / "oak-village/src"), str(HERE)]
import mesh3d  # noqa: E402  (before the modules: it imports oak-village's own bake)
import exits, finer, kit, pillars, ray, shrine  # noqa: E402
del kit.SLOTS[1:], kit.SHINES[1:]             # room in the palette of 256 for one more module: a mesh takes its colours from the ramps' rgb, not from their slots
import relics  # noqa: E402

AT, OUT = mesh3d.AT, mesh3d.OUT
TALL = ray.BMID / math.cos(mesh3d.PITCH)      # the models match the sprites where a px of height shows as BMID; the engine's camera shows cos(PITCH) of it


def models(): return {k: f for m in (pillars, shrine, exits, relics) for k, f in m.ALL.items()}


def solid(f, fine=1, wheel=False):
    """wheel: it turns on a level axle, so it keeps its height (stretched, it would swell and shrink) and its undersides"""
    tall = 1 if wheel else TALL; under, mesh3d.UNDER = mesh3d.UNDER, -2 if wheel else mesh3d.UNDER
    s = ray.S(); f(s); M = mesh3d.mesh(s); mesh3d.UNDER = under; M.pos = np.array(M.pos) * (1, tall, 1) / fine; n = np.array(M.nrm) / (1, tall, 1); M.nrm = n / np.linalg.norm(n, axis=1, keepdims=True); return M


def pack():
    """the smallest power-of-two atlas; of two as small, the squarer"""
    best = None
    for w in (128, 256, 512, 1024, 2048):
        if w < max(p.shape[1] for p in AT.p) + 2: continue
        mesh3d.ATLAS_W = w; im = AT.pack(); k = (im.shape[0] * w, max(im.shape[0], w), w)
        if best is None or k < best[0]: best = k, im, AT.at, AT.size
    _, im, AT.at, AT.size = best; return im


def fine_atlas(had):
    """the atlas AT packed, every patch and its rim finer.TIMES as fine (the same uv), or what was drawn for it in those dots (mesh3d.drawn);
    had: how many dots to a px a patch is, by its number (1)"""
    n = finer.TIMES; W, H = AT.size; im = np.zeros((H * n, W * n, 4), np.uint8)
    for i, (x, y) in AT.at.items():
        own = AT.fine.get(i, AT.dots.get(i) if i not in AT.plain else None)      # the box's, or painted in dots by its material (mesh3d.close)
        q = np.pad(finer.finer(AT.p[i], had.get(i, 1)) if own is None else own, ((n, n), (n, n), (0, 0)), "edge"); im[(y - 1) * n:(y - 1) * n + q.shape[0], (x - 1) * n:(x - 1) * n + q.shape[1]] = q
    return im


def write(name, models, extra=None, fine={}, wheels=()):
    """bakes the models {key: function(s)} to game/art/hd2d/<name>.{png,bin,json} and <name>_fine.png; extra: further fields of the json (hd2d-props uses this too);
    fine: how many dots of its model go to a px, by key (1); wheels: the keys of those that turn on a level axle (solid)"""
    meshes = {k: solid(f, fine.get(k, 1), k in wheels) for k, f in models.items()}; im = pack(); W, H = AT.size; blob, info = bytearray(), {}
    for k, M in meshes.items():
        uv = (np.array(M.uv, float) + np.array([AT.at[q] for q in M.patch], float)) / (W, H); info[k] = dict(at=len(blob), verts=len(M.pos), tris=len(M.idx) // 3)
        for a, d in ((M.pos, np.float32), (M.nrm, np.float32), (uv, np.float32), (M.ex, np.float32), (M.tint, np.float32), (M.idx, np.int32)): blob += np.asarray(a, d).tobytes()
    Image.fromarray(fine_atlas({q: fine[k] for k, M in meshes.items() if k in fine for q in M.patch if fine[k] > 1})).save(OUT / f"{name}_fine.png", optimize=True)
    OUT.mkdir(exist_ok=True); Image.fromarray(im).save(OUT / f"{name}.png", optimize=True); (OUT / f"{name}.bin").write_bytes(gzip.compress(bytes(blob), 9, mtime=0))
    (OUT / f"{name}.json").write_text(json.dumps(dict(a=ray.A, bytes=len(blob), meshes=info, **(extra or {})), separators=(",", ":")), encoding="utf-8", newline="\n")
    print("atlas", (W, H), "patches", len(AT.p), "meshes", len(meshes), "raw", len(blob), "gz", (OUT / f"{name}.bin").stat().st_size)


def main(): write("dungeon", models())


if __name__ == "__main__": main()
