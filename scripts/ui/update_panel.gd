class_name UpdatePanel
extends BasePanel
## 새 버전 안내 + 다운로드 진행 표시. Updater 신호를 받아 갱신한다.

var _versions: Label
var _notes: Label
var _bar: ProgressBar
var _status: Label
var _update_btn: Button
var _later_btn: Button
var _page_btn: Button


func _init() -> void:
	super("새 버전이 나왔어요!", Vector2(620, 420))
	_versions = UIKit.label("", 20, UIKit.GOLD)
	body.add_child(_versions)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(580, 170)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_notes = UIKit.label("", 15, UIKit.MUTED)
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes.custom_minimum_size.x = 560
	sc.add_child(_notes)
	_bar = UIKit.bar(UIKit.GOOD, 18)
	_bar.visible = false
	body.add_child(_bar)
	_status = UIKit.label("", 15)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 580
	body.add_child(_status)
	var hb := HBoxContainer.new()
	body.add_child(hb)
	_update_btn = UIKit.button("지금 업데이트", _on_update, 200)
	hb.add_child(_update_btn)
	_later_btn = UIKit.button("나중에", close, 120)
	hb.add_child(_later_btn)
	_page_btn = UIKit.button("다운로드 페이지 열기", _on_page, 200)
	_page_btn.visible = false
	hb.add_child(_page_btn)
	Updater.progress.connect(_on_progress)
	Updater.failed.connect(_on_failed)
	Updater.installing.connect(_on_installing)


func refresh() -> void:
	var info := Updater.latest
	_versions.text = "현재 v%s  →  새 버전 v%s" % [Updater.current_version(), info.get("version", "?")]
	var notes := _plain(str(info.get("notes", "")))
	if notes.length() > 1200:
		notes = notes.substr(0, 1200) + " …"
	_notes.text = notes if notes != "" else "변경 사항 설명이 없어요."
	_bar.visible = Updater.busy
	_update_btn.disabled = Updater.busy
	_later_btn.disabled = Updater.busy
	_page_btn.visible = false
	if Updater.can_self_update():
		var mb := float(info.get("size", 0)) / 1048576.0
		_status.text = "받는 데 시간이 조금 걸려요%s. 끝나면 게임이 저장되고 자동으로 다시 시작해요." % (" (%.0fMB)" % mb if mb > 0.0 else "")
		_update_btn.text = "지금 업데이트"
	else:
		_status.text = "이 실행 방식에서는 자동 설치를 할 수 없어요. 다운로드 페이지에서 받아 주세요."
		_update_btn.text = "다운로드 페이지 열기"


## 릴리스 설명(마크다운)을 읽기 쉬운 글자로: 제목 기호·굵게·목록 기호 정리
static func _plain(md: String) -> String:
	var out := PackedStringArray()
	for line in md.replace("\r", "").split("\n"):
		var l := line.strip_edges()
		while l.begins_with("#"):
			l = l.substr(1)
		l = l.strip_edges().replace("**", "").replace("`", "")
		if l.begins_with("- ") or l.begins_with("* "):
			l = "• " + l.substr(2)
		out.append(l)
	return "\n".join(out).strip_edges()


func _on_update() -> void:
	if not Updater.can_self_update():
		_on_page()
		return
	_update_btn.disabled = true
	_later_btn.disabled = true
	_bar.visible = true
	_bar.value = 0.0
	_status.text = "다운로드 중..."
	Updater.download_and_install()


func _on_page() -> void:
	OS.shell_open(Updater.latest.get("page", Updater.RELEASES_PAGE))


func _on_progress(r: float) -> void:
	_bar.value = r
	if visible and Updater.busy:
		_status.text = "다운로드 중... %d%%" % roundi(r * 100.0)


func _on_installing() -> void:
	_status.text = "설치 중... 잠시 후 게임이 다시 시작돼요."


func _on_failed(msg: String) -> void:
	if not visible:
		return
	_status.text = msg
	_status.add_theme_color_override("font_color", UIKit.BAD)
	_bar.visible = false
	_later_btn.disabled = false
	_update_btn.disabled = false
	_page_btn.visible = true


## 다운로드 중에는 닫지 않는다
func close() -> void:
	if Updater.busy:
		return
	_status.remove_theme_color_override("font_color")
	super()
