# fable-dungeon1 — 던전 1(이단의 마른 무덤 굴) 타일, 광맥, 제단, 불꽃, 장식, 새 화풍

- 도구: PixelLab MCP, 생성 45회(제단 10, 부서진 제단 5, 16px 장식 10, 32px 소품 10, 바닥 횃불 10). 나머지는 `src/`의 스크립트가 그린다. 다운로드 URL은 적지 않는다(id로 다시 받는다)
- 다시 만들기: `uv run -q --python 3.13 assets/concept/04-env/fable-dungeon1/src/build.py --copy` → Godot `--import` → `--script res://tools/build_tileset.gd`
- 대조: `contact_f01.png`(3배), 게임 화면 `stage_f01_1x.png`(1배: 등불 하나 사이의 구리와 철, 금과 판 굴, 부서진 제단, 빛 없이 본 같은 방). 잰 값은 `measure_f01.txt`
- 화면 찍기(창 필요): `"$GODOT" --path game --script <src/stage.gd 절대 경로> -- --out=<폴더> [--old]`, 재기: `src/measure.py <새 폴더> <옛 폴더>`
- 색: 따뜻한 갈색 돌과 흙, 재, 뼈, 이단 쪽은 핏빛 천과 악마 주황 불. 던전 2(보라와 풀색)와 한눈에 다르다

## 1. 벽과 바닥 (생성 0회, `src/cliff.py`)

던전 2에서는 벽 윗면의 바위 무늬만 가져왔다(`src/top2_raw.png`, 보라 뿌리를 빼고 어두운 갈색으로). 25칸을 통째로 다시 칠하는 방법은 쓰지 않았다(시험해 보지도 않았다): 던전 1은 다른 곳으로
보여야 하고, 두 묶음 모두 모서리 짝 15개(판 굴에서 나온다)가 없다. 그래서 자리와 치수만 그대로 두고 칸을 스크립트로 그렸다: 앞면은 크기가 다른 다듬은 돌, 바닥은 반 단계 얼룩만 있는 다진 흙이다(돌은 변형 셋에만).

- 옛 25칸 + 변형 5칸은 같은 자리라 두 그림 묶음이 같은 칸을 고른다. 아래 줄에 나머지 짝 15칸이 있어 36짝을 모두 그린다(대체 칸 0)
- 바닥이 격자로 보이는 정도(16px 옆 / 아래의 자기 자신과의 상관, 1 = 완전한 격자): 옛 0.95 / 0.96 → 0.38 / 0.34

## 2. 광맥과 금 (생성 0회, `build.py`)

등불 아래에서는 모든 색이 주황으로 몰린다. 그래서 색상이 아니라 모양과 채도로 갈린다: 구리는 둥근 진한 주황 덩이, 철은 비스듬한 회색 판. 등불 하나 아래에서 구리와 철의 채도는 0.84 / 0.40(옛 0.69 / 0.49), 색상은 23 / 33도(옛 27 / 32도)이고, 둘의 밝기는 전처럼 비슷하다(86 / 78, 옛 63 / 56). 돌(28, 옛 48)에서는 둘 다 훨씬 떠 보인다. 앞면이 있는 벽은 위 11줄만 보이므로 큰 덩이를 4~10줄에 둔다(아니면 11줄부터 통째로).
- 품질 점검 1211(그림 점검 11번, 생성 0회): 변형 둘이 모두 타일 가운데 덩이 넷이라 광맥 줄이 같은 도장을 찍은 격자로 보였다. 구리·철 변형을 a~d 넷으로(덩이 1~4개, 대부분 가운데를 비킨 자리, 보이는 덩이는 4~10줄), 게임은 타일 해시로 넷 중 하나를 고르고 타일마다 좌우를 뒤집는다(`CaveView.ore_flipped`, 보이는 것만. 캐기 규칙·금 자리 그대로). 전후 화면(창, 3배): 저장소 밖 `quality2-1211/objects/ore_dungeon1{,_b}_{before,after}.png`

금은 옛 그림의 모양 그대로다. 어두운 돌에서 보이도록 깨진 모서리에 밝은 선을 붙였다. 던전 2는 같은 모양에 모서리만 어두운 회갈색이다(`wall_crack_top2`, `wall_crack_face2`): 밝은 선이 던전 2의 횃불 곁에서 노란 점선과 주황 잔가지로 보였다.

