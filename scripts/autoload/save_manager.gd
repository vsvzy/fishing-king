extends Node
## user://save.json 에 진행 상황을 저장/불러오기.
## (Windows: %APPDATA%\Godot\app_userdata\낚시왕 (Fishing Game)\save.json)

const SAVE_PATH := "user://save.json"

var loaded_existing := false


func _ready() -> void:
	load_game()


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("저장 실패: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(GameState.to_dict(), "\t"))


func load_game() -> void:
	loaded_existing = false
	if FileAccess.file_exists(SAVE_PATH):
		var text := FileAccess.get_file_as_string(SAVE_PATH)
		var data = JSON.parse_string(text)
		if data is Dictionary:
			GameState.from_dict(data)
			loaded_existing = true
		else:
			push_warning("세이브 파일이 손상되어 새로 시작합니다.")
	Economy.reroll(GameState.day)


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	GameState.reset()
	save_game()
