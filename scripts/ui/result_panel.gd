class_name ResultPanel
extends BasePanel
## 낚시 성공 화면: 회전하는 3D 물고기 + 길이/무게/등급/대물/NEW!

var _viewport: SubViewport
var _pivot: Node3D
var _name: Label
var _badges: Label
var _stats: Label
var _desc: Label
var _choices: VBoxContainer
var _ok_btn: Button
## 가방이 꽉 차서 아직 처리하지 않은 물고기
var _pending: Dictionary = {}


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
	_choices = VBoxContainer.new()
	vb.add_child(_choices)
	_ok_btn = UIKit.button("확인 (클릭/스페이스)", close)
	vb.add_child(_ok_btn)


func show_catch(info: Dictionary, codex_result: Dictionary, kept: bool) -> void:
	var f := FishDatabase.get_fish(info.fish_id)
	_pending = {} if kept else info.duplicate()
	UIKit.clear(_pivot)
	# 화면에 맞게 크기 정규화 (실제 크기는 글자로)
	var model := FishModel.build(f, 0.6)
	_pivot.add_child(model)
	_pivot.scale = Vector3.ONE * 0.2
	var tw := _pivot.create_tween()
	tw.tween_property(_pivot, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_name.text = f.display_name
	_name.add_theme_color_override("font_color", f.rarity_color())
	var badges := PackedStringArray()
	if codex_result.get("is_new", false):
		badges.append("NEW! 도감 등록")
	if info.trophy:
		badges.append("★ 대물!" if not codex_result.get("first_trophy", false) else "★ 첫 대물!")
	if codex_result.get("is_record", false):
		badges.append("기록 갱신!")
	if codex_result.get("perfect_hook", false):
		badges.append("완벽한 챔질")
	_badges.text = "   ".join(badges)
	var e := {"fish_id": info.fish_id, "size_ratio": info.size_ratio, "trophy": info.trophy, "day": GameState.day}
	var stats := "등급: %s\n길이: %.1fcm\n무게: %.2fkg\n예상 판매가: %s" % [
		f.rarity_name(), info.length, info.weight, UIKit.money(Economy.sell_price(e))]
	# 개인 기록과 비교
	var prev: float = codex_result.get("prev_max", 0.0)
	if codex_result.get("is_new", false):
		stats += "\n개인 기록: 첫 기록!"
	elif codex_result.get("is_record", false):
		stats += "\n개인 기록: %.1fcm → %.1fcm (+%.1f)" % [prev, info.length, info.length - prev]
	else:
		stats += "\n개인 기록: %.1fcm (%.1fcm 모자람)" % [prev, prev - info.length]
	var t: float = codex_result.get("fight_time", 0.0)
	if t > 0.0:
		stats += "\n손맛 시간: %.1f초" % t
	if GameState.streak >= 2:
		stats += "\n연속 낚시: %d마리 (행운 +%.2f)" % [GameState.streak, GameState.streak_luck()]
	_stats.text = stats
	_desc.text = f.description
	_build_choices(info)
	set_title("대물을 낚았다!" if info.trophy else "낚았다!")
	open()


## 가방이 꽉 찼을 때 선택지: 가장 싼 물고기와 바꾸기 / 바로 팔기 / 놓아주기
func _build_choices(info: Dictionary) -> void:
	UIKit.clear(_choices)
	_ok_btn.visible = _pending.is_empty()
	if _pending.is_empty():
		return
	_choices.add_child(UIKit.label("가방이 가득 찼어요! 어떻게 할까요?", 17, UIKit.BAD))
	var cheap := GameState.cheapest_swappable()
	if not cheap.is_empty():
		var cf := FishDatabase.get_fish(cheap.fish_id)
		_choices.add_child(UIKit.button("가방의 %s(%s)를 팔고 넣기" % [cf.display_name, UIKit.money(Economy.sell_price(cheap))], _on_swap))
	var e := {"fish_id": info.fish_id, "size_ratio": info.size_ratio, "trophy": info.trophy, "day": GameState.day}
	_choices.add_child(UIKit.button("바로 팔기 +%s (스페이스)" % UIKit.money(Economy.sell_price(e)), _on_sell_now))
	_choices.add_child(UIKit.button("놓아주기", _on_release))


func _on_swap() -> void:
	var p := Economy.swap_cheapest(_pending)
	if p >= 0:
		GameState.toast.emit("가방의 물고기를 %s에 팔고 넣었어요." % UIKit.money(p))
	_pending = {}
	close()


func _on_sell_now() -> void:
	var p := Economy.sell_catch_direct(_pending)
	GameState.toast.emit("바로 팔았어요. +%s" % UIKit.money(p))
	_pending = {}
	close()


func _on_release() -> void:
	_pending = {}
	GameState.toast.emit("물고기를 놓아줬어요. (도감에는 기록됨)")
	close()


## 선택하지 않고 닫으면(스페이스/Esc) 손해 없게 바로 판다
func close() -> void:
	if visible and not _pending.is_empty():
		_on_sell_now()
		return
	super()


func _process(delta: float) -> void:
	if visible:
		_pivot.rotate_y(delta * 0.9)