## 3. 이단 제단 (48x48, seed 1)

- 선 것: create_image_pro 10회, job 71de9c6c-8636-4578-a3dc-b272b9ff531f, 후보 25장 중 f12. 레퍼런스는 우리 그림 둘: heretic_shrine_v02("only the composition and size: a wide slab with a pile of skulls on it, filling the canvas"), ash_shrine_f01("the art style to match: outline, stone shading, bone and blood red cloth colours")
- 부서진 것: edit_image_pro_flash 5회, job 71783c0c-1401-4b02-9d00-687c23e23750(f12에서). 같은 제단이 무너진 모습이다
- 손질: 아래로 5px / 3px 옮겨 바닥 줄(47)을 옛 그림과 맞추고 알파를 0과 255로
- 선 것 프롬프트: "A large heretic burial altar for a grim religious fantasy pixel art game, seen straight from the front in a three-quarter top-down view, square-on, not rotated, not isometric, symmetric. A wide low altar table of cracked ash-grey and warm brown stone blocks fills the whole width of the canvas and stands flat on the ground. On the table a pyramid of bleached bone-white skulls and long bones is stacked. A torn blood-red cloth hangs down over the middle of its front. On the left end and on the right end of the table stands one round stone fire bowl, empty, with only dark ash inside, no fire. One big horned skull sits on the very top of the pile. No flames, no glow, no letters, no crosses, no symbols. Thick 1px dark brown outline, chunky clustered shading, few colours, warm hue-shifted palette of ash, bone and blood red."
- 부서진 것 프롬프트: "The same altar smashed and broken by blows: the stone table top is split in the middle and has fallen in, its left half tilted down to the ground, the right leg still standing but cracked, broken stone blocks and rubble on the ground where the table was. The pile of skulls has tumbled down into the gap and over the rubble, the horned skull lies cracked on the ground with one horn broken off. The blood-red cloth is torn and lies crumpled flat over the rubble. No fire, only grey ash. Much lower than before, about half the height, same width, standing on the same ground line, same view from the front, same outline, same stone and bone colours."

## 4. 불꽃, 벽 횃불, 출구 (생성 0회, `build.py`)

