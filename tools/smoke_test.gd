extends SceneTree
## 전체 흐름 자동 점검: 낚시 → 잡기 → 도감 → 판매 → 낚싯대 구매 → 낚시터 해금/이동 → 저장/불러오기 → 모든 창 열기.
## 실행: Godot_console.exe --headless --path . --script res://tools/smoke_test.gd
## 주의: 끝나면 세이브를 초기화한다.

var _fails := 0
var main: Node


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  OK   ", what)
	else:
		print("  FAIL ", what)
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## 상태가 바뀔 때까지 실제 시간으로 대기 (헤드리스는 프레임이 매우 빠름)
func _wait_state(fishing, target: int, timeout: float = 3.0) -> void:
	var t := 0.0
	while fishing.state != target and t < timeout:
		await create_timer(0.05).timeout
		t += 0.05


func _run() -> void:
	var gs = root.get_node("GameState")
	var eco = root.get_node("Economy")
	var db = root.get_node("FishDatabase")
	var save = root.get_node("SaveManager")
	save.delete_save()

	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	var fishing = main.fishing
	var player = main.player
	var ui = main.ui
	print("== 낚시 흐름")
	_check(main.world.interaction_at(player.global_position) == "", "스폰 위치에서는 상호작용 없음")

	# 부두 끝으로 이동
	player.teleport(Vector3(0, 1.0, -10))
	await _frames(5)
	_check(main.world.interaction_at(player.global_position) == "fish", "부두 위에서 낚시 가능")
	fishing.enter()
	_check(fishing.state == 1, "READY 상태")
	fishing.cast_power = 0.8
	fishing._start_cast()
	_check(fishing.state == 3, "CASTING 상태")
	await _wait_state(fishing, 4)
	_check(fishing.state == 4, "찌가 물에 떨어져 WAITING")
	_check(not fishing.current.is_empty(), "물고기 결정됨: %s" % fishing.current.get("fish_id", "?"))
	fishing.debug_force_bite()
	await _frames(3)
	_check(fishing.state == 5, "입질(BITE)")
	fishing._hook()
	_check(fishing.state == 6 and fishing.minigame != null, "챔질 성공 → 미니게임")
	fishing.minigame.progress = 2.0
	await _frames(3)
	_check(fishing.state == 8, "잡음 → RESULT")
	var drops: Array = main.world.find_children("", "CPUParticles3D", true, false)
	_check(drops.size() > 0, "물 튀김 파티클 생성 (%d개)" % drops.size())
	_check(gs.inventory.size() == 1, "가방에 1마리")
	_check(gs.codex.size() == 1, "도감 1종 등록")
	_check(ui.result.visible, "결과 창 표시")
	ui.result.close()
	await _frames(2)
	_check(fishing.state == 1 and not gs.ui_open, "결과 닫으면 다시 READY")

	print("== 효과음")
	var sfx = root.get_node("Sfx")
	_check(sfx._streams.size() >= 20, "효과음 %d종 합성" % sfx._streams.size())
	for k in sfx._streams:
		var s: AudioStreamWAV = sfx._streams[k]
		if s.data.size() < 200:
			_check(false, "소리 데이터 비어있음: " + k)
	_check(not sfx._reel.playing and not sfx._creak.playing, "결과 화면에선 릴/삐걱임 루프 정지")
	await create_timer(2.0).timeout
	_check(main.world.find_children("", "CPUParticles3D", true, false).is_empty(), "파티클은 끝나면 자동 삭제")

	print("== 실패 케이스")
	fishing._start_cast()
	await _wait_state(fishing, 4)
	fishing._process_waiting(0.016, true)   # 너무 일찍 챔질
	_check(fishing.state == 7, "일찍 챔질하면 회수(REELING_IN)")
	await _wait_state(fishing, 1)
	_check(fishing.state == 1, "회수 후 READY")
	_check(fishing.exit(), "낚시 종료")

	print("== 경제")
	var before: int = gs.money
	var uid: int = gs.inventory[0].uid
	var price: int = eco.sell_price(gs.inventory[0])
	eco.sell(uid)
	_check(gs.money == before + price and gs.inventory.is_empty(), "판매 +%d원" % price)
	gs.add_money(100000)
	_check(eco.buy_rod(db.get_rod("pro")), "프로 낚싯대 구매")
	_check(gs.equipped_rod == "pro", "구매 후 자동 장착")
	_check(not eco.buy_rod(db.get_rod("master")), "보상 전용 낚싯대는 구매 불가")
	_check(eco.buy_bait(db.get_bait("shrimp")) and gs.baits.shrimp == 10, "새우 미끼 10개 구매")
	_check(eco.buy_fish(db.get_fish("piramy")), "피라미 구매(생미끼용)")
	var bought = gs.inventory[-1]
	_check(eco.sell_price(bought) < eco.buy_price(db.get_fish("piramy")), "산 물고기를 되팔면 손해 (차익 방지)")
	gs.equip_bait("live:%d" % bought.uid)
	_check(gs.bait_bonus().power > 0.5, "생미끼 장착 → 파워 보너스")
	gs.consume_bait()
	_check(gs.equipped_bait == "" and gs.inventory.is_empty(), "생미끼는 걸면 소모")
	var cap: int = gs.bag_capacity
	_check(eco.buy_bag_upgrade() and gs.bag_capacity == cap + 10, "가방 확장")

	print("== 도감 보상")
	var m0: int = gs.money
	var ids: Array = db.fish.keys()
	for i in int(ceil(ids.size() * 0.25)):
		gs.register_catch({"fish_id": ids[i], "length": 30.0, "weight": 1.0, "trophy": false})
	_check(0 in gs.codex_rewards_claimed and gs.money >= m0 + 1000, "25% 달성 보상 지급")
	for id in ids:
		gs.register_catch({"fish_id": id, "length": 30.0, "weight": 1.0, "trophy": false})
	_check("master" in gs.owned_rods, "100% 달성 → 도감 마스터 낚싯대")

	print("== 낚시터")
	_check(eco.unlock_spot(db.get_spot("sea")), "바다 부두 해금")
	gs.travel("sea")
	await _frames(5)
	_check(main.world.spot.id == "sea", "바다로 이동하고 월드 재생성")
	_check(player.global_position.distance_to(main.world.spawn_point) < 1.0, "스폰 지점으로 이동")

	print("== 창 열기")
	for p in [ui.bag, ui.shop, ui.codex, ui.travel, ui.pause]:
		ui.open_panel(p)
		await _frames(2)
		_check(p.visible and gs.ui_open, "%s 열림" % p.name if p.name != "" else "창 열림")
		p.close()
		await _frames(1)
	_check(not gs.ui_open and not paused, "모두 닫힘, 일시정지 해제")

	print("== 저장/불러오기")
	save.save_game()
	var snapshot: Dictionary = gs.to_dict()
	gs.money = 0
	gs.codex = {}
	save.load_game()
	_check(gs.money == snapshot.money, "돈 복원 (%d)" % gs.money)
	_check(gs.codex.size() == snapshot.codex.size(), "도감 복원 (%d종)" % gs.codex.size())
	_check(gs.current_spot == "sea" and "master" in gs.owned_rods, "낚시터/낚싯대 복원")

	save.delete_save()
	print("\n결과: %s (실패 %d)" % ["통과" if _fails == 0 else "실패", _fails])
	quit(1 if _fails > 0 else 0)
