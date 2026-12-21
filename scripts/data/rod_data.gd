class_name RodData
extends Resource
## 낚싯대 스킨. 외형 + 능력치. 좋은 대일수록 희귀어·대물이 잘 잡힌다.

const TIER_NAMES := ["기본", "일반", "고급", "희귀", "전설", "신화"]

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export_range(0, 5) var tier: int = 0
## -1 이면 상점에서 팔지 않음(보상 전용)
@export var price: int = 0
## 희귀 등급 확률 ↑
@export var luck: float = 0.0
## 크기 분포 ↑, 대물 확률 ↑
@export var power: float = 0.0
## 미니게임 장력 상승 완화 (줄 덜 끊김)
@export var line_strength: float = 0.0
## 포획 게이지 차는 속도 ↑
@export var reel_speed: float = 0.0
## 입질 대기시간 ↓
@export var bite_speed: float = 0.0
## 밤에 추가되는 행운
@export var night_bonus: float = 0.0
@export var rod_color: Color = Color(0.7, 0.55, 0.3)
@export var accent_color: Color = Color(0.3, 0.2, 0.1)
@export var glow: bool = false
## 다른 낚싯대와 성능이 같은 외형 스킨이면 그 낚싯대 id (상점에 "스킨"으로 표시)
@export var skin_of: String = ""


func tier_name() -> String:
	return TIER_NAMES[clampi(tier, 0, TIER_NAMES.size() - 1)]


func stat_text() -> String:
	var s := "행운 %.2f · 파워 %.2f · 줄강도 %.2f · 릴 %.2f · 입질 %.2f" % [luck, power, line_strength, reel_speed, bite_speed]
	if night_bonus > 0.0:
		s += " · 밤행운 +%.2f" % night_bonus
	return s
