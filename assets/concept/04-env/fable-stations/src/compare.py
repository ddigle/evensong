# 기존 그림(위)과 새 화풍(아래)을 새 화풍 풀 위에 3배로: ../compare_f01.png
# 실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-stations/src/compare.py
# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""The old pictures (above) against the new ones (below), 3x on the fable grass."""
from PIL import Image
from kit import OUT, REPO

ART = REPO / "game" / "art"
OLD = ["workbench_v03", "anvil_v03", "relic_bench_v03", "alchemy_table_v05", "storage_chest_v02", None, "prop_lantern_ground_v03_lit",
       "prop_lantern_post_c_v03_lit", "prop_sack_small_v03"]
NEW = ["workbench", "anvil", "relic_bench", "alchemy_table", "storage_chest", "storage_chest_open", "lantern", "lantern_post", "sack"]
STEP, ROW, SCALE = 52, 56, 3


def main():
    grass = Image.open(ART / "fable" / "tiles_grass_var_1_f01.png").convert("RGBA")
    out = Image.new("RGBA", (STEP * len(NEW), ROW * 2))
    for y in range(0, out.height, 16):
        for x in range(0, out.width, 16):
            out.paste(grass, (x, y))
    for i, (old, new) in enumerate(zip(OLD, NEW)):
        for row, path in ((0, old and REPO / "assets" / "concept" / "04-env" / f"{old}.png"), (1, OUT / f"{new}_f01.png")):
            if path:
                im = Image.open(path).convert("RGBA")
                im = im.crop(im.getbbox())
                out.alpha_composite(im, (STEP * i + (STEP - im.width) // 2, ROW * (row + 1) - 4 - im.height))
    out.resize((out.width * SCALE, out.height * SCALE), Image.NEAREST).convert("RGB").save(OUT / "compare_f01.png")


main()
