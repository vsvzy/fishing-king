extends Node
## 플레이어 진행 상황 전체(돈, 가방, 낚싯대, 미끼, 도감, 시간/날씨).

signal money_changed(amount: int)
signal inventory_changed
signal rod_changed(rod: RodData)
signal bait_changed
signal codex_changed(fish_id: String)
signal spot_changed(spot: SpotData)
signal day_changed(day: int)
signal toast(text: String)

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

var money: int = START_MONEY
var inventory: Array = []          # [{uid, fish_id, length, weight, size_ratio, trophy, bought}]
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

## UI 창이 열려 있으면 플레이어 조작을 막는다
var ui_open: bool = false


func _ready() -> void:
	_setup_input()


func _process(delta: float) -> void:
	hour += delta / SECONDS_PER_HOUR
	if hour >= 24.0:
		hour -= 24.0
		_new_day()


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


# ---------------------------------------------------------------- 시간/날씨

func _new_day() -> void:
	day += 1
	weather = "rain" if randf() < 0.25 else "clear"
	Economy.reroll(day)
	day_changed.emit(day)
	toast.emit("%d일차 아침이 밝았다. 오늘 날씨: %s" % [day, "비" if weather == "rain" else "맑음"])
	SaveManager.save_game()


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
		var e := get_entry(int(equipped_bait.substr(5)))
		if e.is_empty():
			return "지렁이 (기본)"
		return "생미끼: %s" % FishDatabase.get_fish(e.fish_id).display_name
	var b := FishDatabase.get_bait(equipped_bait)
	return "%s ×%d" % [b.display_name, baits.get(equipped_bait, 0)] if b else "지렁이 (기본)"


## 현재 미끼가 주는 보너스 {luck, power, bite}
func bait_bonus() -> Dictionary:
	var bonus := {"luck": 0.0, "power": 0.0, "bite": 0.0}
	if equipped_bait.begins_with("live:"):
		var e := get_entry(int(equipped_bait.substr(5)))
		if not e.is_empty():
			var f := FishDatabase.get_fish(e.fish_id)
			# 생미끼: 대물 확률 크게 ↑ (살아있는 물고기를 쫓는 포식자)
			bonus.power = 0.6 + 0.15 * f.rarity
			bonus.luck = 0.15
			bonus.bite = 0.15
	elif equipped_bait != "":
		var b := FishDatabase.get_bait(equipped_bait)
		if b and baits.get(equipped_bait, 0) > 0:
			bonus.luck = b.luck_bonus + (b.night_luck_bonus if is_night() else 0.0)
			bonus.power = b.power_bonus
			bonus.bite = b.bite_bonus
	return bonus


## 물고기를 걸었을 때 미끼 1개 소모
func consume_bait() -> void:
	if equipped_bait == "":
		return
	if equipped_bait.begins_with("live:"):
		var uid := int(equipped_bait.substr(5))
		equipped_bait = ""
		remove_fish(uid)
	else:
		var left: int = baits.get(equipped_bait, 0) - 1
		baits[equipped_bait] = maxi(left, 0)
		if left <= 0:
			toast.emit("미끼를 다 썼어요. 기본 지렁이로 바뀝니다.")
			equipped_bait = ""
	bait_changed.emit()


# ---------------------------------------------------------------- 도감

## 잡은 물고기를 도감에 기록. {is_new, is_record}
func register_catch(catch_info: Dictionary) -> Dictionary:
	var id: String = catch_info.fish_id
	var is_new := not codex.has(id)
	var rec: Dictionary = codex.get(id, {"count": 0, "max_length": 0.0, "max_weight": 0.0, "trophy": false})
	var is_record: bool = not is_new and catch_info.length > rec.max_length
	rec.count += 1
	rec.max_length = maxf(rec.max_length, catch_info.length)
	rec.max_weight = maxf(rec.max_weight, catch_info.weight)
	rec.trophy = rec.trophy or catch_info.trophy
	codex[id] = rec
	total_caught += 1
	codex_changed.emit(id)
	if is_new:
		_check_codex_rewards()
	return {"is_new": is_new, "is_record": is_record}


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
			toast.emit(msg)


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
		"version": 1, "money": money, "inventory": inventory, "bag_capacity": bag_capacity,
		"owned_rods": owned_rods, "equipped_rod": equipped_rod, "baits": baits,
		"equipped_bait": equipped_bait, "codex": codex, "codex_rewards_claimed": codex_rewards_claimed,
		"unlocked_spots": unlocked_spots, "current_spot": current_spot, "day": day, "hour": hour,
		"weather": weather, "next_uid": next_uid, "total_caught": total_caught,
		"volume": Sfx.volume,
	}


func from_dict(d: Dictionary) -> void:
	money = int(d.get("money", START_MONEY))
	inventory = d.get("inventory", [])
	for e in inventory:
		e.uid = int(e.uid)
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
	day = int(d.get("day", 1))
	hour = float(d.get("hour", 7.0))
	weather = d.get("weather", "clear")
	next_uid = int(d.get("next_uid", 1))
	total_caught = int(d.get("total_caught", 0))
	Sfx.volume = float(d.get("volume", Sfx.volume))
	# 데이터에서 사라진 항목 정리
	if FishDatabase.get_rod(equipped_rod) == null:
		equipped_rod = "bamboo"
	if FishDatabase.get_spot(current_spot) == null:
		current_spot = "lake"
	inventory = inventory.filter(func(e): return FishDatabase.get_fish(e.fish_id) != null)


func reset() -> void:
	from_dict({})
	weather = "clear"
	Economy.reroll(day)
	money_changed.emit(money)
	inventory_changed.emit()
	rod_changed.emit(get_rod())
	bait_changed.emit()
	spot_changed.emit(get_spot())
