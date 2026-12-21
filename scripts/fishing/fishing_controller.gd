class_name FishingController
extends Node
## 낚시 상태 머신.
## IDLE/READY --(좌클릭 꾹)--> CASTING → WAITING → BITE → HOOKED → (RESULT | REELING_IN) → READY
## 물고기는 보이지 않고 찌 움직임·화면 흔들림·장력으로만 알 수 있다.

signal state_changed(state: int)
signal message(text: String)
signal fish_caught(info: Dictionary, codex_result: Dictionary, kept: bool)

## CHARGING 은 예전 "길게 눌러 힘 모으기" 자리 (번호 유지용, 지금은 안 씀)
enum State { IDLE, READY, CHARGING, CASTING, WAITING, BITE, HOOKED, REELING_IN, RESULT }

const CAST_TIME := 0.8
const MIN_CAST := 5.0
const MAX_CAST := 24.0
## 판정 시간 중 이 비율 안에 챔질하면 '완벽한 챔질'
const PERFECT_HOOK_RATIO := 0.35
const PERFECT_HOOK_BONUS := 0.12
const INPUT_BLOCK_TIME := 0.2
## 이만큼 꾹 눌러야 힘 모으기 시작 (스치는 클릭으로는 안 던지게)
const CHARGE_DELAY := 0.15
## 힘 게이지가 오르내리는 속도 (1초에 0→100% 의 0.9배)
const CHARGE_SPEED := 0.9

var player: Player
var world: World
var state: State = State.IDLE
var cast_power := 0.0
var minigame: FishingMinigame
var current: Dictionary = {}      # CatchRoller.roll 결과
var current_fish: FishData

var _rng := RandomNumberGenerator.new()
var _input_block := 0.0
var _armed := false
var _hold_t := 0.0
var _charging := false
var _marker: MeshInstance3D
var _wait := 0.0
var _nibble_cooldown := 0.0
var _nibble := 0.0
var _bite_timer := 0.0
var _bite_window := 1.0
## 마지막 챔질이 완벽했는지 (UI 표시용)
var perfect_hook := false
var _cast_from := Vector3.ZERO
var _cast_target := Vector3.ZERO
var _anim_t := 0.0
var _reel_from := Vector3.ZERO
var _side := 0.0
var _was_surging := false
var _thrash_t := 0.0
var _bobber: Node3D
var _alert: Label3D
var _line: MeshInstance3D
var _line_mesh: ImmediateMesh
var _line_mat: StandardMaterial3D


func setup(p: Player, w: World) -> void:
	player = p
	world = w
	_rng.randomize()
	_build_visuals()


func _build_visuals() -> void:
	_bobber = Node3D.new()
	_bobber.name = "Bobber"
	_bobber.top_level = true
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.95, 0.15, 0.1)
	red.emission_enabled = true
	red.emission = Color(0.6, 0.05, 0.0)
	red.emission_energy_multiplier = 0.4
	var white := StandardMaterial3D.new()
	white.albedo_color = Color.WHITE
	var s1 := SphereMesh.new()
	s1.radius = 0.09
	s1.height = 0.18
	var low := MeshInstance3D.new()
	low.mesh = s1
	low.material_override = red
	_bobber.add_child(low)
	var s2 := SphereMesh.new()
	s2.radius = 0.06
	s2.height = 0.12
	var top := MeshInstance3D.new()
	top.mesh = s2
	top.material_override = white
	top.position.y = 0.09
	_bobber.add_child(top)
	var stick := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.01
	sm.bottom_radius = 0.01
	sm.height = 0.18
	stick.mesh = sm
	stick.material_override = red
	stick.position.y = 0.2
	_bobber.add_child(stick)
	_alert = Label3D.new()
	_alert.text = "!"
	_alert.font_size = 160
	_alert.pixel_size = 0.006
	_alert.modulate = Color(1, 0.85, 0.1)
	_alert.outline_size = 24
	_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert.no_depth_test = true
	_alert.position.y = 0.9
	_alert.visible = false
	_bobber.add_child(_alert)
	_bobber.scale = Vector3.ONE * 1.8   # 멀리서도 잘 보이게
	_bobber.visible = false
	world.add_child(_bobber)

	# 조준 고리
	_marker = MeshInstance3D.new()
	_marker.top_level = true
	var ring := TorusMesh.new()
	ring.inner_radius = 0.6
	ring.outer_radius = 0.78
	ring.rings = 32
	_marker.mesh = ring
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = Color(1.0, 0.95, 0.6, 0.75)
	mm.no_depth_test = true
	_marker.material_override = mm
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	world.add_child(_marker)

	_line_mesh = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	_line.top_level = true
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.albedo_color = Color(0.95, 0.95, 0.95)
	world.add_child(_line)


