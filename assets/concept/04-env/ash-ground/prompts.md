# 오염된 땅 (R107, 화면 갈래)

코드로 그렸다. 생성 도구는 쓰지 않았다. 색은 있던 재 타일(`game/art/fable/tiles_grass-ash_f01.png`)에서.

- `ash_macro.py`: 이어 붙는 512x512 바닥 한 장(`game/art/fable/ash_macro_f01.png`). 들판의 `grass_macro.png`와 같은 방법으로 깐다
- `ash_growth.py`: 그 위에 서는 마른 풀·가시·갈비뼈 여섯 그림(`game/art/fable/decor_ash_f01.png`). 줍는 물건처럼 보이는 것(해골, 보라 조각)은 넣지 않는다
- `ash_fine.py`: 구도 "마"의 마른 풀·가시·갈비뼈(`game/art/fable/decor_ash_fine_f01.png`, 한 칸 72x56, 한 줄에 여덟, 1px에 네 도트). 화면의 도트와 하나씩 맞고, 같은 자리의 옛 그림을 대신한다. 해골과 보라 조각은 여기도 넣지 않는다
