# fable-surface — 새 화풍 지상 한 화면 (2-2b, ● R67)

game-concept §14 2-2b: 북극성(`../fable-draft/village_front_v01.png`) 화풍으로 지상의 바닥·나무·돌·채집물·플레이어 몸 한 벌을 다시 그렸다.
게임은 언제나 이 그림이다(R101).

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
- 그림 점검 2026-12-11 1번(art/q2-ground): 북극성에 순흑 #000000이 있어 흙 가장자리 37px이 순흑으로 맞춰졌다. 땅에서는 #3f221f(§0 부드러운 갈색 외곽선)로 바꾼다(`outline_ground`)
- 다듬기 3(1211, 그림 점검 1번의 남은 것, 생성 0회): 밭의 긴 곧은 경계가 16px 한 칸의 되풀이였다. `tiles_grass-soil_f01.png`(와 물 준 판) 아래에 4×4 묶음 둘을 더해 곧은 경계 네 타일만 다른 톱니로 넣는다(`soil_edges`, `tools/art/wang_edges.py`: 그 타일의 띠를 경계를 따라 거꾸로 깐 판, 대각선 짝 타일의 띠를 전치해 깐 판. 이음매 줄은 그 타일 그대로). 고랑이 가로라 흙 쪽은 경계에서 2px(`SOIL_REACH`)까지만 띠를 가져오고 나머지는 온전한 흙 타일로 채운다(고랑이 세로로 돌거나 뒤집히지 않게). JSON은 16타일 그대로, 게임의 TilesetBuilder가 아래 묶음의 타일을 같은 모서리의 후보로 더한다(`_add_wang_variants`, 보기만). 전후 화면(창, 1배와 3배): 저장소 밖 `polish3-1211/art/soil_edges_{before,after}{,_x3}.png`, 확대 비교 `soil_edges_before_after.png`
- 그림 점검 8번(art/q2-ground): 재가 차가운 회보라 3색이라 아스팔트처럼 읽혔다. ASH_RAMP를 §4 기반색 #2e2a26·#4a423a·#6b5e4f로 바꾸고, 안쪽 변형 셋에만 금 위의 가는 #5e2d7a 맥과 뼈 #d8d2c0·불씨 #8f1a1a 점을 칸마다 다르게 얹는다(`ASH_MARKS`, 모양은 그대로 색만, 6색). Wang 세트와 그 온전한 재 타일은 맥 없이 둔다(같은 자리에 찍히지 않게). 생성 0회

## 2. 플레이어 몸 (create_character pro 32px low top-down + animate_character skeleton-v3)

지금 게임의 몸은 §6(조각 인형)이다. 걷기 첫 장의 머리와 옷 색만 여기서 왔고, 아래 프레임은 기록으로 둔다.

- character `fe8931d5-72c3-4e57-b018-056e8cc1c8b9` "fable player body p1". 레퍼런스: `../fable-draft/villager_v02/ref_south_from_scene.png`(북극성에서 오린 사람)
- 설명: "small chibi village adventurer, two heads tall, big round head with messy brown hair, simple blue-grey tunic with a brown belt, dark trousers, brown boots, thick dark brown outline, chunky flat shading"
- 걷기 `walking-6-frames` (group a11e81a5-457a-4056-b4d2-c732ced03170), 숨쉬기 `breathing-idle` (group 808da69e-9f84-4107-b6ec-180f0d6dda70), 남·동·북. 서는 동을 뒤집는다
- build.py(2-3까지): 남쪽 걷기에 남은 외곽선 없는 덩이(레퍼런스가 든 짐) 지우기, 머리 줄을 회전 그림 머리로 맞추기(얼굴 변화 8% → 2%), 떨어진 점 지우기, 발을 31줄에. → `body_f01_walk.png`(6×3칸), `body_f01_idle.png`(4×3칸)
- 키 약 18px(프레임 32 그대로)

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

