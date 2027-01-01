extends RefCounted
## Kịch bản GM_SCENE=chua: trạm xá (AA5) và sửa pháo trong điều kiện chơi thật (AA6). GM_SHIP=<mã tàu>,
## GM_SHOT=<file.png> (chạy có cửa sổ) để chụp ảnh. Cuối in "CHUA OK" hoặc "CHUA FAIL [...]".

var world: Node
var bad: Array = []


static func run(w: Node) -> void:
	var t = new()
	t.world = w
	await t._run()


## Chờ sec giây trong game, biển luôn trống (tàu địch lảng vảng bắn vào thì không đo được).
func _wait(sec: float) -> void:
	var left := sec
	while left > 0.0:
		for e: Node in world.enemies:
			if is_instance_valid(e):
				e.queue_free()
		world.enemies.clear()
		await world.get_tree().create_timer(minf(1.0, left)).timeout
		left -= 1.0


func _check(ok: bool, what: String) -> void:
	print("  ", "ok  " if ok else "SAI ", what)  # no-tr
	if not ok:
		bad.append(what)


## Mỗi cỡ tàu: đủ giường, chỗ đứng cạnh giường đi tới được, không đồ vật nào lấn giường.
func _beds() -> void:
	Game.add_gold(9999999)
	var only := OS.get_environment("GM_SHIPS")
	for spec: Dictionary in Game.SHIPS:
		if only != "" and not only.split(",").has(str(spec.id)):
			continue
		if str(spec.id) != Game.current:
			if bool(spec.get("sea_only", false)):      # xưởng không bán: đặt thẳng
				await world._b2_reset(str(spec.id))
			else:
				world.shop_buy(str(spec.id))
		await _wait(0.3)
		var s: Ship = world.player_ship
		var p: Dictionary = s.prof
		var cots := Infirmary.cots(s)
		var reach := 0
		var clash := 0
		for c: Dictionary in cots:
			var path: Array = world._ship_path(ShipLayout.hold_entry(p), func(v: Vector3) -> bool:
				return absf(v.y - (c.stand as Vector3).y) < 0.3 and Vector2(v.x - (c.stand as Vector3).x, v.z - (c.stand as Vector3).z).length() < 0.35)
			reach += 0 if path.is_empty() else 1
			# Đồ khác (không phải bốn vòng của chính giường) lấn vào chỗ người nằm.
			for a: Dictionary in s.built.get("footprints", []):
				var lo: Vector3 = a.lo
				var hi: Vector3 = a.hi
				var lie_y: float = (c.lie as Vector3).y
				if int(a.l) != int(c.level) or hi.y < lie_y + 0.05 or lo.y > lie_y + 0.5:
					continue
				if lo.x < float(c.x) + 0.35 and hi.x > float(c.x) - 0.35 and lo.z < float(c.z) + 0.9 and hi.z > float(c.z) - 0.9:
					clash += 1
		print("  ", spec.id, " decks=", p.n, " giuong=", cots.size(), " toi_duoc=", reach, " lan=", clash, " tang=", cots.map(func(c: Dictionary) -> int: return int(c.level)))  # no-tr
		_check(cots.size() >= (1 if str(spec.id) == "thuyen_chai" else 2) and reach == cots.size() and clash == 0, "giường tàu " + str(spec.id))  # no-tr
		_amenities(s)


