extends Node
## 플레이어 진행 상황 전체(돈, 가방, 낚싯대, 미끼, 도감, 시간/날씨, 의뢰, 연속 기록).

signal money_changed(amount: int)
signal inventory_changed
signal rod_changed(rod: RodData)
signal bait_changed
signal codex_changed(fish_id: String)
signal spot_changed(spot: SpotData)
signal day_changed(day: int)
signal toast(text: String)
signal requests_changed
signal streak_changed(streak: int)

const SAVE_VERSION := 2
const START_MONEY := 200
const START_BAG := 20
const BAG_UPGRADE_SIZE := 10
const MAX_BAG := 80
## 실제 30초 = 게임 1시간 (하루 12분)
const SECONDS_PER_HOUR := 30.0
## 도감 수집률 보상: [비율, 돈, 낚싯대 id]
const CODEX_REWARDS := [
	[0.25, 1000, ""],
	[0.5, 5000, ""],
	[0.75, 20000, ""],
	[1.0, 50000, "master"],
]
## 모든 어종 대물 달성 보상 (도감 100% 이후의 최종 목표)
const TROPHY_MASTER_REWARD := 200000
## 신선도: 하루 지날 때마다 판매가 -15%, 최저 50%. 대물은 박제라 상하지 않는다.
const FRESH_LOSS_PER_DAY := 0.15
const FRESH_MIN := 0.5
## 연속 낚시: 1마리당 행운 +0.02, 최대 +0.1
const STREAK_LUCK := 0.02
const STREAK_LUCK_MAX := 0.1
const REQUEST_COUNT := 3

var money: int = START_MONEY
var inventory: Array = []          # [{uid, fish_id, length, weight, size_ratio, trophy, bought, day}]
var bag_capacity: int = START_BAG
var owned_rods: Array = ["bamboo"]
var equipped_rod: String = "bamboo"
var baits: Dictionary = {}         # bait_id -> 개수
## "" = 기본 지렁이, "<bait_id>" = 소모성 미끼, "live:<uid>" = 가방의 물고기를 생미끼로
var equipped_bait: String = ""
var codex: Dictionary = {}         # fish_id -> {count, max_length, max_weight, trophy}
var codex_rewards_claimed: Array = []
var unlocked_spots: Array = ["lake"]
var current_spot: String = "lake"
var day: int = 1
var hour: float = 7.0
var weather: String = "clear"      # clear / rain
var next_uid: int = 1
var total_caught: int = 0
## 세이브마다 다른 시세 (날짜만으로 시세를 미리 알 수 없게)
var market_seed: int = 0
## 놓치지 않고 연속으로 잡은 수
var streak: int = 0
var best_streak: int = 0
## 오늘의 의뢰 [{fish_id, min_length, reward, done}]
var requests: Array = []
var requests_day: int = 0
var trophy_master_claimed := false

## UI 창이 열려 있으면 플레이어 조작을 막는다
var ui_open: bool = false

var _was_night := false


func _ready() -> void:
	_setup_input()
	if market_seed == 0:
		market_seed = _new_seed()


func _process(delta: float) -> void:
	hour += delta / SECONDS_PER_HOUR
	if hour >= 24.0:
		hour -= 24.0
		_new_day()
	_check_day_night()


func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "interact": [KEY_E],
		"bag": [KEY_TAB, KEY_I], "codex": [KEY_C],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("reel"):
		InputMap.add_action("reel")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("reel", mb)


static func _new_seed() -> int:
	return randi_range(1, 1 << 30)


# ---------------------------------------------------------------- 시간/날씨

func _new_day() -> void:
	day += 1
	weather = "rain" if randf() < 0.25 else "clear"
	Economy.reroll(day)
	ensure_requests()
	day_changed.emit(day)
	toast.emit("%d일차 아침이 밝았다. 오늘 날씨: %s · 새 의뢰가 들어왔어요!" % [day, "비" if weather == "rain" else "맑음"])
	if _has_stale_fish():
		toast.emit("가방 속 물고기의 신선도가 떨어지고 있어요. 빨리 파는 게 좋아요.")
	SaveManager.save_game()