# ------------------------------------------------------------------ 외부 API

func enter() -> void:
	if state != State.IDLE:
		return
	player.fishing_mode = true
	_set_state(State.READY)


## 낚시 모드 종료 (싸우는 중에는 불가)
func exit() -> bool:
	if state in [State.BITE, State.HOOKED, State.RESULT, State.CASTING]:
		return false
	_hide_tackle()
	player.fishing_mode = false
	player.rod_pivot.rotation.x = 0
	_set_state(State.IDLE)
	return true


## 다른 창(가방/도감)을 열면 안 되는 상태
func busy() -> bool:
	return state in [State.CHARGING, State.CASTING, State.BITE, State.HOOKED, State.RESULT]


func result_closed() -> void:
	if state == State.RESULT:
		_set_state(State.READY)


## 디버그: 지금 바로 입질
func debug_force_bite() -> void:
	if state == State.WAITING:
		_wait = 0.0


# ------------------------------------------------------------------ 진행

func _process(delta: float) -> void:
	# 창을 닫거나 마우스를 다시 잡은 그 클릭으로 바로 던지지 않도록 잠깐 입력을 막는다
	if GameState.ui_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_input_block = INPUT_BLOCK_TIME
		_armed = false
		_cancel_charge()   # 창이 열리면 모으던 힘은 취소 (던지지 않음)
	else:
		_input_block = maxf(0.0, _input_block - delta)
	var input_ok := _input_block <= 0.0
	var pressed := input_ok and Input.is_action_just_pressed("reel")
	var held := input_ok and Input.is_action_pressed("reel")
	# 던지기는 '새로 누른' 클릭을 꾹 누르고 있을 때만 (막혀 있던 클릭을 계속 누르고 있어도 안 던짐)
	if pressed:
		_armed = true
	if not held:
		_armed = false

	if state == State.IDLE or state == State.READY:
		_handle_hold(delta, _armed)
		_update_aim_marker()
		if state == State.IDLE:
			return
	else:
		_update_aim_marker()

	match state:
		State.READY:
			if not _charging:
				player.rod_pivot.rotation.x = lerpf(player.rod_pivot.rotation.x, 0.0, 8.0 * delta)
			# 걸어가면 낚시 끝 (E 를 누르지 않아도 된다)
			if not GameState.ui_open and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3:
				exit()
		State.CASTING:
			_anim_t += delta / CAST_TIME
			var t := minf(_anim_t, 1.0)
			# 짧게 뒤로 젖혔다가 앞으로 휘두르기
			var rod_target := 0.7 if _anim_t < 0.15 else -0.25
			player.rod_pivot.rotation.x = lerpf(player.rod_pivot.rotation.x, rod_target, 16.0 * delta)
			var pos := _cast_from.lerp(_cast_target, t)
			pos.y += sin(t * PI) * (2.5 + cast_power * 3.0)
			_bobber.global_position = pos
			if t >= 1.0:
				_land()
		State.WAITING:
			_process_waiting(delta, pressed)
		State.BITE:
			_bite_timer -= delta
			var dip := -0.3 + sin(Time.get_ticks_msec() * 0.04) * 0.05
			_bobber.global_position = _cast_target + Vector3(0, dip, 0)
			if pressed:
				_hook()
			elif _bite_timer <= 0.0:
				message.emit("미끼만 먹고 도망갔다... 찌가 쑥 잠길 때 바로 클릭하세요!")
				GameState.break_streak()
				_alert.visible = false
				_start_reel_in()
		State.HOOKED:
			_process_fight(delta, held)
		State.REELING_IN:
			_anim_t += delta / 0.5
			var t := minf(_anim_t, 1.0)
			var tip := player.rod_tip.global_position
			var p := _reel_from.lerp(tip, t)
			p.y += sin(t * PI) * 1.0
			_bobber.global_position = p
			player.rod_pivot.rotation.x = lerpf(player.rod_pivot.rotation.x, 0.0, 8.0 * delta)
			Sfx.set_reel(true, 0.3)
			if t >= 1.0:
				_hide_tackle()
				_set_state(State.READY)
	_update_line()


