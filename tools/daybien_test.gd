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
	if OS.get_environment("GM_PART") != "anh":
		w._enter_deck(Vector3.ZERO, 0.0)         # ảnh: ở bánh lái, để màu nước theo camera (đứng dưới hầm thì coi như khô)
	await w._wait(0.5)
	var part := OS.get_environment("GM_PART")
	if part in ["", "1"]:
		await _floor()
	if part in ["", "2"]:
		await _life()
	if part in ["", "3"]:
		await _sites()
	if part in ["", "4"]:
		await _salvage()
	if part == "tim":
		_find_places()
		await _floor()
	if part == "anh":
		await _photos()
		w.get_tree().quit()
		return
	print("DAYBIEN OK" if bad.is_empty() else "DAYBIEN FAIL: %d lỗi" % bad.size())
	for b: String in bad:
		print("  - ", b)
	w.get_tree().quit()


static var _hits: Array = []
static var _own := true          # tia vừa rồi chạm đáy biển chung (true) hay lưới của đảo / lục địa


## Tìm chỗ trống giữa biển khơi cho một điểm lặn mới: in các chỗ có đáy tự nhiên gần độ sâu muốn đặt nhất.
static func _find_places() -> void:
	var fl: SeaFloor = w.sea_floor
	for isl: Island in w.islands:
		print("DAYBIEN đảo ", isl.def.get("id", ""), " ", isl.position.snapped(Vector3.ONE), " r=", isl.radius, " ", isl.def.get("kind", ""))
	for a: Array in [["temple", -1700, -1500, 22], ["whale", 2300, -900, 17], ["longship", -4600, -9200, 16], ["warship", 7400, -1800, 21], ["harbour", -9400, -3380, 24],
			["pyramid", 8300, 7600, 22], ["capsized", 12900, 5400, 17], ["cave", 3500, 2500, 20], ["whale2", 8600, -7800, 20], ["xa1", -12200, -8800, 20], ["xa2", 13400, -11600, 18], ["xa3", 14600, 9000, 18], ["xa4", -9200, -11200, 20], ["xa5", 6800, -12200, 20], ["xa6", 2600, 11800, 20], ["dong1", 20300, -3400, 18], ["dong2", 20400, 600, 18], ["dong3", 20200, 10200, 18]]:
		var best: Array = []
		for i in 26:
			for j in 26:
				var p := Vector3(float(a[1]) + (i - 13) * 90.0, 0, float(a[2]) + (j - 13) * 90.0)
				if fl.site_gap(p) < 420.0 or not w.is_open_sea(p, 330.0):
					continue
				var dev := 0.0
				for k in 16:
					var q := p + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * (50.0 if k < 8 else 90.0)
					dev += absf(fl.at(q.x, q.z) + float(a[3])) / 16.0
				best.append([dev + p.distance_to(Vector3(a[1], 0, a[2])) * 0.0012, p, dev])
		best.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		print("DAYBIEN chỗ ", a[0], " ", best.slice(0, 3))


