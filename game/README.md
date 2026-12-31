# Evensong 게임 프로젝트 (Godot 4.7.2)

수직 슬라이스(docs/game-concept.md §12, §13)의 Godot 프로젝트다. M1~M13을 머지했다: 지상과 던전 하나, 5클래스, 채집·채굴·전투·농사·정화·제작·건설·상인·스킬·기도·사냥·컬렉션·보스와 제단 1단계, 저장, 4인 세션(전송 형식 v15). 2026-11-29 사람이 혼자 해 보고 §12 판정 기준 넷을 통과로 정했다(R57). 기도와 루프 한 바퀴는 여럿이 해 볼 때 판정한다.

이 파일은 명령·구조·규칙·알려진 문제만 둔다(R57에서 2MB → 지금 크기로 줄임). 마일스톤별 설명, 측정 기록, 임시값 표, 그림 파일별 출처가 있던 예전 판은 `git show 76afc74:game/README.md`로 본다. 코드 주석의 `임시값 "M9a 슬롯·키"`, `README "M7c 예측"` 같은 참조는 그 판의 줄·절 이름이다.

## 준비

- Godot 4.7.2 stable: WSL `~/tools/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64`, Windows 콘솔 빌드 `C:/dev/tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe` (AGENTS.md "엔진")
- 내보내기 템플릿: WSL `~/.local/share/godot/export_templates/4.7.2.stable/`, Windows `%APPDATA%\Godot\export_templates\4.7.2.stable\`
- 아래에서 `%APPDATA%\Evensong\`은 WSL에서 `~/.local/share/Evensong/`, `taskkill /F /T /PID`는 `kill`이다(자식 프로세스는 따로 끈다). `*.console.exe`는 Windows에서만 돈다
- 아래 명령은 저장소 루트에서 bash(WSL 또는 Git Bash) 기준이다. `< /dev/null`은 stdin을 기다리지 않게, `timeout`은 멈췄을 때 끊으려고 붙인다

```bash
GODOT=~/tools/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64   # WSL
# Windows Git Bash에서는: GODOT="C:/dev/tools/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
```

PowerShell에서는 `& "C:\dev\tools\godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless --path game --script res://tests/run_all.gd`처럼 쓴다. 게임 인자 앞의 `--`는 PowerShell에서도 그대로 넘어간다.

## 명령

### 임포트

클론 직후, `.godot/`을 지운 뒤, PNG나 `class_name` 스크립트를 추가한 뒤에 한 번. 생긴 `*.import`, `*.uid`는 커밋한다.

```bash
timeout 300 "$GODOT" --headless --path game --import < /dev/null
```

종료 코드는 GDScript 오류가 있어도 0이다. 컴파일은 테스트(`test_core.gd`가 모든 `.gd`를 불러 봄)로 본다.

### 테스트

작업 중에는 바뀐 부분의 테스트와 스모크만 돌린다. 전체 테스트는 마일스톤 끝(머지 전)에 한 번 돌린다(AGENTS.md "작업 방식").

```bash
timeout 300 "$GODOT" --headless --path game --script res://tests/run_all.gd -- --only=world < /dev/null        # test_world.gd 하나
timeout 300 "$GODOT" --headless --path game --script res://tests/run_all.gd -- --only=core,world < /dev/null   # 여럿
timeout 3000 "$GODOT" --headless --path game --script res://tests/run_all.gd < /dev/null                       # 전체 (약 31분)
timeout 2000 "$GODOT" --headless --path game --script res://tests/run_parallel.gd < /dev/null                  # 전체를 병렬로 (약 8분)
```

- 출력은 파일마다 `PASS test_x.gd (n checks, ms)` 또는 `FAIL ...`과 실패 줄(`  - `), 측정(`  * `), 경고(`  ! `), 끝에 `EVENSONG_TESTS done: ...`. 모두 통과면 종료 0, 하나라도 실패면 1
- 통과하는 실행에도 테스트가 `allow_error()`로 미리 알리고 일부러 낸 오류 묶음 8개가 찍힌다(모르는 클래스, 걷기를 몸 동작으로, 경고를 오류로 5종, 같은 포트의 ENet 호스트). 그 밖의 `ERROR`는 문제이고 러너가 실패로 센다
- 파일당 제한 시간은 기본 120초(`-- --timeout=300`)
- 네트워크 테스트: `--only=net`(한 프로세스), `--only=net_session`(헤드리스 프로세스 여럿으로 실제 세션), 기능별 `net_fight`·`net_farm`·`net_keep`·`net_quartet`·`net_deep`(둘째 던전)·`net_saint`(성자의 전송, 한 프로세스)·`net_saint_fight`(성자 세션: 넷이 깨우고 셋이 성유물)·`net_grow`(혼자 깨운 성자가 친구가 내려오면 커진다) 등(`tests/test_net_*.gd`). 파일마다 제한 시간 안에 들도록 `net_session`의 cave는 `net_cave`, lag·stall은 `net_link`, fight4·fightlag는 `net_fight4`, silent는 `net_silent`, `net_herd`의 herd는 `net_crowd`, `net_keep`의 mined는 `net_mined`가 돌린다. `net_menu`는 시작 메뉴를 실제로 눌러서 방을 열고 들어간다(`tests/fixtures/menu_driver.gd`). `--net-exe=build/evensong.console.exe`면 자식을 내보낸 exe로 띄운다. `--net-sessions=<이름,...>`으로 세션 일부만
- 테스트 포트: 실행마다 UDP 20개 묶음 하나를 잡는다(기본 24621-24640, 잡혀 있으면 20씩 위로). 직접 정하려면 `-- --port-base=25000` 또는 환경 변수 `EVENSONG_TEST_PORT_BASE`. 두 작업 트리에서 동시에 돌려도 서로 다른 묶음을 쓴다
- 세션 테스트는 `%APPDATA%/Evensong/net_test/run_*`에 로그를 쓰고 통과하면 지운다(`--net-keep`이면 남김). 사람의 저장 폴더는 쓰지 않는다
- 병렬 러너 `tests/run_parallel.gd`는 `run_all.gd`를 `--only=`로 나눠 일꾼 프로세스 여럿에 띄운다. 오프라인 파일은 `--jobs`(기본 코어/2, 최대 8), `test_net*`은 `--net-jobs`(기본 3)개. 파일 줄은 끝나는 대로(폴링 한 번 뒤) 찍고 끝에 같은 꼴의 `EVENSONG_TESTS done:` 한 줄, 종료 코드도 같다. 실패하면 `rerun: --only=...`과 일꾼 로그 폴더를 찍는다. `--only=`는 돌릴 파일을 고르고(이름은 `run_all.gd`와 같다) 일꾼마다 제 몫의 `--only=`를 준다. `--timeout=`·`--net-exe=`·`--net-keep`·`--net-sessions=`는 일꾼에 그대로 넘긴다
- 병렬 러너의 포트: `--port-base=B`(없으면 `EVENSONG_TEST_PORT_BASE`)부터 1000개를 쓰고 일꾼 k는 B+40k의 20개 묶음이다. 둘 다 없으면 30000부터 비어 있는 1000개를 스스로 찾는다(`PORT_BASES`). 직접 정한 실행끼리는 1000 이상 떨어뜨린다
- 나눔은 파일마다 마지막으로 잰 시간으로 한다(커밋한 씨앗 `tests/test_times.txt`, 실행마다 고쳐 쓰는 `user://test_times.txt`). 테스트 파일을 많이 늘렸으면 `--save-seed`로 씨앗을 다시 써서 커밋한다. 병렬에서 흔들리는 파일은 `run_parallel.gd`의 `SERIAL`(한 번만이면 `--serial=이름,...`)에 두면 다른 일꾼이 끝난 뒤 혼자 돈다(지금은 비어 있다: 병렬 전체 3번에서 흔들린 파일 없음)
- 병렬 실행도 통째로 무거운 실행 하나다. 네트워크·전체 테스트를 한 번에 하나만 돌리는 잠금(에이전트의 netlock)을 쓰고 있으면 이 명령 전체를 그 안에서 돌린다. `--deadline`(기본 1800초)이 지나면 일꾼을 자식 프로세스까지 끄므로 바깥 `timeout`은 그보다 길게 준다. 드라이버가 죽으면(Ctrl+C, 바깥 `timeout`, 도구의 시간 제한) 일꾼은 포트를 쥔 채 계속 돈다: 에이전트는 백그라운드로 띄우고(8분 넘게 걸린다), 죽였으면 처음에 찍힌 일꾼 pid를 `taskkill /F /T /PID <pid>`(리눅스에서는 `pkill -P <pid>` 뒤 `kill <pid>`)로 끈다

### 스모크

```bash
timeout 60 "$GODOT" --headless --path game -- --smoke < /dev/null
timeout 60 game/build/evensong.console.exe --headless -- --smoke < /dev/null   # 내보낸 빌드
```

설정·타일셋·생성 월드 해시·그림·전송 형식·저장을 실제로 확인하고 `EVENSONG_SMOKE ok ... net=v<전송 형식> checks=<수>` 한 줄을 찍는다. 하나라도 틀리면 `EVENSONG_SMOKE FAIL ...`, 종료 1. 생성 월드 해시는 지상 `0da8e0d26ded`, 던전 `8dda0ad69ad9`(`world/surface_gen.gd`의 `GOLDEN_HASH`).

### 내보내기 (Windows release, pck 내장, 콘솔 래퍼)

```bash
mkdir -p game/build/arm64
timeout 600 "$GODOT" --headless --path game --export-release "Windows Desktop" build/evensong.exe < /dev/null
timeout 600 "$GODOT" --headless --path game --export-release "Windows ARM64" build/arm64/evensong.exe < /dev/null
```

- 결과는 `game/build/evensong.exe` + `evensong.console.exe`(x64), `game/build/arm64/`의 둘(서피스 스냅드래곤). 두 파일을 한 폴더에 같이 둔다(콘솔 래퍼가 옆의 exe를 띄운다)
- `build/arm64` 폴더가 없으면 ARM64 내보내기가 실패한다. 이 데스크탑에서는 ARM64를 실행해 볼 수 없다
- `tests/`, `tools/`, 화풍 시험 장면(`scenes/dev/`)과 그 장면만 쓰는 `art/village_front/` 그림은 내보내기에서 뺀다(`villager/`의 네 방향 그림은 R92부터 정면 마을도 쓰지 않지만 아직 남겨 둔다). `build/`는 임포트하지 않고 커밋하지 않는다

### 다시 만드는 파일

- 타일셋: `art/tiles/`, `art/fable/`의 땅 타일, `art/fable/dungeon1/`·`dungeon2/`의 타일이나 `world/tileset_builder.gd`를 바꿨을 때 아래 한 줄 → `art/tiles/packed/*.png`(+ `.import`)와 `world/tilesets/*.tres`를 커밋(다르면 `test_world.gd`·`test_dungeon.gd` 실패). 성능 [1]: 타일셋마다 PNG 하나로 묶은 아틀라스(`packed/`)를 그리고, 고칠 그림은 원래 PNG다. 도구가 묶은 PNG를 쓰고, 임포트한 뒤 도구가 다시 `.tres`를 만든다

```bash
timeout 120 "$GODOT" --headless --path game --script res://tools/build_tileset.gd < /dev/null; timeout 300 "$GODOT" --headless --path game --import < /dev/null && timeout 120 "$GODOT" --headless --path game --script res://tools/build_tileset.gd < /dev/null
```
- 그림: `uv run -q --python 3.14.6 assets/concept/04-env/fable-surface/src/build.py all --copy` → 임포트 → 위 타일셋 명령(`surface_fable.tres`). 기록은 그 폴더 prompts.md
- 제단·던전 입구·작물: `uv run -q --python 3.14.6 assets/concept/04-env/fable-structures/src/build.py all --copy` → 임포트. 기록은 그 폴더 prompts.md
- 생물(2-3): `uv run -q --python 3.14.6 assets/concept/03-pixel/fable-creatures/src/build_f02.py --copy` → 임포트(걷기 측정은 `src/measure.py f02`). 순례 상인은 같은 폴더 `src/build.py all --copy`. 칸 크기가 바뀌면 `actors/creature_view.gd` `CELLS`도. 기록은 그 폴더 prompts.md
- 던전 1(2-3): `uv run -q --python 3.13 assets/concept/04-env/fable-dungeon1/src/build.py --copy`(`art/fable/dungeon1/`) → 임포트 → 위 타일셋 명령(`dungeon1_fable.tres`)
- 보스 1(2-3): `uv run -q --python 3.13 assets/concept/03-pixel/fable-leader/src/build.py --copy`(`art/fable/leader/`) → 임포트. 효과 크기·칸 수가 바뀌면 `combat/leader_art.gd` `FX`도
- 설비·창고·랜턴·건설 조각(2-3): `uv run -q --python 3.14.6 assets/concept/04-env/fable-stations/src/build.py all --copy`(`art/fable/stations/`) → 임포트. 아이템 아이콘보다 먼저(건설 조각 아이콘이 여기서 나온다)
- 던전 2·타락 3종(2-3): `uv run -q --python 3.13 assets/concept/04-env/fable-dungeon2/src/build.py --copy`(`art/fable/dungeon2/`) → `uv run -q --python 3.13 assets/concept/03-pixel/fable-corrupted/src/build.py --copy`(`art/fable/corrupted/`) → 임포트 → 위 타일셋 명령(`dungeon2_fable.tres`). 칸·기준점은 `corrupted_f01.json`, 효과 크기가 바뀌면 `combat/skill_vfx.gd` `SHEETS`도. 기록은 각 폴더 prompts.md
- 아이템 아이콘(2-3): `uv run -q --python 3.14.6 assets/concept/05-ui/fable-icons/src/build.py all --copy` → 임포트(`art/fable/icons/<id>_f01.png`, 채집물 그림을 바꿨으면 그 뒤에). 기록은 그 폴더 prompts.md
- 스킬 아이콘·효과(2-3): `uv run -q --python 3.14.6 assets/concept/05-ui/fable-skills/src/build.py all --copy`(`art/fable/skills/<id>_f01.png`), `uv run -q --python 3.14.6 assets/concept/03-pixel/fable-skill-vfx/src/build.py all --copy`(`art/fable/skills/vfx/<이름>_f01.png`, 칸 수·크기가 바뀌면 `combat/skill_vfx.gd` `SHEETS`도) → 임포트. 기록은 두 폴더 prompts.md
- 선택 스킬 열 개(3번 키)의 아이콘: 손으로 찍은 지도 `assets/concept/05-ui/fable-skills/src/choice.py`를 고치고 `uv run -q --python 3.14.6 assets/concept/05-ui/fable-skills/src/build.py choice --copy` → 임포트. 새 선택 스킬을 더하면 지도도 하나 더한다(`test_skill_art`가 본다)
- 표시·투사체(2-3): `uv run -q --python 3.14.6 assets/concept/05-ui/fable-marks/src/build.py --copy`(`art/fable/marks/`), `uv run -q --python 3.14.6 assets/concept/03-pixel/fable-shots/src/build.py --copy`(`art/fable/shots/`, 칸 수·크기가 바뀌면 `combat/shot_art.gd` `SHOTS`와 `tests/test_mark_art.gd` `FILES`도) → 임포트
- 몸(걷기·서기·동작)·상징 장비(2-3): `uv run -q --python 3.14.6 assets/concept/04-env/fable-surface/src/actions.py build` → `sigs` → `copy` → 임포트 → 아래 기준점 표 → `src/measure.py`(머리·몸통이 프레임마다 같은지). 기록은 그 폴더 prompts.md §6
- 캐릭터 기준점 표: 몸 시트(`art/fable/body_f01_*.png`)나 `actors/rig_measure.gd`를 바꿨을 때 `timeout 120 "$GODOT" --headless --path game --script res://tools/build_rig_anchors.gd < /dev/null` → `actors/rig_anchors_fable.gd`(생성 파일)를 커밋
- 빛 그림(이단자·타락 3종·정예·효과·성자·봉인된 둘째 입구): 그 시트나 `_emissive` 마스크를 바꿨을 때 임포트 → `timeout 120 "$GODOT" --headless --path game --script res://tools/bake_glows.gd < /dev/null` → 임포트 → `art/glow/`(PNG와 .import)를 커밋(다르면 `test_glow_bake.gd` 실패). 게임은 처음 보이는 틱에 픽셀로 만들지 않고 이것을 불러 쓴다

### 스크린샷

창이 필요하다(`--headless`로는 안 됨). `"$GODOT" --path game -- --screenshot=<파일.png> --frames=<n>`(그 프레임에 찍고 끝냄). 세션 창 둘을 찍을 때는 `--keep-running`. 마일스톤 화면은 `shots/`에 있다.

## 실행

인자 없이 켜면 시작 메뉴(2-2, `ui/title_menu.gd`): 시작하기 → 캐릭터 고르기·만들기(이름, 직업, 머리색·옷 색) → 혼자 하기 / 방 열기 / 들어가기(2-4, 아래 "메뉴로 같이 하기") → 월드 고르기·만들기 → 시작. 설정(볼륨, 화질, 전체 화면, 키)도 여기와 일시정지(Esc)에 있다. 인자를 하나라도 주면 예전처럼 바로 게임이 켜진다(`--title`이면 다른 인자가 있어도 메뉴).

```bash
"$GODOT" --path game                                          # 시작 메뉴
"$GODOT" --path game -- --seed=1                              # 바로 게임: 팔라딘, 저장 안 함
"$GODOT" --path game -- --world=home --character=me --class=miner   # 저장되는 월드와 캐릭터 (없으면 만들고 있으면 엶)
game/build/evensong.console.exe -- --world=home --character=me      # 내보낸 빌드, 다음부터는 --class 없이
"$GODOT" --path game res://scenes/world.tscn -- --seed=7 --overlay  # 맵 보기 (자유 카메라)
```