- 불꽃은 글자 격자로 그린 5칸 띠(4칸이 돌고 다섯째는 불씨). 도는 네 칸의 아랫부분이 픽셀까지 같다(큰 것 5/13줄, 작은 것 4/8줄, 횃불 6/12줄): 불이 그릇 위에 서 있고 혀만 움직인다
- 이단의 불은 색상 0~30도, 신앙의 횃불은 30~60도(테스트가 지킨다). 횃불 불꽃만 칸이 8x12로 커졌다(옛 6x10)
- 벽 횃불: 생성한 것은 31줄이라 24줄 벽 앞면에 안 맞고 1배에서 작은 사람처럼 보여서, 쇠고리에 꽂은 횃불을 직접 그렸다
- 출구: 우리 지상 입구 둘의 아치(`src/arch1_raw.png` = entrance_f01, `src/arch2_raw.png` = #152가 사슬 꺾쇠를 고치기 전의 entrance2_open_f01. 출구에는 꺾쇠가 없어 지운다)에 올라가는 계단을 그렸다. 던전 1의 아치는 따뜻한 돌색으로 옮겼다

## 5. 장식

- 바닥 12종: create_1_direction_object 16px 10회, object b103667f-2daf-449b-a607-4282a79b2a85(64장, 고르지 않은 것은 PixelLab에 남아 있다). 쓴 것은 `src/decor_raw/`의 f03 f05 f06 f07 f09 f10 f11 f14 f20 f24 f25 f49. 떨어진 물건으로 보이지 않게 바닥색 쪽으로 24% 눌렀다
- 32px 소품: create_1_direction_object 10회, object 08f9a216-9643-4421-ab0a-710dd4a348a5(64장). 픽셀은 쓰지 않았다. 벽감이 30px라 24줄 앞면에 안 들어가서 모양만 보고 다시 그렸다
- 벽 앞면 5종(16x24): 해골 벽감, 뼈를 쌓은 벽감, 무너진 벽감, 두 단 무덤 선반, 찢어진 붉은 천. 아래 줄 다섯은 그 벽에 금이 간 뒤의 모습이다: 벽감과 선반은 무너져 돌로 메워지고 천은 찢겨 나간다(금의 검은 선이 벽감의 검은 구멍에 묻혀서 읽히지 않았다). 벽 끝 칸에도 들어가므로 옆 벽을 캐도 그대로 남는다. 바닥 무덤 판석 2종(16x32). 글자와 상징은 없다
- 바닥 조각은 같은 종류에서 가장 가까운 같은 그림이 가장 먼 것을 고르고 그것과 좌우를 뒤집는다(`DecorView.cave_looks`, 타일만 보므로 어디서나 같다). 4칸 안의 두 조각이 똑같이 보이는 비율은 던전 40개에서 13.6% → 0.6%, 2칸 안은 152쌍 → 0쌍
- 공통 프롬프트(16px): "tiny flat ground debris for a grim heretic burial cave in a medieval fantasy pixel art game, seen from a front three-quarter top-down view, pixel art, 1px dark brown outline, chunky clustered shading, warm hue-shifted palette of dry brown earth, warm grey ash and bleached bone, lying flat on the ground, no shadow, transparent background"
- 쓴 항목: "one long thigh bone lying flat", "a few scattered small finger bones", "a small pile of bones with one skull", "a low heap of grey ash with a few bone splinters", "three small brown pebbles", "a cluster of small flat brown stones", "two larger broken grey-brown rocks", "three shards of a broken clay burial urn", "a small animal skull with two horns lying flat", "a lower jaw bone with teeth", "a spine of small bones lying flat"
- 공통 프롬프트(32px): "single game prop for a grim underground burial cave in a medieval fantasy pixel art game, seen straight from the front in a three-quarter top-down view, pixel art, 1px dark brown outline, chunky clustered shading, warm hue-shifted palette of dark wood, iron, warm stone and bone, transparent background"

## 6. 남은 흠

- 바닥 변형 자리가 셋뿐이라 같은 납작돌이 가까이 놓이는 곳이 있다(자리를 늘리려면 `DUNGEON_VARIANT_CORNERS`)
- 던전 1의 벽 윗면 금은 어두운 곳에서 잔가지처럼 보인다
- 새로 판 칸에도 장식이 생긴다(타일 해시만 보므로). 판 자리에서 뼈가 나오는 것으로 읽힌다
- 바닥에 놓는 횃불은 R83부터 여기서 그린다(아래 7). 등불 기둥과 옛 손등불 그림은 fable-stations

## 7. 바닥 횃불 (R83 dungeon1-11, 2026-12-15, 생성 10회)

놓는 '횃불' 아이템이 손등불 그림이라 벽 횃불과 맞는 바닥 횃불을 새로 했다. `create_1_direction_object` 24px 64장 10회, object `eaffce8d-57cd-44d0-910f-7e2827a3ef03`(고르지 않은 것은 PixelLab에 남아 있다). 스타일 이미지는 우리 것만: fable-stations `src/style/lantern_24`·`wood_24`와 `wall_torch_f01`의 가운데 24x24.
- 프롬프트: "a standing floor torch of a cozy medieval village for a top-down pixel art game, seen straight from the front in a three-quarter top-down view, square-on, not rotated: a straight wooden torch pole stuck upright into a small round grey stone base, a dark iron collar near the top, and a charred tan cloth-wrapped tip at the very top, unlit, no flame, no fire, about 18 pixels tall and 6 pixels wide; 1px near-black brown outline, chunky clustered shading, warm orange-brown wood and warm grey iron as in the reference; a single object on a transparent background, no ground, no shadow"
- 칸 설명 넷(나머지 60장은 위 프롬프트): 둥근 돌 받침 / 세 발 쇠 받침 / 돌무더기 / 네모 나무 발. 쓴 것은 0번(둥근 돌 받침, `src/floor_torch_raw.png`). 돌무더기(2, 40)는 후보로 남김
- 손질(`build.py` `floor_torch`): 23줄이라 불꽃까지 33px(캐릭터 18px의 두 배)였다. 줄이기 대신 머리 1줄과 장대 5줄을 빼서 17줄, 남은 픽셀은 그대로. 손등불과 같은 24x24 캔버스의 21줄에 선다. 불꽃은 게임이 벽 횃불의 `flame_torch`를 머리 위 3줄에 겹쳐 그린다(`FixtureView.FABLE_FLOOR_FLAME_AT`), 불꽃까지 약 25px
- 아이콘: `fable-stations/src/icons.py`의 `torch`를 이 횃불(불 붙은 모양)로 다시 그렸다
