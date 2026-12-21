extends Node3D
## 게임 진입점: 월드/플레이어/낚시/UI 를 만들고 키 입력(E, Tab, C, Esc, 디버그)을 처리한다.

var world: World
var player: Player
var fishing: FishingController
var ui: GameUI


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = World.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	player = Player.new()
	player.name = "Player"
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	fishing = FishingController.new()
	fishing.name = "Fishing"
	player.add_child(fishing)
	fishing.setup(player, world)
	ui = GameUI.new()
	ui.name = "UI"
	add_child(ui)
	ui.setup(player, fishing)

	GameState.spot_changed.connect(_load_spot)
	_load_spot(GameState.get_spot())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if SaveManager.restored_from_backup:
		GameState.toast.emit("세이브 파일이 손상되어 직전 백업에서 불러왔어요. (%s)" % GameState.time_text())
	elif SaveManager.loaded_existing:
		GameState.toast.emit("다시 오신 걸 환영해요! (%s)" % GameState.time_text())
	else:
		GameState.toast.emit("낚시왕에 오신 걸 환영해요! 물 쪽을 보고 좌클릭을 꾹 눌러 힘을 맞춘 뒤 떼면 던져요.")
		SaveManager.save_game()
	# 내보낸 exe 로 실행했을 때만 시작하자마자 새 버전 확인
	if Updater.can_self_update():
		Updater.check()


func _load_spot(spot: SpotData) -> void:
	fishing.exit()
	world.build(spot)
	player.teleport(world.spawn_point)
	GameState.toast.emit("%s에 도착했어요." % spot.display_name)


func _process(_delta: float) -> void:
	player.world_interaction = world.interaction_at(player.global_position)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = event.physical_keycode

	if key == KEY_ESCAPE:
		_on_escape()
	elif event.is_action("bag"):
		if not fishing.busy() and not ui.result.visible:
			ui.toggle_panel(ui.bag)
	elif event.is_action("codex"):
		if not fishing.busy() and not ui.result.visible:
			ui.toggle_panel(ui.codex)
	elif event.is_action("interact"):
		_on_interact()
	elif key == KEY_SPACE and ui.result.visible:
		ui.result.close()
	elif OS.is_debug_build():
		_debug_key(key)
	else:
		return
	get_viewport().set_input_as_handled()


func _on_escape() -> void:
	if ui.any_open():
		ui.close_top()
	elif fishing.state != FishingController.State.IDLE:
		if not fishing.exit():
			GameState.toast.emit("지금은 낚시를 멈출 수 없어요!")
	else:
		ui.open_panel(ui.pause)


func _on_interact() -> void:
	if ui.any_open():
		return
	if fishing.state != FishingController.State.IDLE:
		if not fishing.exit():
			GameState.toast.emit("지금은 낚시를 멈출 수 없어요!")
		return
	match world.interaction_at(player.global_position):
		"shop":
			ui.open_panel(ui.shop)
		"travel":
			ui.open_panel(ui.travel)
		"fish":
			fishing.enter()


## 디버그 키 (에디터 실행 시에만): F1 돈 +10000 / F2 즉시 입질 / F3 모든 낚싯대 / F4 시간 +6h / F6 비 토글
func _debug_key(key: int) -> void:
	match key:
		KEY_F1:
			GameState.add_money(10000)
			GameState.toast.emit("[디버그] +10,000원")
		KEY_F2:
			fishing.debug_force_bite()
		KEY_F3:
			for id in FishDatabase.rods:
				GameState.give_rod(id)
			GameState.toast.emit("[디버그] 모든 낚싯대 지급")
		KEY_F4:
			GameState.hour = fmod(GameState.hour + 6.0, 24.0)
			GameState.toast.emit("[디버그] 시간 +6h → %s" % GameState.time_text())
		KEY_F6:
			GameState.weather = "clear" if GameState.is_raining() else "rain"
			GameState.toast.emit("[디버그] 날씨: %s" % GameState.weather)
