extends RefCounted
## AE7 + AE8. GM_SCENE=phaocang, GM_PART=guns,navy,win,beach,still,lose,review,shot (mặc định tất cả), GM_SHOT=<png> (cần cửa sổ).
## In "PHAOCANG OK" khi mọi phần đạt.

static var fails := 0


static func _ok(name: String, cond: bool, info := "") -> void:
	if not cond:
		fails += 1
	print("PHAOCANG ", name, " ", "ok" if cond else "FAIL", " ", info)


static func _calm(w: Node) -> void:
	w.weather.call("set_state", "clear", true)
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v in w.enemies.duplicate():
		for c_v in (e_v as Ship).crew:
			if is_instance_valid(c_v):
				w.combatants.erase(c_v)
		(e_v as Node).queue_free()
	w.enemies.clear()


static func _pirate(w: Node, at: Vector3, tier: int, hp: float) -> Ship:
	w.spawn_tier = tier
	var e: Ship = w._spawn_enemy(false, "pirate", null)
	w.spawn_tier = -1
	e.global_position = Vector3(at.x, 0, at.z)
	e.speed = 0.0
	e.max_hp = hp
	e.hp = hp
	return e


## Phần trước làm chìm tàu thì đợi hồi sinh xong mới dựng cảnh mới.
static func _alive(w: Node) -> void:
	while w._dead:
		await w._wait(1.0)


## Cập cảng 0 rồi đứng trên bờ.
static func _moor_ashore(w: Node, isl: Island) -> void:
	await _alive(w)
	w.player_ship.repair_full()
	w._do_land({"type": "port", "island": isl})
	await w._wait(0.5)
	var tc: Vector3 = isl.surface_point(isl.town_center.x, isl.town_center.y)
	w.character.place(tc + Vector3(0, 0.4, 0), atan2(isl.port_dir.x, isl.port_dir.y))
	await w._wait(0.5)


