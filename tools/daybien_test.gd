extends RefCounted
## AH12–AH14: đáy biển kín hải đồ, sinh vật biển, chỗ lặn nhiều kiểu, hàng trôi. GM_SCENE=daybien.
## GM_PART: 1 đáy biển, 2 sinh vật, 3 chỗ lặn, 4 hàng trôi và rương (bỏ trống = cả bốn), "anh" = chụp ảnh (cần -w, GM_SHOT;
## GM_ONLY=<tên> chụp một cảnh). In "DAYBIEN OK" hoặc "DAYBIEN FAIL".

static var bad: Array = []
static var w: Node


static func ok(cond: bool, text: String) -> void:
	print("DAYBIEN ", "ok   " if cond else "LỖI  ", text)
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
	var part := OS.get_environment("GM_PART")
	if part in ["", "1"]:
		await _floor()
	if part in ["", "2"]:
		await _life()
	if part == "anh":
		await _photos()
		w.get_tree().quit()
		return
	print("DAYBIEN OK" if bad.is_empty() else "DAYBIEN FAIL: %d lỗi" % bad.size())
	for b: String in bad:
		print("  - ", b)
	w.get_tree().quit()


static func _ground_hit(p: Vector3) -> float:
	var ex: Array[RID] = []
	var from := Vector3(p.x, 2.0, p.z)
	for i in 12:
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(p.x, -110.0, p.z), 1)
		q.exclude = ex
		var hit: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return -999.0
		var c: Variant = hit["collider"]
		if c is StaticBody3D and (str((c as Node).name) == "Ground" or (c as Node).get_parent() is Island or (c as Node).get_parent() is Mainland):
			return (hit["position"] as Vector3).y
		ex.append(hit["rid"])
	return -998.0


# ---------- 1. Đáy biển ----------

