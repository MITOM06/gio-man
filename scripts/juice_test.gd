extends RefCounted
## Kịch bản "juice": dựng từng cảnh hiệu ứng (chém, trúng đòn, bắn súng, đạn rơi nước, sóng mũi tàu, cháy,
## nhặt đồ), chụp ảnh nếu có GM_SHOT. GM_JUICE_PART = tên cảnh để chạy riêng một cảnh.


static func _want(p: String) -> bool:
	var only := OS.get_environment("GM_JUICE_PART")
	return only == "" or only == p


static func _frames(w: Node, n: int) -> void:
	for i in n:
		await w.get_tree().process_frame


static func _foe(w: Node, ship: Ship, pos: Vector3) -> Fighter:
	var f := Fighter.spawn(w, ship.visual, pos, "enemy", "pirate", ship)
	f.hp = 9999.0
	f.max_hp = 9999.0
	f.has_pistol = false
	f.process_mode = Node.PROCESS_MODE_DISABLED
	return f


static var _fails: Array = []


static func _check(ok: bool, what: String) -> void:
	print("  ", "ok " if ok else "FAIL ", what)
	if not ok:
		_fails.append(what)


static func _n(tag: String) -> int:
	return int(FX.juice_count.get(tag, 0))


## Nút hạt / lưới / đèn đang là con trực tiếp của thế giới (để bắt rò nút).
static func _fx_nodes(w: Node) -> Array:
	return w.get_children().filter(func(c: Node) -> bool:
		return (c is CPUParticles3D or c is MeshInstance3D or c is Label3D or c is OmniLight3D) and not c.is_queued_for_deletion()
	).map(func(c: Node) -> int: return c.get_instance_id())


## Máy quay riêng nhìn ngang vào chỗ a-b (chỉ để chụp cận cảnh).
static func _cam(w: Node, a: Vector3, b: Vector3, dist: float, up: float) -> Camera3D:
	var c := Camera3D.new()
	c.fov = 55.0
	w.add_child(c)
	var mid := (a + b) * 0.5 + Vector3(0, 1.2, 0)
	var side := (b - a).cross(Vector3.UP).normalized()
	c.global_position = mid + side * dist + Vector3(0, up, 0)
	c.look_at(mid)
	c.current = true
	return c


