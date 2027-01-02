# Evensong: The Nine Lamps — 컨셉아트 브리프

> game-concept.md의 아트 방향(§10)을 실제 이미지 도구에 넣기 위한 실행 문서.
> 기준: A안(32px 음울한 중세 픽셀 + 동적 조명) + 정렬형 탑다운. C안의 장식 언어는 제단과 UI에만.
> 캐릭터의 비율·선·색 단계는 디자인 규격 하나를 따른다 (R109, §5.6). 톤은 둘로 나눈다: 캐릭터·생활·꾸미기는 아기자기하게, 외부 위협은 북극성의 음울한 색으로 (R19, §5.6).
> 상태: 라운드 139 · 2027-01-02

## 0. 북극성 (● R94 · 2026-12-24 교체, 사람이 정함)

**북극성 = `assets/concept/04-env/solid-look/village_solid_v01.png`.** 이후 그림의 레퍼런스이자 판단 기준 (성화 UI 제외, §5.5). 가까이 본 그림과 걷는 화면은 같은 폴더에 있다. 이 느낌을 게임의 모든 요소에 적용하고 유지한다(§5.6 "모든 요소에 같은 느낌").
가을 숲에 둘러싸인 마을을 비스듬히 놓은 896×640 장면이다. 입체 모형을 도트로 찍은 건물·나무·소품, 땅에 지는 그림자, 되풀이되지 않는 바닥, 따뜻한 갈흑 외곽선. 코드로 만들었다(생성 0회, `solid-look/prompts.md`).
● HD-2D (R96): 이 장면의 색, 물건의 생김새와 배치가 기준이고, 화면의 원근·빛·그림자·흐림은 HD-2D 시험판(game-concept §10)이 기준이다. ○ HD-2D 게임 화면이 나오면 그 스크린샷으로 북극성을 바꾼다.

