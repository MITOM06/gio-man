extends "res://scripts/landing_test.gd"
## GM_SCENE=lenh: các lệnh mới trên bờ (AQ6): bánh xe Y, gợi ý phím, đứng lại ở chỗ chỉ định, chia ra, đánh đúng tên bị chỉ
## mặt, rón rén phục kích (bị thấy khó hơn, địch tới gần / hiệu lệnh / tiếng súng thì cùng xông ra), rút về tàu, bỏ chạy.
## GM_PART=cat: phục kích ngay trên bãi cát, xem ai nấp sau gì, ai nằm rạp; đếm tiếng chân.
## GM_SHIP: tàu (mặc định bao_tap, có xuồng); GM_PART=boi: tàu không xuồng, bơi về leo thang.

var ord: CrewOrders
var land: Landing
var ch: PlayerCharacter


static func run(w: Node) -> void:
	var t = (load("res://tools/lenh_test.gd") as Script).new()
	t.world = w
	await t._run()


func _check(good: bool, what: String) -> void:
	if not good:
		_bad += 1
	print("LENH ", "OK   " if good else "FAIL ", what)


func _key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	await world.get_tree().process_frame


func _clear_foes() -> void:
	for e: Variant in world.combatants.duplicate():
		if is_instance_valid(e) and e is Fighter and (e as Fighter).team == "enemy":
			world.combatants.erase(e)
			(e as Node).queue_free()


func _foe(at: Vector3, yaw := 0.0) -> Fighter:
	var p := land.unblock(at)
	var e := Fighter.spawn(world, world, Vector3(p.x, world.terrain_height(p), p.z), "enemy", "pirate")
	e.hp = 60.0
	e.has_pistol = false
	e.rotation.y = yaw
	e.home = e.position
	return e


## Chỗ đất trống tới được, cách c chừng d.
func _open_spot(c: Vector3, dir: Vector3, d: float) -> Vector3:
	for dd: float in [d, d - 3.0, d + 3.0, d - 6.0]:
		for deg: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
			var q := c + dir.rotated(Vector3.UP, deg_to_rad(deg)) * dd
			q.y = world.terrain_height(q)
			if q.y > 0.5 and ord.clear_path(c, q):
				return q
	return Vector3.INF


func _all(men: Array, f: Callable) -> bool:
	return men.all(f)


func _high_shot(name: String, c: Vector3, back := 9.0) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = c + Vector3(back, back * 1.05, back)
	cam.look_at(c)
	var old: Camera3D = world.get_viewport().get_camera_3d()
	cam.current = true
	await _wait(0.1)
	await world._shot(name)
	old.current = true
	cam.queue_free()


func _wait_for(sec: float, done: Callable) -> bool:
	var t := 0.0
	while t < sec:
		ch.hp = ch.max_hp
		if done.call():
			return true
		await _wait(0.2)
		t += 0.2
	return done.call()


func _run() -> void:
	world._general_t = 1e9
	world._spawn_t = 1e9
	world._test_ship()
	await _wait(0.5)
	for e: Variant in world.enemies.duplicate():
		(e as Node).queue_free()
	world.enemies.clear()
	Game.add_gold(999999)
	var swim := OS.get_environment("GM_PART") == "boi"
	var sid := OS.get_environment("GM_SHIP")
	world.shop_buy(sid if sid != "" else ("thuyen_chai" if swim else "bao_tap"))
	await _wait(0.5)
	world.weather.call("set_state", "clear", true)
	world.daynight.call("set_hour", 11.0)
	land = world.landing
	ord = land.orders
	ch = world.character
	if await _land(land.capacity()):
		if swim:
			await _swim_part()
		elif OS.get_environment("GM_PART") == "cat":
			await _sand_part()
		else:
			await _main_part()
	print("LENH OK" if _bad == 0 else "LENH FAIL %d" % _bad)
	world.get_tree().quit()


