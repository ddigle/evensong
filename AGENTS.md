# AGENTS.md

모든 AI 코딩 에이전트(Claude Code, Codex 등)가 공통으로 따르는 프로젝트 규칙. Claude Code는 CLAUDE.md를 통해 이 파일을 읽는다.
공통 규칙은 이 파일에만 쓴다. Codex는 CLAUDE.md를 읽지 않으므로, CLAUDE.md에는 Claude Code에서만 의미 있는 내용만 둔다.

## 프로젝트

가제: Evensong: The Nine Lamps (이븐송: 아홉 등불). 확정 전이므로 코드·패키지·저장소 이름에는 짧은 식별자 `evensong`을 쓴다.

종교적 색채의 어두운 세계에서 최대 9인이 고정 클래스 9종(3직분 × 3)으로 협동하는 탑다운 도트 샌드박스 어드벤처.
지상(연속 맵, 사는 층) + 던전(별도 맵, 나가는 층). 제단(배치형 코어)이 중심.
창이 있는 게임은 모두 HD-2D로 그린다(R96·R101, game-concept §10·§14 2-2e). 규칙은 2D 좌표 그대로이고 그리는 쪽만 3D다.

## 문서가 기준이다

- docs/game-concept.md — 무엇을 만드는가 (컨셉, 클래스, 세계관, 아트, 범위)
- docs/gameplay-design.md — 어떻게 플레이되는가 (층 1~5)
- docs/concept-art-brief.md — 컨셉아트 제작 절차, 프롬프트, 북극성
- docs/loop.md — 사람 없이 이어서 일할 때(`/goal`, 또는 이어서 돌리라고 했을 때)의 규칙 (R88). 갈래별 할 일은 docs/loop-*.md (R95). 루프에서는 아래의 PR·머지와 ○ 확인 규칙보다 먼저다
- docs/design/ — 항목별 설계 세션의 규칙(README.md)과 결과 (R111)

규칙:
- 저장소의 docs/가 유일한 원본이다 (2026-10-02부터. R13까지 Claude 채팅에서 쓰던 사본은 더 쓰지 않는다)
- 구현 전에 관련 문서를 읽는다. 문서와 코드가 다르면 문서가 기준이다
- 표기: ● 결정 / ○ 제안(미확정) / ? 결정 필요. ○와 ?는 구현 전에 사람에게 확인한다
- 문서 수정은 `docs/<이름>` 브랜치의 PR로 한다. 결정이나 내용을 바꾸면 고친 문서의 상태 줄을 갱신하고 "변경 이력"에 라운드 번호로 한 줄 남긴다. 라운드는 프로젝트 전체의 마지막 R + 1이다 (문서마다 따로 세지 않는다. 한 PR에서 고친 문서는 같은 번호). 오탈자 수정은 이력 없이 PR만
- 문서는 짧게 쓴다 (R57, 사람이 정함). 문서 라운드는 사람의 결정이나 문서 내용이 바뀔 때만 연다(머지마다 열지 않는다). 구현 기록(game-concept §13의 마일스톤 줄)은 세 줄 안으로 무엇을 만들었는지만 쓰고, 세부는 코드와 game/README.md에 둔다. "사람이 할 확인"은 남은 것만 짧은 목록으로 둔다. 변경 이력은 한 줄이다
- 수직 슬라이스 범위(game-concept §12)와 2차 단계(game-concept §14) 밖의 기능은 만들지 않는다

## 작업 방식

