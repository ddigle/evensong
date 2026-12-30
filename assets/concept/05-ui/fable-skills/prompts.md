# fable-skills — 새 화풍 스킬 아이콘 (2-3, ● R73)

HUD 스킬 줄(1 2 3 R)의 스킬 15개와 자물쇠(잠긴 선택 칸)를 새 화풍으로 다시 그렸다. 16x16으로 #135 아이템 아이콘과 크기와 읽힘을 맞췄다. `ArtStyle.fable`일 때만 쓰고(`game/ui/skill_icons.gd`), 기존 코드 지도 아이콘(12x12)은 그대로다.

- 도구: PixelLab MCP `create_1_direction_object`, 16px, view top-down, 스타일 그림 16x16 8장(우리 그림만). 2회 호출 = 20 generations(2026-12-09, 영수증 10씩). 잔액 1034 → 1014(효과 vfx_workbench는 무료). 다운로드 URL은 적지 않는다
- 원본(생성 결과 그대로)은 `src/raw/a0..a63`, `b0..b63`. 리뷰 묶음은 쓴 칸만 고른 뒤 지웠고, 고른 칸은 태그 `fable-skills`인 오브젝트로 남았다(아래 표)
- 게임 파일은 `src/build.py`가 북극성·#135 아이콘 팔레트로 색을 맞춰 이 폴더에 `<id>_f01.png`로 만들고 `--copy`로 `game/art/fable/skills/`에 바이트 복사한다(test_skill_art가 md5 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/05-ui/fable-skills/src/build.py all --copy` → Godot `--import`
- 대조표 `contact_f01.png`: 클래스마다 HUD 줄(1 2 자물쇠 R) 그대로, 기존 → 새 아이콘, 어두운 칸 위 4배와 1배, 풀 위 1배(2번 칸은 재사용 대기 가림막)
- 게임 화면: `game/shots/s23_fable_skills_c.png`(성직자 줄과 거절 이유 한 줄)

## 1. 생성 (create_1_direction_object, 16px, 묶음당 10 gen)

공통 설명(a): "tiny skill ability icon for a cozy medieval village game, a single bold symbol centred on a transparent background, front three-quarter view, pixel art, chunky thick shapes, every part outlined with a 1px dark brown line, chunky clustered shading, warm hue-shifted palette (ochre, gold, ivory, moss green, terracotta, slate blue), no background, no frame, no shadow"
공통 설명(b): "tiny skill ability icon for a cozy medieval village game, a single bold chunky symbol centred on a transparent background, pixel art, thick shapes that read at 16 pixels, every part outlined with a 1px dark brown line, bright highlights against dark outline, warm hue-shifted palette (amber orange, gold, ivory, terracotta, moss green, slate blue), no background, no frame, no shadow"

