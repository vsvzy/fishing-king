extends Node
## 물고기 시세와 사고팔기 가격 계산.

signal market_changed

const TROPHY_MULT := 3.0
const BUY_MULT := 1.6
const BAG_UPGRADE_BASE := 500
const MARKET_SEED := 48271

var market: Dictionary = {}   # fish_id -> 시세 배율 (0.7 ~ 1.3)


func _ready() -> void:
	# GameState 로드 전이므로 1일차 기준. 로드 후 SaveManager 가 다시 계산한다.
	reroll(1)


## 날짜 + 세이브별 시드로 결정되는 시세 (저장 불필요: 같은 세이브·같은 날이면 같은 시세)
func reroll(day: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(day * 7919 + MARKET_SEED + GameState.market_seed * 104729)
	market.clear()
	var ids := FishDatabase.fish.keys()
	ids.sort()
	for id in ids:
		market[id] = snappedf(rng.randf_range(0.7, 1.3), 0.01)
	market_changed.emit()


func market_mult(fish_id: String) -> float:
	return market.get(fish_id, 1.0)


func sell_price(entry: Dictionary) -> int:
	var f := FishDatabase.get_fish(entry.fish_id)
	if f == null:
		return 0
	var size_mult := 0.6 + 0.8 * float(entry.size_ratio)
	var price := f.base_price * size_mult * market_mult(f.id)
	if entry.trophy:
		price *= TROPHY_MULT
	price *= GameState.freshness(entry)
	return maxi(1, roundi(price))


func buy_price(fish: FishData) -> int:
	return maxi(1, roundi(fish.base_price * BUY_MULT * market_mult(fish.id)))


func bag_upgrade_price() -> int:
	var level := (GameState.bag_capacity - GameState.START_BAG) / GameState.BAG_UPGRADE_SIZE
	return BAG_UPGRADE_BASE * int(pow(2, level))


## 시세가 높은 순 상위 n종
func top_fish(n: int = 3) -> Array:
	var ids := market.keys()
	ids.sort_custom(func(a, b): return market[a] > market[b])
	return ids.slice(0, n)


func sell(uid: int) -> int:
	var e := GameState.get_entry(uid)
	if e.is_empty():
		return 0
	var p := sell_price(e)
	GameState.remove_fish(uid)
	GameState.add_money(p)
	return p


## 가방이 꽉 찼을 때: 방금 잡은 물고기를 가방에 넣지 않고 그 자리에서 판다
func sell_catch_direct(catch_info: Dictionary) -> int:
	var p := sell_price(catch_info)
	GameState.add_money(p)
	SaveManager.save_game()
	return p


## 가방이 꽉 찼을 때: 가장 싼 물고기를 팔고 방금 잡은 물고기를 넣는다. 판 값 (실패 시 -1)
func swap_cheapest(catch_info: Dictionary) -> int:
	var old := GameState.cheapest_swappable()
	if old.is_empty():
		return -1
	var p := sell(int(old.uid))
	GameState.add_fish(catch_info)
	SaveManager.save_game()
	return p


## 대물을 제외한 모든 물고기 판매 (생미끼로 장착한 물고기도 제외)
func sell_all_non_trophy() -> int:
	var total := 0
	var live_uid := GameState.live_bait_uid()
	for e in GameState.inventory.duplicate():
		if not e.trophy and int(e.uid) != live_uid:
			total += sell(int(e.uid))
	if total > 0:
		SaveManager.save_game()
	return total


func buy_fish(fish: FishData) -> bool:
	if GameState.bag_full():
		GameState.toast.emit("가방이 가득 찼어요!")
		return false
	if not GameState.spend(buy_price(fish)):
		return false
	# 상점 물고기는 작은 개체(크기 비율 0.3)로 들어온다 → 되팔면 손해
	var length := lerpf(fish.min_length, fish.max_length, 0.3)
	GameState.add_fish({
		"fish_id": fish.id, "length": length, "weight": fish.weight_for_length(length),
		"size_ratio": 0.3, "trophy": false,
	}, true)
	SaveManager.save_game()
	return true


func buy_rod(rod: RodData) -> bool:
	if rod.id in GameState.owned_rods or rod.price < 0:
		return false
	if not GameState.spend(rod.price):
		return false
	GameState.give_rod(rod.id)
	GameState.equip_rod(rod.id)
	GameState.toast.emit("%s 구매 완료! 바로 장착했어요." % rod.display_name)
	SaveManager.save_game()
	return true


func buy_bait(bait: BaitData) -> bool:
	if not GameState.spend(bait.price):
		return false
	GameState.baits[bait.id] = GameState.baits.get(bait.id, 0) + bait.pack_size
	if GameState.equipped_bait == "":
		GameState.equip_bait(bait.id)
	GameState.bait_changed.emit()
	SaveManager.save_game()
	return true


func buy_bag_upgrade() -> bool:
	if GameState.bag_capacity >= GameState.MAX_BAG:
		return false
	if not GameState.spend(bag_upgrade_price()):
		return false
	GameState.bag_capacity += GameState.BAG_UPGRADE_SIZE
	GameState.inventory_changed.emit()
	SaveManager.save_game()
	return true


func unlock_spot(spot: SpotData) -> bool:
	if spot.id in GameState.unlocked_spots:
		return false
	if not GameState.spend(spot.unlock_price):
		return false
	GameState.unlocked_spots.append(spot.id)
	GameState.toast.emit("%s 해금!" % spot.display_name)
	SaveManager.save_game()
	return true