## 좌클릭을 꾹 누르면 던지는 힘이 0~100% 를 왔다 갔다 하고, 떼는 순간의 힘으로 던진다.
## E 없이, 걸어 다니면서도 할 수 있다 (누르는 동안 계속 이동 가능, 던지는 순간 멈춰 선다).
## 스치는 클릭(CHARGE_DELAY 미만)은 무시한다.
func _handle_hold(delta: float, holding: bool) -> void:
	var allowed := not GameState.ui_open
	if state == State.IDLE:
		allowed = allowed and world.interaction_at(player.global_position) not in ["shop", "travel"]
	if holding and allowed:
		_hold_t += delta
		if _hold_t >= CHARGE_DELAY:
			_charging = true
			cast_power = pingpong((_hold_t - CHARGE_DELAY) * CHARGE_SPEED, 1.0)
			player.rod_pivot.rotation.x = lerpf(player.rod_pivot.rotation.x, 0.25 + 0.5 * cast_power, 14.0 * delta)
		return
	if not holding and _charging and allowed:
		# 뗐다 → 지금 힘으로 던지기
		_cancel_charge()
		if not can_cast_here():
			message.emit("물 쪽을 보고 던지세요!")
			Sfx.play("error", 1.0, -8.0)
			return
		if state == State.IDLE:
			enter()
		_start_cast()
		return
	_cancel_charge()
	if state == State.IDLE:
		player.rod_pivot.rotation.x = lerpf(player.rod_pivot.rotation.x, 0.0, 8.0 * delta)


func _cancel_charge() -> void:
	_hold_t = 0.0
	_charging = false


## 힘을 모으는 중인지 (UI 표시용)
func is_charging() -> bool:
	return _charging


## 지금 보는 방향으로 던질 수 있는 물이 있는지 (가까이~멀리 중 어디든)
func water_ahead() -> bool:
	for p in [0.0, 0.5, 1.0]:
		var target := player.global_position + player.aim_direction() * lerpf(MIN_CAST, MAX_CAST, p)
		target.y = 0.0
		if world.is_water(target):
			return true
	return false


func cast_target() -> Vector3:
	var target := player.global_position + player.aim_direction() * lerpf(MIN_CAST, MAX_CAST, cast_power)
	target.y = 0.0
	return target


## 던지기 전: 찌가 떨어질 자리에 물결 고리 표시 (물이 아니면 숨김)
func _update_aim_marker() -> void:
	# 힘을 모으는 동안만: 지금 떼면 떨어질 자리
	if not _charging or GameState.ui_open:
		_marker.visible = false
		return
	var target := cast_target()
	_marker.visible = world.is_water(target)
	_marker.global_position = target + Vector3(0, 0.04, 0)
	var s := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
	_marker.scale = Vector3(s, 0.4, s) * lerpf(1.0, 2.2, cast_power)


func can_cast_here() -> bool:
	return world.is_water(cast_target())


func _start_cast() -> void:
	var target := cast_target()
	if not world.is_water(target):
		message.emit("물 쪽을 보고 던지세요!")
		_set_state(State.READY)
		return
	_cast_from = player.rod_tip.global_position
	_cast_target = target
	_anim_t = 0.0
	_bobber.global_position = _cast_from
	_bobber.visible = true
	_line.visible = true
	Sfx.play("cast", lerpf(1.2, 0.85, cast_power))
	_set_state(State.CASTING)


