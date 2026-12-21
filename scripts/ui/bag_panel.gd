class_name BagPanel
extends BasePanel
## 가방: 잡은 물고기 / 낚싯대 / 미끼 관리. 물고기를 생미끼로 장착할 수 있다.

var _tabs: TabContainer
var _fish_list: VBoxContainer
var _rod_list: VBoxContainer
var _bait_list: VBoxContainer
var _info: Label


func _init() -> void:
	super("가방")
	_info = UIKit.label("", 16, UIKit.MUTED)
	body.add_child(_info)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_tabs)
	_fish_list = _add_tab("물고기")
	_rod_list = _add_tab("낚싯대")
	_bait_list = _add_tab("미끼")
	GameState.inventory_changed.connect(_refresh_if_open)
	GameState.bait_changed.connect(_refresh_if_open)
	GameState.rod_changed.connect(func(_r): _refresh_if_open())


func _add_tab(tab_name: String) -> VBoxContainer:
	var pair := UIKit.scroll_list()
	pair[0].name = tab_name
	_tabs.add_child(pair[0])
	return pair[1]


func _refresh_if_open() -> void:
	if visible:
		refresh()


func _equip_live(uid: int, fish_name: String) -> void:
	GameState.equip_bait("live:%d" % uid)
	GameState.toast.emit("%s을(를) 생미끼로 장착! 대물 확률이 크게 오릅니다." % fish_name)


func refresh() -> void:
	_info.text = "물고기 %d / %d칸  ·  장착 낚싯대: %s  ·  미끼: %s" % [
		GameState.inventory.size(), GameState.bag_capacity,
		GameState.get_rod().display_name, GameState.bait_label()]

	UIKit.clear(_fish_list)
	if GameState.inventory.is_empty():
		_fish_list.add_child(UIKit.label("아직 잡은 물고기가 없어요. 물 쪽을 보고 좌클릭을 꾹 눌렀다 떼서 던져 보세요!", 16, UIKit.MUTED))
	var live_uid := -1
	if GameState.equipped_bait.begins_with("live:"):
		live_uid = int(GameState.equipped_bait.substr(5))
	var entries := GameState.inventory.duplicate()
	entries.sort_custom(func(a, b): return Economy.sell_price(a) > Economy.sell_price(b))
	for e in entries:
		var f := FishDatabase.get_fish(e.fish_id)
		var title := "%s  [%s]%s%s" % [f.display_name, f.rarity_name(),
			"  ★대물" if e.trophy else "", "  (구매)" if e.bought else ""]
		var sub := "%.1fcm · %.2fkg · %s · 현재 시세로 %s" % [e.length, e.weight, GameState.freshness_text(e), UIKit.money(Economy.sell_price(e))]
		var uid := int(e.uid)
		var btn: Button
		if uid == live_uid:
			btn = UIKit.button("생미끼 해제", func(): GameState.equip_bait(""), 130)
		else:
			btn = UIKit.button("생미끼로 쓰기", _equip_live.bind(uid, f.display_name), 130)
		_fish_list.add_child(UIKit.row(f.rarity_color(), title, sub, [btn]))

	UIKit.clear(_rod_list)
	for rod in FishDatabase.rods_sorted():
		if rod.id not in GameState.owned_rods:
			continue
		var equipped: bool = rod.id == GameState.equipped_rod
		var b := UIKit.button("장착 중" if equipped else "장착", func(): GameState.equip_rod(rod.id), 100)
		b.disabled = equipped
		_rod_list.add_child(UIKit.row(rod.rod_color, "%s  [%s]" % [rod.display_name, rod.tier_name()],
			rod.stat_text() + "\n" + rod.description, [b]))

	UIKit.clear(_bait_list)
	var default_b := UIKit.button("장착 중" if GameState.equipped_bait == "" else "장착", func(): GameState.equip_bait(""), 100)
	default_b.disabled = GameState.equipped_bait == ""
	_bait_list.add_child(UIKit.row(Color(0.6, 0.4, 0.4), "지렁이 (기본, 무한)", "보너스 없음", [default_b]))
	for bait in FishDatabase.baits_sorted():
		var count: int = GameState.baits.get(bait.id, 0)
		if count <= 0:
			continue
		var on: bool = GameState.equipped_bait == bait.id
		var b := UIKit.button("장착 중" if on else "장착", func(): GameState.equip_bait(bait.id), 100)
		b.disabled = on
		_bait_list.add_child(UIKit.row(Color(0.8, 0.7, 0.3), "%s ×%d" % [bait.display_name, count], bait.description, [b]))
	_bait_list.add_child(UIKit.label("팁: 가방의 물고기(특히 상점에서 산 작은 물고기)를 '생미끼로 쓰기' 하면 대물 확률이 크게 오릅니다.", 14, UIKit.MUTED))
