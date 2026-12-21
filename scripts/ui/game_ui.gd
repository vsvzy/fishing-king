class_name GameUI
extends CanvasLayer
## HUD(돈, 시간, 장비, 안내), 캐스팅 게이지, 손맛 미니게임 표시, 알림, 각종 창 관리.

var fishing: FishingController
var player: Player

var bag: BagPanel
var shop: ShopPanel
var codex: CodexPanel
var travel: TravelPanel
var result: ResultPanel
var pause: PausePanel
var update: UpdatePanel
var _panels: Array[BasePanel] = []

var _root: Control
var _money: Label
var _clock: Label
var _gear: Label
var _prompt: Label
var _toasts: VBoxContainer
var _cast_box: VBoxContainer
var _cast_bar: ProgressBar
var _bite_label: Label
var _fight_box: PanelContainer
var _progress_bar: ProgressBar
var _tension_bar: ProgressBar
var _stamina_bar: ProgressBar
var _fight_hint: Label
var _dir_label: Label
var _message: Label
var _message_t := 0.0
var _shown_money := -1


func setup(p: Player, f: FishingController) -> void:
	player = p
	fishing = f
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UIKit.make_theme()
	add_child(_root)
	_build_hud()
	_build_fishing_ui()
	_build_panels()
	_shown_money = GameState.money
	_money.text = UIKit.money(_shown_money)

	GameState.money_changed.connect(func(_m): _update_hud())
	GameState.rod_changed.connect(func(_r): _update_hud())
	GameState.bait_changed.connect(_update_hud)
	GameState.spot_changed.connect(func(_s): _update_hud())
	GameState.toast.connect(show_toast)
	fishing.message.connect(show_message)
	fishing.fish_caught.connect(_on_fish_caught)
	Updater.update_available.connect(_on_update_available)
	_update_hud()


# ------------------------------------------------------------------ HUD

func _build_hud() -> void:
	var top := PanelContainer.new()
	top.position = Vector2(16, 14)
	_root.add_child(top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	top.add_child(tv)
	_money = UIKit.label("", 24, UIKit.GOLD)
	tv.add_child(_money)
	_clock = UIKit.label("", 16)
	tv.add_child(_clock)
	_gear = UIKit.label("", 14, UIKit.MUTED)
	tv.add_child(_gear)

	var help := UIKit.label("WASD 이동 · Shift 달리기 · E 상호작용 · Tab 가방 · C 도감 · Esc 메뉴", 14, Color(1, 1, 1, 0.75))
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(16, -34)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(help)

	_prompt = UIKit.label("", 22)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -110
	_prompt.offset_bottom = -80
	_prompt.offset_left = -500
	_prompt.offset_right = 500
	_root.add_child(_prompt)

	_message = UIKit.label("", 22, UIKit.GOLD)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.offset_top = 120
	_message.offset_left = -500
	_message.offset_right = 500
	_root.add_child(_message)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.offset_left = -480
	_toasts.offset_right = -16
	_toasts.offset_top = 14
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toasts)


func _build_fishing_ui() -> void:
	_cast_box = VBoxContainer.new()
	_cast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_cast_box.offset_left = -200
	_cast_box.offset_right = 200
	_cast_box.offset_top = -190
	_cast_box.offset_bottom = -130
	_cast_box.add_child(UIKit.label("던지는 힘  (원하는 만큼 찼을 때 떼면 던져요 · 멀리 던질수록 조금 더 큰 물고기)", 15))
	_cast_bar = UIKit.bar(UIKit.GOOD, 24)
	_cast_box.add_child(_cast_bar)
	_cast_box.visible = false
	_root.add_child(_cast_box)

	_bite_label = UIKit.label("지금! 클릭!", 54, Color(1, 0.85, 0.15))
	_bite_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bite_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bite_label.offset_left = -300
	_bite_label.offset_right = 300
	_bite_label.offset_top = -140
	_bite_label.offset_bottom = -60
	_bite_label.visible = false
	_root.add_child(_bite_label)

	_fight_box = PanelContainer.new()
	_fight_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_fight_box.offset_left = -300
	_fight_box.offset_right = 300
	_fight_box.offset_top = -260
	_fight_box.offset_bottom = -130
	_fight_box.visible = false
	_root.add_child(_fight_box)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 4)
	_fight_box.add_child(fv)
	_fight_hint = UIKit.label("", 16, UIKit.MUTED)
	fv.add_child(_fight_hint)
	fv.add_child(UIKit.label("포획 게이지", 14))
	_progress_bar = UIKit.bar(UIKit.GOOD, 20)
	fv.add_child(_progress_bar)
	fv.add_child(UIKit.label("줄 장력 (빨간색이면 놓으세요!)", 14))
	_tension_bar = UIKit.bar(UIKit.ACCENT, 20)
	fv.add_child(_tension_bar)
	fv.add_child(UIKit.label("물고기 힘 (감을수록 지쳐요)", 14))
	_stamina_bar = UIKit.bar(Color(0.95, 0.55, 0.25), 10)
	fv.add_child(_stamina_bar)
	_dir_label = UIKit.label("", 22, UIKit.BAD)
	_dir_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(_dir_label)


