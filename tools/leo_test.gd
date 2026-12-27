extends RefCounted
## Bám tường rồi giữ S phải xuống được đất (0.54.0: robot chơi thử kẹt trên tường ở Vọng Hải). GM_SCENE=leo.
## GM_AT="x,z" chỉ thử quanh một chỗ; không đặt thì thử Vọng Hải (chỗ robot kẹt) và quanh các vách có chỗ bám.


static func run(w: Node) -> void:
	w.weather.call("set_state", "clear", true)
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	w.player_ship.anchored = true
	var at := OS.get_environment("GM_AT")
	var spots: Array[Vector3] = []
	if at != "":
		var s := at.split(",")
		spots.append(Vector3(float(s[0]), 0, float(s[1])))
	else:
		spots.append(Vector3(-7010, 0, 552))
		for id: String in ["da_xam", "ghenh_da", "vong_hai"]:
			for isl: Island in w.islands:
				if str(isl.def["id"]) == id:
					for h: Array in isl.holds.slice(0, 3):
						spots.append(h[0])
	var grabs := 0
	var stuck := 0
	for c: Vector3 in spots:
		w._do_land({"type": "beach", "island": _nearest(w, c), "point": c})
		w.character.place(Vector3(c.x, w.terrain_height(c) + 0.4, c.z), 0.0)
		await w._wait(float(OS.get_environment("GM_CHO")) if OS.get_environment("GM_CHO") != "" else 1.5)
		if OS.get_environment("GM_DO") != "":
			_probe(w, c)
		var r := await _around(w, c)
		grabs += r.x
		stuck += r.y
		print("LEO at (%d,%d) grabs=%d stuck=%d" % [int(c.x), int(c.z), r.x, r.y])
	print("LEO ", "OK" if grabs > 0 and stuck == 0 else "FAIL", " grabs=", grabs, " stuck=", stuck)
	w.get_tree().quit()


static func _nearest(w: Node, c: Vector3) -> Island:
	var best: Island = w.islands[0]
	for isl: Island in w.islands:
		if isl.position.distance_squared_to(c) < best.position.distance_squared_to(c):
			best = isl
	return best


## Lưới điểm đứng quanh c, tám hướng, bám từ dưới đất lẫn khi đang nhảy. Trả (số lần bám, số lần kẹt).
static func _around(w: Node, c: Vector3) -> Vector2i:
	var ch: PlayerCharacter = w.character
	var grabs := 0
	var stuck := 0
	for gx in range(-4, 5):
		for gz in range(-4, 5):
			var p := Vector3(c.x + gx * 1.5, 0, c.z + gz * 1.5)
			var gy: float = w.terrain_height(p)
			for k in 8:
				var dir := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
				for air: float in [0.0, 0.7, 1.3]:
					if ch.level != "land":
						ch.call("_drop_off", Vector3.ZERO)
					ch.global_position = Vector3(p.x, gy + 0.05 + air, p.z)
					if not ch.call("_try_wall_start", dir, air > 0.0):
						continue
					grabs += 1
					var p0 := ch.global_position
					var why0 := ""
					for hh: float in ([1.55, 1.9] if air > 0.0 else [0.9, 1.4]):
						var a := Vector3(p.x, gy + 0.05 + air + hh, p.z)
						var h0: Dictionary = ch.call("_ray", a, a + dir * 0.95)
						if not h0.is_empty() and ch.call("_holdable", h0["position"], h0["normal"]):
							why0 = "bam h=%.2f y=%.2f %s terr-at=%.2f hold_at=%s" % [hh, (h0["position"] as Vector3).y, (h0["collider"] as Node).name, float(w.terrain_height((h0["position"] as Vector3) - (h0["normal"] as Vector3) * 0.25)) - (h0["position"] as Vector3).y, w.hold_at(h0["position"])]
							break
					Input.action_press("move_back")
					var t := 0.0
					while ch.level == "wall" and t < 4.0:
						await w._wait(0.1)
						t += 0.1
					Input.action_release("move_back")
					if ch.level == "wall":
						stuck += 1
						if stuck <= 12:
							_why(w, ch, p0, air)
							print("LEO   ", why0)
						ch.call("_drop_off", Vector3.ZERO)
	return Vector2i(grabs, stuck)


static func _why(w: Node, ch: PlayerCharacter, p0: Vector3, air: float) -> void:
	var n: Vector3 = ch.get("_wall_n")
	var p := ch.global_position
	var chest := p + Vector3(0, 1.08, 0)
	var hit: Dictionary = ch.call("_ray", chest + n * 0.6, chest - n * 0.9)
	var down: Dictionary = ch.call("_ray", p + Vector3(0, 0.4, 0) + n * 0.2, p + Vector3(0, -6, 0) + n * 0.2)
	var s := "chest=none"
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		var hn: Vector3 = hit["normal"]
		s = "chest=%s n=%.2v terr_in-at=%.2f hold=%s" % [(hit["collider"] as Node).name, hn, float(w.terrain_height(hp - hn * 0.25)) - hp.y, ch.call("_holdable", hp, hn)]
	print("LEO STUCK air=%.1f from=%.1v at=%.1v moved=%.2f drop=%s %s" % [air, p0, p, p0.y - p.y, "none" if down.is_empty() else "%.2f %s n=%.2v" % [p.y - (down["position"] as Vector3).y, (down["collider"] as Node).name, down["normal"]], s])


## GM_DO=1: in vật chắn quanh c (tia ngang ở tầm ngực, 16 hướng, 12 m) và độ cao đất.
static func _probe(w: Node, c: Vector3) -> void:
	var ch: PlayerCharacter = w.character
	var g: float = w.terrain_height(c)
	print("LEO probe ground=%.2f char=%.1v level=%s" % [g, ch.global_position, ch.level])
	for k in 16:
		var d := Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0))
		for hh: float in [1.0, 2.2]:
			var a := Vector3(c.x, g + hh, c.z)
			var hit: Dictionary = ch.call("_ray", a, a + d * 12.0)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var hn: Vector3 = hit["normal"]
				print("LEO probe k=%d h=%.1f dist=%.1f %s n=%.2v at=%.1v terr_in-at=%.2f hold=%s" % [k, hh, a.distance_to(hp), (hit["collider"] as Node).get_path(), hn, hp, float(w.terrain_height(hp - hn * 0.25)) - hp.y, ch.call("_holdable", hp, hn)])