func _main_part() -> void:
	_check(ord._tip != null, "vừa lên bờ có gợi ý phím Y")  # no-tr
	await world._shot("goi_y")
	_clear_foes()
	var inland: Vector3 = land.boats[0].dir
	await _walk(inland, 3.0)
	await _wait(5.0)
	_check(ord._tip == null, "gợi ý tự tắt")  # no-tr
	var men := _alive_party()
	var n := men.size()
	_check(n >= 4, "có %d người" % n)  # no-tr

	# Bánh xe: Y mở, rê chuột chọn, chuột trái phát; giữ Y rồi thả cũng phát.
	await _key(KEY_Y)
	await _key(KEY_Y, false)
	await _wait(0.3)
	_check(ord._wheel != null, "Y mở bánh xe")  # no-tr
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(80, 0)
	var yaw0 := ch.cam_yaw
	Input.parse_input_event(mm)
	await _wait(0.2)
	_check(ord._wheel.hovered() == 2 and is_equal_approx(yaw0, ch.cam_yaw), "rê chuột chọn ô, máy quay đứng yên")  # no-tr
	await world._shot("banh_xe")
	await _key(KEY_2)
	_check(ord.order == "hold" and not ord.is_open(), "phím 2 phát lệnh đứng lại")  # no-tr
	await _key(KEY_Y)
	await _wait(0.5)
	var mm2 := InputEventMouseMotion.new()
	mm2.relative = Vector2(0, -80)
	Input.parse_input_event(mm2)
	await _wait(0.1)
	await _key(KEY_Y, false)
	_check(ord.order == "follow" and not ord.is_open(), "giữ Y rồi thả phát lệnh đi theo")  # no-tr

	# Mình đứng lại thì họ dạt ra hai bên, không chắn máy quay.
	await _wait(5.0)
	var cam_p: Vector3 = world.get_viewport().get_camera_3d().global_position
	var clear := 9.0
	for f0: Fighter in _alive_party():
		var seg := Geometry2D.get_closest_point_to_segment(Vector2(f0.position.x, f0.position.z), Vector2(cam_p.x, cam_p.z), Vector2(ch.global_position.x, ch.global_position.z))
		clear = minf(clear, seg.distance_to(Vector2(f0.position.x, f0.position.z)))
	_check(clear > 0.8, "không ai đứng chắn máy quay (gần nhất %.1f m)" % clear)  # no-tr
	await world._shot("dung_nghi")

	# Đứng lại ở chỗ chỉ định.
	var c := ch.global_position
	var at := _open_spot(c, inland, 12.0)
	_check(at != Vector3.INF, "có chỗ trống")  # no-tr
	ord.send("hold", at)
	var ok1 := await _wait_for(14.0, func() -> bool: return _spread(_alive_party(), at) < 3.0 + n * 0.2)
	_check(ok1, "ra đứng ở chỗ chỉ định (xa nhất %.1f m)" % _spread(_alive_party(), at))  # no-tr
	await _wait(1.0)
	await _high_shot("dung_lai", at)

	# Chia ra: mỗi nhóm một hướng, quay mặt ra ngoài.
	ord.give("spread")
	await _wait_for(14.0, func() -> bool: return _all(_alive_party(), func(f: Fighter) -> bool: return f.position.distance_to(f.get_meta("post")) < 0.6))
	await _wait(1.0)
	men = _alive_party()
	var groups := {}
	var out_ok := true
	for f: Fighter in men:
		groups[int(f.get_meta("grp"))] = true
		out_ok = out_ok and f.facing_dir().dot((f.get_meta("look") as Vector3).normalized()) > 0.8
	_check(groups.size() >= 2 and out_ok and _spread(men, c) > 4.0, "chia %d nhóm, quay mặt ra ngoài, xa nhất %.1f m" % [groups.size(), _spread(men, c)])  # no-tr
	await _high_shot("chia_ra", c, 12.0)
	await world._shot("chia_ra_sau")

	# Chỉ mặt một tên trong hai tên.
	ord.give("follow")
	await _wait(5.0)
	at = _open_spot(ch.global_position, inland, 14.0)
	var a := _foe(at, atan2(inland.x, inland.z))
	var b := _foe(_open_spot(at, inland, 11.0), atan2(inland.x, inland.z))
	b.hp = 400.0
	ord.give("attack")
	ch.cam_yaw = atan2(ch.position.x - a.position.x, ch.position.z - a.position.z)
	ch.cam_pitch = -0.08
	await _wait(0.6)
	_check(ord.aiming and ord._aim_foe == a, "nhìn vào tên lính thì chọn đúng tên đó")  # no-tr
	await world._shot("chi_mat")
	ord.confirm()
	if ord.order != "attack" or ord.target != a:
		ord._cancel()
		ord.attack_foe(a)
	await _wait(0.4)
	_check(ord._mark != null and Vector2(ord._mark.global_position.x - a.global_position.x, ord._mark.global_position.z - a.global_position.z).length() < 1.0, "dấu ở trên đầu mục tiêu")  # no-tr
	await world._shot("danh_ten")
	var ok2 := await _wait_for(30.0, func() -> bool: return not is_instance_valid(a) or not a.alive)
	_check(ok2, "hạ đúng tên bị chỉ")  # no-tr
	await _wait(0.5)
	_check(ord.order == "follow" and ord._mark == null, "hạ xong tự về đi theo")  # no-tr
	_clear_foes()

	# Phục kích: khom, tản, nằm im.
	await _wait(4.0)
	at = _open_spot(ch.global_position, inland, 13.0)
	ord.send("ambush", at)
	await _wait(1.2)
	var clip := str((_alive_party()[0] as Fighter).human._cur)
	_check(clip == Human.A_CROUCH_WALK, "đi khom (%s)" % clip)  # no-tr
	await world._shot("ron_ren")
	var ok3 := await _wait_for(30.0, func() -> bool: return _all(_alive_party(), func(f: Fighter) -> bool: return f.has_meta("hid")))
	men = _alive_party()
	_check(ok3, "cả nhóm đã nấp")  # no-tr
	var near := 99.0
	for x: Fighter in men:
		for y: Fighter in men:
			if x != y:
				near = minf(near, x.position.distance_to(y.position))
	_check(near > 0.9 and _spread(men, at) > 3.0, "tản quanh điểm (gần nhau nhất %.1f, xa nhất %.1f)" % [near, _spread(men, at)])  # no-tr
	_covers(at, "rìa cây")  # no-tr
	await _high_shot("phuc_kich", at, 10.0)
	await _high_shot("phuc_kich_gan", (men[0] as Fighter).position, 2.2)
	# Địch đứng cách người nấp 8,5 m, nhìn thẳng tới: không thấy. Lệnh thường thì đã thấy.
	var m0: Fighter = men[0]
	var away := (m0.position - at) * Vector3(1, 0, 1)
	# Chọn người nào mà chỗ đứng của tên này cách mọi người khác cũng trên 8 m (dưới 6,5 m là cả nhóm xông ra).
	for f4: Fighter in men:
		var aw := (f4.position - at) * Vector3(1, 0, 1)
		var sp := f4.position + aw.normalized() * 8.5
		if aw.length() > 2.0 and world.terrain_height(sp) > 0.3 and men.all(func(o: Fighter) -> bool: return o.position.distance_to(sp) > 8.0):
			m0 = f4
			away = aw
			break
	# Thuyền trưởng lùi hẳn ra xa: đo người nấp có bị thấy không, mà tên này hiện ra ngay cạnh thuyền trưởng thì nó thấy thuyền trưởng.
	var ch_was: Vector3 = ch.global_position
	var far_at: Vector3 = land.unblock(at - away.normalized() * 32.0)
	ch.global_position = Vector3(far_at.x, world.terrain_height(far_at) + 0.05, far_at.z)
	var spy := _foe(m0.position + away.normalized() * 8.5)
	spy.rotation.y = atan2(-away.x, -away.z)
	var sneak := ord.seen_from(spy, m0)
	ord.phase = "strike"
	var plain := ord.seen_from(spy, m0)
	ord.phase = "creep"
	_check(sneak <= 3.0 and plain >= 6.0, "khó bị thấy hơn (%.1f m so với %.1f m)" % [sneak, plain])  # no-tr
	var first := ""
	for i in 30:
		await _wait(0.05)
		if first == "" and (spy.state != "idle" or ord.phase != "creep"):
			first = "%.2f giây: %s / %s, thanh nghi %.2f, m0 %.1f %s" % [i * 0.05, spy.state, ord.phase, spy.meter, m0.position.distance_to(spy.position), m0.get_meta("cover", "")]
	if spy.state == "combat" or ord.phase != "creep":
		print("LENH    lộ: địch %s, nhóm %s, cách từng người %s" % [spy.state, ord.phase, men.map(func(o: Fighter) -> String: return "%.1f%s" % [o.position.distance_to(spy.position), "" if o.has_meta("hid") else " (chưa nấp)"])], ", thuyền trưởng cách %.1f, đo thấy %.1f / giây, lộ ra lúc %s" % [ch.global_position.distance_to(spy.position), spy._sense_player(ch), first])  # no-tr
	_check(spy.state != "combat" and ord.phase == "creep", "địch cách %.1f m không hay biết, anh em nằm im" % _spread([m0], spy.position))  # no-tr
	ch.global_position = ch_was
	_clear_foes()
	await _wait(0.3)
	# Địch đi vào giữa: cùng bật dậy.
	var walk_from := _open_spot(at, inland, 14.0)
	var prey: Array = [_foe(walk_from), _foe(walk_from + Vector3(1.2, 0, 0.6))]
	for e: Fighter in prey:
		e.job = "patrol"
		e.points = [at, walk_from]
	var ok4 := await _wait_for(25.0, func() -> bool: return ord.phase == "strike")
	var dmin := 99.0
	for f2: Fighter in _alive_party():
		for e2: Fighter in prey:
			dmin = minf(dmin, f2.position.distance_to(e2.position))
	_check(ok4 and dmin < CrewOrders.POUNCE_R + 1.0, "địch vào tầm thì xông ra (gần nhất %.1f m)" % dmin)  # no-tr
	await _wait(0.9)
	var up := _alive_party().filter(func(f: Fighter) -> bool: return f.state == "combat").size()
	_check(up >= ceili(_alive_party().size() * 0.7), "cùng đánh (%d/%d)" % [up, _alive_party().size()])  # no-tr
	await _high_shot("xong_ra", at, 9.0)
	var ok5 := await _wait_for(25.0, func() -> bool: return _all(prey, func(e: Variant) -> bool: return not is_instance_valid(e) or not (e as Fighter).alive))
	_check(ok5, "hạ hết địch lọt ổ")  # no-tr
	var ok6 := await _wait_for(20.0, func() -> bool: return ord.phase == "creep" and _all(_alive_party(), func(f: Fighter) -> bool: return f.has_meta("hid")))
	_check(ok6, "xong thì lui về chỗ nấp")  # no-tr
	# Hiệu lệnh.
	await _key(KEY_Y)
	await _key(KEY_Y, false)
	await _wait(0.1)
	await _key(KEY_5)
	_check(ord.phase == "strike", "Y rồi 5 lúc đang nấp là hô xông lên")  # no-tr
	await _wait(4.0)
	_check(ord.phase == "creep", "không có địch thì lại nấp")  # no-tr
	ch.reload_t = 2.0
	await _wait(0.3)
	_check(ord.phase == "strike", "thuyền trưởng nổ súng thì xông ra")  # no-tr

	# Bỏ chạy, rồi rút về xuồng.
	ch.reload_t = 0.0
	ord.give("scatter")
	var from := ch.global_position
	await _wait(2.0)
	await world._shot("bo_chay")
	await _wait(4.0)
	_check(_spread(_alive_party(), from) > 9.0, "bỏ chạy (xa nhất %.1f m)" % _spread(_alive_party(), from))  # no-tr
	ord.give("boat")
	var home: Vector3 = land.boats[0].at
	var ok7 := await _wait_for(30.0, func() -> bool: return _all(_alive_party(), func(f: Fighter) -> bool: return f.position.distance_to(home) < 13.0))
	_check(ok7, "rút về xuồng")  # no-tr
	await _high_shot("ve_xuong", home, 9.0)
	# Thuyền trưởng ở xa, quay lưng lại: họ chèo về tàu trước.
	var crew0: int = world.player_ship.crew.size()
	var far := ch.global_position
	for d: float in [70.0, 60.0, 52.0]:
		var q := home + inland * d
		q.y = world.terrain_height(q)
		if q.y > 0.4:
			far = q
			break
	ch.place(far + Vector3(0, 0.4, 0), atan2(inland.x, inland.z))
	ch.cam_yaw = atan2(-inland.x, -inland.z)
	var ok8 := await _wait_for(15.0, func() -> bool: return _alive_party().is_empty())
	_check(ok8 and world.player_ship.crew.size() > crew0 and land.boats.size() == 1, "khuất mắt thì chèo về tàu, để lại một xuồng (thuỷ thủ trên tàu %d → %d)" % [crew0, world.player_ship.crew.size()])  # no-tr