func _build_panels() -> void:
	bag = BagPanel.new()
	shop = ShopPanel.new()
	codex = CodexPanel.new()
	travel = TravelPanel.new()
	result = ResultPanel.new()
	pause = PausePanel.new()
	pause.player = player
	update = UpdatePanel.new()
	_panels = [bag, shop, codex, travel, result, pause, update]
	for p in _panels:
		_root.add_child(p)
		p.closed.connect(_on_panel_closed.bind(p))


func _update_hud() -> void:
	var spot := GameState.get_spot()
	_gear.text = _gear_text()
	if spot:
		_clock.text = spot.display_name


func _gear_text() -> String:
	var s := "%s  ·  %s  ·  가방 %d/%d" % [GameState.get_rod().display_name, GameState.bait_label(),
		GameState.inventory.size(), GameState.bag_capacity]
	if GameState.streak >= 2:
		s += "  ·  연속 %d마리" % GameState.streak
	var open := GameState.open_requests()
	if open > 0:
		s += "  ·  의뢰 %d건" % open
	return s


func _process(delta: float) -> void:
	var spot := GameState.get_spot()
	var weather := "비" if GameState.is_raining() else "맑음"
	_clock.text = "%s  ·  %s  ·  %s %s" % [spot.display_name if spot else "", GameState.time_text(),
		"밤" if GameState.is_night() else "낮", weather]
	_gear.text = _gear_text()
	# 돈은 숫자가 올라가는 애니메이션으로 보여 준다
	if _shown_money != GameState.money:
		var diff := GameState.money - _shown_money
		var step := maxi(1, int(absi(diff) * minf(1.0, delta * 8.0)))
		_shown_money += clampi(diff, -step, step)
		_money.text = UIKit.money(_shown_money)
		_money.modulate = Color(1.3, 1.3, 0.8) if diff > 0 else Color(1.3, 0.8, 0.8)
	else:
		_money.modulate = _money.modulate.lerp(Color.WHITE, delta * 4.0)

	if _message_t > 0.0:
		_message_t -= delta
		_message.modulate.a = clampf(_message_t, 0.0, 1.0)

	var st := fishing.state
	var charging := fishing.is_charging()
	_cast_box.visible = charging and not GameState.ui_open
	if _cast_box.visible:
		_cast_bar.value = fishing.cast_power
	_bite_label.visible = st == FishingController.State.BITE
	_fight_box.visible = st == FishingController.State.HOOKED
	if st == FishingController.State.HOOKED and fishing.minigame:
		_update_fight()
	_prompt.text = _prompt_text()


