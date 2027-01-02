# fable-icons — 새 화풍 아이템 아이콘 (2-3, ● R70)

옛 그림(04-env 스타일 A 아이템, 코드로 그린 임시 아이콘)이던 아이템 아이콘 61종을 새 화풍으로 다시 그렸다. `ArtStyle.fable`일 때만 쓰고(`game/items/item_icons.gd`), 기존 세트는 그대로다. 핫바·인벤토리·상자·상점·제작 창·바닥에 떨어진 아이템이 모두 이 아이콘을 쓴다.

- 도구: PixelLab MCP `create_1_direction_object`, 스타일 그림 16x16 8장(→ 16px, 후보 64칸), view top-down. 3회 호출 = 30 generations(2026-12-09, 영수증 10씩). 같은 시간 계정 잔액은 1123 → 1034인데 나머지 59는 다른 작업(생물)이다. 다운로드 URL은 적지 않는다
- 원본(생성 결과 그대로)은 `src/raw/a0..a63`, `b0..b63`, `c0..c63`. 리뷰 묶음은 쓴 칸만 고른 뒤 지웠고, 고른 칸은 태그 `fable-icons`인 오브젝트로 남았다(아래 표)
- 게임 파일은 `src/build.py`가 이 폴더에 `<id>_f01.png`로 만들고 `--copy`로 `game/art/fable/icons/`에 바이트 복사한다(test_items가 md5 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/05-ui/fable-icons/src/build.py all --copy` → Godot `--import`
- 대조표 `contact_f01.png`: 아이템마다 기존 → 새 아이콘, HUD 칸(#2e2a26, 테두리 둘) 위 4배와 1배, 끝은 새 화풍 풀 위 1배·2배(바닥에 떨어진 모습). 기존 아이콘은 `src/old/`(그때 도구로 뽑아 둔 것)
- 은 장비 대조표(R79) `contact_t2_f01.png`: 무기마다 기본·1단계·은, 갑옷 셋, 주괴 셋, 광석 셋을 HUD 칸 위 6배와 1배, 풀 위 1배로
- 게임 화면: `ingame_1_f01.png`·`ingame_2_f01.png`·`ingame_3_f01.png`(`--fable-art --time=day --test-inventory --give=...`, 480x270 1배), `ingame_hud_x4_f01.png`(셋의 핫바·인벤토리를 4배로 이어 붙임). 상자 창을 여는 시험 인자는 없어서 상자 화면은 찍지 않았다

## 1. 생성 (create_1_direction_object, 16px, 묶음당 10 gen)

공통 설명(a): "tiny inventory item icon for a cozy medieval village game, a single object centred on a transparent background, front three-quarter top-down view, pixel art, 1px dark brown outline, chunky clustered shading, warm hue-shifted palette (ochre, moss green, terracotta, slate blue), no ground, no shadow"
b·c는 "pixel art," 뒤에 "chunky thick shapes, every part outlined with a 1px dark brown line,"을 넣었다(a의 도구가 가늘고 외곽선이 없었다).

| 묶음 | review object | 스타일 그림(우리 그림만) |
|---|---|---|
| a | b74e7fb7-fda8-4d26-ab89-0a74c26ed8e9 | `game/art/fable/item_{mushroom_a,mushroom_c,stone_a,stone_mossy,wild_healing,wild_buff,wild_poison,mushroom_b}_f01.png` |
| b | 424aa8eb-1784-40b8-bc4b-a7ca5b947aaa | a의 칸 a24, a41, a13, a36, a54, a8, a10, a42 |
| c | 94db8941-de5f-4eb9-8898-4b214f869a1a | 고른 칸 b6, b9, b39, a24, a41, b53, b12, b28 |

a는 아이템마다 한 칸 + 어려운 것 둘째 칸, b는 모두 "outlined"로 한 번 더, c는 괭이(곡괭이와 헷갈림) 12칸과 약한 것(올가미·성물 제작대·등불 기둥·풀 덤불·낫·성수·기운 약초)의 다른 판이다.

묶음 f (R79 은 장비, 2026-12-10, 10 gen): review object `3301bef1-b376-44f0-9399-95cb2ecf8c70`, 16px 후보 64칸, 원본 `src/raw/f0..f63`. 횟수는 도구 값표(16~32px = 10)로 적었다. 공통 설명: "tiny inventory item icon for a cozy medieval village game, a single object centred on a transparent background, front three-quarter top-down view, pixel art, chunky thick shapes, every part outlined with a 1px dark brown line, chunky clustered shading, gleaming polished pale silver metal with white highlights and cool blue-grey shadows, small gold trims, no ground, no shadow". 만든 에이전트가 중간에 끊겨 스타일 그림 목록과 칸별 설명 전문은 남지 않았다(고른 두 칸은 도구에 남은 이름 앞부분만 아래 표에). 쓴 것은 f22·f27 둘뿐이다

## 2. 쓴 칸

| 아이템 | 칸 | object id | 칸 설명(item_descriptions) |
|---|---|---|---|
| pickaxe | b0 | f84feb48-ec84-4fd2-a782-11d8308c8989 | a chunky miner's pickaxe: thick curved iron head and a thick wooden handle, diagonal from lower left to upper right, dark brown outline |
| hoe | c6 | 01ecca7c-df9f-4a05-997e-fcb66f54ceb9 | a hoe seen from the side: vertical wooden pole, at the top a flat iron blade sticking out to the right and bent downward, outlined |
| sickle | c33 | 3f31b6fa-2fa0-4b81-8a68-07e2f7107119 | a sickle with a bright curved iron blade and a stout brown handle, outlined |
| watering_can | b12 | 7d1d0c59-4bee-4c1a-b440-08abbab79653 | a copper watering can with a round body, a top handle and a long spout pointing right, outlined |
| sword | b6 | 7d9766dd-a7d0-4e81-bac2-142a33e096ff | a chunky short sword: wide bright iron blade, gold crossguard, brown grip, diagonal pointing up-right, outlined |
| bow | b10 | efc7341f-c8d8-40f7-87e7-38483508a35d | a chunky wooden bow, thick curved limbs and a pale string, upright, outlined |
| axe | b9 | 61036128-0259-4d35-a724-99a993e2fb25 | an axe icon, broad bright steel bit, stout brown handle, diagonal, outlined |
| holy_light | b14 | 17d42f6d-7fb3-4318-a2c9-4daf8df96c4e | a small golden sunburst of holy light: round ivory-white core, eight short golden rays, dark outline around the rays |
| armor_t1 | b39 | 22647de1-dc5b-48ae-80db-3e2a1a234209 | an iron breastplate with gold shoulder trims, front view, outlined |
| armor_t2 (R79) | f22 | 8064aa2f-393b-4407-aedd-574ed9252b98 | a silver breastplate armour wi… (이름이 잘려 남음. 기존 아이콘 없음) |
| armor_rare | a53 | daa1945e-15ec-45fc-ad3b-fdd428a091d8 | a leather jerkin armour with gold buckles and gold shoulder pieces, front view |
| stone_block | b56 | 0d2c38c7-fdcb-4ec8-a681-f6f7e204fcac | a cut grey stone block, outlined |
| ore_copper (지금은 안 씀, 아래) | a11 | d1955a5c-227a-4770-97f8-5bf833df6b2e | a raw chunk of rock with bright orange copper ore nuggets in it |
| ore_iron (지금은 안 씀, 아래) | b34 | 1a0318e4-961e-4b33-be6e-97913ccc2bb9 | a raw grey rock chunk with rusty brown iron ore patches, outlined |
| ore_silver (R75) | d0 | 3812fc88-ad53-4e4a-92b9-ea4dc62a568c | a chunk of silver ore: dark warm brown rock, three large gleaming silver nuggets, outlined (생성 기록은 fable-dungeon2 prompts.md §2. 기존 아이콘 없음) |
| saint_relic (R77) | e0 | 70cce42e-0b9b-462b-9d1c-2fde72df2390 | a broken piece of a golden halo: a thick curved half ring of bright gold, snapped ends, tied with a violet cloth strip, outlined (묶음 8cd72e8c-6a11-407a-bf58-a91292951c59, 10회, 스타일 그림 ore_silver·lantern·ingot_copper의 f01, 공통 설명은 b·c와 같되 색 이름 없이. 보라를 지키려고 팔레트에 맞추지 않음. 기존 아이콘 없음) |
| ingot_copper | b58 | c4c2a65a-cad6-45c5-8190-3ac3fc8246d4 | a copper ingot, outlined |
| ingot_iron | b59 | 55ee6e79-018f-4a18-8192-50a2764dc46d | an iron ingot, outlined |
| ingot_silver (R79) | f27 | 9d7a6ae3-e7a4-42a0-9a71-43a033f5a929 | two stacked silver ingots, gle… (이름이 잘려 남음. 기존 아이콘 없음) |
| log | a15 | c5993140-12d4-4a9f-a2b1-08eed14a3bca | a short cut wooden log with brown bark and a pale ringed end |
| planks | a16 | cd455418-777c-4ea5-b2f3-356d88e3a0db | a small stack of three sawn wooden planks |
| hide_fine | b48 | 52ba320e-1033-4d35-9ff5-43f05b3f7ecd | a tanned animal pelt spread flat, light brown, outlined |
| hide_worn | b49 | 8b172244-5da0-43ee-9398-d25359378d7f | a dark worn leather hide, folded, outlined |
| rare_essence | a19 | 3cf5405e-8f24-4d3e-90e1-a1658d4b06c0 | a glowing amber teardrop gem with a bright golden core |
| wild_healing (딴 줄기) | b28 | e65de368-a3b4-4720-80d9-18e3b139f569 | a single picked herb stem lying diagonally: three bright green round leaves and two small red berries, outlined |
| wild_buff (딴 줄기) | c45 | 06cd0cd0-b269-4927-9c71-c9e033cdbf8f | a cut stem with a big orange flower and dark green leaves, outlined |
| wild_poison (딴 줄기) | b32 | 4121c306-c770-498f-86e4-cbc53d3a40f5 | a single picked herb stem lying diagonally: mustard-yellow jagged leaves and a rusty red pod, outlined |
| herb_clump | c28 | 89cea5d8-f631-4aaf-ace7-5b3970edc6f9 | a clump of wild green herbs with tiny white flowers, outlined |
| potion_healing | a24 | 28bc19a1-8f47-4fe0-a99a-51921dfb8433 | a small round glass potion bottle with bright red liquid and a cork |
| potion_buff | a25 | 996960ca-13a5-47db-b719-759ee7d63e7e | a small round glass potion bottle with amber orange liquid and a cork |
| potion_poison | a26 | 4881ba8d-3a0d-4c26-89b6-48272273fc11 | a small round glass potion bottle with mustard yellow liquid and a rusty red cork |
| seed_healing | a27 | b4000db4-117b-43eb-99b9-88eeee192ef5 | a small paper seed packet with a picture of red berries on its front |
| seed_buff | a28 | cb6e8dc6-bcfb-4a0e-968d-36ac13f844e6 | a small paper seed packet with a picture of an orange flower on its front |
| seed_poison | a29 | eb744f99-c4f1-43aa-9ace-edc63688abb9 | a small paper seed packet with a picture of a mustard-yellow leaf on its front |
| holy_water | c43 | 28dc9168-930a-4aac-a99e-5e8ae36746b4 | a tall thin vial of shining blessed water, pale blue, gold top, outlined |
| torch (지금은 안 씀, 아래) | a31 | c7b1c2ea-98cb-48fc-adf9-71f99753bf6e | a small iron ground lantern with a warm glowing candle flame inside |
| alchemy_table | a32 | 1b4fd271-a4a4-40d1-a666-d48043302c6f | a small wooden table with three potion bottles on top: red, orange and yellow |
| workbench | b22 | 00de8e47-6de0-4fc9-8016-48f455673cdd | a small wooden carpenter's workbench with a saw on top, four legs, outlined |
| anvil | b24 | 0b5bbc72-4340-41f5-a8f0-80ecab52ee21 | a grey iron blacksmith's anvil on a wooden block, outlined |
| relic_bench (지금은 안 씀, 아래) | c18 | c4bf333f-0ff5-4bef-b0a4-5b9fa30fe320 | a small dark wooden bench covered with an ivory cloth, a gold reliquary box and a lit candle on it, outlined |
| storage_chest | b53 | 9fc85a20-e5d6-425c-b543-462af1fde150 | a wooden storage chest with iron bands and a gold lock, front view, outlined |
| stone_wall (지금은 안 씀, 아래) | b55 | e4c3d17f-eacf-4891-ac85-99a8a5943de1 | a short section of grey stone brick wall, outlined |
| door (지금은 안 씀, 아래) | a38 | 080313c0-4b00-489e-babd-38febbd2d668 | a wooden arched door with iron hinges set in a grey stone frame |
| stone_floor (지금은 안 씀, 아래) | b41 | 0a9cee19-14ab-4e76-9c6c-68db7456daa6 | a square of grey flagstone floor seen from above, four slabs, outlined |
| lantern (등불 기둥) (지금은 안 씀, 아래) | c26 | 5687428f-0dd1-4c6d-91a2-d05ef7a300ac | a street lantern on a wooden post with a bracket, warm light, outlined |
| money (지금은 안 씀, 아래) | a41 | 1f324602-d5b8-4cc0-a813-282a87b43525 | a silver coin with a small gold flame stamped on it |
| meat | b46 | f8020613-ced3-4ad1-918f-6d14ad9f79ad | a raw meat haunch on a bone, outlined |
| snare | c16 | 686ddb45-a469-4bba-94a7-2366b7319345 | a hunter's snare: a ring of twisted rope and a wooden toggle, outlined |
| boss_relic | a44 | c0068804-95d7-444f-88e7-d8d1d35c55c2 | a sinister dark stone reliquary box bound with blood-red bands, a demon-orange flame burning inside, grim |

생성하지 않은 21종:
- 버섯 5·돌 6(`mushroom_*`, `stone_*`): 2-2b의 채집물 그림 `game/art/fable/item_<id>_f01.png`을 바이트 그대로(기존 세트처럼 바닥 그림 = 아이콘). 덩이버섯은 2026-12-30부터 손그림이고(아래), 납작한 돌과 곰팡이 돌은 바닥 그림까지 함께 손그림이 됐다(맨 아래 절). 약초 셋은 바닥 그림이 자라는 포기라 떨어진 것과 구별되게 딴 줄기를 따로 그렸고 잎·꽃 색을 포기에 맞췄다
- 1단계 무기 5종(`*_t1`): 기본 무기 아이콘에서 build.py `tier1()`이 만든다. 쇠와 나무를 철 갑옷의 회색(IRON)으로, 금 장식 몇 픽셀(GOLD1), 왼쪽 위에 금 마름모 표식(5x5, 기존 세트의 금 표식 자리). 지팡이(전 이름 성광)는 01-01부터 `staffs.py`가 세 단을 모두 그린다
- 은 무기 5종(`*_t2`, R79): 기본 무기 아이콘에서 build.py `tier2()`가 만든다. 쇠를 차가운 은 8단(SILVER, f 묶음의 색)으로, 나무 자루를 청회색 감개로, 활대는 은으로, 성광은 금 심지 둘레의 빛살만 은으로, 금 장식 몇 픽셀(GOLD2), 왼쪽 위에 금 별 둘을 위아래로(1단계는 금 별 하나. 2026-12-29까지 은 별이었다: 금 하나가 은 둘보다 위로 읽힐 수 있고 은 장비에 묻혀 바꿈)

건설 조각 4종(`stone_wall`, `door`, `stone_floor`, `lantern`)과 놓는 랜턴(`torch`)은 2026-12-11에 놓이는 그림과 같은 색으로 다시 찍은 `../../04-env/fable-stations/icon_<id>_f01.png`으로 바꿨다(생성 없음, 그 폴더의 `src/icons.py`). `contact_f01.png`과 `ingame_*`은 바꾸기 전 그림이다

## 3. build.py가 고친 것

- 알파 0/255(원본이 이미 그랬다). 캔버스 16x16 그대로(모든 칸이 1px 여백 안: bbox 1..15)
- 팔레트: 북극성 37색 + 새 화풍 채집물 14장의 색(바닥에 같이 보이는 색)에서 가장 가까운 색으로(fable-surface build.py와 같은 가중 거리). 성유물(위협 쪽, R19)은 악마 주황·핏빛을 지키려고 맞추지 않는다. 바뀐 정도는 작다(회색이 조금 따뜻해짐)
- 은 주괴·은 갑옷은 팔레트에 SILVER 8단을 더해 맞춘다(북극성의 회색은 따뜻해서 은이 쇠로 보인다)
- 외곽선: 곡괭이 머리만 외곽선이 없어 투명 쪽에 1px(#33211c, 그때의 채집물 stone_c의 짙은 갈색)를 둘렀다. 다른 도구는 b·c에서 외곽선이 같이 나왔다(가장자리의 어두운 픽셀 74~98%)
- 손으로 찍은 픽셀은 1단계·은 무기의 표식, 철과 은 곡괭이·활의 금 장식(GOLD1, GOLD2), 기본 쇠의 빛나는 점(GLEAMS)뿐이다
- 품질 점검 1211(그림 점검 10번, 생성 0회): 1배 핫바 칸(#2e2a26)에서 묻히던 셋. 괭이 자루 오른쪽 줄 8px을 곡괭이 자루의 밝은 나무색 셋으로(`hoe_handle`, 2027-01-01에 손그림으로 바뀌며 지움), 철광석의 갈색 점을 녹빛으로(`iron_rust`, 2026-12-30에 손그림으로 바뀌며 지움), 재 버섯은 바닥 그림(fable-surface `ash_caps_lit`)의 갓 윗 가장자리를 밝혀 그대로 복사(R70). 아이콘 70개를 모두 칸 위 1배로 보고(칸과 밝기 차 24 이상인 픽셀 비율, 그리고 눈으로) 나머지는 읽혀서 두었다(가장 약한 것: 작은 돌 b, 낡은 가죽, 낫 자루). 전후 화면: 저장소 밖 `quality2-1211/objects/icons_{1,2}_{before,after}.png`

## 4. 남은 흠

- 칸마다 따로 생성한 것이라 물체 크기·명암 세기가 조금씩 다르다(물약·씨앗은 크고 밝고, 등불 기둥·성수는 가늘다). 성수 병은 폭 4px라 1배에서 가는 막대로 보인다
- 씨앗 봉투·성수·돌바닥은 짙은 외곽선이 없다(종이 갈색·유리·바닥 타일이라 둠). 풀 위에서는 성수가 가장 약하다
- 1단계 무기는 표식과 색만 다르고 모양은 기본 무기와 같다(● R21 몸 모습은 그대로라 아이콘도 기본에 묶었다).
- 은 무기도 모양은 기본 무기와 같고 색·감개·표식으로만 가른다. 지팡이는 돌의 빛도 다르다. 은 장비는 아직 아이템이 아니라 게임 핫바에서는 보지 못했다
- 성물 제작대·작업대·조제대는 모두 "탁자 위 물건"이라 1배에서 위에 놓인 색(상아 천·톱·물약 셋)으로 가른다
- 아이템이 아닌 코드 그림(제작 창의 제단 올리기 줄, 컬렉션 창의 표식)은 기존 그림 그대로다. 풀 덤불은 바닥 그림이 아직 기존 그림이라(2-2b FABLE_WORLD 밖) 아이콘만 새것이다

## 인챈트 (R89, 2026-12-23, 생성 0회)

원소 결정 셋(`crystal_{fire,ice,earth}_f01.png`)과 마법진(`magic_circle_f01.png`)은 생성 도구 없이 `src/elements.py`가 글자 그림과 도형으로 찍는다. 색은 북극성의 돌 단계와 원소마다 네 단계(결정은 가장 밝은 모서리 한 색을 더 쓴다). 같은 스크립트가 놓인 마법진(`../../04-env/fable-stations/magic_circle_f01.png`)도 만들고, `--copy`로 게임 폴더(두 그림 세트 모두 같은 그림)에 바이트 복사한다. 원소를 입힌 장비의 아이콘은 파일이 없다: `game/items/item_icons.gd`가 원래 아이콘 오른쪽 아래에 작은 보석을 얹는다.
가루 셋(`dust_{fire,ice,earth}_f01.png`, 원소-지형)도 같은 스크립트가 찍는다. 2027-01-01에 자루로 다시 그렸다(맨 아래). 언 냇물과 탄 자리는 파일 없이 `game/world/dust_view.gd`가 그린다.
- 결정 셋을 다시 그림(2026-12-30, 생성 0회): 둥근 끝이 셋으로 갈라진 앞 그림은 땅(초록)일 때 처음 보는 눈(모델) 둘이 하나만 보고 둘 다 식물(알로에, 선인장)로 읽었다. 양 끝이 뾰족한 여섯 모 기둥 하나와 앞에 겹친 작은 것 하나로 바꾸니 둘 다 초록 결정이라 읽었다(확신 4와 3). 셋이 같은 꼴이고 색만 다른 것은 그대로다. 땅바닥에 놓인 모습은 `tools/desk-check/crystals`로 찍는다
- 다시 만들기: `uv run -q assets/concept/05-ui/fable-icons/src/elements.py --copy` → Godot `--import`


## 빈 부위 칸의 윤곽 (2026-12-29, 생성 0회)

"내 장비" 창의 빈 부위 칸에 그리는 윤곽 여섯(`slot_{hat,armor,gloves,bottom,shoes,cloak}_f01.png`, 규격은 가지 `docs/design-gear`의 docs/design/gear.md "다른 항목에 넘길 것", 커밋 cc756c14. 이 글을 쓴 2026-12-29에는 main에 없었다)은 생성 도구 없이 `src/slots.py`가 손으로 찍은 점 그대로 찍는다. 16x16, 그림은 가장자리 2px을 비운 12x12 안(처음에는 1px을 비운 14x14였다. 아래 "칸에 맞춰 줄임"), 색은 `UiText.DIM`(#b8a88f) 하나, 알파는 0과 255만, 1px 선이고 면은 칠하지 않는다. `test_items`가 지키는 것은 16x16, 한 색, 알파 0과 255, 빈 가장자리 2px, 2x2로 찬 곳 없음, 점 30개 이상, 원본과 바이트까지 같음이다(성긴 점무늬의 면이나 그림이 서로 바뀐 것은 잡지 못한다). 물건이 아니어서 `build.py`의 ICONS 표에는 없고, 게임은 부위 칸을 잇는 PR부터 읽는다.
- 처음 보는 눈(모델) 셋에게 여섯을 섞어 보이니 모자·상의·장갑·하의·신발은 셋 다 바로 맞혔다(이때의 망토는 처음 꼴이었다). 장갑은 벙어리장갑, 신발은 목이 있는 장화로 읽힌다
- 망토는 가운데 선이 있는 사다리꼴로 그렸을 때 하나만 볼 때 치마로도 읽혀(하의 칸과 헷갈림) 깃, 둥근 어깨, 걸쇠, 물결 단을 넣어 다시 그렸다. 그것 하나만 보이면 셋 가운데 둘이 망토로, 하나가 흉갑으로 읽었다(둘째로는 종, 가방). 다시 그린 망토를 여섯 사이에 섞어 보인 시험은 리뷰(#383)에서 모델 눈으로만 했다: 셋 모두 망토로 읽었고(확신 3~4/5), 남는 칸이라서가 아니라 제 꼴로 읽었다. 다만 셋 다 상의와 헷갈릴 수 있는 짝으로 꼽았다. 여섯 가운데 가장 약하다
- 칸에 맞춰 줄임(2026-12-29, 생성 0회): 칸은 18x18이고 그림의 바깥 1px 자리로 칸의 안쪽 테가 지나서, 14x14를 다 쓴 모자(챙), 상의(소매), 망토(깃과 오른쪽)가 테에 붙어 보였다(장비 세션이 칸 색과 테로 합성해 보고 알림, 줄인 점도 그쪽의 안). 셋을 12x12 안으로 줄였고 장갑·하의·신발은 처음부터 그 안이라 그대로다. 칸의 테 안에 그린 옛 것과 새 것을 좌우를 섞어 아무것도 모르는 눈(모델) 셋에게 보이니: 셋 다 두 쪽 모두 모자·티셔츠·망토로 읽었다. 더 잘 읽히는 쪽은 모자 옛 것 1·같음 2, 상의 옛 것 1·같음 2, 망토 옛 것 1·새 것 1·같음 1. 칸에 더 잘 맞는 쪽은 모자 새 것 2·같음 1, 상의 새 것 3, 망토 새 것 2·같음 1. 읽히는 것에서는 새 것이 이기지 못했고(모자의 넓은 챙, 상의의 튀어나온 소매가 옛 것에서 더 또렷하다는 눈이 하나씩) 맞음에서 이겨서 바꿨다. 이 항목의 다른 줄에 있는, 줄이기 전에 잰 수(#383의 것)는 모두 옛 그림의 것이다. 함께 그려 본 다른 망토(어깨 걸쇠 둘에 건 꼴)는 고양이 얼굴로 보여 버렸다. 이 짝 시험은 약한 근거다: 짝 그림의 파일 이름(pair_hat, pair_top)이 무엇인지를 말해 주어 이름 맞히기는 이끌렸을 수 있고, 짝마다 좌우 배치가 하나뿐이라 자리 버릇과 옛·새를 가르지 못한다
- 줄인 그림으로 리뷰(#394)에서 다시 잰 것(모델 눈 14): 여섯을 함께 본 일곱에서 모자 7/7(haiku 넷은 투구라 함), 상의·장갑·하의·신발 7/7, 망토 5/7(나머지는 "로브 또는 긴 망토", "로브 또는 긴 외투"). #383과 같은 말·같은 모델 셋은 망토 3/3(확신 3·2·3, 옛 그림은 3·3·4)이고 둘은 티셔츠가 또렷해서 망토로 정했다고 했다("제 꼴로 읽었다"는 옛 망토의 말이다). 망토만 이름 여섯과 함께 3/3(4·3·3), 상의만 2/2(5·5). 같은 차례로 옛 여섯과 새 여섯을 haiku 셋씩에게 보이니 망토를 첫째로 든 것은 옛 2/3, 새 2/3과 "로브 또는 긴 망토" 하나였다. 헷갈릴 짝으로 새 것은 셋 다 망토·하의를, 옛 것은 셋 다 망토·상의를 꼽았고, 새 망토의 둘째 추측에 치마·드레스가 셋 나왔다(옛 것 0). 서로의 칸에 넣은 눈은 없었다. 줄인 망토는 좁아져 종 꼴에 가까워졌고, 처음 망토를 다시 그려 없애려던 읽힘(치마)이 둘째 추측으로 돌아왔다: 여섯 가운데 여전히 가장 약하고, 실제 칸에서 하의와 헷갈리면 다시 그린다
- 다시 만들기: `python3 assets/concept/05-ui/fable-icons/src/slots.py --copy` → Godot `--import` (의존하는 것 없음). 한눈에 보기: `--sheet <파일>`(8배, 이것만 주면 원본은 다시 쓰지 않는다)
- 리뷰에서 다른 눈(모델) 열둘이 본 것(일곱은 여섯 모두, 셋은 망토만, 둘은 상의만): 모자 7/7, 상의 9/9, 장갑 6/7(하나는 "손잡이 달린 컵"), 하의 7/7(넷이 문·아치를 둘째로, 하나는 덧붙인 말로), 신발 7/7. 망토를 아무 설명 없이 하나만 보이면 셋 가운데 하나만 망토라 했고(둘은 조끼·웃옷·외투) 셋 다 종을 둘째로 꼽았다. 설계의 말과 다른 곳: 상의에 짧은 소매가 있다(망토와 갈리게 하는 것이라 둔다), 모자는 투구가 아니라 챙 있는 모자, 장갑은 벙어리장갑

## 철 모자와 은 모자 (2026-12-29, 생성 0회)

`hat_t1_f01.png`, `hat_t2_f01.png`(docs/design/gear.md 10). 빈 모자 칸의 윤곽과 같은 챙 있는 투구를 `src/hats.py`에 손으로 찍었다. 16x16, 가장자리 1px을 비우고 색은 갑옷 둘의 쇠와 은. 철은 쇠 능선과 금 못에 곧은 챙, 은은 솟은 능선과 금 장식에 양끝이 들린 챙이라 그림자로도 갈린다. 아래 석 줄은 비워 내구 줄(y 13~14)에 걸리지 않고, 원소의 돌(x 12~15, y 8~12)은 챙의 오른쪽 끝만 가린다. 물건 번호가 아직 없어 게임에는 보이지 않는다
- 버린 판: 이어진 금띠(모자 리본으로 보여 중산모로 읽힘), 금 테를 두른 챙(노란 내구 줄과 두 줄로 겹침)
- 다시 만들기: `python3 assets/concept/05-ui/fable-icons/src/hats.py --copy` → Godot `--import`

## 음식 셋 (2026-12-29, 생성 0회)

`roast_meat_f01.png`(구운 고기), `mushroom_soup_f01.png`(버섯 수프), `pot_stew_f01.png`(큰 냄비 스튜). docs/design/life.md 7의 표에 있는 셋이고, 이름은 임시다. `src/foods.py`에 손으로 찍었다. 16x16, 가장자리 1px을 비운다. 날고기의 아이콘이 이미 뼈 달린 다리라 구운 고기는 채소를 끼운 꼬치로 했고, 셋은 윤곽(꼬치, 나무 그릇, 발 달린 쇠 냄비)으로 갈린다. 물건 번호가 아직 없어 게임에는 보이지 않는다
- 처음 보는 눈(모델) 넷에게 차례로 물어 고친 것: 꼬치는 고기 다리와 반대로 기울이고 꼬챙이의 양 끝을 보였다(같은 쪽이면 고기와 헷갈리고 당근이나 가지로도 보였다). 수프는 국물을 밝게 채웠다(안이 어두우면 작은 배나 빵으로 보였다). 마지막에 버섯의 자루를 보인 판은 다시 묻지 않았다
- 약한 근거다: 평가자에게 붙는 git 상태에 세 파일의 이름이 있었다. 모양의 흠을 짚은 말만 썼다
- 남은 것: 냄비가 먹는 것인지 놓는 것인지는 그림만으로 모른다(넷 가운데 셋). 카드의 글이 말한다
- 다시 만들기: `python3 assets/concept/05-ui/fable-icons/src/foods.py --copy` → Godot `--import`

## 읽히지 않던 넷 (2026-12-30, 생성 0회)

`armor_t1_f01.png`(철 갑옷), `wild_healing_f01.png`(회복 약초), `snare_f01.png`(올가미), `hide_worn_f01.png`(낡은 가죽). 위 표의 b39, b28, c16, b49를 대신해 `src/redrawn.py`에 손으로 찍었다. 16x16, 가장자리 1px을 비운다. `build.py`의 표에는 `"hand"`로 두어 다시 돌려도 덮지 않는다. 대조표 둘도 새 그림으로 다시 만들었다(`ingame_*`은 전의 그림)
- 전의 그림은 처음 보는 눈(모델)에게 옷이 아닌 것, 얼굴, 글자 Q, 널빤지 더미로 보였다
- 버린 판: 가는 줄 하나의 고리와 꼬리(글자나 목걸이), 매듭에 회색 천(돌을 단 무기), 줄 하나하나의 밝고 어두운 점(구슬 목걸이), 가운데 구멍 난 가죽(나무 그루터기), 고리가 위에 선 타래(손잡이 달린 바구니), 허리가 가는 갑옷(체스 말), 어깨가 밝은 갑옷(뿔 달린 해골)
- 마지막 그림의 점수(1~5, 다른 물건과 섞은 줄, 저마다 처음 보는 눈(모델) 둘): 철 갑옷 4·5, 약초 5·4, 올가미 4·4, 가죽 4·5. 전의 가죽은 2·2·2·1이었다. 갑옷과 약초를 본 하나는 파일 이름을 보았다고 해서 약한 근거다. 그 뒤 갑옷은 모양을 두고 쇠와 금만 철 모자의 색으로 맞췄다
- 올가미는 "밧줄 타래"로 읽혀 2027-01-01에 다시 그렸다(맨 아래)
- 다시 만들기: `python3 assets/concept/05-ui/fable-icons/src/redrawn.py --copy` → Godot `--import`

## 작은 칸에서 덜 읽히던 셋 (2026-12-30, 생성 0회)

`mushroom_d_f01.png`(덩이버섯), `planks_f01.png`(널빤지), `stone_block_f01.png`(돌 블록). `src/redrawn.py`에 손으로 찍었다. 널빤지와 돌 블록은 위 표의 a16, b56을 대신하고, 덩이버섯은 땅의 그림(`game/art/fable/item_mushroom_d_f01.png`)을 그대로 쓰던 것을 아이콘만 바꿨다
- 점수(1~5, 다른 물건과 섞은 줄, 저마다 처음 보는 눈(모델) 둘, 한 사람은 한 물건의 한 그림만): 덩이버섯 1·1(나무 망치) → 5·5, 널빤지 3·3 → 5·5, 돌 블록 4·4 → 5·5. 그 뒤 덩이버섯과 널빤지는 가장자리 1px을 비우려고 조금 줄였고, 그 판은 한 명에게 다시 물어 덩이버섯 5, 널빤지 4, 돌 블록 4였다. 마지막으로 돌 블록의 회색을 따뜻한 쪽으로 옮겼다(모양은 그대로, 다시 묻지 않음)
- 이기지 못해 버린 것: 괭이(지금 3·3, 새것 3·3에 큰 낫으로 읽힘, 다음 판은 깃발), 철 주괴(구리 주괴의 모양에 철색, 4·4로 같음), 성광(네 갈래 별, 4·4에서 3·3으로 내려감), 버섯 수프(5·5였으나 버섯이 안 읽힘, 버섯을 세운 판은 얼굴로 보임)
- 다시 만들기: `python3 assets/concept/05-ui/fable-icons/src/redrawn.py --copy` → Godot `--import`

## 시프의 단검 셋 (2026-12-30, 생성 0회)

`dagger_f01.png`, `dagger_t1_f01.png`(철), `dagger_t2_f01.png`(은). 엇갈린 짧은 칼 두 자루(시프의 표식은 등의 쌍검). 하나를 `src/daggers.py`에 손으로 찍고, 청동(기본)과 철과 은은 다른 무기와 같이 `build.py`의 `bronze()`, `tier1()`, `tier2()`가 만든다. 16x16, 단계의 별 말고는 가장자리 1px을 비운다. 첫 별이 왼쪽 칼끝을 덮는다. 물건 번호가 아직 없어 게임에는 보이지 않는다
- 처음 보는 모델 넷이 고른 것: 나란한 두 자루(날이 갈라진 칼 하나로 보임)와 부채꼴(집게로 보임)보다 엇갈린 것이 둘 다 1등. 긴 날은 검으로 보여 짧고 넓게 줄였고, 줄인 두 판이 한 번씩 1등이었다. 뭉툭하다는 말에 칼끝을 뾰족하게 하고 자루를 밝게 한 것은 다시 묻지 않았다
- 다시 만들기: `uv run -q --no-project --with pillow python -B assets/concept/05-ui/fable-icons/src/daggers.py --copy` → Godot `--import`

## 무기와 도구의 세 쇠 (2026-12-30, 생성 0회)

처음 가진 것은 청동, 1단계는 철 갑옷의 회색, 2단계는 지금의 푸른 은. 별을 빼고도 갈색, 회색, 푸른색으로 갈린다. 전에는 기본의 쇠도 강철빛이라 철과 별 하나로만 갈렸다. 바뀐 그림: 기본 여섯(`sword` `pickaxe` `sickle` `dagger` `axe` `hoe`. `bow`는 나무라 그대로), 철 다섯(`sword_t1` `bow_t1` `pickaxe_t1` `sickle_t1` `dagger_t1`). 은은 그대로다. 성광은 뒤에 했다(아래)
- `build.py`의 `bronze()`가 마지막에 칠한다(철과 은은 그 전의 쇠에서 만든다). 날 가운데 줄(FULLER)과 정한 점(GLEAMS)에만 빛을 주고, 칼과 낫의 자루는 어둡게(GRIP0)
- 처음 보는 모델 다섯에게 줄 이름을 섞어 물었다. 첫 차례 셋: 지금 것 / 철만 회색 / 거기에 기본을 옅은 갈색 / 기본을 회갈색. 셋 모두 옅은 갈색, 회갈색, 철만 회색, 지금 것의 차례. "철 검이 기본보다 나은가"에 지금 것은 셋 모두 "모르겠다". 둘째 차례 둘: 빛과 어두운 자루를 더한 판이 옅은 갈색을 이겼고 지금 것은 다시 꼴찌. 도끼와 괭이도 청동으로 맞춘 도구 줄이 1등, 검과 곡괭이와 낫만 청동인 줄이 꼴찌
- 그 뒤에 다시 묻지 않고 고친 것: 청동을 팔레트의 색으로(철은 철 갑옷의 색 그대로), 도끼날과 괭이와 곡괭이에 빛나는 점, 낫의 자루를 조금 밝게. 괭이는 여전히 가장 알아보기 어려운 칸이다
- 남은 흠: 몸이 휘두르는 무기와 도구(fable-surface `rig_parts.py`)는 아직 강철빛이라 청동 아이콘과 다르다
- **성광**(2026-12-30, 01-01에 지팡이로 바뀌어 지금은 안 씀): 쇠가 없어 햇살 여덟을 쇠로 본다. 기본은 청동, 1단계는 회색, 2단계는 전의 푸른 은, 가운데 금빛은 셋 다 그대로(`_ray`). 처음 보는 모델 셋에게 별을 지우고 순서를 물으니 전의 것은 셋 모두 가장 약한 금색을 가장 강하다고 했고, 새 것은 셋 모두 맞혔다(확신은 1~3). 거룩한 빛다움은 셋 모두 전의 금색이 낫다고 했지만 하나만 쓴다면 셋 모두 새 것을 골랐다
- 다시 만들기: `build.py all --copy`(대조표까지), 이어서 `daggers.py --copy` → Godot `--import`

## 성수 (2026-12-30, 생성 0회)

`holy_water_f01.png`. 위 표의 c43(가는 유리병)을 대신해 `src/redrawn.py`에 손으로 찍었다. 전의 그림은 처음 보는 눈에게 "거꾸로 선 단검"으로 보였다. 어깨가 네모난 병에 푸른 물, 금 마개, 성광과 같은 네 갈래 별. 물약 셋은 둥근 병에 따뜻한 색이라 꼴과 색이 모두 다르다. 십자는 쓰지 않는다(뒤집힌 십자가 성자의 것이다)
- 처음 보는 모델 넷에게 물건 열둘을 저마다 다른 차례로 섞어 보이고 이름을 물었다: 넷 모두 "성수병"(확신 4·3·3·4). 둘째 후보로 넷이 향수병, 둘이 마나 물약을 들었다. 넷 모두 다른 병과 헷갈리지 않는다고 했다. 평가자에게 프로젝트의 지침이 딸려 가 종교적 세계라는 것을 알고 본 답이라, 병과 물로 읽힌다는 쪽이 더 센 근거다
- 같은 물음에서 나온 것: 물약 셋이 갈리지 않고 은화가 읽히지 않았다(아래)
- 버린 판: 눈물 꼴 병과 금띠를 두른 둥근 병(물약과 꼴이 같다), 물방울 딱지(고리로 보인다), 폭이 좁은 병(별이 십자로 보인다). 이 넷은 묻지 않고 뺐다
- 다시 만들기: `python3 assets/concept/05-ui/fable-icons/src/redrawn.py --copy` → Godot `--import`

## 기운 물약, 독 물약, 은화 (2026-12-30, 생성 0회)

`potion_buff_f01.png`, `potion_poison_f01.png`, `money_f01.png`. 위 표의 a25, a26, a41을 대신해 `src/redrawn.py`에 손으로 찍었다. 물약은 색(약초, 씨앗과 이어짐)을 두고 병과 마개의 꼴만 나눴다: 회복은 지금의 둥근 병 그대로, 기운은 길쭉한 병에 벌어진 코르크, 독은 세모난 병에 네모난 붉은 마개와 녹색 거품. 은화는 제단의 불꽃을 새긴 동전 두 닢이고, 은 주괴가 푸른빛이라 푸른 기가 없는 회색이다
- 전: 처음 보는 모델 넷 모두 기운을 회복, 독과 헷갈린다고 했고 독은 "기름병"이라고 했다. 은화는 모닥불, 화로, 메달로 보였고 셋이 열둘 가운데 가장 모르겠다고 했다
- 첫 차례 넷: 넷 모두 색을 빼도 병 넷(성수까지)이 서로 다르다고 했다. 가장 가까운 짝은 기운과 독(마개가 안 보임). 은화는 회색 불꽃을 본 둘이 "은화"(4, 4), 금색 불꽃을 본 둘이 "은화나 메달"(3, 2). 넷 모두 은 주괴와 언뜻 비슷하다고 했다
- 그래서 마개를 키우고 밝게 하고, 동전은 회색 불꽃에 푸른 기를 뺐다. 새로 물은 둘: 회색에서 뚜렷이 헷갈릴 짝은 없음, 은화 4·4, 주괴와는 하나만 "약하게". 그 뒤 독의 목을 한 줄 줄이고 마개를 목에 붙인 것은 다시 묻지 않았다
- 남은 흠: 독의 노란 물은 풀 위에서 묻히고 마개와 테두리로 알아본다. 기운은 여섯 모두에게 기름병으로도 보였다. 회색에서는 회복의 아랫부분이 어둡다
- 한계: 평가자에게 프로젝트의 지침과 성수의 커밋 제목이 딸려 갔다. 이 두 차례의 성수 답은 세지 않았다
- 버린 판: 병 밖의 녹색 연기(십자 둘로 보여 회복 같다), 가는 병(칸에서 막대로 보인다), 쌓은 동전(통이나 빵으로 보인다), 과녁 무늬 동전(두루마리나 바퀴로 보인다)
- 다시 만들기: `python3 assets/concept/05-ui/fable-icons/src/redrawn.py --copy` → Godot `--import`

## 첫날에 보이는 여덟 (2026-12-30, 생성 0회)

첫날에 만나는 아이콘 54개를 섞어 이름 없이 두 명에게 물어, 못 읽은 것을 `src/redrawn.py`에 손으로 다시 찍었다. 모두 안쪽 14도트 안이다.

| 아이콘 | 전에 보인 것 | 새 그림 |
|---|---|---|
| altar_upgrade, altar_upgrade2 | 계산대, 종 | 옆에서 본 제단(윗돌, 붉은 천을 두른 기둥, 초 셋)과 굵은 금 화살표(둘째는 겹화살표). 코드 그림(`ItemIcons.MAPS`)에서 파일로 옮겼다(`ItemIcons.ROWS`) |
| money | 물방울 무늬 원반, 자루 | 테두리가 밝은 은화 두 닢 |
| relic_bench | 무엇인지 모름 | 천을 덮은 상 위에 촛불과 금 그릇 |
| stone_c | 쇠 주괴, 판석 | 한쪽이 들리고 금이 간 판돌. 땅에 놓인 입체 돌(04-env/hd2d-props)과 같은 모양과 갈색 |
| stone_mould | 이끼 뭉치, 수정 | 잿빛 돌 위에 옅은 녹색 반점 |
| ore_copper, ore_iron | 둘을 서로 헷갈림 | 구리는 주황 덩이가 박힌 검은 돌, 철은 쇳빛 덩이가 붙은 돌(던전 벽의 철맥처럼 잿빛. 전에는 녹빛이었다) |

- 납작한 돌과 곰팡이 돌은 바닥에 놓인 그림도 같은 파일이라 `--copy`가 `item_<이름>_f01.png`까지 함께 쓴다(04-env/fable-surface와 game/art/fable)
- 눈가림(차례마다 새로 두 명, 확신 1~5): 다섯 차례를 물었고, 마지막 판은 제단 올리기를 둘 다 제단으로 읽었다(3, 2). 은화 4와 2, 성물 제작대 4와 3(제단의 상), 납작돌은 다시 그려 따로 물었고 3과 4(거친 돌, 돌덩이), 곰팡이 돌 2와 3(이끼 낀 돌), 구리 4와 3(하나는 달군 돌이라고도), 철 3과 3(하나는 석탄이라고도). 제단 올리기 둘은 서로 비슷해 보인다고 했다(제작 창에서는 줄마다 이름과 재료가 함께 나온다)
- 버린 판: 앞에서 본 제단에 등불을 세 줄로(자루나 베틀로 보임), 쌓은 동전과 세 닢 더미(통이나 해골로 보임), 가는 화살표(제단 위의 십자가로 보임), 둥근 자갈 모양의 납작돌(매끈한 돌로 읽혔지만 땅에 놓인 판돌과 달랐다), 16도트를 꽉 채운 판(칸의 안쪽 틀이 가장자리를 덮음)
- 그대로 둔 것: 성광과 괭이(확신 2~3. 전에 만든 새 안이 이기지 못했다), 수집 창의 화살 표식(코드 그림)
- build.py의 색표는 바닥 그림의 색을 모은다. 두 돌이 바뀌며 다른 아이콘 25개의 색이 따라 바뀌지 않게, 두 돌의 옛 색을 `THEN`에 적어 두었다
- 다시 만들기: `python src/redrawn.py --copy` 뒤에 Godot `--import`

## 마른 뿌리 다짐 (2026-12-30, 생성 0회)

`tomb_root_f01.png`(2027-01-01에 묘비와 뿌리로 다시 그렸다, 맨 아래): 성물 제작대의 "마른 뿌리 다짐" 줄. 닫힌 무덤 그림의 봉인을 오린 자리표시를 대신해 `src/redrawn.py`에 손으로 찍었다. 뚜껑을 뚫고 나온 마른 뿌리, 받침이 있는 돌관, 가운데의 작은 금 봉인과 사슬

- 눈가림(차례마다 새로 두 명, 다른 아이콘 일곱과 섞어 이름 없이, 같은 창의 지도자·성자 부르기와 함께): 마지막 판은 둘 다 "뿌리가 뚫고 나온 무덤이나 제단"으로 읽었다(확신 2, 2). 둘 다 "쓰러뜨린 적을 다시 부르는 줄 셋"에 이것을 골랐다(하나는 약하게). 지도자, 성자와 헷갈린다는 사람은 없었다
- 남은 흠: 다른 둘은 얼굴이고 이것은 물건이라 한 벌로 보이지는 않는다. 뿌리는 사슴뿔이나 손으로도 보인다. 줄에는 이름이 함께 나온다
- 다짐의 줄(지도자, 성자, 무덤)에는 모두 오른쪽 아래에 이름표(9x7, `CraftingPanel.VOW_TAG`)를 얹는다. 지도자 부르기와 다짐 둘이 같은 붉은 두건이었다. 표시가 있으면 다짐이다. 거의 다 칸 밖으로 걸친다(칸 안에 두니 무덤의 봉인을 가렸다). 칸 넷을 본 새 두 명은 둘 다 글씨가 있는 꼬리표로 읽고(4, 4) 표시가 있는 줄과 없는 줄을 갈랐다. 뜻은 값표(3, 2)나 이름표(2, 2)라 했다
- 버린 판: 비석을 엇갈려 감은 뿌리(교차한 뼈나 막대, 돌 거인의 팔, 달걀 프라이로 보임), 자물쇠가 달린 네모난 관(보물 상자로 보임). 그린 사람이 보고 버린 것: 봉인을 감은 뿌리(벌레), 뿌리와 봉인만 따로(나뭇가지와 금화)
- 다시 만들기: `python src/redrawn.py --copy` 뒤에 Godot `--import`

## 돌 (2026-12-31, 생성 0회)

`stone_a_f01.png`(돌). 땅의 그림(`game/art/fable/item_stone_a_f01.png`)을 그대로 쓰던 것을 아이콘만 `src/redrawn.py`에 손으로 다시 찍었다(덩이버섯과 같은 방식). 첫 목표가 줍으라고 하는 물건인데 테두리도 밝은 면도 없어, 640x360의 안을 물은 평가자(AI) 열넷이 모두 흐려서 못 쓰는 칸 같다고 적었다

- 개수가 오른쪽 아래를 덮으므로, 작은 돌은 왼쪽 아래에, 큰 돌의 금은 위에 둔다
- 물음: 게임 사진의 핫바, 창고, 제작 줄에서 돌의 점만 바꾼 것. 처음 보는 평가자(AI)에게 저마다 한 가지만. 숫자는 핫바의 돌에 대한 확신

| | 돌이다 | 쓸 수 있다 | 흐리거나 모르겠는 것 셋에 듦 |
|---|---|---|---|
| 전의 것 (둘) | 65, 60 | 둘 다 아님(모름 50, 꺼진 것 같음 55) | 둘 다 첫째로 |
| 금 간 돌 하나 (셋) | 85, 88, 90 | 75, 78, 80 | 없음 |
| 돌 둘 (셋) | 92, 90, 92 | 85, 80, 78 | 없음 |
| 돌 둘, 가장자리 1px을 비운 마지막 판 (둘) | 85, 85 | 78, 75 | 없음 |

- 버린 판: 둥근 돌(빵이나 달걀), 금이 오른쪽 아래에 있는 돌(개수에 가려 아치로 보임), 작은 돌을 좁힌 판(손가락, 발가락). 묻기 전에 그린 사람이 보고 버렸다
- 다시 만들기: `python src/redrawn.py --copy` 뒤에 Godot `--import`. `build.py`를 다시 돌리면 다른 아이콘의 파일도 바뀐 것으로 나올 수 있다(pillow의 판이 달라서다. 점은 모두 같았다)

## 조약돌 (2026-12-31, 생성 0회)

`stone_b_f01.png`(조약돌). 돌과 같은 까닭과 방식으로 `src/redrawn.py`에 다시 찍었다. 돌 넷을 네 귀퉁이에 두어 오른쪽 아래가 개수에 가려도 셋이 남는다

물음: 게임 사진의 핫바와 상자에서 돌과 조약돌의 점만 바꾼 것. 처음 보는 평가자(AI)에게 저마다 한 가지만. 숫자는 핫바의 조약돌에 대한 확신

| | 돌멩이다 | 쓸 수 있다 | 상자에서 옆의 돌과 |
|---|---|---|---|
| 전의 것 (둘) | 50, 50 | 둘 다 모름(50) | 다른 물건 |
| 베이지와 잿빛 (셋) | 85, 85, 85 | 75, 75, 70 | 셋 모두 "얼핏 같은 물건" |
| 갈색, 청회색, 흰 돌 (셋, 넣은 것) | 80, 85, 85 | 70, 82, 75 | 셋 모두 다른 물건(85). 그래도 가장 헷갈리는 짝 |

- 상자의 돌(`stone_a`)이 "돌, 뼈, 점토 가운데 무엇인지 모르겠다"(45~60)로 떨어진 것은 색이나 크기 때문이 아니었다. 핫바에 조약돌만 있고 돌은 상자에만 있을 때였고, 핫바에도 돌을 두면 같은 돌이 80, 80, 82였다(셋). 돌은 그대로 둔다
- 버린 판: 푸른 잿빛 한 색(철광석과 닮음), 돌 셋(셋째가 개수에 가림), 채도가 높은 세 색(사탕이나 알)

## 철광석 (2026-12-31, 생성 0회)

`ore_iron_f01.png`(철광석). `src/redrawn.py`에 다시 찍었다. 전의 것은 잿빛 덩이 넷이라 석탄이나 자갈로도 읽혔다. 구리와 같은 꼴(돌 하나에 박힌 덩이)로 바꾸고, 덩이는 푸른 쇳빛, 둘레는 녹빛으로 했다

물음: 게임 사진의 핫바와 창고에서 철광석의 점만 바꾼 것. 처음 보는 평가자(AI)에게 저마다 한 가지만. 숫자는 확신, 마지막 칸은 창고에서 은광석과 헷갈리는 정도(0~100)

| | 철이나 철광석이다 | 녹여서 쇠붙이를 만든다 | 다른 답 | 은광석과 |
|---|---|---|---|---|
| 전의 것 (둘) | 55, 55 | 60, 60 | 석탄, 자갈 | 35, 35 |
| 쇳빛 덩이가 박힌 돌 (둘, 넣은 것) | 65, 65 | 80, 72 | 자갈이라는 답 없음 | 45, 45 |
| 모난 쇳조각 (하나) | 60 | 적어 두지 않음 | 수정, 얼음 | 45 |

- 남은 흠: 은광석과 조금 더 헷갈린다. 둘이 나란히 있으면 은이 더 밝고 녹빛이 없다. 이름이 함께 나온다
- 버린 판: 덩이를 더 밝게 한 것(은에 더 가깝다), 모난 쇳조각
- 다시 만들기: `python src/redrawn.py --copy` 뒤에 Godot `--import`

## 인도자의 지팡이 셋 (2027-01-01, 생성 0회)

`holy_light_f01.png`, `holy_light_t1_f01.png`, `holy_light_t2_f01.png`. 이름은 그때 "성광" 그대로였고(2027-01-02에 사람이 "지팡이"로 정함), 여덟 갈래 햇살 대신 새 몸이 드는 지팡이다(R134, 사람이 정함: 두 갈래 머리에 낀 옅은 돌, 단순한 나무 자루, 등불 없음). `src/staffs.py`에 손으로 찍은 글자 그림 하나이고, 단마다 자루의 테(청동, 회색, 푸른 은)와 돌의 빛만 다르다. 왼쪽 위의 별은 다른 무기와 같다
- 버린 판: 돌이 둥글고 갈래가 닫힌 것(돋보기나 손거울로 보임), 갈래가 넓게 열린 것(평가자 하나가 새총이라고도 읽음)
- 처음 보는 평가자(AI) 둘: 다른 물건 다섯과 섞어 이름 없이 물으니 둘 다 마법 지팡이(확신 4). 별을 지운 세 단의 순서도 둘 다 맞혔다(확신 4~5). 곁다리로 나온 것: 창, 푸른 불의 횃불(은)
- 옛 몸의 등에 메는 그림(`04-env/fable-surface/sig_cleric_staff_f01.png`)도 같은 지팡이다
- 다시 만들기: `uv run -q --no-project --with pillow python -B assets/concept/05-ui/fable-icons/src/staffs.py --copy` → Godot `--import`

## 활 셋 (2027-01-01, 생성 0회)

`bow_f01.png`, `bow_t1_f01.png`, `bow_t2_f01.png`. 곧게 선 활은 작은 칸에서 글자 D로 읽혔다. 다른 무기처럼 비스듬히 눕히고 시위를 당겨 화살을 메겼다. `src/bows.py`가 절반만 찍고 나머지는 화살을 접는 선으로 비춘다. 단마다 활대만 다르고(나무, 철 갑옷의 회색, 푸른 은) 금빛 끝은 은에만 있다. 왼쪽 위의 별은 다른 무기와 같다
- 버린 판: 시위가 곧은 것(작게 보면 곡괭이와 닮음), 회색 활에도 금빛 끝을 단 것(은과 헷갈림)
- 처음 보는 평가자(AI) 한 명: 다른 물건 다섯과 섞어 이름 없이 물으니 화살을 메긴 나무 활(확신 5). 별을 지운 세 단의 순서는 맞혔으나 철과 은의 앞뒤는 확신 2라 회색의 금빛 끝을 뺐다. 뺀 뒤에는 다시 묻지 않았다
- 다시 만들기: `uv run -q --no-project --with pillow python -B assets/concept/05-ui/fable-icons/src/bows.py --copy` → Godot `--import`. 그다음 대조표는 `build.py sheet`

## 올가미, 괭이, 가루 셋, 독초, 잿빛버섯 (2027-01-01, 생성 0회)

`snare_f01.png`, `hoe_f01.png`, `wild_poison_f01.png`, `mushroom_ash_f01.png`(`src/redrawn.py`, 위 표의 c6과 b32, 잿빛버섯은 땅의 그림을 대신함), `dust_{fire,ice,earth}_f01.png`(`src/elements.py`). 모두 가장자리 1px을 비운다
- 처음 보는 평가자(AI)가 다른 물건과 섞인 줄에서 읽은 것(저마다 다른 평가자, 확신 1~5)
  - 올가미: 전은 쥔 주먹 2, 밧줄 타래 4. 새 그림은 "올가미 같은 밧줄 고리" 4(둘째 짐작은 구슬 목걸이). 가장자리까지 쓴 초안은 5였으나 칸의 안쪽 테와 겹친다
  - 괭이: 전은 "연장인데 무엇인지 모름" 2, 괭이 3. 새 그림은 괭이 3과 3
  - 가루: 전은 물약병 3과 2. 새 그림은 자루 5, 안에 든 것은 2~3(소금, 곡식, 씨앗). 무엇의 가루인지는 색과 이름이 말한다
  - 독초와 잿빛버섯: 들에서 자라는 모습(04-env/fine-plants)과 물건 그림이 서로 달랐다. 독초는 금빛 잎에 붉은 종 둘(2 → 2, 다만 전에는 가지와 뿌리 두 물건으로, 이제는 한 포기로 읽힌다), 잿빛버섯은 은빛 갓 셋(2 → 5)
- 나머지 서른여섯도 한 명에게 물었고 모두 제 물건이나 그 갈래로 읽혔다. 마법진은 2(보석을 박은 고리)라 남는다. `tomb_root`(무덤의 뿌리, 성물대의 줄)도 2. 둘은 아래에서 다시 그렸다
- 버린 판: 좌우가 같은 독초(여우 얼굴), 휜 줄기에 종 하나(금 바구니), 가는 밧줄의 고리(글자 9), 꼬리가 오른쪽인 고리(글자 Q), 붉은 매듭(구슬 목걸이), 말뚝에 맨 고리(글자 P), 매듭이 위에 있는 고리(교수형의 밧줄), 사린 밧줄 위의 고리, 뚜껑처럼 테를 두른 주머니(솥, 화분), 넓은 날이 자루 위에 얹힌 괭이(도끼)
- 흘린 가루는 왼쪽 발치에 둔다. 오른쪽 아래는 칸의 수량이 덮는다
- 다시 만들기: `redrawn.py --copy`, `elements.py --copy` → `build.py all --copy`(대조표까지) → Godot `--import`

## 마법진과 무덤의 뿌리 (2027-01-01, 생성 0회)

`magic_circle_f01.png`(`src/elements.py`), `tomb_root_f01.png`(`src/redrawn.py`). 둘 다 가장자리 1px을 비운다. 땅에 놓인 마법진은 그대로다
- 마법진: 땅에 누운 모습을 그대로 줄이면 보석 셋이 눈과 코처럼 앉아 얼굴이 된다. 위에서 내려다본 둥근 돌에, 세 원소의 점을 금빛 세모로 이었다
- 무덤의 뿌리: 낮은 상자에서 갈퀴 같은 것이 나온 그림이었다. 곧은 묘비와 그 앞을 비스듬히 가로지르는 마른 뿌리로
- 처음 보는 평가자(AI): 다른 물건 넷과 섞어 이름 없이 물었다(그림마다 한 명, 확신 1~5). 마법진은 "세모가 빛나는 둥근 돌, 룬 돌. 소환하거나 만드는 원일 수도" 2. 무덤의 뿌리는 "금빛 십자의 묘비, 발치를 가로지르는 뿌리나 가지" 묘비 4, 뿌리 2. 그 뒤 뿌리의 끝을 줄이고 부서진 돌을 더해 가장자리를 비웠고 다시 묻지 않았다
- 버린 판: 금테를 두른 마법진(목걸이나 인장으로 읽힘), 둥근 돌을 뿌리가 받친 것(새 둥지, 받침대의 구슬), 어두운 십자의 묘비(뿌리가 뼈나 부러진 연장으로도 읽힘)
- 다시 만들기: `elements.py --copy`, `redrawn.py --copy` → Godot `--import`(대조표에는 둘이 없다)

## 횃불 (2027-01-01, 생성 0회)

`torch_f01.png`(`src/redrawn.py`). 가장자리 1px을 비운다. 땅에 세운 횃불은 그대로다
- 받침돌에 선 횃불을 그대로 줄인 그림이어서, 떨어진 물건을 본 평가자(AI) 여섯이 초, 촛대, 총알, 장기말로 읽었다. 손에 드는 횃불로: 비스듬한 자루, 천을 감은 머리, 갈라진 불꽃
- 처음 보는 평가자(AI): 다른 물건 다섯과 섞어 이름 없이 물었다. "불붙은 횃불" 확신 95. 자루가 더 길고 머리가 작은 안도 93이었다
- 묻지 않고 버린 판: 곧게 선 넓은 불꽃(화로로 읽힐 듯해서)
- 다시 만들기: `redrawn.py --copy` → `build.py all --copy`(대조표까지) → Godot `--import`

## 은 도끼 (2027-01-02, 생성 0회)

`axe_t2_f01.png`. 다른 은 무기와 같은 `build.py`의 `tier2()`가 `axe`(b9)에서 만든다(쇠는 은 8단, 자루는 청회색 감개, 왼쪽 위에 금 별 둘). 손으로 찍은 점은 없다. 처음 보는 평가자에게는 묻지 않았다
- 다시 만들기: `build.py all --copy` → Godot `--import`(대조표는 아직 다시 굽지 않아 이 칸이 없다)

## 성물 제작대 (2027-01-02, 생성 0회)

`relic_bench_f01.png`(`src/redrawn.py`). 월드에 선 제작대가 금 세공인의 작업대가 되어(04-env/hd2d-props `goldsmith.py`) 아이콘도 맞췄다: 나무 쪽에 망치, 천을 덮은 쪽에 만들던 후광
- 처음 보는 평가자(AI): 다른 물건 다섯과 섞어 이름 없이 물었다. "망치와 금빛 고리가 놓인 작업대, 성물 제작대로 추정"(작업대 65, 성물 50). 고리가 후광인지 해인지는 헷갈린다고 했다
- 버린 판: 천을 다 덮은 상 위의 후광과 초(다른 평가자가 "제단" 75로 읽음), 망치 대신 모루(모루 아이콘과 겹쳐 묻지 않음)
- 다시 만들기: `redrawn.py --copy` → Godot `--import`(대조표는 아직 다시 굽지 않았다)

## 제작대와 제단 강화의 외곽선 (2027-01-02, 생성 0회)

`relic_bench_f01.png`, `altar_upgrade_f01.png`, `altar_upgrade2_f01.png`(`src/redrawn.py`의 `SOFT`). 생성해서 고른 작업대, 모루, 상자, 조제대는 외곽선이 곁의 색을 어둡게 한 것인데 이 셋만 검정이라 떠 보였다. 외곽선을 같은 방식으로 만들고, 화살표와 돌에 명암을 넣었다. 꼴은 그대로다
- 처음 보는 평가자(AI) 하나에게 일곱을 한 줄로 놓고 물었다: 한 벌로 보이는 정도 50 → 62, 새 것이 낫다(70). 여전히 제단 둘이 가장 튄다(밝은 크림색과 노랑에 화살표가 붙은 기호라서). 조제대는 병이 뭉개져 가장 흐리다는 말도 있었다
- 다시 만들기: `redrawn.py --copy` → Godot `--import`(대조표는 아직 다시 굽지 않았다)

## 조제대와 성물 제작대를 한 벌로 (2027-01-02, 생성 0회)

`alchemy_table_f01.png`, `relic_bench_f01.png`(`src/redrawn.py`). 조제대는 위 표의 a32를 대신한다: 병 넷이 뭉개져, 월드의 조제대에 있는 구리 증류기와 그것이 떨어지는 붉은 병 하나만 남겼다. 성물 제작대는 반쪽만 보이던 상을 온전한 탁자로 바꾸고 천을 가운데에 늘어뜨렸다
- 처음 보는 평가자(AI) 넷에게 다른 물건 다섯과 섞어 이름 없이 물었다. 조제대(증류기, 셋이 봄): "연금술 작업대" 85, 88, 92. 성물 제작대는 전의 것(둘이 봄)이 "전체가 무엇인지 40", "작업대 60"에 여섯 가운데 가장 어렵다고 했고, 새 것(하나가 봄)은 "장신구 세공대" 60에 쓰임을 "장신구를 만들거나 마법을 거는 곳"으로 읽었다
- 버린 판: 병 둘이 놓인 조제대(90이지만 월드의 것과 다르다), 천이 없는 성물 제작대(고리가 톱니바퀴 60으로 읽힘), 톱을 크게 그린 작업대(작게 보면 침대)
- 남은 점: 새로 찍은 것과 생성해서 고른 것(작업대, 모루, 상자)이 두 무리로 갈려 보인다(둘)
- 다시 만들기: `redrawn.py --copy` → Godot `--import`(대조표는 아직 다시 굽지 않았다)

## 버팀 룬석 (2027-01-02, 생성 0회)

`rune_steady_f01.png`(`src/redrawn.py`). 깨진 푸른 돌조각에 새겨 금을 채운 마름모. 다음 룬석은 표식(`s`, `X`, `Y`)만 바꾼다
- 처음 보는 평가자(AI) 둘에게 들의 돌 일곱, 결정 셋, 광석 둘 등 열다섯과 섞어 이름 없이 물었다(둘째에게는 검푸른 돌에 하늘빛 표식): 둘 다 "룬석"(runestone), 헷갈리는 것으로 꼽은 사람 없음. 그 뒤 칸의 가장자리를 비우려고 몸을 한 줄 줄였고 다시 묻지 않았다
- 버린 판: 테를 두른 네모난 돌과 둥근 돌에 모래시계(넷 모두 "단추나 상태 표시, 기다림"으로 읽음). 묻지 않고 버린 것: 줄기에 빗금을 새긴 돌(금 간 광석 같다), 고리와 별 모양의 표식
- 다시 만들기: `redrawn.py --copy` → Godot `--import`(대조표는 아직 다시 굽지 않았다. `build.py`의 `ICONS`에는 물건이 표에 들어올 때 `"rune_steady": "hand"`를 더한다)
