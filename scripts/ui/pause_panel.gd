class_name PausePanel
extends BasePanel
## 일시정지 메뉴: 계속 / 저장 / 감도 / 초기화 / 종료.

var _confirm_reset := false
var _reset_btn: Button
var _sens: HSlider
var _vol: HSlider
var player: Player
var _update_btn: Button
var _version: Label


func _init() -> void:
	super("일시정지", Vector2(460, 520))
	_version = UIKit.label("낚시왕 v%s" % Updater.current_version(), 14, UIKit.MUTED)
	body.add_child(_version)
	Updater.up_to_date.connect(_on_up_to_date)
	Updater.failed.connect(_on_update_failed)
	body.add_child(UIKit.button("계속하기", close))
	body.add_child(UIKit.button("저장하기", _on_save))
	body.add_child(UIKit.label("마우스 감도", 16, UIKit.MUTED))
	_sens = HSlider.new()
	_sens.min_value = 0.2
	_sens.max_value = 3.0
	_sens.step = 0.1
	_sens.value = 1.0
	_sens.value_changed.connect(_on_sens)
	body.add_child(_sens)
	body.add_child(UIKit.label("효과음 음량", 16, UIKit.MUTED))
	_vol = HSlider.new()
	_vol.min_value = 0.0
	_vol.max_value = 1.0
	_vol.step = 0.05
	_vol.value_changed.connect(_on_volume)
	body.add_child(_vol)
	_reset_btn = UIKit.button("데이터 초기화", _on_reset)
	body.add_child(_reset_btn)
	body.add_child(UIKit.button("저장하고 종료", _on_quit))
	_update_btn = UIKit.button("업데이트 확인", _on_check_update)
	body.add_child(_update_btn)
	body.add_child(UIKit.label("조작: WASD 이동 · Shift 달리기 · 마우스 시점\nE 상점/이동 · Tab 가방 · C 도감\n낚시: 좌클릭 꾹→힘 조절→떼서 던지기(걸으면서도), 찌가 잠기면 클릭,\n클릭 유지로 감기 · 돌진 반대 방향키(A/D)로 버티기", 14, UIKit.MUTED))


func refresh() -> void:
	_vol.set_value_no_signal(Sfx.volume)
	_confirm_reset = false
	_reset_btn.text = "데이터 초기화"
	_update_btn.disabled = false
	_update_btn.text = "업데이트 확인"


func _on_save() -> void:
	SaveManager.save_game()
	GameState.toast.emit("저장했어요.")


func _on_sens(v: float) -> void:
	if player:
		player.mouse_sensitivity = v


func _on_volume(v: float) -> void:
	Sfx.volume = v
	Sfx.play("click")


func _on_quit() -> void:
	SaveManager.save_game()
	get_tree().quit()


func _on_reset() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_reset_btn.text = "정말 초기화할까요? 한 번 더 클릭"
		return
	SaveManager.delete_save()
	GameState.toast.emit("새 게임을 시작합니다.")
	close()


func _on_check_update() -> void:
	_update_btn.text = "확인 중..."
	_update_btn.disabled = true
	Updater.check()


func _on_up_to_date() -> void:
	_update_btn.disabled = false
	_update_btn.text = "업데이트 확인"
	if visible:
		GameState.toast.emit("최신 버전이에요. (v%s)" % Updater.current_version())


func _on_update_failed(msg: String) -> void:
	_update_btn.disabled = false
	_update_btn.text = "업데이트 확인"
	if visible:
		GameState.toast.emit(msg)
