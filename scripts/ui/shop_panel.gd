class_name ShopPanel
extends BasePanel
## 상점: 물고기 판매(시세 반영) / 물고기 구매(생미끼) / 낚싯대 / 미끼 / 가방 확장.

var _tabs: TabContainer
var _sell_list: VBoxContainer
var _request_list: VBoxContainer
var _buy_fish_list: VBoxContainer
var _rod_list: VBoxContainer
var _bait_list: VBoxContainer
var _etc_list: VBoxContainer
var _header: Label
var _market: Label


func _init() -> void:
	super("상점", Vector2(960, 600))
	_header = UIKit.label("", 18, UIKit.GOLD)
	body.add_child(_header)
	_market = UIKit.label("", 15, UIKit.MUTED)
	_market.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_market.custom_minimum_size.x = 900
	body.add_child(_market)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_tabs)
	_sell_list = _add_tab("물고기 판매")
	_request_list = _add_tab("오늘의 의뢰")
	_buy_fish_list = _add_tab("물고기 구매")
	_rod_list = _add_tab("낚싯대")
	_bait_list = _add_tab("미끼")
	_etc_list = _add_tab("기타")
	GameState.money_changed.connect(func(_m): _refresh_if_open())
	GameState.inventory_changed.connect(_refresh_if_open)
	GameState.requests_changed.connect(_refresh_if_open)


func _add_tab(tab_name: String) -> VBoxContainer:
	var pair := UIKit.scroll_list()
	pair[0].name = tab_name
	_tabs.add_child(pair[0])
	return pair[1]


func _refresh_if_open() -> void:
	if visible:
		refresh()


func refresh() -> void:
	_header.text = "보유 금액: %s   ·   가방 %d / %d" % [UIKit.money(GameState.money), GameState.inventory.size(), GameState.bag_capacity]
	var tops := PackedStringArray()
	for id in Economy.top_fish(3):
		tops.append("%s ×%.2f" % [FishDatabase.get_fish(id).display_name, Economy.market_mult(id)])
	_market.text = "%d일차 오늘의 고가 어종: %s   (시세는 매일 아침 바뀝니다)" % [GameState.day, ", ".join(tops)]
	_refresh_sell()
	_refresh_requests()
	_refresh_buy_fish()
	_refresh_rods()
	_refresh_baits()
	_refresh_etc()


func _refresh_sell() -> void:
	UIKit.clear(_sell_list)
	var total := 0
	for e in GameState.inventory:
		if not e.trophy:
			total += Economy.sell_price(e)
	var all_btn := UIKit.button("대물 제외 전부 판매 (%s)" % UIKit.money(total), _sell_all)
	all_btn.disabled = total == 0
	_sell_list.add_child(all_btn)
	if GameState.inventory.is_empty():
		_sell_list.add_child(UIKit.label("팔 물고기가 없어요.", 16, UIKit.MUTED))
	var entries := GameState.inventory.duplicate()
	entries.sort_custom(func(a, b): return Economy.sell_price(a) > Economy.sell_price(b))
	for e in entries:
		var f := FishDatabase.get_fish(e.fish_id)
		var m := Economy.market_mult(f.id)
		var trend := "▲" if m > 1.05 else ("▼" if m < 0.95 else "-")
		var price := Economy.sell_price(e)
		var b := UIKit.button("판매 %s" % UIKit.money(price), _sell_one.bind(int(e.uid)), 170)
		var fresh := GameState.freshness(e)
		_sell_list.add_child(UIKit.row(f.rarity_color(),
			"%s  [%s]%s" % [f.display_name, f.rarity_name(), "  ★대물 (×3)" if e.trophy else ""],
			"%.1fcm · %.2fkg · 시세 %s ×%.2f · %s%s" % [e.length, e.weight, trend, m, GameState.freshness_text(e),
				"  (빨리 파세요!)" if fresh < 0.75 else ""], [b]))


func _sell_all() -> void:
	var got := Economy.sell_all_non_trophy()
	if got > 0:
		GameState.toast.emit("판매 완료! +%s" % UIKit.money(got))


func _sell_one(uid: int) -> void:
	var got := Economy.sell(uid)
	GameState.toast.emit("+%s" % UIKit.money(got))
	SaveManager.save_game()