static func _floor() -> void:
	var fl: SeaFloor = w.sea_floor
	await w._wait(0.6)
	ok(not fl.active and fl._tiles.is_empty() and fl.node_count() <= 1, "đi tàu trên mặt: không dựng gì (ô=%d)" % fl._tiles.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var pts: Array = []
	for i in 240:
		pts.append(["biển", Vector3(rng.randf_range(-1, 1) * Game.WORLD_HALF.x + Game.WORLD_CENTER.x, 0, rng.randf_range(-1, 1) * Game.WORLD_HALF.y + Game.WORLD_CENTER.z)])
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(["rìa", Game.WORLD_CENTER + Vector3(cos(a), 0, sin(a)) * (Game.WORLD_RADIUS - 5.0)])
		pts.append(["ngoài rìa", Game.WORLD_CENTER + Vector3(cos(a), 0, sin(a)) * (Game.WORLD_RADIUS + 250.0)])
	for isl: Island in w.islands:
		if bool(isl.get("_main")):
			continue
		for i in 3:
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a), 0, sin(a))
			var d := 10.0
			while d < 2500.0 and w.terrain_height(isl.position + dir * d) > -9.0 or d < isl.radius * 0.5:
				d += 4.0
			for o: float in [-6.0, 2.0, 18.0, 70.0]:
				pts.append(["bờ " + str(isl.def.get("id", "")), isl.position + dir * (d + o)])
	var ml: Mainland = w.mainland
	var got := 0
	for i in 4000:
		if got >= 40:
			break
		var p := Vector3(rng.randf_range(-1, 1) * Game.WORLD_HALF.x + Game.WORLD_CENTER.x, 0, rng.randf_range(-1, 1) * Game.WORLD_HALF.y + Game.WORLD_CENTER.z)
		var mh := ml.height(p.x, p.z)
		if mh < -4.0 and mh > -29.0:
			got += 1
			pts.append(["lục địa", p])
	for s: Dictionary in w.DIVE_SITES:
		pts.append(["điểm lặn " + str(s["id"]), Vector3(float(s["x"]) + 60.0, 0, float(s["z"]))])
	var lo := 0.0
	var hi := -99.0
	var hist := {}
	var t0 := Time.get_ticks_usec()
	for q: Array in pts:
		var p2: Vector3 = q[1]
		var h: float = w.terrain_height(p2)
		if q[0] in ["biển", "rìa", "ngoài rìa"] and h < -9.5:
			lo = minf(lo, h)
			hi = maxf(hi, h)
			hist[int(-h / 10.0) * 10] = int(hist.get(int(-h / 10.0) * 10, 0)) + 1
		if is_nan(h) or h < -90.0:
			ok(false, "%s %s: không có đáy (%.1f)" % [q[0], p2, h])
	print("DAYBIEN ", pts.size(), " điểm, đáy sâu từ ", snappedf(-hi, 0.1), " tới ", snappedf(-lo, 0.1), " m, phân bố ", hist, ", ", snappedf((Time.get_ticks_usec() - t0) / float(pts.size()), 0.1), " µs mỗi lần hỏi")
	t0 = Time.get_ticks_usec()
	for q: Array in pts:
		w.land_height(q[1])
	print("DAYBIEN riêng phần đất (cách hỏi cũ) ", snappedf((Time.get_ticks_usec() - t0) / float(pts.size()), 0.1), " µs")
	ok(hi <= -9.5 and lo < -45.0, "có thềm nông lẫn rãnh sâu")
	# Không có bậc hở: đi thẳng từ đảo ra khơi, mỗi mét không đổi quá 2,5 m.
	var worst := 0.0
	var at := ""
	for isl2: Island in w.islands:
		for i in 4:
			var a2 := TAU * i / 4.0 + 0.4
			var d2 := Vector3(cos(a2), 0, sin(a2))
			var prev: float = w.terrain_height(isl2.position + d2 * isl2.radius * 0.9)
			for k in range(1, 700):
				var p3 := isl2.position + d2 * (isl2.radius * 0.9 + k)
				var h2: float = w.terrain_height(p3)
				if h2 < -8.5 and absf(h2 - prev) > worst:
					worst = absf(h2 - prev)
					at = "%s %s" % [isl2.def.get("id", ""), p3.snapped(Vector3.ONE)]
				prev = h2
	ok(worst < 2.5, "nối chân đảo ra khơi liền mạch (bậc lớn nhất %.2f m / m, %s)" % [worst, at])
	# Dựng thật: mặt va chạm khớp terrain_height.
	var check: Array = []
	for i in range(0, pts.size(), 7):
		check.append(pts[i])
	var miss := 0
	var gap := 0.0
	var gap_at := ""
	for q2: Array in check:
		var p4: Vector3 = q2[1]
		if w.terrain_height(p4) > -2.0:
			continue
		fl.prepare(p4)
		await w.get_tree().physics_frame
		await w.get_tree().physics_frame
		for o2: Vector3 in [Vector3.ZERO, Vector3(37, 0, -22), Vector3(-61, 0, 48), Vector3(15, 0, 85)]:
			var p5 := p4 + o2
			var want: float = w.terrain_height(p5)
			if want > -3.0:
				continue
			var y := _ground_hit(p5)
			if y < -900.0:
				miss += 1
				print("DAYBIEN   hở đáy ở ", q2[0], " ", p5, " muốn ", snappedf(want, 0.1))
			elif absf(y - want) > gap:
				gap = absf(y - want)
				gap_at = "%s %s lưới %.2f chuẩn %.2f" % [q2[0], p5.snapped(Vector3.ONE), y, want]
	ok(miss == 0, "đáy kín ở %d chỗ dựng thử" % check.size())
	ok(gap < 1.3, "mặt đáy khớp terrain_height (lệch lớn nhất %.2f m, %s)" % [gap, gap_at])
	# Cùng chỗ luôn ra cùng cảnh.
	var here: Vector3 = pts[5][1]
	fl.prepare(here)
	var sig := _sig(fl)
	fl.clear_all()
	fl.prepare(here)
	ok(sig == _sig(fl), "xoá đi dựng lại ra đúng cảnh cũ (%d ô)" % fl._tiles.size())
	print("DAYBIEN ô: ", int(fl.stats["tiles"]), " ô, tính ở luồng phụ trung bình ", snappedf(float(fl.stats["job_ms_sum"]) / maxf(1.0, float(fl.stats["tiles"])), 0.1), " ms, lâu nhất ", snappedf(float(fl.stats["job_ms_max"]), 0.1),
		" ms; đưa vào cảnh lâu nhất ", snappedf(float(fl.stats["apply_ms_max"]), 0.1), " ms; ", fl._tiles.size(), " ô quanh người, ", fl.node_count(), " node")
	ok(fl.node_count() < 1600, "số node trong mức (%d)" % fl.node_count())
	fl.force = false
	fl.clear_all()
	await w._wait(0.5)
	ok(fl._tiles.is_empty() and not fl.active, "lên khỏi nước thì dọn sạch")


static func _sig(fl: SeaFloor) -> int:
	var out := 0
	for k: Vector2i in fl._tiles:
		var t: Dictionary = fl._tiles[k]
		out ^= hash([k, t["heights"], t["plan"]["rocks"], t["plan"]["mm"], t["plan"]["fauna"]])
	return out


# ---------- 2. Sinh vật ----------

static func _life() -> void:
	pass


# ---------- Ảnh ----------

static func _want(nm: String) -> bool:
	var only := OS.get_environment("GM_ONLY")
	return only == "" or nm in only.split(",")


static func _cam() -> Camera3D:
	var c := Camera3D.new()
	c.fov = 68.0
	c.near = 0.05
	c.far = 3000.0
	w.add_child(c)
	c.current = true
	return c


static func find_biome(b: int, rng: RandomNumberGenerator, near := Vector3.INF) -> Vector3:
	var fl: SeaFloor = w.sea_floor
	var best := Vector3.INF
	var score := 0.0
	for i in 9000:
		var p := Vector3(rng.randf_range(-1, 1) * Game.WORLD_HALF.x, 0, rng.randf_range(-1, 1) * Game.WORLD_HALF.y) + Game.WORLD_CENTER
		if near != Vector3.INF:
			p = near + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 1500.0
		if fl.site_gap(p) < 60.0 or not w.is_open_sea(p, 160.0):
			continue
		var q := fl.biome_at(p)
		if int(q[0]) != b or float(q[1]) <= score:
			continue
		score = float(q[1])
		best = p
		if score > 0.97:
			break
	return best