## AE2 + AE3: tiện nghi đúng cỡ tàu; tàu lớn thì giường nằm trong trạm xá, hai phòng ngăn vách, vào được bằng cửa.
func _amenities(s: Ship) -> void:
	var p: Dictionary = s.prof
	var am := ShipLayout.amenities(p)
	var id := str(s.spec["id"])
	var bunks := ShipLayout.rooms(p).any(func(r: Dictionary) -> bool: return str(r.kind) == "ngu")
	_check(bunks == bool(am.bunks) and not (s.built.get("stern_muzzles", []) as Array).is_empty() == bool(am.stern_guns)
		and world.has_bow_guns() == bool(am.bow_guns), "tiện nghi theo cỡ " + id)  # no-tr
	if true:  # mọi cấp: tàu nhỏ không lắp được, kể cả khi save đã có cấp
		_check((Economy.upgrade_block("ship", "duoi") == "") == bool(am.bow_guns), "nâng cấp súng đuổi " + id)  # no-tr
	if not bool(am.sick_bay):
		_check(ShipLayout.sick_bay(p).is_empty(), "không có khu trạm xá riêng " + id)  # no-tr
		return
	var bay := ShipLayout.sick_bay(p)
	_check(Infirmary.cots(s).size() == Infirmary.BEDS[int(p.n)] and Infirmary.cots(s).all(func(c: Dictionary) -> bool:
		return ShipLayout.bay_side(p, c.lie) == 1), "đủ giường, đều trong trạm xá " + id)  # no-tr
	var entry := ShipLayout.hold_entry(p)
	var table: Dictionary = {}
	for t: Dictionary in s.built.get("chart_tables", []):
		if not bool(t.cabin):
			table = t
	var at: Vector3 = (table.pos as Vector3) + Vector3(0, 0, -(float(table.r) + 0.35))
	var path: Array = world._ship_path(entry, func(v: Vector3) -> bool:
		return ShipLayout.deck_of(p, v) == 1 and Vector2(v.x - at.x, v.z - at.z).length() < 0.35)
	_check(not path.is_empty() and ShipLayout.bay_side(p, at) == -1, "vào được phòng thuyền phó " + id)  # no-tr
	# Giường của phòng thuyền phó ngủ được (thay giường phòng sĩ quan cũ).
	var bed: Vector3 = s.built.get("bed", Vector3.ZERO)
	_check(ShipLayout.bay_side(p, bed + Vector3(0, 0.1, 0)) == -1, "có giường ngủ trong phòng thuyền phó " + id)  # no-tr
	# Đẩy thẳng vào vách ngăn và vách trước (chỗ không có cửa) thì không lọt, kể cả bước dài (lag, chạy nhanh).
	var lo := ShipLayout.level_y(p, 1)
	var through := 0
	var walls: Array = s.built.obstacles_hold
	var far := ShipLayout.hold_half_width(p, float(bay.z0), 1) - 0.6
	for step: float in [0.07, 0.25, 0.4]:
		for k: Array in [[Vector3(1.0, lo, float(bay.z0) + 2.0), Vector2(-1, 0)], [Vector3(-1.0, lo, float(bay.z0) + 4.0), Vector2(1, 0)],
				[Vector3(0.3, lo, float(bay.z0) - 0.6), Vector2(0, 1)], [Vector3(far, lo, float(bay.z0) - 0.6), Vector2(0, 1)],
				[Vector3(-far, lo, float(bay.z0) - 0.6), Vector2(0, 1)], [Vector3(-far, lo, float(bay.z0) + 0.8), Vector2(0, -1)]]:
			var v: Vector3 = k[0]
			var side := ShipLayout.bay_side(p, v)
			for n in 12:
				v = ShipLayout.walk(p, s.obstacles, walls, v, (k[1] as Vector2) * step, true)
				through += 1 if ShipLayout.bay_side(p, v) != side else 0
	_check(through == 0, "không xuyên vách trạm xá " + id + " (%d)" % through)  # no-tr
	# Đường của thuỷ thủ từ một phòng sang phòng kia đi qua cửa.
	var from: Vector3 = Infirmary.cots(s)[0].stand
	var route := Crew.route(p, from, at)
	_check(route.any(func(q: Vector3) -> bool: return q.z < float(bay.z0)), "đường sang phòng bên đi qua cửa " + id)  # no-tr


func _crew_of(s: Ship, kind: String) -> Array:
	return s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive and str(c.station.get("kind", "")) == kind)


func _fresh_ship() -> Ship:
	var s: Ship = world.player_ship
	s.global_position = Vector3(600, 0, -300)
	Crew.hire(999, s.crew_max)
	world._spawn_player_crew(s)
	await _wait(1.0)
	return s


