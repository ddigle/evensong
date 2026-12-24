# 던전 입체 모델 (HD-2D)

던전의 기둥, 제단, 나가는 길을 코드로 만든 입체다. 게임의 원래 그림(`game/art/fable/`)과 모양, 크기, 색을 맞췄다. 이미지 생성은 쓰지 않았다.

- 실행: `uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/hd2d-dungeon/src/bake.py`
- 결과: `game/art/hd2d/dungeon.png`, `dungeon.bin`, `dungeon.json`. 형식은 `solids.*`와 같고 `heights`만 없다. 다시 돌려도 같은 파일이 나온다.
- 이름: `pillar_leader_0`~`3`, `pillar_saint_0`~`3`(온전함, 금 감, 크게 금 감, 부서짐), `shrine`, `shrine_broken`, `exit_1`, `exit_2`.
- 소스: `src/pillars.py`, `src/shrine.py`, `src/exits.py`. 도형과 메시 변환은 `../oak-village/src/`의 `ray.py`, `kit.py`, `mesh3d.py`를 쓴다.
- 높이는 구울 때 1.17배로 늘린다(`TALL`). 게임 카메라에서 원래 그림과 같은 높이로 보이게 하려는 것이다.
