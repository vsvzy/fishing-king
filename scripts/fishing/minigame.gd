class_name FishingMinigame
extends RefCounted
## 손맛 미니게임 (장력 + 포획 게이지 + 방향 버티기).
## UI와 분리되어 있어 시뮬레이션(tools/balance_sim.gd)으로 밸런스를 검증할 수 있다.
##
## - 클릭 유지 = 릴 감기: 포획 게이지 ↑, 장력 ↑
## - 놓으면 장력이 내려가지만 물고기가 줄을 끌고 가 게이지 ↓
## - 물고기가 돌진(surge)하면 장력 급상승. 돌진 반대 방향 키(A/D)로 버티면 완화
## - 장력 100% → 줄 끊김 / 너무 오래 안 감으면 → 바늘 빠짐 / 게이지 0 → 도망

enum Result { ONGOING, CAUGHT, LINE_BROKE, ESCAPED, HOOK_LOST }

var difficulty: float
var progress := 0.3
var tension := 0.25
var fish_stamina := 1.0
var surging := false
var surge_dir := 0          # -1 왼쪽, +1 오른쪽
var slack_time := 0.0
var elapsed := 0.0

# 난이도에서 계산되는 파라미터
var reel_rate: float
var tension_up: float
var relax_rate: float
var escape_rate: float
var surge_gap: float
var surge_len: float
var surge_tension: float
var surge_pull: float
var slack_limit: float
var stamina_drain: float
var pattern: int

var _surge_timer := 0.0
var _next_surge := 0.0
var _zig_timer := 0.0
var _rng: RandomNumberGenerator


func _init(difficulty_value: float, fish: FishData, rod: RodData, rng: RandomNumberGenerator = null) -> void:
	_rng = rng if rng else RandomNumberGenerator.new()
	difficulty = clampf(difficulty_value, 0.0, 1.0)
	pattern = fish.pattern if fish else FishData.Pattern.CALM
	# 중간 크기부터 난이도가 빠르게 오르도록 곡선 적용
	var d := pow(difficulty, 0.7)
	var line := 1.0 + rod.line_strength * 1.0
	var reel := 1.0 + rod.reel_speed * 0.8

	reel_rate = lerpf(0.45, 0.07, d) * reel
	tension_up = lerpf(0.15, 0.9, d) / line
	relax_rate = 0.6
	escape_rate = lerpf(0.01, 0.08, d)
	surge_gap = lerpf(6.0, 1.6, d)
	surge_len = lerpf(0.5, 1.6, d)
	surge_tension = lerpf(0.15, 1.8, d) / line
	surge_pull = lerpf(0.01, 0.12, d)
	slack_limit = INF if d < 0.25 else lerpf(4.0, 1.6, d)
	stamina_drain = lerpf(0.35, 0.05, d) * (1.0 + rod.reel_speed * 0.4)

	if pattern == FishData.Pattern.DASH:
		surge_tension *= 1.25
		surge_gap *= 1.2
	elif pattern == FishData.Pattern.ZIGZAG:
		surge_gap *= 0.85
	_next_surge = surge_gap * _rng.randf_range(0.5, 1.0)


## steer: -1(A) / 0 / +1(D)
func step(dt: float, reeling: bool, steer: int) -> Result:
	elapsed += dt
	var stam_f := 0.35 + 0.65 * fish_stamina   # 지친 물고기는 약해진다
	_update_surge(dt, stam_f)

	# 장력
	var t_delta: float
	if reeling:
		t_delta = tension_up * stam_f
	else:
		t_delta = -relax_rate
	if surging:
		var s := surge_tension * stam_f * (1.0 if reeling else 0.35)
		if steer == -surge_dir:
			s *= 0.35         # 반대 방향으로 버팀
		elif steer == surge_dir:
			s *= 1.6          # 같은 방향 → 더 위험
		t_delta += s
		var pull := surge_pull * stam_f * (0.4 if steer == -surge_dir else 1.0)
		progress -= pull * dt
	tension = clampf(tension + t_delta * dt, 0.0, 1.05)

	# 게이지
	if reeling:
		progress += reel_rate * dt * (0.3 if surging else 1.0)
		fish_stamina = maxf(0.0, fish_stamina - stamina_drain * dt * (0.5 + tension))
		slack_time = 0.0
	else:
		progress -= escape_rate * stam_f * dt
		slack_time += dt

	if tension >= 1.0:
		return Result.LINE_BROKE
	if progress >= 1.0:
		progress = 1.0
		return Result.CAUGHT
	if progress <= 0.0:
		return Result.ESCAPED
	if slack_time >= slack_limit:
		return Result.HOOK_LOST
	return Result.ONGOING


func _update_surge(dt: float, stam_f: float) -> void:
	if difficulty < 0.08:
		return   # 아주 작은 물고기는 돌진하지 않는다
	if surging:
		_surge_timer -= dt
		if pattern == FishData.Pattern.ZIGZAG:
			_zig_timer -= dt
			if _zig_timer <= 0.0:
				surge_dir = -surge_dir
				_zig_timer = _rng.randf_range(0.35, 0.7)
		if _surge_timer <= 0.0:
			surging = false
			surge_dir = 0
			_next_surge = surge_gap * _rng.randf_range(0.6, 1.4) / maxf(stam_f, 0.5)
	else:
		_next_surge -= dt
		if _next_surge <= 0.0:
			surging = true
			surge_dir = -1 if _rng.randf() < 0.5 else 1
			_surge_timer = surge_len * _rng.randf_range(0.7, 1.3) * stam_f
			_zig_timer = _rng.randf_range(0.35, 0.7)


## 장력 위험 구간 시작점 (UI 표시용)
func danger_threshold() -> float:
	return 0.8


static func result_text(r: Result) -> String:
	match r:
		Result.CAUGHT: return "잡았다!"
		Result.LINE_BROKE: return "줄이 끊어졌다... 너무 세게 감았어요."
		Result.ESCAPED: return "물고기가 도망갔다..."
		Result.HOOK_LOST: return "줄이 느슨해져 바늘이 빠졌다..."
	return ""
