extends RefCounted
## GM_SCENE=rabenh (chạy --headless --fixed-fps 20): người lái đưa tàu rời từng cảng ra khơi 700 m rồi quay lại cập bến.
## GM_SHIP=ngai_bien (tàu khác cũng được), GM_PORTS=kim_sa,sao_mai để chạy vài cảng. Kẹt hay không tới nơi là trượt.

static func run(w: Node) -> void:
	w._general_t = 1e9
	w._spawn_t = 1e9
	w._test_ship()
	await w._wait(0.5)
	var s: Ship = w.player_ship
	Crew.hire(999, s.crew_max)
	w.on_crew_hired()
	var only := OS.get_environment("GM_PORTS")
	var bad: Array = []
	var n := 0
	for isl: Island in w.islands:
		if not isl.has_port or only != "" and not str(isl.def["id"]) in only.split(","):
			continue
		n += 1
		w._enter_sail()
		w.clear_course()
		s.speed = 0.0
		s.shove = Vector3.ZERO
		s.sail_target = 0
		s.global_transform = w.mooring_for(isl, s)
		s.anchored = true
		await w._wait(1.0)
		w._enter_deck(ShipLayout.helm_pos(s.prof) + Vector3(0.9, 0, 0.3), 0.0)
		var out := Vector3(isl.port_dir.x, 0.0, isl.port_dir.y)
		var line := ""
		for leg: Array in [["ra", isl.mooring.origin + out * 700.0, 5.0], ["ve", isl.pier_end, 20.0]]:
			w.map_set_course(leg[1], leg[2])
			var aim: Variant = w.course_goal
			var t := 0.0
			var stuck := 0
			while w.course_goal != null and t < 420.0:
				for e_v: Variant in (w.enemies as Array).duplicate():
					if is_instance_valid(e_v):
						(e_v as Node).queue_free()
				(w.enemies as Array).clear()
				await w._wait(0.5)
				t += 0.5
				stuck = maxi(stuck, w._stuck_n)
			var miss := -1.0 if aim == null else Vector2(s.global_position.x - (aim as Vector3).x, s.global_position.z - (aim as Vector3).z).length()
			line += "  %s: %d giây, cách đích %d m, vướng %d" % [leg[0], int(t), int(miss), stuck]   # no-tr
			if aim == null or miss > 90.0:
				bad.append("%s %s" % [isl.def["id"], leg[0]])
			w.clear_course()
			await w._wait(2.0)
		print("RABENH ", s.spec["id"], " ", isl.def["id"], line)
	print("RABENH ", "OK" if bad.is_empty() else "FAIL %s" % [bad], " (", n, " cảng)")   # no-tr
	w.get_tree().quit()
