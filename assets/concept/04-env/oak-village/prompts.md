# 큰나무 마을 (R92, 2026-12-24)

- 건물 여섯 채(`<이름>_o01.png`: chapel, inn, mill, smithy, cottage, small)는 생성 도구 없이 코드로 그렸다(생성 0회). `src/kit.py`가 지붕·벽·창·문 조각, `src/houses.py`가 건물이다
  - 색은 fable 팔레트(전 예배당·농가 그림에서 센 색), 빛은 왼쪽 위, 문은 캐릭터 키에 맞춤
  - 다시 만들기: `cd src && uv run -q --python 3.14.6 --with pillow houses.py`
- 배치 시안 `mock_tier0~2_v01.png`: 제단 단계 0·1·2. `src/big.py <단계>`(조각은 `src/mock.py`, 게임의 기존 바닥·나무·소품). 시안일 뿐 게임 배치 파일은 아니다
