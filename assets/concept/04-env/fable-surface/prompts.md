# fable-surface — 새 화풍 지상 한 화면 (2-2b, ● R67)

game-concept §14 2-2b: 북극성(`../fable-draft/village_front_v01.png`) 화풍으로 지상의 바닥·나무·돌·채집물·플레이어 몸 한 벌을 다시 그렸다.
게임에서는 `--fable-art` 또는 설정 "그림 → 새 화풍 (시험)"으로 켠다(보기만 바뀐다, 기본은 기존 그림).

- 도구: PixelLab MCP. 생성 88회(잔액 1522 → 1434, 2026-12-08). 아래 id로 다시 받을 수 있다(다운로드 URL은 적지 않는다)
- 원본(생성 결과 그대로)은 `src/`, 게임에 들어가는 파일은 이 폴더에 `src/build.py`가 만든다. `game/art/fable/`은 그 바이트 복사본이다(test_actors가 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/04-env/fable-surface/src/build.py all --copy` → Godot `--import` → `tools/build_tileset.gd`(world/tilesets/surface_fable.tres)

## 1. 바닥 (create_topdown_tileset, pro, 16px, high top-down, transition 0, 세트당 15회)

풀은 fable-draft의 풀 base `e3402d2e-5df7-4f91-9560-0144ba5df603`(upper_base_tile_id)를 이어 받아 정면 마을과 같은 풀이다.
upper(풀): "flat olive-green grass, mostly plain olive with sparse darker clumps and a few small yellow-green blades, low contrast"

| 원본 | tileset id | lower | 그 밖 |
|---|---|---|---|
| `src/ts_soil.png/json` | 662c66a2-a0c1-4005-afee-f3c98e515137 | "tilled farm soil, neat horizontal rows of warm brown furrows of loose earth with darker grooves" | 스타일: fable-draft 흙/풀 세트 595869ac-2233-44bf-8f47-52f7fcd3e8f9, amplitude 0.1 |
| `src/ts_ash.png/json` | 43bb639a-079d-4103-8818-bf84a23d50a2 | "dead ash-grey cracked earth, mostly flat cold grey dust with a few thin dark violet cracks and pale bone-white flecks, grim and lifeless" | amplitude 0.2 |

build.py: 두 세트 모두 북극성 팔레트(37색)로 맞추고 풀을 한 단계 밝힌다(fable-draft compose.py의 REMAP). 재는 회색·보라·뼈색 5단(ASH_RAMP)으로 다시 칠한다(그대로 맞추면 청회색이 물처럼 보였다). 변형 타일은 세트 안의 온전한 타일에서 뽑고, 젖은 흙은 흙 색만 어둡게 한 복사본이다.

## 2. 플레이어 몸 (create_character pro 32px low top-down + animate_character skeleton-v3)

- character `fe8931d5-72c3-4e57-b018-056e8cc1c8b9` "fable player body p1". 레퍼런스: `../fable-draft/villager_v02/ref_south_from_scene.png`(북극성에서 오린 사람)
- 설명: "small chibi village adventurer, two heads tall, big round head with messy brown hair, simple blue-grey tunic with a brown belt, dark trousers, brown boots, thick dark brown outline, chunky flat shading"
- 걷기 `walking-6-frames` (group a11e81a5-457a-4056-b4d2-c732ced03170), 숨쉬기 `breathing-idle` (group 808da69e-9f84-4107-b6ec-180f0d6dda70), 남·동·북. 서는 동을 뒤집는다
- build.py: 남쪽 걷기에 남은 외곽선 없는 덩이(레퍼런스가 든 짐) 지우기, 머리 줄을 회전 그림 머리로 맞추기(얼굴 변화 8% → 2%), 떨어진 점 지우기, 발을 31줄에. → `body_f01_walk.png`(6×3칸), `body_f01_idle.png`(4×3칸)
- 키 약 18px(프레임 32 그대로). 행동 동작은 아직 없어서 숨쉬기 첫 칸으로 서 있다

## 3. 소품 (create_1_direction_object, 각 10회)

| id | 크기 | 스타일 그림 | 결과 |
|---|---|---|---|
| 434e4f9b-1c8c-45d8-873e-0ed45542e7fd | 32 | 북극성에서 자른 장면 조각 3개 | 장면을 베껴서 버림 |
| 7b0d8fc4-89d9-448b-94da-842e94179df0 | 32 | `../fable-draft/props_small/p11, p12, p06, p03` | 24칸 채택(태그 fable-surface). 게임에는 그루터기(`src/obj/f14.png`)만 쓴다. 채집물로는 사람 옆에서 너무 컸다 |
| b37210a5-8551-4a38-b995-1bf6cfc9c49e | 16 | 없음 | 29칸 채택(태그 fable-surface), `src/obj16/` |

16px 설명: "tiny ground object for a cozy medieval village game seen from a front three-quarter top-down view, pixel art, 1px dark brown outline, chunky clustered shading, warm hue-shifted palette (ochre, moss green, terracotta, slate blue), transparent background". 칸 0–13은 채집물 14종(build.py ITEMS 순서), 14–29는 풀포기·꽃·잎·고사리 등(장식).

- 채집물: `item_<id>_f01.png` 16×16 그대로(기존 그림과 같은 자리). 보라 줄 돌만 줄을 더 밝힌다
- 장식: `decor_f01_1..13.png`, 팔레트에 맞추되 REMAP 없이(바닥 풀보다 한 단계 어둡게, 북극성처럼). 어두운 풀덩이(f16)와 잔가지(f28)는 튀어서 뺐다
- 나무: `tree_f01.png` = `../fable-draft/props_large/l0.png`(96×96, 생성 없음). 그루터기 `stump_f01.png`는 f14를 같은 캔버스 밑동 자리에

## 4. 확인한 것

`game/shots/s23_fable_altar.png`(저녁 끔), `s23_fable_evening.png`(저녁), `s23_fable_trees.png`(나무 사이), `s23_old_altar.png`(기존 그림, 같은 자리).