static func _ground_hit(p: Vector3) -> float:
	_hits = []
	var ex: Array[RID] = []
	var from := Vector3(p.x, 2.0, p.z)
	for i in 12:
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(p.x, -110.0, p.z), 1)
		q.exclude = ex
		var hit: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return -999.0
		var c: Variant = hit["collider"]
		if c is Island or c is Mainland or c is StaticBody3D and (str((c as Node).name) == "Ground" or (c as Node).get_parent() is Island or (c as Node).get_parent() is Mainland or (c as Node).get_parent() is BigTerrain):
			_own = str((c as Node).name) == "Ground"
			return (hit["position"] as Vector3).y
		_hits.append("%s/%s %.1f" % [(c as Node).get_parent().name, (c as Node).name, (hit["position"] as Vector3).y])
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
		# Hải đồ là hình chữ nhật: chiếu hướng đó ra đúng cạnh.
		var e := Vector3(cos(a), 0, sin(a)) / maxf(absf(cos(a)) / Game.WORLD_HALF.x, absf(sin(a)) / Game.WORLD_HALF.y)
		pts.append(["rìa", Game.WORLD_CENTER + e * 0.9995])
		pts.append(["ngoài rìa", Game.WORLD_CENTER + e * 1.02])
	for isl: Island in w.islands:
		if bool(isl.get("_main")):
			continue
		if isl is BigIsle:
			(isl as BigIsle).ensure_built()
			for i in 6:
				var ab := TAU * (i + rng.randf()) / 6.0
				var rb := (isl as BigIsle).coast_r(Vector2.from_angle(ab))
				for ob: float in [20.0, 50.0, 60.0, 66.0, 80.0, 120.0]:
					pts.append(["đảo lớn " + str(isl.def["id"]), isl.position + Vector3(cos(ab), 0, sin(ab)) * (rb + ob)])
			if (isl as BigIsle).theme == "atoll":
				for i in 6:
					pts.append(["đầm", isl.position + Vector3(cos(i * 1.05), 0, sin(i * 1.05)) * rng.randf_range(60.0, 330.0)])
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
			for k in range(1, 700 if not isl2 is BigIsle else 1500):
				var p3 := isl2.position + d2 * (isl2.radius * 0.9 + k)
				var h2: float = w.terrain_height(p3)
				if h2 < -8.5 and absf(h2 - prev) > worst:
					worst = absf(h2 - prev)
					at = "%s %s" % [isl2.def.get("id", ""), p3.snapped(Vector3.ONE)]
				prev = h2
	ok(worst < 2.5, "nối chân đảo ra khơi liền mạch (bậc lớn nhất %.2f m / m, %s)" % [worst, at])
	# Dựng thật: mặt va chạm khớp terrain_height.
	var cam := _cam()
	var check: Array = []
	for i in range(0, pts.size(), 7):
		check.append(pts[i])
	for q3: Array in pts:
		if str(q3[0]).begins_with("đảo lớn") or q3[0] in ["đầm", "ngoài rìa"]:
			check.append(q3)
	var miss := 0
	var gap := 0.0
	var raw := 0.0
	var land := 0.0
	var gap_at := ""
	var land_at := ""
	for q2: Array in check:
		var p4: Vector3 = q2[1]
		if w.terrain_height(p4) > -2.0:
			continue
		cam.global_position = Vector3(p4.x, 6.0, p4.z)
		if ml.sdist(p4.x, p4.z) > -900.0:
			ml.prepare(p4)               # lưới lục địa cũng dựng theo camera
		for isl3: Island in w.islands:
			if isl3 is BigIsle and isl3.near(p4, 200.0):
				(isl3 as BigIsle).terrain.prepare(Vector2(p4.x - isl3.position.x, p4.z - isl3.position.z))
		fl.prepare(p4)
		await w.get_tree().physics_frame
		await w.get_tree().physics_frame
		for o2: Vector3 in [Vector3.ZERO, Vector3(37, 0, -22), Vector3(-61, 0, 48), Vector3(15, 0, 85)]:
			var p5 := p4 + o2
			var want: float = w.terrain_height(p5)
			if want > -3.0:
				continue
			if want < -9.5:
				raw = maxf(raw, absf(want - fl.sample(p5.x, p5.z, fl._region(p5.x, p5.z)).x))
			var y := _ground_hit(p5)
			if y < -900.0:
				miss += 1
				print("DAYBIEN   hở đáy ở ", q2[0], " ", p5, " muốn ", snappedf(want, 0.1), " tia gặp: ", _hits)
			elif want > -9.5 or not _own:
				if absf(y - want) > land:
					land_at = "%s %s lưới %.2f chuẩn %.2f" % [q2[0], p5.snapped(Vector3.ONE), y, want]
				land = maxf(land, absf(y - want))        # trên chân đảo / bờ: lưới va chạm của đảo, có sẵn từ trước
			elif absf(y - want) > gap:
				gap = absf(y - want)
				gap_at = "%s %s lưới %.2f chuẩn %.2f" % [q2[0], p5.snapped(Vector3.ONE), y, want]
	ok(miss == 0, "đáy kín ở %d chỗ dựng thử" % check.size())
	ok(gap < 0.6, "mặt va chạm của đáy khớp terrain_height (lệch lớn nhất %.2f m, %s)" % [gap, gap_at])
	ok(land < 1.4, "chân đảo, bờ lục địa: lưới của đảo che kín trên đáy (lệch lớn nhất %.2f m, %s)" % [land, land_at])
	ok(raw < 2.6, "chưa dựng hay đã dựng thì terrain_height vẫn gần như nhau (lệch lớn nhất %.2f m)" % raw)
	# Cùng chỗ luôn ra cùng cảnh.
	var here: Vector3 = pts[5][1]
	fl.prepare(here)
	var sig := _sig(fl)
	fl.clear_all()
	fl.prepare(here)
	ok(sig == _sig(fl), "xoá đi dựng lại ra đúng cảnh cũ (%d ô)" % fl._tiles.size())
	print("DAYBIEN ô: ", int(fl.stats["tiles"]), " ô, tính ở luồng phụ trung bình ", snappedf(float(fl.stats["job_ms_sum"]) / maxf(1.0, float(fl.stats["tiles"])), 0.1), " ms, lâu nhất ", snappedf(float(fl.stats["job_ms_max"]), 0.1),
		" ms; đưa vào cảnh lâu nhất ", snappedf(float(fl.stats["apply_ms_max"]), 0.1), " ms; ", fl._tiles.size(), " ô quanh người, ", fl.node_count(), " node")
	var plants := 0
	var empty := 0
	for t: Dictionary in fl._tiles.values():
		for key: String in t["plan"]["mm"]:
			var cnt := (t["plan"]["mm"][key] as PackedFloat32Array).size() / 16
			plants += cnt
			empty += int(cnt == 0)
	ok(plants > 300 and empty == 0, "có cây, đá thật trên đáy (%d cây đá, %d cụm rỗng)" % [plants, empty])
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

