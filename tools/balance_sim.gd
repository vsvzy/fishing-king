extends SceneTree
## 밸런스 검증 도구.
## 1) 낚싯대별로 CatchRoller 10,000회 → 등급/대물 비율
## 2) 봇 플레이어로 미니게임 성공률 (작은 물고기 / 대물)
## 실행: Godot_console.exe --headless --path . --script res://tools/balance_sim.gd

const N_ROLL := 10000
const N_FIGHT := 400


func _init() -> void:
	# --script 모드에선 autoload 가 _init 시점에 아직 없으므로 한 프레임 뒤 실행
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var db = root.get_node("FishDatabase")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var bonus := {"luck": 0.0, "power": 0.0, "bite": 0.0}

	print("=== 1. 낚싯대별 출현 비율 (잔잔한 호수 + 바다 부두, 낮) ===")
	for spot_id in ["lake", "sea"]:
		var spot = db.get_spot(spot_id)
		var spot_fish: Array = db.fish_for_spot(spot)
		print("-- ", spot.display_name)
		for rod in db.rods_sorted():
			var rarity_count := [0, 0, 0, 0, 0]
			var trophies := 0
			var size_sum := 0.0
			for i in N_ROLL:
				var c := CatchRoller.roll(spot_fish, rod, bonus, false, false, 0.5, rng)
				rarity_count[db.get_fish(c.fish_id).rarity] += 1
				if c.trophy:
					trophies += 1
				size_sum += c.size_ratio
			var pct := rarity_count.map(func(x): return "%5.1f%%" % (100.0 * x / N_ROLL))
			print("  %-14s 등급[일반 고급 희귀 전설 신화] %s | 대물 %4.1f%% | 평균크기 %.2f" % [
				rod.display_name, " ".join(pct), 100.0 * trophies / N_ROLL, size_sum / N_ROLL])

	print("\n=== 2. 미니게임 봇 성공률 (챔질+손맛) ===")
	var cases := [
		["피라미 (작음)", "piramy", 0.5, false],
		["붕어 (보통)", "crucian", 0.6, false],
		["잉어 (중간)", "carp", 0.7, false],
		["잉어 대물", "carp", 1.0, true],
		["가물치 대물", "snakehead", 1.0, true],
		["참다랑어", "tuna", 0.6, false],
		["참다랑어 대물", "tuna", 1.0, true],
		["청새치 대물", "marlin", 1.0, true],
	]
	var rods := ["bamboo", "carbon", "pro", "golden", "dragon"]
	var header := "  %-14s %5s" % ["물고기", "난이도"]
	for r in rods:
		header += " %8s" % r
	print(header)
	for c in cases:
		var fish = db.get_fish(c[1])
		var length: float = lerpf(fish.min_length, fish.max_length, c[2]) * (1.05 if c[3] else 1.0)
		var d := CatchRoller.difficulty(fish, fish.weight_for_length(length), c[3])
		var line := "  %-14s %5.2f" % [c[0], d]
		for rod_id in rods:
			var rod = db.get_rod(rod_id)
			var ok := 0
			for i in N_FIGHT:
				if _bot_hook(d, rng) and _bot_fight(d, fish, rod, rng) == FishingMinigame.Result.CAUGHT:
					ok += 1
			line += " %7.0f%%" % (100.0 * ok / N_FIGHT)
		print(line)
	quit()


## 사람 반응속도 ~ 평균 0.33초
func _bot_hook(d: float, rng: RandomNumberGenerator) -> bool:
	var reaction := clampf(rng.randfn(0.33, 0.1), 0.15, 2.0)
	return reaction <= CatchRoller.hook_window(d)


## 적당히 잘하는 플레이어: 장력 70% 넘으면 놓고, 돌진하면 (반응 지연 후) 반대로 버팀
func _bot_fight(d: float, fish, rod, rng: RandomNumberGenerator) -> int:
	var mg := FishingMinigame.new(d, fish, rod, rng)
	var dt := 1.0 / 30.0
	var reeling := true
	var surge_seen := 0.0
	var steer_correct := true
	var threshold := rng.randf_range(0.6, 0.8)
	# 사람처럼 ~0.25초 늦게 장력을 인지
	var history: Array = []
	var lag := int(rng.randf_range(0.18, 0.32) * 30)
	for i in 30 * 180:
		history.append(mg.tension)
		var seen_tension: float = history[maxi(0, history.size() - 1 - lag)]
		if mg.surging:
			if surge_seen == 0.0:
				steer_correct = rng.randf() < 0.85
			surge_seen += dt
		else:
			surge_seen = 0.0
		var steer := 0
		if mg.surging and surge_seen > 0.3:
			steer = -mg.surge_dir if steer_correct else mg.surge_dir
		if reeling and seen_tension > threshold:
			reeling = false
		elif not reeling and seen_tension < threshold - 0.3:
			reeling = true
		if mg.surging and surge_seen > 0.3 and seen_tension > 0.45:
			reeling = false
		var r := mg.step(dt, reeling, steer)
		if r != FishingMinigame.Result.ONGOING:
			return r
	return FishingMinigame.Result.ESCAPED
