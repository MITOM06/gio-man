extends RefCounted
## AR3 (29/12): đứng sát từng người có tên trên bờ (người ở phố, ở nơi ven đường) thì phải thấy lời nhắc nói chuyện với đúng người đó.
## GM_SCENE=loimoi [GM_PART=noi|pho] [GM_AT=id,id]. Mỗi người thử tám phía ở cách 1,3 m, chỉ tính phía đứng được; đạt khi quá nửa số phía hiện lời nhắc.


static func run(w: Node) -> void:
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	w.player_ship.anchored = true
	Game.places = []
	var part := OS.get_environment("GM_PART")
	var only := OS.get_environment("GM_AT")
	var n := 0
	var bad := 0
	if part != "pho":
		for id: String in IsleSites.spots:
			if only != "" and not only.split(",").has(id):
				continue
			var s: Dictionary = IsleSites.spots[id]
			var isl: Island = s["isle"]
			w._do_land({"type": "beach", "island": isl, "point": s["pos"]})
			var from: Vector3 = Transform3D(Basis(Vector3.UP, float(s["yaw"])), s["pos"]) * Vector3(0, 0, float(s["r"]) - 3.0)
			from.y = isl.height_at(from.x, from.z) + 0.3
			w.character.place(from, 0.0)
			await w._wait(0.4)
			w.waysides.build(id)
			await w._wait(0.3)
			if not w.waysides._live.has(id):
				print("LOIMOI hỏng ", id, " không dựng được")      # no-tr
				bad += 1
			for p: Node3D in w.waysides._live.get(id, {}).get("people", []):
				n += 1
				bad += await _ask(w, isl, p, id)
	if part != "noi":
		for isl: Island in w.islands:
			if isl.npcs.is_empty() or (only != "" and not only.split(",").has(str(isl.def["id"]))):
				continue
			var q: Node3D = isl.npcs[0]
			w._do_land({"type": "beach", "island": isl, "point": q.global_position})
			await w._wait(0.6)
			for p: Node3D in isl.npcs:
				if w.halls.inn.keeps(p):
					continue
				n += 1
				bad += await _ask(w, isl, p, str(isl.def["id"]))
	print("LOIMOI %d người, %d hỏng" % [n, bad])
	print("LOIMOI ", "OK" if bad == 0 and n > 0 else "FAIL")
	w.get_tree().quit()


## Người q đứng chắn phía trước, gần hơn người p: lời mời chỉ vào q là đúng.
static func _between(ch: PlayerCharacter, q: Node3D, p: Node3D) -> bool:
	var a := q.global_position - ch.global_position
	var b := p.global_position - ch.global_position
	return a.length() < b.length() and Vector2(a.x, a.z).normalized().dot(Vector2(b.x, b.z).normalized()) > 0.7


static func _ask(w: Node, isl: Island, p: Node3D, where: String) -> int:
	var ch: PlayerCharacter = w.character
	var seen := 0
	var tried := 0
	var got := ""
	for a in 8:
		var at := p.global_position + Vector3(sin(TAU * a / 8.0), 0, cos(TAU * a / 8.0)) * 1.3
		at.y = isl.height_at(at.x, at.z)
		if absf(at.y - p.global_position.y) > 0.8:
			at.y = p.global_position.y
		if not isl.clear_at(Vector2(at.x - isl.position.x, at.z - isl.position.z), 0.35):
			continue
		ch.hp = ch.max_hp
		ch.place(at + Vector3(0, 0.15, 0), atan2(at.x - p.global_position.x, at.z - p.global_position.z))      # place() nhận hướng máy quay: nhìn về phía -Z
		await w._wait(0.25)
		if not is_instance_valid(p):
			return 0
		var o: Dictionary = w._foot_opt
		var q: Variant = o.get("npc")
		if q != null and q != p and _between(ch, q, p):
			continue
		tried += 1
		if str(o.get("type", "")) == "npc" and o.get("npc") == p:
			seen += 1
		else:
			got += " %d:%s(%s, xa %.1f, y %.2f/%.2f)" % [a, ch.level, o.get("text", o.get("type", "trống")), ch.global_position.distance_to(p.global_position), ch.global_position.y, p.global_position.y]
	if seen * 2 > tried:
		return 0
	print("LOIMOI hỏng %s / %s: %d / %d phía%s, dậy %s, hiện %s" % [where, p.get("display_name"), seen, tried, got, p.call("civ_up") if p.has_method("civ_up") else "?", p.is_visible_in_tree()])      # no-tr
	return 1