static func _dive_at(p: Vector3) -> void:
	w.character.enter_water(p, 0.0)
	w.character.global_position = p
	w.character.breath = 1.0
	w.character.hp = 100.0


static func _life() -> void:
	var fl: SeaFloor = w.sea_floor
	var fa: SeaFauna = fl.fauna
	var cam := _cam()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var seen := {}
	var in_floor := 0
	var out_water := 0
	var in_rock := 0
	var in_diver := 0
	var fish := 0
	var most_s := 0
	var most_c := 0
	var most_n := 0
	var why := {}
	var spots: Array = []
	for b in SeaFloor.BIOME_NAMES.size():
		for i in 2:
			var p := find_biome(b, rng)
			if p != Vector3.INF:
				spots.append([SeaFloor.BIOME_NAMES[b], p])
	for isl: Island in w.islands:
		if isl is BigIsle and (isl as BigIsle).theme == "atoll":
			(isl as BigIsle).ensure_built()
			for i in 2:
				spots.append(["đầm", isl.position + Vector3(-130.0 + 60.0 * i, 0, -110.0 - 30.0 * i)])
	for q: Array in spots:
		var p2: Vector3 = q[1]
		p2.y = w.terrain_height(p2)
		fl.prepare(p2)
		cam.global_position = p2 + Vector3(0, 3, 0)
		_dive_at(Vector3(p2.x, fl.clear_top(p2.x, p2.z, 1.5) + 1.2, p2.z))
		fa.fill(cam.global_position)
		for c: SeaFauna.Critter in fa.critters:
			seen[c.kind] = int(seen.get(c.kind, 0)) + 1
		for s: SeaFauna.School in fa.schools:
			seen[s.key] = int(seen.get(s.key, 0)) + 1
		most_s = maxi(most_s, fa.schools.size())
		most_c = maxi(most_c, fa.critters.size())
		for round in 5:
			await w._wait(0.8)
			w.character.breath = 1.0
			var me: Vector3 = w.character.global_position + Vector3(0, 0.9, 0)
			for s2: SeaFauna.School in fa.schools:
				for i2 in range(0, s2.n, 3):
					var f := s2.fish_pos(i2)
					fish += 1
					if f.y < fl.mesh_at(f.x, f.z) - 0.05:
						in_floor += 1
						why["đáy " + s2.key] = true
					if f.y > Waves.height(f.x, f.z) - 0.15:
						out_water += 1
						why["mặt nước " + s2.key] = true
					for r: Array in fl._solids_near(f.x, f.z, 0.0):
						if f.distance_to(r[0]) < float(r[1]) * 0.80:
							in_rock += 1
							why["đá " + s2.key] = true
					if f.distance_to(me) < 0.45:
						in_diver += 1
						why["người " + s2.key] = true
			for c2: SeaFauna.Critter in fa.critters:
				if c2.kind in ["jelly", "glowjelly", "smoke", "eel"]:
					continue
				var g := c2.position
				if g.y < fl.mesh_at(g.x, g.z) - 0.12:
					in_floor += 1
					why["đáy " + c2.kind] = true
				if g.y > Waves.height(g.x, g.z) + 0.05:
					out_water += 1
					why["mặt nước " + c2.kind] = true
				if not c2.kind in ["octopus", "lobster", "crab"]:
					for r2: Array in fl._solids_near(g.x, g.z, 0.0):
						if g.distance_to(r2[0]) < float(r2[1]) * 0.80:
							in_rock += 1
							why["đá " + c2.kind] = true
		most_n = maxi(most_n, fl.node_count())
	print("DAYBIEN dựng sẵn mesh lúc nạp: ", snappedf(float(fl.stats.get("warm_ms", 0.0)), 1.0), " ms")
	print("DAYBIEN đã gặp: ", seen)
	ok(seen.size() >= 18, "nhiều loài theo vùng (%d loài ở %d chỗ)" % [seen.size(), spots.size()])
	ok(in_floor == 0 and in_rock == 0, "không con nào trong đáy hay trong đá (%d lượt cá; đáy %d, đá %d) %s" % [fish, in_floor, in_rock, why.keys()])
	ok(out_water == 0, "không con nào lên khỏi mặt nước (%d)" % out_water)
	ok(in_diver == 0, "cá không xuyên qua người (%d)" % in_diver)
	ok(most_s <= SeaFauna.MAX_SCHOOLS and most_c <= SeaFauna.MAX_CRITTERS, "số con trong trần (%d đàn, %d con lẻ, %d node kể cả đáy)" % [most_s, most_c, most_n])
	await _scatter(cam, rng)
	await _chase(cam, rng)
	fl.force = false
	fl.clear_all()
	w.character.set("level", "deck")
	w._enter_deck(Vector3.ZERO, 0.0)
	cam.global_position = Vector3(600, 30, -1200)
	await w._wait(0.6)
	ok(fa.schools.is_empty() and fa.critters.is_empty() and not fa.is_processing(), "lên tàu thì không còn con nào")


