# fable-dungeon2 — 던전 2(오염된 굴) 타일, 은광맥, 지상 입구 2, 새 화풍 (R75)

- 도구: PixelLab MCP, 생성 70회(타일셋 45, 입구 15, 은광석 후보 10). 다운로드 URL은 적지 않는다(id로 다시 받는다)
- 다시 받기: `src/fetch.py`. 다시 만들기: `uv run -q --python 3.13 assets/concept/04-env/fable-dungeon2/src/build.py --copy` → Godot `--import`
- 대조: `contact_f01.png`(1배 + 3배), 던전 안 화면 `stage_f01.png`(3배, `_1x`는 1배; 왼쪽은 빛 없이, 오른쪽은 던전 어둠 + 등불 둘).
  화면은 `src/stage.gd`가 진짜 `CaveView`(던전 1 생성기, seed 1)에 이 타일을 넣고 찍는다(창 필요): `"$GODOT" --path game --script <stage.gd 절대 경로> -- --out=<폴더>`.
  게임 코드 연결 전이라 게임 화면이 아니라 배치 그림이다

## 1. 타일셋 (create_topdown_tileset, pro, 16x16, 15회씩)

| 이름 | tileset id | 쓰임 |
|---|---|---|
| ts_cave | bcd0d44e-0d02-4473-86b1-feffb7cc4b68 | 바닥 바탕 타일(91cbf924-9559-472f-a1b4-387727e95b74)만. 벽 윗면이 밝아 버림 |
| ts_cave2 | 81b9a318-f77b-4174-aaf0-5415fa5eaa34 | 채택: 벽·바닥 25칸 (low top-down, transition_size 1, lower_base = 위 바닥) |
| ts_corrupt | 4ee07226-fdc5-4625-94d7-c99ad069fb4a | 채택: 오염 바닥 16칸 (high top-down, transition_size 0, boundary_amplitude 0.2, boundary_seed 3, raggedness 0.5, upper_base = 위 바닥) |

- 바닥: "corrupted cave floor: worn warm grey-brown uneven flagstones and packed earth"
- 벽 윗면: "flat top of a solid cave rock mass, almost black dark brown rock with large simple rounded boulder shapes drawn only by slightly lighter dark brown edges, uniformly very dark, much darker than the floor, no light stones, a few thin dim violet root lines between the boulders"
- 벽 앞면: "a tall straight rock cliff face: two courses of big rough mid-brown stone blocks with clear dark joints, lit from above, lighter than the rock top, thin violet roots hanging down over the blocks, a dark warm shadow line at its foot"
- 오염: "corrupted ground: a flat crust of dark bruise-violet rot grown over the stone, thin branching lighter violet veins, small patches of sickly olive mould and a few tiny bone-white nodules, matte, low contrast"
- 팔레트는 `src/ts_*.json`에 있다

build.py: 칸 자리·모서리·문맥이 `tiles_dungeon_v01.json`과 같은지 확인하고, 바닥을 던전 1 밝기로 내린다. 안쪽 변형(바닥 3 + 벽 윗면 2)은 바탕 칸에 직접 찍는다.

바닥(손질, 생성 0회): 게임은 바닥 칸 7곳 중 4곳에 바탕 칸을, 변형 셋을 1곳씩 놓는다(`Config.VARIANT_WEIGHT` 0.25). 바탕 칸에 있는 무늬는 무엇이든 16px 격자로 보인다.
그래서 PixelLab 바탕 칸의 둥근 이음을 버리고 글자 격자(`PLAIN`)로 다시 그렸다: 다진 흙에 반 단계 밝고 어두운 얼룩만 두고, 돌은 변형에만 둔다(깨진 판석 하나 / 작은 돌 셋 / 자갈과 곰팡이, 모두 칸 테두리에 닿지 않는다).
변형 하나도 15x11 방에 스무 번 남짓 나온다. 첫 판의 뼈와 밝은 뿌리는 벽지처럼 되풀이됐으니, 변형에도 눈에 띄는 색이나 물건은 넣지 않는다.
벽 칸과 오염 칸의 바닥 부분은 PixelLab이 같은 바탕 칸을 픽셀 그대로 넣은 것이라, 같은 자리의 픽셀을 새 바탕으로 바꿨다(벽 밑 그림자와 밝은 테두리는 그대로). 코드·확률·칸 자리는 그대로다.
15x11 방을 게임과 같은 해시로 깔고 16px 옆·아래의 자기 자신과 견준 상관: 0.78 / 0.79 → 0.22 / 0.21(1 = 완전한 격자), 명암 표준편차 11.2 → 4.8.

## 2. 은광맥과 은광석 아이콘 (create_1_direction_object, 16x16, 10회)