static func run(w: Node) -> void:
	fails = 0
	var parts := OS.get_environment("GM_PART")
	var on := func(p: String) -> bool: return parts == "" or parts.split(",").has(p)
	w._test_ship()
	await w._wait(1.0)
	_calm(w)
	w.daynight.call("set_hour", 10.0)
	var isl0: Island = w.islands[0]
	var out0 := Vector3(isl0.port_dir.x, 0, isl0.port_dir.y)
	if on.call("guns"):
		for b: PortBattery in w.batteries:
			var deep := []
			var hits := 0
			for g: Dictionary in b.guns:
				var piv: Node3D = g.pivot
				var lp := Vector2(piv.position.x, piv.position.z)
				deep.append(int(lp.distance_to(Vector2(isl0.position.x, isl0.position.z)) * 0.0))
				# Trước nòng trống: đạn tới được mặt biển cách 170 m.
				var from := b._muzzle(piv, float(g.yaw0))
				var dir := Vector3(sin(float(g.yaw0)), 0, cos(float(g.yaw0)))
				var el := Fort._solve_elev(170.0, 1.5 - from.y)
				if b._path_clear(from, (dir * cos(el) + Vector3.UP * sin(el)) * Game.BALL_SPEED, 170.0, null):
					hits += 1
			_ok("guns %s" % b.isl.def["port"], b.guns.size() >= 2 and hits >= 2, "n=%d clear=%d" % [b.guns.size(), hits])
	if on.call("navy"):
		# Đang bị truy nã: hải quân bắn tàu đậu ở cảng, pháo cảng không can thiệp. Thuyền trưởng ở trên boong
		# (lên bờ lúc có sao thì lính tuần đuổi đánh người, làm hỏng các phần sau).
		w.player_ship.repair_full()
		w._do_land({"type": "port", "island": isl0})
		await w._wait(0.5)
		var bat: PortBattery = w.batteries[0]
		var n0 := bat.fired
		var hpn: float = w.player_ship.hp
		var nv := _pirate(w, isl0.mooring.origin + out0 * 160.0, 1, 3000.0)
		nv.faction = "navy"
		Game.notoriety = 2.0
		var tn := 0.0
		while tn < 40.0 and w.player_ship.hp >= hpn:
			await w._wait(1.0)
			tn += 1.0
		await w._wait(8.0)
		_ok("navy_not_shot", bat.fired == n0 and w.player_ship.hp < hpn, "fired=%d ship_hp %.0f->%.0f" % [bat.fired - n0, hpn, w.player_ship.hp])
		Game.notoriety = 0.0
		_calm(w)
	if on.call("win"):
		_calm(w)
		await _moor_ashore(w, isl0)
		w.player_ship.max_hp = 1200.0      # phần này thử luồng thắng rồi về đón, phần lose thử thua
		w.player_ship.hp = 1200.0
		var home: Vector3 = w.player_ship.global_position
		var bat2: PortBattery = w.batteries[0]
		var f0 := bat2.fired
		var hp0: float = w.player_ship.hp
		var e := _pirate(w, home + out0 * 190.0, 1, 250.0)
		var hurt := false
		var seen := {}
		var t := 0.0
		var far := 0.0
		while t < 300.0:
			await w._wait(1.0)
			t += 1.0
			seen[w.ship_guard.state] = true
			hurt = hurt or w.player_ship.hp < hp0
			far = maxf(far, w.player_ship.global_position.distance_to(home))
			if w.ship_guard.state == ShipGuard.IDLE and seen.has(ShipGuard.FIGHT):
				break
		var s: Ship = w.player_ship
		var m: Transform3D = w.mooring_for(isl0, s)
		_ok("port_guns_fire", bat2.fired > f0, "fired=%d" % (bat2.fired - f0))
		_ok("ship_attacked_while_ashore", hurt and seen.has(ShipGuard.FIGHT))
		# Thắng = địch chìm, hoặc bị đánh tới mức bỏ chạy.
		var sunk := not is_instance_valid(e) or e.sinking
		_ok("enemy_beaten", sunk or e.hp < e.max_hp * 0.25, "sunk=%s hp=%.0f" % [sunk, 0.0 if sunk else e.hp])
		_ok("back_to_pier", s.global_position.distance_to(m.origin) < 3.0 and s.anchored and not s.sinking, "d=%.1f far=%.0f t=%.0f hp=%.0f/%.0f state=%d" % [s.global_position.distance_to(m.origin), far, t, s.hp, s.max_hp, w.ship_guard.state])
		_ok("captain_still_ashore", w.mode == w.Mode.FOOT and w.character.ship == null)
	if on.call("beach"):
		# Neo ngoài bãi (không phải cảng), thuyền trưởng trên bờ: đánh xong tàu lại gần người.
		_calm(w)
		await _alive(w)
		w.player_ship.repair_full()
		w.ship_guard.reset()
		w.player_ship.max_hp = 2000.0      # phần này thử đường về đón, không thử thắng thua
		w.player_ship.hp = 2000.0
		var at_out := out0.rotated(Vector3.UP, PI)
		var r := 100.0
		while w.terrain_height(isl0.position + at_out * r) > -(float(w.player_ship.spec["draft"]) + 4.0):
			r += 10.0
		var anchor := isl0.position + at_out * (r + 60.0)
		var shore := isl0.position + at_out * (r - 20.0)
		while w.terrain_height(shore) < 1.0:
			shore -= at_out * 4.0
		w.mode = w.Mode.FOOT
		w.character.set_active(true)
		w.character.place(Vector3(shore.x, w.terrain_height(shore) + 0.3, shore.z), 0.0)
		w.player_ship.global_position = Vector3(anchor.x, 0, anchor.z)
		w.player_ship.anchored = true
		w.player_ship.speed = 0.0
		await w._wait(1.0)
		var e2 := _pirate(w, anchor + at_out * 200.0, 1, 400.0)
		# Đi vòng bờ một đoạn để tàu phải đón chỗ mới.
		var shore2 := shore.rotated(Vector3.UP, 0.0)
		var side := Vector3(-at_out.z, 0, at_out.x)
		shore2 = shore + side * 220.0
		var back := 0
		while w.terrain_height(shore2) < 1.0 and back < 200:
			shore2 -= at_out * 4.0
			back += 1
		var t2 := 0.0
		var fought := false
		var moved_char := false
		while t2 < 300.0:
			await w._wait(1.0)
			t2 += 1.0
			fought = fought or w.ship_guard.state == ShipGuard.FIGHT
			# Tàu đã rời chỗ neo đi đánh đủ xa: cho địch biến mất (coi như bỏ chạy), đo đường về đón.
			if fought and is_instance_valid(e2) and w.player_ship.global_position.distance_to(Vector3(anchor.x, 0, anchor.z)) > 150.0:
				_calm(w)
			if fought and not moved_char and w.ship_guard.state == ShipGuard.RETURN:
				w.character.place(Vector3(shore2.x, w.terrain_height(shore2) + 0.3, shore2.z), 0.0)
				moved_char = true
			if fought and moved_char and w.ship_guard.state == ShipGuard.IDLE:
				break
		var s2: Ship = w.player_ship
		var cp: Vector3 = w.character.global_position
		var dc := Vector2(s2.global_position.x - cp.x, s2.global_position.z - cp.z).length()
		_ok("beach_return", fought and moved_char and dc < 220.0 and s2.anchored and w.terrain_height(s2.global_position) < -float(s2.spec["draft"]) and not s2.sinking,
			"dist_to_captain=%.0f depth=%.1f t=%.0f state=%d" % [dc, -w.terrain_height(s2.global_position), t2, w.ship_guard.state])
	if on.call("still"):
		# Địch đứng yên đúng mạn tàu đang đậu: bắn hạ mà không nhổ neo, xong vẫn đậu nguyên chỗ.
		_calm(w)
		w.ship_guard.reset()
		await _moor_ashore(w, isl0)
		for b6: PortBattery in w.batteries:
			b6.world = null
		var s6: Ship = w.player_ship
		var at6 := s6.global_position
		var e6 := _pirate(w, at6 + out0 * 150.0, 1, 40.0)
		(e6.get_meta("ai") as Node).set_physics_process(false)
		e6.anchored = true
		e6.sail_level = 0
		s6.take_damage(1.0, s6.global_position, e6)      # phát súng khơi mào
		var t6 := 0.0
		var saw := false
		while t6 < 90.0:
			await w._wait(1.0)
			t6 += 1.0
			saw = saw or w.ship_guard.state == ShipGuard.FIGHT
			if saw and w.ship_guard.state == ShipGuard.IDLE:
				break
		_ok("stays_moored", saw and s6.anchored and s6.global_position.distance_to(at6) < 2.0, "moved=%.1f t=%.0f foe_alive=%s" % [s6.global_position.distance_to(at6), t6, str(is_instance_valid(e6) and not e6.sinking)])
		for b7: PortBattery in w.batteries:
			b7.world = w
	if on.call("review"):
		await _review(w, isl0)
	if on.call("lose"):
		_calm(w)
		w.ship_guard.reset()
		await _moor_ashore(w, isl0)
		for b3: PortBattery in w.batteries:
			b3.world = null
		var old: Ship = w.player_ship
		old.hp = 6.0
		var gold0 := Game.gold
		_pirate(w, old.global_position + out0 * 120.0, 2, 3000.0)
		var t3 := 0.0
		var died := false
		while t3 < 120.0:
			await w._wait(1.0)
			t3 += 1.0
			died = died or w._dead
			if died and not w._dead:
				break
		var near := 1e9
		for e8: Variant in w.enemies:
			if is_instance_valid(e8) and not (e8 as Ship).sinking:
				near = minf(near, (e8 as Ship).global_position.distance_to(w.player_ship.global_position))
		_ok("lose_dich_da_rut", near > 700.0, "gần nhất %.0f m" % near)      # no-tr
		_calm(w)
		await w._wait(1.0)
		var s3: Ship = w.player_ship
		_ok("lose_respawn", died and not w._dead and s3 != old and not s3.sinking and s3.hp > s3.max_hp * 0.9 and w.mode == w.Mode.SAIL and w.ship_guard.state == ShipGuard.IDLE and Game.hp_frac > 0.9,
			"t=%.0f mode=%d hp=%.0f/%.0f died=%s new=%s guard=%d frac=%.2f gold %d->%d" % [t3, w.mode, s3.hp, s3.max_hp, died, s3 != old, w.ship_guard.state, Game.hp_frac, gold0, Game.gold])
		for b4: PortBattery in w.batteries:
			b4.world = w
	if on.call("shot") and OS.get_environment("GM_SHOT") != "":
		_calm(w)
		await _moor_ashore(w, isl0)
		var bat5: PortBattery = w.batteries[0]
		var cam := Camera3D.new()
		w.add_child(cam)
		cam.current = true
		w.hud.visible = false
		var piv0: Node3D = bat5.guns[0].pivot
		var p0 := piv0.global_position
		var side5 := Vector3(-out0.z, 0, out0.x)
		cam.global_position = p0 - out0 * 8.0 + side5 * 5.0 + Vector3(0, 4.0, 0)
		cam.look_at(p0 + out0 * 1.0 + Vector3(0, 0.8, 0))
		await w._wait(1.0)
		await w._shot("gun_near")
		cam.global_position = p0 + out0 * 45.0 + Vector3(0, 22.0, 0) - side5 * 20.0
		cam.look_at(isl0.pier_end - out0 * 40.0)
		await w._wait(0.5)
		await w._shot("port")
		var e5 := _pirate(w, p0 + out0 * 130.0, 1, 3000.0)
		cam.global_position = p0 - out0 * 9.0 - side5 * 4.0 + Vector3(0, 5.0, 0)
		var f5 := bat5.fired
		var t5 := 0.0
		while bat5.fired == f5 and t5 < 30.0:
			await w.get_tree().process_frame
			cam.look_at(e5.global_position + Vector3(0, 2, 0))
			t5 += w.get_process_delta_time()
		# Đứng sau đúng khẩu vừa nổ.
		for g5: Dictionary in bat5.guns:
			if float(g5.t) > PortBattery.RELOAD - 1.5:
				var piv: Node3D = g5.pivot
				var fw := Vector3(sin(piv.rotation.y), 0, cos(piv.rotation.y))
				cam.global_position = piv.global_position - fw * 7.0 + Vector3(-fw.z, 0, fw.x) * 4.0 + Vector3(0, 3.5, 0)
				cam.look_at(piv.global_position + fw * 7.0 + Vector3(0, 1.0, 0))
				break
		await w._wait(0.1)
		await w._shot("fire")
	print("PHAOCANG ", "OK" if fails == 0 else "FAIL %d" % fails)
	w.get_tree().quit()


