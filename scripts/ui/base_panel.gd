class_name BasePanel
extends PanelContainer
## 화면 가운데에 뜨는 창의 공통 틀: 제목 + 닫기 버튼 + 내용 영역.

signal closed

var body: VBoxContainer
var _title_label: Label


func _init(title: String, panel_size: Vector2 = Vector2(900, 560)) -> void:
	custom_minimum_size = panel_size
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	visible = false
	var root := VBoxContainer.new()
	add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	_title_label = UIKit.label(title, 26, UIKit.GOLD)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	header.add_child(UIKit.button("닫기 (Esc)", close))
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)


func set_title(t: String) -> void:
	_title_label.text = t


func open() -> void:
	refresh()
	visible = true
	# 크기가 바뀐 뒤 다시 가운데로
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## 하위 클래스에서 내용 갱신
func refresh() -> void:
	pass