- 이름(`--world`, `--character`)을 주지 않으면 저장하지 않는다. 시작 자리에는 아무도 서 있지 않다(R92). 나머지 네 클래스가 더미로 선 화면이 필요한 테스트·스크린샷은 `--dummies`를 준다(혼자 할 때만)
- 창은 기본 1920×1080(480×270의 4배). `--scale=3`이면 1440×810. 시작 메뉴로 켜면 설정의 "전체 화면"을 따르고, 고른 적이 없으면 그 창이 모니터에 다 들어가지 않을 때(1080p)만 전체 화면이다(R91, `GameSettings.apply_window`)
- 게임패드(R89, `core/pad.gd`): 왼쪽 스틱 걷기, 오른쪽 스틱 조준(기울기 = 던지는 거리), RT 쓰기·공격, LT 철거, A 줍기·상호작용, B 대시, X·Y·LB·RB 스킬 1·2·3·고유, View 가방·제작, R3 손 제작, L3 컬렉션, 십자 왼·오 핫바, 위 무기 바꾸기, 밑 회복 물약, Start 메뉴. 창(가방·제작·창고·상인·컬렉션)에서는 스틱이나 십자로 칸을 옮기고 A 클릭, X Shift+클릭, B 닫기, LB·RB 핫바, 제작 창에서 Y 고정, 가방만 열었을 때 LT 내려놓기(고를 수 없는 단추: `Pad.FIXED`). 버튼은 설정의 "게임패드" 목록에서 바꾼다(`settings.cfg`의 `[pad]`). 마지막으로 만진 것이 게임패드면 안내 글자도 그 버튼으로 바뀐다(`Pad.WORDS`). 입력과 화면만이라 저장·전송 형식과 규칙은 그대로. 이름과 주소를 고쳐 쓰려면 키보드가 필요하다(게임패드로 열면 빈 이름 하나가 들어 있다)
- 입체 그림(● R93, R96): 나무·제단과 참나무 마을의 집·소품은 3D 메시다(그리기 `view3d/solids3d.gd`). 어디에 무엇이 서 있는지는 `world/solid_stage.gd`의 목록이고 이름과 크기는 `world/solid_art.gd`다. 충돌·저장과 무관하다. 비스듬한 벽의 칸은 4×4px 조각으로 막고(`WorldData.fine`, `Movement._slide`, `Combat.stops`) 건물이 놓이는 칸과 짐승·이단이 나는 자리는 전처럼 칸 전체로 보고, 사람이 갇히는지(`Building.walks_out`)와 넓어진 빛에서 물러나는 길(`Movement.way_to`)은 4×4px 조각으로 본다. 정면 마을이 있는 월드의 제단과 그 놓을 자리 표시는 평면 그대로다
- 화면(● R101): 창이 있는 게임은 언제나 HD-2D(`view3d/`)다. 2D 장면은 화면에 바로 나오지 않고 3D의 재료로 남는다(바닥·누운 그림, 세워 거는 그림, 등불 자리). 설정의 "화질"을 "가볍게"로 하면(인자로는 `--low`) 3D 그림을 창의 2/3 크기로 그리고 모서리 그늘·번짐·흐림과 등불 그림자 대부분을 뺀다(`View3D.low`). "좋게"도 프레임을 놓치고 그래픽카드가 바쁘면 단계로 내려가고(`EASE_SCALES`, 마지막은 "가볍게"와 같음), 창 크기가 바뀌면 처음부터 다시 본다. 새 지도(냇가 마을과 넓은 던전)는 제 단계(`NEW_SCALES`)를 쓴다: 번짐과 흐림을 둔 채 창의 1/2까지 작아지고, 그래도 모자라면 흐림을 빼고, 0.45로 작아지고, 마지막에만 번짐을 뺀다. 한참 모자라면 40프레임 만에 맞는 단계로 바로 가고, 지도마다 제 단계를 기억한다. "가볍게"는 새 지도에서 창의 1/2이다. 테스트의 월드는 마을 없는 지상이다(`Village.new_kind`, 인자로는 `--no-village`)
- 지도를 오갈 때 버리지 않는 것(`View3D`): 셰이더와 입자 재질(`View3D.shader`, `hold`: 새 부품도 `load` 대신 이것으로 읽는다. 놓으면 다음 지도가 하나에 5 ms씩 다시 컴파일한다), 지도마다의 바닥(`_floors`), 좁은 던전의 바위(`_caves_kept`), 풀밭(`_decor_kept`). 바위와 풀밭은 없는 동안 바뀐 네모만 다시 짓고, 다른 월드를 불러오면 버린다(`_forget`). 다시 온 것이 새로 지은 것과 같아야 한다(`test_view3d` `_check_kept`)
- 참나무 마을(● R92): **새로 만드는** 월드는 52×36칸 참나무 마을(`Village.Kind.OAK`, `game/art/oak_village/`)에서 시작하고, 이미 있는 월드는 아래의 정면 마을(`Kind.FRONT`) 그대로다. 어느 마을인지는 저장하지 않고 닻 물칸으로 읽는다(`Village.kind_of`, 저장 형식·프로토콜 그대로). 집터는 처음부터 마을 바닥(19)이라 아무것도 못 짓고, 제단 단계 1·2에 터 하나씩 통째로 막힌 칸(18)이 된다(`Village.raise_edits`: 사람·생물·떨어진 물건·가방·제단·상인이 있거나 누가 갇히면 그 터만 기다렸다가 약 1초마다 다시 본다). 부르는 곳은 `Main.raise_village`와 `SessionHost.raise_village`, 화면은 칸을 보고 스스로 바뀐다(`world/village_view.gd`). 테스트가 새 월드를 정면 마을로 받으려면 `Village.new_kind`
- 집터에 놓인 것: 떨어진 물건은 이제 집을 막지 않고, 집이 설 때 걸어서 닿는 옆 땅으로 옮긴다(`Village._beside`: 집터, 주민의 길, 집들에 갇히는 구석에는 두지 않는다. 옮길 곳이 없으면 물건도 집터도 그대로). 가방, 제단, 벽이나 문은 그대로 막고, 무엇이 막는지와 방향을 날마다 한 번 말한다(`Village.in_the_way`, `Main._note_waiting_plots`). 옮긴 물건도 한 줄로 알린다(`Main._note_moved`). 저장과 전송은 그대로다. 보기: `tools/desk-check/plot_drops/`
- 광장 마을(● R106. R110부터 기록이고 켜지 않는다): `Village.Kind.NEAR`(`game/art/near_village/`). 큰나무 마을과 규칙·주민·모형이 같고(`Village.grows`) 집만 광장 둘레에 모여 있다. `--village=near`로 새 월드를 만들면 나온다(저장한 월드는 자기 마을 그대로). 큰나무 마을과 각도가 다른 모형만 `near/…` 이름으로 `art/hd2d/near.*`에 있다. 기본으로 켜는 곳은 `Village.new_kind` 한 줄이고, 켜면서 `test_oak_village`의 `KEPT`에 이 마을의 칸을 넣는다(그 뒤로 칸을 바꾸지 않는다)
- 냇가 마을(● R110, 만드는 중): `Village.Kind.RIVER`(`game/art/river_village/`, 60×44칸). `--map=new`로 새 월드를 만들 때만 나온다(저장한 월드는 자기 마을 그대로, 주지 않으면 아무것도 달라지지 않는다). 규칙과 주민은 큰나무 마을과 같다(`Village.grows`). 마을 안의 땅은 텃밭 열 칸, 장터 앞 빈터 여섯 칸(계획의 `store`), 광장 남쪽 풀밭 33칸(계획의 `green`, ○ 총괄이 정함 12-29) 말고 모두 바닥이라 벌목은 마을 밖에서 한다(`Village.has_open_ground`, 나무는 베지 못하는 막힌 칸). 풀밭은 제작대 다섯과 곁에 둘 창고 상자 둘쯤의 자리다(`Village.has_green`. 상자는 마을 안이나 빛 안에만 서고 제작은 4칸 안의 상자에서 재료를 꺼내는데, 전에는 빈터 여섯 칸뿐이라 상자 하나와 제작대 하나가 고작이었다). 제단의 처음 자리에서 5~10칸이라 제단이 그 자리에 있는 동안 생물이 나지 않고(개울 건너 풀은 11~17칸이라 열지 않았다. 제단을 다른 데로 옮기면 여느 풀밭과 같다), 제단이 2단계가 되면 빛이 다 닿아 밭도 간다. 안내 글과 거절 글은 이 마을에서 풀밭을 이른다. 빈터는 풀밭이라 창고 상자를 처음부터 놓고, 제단이 1단계가 되면 빛이 닿아 밭도 간다. 배치는 `python3 tools/village/river.py`가 `tools/village/plan.json`에서 만든다(새 계획을 받으려면 그 파일 경로를 준다. 규칙에 어긋나면 이유를 말하고 멈춘다). 칸보다 작은 소품(수레, 통, 바구니, 선착장 끝)은 plan.json의 `props`에 상자로 두고, 그 상자가 반 넘게 덮는 4px 조각만 막는다(`Village.Layout.fine`). 땅 높이는 `Village.layout(kind).land.height_at(px)`(`world/village_land.gd`), 발이 닿는 높이(다리 널, 물가)는 같은 파일의 `feet_at`이다. 프로토콜은 v28 그대로라, 이 마을을 모르는 v28 빌드도 거절되지 않고 들어와 마을이 없는 것으로 읽는다(주민·텃밭·집터가 없다. v29로 올릴지 정할 일. 그때까지 세션은 같은 빌드끼리 한다). 시험 중에는 칸이 바뀔 수 있다: 전에 만든 냇가 마을 월드는 열 때 지금 배치로 다시 놓고(`Village.refit`, `WorldSave.read`) 물건과 이단은 가까운 빈 칸으로 옮긴다. 이 마을로 플레이하기 시작하면 칸을 바꾸지 않는다(`KEPT`에 넣고 `refit`을 뺀다)
- 냇가 마을의 그림(○ R112, `view3d/town3d.gd`, 셰이더는 `view3d/town/`): 땅·집·물·풀·나무·등불이 한 장면(`game/art/river_village/town/town.scn`, 텍스처와 색표 `lut_*.webp`까지 약 34 MB)이다. 마을의 그림을 만든 작업 프로그램(저장소에 없다)에서 제단 단계 셋과 낮·해 질 녘·밤 셋을 한 번씩 지어 굳힌 것이라, 여기서는 고치지 않고 통째로 바꾼다. 새로 받은 장면은 `tools/thin_town.gd`를 한 번 거친다(마을 전체에 걸친 덩어리를 네모로 잘라 보이는 것만 그리게 하고, 낮은 풀과 그림자용 잎 셋 중 둘은 그림자를 던지지 않게 한다. 물건을 놓을 수 있는 칸의 꽃과 덤불은 낮은 풀만 남기고 뺀다. 이미 한 일은 다시 하지 않는다). 장면은 다른 실에서 읽고(`Town3D.ask`), 물건은 프레임마다 조금씩 그림에 넣는다(`unveil`). 그동안 화면은 어둡고 게임은 돈다. 노드의 메타데이터가 언제 보이는지를 말한다(`levels` 제단 단계, `of`·`at` 집과 그 자리, `hours` [낮, 해 질 녘, 밤], `far` 마을 뒤 숲). **이 그림 파일들은 아직 저장소에 없다**(고칠 때마다 기록에 쌓이므로 마지막 회차가 정해지면 한 번에 넣는다). 파일이 없으면 막힌 칸도 맨땅으로 보이는 채로 돌아간다(`Town3D.is_drawn`). 이 마을에서만 3D 세계의 원점이 제단 한가운데다(`View3D.position`): 광선과 `hero`만 세계 좌표이고 나머지는 지도 모서리부터 센다. 평면 그림에서는 풀과 텃밭의 원래 흙을 빼고(`VillageFloor`) 남은 것(간 흙, 젖은 흙, 재, 얼음, 표시)만 땅 위에 덮는다(`laid.gdshader`). 던전에 가 있는 동안 장면을 버리지 않는다(`View3D._town_kept`, 다시 짓는 데 1초가 넘는다). 배치(plan.json)를 바꾸면 그림은 따라오지 않는다
- 새 지도의 카메라와 던전(○ R112): `--map=new`로 만든 월드만 `MapCam.LAND`(마을·지상)와 `MapCam.CAVE`(던전)로 보고, 던전은 넓은 수(`DungeonSet.WIDE`, `Config.WIDE_*`)로 만든다. 던전이 어느 수로 만들어졌는지는 지도 크기로 알아서 저장과 통신은 그대로다. 지금 인물은 19도트라 51도트짜리 새 인물이 올 때까지 작아 보인다. 이 카메라에서는 마우스가 인물 위에 있으면 뒤쪽 땅이 아니라 그 인물을 겨눈다(`Cards3D.pointed_at`). 정예가 나오는 거리(`Config.WIDE_ELITE_DEEP_TILES`)도 넓은 던전의 것이고, 보스는 제 방 안이면 끝에서 끝까지 본다. 던전의 남쪽 바위는 바로 앞 바닥을 조금(13px) 가린다(다음 줄의 그림이 없을 때). 활과 지팡이로 빈 땅을 겨누면 화살과 빛이 보이는 그대로 마우스를 지나간다(`View3D.past`: 둘 다 땅에서 14px 위를 날아서, 비스듬히 보면 마우스 밑의 땅보다 카메라 쪽에 있다). 휘두르기와 던지기, 땅에 놓는 스킬은 마우스 밑의 땅 그대로다
- 돌려 놓은 구도 "마"(● R124): `--look=ma`를 주면 새 지도(`--map=new`로 만든 월드와 저장된 강 마을)를 `MapCam.MA`로 본다. 30도 위에서 땅을 45도 돌려 보고(화면 위 = 맵의 북서), 3D 그림 전체를 `MapCam.dots`(1080p에서 540줄)로 그려 창의 온전한 px만큼 키운다. 흐림은 없다. 혼자 하는 판에서만 듣고 `--host`/`--join`과는 함께 못 쓴다. 주지 않으면 아무것도 달라지지 않는다. 화면의 길과 맵의 길은 `MapCam.key`/`on_map`/`in_picture`/`turned`로만 옮긴다(셰이더는 `by_look`, 강 마을의 셰이더가 아는 카메라의 수는 `MapCam.tell`). 화면 칸은 이 구도에서만 640x360이다(`MapCam.screen`, 창·가방·글이 놓이는 자리. 나머지와, 480x270이 더 꽉 차는 1440x810·960x540·1600x900 같은 창은 480x270). 스킬 줄, 몸의 세 막대, 때의 그림판도 이 구도의 것이 따로 있다(`ui/skill_row.gd`, `SkillRow.on()`). 맞는 상자의 "위"는 `Combat.lifted`가 세계마다 하나로 안다(세계를 열 때 지상의 맵으로 정한다, `look_from`). 키, 스틱, 마우스가 보이는 자리와 맞는지는 `test_look_aim`이 본다. 규칙이 아는 네 방향은 이 화면에서 대각선이라, 자기 몸의 그림과 서서 구르기와 밀지 않은 스틱은 걷거나 친 쪽의 여덟 방향을 따른다(`WayShown`, `Player.looks`). 규칙과 저장은 네 방향 그대로다. 친구의 것은 치는 동안만 상태의 동작 틱 바이트 위 두 비트로 오고(`PlayerState.turn`), 걷는 쪽은 자리가 바뀐 것에서 안다(`Player.look_told`). 벽의 동쪽 면은 규칙에 없는 자리라, 누르면 그 벽 자신을 집는다(남쪽 면은 전처럼 그 앞 칸, `View3D._on_wall_aslant`). 바닥의 표시도 이 구도의 것이 따로 있다: 겨눔과 치유가 갈 사람과 일으킬 사람은 `AimMark3D`(꺾쇠와 납작한 고리 대신 도트로 그린 고리와 촉과 칸의 테), 불타는 땅은 `BurningGround3D`. 둘 다 예고에 자리를 비킨다(`warned.gdshaderinc`). 화살과 쇠뇌의 화살은 날아가는 것도 꽂힌 것도 `Stuck3D`가 네 배로 잔 도트로 그린다(`fine_arrow.gdshader`. 찍기: `tools/desk-check/fine_arrows`). 직업의 새 몸(`actors/tall/`)은 이 구도에서만, 그 직업의 판 `art/tall/<직업>.png`와 `.json`이 있을 때만 선다. 이 저장소에는 판이 없고(● R124) 넣지도 않는다(`.gitignore`): 없는 직업은 지금 몸 그대로다. 형식은 `tall_sheet.gd`의 머리말에 있다. 없는 동작은 서 있는 그림이 맡는다. 손에 든 직업의 무기는 판의 층이다(`back:iron`, `front:iron` 꼴. `TallActs.held`가 등급으로 고르고, 다른 것을 들면 빈손이다). 이단·보스·짐승·마을 사람의 그림도 같은 것(`WayShown.of`)으로 가는 쪽과 치는 쪽을 보고, 상인은 화면에서 손님이 선 쪽을 본다(`test_look_foes`)
- 넓은 던전의 그림(○ R112, `view3d/deep/`, 그림은 `game/art/deep/` 약 10 MB): `Deep3D`가 넓은 던전에서만 `Cave3D`를 대신한다(`Relics3D`, `Drips3D`도 없다). 배치는 월드의 칸과 시드에서 규칙으로 정하므로(`DeepPlan`) 어떤 지도도, 판 굴도, 놓은 횃불도 그려진다. 생성기가 판 곳의 벽은 다듬은 돌, 사람이 판 곳은 깨진 바위다. 16칸 묶음으로 다른 스레드에서 짓고(`DeepWork`, 스레드 넷: 더 많으면 도리어 느리다), 칸이 바뀌면 둘레의 묶음만 다시 짓고(한 칸에 0.1초 안), 나가도 마지막 던전 하나는 버리지 않는다(`View3D._delve_kept`, 그래픽 메모리 약 50 MB. 처음 짓는 데는 0.6초쯤 걸린다). 그래서 지상에서 던전 입구 30칸 안에 들면 미리 짓는다(`DeepAhead`: 칸의 사본으로 스레드 하나가 짓고, 나머지는 프레임마다 2 ms씩): 처음 내려가도 0.05~0.07초다. 미리 짓는 스레드에서는 `load()`를 부르지 않는다(메인이 그 스레드를 기다리는 중이면 둘 다 멈춘다). 처음 내려가는 손님은 던전을 내려갈 때 받으므로 전처럼 기다린다. 다시 지은 것이 처음부터 지은 것과 같아야 한다(`test_deep3d`). 남쪽 바위에 가리는 것 둘은 따로 보인다: 북쪽만 트인 바위의 광석은 눈에 보이는 모서리에 얹고(`DeepVeins._on_crest`), 계단 아치 뒤 바닥의 물건에는 바위에 창을 낸다(`Deep3D.behind_arch`). 사방이 바위인 광석은 전의 그림과 달리 보이지 않는다. 공격 경고는 여기서만 `DeepWarn`이 그리고(`DeepWarn.tells`이면 평면 그림이 경고를 뺀다) 때와 넓이는 규칙의 것을 그대로 읽는다: 그린 넓이가 맞는 넓이인지는 `test_deep_warn`이 본다. 칼 든 이단은 전처럼 바닥 경고가 없다. 싸움이 인물 위에 그리는 것(보스의 화살과 그 터짐, 떨어지는 돌, 성자의 방울)은 이 카메라에서만 `BossFightView.moved`로 제자리에 옮긴다: 그 층은 플레이어 키 높이의 평평한 한 장이라 옮기지 않으면 플레이어에게서 1.75배 멀리 보인다. **이 그림 파일들은 아직 저장소에 없다**(냇가 마을의 그림과 같이 마지막 회차가 정해지면 한 번에 넣는다). 파일이 없으면 전의 그림으로 돌아간다(`Deep3D.is_drawn`)
- 넓은 던전의 그림을 새로 받기: `python3 assets/concept/04-env/deep/src/bake.py <그림 작업 폴더> game` → 임포트. 그림, 소품 메시, 색표, 셰이더(`view3d/deep/`, `corners.gdshader`만 손으로 썼다)를 만들고 원본의 md5를 `made_of.json`에 적는다. 돌·바닥·소품을 놓는 규칙은 GDScript로 옮겨 쓴 것이라 이 명령이 고치지 않는다: `made_of.json`의 `by hand` 줄이 달라졌으면 그 원본의 달라진 곳을 `deep_*.gd`에 손으로 옮긴다
- 참나무 마을 주민(● R92): 농부는 처음부터, 여관 주인·대장장이·방앗간 주인은 자기 집이 선 뒤 보인다. 자리는 지상 시계만으로 정해져(`world/villagers.gd`) 저장도 전송도 하지 않고, 아무것도 막지 않는다. `Main.step_folk`가 화면(`world/villager_folk.gd`)을 움직인다. 보는 쪽 반원의 1.75칸 안에 있으면 F로 말을 건다(`FKey.villager`: 상인·상자·문·작업대·줍기 다음, 기도 탭 앞. 제단을 바라본 F는 제단의 것). 혼자 하는 판에서는 첫 말에 그날의 부탁을 하고, 물건이 가방에 있으면 다음 F에 건네고 은화를 받는다(`items/villager_talk.gd`, 표는 `Config.VILLAGER_REQUESTS`). 세션에서는 한마디만 하고 호스트에 아무것도 보내지 않으며 날짜도 넘어가지 않는다
- 정면 마을(2-2c, ● R68, R92 전에 만든 월드): 지도 가운데에 정면 마을이 박혀 있다(`world/village.gd`가 PLACEABLE 층에 18 건물·19 바닥·20 냇물을 찍고, `world/village_view.gd`가 그린다. 옛 그림 벌에서도 마을이 있는 월드면 그린다). 제단은 예배당 앞 마당, 시작 밭은 우물 앞 텃밭(빛 안에 다른 빈 땅이 없어서, 사람이 정함). 바닥(19)은 걸을 수 있고 물건도 내려놓을 수 있지만 밭·건설·설치는 안 되고, 제단·가방·상인은 놓였다 떠나면 19를 되돌려 둔다. 창고 상자는 빛 안이 아니어도 마을 안의 빈 땅이면 놓인다(`Storage.place_ok`, 마당의 빛 안에는 눈에 보이는 빈 땅이 없어서). 냇물(20)은 걷기만 막고 사격은 통과. 프로토콜 v16. 그림과 칸 배치는 `assets/concept/04-env/start-village/src/build.py --copy`로 다시 만든다(`game/art/village/`)
- 콘솔의 `EVENSONG_...` 줄이 기록이다. Godot 인자(`--quit-after` 등)는 `--` 앞에 쓴다

### 키

| 키 | 하는 일 |
|---|---|
| WASD / 방향키 | 걷기 (기도 중에는 답) |
| 마우스 + 좌클릭 | 조준, 든 것 쓰기 (누르고 있으면 반복). 물약은 마시기, 설치물은 놓기. 횃불을 들고 Shift + 클릭 = 여섯 칸 안의 마우스 밑으로 던져 세우기(`items/torch_throw.gd`, 켤 때마다 세 번 던질 때까지 든 이름 곁에 알려 준다. 필름은 `tools/desk-check/torch/`, 창 둘은 `torch_session/`). 세션에서는 요청 THROW가 칸을 싣고 호스트가 세운다(`SessionHost.torches`). 횃불은 들고만 있어도 둘레가 밝고 동료의 것도 보인다(`Player.torch_glow`: 보이는 것뿐, 어떤 규칙도 세지 않는다) 혼자 하는 판의 화살은 활을 당기는 동안 마우스를 따라가다가 떠나기 0.1초 전에 멈춘다(아처의 관통 화살과 부채 화살도. `actors/draw_aim.gd`). 끝에 멈추는 것은 마우스를 다음 적으로 옮기는 동안 화살이 끌려가지 않게 하려는 것이다. 세션의 화살은 아직 누른 순간의 겨눔으로 나간다. 견주려면 `--test-draw=off\|all\|near`(누른 순간 / 끝까지 / 45도 안), 넷을 나란히 찍는 필름은 `tools/desk-check/draw_aim/` |
| 우클릭 | 지은 조각 철거 |
| Q / E, 마우스 휠 | 핫바 왼쪽 / 오른쪽. 클래스 무기는 8번 칸 |
| X | 무기(부서진 것보다 성한 것 먼저) ↔ 마지막에 든 다른 것. 무기를 든 채 나무, 보이는 광맥이나 금이 간 벽, 다 자란 작물을 겨누면 거기 맞는 연장(`items/right_tool.gd`, R124: 핫바의 성한 것 가운데 가장 좋은 것. 없으면 전처럼 마지막에 든 것, 그것도 없을 때만 무엇이 없는지 한 줄). 보통 벽은 아무것도 부르지 않는다 |
| G / Shift+G | 고른 칸 내려놓기 / 반만 (R83) |
| Space | 대시. 휘두르기·마시기·스킬 동작 중에도 끊고 나간다(대시 캔슬) |
| F | 줍기, 던전 입구·계단, 상인, 창고(칸 클릭 = 옮기기, Shift+클릭 = 반, G = 가방의 재료를 같은 것이 든 이 창고와 곁의 창고로 모두, 패드 Y: `Storage.stow`, 세션에서는 `Storage.stow_at`(요청 STOW). 넣을 것이 없으면 같은 키가 던전에 늘 챙기던 만큼 꺼낸다: `items/loadout.gd`, 세션에서는 `Loadout.fill_at`(요청 FILL, 물건마다 하나), 그림은 `tools/desk-check/refill/`와 `refill_session/`. 늘 챙기던 회복 물약이 하나도 없으면 던전 문이 말한다: `Loadout.out_of`, 그림은 `before_down/`. 가방 칸 우클릭, 패드 LT = 그때 남겨 둘 것: `ChestPanel.stays`. C(패드 R3) = 입은 한 벌과 이 창고에 마지막으로 벗어 둔 한 벌을 통째로 바꾸고, 한 번 더 누르면 처음으로(혼자 할 때 입은 것 말고 상의가 두 가지 이상 든 창고면 누를 때마다 다음 상의로 돈다: `Suit.in_turn`. 새긴 재능이 다르면 다른 상의다. 다음 상의와 그 재주가 줄 밑에 보인다): `items/suit.gd`, 캐릭터 파일의 `"suit"`, 세션에서는 요청 SUIT. 벗어 둔 것이 없으면 줄이 없고, 쫓는 적이 가까우면 안 된다. 찍는 것은 `tools/desk-check/suit/`. 겨누기만 해도 안내 글 옆에 가장 많이 든 것 셋이 보인다: `Storage.most_of`, 세션에서도), 문. 다운 중 1초 = 포기, 다운된 동료 옆에서 누르고 있기 = 소생 |
| F 짧게 (제단 둘레 64px 안) | 기도 시작·참여(인도자가 시작) / 묵상 |
| F 2초 (제단을 겨눔) | 제단 들기, 들고 좌클릭 = 내려놓기 |
| Tab | 인벤토리, 작업대 2칸 안이면 그 제작 창. 열린 가방 칸을 클릭하면 손에 든 칸과 바뀐다(세션에서는 호스트의 답이 온 뒤에, `SWAP`), 핫바 칸은 든다. 갑옷에 Shift+클릭 = 바로 입기(세션에서도, 창고 앞에서는 옮기기, 상인 앞에서는 아무 일도 없다). 모루 곁의 안내는 내구가 절반 아래인 장비를 센다(`Gear.to_repair`. 던전 입구의 안내도 같다). 은 장비를 하나도 지니지 않고 만들면 불꽃과 종이 울린다(`Gear.first_silver`. 세션에서는 호스트가 만든 것이 가방에 온 때에, `Main._watch_made`. 이름 없는 첫 철 무기의 권하는 말도 같다). 가방에 모자란 재료는 그 제작대에서 4칸 안, 벽이나 문 너머가 아닌 창고에서 꺼내 쓴다(`Crafting.chests_near`·`plan`, 세션에서는 호스트가 꺼낸다: `SessionHost._craft`. 장비와 제단에 올릴 성유물은 꺼내지 않는다. 위쪽의 다음 할 일도 그 창고를 센다: `Main.count_with`). 재료·물약·건설 조각은 Shift를 누르고 만들면 다섯 번까지 한꺼번에 만든다(`Main.craft_many`. 세션에서는 지금 만들 수 있는 수만큼 차례로 부탁하고 호스트가 하나씩 만든다. Shift를 누르고 있으면 카드가 그 묶음의 횟수와 재료 합을 보인다: `Crafting.batch`. 제 등급의 재료가 떨어지면 상급으로 넘어가기 전에 멈춘다) |
| C / K | 손 제작 / 컬렉션 |
| 1 / 2 / R | 정체성 스킬 / 무기 스킬(클래스 무기를 들 때) / 시그니처 (3은 선택 스킬이다. 혼자 하는 판도 세션도 그 월드의 자기 쪽 셋이 연다(아래 "3번 칸의 문"). `--test-choice`면 처음부터 다 열려 있다(세션에서는 호스트의 깃발이 모두에게 듣고 손님의 것은 아무 일도 하지 않는다. 이 깃발이 저절로 넣은 첫 스킬은 저장하지 않는다). 제단 빛 안에서 컬렉션 창(K)으로 바꾼다. 고른 것은 월드 파일에 클래스마다 남는다. 호스트를 잃고 혼자 잇는 손님은 받아 둔 그 월드의 쪽대로다. 인도자의 장미창은 끝날 때 그 안에 쓰러진 동료 하나를 일으킨다: 금빛 고리가 일어날 사람, 잿빛은 빛이 못 닿거나 남은 목숨이 모자란 사람이다) |
| 4 | 회복 물약 마시기(● R124, 고르는 법은 ○): 무기를 든 채 가방 전체에서 모자란 체력을 채우는 가장 약한 것, 없으면 가장 센 것(`Potions.heal_slot`). 휘두르는 중이면 그 동작이 끝나고 마시고, 마시는 동안 또 누른 것은 세지 않는다. 스킬 줄 오른쪽 칸에 남은 수가 보인다(한 번이라도 가져 본 뒤부터). 세션에서도 듣는다: USE가 핫바 밖의 칸도 싣고, 호스트는 그 칸에 지금 회복 물약이 있을 때만 받는다(`SessionHost.run_frame`, 옮겨졌으면 손님에게 물약이 없다고 알린다). 남의 화면에는 마시는 동안 병을 든 손이 보인다(`Player.seen_id`). 필름은 `tools/desk-check/heal_key/`(혼자)와 `heal_key_session/`(두 창) |
| F9 | 지금 저장 |
| Esc | 일시정지(혼자면 멈춤, 세션은 계속) / 열린 창 닫기 |
| F5 / F6 | (디버그) 도구 묶음 받기 / 몸 동작 차례로 |
| F4 / F3 | 어둠(낮밤의 빛) 끄고 켜기 / 디버그 선 |

### 시험용 시작

자주 쓰는 것만 적는다. 전체 목록과 뜻은 `core/cli_options.gd` 맨 위 주석이다.

```bash
"$GODOT" --path game -- --class=miner --give=pickaxe,torch:10 --start-map=dungeon   # 던전 도착점에서
"$GODOT" --path game -- --class=paladin --test-at=63,56 --test-heretic=62,58 --test-select=8 --test-resource=100   # 이단 옆, 무기 들고 자원 가득
"$GODOT" --path game -- --class=cleric --test-at=63,49 --test-resource=100 --test-ally=paladin,archer,miner --test-pray=c,lc,c --test-no-spawns   # 봇 동료 셋과 기도
"$GODOT" --path game -- --class=archer --test-at-zone=0,0 --test-no-spawns --give=snare:4 --test-select=8   # 희귀 구역 한가운데
"$GODOT" --path game -- --class=paladin --test-at=63,56 --time=night --test-heretic=60,64/66,58/63,60/61,53/65,53 --test-heretic-kind=knife:elite,crossbow,firebomb,flagellant:elite,priest   # 밤, 이단 다섯 종류(정예 둘)
"$GODOT" --path game -- --spread-fast --test-at=20,34 --test-no-spawns --time=day   # 오염 확산을 빨리, 재 구역 사당 옆(시드 1)
"$GODOT" --path game -- --dungeon2   # 둘째 입구 앞(열림, `--test-altar-tier=0`이면 봉인), 호스트(`--host`)도 같다(2-4b). 던전 2 안은 `--start-map=dungeon2`(혼자 할 때만)
"$GODOT" --path game -- --boss2 --seed=3 --class=paladin   # 보스 2(타락한 성자) 방 문 앞, 1티어 장비로. `--test-boss-hp`·`--test-boss-attack=scatter|cross|slam`, 은 장비는 `--boss2-gear=silver`
"$GODOT" --path game -- --altar2 --class=paladin   # 1단계 제단 옆 성물 제작대 앞, 성자의 성유물과 은광석을 들고(Tab으로 2단계로 올리기, 오른쪽 모루에서 은 장비). `--altar2=call`은 두 보스를 잡은 뒤(다시 부르기)
"$GODOT" --headless --path game --script res://tools/boss2_bot.gd -- --gears=iron,silver --seeds=1,2,3   # 보스 2 앞의 한 사람: 클래스마다 승패·시간 표(`--boss=leader`면 이단의 지도자, `--hp`로 체력 바꿔 보기, 들고 갈 것은 `--potions`·`--herbs`·`--poison`·`--water`, 솜씨와 반응은 아래의 개 봇과 같음. 이 틀의 봇은 모두 `--classes=thief`를 받고, `--cancels`면 맞힌 뒤의 동작을 대시로 끊는다)
"$GODOT" --headless --path game --script res://tools/hound_bot.gd -- --where=night --gears=iron --seeds=1,2,3   # 개 셋 앞의 한 사람 (`--where=dungeon2|night`, 솜씨 `--hands=novice,ordinary`, 반응 `--react=20`, 물약 `--potions=3`, 약초사의 독 `--poison=3`)
"$GODOT" --headless --path game --script res://tools/pack_bot.gd -- --classes=archer --seeds=1,2,3 --where=room   # 이단자 무리 앞의 한 사람 (`--where=night|room`, 너비x높이의 닫힌 방에 가두려면 `--where=7x7`, 맞을 때마다 나아 시간만 견주려면 `--heal`, 스킬 하나만 쓰게 하려면 `--only=ground_slam`)
"$GODOT" --headless --path game --script res://tools/party_bot.gd -- --at=ambush --seeds=1,2,3 --taunts=guard   # 여럿이 한 아레나에서 (`--at=ambush|leader|saint|tomb`, `--party=paladin,cleric`): 팔라딘의 도발이 동료에게 붙은 적을 떼어 내는 횟수
"$GODOT" --headless --path game --script res://tools/hour_bot.gd -- --where=dungeon --minutes=20 --gears=iron --classes=paladin --seeds=1   # 쉬지 않고 싸울 때 닳는 무기와 갑옷, 잡은 수 (`--where=dungeon|dungeon2|night`)
"$GODOT" --headless --fixed-fps 60 --path game --script res://tools/day1_bot.gd -- --world=Day1 --no-save --bot=wait:1 --map=new --class=paladin --seed=1   # 다음 할 일의 줄만 따라가는 첫 하루: 줄마다 몇 분인지, 어디에서 멈추는지 (첫 던전에 들면 끝)
"$GODOT" --headless --fixed-fps 60 --log-file /dev/null --path game --script res://tools/days_bot.gd -- --days=6 --days-who=cares --world=Days --no-save --bot=wait:1 --class=paladin --seed=1   # 첫 며칠 동안 듣고 보는 말: 알림과 말풍선이 언제 뜨고 얼마나 읽혔는지를 `SIX` 줄로 적는다(엿새에 15~40분). --days-raise=6이면 엿샛날 저녁에 제단을 1단계로 올려 둘째 주를 잰다
"$GODOT" --headless --fixed-fps 60 --path game --script res://tools/soak.gd -- --soak=surface --soak-minutes=180 --bot=wait:1 --class=paladin --world=Soak --character=Soak --save-dir=<폴더>   # 소크: 실제 게임을 몇 시간(게임 시간, 약 13배 빠르게), 1분마다 객체·노드·메모리·프레임 시간 한 줄(`EVENSONG_SOAK sample`). `--soak=dungeon`은 채굴·보스·세 지도 오가기. `--soak=session`은 `--fixed-fps` 없이 실제 시간으로 `--host=<포트>`·`--join=127.0.0.1:<포트>`와 함께(네트워크 테스트처럼 다른 무거운 실행과 겹치지 않게)
```

