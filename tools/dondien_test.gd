extends RefCounted
## AN3: đồn điền có nhà kho khoá (scripts/plantation.gd). GM_SCENE=dondien [GM_PART=dung,chia,kho,chuong,cat,giet,luu]
## [GM_AT=<id>: chỉ thử nơi đó] [GM_SHOT=<thư mục/tên.png>, chạy có cửa sổ].

static var bad := 0
static var t: RefCounted


static func _ok(c: bool, what: String) -> void:
	print("DONDIEN ", "ok   " if c else "SAI  ", what)
	if not c:
		bad += 1


static func _shooting() -> bool:
	return OS.get_environment("GM_SHOT") != ""


static func run(w: Node) -> void:
	bad = 0
	Game.toast.connect(func(s: String) -> void: print("DONDIEN      | ", s))
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	w.player_ship.anchored = true
	Game.notoriety = 0.0
	t = (load("res://scripts/land_test.gd") as Script).new()
	t.world = w
	var ids: Array = IsleSites.SITES.keys().filter(func(i: String) -> bool: return str(IsleSites.SITES[i]["kind"]) == "don_dien")
	_ok(ids.all(func(i: String) -> bool: return IsleSites.spots.has(i)), "đặt được %d / %d đồn điền" % [ids.filter(func(i: String) -> bool: return IsleSites.spots.has(i)).size(), ids.size()])
	ids = ids.filter(func(i: String) -> bool: return IsleSites.spots.has(i))
	var at := OS.get_environment("GM_AT")
	if at != "":
		ids = [at]
	var ps := OS.get_environment("GM_PART")
	var parts: Array = ["dung", "chia", "kho", "chuong", "cat", "giet", "luu"] if ps == "" else Array(ps.split(","))
	for p: String in parts:
		w.character.hp = 99999.0
		match p:
			"dung":
				for id: String in ids:
					await _built(w, id)
			"chia": await _key(w, ids[0])
			"kho": await _store(w, ids[0])
			"chuong": await _bell(w, ids[0])
			"cat": await _cut(w, ids[ids.size() - 1])
			"giet": await _kill(w, ids[0])
			"luu": _save()
	print("DONDIEN ", "OK" if bad == 0 else "FAIL %d" % bad)
	w.get_tree().quit()


## Tới đồn điền id với sổ mới, đứng ở điểm cục bộ p. Trả về L.
static func _go(w: Node, id: String, p: Vector2, keep := false, low := false) -> Dictionary:
	var es: Plantation = w.estate
	if not keep:
		Game.estates = {}
	if es.live.has(id):
		es._sleep(id)
	var sp: Dictionary = IsleSites.spots[id]
	var xf := Transform3D(Basis(Vector3.UP, float(sp["yaw"])), sp["pos"])
	var g := xf * Vector3(p.x, 0, p.y)
	w._do_land({"type": "beach", "island": sp["isle"], "point": g})
	g.y = w.terrain_height(g) + 0.1
	w.character.place(g, 0.0)
	w.character.crouching = low
	w.character.hp = 99999.0
	for i in 60:
		await w._wait(0.1)
		if es.live.has(id):
			break
	await w._wait(0.5)
	w._clear_island_fighters()
	return es.live.get(id, {})


static func _stand(w: Node, g: Vector3, yaw := 0.0) -> void:
	g.y = w.terrain_height(g) + 0.05
	w.character.place(g, yaw)


static func _view(w: Node, from: Vector3, at: Vector3, nm: String) -> void:
	if not _shooting():
		return
	var cam := Camera3D.new()
	cam.fov = 55.0
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.current = true
	w.hud.visible = false
	await w._wait(0.9)
	await w._shot(nm)
	w.hud.visible = true
	w.character.camera.current = true
	cam.queue_free()


static func _wait_opt(w: Node, part: String, secs := 1.5) -> bool:
	var s := 0.0
	while s < secs:
		await w._wait(0.1)
		s += 0.1
		if str(w._foot_opt.get("text", "")).contains(part):
			return true
	return false


