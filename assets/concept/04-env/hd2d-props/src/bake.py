# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow", "numpy"]
# ///
"""HD-2D: what the player places and what stands or lies on the surface as meshes with pixel textures, for game/view3d (Solids3D, file "props").

  uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/hd2d-props/src/bake.py

Turned to meshes, packed and written by hd2d-dungeon/src/bake.py; out come game/art/hd2d/props.{png,bin,json}, laid out as dungeon.* is, and in
the json "origin": key -> the px (column, row edge) of the sprite that the mesh's 0, 0, 0 lies on. The keys are those of the modules' ALL.
"""
import importlib, importlib.util, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent; sys.dont_write_bytecode = True; sys.path.insert(0, str(HERE))
spec = importlib.util.spec_from_file_location("dungeon_bake", HERE.parents[1] / "hd2d-dungeon/src/bake.py")     # by its path: three files are named bake
dungeon = importlib.util.module_from_spec(spec); spec.loader.exec_module(dungeon)
import kit  # noqa: E402
MODULES = "stations", "stores", "lamps", "ways", "gather"


def load(name):
    """a module of models; each may fill kit's palette of 256 anew: a mesh takes its colours from the ramps' rgb, not from their slots (ray.view does)"""
    del kit.SLOTS[1:], kit.SHINES[1:]; return importlib.import_module(name)


def main():
    models, origin = {}, {}
    for m in map(load, MODULES): assert not models.keys() & m.ALL.keys() and m.ALL.keys() == m.ORIGIN.keys(), m.__name__; models |= m.ALL; origin |= m.ORIGIN
    dungeon.write("props", models, dict(origin={k: [int(v) for v in origin[k]] for k in models}))


if __name__ == "__main__": main()
