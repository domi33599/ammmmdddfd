# 애완인간 상점 (MVP)

Godot 4.7 (Compatibility 렌더러) 프로젝트. 기획: `../GAME_DESIGN_MVP.md`

- 실행: Godot 4.7에서 `game/project.godot`을 열고 F5
- 조작: 마우스. `Esc` 메뉴, `F11` 전체 화면 전환, 우클릭으로 도구 내려놓기
- 저장: `user://save.json`. 하루 정산을 마칠 때 저장

## 구조

| 경로 | 역할 |
|---|---|
| `data/` | 수치, 특성, 인간, 손님, 대사. 밸런스는 `balance.json`만 고치면 됨 |
| `scripts/core/` | 규칙(생성, 가격, 상태, 저장). 화면과 무관 |
| `scripts/ui/` | 화면과 패널 |
| `scripts/fx/` | 픽셀 굽기, 스프라이트, 조명, 상점 장면 배치(`world.gd`) |
| `assets/flat/` | 광효과 없는 플랫 원본 |
| `shaders/` | 아래 순서로 적용 |

## 픽셀 · 빛 파이프라인

1. `pixelize.gdshader`: 플랫 원본을 규격 도트로 변환 (손님 160×192 또는 224×256, 인간 24×32, 배경 640×360)
2. `relief.gdshader`: 선과 면에서 굴곡(노멀)을 추정
3. `lit_sprite` / `lit_scene` / `city`: 도트 단위 명암, 림라이트, 전등, 창빛, 디더링
4. `atmosphere.gdshader`: 빛줄기, 전등 빛, 먼지

1~2단계는 시작할 때 한 번만 실행한다. 시간대별 빛 색은 `scripts/fx/light_rig.gd`의 `KEYS`에서 조절한다.
그림 교체: 같은 이름과 비율의 플랫 PNG를 `assets/flat/`에 덮어쓴다.
`tools/prepare_flat_assets.py`는 녹색 배경 원화를 이 폴더용으로 정리한다.

## 테스트

```bash
godot --headless --path game --import
godot --headless --path game -s tests/run_tests.gd
xvfb-run godot --path game -s tests/click_test.gd
xvfb-run godot --path game -s tests/screenshots.gd -- 출력폴더
```

## Windows 빌드

```bash
game/tools/build_windows.sh
```

결과는 `dist/`에 만들어진다. 저장소에는 zip만 올린다(exe는 GitHub 용량 제한 초과).

글꼴: Galmuri (SIL OFL 1.1, `assets/fonts/OFL.md`). 그림: Codex 이미지 생성. 효과음: 코드로 합성.