func _sick() -> void:
	var s: Ship = await _fresh_ship()
	var n := Infirmary.cots(s).size()
	var gunners := _crew_of(s, "gun").size()
	var hurt: Array = _crew_of(s, "gun").slice(0, 1) + _crew_of(s, "reserve").slice(0, 1)
	for f: Fighter in hurt:
		f.hurt(f.max_hp * 0.7, null, "pistol")
	_check(absf(Crew.hp_frac(hurt[0].crew_id) - 0.3) < 0.02, "máu mất ghi vào bản ghi")  # no-tr
	await _wait(1.0)
	_check(Infirmary.patients(s).size() == mini(2, n), "người bị nặng được đưa đi nằm")  # no-tr
	_check(_crew_of(s, "gun").size() == gunners, "người dự bị thế chỗ pháo thủ đi nằm")  # no-tr
	var t := 0.0
	while t < 60.0 and Infirmary.patients(s).any(func(c: Fighter) -> bool: return not c.in_bed()):
		await _wait(0.5)
		t += 0.5
	var sick := Infirmary.patients(s)
	_check(sick.all(func(c: Fighter) -> bool: return c.in_bed() and c.position.distance_to(c.station.lie) < 0.05), "đi tới giường và nằm đúng chỗ (%.0f s)" % t)  # no-tr
	var f0: Fighter = sick[0]
	var h0 := Infirmary.frac(f0)
	await _wait(10.0)
	_check(Infirmary.frac(f0) > h0 + 0.07, "nằm giường thì hồi máu %.2f -> %.2f" % [h0, Infirmary.frac(f0)])  # no-tr
	print("  ", Infirmary.report(s).replace("\n", " | "))  # no-tr
	await _shots(s, f0)
	# Bắn trúng người đang nằm: không bật dậy.
	var at := f0.position
	f0.hurt(5.0, null, "cannon")
	await _wait(0.5)
	_check(f0.in_bed() and f0.position.distance_to(at) < 0.05, "trúng đạn khi đang nằm thì vẫn nằm")  # no-tr
	# Lưu rồi dựng lại (tải save): máu giữ nguyên, người bị nặng nằm sẵn trên giường.
	var saved: Variant = JSON.parse_string(JSON.stringify(Game.crew))
	Game.crew = saved
	var want := Crew.hp_frac(f0.crew_id)
	var id := f0.crew_id
	world._spawn_player_crew(s)
	await _wait(1.0)
	var again := Infirmary.patients(s).filter(func(c: Fighter) -> bool: return c.crew_id == id)
	_check(again.size() == 1 and again[0].in_bed() and absf(Infirmary.frac(again[0]) - want) < 0.03, "tải lại: còn %.2f và nằm sẵn" % want)  # no-tr
	Engine.time_scale = 4.0
	t = 0.0
	while not Infirmary.patients(s).is_empty() and t < 200.0:
		await _wait(1.0)
		t += 1.0
	await _wait(15.0)
	Engine.time_scale = 1.0
	_check(Infirmary.patients(s).is_empty() and not Game.crew.any(func(r: Dictionary) -> bool: return r.has("hp")), "khỏi hẳn thì dậy, bản ghi sạch (%.0f s)" % t)  # no-tr
	var idx := {}
	for c: Fighter in s.crew:
		idx[int(c.station.idx)] = true
	_check(idx.size() == s.crew.size(), "không ai trùng trạm sau khi khỏi")  # no-tr


func _calm(s: Ship, sec: float) -> void:
	Engine.time_scale = 4.0
	await _wait(sec)
	Engine.time_scale = 1.0


func _reset_guns(s: Ship) -> void:
	s.repair_full()
	for side in 2:
		for i in s.gun_side.size():
			s.fix_gun(side, i)
	s.fire_t = 0.0
	world._force_alarm = false
	world.combat_manual = false
	Game.res["sat"] = 20
	Game.res["go"] = 40


