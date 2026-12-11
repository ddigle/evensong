# start-village — 시작 마을 (2-2c, ● R68)

game-concept §14 2-2c, gameplay-design §3.1: 정면 마을 장면(`../fable-draft/village_front_v01.png`, 개발 장면 `game/scenes/dev/village_front.gd`)을
새 화풍 월드의 시작 자리에 놓는다. 장면 밖으로 잘린 집들은 PixelLab으로 이어 그려 완성했고, 냇물은 위아래 연못에서 끝난다.

- 도구: PixelLab MCP `inpaint_image_pro_flash`. 생성 42회(잔액 1434 → 1392, 2026-12-08). 다운로드 URL은 적지 않는다(아래 image id로 다시 받는다)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/04-env/start-village/src/build.py --copy` → Godot `--import`. `--debug=<png>`는 조각·막힘 칸(빨강)·물(파랑)·시작 자리(하늘색)를 그린다
- `village_ext_v01.png`(554×400) = 아래 창들을 붙인 확장 그림. build.py는 왼쪽에 32px를 더 붙여 길과 돌바닥이 흙을 거쳐 풀로 끝나게 한다

## 1. 확장 그림 (inpaint_image_pro_flash, no_background false)

시작 캔버스 `src/canvas_start.png`: 554×400 올리브 풀색 위에 장면을 (0, 80)에. 창마다 그 창(256 또는 192 정사각)을 원본으로, 그때까지 붙인
캔버스 전체를 context_image로(bounding_box = 창 자리), 흰색이 그릴 곳인 마스크(`src/masks/`)를 넣었다. 창마다 받은 그대로는 `src/outpaint/`.

| 창 | 자리(x, y, 크기) | seed | 마스크 | job id | asset id | 결과 |
|---|---|---|---|---|---|---|
| (버림) | 0, 0, 256 | 1 | 위 띠 256×80 사각 | 739dec49-a04a-4e5d-bb23-1fe11894e623 | - | 참나무 위에 새 집을 그려 버림. 좁은 마스크로 바꿈 |
| A | 0, 0, 256 | 2 | mask_A | 75aa4b2e-feb1-4826-b9f8-3aeb31bcf4de | 7412ded4-768e-528d-b3f8-132497db865b | 가운데 뒷집 지붕(house_back_c). 왼쪽 집(house_tl)은 못 그려 뺌 |
| B | 298, 0, 256 | 3 | mask_B | 669a3361-f082-4e11-b21b-e47bb077eb33 | b857c0ed-5f3a-537b-9493-eb522cb69e16 | 오른쪽 뒷집 지붕·박공, 오두막 오른쪽 날개 |
| C | 298, 144, 256 | 4 | mask_C | eef31cf0-3467-404c-bd04-51010df2dd8e | deda07b2-a6ec-593b-8a1a-e9aa2f4d6e03 | 오른쪽 아래 지붕 밑 벽을 못 그림(떠 있는 벽) |
| D | 362, 208, 192 | 5 | mask_D | effa88e6-1d59-46c9-a377-cfa07b24fa0c | 57f75286-4f77-5de0-a3ad-bac7a1f8bb36 | 지붕 아래 벽 대신 옆에 온전한 집 한 채(house_br로 씀, 지붕 roof_br은 뺌) |

공통 끝맺음: "Same pixel art style as the scene: thick dark brown outlines, chunky clustered shading, warm palette, front three-quarter top-down view."

- 버림: "Seamlessly continue this cozy medieval village pixel art scene upward. Complete the cut-off small timber-framed cottages at the bottom of the masked area: their walls continue up into steep terracotta and slate-blue roofs with a chimney. Above and around them, plain olive-green grass meadow with a couple of round green bushes, fading to open grass at the top edge. …, no text."
- A: "Complete the two cut-off timber-framed village houses whose lower walls are visible just below the masked areas. Continue each house straight upward: a little more of its timber and plaster wall, then its steep tiled roof with a ridge and a small chimney, finished inside the mask. Left house: terracotta roof tiles. Middle house: slate-blue roof tiles like the chapel. Plain olive grass around the roofs. …"
- B: "Complete the cut-off buildings of this village corner. The large timber-framed house at the top continues upward into its steep roof with a ridge and chimney, and its right part continues to the right and ends with a gable wall. The red-tiled two-storey cottage on the right continues to the right: finish its roof and end it with a timber-framed gable end wall and a corner post. Finish the stacked woodpile at the top and the bush at the top right. Beyond the buildings, plain olive grass toward the outer edges. …"
- C: "Complete the cut-off parts of this village corner. The terracotta roof at the bottom right belongs to a small timber-framed house: continue it downward into the house's plaster and timber front wall with a door and a window, standing on grass, and finish the house's right end with a gable wall. The low pink cobblestone wall at the bottom ends with a rounded stone post. Below and right of them, plain olive grass toward the outer edges. …"
- D: "The slate-blue roof in the middle of this image is the top of a small village house seen from the front: directly under the roof's lower edge draw the house's front wall, timber-framed cream plaster with a wooden door in the middle, a small window, and a grey stone foundation, standing on grass. The house is as wide as its roof. Everything else in the masked area is plain olive-green grass with a few small flowers. …"

## 2. build.py가 하는 일

- 바닥: 개발 장면의 지형(compose.py `_terrain`)을 5줄 내리고, 냇물을 위아래 연못까지 잇는다. 타일은 개발 장면의 PixelLab 세트(흙·돌바닥·물 / 풀, `../fable-draft/village_front/tiles`) 그대로, 풀만인 타일은 지상 바닥에 맡긴다
- 텃밭(사람이 정함): 우물 앞 흙길(마을 칸 9~16열, 17~20행)을 풀로 바꾸고 돌바닥과 닿는 곳은 흙으로 잇는다. 그중 마을 타일이 닿지 않고 처음 빛(반지름 7칸) 안에 드는 칸이 시작 밭(soil)
- 조각: 개발 장면 조각에 확장 그림에서 붙은 부분을 더한다(외곽선으로 둘러싸인 곳, 지붕은 풀색이 아닌 곳). 빼는 것: house_tl, 촛대 탁자(제단 자리), roof_br, 둥근 덤불
- 막힘: 조각 아래쪽 띠(건물은 열마다 벽 밑에서 BAND줄)에 20픽셀 이상 덮인 칸. 다리 밑이 아닌 물 칸은 물(20). 마을 타일이 닿는 나머지는 바닥(19)
- 시작 자리 9곳: Config.SPAWN_SLOTS를 마당에서 설 수 있고 마을 가장자리까지 걸어 나갈 수 있는(1px 단위) 가장 가까운 곳으로 옮긴 값(`slots`)
- 가려지는 칸(`covered`): 서 있는 사람(12×24px)의 4분의 1 이상이 앞에 그려지는 조각에 가려지는 칸. 상인이 다른 자리가 있으면 피한다
- 정리(플레이테스트 start-5, night-14): 제단 자리에 섰던 마을 사람이 남긴 장식(반쪽 몸, 분홍 포석)과 그 옆 주황 얼룩, 담 틈의 네모 그늘은 뺀다. tree_edge(장면 왼쪽 끝에서 잘린 나무)는 막힌 칸, 발선, 가리는 칸을 그대로 두고 지상 그루터기(`../fable-surface/stump_f01.png`)로 그린다
- 정리(그림 점검 2026-12-11 12번, art/q2-ground): 서쪽 돌바닥의 글자 같은 주황 낙서(장식 atlas 71,266 32×18)를 뺀다. 마을 장식 51개를 모두 훑었고, 남은 사람 모양 둘은 마을 사람 그림 밑에 깔린 것이라 둔다
- 그늘(그림 점검 2번): 참나무 그늘은 같은 상자 안의 수관 모양(울퉁불퉁한 타원, 고정 수), 그늘은 모두 따뜻한 #3f221f 0.3에 2px 디더 가장자리(`game/world/village_view.gd` `shade_image`). 막힌 칸·가려지는 칸은 그대로
- 바닥 경계(그림 점검 1번): 긴 곧은 경계가 16px 한 칸의 되풀이라 규칙적인 톱니였다. 세트마다 4×4 묶음 둘을 아래에 더하고 게임은 칸 해시로 묶음을 고른다(`village_view.gd` `edge_block`, 보기만). 순흑 2px은 #3f221f. 생성 0회
  - 다듬기 3(1211): 띠를 ±2px 옮긴 판은 톱니 자리가 그대로라 여전히 16px마다 되풀이로 읽혔다. 곧은 경계 네 타일의 묶음 1은 그 타일의 경계 띠를 경계를 따라 거꾸로 깐다(`EDGE_VARIANTS` mirror: 톱니가 틈 자리에), 묶음 2는 대각선 너머 짝 타일의 띠를 깐다(`EDGE_SIBLING`, LLUU↔LULU, UULL↔ULUL: 같은 두 땅을 PixelLab이 다른 톱니로 그린 것을 전치, 빛은 그대로 왼쪽 위). 경계를 따라 0·1·14·15줄과 순수 타일 쪽 줄은 그 타일 그대로라 어느 묶음끼리도 이음매가 이어지고, 깐 띠는 양 끝에서 그 줄의 경계에 닿게 칸 안에서 비스듬히 옮긴다. 순수 부분은 같은 세트의 순수 타일에서 같은 자리로 다시 채움
  - 풀숲(다듬기 3): 풀 경계(dg·cg·wg)의 곧은 칸 넷 중 하나쯤(`TUFT_EVERY`, 같은 칸 해시)에 작은 풀 포기 하나(3가지 모양, 지상 풀 타일의 색). 게임이 그 칸에 그리는 묶음의 경계 위에 서서 잎이 경계선을 넘는다. 테두리는 다른 땅 위에선 그 세트의 경계 색, 풀 위에선 풀의 가장 어두운 색. 놓인 포기마다 `decor.png` 아래 띠의 스탬프 하나(지금 17개). 텃밭·2단계 제단 그림 밑·조각 밑에는 두지 않는다
  - 전후 화면(창, 1배와 3배): 저장소 밖 `polish3-1211/art/village_edges_{plaza,west,pond}_{before,after}{,_x3}.png`, 확대 비교 `village_edges_*_before_after.png`
  - `--copy`는 이제 만드는 조각의 `.import`를 지우지 않는다(만들지 않게 된 조각만 지움)
