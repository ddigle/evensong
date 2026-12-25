# thief-draft — 시프 시안 (R91, 1단계)

사람이 고르기 전의 시안이다. 생성 0회: 코드와 손으로 찍은 점뿐이라 도구·모델·job id가 없다. 게임의 클래스, 아이템, 규칙은 이 그림을 모른다.

- 다시 만들기: `uv run -q --python 3.14.6 assets/concept/03-pixel/thief-draft/src/thief.py all --copy` → Godot `--import`
- 몸은 `04-env/fable-surface/src`의 조각 인형을 그대로 부른다(그쪽 파일은 고치지 않았다). 머리와 몸통이 지금 몸과 픽셀까지 같다
- 허리의 쌍검: `sig_thief_blades_d01.png`(A, 양 허리, 권장), `sig_thief_blades_d01b.png`(B, 등허리에 교차). 가죽 칼집은 1배에서 잎사귀로 보여 뺐다
- 휘두르기: `body_d01_twin.png`, 검과 같은 배치(8장, 64칸, 첫 칸은 시작 그림). 오른손 베기는 둘째 장, 왼손 베기는 여섯째 장에 맞는다. 0.8초에 두 번
- 3D 화면에서는 발 아래로 몇 px 내려간 그림이 땅에 묻힌다. 그래서 칼끝을 아래로 세우지 않고 궤적은 y 35 위에 둔다
- 아이콘(16x16, `src/icons.py`): slip 파고들기, parry 흘려 베기, flurry 연속 베기, cross 가로질러 베기, finish 마무리 일격, dance 칼춤. 대조표 `icons_d01.png`
- 숫자 견주기: `python3 assets/concept/03-pixel/thief-draft/src/balance.py` (다섯 클래스는 `config.gd`에서 읽는다)
- 게임 화면: `thief_d01_ingame_*`. 데스크탑 윈도우(RTX 5090)에서 `tools/desk-check`로 한 장씩 찍어 이었다. 옵션은 `--test-look=thief[:<걷기 장 0..5>]`, 휘두르기는 `--test-look=thief --test-action=sword:<1..8>`
- 고른 뒤: `game/art/fable/draft/`와 `--test-look`은 진짜 클래스로 바꾸면서 지운다
