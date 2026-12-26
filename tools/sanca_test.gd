extends RefCounted
## GM_SCENE=sanca (AH7 - AH11): săn cá lớn. Chia phần bằng GM_PART.

static var bad: Array = []


static func _ok(c: bool, tag: String, info: Variant = "") -> void:
	print("SANCA ", tag, " ok=", c, ("  (" + str(info) + ")") if str(info) != "" else "")
	if not c:
		bad.append(tag)


static func run(w: Node) -> void:
	bad = []
	var part := OS.get_environment("GM_PART")
	if part == "":
		part = "a"
	w._general_t = 1e9
	w._spawn_t = 1e9
	w._sea_t = 1e9
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.enemies as Array).clear()
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	w._test_hunt_ship()
	await w._wait(0.8)
	match part:
		"a":
			await _part_a(w)
		"cu":
			await _part_cu(w)
	print("SANCA OK" if bad.is_empty() else "SANCA FAIL %s" % str(bad))


static func _park(w: Node, z: Dictionary) -> void:
	w._enter_sail()
	var s: Ship = w.player_ship
	s.global_position = z["pos"]
	s.rotation.y = 0.0
	s.speed = 0.0
	s.anchored = true
	s.sail_level = 0


static func _mouse(w: Node, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	w.hunt.call("handle_input", e)


static func _part_a(w: Node) -> void:
	var h: Node = w.hunt
	_park(w, Hunt.ZONES[0])
	await w._wait(0.3)
	h.start(Hunt.ZONES[0])
	await w._wait(0.5)
	h._end_intro()
	for f_v: Variant in h.fish:
		if is_instance_valid(f_v):
			(f_v as Node).queue_free()
	h.fish.clear()
	var f: BigFish = h.spawn_test_fish("white", h.boat.global_position - h.boat.global_transform.basis.z * 12.0 + Vector3(0, -0.8, 0))
	f.set_process(false)
	f.global_transform.basis = Basis(Vector3.UP, h.boat.rotation.y + PI * 0.5)
	h._cam_yaw = h._yaw
	h._cam_pitch = 0.3
	var drops := 0
	for i in 3:
		var hp0 := f.hp
		_mouse(w, true)
		await w._wait(1.15)
		# nhắm đúng cá: người chơi rê chuột
		var d: Vector3 = h.aim_at(f.global_position)
		h._charge_t = -1.0
		if h._harpoon.is_empty() and h._throw_t <= 0.0:
			h.throw_dir(d, 1.0)
		await w._wait(1.6)
		if f.hp < hp0:
			drops += 1
		print("SANCA lan ", i, " hp ", hp0, " -> ", f.hp)
	_ok(drops == 3, "phong_tiep_duoc_ngay_sau_khi_trung", "%d/3 cú trúng" % drops)


## Đo bản cũ (0.51.0): người chơi trung bình.
static func _part_cu(w: Node) -> void:
	var h: Node = w.hunt
	var rng := RandomNumberGenerator.new()
	for kind: String in ["white", "ray", "orca", "humpback"]:
		var wins := 0
		var tsum := 0.0
		var hits_all := 0
		for trial in 5:
			rng.seed = trial * 77 + 5
			seed(trial * 31 + 7)
			_park(w, Hunt.ZONES[0])
			await w._wait(0.3)
			h.start(Hunt.ZONES[0])
			await w._wait(0.3)
			h._end_intro()
			for f_v: Variant in h.fish:
				if is_instance_valid(f_v):
					(f_v as Node).queue_free()
			h.fish.clear()
			for z: Dictionary in Hunt.ZONES:
				h._cool[str(z["id"])] = 1e9
				h._zone_fish[str(z["id"])] = []
			var f: BigFish = h.spawn_test_fish(kind, h.boat.global_position - h.boat.global_transform.basis.z * 25.0)
			f.radius = 240.0
			var t := 0.0
			var err := Vector2.ZERO
			var seen: Array = []
			var charge_for := 1.0
			var hits := 0
			while t < 240.0 and h.active and h.state == "hunting" and is_instance_valid(f) and f.alive:
				await w.get_tree().process_frame
				var dt: float = w.get_process_delta_time()
				t += dt
				seen.append(f.global_position)
				if seen.size() > 10:
					seen.pop_front()
				var at: Vector3 = seen[0]
				err = err.lerp(Vector2(rng.randfn(0.0, 0.35), rng.randfn(0.0, 0.22)), dt * 2.0)
				var hand: Vector3 = h._hand()
				var flat := Vector2(at.x - hand.x, at.z - hand.z).length()
				var want_yaw := atan2(-(at.x - hand.x), -(at.z - hand.z)) + err.x
				var best_p := 0.3
				var bd := 1e9
				for k in 27:
					var cp := -0.15 + k * 0.05
					var elev := lerpf(0.42, 0.05, clampf(inverse_lerp(-0.15, 1.0, cp), 0.0, 1.0))
					var y := hand.y + tan(elev) * flat - 4.9 * pow(flat / (30.0 * cos(elev)), 2.0)
					if absf(y - at.y) < bd:
						bd = absf(y - at.y)
						best_p = cp
				h._cam_yaw = rotate_toward(h._cam_yaw, want_yaw, 2.5 * dt)
				h._cam_pitch = move_toward(h._cam_pitch, clampf(best_p + err.y, -0.15, 1.2), 1.5 * dt)
				if h._charge_t < 0.0:
					if flat < 40.0:
						_mouse(w, true)
						charge_for = rng.randf_range(0.8, 1.4)
				elif h._charge_t > charge_for:
					var hp0 := f.hp
					_mouse(w, false)
				if flat > 22.0:
					Input.action_press("move_fwd")
				else:
					Input.action_release("move_fwd")
			Input.action_release("move_fwd")
			hits = int(roundf((f.max_hp - f.hp) / 36.0)) if is_instance_valid(f) else 0
			hits_all += hits
			var win: bool = is_instance_valid(f) and not f.alive
			if win:
				wins += 1
				tsum += t
			print("SANCA cu ", kind, " tran=", trial, " thang=", win, " t=", snappedf(t, 0.1), " trung~", hits, " xuong=", h.boat_hp, " state=", h.state)
			if h.active:
				h.abort()
			if is_instance_valid(f):
				f.queue_free()
			await w._wait(1.5)
			w._enter_sail()
		print("SANCA CU ", kind, " ti le thang=", wins, "/5 tg tb=", snappedf(tsum / maxf(1.0, wins), 0.1), " trung tb=", hits_all / 5.0)
