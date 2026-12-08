# fable-structures — 새 화풍 제단·던전 입구·작물 (2-3, ● R70)

시작 마을 화면에 기존 화풍으로 남아 있던 셋을 새 화풍(fable-surface와 같은 북극성 팔레트)으로 다시 그렸다. `ArtStyle.fable`일 때만 쓰고, 기존 그림 세트는 바이트 그대로다.

- 도구: PixelLab MCP. 생성 3회 호출 = 30 generations (2026-12-09). 같은 시간 계정 잔액은 1183 → 1123(60)인데, 나머지 30은 다른 작업의 job 셋(66a5fa01·da4c5cdb·e8fc8954)이다. 다운로드 URL은 적지 않는다
- 원본(생성 결과 그대로)은 `src/altar_raw`, `src/entrance_raw`, `src/crops_raw`. 게임 파일은 `src/build.py`가 이 폴더에 만들고 `--copy`로 `game/art/fable/`에 바이트 복사한다(test_actors가 md5 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/04-env/fable-structures/src/build.py all --copy` → Godot `--import`
- 레퍼런스는 우리 그림만: 제단·입구는 `../start-village/props/well.png`, 작물은 `game/art/fable/item_wild_{healing,buff,poison}_f01.png`
- 비교: `compare_f01.png`(위 기존, 아래 새 화풍, 새 화풍 풀·흙 위, 3배). 게임 화면: `ingame_day_f01.png`(`--fable-art --time=day`, 작물 단계별), `ingame_tier1_f01.png`(`--test-altar-tier=1`)

## 1. 제단 (create_image_pro, 48x48, 후보 25장, 10 gen)

job `36c75284-68fb-4084-af2b-45a456d5a64e`, 스타일 이미지 well.png.
"A broad low square altar block of warm grey stone for a cozy medieval village pixel art game, seen straight from the front in a three-quarter top-down view: the flat square top face fills the upper two thirds of the block and the plain front face shows below it. Edges exactly horizontal and vertical, the block square-on to the viewer, not rotated, not isometric, symmetric. Worn gold-leaf trim along the top rim and along the base. Plain stone faces with no carvings, symbols or letters. The top face is completely empty and flat, made of a few large stone slabs. Thick soft dark-brown outline, chunky clustered shading, warm hue-shifted palette. Use the reference only for its palette, outline and shading; do not copy its shape."

후보 a0(34x36)만 쓴다. build.py가 고친 것:
- 기존 계약 그대로: 48x57 캔버스, 불투명 아래 줄 47, 등잔 9개의 불꽃 자리(Config.PRAYER_LAMP_FLAMES)와 상자(PRAYER_LAMP_BOX). 그래서 기도·빛·세션 표가 하나도 안 바뀐다
- a0의 열·행 구간을 되풀이해 넓히고 깊게 한 뒤 북극성 팔레트로 맞춘다. 분홍 픽셀은 금색으로(ALTAR_REMAP). 판석 이음매(어두운 줄)와 얼룩 10개는 스크립트
- 등잔(테라코타 잔·기름·심지), 불꽃 9픽셀은 손으로 찍는다(생성 아님). 등잔 둘레 빛은 밝기 148 미만이라 마스크에 안 들어간다. 검사: 불꽃 81픽셀, 모든 차이가 등잔 상자 안
- 1단계(● candA): 받침(돌, 금 띠), 위 모서리 금 촛대 4개(불꽃 4픽셀씩, 열 5-8 / 46-49), 앞면 상아 천(금 띠·술). 56x64, 몸은 (4,7). 불꽃 97픽셀. 끈 그림의 촛대 불꽃 자리는 어두운 심지로 채운다(게임 마스크는 두 그림 모두 불투명한 곳만 센다. 끈 그림은 등잔 상자 밖에서는 보이지 않는다)

## 2. 던전 입구 (create_image_pro, 48x48, 후보 25장, 10 gen)

job `5e3852b3-eb52-465a-abcc-3d7dc5457a77`, 스타일 이미지 well.png(outline·detail·shading), 팔레트 17색(북극성 어두운 쪽).
"A small dark stone archway entrance to an underground dungeon for a pixel art game, seen straight from the front in a three-quarter top-down view: a rounded arch of rough ash-grey stone blocks set into the ground, with worn stone steps going down into pitch darkness inside the arch. Cracked weathered stones, a few bones and a small skull at its base, dead grey dust around it. Symmetric, square-on to the viewer, not rotated, not isometric. Grim and menacing. Thick dark-brown outline, chunky clustered shading. Use the reference only for its outline and shading; do not copy its shape."

후보 e0을 쓴다. 계단이 그림에 들어 있어 계단 덧그림은 없다. 색을 재 5단(ASH, 회색·보라·뼈색)으로 옮긴다. 불투명 아래 줄 42라 기존 아치 자리(arch_origin)에 그대로 놓인다. 재 먼지 바닥 장식(96x40)은 스크립트로 그리고, 입구 그림의 왼쪽 위가 장식 안 (24, -12)에 온다(FixtureView.FABLE_DEBRIS_AT). 던전 안의 출구 아치는 기존 그림 그대로다.

## 3. 작물 (create_1_direction_object, 16px, 한 묶음 64칸, 10 gen)

review object `6b8caa21-60b9-4611-a603-ef3298181718`(쓴 18칸을 고르고 나머지는 지웠다. 고른 칸은 태그 `fable-structures`인 새 오브젝트 18개, 원본 64칸은 `src/crops_raw`), 스타일 이미지 item_wild 셋.
공통: "tiny crop plant for a cozy medieval farming game, front three-quarter top-down view, pixel art, 1px dark brown outline, chunky clustered shading, warm hue-shifted palette, the plant alone on a transparent background, no soil, no pot, no ground". 칸마다 종류(회복: 둥근 잎·빨간 열매 / 버프: 뾰족 잎·주황 꽃 / 독초: 톱니 겨자색 잎·녹슨 꼬투리)와 단계(새싹, 어린, 반쯤, 다 자람, 시듦, 수확 다발)를 적었다.

crops_v03과 같은 112x48(줄 회복·버프·독초, 열 씨앗·성장 1~4·수확·시듦). 쓴 칸(CROP_CELLS): 회복 0,2,6,10,14,12 / 버프 16,18,22,25,29,27 / 독초 30,33,36,40,44,42. 고친 것: 밝기 215 넘는 픽셀은 215로 낮춘다(생명 쪽 상한, 제단 불꽃이 가장 밝게). 씨앗 둔덕(0열)은 새 화풍 흙 색으로 스크립트가 그리고, 물 준 시트는 둔덕만 물 준 흙 색이다.

## 남은 흠

- 제단 윗면 판석은 a0을 늘린 것이라 이음매가 규칙적이다. 등잔은 9개가 똑같다
- 1단계 촛대는 4픽셀 폭이라 작다. 받침 앞면은 단순한 줄눈이다
- 입구의 해골·뼈는 생성 그대로라 작게 뭉개진다. 재 먼지 장식은 점묘라 풀 위에서 거칠다
- 작물 칸은 생성 그대로라 칸마다 크기·위치가 조금씩 다르고, 시듦 열은 셋이 비슷하다
- 세션 호스트의 altar_picture(보스 결과 보고의 그림 이름)는 새 화풍 제단을 "other"로 적는다. 규칙에는 안 쓰이고 세션 테스트는 기존 그림이라 고치지 않았다(다른 작업과 겹치지 않게 net 코드는 건드리지 않음)