static func _built(w: Node, id: String) -> void:
	var L := await _go(w, id, Vector2(0, 27))
	_ok(not L.is_empty(), id + ": có lính và cửa kho khi tới gần")
	if L.is_empty():
		return
	var isl: Island = L["isl"]
	var xf: Transform3D = L["xf"]
	_ok((L["guards"] as Array).size() == Plantation.GUARDS.size(), "%s: %d lính" % [id, (L["guards"] as Array).size()])
	var stuck: Array = []
	for i in Plantation.GUARDS.size():
		var e: Array = Plantation.GUARDS[i]
		for p: Vector2 in [e[0]] + (e[2] as Array):
			var g: Vector3 = xf * Vector3(p.x, 0, p.y)
			if not isl.clear_at(Vector2(g.x - isl.position.x, g.z - isl.position.z), 0.3):
				stuck.append([i, p])
	_ok(stuck.is_empty(), "%s: chỗ đứng / tuần của lính đều trống %s" % [id, stuck])
	var bush := 0
	for p: Vector2 in [Vector2(14, 0), Vector2(-14, 0), Vector2(18, 6), Vector2(-18, 6), Vector2(12, -4), Vector2(-12, 10)]:
		var g2: Vector3 = xf * Vector3(p.x, 0, p.y)
		if w.in_bush(g2):
			bush += 1
	_ok(bush == 6, "%s: ruộng ngô che được %d / 6 chỗ" % [id, bush])
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var ray := func(a: Vector3, b: Vector3) -> bool:
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(xf * a, xf * b, 1)).is_empty()
	_ok(ray.call(Vector3(0, 1.2, -10), Vector3(0, 1.2, -16)), id + ": cửa đóng chặn được")
	for wl: Array in [[Vector3(-8, 1.2, -17), Vector3(-2, 1.2, -17)], [Vector3(8, 1.2, -17), Vector3(2, 1.2, -17)], [Vector3(0, 1.2, -24), Vector3(0, 1.2, -18)], [Vector3(-4, 1.2, -10), Vector3(-4, 1.2, -13.6)]]:
		_ok(ray.call(wl[0], wl[1]), "%s: tường chặn ở %s" % [id, wl[0]])
	for i in 2:
		var st := (w.estate as Plantation)._stand(L, i)
		_ok(isl.clear_at(Vector2(st.x - isl.position.x, st.z - isl.position.z), 0.28), "%s: chỗ kéo chuông %d trống" % [id, i])
	if _shooting():
		await _view(w, xf * Vector3(10, 13, 40), xf * Vector3(0, 1.0, -2), id + "_xa")
		await _view(w, xf * Vector3(5.5, 2.6, -2.0), xf * Vector3(0, 1.9, -15), id + "_kho")
		await _view(w, xf * Vector3(-5.0, 2.0, -1.0), xf * Vector3(-12, 1.4, 3), id + "_ngo")
		await _view(w, xf * Vector3(9.6, 1.9, -6.8), xf * Vector3(7.0, 1.7, -10.6), id + "_chuong")


static func _behind(w: Node, f: Fighter) -> void:
	var d := Vector3(sin(f.rotation.y), 0, cos(f.rotation.y))
	_stand(w, f.global_position - d * 0.8, f.rotation.y)
	w.character.yaw = f.rotation.y
	w.character.crouching = true


static func _key(w: Node, id: String) -> void:
	var L := await _go(w, id, Vector2(-13, 3), false, true)
	var es: Plantation = w.estate
	w.character.crouching = true
	var f := es._keeper(id, L)
	_ok(f != null, "chia: có quản kho")
	if _shooting():
		var s := Vector3(cos(f.rotation.y), 0, -sin(f.rotation.y))
		await _view(w, f.global_position + s * 1.8 + Vector3(0, 1.2, 0), f.global_position + Vector3(0, 0.95, 0), "chia_deo")
	# Nấp trong ruộng ngô bên trái, chờ gã đi dọc mép ruộng tới đoạn vắng rồi lẻn ra sau lưng.
	var inv: Transform3D = (L["xf"] as Transform3D).affine_inverse()
	_stand(w, (L["xf"] as Transform3D) * Vector3(-13.0, 0, 3.0))
	w.character.crouching = true
	var hide := 0.0
	while hide < 60.0:
		await w._wait(0.2)
		hide += 0.2
		var lp: Vector3 = inv * f.global_position
		if lp.x < -6.0 and lp.z > 0.5 and lp.z < 5.0 and (inv.basis * f.facing_dir()).z > 0.8:
			break
	_ok(es._alive(L).all(func(g: Fighter) -> bool: return g.state == "idle" and g.meter < 0.1), "chia: nấp trong ngô %.0f giây không ai hay" % hide)
	var got := false
	for k in 6:
		_behind(w, f)
		if await _wait_opt(w, "Móc chìa", 0.5):
			got = true
			break
	_ok(got, "chia: mời móc chìa (%s)" % str(w._foot_opt.get("text", "")))
	w._interact()
	for i in 8:
		await w._wait(0.2)
		if _shooting() and i % 2 == 0:
			var s2 := Vector3(cos(f.rotation.y), 0, -sin(f.rotation.y))
			await _view(w, f.global_position + s2 * 2.2 + Vector3(0, 1.4, 0), f.global_position + Vector3(0, 0.9, 0), "chia_%d" % i)
	_ok(bool(Plantation.book(id)["key"]), "chia: có chìa")
	# Lùi về ruộng ngô bằng chân, cúi người.
	var left: float = await t._walk((L["xf"] as Transform3D) * Vector3(-12.0, 0, 4.0), 8.0)
	_ok(left < 0.8, "chia: rút vào ruộng ngô (còn %.1f m)" % left)
	await w._wait(2.0)
	_ok(f.alive and f.state != "combat", "chia: quản kho không hay biết (%s)" % f.state)
	_ok(not f.human.skeleton.has_node("ChumChia") or f.human.skeleton.get_node("ChumChia").is_queued_for_deletion(), "chia: chùm chìa trên hông đã mất")


