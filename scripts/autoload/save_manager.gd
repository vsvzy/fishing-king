extends Node
## user://save.json 에 진행 상황을 저장/불러오기.
## (Windows: %APPDATA%\Godot\app_userdata\낚시왕 (Fishing Game)\save.json)
##
## 안전장치
## - 임시 파일(.tmp)에 다 쓴 뒤 이름을 바꿔서 교체한다 → 저장 도중 꺼져도 기존 세이브는 멀쩡하다.
## - 직전 세이브를 .bak 으로 하나 남긴다 → 본 파일이 깨지면 백업에서 불러온다.
## - 둘 다 깨졌으면 지우지 않고 .corrupt 로 옮겨 둔다 (새 게임이 덮어쓰지 않도록).

const DEFAULT_PATH := "user://save.json"

## 테스트 도구는 실제 세이브를 건드리지 않도록 다른 경로를 쓴다
var save_path := DEFAULT_PATH
var loaded_existing := false
## 백업에서 복구했는지 (main 에서 안내 메시지용)
var restored_from_backup := false


func _ready() -> void:
	load_game()


func _tmp_path() -> String:
	return save_path + ".tmp"


func _bak_path() -> String:
	return save_path + ".bak"


func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p)


func save_game() -> bool:
	var f := FileAccess.open(_tmp_path(), FileAccess.WRITE)
	if f == null:
		push_error("저장 실패: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(GameState.to_dict(), "\t"))
	f.close()
	# 방금 쓴 파일이 제대로 읽히는지 확인한 뒤에만 교체
	if not (_read(_tmp_path()) is Dictionary):
		push_error("저장 실패: 임시 파일 검증 실패")
		return false
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(_bak_path()):
			DirAccess.remove_absolute(_abs(_bak_path()))
		DirAccess.rename_absolute(_abs(save_path), _abs(_bak_path()))
	var err := DirAccess.rename_absolute(_abs(_tmp_path()), _abs(save_path))
	if err != OK:
		push_error("저장 실패: 파일 교체 오류 %d" % err)
		return false
	return true


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func load_game() -> void:
	loaded_existing = false
	restored_from_backup = false
	var data = _read(save_path)
	if data is Dictionary:
		GameState.from_dict(data)
		loaded_existing = true
	else:
		var main_broken := FileAccess.file_exists(save_path)
		var bak = _read(_bak_path())
		if bak is Dictionary:
			push_warning("세이브 파일이 손상되어 백업에서 불러옵니다.")
			GameState.from_dict(bak)
			loaded_existing = true
			restored_from_backup = true
		elif main_broken:
			push_warning("세이브 파일이 손상되었습니다. %s 로 보관하고 새로 시작합니다." % (save_path + ".corrupt"))
		if main_broken:
			# 깨진 파일은 지우지 않고 옮겨 둔다
			var corrupt := save_path + ".corrupt"
			if FileAccess.file_exists(corrupt):
				DirAccess.remove_absolute(_abs(corrupt))
			DirAccess.rename_absolute(_abs(save_path), _abs(corrupt))
	Economy.reroll(GameState.day)
	GameState.ensure_requests()


func delete_save() -> void:
	for p in [save_path, _bak_path(), _tmp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(_abs(p))
	GameState.reset()
	save_game()
