extends SceneTree
## GitHub 에서 최신 릴리스를 실제로 확인해 본다 (네트워크 필요, 설치는 하지 않음).
## 실행: Godot_console.exe --headless --path . --script res://tools/updater_check.gd


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var upd = root.get_node("Updater")
	print("현재 버전 v", upd.current_version())
	upd.update_available.connect(func(info): print("새 버전 있음: ", info); quit(0))
	upd.up_to_date.connect(func(): print("최신 버전. GitHub 최신 = v", upd.latest.version, " / zip: ", upd.latest.asset_url); quit(0))
	upd.failed.connect(func(msg): print("실패: ", msg); quit(1))
	upd.check()
