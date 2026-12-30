# fable-corrupted — 타락 3종(사냥개·팽창체·뿌리 입) + 정예 + 효과, 새 화풍 (R75)

2-3 던전 2 첫 조각의 그림. 크기·칸 배치는 이단 5종(fable-heretics, #127)과 같다. 색은 타락 쪽(멍든 보라, 병든 올리브, 뼈색), 외곽선 #19100f.
색 규칙: 어두운 무광 보라 = 해가 없는 오염 바닥, 밝고 젖은 올리브 = 아픈 것(웅덩이·침·터짐).

- 도구: PixelLab MCP. 이 폴더 생성 126회(버린 것 46회), fable-dungeon2 70회, 합계 196회. 효과(vfx_workbench)는 무료. 다운로드 URL은 적지 않는다(id로 다시 받는다)
- 레퍼런스(style_image)는 우리 그림만: 몸 south 회전(fable-surface body), 등불여우 south(fable-creatures lamp_fox_f01)
- 다시 받기: `src/fetch.py <종류> <character id>`(캐릭터 ZIP을 `src/<종류>/`에). 효과 설정은 `src/recipes.json`
- 다시 만들기: fable-dungeon2 build.py를 먼저(대조 그림의 바닥), 그 뒤 `uv run -q --python 3.13 assets/concept/03-pixel/fable-corrupted/src/build.py --copy` → Godot `--import`
- 손질(던전 2 그림 손질 PR, 생성 0회): 사냥개·팽창체의 몸을 그림 하나로, 뿌리 입 북쪽의 예고(§3, §5). 사냥개 동쪽 조각은 `src/hound_parts.py`, 잰 값은 `measure_f01.txt`
- 결과: 시트 `<종류>_f01_<동작>.png`(+ `_elite`, `_emissive`), 효과 `vfx/<이름>_f01.png`, 목록 `corrupted_f01.json`(칸·칸 수·key·hold·anchor·fps),
  대조 `contact_<종류>.png`(+ `_elite`)와 `contact_vfx.png`(3배, 던전 2 바닥), 모두 1배로 `contact_f01_1x.png`(왼쪽 보통, 오른쪽 정예, 맨 아래 효과), 미리보기 `preview_<종류>.gif`(2배, 남·동·북: 걷기·서기·공격·피격).
  던전 안 화면은 `../../04-env/fable-dungeon2/stage_f01.png`(`_1x`는 1배)

## 1. 캐릭터 (create_character_pro_flash, low top-down, 6회씩)

| 종류 | character id | 크기·틀·seed | 레퍼런스 |
|---|---|---|---|
| hound (g) | ce51caa0-74c5-4b63-8bda-845996bf6f65 | 24, dog, 7 | 등불여우 south |
| bloated | 0609cf7f-4d89-4eb2-8de0-17933c9ffae9 | 28, mannequin, 1 | 몸 south |
| root | 56af4533-c972-4879-b5cd-09289a13accd | 28, custom, 1 | 몸 south |

style_options는 셋 다 outline·detail·shading만(color_palette false).

- hound: "wicked corrupted wolf-dog standing on all four legs, muted bruise-violet fur with a pale bone-white muzzle and chest, big pointed ears, two bright yellow-green glowing eyes, white fangs showing, dark legs, scruffy dark violet mane on the neck, thin ragged tail, thick warm dark brown outline, chunky flat shading, big flat colour areas, few colours".
  팔레트 #19100f #3b1f4d #4a3550 #5f4468 #7a5a82 #9a7ba0 #a39c8c #d8d2c0 #efe8d6 #a9c04e #dce87a
- bloated: "small chibi bloated corrupted man, short legs and a huge round swollen belly, sickly olive-green skin stretched tight, three big violet pustules on the belly, small drooping bald head sunk between fat shoulders, two small pale empty eyes, open slack mouth, short thick arms hanging, torn dark brown rag around the hips, standing upright facing the viewer, thick warm dark brown outline, chunky flat shading, big flat colour areas, few colours, grim".
  팔레트 #19100f #3a2a22 #54402f #3b1f4d #5e2d7a #8a5fb0 #b493cf #3e4524 #4f5a2c #6f8f3a #8ea64c #b4bf6e #d6d49a #a39c8c #efe8d6 #5c1010 #8f1a1a
- root: "root maw, a monstrous carnivorous plant rooted in the ground: one thick short twisted violet-brown root stalk rising from a low clump of thorny roots, on top a big round bulb head split by a wide open mouth full of bone-white teeth, sickly yellow-green glowing throat, no eyes, no arms, no legs, the roots spread flat on the ground at its base, facing the viewer, thick warm dark brown outline, chunky flat shading, big flat colour areas, few colours, menacing".
  팔레트 #19100f #3a2a22 #54402f #6f5540 #8c6e52 #3b1f4d #5e2d7a #7a3d74 #9c5a8c #b493cf #4f5a2c #6f8f3a #a9c04e #dce87a #a39c8c #d8d2c0 #efe8d6 #5c1010

버린 사냥개 6판(36회): a 3221e87f-b393-4202-95fd-5f331359b91b, b 731ea44c-e98e-4f70-acdc-f00aa9fcfc63, c cdb40cbf-bdd4-48b5-9d5c-cde5a1cd4846,
d 0ca2a4f6-2aef-4fe0-bda1-0e5ae9a854b8, e ef68395a-a805-4e49-9297-3578caa58726, f 930d322a-e027-4fc4-8102-6723299fe772. 레퍼런스가 사람 몸이거나 없으면 다리가 가늘거나
잡티가 많았다. 우리 동물을 레퍼런스로 준 f·g에서 얼굴이 또렷해졌고 g를 골랐다(f는 고양이 같음).

## 2. 애니메이션 (animate_character, south·east·north, west = east 반전)

| 종류 | 동작 | 방식 | group id | 비용 |
|---|---|---|---|---|
| hound | walk | skeleton-v3, running-6-frames | 0d71fd89-d51e-4314-a8ce-8be0724e6d0c | 9 |
| hound | attack | skeleton-v3, 직접 쓴 자세 8장(`src/hound_attack_poses.json`) | 735a7d60-b622-4cd4-8e67-27c46cf6fee2 | 9 |
| hound | hurt | skeleton-v3, move hit, 6장 | c7ad5b8e-d232-49b2-b452-f3549f5eebcd | 9 |
| hound | death | skeleton-v3, move fall_over, 7장 | c862c613-e16d-4d5d-94e2-b4a3dcb03a29 | 9 |
| bloated | walk | skeleton-v3, walking-6-frames(stride 0.8, arm_swing 0.5) | bfcab734-fc0d-40b5-8366-7c33e67c1886 | 9 |
| bloated | hurt | skeleton-v3, taking-punch | 5c79c853-42ca-402d-a924-aa1818be6e85 | 9 |
| bloated | death | v3 8장(deflate) | 756035c7-4692-4a05-bf63-cb30266b5d3e | 3 |
| root | 입 모양 | v3 8장 attack_s / attack_e, 2·8번 장의 입만 씀 | 636b6397-24e2-4949-a3ec-46abff285599 / 7e05a1ba-34c2-46ba-b797-ba9dd4bb6f8c | 2 |
| root | death | v3 8장 | 70c36698-9aab-4cf9-8905-3f3beac37ee6 | 3 |

- deflate: "the swollen body is punctured and collapses straight down like an empty sack: the belly caves in, the head sinks into the shoulders, the legs fold, and it ends as a low flat heap of empty wrinkled green skin and torn brown rags lying on the ground; same colours throughout, no splashes, no effects"
- root death: "the plant monster dies: the bulb head droops, the stalk bends and goes limp, the head falls to the ground beside the roots and shrivels, then lies flat and still on the roots; same colours throughout, no effects"
- root attack_s: "the plant monster faces the viewer: the bulb head slowly leans back and its mouth closes while it fills with poison, holds still, then the head snaps forward and the mouth opens wide to spit, then it returns to its first pose; the stalk and the roots on the ground stay in place, same size and colours throughout, nothing leaves the mouth, no effects"(attack_e는 "seen from the side facing right the whole time"로 시작하고 좌우만 적었다)
- 버림: bloated falling-back-death(9회, 4c950d34-7b2d-482d-81da-cb6f84c33352), root attack_n(1회, a796f1a3-0eca-4a94-9481-a479bc08142d)

## 3. build.py가 만든 것 (장마다 모양이 바뀌지 않게)

- 사냥개(손질): 보는 쪽마다 몸 그림 하나(머리·갈기·가시·몸통)를 픽셀 단위로만 옮기고, 장마다 다른 것은 다리와 꼬리뿐이다(보스 2와 같은 방법). 동쪽은 글자 격자(몸·다리 6장·웅크린 다리·꼬리)이고
  가시는 서기·달리기·공격·피격 모두 셋이다. 웅크리기는 같은 몸을 엉덩이·허리·앞 셋으로 잘라 높이만 달리했다(엉덩이가 들린 채 숙인다).
  피격은 머리와 갈기가 2~3px 밀렸다 돌아온다. 무는 칸에만 벌린 턱을 그렸다. 생성 장면은 동쪽 죽음에만 남았다(남·북은 품질 점검 1211에서 새 그림, 아래 §3 끝)
- 뿌리 입: 죽음 말고는 모두 첫 그림의 픽셀을 옮긴다. 뿌리는 붙박이고 줄기가 기울고 머리만 움직인다. 동쪽 죽음은 가라앉힌 뒤 생성 장면 하나. 바닥색과 겹치던 갈색 머리는 자주로
- 팽창체: 부풀기는 첫 그림의 열·줄을 되풀이해 넓힌다(종기와 머리는 픽셀 그대로). 멈춤 두 칸은 밝게 깜박인다. 남쪽 죽음 두 장의 머리는 선 그림의 머리로
- 팽창체 피격(손질): 선 그림의 머리와 배를 픽셀 그대로 4px·3px 밀었다 되돌린다(생성 피격은 몸을 틀어 다시 그렸다)
- 뿌리 입 북쪽 공격(손질): 뒤에서는 입이 안 보이므로 이빨이 머리 위 가장자리 너머로 펼쳐지고 그 사이로 목구멍 빛이 새며 머리 테두리가 빛난다(2칸 조금, 3·4칸 활짝 + 깜박임, 5칸 뱉기). 빛 색이 `_emissive`에 그대로 들어간다. 남쪽 부풀기는 되풀이하는 열을 안쪽(13·17)으로 옮겨 한쪽으로 솟던 윤곽이 둥글어졌다(이빨은 1px 그대로, 사이가 벌어진다)
- 털은 한 단계 밝게(사냥개)
- 서기(idle)는 숨쉬기만. 정예는 색만: 사냥개 재색 털·검은 갈기·마른 피 묻은 주둥이(붉은 털은 등불여우로 보였다), 팽창체 보라 살·올리브 종기, 뿌리 입 핏빛 머리. 크기는 게임이 키운다
- `_emissive`: 이단·보스와 같은 형식(A 255 = 빛남, RGB = 세기). 눈, 종기, 목구멍

### 사냥개 남·북 다시 (품질 점검 1211, 그림 점검 6번: 남·북이 서 있는 작은 고양이였다)

생성 10회(이 판 전체의 PixelLab 사용). 모두 우리 동쪽 그림만 넣었다. 원본은 `src/hound_turn/`, 색은 여전히 위 캐릭터의 회전 그림에서 고른 사냥개 팔레트(`palette()`)로 맞춘다.

| 쓴 곳 | 도구 | id | 입력 | gen |
|---|---|---|---|---|
| 리뷰 전의 남(지금은 안 씀) `south_07e88aa4.png` | create_character_pro_flash, 32px, dog, low top-down, seed 11 | character 07e88aa4-4ee7-46a3-8901-2e4fe63c3d89 (job bfb4d275-da03-4464-8cf7-b376611cef9e) | style_image = 우리 동쪽 서기 그림 | 6 |
| 리뷰 전의 북(지금은 안 씀) `north_36b7cffb.png` | rotate_image (동 → 북), seed 3 | job 36b7cffb-e566-4cee-9241-aff2c3b8cc66 | 우리 동쪽 달리기 3번째 장 | 1 |
| 남 `south-east_07e88aa4.png`, 북 `north-east_07e88aa4.png`(리뷰 뒤) | get_character (위 Pro Flash 캐릭터의 남동·북동 회전 그림을 받기만) | character 07e88aa4-4ee7-46a3-8901-2e4fe63c3d89 | 위와 같음 | 0 |
| 버림 | rotate_image seed 7 (달리기 3장), seed 7 (서기), seed 21 (달리기 3장) | d75236fa-b8b1-4e78-bb30-339e192d5fad, 1d392520-84ba-4489-9cbc-acc58ca2f016, ec9e1d75-c7b7-4f2d-9f5d-0b006e7d7f52 | 남은 고양이처럼 꼬리를 세웠고 북은 선 사람처럼 보였다 | 3 |

Pro Flash 설명: "lean corrupted wolf-hound standing on all four legs, long low body, muted bruise-violet fur, darker violet mane with three small bone-white spikes along the neck, pale bone-white muzzle and chest, big pointed ears, two small glowing yellow-green eyes, thin ragged tail held low behind, dark legs; thick warm dark brown outline, chunky flat shading, big flat colour areas, few colours". 리뷰 전에는 같은 캐릭터의 북쪽이 선 사람처럼 좁고 길어서 버리고 회전 그림의 북쪽(엉덩이와 뒷다리가 넓다)을 썼다. 리뷰 뒤에는 남·북 모두 이 캐릭터의 3/4 회전이다(아래).
rotate_image 설명(direction east → 8방향, 입력은 우리 동쪽 그림 32x32): 36b7cffb·ec9e1d75 = "a lean wolf-dog walking on all four legs, a long horizontal quadruped body seen from a low top-down game camera: from the front the head is low and the back and rump are seen behind it; from behind the back, the rump and the tail are seen. Muted violet fur, bone-white muzzle, bone spikes on the mane, dark brown outline", d75236fa·1d392520 = "a wicked corrupted wolf-dog standing on all four legs, a quadruped: muted bruise-violet fur, pale bone-white muzzle and chest, big pointed ears, glowing yellow-green eyes, bone spikes along the mane, thin ragged tail, dark warm brown outline".
리뷰(품질 2차 검토): 정면 남쪽은 1배에서 등에 말린 꼬리가 두건처럼 읽혀 작은 두건 쓴 사람(이단)으로 보였고, 북쪽은 일어선 짐승으로 보였다. 그래서 남 줄은 같은 캐릭터 07e88aa4의 남동 회전 `south-east_07e88aa4.png`, 북 줄은 북동 회전 `north-east_07e88aa4.png`를 쓴다(get_character로 받은 회전 그림, 생성 0회). 둘 다 오른쪽을 보는 3/4 그림이라 남·북으로 갈 때 오른쪽으로 비스듬히 보인다. 정면 그림 둘(`south_07e88aa4.png`, `north_36b7cffb.png`)은 `src/hound_turn/`에 남겨 build.py `TURN`의 이름만 되돌리면 돌아온다.

- build.py `turn_rest`·`turn_pose`·`hound_turned`: 그림 하나를 몸(다리 위)과 왼·오른 다리로 잘라 픽셀 단위로만 옮긴다. 걷기 = 다리를 번갈아 2px 들고 몸이 1px 내려앉는다(`hp.TURN_WALK`, 리뷰: 서 있는 장이 둘 끼어 거의 1px 출렁임이던 것을 모든 장에서 다리가 움직이게. 이웃 장의 차이 23~156 px). 3/4 그림이라 다리는 나눔 열의 왼쪽(뒷다리)과 오른쪽(앞다리)이 첫 줄을 따로 갖는다(`TURN_LEGS`), 서기 = 다리 위 몸의 숨, 피격 = 발은 두고 몸이 옆으로 밀렸다 돌아온다, 공격 = 웅크림 1~2·떨며 멈춤 3~4·도약 5(key)·물기 6(남쪽은 벌린 턱 `hp.JAW_TURN_S`, 북쪽은 머리를 숙인다)·착지 7·서기, 죽음 = 다리가 몸 밑으로 접히고 옆으로 기운 뒤 눈이 꺼진다(생성 장면 없음)
- 주둥이 상자(`TURN_MUZZLE`) 밖의 흰 무늬는 가시의 뼈색(#efe8d6)으로: 주둥이 색(#d8d2c0)이면 정예에서 핏빛 얼룩이 된다. 남쪽 눈은 동쪽과 같은 밝은 연두(빛 255). 회전 그림의 회색 바닥 띠는 지운다
- 칸·장 수·기준점(발 y 31, 64칸 47)·공격 박자(key 5, hold 3·4, bite 6)·팔레트 그대로(남·북의 색은 동쪽 색의 부분집합). corrupted_f01.json 그대로. 잰 조각: 남 머리 (18, 13, 27, 24), 북 머리+가시 (14, 5, 28, 15). 사냥개가 발 위 30 px까지 닿아 `Heretic.FABLE_TOPS`도 30
- 전후 화면(창, 3배): 저장소 밖 `quality2-1211/objects/hound_dungeon2{,_dark}_{before,after}.png`, 리뷰 뒤 남·북 `quality2-1211/fix/hound_ns{,_late}_{before,after}.png`. 보라 팔레트 질문은 그대로 둔다(사람이 정한다)

## 4. 효과 (vfx_workbench, 무료)

| 이름 | effect id | 칸 | 장·fps |
|---|---|---|---|
| pool | 93a40aa6-048f-4e6d-809f-e7dec9a2ad4a | 48x44 | 8, 10, 되풀이 |
| pool_big | 4bd13516-f178-425f-b416-7d1c4a88203c | 76x68 | 8, 10, 되풀이 |
| pool_clear | b8a15499-d640-4b55-8507-a72eac53b35f | 56x56 | 8, 20 |
| pool_clear_big | cc179976-6c59-47b4-9972-f71f0cc9a298 | 84x80 | 8, 20 |
| burst | 48d83336-a31a-4678-9040-2b26a6334b00 | 92x86 | 8, 20 |
| root_dug | 0c461a1e-3758-41a3-a515-93b5b3838271 | 48x52 | 6, 20 |
| spit | b280a1b9-4675-49e8-af99-dba08f120313 | 24x16 | 4, 10, 되풀이 |
| spit_hit | d74577e3-b60d-42a9-ad4e-2120aef1e1e2 | 36x32 | 6, 20 |

터짐의 고리는 받은 그림에서 지우고(비스듬히 본 타원 64x58이라 눕히면 두 번 눌린다) `burst_ground`로 땅에 새로 그린다: 반지름 21, 28, 32의 원(`BURST_RING`, 생성 0회, 2026-12-30). 끝의 32는 규칙의 `burst_radius_px`다.
웅덩이 둘과 걷히는 둘은 받은 줄의 윤곽·칸·장 수를 쓰고(걷히는 둘은 고리와 불티도) `src/pool_paint.py`가 다시 칠한다(생성 0회, 2026-12-30). 받은 그림의 납작한 올리브가 새 던전 바닥의 곰팡이와 비슷한 색이었다.
처음 보는 눈 셋이 네 모습(전, 어두운 안만, 거품, 거품+뛰는 테)을 나란히 보고 모두 거품을 골랐다. 어두운 안만 있으면 구멍, 뛰는 테는 "그때만 아픔"으로 읽혔다.
전의 그림도 여덟 명이 놓치지는 않았다(아픔 5점 만점에 5점). 빛 표는 `LIT`. 바꾼 뒤에는 `game/tools/bake_glows.gd`를 돌린다.

규칙의 반지름에 맞췄다(코드에 이을 때): 정예 웅덩이 34 = `_big` 둘, 터짐 32(첫 판 13c240a7-8424-406d-9fdd-c1c6bbd2378e는 28). 배율로 늘리면 픽셀이 고르지 않다. root_dug = 광부가 뿌리 입을 파낼 때의 흙.

## 5. 잰 값과 남은 흠

`measure()`는 시트의 칸마다 몸 조각(머리, 갈기+가시, 몸통, 배)을 픽셀 단위로 옮겨 가며 똑같은 픽셀이 몇 %인지 잰다. 손질 전 → 후의 가장 낮은 칸(공격은 때리기 전까지):

| 줄 | 전 | 후 |
|---|---|---|
| 사냥개 동 달리기: 갈기+가시 / 몸통 | 79% / 67% | 100% / 100% |
| 사냥개 북 달리기: 머리+가시 | 79% | 97%(여섯 칸이 같다) |
| 사냥개 공격 머리: 남 / 동 / 북 | 81% / 46% / 89% | 100% / 100% / 100% |
| 사냥개 피격 머리: 남 / 동 / 북 | 27% / 38% / 67% | 100% / 100% / 100% |
| 팽창체 피격 머리: 남 / 동 / 북 | 25% / 30% / 60% | 100% / 100% / 100% |
| 뿌리 입 북 예고(4칸): 선 모습과 다른 윤곽 / 빛나는 픽셀 | 69 / 0 | 142 / 48 (남 78 / 0, 동 100 / 2) |

고치지 않은 줄: 팽창체 걷기(머리 100%, 배 96% 이상), 서기, 뿌리 입의 걷기·서기(100%). 한도(95%)에서 뺀 것(`MEANT`): 팽창체의 부풀기, 뿌리 입의 공격·피격(입을 다물고 부푼다), 숨쉬기에 덮이는 배의 윗줄, 사냥개 동쪽 웅크리기의 몸통
(같은 픽셀을 세 조각으로 나눠 높이를 달리해서 통째로 재면 78~89%). 남쪽 머리는 눈·코까지(턱 밑은 자세마다 가려진다), 팽창체 동쪽 배는 팔이 지나지 않는 곳만 잰다.

- 사냥개는 서기(목을 세운 몸)와 달리기(목을 뻗은 몸)가 다른 그림이라, 서다 달릴 때와 웅크리기 시작할 때 한 번 바뀐다
- 동쪽 죽음은 생성 장면이라 장마다 다르다(가시 수도)
- 사냥개 남·북(1211)은 동쪽과 따로 그린 그림이라 갈기·가시 모양이 동쪽과 같지 않다. 남쪽은 꼬리가 등 위로 말려 1배에서 두건처럼도 보인다. 북쪽은 달리던 장면이라 서기에도 왼 뒷다리를 뻗고 있다
