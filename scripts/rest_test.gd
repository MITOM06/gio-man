class_name RestTest
extends Node
## Kịch bản "ngu" (AC6-AC9): ngủ trên giường, đi đường trong lúc ngủ, giãn cách 12 giờ, hải đồ trong phòng.
## GM_SCENE=ngu; GM_SHOT=<png> (chạy -w) để chụp. In "NGU OK".

var world: Node
var _fails: Array = []


func _check(ok: bool, what: String) -> void:
	print("  ", "ok " if ok else "FAIL ", what)
	if not ok:
		_fails.append(what)


func _snap(suffix: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	await get_tree().process_frame
	RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_" + suffix + ".png"))
	print("SHOT ", suffix)


func _put_ship(at: Vector3, yaw: float) -> void:
	var s: Ship = world.player_ship
	s.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	s.anchored = false
	s.sail_level = 2
	s.sail_target = 2
	s.speed = 0.0
	world.clear_course()


func _stand(at: Vector3, look_at_: Vector3, lvl: String) -> void:
	var yaw := atan2(-(look_at_.x - at.x), -(look_at_.z - at.z))
	if lvl == "deck":
		world._enter_deck(at, yaw)
	else:
		world._enter_deck(Vector3(0, world.player_ship.prof.F, 0), yaw)
		world.character.enter_ship(world.player_ship, at, lvl, yaw)


func run() -> void:
	var w := world
	w._spawn_t = 1e9
	w._general_t = 1e9
	w._sea_t = 1e9
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 22.0)
	w._test_ship()
	await w._wait(0.5)
	for e_v in w.enemies.duplicate():
		e_v.queue_free()
	w.enemies.clear()
	var s: Ship = w.player_ship
	var p: Dictionary = s.prof
	var sea := Vector3(600, 0, -1200)
	_put_ship(sea, 0.0)
	await w._wait(0.5)
	var has_cabin := not ShipLayout.cabin(p).is_empty()
	var bed: Vector3 = s.built.get("cabin_bed" if has_cabin else "bed", Vector3.ZERO)
	var lvl := "deck" if has_cabin else "hold"
	print("NGU ship=", s.spec["id"], " cabin=", has_cabin, " bed=", bed)
	_check(Game.sleep_ready <= 0.0 and Rest.wait_hours() <= 0.0, "save mới: ngủ được ngay")  # no-tr

	# Hải đồ trong phòng.
	var charts: Array = s.built.get("chart_tables", [])
	var ct: Dictionary = {}
	for c: Dictionary in charts:
		if bool(c.cabin) == has_cabin:
			ct = c
	_check(not ct.is_empty(), "có bàn hải đồ trong phòng")  # no-tr
	print("NGU bàn=", ct.pos, " r=", ct.r, " giường=", bed)  # no-tr
	var near: Vector3 = (ct.pos as Vector3) + Vector3(0, 0, -(float(ct.r) + 0.4))
	_stand(near, ct.pos, lvl)
	await w._wait(0.8)
	w._update_foot()
	_check(str(w._foot_opt.get("type", "")) == "chart", "đứng sát bàn: [F] Xem hải đồ (%s)" % str(w._foot_opt.get("type", "không")))  # no-tr
	w.character.cam_pitch = -0.55
	await w._wait(0.6)
	await _snap("table")
	w._interact()
	await w._wait(0.5)
	_check(w.hud.modal == "map", "F mở hải đồ")  # no-tr
	await _snap("map")
	w.hud.close_modal()
	if has_cabin:
		var cb := ShipLayout.cabin(p)
		var mid := Vector3(0.0, float(cb.y), lerpf(float(cb.z0), float(cb.z1), 0.55))
		for v: Array in [["front", mid, Vector3(0, mid.y, float(cb.z0))], ["aft", mid, Vector3(0, mid.y, float(cb.z1))],
				["port", mid + Vector3(0.8, 0, -1.0), mid + Vector3(-3, 0, -2.0)], ["stbd", mid + Vector3(-0.8, 0, -1.0), mid + Vector3(3, 0, -2.0)]]:
			_stand(v[1], v[2], "deck")
			w.character.cam_pitch = -0.08
			await w._wait(0.7)
			await _snap(str(v[0]))

	# Hải trình tới một cảng xa rồi đi ngủ.
	var best: Island = null
	for isl: Island in w.islands:
		if isl.has_port and (best == null or absf(isl.mooring.origin.distance_to(sea) - 3000.0) < absf(best.mooring.origin.distance_to(sea) - 3000.0)):
			best = isl
	_stand(bed + Vector3(1.25 if has_cabin else 1.1, 0, -0.1), bed, lvl)
	w.map_set_course(best.pier_end, 20.0)
	_check(w.course_goal != null, "đặt được điểm đến (%s)" % str(best.def["id"]))  # no-tr
	await w._wait(0.6)
	w._update_foot()
	_check(str(w._foot_opt.get("type", "")) == "sleep", "cạnh giường: mục ngủ (%s)" % str(w._foot_opt.get("text", "không")))  # no-tr
	var from := s.global_position
	var day0 := Rest.now_hours()
	var goal_d := from.distance_to(w.course_goal)
	var budget := s.max_speed() * Rest.HOURS * Rest.DayNight.DAY_SECONDS / 24.0
	await _snap("before")
	w._interact()
	_check(w.rest.busy and get_tree().paused, "vào cảnh ngủ, game dừng")  # no-tr
	for k: Array in [[0.8, "walk"], [1.45, "turn"], [2.35, "sit"], [2.9, "swing"], [3.3, "lie_mid"], [3.95, "lie"], [5.1, "covered"]]:
		w.rest.set_process(false)
		w.rest._t = float(k[0]) - 0.12
		for i in 14:
			w.rest._process(0.0 if i > 11 else 0.01)
			await get_tree().process_frame
		await get_tree().create_timer(0.25, true, false, true).timeout
		await _snap(str(k[1]))
	w.rest.set_process(true)
	while w.rest.busy:
		await get_tree().process_frame
	await w._wait(0.5)
	var moved := from.distance_to(s.global_position)
	var r: Dictionary = w.rest.last
	print("NGU hải trình: ", r, " moved=", snappedf(moved, 1.0), " goal_d=", snappedf(goal_d, 1.0), " budget=", snappedf(budget, 1.0))  # no-tr
	if goal_d < budget * 0.8:
		_check(r.reason == "arrived" and s.anchored and w.course_goal == null and s.global_position.distance_to(best.mooring.origin) < 90.0, "tới nơi thì thả neo")  # no-tr
	else:
		_check(r.reason == "sailing" and absf(float(r.dist) - budget) < budget * 0.05, "đi đúng quãng 8 giờ")  # no-tr
	_check(w.terrain_height(s.global_position) < -float(s.spec["draft"]), "tàu vẫn ở chỗ nước sâu")  # no-tr
	_check(absf(Rest.now_hours() - day0 - 8.0) < 0.2, "đồng hồ trôi 8 giờ (%.2f)" % (Rest.now_hours() - day0))  # no-tr
	_check(absf(Game.sleep_ready - day0 - 12.0) < 0.05, "12 giờ mới ngủ lại")  # no-tr
	_check(w.character.ship == s and w.character.visible, "nhân vật vẫn trên tàu, hiện lại")  # no-tr
	await _snap("wake")
	_stand(bed + Vector3(1.25 if has_cabin else 1.1, 0, -0.1), bed, lvl)
	await w._wait(0.4)
	w._update_foot()
	var txt := str(w._foot_opt.get("text", ""))
	print("NGU prompt sau khi dậy: ", txt)  # no-tr
	_check("3" in txt and str(w._foot_opt.get("type", "")) == "sleep", "báo còn bao lâu mới ngủ được")  # no-tr
	w._interact()
	await w._wait(0.3)
	_check(not w.rest.busy, "chưa đủ giờ thì không ngủ được")  # no-tr
	await _snap("cooldown")
	w.daynight.call("set_hour", fposmod(Game.day_time + 4.1, 24.0))
	await w._wait(0.3)
	_check(Rest.wait_hours() <= 0.0, "đủ 12 giờ thì ngủ lại được (còn %.2f)" % Rest.wait_hours())  # no-tr

	# Đi đường lúc ngủ (gọi thẳng phép mô phỏng): gần đích, không hải trình, đâm vào đảo, gặp địch, pháo đài.
	_put_ship(sea, 0.0)
	w.map_set_course(sea + Vector3(300, 0, -500), 20.0)
	var res: Dictionary = w.rest.voyage(8.0)
	_check(res.reason == "arrived" and s.anchored and s.sail_level == 0 and w.course_goal == null, "đích gần: tới rồi dừng (%s)" % str(res))  # no-tr
	s.anchored = true
	var at0 := s.global_position
	res = w.rest.voyage(8.0)
	_check(s.global_position.is_equal_approx(at0), "đang neo thì đứng yên")  # no-tr
	var worst := -99.0
	var total := 0.0
	var reasons := {}
	for isl2: Island in w.islands:
		var dir := (sea - isl2.position)
		dir.y = 0.0
		var start := isl2.position + dir.normalized() * (isl2.bound * 1.4 + 120.0)
		if not w.is_open_sea(start, 20.0):
			continue
		var to := isl2.position - start
		_put_ship(start, atan2(-to.x, -to.z))
		res = w.rest.voyage(8.0)
		reasons[res.reason] = int(reasons.get(res.reason, 0)) + 1
		worst = maxf(worst, w.terrain_height(s.global_position))
		total += float(res.dist)
	print("NGU không hải trình, mũi chĩa vào đảo: ", reasons, " nông nhất=", snappedf(worst, 0.1), " quãng tổng=", snappedf(total, 1.0))  # no-tr
	_check(worst < -1.0, "giữ hướng vẫn né đất")  # no-tr
	# Hải trình tới mọi cảng: không điểm dừng nào trên cạn.
	var bad := 0
	var arrived := 0
	var ports := 0
	for isl3: Island in w.islands:
		if not isl3.has_port:
			continue
		_put_ship(sea, 0.0)
		w.map_set_course(isl3.pier_end, 20.0)
		if w.course_goal == null:
			continue
		ports += 1
		for n in 8:
			res = w.rest.voyage(8.0)
			if w.terrain_height(s.global_position) > -1.0:
				bad += 1
			if res.reason != "sailing":
				break
		if res.reason == "arrived":
			arrived += 1
		else:
			print("    không tới ", isl3.def["id"], ": ", res)  # no-tr
	_check(bad == 0, "không dừng trên cạn")  # no-tr
	_check(arrived + 2 >= ports, "ngủ nhiều giấc thì tới cảng (%d/%d)" % [arrived, ports])  # no-tr
	_put_ship(sea, 0.0)
	var e: Ship = w._spawn_enemy(true, "pirate", null, "", 1)
	e.global_position = sea + Vector3(0, 0, -1500)
	e.process_mode = Node.PROCESS_MODE_DISABLED
	res = w.rest.voyage(8.0)
	var gap := s.global_position.distance_to(e.global_position)
	_check(res.reason == "enemy" and gap > 300.0 and gap < 430.0 and float(res.hours) < 8.0 and s.sail_level == 1, "gặp địch thì đánh thức sớm (%s, cách %.0f m)" % [str(res), gap])  # no-tr
	e.queue_free()
	w.enemies.erase(e)
	# Ngủ khi địch đã trong tầm đánh thức: không được nằm xuống (khỏi mất lượt ngủ).
	_put_ship(sea, 0.0)
	var foe2: Ship = w._spawn_enemy(true, "pirate", null, "", 1)
	foe2.global_position = sea + Vector3(0, 0, -350)
	foe2.process_mode = Node.PROCESS_MODE_DISABLED
	_check(w.rest.enemy_near(sea), "địch 350 m thì chưa ngủ được")  # no-tr
	foe2.set_meta("doomed", true)
	_check(not w.rest.enemy_near(sea), "tàu đã chiếm không cản giấc ngủ")  # no-tr
	foe2.queue_free()
	w.enemies.erase(foe2)
	var fort: Node3D = null
	for fo: Node3D in w.forts:
		if bool(fo.call("is_hostile")):
			fort = fo
			break
	if fort != null:
		var out := sea - fort.global_position
		out.y = 0.0
		var start2 := fort.global_position + out.normalized() * 1100.0
		var to2 := fort.global_position - start2
		_put_ship(start2, atan2(-to2.x, -to2.z))
		res = w.rest.voyage(8.0)
		var fd := Vector2(s.global_position.x - fort.global_position.x, s.global_position.z - fort.global_position.z).length()
		_check(fd > Fort.GUN_RANGE and res.reason in ["fort", "shallow"], "không trôi vào tầm pháo đài (%s, cách %.0f m)" % [str(res.reason), fd])  # no-tr
	print("NGU OK" if _fails.is_empty() else "NGU FAIL " + str(_fails))
	get_tree().quit()