func _guns() -> void:
	var s: Ship = await _fresh_ship()
	# 1. Tự bấm V lúc không có địch rồi để đó.
	_reset_guns(s)
	if OS.get_environment("GM_PART") != "note":
		world.toggle_combat()
		s.break_gun(0, 0)
		await _calm(s, 120.0)
		_check(world.combat_manual and not s.gun_broken[0][0], "chuông còn đổ do bấm V: vẫn sửa được")  # no-tr
	# 2. Đang bị bắn thì ngừng, nói rõ vì sao.
	_reset_guns(s)
	s.break_gun(1, 0)
	s.fire_t = 60.0
	await _wait(2.0)
	_check(not s.repairs.has("gun") and ShipDamage.gun_note(s).contains("bắn"), "đang bị bắn: " + ShipDamage.gun_note(s))  # no-tr
	s.fire_t = 0.0
	await _wait(1.5)
	print("  ", ShipDamage.gun_note(s))  # no-tr
	await _shot_gun(s, 1, 0)
	if OS.get_environment("GM_PART") == "note":
		return
	# 3. Hết sắt.
	_reset_guns(s)
	Game.res["sat"] = 1
	s.break_gun(0, 0)
	await _wait(1.5)
	_check(ShipDamage.gun_note(s).contains("sắt"), "hết sắt: " + ShipDamage.gun_note(s))  # no-tr
	# 4. Hỏng cả hai mạn, đang báo động: sửa lần lượt hết.
	_reset_guns(s)
	world._force_alarm = true
	for side in 2:
		s.break_gun(side, 0)
	await _calm(s, 200.0)
	_check(not s.gun_broken[0][0] and not s.gun_broken[1][0], "hai mạn, báo động: " + ShipDamage.gun_note(s))  # no-tr
	# 5. Đổi trạm giữa chừng (có người chết / thuê): không ai "sửa" ở chỗ khác.
	_reset_guns(s)
	s.break_gun(0, 0)
	await _wait(4.0)
	if s.repairs.has("gun"):
		var job: Dictionary = s.repairs["gun"]
		for c: Fighter in ShipDamage.workers(s, job):
			c.assign(c.station)
		var wrong := 0
		for k in 40:
			await _wait(0.4)
			for c2: Fighter in ShipDamage.workers(s, job):
				if c2.repair_working() and c2.position.distance_to(c2._repair_spot()[0]) > 0.8:
					wrong += 1
		_check(wrong == 0, "đổi trạm giữa lúc sửa không làm việc ở sai chỗ (%d)" % wrong)  # no-tr
	# 6. Công đã làm dở và sắt đã trả giữ qua save.
	_reset_guns(s)
	s.break_gun(0, 0)
	var t := 0.0
	while t < 40.0 and float((s.gun_fix.get("0:0", {}) as Dictionary).get("prog", 0.0)) < 8.0:
		await _wait(0.5)
		t += 0.5
	var sat := int(Game.res.sat)
	var saved: Variant = JSON.parse_string(JSON.stringify({"g": Game.guns_broken, "f": Game.gun_fix}))
	Game.guns_broken = saved.g
	Game.gun_fix = saved.f
	ShipDamage.load_from_game(s)
	await _calm(s, 60.0)
	_check(not s.gun_broken[0][0] and int(Game.res.sat) == sat, "tải lại: sửa tiếp, không tốn sắt lần nữa")  # no-tr


func _few() -> void:
	# 7. Thuỷ thủ ít (chỉ người lái và một pháo thủ).
	var s: Ship = await _fresh_ship()
	_reset_guns(s)
	# Phần trước để người chơi đứng ngay khe hẹp giữa cột buồm và miệng hầm: không ai mang sắt qua được.
	world._enter_deck(ShipLayout.helm_pos(s.prof) + Vector3(0.9, 0, 0.3), 0.0)
	Game.crew.resize(2)
	world._spawn_player_crew(s)
	await _wait(1.0)
	s.break_gun(0, 0)
	await _calm(s, 90.0)
	if s.gun_broken[0][0]:
		print("  người chơi ở ", world.character.local.snappedf(0.01), " ", world.character.level, " tàu mình ", world.character.ship == s)  # no-tr
		for i in 6:      # còn hỏng: ai đang đứng đâu, kẹt gì
			for c: Fighter in s.crew:
				if is_instance_valid(c) and c.alive:
					print("  tàu %s %s ở %s tt=%s đường=%s bê=%s việc=%s ẩn=%s nâng=%s" % [s.prof.get("id", ""), c.station.get("kind", ""), c.position.snapped(Vector3.ONE * 0.01), c.state, c.route.slice(0, 3), c._fetch, c.dc != null, not c.human.visible, c.trav.size()])  # no-tr
			await _wait(1.0)
	_check(not s.gun_broken[0][0], "hai người vẫn sửa được: " + ShipDamage.gun_note(s))  # no-tr
	Game.crew.resize(1)
	world._spawn_player_crew(s)
	await _wait(1.0)
	s.break_gun(0, 0)
	await _wait(1.5)
	_check(ShipDamage.gun_note(s).contains("ai rảnh"), "chỉ còn người lái: " + ShipDamage.gun_note(s))  # no-tr


