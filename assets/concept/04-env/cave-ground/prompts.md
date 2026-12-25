# 던전의 바닥 (R107, 화면 갈래)

코드로 그렸다. 생성 도구는 쓰지 않았다. 색은 있던 던전 타일(`tiles_dungeon1_f01`, `tiles_dungeon2_f01`, `tiles_corrupt_f01_overlay`)에서.

- `cave_macros.py`: 이어 붙는 512x512 그림 셋. 던전 1의 흙에 묻힌 돌, 던전 2의 깔린 판석(`cave1_macro_f01.png`, `cave2_macro_f01.png`), 던전 2의 오염된 바닥(`corrupt_macro_f01.png`. 조각의 윤곽은 있던 타일이, 색은 이 그림이 정한다: `game/world/patch.gdshader`)