func _land() -> void:
	_bobber.global_position = _cast_target
	SplashFX.spawn(world, _cast_target, 0.8)
	Sfx.play("plop")
	var rod := GameState.get_rod()
	var bonus := GameState.bait_bonus()
	var spot := GameState.get_spot()
	current = CatchRoller.roll(FishDatabase.fish_for_spot(spot), rod, bonus,
		GameState.is_night(), GameState.is_raining(), cast_power, _rng)
	if current.is_empty():
		message.emit("지금 시간엔 아무것도 물지 않는 것 같다...")
		_start_reel_in()
		return
	current_fish = FishDatabase.get_fish(current.fish_id)
	_wait = CatchRoller.wait_time(rod, bonus, _rng)
	_nibble_cooldown = _rng.randf_range(1.0, 2.5)
	_nibble = 0.0
	_set_state(State.WAITING)


## 기다리는 동안 가짜 입질(살짝 톡톡)이 온다. 이때 챔질하면 물고기가 놀라 도망간다.
func _process_waiting(delta: float, pressed: bool) -> void:
	_wait -= delta
	_nibble_cooldown -= delta
	if _nibble_cooldown <= 0.0 and _wait > 1.0:
		_nibble = 0.12
		Sfx.play("nibble", 1.0, -4.0)
		SplashFX.spawn(world, _cast_target, 0.25)
		_nibble_cooldown = _rng.randf_range(1.2, 3.0)
	_nibble = move_toward(_nibble, 0.0, delta * 0.4)
	var bob := sin(Time.get_ticks_msec() * 0.003) * 0.03
	_bobber.global_position = _cast_target + Vector3(0, bob - _nibble, 0)
	if pressed:
		message.emit("너무 일찍 챔질했어요! 물고기가 놀라 도망갔다.")
		GameState.break_streak()
		Sfx.play("escape", 1.3, -6.0)
		_start_reel_in()
		return
	if _wait <= 0.0:
		_bite_window = CatchRoller.hook_window(current.difficulty)
		_bite_timer = _bite_window
		_alert.visible = true
		SplashFX.spawn(world, _cast_target, 0.7)
		Sfx.play("bite")
		player.shake(0.4)
		_set_state(State.BITE)


func _hook() -> void:
	_alert.visible = false
	GameState.consume_bait()
	minigame = FishingMinigame.new(current.difficulty, current_fish, GameState.get_rod(), _rng)
	_side = 0.0
	_was_surging = false
	Sfx.play("hook")
	# 찌가 잠긴 직후(판정 시간의 앞 35%)에 챔질하면 '완벽한 챔질': 게이지를 조금 채운 채 시작
	var reaction := 1.0 - _bite_timer / maxf(_bite_window, 0.01)
	perfect_hook = reaction <= PERFECT_HOOK_RATIO
	if perfect_hook:
		minigame.progress += PERFECT_HOOK_BONUS
	var d: float = current.difficulty
	var hint := "가벼운 입질! 클릭을 꾹 눌러 감아요."
	if d >= 0.75:
		hint = "괴물급이다!!! 장력을 조심해!"
	elif d >= 0.45:
		hint = "엄청난 힘이다!! 돌진할 땐 반대 방향키로 버텨요."
	elif d >= 0.15:
		hint = "제법 묵직하다!"
	if perfect_hook:
		hint = "완벽한 챔질! " + hint
		Sfx.play("coin", 1.4, -8.0)
	message.emit(hint)
	player.shake(0.6)
	_set_state(State.HOOKED)


