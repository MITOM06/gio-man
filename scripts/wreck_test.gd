extends RefCounted
## Kịch bản "wreck" (AA7–AA9): đạn trúng thân văng ván; tàu nổ gãy đôi / toác lỗ, đồ văng lên trời; thùng thuốc
## không tự nổ, chỉ nổ khi tàu địch cán vào hoặc bị bắn. GM_SHOT=<png> (chạy -w) để chụp; GM_WRECK_PART = tên cảnh.

static var _fails: Array = []


static func _check(ok: bool, what: String) -> void:
	print("  ", "ok " if ok else "FAIL ", what)
	if not ok:
		_fails.append(what)


static func _want(p: String) -> bool:
	var only := OS.get_environment("GM_WRECK_PART")
	return only == "" or only == p


static func _foe(w: Node, at: Vector3, yaw: float) -> Ship:
	var e: Ship = w._spawn_enemy(true, "pirate", null, "", 2)
	e.global_position = at
	e.rotation.y = yaw
	e.process_mode = Node.PROCESS_MODE_DISABLED
	return e


static func _look(w: Node, from: Vector3, to: Vector3) -> void:
	w._cam_pin = Transform3D.IDENTITY.translated(from).looking_at(to, Vector3.UP)


static func run(w: Node) -> void:
	_fails.clear()
	w._general_t = 1e9
	w._sea_t = 1e9
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 14.0)
	w._test_ship()
	await w._wait(0.5)
	var sh: Ship = w.player_ship
	sh.global_position = Vector3(600, 0, -1200)
	sh.rotation.y = 0.0
	sh.anchored = true
	for e_v in w.enemies.duplicate():
		(e_v as Node).queue_free()
	w.enemies.clear()
	await w._wait(1.0)
	var base: Vector3 = sh.global_position

	if _want("hit"):
		var e := _foe(w, base + Vector3(70, 0, 0), 0.0)
		await w._wait(1.5)
		_look(w, e.global_position + Vector3(-22, 8, 10), e.global_position + Vector3(0, 3, 0))
		await w._wait(1.0)
		e.take_damage(25.0, e.global_position + Vector3(-e.half_beam, 2.5, 0), sh)
		await w._wait(0.35)
		await w._shot("trung_a")
		await w._wait(0.6)
		await w._shot("trung_b")
		_check(Splinters.live_count() > 8, "đạn trúng văng mảnh gỗ: %d" % Splinters.live_count())  # no-tr
		await w._wait(1.5)
		await w._shot("trung_c")
		w.enemies.erase(e)
		e.queue_free()

	for style: String in ["break", "hole"]:
		if not _want(style):
			continue
		var e2 := _foe(w, base + Vector3(90, 0, -40), 0.3)
		await w._wait(1.5)
		e2.process_mode = Node.PROCESS_MODE_INHERIT
		e2.anchored = true
		e2.set_meta("sink_style", style)
		var side: Vector3 = e2.global_transform.basis.x
		_look(w, e2.global_position - side * 42.0 + Vector3(0, 15, 6), e2.global_position + Vector3(0, 4, 0))
		await w._wait(1.0)
		e2.take_damage(e2.max_hp * 10.0, e2.global_position - side * e2.half_beam + Vector3.UP * 2.0, sh)
		await w._wait(1.0)
		await w._shot(style + "_a")
		_check(WreckDebris.live_count() > 10, "đồ văng lên trời: %d" % WreckDebris.live_count())  # no-tr
		if style == "break":
			_check(e2.has_meta("broken") and e2.visual.get_node_or_null("Half0") != null, "tàu gãy đôi")  # no-tr
		print("WRECK ", style, " cắt lưới ", snappedf(ShipWreck.last_ms, 0.1), " ms")  # no-tr
		await w._wait(0.7)
		await w._shot(style + "_b")
		if style == "hole" and is_instance_valid(e2):
			var pin: Transform3D = w._cam_pin
			_look(w, e2.global_position - side * 20.0 + Vector3(0, 9, 8), e2.global_position + Vector3(0, 2, 0))
			await w._wait(0.6)
			await w._shot("hole_gan")
			w._cam_pin = pin
		await w._wait(1.8)
		await w._shot(style + "_c")
		await w._wait(2.5)
		await w._shot(style + "_d")
		await w._wait(7.0)
		_check(not is_instance_valid(e2), style + ": tàu chìm xong và được dọn")  # no-tr

	if _want("keg"):
		w._cam_pin = null
		var at := base + Vector3(0, 0, 120)
		var keg := FireBarrel.new()
		keg.owner_ship = sh
		w.add_child(keg)
		keg.global_position = at
		_look(w, at + Vector3(10, 5, 12), at)
		await w._wait(12.0)
		_check(is_instance_valid(keg), "thùng để yên 12 giây không tự nổ")  # no-tr
		await w._shot("thung")
		# Súng cầm tay.
		var from: Vector3 = keg.centre() + Vector3(0, 3, 20)
		w.player_shot(from, (keg.centre() - from).normalized(), 20.0, 60.0)
		await w._wait(0.2)
		await w._shot("thung_no")
		_check(not is_instance_valid(keg), "bắn súng cầm tay trúng thì nổ")  # no-tr
		# Đạn pháo.
		keg = FireBarrel.new()
		keg.owner_ship = sh
		w.add_child(keg)
		keg.global_position = at
		await w._wait(0.5)
		var ball := Node3D.new()
		ball.set_script(Ship.Cannonball)
		ball.set("vel", Vector3(0, 1.0, -60.0))
		ball.set("shooter", sh)
		w.add_child(ball)
		ball.global_position = keg.centre() + Vector3(0, 0.2, 9)
		await w._wait(1.0)
		_check(not is_instance_valid(keg), "đạn pháo trúng thì nổ")  # no-tr
		# Tàu mình đi qua thùng mình: không nổ. Tàu địch cán vào: nổ.
		keg = FireBarrel.new()
		keg.owner_ship = sh
		w.add_child(keg)
		keg.global_position = sh.global_position + Vector3(0, 0, sh.half_len * 0.5)
		await w._wait(2.0)
		_check(is_instance_valid(keg), "tàu mình chạm thùng mình: không nổ")  # no-tr
		if is_instance_valid(keg):
			keg.global_position = at
		var e3 := _foe(w, at + Vector3(40, 0, 0), 0.0)
		await w._wait(0.5)
		var hp0 := e3.hp
		e3.global_position = at
		await w._wait(0.5)
		_check(not is_instance_valid(keg) and e3.hp < hp0, "tàu địch cán vào thì nổ, máu %d -> %d" % [int(hp0), int(e3.hp)])  # no-tr
		w.enemies.erase(e3)
		e3.queue_free()
		# Thả quá nhiều thì thùng cũ được dọn.
		for i in FireBarrel.MAX_AFLOAT + 4:
			var k := FireBarrel.new()
			k.owner_ship = sh
			w.add_child(k)
			k.global_position = at + Vector3(i * 4.0, 0, 30)
		await w._wait(0.3)
		_check(w.get_tree().get_nodes_in_group(FireBarrel.GROUP).size() == FireBarrel.MAX_AFLOAT, "tối đa %d thùng trôi" % FireBarrel.MAX_AFLOAT)  # no-tr

	if _want("own"):
		# Tàu mình nổ chìm rồi hồi sinh vẫn chạy.
		sh.set_meta("sink_style", "break")
		_look(w, sh.global_position + Vector3(34, 13, 8), sh.global_position + Vector3(0, 4, 0))
		await w._wait(1.0)
		sh.take_damage(sh.max_hp * 10.0, sh.global_position + Vector3(sh.half_beam, 2, 0), null)
		await w._wait(1.8)
		await w._shot("minh_a")
		w._cam_pin = null
		await w._wait(14.0)
		var now: Ship = w.player_ship
		_check(is_instance_valid(now) and now != sh and not now.sinking, "hồi sinh tàu mới sau khi chìm")  # no-tr
	print("WRECK done fails=", _fails.size(), " ", _fails)
	w.get_tree().quit()
