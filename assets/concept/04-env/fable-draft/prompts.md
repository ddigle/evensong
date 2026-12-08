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