## Đàn cá tản ra khi người bơi vào giữa.
static func _scatter(cam: Camera3D, rng: RandomNumberGenerator) -> void:
	var fl: SeaFloor = w.sea_floor
	for tries in 12:
		var p := find_biome([SeaFloor.REEF, SeaFloor.KELP][tries % 2], rng)
		if p == Vector3.INF:
			continue
		p.y = w.terrain_height(p)
		fl.prepare(p)
		w.character.global_position = p + Vector3(300, 0, 0)
		cam.global_position = p + Vector3(0, 4, 0)
		fl.fauna.fill(cam.global_position)
		for s: SeaFauna.School in fl.fauna.schools:
			if s.n < 14:
				continue
			await w._wait(0.4)
			var mid := s.position
			var near0 := _near_count(s, mid, 1.6)
			_dive_at(mid - Vector3(0, 0.9, 0))
			await w._wait(1.2)
			var me: Vector3 = w.character.global_position + Vector3(0, 0.9, 0)
			var near1 := _near_count(s, me, 1.2)
			ok(s.panic > 0.6 and near1 == 0, "đàn %s tản ra khi người bơi vào giữa (gần tâm %d con, sau đó sát người %d con, hoảng %.2f)" % [s.key, near0, near1, s.panic])
			return
	ok(false, "không tìm được đàn cá để thử tản")


static func _near_count(s: SeaFauna.School, p: Vector3, r: float) -> int:
	var n := 0
	for i in s.n:
		if s.fish_pos(i).distance_to(p) < r:
			n += 1
	return n


## Cá săn rượt đàn nhỏ, đàn hoảng.
static func _chase(cam: Camera3D, rng: RandomNumberGenerator) -> void:
	var fl: SeaFloor = w.sea_floor
	for tries in 40:
		var p := find_biome([SeaFloor.REEF, SeaFloor.SAND, SeaFloor.KELP, SeaFloor.COLD][tries % 4], rng)
		if p == Vector3.INF:
			continue
		p.y = w.terrain_height(p)
		fl.prepare(p)
		w.character.global_position = p + Vector3(400, 0, 0)
		cam.global_position = p + Vector3(0, 4, 0)
		fl.fauna.fill(cam.global_position)
		for c: SeaFauna.Critter in fl.fauna.critters:
			if c.kind != "hunter":
				continue
			var small := fl.fauna.schools.filter(func(s: SeaFauna.School) -> bool: return float(s.sp["size"]) < 0.36 and s.position.distance_to(c.position) < 36.0)
			if small.is_empty():
				continue
			c.t = 0.0
			var gap := INF
			for s0: SeaFauna.School in small:
				gap = minf(gap, s0.position.distance_to(c.position))
			var struck := false
			var fear := 0.0
			for i in 60:
				await w._wait(0.2)
				w.character.breath = 1.0
				struck = struck or c.state == "strike"
				if c.prey != null and is_instance_valid(c.prey):
					fear = maxf(fear, c.prey.panic)
				if struck and fear > 0.5:
					break
			ok(struck and fear > 0.5, "cá săn rượt đàn nhỏ (đàn gần nhất cách %.0f m, lao vào %s, đàn hoảng %.2f)" % [gap, struck, fear])
			return
	ok(false, "không tìm được chỗ có cá săn cạnh đàn nhỏ")


# ---------- 3. Chỗ lặn ----------

static func _swimmer() -> Array:
	for c: Node in w.character.get_children():
		if c is CollisionShape3D:
			return [(c as CollisionShape3D).shape, (c as CollisionShape3D).position]
	return []


