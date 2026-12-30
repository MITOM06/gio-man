extends RefCounted
## AM1: các nơi mới trên đảo (scripts/isle_sites.gd). GM_SCENE=noidao [GM_AT=id,id] [GM_SHOT=<file.png>, chạy có cửa sổ].
## Mỗi nơi: có chỗ, sân phẳng, không lấn nơi khác, đi bộ từ ngoài vào được, người không đứng trong đồ, nhặt được đồ, nói chuyện được.


static func run(w: Node) -> void:
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	w.player_ship.anchored = true
	Game.places = []
	var bad := 0
	var check := func(ok: bool, what: String) -> int:
		if not ok:
			print("NOIDAO hỏng: ", what)
		return 0 if ok else 1
	var only := OS.get_environment("GM_AT")
	var ws: Waysides = w.waysides
	var ch: PlayerCharacter = w.character
	var t: RefCounted = (load("res://scripts/land_test.gd") as Script).new()
	t.world = w
	bad += check.call(IsleSites.spots.size() == IsleSites.SITES.size(), "đặt được %d / %d nơi" % [IsleSites.spots.size(), IsleSites.SITES.size()])
	# AS2: đảo nhỏ nằm cuối danh sách, chỉ số đảo cũ (save: last_port) giữ nguyên.
	var ids: Array = w.islands.map(func(i: Island) -> String: return str(i.def["id"]))
	var before: int = ids.size() - SmallIsles.DEFS.size()
	bad += check.call(ids.slice(before) == SmallIsles.DEFS.map(func(d: Dictionary) -> String: return d["id"]), "đảo nhỏ phải nằm cuối world.islands: %s" % [ids.slice(before)])
	bad += check.call(ids[before - 1] == str((BigIsle.DEFS.back() as Dictionary)["id"]), "trước đảo nhỏ phải là đảo lớn cuối cùng")
	print("NOIDAO đảo: ", ids)
	for id: String in IsleSites.spots:
		if only != "" and not only.split(",").has(id):
			continue
		var s: Dictionary = IsleSites.spots[id]
		var isl: Island = s["isle"]
		var sp: Vector3 = s["pos"]
		var r := float(s["r"])
		var c: Vector2 = s["c"]
		var xf := Transform3D(Basis(Vector3.UP, float(s["yaw"])), sp)
		# Không lấn nơi khác trên đảo.
		for bs: Array in isl.built_spots:
			if (bs[0] as Vector2).distance_to(c) > 0.5:
				bad += check.call((bs[0] as Vector2).distance_to(c) > r + float(bs[1]) - 1.0, "%s lấn công trình ở %s (r %.0f)" % [id, bs[0], bs[1]])
		for cp: Dictionary in isl.camps:
			var g: Vector3 = cp["pos"]
			bad += check.call(Vector2(g.x - sp.x, g.z - sp.z).length() > r + float(cp["radius"]), "%s sát trại %s" % [id, cp["name"]])
		var dev := 0.0
		for j in 32:
			var q := Vector2(sp.x, sp.z) + Vector2.from_angle(TAU * j / 32.0) * r * (0.95 if j % 2 == 0 else 0.5)
			if IsleSites.SITES[id].has("hill") and (xf.affine_inverse() * Vector3(q.x, sp.y, q.y)).z < -17.0:
				continue      # sau vách mỏ là sườn đồi
			dev = maxf(dev, absf(isl.height_at(q.x, q.y) - sp.y))
		bad += check.call(dev < 0.2, "%s: sân lệch %.2f m" % [id, dev])
		# Đi bộ từ ngoài vào.
		var from := xf * Vector3(0, 0, r + 11.0)
		from.y = isl.height_at(from.x, from.z) + 0.6
		ch.hp = ch.max_hp         # thú rừng cắn dồn qua nhiều nơi thì ngã, hồi sinh ở cảng, hỏng các nơi sau
		w._do_land({"type": "beach", "island": isl, "point": from})
		await t._put(from, sp)
		ws.build(id)
		await w._wait(1.0)
		var left: float = await t._walk(xf * Vector3(0, 0, r - 5.0), 12.0)
		bad += check.call(left < 1.5, "%s: đi bộ vào sân còn %.1f m (máu %.0f)" % [id, left, ch.hp])
		var L: Dictionary = ws._live.get(id, {})
		if L.is_empty():
			bad += check.call(false, id + ": không dựng người")
			continue
		for n: Node3D in L["people"]:
			bad += check.call(isl.clear_at(Vector2(n.global_position.x - isl.position.x, n.global_position.z - isl.position.z), 0.25), "%s: %s đứng trong đồ" % [id, n.get("display_name")])
			bad += check.call(absf(n.global_position.y - isl.height_at(n.global_position.x, n.global_position.z)) < 0.15, "%s: %s lệch đất" % [id, n.get("display_name")])
		if OS.get_environment("GM_SHOT") != "":
			var o := xf.basis.z
			var sd := xf.basis.x
			await t._view(sp + o * (r + 15.0) + sd * 11.0 + Vector3(0, 13, 0), sp + Vector3(0, 1.5, 0), id)
			await t._view(sp + o * (r - 1.0) - sd * 3.0 + Vector3(0, 2.2, 0), sp + Vector3(0, 2.2, 0) - o * 4.0, id + "_gan")
			await t._view(sp - o * (r + 4.0) - sd * (r * 0.8) + Vector3(0, 9, 0), sp + Vector3(0, 1.0, 0), id + "_sau")
		if str(IsleSites.SITES[id]["kind"]) == "small":
			bad += await _small(w, t, check, isl, xf, id)
		for it: Dictionary in (L["items"] as Array).duplicate():
			var at: Vector3 = (L["root"] as Node3D).global_transform * (it.at as Vector3)
			var got := false
			for a in 8:
				var p := at + Vector3(sin(TAU * a / 8.0), 0, cos(TAU * a / 8.0)) * 1.5
				p.y = isl.height_at(p.x, p.z) + 0.3
				if not isl.clear_at(Vector2(p.x - isl.position.x, p.z - isl.position.z), 0.35):
					continue
				ch.place(p, 0.0)
				await w._wait(0.5)
				var fo: Dictionary = w._foot_opt
				if str(fo.get("type", "")) == "wayside" and str(fo.item.key) == str(it.key):
					w._interact()
					got = Game.places.has(it.key)
					break
			bad += check.call(got, "%s: không nhặt được %s" % [id, it.key])
		var talk := 0
		for n: Node3D in L["people"]:
			var pf := n.global_position + n.global_basis.z * 1.4
			pf.y = isl.height_at(pf.x, pf.z) + 0.3
			ch.place(pf, 0.0)
			await w._wait(0.5)
			if await t._use("npc") and w.hud.modal == "dialogue":
				talk += 1
			w.hud.close_modal()
		bad += check.call(talk == (L["people"] as Array).size(), "%s: nói chuyện được %d / %d người (máu %.0f)" % [id, talk, (L["people"] as Array).size(), ch.hp])
		bad += check.call(Game.places.has(id), id + ": chưa ghi hải đồ")
		print("NOIDAO %s (%.0f, %.0f) cao %.1f nhà %d người %d" % [id, sp.x, sp.z, sp.y, isl.homes.size(), (L["people"] as Array).size()])
	print("NOIDAO ", "OK" if bad == 0 else "FAIL %d" % bad)
	w.get_tree().quit()


