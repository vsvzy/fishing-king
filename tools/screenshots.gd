extends SceneTree
## 화면 확인용 스크린샷 (창 모드로 실행). 결과: 프로젝트/.shots/*.png
## 실행: Godot_console.exe --path . --script res://tools/screenshots.gd

var main: Node
var out_dir: String


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _shot(file_name: String, wait: float = 0.4) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(file_name))
	print("saved ", file_name)


func _run() -> void:
	out_dir = ProjectSettings.globalize_path("res://.shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gs = root.get_node("GameState")
	var save = root.get_node("SaveManager")
	save.save_path = "user://screenshot_save.json"   # 실제 세이브는 건드리지 않는다
	save.delete_save()
	gs.hour = 10.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	await _shot("1_spawn.png")

	var player = main.player
	var fishing = main.fishing
	player.teleport(Vector3(0, 1.0, -10))
	await create_timer(0.5).timeout
	# 좌클릭 꾹: 힘 게이지 + 떨어질 자리 고리 (실제 입력으로 누르고 있는 상태)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await create_timer(0.3).timeout
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)   # 실제 마우스 누르기처럼 입력 이벤트로
	await create_timer(0.85).timeout
	await _shot("1b_aim.png", 0.0)
	var unclick := InputEventMouseButton.new()
	unclick.button_index = MOUSE_BUTTON_LEFT
	unclick.pressed = false
	Input.parse_input_event(unclick)
	await create_timer(0.1).timeout
	while fishing.state != 4 and fishing.state != 0:
		await create_timer(0.05).timeout
	fishing._start_reel_in()
	while fishing.state != 1:
		await create_timer(0.05).timeout
	fishing.cast_power = 0.7
	fishing._start_cast()
	while fishing.state != 4:
		await create_timer(0.05).timeout
	await create_timer(0.8).timeout
	await _shot("2_waiting.png")
	# 물 튀김: 대물 몸부림(2.0)과 찌 퐁당(0.8)을 가까이에서
	var splash_fx = load("res://scripts/fx/splash_fx.gd")
	splash_fx.spawn(main.world, Vector3(-1.5, 0, -15), 2.0)
	splash_fx.spawn(main.world, Vector3(2.5, 0, -14), 0.8)
	await create_timer(0.05).timeout
	await _shot("2b_splash.png", 0.12)
	fishing.debug_force_bite()
	await create_timer(0.1).timeout
	fishing._hook()
	await create_timer(1.2).timeout
	await _shot("3_fight.png")
	fishing.minigame.progress = 2.0
	await create_timer(0.8).timeout
	await _shot("4_result.png")
	main.ui.result.close()
	# 가방이 꽉 찼을 때의 선택지
	while not gs.bag_full():
		gs.add_fish({"fish_id": "piramy", "length": 9.0, "weight": 0.01, "size_ratio": 0.2, "trophy": false})
	main.ui.result.show_catch({"fish_id": "carp", "length": 104.0, "weight": 11.2, "size_ratio": 0.99, "trophy": true},
		{"is_new": false, "is_record": true, "prev_max": 88.0, "perfect_hook": true, "fight_time": 23.4}, false)
	main.ui._set_open(true)
	await _shot("4b_bag_full.png")
	main.ui.result._on_release()
	gs.inventory.clear()

	gs.add_money(20000)
	main.ui.open_panel(main.ui.shop)
	main.ui.shop._tabs.current_tab = 1
	await _shot("5a_requests.png")
	main.ui.shop._tabs.current_tab = 3
	await _shot("5_shop.png")
	main.ui.shop.close()
	main.ui.open_panel(main.ui.codex)
	await _shot("6_codex.png")
	main.ui.codex.close()

	gs.unlocked_spots.append("night_lake")
	gs.travel("night_lake")
	fishing.exit()
	await create_timer(1.0).timeout
	await _shot("7_night_lake.png")
	var upd = root.get_node("Updater")
	upd.latest = {"version": "0.3.0", "notes": "## 새 기능\n- 새 낚시터: 안개 계곡\n- 물고기 6종 추가\n\n## 수정\n- 결과 창 버튼 위치", "page": upd.RELEASES_PAGE, "asset_url": "x", "size": 37637269}
	main.ui._on_update_available(upd.latest)
	await _shot("8_update.png")
	main.ui.update.close()
	save.delete_save()
	for p in [save.save_path, save.save_path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	quit()