## Từng người nấp sau gì: sau vật / trong bụi thì người đứng ở điểm phục kích không thấy, đất trống thì phải nằm rạp hẳn xuống.
func _covers(at: Vector3, where: String) -> void:
	var by := {}
	var bad := 0
	var eye := at + Vector3(0, 1.6, 0)
	eye.y = float(world.terrain_height(at)) + 1.6
	for f: Fighter in _alive_party():
		var k := str(f.get_meta("cover", "?"))
		by[k] = int(by.get(k, 0)) + 1
		var sk := f.human.skeleton
		var hip := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("DEF-hips")).origin).y - f.global_position.y
		var head := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("DEF-head")).origin).y - f.global_position.y
		var pose := sk.get_node_or_null("NamRap") as PronePose      # tư thế dựng sau hoạt cảnh: xương đọc ở đây là trước khi dựng
		if pose != null:
			hip = pose.hip_y
			head = pose.head_y
		var good := false
		match k:
			"vat":
				good = world._solid_between(eye, f.global_position + Vector3(0, 0.5, 0))
			"bui":
				good = world.in_bush(f.global_position)
			"rap":
				good = hip < 0.4 and head < 0.8
		if not good:
			bad += 1
		print("LENH    %s xa %.1f m, hông %.2f, đầu %.2f%s" % [k, f.global_position.distance_to(at), hip, head, "" if good else "  <-- hở"])  # no-tr
	_check(bad <= 1, "%s: chỗ nấp %s, hở %d" % [where, by, bad])  # no-tr


