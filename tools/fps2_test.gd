extends RefCounted
## GM_SCENE=fps2: FPS ở những nơi mới của 0.52 (biển khơi, chỗ lặn, đảo lớn, trại du mục), qua camera thật của người chơi.
## Chạy: GM_EXCLUSIVE=1 GM_NOSAVE=1 GM_SCENE=fps2 GM_SHIP=long_vuong tools/run.sh 590 <log> -w --resolution 1920x1080 --path .
## GM_PART = bien | lan | dao | trai (bỏ trống = tất cả). Mỗi nơi in "FPS2 <nơi> [hướng] fps=..." và khung lâu nhất lúc đang nạp.

static var w: Node
static var worst := 0.0
static var _last := 0


static func run(world: Node) -> void:
	w = world
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("daynight") as Node).call("set_hour", 11.0)
	(w.get("weather") as Node).call("set_state", "clear", true)
	w.get_tree().process_frame.connect(_tick)
	await _wait(1.0)
	var part := OS.get_environment("GM_PART")
	var ship: Ship = w.get("player_ship")
	if part in ["", "bien"]:
		ship.global_position = Vector3(600, 0, -1200)
		ship.anchored = true
		w.call("_enter_sail")
		await _at("bien/lai_tau")
	if part in ["", "lan"]:
		for id: String in _dives():
			await _dive(id)
	if part in ["", "dao"]:
		var bt: GDScript = load("res://tools/big_isle_test.gd")
		bt.set("w", w)
		bt.set("ch", w.get("character"))
		bt.set("hud", w.get("hud"))
		for i: Island in w.get("islands"):
			if i is BigIsle:
				await _isle(bt, i)
	if part in ["", "trai"]:
		for id2: String in NorthTribe.places:
			await _camp(id2)
	print("FPS2 OK")
	w.get_tree().quit()


static func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last > 0:
		worst = maxf(worst, (now - _last) / 1000.0)
	_last = now


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


## Đợi yên rồi đo hai hướng nhìn: trước mặt và quay lại.
static func _at(name_: String, turn := false) -> void:
	await _wait(4.0)
	var hitch := worst
	print("FPS2 ", name_, " ", await w._measure(), " | khung lâu nhất lúc tới ", snappedf(hitch, 1.0), " ms")
	if turn:
		var ch: PlayerCharacter = w.get("character")
		ch.cam_yaw += PI
		await _wait(0.5)
		print("FPS2 ", name_, "/quay_lai ", await w._measure())
	worst = 0.0


## Mỗi kiểu chỗ lặn mới một nơi, thêm một chỗ kiểu cũ.
static func _dives() -> Array:
	var out: Array = []
	var seen := {}
	for s: DiveSite in w.get("dive_sites"):
		var kind := str(s.def.get("kind", ""))
		if not seen.has(kind):
			seen[kind] = true
			out.append(str(s.def["id"]))
	return out


static func _dive(id: String) -> void:
	for s: DiveSite in w.get("dive_sites"):
		if str(s.def["id"]) != id:
			continue
		var c := s.global_position
		var ship: Ship = w.get("player_ship")
		ship.global_position = Vector3(c.x, 0, c.z) + Vector3(70, 0, 0)
		ship.anchored = true
		var ch: PlayerCharacter = w.get("character")
		var floor_y: float = (w.get("sea_floor") as SeaFloor).height(c.x, c.z + 16.0) if (w.get("sea_floor") as SeaFloor).has_method("height") else -18.0
		var p := Vector3(c.x, maxf(floor_y + 5.0, -16.0), c.z + 16.0)
		ch.enter_water(p, 0.0)
		ch.global_position = p
		ch.breath = 1.0
		ch.cam_yaw = 0.0
		worst = 0.0
		await _at("lan/%s(%s)" % [id, s.def.get("kind", "cũ")], true)
		ch.breath = 1.0
		ch.hp = 100.0
		return


static func _isle(bt: GDScript, b: BigIsle) -> void:
	var id := str(b.def["id"])
	var ship: Ship = w.get("player_ship")
	var dir: Vector2 = bt.call("_approach", b)
	var d3 := Vector3(dir.x, 0, dir.y)
	var ch: PlayerCharacter = w.get("character")
	ship.global_position = b.position + d3 * (b.bound + 1800.0)
	ship.anchored = true
	w.call("_enter_sail")
	worst = 0.0
	var t := 0.0
	while b.deferred and t < 40.0:
		await _wait(0.1)
		t += 0.1
	print("FPS2 dao/", id, " dựng trong ", snappedf(t, 0.1), " s, khung lâu nhất ", snappedf(worst, 1.0), " ms")
	worst = 0.0
	if b.has_port:
		w.call("_do_land", {"type": "port", "island": b})
	else:
		var jl: Vector2 = (bt.call("_landing", b) as Dictionary)["pos"]
		var sea := b.position + d3 * (b.coast_r(dir) + 150.0)
		ship.global_position = Vector3(sea.x, 0, sea.z)
		w.call("_do_land", {"type": "beach", "island": b, "point": bt.call("_g", b, jl)})
	var n := 0
	for p: Dictionary in b.pois:
		if not str(p["kind"]) in ["market", "hamlet", "stilt", "falls", "fort", "ruin"] or n >= 3:
			continue
		n += 1
		var c: Vector2 = p["pos"]
		var from := c - (c.normalized() if c.length() > 1.0 else Vector2.RIGHT) * (float(p["r"]) * 0.6)
		b.terrain.prepare(from)
		var face := c - from
		ch.place(bt.call("_g", b, from, 0.5), atan2(-face.x, -face.y))
		ch.hp = 100.0
		await _at("dao/%s/%s" % [id, p["id"]], true)


static func _camp(id: String) -> void:
	var pl: Dictionary = NorthTribe.places[id]
	var x := Transform3D(Basis(Vector3.UP, float(pl["yaw"])), pl["pos"])
	var ship: Ship = w.get("player_ship")
	ship.global_position = Vector3(x.origin.x, 0, x.origin.z) + x.basis.z * (float(pl["shore"]) + 95.0) + x.basis.x * 95.0
	ship.anchored = true
	w.call("_enter_sail")
	await _wait(0.2)
	for i: Island in w.get("islands"):
		if str(i.def["id"]) == str(pl["isl"]):
			w.call("_do_land", {"type": "beach", "island": i, "point": x.origin})
	var g := x * Vector3(0, 0, 26.0)
	g.y = float(w.call("terrain_height", g)) + 0.3
	var ch: PlayerCharacter = w.get("character")
	ch.place(g, float(pl["yaw"]))
	worst = 0.0
	await _wait(4.0)
	await _at("trai/%s" % id, true)