- 채집물: `item_<id>_f01.png` 16×16 그대로(기존 그림과 같은 자리). 보라 줄 돌만 줄을 더 밝힌다. 재 버섯은 갓의 윗 가장자리(외곽선이나 빈칸 바로 아래의 밝은 픽셀)를 #e6e5f4로(품질 점검 1211, 그림 점검 10번: 아이콘이 이 그림이라 핫바 칸의 회색에 묻혔다). 납작한 돌과 곰팡이 돌은 2026-12-30부터 손그림이다(`../../05-ui/fable-icons/src/redrawn.py --copy`가 여기까지 쓴다)
- 장식: `decor_f01_1..13.png`, 팔레트에 맞추되 REMAP 없이(바닥 풀보다 한 단계 어둡게, 북극성처럼). 어두운 풀덩이(f16)와 잔가지(f28)는 튀어서 뺐다
- 나무: `tree_f01.png` = `../fable-draft/props_large/l0.png`(96×96, 생성 없음). 그루터기 `stump_f01.png`는 f14를 같은 캔버스 밑동 자리에

## 4. 확인한 것

`game/shots/s23_fable_altar.png`(저녁 끔), `s23_fable_evening.png`(저녁), `s23_fable_trees.png`(나무 사이), `s23_old_altar.png`(기존 그림, 같은 자리).

## 5. 몸 동작 11종 · 상징 장비 · 몸 색 (2-3, R70)

동작 그림은 §6이 바꿨다. 상징 장비는 그대로 쓴다. 아래 생성 기록과 원본(`src/actions/raw/`)은 남겨 둔다. 그때의 actions.py는 커밋 bb8102e에 있다.

