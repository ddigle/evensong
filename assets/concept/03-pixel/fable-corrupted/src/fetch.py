# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""PixelLab 결과 내려받기: 캐릭터 ZIP(회전 + 모든 애니메이션)을 src/<종류>/에 푼다. id는 ../prompts.md.
실행: uv run -q --python 3.13 assets/concept/03-pixel/fable-corrupted/src/fetch.py <종류> <character id>"""
import io, sys, urllib.request, zipfile
from pathlib import Path

SRC = Path(__file__).parent

if __name__ == "__main__":
    kind, cid = sys.argv[1], sys.argv[2]
    data = urllib.request.urlopen(f"https://api.pixellab.ai/mcp/characters/{cid}/download").read()
    out = SRC / kind  # extracted over what is there (start64_*.png made by build.py stay)
    zipfile.ZipFile(io.BytesIO(data)).extractall(out)
    print("wrote", out, sorted(p.name for p in out.iterdir()))
