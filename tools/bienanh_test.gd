extends RefCounted
## Ảnh đáy biển ở các góc cố định (GM_SCENE=bienanh, cần -w và GM_SHOT) để so trước / sau khi sửa phần dưới nước.
## Lần đầu tự tìm chỗ rồi ghi máy quay vào tệp GM_CAMS; các lần sau đọc lại đúng những máy quay đó. GM_ONLY=<tên,tên> chụp một phần.
## Kèm số liệu vẽ của từng cảnh: draw call, tam giác, bộ nhớ hình.

static var w: Node


static func run(world: Node) -> void:
	w = world
	w._test_ship()
	w.weather.call("set_state", "clear", true)
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	w.player_ship.global_position = Vector3(600, 0, -1200)
	w.player_ship.anchored = true
	await w._wait(0.5)
	w.hud.visible = false
	var path := OS.get_environment("GM_CAMS")
	var cams: Dictionary = {}
	if path != "" and FileAccess.file_exists(path):
		cams = JSON.parse_string(FileAccess.get_file_as_string(path))
	else:
		cams = _find()
		if path != "":
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string(JSON.stringify(cams, "\t"))
			f.close()
	var c := Camera3D.new()
	c.fov = 68.0
	c.near = 0.05
	c.far = 3000.0
	w.add_child(c)
	c.current = true
	var fl: SeaFloor = w.sea_floor
	var only := OS.get_environment("GM_ONLY")
	if only.begins_with("mau"):
		await _gallery(c, only)
		w.get_tree().quit()
		return
	if only.begins_with("tan"):
		await _relics(c)
		w.get_tree().quit()
		return
	for nm: String in cams:
		if only != "" and not Array(only.split(",")).any(func(p: String) -> bool: return nm.begins_with(p)):
			continue
		var d: Array = cams[nm]
		w.daynight.call("set_hour", float(d[6]))
		var at := Vector3(d[0], d[1], d[2])
		c.global_position = at
		c.look_at(Vector3(d[3], d[4], d[5]))
		for isl: Island in w.islands:
			if isl is BigIsle and isl.near(at, 260.0):
				(isl as BigIsle).ensure_built()
				(isl as BigIsle).terrain.prepare(Vector2(at.x - isl.position.x, at.z - isl.position.z))
		fl.prepare(at)
		fl.fauna.fill(at)
		await w._wait(2.4)
		await w._shot(nm)
		print("BIENANH ", nm, " y=", snappedf(at.y, 0.1), " gọi vẽ=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			" tam giác=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), "k hình=",
			int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " MB node=", fl.node_count())
	print("BIENANH OK")
	w.get_tree().quit()