## Các lỗi từ lượt review 0.51.0: hết đạn không lao ra, thắng tại chỗ thì ở yên, xưởng không sửa tàu đang đánh ngoài
## khơi, đạn cảng trượt không gây thù, xác tàu đã chiếm không giữ báo động, trả lại lộ trình.
static func _review(w: Node, isl: Island) -> void:
	_calm(w)
	w.ship_guard.reset()
	await _moor_ashore(w, isl)
	for b: PortBattery in w.batteries:
		b.world = null
	var out := Vector3(isl.port_dir.x, 0, isl.port_dir.y)
	var s: Ship = w.player_ship
	var at := s.global_position
	s.max_hp = 5000.0
	s.hp = 2000.0
	var keep: Dictionary = Game.ammo.duplicate()
	for k: String in Game.ammo:
		Game.ammo[k] = 0
	w.course_goal = at + out * 900.0
	w.course_name = "thử"  # no-tr
	var goal: Vector3 = w.course_goal
	# Địch ở thẳng mũi (lệch mạn): bình thường tàu sẽ nhổ neo sau 3 giây.
	var e := _pirate(w, at + s.forward() * 170.0, 1, 3000.0)
	(e.get_meta("ai") as Node).set_physics_process(false)
	e.anchored = true
	s.take_damage(1.0, at, e)
	await w._wait(9.0)
	_ok("dry_stays", w.ship_guard.state == ShipGuard.FIGHT and s.anchored and s.global_position.distance_to(at) < 2.0, "moved=%.1f state=%d" % [s.global_position.distance_to(at), w.ship_guard.state])
	Game.gold = 100000
	var hp0 := s.hp
	w.shop_repair()
	_ok("no_yard_in_battle", s.hp <= hp0 + 0.01 and Game.gold == 100000, "hp %.0f->%.0f" % [hp0, s.hp])
	# Thuyền trưởng ở xa cầu tàu, địch hết: tàu chưa rời chỗ thì ở yên, lộ trình còn nguyên.
	w.character.place(at - out * 420.0 + Vector3(0, 60, 0), 0.0)
	e.set_meta("doomed", true)
	_ok("wreck_no_alarm", not w._threats_near(400.0))
	w.enemies.erase(e)
	e.queue_free()
	var t := 0.0
	while t < 20.0 and w.ship_guard.state != ShipGuard.IDLE:
		await w._wait(0.5)
		t += 0.5
	_ok("won_in_place_stays", w.ship_guard.state == ShipGuard.IDLE and s.anchored and s.global_position.distance_to(at) < 2.0, "moved=%.1f t=%.0f" % [s.global_position.distance_to(at), t])
	_ok("course_kept", w.course_goal == goal and w.course_name == "thử")  # no-tr
	w.clear_course()
	Game.ammo = keep
	w.shop_repair()
	_ok("yard_after_battle", s.hp > hp0)
	# Đạn cảng trượt trúng tàu tuần tra: không mất máu, không thù người chơi.
	Game.notoriety = 0.0
	var nv := _pirate(w, at + out * 200.0, 1, 1000.0)
	nv.faction = "navy"
	await w._wait(0.3)
	var ball := Node3D.new()
	ball.set_script(load("res://scripts/cannonball.gd"))
	ball.set("vel", nv.right() * 60.0)
	ball.set("helper", true)
	w.add_child(ball)
	ball.global_position = nv.global_position - nv.right() * 25.0 + Vector3(0, 2.5, 0)
	var seen_t := 0.0
	while is_instance_valid(ball) and seen_t < 5.0:
		await w._wait(0.1)
		seen_t += 0.1
	_ok("stray_port_shot", seen_t < 1.2 and nv.hp >= nv.max_hp and float((nv.get_meta("ai") as Node).get("aggro")) <= 0.0, "t=%.1f hp=%.0f" % [seen_t, nv.hp])
	for b: PortBattery in w.batteries:
		b.world = w
	_calm(w)
