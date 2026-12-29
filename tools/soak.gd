extends Node
## Robot chơi thử: làm việc ngẫu nhiên (đánh, áp mạn, cập bến, mua bán, chết, đổi tàu, đổi vũ khí…)
## và soát những điều luôn phải đúng. Chạy:
##   GM_NOSAVE=1 GM_SCENE=soak GM_SEED=1 GM_STEPS=250 tools/run.sh 900 <log> --headless --fixed-fps 20
## Kết quả: các dòng "SOAK BAD ..." là bất thường, dòng cuối "SOAK done ..." tóm tắt.

var w: Node
var rng := RandomNumberGenerator.new()
var step := 0
var doing := ""
var bad := {}                 # nội dung -> số lần
var dead_for := 0.0
var board_for := 0.0
var counts := {}


func run(world: Node) -> void:
	w = world
	rng.seed = int(OS.get_environment("GM_SEED")) if OS.get_environment("GM_SEED") != "" else 1
	seed(rng.seed)
	var steps := int(OS.get_environment("GM_STEPS")) if OS.get_environment("GM_STEPS") != "" else 200
	Game.add_gold(400000)
	await _wait(1.0)
	var jobs := ["sail", "fight", "board", "dock", "walk", "shop", "travel", "course", "die", "rest", "deck", "rescue", "weather", "capture", "dive", "modal", "island", "climb", "hunt", "quest", "fort", "reload", "mates", "actions"]
	var weight := [7, 9, 9, 7, 9, 7, 4, 4, 4, 3, 6, 2, 3, 4, 3, 3, 9, 6, 5, 5, 4, 4, 6, 6]
	var total := 0
	for x: int in weight:
		total += x
	for i in steps:
		step = i
		var r := rng.randi() % total
		var k := 0
		while r >= weight[k]:
			r -= weight[k]
			k += 1
		doing = jobs[k]
		counts[doing] = int(counts.get(doing, 0)) + 1
		if OS.get_environment("GM_TRACE") != "":
			print("SOAK step ", i, " ", doing, " mode=", w.mode, " dead=", w._dead, " boarding=", not w._boarding.is_empty())
		w.hud.close_modal()
		await call("_job_" + doing)
		_release_all()
		_check()
		if i % 50 == 49:
			print("SOAK at ", i + 1, " nodes=", get_tree().get_node_count(), " combatants=", w.combatants.size(), " enemies=", w.enemies.size(), " crew=", Game.crew.size(), " gold=", Game.gold, " orphans=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				" mem=", OS.get_static_memory_usage() / 1048576, "MB objects=", int(Performance.get_monitor(Performance.OBJECT_COUNT)), " res=", int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))
			if OS.get_environment("GM_DEM") != "":
				(load("res://tools/dem_node.gd") as Script).call("mark", w, "buoc%d" % (i + 1))
	for msg: String in bad:
		print("SOAK BAD x", bad[msg], " ", msg)
	print("SOAK done steps=", steps, " bad_kinds=", bad.size(), " ", counts)
	get_tree().quit()


func _flag(msg: String) -> void:
	if not bad.has(msg):
		print("SOAK first at step ", step, " (", doing, "): ", msg)
	bad[msg] = int(bad.get(msg, 0)) + 1


func _wait(sec: float) -> void:
	var left := sec
	while left > 0.0:
		await get_tree().create_timer(0.25).timeout
		left -= 0.25
		dead_for = dead_for + 0.25 if w._dead else 0.0
		board_for = board_for + 0.25 if not w._boarding.is_empty() else 0.0
		if dead_for > 20.0:
			_flag("chết hơn 20 giây không hồi sinh")
			dead_for = 0.0
		if board_for > 240.0:
			_flag("trận áp mạn kéo hơn 4 phút")
			board_for = 0.0


func _release_all() -> void:
	for a: String in ["move_fwd", "move_back", "move_left", "move_right", "jump", "sprint", "crouch", "aim", "block"]:
		Input.action_release(a)


func _ok_ship() -> bool:
	var s: Variant = w.player_ship
	return is_instance_valid(s) and not s.sinking and not w._dead


func _at_helm() -> bool:
	if not _ok_ship() or not w._boarding.is_empty() or w.hunting():
		return false
	if w.mode != 0:               # Mode.SAIL
		w._enter_sail()
	return true


func _pirate_near(dist: float) -> Ship:
	var s: Ship = w.player_ship
	w._spawn_enemy(true, ["pirate", "pirate", "merchant", "navy"][rng.randi() % 4])
	var e: Ship = w.enemies[w.enemies.size() - 1]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	e.global_position = s.global_position + s.right() * side * (s.half_beam + e.half_beam + dist)
	return e


func _open_sea() -> void:
	var s: Ship = w.player_ship
	for i in 40:
		var p := Vector3(rng.randf_range(-3500, 3500), 0, rng.randf_range(-3500, 3500))
		if w.is_open_sea(p, 250.0):
			s.global_position = p
			s.rotation.y = rng.randf() * TAU
			s.anchored = false
			return


# ---------- Việc ----------

func _job_sail() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	if rng.randf() < 0.4:
		_open_sea()
	for i in rng.randi_range(2, 6):
		w._sail_step(1 if rng.randf() < 0.65 else -1)
		var key: String = ["move_left", "move_right", ""][rng.randi() % 3]
		if key != "":
			Input.action_press(key)
		await _wait(rng.randf_range(0.5, 3.0))
		_release_all()


func _job_fight() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	_open_sea()
	if rng.randf() < 0.5:
		w.toggle_combat()
	var e := _pirate_near(rng.randf_range(20.0, 160.0))
	await _wait(0.5)
	for i in rng.randi_range(2, 7):
		if not _ok_ship() or w.mode != 0:
			break
		w._player_fire(rng.randi() % 2)
		if rng.randf() < 0.2:
			w._fire_chase()
		if rng.randf() < 0.2:
			w._fire_mortar()
		if is_instance_valid(e) and rng.randf() < 0.15:
			e.take_damage(99999.0, e.global_position, w.player_ship)
		await _wait(rng.randf_range(1.0, 5.0))


func _job_board() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	_open_sea()
	var e := _pirate_near(12.0)
	await _wait(0.8)
	if not is_instance_valid(e) or e.sinking or not _ok_ship():
		return
	e.hp = e.max_hp * 0.4
	w._board_opt = w._find_board_target()
	if w._board_opt == null:
		return
	w._start_boarding(w._board_opt)
	w.character.hp = w.character.max_hp
	var t := 0.0
	var give_up := rng.randf() < 0.15
	while not w._boarding.is_empty() and t < 90.0:
		await _wait(0.5)
		t += 0.5
		if w._dead:
			break
		var foes: Array = w._boarding.get("foes", []) if not w._boarding.is_empty() else []
		for f: Variant in foes:
			if is_instance_valid(f) and f.alive and rng.randf() < 0.35:
				f.hurt(rng.randf_range(30.0, 200.0), w.character, "sword")
				break
		if rng.randf() < 0.3:
			w.character.attack()
		w.character.hp = maxf(w.character.hp, 30.0)
		if give_up and t > 6.0 and is_instance_valid(e):
			e.take_damage(99999.0, e.global_position, null)


func _job_capture() -> void:
	# Mất nhiều người: kiểm thiếu thuỷ thủ, tù binh, nhuệ khí.
	if not _at_helm():
		await _wait(1.0)
		return
	var s: Ship = w.player_ship
	var n := rng.randi_range(1, 12)
	for c: Variant in s.crew.duplicate():
		if n <= 0:
			break
		if is_instance_valid(c) and c.alive and rng.randf() < 0.6:
			c.hurt(999.0, null, "cannon")
			n -= 1
	await _wait(3.0)
	if Game.prisoners.size() > 0 and rng.randf() < 0.6:
		w.prisoner_action(["sell", "execute", "free"][rng.randi() % 3], rng.randi_range(1, Game.prisoners.size()))
	if _ok_ship() and rng.randf() < 0.5:
		s.add_hazard(["fire", "leak"][rng.randi() % 2], Vector3(0.8, ShipLayout.floor_y(s.prof, 0.8, 0.0), 0.0), 0)
	await _wait(2.0)


func _job_dock() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	var ports: Array = w.islands.filter(func(i: Island) -> bool: return i.has_port)
	var isl: Island = ports[rng.randi() % ports.size()]
	w.player_ship.global_transform = w.mooring_for(isl, w.player_ship)
	w._do_land({"type": "port", "island": isl})
	await _wait(1.0)
	if w._dead:
		return
	var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
	if rng.randf() < 0.7:
		w.character.place(tc + Vector3(rng.randf_range(-12, 12), 0.6, rng.randf_range(-12, 12)), rng.randf() * TAU)
		await _wait(0.6)
		await _wander(rng.randi_range(3, 8))


func _wander(n: int) -> void:
	for i in n:
		if w._dead or w.mode == 0:
			return
		var keys: Array = [["move_fwd"], ["move_fwd", "sprint"], ["move_left"], ["move_right"], ["move_back"], ["move_fwd", "jump"], ["crouch"], ["aim"], ["block"]]
		var pick: Array = keys[rng.randi() % keys.size()]
		for a: String in pick:
			Input.action_press(a)
		w.character.cam_yaw += rng.randf_range(-1.5, 1.5)
		await _wait(rng.randf_range(0.3, 1.6))
		var act := rng.randi() % 7
		if act == 0:
			w.character.attack()
		elif act == 1:
			Input.action_press("aim")
			await _wait(0.4)
			w.character.shoot()
		elif act == 2:
			w._interact()
			await _wait(0.4)
			w.hud.close_modal()
		elif act == 3:
			w.draw_weapon(rng.randf() < 0.5)
		_release_all()


func _job_walk() -> void:
	if w._dead:
		await _wait(1.0)
		return
	if w.mode == 0:
		if not _ok_ship() or w.hunting():
			await _wait(1.0)
			return
		w._enter_deck(ShipLayout.helm_pos(w.player_ship.prof) + Vector3(0.9, 0, -2.0), 0.0)
	await _wander(rng.randi_range(3, 10))


func _job_deck() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	var s: Ship = w.player_ship
	w._enter_deck(ShipLayout.helm_pos(s.prof) + Vector3(0.9, 0, -2.0), 0.0)
	var rooms: Array = ShipLayout.rooms(s.prof)
	if rooms.is_empty():
		return
	var room: Dictionary = rooms[rng.randi() % rooms.size()]
	var at := Vector3(0.9, ShipLayout.level_y(s.prof, int(room.level)), (float(room.z0) + float(room.z1)) * 0.5)
	w.character.enter_ship(s, at, "hold", 0.0)
	await _wait(0.5)
	w._interact()
	await _wait(0.4)
	w.hud.close_modal()
	await _wander(rng.randi_range(2, 6))


func _job_shop() -> void:
	if w._dead or not _ok_ship() or not w._boarding.is_empty() or w.hunting():
		await _wait(1.0)
		return
	var ports: Array = w.islands.filter(func(i: Island) -> bool: return i.has_port)
	var isl: Island = ports[rng.randi() % ports.size()]
	if w.mode == 0:
		w.player_ship.global_transform = w.mooring_for(isl, w.player_ship)
		w._do_land({"type": "port", "island": isl})
		await _wait(0.8)
	if w._dead or w._land_island == null or not w._land_island.has_port:
		return
	if rng.randf() < 0.5:
		w.shop_buy(Game.shop_ships()[rng.randi() % Game.shop_ships().size()].id)
		await _wait(0.5)
	# Ghé cảng thì mua đầy kho đạn như người chơi (AB1), kẻo các lượt đánh sau hết đạn không còn bắn.
	for kind: String in Ammo.ORDER:
		Ammo.buy(kind, 99999)
	for i in rng.randi_range(1, 5):
		match rng.randi() % 7:
			0:
				Economy.buy_upgrade("ship", Economy.SHIP_UPG_ORDER[rng.randi() % Economy.SHIP_UPG_ORDER.size()])
				w.refresh_player_ship()
			1:
				Economy.buy_upgrade("gear", Economy.GEAR_ORDER[rng.randi() % Economy.GEAR_ORDER.size()])
				w.apply_gear()
			2:
				var all: Array = Weapons.MELEE_ORDER + Weapons.GUN_ORDER
				var id: String = all[rng.randi() % all.size()]
				if not Game.arms_owned.has(id):
					Game.arms_owned.append(id)
				w.equip_weapon(id)
			3:
				if _ok_ship():
					Crew.hire(rng.randi_range(1, 30), w.player_ship.crew_max)
					w.on_crew_hired()
			4:
				Economy.add_res("rum", 5)
			5:
				w.shop_repair()
			6:
				w.open_crew_hire()
				w.hud._port._tab = ["market", "crew", "prisoners", "ship", "arms", "gear"][rng.randi() % 6]
				w.hud._port.refresh()
				w.hud.close_modal()
		await _wait(0.3)


func _job_travel() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	_open_sea()
	for e: Variant in w.enemies:
		if is_instance_valid(e) and e.global_position.distance_to(w.player_ship.global_position) < 700.0:
			e.queue_free()
	await _wait(0.5)
	var ports: Array = w.islands.filter(func(i: Island) -> bool: return i.has_port and Game.discovered.has(str(i.def["id"])))
	if ports.is_empty():
		return
	w.fast_travel_to(ports[rng.randi() % ports.size()])
	await _wait(2.5)


func _job_course() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	var isl: Island = w.islands[rng.randi() % w.islands.size()]
	w.map_set_course(isl.pier_end if isl.has_port else isl.position, 40.0)
	if w.course_goal == null:
		return
	w._enter_deck(ShipLayout.helm_pos(w.player_ship.prof) + Vector3(0.9, 0, -2.0), 0.0)
	await _wait(rng.randf_range(10.0, 60.0))
	if w.mode != 0 and _ok_ship() and rng.randf() < 0.5:
		w._enter_sail()
		await _wait(2.0)


func _job_die() -> void:
	if w._dead or w.hunting():
		await _wait(1.0)
		return
	if w.mode != 0 and rng.randf() < 0.6:
		w.character.hurt(9999.0, null, "sword")
	elif _ok_ship():
		w.player_ship.take_damage(999999.0, w.player_ship.global_position, null)
	await _wait(9.0)
	if w._dead:
		_flag("sau 9 giây vẫn chưa hồi sinh")


func _job_rest() -> void:
	if w._dead or not _ok_ship():
		await _wait(1.0)
		return
	if rng.randf() < 0.5:
		Game.sleep_ready = 0.0
		await w._sleep()
	else:
		Economy.add_res("rum", 8)
		w.feast()
	await _wait(3.0)


func _job_rescue() -> void:
	w.rescue_to_ship()
	await _wait(1.5)


func _job_weather() -> void:
	w.weather.call("set_state", ["clear", "cloudy", "rain", "storm", "fog"][rng.randi() % 5], rng.randf() < 0.5)
	w.daynight.call("set_hour", rng.randf() * 24.0)
	await _wait(2.0)


func _job_dive() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	_open_sea()
	w._enter_deck(ShipLayout.helm_pos(w.player_ship.prof) + Vector3(0.9, 0, -2.0), 0.0)
	await _wait(0.4)
	w.character.enter_water(w.player_ship.global_position + w.player_ship.right() * (w.player_ship.half_beam + 3.0) + Vector3(0, -1, 0), 0.0)
	Input.action_press(["crouch", "move_fwd", "jump"][rng.randi() % 3])
	await _wait(rng.randf_range(1.0, 5.0))
	_release_all()
	if rng.randf() < 0.3:
		w.character.attack()
	await _wait(1.0)
	w.rescue_to_ship()
	await _wait(1.0)


func _job_modal() -> void:
	match rng.randi() % 5:
		0:
			w.hud.toggle_map()
		1:
			w.hud.toggle_help()
		2:
			w.hud.open_pause()
		3:
			w.hud.open_prisoners()
		4:
			if w.quests != null:
				w.quests.call("open_journal") if w.quests.has_method("open_journal") else null
	await get_tree().process_frame
	await get_tree().process_frame
	w.hud.close_modal()
	Engine.time_scale = 1.0
	await _wait(0.5)


func _job_island() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	var wild: Array = w.islands.filter(func(i: Island) -> bool: return not i.has_port)
	var isl: Island = wild[rng.randi() % wild.size()]
	var a := rng.randf() * TAU
	for k in 12:
		w.player_ship.global_position = isl.position + Vector3(cos(a + k * 0.5), 0, sin(a + k * 0.5)) * (isl.radius + 30.0)
		w.player_ship.anchored = false
		w.player_ship.speed = 0.0
		await _wait(0.3)
		w._land_opt = w._compute_land_option()
		if not w._land_opt.is_empty() and w._land_opt.type == "beach":
			break
	if w._land_opt.is_empty() or w._land_opt.type != "beach":
		return
	var opt: Dictionary = w._land_opt
	w._do_land(opt)
	var q: Vector3 = (opt.point as Vector3) + (opt.dir as Vector3) * 8.0
	w.character.place(Vector3(q.x, w.terrain_height(q) + 0.5, q.z), atan2(-(opt.dir as Vector3).x, -(opt.dir as Vector3).z))
	await _wait(1.0)
	for i in rng.randi_range(2, 8):
		if w._dead or w.mode == 0:
			return
		var spots: Array = []
		for c: Dictionary in isl.chests:
			if is_instance_valid(c.node):
				spots.append((c.node as Node3D).global_position)
		for f: Variant in w._island_fighters:
			if is_instance_valid(f) and f.alive:
				spots.append(f.global_position + Vector3(0, 0, 1.6))
		for t: Dictionary in w.island_list(isl, "towers"):
			spots.append(t.base)
		if not spots.is_empty() and rng.randf() < 0.7:
			var at: Vector3 = spots[rng.randi() % spots.size()]
			w.character.place(at + Vector3(0, 0.5, 0), rng.randf() * TAU)
			await _wait(0.4)
			w._interact()
			await _wait(1.0)
		w.character.hp = maxf(w.character.hp, 50.0)
		await _wander(3)


func _job_climb() -> void:
	if w._dead or w.hunting():
		await _wait(1.0)
		return
	var ports: Array = w.islands.filter(func(i: Island) -> bool: return i.has_port)
	var isl: Island = ports[rng.randi() % ports.size()]
	if w.mode == 0:
		if not _ok_ship() or not w._boarding.is_empty():
			return
		w.player_ship.global_transform = w.mooring_for(isl, w.player_ship)
		w._do_land({"type": "port", "island": isl})
		await _wait(0.6)
	if w.mode == 0 or w._dead:
		return
	var tc := isl.surface_point(isl.town_center.x, isl.town_center.y)
	w.character.place(tc + Vector3(rng.randf_range(-35, 35), 2.0, rng.randf_range(-35, 35)), rng.randf() * TAU)
	await _wait(0.8)
	Input.action_press("move_fwd")
	Input.action_press("sprint")
	for i in rng.randi_range(4, 14):
		if rng.randf() < 0.4:
			Input.action_press("jump")
			await _wait(0.25)
			Input.action_release("jump")
		if rng.randf() < 0.15:
			Input.action_press("crouch")
			await _wait(0.25)
			Input.action_release("crouch")
		w.character.cam_yaw += rng.randf_range(-0.7, 0.7)
		await _wait(0.75)


func _job_hunt() -> void:
	if not _at_helm() or w.hunt == null:
		await _wait(1.0)
		return
	var z: Dictionary = Hunt.ZONES[rng.randi() % Hunt.ZONES.size()]
	w.player_ship.global_position = Vector3(z.pos.x, 0, z.pos.z)
	w.player_ship.speed = 0.0
	w.player_ship.sail_level = 0
	w.player_ship.sail_target = 0
	await _wait(1.0)
	var can: Dictionary = w.hunt.can_start()
	if can.is_empty():
		return
	w.hunt.start(can)
	for i in rng.randi_range(3, 20):
		if not w.hunting():
			break
		var keys: Array = ["move_fwd", "move_left", "move_right", "aim", "move_back"]
		Input.action_press(keys[rng.randi() % keys.size()])
		await _wait(rng.randf_range(0.5, 2.0))
		if rng.randf() < 0.5:
			w.hunt.charge_start()
			w.hunt.charge_release()
		_release_all()
		if w._dead:
			break
	var t := 0.0
	if w.hunting():
		w.hunt.return_to_ship()
	while w.hunting() and t < 60.0:
		await _wait(1.0)
		t += 1.0
		if w.hunting():
			# Đang chiếu cảnh thì bỏ qua, bảng chọn thì thôi săn, còn trên xuồng thì gọi về.
			w.hunt.scenes.skip()
			w.hunt.scenes.choose("stop")
			w.hunt.return_to_ship()
	if w.hunting():
		_flag("xuồng săn không về được tàu sau 60 giây")
	# Xuồng vỡ thì đang bơi: chờ thuỷ thủ lên hết, mình thì được đón về.
	t = 0.0
	while w.hunt.swim.running and t < 130.0:
		await _wait(1.0)
		t += 1.0
	if w.hunt.swim.running:
		_flag("bơi về sau khi vỡ xuồng quá 130 giây chưa xong")


func _job_quest() -> void:
	if w._dead or w.quests == null or w.hunting():
		await _wait(1.0)
		return
	var d: Dictionary = w.quests.data
	if w.mode == 0 and _ok_ship() and w._boarding.is_empty():
		var ports: Array = w.islands.filter(func(i: Island) -> bool: return i.has_port)
		var isl: Island = ports[rng.randi() % ports.size()]
		w.player_ship.global_transform = w.mooring_for(isl, w.player_ship)
		w._do_land({"type": "port", "island": isl})
		await _wait(0.8)
		for n: Node3D in isl.npcs:
			if str(n.get("role")) == "tavern":
				w.character.place(w.halls.inn.front_of(isl) + Vector3(0, 0.1, 0), 0.0)
				await _wait(0.5)
				w._interact()
				await _wait(0.4)
				w.hud.close_modal()
	if not (d.board as Array).is_empty() and rng.randf() < 0.8:
		w.quests.accept(d.board[rng.randi() % d.board.size()])
		w.hud.close_modal()
	if not (d.active as Array).is_empty():
		var q: Dictionary = d.active[rng.randi() % d.active.size()]
		var target: Dictionary = w.quests.target_of(q)
		if not target.is_empty() and w.mode != 0 and rng.randf() < 0.6:
			w.character.place((target.pos as Vector3) + Vector3(0, 0.5, 2.0), 0.0)
			await _wait(1.0)
			w._interact()
			await _wait(0.4)
			w.hud.close_modal()
			await _wander(3)
		elif rng.randf() < 0.25 and not bool(q.get("story", false)):
			w.quests.abandon(q)
	await _wait(1.0)


func _job_fort() -> void:
	if not _at_helm() or w.forts.is_empty():
		await _wait(1.0)
		return
	var f: Node3D = w.forts[rng.randi() % w.forts.size()]
	var a := rng.randf() * TAU
	w.player_ship.global_position = f.global_position + Vector3(cos(a), 0, sin(a)) * 330.0
	w.player_ship.global_position.y = 0.0
	w.player_ship.anchored = false
	for i in rng.randi_range(2, 8):
		if not _ok_ship() or w.mode != 0:
			break
		w._player_fire(rng.randi() % 2)
		for t: Variant in f.towers:
			if rng.randf() < 0.25 and t.alive:
				t.take_damage(rng.randf_range(40.0, 600.0), t.global_position, w.player_ship)
				break
		await _wait(rng.randf_range(1.0, 4.0))
	if _ok_ship() and rng.randf() < 0.5:
		_open_sea()


func _job_reload() -> void:
	if OS.get_environment("GM_NOSAVE") != "" or w._dead or not _ok_ship() or not w._boarding.is_empty() or w.hunting():
		await _wait(1.0)
		return
	var crew_n := Game.crew.size()
	var gold := Game.gold
	var arms: Array = Game.arms_owned.duplicate()
	Game.hp_frac = clampf(w.player_ship.hp / w.player_ship.max_hp, 0.05, 1.0)
	Game.save_game()
	Game.reset()
	Game.load_game()
	if Game.crew.size() != crew_n:
		_flag("lưu / tải mất thuỷ thủ")
	if Game.gold != gold:
		_flag("lưu / tải sai vàng")
	if Game.arms_owned.size() != arms.size():
		_flag("lưu / tải mất vũ khí")
	w.refresh_player_ship()
	w.apply_gear()
	w._enter_sail()
	await _wait(1.0)


func _job_mates() -> void:
	if w._dead or w.hunting() or not _ok_ship():
		await _wait(1.0)
		return
	var ids: Array = Mates.LIST.keys()
	var id: String = ids[rng.randi() % ids.size()]
	match rng.randi() % 5:
		0:
			Mates.recruit(id)
		1:
			Mates.add_shards(id, rng.randi_range(1, 30))
			Mates.unlock_with_shards(id)
			Mates.star_up(id)
		2:
			if Mates.owned(id):
				Game.mate = id
				Mates.level_up(id)
				w.on_mate_changed()
		3:
			w.open_mates(["mine", "shards", "tavern"][rng.randi() % 3])
			await get_tree().process_frame
			w.hud.close_modal()
		4:
			var g: Ship = w.spawn_general()
			if g != null and _at_helm() and rng.randf() < 0.7:
				g.global_position = w.player_ship.global_position + w.player_ship.right() * 120.0
				w.toggle_combat()
				for i in rng.randi_range(1, 4):
					w._player_fire(1)
					await _wait(2.0)
				if is_instance_valid(g) and rng.randf() < 0.5:
					g.take_damage(99999.0, g.global_position, w.player_ship)
	await _wait(1.0)


func _job_actions() -> void:
	if not _at_helm():
		await _wait(1.0)
		return
	_fleet_poke()
	if rng.randf() < 0.4 and w.swivels.size() == 4:
		var sw: Node3D = w.swivels[rng.randi() % 4]
		w._enter_deck(sw.position + Vector3(-float(sw.get("side")) * 0.8, 0.05, 0), 0.0)
		await _wait(0.4)
		w.man_swivel(w.swivel_near())
		w.toggle_combat()
		for k in rng.randi_range(1, 3):
			w.swivel_fire()
			await _wait(rng.randf_range(0.2, 2.0))
		if rng.randf() < 0.5:
			w.leave_swivel()
		w._enter_sail()
		if w.swivel_at >= 0:
			await _wait(0.2)
			if w.swivel_at >= 0:
				_flag("rời bánh lái rồi mà còn đứng súng quay")
	w.toggle_combat()
	if rng.randf() < 0.5:
		Economy.buy_upgrade("ship", "phao")
		w.cycle_ammo()
	if rng.randf() < 0.5:
		w.drop_barrel()
		w._player_fire(rng.randi() % 2)
	for a: String in ["jump", "spy"]:
		Input.action_press(a)
		await _wait(rng.randf_range(0.3, 2.0))
		if rng.randf() < 0.5:
			w._player_fire(rng.randi() % 2)
		Input.action_release(a)
	if rng.randf() < 0.4:
		w._plunder = {"reward": rng.randi_range(100, 4000), "faction": "pirate", "tier": 2}
		w.hud.open_plunder()
		await _wait(0.3)
		if rng.randf() < 0.5:
			w.hud.close_modal()
		else:
			w.plunder_choose(["repair", "loot", "quiet"][rng.randi() % 3])
	await _wait(1.0)
	if is_instance_valid(w.player_ship) and w.player_ship.bracing:
		await _wait(0.5)
		if w.player_ship.bracing and not Input.is_action_pressed("jump"):
			_flag("thả phím rồi mà tàu còn đang nấp")


func _fleet_poke() -> void:
	if rng.randf() < 0.25 and is_instance_valid(w.player_ship):
		w.weather.call("set_state", "storm" if rng.randf() < 0.8 else "clear", true)
		if rng.randf() < 0.5:
			w.spawn_spout(w.player_ship.global_position + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)))
		else:
			w.spawn_wave()
	if rng.randf() < 0.4:
		Game.add_gold(8000)
		if Home.build(Home.ORDER[rng.randi() % 4]):
			w.home_island().build_home()
		Home.tick(rng.randf_range(10.0, 900.0))
		Home.collect()
	if Game.fleet.size() < 3:
		Fleet.add(rng.randi_range(0, 8))
	if not Game.fleet.is_empty():
		var i := rng.randi() % Game.fleet.size()
		if rng.randf() < 0.7:
			Fleet.send(i, Fleet.MISSION_ORDER[rng.randi() % 3])
		else:
			Fleet.sell(i)
	Fleet.tick(rng.randf_range(10.0, 700.0), rng)


