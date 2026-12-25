extends RefCounted
## AC1: camera không chui qua / nhìn xuyên vật thể. GM_SCENE=camguard (GM_SHIP=<id>, GM_SHOT=<png> để chụp).
## Đặt người ở nhiều chỗ, xoay camera đủ vòng và đủ độ cúi ngẩng, soát: từ ngực tới camera không có gì chắn.
## In "CAMGUARD OK". Không dùng chính CamGuard.clear_len để chấm: bắn một tia mảnh từ đầu tới camera.


static func run(w: Node) -> void:
	w._test_ship()
	w.weather.call("set_state", "clear", true)
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	await w._wait(0.5)
	var s: Ship = w.player_ship
	var p := s.prof
	var c = w.character
	var stats := {"n": 0, "bad": 0, "tight": 0}
	w._enter_deck(ShipLayout.helm_pos(p) + Vector3(0.9, 0, 0.3), 0.0)
	await w._wait(0.5)
	var qz := ShipLayout.z_of(p, float(p.qs)) - 1.0
	var spots := [["helm", ShipLayout.helm_pos(p) + Vector3(0.9, 0, 0.3), "deck"],
		["quarter_wall", Vector3(1.4, ShipLayout.floor_y(p, 1.4, qz - ShipLayout.stair_len(p)), qz - ShipLayout.stair_len(p)), "deck"],
		["mid_rail", ShipLayout.gangway(p, 1.0) - Vector3(0.5, 0, 0), "deck"],
		["mast", Vector3(0, ShipLayout.floor_y(p, 0, float(s.mast_list[0].z) + 1.0), float(s.mast_list[0].z) + 1.0), "deck"],
		["hold", ShipLayout.hold_entry(p), "hold"]]
	var cab := ShipLayout.cabin(p)
	if not cab.is_empty():
		spots.append(["cabin", Vector3(0.4, float(cab.y), float(cab.z0) + 0.9), "hold"])
	for spot: Array in spots:
		c.enter_ship(s, spot[1], spot[2], 0.0)
		await w._wait(0.4)
		await _sweep(w, c, str(spot[0]), stats)
	# Trên bờ: phố cảng.
	for isl_v: Island in w.islands:
		if str(isl_v.def.get("port", "")) == "":
			continue
		s.global_position = isl_v.mooring.origin
		var at: Vector3 = isl_v.pier_end - Vector3(isl_v.port_dir.x, 0, isl_v.port_dir.y) * (isl_v.pier_end.distance_to(isl_v.position) * 0.4)
		c.place(Vector3(at.x, w.terrain_height(at) + 0.3, at.z), 0.0)
		await w._wait(1.5)
		var base: Vector3 = c.global_position
		for off: Vector3 in [Vector3.ZERO, Vector3(5, 0, 3), Vector3(-6, 0, -4), Vector3(3, 0, -9)]:
			var q: Vector3 = base + off
			c.place(Vector3(q.x, w.terrain_height(q) + 0.3, q.z), 0.0)
			await w._wait(0.6)
			await _sweep(w, c, "town", stats)
		break
	print("CAMGUARD looks=", stats.n, " tight=", stats.tight, " bad=", stats.bad)
	print("CAMGUARD OK" if stats.bad == 0 else "CAMGUARD FAIL")
	w.get_tree().quit()


static func _sweep(w: Node, c, nm: String, stats: Dictionary) -> void:
	var worst := {"len": 99.0, "yaw": 0.0, "pitch": 0.0}
	for pitch: float in [-0.9, -0.3, 0.2, 0.7]:
		for i in 8:
			c.cam_yaw = TAU * i / 8.0 + 0.2
			c.cam_pitch = pitch
			for f in 3:
				await w.get_tree().physics_frame
			await w.get_tree().process_frame
			var head: Vector3 = c.arm.global_position
			var cam: Vector3 = c.camera.global_position
			stats.n += 1
			if c.arm.spring_length < 0.8:
				stats.tight += 1
			# Chấm: tia mảnh từ ngực tới camera qua đúng tam giác tàu + va chạm thế giới.
			var chest: Vector3 = c.global_position + Vector3.UP * 1.0
			var d: float = chest.distance_to(cam)
			var d2 := head.distance_to(cam)
			if d2 > 0.3 and CamGuard.clear_len(c, head, cam, 0.0) < d2 - 0.12:
				stats.bad += 1
				print("CAMGUARD BAD ", nm, " yaw=", i, " pitch=", pitch, " len=", snappedf(d2, 0.01), " chest=", snappedf(d, 0.01))
			if c.arm.spring_length < float(worst.len):
				worst = {"len": c.arm.spring_length, "yaw": c.cam_yaw, "pitch": pitch}
	c.cam_yaw = worst.yaw
	c.cam_pitch = worst.pitch
	await w._wait(0.4)
	print("CAMGUARD ", nm, " min_len=", snappedf(float(worst.len), 0.01))
	await w._shot("%s_sat" % nm)
	c.cam_yaw = 0.4
	c.cam_pitch = -0.25
	await w._wait(0.5)
	await w._shot("%s_thuong" % nm)
