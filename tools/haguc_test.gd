extends RefCounted
## AN2: kéo lính ngã khỏi mép vách, qua lan can tàu, vào bụi rậm (scripts/silent_kill.gd). GM_SCENE=haguc [GM_PART=mep,man,bui]
## [GM_SHOT=<file.png>, chạy có cửa sổ: chụp từng nhịp].

static var bad := 0


static func _ok(c: bool, what: String) -> void:
	print("HAGUC ", "ok   " if c else "SAI  ", what)
	if not c:
		bad += 1


static func run(w: Node) -> void:
	bad = 0
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	w.player_ship.anchored = true
	w.character.hp = 99999.0
	var parts := OS.get_environment("GM_PART")
	if parts == "" or "mep" in parts:
		await _ledge(w)
	if parts == "" or "bui" in parts:
		await _bush(w)
	if parts == "" or "man" in parts:
		await _rail(w)
	print("HAGUC ", "OK" if bad == 0 else "FAIL %d" % bad)
	w.get_tree().quit()


## Camera đứng chếch bên cạnh nhìn vào at.
static func _cam(w: Node, from: Vector3, at: Vector3) -> Camera3D:
	if OS.get_environment("GM_SHOT") == "":
		return null
	var cam := Camera3D.new()
	cam.fov = 50.0
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.current = true
	w.hud.visible = false
	return cam


## Chờ tới giây T của động tác, chụp từng nhịp.
static func _watch(w: Node, name_: String, total: float) -> void:
	var t := 0.0
	var i := 0
	while t < total:
		await w._wait(0.14)
		t += 0.14
		if OS.get_environment("GM_SHOT") != "" and i < 12:
			await w._shot("%s_%02d" % [name_, i])
		i += 1


static func _uncam(w: Node, cam: Camera3D) -> void:
	if cam == null:
		return
	w.hud.visible = true
	w.character.camera.current = true
	cam.queue_free()


