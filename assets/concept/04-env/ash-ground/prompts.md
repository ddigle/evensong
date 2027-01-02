# 오염된 땅 (R107, 화면 갈래)

코드로 그렸다. 생성 도구는 쓰지 않았다. 색은 있던 재 타일(`game/art/fable/tiles_grass-ash_f01.png`)에서.

- `ash_macro.py`: 이어 붙는 512x512 바닥 한 장(`game/art/fable/ash_macro_f01.png`). 들판의 `grass_macro.png`와 같은 방법으로 깐다
- `ash_growth.py`: 그 위에 서는 마른 풀·가시·갈비뼈 여섯 그림(`game/art/fable/decor_ash_f01.png`). 줍는 물건처럼 보이는 것(해골, 보라 조각)은 넣지 않는다
- `ash_fine.py`: 구도 "마"의 마른 풀·가시·갈비뼈(`game/art/fable/decor_ash_fine_f01.png`, 한 칸 72x56, 한 줄에 여덟, 1px에 네 도트). 화면의 도트와 하나씩 맞고, 같은 자리의 옛 그림을 대신한다. 해골과 보라 조각은 여기도 넣지 않는다
- `ash_dots.py`: 구도 "마"의 바닥 한 장(`game/art/fable/ash_dots_f01.png`, 2048x1024 도트, 이어 붙는다). 카메라가 보는 대로 그려 그림의 한 도트가 화면의 한 도트다(땅의 1px에 가로 네 도트, 세로 두 도트). 갈라진 판, 먼 쪽 벽과 빛 받는 가까운 쪽 입술, 이어진 보랏빛 금(타는 정도와 굵기는 어느 금인지가 아니라 자리로 정한다: 만나는 금과 굵기가 같고, 끝은 가늘어지며 검은 금으로 어두워진다), 자갈. 색은 `ash_macro.py`의 것. 평평한 그림에는 한 색만 두고(`world/ash_flat.gdshaderinc`) 바닥 셰이더가 그 자리에 이것을 얹는다(`view3d/ash.gdshaderinc`)