# ---------- Soát ----------

func _check() -> void:
	if Game.gold < 0:
		_flag("vàng âm")
	for kind: String in Ammo.ORDER:
		if Ammo.count(kind) < 0:
			_flag("số đạn âm (%s)" % kind)
	if Game.morale < 0.0 or Game.morale > 100.0:
		_flag("nhuệ khí ngoài 0..100")
	var s: Variant = w.player_ship
	if Game.mate != "" and not Mates.owned(Game.mate):
		_flag("đang mang thuyền phó chưa chiêu mộ")
	if w.mate_node != null and is_instance_valid(w.mate_node) and is_instance_valid(s) and w.mate_node.ship != s and w._boarding.is_empty() and not w._dead:
		_flag("thuyền phó đứng ở tàu khác")
	if w.hunting() and is_instance_valid(s) and w.hunt.boat != null and w.hunt.boat.global_position.distance_to(s.global_position) > 700.0:
		_flag("đang săn mà tàu mẹ cách xuồng hơn 700 m")
	if is_instance_valid(s) and not w._dead and not w.hunting() and w.mode == 0 and w.hud.modal == "" and w.ship_cam.current == false:
		_flag("đang cầm lái mà camera không phải camera tàu")
	if not is_instance_valid(s):
		if not w._dead:
			_flag("mất tàu mà không ở trạng thái chết")
		return
	if not (is_finite(s.global_position.x) and is_finite(s.global_position.z) and is_finite(s.speed) and is_finite(s.yaw_rate)):
		_flag("vị trí / tốc độ tàu không phải số")
	if Game.edge_dist(s.global_position) > Game.WORLD_RADIUS + 400.0:
		_flag("tàu ra ngoài hải đồ")
	if absf(s.global_position.y) > 1.0:
		_flag("tàu rời mặt nước")
	var p: Vector3 = w.character.global_position
	if w.mode != 0:
		if not is_finite(p.x):
			_flag("vị trí người không phải số")
		elif p.y < -60.0:
			_flag("người rơi xuyên đáy biển")
		if w.character.ship != null and w.character.level == "deck":
			var lp: Vector3 = w.character.local
			if absf(lp.x) > w.character.ship.half_beam + 1.0 or absf(lp.z) > w.character.ship.half_len + 2.0:
				_flag("người đứng ngoài boong tàu")
	if w._boarding.is_empty() and not w._dead and not s.sinking:
		var alive := 0
		for c: Variant in s.crew:
			if is_instance_valid(c) and c.alive:
				alive += 1
		if alive != Game.crew.size():
			_flag("số thuỷ thủ hiện trên tàu khác danh sách (%s)" % ("thừa" if alive > Game.crew.size() else "thiếu"))
		if Game.crew.size() > s.crew_max:
			_flag("thuỷ thủ quá số chỗ")
		if s.boarded:
			_flag("hết áp mạn mà tàu còn kẹt trạng thái boarded")
	if w.combatants.size() > 600:
		_flag("danh sách người đánh nhau phình to")
	if get_tree().get_node_count() > 60000:
		_flag("số node phình to")
	if Engine.time_scale < 0.99 and w.hud.modal == "":
		_flag("thời gian bị đứng sau khi đóng bảng")