func _update_fight() -> void:
	var mg := fishing.minigame
	_progress_bar.value = mg.progress
	_tension_bar.value = mg.tension
	_stamina_bar.value = mg.fish_stamina
	var c := UIKit.ACCENT
	if mg.tension > 0.8:
		c = UIKit.BAD if int(Time.get_ticks_msec() / 120) % 2 == 0 else Color(1, 0.75, 0.2)
	elif mg.tension > 0.6:
		c = Color(1.0, 0.75, 0.2)
	UIKit.set_bar_color(_tension_bar, c)
	if mg.surging:
		_dir_label.text = "◀◀ 왼쪽으로 돌진! [D] 로 버텨요" if mg.surge_dir < 0 else "오른쪽으로 돌진! [A] 로 버텨요 ▶▶"
	elif mg.slack_time > 1.0 and mg.slack_limit < INF and mg.slack_time > mg.slack_limit * 0.5:
		_dir_label.text = "줄이 느슨해요! 감아요!"
	else:
		_dir_label.text = ""
	var d := mg.difficulty
	var weight_txt := "가벼움"
	if d >= 0.75: weight_txt = "괴물급"
	elif d >= 0.45: weight_txt = "매우 무거움"
	elif d >= 0.15: weight_txt = "묵직함"
	_fight_hint.text = "손맛: %s  ·  클릭 유지 = 감기, 떼기 = 장력 풀기" % weight_txt


func _prompt_text() -> String:
	if GameState.ui_open:
		return ""
	match fishing.state:
		FishingController.State.IDLE:
			match player.world_interaction:
				"shop": return "[E] 상점 열기"
				"travel": return "[E] 낚시터 이동"
			if fishing.is_charging():
				return "떼면 던져요!"
			if fishing.water_ahead():
				return "좌클릭 꾹 → 힘 조절 → 떼면 던지기 (걸으면서도 돼요)"
			return ""
		FishingController.State.READY:
			if fishing.is_charging():
				return "떼면 던져요!"
			if not fishing.water_ahead():
				return "물 쪽을 바라보세요  ·  걸어가면 낚시 끝"
			return "좌클릭 꾹 → 힘 조절 → 떼면 던지기  ·  걸어가면 낚시 끝"
		FishingController.State.WAITING:
			return "입질을 기다리는 중... 찌가 '쑥' 잠기면 클릭! (톡톡은 가짜)"
		FishingController.State.BITE:
			return ""
	return ""


# ------------------------------------------------------------------ 알림

func show_toast(text: String) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UIKit.box(Color(0.1, 0.15, 0.2, 0.9), 8, 10))
	var l := UIKit.label(text, 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 420
	pc.add_child(l)
	_toasts.add_child(pc)
	var tw := pc.create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(pc, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pc.queue_free)
	while _toasts.get_child_count() > 5:
		_toasts.get_child(0).queue_free()
		_toasts.remove_child(_toasts.get_child(0))


func show_message(text: String) -> void:
	_message.text = text
	_message_t = 3.0
	_message.modulate.a = 1.0


func _on_fish_caught(info: Dictionary, codex_result: Dictionary, kept: bool) -> void:
	_set_open(true)
	Sfx.play("trophy" if info.trophy else "catch")
	if codex_result.get("is_new", false):
		get_tree().create_timer(0.6).timeout.connect(Sfx.play.bind("codex"))
	result.show_catch(info, codex_result, kept)


# ------------------------------------------------------------------ 창 관리

func open_panel(p: BasePanel) -> void:
	for other in _panels:
		if other != p and other.visible:
			other.visible = false
	_set_open(true)
	if p == pause:
		get_tree().paused = true
	if p != result:
		Sfx.play("open")
	p.open()


func toggle_panel(p: BasePanel) -> void:
	if p.visible:
		p.close()
	else:
		open_panel(p)


func any_open() -> bool:
	for p in _panels:
		if p.visible:
			return true
	return false


func close_top() -> void:
	for p in _panels:
		if p.visible:
			p.close()


func _on_panel_closed(p: BasePanel) -> void:
	if p == pause:
		get_tree().paused = false
	if p == result:
		fishing.result_closed()
	if not any_open():
		_set_open(false)


func _set_open(v: bool) -> void:
	GameState.ui_open = v
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if v else Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------------ 업데이트

func _on_update_available(info: Dictionary) -> void:
	# 낚시 중이거나 다른 창이 열려 있으면 방해하지 않고 알림만
	if fishing.busy() or (any_open() and not pause.visible):
		show_toast("새 버전 v%s 이 나왔어요! Esc 메뉴의 '업데이트 확인'에서 설치할 수 있어요." % info.version)
		return
	if pause.visible:
		pause.close()   # 일시정지 해제 후 업데이트 창
	open_panel(update)