static func _store(w: Node, id: String) -> void:
	var L := await _go(w, id, Vector2(14, 4))
	var es: Plantation = w.estate
	for f: Fighter in es._alive(L):
		w.combatants.erase(f)
		f.queue_free()
	L["guards"] = []
	var xf: Transform3D = L["xf"]
	_stand(w, xf * Vector3(0, 0, Plantation.FRONT + 1.0))
	_ok(await _wait_opt(w, "cửa kho"), "kho: chưa có chìa thì chỉ xem cửa (%s)" % str(w._foot_opt.get("text", "")))
	w._interact()
	await w._wait(0.3)
	_ok(not bool(Plantation.book(id)["open"]), "kho: không chìa thì không mở được")
	es.take_key(id)
	_ok(await _wait_opt(w, "Mở khoá"), "kho: có chìa thì mời mở khoá")
	w._interact()
	await w._wait(1.4)
	_ok(bool(Plantation.book(id)["open"]), "kho: cửa đã mở")
	await _view(w, xf * Vector3(0.9, 2.0, Plantation.FRONT + 4.0), xf * Vector3(0, 1.1, -18), "kho_mo")
	var left: float = await t._walk(xf * Vector3(0, 0, -16.6), 8.0)
	_ok(left < 0.8, "kho: đi bộ vào trong được (còn %.1f m)" % left)
	await _view(w, xf * Vector3(0, 2.3, -14.0), xf * Vector3(-0.4, 0.8, -19), "kho_trong")
	var g0 := Game.gold
	for n in 4:
		var done := false
		for i in [3, 0, 1, 2]:
			if (Plantation.book(id)["got"] as Array).has(i):
				continue
			var sp: Vector2 = Plantation.STORES[i][0]
			_stand(w, xf * Vector3(sp.x * 0.42, 0, lerpf(sp.y, -17.0, 0.45)))
			if await _wait_opt(w, "ét két") or await _wait_opt(w, "Khuân hàng"):
				w._interact()
				await w._wait(0.5)
				done = true
				break
		if not done:
			break
	var bk := Plantation.book(id)
	var room := Economy.capacity() - Economy.cargo()
	_ok((bk["got"] as Array).has(3) and (bk["got"] as Array).size() >= 2, "kho: khuân được %s / 4 chỗ (hầm còn %d)" % [bk["got"], room])
	_ok(Game.gold - g0 >= 260 + Plantation.QUIET_BONUS, "kho: +%d vàng (có thưởng im lặng)" % (Game.gold - g0))
	left = await t._walk(xf * Vector3(0, 0, -9.0), 8.0)
	_ok(left < 0.8, "kho: đi ra được (còn %.1f m)" % left)


