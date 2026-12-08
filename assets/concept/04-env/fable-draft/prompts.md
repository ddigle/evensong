# 정면 마을 화풍 (fable-draft)

2026-12-08 사람이 정한 새 화풍 시험이다. 기존 북극성과 레퍼런스는 쓰지 않았다.

- 출발점은 다른 인디 게임의 짧은 개발 영상이다. 영상은 사람만 보았고, 그 이미지는 어떤 생성 도구에도 넣지 않았다. 특징만 말로 옮겼다: 정면 3/4 탑다운, 빽빽한 잔소품, 따뜻한 해 질 녘, 작은 2등신 사람
- 그 뒤의 생성은 모두 우리 그림(`village_front_v01.png`)만 레퍼런스로 썼다
- 도구는 PixelLab MCP다. URL 대신 id를 적는다
- 사용량: 110회

## 1. 장면 초안 (Create Image Pro, 458×256, 레퍼런스 없음, 장당 15회)

| 파일 | job id | 메모 |
|---|---|---|
| `village_plaza_v01.png` | d9b68830-b534-43b0-b14a-404cf98c7520 | 마을 광장. 사선 시점 |
| `stream_hamlet_v01.png` | 2ce19587-1a93-47a1-bf9e-a1807dfe78d4 | 개울가 농가. 사선 시점 |
| `village_front_v01.png` | d5ed1c09-bc8a-4971-8aa7-1f76f0e09eba | **기준 그림.** 정면 3/4 시점 |

`village_front_v01` 프롬프트의 줄임: "Straight-on top-down pixel art game screenshot in classic front-facing three-quarter view (orthographic, camera looking north, every building facing the viewer square-on, no diagonal or isometric angle, paths and walls run horizontally and vertically on a grid). A cozy medieval village in late afternoon. Highly detailed, painterly pixel art with a rich hue-shifted palette (warm ochre, moss green, terracotta, slate blue), soft dark-brown outlines, chunky clustered shading." 이어서 예배당, 제단과 등불, 참나무, 붉은 지붕 집, 개울과 다리, 잔소품, 분홍 돌담, 2등신 사람, 오른쪽으로 긴 그림자를 적었다.

## 2. 마을 사람 (`villager_v01/`)

1. create_character pro, 40px, 10회. character id 4a5ba897-7a14-432a-a6a9-6d0cc4422b5f
   - 스타일 그림: `village_front_v01`을 (168,154)에서 40×40으로 자른 조각
   - 레퍼런스의 꽃과 기둥이 몸에 찍혀 나와서 채택하지 않았다
   - 남쪽 그림의 꽃 줄(y<9)과 떨어진 덩어리를 지워 `ref_south_clean.png`를 만들었다
2. create_character v3, `ref_south_clean.png`를 레퍼런스로 4방향, 1회. character id **e5c33c10-15b3-46dd-9988-e64c090e97cb**
   - 결과: `south/east/north/west.png` (40×40)
3. animate_character template `walking`, 4방향 × 6프레임, 4회. group 26b4f335-e330-4c06-b3b4-a00aa550e667
   - 결과: `walk/<방향>/frame_00N.png`

## 3. 지면 타일 (create_topdown_tileset pro, 16px, 스타일 그림 `village_front_v01`, 세트당 15회)

| 파일 | tileset id | 아래 / 위 |
|---|---|---|
| `tiles_dirt_grass_v01` | 4e88b5ab-dd28-4334-986e-4cca2424dd31 | 흙길 / 풀 (view low top-down, boundary_amplitude 0.15) |
| `tiles_cobble_grass_v01` | 2ca77494-ab9e-41d2-86d2-3d6c4b55d894 | 분홍 돌바닥 / 풀 (풀 base tile 308c299d-5fe0-41c3-b0c5-dba118ea3c76을 이어 씀) |

## 4. 소품 (create_1_direction_object, 각 10회)

| 폴더 | object id (검토 묶음) | 스타일 그림 | 결과 |
|---|---|---|---|
| `props_small/p00~p63.png` (32px) | 10582d5d-8a97-4d1d-8aa6-548de5e16342 | (166,112)에서 자른 32×32 조각 | p00~p15는 요청 목록이다: 풀 포기, 밀, 데이지, 미나리아재비, 라벤더, 양귀비, 덤불, 열매 덤불, 장작, 상자, 통, 바위, 버섯, 자루, 낙엽, 화분. p16~p63은 덤으로 나온 마을 소품이다. 64개 모두 개별 object로 보관했다(태그 fable-draft) |
| `props_large/l0~l3.png` (96px) | 842c9f01-e9f3-403e-880e-736a354682e3 | (30,40)에서 자른 96×96 조각 | 참나무, 사과나무, 지붕 있는 우물, 가로등. 4개 모두 보관했다(태그 fable-draft) |

## 5. 목업 (생성 없음)

- `mock_ground_v01.png`: 타일 두 벌과 마을 사람을 깐 480×270 화면
- `mock_village_v02.png`: 흙길·풀 위에 소품 76개를 놓고 사람을 걷게 했다. 풀 타일은 좌우를 무작위로 뒤집었다

## 6. 정면 마을 재현 (`village_front/`, Godot `game/scenes/dev/village_front.tscn`)

