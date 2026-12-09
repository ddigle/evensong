# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""PixelLab 결과 내려받기 (id는 ../prompts.md. 주소는 저장하지 않는다).
실행: uv run -q --python 3.14.6 assets/concept/04-env/fable-dungeon2/src/fetch.py <명령> ...
  tileset <이름> <tileset id>    src/<이름>.png + src/<이름>.json (json 안의 주소는 지운다)
  images <폴더> <글자> <job id> <장 수>    src/<폴더>/<글자>0.png ..."""
import json, re, sys, urllib.request
from pathlib import Path

SRC = Path(__file__).resolve().parent
API = "https://api.pixellab.ai/mcp"


def get(url):
    return urllib.request.urlopen(url).read()


def strip_urls(v):
    if isinstance(v, dict):
        return {k: strip_urls(x) for k, x in v.items()}
    if isinstance(v, list):
        return [strip_urls(x) for x in v]
    return "" if isinstance(v, str) and re.search(r"https?://", v) else v


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "tileset":
        name, tid = sys.argv[2:4]
        (SRC / f"{name}.png").write_bytes(get(f"{API}/tilesets/{tid}/image?inline=true"))
        meta = strip_urls(json.loads(get(f"{API}/tilesets/{tid}/metadata")))
        (SRC / f"{name}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    elif cmd == "images":
        folder, letter, job, n = sys.argv[2:6]
        (SRC / folder).mkdir(exist_ok=True)
        for i in range(int(n)):
            (SRC / folder / f"{letter}{i}.png").write_bytes(get(f"{API}/images/{job}/download?index={i}"))
    print("ok", cmd, sys.argv[2])