## Đi tìm từng loại dấu vết con người và khối đá lớn ngoài khơi rồi chụp gần (GM_ONLY=tan).
static func _relics(c: Camera3D) -> void:
	w.daynight.call("set_hour", 11.0)
	var fl: SeaFloor = w.sea_floor
	var want := {"v_suon": 15.0, "v_suon_b": 12.0, "v_tuong_a": 13.0, "v_thap_canh": 12.0, "v_cot_a": 12.0, "v_chuong": 5.5, "v_ong": 9.0, "v_neo": 5.0, "hang_a": 12.0, "vom_a": 13.0, "vach_a": 16.0, "v_binh_dai": 5.0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 2600:
		if want.is_empty():
			break
		var p := Vector3(rng.randf_range(-1, 1) * Game.WORLD_HALF.x, 0, rng.randf_range(-1, 1) * Game.WORLD_HALF.y) + Game.WORLD_CENTER
		var h := fl.at(p.x, p.z)
		if h > -13.0 or h < -27.0 or fl.site_gap(p) < 80.0 or not w.is_open_sea(p, 200.0):
			continue
		var job := {"key": Vector2i(floori(p.x / SeaFloor.TILE), floori(p.z / SeaFloor.TILE))}
		fl._run_job(job)
		for t: Array in job["plan"]["things"]:
			var id := str(t[0])
			if not want.has(id):
				continue
			var d := float(want[id])
			want.erase(id)
			var k: Vector2i = job["key"]
			var o := (t[2] as Transform3D).origin + Vector3((k.x + 0.5) * SeaFloor.TILE, 0, (k.y + 0.5) * SeaFloor.TILE)
			fl.prepare(o)
			var f := (t[2] as Transform3D).basis.z
			var side := Vector3(f.x, 0, f.z).normalized().rotated(Vector3.UP, 0.6)
			var eye := o + side * d
			eye.y = maxf(o.y + d * 0.28, fl.clear_top(eye.x, eye.z, 0.8) + 1.0)
			c.global_position = eye
			c.look_at(o + Vector3(0, d * 0.10, 0))
			fl.fauna.fill(eye)
			await w._wait(2.0)
			await w._shot("tan_" + id)
			print("BIENANH tan_", id, " ", o.snapped(Vector3.ONE))
			break
	print("BIENANH TAN OK, chưa gặp: ", want.keys())


## Bảng mẫu: bày mọi lưới của SeaKit trên một tấm cát giữa nước để soi hình và sắc (GM_ONLY=mau).
static func _gallery(c: Camera3D, _only: String) -> void:
	w.daynight.call("set_hour", 11.0)
	var o := Vector3(5368.0, -9.0, 2117.0)
	w.sea_floor.prepare(o)
	var root := Node3D.new()
	w.add_child(root)
	root.global_position = o
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	pm.subdivide_width = 40
	pm.subdivide_depth = 40
	var arr := pm.get_mesh_arrays()
	var cols := PackedColorArray()
	cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(Color(0.70, 0.63, 0.48))
	arr[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var fl := MeshInstance3D.new()
	fl.mesh = am
	fl.material_override = Island._terrain_mat()
	root.add_child(fl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var plants: Array = []
	for id: String in SeaKit.KIT:
		if not id.begins_with("tao_be"):
			plants.append(id)
	for i in plants.size():
		var k := 1.6 if float(SeaKit.KIT[plants[i]][3]) < 0.3 else 1.0
		SeaKit._multi(root, plants[i], [[Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3((i % 8 - 3.5) * 1.5, 0.0, -float(i / 8) * 1.7)), SeaKit.tint(plants[i], rng)]], 0.0)
	SeaKit.scatter(root, "kelp", [Transform3D(Basis.from_scale(Vector3(1, 7.6, 1)), Vector3(-9, 0, -8)), Transform3D(Basis.from_scale(Vector3(1, 5.2, 1)), Vector3(-11, 0, -7))], 3)
	var x := 0.0
	var things: Array = SeaKit.THINGS
	for i2 in things.size():
		root.add_child(SeaKit.thing(things[i2], Transform3D(Basis(Vector3.UP, 0.5), Vector3((i2 % 9 - 4) * 5.2, 0.0, -30.0 - float(i2 / 9) * 9.0)), 1.0, false))
	for id2: String in SeaKit.FORMS:
		x += 13.0
		root.add_child(SeaKit.thing(id2, Transform3D(Basis(), Vector3(x - 70.0, 0.4, 40.0)), 1.0, false))
	var shots := [["mau_cay1", Vector3(-2.6, 1.9, 2.6), Vector3(-2.6, 0.2, -1.6)], ["mau_cay2", Vector3(3.0, 1.9, 2.6), Vector3(3.0, 0.2, -1.6)], ["mau_cay3", Vector3(0.0, 2.2, -2.2), Vector3(0.0, 0.1, -6.8)],
		["mau_tao", Vector3(-9, 3.0, -1.0), Vector3(-9.5, 3.2, -8)], ["mau_do1", Vector3(-10, 3.0, -20), Vector3(-10, 1.0, -32)], ["mau_do2", Vector3(8, 3.0, -20), Vector3(8, 1.0, -32)], ["mau_do3", Vector3(0, 5.0, -36), Vector3(0, 1.0, -48)],
		["mau_da1", Vector3(-38, 5.0, 60), Vector3(-38, 2.0, 40)], ["mau_da2", Vector3(-4, 5.0, 60), Vector3(-4, 2.0, 40)], ["mau_da3", Vector3(40, 5.0, 62), Vector3(40, 3.0, 40)]]
	for s: Array in shots:
		c.global_position = o + s[1]
		c.look_at(o + (s[2] as Vector3))
		await w._wait(1.2 if s[0] != "mau_cay1" else 3.0)
		await w._shot(s[0])
	print("BIENANH MAU OK")


static func _find() -> Dictionary:
	var fl: SeaFloor = w.sea_floor
	var T: Script = load("res://tools/daybien_test.gd")
	T.set("w", w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var out := {}
	for b in SeaFloor.BIOME_NAMES.size():
		var nm: String = SeaFloor.BIOME_NAMES[b]
		var p: Vector3 = T.call("find_biome", b, rng)
		if p == Vector3.INF:
			print("BIENANH không có vùng ", nm)
			continue
		p.y = w.terrain_height(p)
		fl.prepare(p)
		var dir := Vector3.FORWARD
		var most := -1
		for k in 12:
			var d := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
			var n := fl._solids_near(p.x + d.x * 14.0, p.z + d.z * 14.0, 8.0).size()
			if n > most:
				most = n
				dir = d
		var eye := p
		eye.y = fl.clear_top(p.x, p.z, 1.2) + 1.8
		_put(out, nm + "_gan", eye, eye + dir * 10.0 + Vector3(0, -1.0, 0), 11.0)
		var e2 := eye + Vector3(0, minf(7.0, -p.y * 0.35), 0) - dir * 6.0
		_put(out, nm + "_rong", e2, p + dir * 12.0, 11.0)
		if nm in ["reef", "ran", "deep", "sau"] or b in [SeaFloor.REEF, SeaFloor.DEEP]:
			_put(out, "dem_" + nm, eye, eye + dir * 10.0 + Vector3(0, -1.0, 0), 23.5)
	# Dốc vực: chỗ đáy tự nhiên dốc nhất.
	var best := 0.0
	var bp := Vector3.ZERO
	var bn := Vector3.ZERO
	for i in 6000:
		var p2 := Vector3(rng.randf_range(-1, 1) * Game.WORLD_HALF.x, 0, rng.randf_range(-1, 1) * Game.WORLD_HALF.y) + Game.WORLD_CENTER
		if fl.site_gap(p2) < 60.0 or not w.is_open_sea(p2, 160.0):
			continue
		var gx := fl.at(p2.x + 6.0, p2.z) - fl.at(p2.x - 6.0, p2.z)
		var gz := fl.at(p2.x, p2.z + 6.0) - fl.at(p2.x, p2.z - 6.0)
		var g := Vector2(gx, gz).length()
		if g > best and fl.at(p2.x, p2.z) < -14.0:
			best = g
			bp = p2
			bn = Vector3(gx, 0, gz).normalized()
	bp.y = w.terrain_height(bp)
	var side := Vector3(-bn.z, 0, bn.x)
	_put(out, "doc_vuc", bp - bn * 9.0 + side * 9.0 + Vector3(0, 5.0, 0), bp + bn * 3.0 - side * 3.0, 11.0)
	# Nước nông ven bãi: đảo nhỏ đầu tiên có thảm đáy và đầm vành san hô.
	var small := 0
	for isl: Island in w.islands:
		if isl is BigIsle:
			if (isl as BigIsle).theme == "atoll":
				(isl as BigIsle).ensure_built()
				var at := isl.position + Vector3(-130, 0, -110)
				at.y = w.terrain_height(at)
				at.y += minf(4.0, -at.y * 0.45)
				_put(out, "nong_dam", at, at + (isl.position - at).normalized() * 10.0 + Vector3(0, -1.6, 0), 11.0)
			continue
		if small >= 2 or not isl.has_meta("seabed"):
			continue
		for a in 24:
			var dr := Vector3(cos(a * TAU / 24.0), 0, sin(a * TAU / 24.0))
			for r in range(20, 400, 3):
				var q := isl.position + dr * float(r)
				var y: float = w.terrain_height(q)
				if y < -3.4 and y > -4.6 and w.terrain_height(q + dr * 24.0) > -12.0 and w.terrain_height(q - dr * 10.0) < 2.0:
					small += 1
					q.y = y + 1.7
					_put(out, "nong_bai%d" % small, q, q + dr.rotated(Vector3.UP, 0.7) * 10.0 + Vector3(0, -2.2, 0), 11.0)
					_put(out, "nhin_len%d" % small, q + Vector3(0, -0.5, 0), q + dr.rotated(Vector3.UP, 0.7) * 10.0 + Vector3(0, 5.0, 0), 11.0)
					break
			if out.has("nong_bai%d" % small):
				break
	for i2: int in [0, 2]:
		var od: DiveSite = w.dive_sites[i2]
		var q2 := od.wreck_pos
		var e3 := q2 + Vector3(13, 5, 13)
		_put(out, "xac_%d" % i2, e3, q2 + Vector3(0, 1.5, 0), 11.0)
	for s: DiveSite in w.dive_sites:
		var kd := str(s.def.get("kind", ""))
		var v: Array = {"warship": [Vector3(24, 8, 10), Vector3(0, 3, 0)], "cave": [Vector3(-24, 6, 14), Vector3(0, 2.5, 2)], "temple": [Vector3(15, 5.5, 26), Vector3(0, 5, 2)]}.get(kd, [])
		if v.is_empty() or out.has("kieu_" + kd):
			continue
		var o := Vector3(s.position.x, s.xf_y, s.position.z)
		var yaw := Basis(Vector3.UP, s._box_yaw)
		_put(out, "kieu_" + kd, o + yaw * (v[0] as Vector3), o + yaw * (v[1] as Vector3), 11.0)
	return out


static func _put(out: Dictionary, nm: String, eye: Vector3, to: Vector3, hour: float) -> void:
	out[nm] = [snappedf(eye.x, 0.01), snappedf(eye.y, 0.01), snappedf(eye.z, 0.01), snappedf(to.x, 0.01), snappedf(to.y, 0.01), snappedf(to.z, 0.01), hour]