func _has_stale_fish() -> bool:
	for e in inventory:
		if not e.trophy and int(e.get("day", day)) < day:
			return true
	return false


## 낮↔밤이 바뀌는 순간 알려 준다 (항상 밤인 낚시터는 제외)
func _check_day_night() -> void:
	var night := is_night()
	if night == _was_night:
		return
	_was_night = night
	var spot := get_spot()
	if spot != null and spot.always_night:
		return
	if night:
		toast.emit("해가 졌다. 밤에만 나오는 물고기들이 움직이기 시작해요.")
	else:
		toast.emit("해가 떴다. 낮 물고기들이 돌아왔어요.")


func is_night() -> bool:
	var spot := get_spot()
	if spot != null and spot.always_night:
		return true
	return hour < 6.0 or hour >= 19.0


func is_raining() -> bool:
	return weather == "rain"


func time_text() -> String:
	var h := int(hour)
	var m := int((hour - h) * 60.0) / 10 * 10
	return "%d일차 %02d:%02d" % [day, h, m]


# ---------------------------------------------------------------- 돈

func add_money(amount: int) -> void:
	money += amount
	if amount > 0:
		Sfx.play("coin")
	money_changed.emit(money)


func spend(amount: int) -> bool:
	if money < amount:
		toast.emit("돈이 부족해요! (필요: %s원)" % format_money(amount))
		Sfx.play("error")
		return false
	money -= amount
	money_changed.emit(money)
	return true


static func format_money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


# ---------------------------------------------------------------- 가방

func bag_full() -> bool:
	return inventory.size() >= bag_capacity


func add_fish(catch_info: Dictionary, bought: bool = false) -> bool:
	if bag_full():
		return false
	var entry := {
		"uid": next_uid,
		"fish_id": catch_info.fish_id,
		"length": catch_info.length,
		"weight": catch_info.weight,
		"size_ratio": catch_info.size_ratio,
		"trophy": catch_info.trophy,
		"bought": bought,
		"day": day,
	}
	next_uid += 1
	inventory.append(entry)
	inventory_changed.emit()
	return true


func get_entry(uid: int) -> Dictionary:
	for e in inventory:
		if int(e.uid) == uid:
			return e
	return {}


func remove_fish(uid: int) -> void:
	for i in inventory.size():
		if int(inventory[i].uid) == uid:
			inventory.remove_at(i)
			break
	if equipped_bait == "live:%d" % uid:
		equipped_bait = ""
		bait_changed.emit()
	inventory_changed.emit()


## 신선도 0.5~1.0. 잡은 날 100%, 하루마다 -15%. 대물은 박제라 그대로.
func freshness(entry: Dictionary) -> float:
	if entry.get("trophy", false):
		return 1.0
	var age := day - int(entry.get("day", day))
	return maxf(FRESH_MIN, 1.0 - FRESH_LOSS_PER_DAY * maxi(age, 0))


func freshness_text(entry: Dictionary) -> String:
	if entry.get("trophy", false):
		return "박제 (상하지 않음)"
	return "신선도 %d%%" % roundi(freshness(entry) * 100.0)


func live_bait_uid() -> int:
	if equipped_bait.begins_with("live:"):
		return int(equipped_bait.substr(5))
	return -1


## 가방이 꽉 찼을 때 바꿔 넣을 후보: 대물·생미끼가 아닌 가장 싼 물고기
func cheapest_swappable() -> Dictionary:
	var live_uid := live_bait_uid()
	var best := {}
	var best_price := 0
	for e in inventory:
		if e.trophy or int(e.uid) == live_uid:
			continue
		var p := Economy.sell_price(e)
		if best.is_empty() or p < best_price:
			best = e
			best_price = p
	return best


# ---------------------------------------------------------------- 낚싯대 / 미끼

func get_rod() -> RodData:
	return FishDatabase.get_rod(equipped_rod)


func give_rod(rod_id: String) -> void:
	if rod_id not in owned_rods:
		owned_rods.append(rod_id)