static func _photos() -> void:
	var fl: SeaFloor = w.sea_floor
	var cam := _cam()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 if OS.get_environment("GM_SEED") == "" else int(OS.get_environment("GM_SEED"))
	for b in SeaFloor.BIOME_NAMES.size():
		var nm: String = SeaFloor.BIOME_NAMES[b]
		if not _want(nm):
			continue
		var p := find_biome(b, rng)
		if p == Vector3.INF:
			print("DAYBIEN không tìm thấy vùng ", nm)
			continue
		p.y = w.terrain_height(p)
		fl.prepare(p)
		cam.global_position = p + Vector3(0, 2.6, 0)
		fl.fauna.fill(cam.global_position)
		# Hướng nhìn có nhiều thứ nhất.
		var dir := Vector3.FORWARD
		var most := -1
		for k in 12:
			var d := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
			var n := fl._solids_near(p.x + d.x * 14.0, p.z + d.z * 14.0, 8.0).size() * 2
			for s: SeaFauna.School in fl.fauna.schools:
				var to := s.position - p
				if to.length() < 28.0 and to.normalized().dot(d) > 0.85:
					n += 4
			if n > most:
				most = n
				dir = d
		cam.global_position.y = fl.clear_top(p.x, p.z, 1.2) + 1.8
		cam.look_at(cam.global_position + dir * 10.0 + Vector3(0, -1.0, 0))
		await w._wait(2.5)
		print("DAYBIEN ảnh ", nm, " tại ", p.snapped(Vector3.ONE), " đàn=", fl.fauna.schools.map(func(s: SeaFauna.School) -> String: return "%s x%d" % [s.key, s.n]), " lẻ=", fl.fauna.critters.map(func(c: SeaFauna.Critter) -> String: return c.kind))
		await w._shot(nm + "_gan")
		cam.global_position += Vector3(0, minf(7.0, -p.y * 0.35), 0) - dir * 6.0
		cam.look_at(p + dir * 12.0)
		await w._wait(1.0)
		await w._shot(nm + "_rong")
		# Con lẻ gần nhất.
		var c2: SeaFauna.Critter = null
		for c: SeaFauna.Critter in fl.fauna.critters:
			if c.kind != "smoke" and (c2 == null or c.position.distance_to(p) < c2.position.distance_to(p)):
				c2 = c
		if c2 != null:
			var far := {"crab": 0.9, "lobster": 1.0, "eel": 1.9, "octopus": 1.7, "manta": 6.0, "turtle": 2.4, "jelly": 5.0, "glowjelly": 5.0}
			var r: float = far.get(c2.kind, 2.6)
			for tries in 2:
				cam.global_position = c2.position + (c2.dir + Vector3(c2.dir.z, 0, -c2.dir.x) * 0.9).normalized() * r + Vector3(0, r * 0.35, 0)
				cam.global_position.y = maxf(cam.global_position.y, fl.at(cam.global_position.x, cam.global_position.z) + 0.3)
				cam.look_at(c2.position + Vector3(0, 0.1, 0))
				await w._wait(0.5 if tries == 0 else 0.03)
			await w._shot(nm + "_" + c2.kind)
	fl.force = false
	await _salvage_photos(cam)


static func _salvage_photos(cam: Camera3D) -> void:
	var at := Vector3(620, 0, -1230)
	for i in SalvageKit.KINDS.size():
		var k: String = SalvageKit.KINDS[i]
		if not _want(k):
			continue
		var n := SalvageKit.flotsam(k, 11 + i)
		w.add_child(n)
		n.global_position = at + Vector3(i * 14.0, 0, 0)
		for f in 90:
			SalvageKit.float_step(n, 1.0 / 60.0)
			var p := (n.get_child(0) as Node3D).global_position
			cam.global_position = p + Vector3(1.5, 1.15, 1.9)
			cam.look_at(p + Vector3(0, 0.05, 0))
			await w.get_tree().process_frame
		await w._shot("hang_" + k)
		if k == "barrel":
			cam.global_position += Vector3(4.0, 3.5, 5.0)
			cam.look_at((n.get_child(0) as Node3D).global_position)
			await w._wait(0.05)
			await w._shot("hang_cum")
		n.queue_free()
	if _want("ruong_day"):
		var s: DiveSite = w.dive_sites[0]
		if not s.chests.is_empty():
			var c: Node3D = s.chests[0]["node"]
			var g := c.global_position
			w.sea_floor.prepare(g)
			cam.global_position = g + c.global_basis.z.normalized() * 1.7 + Vector3(0.5, 1.1, 0)
			cam.look_at(g + Vector3(0, 0.3, 0))
			await w._wait(1.6)
			await w._shot("ruong_day")
			SalvageKit.open_chest(c)
			await w._wait(0.8)
			await w._shot("ruong_mo")
			w.sea_floor.force = false
