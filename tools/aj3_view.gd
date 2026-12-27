extends RefCounted
## GM_SCENE=aj3: chụp nhà cửa, mặt phố, đồ vật trên bờ ở các góc cố định để so trước / sau, in lượt vẽ, tam giác, bộ nhớ hình từng góc.
## Chạy: GM_NOSAVE=1 GM_SCENE=aj3 GM_SHOT=<thư mục>/a.png tools/run.sh 500 <log> -w --resolution 1920x1080 --path .
## GM_PART = tên góc, cách nhau dấu phẩy (bỏ trống = tất cả); "quay" = trung bình 24 hướng nhìn giữa phố. GM_SHOT trống thì chỉ đo.

static var w: Node
static var cam: Camera3D


static func run(world: Node) -> void:
	w = world
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	Game.notoriety = 0.0
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("weather") as Node).set("forced", true)
	(w.get("weather") as Node).call("set_state", "clear", true)
	(w.get("hud") as CanvasLayer).visible = false
	cam = Camera3D.new()
	cam.far = 7000.0
	cam.near = 0.1
	cam.fov = 60.0
	w.add_child(cam)
	var b := _isl("binh_minh")
	var lh := _isl("lam_hai")
	# [tên, đảo, giờ, chỗ đứng (cục bộ đảo), nhìn vào]; điểm = [vào trong đất, sang ngang, cao trên mặt đất] tính từ tâm phố.
	var list: Array = []
	for h: Array in [[10.0, "10"], [17.67, "1740"], [22.0, "22"]]:
		list.append(["pho_" + str(h[1]), b, h[0], _t(b, -34.0, 0.0, 6.0), _t(b, 0.0, 0.0, 1.5)])
	list.append_array([
		["hem_10", b, 10.0, _t(b, 6.0, 0.0, 1.8), _t(b, -40.0, 0.0, 2.5)],
		["nha_10", b, 10.0, _t(b, -15.0, -7.0, 1.7), _t(b, -10.0, -20.0, 2.6)],
		["nha2_10", b, 15.5, _t(b, -13.0, 5.0, 1.7), _t(b, -7.0, 19.0, 3.0)],
		["cho_10", b, 10.0, _t(b, -11.0, -3.5, 1.65), _t(b, 4.0, 3.0, 0.9)],
		["cang_10", b, 10.0, _t(b, -78.0, 9.0, 4.5), _t(b, -20.0, 0.0, 2.0)],
		["tren_10", b, 10.0, _t(b, -46.0, 30.0, 24.0), _t(b, 4.0, -4.0, 0.0)],
		["thu_phu_10", lh, 10.0, _t(lh, 88.0, 1.5, 1.8), _t(lh, 150.0, 0.0, 4.0)],
		["thu_phu_17", lh, 17.0, _t(lh, 134.0, -24.0, 1.8), _t(lh, 128.0, 30.0, 3.0)],
		["quang_truong", lh, 10.0, _t(lh, 150.0, 6.0, 1.8), _t(lh, 166.0, -20.0, 1.5)],
	])
	for id: String in ["kim_sa", "vong_hai"]:
		var t := _isl(id)
		var vs: Array = t.get_meta("o4c_views", [])
		for j in mini(3, vs.size()):
			list.append(["%s_%d" % [id, j], t, 10.0, vs[j][1], vs[j][2]])
	var rd := _isl("rach_dua")
	var vc: Vector2 = rd._special["village"][0]
	var vd: Vector2 = rd._special["village"][1]
	list.append(["lang_10", rd, 10.0, _g(rd, vc + vd * 13.0 + Vector2(-vd.y, vd.x) * 4.0, 1.8), _g(rd, vc - vd * 8.0, 1.6)])
	var ft := _isl("ghenh_da")
	var fp: Vector3 = ft.fort_site["pos"] - ft.position
	var fd := Vector2(sin(float(ft.fort_site["yaw"])), cos(float(ft.fort_site["yaw"])))
	list.append(["phao_dai_10", ft, 10.0, _g(ft, Vector2(fp.x, fp.z) - fd * 52.0 + Vector2(-fd.y, fd.x) * 16.0, 3.0), fp + Vector3(0, 4.0, 0)])
	list.append(["phao_dai_trong", ft, 10.0, fp + Vector3(-fd.x * 13.0, 2.2, -fd.y * 13.0), fp + Vector3(fd.x * 10.0, 2.5, fd.y * 10.0)])
	for i: Island in w.get("islands"):
		if not i.camps.is_empty() and not (i is BigIsle):
			var cp: Vector3 = i.camps[0]["pos"] - i.position
			var g: Vector3 = i.camps[0]["gate_dir"]
			list.append(["trai_10", i, 10.0, _g(i, Vector2(cp.x + g.x * 13.0, cp.z + g.z * 13.0), 1.8), cp + Vector3(0, 1.2, 0)])
			list.append(["trai_trong", i, 10.0, _g(i, Vector2(cp.x + g.x * 5.0 - g.z * 3.0, cp.z + g.z * 5.0 + g.x * 3.0), 1.7), cp - g * 5.0 + Vector3(0, 0.9, 0)])
			break
	var want := OS.get_environment("GM_PART").split(",", false)
	for v: Array in list:
		if want.is_empty() or str(v[0]) in want:
			await _one(v)
	if want.is_empty() or "quay" in want:
		for q: Array in [["binh_minh", b, _t(b, -6.0, 3.0, 1.7)], ["lam_hai", lh, _t(lh, 130.0, 2.0, 1.7)], ["kim_sa", _isl("kim_sa"), _t(_isl("kim_sa"), 60.0, 2.0, 1.7)]]:
			await _spin(q)
	print("AJ3 OK")
	w.get_tree().quit()