- 기능마다 브랜치: `feat/<짧은-이름>`, 문서는 `docs/<이름>`, 에셋은 `art/<이름>`
- main에 직접 커밋하지 않는다. PR로 올린다 (예외: 저장소 초기 커밋)
- PR은 에이전트가 만들고 머지까지 한다 (`gh pr create`, `gh pr merge <번호> --merge --delete-branch`). 사람이 PR에 보류나 수정을 요청했으면 머지하지 않는다. 충돌이 나면 브랜치에 main을 머지해 해결한 뒤 머지한다
- 에이전트를 동시에 돌릴 때는 에이전트마다 작업 트리를 따로 쓴다 (예: `git worktree add ../evensong-codex -b feat/<이름> main`). 한 브랜치는 한 에이전트만 쓴다
- 커밋 메시지는 한국어 가능. 무엇을·왜를 한 줄로
- 화면에 보이는 것을 먼저 한다 (R57, 사람이 정함). 새 기능은 혼자 하는 판으로 먼저 만들어 사람이 손맛을 보게 하고, 세션(멀티플레이) 판은 그 뒤에 묶어서 붙인다. 그림·소리·글자·메뉴처럼 체감되는 일을 네트워크·끝단 처리보다 앞에 둔다
- 레퍼런스 먼저 (R58, 사람이 정함). 모두 새로 만들지 않는다. 단계(마일스톤)를 시작할 때 쓸 수 있는 것을 먼저 찾는다: ① 우리 것(game-concept §8 레퍼런스 게임, 스파이크, `C:\dev\share\refs` 팩의 구성) ② Godot 애드온·템플릿, CC0·OFL 에셋, 생성 도구(PixelLab 효과음·음악·VFX, 힉스필드). 라이선스(공개 저장소라 MIT·CC0·OFL 등 재배포되는 것만 저장소에, 라이선스 파일 함께), Godot 4.7.2 호환, 호스트 권한 구조와 맞는지(손맛 효과는 화면 쪽만, `Engine.time_scale` 금지)로 거른다. 후보마다 그대로 / 고쳐 쓰기 / 참고만 / 새로 짜기와 이유 한 줄을 PR 설명에 남긴다
- 검증은 한 번 (R57, 사람이 정함). 리뷰는 한 명이 한다(여러 검토자를 겹쳐 돌리지 않는다). 작업 중에는 바뀐 부분의 테스트(`--only=`)와 스모크만 돌리고, 전체 테스트는 마일스톤을 머지하기 전에 한 번 돌린다. 테스트는 규칙과 회귀를 지키는 만큼만 쓰고, 드문 끝단 경우를 늘리는 것보다 기능을 먼저 한다
- 큰 바이너리(컨셉아트 원본, 영상, 오디오, .aseprite)는 Git LFS (.gitattributes 참조)

## 에셋

