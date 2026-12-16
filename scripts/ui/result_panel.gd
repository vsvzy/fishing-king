class_name ResultPanel
extends BasePanel
## 낚시 성공 화면: 회전하는 3D 물고기 + 길이/무게/등급/대물/NEW!

var _viewport: SubViewport
var _pivot: Node3D
var _name: Label
var _badges: Label
var _stats: Label
var _desc: Label


func _init() -> void:
	super("낚았다!", Vector2(720, 500))
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(hb)

	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(340, 340)
	svc.stretch = true
	hb.add_child(svc)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.size = Vector2i(340, 340)
	svc.add_child(_viewport)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.03, 1.3)
	cam.fov = 40
	cam.current = true
	_viewport.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	_viewport.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.65, 0.75)
	_viewport.add_child(env)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	_name = UIKit.label("", 32)
	vb.add_child(_name)
	_badges = UIKit.label("", 22, UIKit.GOLD)
	vb.add_child(_badges)
	_stats = UIKit.label("", 19)
	vb.add_child(_stats)
	_desc = UIKit.label("", 15, UIKit.MUTED)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size.x = 320
	_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_desc)
	vb.add_child(UIKit.button("확인 (클릭/스페이스)", close))


func show_catch(info: Dictionary, codex_result: Dictionary, kept: bool) -> void:
	var f := FishDatabase.get_fish(info.fish_id)
	UIKit.clear(_pivot)
	# 화면에 맞게 크기 정규화 (실제 크기는 글자로)
	var model := FishModel.build(f, 0.6)
	_pivot.add_child(model)
	_name.text = f.display_name
	_name.add_theme_color_override("font_color", f.rarity_color())
	var badges := PackedStringArray()
	if codex_result.get("is_new", false):
		badges.append("NEW! 도감 등록")
	if info.trophy:
		badges.append("★ 대물!")
	if codex_result.get("is_record", false):
		badges.append("기록 갱신!")
	_badges.text = "   ".join(badges)
	var e := {"fish_id": info.fish_id, "size_ratio": info.size_ratio, "trophy": info.trophy}
	_stats.text = "등급: %s\n길이: %.1fcm\n무게: %.2fkg\n예상 판매가: %s" % [
		f.rarity_name(), info.length, info.weight, UIKit.money(Economy.sell_price(e))]
	_desc.text = f.description
	if not kept:
		_desc.text += "\n\n가방이 가득 차서 놓아줬어요. (도감에는 기록됨) 상점에서 팔거나 가방을 확장하세요."
	set_title("대물을 낚았다!" if info.trophy else "낚았다!")
	open()


func _process(delta: float) -> void:
	if visible:
		_pivot.rotate_y(delta * 0.9)