## Đảo nhỏ (AS2): tàu tới bãi thì có nút đổ bộ; ảnh nhìn từ biển bốn phía và từ trên cao.
static func _small(w: Node, t: RefCounted, check: Callable, isl: Island, xf: Transform3D, id: String) -> int:
	var c := Vector3(isl.position.x, 0, isl.position.z)
	if OS.get_environment("GM_SHOT") != "":
		var o := xf.basis.z
		var sd := xf.basis.x
		var far := isl.radius * 1.75
		var up := Vector3.UP
		await t._view(c + (xf.origin - c).normalized() * Vector3(1, 0, 1) * far + up * 7.0, xf.origin + up * 4.0, id + "_bien1")
		await t._view(c + (xf.origin - c).normalized().rotated(up, 0.9) * Vector3(1, 0, 1) * far + up * 7.0, c + up * 12.0, id + "_bien2")
		await t._view(c + o * far * 1.1 + sd * 60.0 + up * 150.0, c, id + "_tren")
		await t._view(xf * Vector3(-14, 5.0, 12), xf * Vector3(3, 1.5, -6), id + "_a")
		await t._view(xf * Vector3(14, 4.0, 10), xf * Vector3(-4, 1.5, -6), id + "_b")
	var s: Ship = w.player_ship
	var yes := 0
	for a in range(0, 360, 30):
		var out := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		var r := isl.radius * 1.9
		while r > 10.0 and w.terrain_height(c + out * r) < -0.35:
			r -= 2.0
		w._enter_sail()
		s.global_position = c + out * (r + s.half_len + 25.0)
		s.rotation.y = atan2(out.x, out.z)
		s.speed = 0.0
		s.sail_level = 0
		s.sail_target = 0
		s.anchored = true
		w.landing._cache_at = Vector3.INF
		var opt: Dictionary = w.landing.option()
		if not opt.is_empty() and opt.island == isl:
			yes += 1
	print("NOIDAO %s: đổ bộ được từ %d / 12 hướng" % [id, yes])
	# Về lại sân để kiểm nhặt đồ, nói chuyện.
	var from := xf * Vector3(0, 0, 3.0)
	w._do_land({"type": "beach", "island": isl, "point": from})
	await t._put(from, xf.origin)
	return check.call(yes >= 4, "%s: chỉ đổ bộ được từ %d hướng" % [id, yes])
