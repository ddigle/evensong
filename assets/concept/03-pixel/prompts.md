# 03-pixel 기록

(생성할 때마다 도구·모델·프롬프트·레퍼런스·job id·비율·품질을 추가. 시드는 모델이 지원할 때만)

## AutoSprite 시험 (2026-10-14, 실행 불가, 크레딧 사용 0)

목적: 동작 애셋을 사지 않고 늘릴 수 있는지 보려고 힉스필드 `autosprite`(캐릭터 이미지 → 스프라이트 시트 PNG)로 1건만 시험. 사람이 1건 승인.
설정: `model: "autosprite"`, `kind: "walk"`, `video_tier: "turbo"`, `frame_count: 8`, `frame_size: 64`, `medias: [{ value: "2806487c-c057-4a4a-a4b8-87522f5e8546", role: "image" }]` (팔라딘 정면).

결과 (힉스필드 MCP, 잔액 199.5 → 199.5):
- `generate_image` + `get_cost: true` → "Error estimating cost: Something went wrong" (request 98929ab5-592a-4a1c-b609-a8c3377e5721)
- `generate_image` 제출 → "Job set type not supported: autosprite" (request 6037a24b-d712-4bbc-98f5-d9813ec9886e). job이 만들어지지 않음
- `generate_video` → "image model; use generate_image instead". `apps_search "sprite"` → 결과 없음

`models_explore`에는 모델이 있지만(파라미터: kind idle/walk/run/attack/jump/custom/iso_*, video_tier turbo/pro/max, frame_count 2~64, frame_size 32~512, remove_bg, with_sound, is_humanoid) MCP로는 제출할 수 없다. 다시 시험하려면 힉스필드 웹에서 사람이 직접 하거나 MCP 지원을 기다린다.

## PixelLab 1차 시험 (2026-10-14, 팔라딘 + 바닥 타일, 13회 사용)

목적: itch.io의 Tiny Farm RPG를 눈으로만 참고해, 그 스케일(16px 타일)에 우리 톤으로 한 화면을 만들 수 있는지 본다. 3단계 결정(브리프 §5.6 ? 방향 수, ? 시점, ○ 종족 키)의 근거로 쓴다. 사람이 13회 승인. 도구는 모두 PixelLab MCP, 무료 체험(40회, 동시 작업 1건). 잔액 40 → 27 (항목 합은 12회, 1회 차이는 원인 미확인).
4방향·48 캔버스는 시험용 설정이고 확정이 아니다.

1. 레퍼런스 준비 (무료): `uv run tools/art/arttool.py ref assets/concept/02-sheets/paladin_v05_final.png --out ref.png --canvas 48 --height 30 --sole 42` → 1536px PNG를 `get_upload_url`로 올림
2. `image_to_pixelart` (각 1회, `output_width/height: 48`, `seed: 1`)
   - `paladin_px_v01.png`: `faithful: true`, `init_image_strength: 200` (job 4a886b2e-ba3a-4685-a92a-27f97063f014). 흐리고 폭이 좁아짐. 탈락
   - `paladin_px_v02.png`: `faithful: false`, `init_image_strength: 0` (job a6ebe671-870b-46cf-bdae-ecdc7169092a). 외곽선이 또렷한 도트, 그림 영역 24x34px(그림자 포함). 방패와 휘장이 주황으로 바뀜
   - `paladin_px_v02_ref.png`: v02에 `arttool.py cutout --tol 24` 후 `arttool.py regrey 27,17,35,35 20,24,25,37` (방패·휘장 주황만 같은 밝기 회색으로, 145픽셀). 이것을 3번 레퍼런스로 씀
3. `create_character` (1회): `mode: "v3"`, `reference_image_url`: v02_ref, `n_directions: 4`, `view: "low top-down"`, 48x48 (character 8b0035f9-b65a-46a4-b0be-96bd2931e60c)
   description: "huge broad-shouldered human paladin in battered dark steel plate armour, closed great helm, amber gold trim on the pauldrons, pale grey tabard hanging between the legs, large plain grey kite shield on his left arm, no weapon"
   → `paladin_low_v01_rotations.png` (남·동·북·서). 방패는 방향마다 왼팔에 맞게 남음(서쪽에서 보이고 동쪽에서 가려짐). 시트에 없는 갈색 망토가 생김
4. `animate_character` (4회): `template_animation_id: "walking-6-frames"`, 방향마다 1건씩(동시 1건 제한), group 34bd06da-e72e-412d-b510-ba7fefe94e0d
   → `paladin_low_v01_walk.png` (행: 남·동·북·서, 열: 6프레임). 방패와 휘장이 프레임마다 사라졌다 나타나고, 몸이 표준 체형으로 가늘어짐(폭 24 → 19~20px). 그대로는 못 씀. 다음 후보: `mode: "skeleton-v3"`(정체성 유지, 방향당 2~4회) 또는 손질
5. `create_character` (2회): `mode: "v3"` 레퍼런스 없음, `size: 48`, `view: "high top-down"`, `outline: "selective outline"`, `detail: "medium detail"`, description은 3번 끝에 ", dark gritty medieval" (character baccb95a-e6c5-440f-ad89-a77faac75fbe, 항상 8방향)
   → `paladin_high_v01_rotations.png` (남·남동·동·북동·북·북서·서·남서). 가장 깔끔하고 시트 디자인(회색 강철, 금 테두리, 회색 방패, 밝은 휘장)에 오히려 더 가까움. 다만 캔버스를 거의 다 채움(키 약 45px). "캔버스의 60%" 안내와 다름
   주의: 3번과 5번은 시점과 경로(시트 변환/글 생성)가 함께 달라서 시점 효과만 따로 비교할 수 없다
6. `create_topdown_tileset` (3회): `lower_description: "packed dark earth, muted warm brown dirt"`, `upper_description: "worn grey-brown flagstone floor, square stone slabs with dark mortar lines, dark gritty medieval"`, `transition_description: "dirt and small pebbles over the broken stone edges"`, `transition_size: 0.25`, `tile_size: 16`, `view: "low top-down"`, `shading: "basic shading"`, `detail: "medium detail"`, outline 기본값 (tileset 35e019e3-cb1e-4271-9474-3102277651b9)
   → `tiles_dirt-stone_v01.png` + `.json` (Wang 16장, 모서리 정보. 다운로드 URL은 뺌). 흙이 격자 무늬, 돌이 푸른 회색 작은 벽돌, 경계에 노란 점선 외곽선. 북극성(큰 판석, 따뜻한 빛)과 다름
7. 목업 (무료): `stage3_test_mockup_v01.png` (4배). 6번 타일 위에 low 4방향, high 남·동, 아래에 low 남. 오른쪽은 북극성 v6 일부를 팔라딘 키 33px에 맞춰 줄인 것. low 팔라딘(34px)이 북극성 인물과 비슷한 크기

## 2등신 체형 비교 샘플 (2026-10-14, 생성 AI 미사용, 비용 0)

사람이 PixelLab 1차 결과를 보고 "캐릭터가 못생겼다. 북극성은 분위기·질감 기준으로만 쓰고, 도트 구조는 Tiny Farm RPG와 같게"라고 함. 그 구조에서 종족을 체형으로 구분할지, 체형을 통일하고 직업 도구로만 구분할지 비교하려고 손으로 찍은 샘플.
`uv run tools/art/chibi_sample.py <출력 폴더>` → `chibi_race_sample_v01.png` (4배, 16px 돌바닥 위)

- 구조: 32x32 프레임, 2등신(머리 9px + 몸), 1px 어두운 갈색 외곽선, 재질마다 2~3단 명암. 색은 북극성 v6 기준(따뜻한 갈회색, 그림자에 청색 없음, 금·촛불), 마법사 구슬만 옅은 청백
- 모든 안에서 같음: 직업 도구와 옷(팔라딘 투구·연 방패, 성직자 두건·촛불 지팡이, 약초사 챙 모자·낫, 시프 두건·단검 둘, 마법사 은발·빛 구슬, 아처 장궁, 광부 램프 모자·곡괭이, 룬마스터 쇠모자·룬 망치, 기술자 고글·렌치)
- A안: 전원 인간 체형(키 20px), 종족 표시 없음
- A'안: 같은 체형 + 엘프 뾰족 귀, 드워프 수염
- B안: 종족별 체형(인간 20, 엘프 23, 드워프 17px. 팔라딘은 인간 키에 몸통 폭 14)
- 아래 두 줄은 A안과 B안의 실루엣(검은 그림자만)

## PixelLab 2차 시험 (2026-10-14, 2등신 + 생활은 아기자기·위협은 음울, 12회 사용)

R18 구조(Tiny Farm 2등신)에 사람이 더한 톤 컨셉을 시험: 캐릭터·생활·꾸미기는 아기자기하게, 외부 위협(적·오염)은 기존 음울한 색. 사람이 "시험 진행"을 지시했고 약 10회로 알렸으나 12회를 썼다 (잔액 27 → 15, 항목 합은 11회).
공통: PixelLab MCP `create_character`, `view: "low top-down"`, `outline: "single color black outline"`, `detail: "medium detail"`.

1. `chibi_paladin_std_v01_rotations.png` (1회): `mode: "standard"`, `n_directions: 4`, `proportions: chibi 프리셋`, `shading: "basic shading"`, `size: 24` → 36x36 캔버스 (character 3982c44e-85f0-4c7e-8720-a7c74771f537)
   description: "cute chibi human paladin, closed steel great helm with a narrow visor, worn steel plate armour with warm gold trim, ash-grey tabard with a single gold stripe, tall plain kite shield with no emblem on his left arm, cozy warm colours"
   → 투구가 열려 얼굴이 보이고, 방패에 문장이 생기고, 북쪽이 뒷모습이 아니라 앞모습. 키 26px. 탈락
2. `chibi_paladin_v01_rotations.png` (2회): `mode: "v3"`(레퍼런스 없음, 8방향 생성 중 남·동·북·서만 보관), `size: 32` (character 7adfefc5-c5c7-4b5b-a80c-f757d8df40b5)
   description: "cute chibi human paladin, about two heads tall with a big head and small body, closed round steel helm with a narrow dark visor slit, steel plate armour with warm gold trim, ash-grey tabard with one gold stripe, tall plain kite shield on his left arm, completely blank steel with no emblem or marks, cozy warm colours, friendly"
   → 2등신, 닫힌 투구, 민무늬 방패가 왼팔. 방향 정확. 다만 32 캔버스를 거의 채움(키 약 30px, 목표 20px)
3. `chibi_paladin_v01_walk_south.png` (1회): 2번에 `template_animation_id: "walking-6-frames"`, 남쪽만 (group 98d380ed-f3e1-43a4-9f76-844943d46699)
   → 체형·투구는 유지. 방패가 6프레임 중 2프레임에서 사라지고, 투구 윗부분이 프레임 위에서 잘림
4. `chibi_archer_v01_rotations.png` (2회): 2번과 같은 설정 (character 504f22b7-81d2-4912-a0ab-7b93f20dbc31)
   description: "cute chibi elf archer, about two heads tall with a big head and small body, long pointed elf ears clearly sticking out of the hair, long ash-blond hair, earth-brown hooded cloak with the hood down, longbow taller than the shoulders, quiver of arrows, leather bracers, no green clothing, cozy warm colours, friendly"
   → 엘프 귀가 두건 밖으로 또렷함. 큰 눈의 귀여운 얼굴. 두건은 올라갔고(문구와 다름) 활은 짧게 나옴
5. `chibi_heretic_v01_rotations.png` (2회): 2번과 같은 설정 (character d47d48fa-80c0-412e-9792-3c7d4490d4dd)
   description: "chibi heretic cultist enemy, about two heads tall with a big head and small hunched body, tattered dark ash-grey hooded robe, sickly grey skin with thin dark bruise-violet veins, small dim violet glowing eyes in the hood shadow, crude bone charm on a cord, rusty curved knife, grim and menacing, desaturated ash, bone and dark violet colours, no blue"
   → 잿빛 두건, 창백한 얼굴, 보라 눈·맥. 아군과 색 대비가 분명
6. `tiles_grass-corruption_v01.png` + `.json` (3~4회): `create_topdown_tileset`, `lower_description: "corrupted grey cracked earth with thin dark bruise-violet veins and dull olive mould patches, grim and lifeless"`, `upper_description: "cozy soft green meadow grass with tiny warm flowers, cute and lively"`, `transition_description: "grass edge withering into grey ash"`, `transition_size: 0.25`, `tile_size: 16`, `view: "low top-down"`, `outline: "lineless"`, `shading: "basic shading"`, `detail: "medium detail"` (tileset 289a074d-a6e9-4913-be35-d89b832b6a28)
   → 풀밭과 오염 땅의 대비는 분명. 풀이 형광 연두로 밋밋하고 꽃이 없음. 오염 땅은 보라가 면 전체에 퍼짐(북극성은 가는 맥)
7. 목업 (무료): `stage3_cozy_grim_mockup_v01.png` (3배). 왼쪽 풀밭에 팔라딘·아처, 오른쪽 오염 땅에 이단 둘. 아래 줄은 팔라딘 남·동·북·서(생성)와 동쪽을 좌우 반전한 서쪽. 반전하면 방패가 몸 뒤로 숨는다

## PixelLab 3차 시험 (2026-10-14, 20px 키·걷기·풀 색, 9회 사용)

2차의 남은 문제 세 가지를 사람이 승인한 약 9회로 시험. 잔액 15 → 6.

1. 20px 팔라딘 (2회)
   - 입력 준비 (무료): 2차 `chibi_paladin_v01_rotations.png`의 남쪽(그림 28x30)을 48x48 회색(220,220,220) 캔버스에 발 y=45로 놓고 10배(nearest)로 키움 → 480px
   - `image_to_pixelart` (1회): `output_width/height: 32`, `faithful: false`, `init_image_strength: 150`, `seed: 1` (job c701bd0f-7baf-4ca8-99c3-cb4f90667926) → `arttool.py cutout --tol 24` → `chibi_paladin_20px_v01_ref.png` (그림 18x20)
   - `create_character` (1회): `mode: "v3"`, 레퍼런스 = 위 그림, `n_directions: 4`, `view: "low top-down"` (character c6b46406-4be5-43d2-8231-cd30da8b2f9a) → `chibi_paladin_20px_v01_rotations.png` (남·동·북·서)
   - 결과: Tiny Farm 크기(키 20px)에서도 투구 눈구멍·금 테두리·방패가 읽힌다. 방패 위치는 방향마다 맞다. 30px보다 덩어리지고 동쪽은 뭉개짐
2. 걷기 skeleton-v3 (3회): 1번 캐릭터에 `template_animation_id: "walking-6-frames"`, `mode: "skeleton-v3"`, 남쪽만 (group 7173b7f6-d3a2-47e5-9b06-712d3836f878) → `chibi_paladin_20px_v01_walk_south_skeleton.png` (48x48 6프레임)
   - 결과: 방패·투구가 6프레임 모두 유지. 하지만 거의 움직이지 않는다. 첫 프레임과 다른 픽셀 수가 0·13·27·0·7·7 (2차 템플릿 걷기는 380~425). 걷기로 못 쓴다
3. 풀밭↔오염 타일 v02 (3~4회): 2차와 같은 설정에 `lower_description: "dead ash-grey cracked earth, mostly flat grey with only a few thin dark violet cracks, grim and lifeless"`, `upper_description: "cozy meadow grass in soft warm sage and olive greens with straw-yellow tufts and a few tiny cream and pink flowers, muted earthy colours, cute"` (tileset fe7bfb85-8339-4e1f-9492-e7755ab300f8) → `tiles_grass-corruption_v02.png` + `.json`
   - 결과: 풀은 차분한 올리브에 작은 크림·분홍 꽃으로 좋아짐. 오염 땅은 "대부분 회색"이라고 해도 면 전체가 연보라로 나옴
4. 목업 (무료): `stage3_cozy_grim_mockup_v02.png` (3배). 위: 20px 팔라딘 남·동·서·북, 아래: 2차 30px 팔라딘·아처(크기 비교), 오른쪽: 이단(30px). 아래 줄은 20px 팔라딘 남·동·북·서(생성)와 동쪽 반전

## PixelLab 4차 (2026-10-14, 30px 걷기 손질·오염 땅 색, 1.1회 사용)

사람이 키를 약 30px로 정하고(R20) 걷기와 오염 땅 색을 진행하라고 함. 잔액 6 → 4.