func equip_rod(rod_id: String) -> void:
	if rod_id in owned_rods:
		equipped_rod = rod_id
		rod_changed.emit(get_rod())


func equip_bait(bait_id: String) -> void:
	equipped_bait = bait_id
	bait_changed.emit()


func bait_label() -> String:
	if equipped_bait == "":
		return "지렁이 (기본)"
	if equipped_bait.begins_with("live:"):
		var e := get_entry(live_bait_uid())
		if e.is_empty():
			return "지렁이 (기본)"
		return "생미끼: %s" % FishDatabase.get_fish(e.fish_id).display_name
	var b := FishDatabase.get_bait(equipped_bait)
	return "%s ×%d" % [b.display_name, baits.get(equipped_bait, 0)] if b else "지렁이 (기본)"


## 현재 미끼(+연속 낚시)가 주는 보너스 {luck, power, bite}
func bait_bonus() -> Dictionary:
	var bonus := {"luck": 0.0, "power": 0.0, "bite": 0.0}
	if equipped_bait.begins_with("live:"):
		var e := get_entry(live_bait_uid())
		if not e.is_empty():
			var f := FishDatabase.get_fish(e.fish_id)
			# 생미끼: 대물 확률 ↑ (살아있는 물고기를 쫓는 포식자).
			# 싼 피라미 한 마리가 비싼 낚싯대를 대신하지 않도록 낚싯대 한 단계 정도로 제한한다.
			bonus.power = 0.3 + 0.1 * f.rarity
			bonus.luck = 0.05
			bonus.bite = 0.1
	elif equipped_bait != "":
		var b := FishDatabase.get_bait(equipped_bait)
		if b and baits.get(equipped_bait, 0) > 0:
			bonus.luck = b.luck_bonus + (b.night_luck_bonus if is_night() else 0.0)
			bonus.power = b.power_bonus
			bonus.bite = b.bite_bonus
	bonus.luck += streak_luck()
	return bonus


## 물고기를 걸었을 때 미끼 1개 소모
func consume_bait() -> void:
	if equipped_bait == "":
		return
	if equipped_bait.begins_with("live:"):
		var uid := live_bait_uid()
		equipped_bait = ""
		remove_fish(uid)
	else:
		var left: int = baits.get(equipped_bait, 0) - 1
		baits[equipped_bait] = maxi(left, 0)
		if left <= 0:
			toast.emit("미끼를 다 썼어요. 기본 지렁이로 바뀝니다.")
			equipped_bait = ""
	bait_changed.emit()


# ---------------------------------------------------------------- 연속 낚시

func streak_luck() -> float:
	return minf(streak * STREAK_LUCK, STREAK_LUCK_MAX)


func add_streak() -> void:
	streak += 1
	if streak > best_streak:
		best_streak = streak
	if streak == roundi(STREAK_LUCK_MAX / STREAK_LUCK):
		toast.emit("%d연속 낚시! 손이 풀렸어요. 행운 보너스 최대 (+%.2f)" % [streak, STREAK_LUCK_MAX])
	streak_changed.emit(streak)


func break_streak() -> void:
	if streak >= 3:
		toast.emit("연속 낚시 %d마리에서 끊겼어요." % streak)
	streak = 0
	streak_changed.emit(streak)


# ---------------------------------------------------------------- 도감

## 잡은 물고기를 도감에 기록. {is_new, is_record, prev_max}
func register_catch(catch_info: Dictionary) -> Dictionary:
	var id: String = catch_info.fish_id
	var is_new := not codex.has(id)
	var rec: Dictionary = codex.get(id, {"count": 0, "max_length": 0.0, "max_weight": 0.0, "trophy": false})
	var prev_max: float = rec.max_length
	var is_record: bool = not is_new and catch_info.length > rec.max_length
	var first_trophy: bool = catch_info.trophy and not rec.trophy
	rec.count += 1
	rec.max_length = maxf(rec.max_length, catch_info.length)
	rec.max_weight = maxf(rec.max_weight, catch_info.weight)
	rec.trophy = rec.trophy or catch_info.trophy
	codex[id] = rec
	total_caught += 1
	codex_changed.emit(id)
	if is_new:
		_check_codex_rewards()
	if first_trophy:
		_check_trophy_master()
	return {"is_new": is_new, "is_record": is_record, "prev_max": prev_max, "first_trophy": first_trophy}


