class_name CodexPanel
extends BasePanel
## 물고기 도감: 미발견은 ???, 발견하면 기록(최대 길이/무게, 횟수, 대물 배지)을 보여준다.

var _summary: Label
var _grid: GridContainer
var _detail_title: Label
var _detail: Label
var _rewards: Label
var _selected := ""


func _init() -> void:
	super("물고기 도감", Vector2(1000, 600))
	_summary = UIKit.label("", 17, UIKit.GOLD)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size.x = 900
	body.add_child(_summary)
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(hb)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(600, 0)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(_grid)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", UIKit.box(UIKit.BG_LIGHT, 8, 14))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(right)
	var rv := VBoxContainer.new()
	right.add_child(rv)
	_detail_title = UIKit.label("", 24)
	rv.add_child(_detail_title)
	_detail = UIKit.label("", 16)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size.x = 300
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_detail)
	_rewards = UIKit.label("", 14, UIKit.MUTED)
	_rewards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rewards.custom_minimum_size.x = 300
	rv.add_child(_rewards)
	GameState.codex_changed.connect(_on_codex_changed)


func _on_codex_changed(_id: String) -> void:
	if visible:
		refresh()


func refresh() -> void:
	var total := FishDatabase.fish.size()
	var parts := PackedStringArray()
	for s in FishDatabase.spots_sorted():
		var found := 0
		for id in s.fish_ids:
			if GameState.codex.has(id):
				found += 1
		parts.append("%s %d/%d" % [s.display_name, found, s.fish_ids.size()])
	_summary.text = "수집률 %d / %d (%d%%)  ·  대물 %d / %d   ·   %s" % [GameState.codex.size(), total,
		int(GameState.codex_ratio() * 100), GameState.trophy_count(), total, "  ".join(parts)]

	var rw := PackedStringArray()
	for i in GameState.CODEX_REWARDS.size():
		var r: Array = GameState.CODEX_REWARDS[i]
		var txt := "%d%%: %s" % [int(r[0] * 100), UIKit.money(r[1])]
		if r[2] != "":
			txt += " + " + FishDatabase.get_rod(r[2]).display_name
		rw.append(("✔ " if i in GameState.codex_rewards_claimed else "· ") + txt)
	rw.append(("✔ " if GameState.trophy_master_claimed else "· ") + "모든 어종 대물 (%d/%d): %s" % [
		GameState.trophy_count(), total, UIKit.money(GameState.TROPHY_MASTER_REWARD)])
	_rewards.text = "수집 보상\n" + "\n".join(rw) + "\n\n총 %d마리 낚음 · 최고 연속 %d마리" % [GameState.total_caught, GameState.best_streak]

	UIKit.clear(_grid)
	for f in FishDatabase.fish_sorted():
		_grid.add_child(_card(f))
	if _selected == "" and not FishDatabase.fish.is_empty():
		_selected = FishDatabase.fish_sorted()[0].id
	_show_detail(_selected)


func _card(f: FishData) -> Button:
	var found := GameState.codex.has(f.id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(140, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	if found:
		var rec: Dictionary = GameState.codex[f.id]
		b.text = f.display_name + ("\n★대물" if rec.trophy else "\n" + f.rarity_name())
		var st := UIKit.box(f.color.darkened(0.55), 6, 6)
		st.border_color = f.rarity_color()
		st.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_color_override("font_color", f.rarity_color().lightened(0.3))
	else:
		b.text = "???\n" + f.rarity_name()
		b.add_theme_color_override("font_color", Color(0.45, 0.47, 0.5))
	b.pressed.connect(_show_detail.bind(f.id))
	return b


func _show_detail(id: String) -> void:
	_selected = id
	var f := FishDatabase.get_fish(id)
	if f == null:
		return
	var where := ", ".join(FishDatabase.spot_names_for_fish(id))
	var hint := "출현: %s · %s%s" % [where, FishData.TIME_NAMES[f.time_of_day], " · 비 오는 날 활발" if f.rain_bonus > 1.0 else ""]
	if not GameState.codex.has(id):
		_detail_title.text = "???"
		_detail_title.add_theme_color_override("font_color", UIKit.MUTED)
		_detail.text = "아직 잡지 못한 물고기.\n\n등급: %s\n%s\n크기: %d ~ %dcm" % [f.rarity_name(), hint, f.min_length, f.max_length]
		return
	var rec: Dictionary = GameState.codex[id]
	_detail_title.text = f.display_name
	_detail_title.add_theme_color_override("font_color", f.rarity_color())
	_detail.text = "[%s]  기본가 %s\n\n%s\n\n%s\n크기 범위: %d ~ %dcm\n\n잡은 횟수: %d마리\n최대 길이: %.1fcm\n최대 무게: %.2fkg\n대물 달성: %s" % [
		f.rarity_name(), UIKit.money(f.base_price), f.description, hint, f.min_length, f.max_length,
		int(rec.count), rec.max_length, rec.max_weight, "★ 달성!" if rec.trophy else "아직"]
