extends RefCounted
## AN5: đoàn tàu chở hàng (scripts/convoy.gd). GM_SCENE=doantau [GM_SHOT=<tên.png>, chạy có cửa sổ].

const EnemyAI := preload("res://scripts/enemy_ai.gd")
static var bad := 0


static func _ok(c: bool, what: String) -> void:
	print("DOANTAU ", "ok   " if c else "SAI  ", what)
	if not c:
		bad += 1


## Khoảng cách từ mỗi tàu tới chỗ của nó trong đội hình.
static func _off(c: Convoy) -> Array:
	var out: Array = []
	for i in range(1, c.ships.size()):
		var s: Ship = c.ships[i]
		var d := EnemyAI.station(c.lead(), (s.get_meta("ai") as Node).get("slot")) - s.global_position
		out.append(snappedf(Vector2(d.x, d.z).length(), 1.0))
	return out


static func run(w: Node) -> void:
	bad = 0
	Game.toast.connect(func(s: String) -> void: print("DOANTAU      | ", s))
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		if v != "_spawn_t" or OS.get_environment("GM_PART") != "tu":
			w.set(v, 1e9)
	Game.notoriety = 0.0
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	w.enemies.clear()
	var c: Convoy = w.convoy
	var me: Ship = w.player_ship
	# Ra giữa biển, trong vùng có cảng ở gần.
	for k in 4000:
		var at := Vector3(randf_range(-4500, 4500), 0, randf_range(-4500, 4500))
		if w.is_open_sea(at, 700.0) and Legends.LIST.values().all(func(q: Dictionary) -> bool: return (q["pos"] as Vector2).distance_to(Vector2(at.x, at.z)) > 2600.0):
			me.global_position = at
			break
	me.anchored = true
	me.max_hp = 1e6
	me.hp = 1e6
	w.call("_enter_sail")
	await w.call("_wait", 0.5)
	if OS.get_environment("GM_PART") == "tu":
		await _tu(w)
		_end()
		return
	var tries := 0
	while not c.launch() and tries < 20:
		tries += 1
	_ok(c.active(), "tìm được tuyến sau %d lần thử thêm" % tries)
	var t := 0.0
	while (c.ships.size() < 4 or c._coming > 0) and t < 90.0:
		await w.call("_wait", 0.5)
		t += 0.5
	_ok(c.ships.size() == 4, "đủ 4 tàu sau %.0f s: %s" % [t, c.ships.map(func(s: Ship) -> String: return s.display_name)])
	if c.ships.size() < 2:
		_end()
		return
	var from := c.lead().global_position
	var goal: Vector3 = (c.lead().get_meta("ai").get("course") as Array)[0]
	var worst := 0.0
	var sum := 0.0
	var n := 0
	var near := 1e9
	w.test_speed = 4.0
	for i in 200:
		await w.call("_wait", 1.0)
		if c.ships.size() < 4:
			break
		var o := _off(c)
		if i % 25 == 0:
			print("DOANTAU      t=", i, " lệch ", o, " tốc độ ", c.ships.map(func(s: Ship) -> float: return snappedf(s.speed, 0.1)), " cách người chơi ", int(c.lead().global_position.distance_to(me.global_position)))
		if i > 60:
			for d: float in o:
				worst = maxf(worst, d)
				sum += d
				n += 1
		for a in c.ships.size():
			for b in range(a + 1, c.ships.size()):
				var sa: Ship = c.ships[a]
				var sb: Ship = c.ships[b]
				near = minf(near, sa.global_position.distance_to(sb.global_position) - sa.half_beam - sb.half_beam)
	w.test_speed = 1.0
	_ok(n > 0 and sum / maxi(n, 1) < 35.0 and worst < 110.0, "giữ đội hình: lệch trung bình %.0f m, xa nhất %.0f m" % [sum / maxi(n, 1), worst])
	_ok(near > 20.0, "không quệt nhau: hai tâm tàu gần nhất trừ bề ngang còn %.0f m" % near)
	var went := c.lead().global_position - from
	_ok(went.length() > 500.0 and went.normalized().dot((goal - from).normalized()) > 0.9, "tàu dẫn đi đúng tuyến %.0f m tới %s" % [went.length(), c.dest.def.get("port", "?") if c.dest != null else "?"])
	if OS.get_environment("GM_SHOT") != "":
		await _shot(w, c)
	if c.ships.size() < 4:
		_ok(false, "đoàn mất tàu giữa chừng")
		_end()
		return
	# Đẩy hai tàu hộ tống ra xa chỗ, tàu dẫn bẻ sang tuyến khác: phải tự về chỗ mà không đâm nhau.
	for i in [2, 3]:
		var s: Ship = c.ships[i]
		var l := c.lead()
		s.global_position += -l.forward() * 220.0 + l.forward().cross(Vector3.UP) * (120.0 if i == 2 else -60.0)
	for a: float in [0.7, -0.7, 1.2, -1.2, 0.35, -0.35, 0.0]:
		var dir := went.normalized().rotated(Vector3.UP, a)
		if c._clear(c.lead().global_position, dir, 1500.0):
			(c.lead().get_meta("ai") as Node).set("course", [c.lead().global_position + dir * 1500.0])
			print("DOANTAU      tàu dẫn bẻ lái ", a)
			break
	near = 1e9
	w.test_speed = 4.0
	var back := -1
	for i in 150:
		await w.call("_wait", 1.0)
		if c.ships.size() < 4:
			break
		var o := _off(c)
		if i % 20 == 0:
			print("DOANTAU      về chỗ t=", i, " lệch ", o, " tốc độ ", c.ships.map(func(s: Ship) -> float: return snappedf(s.speed, 0.1)))
		if back < 0 and o.all(func(d: float) -> bool: return d < 40.0):
			back = i
		for a in c.ships.size():
			for b in range(a + 1, c.ships.size()):
				near = minf(near, (c.ships[a] as Ship).global_position.distance_to((c.ships[b] as Ship).global_position) - (c.ships[a] as Ship).half_beam - (c.ships[b] as Ship).half_beam)
	w.test_speed = 1.0
	_ok(back >= 0 and back < 130, "tàu bị lệch về lại chỗ sau %d s" % back)
	_ok(near > 20.0, "lúc về chỗ không quệt nhau, gần nhất %.0f m" % near)
	if c.ships.size() < 4:
		_end()
		return
	# Bắn vào tàu hàng: tàu hộ tống quay ra đánh, tàu hàng bỏ chạy.
	var esc: Array = c.ships.filter(func(s: Ship) -> bool: return s.faction == "navy")
	var goods: Array = c.ships.filter(func(s: Ship) -> bool: return s.faction == "merchant")
	me.global_position = c.lead().global_position + c.lead().forward().cross(Vector3.UP) * 330.0
	me.global_position.y = 0.0
	await w.call("_wait", 0.3)
	(goods[1] as Ship).take_damage(5.0, (goods[1] as Ship).global_position, me)
	await w.call("_wait", 2.0)
	_ok(esc.all(func(s: Ship) -> bool: return (s.get_meta("ai") as Node).get("target") == me), "tàu hộ tống nhắm vào mình")
	_ok(goods.all(func(s: Ship) -> bool: return float((s.get_meta("ai") as Node).get("aggro")) > 0.0), "cả hai tàu hàng cùng hoảng")
	var d0 := (goods[0] as Ship).global_position.distance_to(me.global_position)
	w.test_speed = 3.0
	await w.call("_wait", 30.0)
	w.test_speed = 1.0
	var closest := 1e9
	for s: Variant in esc:
		if is_instance_valid(s):
			closest = minf(closest, (s as Ship).global_position.distance_to(me.global_position))
	_ok(closest < 330.0, "tàu hộ tống áp lại gần: %.0f m" % closest)
	_ok(is_instance_valid(goods[0]) and (goods[0] as Ship).global_position.distance_to(me.global_position) > d0, "tàu hàng chạy xa thêm")
	# Mất tàu dẫn: tàu hàng còn lại lên thay, mất nốt thì tàu hộ tống thôi giữ hàng.
	(goods[0] as Ship).take_damage(99999.0, (goods[0] as Ship).global_position, null)
	await w.call("_wait", 2.5)
	_ok(c.lead() == goods[1], "tàu hàng thứ hai lên dẫn")
	(goods[1] as Ship).take_damage(99999.0, (goods[1] as Ship).global_position, null)
	await w.call("_wait", 2.5)
	_ok(not c.active() and c.wait > 200.0, "hết tàu hàng thì đoàn tan, %.0f s nữa mới có đoàn khác" % c.wait)
	_ok(esc.all(func(s: Variant) -> bool: return not is_instance_valid(s) or (s as Ship).get_meta("ai").get("lead") == null), "tàu hộ tống thôi giữ hàng")
	_end()


