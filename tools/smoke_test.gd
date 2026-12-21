extends SceneTree
## 전체 흐름 자동 점검: 낚시 → 잡기 → 도감 → 판매 → 낚싯대 구매 → 낚시터 해금/이동 → 저장/불러오기 → 모든 창 열기.
## 실행: Godot_console.exe --headless --path . --script res://tools/smoke_test.gd
## 실제 세이브는 건드리지 않는다 (user://smoke_test_save.json 을 따로 쓴다).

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
	save.save_path = "user://smoke_test_save.json"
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

	print("== 좌클릭 꾹 → 힘 조절 → 떼서 던지기 (E 없이)")
	fishing.exit()
	player.teleport(Vector3(0, 1.0, -10))
	await create_timer(0.6).timeout   # 부두에 내려앉을 때까지
	_check(fishing.state == 0 and fishing.water_ahead(), "낚시 모드가 아니어도 물 쪽이면 던질 수 있음")
	fishing._handle_hold(0.1, true)
	_check(not fishing.is_charging(), "스치는 클릭(0.15초 미만)은 힘 모으기 시작 안 함")
	fishing._handle_hold(0.016, false)
	_check(fishing.state == 0, "짧게 누르고 떼면 안 던짐")
	# 힘이 왔다 갔다 하는지
	fishing._handle_hold(0.15, true)
	var seen := []
	for i in 30:
		fishing._handle_hold(0.1, true)
		seen.append(fishing.cast_power)
	_check(fishing.is_charging() and fishing.state == 0, "누르고 있는 동안은 안 던짐")
	_check(seen.max() > 0.95 and seen.min() < 0.05 and seen.find(seen.max()) < seen.size() - 1, "힘이 0~100% 를 오르내림")
	fishing._update_aim_marker()
	_check(fishing._marker.visible, "모으는 동안 떨어질 자리 고리 표시")
	# 원하는 힘에서 떼기: 0.5 근처에서 멈춘다
	fishing._cancel_charge()
	fishing._handle_hold(0.15, true)
	fishing._handle_hold(0.5 / fishing.CHARGE_SPEED, true)
	var p_release: float = fishing.cast_power
	fishing._handle_hold(0.016, false)
	_check(fishing.state == 3 and player.fishing_mode, "떼는 순간 낚시 모드로 던짐")
	_check(absf(p_release - 0.5) < 0.05 and is_equal_approx(fishing.cast_power, p_release), "뗀 순간의 힘(%.2f)으로 던짐" % p_release)
	var dist: float = Vector2(fishing._cast_target.x - player.global_position.x, fishing._cast_target.z - player.global_position.z).length()
	_check(absf(dist - lerpf(fishing.MIN_CAST, fishing.MAX_CAST, p_release)) < 0.5, "힘에 맞는 거리 (%.1fm)" % dist)
	await _wait_state(fishing, 4)
	fishing._start_reel_in()
	await _wait_state(fishing, 1)
	# 걸어가면 낚시 끝
	Input.action_press("move_forward")
	await _frames(2)
	Input.action_release("move_forward")
	_check(fishing.state == 0 and not player.fishing_mode, "낚시 대기 중 걸어가면 낚시 끝")
	# 걸으면서 힘 모으기: 이동은 막히지 않는다
	player.teleport(Vector3(0, 1.0, -6))
	await create_timer(0.5).timeout
	fishing._handle_hold(0.15, true)
	fishing._handle_hold(0.3, true)
	_check(fishing.is_charging() and not player.fishing_mode, "힘 모으는 동안에도 걸을 수 있음 (낚시 모드 아님)")
	fishing._handle_hold(0.016, false)
	_check(fishing.state == 3, "걷다가 떼도 던짐")
	await _wait_state(fishing, 4)
	fishing._start_reel_in()
	await _wait_state(fishing, 1)
	fishing.exit()
	# 던질 수 없는 경우
	player.teleport(Vector3(0, 1.0, -10))
	await create_timer(0.5).timeout
	player.cam_yaw.rotation.y = PI   # 땅 쪽
	fishing._handle_hold(0.15, true)
	fishing._handle_hold(0.3, true)
	fishing._handle_hold(0.016, false)
	_check(fishing.state == 0 and not fishing.water_ahead(), "땅을 보고 떼면 안 던짐")
	player.cam_yaw.rotation.y = 0.0
	player.teleport(main.world.SHOP_POS + Vector3(0, 0.7, 1.0))
	await create_timer(0.5).timeout
	fishing._handle_hold(0.15, true)
	fishing._handle_hold(0.3, true)
	_check(not fishing.is_charging(), "상점 앞에서는 힘 모으기 안 함")
	fishing._handle_hold(0.016, false)
	_check(fishing.state == 0, "상점 앞에서는 안 던짐")
	fishing._handle_hold(0.15, true)
	fishing._handle_hold(0.3, true)
	Input.action_press("reel")
	await _frames(2)
	Input.action_release("reel")
	_check(fishing.state == 0, "마우스가 잡혀 있지 않을 때(창 닫은 직후 등) 클릭은 무시")
	player.teleport(Vector3(0, 1.0, -10))
	await create_timer(0.5).timeout
	fishing.enter()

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
	_check(gs.bait_bonus().power > 0.25 and gs.bait_bonus().power < 0.6, "생미끼 장착 → 파워 보너스 (낚싯대 한 단계 이하)")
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

	print("== 세이브 손상 대비")
	var money_ok: int = gs.money
	save.save_game()          # 지금 상태 → save.json, 직전 → .bak
	gs.money = money_ok + 777
	save.save_game()          # save.json = +777, .bak = money_ok
	_check(FileAccess.file_exists(save.save_path + ".bak"), "직전 세이브가 .bak 으로 남음")
	_check(not FileAccess.file_exists(save.save_path + ".tmp"), "임시 파일이 남지 않음")
	var bad := FileAccess.open(save.save_path, FileAccess.WRITE)
	bad.store_string("{\"money\": 12")   # 저장 도중 꺼진 것처럼 잘린 파일
	bad.close()
	gs.money = 0
	save.load_game()
	_check(save.restored_from_backup and gs.money == money_ok, "깨진 세이브 → 백업에서 복구 (%d)" % gs.money)
	_check(FileAccess.file_exists(save.save_path + ".corrupt"), "깨진 파일은 .corrupt 로 보관")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path + ".corrupt"))

	print("== 가방이 꽉 찼을 때")
	gs.inventory.clear()
	gs.equip_bait("")
	var catch_small := {"fish_id": "piramy", "length": 8.0, "weight": 0.01, "size_ratio": 0.1, "trophy": false}
	while not gs.bag_full():
		gs.add_fish(catch_small)
	var big := {"fish_id": "tuna", "length": 280.0, "weight": 200.0, "size_ratio": 0.99, "trophy": true}
	_check(not gs.add_fish(big), "꽉 차면 그냥은 못 넣음")
	var n_before: int = gs.inventory.size()
	_check(eco.swap_cheapest(big) > 0, "가장 싼 물고기와 교체")
	_check(gs.inventory.size() == n_before and gs.inventory.any(func(e): return e.fish_id == "tuna"), "교체 후 대물이 가방에 있음")
	var m1: int = gs.money
	var got: int = eco.sell_catch_direct(big)
	_check(got > 0 and gs.money == m1 + got, "바로 팔기 +%d원" % got)
	ui.result.show_catch(big, {"is_new": false, "prev_max": 250.0}, false)
	await _frames(1)
	var m2: int = gs.money
	ui.result.close()          # 스페이스/Esc 로 그냥 닫아도 손해 없이 판매
	await _frames(1)
	_check(gs.money > m2 and not ui.result.visible, "선택 없이 닫으면 자동 판매")

	print("== 신선도")
	gs.inventory.clear()
	gs.add_fish({"fish_id": "carp", "length": 60.0, "weight": 3.0, "size_ratio": 0.5, "trophy": false})
	gs.add_fish({"fish_id": "carp", "length": 60.0, "weight": 3.0, "size_ratio": 0.5, "trophy": true})
	var fresh_p: int = eco.sell_price(gs.inventory[0])
	var trophy_p: int = eco.sell_price(gs.inventory[1])
	gs.day += 2
	eco.reroll(gs.day - 2)    # 시세는 그대로 두고 날짜만 비교
	_check(eco.sell_price(gs.inventory[0]) < fresh_p, "이틀 지나면 값이 떨어짐 (%d → %d)" % [fresh_p, eco.sell_price(gs.inventory[0])])
	_check(eco.sell_price(gs.inventory[1]) == trophy_p, "대물(박제)은 상하지 않음")
	gs.day += 30
	_check(is_equal_approx(gs.freshness(gs.inventory[0]), gs.FRESH_MIN), "신선도는 최저 50%에서 멈춤")

	print("== 시세")
	var seed_a: int = gs.market_seed
	eco.reroll(5)
	var price_a: Dictionary = eco.market.duplicate()
	gs.market_seed = seed_a + 1
	eco.reroll(5)
	_check(price_a != eco.market, "세이브마다 시세가 다름 (날짜만으로 예측 불가)")
	gs.market_seed = seed_a

	print("== 오늘의 의뢰")
	gs.requests_day = 0
	gs.ensure_requests()
	_check(gs.requests.size() == gs.REQUEST_COUNT, "의뢰 %d건 생성" % gs.requests.size())
	var req: Dictionary = gs.requests[0]
	_check(not gs.fulfill_request(0), "물고기가 없으면 납품 불가")
	gs.inventory.clear()
	gs.add_fish({"fish_id": req.fish_id, "length": req.min_length + 5.0, "weight": 1.0, "size_ratio": 0.6, "trophy": false}, true)
	_check(not gs.fulfill_request(0), "산 물고기는 납품 불가")
	gs.add_fish({"fish_id": req.fish_id, "length": req.min_length + 5.0, "weight": 1.0, "size_ratio": 0.6, "trophy": false})
	var m3: int = gs.money
	_check(gs.fulfill_request(0) and gs.money == m3 + int(req.reward), "납품 완료 +%d원" % req.reward)
	_check(gs.requests[0].done and not gs.fulfill_request(0), "같은 의뢰는 한 번만")

	print("== 연속 낚시 / 대물 도감")
	gs.break_streak()
	gs.equip_bait("")
	var base_luck: float = gs.bait_bonus().luck
	for i in 10:
		gs.add_streak()
	_check(is_equal_approx(gs.bait_bonus().luck - base_luck, gs.STREAK_LUCK_MAX), "연속 보너스는 최대치에서 멈춤")
	gs.break_streak()
	_check(gs.streak == 0 and gs.best_streak >= 10, "실패하면 연속 기록 초기화, 최고 기록은 유지")
	var m4: int = gs.money
	for id in db.fish.keys():
		gs.register_catch({"fish_id": id, "length": 999.0, "weight": 1.0, "trophy": true})
	_check(gs.trophy_master_claimed and gs.money >= m4 + gs.TROPHY_MASTER_REWARD, "모든 어종 대물 → 최종 보상")

	print("== 완벽한 챔질")
	gs.inventory.clear()
	player.teleport(Vector3(0, 1.0, -10))   # 부두 끝 (모든 낚시터 공통 배치)
	await _frames(3)
	fishing.enter()
	fishing.cast_power = 0.8
	fishing._start_cast()
	await _wait_state(fishing, 4)
	fishing.debug_force_bite()
	await _frames(2)
	if fishing.state == 5:
		fishing._hook()
		_check(fishing.perfect_hook and fishing.minigame.progress > 0.35, "찌가 잠기자마자 챔질 → 완벽한 챔질 보너스")
		fishing.minigame.progress = 2.0
		await _frames(3)
		ui.result.close()
		await _frames(2)
	else:
		_check(false, "완벽한 챔질 테스트용 입질이 오지 않음 (state %d, 위치 %s)" % [fishing.state, main.world.interaction_at(player.global_position)])

	print("== 자동 업데이트")
	var upd = root.get_node("Updater")
	_check(upd.compare_versions("v0.10.0", "0.9.9") == 1 and upd.compare_versions("0.2.0", "v0.2") == 0 \
		and upd.compare_versions("0.2.0", "0.2.1") == -1, "버전 비교 (0.10.0 > 0.9.9)")
	_check(upd.current_version() != "0.0.0", "현재 버전 v%s" % upd.current_version())
	_check(not upd.can_self_update(), "에디터/테스트 실행에서는 스스로 교체하지 않음")
	# 가짜 exe 로 교체 과정 점검
	var dir := ProjectSettings.globalize_path("user://updater_test")
	DirAccess.make_dir_recursive_absolute(dir)
	var target := dir.path_join("FishingKing.exe")
	var old_f := FileAccess.open(target, FileAccess.WRITE)
	old_f.store_string("OLD")
	old_f.close()
	var zip_path := dir.path_join("update.zip")
	var packer := ZIPPacker.new()
	packer.open(zip_path)
	packer.start_file("FishingKing.exe")
	var new_bytes := PackedByteArray()
	new_bytes.resize(2 * 1024 * 1024)
	new_bytes.fill(7)
	packer.write_file(new_bytes)
	packer.close_file()
	packer.close()
	var err: String = upd.install_zip(zip_path, target)
	_check(err == "", "zip 에서 exe 교체 성공 %s" % err)
	_check(FileAccess.get_file_as_bytes(target).size() == new_bytes.size(), "새 exe 로 바뀜")
	_check(FileAccess.get_file_as_string(target + ".old") == "OLD", "이전 exe 는 .old 로 남음 (다음 실행 때 삭제)")
	_check(upd.install_zip(dir.path_join("없음.zip"), target) != "", "깨진/없는 zip 이면 실패하고 그대로 둠")
	for p in [target, target + ".old", zip_path]:
		DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(dir)

	save.delete_save()
	for p in [save.save_path, save.save_path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("\n결과: %s (실패 %d)" % ["통과" if _fails == 0 else "실패", _fails])
	quit(1 if _fails > 0 else 0)