func _shots(s: Ship, f: Fighter) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var c: Dictionary = Infirmary.cots(s)[int(f.station.cot)]
	var p := s.prof
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.05
	s.visual.add_child(cam)
	cam.current = true
	world.hud.visible = false
	var lo := ShipLayout.level_y(p, int(c.level))
	var sx := signf(float(c.x))
	# Tàu lớn: máy quay ở cùng phía vách ngăn với giường (đừng chụp nhầm phòng thuyền phó).
	var near_x := 0.5 if not ShipLayout.sick_bay(p).is_empty() else -sx * 0.9
	for view: Array in [["giuong", Vector3(near_x, lo + 2.0, float(c.z) + 2.4)], ["giuong_ben", Vector3(float(c.x) - sx * 1.7, lo + 1.6, float(c.z))],
			["giuong_tren", Vector3(float(c.x) - sx * 0.25, lo + 2.55, float(c.z) + 0.1)]]:
		cam.position = view[1]
		cam.look_at(s.visual.to_global(Vector3(float(c.x), lo + 0.5, float(c.z))))
		await _wait(0.4)
		await world._shot(view[0])
	world.hud.visible = true
	cam.queue_free()
	# Góc người chơi đứng cạnh giường: lời nhắc.
	world._enter_deck(c.stand + Vector3(0, 0, -1.3), 0.0)
	world.character.level = "hold"
	await _wait(1.0)
	await world._shot("nhac_giuong")


func _shot_gun(s: Ship, side: int, i: int) -> void:
	var m: Vector3 = s._muzzles(side)[i]
	var lv := ShipLayout.deck_of(s.prof, m - Vector3(0, 0.5, 0))
	var at := Vector3(m.x - signf(m.x) * 1.9, 0.0, m.z + 1.6)
	at.y = ShipLayout.floor_y(s.prof, at.x, at.z) if lv == 0 else ShipLayout.level_y(s.prof, lv)
	world._enter_deck(at, signf(m.x) * PI * 0.5)
	if lv > 0:
		world.character.level = "hold"
	await _wait(2.5)
	# Chỗ đứng có thể bị vật trên boong đẩy ra: bước lại gần pháo như người chơi vẫn làm.
	for k in 20:
		var gap := Vector2(m.x - world.character.local.x, m.z - world.character.local.z)
		if gap.length() < 3.4:
			break
		world.character.local = ShipLayout.move_on_deck(s.prof, s.obstacles, world.character.local, gap.normalized() * 0.1)
		await _wait(0.05)
	var note: String = world._ship_note(world.character)
	_check(note.begins_with("Pháo hỏng"), "đứng cạnh pháo hỏng có lời nhắc")  # no-tr
	print("  nhac: ", note, " local=", world.character.local, " mieng=", m, " level=", world.character.level)  # no-tr
	await world._shot("phao_nhac")


func _run() -> void:
	world._test_ship()
	await _wait(0.5)
	var part := OS.get_environment("GM_PART")
	if part == "" or part == "sick":
		await _sick()
	if part == "" or part == "guns" or part == "note":
		await _guns()
	if part == "" or part == "few":
		await _few()
	if part == "" or part == "beds":
		await _beds()
	print("CHUA ", "OK" if bad.is_empty() else "FAIL " + str(bad))  # no-tr
	world.get_tree().quit()
