# fable-leader — 보스 1 이단의 지도자 + 기둥 + 효과, 새 화풍

타락한 주교: 높고 탄 붉은 관(때 탄 뼈색 세로띠, 한쪽이 타서 뜯기고 불씨가 남음), 잿빛 해골 얼굴과 검은 눈구멍의 타는 눈, 어두운 수염, 그을린 핏빛 망토, 숯이 된 밑단, 끝이 타는 영대, 화로 지팡이. 외곽선 #19100f. 주황(#ff7a1a #ffb347 #ffe08a)은 타는 것에만 쓴다(빛 마스크가 이 색으로 정해진다). 십자가·글자·문장은 없다.

- 도구: PixelLab MCP, 40회(남쪽 후보 25, 회전 2, 쓰러진 몸 10, 넘어지는 장 3). 효과와 기둥은 스크립트라 0회. 다운로드 URL은 적지 않는다(id로 다시 받는다)
- 레퍼런스(style_image)는 우리 그림만: 성자의 남쪽 그림(`../fable-saint`), 이단 정예의 남쪽 그림(s2), 우리가 고친 `src/south_retouched.png`
- 다시 받기: `uv run -q --python 3.13 assets/concept/03-pixel/fable-leader/src/fetch.py rot_a c6c6ed79-a411-44c2-81f1-a7f0636665cc`
- 다시 만들기: `uv run -q --python 3.13 assets/concept/03-pixel/fable-leader/src/build.py --copy` → Godot `--import`
- 결과: `leader_f01_<동작>.png`(+ `_emissive`), `pillar_f01.png`(+ `_glint`), `vfx/<이름>_f01.png`. 칸·줄·열·때리는 열은 기존 시트 `boss_leader_v03`과 같다(몸 칸 56x48, 공격·시전 칸 64x64)
- 대조: `contact_1x.png`·`contact_3x.png`, 성자·기둥과 나란히 `compare_f01.png`, 동작마다 `preview/<동작>.gif`, 장마다 잰 값 `measure_f01.txt`

## 1. 남쪽 그림 (create_image_pro_flash, 5회씩)

style_options는 outline·detail·shading(s2는 color_palette도). 팔레트는 #19100f #3a1414 #5c1010 #8f1a1a #c8321f #3a3436 #57504f #7a726c #a39c8c #d8d2c0 #efe8d6 #ff7a1a #ffb347(s1~s3은 #2a1512를 더했다). 지금 `src/parts.py`의 PAL은 그 뒤 탁하게 바꾼 색이다(§4).

| 후보 | job id | 크기·seed | 레퍼런스 | |
|---|---|---|---|---|
| s1 | eccd08ef-1fb6-477b-909e-82f561174185 | 32x48, 1 | 성자 | 버림(가늘고 잡티) |
| s2 | cb21ca7a-bcb0-4c55-ba17-eec430cf71eb | 32x48, 2 | 이단 정예 | 버림 |
| s3 | 26fbd332-363c-4c63-9cb7-46e75ff243be | 32x48, 3 | 성자 | 버림 |
| s4 | 09890633-3ed7-4b3b-89d2-b564372ca906 | 32x48, 4, max_colors 12 | 성자 | **얼굴·영대의 본** `src/south_raw_s4.png` |
| s5 | b4e62f99-7fc3-4bb9-9143-8acf7e89113c | 40x48, 5, max_colors 12 | 성자 | **관·어깨 망토의 본** `src/south_raw_s5.png` |

- s4·s5: "chunky chibi evil heretic high priest, the big boss of a fire cult, big head and short wide body, one full body standing figure facing the viewer, front view, symmetrical, filling the whole canvas: a huge tall pointed bishop mitre as wide as the head, deep blood red with one wide bone-white vertical stripe and a bone-white band along its bottom, under it a big pale skull-like old face with two large burning orange eyes in black sockets and a long flat bone-white beard, a wide stiff blood red cope over the shoulders like a bell with thick edges, wide sleeves hanging at both sides, a charcoal robe and two bone-white stole bands in front, the plain straight dark hem on the ground hides the feet. Warm dark brown 1px outline all around, chunky flat shading, light from the upper left, very big flat clean colour areas, very few colours, no noise, no dithering. No staff, no weapon, no fire, no cross, no letters, no emblem, no ground, no shadow"
- 레퍼런스 설명: "another boss of the same game: same pixel size, same head size, thick outline, flat shading and body proportions; not its colours, halo or roots"
- 손질(`src/south_retouched.png`): 두 그림을 한 몸으로 옮겨 적고, 눈을 치켜뜨게, 수염을 짧고 뾰족하게, 관 오른쪽을 타게

## 2. 동·북 (create_character_pro_flash, 1회씩)

첫 장 = `south_retouched.png`, mannequin, low top-down.

- **채택** c6c6ed79-a411-44c2-81f1-a7f0636665cc (seed 1) `src/rot_a`: 동·북을 `src/parts.py`에 옮겨 적고 고쳤다
- 버림 e7d866e4-d7a5-457d-b043-98b19ef9bd3d (seed 2)
- "evil heretic bishop boss with a very tall pointed blood red mitre with a bone-white stripe, a pale skull face with slanted burning orange eyes, a short pointed ash-grey beard, a round blood red shoulder mantle over a long red cope, a charcoal robe and two bone-white stole bands in front, bony grey hands hanging at the sides, the scorched hem on the ground hides the feet"
- 동작은 생성하지 않았다(성자에서 생성 동작은 팔만 쓸 수 있었다). 팔은 자세마다 글자 격자로 그렸다

## 3. 쓰러진 몸 (create_image_pro_flash 48x48, 5회씩, 레퍼런스 = 손질한 남쪽 그림, max_colors 12)