## Thân người bơi quét từ a tới b (vị trí giữa thân); trả phần đường đi được 0..1.
static func _sweep(a: Vector3, b: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _swimmer()[0]
	q.transform = Transform3D(Basis(), a)
	q.motion = b - a
	q.collision_mask = 1
	q.exclude = [w.character.get_rid()]
	return w.get_world_3d().direct_space_state.cast_motion(q)[0]


static func _sites() -> void:
	var fl: SeaFloor = w.sea_floor
	var cam := _cam()
	var kinds := {}
	var gold_old := 0
	var gold_new := 0
	for s: DiveSite in w.dive_sites:
		var kind := str(s.def.get("kind", ""))
		var g := 0
		for c: Dictionary in s.chests:
			g += int(c["gold"])
		for p: Dictionary in s.pearls:
			g += int(p["gold"])
		if kind == "":
			gold_old += g
		else:
			gold_new += g
			kinds[kind] = true
	for s0: DiveSite in w.dive_sites:
		if str(s0.def.get("kind", "")) != "":
			print("DAYBIEN ", s0.def["id"], " dựng ", s0.build_ms, " ms, ", s0.find_children("*", "", true, false).size(), " node, hộp ", s0._box_h.snapped(Vector3.ONE * 0.1), " tâm ", s0._box_c.snapped(Vector3.ONE * 0.1))
	print("DAYBIEN vàng dưới biển: 15 chỗ cũ ", gold_old, ", chỗ mới ", gold_new, " (", snappedf(100.0 * gold_new / maxf(1.0, gold_old), 0.1), " %)")
	ok(kinds.size() >= 6, "có %d kiểu chỗ lặn mới: %s" % [kinds.size(), kinds.keys()])
	for s2: DiveSite in w.dive_sites:
		var id := str(s2.def["id"])
		var kind2 := str(s2.def.get("kind", ""))
		var at := Vector3(s2.position.x, s2.wreck_pos.y, s2.position.z)
		if kind2 != "":
			ok(w.is_open_sea(s2.position, 260.0), "%s ở giữa biển, không vướng đảo hay bờ" % id)
		cam.global_position = at + Vector3(0, 8, 0)
		fl.prepare(at)
		await w._wait(1.0)
		# Cá mập không ở trong khối đặc.
		var stuck := 0
		for k in 4:
			await w._wait(0.4)
			for sh: Variant in s2.sharks:
				if is_instance_valid(sh):
					var pq := PhysicsPointQueryParameters3D.new()
					pq.position = (sh as Node3D).global_position
					pq.collision_mask = 1
					for hit: Dictionary in w.get_world_3d().direct_space_state.intersect_point(pq):
						if hit["collider"] == s2:
							stuck += 1
		ok(stuck == 0, "%s: cá mập không xuyên công trình (%d)" % [id, stuck])
		# Vòng bơi của đàn cá không chạm đá và hộp công trình.
		var clash := 0
		for f: FishSchool in s2.schools:
			for r: Array in s2.rocks:
				var d := Vector2(f.position.x, f.position.z).distance_to(r[0])
				if d < f.radius + float(r[1]) * 0.6 and f.position.y - f.height * 0.5 < float(r[2]) - 0.25:
					clash += 1
		ok(clash == 0, "%s: đàn cá bơi trên đỉnh đá (%d chỗ chạm)" % [id, clash])
		if kind2 == "":
			continue
		# Rương nằm trên nền thật, không lơ lửng, người bơi tới được.
		for c2: Dictionary in s2.chests:
			var cp := (c2["node"] as Node3D).global_position
			var rq := PhysicsRayQueryParameters3D.create(cp + Vector3(0, 0.9, 0), cp - Vector3(0, 1.5, 0), 1)
			var hit2: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(rq)
			var under := absf(float((hit2.get("position", Vector3(0, -999, 0)) as Vector3).y) - cp.y)
			ok(under < 0.32, "%s: rương %s nằm trên nền (lệch %.2f m)" % [id, c2["id"], under])
		# Mỗi lối ra vào: thân người bơi quét lọt, hai chiều.
		var worst := 0.0
		for d2: Array in s2.doors:
			var a: Vector3 = d2[0]
			var b: Vector3 = d2[1]
			var go := minf(_sweep(a, b), _sweep(b, a))
			ok(go > 0.99, "%s: lối vào %s -> %s thông (%.2f)" % [id, a.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1), go])
		# Bơi trên mặt tới ngay trên cửa rồi mới lặn: cửa -> trong -> rương, tính theo lối ngắn nhất tới từng rương.
		worst = 0.0
		for c3: Dictionary in s2.chests:
			var q3 := (c3["node"] as Node3D).global_position
			var near := absf(q3.y) if s2.doors.is_empty() else INF
			for d4: Array in s2.doors:
				near = minf(near, absf((d4[0] as Vector3).y) + (d4[0] as Vector3).distance_to(d4[1]) + (d4[1] as Vector3).distance_to(q3))
			worst = maxf(worst, near)
		var t: float = worst * 2.0 / float(w.character.SWIM)
		ok(t < w.character.BREATH_TIME, "%s: xuống tận rương rồi lên mặt nước hết %.0f giây (hơi thở %.0f giây)" % [id, t, w.character.BREATH_TIME])
		# Nóc công trình dưới sống tàu lớn nhất.
		ok(s2._box_c.y + s2._box_h.y < -6.6, "%s: nóc ở %.1f m, tàu lớn đi qua không chạm" % [id, s2._box_c.y + s2._box_h.y])
	# Người thật bơi vào lòng tàu úp, ngoi vào túi khí lấy hơi rồi bơi ra.
	for s3: DiveSite in w.dive_sites:
		if s3.air.is_empty():
			continue
		var d3: Array = s3.doors[0]
		fl.prepare(s3.wreck_pos)
		_dive_at((d3[0] as Vector3) - Vector3(0, 0.9, 0))
		await w._wait(0.3)
		await _swim_to((d3[1] as Vector3) - Vector3(0, 0.9, 0), 6.0)
		var inside: float = w.character.global_position.distance_to((d3[1] as Vector3) - Vector3(0, 0.9, 0))
		var b0 := 0.4
		w.character.breath = b0
		Input.action_press("jump")
		await w._wait(4.0)
		Input.action_release("jump")
		var head: float = w.character.global_position.y + 1.62
		ok(inside < 1.2 and w.character.breath > b0, "%s: bơi vào lòng tàu (còn cách %.1f m), ngoi vào túi khí thì hơi thở hồi %.2f -> %.2f (đầu cao hơn mặt nước túi khí %.2f m)" % [s3.def["id"], inside, b0, w.character.breath, head - (s3.air[0][0] as Vector3).y])
		await _swim_to((d3[1] as Vector3) - Vector3(0, 0.9, 0), 4.0)
		await _swim_to((d3[0] as Vector3) - Vector3(0, 0.9, 0), 6.0)
		ok(w.character.global_position.distance_to((d3[0] as Vector3) - Vector3(0, 0.9, 0)) < 1.4, "%s: bơi ra được" % s3.def["id"])
	fl.force = false
	fl.clear_all()


