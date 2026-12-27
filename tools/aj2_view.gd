extends RefCounted
## GM_SCENE=aj2: chụp cây, cỏ, đất, đá, bãi cát ở các góc cố định để so trước / sau, kèm FPS từng góc.
## Chạy: GM_NOSAVE=1 GM_SCENE=aj2 GM_SHOT=<thư mục>/a.png tools/run.sh 400 <log> -w --resolution 1920x1080 --path .
## GM_PART = tên góc, cách nhau dấu phẩy (bỏ trống = tất cả). GM_H = giờ trong ngày (mặc định 10).

static var w: Node
static var cam: Camera3D


static func run(world: Node) -> void:
	w = world
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	var h := OS.get_environment("GM_H")
	(w.get("daynight") as Node).call("set_hour", float(h) if h != "" else 10.0)
	(w.get("weather") as Node).call("set_state", "clear", true)
	(w.get("hud") as Object).set("visible", false)
	cam = Camera3D.new()
	cam.far = 7000.0
	cam.near = 0.1
	cam.fov = 65.0
	w.add_child(cam)
	cam.current = true
	await _wait(1.0)
	var want := OS.get_environment("GM_PART").split(",", false)
	for v: Array in [
			["rung", _v_wood.bind("suong_mu", 1.65)], ["dong_co", _v_meadow.bind("suong_mu")], ["bai", _v_beach.bind("suong_mu", 0.7)],
			["bai_2", _v_beach.bind("cat_trang", 2.4)], ["vach", _v_cliff.bind("suong_mu")], ["tau", _v_sea.bind("suong_mu", 130.0, 6.0)],
			["tau_xa", _v_sea.bind("suong_mu", 800.0, 8.0)], ["cao", _v_high.bind("suong_mu")], ["rung_lon", _v_wood.bind("dai_ngan", 1.65)],
			["dao_lon", _v_sea.bind("dai_ngan", 300.0, 8.0)], ["dao_do", _v_meadow.bind("chu_sa")], ["ldia_rung", _v_main.bind(420.0)],
			["ldia_nui", _v_main.bind(1500.0)], ["ldia_bien", _v_main.bind(-260.0)], ["tuyet", _v_wood.bind("tuyet_son", 1.65)],
			["tuyet_xa", _v_sea.bind("thong_trang", 120.0, 6.0)], ["san_ho", _v_beach.bind("vanh_ngoc", 0.4)], ["nui_lua", _v_meadow.bind("hoa_son")],
			["can_canh", _v_close.bind("suong_mu")], ["vach_da", _v_scan.bind(["da_vach_a", "da_vach_b", "da_vach_c"], 1.35, 0)], ["vach_da_2", _v_scan.bind(["da_vach_b"], 1.2, 1)],
			["vach_da_3", _v_scan.bind(["da_vach_c"], 1.4, 2)], ["bo_da", _v_scan.bind(["da_bo_a", "da_bo_b"], 1.6, 0)], ["ruong", _v_crop], ["rap", _v_trample.bind("suong_mu")], ["do_nho", _v_small.bind("suong_mu")]]:
		var qs: Array = [-1] if want.is_empty() or str(v[0]) in want else []
		for q in 3:
			if "%s@%d" % [v[0], q] in want:      # "rung@0" = góc rung ở mức đồ hoạ Thấp (1 Vừa, 2 Cao)
				qs.append(q)
		for q2: int in qs:
			await _one(v, q2)
	print("AJ2 OK")
	w.get_tree().quit()


## Một góc: đứng vào chỗ, đợi yên, đo, chụp. q < 0: giữ mức đồ hoạ đang có.
static func _one(v: Array, q: int) -> void:
	var name := str(v[0])
	var was := Settings.quality
	if q >= 0:
		name += "_q%d" % q
		Settings.quality = q                   # chỉ đổi trong lượt này, không ghi ra đĩa
		Settings.apply()
	await (v[1] as Callable).call()
	await _wait(3.5)
	print("AJ2 ", name, " ", await w._measure(), " mem=", int(OS.get_static_memory_usage() / 1048576.0), "MB vram=",
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), "MB tex=", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0), "MB")
	await w._shot(name)
	if OS.get_environment("GM_AJ2_OFF") != "":
		await _parts(name)
	if q >= 0:
		Settings.quality = was
		Settings.apply()


