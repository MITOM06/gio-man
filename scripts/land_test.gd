extends RefCounted
## Kịch bản GM_SCENE=dat_lien_moi (AB3, AB5, AB6): đi bộ thật vào hải đăng, leo lên / xuống; đi tới các nơi bên
## đường, nhặt đồ, nói chuyện; đi bậc đá lên sàn tháp pháo đài. In "LAND3 OK" / "LAND3 FAIL [...]".
## GM_SHOT=<ảnh.png> (chạy -w) để chụp.

var world: Node
var bad: Array = []


func run(w: Node) -> void:
	world = w
	w._general_t = 1e9
	w._sea_t = 1e9
	w._spawn_t = 1e9
	if w.weather != null:
		w.weather.call("set_state", "clear", true)
	if w.daynight != null:
		w.daynight.call("set_hour", 10.0)
	for e in w.enemies.duplicate():
		(e as Node).queue_free()
	w.enemies.clear()
	w._enter_sail()
	w._do_land({"type": "port", "island": w.islands[0]})
	await _wait(1.0)
	w.mode = w.Mode.FOOT
	w.character.set_active(true)
	w.character.hp = 99999.0
	var parts := OS.get_environment("GM_PART")
	var on := func(n: String) -> bool: return parts == "" or parts.split(",").has(n)
	if on.call("light"):
		await _lights()
	if on.call("ways"):
		await _ways()
	if on.call("fort"):
		await _fort()
	if on.call("map"):
		await _map()
	print("LAND3 OK" if bad.is_empty() else "LAND3 FAIL " + str(bad))
	w.get_tree().quit()


func _wait(s: float) -> void:
	await world.get_tree().create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	print("LAND3 ", "ok   " if ok else "SAI  ", what)
	if not ok:
		bad.append(what)


func _put(at: Vector3, to: Vector3) -> void:
	var ml: Mainland = world.mainland
	ml.prepare(at)
	var d := to - at
	world.character.place(at, atan2(-d.x, -d.z))
	await _wait(0.8)


func _walk(to: Vector3, max_s: float) -> float:
	var ch: PlayerCharacter = world.character
	Input.action_press("move_fwd")
	var t := 0.0
	while t < max_s:
		var d := to - ch.global_position
		if Vector2(d.x, d.z).length() < 0.6:
			break
		ch.cam_yaw = atan2(-d.x, -d.z)
		await _wait(0.1)
		t += 0.1
	Input.action_release("move_fwd")
	await _wait(0.3)
	var rest := to - ch.global_position
	return Vector2(rest.x, rest.z).length()


