# fable-structures — 새 화풍 제단·던전 입구·작물 (2-3, ● R70)

시작 마을 화면에 기존 화풍으로 남아 있던 셋을 새 화풍(fable-surface와 같은 북극성 팔레트)으로 다시 그렸다. `ArtStyle.fable`일 때만 쓰고, 기존 그림 세트는 바이트 그대로다.

- 도구: PixelLab MCP. 생성 3회 호출 = 30 generations (2026-12-09). 같은 시간 계정 잔액은 1183 → 1123(60)인데, 나머지 30은 다른 작업의 job 셋(66a5fa01·da4c5cdb·e8fc8954)이다. 다운로드 URL은 적지 않는다
- 원본(생성 결과 그대로)은 `src/altar_raw`, `src/entrance_raw`, `src/crops_raw`. 게임 파일은 `src/build.py`가 이 폴더에 만들고 `--copy`로 `game/art/fable/`에 바이트 복사한다(test_actors가 md5 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/04-env/fable-structures/src/build.py all --copy` → Godot `--import`
- 레퍼런스는 우리 그림만: 제단·입구는 `../start-village/props/well.png`, 작물은 `game/art/fable/item_wild_{healing,buff,poison}_f01.png`
- 비교: `compare_f01.png`(위 기존, 아래 새 화풍, 새 화풍 풀·흙 위, 3배). 게임 화면: `ingame_day_f01.png`(`--fable-art --time=day`, 작물 단계별), `ingame_tier1_f01.png`(`--test-altar-tier=1`)
- 단계 비교(R79): `tiers_f01.png`(새 화풍 풀 위, 줄마다 1배와 확대. 0·1·2단계, 2단계 끈 그림, 2단계 등잔 5개, 1·2단계 바로 뒤에 선 사람 다섯 자리, 섬광 10칸). 게임 화면 `ingame_tier2_f01.png`(낮)·`ingame_tier2_night_f01.png`(밤): 게임에 2단계가 아직 없어서 altar.gd의 1단계 줄을 잠깐 2단계 그림으로 바꿔 찍고 되돌렸다(바탕은 `--fable-art --test-altar-tier=1`)

## 1. 제단 (create_image_pro, 48x48, 후보 25장, 10 gen)

job `36c75284-68fb-4084-af2b-45a456d5a64e`, 스타일 이미지 well.png.
"A broad low square altar block of warm grey stone for a cozy medieval village pixel art game, seen straight from the front in a three-quarter top-down view: the flat square top face fills the upper two thirds of the block and the plain front face shows below it. Edges exactly horizontal and vertical, the block square-on to the viewer, not rotated, not isometric, symmetric. Worn gold-leaf trim along the top rim and along the base. Plain stone faces with no carvings, symbols or letters. The top face is completely empty and flat, made of a few large stone slabs. Thick soft dark-brown outline, chunky clustered shading, warm hue-shifted palette. Use the reference only for its palette, outline and shading; do not copy its shape."

후보 a0(34x36)만 쓴다. build.py가 고친 것:
- 기존 계약 그대로: 48x57 캔버스, 불투명 아래 줄 47, 등잔 9개의 불꽃 자리(Config.PRAYER_LAMP_FLAMES)와 상자(PRAYER_LAMP_BOX). 그래서 기도·빛·세션 표가 하나도 안 바뀐다
- a0의 열·행 구간을 되풀이해 넓히고 깊게 한 뒤 북극성 팔레트로 맞춘다. 분홍 픽셀은 금색으로(ALTAR_REMAP). 판석 이음매(어두운 줄)와 얼룩 10개는 스크립트
- 등잔(테라코타 잔·기름·심지), 불꽃 9픽셀은 손으로 찍는다(생성 아님). 등잔 둘레 빛은 밝기 148 미만이라 마스크에 안 들어간다. 검사: 불꽃 81픽셀, 모든 차이가 등잔 상자 안
- 1단계(● candA): 받침(돌, 금 띠), 위 모서리 금 촛대 4개(불꽃 4픽셀씩, 열 5-8 / 46-49), 앞면 상아 천(금 띠·술). 56x64, 몸은 (4,7). 불꽃 97픽셀. 끈 그림의 촛대 불꽃 자리는 어두운 심지로 채운다(게임 마스크는 두 그림 모두 불투명한 곳만 센다. 끈 그림은 등잔 상자 밖에서는 보이지 않는다)
- 2단계(R79, 생성 0회, 모두 build.py `altar_tier2()`): 56x87, 0단계 몸은 (4, 30). 캔버스는 1단계에서 위로만 23줄 늘었다(열과 아래 줄 같음). 밝은 돌 받침에 은 테두리·금 띠·금 모서리판, 넓은 상아 천에 이은 후광 무늬, 은 촛대에 긴 초 4개(불꽃 8픽셀씩, 열 5-7 / 47-49), 등잔 뒤에 성자의 후광: 보스와 성유물의 금 고리가 은 죔쇠 넷으로 이어져 아치로 선다(바깥 반지름 19, 안쪽은 비어 있음). 불꽃 113픽셀(등잔 81 + 초 32), 불꽃 말고는 밝기 214 이하. FABLE_TIER_ART에 넣을 값: 그림 (-4, -30), 등잔 (4, 30)

- 품질 점검 1211(그림 점검 7번, 생성 0회, 모두 build.py): 제단이 쟁반처럼 보였다(규칙적인 이음매, 똑같은 등잔 9개, UI 틀 같은 1px 밝은 금 테두리, 빛을 받으면 거의 흰 앞판).
  - 판석: 등잔 칸 3x3 대신 세 줄로 엇갈려 쌓고(`COURSES`, 줄마다 이음 자리가 다름) 판석마다 돌 셋 중 하나(`SLABS`, 밝기 133/141/151), 얼룩 14개
  - 테두리: a0의 금(#f6c567)을 황토로. 위·왼쪽과 앞면은 #c9932b, 오른쪽·아래는 #9c6a1f, 윗면 테두리의 약 1/7은 닳아 돌이 보인다. 1·2단계 받침 띠·천 띠·술·모서리판·천의 후광 무늬도 같은 황토 셋(`TRIM_*`). 은 테두리, 촛대, 성자의 고리는 그대로
  - 등잔: 흙 색 셋, 빛 받는 입술 쪽(양쪽·왼쪽·오른쪽·없음), 이 빠진 테 둘(`LAMP_LOOKS`). 모두 끈 그림에 있으니 불꽃 픽셀 81/97/113과 등잔 상자 계약은 그대로
  - 앞판(천): 상아 셋을 한 단계씩 어둡게(밝은 쪽 #dcccb0 → #c4af93, 밝기 178). 게임 화면(낮, 2단계)에서 #fff0cd(240) → #e7ceab(209)
  - 크기·기준점·불꽃 자리 그대로. 전후 화면(창, 3배): 저장소 밖 `quality2-1211/objects/altar_{t0_day,t1_day,t2_day,t2_night}_{before,after}.png`

- 다듬기 3(1211, 그림 점검 7번의 남은 것, 생성 0회, 모두 build.py):
  - 2단계 받침의 흰·은 1px 테(#d0d8da 위·왼쪽, #acb8c0 앞)가 UI 선택 틀처럼 읽혔다. 테를 북극성 값의 돌과 쇠로: 위·왼쪽 갓돌은 #c7a482 / #a08973을 번갈아(`LIP`, 9px마다 #827164 이음, `LIP_STONE`), 오른쪽은 그늘(`LIP_SHADE`), 앞 윗줄은 리벳 박힌 쇠 띠(`IRON`). 촛대·죔쇠·천의 후광 무늬의 은도 북극성의 슬레이트 쇠(#322f39 #414e5e #5d7b82 #7f969c, 가로등·지붕의 쇠)로. build.py가 #7f969c보다 밝은 푸른 픽셀이 없는지 본다
  - 고리 크기·자리는 그대로. 시작 마을에서 예배당 문을 가리던 것은 게임이 그린다: 받침 뒤 모서리 위의 줄(`HALO_ROWS`, 0~31)은 제단 뒤에 그려지는 마을 조각 위에서 반투명(`world/altar.gd` `HALO_OVER_ALPHA`, 뒤 촛대는 그대로). 빈 땅 위와 마을 밖에서는 온전하다
  - 전후 화면(창, 1배와 3배): 저장소 밖 `polish3-1211/art/altar_t2_{day,night}_{before,after}{,_x3}.png`, 확대 비교 `altar_t2_{day,night}_before_after.png`

### 제단을 올리는 섬광 `altar_raise_f01.png` (R79, vfx_workbench, 무료)

한 번 도는 띠 10칸, 칸 144x176, 12fps(0.83초). 칸 가운데 (72, 88) = 제단 발자국(3x3칸) 가운데, 2단계 그림의 왼쪽 위는 칸 안 (44, 34). 알파 0/255.
effect id `00e2ae87-4572-41ca-9393-482e9a599d74`, image id `a8a82471-5f2e-488c-b7fd-64be70a950e5`. 레퍼런스 그림은 넣지 않았다. 레시피 전체는 `src/raise_raw/recipe.json`
(다시 그리기: `start --fps 12` → `render {"recipe": ...}` → `export --name altar_raise --game-pack`), 원본은 `src/raise_raw/behind.png`·`front.png`·`manifest.json`.
- 첫 두 칸은 제단을 거의 다 덮는 금빛 번쩍임이라 그림이 1단계에서 2단계로 바뀌는 순간을 가린다. 그 뒤 빛기둥 다섯이 가늘어지고, 후광 아치가 빛나며 은 빛살 일곱이 퍼지고, 바닥 고리가 반지름 24→67(0.65 납작)로 나가고, 금·은 반짝이가 오른다
- 색: 금 #9c6a1f #c9932b #f4c95d #fbe179 #fff4d6 (#ffffff), 은 #505d7c #8792b4 #a7b6d1 #cddbea #ffffff
- build.py `raise_flare()`: 바닥 고리(behind)는 2단계 그림이 선 자리를 지워 제단 뒤·둘레로 지나가게 하고 front를 얹어 한 줄로 잇는다

## 2. 던전 입구 (create_image_pro, 48x48, 후보 25장, 10 gen)

job `5e3852b3-eb52-465a-abcc-3d7dc5457a77`, 스타일 이미지 well.png(outline·detail·shading), 팔레트 17색(북극성 어두운 쪽).
"A small dark stone archway entrance to an underground dungeon for a pixel art game, seen straight from the front in a three-quarter top-down view: a rounded arch of rough ash-grey stone blocks set into the ground, with worn stone steps going down into pitch darkness inside the arch. Cracked weathered stones, a few bones and a small skull at its base, dead grey dust around it. Symmetric, square-on to the viewer, not rotated, not isometric. Grim and menacing. Thick dark-brown outline, chunky clustered shading. Use the reference only for its outline and shading; do not copy its shape."

후보 e0을 쓴다. 계단이 그림에 들어 있어 계단 덧그림은 없다. 색을 재 5단(ASH, 회색·보라·뼈색)으로 옮긴다. 불투명 아래 줄 42라 기존 아치 자리(arch_origin)에 그대로 놓인다. 재 먼지 바닥 장식(96x40)은 스크립트로 그리고, 입구 그림의 왼쪽 위가 장식 안 (24, -12)에 온다(FixtureView.FABLE_DEBRIS_AT). 던전 안의 출구 아치는 기존 그림 그대로다.

## 3. 작물 (create_1_direction_object, 16px, 한 묶음 64칸, 10 gen)

review object `6b8caa21-60b9-4611-a603-ef3298181718`(쓴 18칸을 고르고 나머지는 지웠다. 고른 칸은 태그 `fable-structures`인 새 오브젝트 18개, 원본 64칸은 `src/crops_raw`), 스타일 이미지 item_wild 셋.
공통: "tiny crop plant for a cozy medieval farming game, front three-quarter top-down view, pixel art, 1px dark brown outline, chunky clustered shading, warm hue-shifted palette, the plant alone on a transparent background, no soil, no pot, no ground". 칸마다 종류(회복: 둥근 잎·빨간 열매 / 버프: 뾰족 잎·주황 꽃 / 독초: 톱니 겨자색 잎·녹슨 꼬투리)와 단계(새싹, 어린, 반쯤, 다 자람, 시듦, 수확 다발)를 적었다.

crops_v03과 같은 112x48(줄 회복·버프·독초, 열 씨앗·성장 1~4·수확·시듦). 쓴 칸(CROP_CELLS): 회복 0,2,6,10,14,12 / 버프 16,18,22,25,29,27 / 독초 30,33,36,40,44,42. 고친 것: 밝기 215 넘는 픽셀은 215로 낮춘다(생명 쪽 상한, 제단 불꽃이 가장 밝게). 씨앗 둔덕(0열)은 새 화풍 흙 색으로 스크립트가 그리고, 물 준 시트는 둔덕만 물 준 흙 색이다.

## 남은 흠

- (품질 점검 1211에서 고침) 판석 이음매가 규칙적이고 등잔 9개가 똑같았다
- 1단계 촛대는 4픽셀 폭이라 작다. 받침 앞면은 단순한 줄눈이다
- 2단계 후광은 제단 북쪽에 바로 붙어 선 사람을 가운데(±8픽셀)에서는 거의 안 가리지만(0~4%), 옆(±16픽셀)에서는 고리와 초가 몸의 45~48%를 가린다(1단계는 0~1%). 몸의 나머지는 고리 안팎으로 보인다
- 2단계의 초와 등잔 불꽃은 1단계처럼 멈춘 그림이다
- 섬광의 바닥 고리는 2단계 그림 모양으로 잘려 있어 0·1단계 제단 위에 쓰면 후광 자리에 고리가 끊겨 보인다. 게임 안에서 움직이는 모습과 저녁 빛에서는 보지 못했다(풀 위에 겹친 정지 칸만 봤다)
- 입구의 해골·뼈는 생성 그대로라 작게 뭉개진다. 재 먼지 장식은 점묘라 풀 위에서 거칠다
- 작물 칸은 생성 그대로라 칸마다 크기·위치가 조금씩 다르고, 시듦 열은 셋이 비슷하다
- 세션 호스트의 altar_picture(보스 결과 보고의 그림 이름)는 새 화풍 제단을 "other"로 적는다. 규칙에는 안 쓰이고 세션 테스트는 기존 그림이라 고치지 않았다(다른 작업과 겹치지 않게 net 코드는 건드리지 않음)