후보 묶음 a120ad3c-96bc-4113-981c-08c35b6355b9(64장, 고르지 않은 것은 PixelLab에 남아 있다). 고른 것: o0 3812fc88-ad53-4e4a-92b9-ea4dc62a568c(아이콘, fable-icons `d0`),
o1 18fa6b02-90fb-450f-93d0-dc24f8f49cfb(광맥 a), o2 e365297e-22db-4953-acc1-6b00e26614b6(안 씀), o3 f82a485f-33c0-4e86-a755-28681db40654(광맥 b).
공통 프롬프트: "tiny inventory item icon for a cozy medieval village game, a single object centred on a transparent background, front three-quarter top-down view, pixel art, chunky thick shapes, every part outlined with a 1px dark brown line, chunky clustered shading, warm hue-shifted palette, no ground, no shadow".
o0의 항목은 "a chunk of silver ore: dark warm brown rock, three large gleaming silver nuggets, outlined", o1은 "three small bright silver nuggets close together, no rock, outlined".
광맥은 은 알갱이만 남겨 밝은 돌덩이 위에 얹었다(거의 검은 벽 윗면에 알갱이만 두면 뼈로 보였다). 앞면이 있는 벽은 위 0~10줄만 보여서 알갱이를 위쪽에 둔다.
품질 점검 1211(생성 0회): 던전 1의 광맥과 같은 흠(변형 둘 모두 가운데 한 덩이). 변형을 넷으로: a(o1을 왼쪽 위로), b(o3을 오른쪽으로, 왼쪽 아래 알갱이 뺌), c(안 쓰던 o2를 왼쪽으로), d(o3의 오른쪽 위 알갱이 하나만). 타일마다 좌우를 뒤집고 반짝임도 거울 자리로 옮긴다. 전후 화면: 저장소 밖 `quality2-1211/objects/ore_dungeon2_{before,after}.png`

다듬기 3(1211, 생성 0회): a~c는 d보다 한 줄 높아 덩이가 타일 맨 윗줄에 닿았다(벽 북쪽이 바닥이면 그 줄은 바닥 테두리라 테 위에 얹혀 보임). d처럼 한 줄 내리고 덩이는 1~11줄 안(`ORE_TOP`, `ORE_BOTTOM`: 맨 아래는 전과 같아 정면 벽의 0~10줄 보기는 그대로). b의 왼쪽 아래 알갱이 빼기는 같은 알갱이를 고르게 한 줄 따라 내림. 전후 화면: 저장소 밖 `polish3-1211/art/silver_lip_{before,after}{,_x3}.png`, 확대 비교 `silver_lip_before_after.png`

## 3. 지상 입구 2 (48x48, seed 1)

- 열림: create_image_pro 10회, job 589874a1-f9d3-4b49-84d5-39faf0199ff3, 후보 25장 중 e17. 레퍼런스는 우리 입구 1(entrance_f01, 외곽선·세밀함·명암만)
- 봉인: edit_image_pro_flash 5회, job d6857807-2b6f-42c2-89a8-917320a42c82(e17에서). 금빛 봉인만 떼어 열린 그림에 얹었다(두 상태의 돌이 같다). 사슬은 build.py가 그린다(손질, 생성 0회): 편집 결과의 사슬은 1px 회색이라 1배에서 보이지 않아서, 굵기 2px 고리(앞 고리 4x4 + 옆 고리)를 어두운 외곽선과 함께 기둥의 꺾쇠에서 봉인까지 넷 그렸다. 열리면 꺾쇠만 남는다. 빛 마스크는 봉인만
- 열림 프롬프트: "A dark stone archway entrance to a corrupted underground cave for a pixel art game, seen straight from the front in a three-quarter top-down view: a heavy pointed arch of rough warm grey-brown stone blocks set into the ground, overgrown with thick twisted bruise-violet roots climbing both sides and curling over the top, patches of sickly olive mould, worn stone steps going down into pitch darkness inside the arch. Two bone-white tusks flank the bottom. The opening is empty and completely dark. Symmetric, square-on to the viewer, not rotated, not isometric. Grim and menacing, no letters, no crosses, no symbols. Thick dark-brown outline, chunky clustered shading, few colours. Use the reference only for its outline, size and shading; make a different arch."
- 봉인 프롬프트: "Seal the dark opening of the arch: two heavy iron chains cross the opening from the upper corners to the lower corners in an X, and where they meet hangs one round golden glowing seal disc with a plain bright centre, no letters and no cross on it. The stone arch, the roots and the steps stay exactly as they are."
- 바닥 흔적(`entrance2_debris`)은 build.py가 만든다(입구 1의 것과 같은 96x40, 같은 자리)

## 4. 남은 흠

- 바닥이 전보다 차분하다(판석 바닥이 아니라 돌이 박힌 흙바닥). 변형 자리가 셋뿐이라 같은 돌이 나란히 놓이는 곳이 있다(자리를 늘리려면 `DUNGEON_VARIANT_CORNERS`를 바꿔야 한다)
- 오염 바닥의 잎맥 무늬는 넓게 깔면 되풀이가 보인다(한 곳에 열 칸 안팎이 알맞다)