`village_front_v01.png`을 게임 조각으로 다시 쌓았다. 만드는 법은 `village_front/src/compose.py`(배치표·타일 색 맞춤·내보내기)와 `cutout.py`(다각형 오리기)이고, 입력은 아래 id와 `src/spec*.json`이다.

- 바닥: Wang 타일 4벌(create_topdown_tileset pro, 16px, 세트당 15회). 풀 base e3402d2e-5df7-4f91-9560-0144ba5df603, 흙 base f6aa0f74-0e98-42d5-a09d-2956a3d170a3, 돌바닥 base df0a64cd-9d48-4a97-9861-e1f84e617153, 물 base 4f329061-a2a1-4297-886f-cee91c9430a3. 스타일 그림은 장면에서 자른 바닥 조각이다(흙 (330,150)-(458,210), 돌 (0,190)-(210,226), 물 (270,40)-(340,160))

| 파일 | tileset id | 내용 |
|---|---|---|
| `tiles/dg.png` | 595869ac-2233-44bf-8f47-52f7fcd3e8f9 | 흙 / 풀 |
| `tiles/cg.png` | 8889fd53-b195-411c-a820-f4fca481ab8d | 돌바닥 / 풀 |
| `tiles/cd.png` | a6aa92a2-0945-4cbb-93ed-cf3104f3f159 | 돌바닥 / 흙 |
| `tiles/wg.png` | b16a3257-ae10-42fb-8bca-96eda7a39396 | 개울 / 풀 (transition 0, 굽이침 0.15). 먼저 만든 6f212fb7-a124-465a-a55e-08cc0930aeb0은 둑이 넓어 물이 가늘어져 버렸다 |

- 타일 색: 내려받은 타일을 장면의 37색 팔레트로 맞추고, 풀을 한 단계 밝히고 돌 틈을 흙색으로 바꿨다(compose.py `REMAP`)
- 소품 27개(`props/`): 장면에서 원래 자리 그대로 오렸다. 큰 것은 remove_background(1회)로 테두리만 얻고 색은 장면 픽셀을 그대로 쓴다. 참나무 19b1eda5-e1c3-4f28-b41f-14737ee185f9, 붉은 지붕 집 4b99d838-b055-498a-b211-912c85247c36, 우물 2399f119-4b4f-4bb6-bfe2-be9140f5891f, 제단 35761eb6-0962-4237-983d-1b62ee3bf973, 가로등 279a8dee-fa5f-45ab-a30b-f3ddf1d9ce7d, 다리 a5e008f7-d669-4d59-b47c-35dc3d0aa002, 벤치 ce4f2042-4ad4-4f66-86d6-fe53bc0a51ad·e8030302-b951-46e1-a156-edf95299d9f1, 상자 393fa84c-3efb-4276-b03b-52f25bfbd7b7, 장작 80f3c965-a46b-4474-bc90-0e65fba70e7e·901a3a6d-7149-45de-aa39-adea4b3f4cda·4b7d8912-b089-408e-bf42-6aa0e88eecaf. 예배당·뒷집 셋·울타리 셋·돌담 둘·오른쪽 상자 무리·파란 지붕 모서리·나무 밑 장작·위쪽 장작·왼쪽 가장자리 나무·오른쪽 위 덤불은 다각형으로 오렸다(`src/spec*.json`, 생성 없음). 쓰지 않은 remove_background 결과 7회(예배당, 돌담 둘, 뒷집 둘, 오른쪽 상자, 파란 지붕 모서리)는 버렸다. 돌담 둘·가장자리 나무·덤불은 둘레의 풀까지 함께 오린 것이라 다른 자리에는 그대로 못 쓴다
- 바닥 장식 61개(`decor.png` 한 장, 자리는 `layout.json`)와 왼쪽 햇빛(`glow.png`)은 장면 픽셀에서 자동으로 뽑았다(생성 없음). 그늘 3곳(예배당 오른쪽, 나무 밑, 돌담 틈)은 엔진의 반투명 검은 다각형이다
- 비교(480×270 화면의 왼쪽 위 458×256, 픽셀 차 15 초과 비율): 1차 25.3% → 2차 22.0% → 3차 19.5%. 2차 뒤에 검토자 한 명이 차이 목록을 냈고 3차에 반영했다. 이 숫자는 화면 대부분이 그림에서 오린 조각(소품 56%, 왼쪽 가장자리 바닥 데칼 9%, 장식 4%)이라 좋게 나온다. 타일로 깐 바닥만 보면(화면의 32.5%) 58%가 어긋난다. 화면의 458×256 밖은 검게 가린다
- 마을 사람 `villager_v02/`: create_character v3 + 레퍼런스(장면 (426,155)-(445,183)의 마을 사람을 오리고 머리 윗줄을 손으로 둥글게 함, `ref_south_from_scene.png`), 32px 4방향 1회, character 4f33863d-0edf-4bd2-80bc-72eb6e8c7d69. 걷기 walking-6-frames 4방향 4회, group 182d4477-da10-4c0e-a8ff-5bf392074daf. 남쪽만 장면 크기(17px)이고 나머지 방향과 남쪽 걷기는 4~5px 크다