- 도구: PixelLab MCP `animate_character` v3, 같은 캐릭터 `fe8931d5-…`. 생성 58회 = v3 custom 49(방향마다 1회) + 버린 skeleton-v3 `taking-punch` 9(3방향 × 3). 2026-12-08, 다른 에이전트와 같이 써서 잔액 1392 → 1183. 64px 캔버스, 서는 동을 뒤집는다
- 시작 그림 = 걷기 첫 장을 64칸 (16, 16)에 둔 `src/actions/start64_<방향>.png`(업로드해 custom start frame). 끝 그림도 같은 그림(사망만 끝 없음). 프레임 6(곡괭이·괭이·낫·마법·도끼·피격) / 8(물주기·검·활·던지기·사망, 7장은 8장 중 고름)
- 프롬프트 = 시점 문구 + 동작 + 도구 한 개 + 끝 문구. 시점: 남 "facing the viewer the whole time, never turning sideways", 동 "seen from the side facing right the whole time … the body and face stay in side view", 북 "seen from behind the whole time … the back stays toward the viewer, never turning around". 끝: "no motion trails, no swoosh lines, no arcs, no effects; same clothes and colours throughout". 예(곡괭이 남): "holding exactly one small iron pickaxe with a short wooden handle in both hands, raising it up above the head, then striking it straight down at the ground just in front of the feet, then lifting it back up; the pickaxe head is small, no wider than the character's head". 방향별 전문은 그룹 id로 남아 있다
- `palette`: 도구 동작은 몸 31색 + 쇠 `#4a4c56 #767a82 #a6a8aa`(물주기는 물 `#5b8db3 #9cc7e3`, 마법은 쇠 대신 금빛 `#f2c94c #ffe8a0`). v3는 이 팔레트로 휘두름 호를 볼 분홍(#f3ae94)·밝은 살색(#edb864)으로 그려서, 다시 뽑은 것(아래 굵게)은 그 두 색을 뺐다. 자세(피격·던지기·사망)는 팔레트 없이
- 원본은 `src/actions/raw/<이름>_<방향>.png`(+ `frames.json`), 만들기·검토는 `src/actions.py`(머리말에 명령)

| 동작 | 남 | 동 | 북 |
|---|---|---|---|
| 곡괭이 | fa_pickaxe3_s e3af0d5a-5362-4b35-8a6b-69ad8989bda6 | **fa_pickaxe4_e** fecab81d-7b9e-457f-b2b5-855fc5754d49 | fa_pickaxe3_n c93094fe-c745-4c24-b3c0-f3ae9b3b4c0c |
| 괭이 | **fa_hoe2_s** f55edddc-1be6-49c7-a10b-d222fa13ac92 | fa_hoe_e 12e63a2b-85b3-4fb3-9bea-b76d2ad7d86d | **fa_hoe2_n** 692b03a0-e7fe-44c9-b095-5b917173a891 |
| 낫 | fa_sickle_s 49d9483b-b1c5-40ef-815a-aae8bede4a8a | fa_sickle_e f776d106-4bd8-40c8-9c5f-e5ad6fa30012 | **fa_sickle2_n** 39d0ff17-54d1-4b5e-9810-89ad77de6755 |
| 물주기 | fa_watering_s 48ae60a4-1f2c-4c2b-994e-8cd9414d48ba | fa_watering_e 6b5989b0-6909-4757-8dc6-706f34f20264 | fa_watering_n c157341c-eff0-45b7-9795-2bd9be9ecdb8 |
| 검 | **fa_sword3_s** 338100d0-f2a3-46b5-8579-e89a732b96b3 | fa_sword_e d41dc1f8-08ea-4242-b316-698b1790b2b2 | fa_sword_n f177b24e-0b32-4664-b419-8b0aa48a18f1 |
| 활 | fa_bow_s fe598e2f-6ce4-45f0-983f-0efb0db9e2fe | fa_bow_e 5cb1bc9d-39ab-4b66-9ff4-7e1146007348 | fa_bow_n 67dd92ae-b827-4a2e-a1e3-be2b314ce42d |
| 마법 | **fa_magic4_s** 4c11ffcc-f1b9-4665-9f9c-5faeb16bb401 | fa_magic_e a72c414f-7b4a-4b13-9a4d-74f40c66e7cb | **fa_magic4_n** 98f9416c-1055-450c-bab4-14335bfb4f98 |
| 던지기 | fa_throw2_s d8ada262-aea7-4922-a18c-0dcc31748038 | fa_throw_e 70b44b4f-94e7-449b-b170-cca8a129008b | fa_throw_n 365c5dc6-e60f-4f04-b37e-b894ac6277ba |
| 피격 | fa_hurt3_s 2800c470-001d-4033-b931-f880f79e41a7 | fa_hurt3_e 25f0eb3d-4b7d-417b-bb4e-c05cf8ac4b56 | fa_hurt3_n 7ec1dbeb-498d-402b-b460-4c121aac04ef |
| 사망 | fa_death2_s 5ac61062-6bb7-4d74-b10b-d6e3abad78d9 | fa_death_e 5085d679-a1e2-4ba4-8402-4aa2a5f6feea | fa_death2_n b7fd9edc-f539-431d-9b55-d987210aeceb |
| 도끼 | **fa_axe2_s** 92882dd3-8515-475a-88c2-1f80782ac65c | **fa_axe2_e** 761e25ba-0564-4776-92a4-564cfb35f09d | fa_axe_n f1bc6f51-fca5-4b2f-a934-e1debdfce85d |

- 버린 것(캐릭터에 남아 있음): fa_pickaxe_s·pickaxe2_s(호·도구 둘), fa_pickaxe_e·pickaxe3_e(분홍 머리·호), fa_hoe_s(노란 거대 괭이)·hoe_n(분홍 호), fa_sickle_n(낫 없음), fa_sword_s(칼이 머리 위에만)·sword2_s(몸이 뭉개짐), fa_magic2_s(가슴이 흰 덩이), fa_throw_s(뒤로 돌아 얼굴 없음), fa_death_s·death_n(쓰러지지 않고 커짐), fa_axe_s·axe_e(분홍 덩이·호), fa_hurt(skeleton-v3 `taking-punch`, 3방향)·hurt4_s
- actions.py가 고친 것: 시작 그림을 프레임 0에서 찾아 칸 맞추기(차이 0~9), 머리 고정(● R63, 기준 머리를 찾은 자리에 붙임. 사망은 어긋남 20% 넘으면 AI 머리, 마법은 늘 붙임), 외곽선 없는 밝은 덩이(호·불꽃)·흰 점·발밑 땅선·외곽선만 남은 조각 지우기, 도구의 볼 분홍 → 쇠색, 자세는 몸 덩이만 남기고 머리 위를 비움, 몸 31색 + 도구색 6까지로 한 팔레트(자세는 몸색만), RETIME으로 접촉 프레임을 config의 칸에(곡괭이·괭이·낫·도끼·마법·던지기 3, 검 4, 물주기 5, 활 6)
- 상징 장비(● R21) `sig_<직업>_f01.png`: 생성 없이 `actions.py sigs`가 점을 찍었다(쇠·놋쇠·나무는 몸·북극성 색, 외곽선 자동). 팔라딘 큰 방패(십자), 광부 등의 곡괭이, 궁수 등의 큰 활, 성직자 지팡이(12-24 전에는 후광 8×3, 01-01 전에는 등불이 달렸다), 약초사 허리 씨앗 주머니. 기준점 표 `game/actors/rig_anchors_fable.gd`(tools/build_rig_anchors.gd)
- 몸 색: 그때의 도구 `swap_groups.py`(지금은 없음)가 머리 8색·옷 2색(BodyColors.FABLE_HAIR / FABLE_OUTFIT) 밖의 같은 색을 1 옮겼다(눈은 살색 사이라 남김). 걷기·서기도 바뀌어 다시 복사했다
- 미리보기 `body_f01_actions_x2.gif`(13동작 × 남·동·북·서, 2배), 게임 화면 `ingame_f01.png`(성직자, 금발·진홍, 둘레의 직업 더미)
- 남았던 흠 (§6에서 없어짐. 마지막 줄의 "이끼"만 그대로)
  - 휘두름 호가 조금 남음: 곡괭이 북(4·5장), 검 남(4장). 도끼 남 4장 머리 위에 점 하나
  - 검 남은 칼이 작고 휘두름이 작다, 활 북은 활이 머리 위 가는 선뿐, 낫 북은 낮게가 아니라 머리 위로 휘두른다, 괭이 북 두 장에 발밑 선
  - 마법 남·북 다시 (2026-12-09, 사람이 해 보고: 위아래로 공격할 때 몸 모양이 바뀜. 남은 빛 날개가 몸통을 덮어 옷이 흰색이 되고 팔이 긴 막대, 북은 팔을 V로 벌리고 큰 빛 터짐): v3 6회(남·북 3씩, 같은 시작·끝 그림, 몸 30색 팔레트, 빛 없음). 프롬프트 요지: "a small priest praying: raises both forearms in front of the body … elbows stay at the sides; the head, body, legs and clothes stay exactly the same; no light, no glow …". 고른 것 fa_magic4_s·4_n(몸·옷 그대로, 팔만 조금 벌림). 버린 것: fa_magic3_s bc7d5626-5a5d-4073-be8c-e39f23f7797f(분홍 덩이), 5_s 3a57979d-ec98-4f51-b639-df5beb2075a5(몸이 돌아감), 3_n 772b2146-89c2-4d81-88f7-50134e550f89·5_n 5b544f78-1c1c-4ed6-a24f-7ab8f0999081(분홍 덩이). KEEP_EFFECTS는 동(손의 빛 구슬)만
  - 던지기 남·북은 팔 움직임이 작다. 남 1·2장 머리 위 주황 점 하나, 북 0~3장 머리 오른쪽에 작은 돌기(던지는 손)
  - 피격 동 1·2장 손·다리 쪽에 밝은 점 몇 개. 사망은 동만 앞으로 엎어진다(남·북은 옆으로)
  - 남쪽 옷 색은 어깨·아랫단만 바뀐다(가슴은 올리브 속옷), 옷 "이끼"는 기본 청회색과 차이가 작다

## 6. 몸을 조각 인형으로 다시 (2026-12-11)

- 왜: 사람이 두 번 말했다(동작마다 몸 모양이 바뀐다). §5의 그림을 재니(`src/measure.py`) 머리는 모든 장이 같은데, 팔이 움직이지 않는 서기에서도 몸통은 남 54%, 동 42%만 걷기 첫 장과 같았다. 서기가 걷기보다 1~2줄 작아서 동작을 시작할 때마다 튀었고, 도구는 장마다 모양이 달랐다
- 생성 0회. 손으로 찍은 점과 도형이다(방법은 보스 2 `03-pixel/fable-saint`와 같다)
  - `src/rig_parts.py` 조각: 방향마다 머리 하나(걷기 첫 장의 점에서. 12-24에 정수리와 뒤통수를 둥글게), 몸통 하나, 다리 몇 벌, 물뿌리개. 도구 색은 아이템 아이콘에서
  - `src/rig.py` 그리기: 머리·몸통은 정수 px로만 옮긴다. 팔은 어깨에서 손까지의 소매, 도구(검·곡괭이·괭이·도끼·낫·활)는 쥔 자리에서 돌리는 도형 하나라 크기와 색이 늘 같다
  - `src/poses.py` 자세표: 13동작 × 3방향. 장 수와 때리는 칸은 그대로(곡괭이·괭이·낫·도끼·마법·던지기 3, 검 2(12-24 전에는 4), 물주기 5, 활 6). 그 앞 두 장은 들어 올려 멈추고, 때리는 장에 휘두른 자국(검·도끼·낫, 북쪽은 곡괭이·괭이도), 뒤는 남은 힘
- 성직자 손의 빛 `body_f01_magic_light.png`: 마법 시트와 같은 칸의 따로 된 그림. 몸 시트에는 빛이 없다(예전 동쪽 빛 덩이 86px도 뺌). 머리·몸통 자리에 한 점이라도 닿으면 만들기가 멈춘다. 게임에서는 성직자의 마법 동작에만 겹친다(`game/actors/character.gd` HandLight)
- 몸 색: 머리 8색은 머리에만, 옷 2색은 옷과 소매에만 쓰고 만들 때 확인한다. `swap_groups.py --fable`은 더 하는 일이 없다. 남쪽 가슴도 대부분 옷 색이라 옷 색이 잘 보인다
- 방패 북쪽 칸을 그림 왼쪽(왼팔)으로 옮겼다. 오른쪽에 있어서 검 든 손과 겹쳤다
- 광부 곡괭이 남쪽 칸을 (18, 11)에서 (20, 16)으로 내렸다(둘째 점검 p2-start-3: 머리 위에 떠서 둘째 후광처럼 보였다). 머리 옆에 날이 있고 손잡이가 어깨까지 내려온다
- 만들기: `actions.py build` → `sigs` → `copy` → Godot `--import` → `tools/build_rig_anchors.gd` → `measure.py`
- 잰 값 `measure_f01.txt`: 팔·도구가 가린 곳 밖에서 다시 그려진 점 0(39줄 모두). "torso %"는 가려진 점도 빠진 것으로 세므로 팔이 가슴 앞을 지나는 동작은 새 그림도 낮다(활 남 29%). 예전 값은 커밋 bb8102e의 같은 파일
- 검토 뒤에 고침(같은 날). "다시 그려진 점 0"으로는 안 보이는 것 셋을 `measure.py`가 더 잰다
  - 때리는 장에 도구가 움직인 거리: 북쪽 곡괭이 3 → 25px, 괭이 4 → 24px(오른쪽 뒤로 젖혔다가 앞으로), 도끼 10 → 17px, 낫 14 → 17px
  - 남쪽에서 보이는 가슴·허리띠(서 있을 때 12점): 곡괭이·괭이·도끼 0~5 → 8~12. 올릴 때는 오른손만, 왼팔은 밖으로. 때릴 때 두 손이 낮게 모인다. 동쪽도 같다
  - 상징 장비가 가린 도구 든 손: 팔라딘·광부·궁수·약초사가 자기 무기를 들 때 모두 0(성직자 표식은 재지 않는다)
  - 북쪽 활은 머리에서 떨어뜨리고, 북쪽 물뿌리개는 뒤에서 본 그림으로 바꿔 물이 앞 칸에 떨어진다. 쓰러지는 장(사망 3)은 머리까지 돌린 그림, 누운 장은 눈꺼풀 점만 다른 머리
- 플레이 의견 12-24 (사람): 생성 0회
  - 검: 흐느적거림 → 젖힌 자세 2장, 한 장에 크게 휘두르기(자국이 호 전체), 멈춘 자세 3장, 돌아오기 2장. 때리는 칸 4 → 2(선딜 0.4초 → 0.2초, 전체 0.8초는 그대로)
  - 마법: 오른손만(왼팔은 늘어뜨림). 손의 빛도 한 점. 물약 마시기·성수·정화·마법 동작을 쓰는 스킬이 함께 바뀐다
  - 활: 배 앞에 눕거나(남) 머리 위에 뜨던(북) 활을 옆으로 비스듬히 든다(화살은 조준 축 그대로, 활만 기운다, `rig.bow` cant). 시위를 당겨도 덜 둥글다. 등에 멘 활은 귀 옆에 세운 막대 대신 어깨에서 반대쪽 허리로
  - 머리(시안 A~D 가운데 A, 사람이 고름): 정수리를 둥글게, 뒤통수를 목 쪽으로 좁게. 머리 맨 윗줄이 14 → 13이라 후광도 1px 위로. 얼굴은 그대로
  - 활 둘째·셋째 의견: 남·북으로 쏠 때 활과 화살이 몸 가운데(x 16)에 온다. 북쪽은 활의 아래쪽이 머리 뒤에 가리고 당기는 팔은 어깨 안에 머문다. 동·서로 걸을 때 멘 활이 등에 붙는다
  - 다른 동작도 같은 기준으로(12-24): 북쪽 곡괭이·괭이·도끼는 오른쪽 어깨 위로 들었다가 가운데로 내려친다(전에는 팔이 옆으로 뻗음). 북쪽 던지기는 한 팔만 올린다. 남·북 마법은 빛이 몸 가운데에서 나간다. 화살은 네 방향 모두 1px 두께(활 x + 0.5)
  - 성직자 표식을 머리 위 고리에서 등에 멘 등불 지팡이(`sig_cleric_lamp_f01.png`)로(사람이 고름: 고리는 죽은 표시 같음). 01-01에 두 갈래에 옅은 돌을 낀 나무 지팡이(`sig_cleric_staff_f01.png`)로 바꿈(R134, 사람이 정함: 지팡이에 등불이 없다)
  - 발(시안 A~C 가운데 B, 사람이 고름): 다리 바로 아래의 작은 가죽 신. 걸음은 내려앉는 대신 디딜 때 1px 올라간다(내려앉으면 옷이 든 발을 가렸다)
- 다섯 클래스의 기본 옷 (R108, 12-26 사람이 정함: 시안 A "지금 키 그대로"): `body_f02_<클래스>_<동작>.png` 65장, `src/costumes.py`(글자 격자)를 같은 자세에 끼워 `actions.py costumes`로 만든다. 생성 0회
  - 참고: 옥토패스 트래블러의 캐릭터 차림에서 원칙만 말로 옮겼다(직업마다 색 하나와 실루엣 하나, 머리 위의 큰 덩어리, 밝은 천 한 곳). 그 그림은 저장소에 없고 생성 도구에도 넣지 않았다. 주인공들의 특징(모피, 깃털 모자, 초록 옷과 가방, 흰 신관복)은 피했다
  - 정면·뒷모습은 좌우 대칭(가운데 x 15.5, 눈 x 14·17, `costumes.check()`). 첫 시안은 몸의 살짝 돌린 얼굴을 그대로 써서 눈이 옆으로 쏠려 보였다(사람의 지적)
  - 쓰러진 그림도 투구와 모자를 쓴다. 발 줄 아래로 나가는 챙과 망토는 잘라 외곽선을 넣는다. 맨 위는 발에서 24px(팔라딘 깃, 약초사 모자)이라 머리 위의 막대·표시·이름을 4~5px 올렸다. 팔라딘도 투구 아래로 앞머리가 몇 점 보여 머리색 고르기가 먹힌다
  - 옷 색 고르기는 `costumes.OUTFIT`의 천 색 2~3개만 바꾼다(`BodyColors.COSTUME`과 같은 값)
  - 성직자 손의 빛은 넓은 두건을 피해 세 장에서 1px 비켰다
  - 옆으로 걷는 팔(12-26, 사람의 지적: 중간에 손이 작아진다): 늘어뜨린 팔은 옷 그림, 흔드는 팔은 관절 그림이라 손(1~2점과 4점)과 소매가 번갈아 바뀌었다. 이제 앞뒤로 흔드는 팔도 클래스마다 그린다(`costumes.SWING`). 여섯 장 모두 손의 크기가 같고 소매도 같은 굵기다. 마을 주민 넷도 함께 바뀐다
  - 팔라딘 옆모습의 목(시안 A~D 가운데 A, 사람이 고름): 투구 목가리개가 어깨까지 내려온다. 움직일 때의 팔도 강철이다. 정면에서 망토가 팔 옆에 검게 뭉치던 윗부분을 뺐다
- 남은 흠
  - 남쪽에서 활을 당기는 네 장은 활과 시위 당긴 손이 가슴을 가린다
  - 팔라딘이 활을 들면 방패가 활 든 손을 조금 가린다

## 7. 구도 "마"의 참새 (2027-01-01)

- `sparrow_fine_f01.png`: 생성 0회, 코드로 그림(`src/sparrow.py`, `--copy`가 `game/art/fable/`에 넣는다). 한 칸 40×32도트(땅 한 칸 = 64도트), 발이 아래 끝. 가로는 자세 여덟(서기, 둘러보기, 쪼기, 숙이기, 뛰기, 날개 위·가운데·아래), 세로는 수컷과 암컷
- 사슴과 토끼, 그리고 옛 구도의 참새는 `game/art/env/wild.png`(`src/wild.py`) 그대로다
