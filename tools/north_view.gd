extends RefCounted
## Ảnh hai đảo lớn AS1 để soát: GM_SCENE=daolon GM_PART=anh (chạy -w, GM_SHOT=<png>). GM_ISLE=<id>, GM_VIEW=<tên,tên> để chụp vài góc.

static var w: Node


static func run(world: Node) -> void:
	w = world
	w.get("hud").set("visible", false)
	var only := OS.get_environment("GM_ISLE")
	for i: Island in w.get("islands"):
		if i is BigIsle and str(i.def["id"]) in ["vach_gio", "vuon_nho"] and (only == "" or str(i.def["id"]) == only):
			await _isle(i as BigIsle)


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _view(b: BigIsle, from: Vector3, to: Vector3, name_: String, fov := 60.0) -> void:
	var want := OS.get_environment("GM_VIEW")
	if want != "" and not name_ in want.split(","):
		return
	var cam := Camera3D.new()
	cam.far = 9000.0
	cam.fov = fov
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(to)
	var old := w.get_viewport().get_camera_3d()
	cam.current = true
	b.terrain.prepare(Vector2(from.x - b.position.x, from.z - b.position.z))
	b.terrain.prepare(Vector2(to.x - b.position.x, to.z - b.position.z))
	await _wait(3.2)
	await w.call("_shot", str(b.def["id"]) + "_" + name_)
	if is_instance_valid(old):
		old.current = true
	cam.queue_free()
	await _wait(0.1)


static func _g(b: BigIsle, l: Vector2, dy := 0.0) -> Vector3:
	return Vector3(b.position.x + l.x, maxf(b.th(l.x, l.y), 0.0) + dy, b.position.z + l.y)


