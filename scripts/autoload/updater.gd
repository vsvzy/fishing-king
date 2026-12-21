extends Node
## 자동 업데이트: GitHub Releases 의 최신 버전을 확인하고, 새 버전이면 zip 을 받아 exe 를 교체한 뒤 다시 실행한다.
##
## 동작 (내보낸 Windows exe 에서만. 에디터 실행에서는 확인만 가능하고 설치는 하지 않는다)
## 1. https://api.github.com/repos/<REPO>/releases/latest 의 tag_name 과 현재 버전(application/config/version) 비교
## 2. 새 버전이면 FishingKing-windows-x64.zip 을 user://update.zip 으로 다운로드
## 3. zip 안의 .exe 를 FishingKing.exe.new 로 풀고, 실행 중인 exe 는 .old 로 이름 변경 (Windows 는 실행 중 파일 이름 변경 허용)
## 4. .new → 원래 이름, 새 exe 실행 후 종료. 다음 실행 때 .old 삭제
## 실패하면(쓰기 권한 없는 폴더 등) 다운로드 페이지를 열어 준다.

signal update_available(info: Dictionary)
signal up_to_date
signal progress(ratio: float)
signal failed(message: String)
signal installing

const REPO := "vsvzy/fishing-king"
const ASSET_NAME := "FishingKing-windows-x64.zip"
const API_URL := "https://api.github.com/repos/%s/releases/latest" % REPO
const RELEASES_PAGE := "https://github.com/%s/releases/latest" % REPO
const ZIP_PATH := "user://update.zip"

## 최신 릴리스 정보 {version, notes, page, asset_url, size}
var latest: Dictionary = {}
var busy := false

var _check_req: HTTPRequest
var _dl_req: HTTPRequest


func _ready() -> void:
	# 일시정지 메뉴에서도 다운로드가 계속되도록
	process_mode = Node.PROCESS_MODE_ALWAYS
	_check_req = HTTPRequest.new()
	_check_req.timeout = 15.0
	_check_req.request_completed.connect(_on_checked)
	add_child(_check_req)
	_dl_req = HTTPRequest.new()
	_dl_req.use_threads = true
	_dl_req.download_file = ZIP_PATH
	_dl_req.request_completed.connect(_on_downloaded)
	add_child(_dl_req)
	_cleanup_old()


func _process(_delta: float) -> void:
	if busy and _dl_req.get_http_client_status() == HTTPClient.STATUS_BODY:
		var total := _dl_req.get_body_size()
		if total > 0:
			progress.emit(float(_dl_req.get_downloaded_bytes()) / total)


static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## 내보낸 Windows exe 여야 스스로 교체할 수 있다
static func can_self_update() -> bool:
	return OS.get_name() == "Windows" and OS.has_feature("template") and not OS.has_feature("editor")


## "v1.2.10" vs "1.2.9" → 1 (a 가 더 새 버전), 0, -1
static func compare_versions(a: String, b: String) -> int:
	var pa := a.strip_edges().trim_prefix("v").split(".")
	var pb := b.strip_edges().trim_prefix("v").split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


# ------------------------------------------------------------------ 확인

func check() -> void:
	if busy:
		return
	var err := _check_req.request(API_URL, ["User-Agent: FishingKing-Updater", "Accept: application/vnd.github+json"])
	if err != OK:
		failed.emit("업데이트 확인 실패 (%d)" % err)


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		failed.emit("업데이트 서버에 연결하지 못했어요. (%d/%d)" % [result, code])
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not (data is Dictionary) or not data.has("tag_name"):
		failed.emit("업데이트 정보를 읽지 못했어요.")
		return
	latest = {
		"version": str(data.tag_name).trim_prefix("v"),
		"notes": str(data.get("body", "")),
		"page": str(data.get("html_url", RELEASES_PAGE)),
		"asset_url": "",
		"size": 0,
	}
	for a in data.get("assets", []):
		if str(a.get("name", "")) == ASSET_NAME:
			latest.asset_url = str(a.browser_download_url)
			latest.size = int(a.get("size", 0))
	if compare_versions(latest.version, current_version()) > 0:
		update_available.emit(latest)
	else:
		up_to_date.emit()


# ------------------------------------------------------------------ 다운로드 / 설치

func download_and_install() -> void:
	if busy or latest.is_empty():
		return
	if latest.asset_url == "" or not can_self_update():
		# 직접 설치할 수 없으면 다운로드 페이지를 연다
		OS.shell_open(latest.get("page", RELEASES_PAGE))
		return
	busy = true
	progress.emit(0.0)
	var err := _dl_req.request(latest.asset_url, ["User-Agent: FishingKing-Updater"])
	if err != OK:
		_fail("다운로드를 시작하지 못했어요. (%d)" % err)


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("다운로드 실패 (%d/%d)" % [result, code])
		return
	progress.emit(1.0)
	installing.emit()
	var err := install_zip(ProjectSettings.globalize_path(ZIP_PATH), OS.get_executable_path())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ZIP_PATH))
	if err != "":
		_fail(err)
		return
	SaveManager.save_game()
	OS.create_process(OS.get_executable_path(), [])
	get_tree().quit()


func _fail(msg: String) -> void:
	busy = false
	failed.emit(msg + "\n다운로드 페이지에서 직접 받아 주세요.")


## zip 안의 exe 로 target_exe 를 교체한다. 성공하면 "", 실패하면 오류 메시지.
## (테스트에서 임시 파일로도 호출할 수 있게 경로를 인자로 받는다)
static func install_zip(zip_abs: String, target_exe: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(zip_abs) != OK:
		return "받은 파일이 손상됐어요."
	var exe_name := ""
	for f in zip.get_files():
		if f.get_file() == target_exe.get_file():
			exe_name = f
			break
		if f.to_lower().ends_with(".exe") and not f.to_lower().ends_with(".console.exe") and exe_name == "":
			exe_name = f
	if exe_name == "":
		zip.close()
		return "받은 파일에 실행 파일이 없어요."
	var bytes := zip.read_file(exe_name)
	zip.close()
	if bytes.size() < 1024 * 1024:
		return "받은 실행 파일이 너무 작아요."
	var new_path := target_exe + ".new"
	var old_path := target_exe + ".old"
	var f := FileAccess.open(new_path, FileAccess.WRITE)
	if f == null:
		return "게임 폴더에 쓸 수 없어요. (권한 없음)"
	f.store_buffer(bytes)
	f.close()
	if FileAccess.file_exists(old_path):
		DirAccess.remove_absolute(old_path)
	if DirAccess.rename_absolute(target_exe, old_path) != OK:
		DirAccess.remove_absolute(new_path)
		return "실행 중인 파일을 바꾸지 못했어요."
	if DirAccess.rename_absolute(new_path, target_exe) != OK:
		DirAccess.rename_absolute(old_path, target_exe)   # 되돌리기
		return "새 파일로 바꾸지 못했어요."
	return ""


## 지난 업데이트에서 남은 이전 exe 정리
func _cleanup_old() -> void:
	if not can_self_update():
		return
	var old := OS.get_executable_path() + ".old"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