static func run(w: Node) -> void:
	_fails.clear()
	if not FX.juice:
		print("JUICE SKIP (GM_JUICE=0)")
		return
	var foes: Array = await w._fx_stage(90.0)
	var sh: Ship = w.player_ship
	var en: Ship = foes[1]
	var ch: Node = w.character
	var deck := Vector3(0.0, ShipLayout.floor_y(sh.prof, 0.0, ShipLayout.z_of(sh.prof, 0.3)), ShipLayout.z_of(sh.prof, 0.3))
	w._enter_deck(deck, PI)
	ch.hp = 100.0
	ch.max_hp = 100.0
	await w._wait(1.0)

	if _want("sword"):
		# Ẩn thuỷ thủ cho khỏi đi ngang che cảnh chụp.
		for c: Variant in sh.crew:
			if is_instance_valid(c):
				(c as Node3D).visible = false
		var f := _foe(w, sh, ch.position + ch.facing_dir() * 1.4)
		f.rotation.y = ch.yaw + PI
		ch.cam_yaw = ch.yaw + PI + 0.9
		ch.cam_pitch = -0.2
		await w._wait(0.5)
		f.human.process_mode = Node.PROCESS_MODE_ALWAYS
		var cc := _cam(w, ch.global_position, f.global_position, 3.0, 0.7)
		await w._wait(0.2)
		var c0 := {"blood": _n("blood"), "flash": _n("flash"), "stop": _n("stop"), "kick": _n("kick")}
		# Nhát chém thật của người chơi (qua _attack): trúng thì khựng hình + giật camera.
		ch.attack()
		var slow := false
		for i in 90:
			await w.get_tree().process_frame
			if _n("blood") > int(c0.blood):
				slow = FX.time_factor() < 0.5
				break
		await _frames(w, 3)
		await w._shot("chem")
		_check(_n("blood") > int(c0.blood) and _n("flash") > int(c0.flash), "chém trúng: máu + loé người")   # no-tr
		_check(slow and _n("stop") > int(c0.stop) and _n("kick") > int(c0.kick), "chém trúng: khựng hình + giật camera")   # no-tr
		await w._wait(0.6)
		_check(is_equal_approx(Engine.time_scale, 1.0), "hết khựng hình, time_scale = %.2f" % Engine.time_scale)   # no-tr
		# Đỡ đòn: tia lửa thép.
		ch.blocking = true
		var k0 := _n("clang")
		ch.yaw = atan2(f.position.x - ch.position.x, f.position.z - ch.position.z)
		ch.hurt(10.0, f, "sword")
		await _frames(w, 3)
		await w._shot("do")
		_check(_n("clang") > k0, "đỡ đòn: tia lửa thép")   # no-tr
		ch.blocking = false
		cc.queue_free()
		ch.camera.current = true
		for c: Variant in sh.crew:
			if is_instance_valid(c):
				(c as Node3D).visible = true
		w.combatants.erase(f)
		f.queue_free()

	if _want("hurt"):
		ch.cam_yaw = PI
		ch.cam_pitch = -0.15
		await w._wait(0.8)
		# Kẻ địch đứng bên PHẢI người chơi theo hướng máy quay: cung phải nằm bên phải màn hình.
		var right: Vector3 = sh.visual.global_basis.inverse() * ch.camera.global_basis.x
		var f2 := _foe(w, sh, ch.position + Vector3(right.x, 0, right.z).normalized() * 2.4)
		ch.hurt(25.0, f2, "pistol")
		await _frames(w, 6)
		await w._shot("trung")
		_check(w.screen_fx.last_dir.x > 0.8, "cung chỉ đúng bên phải (%s)" % w.screen_fx.last_dir)   # no-tr
		_check(w.screen_fx.arrows == 1 and w.screen_fx.strength > 0.2, "trúng đạn: viền đỏ + cung chỉ hướng (arrows=%d)" % w.screen_fx.arrows)   # no-tr
		await w._wait(1.8)
		_check(w.screen_fx.arrows == 0 and w.screen_fx.strength < 0.01, "viền đỏ tự tắt")   # no-tr
		ch.hp = 18.0
		await w._wait(1.0)
		await w._shot("mauthap")
		_check(w.screen_fx.strength > 0.05, "máu thấp: viền đập")   # no-tr
		ch.hp = 100.0
		w.combatants.erase(f2)
		f2.queue_free()

	if _want("gun"):
		ch.cam_yaw = PI
		ch.cam_pitch = -0.05
		await w._wait(1.2)
		ch.aiming = true
		ch.reload_t = 0.0
		ch._act_t = 0.0
		await w._wait(0.4)
		ch.aiming = true
		ch.reload_t = 0.0
		var g0 := _n("gun")
		var t0 := _n("tracer")
		var s0 := _n("smoke")
		ch.shoot()
		await _frames(w, 2)
		await w._shot("sung")
		_check(_n("gun") > g0 and _n("tracer") > t0 and _n("smoke") > s0, "bắn súng: chớp nòng + vệt đạn + khói")   # no-tr
		await w._wait(0.8)
		await w._shot("sung_khoi")
		ch.aiming = false

	w._enter_sail()
	await w._wait(0.5)

	if _want("water"):
		var at: Vector3 = sh.global_position + sh.right() * 24.0 + sh.forward() * 4.0
		w._cam_pin = Transform3D.IDENTITY.translated(at + Vector3(2.0, 7.0, 20.0)).looking_at(at + Vector3(0, 3.0, 0), Vector3.UP)
		await w._wait(0.8)
		var w0 := _n("column")
		for k in 3:
			var ball := Node3D.new()
			ball.set_script(Ship.Cannonball)
			ball.set("vel", Vector3(0, -40.0, 0))
			w.add_child(ball)
			ball.global_position = at + Vector3((k - 1) * 6.0, 5.0, (k % 2) * 4.0)
		await w._wait(0.4)
		await w._shot("nuoc_a")
		await w._wait(0.45)
		await w._shot("nuoc_b")
		_check(_n("column") >= w0 + 3 and _n("ring") >= 3 and _n("drop") >= 3, "đạn rơi nước: cột nước + vành bọt + giọt (cột %d)" % (_n("column") - w0))   # no-tr
		w._cam_pin = null
		await w._wait(1.0)

	if _want("wake"):
		sh.anchored = false
		sh.sail_level = 2
		sh.sail_target = 2
		await w._wait(1.0)
		sh.speed = 13.0
		await w._wait(2.5)
		var side: Vector3 = sh.right() * (sh.half_beam + 14.0) + sh.forward() * (sh.half_len + 8.0)
		w._cam_pin = Transform3D.IDENTITY.translated(sh.global_position + side + Vector3(0, 6.0, 0)).looking_at(sh.global_position + sh.forward() * (sh.half_len * 0.6) + Vector3(0, 1.0, 0), Vector3.UP)
		await _frames(w, 3)
		await w._shot("mui")
		_check(w.get_node("BowSpray").active >= 1, "tàu chạy: sóng bạc mũi (active=%d)" % w.get_node("BowSpray").active)   # no-tr
		w._cam_pin = null
		sh.anchored = true
		sh.sail_level = 0
		sh.sail_target = 0
		sh.speed = 0.0
		await w._wait(1.0)
		_check(w.get_node("BowSpray").active == 0, "tàu đứng: tắt sóng mũi")   # no-tr

	if _want("fire"):
		var prof: Dictionary = en.prof
		var z := ShipLayout.z_of(prof, 0.35)
		en.add_hazard("fire", Vector3(1.0, ShipLayout.floor_y(prof, 1.0, z), z), 0)
		var z2 := ShipLayout.z_of(prof, 0.62)
		en.add_hazard("fire", Vector3(-1.2, ShipLayout.floor_y(prof, -1.2, z2), z2), 0)
		var from: Vector3 = en.global_position - en.right() * (en.half_beam + 24.0) + Vector3(0, 11.0, 6.0)
		w._cam_pin = Transform3D.IDENTITY.translated(from).looking_at(en.global_position + Vector3(0, 7.0, 0), Vector3.UP)
		await w._wait(3.5)
		await w._shot("chay")
		var fires := en.visual.get_children().filter(func(c: Node) -> bool: return c.get_child_count() >= 2 and c.get_child(0) is CPUParticles3D)
		_check(_n("fire") >= 2 and fires.size() >= 2, "cháy: %d đám lửa gắn trên tàu" % fires.size())   # no-tr
		en.repair_full()
		await w._wait(5.5)
		var left := en.visual.get_children().filter(func(c: Node) -> bool: return c.get_child_count() >= 2 and c.get_child(0) is CPUParticles3D)
		_check(left.is_empty(), "dập lửa: đám lửa tự xoá (còn %d)" % left.size())   # no-tr
		w._cam_pin = null
		await w._wait(0.5)

	if _want("loot"):
		var n := Island.kit("crate")
		n.scale = Vector3.ONE * 1.7
		w.add_child(n)
		n.global_position = sh.global_position + sh.right() * (sh.half_beam + 4.0)
		w.cam_yaw = sh.rotation.y + PI * 0.5 + 0.5
		w.cam_pitch = 0.3
		w.cam_dist = 30.0
		await w._wait(0.2)
		# Thêm vào danh sách vớt: khung sau tàu vớt ngay.
		w.loot.append({"node": n, "gold": 240, "ttl": 60.0, "spin": 0.2, "faction": "pirate", "tier": 0})
		await w._wait(0.35)
		await w._shot("nhat")
		_check(_n("coin") >= 4 and _n("goldtext") >= 1, "nhặt đồ: đồng vàng bay + số vàng")   # no-tr

	# Mọi thứ tự dọn: không còn nút hiệu ứng nào sống.
	await w._wait(8.0)
	_check(FX.juice_live == 0, "nút hiệu ứng còn sống = %d" % FX.juice_live)   # no-tr
	var before := _fx_nodes(w)
	var at: Vector3 = sh.global_position + sh.right() * 30.0
	for i in 40:
		FX.splash(w, at)
		FX.pistol_smoke(w, at + Vector3.UP * 3.0, Vector3.RIGHT)
		FX.blood(w, at + Vector3.UP * 3.0, Vector3.RIGHT)
	_check(FX.juice_live <= FX.JUICE_CAP + 8, "dồn 40 lần: nút sống %d <= trần %d" % [FX.juice_live, FX.JUICE_CAP])   # no-tr
	await w._wait(9.0)
	# Trận vẫn đang diễn (lính còn bắn) nên chỉ tính rò khi một nút MỚI còn sống mãi: chờ thêm rồi soát lại.
	var fresh := _fx_nodes(w).filter(func(id: int) -> bool: return not before.has(id))
	await w._wait(9.0)
	var leaked := fresh.filter(func(id: int) -> bool: return is_instance_id_valid(id))
	_check(leaked.is_empty(), "sau khi dồn: không rò nút (còn %d)" % leaked.size())   # no-tr
	# Đồ hoạ Thấp: ít hạt hơn (một cột nước, không bụi nước).
	var q := Settings.quality
	Settings.quality = 0
	var col0 := _n("column")
	var mist0 := _n("mist")
	FX.splash(w, at)
	_check(_n("column") - col0 == 1 and _n("mist") == mist0, "đồ hoạ Thấp: bản rút gọn")   # no-tr
	Settings.quality = q
	await w._wait(3.5)
	print("JUICE ", "OK" if _fails.is_empty() else "FAIL " + str(_fails))
