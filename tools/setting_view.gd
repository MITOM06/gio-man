extends RefCounted
## AH15: ảnh soát bối cảnh Âu - Mỹ ở các nơi có người, chụp trong thế giới chính (cần dân thật, mũ áo thật).
## Gọi từ GM_SCENE=daolon GM_PART=boi_canh GM_SHOT=<png> (chạy -w): cảng Chu Sa, Chợ Lớn Chu Sa, Xóm Đồi Son, bến
## Vành Ngọc, Xóm Ngọc Trai, Trụ Đá Sóng Cả, quán ngã ba; mỗi nơi vài ảnh cảnh và ảnh gần từng người.

static var w: Node
static var ch: PlayerCharacter


static func run(world: Node) -> void:
	w = world
	ch = w.get("character")
	for id: String in ["chu_sa", "vanh_ngoc", "vach_gio", "vuon_nho"]:
		for i: Island in w.get("islands"):
			if i is BigIsle and str(i.def["id"]) == id:
				await _isle(i as BigIsle)
	await _inland()


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _view(from: Vector3, to: Vector3, name: String, fov := 60.0) -> void:
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = fov
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(to)
	var old := w.get_viewport().get_camera_3d()
	cam.current = true
	await _wait(0.9)
	await w.call("_shot", name)
	if old != null:
		old.current = true
	cam.queue_free()


## Ảnh gần từng người trong danh sách, đứng trước mặt 2,3 m.
static func _faces(list: Array, near: Vector3, r: float, name: String, most := 3) -> void:
	var k := 0
	for n: Node3D in list:
		if not is_instance_valid(n) or n.global_position.distance_to(near) > r:
			continue
		var f := n.global_transform.basis.z.normalized()
		var p := n.global_position
		await _view(p + f * 2.3 + Vector3(0.5, 1.75, 0.0), p + Vector3(0, 1.45, 0), "%s_nguoi%d" % [name, k], 50.0)
		print("BOICANH ", name, " người ", k, ": ", n.get("display_name"))   # no-tr
		k += 1
		if k >= most:
			break
	print("BOICANH ", name, ": ", k, " người")   # no-tr


static func _g(b: BigIsle, l: Vector2, dy: float) -> Vector3:
	return Vector3(b.position.x + l.x, maxf(b.th(l.x, l.y), 0.0) + dy, b.position.z + l.y)


static func _isle(b: BigIsle) -> void:
	var id := str(b.def["id"])
	var d := b.port_dir
	var s := Vector2(-d.y, d.x)
	var ship: Ship = w.get("player_ship")
	ship.global_position = b.position + Vector3(d.x, 0, d.y) * (b.bound + 900.0)
	ship.anchored = true
	w.call("_enter_sail")
	var t := 0.0
	while b.deferred and t < 60.0:
		await _wait(0.25)
		t += 0.25
	w.call("_do_land", {"type": "port", "island": b})
	await _wait(1.5)
	var tc := b.town_center
	b.terrain.prepare(tc)
	ch.place(_g(b, tc + d * 6.0, 0.5), 0.0)
	await _wait(2.5)
	await _view(_g(b, tc + d * 95.0 + s * 40.0, 48.0), _g(b, tc - d * 20.0, 4.0), id + "_cang_cao")
	await _view(_g(b, tc + d * 24.0 + s * 5.0, 2.2), _g(b, tc - d * 20.0, 5.0), id + "_cang_vao")
	await _view(_g(b, tc - d * 14.0 - s * 6.0, 2.4), _g(b, tc + d * 26.0 + s * 10.0, 3.0), id + "_cang_ra")
	await _faces(b.npcs, _g(b, tc, 0.0), 60.0, id + "_cang", 3)
	# Pháo cảng (0.52.0 dựng dần thì bị vô hình): mỗi khẩu một ảnh từ phía sau chếch, thấy bệ, nòng, người lính.
	for bat: PortBattery in w.get("batteries"):
		if bat.isl != b:
			continue
		for i in bat.guns.size():
			var gp: Vector3 = (bat.guns[i].pivot as Node3D).global_position
			await _view(gp - Vector3(d.x, 0, d.y) * 5.2 + Vector3(s.x, 0, s.y) * 4.2 + Vector3(0, 2.6, 0), gp + Vector3(0, 0.7, 0), "%s_phao%d" % [id, i])
		print("BOICANH ", id, ": ", bat.guns.size(), " khẩu pháo cảng")   # no-tr
	for p: Dictionary in b.pois:
		if not str(p["kind"]) in ["market", "hamlet", "stilt"]:
			continue
		var c: Vector2 = p["pos"]
		var nm := id + "_" + str(p["id"])
		b.terrain.prepare(c)
		ch.place(_g(b, c + d * 7.0 + s * 7.0, 0.5), 0.0)
		await _wait(2.5)
		await _view(_g(b, c + d * 62.0 + s * 34.0, 30.0), _g(b, c, 3.0), nm + "_cao")
		await _view(_g(b, c + d * 36.0 + s * 7.0, 2.4), _g(b, c - d * 14.0 + s * 6.0, 5.0), nm + "_ngang")
		await _view(_g(b, c - d * 8.0 - s * 12.0, 2.4), _g(b, c - d * 30.0 + s * 22.0, 7.0), nm + "_sau")
		if str(p["kind"]) == "market":
			await _view(_g(b, c - d * 14.0 - s * 14.0, 2.2), _g(b, c - d * 34.0 - s * 6.0, 5.0), nm + "_cay")
		await _faces(b.npcs, _g(b, c, 0.0), 45.0, nm, 3)


static func _inland() -> void:
	var inl: Inland = w.get("inland")
	var ml: Mainland = w.get("mainland")
	w.call("_enter_sail")
	w.call("_do_land", {"type": "port", "island": (w.get("islands") as Array)[0]})
	await _wait(1.0)
	for id: String in ["dl_mieu", "dl_nga_ba"]:
		if not inl.spots.has(id):
			print("BOICANH không có ", id)   # no-tr
			continue
		var sp: Dictionary = inl.spots[id]
		var p3: Vector3 = sp["pos"]
		var rd: Vector2 = sp["road"]
		ml.prepare(Vector3(rd.x, 0, rd.y))
		ch.place(Vector3(rd.x, ml.height(rd.x, rd.y) + 0.4, rd.y), 0.0)
		var t := 0.0
		while not inl._live.has(id) and t < 10.0:
			await _wait(0.25)
			t += 0.25
		await _wait(1.0)
		await _view(Vector3(rd.x, p3.y + 2.6, rd.y).lerp(p3 + Vector3(0, 2.6, 0), 0.3), p3 + Vector3(0, 1.4, 0), id)
		await _faces((inl._live[id] as Dictionary).get("people", []) if inl._live.has(id) else [], p3, 30.0, id, 3)