static func _isle(b: BigIsle) -> void:
	var d := b.port_dir
	var sd := d.orthogonal()
	(w.get("player_ship") as Ship).global_position = b.mooring.origin
	b.ensure_built()
	w.call("_do_land", {"type": "port", "island": b})
	(w.get("character") as Node3D).call("place", _g(b, b._cp(-30.0, 0.0), 0.4), 0.0)
	await _wait(1.0)
	var tc := b.town_center
	await _view(b, _g(b, d * (b.coast_r(d) + 900.0), 7.0), _g(b, tc, 30.0), "bien_xa", 55.0)
	await _view(b, _g(b, d * (b.coast_r(d) + 230.0) + sd * 120.0, 9.0), _g(b, tc, 10.0), "bien_gan", 65.0)
	var e := d.rotated(PI * 0.62)
	await _view(b, _g(b, e * (b.coast_r(e) + 260.0), 6.0), _g(b, e * (b.coast_r(e) - 120.0), 14.0), "bo_hong", 65.0)
	e = d.rotated(PI)
	await _view(b, _g(b, e * (b.coast_r(e) + 420.0), 40.0), _g(b, e * (b.coast_r(e) - 220.0), 18.0), "bo_sau", 65.0)
	await _view(b, _g(b, tc + d * 34.0 + sd * 8.0, 2.2), _g(b, tc - d * 40.0, 4.0), "cang", 70.0)
	await _view(b, b.position + Vector3(d.x, 0, d.y) * 1250.0 + Vector3(0, 520, 0), b.position + Vector3(0, 20, 0), "tren_1")
	await _view(b, b.position - Vector3(d.x, 0, d.y) * 1250.0 + Vector3(0, 520, 0), b.position + Vector3(0, 20, 0), "tren_2")
	await _view(b, b.position + Vector3(sd.x, 0, sd.y) * 200.0 + Vector3(0, 1500, 0), b.position, "tren_3")
	for p: Dictionary in b.pois:
		var c: Vector2 = p["pos"]
		var f: Vector2 = p.get("dir", (tc - c).normalized())
		var r := float(p["r"])
		var s := f.orthogonal()
		match str(p["kind"]):
			"circle":
				await _view(b, _g(b, c + (f + s * 0.4).normalized() * 25.0, 2.4), _g(b, c, 1.6), p["id"], 60.0)
				await _view(b, _g(b, c + s * 5.0 - f * 3.0, 1.8), _g(b, c - s * 12.0, 2.0), str(p["id"]) + "_2", 70.0)
			"abbey":
				await _view(b, _g(b, c + f * 34.0 - s * 16.0, 4.0), _g(b, c, 3.5), p["id"], 62.0)
				await _view(b, _g(b, c + f * 6.0 + s * 22.0, 7.0), _g(b, c - f * 6.0 - s * 2.0, 2.0), str(p["id"]) + "_2", 66.0)
				await _view(b, _g(b, c + f * 6.0 - s * 27.0, 5.0), _g(b, c - f * 6.0 - s * 2.0, 2.0), str(p["id"]) + "_3", 66.0)
			"whaling":
				await _view(b, _g(b, c - f * 32.0 + s * 3.0, 3.0), _g(b, c + f * 10.0, 1.5), p["id"], 66.0)
				await _view(b, _g(b, c + f * 34.0 + s * 26.0, 5.0), _g(b, c - f * 4.0, 1.5), str(p["id"]) + "_2", 66.0)
				await _view(b, _g(b, c + f * 2.0 - s * 27.0, 3.0), _g(b, c + f * 10.0 - s * 8.0, 1.0), str(p["id"]) + "_3", 60.0)
				await _view(b, _g(b, c + f * 2.0 + s * 27.0, 3.0), _g(b, c + f * 10.0 + s * 8.0, 1.0), str(p["id"]) + "_4", 60.0)
				await _view(b, _g(b, c + f * 6.0 - s * 2.0, 2.4), _g(b, c - f * 6.0 - s * 11.0, 1.6), str(p["id"]) + "_5", 62.0)
				await _view(b, _g(b, c + f * 6.0 + s * 2.0, 2.4), _g(b, c - f * 6.0 + s * 11.0, 1.6), str(p["id"]) + "_6", 62.0)
			"mission":
				await _view(b, _g(b, c + f * 48.0 + s * 3.0, 3.0), _g(b, c, 4.5), p["id"], 55.0)
				await _view(b, _g(b, c + f * 14.0 + s * 11.0, 3.4), _g(b, c - f * 8.0 - s * 2.0, 3.0), str(p["id"]) + "_2", 66.0)
				await _view(b, _g(b, c + f * 12.0 - s * 40.0, 16.0), _g(b, c, 2.0), str(p["id"]) + "_3", 62.0)
			"winery":
				await _view(b, _g(b, c + f * 34.0 + s * 8.0, 4.0), _g(b, c - f * 6.0, 2.0), p["id"], 66.0)
				await _view(b, _g(b, c - s * 110.0 + f * 40.0, 36.0), _g(b, c, 0.0), str(p["id"]) + "_2", 62.0)
				await _view(b, _g(b, c + s * 110.0 + f * 40.0, 36.0), _g(b, c, 0.0), str(p["id"]) + "_6", 62.0)
				# Khung cục bộ của hầm: (17, -2) với +Z = f, +X = f xoay.
				var x := Vector2(f.y, -f.x)
				var h := c + x * 17.0 - f * 2.0
				await _view(b, _g(b, h + f * 9.0 - x * 2.0, 2.2), _g(b, h - f * 3.0, 1.5), str(p["id"]) + "_3", 60.0)
				await _view(b, _g(b, h - f * 1.2, 1.7), _g(b, h - f * 9.0, 1.3), str(p["id"]) + "_4", 72.0)
				if not b.fields.is_empty():
					var fd: Array = b.fields[1]
					var fu: Vector2 = fd[1]
					var q := (fd[0] as Vector2) + fu * 16.0 + fu.orthogonal() * 1.2
					await _view(b, _g(b, q, 1.8), _g(b, q - fu * 30.0, 1.0), str(p["id"]) + "_5", 66.0)
			"mill":
				await _view(b, _g(b, c + f * 34.0 + s * 12.0, 4.0), _g(b, c, 5.0), p["id"], 60.0)
			"light":
				await _view(b, _g(b, c - f * 0.0 + c.normalized().rotated(1.2) * 60.0, 6.0), _g(b, c, 7.0), "hai_dang", 62.0)
			"tower", "view":
				await _view(b, _g(b, c + f * 26.0, 6.0), _g(b, c, 5.0), p["id"], 66.0)
				await _view(b, _g(b, c, 9.0), _g(b, tc, 0.0), str(p["id"]) + "_nhin", 70.0)
			_:
				await _view(b, _g(b, c + f * (r + 12.0), 5.0), _g(b, c, 2.0), p["id"], 66.0)
	# Đồng cỏ / vườn giữa đường, tầm mắt người đi bộ.
	var m: Vector2 = (b.trails[b.trails.size() / 2] as Array)[0]
	var m2: Vector2 = (b.trails[b.trails.size() / 2] as Array)[1]
	await _view(b, _g(b, m, 1.8), _g(b, m + (m2 - m).normalized() * 30.0, 1.6), "duong", 70.0)