static func _ledge(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var done := 0
	var tried := 0
	for id: String in ["vong_hai", "da_xam", "ghenh_da", "thach_ban", "cot_buom"]:
		for isl: Island in w.islands:
			if str(isl.def["id"]) != id or done >= 3:
				continue
			for h: Array in isl.holds:
				if done >= 3 or tried > 60:
					break
				tried += 1
				var c: Vector3 = h[0]
				if not await _hang(w, isl, c):
					continue
				var n := ch._wall_n
				var ledge := ch._find_ledge(ch.global_position + Vector3(0, 1.1, 0) - n * 0.3, n, ch.global_position.y + 2.6)
				var top: Vector3 = ledge["pos"]
				var g: Fighter = Fighter.spawn(w, w, top - n * 0.45, "enemy", "pirate")
				w._island_fighters.append(g)
				g.rotation.y = atan2(-n.x, -n.z)
				await w._wait(0.25)
				w._update_foot()
				if (w._pull as Dictionary).is_empty():
					g.hurt(9999.0, null, "stealth")
					w._clear_island_fighters()
					continue
				done += 1
				var right := Vector3(n.z, 0, -n.x)
				var cam := _cam(w, top + n * 5.0 + right * 3.5 + Vector3(0, 0.6, 0), top + Vector3(0, -0.7, 0))
				var at0 := ch.global_position
				w._interact()
				var clash := 9.0
				for i in 18:
					await w._wait(0.05)
					if g.flung and float(g.get("hp")) <= 0.0:
						clash = minf(clash, Vector2(g.global_position.x - ch.global_position.x, g.global_position.z - ch.global_position.z).length())
					if OS.get_environment("GM_SHOT") != "" and i % 2 == 0:
						await w._shot("mep%d_%02d" % [done, i])
				await _watch(w, "mep%d_roi" % done, 2.6)
				_uncam(w, cam)
				var gp := g.global_position if is_instance_valid(g) else Vector3.ZERO
				var gy: float = w.terrain_height(gp)
				_ok(not g.alive and not g.flung, "mep %s: lính chết, đã nằm yên" % id)
				_ok(top.y - gp.y > 1.2 and absf(gp.y - gy) < 0.25, "mep %s: rơi %.1f m, cách đất %.2f" % [id, top.y - gp.y, gp.y - gy])
				_ok(clash > 0.6, "mep %s: người rơi cách mình ít nhất %.2f m" % [id, clash])
				_ok(ch.level == "wall" and ch.global_position.distance_to(at0) < 0.15, "mep %s: mình vẫn bám tại chỗ" % id)
				w._clear_island_fighters()
	_ok(done > 0, "thử được %d mép (%d chỗ)" % [done, tried])
	if ch.level == "wall":
		ch._drop_off(Vector3.ZERO)


## Bám vách quanh c rồi leo tới khi mép vừa tầm với. Trả về false nếu chỗ này không có mép.
static func _hang(w: Node, isl: Island, c: Vector3) -> bool:
	var ch: PlayerCharacter = w.character
	if ch.level == "wall":
		ch._drop_off(Vector3.ZERO)
	w._do_land({"type": "beach", "island": isl, "point": c})
	for k in 24:
		var a := TAU * k / 8.0
		var r := 1.2 + 1.2 * (k / 8)
		var p := Vector3(c.x + sin(a) * r, 0, c.z + cos(a) * r)
		p.y = w.terrain_height(p) + 0.05
		ch.place(p, 0.0)
		await w._wait(0.05)
		if not ch._try_wall_start(Vector3(-sin(a), 0, -cos(a)), false):
			continue
		for i in 60:
			var n := ch._wall_n
			var ledge := ch._find_ledge(ch.global_position + Vector3(0, 1.1, 0) - n * 0.3, n, ch.global_position.y + 2.6)
			if not ledge.is_empty():
				var up: float = (ledge["pos"] as Vector3).y - ch.global_position.y
				if up < 2.4 and ch.global_position.y - float(w.terrain_height(ch.global_position + n * 1.2)) > 0.8:
					Input.action_release("move_fwd")
					await w._wait(0.2)
					return ch.level == "wall" and up > 1.0
			if ch.level != "wall":
				break
			Input.action_press("move_fwd")
			await w._wait(0.05)
		Input.action_release("move_fwd")
		if ch.level == "wall":
			ch._drop_off(Vector3.ZERO)
	return false


static func _bush(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var n := 0
	for isl: Island in w.islands:
		if isl.bushes.is_empty() or n >= 2:
			continue
		var b: Dictionary = isl.bushes[0]
		var c: Vector3 = b["pos"]
		n += 1
		w._do_land({"type": "beach", "island": isl, "point": c})
		w._clear_island_fighters()
		ch.place(Vector3(c.x, w.terrain_height(c) + 0.1, c.z), 0.0)
		await w._wait(0.4)
		w._clear_island_fighters()
		ch.crouching = true
		var out := Vector3.RIGHT
		for k in 8:
			var d := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
			var q := c + d * 6.0
			if absf(float(w.terrain_height(q)) - c.y) < 0.8 and isl.clear_at(Vector2(q.x - isl.position.x, q.z - isl.position.z), 0.5):
				out = d
				break
		# Lính đứng xa, huýt sáo gọi tới sát bụi.
		var far := c + out * 9.0
		far.y = w.terrain_height(far)
		var g: Fighter = Fighter.spawn(w, w, far, "enemy", "pirate")
		w._island_fighters.append(g)
		g.rotation.y = atan2(-out.x, -out.z)
		await w._wait(0.4)
		w._whistle()
		var t := 0.0
		while t < 14.0 and (w._pull as Dictionary).is_empty():
			await w._wait(0.1)
			t += 0.1
		_ok(not (w._pull as Dictionary).is_empty() and g.state != "combat", "bui %d: huýt sáo, lính tới sát bụi sau %.1f s (%s, nghi %.2f)" % [n, t, g.state, g.meter])
		if (w._pull as Dictionary).is_empty():
			w._clear_island_fighters()
			continue
		var side := Vector3(out.z, 0, -out.x)
		var cam := _cam(w, c + side * 4.6 + out * 2.0 + Vector3(0, 2.6, 0), c + out * 0.8 + Vector3(0, 0.6, 0))
		w._interact()
		var near := 9.0
		for i in 22:
			await w._wait(0.05)
			near = minf(near, Vector2(g.global_position.x - ch.global_position.x, g.global_position.z - ch.global_position.z).length())
			if OS.get_environment("GM_SHOT") != "" and i % 2 == 0:
				await w._shot("bui%d_%02d" % [n, i])
		await w._wait(1.4)
		_uncam(w, cam)
		_ok(not g.alive and not g.flung and w.in_bush(g.global_position), "bui %d: lính chết, nằm trong bụi (cách tâm %.1f m, bụi %.1f m)" % [n, Vector2(g.global_position.x - c.x, g.global_position.z - c.z).length(), float(b["radius"])])
		_ok(near > 0.5, "bui %d: lúc bị lôi cách mình ít nhất %.2f m" % [n, near])
		_ok(ch.crouching and ch.in_bush, "bui %d: mình vẫn cúi trong bụi" % n)
		# Đồng bọn đi ngang không thấy xác.
		var s2 := c + out * 5.0
		s2.y = w.terrain_height(s2)
		var seer: Fighter = Fighter.spawn(w, w, s2, "enemy", "pirate")
		w._island_fighters.append(seer)
		seer.rotation.y = atan2(-out.x, -out.z)
		await w._wait(2.5)
		_ok(seer.state == "idle", "bui %d: đồng bọn nhìn vào bụi không thấy xác (%s)" % [n, seer.state])
		w._clear_island_fighters()
	ch.crouching = false


static func _rail(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var at: Vector3 = w.islands[0].position + Vector3(0, 0, -900)
	w._enter_sail()
	w.player_ship.global_position = at + Vector3(90, 0, 0)
	w.player_ship.anchored = true
	var e: Ship = (load("res://scripts/coast_test.gd") as Script).call("_pirate", w, at, 1, 500.0)
	(e.get_meta("ai") as Node).set_physics_process(false)
	e.anchored = true
	e.sail_level = 0
	e.speed = 0.0
	await w._wait(1.0)
	w.mode = w.Mode.FOOT
	w.character.set_active(true)
	for side: float in [1.0, -1.0]:
		var p: Dictionary = e.prof
		var lt := ShipLayout.ladder_near(p, 0.5)
		var rail: float = ShipBuilder.deck_y(p, lt) + float(p.bul)
		ch._start_hull(e, lt, rail - 1.85, side)
		ch.cam_yaw = ch.yaw + PI      # camera ở ngoài mạn, không nằm trong thân tàu
		await w._wait(0.4)
		var g: Fighter = null
		for f_v: Variant in e.crew:
			if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).trav.is_empty() and ShipLayout.deck_of(p, (f_v as Fighter).position) == 0:
				g = f_v
				break
		if g == null:
			_ok(false, "man: tàu địch không có ai trên boong")
			return
		g._release_spot()
		g.route = []
		g.state = "idle"
		var z: float = ch.local.z + 0.4
		var gx := side * (ShipLayout.deck_half_width(p, z) - 0.6)
		g.position = Vector3(gx, ShipLayout.floor_y(p, gx, z), z)
		await w._wait(0.05)
		w._update_foot()
		_ok(not (w._pull as Dictionary).is_empty(), "man %d: mời kéo lính qua lan can (%s)" % [int(side), g.state])
		if (w._pull as Dictionary).is_empty():
			continue
		var base := ch.global_position
		var b := e.visual.global_basis
		var cam := _cam(w, base + b.x * side * 5.5 + b.z * 4.5 + Vector3(0, 2.2, 0), base + Vector3(0, 1.3, 0))
		w._interact()
		var clash := 9.0
		for i in 26:
			await w._wait(0.05)
			if not g.alive:
				clash = minf(clash, Vector2(g.global_position.x - ch.global_position.x, g.global_position.z - ch.global_position.z).length())
			if OS.get_environment("GM_SHOT") != "" and i % 2 == 0:
				await w._shot("man%s_%02d" % ["P" if side > 0.0 else "T", i])
		await w._wait(1.5)
		_uncam(w, cam)
		_ok(not g.alive and g.ship == null and g.global_position.y < 0.0, "man %d: lính rơi xuống nước (y %.1f)" % [int(side), g.global_position.y])
		_ok(clash > 0.6, "man %d: người rơi cách mình ít nhất %.2f m" % [int(side), clash])
		_ok(ch.level == "hull", "man %d: mình vẫn bám mạn (%s)" % [int(side), ch.level])
		var calm := 0
		var fight := 0
		for f_v: Variant in e.crew:
			if is_instance_valid(f_v) and (f_v as Fighter).alive:
				if (f_v as Fighter).state == "combat":
					fight += 1
				else:
					calm += 1
		print("HAGUC      tàu còn %d người yên, %d vào trận" % [calm, fight])