static func _bell(w: Node, id: String) -> void:
	var L := await _go(w, id, Vector2(0, 8))
	var es: Plantation = w.estate
	Game.notoriety = 0.0
	var n0 := es._alive(L).size()
	(es._alive(L)[2] as Fighter).alert(w.character)
	var ran := false
	var secs := 0.0
	var r: Fighter = null
	while secs < 40.0 and float(L["rung_t"]) < 0.0:
		await w._wait(0.2)
		secs += 0.2
		if L["ringer"] != null and is_instance_valid(L["ringer"]):
			r = L["ringer"]
			ran = true
			if _shooting() and r._bell_t >= 0.0:
				break
	if _shooting() and r != null:
		var bp: Vector3 = r._bell
		var sd := (r.global_position - bp).normalized().rotated(Vector3.UP, 1.2)
		for i in 4:
			await _view(w, bp + sd * 3.2 + Vector3(0, 1.8, 0), bp + Vector3(0, 1.5, 0), "keo_chuong_%d" % i)
	_ok(ran, "chuong: có lính chạy đi kéo chuông")
	_ok(float(L["rung_t"]) >= 0.0, "chuong: chuông kêu sau %.1f giây" % secs)
	await w._wait(Plantation.BACKUP_T + 1.5)
	var n1 := (L["guards"] as Array).size()
	_ok(n1 == n0 + Plantation.BACKUP_N, "chuong: viện binh %d người" % (n1 - n0))
	var isl: Island = L["isl"]
	_ok(not isl.has_port or Game.notoriety > 0.3, "chuong: truy nã %.1f (đảo có cảng: %s)" % [Game.notoriety, isl.has_port])
	var come := 0.0
	var near := 0
	var far: Array = []
	while come < 20.0 and near < Plantation.BACKUP_N:
		await w._wait(0.5)
		come += 0.5
		far = (L["guards"] as Array).slice(n0).filter(func(f: Variant) -> bool: return is_instance_valid(f)).map(func(f: Fighter) -> float: return snappedf(f.global_position.distance_to(w.character.global_position), 0.1))
		near = far.filter(func(d: float) -> bool: return d < 12.0).size()
	_ok(near == Plantation.BACKUP_N, "chuong: %d viện binh tới nơi sau %.1f giây, cách %s m" % [near, come, far])


static func _cut(w: Node, id: String) -> void:
	var L := await _go(w, id, Vector2(14, 4))
	w.character.crouching = true
	var es: Plantation = w.estate
	for i in 2:
		var b: Dictionary = L["bells"][i]
		_stand(w, es._stand(L, i))
		_ok(await _wait_opt(w, "Cắt dây"), "cat: mời cắt dây chuông %d" % i)
		w._interact()
		await w._wait(0.4)
		_ok(bool(b["cut"]) and not is_instance_valid(b["rope"]), "cat: dây %d đã đứt" % i)
	(es._alive(L)[1] as Fighter).alert(w.character)
	await w._wait(12.0)
	_ok(float(L["rung_t"]) < 0.0 and L["ringer"] == null, "cat: đánh nhau 12 giây không ai kéo được chuông")


static func _kill(w: Node, id: String) -> void:
	var L := await _go(w, id, Vector2(0, 2))
	var es: Plantation = w.estate
	(es._alive(L)[2] as Fighter).alert(w.character)
	var secs := 0.0
	while secs < 20.0 and L["ringer"] == null:
		await w._wait(0.1)
		secs += 0.1
	var r_v: Variant = L["ringer"]
	_ok(r_v != null, "giet: có người đi kéo chuông")
	if r_v != null:
		(r_v as Fighter).hurt(9999.0, w.character, "sword")
		await w._wait(1.5)
		_ok(float(L["rung_t"]) < 0.0, "giet: hạ kẻ đi kéo thì chuông không kêu")
	for f: Fighter in es._alive(L):
		f.hurt(9999.0, w.character, "sword")
	var k := es._keeper(id, L)
	await w._wait(1.5)
	_stand(w, k.global_position + Vector3(0.7, 0, 0.3))
	_ok(await _wait_opt(w, "Lấy chìa"), "giet: nhặt chìa trên xác quản kho (%s)" % str(w._foot_opt.get("text", "")))
	w._interact()
	await w._wait(0.4)
	_ok(bool(Plantation.book(id)["key"]), "giet: có chìa")
	# Đi xa rồi quay lại: kho còn mở / còn khoá đúng như sổ, quản kho không hiện lại.
	L = await _go(w, id, Vector2(14, 4), true)
	_ok(es._keeper(id, L) == null and bool(Plantation.book(id)["key"]), "giet: quay lại vẫn giữ chìa, quản kho không sống lại")


static func _save() -> void:
	Game.estates = {"don_dien_cv": {"d": int(Game.day_count), "key": true, "open": true, "got": [0, 2], "rung": true}}
	var back := Plantation.clean_save(JSON.parse_string(JSON.stringify(Game.estates)))
	_ok(back == Game.estates, "luu: ghi rồi đọc lại giống nhau")
	_ok(Plantation.clean_save({"a": 3, "b": {"got": [9, -1, "x", 1, 1]}}) == {"b": {"d": 0, "key": false, "open": false, "got": [1], "rung": false}}, "luu: sổ hỏng thì bỏ phần hỏng")
	var d0: int = Game.day_count
	Game.day_count = d0 + Plantation.RESTOCK
	_ok(not bool(Plantation.book("don_dien_cv")["open"]), "luu: %d ngày sau kho khoá và đầy lại" % Plantation.RESTOCK)
	Game.day_count = d0
	Game.estates = {}