- 낮밤(2-3, 세션은 2-4a: 호스트의 시계 하나, `--time`도 호스트의 것): `--time=day|dusk|night|dawn`은 그 시각에 멈춘다(`dusk` = 예전 저녁). `--time=<틱>`은 거기서 흐른다(낮 36000틱 + 밤 18000틱). `--screenshot`만 주면 `dusk`에 멈춘다(`--world`로 연 월드는 제 시각 그대로: 시각도 저장되므로)
- 날씨(12-26): 지상에 비·안개·바람이 왔다 간다. 월드의 시드와 날, 시각에서 계산하므로 저장도 전송도 하지 않는다(`world/weather.gd`. 세션은 호스트가 알린 시각과 틱에서 날을 센다). 비가 오는 동안 심은 작물이 젖는다(`Farm.rain`). `--weather=clear|rain|fog|wind`는 그 날씨로 고정한다. `--time`으로 시계를 멈추거나 `--screenshot`, `--bench`이면 맑다. 소리는 `tools/sfx/weather.py`가 만든다. 얼마나 자주·오래 오는지와 그림의 값은 모두 임시값이다
- 새 마을의 물소리(`SfxScene.water_at`, `STREAM_TILES`, `FALL_TILES`): 냇가 마을의 냇물과 폭포가 가까울수록 크게 들린다. 자리는 `VillageLand.to_stream`(두 냇물의 줄기만, 샘과 못은 고인 물)과 `to_fall`이 낸다. 제단 앞, 던전, 다른 마을에서는 들리지 않는다. 소리는 `uv run tools/sfx/water.py`가 만든다. 듣기: `--map=new --seed=8 --time=9000 --weather=clear --test-no-spawns --test-at=59,45`
- 순례길의 등불(`world/pilgrim_road.gd`, `world/pilgrim.gd`, 임시 이름): 제단 빛 밖에서 두 던전 입구까지 정해진 자리가 있고, 곁(4칸)에 등불 기둥이 서면 밝은 자리다(등불 하나는 가장 가까운 자리 하나만 밝힌다). 나흘마다(3일부터) 밤에 순례자가 셋씩 다 밝힌 구간을 따라 제단까지 걸어와 새벽에 그 구간이 아직 켜져 있으면 결정 하나를 두고 간다(던전에 있어도). 구간은 제단 빛이 가장 작을 때의 자리로 나누고, 빛이 커지거나 제단을 옮겨 빛 안에 든 자리는 빠진다. 자리와 등불은 지도에서 읽으므로 저장·전송하는 것이 없다. 혼자 하는 판에서만. 안쪽부터 이어서 다 켠 구간의 등불 6칸 안에는 적이 생기지 않는다(`PilgrimRoad.guards`를 `Arena.kept_quiet`가 묻는다. 던전 입구 3칸은 빼고, 걸어 들어올 수는 있다. 세션에서는 이것도 꺼져 있다(`Arena.road_on`). 쉼터 안에 생기지 않는 것은 세션도 같다). 보기: `--test-road=3 --time=42000`(밤, 제단 곁의 순례자), `--test-road=1 --time=9000`(낮의 자리 표시)
- 등불을 끄는 이단(`combat/snuffer.gd`, 임시 이름): 여드레에 한 번, 순례자가 두 번째 다녀갈 때마다 그 이틀 뒤 밤(행렬의 밤이면 그다음 밤, 처음은 9일째나 10일째)에 정예 하나가 던전 입구에서 나와, 순례길의 등불을 바깥쪽부터 하나씩 끈다. 켜진 등불이 넷 이상일 때만, 등불이 많은 길로 온다. 가는 동안 아무도 보지 않고, 맞으면 멈추고 싸우다가 3초 조용하면 다시 간다. 그가 끈 등불을 누가 다시 켜면 그 등불로 걸어온다: 여덟 타일 안이면 느낌표와 함께 곧장, 멀면 하던 등불을 마친 뒤에. 이때는 가는 길에 보이는 사람과 싸우고, 아무도 없으면 다시 끈다. 한 등불은 하룻밤에 두 번까지 끈다(그 뒤에는 켜도 오지 않고, 곁에서 켜면 돌아볼 뿐이다). 다 끈 뒤에는 여느 정예이고, 다시 켜면 또 온다. 저장하지 않는다(그 밤에 다시 연 월드에는 오지 않는다). 싸우는 동안에도 머리 위의 이름은 그대로다. 세션에서는 방장이 부르고, 지상에 아무도 없는 동안에는 그도 멈춘다. 보기: `--test-snuffer=6 --time=night`(새 지도는 첫째 길에 등불 자리가 둘뿐이라 `--test-altar-tier=1`과 함께)
- 꺼진 등불(● R124): `WorldData.PLACEABLE_LANTERN_OUT`(30)은 막지만 빛이 없다. 끄는 것은 그 칸의 편집 하나이고, 소리(`SfxEars`)와 알림(`Main._note_road`)은 기계마다 그 칸을 보고 낸다. `PilgrimRoad.Post.out`이 그 등불의 자리다: `lamp`는 비므로 `lit`, `guards`, 순례자에게는 어두운 자리이고, `wanted`에는 들지 않는다. F는 문과 같은 요청이다(`Building.toggle_door`, `FKey.Does.LANTERN`). 새벽에 모두 켜진다(`Morning.break_on` → `PilgrimRoad.relit`). 보기: `tools/desk-check/lamp_out/`
- 꺼진 등불의 다음 날(`world/lamp_night.gd`): `Main.step_road`가 밤에 보고, `Main._break_day`가 새벽이 등불을 켜기 전에 갈래(`LampNight.End`)를 정해 `VillagerTalk.Visit.night_end`에 준다. 말은 `NamesKo.NIGHT_ENDED`(임시), 하는 때는 `Visit.tells_of_night`. 이단처럼 저장하지 않고, 혼자 하는 판에만 있다. 시험은 `test_lamp_night`
- 쉼터(`items/shelter.gd`): 벽·바위와 닫힌 문으로 막히고 등불이나 횃불이 있는 바닥 25칸까지의 방에서 2초에 1씩 회복한다(제단 빛의 절반, 맞은 뒤 5초 멈춤은 같다). 벽 횃불도 불로 센다. 보스 방과 계단 곁 8칸, 지상의 던전 입구 곁 3칸은 안 된다. 쉬는 동안 방 가운데에 금빛 불빛이 켜진다(`light/hearth_light.gd`, 그림일 뿐). 등불처럼 낮밤을 따르므로 낮의 지상에서는 보이지 않는다. 맵만 읽으므로 저장·전송이 없고 세션에서도 된다. 칸이 쉼터 안인지는 `Shelter.holds(data, cell)`로 묻는다. 쉼터 안에도 적이 생기지 않는다(`Arena.kept_quiet`)
- 요리 셋(`items/meal.gd`, 값은 `Config.FOOD_RECIPES` 아래): 구운 고기, 버섯 수프, 냄비 스튜를 작업대에서 누구나 만든다. 날고기는 전처럼 물약과 같은 길로 바로 낫고, 이 셋은 시간을 두고 듣는다. 먹은 것은 `Player.meal`에 있어 맵을 옮겨도 이어지고 저장하지 않는다. `Vitals`에 두지 않은 것은 거기서 시계가 도는 동안 세션이 틱마다 상태를 보내기 때문이다. 듣는 것은 `Arena._altar_regen`이 센다. 세션에서는 호스트가 같은 규칙으로 먹이고 낫게 하지만, 손님의 화면에는 "든든함" 줄과 거절의 말이 아직 없다(전송 칸은 `PrayerEvent.Kind.FOOD`). 촬영은 `tools/desk-check/meal/`
- 마을에 사는 생물(`world/village_beasts.gd`): 이 월드에서 포획한 희귀 생물이 제단 빛 안에 종류마다 한 마리 산다. 그림일 뿐이라 때리거나 잡을 수 없고, 저장·전송하는 것이 없다(컬렉션, 시드, 날, 시계, 맵에서 나온다). 세션에서도 보인다. F로 쓰다듬고, 밤에 돌아오면 여우가 빛의 가장자리까지 마중 나오고, 빛 안에 들면 곁까지 다가와 잠깐 섰다가 함께 돌아간다(이 기기의 플레이어에게만). 보기: `--test-collection=5`
- 약초사의 준비: "다음 할 일"이 약초사에게만 회복 안개에 쓸 회복 약초 셋(`Main.LEADER_HERBS`, 한 번 쓸 만큼. 새 월드에는 모두 여덟 포기뿐이다)을 모으라고 한다. 지상에 있고 무기와 회복 물약 셋이 마련된 뒤에 나온다. 물약이 셋보다 적으면 다른 직업처럼 지도자의 줄이고, 그 아래의 흐린 말이 물약과 약초를 8초마다 번갈아 말한다(`Main.HINT_TURN_TICKS`). 그때부터 셋을 한 번 갖추면 다 써도 게임을 켠 동안에는 다시 말하지 않는다(`Main._herbs_had`, 저장하지 않음). 쓰러졌다 일어나면 모자란 것으로도 말하고(`Main.lacks`), 물약값을 셀 때 그 약초는 팔 것에서 뺀다
- 쓰다듬으면 따라온다(`VillageBeasts._follow`): 함께 사는 생물을 F로 쓰다듬고 걸어가면 20초 동안 걸어간 길로 따라온다. 두 칸(`MET_PX`) 앞에서 멈춰 돌아보므로 F가 닿지 않아 다른 F를 가로채지 않는다. 제단 빛 밖, 밭, 기도 자리에는 들어가지 않고 그 앞에서 기다린다. 시간이 다 되거나 길이 막히거나 싸움이 나면(맞거나 무기·스킬을 씀) 걸어서 제자리로 간다. 따라오는 동안 다시 쓰다듬으면 20초가 새로 시작한다. 곁에 그대로 서 있으면 전처럼 돌아보기만 하고, 마중 나온 여우는 하던 대로 함께 돌아간다. 올빼미는 낮에도 따라오는 동안 깨어 있다. 그림일 뿐이고 저장·전송이 없다. 세션에서는 기기마다 자기 플레이어만 따라온다. 보기: `tools/desk-check/follow/`
- 희귀 생물의 발자국(`world/rare_tracks.gd`): 아직 못 잡은 희귀 생물이 있으면 아침 2분 반 동안 제단 빛 바로 밖(반 칸, 트인 땅이 없으면 세 칸 반까지)에서 희귀 구역 쪽으로 발자국 다섯에서 여덟이 나 있다. 누구에게나 보인다. 방향만 알려 주고(구역에서 8칸 앞을 넘지 않는다), 그만큼 트인 땅이 없는 월드에는 제단이나 빛이 바뀔 때까지 없다. 못 잡은 종류가 날마다 번갈아 나온다. 시드, 날, 시계, 컬렉션, 맵에서 나오므로 저장·전송하는 것이 없다. 보기: `--time=600 --test-tracks`
- 제단 단계마다 나오는 희귀 생물(`Config.CREATURES`의 `tier`): 은빛 사슴과 재 올빼미는 제단 1단계부터 나온다. 그 전에는 등불 여우가 그 자리를 채워(`CREATURE_STAND_IN`) 구역에는 늘 셋이 있고, 자리마다 다시 나오는 때도 그대로다. 제단이 오르면 모두가 320 px 넘게 떨어져 있을 때 남는 여우가 자리를 내준다(`Creatures._take_back`). 전부터 있던 짐승은 그대로 산다. 저장하는 것은 없다: 제단의 단계와 있는 짐승에서 나온다. 0단계에는 아침의 발자국도 여우의 것이고, 컬렉션의 두 칸은 이름과 언제 나오는지만 보인다. 농부가 제단이 오른 다음 날부터 한 번 말한다(`tells_of_new_rare`). 필름은 `tools/desk-check/rare_tier/`
- 여우의 아침 길(`world/fox_way.gd`, `VillageBeasts._lead`): 아침 4분 안에 등불 여우를 쓰다듬으면 따라오는 대신 앞장서서, 그날 밖에 있는 것 하나(버섯 고리, 없으면 희귀 생물의 발자국)에 가장 가까운 빛 안쪽 칸까지 걸어가 15초 동안 그쪽을 보고 서 있다가 제자리로 간다. 사람보다 조금 느리고, 세 칸 반 넘게 뒤처지면 돌아보고 8초까지 기다린다. 아홉 칸 넘게 떨어지거나 싸움이 나거나 그것이 없어지면 바로 돌아간다. 갈 데가 없으면 전처럼 따라온다. 누가 쓰다듬었는지는 전송하지 않는다: 세션에서는 쓰다듬은 사람의 화면에서만 앞장서고 남의 화면에서는 제자리에 있다. 첫 단계의 빛은 좁아 두세 칸만 걷는다. 보기: `tools/desk-check/fox_way/`
- 올빼미의 밤눈(`VillageBeasts._watch`, `world/owl_watch.gd`): 해 질 녘이나 밤에 재 올빼미를 쓰다듬으면, 별이 떨어질 쪽의 빛 가장자리로 날아가 그쪽을 보고 앉는다. 떨어진 뒤에는 결정이 남아 있는 동안 그쪽을 보고, 줍거나 날이 바뀌면 제자리로 간다. 멀어지거나 싸우거나 던전에 다녀와도 그대로다. 별이 쏟아지는 밤에는 떨어지는 동안 고개만 돌리고, 다 떨어지면 남은 것 가운데 제단에 가장 가까운 것 쪽으로 옮긴다. 별이 없는 밤에는 한 번 둘러보고 전처럼 따라온다. 별의 자리는 떨어지기 시작할 때 정해지고(`FallingStar`), 그 전에는 쓰다듬을 때 같은 계산을 미리 한 번 하고, 그 칸에 더는 떨어질 수 없을 때만 다시 한다. 새 말, 저장, 전송 없음. 세션에서는 쓰다듬은 사람의 화면에서만 날아간다
- 생물이 보이는 자리(`Village.hidden`, `game/art/river_village/hidden.json`): 냇가 마을에 사는 생물은 두 구도(`MapCam.LAND`, `MapCam.MA`)와 제단 세 단계 가운데 하나에서라도 집, 좌판, 나무에 40% 넘게 가리는 칸에 앉거나 멈추지 않는다. 화면만의 규칙이라 저장, 전송, 싸움은 이 목록을 보지 않는다(그쪽은 `Village.covered`). 목록은 손으로 고치지 않는다: `layout.json`이나 마을 장면이 바뀌면 `game/`에서 `Godot --headless --path . --script ../tools/village/hidden.gd`로 다시 만든다(10초쯤, 저장소에 없는 `art/river_village/town/`이 있어야 한다). `layout.json`만 바뀌고 목록이 그대로면 `test_village_beasts`가 떨어진다. 장면만 바뀐 것은 시험이 모른다
- 던전의 토끼(`world/lost_hare.gd`, 던전에서 데려오는 것은 혼자 하는 판만. 마을에 사는 토끼는 세션의 모두에게 보인다: 월드 메시지의 `NetProtocol.WORLD_HARE` 한 비트이고, 뛰노는 것은 기기마다 따로다. 촬영 대본 `tools/desk-check/guides_session/`): 다섯째 날부터 던전 1의 빈 방 하나(지도자가 들여다보지 않고 길에서 덜 벗어난 방)에 토끼가 앉아 있다. F로 쓰다듬으면 걸어온 길로 따라오는데 사람보다 느리다(초당 48 px, 사람 72). 싸움이 나면 그 자리에 웅크리고, 여덟 칸 넘게 뒤처지거나 사람이 쓰러지거나 두고 나가면 그 자리에서 기다린다(게임을 껐다 켜면 제 방). 함께 계단을 오르면 그때부터 농부의 밭 곁에 산다(`WorldProgress.tales`에 `hare` 1, 저장 형식 그대로). 적은 토끼를 보지 않고 토끼는 맞지 않는다. 포획이 아니라 컬렉션에 들지 않는다. 시험 깃발 `--test-hare[=home]`, 촬영 대본 `tools/desk-check/lost_hare/`
- 들의 채집물(`world/wild_growth.gd`): 아침(날이 넘어가는 틱)마다 약초·버섯·돌이 갈래의 4분의 1까지 다시 난다. 처음 수를 넘지 않고, 밤 끝에 비가 온 아침은 버섯이 두 배다. 안개 낀 아침에는 버섯 여덟이 둥글게 돋는다(들의 버섯이 처음 수보다 많으면 없다). 제단을 들고 있는 아침에는 아무것도 나지 않는다. 자리는 시드와 날에서 나오므로 저장·전송되는 것은 칸의 값뿐이다. 지금은 혼자 하는 판에서만(세션에는 날이 없다)
- 두고 본 버섯 고리(`WildGrowth.kept`): 고리를 온전히 두면 다음 날 아침 한가운데에 흔한 약초 셋이 덤으로 돋는다(버섯은 그대로다). 두는 동안은 안개 낀 날의 다음 날마다 드물게 다시 돋을 수 있다. 아침 알림이 방향을 말한다. 어제가 안개였는지와 어제 고리가 났을 자리를 시드와 날로 다시 셈하므로 저장하는 것이 없다. 걸어 다녀도 고리는 망가지지 않는다. 보기: `--test-ring --time=day`(저장이 있는 월드에서는 한 일이 저장된다)
- 바람이 심은 싹(`WildGrowth.sown`): 오후나 밤에 바람이 분 다음 날 아침, 갈아 놓고 비워 둔 밭 한 칸에 싹이 하나 나 있다. 밭에 자라는 약초(회복, 버프) 가운데 하나이고 없으면 회복이다. 독초는 약초사만 심는 것이라(R37) 나지 않는다. 싹은 1단계로 나서 심은 씨(0단계)보다 한 단계 앞선다. 물 안 준 어린 작물(심은 씨도)이 있으면 새로 나지 않는다(시든 것은 막지 않는다). 비가 싹에 물을 주므로 돌보지 않는 밭도 한 포기씩 차오른다(바람 뒤 아침에 하나뿐이라 텃밭 10칸은 60일쯤). 농부가 바람 부는 날 귀띔한다(혼자 하는 판에서만). 보기: `--test-sown --time=day`(저장이 있는 월드에서는 한 일이 저장된다)
- 먼저 하는 인사(`world/villager_hello.gd`, `NamesKo.VILLAGER_HELLOS`): 그날 처음 네 칸 안으로 다가온 플레이어를 본 주민이 멈춰 돌아보고 한 번 폴짝하며 짧게 인사한다. 아직 듣지 않은 부탁이 있으면 부탁이 있다고 말한다. 주민마다 하루 한 번, 한 번에 한 사람(5초 사이). 이미 말을 건 주민, 벽이나 집 너머(냇물 너머는 한다), 춤추거나 비를 피해 뛰는 주민은 하지 않고, 플레이어가 맞거나 싸우거나 제단을 들거나 기도하는 동안에도 없다. 이 기기의 화면에만 있고 저장도 전송도 하지 않으며, 세션에서는 부탁이 없으니 인사만 한다. 보기: `--map=new --time=9000 --test-hello=farmer`(다른 주민은 `--test-altar-tier=2`)
- 말풍선의 자리(`world/speech_bubble.gd` `aside`): 말하는 이의 머리 위에 뜨되, 이 기기 플레이어의 그림을 가리게 되면 옆으로 비켜 선다(가까운 쪽, 화면 안에 자리가 있는 쪽). 인사, F의 대답, 순례자의 말이 모두 같다. 두 쪽 다 자리가 없는 좁은 창에서는 갈 수 있는 데까지만 간다
- 말풍선은 화면 가장자리의 흐림 위에 그린다(`View3D`의 `Cards3D.speech` 층, 자리는 `Cards3D.shown`): 어느 맵에서나 또렷하고 화면과 나란하다. 맨 위의 안내 줄과 핫바의 F 줄을 비킨다(`View3D.seen_px`). 머리 위에 자리가 없으면 발아래에 뜨고 꼬리가 위를 가리킨다(`SpeechBubble.no_room`). 필름은 `tools/desk-check/bubble`
- 옆으로 비킨 말풍선의 꼬리(`SpeechBubble.point_of`)는 말하는 이 쪽으로 기울고 조금 길어진다. 머리 위에 있을 때는 전처럼 곧게 내려온다
- 가져온 것을 알아보는 주민(`VillagerHello.brought`, `NamesKo.VILLAGER_BROUGHT`): 들은 부탁의 물건을 다 채워 들고 네 칸 안에 오면 그 주민이 인사할 때처럼 멈춰 돌아보고 폴짝하며 한마디 한다. 부탁마다 한 번이고, 다른 주민의 인사보다 먼저 하며 그날 그 주민의 인사를 대신한다. 부탁을 듣거나 F로 말을 건 때에 이미 다 가지고 있었으면 하지 않는다. 채웠다가 써 버려 모자라면 하지 않고, 다시 채우면 한다(이미 했으면 다시 하지 않는다). 부탁이 있는 혼자 하는 판에서만이고 저장하지 않는다. 보기: `tools/desk-check/hello/brought.gd`
- 부탁이 얼마나 모였는지(`VillagerTalk.Visit.gathered`, `Main._note_errands`, `NamesKo.errand`): 들은 부탁의 물건이 가방에 더 들어오면 어느 지도에서든 오른쪽 위 알림에 "농부의 부탁 · 회복 약초 3/5"가 뜬다. 부탁마다 알림 하나가 제자리에서 수만 바뀌고(`Hud.recount`), 다 모이면 " · 다 모았습니다"로 새로 뜬다. 부탁을 들을 때 이미 가진 것, 다 모은 뒤에 더 줍는 것, 쓰는 것에는 뜨지 않는다. 부탁이 있는 혼자 하는 판에서만이고 저장하지 않는다. 보기: `tools/desk-check/errand/`
- 줄 아래의 마을(`Main._row_under`, `VillagerTalk.Visit.calls`, `NamesKo.HINT_ASKS`·`HINT_LAMPS`): 새 월드의 둘째 날부터 지상에서 적이 곁에 없으면, "다음 할 일"의 아랫줄이 그날 아직 듣지 않은 주민의 부탁("농부의 부탁을 들어주면 은화를 받습니다")을 말한다. 밖에 나와 있는 주민만이고, 듣고 나면 그날은 사라진다. 등불을 켜는 날에는 그것이 먼저다("오늘 해 질 녘에 마을의 등을 켭니다": 농부에게 듣기 전과 해 질 녘). 물약과 약초의 조언보다 먼저 나오되 던전 입구가 화면에 보이면 그 조언이 먼저이고, 사야 할 것의 값(`Errand.advises`가 아닌 것)은 가리지 않는다. 저장도 전송도 없다
- 할 일이 다 끝난 뒤의 마을(`Main._village_says`): 제단이 2단계가 되면 "다음 할 일"이 끝나는데, 그 아래에 뜨던 주민의 부탁과 등불의 저녁도 함께 사라졌다. 이제 줄이 비면 그 말이 줄의 자리에 선다(지상에서, 적이 곁에 없을 때. 듣고 나면 그날은 사라진다). 보기: `--test-altar-tier=2`로 둘째 날부터
- 말과 이름이 겹치지 않게: 두 주민이 같은 물건을 부탁하면 알림 하나에 합쳐 센다(`VillagerTalk.Visit.errands`, "농부와 방앗간 주인의 부탁 · 통나무 4/7", 셋부터는 "농부 외 둘의 부탁"). 바라는 사람이 바뀌어도 같은 알림이 제자리에서 바뀐다(`Hud.recount`는 물건으로 찾는다). 말풍선은 한 번에 하나다: F로 말을 걸면 앞사람 것이 바로 사라지고, 스스로 하는 말(인사, 순례자, 춤의 한마디)은 누가 말하는 동안 기다린다(`SpeechBubble.anyone`). 춤의 한마디가 막히면 한 바퀴 더 돈 뒤에 나오고, 더 돌지 않으면 그날은 없다. 순례자는 1분에 한 번, 하룻밤에 네 마디까지다(`Pilgrim.SAYS_*`). 첫 이야기가 중간에 끊기면 말한 것으로 치지 않고 다음에 다가올 때 처음부터 다시 한다(`SpeechBubble.told`). 머리 위 이름은 주민, 순례자, 생물을 합쳐 하나만 뜬다(`Main._name_one`): F가 말을 걸거나 쓰다듬을 상대의 이름이고, 그런 상대가 없으면 가장 가까운 것이다. F의 상대가 말하는 동안에는 뜨지 않는다. F의 상대가 없어져도 몇 틱은 그 이름이 남고(`Main.F_NAME_TICKS`), 곁에 쓰러진 플레이어가 있어 F가 소생이면 상대로 치지 않는다. 세션의 다른 플레이어 이름은 그대로다. 하루를 통째로 돌려 뜨는 말을 모두 적는 대본: `tools/desk-check/day/`, 겹치던 장면: `tools/desk-check/overlap/`
- 창 곁의 알림과 말풍선(`Hud._keep_off_speech`, `SpeechBubble.on_screen`): 제작 창이나 컬렉션 창이 열리면 알림이 왼쪽 위로 옮겨 가는데, 그 줄이 주민의 말풍선에 겹치면 말풍선 아래로 내려선다. 말 한마디나 알림 하나가 새로 뜰 때 한 번만 정하고, 내려선 알림은 다 사라지거나 창이 닫힐 때까지 그 자리에 있다(읽는 도중에 튀지 않게). 아래에 자리가 없으면 제자리에 둔다. 보기: `tools/desk-check/notes_aside/`
- 창 곁의 말풍선(`SpeechBubble._fold`, `Hud.beside`): 오른쪽 위에 제작 창이나 컬렉션 창이 열려 말풍선이 그 창이나 카드 뒤로 들어갈 때는, 글을 더 좁게 접어 창의 왼쪽에 둔다. 창 바로 아래에 선 사람의 말은 발밑에, 카드가 거기까지 내려와 있으면 카드 밑에 뜬다. 창이 닫히면 원래 폭으로 돌아온다. 왼쪽의 자리가 `ROOM_LEAST`보다 좁으면(컬렉션 창에 카드까지 떠 있을 때) 접지 않는다
- 알림이 넘칠 때의 차례(`Hud.note`, `Hud._note_to_drop`): 다섯째 알림이 오면 부탁을 세는 중인 줄("부탁 · 통나무 3/7", `Hud.recount`)이 먼저 자리를 비우고, 없으면 제 시간 가운데 남은 몫이 가장 적은 줄이 비운다. 그래서 방금 뜬 10초짜리(성유물, 발소리)가 거의 다 읽은 4초짜리보다 먼저 사라지지 않고, 방금 뜬 4초짜리가 오래 떠 있던 10초짜리 때문에 사라지지도 않는다. " · 다 모았습니다"는 세는 중인 줄이 아니다. 비켜난 수는 다음에 주울 때 다시 뜬다. 첫 사흘을 봇으로 재면(12-30) 알림은 1분에 하나가 안 되고 넘쳐서 밀린 줄도 없다. 몰리는 것은 한 사건이 여러 줄을 낼 때(첫 지도자가 쓰러지면 셋과 기록)이므로, 급하지 않은 말은 `Hud.note_later`로 맡긴다: 조용해지면(`Hud.quiet`: 알림도 읽을 기록도 보스의 막대도 없음) 하나씩 뜬다. 그사이 뜻이 없어질 수 있는 말은 `Hud.note_while`에 글을 주는 함수로 맡긴다(빈 글이면 말하지 않고 버린다). 다음 할 일의 줄이 같은 말을 하면 알림은 내지 않는다(새 던전이 열린 곳, `Main._note_entrance2`: 그 줄이 비는 던전 1의 사람에게만 알림이 뜬다). 하루에서 가장 몰리는 두 순간(여덟째 날의 아침과 해 질 녘)은 `tools/desk-check/notes_count/`가 꾸며서 센다: 함께 뜬 줄, 글자, 읽는 데 걸리는 시간, 읽기 전에 사라진 줄
- 싸움 뒤로 미루는 알림(`Hud.calm`, `Hud.fighting`, `Config.NOTE_CALM_TICKS`): 192 px 안에 깨어 있는 이단이 있거나(`Breath.in_fight`) 보스와 싸우는 동안과 그 뒤 1.5초까지는(마지막 일격으로 찬 줄은 한 틱 뒤에 센다) 컬렉션, 처음 해낸 일의 이름, 땅 원소의 말, 제단과 사당을 부수라는 도움말을 띄우지 않는다. 끝나고 1.5초 동안 읽을 것이 없으면 오래된 것부터 하나씩, 사이마다 1.5초를 두고 나온다(`note_later`, `note_while`로 미룬 다른 말도 같다). 그사이 찬 컬렉션은 한 줄이다("컬렉션 · 첫 정예 외 둘 (5/35)", `NamesKo.entries_new`). 계단을 지나거나 쓰러져도 남아 있다가 나온다. 그 자리에서만 뜻이 있는 둘은 줄을 서지 않는다: 제단의 도움말(`NamesKo.PROMPT_NOTES_WAIT`)은 다른 읽을 것이 없을 때 제단 앞에서, 땅 원소의 말은 싸움이 끝나는 대로 지도자의 방 앞에서 뜬다. 경고(`warn`)와 지금 해야 할 말은 미루지 않는다: 새 알림이 싸우는 중에 뜰 수 있고 나중에 읽어도 되면 `note_later`를 쓴다. 화면마다 셈하므로 전송은 없다
- 주민이 같은 말을 덜 하게(`NamesKo.villager_brought`, `VillagerTalk.Visit.idle_again`): 부탁이 있을 때의 인사와 가져온 것을 알아보는 말은 주민마다 셋이고 날마다 돈다. 농부가 텃밭에 물 줄 데가 없었다는 말 둘(`FAVOUR_UNSOWN`, `FAVOUR_NO_DRY`)은 같은 말이 잇달아 나올 차례면 고마움의 말(`VILLAGER_THANKS`)로 바뀌고, 한 번 물을 주고 나면 다시 한다. 게임을 켤 때마다 처음부터이고 저장하지 않는다
- 컬렉션의 클래스 쪽(`items/collection.gd`, 표는 `Config.COLLECTION_ENTRIES`): 클래스마다 쪽이 있고 그 클래스가 한 일로 찬다(정화, 도발, 채굴, 치유, 조제 …). 창(K)은 자기 쪽부터 열리고 왼쪽 표나 좌우 끝에서 넘긴다. 새 줄은 표의 끝에 더하고, 한 일은 하는 자리에서 한 줄로 센다: `Collection.deed(사람, &"이름", 수, 적)`(적을 주면 줄마다 한 번만). 세는 것은 혼자 하는 판과 호스트뿐이다. 바닥날 수 있는 것(오염, 철)은 남은 것이 없으면 찬 것으로 본다(`settle`). 시험 중인 클래스의 줄은 `Config.COLLECTION_TEST_ENTRIES`에 둔다: 번호가 따로이고 전체 수와 베네핏에 들지 않으며 그 클래스에게만 보인다. 클래스 베네핏은 아처의 쪽 다섯에 켜진다. 호스트는 등록을 바로, 수만 는 것은 1초에 한 번 보낸다
- 컬렉션의 공용 쪽: 누가 해도 차는 줄 열이다. 토끼, 사슴, 짐승 열 마리에 작물 스무 칸, 정예 하나, 부순 사당이나 제단 하나, 부탁 다섯, 별똥별, 음식 셋, 다시 부른 보스 하나를 더했다(표의 끝 일곱 줄). `page`가 ""인 "deed" 줄은 클래스를 가리지 않고, `there`가 있는 둘(사당, 부탁)은 `Collection.settle`이 월드에서 읽어서 줄이 생기기 전에 한 것도 친다. `img`는 시트의 첫 그림(32×32)이다. 베네핏 "전체 5"와 "월드 8"은 모든 쪽을 함께 세므로 이 줄들도 센다
- 컬렉션 클래스 쪽의 2단계 줄: 아처 말고 네 클래스에 둘씩 더해 쪽마다 다섯이다. 하나는 어디서나(정화 열두 번, 기둥 셋, 불과 웅덩이 서른, 작물 마흔 칸), 하나는 타락한 던전에서만 센다(정예 셋, 뿌리 아가리 열, 치유 오백, 독에 쓰러진 적 열). `at`이 있는 줄은 그 지도에서 한 것만 세고(`did`의 `map`), 제단이 그 문을 열기 전에는 창에 검은 그림자와 이름만 보인다(`Collection.shut`). 설명은 `NamesKo.DEEDS`에서 줄의 `id`를 먼저, 없으면 `what`을 본다.
- 클래스마다의 혜택(`Collection.boon`, `NamesKo.BENEFITS`): 자기 쪽 다섯 줄이 차면 그 클래스가 하던 일이 달라진다. 아처는 화살 피해, 팔라딘은 맞아도 정화가 이어짐(쓰러지거나 움직이면 끊김), 광부는 땅 울리기가 40 px 안의 바위도 곡괭이처럼 침(`Mining.quake`: 지은 벽, 횃불 달린 벽, 보스 방의 벽은 그대로), 인도자는 치유받은 사람 발밑 24 px의 불과 웅덩이가 꺼짐, 약초사는 물뿌리개와 낫이 좌우 한 칸씩 더 닿음(`Farming.beside`). 켜지는 순간 한 줄로 알린다. 시험: `--test-collection=<클래스>`, 촬영: `tools/desk-check/boons`
- 3번 칸의 문(`Skills.choices_open`, `Main._look_door`, 세션은 `SessionHost._open_choices`와 `Skills.fill_choice`, ● R113·R124): 그 월드의 자기 쪽 세 줄이 첫 선택 스킬을 3번 키에 끼우고, 다섯 줄이면 둘째를 컬렉션 창(K)에서 고를 수 있다(`Config.CHOICE_OPENS`). 열린 수는 `SkillState.door`이고 -1은 문이 없는 판이다(깃발, 시프). 문이 열릴 때 월드의 그 클래스 칸에 첫 스킬의 번호를 적으므로 형식을 바꾸지 않고 월드에 한 번만 알린다. 그 전부터 줄이 찬 월드도 열 때 한 번 듣는다. 세션에서는 호스트가 열고 손님은 받은 쪽을 보고 같은 셈으로 안다. 촬영 `tools/desk-check/door`, 세션은 `third_session`
- 컬렉션 창의 혜택 줄을 가리키면(`CollectionPanel.pointed`, 패드의 틀도 그 줄에 선다) 그림의 카드 대신 그 혜택의 카드가 뜬다(`InfoCard.of_benefit`, 말은 `NamesKo.BENEFITS_DO`). 방향키로 그림을 옮기면 그림의 카드로 돌아온다. 3번 스킬 창의 머리는 `NamesKo.choice_head`. 보기: `tools/desk-check/collection_cards`
- 화살이 약해진 옛 월드(`Collection.arrows_dimmed`, `Main._say_arrows`): 클래스 쪽이 생기기 전에는 아무 줄 셋이면 아처의 화살이 세졌고 지금은 아처 쪽의 다섯이다. 그런 월드를 아처로 열면 알림이 월드에 한 번 뜬다. 옛 줄은 수가 0인 채로 등록되어 있어서 알아보고(지금 채우는 줄에는 수도 적는다: `_enter`), 알린 뒤에는 그 수를 채운다. 손님의 화면에는 뜨지 않는다. 다시 부른 보스는 "같은 적은 한 번"에서 새 적으로 센다(`Collection.meet_anew`)
- 여관 주인의 식탁(`world/village_tales.gd`, `Main.read_table`, `InfoCard.of_table`): 여관 주인의 부탁 일곱을 들어준 다음 새벽부터 여관 앞 식탁에서 F를 누르면 그날의 부탁이 카드 하나에 모두 뜬다(누가, 은화, 무엇을 몇 개, 가방에 있는 수, 이미 들어준 것. 둘이 같은 물건을 바라면 가방의 수를 나누어 센다). 본 부탁은 들은 것으로 친다: 바로 건넬 수 있고 모으는 수도 알림에 뜬다. F를 다시 누르거나 멀어지거나 창을 열면 닫힌다. 참나무 마을에서는 옛 식탁의 자리에 긴 식탁이 서고, 냇가와 가까운 마을에서는 그림이 바뀌지 않는다(`STAYS`). 가까운 마을의 식탁은 막힌 칸들 안쪽이라 그 앞의 막힌 두 칸에서 F가 된다. 막히는 칸은 늘지 않는다. 열두 번째에는 이야기가 끝나고 냄비 스튜 둘을 준다. 세션에서도 되고 저장·전송하는 것이 없다. 보기: `--test-altar-tier=1 --test-long-table`, `tools/desk-check/table/`
- 저녁의 냄비(`world/evening_pot.gd`): 마을에 사는 주민 모두의 부탁을 그날 안에 들어주면(두 명 이상 살 때, 제단 1단계부터) 해 질 녘에 제단 앞에 냄비가 걸리고 원소 결정 하나가 놓인다. 걸렸다는 알림은 행렬 같은 해 질 녘의 급한 말이 지나간 뒤에 뜨고, 그 전에 다가갔으면 뜨지 않는다. 새벽까지 냄비 곁(한 칸 반)에 다가선 사람은 저마다 한 번씩 수프 한 그릇의 효과를 받는다(누가 부탁을 들어주었든). 수프를 막는 다짐을 지키려는 사람은 다가가지 않으면 된다. 새로 보내는 것은 없다: 냄비는 기기마다 들어준 이와 시계로 알고, 결정과 수프는 호스트가 준다. 결정을 놓은 것은 그날의 표시(`WorldProgress.MARK_POT`)로 저장된다. 보기: `tools/desk-check/evening_pot/`
- 첫날 아침(`Villagers.welcome`): 새 월드의 첫날에는 농부가 제단 곁, 플레이어가 나타나는 자리에서 두 칸 반쯤 떨어진 곳에서 기다린다. 여덟 칸 안에서 먼저 인사하고, 그날의 부탁은 통나무다(`Config.VILLAGER_FIRST_REQUEST`). F로 말을 건 지 5분 뒤, 늦어도 그날의 7분에는 제 밭으로 걸어가고 그 뒤는 여느 날과 같다. 저장하거나 보내는 것은 없다: 날(1)과 그날의 제단 단계(0)로만 정해지고, 언제 밭으로 가는지는 기기마다 따로다(세션에서 그 몇 분은 화면마다 선 자리가 다를 수 있다). 날을 세기 전의 파일은 첫날로 열리지만 제단이 올라가 있으면 이런 아침이 없다
- 주민이 알아본다(`world/village_deeds.gd`, `NamesKo.VILLAGER_NOTICES`): 함께 사는 희귀 생물, 밝힌 순례길, 빛 밖의 쉼터, 버섯 고리, 거두지 않은 익은 밭을 보고 주민이 말한다. 새로 생긴 것은 다음에 말을 걸 때 바로(생물은 잡은 다음 날부터), 있던 것은 주민마다 사흘에 하나. 제단을 들고 있으면 말하지 않는다. 쉼터는 빛에서 40칸 안의 문만 보고, 월드를 열거나 지도가 바뀌면 가까운 문부터 한 틱에 하나씩 미리 봐 둔다(F는 둔 답만 읽는다). 같은 말은 하루에 한 번이다. 지도와 컬렉션에서 읽으므로 저장·전송하는 것이 없다
- 비 오는 날의 주민(`Villagers.keep_dry`): 비가 오면 밖에 있던 주민이 저마다 다른 때에 자기 문 앞으로 뛰어가 서 있고, 그치면 하던 하루로 걸어 돌아간다. 아침에 나오기 전부터 오던 비면 그칠 때까지 나오지 않는다. 문 앞에서도 말을 걸고 부탁을 건넬 수 있다. 비가 오는 때는 `Weather.rains`(시드와 날)에서 나오므로 저장·전송하는 것이 없다. 보기: `--weather=rain --time=day`
- 부탁의 답례(`items/village_favour.gd`): 부탁한 것을 건네면 은화 말고 하나가 더 있다. 농부는 마을 텃밭의 마른 밭 네 칸까지 물을 주고, 방앗간 주인은 내일 아침의 날씨를, 여관 주인은 가장 가까운 이단 사당이 있는 쪽을, 대장장이는 던전 계단에서 광석이 남은 쪽을 말한다(광부에게는 철, 다른 클래스에게는 구리). 쪽만 알려 준다. 알려 준 말은 그날 다시 말을 걸면 한 번 더 한다. 지금은 혼자 하는 판에서만(부탁이 그렇다). 보기: `--time=9000 --test-favour=farmer`(저장이 있는 월드에서는 한 일이 저장된다)
- 여관 주인과 대장장이도 지난번과 똑같은 답례 말이면 고마움의 말을 한다(`VillageFavour.lasting`, `VillagerTalk.Visit.same_again`, 농부의 두 말과 같은 규칙). 사당은 쪽이 바뀌거나 남은 수가 달라지면(들은 사당을 부쉈는데 같은 쪽에 또 하나가 있을 때) 다시 말하고, 광석은 쪽이나 종류가 바뀌면 다시 말한다. 고마움의 말을 한 날에도 사당이나 광석의 말을 물을 수 있다(다시 말을 걸면 여느 말, 한 번 더 걸면 그 말)
- 주민의 혼잣말(`VillagerTalk.Visit.remark`)은 지금 참인 줄 가운데 아직 안 한 것부터, 다 했으면 가장 오래전에 한 것부터 나온다(춤추는 날의 말은 그날 처음에 한 번 먼저). 이미 들은 말의 자리에도 선다: 부르는 말("부탁이 있어요")을 전에 들었으면 낮에, 할 일 아래 줄이 그 주민의 부탁을 가리키는 동안에만 혼잣말로 인사하고(`Main._may_remark`), 답례가 지난번과 같아 고마움의 말을 한 날에는 다음 말이 여느 말이고 그다음에 사당이나 광석을 말한다. F를 누르면 부탁부터 듣는 것은 그대로다. 고마움의 말(`NamesKo.VILLAGER_THANKS`, 주민마다 넷)도 같은 차례이고, 말풍선에 뜬 것만 한 말로 친다(`Visit.thanks`). 들은 것은 저장하지 않는다. 보기: `tools/desk-check/fresh_words`
- 주민의 이야기줄(`world/village_tales.gd`, 지금은 농부만): 부탁을 들어준 수(월드 파일의 TALE)만 보고 정해지므로 따로 저장하는 것이 없다. 3번이면 다음에 말을 걸 때 이야기를 시작하고, 7번이면 다음 날 새벽에 새 허수아비가 옛것의 자리에 서고 아침마다 그 곁의 걸어갈 수 있는 가장 가까운 칸에 씨앗 하나가 놓인다(회복과 버프가 하루씩 번갈아, 남아 있으면 더 놓지 않는다). 12번은 건네는 그때 이야기가 끝나며 씨앗 여섯을 준다. 자리가 없으면 부탁을 받지 않으므로 잃지 않는다. 어디까지 말했는지는 저장하지 않아서 껐다 켜면 지금의 이야기를 한 번 더 한다. 세션에서는 허수아비만 보인다. 냇가 마을의 옛 허수아비는 장면에서 메타 `of`와 자리로 찾고(`Town3D.scarecrow`), 못 찾으면 옛것을 두고 새것을 세우지 않는다. `--test-scarecrow`는 7번 다음 날 아침을 바로 만든다
- 대장장이의 이야기줄(같은 `VillageTales`): 8번(여관 주인의 것과 같은 아침이 되지 않게 하나 늦다, `VillageTales.LATER`) 다음 날 새벽에 대장간 앞에 새 숫돌이 선다. 옛 숫돌이 있는 두 마을에서는 그것과 바뀌고, 냇가 마을에는 새로 선다. 막는 칸은 어디서도 늘지 않는다(냇가 마을은 배치에 없는 막힌 칸을 열 때마다 되돌린다, `Village._is_stale`). 숫돌을 보고 F를 누르면(`FKey.Does.GRINDSTONE`, `Main.hone`) 하루 한 번 손에 든 무기나 연장이 다음 10번 닳지 않는다. 망치질과 같은 칸(`ItemStack.tempered`)이라 그 물건에 붙어 저장되고, 오늘 썼는지는 월드 파일의 그날의 표시(`WorldProgress.MARK_HONED`)에 남는다. 까닭이 있어 거절한 것은 그날의 한 번을 쓰지 않는다. 세션에서는 보이기만 하고 F는 거절한다. 12번의 선물은 등불 기둥 셋. `--test-grindstone --test-altar-tier=1`은 7번 다음 날 아침을 바로 만든다
- 방앗간 주인의 이야기줄(같은 `VillageTales`, 끝은 아직 없음): 7번 다음 날 새벽에 풍차 곁에 바람개비가 선다. 옛것이 없는 마을에서는 `NEW_AT`(마을의 칸)과 `RIVER_AT`에 자리를 적고, 칸을 막지 않는다. 보고 F를 누르면(`FKey.Does.PINWHEEL`, `Main.read_pinwheel`) 내일 아침의 날씨를 알림으로 말한다. 시드와 날에서 나오므로 저장할 것이 없고 세션에서도 된다. 바람개비가 선 뒤로 부탁의 답례는 모레 아침의 날씨다. 날개는 3D에서만 돈다(`Cards3D.WHEELS`: 몸의 자식이고, 바람이 셀수록 빠르다). 끝이 아직 없는 주민의 부탁 수는 11에서 멈춘다(`VillageTales.most`): 끝이 생긴 다음에 건네면 12가 되어 선물을 놓치지 않는다. `--test-pinwheel --test-altar-tier=2`는 7번 다음 날 아침을 바로 만든다
- 마을의 큰 부탁, 종루(`world/belfry.gd`, 혼자 하는 판): 네 주민이 다 이사 온 다음 새벽에 터를 잡는다(강가와 큰나무 마을. 냇가 마을에는 자리가 없어 시작하지 않는다). 네 단계이고, 단계마다 네 주민이 그날의 부탁 다음에 저마다 한 몫을 청한다(통나무, 널빤지, 구리 주괴, 은화). F로 몫 하나를 한 번에 건네고, 넷이 차면 다음 새벽에 한 단계 올라간다. 다 서면 해 질 녘마다 종이 세 번 울리고 던전에서도 들린다. 종은 알리기만 한다. 저장은 `WorldProgress.tales`의 수 하나(`belfry`: 단계 × 16 + 낸 몫의 비트)라 형식은 그대로다. 터는 집터 하나로 배치에 코드로 더한다(`Village.layout`). 모습은 아래의 "종루의 그림"이다(`VillageView.show_belfry`). 세션에서는 아직 시작하지도, 청하지도, 올라가지도 않는다(`Morning.break_on`의 `alone`). 혼자 할 때 터를 잡은 월드를 열면 손님의 화면에는 말뚝만 보인다. 촬영과 녹음은 `tools/desk-check/belfry/`
- 새 맵의 이름, 머리 위 막대, 피해 숫자는 화면 어디서나 같은 크기다: 그것들을 담는 그림(`Flat3D.above`)이 땅에 눕지 않고 카메라와 마주 보게 서고(`View3D._stand_over`, `Cards3D.stand`·`written`·`lies`·`up_of`), 그려지는 픽셀 하나에 텍셀 하나다. 글자의 점 하나는 1080 높이에서 4.6 픽셀에 가장 가까운 정수다(`MapCam.LETTER`, `letter()`. 1080p에서 5, `--scale=2`에서 2). `--test-words=<n>`은 정수로 만들지 않은 크기를 그대로 찍어 본다. 땅을 덮는 것(스킬의 터짐, 물약의 튐)은 그 자리의 땅만큼 커지거나 작아진다(`Cards3D.as_there`). 이름은 머리(`Cards3D.head`)나 발에 붙는다. 옛 맵의 그림은 전처럼 땅에 눕는다. 흐림이 켜져 있는 동안에는 판이 플레이어와 같은 깊이를 남기도록 둘로 나눠 그린다(`over_far`, `over_near`): 흐림은 그 자리에 적힌 깊이로 정해져, 먼 숲이나 가까운 덤불 위의 글자가 함께 뭉개졌다
- 땅에 그린 예고(`Flat3D.signs`)는 풀에 가리지 않는다: 그 앞에 선 풀·꽃·덤불은 예고가 지나는 도트만 비우고(`card.gdshader`의 `many`, 강 마을은 `town/told.gdshaderinc`를 쓰는 `Town3D.TOLD`), 마을 나무의 그늘은 예고 위에서 걷힌다. 나무·바위·집·사람은 그대로 가린다. 고침 전후를 한 판에서: `tools/desk-check/signs_clear`
- 건네는 손맛(`Takes3D.handed`, `Main._hand_over`): 부탁한 것을 건네면 물건이 손에서 주민에게 날아가고(많아야 셋), 받은 주민이 폴짝하고, 돈이 주민에게서 날아온다. 화면에만 있다. 촬영은 `tools/desk-check/hand/`
- 상인의 하루(`Config.SHOP_LANES`, `SHOP_DAY_BUYS`, `Shop.still_buys`): 상인은 일곱 갈래(돌, 버섯, 약초, 약제, 나무, 광물과 장비, 사냥감)마다 하루에 100닢어치까지(제단 1단계부터 200) 산다. 월드에 하나이고 새벽에 다시 찬다(`WorldProgress.bought`, 월드 파일의 SOLD). 한도에 걸친 마지막 하나는 제값에 사고, 묶음이 한도에서 멈추면 나머지는 가방에 남는다. 다 찬 갈래의 물건은 가방 칸이 흐려지고 값은 흐리게 남으며, 카드와 거절 말이 "내일 다시 삽니다"라고 한다. 세션에서는 아래의 "세션의 날"을 본다. 촬영은 `tools/desk-check/limit/`
- 세션의 날: 세션에서도 밤이 끝나면 월드의 날이 넘어간다(`SessionHost._step_day`, 위의 줄들에서 세션을 따로 말한 곳보다 이 줄이 먼저다). 호스트가 혼자 할 때와 같은 차례로 날을 넘기고(`WorldProgress.pass_time`) 아침에 나는 것(`world/morning.gd`)을 보통의 편집으로 놓는다. 손님은 받은 날과 시각에서 스스로 날을 세고(`SessionClient.day_at`, 뒤로 가지 않는다), 아침 알림은 편집이 다 온 1초 뒤에 자기 지도에서 읽어 말한다(`Main._look_for_morning`). 하늘은 월드의 날로 정해져 혼자 하던 월드를 세션으로 열어도 같다. 상인이 하루에 사는 돈은 모두가 나눠 쓰고 한 사람 늘 때마다 25% 는다(`SHOP_DAY_PER_PLAYER_PCT`). 숫돌은 사람마다 하루 한 번이고 호스트가 정한다(`SessionHost._hone`, 요청은 HAND의 주민 칸 비트 7). 누가 썼는지는 호스트가 클래스로 기억만 하고 저장하지 않는다. 부탁과 이야기, 순례길은 아직 혼자 할 때만이다
- 세션의 부탁(위의 줄들에서 부탁, 답례, 이야기를 "혼자 하는 판에서만"이라고 한 곳보다 이 줄이 먼저다): 부탁은 월드의 것이라 주민마다 하루 하나를 모두가 함께 들어주고, 먼저 건넨 사람이 은화와 선물을 받는다. 손님과 호스트가 같은 시드·날·그날 처음의 제단 단계에서 같은 부탁을 읽는다. 물건이 찬 채로 F를 누르면 HAND를 보내고(`Main._ask_hand`), 호스트가 가방과 날과 자리를 보고 받는다(`SessionHost._hand`). 자리는 마을이나 제단 빛 안인지만 본다(`VillagerTalk.may_meet`: 주민이 어디까지 걸었는지는 기계마다 조금 다르다). 답은 따로 없다: 그날 들어준 주민과 가방의 은화가 오면 주민이 고맙다고 하고, 은화 없이 들어준 것만 오면 다른 이가 먼저다(`_await_hand`, `_note_served`). 농부의 물은 호스트가 준다. 손님에게는 던전이 없어 대장장이가 광석의 쪽을 말하지 않는다. 호스트는 들어준 때마다 월드를 뒤에서 저장한다(`why=favour`): 은화는 손님의 파일에 남으므로, 호스트가 꺼져도 같은 부탁이 다시 열리지 않는다. 보기: `tools/desk-check/favour/`(창 둘)
- 세션의 요리: 먹은 것은 호스트가 듣게 하고, 시작하거나 다시 먹거나 쓰러져 끝날 때만 손님에게 FOOD 이벤트를 보낸다(`SessionHost._food_changes`). 손님은 끝나는 때를 호스트의 시계로 세어 "든든함" 줄과 거절의 말에 쓴다(`Meal.told`, `Meal.follow`). 스튜는 수프로 보낸다. 구운 고기와 수프는 따로 센다
- 싸움 중에는 요리를 먹지 못한다(`Meal.foes_by`, `Config.MEAL_FOE_TILES`): 열 칸 안에 쫓거나 치는 적이 있거나 보스가 깨어 있는 방 안이면 셋 다 거절한다(누구를 쫓는지는 가리지 않는다). 빛의 가장자리에서 기다리거나, 돌아가거나, 도움을 청하러 달아나거나, 제 길로 지나가는 적은 치지 않는다. 손님의 기계는 적이 누구를 쫓는지 몰라 치고 있는 적과 깨어 있는 보스만 스스로 알아보고, 나머지는 호스트가 거절하며 까닭을 알림으로 보낸다(`Note.MEAL_REFUSED`, `SessionHost._say_meal`). 이미 먹은 것은 이어지고, 날고기와 물약은 전과 같다. 까닭: 지도자의 매 사이에 구운 고기 셋을 먹으면 물약 셋의 60%만큼 도왔다(균형 재기, 12-30)
- 세션의 순례길(위의 줄들에서 순례자와 등불 길을 "혼자 하는 판에서만"이라고 한 곳보다 이 줄이 먼저다): 세션에서도 나흘마다 순례자가 오고, 밝힌 길에는 적이 생기지 않고, 아침 알림과 주민의 말도 같다. 호스트가 순례자를 걷게 하고(`SessionHost._step_day`) 떠난 틱을 월드 메시지의 끝에 적어 보낸다(`WorldState.set_out`, 0은 오지 않음). 그림은 기계마다 그 틱에서 스스로 그리므로 밤에 들어온 손님도 같은 자리의 순례자를 본다(`Pilgrim.follow`의 `from`). 보답은 새로 밝힌 구간에만 준다, 혼자 할 때도 같다: 그가 지나온 구간 가운데 전에 보답하지 않은 구간마다 결정 하나이고, 어디까지 보답했는지는 월드가 기억한다(`PilgrimRoad.thank`, `WorldProgress.road_place`). 보답할 구간이 없는 밤에도 제단까지 왔으면 은화 `Pilgrim.SILVER`닢을 두고 간다(결정을 주는 밤에는 은화가 없다). 은화는 월드에 남는 칸이 없어서, 손님은 순례자가 왔는데 새벽에 길의 칸이 그대로인 것으로 알림을 낸다(`Main._note_thanks`). 보기: `tools/desk-check/road/`(창 둘)
- 바람 부는 날의 풍차(`view3d/solids3d.gd`의 `SAIL_SPEED`·`SAIL_GALE`): 날개가 바람만큼 빨리 돈다. 화면에만 있다. 보기: `--weather=wind`와 `--weather=clear`에 `--time=day --test-altar-tier=2`
- 종루의 그림(● R126, `view3d/solids3d.gd`의 `TOWERS`·`BELL`·`BELL_AT`): 단계마다 모형 하나(말뚝, 터, 뼈대, 지붕, 다 지은 것)를 터의 가운데에 `SolidStage.make`로 세운다. 종은 다 지은 것에 `hang`으로 걸고, `SolidStage.strike`를 부르면 좌우로 흔들리다 멎는다. 모형은 `oak-village/src/belfry.py`가 만든다. 새 마을에서는 `view3d/tower3d.gd`가 같은 자리에 그 마을의 그림을 세우고(그림이 없는 빌드는 이 모형을 쓴다), 뒤에 선 사람을 비추는 표는 `view3d/town/veil.gdshaderinc`의 열째 줄이다. 찍기: `tools/desk-check/belfry`(짓는 차례와 소리), `tools/desk-check/bell_tower`(가까이에서, 옆과 뒤까지)
- 입구의 약초: 던전 1의 이단의 제단이 부서진 다음 새벽부터 던전 입구에서 여덟 칸 안의 깨끗한 풀밭에 회복 약초가 셋까지 돋고, 새벽마다 빈자리를 채운다(`WildGrowth.by_entrance`). 저장하지 않고 부서진 제단에서 읽는다. 들의 채집물과 따로 센다
- 되찾은 터(`world/reclaimed.gd`): 부순 이단 사당에서 두 걸음 안(13칸)의 오염을 다 씻으면 다음 새벽부터 되찾은 터 하나에 약초나 버섯이 셋까지 돋는다. 저장하지 않고 지도에서 읽는다. 들의 채집물과 따로 센다(`WildGrowth.short`). 곁에 서면 할 일 아랫줄에 남은 칸 수가 뜬다(`Main._ash_row`). 손님은 호스트의 고침이 어느 터에 돋았는지로 안다(`SessionClient.sprung`). 보기: `tools/desk-check/reclaimed/`
- 등불 켜는 저녁(`world/lamp_evening.gd`): 6일째부터 이레마다(순례자나 행렬의 날이면 다음 빈 날로 하루 이틀 미루고, 그다음은 미룬 날이 아니라 원래의 이레에서 센다. `LampEvening.due(시드, 날)`) 해 질 녘(마지막 45초)에 마을의 등이 저절로 켜지지 않는다. 등 곁에서 F로 켜고(`FKey.Does.LAMP`), 밤이 되기 전에 모두 켜면 다음 아침 약초와 버섯이 두 배로 돋는다(`WildGrowth.edits`의 `lamps`). 남은 등은 밤에 하나씩 저절로 켜진다. 저장하는 것은 모두 켰다는 표시(`MARK_LAMPS`)뿐이라, 켜는 도중에 껐다 켜면 처음부터 다시 켠다. 던전에 있으면 알리지 않는다. 꺼진 등의 그림은 큰나무 마을은 `VillageView.show_lamps`(빛)와 `Road3D.halo`(켠 등의 빛무리, 해 질 녘에만), 냇가 마을은 `Town3D.show_lamps`(빛, 빛무리, 유리 앞의 어두운 상자)가 맡는다
- 세션의 등불 켜는 저녁: 등은 월드의 것이라 모두가 나누어 켠다. 호스트가 그 저녁을 돌리고(`NetSession.lamps`, `SessionHost._step_day`), F는 요청이다(LAMP, 28번: 맵과 등의 번호, `SessionHost._lamp`). 남은 등과 처음 수, 모두 켰다는 표시는 월드 메시지 끝의 두 바이트로 간다(`LampEvening.word`). 손님의 그림과 소리와 알림은 그 말이 온 뒤에 바뀌고, 누가 켰든 지상에 있는 모두가 같은 것을 듣는다. 이미 켜진 등이나 밤이 된 뒤의 요청은 거절로 세지 않는다. 밤에 저절로 켜지는 차례는 저마다 시계로 셈한다. 나간 사람이 켠 등은 켜진 채이고, 늦게 들어온 사람은 남은 등만 본다. 시험은 `net_lamps`
- 주민도 등을 켠다(`world/lamp_help.gd`, 혼자 하는 판): 모두 켠 저녁이 넷이면(`WorldProgress.tales`의 `&"lamps"`, 세션에서 켠 저녁도 호스트의 수에 든다) 다음 저녁부터 주민마다 가까운 등 하나로 간다. 저녁이 시작될 때 지도와 주민의 계획(`Villagers.plan`)에서 한 번 셈하고(`LampHelp.errands`), 등은 시계로 켜진다(`LampEvening._help`). 걷는 것은 계획에 끼워 넣는다(`Villagers.light`). 보기: `tools/desk-check/lamps_together/`
- 세션에서도 주민이 등을 켜러 나온다: 호스트는 월드 메시지의 비트 하나(`NetProtocol.WORLD_HELP`)로 "오늘부터 나온다"만 알리고, 누가 어느 등으로 언제 가는지는 손님마다 같은 셈으로 얻는다(`LampEvening._follow`). 등이 켜지는 것은 손님에게는 늘 호스트의 말이다. 보기: `tools/desk-check/lamps_together_session/`
- 별똥별(12-26): 밤과 시각과 원소는 시드와 날에서 나오고, 떨어지는 칸은 떨어지기 시작할 때 정해진다(`world/falling_star.gd`). 떨어지는 틱에 호스트가 결정을 놓는다. 저장·전송되는 것은 그 물건뿐이다
- 별이 쏟아지는 밤: 월드마다 한 번, 9일째부터 처음 맑은 밤에 별 다섯이 제단 둘레에 흩어져 떨어지고 하나에 결정 하나를 남긴다(`world/star_shower.gd`, 별 하나는 `FallingStar`). 저장하지 않는다: 밤은 시드에서, 자리는 불러온 뒤에 다시 센다. 그 밤에 여느 별은 없다. 시험 깃발은 `--test-shower`
- 사슴 떼(`world/deer_herd.gd`): 14일째부터 이레마다 새벽에 사슴 여섯이 지도의 한쪽에서 들어와 들 세 곳을 거쳐 해 질 녘에 나간다. 쪽과 들은 시드와 날에서 나오고, 짐승은 `Creatures.list`에 여느 사슴과 함께 있다. 떼인지는 저장에 있는 `bound`로 안다(희귀하지 않은데 `bound`면 떼, `CreatureSim.of_herd`). 들의 사슴 수와 다시 나오는 때에는 세지 않는다. 하나가 놀라면 여덟 칸 안의 떼가 함께 뛰고 소리는 하나다. 혼자 하는 판에서만 온다(`DeerHerd.tell`은 `Main.step_creatures`만 부른다). 보기: `tools/desk-check/deer_herd/`
- 세션의 별이 쏟아지는 밤과 입구의 약초: 새로 보내는 것은 없다. 별은 저마다 시드와 제 지도로 다섯 자리를 셈하고(`StarShower.follow`), 결정은 호스트가 떨어진 틱에 물건으로 놓는다(`SessionHost.shower`. 호스트의 Main은 그것을 그대로 보인다). 손님의 지도가 늦어 한 자리가 어긋나면 그 결정에 빛기둥이 없을 뿐, 줍기와 컬렉션은 호스트가 보므로 그대로다. 던전에 다녀오면 자리를 다시 셈한다(`forget`). 입구의 약초는 새벽의 고침으로 가고, 손님은 던전 1의 제단이 부서졌는지 모르므로 입구 둘레에 셋이 한꺼번에 돋은 아침에 알린다(`Morning.look`, `BY_ENTRANCE`). 시험은 `net_stars`
- 세션의 사슴 떼(위의 사슴 떼 줄에서 "혼자 하는 판에서만"이라고 한 것보다 이 줄이 먼저다): 호스트가 날과 때를 떼에게 알려 주어(`SessionHost._step_creatures`) 세션에서도 온다. 손님은 짐승 묶음으로 떼를 보고, 어디 있는지는 호스트의 말(`Note.DEER_PASS`)로 새벽에, 또는 지상에 올라올 때 듣는다. 함께 뛰는 소리는 저마다 보이는 사슴 둘 이상이 한꺼번에 뛸 때 스스로 낸다(`NetCombat.deer_ran`). 보기: `tools/desk-check/deer_session/`
- 사슴 떼가 오기 전날의 말(`VillagerTalk.Visit.tells_of_deer`, `deer_tomorrow`): 여관 주인이 살면 여관 주인이, 아직이면 농부가 어느 쪽에서 오는지 하루 한 번 말한다. 별과 등불과 새 희귀 생물의 말 다음이다. 세션에서도 기계마다 스스로 셈한다. 보기: `tools/desk-check/deer_word/`
- 뒤처진 새끼 사슴(`world/lost_fawn.gd`, 혼자 하는 판): 셋째 떼부터 떼와 함께 오고, 떼가 둘째 들을 떠날 때 남는다. 따라오는 규칙은 던전의 토끼의 것(`LostHare._after_him`)이고 그림뿐이다(`CreatureView.FAWN`: 규칙의 표 `Config.CREATURES`에는 없다). 떼에 돌아가면 `DeerHerd.trusts`가 켜져 무기를 들거나 하나가 맞을 때까지 떼가 사람을 보고 놀라지 않는다. 저장하는 것은 없다. 보기: `tools/desk-check/lost_fawn/`
- 아침의 알림: "날이 밝았습니다"가 지나간 뒤 그 아침에 난 것(`Main._note_ring`: 고리, 고리의 약초, 입구의 약초, 이웃의 새 물건), 순례자, 등불 기둥을 만드는 법이 하나씩 나온다. 모두 `Hud.note_while`에 맡기고, 쪽은 말할 때 선 자리에서 셈하며(`Main._tell_of`), 기다리는 동안 다 캤거나 두 칸 안까지 다녀온 것은 말하지 않는다. 던전에 있던 사람은 순례자의 말만 먼저 듣고 나머지는 올라와서 듣는다. 호스트, 손님, 혼자 하는 판이 같다
- 들짐승(12-26): 참새 떼·토끼·사슴은 화면에만 있다(`view3d/wild3d.gd`). 사는 자리는 시드에서 나오고, 움직임은 컴퓨터마다 다르다. 그림은 `assets/concept/04-env/fable-surface/src/wild.py`가 그린다
- 줍는 손맛(`Debris3D.PICKED`): 들의 약초, 버섯, 돌을 주우면 그 자리에서 제 빛깔의 조각이 튄다(밭에서 거둘 때와 같은 튐). 월드의 편집을 보고 그리므로 세션에서는 남이 주울 때도 보이고, 아침에 다시 돋을 때는 튀지 않는다. 촬영은 `tools/desk-check/pick/`
- 줍거나 거둘 때의 조각(`Debris3D.taken`)은 괭이의 흙이나 물뿌리개의 물보다 높고 넓게 튀고, 제 빛깔을 흰 쪽으로 당긴다(`TAKEN_LIGHT`): 땅 위에서 묻히지 않게. 눈으로 고르기: `--test-bits=<밝기 0..1>[:<크기>]`
- 익은 밭의 참새(`Wild3D.ripe_fields`): 붙은 칸을 한 밭으로 보고, 익은 칸이 셋 이상이고 어느 칸 곁에도 아무도 없으면 한 무리가 내려앉는다(화면에 많아야 두 무리, 가까운 밭부터). 다가가거나 다 거두면 날아오르고, 앉은 칸만 거두면 남은 칸으로 옮겨 앉는다. 작물은 줄지 않고, 주민은 새를 쫓지 않는다
- 한낮의 참새 떼(`world/noon_flock.gd`, `Wild3D._go_up`): 5일째부터 아침에 돋을 약초 둘과 버섯 둘(`NoonFlock.KEPT`)이 낮의 4분 30초에 제단에서 16~50칸 떨어진 들의 한자리에 돋고, 그 위에 참새 떼가 내려앉아 몇은 높이 돈다. 모자란 수를 그때 다시 세므로 새 월드보다 많아지지 않는다. 약초든 버섯이든 한 가지가 둘 모자라면 오고(`PAIR`), 한낮에 둘이 안 될 것은 아침에 덜어 내지 않는다. 던전 입구의 약초(`by_entrance`)는 옮기지 않는다. 자리는 시드와 날에서 나온 후보에 같은 종류의 짝이 서 있는지로 다시 알아본다(`there`): 저장도 전송도 없고, 손님도 지도에서 읽는다. 알림은 하루 한 줄이고(`Main._note_flock`), 던전에 있으면 올라온 뒤에, 해 질 녘이 되면 하지 않는다. 보기: `--test-flock --time=17000`. 그림: `tools/desk-check/noon_flock/`
- 나무의 참새(`world/tree_birds.gd`, `Wild3D._to_trees`): 그날 뽑힌 나무 가운데 6~22칸 안에 약초나 버섯이 서 있는 것에 앉고, 도끼가 닿으면(`Wild3D.struck`) 그쪽으로 날아가 내려앉는다. 어느 나무에서 어디로인지는 시드, 날, 지도에서 나와 화면마다 같고, 마릿수와 자리는 기기마다 다르다. 손님은 쓰러뜨리지 않은 도끼질을 전해 받지 않으므로 화면에 보이는 도끼질(동작과 때와 선 자리)로 안다. 앉는 자리는 그 구도에서 그려지는 잎의 윤곽 맨 위에서 1픽셀 아래다(`Wild3D.Crown`: 잎 그림의 투명한 곳은 지나친다). 보기: `tools/desk-check/tree_birds`(자리만 찍는 것은 `seats.txt`)
- 한낮에 생기는 부탁(`VillagerTalk.late`, `Visit.waits`): 부탁하는 주민이 셋 이상인 날(제단 1단계부터)에는 그 가운데 하나가 낮의 5분 30초에야 부탁을 떠올린다(`LATE_AT`). 누구인지는 시드와 날에서 나오고 날마다 돌아가며, 그날의 물건이 가까이서 구하는 것(`LATE_ITEMS`)인 주민만이다. 그런 주민이 없으면 모두 아침에 부탁한다. 그 전에는 `Visit.open_request`가 null이라 인사, F, 할 일의 아랫줄이 말하지 않고, 식탁의 카드는 "아직 없습니다"라고 한다. 때가 되면 아랫줄이 그 주민을 가리키고, 이미 인사한 주민도 다시 부른다(`VillagerHello.forget`). 호스트는 시계를 보지 않고 받는다. 저장도 전송도 없다. 아침에 부탁을 찾는 시험이나 대본은 `--time=21000`처럼 그 뒤의 때를 쓴다. 그림: `tools/desk-check/late_request/`
- 새 캐릭터의 키 안내(`ui/first_keys.gd`): 이번에 만든 캐릭터에게만, 막대 밑에 걷기·공격·대시의 키를 한 줄씩 보인다. 한 번 하면 0.7초 금빛이 되었다가 그 줄만 사라진다. 바꾼 키와 패드의 이름을 따르고, 효과·쉼터·창·우두머리 막대가 있으면 비켜 준다. 화면에만 있고 저장하지 않는다(다시 켜면 나오지 않는다). 봇의 판에는 없다. 촬영은 `tools/desk-check/keys/`(저장 폴더를 새로 주어야 새 캐릭터가 된다)
- 첫 한 시간의 말: 광석이 든 벽을 곡괭이 없이 치거나 F를 누르면 무엇으로 캐고 누가 파는지 말한다(`Mining.unmined`, `Main._say_ore`: 친 것은 10초에 한 번, 이단이 곁에 있으면 조용히). 다른 플레이어 가운데 광부가 없으면 모루의 줄은 상인과 값만 말한다(`Main._digger_about`). 은화가 처음 모자랄 때 한 번, 가방에서 가장 돈이 될 것으로 파는 법을 말한다(`Main.best_to_sell`). 촬영은 `tools/desk-check/words/`
- 지도자 앞의 한 단계(`Main.weapon_wanted`, `NamesKo.NEXT_WEAPON`): 모루 다음의 목표 줄이 자기 클래스의 1단계 무기를 마련하라고 한다. 그 무기나 더 나은 것을 가진 적이 있거나, 이번에 켠 뒤 깨어 있는 지도자의 방에 있었거나, 지도자가 쓰러졌으면 건너뛴다. 그 방에서(나온 뒤 10초까지) 처음 쓰러졌다가 일어나면 들어갈 때 없던 것(철 갑옷, 회복 물약)을 한 번 말한다(`Main._watch_leader`)
- 지도자에게 가져갈 물약(`Main.LEADER_POTIONS`): 가방의 회복 물약이 셋보다 적으면 지도자를 시키는 줄의 아랫줄이 셋쯤 챙기라고 권한다(`NamesKo.HINT_POTIONS`. 세지 않고, 등급은 가리지 않음. 지상에서만, 지도자의 방에서 나온 뒤 10초는 말하지 않음). 쓰러진 뒤의 말은 들어갈 때 없던 것 하나씩이다: 물약이 셋보다 적었으면 물약, 물약은 있었고 갑옷이 없었으면 갑옷, 저마다 켤 때마다 한 번(`Main.lacks`)
- 목표 줄 아래의 흐린 한 줄(`Main.Errand`, `Hud.next_hint`): 목표가 상인의 것이면(철광석, 구리광석, 1등급 무기, 회복 물약) 하나의 값과 가진 돈을 적는다. 모자라면 가방에 팔 것이 몇 닢인지, 그래도 모자라면 가장 가까운 벌이 하나(도끼가 있으면 나무, 없으면 약초). 물약은 없이 가도 된다고 한다. 상인의 것이 다 팔렸으면 떨어뜨린 가방의 자리를 먼저, 없으면 몇 분 뒤에 다시 들어오는지를 말한다(손님은 때를 몰라 "곧"). 모루의 철광석을 기다려야 하면 나머지 재료, 상인의 무기, 지도자를 먼저 시키고, 들어오면 모루로 돌아온다. 첫 던전의 줄은 지상에서 입구가 화면 밖일 때만 플레이어에게서 본 방향을 붙인다(`Main._way_down`). 저장도 전송도 그대로
- 언제 익는지 보이는 밭(`Farm.ripe_in`·`wet_for`, `NamesKo.crop_grows`): 젖은 채 자라는 작물을 바라보면 핫바 위에 "익기까지 1분 40초"가 나오고, 물이 그보다 먼저 마르면 " · 물은 20초"가 붙는다(10초 단위로 올림, 임시). 비가 오는 동안에는 물을 말하지 않는다. 시든 작물에는 없다. 밭의 시계는 세션에서 호스트만 알아서 지금은 혼자 하는 판에서만. 누를 키가 없는 말이라 `Hud.show_prompt("", 말)`로 키 없이 띄운다. 보기: `tools/desk-check/ripe/`
- 마을 안의 참새(`Wild3D.by_houses`): 냇가 마을은 땅이 모두 마을 바닥이라 풀밭에 사는 참새가 마을 안에 없었다. 그런 마을에서는 주민의 길과 집터를 뺀 바닥에도 앉는다(월드마다 세 무리쯤, 다른 마을은 그대로). 날아간 뒤 100초쯤 지나고 곁에 아무도 없으면 다시 날아와 앉는다. 이 지도에서 생활의 기능이 저마다 자리를 얻는지는 `tests/test_life_new_map.gd`가 본다
- 춤추는 저녁(12-26): 월드의 시드와 날에서 정해지는 맑은 저녁에 큰나무 마을 주민이 제단 둘레를 돌며 춤춘다(`world/feast.gd`, 길은 `Villagers.plan`의 `ring`). 저장도 전송도 하지 않는다. 셋이 안 되거나 제단이 옮겨졌거나 둘레에 무엇을 지으면 없다. 꽃잎은 `view3d/feast3d.gd`, 곡은 `tools/sfx/feast.py`가 만들고 시계에 맞춰 흐른다. 보기: `--seed=8 --time=37200 --test-altar-tier=2 --village=near --no-save`
- 함께 추기(`world/dance_along.gd`): 주민이 도는 쪽으로 고리 위를 같이 걸으면 내 캐릭터도 박자에 맞춰 폴짝이고, 한 바퀴의 일곱 할을 넘게 따라 돌면 쉬는 박자에 빛이 한 번 더 일고 하루 한 번 주민 하나가 말을 건다. 새 키는 없다. 그림만 움직이고 자리와 판정은 그대로다. 맞았거나 무기·도구를 쓰거나 구르면 5초 쉬고, 패널·기도·제단을 든 동안에도 없다. 이 기기의 화면에만 있고 세션에서도 된다(남의 폴짝임은 아래 줄). 보기: `--seed=8 --time=37200 --test-altar-tier=2 --village=near --no-save --test-dance`(`=<px>`는 폴짝이는 높이)
- 세션에서 함께 추기(`Main._step_dance_too`): 남의 폴짝임도 보인다. 화면마다 그 사람의 걸음으로 같은 판정(`DanceAlong`)을 돌리므로 보내는 것도 저장하는 것도 없다. `--only=net_life`가 호스트와 손님을 띄워 줍기의 조각, 먼저 하는 인사, 폴짝임이 화면마다 어떻게 보이는지 본다(`tests/fixtures/life_driver.gd`가 창 없는 게임에 3D 그림을 넣고 적는다)
- 심고 자라는 손맛(`view3d/grows3d.gd`): 씨를 심으면 그 칸에서 흙이 조금 튀고, 작물이 한 단계 자라면(바람이 심은 싹도) 낮은 데서 솟았다 가라앉고, 다 익으면 잎빛 조각이 튄다. 화면에만 있고 지도가 바뀌는 것만 보고 그리므로 세션에서도 모두에게 보인다. 밭 전체가 한 틱에 자라도 칸마다 0.5초 안에서 조금씩 늦게 솟고, 화면에 보이는 칸 가운데 가까운 40칸까지만 솟으며 잎은 12칸까지만 튄다. 월드나 지도를 막 받은 1초 동안은 하지 않는다. 보기: `tools/desk-check/grow/list.txt`
- 정예가 하나 나오면 그 맵에서 30초(`HERETIC_ELITE_REST_TICKS`)는 정예가 없다. 남은 쉼은 월드 파일에 남고(형식 7), 그것이 없는 옛 파일(형식 1~6)의 맵은 30초를 처음부터 쉰다. 까닭과 벌이의 셈은 docs/design/foes.md 5
- 던전 1의 정예 다섯에 하나는 돈과 결정에 철광석 하나를 더 떨군다(`Arena.iron_on`, `Config.ELITE_IRON_ONE_IN`, 세는 이름 `elite_iron`). 지상과 던전 2에는 없다
- 매복 방(`combat/ambush.gd`, `Config.AMBUSH*`): 방은 `world/quiet_rooms.gd`가 만들어진 던전에서 시드로 고른다(막다른 방부터. 지도자나 성자가 제자리에서 보는 방은 매복도 예배도 무덤도 아니다). 가운데를 밟으면 들어온 쪽에서 한 물결이 오고 마지막 하나가 정예다. 던전 2는 여섯이 한꺼번에, 3초 뒤에 여섯이 더 온다(`AMBUSH_TOGETHER`): 개는 서로 다른 쪽에서 들어와 더 자주 덤비되 한 사람에게 셋까지만 한꺼번에 예고하고(`HereticSim.fierce`, `crowd`, `Arena._has_turn`), 뿌리는 방 안의 오염된 바닥에서 솟는다(바닥을 정화해 두면 그 자리에 개가 온다)(`--test-room=ambush|ambush2`가 그 방에서 시작한다. 정예가 나오지 않는 얕은 방이면 결정을 지닌 보통 이단). 오는 차례는 던전마다 셋이다(`Config.AMBUSH`와 `AMBUSH_OTHERS`): 그 월드가 그 던전의 매복을 처음 이긴 날까지는 첫째이고, 다음 날부터 셋이 날마다 돈다(`Ambush.order_on`). 먼저 오는 적과 알리는 말이 다르다(`--test-room=ambush:1` 꼴로 본다). 처음 이긴 날만 월드 파일의 TALE에 남는다(`Ambush.KEYS`)
- 예배 방(`combat/chapel.gd`, `Config.CHAPEL_*`, 던전 1, 글 셋은 `Note.CHAPEL_*`로 16칸 안의 사람에게만): 사제와 셋(사람이 둘 늘 때마다 하나 더)이 등을 돌리고 기도한다. 맞거나 가까이 가기 전에는 아무도 보지 못한다. 처음 보인 때부터 12초 안에 사제가 쓰러지면 나머지가 기절하고, 끝나면 모두 보호막을 두른다. 기도가 온 만큼 사제 머리 위의 후광(`actors/prayer_halo.gd`, 행렬의 사제도 같다)이 차오른다. 그 방 바닥에는 다른 적이 생기지 않고, 정예의 쉼은 사제가 쓰러질 때 시작한다. `--test-room=chapel`이 그 방 문 앞에서 시작한다. 저장하지 않는다
- 알리러 뛰는 자(`combat/runner.gd`, `Config.RUNNER_*`, 던전 1, 글은 떠난 자리에서 16칸 안의 사람에게만): 20초 안에 가까이에서 둘이 쓰러지고 깬 이단이 보통 단검 하나뿐이면, 1.25초 소리친 뒤 아직 아무도 못 본 가장 가까운 이단에게 뛴다(걸어서 60칸까지, 머리 위에 "!"). 닿으면 그 둘레 12칸의 이단이 뛰기 시작한 자리로 오고, 잡으면 아무도 오지 않는다. 막히거나 20초가 지나면 돌아와 싸운다. 싸움마다 한 번이고 불려 온 이는 뛰지 않는다. 정예, 매복, 예배 방의 적은 뛰지 않는다. `--test-room=runner`가 둘이 막 쓰러진 싸움에서 시작한다. 저장하지 않는다
- 지도자의 잠(`BossFight.wakes_within`, `Config.BOSS` wake_px, 던전 1): 방에 들어서는 것만으로는 깨지 않는다. 발에서 세 칸 안에 들거나, 때리거나, 그의 기둥을 치면 깬다. 자는 동안은 등을 돌리고 서고(`BossView.show_sim`) 불과 빛이 불씨로 낮아지며(`BossView.fire`, `Config.BOSS_FIRE_ASLEEP`, 성자의 후광도), 그 방 바닥에는 다른 이단이 생기지 않는다(`BossFight.sleeps_at`: 거기 선 이단과 싸우다 깨우는 일이 많았다). 그의 방을 지나야만 제단에 가는 월드가 있어서다. `--test-boss`로 세운 지도자와 성자는 방에 들어서면 깬다
- 짐을 진 자(`combat/hauler.gd`, `Config.HAULER_*`, 던전 1): 하루에 한 번, 짐을 진 이단 하나가 던전 안쪽에 서 있다. 아홉 칸 안에서 누구를 보면 짐을 고쳐 메고(0.4초) 정해진 방의 끝까지 걸음보다 빠르게 뛰고, 거기서 땅을 파고 숨는다(흙이 튄다). 숨기 전에 쓰러뜨리면 철광석 셋을 떨군다. 앞을 막거나, 파는 동안 세 칸 안으로 다가가거나, 도발하면 돌아서서 단검처럼 싸운다. 길은 `Hauler.ways`가 시드로 셋까지 고르고 날마다 돌아간다(막다른 방부터. 지도자 방, 매복 방, 예배 방은 지나지 않는다. 그래서는 길이 하나도 없는 월드만 매복 방을 지나거나 거기서 서고 숨는다. 매복은 그가 아니라 사람에게 튀어나온다). 잡았든 놓쳤든 그날은 끝이다(`WorldProgress.MARK_LADEN`). 상한에 들지 않고 저장하지 않는다. 세션에서는 호스트가 세우고(`SessionHost._mark_the_day`), 짐은 적 기록의 종류 바이트 맨 윗비트(`NetProtocol.KIND_LADEN`), 달아나는 표시는 도발의 자리로 간다. 알림은 그 던전에 있는 모두에게 가고, 멀리 있는 사람에게는 어느 쪽 몇 칸인지도 말한다. `--test-room=hauler`가 그가 보이는 자리에서 시작한다
- 첫 방문(`combat/first_visit.gd`, 던전 1): 그 월드에서 처음 내려간 동안에는 짐을 진 자, 매복 방, 예배 방의 일이 하나씩 온다. 하나가 시작되면 나머지는 그것이 끝나고 20초를 기다린다(끝나지 않는 일은 90초까지만 센다). 이미 서 있는 이들은 아무도 본 적이 없을 때만 치웠다가 평소처럼 다시 놓고, 그동안 누가 들어가 있는 매복 방은 모두 나갔다가 다시 들어와야 발소리가 난다. 무엇이든 시작된 방문에서 모두 올라오면 끝이고, 월드에 이름 붙은 수(`WorldProgress.tales`의 `below`)로 남는다. 월드를 받지 않은 아레나(봇, 시험)에는 없다
- 금 간 천장(`combat/loose_roof.gd`, `Config.ROOF_*`, 던전 1): 굽이와 갈림길에 많아야 세 곳, 천장에서 흙이 줄줄 새고(`view3d/crumbs3d.gd`) 바닥에 그늘과 떨어진 돌이 있다. 자리는 `LooseRoof.sites`가 시드로 고른다. 큰 스킬(클래스마다 하나씩은 있는 `SHAKERS`, 화살비와 낙석, 3번 칸의 스킬 모두)이나 적의 불 병이 한 칸 안까지 닿으면 1초 뒤에 떨어진다. 원 안의 사람은 20을 잃고(지도자의 기둥과 같은 값, 같은 예고), 적은 정예도 체력의 절반을 잃고 기절한다. 5분 동안 돌무더기로 있다가 다시 금이 간다(던전에 아무도 없는 동안은 세지 않는다). 무엇을 지은 자리는 떨어지지 않는다. 저장하지 않는다. 세션에서는 호스트가 STRIKE 이벤트의 종류 `NetProtocol.STRIKE_ROOF`로 알리고, 늦게 온 손님도 그것으로 돌무더기의 나이를 안다. 그 아래에서는 "동료의 스킬에는 다치지 않습니다"가 뜨지 않는다. `--test-room=roof`가 그 앞에서 시작한다. 사진: `tools/desk-check/loose_roof`
- 오늘의 표적(`combat/day_mark.gd`, `Config.DAY_MARK_*`, 던전 1. 세션에서는 호스트가 세운다): 대장장이나 여관 주인이 "아무 결정"을 부탁하는 날이면 아침부터 정예 하나가 정해진 자리에 서 있고, 부탁하는 말이 방향과 재주를 알려 준다(`NamesKo.VILLAGER_MARKS`). 자리는 `QuietRooms.marks`가 깊은 바닥에서 고른 많아야 다섯 곳을 결정 부탁마다 하나씩 돌고(`VillagerTalk.crystals_asked`), 종류와 재주는 시드와 날로 정한다(`DayMark.of`. 혼자서는 아무도 해치지 못하는 사제는 뺀다). 하루에 하나이고, 정예의 쉼이 끝나야 나타나고 쓰러지면 쉼이 시작된다. 상한에는 들지 않는다. 다른 데서 얻은 결정을 건네도 된다. 세션에서 쓰러지면 부탁을 들은 사람 모두에게 알리고(`Note.DAY_MARK_FELL`. 그날 늦게 온 사람에게는 말없이. 혼자일 때는 말하지 않는다), 그 뒤로는, 그리고 던전이 없으면(호스트를 잃고 혼자 남은 손님) 방향 없이 부탁만 한다. 세션에서도 저마다의 기기가 같은 자리와 재주를 셈한다(`DayMark.asked`). 그날 섰다는 것만 하루 표시의 비트로 남는다(`WorldProgress.MARK_ELITE`): 다시 열면 제자리가 그 둘레인 그 정예를 표적으로 알아보고 재주를 다시 맞추며, 없으면 그날은 끝난 것이다. 알리러 뛰는 자가 불러 가지 못한다. `--test-room=mark`가 그 앞에서 시작한다
- 떠도는 무리(`combat/roamers.gd`, `Config.ROAM_*`, 던전 2): 정예 개 하나와 개 넷이 방에서 방으로 세 칸씩 떨어져 한 줄로 걷고(길에서 가장 앞에 선 개부터 떠난다) 방마다 4초를 선다. 내려온 지 6초 뒤에 아무도 못 보는 먼 방에서 나오고, 누군가를 보면 대장이 한 번 울부짖고(`Note.PACK_HOWLS`), 1초 뒤에 개 여섯이 무리의 반대쪽에서 더 온다(`Roamers._howl`). 대장이 살아 있는 동안 모두가 더 자주 덤비고, 1초 안에 대장을 쓰러뜨리면 아무도 오지 않는다. 대장이 쓰러지면 남은 개는 보통 개가 되며 3분 뒤에 다음 무리가 온다. 저절로 나올 적의 자리를 대신한다(상한과 정예의 쉼을 같이 쓴다). 방도 길도 깊은 곳뿐이고(● R70), `QuietRooms.roams`가 깊은 땅으로 이어진 깊은 방들을 고른다(그런 방이 둘이 안 되는 월드가 스물에 하나, 거기에는 없다). 사람이 막은 방에는 나오지 않고, 나온 뒤에 갇히면 30초쯤 길을 찾다가 보통 적이 된다. 나오는 방은 오염된 바닥이 다섯 칸 이상 남은 굴뿐이다(`Roamers.is_den`). 대장이 쓰러지면 어느 방에서 나왔는지(`Note.PACK_DEN`), 굴 하나를 정화하면 몇 곳이 남았는지(`Note.DEN_QUIET`) 알린다. 던전 2의 바닥은 다시 오염되지 않으므로 굴을 모두 정화한 월드에는 무리가 영영 없다(`Roamers.may_come`). 매복, 무덤, 성자와 싸우는 동안에는 걷던 자리에 서 있고, 쫓다가 놓치면 어디서든 제 땅으로 돌아간다. 걷고 있는 정예 개는 4초마다 낮게 으르렁거리고 화면 밖 600 px까지 들린다(`SfxEars`, 보내는 것 없이 화면마다). 하루걸러(`Roamers.drives_on`, 월드의 시드가 홀짝을 정한다) 넷이 개가 아니라 부푼 자다: 대장 개가 맨 뒤에서 22px 간격으로 한 줄로 몰고, 걸음은 부푼 자의 초속 26 px이다. 하나가 터지면 바로 옆 하나까지 닿아(18), 미리 다친 것은 이어 터진다. 부르는 개 여섯, 보상, 소리, 알림은 그대로다. 무리의 종류는 나올 때 정해지고 저장하지 않는다. 봇과 시험은 `Arena.roamers.always`(0 개, 1 부푼 자)로 고른다(찍는 것은 `tools/desk-check/driven_pack/`)
- 섞이는 날(`combat/mixed_day.gd`, 던전 2. ● R124): 사흘에 하루, 첫 던전의 이단 한 종류가 타락한 적 사이에 섞여 난다(`Arena.roll_kind`에서 `MixedDay.WEIGHT`만큼. `HERETIC_MIX`는 그대로다). 어느 날 어느 종류인지는 월드의 시드와 날짜만으로 정해지고(`MixedDay.kind_on`) 저장하지 않는다. 그날 둘째 입구에 다가가면 한 줄로 알린다. 남은 이단은 다음 날 쫓는 사람도 보는 사람도 없을 때 물러난다. 봇은 `Arena.mixed_as`로, 사람은 `--test-mixed=knife` 꼴로 종류를 고른다
- 봉인된 무덤(`combat/tomb.gd`, `Config.TOMB_*`, 던전 2, 세션에서는 호스트가 연다): 방은 `QuietRooms.tombs`가 매복 방이 아닌 방에서 고르고(깊은 막다른 방 먼저) `WorldRules.place_tomb`이 월드를 열 때 한 번 놓는다(옛 월드에도). F 두 번이면 열리고(세션에서는 누가 눌러도 되고, 손님의 F는 줍기 요청으로 간다. 글 셋은 `Note.TOMB_*`) 개가 다섯 마리씩(둘, 둘, 하나로, 그 무리가 쓰지 않은 칸에서 먼저 솟는다) 세 무리, 마지막 무리와 함께 정예 뿌리가 올라온다. **뿌리가 쓰러지면 이긴다**. 한 무리는 던전 2에 있는 사람 수만큼 커진다(`TOMB_PER_PLAYER_PCT` 100, 넷에서 멈춤: 5, 10, 15, 20). 남은 적이 열보다 많으면 다음 무리가 기다려 서른을 넘지 않는다. 무리는 방 안에 사람이 있을 때만 온다. 저장되는 것은 지도의 값 셋(`PLACEABLE_TOMB_SEALED|OPEN|EMPTY`)뿐이고, 열린 채 나갔다 오면 남은 적과 이어지고 한 무리가 더 온다. 빈 무덤은 결정 `TOMB_CRYSTALS`(5)개로 다시 봉인한다(`Tomb.renew`, 나가는 결정은 `Element.spare`: 많은 것부터). 다시 봉인할 때마다 나오는 무리가 차례로 바뀐다(`TOMB_TURNS`: 개 다섯, 부푼 자 다섯, 뿌리 하나와 개 넷, 다시 개). 몇 번째인지는 월드 파일의 TALE에 남고(`Tomb.KEY`, 호스트가 다시 봉인할 때만 센다) 255에서 멈춘다. 봉인된 무덤의 첫 F가 안에 누가 있는지 말한다(`NamesKo.TOMB_INSIDE`. 세션에서는 `TOMB_WARNED`의 수에 누른 사람의 자리와 함께 실리고, 친구의 줄도 누가 있는지 말한다: `TOMB_HELD`). 빈 무덤에서 첫 F의 물음은 누른 사람의 화면에서만 하고(`Main._offer_tomb`), 둘째 F만 손님의 줍기 요청으로 간다. 닫혔다는 말은 저마다 지도의 값을 보고 한다(`Main._watch_tomb`). `--test-room=tomb`이 그 앞에서 시작한다(`tomb:1`, `tomb:2`는 그만큼 다시 봉인한 것). 재는 봇은 `tools/tomb_bot.gd`
- 무너진 방(`world/buried_room.gd`, 던전 1): 바위 속의 작은 방(5×4)으로, 둘레의 바위를 부수면 나머지가 한꺼번에 무너지며 드러난다. 지도에는 미리 아무것도 없다. 자리는 `QuietRooms`가 시드로 고르고(길에서 보이는 구리 광석이 둘레에 박힌 곳 먼저), 무너지는 편집은 그 곡괭이질의 편집에 붙어 나가서(`Mining.strike`) 옛 월드에도, 세션에도, 늦게 온 손님에게도 같다. 둘레의 바위가 하나라도 없어졌거나 지은 벽이면 그 월드에서는 무너지지 않고 떨어진 것도 없다(금이 간 것은 괜찮다. 그 자리를 손으로 다 파내면 바닥 그림과 흔들림만 나온다). 옆에서 뚫으면 뚫린 칸 위의 바위도 함께 떨어져 바로 걸어 들어간다. 안에는 결정 하나, 철광석 둘, 곡괭이가 떨어져 있고 바닥에는 있던 그림(해골, 깨진 항아리, 재, 돌무더기)이 놓인다(`DecorView`. 새 던전의 그림 `view3d/deep`에는 아직 없다). 둘레 두 칸 안의 바위가 처음 맞을 때 "벽 안쪽이 울립니다"가 월드에 한 번 나온다(바위에 남은 자국으로 알아서 저장하지 않는다). 땅 가루의 광석 보기에는 별 셋이 함께 깜빡인다. `--test-room=buried`가 그 광석 앞에서 시작한다
- 성자의 숨(`combat/breath.gd`, `Config.BREATH*`, 던전 2): 성자가 잠든 동안 20초마다, 사람 둘레에 보이는 오염된 바닥에 원이 1초 차오르고 웅덩이가 5초 놓인다. 놓이는 것은 `Arena.add_pool`의 `rise`가 붙은 웅덩이라 손님에게는 `Ground.BREATH`로 간다. 싸우는 사람과 쓰러진 사람 곁, 정화한 바닥에는 솟지 않고, 처음 보는 사람의 발밑에도 솟지 않는다. 자리는 월드 씨앗으로 정해서 아레나의 난수를 쓰지 않는다. 화면 확인은 `tools/desk-check/breath`
- 행렬(`combat/procession.gd`, `Config.PROCESSION_*`, 지상): 사흘에 한 번 밤에(순례자가 오는 밤이면 다음 날) 남은 작은 사당에서(걸어올 길이 16칸 이상인 곳 먼저) 호위 넷과 사제가 횃불을 들고 제단의 빛이나 마을의 가장자리까지 걸어와 40초를 기도한다. 끝나면 둘레가 재가 되고(`Procession.ZONE`, 모두 합쳐 60칸까지, 정화하면 돌아온다. 가득 차 있으면 오지 않는다), 사제를 때리면 기도가 1초씩 밀리고(후광의 조각이 떨어져 나간다) 쓰러뜨리면 끝난다. 밤의 상한에는 세지만 상한이 차도 온다. 길은 `Movement.way_to`, 길을 잃으면 다섯이 `WayMap` 하나를 함께 쓴다. 그 밤의 것은 월드 파일에 남고(형식 7의 PROC: 사당, 사제, 기도한 틱, 떠난 호위 수) 다시 열면 이어 간다. 세션에서는 호스트가 부르고 걷게 하며, 말 다섯(`Note.PROCESSION_*`)은 어느 맵에 있든 모두에게 간다. 참가자의 화면은 횃불(표시 `MARK_TORCH`)과 사제의 기도(`MARK_PRAYING`)를 받아 같은 고리와 후광을 그린다. 지상에 아무도 없으면 행렬도 멈춰 있다. 보기: `--test-room=procession --time=night`, 두 창은 `tools/desk-check/rooms/march.txt`
- 사당과 제단을 지키는 자들(`combat/shrine_watch.gd`, `Config.WATCH_*`, 그림은 `combat/shrine_ward.gd`와 `view3d/ward3d.gd`): 지상의 작은 사당이나 던전 1의 이단의 제단을 처음 치면 울고(`Note.SHRINE_CRIES`, 16칸 안의 사람에게만) 걸어서 여섯 칸 안의 땅에서 이단이 하나씩 일어나 가까운 사람에게 간다(지상에서는 오염된 땅에서만). 사당은 아직 하나도 안 부순 월드에서는 하나, 그 뒤로는 셋(`WATCH`), 제단은 늘 둘(`WATCH_ALTAR`. 사람이 늘면 다른 적과 같은 비율로 더). 제단이 서 있는 동안 그 방 바닥에는 다른 이단이 생기지 않는다(`ShrineWatch.holds`. 던전의 적 수는 그대로이고, 있던 이단과 쫓아온 이단, 오늘의 표적은 그대로 있다). 하나라도 서 있는 동안 절반만 다치고, 몸이 보랏빛으로 빛나고, 서 있는 수만큼 둘레 바닥에 고리가, 지키는 자의 가슴에서 꼭대기로 줄이 보인다. 멀어지면 일어난 자리로 돌아가 계속 지킨다. 부서지면 남은 자는 3초 기절한다. 운 지 5분이 지나고 둘레에 아무도 없으면 도로 가라앉고, 다시 치면 또 운다. 상한과 낮의 물러남에 세지 않는다. 저장하지 않는다(다시 열면 다음 한 대에 운다). 세션에서는 호스트가 같은 코드로 돌리고 손님은 적 기록의 비트 하나(`KIND_KEEPER`)로 안다. 보기: `tools/desk-check/shrine_keepers`, 재기: `tools/shrine_bot.gd`(제단은 `--altar`)
- 이름 붙은 정예(`Config.HERETIC_TRICKS`, `Arena.tricks_on`): 정예의 절반은 종류의 첫 재주 대신 다른 재주를 쓴다. 번호에서 정해 저장하지 않는다(사제가 이미 일으켰는지와 뿌리가 숨은 횟수는 월드 파일에 남는다: 형식 7). 이름은 `NamesKo.TRICKS`(임시), 바닥의 예고는 `Arena.trick_marks`. 세션에서는 적의 기록에 표시 비트(`MARK_TRICK`, 기도는 `MARK_PRAYING`)와 짧은 꼬리(`EnemyState.more`)가 붙어 손님도 같은 자리에 같은 예고를 본다
- 이단 종류(`Config.HERETIC_KINDS`)와 섞는 비율(`HERETIC_MIX`), 정예(`HERETIC_ELITE_*`), 밤 규칙(`HERETIC_NIGHT_*`)은 config.gd의 2-3 블록. 그림: 종류마다 f01 시트(`actors/heretic_art.gd`가 `art/enemies/heretics_f01.json`을 읽어 심의 단계를 key·hold 열에 맞춘다, 정예는 `_elite` 시트). 화살·화염병·불바닥·치유·방패는 fx_* 그림. 창 스크린샷에서 시간이 흐르게 하려면 `--fixed-fps 60`을 `--path` 앞에 준다
- 인챈트(R89): 규칙은 `items/element.gd`, 숫자는 config.gd의 `ELEMENT_*`·`CRYSTAL_*`·`CIRCLE_RECIPES`. 원소 입힌 장비는 `<장비>_<fire|ice|earth>`라는 아이템이고(표의 끝, 아이콘은 `item_icons.gd`가 얹음) 장비의 규칙을 물을 때는 `Element.plain(id)`로 원래 장비를 본다. 아이템은 254종까지다(번호 + 1이 1바이트, `NetProtocol.ITEMS_MAX`, `test_element`). 해 보기: `--give=magic_circle:1,sword_t1:1,crystal_fire:4`
- 원소-지형(R89): 규칙과 시간은 `items/dust.gd`(지도마다 하나, 오프라인 Main과 호스트가 돌림), 그림은 `world/dust_view.gd`, 숫자는 config.gd의 `DUST_*`·`ICE_TICKS`·`BURNT_TICKS`·`SENSE_*`. 언 냇물과 탄 자리(`PLACEABLE_ICE`·`PLACEABLE_BURNT`)는 저장하지 않는다(`Dust.thawed`). 해 보기: `--give=dust_ice:5,dust_fire:5,dust_earth:5`
- 오염 확산(2-3, 세션은 2-4a: 호스트가 지상 편집으로 보냄): 던전 입구 둘레(던전 이단 제단이 서 있는 동안)와 재 구역마다 작은 이단 사당(`PLACEABLE_ASH_SHRINE`, 공격으로 부숨)에서 `SPREAD_INTERVAL_TICKS`마다 한 칸씩 번진다. 제단 빛 + 2칸(빛은 가장 높은 티어의 반경: 제단을 올려도 새로 밝아진 밭이 시들지 않게), 시작 마을, 희귀 구역에는 번지지 않는다. 숫자는 config.gd의 "2-3 (the corruption's slow spread)" 블록, 규칙은 `world/corruption_spread.gd`. 사당은 `generate()`에 없고(황금 해시 그대로) 혼자 판과 호스트가 새 월드와 사당 없는 옛 월드에 편집으로 놓는다(`WorldRules.place_spread`). `--spread-fast`는 `SPREAD_FAST_INTERVAL_TICKS`마다. 세션 테스트는 편집 수를 세므로 `--test-no-spread`로 끈다. 멈춘 원천(부순 사당, 성자를 잡은 둘째 입구)에서 3칸 안에서는 팔라딘의 정화가 7칸까지 닿는다(`Purify.channel_reach`. 지도만 보고 정하므로 세션에서도 같다). 서 있으면 누르기 전에 고리가 보인다

