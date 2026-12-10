# fable-saint — 보스 2 타락한 성자 + 기둥 + 효과, 새 화풍 (R77)

2-3 보스 2의 그림. 더러운 흰 예복, 보라 영대와 발톱, 다리 대신 뿌리, 깨진 금빛 후광(빛 마스크). 외곽선 #19100f. 후광의 금색 셋(#a8702a #e0a83a #f7dc8a)은 다른 곳에 쓰지 않는다.

- 도구: PixelLab MCP, 88회(남쪽 후보 30, 캐릭터 1, 동작 37, 기둥 10, 아이콘 10). 효과(vfx_workbench)는 무료. 다운로드 URL은 적지 않는다(id로 다시 받는다)
- 레퍼런스(style_image)는 우리 그림만: `body_f01_idle`·`bloated_f01_idle`·`root_f01_idle`의 남쪽 첫 장, 기둥은 `game/art/env/ash_shrine_f01.png`
- 다시 받기: `uv run -q --python 3.13 assets/concept/03-pixel/fable-saint/src/fetch.py saint b41cbf7e-7bdb-481b-9c9b-0d0f65481260`
- 다시 만들기: `uv run -q --python 3.13 assets/concept/03-pixel/fable-saint/src/build.py --copy` → Godot `--import`
- 결과: `saint_f01_<동작>.png`(+ `_emissive`), `pillar_f01.png`(+ `_glint`), `vfx/<이름>_f01.png`, 목록 `saint_f01.json`(칸·칸 수·hit_column·anchor·fps)
- 대조: `contact_saint.png`(3배, `_1x`는 1배), 플레이어·타락 3종 옆 싸움 장면 `contact_scene_1x.png`(`_3x`), 효과 `contact_fx.png`(2배), 동작마다 `preview_<동작>.gif`(남·동·북, 3배), 잰 값 `measure_f01.txt`
- 아이콘 성자의 성유물은 `../../05-ui/fable-icons`(칸 e0)

## 1. 남쪽 그림 (create_image_pro_flash, 5회씩, style_options는 outline·detail·shading만)

| 후보 | job id | 크기·seed | 레퍼런스 | |
|---|---|---|---|---|
| s1 | 482ca1fd-99d7-46d9-8848-bfd97185c1f4 | 48, 1 | body | 버림(가늘고 잡티) |
| s2 | 4356ac62-eec7-402c-9ab8-66dd837a0e98 | 48, 2 | bloated | 버림 |
| s3 | d24043c3-a08e-4a5e-8e7c-c72eba4f2c51 | 48, 3 | root | 버림 |
| s4 | ba2ac3fa-43ee-412f-a92e-b2f3ed661b03 | 40, 4 | bloated | 버림 |
| s5 | 9321ac69-53ac-41a9-b98a-360bcd25ff8f | 40, 5 | body | 버림 |
| s6 | 40a18f49-13dd-4795-9ce3-2b905baad8fa | 40, 6 | bloated | **채택** `src/south_raw.png` |

- s6: "full body chibi boss monster, facing the viewer, standing straight and symmetrical: a corrupted undead saint. Big bald bone-pale head, bowed slightly, two large hollow black eyes, violet veins on the forehead. Heavy dirty-white vestment with broad shoulders and a wide violet stole hanging down the front on both sides, two thick sleeves, big pale clawed hands hanging at the sides, torn hem. Below the hem no legs and no feet: a thick cluster of fat twisted dark violet-brown roots standing on the ground. Very thick shapes, warm dark brown 1px outline, chunky flat shading, big flat colour areas, few colours, menacing. No halo, no hat, no cross, no letters, no emblem, no ground, no shadow"
- 팔레트: `src/parts.py`의 PAL에서 후광 금색과 눈(J)을 뺀 것
- 손질(`src/south_retouched.png`): 해골 얼굴, 보라 발톱, 밑단의 올리브 썩음, 옷의 갈색 → 회색

## 2. 캐릭터와 동작 (b41cbf7e-7bdb-481b-9c9b-0d0f65481260)

create_character_pro_flash, 첫 장 = 손질한 남쪽 그림, mannequin, low top-down, seed 1 (1회).

| 동작 | 방식 | group id | 비용 | 쓴 것 |
|---|---|---|---|---|
| scatter | skeleton-v3, 직접 쓴 자세(`src/poses.json`) | 25a5e89d-1f59-4aef-97a1-20e7708e3046 | 9 | 남·북의 팔 |
| cross | 같음 | 1598875f-8a69-4e82-bcee-afa2c1164127 | 9 | 남·북의 팔 |
| slam | 같음 | 90db05c0-1fa2-4233-86d2-4d2dffe87ed3 | 9 | 남·북의 팔(든 주먹은 손그림) |
| death | v3 8장 | bd65c3e7-4e9f-4cb5-b653-b3c71805de6a | 3 | 쓰러진 뒤 장면 |
| glide | v3 6장 | 99299f9d-da7c-40cf-bfc3-79f37e4d76e3 | 3 | 뿌리 줄만 |
| scatter_e / crossarms_e / slamarms_e | v3 8장, 동쪽만 | 8ca0a154-3b4f-4e44-aaba-b18968ff6d58 / 690df9d8-c057-4258-944f-3eaa70b278b9 / 3cbd4e35-dbe7-4fab-8f7d-9144c44f1470 | 1씩 | 동쪽 팔의 본 |
| pmm_scatter_e | pixminimax 8장, 동쪽만 | f97c94f7-e69e-454f-8f1f-61fa321399e7 | 1 | 동쪽 팔의 본 |