func codex_ratio() -> float:
	var total := FishDatabase.fish.size()
	return 0.0 if total == 0 else float(codex.size()) / total


func _check_codex_rewards() -> void:
	var ratio := codex_ratio()
	for i in CODEX_REWARDS.size():
		var r: Array = CODEX_REWARDS[i]
		if ratio + 0.0001 >= r[0] and i not in codex_rewards_claimed:
			codex_rewards_claimed.append(i)
			add_money(r[1])
			var msg := "도감 %d%% 달성 보상! +%s원" % [int(r[0] * 100), format_money(r[1])]
			if r[2] != "":
				give_rod(r[2])
				msg += " / %s 획득!" % FishDatabase.get_rod(r[2]).display_name
				msg += " 다음 목표: 모든 어종의 대물 낚기!"
			toast.emit(msg)


func trophy_count() -> int:
	var n := 0
	for id in codex:
		if codex[id].get("trophy", false):
			n += 1
	return n


func _check_trophy_master() -> void:
	if trophy_master_claimed or FishDatabase.fish.is_empty():
		return
	if trophy_count() >= FishDatabase.fish.size():
		trophy_master_claimed = true
		add_money(TROPHY_MASTER_REWARD)
		toast.emit("모든 어종의 대물을 낚았다! 진정한 낚시왕! +%s원" % format_money(TROPHY_MASTER_REWARD))


# ---------------------------------------------------------------- 오늘의 의뢰

## 날이 바뀌었으면 의뢰를 새로 만든다. 해금된 낚시터의 일반~희귀 물고기 중에서 고른다.
func ensure_requests() -> void:
	if requests_day == day and not requests.is_empty():
		return
	requests_day = day
	requests = []
	var pool: Array = []
	for sid in unlocked_spots:
		var s := FishDatabase.get_spot(sid)
		if s == null:
			continue
		for f in FishDatabase.fish_for_spot(s):
			if f.rarity <= FishData.Rarity.RARE and f not in pool:
				pool.append(f)
	pool.sort_custom(func(a, b): return a.id < b.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(market_seed * 31 + day)
	var tries := 0
	while requests.size() < mini(REQUEST_COUNT, pool.size()) and tries < 50:
		tries += 1
		var f: FishData = pool[rng.randi() % pool.size()]
		if requests.any(func(r): return r.fish_id == f.id):
			continue
		var ratio := rng.randf_range(0.25, 0.7)
		var min_len := snappedf(lerpf(f.min_length, f.max_length, ratio), 1.0)
		var reward := roundi(f.base_price * (0.6 + 0.8 * ratio) * 2.5) + 50 * (f.rarity + 1)
		requests.append({"fish_id": f.id, "min_length": min_len, "reward": reward, "done": false})
	requests_changed.emit()


## 의뢰에 낼 수 있는 가방 속 물고기 (조건을 넘는 것 중 가장 짧은 것 = 가장 덜 아까운 것).
## 상점에서 산 물고기, 생미끼로 장착한 물고기는 제외.
func request_candidate(req: Dictionary) -> Dictionary:
	var best := {}
	var live_uid := live_bait_uid()
	for e in inventory:
		if e.fish_id != req.fish_id or e.length < req.min_length:
			continue
		if int(e.uid) == live_uid or e.get("bought", false):
			continue
		if best.is_empty() or e.length < best.length:
			best = e
	return best


func fulfill_request(index: int) -> bool:
	if index < 0 or index >= requests.size():
		return false
	var req: Dictionary = requests[index]
	if req.done:
		return false
	var e := request_candidate(req)
	if e.is_empty():
		return false
	remove_fish(int(e.uid))
	req.done = true
	add_money(int(req.reward))
	toast.emit("의뢰 완료! %s 납품 +%s원" % [FishDatabase.get_fish(req.fish_id).display_name, format_money(int(req.reward))])
	requests_changed.emit()
	SaveManager.save_game()
	return true


func open_requests() -> int:
	return requests.filter(func(r): return not r.done).size()


# ---------------------------------------------------------------- 낚시터

func get_spot() -> SpotData:
	return FishDatabase.get_spot(current_spot)


func travel(spot_id: String) -> void:
	if spot_id in unlocked_spots:
		current_spot = spot_id
		spot_changed.emit(get_spot())
		SaveManager.save_game()


# ---------------------------------------------------------------- 저장

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "money": money, "inventory": inventory, "bag_capacity": bag_capacity,
		"owned_rods": owned_rods, "equipped_rod": equipped_rod, "baits": baits,
		"equipped_bait": equipped_bait, "codex": codex, "codex_rewards_claimed": codex_rewards_claimed,
		"unlocked_spots": unlocked_spots, "current_spot": current_spot, "day": day, "hour": hour,
		"weather": weather, "next_uid": next_uid, "total_caught": total_caught,
		"volume": Sfx.volume, "market_seed": market_seed, "best_streak": best_streak,
		"requests": requests, "requests_day": requests_day,
		"trophy_master_claimed": trophy_master_claimed,
	}


