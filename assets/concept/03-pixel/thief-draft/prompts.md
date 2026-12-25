# thief-draft — 시프 시안 (R91, 1단계)

사람이 고르기 전의 시안이다. 생성 0회: 코드와 손으로 찍은 점뿐이라 도구·모델·job id가 없다. 게임의 클래스, 아이템, 규칙은 이 그림을 모른다.

- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/03-pixel/thief-draft/src/thief.py all` (1차), `src/thief2.py` (2차), `src/thief3.py` (3차), `src/thief4.py` (4차), `src/thief5.py --copy` (5차, 이어서 Godot `--import`)
- 몸은 `04-env/fable-surface/src`의 조각 인형을 그대로 부른다(그쪽 파일은 고치지 않았다). 머리와 몸통이 지금 몸과 픽셀까지 같다
- 허리의 쌍검: `sig_thief_blades_d01.png`(A, 양 허리, 권장), `sig_thief_blades_d01b.png`(B, 등허리에 교차). 가죽 칼집은 1배에서 잎사귀로 보여 뺐다
- 휘두르기: `body_d01_twin.png`, 검과 같은 배치(8장, 64칸, 첫 칸은 시작 그림). 오른손 베기는 둘째 장, 왼손 베기는 여섯째 장에 맞는다. 0.8초에 두 번
- 3D 화면에서는 발 아래로 몇 px 내려간 그림이 땅에 묻힌다. 그래서 칼끝을 아래로 세우지 않고 궤적은 y 35 위에 둔다
- 아이콘(16x16, `src/icons.py`): slip 파고들기, parry 흘려 베기, flurry 연속 베기, cross 가로질러 베기, finish 마무리 일격, dance 칼춤. 대조표 `icons_d01.png`
- 숫자 견주기: `python3 assets/concept/03-pixel/thief-draft/src/balance.py` (다섯 클래스는 `config.gd`에서 읽는다)
- 게임 화면: `thief_d01_ingame_*`. 데스크탑 윈도우(RTX 5090)에서 `tools/desk-check`로 한 장씩 찍어 이었다. 옵션은 `--test-look=thief-<a|b|c>[:<걷기 장 0..5>]`, 휘두르기는 `--test-look=thief-a --test-action=sword:<1..8>`
- 고른 뒤: `game/art/fable/draft/`와 `--test-look`은 진짜 클래스로 바꾸면서 지운다

## 2차 (사람: 1A 2A RA 칼B + 거꾸로 쥐고, 더 얇게, 더 X자로)

- `sig_thief_blades_d02<멘 모습>_<칼>.png`: 멘 모습 a 낮은 X, b 높은 X(칼자루 위), c 높은 X(칼자루 아래). 등 표식 자리(몸 뒤, 북쪽만 앞)
- `body_d02_twin_<휘두르기>_<칼>.png`: 휘두르기 a 감아 베기, b 내리찍기. 칼은 a 곧은, b 휜, c 바늘(외곽선을 아래와 오른쪽에만)
- 게임의 묶음(SETS): a = 멘a 칼a 휘a, b = 멘b 칼b 휘b, c = 멘c 칼c 휘a. 대조표 `contact_d02.png`

## 3차 (사람: 단검으로 짧게, 동작이 어색함)

- `sig_thief_blades_d03<멘 모습>_<칼>.png`: a 칼자루가 어깨 옆으로 보임(날 +2px), b 손에 든 길이 그대로
- `body_d03_twin_<휘두르기>_<칼>.png`: 휘두르기 a 엇갈려 베기, b 찍기, c 가위 베기. 단검은 a 곧은(날 5px), b 휜(5.5px), c 조금 긴(7px)
- 길이는 `STEEL` 하나에서 나온다. 궤적은 칼끝을 지나게 계산하고, 칼과 팔뚝의 각도와 전체 폭을 실행할 때마다 찍는다
- 게임의 묶음(SETS): a = 멘a 칼a 휘a, b = 멘b 칼b 휘b, c = 멘a 칼c 휘c (2차 그림은 게임에서 뺐다). 대조표 `contact_d03.png`

## 4차 (사람: 단검 공격 동작이 여전히 어색함, 다른 게임에서 레퍼런스)

레퍼런스에서는 자세와 시간의 짜임만 읽었다. 그 그림은 저장소에 없고 생성 도구에도 넣지 않았다. 본 날 2026-12-26.

| 본 것 | 어디 | 가져온 것 | 분류 |
|---|---|---|---|
| Children of Morta, Kevin | [스팀](https://store.steampowered.com/app/330020/) 예고편 "11 facts" 1:27 | 치는 순간에는 칼 대신 몸 앞의 굵은 초승달 하나, 이어서 테두리만 남아 부서진다 → 휘두르기 a | 참고만 |
| Sea of Stars, Serai | [스팀](https://store.steampowered.com/app/1244090/) 예고편 "Accolades" 0:52 | 두 칼을 들고 선다(약 0.2초), 낮게 뛰어든다(약 0.07초), 멈춘다(약 0.23초), 등을 보이며 돈다 → 휘두르기 b | 참고만 |
| SLYNYRD Pixelblog 9 | [강좌](https://www.slynyrd.com/blog/2018/9/8/pixelblog-9-melee-attacks) | 치는 장 0.05초, 맞은 장 0.1초, 곧게 뻗는 잽과 크로스 → 휘두르기 c, 셋의 시간 | 참고만 |
| c2games Dual Daggers (Top-Down) | [itch.io](https://c2games.itch.io/pixel-art-dual-daggers-animations-top-down), 유료 | 공개 미리보기에서 칼질마다 몸 전체가 접히고 펴지는 것 | 참고만 (사지 않음, 라이선스는 ZIP 안에만 있어 못 봤다) |

- `body_d04_twin_<휘두르기>_<칼>.png`: a 굵은 초승달, b 뛰어들어 돌기, c 주먹처럼 지르기. 멘 모습과 단검은 3차 그대로
- 장마다의 시간은 `MS`(100, 50, 100, 150ms를 두 번). 칼이 팔뚝과 50도 안쪽으로 가까워지면 `measure()`가 멈춘다
- 게임의 묶음(SETS): 셋 다 멘a 칼a, 휘두르기만 a, b, c. 대조표 `contact_d04.png`, `thief_d04_before.gif`는 3차 휘두르기 a

## 5차 (사람: 거꾸로 쥐기를 취소하고 바로 쥐기, 동작을 자연스럽게 다시)

- 바탕은 우리 팔라딘의 칼질(`04-env/fable-surface/src/poses.py`의 sword): 칼이 모든 장에 보이고, 한 장에 크게 긋고, 멈춘 자리에서 돌아온다. 시간의 나눔은 4차(SLYNYRD)에서 이어받았다
- `body_d05_twin_<휘두르기>_<칼>.png`(12장, 첫 칸은 시작 그림): a 이어 베기, b 베고 찌르기, c 가위 베기. 멘 모습과 단검은 3차 그대로
- 장마다의 시간은 `TICKS`(60분의 1초: 3, 5, 3, 5, 4, 4를 두 번). `measure()`가 칼과 팔뚝의 각도(50도 이하), 장 사이에 손과 칼이 움직인 폭을 찍는다. 궤적은 칼끝에서 계산한다
- 게임의 묶음(SETS): 셋 다 멘a 칼a, 휘두르기만 a, b, c(4차 그림은 게임에서 뺐다). 한 장만 보기: `--test-look=thief-a:<틱> --test-action=sword:<n>`은 (n-1) x 6 + 틱째의 그림. 대조표 `contact_d05.png`, `thief_d05_before.gif`는 4차 휘두르기 a
