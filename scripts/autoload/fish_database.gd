extends Node
## data/ 폴더의 모든 리소스를 읽어 id로 조회할 수 있게 해 주는 DB.
## 새 물고기/낚싯대를 추가하려면 해당 폴더에 .tres 를 넣기만 하면 된다.

var fish: Dictionary = {}    # id -> FishData
var rods: Dictionary = {}    # id -> RodData
var spots: Dictionary = {}   # id -> SpotData
var baits: Dictionary = {}   # id -> BaitData


func _ready() -> void:
	_load_dir("res://data/fish", fish)
	_load_dir("res://data/rods", rods)
	_load_dir("res://data/spots", spots)
	_load_dir("res://data/baits", baits)
	print("데이터 로드: 물고기 %d, 낚싯대 %d, 낚시터 %d, 미끼 %d" % [fish.size(), rods.size(), spots.size(), baits.size()])
	if fish.is_empty() or spots.is_empty():
		push_error("게임 데이터를 찾지 못했습니다 (data/ 폴더)")


func _load_dir(path: String, target: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(path):
		push_warning("데이터 폴더 없음: " + path)
		return
	for file_name in ResourceLoader.list_directory(path):
		if not (file_name.ends_with(".tres") or file_name.ends_with(".res")):
			continue
		var res := load(path.path_join(file_name))
		if res != null and "id" in res and res.id != "":
			target[res.id] = res


func get_fish(id: String) -> FishData:
	return fish.get(id)


func get_rod(id: String) -> RodData:
	return rods.get(id)


func get_spot(id: String) -> SpotData:
	return spots.get(id)


func get_bait(id: String) -> BaitData:
	return baits.get(id)


## 등급 → 이름 순으로 정렬된 물고기 목록
func fish_sorted() -> Array:
	var arr := fish.values()
	arr.sort_custom(func(a, b):
		if a.rarity != b.rarity:
			return a.rarity < b.rarity
		return a.base_price < b.base_price)
	return arr


func rods_sorted() -> Array:
	var arr := rods.values()
	arr.sort_custom(func(a, b):
		if a.tier != b.tier:
			return a.tier < b.tier
		return a.price < b.price)
	return arr


func spots_sorted() -> Array:
	var arr := spots.values()
	arr.sort_custom(func(a, b): return a.sort_order < b.sort_order)
	return arr


func baits_sorted() -> Array:
	var arr := baits.values()
	arr.sort_custom(func(a, b): return a.price < b.price)
	return arr


## 낚시터에 사는 FishData 목록
func fish_for_spot(spot: SpotData) -> Array:
	var arr: Array = []
	for id in spot.fish_ids:
		var f := get_fish(id)
		if f:
			arr.append(f)
	return arr


## 해당 물고기가 사는 낚시터 이름 목록
func spot_names_for_fish(fish_id: String) -> PackedStringArray:
	var names := PackedStringArray()
	for s in spots_sorted():
		if fish_id in s.fish_ids:
			names.append(s.display_name)
	return names