func from_dict(d: Dictionary) -> void:
	money = int(d.get("money", START_MONEY))
	day = int(d.get("day", 1))
	inventory = d.get("inventory", [])
	for e in inventory:
		e.uid = int(e.uid)
		# v1 세이브에는 잡은 날짜가 없다 → 오늘 잡은 것으로 취급 (불이익 없음)
		e.day = int(e.get("day", day))
	bag_capacity = int(d.get("bag_capacity", START_BAG))
	owned_rods = d.get("owned_rods", ["bamboo"])
	equipped_rod = d.get("equipped_rod", "bamboo")
	baits = {}
	var b: Dictionary = d.get("baits", {})
	for k in b:
		baits[k] = int(b[k])
	equipped_bait = d.get("equipped_bait", "")
	codex = d.get("codex", {})
	for k in codex:
		codex[k].count = int(codex[k].count)
	codex_rewards_claimed = []
	for i in d.get("codex_rewards_claimed", []):
		codex_rewards_claimed.append(int(i))
	unlocked_spots = d.get("unlocked_spots", ["lake"])
	current_spot = d.get("current_spot", "lake")
	hour = float(d.get("hour", 7.0))
	weather = d.get("weather", "clear")
	next_uid = int(d.get("next_uid", 1))
	total_caught = int(d.get("total_caught", 0))
	Sfx.volume = float(d.get("volume", Sfx.volume))
	market_seed = int(d.get("market_seed", 0))
	if market_seed == 0:
		market_seed = _new_seed()
	best_streak = int(d.get("best_streak", 0))
	streak = 0
	requests = d.get("requests", [])
	for r in requests:
		r.reward = int(r.reward)
	requests_day = int(d.get("requests_day", 0))
	trophy_master_claimed = bool(d.get("trophy_master_claimed", false))
	# 데이터에서 사라진 항목 정리
	if FishDatabase.get_rod(equipped_rod) == null:
		equipped_rod = "bamboo"
	if FishDatabase.get_spot(current_spot) == null:
		current_spot = "lake"
	inventory = inventory.filter(func(e): return FishDatabase.get_fish(e.fish_id) != null)
	requests = requests.filter(func(r): return FishDatabase.get_fish(r.fish_id) != null)
	_was_night = is_night()
	ensure_requests()


func reset() -> void:
	from_dict({"market_seed": _new_seed()})
	weather = "clear"
	Economy.reroll(day)
	money_changed.emit(money)
	inventory_changed.emit()
	rod_changed.emit(get_rod())
	bait_changed.emit()
	spot_changed.emit(get_spot())
	streak_changed.emit(streak)
