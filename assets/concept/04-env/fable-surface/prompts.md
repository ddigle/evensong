# fable-surface — 새 화풍 지상 한 화면 (2-2b, ● R67)

game-concept §14 2-2b: 북극성(`../fable-draft/village_front_v01.png`) 화풍으로 지상의 바닥·나무·돌·채집물·플레이어 몸 한 벌을 다시 그렸다.
게임에서는 `--fable-art` 또는 설정 "그림 → 새 화풍 (시험)"으로 켠다(보기만 바뀐다, 기본은 기존 그림).

- 도구: PixelLab MCP. 생성 88회(잔액 1522 → 1434, 2026-12-08). 다운로드 URL은 적지 않는다. 바닥·몸은 아래 id로 다시 받는다. 소품 후보 묶음(review)은 고른 뒤 지워졌고, 고른 칸은 태그 `fable-surface`가 붙은 새 오브젝트로 남았다(아래 표)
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
| 7b0d8fc4-89d9-448b-94da-842e94179df0 | 32 | `../fable-draft/props_small/p11, p12, p06, p03` | 24칸 채택. 게임에는 그루터기(`src/obj/f14.png` = bdd133a5-3afd-4181-8fc4-a8479f335f79)만 쓴다. 채집물로는 사람 옆에서 너무 컸다 |
| b37210a5-8551-4a38-b995-1bf6cfc9c49e | 16 | 없음 | 29칸 채택, `src/obj16/f<칸>.png` (칸 → 오브젝트 id는 아래) |

16px 설명: "tiny ground object for a cozy medieval village game seen from a front three-quarter top-down view, pixel art, 1px dark brown outline, chunky clustered shading, warm hue-shifted palette (ochre, moss green, terracotta, slate blue), transparent background". 칸 0–13은 채집물 14종(build.py ITEMS 순서), 14–29는 풀포기·꽃·잎·고사리 등(장식).

16px 칸 → 오브젝트 id:

- 칸 0: 5faa7939-9535-4c78-ab8c-ea05e78d659a
- 칸 1: c1a70c12-c097-4681-b07e-05ed29207ff5
- 칸 2: 53d826d1-2f7f-4edd-9daf-55457b6874e9
- 칸 3: 91374895-e512-4d00-9a95-6bdcc13f4456
- 칸 4: f2553154-8c10-4bbc-be1d-29ac5c5581e7
- 칸 5: 862e0aea-f339-4c8f-99f5-e24e76f5ad4e
- 칸 6: a69bdb13-407b-45a9-8590-43fa2fef257a
- 칸 7: f85e249a-7420-4c1f-92d2-4d546c4e4100
- 칸 8: 58667d63-ff2d-4149-ac02-85d453d1f890
- 칸 9: 7af9e7e0-0698-4968-8688-15a6c9846135
- 칸 10: ba43b232-dc23-4c19-bcad-8c4b0ff4839d
- 칸 11: e66c881b-1ba3-4c41-95d4-bb241f4d3aae
- 칸 12: 3d8d781e-60ce-4727-bf53-06976b39ec9a
- 칸 13: 6b685ec9-8f60-407c-86b7-8b7217f3b4ac
- 칸 14: bdad8f6d-77d3-449c-a0cd-89d84f4528fd
- 칸 15: c9ba6025-67b3-4a09-be96-a933f4af315c
- 칸 16: 4d3f18a3-8831-4ed8-88e3-93afdcf84bce
- 칸 17: 090bfd5d-6949-42af-947a-ff08bd3501ed
- 칸 18: 50035c67-05ec-4bb9-8fca-137329effd6d
- 칸 19: 6bcc9c21-6b63-4dfc-bf0d-955e54fb7532
- 칸 20: 9ab3a492-82a1-4d9b-a637-35964407b0ee
- 칸 21: b0cb5b01-a68d-43c6-9936-bac078bcb3a6
- 칸 22: ee9e612d-65b0-46e2-856f-e59b0db1e381
- 칸 23: 84cb9d8c-9ffb-4d3a-b1ae-df810fece519
- 칸 24: 8e86a084-4f52-4996-9e6a-9ba104b6a712
- 칸 25: 813ecd35-262d-4639-b1b4-c802303e3a97
- 칸 26: 2fd3c2ec-48df-4764-9489-499894ddfd7f
- 칸 28: 8b72d47b-de79-466f-ac46-ad1feb81a0da
- 칸 29: 932375be-666f-4a90-a566-7d7289fce2e4

- 채집물: `item_<id>_f01.png` 16×16 그대로(기존 그림과 같은 자리). 보라 줄 돌만 줄을 더 밝힌다
- 장식: `decor_f01_1..13.png`, 팔레트에 맞추되 REMAP 없이(바닥 풀보다 한 단계 어둡게, 북극성처럼). 어두운 풀덩이(f16)와 잔가지(f28)는 튀어서 뺐다
- 나무: `tree_f01.png` = `../fable-draft/props_large/l0.png`(96×96, 생성 없음). 그루터기 `stump_f01.png`는 f14를 같은 캔버스 밑동 자리에

## 4. 확인한 것

`game/shots/s23_fable_altar.png`(저녁 끔), `s23_fable_evening.png`(저녁), `s23_fable_trees.png`(나무 사이), `s23_old_altar.png`(기존 그림, 같은 자리).
