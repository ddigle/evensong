# 광장 마을 (R106, 2026-12-25)

큰나무 마을과 같은 모형을 쓰고(생성 0회), 집들을 광장 둘레로 모아 제단 앞에서 눈에 들어오게 한 배치다. 이미 만든 월드는 큰나무 마을 그대로다.

- 배치와 바닥: `../oak-village/src/near.py`. 나머지는 큰나무 마을의 생성기를 `--near`로 돌린다
- `cd ../oak-village/src`, `uv run -q --python 3.14.6 --with pillow --with numpy build.py --near [--copy] [--debug]`, 이어서 `mesh3d.py --near` → `game/art/near_village/`, `game/art/hd2d/near.*`
- 검사는 큰나무 마을과 같고, 하나가 더 있다: 제단 바로 앞에 선 사람의 화면(480x270) 안에 모든 집의 가운데가 있다(집이 통째로 들어온다는 뜻은 아니다. 가장자리의 집은 잘리고, 위쪽은 흐리다)
- 각도와 모양이 큰나무 마을과 같은 모형은 그쪽 것을 쓰고, 다른 것만 `near/…` 이름으로 만든다
- `preview_tier0~2.png`: 제단 단계별 낮