- **채택** 35e81709-983e-45d8-addc-a7099bc8ced2 (seed 12) `src/heap_raw_b.png`, 버림 40d93fed-8358-47d8-a13c-0f338cee45c8 (seed 11) `src/heap_raw_a.png`
- 넘어지는 두 장 (2026-12-11 애니메이션 손질, animate_image 56x48 4장, 1회씩 = 3회, seed 1211): 무릎 꿇은 2열에서 쓰러진 몸(3열)으로 한 장에 넘어가 튀어 보여서, 처음 = 그 방향 죽음 2열, 끝 = 3열로 사이를 그리게 했다. 생성 2·3장을 `src/fall_raw_<방향>.png`에 두고 build.py `fall()`이 팔레트 색으로 옮겨 3·4열에 넣는다(쓰러진 몸은 5·6열, 열 수는 7 그대로). job: S 6d22b768-6117-4e1c-968a-98343a254a31, E 833d6568-a110-411f-9d7b-461b4da7dd46, N ba88ce58-5b40-4fe8-9727-96059b69e605. action: "the dying bishop topples forward from his knees and collapses flat onto the ground in a heap, his torch staff tipping over and falling flat beside him; same colours and size throughout, no effects"(동 "seen from the side: ", 북 "seen from behind: "를 앞에)
- "the dead body of this same evil bishop collapsed flat on the ground, seen from a low top-down front view: a low wide heap of empty blood red robe and shoulder mantle lying in folds, the bone-white stole bands trailing across it, the pale skull face with black empty eye sockets and the ash-grey pointed beard resting on its side at the right end of the heap, the tall blood red mitre with the bone-white stripe fallen off and lying on its side next to the skull, one bony grey hand stretched out, scorched dark hem at the left end. Low and wide, about twice as wide as tall, lying in the middle of the canvas. Warm dark brown 1px outline all around, chunky flat shading, light from the upper left, big flat clean colour areas, few colours, no noise. No staff, no fire, no blood pool, no cross, no letters, no ground, no shadow"

## 4. build.py가 만든 것 (장마다 모양이 바뀌지 않게, PR #141의 지적)

- 몸은 관·얼굴·예복·팔·화로로 나눠 정수 px로만 옮긴다. 장마다 다른 것은 팔, 불꽃, 밑단뿐이다
- 잰 값: 걷기·서기·맞기(0~2열)는 관과 얼굴이 100% 같은 픽셀이다. 공격·시전도 관은 96% 이상이다. 얼굴이 가장 낮은 장은 동쪽 휘두르기의 붙드는 칸(57%)으로 팔이 가린 것이고, 다시 그린 얼굴은 없다. 죽음의 뒤 네 장(넘어지는 둘, 쓰러진 몸 둘)만 생성 그림이다
- 키는 가장 큰 장이 45px, 선 폭은 26px(맞는 상자 26px)다. 예고로 붙드는 칸은 상자 밖으로 1px까지만 나가고, 때리는 칸만 9~17px 나간다
- 기존 그림의 흠 셋: 동쪽에서 화로가 얼굴을 가리지 않는다, 남쪽 휘두르기는 때리는 열(5) 전까지 화로를 머리 위에 들고 있다, 지팡이와 불이 상자 안에 있다
- 맞기: 게임이 보여 주는 0~2열은 1~2px만 움츠린다(키 43~44px, 처음 판은 38px까지 줄어 맞을 때마다 바닥으로 꺼져 보였다). 기절은 3열(`LeaderArt.STUN_FRAME`): 몸은 서 있고 고개와 관만 6~7px 내려온다
- 몸이 내려가도 탄 밑단(`HEM_Y` 아래)은 바닥에 그대로 있고, 그 위의 민무늬 줄이 준다
- 죽음: 지팡이는 서 있던 쪽으로 쓰러진다(동·서는 앞쪽, `FALL_RIGHT`). 쓰러진 몸은 한 단계 어둡게 옮긴다
- 그을림(검토 뒤, 생성 0회): 흰 수염에 깨끗한 붉은 주교복이 성 니콜라스로 읽힌다는 지적으로 붉은색·뼈색을 한 단계 탁하게 하고 관·밑단·영대 끝을 태웠다. 윤곽은 그대로다
- 빛 마스크: 화로 불은 255, 눈·관의 불씨·손의 불덩이는 140. 게임은 200 이상만 빛의 자리로 세므로 빛은 화로에 있다

## 5. 기둥과 효과 (스크립트, 씨앗 고정)

- 기둥: `../fable-saint/src/pillar.py`에서 뿌리를 빼고 보라·이끼를 돌 색으로 바꿨다. 앞의 세 상태(온전, 금, 깊은 금)는 그대로 쓴다. 부서진 상태는 `build.py` `broken()`이 새로 그린다: 비스듬히 끊긴 밑동이 받침 위에 남고 앞에 기둥머리와 모난 조각이 떨어져 있다(성자의 둥근 돌무더기는 그의 주황빛에서 모닥불로 보였다)
- 효과: `src/fx.py`가 `game/core/config.gd`의 반경으로 픽셀마다 계산한다

| 이름 | 칸·장 | 규칙 반경 | 닿는 곳 |
|---|---|---|---|
| sweep (휘두르기, 방향 9줄) | 80x80, 6 | 36 | 35.9 |
| erupt (불기둥) | 48x64, 8 | 18 | 17.9 |
| embers (남은 불) | 40x40, 8 | 18 | 16.7 |
| debris (떨어진 돌의 먼지) | 84x84, 10 | 32 | 30.1 |
| bolt·tail·impact (화염탄) | 13·9·32, 4·8·6 | | |
| gather (모으는 불티), rock (떨어지는 돌) | 36, 8 · 11x9, 6 | | |
