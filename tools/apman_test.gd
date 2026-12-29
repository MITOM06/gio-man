extends RefCounted
## GM_SCENE=apman (AR1): xà, cột, dây chằng của hai tàu cập sát mạn có cắt nhau không, thử mọi cặp cỡ tàu trong danh mục.
## Đo hai lần: xà ngang thẳng góc với thân (như trước đây) và xà đã xoay (Ship.brace_now). In số cặp tàu, số chỗ cắt, sâu nhất;
## rồi "APMAN OK" / "APMAN FAIL". GM_SHOT: chụp vài cặp lúc xà thẳng, xà đã xoay (cần cửa sổ).

const PAIRS := [["hai_yen", "than_phong"], ["than_phong", "than_phong"], ["long_vuong", "hai_yen"], ["long_vuong", "long_vuong"]]


## Khoảng cách ngắn nhất giữa hai đoạn thẳng.
static func _gap(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var q := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return q[0].distance_to(q[1])


## Các thanh của một tàu đặt lệch ngang dx, xà xoay góc a: {yards: [[đầu, đầu, r]], fixed: [[đầu, đầu, r, tên]]}.
static func _spars(b: Dictionary, masts: Array, dx: float, a: float) -> Dictionary:
	var p: Dictionary = b["profile"]
	var off := Vector3(dx, 0, 0)
	var yards: Array = []
	for y: Dictionary in b["yards"]:
		var ax := Vector3(0, (y.c as Vector3).y, float(y.zm))
		var c: Vector3 = ax + ((y.c as Vector3) - ax).rotated(Vector3.UP, a)
		var h := Vector3(float(y.w) * 0.5, 0, 0).rotated(Vector3.UP, a)
		yards.append([c - h + off, c + h + off, float(y.r)])
	var fixed: Array = []
	var r := 0.12 + float(p.L) * 0.006
	for m: Dictionary in masts:
		fixed.append([Vector3(0, float(m.deck), m.z) + off, Vector3(0, float(m.deck) + float(m.height), m.z) + off, r * 0.7, "cột"])   # no-tr
		for side: float in [-1.0, 1.0]:
			var path := ShipLayout.shroud_path(p, m, side)
			fixed.append([path[0] + off, path[1] + off, 0.03, "dây chằng"])   # no-tr
	return {"yards": yards, "fixed": fixed}


## Mọi chỗ cắt nhau: [[tên, độ sâu]].
static func _cross(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for ya: Array in a.yards:
		for yb: Array in b.yards:
			var d := _gap(ya[0], ya[1], yb[0], yb[1])
			if d < float(ya[2]) + float(yb[2]):
				out.append(["xà x xà", float(ya[2]) + float(yb[2]) - d])   # no-tr
	for e: Array in [[a.yards, b.fixed], [b.yards, a.fixed]]:
		for y: Array in e[0]:
			for f: Array in e[1]:
				var d2 := _gap(y[0], y[1], f[0], f[1])
				if d2 < float(y[2]) + float(f[2]):
					out.append(["xà x " + str(f[3]), float(y[2]) + float(f[2]) - d2])   # no-tr
	return out


static func run(w: Node) -> void:
	w._spawn_t = 1e9
	w._general_t = 1e9
	var list: Array = []
	for spec: Dictionary in Game.SHIPS:
		var b := ShipBuilder.build(spec, "pirate")
		var half := float(spec["beam"]) * 0.5
		var a := ShipRig.brace_angle(b["yards"], half)
		var reach := 0.0
		for y: Dictionary in b["yards"]:
			reach = maxf(reach, ShipRig.yard_reach(y, a))
		# UV2 của đồ gỗ thường phải dưới 1,5: trên đó là dấu của xà ngang.
		var mark := 0
		var uv2: PackedVector2Array = ((b["root"] as Node).get_node("Detail") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		for q: Vector2 in uv2:
			mark += 1 if q.x > 1.5 else 0
		list.append({"id": spec["id"], "b": b, "half": half, "a": a, "masts": ShipLayout.masts(b["profile"], int(spec["masts"]))})
		print("APMAN tàu %s rộng %.1f, %d xà, xoay %.0f độ, xà vươn %.2f m (nửa thân + nửa khe %.2f), đỉnh thuộc xà %d / %d" % [spec["id"], half * 2.0, (b["yards"] as Array).size(), rad_to_deg(a), reach, half + Grapple.JOIN_GAP * 0.5, mark, uv2.size()])   # no-tr
		(b["root"] as Node).free()
	# Xà đã xoay có vướng cột khác, dây chằng của chính tàu mình không (cột mang nó thì bỏ qua).
	var own: Array = []
	for x0: Dictionary in list:
		var sp := _spars(x0.b, x0.masts, 0.0, x0.a)
		for k in (sp.yards as Array).size():
			for f0: Array in sp.fixed:
				if str(f0[3]) == "cột" and absf((f0[0] as Vector3).z - float((x0.b["yards"] as Array)[k].zm)) < 0.1:   # no-tr
					continue
				if _gap(sp.yards[k][0], sp.yards[k][1], f0[0], f0[1]) < float(sp.yards[k][2]) + float(f0[2]):
					own.append("%s %s" % [x0.id, f0[3]])
	print("APMAN xà xoay vướng đồ của chính tàu: ", own.size(), " ", own)   # no-tr
	var bad := 0
	for turned: bool in [false, true]:
		var pairs := 0
		var hit := 0
		var kinds := {}
		var worst := {}
		for i in list.size():
			for j in range(i, list.size()):
				pairs += 1
				var x: Dictionary = list[i]
				var y: Dictionary = list[j]
				var c := _cross(_spars(x.b, x.masts, 0.0, float(x.a) if turned else 0.0),
					_spars(y.b, y.masts, float(x.half) + float(y.half) + Grapple.JOIN_GAP, float(y.a) if turned else 0.0))
				if not c.is_empty():
					hit += 1
				for e: Array in c:
					kinds[e[0]] = int(kinds.get(e[0], 0)) + 1
					if float(e[1]) > float((worst.get(e[0], [0.0]) as Array)[0]):
						worst[e[0]] = [e[1], "%s + %s" % [x.id, y.id]]
		print("APMAN %s: %d / %d cặp có chỗ cắt nhau, %s, sâu nhất %s" % ["xà đã xoay" if turned else "xà thẳng góc", hit, pairs, kinds, worst])   # no-tr
		if turned:
			bad = hit
	print("APMAN OK" if bad == 0 else "APMAN FAIL")
	if OS.get_environment("GM_SHOT") != "":
		await _shots(w)


static func _shots(w: Node) -> void:
	for pr: Array in PAIRS:
		await w._b2_reset(pr[0])
		var e: Ship = await w._b2_foe(Game.ship_index(pr[1]))
		var s: Ship = w.player_ship
		w._start_boarding(e)
		w.character.hp = 99999.0
		(w._boarding["battle"] as BoardBattle).foes.clear()
		w.hud.visible = false
		var cam := Camera3D.new()
		w.add_child(cam)
		cam.fov = 55.0
		var mid := (s.global_position + e.global_position) * 0.5 + Vector3.UP * s.half_len * 0.95
		var far := maxf(s.half_len, e.half_len)
		for turned: bool in [false, true]:
			for t: Ship in [s, e]:
				t.brace_now()
				if not turned:
					t.set_process(false)
					ShipRig.pose_yards(t, 0.0)
				else:
					t.set_process(true)
			for v: Array in [["mui", s.forward() * far * 2.2 + Vector3.UP * far * 0.35], ["tren", s.forward() * far * 0.6 + Vector3.UP * far * 2.4], ["gan", s.forward() * far * 0.9 + s.right() * far * 0.5 + Vector3.UP * far * 0.1]]:
				cam.look_at_from_position(mid + v[1], mid, Vector3.UP)
				cam.make_current()
				await w._wait(0.15)
				await w._shot("%s_%s_%s_%s" % [pr[0], pr[1], v[0], "xoay" if turned else "thang"])
		cam.queue_free()
		w._end_boarding(false)
