# fable-stations — 새 화풍 제작 설비·창고 상자·랜턴·자루·건설 조각 (2-3, ● R70)

새 화풍 세계에 기존 그림으로 남아 있던 작업대·모루·성물 제작대·조제대·창고 상자·놓는 랜턴·등불 기둥·자루와 건설 조각(돌벽·문·바닥)을 마을 그림(북극성, start-village)과 같은 색·외곽선으로 다시 그렸다. `ArtStyle.fable`일 때만 쓰고, 기존 세트는 그대로다.

- 도구: PixelLab MCP `create_1_direction_object` 2회 = 20 generations (2026-12-11). 다운로드 URL은 적지 않는다
- 원본(생성 결과 그대로)은 `src/raw/a0..a15`(48x48), `src/raw/b0..b63`(24x24). 리뷰 묶음은 쓴 칸만 고른 뒤 지웠고, 고른 칸은 태그 `fable-stations`인 오브젝트로 남았다(아래 표)
- 게임 파일은 `src/build.py`가 이 폴더에 만들고 `--copy`로 `game/art/fable/stations/`에 바이트 복사한다(test_actors가 md5 확인)
- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/04-env/fable-stations/src/build.py all --copy` → Godot `--import`
- 레퍼런스는 우리 그림만: `src/style/`(start-village/props에서 `src/style.py`·`src/style24.py`로 잘라 냄)
- 비교: `compare_f01.png`(위 기존, 아래 새 화풍, 3배, `src/compare.py`). 게임 화면(480x270 1배): `ingame_day_f01.png`, `ingame_night_f01.png`, `ingame_village_f01.png`, `ingame_chest_open_f01.png`

## 1. 생성

### a: 큰 것 (48px, 후보 16장, 10 gen)

review object `0a0ee833-ae2d-44b3-8221-a11d634991ac`, 스타일 이미지 `well_48`·`bench_48`·`crate_48`·`lamp_48`.
공통: "furniture of a cozy medieval village workshop for a top-down pixel art game, seen straight from the front in a three-quarter top-down view: the long sides exactly horizontal, square-on to the viewer, not rotated, not isometric, about 44 pixels wide and low; 1px near-black brown outline, chunky clustered shading, warm orange-brown wood and beige-grey stone as in the reference; a single object on a transparent background, no ground, no shadow"

| 파일 | 칸 | 오브젝트 | 칸 설명 |
|---|---|---|---|
| workbench | a1 | 35f42ca0-199d-417c-8493-085bf3a0f3ef | a wide carpenter's workbench with a lower shelf holding planks, a hand plane and a saw lying on the bright wooden top |
| relic_bench | a4 | c2e39ffd-7b69-44fb-a2c8-00e91de053a0 | a long holy craft table covered by a cream cloth with golden fringe, on it a golden cup, a small golden casket and one unlit thick candle at the right |
| alchemy_table | a7 | b8718506-32f5-4703-a9ec-a993905d2891 | a herbalist's potion table: wooden table with a small copper still, three round glass bottles red, orange and mustard yellow, and bundles of green herbs hanging from its front edge |
| storage_chest | a10 | abebcfab-4190-4b8c-a678-87947cdadfb4 | a wide closed wooden storage trunk with a slightly rounded lid, three dark iron straps and a big golden lock, seen from the front |
| storage_chest_open (뚜껑·속) | a12 | 6a552c95-bd17-4de7-ba83-0cf398adf6ae | a wide open storage trunk, lid tilted back, front planks with iron bands and golden lock, goods visible inside |
| anvil | a13 | 0209dee8-5d3b-402f-aa61-fd96651de98a | a blacksmith's iron anvil standing on a round sawn tree stump, the horn pointing left, a hammer leaning on the stump, light grey highlights on the iron |
| lantern_post | a15 | ff1f4d73-25ce-48d6-b6a3-167d23d584fc | a straight wooden lamp post on a square stone base with an iron lantern with bright glowing yellow glass fixed on its top, 46 pixels tall |

### b: 작은 것 (24px, 후보 64장, 10 gen)

review object `55e50499-8748-45ad-8e2d-2b72ebb33fe0`, 스타일 이미지 `barrel_24`·`crate_24`·`lantern_24`·`wood_24`.
공통: "small prop of a cozy medieval village for a top-down pixel art game, seen straight from the front in a three-quarter top-down view, square-on, not rotated; 1px near-black brown outline, chunky clustered shading, warm orange-brown wood, beige cloth and warm grey metal as in the reference; a single object on a transparent background, no ground, no shadow"

| 파일 | 칸 | 오브젝트 | 칸 설명 |
|---|---|---|---|
| lantern | b0 | 05cf42a0-84be-4e56-9a05-692b403c05fc | a small hand lantern standing on the ground: warm grey iron cap and base, a ring handle on top, bright glowing yellow glass, 18 pixels tall |
| sack | b10 | 7d65c5f2-5bc6-4efb-ab97-cb22df232c3e | a plump beige burlap sack tied with a red cord, sitting on the ground |

## 2. build.py가 고친 것

- 크기를 줄일 때 축소하지 않고 행을 뺐다(`drop_rows`). 남은 픽셀은 모두 그려진 그대로다. 작업대 2줄, 모루 5줄, 성물 제작대 3줄, 조제대 4줄, 닫힌 상자 뚜껑 3줄·몸통 2줄, 열린 상자 뚜껑 10줄·속 4줄
- 팔레트(`src/kit.py`): 북극성 색에서 검정·분홍·지붕 파랑을 빼고 따뜻한 쇠·크림·유리·물약 빨강·약초 초록을 더했다(그대로 맞추면 쇠와 초가 분홍·파랑이 된다). 밝기는 모두 215 이하(brief §5.7, 가장 밝은 픽셀 213)
- 발판은 기존과 같다. 캔버스만 48x32(모루 32x32)에서 48x48로 커졌다. 그림은 열린 상자까지 모두 29px 이하라 바로 뒤(북쪽)에 선 캐릭터(약 17px)의 머리가 보인다(test_workbench가 30px까지로 확인). 불투명 아래 줄은 45이고 발판의 마지막 픽셀 줄에 놓인다. 랜턴·기둥·자루는 캔버스와 아래 줄도 기존과 같다
- 모루: 오른쪽 망치가 두 칸 밖으로 나가서 지우고, 밑동 오른쪽은 왼쪽을 뒤집어 한 단계 어둡게
- 성물 제작대: 회색으로 나온 초 대신 밀랍초와 금 접시를 찍었다. 불꽃은 기존처럼 게임이 그린다(`FABLE_RELIC_FLAME_AT`)
- 열린 상자: 몸통은 닫힌 상자의 픽셀 그대로다(아래 12줄, 576/576 같음). 뚜껑과 속만 a12에서 왔다. 처음에는 뚜껑이 곧게 서서(39px) 북쪽에서 연 캐릭터를 모두 가렸다(보이는 몸 픽셀 158 → 0). 뚜껑을 뒤로 젖힌 높이로 줄여 28px이다(닫힘 26px, 보이는 몸 158 → 131)
- 조제대: 생성된 증류기(높이 20px)를 낮은 붉은 구리 증류기로 다시 찍었다(`STILL`). 뒤에 선 몸이 39px만 보였고, 구리색이 머리·피부색과 비슷했다. 지금은 107px 이상 보인다
- 등불 기둥·자루: 열려 있던 아래 줄을 외곽선으로 닫았다(`grounded`, 크기와 아래 줄은 그대로)
- 랜턴·기둥: 유리에 섞인 회색·크림을 노랑으로, 빛나는 자리(`_emissive`)는 유리 안의 밝고 따뜻한 픽셀

## 3. 건설 조각 (`src/pieces.py`, 생성 없음)

`build_f01.png` 256x432. 시트 배치는 파일 머리말에 있다. 마을 예배당·굴뚝처럼 윗면은 밝고 평평하게, 앞면은 바닥보다 한 단계 어둡게, 맨 아래는 턱과 받침으로. 평균 밝기: 윗면 155, 바닥 109, 앞면 85(처음에는 앞면 104라 집 안에서 북쪽 벽과 바닥이 섞여 보였다).

- 돌 쌓기가 벽은 3x2칸, 바닥은 4x4칸에 걸쳐 이어져서 칸 경계가 보이지 않는다
- 바닥은 열린 변에만 가장자리가 생긴다(이웃 바닥·벽·벽 앞면 쪽은 이어짐)
- 닫힌 문은 돌 아치 안의 널문. 열린 문은 문설주 사이가 비어(그늘과 왼쪽으로 접힌 문짝만) 그 아래 바닥 조각과 지나가는 캐릭터가 보인다
- 품질 점검 1211(그림 점검 3번): 윗면이 1배에서 무늬 없는 밝은 황갈(게임 화면 밝기 155)이라 예배당보다 밝았다. 갓돌마다 바탕 셋 중 하나에 북·서쪽 가장자리는 밝게, 남·동쪽 가장자리와 작은 홈은 어둡게(2~3단), 이음은 그보다 어둡게 바꿨고, 윗면 남쪽 끝 아래 줄에 1px 따뜻한 그늘(#734430)을 넣었다. 게임 화면(낮) 윗면 밝기 155 → 123
- 같은 점검: 열린 문이 가는 틈으로만 읽혔다. 문설주를 1px로 줄여 문간을 8px로 넓히고, 문짝은 닫힌 문의 널(띠쇠·고리)을 왼쪽 경첩으로 안쪽에 연 4px 판으로, 문간은 상인방 아래가 어둡게(알파 120 → 96 → 52, 가운데 4열은 계속 투명 쪽 128 미만이라 test_building 그대로). 위에서는 문짝 윗변(나무 2px)과 문간 바닥 그늘이 보인다. 발판·앞면 줄·닫힌 문은 그대로다
- 전후 화면(창, 3배): 저장소 밖 `quality2-1211/objects/builds_{day,night}_{before,after}.png`

## 4. 건설 조각·랜턴 아이콘 (`src/icons.py`, 생성 없음)

`icon_{stone_wall,door,stone_floor,lantern,torch}_f01.png` 16x16(`torch`는 R83부터 바닥 횃불, fable-dungeon1 §7. 그 전에는 놓는 랜턴). 기존 새 화풍 아이콘은 차가운 회색 돌, 팔 달린 기둥, 흰 유리 랜턴이라 놓이는 그림과 달랐다. `../../05-ui/fable-icons/src/build.py`가 이 파일을 쓴다("piece").

## 남은 흠

- 성물 제작대의 천·자루·작업대는 북극성에 없는 색이 많다(북극성 색 46~73%)
- 모루 밑동은 좌우가 거의 대칭이다
- 등불 기둥은 곧은 기둥에 등이 위에 있고, 마을의 가로등은 팔에 등이 걸려 있다(놓은 것과 마을 것이 구별되게 둠. 팔 달린 후보는 a14)
- 설비 다섯의 아이콘은 fable-icons의 것 그대로라 물건 배치가 놓인 그림과 조금 다르다(조제대 아이콘에는 증류기가 없다)

마법진 `magic_circle_f01.png`(48x48, 바닥 줄 45, R89)은 생성하지 않고 `../../05-ui/fable-icons/src/elements.py`로 그렸다(그쪽 prompts.md "인챈트").

## 지은 벽과 문, 구도 "마" (코드, 생성 0회)

`src/walls_fine.py`가 `build_fine_f01.png`의 윗면(16열 x 6줄), 앞면(12열), 문(8열)을 1px에 네 도트로 새로 그린다. 먼저 `hd2d-dungeon/src/finer.py`를, 다음에 이것을, 마지막으로 바닥 줄(16열 x 16줄)을 그리는 `src/floors_fine.py`를 돌린다(`--copy`로 게임에도 쓴다). 검은 테두리 대신 모서리의 돌로 끝나고, 발치는 어둡고 이끼가 조금 낀다. 무늬는 가로 세 칸, 윗면은 세로 두 칸마다 돈다. 색은 옛 벽의 것.
