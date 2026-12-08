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
| taunt 도발 | a16 | eebc18a8-18ad-4d45-9497-dde08bfcb094 | a round steel shield with a big red exclamation mark painted on it, outlined |
| piercing_arrow 꿰뚫는 화살 | b4 | f42c53db-1ad3-41bc-aeb7-8f45aae1fe90 | a chunky arrow with a huge silver arrowhead pointing up-right, an amber comet trail behind it, outlined |
| heal 치유 | a2 | 29462415-90d4-452a-9eb5-ea25e2cd7262 | a bright golden plus sign glowing above an open ivory palm, small sparkles, outlined |
| ground_slam 땅 울리기 | b25 | 4b0ab650-7175-47ed-a8aa-36ce85999c5e | a round orange shockwave ring around a cracked ground spot with rock chips flying out, outlined |
| potion_throw 약제 투척 | a20 | f6b7dbe6-c275-40d2-9b07-94dfb864b7e1 | a red potion bottle tumbling mid-air with a splash of red drops, outlined |
| crushing_blow 내려치기 | a37 | 542a1550-fa88-451b-8db2-c69d68a3ab83 | a heavy steel sword and a big yellow impact star under its tip, outlined |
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

1배에서 볼 것: 땅 울리기는 금 간 땅의 주황 고리라 읽히지만 추상적이다. 치유(손바닥 위 금 십자)와 축복(모은 손 위 금 고리)은 둘 다 상아색 손이라 위의 십자와 고리로 가른다(둘은 같은 성직자 줄의 1번과 R).