func _view(from: Vector3, at: Vector3, name_: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 62.0
	world.add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.current = true
	world.hud.visible = false
	await _wait(1.0)
	await world._shot(name_)
	world.hud.visible = true
	world.character.camera.current = true
	cam.queue_free()


func _use(kind: String) -> bool:
	await _wait(0.2)
	if str(world._foot_opt.get("type", "")) != kind:
		return false
	world._interact()
	return true


func _lights() -> void:
	var recs: Dictionary = Lighthouses.records
	print("LAND3 hải đăng: ", recs.size(), " ", recs.keys())  # no-tr
	var island_one := ""
	var cape_one := ""
	for id: String in recs:
		if str(recs[id].isl) == "dat_lien":
			if cape_one == "":
				cape_one = id
		elif island_one == "":
			island_one = id
	_check(island_one != "" and cape_one != "", "có hải đăng cả trên đảo và trên lục địa")  # no-tr
	var ch: PlayerCharacter = world.character
	for id: String in [island_one, cape_one]:
		if id == "":
			continue
		var r: Dictionary = recs[id]
		var door: Vector3 = r.door
		var out: Vector3 = r.dir
		var base: Vector3 = r.base
		await _put(door + out * 2.0 + Vector3(0, 1.0, 0), base)
		await _view(door + out * 22.0 + out.cross(Vector3.UP) * 14.0 + Vector3(0, 9, 0), base + Vector3(0, 8, 0), id + "_ngoai")
		await _walk(door, 4.0)
		var left := await _walk(base, 12.0)
		_check(left < 1.2 and absf(ch.global_position.y - base.y) < 0.8, "%s: đi bộ qua cửa vào tới chân thang (còn %.1f m, cao %.2f / %.2f)" % [id, left, ch.global_position.y, base.y])  # no-tr
		await world._shot(id + "_trong")
		var up: bool = await _use("tower_up")
		_check(up, id + ": có nút leo thang")  # no-tr
		if not up:
			continue
		Input.action_press("move_fwd")
		await _wait(1.5)
		await world._shot(id + "_leo")
		var t := 0.0
		while ch.level == "climb" and t < 14.0:
			await _wait(0.2)
			t += 0.2
		Input.action_release("move_fwd")
		await _wait(1.0)
		var top: Vector3 = r.top
		_check(ch.level == "land" and absf(ch.global_position.y - top.y) < 0.4, "%s: leo lên đứng trên sàn đèn (cao %.2f / %.2f)" % [id, ch.global_position.y, top.y])  # no-tr
		ch.cam_pitch = -0.2
		await _wait(0.6)
		await world._shot(id + "_tren")
		# Đi ra phía lan can: không rơi ra ngoài.
		var axis := Vector3((r.lamp as Vector3).x, top.y, (r.lamp as Vector3).z)
		var oa := atan2(out.x, out.z)
		for k in [1, 3]:
			var a: float = oa + PI * 0.5 * float(k)
			await _walk(axis + Vector3(sin(a), 0, cos(a)) * 4.5, 1.6)
		_check(ch.global_position.y > top.y - 0.5, "%s: ở trên sàn không rơi (cao %.2f)" % [id, ch.global_position.y])  # no-tr
		# Lao vào lỗ thang từ mọi phía (hai bên và từ mép ngoài): lan can phải chặn.
		var back := oa + PI
		for e: Array in [[back - 0.75, 1.6, back, 1.6], [back + 0.75, 1.6, back, 1.6], [back, 2.8, back, 1.4]]:
			var from := axis + Vector3(sin(float(e[0])), 0, cos(float(e[0]))) * float(e[1])
			await _put_top(from)
			await _walk(axis + Vector3(sin(float(e[2])), 0, cos(float(e[2]))) * float(e[3]), 1.6)
			_check(ch.global_position.y > top.y - 0.5, "%s: không hụt xuống lỗ thang (hướng %.2f, cao %.2f)" % [id, float(e[0]) - back, ch.global_position.y])  # no-tr  # no-tr
		await _put_top(top)
		var down: bool = await _use("tower_down")
		_check(down, id + ": có nút leo xuống")  # no-tr
		if down:
			Input.action_press("move_back")
			t = 0.0
			while ch.level == "climb" and t < 14.0:
				await _wait(0.2)
				t += 0.2
			Input.action_release("move_back")
			await _wait(1.0)
			_check(ch.level == "land" and absf(ch.global_position.y - base.y) < 0.8, "%s: leo xuống tới sàn dưới (cao %.2f)" % [id, ch.global_position.y])  # no-tr
		# Đêm: đèn quét.
		world.daynight.call("set_hour", 22.0)
		await _put(door + out * 6.0 + Vector3(0, 1.0, 0), base)
		await _wait(1.0)
		await _view(door + out * 55.0 + out.cross(Vector3.UP) * 40.0 + Vector3(0, 16, 0), base + Vector3(0, 12, 0), id + "_dem")
		world.daynight.call("set_hour", 10.0)


func _put_top(top: Vector3) -> void:
	world.character.place(top + Vector3(0, 0.3, 0), 0.0)
	await _wait(0.6)


func _ways() -> void:
	var ws: Waysides = world.waysides
	_check(ws.spots.size() == Waysides.SITES.size(), "đặt được đủ %d nơi (%d)" % [Waysides.SITES.size(), ws.spots.size()])  # no-tr
	var ch: PlayerCharacter = world.character
	Game.places = []
	for id: String in ws.spots:
		var sp: Vector3 = ws.spots[id].pos
		var road: Vector2 = ws.spots[id].road
		var ml: Mainland = world.mainland
		var rp := Vector3(road.x, ml.height(road.x, road.y) + 1.0, road.y)
		await _put(rp, sp)
		ws.build(id)
		await _wait(1.0)
		var root: Node3D = ws._live[id].root
		var yard := root.global_transform * Vector3(0, 0.5, 13.0)
		var left := await _walk(yard, 14.0)
		_check(left < 1.5, "%s: từ đường đi bộ vào sân (còn %.1f m, lệch cao %.2f)" % [id, left, ch.global_position.y - sp.y])  # no-tr
		var out := root.global_basis.z
		var side := root.global_basis.x
		await _view(sp + out * 30.0 + side * 8.0 + Vector3(0, 14, 0), sp + Vector3(0, 1.0, 0) - out * 3.0, id)
		await _view(sp + out * 13.0 - side * 4.0 + Vector3(0, 3.0, 0), sp + Vector3(0, 1.5, 0) - out * 5.0, id + "_gan")
		# Sân phải phẳng thật (không bị vùng san của làng / thành bên cạnh lấn) và người không đứng lẫn trong khối.
		var dev := 0.0
		for j in 24:
			var q := Vector2(sp.x, sp.z) + Vector2.from_angle(TAU * j / 24.0) * Waysides.YARD * (1.0 if j % 2 == 0 else 0.5)
			dev = maxf(dev, absf(ml.height(q.x, q.y) - sp.y))
		_check(dev < 0.15, "%s: sân phẳng (lệch %.2f m)" % [id, dev])  # no-tr
		var inside := 0
		var body: StaticBody3D = root.get_children().filter(func(c: Node) -> bool: return c is StaticBody3D and not c is Island)[0]
		for person2: Node3D in ws._live[id].people:
			for cs: CollisionShape3D in body.get_children():
				var box := cs.shape as BoxShape3D
				if Vector2(cs.position.x - person2.position.x, cs.position.z - person2.position.z).length() < 0.05:
					continue        # khối của chính người đó
				var l := cs.transform.affine_inverse() * (person2.position + Vector3(0, 0.9, 0))
				var h := box.size * 0.5
				if absf(l.x) < h.x + 0.2 and absf(l.y) < h.y + 0.5 and absf(l.z) < h.z + 0.2:
					inside += 1
					print("LAND3 lấn: ", person2.get("display_name"), " ", person2.position, " khối ", box.size, " @", cs.position)  # no-tr
		_check(inside == 0, "%s: người không đứng lẫn trong đồ (%d)" % [id, inside])  # no-tr
		var items: Array = ws._live[id].items.duplicate()
		for it: Dictionary in items:
			var at: Vector3 = root.global_transform * (it.at as Vector3)
			# Đứng cạnh đồ (thử bốn phía) rồi bấm F.
			var got := false
			for a in 8:
				var p := at + Vector3(sin(TAU * a / 8.0), 0, cos(TAU * a / 8.0)) * 1.3
				p.y = maxf(at.y - 0.6, ml.height(p.x, p.z)) + 0.3
				ch.place(p, 0.0)
				await _wait(0.6)
				var o: Dictionary = world._foot_opt
				if str(o.get("type", "")) == "wayside" and str(o.item.key) == str(it.key) and ch.global_position.distance_to(at) < 2.2:
					world._interact()
					got = Game.places.has(it.key)
					break
			_check(got, "%s: nhặt được %s" % [id, it.key])  # no-tr
		var person: Node3D = ws._live[id].people[0]
		var pf := person.global_position + person.global_basis.z * 1.6
		ch.place(pf + Vector3(0, 0.3, 0), 0.0)
		await _wait(0.6)
		var talk: bool = await _use("npc")
		_check(talk and world.hud.modal == "dialogue", id + ": nói chuyện được")  # no-tr
		world.hud.close_modal()
		for cl: Dictionary in ws._live[id].climbs:
			var base: Vector3 = root.global_transform * (cl.base as Vector3)
			ch.place(base + Vector3(0, 0.3, 0), 0.0)
			await _wait(0.6)
			var up: bool = await _use("tower_up")
			Input.action_press("move_fwd")
			var t := 0.0
			while ch.level == "climb" and t < 8.0:
				await _wait(0.2)
				t += 0.2
			Input.action_release("move_fwd")
			await _wait(1.0)
			var top: Vector3 = root.global_transform * (cl.top as Vector3)
			_check(up and ch.level == "land" and absf(ch.global_position.y - top.y) < 0.5, "%s: leo lên chòi (cao %.2f / %.2f)" % [id, ch.global_position.y, top.y])  # no-tr


func _fort() -> void:
	var f: Fort = null
	for x: Fort in world.forts:
		if x.state != "captured":
			f = x
			break
	_check(f != null, "có pháo đài")  # no-tr
	if f == null:
		return
	var ch: PlayerCharacter = world.character
	var t: Fort.Tower = f.towers[2]
	var sx := signf(t.position.x)
	var sz := signf(t.position.z)
	var walk_x := t.position.x - sx * 0.35
	var start := f.to_global(Vector3(walk_x, Fort.WALL_H + 0.4, t.position.z - sz * 8.0))
	var deck := f.to_global(Vector3(walk_x, Fort.DECK_Y, t.position.z - sz * 1.9))
	await _put(start, deck)
	await _walk(f.to_global(Vector3(walk_x, Fort.WALL_H, t.position.z - sz * 6.6)), 2.0)
	await _walk(deck, 6.0)
	var lp := f.to_local(ch.global_position)
	_check(absf(lp.y - Fort.DECK_Y) < 0.5, "đi bậc đá lên sàn tháp pháo (cao %.2f / %.1f)" % [lp.y, Fort.DECK_Y])  # no-tr
	await _wait(1.0)
	_check(is_instance_valid(t.sentry), "có lính gác trên tháp")  # no-tr
	ch.cam_yaw = atan2(-sx, -sz) + f.rotation.y + 0.5
	await world._shot("thap_tren") if OS.get_environment("GM_SHOT") != "" else null
	var o := t.global_position
	var out := (o - f.global_position).normalized()
	out.y = 0.0
	await _view(o + out * 17.0 + out.cross(Vector3.UP) * 7.0 + Vector3(0, 13, 0), o + Vector3(0, 6.5, 0), "thap_ngoai")
	await _view(f.global_position + Vector3(0, 24, 0) - out * 4.0, o + Vector3(0, 7, 0), "thap_san")
	await _view(f.global_position + f.global_basis.z * 75.0 + f.global_basis.x * 40.0 + Vector3(0, 28, 0), f.global_position + Vector3(0, 7, 0), "phao_dai")
	t.take_damage(9999.0, t.global_position, world.player_ship)
	await _wait(3.5)
	_check(not t.alive and not is_instance_valid(t.sentry), "tháp sập: mất lính gác")  # no-tr
	await _view(o + out * 17.0 + out.cross(Vector3.UP) * 7.0 + Vector3(0, 13, 0), o + Vector3(0, 6.5, 0), "thap_sap")


func _map() -> void:
	for id: String in Lighthouses.records:
		var iid := str(Lighthouses.records[id].isl)
		if not Game.discovered.has(iid):
			Game.discovered.append(iid)
	for id: String in Waysides.SITES:
		if not Game.places.has(id):
			Game.places.append(id)
	world._enter_sail()
	world.hud.toggle_map()
	await _wait(0.8)
	await world._shot("hai_do")
	world.hud.toggle_map()
