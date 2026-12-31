# 시작 화면의 밤 마을 (R107, 2026-12-25)

생성 0회. 게임이 스스로 그린 큰나무 마을(제단 2단계, 밤)을 낮은 카메라로 찍은 것이다. `game/art/title/night.webp`(1920x1080, 품질 92).

다시 찍기: `capture.gd` 곁에 목록 파일(`script|capture.gd|--time=night --test-altar-tier=2 --village=oak`)을 두고 `tools/desk-check/run.sh`로 돌린다. 받은 `cap0.png`을 webp로 바꾼다. 제단의 자리가 바뀌면 `TitleBack.LIGHTS`를 고친다.

## 냇가 마을 (`--map=new`일 때만)

생성 0회. 게임이 스스로 그린 냇가 마을(제단 2단계, 밤)을 게임의 새 구도 그대로 찍은 것이다. 새 맵의 그림은 저장소에 없으므로 이 그림도, 그 `river_turned.webp.import`도 넣지 않는다. `game/art/title/river_turned.webp`(1920x1080, 품질 92)가 있는 빌드에서만 보이고, 없으면 큰나무 마을이 나온다.

다시 찍기: 새 맵의 그림이 있는 빌드에서 `river.gd` 곁에 목록 파일(`script|river.gd|--map=new --look=ma --weather=clear --seed=8 --time=night --test-altar-tier=2 --test-no-spawns --test-no-creatures --class=paladin`)을 두고 위와 같이 돌린다. 받은 `river_turned.png`을 webp로 바꾸고, 임포트 설정은 `night.webp.import`와 같게 한다(밉맵이 있어야 작은 창에서 떨리지 않는다). 자리를 옮기면 `TitleBack.RIVER_LIGHTS`도 고친다. 메뉴와 함께 보기: `tools/desk-check/title/list.txt`.
