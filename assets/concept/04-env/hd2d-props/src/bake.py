# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow", "numpy"]
# ///
"""HD-2D: what the player places and what stands or lies on the surface as meshes with pixel textures, for game/view3d (Solids3D, file "props").

  uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/hd2d-props/src/bake.py

Turned to meshes, packed and written by hd2d-dungeon/src/bake.py; out come game/art/hd2d/props.{png,bin,json} and props_fine.png, laid out as dungeon's are, and in
the json "origin": key -> the px (column, row edge) of the sprite that the mesh's 0, 0, 0 lies on. The keys are those of the modules' ALL. A module
with FINE is carved that many times as fine (dots to a px): its meshes are made so much smaller, their textures keep every dot (WHEELS: those that the game turns on
a level axle); and its flat pictures
come out of the models too (flat), where the other modules' models were made after pictures there were. A module's PICTURES: strips it draws itself (flames).
"""
import importlib, importlib.util, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent; sys.dont_write_bytecode = True; sys.path.insert(0, str(HERE))
spec = importlib.util.spec_from_file_location("dungeon_bake", HERE.parents[1] / "hd2d-dungeon/src/bake.py")     # by its path: three files are named bake
dungeon = importlib.util.module_from_spec(spec); spec.loader.exec_module(dungeon)
import kit, ray  # noqa: E402
FLAT = HERE.parents[4] / "game/art/env"
MODULES = "stations", "stores", "lamps", "ways", "gather", "tales", "tomb", "pot", "pilgrim", "benches", "goldsmith"


def load(name):
    """a module of models; each may fill kit's palette of 256 anew: a mesh takes its colours from the ramps' rgb, not from their slots (ray.view does)"""
    del kit.SLOTS[1:], kit.SHINES[1:]; return importlib.import_module(name)


def flat(name, f, fine, origin):
    """the model as a flat picture with a px of outline, game/art/env/<name>_f01.png: what FixtureView hangs up and Cards3D.bodies knows the solid by"""
    s = ray.S(); f(s); s.free = True; ray.OUT = kit._slot((0x2a, 0x18, 0x14), False)      # the outline's slot went with the last palette (load)
    for o in s.o: o.update(c=o["c"] / fine, h=o["h"] / fine, q=o["q"] / fine, mat=lambda fa, p, h, m=o["mat"]: m(fa, p * fine, h * fine))
    x, y = origin; w = 2 * x; im = ray.view(s, 0, ray.BMID, (-x, -y, w - x, 48 - y)); pal = np.array(kit.SLOTS + [(0, 0, 0)] * (256 - len(kit.SLOTS)), np.uint8)
    assert not (im[0].any() or im[-1].any() or im[:, 0].any() or im[:, -1].any()), f"{name}: its flat picture is cut off"
    Image.fromarray(np.dstack([pal[im], (im > 0) * 255]).astype(np.uint8)).save(FLAT / f"{name}_f01.png", optimize=True)


def main():
    models, origin, fine, wheels = {}, {}, {}, ()
    for m in map(load, MODULES):
        assert not models.keys() & m.ALL.keys() and m.ALL.keys() == m.ORIGIN.keys(), m.__name__
        if hasattr(m, "FINE"): [flat(k, f, m.FINE, m.ORIGIN[k]) for k, f in m.ALL.items()]
        for k, f in getattr(m, "PICTURES", {}).items(): Image.fromarray(f()).save(FLAT / f"{k}_f01.png", optimize=True)
        models |= m.ALL; origin |= m.ORIGIN; fine |= dict.fromkeys(m.ALL, getattr(m, "FINE", 1)); wheels += getattr(m, "WHEELS", ())
    dungeon.write("props", models, dict(origin={k: [int(v) for v in origin[k]] for k in models}), fine, wheels)


if __name__ == "__main__": main()
