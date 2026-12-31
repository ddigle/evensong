# fable-skill-vfx — 새 화풍 스킬 효과 (2-3, ● R73)

코드로 찍던 점 고리·호(CombatView)를 새 화풍 효과로 바꿨다. `ArtStyle.fable`일 때만 쓰고(`game/combat/skill_vfx.gd`), 기존 세트는 그대로다. 보기 전용이라 규칙·시간·전송은 건드리지 않는다(효과는 버스트의 종류·나이·반경·조준만 읽는다).

- 도구: PixelLab MCP `vfx_workbench`(무료, 생성 0회). 레이어(ring, rays, arc, particles)를 레시피로 쓰고 칸마다 보고 고친 뒤 내보냈다. 레퍼런스 그림은 넣지 않았다(색은 아래 램프, 우리 팔레트에서 골랐다). 다운로드 URL은 적지 않는다
- 원본(내보낸 그대로)은 `src/raw/<이름>.png`(칸 격자) + `.json`(칸 목록, 칸마다 50 ms 또는 100 ms, 가운데 기준)
- 레시피(이 그림의 프롬프트): `src/recipes/<이름>.json`(내보낸 판 그대로, `start --effect <effect id>`가 돌려준 것). 다시 그리기: `vfx_workbench(argv=['start', '--fps', '<fps>'])` → `['<step>', 'render', '{"recipe": <그 JSON>}']` → `['<step>', 'export', '--name', 'evensong_<이름>']`. PixelLab "My effects"의 같은 이름에서도 고칠 수 있다
- 게임 파일은 `src/build.py`가 칸을 가로 한 줄로 이어 이 폴더에 `<이름>_f01.png`로 만들고 `--copy`로 `game/art/fable/skills/vfx/`에 바이트 복사한다(test_skill_art가 md5와 칸 수 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/03-pixel/fable-skill-vfx/src/build.py all --copy` → Godot `--import`
- 대조표 `contact_f01.png`: 효과마다 칸을 1배(어두운 바닥, 풀밭)와 확대로
- 게임 화면(480x270 1배): 스킬을 쏘는 시험 인자가 없어서 버리는 스크립트로 CombatView·HUD를 풀색 바닥 위에 세우고 버스트 나이를 정해 찍었다(맵·조명 없음). `game/shots/s23_fable_skills_a.png`(도발·치유·땅 울리기·수호의 맹세), `_b`(내려치기·내리찍기·휩쓸기·성광 폭발·화살비와 낙석 착탄), `_arcs`(세 호를 조준 20·45·110·200으로), `_c`(보호막 깨짐·긴 기절과 별·불 꺼짐·예고 둘·안개와 축복·HUD 거절 줄)

## 램프(색)

- 금(도발·치유·성광·기절): #5c3d1e #9c6a1f #c9932b #f4c95d #fbe179 #fff4d6 (치유·기절은 #7a5a20부터)
- 구리(땅 울리기. 내리찍기는 #613b18 #b54c0b #f8a102 #fbe179 #f9edd5, 쇠 #787980 #b7b9ba #e6e5f4): #4a2a1c #8c4a22 #c06a2e #df903f #efc58a / 돌 #2a2420 #4a423a #6b5e4f #a39d92 #d2cbb8 / 흙먼지 #4a3a2e #6b5e4f #9a8670 #c8b48f #e6d6b0
- 상아-금(수호의 맹세·축복): #7a5a20 #c9932b #f4d27a #efe3c6 #ffffff
- 호박(화살비): #5c3a14 #8c4a22 #e0861a #f4b04a #fbe179 / 흙(낙석): #1a1510 #6b5e4f #9a8670 #c8b48f #e6d6b0 #fff4d6 (레시피는 녹 #3a1a14 #8f3a22 #b8432f #df7a4a #f4b07a 그대로이고 `src/build.py`의 EARTH가 옮긴다. 녹 고리를 적의 불로 잘못 읽었다)
- 풀-상아(휩쓸기): #4a5a2e #8fae4a #c8d890 #efe3c6 #ffffff, 잎 #2f4a22 #5a7a2e #8fae4a #c8e07a
- 치유 빨강(회복 안개): #6e1c16 #b82e24 #d86a54 #f0a890 #f6d8c8
- 보라(보호막 깨짐, 이단 사제의 fx_shield 색): #3b1f4d #8a5fb0 #b493cf #efe8d6 #ffffff
- 김(불 꺼짐): #3a3436 #57504f #8a8078 #bfb5a8 #efe3c6, 불씨 #5c1010 #c8321f #ff7a1a #ffb347

## 효과

| 띠 | 쓰는 곳 | effect id | image id | 칸 | 레이어 |
|---|---|---|---|---|---|
| taunt | TAUNT r64 | 0c3ae159-dc7c-40d0-b26e-73e9c732b377 | 1b84631e-cb48-4493-a05b-bc8ceeea0fbb | 6 × 136, 20fps | 금 고리 14→64 + 뒤따르는 고리 8→46, 외침 빛살 8, 반짝이 터짐 |
| taunt_wide | TAUNT r112(이단 종류가 켜진 판의 끌어당김) | 0dd32413-3a00-4987-a041-83ccb6258736 | 3ac56c27-3f42-4d32-a662-4e89d16e44b6 | 6 × 232, 20fps | taunt를 고리 20→112, 10→80, 반짝이 빠르게 |
| slam | SLAM r40 | d5d2abb3-2995-4ad6-9a66-7d6f789f5ac0 | 90896a3c-c83b-4dfc-8235-1dcafd6da41c | 6 × 88, 20fps | 구리 고리 6→40, 흙먼지 덩이, 돌 조각 |
| heal | HEAL(받은 동료 몸 위) | 8bbd9a53-0d58-479f-ad13-c8f9d03f998c | 78839a8d-f7bb-42be-a1d0-c94b1b9b0494 | 6 × 32x36, 20fps | 금 십자 넷이 떠오름(rise, plus_big), 반짝임 |
| oath | OATH r64 | b1353dd1-bac0-47f2-aff9-06ecaf0a30ab | 7d101b08-3d55-47a2-a92e-ba9d3e8b79d7 | 6 × 146, 20fps | 상아 테두리 64, 안쪽 고리가 62→30으로 모임, 오르는 반짝이, 작은 십자 빛살 |
| holy | HOLY r24 | 6c13dfa4-d0ef-43d5-b9c2-31547e6007dd | 2d053c56-e3bd-4945-9063-f7b48c06385e | 6 × 60, 20fps | 번쩍임, 빛살 8, 고리 6→24, 반짝이 |
| rain_land | RAIN 착탄 r32 | 5c70a32e-5993-43fc-bb12-60b7cd478662 | c833c285-326b-4876-8dab-3c97060675d1 | 6 × 74, 20fps | 호박 고리 28→33(사라짐), 흙먼지 점, 튀는 줄 |
| rocks_land | ROCKS 착탄 r28 | 5f4e0e15-c9ef-4751-8bad-f169fee9e59b | 2c60d3ec-8a08-45d5-a7e3-505a92bafae2 | 6 × 68, 20fps | 흙먼지 덩이, 떨어지는 돌 조각(중력). 레시피의 고리 24→29는 `src/build.py`가 뗀다 |
| rocks_land_ground | ROCKS 착탄의 고리(몸들 아래) | - | - | 6 × 68 | `src/build.py`의 ROCK_RING: 25→29, 두 칸은 2 px, 그 뒤 1 px |
| crush | CRUSH 28 / 120° (+x를 보게 그려 조준으로 돌림) | fa9925b0-60ec-4a4c-9989-f0e3a7e62a03 | f529de41-30c4-434d-8a04-fa0729713b66 | 6 × 64, 20fps | 금 베기 호(arc slash, r21 ±60°), 끝의 충격 빛살, 불꽃 |
| heavy | HEAVY 24 / 90° | 00d7c3aa-1b24-4e74-a2a4-f8705060af50 | 3021fe0d-037e-4591-9d3c-01103d2d3678 | 6 × 62, 20fps | 내려오는 쇠 호, 찍은 자리의 별, 돌 조각. 게임은 찍은 자리(조준 쪽 15 px)로 앞뒤를 정한다 (2026-12-11에 두 번 다시. 첫 판은 굵은 구리 호라 덩어리로 보였고 96a28127-dc95-4e0a-8e48-e4ea31e3f462, 둘째 판은 금이 같은 띠에 있어 얼굴을 덮었다 9f7df00c-e12e-44e9-ae7d-47bbbcc1a51e) |
| heavy_ground | HEAVY의 갈라진 땅(몸들 아래, 안 돌림) | - | - | 6 × 36x26 | 손으로 찍은 금 여덟 갈래(`src/build.py`의 CRACKS). 두 칸에 벌어지고 그 뒤로는 픽셀이 같고 색만 끝에서부터 식는다. 첫 칸은 비었다(호가 내려오는 중) |
| taunt_ground, taunt_wide_ground, slam_ground, oath_ground, holy_ground, rain_land_ground | 그 띠의 고리(몸들 아래, 바닥에 누움) | - | - | 제 띠와 같음 | 새 그림이 아니다(생성 0회). `src/build.py`의 RINGED가 내보낸 원본에서 고리의 픽셀만 떼어 여기에 두고, 번쩍임·빛살·먼지·반짝이는 제 띠에 남긴다. 고리는 여덟 방향이 같다는 것으로 가려내고, 반짝이에 가린 픽셀은 맞은편의 색으로 채운다. 낮은 카메라(27.6도, 던전 32도)에서 서 있는 고리는 남북으로 맞는 자리의 2.2배, 1.9배까지 닿는 것처럼 보였다 |
| sweep | SWEEP 26 / 240° | 8d1ea560-b68c-4a01-8c4d-50cad4876be7 | c8d0d1f3-4bec-4208-a14d-5ca4d3767e0d | 6 × 64, 20fps | 상아-풀 초승달 호(r20 ±120°), 바깥으로 튀는 잎 |
| shield_break | SHIELD_BREAK(사제 몸 가운데) | 8de7ace5-1abf-47fe-9764-e789206cd001 | cf5e2bb1-cdf1-425c-ada1-1f0f27e5485c | 6 × 44, 20fps | 보라 껍질 고리 6→8과 금(rays), 바깥으로 흩어지는 조각 |
| fire_out | FIRE_OUT r20(불바닥 가운데, 0.6 납작) | c2d04d27-9341-4631-8e91-0702e926e775 | f48067ee-c808-430c-9b23-f821f093d501 (첫 판 eee770cb-75c4-4dd6-af57-b44d0624abda) | 6 × 56x52, 20fps | 납작한 김 고리 14→22, 오르는 김 덩이(불투명, 외곽선), 꺼지는 불씨 |
| daze | DAZE(고행자 머리 위로 튀는 별) | f6b37a93-35e8-409d-8ea2-996ec049377e | 0dfaafa2-2caf-44fe-88b1-aa9ab3362b74 | 6 × 36x32, 20fps | 꽝 빛살 8, 위로 튀는 금 별 셋(custom star) |
| stun_stars | 기절한 이단 머리 둘레(반복) | e635b163-12d8-4756-8e72-2b2cdf5a5781 | 1c31f2fa-f1fe-4ed3-9a63-666e2c09d313 | 8 × 28x16, 10fps | 금 별 셋이 납작한 원(r9, 0.3)을 한 바퀴 |
| rain_warn | ARROWS 예고 r32(지연 동안 8칸) | c134afc6-d410-4648-a7e3-1eba2975c056 | 0ba0a51f-2461-4583-b28d-88b41db7449d | 8 × 84, 12fps | 호박 테두리 32(점점 밝게), 3→30으로 차오르는 안쪽 고리, 도는 눈금 4, 가운데 표시 |
| rocks_warn | ROCKS 예고 r28 | 2a8c5935-f4a4-42ea-b593-da1f2f177331 | 8acb7903-9f01-43cd-a9b4-9d6b12df24a4 | 8 × 76, 12fps | rain_warn을 녹 램프로(띠는 흙 램프, 테두리 안쪽에 어두운 줄: 낮의 돌바닥에서 보이게), 테두리 28, 안쪽 3→26 |
| blessing | BLESSING r64(반복) | 04026905-f05a-4be7-bd35-810384ffe78b | fdb0eaf6-c1a7-42a4-9706-1634e3524012 | 8 × 140, 10fps | 상아 테두리 64(숨쉼), 도는 눈금 8, 오르는 빛 점 |
| mist | MIST r32(반복) | f266eab1-e528-4ed7-865f-aced214749b9 | 976d9264-7309-43e8-a6ea-62c5d0e08bc4 | 8 × 76, 10fps | 치유 빨강 테두리 32, 깜박이는 분홍 방울, 십자 |

회복 안개는 처음 판(반투명 덩이)이 풀 위에서 갈색으로 탁해 보여서, 방울을 불투명한 분홍으로 바꿔 같은 effect id로 다시 내보냈다(--replace). 불 꺼짐도 같은 까닭으로 2026-12-11 애니메이션 손질(art/anim-polish)에서 다시 내보냈다: 반투명(opacity 0.85) 김 덩이가 효과 가운데 혼자 반투명 픽셀(1166개)이라 김을 불투명 + 외곽선으로, 세기 0.4까지 내려가 두 색 바둑판으로 보이던 고리를 0.75→0.5로(띠 하나). 띠는 1배로 그리고, 스킬 반경이 그린 반경과 3 px 넘게 다르면 비율로 늘린다(SkillVfx.scale_for).

## 구도 "마"의 잔 도트 판 (생성 0회)

`crush`, `sweep`, `heavy`, `heal`, `shield_break`, `daze`의 `_fine_f01.png`는 `src/fine.py`가 규칙으로 그린다(`--copy`: 게임에도). 옛 띠와 같은 칸, 같은 장 수로 한 px이 네 도트다(`SkillVfx.FINE`). 칼과 낫과 곡괭이의 자취는 바깥 날만 희고 안쪽은 결로 흩어지며 테가 없다. 치유의 십자는 몸의 양옆으로 오른다. 옛 구도는 옛 띠 그대로다.