- death: "the robed monster dies: the head bows, the arms go limp, the roots under the robe wither and give way and the whole body sinks straight down, folding into a low heap of empty white robe and violet stole lying on the ground with the pale skull head resting on top of it; same size and colours throughout, no effects, nothing new appears"
- glide: "glides forward without legs: the upper body, the head, the arms and the robe stay perfectly still while the cluster of brown roots under the hem crawls on the ground like tentacles, the root tips lifting and reaching one after another in a smooth loop; same size and colours throughout, no effects"
- scatter_e(pmm도 비슷): "seen from the side facing right the whole time: the near arm, with its wide white sleeve and big violet clawed hand, lifts off the hip and swings up until the violet hand is high above the head, holds still there, then swings down and forward to the right with open claws, then hangs at the hip again; the head, the robe and the roots do not move at all; same size and colours throughout, no effects"
- crossarms_e: 같은 앞뒤에 "... bends and lays the violet hand on the chest, holds still, then both arms are thrown wide open and straight: one arm points right in front of the body, the other arm points left behind the back, both horizontal at shoulder height, and hold there ..."
- slamarms_e: 같은 앞뒤에 "both arms ... go up together until the joined violet fists are high above the head, hold still there, then the fists come down hard in front of the body to the right, down to the ground, and the arms hang again ..."
- skeleton-v3의 동쪽 줄은 쓰지 못했다(뼈만 남은 팔이 하나 더 생기고 허리에 옛 손이 남음). 동쪽 팔은 `src/parts.py`에 글자 격자로 옮겨 적었다

## 3. build.py가 만든 것 (장마다 모양이 바뀌지 않게, PR #141의 지적)

- 몸은 첫 그림 하나를 뿌리·몸통·머리·후광·팔로 나눠 정수 px로만 옮긴다. 팔과 뿌리만 장마다 다르다
- `measure()`: 죽음을 뺀 120장에서 머리 97%, 후광 99% 이상이 첫 장의 픽셀 그대로이고, 키는 45px 이하다(밖에 있는 장 0). 맨 아랫줄은 죽음까지 141장 모두 y 57이다. 몸통은 앞에 팔이 오면 가려진 만큼 낮게 나온다. 때리기 직전에 붙드는 칸은 선 모습과 윤곽이 198px 이상 다르다
- 후광은 생성하지 않고 그렸다(같은 픽셀, 깨진 틈과 떠 있는 조각). slam 남·북은 몸을 6px 낮춰 든 주먹이 후광 위에 온다. cross는 3px 웅크렸다가 일어서며 팔을 벌린다
- 죽음: 첫 그림을 가라앉힌 2~3장, 그 뒤 생성 장면. 이 장면만 몸이 다시 그려졌다. 후광은 떨어져 바닥에 눕는다

## 4. 기둥 (create_image_pro_flash 32x64, 5회씩)

b 197536e8-4467-4fc9-9e9d-f33d6548ff5b(seed 2, **채택** `src/pillar_raw_b.png`), a 8056c63f-904e-4a8f-96ee-e71cc270a228(seed 1, 버림: 빛이 오른쪽에서 온다).
"one tall freestanding round stone pillar of an old underground chapel, seen slightly from above, front view, perfectly vertical and symmetrical, filling the whole height of the canvas: a wide square stone cap on top with its flat top face visible, a thick round shaft built of four chunky weathered warm grey-brown drums with clear dark joints, a wider square stepped stone base. Thin dark violet roots creep up around the base and the lowest drum. Warm dark brown 1px outline, chunky flat shading, light from the upper left, big flat colour areas, few colours. Intact, no cracks, no cross, no letters, no emblem, no ground, no shadow". 팔레트는 `src/pillar.py`의 HEX.

`src/pillar.py`: 세 줄을 빼 보스 1 기둥과 같은 61줄로, 뿌리·금·떨어진 조각·밑동·잔해는 손으로 정했다. 금을 새기는 방법은 `game/world/pillar_art.gd`를 따랐다.

## 5. 효과

| 이름 | 만든 법 | 칸 | 장·fps |
|---|---|---|---|
| slam (반지름 48) | vfx_workbench ab59cc3c-30cb-4bbd-9f11-7e828bc51c46 | 112x112 | 8, 20 |
| scatter_drop | vfx_workbench 590797ae-befc-4cbe-82e7-4f064c0b2f20 | 16x28 | 4, 12, 되풀이 |
| scatter_land (반지름 22) | vfx_workbench 265a583a-ef1d-4f1d-ba3d-87240196bd73 | 64x60 | 8, 20 |
| root_rise | vfx_workbench eedbe076-af48-4539-969d-2880d0035ebc | 48x56 | 10, 15 |
| beam (128x16) | `src/beam.py` | 128x16 | 6, 20 |
| beam_diag (같은 것을 45도로) | `src/beam.py` | 104x104 | 6, 20 |

`src/recipes.json`은 호출에 쓴 값을 옮겨 적은 것이고 원본은 위 effect id다. 웅덩이·웅덩이 지우기·터짐은 `../fable-corrupted/vfx`를 그대로 쓴다.
