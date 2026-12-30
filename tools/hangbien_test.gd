extends RefCounted
## Hang buôn lậu dưới nước (AM3): GM_SCENE=hangbien. Người bơi thật (bấm phím) từ mặt biển lặn vào hầm chính, thở ở túi khí, trồi lên ao,
## lội lên kho, mở rương, rồi ra bằng hầm phụ. GM_PART="anh" = chụp ảnh (cần -w, GM_SHOT). In "HANGBIEN OK" hoặc "HANGBIEN FAIL".

static var bad: Array = []
static var w: Node


static func ok(cond: bool, text: String) -> void:
	print("HANGBIEN ", "ok   " if cond else "LỖI  ", text)
	if not cond:
		bad.append(text)


static func run(world: Node) -> void:
	w = world
	bad = []
	w._test_ship()
	w.weather.call("set_state", "clear", true)
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	w.player_ship.global_position = Vector3(600, 0, -1200)
	w.player_ship.anchored = true
	await w._wait(0.5)
	if OS.get_environment("GM_PART") == "anh":
		await _photos()
		w.get_tree().quit()
		return
	w._enter_deck(Vector3.ZERO, 0.0)
	await w._wait(0.3)
	ok(SmugglerCave.all.size() == SmugglerCave.CAVES.size(), "có %d hang" % SmugglerCave.all.size())
	for c: SmugglerCave in SmugglerCave.all:
		await _one(c)
	(w.sea_floor as SeaFloor).force = false
	ok(SmugglerCave.step_ms < 20.0, "bày kho: bước lâu nhất %.1f ms (mỗi khung một bước)" % SmugglerCave.step_ms)
	print("HANGBIEN OK" if bad.is_empty() else "HANGBIEN FAIL: %d lỗi" % bad.size())
	for b: String in bad:
		print("  - ", b)
	w.get_tree().quit()


