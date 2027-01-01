# fable-heretics — 이단 5종 + 정예, 새 화풍 (R70)

gameplay-design §9, concept-art-brief §5.6 "○ 이단 5종". 위협 쪽 색은 재·뼈·핏빛 빨강, 이단의 불은 악마 주황, 외곽선은 따뜻한 갈흑(#19100f).
몸 크기는 몸(fable-surface body, PixelLab fe8931d5-72c3-4e57-b018-056e8cc1c8b9)에 맞춘다. 레퍼런스는 그 몸의 south 회전과 북극성 팔레트만.

- 도구: PixelLab MCP. 생성 158회(버린 것 32회 포함, 2026-12-11 애니메이션 손질 7회 포함). 잔액 약 1390 → 1183(2026-12-08, 다른 에이전트와 같은 잔액). 다운로드 URL은 적지 않는다(id로 다시 받는다)
- 다시 받기: `uv run -q --python 3.13 assets/concept/03-pixel/fable-heretics/src/fetch.py <종류> <character id>` (캐릭터 ZIP을 `src/<종류>/`에)
- 다시 만들기: `uv run -q --python 3.13 assets/concept/03-pixel/fable-heretics/src/build.py all --copy` → Godot `--import`. v3 동작의 시작 그림은 `build.py start <종류>`
- 결과: 시트 `heretic_<종류>_f01_<동작>.png`(+ `_elite`, 화염병은 `_emissive`), 효과 `fx_<이름>_f01.png`, 목록 `heretics_f01.json`,
  목업 `heretics_f01_mockup.png`(3배, `_1x`는 1배; 위 풀 바닥은 south, 아래 재 바닥은 east, 맨 왼쪽이 몸, 오른쪽 다섯이 정예 1.2배),
  미리보기 `heretic_<종류>_f01_preview.gif`(2배, S·E·W·N, 걷기 두 번 + 동작)

## 1. 캐릭터 (create_character_pro_flash, 24×24, low top-down, style_image = 몸 south 회전 24×24 자른 것)

usage_description 공통: "same pixel size, proportions (two heads tall, about 17 px), outline and chunky flat shading as this villager".
결과 회전은 32×32 칸에 넣었다(높이 18~22px, 몸은 17~18px).

| 종류 | character id | job id | seed | 프롬프트 요지 |
|---|---|---|---|---|
| knife | 483f81a0-a868-47a4-b7f4-ace420c5bb54 | 123914d1-90d5-49a2-a4a4-48bf43abd8e7 | 1 | 뾰족한 재색 두건, 보라 눈, 핏빛 밧줄 띠, 빈손(칼은 공격에서만) |
| crossbow | f782e17b-704a-4f1e-80fd-143ce1918383 | 40a37364-b832-4a37-b066-572642e140cf | 1 | 가죽 모자, 핏빛 천 복면, 재색 웃옷, 뼈색 끈, 작은 석궁을 두 손에 |
| firebomb | 2b9900c0-5cd2-40e0-a578-6c292045f680 | 07e0d472-1bab-4dcb-909e-16ccbc6a829f | 1 | 그을린 붕대 머리, 주황 눈, 가죽 앞치마, 화염병 띠, 불붙은 화염병 |
| flagellant | 538b5bbd-5063-4c97-9245-da5067a28630 | 6d8ae88e-fbba-4c19-a038-6bc3283d7d81 | 2 | 굽은 등, 대머리, 핏빛 눈가리개, 채찍 자국, 갈색 자루치마, 세 갈래 가죽 채찍 |
| priest | 94e2207e-9b2d-4039-ba10-337164b33eea | d00503a9-2a44-4bb3-9244-c462ec933cd6 | 1 | 뼈색 뾰족 관, 보라 베일, 보랏빛 회색 긴 옷, 뼈색 영대, 향로 달린 지팡이 |

전문(knife): "small chibi hooded heretic cultist, two heads tall, big round head inside a pointed ragged ash-grey hood that shades the face,
pale grey face with two small glowing violet eyes, slightly hunched, ragged ash-grey robe to the knees with a dark blood-red rope belt, empty hands
with no weapon, dark grey foot wrappings, thick dark brown outline, chunky flat shading, grim muted colours". 나머지 넷도 같은 틀에 위 요지를 넣었다
(flagellant에는 "big flat colour areas … few colours"를 더함).

버림: knife pro(create_character, 10회, 031a3489-6901-41b7-8497-fe8061067098, 22~24px로 너무 큼), pro flash 편집(5회, job b3df1334-4be8-4b54-a3ff-44e9eaf9bb6f,
잡티), flagellant 첫 판(6회, 228b791f-1d3e-489c-87c9-d120f40fc315 / job c6090831-0e13-4f36-b826-3bac40948c92, 가는 외곽선·52색).

## 2. 애니메이션 (animate_character, 방향은 south·east·north, west = east 반전)

| 종류 | 동작 | 방식 | group id | 비용 |
|---|---|---|---|---|
| 다섯 종류 | walk | skeleton-v3, walking-6-frames | knife fb87e823-cddd-421a-99ea-e972c33e9a88, crossbow 0b6e893b-9290-49ec-9edf-e17f1a7ac2f4, firebomb 42caf340-e9e0-436d-b1e3-e732e3600695, flagellant 90dba84f-99da-4d23-a98b-7a0f020fa250, priest 021d3b0f-19ea-4b9f-890b-a2d1b3f746bc | 9씩 |
| knife | hurt / death | template taking-punch / falling-back-death | 71727225-de6d-45c1-96f2-3226b7c054b9 / 26df52a7-e375-47b9-a011-110aae80729e | 3+3 |
| crossbow | hurt / death | 같음 | 9a04198b-3424-4300-b0ca-115dffea281a / a1ccfcfe-7209-4fdb-977f-846c709c520f | 3+3 |
| firebomb | hurt / death | 같음 | 5bc85c0b-7ff4-4a59-a262-9ab423b1ce3e / 7bd43ca6-3bce-483a-9337-a54fb15f6dfb | 3+3 |
| flagellant | hurt / death | 같음 | 8db65517-c85b-4750-ad82-4025137041f1 / d556c24c-3436-4fdd-86da-4b8c4183e6e4 | 3+3 |
| priest | hurt / death | 같음 | 78e2de51-cae8-45fb-8b51-9ab3e8023d99 / e989bbbb-ddd4-43d0-91bc-f1132fa47adc | 3+3 |
| knife | attack | v3 64칸 8장, 시작·끝 = start64 | S 83ea3fc2-28b2-4c8e-a757-1a7380ad6923, E 6ffeb1e9-bb80-4637-9c0a-7bb23c7ab696, N d4b270ec-abde-4471-9332-54a94c8fc5b3 | 3 |
| crossbow | attack | v3 64칸 8장 | S d8f1bdfe-9caa-4912-9896-2d33b5cbb5a8, E d3c7ecd2-e985-4b85-87cc-deb2b98c2fe8, N 53eaf954-24c5-4c3e-b0cb-20b2feba61da | 3 |
| firebomb | throw | v3 64칸 8장 | S 1c4f863f-e15c-4694-9097-d49daf7b8d2e, E fae9d863-13c4-44b2-9ddc-0bded25579fd, N 6a3025c3-4701-4f94-bfb9-ba5d5a4d8d51 | 3 |
| flagellant | windup / charge | template crouching / running-6-frames | 7f12e8d3-4034-4ea9-8bed-78795a753297 / f778db53-90b9-4792-8cd3-f13fd17dc9ab | 3+3 |
| priest | cast | v3 64칸 6장 | S cfd70b1a-ebf2-43eb-a6e4-6a32003ad98a, E 9e011d95-6e89-4b3d-acbe-c3dbd9094061, N a6c839ba-a2c3-452c-92bf-af5e445ac2b9 | 3 |
| knife | attack N 예고 1·2열 (rise, 2026-12-11) | v3 64칸 4장, 시작 = start64, 끝 = 겨누는 칸(3열) | 537c2956-187f-448b-a5bf-327316cdfb71 (`rise`, N만 씀) | 1 |
| priest | cast S·N 다시 (cast2, 2026-12-11) | v3 64칸 6장, 시작·끝 = start64 | 15ff8c85-8c0f-4ef6-987d-c0bf7ec40528 (job S b9ed9913-9c5b-4015-af0f-bf29e93d7dc2, N 37dfcbd0-aae6-441c-92ad-0823bc6a9c5e) | 2 |

v3 프롬프트(방향마다 "facing the viewer / seen from the side facing right the whole time / seen from behind the whole time"로 시작하고
"exactly one …, no motion trails, no effects; same size, clothes and colours throughout"로 끝남):
- knife: "pulls a small sickle-shaped dagger from its belt (the curved grey blade is short, about as long as the heretic's head is wide), raises it beside the hood, then stabs and slashes it fast down and across …"
- crossbow: "raises the small wooden crossbow in both hands up to the face / shoulder and aims it …, holds the aim perfectly still for several frames, then shoots: the crossbow jerks up a little with the recoil, then lowers it …". N 다시 뽑기: "… the crossbow is small, no wider than the shoulders, mostly hidden in front of the body …"
- firebomb: "draws the burning flask back over the shoulder, swings the arm over the head and lobs the flask forward so it leaves the hand, the hand stays empty for a moment, then pulls a new burning flask from the belt …"
- priest: "raises the censer staff high in one hand so the small hanging censer swings out once, holds it up for a moment as if blessing an ally, then lowers the staff …"
- knife rise(N): "seen from behind the whole time: draws exactly one small sickle-shaped dagger from its belt (the curved grey blade is short, about as long as the head is wide) and lifts it steadily up beside the hood, ready to strike …"
- priest cast2(S·N): "… lifts the one censer staff it holds in its right hand straight up high above the hood (the long staff stays whole and in that same hand, its shaft always joining the hand to the small hanging censer at its top), the censer glows gold for a moment at the top as if blessing an ally, then lowers the staff back to its side; exactly one staff, no motion trails, no loose sparks …"

버림: knife attack 첫 판(3회, 72f935ec-81d2-4d22-a84f-d1c2834358d9 / bee22c76-f8eb-466d-b600-596865eae85e / fa669342-4643-42ea-b595-fa6e95eb7770, 몸만 한 군도와 휘두름 호),
crossbow N 첫 판(1회, 6e03e318-1a17-4ede-9fe4-d69419bd0d4c, 몸 두 배 폭의 석궁을 머리 위에), knife rise S·E(3회: 537c2956 묶음의 S job 487b2f01-eb04-4cbe-944d-9d1b2dfda7f3 · E job e401a1c8-ed78-4b3d-8a7f-27c41e57c163, S 다시 7147ff60-bd7c-4932-8518-c437a9996626 `rise2_s`: 장대 낫·곡괭이 같은 칼, 휘두름 호, 머리 위에 뜬 칼. 겨누는 칸과 다른 무기라 1·2열에서 무기가 바뀌어 보였다. 원본은 지움), crossbow attack S 다시(1회, attack3_s, group 9893bf3d-9b60-4c95-9986-aebfb52a6943 / job 302d9d81-215b-40a1-87c2-fc7cff2bf7f0, "… lifts the small dark brown wooden crossbow … pointing straight at the viewer …, then shoots: the crossbow and both arms kick up 2 pixels with the recoil …": 갈색 석궁이 어두운 몸에 묻혀 1배에서 안 보이고 쏘는 두 장에서 석궁이 머리 위로 사라짐. 지금의 뼈색 대각선 + 시위 호가 더 잘 읽혀 그대로 둠), firebomb throw-object 템플릿(3회, 2e434588-a4b2-4bf1-8289-fd3460840111, S는 바닥에 엎드리고 N은 던지지 않음).

## 3. 스크립트 손질 (build.py, 생성 없음)

- 걷기: walklock.skel_lock + add_bob, style_b.cut_fixed(21차와 같음). 서기(idle)는 회전을 걷기 자리에 두고 머리·어깨를 1px 내린 숨쉬기 4장
- hurt / death / 템플릿 동작: 회전으로 머리 고정(style_b.head_lock, 머리가 기운 장은 AI 머리 유지), 걷기와 같은 발 자리로 자르고
  첫 장 발끝을 서기와 맞춤(템플릿의 땅이 1~2px 높아 맞을 때마다 뜨던 것)
- v3 동작: 시작 그림 = 손질한 걷기 첫 장(64칸 (16, 16)), 생성 장을 시작 그림에 맞춰 놓고 머리 고정, 몸에서 4px 넘게 떨어진 16px 이하 조각(휘두름 점·불꽃 튐) 지움
- 장 순서(order)로 나쁜 장을 건너뜀: knife S의 장대 낫(2~4장)·E의 곡괭이 같은 장(4~5장), crossbow S의 머리 위로 날아가는 화살(2·5장, 머리 위는 잘라냄)
- firebomb throw는 머리 고정을 끔: 시작 그림의 머리 띠에 화염병이 같이 있어, 던진 뒤에도 병이 다시 붙음
- 애니메이션 손질(2026-12-11): knife attack 1~3열이 한 그림이라 칼이 1열에서 툭 튀어나오고 겨누는 동안 그대로였다. S·E의 1·2열은 겨누는 칸에서 몸 밖으로 올라온 팔과 칼(허리 위, 쉬는 그림의 몸 옆으로 뻗은 조각만)을 5px, 2px 내린 그림(`lowered()`, order의 `("lower", 장, px)`)이라 같은 칼이 같은 쪽에서 올라온다. 겨누는 칸의 두건은 쉬는 그림보다 2px 높아 그 가장자리도 몸 밖이지만 내리지 않는다(내리면 남쪽 1열에서 두건 외곽선이 눈을 덮었다, #181 리뷰). N은 rise 묶음(`more`, order의 `("rise", 장)`)으로 어깨에서 칼을 들어 올린다. priest cast S·N은 cast2로: 머리 고정이 지팡이 자루를 지워 꼭대기가 떠 있었으므로 S·N은 머리 고정을 끄고(`lock` 방향별), N은 향로 둘레의 1~2px 불티도 지움(`specks`). E는 그대로(바이트 같음). 칸·열·key는 그대로
- 색: 북극성 37색 + 위협 색(재·뼈·핏빛·악마 주황·타락 보라)에 맞춤, 합이 110 아래는 외곽선 #19100f. 종류마다 회전에 쓰인 색만
- 색 바꿈: crossbow 복면 녹빛 #8a4032 → 핏빛 #c8321f. flagellant 눈가리개·채찍 자국 → #c8321f / #8f1a1a(S·E만, N은 녹빛이 머리 살색이라 둠)
- flagellant stun = hurt의 1·2·3·2칸(반복)
- 정예(`_elite`, 같은 배치): knife 두건 핏빛, crossbow 모자·웃옷 보라, firebomb 붕대·옷 뼈색, flagellant 살 잿빛, priest 관·영대 금색. 모두 팔레트 안의 색(검사함)
- firebomb `_emissive`: 불 색(눈 포함) 자리 A=255, RGB = 빛 세기(boss 형식)
- 밤에도 보이는 예고(플레이테스트 night-3, 생성 0회): `heretic_knife_f01_attack_emissive`(겨누는 칸과 내려치는 칸의 칼날: 공격에만 있는 #efe8d6 가장자리와 거기 붙은 칼날 색), `heretic_priest_f01_cast_emissive`(같은 칸에서 쉬는 자세의 꼭대기보다 위로 올라온 지팡이·향로, 외곽선 제외). `build.py masks`가 다 만든 시트에서 만든다. 정예도 같은 마스크

## 4. 효과 (코드로 그림, 16×16)

`fx_bolt_f01`(석궁 화살 1장, 동쪽을 향함), `fx_flask_f01`(화염병 심지 불 4장 반복), `fx_burn_f01`(불타는 땅 4장 반복, 가장자리 비침),
`fx_heal_f01`(보라 불티가 오르는 4장), `fx_shield_f01`(보라·뼈색 고리가 숨쉬는 4장, 상징 없음). 불·마법 효과는 `_emissive` 함께.

`fx_shield_fine_f01`(96×96 12장), `fx_heal_fine_f01`(96×96 8장)은 구도 "마"에서 새 몸(`TallFoe`) 위에 도트 그대로 보이는 것이다(`src/fine.py`가 규칙으로 그린다, 생성 없음, `--copy`: 게임에도). 옛 것은 거기서 선이 4도트였고 얼굴을 가로질렀다. 방패는 깨지는 그림(`fable-skill-vfx`의 `shield_break_fine`)과 같은 반지름 40도트의 두 도트 고리이고 빛 둘이 돈다. 전부 스스로 빛난다.

## 4-2. 달아나는 자의 등짐 (2026-12-30, 생성 없음)

`heretic_load_f01`(16×14 두 칸: 등에서 본 것, 옆): 철광석이 담긴 바구니. `src/load.py`의 글자 격자로 찍었다. 광석은 떨어지는 철광석의 색(회색 돌과 녹)이고 가장 밝은 회색은 쓰지 않는다(촛불 곁에서 하얗게 떠 은으로 보였다). 바구니는 이단의 회색 옷에서 멀리서도 갈리게 밝은 버들색이다. 어느 이단에나 붙는다(자리는 `game/actors/heretic.gd`의 `LOAD_AT`).

## 5. 남은 흠

- firebomb은 불을 빼고도 22px(몸 16~18px, 요구 17~18px). 다시 뽑으면 약 24회(캐릭터 6 + 걷기 9 + hurt·death 6 + throw 3). knife·priest는 뾰족한 두건·관까지 20px
- knife hurt E·N에서 띠가 갈색으로 바뀜, knife hurt S는 머리 고정이 잘 안 맞음(어긋남 0.42~0.5)
- 템플릿 hurt / death는 색이 조금 바뀐다(priest S hurt·N death의 옷이 밝아짐, firebomb E death의 불이 분홍빛)
- flagellant charge에서 채찍이 장마다 나타났다 사라짐(E는 거의 없음). windup E도 채찍 없음
- firebomb throw N은 반대 손에 병을 계속 든다
- crossbow·firebomb은 어두워서 재 바닥에서 대비가 약하다. 1배에서 둘은 핏빛 복면 / 큰 머리와 불로 갈리지만, firebomb east는 병이 안 보여 어두운 덩어리에 주황 눈뿐
- (고침 2026-12-11) priest cast N 첫 장은 지팡이가 머리 뒤로 숨음