func _process_fight(delta: float, held: bool) -> void:
	var steer := 0
	if not GameState.ui_open:
		var ax := Input.get_axis("move_left", "move_right")
		steer = 0 if absf(ax) < 0.3 else int(signf(ax))
	var r := minigame.step(delta, held, steer)

	# 찌 위치: 게이지가 찰수록 가까이, 돌진하면 옆으로 끌려감
	_side = lerpf(_side, float(minigame.surge_dir) * 3.0, 2.0 * delta)
	var near := player.global_position + player.aim_direction() * 2.5
	near.y = 0.0
	var pos := near.lerp(_cast_target, 1.0 - minigame.progress)
	var right := player.aim_direction().cross(Vector3.UP)
	pos += right * _side
	pos.y = -0.12 + sin(Time.get_ticks_msec() * 0.02) * 0.04 * minigame.tension
	_bobber.global_position = pos
	player.rod_pivot.rotation.x = lerpf(player.rod_pivot.rotation.x, -minigame.tension * 0.6, 10.0 * delta)
	if minigame.surging and minigame.tension > 0.5:
		player.shake(0.25 + minigame.tension * 0.3)
	_fight_fx(delta, held, pos)

	if r == FishingMinigame.Result.ONGOING:
		return
	if r == FishingMinigame.Result.CAUGHT:
		_on_caught()
	else:
		message.emit(FishingMinigame.result_text(r))
		GameState.break_streak()
		if r == FishingMinigame.Result.LINE_BROKE:
			Sfx.play("snap")
			player.shake(1.0)
			_hide_tackle()
			_set_state(State.READY)
		else:
			Sfx.play("escape")
			_start_reel_in()


## 손맛 중 소리·물보라: 릴 소리, 장력 삐걱임, 돌진할 때 물보라
func _fight_fx(delta: float, held: bool, pos: Vector3) -> void:
	Sfx.set_reel(held, minigame.tension)
	Sfx.set_creak(minigame.tension)
	var big := 0.5 + minigame.difficulty * 1.5
	if minigame.surging and not _was_surging:
		Sfx.play("splash", lerpf(1.3, 0.75, minigame.difficulty), lerpf(-10.0, 0.0, minigame.difficulty))
		SplashFX.spawn(world, pos, big)
		_thrash_t = 0.0
	elif minigame.surging:
		_thrash_t += delta
		if _thrash_t > 0.45:   # 몸부림치는 동안 계속 물이 튄다
			_thrash_t = 0.0
			SplashFX.spawn(world, pos, big * 0.5)
			Sfx.play("plop", 0.8, -8.0)
	_was_surging = minigame.surging


func _on_caught() -> void:
	SplashFX.spawn(world, _bobber.global_position, 1.0 + minigame.difficulty)
	Sfx.play("splash", 1.1)
	_hide_tackle()
	var codex_result := GameState.register_catch(current)
	var kept := GameState.add_fish(current)
	GameState.add_streak()
	codex_result["perfect_hook"] = perfect_hook
	codex_result["fight_time"] = minigame.elapsed
	SaveManager.save_game()
	_set_state(State.RESULT)
	fish_caught.emit(current, codex_result, kept)


func _start_reel_in() -> void:
	_alert.visible = false
	_reel_from = _bobber.global_position
	_anim_t = 0.0
	_set_state(State.REELING_IN)


func _hide_tackle() -> void:
	_bobber.visible = false
	_alert.visible = false
	_line.visible = false
	_line_mesh.clear_surfaces()


func _set_state(s: State) -> void:
	state = s
	Sfx.set_reel(false, 0.0)
	Sfx.set_creak(0.0)
	state_changed.emit(s)


# ------------------------------------------------------------------ 연출

func _update_line() -> void:
	_line_mesh.clear_surfaces()
	if not _bobber.visible:
		return
	var a := player.rod_tip.global_position
	var b := _bobber.global_position + Vector3(0, 0.25, 0)
	var sag := 0.0
	match state:
		State.WAITING, State.BITE:
			sag = 0.4 + a.distance_to(b) * 0.03
		State.HOOKED:
			sag = (1.0 - minigame.tension) * 1.2
		State.CASTING:
			sag = 0.2
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _line_mat)
	var segments := 20
	for i in segments + 1:
		var t := float(i) / segments
		var p := a.lerp(b, t)
		p.y -= sin(t * PI) * sag
		_line_mesh.surface_add_vertex(p)
	_line_mesh.surface_end()

