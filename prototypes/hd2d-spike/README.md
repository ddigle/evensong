# HD-2D 시험: 큰나무 마을 광장

버리는 시험 프로젝트다. 게임(`game/`)과 코드를 나누지 않고, main에 머지하지 않는다. 사람이 해 보고 A(지금 방식 유지)와 B(HD-2D로 바꾸기, R5 "3D 배제"를 바꿈) 중에 정한다.

## 무엇인가

- 옥토패스 트래블러처럼 세계는 3D, 텍스처와 캐릭터는 도트다. 카메라는 원근(시야각 26도, 기울기 38.3도)이고 빛, 그림자, 흐림은 실시간이다
- 마을은 새로 만들지 않았다. `assets/concept/04-env/oak-village/src`의 입체 모델을 읽어 메시와 도트 텍스처로 바꿨다(`tools/bake3d.py`). 캐릭터와 바닥은 `game/art`의 그림을 복사한 것이다
- 유료 생성은 쓰지 않았다

## 돌리기

    G=~/tools/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64
    uv run -q --python 3.14.6 --with pillow --with numpy tools/bake3d.py   # 모델을 바꿨을 때만
    $G --headless --path . --import
    $G --headless --path . -- --selftest                                   # 걷기, 겨누기, 공격, 벽
    $G --headless --path . --export-release "Windows Desktop" build/evensong-hd2d.exe
    $G --headless --path . --export-release "Windows ARM64" build/arm64/evensong-hd2d.exe

조작은 화면에 나온다. 속도 재기는 F9(또는 `-- --bench`)이고 결과는 화면과 `%APPDATA%\EvensongHD2D\bench_*.txt`에 남는다. 가벼운 렌더러로 보려면 `--rendering-method mobile`.

Windows에서는 D3D12로 그린다. 스냅드래곤(Adreno X1)의 Vulkan 드라이버는 Forward+의 3D 셰이더를 컴파일하다 `UNREACHABLE executed!`를 찍고 죽는다(서피스 윈도우에서 겪음, godotengine/godot#116722). D3D12에서는 GPU·CPU 시간 칸이 0으로 나올 수 있어서 fps와 ms로 본다.

## 좌표

1단위 = 16px. 마을 px (x, y) → (x/16, 높이/16, y/0.62/16). 움직임과 충돌은 게임처럼 2D px에서 하고, 3D는 그리기만 한다. 마우스는 화면에서 땅으로 쏜 선이 닿는 곳이다.

## 아직 모르는 것, 하지 않은 것

- WSL에는 소프트웨어 그래픽뿐이라 진짜 그래픽카드에서 본 적이 없다. 속도와 최종 색은 사람이 데스크탑 윈도우와 서피스 윈도우에서 본다
- 이단은 서 있기만 한다(맞고, 쓰러지고, 3초 뒤 일어남). 세션, 저장, 던전, 땅 파기, 메뉴는 없다
- 무기 겹치기와 빛나는 부분(emissive)은 캐릭터에 붙이지 않았다
- 그림자가 삼각형의 대부분을 쓴다. B로 가면 먼 나무에 가벼운 그림자용 메시를 쓴다
