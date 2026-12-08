# heretic-shrine — 재 구역의 작은 이단 사당 (2-3, ● R70)

gameplay-design §3.7: 재 구역 3곳 가운데의 작은 이단 사당. 서 있는 동안 그 구역의 오염이 한 칸씩 번지고, 공격으로 부수면 멈춘다.
새 화풍(북극성 `../fable-draft/village_front_v01.png`의 소품 화풍), 위협 색은 concept-art-brief §5.6 R19(재·뼈·핏빛 붉음·악마 주황 불).
두 그림 세트(기존·새 화풍)가 같은 그림을 쓴다. 게임에서는 `game/art/env/ash_shrine_*`(이 폴더의 바이트 복사본, test_actors가 확인).

- 도구: PixelLab MCP. 생성 30회(잔액 1153 → 1123, 2026-12-09). 다운로드 URL은 적지 않는다
- 원본(생성 결과 그대로)은 `src/`, 게임 파일은 `src/build.py`가 만든다(알파 0/255 자르기, 불 그릇 칸의 `_emissive` 마스크)
- 다시 만들기: `uv run -q --python 3.13 assets/concept/04-env/heretic-shrine/src/build.py --copy` → Godot `--import`

## 1. 후보 (create_1_direction_object, 32px, top-down, 10회, 64칸)

- 묶음 id 2a8e5153-e11f-4755-af98-28a59d52a971 (고른 뒤 남은 칸은 리뷰에 남음)
- 스타일 그림(우리 것만): `../fable-draft/props_small/p11.png`(이끼 바위), `p17.png`(숯 화로), `p31.png`(모루)
- 설명: "small heretic shrine for a grim religious fantasy village game: a squat crude altar of ash-grey cracked stones, bleached
  bone-white skulls and bones piled on it, a torn blood-red cloth hanging down its front, a small demon-orange fire burning in a stone
  bowl on top, front three-quarter top-down view, 1px dark brown outline, chunky clustered shading, transparent background, sits on one
  ground tile"
- 칸별 설명 6개(앞 6칸): 해골·불 그릇 제단 / 뿔 해골 기둥 / 돌·뼈 더미와 깃발 / 촛불 단 / 쇠 화로 돌무지 / 문양이 빛나는 비석
- 고른 칸(태그 `heretic-shrine`): 0 → 435e558c-8f02-4351-b714-f6f642deed9e (채택), 4 → 5b56f8b5-c6ce-4a04-b1db-f0595fea2e11,
  34 → 63b0aec9-76e4-475d-9656-ce7e851dda75, 47 → b3889877-b8cc-43f0-a697-c5f813bca9f9 (예비, `src/alt_c*.png`)

## 2. 상태 (create_object_state, 채택 칸 435e558c에서, 각 10회)

| 파일 | object id | state | 편집 설명 |
|---|---|---|---|
| `src/intact.png` → `ash_shrine_f01.png` | 435e558c-8f02-4351-b714-f6f642deed9e | base | (후보 0칸 그대로) |
| `src/cracked.png` → `ash_shrine_cracked_f01.png` | f0cdde92-6dc9-40fe-ae45-4da743911016 | cracked | "the same shrine damaged: deep cracks through its stones, a chunk broken off one corner, the skull cracked, the fire in the bowl smaller and flickering low, same size, same view, same outline and palette" |
| `src/broken.png` → `ash_shrine_broken_f01.png` | 48c1d5be-d04d-477f-965b-97417d44219b | broken | "the same shrine smashed and broken: its stones toppled and split into a low rubble heap, the skull cracked and fallen to the ground, the blood-red cloth torn and lying flat, the fire put out leaving only grey ash and a few dark cinders, no flames, no glow, same size, same view, same outline and palette" |

그룹 id 9fc667b1-5ebe-45ff-add2-f755cf50320a.

## 3. 게임에서

- 32×32 그림, 발은 타일 가운데(불투명 맨 아래 줄 30, 가운데 열 16). 막는 칸은 1칸이고 돌은 나무 수관처럼 옆 칸으로 넘친다
- 불빛: `_emissive`(불 그릇 칸 x 19–28, y 4–13의 주황·노랑·달군 빨강, A=255, RGB=세기)를 빛 없이(unshaded) 다시 그리고, 그릇에 작은 악마 주황 빛(Config.ASH_SHRINE_LIGHT_*)
- 금 간 그림은 체력 절반 이하에서(CombatView), 무너진 그림은 PLACEABLE_ASH_SHRINE_BROKEN(빛 없음)
