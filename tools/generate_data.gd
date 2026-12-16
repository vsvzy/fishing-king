extends SceneTree
## 초기 콘텐츠(.tres) 생성 도구. 한 번 실행하면 data/ 폴더에 리소스가 만들어진다.
## 주의: 다시 실행하면 에디터에서 수정한 .tres 를 덮어쓴다.
## 실행: Godot_console.exe --headless --path . --script res://tools/generate_data.gd

const FishDataScript = preload("res://scripts/data/fish_data.gd")
const RodDataScript = preload("res://scripts/data/rod_data.gd")
const SpotDataScript = preload("res://scripts/data/spot_data.gd")
const BaitDataScript = preload("res://scripts/data/bait_data.gd")

# rarity: 0 일반 1 고급 2 희귀 3 전설 4 신화 / time: 0 언제나 1 낮 2 밤 / pattern: 0 차분 1 돌진 2 지그재그
# [id, 이름, 등급, 최소cm, 최대cm, 무게계수, 가격, 시간, 비보너스, 힘, 지구력, 패턴, 색, 구매가능, 설명]
const FISH := [
	["piramy", "피라미", 0, 8, 15, 9, 8, 0, 1.0, 0.05, 0.1, 2, Color(0.75, 0.8, 0.85), true, "맑은 물에 사는 작고 날쌘 물고기. 생미끼로 인기가 많다."],
	["crucian", "붕어", 0, 15, 40, 14, 25, 0, 1.0, 0.15, 0.3, 0, Color(0.6, 0.5, 0.3), false, "어디서나 만날 수 있는 친숙한 민물고기."],
	["bluegill", "블루길", 0, 10, 25, 18, 18, 1, 1.0, 0.12, 0.25, 2, Color(0.3, 0.45, 0.5), false, "낮에 떼 지어 다니는 납작한 물고기."],
	["carp", "잉어", 1, 40, 100, 12, 90, 0, 1.0, 0.45, 0.6, 0, Color(0.7, 0.55, 0.25), false, "힘이 좋아 손맛이 묵직하다."],
	["bass", "배스", 1, 25, 60, 13, 110, 1, 1.5, 0.5, 0.45, 1, Color(0.35, 0.5, 0.25), false, "공격적인 포식자. 비 오는 날 활발하다."],
	["snakehead", "가물치", 2, 50, 100, 10, 350, 0, 1.5, 0.7, 0.6, 1, Color(0.3, 0.32, 0.2), false, "물풀 사이에 숨어 있다가 폭발적으로 돌진한다."],
	["catfish", "메기", 2, 40, 120, 11, 300, 2, 2.0, 0.6, 0.7, 0, Color(0.25, 0.22, 0.2), false, "밤에 바닥을 훑고 다니는 수염 달린 물고기."],
	["golden_carp", "황금잉어", 3, 60, 120, 12, 2500, 0, 1.0, 0.6, 0.7, 2, Color(1.0, 0.8, 0.2), false, "호수의 전설. 비늘이 햇빛에 금빛으로 빛난다."],
	["minnow", "버들치", 0, 6, 14, 9, 10, 0, 1.0, 0.06, 0.1, 2, Color(0.6, 0.55, 0.4), true, "계곡 상류에 사는 작은 물고기."],
	["dark_chub", "갈겨니", 0, 10, 20, 10, 15, 0, 1.0, 0.1, 0.2, 2, Color(0.5, 0.6, 0.55), false, "여울에서 재빠르게 헤엄친다."],
	["kkeokji", "꺽지", 1, 12, 25, 16, 70, 1, 1.0, 0.35, 0.35, 1, Color(0.4, 0.35, 0.3), false, "바위틈에 숨어 사는 토종 물고기."],
	["trout", "송어", 1, 30, 70, 11, 150, 1, 1.0, 0.45, 0.5, 2, Color(0.7, 0.55, 0.6), false, "차가운 계곡물을 좋아한다. 몸에 무지갯빛 띠가 있다."],
	["mandarin", "쏘가리", 2, 25, 60, 13, 450, 0, 1.3, 0.6, 0.55, 1, Color(0.75, 0.65, 0.35), false, "표범 무늬의 강의 제왕."],
	["salmon", "연어", 2, 60, 110, 10, 600, 0, 1.3, 0.7, 0.8, 1, Color(0.85, 0.45, 0.4), false, "바다와 강을 오가는 힘센 물고기."],
	["sturgeon", "철갑상어", 3, 100, 300, 6, 4000, 2, 1.0, 0.85, 0.9, 0, Color(0.4, 0.42, 0.45), false, "공룡 시대부터 살아온 거대한 물고기."],
	["jack", "전갱이", 0, 15, 35, 10, 20, 0, 1.0, 0.15, 0.3, 2, Color(0.6, 0.7, 0.7), true, "부두에서 흔히 잡힌다. 대형 어종의 생미끼로 좋다."],
	["mackerel", "고등어", 0, 25, 45, 9, 35, 0, 1.0, 0.25, 0.35, 2, Color(0.25, 0.45, 0.55), false, "등에 물결무늬가 있는 등푸른 생선."],
	["rockfish", "우럭", 1, 20, 50, 16, 120, 2, 1.0, 0.4, 0.4, 0, Color(0.35, 0.3, 0.28), false, "밤이 되면 바위 근처로 먹이를 찾아 나온다."],
	["flounder", "광어", 1, 30, 80, 12, 200, 1, 1.0, 0.4, 0.45, 0, Color(0.55, 0.45, 0.35), false, "모래 바닥에 납작하게 숨어 있다."],
	["red_snapper", "참돔", 2, 40, 100, 13, 700, 0, 1.0, 0.65, 0.6, 1, Color(0.9, 0.4, 0.45), false, "바다의 여왕이라 불리는 붉은 물고기."],
	["yellowtail", "방어", 2, 60, 120, 11, 800, 0, 1.0, 0.75, 0.7, 1, Color(0.45, 0.55, 0.6), false, "겨울 바다의 별미. 엄청난 힘으로 줄을 끌고 간다."],
	["tuna", "참다랑어", 3, 120, 300, 13, 8000, 1, 1.0, 0.95, 0.95, 1, Color(0.15, 0.2, 0.4), false, "바다의 탄환. 잡는 순간 전설이 된다."],
	["marlin", "청새치", 4, 200, 450, 4, 20000, 1, 1.0, 1.0, 1.0, 2, Color(0.15, 0.3, 0.6), false, "창 같은 주둥이를 가진 바다의 검객. 최고의 꾼만이 낚을 수 있다."],
	["lantern_goby", "등불망둥", 0, 8, 18, 10, 30, 2, 1.0, 0.08, 0.15, 2, Color(0.4, 0.9, 0.6), false, "몸에서 희미한 빛이 나는 작은 망둥어."],
	["eel", "뱀장어", 1, 40, 100, 3, 260, 2, 1.5, 0.5, 0.6, 2, Color(0.3, 0.3, 0.2), false, "미끌미끌해서 놓치기 쉽다."],
	["moon_trout", "달빛송어", 3, 40, 90, 11, 3500, 2, 1.0, 0.7, 0.75, 2, Color(0.75, 0.85, 1.0), false, "보름달이 비치는 밤에만 모습을 드러낸다."],
	["ghost_carp", "유령잉어", 3, 60, 130, 12, 5000, 2, 1.0, 0.75, 0.8, 0, Color(0.85, 0.9, 0.95), false, "투명한 비늘을 가진 신비한 잉어."],
	["coelacanth", "실러캔스", 4, 120, 200, 9, 30000, 2, 1.0, 0.9, 0.95, 0, Color(0.25, 0.3, 0.45), false, "살아있는 화석. 달빛 호수 깊은 곳에 산다는 소문이 있다."],
]

