# /// script
# requires-python = "==3.13.*"
# dependencies = ["numpy", "soundfile", "scipy"]
# ///
"""Measures every sound effect and writes game/core/sfx_levels.gd (2-3 sound round 2).

    uv run tools/sfx/measure.py            write the file, print a table
    uv run tools/sfx/measure.py --check    write nothing, fail when the file is out of date

Per file: how loud it is heard (dB: the loudest 200 ms after the K-weighting of ITU-R BS.1770, so a deep rumble counts less and a short click
less than a long tone), its peak (dBFS), the silence before it starts (sec, skipped when played) and its length (sec). The packs differ by
40 dB; core/sfx_table.gd says how loud an event shall be and the game plays the file that much louder or quieter.
"""
import pathlib
import sys

import numpy as np
import soundfile as sf
from scipy.signal import lfilter

ROOT = pathlib.Path(__file__).resolve().parents[2] / "game"
SOUNDS = ROOT / "art" / "sfx"
OUT = ROOT / "core" / "sfx_levels.gd"
WINDOW = 0.2  # sec
HEAD = 0.05  # of the peak: where the sound starts


def k_weighted(x: np.ndarray, sr: int) -> np.ndarray:
    """BS.1770's two filters (a high shelf and a high pass) for any sample rate."""
    for f0, gain, q, shelf in ((1681.974450955533, 3.999843853973347, 0.7071752369554196, True), (38.13547087602444, 0.0, 0.5003270373238773, False)):
        k = np.tan(np.pi * f0 / sr)
        a0 = 1 + k / q + k * k
        if shelf:
            vh = 10 ** (gain / 20)
            vb = vh ** 0.4996667741545416
            b = [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0]
        else:
            b = [1.0, -2.0, 1.0]
        x = lfilter(b, [1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0], x, axis=0)
    return x


def measure(path: pathlib.Path) -> tuple[float, float, float, float]:
    x, sr = sf.read(path, always_2d=True)
    n = int(sr * WINDOW)
    power = (np.pad(k_weighted(x, sr), ((0, n), (0, 0))) ** 2).mean(axis=1)
    total = np.cumsum(np.concatenate([[0.0], power]))
    loud = 10 * np.log10((total[n:] - total[:-n]).max() / n + 1e-12)
    level = np.abs(x).max(axis=1)
    start = int(np.argmax(level > level.max() * HEAD))
    return round(loud, 1), round(20 * np.log10(level.max() + 1e-12), 1), round(max(start / sr - 0.004, 0.0), 3), round(len(x) / sr, 3)


def main() -> int:
    rows = {f.stem: measure(f) for f in sorted(SOUNDS.glob("*.ogg"))}
    text = "class_name SfxLevels\nextends RefCounted\n"
    text += "## Written by tools/sfx/measure.py (run it after changing a file in art/sfx): file -> (loudness dB, peak dBFS, silence at its start sec,\n"
    text += "## length sec).\n\nconst OF: Dictionary[String, Vector4] = {\n"
    text += "".join(f'\t"{n}": Vector4({r[0]}, {r[1]}, {r[2]}, {r[3]}),\n' for n, r in rows.items()) + "}\n"
    if "--check" in sys.argv:
        same = OUT.exists() and OUT.read_text(encoding="utf8") == text
        print("up to date" if same else "core/sfx_levels.gd is out of date: run tools/sfx/measure.py")
        return 0 if same else 1
    OUT.write_text(text, encoding="utf8", newline="\n")
    for n, r in sorted(rows.items(), key=lambda i: i[1][0]):
        print(f"{r[0]:6.1f} dB  peak {r[1]:6.1f}  starts {r[2] * 1000:4.0f} ms  {r[3]:5.2f} s  {n}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
