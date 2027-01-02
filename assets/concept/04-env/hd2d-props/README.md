# 놓는 물건과 지상 소품 입체 모델 (HD-2D)

플레이어가 놓는 물건, 던전 입구, 재 제단, 줍는 돌과 버섯을 코드로 만든 입체다. 게임의 원래 그림(`game/art/fable/`, `game/art/env/`)과 모양, 크기, 색을 맞췄다. 이미지 생성은 쓰지 않았다.

- 실행: `uv run -q --python 3.14.6 --with pillow --with numpy assets/concept/04-env/hd2d-props/src/bake.py`
- 결과: `game/art/hd2d/props.png`, `props.bin`, `props.json`. 형식은 `dungeon.*`와 같고, json에 `origin`(모델의 원점이 놓이는 그림의 px: 열, 행의 아래 끝)이 더 있다. 다시 돌려도 같은 파일이 나온다.
- 제작대와 보관: `workbench`, `anvil`, `alchemy_table`, `relic_bench`(`src/stations.py`), `storage_chest`, `storage_chest_open`, `magic_circle`, `sack`(`src/stores.py`), `lantern_post`, `floor_torch`, `wall_torch`(`src/lamps.py`).
- 입구와 재 제단: `entrance`, `entrance2_sealed`, `entrance2_open`, `entrance2_clean`, `ash_shrine`, `ash_shrine_cracked`, `ash_shrine_broken`(`src/ways.py`).
- 입구와 재 제단의 잔 그림: 모형은 그대로 두고 `props_fine.png`(한 타일에 64도트)에만 `src/rough.py`의 돌(정 자국, 닳은 모서리, 금), 바위, 흙, 나무, 쇠, 천, 이끼를 칠한다. `ways.py`의 `close`가 재질마다 어느 것인지 정한다. 이것이 없는 재질은 전처럼 `finer`가 키운다.
- 줍는 것: `stone_a`, `stone_b`, `stone_c`, `stone_mossy`, `stone_veined`, `stone_mould`, `mushroom_a`~`d`, `mushroom_ash`(`src/gather.py`). 게임은 돌과 버섯을 놓인 칸마다 다르게, 모형의 가운데를 축으로 돌린다.
- 주민의 이야기줄: `scarecrow`, `long_table`, `grindstone`, `pinwheel`과 그 날개 `pinwheel_sails`(`src/tales.py`). 날개는 기둥의 `HUB`를 축으로 게임이 돌리게 따로 뒀다(`WHEELS`: 돌려도 모양이 변하지 않게 높이를 늘리지 않고 밑면도 남긴다. 기둥은 늘어나니 축의 높이는 `HUB`의 1.17배다).
- 봉인된 무덤: `tomb_sealed`, `tomb_open`(`src/tomb.py`). 켜진 초의 자리는 `CANDLES`, 그 불꽃은 모델에 들어 있다.
- 저녁 냄비: `evening_pot`(`src/pot.py`). 세발 걸이, 쇠냄비, 장작과 잉걸이 모델이고, 불꽃은 따로 `game/art/env/evening_pot_fire_f01.png`(13×8 다섯 장, 네 장이 돌고 다섯째는 잉걸, 횃불의 네 색)다. 불꽃 장의 왼쪽 위는 냄비 그림의 (18, 34). 글자로 찍은 원본이 `FIRE`다.
- 앞서 간 순례자의 짐: `pilgrim_load`(`src/pilgrim.py`). 끈을 다 묶어 세워 둔 등짐, 위에 얹은 담요 말이, 짐에 기댄 지팡이와 거기 묶은 수건, 짐 옆에 건 호리병. 벽이 아니라 짐에 기대므로 어느 벽 곁에나 놓는다. 쓰러진 자리의 자루(`sack`)와 달리 열린 곳도 반짝임도 없다.
- 주민의 것, 무덤, 냄비, 짐은 한 타일에 32도트로 새겨 반으로 줄인다(`FINE`). `HUB`와 `CANDLES`, 냄비의 `FLAMES`도 그 도트로 적혀 있다. 원래 그림이 없던 것이라 평평한 그림(`game/art/env/<이름>_f01.png`)도 모델에서 뽑는다. 냄비는 아직 게임이 부르는 곳이 없다.
- 성물 제작대의 천과 초의 빛(`relic_bench_ma`), 마법진의 세 줄은 구도 "마"의 잔 도트 그림(`props_fine.png`)에서만 따로 그린다(`src/dots.py`). 모형의 상자에 `fine`(그리는 함수)을 주면 그 면의 잔 도트를 그 함수가 그리고, `only`를 더하면 옛 그림(`props.png`)에는 아무것도 없다. 그래서 옛 구도의 모습은 그대로다. 밤에 비치는 것(천에 지는 촛빛, 줄의 빛)은 등불이 아니라 얇게 덧댄 면의 `glow`다. 촛빛의 색은 게임의 `Cards3D.CANDLELIGHT`.
- 굽기는 `../hd2d-dungeon/src/bake.py`의 `write`를 쓴다. 높이도 거기서 1.17배로 늘린다(`TALL`). 불꽃은 게임의 불꽃 그림이고, 그 깊이(`FLAME`, `FLAMES`의 Y, 냄비의 것은 그 반)만 `Cards3D.FIRE_AT`에 옮겨 적었다.
- 작업대와 모루는 구도 "마"에서만 서는 모형이 따로 있다(`workbench_ma`, `anvil_ma`, `src/benches.py`). 옛 모형은 48×48 그림을 크게 옮긴 것이라 대패가 사람 키의 반이었다. 새 것은 사람과 마을의 물건에 맞춘 크기이고, 널과 쇠의 결을 도트마다 그린다. 놓이는 칸은 같다. 게임에서는 `Solids3D.mesh`가 열쇠 뒤에 `_ma`가 붙은 모형이 있으면 그것을 준다.
- 성물 제작대도 구도 "마"의 모형이 따로 있다(`relic_bench_ma`, `src/goldsmith.py`). 옛 모형(흰 천, 성배, 궤, 초)은 이름 없이 보면 제단이나 보물 상자로 읽혔다. 천은 오른쪽 반만 덮고 그 위에 빛살이 반만 꽂힌 후광과 남은 빛살, 줄을 두었다. 왼쪽 반은 맨 널이고 작은 모루와 두드리던 금 띠, 망치, 집게, 금괴, 연장 꽂이, 서랍이 있다. 초의 자리(`stations.FLAME`)와 놓이는 칸은 같다.