## Phục kích ngay trên bãi: có xuồng, đá, rìa cây trong tầm thì nấp sau đó, hết chỗ thì nằm rạp.
func _sand_part() -> void:
	_clear_foes()
	var inland: Vector3 = land.boats[0].dir
	await _walk(inland, 4.0)
	await _wait(3.0)
	var feet: FootFall = null
	for c: Node in land.get_children():
		if c is FootFall:
			feet = c
	var side := inland.cross(Vector3.UP)
	var n := 0
	for e: Array in [[16.0, "bãi bên trái"], [-16.0, "bãi bên phải"]]:  # no-tr
		var at := _open_spot(ch.global_position, side * signf(float(e[0])), absf(float(e[0])))
		if at == Vector3.INF:
			continue
		var h0 := feet.heard
		var t0 := Time.get_ticks_usec()
		ord.send("ambush", at)
		print("LENH    tìm chỗ nấp %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))  # no-tr
		await _wait_for(30.0, func() -> bool: return _all(_alive_party(), func(f: Fighter) -> bool: return f.has_meta("hid")))
		await _wait(1.5)
		_covers(at, str(e[1]))
		_check(feet.heard > h0 + 3, "có tiếng chân (%d)" % (feet.heard - h0))  # no-tr
		n += 1
		await _high_shot("cat_%d" % n, at, 9.0)
		for f: Fighter in _alive_party():
			if str(f.get_meta("cover", "")) == "rap":
				await _high_shot("rap_%d" % n, f.global_position, 1.6)
				break
		ord.give("follow")
		await _wait(4.0)
		_check(_all(_alive_party(), func(f: Fighter) -> bool: return not f.has_meta("prone") and f.human.skeleton.get_node_or_null("NamRap") == null), "đứng dậy đi theo thì hết nằm")  # no-tr


## Tàu không xuồng: lệnh rút là bơi về, leo thang mạn lên boong.
func _swim_part() -> void:
	_clear_foes()
	var inland: Vector3 = land._cache.dir
	await _walk(inland, 14.0)
	await _wait(3.0)
	var n := _alive_party().size()
	var crew0: int = world.player_ship.crew.size()
	ord.give("boat")
	await _wait(6.0)
	await world._shot("boi_ve")
	var climb := func() -> bool: return land.swim_home != null and land.swim_home.men.any(func(m: Dictionary) -> bool: return str(m.st) == "wall")
	_check(await _wait_for(60.0, climb), "có người leo thang mạn")  # no-tr
	if OS.get_environment("GM_SHOT") != "":
		for m: Dictionary in land.swim_home.men:
			if str(m.st) == "wall":
				var p: Vector3 = (m.n as Node3D).global_position
				var out: Vector3 = (p - world.player_ship.global_position) * Vector3(1, 0, 1)
				var cam := Camera3D.new()
				world.add_child(cam)
				cam.global_position = p + out.normalized() * 5.0 + Vector3(2.5, 2.0, 0)
				cam.look_at(p + Vector3(0, 1, 0))
				cam.current = true
				await _wait(0.15)
				await world._shot("leo_mạn".replace("ạ", "a"))
				cam.queue_free()
				break
	await _wait_for(60.0, func() -> bool: return _alive_party().is_empty() and land.swim_home != null and land.swim_home.men.is_empty())
	_check(_alive_party().is_empty() and world.player_ship.crew.size() == crew0 + n, "%d người đã lên tàu (%d → %d)" % [n, crew0, world.player_ship.crew.size()])  # no-tr
