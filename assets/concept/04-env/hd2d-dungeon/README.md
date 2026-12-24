# 던전 입체 모델 (HD-2D)

던전의 기둥, 제단, 나가는 길, 던전 1의 바닥과 벽에 있는 뼈·돌·벽감·천을 코드로 만든 입체다. 게임의 원래 그림(`game/art/fable/`)과 모양, 크기, 색을 맞췄다. 이미지 생성은 쓰지 않았다.

- 실행: `uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/hd2d-dungeon/src/bake.py`
- 결과: `game/art/hd2d/dungeon.png`, `dungeon.bin`, `dungeon.json`. 형식은 `solids.*`와 같고 `heights`만 없다. 다시 돌려도 같은 파일이 나온다.
- 이름: `pillar_leader_0`~`3`, `pillar_saint_0`~`3`(온전함, 금 감, 크게 금 감, 부서짐), `shrine`, `shrine_broken`, `exit_1`, `exit_2`.
- 바닥(`relic_*`)은 `decor_floor_f01.png`의 그림 순서대로 열둘이고, 원점이 가운데다. 게임이 칸마다 돌려 놓으므로 가운데에서 8px(`REACH`)를 넘지 않는다. 벽(`face_*`)은 `decor_face_f01.png`의 다섯과 찢어진 천이고, 벽면이 Y = 0이다. 벽감은 게임이 벽면에 낸 구멍(`Cave3D.HOLES`)에 들어간다.
- 무덤 석판과 무너진 벽감은 여기 없다. 게임이 2D 그림을 입힌 채 바닥과 벽면을 솟게 한다(`Relics3D.SLABS`, `Cave3D.FALLEN`).
- 소스: `src/pillars.py`, `src/shrine.py`, `src/exits.py`, `src/relics.py`(돌은 `../hd2d-props/src/gather.py`의 `crag`). 도형과 메시 변환은 `../oak-village/src/`의 `ray.py`, `kit.py`, `mesh3d.py`를 쓴다.
- 높이는 구울 때 1.17배로 늘린다(`TALL`). 게임 카메라에서 원래 그림과 같은 높이로 보이게 하려는 것이다.
