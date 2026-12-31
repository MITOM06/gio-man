extends RefCounted
## GM_SCENE=ae46. GM_PART=swim,ram,hold (trống = cả ba). In "AE46 OK" / "AE46 FAIL [...]".


static func run(w: Node) -> void:
	var part := OS.get_environment("GM_PART")
	var bad: Array = []
	var ok := func(c: bool, tag: String) -> void:
		print("AE46 ", tag, " ok=", c)
		if not c:
			bad.append(tag)
	var ch: PlayerCharacter = w.character
	w.foe_grapple = false

	if part == "" or part.contains("swim"):
		# AE4: đang bơi / lặn thì không chém, không bắn.
		await w._b2_reset("thuyen_chai")
		ch.set_active(true)
		w.mode = w.Mode.FOOT
		ch.enter_water(Vector3(3000, -1.2, -3000), 0.0, true)
		await w._wait(0.6)
		var st := ch.stamina
		ch.attack()
		ok.call(ch._atk_t < 0.0 and ch.stamina >= st and not ch.armed, "boi_khong_chem")
		ch.aiming = true
		ch.reload_t = 0.0
		ch.shoot()
		ok.call(ch.reload_t <= 0.0, "boi_khong_ban")
		# Đang vung kiếm trên cạn mà rơi xuống nước thì đòn bỏ dở.
		ch._atk_t = 0.1
		ch.enter_water(Vector3(3000, -1.2, -3000), 0.0, true)
		await w._wait(0.2)
		ok.call(ch._atk_t < 0.0, "roi_xuong_nuoc_bo_don")

	if part == "" or part.contains("ram"):
		# AE5: tàu đã chiếm (đang cháy chờ nổ) bị quệt / cháy cũng không nổ sớm.
		await w._b2_reset("thuyen_chai")
		var e: Ship = await w._b2_foe(1)
		w._start_boarding(e)
		w._enter_sail()
		w._end_boarding(true)
		await w._wait(0.3)
		var s: Ship = w.player_ship
		e.hp = 3.0
		s.ram_level = 0
		var mine := s.hp
		s.global_position = e.global_position + Vector3(-(e.half_beam + s.half_len + 4.0), 0, 0)
		s.rotation.y = 0.0
		var f := s.forward()
		s.rotation.y = atan2(Vector3.RIGHT.x, Vector3.RIGHT.z) - atan2(f.x, f.z)
		s.anchored = false
		var touched := false
		for i in 180:
			s.sail_level = 2
			s.speed = 9.0
			await w.get_tree().physics_frame
			touched = touched or s.get_slide_collision_count() > 0
			if not is_instance_valid(e) or e.sinking:
				break
		ok.call(touched, "co_quet_trung")
		ok.call(is_instance_valid(e) and not e.sinking, "quet_khong_no_som")
		ok.call(s.hp >= mine - 0.01, "quet_tau_minh_khong_mat_mau")
		s.anchored = true
		s.speed = 0.0
		if is_instance_valid(e) and not e.sinking:
			e.add_hazard("fire", Vector3(0, ShipLayout.floor_y(e.prof, 0, 0), 0), 0, true)
			e.hazards.back().age = Ship.POWDER_FUSE - 0.3
			await w._wait(2.0)
			ok.call(is_instance_valid(e) and not e.sinking, "chay_khong_no_som")
			# Ra khỏi tầm thì vẫn nổ, đúng lúc đồng hồ một phút sau đổ bộ hết (AT3).
			s.global_position = e.global_position + Vector3(-300, 0, 0)
			await w._wait(0.5)
			if is_instance_valid(e) and e.has_meta("doomed"):
				(e.get_meta("doomed") as DoomedFuse).t = DoomedFuse.FUSE - 0.3
			await w._wait(1.5)
			ok.call(not is_instance_valid(e) or e.sinking, "ra_xa_van_no")

	if part == "" or part.contains("hold"):
		# AE6: đang áp mạn thì tàu địch không tự chìm / nổ.
		await w._b2_reset("thuyen_chai")
		var e2: Ship = await w._b2_foe(1)
		var other: Ship = await w._b2_foe(1, 150.0)
		w._start_boarding(e2)
		ch.hp = 99999.0
		e2.hp = 3.0
		e2.add_hazard("fire", Vector3(0, ShipLayout.floor_y(e2.prof, 0, 0), 0), 0, true)
		e2.hazards.back().age = Ship.POWDER_FUSE - 0.3
		await w._wait(1.5)
		ok.call(is_instance_valid(e2) and not e2.sinking, "ap_man_chay_khong_no")
		if is_instance_valid(e2) and not e2.sinking:
			e2.take_damage(99999.0, e2.global_position, other)
			ok.call(not e2.sinking and e2.hp > 0.0, "ap_man_dan_lac_khong_chim")
			# Trận bỏ dở (không chiếm được): tàu cháy lại chìm như thường.
			w._enter_sail()
			w._end_boarding(false)
			await w._wait(1.5)
			ok.call(not is_instance_valid(e2) or e2.sinking, "het_tran_thi_chim")
		# Thùng thuốc nổ mình gài vẫn đánh chìm được tàu đang áp mạn.
		await w._b2_reset("thuyen_chai")
		var e3: Ship = await w._b2_foe(1)
		w._start_boarding(e3)
		ch.hp = 99999.0
		await w._wait(0.3)
		var k := PowderKeg.new()
		w.add_child(k)
		k.world = w
		k._damage_ship(e3, 99999.0, e3.global_position, w.player_ship)
		ok.call(e3.sinking, "thuoc_no_gai_van_chim")
		k.queue_free()

	print("AE46 OK" if bad.is_empty() else "AE46 FAIL " + str(bad))