## Người chơi tự bơi (bấm phím tiến, camera nhìn về đích) tới p.
static func _swim_to(p: Vector3, secs: float) -> void:
	var ch: CharacterBody3D = w.character
	Input.action_press("move_fwd")
	var t := 0.0
	while t < secs and ch.global_position.distance_to(p) > 0.7:
		var d: Vector3 = p - ch.global_position
		ch.set("cam_yaw", atan2(-d.x, -d.z))
		ch.set("cam_pitch", asin(clampf(d.normalized().y, -1.0, 1.0)))
		await w.get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release("move_fwd")


# ---------- 4. Hàng trôi, rương ----------

static func _salvage() -> void:
	var at := Vector3(620, 0, -1230)
	for i in SalvageKit.KINDS.size():
		var k: String = SalvageKit.KINDS[i]
		var n := SalvageKit.flotsam(k, 11 + i)
		w.add_child(n)
		n.global_position = at + Vector3(i * 14.0, 0, 0)
		var dry := 0
		var awash := 0
		var sunk := 0
		var wet := 0.0
		var m := 0
		for f in 240:
			# Tính xong đo ngay (cùng một thời điểm sóng), như khung hình vẽ ra.
			await w.get_tree().process_frame
			SalvageKit.float_step(n, w.get_process_delta_time())
			if f < 60 or f % 10 != 0:
				continue
			for pc: Node3D in n.get_children():
				var lo := INF
				var hi := -INF
				for mi: Node in pc.find_children("*", "MeshInstance3D", true, false):
					var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).mesh.get_aabb()
					lo = minf(lo, bb.position.y)
					hi = maxf(hi, bb.end.y)
				var wh: float = Waves.height(pc.global_position.x, pc.global_position.z)
				m += 1
				wet += clampf((wh - lo) / maxf(hi - lo, 0.01), 0.0, 1.0)
				if lo > wh - 0.01:
					dry += 1
				if hi < wh + 0.01:
					# Ván mỏng, buồm: sóng liếm qua mặt là đúng, chỉ không được chìm luôn.
					if str(pc.get_meta("kind", "")) in ["board", "planks", "sail"]:
						awash += 1
					else:
						sunk += 1
		ok(dry == 0 and sunk == 0 and awash <= m / 4, "hàng trôi %s: nửa nổi nửa chìm (chìm trung bình %.0f %%, lơ lửng %d, ngập hẳn %d, ván buồm bị sóng liếm qua %d / %d lần đo)" % [k, 100.0 * wet / m, dry, sunk, awash, m])
		n.queue_free()
	# Save cũ: rương đã mở thì nằm mở, rỗng, không tương tác; rương khác còn nguyên, vàng không đổi.
	var bak: Array = Game.chests_opened.duplicate()
	for d0: Dictionary in [w.DIVE_SITES[1], w.DIVE_SITES[w.DIVE_SITES.size() - 1]]:
		var d: Dictionary = d0.duplicate(true)
		var full: Array = []
		for s: DiveSite in w.dive_sites:
			if str(s.def["id"]) == str(d["id"]):
				full = s.chests.map(func(c: Dictionary) -> Array: return [c["id"], c["gold"]])
		var first := "%s_0" % d["id"]
		Game.chests_opened.append(first)
		var s2 := DiveSite.new()
		w.add_child(s2)
		s2.setup(d)
		var left := s2.chests.map(func(c: Dictionary) -> Array: return [c["id"], c["gold"]])
		var lids := 0
		for ln: Node in s2._content.find_children("Lid", "Node3D", true, false):
			if (ln as Node3D).rotation.x < -1.0:
				lids += 1
		var same := left.size() == full.size() - 1 and lids == 1
		if str(d.get("kind", "")) != "":
			same = same and left == full.slice(1)
		ok(same, "%s: rương %s đã mở thì không mở lại (còn %s)" % [d["id"], first, left])
		s2.queue_free()
		Game.chests_opened = bak.duplicate()
	var ids: Array = []
	for s3: DiveSite in w.dive_sites:
		if str(s3.def.get("kind", "")) == "":
			ids.append_array(s3.chests.map(func(c: Dictionary) -> String: return c["id"]))
	ok(ids.size() == 34 and ids[0] == "wreck_hai_au_0" and ids[33] == "wreck_hoang_yen_1", "id rương cũ giữ nguyên (%d rương)" % ids.size())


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
	w.hud.visible = false
	w.daynight.call("set_hour", 11.0)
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
	for kd: String in KIND_VIEW:
		if not _want(kd):
			continue
		var st := _kind_site(kd, rng)
		if st == null:
			print("DAYBIEN không có chỗ dựng ", kd)
			continue
		await w._wait(0.4)
		fl.prepare(st.wreck_pos)
		fl.fauna.fill(st.wreck_pos)
		var c := st.to_global(st._box_c)
		var yaw := Basis(Vector3.UP, st._box_yaw)
		var k := 0
		for v: Array in KIND_VIEW[kd]:
			k += 1
			# [mắt, điểm nhìn] theo khung công trình (x phải, y cao hơn đáy, z trước).
			var o := Vector3(st.position.x, st.xf_y, st.position.z)
			cam.global_position = o + yaw * (v[0] as Vector3)
			cam.global_position.y = maxf(cam.global_position.y, fl.at(cam.global_position.x, cam.global_position.z) + 0.5)
			cam.look_at(o + yaw * (v[1] as Vector3))
			await w._wait(1.6 if k == 1 else 0.4)
			await w._shot("%s_%d" % [kd, k])
		print("DAYBIEN ảnh ", kd, " tâm ", c.snapped(Vector3.ONE), " hộp ", st._box_h)
	if _want("dau"):
		# Đảo lớn: chân đảo nhìn từ ngoài khơi vào (chỗ nối hai mặt đáy) và giữa đầm vành san hô.
		for isl: Island in w.islands:
			if not isl is BigIsle or not (isl as BigIsle).theme in ["atoll", "jungle"]:
				continue
			var big := isl as BigIsle
			big.ensure_built()
			var dr := Vector2.from_angle(2.4)
			var ft := big.position + Vector3(dr.x, 0, dr.y) * (big.coast_r(dr) + 95.0)
			var looks: Array = [["chan_" + str(big.def["id"]), ft, big.position]]
			if big.theme == "atoll":
				looks.append(["dam", big.position + Vector3(-130, 0, -110), big.position])
			for lk: Array in looks:
				var at: Vector3 = lk[1]
				big.terrain.prepare(Vector2(at.x - big.position.x, at.z - big.position.z))
				fl.prepare(at)
				at.y = w.terrain_height(at)
				cam.global_position = at + Vector3(0, minf(4.0, -at.y * 0.45), 0)
				fl.fauna.fill(cam.global_position)
				cam.look_at(cam.global_position + ((lk[2] as Vector3) - (lk[1] as Vector3)).normalized() * 10.0 + Vector3(0, -1.4, 0))
				await w._wait(2.5)
				await w._shot(str(lk[0]))
		# Dấu hiệu nhìn từ mặt nước: ở boong cách 45 m, và cách 260 m.
		var ds: DiveSite = w.dive_sites[0]
		for far: float in [45.0, 260.0]:
			cam.global_position = Vector3(ds.position.x + far, 7.0, ds.position.z + 4.0)
			cam.look_at(Vector3(ds.position.x, 5.0 if far < 100.0 else 14.0, ds.position.z))
			await w._wait(3.0)
			await w._shot("dau_%d" % int(far))
	if _want("cu"):
		# Xác tàu cũ và rạn quanh đảo (đàn cá FishSchool).
		for i: int in [0, 2]:
			var od: DiveSite = w.dive_sites[i]
			var q := od.wreck_pos
			fl.prepare(q)
			fl.fauna.fill(q)
			cam.global_position = q + Vector3(13, 5, 13)
			cam.global_position.y = maxf(cam.global_position.y, fl.at(cam.global_position.x, cam.global_position.z) + 1.0)
			cam.look_at(q + Vector3(0, 1.5, 0))
			await w._wait(1.6)
			await w._shot("cu_%d" % i)
			for sc: Node in od.find_children("*", "FishSchool", true, false):
				cam.global_position = (sc as Node3D).global_position + Vector3(4.5, 0.6, 4.5)
				cam.look_at((sc as Node3D).global_position)
				await w._wait(0.4)
				await w._shot("cu_%d_dan" % i)
				break
	fl.force = false
	await _salvage_photos(cam)