### 저장

- 폴더 `%APPDATA%\Evensong\saves\`(`--save-dir`로 바꿈). 월드는 `worlds\<이름>.evw`(+ `.bak`), 캐릭터는 `characters\<이름>.json`. 목록은 `-- --list-worlds --list-characters`
- 쓰는 때: 창을 닫을 때, 첫 화면으로 갈 때, 5분마다, F9, 보스 처치와 제단 티어 변화(호스트), 성유물을 받을 때(참가자). 나갈 때 쓰지 못하면 나가지 않고 다시 저장할지, 그냥 나갈지, 돌아갈지 묻는다
- 월드는 호스트(혼자면 자기)가 쓰고, 캐릭터(클래스·인벤토리·갑옷·돈·얻어 본 것)는 각자 기기에 쓴다. HP도 담아 나갈 때 값으로 들어온다(R82). 자원은 담지 않아 새로 시작한다. 열면 모두가 막 떠난 순간이고 꺼진 동안 월드 시간은 멈춘다
- 다른 이름(`.tmp`)에 쓰고 읽어 본 뒤 바꾼다. 깨진 파일은 건너뛰고 `.bak`을 열며(화면에 알린다) 다음 저장 때 `.broken`으로 남긴다. 둘 다 깨졌으면 거부한다. 멀쩡하지만 이 빌드가 모르는 파일(새 빌드가 쓴 형식이나 아이템)은 `.bak`으로 대신 열지 않고 거부한다. 범위 밖의 값은 잘라 맞춘다
- 월드와 캐릭터는 한 번의 저장이다(상자와 주머니 사이를 오간 물건이 사라지거나 두 벌이 되지 않게). 하나라도 쓸 수 없으면 둘 다 그대로 둔다. 둘 다 `.tmp`에 쓴 뒤 저장 폴더에 쪽지(`<월드>.evw+<캐릭터>.json.saving`, 긴 이름은 그 파일 이름의 md5로)를 남기고 이름을 바꾼 다음 쪽지를 지운다. 쪽지가 남아 있으면(바꾸는 중에 꺼졌거나 다른 프로그램이 파일을 잡고 있었음) 다음 저장이나 시작이 마저 바꾼다. 손으로 옮기거나 지우지 않는다
- 코드: `core/world_save.gd`, `core/character_save.gd`, `core/save_store.gd`
- 세이브 코퍼스: 형식마다 그 형식을 처음 낸 main 커밋의 빌드가 플레이하고 쓴 월드·캐릭터(`tests/fixtures/saves/<형식>/`, 만든 법은 그 README)를 `test_save_corpus`가 이 빌드로 열어 맞춰 본다. 형식을 올리면 그 커밋으로 하나 더 만든다. `7/`은 넓힌 칸을 채운 것과, 모자가 들어온 뒤 물건 124개로 쓴 것이다(물건을 더할 때 고칠 것은 그 README)
- 월드 파일 형식 2(2-3): 지상 시계(`TIME`)와 이단의 종류·정예가 붙었다. 형식 1(그 전) 파일도 읽는다(아침, 모두 knife)
- 월드 파일 형식 3(2-3): 오염 확산(`SPRD`: 확산 시계, 원천마다 구역·사당 체력·난수 상태)이 붙었다. 형식 1·2 파일도 읽는다(원천은 새로, 아직 번진 것 없음, 사당은 열 때 놓음). 세션 호스트도 이어서 번지게 하고 쓴다(2-4a)
- 월드 파일 형식 4(2-3 R75): 던전 2(`MAP2`·`ARN2`·`FRM2`·`FOR2`)가 붙었다. 형식 5(2-3 R77)는 성자(`BOS2`), 형식 6(R92)은 주민의 부탁(`FOLK`: 날짜, 그날 처음의 제단 단계, 들어준 주민. 형식 1~5는 첫날로 열림). 형식 1~4 파일도 읽고, 던전 2를 시드에서 만들고 둘째 입구를 놓는다(`SurfaceGen.entrance2_spot`). 세션 호스트도 던전 2와 성자를 돌리고 쓴다(2-4b·2-4c). 타락 3종의 숫자는 `HERETIC_KINDS`, 맵 숫자는 `DUNGEON2_*`
- 월드 파일 형식 7(docs/design/format.md): 칸을 한 번에 넓혔다. 상자 칸에 새김과 단련, 컬렉션 128줄의 수와 클래스마다 고른 스킬, 정예의 쉼과 적의 표시, 셋째 보스와 던전 두 자리, 보스를 부른 값(`CALL`), 오늘 산 돈(`SOLD`), 들어준 수(`TALE`), 그날의 표시와 순례길(`LIFE`), 행렬(`PROC`), 던전 생성 판(`DGEN`). 형식 1~6 파일은 새 칸이 빈 채로 열리고 다음 저장에서 7이 된다. 옛 빌드는 7을 까닭을 말하며 거절하고 파일을 건드리지 않는다. 아직 규칙이 없는 칸은 읽은 대로 다시 쓴다. 세부는 `core/world_save.gd`의 머리 주석
- 캐릭터 파일 형식 2(docs/design/format.md): 물건의 `"rune"`·`"element2"`·`"tempered"`, 부위 다섯 `"worn"`, `"hide_hat"`, `"gifts"`, 고정한 레시피 `"pinned"`. 모르는 최상위 키는 지닌 채 다시 쓴다(8 KB까지). 형식 1도 읽고 2로 쓴다. 세부는 `core/character_save.gd`의 머리 주석
- 다짐(`items/vow.gd`, docs/design/gear-late.md "나"): 보스를 다시 부를 때 조건 하나를 걸고 이기면 제 직업의 은 무기가 그 일의 이름으로 불린다. 캐릭터 파일의 `"deeds"`. 보는 것은 `--test-gear=vow`, `vow_fight`, `vow_broken`, `vow_kept`. 로그는 `EVENSONG_VOW`. 제작 창의 카드는 자리만큼 말한다(`InfoCard.vow_words`: 묻는 것, 붙는 이름, 혼자면 깨질 때의 일, 여럿이면 제 몫)
- 성자의 다짐 셋(재빠른, 목마른, 소박한): 지금 어기고 있는 것은 `Vow.holding`이 낸다(은과 희귀 장비, 약과 음식의 기운). 카드의 붉은 줄, 걸 때, 던전에 들어설 때, 방 바로 앞에서 말하고(`Main._tell_on_the_way`), 깨어난 뒤에는 깨진다. 병과 음식을 쓴 셈은 `Player.bottles_used`. 보는 것은 `--test-gear=vow_saint`, `vow_told`
- 여럿이 하는 판의 다짐: 호스트에는 평범한 부르기를 보내고, 값을 받았다는 말이 오면 제 기계가 건다(`Main._call_paid`). 깨어날 때부터 그 던전에 있어야 하고(`_watch_vow_in_session`), 피해·치유·막은 피해를 더해 제 몫의 절반을 채워야 한다(`Vow.share`, `FightRecord.given`). 싸우는 동안의 수도 손님이 본다: 호스트가 싸움이 시작될 때, 그 사람이 맞거나 비킬 때, 다짐의 시간이 다 된 틱에 그 한 사람에게만 보내고(`SessionHost._send_fights`, `NetCombat.fight_on`), 어기면 그 자리에서 깨진다. 남은 시간은 손님이 이어 세지만 시간으로 깨는 것은 호스트의 틱만이다. 쓴 병과 음식(`Player.bottles_used`)은 호스트가 세고, 손님의 기계도 제 것을 센다: 쓰기 시작한 물건이 호스트가 보낸 가방에서 줄면 하나다(`SessionClient._count_bottles`). 카드는 `--test-gear=vow_many`
- 정예의 표식(`items/talents.gd`, docs/design/gear-late.md "가"): 던전 2의 정예를 종류마다 셋 잡으면 모루에서 은 무기, 은 갑옷, 은 모자에 재능 하나를 새긴다(`ItemStack.rune` 1~6, 규칙은 `arena.gd`가 묻고, 화면 밖의 정예를 가리키는 별은 `ShotMarks.elites`, 땅속의 뿌리의 별은 `DustView.mark`). 센 수는 캐릭터 파일의 `"talents"`. 세션에서도 듣는다(호스트가 묻고, 손님이 가져온 엉뚱한 rune은 듣지 않되 지우지도 않는다: `Talents.working`). 느려진 화살은 FOE_BOLT를 한 번 더 보내 알리고(`FoeShotTrack.turn`), 일찍 마르는 웅덩이는 흐려질 때와 없어질 때 알린다. 세는 것도 호스트다: 손님의 시트가 이미 잡은 수를 싣고 오고, 싸운 정예가 쓰러지면 그 손님에게만 `_rpc_your_elite`로 알려 제 캐릭터가 센다(`NetSession.elite_counted`). 새기기를 청하면 호스트가 열린 재능인지 다시 묻는다(`SessionHost._craft`). 보는 것은 `--test-gear=talents`, `talents_over`, `talents_hat`, 로그는 `EVENSONG_TALENT`. 듣는 순간의 빛은 한 색이다(`TalentLight.light`): 손 앞의 별은 `Player.talent_light`(본인 화면만), 재능에 멈춘 적의 별은 `HereticSim.by_talent`, 말리는 웅덩이의 고리는 `HereticKindsView.watched`. 찍는 것은 `tools/desk-check/talent_light/`
- 다짐의 이름 고르기: "내 장비" 창의 무기 줄(`WornPanel.named`)을 클릭하면 `Vow.turn`이 다음 이름을 `names`의 맨 뒤로 옮긴다. 보는 것은 `--test-gear=vow_names`
- 이름을 벼리기(`Vow.gleams`, docs/design/gear-late.md "나"): 모루의 줄(`Crafting.Recipe.gleams`, 클래스마다 하나)이 은 하나로 지금 붙은 이름에 빛깔을 준다. 빛깔은 `Config.GLEAMS`(한 일의 갈래마다 하나), 튀는 것은 `Feel.gleam_of`(손으로 친 것과 활·빛의 기본 공격). 줄은 재능의 줄처럼 제 캐릭터만 아는 것으로 뜬다(`Recipe.for_him`, `CraftingPanel.refresh`). 캐릭터 파일의 `"gleams"`. 호스트는 그 번호의 CRAFT를 거절한다. 사진은 `tools/desk-check/name_gleam`
- 건 다짐이 보이는 곳: 제작대에서 제 줄만 "이미 걸었습니다"(`Crafting.WHY_VOW_HELD`, 보스의 것도), 무기 줄의 카드에 "건 다짐: …"(`Hud.held_vow`, 손에 무엇이 있든), 보스의 방 앞에서 한 번(`Main._tell_on_the_way`). 은 무기의 카드에는 다음 이름 하나(`Main._next_silver`: 지금 걸 수 있는 다짐, 그다음은 오늘의 차림을 몇 번). 보는 것은 `--test-gear=vow_held`, `vow_row`
- 다짐을 깨뜨릴 물건의 표시: 칸의 오른쪽 위(`Hud.draw_breaks`)와 카드의 맨 아래 줄(`Hud.vow_mark`). 지니면 깨지는 것(`Vow.breaks_carried`, 판정인 `Vow.holding`과 같은 규칙)은 다짐을 건 동안, 쓰면 깨지는 것(`Vow.breaks_used`, `Player.bottles_used`가 세는 것)은 그 싸움 동안. 가방, 핫바, 입은 것에 붙고 창고 안의 것에는 붙지 않는다. 다짐을 건 동안 어기는 장비에는 "더 나은 장비"의 초록 화살표를 가방에서도 창고에서도 뺀다. 핫바 옆 갑옷 칸은 어기는 조각을 먼저 보인다(`Hud.slot_piece`: 클릭하면 그것을 벗는다). 두고 갈 것은 `NamesKo.would_break`가 모두 말한다. 보는 것은 `--test-gear=marks`, `marks_card`, `marks_fight`, `vow_told`
- 무덤의 다짐(`Config.VOWS`의 `"boss": TOMB_ROOT`): 성물 제작대의 줄(`Crafting.Recipe.tomb`)은 값이 없고 다짐만 건다. 세션에서도 호스트에 묻지 않는다(그 번호의 CRAFT는 거절). `Main._watch_tomb_vow`가 방 안(`Tomb.has_in`)에서 무덤이 닫힘에서 열림으로 바뀌는 것을 본 때부터 센다. 누가 무엇을 했는지는 무덤의 기록(`Tomb.record`, `FightRecord`)이 세고, 이기면 방 안의 손님마다 제 줄을 `FIGHT`로 보낸다(보스 칸이 `FightRecord.TOMB`(255), 채울 몫은 기둥의 칸 `FightRecord.PART`). 손님은 `NetSession.tomb_won`으로 받고, 그것 없이 이겼다는 말(`Note.TOMB_WON`)만 오면 깨진다. 수는 `Hud.tomb_line`(할 일 줄의 자리). 줄의 그림은 무덤 그림의 가운데를 오려 쓴 자리표시(`ItemIcons.TOMB_SEAL`). 찍는 것은 `tools/desk-check/tomb/vow.txt`, 두 창은 `tools/desk-check/tomb_vow_session`
- 오늘의 차림(`items/day_vow.gd`): 다짐의 틀을 그대로 쓰는 이틀에 한 번(`Config.DAY_EVERY`)의 싸움. 그날의 것은 `DayVow.pick`(월드의 시드와 날)이 `Config.DAY_VOWS`에서 지금 할 수 있는 것만 고르고, 성물 제작대의 줄(`Crafting.Recipe.day`)에서 건다. 싸움은 `Main._watch_day_vow`가 `items/day_fights.gd`로 본다: 혼자면 `Ambush.beaten`과 `Roamers.beaten`(대장이 죽었을 때만), 세션이면 호스트도 손님도 저마다 들은 말(`Main._on_told`)과 보이는 대장으로. 해내면 결정 하나와 `Vow.days`, 세션에서는 날만(결정 없음, 새 바이트 없음). 세션의 매복은 첫 발소리 때, 무리는 대장이 다치기 전에 16칸(`FirstDeed.NEAR_PX`) 안에 있었으면 그의 싸움이고, 끝날 때도 그 안이면 누가 잡았든 센다(찍는 것은 `tools/desk-check/day_session/`). 걸기 전에 시작한 싸움은 세지 않는다(`DayVow.first`). 무리의 굴이 하나도 남지 않으면(`Roamers.may_come`) 무리의 줄은 없고, 건 것은 `DayVow.hopeless`일 때 말없이 풀린다. 너무 쉽거나 어려운 줄은 지우지 않고 `"off": 1`을 단다(병 없이 하는 둘이 그렇다). "갑옷과 모자를 벗고"(`"bare"`, `Vow.breaks_worn`)는 입은 채 시작한 싸움을 세지 않고, 시작한 뒤 도로 입으면 깨진다(찍는 것은 `tools/desk-check/daybare/`). 값이 없어 깨져도 다시 걸고, 보스의 다짐을 걸면 풀린다. 지금 건 것은 `WorldProgress.vow_held`(저장하지 않음). 찍는 것은 `tools/desk-check/dayvow/`
- 철 무기의 이름(`items/first_deed.gd`): 혼자 하는 판에서는 `Main._watch_firsts`가 틱마다 아레나의 수(`Ambush.beaten`, `Chapel.broken`, `Procession.beaten`, 보스의 `killed`, 서 있는 사당)를 견주고, 하나가 늘면 `WornPanel.weapon`이 제 직업의 1등급 무기일 때 `Vow.done_first`. 이름은 `Vow.names_it`이 은과 1등급에 나눠 붙인다. 알림과 종소리는 함께 온 말이 지나간 뒤다(`Hud.note_later`). 저장은 `"deeds"`의 `"names"` 그대로. 세션에서는 새로 보내는 것 없이 기기마다 제 플레이어만 본다: 매복과 예배는 모두에게 가는 말(`FirstDeed.hear`, `Main._on_told`), 지도자는 `NetSession.fight_won`, 사당은 제 지도의 타일(`shrines_on`), 행렬은 끝났다는 말 뒤 `PRIEST_LATE_TICKS` 안에 사제의 주검이 가까이 보이는지(`stopped`: 그 말은 어떻게 끝났든 같다). 길이 막혀 물러난 매복은 호스트의 기기만 가려내어, 손님의 기기는 센다. 시험은 `tests/test_net_names.gd`. 필름은 `tools/desk-check/irondeed`
- 친구가 얻은 이름: 기기마다 제 이름(`Vow.shown`)이 바뀌면 알리고(`NetSession.tell_deeds`, 1바이트 `NetProtocol.deed_byte`), 호스트가 첫 소식부터 1초를 모아 모두의 목록(roster)을 한 번 보낸다(`SessionHost._step_deeds`). 방금 얻은 것만 비트 7(`DEED_NEW`)이 서고, 그것만 알림 한 줄이 된다: 몇 명이든 한 줄, 다른 말이 지나간 뒤(`Main._on_deeds_told`, `Hud.note_while`). 들어올 때 지닌 이름과 고른 이름은 일시정지 창의 목록만 바꾼다. 새 이름은 `NetProtocol.DEEDS`의 끝에도 넣는다(시험이 본다). 필름은 `tools/desk-check/names_session`
- 빈손으로 다시(`items/afresh.gd`, 혼자 하는 판만): `Afresh.knows`(성자의 유물을 본 캐릭터)와 `Afresh.empty`(시작 짐 말고는 빈 몸)가 맞는 캐릭터가 파일이 없던 월드를 열 때 `Main._begin_afresh`가 시작하고, `Main._watch_afresh`가 끝(다른 월드, 세션, `Config.AFRESH_BOSS`의 쓰러짐)을 본다. 날은 그 월드의 `WorldProgress.day`이고 `Vow.afresh`와 `Vow.fewest`에 남는다. 찍는 것은 `tools/desk-check/afresh/`
- 제작 창의 차례: 제 클래스의 무기를 만드는 줄이 맨 위다(`Crafting.own_first`, 클래스만으로 정하고 가진 것에 따라 움직이지 않는다). 재능의 줄은 그 장비를 만드는 줄 바로 밑이고(`Crafting.under_their_gear`), 새로 열린 뒤 처음 여는 창은 그 줄이 보이는 데서 시작한다(`Talents.fresh`). 전송하는 번호는 `Crafting.recipes()`의 것 그대로다. 봇은 줄 번호 대신 `craft:<레시피 id>`로 누른다. 모자란 줄의 카드가 말하는 "어디서 나는지"는 `items/whence.gd`(누구에게 어느 길이 열려 있는지)와 `NamesKo.whence`(재료 카드의 문장에서 꺼낸다)이고, 여섯 줄에 안 들어가면 "재료가 모자랍니다"로 남는다. 찍는 것은 `tools/desk-check/whence/`. 모자란 주괴와 널빤지는 그 재료가 있으면 같은 제작대에서 먼저 만든다(`Crafting.Chain`): `Crafting.steps`가 먼저 만들 것, `held_up_by`가 그래도 모자란 것, `takes_from`이 고정한 것의 몫을 쓰는지를 말하고, `Crafting.craft` 한 번이 다 하거나 아무것도 안 한다. 그래서 세션의 요청도 하나다. 줄의 칸에 먼저 쓸 광석을 작게 그리는 것은 `CraftingPanel.raw_of`. 소리와 반짝임은 두 번(`Hud.made_first`, `MadeView.FIRST_MS`). 찍는 것은 `tools/desk-check/chain/`
- 설정(2-2): 같은 폴더의 `settings.cfg`(그 전 것은 `.bak`, 처음으로 되돌리려면 둘 다 지운다. 볼륨, 바꾼 키와 게임패드 버튼, 화면 흔들림(그대로·절반·끔: `PlayerCamera.shake_share`, 맞은 적의 떨림·멈칫·소리는 남는다), 메뉴로 최근에 들어간 주소 넷). 메뉴로 시작할 때만 읽는다. 인자로 켠 게임(테스트, 봇, 세션)은 프로젝트 기본 키와 최대 볼륨으로 시작하고, 사람이 Esc의 설정을 열면 그때부터 저장된 설정을 쓴다. 비었거나 0으로 찬 파일은 깨진 것으로 본다(`.broken`으로 두고 `.bak`을 읽음). 다른 프로그램이 잡고 있어 열리지 않으면 `.bak`으로 시작하고, 저장할 때 다시 읽어 바꾼 것만 그 위에 쓴다. `--low`는 그 판에만 듣는다
- 몸 색(2-2): 캐릭터 파일의 `"colors"`(`actors/body_colors.gd` 프리셋). 세션에서는 들어올 때 한 번 보내고(`_rpc_style`, v18) 모두의 화면에 각자 색으로 보인다(2-4a)
- 남은 가방(playtest2): 쓰러진 채 나가 죽었거나 죽은 채 저장했으면 캐릭터 파일에 `"bag"`(월드 이름·맵·칸)이 붙고, 그 월드를 다시 열면 가방이 아직 있을 때 한 번 알린 뒤 지운다. 없는 파일은 없음, 틀린 값은 버린다(혼자와 호스트. 손님의 것은 호스트의 월드 이름을 몰라 남기지 않는다)

### 메뉴로 같이 하기 (2-4)

- 방 열기: 월드를 고르면 친구에게 알려 줄 주소(Tailscale 먼저, 그다음 사설 LAN. 공인 주소와 가상 어댑터는 뺀다)와 Tailscale 안내가 나오고, 게임 안 Esc 메뉴에도 있다. 포트는 24600이라 적지 않고, `--host=<포트>`로 다른 포트를 열었거나 보일 주소가 없을 때만 적는다
- 들어가기: 주소(`:포트`는 생략 가능)를 붙여 넣는다. 10초 안에 답이 없거나 거부되면 같은 화면으로 돌아와 이유를 말한다(`ui/room_text.gd`)
- Esc 메뉴의 방 나가기·방 닫기는 저장하고 첫 화면으로 간다. 방이 닫히면 참가자는 혼자 계속하거나 첫 화면으로 간다
- 메뉴는 아래 `--host` / `--join`과 같은 인자를 만들어 같은 길로 시작한다(`TitleMenu.start_flags` → `Main.save_flags`)
- 2-4c부터 세션에 혼자 판의 것이 다 있다(둘째 던전과 타락한 성자까지). 혼자 하던 월드를 방으로 열어 저장하면 시각·확산·둘째 던전·성자가 이어진다(`--host`도 같다). 보스의 HP는 깰 때 그 맵에 있는 사람 수로 정하고 싸우는 동안 사람이 늘면 같은 비율로 커진다(줄지는 않는다). 둘 이상이면 체력이 절반이 된 뒤부터 한 사람을 겨눈 공격마다 다른 사람 하나(다섯부터 둘)의 발밑에도 그 보스의 원이 난다(`Config.BOSS_ASIDE`, `BossFight._aside`. 겨눈 공격이 맞고 25틱 뒤에 터진다. 도발 중이거나 일으키는 사람에게는 없다. 혼자면 전과 같다: `test_boss_aside`). 깰 때와 늘 때 몇 배인지 한 줄로 알린다(`NamesKo.BOSS_GROWN`, 던전에 있는 사람마다 제 화면에서 읽는다). 적의 상한과 간격도 그 맵의 사람 수를 따른다(`Arena.people_pct`, 다섯까지). 성유물은 죽을 때 그 맵에 있는 사람마다 하나다. 그때 나가던 사람이나 줄이 이미 끊겨 있던 사람의 것(부른 보스의 몫도 같다)은 보스가 섰던 자리에 놓이고, 누구의 것인지 모두에게 말한다(`SessionHost._share_back`). 호스트의 `--boss2`는 입구 2를 열고 호스트를 성자 방 옆에 두며 들어오는 모두를 준비시킨다(참가자는 입구 2로 내려온다)

### 둘이 하기 (창 둘, 이 데스크탑)

```bash
"$GODOT" --path game -- --host --world=duo --character=a --class=cleric --scale=2      # 창 1: 호스트, 포트 24600
"$GODOT" --path game -- --join=127.0.0.1 --character=b --class=paladin --scale=2       # 창 2: 참가
```

- 키는 포커스가 있는 창만 받는다. 한 세션에 같은 클래스는 한 명(● R54)이라 같은 클래스는 `refused: class_taken (taken: ...; free: ...)`로 거부된다
- 느린 회선 흉내: 참가 창에 `--net-lag=120 --net-loss=5`
- 내보낸(release) exe 호스트는 참가자의 F5를 `--test-allow-give`가 있어야 받는다(G 내려놓기는 그냥 받는다, R83)
- 호스트 창을 닫으면 참가자는 `lost the host`를 찍고 혼자 계속한다(마지막으로 받은 인벤토리가 자기 것이 됨)

### 넷이 하기 (사람이 할 것)

구성: 데스크탑 호스트 + 서피스(ARM64) + 친구 둘(Windows x64), 모두 Tailscale, 직접 연결(ENet, UDP 24600). 넷 모두 같은 판(전송 형식은 `net/protocol.gd`의 `VERSION`, 스모크 줄의 `net=v`)으로 내보낸 exe여야 한다. 예전 exe는 `refused: version`으로 거부된다.

- 친구 둘에게 `game/build/`의 `evensong.exe`와 `evensong.console.exe`, 서피스에 `game/build/arm64/`의 둘(저장소 README "기기 간 파일 옮기기")
- 데스크탑이 처음 호스트를 열 때 Windows 방화벽 창이 뜨면 허용. 친구 쪽의 "Windows의 PC 보호" 창은 서명 없는 exe라서 뜬다(추가 정보 → 실행)

```bash
# 데스크탑 (호스트). 월드 evensong이 없으면 만들고 있으면 이어서 연다
game/build/evensong.console.exe -- --lines --host --world=evensong --character=host_cleric --class=cleric
# 서피스, 친구 1, 친구 2 (각자 다른 클래스)
evensong.console.exe -- --lines --join=<데스크탑 주소> --character=surface_pal --class=paladin
evensong.console.exe -- --lines --join=<데스크탑 주소> --character=<이름> --class=archer
evensong.console.exe -- --lines --join=<데스크탑 주소> --character=<이름> --class=miner
# 다음부터는 --class 없이. --lines가 있어야 내보낸 exe가 EVENSONG_NET 줄(거부된 까닭, 끊김)을 찍는다
```

볼 것:

1. 넷이 같은 월드를 보는지(위치·지은 것·창고), 한 사람이 나갔다 다시 들어와도 가진 것 그대로인지
2. 넷의 기도(인도자 F 탭 → 셋이 F 탭 → 차례마다 WASD): 실제 회선에서 차례가 늦지 않은지
3. 던전 보스: 예고가 각자 화면에서 제때 뜨는지, 끝나면 넷 모두 성유물
4. 다섯째 흉내: 이미 있는 클래스로 들어와 거부 → 빈 클래스(약초사)로 다시
5. 버리거나 창고에 넣자마자 창을 닫아도 아이템이 월드와 캐릭터 중 한 곳에만 있는지
6. 호스트가 닫았다 다시 열면 보스·지은 것·창고·티어가 그대로이고, 셋이 다시 들어와 각자 가진 것 그대로인지
7. 이상하면 넷의 콘솔 줄(`EVENSONG_NET`·`EVENSONG_SAVE`)과 데스크탑의 `worlds\evensong.evw`, 각자의 `characters\<이름>.json`을 남긴다

슬라이스 판정 체크리스트 (game-concept §12 판정 기준, 판정은 사람이 한다):

- [ ] 루프 한 바퀴가 재미있는가: 제단에서 출발 → 흩어져 각자 일 → 돌아와 제작·창고 → 기도로 모임 → 던전·보스 → 제단 티어
- [x] 컬렉션이 혼자 놀 이유가 되는가 (2026-11-29 통과, 혼자 해 봄)
- [ ] 기도가 의식처럼 느껴지는가 (넷이 차례로 등잔을 켤 때)
- [x] 제단의 빛이 "안전"으로 읽히는가 (2026-11-29 통과)
- [x] 표식 장비만으로 클래스가 구분되는가 (2026-11-29 통과)
- [x] 빛 안의 밭이 지킬 이유가 되는가 (2026-11-29 통과)

### 벤치마크 (서피스에서 재기)

서피스(Windows on ARM64, 내장 GPU)는 여기서 잴 수 없어서 게임이 스스로 잰다(`core/bench.gd`, perf-1211). 장면 하나를 봇이 정해진 시간 동안 싸우며 돌리고, 프레임·틱 시간을 보고서로 남긴 뒤 꺼진다. 저장은 하지 않는다.

```powershell
# 서피스: game\build\arm64\의 evensong.exe와 evensong.console.exe를 한 폴더에 두고, 그 폴더의 PowerShell에서
.\evensong.console.exe -- --bench=surface_night    # 지상 밤 전투: 마을, 제단 2티어, 이단 여덟(정예 둘) + 밤 스폰, 동물, 밭
.\evensong.console.exe -- --bench=dungeon1_boss    # 던전 1 지도자 2페이즈: 광부, 동료 넷, 이단 여섯
.\evensong.console.exe -- --bench=surface_night --low   # 같은 장면을 화질 "가볍게"로
.\evensong.console.exe -- --bench=dungeon2_saint   # 던전 2 타락한 성자 2페이즈: 팔라딘, 웅덩이, 부른 무리
```

- 한 장면에 준비 5~15초 + 재는 60초(`--bench-seconds=<초>`, 준비는 `--bench-warm=<초>`). 도는 동안 창을 건드리지 않는다(Esc로 멈춘 동안은 재지 않는다)
- 보고서: 콘솔에 찍히고 `%APPDATA%\Evensong\saves\bench\<장면>_<날짜_시각>.txt`에 남는다(`--save-dir`을 주면 그 폴더의 `bench\`). 마지막 줄은 `EVENSONG_BENCH done ... ok=true`. 종료 코드 0, 장면이 시작되지 않았거나 시간 제한(게임 시간의 4배 + 3분)에 걸리면 1
- 보는 법: 먼저 `fps`(60이면 지킨다)와 `frames over 18 ms`(이 데스크탑도 0.2~0.9%라 몇 % 넘을 때 문제). 여유는 기다림이 들지 않는 줄로 본다: `physics tick ms` + `process step ms` + `render cpu ms`가 CPU 몫, `render gpu ms`가 GPU 몫이고, 그 합의 p95가 16.7 ms에서 얼마나 먼지. `main thread busy ms`(물리 틱 시작부터 그리기 끝까지)에는 vsync·GPU 기다림이 섞일 수 있다(이 데스크탑의 원격 화면은 vsync가 먹지 않아 확인 못 함). `draw calls`는 화면에 보이는 크기(보고서 `display` 줄의 view)가 같으면 어느 기기에서나 같은 수다. 데스크탑 값과 비교하려면 데스크탑에서도 같은 명령을 같은 창 크기로 돌린다(Godot 인자 `--resolution 960x540`을 `--` 앞에 양쪽 모두. 이 데스크탑의 원격 화면은 1024x768이라 기본 창이 1028x744, view 480x347로 커져서 surface_night가 164회, 960x540(view 480x270)이면 149회)
- 프레임 상한은 60(`--bench-max-fps=<n>`, 0이면 상한 없이 vsync만). 장면마다 기본(60)과 `--bench-max-fps=0`을 한 번씩 돌린다. 게임은 평소 상한이 없어 120 Hz 화면이면 120 fps로 그리려 하고, 상한 없는 쪽의 fps가 기계가 낼 수 있는 만큼이다
- 장면 붙잡기(벤치마크에서만): 내 HP가 60% 아래면 가득, 깨어난 보스는 2페이즈(45%)로 내리고 30% 아래로 가지 않게, 성자의 무리는 모두 죽고 4초 뒤 다시 부른다. 몇 번 했는지는 보고서 `kept` 줄
- `--bench-parts`: 잰 다음 그림의 부분을 하나씩 끄며 GPU 시간이 어디에 드는지 잰다(약 1분). 냇가 마을(`--map=new`)은 제 부분(땅, 물, 나무, 풀, 집, 빛줄기, 그림자만 던지는 것, 등불, 사람)으로 나눈다(`core/bench_town.gd`). `~`가 붙은 줄은 끄지 않고 다르게 그린 것이라 음수가 지금 방식이 아끼는 몫이다. 엔진 인자 `--gpu-profile`을 `--` 앞에 주면 그 사이 패스별 시간도 찍힌다
- `--bench-without=<이름,...>`(재기 전용): 냇가 마을에서 아끼는 것을 끄고 잰다. `squares`(자르지 않은 장면. 자르기 전 `town.scn`을 같은 폴더에 `town_whole.scn`으로 넣은 시험 빌드에서만), `steps`(옛 단계), `shade`(그림자 가장자리), `blur`(흐림 방식), `corners`(모서리 어둠을 화면 전체에)
- 장면 플래그 뒤에 다른 플래그를 붙이면 그것이 이긴다(`--class=archer`, `--scale=2` 등). `--world`·`--character`·`--host`·`--join`과는 같이 못 쓴다. 도는 동안 게임의 `EVENSONG_` 줄은 꺼진다(콘솔 출력이 재는 값을 부풀리지 않게)

렌더러 바꿔 보기(Godot 인자라 `--` 앞에 쓴다):

```powershell
.\evensong.console.exe --rendering-driver d3d12 -- --bench=surface_night
.\evensong.console.exe --rendering-method mobile -- --bench=surface_night
```

| `--rendering-method` | `--rendering-driver` | ARM64 내보내기 |
|---|---|---|
| forward_plus (기본) | vulkan (기본), d3d12 | 들어 있다. Vulkan을 못 열면 엔진이 D3D12로 바꾼다. 서피스의 Vulkan 드라이버는 3D 셰이더를 컴파일하다 죽는다(`UNREACHABLE executed!`, godotengine/godot#116722. 대신 고르지 않고 꺼진다). 그래서 ARM64 빌드는 d3d12가 기본이고(`project.godot`의 `driver.arm64`), x64 빌드를 스냅드래곤에서 켜면 그래픽카드 이름을 보고 d3d12로 한 번 다시 켜진다(`core/driver_pick.gd`. 환경 변수 `EVENSONG_DRIVER_PICKED`가 있으면 그대로 둔다. 다시 켜진 쪽은 콘솔에 이어지지 않으므로 x64로 잴 때는 `--rendering-driver d3d12`를 직접 준다) |
| mobile | vulkan, d3d12 | 들어 있다, 기기에서 확인 못 함 |
| gl_compatibility | OpenGL | 쓰지 않는다: HD-2D의 모형이 검게 나온다(셰이더의 물건별 값이 256개까지만 된다, R101에 확인) |

- 실제로 쓴 것은 보고서 `renderer` 줄이다(요청한 것이 안 되면 엔진이 바꾼다). `build` 줄이 `arm64`여야 네이티브다. x64 exe를 서피스에서 돌리면 `emulated`가 붙는다(에뮬레이션과 비교할 때)
- 이 데스크탑(내보낸 x64)에서 해 본 것: forward_plus·mobile × vulkan·d3d12와 gl_compatibility(네이티브 OpenGL)는 돌고 그리기 호출 수가 같다. d3d12는 렌더 CPU·GPU 시간을 주지 않고(`not reported`), 창 크기를 바꿀 때 엔진 오류 줄(`swap_chain_resize`)이 찍힌다. (이것은 2D 화면으로 잰 것이다. 렌더러 표의 gl_compatibility 줄을 본다)
- ARM64 빌드는 내보내기만 확인했다(이 데스크탑에서 실행할 수 없다)

## 폴더

| 폴더 | 내용 |
|---|---|
| `core/` | 시작과 흐름(`main.gd`), F가 하는 일(`f_key.gd`: 누르기와 안내가 같이 쓴다), 상수(`config.gd`), 명령줄(`cli_options.gd`), 스모크, 벤치마크(`bench.gd`), 저장, 효과음(`sfx.gd`, 표 `sfx_table.gd`, 듣는 곳 `sfx_ears.gd`·`sfx_scene.gd`, 둘러보기 `sfx_tour.gd`)·타격감(`feel.gd`) |
| `view3d/` | HD-2D(● R96): 세계를 3D로 그리는 화면. 규칙·저장·통신은 모른다. `view3d.gd`가 지도마다 새로 세우고, 지도의 카메라(`map_cam.gd`: 기울기·화각·땅의 깊이·늘임·발의 자리)를 고른다. 이 값을 쓰는 곳은 모두 `MapCam.now`를 읽고, 셰이더는 `use`와 `tell`이 넣는 전역 값을 읽는다. 옛 지도의 값은 `MapCam.OLD`다. 땅(`ground3d`)·땅에 누운 그림(`flat3d`)·입체(`solids3d`)·서 있는 그림(`cards3d`)·지은 벽(`walls3d`)·던전의 바위(`cave3d`: 2D 그림을 시선 방향으로 벽에 비춘다)·풀과 꽃(`decor3d`)·던전 1 바닥의 뼈와 석판(`relics3d`, 벽감은 `cave3d`)·물방울(`drips3d`)로 나뉜다. 던전 2의 보라 줄기에 흐르는 빛은 `veins.gdshaderinc`(바닥과 기둥). 놓는 것·줍는 것의 입체는 `Cards3D.bodies()`가 2D 그림마다 정한다. 입체는 `assets/concept/04-env/oak-village/src/mesh3d.py`(`solids.*`)와 `hd2d-dungeon/src/bake.py`(`dungeon.*`), `hd2d-props/src/bake.py`(`props.*`)가 굽는다(`art/hd2d/`) |
| `world/` | 월드 데이터, 지상·던전 생성기, 타일셋, 벽·앞면, 밭, 나무, 설치물 그림 |
| `actors/` | 플레이어, 캐릭터 리그와 기준점 표, 조준, 생물 그림, 스킬 상태 |
| `items/` | 아이템 표, 인벤토리, 줍기·사용 규칙, 채굴, 제작, 농사, 정화, 제단 옮기기, 건설, 상점, 기도 |
| `combat/` | 아레나(이단·생물·보스·날아가는 것), 스킬, 보스 시뮬레이션과 그림 |
| `net/` | 세션(호스트·클라이언트), 전송 형식(`NetProtocol`), 예측·보간, 스냅샷, 봇 |
| `light/` | 제단 빛·횃불·어둠, 안전 반경(`SafeZone`) |
| `ui/` | HUD, 제작·창고·상점(지금 것보다 나은 장비에 작은 초록 화살표. 연 가방과 창고의 칸에도: `Gear.betters`, 카드와 같은 것(`Gear.rival`)에 견준다. 고정한 것에 모자란 재료의 칸은 금빛 모서리: `Hud.pin_needs`, 이미 센 제작대 곁 창고는 빼고)·컬렉션 창, 가방 옆 "내 장비"(`worn_panel.gd`: 지금 무기, 모자와 상의의 칸, 막는 수의 합. 칸을 누르면 그것을 벗고 빈 칸은 윤곽(`ItemIcons.outline_of`)이다. 여섯 칸은 아직 `--test-gear=slots...` 장면에서만), 설명 카드(`info_card.gd`. 재료는 만드는 것의 아이콘까지: `Crafting.makes`. 닳은 장비는 고치는 재료와 가진 수까지), 한글 이름·설명·거부 이유(`names_ko.gd`) |
| `scenes/` | `main.tscn`(게임), `world.tscn`(맵 보기), `dev/village_front.tscn`(화풍 시험: 정면 마을 재현, 게임 흐름과 무관) |
| `art/` | `assets/concept`의 우리 그림을 바이트까지 같게 복사한 것(`test_actors.gd` 등 그 그림의 테스트가 md5로 비교). 파일별 원본은 각 `assets/concept/*/prompts.md`와 예전 README "그림 출처". `art/glow/`(그 시트로 구운 빛, `tools/bake_glows.gd`)와 `art/tiles/packed/`(땅 타일을 타일셋마다 하나로 묶은 것, `tools/build_tileset.gd`)만 도구가 만든 것 |
| `tests/` | 테스트(`run_all.gd` 러너, `run_parallel.gd` 병렬 러너와 그 시간표 `test_times.txt`, `test_*.gd`), 러너 자체 시험(`fixtures/`) |
| `tools/` | 타일셋·기준점 표·빛 그림을 만드는 도구, 냇가 마을 장면을 가볍게 하는 도구(`thin_town.gd`), 봇(한 사람처럼 노는 봇 `player_bot.gd`(초보는 피하지 않고 보통은 예고를 보고 피한다. 나머지는 같다)와 그것으로 싸움을 벌이고 표를 찍는 틀 `fight_bot.gd`, 그 틀로 지도자나 성자와 싸우는 `boss2_bot.gd`, 개 무리의 `hound_bot.gd`, 마지막 하나를 쫓는 `runner_bot.gd`, 짐을 진 자를 쫓는 `hauler_bot.gd`, 작은 사당을 부수는 `shrine_bot.gd`, 이단자 무리의 `pack_bot.gd`, 매복 방에서 싸우거나 서 있는 `ambush_bot.gd`, 예배 방의 사제에게 가는 `chapel_bot.gd`, 쉬지 않고 싸우는 `hour_bot.gd`, 그 사람 여럿을 한 아레나에 세우는 `party_bot.gd`), 행렬을 막는 `procession_bot.gd`, 정예의 한 시간 벌이를 세는 도구(`elite_income.gd`), 몇 시간 돌리는 소크(`soak.gd`) |
| `shots/` | 마일스톤 스크린샷 |

## 규칙

- **타입을 붙인 GDScript만**. `project.godot`에서 경고 5종(`untyped_declaration`, `unsafe_property_access`, `unsafe_method_access`, `unsafe_cast`, `unsafe_call_argument`)을 오류로 켰다. 자주 걸리는 것: `int(v)`·`float(v)`에 Variant(→ `var n: int = v`로 먼저 받기), Variant를 `as T`로(→ 타입 있는 변수에 대입), `Dictionary.get()` 결과를 바로 인자로, `Script.new()`(→ `GDScript`로 받기)
- Godot 4 API만(`TileMapLayer`, `@export`·`@onready`, Callable 시그널). 줄바꿈 LF
- 게임 클래스는 `class_name`을 쓴다(새 파일 뒤 임포트 한 번). `tests/`는 `class_name` 없이 `extends "res://tests/base_test.gd"`
- 게임 코드는 오토로드 `Cli` 대신 `CliOptions.current()`를 쓴다(`--script` 도구에서는 오토로드가 없다)
- **숫자**: 문서가 정하지 않은 숫자는 `core/config.gd`(또는 그 기능 파일)의 이름 붙은 상수로 두고 주석 한 줄로 구분한다: ●(문서 결정, 위치) / `PROVISIONAL`(○·? 또는 문서에 없음, 위치) / `IMPL`(에이전트 선택). README에 표를 따로 두지 않는다. 사람은 플레이해 보고 바꿀 것만 말한다
- 기계가 읽는 출력 줄은 `EVENSONG_` 접두어
- 네트워크: 게임 상태는 호스트만 바꾼다. 클라이언트의 새 요청은 새 RPC가 아니라 입력 프레임의 op로 붙이고(`NetProtocol.Op`, 크기 고정, 디코더가 범위를 먼저 봄) 호스트가 `SessionHost.run_frame`에서 검사·적용한다. 검사 규칙은 순수 함수로 두어 혼자 할 때와 호스트가 같이 쓴다. 이동은 `PlayerSim.step` 하나(호스트·예측·혼자). 월드를 바꾸는 일은 `EditLog`를 거친다(늦은 참가자는 스냅샷 + 그 뒤 편집). 플레이어 상태를 늘리면 `PlayerSim.copy`·`same_all`과 전송 블록을 같이 본다. 전송 형식을 바꾸면 `NetProtocol.VERSION`을 올린다
- 농사·정화·제단·건설처럼 월드를 바꾸는 규칙 함수는 데이터를 쓰지 않고 편집을 돌려준다. 부른 쪽이 `GameWorld.apply_edit`으로 적용한 뒤 다음 호출을 한다. 제단 자리는 저장한 값이 아니라 `data.altar_rect`·`SafeZone.for_world(data)`를 그때그때 읽는다
- 빛 레이어: 바닥·제단·건물 = `LIGHT_LAYER_WORLD`(1), 캐릭터·채집물·드롭 = `LIGHT_LAYER_ACTORS`(2). `light_mask`는 스프라이트마다 넣는다. 빛 텍스처는 `AltarLight.texture_for()` 캐시를 쓴다
- 그리기 순서는 트리 순서 + y 정렬(발 = 노드 위치). `z_index`는 디버그 선에만
- 그림은 `assets/concept`의 우리 PNG·JSON만 `art/`로 복사한다. 남의 에셋은 넣지 않는다
- 4.7.2 함정: `const`의 타입 있는 컨테이너 원소가 packed 배열이면 엉뚱한 값이 읽힌다 → 원소를 `Array`로. `get_stack()`은 내장 함수라 같은 이름의 메서드를 만들지 않는다
- 생성기나 그 상수를 일부러 바꾸면 `world/surface_gen.gd`의 `GOLDEN_HASH`를 새 값으로 바꾼다
- 막힘 바이트(성능 [7]): 이동과 시야(`Movement`, `Combat.blocks_line`·`line_clear`)는 `WorldData.blocked_grid()`의 칸마다 한 바이트를 읽는다. WALL·PLACEABLE 층은 `set_value`로 쓰면 바이트가 따라 바뀌고, 층 배열에 바로 썼으면 그 뒤 `layers_changed()`를 부른다(층을 지역 변수 `var g: PackedByteArray = data.layers[...]`로 받아 쓰는 것도 바로 쓰는 것이다. Godot 4.7.2는 같은 배열을 쓴다). 스모크와 `test_blocked`가 고친 뒤 `blocked_grid_fresh()`로 새로 짠 바이트와 맞춰 본다. 이동·시야 규칙을 일부러 바꾸면 `tests/test_blocked.gd`의 `Old`와 기록한 해시 넷도 같이 바꾼다

### 테스트 쓰는 법

`tests/test_<이름>.gd` 하나가 러너가 찾는 파일 하나다.

```gdscript
extends "res://tests/base_test.gd"

func run() -> Array[String]:
	check_eq(1 + 1, 2, "덧셈")
	var node: Node2D = add_node(Node2D.new()) as Node2D   # 루트에 붙이고, 끝나면 러너가 지운다
	await await_frames(2)
	allow_error("Node not found")                         # 일부러 내는 오류는 먼저 알린다
	node.get_node("missing")
	note("측정값 한 줄")
	return failures
```

- 헬퍼: `check`, `check_eq`, `check_ne`, `check_between`, `check_has`, `fail`, `note`, `allow_error(패턴, 횟수)`, `add_node`, `await_frames`
- 그 파일이 도는 동안 로그에 찍힌 엔진 오류·`push_error()`·실행 오류는 모두 실패다(`allow_error()`로 알린 것만 통과)
- 포트는 `Runner.free_port(Runner.port_first, Runner.port_last)`로 러너의 묶음 안에서 찾는다
- 테스트가 확인하지 않은 것은 주장하지 않는다. 새 기능의 테스트는 규칙과 회귀를 지키는 만큼만 쓴다(끝단 경우를 늘리는 것보다 기능을 먼저)

## 알려진 문제

화면·체감:

- 글자는 Galmuri9(OFL, `art/fonts/`, `ui/ui_text.gd`)로 쓴다: 안내(F·Tab이 지금 하는 일), 든 물건 이름, 알림, 창의 이름과 설명 카드, 안 되는 키의 이유(`ui/names_ko.gd`). 세션에서 호스트만 아는 거부 이유(요청이 너무 많음, 남이 방금 바꾼 칸, 기도 중의 전투)는 참가자에게 글자로 가지 않는다. 플레이테스트 12-11의 말(F를 눌렀는데 할 것이 없을 때, 쓰러진 자리 가방, 둘째 입구, 시작 무기를 손에, 사당, 제단을 들었음, 보스 알림, 들어옴·나감)은 세션에서도 나온다(전송 형식 v21: 방의 이름, 죽은 클라이언트의 가방 자리). 일시정지 메뉴는 세션에서 함께 있는 사람(이름·직분)을 보여 준다. 다른 사람의 이름은 같은 지도에서 다섯 칸 안에 있을 때 머리 위에 보인다(R84, `actors/head_name.gd`).
- 효과음은 CC0 소리(`art/sfx/`, 출처는 `art/sfx/LICENSE.txt`, 화면 쪽에서만)다. 소리마다 크기는 `core/sfx_table.gd` 한 줄. `-- --sfx-tour`는 게임 대신 모든 소리를 이름과 함께 차례로 들려주고(Enter로 표시한 줄을 콘솔에), `uv run tools/sfx/measure.py --check`는 표와 파일의 크기를 맞춰 본다. 배경음은 아직 없다(§13 R59). 아무도 들어 보지 않았다. 끝날 때 콘솔에 `EVENSONG_SFX played ...` 한 줄
- 우리가 만든 효과음(`uv run tools/sfx/signs.py`): 알리러 뛰는 이단의 뿔피리(`runner_call`, 그쪽에서 들리되 여섯 칸보다 멀게는 들리지 않는다), 순례자의 손종, 다짐을 지킨 종과 깨진 종. 이것과 무덤이 열리는 돌문, 끝난 이단의 기도, 부른 보스, 요리의 끓는 소리를 이어서 듣기: `--sfx-tour=runner_call,craft_food,tomb_open,dark_prayer,boss_called,vow_broken,vow_kept,pilgrim`
- 갑옷이 막아 낸 한 방(`Feel.MAIL`): 맞는 소리 위에 얹히는 갑옷의 소리를 견주어 듣기: `--sfx-tour=hurt,mail_iron,mail_hide,mail_silver`. 그림: `tools/desk-check/hits/mail.txt`, 입힌 원소가 더 덜어 낸 한 방의 색은 `hits/guard.txt`
- 은 곡괭이(R124, `Mining.fells`): 친 뒤에 남은 타격이 둘 이하인 벽은 그 자리에서 무너진다(`SILVER_PICK_LEFT_HITS`). 혼자 할 때와 호스트가 같은 `Mining.strike`를 부르고, 쥔 칸의 곡괭이를 넘긴다
- 철과 은 무기의 기본 공격(`Feel.METAL`): 맞는 소리 위에 얹히는 쇠의 소리를 견주어 듣기: `--sfx-tour=hit,blow_iron,blow_silver,clink,shield_hit`. 셋째 타에서는 쉰다(`Feel.third_shown`: 화면이 제 셋째 타의 그림을 보고 안다, 손님도). 그림: `tools/desk-check/hits/metal.txt`
- 허수아비에 시험 베기(`combat/straw.gd`, `Feel.straw_hit`, 화면 쪽에서만): 새 마을의 허수아비는 막힌 밀밭 안에 있어 북쪽 가장자리에서만 닿고, 화살은 밀밭 앞에서 멈춘 자리에서 이어 본다. 스킬도 맞을 때마다 숫자가 뜬다: 화면에 떨어진 것(`Arena.bursts`, `ChoiceCasts`)과 화살을 보고 `Skills.land`와 같은 셈을 한다. 그림: `tools/desk-check/straw/`
- 허수아비 곁 농부의 한마디(`world/straw_word.gd`, `Main._step_straw`, 화면 쪽에서만): 시험 베기의 숫자가 뜰 때 농부가 바깥에, 여덟 칸 안에 있으면 말한다. 그날 처음 칠 때 하나(`NamesKo.STRAW_FIRST`, 안 한 말부터), 같은 종류의 다른 무기로 바꿔 쳤을 때 어느 쪽이 나은지 하나, 하루 둘까지다. 무기 자체의 피해와 숫자가 같은 쪽일 때만 견준다: 기도의 힘이 끝났거나 무기가 부서져 숫자만 뒤집힌 때는 말하지 않는다. 누가 말하는 동안에는 하지 않고 다음에 칠 때 한다. 저장도 전송도 없다. 그림: `tools/desk-check/straw_words/`
- 타격감(`core/feel.gd`, 화면 쪽에서만): 맞음 파편(PixelLab VFX 프리셋), 피해·회복 숫자, 화면 흔들림, 맞은 쪽이 떨고 내 휘두르기의 맞는 그림이 잠깐 더 머무는 히트스톱(뒤의 그림이 그만큼 빨리 지나가고 동작의 길이는 같다), 마우스 쪽으로 살짝 밀리는 카메라. 누가 때렸는지는 맞은 쪽에 적힌다(`hurt_by`, 화면만 읽는다). 손님의 기계에는 오지 않아, 제 타격이 내려온 자리와 호스트의 틱으로 안다(`NetCombat._own_blows`. 손으로 친 것의 틱은 호스트가 돌려준 제 프레임 번호로 센다). 손님은 제 타격을 왕복만큼 뒤에 보므로, 휘두르기가 이미 끝났으면 자세는 멈추지 않는다. 멀리서 맞힌 것은 화면을 덜 흔들고 내 자세를 멈추지 않으며, 맞은 적이 더 오래 떤다. 기본 공격, 1·2번, R, 3번 스킬의 차례로 무거워진다(`Config.BLOW_WEIGHTS`: 흔들림의 길이, 맞은 적의 떨림, 내 멈칫, 쓰러져 미끄러지는 길이). 1·2·R이 땅을 치면 흙이 튄다(`Debris3D.land`). 쓰러진 적은 그림만 맞은 반대쪽으로 10px까지 미끄러지고(`actors/fall.gd`, 벽에서 멈춤) 조각이 튄다(`Debris3D.shed`, 한 번에 여덟까지). 규칙의 자리와 떨어진 물건은 그대로다. 독 피해는 숫자만 나오는데, 독에 걸린 적이 작게(3 이하) 맞아도 독으로 본다. 나무 파편은 내 도끼만 보인다. 광부의 넓은 곡괭이질은 파편 하나. 끝날 때 콘솔에 `EVENSONG_FEEL ...` 한 줄
- 2-1b 규칙 쪽 손맛(`config.gd` "2-1b"): 바쁠 때 누른 클릭·Space·스킬 키는 12틱 기억했다가 되는 첫 틱에 나간다(선입력. 하던 동작만 끝나면 되는 스킬 키와 마시기는 그 동작이 끝날 때까지 기억하고 스킬 칸에 테가 켜지며, 대시하거나 맞으면 버린다. 맞아서 비틀거리는 18틱 동안 누른 Space, 스킬 키, 마시기는 일어서는 틱에 나간다. 재사용 대기가 12틱 안에 끝나는 스킬 키도 끝나는 틱에 나간다. 스태미나가 그 안에 차지 않는 Space는 바로 "스태미나 부족"과 막대의 테로 알린다. 그 사이 핫바를 바꾸거나 다른 지도로 가면 버린다). 대시는 하던 동작을 끊는다(끊긴 동작은 효과가 없고 스킬 비용·쿨다운도 들지 않는다. 맞아서 끊길 때와 같다). 무기 기본 공격(휘두르기·화살·볼트, 스킬 제외)에 맞은 이단·생물은 4px 밀린다(보스·플레이어는 안 밀림). 같은 규칙을 모두가 돌리므로 세션은 모두 새 빌드여야 한다(전송 형식은 v15 그대로)
- 상인은 불·얼음·땅 결정을 10분에 하나씩 판다(`SHOP_SELLS`의 끝, ● R116). 성자가 쓰러진 월드에서는 은광석도 10분에 셋, 하나 30닢에 판다(`SHOP_AFTER_SAINT`, `Shop.sells_now`, ● R113). 그 전에는 창에 보이지 않고 사려는 요청은 호스트가 거절한다. 물건은 목록의 끝에만 더한다. 옛 월드는 열 때 새 물건을 채우고(저장 시험의 `fitted`에 적는다), 목록의 길이가 다른 빌드끼리는 같은 세션에 들지 못한다(`WorldSnapshot`)
- 모자(`Config.HAT_RECIPES`, `Gear.firm_against`): 상의와 방어를 나눠 갖고, 맞아도 하던 일이 끊기지 않게 한다. 철은 손으로 하는 일(마시기, 붓기, 정화, 일으키기), 은은 거기에 날아오는 것에 맞을 때 무엇이든. 입은 것은 모두 `Gear.wearing`으로 읽는다. 모자가 없던 때의 캐릭터 파일은 열 때 한 번 짝이 되는 모자를 받는다(`CharacterSave.give_hat`)
- 원소 옮기기(`Crafting.Recipe.moves`, `Gear.follows`): 마법진에서 낮은 등급의 장비에 입힌 원소를 같은 무기나 같은 부위의 더 높은 등급으로 결정 없이 옮긴다. 옛 장비는 원소가 없어진다. 등급이 같으면 옮기지 못하고(부서질 때까지 이어진다는 ● R91을 비켜 가지 않게), 이미 원소가 있는 장비에는 덮지 않는다. 모루에서 더 나은 장비를 만들 때 옮길 원소가 있으면 알려 준다(`Main._say_move`)
- 망치질(`items/hammer.gd`): 모루에서 장비를 고치거나 만든 뒤(`Hammer.heats`) 가장 밝을 때 한 번 더 누르면 그 물건은 다음 10번은 닳지 않는다. 세션에서는 화면을 보여 준 기계가 판정해 맞힌 것만 보내고(`CRAFT`의 맨 위 비트, `InputFrame.blow`), 호스트가 제 틱으로 앞뒤 12틱까지 받는다(`SessionHost._strike`). 망치질은 어느 쪽에서도 만들거나 고치거나 재료를 쓰지 않는다. 이어서 맞히면 소리가 네 음까지 올라간다(`CraftingPanel.in_time`): `--sfx-tour=craft_anvil,hammer_hit,hammer_miss`
- 갑옷의 재주(`Gear.steady_piece`, `Gear.dash_cost`): 은은 오염 웅덩이에 움찔하지 않고, 희귀는 대시에 스태미나가 35 대신 28 든다. 부서지면 없다. 대시의 값은 전송하지 않는다: 호스트와 손님의 예측이 저마다 가방에서 읽는다(`Player.dash_cost`). 그래서 모두 새 빌드여야 맞는다: 옛 v28 빌드와 만나면 대시마다 스태미나가 7씩 어긋나고, 28~34에서는 대시가 되돌려진다(형식 29가 갈라 놓는다). 보기: `--test-gear=light`, `light_on`
- 부서지면(`Hud._watch_wear`, 화면만) 이어서 쓸 예비를 말하고, 없으면 모루를 말한다: `Gear.spare`, `NamesKo.gear_broke`. 그림은 `tools/desk-check/broke/`(`broke_spare`)
- 만든 것이 날아간다(`ui/made_view.gd`, 화면만): 제작 창의 줄에서 가방의 칸으로. 닿은 뒤(`Main.UP_AFTER_TICKS`) 더 나은 장비면 몸이나 헌 무기의 칸으로 간다(`Main._watch_up`, 규칙은 `Gear.to_take_up`, 그림은 `tools/desk-check/take_up/`). 소리와 같은 자리(`Hud._sounds`)에서 가방이 바뀐 것을 보고 정하므로 세션에서도 같다. 창이 열린 동안 주운 것과 받은 것은 날지 않는다(`MadeView.made_at`)
- 휘두른 자국(`actors/swing_arc.gd`, 화면만): 새 몸(`actors/tall/`)으로 보이는 팔라딘, 약초사, 광부의 기본 공격은 맞는 틱부터 9틱 동안 흰 자국을 남긴다. 옛 몸은 그림 안에 있다. 직업과 보는 쪽마다 어느 손으로 치는지는 그 파일의 `LEFT`이니, 공격 그림을 바꾸면 그 표도 본다. 보기: `tools/desk-check/swing_arc/list.txt`
- 기본 공격의 셋째 타(`combat/third_hit.gd`, `config.gd` `THIRD_HITS`; 세션에서는 호스트가 세고 손님은 그 빛만 받는다): 앞의 타와 150틱 안에 이어서 셋째로 맞힌 기본 공격이 무기마다 다르게 든다(밀침, 뒤의 적 하나까지, 옆의 적 둘까지 절반, 비틀거림, 느려짐). 우두머리는 세기만 하고 희귀 동물은 세지도 않는다. 맵을 떠나면 처음부터
- 세션에서 맞았는지 재기(M4b 판정, `net/session_host.gd` `_attack`): 호스트가 제 상태로, 손님의 입력을 처리하는 그 틱에 잰다. 손으로 치는 것(기본 공격, 내려치기, 내리찍기, 휩쓸기)만은 손님의 화면이 적을 6틱 늦게 그리는 만큼 6틱 전의 자리로도 잰다(`combat/foe_trail.gd`, `Player.sees_late`): 지금 자리와 그 자리 가운데 하나에 닿으면 한 번 맞는다. 벽은 자리마다 따로 보고, 밀리거나 돌진하거나 막 나온 적은 지금 자리로만 잰다. 화살, 빛, 원 모양의 스킬, 보스, 오가는 시간은 되감지 않는다
- 화살 쳐 내기(`combat/swat.gd`): 근접의 기본 공격이 닿는 틱부터 6틱 동안 그 호 안에 들어온 석궁의 화살은 떨어진다. 세션에서는 호스트가 제 틱으로 판정하고, 화살이 멈춘 까닭 `struck`에 누구의 휘두르기인지(자리)를 실어 모두의 화면에 같은 쇳소리와 불꽃을 보인다. 손님은 오가는 시간만큼 일찍 휘둘러야 한다(대시로 피할 때와 같다). 두 창으로 보기: `tools/desk-check/swat_session/list.txt`
- 벽에 닿은 칼(`combat/blade_wall.gd`, 화면과 소리만): 아무도 못 맞힌 기본 공격의 칼끝이 벽, 나무, 문에 닿으면 부스러기와 짧은 소리가 난다. 규칙도 전송도 모르고, 손님의 화면에서도 같다. 세션에서는 화면 안에 있는 다른 사람의 것도 보인다(소리는 반, 부스러기만): 손님은 남의 겨눔을 여덟 방향으로만 알아서 앞의 세 칸을 본다. 보기: `tools/desk-check/blade_wall/list.txt`
- 시프의 시험 판(`combat/thief.gd`, `config.gd` `THIEF_*`, `--test-thief`, 혼자만): `Config.CLASSES`에 없는 클래스라 저장, 전송, 메뉴, 봇이 모른다. 깃발을 주면 아무것도 저장하지 않고 화면 왼쪽 아래에 그 말이 늘 있으며, 세션·월드·캐릭터·클래스 깃발과 함께 주면 시작하지 않는다. 쌍검을 들고 두 배 빠르기로 베고(`Player.pace`), 휘두른 수로 세어 둘째 칼질만 적을 비틀거리게 하고 밀며 검을 닳게 한다(대상이 바뀌어도 이어 센다). 맞힌 칼질마다 연계(자원 칸)가 5씩 차고 체력이 깎이는 공격을 맞으면 0이다(독, 웅덩이, 불바닥은 빼고). 셋째 타는 없다. 스킬 셋(`THIEF_KIT`, `THIEF_SKILLS`: 1 파고들기, 2 연속 베기, R 마무리 일격)은 `Skills.ALL`에 넣지 않고 `Skills.row_of`·`kit_skill`이 시프일 때만 찾아 준다. 파고들기는 0.2초 동안 규칙 좌표가 적의 반대편으로 미끄러지고(`Thief.slide`, 발로 갈 수 있는 길만) 그동안 맞지 않는다. 대시는 쉬는 시간 없이 이어지고(`Thief.dashed`) 끝난 뒤 60틱 안에 처음 맞힌 칼이 연계 10을 준다(막대 끝에 옅게 보인다). 옷은 빌린 것이고 `THIEF_LOOK`만 바꾸면 된다(몸이 든 것은 아직 검의 그림이다)
- 시프의 쌍검(`Config.THIEF_GEAR`: 처음 것, 철, 은): `ItemDB.set_trial`이 `--test-thief`인 판에서만 물건 표와 제작 줄의 끝에 붙이고, 다음 판이나 메뉴가 떼어 낸다(`Main._ready`, `TitleMenu._ready`). 값, 닳기, 고치기, 상인이 쳐주는 값은 검의 줄을 그대로 쓴다(`Gear.like`). 번호를 따로 받지 않았으므로 붙어 있는 동안에는 `SaveStore.stage`가 어떤 파일도 쓰지 않는다. 정식이 되면 번호를 받고 이 켜고 끄는 것을 없앤다
- 시프의 3번 칸(`THIEF_CHOICES`, `--test-thief --test-choice`, 저장하지 않는다): 그림자 잇기는 마우스에 가까운 적부터 마지막 적의 3칸 안으로 다섯까지 이어 벤다(`Thief.chain`이 누를 때 차례를 정한다. 같은 적은 한 번, 둘뿐이면 둘에서 끝, 차례 전에 죽은 적은 건너뛰고 채우지 않는다). 첫 칼부터 끝까지 맞지 않고, 스킬 피해에는 연계가 붙지 않는다. 허물벗기는 2초 안에 연계를 끊을 첫 공격 하나를 대신 맞고(`Thief.sheds`, `Player.take_hit`이 `PlayerSim.SHED`를 준다) 둘레의 이단이 멈칫한다. 그림은 `view3d/thief_scenes.gd`(몸의 층마다 비치는 카드), 막대의 테두리는 `hud.gd` `HUSK_FRAME`
- 들고 있는 도구는 휘두를 때만 보인다(걷기·idle의 도구 레이어는 ○ concept-art-brief §5.6 2단계)
- 보스: 곁에 선 사람·이단이 휘두르기 불과 시체 불씨를 가리는 것은 R54에 그대로 두기로 했다

규칙·세션:

- 기도 답은 호스트가 0.5초 여유로 받아 잃은 메시지가 없으면 왕복 약 450ms까지 견딘다
- 호스트를 잃고 혼자 계속한 참가자의 캐릭터 파일로 아이템이 복사될 수 있다(2026-11-24 사람이 그대로 둠)
- 프로세스를 강제로 끝내면 마지막 저장 뒤의 진행은 남지 않는다
- Steam은 넣지 않았다(전송 계층 자리만, `--transport=steam`은 unavailable)