## GM_AJ2_OFF=1: tắt lần lượt từng phần để biết phần nào tốn GPU (ms mỗi khung).
static func _parts(v: String) -> void:
	var gf: Node3D = w.find_child("GrassField", true, false)
	var vl: Node3D = w.find_child("VegLod", true, false)
	var sun: DirectionalLight3D = w.find_children("*", "DirectionalLight3D", true, false)[0]
	var ms := func() -> String:
		await _wait(0.4)
		var n := Engine.get_frames_drawn()
		var t := Time.get_ticks_usec()
		await _wait(1.5)
		return "%.2f (%dk tam giác, %d lượt vẽ)" % [(Time.get_ticks_usec() - t) / 1000.0 / maxf(Engine.get_frames_drawn() - n, 1),
			int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))]
	var out := "AJ2 tốn %s: đủ %s" % [v, await ms.call()]
	gf.set_process(false)
	out += "  dừng tính cỏ %s" % await ms.call()
	vl.set_process(false)
	out += "  dừng gom cây %s" % await ms.call()
	gf.visible = false
	out += "  bỏ cỏ %s" % await ms.call()
	for lod in 3:
		for c: Node in vl.get_children():
			if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh.mesh in range(VegLod.SP.size()).map(func(sp: int) -> Mesh: return VegLod.mesh(sp, lod)):
				(c as MultiMeshInstance3D).layers = 0
		out += "  bỏ thêm %s %s" % [["cây gần", "cây vừa", "bóng cây"][lod], await ms.call()]
	var rocks: Array = []
	var ids: Array = Array(DirAccess.get_files_at(RockKit.DIR)).filter(func(f: String) -> bool: return f.ends_with(".res") and not f.contains("_col") and not f.contains("tho")).map(func(f: String) -> String: return f.get_basename())
	var ms_rock: Array = []
	for id: String in ids:
		for kind: String in ["", "snow", "lava"]:
			if RockKit._mesh.has(id + kind):
				ms_rock.append(RockKit.mesh(id, kind))
	for g: Node in w.find_children("*", "GeometryInstance3D", true, false):
		var gm: Mesh = (g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null else ((g as MeshInstance3D).mesh if g is MeshInstance3D else null)
		if gm != null and gm in ms_rock and (g as Node3D).visible:
			(g as Node3D).visible = false
			rocks.append(g)
	out += "  bỏ đá %s" % await ms.call()
	var fars: Array = []
	for g2: Node in w.find_children("*", "MultiMeshInstance3D", true, false):
		if (g2 as MultiMeshInstance3D).multimesh != null and (g2 as MultiMeshInstance3D).multimesh.mesh in VegLod._far.values() and (g2 as Node3D).visible:
			(g2 as Node3D).visible = false
			fars.append(g2)
	out += "  bỏ cây xa %s" % await ms.call()
	sun.shadow_enabled = false
	out += "  bỏ mọi bóng %s" % await ms.call()
	sun.shadow_enabled = true
	for c2: Node in vl.get_children():
		if c2 is MultiMeshInstance3D:
			(c2 as MultiMeshInstance3D).layers = 1
	for r: Node3D in rocks + fars:
		r.visible = true
	gf.visible = true
	gf.set_process(true)
	vl.set_process(true)
	print(out)
	print("AJ2 cỏ: hàng đợi ", gf.get("_queue").size(), " đang tính ", not gf.get("_job").is_empty(), " ", gf.get("stats"), "  cây: ", vl.get("stats"), " đợi ", vl.get("_queue").size(), " tác vụ ", vl.get("_task"))


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _isl(id: String) -> Island:
	for i: Island in w.get("islands"):
		if str(i.def["id"]) == id:
			return i
	return null


static func _h(p: Vector3) -> float:
	return float(w.call("terrain_height", p))


static func _put(at: Vector3, aim: Vector3) -> void:
	# Người chơi đứng ngay dưới camera (ô đất mịn, cỏ, thú đều theo camera / người).
	var ch: PlayerCharacter = w.get("character")
	ch.visible = false
	cam.global_position = at
	cam.look_at(aim)


## Đảo lớn dựng dần: tới gần thì dựng hết ngay cho ảnh đủ.
static func _ready_isle(i: Island, near: Vector3) -> void:
	if i is BigIsle:
		var b := i as BigIsle
		cam.global_position = near + Vector3(0, 40, 0)
		b.ensure_built()
		b.terrain.prepare(Vector2(near.x - i.position.x, near.z - i.position.z))
		await _wait(1.0)


static func _slope(p: Vector3, d := 4.0) -> float:
	var h := _h(p)
	return maxf(absf(_h(p + Vector3(d, 0, 0)) - h), absf(_h(p + Vector3(0, 0, d)) - h)) / d


## Trong rừng, ngang mắt người.
static func _v_wood(id: String, eye: float) -> void:
	var i := _isl(id)
	var best := i.position
	var bs := -1e9
	for k in 900:
		var a := k * 2.399963
		var dir := Vector2.from_angle(a)
		var p := i.position + Vector3(dir.x, 0, dir.y) * i.extent(dir) * (0.15 + 0.65 * sqrt(k / 900.0))
		p.y = _h(p)
		if p.y < 5.0 or i.is_built(p.x, p.z, 12.0):
			continue
		var s := i.wood_at(p.x, p.z) * 3.0 - _slope(p) * 4.0 - absf(p.y - 14.0) * 0.02
		if s > bs:
			bs = s
			best = p
	await _ready_isle(i, best)
	best.y = _h(best)
	var fwd := Vector3(0.6, 0, -0.8)
	# Nhìn về phía rậm nhất, không cắm mặt vào sườn dốc.
	var fs := -1e9
	for q in 16:
		var d := Vector3(cos(q * TAU / 16.0), 0, sin(q * TAU / 16.0))
		var sc := i.wood_at(best.x + d.x * 25.0, best.z + d.z * 25.0) - absf(_h(best + d * 14.0) - best.y) * 0.12
		if sc > fs:
			fs = sc
			fwd = d
	_put(best + Vector3(0, eye, 0), best + fwd * 14.0 + Vector3(0, eye + 0.5, 0))


static func _v_meadow(id: String) -> void:
	var i := _isl(id)
	var spot := i.position
	for k in 600:
		var q := i.position + Vector3(cos(k * 0.9), 0, sin(k * 0.9)) * (i.rim(k * 0.9) * (0.75 - 0.6 * k / 600.0))
		var hq := _h(q)
		if hq > 6.0 and hq < 30.0 and not i.is_built(q.x, q.z, 10.0) and _slope(q, 6.0) < 0.18:
			spot = Vector3(q.x, hq, q.z)
			break
	await _ready_isle(i, spot)
	spot.y = _h(spot)
	_put(spot + Vector3(0, 1.9, 4.5), spot + Vector3(0, 0.9, -6.0))


## Đứng trước một vách / tảng bờ quét ảnh (vật thứ n trên các đảo), cách nó k lần bề ngang.
static func _v_scan(ids: Array, k: float, n: int) -> void:
	var found: Array = []
	for i: Island in w.get("islands"):
		for c: Node in i.find_children("*", "GeometryInstance3D", true, false):
			var ms: Mesh = null
			var xfs: Array = []
			if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh != null:
				ms = (c as MultiMeshInstance3D).multimesh.mesh
			elif c is MeshInstance3D:
				ms = (c as MeshInstance3D).mesh
			if ms == null or not ids.any(func(id: String) -> bool: return ms == RockKit.mesh(id)):
				continue
			if c is MultiMeshInstance3D:
				var mm := (c as MultiMeshInstance3D).multimesh
				for j in mm.instance_count:
					xfs.append((c as Node3D).global_transform * mm.get_instance_transform(j))
			else:
				xfs.append((c as Node3D).global_transform)
			for xf: Transform3D in xfs:
				found.append([xf, ms.get_aabb().size, i.def["id"]])
	print("AJ2 scan ", ids, " có ", found.size())
	if found.is_empty():
		return
	var e: Array = found[(n * 7) % found.size()]
	var x: Transform3D = e[0]
	var sz: Vector3 = (e[1] as Vector3) * x.basis.get_scale()
	var f := x.basis.z
	f.y = 0.0
	f = f.normalized()
	var at := x.origin + f * (sz.z * 0.5 + maxf(sz.x, 6.0) * k * 0.6) + f.cross(Vector3.UP) * sz.x * 0.25
	at.y = maxf(_h(at), 0.6) + 1.7
	print("AJ2 scan ở ", e[2], " ", x.origin, " cỡ ", sz)
	_put(at, x.origin + Vector3(0, sz.y * 0.45, 0))


## Người chơi đứng giữa đám cỏ: cỏ quanh chân phải rạp ra.
static func _v_trample(id: String) -> void:
	await _v_close(id)
	var ch: PlayerCharacter = w.get("character")
	var f := -cam.global_transform.basis.z
	var p := cam.global_position + Vector3(f.x, 0, f.z).normalized() * 2.6
	p.y = _h(p)
	ch.global_position = p
	ch.visible = true
	cam.look_at(p + Vector3(0, 0.5, 0))


static func _v_crop() -> void:
	for i: Island in w.get("islands"):
		for c: Node in i.find_children("*", "MultiMeshInstance3D", true, false):
			var mm := (c as MultiMeshInstance3D).multimesh
			if mm == null or not mm.mesh == Island._merged(Island.NATURE + "crops_cornStageD.glb"):
				continue
			var a := (c as Node3D).global_transform * mm.get_instance_transform(0).origin
			var b := (c as Node3D).global_transform * mm.get_instance_transform(mm.instance_count - 1).origin
			var d := (b - a) * Vector3(1, 0, 1)
			var at := a - d.normalized() * 6.0
			at.y = _h(at) + 1.7
			_put(at, (a + b) * 0.5 + Vector3(0, 1.0, 0))
			print("AJ2 ruong ở ", i.def["id"], " ", a)
			return


static func _v_beach(id: String, ang: float) -> void:
	var i := _isl(id)
	var d := Vector3(cos(ang), 0, sin(ang))
	var r := i.extent(Vector2(d.x, d.z)) * 1.3
	while r > 5.0 and _h(i.position + d * r) < 1.0:
		r -= 1.0
	var p := i.position + d * r
	await _ready_isle(i, p)
	p.y = _h(p)
	var along := Vector3(-d.z, 0, d.x)
	_put(p + Vector3(0, 1.65, 0), p + along * 18.0 + d * 1.5 + Vector3(0, 0.6, 0))


static func _v_cliff(id: String) -> void:
	var i := _isl(id)
	var best := i.position
	var bs := 0.0
	for k in 1500:
		var a := k * 2.399963
		var dir := Vector2.from_angle(a)
		var p := i.position + Vector3(dir.x, 0, dir.y) * i.extent(dir) * (0.1 + 0.8 * sqrt(k / 1500.0))
		p.y = _h(p)
		var s := _slope(p, 6.0)
		if s > bs and p.y > 9.0 and not i.is_built(p.x, p.z, 14.0):
			bs = s
			best = p
	var g := Vector3(_h(best + Vector3(4, 0, 0)) - _h(best - Vector3(4, 0, 0)), 0, _h(best + Vector3(0, 0, 4)) - _h(best - Vector3(0, 0, 4))).normalized()
	var at := best - g * 17.0
	at.y = _h(at) + 1.65
	_put(at, best + Vector3(0, 1.0, 0))


static func _v_sea(id: String, off: float, eye: float) -> void:
	var i := _isl(id)
	var od := Vector3(cos(0.7), 0, sin(0.7))
	var at := i.position + od * (i.extent(Vector2(od.x, od.z)) + off) + Vector3(0, eye, 0)
	if i is BigIsle:
		await _ready_isle(i, i.position + od * (i.extent(Vector2(od.x, od.z)) - 100.0))
	_put(at, i.position + Vector3(0, 14.0, 0))


static func _v_high(id: String) -> void:
	await _v_meadow(id)
	var p := cam.global_position
	_put(p + Vector3(0, 26.0, -14.0), p + Vector3(0, -2.0, -70.0))


## Lục địa: s = khoảng cách vào đất liền (âm = ngoài biển nhìn vào), chỗ xa thị trấn.
static func _v_main(s: float) -> void:
	var ml: Mainland = w.get("mainland")
	var v := 4600.0
	var u := ml.coast_u(v)
	var p2 := Mainland.SW * (u + s) + Mainland.ALONG * v
	if s > 0.0:
		var bs := -1e9
		for k in 300:
			var q := Mainland.SW * (u + s + (k % 15) * 12.0) + Mainland.ALONG * (v + (k / 15) * 12.0)
			var sc := ml._forest_k(q.x, q.y) - _slope(Vector3(q.x, 0, q.y)) * 2.5
			if sc > bs:
				bs = sc
				p2 = q
	var p := Vector3(p2.x, 0, p2.y)
	ml.prepare(p)
	await _wait(0.5)
	p.y = maxf(_h(p), 4.0)
	var inl := Vector3(Mainland.SW.x, 0, Mainland.SW.y)
	_put(p + Vector3(0, 1.8, 0), p + (inl + Vector3(0.5, 0, 0.1)) * 20.0 + Vector3(0, 2.6 if s < 1000.0 else 5.0, 0))


## Sát đất: chất lượng cỏ, đất, thân cây khi nhìn từ 1 m.
## Bày mấy món đồ nhỏ thay model Kenney (củi, hoa, chum, bí) thành một hàng để soi hình, cỡ và mặt lưới.
static func _v_small(id: String) -> void:
	await _v_close(id)
	var f := -cam.global_basis.z
	f = Vector3(f.x, 0.0, f.z).normalized()
	var o := cam.global_position + f * 2.6
	var names := ["log_stackLarge", "log_stack", "pot_large", "pot_small", "crop_pumpkin", "flower_redA", "flower_yellowA", "flower_purpleA"]
	for i in names.size():
		var mi := MeshInstance3D.new()
		mi.mesh = Island._merged(Island.NATURE + str(names[i]) + ".glb")
		mi.scale = Vector3.ONE * (1.4 if i < 2 else 1.3)
		w.add_child(mi)
		var q := o + f.cross(Vector3.UP) * ((i - 3.5) * 0.62)
		mi.global_position = Vector3(q.x, o.y - 0.75, q.z)
	cam.global_position.y = o.y + 0.15
	cam.look_at(o + Vector3.DOWN * 0.55)


static func _v_close(id: String) -> void:
	await _v_wood(id, 1.65)
	var p := cam.global_position
	var f := -cam.global_transform.basis.z
	_put(p, p + f * 2.2 + Vector3(0, -1.6, 0))