const KIND_VIEW := {
	"temple": [[Vector3(15, 5.5, 26), Vector3(0, 5, 2)], [Vector3(-20, 9, -20), Vector3(0, 3.5, 0)], [Vector3(0.6, 3.2, 3.2), Vector3(0, 3.2, -2.6)], [Vector3(2.0, 3.4, -9.5), Vector3(0.6, 2.2, -4.2)]],
	"pyramid": [[Vector3(15, 6, 27), Vector3(0, 5, 0)], [Vector3(-7, 4, -22), Vector3(0, 3.5, 0)], [Vector3(0, 1.8, -9), Vector3(0.6, 1.2, 0)], [Vector3(10.5, 2.4, 14.5), Vector3(14.6, 1.0, 9.0)]],
	"warship": [[Vector3(24, 8, 10), Vector3(0, 3, 0)], [Vector3(-20, 6, 3), Vector3(0, 3, 0)], [Vector3(-7, 2.2, 0.5), Vector3(3, 2.0, 1)], [Vector3(3, 14, 26), Vector3(0, 2, 0)]],
	"capsized": [[Vector3(-13, 4, 13), Vector3(0, 2.2, 0)], [Vector3(-9, 1.9, 1.5), Vector3(0, 1.9, 1.0)], [Vector3(-1.0, 1.5, 6.5), Vector3(0.3, 2.6, -6)], [Vector3(6, 3, -22), Vector3(0, 2, -8)]],
	"longship": [[Vector3(10, 4.5, 13), Vector3(0, 1.5, 0)], [Vector3(-8, 3, 15), Vector3(0, 2.6, 10)], [Vector3(-3.5, 4.0, -9), Vector3(0, 0.8, 2)], [Vector3(-4.2, 1.6, 9.8), Vector3(-7.5, 1.0, 7.5)]],
	"harbour": [[Vector3(22, 13, 34), Vector3(-2, 3, -4)], [Vector3(-4, 3.2, 9), Vector3(-15, 6, -8)], [Vector3(6, 2.6, -5), Vector3(1, 2.5, -16)], [Vector3(-16, 4.5, 30), Vector3(0, 1.5, 17)], [Vector3(-15.4, 2.0, -6.4), Vector3(-15.6, 9, -8.2)]],
	"cave": [[Vector3(-24, 6, 14), Vector3(0, 2.5, 2)], [Vector3(-17, 1.9, -1.2), Vector3(-8, 1.9, 1.5)], [Vector3(-5, 1.9, 2.6), Vector3(3, 2.0, 4.6)], [Vector3(2, 16, 16), Vector3(0, 2, 4)]],
	"whale": [[Vector3(12, 4.5, 11), Vector3(0, 1.6, 1)], [Vector3(6.5, 1.8, 0.4), Vector3(0, 1.5, 0.6)], [Vector3(0.3, 1.5, 4.0), Vector3(0, 1.8, -6)], [Vector3(-6, 3.5, 12), Vector3(-11, 0.6, 6)]],
}


