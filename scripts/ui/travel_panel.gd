class_name TravelPanel
extends BasePanel
## 낚시터 이동 / 해금.

var _list: VBoxContainer


func _init() -> void:
	super("낚시터 이동", Vector2(760, 480))
	var pair := UIKit.scroll_list()
	body.add_child(pair[0])
	_list = pair[1]


func _go(spot_id: String) -> void:
	close()
	GameState.travel(spot_id)


func _unlock(s: SpotData) -> void:
	if Economy.unlock_spot(s):
		refresh()


func refresh() -> void:
	UIKit.clear(_list)
	for s in FishDatabase.spots_sorted():
		var unlocked: bool = s.id in GameState.unlocked_spots
		var here: bool = s.id == GameState.current_spot
		var b: Button
		if here:
			b = UIKit.button("현재 위치", func(): pass, 170)
			b.disabled = true
		elif unlocked:
			b = UIKit.button("이동", _go.bind(s.id), 170)
		else:
			b = UIKit.button("해금 %s" % UIKit.money(s.unlock_price), _unlock.bind(s), 170)
			b.disabled = GameState.money < s.unlock_price
		var found := 0
		for id in s.fish_ids:
			if GameState.codex.has(id):
				found += 1
		var sub := "%s\n도감 %d/%d종%s" % [s.description, found, s.fish_ids.size(), " · 항상 밤" if s.always_night else ""]
		_list.add_child(UIKit.row(s.water_color.lightened(0.2), s.display_name, sub, [b]))
