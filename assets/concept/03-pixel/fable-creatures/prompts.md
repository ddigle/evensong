# fable-creatures — 새 화풍 지상 생물 다섯·순례 상인 (2-3, ● R70)

16차(생물)와 15차(상인)를 새 화풍으로, 새 몸(약 17 px)에 맞는 크기로 다시 그렸다. `ArtStyle.fable`일 때만 쓰고 기존 세트는 바이트 그대로다. 맞는 상자·고리·올가미(규칙, `Config.CREATURES`)는 그대로다.

- 도구: PixelLab MCP(`create_character_pro_flash`, `animate_character`). 이 작업은 59 generations(2026-12-09, 아래 표의 합). 같은 시간 계정 잔액은 1123 → 1034(89)이고, 나머지 30은 함께 돌던 다른 작업(아이템 아이콘)의 것으로 본다(확인은 안 함). 다운로드 URL은 적지 않는다
- 원본: `src/<종류>/`(`src/fetch.py`가 받은 캐릭터 ZIP 그대로, `metadata.json`에 프롬프트와 id가 있다). 게임 파일은 `src/build.py`가 이 폴더에 만들고 `--copy`로 `game/art/fable/`에 바이트 복사한다(test_actors가 md5 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/build.py all --copy` → Godot `--import`. 칸 크기(CELLS 출력)가 바뀌면 `CreatureView.FABLE_CELLS`와 test_creatures의 `FABLE_SHEET_CELLS`도 바꾼다
- 레퍼런스는 우리 그림만: style_image는 새 몸(`game/art/fable/body_f01_idle.png` 남쪽 첫 칸, PixelLab 캐릭터 `fe8931d5-72c3-4e57-b018-056e8cc1c8b9`)을 24·20·16 캔버스로 자른 것. 팔레트는 북극성 `04-env/fable-draft/village_front_v01.png`의 색 + 마을에 없는 야생 색(build.py `WILD`)
- 비교: `creatures_f01_compare.png`(줄 1 옛 그림, 줄 2 새 그림, 줄 3 새 그림 + 규칙의 맞는 상자 점선. 새 화풍 풀 위, 새 몸 옆, 동쪽 서기, HP 막대·고리 포함, 3배. `_1x`는 1배), `creatures_f01_preview.gif`(걷기 남·동·서·북 + 상인 숨쉬기, 2배). 게임 화면: `game/shots/fable_merchant_day.png`(`--fable-art --time=day`)

**지금 게임이 쓰는 생물은 f02다(아래 "f02", 2026-12-11). 1~3과 "남은 흠"은 f01의 기록이고, 상인은 f01 그대로다.**

## f02: 조각으로 움직이는 생물과 희귀 생물의 빛 (2026-12-11)

f01의 흠: 걷기가 장마다 다른 몸(수사슴이 가장 심함), 저녁에 토끼와 여우가 닮음, 여우 꼬리 등불이 안 보임. 보스 2와 같은 방법으로 다시 만들었다: 방향마다 서 있는 그림 하나를 조각(몸·머리·뿔·꼬리·등불)으로 나눠 정수 px로만 옮기고, 다리(올빼미는 날개·발)만 장마다 그린다.

- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/build_f02.py --copy` → Godot `--import`. 조각과 색은 `src/parts_f02.py`(글자 격자). 대조·미리보기·크기는 `src/preview_f02.py`, 걷기 수치는 `src/measure.py f01|f02`
- 게임 화면: `game/shots/fable_creatures_day.png`, `game/shots/fable_creatures_dusk.png`(`--fable-art --time=day`·`dusk`), 대조 `creatures_f02_compare.png`(줄 1 f01, 2 f02, 3 맞는 상자, 4·5 밤), 움직임 `creatures_f02_preview.gif`
- 시트: `_rotations`(네 칸), `_walk`·`_run`(달아날 때)·`_idle`(서서 하는 짓)은 세 줄 6장. 희귀 셋은 시트마다 `_glow`(빛나는 픽셀 + 옅은 둘레 빛)가 있고 뷰가 몸 위에 unshaded로 그린다(광원이 아니다)
- 칸이 커졌다(등불 꼬리, 달리기, 펼친 날개): 토끼 16x16 → 24x16, 사슴 24x24 → 32x28, 여우 32x20 → 40x24, 수사슴 24x32 → 32x36, 올빼미 12x16 → 24x20. 기준점(칸 맨 아랫줄 가운데가 발)과 규칙의 맞는 상자·고리는 그대로다. 여우는 몸이 칸 가운데고 꼬리와 등불이 옆으로 나간다
- 본: PixelLab `create_character_pro_flash` 다섯(각 6, 합 30 generations), `seed: 3`, `view: low top-down`, `palette` 고정. 사슴·수사슴·여우의 style_image는 우리 새 몸(`body_f01_idle.png` 남쪽 첫 칸을 24x24로 자른 것), 토끼·올빼미는 없음. 받은 그림을 그대로 쓰지 않고 손으로 옮겨 그린 본이다(원본과 전체 프롬프트는 `src/f02/<종류>/`)

| 것 | character id | 요청한 크기(받은 캔버스는 모두 32x32), 템플릿 |
|---|---|---|
| 은빛 수사슴 | `9925a1d9-9307-4715-b967-6328875690f8` | 32, horse |
| 사슴 | `b495b16d-14e0-40b0-a886-376de29e591a` | 24, horse |
| 등불 여우 | `cf0cec90-bf12-4ab0-b01c-6d01da5af0c1` | 24, dog |
| 토끼 | `7a01f2d1-f928-4c6e-bcca-7f0cc16c1193` | 16, cat |
| 재 올빼미 | `3e6ff849-3364-4114-92a7-55270986099d` | 20, custom |

걷기 여섯 장이 서 있는 그림과 같은 몸 픽셀(다리 빼고, 가장 잘 맞는 정수 px 이동에서)의 가장 나쁜 장 / 평균, %(`measure_f01.txt`, `measure_f02.txt`):

| | f01 남 | f01 동 | f01 북 | f02 남 | f02 동 | f02 북 |
|---|---|---|---|---|---|---|
| 토끼 | 19/26 | 58/61 | 22/29 | 87/96 | 73/88 | 83/92 |
| 사슴 | 35/73 | 43/77 | 39/75 | 69/80 | 80/93 | 68/80 |
| 여우 | 47/49 | 43/49 | 65/74 | 87/93 | 74/91 | 97/99 |
| 수사슴 | 26/64 | 40/61 | 36/49 | 83/89 | 79/93 | 81/87 |
| 올빼미 | 62/88 | 67/89 | 71/90 | 85/95 | 75/92 | 85/95 |

f02에 남은 차이는 머리가 몸 위에서 1 px 끄덕이거나, 앞뒤로 걸을 때 몸통이 머리 밑에서 딛는 발 쪽으로 1 px 실리거나, 꼬리·날개가 몸을 가리는 것이다(조각 자체는 같은 픽셀. 머리만 재면 남·북 걷기는 다섯 모두 100%).

이 비율은 다리가 안 움직여도 높다. 첫 f02의 수사슴과 사슴은 앞뒤로 걸을 때 발이 1 px만 떠서 미끄러져 보였다(검토). `measure_f02.txt` 끝의 걸음 표로 같이 본다: 앞뒤 걷기에서 발이 뜨는 높이는 수사슴·사슴 모두 3 px(가까운 발굽 자체는 수사슴 4, 사슴 3 px 뜨고, 그 밑에 먼 다리의 발굽이 조금 보인다), 달리기는 4 px. 아래 6줄에서 한 장에 달라지는 픽셀은 수사슴 11 → 남 23·북 21, 사슴 15 → 남 20·북 17.

밤의 몸 밝기(0~255, 풀 29): 토끼 33 → 42, 여우 27 → 30(등불 포함), 빛은 여우 등불 26 px·수사슴 뿔 44 px가 약 212, 올빼미 눈 4 px가 183. 그림 크기와 맞는 상자의 비율은 `measure_f02_size.txt`.

f02에 남은 흠:
- 사슴·수사슴·올빼미의 달리기는 HP 막대 높이를 재는 걷기보다 최대 2 px 높아, 뛰어오른 장에서 막대에 닿는다(겹치지는 않는다)
- 규칙의 맞는 상자는 옛 그림 크기라 그림보다 크다(사슴 34 대 23, 수사슴 42 대 31 px 높이). 여우는 반대로 꼬리 등불이 상자 밖으로 나간다(동 27 대 20 px 폭)
- 여우는 다리가 3 px라 앞뒤로 걸을 때 발이 1~2 px만 뜬다
- 빛이 없는 사슴은 밤에 풀과 밝기가 비슷해 가장 안 보인다(몸 33, 풀 29). 낮과 저녁에는 읽힌다

f02에서 검토 뒤 고친 것(생성 없음, 손그림 조각과 스크립트만): 여우의 몸을 남·동·북 모두 칸 가운데로(전에는 남 -4, 동 +2, 북 +3 px라 돌아설 때 7 px 튀었다), 사슴·수사슴·여우의 앞뒤 걷기와 달리기(`WALK_F`·`RUN_F`), 북쪽 사슴은 풀을 뜯는 대신 귀를 털고 고개를 돌려 둘러본다(머리가 사라지지 않게), 앞을 보고 풀 뜯는 사슴의 등과 머리, 올빼미 등의 불씨는 얼굴로 읽히지 않게 한 줄로, 시체는 남쪽 그림을 뒤집어 돌려 여우 꼬리가 몸 뒤에 눕고 빛나던 곳은 꺼진 색(뷰의 `corpse_image`).

애니메이션 손질(2026-12-11, 생성 없음): 사슴·수사슴·여우의 남쪽 달리기 마지막 장이 앞에서 보면 첫 장과 같은 그림이라(다른 것은 몸 뒤에 가린 먼 다리뿐) 고리에서 두 장 멈춰 보였다. 마지막 장을 반쯤 내려앉고 앞다리를 모은 자세로(`RUN_F` south 6장째). 리뷰(#181) 뒤: 북쪽도 같은 멈춤(고리에서 12~17 px만 바뀜)이라 사슴·수사슴 북쪽 마지막 장도 반쯤 내려앉게. 몸 높이에 사이 px가 없는 곳(여우의 남·동·북, 사슴·수사슴의 동)은 첫 장에서 머리를 1px 더 숙인다. 여우 남쪽 첫 장을 2px 웅크리던 것은 되돌림(가슴이 칸 맨 아랫줄에 외곽선 없이 닿았다). 고리에서 바뀌는 px: 모든 방향 47 이상(전에는 북 4~17, 동 6~31)

## f02: 새끼 사슴 (2026-12-30, 생성 없음)

사슴 떼에서 뒤처진 새끼. 다른 다섯과 같은 방법(글자 격자 조각을 정수 px로 옮기기)이고 모두 손으로 찍었다. `fawn_f02_rotations`·`_walk`·`_run`·`_idle`, 칸(32x28)·줄·색은 사슴 그대로(`parts_f02.COAT`).

- 키 14 px(사슴 23의 61%), 뿔 없음. 새끼로 읽히게 하는 것: 몸만 한 머리, 두 px 높이의 눈, 짧은 주둥이, 등의 흰 점 두 줄, 흰 꼬리
- `_idle`의 순서는 사슴의 것(`CreatureView.IDLE_PLAY`)을 그대로 쓴다: 0 서기, 1 숨, 2·5 고개를 반쯤, 3·4 풀 뜯기(뒤에서는 둘러보기)
- 처음 보는 평가자(AI) 다섯. 옆은 처음부터 새끼 사슴(확신 96), 뒤도 새끼 사슴(72, 70). 앞은 두 번 고쳐 사슴 80과 80, 새끼인지는 60과 75(어미의 앞모습이 사슴 82). 앞에서 배운 것: 눈은 얼굴 양옆에 벌리고 주둥이로 갈수록 좁힌다. 눈이 가운데로 모이고 주둥이가 희면 곰 인형, 귀 끝의 외곽선이 두껍고 네모나면 뿔(송아지)로 읽힌다. 앞에서 풀 뜯는 장은 등이 버섯 갓처럼 보인다는 말이 남아 있다(75)
- `CreatureView`의 표에는 아직 없다: 종류를 `Config.CREATURES`에 더하는 쪽이 함께 넣는다(`test_creatures`가 둘의 순서를 견준다)

## 1. 생성 (f01)

공통 꼬리: "thick warm dark brown outline, chunky flat shading, few colours". `view: low top-down`, `seed: 1`(크기를 준 것만).

| 것 | character id (group) | 방법 | gen |
|---|---|---|---|
| 토끼 | `503962f4-53ae-404d-ab6e-329018e3ed27` (`9d452a93`) | first_frame `src/hare_first16.png` + template cat, 회전 1 + walk-6-frames 3 | 4 |
| 사슴 | `bed715ab-8481-46fb-99ec-e8a50c3c849f` (`585d99bb`) | 24 px, horse, 6 + walk-6-frames 3 | 9 |
| 은빛 수사슴 | `20a444fe-9fb5-4926-9b63-080dc36d5873` (`223fb3a2`) | 32 px, horse, 6 + walk-6-frames 3 | 9 |
| 등불 여우 | `d7d3a45e-5e08-46e4-ad10-3afbfc8b4f0c` (`0ce1c3b6`) | 20 px, dog, 6 + walk 템플릿 3(안 씀) + walk_sk skeleton-v3 9 | 18 |
| 재 올빼미 | `545591c2-4caf-4f67-9095-ca6506edc69c` (`fd6ed1d2`) | first_frame `src/ash_owl_first16.png`(owl_first.py 손그림) + custom, 회전 1. 걷기는 스크립트 | 1 |
| 순례 상인 | `7aea75fa-7e50-43d2-85f4-c36065f99ca2` (`02940255`) | 24 px, mannequin, 6. 숨쉬기는 스크립트 | 6 |
| 버림 | 토끼 24 px `e09f2b90-827f-42cb-9baa-4fda24929ad2` (`9b067dfb`, `src/hare24`), 토끼 16 px `9edce02f-77fd-4c44-a928-0e462ed2328b` | 24 px는 19 px로 커서 남쪽만 첫 그림 재료(줄을 덜어 9x12). 16 px는 17 px에 주황·잡티 | 12 |

프롬프트(앞부분, 꼬리 생략):
- 토끼: "small cute wild hare, warm brown fur with a cream belly, long upright ears with dark tips, short fluffy white tail, small black eye, standing on all four legs"
- 사슴: "slender young deer (a doe), warm tawny-brown coat with a cream belly and a few small white spots on its back, white tail patch, big dark eye, small black nose, no antlers, standing on all four legs"
- 수사슴: "majestic rare silver stag, shining silvery white-grey coat with cool blue-grey shading, pale ivory chest, large branching antlers that glow soft pale gold, dark hooves, calm noble face, standing on all four legs, a sacred animal"
- 여우: "small magical rare fox, bright copper-orange fur with a cream chest and black legs, pointed ears, big bushy tail held up and curled forward whose tip is a small glowing lantern: a bright yellow-gold flame ball at the end of the tail, standing on all four legs"
- 올빼미: "small round fluffy ash-grey owl bird standing upright on two short yellow legs, soot-dark speckled grey feathers, wings folded at its sides, pale grey heart-shaped face disc, big round amber eyes, tiny beak, small ear tufts, plump egg-shaped body, an animal, no arms"
- 상인: "small chibi travelling pilgrim merchant, two heads tall, big round head with a friendly smiling face and a short dark brown beard, wide-brimmed mustard-ochre felt pilgrim hat, deep russet-red travelling cloak over a mustard-yellow scarf, a big wooden-frame backpack piled with cloth bundles and a small copper pot, sturdy dark brown boots, empty hands, no weapon" (style 설명: "same pixel size, proportions (two heads tall, about 17 px)")

## 2. 스크립트가 고친 것 (f01, build.py)

- 옛 배치 그대로: 회전 한 줄 네 칸(남·동·북·서, 서 = 동 반전), 걷기 세 줄 6장, 발은 칸 맨 아래 줄, 걷기 무게중심이 가운데 축. 칸(4의 배수): 토끼 16x16, 사슴 24x24, 여우 32x20, 수사슴 24x32, 올빼미 12x16. 상인은 몸 서기 배치(32 칸, 발 y 31)
- 색: 북극성 + WILD로 맞추고(합 110 미만은 외곽선 #19100f), 1~2 px 잡티를 지우고, 밝은 가장자리에 외곽선
- 사슴·수사슴: 회전 그림이 걷기와 다른 짐승(작은 뿔)이라 서기 = 걷기 0장
- 올빼미(16차 "하얗게 나옴"): 색을 손으로(재 회색, 그을음 점, 호박색 눈). PixelLab 북쪽이 납작한 회색 덩어리로 4 px 떠 있어 북쪽도 손그림(owl_first.NORTH). 걷기는 깡충(발 줄 15,15,14,13,14,15). 흰 픽셀 0
- 여우(16차 "등불 꼬리가 안 보임"): 템플릿 걷기는 꼬리 끝 금색을 잃어 skeleton-v3 걷기를 쓴다. 등불 금색 px: 서기 남·동·북 6·5·4, 걷기 남 2~6, 동 5~7, 북 0~4(북 2장은 0~1). 남쪽은 머리 고정을 하지 않는다(말린 꼬리가 머리 상자 안이라 그대로 붙는다)
- 머리 고정(tools/art/style_b `find_offset`): 걷기 장의 머리를 서기 머리에 맞춘다. 맞지 않으면(차이 0.5 넘음) 그 장은 그대로
- 상인 숨쉬기: 2·3장에서 위 55%를 1 px 내린다

## 3. 크기와 수치 (f01)

새 몸 17~18 px 옆: 토끼 14(남 12), 올빼미 16(서기 12~14), 여우 20(동 15 높이·22 폭), 사슴 23, 수사슴 30(남 26, 동 25, 북 29~30), 상인 19.
걷기 머리 쪽 절반이 장마다 바뀌는 비율(facestab, `build.py stats`): 토끼 남·동·북 56·17·27%, 사슴 14·19·15%, 여우 62·43·0%(남쪽은 머리 위 말린 꼬리), 수사슴 31·60·67%, 올빼미 0%(깡충).
`tools/art/walkstats.py`의 stats(몸통 움직임 / 발 퍼짐): 토끼 43·41·62% / 0~1 px, 사슴 75·61·54% / 1~3 px, 여우 38·62·39% / 0~1 px, 수사슴 75·49·63% / 0~3 px, 올빼미 20~27% / 2 px(깡충).

## 남은 흠 (f01)

- 규칙의 맞는 상자와 포획 고리는 옛 그림 크기라 새 그림보다 1.2~1.5배 크다(높이: 토끼 20 대 14, 사슴 34 대 23, 수사슴 42 대 30, 여우 23 대 20, 올빼미 22 대 16). 규칙이라 바꾸지 않았다
- HP 막대는 그 종류의 가장 높은 그림 위에 고정이라 낮은 쪽에서 떠 보인다: 수사슴 남·동 4~5 px(북쪽 뿔이 높다), 여우 동·서 5~6 px(남쪽 말린 꼬리가 높다), 올빼미 서기 2~4 px(깡충이 높다)
- 걷기는 생성 그대로라 머리 쪽이 많이 바뀌는 줄이 있다: 수사슴 동·북 60~67%, 여우 남(꼬리)·동 62·43%, 토끼 남 56%. 수사슴 걷기는 템플릿 그대로(서기를 걷기 0장으로 바꿨다). 여우를 고친 skeleton-v3 걷기(9 gen)로 다시 받을 수 있다
- 수사슴 뿔의 "빛"은 금색 칠이지 광원이 아니다
- 여우 북쪽 걷기 2장은 등불이 몸에 가려 0~1 px다
- 올빼미 걷기는 날개 없이 깡충만, 상인 숨쉬기는 1 px 내림뿐이다
