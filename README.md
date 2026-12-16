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
| E | 물가·부두: 낚시 시작/종료 · 가판대: 상점 · 표지판: 낚시터 이동 |
| Tab | 가방 (물고기 / 낚싯대 / 미끼 장착, 생미끼) |
| C | 물고기 도감 |
| Esc | 창 닫기 / 낚시 종료 / 일시정지 메뉴 |

**낚시**: 클릭 길게 → 놓아서 던지기 → 찌가 *쑥* 잠기면 클릭 (톡톡은 가짜 입질) →
클릭 유지로 감기 · 장력이 빨개지면 떼기 · 물고기가 돌진하면 **반대 방향키(A/D)** 로 버티기.
작은 물고기는 금방 잡히고, 크고 무거운 물고기일수록 챔질 시간이 짧고 돌진이 강해진다.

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
  player/        Player (3인칭 이동·카메라·낚싯대 외형)
  ui/            GameUI(HUD) + 가방/상점/도감/이동/결과/일시정지 창
tools/           generate_data.gd, balance_sim.gd, smoke_test.gd, screenshots.gd
```

## 도구 (콘솔 실행 파일 사용)
```
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/balance_sim.gd   # 확률·미니게임 밸런스
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/smoke_test.gd    # 전체 흐름 자동 점검 (세이브 초기화됨!)
Godot_v4.8-stable_win64_console.exe --path . --script res://tools/screenshots.gd               # .shots/ 에 스크린샷
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/export_sounds.gd # .shots/sounds/ 에 효과음 WAV + 음량 점검
```
`tools/generate_data.gd` 는 초기 데이터를 만든 도구이며, 다시 실행하면 data/ 의 수정 내용을 덮어쓴다.

## 밸런스 (balance_sim 결과)
- 낚싯대 등급이 오를수록: 호수 대물 비율 5.6% → 19%, 희귀 이상 비율 ↑
- 봇 성공률: 작은 물고기 ~100% / 잉어 대물: 대나무 66% → 카본 99% / 참다랑어 대물: 대나무 0% → 황금 35% → 용골 53%

## 다음 단계 (계획 6~7단계)
- 실제 3D 모델(CC0 에셋) 교체, 필요하면 합성음을 실제 녹음 효과음으로 교체
- 허브 마을 씬, 수족관 전시

## exe 다시 만들기
```n Godot_v4.8-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" build/windows/FishingKing.exe
```n(Godot 4.8 내보내기 템플릿 필요. exe는 100MB 가까이 되어 저장소가 아니라 Releases 에 올린다)