## Chỗ lặn kiểu kd trên hải đồ; chưa đặt (đang dựng thử) thì dựng tạm ở một bãi cát trống.
static func _kind_site(kd: String, rng: RandomNumberGenerator) -> DiveSite:
	for s: DiveSite in w.dive_sites:
		if str(s.def.get("kind", "")) == kd:
			return s
	var p := find_biome(SeaFloor.SAND, rng)
	if p == Vector3.INF:
		return null
	var d := {"id": "thu_" + kd, "name": "Thử", "kind": kd, "x": p.x, "z": p.z, "depth": 22.0, "seed": 9, "chests": 2, "gold": [500, 500], "pearls": 4, "sharks": 0, "radius": 90.0, "flat": 26.0}
	var fl: SeaFloor = w.sea_floor
	fl._sites.append({"c": Vector2(p.x, p.z), "r": 90.0, "depth": 22.0, "noise": DiveSite.floor_noise(9), "flat": 26.0})
	fl.clear_all()
	fl._regions.clear()
	var site := DiveSite.new()
	w.add_child(site)
	site.setup(d)
	return site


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
			if not s.pearls.is_empty():
				var o: Vector3 = (s.pearls[0]["node"] as Node3D).global_position
				cam.global_position = o + (s.pearls[0]["node"] as Node3D).global_basis.z * 0.75 + Vector3(0.2, 0.5, 0)
				cam.look_at(o + Vector3(0, 0.08, 0))
				await w._wait(0.5)
				await w._shot("trai_ngoc")
			w.sea_floor.force = false
