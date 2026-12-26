# 큰나무 마을의 주민 넷 (R92)

생성 도구 없음(크레딧 0). `src/build.py`가 새 화풍 몸의 조각 인형(04-env/fable-surface/src의 `rig.py`, `poses.py`)에 주민마다의 조각과 색(`src/folk_parts.py`, 손으로 적은 점 격자)을 끼워 서기 4칸·걷기 6칸을 그린다. 자세가 몸과 같아서 모자, 앞치마, 수염이 매 칸 몸을 따라간다.

- 실행: `uv run -q --with pillow python assets/concept/03-pixel/oak-folk/src/build.py --copy` (게임에는 `game/art/fable/folk/`로 바이트 그대로)
- `<주민>_f01_idle.png` 128×96, `<주민>_f01_walk.png` 192×96: 32 px 칸, 줄 남·동·북, 발 y 31. 서쪽은 동쪽을 뒤집는다(R19)
- farmer 넓은 밀짚모자·풀빛 옷·멜빵 / innkeeper 올림머리·포도주색 긴 옷·흰 앞치마 / smith 민머리·큰 수염·맨팔·가죽 앞치마 / miller 납작한 모자·잿빛 콧수염·밀가루 묻은 옅은 옷·푸른 목도리
- `sheet_v01.png`: 6배 모음(맨 위 세 줄은 견주는 플레이어의 몸, 맨 아래는 1배)
- 12-26: 옆으로 걷는 팔을 몸과 함께 다시 그림(`rig_parts.SWING_ARM`). 내린 손과 흔드는 손의 크기가 같다