1. 남쪽 걷기 방패 복원 (무료): 2차 `chibi_paladin_v01_walk_south.png`(템플릿 걷기)에서 방패가 빠진 2·3번째 프레임(인덱스 1·2)에 1번째 프레임(인덱스 0)의 방패 픽셀을 복사. 영역은 32x32 프레임 좌표로 y=12는 x≥26, y=13~21은 x≥20, y=22~23은 x≥21, y=24~26은 x≥22 (프레임마다 123픽셀) → `chibi_paladin_v01_walk_south_fixed.png`
2. 동쪽 걷기 (1회): 2차 팔라딘(character 7adfefc5-c5c7-4b5b-a80c-f757d8df40b5)에 `template_animation_id: "walking-6-frames"`, 동쪽만, 같은 group 98d380ed-f3e1-43a4-9f76-844943d46699 → `chibi_paladin_v01_walk_east_west.png` (위 줄 동쪽 6프레임, 아래 줄은 좌우 반전한 서쪽). 다리가 교차하며 움직이고(프레임당 230~290픽셀 변화) 방패가 모든 프레임에 있다. 반전한 서쪽도 자연스럽다
3. 오염 땅 색 (0.1회): `reduce_colors`, 입력 `tiles_grass-corruption_v02.png`, `palette_image` = `palette_grass_threat_v01.png` (v02 풀 타일의 색 13개, 보라 기운 색은 뺌 + 북극성 위협 색 #1a1714 #2e2a26 #4a423a #6b5e4f #8c7b66 #3b1f4d #5e2d7a #6f8f3a #d8d2c0), `dithering: "none"` (job ddc99b3b-4c41-4706-9916-7f37dfe602f4) → `tiles_grass-corruption_v03.png` (타일 배치는 v02의 .json과 같다)
   - 결과: 오염 땅이 연보라에서 잿빛 갈색으로, 금은 어두운 보라 맥으로. 풀은 그대로. 두 잿빛 사이에 얼룩이 조금 생김
4. 목업 (무료): `stage3_cozy_grim_mockup_v03.png` (3배). v03 타일 위 30px 팔라딘·아처·이단, 오른쪽에 걷기 남(복원)·동·서(반전)

## PixelLab 5차 시험 (2026-10-14, 기본 몸 + 클래스 표식 레이어, 90회 사용)

R21·R22(외형은 꾸미기, 클래스는 표식 장비)를 시험. 슬라이스 4클래스의 표식(팔라딘 방패, 광부 곡괭이, 아처 큰 활, 성직자 후광)을 같은 기본 몸에 레이어로 겹친다. Tier 1(월 2,000회)로 올린 뒤 사람이 100회 상한을 승인. 잔액 2,000 → 1,910.
공통: PixelLab MCP, `view: "low top-down"`. 레이어 도구는 `tools/art/layers.py` (diff, segment, bow, halo).

1. 기본 몸 (4회): `create_character`, `mode: "v3"`(레퍼런스 없음), `size: 32`, `outline: "single color black outline"`, `detail: "medium detail"`, 같은 설정으로 2개
   description: "cute chibi young adventurer, about two heads tall with a big head and small body, short tousled brown hair, bare head, plain warm beige linen tunic with a simple brown belt, brown trousers, small brown boots, empty hands, no weapon, no hat, no cape, no backpack, cozy warm colours, friendly"
   - A (character 7b5aed6a-683a-474e-91b2-fa7caffe75a6) → `base_body_v01_rotations.png` (남·동·북·서). 채택. 키 31px, 띠는 어깨에 거는 끈으로 나옴
   - B (character 27043ce2-27fc-4aae-9533-6d2dc2cf137f) → `base_body_v01b_rotations.png`. 맨손이라고 했는데 등에 나무 몽둥이 같은 것이 붙음. 탈락
2. 동작 (6회): A에 템플릿 `walking-6-frames` 남·동·북 (group ee598de4-733c-4238-9004-9e1aabb36301) → `base_body_v01_walk.png` (줄: 남·동·북, 6프레임), `breathing-idle` 남·동·북 (group 42d1d45e-0ab9-4172-a6f6-3fb2d9013eb2) → `base_body_v01_idle.png` (4프레임)
   - 걷기는 키 28px(y 0~27)로 회전 그림(31px)보다 작다. idle은 발 y가 방향마다 26~29로 다르다. 동쪽 idle 눈에 초록 픽셀, 북쪽 idle 옆머리에 붉은 얼룩
   - 모든 프레임에서 머리 꼭대기가 y=0이다. 32 프레임 그대로면 모자 자리가 없다. 발을 y=31에 맞춰 다시 놓으면 걷기는 머리 위로 3~4px가 생긴다
3. 팔라딘 방패, `edit_image` (10회): 입력 16프레임(회전 남·동·북 + 걷기 남 6 + 걷기 동 6 + 걷기 북 1번), `seed: 5` (job 70a15f19-32c7-4ac8-9210-ba7e2994b599) → `sig_paladin_shield_v01_edit_raw.png` (입력 순서)
   description: "add a large plain steel kite shield with a thin warm gold rim, completely blank with no emblem and no marks, strapped to the character's left forearm. Keep the character's body, face, hair, clothes, colours and pose exactly the same; only add the shield."
   - 방패 모양은 좋다. 하지만 남·북은 몸 전체를 다시 그려 몸 픽셀의 22~38%만 원래와 같다(1~2px 이동 포함). 차이로 레이어를 뗄 수 없다
   - 동쪽은 몸이 거의 그대로다(RGB 차 합 60을 넘는 몸 픽셀 1개) → `layers.py diff --tol 60 --ymin 10`으로 깨끗하게 떼어짐
   - 남쪽 방패는 몸에 없는 색(쇠 회색)이라 `layers.py segment`로 떼어짐. 나무처럼 몸과 비슷한 색은 이 방법이 안 된다
4. `inpaint_image` (70회, 7장 × 10회): 템플릿 걷기 첫 프레임에 사각 마스크로 표식을 붙임. 모두 `seed: 5`. 마스크 밖은 그대로라 `layers.py diff --tol 40`으로 깨끗한 레이어가 나온다 (몸 픽셀은 하나도 바뀌지 않음)
   - 곡괭이 → `sig_miner_pickaxe_v01.png` (남·동·북)
     - 남 (job e855b8bf-db40-4adc-ac0d-13e7cb63cef2, 마스크 x19 y3 13×20): "the iron head of a pickaxe sticking up behind the character's left shoulder, its wooden handle going diagonally down behind the back, carried on the back with a strap"
     - 동 (job 5572f7f7-4bdc-4dd0-9181-d042a771780a, x1 y3 14×22): "a pickaxe carried on the character's back, seen from the side: wooden handle strapped diagonally across the back, the iron pickaxe head sticking up above the shoulder behind the head"
     - 북 (job d5ddeb16-ff57-4da7-8ffe-efe66353cfc6, x6 y4 22×22): "a pickaxe strapped diagonally across the character's back, seen from behind: wooden handle from the lower left hip up to the right shoulder, iron pickaxe head across the top above the right shoulder, leather strap"
   - 큰 활 → `sig_archer_bow_v01.png` (남·동·북)
     - 남 (job e19afc35-c9a5-4079-aea9-1aebe29ca6f0, x0 y1 12×26): "a large wooden longbow slung on the character's back, seen from the front: the tall curved wooden bow limb rises behind the shoulder above the head height and runs down beside the body to the hip, thin bowstring"
     - 동 (job e90032b8-4f1f-48c0-99e6-b15850f53df2, x0 y0 13×28): "a large wooden longbow carried on the character's back, seen from the side: a tall curved wooden bow standing upright behind the back, from above the head down to the knees, with a thin bowstring"
     - 북 (job c3066965-1ab5-4b31-9c72-903cd1334f00, x5 y2 24×25): "a large wooden longbow slung diagonally across the character's back, seen from behind: a long curved wooden bow from above the right shoulder down to the left hip, held by a leather strap"
   - 방패 북 (job 28a9e936-1f8d-44f6-8c45-080d626ac9d6, x2 y11 12×17): "a large plain steel kite shield with a thin warm gold rim strapped to the character's left arm, seen from behind: the back of the shield, no emblem"
   - `sig_paladin_shield_v01.png`: 1줄 남 걷기 6프레임(3번 segment), 2줄 동 걷기 6프레임(3번 diff), 3줄 북 1장(이 inpaint)
5. 손으로 그림 (무료): 활 `layers.py bow` → `sig_archer_bow_hand_v01.png` (inpaint와 비교용. 읽히지만 거칠다). 후광 `layers.py halo` → `sig_cleric_halo_v01.png` (12×5, 모든 방향에 한 장. 32 프레임 밖 머리 위에 띄우고 6프레임 중 3프레임 1px 올림)
6. 목업 (무료): 단단한 레이어(한 방향 한 장)는 프레임마다 몸통 줄(y 13~22)을 첫 프레임에 맞춰 찾은 위치에 붙였다(거의 0, 동쪽 4번째 프레임만 위로 1px). 남·동에서는 등 장비를 몸 뒤에, 북에서는 몸 앞에 그렸다. 서쪽은 동쪽 합성을 좌우 반전. 바닥은 `tiles_grass-corruption_v03.png`의 풀 타일
   - `stage3_signature_layers_v01.png`: 줄은 기본 몸·팔라딘·광부·아처·성직자, 칸은 남·동·서(반전)·북. 4배
   - `stage3_signature_lineup_v01.png`: 남쪽을 보는 넷을 1배·3배로
   - `stage3_signature_walk_v01.gif`: 넷의 걷기 6프레임, 남·동·서·북, 3배, 프레임당 120ms
   - 결과: 같은 외형이어도 넷이 구분된다. 1배에서도 방패(회색)와 후광(금색)은 확실하고, 곡괭이·활은 약하다. 동쪽 방패는 몸 앞뒤로 테두리만 보여 고리처럼 읽힌다. 단단한 레이어는 걸을 때 흔들리지 않는다(몸이 거의 위아래로 움직이지 않아 어색하지는 않음)

## PixelLab 6차 시험 (2026-10-15, 약초사 씨앗주머니 레이어, 30회 사용)

R23에서 약초사가 슬라이스 다섯 번째 클래스가 되어, 5차에서 빠진 허리 표식(씨앗주머니, R21)을 같은 방법으로 시험. 사람이 30회를 승인. 잔액 1,910 → 1,880.
공통: 5차 기본 몸(character 7b5aed6a-683a-474e-91b2-fa7caffe75a6)의 템플릿 걷기 첫 프레임에 `inpaint_image`, `seed: 5`, 사각 마스크 11×12. 색은 생활 쪽 녹색(brief §4 ○ R23)으로 했다.

1. `inpaint_image` (30회, 3장 × 10회) → `sig_herbalist_pouch_v01_raw.png` (남·동·북, inpaint 결과 그대로)
   - 남 (job 5234e97f-77b7-4406-a8a5-805b2dbb483f, 마스크 x2 y16): "a big round fresh leaf-green cloth seed pouch with a drawstring top tied with a cord and a tiny bright green sprout with two leaves poking out of its top, hanging from the belt at the character's right hip (left side of the image), bulging out beyond the side of the body, thin dark outline"
   - 동 (job 200898fa-6b88-4055-af1f-9e009f851974, 마스크 x6 y16): "a big round fresh leaf-green cloth seed pouch with a drawstring top tied with a cord and a tiny bright green sprout with two leaves poking out of its top, hanging from the belt on the character's hip, seen from the side, bulging out behind the hip, thin dark outline"
   - 북 (job 6285332a-fabf-42b6-9ecb-5fc19183852a, 마스크 x19 y16): "a big round fresh leaf-green cloth seed pouch with a drawstring top tied with a cord and a tiny bright green sprout with two leaves poking out of its top, hanging from the belt at the character's right hip (right side of the image), seen from behind, bulging out beyond the side of the body, thin dark outline"
   - 셋 다 마스크 밖 몸 픽셀은 그대로라 `layers.py diff --tol 40`으로 떼어짐 (남 25px, 동 33px, 북 48px)
   - 동·북은 둥근 주머니에 새싹까지 나왔다. 동쪽은 엉덩이 뒤로 2~4px 튀어나온다
   - 남은 폭 4px로 가늘고 손 자리를 덮었을 뿐 몸 밖으로 나오지 않았다. 탈락
2. `sig_herbalist_pouch_v01.png` (레이어, 남·동·북): 남 = 북 레이어 좌우 반전(앞에서 본 오른쪽 엉덩이), 동·북 = inpaint 차이. 셋 다 몸 앞에 그린다
3. 목업 (무료): 5차 목업과 같은 방법에 약초사 줄을 더함
   - `stage3_signature_layers_v02.png`: 줄은 기본 몸·팔라딘·광부·아처·성직자·약초사, 칸은 남·동·서(반전)·북. 4배
   - `stage3_signature_lineup_v02.png`: 다섯 클래스를 1배·3배로. 위 줄은 남, 아래 줄은 동
   - `stage3_signature_walk_v02.gif`: 다섯의 걷기 6프레임, 남·동·서·북, 3배, 프레임당 120ms
4. 결과
   - 3배에서는 엉덩이에 찬 초록 주머니로 읽히고, 걸어도 다섯이 구분된다. 화면 배율은 아직 정하지 않았다. 북극성 도트 재현(brief §5.0)처럼 480×270 화면을 1080p에 띄우면 4배라, 그 경우 3배가 실제 크기에 가깝다
   - 1배에서는 다섯 중 가장 약하다. 기본 몸과 거의 구분되지 않는다(곡괭이·활보다 약함). 주머니가 6~7px이고, 다리와 겹치는 낮은 자리이며, 풀밭 위에서 초록끼리 묻힌다
   - 색만 바꿔 봄 (무료, 파일 없음): 주머니를 녹슨 주황빛 빨강으로 바꾸고 새싹만 초록으로 두었다. 남쪽이 조금 나아졌지만 갈색 바지·신발과 섞여 1배에서는 여전히 약하다. 색보다 크기와 자리가 문제다

## PixelLab 7차 시험 (2026-10-15, 큰 씨앗주머니, 30회 사용)

6차 주머니가 1배에서 약해, 사람이 "크게 다시 그리기"(30회)를 승인. 잔액 1,880 → 1,850.
공통: 6차와 같은 몸·프레임·`seed: 5`. 마스크를 12~13×14로 키우고 위로 올렸다(y 14~27). 풀밭과 겹치지 않게 중간 톤 초록 대신 진한 초록에 밝은 하이라이트를 넣었다.

1. `inpaint_image` (30회, 3장 × 10회) → `sig_herbalist_pouch_v02_raw.png` (남·동·북)
   - 남 (job f5407536-51ca-4fcd-a0d1-d87cae7a4522, 마스크 x0 y14 12×14): "a large round deep-green cloth seed pouch, about as big as the character's torso, hanging from the belt at the character's right hip (left side of the image) and bulging far out to the side of the body, its top gathered with a drawstring cord, a small bright green two-leaf sprout poking out of the top, light green highlight on the round belly of the pouch, thin dark outline"
   - 동 (job c7dd640f-72fd-46d1-9c06-8d6d70bad782, 마스크 x3 y14 13×14): "a large round deep-green cloth seed pouch, about as big as the character's torso, hanging from the belt at the character's hip, seen from the side, bulging far out behind the hip and lower back, its top gathered with a drawstring cord, a small bright green two-leaf sprout poking out of the top, light green highlight on the round belly of the pouch, thin dark outline"
   - 북 (job 22fe70d7-e9c5-4395-8995-ce7c81e1d5e6, 마스크 x20 y14 12×14): "a large round deep-green cloth seed pouch, about as big as the character's torso, hanging from the belt at the character's right hip (right side of the image), seen from behind, bulging far out to the side of the body, its top gathered with a drawstring cord, a small bright green two-leaf sprout poking out of the top, light green highlight on the round belly of the pouch, thin dark outline"
   - `layers.py diff --tol 40`으로 떼어짐 (남 46px, 동 94px, 북 89px. 6차의 2~3배). 셋 다 허리띠에서 발 높이(y 27)까지 내려온다. 큰 주머니라 무게로 처진 모양이다
   - 동은 폭 10px의 둥근 공 모양으로 엉덩이 뒤에 크게 나온다. 북은 몸 옆으로 길고 매듭이 보인다. 남은 동보다 작지만(폭 6px) 둥글고 새싹이 있다
2. `sig_herbalist_pouch_v02.png` (레이어, 남·동·북 모두 inpaint 차이, 몸 앞에 그린다)
   - 남을 북 레이어 반전으로 바꾼 것도 비교했다(무료). 더 크지만 어둡고, 뒤에서 본 매듭이 앞모습에 보여 원래 남쪽을 골랐다
3. 목업 (무료, 6차와 같은 방법): `stage3_signature_layers_v03.png`, `stage3_signature_lineup_v03.png` (위 남, 아래 동), `stage3_signature_walk_v03.gif`
4. 결과
   - 1배: 동쪽은 확실히 보인다(풀밭 위 진한 초록 공). 남·북은 6차보다 낫고 곡괭이·활 정도로 약하게 보인다. 방패·후광만큼은 아니다
   - 3배: 세 방향 모두 씨앗주머니로 읽히고, 걸어도 흔들림 없이 붙어 있다
   - 허리 표식은 "몸통 절반 크기, 발 높이까지 처져도 됨"이어야 1배에서 보인다. 시프 쌍검·기술자 망치(2단계)도 이 크기를 기준으로 본다

## 발 맞춤 (2026-10-17, brief §5.6 ○ 발 맞춤, 무료)

5차 기본 몸 애니메이션의 발을 프레임 바닥(y=31)에 맞췄다. 도구는 `tools/art/layers.py pivot` (방향마다 모든 프레임을 같은 만큼 내려 가장 낮은 픽셀이 y=31에 오게 함, 방향 안의 움직임은 그대로). 생성 없음.

| 시트 | 남 | 동 | 북 | 머리 위 빈 줄 (남·동·북) |
|---|---:|---:|---:|---|
| `base_body_v02_walk.png` (← v01 걷기) | +4 | +3 | +4 | 4 · 3 · 4 |
| `base_body_v02_idle.png` (← v01 idle) | +5 | +2 | +3 | 5 · 3 · 3 |
| `base_body_v02_rotations.png` (← v01 회전, 4방향 한 줄) | +1 | +1 | +1 | 1~2 (회전은 키 30~31px라 게임에는 걷기·idle을 쓴다) |

- 결과는 v01을 픽셀 그대로 옮긴 것이다(걷기로 확인). idle·피격·사망·던지기는 뒤의 "손질"에서 몇 픽셀 고쳐 v01과 다르다
- `base_body_v02_pivot_check.png`: 걷기·idle 첫 프레임의 v01(위)과 v02(아래). 보라 = 머리 위 빈 줄(모자 자리), 빨간 선 = 발 줄 y=31. 6배
- idle 남쪽은 걷기 남쪽보다 1px 작아서(키 27px), idle과 걷기를 오갈 때 머리가 1px 움직인다. idle 남쪽 상의에는 걷기에 없는 어깨끈이 있다(5차에 적은 동쪽 눈 초록 픽셀, 북쪽 옆머리 얼룩과 같은 템플릿 차이)
- 표식 레이어(5~7차 `sig_*`)는 v01 걷기 첫 프레임에 그렸으므로 v02에서는 걷기와 같이 남 +4, 동 +3, 북 +4 옮긴다. 남·동·북이 칸으로 놓인 시트는 `layers.py pivot <시트> --out <새 시트> --axis col --shift 4,3,4`, 줄로 놓인 시트(`sig_paladin_shield_v01.png`)는 `--shift 4,3,4`. 레이어 파일은 그대로 두고 붙일 때 옮긴다
- `stage3_signature_y31_check.png`: v02 걷기 첫 프레임에 다섯 클래스 표식을 위 이동값으로 붙여 본 것(줄은 남·동·북, 4배). 모두 제자리에 붙는다. 후광은 머리 꼭대기 기준이라 따로 옮기지 않는다

## PixelLab 8차 시험 (2026-10-17, 슬라이스 몸 동작 1차, 10회 사용)

brief §5.6 ○ 슬라이스 몸 동작 11개 중 걷기·idle 다음 셋(템플릿)과 템플릿이 없는 동작 하나(v3)의 품질을 먼저 봤다. 사람이 10회를 승인. 잔액 1,850 → 1,840.
공통: 5차 기본 몸(character 7b5aed6a-683a-474e-91b2-fa7caffe75a6), `animate_character`. 동시 작업 칸이 8개라 9방향을 한 번에 못 넣어 던지기는 나눠 넣었다(같은 group으로 이어 붙임).

1. 템플릿 (방향당 1회, 9회). 원본은 `base_body_v01_<동작>.png`(줄 남·동·북), 발을 y=31로 옮긴 것은 `base_body_v02_<동작>.png` (`layers.py pivot`)
   - 피격 `taking-punch` 6프레임 (group 36553185-838f-4a60-b580-e8e94e6e2017) → `base_body_v0{1,2}_hurt.png`. 이동 남 +4, 동 +5, 북 +4
   - 사망 `falling-back-death` 7프레임 (group 8adaeff8-56fd-4715-a20d-bf7b460c84cd) → `base_body_v0{1,2}_death.png`. 이동 +3, +4, +5
   - 던지기 `throw-object` 7프레임 (group ae9e5f61-5fe5-4ef4-9663-b93dab5f877f) → `base_body_v0{1,2}_throw.png`. 이동 +4, +4, +3
   - 셋 다 동작이 읽힌다. 피격은 옆에서 뒤로 젖혀지고 앞에서는 주먹을 든 자세(펀치 맞기 템플릿이라 권투 자세가 섞임), 사망은 세 방향 모두 뒤로 넘어져 눕고, 던지기는 뒤로 젖혔다 던진다
   - 흠: 피격 남쪽 눈이 보라색으로 바뀜, 사망 남쪽 5번째 프레임에 노란 점, 던지기 동쪽 마지막 프레임은 다른 자세(정면에 가깝고 어두움). 손질 필요
   - 키는 걷기·idle과 비슷하다(27~29px)
2. 검 v3 (1회): `mode: "v3"`, 남쪽, `frame_count: 8` (group 7d037964-4237-4f1b-84f1-2e0750811c61) → `base_body_v01_sword_v3_south.png` (48×48 칸 9장, 첫 장은 기준 그림)
   - action_description: "slashing a short sword held in the right hand in one wide horizontal arc, then returning to a ready stance"
   - 칼(흰 날, 금빛 자루)을 그려 넣고 몸 앞을 가로질러 휘두른다. 몸은 거의 서 있고 팔만 움직여 베기가 약하게 읽힌다. 7번째 프레임에 떨어진 점 하나
   - 캔버스가 48×48로 커졌다(칼이 32 프레임 밖으로 나감). 몸은 키 31px로 템플릿 동작(27~29px)보다 3px 크다. v3는 회전 그림(31px)에서 시작하기 때문이다
3. `base_body_v02_anims.gif`: idle·걷기·피격·사망·던지기(남·동·북) + 검 v3(남)을 발 줄에 맞춰 나란히, 3배, 프레임당 130ms (42프레임 반복이라 idle·검은 반복 지점에서 끊긴다)
4. 다음에 볼 것
   - v3 동작은 `custom_start_frame_base64`에 걷기·idle 첫 프레임을 넣어 시작하면 템플릿 동작과 키가 맞을 것이다 (같은 값, 방향당 1회)
   - 무기가 32 프레임 밖으로 나간다. brief §5.6 "도구와 표식 장비는 레이어로 얹는다"대로라면 몸 동작은 32 안에 두고 무기는 따로 그린 스프라이트로 얹어야 한다. v3로 무기를 든 채 뽑은 뒤 무기 색(쇠·금)만 `layers.py segment`로 떼어내는 방법을 시험할 수 있다

## PixelLab 9차 시험 (2026-10-17, v3 시작 그림 바꾸기, 2회 사용)

8차 v3 검이 회전 그림(31px)에서 시작해 템플릿 동작(27~29px)보다 컸다. 시작 그림만 걷기 첫 프레임(v01, 32×32)으로 바꾸고, 설명·프레임 수는 8차와 같게 했다. 사람이 2회를 승인. 잔액 1,840 → 1,838.
공통: `animate_character`, `mode: "v3"`, `frame_count: 8`, `custom_start_frame_base64` = `base_body_v01_walk.png`의 해당 방향 첫 프레임, action_description은 8차와 같음("slashing a short sword held in the right hand in one wide horizontal arc, then returning to a ready stance")

1. 남 (group 1b775ea5-5ab0-4265-9614-47e0dad33a66) → `base_body_v01_sword_v3_start_south.png` (40×48 칸 9장)
   - 키 26~28px로 템플릿 동작과 맞는다
   - 칼을 들어 올렸다가 몸 앞으로 내려 벤다. 8차보다 베기가 잘 읽힌다
   - 흠: 눈 둘레에 붉은 얼룩, 4번째 프레임에서 칼날이 얼굴을 가림
2. 동 (group e08866b5-88dc-4a54-b239-a1e154ba4478) → `base_body_v01_sword_v3_start_east.png` (48×68 칸 9장)
   - 키 28~29px로 맞는다
   - 앞 세 프레임은 거의 안 움직이고, 칼을 낮게 앞으로 내미는 정도라 베기가 약하다
   - 흠: 상의가 베이지에서 주황으로 바뀜(3~7번째), 입가에 붉은 점, 7번째 프레임에 멀리 떨어진 점 둘
3. `base_body_sword_v3_compare.png`: 8차(회전 그림 시작)와 9차 남·동을 발 줄(빨강)에 맞춰 나란히. 보라 선은 키 28px. 8차만 선 위로 나온다. 4배
4. 무기 떼어내기 (무료): `layers.py segment`로 칼만 색으로 떼어 보았다. 8차는 `--thr 20`이면 칼날 대부분이 떨어지지만 몸에 칼 외곽선이 몇 px씩 남았다. 9차는 v3가 몸 색도 새로 칠해(붉은 얼룩, 흰 하이라이트) 몸 픽셀이 같이 딸려 오고, 흰 칼날이 상의 하이라이트와 비슷해 칼이 덜 떨어졌다. AI 공격 동작에서 무기 레이어를 색으로 떼는 방법은 쓸 수 없다
5. 정리
   - v3는 시작 그림을 걷기 첫 프레임으로 주면 키가 맞는다. 값은 같다(방향당 1회, 방향마다 따로 호출)
   - v3 결과는 방향마다 품질 차이가 크고 색이 바뀐다. 다시 뽑기를 셈에 넣어야 한다

## PixelLab 10차 (2026-10-17, 슬라이스 도구·공격 동작, 30회 사용)

사람이 "무기를 동작에 그려 넣기"(슬라이스 한정, 9차 뒤 선택)와 30회를 승인. 잔액 1,838 → 1,808. 첫 판 20회 + 다시 뽑기 10회.
공통: `animate_character`, `mode: "v3"`, 방향마다 따로 호출, `custom_start_frame_base64` = `base_body_v01_walk.png`의 해당 방향 첫 프레임(9차와 같음). 설명이 같은 요청은 새로 뽑지 않고 기존 결과를 돌려준다(값도 안 받음). 다시 뽑으려면 설명을 바꿔야 한다.

결과 시트: `base_body_v02_<동작>.png`. 줄은 남·동·북, 64×64 칸. 칸 좌표는 v02 32 프레임(발 y=31)을 (16, 16)에 둔 것과 같다(발 줄 y=47). 첫 칸은 시작 그림(걷기 첫 프레임)이다. v3 캔버스는 방향마다 32~40 × 48~56으로 달라서, 첫 프레임에서 시작 그림 위치를 찾아(모두 픽셀 단위로 일치) 맞췄다. 곡괭이가 바닥을 칠 때 발 아래로 나가 48칸에서는 잘려 64칸으로 했다.

| 동작 | 프레임 | 채택 (group) | description |
|---|---|---|---|
| 곡괭이 | 6 | 남 ab6990c3-5f18-4d1c-958c-9dc789bc00b4, 동 f5e21854-6dc1-4291-9600-9b941435ec80, 북 3865ca15-2b58-483c-90d7-4718e57a3a46 | "swinging an iron pickaxe with a T-shaped pointed head on a wooden handle: lifting it high over the head with both hands, then striking down hard at the ground in front, then lifting it back up" |
| 괭이 | 6 | 남 ffdb29d7-c06a-4c58-8803-6d0bd67e4ffd, 동 88d92134-e4bc-4aad-9ca0-0bd5f6fdb791 (b), 북 42f1f898-19de-4a98-a12e-8148a9946e51 (a) | a "raising a garden hoe with both hands and chopping it down into the soil in front to till the ground, then pulling it back", b "lifting a long-handled wooden garden hoe high with both hands and chopping its flat iron blade down into the soil in front, then pulling it back toward the body" |
| 낫 | 6 | 남 c0abc66f-996d-4676-aa4a-70c82e5f81a8, 동 863c88e5-c34e-4dbc-8b68-44781b53e844, 북 0f9093f6-738d-4818-8509-0c90846756e8 | "holding a small curved sickle in the right hand and sweeping it low in front in a quick cut, as if harvesting crops, then returning" |
| 물주기 | 8 | 남 a3ded5ec-f018-493f-bf56-006de3f50f7d, 동 32e0e448-6e3f-4ee1-8f49-c1718155dd82 (b), 북 ff022d30-0cfc-4eef-9ff9-42905c44d230 (a) | a "holding a small watering can in front with both hands and tilting it forward to pour water onto the ground, then tilting it back", b "holding a round metal watering can with a long spout out in front at chest height and tipping it so water sprinkles from the spout onto the ground in front, then tipping it back" |
| 활 | 8 | 남 4f0c1abf-0c65-4a13-b380-7859b28a188a (b), 동 a8ba5d50-ea15-48c2-a225-9169da46b7e6, 북 223da274-6404-4c9b-8a45-c7140503ed69 (a) | a "raising a wooden longbow in the left hand, drawing the string back with the right hand, aiming forward and releasing an arrow", b(남) "facing the viewer, holding a tall wooden longbow upright in front of the body with the left hand, pulling the string back toward the chest with the right hand, then releasing an arrow toward the viewer" |
| 마법 | 6 | 남 53f49573-c0a8-4ff9-b3a1-0189a0364d17, 동 703d2e11-26e2-42f5-b97f-e15c566ade72, 북 6aec12da-3495-4478-b0fb-c1bf4bf8eb2e | "raising both open hands forward and casting a softly glowing golden healing light, then lowering the hands" |
| 검 | 8 | 남 1b775ea5-5ab0-4265-9614-47e0dad33a66 (9차), 동 ca06c79e-8981-4ec7-961e-904d12c7e7f0, 북 f4424b0c-5d04-4d07-aad8-a935718638df | 남·북 9차 설명, 동 "raising a short sword held in the right hand high and swinging it in a big fast slash down and forward, then returning to a ready stance" |

- 버린 판(그룹은 계정에 남아 있음): 곡괭이 a 남 9e09ef1e-10a3-438b-947a-c41ad54cf261·동 998a7913-9a19-431e-8c07-f9e88817bb3d·북 f3529e26-754e-4e04-85f3-a1c7157f0611 (곡괭이 머리가 초승달처럼 휘어 낫으로 보임), 괭이 a 남 46ac059c-82a2-46d4-8d38-0ad713315a7d·동 422f5ace-f8f2-47a1-930d-323562fffd5a (도구가 작고 동작이 약함), 괭이 b 북 09c4b2fd-2340-4158-aba7-10f3ee9deada·c 북 6c5a9c73-cec6-44b2-8c9e-27a5859e7271 (c: "seen from behind, lifting a long-handled garden hoe up over the head so its iron blade shows above the head, then chopping it down hard into the soil in front, then pulling it back". 둘 다 도구가 안 보이거나 다리 사이 막대로 보임), 물주기 a 남 2c3c6b69-1cc0-4f9f-929f-b628d101acc1·동 b31c0d4b-6528-463a-b911-e4aa679bd3da (물뿌리개 없이 허리에서 물줄기가 나옴), 활 a 남 21f0d1d4-ef28-4773-9fbe-3c94403d7f09 (활이 거의 안 보임), 검 동 e08866b5 (9차)
- 판정
  - 잘 읽힘: 곡괭이(남쪽은 T자 머리가 머리 위로 올라갔다 바닥을 침), 낫, 활 동·북, 마법(손에 금빛이 모임), 검
  - 약함: 괭이(남·동은 읽히지만 북은 흙만 튐), 물주기 동(물뿌리개가 몸 뒤에 있고 물은 앞에 떨어짐), 활 남(활을 든 모습은 보이나 당기는 동작이 작음)
  - 공통 흠: 마법 동쪽은 몸 전체가 주황빛으로 바뀜(빛 효과가 몸에 칠해짐), 프레임마다 눈 둘레 붉은 얼룩, 북·동 몇 장에서 몸이 정면 쪽으로 돈다. 키는 26~29px(곡괭이·괭이 휘두를 때 도구 포함 33px까지)
- `base_body_v02_actions.gif`: 일곱 동작 남·동·북을 발 줄에 맞춰 나란히, 2배, 프레임당 130ms (63프레임 반복)

## 손질 (2026-10-17, 생성 없음, 무료)

슬라이스 몸 동작 시트의 작은 흠을 손으로 고쳤다. 같은 파일(`base_body_v02_<동작>.png`)을 고쳐 썼고, 고치기 전 판은 git 기록(커밋 c9fd913)에 있다. 방법은 Python 픽셀 편집(색 바꾸기, 이웃 색 채우기, 프레임 복사)이다. 좌표는 각 칸 안의 좌표다.

| 시트 | 방향·프레임 | 흠 | 고침 |
|---|---|---|---|
| 피격 | 남 0~5 | 왼눈이 보라 | 기본 몸 남쪽 눈 색(짙은 갈적, 자줏빛 갈색). 0번 허리띠의 보라 점 1개는 이웃 색 |
| idle | 동 0~3 | 눈이 초록, 2번에 진홍 점 | 걷기 동쪽 눈 색(흰 하이라이트, 짙은 갈색, 붉은 눈꺼풀) |
| idle | 북 0~3 | 10~11줄 옆머리 돌기에 외곽선이 없어 번져 보임 | 걷기 북쪽처럼 돌기 끝 픽셀을 외곽선 색으로 |
| 사망 | 남 4 | 목에 노란 점 2개 | 이웃 색 |
| 던지기 | 동 6 | 다른 각도에 몸이 어두움 | 0번(같은 선 자세) 복사 |
| 곡괭이 | 동 4 | 발 아래 떨어진 점 1개 (35, 47) | 지움 |
| 곡괭이 | 북 6 | 뒷머리에 회색 얼룩(곡괭이 날 자국) | 0번(시작 그림)의 머리 픽셀 |
| 낫 | 동 5 | 떨어진 점 1개 (40, 46) | 지움 |
| 괭이 | 남 3~6 | 흙이 핏빛(짙은 빨강) | 괭이 북쪽의 흙 갈색 3단 |
| 검 | 남 4~8 | 왼눈이 하늘색, 오른눈이 분홍 덩어리 | 짙은 눈 + 기본 몸의 눈꺼풀 자줏빛 |
| 마법 | 동 3·4 | 3번은 머리·몸 전체가 불빛 주황, 4번은 색이 바래고 얼굴 외곽선이 없음 | 몸은 5번으로. 3번은 손 앞의 빛 덩어리(턱 아래, x 36 이상의 밝은 픽셀)만 남김 |

- 남긴 것
  - 마법 남 1·2와 북 2~5는 몸 전체가 금빛으로 밝아진다. 고르게 금빛이라 시전 빛으로 보고 두었다. 동쪽은 손 앞 빛 덩어리라 방향마다 표현이 다르다
  - 눈가 붉은 기: 기본 몸도 눈 위 자줏빛 픽셀과 붉은 볼이 있으므로, 기본 몸에 없는 색(하늘색, 분홍 덩어리, 보라, 초록)만 고쳤다
  - idle 남쪽 어깨끈(걷기에는 없음), 몸이 정면 쪽으로 도는 프레임(검 동 3~8 등), 약한 셋(괭이 북, 물주기 동, 활 남)은 손질로 안 되고 다시 뽑아야 한다
- `base_body_v02_cleanup_check.png`: 고친 곳 열두 군데의 전(위)·후(아래), 6배. 미리보기 `base_body_v02_anims.gif`와 `base_body_v02_actions.gif`는 고친 시트로 다시 만들었다

## PixelLab 11차 (2026-10-17, 약한 셋 다시 뽑기, 6회 사용)

10차에서 약했던 괭이 북, 물주기 동, 활 남을 다시 뽑았다. 사람이 3~6회를 승인. 잔액 1,808 → 1,802.
공통: 10차와 같음(`animate_character`, `mode: "v3"`, 방향마다 따로, `custom_start_frame_base64` = `base_body_v01_walk.png`의 해당 방향 첫 프레임). 첫 판 3회를 보고 남은 3회로 한 번씩 더 뽑았다.

| 동작 | 판 | group | description | 판정 |
|---|---|---|---|---|
| 괭이 북 | d | 09927905-36a9-4882-bbce-36f2dfebb020 | "seen from behind, swinging a long-handled garden hoe with a flat rectangular iron blade up over the right shoulder so the handle and blade stay visible to the right of the head, then chopping it down hard into the ground in front, then lifting it back" | 도구는 보이지만 주황 지팡이 같고 거의 안 움직임 |
| 괭이 북 | e (채택) | 320d0d4b-dd31-498c-bdf8-817442d7491f | "seen from behind, holding a wooden hoe with a grey iron blade off to the right side of the body, raising it high beside the right shoulder until the blade is above head height, then chopping it down to the ground on the right side, then raising it again" | 날을 머리 옆으로 들었다가 오른쪽 땅을 찍음. 3~5번에 위쪽 끝에도 흰 날이 남아 날이 둘로 보여서, 위쪽 날(흰색과 외곽선)만 손으로 지움 |
| 물주기 동 | c | bf404a19-8d0d-4866-963d-5d2f8b0baf13 | "facing right, holding a round metal watering can by its handle with both hands out in front of the chest on the facing side, the long spout pointing forward to the right, tilting it forward so water pours from the spout onto the ground ahead, then tilting it back" | 물은 앞으로 떨어지지만 물뿌리개가 안 보이고 손에서 물이 나옴 |
| 물주기 동 | d (채택) | 64d954e1-b708-451c-849f-70f5e1170f8f | "facing right, a grey metal watering can with a long spout held out in front of the body with both hands and clearly visible, tipping the can forward so a stream of water falls from the end of the spout onto the ground in front, then tipping it back upright; same clothes and colours throughout" | 회색 물뿌리개를 허리 앞에 들고 주둥이에서 물이 떨어짐. 1번 얼굴에 검은 덩어리가 있어 0번(시작 그림)으로 바꿈 |
| 활 남 | c | dde9b770-1acf-45ea-9a46-d24a073ea647 | "facing the viewer, raising a wooden longbow upright in front of the chest with the left hand and drawing the string far back with the right hand until the right elbow sticks out wide to the side, holding the aim for a moment, then releasing an arrow straight toward the viewer and lowering the bow" | 2번부터 상의가 붉은 갈색 조끼로 바뀜 |
| 활 남 | d (채택) | 727f9c42-cab6-47db-9b4a-bb3e5135e6cf | "facing the viewer, lifting a wooden bow upright in front of the body with the left hand, pulling the bowstring back with the right hand to the cheek so both arms spread wide apart, letting the arrow fly toward the viewer, then lowering the bow; same clothes and colours throughout" | 옷 색을 지키고 두 팔을 넓게 벌려 당김. 눈가 자줏빛은 기본 몸과 같은 정도라 둠 |

- 채택한 판은 10차와 같은 방법으로 64칸에 맞춰(`custom_start_frame` 위치 찾기, 모두 픽셀 단위로 일치) `base_body_v02_hoe.png` 북 줄, `base_body_v02_watering.png` 동 줄, `base_body_v02_bow.png` 남 줄을 바꿨다. 버린 판의 group은 계정에 남아 있다
- `base_body_v02_reroll11_compare.png`: 세 줄의 전(10차)·후(11차), 3배. `base_body_v02_actions.gif`를 다시 만들었다
- 요령: 뒷모습 도구는 "몸 오른쪽에 들고 어깨 옆으로 올린다"처럼 몸 밖에 두게 쓰면 보였다. 설명 끝에 "same clothes and colours throughout"을 붙인 두 판은 옷 색이 바뀌지 않았다(한 판씩이라 확실하지는 않다)

## 동작 중 표식 붙이기 시험 (2026-10-17, 생성 없음, 무료)

brief §5.6 ? 동작 중 다른 표식(R25)을 정하기 위해, 5~7차 표식 레이어를 동작 프레임에 그대로 붙여 보았다. 레이어는 걷기 v01 첫 프레임에 그린 것이고(`sig_paladin_shield_v01.png` 각 줄 첫 칸, `sig_miner_pickaxe_v01.png`, `sig_archer_bow_v01.png`, `sig_herbalist_pouch_v02.png`, `sig_cleric_halo_v01.png`), 동작 시트의 첫 칸(시작 그림 = 걷기 첫 프레임)과 위치가 같다.

- 위치: 프레임마다 시작 그림의 몸통 줄(v01 y 13~22)과 머리 줄(y 0~11)이 가장 많이 겹치는 이동을 찾았다(색이 맞는 픽셀 수가 가장 많은 곳, 몸통 ±4px, 머리 ±8px). 방패·곡괭이·활·씨앗주머니는 몸통 이동, 후광은 머리 이동을 따른다. 처음에 색 차이 평균으로 찾았더니 도구에 가리거나 빛에 물든 프레임에서 몸통이 8px씩 튀어서, 맞는 픽셀 수로 바꿨다
- 순서: 5차 목업과 같다(곡괭이·활은 남·동에서 몸 뒤, 북에서 몸 앞. 방패·주머니·후광은 앞). 광부의 곡괭이 동작과 아처의 활 동작에서는 등 표식을 숨긴다(손에 든 도구가 그 표식이다)
- `stage3_signature_actions_v01_{south,east,north}.gif`: 줄은 팔라딘·광부·아처·성직자·약초사, 칸은 괭이·물주기·낫·피격·사망·자기 동작(검·곡괭이·활·마법·던지기), 2배, 프레임당 130ms (56프레임 반복이라 6프레임 동작은 반복 지점에서 끊긴다)
- 결과
  - 서 있는 동작(괭이·물주기·낫·검·활·마법·던지기)은 다섯 표식 모두 따라 움직이며 제자리에 붙는다. 후광은 머리를 따라가고, 주머니는 엉덩이에 붙어 있다
  - 피격 동쪽처럼 몸이 뒤로 크게 젖혀지는 프레임에서는 등 뒤에 그린 곡괭이가 몸에 가려 잠깐 사라진다
  - 사망은 몸이 눕는데 표식은 선 채로 남는다(방패가 서 있고 후광이 누운 몸 위에 뜬다). 이동만으로는 붙일 수 없다
  - 옆모습 방패는 걷기 때처럼 고리로 읽힌다(5차와 같음). 두 손 도구 동작에서 방패는 팔을 따라가지 않고 옆구리에 머문다

## PixelLab 12차 (2026-10-17, 검 동쪽 옆모습, 3회 사용)

10차 검 동(ca06c79e)은 3~8번에서 몸이 정면 쪽으로 돌았다(다른 동작의 동·북은 옆·뒷모습을 지킴). 사람이 1~3회를 승인. 잔액 1,802 → 1,799.
공통: 10차와 같음(`animate_character`, `mode: "v3"`, 동쪽, `frame_count: 8`, `custom_start_frame_base64` = `base_body_v01_walk.png` 동쪽 첫 프레임).

| 판 | group | 바꾼 것 | 판정 |
|---|---|---|---|
| c | fdad142c-6b70-45eb-a0e6-63fb3397fb6f | 설명을 "seen from the side facing right the whole time, raising a short sword held in the right hand high above the head, then swinging it in a big fast slash down and forward to the right, then returning to a ready stance; the body and face stay in side view, never turning toward the viewer; same clothes and colours throughout"로 | 1~4번은 옆모습, 5~8번에서 다시 정면 쪽으로 돎 |
| d | 95781d97-2790-49ea-b909-fcbf5fc3d7bb | c와 같은 설명 + `end_frame_base64` = 시작 그림 | 8장 모두 옆모습. 칼이 주황색이고 발치에서 낮게 휘둘러 칼로 잘 안 읽힘 |
| e (채택) | f43b4631-660a-4df1-9232-0f25cec67cb9 | d + 설명 "holding a short steel sword with a shiny grey blade in the right hand, raising it high above the head, then slashing it down and forward to the right at chest height, then returning to a ready stance; the body and face stay in side view, never turning toward the viewer; same clothes and colours throughout" | 8장 모두 옆모습. 회색 칼을 머리 뒤로 들었다가 앞으로 베고 돌아옴. 떨어진 점 없음 |

- e판을 10차와 같은 방법으로 64칸에 맞춰 `base_body_v02_sword.png` 동 줄을 바꿨다. 전후 비교 `base_body_v02_reroll12_compare.png`(3배), `base_body_v02_actions.gif` 다시 만듦
- 요령: v3에서 몸이 정면으로 도는 것은 설명("never turning toward the viewer")만으로는 막히지 않았고, `end_frame_base64`에 시작 그림을 넣어 시작·끝을 같은 옆모습으로 묶자 막혔다. 값은 같다(방향당 1회). 대신 끝이 시작 자세로 돌아오므로 동작이 제자리로 돌아오는 동작에만 쓴다

## PixelLab 13차 (2026-10-22, 이단 적 스프라이트, 18회 사용)

슬라이스 적 1종(game-concept §12 M4 "이단 적 1종(근접)": 쫓아와 근접 공격, 제단 빛 밖·오염 지대·던전에 나옴)을 기본 몸과 같은 배치의 시트로 만들었다. 사람이 이 일 전체에 25회를 승인. 잔액 1,727 → 1,709 (18회), 7회는 쓰지 않았다. 같은 시각에 돈 다른 작업은 PixelLab를 쓰지 않아 잔액 차이가 모두 이 일의 값이다. 생성 호출마다 앞뒤로 `get_balance`를 불러 값을 확인했다(아래 표의 잔액). 힉스필드는 쓰지 않았고, 생성 도구에 넣은 그림은 이 캐릭터의 걷기 첫 프레임(우리 그림)뿐이다.
공통: 2차의 이단(character d47d48fa-80c0-412e-9792-3c7d4490d4dd, 이름 chibi_heretic_v3_v01, v3 size 32, 8방향, 애니메이션 없음)을 그대로 썼다(만들기 0회). 회전 남·동·북을 8배로 보고 방향(정면·오른쪽 옆·뒤)과 실루엣이 맞아 새 캐릭터는 만들지 않았다. 회전을 다시 받아 보니 `chibi_heretic_v01_rotations.png`와 픽셀까지 같아(다른 픽셀 0) 새 raw 파일은 두지 않았다. `animate_character`, 남·동·북만 (서 = 동 반전, R19).

1. 템플릿 (방향당 1회, 12회). 원본은 `heretic_v01_<동작>.png` (줄 남·동·북, 32칸)

| 동작 | 템플릿 (기본 몸과 같음) | 값 (잔액) | group | animation id 남 · 동 · 북 | job 남 · 동 · 북 |
|---|---|---|---|---|---|
| 걷기 | `walking-6-frames` 6장 | 3 (1,727 → 1,724) | df8d3edf-81bd-498c-8341-fe847a78e283 | 6f510734-dbb5-4d0d-98ec-77cf8b2acfc6 · 10a4ed1e-7ba3-4b97-b037-187e32011a16 · b72dcd3a-cebd-4f55-8602-4a330923d309 | c5b6187c-0090-4058-820c-e0a383c0c502 · 1c4d1c2d-b680-4bf8-8b09-20a222c1b774 · 7c9871c8-9cf1-4ee5-bafa-bc5eed9e8fef |
| idle | `breathing-idle` 4장 | 3 (→ 1,721) | c69e3dd0-f195-4199-9ce3-81b5f05bfbc4 | 4093619d-2ff2-43d2-9467-de8595ea76b8 · a9cce6d1-3a6e-4b2b-9be5-eb4331e366cc · fc912379-d93d-40a7-8bea-231ebaf4138c | 7e73a575-cb02-48d8-9af5-c287285a0aab · 2e549362-83c4-4b1e-aa00-7b4126ed5b7f · fab7b1f7-8089-4a34-8ddd-c14707f1c3fa |
| 피격 | `taking-punch` 6장 | 3 (→ 1,718) | 6f8cf781-451b-4811-8795-b9d5125b2d74 | 694bb9a0-6979-419b-8cfa-4e355efa5c3e · ad6a3dc2-18e9-4066-97fe-0606a0d83ce4 · 5c058738-0852-48aa-b35a-b29e0032e908 | e11e8f14-6026-43e2-96b6-05e493fa7b58 · a3907b4e-1f1f-48b8-b68c-9bd393e5aa08 · 620d546c-9135-4b04-87f8-b4ffbaa4f7b9 |
| 사망 | `falling-back-death` 7장 | 3 (→ 1,715) | 9cae5339-eaac-467f-8a00-b0165f01c5ea | ab9f1c94-a1fe-4743-b5bf-8a13e4d92b5d · 92c42158-a746-4c01-ab9f-169a1a93c3ef · e39d63f7-f442-4daf-9072-262ca1c24d30 | 76379a21-d8d7-46fe-bea9-4f6e1d196f52 · e0f86cc2-811b-4f50-bc93-3c661ecfcd9b · 815b36e2-8aa7-4611-a39b-3a44e8d35eda |

   - `animation_name`은 heretic_walk, heretic_idle, heretic_hurt, heretic_death. `ai_freedom` 기본값 0
   - 넷 다 키 27~28px(원본, 발 맞춤 전)로 기본 몸 템플릿 동작과 같다. 회전 그림(32px, 칸을 꽉 채움)보다 작다
   - 걷기: 동작이 읽힌다. 남쪽은 칼이 6장 중 2번(오른손, 아래로 늘어짐)과 4번(왼손, 옆으로 뻗음)에만 나와 깜빡인다(2·4차 방패와 같은 템플릿 흠). 동쪽 손의 칼은 주황 덩어리로 나옴. 끈이 빨강
   - idle: 동·북은 굽은 칼이 잘 보인다. 남쪽은 칼이 없다. 북쪽 두건 뒤에 분홍 점(눈빛)이 찍힘
   - 피격: 남은 칼을 내밀고 뒤로 젖힘(칼이 짧은 검처럼 길게 그려짐), 동은 뒤로 꺾임, 북은 칼이 2번에만 보인다
   - 사망: 세 방향 모두 뒤로 넘어져 6번에서 눕는다. 북쪽 두건 뒤에 보라 점(눈빛)이 프레임마다 찍힘
   - 모든 템플릿 프레임에서 머리 꼭대기가 원본 캔버스 y=0에 닿아, 두건 윗줄 외곽선과 회전 그림의 뾰족한 두건 끝이 잘려 있다

2. 공격 v3 (방향당 1회, 6회). `mode: "v3"`, `frame_count: 8`, `custom_start_frame_base64` = `heretic_v01_walk.png`의 그 방향 첫 프레임 (9차 방식, 키를 걷기에 맞춤), `keep_first_frame` 기본값(첫 장 = 시작 그림, 9장 저장). 동·북은 `end_frame_base64`도 시작 그림 (12차, 옆·뒷모습을 지킴). 남은 정면이라 끝 그림을 넣지 않았다. 원본은 `heretic_v01_attack_<판>_<방향>.png` (9장 가로 줄, 캔버스는 방향마다 다름). 여섯 판 모두 첫 장이 시작 그림과 픽셀까지 같다

| 판 | 방향 | 값 (잔액) | job | animation | 캔버스 | 판정 |
|---|---|---|---|---|---|---|
| a | 남 | 1 (1,715 → 1,714) | 0f9ee315-4e53-467e-bff9-8d385940434f | e756a4c1-6d10-4c35-a82b-c891e95fa97d | 40×48 | 머리 옆으로 들었다 몸 앞으로 내려 벤다. 칼이 연어색이고 가늘며 4~5번에서 거의 안 보임. 7~8번 발밑에 핏방울 점. 버림 |
| a | 동 | 1 (→ 1,713) | c414b77d-7a8e-4f5e-9fe0-91d890d94c0f | fc2c5d23-e80d-4744-a722-569aa473bc85 | 40×44 | 옆모습은 지킴(끝 그림). 칼은 1~2·6~7번에만 보이고 3~5번은 빈손에 몸통이 정면 쪽으로 조금 돎. 베기가 약함. 버림 |
| a | 북 | 1 (→ 1,712) | c99d8433-f2fc-44a1-a8b5-45a044fb4826 | 718b590b-1fae-4583-a167-1249f0021323 | 32×52 | 뒷모습은 지킴. 칼이 작은 녹빛 조각이고 어깨 위로 올라온 것은 4번 한 장. 버림 |
| b | 동 | 1 (→ 1,711) | 9ba1729e-5c7e-4729-9455-cb655fc46ff1 | 9c352b6f-72f7-4690-bd62-84dd2e6e6ab4 | 40×44 | 채택. 회색 굽은 칼날이 1~7번 모두 보임. 앞으로 베고(2) 허리 뒤로 당겼다(4~5) 다시 앞으로(6) 들어 올린 뒤(7) 돌아옴. 옆모습 유지 |
| b | 북 | 1 (→ 1,710) | 20e894ec-0772-4e5a-851b-4a8a947747e4 | 1f885a5d-3276-4819-822d-9cf0a6e28e2b | 40×48 | 채택. 흰 초승달 칼날을 왼어깨 위로 들었다(2~4) 오른쪽 아래로 내려 벰(5~7). 뒷모습 유지 |
| b | 남 | 1 (→ 1,709) | c3442ff5-6a45-4e94-87b8-7a0d82088033 | ebffe988-4b13-4ce3-8b32-8c50545498d5 | 40×48 | 채택. 큰 굽은 칼날을 머리 옆으로 들었다(1~2) 얼굴 앞을 가로질러(3~4) 오른쪽 아래로 벰(5~8). 6~7번 눈이 외곽선 색으로 꺼짐(손질) |

   - group: a판 b43d1665-2289-43d7-85a2-a7ecb39a79a2 (`animation_name: "heretic_attack"`), b판 6e3771c5-2b55-4c52-b9db-ae5df04f7179 (`"heretic_attack_b"`, 동 먼저 새 group, 북·남은 `animation_group_id`로 이어 붙임). 버린 a판도 계정과 raw 파일에 남아 있다
   - 응답의 canvas(생성 크기)는 남 32×48, 동 36×44, 북 32×48이었고 받은 프레임은 위 표 크기다(움직임에 맞춰 다시 잰다). 값은 모두 방향당 1회
   - action_description
     - a 남: "facing the viewer, hunched, holding a short rusty curved knife in the right hand, raising it up beside the head and then slashing it fast down and across in front of the body toward the viewer, then pulling back into a hunched ready stance; same clothes and colours throughout"
     - a 동: "seen from the side facing right the whole time, hunched, holding a short rusty curved knife in the right hand, drawing it back then lunging forward and slashing it down and forward to the right at chest height, then returning to a hunched ready stance; the body and face stay in side view, never turning toward the viewer; same clothes and colours throughout"
     - a 북: "seen from behind the whole time, hunched, holding a short rusty curved knife in the right hand off to the right side of the body, raising it beside the right shoulder until the blade shows above the shoulder, then slashing it down and forward, then returning to a hunched ready stance; the back stays toward the viewer, never turning around; same clothes and colours throughout"
     - b 동: "seen from the side facing right the whole time, hunched, holding a short curved knife with a grey iron blade in the right hand, pulling it back behind the hip, then lunging forward and slashing it in a big fast arc down and forward to the right at chest height, the blade clearly visible in every frame, then returning to a hunched ready stance; the body and face stay in side view, never turning toward the viewer; same clothes and colours throughout"
     - b 북: "seen from behind the whole time, hunched, holding a short curved knife with a grey iron blade in the right hand out to the right side of the body, raising it high beside the right shoulder so the curved blade sticks out above and to the right of the hood, then slashing it down hard to the lower right, the blade clearly visible outside the body in every frame, then returning to a hunched ready stance; the back stays toward the viewer, never turning around; same clothes and colours throughout"
     - b 남: "facing the viewer, hunched, holding a short curved knife with a grey iron blade in the right hand on the left side of the image, raising it high beside the head, then slashing it fast down and across the front of the body toward the viewer in a wide arc, the curved blade clearly visible outside the body in every frame, then pulling back into a hunched ready stance; same clothes and colours throughout"
   - 요령: "rusty curved knife"는 연어색·녹빛의 작은 칼로 나와 잘 안 보였고, "a grey iron blade ... clearly visible (outside the body) in every frame"으로 바꾸자 세 방향 모두 칼날이 크고 또렷해졌다(10차 "도구 모양을 구체적으로"와 같은 방향). 녹은 손질에서 끈·칼 녹 색으로 남겼다. "same clothes and colours throughout"을 붙인 여섯 판 모두 옷 색이 바뀌지 않았다

3. 손질 (무료, `uv run -q --python 3.14.6 --script tools/art/heretic.py`, 고정 버전은 `tools/art/heretic.py.lock`. 다시 돌리면 같은 파일. `--python 3.14.6`이 없으면 SSH·샌드박스 셸에서 uv가 3.14 바로가기를 못 읽을 수 있다(os error 448)). `reduce_colors`는 1번 0.1회라 쓰지 않고 팔레트를 스크립트로 맞췄다. 아래 3~5는 첫 손질의 기록이고, 검토 뒤 고친 것은 "검토 뒤 고침"에 있다
   - 색: 원본 157색(외곽선 #000000, 푸른 회색 두건 #676e76 계열, 자줏빛 회색 옷, 연보라 피부, 보라 눈, 빨강·주황·연어색 끈과 칼)을 묶음별로 나눠, 위협 쪽 팔레트 23색의 같은 묶음 사다리에서 밝기(L*)가 가장 가까운 색으로 옮겼다
     - 외곽선 #1a1714
     - 잿빛 #2f2b29 #46413e #5d5854 #77716c #928c86 #b0aaa3 (두건. 파란 기운 없앰)
     - 멍든 자줏빛 회색 #2a2027 #3a2c37 #4d3d49 #61515d (옷. R ≥ B)
     - 창백한 피부 #7f7580 #a69da6 #ccc5c9
     - 보라 #3b1f4d #5e2d7a #8a5fb0 #b493cf (맥·눈. brief §4 타락 줄 + 흐린 눈빛)
     - 녹 #4a1c16 #7a2f20 #a3492c (끈·칼 녹)
     - 뼈 #a39c8c #d8d2c0 (부적·칼날)
     - 시트마다 16~20색. 어두운 색(R+G+B < 200) 중 B > R+5는 맥의 보라 #3b1f4d 하나뿐이고 회색에는 없다. 기본 몸의 갈색·베이지는 쓰지 않는다
   - 외곽선: 템플릿 프레임은 두건 윗줄 외곽선이 잘려 실루엣 가장자리의 22~23%가 어두운 색이 아니었다(기본 몸 3~7%). 발 맞춤 뒤 칸 좌표에서 가장자리 픽셀이 어두우면(L* < 30) 그 자리를, 밝으면 바깥에 1px #1a1714를 더했다. 칸 경계와 발 줄 아래로는 더하지 않고 그 자리를 외곽선으로 바꿔 발 줄을 지킨다. 결과는 모든 시트에서 가장자리 100%가 외곽선 색이고, 두건 위에 1px가 붙어 키가 1px 늘었다
   - 떨어진 점: 3px 이하 덩어리를 지움 (a판 공격 남 7~8번 핏방울. 채택한 판에는 없음)
   - 북쪽 두건 뒤 눈빛: 템플릿(걷기·idle·사망)의 뒷모습에서 두건(위쪽 60%) 안 4px 이하 보라·피부색 점을 이웃의 가장 흔한 색으로 (14장, 1~4px씩). 공격 북쪽은 손을 머리 위로 들어 하지 않았다
   - 걷기 남쪽 칼 깜빡임: 2번(28px)과 4번(11px)에서 칼을 지우고 손 끝을 외곽선으로 닫았다(1px, 5px). idle 남쪽처럼 남쪽 걷기에는 칼이 없다
   - 공격 남쪽(b) 6·7번: 얼굴이 5번과 같고 한 줄 아래라, 5번의 보라 눈 7px를 한 줄 내려 덮었다
   - 발 맞춤: 32칸 동작은 방향마다 가장 낮은 픽셀을 y=31로 (`layers.py pivot`과 같음). 이동 남·동·북: 걷기 +4 +3 +4, idle +5 +3 +4, 피격 +4 +4 +4, 사망 +4 +4 +4, 회전 0. 공격은 걷기 값으로, v3 캔버스 속 시작 그림 위치(남 (4, 8), 동 (4, 6), 북 (4, 8))를 찾아 64칸 (16, 16 + 걷기 이동)에 맞췄다 (10차 방식). 첫 열은 손질한 걷기 첫 프레임이다(북쪽만 두건 점 3px가 달라 걷기 쪽으로 맞춤)

4. 결과 파일 (모두 `base_body_v02`와 같은 배치. 서쪽은 동쪽 줄을 좌우 반전해 쓴다)
   - `heretic_v02_walk.png` 192×96 (6열), `heretic_v02_idle.png` 128×96 (4열), `heretic_v02_hurt.png` 192×96 (6열), `heretic_v02_death.png` 224×96 (7열): 32칸, 줄 남·동·북, 발 y=31
   - `heretic_v02_attack.png` 576×192: 64칸 9열(첫 열 = 시작 그림, 재생은 1열부터), 줄 남·동·북, 32 프레임을 (16, 16)에 둔 좌표, 발 줄 y=47. 기본 몸 검(`base_body_v02_sword.png`)과 같은 크기·프레임 수다. 칼끝은 발 줄 아래로 최대 4px(북 6번 y=51) 나간다
   - `heretic_v02_rotations.png` 128×32: 남·동·북·서(서 = 동 반전). 키 32px로 칸을 채워 게임에는 걷기·idle을 쓴다(기본 몸 회전과 같음)
   - `heretic_v02_anims.gif`: 줄 남·동·북·서(반전), 칸 idle·걷기·공격·피격·사망, 64칸 기준 발 줄 맞춤, 3배, 프레임당 130ms, 56프레임 반복 (idle·공격·사망은 반복 지점이 맞고 걷기·피격은 끊긴다)
   - `heretic_v02_scale_check.png`: 위 1배, 아래 4배. 남·동·북마다 기본 몸 idle 첫 프레임(왼쪽)과 이단 idle 첫 프레임(오른쪽). 4배 쪽 빨간 선 = 발 줄, 파란 점 = 기본 몸 머리 꼭대기, 보라 점 = 이단 머리 꼭대기. 글자 없음
   - 키 (idle 첫 프레임, 발 y=31): 기본 몸 남 27 · 동 29 · 북 29px, 이단 남 28 · 동 29 · 북 29px. 폭은 이단이 두건과 칼 때문에 넓다(남 19px 대 17px, 북은 칼까지 24px 대 19px). 걷기 키는 이단 28~29px(기본 몸 28~29px). 같은 체형 틀이라 1배에서 크기 차이는 거의 없고, 색(잿빛·보라 대 갈색·베이지)과 두건 실루엣으로 구분된다

5. 판정과 남은 흠
   - 다섯 동작 모두 남·동·북에서 동작이 읽힌다. 공격은 세 방향 모두 굽은 칼날이 크게 보이고 동·북은 옆·뒷모습을 지킨다. 색은 생활 쪽(기본 몸)과 확실히 다르다(scale_check)
   - 남은 흠
     - 템플릿이 두건 끝을 잘라, 걷기·idle·피격·사망·공격의 두건 윗부분이 회전 그림(뾰족한 끝)보다 평평하다. 외곽선은 닫았지만 모양은 되살리지 않았다
     - 남쪽 걷기·idle에는 칼이 없다(걷기는 깜빡여서 지움). 동·북 걷기·idle에만 칼이 보이고, 동쪽 걷기 손의 칼은 녹빛 덩어리로 작다
     - 피격 남쪽 칼이 짧은 검처럼 길고, 피격 북쪽은 칼이 2번에만 나온다
     - 공격 남(b) 칼날이 몸에 비해 크고(초승달 낫 크기) 3~4번에서 얼굴을 가린다(9차 검 남과 같은 흠). 6·7번 눈은 손으로 고친 것이다
     - 공격 북(b)은 왼어깨 위로 들었다가 오른쪽 아래로 베어, 대각선 한 번 베기지만 칼이 손을 바꾼 것처럼 보일 수 있다
     - 공격 동(b)은 앞으로 벤 뒤 허리 뒤로 당겼다 다시 앞으로 내밀어 두 번 휘두르는 것처럼 보인다
     - 몇 픽셀 손질(걷기 남 칼, 공격 남 눈)은 좌표를 적은 표라, 원본(raw)을 바꾸면 표를 다시 봐야 한다
   - 게임 쪽(game/)은 아직 적을 읽지 않는다. 시트 배치는 `RigData`의 32칸 걷기·idle(6·4장, 첫 열부터)과 64칸 동작(9열, `FIRST_COLUMN` 1, 몸 (16, 16))과 같다. 피격·사망은 기본 몸 시트처럼 32칸이다
   - 위 흠 중 여럿은 아래 "검토 뒤 고침"에서 고쳤다. 남은 흠은 그 절에 다시 정리했다

### 검토 뒤 고침 (2026-10-22, 생성 없음, 무료)

독립 검토의 지적 14건(모두 생성 없이 고칠 수 있다고 봄)을 픽셀로 다시 확인하고, 맞다고 본 것을 `tools/art/heretic.py`에서 고쳤다. 다시 뽑아야 한다는 지적이 없어 PixelLab은 쓰지 않았다(이 절 0회, `get_balance` 1,709 그대로, 사용 291). 13차 전체는 18회 / 승인 25회, 잔액 1,727 → 1,709.
실행: `uv run -q --python 3.14.6 --script tools/art/heretic.py` (또는 `uv run -q --python 3.14.6 --with pillow==11.3.0 --with numpy==2.3.3 python -I tools/art/heretic.py`). 두 명령 모두 결과 12개 파일을 바이트까지 같게 다시 만든다(해시로 확인). 고치기 전 판은 커밋 fe85e58에 있다.

| 검토 지적 | 확인 | 고침 |
|---|---|---|
| 동쪽 줄이 반전 축에서 2px 왼쪽이라 동↔서로 돌 때 3~4px 튐 | 맞음. 무게중심 걷기 동 x 13.9~14.2, 머리 13.2~13.5 (반전 축 15.5, 기본 몸 15.4~16.1) | 걷기·idle·공격·회전의 동쪽 줄을 +2 (`EAST_DX`). 공격은 시작 그림 열이 걷기 첫 프레임과 같게 같이 옮김. 걷기 동 무게중심 15.9~16.2, 머리 15.2~15.5(반전 때 1px 안팎, 기본 몸과 같은 자리), idle 동 15.3~16.2. idle → 피격 동 첫 프레임 튐 3.3 → 0.9px, 사망 동 4.0 → 1.6px |
| 칼이 동작·방향마다 나왔다 사라짐 | 맞음 | "칼은 공격에만"(검토의 a안). idle 동(큰 뼈빛 칼날, 프레임당 20~22px)·idle 북(오른손 아래 칼, 22~25px)·피격 남 0~5(짧은 검 길이 칼날, 21~33px)·피격 북 2(19px)를 상자째 지우고(`KNIFE`), 주먹에 남은 녹빛 자루는 이웃 색(idle 동, 걷기 동) 또는 피부(피격 남)로, 피격 동 다리 사이의 1px 뼈빛 칼날(5~8px)은 이웃 색으로(`BITS`). 걷기 남은 첫 손질에서 지웠다. 이제 칼날은 공격 1~7열에만 나와, 뼈빛 칼이 보이면 공격이 온다는 예고가 된다. 사망은 그대로 두었다(남은 흠) |
| 공격 동 예고가 짧고 두 번 휘두르는 것처럼 보임 | 맞음 (원본 2 앞으로 베기, 4~5 허리 뒤로 당김, 6 다시 찌르기) | 프레임 순서를 고름 (`ATTACK_ORDER`, 시트 열 0~8 = 원본 0, 1, 1, 1, 2, 2, 3, 7, 8): 칼 들어 올림 3장 → 앞으로 베기 2장 → 따라 내림 → 들어 돌아옴 → 시작 자세. 남·동·북 모두 "들어 올렸다 내려 벤다"가 됐다. 동·북 8열(끝 그림 = 시작 그림, 원본과 4·5px 차이)은 손질한 걷기 첫 프레임으로 바꿔(`END_SAME`) 공격이 끝나면 걷기·idle 자세로 정확히 돌아온다 |
| 오염 잿빛 땅·던전 바닥에서 몸 밝기가 땅과 같아 묻힘 | 맞음 (외곽선 뺀 채움 L* 38.8, 잿빛 땅 39.2) | 두건 잿빛 묶음은 원본 L*에 +9를 더해 사다리 색을 고름(`LIFT`, 팔레트 23색은 그대로. 대개 한 칸 밝은 색). 채움 L* 평균 idle 43.5, 걷기 44.9, 공격 46.7, 피격 45.3, 사망 47.0 (잿빛 땅 39.2, 던전 바닥 `tiles_dungeon_v02_var` 31.1). 속 어두운 선을 #2f2b29로 바꾸는 안은 하지 않았다(두건을 올린 것으로 목업에서 읽혀서) |
| 피격 남 3~5 두건 윗줄의 1px 빗살 | 맞음 (외곽선 단계가 잘린 윗줄의 밝은 픽셀 위에만 외곽선을 더함) | 외곽선 뒤 빗살 고르기(`fix_teeth`): 더한 외곽선 픽셀 중 좌우·위가 투명하고 아래 픽셀의 좌우가 외곽선인 1px 돌기를 떼고, 아래 픽셀을 외곽선으로. 모든 시트에 걸어 idle 5·피격 11·사망 5·공격 4곳. 두건 끝의 뾰족한 모양(idle 남 오른쪽 위, 동쪽 뒤끝)은 남았다 |
| 칸 왼쪽에서 잘려 곧은 벽 (사망 동 5·6, 피격 동 2) | 맞음 (원본이 x=0에 닿음) | 오른쪽으로 옮기고 잘린 줄을 둥글게 늘임 (`CUT_LEFT`). 사망 동 6(시체로 남는 프레임) +4, 줄마다 1·2·2·3·3·2·2·1px. 사망 동 5 +3, 1·2·1px(두건 뒤끝이 뾰족하게). 피격 동 2 +1, 가운데 줄 1px |
| 걷기 남 깜빡임 (3~5번 입의 녹 점, 오른손 자루 찌꺼기, 옷·신의 보라 점) | 맞음 | 입 상자의 녹 → 이웃 색, 오른손 상자의 녹 → 이웃 색·뼈 → 피부 (`BITS`). 그림 꼭대기에서 남 13줄·동 17줄 아래의 보라는 같은 밝기의 옷 색 (`violet_off_face`, 템플릿 네 동작의 남·동. 걷기 남 프레임당 1~8px, idle 남 3~6px, 사망 남 2~9px). 눈의 보라는 남는다 |
| 북쪽 두건 안의 외딴 외곽선 점(뒤통수의 구멍처럼 보임) | 맞음 (걷기 북 (21, 10) 등 모든 북쪽 프레임) | 그림 꼭대기에서 13줄 안에서 8방향 이웃이 모두 외곽선이 아닌 1px 외곽선 점을 이웃 색으로 (`fix_north_dot`). 대각선으로 이어진 두건 솔기(V자)와 가장자리 홈은 남는다. 북쪽 프레임마다 1~3px |
| 공격 칼 크기·손이 방향마다 다름 | 맞음 | 검토 판단대로 둠 (남은 흠) |
| 옆얼굴이 두건과 같은 회색 | 맞음 (옆얼굴의 밝은 회색이 잿빛 묶음으로 감) | 동쪽(공격 포함)에서 보라 눈에 닿은 밝은 잿빛(L* 55 이상, 그림 위쪽 절반)을 같은 밝기의 피부색으로 (`side_face`, 프레임당 1~9px). 남쪽처럼 눈 둘레가 연보라다 |
| 사망 북 서 있는 프레임이 발 줄 위 (0번 y=29) | 맞음 | 피격·사망은 첫 프레임(서 있는 자세)의 발을 y=31에 두고, 그러면 칸 밖으로 나가는 프레임만 그만큼 올림. 사망 북 이동 +4 → +6, 1번 −1, 6번(누운 몸) −2. 발 줄 31, 31, 30, 30, 29, 31, 31 (기본 몸 사망 북처럼 0번과 6번이 31). 사망 남·동과 피격은 첫 프레임이 이미 가장 낮아 그대로 |
| 걷기 남 발 줄이 프레임마다 30·31 | 맞음 (템플릿이 앞으로 내딛는 발을 1px 아래로 그림) | 고치지 않고 기록 (0번에 맞추면 1·2·4번이 칸 밖으로 나간다) |
| 다시 돌리는 명령이 uv 바로가기 오류(os error 448) | 이 기기 SSH 셸에서도 같음 | 스크립트 설명과 위 3의 명령에 `--python 3.14.6`을 넣음 |
| game/ 쪽 연결 메모 | 맞음 (이 브랜치의 흠은 아님) | game/은 고치지 않음. 아래 "M4에 넘길 것" |

- 결과 파일 (13차 4와 같은 크기·배치): `heretic_v02_{walk,idle,attack,hurt,death,rotations}.png`, `heretic_v02_anims.gif`, `heretic_v02_scale_check.png`. 시트마다 16~20색, 팔레트 23색 밖의 색 없음, 회색에 파란 기운 없음(어두운 색 중 B > R+5는 보라 #3b1f4d 하나), 실루엣 가장자리 100% 외곽선 색. 키는 그대로(idle 첫 프레임 남 28 · 동 29 · 북 29px, 기본 몸 27 · 29 · 29px)
- 목업 (4단계 판을 `stage4_mockup.py`·`stage4_fix6.py`의 같은 코드로 다시 그려 이단을 얹음. 바탕은 v06 저녁 판·v07 던전 판과 같다)
  - `heretic_v02_mockup.png` (3배) / `heretic_v02_mockup_1x.png`: 저녁 지상, 제단 빛 밖 오염 잿빛 땅(저녁 어둡게 하기 그대로). 이단 둘: 하나는 서쪽을 보고 공격 중(공격 동 4열 반전, 칼을 앞으로 뻗음, 발 (398, 170)), 하나는 남쪽으로 걷는 중(걷기 남 1번, (436, 128)). 아처(372, 168, 동쪽을 봄)가 바로 앞에 있어 크기와 색(생활 쪽 갈색·베이지 대 위협 쪽 잿빛·보라)을 나란히 본다
  - `heretic_v02_mockup_dungeon.png` (3배) / `heretic_v02_mockup_dungeon_1x.png`: 던전 방 바닥에서 약초사 쪽으로 서쪽을 보고 걷는 이단 (걷기 동 2번 반전, 방 판 좌표 (240, 246))
  - 판정: 두 판 모두 1배에서 이단이 바로 보인다. 잿빛 두건이 어두워진 잿빛 땅과 던전 바닥보다 밝고, 외곽선과 보라 눈으로 생활 쪽 캐릭터와 갈린다. 공격 중인 이단은 칼날이 몸 밖으로 나와 공격으로 읽힌다
- 공격이 맞는 순간 후보 (○, M4에서 사람이 정함): 남 3~4열(칼이 몸 앞을 가로지름), 동 4~5열(칼을 앞으로 뻗음), 북 5~6열(칼이 오른쪽 아래). 지금 동작 프레임 시간(`Config.ACTION_FRAME_TICKS` 6틱, 60틱/초 = 0.1초)이면 칼을 든 예고는 남 0.2초(1~2열), 동 0.3초(1~3열), 북 0.2초(2~3열)
- 남은 흠
  - 템플릿이 두건 끝을 잘라 두건 윗부분이 회전 그림보다 평평하다 (그대로)
  - 걷기 남 0·3·5번은 발이 y=30(1·2·4번은 앞발이 31)이고, 공격 남 1~5열은 걷기 0번에서 시작해 y=46(칸 줄 30)에 선다. idle 남(31)과 걷기·공격 남 사이에 1px 차이가 있다. 공격 북 5~7열 칼끝은 발 줄 아래 최대 4px(y=51). 프레임마다 1px을 옮길지는 M4에서 정한다
  - 사망은 칼이 손에서 떨어져 나가는 것처럼 몇 장에 보인다(남 1, 동 0~1, 북 1~3·5). "칼은 공격에만"의 예외로 두었다(검토 판단)
  - 걷기 동 손에 뼈빛 2~4px가 남아 작은 창백한 손으로 읽힌다(녹빛 자루는 지움). 피격 남 주먹은 칼을 지운 뒤 피부 1~2px가 있는 작은 덩어리다
  - 공격 남은 칼날이 크고(낫 크기) 3~4열에서 얼굴을 가린다. 공격 북은 왼어깨 위로 들어 4열에서 숨었다가 오른쪽 아래로 나와 칼이 손을 바꾼 것처럼 보일 수 있다. 공격 동은 고른 순서라 따라 내린 뒤 칼을 한 번 더 들어(7열) 시작 자세로 간다. 손질로는 더 고치기 어렵고, 원하면 방향당 1회로 다시 뽑을 수 있다(승인 25회 중 7회 남음)
  - 피격 동 2, 사망 동 5·6은 오른쪽으로 옮긴 프레임이라 앞뒤 프레임보다 1~4px 앞에 있다
  - 손으로 고친 곳은 모두 원본 좌표 표(`WALK_SOUTH_KNIFE`, `KNIFE`, `BITS`, `CUT_LEFT`, `ATTACK_SOUTH_EYES`)라 원본(raw)을 바꾸면 표를 다시 봐야 한다. `CUT_LEFT`의 줄 수가 맞지 않거나 프레임이 칸 밖으로 나가면 스크립트가 멈춘다
- M4에 넘길 것 (game/은 고치지 않았다)
  - 시트 배치는 `RigData`와 같다: 32칸 걷기·idle·피격·사망, 64칸 9열 공격(`FIRST_COLUMN` 1, 몸 (16, 16)), 발 32칸 y=31·64칸 y=47. 프레임 수 걷기 6, idle 4, 공격 8, 피격 6, 사망 7. 칸 32, 32, 64, 32, 32. 첫 열 0, 0, 1, 0, 0
  - `RigData`는 지금 기본 몸 시트만 읽는다. 적은 자기 시트 표를 두거나 `RigData`가 몸 묶음을 받게 해야 한다. 이단은 레이어(표식)가 없어 앵커(`RigAnchors`·`RigMeasure`)와 v01 → v02 `SHIFT` 표를 쓰지 않는다
  - 서쪽은 플레이어처럼 동쪽 줄을 좌우 반전(`scale.x = -1`)한다. 공격·피격·사망 프레임 시간은 임시값으로 game/README.md 표에 적어야 한다
- 판정: 지적 14건 중 11건을 생성 없이 고쳤고, 3건(공격 칼 크기, 걷기 남 발 줄, game/ 연결)은 검토 판단대로 두고 기록했다. 채택 후보이고 사람의 확인을 기다린다

## PixelLab 14차 (2026-10-25, M7 도끼질 동작, 7회 사용)

슬라이스 M7의 벌목 동작(brief §5.7 범위 표 "나무": ● 나무 1종과 벌목 동작, ○ 도구는 도끼)을 기본 몸 동작 시트와 같은 배치로 만들었다. 사람이 이 일 전체(나무·그루터기·도끼질)에 12회를 승인했고(2026-10-25), **이 일에서 모두 10회를 썼다**: 나무 3회(04-env/prompts.md "M7 나무·그루터기"), 도끼질 7회(이 절: 첫 판 5회 잔액 1,706 → 1,701, 검토 뒤 북 다시 뽑기 2회 1,701 → 1,699). 2회는 쓰지 않았다(이 일의 하한 1,697). 같은 시각에 PixelLab을 쓴 다른 작업은 없었고, 생성 호출마다 앞뒤로 `get_balance`를 불렀다(남 a판은 끝난 직후 잔액이 그대로였다가 1분쯤 뒤에 1회가 빠졌다. 값은 끝난 뒤 조금 늦게 빠진다). 힉스필드는 쓰지 않았고, 생성 도구에 넣은 그림은 우리 기본 몸 걷기 첫 프레임뿐이다.

공통: 5차 기본 몸(character 7b5aed6a-683a-474e-91b2-fa7caffe75a6), `animate_character`, `mode: "v3"`, 방향마다 따로, `frame_count: 6`(Tiny Farm 도끼·낫 6프레임, brief §5.6. `keep_first_frame` 기본값이라 시작 그림 + 6 = 7장 저장), `custom_start_frame_base64` = `base_body_v01_walk.png`의 그 방향 첫 프레임(10차와 같음). 동·북은 `end_frame_base64`도 같은 시작 그림(12차 요령: 옆·뒷모습을 지킴), 남은 끝 그림 없음(10차 낫 남과 같음). 응답의 생성 canvas는 세 방향 모두 32×48, 받은 프레임 크기는 아래 표(움직임에 맞춰 다시 잰다). 값은 모두 방향당 1회. 원본은 `base_body_v01_axe_<판>_<방향>.png` (7장 가로 줄, 첫 장 = 시작 그림, 버린 판도 남김).

| 판 | 방향 | 값 (잔액) | job | animation (group, 이름) | 프레임 | 판정 |
|---|---|---|---|---|---|---|
| a | 남 | 1 (1,706 → 1,705) | e0bbd6bc-2ff0-41f1-ad1f-05c8d0fa33a3 | 13bfc21f-5a70-4373-9698-45be4b343a53 (21cd00ba-7260-40fb-b38c-307d7f09b8e0, `axe_a`) | 40×48 | **채택**. 1번은 시작 그림과 거의 같고(78px 다름, 도끼 없음) 2번 그림 오른쪽 어깨 옆으로 날을 들고, 3번 오른쪽 아래, 4번 발 앞으로 내리찍고, 5·6번 왼쪽 아래·허리로 휘둘러 지나간다. 위 → 앞 → 옆으로 크게 휘두르는 도끼질로 읽힌다. 검토 뒤 1번은 시트에서 빠졌다(아래 "검토") |
| a | 동 | 1 (→ 1,704) | 7678e50a-73bf-4711-963b-03fc46893550 | c1203f86-c64f-4713-8c17-2dde8a545a1a (같은 group) | 48×48 | 버림. 내리치는 3번에 손에 도끼가 없고, 4번은 도끼가 둘(머리 뒤 + 허리 앞)이며 앞 날이 캔버스 오른쪽 끝에서 잘림 |
| a | 북 | 1 (→ 1,703) | 1f7b0fab-4b77-4d2b-8ec1-c13d39651485 | 0975e934-0d2e-456c-8fcb-6de4e5f99247 (같은 group) | 36×48 | 버림. 1·2번은 설명대로 오른쪽 어깨 옆에 날이 있지만 3~5번에 머리 왼쪽 위로 날이 하나 더 남는다(도끼 둘). 내리치는 곳이 발치 |
| b | 동 | 1 (→ 1,702) | 7953a630-bf4b-479f-ba05-6fc177f235d5 | b1f7b9c3-6e22-435c-9660-ef585bc58d4f (8da7dcaf-5423-467a-b578-d6cf115c1c6c, `axe_b`) | 36×48 | **채택**. 1번 머리 뒤로 날, 2번 머리 뒤에서 수평으로 들어 올림, 3번 허리 높이 앞으로 내리침(날이 세로), 4번 발치까지 따라 내림, 5번 다리 앞, 6번 = 시작 그림(픽셀까지 같음). 옆모습을 지키고 도끼가 한 자루 |
| b | 북 | 1 (→ 1,701) | aea854af-39eb-4588-8e3f-3728e7f3bbd9 | e35e827c-4162-4762-9923-5d1dc4dc9cdf (같은 group) | 40×52 | **채택**. 1~3번 머리 왼쪽 위로 날이 올라오고(설명의 "오른쪽 어깨"와 반대), 4·5번 오른쪽 아래 발치로 내리친다. 머리 위를 넘어 대각선으로 한 번 내리치는 동작(13차 이단 공격 북 b와 같은 꼴). 뒷모습을 지키고 도끼가 한 자루. 6번은 시작 그림과 2px 다름. 검토에서 다시 뽑은 c·d가 더 나빠 b를 그대로 쓴다 |
| c | 북 | 1 (1,701 → 1,700) | 0b3f3f0e-e08d-441f-9586-d3e879cca708 | 8dbcf5bf-6029-4ee9-a662-a4b733f30744 (e88ed3ff-26a0-40bd-8824-2eb8a8e79415, `axe_c`) | 32×52 | 버림 (검토의 다시 뽑기). 1·2번 머리 위에 흰 점 몇 개만 보이고 도끼 모양이 없다. 3~5번 오른쪽 발치에 둥근 흰 덩어리(냄비·공처럼). "가슴 높이에서 멈추고 등이 날을 가린다"고 썼는데도 발치로 갔다 |
| d | 북 | 1 (1,700 → 1,699) | 2d3d7e8f-9c33-423a-b7f0-58ce4d940b06 | 7646f8a9-65a4-4aae-a45d-0db0e4e5c60b (c92cfa33-9b89-4454-97ef-acee86d04062, `axe_d`) | 44×48 | 버림 (검토의 다시 뽑기). 1·2번 도끼가 없고, 3~5번 몸 양쪽 허리 높이에 날이 하나씩(도끼 둘). 가슴 높이로 수평으로 휘두르라는 설명의 "오른쪽 → 몸 뒤 → 왼쪽"을 한 장에 같이 그렸다 |

- action_description
  - a 남: "facing the viewer, holding a wood-cutting axe with a wedge-shaped grey iron blade on a short wooden handle in both hands, raising it back up over the right shoulder, then chopping it hard forward and down in front of the body at waist height, then pulling it back up; the axe head clearly visible outside the body in every frame; same clothes and colours throughout"
  - a 동: "seen from the side facing right the whole time, holding a wood-cutting axe with a wedge-shaped grey iron blade on a short wooden handle in both hands, swinging it back up behind the shoulder, then chopping it hard forward to the right at waist height, then pulling it back; the axe head clearly visible outside the body in every frame; the body and face stay in side view, never turning toward the viewer; same clothes and colours throughout"
  - a 북: "seen from behind the whole time, holding a wood-cutting axe with a wedge-shaped grey iron blade on a short wooden handle off to the right side of the body, raising it high beside the right shoulder so the axe head shows above and to the right of the head, then chopping it hard forward and down at waist height, then raising it again; the axe head clearly visible outside the body in every frame; the back stays toward the viewer, never turning around; same clothes and colours throughout"
  - b 동: "seen from the side facing right the whole time, gripping one wood-cutting axe with both hands, a short wooden handle with a small wedge-shaped grey iron blade, lifting it up high behind the head, then swinging it down and forward in one hard chop that stops at waist height just in front of the body, then lowering it back down; one single axe that stays in the hands and is clearly visible in every frame; the body and face stay in side view, never turning toward the viewer; same clothes and colours throughout"
  - b 북: "seen from behind the whole time, gripping one wood-cutting axe with both hands, a short wooden handle with a small wedge-shaped grey iron blade, lifting it up high beside the right shoulder so the blade shows above and to the right of the head, then swinging it down and forward in one hard chop that stops at waist height on the right side of the body, then lowering it back down; one single axe that stays in the hands and is clearly visible in every frame; the back stays toward the viewer, never turning around; same clothes and colours throughout"
  - c 북 (검토): "seen from behind the whole time, gripping one wood-cutting axe with both hands, a short wooden handle with a small square grey iron axe head with a straight flat cutting edge, lifting it straight up above the head so the square axe head shows above the top of the head, then chopping it forward and down in one hard stroke that stops at chest height in front of the body, where the back hides the axe head, then lowering it back down; one single axe that stays in the hands; the back stays toward the viewer, never turning around; same clothes and colours throughout"
  - d 북 (검토): "seen from behind the whole time, gripping one wood-cutting axe with both hands, a short wooden handle with a small wedge-shaped grey iron head, pulling it back over the right shoulder so the axe head sticks out to the right of the head at shoulder height, then swinging it level from right to left across the front of the chest, so for a moment the body hides it, and the axe head comes out on the left side of the body at chest height, then lowering it back down; the swing stays level at chest height; one single axe that stays in the hands; the back stays toward the viewer, never turning around; same clothes and colours throughout"
  - c·d도 다른 값은 a·b 북과 같다(`frame_count: 6`, 시작·끝 그림 = 걷기 v01 북 첫 프레임, `animation_name` `axe_c`·`axe_d`, 새 group). 응답 canvas 32×48, 값 각 1회
- 요령
  - 끝 그림(= 빈손 시작 그림)을 넣은 a판 동·북은 빈손으로 돌아가는 사이에 도끼를 둘 그리거나 한 장에서 빠뜨렸다. "one single axe that stays in the hands"와 "just in front of the body", "small ... blade"를 쓴 b판은 도끼가 한 자루뿐이고 캔버스 안에 머물렀다(끝 그림은 그대로 넣음)
  - "into a tree trunk"는 쓰지 않았다. 10차 괭이에서 "into the soil"이 흙을 그려 넣었듯 장면이 그려질 수 있어서다. 그래서 "어디를 치는지"는 글로 정하지 못했고, 남·북은 발치까지 내려친다
  - "same clothes and colours throughout"을 붙인 일곱 판 모두 옷 색이 바뀌지 않았다
  - 뒷모습(북)에서 v3는 도구를 몸 앞(가슴 높이, 등에 가리는 곳)에서 멈추게 하지 못했다. 네 판(a~d) 모두 날을 발치로 내렸거나(a·b·c) 한 장에 둘을 그렸다(a·d). "가슴 높이에서 멈추고 등이 날을 가린다"(c)는 도끼를 점과 덩어리로 줄였고, "가슴 높이로 수평으로"(d)는 몸 양쪽에 날을 하나씩 그렸다. 곡괭이·괭이·낫 북쪽도 오른쪽 아래 발치를 치므로, 북쪽은 발치 내리침을 이 시트들의 약속으로 받아들이는 편이 낫다

### 손질 (생성 없음, 무료)

`uv run -q --python 3.14.6 --script tools/art/m7_tree_axe.py axe` (고정 버전 `tools/art/m7_tree_axe.py.lock`, 또는 `--with pillow==11.3.0 --with numpy==2.3.3 python -I`). 다시 돌리면 같은 파일.

- 배치: 10차와 같다. v3 첫 장에서 걷기 v01 첫 프레임이 놓인 자리를 찾아(남 (4, 8), 동 (2, 8), 북 (4, 10). 세 판 모두 픽셀까지 일치) 64칸 (16, 16 + 걷기 발 맞춤 남 4·동 3·북 4)에 맞췄다. 칸 이동은 남 (12, 12), 동 (14, 11), 북 (12, 10). 첫 열은 걷기 v02 첫 프레임과 픽셀까지 같다(스크립트가 확인하고 다르면 멈춘다)
- 끝 그림: 시작 그림과 8px 이하로 다른 열(동 6열 0px, 북 6열 2px)은 시작 그림으로 바꿨다(13차 `END_SAME`과 같은 규칙)
- 쇠 색: v3가 칠한 날의 회색·흰색 중 기본 몸에 없는 색(최대−최소 24 이하, HLS L > 0.15, 23색. 남 a의 푸르스름한 #bac7c8·#ccd1d4·#f0f6f7·#6b6a70 등)을 04-env 철 사다리에 밝기(L)로 맞췄다: 광석 철·모루 v02의 #34302d #5e5953 #a39d92에 중간 #807a71·#c4bdae와 반짝임 #ddd6c6(밝기 214.3, 생활 쪽 하이라이트 215 이하)을 더한 6단. 북 b의 크림빛 날 #e4d5b7·#c4bba2(채도 때문에 회색 조건에 안 걸림)도 같은 밝기의 철 색 #ddd6c6·#c4bdae로. 세 방향 날이 같은 쇠로 보인다. 시트에 파란 기운 회색 0
- 눈 반짝임: v3가 남쪽 눈 반짝임도 차가운 흰색(#f0f6f7)으로 칠해 쇠 조건에 걸린다. 주변 8칸에 다른 쇠 후보가 없는 외딴 밝은 픽셀(L > 0.85)은 기본 몸 눈 반짝임 #f1e4e8로 (남 1~6열 프레임당 1~2px)
- 외곽선: 도구 픽셀(기본 몸에 없는 색)의 실루엣 가장자리만 몸 시트의 외곽선 색 #000000으로 닫았다(남 3px 더함·1px 바꿈, 북 1px·1px. 동은 이미 닫혀 있음). 발 줄 아래로는 더하지 않는다. 떨어진 점(3px 이하 덩어리)은 없었다
- 발 줄 아래 두 겹 외곽선 (검토에서 더함): 발 줄(y 47) 아래의 몸 외곽선 픽셀 중 위 칸도 외곽선이고 쇠에 닿지 않는 것은 지운다. 남 raw 5(왼다리와 자루가 검은 덩어리로 붙은 판)의 y 48 1px뿐이다
- 열 배치 (검토에서 바꿈, `COLUMNS` 표): 시트 열 1~6에 놓는 raw 프레임. 남 (2, 2, 3, 4, 5, 6): 도끼가 없는 raw 1을 빼고 어깨 위로 든 raw 2를 두 번(들어 올려 잡음). 동 (1, 2, 2, 3, 4, 5): 머리 뒤로 수평으로 든 raw 2를 두 번 두어 허리 높이 내리침을 4열로(끝 그림인 raw 6은 빠짐). 북 (1~6) 그대로. 세 방향 모두 **4열(프레임 번호 3)에서 내리친다**(곡괭이 `MINING_IMPACT_FRAME`·괭이 `HOE_IMPACT_FRAME` 3과 같은 자리)
- 발 검사 (검토에서 더함): 프레임마다 쇠 색과 쇠에 붙은 어두운 외곽선을 뺀 몸의 맨 아래 줄을 재서 47이 아니면 멈춘다. 21칸 모두 47
- 결과: `base_body_v02_axe.png` 448×192 = 낫·곡괭이 시트와 같은 배치(64칸 7열, 줄 남·동·북, 첫 열 = 시작 그림 = 걷기 첫 프레임, 32 프레임을 (16, 16)에 둔 좌표, 발 줄 y 47). 날은 발 줄 아래로 남 4열 3px(y 50)·5열 1px, 동 5열 3px(y 50)·6열 1px, 북 4열 4px(y 51)·5열 3px까지 나간다(곡괭이처럼 64칸 안). 94색(낫 시트 135색), 반투명 0, 프레임마다 한 덩어리(떨어진 점 없음)
- 미리보기: `base_body_v02_axe_preview.gif` (줄 남·동·북·서(동 반전), 칸 도끼 | 낫, 6장, 3배, 프레임당 130ms, 풀 색 바탕). 04-env `tree_v02_board.png` 아래 두 판이 도끼 시트와 낫 시트 2배(크기 비교), 위 띠들이 나무 옆 도끼질 1배·3배 낮·저녁

### 판정과 남은 흠

- 세 방향 모두 도끼가 몸 밖으로 크게 보이고(쐐기 쇠 날 + 나무 자루), 들어 올렸다 내리치는 동작으로 읽힌다. 동·북은 옆·뒷모습을 지킨다. 키·발 자리는 걷기와 같다(첫 열 = 걷기 첫 프레임)
- 남은 흠 (검토 뒤)
  - 남 6열은 도끼가 왼쪽 허리에 있는 채로 끝나, 동 6열은 다리 앞에 도끼를 내린 채로 끝나 걷기·idle로 돌아갈 때 도끼가 사라진다(낫 남쪽과 같음). 북 6열만 시작 그림으로 끝난다
  - 남쪽 날이 양날처럼 넓고, 남 5열(raw 5)은 왼다리와 자루가 검은 외곽선 덩어리로 붙어 있다(다리를 새로 그려야 해서 손대지 않음. 0.1초 프레임)
  - 북쪽은 머리 왼쪽 위로 들었다가 오른쪽 발치로 내려 도끼가 손을 바꾼 것처럼 보일 수 있고, 내려치는 곳이 몸 앞(줄기 쪽)이 아니라 옆 발치다. 북쪽 날은 굽은 초승달꼴이라 머리 위에 들었을 때(1~3열) 곡괭이의 휜 머리와, 발치(4·5열)에서는 낫과 자리가 비슷하다(크기·폭은 도끼가 확실히 크다). 다시 뽑기 2회(c·d)로 고치지 못했다
  - 남쪽은 발 앞까지 내리찍는다. 나무가 남쪽 칸에 있으면 줄기 윗부분(수관 바로 아래)이 그 높이라 맞게 보이지만, 그때 캐릭터는 수관에 거의 가린다(04-env "M7 나무·그루터기" 4)
  - 세 방향 날 모양이 조금씩 다르다(남 넓은 양날, 동 쐐기, 북 굽은 날)
  - 이 일의 생성은 2회 남았다(승인 12회, 하한 1,697). 북쪽을 더 뽑는 것보다 사람이 보고 정하는 편이 낫다고 보고 쓰지 않았다

### M7b에 넘길 것 (game/은 고치지 않았다)

- 그림: `base_body_v02_axe.png`를 game/art/chars/로 바이트 그대로 복사하고, game/README.md "그림 출처" 표와 `test_actors.gd`의 `ART_SOURCES` 표(md5 비교)에 더한다. 검토에서 열 배치가 바뀌었다(이 브랜치의 머지판을 복사한다)
- `RigData`: `Anim`에 AXE, `ANIM_NAMES` "axe", `SHEETS`·`SHEET_PATHS`, `FRAME_COUNTS` 6, `CELLS` 64, `FIRST_COLUMN` 1, `SHIFT` [4, 3, 4](64칸 동작은 걷기 값). `is_action()`은 지금 `PICKAXE`~`THROW` 범위라, AXE를 맨 끝(DEATH 뒤)에 붙이면 `is_action`·`ACTION_ANIMS`를 같이 고쳐야 하고, SICKLE 뒤에 넣으면 뒤 번호와 `RigAnchors` 표 순서가 바뀐다(어느 쪽이든 `tools/build_rig_anchors.gd`로 `actors/rig_anchors.gd`를 다시 만들고, `test_actions.gd`의 시트 표·발 맞춤 표에 한 줄씩)
- 표식(● R27): 도끼는 어느 클래스의 표식도 아니라 `HELD_SIGNATURE`에 더하지 않는다. 다른 표식은 걷기용 레이어를 기준점에 붙인다(자동으로 재는 기준점이 새 시트에도 맞는지는 M7b 테스트로 본다)
- 아이템: 도끼 도구(`ItemDB._tool(&"axe", RigData.Anim.AXE)`), 아이콘(`ItemIcons` 코드 그림), 맞는 순간(`Player.impact_tick_of`)은 임시값이다. `impact_tick_of`는 아이템마다 한 값이라 방향마다 다를 수 없으므로, 검토에서 세 방향 모두 시트 4열(프레임 번호 3: 남 발 앞, 동 허리 앞, 북 오른쪽 아래)에서 내리치게 맞췄다. 후보는 프레임 3 × `ACTION_FRAME_TICKS` 6 = 18틱(곡괭이·괭이와 같은 값). 지금 동작 프레임 시간(6틱 = 0.1초)이면 0.6초 동작으로 곡괭이·낫과 같다. 서쪽은 동쪽 줄 좌우 반전(● R19)
- 줄기와의 거리: 발이 줄기 옆 칸 가운데에 서면, 동 4열 날 끝(발에서 +6~+10px, 허리 높이)은 줄기 외곽선(+13~+14px)보다 3~4px 모자라고 뿌리(+11px)에는 1px 모자란다. 1배에서는 밑동을 치는 것으로 읽힌다(04-env 목업). 붙이려면 동작 중 몸 그림을 나무 쪽으로 3px 옮기는 방법이 있다(○, 게임 쪽에서 정함)
- 수관 가림: 줄기 북쪽 칸에서 남쪽을 보고 베면 캐릭터가 수관에 거의 가린다. 수관을 흐리게 할지는 게임 쪽 일이다(○, 04-env "M7 나무·그루터기" 5)

### 검토 (2026-10-25, 생성한 에이전트와 다른 에이전트가 판정·마무리)

- 확인한 것: 손질판을 1배·3배·4배·8배로 풀 타일 위·저녁 빛에 놓고 봤다(목업 잘라 4배, 시트 8배, 곡괭이·괭이·낫 시트와 나란히). raw 7장(c·d 포함) 모두 봤다. 프레임마다 몸 발 줄(21칸 모두 47), 반투명 0, 떨어진 점 0(프레임마다 한 덩어리), 가장자리 외곽선 비율(곡괭이·낫 시트와 같은 수준), 파란 기운 회색 0을 쟀다
- 다시 돌리기: 스크래치 복사본에서 손질판·미리보기·목업 9개를 지우고 raw만으로 `all`을 돌려, 저장소 파일과 sha256이 같았다(검토 전·후 두 번)
- 잔액: 검토 시작 때 `get_balance` 1,701(사용 299)로 첫 판 기록 8회와 맞았다. 검토의 북 다시 뽑기 c·d 각 1회 뒤 1,700·1,699(앞뒤로 `get_balance`)
- 판정: 남·동은 그대로 쓸 수 있다(남 1열의 빈손 프레임만 열 배치로 고침). 북 b는 날 모양과 내리치는 자리가 약해서 2회 다시 뽑았지만 둘 다 더 나빠 b를 쓴다. 열 배치를 바꿔 세 방향 맞는 프레임을 하나(4열)로 맞췄다. 모두 채택 후보이고 사람 확인 전이다

## PixelLab 15차 (2026-11-01, M8 순례 상인, 5회 사용)

슬라이스 M8(PR #69)의 제단 곁 순례 상인(● gameplay-design §3.0 R11 "제단 곁 상인 NPC (순례 상인)")을 기본 몸과 같은 배치의 idle 시트로 만들었다. M8은 기본 몸에 코드로 망토·모자·등짐을 그린 자리 표시를 쓴다. 사람이 견적(캐릭터 2회 + idle 남·동·북 3회 = 5회)을 보고 다시 뽑기 여유를 넣어 상한 10회를 승인했다. 잔액 1,699 → 1,694 (5회), 5회는 쓰지 않았다. 생성 앞뒤로 `get_balance`를 불렀고 같은 시각에 PixelLab를 쓴 다른 작업은 없다. 힉스필드는 쓰지 않았고 생성 도구에 넣은 그림은 없다(텍스트만).
상인은 거의 서 있고 제단을 옮기면 새 자리로 바로 옮겨 가므로(M8 임시값) 걷기는 만들지 않았다. 서쪽은 동쪽 반전(R19).

1. 캐릭터 (2회): `create_character`, `mode: "v3"`(레퍼런스 없음), `size: 32`, `view: "low top-down"`, `outline: "single color black outline"`, `detail: "medium detail"`, `name: "merchant_v3_v01"` (character 5fd67914-5c3c-4d92-b2c1-9baad6fba38b, job 4b7ea61d-98b2-4f10-be40-4f8c69a96de4, group 104d9bf1-78bd-4487-a5de-9cd0ba70a4dd, 8방향 중 남·동·북·서만 보관) → `merchant_v01_rotations.png` (128×32, 남·동·북·서)
   description: "cute chibi travelling pilgrim merchant, about two heads tall with a big head and small body, friendly round smiling face clearly visible, short dark brown beard, wide-brimmed mustard-ochre felt pilgrim hat, deep russet-red travelling cloak over a mustard-yellow scarf, a big wooden-frame backpack on his back reaching up to the back of his head, piled with cloth bundles, a rolled bedroll and a small copper cooking pot hanging from its side, sturdy dark brown boots, empty hands, no weapon, no hood, no grey clothing, cozy warm colours, friendly"
   - 생활 쪽 톤(R19)으로 겨자색 순례자 모자에 붉은 띠, 적갈색 망토, 청록 꾸러미, 나무틀 큰 등짐, 구리 냄비. 얼굴이 보인다. 수염은 나오지 않았다
   - 키 28px(회전, 칸 32). 방향 정확(정면·오른쪽 옆·뒷모습). 뒷모습은 등짐이 몸을 거의 덮는다
   - 플레이어(맨머리, 베이지 튜닉)와 이단(잿빛 두건, 보라 눈)과 색·실루엣으로 갈려 채택
2. idle (3회, 방향당 1회): 1번에 `animate_character`, `template_animation_id: "breathing-idle"`(4장), 남·동·북, `animation_name: "merchant_idle"`, `ai_freedom` 기본값 0 (group 44d98ff2-18ef-4a52-b1af-b37c59ae5e29) → `merchant_v01_idle.png` (128×96, 줄 남·동·북, 32칸)

| 방향 | animation | job |
|---|---|---|
| 남 | eb53078d-f93d-4836-972c-3de9b170be52 | 1ce9e96c-a9ca-4e95-96d1-b5bd0999f88a |
| 동 | 9fdae71e-162d-46fb-96e3-c7ef617399be | c1b275df-9a13-4a97-9655-ddb5017db234 |
| 북 | c7d8e28f-f3dd-42ea-949d-c7bb894d4289 | 0238fe3e-1c6e-4758-a58e-0a7ea2e53616 |

   - 키 26~27px(원본, 발 맞춤 전)로 기본 몸·이단의 템플릿 idle과 같은 크기. 등짐·모자는 네 장 모두 있다(이단의 칼·팔라딘 방패처럼 빠지지 않음)
   - 남쪽 구리 냄비는 idle에서 사라졌다(회전에는 있음). 북쪽 냄비는 네 장 모두 있다
   - 남쪽 얼굴이 프레임마다 다르다(0번 오른눈 옅은 파랑, 1번 두 눈에 흰 눈빛, 2번 어두운 눈, 3번 코에 옅은 파랑 점). 정면에서 눈이 깜빡여 손질로 고침(아래 3)
   - 동쪽 0번만 몸 전체가 1~3번보다 1px 낮다
3. 손질 (무료, `uv run -q --python 3.14.6 --script tools/art/merchant.py`, 고정 버전은 `tools/art/merchant.py.lock`. 다시 돌리면 같은 파일, 두 번 돌려 md5 같음)
   - 남쪽 얼굴 고정: 1번(두 눈에 흰 눈빛)의 얼굴 상자 x 10~21 · y 9~14를 0·2·3번에 붙임. 붙일 줄은 상자 위아래 둘레가 가장 잘 맞는 값(0번 0, 2번 −1, 3번 0). 프레임마다 41~42px
   - 떨어진 점(2px 이하): 없었다
   - 발 맞춤: idle은 프레임마다 가장 낮은 픽셀을 y=31(남 +5, 동 0번 +3·1~3번 +4, 북 +5. 서 있는 발이 숨쉬기 동안 뜨지 않게). 회전도 그림마다 y=31
   - 가로 맞춤: 무게중심을 기본 몸 idle(남 15.3 · 동 15.4 · 북 15.8)에 맞춰 남 +1, 동 +3, 북 +1. 결과 남 15.3~15.6, 동 15.4~15.8, 북 15.7~16.1 (서 = 동 반전 때 몸이 거의 옮겨지지 않는다)
   - 외곽선: 밝은 가장자리 바깥에 1px 원본 외곽선 색(#020201). idle 프레임당 0~4px, 회전 1~2px. 실루엣 가장자리 100%가 어두운 색
   - 색은 원본 그대로(팔레트로 줄이지 않음, 프레임당 46~66색)
4. 결과 파일 (`base_body_v02_idle.png`와 같은 배치)
   - `merchant_v02_idle.png` 128×96: 32칸 4열, 줄 남·동·북, 발 y=31
   - `merchant_v02_rotations.png` 128×32: 남·동·북·서(서 = 동 반전), 발 y=31
   - `merchant_v02_anims.gif`: 줄 남·동·북·서(반전), idle 4장, 3배, 프레임당 200ms(게임 `IDLE_FRAME_TIME` 0.2초)
   - `merchant_v02_scale_check.png`: 위 1배, 아래 4배. 남·동·북마다 기본 몸 · 상인 · 이단의 idle 첫 프레임, 빨간 선 = 발 줄. 글자 없음
5. 판정과 남은 흠
   - 1배에서 상인이 플레이어·이단과 바로 갈린다(겨자 모자·적갈 망토·큰 등짐). 키는 기본 몸과 같다
   - 남쪽 얼굴은 1번 얼굴로 고정해 흰 눈빛이 늘 있다(눈을 크게 뜬 얼굴로 읽힘). 손·옷 주름의 1~2px 흔들림은 템플릿 그대로다
   - 남쪽 idle에 냄비가 없다. 정면 상인의 상점 느낌은 등짐 꾸러미와 모자로 남는다
   - 채택 후보이고 사람 확인 전이다. 게임(M8의 `world/merchant_view.gd` 자리 표시)에 바꿔 끼우는 일은 game/ 쪽에서 따로 한다

## PixelLab 16차 (2026-11-08, M11 사냥감·희귀 생물, 20회 사용)

슬라이스 M11(PR #78까지: 사냥·희귀 구역·올가미 포획·컬렉션)의 생물 다섯(`game/core/config.gd` `CREATURES`: 토끼 hare, 사슴 deer, 등불 여우 lamp_fox, 은빛 수사슴 silver_stag, 재 올빼미 ash_owl. 이름은 모두 자리 표시)을 걷기 시트와 회전으로 만들었다. M11은 생물을 코드로 그린 자리 표시(`actors/creature_view.gd`)를 쓴다. 사람이 동물 그림에 25회를 승인했다(2026-11-08). 견적 25회는 v3 기준(캐릭터 2회 × 5 + 걷기 남·동·북 3회 × 5)이었는데, 실제로는 다섯 모두 standard 모드로 만들어 캐릭터가 1회씩이라 **20회를 썼고 5회는 쓰지 않았다**. standard를 쓴 까닭: 네발 몸(`body_type: "quadruped"` + `template` bear·cat·dog·horse·lion)은 standard에만 있고, v3는 글로만 만들면 사람 몸만 그린다. 그래서 올빼미도 standard의 사람 뼈대(chibi 비율)로 만들었다. 잔액 1,694 → 1,674 (20회). 같은 시각에 PixelLab을 쓴 다른 작업은 없다. 힉스필드는 쓰지 않았고 생성 도구에 넣은 그림은 없다(텍스트만). 손질은 생성 없이 했다(`get_character`·`get_balance`만, 손질 시작과 끝 모두 잔액 1,674·사용 326).
서쪽은 동쪽 반전(R19). 생물은 걷기만 만들었고(멈춰 있을 때는 회전 그림), 달아날 때·쉴 때·죽을 때 동작은 만들지 않았다.

1. 캐릭터 (5회, 1회씩): `create_character`, `mode: "standard"`, `n_directions: 4`, `view: "low top-down"`, `outline: "single color black outline"`, `shading: "basic shading"`, `detail: "medium detail"`, 레퍼런스 없음 → `<kind>_v01_rotations.png` (생성 캔버스 4열, 남·동·북·서. 서는 PixelLab이 그린 그대로 보관만 하고 v02에서는 동 반전을 쓴다)

| kind | body_type · template | size (캔버스) | name | character | job | group |
|---|---|---|---|---|---|---|
| hare | quadruped · cat | 20 (28×28) | hare_std_v01 | 270fe767-e65d-49e8-a9e0-24ce2017215b | 4dadf538-e044-4e50-93ad-9e028869c3f6 | 101511f3-5ecf-471a-a249-03945eb4b7be |
| deer | quadruped · horse | 32 (48×48) | deer_std_v01 | bebe5090-bd4a-4ea1-b5ba-00590c217f38 | 2ed71975-113e-48c1-85e3-3e94b310b443 | c93c644c-759f-43f5-8e82-de4be3630c8b |
| lamp_fox | quadruped · dog | 24 (36×36) | lamp_fox_std_v01 | bb793ae2-2de7-4741-9979-d0a3a57bd27c | 367d54f6-b235-49b1-919d-138459bea56e | 737f37ce-e8b6-41d2-87a8-c386a498b963 |
| silver_stag | quadruped · horse | 36 (52×52) | silver_stag_std_v01 | 19b89754-0d53-43d4-9cee-08b3072f4822 | dedb1eca-cb5c-46c1-9ab7-df4dda22cf28 | 6001897f-bd25-46cd-9864-04be53960ca6 |
| ash_owl | humanoid · `proportions` preset chibi | 20 (28×28) | ash_owl_std_v01 | e3b2a94d-4b0a-4fef-a8f5-f3f1851d3747 | 987f9fbf-4cc1-4249-9c24-f2bb86ac73e9 | fe45795e-2b77-471a-9706-dd9f5ebd5f7d |

   - description
     - hare: "small cute wild hare, warm brown fur with a cream belly, long upright ears with darker tips, short fluffy white tail, small black eyes, standing on all four legs"
     - deer: "cute slender young deer, warm brown coat with a cream belly and a few small white spots on its back, white tail patch, small black nose, big dark eyes, no antlers, standing on all four legs"
     - lamp_fox: "cute small magical fox, bright copper-orange fur with a cream chest and black paws, big bushy tail whose tip glows like a small pale-gold lantern flame, pointed ears, standing on all four legs"
     - silver_stag: "majestic silver stag, silvery white-grey coat with a pale ivory chest, large branching pale ivory antlers, dark hooves, calm noble face, standing on all four legs"
     - ash_owl: "small round fluffy wild owl bird standing upright on two short yellow bird legs with talons, pale ash-grey feathers with soot-dark speckles, wings folded at its sides, white heart-shaped face disc, big round amber eyes, tiny hooked beak, small ear tufts, plump egg-shaped body, an animal, not a person, no clothes"
   - lamp_fox·silver_stag·ash_owl의 group은 `get_character`로 읽었다
   - 원본 판정: 넷(토끼·사슴·여우·수사슴)은 세 방향 모두 정면·오른쪽 옆·뒷모습이 맞고 색으로 갈린다(갈색 토끼, 점박이 황갈 사슴, 주황 여우, 큰 뿔의 흰 수사슴)
     - 여우 꼬리 끝은 크림색이고 빛나는 금빛 등불로는 그려지지 않았다(보통 여우 꼬리 끝으로 읽힘)
     - **수사슴은 외곽선이 없다** (설정이 `single color black outline`인데 흰 몸이 바로 바탕에 닿음. 실루엣 가장자리 중 어두운 색이 전체 12%(프레임마다 5~25%), 다른 넷은 전체 98~100%(프레임마다 가장 낮은 것은 사슴 80%, 토끼·올빼미 93.5%, 여우 98.4%)). 손질에서 둘레를 그렸다(아래 3)
     - 올빼미는 잿빛이 아니라 **흰 올빼미**(흰 깃, 회색 날개 끝, 호박색 눈, 노란 다리)로 나왔다. 새 사람이 아니라 올빼미로 읽힌다. 귀깃은 없다. 북쪽 회전은 앞모습(얼굴 테·눈·부리·다리)이다
2. 걷기 (15회, 방향당 1회): `animate_character`, 템플릿 모드, 남·동·북, `ai_freedom: 0`. 네발은 `template_animation_id: "walk-6-frames"`, 올빼미(사람 뼈대)는 `"walking-6-frames"`. 6장씩 → `<kind>_v01_walk.png` (생성 캔버스 6열, 줄 남·동·북)

| kind | animation_name (group) | 방향 | animation | job |
|---|---|---|---|---|
| hare | hare_walk (3dcb8434-f88e-40a5-be80-cb2490644e37) | 남 | bc19a877-2ec4-4b4c-adee-d782d4c89acb | 073423af-947c-4373-817b-c7d160f567d5 |
| | | 동 | ab042be0-9414-471f-9344-d0279405c82f | 09256b46-6620-4ca1-af17-2c819c01ceb5 |
| | | 북 | 9d1a66b5-021c-4327-9cbd-9bffd335a1bb | 5b68cbfa-db91-48bf-b38c-3604796964f0 |
| deer | deer_walk (7254500e-1a4d-477c-bcad-2b39d32dee74) | 남 | 49cf5c0c-a3f4-4b95-8614-ed4ab204d8a1 | 45676b36-383a-4dd1-aaf8-d5a0fe1f0594 |
| | | 동 | 577aeb71-16b6-4522-886e-3533727323e7 | 6feada57-dd9c-4b58-8a7b-f42a7d91702d |
| | | 북 | ffde77e2-b334-4023-9c60-4e4589363404 | f77ca4c2-4b33-451e-8742-cf9a8be113c8 |
| lamp_fox | lamp_fox_walk (70e7406d-9eef-4b09-bea6-7e8b6e0ed7cc) | 남 | 1afa5bf8-8510-4acd-b691-53c34226bd42 | e02e62eb-fa25-428b-869f-af74a52b93ed |
| | | 동 | 16dd6226-5517-4021-842e-ccd1ce47edc0 | 6654d6ec-9762-4b53-b709-750dbe08a644 |
| | | 북 | a55477b6-85b5-4a3f-9f66-040df94f04f3 | f18631af-7f66-4560-8cf5-91bfd84d2e7b |
| silver_stag | silver_stag_walk (7ff64846-438e-4e0a-88ad-f44e122632b7) | 남 | cd8ad2da-0666-49d0-89fc-6b3daf3aa34c | ee166e6c-d213-4869-b580-e33240669dcc |
| | | 동 | cffde4e4-1d10-45f0-8f1e-b399bfdd282a | cfceec92-3f50-4e36-8230-e5b1a6f5eca6 |
| | | 북 | 0a5e2ac4-a49f-4611-ba66-e7088ca9a20e | 5f61edd8-2a36-4b18-8f38-d8d9f07d6da6 |
| ash_owl | ash_owl_walk (609150d2-0bbb-4811-b282-6e473177e6ee) | 남 | 3e0a7fad-97c5-43b2-88f2-454551bcbd35 | 96dd4d46-6d34-445e-8d40-ececa2422602 |
| | | 동 | 62523ec0-9a62-4e42-94a1-b523b88c61d5 | 2a0e0883-278a-41ad-8596-07e5553f6fd6 |
| | | 북 | 9dd03880-d342-47b5-b442-56d0dfb00350 | 812dfcb5-86bf-4841-9226-f39dfc4d21ec |

   - 반투명 0, 프레임마다 한 덩어리(떨어진 점 없음). 프레임당 9~30색
   - 사슴 남 2번 발밑에 회색(#877f7c) 덩어리 20px(그림자처럼, 다리에 붙음). 사슴 동 0번은 몸이 기울어(엉덩이가 5번보다 2~4px 낮음) 5 → 0에서 조금 걸린다
   - 토끼 남·북은 6장 사이 실루엣이 거의 그대로이고(남은 두 번 13px, 북은 0px 바뀜) 안쪽 명암만 프레임마다 100px 안팎 바뀐다. 앞·뒤에서 보면 다리가 몸에 가려 미끄러지듯 보인다
   - 여우 남도 같다: 6장 사이 실루엣이 0~5px만 바뀌고(토끼 남 0~13px, 사슴 남 24~59px) 안쪽 명암만 프레임마다 102~124px 바뀐다. 여우의 남쪽 그림(회전·걷기)에는 두 다리와 얼굴 양옆에 채도 높은 빨간 테 선(#e83c44·#ed5b4d·#d73b35·#df6d44: 남 걷기 프레임당 20~30px, 회전 남 25px, 회전 북 37px, 동 걷기 6~18px)이 있다(원본 그대로, 3배에서 보인다)
   - 북쪽 걷기의 리듬(템플릿): 사슴 북은 0~2번이 거의 같은 자세(서로 1~2px)이고 3~5번에서만 움직인다(이웃 프레임 사이 실루엣 1·2·13·9·4·27px, 5 → 0이 가장 큼). 수사슴 북은 0~2번이 서로 11~12px이고 3번만 다리를 모은 자세라 다른 프레임과 67~81px 다르다. 올빼미 북은 0~2번이 같고 4·5번이 같다(3:1:2). 여우 북은 꼬리만 A B A A A B 순서로(60px씩) 고르지 않게 흔들린다
   - 올빼미: 북 0·1·2·4·5는 뒷몸(꼬리가 좌우로 흔들림, 다리 안 보임)인데 머리에 호박색 눈(x 11·16, y 7~8)과 어두운 부리(x 13, y 8~9)가 그려져 있고, 북 3번은 다리까지 있는 완전한 앞모습이다. 동 걷기는 6장 모두 눈이 어두운 진홍색 #561021 2px다(x 16, y 7~8. 회전 동은 호박색 + 갈색 눈동자). 남 1·2번은 아랫몸과 디딘 발이 오른쪽으로, 4·5번은 왼쪽으로 1~2px 흔들린다(머리는 그대로)
3. 손질 (무료, `uv run -q --python 3.14.6 --script tools/art/creatures.py`, 고정 버전은 `tools/art/creatures.py.lock`(`uv lock --script`로 만든 것, merchant.py.lock과 바이트까지 같음). 또는 `uv run -q --python 3.14.6 --with pillow==11.3.0 --with numpy==2.3.3 python -I tools/art/creatures.py`. 두 명령 모두 결과 12개 파일을 같은 md5로 만든다(두 번 돌려 확인). raw는 `get_character`가 알려 주는 캐릭터 zip(인증 없음, `<state>/rotations/<방향>.png`·`<state>/animations/<이름>/<방향>/frame_NNN.png`·`metadata.json`)을 풀어 `creatures.py raw <푼 폴더>`로 묶었다(픽셀은 옮기기만, 다시 묶어도 같은 md5)
   - 손 고침 (raw 좌표 표: `DEER_BLOB`, `OWL_RED_EYE`, `OWL_FACE`, `OWL_N3_TAIL`)
     - 사슴 남 2번: y 32 아래의 #877f7c 20px를 지움. 다리는 그대로 남는다(왼다리 y 35, 오른다리 y 33에서 닫힘)
     - 올빼미 동 걷기 6장: 눈의 #561021을 남쪽 눈동자 색 #211a1f로 (프레임당 2px). 눈 아래 호박색 2px는 그대로라 어두운 눈동자 + 호박색으로 읽힌다
     - 올빼미 북쪽 뒷모습: 회전과 걷기 0·1·2·4·5의 얼굴 상자(x 10~17, y 6~10) 안에서 실루엣 가장자리가 아니고 흰 깃(L* 85 이상, 채도 24 이하)이 아닌 픽셀(눈·부리·얼굴 테)을 8방향 이웃 중 가장 흔한 흰 깃 색으로 덮음. 회전 18px, 걷기 6~8px. 목의 회색 줄(y 11), 날개 끝, 꼬리, 회전의 다리는 그대로. 색을 바꾸지 않아 흰 올빼미 그대로다(이름 "재 올빼미"는 자리 표시, 사람이 정함)
     - 올빼미 북 3번(앞모습): 고친 2번의 y 19까지를 쓰고 y 20~24에 가운데 꼬리를 손으로 그려 넣음(폭 7px에서 끝 2px로 좁아짐, 외곽선 #2b2428, 흰 깃, 밝은 회색 2px). 꼬리가 2번(오른쪽) → 3번(가운데) → 4번(왼쪽)으로 간다. 원본과 140px 다름
     - 남쪽 흔들림은 고치지 않았다: 머리는 6장 모두 같은 자리이고 아랫몸과 디딘 발만 좌우로 흔들려 뒤뚱거리는 걸음으로 읽힌다고 봤다(아래 남은 흠)
   - 떨어진 점(2px 이하 덩어리): 없었다
   - 외곽선: 밝은 가장자리(L* 30 이상) 바깥에 1px, 생물마다 원본 가장자리에서 가장 많이 쓴 어두운 색(토끼 #35242f, 사슴 #41222b, 여우 #1a1419, 올빼미 #2b2428). 수사슴은 원본에 외곽선이 없어 자기 발굽의 갈흑 #271c1b로 둘레 전체를 그렸다(프레임당 131~155px. 1px 뿔은 어두운-밝은-어두운 3px 선이 됨). 다른 넷은 프레임당 0~10px(사슴 남 1번 10px가 가장 많음). 발 줄 아래로는 더하지 않고 그 픽셀을 외곽선으로(수사슴 회전 남·걷기 북 몇 장에 1~2px). 결과는 모든 프레임에서 실루엣 가장자리 100%가 어두운 색
   - 칸 (`CELL`, 4의 배수, 그림은 1배 그대로): 토끼 24×24, 사슴 40×36, 여우 36×24, 수사슴 44×44, 올빼미 16×24. 생물마다 모든 프레임(걷기·회전, 외곽선 포함, 서 = 동 반전까지)이 들어가는 4의 배수. 사슴·수사슴은 가장 작은 값이고, 토끼는 가로·세로, 여우·올빼미는 가로에 4px 여유가 있다(토끼 20×20, 여우 32×24, 올빼미 12×24로도 든다). game/ 쪽(`feat/m11-creature-art`)이 이 칸 그대로 시트를 복사해 시험하므로 칸은 바꾸지 않았다
   - 발 맞춤: 걷기는 방향마다 6장 중 가장 낮은 픽셀을, 회전은 그림마다 가장 낮은 픽셀을 칸 맨 아래 줄에 (`layers.py pivot`·이단 걷기와 같은 규칙. 템플릿의 발 움직임은 그대로 둠). 걷기에서 가장 낮은 픽셀이 바닥 줄보다 위인 프레임: 사슴 남 1·2·5번 1px, 수사슴 남 1·3·4번 1px·2·5번 2px, 올빼미 남 0·3번 1px(두 발로 선 프레임. 한 발 디딘 프레임이 1px 낮다), 여우 동 2~4번 1px(몸 전체가 1px 뜨는 걸음). 남·북의 1~2px는 앞으로 내딛는 다리가 화면에서 더 아래에 그려진 것이다
   - 가로 맞춤: 방향마다 걷기 6장(외곽선 포함) 무게중심 평균이 칸 가운데 축((W−1)/2)에 오게 한 값만큼 옮기고, 회전도 같은 값으로 옮김(서 = 동 반전 때 몸이 옮겨지지 않게, merchant의 가로 맞춤과 같은 목적). 걷기 무게중심은 축에서 ±0.85px 안(가장 먼 것은 사슴 동 18.69, 축 19.5. 예: 사슴 남 19.01~19.87), 회전은 ±0.6px 안
   - 색은 원본 그대로(팔레트로 줄이지 않음). 생물마다 16~38색(수사슴 16, 사슴 26, 여우 30, 올빼미 36, 토끼 38)
4. 결과 파일 (03-pixel)
   - raw (받은 그대로): `hare_v01_rotations.png` 112×28 · `hare_v01_walk.png` 168×84, `deer_v01_*` 192×48 · 288×144, `lamp_fox_v01_*` 144×36 · 216×108, `silver_stag_v01_*` 208×52 · 312×156, `ash_owl_v01_*` 112×28 · 168×84
   - `<kind>_v02_walk.png`: 생물마다 자기 칸, 6열, 줄 남·동·북, 발 = 칸 맨 아래 줄. 토끼 144×72, 사슴 240×108, 여우 216×72, 수사슴 264×132, 올빼미 96×72
   - `<kind>_v02_rotations.png`: 같은 칸 4열 남·동·북·서(서 = 동 반전), 발 = 칸 맨 아래 줄. 토끼 96×24, 사슴 160×36, 여우 144×24, 수사슴 176×44, 올빼미 64×24
   - `creatures_v02_anims.gif` 528×480: 줄 = 토끼·사슴·여우·수사슴·올빼미, 칸 남·동·북·서(동 반전) 걷기, 3배, 6장, 프레임당 150ms. 게임에는 생물 프레임 시간이 아직 없다. 플레이어 `WALK_FRAME_TIME` 0.12초는 72px/s 걸음이고 생물은 24~30px/s로 서성여서 조금 느리게 둔 제안값이다
   - `creatures_v02_scale_check.png` 1152×432: 위 1배 띠(남 줄, 동 줄), 아래 4배 두 줄(남, 동). 줄마다 기본 몸 · 이단 · 상인 idle 첫 프레임과 생물 다섯 회전, 빨간 선 = 발 줄. 글자 없음
5. 크기 (px, 외곽선 포함, 걷기는 6장의 범위. 플레이어 = `base_body_v02` idle 남 17×27 · 동 18×29 · 북 19×29, 걷기 키 28~29)

| kind | 칸 | 남 회전 | 남 걷기 W · H | 동 회전 | 동 걷기 W · H | 북 회전 | 북 걷기 W · H | 게임 자리 표시 `hit_radius_px`×2 · `hit_height_px` |
|---|---|---|---|---|---|---|---|---|
| hare | 24×24 | 8×19 | 8 · 17~18 | 19×18 | 19 · 16~18 | 10×20 | 10 · 19 | 16 · 12 |
| deer | 40×36 | 14×25 | 14~15 · 24~27 | 35×29 | 36~37 · 28 | 12×34 | 12 · 34 | 24 · 24 |
| lamp_fox | 36×24 | 16×20 | 16~17 · 20 | 27×21 | 29 · 19~22 | 16×23 | 16 · 23 | 20 · 14 |
| silver_stag | 44×44 | 24×34 | 23~24 · 32~34 | 37×36 | 38~39 · 34~35 | 22×40 | 22 · 41~42 | 24 · 25 |
| ash_owl | 16×24 | 12×19 | 12 · 19~20 | 11×22 | 11 · 22 | 12×21 | 10 · 22 | 16 · 16 |

   - 플레이어(약 28px)와 견주면 토끼 16~20px(약 2/3), 올빼미 19~22px, 여우 19~23px, 사슴 24~29px(남·동, 플레이어와 비슷), 수사슴 32~36px(남·동, 뿔 때문에 플레이어보다 4~8px 큼. 북은 등과 뿔이 위로 겹쳐 40~42px)
   - 게임의 자리 표시 상자보다 다섯 모두 키가 크다: 토끼 +4~8, 사슴 동 +4~5(남 0~3, 북 +10), 여우 +5~9, 수사슴 +7~11(북 +15~17), 올빼미 +3~6. 폭은 동쪽이 상자보다 넓고(토끼 19 대 16, 사슴 36~37 대 24, 여우 29 대 20, 수사슴 38~39 대 24), 남쪽은 토끼(8 대 16)·사슴(14~15 대 24)·여우(16~17 대 20)가 상자보다 좁다. 올빼미는 어느 방향에서도 상자(16)가 그림(10~12)보다 넓다
6. 판정
   - 1배·3배·6배로 봤다(시트 6배, 칸 12배, GIF 3배, scale_check 1배·4배). 1배에서 다섯이 색과 실루엣으로 바로 갈린다. 수사슴은 둘레를 그려 풀빛 위에서 몸과 뿔이 또렷해졌다
   - 걷기 15방향 모두 반복된다(프레임 사이 바뀐 픽셀 수에 튀는 칸이 없다). 반복 지점(5 → 0)이 가장 큰 곳은 사슴 동(몸 기울기)과 여우 동(1px 뜸)인데 끊겨 보일 정도는 아니다. 다만 북쪽 걷기의 리듬(사슴·수사슴·올빼미는 0~2번이 거의 같음, 여우 꼬리)과 여우 남쪽의 미끄러짐(위 2)은 게임 속도로 봐야 한다
   - 올빼미 북쪽은 얼굴이 없는 흰 뒤통수 + 목의 회색 줄 + 날개 끝 + 좌우로 흔들리는 꼬리로 뒷모습으로 읽힌다(회전은 다리가 보이는 뒷모습). 북 3번의 앞모습과 동쪽 붉은 눈은 없어졌다
   - 발: 걷기는 방향마다, 회전은 그림마다 가장 낮은 픽셀이 칸 맨 아래 줄. 가로는 프레임 사이 튐이 없다(무게중심 범위 1.1px 안: 가장 넓은 것은 수사슴 남 1.08px, 여우 북 1.00px)
   - 채택 후보, 사람 확인 전. 게임(M11의 `actors/creature_view.gd` 코드 그림)에 바꿔 끼우는 일은 game/ 쪽에서 따로 한다
7. 남은 흠
   - 올빼미가 흰색이다(설명의 잿빛과 다름). 색을 바꾸지 않았다. 잿빛을 원하면 스크립트로 색만 옮길 수 있다(무료)
   - 올빼미 남쪽 걷기의 아랫몸이 1·2번 오른쪽, 4·5번 왼쪽으로 1~2px 흔들린다. 뒤뚱걸음으로 보고 그대로 두었다. 게임에서 넘어질 듯 보이면 0·3번만 쓰거나 다시 뽑는다
   - 올빼미 북쪽 뒷모습은 무늬 없는 흰색이고, 걷기에서는 꼬리가 다리를 가려 회전(다리 있음) → 걷기로 바뀔 때 다리가 사라진다. 북 3번은 손으로 만든 프레임이고, 5 → 0에서 꼬리가 왼쪽 → 오른쪽으로 건너뛴다(템플릿). 올빼미 동쪽 걷기 눈은 어두운 눈동자 + 아래 호박색이고 회전 동은 갈색 눈동자(#602d09)라 조금 다르다
   - 토끼 남·북 걷기는 실루엣이 거의 움직이지 않는다(안쪽 명암만 바뀜). 게임에서 몸을 1px 들썩이게 하거나 다시 뽑아야 걸음으로 읽힌다
   - 여우 남쪽 걷기도 실루엣이 거의 그대로다(0~5px, 명암만 깜박임). 토끼와 같은 처방(게임의 1px 들썩임 또는 다시 뽑기). 여우 남쪽 그림의 다리·얼굴 옆 빨간 테 선은 원본 그대로 두었다(1배에서 괜찮은지는 사람이 본다. 색을 옮기는 것은 무료 손질)
   - 북쪽 걷기의 리듬: 사슴·수사슴·올빼미 북은 0~2번이 거의 같고 3~5번에서만 움직이며, 여우 북 꼬리는 고르지 않게 흔들린다(위 2, 템플릿). 게임 속도에서 끊겨 보이면 게임 쪽에서 프레임마다 시간이나 순서를 바꾸거나(무료) 다시 뽑는다. 손질은 바꾸지 않았다
   - 사슴 동 5 → 0에서 몸이 기울어 조금 걸린다. 사슴 남쪽은 1배에서 가늘다
   - 여우 꼬리 끝이 크림색이라 "등불"이 보이지 않는다(옅은 금빛으로 칠하는 것은 무료 손질, 사람이 정함). 동쪽 귀에 빨간 점
   - 수사슴 외곽선은 스크립트가 그린 것이라 1px 뿔이 어두운 테를 두른 3px 선이 되어, 1배에서 뿔이 "옅은 상아색"보다 어둡게 읽힌다. 키가 플레이어보다 크다(뿔)
   - 템플릿 그대로의 발: 사슴 남·수사슴 남(최대 2px)·올빼미 남 몇 장은 가장 낮은 픽셀이 바닥 줄 위다(내딛는 다리의 깊이). 여우 동 2~4번은 몸 전체가 1px 뜬다
   - 손으로 고친 곳(`DEER_BLOB`, `OWL_RED_EYE`, `OWL_FACE`, `OWL_N3_TAIL`)은 raw 좌표 표라 raw를 바꾸면 표를 다시 봐야 한다
   - 승인 25회 중 5회가 남았다(이 손질에서는 쓰지 않음). 다시 뽑기 후보는 토끼 남·북, 여우 남, 올빼미 북·남, 여우(등불 꼬리)다. 사람이 그림을 보고 정한다
8. game/에 넘길 것 (game/은 고치지 않았다)
   - 칸이 생물마다 다르다(위 표, 32가 아님). 시트는 줄 남·동·북 × 6열, 서쪽은 동쪽 줄 좌우 반전, 멈춰 있을 때는 회전 그림(또는 걷기 첫 장), 발 = 칸 맨 아래 줄 가운데(축 (W−1)/2)
   - 채택하면 `CREATURES`의 `hit_radius_px`·`hit_height_px`를 그림에 맞춰 다시 정해야 한다(임시값, 사람이 정함). 지금 `test_creatures.gd`가 "상자 키 = 그림 키(세 방향 중 가장 큰 값) ±2px", "상자 폭 ≤ 그림 폭(남·동 중 큰 값) + 2", "토끼 키 < 16"을 보는데, 이 그림으로는(가장 큰 키는 북쪽: 20 · 34 · 23 · 42 · 22px. 올빼미는 동쪽도 22px로 같다) 다섯 모두 키 검사와 토끼 검사가, 올빼미는 폭 검사도 맞지 않는다
   - 걷기 프레임 시간(제안 0.15초), 달아날 때(96~128px/s) 프레임 시간, 시체(지금은 그림을 뒤집음)는 게임 쪽 임시값이다

## PixelLab 17차 (2026-11-21, M12 보스 이단의 지도자, 25회 사용)

슬라이스 M12(PR #84)의 첫 보스 이단의 지도자(● game-concept §6·§12)를 이단과 같은 줄 배치(남·동·북)의 시트로 만들었다. M12는 이단 시트에 붉은 로브·높은 모자·화로 지팡이를 코드로 덧그린 자리 표시를 쓴다. 사람이 견적 20회(48px v3 캐릭터 2회 + 템플릿 걷기·idle·피격·사망 남·동·북 12회 + 휘두르기 v3 3회 + 시전 v3 3회)와 크기 "48px (32px 이단의 1.5배)"를 보고 상한 40회를 승인했다. **25회를 썼고 15회는 쓰지 않았다.** (그 뒤 사람이 다시 뽑기 5회를 승인해 모두 30회, 10회는 쓰지 않음: 아래 "17차 다시 뽑기") 견적보다 5회 많은 것은 둘째 판의 다시 뽑기다(템플릿 피격이 북에서 지팡이를 잃고 동에서 둘째 지팡이를 그려 hurt_v3 북·동 2회. 그중 동은 불 줄기가 나와 시전 동으로 씀. 시전 v3가 엉켜 slam 남·동·북 3회). 걷기 남은 지팡이 시험으로 먼저 혼자 돌려(템플릿이 긴 지팡이를 지키는지 봄) 지팡이가 남는 것을 보고 나머지를 돌렸다. 오케스트레이터가 25회에서 생성을 멈추기로 정했다(다시 뽑기 후보는 아래 9). 잔액 2,000 → 1,998(캐릭터 뒤) → 1,975. 손질 중에는 생성하지 않았다(`get_character`·`get_balance`만, 손질 시작과 끝 모두 잔액 1,975·사용 25). 같은 시각에 PixelLab을 쓴 다른 작업은 없다. 힉스필드는 쓰지 않았다. 생성 도구에 넣은 그림은 우리 그림인 이 캐릭터의 leader_walk 첫 프레임(남·동·북)뿐이다(v3 시작·끝 그림, 아래 3).
생성은 오케스트레이터가 했고 손질은 art 에이전트가 했다. 첫 손질 에이전트가 사용량 한도로 중간에 끊겨, 다음 에이전트가 남은 파일(raw, 스크립트, v02 초안)을 검토해 이어서 마쳤다(아래 5의 "이어받은 손질에서 바꾼 것"). 서쪽은 동쪽 반전(R19).

1. 캐릭터 (2회): `create_character`, `mode: "v3"`(레퍼런스 없음), `size: 48`(48×48 캔버스, 8방향 중 남·동·북만 쓰고 서 = 동 반전), `view: "low top-down"`, `outline: "single color black outline"`, `detail: "medium detail"`, `name: "heretic_leader_v3_v01"` (character 3779a044-d935-4f6d-ab24-9ded137c8ec8, job 9a283162-0fe5-466a-873f-22c95d2894db, group 173dfe0a-ae32-4b2e-aac2-9238cb12ca92, state "Idle") → `boss_leader_v01_rotations.png` (192×48, 남·동·북·서. 서는 생성된 그대로 보관만)
   description: "chibi heretic cult leader boss, about two heads tall with a big head and a broad imposing body, standing upright and menacing, a very tall pointed dark hood rising high above the head, heavy layered robe of charcoal black and deep blood red with a ragged hem, a mantle of pale bone charms across the shoulders, sickly grey skin with thin dark bruise-violet veins, small glowing demon-orange eyes in the hood shadow, gripping in the right hand a tall dark iron staff taller than the body, topped by a small iron brazier burning with demon-orange fire, grim, desaturated ash, bone, blood red and dark violet colours, no blue, no green, no emblem, no symbols"
   - mitre·bishop·priest는 십자가를 부르기 쉬워 일부러 쓰지 않았다(brief 문장 금지)
   - 원본 판정: 높고 굽은 뾰족 두건, 숯빛·피빛 로브, 어깨의 뼈 부적, 주황 눈, 화로 지팡이. 키 45px(캔버스 y 2~46, 두건 끝과 화로 불꽃 끝이 같은 줄. 오케스트레이터 기록의 46px은 bbox 끝 y 47까지 센 값). 남쪽 허리띠에 청록 점 1~2px(idle 남에도). **동쪽은 화로를 얼굴 바로 앞에 든다**(얼굴 자리에 불, 가는 자루가 몸 앞). 동쪽 동작은 모두 이 모습이다
2. 템플릿 (12회, 방향당 1회): `animate_character`, 템플릿 모드, `ai_freedom: 0`, 방향을 하나씩 지정, 남·동·북. 원본은 `boss_leader_v01_<동작>.png` (48칸, 줄 남·동·북)

| 동작 (`animation_name`) | 템플릿 | group | animation id 남 · 동 · 북 | job 남 · 동 · 북 |
|---|---|---|---|---|
| 걷기 (leader_walk) | `walking-6-frames` 6장 | 557cb46a-2ed2-4e59-b593-218baa62bed0 | 889ab089-f084-464f-9460-1fb26178399c · 70a8c31e-d6b3-41d7-a174-929c129990fd · 27161a51-c167-40c1-9f7f-7f9bd1b0acda | 0ad8293d-e7bd-4c4e-8fd1-179b0432eab5(지팡이 시험, 혼자 먼저) · f3daf03c-52df-4d14-83be-2c0cc5fd4875 · 96971813-efac-4771-84d7-010136796bf4 |
| idle (leader_idle) | `breathing-idle` 4장 | d104b41f-0db1-4268-a37c-427ef2cdecee | fc0807a8-58e1-4fd1-89dc-e1bd86ae6530 · 2213023c-236d-47d7-8c73-15eb38160072 · b450d10a-b9df-4b10-a4fb-b6beec121d79 | 0de1c766-85af-480f-ad73-a79eb410b103 · 2e189c1c-d9b8-4d4b-bb42-aafd3602722e · 7b7a5eba-c971-4760-b5de-ab3f2e22fa35 |
| 피격 (leader_hurt) | `taking-punch` 6장 | 06070642-bd6f-4857-8782-ba52d7f3af20 | 410173f8-a407-4bd9-8f0d-6768af41656d · 0c500861-6d18-4fc0-b4f7-00abbb7c89d9 · 4fc6409a-0eed-4242-afcd-e88325dcdf56 | 317c8050-1000-4de4-94cd-9e5fe6032317 · bc74818b-1c2f-4cd9-b5fe-3155580c784c · d5cc5140-b6c2-493a-aeec-388ad76b1c16 |
| 사망 (leader_death) | `falling-back-death` 7장 | a463af75-6dea-4c04-b337-d4412d2b15a4 | 1eb3fafc-fbbb-4d20-9301-74135acc50f6 · 78d84683-be4f-4a02-be44-35a132182198 · e3f3c7d7-c4e5-4df9-9274-a6b2e47b5c44 | 8cc3642e-e113-49d2-95fe-f3e7a93b110d · cc9414fe-957a-4264-a965-d34153eaa59b · 089864a1-6c4f-4498-9ebe-e1cc1d32207f |

   - 템플릿 그림은 키 40~45px(발 맞춤 전)로 회전(45px)보다 작거나 같다. 남쪽 걷기·idle과 북쪽 걷기 몇 장은 두건 끝이 캔버스 윗줄(y=0)에 닿아 잘렸다(이단 13차와 같은 템플릿 흠)
   - 걷기: 남·북 좋음, 여섯 장 모두 지팡이가 있다. 동 0~3번은 회전처럼 얼굴 앞 화로. **동 4·5번은 몸 오른쪽에 긴 검은 창**이 하나 더 나온다(손질로 지움)
   - idle: 세 방향 좋음. 남쪽은 회전처럼 허리띠에 청록 점
   - 피격: 남 좋음. **동은 오른쪽에 작은 불꽃을 얹은 둘째 지팡이**(손질로 지움). **북은 지팡이가 사라지고 두건 끝이 줄어든다**(쓰지 않음, hurt_v3 북으로 바꿈)
   - 사망: 남은 뒤로 넘어지는데 지팡이가 몸 옆에 꼿꼿이 서 있다(꽂아 둔 것처럼 읽힘). 동은 2~4번에서 두건 끝이 곧은 가시가 되고, 누운 장에 머리 쪽 불꽃. 북은 두건이 둥글어지고 화로 불꽃과 함께 눕는다. 한 번 하는 사망으로 세 방향 모두 씀
3. v3 (11회, 방향당 1회): `animate_character`, `mode: "v3"`, `custom_start_frame_url` = 그 방향 leader_walk frame_000(우리 그림을 올림. 업로드 id 남 6bffe5db-6dc5-4e95-bb56-ddb738d08ad7, 동 080d91fa-02d5-40d8-a0f3-1a1966430134, 북 7c2fdeb5-9742-4004-9a6b-97c99bb1aa78), 동·북은 `end_frame_url`도 같은 그림(12·13차 방식). 남은 휘두르기·시전에 끝 그림을 넣지 않았고 slam에는 넣었다. `keep_first_frame` 기본값(첫 장 = 시작 그림). 응답의 생성 캔버스는 남 56×68, 동 48×56, 북 52×68이었고 받은 프레임은 아래 표 크기다(움직임에 맞춰 다시 잰다). 11판 모두 첫 장 안에 걷기 첫 프레임이 픽셀까지 같게 들어 있다(아래 자리는 그 왼쪽 위). 원본은 `boss_leader_v01_<판>.png` (판마다 가장 큰 캔버스 칸, 프레임은 칸 왼쪽 위, 줄 남·동·북. hurt_v3은 줄 동·북)

| 판 (`animation_name`, frame_count) | 방향 | job | animation | 받은 캔버스 · 시작 그림 자리 | 판정 |
|---|---|---|---|---|---|
| leader_cleave (8, 9장) | 남 | a3ecc2fc-aeec-480b-847e-9029a1098c45 | cc980f4b-36e1-4f31-9352-8e54fef821d5 | 68×68 · (10, 10) | 채택(공격 남). 1번 조금 들고 2번 지팡이를 얼굴 앞으로 세움(머리 위 왼쪽에 붉은 점 20·10px, 지움), 3~7번 지팡이를 오른쪽으로 수평으로 뻗어 끝에 불. 넓게 휘두르기보다 옆으로 내지르기에 가깝다. 8번은 지팡이가 사라지고 손에 불만(끝 그림 없이 만든 방향, 시작 그림으로 바꿈) |
| | 동 | 2ee36448-a0ad-456a-8b0c-35a5bb4e65e8 | 062d5876-9f44-46e5-8da5-32800af71e99 | 56×60 · (4, 6) | 채택. 2번 화로를 가슴 앞으로 당기고 3~5번 앞아래로 휘두른 뒤 6~7번 돌아옴. 옆모습 유지 |
| | 북 | 3f6b5e49-323d-4a10-a93d-fe66545c245c | a70064b5-d1fc-4d21-9a98-aa1d10995685 | 56×68 · (4, 10) | 채택. 2번 화로를 머리 뒤로 들어(두건 옆에 불끝만) 3~5번 왼쪽으로 휘두르고 돌아옴. 뒷모습 유지 |
| leader_cast (8, 9장) | 남 | 9418bc0d-3617-49ee-8409-825ed15f0e41 | ee16e43c-ae2e-4cf5-99d9-ed6b46a3d53a | 72×76 · (12, 14) | 1~3번만 채택(시전 남의 예고: 지팡이를 머리 위 왼쪽으로 들어 올리고 두건 옆에 불 꼬리). 4~8번은 불이 왼쪽·오른쪽으로 건너뛰어 엉킴 |
| | 동 | a682f26b-012b-4bcf-b430-7b66c13eefd2 | af54d443-3762-4e4a-8f32-0852007e7bb3 | 48×60 · (0, 6) | 버림. 지팡이가 길고 가는 막대로 바뀌고 불은 얼굴에 남음 |
| | 북 | 88977e0e-bf72-4953-99f2-620e6554aa1b | ec4195cc-fb0e-4191-9df3-a90ccfd9cf33 | 52×68 · (2, 10) | 버림. 대부분의 장에서 지팡이가 없음 |
| leader_hurt_v3 (6, 7장) | 북 | e842e12d-3948-4174-9446-d11286123298 | 3fb30a95-94ec-44de-b041-6b2a53346e74 | 52×68 · (2, 10) | 1·5번 채택(피격 북). 1번 몸이 기울며 화로가 두건 오른쪽 뒤로 내려가고, 5번 왼팔을 내밀며 휘청인다. 2~4번은 지팡이가 두건 왼쪽으로 넘어가 쓰지 않음(게임이 맞을 때 보여 주는 열에서 지팡이가 좌우로 건너뛴다). 두건 끝은 남는다. 지팡이는 1·5번 모두 화로 머리만 오른쪽 어깨 위에 남고 자루가 그려지지 않았다(idle·걷기 북은 땅까지 닿는 자루가 있다. 검토에서 찾음) |
| | 동 | d7829d52-ad75-440e-8f2b-5d831bf510b7 | 16db8ba8-9fa2-4d7b-9bb8-fd455d5dd3ca | 52×56 · (2, 4) | 움찔하지 않고 1~5번 가슴 앞에서 앞으로 **불 줄기**를 뿜었다(몸은 그대로). 피격이 아니라 시전 동으로 채택 |
| leader_slam (8, 9장) | 남 | b6f1aba4-f86f-4e90-af0a-34ca52f0613b | d640a79a-9805-4ced-8252-f2773720e857 | 56×72 · (4, 12) | 3~6번 채택(시전 남). 1~2번은 조금만 듦. 3번 오른쪽 앞에 큰 흰 불기둥(지팡이가 사라짐), 4~6번 지팡이를 오른쪽 아래로 기울여 끝의 땅에 불. 불타는 땅·불덩이로 읽힘 |
| | 동 | 5c83649c-4dee-4ade-b916-541be2b13f50 | 2e09f80a-98f6-4432-af37-f3c98fdfcbda | 48×60 · (0, 6) | 버림. 회색 갈퀴 같은 것이 나오고 불은 얼굴에 남음 |
| | 북 | a81fab05-94d6-4833-8330-093cb636f416 | 310f4c34-127b-4ac0-a846-2d0217d8ecd9 | 56×72 · (4, 12) | 1~7번 채택(시전 북). 2번 머리 위로 불 호가 시작, 3번 몸을 감싸는 큰 주황 초승달, 4~5번 불 고리 조각과 발치의 화로, 6~7번 화로가 돌아옴 |

   - group: leader_cleave 393bbb59-fcfc-42e7-8d43-ce84e2e31692, leader_cast 89bf8b1a-af2a-4700-b8c1-4ec95384f256, leader_hurt_v3 e4901626-e9b1-45ab-a5cd-d4dd05cdf37c, leader_slam 7cae6223-24f1-4f53-a122-f9f45f5a0c20. 버린 판도 계정과 raw 파일에 남아 있다
   - action_description (세 방향 같은 글)
     - leader_cleave: "swinging the long staff in one wide heavy horizontal sweep in front of the body like a club, then returning to a ready stance"
     - leader_cast: "raising the long staff high overhead with both hands, then thrusting it forward sharply as if casting, then lowering it back to a ready stance"
     - leader_hurt_v3: "flinching backward from a heavy hit while keeping hold of the staff, then recovering to a ready stance"
     - leader_slam: "lifting the long staff straight up high beside the body, then slamming its end down hard onto the ground in front, then standing ready again"
   - 끝 그림을 넣은 판의 끝 장은 시작 그림과 19~53px만 다르다(같은 자세). 나머지 장은 75px 이상(대부분 300px 이상) 다르다(시작 그림에 가까운 자세도 다시 그림)
   - 요령: "casting" 동작 글은 v3가 지팡이·불을 엉키게 그렸고, 땅을 내리치는 동작(slam)과 움찔하는 동작(hurt)이 오히려 불 효과(불기둥·불 고리·불 줄기)를 그렸다. 48px에서는 화로가 손을 따라 자리를 바꾸며 지팡이가 사라지는 장이 많다
4. 판 고르기 (1배·3배·8배로 봄. 생성 때 판정의 제안(시전 남 = slam 남, 동 = hurt_v3 동, 북 = slam 북, 피격 북 = hurt_v3 북)을 바탕으로 하고, 다른 곳(시전 남 잇기, 시전 동 예고 두 장, 피격 북 1·5번만)은 아래에 이유와 함께 적음)

| 시트 | 남 | 동 | 북 |
|---|---|---|---|
| idle · 걷기 · 사망 | 템플릿 | 템플릿 (걷기 4·5번 창 지움) | 템플릿 |
| 피격 | 템플릿 | 템플릿 (6장 모두 둘째 지팡이 지움. 지운 뒤 쥔 주먹만 남아 6장 다 씀) | hurt_v3 북 1, 5, 5, 1, 1 + 시작 그림 (템플릿 북은 지팡이가 사라져서. 화로가 오른쪽에 있는 장만. 이 두 장도 자루는 없고 화로 머리만) |
| 공격 (휘두르기) | cleave 남 1~7 | cleave 동 1~7 | cleave 북 1~7 |
| 시전 (불덩이·불바닥) | cast 남 1~3(예고) + slam 남 3~6 | 예고 두 장(hurt_v3 동 1번의 줄기를 손 둘레로 줄임, 손질) + hurt_v3 동 1~5 | slam 북 1~7 (cast 북은 지팡이가 없어서) |

   - 공격과 시전이 방향마다 다르게 읽힌다: 공격은 지팡이·화로 자체를 휘두르고(불은 화로에만), 시전은 몸에서 떨어진 불(불기둥·땅의 불·불 줄기·불 고리)이 나온다. 예고 그림(맞는 열 바로 앞 열)도 다르다: 공격 남 = 지팡이를 얼굴 앞에 세움 / 시전 남 = 머리 위 왼쪽으로 높이 듦, 공격 동 = 화로를 가슴 앞으로 당김 / 시전 동 = 손 둘레에 모이는 불, 공격 북 = 화로가 머리 뒤 / 시전 북 = 머리 위의 불 호
   - 시전 남을 두 판에서 이은 까닭: slam 남 1~2번은 거의 움직이지 않아 예고가 없고, cast 남 1~3번은 지팡이를 머리 위로 드는 예고가 또렷하다. 잇는 곳(cast 3 → slam 3)에서 지팡이가 사라지는 것은 slam 자신의 2 → 3과 같다
   - 시전 동의 예고: hurt_v3 동은 1번부터 줄기가 나와 예고가 없어서, 1번의 불꽃 마스크 중 줄기 뿌리 (32, 31)(raw 좌표)에서 반지름 2.5px · 4.5px 밖의 줄기 픽셀(상자 x 28~51, y 24~40 안, 69 · 48px)을 지운 두 장을 1·2열에 두었다(손에 모이는 불이 커짐). 손으로 만든 장이다
5. 손질 (무료, `uv run -q --python 3.14.6 --script tools/art/boss_leader.py`, 고정 버전은 `tools/art/boss_leader.py.lock`(`uv lock --script`로 만든 것, heretic.py.lock과 바이트까지 같음). 또는 `uv run -q --python 3.14.6 --with pillow==11.3.0 --with numpy==2.3.3 python -I tools/art/boss_leader.py`. 두 명령 모두 결과 16개 파일을 같은 md5로 만든다(두 명령으로 돌려 확인. 다시 뽑기 뒤로는 v03 13개를 더해 29개: 아래 "17차 다시 뽑기" 4). raw는 `get_character`가 알려 주는 캐릭터 zip(인증 없음, 172장. 다시 뽑기 뒤로는 213장)을 풀어 `boss_leader.py raw <푼 폴더>`로 묶었다(픽셀은 옮기기만. 다시 받은 zip으로 묶어도 같은 md5이고, 쓰는 168장(회전 남·동·북·서 4장 + 동작 164장. 대각선 회전 4장은 묶지 않음. 다시 뽑기 41장은 아래 "17차 다시 뽑기" 3)이 프레임마다 픽셀까지 같은 것을 따로 확인)
   - 지우기 (raw 좌표 상자 표 `ERASE`): 걷기 동 4·5번의 긴 검은 창(102 · 97px, 창을 쥔 주먹은 남김), 피격 동 0~5번의 둘째 지팡이와 그 불꽃(99~117px, 쥔 주먹은 남김). 걷기 동 5번은 창의 왼쪽 외곽선(raw x 30, y 6~12), 피격 동 0번은 둘째 사발의 왼쪽 외곽선(raw x 34, y 9~12)까지 지운다(검토 전에는 상자가 1열 모자라 얼굴 앞 불꽃 오른쪽에 1px 검은 세로줄이 남았다)
   - 떨어진 덩어리 (`DETACHED`): 공격 남(cleave 남) 2·3번 머리 위 왼쪽의 붉은 점(20 · 10px)
   - 떨어진 점: 2px 이하 8방향 덩어리를 지움(불티 등, 39장에서 모두 61px)
   - 불꽃 마스크 (raw 색으로 정한 규칙, `fire_mask`): 씨앗 = 밝은 주황·노랑(색상 15~75°, 채도 ≥ 0.45, HLS 밝기 ≥ 0.5) 4px 이상 덩어리. 붉은 가장자리(색상 350~20°, 채도 ≥ 0.35, 밝기 ≥ 0.3)와 씨앗 색은 2겹, 흰빛·옅은 노랑 심(밝기 ≥ 0.78)은 3겹까지 넓힌 뒤 마스크에 이어진 심은 몇 겹이든 채운다(slam 남 3번 불기둥의 큰 흰 심). 6px보다 작은 마스크 덩어리는 뺀다. 끝으로 씨앗에서 먼 불 조각(불 고리·불 꼬리): 붉은·주황 불빛(색상 < 40° 또는 ≥ 340°, 채도 ≥ 0.35, 밝기 ≥ 0.3) 덩어리 중 5px 이상이고 1/3 이상이 투명에 닿는 것. 옷의 붉은 장식은 원본 외곽선 안이라 투명에 닿지 않는다. 그래서 눈·가슴 보석·옷 장식은 불꽃이 아니고, 화로 불꽃·불 줄기·불기둥·땅의 불·불 고리는 불꽃이다
   - 땅의 불 (`ground_fire`, 동작 칸의 v3 프레임만, 칸에 놓은 뒤): 발 줄(y 53) 아래의 불꽃 아닌 픽셀 중 raw 색이 불빛(색상 < 75° 또는 ≥ 340°, 채도 ≥ 0.2, HLS 밝기 ≥ 0.3)인 것을 불꽃으로(마스크에 넣고 위 L* 띠 색). 발 줄 아래에는 몸이 없고 지팡이 끝·떨어진 화로는 어둡거나 잿빛이라 걸리지 않는다. 위 규칙의 크기 문턱(불 조각 5px)보다 작은 불 고리 조각·노란 불티가 외곽선 검정이나 촛불 금빛 #f4c95d가 되던 것(검토에서 찾음: 시전 북 5열의 떠 있는 3px 검은 ㄱ자 등). 시전 남 4·5열 2 · 7px, 시전 북 4·5·6열 2 · 13 · 1px, 모두 25px
   - 색: 불꽃은 ● brief §5.7 R49 "이단 쪽 불의 색 = 악마 주황(candB)"과 `config.gd`의 "The boss's fire is the same colours"에 맞춰 04-env candB 불꽃과 같은 넷만 쓴다. raw L* 띠: 60 이상(흰빛·노랑·주황 심) #ff7a1a, 46~60 #c8321f, 34~46 #8f1a1a, 그 아래 #5c1010. 나머지는 묶음별 사다리에서 L*가 가장 가까운 색: 외곽선 #1a1714, 숯빛 옷 #2a2027 #3a2c37 #4d3d49 #61515d #7f7580(이단 옷 사다리 + 한 칸), 잿빛 #2f2b29~#b0aaa3(쇠 화로·자루, 푸른 회색과 청록 점), 창백한 피부 #61515d #7f7580 #a69da6 #ccc5c9(얼굴의 밝은 분홍빛 흰 회색 포함), 피빛 #2a0808 #5c1010 #8f1a1a #c8321f(§4 악마 줄), 보라 맥 #3b1f4d #5e2d7a, 녹 #4a1c16 #7a2f20 #a3492c, 뼈 #a39c8c #d8d2c0, 작은 불빛 #ff7a1a(주황 눈·가슴 보석: 밝은 빨강·주황과 이어진 덩어리가 4px 이하일 때만. 더 크면 옷 장식 줄이라 피빛) · #f4c95d(옅은 금빛 장식). 시트마다 18~24색. 어두운 색 중 B > R+5는 보라 맥 #3b1f4d 하나뿐이고 남쪽 허리띠의 청록 점은 잿빛이 됐다. raw → 결과의 L* 차이가 15를 넘는 것은 불꽃(흰빛 심 −30 등, candB에 더 밝은 색이 없음)과 불꽃 아닌 8px뿐(주황 장식 점)
   - 칸 (그림은 1배 그대로, 4의 배수): 몸 칸 56×48(idle·걷기·피격·사망·회전. 모든 프레임이 든다. 사망 북 누운 장이 가장 넓어 x 4~51), 동작 칸 64×64(공격·시전), 몸 칸을 (4, 6)에 둔 좌표라 동작 칸의 발 줄 y = 53, 가운데 축 x = 31.5(몸 칸 27.5). 이단의 "32 프레임을 64칸 (16, 16)에, 발 y=47"과 같은 방식이고, 발 아래 10줄은 땅의 불·불 고리 자리(시전 남 6px, 북 8px까지 내려감)
   - 발 맞춤: 걷기·idle은 방향마다 모든 프레임 중 가장 낮은 픽셀, 피격·사망은 첫 프레임의 가장 낮은 픽셀을 칸 맨 아래 줄에(칸 밖으로 나가는 프레임만 올림, heretic.py와 같음), 회전은 그림마다. v3 프레임은 첫 장 속 걷기 첫 프레임 자리를 찾아 그 발이 칸 맨 아래 줄(동작 칸 y 53)에 오게 둔다. v3 동작의 첫 열·끝 열과 피격 북 끝 열은 손질한 걷기 첫 프레임(시작 그림)이다
   - 가로 맞춤: 방향마다 걷기 6장의 **몸** 무게중심 평균(가장 낮은 픽셀에서 위로 18줄의 불꽃 아닌 픽셀, 지팡이 열은 뺌: 남 raw x ≤ 13, 북 raw x ≥ 34. 동은 지팡이가 얼굴 앞이라 빼지 않음)을 칸 축 27.5에 둔다. raw 몸 가운데 남 25.80, 동 20.79, 북 22.82 → 옮김 남 +2, 동 +7, 북 +5(모든 시트에 같은 값). 지팡이까지 넣은 무게중심으로 맞추면 남쪽 몸이 4px 오른쪽, 북쪽은 3px 왼쪽에 서서 남↔북으로 돌 때 몸이 7px 튀고 게임의 발 점·히트 상자가 몸 옆에 놓인다. 결과 몸 무게중심 idle 남 27.3~27.5 · 동 27.3~27.6 · 북 26.8~26.9, 걷기 남 27.7~28.3 · 동 27.3~28.3 · 북 27.6~28.2(서 = 동 반전 때 1.6px 안)
   - 두건 끝: raw 윗줄(y=0)에 닿아 잘린 템플릿 프레임 18장(걷기 남 6장, 걷기 북 0~2, idle 남 0·1·3, idle 북 1, 피격 남 2·3, 사망 남 2, 시작 그림 남·북)에 잘린 덩어리보다 2px 좁은 줄을 한 줄 더하고(두건이 기운 쪽으로) 외곽선이 닫는다. 모두 28px. 뭉툭한 끝이 될 뿐 회전의 굽은 끝은 살리지 못한다
   - 외곽선: 불꽃 아닌 실루엣 가장자리가 어두우면(L* < 30) 그 자리를, 밝으면 바깥 1px를 #1a1714로(774px 바꿈, 1080px 더함). 칸 경계·발 줄 아래로는 더하지 않는다. 불꽃은 외곽선을 두르지 않는다(04-env 불꽃처럼). 결과는 모든 시트에서 불꽃 아닌 실루엣 가장자리 100%가 외곽선 색
   - 불꽃 마스크 시트(`<시트>_emissive.png`): 같은 크기, 불꽃 픽셀만 A=255, RGB = 빛 세기(#ff7a1a 205, #c8321f 150, #8f1a1a 100, #5c1010 60. 04-env `flame_heretic_*_candB_v01_emissive`와 같은 값). 어두운 던전에서 이 픽셀만 그림자 없이 그리고 그 둘레에 빛을 둘 수 있다. 주황 눈·가슴 보석은 불꽃이 아니라 마스크에 넣지 않았다(어둠에서는 몸과 같이 어두워진다)
   - 이어받은 손질에서 바꾼 것(첫 에이전트의 초안을 검토해서): 불꽃 사다리에 있던 촛불 금빛 #f4c95d·상아 #efe3c6 심을 빼고 candB 넷으로(R49. 시전 남 불기둥이 크림색 덩어리였다), 주황 눈이 #c8321f로 꺼지던 것(L*가 가장 가까운 색이 피빛이었다)을 #ff7a1a로, 옅은 금빛이 녹 #a3492c로 가던 것, 얼굴의 밝은 면이 크림빛 뼈 색이던 것을 피부로, 가로 맞춤을 지팡이 뺀 몸으로(위), 끝 열 규칙(첫 판은 공격 남만 시작 그림이고 동·북은 생성된 끝 장이었다)을 세 방향 모두 시작 그림으로, 시전 동의 예고 두 장, 피격 북의 열(지팡이가 좌우로 건너뛰지 않게), 불 조각·심 채우기(시전 북의 불 고리와 slam 남 불기둥의 흰 심이 마스크 밖이었다), 맞는 열 후보, GIF의 예고 붙잡기
   - 검토 반영(같은 날, 다른 에이전트의 검토, 생성 없음): `ERASE`의 걷기 동 5번·피격 동 0번 상자를 1열 넓힘(위 지우기), 땅의 불(위), 기록 고침(피격 북의 자루, 다시 뽑기 까닭, 시전 남 4~7열의 웅크림, 크기 표 사망 남). 바뀐 파일은 `boss_leader_v02_walk.png`·`_hurt.png`·`_cast.png`·`_cast_emissive.png`·`_anims.gif`뿐이고 나머지 11개는 md5 그대로
6. 결과 파일 (03-pixel)
   - raw (받은 그대로): `boss_leader_v01_rotations.png` 192×48, `_walk.png` 288×144, `_idle.png` 192×144, `_hurt.png` 288×144, `_death.png` 336×144, `_cleave.png` 612×204, `_cast.png` 648×228, `_slam.png` 504×216, `_hurt_v3.png` 364×136(줄 동·북). 쓰지 않은 판(cast 남 4~8·동·북, slam 동, 템플릿 피격 북)도 남겼다
   - `boss_leader_v02_idle.png` 224×144(4열), `_walk.png` 336×144(6열), `_hurt.png` 336×144(6열), `_death.png` 392×144(7열): 몸 칸 56×48, 줄 남·동·북, 발 y=47, 축 x=27.5
   - `boss_leader_v02_attack.png`·`_cast.png` 576×192: 동작 칸 64×64 9열(첫 열 = 시작 그림, 재생은 1열부터, 끝 열도 시작 그림), 줄 남·동·북, 몸 칸을 (4, 6)에 둔 좌표, 발 줄 y=53. 프레임 수는 이단 공격과 같다(8장 + 첫 열)
   - `boss_leader_v02_rotations.png` 224×48: 남·동·북·서(서 = 동 반전)
   - 위 7장마다 `_emissive.png` (같은 크기)
   - `boss_leader_v02_anims.gif` 1152×768: 줄 남·동·북·서(반전), 칸 idle·걷기·공격·시전·피격·사망, 3배, 게임 이단의 틱 시간(idle 12, 걷기 7, 공격·시전 6, 피격 3, 사망 6틱, 60틱/초). 공격·시전은 게임 `boss_sim.attack_frame`처럼 맞는 열 앞 열을 예고 동안 붙잡는다(공격 = 휘두르기 telegraph 36틱, 시전 = 불덩이 telegraph 42틱). 피격·사망은 끝 장에서 0.5·0.7초 머문 뒤 다시. 336틱(5.6초) 반복, 111장
   - `boss_leader_v02_scale_check.png` 672×468: 위 1배 띠(남 줄, 동 줄), 아래 4배 두 줄(남, 동). 줄마다 기본 몸 · 이단 · 상인 · 보스의 idle 첫 프레임, 빨간 선 = 발 줄. 글자 없음
7. 크기 (px, 외곽선 포함, 발 줄 위의 키. 폭은 지팡이 포함, 괄호는 지팡이 열을 뺀 몸만)

| 동작 | 남 키 · 폭 | 동 키 · 폭 | 북 키 · 폭 |
|---|---|---|---|
| idle | 40~41 · 35~36 (26) | 41 · 23 | 41~43 · 35~37 (26~27) |
| 걷기 | 42 · 36~38 (26~27) | 40~41 · 21~25 | 42~45 · 32~34 (24~25) |
| 피격 | 41~43 · 36~40 | 38~41 · 27~35 | 41~43 · 29~34 |
| 사망 | 40~44 · 33~39 (뒤로 넘어지지만 누운 장이 없다: 지팡이를 빼도 끝 장들의 몸 키 40~41) | 23~43 · 21~37 (누우면 23) | 22~43 · 32~46 (누우면 22) |
| 공격 | 41~42 · 33~41 | 39~41 · 22~35 | 38~43 · 24~34 |
| 시전 | 36~44 · 34~38 (땅의 불이 발 줄 아래 6px) | 38~40 · 22~36 | 39~43 · 26~34 (불 고리가 발 줄 아래 8px) |
| 회전 | 45 · 42 | 45 · 25 | 45 · 40 |

   - 가장 큰 그림: 서 있는 그림은 키 45(회전 세 방향, 걷기 북 두건이 흔들리는 장), 동작까지 넣으면 시전 남·사망 남 44, 폭은 사망 북 누운 장 46. 가장 높은 것은 어느 방향에서나 두건 끝이다(화로 불꽃은 두건보다 낮다)
   - 이단 idle 키 28~30 · 폭 19~20, 걷기 29 · 18~21. 플레이어(기본 몸 idle) 26~29 · 17~19. 보스 idle은 이단의 약 1.4배 키(41 대 29), 몸 폭 약 1.3배(26 대 19~20), 지팡이까지 폭 약 1.8배. 1배에서 이단·플레이어보다 확실히 크다(scale_check)
   - 게임의 보스 히트 상자(`Config.BOSS` `hit_radius_px` 10 → 폭 20, `hit_height_px` 40, `melee_bonus_px` 4)는 코드 그림 자리 표시에 맞춘 값이다. M11a 규칙(높이 = 가장 큰 그림 ±2, 폭 ≤ 가장 넓은 서 있는 그림 + 2)으로 보면 높이는 43~47이어야 하는데 40이다(가장 큰 그림 45보다 5 낮고, idle 남·동 40~41과는 맞고 idle 북 43보다 3 낮음). 폭 20은 규칙 안이지만 몸(23~27)보다 3~7px 좁아 로브 가장자리·지팡이를 스치는 화살은 빗나간다. 값은 임시값이라 사람이 정한다(제안: 높이 44~45, 반경 12~13. 게임 단계 `feat/boss-art`가 M11a 규칙으로 높이 45 · 반경 13으로 맞췄다. 남·북에서는 지팡이와 화로가 그 상자 밖이다: game/README "M12 보스 그림")
8. 판정 (1배·3배·6배·8배로 봄: scale_check와 시트·어두운 미리보기를 원래 크기(1배)로, 시트 3·4배, 칸 5·6·8·12배, GIF 3배. 어두운 던전 미리보기 = 몸 × 0.35 + 마스크 픽셀은 그대로)
   - 1배에서 지도자로 읽힌다: 이단보다 1.4배 크고, 높은 뾰족 두건·숯빛과 피빛 로브·화로 지팡이·주황 눈으로 이단(잿빛 두건·보라 눈)과 갈린다
   - 공격과 시전이 갈린다(4의 표). 예고 그림(붙잡는 열)에 공격은 휘두를 지팡이·화로가, 시전은 몸 밖의 불이 모이는 모습이 보인다. GIF에서 예고 동안 멈춘 장이 읽힌다
   - 걷기 세 방향 모두 반복된다. 몸의 가로 자리가 프레임 사이 1px 안이고, 발은 남 y=47, 동 47(4·5번 46), 북은 1·2번 47, 0·3번 45, 4·5번 46(템플릿이 디딤발을 아래로 그림)
   - 어두운 던전 미리보기에서 화로 불꽃·불 줄기·불기둥·불 고리가 모두 마스크 안이라 밝게 남고, 몸은 어둠에 묻힌다(게임의 보스 불빛 `BOSS_FIRE_LIGHT_*`가 둘레를 밝힌다). 마스크 밖으로 남은 불은 없다: 발 줄 아래의 작은 불 조각·불티도 땅의 불 규칙으로 마스크 안이고, raw 불빛 픽셀이 외곽선 검정이 된 것은 0이다(검토 전에는 13px 이상). 시전 북 5열 불 고리 아래쪽의 어두운 2px(raw 채도가 낮은 회색빛 분홍 #86566e·#937b72)은 불빛이 아니라 외곽선 색으로 남는다
   - 동쪽의 얼굴 앞 화로: 1배와 어두운 미리보기에서 동쪽(과 서쪽) 보스는 "불타는 머리"의 두건 쓴 몸으로 읽힌다. 얼굴은 동쪽에서 한 번도 보이지 않는다. 캐릭터 자체의 모습이라 받아들였다(남은 흠)
   - 지운 창·지팡이의 찌꺼기는 없다(검토에서 걷기 동 5번·피격 동 0번의 얼굴 앞 불꽃 오른쪽에 남은 1px 검은 세로줄을 찾아 지움). 걷기 동 4·5번에는 창을 쥐던 주먹이 가슴 높이에 남아 팔을 앞으로 흔드는 걸음으로 읽힌다(3 → 4에서 손이 앞으로 나옴)
   - 채택 후보, 사람 확인 전. 게임(M12 `combat/boss_sim.gd`·보스 그림 자리 표시)에 바꿔 끼우는 일은 game/ 쪽에서 따로 한다
9. 남은 흠
   - 동쪽 동작은 모두 화로가 얼굴 앞이다(캐릭터 생성의 모습). 바꾸려면 동쪽만 다시 뽑아도 캐릭터 회전과 맞지 않아 새 캐릭터가 필요할 수 있다
   - 템플릿이 두건 끝을 잘라 걷기·idle·피격·사망과 v3 시작 그림의 두건이 회전 그림(굽은 뾰족 끝, 키 45)보다 뭉툭하다. 1~2px 손질만 했다
   - 걷기 북은 두건 키가 42~45로 흔들리고, 0·3번은 발이 y=45(4·5번 46)라 걷기 북 0번이 공격·시전·피격 북의 시작 그림(발 y=47)보다 2px 위다(걷기 → 공격 북에서 2px 내려앉음)
   - 사망 남은 지팡이가 몸 옆에 꼿꼿이 서 있다. 사망 동은 2~4번 두건 끝이 곧은 가시이고, 로브 장식 줄이 다른 동작보다 밝은 주황빛 빨강이다(원본 그대로)
   - 공격 남은 넓은 휘두르기보다 오른쪽으로 내지르기이고, 7열(지팡이 수평) → 8열(시작 그림, 지팡이 세움)에서 지팡이가 건너뛴다(원본 8번은 지팡이가 없음)
   - 시전 남은 두 판을 이었고 4열(slam 3번)에서 지팡이가 사라진다. 불기둥은 candB에 더 밝은 색이 없어 #ff7a1a 덩어리에 붉은 테다
   - 시전 남 4~7열(slam 남 3~6번)은 몸을 웅크려 밑단 폭이 15~17px로 좁고(1~3열 23~25px), 5~7열은 키도 5~6px 낮다(두건 끝 y 12 → 17~18). 8열(시작 그림)에서 다시 선다. 내리치는 웅크림으로 읽히고 깨진 장은 아니다. 게임은 화염 일제의 타격 4·5열을 보인다
   - 시전 동 1·2열은 손으로 줄인 장이다. 불 줄기는 화로가 아니라 가슴 앞에서 나오고 화로는 얼굴 앞에 그대로 있다
   - 시전 북의 붙잡는 열(2열)에 이미 머리 위 불 호가 있고, 3~5열에서 지팡이가 사라지고 화로가 발치로 간다
   - 피격 북은 hurt_v3의 1·5번 두 장으로 짠 열이라 움직임이 작다(기울고 휘청임, 두 장의 실루엣 IoU 0.93). 지팡이를 왼쪽으로 넘기는 2~4번은 쓰지 않았다. 두 장 모두 지팡이 자루가 없고 화로 머리만 오른쪽 어깨 위에 떠 있어, 땅까지 닿는 자루가 있는 idle·걷기 북에서 맞으면 자루가 사라진다(폭 29~31px, idle 북 35~37·시작 그림 34)
   - 불꽃에 흰빛·노랑 심이 없다(원본에는 있었다). 더 밝은 심(예: #f4c95d)을 넣으면 믿음 쪽 촛불 금빛과 섞이므로 사람이 정한다
   - 다시 뽑기 후보(남은 15회, 사람이 그림을 보고 정함. 동쪽 화로를 뺀 다섯을 5회로 다시 뽑았다: 아래 "17차 다시 뽑기"): 동쪽 얼굴 앞 화로(캐릭터 모습이라 새 캐릭터가 필요할 수 있음), 피격 북(움찔, 자루까지), 공격 남(넓은 휘두르기), 시전 남(지팡이를 든 채 땅에 불, 웅크리지 않음), 사망 남(지팡이가 서 있음), 시전 동(불 줄기가 얼굴 앞에서 약 14px밖에 나가지 않아 1·2배에서 휘두르기 동과 비슷하다: game/README "M12 보스 그림")
   - 다시 뽑기 견적(이 판의 영수증 기준: 캐릭터 2회, 템플릿 방향당 1회, v3 방향당 1회): 피격 북·공격 남·시전 남·시전 동은 v3 1회씩, 사망 남은 템플릿 1회(또는 v3 1회)라 다섯 모두 5회로 남은 15회 안이다. 동쪽 화로를 새 캐릭터로 바꾸면 회전이 바뀌어 모든 동작을 다시 만들어야 해서 캐릭터 2 + 템플릿 12 + 휘두르기·시전 v3 6 = 20회 이상이라 남은 15회를 넘는다(새 승인이 필요하다). 동쪽만 v3로 다시 뽑아도 시작 그림(걷기 첫 프레임)이 화로를 얼굴 앞에 들고 있어 같은 모습이 나오기 쉽다
   - 게임 히트 상자(높이 40, 폭 20)가 그림(키 40~45, 몸 폭 23~27)과 맞지 않는다(위 7. 게임 단계가 45 × 26으로 맞춤)
   - 손으로 고친 곳은 raw 좌표 표(`ERASE`, `DETACHED`, `CHARGE_*`, `STAFF_CUT`)라 raw를 바꾸면 표를 다시 봐야 한다. 프레임이 칸 밖으로 나가면 스크립트가 멈춘다
   - `boss_leader_v02_anims.gif`가 1.8MB다(줄 넷 × 칸 여섯, 111장)
10. game/에 넘길 것 (game/은 고치지 않았다)
   - 칸이 이단과 다르다: 몸 칸 56×48(발 = 맨 아래 줄, 축 x 27.5), 동작 칸 64×64(몸 칸이 (4, 6), 발 줄 y 53, 축 x 31.5). 줄 남·동·북, 서쪽은 동쪽 줄 좌우 반전. 프레임 수와 첫 열은 이단과 같다(`HereticSim.FRAME_COUNTS` 6·4·8·6·7, `FIRST_COLUMN` 0·0·1·0·0)
   - 피격은 `boss_sim.frame()`이 맞을 때 0~2열(번쩍임 6틱 동안), 기절 동안 1열(`SKILL_STUN_FRAME`)만 보여 준다. 세 방향 모두 이 열에서 지팡이가 같은 쪽에 있다(북은 그래서 hurt_v3 1·5번만 씀)
   - 시전은 새 동작 시트다(지금 보스는 이단의 공격 하나로 세 공격을 그린다). 휘두르기 = attack, 불덩이·불바닥 = cast로 나누면 예고 그림이 공격마다 다르다
   - 맞는 열 후보(○): 공격 남 3 · 동 3 · 북 3, 시전 남 4 · 동 3 · 북 3(`HIT_COLUMN`. v03의 후보는 아래 "17차 다시 뽑기" 7). 지금 `boss_sim`은 이단의 `HERETIC_HIT_COLUMN`(남 3 · 동 4 · 북 5)을 쓰는데, 그러면 예고 동안 붙잡는 열(동 3 · 북 4)이 이미 휘두르는 장이라 보스 표가 따로 있어야 예고 그림이 맞다
   - 불꽃은 `_emissive.png`의 픽셀만 그림자 없이(unshaded) 그리면 어두운 던전에서 화로·불이 빛난다(04-env candB 불꽃과 같은 값 형식). 보스 불빛의 자리는 방향마다 화로 자리가 달라(남 왼쪽 위, 동 얼굴, 북 오른쪽 위) 마스크의 가운데를 따라가게 할 수 있다
   - 채택하면 `Config.BOSS`의 `hit_radius_px`·`hit_height_px`를 그림에 맞춰 다시 정해야 한다(위 7, 임시값, 사람이 정함)

### 17차 다시 뽑기 (2026-11-21, 5회 사용)

사람이 17차 판(v02)과 다시 뽑기 후보(위 9)를 보고 "다시 뽑기 5회 진행하고"라고 승인했다. 승인한 상한 40회 안이라 **17차 25회 + 5회 = 30회를 썼고 10회는 쓰지 않았다**(새로 묻기 전에는 쓰지 않는다). 다섯 판은 위 9의 후보 중 새 캐릭터가 필요한 동쪽 화로를 뺀 다섯이다: 공격 남(넓은 휘두르기), 피격 북(자루까지), 시전 남(웅크리지 않고 땅에 불), 시전 동(화로를 얼굴에서 떼어 앞으로), 사망 남(지팡이가 쓰러짐). **넷을 v03에 넣고 시전 남은 넣지 않았다**(v02 줄 그대로: 아래 8). (2026-11-23 사람이 시전 남 대안 줄을 골라 v03에 넣음, 생성 0회: 아래 11) 잔액 1,975 → 1,970(`get_balance` 앞뒤). 생성은 오케스트레이터가 했고, 손질과 이 기록은 art 에이전트가 했다(브랜치 `art/boss-retake`). 손질 중에는 생성하지 않았다(`get_character`·`get_balance`만, 손질 때 잔액 1,970·사용 30). 힉스필드는 쓰지 않았다. 생성 도구에 넣은 그림은 17차와 같은 우리 그림인 leader_walk 첫 프레임(남·동·북, 위 3의 업로드 id를 다시 씀)뿐이다.

1. 호출 (5회, 방향당 1회): `animate_character`, `mode: "v3"`, 방향을 하나씩, `keep_first_frame` 기본값(첫 장 = 시작 그림), `custom_start_frame_url` = 그 방향 leader_walk frame_000. 사망 남은 끝 그림 없이, 나머지 넷은 `end_frame_url`도 같은 시작 그림. 휘두르기 남을 먼저 혼자 돌려 영수증 1회를 본 뒤 나머지를 돌렸다. 영수증은 모두 1회씩. 시전 동은 남과 같은 이름으로 만들어 zip 폴더 이름이 `leader_cast_r2-22892eb4`(그 group id의 앞 8자)다

| 판 (`animation_name`, frame_count) | 방향 | group | job | animation | 받은 캔버스 · 시작 그림 자리 · 그 발(가장 낮은 줄) raw y |
|---|---|---|---|---|---|
| leader_cleave_r2 (8, 9장) | 남 | 7a24fd71-7324-4079-92f0-780a455059e1 | 67aefb80-08e9-464a-b0b4-7fcb98ee2ebe | 53cabb27-0570-4e24-83ee-a0913b67b150 | 64×76 · (8, 14) · 54 |
| leader_hurt_r2 (6, 7장) | 북 | ade84a91-293c-4638-8db2-429fa0526aab | a0eae8bf-124b-46e3-920d-05fa4fd44328 | f0dc3c91-ddd3-4517-9574-b00397287b07 | 52×72 · (2, 12) · 52 |
| leader_cast_r2 (8, 9장) | 남 | 15fb0c43-2aab-4b25-bf20-33357c9a9b4f | af7cf8ac-e2a3-4388-ba74-57848434b777 | 00c413c3-143d-42bd-9dc7-0eaeeb8b1168 | 56×72 · (4, 12) · 52 |
| leader_cast_r2 (8, 9장) | 동 | 22892eb4-d559-4fca-8955-55a0d5664a09 | d4b83df2-15fd-4f1c-baac-5ccff6d13d99 | 67265c30-5d39-48a8-b981-9fc6c76ec336 | 52×56 · (2, 4) · 47 |
| leader_death_r2 (6, 7장 = 사망 7열) | 남 | 4ff60aa4-4c0d-4936-ad30-72b9250f6cca | a5be5909-69bd-4c76-b9d3-f99ee9a421af | 2f6824f6-ee87-4b01-9508-e5adbd070e2e | 60×68 · (6, 10) · 50 |

   - action_description
     - leader_cleave_r2: "swinging the long staff in one big arc like a club: lifting the brazier end high over the right shoulder, then sweeping it down and across the front of the body all the way to the far left side, then bringing it back to the ready stance"
     - leader_hurt_r2: "recoiling backward from a heavy blow, shoulders jerking and the hood tipping back, while the right hand keeps gripping the long upright iron staff with its whole shaft from the brazier down to the ground, then steadying back into the ready stance"
     - leader_cast_r2 남: "standing tall with a straight back the whole time, lifting the staff high overhead, then planting the brazier end down on the ground in front so a pillar of fire erupts there, still standing tall, then raising the staff back to the ready stance"
     - leader_cast_r2 동: "standing upright, pushing the staff straight out forward at arm's length toward the right so the brazier is held far in front of the body, then a long jet of fire blasts forward out of the brazier, then pulling the staff back to the ready stance"
     - leader_death_r2: "struck down: the hands let go of the staff, which tips over and falls flat on the ground, then the body collapses backward and lies still on its back"
   - 통과 기준 (생성 전에 v02 줄과 견주어 적은 것)
     - 피격 북: v02(hurt_v3 북)는 보이는 0~2열에 자루가 없고 화로만 어깨에 뜬다 → 0~2열에 자루가 보이고 움찔이 읽히면 통과
     - 공격 남: v02는 3~7열에 지팡이를 오른쪽으로 수평으로 들고 끝에 불(내지르기·가리키기로 읽힘) → 2~5열이 큰 호(화로가 한쪽 높이 → 앞을 가로질러 → 반대쪽)면 통과
     - 시전 남: v02(cast 남 1~3 + slam 남 3~6)는 몸이 줄어 웅크리고 타격 열에서 지팡이가 사라짐 → 몸이 곧고 키가 같고 지팡이가 보이며 앞 땅에서 불이 터지면 통과
     - 시전 동: v02(예고 두 장 + hurt_v3 동 줄기)는 화로가 얼굴 앞에 있고 자루가 안 보임 → 타격 열에서 화로를 얼굴에서 떼어 앞으로 들고 앞으로 불을 뿜으면 통과(시작 그림·회전의 동쪽 모습 자체는 새 캐릭터 없이는 바뀌지 않음)
     - 사망 남: v02(템플릿)는 누워도 지팡이가 몸 옆에 서 있음 → 마지막 장까지 지팡이가 쓰러지고 누운 마지막 장이 56×48 칸에 들면 통과
2. 판정과 쓴 프레임 (오케스트레이터가 생성 때 5배로, art 단계가 칸 안에서 1·3·6배와 어두운 미리보기(몸 × 0.35, 마스크 픽셀은 그대로)로 봄)

| 판 | 판정 | v03 줄 (열 0~) |
|---|---|---|
| cleave_r2 남 | 통과. 1·2 화로를 머리 옆으로 듦, 3 오른쪽 가슴 높이로 불 꼬리를 끌며 휘둘러 냄, 4·5 오른쪽 아래, 6 앞 아래(불이 발 줄 10px 아래), 7 왼쪽 아래(넓은 불 호), 8 = 시작 그림. 1배에서 큰 원을 그리는 휘두르기로 읽혀 v02의 수평 내지르기보다 낫다 | 공격 남: 시작 그림, 1~7, 시작 그림 |
| hurt_r2 북 | 일부 통과. 0 = 시작 그림, 1 움찔(화로와 손·목은 있고 아래 자루가 없음), 2·4 지팡이 없음, 3 화로가 왼쪽 어깨로 건너감, 5 화로가 두건 오른쪽 옆(자루 없음), 6 = 시작 그림. 1번의 아래 자루를 시작 그림에서 옮겨 그려(아래 3 `SHAFT`) 0~2열을 채웠다 | 피격 북: 1′, 1′, 1′, 5, 5, 시작 그림 (1′ = 자루 손질한 1번) |
| cast_r2 남 | 타격은 통과, 예고는 v02보다 못함. 1 지팡이를 들어 올림(화로가 시작 그림보다 3px 위, 자루 끝이 땅에서 뜸), 2 화로를 두건 옆으로 당김, 3 지팡이를 오른쪽 앞 땅에 비스듬히 꽂고 큰 불기둥, 4~6 앞 땅의 불(몸은 조금 기울 뿐 줄지 않음, 키 40), 7 일어서며 발치에 불, 8 = 시작 그림. 1·2(예고 장)가 1배에서 서 있는 그림과 갈리지 않는다(아래 8) | **넣지 않음**: 시전 남은 v02 줄 그대로. 대안 줄(스크립트 `CAST_SOUTH_R2`) = 시작 그림, 2, 1, 3~7, 시작 그림 (2026-11-23 사람이 고름: 아래 11) |
| cast_r2 동 | 통과. 0·1 시작 그림처럼 화로가 얼굴 앞, 2 화로를 얼굴에서 앞으로 밀어냄, 3~6 화로를 팔 길이 앞에 들어 **얼굴이 보임**(창백한 얼굴과 주황 눈, 지팡이 끝이 머리 뒤로 비스듬히 나옴), 3~5 앞으로 짧은 불, 6 불꽃 없음, 7 돌아오며 작은 불, 8 = 시작 그림. 불 줄기는 v02보다 짧다(일제 볼트가 공격을 맡음) | 시전 동: 시작 그림, 1~7(6은 `FLAME` 손질), 시작 그림 |
| death_r2 남 | 통과. 0 = 시작 그림, 1·2 선 채 지팡이가 기울기 시작, 3 무너지며 화로가 오른쪽 아래로, 4~6 엎드려 누움(몸이 바닥에 길게, 두건은 오른쪽 끝에 선 채), **지팡이가 몸 아래 바닥에 눕고** 화로가 오른쪽에서 옆으로 탐. v02와 달리 지팡이가 쓰러진다 | 사망 남: 시작 그림, 1~6 |

3. 손질 (무료, 생성 없음, 같은 `tools/art/boss_leader.py`. 표와 까닭은 스크립트에 적음)
   - raw 묶기: `get_character`가 알려 주는 캐릭터 zip(인증 없음, 403,340 B, PNG 213장 + metadata.json)을 새 빈 폴더에 풀어 `boss_leader.py raw <폴더>`. `RAW` 표에 다시 뽑기 넷을 더했고(시전 동은 폴더 이름이 달라 방향마다 이름을 적음) 결과는 `boss_leader_v01_{cleave_r2,hurt_r2,cast_r2,death_r2}.png`. 17차 raw 9장은 다시 묶어도 md5 그대로이고(git 변경 없음), 다시 뽑기 41장은 zip 프레임과 픽셀까지 같은 것을 따로 확인했다. 오케스트레이터가 받은 zip과 프레임이 같다(metadata.json의 `export_date`만 다름)
   - v03 = `COLUMNS_V03`: v02의 `COLUMNS`에서 네 줄(공격 남, 시전 동, 피격 북, 사망 남)만 바꾸고 나머지 14줄(시전 남 포함. 2026-11-23부터 시전 남을 더해 바뀐 줄 다섯·그대로 13줄: 아래 11)은 v02와 시트·마스크가 픽셀까지 같다(스크립트가 v03을 쓰기 전에 확인, `check_v03`. 바뀐 줄 `CHANGED_V03`은 `COLUMNS_V03`이 `COLUMNS`와 다른 줄로 스크립트가 셈: 검토 반영 전에는 손으로 적은 표라 시전 남 대안 줄로 바꾸면 확인이 멈추고 v03 파일만 먼저 써져 있었다). `boss_leader_v03_idle`·`_walk`(+ `_emissive`)는 v02와 바이트까지 같은 파일이다(게임이 여섯 시트 이름을 v03으로 맞춰 바꿀 수 있게 씀)
   - 손으로 그린 곳 (우리 손질, raw 좌표)
     - `SHAFT` 피격 북 1번: 아래 자루가 없다. 시작 그림(0번)의 자루(x 37~39: 외곽선 · 심 · 외곽선, 손 아래 y 39~50)를 **같은 자리에** 덮고(35px 바뀜), 1번 몸 외곽선(x 35) 오른쪽의 짙은 줄(x 36, y 40~48, 9px)은 `ERASE`로 지워 시작 그림처럼 몸과 자루 사이가 빈 줄이다. 1번은 화로·목이 시작 그림보다 2px 왼쪽이지만 손(x 36~38, y 34~38) 아래로 자루 심(x 38)이 이어져 조금 기운 지팡이로 읽힌다. (검토 반영 전에는 1px 왼쪽에 덮어 1번의 짙은 줄을 자루의 왼쪽 외곽선으로 썼다(31px). 그러면 몸 외곽선 · 짙은 줄 · 자루 심이 붙어 1·4배에서 자루가 아니라 두꺼운 로브 가장자리로 읽혔다: 아래 10.) 5번(화로가 두건 옆으로 기울어 손과 세로로 맞지 않음)은 곧은 자루를 옮겨서는 이을 수 없어 손대지 않고 게임이 보이지 않는 3·4열에만 둠
     - `FLAME` 시전 동 6번: 화로를 팔 길이 앞에 그대로 든 채 불꽃이 없다. 5번(같은 자리의 화로)의 불꽃 마스크 픽셀을 상자 (38, 24)~(44, 31) 안에서 6번이 투명한 자리에만 붙였다(화로 입 오른쪽 x 40~41, y 24~30의 12px). 화로 입의 흰 심 6px는 붙인 불에 이어져 불꽃 마스크의 심 채우기로 불꽃이 되어 6번 불꽃은 18px다. 처음에는 상자를 (36, 18)~(44, 34)로 잡았는데, 화로 위·아래에 붙은 5번의 붉은 가장자리 8px가 6번에서는 씨앗과 멀어 불꽃 마스크 밖의 피빛 점(외곽선을 두름)이 되어 상자를 줄였다. 그래서 v03 여섯 시트의 모든 프레임에 불꽃이 있다(게임의 빛 자리 규칙 그대로)
     - `ERASE` 사망 남 1번: 기우는 지팡이 끝 3px(x 16~18, y 51)가 발 줄 1px 아래라 칸 밖이다. 프레임째 올리면 선 몸이 1px 뛰어서 그 3px만 지웠다(외곽선이 자루 끝을 닫음)
     - `ERASE` 공격 남 4번(검토 반영): 3번의 큰 불 꼬리가 지나간 뒤 두건 오른쪽(얼굴 옆)에 붙어 남은 불 조각 6px(x 40~42, y 30~31, 밝은 노랑·주황)와 그 아래 붉은 꼬리·외곽선 3px(y 32). 두건 외곽선(x 39)에 닿아 `DETACHED`·떨어진 점 규칙에 걸리지 않았고, 불꽃 마스크의 둘째 덩어리가 되어 어둠에서 얼굴 옆에 홀로 빛나는 점이었다(공격 남 맞는 열 5면 이 4열을 예고 동안 18틱 붙잡음). y 31까지만 지우면 붉은 꼬리가 외곽선 두른 1px 돌기로 남아 y 32까지 지웠다(9px)
     - `ERASE` 피격 북 1번(검토 반영): 위 `SHAFT`의 빈 줄 자리(x 36, y 40~48)
     - `DETACHED`(떠 있는 불티·불 조각, 몸에 붙지 않은 덩어리만): 공격 남 3번 머리 왼쪽 위의 노란 불 덩이 17px, 5·6번 불 꼬리 옆 불티 4 · 4px, 사망 남 3번 무너지는 몸 위의 불티 10px. 쓰지 않는 cast_r2 남에도 대안 줄을 위해 남김(2026-11-23부터 v03 시전 남에 쓰임: 아래 11): 2번 화로 옆 불티 7px, 3번 머리 왼쪽 위에 뜬 붉은 불 고리 35px와 불티(모두 45px), 4번 불티 8px, 7번 발치에 흩어진 불티 27px, 그리고 `ERASE`로 3번 왼쪽 어깨에 붙어 남은 불 고리 끝 4px(x 20, y 21~23과 x 21, y 23: 타격 열 어깨의 외곽선 두른 붉은 돌기). 지우지 않으면 불꽃 마스크의 불 조각·땅의 불 규칙이 이것들을 빛남으로 만들어 게임의 빛 자리를 끈다. 떨어진 점(2px 이하) 규칙은 그대로(다시 뽑기 판에서 모두 21px)
     - 시전 남 대안 줄(`CAST_SOUTH_R2`, v03에 넣지 않음 (2026-11-23 사람이 고름: 아래 11)): 생성 순서(1 듦 → 2 당김 → 3 내리꽂음)대로면 게임이 예고 동안 붙잡는 2열이 2번(화로를 두건 옆으로 당김)이라, 붙잡는 2열이 가장 높이 든 1번이 되게 1·2를 바꾼 줄이다(맞는 열 3). 그래도 1번이 서 있는 그림과 갈리지 않아 넣지 않았다(아래 8). v02의 예고 장과 cast_r2의 타격 장을 잇는 것은 지시(v02 잇기를 바꿈) 밖이라 하지 않았다. 고르려면 스크립트에 `COLUMNS_V03["cast"]["south"] = CAST_SOUTH_R2` 한 줄을 더하고 `HIT_COLUMN_V03` 시전 남을 3으로 바꾼다(검토 반영 뒤 사본에서 돌려 봄: exit 0, 바뀐 줄 다섯, 키·폭은 아래 6의 대안 줄 값. 5·7열은 땅의 불이 따로 떨어진 불꽃 덩어리 8 · 20px가 하나씩 더 있다. 2026-11-23 다시 봄: 7열의 20px는 땅의 불이 아니라 화로의 불, 아래 11)
   - 칸에 놓기: v3 줄은 17차와 같이 첫 장의 시작 그림 자리를 찾아 그 발을 발 줄에 둔다. 몸 칸의 v3 줄도 템플릿처럼 **칸 밖으로 나가는 프레임만** 가장 낮은 줄을 발 줄에 올린다: 사망 남 누운 4~6번(바닥에 누운 지팡이가 발 줄 5px 아래)을 5px 올림. 스크립트는 몸 칸 v3 줄의 첫 열이 시작 그림이어도 되게 고쳤다(v02 피격 북은 올릴 프레임이 없어 그대로)
   - 그 밖의 규칙(불꽃 마스크, 땅의 불, 색, 외곽선, 칸, 가로 맞춤 DX)은 v02와 같다. 땅의 불: 공격 남 6·7열 5 · 5px
4. 명령: `uv run -q --python 3.14.6 --script tools/art/boss_leader.py` (또는 `uv run -q --python 3.14.6 --with pillow==11.3.0 --with numpy==2.3.3 python -I tools/art/boss_leader.py`). 한 번에 v02 16개(md5 그대로)와 v03 13개를 쓴다. 두 번 돌려 29개 md5가 같고, 두 명령의 결과와 로그도 같다(검토 반영 뒤 `--script` 두 번 + `python -I` 한 번으로 다시 확인). 의존성은 그대로라 `boss_leader.py.lock`도 그대로다. raw를 다시 묶으려면 `boss_leader.py raw <zip을 푼 폴더>`
5. 결과 파일 (03-pixel)
   - raw (받은 그대로): `boss_leader_v01_cleave_r2.png` 576×76(남 9장, 칸 64×76), `_hurt_r2.png` 364×72(북 7장, 칸 52×72), `_cast_r2.png` 504×144(줄 남·동, 9장, 칸 56×72. 동의 52×56은 칸 왼쪽 위), `_death_r2.png` 420×68(남 7장, 칸 60×68)
   - `boss_leader_v03_idle.png` 224×144, `_walk.png` 336×144(둘 다 v02와 같은 바이트), `_hurt.png` 336×144, `_death.png` 392×144, `_attack.png`·`_cast.png` 576×192, 여섯 장마다 `_emissive.png`. 칸·줄·열 수·첫 열·발 줄은 v02와 같다
   - `boss_leader_v03_anims.gif` 1152×768: v02와 같은 배치·틱 시간, 예고 붙잡기는 아래 7의 맞는 열 후보. 111장, 1.9MB
   - 회전·scale_check는 v02 그대로라 v03을 만들지 않았다
6. 크기 (px. 키는 게임 시험처럼 발 줄 + 1 − 맨 위 줄, 불 포함. 폭은 지팡이·불 포함)

| 바뀐 줄 | 키 (열 0, 1, …) | 폭 (열 0, 1, …) | v02 줄 키 · 폭 |
|---|---|---|---|
| 공격 남 | 42, 42, 42, 41, 41, 41, 41, 42, 42 | 36, 34, 31, 34, 39, 36, 28, 38, 36 | 41~42 · 33~41 |
| (시전 남 대안 줄, 넣지 않음 (2026-11-23 사람이 고름: 아래 11)) | 42, 41, 43, 40, 40, 40, 40, 42, 42 | 36, 31, 35, 34, 36, 36, 34, 30, 36 | 36~44 · 34~38 |
| 시전 동 | 40 (모든 열) | 22, 22, 30, 35, 32, 33, 32, 30, 22 | 38~40 · 22~36 |
| 피격 북 | 40, 40, 40, 41, 41, 43 | 29, 29, 29, 25, 25, 34 | 41~43 · 29~34 |
| 사망 남 | 42, 41, 40, 35, 31, 31, 31 | 36, 33, 33, 40, 43, 43, 43 | 40~44 · 33~39 |

   - v03 여섯 시트에서 가장 큰 그림은 그대로 **45**(걷기 북, 바뀌지 않은 줄)라 게임의 `TALLEST_PX` 45와 판정 상자 45 × 26에 기대는 값이 바뀌지 않는다. 바뀐 줄은 모두 43 이하. 피격 북의 보이는 0~2열 폭 29(v02 29~31)
   - 발 줄(y 53) 아래: 공격 남 5열은 불 0px(불 아닌 2px가 1줄 아래), 6열은 불 91px가 10줄 아래(동작 칸 맨 아래 줄 y 63, 남는 줄 0)까지와 화로·외곽선 13px가 5줄 아래까지, 7열은 불 90px가 8줄 아래까지와 불 아닌 1px(검토 반영 전 이 줄은 "5열 1px, 6열 10px, 7열 8px"로 줄 수와 px를 섞어 적었다). 몸 칸(피격·사망)은 칸 밖이 없다
   - 불꽃 px(마스크): 피격 816 → 833, 사망 1,023 → 1,107, 공격 1,266 → 1,614(검토 반영 전 1,620: 4열 불 조각 6px를 지움), 시전 2,659 → 2,263(2026-11-23 시전 남을 넣어 2,204: 아래 11. 동 줄만, idle 626·걷기 843 그대로). 시트마다 20~26색, 팔레트 밖 0, 반투명 0, 불꽃 아닌 실루엣 가장자리 100% 외곽선, 어두운 색 중 B > R+5는 보라 맥 #3b1f4d뿐. 바뀐 줄의 칸마다 떨어진 덩어리 0, 불꽃 덩어리(8방향) 하나(2026-11-23에 넣은 시전 남은 5·7열이 둘: 아래 11. 스크립트가 열마다 셈. 검토 반영 전에는 공격 남 4열에 6px 둘째 덩어리가 있었다)
7. 맞는 열 후보 (○, 게임이 정함. 게임은 맞는 열 앞까지 6틱마다 가고 맞는 열 바로 앞 열을 타격 틱까지 붙잡는다. 클레이브는 타격·+1·+2열, 화염 일제는 타격·+1열만 보이고 불바닥의 서 있는 24틱은 1 ~ 맞는 열 − 1열만 보인다)
   - **공격 남 5 · 동 3 · 북 3, 시전 남 4 · 동 3 · 북 3** (2026-11-23 시전 남 3: 아래 11. v02: 공격 3·3·3, 시전 4·3·3. 바뀐 것은 공격 남뿐이다. 동·북 공격과 남·북 시전은 줄이 그대로이고, 시전 동은 새 줄이지만 같은 3). 게임(`BossSim.HIT_COLUMN_ATTACK`)도 공격 남 5다: 게임 단계가 처음 고른 6은 타격 6열의 화로가 발 앞 아래라 부채꼴 안의 남쪽 대상 몸에 가려 혼자일 때도 타격 틱의 불이 93px 중 5px만 보였다(5는 101px 모두). game/README "M12 보스 그림" 다시 뽑기 (v03)
   - 공격 남 5: 예고 36틱 동안 1~3열(화로를 머리 옆으로 듦 → 오른쪽 가슴 높이로 휘둘러 냄)을 6틱씩 지나 4열(화로를 오른쪽 아래로 젖힘)을 18틱 붙잡고, 타격 5·6·7열 = 오른쪽 아래 → 앞 아래 → 왼쪽 아래로 앞의 부채꼴을 가로지른다. 다른 후보 **3**: 2열(머리 옆으로 듦)을 30틱 붙잡아 예고는 더 또렷하지만, 보이는 3·4·5열이 오른쪽에만 있어 휘두르기가 앞을 지나지 않고 붙잡는 2열은 화로 불이 두건 왼쪽에서 얼굴까지 덮는다. 5를 고르면 휘두르기가 타격 틱 전에 이미 시작해 보인다(1~3열)
   - 시전 남 4(v02 줄 그대로. 2026-11-23 대안 줄을 넣어 3: 아래 11): 붙잡는 3열 = 지팡이를 머리 위 왼쪽으로 크게 기울여 듦, 타격 4열 = 불기둥(v02의 흠 그대로). 대안 줄 `CAST_SOUTH_R2`를 고르면 3(붙잡는 2열 = 듦, 타격 3열 = 땅의 불기둥)
   - 시전 동 3: 붙잡는 2열 = 화로를 얼굴에서 앞으로 밀어냄, 타격 3열 = 팔 길이 앞의 화로와 앞으로 나간 불, 4열 같은 자세. 6열(`FLAME` 손질)은 게임에서 보이지 않는다
   - 게임 시험의 "공격과 시전의 붙잡는 열·타격 열이 줄마다 150px 넘게 다름": 남 붙잡는 열 901 · 타격 753(2026-11-23 시전 남을 바꿔 927 · 714: 아래 11), 동 465 · 528, 북 419 · 747px(검토 반영 전 남 붙잡는 열 903)
   - 붙잡는 열이 시작 그림과 다른 px: 공격 남 955(v02 708, 검토 반영 전 956), 시전 동 450(v02 423), 시전 남 v02 635(대안 줄의 붙잡는 2열은 350)
   - GIF(`boss_leader_v03_anims.gif`)의 프레임을 시트 열과 맞춰 봄: 공격 남 1·2·3열 6틱씩 → 4열 18틱 붙잡음 → 5·6·7열, 시전 남 1·2열 → 3열 30틱(2026-11-23: 1열 → 2열 36틱, 아래 11), 시전 동 1열 → 2열 36틱으로 게임의 예고 시간과 같다
8. 판정 (1·3·6배, 시트와 칸, 어두운 미리보기, 게임이 보이는 순서대로 늘어놓은 예고·타격 장, GIF의 붙잡는 열·타격 열 프레임)
   - 공격 남: v02보다 낫다. 1배에서 화로와 불 꼬리가 몸 둘레를 크게 도는 휘두르기로 읽히고, 어두운 방에서는 불 호가 휘두름을 그린다
   - 시전 남: **v03에 넣지 않았다(v02 줄 그대로).** (2026-11-23 사람이 (나)를 고름: 아래 11) cast_r2 남의 타격 장은 v02보다 낫다: 불기둥·땅의 불 장에서 몸이 곧고(키 40, v02 5~7열은 웅크려 5~6px 낮음) 지팡이가 비스듬히 보이며 한 판이라 잇는 곳의 튐이 없다(통과 기준 통과). 그러나 예고 장(1 지팡이를 듦: 화로가 서 있을 때보다 3px 위이고 자루 끝이 땅에서 조금 뜰 뿐, 2 화로를 두건 옆으로 당김)은 게임이 보이는 순서대로 서 있는 그림 곁에 늘어놓으면 1배에서 밝은 곳·어두운 곳 모두 서 있는 그림과 갈리지 않는다(3배에서 나란히 놓아야 보임). v02의 붙잡는 3열은 지팡이를 머리 위 왼쪽으로 크게 기울여 1배에서도 실루엣이 바뀐다. 게임은 화염 일제의 예고 42틱과 불바닥의 서 있는 24틱 내내 예고 장(맞는 열 앞 열들)만 보이고 타격 장은 화염 일제의 12틱뿐이라, 화면에 머무는 시간은 예고 장이 5배 넘게 길다. cast_r2 남을 넣으면 불바닥 동안 보스가 서 있기만 한 것으로 보여 "다시 뽑은 줄이 v02보다 못하면 v02를 남긴다"에 따라 v02 줄을 남겼다. 사람이 고를 것: (가) 그대로 v02 (나) 대안 줄 `CAST_SOUTH_R2`(맞는 열 3, 스크립트 한 줄과 `HIT_COLUMN_V03`) (다) v02 예고 장 + cast_r2 타격 장 잇기(지시 밖이라 하지 않음) (라) 남은 10회로 다시 뽑기(새로 물어야 함)
   - 시전 동: v02보다 낫다. 화로를 팔 길이 앞으로 내밀어 3~6열에 처음으로 동쪽 얼굴이 보이고, 휘두르기 동(화로를 앞아래로 휘두름)과 붙잡는 열·타격 열이 465 · 528px 다르다. 다만 불이 화로 앞 약 5px로 짧아 1배에서 "앞으로 뿜는 불 줄기"라기보다 "앞에 든 불붙은 화로"다
   - 피격 북: v02보다 낫다. 게임이 보이는 0~2열에서 화로가 땅까지 닿는 자루 위에 있어, idle·걷기 북에서 맞아도 자루가 사라지지 않는다. 옮긴 자루는 1번의 손 아래에 이어지고, 검토 반영 뒤에는 시작 그림·idle 북처럼 몸 외곽선과 자루 사이에 빈 줄이 있어 1·6배에서 따로 선 지팡이로 읽힌다(반영 전에는 몸 가장자리에 붙어 두꺼운 로브 가장자리처럼 보였다). 어두운 미리보기에서는 시작 그림의 자루처럼 어둡다. 움찔은 작다(두건 끝 1px, 화로 1~2px 내려가고 왼팔을 당김)
   - 사망 남: v02보다 낫다. 지팡이가 쓰러지고 몸이 무너져 엎드려 누운 마지막 장이 칸에 든다. 1배에서 넘어지는 흐름이 읽힌다. 누운 장의 화로 불꽃이 바닥에서 계속 타 게임에서는 빛을 끈 뒤 바닥의 불씨로 남는다
   - 채택 후보, 사람 확인 전. 게임(`game/art/enemies/`, `BossSim.HIT_COLUMN_*`, 시험과 README의 숫자)에 바꿔 끼우는 일은 game/ 쪽에서 따로 한다
9. 남은 흠
   - 공격 남: 3~7열에서 자루가 거의 보이지 않는다(화로와 불 꼬리만). 2열은 들어 올린 화로의 불이 두건 왼쪽에서 얼굴 왼쪽 절반까지, 3열은 휘둘러 내는 불 꼬리가 얼굴 오른쪽 절반(칸 x 32~35, y 27~30)을 덮는다(공격 남 5면 둘 다 예고 중 6틱씩). 6열의 불 꼬리가 발 줄 10줄 아래, 동작 칸 맨 아래 줄까지 닿는다(게임에서 보스보다 남쪽의 엔티티에 가림: game/README)
   - 시전 남 (2026-11-23 대안 줄을 넣음: 흠은 이 줄의 "cast_r2 남 대안 줄의 흠"이 남고 v02 줄의 흠은 없어짐, 아래 11): v03에 넣지 않아 v02 줄의 흠(4열에서 지팡이가 사라짐, 4~7열 웅크림, 5~7열 5~6px 낮음)이 그대로다(위 8). cast_r2 남 대안 줄의 흠: 약한 예고, 1·2열 순서 바꿈, 땅의 불이 발 줄 5~6px 아래(2026-11-23 검토 반영: 불꽃만 세면 3~6열이 4 · 5 · 5 · 6줄로 v02 4~7열과 같음. 3열의 5줄째는 지팡이 끝: 아래 11), 5·7열에 따로 떨어진 땅의 불 덩어리(7열의 20px는 땅의 불이 아니라 화로의 불: 아래 11)
   - 시전 동: 불이 짧다. 타격 3열의 불꽃은 56px로 v02 타격 열(115px)의 절반쯤이고 화로 앞 약 5px까지다(멀리 나가는 정도는 v02와 비슷하지만 굵기가 절반). 6열 불꽃은 5번에서 옮긴 우리 손질이다. 얼굴은 raw에서 불빛을 받은 크림색(#f7e3a8 · #f39c7a)이라 색 규칙대로 촛불 금빛 #f4c95d와 주황 #ff7a1a가 된다(불꽃이 아니라 마스크 밖, 어둠에서는 몸과 같이 어두워짐). 동쪽 걷기·idle·피격·휘두르기와 시작 그림은 여전히 화로가 얼굴 앞이다(새 캐릭터 문제 그대로, 첫 열·끝 열에서 화로가 얼굴 앞으로 돌아감)
   - 피격 북: 0~2열이 같은 장이라 맞은 번쩍임 6틱 동안 움직임이 없다(움찔한 자세를 붙잡음. 시작 그림과 286px 다름(자루를 다시 덮기 전 326), v02 0~2열은 574 · 441 · 441px이고 0 → 1열이 244px 움직였다). 아래 자루는 우리 손질이다. 화로 목과 손 사이(칸 y 25~28)는 1번 그대로 자루가 어깨 외곽선에 묻혀 심이 없고, 옮긴 자루에는 시작 그림의 손 둘레 밝은 회색 점이 없어 어둠에서는 idle보다 흐리다. 3·4열(게임은 보이지 않음, GIF에는 보임)은 자루 없는 5번이다
   - 사망 남: 누운 4~6열을 5px 올려 3 → 4열에서 몸이 3~4px 올라간다(무너지는 3열 로브 아랫단 y 45~47, 누운 4열 y 40~43. 3열의 맨 아래 줄은 이미 발 줄이라 나누어 올릴 수 없다. 칸 밖 10줄이 있는 동작 칸에 그리면 올리지 않아도 되지만 게임 쪽 일). 2 → 3열에 화로 불꽃이 두건 왼쪽 위에서 몸 오른쪽 아래로 몸을 가로질러 한 번에 옮겨 가, 빛이 꺼진 어둠에서는 넘어지는 지팡이보다 불이 건너뛰는 것으로 보인다(사이 장은 새 그림). 1열 지팡이 끝 3px를 지웠다. "뒤로 쓰러짐" 글과 달리 엎드려 무너지고 두건이 선 채다(1배에서는 쓰러진 몸으로 읽힘)
   - 게임에서 바뀔 숫자: 여섯 시트의 불꽃 px(위 6), 맞는 열(공격 남 3 → 5, 시험이 적은 값. 게임도 5), 크기 표·판정 상자 표의 피격·사망·공격·시전 줄. 시전 남 타격 열의 빛 자리 예 (10, −4)는 시전 남이 그대로라 그대로다(2026-11-23 대안 줄의 타격 3열 (11, −7): game/README). 가장 큰 그림 45는 그대로
   - 남은 승인 10회는 쓰지 않았다. 동쪽 화로는 새 캐릭터가 필요해(위 9의 견적 20회 이상) 남은 10회를 넘는다
10. 검토 반영 (2026-11-22, 생성 없음, 무료. 다른 에이전트 셋의 검토를 다시 확인하고 고침. `get_character`·`get_balance`도 부르지 않음)
   - 공격 남 4열의 불 조각(위 3 `ERASE`): 불꽃 1,620 → 1,614px, 붙잡는 4열이 시작 그림과 956 → 955px, 남쪽 붙잡는 열의 공격·시전 차이 903 → 901px. 키·폭 그대로
   - 피격 북 자루(위 3 `SHAFT`): 1px 왼쪽 → 같은 자리와 빈 줄. 0~2열의 키·폭(40 · 29)과 피격 불꽃 833px 그대로, 시작 그림과의 차이 326 → 286px. 통과 기준(손대기 전에 적음): 1배와 어두운 미리보기(번쩍임 색 없이)에서 시작 그림·idle 북처럼 몸 외곽선과 자루 사이에 빈 줄이 보이고, 4배에서 1px보다 큰 이음매가 없고, 1번의 손에 이어질 것. 셋 다 맞아 넣었다(손 아래에서 자루 심이 1px 오른쪽으로 꺾이는 것은 1번의 기운 지팡이와 같은 쪽)
   - 스크립트: `CHANGED_V03`을 `COLUMNS_V03`에서 셈, `check_v03`이 v03을 쓰기 전에 확인(어긋나면 v03 파일을 쓰지 않음. v02 파일은 그 전에 씀), 열마다 불꽃 덩어리 수를 찍음, 한 줄에 이어 붙어 있던 줄을 나눔. v02 16개는 바이트까지 그대로, v03은 공격·공격 마스크·피격 시트와 GIF만 바뀜(피격 마스크는 그대로)
   - 기록: 위 6의 발 줄 아래 숫자(줄 수와 px를 나눔), 7의 맞는 열(게임도 5), 9의 남은 흠(공격 남 3열이 얼굴을 덮음, 시전 동 불의 크기, 피격 북 자루의 위쪽과 흐림, 사망 남이 떠오르는 폭과 불이 건너뜀)
   - 하지 않은 것(사람이 정함): 사망 남 올림 나누기(3열은 이미 발 줄), 피격 북 번쩍임에 움직임 넣기(쓸 사이 장이 없음), 시전 남 대안 줄(위 8. 2026-11-23 사람이 고름: 아래 11)
11. 시전 남을 대안 줄로 (2026-11-23, 생성 0회, 무료)
   - 사람이 "시전 남은 다시 뽑은 판으로 바꿔"라고 정했다(위 8의 (나): 대안 줄 `CAST_SOUTH_R2`). v04를 만들지 않고 v03 안에서 바꿨다. v02 예고 장 잇기((다))도 새 다시 뽑기((라))도 아니다. 사람은 이 줄의 예고 장이 1배에서 서 있는 그림과 가깝다는 것(위 8)을 듣고 골랐다. PixelLab은 부르지 않았다(생성도 `get_character`·`get_balance`도. 30회 사용·10회 남음 그대로, 잔액은 마지막으로 잰 1,970에서 바뀔 일이 없었다). 힉스필드도 부르지 않았다. 게임에 넣은 것은 같은 브랜치 `feat/boss-cast-south`의 game/ 쪽(game/README "M12 보스 그림"의 "시전 남을 다시 뽑은 줄로")
   - 스크립트 `tools/art/boss_leader.py`: `COLUMNS_V03["cast"]["south"] = CAST_SOUTH_R2` 한 줄, `HIT_COLUMN_V03` 시전 남 4 → 3, 주석(시전 남을 넣지 않는다던 글을 사람이 고른 것으로). 손질 표(위 3의 `DETACHED`·`ERASE` cast_r2 남 항목)가 그대로 이 줄에 쓰인다. 새 손질 없음
   - 결과: 위 4의 두 명령으로 돌려 29개 md5와 로그가 같다. v02 16개와 v03 10개는 바이트까지 그대로이고 다시 쓴 것은 셋이다: `boss_leader_v03_cast.png` `456bc4a7024e0d98dca01d0ac45f73af`(앞 `f96078bed9a891808e991f2c385ebd27`, 15,970B), `boss_leader_v03_cast_emissive.png` `610974de87877b796670b4ca7e7cae4b`(앞 `34d602a076e845e9b64be4b7de889ed2`, 3,105B), `boss_leader_v03_anims.gif` `96e42776e0fd962d32072cbd373d2416`(앞 `4da761e8b4ccfafe4920d538b5aae325`, 1,888,726B, 그대로 111장 1152×768). 시전 시트의 동·북 줄과 마스크는 픽셀까지 그대로다(`check_v03`의 바뀐 줄 다섯 = 피격 북·사망 남·공격 남·시전 남·시전 동, 그 밖의 줄은 v02와 같음)
   - 크기(위 6의 방법, 열 0~8): 키 42, 41, 43, 40, 40, 40, 40, 42, 42 · 폭 36, 31, 35, 34, 36, 36, 34, 30, 36(위 6의 대안 줄 값 그대로). v03 여섯 시트의 가장 큰 그림은 그대로 45(걷기 북)라 게임의 `TALLEST_PX`·판정 상자에 기대는 값이 바뀌지 않는다. 발 줄 아래: 3~6열이 5 · 5 · 5 · 6줄 아래까지(불투명 픽셀. 땅의 불 규칙으로 불꽃이 된 것 3 · 4 · 6열 1px씩). 불꽃 마스크만 세면 4 · 5 · 5 · 6줄로 v02 4~7열(4 · 5 · 5 · 6줄)과 같다: 3열의 5줄째는 비스듬한 지팡이 끝과 외곽선이다(검토 반영)
   - 불꽃 px: 시전 2,263 → **2,204**(남 줄 882 → 823, 열마다 57, 55, 51, 207, 118, 116, 82, 80, 57). 시트 색 24, 팔레트 밖 0, 반투명 0, 불꽃 아닌 실루엣 가장자리 100% 외곽선, 어두운 색 중 B > R+5는 보라 맥뿐. 열마다 떨어진 덩어리 0
   - 불꽃 덩어리(8방향. 스크립트가 열마다 찍기만 하고 멈추지 않는다): 5열 [8, 108], 7열 [20, 60], 나머지 열은 하나. 5열의 8px는 땅의 불 위로 1px 떨어져 뜬 불 혀(칸 x 41~42, y 40~43), 7열의 20px는 일어서며 든 지팡이 위 화로의 불(칸 x 18~23, y 24~29. 60px가 발치의 불)이다. 위 3의 "5·7열은 땅의 불이 따로 떨어진 불꽃 덩어리 8 · 20px"는 7열이 맞지 않았다(땅의 불이 아니라 화로). 둘 다 불의 한 부분이고 떨어진 점이 아니며(불투명 실루엣은 한 덩어리), 게임은 시전 남 1~4열만 보여(화염 일제는 타격·그다음 열, 불바닥은 1~2열) GIF에만 나온다. 그래서 `DETACHED`·`ERASE`를 더하지 않았다
   - 맞는 열 3: 붙잡는 2열 = 1번(지팡이를 곧게 높이 듦, 시작 그림과 350px 다름. v02 붙잡는 3열은 635px), 타격 3열 = 3번(곧은 몸 앞 땅의 불기둥, 불꽃 207px), 그다음 4열 = 4번(앞 땅의 불). GIF는 시전 남 1열 → 2열을 36틱 붙잡음 → 3 · 4열. 게임 시험의 "공격·시전의 붙잡는 열·타격 열 150px 넘게 다름": 남 927 · 714px(공격 4 · 5열 대 시전 2 · 3열)
   - 판정(1·3·6배, 밝은·어두운 미리보기, 게임이 보이는 순서로 서 있는 그림 곁에): 위 8 그대로다. 타격·땅의 불 장은 v02보다 낫고(곧은 몸, 한 판이라 잇는 곳의 튐 없음), 붙잡는 2열은 1배에서 서 있는 그림과 갈리지 않는다(어두운 미리보기에서는 화로 불꽃이 3px 높고 조금 좁을 뿐). 게임 안 스크린샷 판단은 game/README
   - 검토 반영(2026-11-23, 생성 0회, PixelLab·힉스필드 부르지 않음. 그림·스크립트는 그대로): 위 발 줄 아래의 불꽃만 깊이와 위 9의 7열 고침. 예고 1·2열을 시트에서 다시 잼: 시작 그림과 다른 실루엣 픽셀 1열 233 · 2열 129(v02 붙잡는 3열 299), 다른 픽셀 537 · 350(v02 635), 불꽃 57 → 55 → 51px(v02 57 → 74 → 85 → 101px). 타격 열의 두건은 시작 그림보다 2px 낮다(불 뺀 몸 40 대 42). 게임 시험에 타격 열이 불기둥인지 보는 검사를 더함(game/README "시전 남을 다시 뽑은 줄로")

## PixelLab 18차 (2026-11-30, 2-1a 맞음 파편, 생성 0회)

`vfx_workbench`(Tier 1 구독에 무료)로 프리셋을 줄여 썼다. 잔액 1,970 → 1,970(`get_balance`). 생성 도구에 그림을 넣지 않았다(프리셋만). 결과는 사람의 PixelLab "My effects"에 `evensong_hit_spark`(effect id `855b32cd-a764-4ea6-a973-e2c712119cd8`)로 남는다.

1. `start --preset impact_burst` (64×64, 7장, 16 fps, ramp `holy`, 외곽선 dark)
2. `render` patch: `{"op": "scale", "factor": 0.45}`, `{"op": "retime", "frames": 6, "keep": "duration"}`, `layers.sparks.count` = 6, `fit_canvas: true` → 26×27
3. `render` patch: `{"op": "retime", "frames": 5, "keep": "speed"}`, `layers.ring.life` = [0, 1], `layers.sparks.lifespan` = 1.0 → 5장 14 fps(마지막 장은 빈 끝)
4. `export --name evensong_hit_spark` → 시트 78×54(26×27 칸 3×2, 원점 13,14) = `game/art/vfx/hit_spark.png`. 게임은 앞 4장을 71 ms씩 쓰고, 플레이어가 맞을 때는 녹빛, 벽·나무 파편은 회색·갈색으로 물들인다(`core/feel.gd`)

## PixelLab 19차 (2026-12-04, 캐릭터 화풍 시안 5방향, 40회 사용)

사람이 지금 캐릭터 디자인이 마음에 들지 않는다고 해서, 화풍 방향 다섯 가지를 같은 세 사람으로 그려 비교했다. 사람이 "필요한 만큼 쓰라"고 정함(2026-12-04). 잔액 1,970 → 1,930. Tiny Farm 등 다른 사람 그림은 넣지 않았다(글만).

- 캐릭터: `create_character` `mode: "v3"`, `view: "low top-down"`, 방향마다 3명 × 2회 = 30회. 사람 설명은 공통이고 끝에 화풍 문장만 바꿨다
  - 팔라딘: "a young woman paladin with tan brown skin and short black hair, steel plate armour over a red tabard (plain, no emblem or symbol), carrying a big round plain steel shield on her left arm and a short sword." (E는 tabard 대신 "under a long flowing red cloak")
  - 성직자: "an old male cleric with pale skin, white beard and bald head, cream and gold robe, a glowing golden ring of light floating above his head (plain ring, no symbol), holding a wooden staff." (E는 "a long flowing cream hooded cloak with gold trim")
  - 광부: "a stocky young male miner with freckles and messy ginger hair, leather apron over a green shirt, brown boots, a pickaxe held over his shoulder." (E는 "a short green hooded cloak over a leather apron")
- 걷기: 팔라딘마다 템플릿 `walking-6-frames` 남·동 = 10회

| 방향 | size · outline · detail | 화풍 문장 | 잰 키 | 팔라딘 / 성직자 / 광부 character id |
|---|---|---|---|---|
| A 아기자기 정석 | 24 · single color outline · low | cute chibi, about two heads tall with a very big head and tiny body, bright cheerful saturated cozy farm-game colours, clean simple shapes, few colours, friendly big eyes | 22px | `b34cdd22-3232-4f36-8011-46570bbfc9d8` / `921f51f9-04cd-41f5-9cbc-0ee279aa2b88` / `eb3b9435-c582-4076-babf-e2eca7058318` |
| B 땅딸막 협동 | 32 · single color black outline · medium | chunky chibi with a huge head and short stubby limbs, thick dark outline, bold flat colour blocks, strong readable silhouette, slightly dark moody colours lit warmly | 29~31px | `1988762d-30a5-4d06-85b9-dae2af69e5ff` / `378bc967-886b-4bf8-b7ae-8f7c7ad7a955` / `85cf14cc-9ee6-4223-91af-95a5f91473dc` |
| C 고밀도 따뜻함 | 40 · selective outline · high | stylised but detailed, about three heads tall, rich warm colours with soft shading and highlights, expressive face, lots of small costume detail | 36~38px | `26826cc0-1f2a-4cc2-93f4-2f102a6824f4` / `7cdda4b3-ebb5-42f6-ab22-2b96aeace666` / `1a718d75-e4ab-48da-9687-14575093b85b` |
| D 음울한 중세 | 36 · single color outline · medium | grim medieval style, about three heads tall, believable proportions, muted desaturated earthy colours (ash, leather, mud, rust, candle gold), worn and dented gear, gritty dark fantasy | 32~34px | `c84fa3d2-9f99-4d57-8965-82fb20666122` / `fe1bd57b-ee4d-4255-af8b-5b439f9f667b` / `0ae14f97-b5a0-4489-916d-7efe93b73d26` |
| E 망토 실루엣 | 32 · selective outline · low | minimal silhouette style, small head, long cloak covering most of the body, very limited palette of about six flat colours, gold trim accents, simple face, elegant and mysterious | 26~30px | `95c787e1-d280-483e-ae99-8559da2edda2` / `00e1b1d6-ddf6-4680-9f0b-3174a557bc9f` / `e6873068-6e16-4544-ae97-5354f781a52e` |

결과: `style_drafts_v01_lineup.png`(남·동·북, 4배, 맨 위는 지금 캐릭터), `style_drafts_v01_map.png`(제단 옆 1배를 3배로, 오른쪽 끝은 지금 팔라딘), `style_drafts_v01_walk.gif`·`_walk_strip.png`(팔라딘 걷기 남·동). 만든 스크립트는 `tools/art/style_drafts.py`.
- 본 것: 다섯 방향 모두 사람마다 얼굴·머리·피부가 달라 지금의 "같은 아이 다섯"보다 낫다. E는 "6색"이라고 썼지만 34~54색이 나왔다(색 줄이기는 생성 뒤 `reduce_colors`)
- 남은 흠(동작): 템플릿 걷기가 손에 든 장비를 프레임마다 잃는다(B 남쪽 앞 세 장에 방패·칼이 없음, D 동쪽 방패가 한 장에만, A 방패가 장마다 모양이 바뀜). 화풍과 상관없이 장비는 레이어로 따로 붙이거나(R21·R27) v3 동작으로 그려야 한다

## PixelLab 20차 (2026-12-04, 화풍 시안 2차: 얼굴 고정 동작, 40회 사용)

사람이 "디테일이 안 좋다"고 한 것은 정지 그림이 아니라 움직일 때 얼굴 픽셀이 프레임마다 바뀌고 눈코입이 흔들리는 것이었다. 걷기 6프레임에서 첫 프레임과 비교해 머리 픽셀이 바뀐 비율을 쟀다(`tools/art/facestab.py`, 정수 칸 이동은 뺌). Tiny Farm 정식판 Alex 걷기는 0%였고 6프레임 중 3·6번째만 1px 올라갔다. 지금 게임 걷기는 38~60%, 19차 시안은 23~73%였다. 잔액 1,930 → 1,890.

- 최종 후보는 A(22px)와 B(30px) 둘이다. C는 키 37px라 9명이면 화면이 꽉 차고, D는 R19와 반대이며, E는 흔들리는 망토를 고정할 수 없다
- Pro Flash에 팔레트를 주고 다시 뽑은 B 팔라딘 3장(seed 11·22·33, `c94f0fbf-6f27-4e4a-9c36-543500c9555e`, `2f541a7d-ec30-465d-b83d-915400676ff3`, `64ba8586-e36a-4b4b-95fc-9e55f773117a`, 18회)은 피부가 주황이고 잡티가 많아 버렸다. 생성할 때 팔레트를 묶지 않고 색 줄이기는 생성 뒤에 한다
- 걷기는 19차 캐릭터 6명의 템플릿 `walking-6-frames` 남·동·북(14회)이다. 칼 휘두르기는 팔라딘 둘의 v3 8프레임이다(6회). 남쪽은 팩의 칼 순서(머리 뒤로 들기 → 크게 내려베기 → 따라가기 → 복귀)를 설명에 쓴 `sword2`를 쓴다. 동쪽은 몸이 정면으로 돌아서 `end_frame_url` = 동쪽 회전 그림으로 다시 뽑은 `sword3e`를 쓴다
- 고정(`tools/art/walklock.py`)
  - `lock`: 걷기는 프레임 높이 72% 위(머리·몸통·방패·곡괭이·후광)에 기준 회전 그림 픽셀을 그대로 쓰고, 다리만 AI 프레임에서 가져온다. 다리는 기준 그림 색으로 바꾸고, 몸통 줄로 위치를 맞추고, 잡티를 지운다. 다리가 가장 모인 프레임과 반 주기 뒤 프레임에서 위를 1px 올린다
  - `attack_lock`: 공격은 프레임마다 머리 칸을 ±6px 안에서 찾아 기준 머리를 붙인다. 방패는 밝은 저채도 덩어리를 찾아 몸통 이동만큼 옮겨 칼 뒤에 둔다
  - 결과: 걷기 18개와 칼 4개 모두 얼굴 변화 0%. 방패·곡괭이·후광이 모든 프레임에 남는다. 머리색 4색을 바꾼 결과(B 검정 → 주황·금발)가 모든 프레임에서 정확하다
- 결과물: `style_drafts_v02_{before_after,A_walk,A_sword,A_map,B_walk,B_sword,B_map,B_hair}.gif`
- 남은 흠
  - 몸통을 고정해서 걸을 때 팔이 흔들리지 않는다
  - 다리는 AI 그대로라 몇 프레임이 거칠다(성직자 로브)
  - 색이 37~53색이다
  - A 옆모습 칼은 1배에서 작다
  - 북쪽 공격과 성직자·광부 고유 동작은 없다
- 20차 고침(같은 날): 다리만 AI에서 가져오는 `lock`은 팔이 굳어 보였다. 걸을 때 팔·몸통이 움직이는 비율이 팩은 16~32%인데 이 방식은 0%다. 또 템플릿 걷기는 기준 그림과 비례가 달랐다. 그래서 걷기를 `animate_character(mode="skeleton-v3", template_animation_id="walking-6-frames")`로 6명 × 남·동·북 다시 뽑았다(54회, 방향당 3회)
  - `skel_lock`: 회전 그림을 애니메이션 칸에 맞춰 두고, 머리 칸만 추적해 붙인다. `add_bob`: 다리가 모일 때와 반 주기 뒤에 1px 올린다
  - 측정을 바로잡았다(`tools/art/walkstats.py`). 발 줄은 발 기둥(`legrig.leg_columns`)에서, 오르내림은 머리 가운데 기둥의 높이로 잰다. `add_bob`도 발 기둥 폭으로 지나가는 프레임을 고르고, 폭 변화가 없으면 팩의 3·6번째 프레임을 쓴다. 맵 GIF는 첫 프레임 기준 한 위치에 둔다
  - A 성직자·광부 남쪽은 몸이 거의 안 움직여서 `motion_adjustments: {"stride": 1.5, "arm_swing": 1.3}`로 다시 뽑았다(6회, `walk_skel15`). 성직자는 그래도 팔·몸통 움직임이 7%다
  - 결과
    - 얼굴 변화: 18개 중 16개가 0~1%. B 광부 동·북 3~8%는 머리 칸에 걸친 곡괭이의 움직임이고 얼굴은 그대로다(8배로 확인)
    - 발 줄 흔들림 0~1px. 1px 오르내림은 18개 모두 2프레임
    - 팔·몸통 움직임이 팩 범위(16~32%)에 든 걷기는 A 3/9(덜 움직임), B 5/9(칼·곡괭이가 더 흔들림)
    - GIF는 같은 이름으로 바꿨다
  - 머리 폭만 고정하는 `skel_lock2`는 B 성직자의 후광을 놓쳐 10~11%가 되어 쓰지 않는다(`skel_lock` 유지)
  - 남은 흠: A는 22px라 걸음이 작게 보인다(성직자 남 7%, 팔라딘 동 6%). B 광부 북 한 프레임에서 곡괭이 머리가 겹쳐 그려졌다. 20차 전체 100회, 잔액 1,830

## PixelLab 21차 (2026-12-05, 2-1c 화풍 B 캐릭터 세트, 105회 사용)

화풍 B(R63)로 기본 몸과 13동작을 다시 그려 게임에 넣었다(game-concept §14 2-1c). 잔액 1,836 → 1,731. 사람이 "필요한 만큼 쓰라"고 정함(2026-12-04). 다른 사람 그림은 넣지 않았다. 만든 스크립트는 `tools/art/style_b.py`(내려받기, 얼굴 고정, 시트, 팔레트, GIF).

- 기본 몸 후보 셋: `create_character` `mode: "v3"`, `size: 32`, `view: "low top-down"`, `outline: "single color black outline"`, `detail: "medium detail"`, 각 2회. 설명 "a young adventurer with <머리·피부>, plain <색> linen tunic with a brown leather belt, dark brown trousers and brown boots, empty hands, no hat, no weapon, no shield, no cape." + 19차 B 화풍 문장. 키 29~31px
  - 1번 갈색 머리·크림 옷 `b949e969-7b77-451f-b67e-ac6bfe3d685f` (**사람이 고름**), 2번 검은 머리·갈색 피부 `16a54bfa-0b95-48c6-b550-6928d24dee14`, 3번 생강색 머리·초록 옷 `39dc65f0-7b2e-47f1-9ea9-2b9834cf7c45`
  - 셋 다 걷기를 만들어 비교했다(`style_b_body_candidates_v01_{turn,strip,walk}`). 사람마다 다른 색은 2-2 캐릭터 만들기에서 팔레트 바꾸기로 한다(사람이 정함)
- 걷기: `animate_character(mode="skeleton-v3", template_animation_id="walking-6-frames")` 남·동·북, 후보마다 9회. 고른 몸의 group `f70aa53b-83db-42e3-89e7-7cf1cb8142d4`
- 템플릿 자세(skeleton-v3, 방향당 3회): idle `breathing-idle` `6c61b6f3-555e-4339-adf5-8085d5737012`, 피격 `taking-punch` `6e5a3969-ed4a-4f12-8a75-f86b6c263930`, 사망 `falling-back-death` `675db640-564a-4605-b9d6-7f8678a69f68`, 던지기 `throw-object` `872467ac-118c-4e4c-810a-27de49d84c26`
- 도구 동작(v3, 방향마다 따로 1회, `custom_start_frame` = 걷기 첫 장을 64칸 (16, 16)에 둔 그림, 동·북과 대부분의 남은 `end_frame`도 같은 그림): 곡괭이·괭이·낫·마법·도끼 6프레임, 물주기·검·활 8프레임. 설명은 10~14차의 채택 설명에 "exactly one <도구>", "no motion trails, no swoosh lines, no effects"를 더했다. 채택 group (남 / 동 / 북)
  - 곡괭이(다시 뽑기 2판) `1b2e3b93-1f22-4d52-9378-ea802762d867` / `88f81889-e9fa-4ce4-8162-7a701a6d0d75` / `a24c6e49-34a7-4e7a-bce4-02f0efdffbb6`
  - 괭이 `15190b2d-7c7b-4a2b-bc34-01bc7a5779f3`(2판) / `90f493d9-a936-49ba-9da7-db5df9ae2a41` / `0fa762a7-ea21-4ada-85bb-da0a0519cd06`
  - 낫 `fe13db0f-4456-415b-bfe1-25935c143c9f` / `cb307668-e070-4ec4-a1f1-fe8863118102` / `6a0b2b18-24f3-46c8-b890-f78a70fd4f45`
  - 물주기 `9d5e095b-50f9-4d3d-b0ca-a73ace5ffccb`(2판, 물뿌리개를 몸 옆에) / `04a5cf0c-6757-4bad-a63e-fc95973907c2` / `0b5c17a7-3ee8-421a-b87f-9ae7c1a47581`
  - 검 `020ce6f3-ae21-41ae-a170-269162685030` / `6fdc998b-c1b3-4c84-bb1b-071ae70115fe` / `8eab108d-1ec5-4549-adc9-fef2ae87f4cb`(2판, 대각선 베기)
  - 활 `a4be6edc-ce57-4163-8ccb-7a71c8f564c2` / `68d140d1-5fcb-428c-b652-d594f42f9f4a` / `8729a968-3c03-43d0-8e92-f7bb2565d3a5`
  - 마법 `a47d88a9-2c28-4c82-b307-0b80f58f3ba4` / `0e4d8453-5e9e-48ae-820c-e829c46468bc` / `6bdc50a3-7bdc-404d-8066-e0589279c5ca`
  - 도끼 `8c7009de-547e-4330-8c06-bf0bfb6373c0` / `64f0c6a6-e130-4bd9-b8e9-5cbdf348223a` / `00307350-a650-4ffb-9da2-28c5b847e03c`
  - 버린 판: 곡괭이 1판 남 `c1149e79-787d-43e1-877e-33f9035a0289`·동 `18476cfc-9ae0-4c70-9b19-0d05f8c3c5ea`·북 `dd884a67-0d7a-475c-9774-a075f9637f23`(흰 휘두름 자국, 남은 곡괭이가 둘), 괭이 1판 남 `f49ad260-e00d-4475-9c4a-35925303b0fa`(가로 막대), 물주기 1판 남 `96b33976-a40a-4178-89f0-ec3c9c06ee7e`(물뿌리개가 회색 앞치마처럼 몸에 붙음), 검 1판 북 `7531a306-d3e2-435e-b9b7-ecb5f402f2ea`(거의 안 휘두름)
- 손질(`style_b.py`, 무료)
  - 얼굴 고정: 걷기는 20차 `skel_lock` + `add_bob`. 다른 동작은 프레임마다 기준 머리(회전 그림 또는 시작 그림의 위쪽 절반)를 ±6px에서 찾아 붙이고, 그 위 4px 안의 머리색 픽셀을 지운다(겹친 머리카락). 머리의 절반 넘게 안 맞는 프레임(피격·던지기에서 머리가 기울 때, 쓰러지는 사망)은 AI 머리를 둔다
  - 자르기: skeleton-v3는 모든 템플릿에서 캐릭터를 캔버스의 같은 자리에 두므로 모든 자세를 같은 자리로 자른다(방향마다 걷기 바닥 줄 = 발 y=31, 더 내려가는 발은 1px까지만 올림). 도구 동작은 첫 장에서 시작 그림을 찾아(모두 차이 0) 64칸에 맞춘다
  - 사망은 누운 몸이 32를 넘어 64칸(발 y=47)으로 했다(게임 rig_data CELLS)
  - 색: 회전 그림 셋의 색(33색)에 시트마다 도구·효과 색을 8색까지 더해 모든 픽셀을 맞추고, 거의 검정인 외곽선을 따뜻한 갈흑 (34, 20, 22)로 바꿨다(brief §5.6 ●). 시트당 32~41색
  - 맞는 프레임: config의 맞는 열(곡괭이·괭이·낫·도끼·마법·던지기 3, 검 4, 물주기 5, 활 6)에 닿는 그림이 오도록 시트 안에서 순서만 바꿨다(`RETIME`, 프레임 수 그대로). 검 남 1장 당김, 물주기는 물 붓는 장을 5에, 활은 쏘는 장을 6에, 마법은 빛이 가장 센 장을 3에
  - 표식: 5~7차 레이어가 새 몸의 32 프레임에 그대로 맞아(겹쳐 보기 확인) 외곽선만 바꿔 `sig_*_v02`(주머니 `v03`)로 두었다. 후광은 머리 위 줄 0
- 결과: `base_body_v03_<동작>.png` 13장, `sig_*` 5장, 미리보기 `base_body_v03_anims.gif`·`base_body_v03_actions.gif`(2배), 게임 화면 `base_body_v03_ingame.png`. 걷기 얼굴 변화 0%(남·동·북), 발 줄 흔들림 0~1px, 오르내림 2프레임, 팔·몸통 움직임 남 26%·북 23%(팩 범위), 동 56%(옆모습이라 큼)
- 남은 흠
  - 곡괭이 동·북의 휘두르는 장에 흰 호(휘두름 자국)가 남았다
  - 괭이·곡괭이·도끼 남은 끝 그림 없이 뽑아서 마지막 장이 시작 자세로 돌아오지 않는다(반복할 때 한 장 튐)
  - 피격 동 2·3장, 던지기 남·북 4장, 사망 눕는 장은 AI 머리다
  - 색이 16색 안팎(2026-12-04 조사의 ○)보다 많다(33색 + 도구색). 얼굴 고정과 한 팔레트로 깜빡임은 없앴다

## 22차 (2-2, 2026-12-05): 몸 색 바꾸기 그룹 (생성 0회)

사람마다 다른 색(● brief §5.6 R64)을 팔레트 바꾸기로 하려고 21차 시트를 손질했다. 생성 도구는 쓰지 않았다.

- 바꾸는 색: 머리 4색(#ab5e37 #793f2d #6d352a #522625, 가장 어두운 #411a26은 신발과 같은 색이라 그대로), 옷 6색(#f1e3c5 #bba18e #b6998a #aa8881 #a17d7b #977172). 피부·눈·표식 레이어는 바꾸지 않는다
- 21차 시트는 이 색을 신발 밑창·허리띠·도구 자루·곡괭이 머리·활시위에도 썼다. `tools/art/swap_groups.py`가 프레임마다 머리(머리색의 가장 큰 덩어리, #411a26으로 이어진 것까지)와 옷(몸통 칸 안의 옷색 덩어리, 사망은 가장 큰 덩어리와 그 아래 6줄)을 찾고, 나머지 같은 색 픽셀을 파랑 1만큼 옮겼다(눈에는 같다). 3,470픽셀, 다시 돌리면 0. 머리색으로 그린 옆모습 눈동자(흰자·피부 옆)도 그대로 둔다
- 게임: `actors/body_colors.gd`의 셰이더가 정확히 그 색만 프리셋 램프로 바꾼다. 프리셋(PROVISIONAL): 머리 갈색·검정·금발·붉은색·잿빛, 옷 생성·진홍·남색·이끼·보라·검정. 화면 `game/shots/s22_menu.png`

## 새 화풍 스킬 효과 (2-3 R73, 2026-12-09, 생성 0회)

vfx_workbench로 만든 스킬 효과 19개. 기록은 `fable-skill-vfx/prompts.md`

## 맞은 적 위의 별 불꽃 (2026-12-30, 생성 0회)

18차의 `hit_spark`는 첫 두 장이 꽉 찬 원이라 맞은 적을 0.2초쯤 덮는다(시프의 연속 베기에서는 내내). 손으로 찍은 네 장으로 바꾸었다: 가운데가 작은 별, 날아가는 빛살, 짧아진 빛살, 점. 칸과 가운데(26×27, 3×2, (13, 14))와 빠르기는 그대로다.

- 다시 만들기: `uv run -q --no-project --with pillow python -B assets/concept/03-pixel/fable-hit-star/src/build.py --copy` → Godot `--import`
- 쓰는 곳(`core/feel.gd`): 제 크기로 뜨는 것(적이 맞음, 비켰다, 망치질, 장비가 부서짐). 반 크기로 옆에 뜨는 것(플레이어가 맞음, 불에 데임, 벽과 나무 파편, 은 장비의 불티)은 `hit_spark` 그대로다
- 견준 것: 지금 것 / 반 크기로 옆에 / 별. 처음 보는 모델 셋이 세 장면에서 모두 별을 1등으로 골랐다. 별의 흰 알맹이가 얼굴을 덮는다는 말에 알맹이를 9px에서 5px로 줄였다(줄인 판은 다시 묻지 않았다)