**이전 북극성 (R67~R93) = `assets/concept/04-env/fable-draft/village_front_v01.png`.** 팔레트와 사람 크기는 이 그림에서 이어졌다.
해 질 녘 마을을 정면 3/4로 본 458×256 장면이다. 빽빽한 잔소품, 색조를 옮긴 팔레트(황토·이끼 초록·테라코타·청회색), 부드러운 갈색 외곽선, 덩어리 명암, 작은 2등신 사람(약 17px).
- 도구: PixelLab Create Image Pro, 레퍼런스 없음, job d5ed1c09-bc8a-4971-8aa7-1f76f0e09eba. 프롬프트와 시험 기록은 `04-env/fable-draft/prompts.md`(PR #120)
- 아래의 v6는 R15~R66의 북극성이다. 파일과 기록은 남긴다

**이전 북극성 v6 (R15~R66) = `assets/concept/01-keyart/northstar_pixel_v6_final.png`.**
지상의 저녁, 제단 윗면의 등잔 9개(3×3), 그 빛 안에 인간·드워프·엘프가 셋씩 선 정렬형 탑다운 화면이다.
- 도구: 힉스필드 MCP → `seedream_v5_lite`, 16:9, quality high, 이미지 레퍼런스 = 아래 원본 키아트
- job: cc88a996-0f61-4849-93c0-7d1cf96d2e0b
- URL: https://d8j0ntlcm91z4.cloudfront.net/user_3JgRtXwbNoo2upapZF30zhtgJ8O/hf_20261001_231116_cc88a996-0f61-4849-93c0-7d1cf96d2e0b.png
- 프롬프트: §5.0

**원본 키아트 (북극성의 부모).** 회화체. 구도·배율·인물 배치의 원본.
- 파일: `assets/concept/01-keyart/keyart_seedream_v6.png`
- 도구: `seedream_v5_lite`, 텍스트만 (§5.1 프롬프트 그대로)
- job: 5d338aae-eefb-4689-804b-41f0e1b47669
- URL: https://d8j0ntlcm91z4.cloudfront.net/user_3JgRtXwbNoo2upapZF30zhtgJ8O/hf_20261001_230811_5d338aae-eefb-4689-804b-41f0e1b47669.png

**v1에서 바꾼 이유 (R15).** R6의 v1은 종족 배치(R9), 9인(R11), 지상+지하(R12), 가제(R13)보다 먼저 만들어졌다. 그래서 지하 동굴에 인간 비례 4명, 남색 그림자, 채도 높은 보라 덩굴로 그려져 있었다. v6는 이 네 가지를 고쳤고, 아이소메트릭 후보(v3)와 비교한 끝에 투영을 정렬형 탑다운으로 정했다. 엘프와 인간의 키 차이는 v6에서도 약하다(§7).
- v1 기록: 북극성 6e3a72c4-bafe-45c9-b21a-a42833eb35b6, 원본 d2440f66-cd96-4dce-bc45-7c140b397eed. 파일은 `northstar_pixel_v1.png`, `keyart_seedream_v1.png`로 보관한다. v1의 프롬프트·URL·당시 공통 접미어는 `assets/concept/01-keyart/prompts.md`의 v1 항목에 옮겨 두었다
- R6 비교군 (탈락): Nano Banana 2 (8519319d-6576-4c44-93b8-5e7b5caefb19), Nano Banana Pro (d55b86e8-0eac-4456-9ee8-5f7000e79d89). v1 원본과 같은 프롬프트(prompts.md의 v1 항목)
- R15 후보와 탈락작 31장의 job id, 측정값, 탈락 이유는 `assets/concept/01-keyart/prompts.md`

크레딧 기록: R6 1단계 5.5크레딧 (Seedream lite 1 + Nano Banana 2 1.5 + Nano Banana Pro 2 + 도트풍 1, 무료 플랜). R15 북극성 재작업 31크레딧 (starter 플랜, 잔액 274.5 → 243.5, 2026-10-02). 생성 전에는 `balance`로 실제 잔액을 확인한다.

상태: 1단계 완료 (R15 재채택). 2단계 완료 (R17, 도트풍 시트 9장, §5.2). 3단계 픽셀 전환은 화풍(R18), 톤·방향(R19), 캐릭터 키(R20, 약 30px), 클래스 표식 장비와 꾸미기(R21)를 정했다가, 비율과 화풍은 R109의 디자인 규격으로 바꿨다 (§5.6). 슬라이스 5클래스의 표식은 시험으로 모두 그려 봤다 (PixelLab 5~7차, R23·R24). 슬라이스 몸 동작 11개는 남·동·북을 모두 만들었고 (PixelLab 8~12차, R25·R28), 동작 중 표식은 레이어로 붙인다 (R27). 4단계는 PixelLab으로 바로 시작한다 (R28, §5.7). 4단계 1차 시험(27회)과 손질을 마쳤고 본 제작 계획은 §5.7이다 (R29). 4단계 본 제작은 2026-10-21 밤에 35회로 했고, 채택은 사람 확인 전이다 (R32, §5.7). 컬렉션 동물(사냥감 둘·희귀 셋)은 2026-11-08에 20회로 만들었고 채택은 사람 확인 전이다 (R48, §5.6 16차). 첫 보스 이단의 지도자는 2026-11-21에 25회로 만들었고, 같은 날 다섯 장면을 5회로 다시 뽑아 넷을 v03 시트에 넣었고, 남은 시전 남도 2026-11-23에 사람이 골라 넣었다. 채택은 사람 확인 전이다 (R51·R52·R53, §5.6 17차).

## 1. 단계

| 단계 | 산출물 | 도구 | 목적 |
|---|---|---|---|
| 1 무드 키아트 | 3~5장 중 1장을 "북극성"으로 채택 | 힉스필드 Seedream 5.0 Lite (완료, §0. R15 재채택) | 톤·팔레트·제단 빛 표현·투영 확정 |
| 2 클래스 시트 | 팔라딘 1장 먼저 → 팔라딘 도트풍 시트를 레퍼런스로 나머지 (완료, §5.2. R17 채택) | 힉스필드 `seedream_v5_lite` + 레퍼런스 이미지(`medias` image_references) | 실루엣과 클래스 색 확정 |
| 3 픽셀 전환 | 디자인 규격(R109, §5.6)의 몸에 꾸밈을 입힌 스프라이트, 아래·위·옆 + 좌우 반전, idle/walk/attack | PixelLab (+ Aseprite) | 실제 에셋 |
| 4 환경·오브젝트 | 제단, 오염 타일, 밭·작물, 작업대, 던전 1개 (○ §5.7) | PixelLab으로 바로 (● R28. 1~2단계 도구의 무드 그림은 건너뜀) | 슬라이스 환경 |
| 5 성화 UI | 코덱스 페이지, 기도 화면, 아이콘 프레임 | 이미지 모델 (+ Recraft 벡터) | 정적, 가장 쉬움 |

슬라이스 순서: 팔라딘 → 광부 → 아처 → 인도자 → 약초사 (R23, game-concept §12). 나머지 4개(마법사·시프·기술자·룬마스터)는 슬라이스 검증 후.

## 2. 도구 배정 이유

- 컨셉·키아트: 힉스필드는 여러 이미지 모델을 한 곳에서 쓰고, MCP로 클로드 대화창에서 바로 뽑을 수 있다. 미드저니 V7은 회화적 품질이 가장 높지만 세밀한 지시(특정 갑옷 수정)에는 약하다. FLUX.2 Pro는 프롬프트 충실도가 높아 "이 요소를 꼭 넣어라"에 강하다
- 픽셀: 범용 모델은 "픽셀풍" 그림을 만들 뿐 격자에 맞는 진짜 픽셀아트가 아니다. PixelLab은 격자 크기(16/32/64)를 이해하고 4·8방향 회전, 타일셋, 애니메이션 시트를 만들며 Aseprite 플러그인과 MCP 에이전트 툴킷이 있다
- 대량 일관성: 에셋이 수백 개가 되면 Scenario에 채택본을 학습시켜 스타일 드리프트를 막는다. 슬라이스 단계에서는 아직 불필요

## 3. 공통 스타일 접미어 (§5.2~§5.4 끝에 붙인다)

```
grim medieval fantasy, worn materials, plain gear and objects without emblems, symbols or letters,
warm brown-black shadows with no blue or navy in any shadow,
muted palette of ash/stone/leather with candle-gold accents,
no text, no letters, no watermark, no UI
```
접미어에는 그림자 색만 두고, 조명·렌더링(회화체·도트풍)·장면은 각 프롬프트 본문에 쓴다. R19부터 이 접미어(grim, muted)는 위협 쪽(적·오염·던전)과 북극성 계열 이미지에만 붙인다. 생활 쪽은 §5.6의 톤을 따른다. §5.0과 §5.1은 그 자체로 완결된 프롬프트라 접미어를 붙이지 않는다. 문장·상징을 막는 말은 신앙 상징(game-concept §7, 미결)이 정해지기 전까지 둔다.

네거티브 (지원하는 도구에서. `seedream_v5_lite`는 지원하지 않는다. 컨셉 이미지용이다. 게임 스프라이트의 비율은 §5.6의 디자인 규격이 정한다):
```
photorealism, anime, cute chibi proportions, bright saturated colors, modern or sci-fi elements,
isometric view, diamond-shaped tiles, emblems or sacred symbols on shields and clothing,
blue or navy shadows, text, watermark, blurry, extra limbs
```

## 4. 팔레트 코드 (프롬프트에 그대로 넣는다)

- 기반: #1a1714 #2e2a26 #4a423a #6b5e4f #8c7b66
- 신앙: #f4c95d #c9932b #9c6a1f #efe3c6 #6f5522
- 타락: #3b1f4d #5e2d7a #8a5fb0 #6f8f3a #d8d2c0
- 악마: #2a0808 #5c1010 #8f1a1a #c8321f #ff7a1a

북극성 v6 기준: 그림자는 따뜻한 갈흑이고 청색·남색이 없다. 오염의 보라는 가는 맥에만 쓰고 밝은 보라(#8a5fb0)는 면으로 칠하지 않는다.
○ 제안: 오염 신호인 병든 올리브 계열 녹색은 클래스 옷에 쓰지 않는다(약초사를 갈색·황토로 바꾼 이유. R29부터 오염 신호의 녹색은 병든 올리브만이다).
● (R23 제안, R29 사람이 정함) 작물·풀의 녹색은 생활 쪽 색이다. 오염 신호의 녹색은 타락 줄의 병든 올리브(#6f8f3a)만 쓰고, 오염에 시든 작물은 이 색과 잿빛으로 바뀐다(§5.7).
● 풀 초록 (R29, 사람이 정함): 생활 쪽 풀은 병든 올리브와 색상이 겹치지 않게 약 +15° 초록 쪽으로 옮긴다(풀 바탕 #99bd5a → #80bd5a). ○ 절차: PixelLab 풀 타일은 v02 풀 기준 타일로 이어 붙여 뽑은 뒤 `tools/art/regrass.py`로 옮긴다. regrass는 정해진 색 14개만 바꾸는 표라, 새 타일셋은 옮긴 뒤 남은 옛 초록을 찾아 표에 더하고(+15° HLS, `--selftest`로 확인), 풀 속 타일의 연보라 점은 `--delavender`로 지운다(흙 타일의 풀 쪽 가장자리 6색은 `--soil-edges`).

레퍼런스 이미지는 북극성(§0)을 넣는다(성화 UI 제외, §5.5). A~D 스타일 보드(`assets/concept/01-keyart/style-board-4options.png`)는 화풍이 섞여 있고 글자가 있어 생성 레퍼런스로 쓰지 않는다.

## 5. 바로 쓰는 프롬프트

### 5.1 무드 키아트 (1단계, 북극성 원본 v6에 쓴 프롬프트, 텍스트만)

```
Straight top-down 2D game view: the floor is a grid of square stone tiles whose edges run exactly horizontal and vertical in the image, like graph paper laid flat and seen from above at a steep angle; upright things show only a little of their front face, and the front edge of the altar is a horizontal line. Not isometric and not rotated: no diamond-shaped tiles, no diagonal grid lines, no vanishing point, no sky, no horizon. The frame shows about thirty floor tiles across; each figure is small, a human about one eighth of the image height, with open ground around everyone.

Exactly nine figures of three peoples, and height is how you tell the peoples apart: the three elves are clearly the tallest, a full head taller than the humans, very slender with long limbs and long pointed ears, so the elf archer and the elf mage stand taller than the paladin; the three humans are of medium height; the three dwarves are the shortest, two-thirds of human height, very broad and heavily bearded.

Evening on the surface of a dying land: thick ash and smoke hide the sunken sun, and the dead grass, packed earth and broken flagstones are tinted warm umber and dull ash-brown, not orange; the deepest shadows are the brown-black of old soot. No cave.

Center: a broad, low, square solid stone altar about three tiles wide, its edges parallel to the image edges, with worn gold-leaf rims. On its top, nine small clay oil lamps in three straight rows of three, with dark gaps between them: nine separate flames, all burning, the brightest point in the image. A thin thread of incense smoke rises. Their light makes one round pool of candle-gold about half the image wide over worn paving stones, fading softly at the rim, with no drawn line and no glowing ring on the ground. All nine figures stand inside the light, shadows pointing outward.

They stand in evening prayer, heads bowed, weapons lowered, in three groups of three. Above the altar, facing the viewer, the three humans: a paladin in worn plate and closed helm resting on a tall kite shield that is completely blank, flat dull steel with no emblem, boss or marks; a cleric in dull ivory robes and gold stole, one hand lifted to lead the prayer, the other holding a plain staff topped by a small flame; a herbalist in patched brown and ochre clothes with a bulging herb satchel.
Left of the altar, the three dwarves: a miner with a pickaxe and a small lamp on a round helmet, a smith with a heavy engraving hammer, and an engineer with a backpack of gears.
Right of the altar, the three tall elves: an archer in earth-brown leathers, hood down, with a longbow taller than the shoulders, the only bow in the scene; a hooded thief with twin daggers; and a mage in charcoal robes holding a small glowing crystal in one open hand. The space below the altar is left open.

Upper-right corner: a collapsed stone stairway sinks into a black opening, and corruption seeps out: grey cracked earth with thin dark bruise-violet veins, patches of dull olive mould, small bone-coloured nodules lying flat. Nothing grows upward; it is matte, unlit, darker than the lit ground, and stops at the rim of the light. Left edge: a dark rock wall with a few tile-sized chunks dug out.

Palette: 80% desaturated warm grey-brown #1a1714 #2e2a26 #4a423a #6b5e4f #8c7b66; light in candle gold and ivory #f4c95d #c9932b #efe3c6; corruption #3b1f4d #6f8f3a #d8d2c0, violet only in thin veins. Plain worn clothing in ash, leather and earth tones; no emblems, symbols, letters or marks on shields, clothing or the altar. Grim medieval fantasy, painterly concept art, clean readable shapes. No text, no letters, no watermark, no UI.
```
같은 프롬프트로 4장을 뽑아 2장이 엄밀한 정렬 격자로 나왔다(나머지 2장은 대각선 격자). 프롬프트의 "smith"가 룬마스터다("rune"이라는 단어를 피했다). v6에서 인물은 일렬 대형으로 섰다.

### 5.2 클래스 캐릭터 시트 (2단계, R17 채택)

● 시트 화풍은 도트풍이다 (2026-10-03 결정. 회화체는 32px로 줄이면 윤곽이 배경에 묻혔다). R17의 "팔라딘은 거구" 결정은 R18에서 폐지했다. 게임 스프라이트는 전 클래스가 같은 체형이다(§5.6). 시트의 거구 팔라딘은 컨셉 기록으로 남긴다.
R18부터 시트는 비례 기준이 아니라 의상·도구 기준이다 (무엇을 입고 무엇을 드는가). 게임의 기본 옷은 R108에 새로 그렸다(§5.6). 시트의 옷·모자는 참고다.
채택본 9장: `assets/concept/02-sheets/<클래스>_vNN_final.png`. 클래스별 CLASS LINE·팔레트·job id·선정 이유는 `02-sheets/prompts.md`.

```
Character concept sheet, front view and three-quarter view of the same character, full body.
<CLASS LINE> Clean silhouette readable at small size.
Plain dark background, soft even warm light, single character.
Use the first reference only for its palette and warm colour temperature; do not copy its scene.
Match the second reference's pixel rendering, dark outline and two-view sheet layout, but not
its armor, shield or body proportions.
Palette: <CLASS PALETTE>.
Rendering: pixel art character sheet, each view drawn as a <N>-pixel-tall sprite enlarged with
nearest-neighbour scaling, crisp square pixels on one strict grid, no anti-aliasing, no blur,
dark outline, limited palette of about 48 colours. [공통 접미어]
```

`seedream_v5_lite`, 4:3, quality high, 클래스마다 4장. 레퍼런스 두 개: ① 북극성 v6 (팔레트·색온도만) ② 도트풍 팔라딘 v04 시트 `fafe57aa-619e-4330-8547-7b398dc794b6` (도트 렌더링·외곽선·두 시점 배치만). 두 번째 레퍼런스의 장비가 새어 들어오는 클래스(시프 등)는 레퍼런스 문장을 "Take only the pixel rendering and dark outline from the second reference; ignore its armor, tabard, shield and body."로 바꾸고 CLASS LINE에 "No metal plate armor, no pauldrons, no tabard"를 넣는다.

종족 체형 문구: 인간 "medium build" (팔라딘만 "huge, hulking ... massively built"), 엘프 "tall, slender ... about seven heads tall, long pointed ears clearly visible", 드워프 "short, very broad ... about four heads tall and almost as wide as a human, not a child". 시트의 스프라이트 높이 N(인간 64 / 팔라딘 68 / 엘프 72 / 드워프 50)은 시트를 만들 때 쓴 프롬프트 값이다. 게임 안에서는 종족별 키 차이를 두지 않는다(R18, §5.6).

"rune", "glyph", "engraved"(갑옷에 쓸 때) 같은 단어는 글자·문양을 부르므로 프롬프트에 쓰지 않는다. "engraving hammer"(각인 망치)는 v6에서 문제가 없었다.

### 5.3 제단 (4단계)

R28부터 4단계는 PixelLab으로 바로 그린다(§5.7). 아래 힉스필드 프롬프트는 쓰지 않고, 제단 모양(낮고 넓은 정사각 석제단, 금박 테두리, 새김 없음, 윗면 등잔 9개 3×3)의 기준으로만 남긴다.

```
Straight top-down view of a portable stone altar for a grim medieval faith, isolated on a plain
dark background: a broad, low, square block of gray stone with worn gold-leaf rims, its edges
exactly horizontal and vertical in the image, not isometric and not rotated. Plain stone faces
with no carvings, symbols, letters or marks. On its top, nine small clay oil lamps in three
straight rows of three, nine separate flames; small offerings of bone and dried herbs at its base.
Use the reference only for its palette and warm colour temperature; do not copy its scene. [공통 접미어]
```

### 5.4 오염 지대 무드 (4단계)

R28부터 이 힉스필드 프롬프트는 쓰지 않는다(§5.7). 오염 땅의 색·질감(잿빛 균열 흙, 가는 보라 맥, 올리브 곰팡이, 뼈색 돌기)과 오염 원천(해골을 쌓은 이단의 제단)의 기준으로만 남긴다.

```
Straight top-down view of surface ground near a dungeon entrance being consumed by corruption:
square floor tiles whose edges run exactly horizontal and vertical in the image, not isometric
and not rotated, no diamond-shaped tiles, no diagonal grid lines. Grey cracked earth with thin
dark bruise-violet veins, patches of dull olive mould, small flat bone-coloured nodules, a
heretic's crude shrine of stacked skulls at the source. Everything lies flat, nothing grows
upward, matte and unlit. Palette: #3b1f4d, #5e2d7a, #6f8f3a, #d8d2c0 on ash black, violet only
in thin veins. Use the reference only for its palette and warm colour temperature; do not copy
its scene. [공통 접미어]
```

### 5.5 성화 UI (5단계, ○ 신앙 상징 결정 전 임시)

```
Illuminated manuscript page border with a stained-glass rose window motif, gold leaf on aged
parchment, a single small candle flame motif, abstract gothic tracery, symmetrical, flat
decorative design, high contrast, no symbols, no letters or script. Palette: gold (#c9932b,
#f4c95d), ivory (#efe3c6), deep red (#5c1010), ash black (#1a1714). No text.
```
성화 UI는 게임 화면과 다른 시각 언어를 쓴다(game-concept §10). 북극성은 레퍼런스로 넣지 않는다. 신앙 상징이 정해지면 다시 쓴다.

### 5.0 도트풍 재현 (북극성 v6에 쓴 프롬프트, 레퍼런스 = §5.1 결과 필수)

```
Re-draw the reference image as a pixel art screenshot of a top-down 2D video game, keeping the same composition, camera, scale, figures, altar and light layout. Keep the straight top-down grid: square floor tiles whose edges run exactly horizontal and vertical, not isometric, not rotated. Treat it as a 480 by 270 pixel game screen enlarged with nearest-neighbour scaling: every art pixel is a square block of the same size on one strict grid, no anti-aliasing, no blur, no smooth gradients, dithering only in the deepest shadows and in the falloff band at the rim of the light. The ground is built from 16-pixel tiles.
Keep three clearly different body heights as sprites: elves about 32 pixels tall and thin, humans about 28, dwarves about 22 pixels tall and almost as wide as a human. Each sprite has a dark outline and a readable role item: tall plain shield, staff with a small flame, herb satchel, longbow, twin daggers, small crystal, pickaxe and helmet lamp, engraving hammer, gear backpack. The altar keeps its nine lamp flames in three rows of three; each of the nine flames stays a separate bright dot, and they stay the brightest point on screen.
Re-map every colour to a limited palette of about 48 colours, even where the reference is cooler: shadows warm brown-black #1a1714 #2e2a26, ground ash and earth #4a423a #6b5e4f #8c7b66, light candle gold and ivory #f4c95d #c9932b #9c6a1f #efe3c6, corruption grey cracked earth with bone #d8d2c0 and dull olive #6f8f3a, violet only as thin dark lines #3b1f4d #5e2d7a. No blue or navy in any shadow. The flat corruption stops at the rim of the golden circle. Grim medieval fantasy, plain gear without emblems. No text, no letters, no watermark, no UI.
```
범용 모델의 "도트풍"이라 격자가 완전히 정확하지는 않다(바닥 빛에 부드러운 그라데이션이 남는다). 무드와 기준용이다. 진짜 도트는 §5.6. 프롬프트의 종족 키(32/28/22px)는 이 키아트에만 쓴 값이다. 게임 스프라이트는 R18부터 체형이 하나이고, R21부터 종족은 클래스와 무관한 꾸미기 파츠다(game-concept §3, §5.6).

### 5.6 픽셀 전환 (3단계, PixelLab, R19 톤·방향 · R109 디자인 규격)

● 새 화풍 (R67, 2026-12-08 사람이 정함): 북극성 `village_front_v01`(§0)의 정면 마을 화풍으로 다시 그린다. 지상 한 화면(지상 타일·나무·돌, 플레이어 몸의 걷기·idle)부터 하고, 게임에서 걸어 본 뒤 나머지로 간다 (game-concept §14 2-2b)

● 입체 모형 (R93, 2026-12-24 사람이 정함): 새 마을의 건물·나무·소품은 코드로 만든 입체 모형을 1픽셀 단위로 찍는다. 윗면이 보이고, 물건마다 방향이 다르고, 땅에 그림자가 진다. 빛은 왼쪽 위. 작은 소품과 꽃은 전에 만든 PixelLab 소품 64종(`fable-draft/props_small`)을 마을 색으로 바꿔 함께 쓴다

● HD-2D (R96, 2026-12-24 사람이 정함): 같은 입체 모형을 각도별 그림으로 찍지 않고 3D 메시와 도트 텍스처로 바로 쓴다. 텍스처 1픽셀 = 바닥 1픽셀(1칸 = 16px)을 지키고, 가까이 가도 도트 가장자리가 또렷해야 한다. 그림자와 빛은 그림에 굽지 않는다(물건 틈의 옅은 그늘은 된다)

● 새 맵 (R110, 2026-12-27 사람이 정함): 옛 맵 그림은 기록으로만 두고, 캐릭터 디자인 규격(R109)에 맞는 맵을 처음부터 새로 디자인한다. 캐릭터와 같은 참고 게임을 보고 만든다. ○ 그 게임을 재서 크기·재질·빛의 기준으로 삼고, 고유 문양과 건물 모양은 가져오지 않는다. 아래 ○는 시안용이다. R94·R96과 어긋나는 크기·카메라·빛은 사람이 시안을 보고 정한다(크기와 카메라는 사람이 맡겨 R112에서 먼저 정했고, 걸어 보고 바꿀 수 있다)
- ○ 크기: 새 그림은 바닥 1px에 도트 2개(1칸 = 32도트). R96의 "텍스처 1픽셀 = 바닥 1픽셀"을 옛 맵에만 쓰는 안이다. 옛 그림을 키워서 쓰지 않는다
- ○ 카메라 (R112, 2026-12-28 사람이 선택을 맡겨 에이전트가 정함): 세로 화각 28도. 마을·지상은 27.6도에 발이 위에서 63%, 던전은 32도에 60%. 인물은 화면 높이의 11%. 인물, 집, 풀을 위로 늘이지 않는다(옛 카메라는 1.274배). 까닭: 처음 보는 세 사람이 같은 크기로 27.6·30·32도를 견주어 순위가 갈린 25번 가운데 22번 27.6도를 골랐고, 인물 13.5%는 둘레가 좁고 10.5%는 작아 보였다
- ○ 크기(R112, 키 51도트 = 1로 셈): 문 1.12, 처마 1.35~1.45, 용마루 2.6까지, 등불 1.5, 울타리 0.4, 낮은 담 0.4~0.5, 가판대 0.43, 큰 덤불 0.42~0.5, 중간 0.30~0.36, 꽃 0.18~0.35, 참나무 2.1~2.4, 아이 0.70~0.75. 큰길 폭 1~1.25, 옆길 1 이상, 장터 깊이 5.5 이상, 제단 둘레 빈 바닥 2.5~3
- ○ 구도: 한 화면의 가운데는 빈 바닥(물건이 덮는 면적 1할 이하), 사람 키를 넘는 것은 가장자리에 2~3겹, 바닥은 넓고 조용하게, 화면마다 눈길이 가는 것 하나
- ○ 빛: 해는 왼쪽 약간 뒤, 그늘은 푸르게(아래 색 규칙의 "그림자는 따뜻한 갈흑, 청색 없음"과 R94의 "빛은 왼쪽 위"를 새 맵에서 바꾸는 안)
- ? 북극성(R94)도 새 맵의 그림으로 바꿀지

● 모든 요소에 같은 느낌 (R94, 2026-12-24 사람이 정함): 새로 그리거나 고치는 그림은 모두 북극성(§0)과 나란히 놓고 아래를 확인한다
- 두께가 보인다: 윗면과 옆면이 있고, 걸을 때 보이는 면이 달라진다(움직이지 않는 물건)
- 격자에 맞춰 줄 세우지 않는다: 방향과 크기가 조금씩 다르고, 어울리는 것끼리 모여 있다. 사람이 짓고 놓는 것은 격자를 따른다(R93)
- 빛은 왼쪽 위, 그림자는 땅에 진다. 물건의 외곽선은 따뜻한 갈흑 1px, 색은 북극성 팔레트에서. 캐릭터의 외곽선과 색은 디자인 규격(R109)을 따른다
- 바닥은 한 화면 안에서 같은 무늬가 되풀이되지 않는다
- 멈춰 있지 않다: 화면마다 바람·불·물·연기·동물 가운데 움직이는 것이 있다
- ● 톤 이원화(R19)는 그대로다. 던전과 적은 같은 입체감에 음울한 색을 쓴다
- ● 캐릭터·적·동물은 지금처럼 방향별 동작 그림을 쓰고(입체 모형으로 바꾸지 않음) 외곽선·빛·그림자·색만 맞춘다. 캐릭터의 외곽선과 색은 R109의 규격이 먼저다
- ● 메뉴·가방 같은 화면 글자와 창은 이번 적용에서 뺀다

- ○ 톤 이원화(R19), 클래스 표식 장비의 새 크기, 머리·옷 색 프리셋은 첫 화면 판정 뒤에 다시 본다
- ● 새 화풍을 기본으로 (R70, 사람이 정함): 남은 옛 그림을 차차 바꾼다(맵은 R110). 순서는 플레이어 몸의 동작(게임에서 아직 idle 정지 그림) → 2-3의 적(gameplay-design §9) → 그 밖
- ○ 이단 5종(R70): 플레이어와 같은 몸, 위협 쪽 색(R19: 잿빛·뼈·피빛, 이단 불은 악마 주황). 종류는 손에 든 것과 실루엣으로 읽히게 한다(단검·석궁·화염병·채찍·향로 지팡이). 걷기 6, idle 4, 공격, 피격, 사망, 남·동·북(서 = 동 반전). 걸을 때 얼굴 고정(`tools/art/facestab.py`로 잰다). 정예는 같은 그림의 색만 바꾼다(R84)

● 캐릭터 디자인 규격 (R109, 2026-12-26 사람이 정함. R18의 "Tiny Farm RPG 구조와 2등신", R20의 "키 약 30px", R22의 "모자는 머리 위 2~3px", R63의 "화풍 B"를 없애고 이것으로 바꿈):
- 기준은 사람이 고른 참고 게임의 주인공 한 장을 도트 단위로 따라 그린 그림이다. 여러 캐릭터의 평균을 내거나 비율을 새로 만들지 않는다
- 규격은 몸, 꾸밈 칸, 색 단계, 외곽선 규칙으로 나눈다. 규격에 참고 캐릭터의 꾸밈을 넣어 조립하면 따라 그린 그림이 그대로 나와야 규격이 맞는 것이다(재현 시험)
- 새 캐릭터는 꾸밈(머리, 옷, 모자, 손에 든 것, 색)만 바꾼다. 몸, 얼굴과 눈의 자리, 손발의 자리는 바꾸지 않아서 비율이 늘 같다
- 옆모습에서 잰 값: 정수리부터 발바닥까지 51칸, 머리 17칸(3등신), 머리 폭 16칸, 옆얼굴 살 4칸, 눈 2×3칸. 묶은 머리, 깃, 모자는 이 밖으로 솟는다
- 외곽선은 검정에 가까운 1칸이고, 안쪽 그림을 상하좌우로 한 칸 둘러싼 것이다
- 비율과 그리는 규칙만 가져온다. 참고 게임의 그림, 따라 그린 도트, 그 캐릭터의 꾸밈은 저장소와 게임, 생성 도구에 넣지 않는다
- ? 규격의 몸, 얼굴, 색 단계는 따라 그린 그림에서 나왔다. 게임에 그대로 쓸지, 같은 자리와 치수로 우리 도트를 새로 찍을지 사람이 정한다. 정하기 전에는 규격으로 만든 그림을 저장소와 게임에 넣지 않는다
- ? 정면과 뒷모습의 규격, 걷기와 동작, 칸 크기, 지금 그림을 바꾸는 순서. 옆모습 규격은 재현 시험을 통과했다(12-26). 나머지는 차례로 사람과 정한다
- 바꾸기 전까지 게임에 든 그림(`fable-surface/src`)은 그대로 두고 고침만 한다. 그 그림을 코드가 읽는 칸은 32×32(발 y=31), 도구 동작과 사망은 64×64(발 y=47)이다. 지금 그림은 키 약 19px, 따뜻한 갈흑 1px 외곽선, 재질마다 2~3단 명암이다. 새 규격의 기준이 아니다

● 다섯 직업의 컨셉아트와 그리는 차례 (R119, 2026-12-30 사람이 정함):
- ● 차례: 컨셉아트를 확정한다 → 확정한 그림을 기준으로 정면, 옆, 뒤의 그림을 다시 만든다 → 그 세 그림을 기준으로 도트를 찍는다. 컨셉아트를 바로 도트로 옮기지 않는다
- ● 슬라이스의 다섯 직업(팔라딘, 인도자, 아처, 광부, 약초사)의 컨셉아트를 확정했다. JRPG풍의 단순한 옷(큰 색 두셋, 겹은 적게)이고, 모두 20대 중후반으로 보인다
- ● 새 캐릭터 그림은 공개 저장소에 넣지 않는다 (R124, 사람이 정함). 컨셉아트도, 그것으로 찍은 도트도 비공개 저장소에 두고 배포할 때만 합친다. 그래서 코드는 이 파일들이 없어도 지금 그림으로 돌아야 한다. ● 냇가 마을, 던전, 시작 화면의 그림도 같다(R135, 사람이 정함. 전에는 미정)
- ○ 세 방향을 받는 기준(총괄): 모르는 사람 셋에게 한 장씩 보여 짐작한 나이가 25~29이고 가장 어린 대답도 20 이상, 뜻한 성별로 읽힘, 확정한 그림과 같은 사람으로 보임. 옆은 그림의 왼쪽을 본다. 손에 드는 것은 따로 그린다
- ● 보는 구도 (R122, 2026-12-31 사람이 정함): 사람은 캐릭터를 **내려다보고**, 캐릭터는 사람과 눈을 맞추지 않고 **세계의 땅과 나란히** 앞을 본다. 눈높이에서 그린 그림은 "게임내 세계속에 있는것같지 않은 느낌"이라고 했다. 카메라의 각도, 나아가 HD-2D도 이 방향에 맞지 않으면 통째로 바꿀 수 있다(● R96과 ○ R112를 고칠 수 있다). ○ 다섯 방향을 모두 30도 위에서 본 그림 하나로 마을과 던전에 쓴다: 정수리의 가마가 보이고, 눈이 머리의 아래쪽에 있고, 턱이 목을 거의 덮고, 닫힌 치맛단은 그릇처럼 둥글다. 카메라를 무엇으로 할지는 뼈대 시안을 보고 사람이 정한다(정하기 전에는 게임의 화면을 바꾸지 않는다)
- ● 게임의 캐릭터는 **약 3등신**이다 (R122. R120의 3.5등신을 고친다. 비율은 "굉장히 귀엽게", 얼굴의 도트는 그대로). ○ 키 88칸(머리 꼭대기에서 신발 바닥까지, 정면은 85), 머리 29칸, 허리는 42~44줄, 신발은 폭 12에 높이 15, 목은 보이지 않는다. 한 칸은 게임 px의 1/4이다. R109의 3등신은 이 다섯 말고 그대로다
- ● 얼굴은 사람이 고른 도트 "가"를 다섯 직업에 쓴다 (R120). 모든 방향과 동작에서 이 얼굴을 다시 그리지 않고 통째로 옮긴다. 입은 한 줄이다. 옆얼굴은 20도쯤 돌려 눈 앞에 볼이 남는 "B"다 (사람이 정함, 2026-12-30). 인도자는 R125의 새 얼굴이 먼저다
- ● 몸은 **여덟 방향**으로 그린다 (R120. R19의 네 방향을 고친다). ○ 다섯(정면, 앞대각선, 옆, 뒤대각선, 뒤)을 그리고 셋은 뒤집는다. 달리기의 대각선이 먼저, 걷기는 그다음, 마시기는 세 방향, 쓰러지기는 옆 하나부터 만들어 찍어 보고 정한다. 전송하는 방향은 지금처럼 넷이고 화면만 여덟이다
- ● 방향마다 기준 컨셉아트를 먼저 만든다 (R120): 얼굴과 시선이 방향마다 같은 사람이고, 대각선은 몸과 시선이 모두 45도이며, 그 각도는 다섯 직업이 같다
- ● 움직임은 재고 적은 뒤에 그린다 (R120): 다른 게임의 움직이는 도트를 재서 장마다의 기준을 문서로 만들고, 그 문서를 사람이 정한 다음에 도트로 옮긴다
- ● 움직임은 **적게 바꾸고 크게 보이게** 한다 (R122): 한 장에 바뀌는 도트는 적되 그 도트가 발, 머리끝, 옷자락의 바깥 선에 모인다. ○ 달리기는 두 걸음에 열 장, 한 장 4틱(0.067초)이다
  - 온몸이 한 덩어리로 장마다 0, 1, 2, 3, 2칸을 오르내린다. 멈춘 장과 한 장에 1칸 넘게 오르는 장이 없고, 좌우로 흔들지 않는다. 얼굴, 정수리, 가슴은 열 장이 한 그림이다
  - 걸음마다 한 번 두 발이 다 뜬다(옆에서 두 발의 바깥 끝이 53칸까지). 달리는 몸은 서 있을 때보다 12칸 낮다
  - 머리끝은 다섯 장을 두 번 쓰고 몸보다 한 장쯤 늦다. 이 박자는 모든 방향이 같다(다르면 방향을 틀 때 튄다). 긴 닫힌 치마는 옆에서 뒤 모서리만, 정면에서 두 모서리만 든다
  - 걷기는 따로 만들지 않는다. 대시는 방향마다 한 장을 10틱 동안 붙들고, 무겁고 긴 것은 뒤로 끌고 막거나 겨누는 것은 앞손에 둔다. 숨쉬기는 선 그림의 허리 위만 1칸 내렸다 올린다(네 장, 2초. 머리끝은 12틱 늦게)
  - 재는 기준(옆모습): 바뀐 도트가 몸의 28~52%, 바깥 선의 바뀐 도트 가운데 발과 머리끝의 몫이 70% 이상
- ● 다섯의 기본 옷은 확정한 컨셉아트의 옷으로 바꾸고(R108을 고침), 인도자는 지팡이를 손에 든다(R92를 고침. ● R134: 등불 없는 나무 지팡이). 네 직업도 인도자와 같은 방식으로 완성하고, 마을 사람들과 상인은 그다음에 같은 도트로 다시 그린다 (R124, 사람이 정함)
- ● **인도자의 새 도트 초안이 끝났다** (R125, 2026-12-31 사람이 정함): 손으로 찍은 도트가 제자리를 맴돌아 PixelLab으로 바꾸었다. 서 있는 여덟 방향과 달리기이고, 정면의 얼굴, 옆과 뒤를 사람이 골랐으며, 왼쪽을 보는 얼굴은 오른쪽을 보는 얼굴의 거울이다. 새 말씀 없이 바꾸지 않는다. ○ 달리기는 여덟 장(R122의 열 장 대신)이고 머리 꼭대기가 방향에 따라 2~4칸 오르내린다. 등불 지팡이는 따로 그려 손에 얹으며, 뒤집은 방향에서는 왼손에 든다. ● 공격, 구르기, 맞기, 쓰러짐과 나머지 네 직업도 PixelLab으로 만든다 (R126, 사람이 정함. 인도자의 네 동작은 23.5회, 네 직업은 210회까지. 생성은 사람이 PixelLab 창에 직접 승인한 뒤에 시작한다). 한 직업씩 하고 팔라딘이 먼저다. 직업마다 정면과 옆모습을 사람이 고른 뒤에 달리기를 만든다. 무기와 도구는 따로 그려 얹는다. 받은 그림으로 우리 모델을 학습시키지 않는다(PixelLab 약관: 서면 허락이 있어야 한다)
- ● **새 인물은 모두 완성된 인도자에서 시작한다** (R127, 2026-12-31 사람이 정함): 얼굴, 고개와 시선의 각도, 키, 손발의 자리, 윤곽선은 그대로 두고 머리와 옷만 바꾼다. 따로 시작한 첫 벌은 규격이 저마다 달라 버렸다. 팔라딘, 아처, 광부, 약초사의 모습은 이 방식으로 다시 만든 두 안에서 사람이 골랐다. 쓰는 횟수는 총괄이 구독 안에서 정한다(R126의 상한을 고침). ○ 네 직업은 여덟 방향을 모두 그리고 뒤집지 않는다(땋은 머리, 어깨 쇠판, 주머니, 무기 쥔 손이 좌우로 다르다). 인도자만 다섯 방향을 뒤집어 쓴다. 무기는 등급(기본, 철, 은)마다 따로 그려 층으로 얹는다
- ● **무기는 손에 쥔 채로 그리고, 쓰러진 플레이어는 무릎을 꿇는다** (R128, 2026-12-31 사람이 정함). 빈손의 몸에 무기를 얹은 첫 벌은 동작마다 무기의 자리가 맞지 않았다. ● 쓰러진 상태의 이름은 전투불능이다: 한쪽 발은 딛고 한쪽 무릎은 꿇고 인상을 살짝 찌푸린다(테일즈위버를 본뜸). ● 광부는 곡괭이를 두 손에 바른 방향으로 든다. ● 인도자의 공격은 지팡이를 크게 뻗지 않고 간결하게 한다. ● 새 몸에는 머리색과 옷 색을 고르는 것을 두지 않는다(R64를 고침)
- ● **주민의 초안은 두 안을 모두 쓴다** (R129, 2026-12-31 사람이 정함): 농부, 여관 주인, 대장장이, 방앗간 주인, 상인, 순례자를 두 벌씩(가와 나) 만들었고, 한 벌을 버리지 않고 여러 마을에 다르게 세운다. ○ 지금은 한 세계에 마을이 하나이므로 세계의 씨앗으로 사람마다 가와 나를 정한다. 같은 세계에서는 늘 같은 사람이고, 세션의 모두가 같은 사람을 본다. 마을이 여럿이 되면 이웃한 마을은 서로 다른 쪽을 쓴다. ○ 큰나무 마을은 옛 작은 주민 그대로다. 그림은 저장소에 넣지 않는다(R124)
  - ○ 만드는 법: 무기를 쥔 상태를 먼저 만들고 거기서 움직임을 뽑는다. 옷이나 머리와 헷갈리는 쇠는 열쇠색(파란 옷에는 초록, 초록 옷에는 파랑)으로 칠해 받은 뒤 등급(기본, 철, 은)의 색으로 바꾼다. 그래서 등급마다 다른 것은 쇠의 색뿐이다. 무릎 꿇기처럼 낮은 자세는 상태로 만들면 선 키와 같은 높이로 나오므로 선 모습에서 이어 움직이게 받는다
  - ○ 자리: 칼은 오른손에 방패는 왼팔, 활은 왼손에 등에는 화살통, 낫은 오른손에(● R134. 전에는 왼손) 허리 아래로, 지팡이는 오른손. 전투불능에서도 무기를 놓지 않고 짚는다. 무릎을 꿇기까지 12틱, 일으키면 거꾸로 일어난다
- ● **적도 두 모습을 함께 쓴다** (R131, 2026-12-31 사람이 정함): 이단 다섯과 타락한 것 셋의 초안을 두 벌씩 만들었고, 한 무리에 두 모습이 섞여 나온다. ○ 어느 모습인지는 그 적의 번호로 정해져 세션의 모두가 같은 것을 본다. ○ 정예는 모양과 크기가 같고 색만 다르다: 옷이나 가죽의 넓은 면은 핏빛, 띠와 눈가리개는 금빛이다. ● 지도자와 성자의 초안은 다시 그린다. 그림은 저장소에 넣지 않는다(R124)
- ● **움직임을 다시 고친다** (R132, 2027-01-01 사람이 보드에 적음): 한 동작은 여덟 방향에서 드는 때, 닿는 때, 거두는 때가 같아야 하고 힘의 크기도 같아야 한다. 뒤를 보고 구를 때는 다리를 옆이 아니라 앞뒤로 뻗고 덜 숙인다. 앞과 뒤에서 본 활은 정면을 향하고, 곡괭이는 날이 앞을 향한다. 약초사는 어느 방향에서나 한 손으로 벤다. 뒤쪽 대각선에서는 얼굴이 비치지 않는다. 전투불능의 표정은 테일즈위버의 것을 살펴본 뒤에 정한다. ○ 무기를 휘두르기, 던지기, 마시기, 기술은 여덟 장이고 넷째 장이 닿는 장이다(활은 다섯째). 그 둘레로 셋은 드는 장, 둘은 머무는 장, 하나는 거두는 장, 마지막은 선 모습이다
- ● **움직임은 규격 하나, 겉모습은 조각** (R133, 2027-01-01 사람이 정함): 누구든 같은 규격(뼈대)으로 움직이고, 얼굴, 머리카락, 옷, 장비는 따로 그린 조각을 규격에 맞춰 겹친다. 처음에는 직업마다 정해진 조각을 입지만, 나중에는 고른 장비가 겉모습을 정한다. ● 공격 동작은 직업이 아니라 무기의 종류에 딸린다. ● 차례: 다섯 직업의 초안을 보드에서 마치고 → 그것을 기준 삼아 규격을 글로 세우고 → 조각으로 나눈다. ● 얼굴과 머리카락은 따로 그려 게임이 겹친다(얼굴 다섯과 머리 다섯이면 그림은 열 벌이고 모습은 스물다섯). 겹치는 곳은 정해 둔 앞뒤 차례를 따른다. ? 상의와 하의를 가를지는 시험을 보고 사람이 정한다. ○ 앞뒤 차례는 방향과 장마다 다를 수 있고, 긴 머리처럼 몸의 앞뒤에 걸치는 것은 두 조각이며, 투구를 쓰면 머리카락의 윗부분을 숨긴다
- ● **쥐는 법 둘, 무기가 고르는 동작** (R134, 2027-01-01 사람이 정함). 쥐는 법은 한손(검과 방패, 활, 낫, 지팡이, 나중의 쌍수)과 양손(곡괭이)뿐이다. 물뿌리개는 따로 둔 규격 하나이고 직업이나 장비에 따라 다르게 그리지 않는다. ● 공격 동작은 쥐는 법이 아니라 무기가 고른다: 한손의 내려베기, 횡베기, 찌르기, 활쏘기, 양손의 내려찍기, 두 손을 가슴 앞에 모으는 주문. 스킬은 새 동작을 그리지 않고 이 가운데서 빌린다. ● **인도자의 지팡이는 등불이 없는 단순한 나무 지팡이**이고(R92, R124를 고침), 세우지 않고 검처럼 한 손에 눕혀 든다. 마법을 쓸 때는 양손 동작도 빌릴 수 있다. ● 기본 공격은 이어진다: 팔라딘은 내려베기 → 횡베기 → 찌르기, 약초사는 횡베기 → 내려베기를 되풀이하고, 차례마다의 효과는 아직 두지 않는다(? 이미 있는 셋째 타의 효과를 둘지는 사람에게 물었다). ● 당장 필요한 동작만 만든다. 활 휘두르기, 양손의 횡베기와 찌르기, 쌍수는 쓸 때가 되면 그린다
- ● **달리기는 확정** (R135, 2027-01-01 사람이 정함): 다섯 클래스의 달리기가 움직임 규격의 첫 기준이다. 장비와 머리카락의 자잘한 어긋남은 지금 고치지 않고 장비별 조각의 도트를 나누어 그릴 때 고친다. ● 구르기에서 아처의 활은 앞으로 내밀지 않고 허리 옆에 눕힌 채 그대로 둔다
- ● **움직임의 규칙은 [design/motion-rules.md](design/motion-rules.md) 한 곳에 모은다** (R137, 2027-01-02 사람이 정함). 움직임은 그 문서와 대어 스스로 검수한 뒤에만 사람에게 보인다. 아래의 말과 다르면 그 문서가 맞다. 더한 것: 낫은 몸의 무게가 날을 따라 옮겨 가고, 구르는 동안 발은 장마다 변하지 않으며, 던진 손은 펴고 손목은 곧다
- ● **차례** (R137): 다섯 직업의 움직임을 규격으로 굳힌다 → 몸과 옷과 장비를 조각으로 나누어 찍는다 → 그다음에 갑옷을 입은 모습과 마을 사람들을 잇는다(사람들의 초안은 지금 것이 좋다). 주민의 걷기를 규격으로 삼아 다섯 직업의 걷기에도 쓴다
- ● **고른 그림** (R137): 지도자는 셋째 판의 가, 성자는 셋째 판의 다. 사슴, 여우, 은빛 사슴은 초안 그대로, 새끼 사슴과 산토끼는 작은 쪽, 부엉이는 더 작게
- ● **규격은 좋다고 한 그림에서 뽑는다** (R139, 2027-01-02 사람이 정함): 팔라딘과 아처의 그림을 장마다 그대로 두고 옷, 머리, 무기만 벗긴다. 다섯 직업이 그 몸 하나를 같이 쓰고, 윗옷과 아랫옷은 따로 입힌다. 방법과 검사는 [design/motion-rules.md](design/motion-rules.md)
- ● **셋째 던전의 땅은 검은 기둥굴이다** (R139). 함께 본 다른 초안은 버리지 않고 뒤의 던전에 쓴다
- ● **동작마다의 규칙** (R136, 2027-01-01 사람이 보드에서 정함). 오른쪽과 왼쪽은 화면이 아니라 그 인물의 것이다. 방향은 상, 우상, 우, 우하, 하, 좌하, 좌, 좌상으로 부른다
  - 내려베기: 오른쪽 위에서 왼쪽 아래로, 수평에서 60도로 세운 사선. 횡베기: 왼쪽에서 오른쪽으로, 끝나면 무기가 오른쪽에 넘어가 있다. 찌르기: 그 오른쪽에서 날을 앞으로 둔 채 시작한다. 낫도 같은 길이며 **날의 끝이 휘두르는 쪽을 앞선다**. 한 손 무기는 끝까지 한 손으로 쥔 것으로 보여야 한다
  - 구르기: 오른발이 앞, 왼발이 뒤다. 왼손은 앞으로 뻗지 않고 팔라딘이 방패를 든 각도만큼만 나간다(인도자, 약초사도 같음). 지팡이는 끝이 아니라 머리에 가까운 3분의 2쯤을 쥔다. ? 인도자가 구를 때의 지팡이 자리와 모양은 몸의 규격을 먼저 세운 뒤에 고친다(사람이 미룸)
  - 주문: 손만 모으는 것이 아니라 세운 지팡이나 무기를 두 손으로 쥐며 모은다. 무기가 옆에 따로 선 것처럼 보이면 안 된다
  - 던지기: 다섯이 한 규격이고 본보기는 아처다. 늘 오른손으로 던지고, 던진 뒤 손바닥은 아래를 본다. 여덟 방향의 때가 같다
  - 맞음과 활쏘기, 곡괭이는 지금 그림으로 받음. 전투불능은 한쪽 무릎을 꿇고 무기는 쥐던 손에 그대로 둔다
  - ○ 고친 여섯(내려베기와 찌르기, 낫, 구르기, 주문, 던지기, 전투불능)은 사람의 답을 기다린다. 답이 오면 그 그림으로 규격 표를 다시 잰다
  - ● 동작마다의 본보기(사람이 보드에서 고름): 달리기는 지난 그림이 바탕이고 어색한 방향만 고친다. 구르기는 오른발과 왼손이 앞, 왼발과 오른손이 뒤이며 무기는 뒤로 눕는다(양손 무기는 두 손으로 쥔 채). 맞을 때는 고개가 뒤로 밀리며 눈만 감는다. 한손 공격은 좌하의 내려베기처럼 깔끔하게 베고 거둔다. 활은 당기는 때가 쏜 뒤보다 짧고, 상과 하에서는 정면을 향한다. 활은 늘 왼손, 낫은 오른손이다(R128의 왼손을 고침). 곡괭이는 다리가 같이 움직이고 상과 하에서는 세로로 든다
  - ○ 공격은 여덟 장이고, 닿는 장은 한손 무기가 셋째, 활과 곡괭이와 주문이 넷째다(R132의 수를 고침). 지팡이 끝은 돌 머리이고(● R136, 사람이 고름), 빛은 주문을 외울 때만 거기에 맺힌다. 서 있을 때나 달릴 때는 빛나지 않는다. 지팡이는 손의 자리와 각도를 적은 표로 코드가 쥐이므로, 다른 지팡이도 같은 표로 쥔다

그 밖에 그대로인 규칙:
- ● 톤 (R19): 캐릭터, 월드 안의 상호작용, 생활 동사(채굴·건설·제작·기도 등), 꾸미기 요소는 아기자기하게 한다. 외부 위협(이단·타락 적, 오염 지대, 던전, 악마)은 기존 컨셉의 음울한 색으로 한다. 북극성 v6와 §4 타락·악마 팔레트가 위협 쪽 기준이고, 촛불 금빛은 양쪽에 쓴다
- ○ 해석: 제단의 빛(안전 반경) 안이 아기자기한 삶, 빛 밖이 음울한 위협이다. 빛 = 신앙 = 안전(game-concept §10)과 같은 경계를 쓴다
- ● 타일은 16px이다
- ● 모든 캐릭터가 같은 몸이다(R109의 규격). 종족별 키·체형 차이와 R17의 거구 팔라딘은 두지 않는다
- ● 클래스마다 기본 옷 한 벌이 있다 (R108, game-concept §3. 그린 파일은 `04-env/fable-surface/src/costumes.py`, 13동작 × 3방향, 생성 0회). 정면과 뒷모습은 좌우 대칭이고 두 눈은 얼굴 한가운데에 둔다(투구나 두건 아래에서 고개를 돌린 얼굴은 눈이 쏠려 보인다)
- ● 표식 장비는 옷과 따로 늘 보인다 (R21): 팔라딘 대형 방패, 시프 등의 쌍검(● R116, 사람이 정함. 전에는 허리), 광부 등의 곡괭이, 인도자 손의 나무 지팡이(● R134: 등불 없이 한 손에 눕혀. R92는 등불 지팡이, R124는 등에서 손으로), 마법사 떠서 따라다니는 책, 룬마스터 위성처럼 도는 룬, 약초사 허리의 씨앗주머니, 아처 등에 맨 큰 활, 기술자 허리의 망치(제작용, R22)
- ● 종족은 고르지 않아도 되는 꾸미기 파츠로 남는다 (R21): 엘프 뾰족 귀(모자·머리카락 밖으로 나오게 과장), 드워프 수염. 인간은 전용 파츠가 없다 (R22)
- R17 시트(§5.2, 02-sheets/prompts.md)의 옷·모자(팔라딘 닫힌 투구, 인도자 깊은 두건, 광부 램프 투구, 기술자 고글 등)는 참고다. 기본 옷은 R108의 그림이다
- ● 구도: 바닥은 위에서, 인물은 정면에 가깝게 (PixelLab `view: "low top-down"`). 타일·오브젝트 도구는 기본값이 high top-down이라 매번 명시한다
- 색: 생활 쪽은 따뜻하고 밝게(그림자는 따뜻한 갈흑이고 청색 없음. 캐릭터의 색 단계는 R109의 규격). 위협 쪽은 §4 타락·악마 팔레트와 북극성 v6(잿빛, 뼈, 가는 보라 맥). 두 쪽이 한 화면에서 대비돼야 한다. ○ 세부 생활 팔레트는 시험으로 정한다
- Tiny Farm 이미지는 생성 도구에 넣지 않는다. 라이선스가 AI 학습 사용을 금지하므로 구조는 말로만 옮긴다. 구매한 정식판은 저장소 밖 `C:\dev\share\refs\tiny-farm-rpg\`에 둔다 (R23, AGENTS.md. 재배포 금지라 커밋하지 않는다). 실측 구조는 아래 "Tiny Farm 정식판 구조"
- ● 방향 (R19): 아래·위·옆을 그리고 반대쪽 옆은 좌우 반전한다. 반전된 쪽에서는 방패 같은 한쪽 장비가 반대 팔로 옮겨 가거나 몸 뒤로 숨는다(2차 목업). PixelLab은 4방향(v3는 8방향)으로 만들고 남·북·동만 쓴다
- ○ 모션 프레임 (Tiny Farm 수치. 지금 그림의 수는 아래 "슬라이스 몸 동작"): idle 4, walk 6, 공격 6~10, 피격 4, 사망 4. 순서는 idle → walk → attack. 동작별 수치와 클래스 대응은 아래 "Tiny Farm 정식판 구조" (R23)
- ● 걷기는 6프레임이다 (R62, 2026-12-04 사람이 정함. 캐릭터를 다시 그리며 4프레임(스타듀 밸리, 그림 3장)과 비교한 뒤. 6프레임은 Tiny Farm·Witchbrook과 같다). 근거와 시안은 `03-pixel/prompts.md` 19·20차

○ 레이어 구조 (R21, 꾸미기를 위해 처음부터. 슬라이스는 기본값만 쓴다):
- 기본 몸(애니메이션 1벌) 위에 장비 파츠(하의·신발·상의·장갑·망토), 머리 모양, 종족 파츠, 모자, 표식 장비를 겹친다. 피부·머리·옷 색은 팔레트 스왑으로 바꾼다
- 그리기 순서표를 방향마다 둔다. 등 장비·망토·긴 머리는 남쪽에서 몸 뒤, 북쪽에서 몸 앞이다. 옆은 반전(R19)이라 한쪽에 찬 장비는 반대쪽으로 간다
- 단단한 파츠(투구, 방패, 망치 등)는 방향당 1장을 그리고, 기본 몸 프레임마다 기록한 기준점(머리·손·허리·등)에 붙인다. 동작 프레임에서는 자동으로 찾은 머리·몸통 이동을 기준점으로 쓴다 (R27, 아래 "슬라이스 몸 동작"). 흔들리는 망토·긴 머리는 프레임마다 그려야 해서 비싸다
- 만드는 법 (R23, 5차 시험으로 바꿈): 기본 몸의 방향마다 한 프레임에 PixelLab `inpaint_image`로 단단한 파츠를 그린다(마스크 = 파츠가 들어갈 자리). 마스크 밖은 기본 몸과 픽셀까지 같으므로 차이(`tools/art/layers.py diff`)가 곧 파츠 레이어다. 이 한 장을 걷기 프레임마다 몸의 움직임(몸통 줄 정렬)만큼 옮겨 붙인다. 표식 하나에 방향 3 × 10회 = 약 30회
  - `edit_image`는 남·북에서 몸 전체를 다시 그려 차이로 떼어낼 수 없었다(동쪽만 됨). 쓰려면 색으로 떼어낸다(`layers.py segment`, 장비 색이 몸 색과 다를 때만)
  - 떠 있는 표식(후광·책·룬)은 손으로 그려도 된다(5차 후광, 무료). 몸에 붙는 표식을 손으로 그리면 inpaint보다 확연히 거칠었다(5차 활)

○ 모자와 머리 모양 (R21):
- 모자는 머리를 가리는 정도로 3종이다: 투구(전부 가림), 두건·캡(정수리만 가리고 옆·뒷머리는 보임), 머리띠·관(안 가림). 머리 모양은 정수리·옆·뒷머리·앞머리로 나눠 그리고, 모자 종류에 따라 일부를 숨긴다. 머리 모양 × 모자 조합마다 그리지 않는다
- 종족 파츠는 모자 밖에 둔다. 엘프 귀는 어느 모자에서도 밖으로 나오고, 드워프 수염은 투구 아래로 나온다. 안 그러면 투구 하나로 종족이 사라진다
- 모자와 깃의 높이는 디자인 규격의 꾸밈 칸(R109)이 정한다. 지금 게임에 든 그림은 머리 위 5px까지다(R108). 떠 있는 표식(책·룬)은 별도 스프라이트라 이 제한을 받지 않는다
- ● 발 맞춤 (R23 제안, R26 사람이 확정. 5차 측정): 템플릿 걷기는 키 28px인데 머리 꼭대기가 모든 프레임에서 y=0에 붙어 모자 자리가 없고, 발 높이는 애니메이션마다 y=26~29로 달랐다. 모든 애니메이션의 발을 프레임 바닥(y=31)에 맞춰 옮기면 머리 위에 3~4px가 생긴다. 엔진의 기준점도 발에 둔다
  - 슬라이스 몸 동작 11개에 모두 적용했다 (R25, `layers.py pivot`. 표식 레이어는 그대로 두고 붙일 때 걷기와 같은 값만큼 옮긴다)
- ● 동작 칸 (R25 제안, R26 사람이 확정. 10차): 도구·무기를 든 동작은 64×64 칸에 저장한다. 몸은 32 프레임 그대로이고(발 y=31인 32 프레임을 칸의 (16, 16)에 둔 좌표, 발 줄 y=47) 도구만 그 밖으로 나간다. 곡괭이는 바닥을 칠 때 발 아래로, 칼은 몸 옆으로 32를 넘었고 48칸에서도 잘렸다. 도구가 없는 동작(idle·걷기·피격·던지기)은 32×32 그대로다
  - ● 사망 64칸 (R66, 사람이 정함): 지금 그림의 누운 몸이 32보다 넓어 사망도 64칸(발 y=47)이다. R26의 "사망 32칸"을 바꾼다. 32칸은 걷기·idle·피격·던지기
- ● 투구 숨기기 토글 (R22, game-concept §3): 숨기면 모자 레이어만 빼고 머리 모양을 전부 그린다. R108의 기본 옷은 모자가 몸 시트에 함께 있어, 토글을 만들 때 모자 없는 머리를 더 그린다
- 꾸미기로 더하는 모자·옷은 다른 클래스의 기본 옷(R108)을 떠올리게 하지 않는다. 문장 금지(신앙 상징 결정 전까지)는 모자에도 적용한다

○ 표식 장비 그리기 (R21):
- 몸에 붙는 것(방패, 쌍검, 씨앗주머니, 망치, 곡괭이, 활)은 레이어로 기준점에 붙인다. 떠 있는 것(책, 룬)은 몸과 따로 움직이는 스프라이트라 걷기 프레임마다 그리지 않아도 되고, 32 프레임 밖에 둘 수 있다. 룬이 몸 뒤로 돌 때는 몸 뒤에 그린다
- 허리의 셋(시프, 약초사, 기술자. ● R116: 시프의 쌍검은 등으로 옮겼고, 이 줄의 쌍검은 기록이다): 캐릭터의 허리는 몇 px뿐이라 몸 폭 밖으로 나오게 과장한다. 쌍검은 양쪽 허리에서 칼자루가 비죽 나오고, 망치는 자루가 아래로 길고, 씨앗주머니는 크고 둥글다
  - ○ 크기 (R24, PixelLab 6·7차): 몸통 절반쯤(폭 6~10px)으로 그리고, 허리띠에서 발 높이까지 처져도 된다. 폭 6~7px 주머니(6차)는 1배에서 기본 몸과 구분되지 않았고, 색을 바꿔도 마찬가지였다. 몸통 절반 크기(7차)는 1배 옆모습에서 확실하고, 앞·뒤는 곡괭이·활 정도다. 시프 쌍검·기술자 망치도 이 크기를 기준으로 본다
  - ○ 씨앗주머니 모양 (R24, 7차 `03-pixel/sig_herbalist_pouch_v02.png`): 오른쪽 엉덩이에 찬 진한 초록 천 주머니, 끈으로 묶은 입구에 두 잎 새싹. 풀밭의 중간 톤 초록에 묻히지 않게 진한 초록에 밝은 하이라이트를 넣는다 (§4 ● 생활 녹색, R29)
- 등의 둘(광부, 아처): 남쪽에서는 어깨 위로 솟은 끝만 보인다. 곡괭이 날(T자)과 활 끝(휜 호)이 확실히 달라야 한다
- 쓸 때(공격·채굴)는 방패·쌍검·곡괭이·활을 손에 든다. 책은 펼쳐지고, 룬은 날아간다. 슬라이스에서는 손에 든 모습을 동작에 그려 넣는다 (아래 "슬라이스 몸 동작", R25)
- ● 망치 둘 (R22): 기술자 망치는 제작·설치 동작에서만 손에 들고 공격에는 쓰지 않는다. 룬마스터는 공격할 때 마법 망치를 든다. ○ 마법 망치는 공격할 때만 나타나고 머리가 빛나서 기술자의 쇠망치와 다르게 보인다
- 룬은 글자 없는 빛나는 돌로 그린다 ("rune"·"glyph"는 프롬프트에 쓰지 않는다, §5.2)

○ Tiny Farm 정식판 구조 (R23. 구매한 팩의 PNG 크기와 픽셀로 셌다. 이미지는 쓰지 않고 구조만 옮긴다):
- 조립: 동작마다 피부(4), 눈(2종 × 색 4), 머리 모양(7종 × 색 4), 옷(1벌 × 색 5), 장신구(모자 여러 종, 엘프 귀, 수염), 도구가 각각 32×32 프레임 스트립이고, 동작마다 Aseprite 조립 파일이 있다. R21 레이어 구조와 같은 방식이다. 엘프 귀·수염도 장신구 레이어라 우리 종족 파츠와 같다
- 방향: 조립용 스트립은 방향 4묶음이고, 그중 두 묶음은 서로 좌우 반전에 1px 이동이다. 완성 캐릭터 시트는 3줄이다. R19의 "옆은 반전"과 같다
- 크기: 몸은 18px(y 8~25)이고, 모자는 머리카락 위 3px 안(y 4~6)에서 시작한다. 참고 기록이고 우리 비율의 기준이 아니다(R109)
- 몸 동작을 도구끼리 나눠 쓴다. 곡괭이·괭이(·잠자리채)가 한 동작, 도끼·낫이 한 동작이고 도구 레이어만 바꾼다. 도구 레이어는 도구마다 10벌이고, 무기·방어구 아이콘의 재질도 10단계(나무·구리·철·금 …)다. 우리 곡괭이 등급(gameplay-design §3.1)과 같은 구조다
- 동작과 방향당 프레임, 우리 쓰임:

| Tiny Farm 동작 | 프레임 | 우리 쓰임 (○) |
|---|---|---|
| idle · walk · run | 4 · 6 · 8 | 공용 |
| 곡괭이·괭이 | 6 | 광부 채굴, 밭 일구기 (Tiny Farm은 한 동작, 슬라이스는 따로 R25) |
| 도끼·낫 | 6 | 수확(낫), 벌목 |
| 물주기 | 8 | 약초사 물주기 |
| 삽 | 5 | 2차 |
| 검 | 10 | 팔라딘·시프, 룬마스터 마법 망치 |
| 활 | 7 | 아처 |
| 마법 | 6 | 인도자 기도·치료, 마법사 |
| 들어 올리기 · 던지기 | 4 · 5 | 약제 투척(약초사), 함정 설치(기술자, 2차) |
| 쓰다듬기 | 3 | 동물 (2차) |
| 피격 · 사망 | 4 · 4 | 공용 |

- 슬라이스 몸 동작 (○): 공용 idle·walk·피격·사망 + 곡괭이·괭이, 낫, 물주기, 검, 활, 마법, 던지기 = 11동작 × 남·동·북. 모두 만들었다 (R25, PixelLab 8~10차, `03-pixel/base_body_v02_<동작>.png`). 방향당 프레임은 idle 4, 걷기 6, 피격 6, 사망 7, 던지기 7, 곡괭이·괭이·낫·마법 6, 물주기·활·검 8이다
  - ● 손에 드는 도구·무기는 동작에 그려 넣는다 (R25, 슬라이스 한정. 9차 뒤 사람이 고름). AI 공격 동작에서 무기만 색으로 떼어낼 수 없었다(9차). 그래서 곡괭이와 괭이도 동작을 따로 만들었다
  - ○ 도구를 레이어로 얹는 방식(몸 동작 나눠 쓰기, 도구 등급의 겉모습)은 2단계로 미룬다. 그때 도구 동작 7개를 다시 만든다 (game-concept §3 외형 꾸미기의 경고와 같다)
  - ● 동작 중 다른 표식은 레이어로 붙인다 (R27, 사람이 정함. R25의 ? 해소). 그 동작에서 손에 들지 않는 표식(팔라딘 검 동작의 방패, 약초사 농사 동작의 씨앗주머니, 광부·아처가 농사 동작을 할 때 등의 곡괭이·활 등)은 동작에 그려 넣지 않고, 걷기용 표식 레이어 한 장을 동작 프레임마다 붙인다. 생성이 들지 않고, 클래스·동작이 늘어도 비용이 그대로다. 무료 시험 `03-pixel/stage3_signature_actions_v01_{south,east,north}.gif`
    - 위치: 프레임마다 시작 그림(걷기 첫 프레임)의 몸통 줄과 머리 줄이 가장 많이 겹치는 이동을 자동으로 찾는다(색이 맞는 픽셀 수 기준, 몸통 ±4px, 머리 ±8px). 방패·등 표식·허리 표식은 몸통 이동을, 후광은 머리 이동을 따른다
    - 손에 든 도구가 곧 그 클래스의 표식이면(광부의 곡괭이 동작, 아처의 활 동작) 등 표식을 숨긴다
    - 사망은 쓰러지기 시작하는 프레임부터 표식을 숨긴다(후광은 꺼진다). 누운 몸에는 이동만으로 붙일 수 없었다
    - 남은 흠: 몸이 뒤로 크게 젖혀지면 등 뒤에 그린 표식이 잠깐 가려진다(피격 동). 두 손 도구 동작에서 방패는 팔을 따라가지 않고 옆구리에 머문다. 옆모습 방패는 고리로 읽힌다(5차와 같음)
- 작물: 16px 칸 한 줄에 씨앗 → 커지는 성장 칸 4~6개 → 수확물 1칸이다(토마토·옥수수·피망은 성장 칸이 6~8개). 키 큰 작물은 16×32 칸이다. 봄 12종, 여름 12종, 가을 6종에 과일나무가 따로 있다
- 작업대: 연금술대, 모루, 화로, 작업대, 냄비, 발효통, 벌통 등 13종. 약초사의 조제대는 연금술대 자리다 (gameplay-design §3.8)
- 적: 슬라임, 고블린 외에 버섯 적과 독꽃 적이 있다. 약초사의 독초·균류 재료를 타락한 식물에서 얻는 아이디어로 쓴다 (game-concept §9.7)

PixelLab 설정 (R109 전의 기록, 2~4차 시험. 새 캐릭터에는 쓰지 않는다. 비율과 몸은 위 디자인 규격이 정한다):
```
create_character  mode: "v3", size: 32, view: "low top-down",
  outline: "single color black outline", detail: "medium detail"
아군: "cute chibi <human | elf | dwarf> <class>, about two heads tall with a big head and small body,
  <종족 파츠: long pointed elf ears clearly sticking out | big beard>, <모자>, <옷>, <도구>, cozy warm colours, friendly"
적:   "chibi <적>, about two heads tall with a big head and small body, ..., grim and menacing,
  desaturated ash, bone and dark violet colours, no blue"
```
기본 모드 + chibi 프리셋은 2차에서 탈락했다(열린 투구, 방패 문장, 북쪽이 앞모습). v3 size 32의 결과(키 약 30px)를 그대로 썼다(R20, R109에서 없앰). 캐릭터당 2회.
R21부터 아군은 클래스 캐릭터를 통째로 뽑지 않고 기본 몸 + 파츠로 만든다(위 레이어 구조). 그때 기본 몸은 위 아군 프롬프트에서 종족·클래스·모자·도구를 빼고 뽑았다. R109부터 기본 몸은 디자인 규격의 몸이다.
- ○ 걷기: 템플릿(`walking-6-frames`, 방향당 1회)으로 남·동·북을 만들고, 서쪽은 동쪽을 좌우 반전한다. 빠진 장비 픽셀은 다른 프레임에서 복사해 채운다(4차: 남쪽 방패 2프레임). skeleton-v3는 장비를 지키지만 20px에서 거의 움직이지 않았다(3차)
- ○ 몸 동작 (8~12차, R25·R27·R28): 템플릿이 있으면 템플릿(idle `breathing-idle`, 피격 `taking-punch`, 사망 `falling-back-death`, 던지기 `throw-object`), 없으면 `mode: "v3"`로 만든다. 둘 다 방향당 1회다. v3는 `custom_start_frame_base64`에 그 방향 걷기 첫 프레임(v01)을 넣고, 도구 모양을 구체적으로 쓴다(설명은 03-pixel/prompts.md 10차). 다시 뽑기를 셈에 넣는다 (10차는 첫 판 20회에 다시 뽑기 10회). 뒷모습 도구는 몸 옆에 들게 쓰고, 설명 끝에 "same clothes and colours throughout"을 붙인다(11차). 몸이 정면으로 돌면 `end_frame_base64`에 시작 그림을 넣는다(12차)
- 이단 적 스프라이트 (13차, R34, 2026-10-22 낮, 채택 후보, 사람 확인 전): 2단계 시험의 이단 캐릭터를 그대로 써서 걷기·idle·피격·사망은 템플릿, 공격은 v3(칼 베기)로 남·동·북을 만들었다(18회, 승인 25회). 기본 몸과 같은 시트 배치(32칸 발 y=31, 공격 64칸 발 y=47)로 손질했다(23색 위협 팔레트, 외곽선을 1px로 닫음, 동쪽 줄 +2px로 동↔서 튐 없앰). 칼은 공격에서만 보이게 해서 칼날이 곧 공격 예고다. "rusty curved knife"는 연어색이거나 거의 안 보였고, "short curved knife with a grey iron blade ... clearly visible (outside the body) in every frame"으로 다시 뽑아 세 방향 모두 보였다. 남은 흠: 두건 끝이 회전 그림보다 납작함(템플릿이 위를 자름), 남쪽 공격의 칼날이 커서 얼굴을 가림, 남쪽 걷기 3프레임의 발이 1px 뜸. 시트는 `03-pixel/heretic_v02_<동작>.png`, 목업은 `heretic_v02_mockup.png`(저녁 오염 지대)·`heretic_v02_mockup_dungeon.png`, 기록은 `03-pixel/prompts.md` "PixelLab 13차". 공격이 맞는 칸은 게임 쪽 임시값이다(game/README.md)
- 도끼질 동작·나무·그루터기 (14차, R39, 2026-10-25, 채택 후보, 사람 확인 전): 도끼질은 v3로 남·동·북을 만들어 낫 시트와 같은 배치(64칸 발 y=47, 6프레임)로 손질했다. 세 방향 모두 같은 열에서 내리친다(게임은 아이템마다 맞는 프레임이 하나다). 나무는 `create_map_object` 후보 셋 중 하나(64×80)를 손질했고, 그루터기는 그 나무 밑동을 손으로 잘라 만들었다(생성 없음). 10회 사용(승인 12회). 동·북 첫 판은 도끼가 둘로 보이거나 맞는 프레임에서 사라져서 "one single axe that stays in the hands ... small blade ... just in front of the body"로 다시 뽑았다. 남은 흠: 북쪽 도끼질은 머리 위로 들었다 발치를 쳐서 곡괭이질처럼 보인다(다시 뽑기 둘도 실패). 남쪽 날이 넓어 양날처럼 보인다. 북쪽에서 다가오는 캐릭터를 수관이 가린다. 그루터기 단면이 1배에서 작다. 나무껍질·나이테·도끼 쇠 색은 04-env 아이템 색이라 §4 팔레트 밖이다. 파일은 `03-pixel/base_body_v02_axe.png`, `04-env/tree_v02.png`·`stump_v01.png`, 목업은 `04-env/stage4_tree_mockup_v01_*`, 기록은 `03-pixel/prompts.md` "PixelLab 14차"와 `04-env/prompts.md` "M7 나무·그루터기"
- 사냥감·희귀 생물 (16차, R48, 2026-11-08, 채택 후보, 사람 확인 전): v3는 글로만 주면 사람 모양만 그리므로, 네발짐승 넷은 `mode: "standard"`의 동물 템플릿으로 만들었다(토끼 cat, 사슴·은빛 사슴 horse, 등불 여우 dog, 캐릭터당 1회). 올빼미는 동물 템플릿이 없어 standard 사람형 골격(chibi 프리셋)으로 만들었는데 사람 모양이 아니라 올빼미로 나왔다. 걷기는 템플릿(`walk-6-frames`, 올빼미는 `walking-6-frames`, 방향당 1회)으로 남·동·북을 만들고 서쪽은 동쪽을 반전한다. 20회를 썼다(승인 25회, 5회 남음, 견적은 v3 기준 캐릭터당 2회였다). 손질(`tools/art/creatures.py`): 종류마다 칸 하나에 발을 맨 아래 줄로, 사슴 남쪽의 회색 얼룩을 지움, 외곽선 없이 나온 은빛 사슴에 외곽선을 그림, 올빼미의 뒷모습에 그려진 얼굴을 깃털로 덮고 북쪽 걷기의 앞모습 한 장을 바꿈. 1배에서 색과 실루엣으로 갈린다(갈색 토끼, 주황 여우, 점박이 사슴, 큰 뿔의 흰 사슴, 흰 올빼미). 남은 흠: 올빼미가 회색이 아니라 흰색, 여우 꼬리의 등불이 보이지 않음, 토끼·여우 남쪽 걷기가 거의 움직이지 않음, 북쪽 걸음 리듬이 고르지 않음, 은빛 사슴이 플레이어보다 큼(34~42px). 기록은 03-pixel/prompts.md 16차
- 보스 이단의 지도자 (17차, R51, 2026-11-21, 채택 후보, 사람 확인 전): 사람이 견적 20회(48px v3 캐릭터 2 + 템플릿 남·동·북 12 + 맞춤 동작 6)를 보고 상한 40회를 승인했고 25회를 썼다. 그 뒤 사람이 다시 뽑기 5회를 승인해 모두 30회를 썼다(10회 남음, 새 승인 없이 쓰지 않음). 캐릭터는 `mode: "v3"`, `size: 48`, 글로만(뾰족 두건, 숯빛·피빛 로브, 뼈 장식, 주황 눈, 악마 주황 불의 화로 지팡이. 십자가를 부를 수 있는 주교관 같은 말은 뺐다). 서 있기·걷기·피격·사망은 템플릿(방향당 1회), 휘두르기·시전은 v3 맞춤 동작(방향당 1회, 시작 그림 = 그 방향 걷기 첫 장, 동·북은 끝 그림도 같게)이고 서쪽은 동쪽을 반전한다. 템플릿은 든 지팡이를 몇 방향에서 빠뜨리거나 하나 더 그려서(피격 북, 걷기·피격 동) 지우거나 v3 다시 뽑기로 바꿨다. 시전은 방향마다 좋은 판을 이어 붙였다(남 = 지팡이 들기 + 땅의 불기둥, 동 = 앞으로 뿜는 불, 북 = 몸을 도는 불 고리). 손질(`tools/art/boss_leader.py`): 몸 칸 56×48·동작 칸 64×64, 발 줄 맞춤, 따뜻한 갈흑 외곽선과 위협 쪽 팔레트(띠의 파란 점을 지움), 불은 candB 악마 주황 네 색, 불만 담은 `_emissive` 마스크(게임이 어둠에서 빛을 받지 않고 그림). 키는 이단의 약 1.4배(40~45px). 남은 흠: 동쪽 모습은 화로가 얼굴 바로 앞에 와서 얼굴이 보이지 않음(캐릭터의 구도라 고치려면 캐릭터부터 다시, 20회 넘음), 템플릿의 두건 끝이 뭉툭함, 사망 남쪽에서 지팡이가 선 채로 남음과 휘두르기 남쪽이 넓게 휘두르기보다 찌르기에 가까움(둘 다 v03에서 고침), 시전 남쪽에서 몸이 웅크림(R53에 다시 뽑은 판으로 바꿈). 다시 뽑기(R52, 2026-11-21, 5회, v3 한 방향씩, 시작 그림은 같은 걷기 첫 장, 쓰기 전에 장면마다 통과 기준을 적음): 휘두르기 남은 크게 도는 휘두름(쓰임, 게임의 맞는 열 3 → 5), 시전 동은 화로를 팔 길이로 내밀어 시전하는 동안 얼굴이 보임(쓰임, 불이 없던 한 장에 옆 장의 불을 옮겨 그림), 피격 북은 보이는 세 장에 시작 그림의 자루를 옮겨 그려 지팡이를 메움(쓰임), 사망 남은 지팡이가 바닥에 눕고 누운 장을 발 줄로 올림(쓰임), 시전 남은 곧게 서지만 들어 올리는 장이 1배에서 서 있기와 갈리지 않아 처음에 v02를 두었고, 2026-11-23에 사람이 다시 뽑은 판을 골라 넣음(R53, 생성 0회, 손질 스크립트에 준비해 둔 줄, 게임의 맞는 열 4 → 3, PR #93). v03의 남은 흠: 시전 남의 예고 장(든 지팡이)이 1배에서 서 있기와 비슷함, 시전 동의 불이 v02의 절반쯤으로 짧음, 사망 남에서 몸이 3~4px 올라가고 불씨가 몸 반대쪽으로 넘어감, 피격 북의 번쩍임이 한 장이고 자루가 어둠에서 1배로 어둡게 보임, 휘두르기 남의 낮은 불과 사망 남의 불씨가 보스 앞·곁에 선 몸(플레이어나 이단, 2단계에서는 부른 이단으로 거의 늘)에 가려짐. 기록은 03-pixel/prompts.md 17차와 "17차 다시 뽑기"
- ○ 위협 쪽 색: 생성 뒤 `reduce_colors`에 "그 에셋의 생활 쪽 색 + 북극성 위협 색" 팔레트를 넣어 맞춘다(4차, `03-pixel/palette_grass_threat_v01.png`). 생활 쪽 색이 보라 기운이면 팔레트에서 뺀다

근거 기록:
- 체형 비교 샘플: `assets/concept/03-pixel/chibi_race_sample_v01.png` (손으로 찍음, `tools/art/chibi_sample.py`). 채택은 A'안(같은 체형 + 엘프 귀·드워프 수염)
- PixelLab 1~5차 시험: `assets/concept/03-pixel/prompts.md`. 톤 목업은 `stage3_cozy_grim_mockup_v03.png` (30px 캐릭터, 북극성 팔레트로 맞춘 오염 땅, 걷기 남·동·서). 표식 레이어 목업은 `stage3_signature_layers_v01.png`·`stage3_signature_walk_v01.gif` (5차, 같은 기본 몸 + 표식 4종)
- 몸 동작 (21차, 화풍 B): `03-pixel/base_body_v03_<동작>.png`(미리보기 `base_body_v03_anims.gif`·`_actions.gif`). 그 전(8~12차): `03-pixel/base_body_v02_<동작>.png` (도구 없는 동작은 32칸, 도구를 든 동작은 64칸). 미리보기는 `base_body_v02_anims.gif`(idle·걷기·피격·사망·던지기)와 `base_body_v02_actions.gif`(도구·공격 7동작). 손질 전후는 `base_body_v02_cleanup_check.png`, 11·12차 다시 뽑기 전후는 `base_body_v02_reroll11_compare.png`·`base_body_v02_reroll12_compare.png`
- 동작 중 표식 (R27 시험): `stage3_signature_actions_v01_{south,east,north}.gif` (다섯 클래스 × 괭이·물주기·낫·피격·사망·자기 동작)

### 5.7 환경·오브젝트 (4단계, PixelLab, R28)

● 4단계는 힉스필드 무드 그림 없이 PixelLab으로 바로 픽셀 에셋을 만든다 (R28, 사람이 정함). 북극성 v6와 3단계 캐릭터 화풍(§5.6)이 이미 기준이기 때문이다. 타일 16px와 톤(생활 쪽은 아기자기, 위협 쪽은 음울, R19)은 §5.6과 같다. 외곽선은 오브젝트에만 따뜻한 갈흑 1px로 넣고, 바닥 타일셋은 2~4차처럼 `outline: "lineless"`로 만든다(기본 외곽선은 노란 선이 나왔다, §6). 결과는 `assets/concept/04-env/`에 두고, 기록(tileset·object id, 설명, 판정)은 `04-env/prompts.md`에 남긴다.

○ 슬라이스 범위 (game-concept §11·§12, gameplay-design §3):

| 묶음 | 만들 것 |
|---|---|
| 지상 바닥 | 풀밭, 흙길. 풀밭↔오염 타일은 2~4차 시험의 `03-pixel/tiles_grass-corruption_v03.png`가 있다 |
| 밭·작물·채집 | 일군 흙 타일과 물 준 흙 덧칠, 작물 3종 × (씨앗 → 성장 4~6칸 → 수확물), 시든 작물, 야생 약초·균류 채집물 (gameplay-design §3.4) |
| 제단 | 석제단과 등잔 9개(3×3, §5.3), 업그레이드 1단계 모습, 등잔 켜짐·꺼짐, 옆의 공유 창고 (gameplay-design §4·§5) |
| 작업대 | 기본 작업대 → 모루 → 성물 제작대 (gameplay-design §3.5), 약초사 조제대 (gameplay-design §3.8) |
| 건설 | 누구나 짓는 벽·바닥·문·조명 조각 (gameplay-design §3.3). ● 벽은 바닥 위 별도 층, 재질은 돌만 (R37) |
| 나무 | ● 나무 1종(목재 원천)과 벌목 동작 (R37, game-concept §12. ○ 도구는 도끼). 채택 후보: `tree_v02`·`stump_v01`(04-env), 도끼질 `base_body_v02_axe`(03-pixel). §5.6 14차, R39. 사람 확인 전 |
| 오염 | 고정 오염 구역 2~3곳의 땅 (`04-env/tiles_grass-corruption_v05.png`로 손질, 색·질감 기준은 §5.4) |
| 던전 1개 | 바닥↔벽 타일(벽 파괴 가능), 광맥 1~2종, 지상의 던전 입구, 오염 원천(이단의 제단, §5.4), 보스 구역의 광부 지형 상호작용 요소 1개 (game-concept §12) |

적·보스·컬렉션 동물은 캐릭터 쪽(§5.6 방식)으로 따로 만든다. 제단의 빛 반경은 엔진 조명으로 그린다.

- ● 작물은 3종이다: 회복 약초, 버프 약초, 독초 (R28, 사람이 정함. 회복·버프·상태이상 약제에 하나씩 맞춘다. game-concept §12)
- ● 독초 색 (R29, 사람이 정한 물약 색 "독 = 독초 노랑 + 녹 반점"에 따름): 독초는 노랑이고, 익으면 녹 꼬투리가 둘째 신호다. ○ 지금 그림(1차 시험 손질): 겨자·레몬 노랑 #d5ce40/#a5a132/#6e6620(채도 약 0.7)이라 병든 올리브(#6f8f3a)와 색상·채도가 갈리고, 꼬투리는 #c4421c. 목업 v03에서 풀밭·오염 땅 옆에 놓았다
- ● 시든 작물은 병든 올리브 + 잿빛 (R29, 사람이 정함, §4). ○ 만드는 법(1차 시험 손질): 처진 모양과 떨어진 잎으로 작물마다 손으로 그린다(색만 바꾸면 회복 약초의 빨간 열매가 남아 건강해 보였다)
- ● 물약 색은 작물에 맞춘다: 회복 빨강, 버프 호박·주황, 독 = 독초 노랑 + 녹 반점 (R29, 사람이 정함). ○ 지금 그림: 버프 #e0861a, 녹 반점 #c4421c, 씨앗 봉투 띠도 같은 색
- ● 물 준 흙은 칸별 덧칠이고, 둘째 흙 타일셋(일군 흙↔물 준 흙)은 만들지 않는다 (R29, 사람이 정함). ○ 지금 그림: 흙 색을 어둡게 하고 젖은 얼룩·반짝임을 넣어, 명도만으로 저녁 빛 띠와 헷갈리지 않게 한다
- ○ 제단 크기: 바닥 차지 3×3 타일(48×48). low top-down이라 앞면 높이만큼 그림이 더 높다. 북극성 v6처럼 여럿이 둘러설 수 있는 크기다
- ○ 도구와 비용 (PixelLab 도움말, 2026-10-17):
  - 바닥: `create_topdown_tileset` (모서리 맞춤 16장, `transition_size: 1.0`이면 벽 앞면까지 25장. 1세트 보통 3~4회). 이미 있는 지형은 그 타일셋의 기준 타일 id로 이어 붙인다. 풀밭은 v02 타일셋(fe7bfb85-8339-4e1f-9492-e7755ab300f8)의 풀(upper) 기준 타일 id를 쓴다. v03은 색만 바꾼 그림이라 id가 없다
  - 큰 오브젝트(제단, 작업대, 입구): `create_map_object` (1장 1회. 맵 그림을 넣는 화풍 맞춤(`background_image`)은 아이소메트릭이 나와 쓰지 않는다, §6)
  - 작은 것 여러 개(성장 칸, 수확물, 광맥, 채집물): `create_1_direction_object`. size 42 이하면 한 번에 64칸이다(기본 64px이면 16칸). 1번 10~25회이고, 결과는 review 상태라 `select_object_frames`로 고른다
  - view: `create_topdown_tileset`·`create_map_object`는 기본값이 high top-down이라 `view: "low top-down"`을 명시한다. `create_1_direction_object`는 view가 top-down·sidescroller뿐이라 top-down을 쓴다
  - 켜짐·꺼짐·업그레이드 같은 변형은 map_object 인페인팅(1회)이나 손질로 만든다. `create_tiles_pro`, `create_object_state`, `create_8_direction_object`는 1번 10~25회라, 위 셋으로 되는 일에는 쓰지 않는다
- ● 1차 시험: 최대 40회 (R28, 사람이 승인). 제단 후보 3장, 밭 흙 타일 2세트(풀밭↔일군 흙, 일군 흙↔물 준 흙), 작물·작은 것 한 묶음, 조제대 1~2장
  - R29: 둘째 흙 타일셋을 빼고, 남은 22회 중 9회를 던전 바닥↔벽 타일 1세트와 큰 오브젝트 5장(조제대 2, 성물 제작대, 이단의 제단, 던전 입구)에 썼다(사람이 승인). 모두 27회를 썼고 13회는 쓰지 않았다
  - ○ 채택 후보 (R29, 사람 확인 전): 풀·흙·물 준 흙·오염 땅·작물 3종·작은 것·제단·조제대·성물 제작대·던전 입구·이단의 제단·던전 타일·광맥(구리·철). 거의 모두 생성 뒤 손질했고, 작물은 손으로 다시 그렸다. 제단 v04는 ○ 3×3 크기로 그렸고, 5개 켜짐 판은 game-concept §9.3 ○(켜진 등잔 수 메커닉)에 달렸다. 파일·판정·손질 기록은 `04-env/prompts.md`, 목업은 `04-env/stage4_mockup_v03_day.png`·`_eve.png`·`stage4_dungeon_v03.png`
- ○ 본 제작 (R29): 첫 판 약 32회 + 다시 뽑기 여유 14회 = 46회. 1차 시험에서 남은 13회를 여기에 쓰면 새로 승인받을 것은 33회다(승인 때 정한다). 생성은 구조·모양에 쓰고, 색·외곽선·질감은 손질(스크립트)로 맞춘다
  - 생성: 흙길 타일(`create_topdown_tileset`, 풀 기준 타일로 이어 붙임, 4회), 기본 작업대·모루·공유 창고(`create_map_object`, 정렬 문구, 각 2회), 보스 구역의 광부 지형 요소(아래 ● 금 간 받침 기둥, 2회), 위협 쪽 소품·건설 조명·던전 장식 묶음(size 32, 10회), 채집물·작은 위협 소품·재료 묶음(size 16, 10회)
  - 손: 건설 벽·문·바닥(● 돌만, R37: 던전 벽 모양을 투명 위에 다시 칠함), 부서지는 벽 금 3단계, 제단 업그레이드 1단계(아래 ● candA), 불꽃 애니메이션(4 + 1프레임, 등잔·조명·성물 촛불이 같이 씀. 이단 쪽 불은 아래 ● 악마 주황), 던전 입구 둘레(잔해·내려가는 계단)와 오염 장식(점은 칸에 고정하지 않고 흩뿌림)
  - `create_building_kit`은 쓰지 않는다(get_tiles_pro 계열이라 1번 10~25회이고, 기준 타일로 이어 붙일 수 없다. 시점은 low top-down 대신 square_topdown과 각도로만 정한다)
  - 결과 (R32, 2026-10-21 밤, 사람 확인 전): 35회를 썼다(흙길 타일셋 3, map object 12 = 작업대 2·모루 2·창고 6·기둥 2, 묶음 size 32와 size 16 각 10). 11회는 남겼다. 생성 결과는 모두 스크립트로 손질했다(`tools/art/stage4_*.py`, 다시 돌리면 같은 파일). 손그림은 계획대로 했다. ? 항목은 고르지 않고 후보를 나란히 두었다(`04-env/stage4_candidates_v01.png`: 제단 업그레이드 candA 문서 안 / candB 키 큰 금 등잔대, 건설 벽 candA 돌만 / candB 나무 + 돌, 이단 쪽 불 candA 촛불 금빛 / candB 악마 주황. 보스 구역 기둥은 문서 안 하나뿐이라 고르기가 아니다). 목업은 `stage4_mockup_v04_day.png`·`_eve.png`·`stage4_dungeon_v05.png`(480×270, 3배·1배)이고 본 판에는 ? 후보를 넣지 않았다. 남은 흠(소품 크기, 어두운 모루, 산울타리처럼 보이는 흙길 가장자리 등)과 모든 기록은 `04-env/prompts.md` "본 제작"
  - ○ 공유 창고 모습: 긴 상자 하나(채택 후보) / 상자·나무 상자·자루를 묶은 구석 (본 제작에서 나옴)
  - 손질 2 (R32, 2026-10-22 새벽, 사람 확인 전): 작은 소품을 size 24로 다시 뽑았다(10회, 그 밤 합계 45회). 캐릭터(28px)만 하던 통·나무 상자·자루가 14~21px가 되었고, 창고(19px)보다 높던 통 a·b와 자루 a는 몸통 줄을 지운 v04(19·18·18)로 줄였다. 랜턴 기둥 42px·촛대 34px로 늘림, 랜턴 켜짐판과 빛 마스크, 성물 제작대 촛불을 공유 불꽃으로, 모루 밝힘, 흙길 가장자리 v03, 던전 소품 밝힘(L*만), 아이템·건설 문 손질(생성 없음). 목업은 `stage4_mockup_v06_day.png`·`_eve.png`·`stage4_dungeon_v07.png`, 크기 비교는 `stage4_scale_compare_v01.png`. 남은 흠(항아리 20px·땅 랜턴 21px, 정렬된 나무 상자는 하나뿐, 건설 문 12px로 몸보다 좁음)과 기록은 `04-env/prompts.md` "본 제작 손질 2"
  - ○ 소품 목표 키 (손질 2 제안): 서 있는 통·상자·항아리 16~19px(창고보다 높지 않게), 자루 12~18, 작은 통·자루 12~17, 넘어지거나 깨진 것 19 이하, 땅 랜턴 12~16, 위협 소품 20 이하
  - ○ 랜턴(건설 조명)은 공유 불꽃 대신 빛나는 유리 정지 그림이고 심지가 제단 불꽃만큼 밝다. 목업에서 랜턴 빛은 제단보다 훨씬 작게 장식으로만 그렸다(안전 반경을 만드는지는 문서에 없다) (손질 2)
  - ○ 떨어진 재료 아이콘을 정면 정렬(v03)로 할지 3/4(v02)로 둘지 (본 제작에서 나옴. 목업 v06은 정면 쪽을 보여 준다)
- ○ 손질 규칙 (1차 시험에서): 외곽선은 #1a1714. 아이템은 16색 안팎, 오브젝트는 24색 안팎을 목표로 한다(제단 v04 23색, 성물 제작대 v02 27색, 조제대는 44색에서 줄임). 생활 쪽 아이템·오브젝트 하이라이트는 밝기 215 이하로 해서 제단 불꽃(246)이 가장 밝게 한다(풀꽃 점은 226까지 둔다). 회색에 섞인 파란 기운은 따뜻한 회색으로 바꾸고, 새 풀 타일은 §4의 regrass 절차를 따른다. 낮고 납작한 정사각 물체는 생성하면 비스듬하거나 아이소메트릭으로 자주 나왔으니(제단 3장 중 2장, 이단의 제단 석판) 손으로 그리거나 정렬된 에셋에서 만든다. 불꽃은 생성하지 않고 손으로 그려 빛(emissive) 마스크와 함께 둔다
- ● 그림 쪽 일 (R49, 사람이 정함): 제단 업그레이드 1단계 모습 = candA(받침 단, 금 모서리 촛대, 앞면에 금 테 상아 천. `04-env/stage4_candidates_v01.png`의 문서 안), 이단 쪽 불의 색 = 악마 주황(같은 시트의 candB). 보스 구역의 광부 지형 요소 = 금 간 받침 기둥(● game-concept §12 R49, 본 제작의 기둥)
- ● 건설 벽 재질은 돌만이고 벽은 바닥 위 별도 층이다 (R37, 사람이 정함. 후보 시트의 건설 벽 candA, gameplay-design §3.3). 나무는 슬라이스에 1종 넣는다(game-concept §12 R37): 나무 그림과 벌목 동작은 새로 만든다

## 6. 운영 규칙

- 폴더: `assets/concept/01-keyart/`, `02-sheets/`, `03-pixel/`, `04-env/`, `05-ui/`
- 파일명: `paladin_v03.png` 처럼 버전 번호. 채택본은 `_final`
- 각 폴더에 `prompts.md`를 두고 프롬프트·도구·모델·job id·레퍼런스 이미지·비율·품질을 기록한다 (시드는 모델이 지원할 때만). 재현할 수 있어야 나중에 고칠 수 있다
- 한 번에 하나만 바꾼다. 조명과 갑옷을 동시에 바꾸면 무엇이 효과였는지 모른다
- 4장씩 뽑고 고른다. 첫 장에 집착하지 않는다
- 잘 나온 이미지는 곧바로 다음 프롬프트의 레퍼런스로 고정한다. 이게 일관성의 8할
- 북극성을 레퍼런스로 넣되 장면을 복사하면 안 되는 생성(시트, 오브젝트, 타일)에는 "use the reference only for its palette and warm colour temperature; do not copy its scene"을 넣는다. 화풍은 단계마다 본문에서 정한다. 성화 UI에는 북극성을 넣지 않는다
- 게임 이름 대신 시각적 특징을 쓴다. "블래스퍼머스 스타일"이 아니라 "gold leaf, dithered shadows, gothic reliquary"
- 도구의 약관과 상업적 사용 조건을 확인하고, 무엇을 어디서 생성했는지 기록을 남긴다

프롬프트 요령 (R15 기록에서 확인한 것, 근거는 01-keyart/prompts.md):
- "orthographic three-quarter top-down"만 쓰면 아이소메트릭이 나왔다(v2·v3). 격자 방향을 직접 써야 정렬형이 나온다. 1차 문구("square floor tiles aligned to the image edges ... Not isometric")와 §5.1의 2차 문구("a grid of square stone tiles whose edges run exactly horizontal and vertical in the image ... Not isometric and not rotated") 모두 4장 중 2장이 정렬됐고 나머지는 대각선·회전 격자였다. 문구만으로는 막을 수 없으니 여러 장 뽑아 원본 해상도로 확인하고 고른다
- 장면 키아트는 회화 원본 → 도트 변환 두 단계로 만든다. 텍스트만으로 바로 도트를 뽑으면 치비 비례가 나왔다(d5723dd1, 47a12576)
- 종족 키 문단을 프롬프트 앞쪽에 두면 드워프는 확실히 작고 넓게 나온다. 엘프 키는 v6에서도 인간과 비슷했다. 2단계 시트에서 보강한다
- 방패 문장: "completely blank, no emblem and no marks"로도 마름모 무늬(v2)나 가운데 징(b24b9991)이 생겼다. v6의 "no emblem, boss or marks"를 쓰고, 원본 해상도로 확대해 확인한다
- 2단계 시트 (R17, 근거는 02-sheets/prompts.md): 두 번째 레퍼런스(팔라딘 시트)의 갑옷이 다른 클래스로 새어 들어온다(광부 v01 어깨갑옷, 시프 v01~v04 판금, 룬마스터 v03 가슴판). 금지 문구와 "Take only the pixel rendering and dark outline from the second reference"로 막았다. 북극성 하나만 쓰면 판금은 사라지지만 배경색·화풍이 다른 시트와 어긋나므로 레퍼런스 두 개를 유지한다
- "front view and three-quarter view"는 가끔 보기 라벨 글자를 그리고(룬마스터 v01), 두 시점이 거의 같은 각도로 나오기도 한다(기술자 v01). 채택 전에 원본 해상도로 확인한다
- PixelLab 1차 시험 (R18, 근거는 03-pixel/prompts.md): 시트를 `image_to_pixelart`로 바꿀 때 `faithful: true`는 흐려졌고, 새로 해석하는 설정은 또렷했지만 색이 바뀌었다(회색 방패 → 주황). 템플릿 걷기는 방패·휘장을 프레임마다 지우고 체형을 표준으로 되돌렸다. 레퍼런스 없는 v3는 캔버스를 거의 다 채운다(48 → 키 약 45px). 기본 타일셋은 글만으로 북극성 질감이 나오지 않았다(격자 무늬 흙, 작은 벽돌, 노란 외곽선). 무료 체험은 동시 작업이 1건이라 애니메이션을 방향마다 따로 호출한다
- PixelLab 2차 시험 (R19): 2등신은 v3(레퍼런스 없음, size 32)에 "about two heads tall with a big head and small body"를 쓰면 잘 나왔다. 기본 모드 + chibi 프리셋은 투구·문장·방향이 틀렸다. v3 2등신은 캔버스를 거의 다 채운다(32 → 키 약 30px). 템플릿 걷기는 체형·투구는 지켰지만 방패를 6프레임 중 2프레임에서 지웠다. 타일셋 `outline: "lineless"`로 노란 외곽선은 사라졌지만 풀이 형광 연두로 나왔다
- PixelLab 3·4차 (R20): 30px 그림을 `image_to_pixelart`(32 출력, `faithful: false`, `init_image_strength: 150`)로 20px로 줄인 뒤 v3로 돌리면 읽히긴 하지만 덩어리졌다. 풀은 "soft warm sage and olive greens ... tiny cream and pink flowers, muted earthy colours"로 차분해졌다. 오염 땅은 글로는 회색이 안 나오고(연보라) `reduce_colors` 팔레트로 잡혔다. 동쪽 걷기를 반전한 서쪽 걷기는 자연스러웠다
- PixelLab 5차 (R23): 기본 몸(v3 size 32)에 템플릿 걷기·숨쉬기를 남·동·북으로 붙였다. `edit_image`(방패)는 모양은 좋았지만 남·북에서 몸 전체를 다시 그렸다. `inpaint_image`(곡괭이·활·북쪽 방패)는 마스크 밖 몸이 그대로라 레이어가 깨끗했다. 후보 몸 하나는 시키지 않은 곤봉을 등에 메고 나와 탈락했다. 기본 몸은 후보를 여러 장 뽑아 장비가 하나도 없는 것을 고른다
- PixelLab 6·7차 (R24): inpaint로 그린 파츠 크기는 마스크 크기를 따른다. 11×12 마스크에서는 폭 4~7px 주머니가, 12~13×14에서는 6~10px가 나왔다. 같은 설명이어도 앞모습(남)이 옆모습보다 작게 나왔다. 6차 남쪽은 폭 4px라 탈락시키고 북쪽 레이어를 반전해 대신했는데, 뒤에서 본 매듭 같은 세부가 앞모습에 남는다. 풀밭 위에서는 중간 톤 초록이 묻히므로 진한 톤에 하이라이트를 넣는다. 작은 파츠는 색을 바꿔도(녹슨 빨강, 무료 시험) 1배에서 나아지지 않았다
- PixelLab 8~10차 (R25):
  - v3는 시작 그림을 주지 않으면 회전 그림(키 31px)에서 시작해 템플릿 동작(27~29px)보다 3px 컸다. `custom_start_frame_base64`에 걷기 첫 프레임을 넣으면 키가 맞고 값은 같다. v3 캔버스는 방향마다 크기가 달라서(32~40 × 48~56), 첫 프레임(= 시작 그림, 픽셀까지 같음)의 위치를 찾아 시트를 맞춘다
  - 설명이 똑같은 요청은 새로 뽑지 않고 이전 결과를 돌려준다(값도 안 받는다). 다시 뽑으려면 설명을 바꾼다
  - 도구는 모양을 구체적으로 써야 했다. "iron pickaxe"는 머리가 초승달처럼 휘어 낫으로 보였고 "T-shaped pointed head"로 고쳐졌다. 물뿌리개 없이 허리에서 물이 나온 판은 "round metal watering can with a long spout"로 나아졌다. 뒷모습(북)에서는 도구가 몸에 가려지기 쉽다(괭이 북은 세 판 모두 약함)
  - v3는 몸 색도 새로 칠한다. 눈가 붉은 얼룩, 상의 색 바뀜, 빛 효과가 몸 전체에 칠해짐(마법 동)이 생겼고, 그래서 무기만 색으로 떼어낼 수 없다(9차). 템플릿 `taking-punch`는 앞모습에 권투 자세가 섞인다
- PixelLab 11차와 손질 (R27):
  - 뒷모습(북)에서 도구를 보이게 하려면 "몸 오른쪽에 들고 어깨 옆으로 올린다"처럼 도구를 몸 밖에 두게 쓴다. 머리 위로 든다고 쓴 판(10차 괭이 c)은 도구가 몸에 가려졌다
  - 설명 끝에 "same clothes and colours throughout"을 붙인 두 판은 옷 색이 바뀌지 않았다. 붙이지 않은 활 남 c판은 상의가 붉은 갈색 조끼로 바뀌었다 (한 판씩이라 확실하지는 않다)
  - v3 결과의 작은 흠(기본 몸에 없는 눈 색, 떨어진 점, 핏빛 흙, 도구 자국)은 픽셀 손질로 고친다. 몸이 정면 쪽으로 돌거나 옷이 바뀐 프레임은 손질로 안 되어 다시 뽑는다
  - 레이어 위치를 색 차이 평균으로 찾으면 도구에 가리거나 빛에 물든 프레임에서 8px씩 튀었다. 색이 맞는 픽셀 수로 찾으면 가린 픽셀은 그냥 빠져서 안정적이다
- PixelLab 12차 (R28): v3에서 몸이 정면 쪽으로 도는 것은 설명("never turning toward the viewer")만으로는 막히지 않았다. `end_frame_base64`에 시작 그림을 넣어 시작과 끝을 같은 옆모습으로 묶자 8장 모두 옆모습을 지켰다(값은 같다). 끝이 시작 자세로 돌아오므로 제자리로 돌아오는 동작에만 쓴다
- PixelLab 4단계 1차 시험 (R29, 기록은 04-env/prompts.md):
  - 정렬 문구("seen straight from the front, <앞·밑 가장자리> exactly horizontal and edges parallel to the image, not rotated, not isometric")를 넣은 연장 5장 중 4장이 정렬형이었다(앞면이 높은 물체 4장은 모두 정렬형. 문구 없는 1차는 5장 중 1장, 제단 b). 문구를 넣고도 낮고 납작한 석판(이단의 제단 받침)은 마름모로 나왔고, 제단은 문구 없이 3장 중 2장이 비스듬하거나 아이소메트릭이었다. `background_image` 화풍 맞춤도 아이소메트릭이었다
  - "grey" 계열 글은 파란·남색이 섞여 나왔다(던전 입구, 제단 b, 던전 벽). `create_map_object`·`create_topdown_tileset` 기본 모드에는 palette 인자가 없으니 따뜻한 회색으로 바꾸는 손질을 셈에 넣는다
  - 타일셋 글은 구조는 정해도 표면은 못 정했다. transition 1.0 + "the rock wall's front face rising from the floor"로 벽 앞면은 맞게 나왔지만 "flagstones"는 초록 격자가 됐고 벽 밑에 밝은 선이 생겼다. 표면은 손으로 다시 그렸다. 지형마다 속 타일이 하나라, 반복을 가리려면 손으로 그린 변형 2~4장이 필요하다
  - "neat rows of furrows"는 칸마다 같은 말뚝 무늬를 찍었고, 1px 고랑 한 줄은 나무 바닥처럼 보였다. 흩어진 흙 알갱이와 짧게 끊긴 고랑이 낫다
  - 작은 것 묶음(size 16, 64칸, 10회)은 물약·씨앗 봉투·광석·버섯·도구처럼 구체적인 물건은 고르게 나왔지만, 성장 단계처럼 순서가 있는 것은 실패했다(키가 고르지 않고 익은 색이 처음부터 나옴) → 작물은 손그림. 빈 칸은 공통 설명으로 아무거나 채워지므로 64칸을 다 채우고 2~3 변형씩 넣는다
  - 글의 "1px dark warm brown outline"으로는 외곽선이 통일되지 않았고(순흑·청흑·없음 섞임), 하이라이트는 밝기 250까지 나왔다 → §5.7 손질 규칙
  - 생성된 불꽃은 1~2px라 화면에서 가장 밝은 점이 못 된다 → 불꽃은 손그림
  - 오염 땅: 닫힌 금은 포석처럼, 16px 칸 같은 자리에 박힌 뼈 점은 반복 무늬로 보였다 → 열린 금과 흩뿌린 장식. 저녁에는 오염을 풀보다 덜 어둡게 해야 금이 남는다
  - 이 크기에서는 작게 매달린 장식("dried herbs hanging")이 빨간 방울처럼 읽혔다
- PixelLab 4단계 본 제작 (R32, 기록은 04-env/prompts.md):
  - `create_map_object` 정렬 문구에 "flat elevation with no side faces visible"과 "(윗면) only a thin horizontal strip"을 더하자 정렬형이 4장 중 0장에서 3장으로 늘었다. 낮은 상자꼴은 넓은 캔버스(48×32)에 "long low … filling the width of the image"와 "standing on a level ground line"을 같이 쓴 판만 정렬됐다
  - `create_1_direction_object` size 32는 물건마다 캔버스를 채워 크기 차이가 사라지고(통이 캐릭터만 함), 소품 밑에 불투명 회색 바닥 타원을 그려 넣는다 → 크기가 다른 물건은 크기별 묶음으로 나누고, 바닥 타원은 손질로 지운다
  - 오염 신호("dull olive mould")는 size 32에서 나오지 않았고, 꺼진 랜턴 유리는 "no light"라고 써도 켜진 모습으로 나왔다 → 손질
  - 같은 계정으로 에이전트 여럿이 동시에 생성하면 잔액 차이로 각자의 값을 떼어 볼 수 없다. 한 에이전트씩 생성하거나 응답의 값을 적는다
  - `create_1_direction_object` size 24는 바닥 타원을 그리지 않았고 캔버스를 채우지도 않았다. "small", "short and squat"를 쓰면 더 작게 나왔다(작은 통 17, 작은 자루 14, 통 21). 나무 상자는 여전히 대부분 3/4로 나왔다(10칸 중 정렬 1). "grain"은 금화로 나왔다. 온통 검은 물건은 외곽선 규칙 전에 안쪽을 밝혀야 몸이 지워지지 않는다
- ○ 채택 전 측정 (권장 기준): 356×200으로 bilinear 축소한 뒤 어두운 픽셀 = R+G+B < 200, 차가운 색 = 어두운 픽셀 중 B > R+5, 보라 = B > G+40 이고 R > G+20. 목표는 어두운 픽셀 중 차가운 색 30% 미만, 전체 대비 보라 1% 미만. 격자 방향과 문장은 원본 해상도로 확대해서 확인한다(축소본에서는 회전된 격자가 정렬형처럼 보였다)

## 7. 채택 체크리스트

북극성 v6 판정 (R15):
- [x] 어둠 속에서 제단의 빛이 "안전"으로 읽히는가 (v6: 테두리가 디더링으로 사라지는 빛 원)
- [x] 팔라딘·광부·아처·인도자가 실루엣만으로 구분되는가 (v6)
- [x] 오염이 테라리아의 보라 오염과 다르게 보이는가 (v6: 회색 균열 + 가는 보라 맥, 바닥에 납작)
- [x] 정렬형 탑다운 격자인가 (아이소메트릭이나 회전 격자가 아닌가) (v6)
- 몸집으로 종족이 읽히는가: R18에서 항목 폐지 (체형 통일). v6에서 드워프는 확실했고 엘프와 인간의 키 차이는 약했다
- [ ] 종족 파츠(엘프 귀, 드워프 수염)가 모자를 써도 읽히는가 (3단계. 샘플에서 수염은 확실, 귀는 두건·머리카락과 겹치면 약함. R21부터 종족 파츠는 고르지 않을 수 있다)
- [ ] 같은 외형이어도 표식 장비만으로 9클래스가 구분되는가 (R21. 허리의 셋(시프·약초사·기술자. ● R116부터 시프는 등)과 등의 둘(광부·아처)을 특히 본다. R18 샘플에서는 도구·모자로도 시프와 로브를 입은 마법사·인도자가 약했다). 5차(R23): 팔라딘·광부·아처·인도자 넷은 걸어도 구분된다. 1배에서 방패·후광은 확실하고 곡괭이·활은 약하며, 옆모습 방패는 고리처럼 읽힌다. 6·7차(R24): 약초사 씨앗주머니는 작게(폭 6~7px) 그리면 1배에서 보이지 않았고, 몸통 절반 크기로 키우니 옆모습은 확실하고 앞·뒤는 곡괭이·활 정도다. 슬라이스 다섯은 3배에서 모두 구분된다(`03-pixel/stage3_signature_lineup_v03.png`). 남은 것은 2단계의 마법사·시프·기술자·룬마스터
  - 판정 배율: 1배는 가장 엄한 기준이다. ● 실제 화면은 480×270 + 정수배 + expand (game-concept §7, R31): 1080p에서 4배, 4K에서 8배다. 3배에서 읽히면 실제 화면(4배 이상)에서도 읽힌다
- [ ] 생활(아기자기)과 위협(음울)이 한 화면에서 대비되는가 (R19. 2차 목업에서 대비는 분명, 풀 색이 형광이라 생활 팔레트를 다듬어야 함). 4단계 목업 v03(R29, `04-env/stage4_mockup_v03_eve.png`): 저녁판에 제단 빛 안의 밭·제단과 빛 밖 잿빛 오염 땅을 함께 놓았다. 풀은 +15° 옮겨 오염 곰팡이와 색상이 갈린다(판정은 `04-env/prompts.md`)
- 32px로 줄였을 때 클래스 색 하나가 살아남는가: R21에서 항목 폐지 (옷 색은 꾸미기, 클래스 색은 ○ 발밑 표식으로). R17 시트 축소 시험 `02-sheets/class_lineup_32px.png`에서는 마법사와 시프가 어두운 옷이라 비슷하게 묻혔다
- [ ] 성스러움(UI)과 세속(게임 화면)의 대비가 느껴지는가 (5단계)

## 변경 이력

- R6: 1단계 키아트 3엔진 비교 → Seedream 5 Lite 채택. 도트풍 렌더를 북극성으로 확정 (2026-09-22)
- R13: 가제 반영 (제목)
- R14: 저장소 docs/를 원본으로 전환. 북극성 두 장 보관 기록. §1 도구 칸을 실제 사용 도구에 맞춤. 나머지 클래스 5개, §5.2에 룬마스터 변형 추가 (초안). 레퍼런스는 북극성으로 정리 (스타일 보드는 비교용). prompts.md 기록 항목을 AGENTS.md와 맞춤
- R15: 북극성을 v6로 교체 (지상 저녁, 3×3 등잔 제단, 3종족 9인, 정렬형 탑다운). §0·§5.0·§5.1을 v6 기록으로 바꾸고 v1의 프롬프트·URL·당시 접미어는 prompts.md로 옮김. §1에 투영 목적 추가, 방향 수는 ?. §3 접미어에서 문장·단일 광원·보라 덩굴·회화체를 부르는 말을 빼고 따뜻한 그림자와 문장 금지(신앙 상징 결정 전까지)를 넣음. §4에 v6 팔레트 기준과 ○ 녹색 금지. §5.2 종족 체형, 민무늬 방패(no emblem, boss or marks), 레퍼런스는 팔레트·색온도만, 시트 화풍은 ?, "rune"·"glyph"·"engraved"(갑옷) 금지. §5.3 등잔 9개·새김 없는 제단, §5.4 지상 오염, §5.3·§5.4 정렬형 문구, §5.5 상징 없는 임시 UI(○), §5.6 정렬형·방향 수 ?. §6에 프롬프트 요령과 ○ 측정 기준, §7에 v6 판정
- R17: 2단계 클래스 시트 9장 채택 (`02-sheets/<클래스>_vNN_final.png`). §5.2 시트 화풍 ? → ● 도트풍, ● 팔라딘 거구 체형, 실제로 쓴 프롬프트 틀·레퍼런스 두 개·종족 체형 문구로 교체(클래스 문구는 prompts.md로), 시트 스프라이트 높이는 ○. §0 상태·§1 2단계 완료. §5.6 팔라딘 체형·레퍼런스 예. §6에 2단계 요령, §7에 R17 시트 관찰
- R18: 3단계 화풍 결정 (PixelLab 1차 시험과 체형 비교 샘플 뒤). 머리말·§0 상태·§1. §5.6을 다시 씀: ● 도트 구조는 Tiny Farm RPG(32×32 프레임, 2등신 약 20px, 1px 외곽선, 2~3단 명암, low top-down), 북극성은 분위기·질감·팔레트 기준, ● 체형 통일·종족은 머리 표식·직분은 도구, Tiny Farm 이미지는 도구에 넣지 않음. 시점 ? → ● low top-down, 종족 키 ○ → 폐지, 방향 수는 ? 그대로, ○ 모션 프레임과 다음 PixelLab 설정. §5.2 거구 팔라딘(R17) 폐지, 시트는 의상·도구 기준. §3 네거티브의 치비 금지는 컨셉 이미지에만. §5.0 종족 키 설명. §6에 PixelLab 1차 요령, §7 종족 몸집 항목을 머리 표식·도구 구분 항목으로
- R19: 톤 이원화와 방향 결정 (PixelLab 2차 시험). 머리말·§0 상태·§1. §5.6에 ● 톤(캐릭터·생활·꾸미기는 아기자기, 외부 위협은 북극성의 음울한 색), ○ 제단 빛 안/밖 해석, 색 줄을 생활/위협으로 나눔, 방향 ? → ● Tiny Farm식(아래·위·옆 + 좌우 반전), PixelLab 설정을 v3 기준으로 바꾸고 키 문제(약 30px) 기록. §3 접미어는 위협 쪽에만. §6에 2차 요령, §7에 대비 항목
- R20: 캐릭터 키 약 20px → ● 약 30px (32 프레임을 거의 채움, PixelLab 3차 시험 뒤 사람이 정함). §0 상태, §5.6 크기 줄과 PixelLab 설정(v3 size 32 그대로, ○ 걷기는 템플릿 + 반전 + 빠진 장비 복사, ○ 위협 쪽 색은 reduce_colors 팔레트), §6에 3·4차 요령
- R21: 외형을 클래스에서 떼어냄 (game-concept §3). §0 상태. §5.6: R18의 "직분은 도구·모자·옷" → ● 클래스는 표식 장비 9종으로만, ● 종족은 고르지 않아도 되는 꾸미기 파츠(인간은 ?), R17 시트의 옷·모자는 꾸미기 참고. ○ 레이어 구조(기본 몸 + 파츠 + 표식, 방향별 순서표, 기준점, edit_image로 파츠 추출), ○ 모자 3종과 종족 파츠는 모자 밖, 모자 높이(32×40은 ?), ○ 표식 장비 그리기(허리 셋·등 둘 구분, 떠 있는 표식은 별도 스프라이트). §5.0·§5.2 설명. §7 클래스 판별 항목을 표식 장비로, 클래스 색 항목 폐지
- R22: §5.6 인간 파츠 없음, ● 프레임 32×32 그대로(모자는 머리 위 2~3px 안, 32×40 ? 해소), ● 투구 숨기기 토글, ● 망치 둘(기술자는 제작·설치 동작에만, 룬마스터는 공격할 때 마법 망치), ○ 마법 망치 모양
- R23: 약초사를 슬라이스에 추가(§1 순서). §5.6 만드는 법을 `edit_image` → `inpaint_image` 방향당 1장 + 기준점 붙이기로(PixelLab 5차), ○ 발 맞춤(머리 위 3~4px 확보), ○ Tiny Farm 정식판 구조(조립 레이어, 방향, 크기, 도구가 나눠 쓰는 몸 동작, 동작·프레임과 클래스 대응, 슬라이스 몸 동작 11개, 작물 성장 칸, 작업대, 식물 적). 정식판은 저장소 밖에 둔다. §4 ○ 작물 녹색과 오염 녹색. §6 5차 요령, §7 5차 판정
- R24: §0 상태. §5.6 허리 표식 ○ 크기(몸통 절반, 발 높이까지 처져도 됨)와 ○ 씨앗주머니 모양 (PixelLab 6·7차). §6 6·7차 요령(마스크 크기 = 파츠 크기, 앞모습이 작게 나옴, 풀밭 위 초록). §7 6·7차 판정과 판정 배율(1배가 가장 엄한 기준, 실제 화면 배율은 ?)
- R25: §0 상태(슬라이스 몸 동작 11개 완성, PixelLab 8~10차). §5.6 슬라이스 몸 동작: ● 손에 드는 도구·무기는 동작에 그려 넣음(슬라이스 한정), ○ 도구 레이어는 2단계로, ? 동작 중 다른 표식, 방향당 프레임 수. ○ 발 맞춤 적용 기록, ○ 동작 칸 64×64(발 줄 y=47). ○ PixelLab 몸 동작 설정(템플릿, 없으면 v3 + 걷기 첫 프레임 시작). §6 8~10차 요령. 표에서 곡괭이·괭이는 슬라이스에서 따로
- R26: §5.6 ○ 발 맞춤(모든 동작의 발을 y=31에, 머리 위 3~4px) → ●, ○ 동작 칸(도구를 든 동작은 64×64, 발 줄 y=47) → ● (사람이 정함)
- R27: §0 상태. §5.6 ? 동작 중 다른 표식 → ● 레이어로 붙임(프레임마다 머리·몸통 이동을 자동으로 찾음, 손에 든 도구가 표식이면 등 표식 숨김, 사망은 쓰러지기 시작하면 숨김, 사람이 정함). ○ PixelLab 몸 동작 설정에 11차 문구. 근거 기록에 손질·11차·표식 시험 파일. §6 11차·손질 요령
- R28: 4단계 계획. §0 상태. §1 4단계 산출물(바이옴 무드 → 밭·작물·작업대·던전, ○ §5.7)과 도구 → ● PixelLab으로 바로(무드 그림 건너뜀, 사람이 정함). §5.7 신설: ○ 슬라이스 환경 범위(건설 조각·공유 창고·채집물·보스 지형 포함), ● 작물 3종(회복 약초·버프 약초·독초, 사람이 정함), ○ 독초 색·시든 작물, ○ 제단 바닥 차지 3×3, ○ 도구·비용·view·외곽선, ● 1차 시험 최대 40회(사람이 승인), ○ 그 뒤 순서, 결과는 04-env. §5.3·§5.4는 형태·색 기준으로만 남김. §5.6 조제대 참조를 gameplay-design §3.8로, 몸 동작 설정·근거 기록과 §6에 12차(끝 그림 = 시작 그림)
- R29: 4단계 1차 시험 판정 뒤 사람이 정한 것과 결과. §0 상태. §4 ○ R23 녹색 줄 → ●, ● 풀 초록 +15°와 ○ regrass 절차, R15 ○ 녹색 줄을 병든 올리브로 좁힘. §5.7 ● 시든 작물(병든 올리브 + 잿빛), ● 물약 색은 작물에 맞춤, ● 독초 색(물약 결정에 따름), ● 물 준 흙은 칸별 덧칠(둘째 흙 타일셋 없음), 각 ○ 지금 그림. 1차 시험 구성 변경(9회를 던전 타일·큰 오브젝트 5장에, 13회 남김), ○ 채택 후보, ○ 그 뒤(R28) → ○ 본 제작 46회 계획, ○ 손질 규칙, ? 그림 쪽 셋(설계 쪽은 game-concept §12·gameplay-design §3.3). 범위 표·도구 줄을 결과에 맞춤(물 준 흙 덧칠, 오염 v05, 25장 타일셋, 화풍 맞춤 안 씀). §5.6 생활 녹색 참조. §6 4단계 1차 시험 요령. §7 대비 항목에 목업 v03
- R31: §7 판정 배율의 ? 실제 화면 배율 → ● 480×270 + 정수배 + expand (game-concept §7, 사람이 정함)
- R32: §0 상태. §5.7 본 제작 결과(2026-10-21 밤 35회, ? 항목은 후보 시트로, 목업 v04·던전 v05, 남은 흠)와 ○ 공유 창고 모습. §6 4단계 본 제작 요령. 손질 2(2026-10-22 새벽 10회, 목업 v06·던전 v07, 남은 흠)와 ○ 소품 목표 키·랜턴·떨어진 재료 아이콘, §6 size 24 요령
- R34: §0 상태. §5.6 이단 적 스프라이트(13차, 2026-10-22 낮 18회, 채택 후보, 칼이 보이게 한 문구, 남은 흠)
- R37: §0 상태. §5.7 ? 건설 벽 재질 → ● 돌만·바닥 위 별도 층(후보 candA), 슬라이스 범위에 나무 1종과 벌목 동작(그림 없음, 생성은 승인 뒤), ? 줄 갱신 (사람이 정함)
- R39: §0 상태. §5.6 도끼질 동작·나무·그루터기(14차, 2026-10-25, 10회, 채택 후보, 남은 흠), §5.7 나무 줄에 후보 파일
- R48: §0 상태. §5.6 사냥감·희귀 생물(16차, 2026-11-08, 20회, 네발짐승은 standard 동물 템플릿·올빼미는 standard 사람형, 채택 후보, 남은 흠)
- R49: 상태. §5.7 ? → ● 제단 업그레이드 1단계 = candA, 이단 쪽 불 = 악마 주황(candB), 보스 구역 요소 = 금 간 받침 기둥 (사람이 정함, game-concept §12)
- R51: §0 상태. §5.6 보스 이단의 지도자(17차, 2026-11-21, 25회/승인 40회, v3 48px, 템플릿 넷 + v3 맞춤 동작, 시전은 방향마다 이어 붙임, 불 마스크, 채택 후보, 남은 흠)
- R52: §0 상태. §5.6 보스 이단의 지도자 다시 뽑기(2026-11-21, 5회, 30회/승인 40회, 넷을 v03에 넣고 시전 남은 v02, 손으로 고친 것, 남은 흠)
- R53: §0 상태. §5.6 보스 이단의 지도자 시전 남을 다시 뽑은 판으로 바꿈(사람이 고름, 2026-11-23, 생성 0회, PR #93), 남은 흠
- R62: §5.6 ● 걷기 6프레임 (사람이 정함, 4프레임과 비교한 뒤)
- R63: §5.6 ● 화풍 B(사람이 정함), ○ 만드는 법(골격 걷기 + 머리 고정)과 다른 게임에서 가져올 규칙
- R64: §5.6 21차 세트의 만드는 법, ● 사람마다 다른 색은 2-2에서(사람이 정함), ? 사망 64칸
- R66: §5.6 ● 사망 64칸(사람이 정함, R64의 ?)
- R67: §0 ● 북극성 교체(village_front_v01, 사람이 정함), §5.6 ● 새 화풍과 첫 범위, ○ 키 약 17px
- R70: §5.6 ● 새 화풍을 기본으로(사람이 정함)와 다시 그리는 순서, ○ 이단 5종의 그림 기준 (game-concept §14 2-3)
- R92: §5.6 ● 인도자(전 성직자)의 표식은 등불 지팡이, ● 발은 다리 아래의 작은 가죽 신 (사람이 정함)
- R93: §5.6 ● 마을의 건물·나무·소품은 입체 모형을 도트로 찍는다, 바닥은 한 장 (사람이 정함)
- R94: §0 ● 북극성을 비스듬한 입체 마을로 교체, §5.6 ● 모든 요소에 같은 느낌과 확인 목록 (사람이 정함)
- R96: §0·§5.6 ● 입체 모형을 HD-2D의 3D 메시로 바로 쓴다, 빛과 그림자는 실시간 (사람이 정함)
- R108: §5.6 ● 다섯 클래스의 기본 옷 (사람이 정함). 정면은 좌우 대칭, 눈은 가운데
- R109: 머리말·§1·§5.6 ● 캐릭터 디자인 규격: 참고 캐릭터 한 장을 따라 그린 그림이 기준, 조립하면 그 그림이 재현되고 꾸밈만 바꾼다 (사람이 정함). 2등신·Tiny Farm 구조(R18), 키 약 30px(R20), 모자 2~3px(R22), 화풍 B(R63)를 없앰
- R110: §5.6 ● 새 맵 (사람이 정함). 크기·높이·구도·빛은 ○, 참고 게임을 잰 값
- R112: §5.6 ○ 새 맵의 카메라와 크기표 (사람이 선택을 맡겨 에이전트가 정함)
- R116: §5.6 ● 시프의 쌍검은 등에 멘다 (사람이 총괄의 권장대로 정함. R21의 허리를 고친다)
- R119: §5.6 ● 다섯 직업의 컨셉아트 확정, 그리는 차례(컨셉아트 → 세 방향 → 도트), 20대 중후반 (사람이 정함). 받는 기준과 102칸은 ○, 머리 크기와 기본 옷은 ?
- R120: §5.6 ● 3.5등신, 고른 얼굴, 여덟 방향, 방향마다 기준 컨셉아트(대각선 45도), 움직임은 문서를 정한 다음에 (사람이 정함). ○ 키 101칸, 다섯을 그려 셋을 뒤집음, 전송은 네 방향 그대로
- R122: §5.6 ● 내려다보는 구도에 땅과 나란한 시선, 약 3등신(R120의 3.5등신을 고침), 적게 바꾸고 크게 보이는 움직임 (사람이 정함). ○ 키 88칸, 30도 위에서 본 그림 하나, 달리기 열 장의 박자, 대시 한 장, 숨쉬기 네 장
- R124: §5.6 ● 컨셉아트의 옷이 기본 옷, 지팡이는 손에, 네 직업도 같은 방식 → 주민과 상인, 새 캐릭터 그림은 공개 저장소에 넣지 않음 (사람이 정함). 얼굴의 옆과 앞대각선은 다시 그려 묻는다
- R125: §5.6 ● 인도자의 새 도트 초안(PixelLab, 서기 여덟 방향과 달리기) 완성, 왼쪽 얼굴은 오른쪽의 거울 (사람이 정함). ○ 달리기 여덟 장
- R126: §5.6 ● 인도자의 네 동작과 나머지 네 직업도 PixelLab으로 (사람이 정함)
- R127: §5.6 ● 새 인물은 완성된 인도자에서 머리와 옷만 바꿔 만든다, 네 직업의 모습을 고름 (사람이 정함). ○ 네 직업은 여덟 방향을 모두 그림
- R128: §5.6 ● 무기는 손에 쥔 채로 그림, 전투불능(무릎 꿇기), 광부의 두 손, 인도자의 간결한 공격, 새 몸에는 색 고르기 없음 (사람이 정함). ○ 만드는 법과 손의 자리
- R129: §5.6 ● 주민, 상인, 순례자의 두 안을 모두 쓰고 마을마다 다르게 세운다 (사람이 정함). ○ 지금은 세계의 씨앗으로 정함
- R131: §5.6 ● 적의 두 모습을 섞어 쓴다, 지도자와 성자는 다시 (사람이 정함). ○ 정예의 색
- R132: §5.6 ● 움직임 보드의 여섯 고침 (사람이 적음). ○ 여덟 장과 닿는 장
- R133: §5.6 ● 움직임의 규격 하나와 겉모습의 조각, 공격 동작은 무기의 종류에 (사람이 정함). ? 상의와 하의
- R134: §5.6 ● 쥐는 법은 한손과 양손 둘, 인도자는 등불 없는 나무 지팡이를 한 손에 눕혀 듦(R92·R124를 고침), 이어지는 기본 공격, 동작마다의 본보기 (사람이 정함). ○ 닿는 장, 빛은 주문을 외울 때만
- R135: §5.6 ● 달리기 확정, 아처의 활은 구를 때도 허리 옆에, 마을·던전·시작 화면의 그림도 공개 저장소에 넣지 않음 (사람이 정함)
- R136: §5.6 ● 동작마다의 규칙(내려베기, 낫, 구르기, 주문, 던지기, 전투불능), 여덟 방향의 이름, 지팡이의 돌 머리 (사람이 정함). ? 인도자가 구를 때의 지팡이
- R137: §5.6 ● 움직임의 규칙을 design/motion-rules.md에 모으고 스스로 검수한 뒤에 보임, 규격 → 조각 → 갑옷과 주민의 차례, 주민의 걷기를 다섯 직업에도, 두 보스와 짐승의 그림 (사람이 정함)
- R138: §5.6 ● 무게가 무기를 따라가는 규칙을 검에도(design/motion-rules.md §3), 팔라딘의 내려베기 좌하는 지금 그림 그대로 (사람이 정함). ○ 걷기의 여덟 장
- R139: §5.6 ● 움직임의 규격은 좋다고 한 그림에서 장마다 옷만 벗겨 뽑는다, 다섯 직업이 몸 하나를 같이 씀, 윗옷과 아랫옷을 나눔, 구르기와 다섯 직업의 걷기 확정, 든 낫의 날이 향하는 쪽, 던지는 손은 지난 그림, 셋째 던전의 땅은 검은 기둥굴(다른 초안은 뒤의 던전에 씀) (사람이 정함)
- R140: §5.6 ● 표준 몸은 여덟 방향이 같은 자세이고 하체도 치는 쪽으로 옮겨 감, 찌르기는 뒤로 뺐다가, 달리기의 오르내림은 아처와 같게(design/motion-rules.md) (사람이 정함). ? 낫과 검방패가 몸을 같이 쓰고 왼팔만 둘로 할지
- R141: §5.6 ● 표준 몸의 달리기는 어깨가 번갈아 나오고 윗몸이 살짝 기욺, 내려베기와 찌르기 뒤에 방패 든 손은 뒤로, 찌르는 팔은 쭉, 던지기는 아처와 같게(design/motion-rules.md) (사람이 정함)
- R142: §5.6 ● 표준 몸의 달리기 확정, 횡베기는 손등을 위로 하고 가로로 쭉, 내려베기와 찌르기의 방패는 어깨의 반작용으로만 뒤로, 한손 무기(쌍수와 호환)와 방패를 든 한손은 따로(design/motion-rules.md) (사람이 정함). ○ 요청은 숫자 시험으로 바꾼 뒤에 고침