static func _shot(w: Node, c: Convoy) -> void:
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.far = 6000.0
	cam.fov = 50.0
	var l := c.lead()
	var r := l.forward().cross(Vector3.UP)
	var i := 0
	for v: Vector3 in [r * 330.0 + l.forward() * 120.0 + Vector3.UP * 45.0, Vector3.UP * 420.0 + l.forward() * -60.0, l.forward() * 260.0 + r * 60.0 + Vector3.UP * 14.0]:
		cam.global_position = l.global_position + v
		cam.look_at(l.global_position - l.forward() * 60.0, Vector3.UP if v.y < 300.0 else l.forward())
		cam.make_current()
		await w.call("_wait", 0.6)
		var p := OS.get_environment("GM_SHOT").replace(".png", "_%d.png" % i)
		w.get_viewport().get_texture().get_image().save_png(p)
		i += 1
	cam.queue_free()


## GM_PART=tu: không ép gì, cứ lái giữa biển cho tới khi đoàn tự ra.
static func _tu(w: Node) -> void:
	var c: Convoy = w.convoy
	c.wait = 5.0
	w.test_speed = 4.0
	var t := 0.0
	while c.ships.size() < 4 and t < 400.0:
		await w.call("_wait", 1.0)
		t += 1.0
	w.test_speed = 1.0
	_ok(c.ships.size() >= 3, "đoàn tự ra sau %.0f s: %d tàu, trên biển có %d tàu" % [t, c.ships.size(), w.enemies.size()])
	_ok(w.enemies.size() <= int(w.MAX_ENEMIES) + 2, "không vượt hạn mức tàu")


static func _end() -> void:
	print("DOANTAU ", "OK" if bad == 0 else "FAIL %d" % bad)
