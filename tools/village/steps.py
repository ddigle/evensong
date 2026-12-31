#!/usr/bin/env python3
"""Makes game/art/river_village/steps.json: on what a foot falls in the river village (Village.tread), from the same plan as river.py's layout.

    python3 tools/village/steps.py

One line a row of the village's cells: "o" stone (the cobbles, the stairs up the hill), "b" wood (the bridges, the dock), "." neither."""
import json
import pathlib

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parents[1] / "game/art/river_village/steps.json"

plan = json.loads((HERE / "plan.json").read_text())
rows = [[c if c in "ob" else "." for c in row] for row in plan["ground"]]
i0, j0 = plan["map"]["i"][0], plan["map"]["j"][0]
for ramp in plan["ramps"]:
    if ramp["kind"] == "stairs":
        for j in range(round(ramp["z"][0] + .5), round(ramp["z"][1] + .5)):
            for i in range(round(ramp["x"][0] + .5), round(ramp["x"][1] + .5)):
                rows[j - j0][i - i0] = "o"
OUT.write_text('{"rows":[\n' + ",\n".join(json.dumps("".join(r)) for r in rows) + "\n]}\n")