# [id, 이름, 티어, 가격, 행운, 파워, 줄강도, 릴, 입질, 밤보너스, 대색, 장식색, 발광, 설명]
const RODS := [
	["bamboo", "대나무 낚싯대", 0, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Color(0.75, 0.62, 0.35), Color(0.35, 0.25, 0.1), false, "할아버지께 물려받은 낡은 대나무 낚싯대."],
	["carbon", "카본 낚싯대", 1, 800, 0.2, 0.3, 0.3, 0.2, 0.1, 0.0, Color(0.15, 0.15, 0.17), Color(0.8, 0.1, 0.1), false, "가볍고 튼튼한 입문용 카본대."],
	["sakura", "벚꽃 카본 낚싯대", 1, 1200, 0.2, 0.3, 0.3, 0.2, 0.1, 0.0, Color(1.0, 0.75, 0.82), Color(1.0, 1.0, 1.0), false, "카본대와 성능은 같지만 봄 감성이 가득한 스킨."],
	["pro", "프로 낚싯대", 2, 4000, 0.5, 0.6, 0.6, 0.4, 0.25, 0.0, Color(0.1, 0.25, 0.55), Color(0.85, 0.85, 0.9), false, "대회용으로 만들어진 고급 낚싯대."],
	["moonlight", "월광 낚싯대", 3, 9000, 0.6, 0.7, 0.8, 0.5, 0.3, 0.6, Color(0.3, 0.3, 0.6), Color(0.7, 0.85, 1.0), true, "밤에 은은하게 빛난다. 밤낚시에 특화."],
	["golden", "황금 낚싯대", 3, 15000, 0.9, 1.0, 1.0, 0.6, 0.35, 0.0, Color(1.0, 0.8, 0.25), Color(0.6, 0.35, 0.05), true, "순금 장식이 박힌 낚싯대. 대물이 잘 걸린다."],
	["dragon", "전설의 용골 낚싯대", 4, 60000, 1.4, 1.6, 1.6, 0.9, 0.5, 0.2, Color(0.55, 0.08, 0.1), Color(1.0, 0.6, 0.1), true, "용의 뼈로 만들었다는 전설의 낚싯대."],
	["master", "도감 마스터 낚싯대", 5, -1, 1.6, 1.8, 1.8, 1.0, 0.6, 0.3, Color(0.95, 0.95, 1.0), Color(0.4, 0.9, 1.0), true, "모든 물고기를 기록한 자에게만 주어지는 낚싯대."],
]

