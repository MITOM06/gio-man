extends RefCounted
## AN5: đứng trên cao nhìn ra các đảo chung quanh, ghi vào hải đồ. GM_SCENE=diemcao [GM_SHOT=<tên.png>, chạy có cửa sổ].

static var bad := 0


static func _ok(c: bool, what: String) -> void:
	print("DIEMCAO ", "ok   " if c else "SAI  ", what)
	if not c:
		bad += 1


static func run(w: Node) -> void:
	bad = 0
	Game.toast.connect(func(s: String) -> void: print("DIEMCAO      | ", s))
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	var t: RefCounted = (load("res://scripts/land_test.gd") as Script).new()
	t.world = w
	w._enter_sail()
	w._do_land({"type": "port", "island": w.islands[0]})
	await w.call("_wait", 1.0)
	w.mode = w.Mode.FOOT
	w.character.set_active(true)
	w.character.hp = 99999.0
	var isles: Array = (w.islands as Array).filter(func(i: Island) -> bool: return not i.towers.is_empty())
	print("DIEMCAO      đảo có tháp: ", isles.map(func(i: Island) -> String: return "%s (%d nơi)" % [i.def["name"], w._sites_on(i).size()]))
	_ok(isles.size() >= 3, "%d đảo có tháp quan sát" % isles.size())
	isles.sort_custom(func(a: Island, b: Island) -> bool: return w._sites_on(a).size() > w._sites_on(b).size())
	var isl: Island = isles[0]
	Game.discovered = [str(isl.def["id"])]
	Game.sighted = []
	Game.viewpoints = []
	var tw: Dictionary = isl.towers[0]
	await t._put(tw["base"], tw["top"])
	await w.call("_wait", 1.0)
	for f: Variant in w._island_fighters:
		if is_instance_valid(f):
			(f as Node).queue_free()
	_ok(w._land_island == isl, "đứng trên %s" % isl.def["name"])
	_ok((w.land_markers()["sites"] as Array).is_empty(), "chưa leo tháp thì chưa thấy các nơi trên đảo")
	w.character.start_climb(tw.get("a", tw["base"]), tw.get("b", tw["top"]), "tower", false, tw)
	w.character.climb["u"] = 0.9
	Input.action_press("move_fwd")
	var s := 0.0
	while Game.viewpoints.is_empty() and s < 60.0:
		await w.call("_wait", 0.5)
		s += 0.5
	Input.action_release("move_fwd")
	_ok(Game.viewpoints.has(str(isl.def["id"])), "leo tới đỉnh tháp sau %.0f s" % s)
	_ok((w.land_markers()["sites"] as Array).size() == w._sites_on(isl).size(), "bản đồ hiện %d nơi trên đảo" % w._sites_on(isl).size())
	var got: Array = Game.sighted.duplicate()
	_ok(got.size() > 0 and got.size() < (w.islands as Array).size() - 1, "thấy thêm %d / %d đảo: %s" % [got.size(), (w.islands as Array).size(), got])
	_ok(got.all(func(id: String) -> bool:
		var i: Island = (w.islands as Array).filter(func(q: Island) -> bool: return str(q.def["id"]) == id)[0]
		return Vector2(i.position.x - tw["base"].x, i.position.z - tw["base"].z).length() - i.bound < w.SIGHT_TOWER + 30.0), "chỉ những đảo trong tầm nhìn")
	_ok(not got.any(func(id: String) -> bool: return Game.discovered.has(id)), "thấy từ xa không tính là đã tới")
	if OS.get_environment("GM_SHOT") != "":
		await w.call("_wait", 0.5)
		w.get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_dinh.png"))
	# Trời mù thì chỉ thấy đảo gần.
	Game.sighted = []
	w.weather.call("set_state", "fog", true)
	var fog: int = w.sight_from(w.character.global_position, w.SIGHT_TOWER)
	_ok(fog < got.size(), "sương mù chỉ thấy %d đảo" % fog)
	w.weather.call("set_state", "clear", true)
	_ok(w.sight_from(w.character.global_position, w.SIGHT_TOWER) == got.size() - fog, "trời quang leo lại thì thấy nốt")
	# Lưu, nạp lại.
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_data()))
	_ok((d["sighted"] as Array).size() == got.size(), "lưu được %d đảo đã thấy" % got.size())
	d.erase("sighted")
	_ok((d.get("sighted", []) as Array).is_empty(), "bản lưu cũ không có mục này vẫn đọc được")
	# Cảng mới nhìn thấy thì chưa đi nhanh tới được.
	var ports: Array = (w.islands as Array).filter(func(i: Island) -> bool: return i.has_port and Game.sighted.has(str(i.def["id"])))
	if not ports.is_empty():
		var p0: Vector3 = w.player_ship.global_position
		w.fast_travel_to(ports[0])
		await w.call("_wait", 1.0)
		_ok(w.player_ship.global_position.distance_to(p0) < 30.0, "chưa ghé %s thì chưa đi nhanh tới được" % ports[0].def["port"])
	if OS.get_environment("GM_SHOT") != "":
		var ship: Ship = w.player_ship
		w.call("_do_board")
		await w.call("_wait", 0.5)
		w.hud.call("toggle_map") if w.hud.has_method("toggle_map") else null
		await w.call("_wait", 0.8)
		w.get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_hai_do.png"))
	print("DIEMCAO ", "OK" if bad == 0 else "FAIL %d" % bad)
