class_name FishData
extends Resource
## 물고기 한 종의 정보. data/fish/*.tres 로 저장되며 에디터 인스펙터에서 편집한다.

enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY, MYTHIC }
enum TimeOfDay { ANY, DAY, NIGHT }
enum Pattern { CALM, DASH, ZIGZAG }

const RARITY_NAMES := ["일반", "고급", "희귀", "전설", "신화"]
const RARITY_COLORS := [
	Color(0.85, 0.85, 0.85), Color(0.45, 0.9, 0.45), Color(0.4, 0.65, 1.0),
	Color(1.0, 0.65, 0.15), Color(1.0, 0.35, 0.85),
]
const TIME_NAMES := ["언제나", "낮", "밤"]

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var rarity: Rarity = Rarity.COMMON
## 길이 범위 (cm)
@export var min_length: float = 10.0
@export var max_length: float = 30.0
## 무게(kg) = weight_coef × (길이m)^3
@export var weight_coef: float = 10.0
@export var base_price: int = 10
@export var time_of_day: TimeOfDay = TimeOfDay.ANY
## 비 오는 날 출현 가중치 배율
@export var rain_bonus: float = 1.0
## 0~1. 미니게임 난이도에 반영
@export_range(0.0, 1.0) var strength: float = 0.2
@export_range(0.0, 1.0) var stamina: float = 0.3
@export var pattern: Pattern = Pattern.CALM
@export var color: Color = Color.GRAY
## 상점에서 살 수 있는지 (생미끼용)
@export var buyable: bool = false


func weight_for_length(length_cm: float) -> float:
	return weight_coef * pow(length_cm / 100.0, 3.0)


func rarity_name() -> String:
	return RARITY_NAMES[rarity]


func rarity_color() -> Color:
	return RARITY_COLORS[rarity]
