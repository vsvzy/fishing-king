class_name BaitData
extends Resource
## 소모성 미끼. 물고기를 걸 때마다 1개 소모.

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var price: int = 50
@export var pack_size: int = 10
@export var luck_bonus: float = 0.0
@export var power_bonus: float = 0.0
## 입질 대기시간 감소 비율 (0~0.5)
@export var bite_bonus: float = 0.0
## 밤에만 추가되는 행운
@export var night_luck_bonus: float = 0.0