static func _isl(id: String) -> Island:
	for i: Island in w.get("islands"):
		if str(i.def["id"]) == id:
			return i
	return null


## Điểm quanh tâm phố của đảo: a = lùi vào đất liền, b = sang ngang, y = cao trên mặt đất.
static func _t(i: Island, a: float, b: float, y: float) -> Vector3:
	var side := Vector2(-i.port_dir.y, i.port_dir.x)
	return _g(i, i.town_center - i.port_dir * a + side * b, y)


static func _g(i: Island, p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, maxf(i.height_local(p.x, p.y), 0.6) + y, p.y)


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _go(i: Island, at: Vector3) -> void:
	var ch: PlayerCharacter = w.get("character")
	if w.get("_land_island") != i:
		var port := i if i.has_port else _isl("binh_minh")
		w.call("_do_land", {"type": "port", "island": port})
		await _wait(0.5)
		w.set("_land_island", i)
	ch.place(i.position + at + Vector3(0, 0.3, 0), 0.0)
	ch.visible = false
	cam.current = true


static func _cost() -> Array:
	await RenderingServer.frame_post_draw
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]


static func _mem() -> String:
	return "hinh=%dMB anh=%dMB dem=%dMB" % [int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
		int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0)]


static func _one(v: Array) -> void:
	var i: Island = v[1]
	(w.get("daynight") as Node).call("set_hour", float(v[2]))
	await _go(i, v[3])
	cam.global_position = i.position + (v[3] as Vector3)
	cam.look_at(i.position + (v[4] as Vector3))
	await _wait(4.0)
	var c: Array = await _cost()
	print("AJ3 ", v[0], " ve=", c[0], " tam_giac=", int(c[1]) / 1000, "k ", _mem())
	await w.call("_shot", str(v[0]))


## Trung bình 24 hướng nhìn từ một chỗ giữa phố.
static func _spin(q: Array) -> void:
	var i: Island = q[1]
	(w.get("daynight") as Node).call("set_hour", 10.0)
	await _go(i, q[2])
	cam.global_position = i.position + (q[2] as Vector3)
	await _wait(5.0)
	var s := [0.0, 0.0]
	for k in 24:
		cam.rotation = Vector3(-0.04, TAU * k / 24.0, 0.0)
		await w.get_tree().process_frame
		await w.get_tree().process_frame
		var c: Array = await _cost()
		s[0] += float(c[0])
		s[1] += float(c[1])
	print("AJ3 QUAY ", q[0], " ve=", int(s[0] / 24.0), " tam_giac=", int(s[1] / 24000.0), "k ", _mem())
