# 낚시왕 (Fishing Game) — Godot 4.8, 3D 3인칭

## 다운로드 (Windows)
[**최신 버전 받기**](https://github.com/vsvzy/fishing-king/releases/latest) → `FishingKing-windows-x64.zip` 압축을 풀고 `FishingKing.exe` 실행 (설치 불필요)


## 실행
1. Godot 4.8 실행 → `가져오기` → 이 폴더의 `project.godot` 선택
2. F5 (메인 씬: `scenes/main.tscn`)

## 조작
| 키 | 동작 |
|---|---|
| WASD / Shift / Space | 이동 / 달리기 / 점프 |
| 마우스 | 시점 |
| 좌클릭 꾹 → 떼기 | 누르는 동안 던지는 힘이 오르내림, 떼는 순간의 힘으로 던지기 (E 없이, 걸으면서도) |
| E | 가판대: 상점 · 표지판: 낚시터 이동 (물가에서 누르면 낚시 모드) |
| Tab | 가방 (물고기 / 낚싯대 / 미끼 장착, 생미끼) |
| C | 물고기 도감 |
| Esc | 창 닫기 / 낚시 종료 / 일시정지 메뉴 |

**낚시**: 좌클릭을 꾹 누르면 던지는 힘이 0~100% 를 오르내린다 → 원하는 힘에서 떼면 던지기 (E 필요 없음, 걸으면서도 가능 · 물 위의 고리가 떨어질 자리 · 대기 중 걸어가면 낚시 끝) → 찌가 *쑥* 잠기면 클릭 (톡톡은 가짜 입질) →
클릭 유지로 감기 · 장력이 빨개지면 떼기 · 물고기가 돌진하면 **반대 방향키(A/D)** 로 버티기.
작은 물고기는 금방 잡히고, 크고 무거운 물고기일수록 챔질 시간이 짧고 돌진이 강해진다.
찌가 잠기자마자 챔질하면 **완벽한 챔질**: 포획 게이지가 조금 찬 채로 시작한다. 손맛 중에는 물고기 힘 게이지로 얼마나 지쳤는지 보인다.

**진행**
- **연속 낚시**: 놓치지 않고 연속으로 잡을수록 행운 +0.02 (최대 +0.1). 놓치면 초기화.
- **신선도**: 잡은 날 100%, 하루 지날 때마다 판매가 -15% (최저 50%). 대물은 박제라 상하지 않는다.
- **시세**: 매일 아침 바뀌고, 세이브마다 다르다.
- **오늘의 의뢰** (상점 탭): 매일 3건. 조건 길이 이상인 물고기를 납품하면 시세보다 후한 보상. 산 물고기는 안 받는다.
- **가방이 꽉 찼을 때**: 가방의 가장 싼 물고기와 바꾸기 / 바로 팔기 / 놓아주기 중에서 고른다 (그냥 닫으면 바로 팔기).
- **최종 목표**: 도감 100% → 마스터 낚싯대, 그다음 모든 어종의 대물 → 200,000원.
- **저장**: 임시 파일에 쓴 뒤 교체하고, 직전 세이브를 `save.json.bak` 으로 남긴다. 세이브가 깨지면 백업에서 불러오고, 깨진 파일은 `save.json.corrupt` 로 보관한다.

**소리**: 효과음과 환경음(물결·빗소리·밤 풀벌레)은 모두 `scripts/autoload/sfx.gd` 가 시작할 때 코드로 합성한다 (외부 파일 없음).
실제 녹음 파일로 바꾸려면 `_streams["splash"] = load("res://assets/sounds/splash.wav")` 처럼 교체하면 된다. 음량은 Esc 메뉴에서 조절.
**물 튀김**: `scripts/fx/splash_fx.gd` (물방울 파티클 + 물결 링 + 거품). 찌 퐁당/입질/몸부림/낚을 때 크기별로 나온다.

디버그 키(에디터 실행 시): F1 돈 +10,000 · F2 즉시 입질 · F3 모든 낚싯대 · F4 시간 +6h · F6 비 토글

## 구조
```
data/            콘텐츠 (.tres) — 에디터 인스펙터에서 수정, 파일 추가만으로 새 물고기/낚싯대 추가
  fish/ rods/ spots/ baits/
scripts/
  data/          FishData, RodData, SpotData, BaitData (Resource 클래스)
  autoload/      FishDatabase(데이터 로드), GameState(진행), Economy(시세·거래), SaveManager(user://save.json)
  fishing/       CatchRoller(어종·크기·대물 결정), FishingMinigame(손맛 로직), FishingController(상태머신), FishModel
  world/         World (낚시터 생성, 낮/밤, 비)
  player/        Player (3인칭 이동·카메라·낚싯대), HumanModel (관절 캐릭터 + 걷기/점프/숨쉬기/눈 깜빡임, 팔 IK 로 낚싯대 잡기)
  ui/            GameUI(HUD) + 가방/상점/도감/이동/결과/일시정지 창
tools/           generate_data.gd, balance_sim.gd, smoke_test.gd, screenshots.gd, character_shots.gd
```


## 도구 (콘솔 실행 파일 사용)
```
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/balance_sim.gd   # 확률·미니게임 밸런스
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/smoke_test.gd    # 전체 흐름 자동 점검 (테스트용 세이브를 따로 써서 실제 세이브는 그대로)
Godot_v4.8-stable_win64_console.exe --path . --script res://tools/screenshots.gd               # .shots/ 에 스크린샷
Godot_v4.8-stable_win64_console.exe --path . --script res://tools/character_shots.gd           # .shots/char_*.png 캐릭터 앞/옆/뒤/걷기/낚시 자세
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/updater_check.gd    # GitHub 최신 릴리스 확인 (설치 안 함)
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/export_sounds.gd # .shots/sounds/ 에 효과음 WAV + 음량 점검
```
`tools/generate_data.gd` 는 초기 데이터를 만든 도구이며, 다시 실행하면 data/ 의 수정 내용을 덮어쓴다.

## 밸런스 (balance_sim 결과)
- 생미끼: 파워 +0.3 (+등급당 0.1). 예전 +0.6 은 피라미 한 마리가 4,000원짜리 프로 낚싯대와 같아서 낮췄다.
- 낚싯대 등급이 오를수록: 호수 대물 비율 5.6% → 19%, 희귀 이상 비율 ↑
- 봇 성공률: 작은 물고기 ~100% / 잉어 대물: 대나무 66% → 카본 99% / 참다랑어 대물: 대나무 0% → 황금 35% → 용골 53%

## 다음 단계 (계획 6~7단계)
- 실제 3D 모델(CC0 에셋) 교체, 필요하면 합성음을 실제 녹음 효과음으로 교체
- 허브 마을 씬, 수족관 전시


## 자동 업데이트
게임(exe)은 시작할 때 GitHub 의 최신 Release 를 확인하고, 새 버전이 있으면 창을 띄운다.
'지금 업데이트' → zip 다운로드 → exe 교체 → 저장 후 자동 재시작. Esc 메뉴의 '업데이트 확인' 으로 직접 확인할 수도 있다.
(게임 폴더에 쓰기 권한이 없으면 다운로드 페이지를 열어 준다. 코드: `scripts/autoload/updater.gd`)

**새 버전 내기** (게임은 Release 의 태그 번호로 새 버전을 판단한다)
1. `project.godot` 의 `config/version` 을 올린다 (예: `0.3.0`)
2. 아래 'exe 다시 만들기' 로 exe 를 만들고 `FishingKing-windows-x64.zip` 으로 압축 (zip 안에 `FishingKing.exe`)
3. 같은 번호의 태그로 Release 를 올린다
```
gh release create v0.3.0 FishingKing-windows-x64.zip --title "낚시왕 v0.3.0 (Windows)" --generate-notes
```
v0.1.0 에는 업데이트 기능이 없어서 v0.2.0 은 한 번 직접 받아야 하고, 그 뒤부터 자동으로 업데이트된다.

**GitHub Actions 로 자동화하기 (선택)**: `tools/ci/test.yml` (push 마다 smoke_test), `tools/ci/release.yml` (v* 태그를 올리면 점검 → exe 빌드 → Release 업로드).
`.github/workflows/` 로 옮기면 켜진다. 올리려면 gh 로그인에 workflow 권한이 필요하다: `gh auth refresh -h github.com -s workflow`

## exe 다시 만들기
```
Godot_v4.8-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" build/windows/FishingKing.exe
```
(Godot 4.8 내보내기 템플릿 필요. exe는 100MB 가까이 되어 저장소가 아니라 Releases 에 올린다)
