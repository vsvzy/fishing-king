class_name SpotData
extends Resource
## 낚시터 정보. 출현 어종과 분위기를 정의한다.

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var sort_order: int = 0
@export var unlock_price: int = 0
@export var fish_ids: PackedStringArray = PackedStringArray()
@export var water_color: Color = Color(0.15, 0.35, 0.4)
@export var ground_color: Color = Color(0.3, 0.5, 0.22)
@export var foliage_color: Color = Color(0.2, 0.45, 0.2)
@export var always_night: bool = false
@export var flowing_water: bool = false
## 야자수 같은 해변 나무
@export var beach: bool = false