static func _one(c: SmugglerCave) -> void:
	var id := str(c.def["id"])
	var fl: SeaFloor = w.sea_floor
	var gap := INF
	for s: Dictionary in w.DIVE_SITES:
		gap = minf(gap, Vector2(c.position.x - float(s["x"]), c.position.z - float(s["z"])).length() - float(s["radius"]))
	ok(gap > 40.0, "%s ở %s, cách điểm lặn gần nhất %.0f m" % [id, c.position.snapped(Vector3.ONE), gap])
	# Từ tàu (không ai ở gần) thì mỏm đá là đất đặc: tàu không tưởng giữa hòn đá là nước sâu.
	c._near = false
	ok(w.terrain_height(c.position) > 1.0, "%s: tàu thấy đá đặc (%.1f m)" % [id, w.terrain_height(c.position)])
	for isl: Island in w.islands:
		if isl is BigIsle and isl.near(c.position, 300.0):
			(isl as BigIsle).ensure_built()
			(isl as BigIsle).terrain.prepare(Vector2(c.position.x - isl.position.x, c.position.z - isl.position.z))
	fl.prepare(c.position)
	var deep := -99.0
	for m: Vector3 in [SmugglerCave.MOUTH, SmugglerCave.MOUTH2]:
		for o: float in [2.0, 5.0, 9.0]:
			var q := c.to_global(m + Vector3(0, 0, o) if m == SmugglerCave.MOUTH else m - Vector3(o, 0, -o * 0.3))
			deep = maxf(deep, fl.at(q.x, q.z))
	ok(deep < -9.8, "%s: đáy trước hai miệng hầm không lấp cửa (cao nhất %.1f m)" % [id, deep])
	var ch: CharacterBody3D = w.character
	var start := c.to_global(SmugglerCave.MOUTH + Vector3(0, 6.0, 7.0))
	ch.enter_water(start, 0.0)
	ch.global_position = start
	ch.set("breath", 1.0)
	ch.set("hp", 100.0)
	await w._wait(0.6)
	var low := 1.0
	var t0 := Time.get_ticks_msec()
	for q2: Vector3 in [SmugglerCave.MOUTH + Vector3(0, 0, 2.0), Vector3(-1.0, -7.4, 19.0), Vector3(0.6, -7.1, 15.5)]:
		await _swim(c, q2, 9.0)
		low = minf(low, float(ch.get("breath")))
	var at := c.to_local(ch.global_position)
	ok(at.distance_to(Vector3(0.6, -8.0, 15.5)) < 1.6, "%s: bơi lọt hầm chính (tới %s)" % [id, at.snapped(Vector3.ONE * 0.1)])
	# Túi khí
	await _swim(c, SmugglerCave.POCKET + Vector3(0, -0.5, 0), 4.0)
	ch.set("breath", 0.4)
	Input.action_press("jump")
	await w._wait(2.0)
	Input.action_release("jump")
	ok(float(ch.get("breath")) > 0.55, "%s: ngoi vào túi khí giữa hầm thì thở được (0,40 -> %.2f)" % [id, float(ch.get("breath"))])
	for q3: Vector3 in [Vector3(0.9, -6.8, 13.0), Vector3(1.5, -5.0, 9.0), Vector3(1.0, -2.6, 5.0)]:
		# Vừa bơi vừa tì đầu lên trần hầm: vẫn phải đi tiếp được.
		Input.action_press("jump")
		await _swim(c, q3 + Vector3(0, 0.6, 0), 1.5)
		Input.action_release("jump")
		await _swim(c, q3, 7.0)
	Input.action_press("jump")
	await w._wait(2.5)
	Input.action_release("jump")
	at = c.to_local(ch.global_position)
	ok(not bool(ch.get("underwater")) and c.inside(ch.global_position + Vector3(0, 1.6, 0)), "%s: trồi lên ao trong hang (%s)" % [id, at.snapped(Vector3.ONE * 0.1)])
	# Lội lên kho
	await _swim(c, Vector3(0.5, 2.7, -5.0), 14.0, false)
	at = c.to_local(ch.global_position)
	ok(str(ch.get("level")) == "land" and at.y > 1.9 and at.z < -1.5, "%s: đi bộ lên nền kho khô (%s, %s)" % [id, at.snapped(Vector3.ONE * 0.1), ch.get("level")])
	ok(c._inside != null and c._inside.get_child_count() > 14, "%s: kho có đồ (%d món)" % [id, c._inside.get_child_count() if c._inside != null else 0])
	# Đồ đứng trên nền, không lún, không lơ lửng, không cái nào lấn cái nào
	var off := 0.0
	for n: Node in c._inside.get_children():
		if n is StaticBody3D and (n as Node3D).position.y > 1.0:
			var p := (n as Node3D).position
			var h := c._floor(p.x, p.z)
			if p.y < h + 0.35:
				off = maxf(off, absf(p.y - h))
	ok(off < 0.15, "%s: đồ đặt đúng nền (lệch lớn nhất %.2f m)" % [id, off])
	# Rương
	if not c.chest.is_empty():
		var cp := (c.chest["node"] as Node3D).global_position
		await _swim(c, c.to_local(cp), 9.0, false, 1.5)
		var opts := SmugglerCave.foot_options(ch.global_position)
		ok(opts.size() == 1 and float(opts[0][0]) < 2.0, "%s: tới được rương (cách %.1f m)" % [id, float(opts[0][0]) if opts.size() == 1 else -1.0])
		var g0: int = Game.gold
		c.open_chest()
		ok(Game.gold == g0 + int(c.def["gold"]) and Game.chests_opened.has(id), "%s: mở rương được %d vàng, nhớ trong save" % [id, Game.gold - g0])
		Game.chests_opened.erase(id)
	# Ra bằng hầm phụ
	await _swim(c, Vector3(0.0, 0.0, 1.5), 10.0, false)
	for q4: Vector3 in [Vector3(-3.0, -1.5, 3.0), Vector3(-8.5, -2.0, 3.0), Vector3(-13.0, -3.9, 4.5), Vector3(-17.5, -5.0, 5.5), Vector3(-23.0, -5.5, 7.5), Vector3(-29.0, -5.6, 9.0)]:
		await _swim(c, q4, 8.0)
	at = c.to_local(ch.global_position)
	ok(at.x < -26.0, "%s: ra được bằng hầm phụ (%s) sau %.0f giây" % [id, at.snapped(Vector3.ONE * 0.1), (Time.get_ticks_msec() - t0) / 1000.0])
	# Không sinh vật nào nằm trong đá
	fl.fauna.fill(ch.global_position)
	await w._wait(1.0)
	var stuck := 0
	var seen := 0
	for s2: SeaFauna.School in fl.fauna.schools:
		for i in range(0, s2.n, 3):
			seen += 1
			stuck += int(_in_rock(c, s2.fish_pos(i)))
	for k: SeaFauna.Critter in fl.fauna.critters:
		seen += 1
		stuck += int(_in_rock(c, k.global_position))
	ok(stuck == 0, "%s: không con nào trong mỏm đá (%d / %d)" % [id, stuck, seen])
	w._enter_deck(Vector3.ZERO, 0.0)
	await w._wait(0.4)