| 묶음 | review object | 스타일 그림(우리 그림만) |
|---|---|---|
| a | 3ae9d647-e1a0-4384-8700-22fd8c58ea3a | `game/art/fable/icons/{sword,bow,holy_light,pickaxe,sickle,potion_healing,armor_t1,storage_chest}_f01.png` (#135) |
| b | 4e6b02ce-6f73-4688-ad1e-a7404d087c01 | a에서 고른 칸 a16, a2, a39, a37, a26, a20, a30, a56 (build.py로 색을 맞춘 판) |

a는 스킬마다 네 판(칸 = 판 × 16 + 스킬 순서: taunt, piercing_arrow, heal, ground_slam, potion_throw, crushing_blow, fan_shot, holy_burst, heavy_strike, sweep, guardian_oath, arrow_rain, blessing, rockfall, healing_mist, lock). a의 궁수 셋과 땅 울리기가 1배에서 어둡고 안 읽혀서 b는 더 밝고 굵게 그 넷과 약한 것(낙석·축복·휩쓸기·자물쇠·약제 투척·회복 안개)의 다른 판이다(b0-7 꿰뚫는 화살, 8-15 부채 사격, 16-23 화살비, 24-31 땅 울리기, 32-37 낙석, 38-41 축복, 42-45 휩쓸기, 46-49 자물쇠, 50-63 다시 한 판씩).

## 2. 쓴 칸

| 스킬 | 칸 | object id | 칸 설명(item_descriptions) |
|---|---|---|---|
| taunt 도발 | hand | 없음(`src/build.py`의 HAND 지도). 전에는 a16 eebc18a8-18ad-4d45-9497-dde08bfcb094(방패의 붉은 느낌표) | 외치는 투구의 기사와 붉은 소리 두 줄 (5절) |
| piercing_arrow 꿰뚫는 화살 | b4 | f42c53db-1ad3-41bc-aeb7-8f45aae1fe90 | a chunky arrow with a huge silver arrowhead pointing up-right, an amber comet trail behind it, outlined |
| heal 치유 | a50 | (리뷰 묶음 a의 칸, 오브젝트로 남기지 않음) | 푸른 잎 화환 안의 금 더하기(heal의 네째 판) |
| ground_slam 땅 울리기 | hand | 없음(`src/build.py`의 HAND 지도) | 빛으로 갈라진 흙덩이와 튀어 오르는 돌 |
| potion_throw 약제 투척 | a20 | f6b7dbe6-c275-40d2-9b07-94dfb864b7e1 | a red potion bottle tumbling mid-air with a splash of red drops, outlined |
| crushing_blow 내려치기 | hand | 없음(HAND 지도). 전에는 a37 542a1550-fa88-451b-8db2-c69d68a3ab83(칼과 노란 별) | 왼쪽 아래를 내려치는 칼, 끝에서 터지는 빛 (5절) |
| fan_shot 부채 사격 | b12 | 4998db92-74c3-4d28-9e56-e091dbd870d7 | three thick white arrows fanning upward with bright amber streaks, outlined |
| holy_burst 성광 폭발 | a39 | 3865264c-0d6c-4167-850c-fd26f31afc6c | a white star of holy light with eight gold rays bursting from it, outlined |
| heavy_strike 내리찍기 | a56 | 77944f48-8cef-4d08-b7c6-1467f7608088 | a pickaxe and an orange impact flash on grey stone, outlined |
| sweep 휩쓸기 | b43 | 964bc920-977c-4a2f-81de-55c1baa038eb | a sickle swinging with a wide green crescent slash and leaves flying, outlined |
| guardian_oath 수호의 맹세 | a26 | 8fd261b7-65a2-4b9d-b998-77a4a69d0176 | a golden shield with a white glowing aura around it and a small ivory cross, outlined |
| arrow_rain 화살비 | b16 | e2ce91a1-ea82-44dc-8d16-86f18805fc78 | four thick bright arrows falling straight down with glowing orange tips pointing down, onto an amber target ring, outlined |
| blessing 축복 | a12 | 02728908-51db-4338-8dc9-8a0e2ad1b221 | a golden halo ring floating above two ivory praying hands, outlined |
| rockfall 낙석 | b32 | 9845bd56-077e-4427-9d25-abc01fd3705e | three grey boulders falling down with white motion streaks onto a rust red ring, outlined |
| healing_mist 회복 안개 | b62 | 31db1737-b5cf-4a1c-8440-de73be8d7364 | a puffy pink healing cloud with a red cross, outlined |
| lock 자물쇠 | b47 | f32ff3be-28bc-4c36-9918-25354a82ef9f | a grey padlock with a curved shackle and a dark keyhole, outlined |

2026-12-11에 둘을 바꿨다(생성 0회). 치유는 손바닥 위 금 십자(a2, 29462415-90d4-452a-9eb5-ea25e2cd7262)였는데 같은 줄 R의 축복(모은 손 위 금 고리)과 둘 다 상아색 손이라 닮아서 화환의 금 더하기로, 땅 울리기는 주황 고리(b25, 4b0ab650-7175-47ed-a8aa-36ce85999c5e)가 추상적이라 손으로 찍은 갈라진 땅으로.

## 3. 선택 스킬 열 개 (3번 키, 2026-12-29, 생성 0회)

셋째 칸의 열은 다른 스킬의 아이콘에 색만 입힌 대역이었다. 손으로 찍은 16x16 지도 `src/choice.py`로 제 그림을 준다. 색은 지도마다 따로 적는다(`palette.txt`는 얼려 둔 것이고 청록·유리 파랑·장미색이 없다. 더하면 위 열여섯의 색이 다시 맞춰진다).

- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/05-ui/fable-skills/src/build.py choice --copy` → Godot `--import`. 위 열여섯은 건드리지 않는다(`all`은 Pillow 판이 다르면 픽셀이 같아도 바이트가 바뀐다)
- 대조표 `contact_choice_f01.png`: 클래스마다 1·2·3·R 줄에 선택 스킬 둘을 번갈아 넣은 것, 5배와 1배
- 오른쪽 아래(12열부터, 10행부터)는 HUD의 키 숫자가 덮으므로 알아볼 모양을 두지 않는다

| 스킬 | 그림 | 같은 줄에서 갈리는 것 |
|---|---|---|
| bulwark 빛의 성벽 | 성가퀴가 있는 빛의 벽과 거기 걸린 푸른 방패 | 도발(둥근 회색 방패), 수호의 맹세(금 방패) |
| judgement 심판의 검 | 푸른 빛기둥 속에서 칼끝을 아래로 내리꽂힌 빛의 검과 땅의 고리 | 내려치기(비스듬한 검과 별) |
| spirit_herd 숲의 영혼들 | 빛으로 된 사슴 둘이 달림 | 화살 셋 |
| star_rain 별비 | 꼬리를 끌며 떨어지는 별 셋 | 화살비(곧은 주황 화살과 고리) |
| evening_bell 저녁 종 | 놋쇠 종과 양옆의 울림 | 성광 폭발(금 빛살) |
| rose_window 장미창 | 금테 둥근 창의 파랑·장미 유리와 둘레의 초록 더하기(치유) | 성광 폭발, 화환 |
| upheaval 대지 융기 | 풀밭을 뚫고 솟은 뾰족한 청회색 바위 | 땅 울리기(갈라진 흙덩이), 낙석(떨어지는 돌) |
| bright_vein 빛나는 광맥 | 금빛 줄이 난 바위에서 솟은 하늘빛 수정 | 돌과 흙의 갈색 |
| moon_caps 달버섯 | 갓에 해골이 뜬 청록 버섯과 연두 홀씨(독) | 붉은 병, 풀빛 낫, 분홍 안개 |
| night_forest 하룻밤 숲 | 양옆으로 굵은 뿌리를 뻗은 나무 | 휩쓸기(풀빛 초승달) |

## 4. 시프의 스킬 다섯 (2026-12-30, 생성 0회)

시험 판의 시프(`--test-thief`)가 꿰뚫는 화살, 내려치기, 심판의 검을 빌려 쓰고 있었다. 3절과 같은 법으로 손으로 찍은 지도(`src/choice.py`의 `THIEF`)로 제 그림을 준다. 보랏빛이 다섯을 한 사람의 것으로 묶는다(마무리 일격만 붉다).

- 다시 만들기: `uv run -q --no-project --with pillow python -B assets/concept/05-ui/fable-skills/src/build.py thief --copy` → Godot `--import`. 다른 아이콘은 건드리지 않는다
- 대조표 `contact_thief_f01.png`: 위 빌려 쓰던 것, 아래 둘이 새것(3번 칸에 고를 둘). 스킬 줄 그대로, 8배, 3배, 1배

| 스킬 | 그림 | 버린 것과 까닭 |
|---|---|---|
| slip_behind 파고들기 | 붉은 눈의 이단, 그 머리 위를 넘어간 자국, 등에 꽂힌 단검 | 이어진 활 모양 자국(단검과 붙어 사신의 낫으로 보임), 노란 눈(시프 자신으로 보임) |
| flurry 연속 베기 | 나란한 칼자국 넷, 뒤로 갈수록 밝고 마지막은 붉음 | 엇갈린 두 칼(흔한 공격 표시, 둘로만 보임) |
| finisher 마무리 일격 | 붉게 터지는 가운데에 꽂힌 큰 단검 | 주황(불 무기로 보임), 보라(마법으로 보임) |
| shadow_chain 그림자 잇기 | 붉은 눈의 이단 셋을 잇는 자국 하나, 이을수록 굵고 밝아져 흰 칼날로 끝남 | 뾰족한 두건(불 켠 집으로 보임), 작은 머리(벌레로 보임), 따로 뜬 칼날 |
| shed_skin 허물벗기 | 벗어 둔 그림자가 베여 둘로 갈라지고 시프는 옆에 멀쩡히 섬 | 붉은 폭발(허물을 가림), 빈 옷 하나(시프가 찔린 것으로 보임), 온전한 윤곽(찢은 종이로 보임) |

3번 칸의 둘은 처음 보는 모델 여섯에게 세 차례 물어 골랐다. 마지막 차례의 둘 다 이 두 그림의 모양을 1등으로 꼽았다(스킬을 말해 주는 정도 1~6에서 그림자 잇기 4·4, 허물벗기 5·5). 그 뒤 그림자 잇기는 끊긴 길을 잇고 위아래를 뒤집었다: 평가 때는 키 숫자를 빼고 보였는데, 게임의 칸에서는 흰 칼날이 숫자와 붙었다. 숫자를 얹은 칸으로 한 명에게 다시 보이니 뒤집은 판이 4점, 전의 판이 3점이었다. 아무 설명 없이 무엇으로 읽히는지는 재지 못했다: 평가자에게 스킬의 설명을 함께 주었고 파일 이름도 보였다. 남은 흠: 칼이 뒤로 갈수록 깊어지는 것까지는 말하지 못한다

## 5. 도발과 내려치기를 다시 (2026-12-31, 생성 0회)

게임 사진을 본 평가자(AI)가 도발은 나침반이나 계기판, 내려치기는 여우나 왕관과 칼로 읽었다. 손으로 찍은 지도(`src/build.py`의 `HAND`)로 바꿨다. 게임 사진의 스킬 줄에서 점만 바꿔 실제 크기로, 한 사람에게 하나씩, 기사라는 것만 알려 주고 물었다("누르면 무슨 일이 일어날까").

| 그림 | 사람 | 무엇으로 읽혔나 | 스킬 |
|---|---|---|---|
| 도발, 전의 것 | 1 | 나침반이나 계기판 45, 방패 40 | 막기 45, 방패 치기 25. 도발은 꼽지 않음 |
| 도발, 작은 방패로 모이는 붉은 화살표 | 2 | 화살표 80, 80, 방패 50, 50 | 도발 50, 55 / 끌어당기기 25, 25 |
| 도발, 투구의 얼굴로 가는 화살표 | 2 | 얼굴 85, 85, 고함 65, 60(화살표로도) | 도발 60, 50 |
| **도발, 외치는 투구(채택)** | 6 | 투구 쓴 얼굴 85~88, 소리 75~78 | 도발 45~60, 여섯 모두 첫째 |
| 내려치기, 전의 것 | 7 | 칼 85~90, 금빛 덩어리는 모름(섬광, 불꽃, 왕관, 사람) | 강한 한 방 45~60 |
| 내려치기, 땅에 꽂은 칼 | 2 | 꽂은 칼 75, 80 | 둘레의 광역 피해 70, 62(틀린 뜻) |
| **내려치기, 왼쪽 아래를 치는 칼(채택)** | 2 | 섬광이 터지는 칼 88, 85 | 강한 한 방 70, 60 |

- 도발의 입은 "1" 글쇠의 판에 가려서 첫 두 사람에게 보인 뒤 한 도트 올렸다. 그래도 벌린 입인지는 또렷하지 않다
- 색은 팔레트에 맞추며 조금 달라졌다(평가 때의 얼굴이 조금 더 붉었다)
- 버린 것(묻지 않음): 뿔나팔(통나무로 보임), 별이 뜬 투구(때린다는 뜻이 없음)
