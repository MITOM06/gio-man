extends RefCounted
## GM_SCENE=tauhoa: tàu hoả công (Game.SHIPS "fireship") lao vào tàu mình, châm lửa rồi nổ; bắn chìm từ xa thì tàu mình không sao;
## xebec ra chèo ở nửa buồm, kéo chèo vào khi neo. In "TAUHOA OK" / "TAUHOA FAIL [...]". GM_SHOT=<png> (chạy -w): chụp lúc cháy.

static var _bad: Array = []


static func _ok(c: bool, tag: String, info := "") -> void:
	print("TAUHOA ", tag, " ok=", c, " ", info)  # no-tr
	if not c:
		_bad.append(tag)


static func _foe(w: Node, id: String, at: Vector3) -> Ship:
	w.spawn_tier = Game.ship_index(id)
	var e: Ship = w._spawn_enemy(true, "pirate", null, "dau_lau")
	w.spawn_tier = -1
	e.global_position = at
	return e


static func run(w: Node) -> void:
	_bad = []
	w.foe_grapple = false
	w._general_t = 1e9
	w._sea_t = 1e9
	w._spawn_t = 1e9
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 13.0)
	await w._b2_reset("manh_ho")
	var s: Ship = w.player_ship
	s.global_position = Vector3(600, 0, -1200)
	s.rotation.y = 0.0
	w._mate_hold_fire = true
	w.test_speed = 3.0

	# 1. Để yên cho nó tới: phải châm lửa rồi mới nổ, tàu mình mất máu nhưng không quá trần của một vụ nổ, nó thì chìm.
	var e := _foe(w, "duoc_troi", s.global_position + Vector3(260, 0, -60))
	e.look_at(s.global_position, Vector3.UP)
	var ai: Node = e.get_meta("ai")
	var hp0 := s.hp
	var lit := false
	var t := 0.0
	var near := INF
	while t < 90.0 and is_instance_valid(e) and not e.sinking:
		await w.get_tree().physics_frame
		t += w.get_physics_process_delta_time()
		near = minf(near, s.global_position.distance_to(e.global_position))
		if not lit and float(ai.get("_lit")) >= 0.0:
			lit = true
			if OS.has_environment("GM_SHOT"):
				await w._wait(3.0)
				var cam: Camera3D = w.get_viewport().get_camera_3d()
				if cam != null:
					await w._shot("chay")
	var gone := not is_instance_valid(e) or e.sinking
	_ok(lit, "cham_lua")
	_ok(gone, "no_tung", "sau %.0f giây, gần nhất %.0f m" % [t, near])  # no-tr
	await w._wait(2.0)
	var lost := hp0 - s.hp
	_ok(lost > 20.0 and lost <= s.max_hp * 0.62, "tau_minh_hu", "mất %.0f / %.0f" % [lost, s.max_hp])  # no-tr
	_ok(not s.sinking, "chua_chim")

	# 2. Bắn chìm khi còn xa: sóng nổ không với tới.
	await w._wait(14.0)
	s.hp = s.max_hp
	s.hazards.clear()
	var e2 := _foe(w, "duoc_troi", s.global_position + Vector3(220, 0, 0))
	hp0 = s.hp
	e2.take_damage(e2.max_hp * 2.0, e2.global_position + Vector3.UP * 2.0, s)
	await w._wait(4.0)
	_ok(s.hp >= hp0 - 0.5, "chim_xa_khong_sao", "mất %.1f" % (hp0 - s.hp))  # no-tr

	# 3. Chèo của xebec.
	var x := _foe(w, "mui_lao", s.global_position + Vector3(-500, 0, 0))
	(x.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	x.sail_level = 1
	await w._wait(4.0)
	var oars := x.visual.get_node("Oars") as MeshInstance3D
	_ok(oars.visible and float(x.get("_oar_row")) > 0.95, "ra_cheo")
	x.anchored = true
	await w._wait(4.0)
	_ok(not oars.visible, "thu_cheo")
	print("TAUHOA OK" if _bad.is_empty() else "TAUHOA FAIL %s" % [_bad])  # no-tr
