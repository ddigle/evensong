@AGENTS.md

## Claude Code 전용

공통 규칙(힉스필드 사용 규칙 포함)은 AGENTS.md에 있다. 여기에는 Claude Code에서만 의미 있는 내용만 둔다.

- 힉스필드 MCP 연결은 claude.ai 커넥터 또는 `claude mcp add --transport http higgsfield https://mcp.higgsfield.ai/mcp` 중 하나만 쓴다. 둘 다 등록하면 같은 도구가 두 벌 생긴다
- PixelLab MCP는 `claude mcp add pixellab https://api.pixellab.ai/mcp -s user -t http -H "Authorization: Bearer <토큰>"`로 사람이 등록한다. 프로젝트(local) 범위는 경로 대소문자(`C:\dev` / `C:\Dev`)가 다르면 잡히지 않으므로 `-s user`를 쓴다. 토큰은 저장소에 넣지 않는다 (`-s project` 금지)

- WSL의 샌드박스 안에서는 Godot이 `/tmp`에 못 쓴다(`TMPDIR`은 무시한다). 내보내기는 종료 코드 0으로 끝나도 `project.binary`가 빠진 exe가 나오고, 저장·벤치 테스트가 실패한다. 내보내기와 그 테스트는 샌드박스 밖에서 돌리고, 내보내기 로그에 `ERROR`가 없는지 본다

### 토큰을 아끼는 진행 (R57, 2026-11-29 사람이 정함)

- Workflow 도구(여러 에이전트)는 여러 파일에 걸친 큰 기능 하나에만 쓴다. 작은 수정, 문서, 그림 한 줄 바꾸기, 조사는 직접 하거나 에이전트 하나로 한다. ultracode가 켜져 있어도 이 규칙이 먼저다
- 워크플로를 쓸 때도 검토자는 하나다(AGENTS.md "검증은 한 번"). 같은 일을 에이전트에게 맡긴 뒤 직접 다시 하지 않는다
- 진행 지도 같은 아티팩트는 사람이 요청할 때만 올린다
- 큰 파일(game/README.md, docs)은 필요한 줄만 읽는다(Grep으로 찾고 offset·limit으로)
- 큰 작업이 끝나면 사람에게 새 세션을 권한다(긴 세션 하나를 이어 쓰면 맥락 요약과 다시 읽기가 쌓인다)