static func _in_rock(c: SmugglerCave, p: Vector3) -> bool:
	var l := c.to_local(p)
	var k := c._cell(l)
	return k >= 0 and c._top[k] > -90.0 and l.y < c._top[k] and not c.inside_local(l) and absf(l.x) < 16.0 and absf(l.z) < 12.0


## Bấm phím tiến, máy quay nhìn về đích; q là chỗ của ngực (khi bơi) hoặc của chân (khi đi bộ), cục bộ theo hang.
static func _swim(c: SmugglerCave, q: Vector3, secs: float, dive := true, stop := 0.7) -> void:
	var ch: CharacterBody3D = w.character
	var p := c.to_global(q) - (Vector3(0, 0.9, 0) if dive else Vector3.ZERO)
	Input.action_press("move_fwd")
	var t := 0.0
	var last := ch.global_position
	var still := 0.0
	while t < secs:
		still = 0.0 if ch.global_position.distance_to(last) > 0.02 else still + 1.0 / 60.0
		last = ch.global_position
		if still > 1.5:
			still = -99.0
			var hits: Array = []
			for i in ch.get_slide_collision_count():
				var kc := ch.get_slide_collision(i)
				hits.append([(kc.get_collider() as Node).name, c.global_basis.inverse() * kc.get_normal(), c.to_local(kc.get_position())])
			print("HANGBIEN   kẹt ở ", c.to_local(last), " muốn tới ", q, " trạng thái ", ch.get("level"), " vận tốc ", ch.velocity, " chạm ", hits)
		var d: Vector3 = p - ch.global_position
		if (d.length() if dive else Vector2(d.x, d.z).length()) < stop:
			break
		if dive and not bool(ch.get("underwater")) and d.y < -0.4:
			Input.action_press("crouch")
		else:
			Input.action_release("crouch")
		ch.set("cam_yaw", atan2(-d.x, -d.z))
		ch.set("cam_pitch", asin(clampf(d.normalized().y, -1.0, 1.0)) if dive else 0.0)
		await w.get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release("move_fwd")
	Input.action_release("crouch")


static func _photos() -> void:
	w.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 72.0
	cam.near = 0.05
	cam.far = 3000.0
	w.add_child(cam)
	cam.current = true
	var fl: SeaFloor = w.sea_floor
	var c: SmugglerCave = SmugglerCave.all[0]
	for isl: Island in w.islands:
		if isl is BigIsle and isl.near(c.position, 300.0):
			(isl as BigIsle).ensure_built()
			(isl as BigIsle).terrain.prepare(Vector2(c.position.x - isl.position.x, c.position.z - isl.position.z))
	fl.prepare(c.position)
	fl.force = false
	var shots := [
		["hang_ngoai", Vector3(20, 9, 62), Vector3(0, 3, 0), 11.0], ["hang_mieng", Vector3(3.0, -7.0, 40.0), Vector3(-2.0, -7.6, 24.0), 11.0],
		["hang_ham", Vector3(-1.2, -7.2, 21.5), Vector3(0.8, -6.6, 13.0), 11.0], ["hang_len", Vector3(1.4, -4.2, 8.5), Vector3(0.6, 0.5, 0.0), 11.0],
		["hang_ao", Vector3(2.0, 1.1, 6.6), Vector3(-0.5, 2.4, -6.0), 11.0], ["hang_kho", Vector3(3.0, 4.5, -2.2), Vector3(-6.0, 3.0, -6.5), 11.0],
		["hang_ra", Vector3(0.0, 4.6, -7.0), Vector3(0.5, 0.0, 6.0), 11.0], ["hang_dem", Vector3(3.0, 4.5, -2.2), Vector3(-6.0, 3.0, -6.5), 23.0]]
	var only := OS.get_environment("GM_ONLY")
	for s: Array in shots:
		if only != "" and not Array(only.split(",")).any(func(p: String) -> bool: return str(s[0]).begins_with(p)):
			continue
		w.daynight.call("set_hour", float(s[3]))
		cam.global_position = c.to_global(s[1])
		cam.look_at(c.to_global(s[2]))
		# Người đứng ngoài khung, đủ gần để hang bày đồ.
		w.character.place(c.to_global(Vector3(-2.0, 2.8, -8.0)), 0.0)
		w.mode = w.Mode.FOOT
		fl.force = cam.global_position.y < 0.0
		await w._wait(2.6)
		cam.current = true
		await w._shot(s[0])
		print("HANGBIEN ", s[0], " gọi vẽ=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " tam giác=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), "k")
	print("HANGBIEN ANH OK")
