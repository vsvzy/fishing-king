extends SceneTree
## 캐릭터 모습 확인용 스크린샷 (창 모드). 결과: .shots/char_*.png
## 실행: Godot_console.exe --path . --script res://tools/character_shots.gd

var main: Node
var out_dir: String


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(file_name))
	print("saved ", file_name)


## 플레이어 대신 직접 애니메이션을 돌린다
func _pose(player, seconds: float, speed: float, on_floor: bool, fishing: bool) -> void:
	var t := 0.0
	while t < seconds:
		var dt := 1.0 / 60.0
		player.model.animate(dt, speed, on_floor, fishing, player._rod_grip, player._rod_butt)
		await process_frame
		t += dt


func _run() -> void:
	out_dir = ProjectSettings.globalize_path("res://.shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var save = root.get_node("SaveManager")
	save.save_path = "user://character_shot_save.json"   # 실제 세이브는 건드리지 않는다
	root.get_node("GameState").hour = 10.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	var player = main.player
	player.set_process(false)
	player.set_physics_process(false)
	main.ui.visible = false
	var cam := Camera3D.new()
	cam.fov = 40
	main.add_child(cam)
	cam.current = true
	var p: Vector3 = player.global_position

	var views := {
		"front": [Vector3(0.6, 1.5, -3.0), Vector3(0, 1.1, 0)],
		"face": [Vector3(0.15, 1.75, -0.9), Vector3(0, 1.68, 0)],
		"side": [Vector3(3.0, 1.4, -0.3), Vector3(0, 1.0, -0.2)],
		"back": [Vector3(-1.0, 1.8, 3.0), Vector3(0, 1.1, 0)],
	}
	await _pose(player, 0.5, 0.0, true, false)
	for k in views:
		cam.look_at_from_position(p + views[k][0], p + views[k][1])
		await _shot("char_%s.png" % k)
	cam.look_at_from_position(p + Vector3(3.2, 1.3, -0.8), p + Vector3(0, 0.9, 0))
	await _pose(player, 0.37, 4.5, true, false)
	await _shot("char_walk.png")
	await _pose(player, 0.21, 7.5, true, false)
	await _shot("char_run.png")
	await _pose(player, 0.3, 0.0, false, false)
	await _shot("char_jump.png")
	player.fishing_mode = true
	player.rod_pivot.position = player.ROD_POS_FISH
	await _pose(player, 0.6, 0.0, true, true)
	cam.look_at_from_position(p + Vector3(1.6, 1.6, -2.4), p + Vector3(0, 1.2, -0.3))
	await _shot("char_fish.png")
	player.rod_pivot.rotation.x = 0.7   # 던지기 전 뒤로 젖힘
	await _pose(player, 0.1, 0.0, true, true)
	await _shot("char_fish_charge.png")
	quit()