- 폴더: assets/concept/01-keyart, 02-sheets, 03-pixel, 04-env, 05-ui
- 파일명: `paladin_v03.png`, 채택본은 `_final`
- 각 폴더의 prompts.md에 도구·모델·프롬프트·레퍼런스·job id·비율·품질을 기록한다. 시드는 모델이 지원할 때만. 재현 가능해야 한다
- 생성 이미지의 호스팅 URL은 만료될 수 있으므로 생성 직후 저장소에 내려받는다
- 구매한 레퍼런스 팩(itch.io 등)은 저장소 밖 `C:\dev\share\refs\<이름>\`에 둔다 (README "기기 간 파일 옮기기"). 저장소가 공개라 커밋하면 재배포가 된다. 에이전트는 구성(파츠 목록, 프레임 수, 성장 단계 등)만 읽고 문서에는 우리 말로 옮긴다. 팩의 이미지는 생성 도구에 넣지 않는다 (아래 PixelLab 규칙과 같음)

### 이미지 생성 (힉스필드 MCP)

- 힉스필드 MCP가 연결된 에이전트만 생성한다. 연결되지 않은 에이전트는 필요한 이미지를 PR 설명이나 Issue로 요청한다
- 생성 전에 `generate_*` 호출에 `get_cost: true`를 넣어 크레딧을 먼저 확인하고 사람에게 알린다 (잔액은 `balance`). 여러 장은 사람이 승인한 수만큼만
- 기본 모델은 Seedream 5.0 Lite, `model: "seedream_v5_lite"`. 도구의 기본 모델은 다르므로 매번 명시한다. 옵션은 `quality`(basic/high, 기본 basic)와 `aspect_ratio`뿐이고 시드·네거티브는 없다. 레퍼런스는 `medias`로 넣는다
- 북극성을 레퍼런스로 넣는다(성화 UI 제외): `assets/concept/04-env/solid-look/village_solid_v01.png`를 `media_upload`로 올리고 그 id를 `medias: [{ value: "<id>", role: "image_references" }]`로 (북극성 R94, 코드로 만든 그림. docs/concept-art-brief.md §0)
- 장면을 복사하면 안 되는 생성(캐릭터 시트, 오브젝트, 타일)에는 프롬프트에 "use the reference only for its palette and warm colour temperature; do not copy its scene"을 넣는다. 화풍은 단계마다 브리프가 정하고, 성화 UI에는 북극성을 넣지 않는다

### 픽셀 에셋 생성 (PixelLab MCP)

- PixelLab MCP가 연결된 에이전트만 생성한다. 화풍 규칙은 docs/concept-art-brief.md §5.6
- 생성 전에 비용을 사람에게 알리고 승인받은 횟수만 쓴다. 비용은 도구 설명의 generation 수로 계산하고(Pro Flash는 `get_pro_flash_capabilities`로 무료 견적), 잔액은 `get_balance`
- 다른 사람의 에셋(itch.io 팩 등) 이미지는 생성 도구에 넣지 않는다. 레퍼런스는 우리 이미지(북극성, 시트, 채택 스프라이트)만
- 결과는 생성 직후 저장소에 내려받고, prompts.md에는 다운로드 URL 대신 job·character·tileset id를 적는다 (URL에 계정 경로가 들어가고 저장소는 공개다)

## 엔진

● Godot 4.7 (game-concept §13, R30). 공식 4.7.2-stable 빌드로 고정하고 저장소 밖(WSL `~/tools/godot/4.7.2/`, Windows `C:\dev\tools\godot\4.7.2\`)에 둔다(설치는 README, 내보내기 템플릿 포함). 버전을 올리는 것은 사람이 정한다.
- 에이전트는 WSL에서 `Godot_v4.7.2-stable_linux.x86_64`(Windows에서는 콘솔 빌드 `Godot_v4.7.2-stable_win64_console.exe`)를 `--headless`로 돌려 임포트·테스트·내보내기를 한다. 명령과 테스트 러너 형식은 `game/README.md`를 본다. 스크린샷·렌더 측정은 창이 필요해서 `--headless`로는 안 된다. 에디터(`-e`)는 사람이 연다
- 타입을 붙인 GDScript만 쓴다(C# 없음). Godot 4 API만 쓴다(TileMapLayer, `@export`·`@onready`, Callable 시그널)
- `game/`이 수직 슬라이스 프로젝트다(2026-10-21 시작, game-concept §13). 구조·명령·테스트·규칙은 `game/README.md`에 있다. 문서가 정하지 않은 숫자는 `game/core/config.gd`(또는 그 기능 파일)의 이름 붙은 상수로 넣고 `PROVISIONAL` 주석 한 줄(근거나 문서 위치)을 단다. README에 임시값 표를 따로 두지 않는다 (R57). 에이전트가 알맞은 값을 고르고, 사람은 플레이해 보고 바꿀 것만 말한다
- `prototypes/engine-spike/`는 버리는 시험 프로젝트다. 스파이크 코드는 참고만 한다

개발 기기는 Windows 11 x64 데스크탑(Ryzen 9 9950X3D, RTX 5090)이다. 코드·테스트·내보내기는 그 안의 WSL에서 하고, 플레이·에디터·스크린샷·성능 측정은 Windows에서 한다(R87, 설정은 README "WSL에서 개발하기"). 스크린샷과 측정은 에이전트가 `tools/desk-check/run.sh`로 직접 한다(● R107, 규칙은 docs/loop.md). WSL의 화면은 Forward+가 CPU로 돌아서 그림이나 성능의 근거로 쓰지 않는다. Windows에서만 도는 확인(파일 잠금 `icacls` 검사, 내보낸 exe의 스모크, ARM64)은 배포 전에 Windows에서 한다. 원격에서는 SSH로 접속해 쓰기도 한다. SSH 세션에는 GUI가 없으므로 로그인 창이나 엔진 에디터가 필요한 일은 사람에게 넘긴다. 에이전트는 다른 환경(클라우드 컨테이너 등)에서 돌 수도 있다. 배포 빌드는 x86_64다.