# [id, 이름, 가격, 개수, 행운, 파워, 입질, 밤행운, 설명]
const BAITS := [
	["paste", "떡밥", 60, 10, 0.25, 0.0, 0.1, 0.0, "향이 진해 다양한 물고기가 모여든다. (행운↑)"],
	["shrimp", "새우 미끼", 90, 10, 0.0, 0.3, 0.05, 0.0, "큰 물고기가 좋아한다. (파워↑)"],
	["glow", "야광 미끼", 300, 5, 0.0, 0.0, 0.2, 0.7, "밤에 빛나서 희귀어를 유혹한다. (밤 행운↑↑)"],
	["golden_lure", "황금 루어", 700, 5, 0.5, 0.35, 0.15, 0.0, "번쩍이는 고급 루어. (행운↑ 파워↑)"],
]

# [id, 이름, 순서, 해금가, 물색, 땅색, 잎색, 항상밤, 흐름, 해변, 어종, 설명]
const SPOTS := [
	["lake", "잔잔한 호수", 0, 0, Color(0.16, 0.36, 0.34), Color(0.32, 0.5, 0.22), Color(0.2, 0.45, 0.2), false, false, false,
		["piramy", "crucian", "bluegill", "carp", "bass", "snakehead", "catfish", "golden_carp"], "초보 낚시꾼의 첫 낚시터. 잔잔하고 평화롭다."],
	["river", "계곡 강", 1, 1500, Color(0.2, 0.45, 0.5), Color(0.36, 0.44, 0.26), Color(0.15, 0.38, 0.18), false, true, false,
		["minnow", "piramy", "dark_chub", "kkeokji", "trout", "mandarin", "salmon", "catfish", "eel", "sturgeon"], "물살이 빠른 계곡. 날쌘 물고기가 많다."],
	["sea", "바다 부두", 2, 6000, Color(0.08, 0.3, 0.5), Color(0.86, 0.79, 0.56), Color(0.25, 0.55, 0.2), false, false, true,
		["jack", "mackerel", "rockfish", "flounder", "red_snapper", "yellowtail", "salmon", "tuna", "marlin"], "거대한 바다 물고기를 노릴 수 있는 부두."],
	["night_lake", "달빛 호수", 3, 25000, Color(0.14, 0.12, 0.33), Color(0.2, 0.24, 0.3), Color(0.15, 0.2, 0.35), true, false, false,
		["lantern_goby", "crucian", "catfish", "snakehead", "eel", "moon_trout", "ghost_carp", "coelacanth"], "영원히 밤인 신비한 호수. 전설의 물고기가 산다."],
]


func _init() -> void:
	for d in ["res://data", "res://data/fish", "res://data/rods", "res://data/spots", "res://data/baits"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))

	for f in FISH:
		var r = FishDataScript.new()
		r.id = f[0]; r.display_name = f[1]; r.rarity = f[2]
		r.min_length = f[3]; r.max_length = f[4]; r.weight_coef = f[5]; r.base_price = f[6]
		r.time_of_day = f[7]; r.rain_bonus = f[8]; r.strength = f[9]; r.stamina = f[10]
		r.pattern = f[11]; r.color = f[12]; r.buyable = f[13]; r.description = f[14]
		_save(r, "res://data/fish/%s.tres" % r.id)

	for f in RODS:
		var r = RodDataScript.new()
		r.id = f[0]; r.display_name = f[1]; r.tier = f[2]; r.price = f[3]
		r.luck = f[4]; r.power = f[5]; r.line_strength = f[6]; r.reel_speed = f[7]
		r.bite_speed = f[8]; r.night_bonus = f[9]; r.rod_color = f[10]; r.accent_color = f[11]
		r.glow = f[12]; r.description = f[13]
		_save(r, "res://data/rods/%s.tres" % r.id)

	for f in BAITS:
		var r = BaitDataScript.new()
		r.id = f[0]; r.display_name = f[1]; r.price = f[2]; r.pack_size = f[3]
		r.luck_bonus = f[4]; r.power_bonus = f[5]; r.bite_bonus = f[6]; r.night_luck_bonus = f[7]
		r.description = f[8]
		_save(r, "res://data/baits/%s.tres" % r.id)

	for f in SPOTS:
		var r = SpotDataScript.new()
		r.id = f[0]; r.display_name = f[1]; r.sort_order = f[2]; r.unlock_price = f[3]
		r.water_color = f[4]; r.ground_color = f[5]; r.foliage_color = f[6]
		r.always_night = f[7]; r.flowing_water = f[8]; r.beach = f[9]
		r.fish_ids = PackedStringArray(f[10]); r.description = f[11]
		_save(r, "res://data/spots/%s.tres" % r.id)

	print("데이터 생성 완료")
	quit()


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("저장 실패: %s (%d)" % [path, err])
