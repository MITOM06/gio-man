extends RefCounted
## GM_SCENE=alshot GM_SHOT=<png> (chạy -w): ảnh tàu trong cảnh chơi thật (nắng, biển, thuỷ thủ trên boong) để soát AL1/AL2/AJ4.
## Mỗi dòng in số lượt vẽ, tam giác, bộ nhớ hình lúc chụp.


static func _put(w: Node, id: String, fac: String, nat: String, off: Vector3, yaw: float, sail: int) -> Ship:
	w.spawn_tier = Game.ship_index(id)
	var e: Ship = w._spawn_enemy(true, fac, null, nat)
	w.spawn_tier = -1
	var p: Ship = w.player_ship
	e.global_position = p.global_position + off
	e.rotation.y = yaw
	e.sail_level = sail
	e.speed = e.max_speed() * (0.45 * sail)
	e.max_hp = 90000.0
	e.hp = 90000.0
	(e.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	return e


static func _snap(w: Node, tag: String) -> void:
	await w._shot(tag)
	print("ALSHOT ", tag, " lượt vẽ %d, tam giác %.2f triệu, hình %.0f MB (ảnh %.0f), khung %d hình/giây" % [  # no-tr
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Engine.get_frames_per_second()])


static func _clear(w: Node) -> void:
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			for c_v: Variant in (e_v as Ship).crew:
				w.combatants.erase(c_v)
			(e_v as Node).queue_free()
	w.enemies.clear()


static func _begin(w: Node, id: String, hour: float) -> Ship:
	await w._b2_reset(id)
	var s: Ship = w.player_ship
	s.global_position = Vector3(600, 0, -1200)
	s.rotation.y = 0.0
	s.max_hp = 90000.0
	s.hp = 90000.0
	w._mate_hold_fire = true
	w.daynight.call("set_hour", hour)
	w.weather.call("set_state", "clear", true)
	return s


static func run(w: Node) -> void:
	w.foe_grapple = false
	for k: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(k, 1e9)
	# 1. Chạy hết buồm, hai tàu bạn đi kèm.
	var s := await _begin(w, "dieu_hau", 9.5)
	s.anchored = false
	s.sail_level = 2
	s.speed = s.max_speed() * 0.9
	_put(w, "mui_lao", "pirate", "ran_luc", Vector3(62, 0, -34), 0.0, 1)
	_put(w, "cat_song", "navy", "dong_lam", Vector3(8, 0, -88), 0.0, 2)
	w.cam_yaw = -0.55
	w.cam_pitch = 0.16
	w.cam_dist = 62.0
	await w._wait(5.0)
	await _snap(w, "chay")
	# 2. Tám tàu quanh mình: đo giá.
	_clear(w)
	s = await _begin(w, "long_vuong", 15.5)
	var ring := [["thanh_tri", "navy", "dong_lam"], ["kho_vang", "merchant", "xich_thach"], ["dong_an", "merchant", "dong_lam"], ["mui_lao", "pirate", "ran_luc"],
		["bao_tap", "pirate", "dau_lau"], ["sam_dem", "pirate", "ca_nham"], ["hai_thuong", "merchant", "bach_hai"]]
	for i in ring.size():
		var a := -0.95 + i * 0.32
		_put(w, ring[i][0], ring[i][1], ring[i][2], Vector3(sin(a), 0, -cos(a)) * (125.0 + 28.0 * (i % 3)), 0.5 + i * 0.7, 1 + i % 2)
	w.cam_yaw = 0.0
	w.cam_pitch = 0.20
	w.cam_dist = 80.0
	await w._wait(4.0)
	await _snap(w, "tam_tau")
	# 3. Đấu pháo với ba băng: bắn cả mạn, chụp lúc khói bay.
	for q: Array in [["dau_lau", "bao_tap", "a"], ["ran_luc", "mui_lao", "b"], ["ca_nham", "sam_dem", "c"]]:
		_clear(w)
		s = await _begin(w, "song_bac", 16.6)
		var e := _put(w, q[1], "pirate", q[0], Vector3(56, 0, -30), 0.08, 1)
		s.anchored = false
		s.sail_level = 1
		w.cam_yaw = -0.62
		w.cam_pitch = 0.17
		w.cam_dist = 44.0
		await w._wait(3.0)
		w._player_fire(1)
		await w._wait(0.9)
		await _snap(w, "danh_" + str(q[2]))
		# Áp mạn: đứng trên boong nó.
		e.global_position = s.global_position + Vector3(s.half_beam + e.half_beam + 5.0, 0, 0)
		e.rotation.y = 0.0
		e.speed = 0.0
		e.sail_level = 0
		e.anchored = true
		s.anchored = true
		s.sail_level = 0
		await w._wait(1.0)
		var cam := Camera3D.new()
		w.add_child(cam)
		cam.fov = 70.0
		for v: Array in [[0.20, 0.8, "boong"], [0.02, -0.8, "boong2"]]:
			var z: float = float(e.prof.L) * float(v[0])
			var from := e.visual.to_global(Vector3(1.2 * float(v[1]), ShipLayout.floor_y(e.prof, 0.0, z) + 2.3, z))
			cam.global_position = from
			cam.look_at(e.visual.to_global(Vector3(-1.0 * float(v[1]), ShipLayout.floor_y(e.prof, 0.0, z - 7.0) + 0.6, z - 7.0)))
			cam.current = true
			await w._wait(0.7)
			await _snap(w, "%s_%s" % [v[2], q[2]])
		cam.queue_free()
	# 4. Chạng vạng: cửa sổ, đèn đuôi sáng.
	_clear(w)
	s = await _begin(w, "long_vuong", 18.7)
	s.anchored = false
	s.sail_level = 1
	_put(w, "thanh_tri", "navy", "xich_thach", Vector3(70, 0, -50), 0.0, 1)
	w.cam_yaw = 0.35
	w.cam_pitch = 0.12
	w.cam_dist = 70.0
	await w._wait(5.0)
	await _snap(w, "chang_vang")
	print("ALSHOT OK")