func _refresh_requests() -> void:
	UIKit.clear(_request_list)
	var intro := UIKit.label("마을 사람들의 주문이에요. 조건 이상인 물고기를 가져오면 시세보다 훨씬 후하게 쳐 줘요. (매일 아침 새로 들어와요 · 산 물고기는 안 받아요)", 15, UIKit.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = 860
	_request_list.add_child(intro)
	if GameState.requests.is_empty():
		_request_list.add_child(UIKit.label("오늘은 의뢰가 없어요.", 16, UIKit.MUTED))
	for i in GameState.requests.size():
		var r: Dictionary = GameState.requests[i]
		var f := FishDatabase.get_fish(r.fish_id)
		var cand := GameState.request_candidate(r)
		var b: Button
		if r.done:
			b = UIKit.button("완료 ✔", func(): pass, 170)
			b.disabled = true
		else:
			b = UIKit.button("납품 +%s" % UIKit.money(int(r.reward)), GameState.fulfill_request.bind(i), 170)
			b.disabled = cand.is_empty()
		var where := ", ".join(FishDatabase.spot_names_for_fish(f.id))
		var sub := "%.0fcm 이상 · 보상 %s · 출현: %s · %s" % [r.min_length, UIKit.money(int(r.reward)), where, FishData.TIME_NAMES[f.time_of_day]]
		if not r.done:
			sub += "\n" + ("가방에 있어요: %.1fcm" % cand.length if not cand.is_empty() else "아직 조건에 맞는 물고기가 없어요.")
		_request_list.add_child(UIKit.row(f.rarity_color(), "%s 주문%s" % [f.display_name, "  (완료)" if r.done else ""], sub, [b]))


func _refresh_buy_fish() -> void:
	UIKit.clear(_buy_fish_list)
	_buy_fish_list.add_child(UIKit.label("작은 물고기를 사서 가방에서 '생미끼로 쓰기' 하면 대물이 잘 잡혀요. (구매한 물고기는 도감에 등록되지 않아요)", 15, UIKit.MUTED))
	for f in FishDatabase.fish_sorted():
		if not f.buyable:
			continue
		var price := Economy.buy_price(f)
		var b := UIKit.button("구매 %s" % UIKit.money(price), func(): Economy.buy_fish(f), 170)
		b.disabled = GameState.money < price or GameState.bag_full()
		_buy_fish_list.add_child(UIKit.row(f.rarity_color(), f.display_name, f.description, [b]))


func _refresh_rods() -> void:
	UIKit.clear(_rod_list)
	var cur := GameState.get_rod()
	for rod in FishDatabase.rods_sorted():
		var owned: bool = rod.id in GameState.owned_rods
		var b: Button
		if owned:
			b = UIKit.button("보유 중", func(): pass, 170)
			b.disabled = true
		elif rod.price < 0:
			b = UIKit.button("도감 보상 전용", func(): pass, 170)
			b.disabled = true
		else:
			b = UIKit.button("구매 %s" % UIKit.money(rod.price), func(): Economy.buy_rod(rod), 170)
			b.disabled = GameState.money < rod.price
		var compare := ""
		var title := "%s  [%s]" % [rod.display_name, rod.tier_name()]
		if rod.skin_of != "":
			var base := FishDatabase.get_rod(rod.skin_of)
			title += "  · 외형 스킨"
			if base:
				compare = "\n%s와 성능이 똑같아요. 외형만 다릅니다." % base.display_name
		elif not owned and cur:
			compare = "\n현재 대비: 행운 %+.2f / 파워 %+.2f / 줄강도 %+.2f" % [rod.luck - cur.luck, rod.power - cur.power, rod.line_strength - cur.line_strength]
		_rod_list.add_child(UIKit.row(rod.rod_color, title,
			rod.stat_text() + "\n" + rod.description + compare, [b]))


func _refresh_baits() -> void:
	UIKit.clear(_bait_list)
	for bait in FishDatabase.baits_sorted():
		var have: int = GameState.baits.get(bait.id, 0)
		var b := UIKit.button("%d개 %s" % [bait.pack_size, UIKit.money(bait.price)], func(): Economy.buy_bait(bait), 170)
		b.disabled = GameState.money < bait.price
		_bait_list.add_child(UIKit.row(Color(0.8, 0.7, 0.3), "%s  (보유 %d)" % [bait.display_name, have], bait.description, [b]))


func _refresh_etc() -> void:
	UIKit.clear(_etc_list)
	if GameState.bag_capacity < GameState.MAX_BAG:
		var p := Economy.bag_upgrade_price()
		var b := UIKit.button("확장 %s" % UIKit.money(p), func(): Economy.buy_bag_upgrade(), 170)
		b.disabled = GameState.money < p
		_etc_list.add_child(UIKit.row(Color(0.5, 0.35, 0.2), "가방 확장 (+%d칸)" % GameState.BAG_UPGRADE_SIZE,
			"현재 %d칸 / 최대 %d칸" % [GameState.bag_capacity, GameState.MAX_BAG], [b]))
	else:
		_etc_list.add_child(UIKit.label("가방이 최대 크기예요.", 16, UIKit.MUTED))
	_etc_list.add_child(UIKit.label("새 낚시터는 '낚시터 이동' 표지판에서 해금할 수 있어요.", 15, UIKit.MUTED))
