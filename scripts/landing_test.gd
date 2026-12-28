extends RefCounted
## Kịch bản GM_SCENE=doboboat: đổ bộ lên bờ bằng xuồng / bơi vào (scripts/landing.gd).

var world: Node


static func run(w: Node) -> void:
	var t = new()
	t.world = w
	await t._run()


func _wait(sec: float) -> void:
	await world.get_tree().create_timer(sec).timeout


## Chụp boong từng tàu từ trên chéo xuống: xem xuồng nằm đúng giá.
func _look() -> void:
	Game.add_gold(999999)
	world.weather.call("set_state", "clear", true)
	world.daynight.call("set_hour", 11.0)
	var cam := Camera3D.new()
	cam.far = 3000.0
	world.add_child(cam)
	var ids := OS.get_environment("GM_SHIPS")
	for spec: Dictionary in Game.shop_ships():
		if ids != "" and not ids.split(",").has(str(spec.id)):
			continue
		if str(spec.id) != Game.current:
			world.shop_buy(str(spec.id))
		var s: Ship = world.player_ship
		s.global_position = Vector3(600, 0, -300)
		s.rotation.y = 0.0
		await _wait(1.0)
		world.hud.visible = false
		var p: Dictionary = s.prof
		var spots: Array = ShipBuilder.BOAT_SPOTS.get(str(spec.id), [Vector2.ZERO])
		var mid: Vector2 = spots[0]
		var at := Vector3(0, float(p.F), mid.y)
		cam.current = true
		cam.fov = 55.0
		cam.global_position = s.visual.to_global(at + Vector3(float(p.B) * 0.9, float(p.B) * 1.1, 2.0))
		cam.look_at(s.visual.to_global(at))
		await world._shot(str(spec.id))
		cam.global_position = s.visual.to_global(at + Vector3(-float(p.B) * 0.28, 2.0, 7.0))
		cam.look_at(s.visual.to_global(at + Vector3(0, 0.8, 0)))
		await world._shot(str(spec.id) + "_gan")


## Lái thẳng từng tàu vào bờ (căng buồm), đo đáy chỗ tàu dừng lại.
func _ground_probe() -> void:
	var isl: Island = null
	for i: Island in world.islands:
		if str(i.def["id"]) == "hoang_hon":
			isl = i
	Game.add_gold(999999)
	for spec: Dictionary in Game.shop_ships():
		if str(spec.id) != Game.current:
			world.shop_buy(str(spec.id))
		await _wait(0.3)
		var s: Ship = world.player_ship
		for a_deg: float in [0.0, 140.0]:
			var out := Vector3(cos(deg_to_rad(a_deg)), 0, sin(deg_to_rad(a_deg)))
			world._enter_sail()
			s.global_position = Vector3(isl.position.x, 0, isl.position.z) + out * (isl.radius * 1.3 + 90.0)
			s.rotation.y = atan2(out.x, out.z)
			s.speed = 6.0
			s.anchored = false
			s.sail_level = 1
			s.sail_target = 1
			var last := s.global_position
			var still := 0
			for k in 120:
				await _wait(0.5)
				still = still + 1 if s.global_position.distance_to(last) < 0.25 else 0
				last = s.global_position
				if still >= 4:
					break
			var p := s.global_position
			var bow := p + s.forward() * s.half_len * 0.9
			print("GROUND ", spec.id, " draft=", spec.draft, " a=", a_deg, " day_mui=", snappedf(world.terrain_height(bow), 0.1), " day_giua=", snappedf(world.terrain_height(p), 0.1), " toc=", snappedf(s.speed, 0.1), " cach_tam=", int(Vector2(p.x - isl.position.x, p.z - isl.position.z).length()))  # no-tr
			s.sail_level = 0
			s.sail_target = 0


var _bad := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
	print("DOBO ", "OK   " if ok else "FAIL ", what)  # no-tr


## Đặt tàu (đã dừng, buồm hạ) cách một bãi của đảo Hoàng Hôn (hoặc GM_ISLE, kể cả điểm trên lục địa) chừng
## vài chục mét. false nếu không tìm được bãi.
func _park() -> bool:
	var isl: Island = null
	var id := OS.get_environment("GM_ISLE") if OS.get_environment("GM_ISLE") != "" else "hoang_hon"
	for i: Island in world.islands:
		if str(i.def["id"]) == id:
			isl = i
	var s: Ship = world.player_ship
	var land: Landing = world.landing
	for a in range(0, 360, 20):
		var out := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		var r := isl.radius * 1.6
		if bool(isl.def.get("main", false)):
			r = maxf(r, 600.0)
			# Hướng này đi ra vẫn là đất liền thì bỏ.
			if world.terrain_height(Vector3(isl.position.x, 0, isl.position.z) + out * r) > -2.0:
				continue
		while r > 10.0 and world.terrain_height(Vector3(isl.position.x, 0, isl.position.z) + out * r) < -0.35:
			r -= 2.0
		world._enter_sail()
		s.global_position = Vector3(isl.position.x, 0, isl.position.z) + out * (r + s.half_len + 22.0)
		s.rotation.y = atan2(out.x, out.z)
		s.speed = 0.0
		s.sail_level = 0
		s.sail_target = 0
		s.anchored = true
		await _wait(0.4)
		if not land.option().is_empty():
			return true
	return false


func _alive_party() -> Array:
	return world.landing.party.filter(func(f: Variant) -> bool: return is_instance_valid(f) and (f as Fighter).alive)


## Số chỗ trên đường người đi theo lọt vào vật cản.
func _inside(f: Fighter) -> bool:
	return world.landing.unblock(f.position).distance_to(f.position) > 0.12


func _walk(dir: Vector3, sec: float) -> Array:
	var ch: PlayerCharacter = world.character
	var clips := 0
	var far := 0.0
	var t := 0.0
	ch.cam_yaw = atan2(-dir.x, -dir.z)
	Input.action_press("move_fwd")
	while t < sec:
		await _wait(0.1)
		t += 0.1
		for f: Fighter in _alive_party():
			if _inside(f):
				clips += 1
			far = maxf(far, f.global_position.distance_to(ch.global_position))
	Input.action_release("move_fwd")
	return [clips, far]


func _flow() -> void:
	Game.add_gold(999999)
	var sid := OS.get_environment("GM_SHIP")
	if sid != "":
		world.shop_buy(sid)
	await _wait(0.5)
	var land: Landing = world.landing
	var ch: PlayerCharacter = world.character
	world.weather.call("set_state", "clear", true)
	world.daynight.call("set_hour", 11.0)
	var boat := int(Game.boats(world.player_ship.spec).count)
	_check(await _park(), "tìm được bãi để đổ bộ")  # no-tr
	if land.option().is_empty():
		return
	var s: Ship = world.player_ship
	s.speed = 9.0
	_check(land.option().is_empty(), "đang chạy nhanh thì chưa cho đổ bộ")  # no-tr
	s.speed = 4.0
	s.sail_target = 1
	s.sail_level = 1
	_check(not land.option().is_empty(), "chạy chậm, còn căng buồm vẫn đổ bộ được")  # no-tr
	s.speed = 0.0
	s.sail_target = 0
	s.sail_level = 0
	await _wait(0.3)
	var crew0: int = Game.crew.size()
	var aboard0: int = s.crew.size()
	var n := land.capacity()
	print("DOBO tàu=", s.spec.id, " xuồng=", boat, " lính đi cùng=", n, " quân số=", crew0)  # no-tr
	await world._shot("helm")
	world._interact()
	await _wait(0.3)
	_check(world.hud.modal == "dobo", "F ở bánh lái mở bảng chọn")  # no-tr
	await world._shot("menu")
	if OS.get_environment("GM_ISLE") == "ghenh_da":
		_check(land.fort_in_range(), "bảng chọn cảnh báo pháo đồn")  # no-tr
	land.enabled = world._testing == false or OS.get_environment("GM_SHOT") != ""
	land.choose(n)
	if land.state == "row_in":
		for i in 3:
			await world.get_tree().create_timer(1.2, true).timeout
			await world._shot("cheo_vao%d" % i)
		while land.state != "":
			await world.get_tree().create_timer(0.3, true).timeout
	await _wait(2.0)
	_check(world.mode == world.Mode.FOOT and ch.ship != s, "đã rời tàu")  # no-tr
	_check(_alive_party().size() == n, "đủ %d người đi theo (%d)" % [n, _alive_party().size()])  # no-tr
	_check(Game.crew.size() == crew0, "quân số không đổi khi lên bờ")  # no-tr
	world.on_crew_hired()
	_check(s.crew.size() == aboard0 - n, "không dựng trùng người đang ở trên bờ")  # no-tr
	if boat == 0:
		_check(land.boats.is_empty() and (ch.level == "swim" or ch.level == "dive"), "tàu nhỏ: nhảy xuống bơi (%s)" % ch.level)  # no-tr
		await world._shot("boi")
		var dir: Vector3 = land.option().get("dir", Vector3.ZERO)
		dir = (land._cache.land as Vector3) - ch.global_position if dir == Vector3.ZERO else dir
		dir.y = 0.0
		var r := await _walk(dir.normalized(), 14.0)
		await _wait(3.0)
		_check(ch.level != "swim", "người chơi bơi tới được bờ (%s)" % ch.level)  # no-tr
		var dry := _alive_party().filter(func(f: Fighter) -> bool: return world.terrain_height(f.position) > -1.3).size()
		_check(dry == n, "anh em bơi theo vào tới bờ (%d/%d)" % [dry, n])  # no-tr
		print("DOBO bơi: lọt vật=", r[0], " xa nhất=", snappedf(r[1], 0.1))  # no-tr
	else:
		_check(land.boats.size() >= 1, "có xuồng đậu ở bãi (%d)" % land.boats.size())  # no-tr
		var bdir: Vector3 = land.boats[0].dir
		await world._shot("bai")
		var r2 := await _walk(bdir, 5.0)
		await _wait(2.0)
		_check(int(r2[0]) == 0, "anh em đi theo không lọt vào vật (%d lần)" % r2[0])  # no-tr
		var near := _alive_party().filter(func(f: Fighter) -> bool: return f.global_position.distance_to(ch.global_position) < 14.0).size()
		_check(near == n, "anh em theo kịp (%d/%d, xa nhất lúc đi %.1f m)" % [near, n, r2[1]])  # no-tr
		for f: Fighter in _alive_party():
			if f.global_position.distance_to(ch.global_position) >= 14.0:
				var k: int = world.landing.party.find(f)
				print("DOBO lạc: #", k, " pos=", f.position, " ch=", ch.global_position, " boat=", land.boats[0].at, " land=", land.boats[0].dir, " trail_s=", f.get_meta("trail_s", -1.0), " tail=", land._dist[-1], " n=", land._trail.size(), " state=", f.state)  # no-tr
		await world._shot("theo")
	# Đánh nhau trên bờ.
	var fwd := Vector3(sin(ch.yaw), 0, cos(ch.yaw))
	var foes: Array = []
	for i in 3:
		var at := land.unblock(ch.global_position + fwd * 7.0 + fwd.cross(Vector3.UP) * (i - 1) * 1.6)
		var e := Fighter.spawn(world, world, Vector3(at.x, world.terrain_height(at), at.z), "enemy", "pirate")
		e.hp = 60.0
		e.max_hp = 60.0
		e.has_pistol = false
		foes.append(e)
	ch.hp = ch.max_hp
	for e2: Fighter in foes:
		e2.alert(ch, false)
	var fought := 0
	for k in 80:
		await _wait(0.25)
		ch.hp = ch.max_hp
		fought = maxi(fought, _alive_party().filter(func(f: Fighter) -> bool: return f.state == "combat").size())
		if k == 8:
			await world._shot("danh")
		if foes.all(func(e: Variant) -> bool: return not is_instance_valid(e) or not (e as Fighter).alive):
			break
	if n > 0:
		_check(fought > 0, "lính cùng đánh (%d người)" % fought)  # no-tr
		_check(foes.all(func(e: Variant) -> bool: return not is_instance_valid(e) or not (e as Fighter).alive), "hạ được địch")  # no-tr
		# Một người tử trận: trừ khỏi quân số thật.
		var dead: Fighter = _alive_party()[0]
		var did := dead.crew_id
		var before: int = Game.crew.size()
		dead.hurt(9999.0, null, "melee")
		await _wait(0.5)
		_check(Game.crew.size() == before - 1 and not Game.crew.any(func(r3: Dictionary) -> bool: return int(r3.id) == did), "chết thì trừ khỏi quân số")  # no-tr
	for e3: Variant in foes:
		if is_instance_valid(e3):
			world.combatants.erase(e3)
			(e3 as Node).queue_free()
	await _wait(1.0)
	var left: int = Game.crew.size()
	if boat > 0:
		var b: Dictionary = land.boats[0]
		var side: Vector3 = (b.dir as Vector3).cross(Vector3.UP)
		var at2: Vector3 = (b.at as Vector3) + side * 1.9 + (b.dir as Vector3) * 1.0
		at2.y = maxf(world.terrain_height(at2), -0.5) + 0.3
		ch.place(at2, ch.cam_yaw)
		await _wait(0.8)
		_check(str(world._foot_opt.get("type", "")) == "dobo_back", "lại gần xuồng thì có [F] chèo về (%s)" % world._foot_opt.get("type", ""))  # no-tr
		await world._shot("canh_xuong")
		world._interact()
		if land.state == "row_out":
			await world.get_tree().create_timer(2.0, true).timeout
			await world._shot("cheo_ve")
			while land.state != "":
				await world.get_tree().create_timer(0.3, true).timeout
	else:
		world._enter_deck(ShipLayout.gangway(s.prof, 1.0) - Vector3(0.8, 0, 0))
	await _wait(1.0)
	_check(ch.ship == s and not land.ashore and land.party.is_empty() and land.boats.is_empty(), "về tới tàu")  # no-tr
	var alive := s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).alive and (c as Fighter).crew_id >= 0).size()
	_check(Game.crew.size() == left and alive == mini(left, s.get_meta("stations", []).size()), "người còn sống về đủ (%d/%d)" % [alive, left])  # no-tr
	if boat > 0:
		_check((s.visual.get_node("DeckBoat0") as Node3D).visible, "xuồng trở lại giá trên boong")  # no-tr
		# Đứng cạnh xuồng trên boong khi tàu đang đứng gần bờ: có lựa chọn đổ bộ.
		var at3: Vector2 = ShipBuilder.BOAT_SPOTS[str(s.spec.id)][0]
		var half: float = 1.22 * (Game.boats(s.spec).scale as Vector3).x
		var lp := Vector3(at3.x - half - 0.5, float(s.prof.F), at3.y)
		ch.enter_ship(s, lp, "deck", 0.0)
		await _wait(0.6)
		_check(str(world._foot_opt.get("type", "")) == "dobo", "cạnh xuồng trên boong có [F] đổ bộ (%s)" % world._foot_opt.get("type", ""))  # no-tr
		await world._shot("canh_boong")
	print("DOBO xong, lỗi=", _bad)  # no-tr


## Đo: tàu đứng cách mép nước d mét (nhiều hướng, nhiều đảo) thì có nút đổ bộ không.
func _reach_probe() -> void:
	var s: Ship = world.player_ship
	var land: Landing = world.landing
	var tot := {}
	var yes := {}
	for isl: Island in world.islands:
		if bool(isl.def.get("main", false)) or str(isl.def.get("kind", "")) == "reef":
			continue
		for a in range(0, 360, 30):
			var out := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
			var r := isl.radius * 1.8
			var c := Vector3(isl.position.x, 0, isl.position.z)
			while r > 10.0 and world.terrain_height(c + out * r) < -0.35:
				r -= 2.0
			for d: int in [15, 40, 80, 140, 200, 250]:
				world._enter_sail()
				s.global_position = c + out * (r + s.half_len + d)
				s.rotation.y = atan2(out.x, out.z)
				s.speed = 0.0
				s.sail_level = 0
				s.sail_target = 0
				land._cache_at = Vector3.INF
				if isl.has_port and s.global_position.distance_to(isl.mooring.origin) < 90.0:
					continue
				tot[d] = int(tot.get(d, 0)) + 1
				if not land.option().is_empty():
					yes[d] = int(yes.get(d, 0)) + 1
	for d2: int in tot:
		print("REACH d=", d2, " ", yes.get(d2, 0), "/", tot[d2])  # no-tr


func _land(count: int, shots := "") -> bool:
	var land: Landing = world.landing
	_check(await _park(), "tìm được bãi")  # no-tr
	if land.option().is_empty():
		return false
	land.enabled = OS.get_environment("GM_SHOT") != ""
	land.go(land.option(), count)
	if land.state == "row_in":
		if shots != "":
			for i in 3:
				await world.get_tree().create_timer(1.3, true).timeout
				await world._shot("%s%d" % [shots, i])
				if i == 1:
					await _boat_close(shots)
		while land.state != "":
			await world.get_tree().create_timer(0.3, true).timeout
	await _wait(1.5)
	return true


## Soi gần từng xuồng đang chèo: nhìn ngang hơi từ trên (ngồi đúng ván, chèo không xuyên).
func _boat_close(name: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 45.0
	world.add_child(cam)
	var old := world.get_viewport().get_camera_3d()
	for i in (world.landing._rows as Array).size():
		var n: Node3D = world.landing._rows[i].node
		var c := n.global_position + Vector3(0, 0.6, 0)
		cam.current = true
		cam.global_position = c + n.global_basis.x * 6.5 + Vector3(0, 2.6, 0)
		cam.look_at(c)
		await world._shot("%s_hong%d" % [name, i])
		cam.global_position = c + Vector3(0, 8.0, 0) + n.global_basis.z * 0.2
		cam.look_at(c, -n.global_basis.z)
		await world._shot("%s_tren%d" % [name, i])
	old.current = true
	cam.queue_free()


## GM_PART=rows: bảng chọn số người, một mình tự chèo (vào + về), đủ người thì chia hai xuồng.
func _rows_part() -> void:
	var land: Landing = world.landing
	_check(await _park(), "tìm được bãi")  # no-tr
	var cap := land.capacity()
	world._interact()
	await _wait(0.3)
	_check(world.hud.modal == "dobo" and land.pick == cap, "bảng mở, mặc định %d người" % cap)  # no-tr
	land.set_pick(3)
	_check(land.boats_for(3) == 1, "3 người: một xuồng")  # no-tr
	await world._shot("menu")
	var two: bool = int(Game.boats(world.player_ship.spec).count) == 2
	if two:
		_check(land.boats_for(6) == 1 and land.boats_for(7) == 2, "người thứ 8 (tính cả mình) thì hạ xuồng thứ hai")  # no-tr
	land.choose(-1)
	await _wait(0.2)
	if not await _land(0, "mot_minh"):
		return
	_check(land.party.is_empty() and land.boats.size() == 1, "một mình: một xuồng, không ai theo")  # no-tr
	land.row_back()
	if land.state == "row_out":
		await world.get_tree().create_timer(2.2, true).timeout
		await world._shot("mot_minh_ve")
		while land.state != "":
			await world.get_tree().create_timer(0.3, true).timeout
	await _wait(1.0)
	_check(not land.ashore, "chèo một mình về tới tàu")  # no-tr
	var n := land.capacity()
	if not await _land(n, "dong"):
		return
	_check(land.boats.size() == land.boats_for(n), "đi %d người: %d xuồng" % [n, land.boats.size()])  # no-tr
	await world._shot("dong_bai")


func _spread(men: Array, c: Vector3) -> float:
	var far := 0.0
	for f: Fighter in men:
		far = maxf(far, Vector2(f.position.x - c.x, f.position.z - c.z).length())
	return far


## Chờ lệnh chạy, đếm số lần có người lọt vào vật.
func _run_order(sec: float) -> int:
	var clips := 0
	var t := 0.0
	while t < sec:
		await _wait(0.2)
		t += 0.2
		for f: Fighter in _alive_party():
			if _inside(f):
				clips += 1
	return clips


func _top_shot(name: String, c: Vector3) -> void:
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = c + Vector3(9, 11, 9)
	cam.look_at(c)
	var old := world.get_viewport().get_camera_3d()
	cam.current = true
	await world._shot(name)
	old.current = true
	cam.queue_free()


## GM_PART=orders: từng lệnh trên bờ.
func _orders_part() -> void:
	var land: Landing = world.landing
	var ch: PlayerCharacter = world.character
	if not await _land(land.capacity()):
		return
	for e: Variant in world.combatants.duplicate():
		if is_instance_valid(e) and e is Fighter and (e as Fighter).team == "enemy":
			world.combatants.erase(e)
			(e as Node).queue_free()
	var inland: Vector3 = land._cache.dir if land.boats.is_empty() else land.boats[0].dir
	if land.boats.is_empty():
		# Bơi vào bờ trước đã.
		await _walk(inland, 14.0)
		await _wait(4.0)
	await _walk(inland, 3.0)
	await _wait(2.0)
	var ord: CrewOrders = land.orders
	var n := _alive_party().size()
	# Bảng lệnh (bấm Y) và chế độ ngắm.
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_Y
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.4)
	_check(ord.is_open(), "Y mở bảng lệnh")  # no-tr
	await world._shot("bang_lenh")
	ord.give("attack")
	ch.cam_pitch = -0.45
	await _wait(0.8)
	_check(ord.aiming, "chọn tấn công thì ngắm chỗ (được=%s)" % ord.aim_ok)  # no-tr
	await world._shot("ngam")
	ord._cancel()
	# Đứng yên.
	ord.give("hold")
	var posts: Array = _alive_party().map(func(f: Fighter) -> Vector3: return f.position)
	var clips := await _walk(inland, 4.0)
	var moved := 0.0
	for i in n:
		moved = maxf(moved, (_alive_party()[i] as Fighter).position.distance_to(posts[i]))
	_check(moved < 1.0, "đứng yên khi mình đi tiếp (xê dịch %.2f m)" % moved)  # no-tr
	# Đi theo lại.
	ord.give("follow")
	var c1 := await _run_order(8.0)
	_check(_spread(_alive_party(), ch.global_position) < 14.0, "đi theo lại (xa nhất %.1f)" % _spread(_alive_party(), ch.global_position))  # no-tr
	# Tấn công khu vực.
	var at := Vector3.INF
	for d: float in [14.0, 11.0, 8.0]:
		for deg: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
			var q := ch.global_position + inland.rotated(Vector3.UP, deg_to_rad(deg)) * d
			q.y = world.terrain_height(q)
			if at == Vector3.INF and q.y > 0.2 and ord.clear_path(ch.global_position, q):
				at = q
	_check(at != Vector3.INF, "có chỗ để chỉ định")  # no-tr
	var foes: Array = []
	for i in 2:
		var p := land.unblock(at + Vector3(i * 1.6 - 0.8, 0, 0.5))
		var e := Fighter.spawn(world, world, Vector3(p.x, world.terrain_height(p), p.z), "enemy", "pirate")
		e.hp = 60.0
		e.has_pistol = false
		foes.append(e)
	ord.attack_at(at)
	await _wait(1.0)
	await world._shot("tan_cong")
	var dead := func() -> bool: return foes.all(func(e: Variant) -> bool: return not is_instance_valid(e) or not (e as Fighter).alive)
	for k in 100:
		ch.hp = ch.max_hp
		await _wait(0.3)
		if dead.call():
			break
	_check(dead.call(), "xông vào hạ địch ở chỗ chỉ định")  # no-tr
	await _wait(5.0)
	var men := _alive_party()
	_check(_spread(men, at) < 7.0, "giữ chỗ vừa đánh (xa nhất %.1f m)" % _spread(men, at))  # no-tr
	await _top_shot("tan_cong_tren", at)
	# Tản ra.
	var from := ch.global_position
	var before := _spread(men, from)
	ord.give("scatter")
	await _wait(1.0)
	await world._shot("tan_ra")
	var c2 := await _run_order(6.0)
	men = _alive_party()
	var mean := 0.0
	for f: Fighter in men:
		mean += f.position.distance_to(from) / men.size()
	_check(mean > 8.0, "tản ra xa (trung bình %.1f m)" % mean)  # no-tr
	await _top_shot("tan_ra_tren", from)
	# Về xuồng (tàu không xuồng: lệnh này là bơi về tàu, GM_SCENE=lenh GM_PART=boi kiểm riêng).
	var c3 := 0
	if not land.boats.is_empty():
		ord.give("boat")
		c3 = await _run_order(16.0)
		if _alive_party().size() < n:
			print("DOBO thiếu người: ashore=", land.ashore, " party=", land.party.size(), " alive=", _alive_party().size(), " mode=", world.mode, " ship=", ch.ship != null, " lvl=", ch.level, " chhp=", ch.hp, " crew=", Game.crew.size(), " hp=", land.party.map(func(f: Variant) -> float: return f.hp if is_instance_valid(f) else -1.0))  # no-tr
		men = _alive_party()
		var goal_at: Vector3 = ord.boat_spot(0)
		var at_boat := men.filter(func(f: Fighter) -> bool: return f.position.distance_to(goal_at) < 11.0).size()
		_check(at_boat == men.size(), "về tới xuồng (%d/%d)" % [at_boat, men.size()])  # no-tr
		await _top_shot("ve_xuong", goal_at)
	# Bảo vệ.
	ord.give("guard")
	var c4 := await _run_order(14.0)
	men = _alive_party()
	_check(_spread(men, ch.global_position) < 5.0, "đứng vòng quanh thuyền trưởng (xa nhất %.1f m)" % _spread(men, ch.global_position))  # no-tr
	for f: Fighter in men:
		if f.position.distance_to(ch.global_position) >= 5.0:
			print("DOBO xa: ", f.position, " ch=", ch.global_position, " spot=", ord.guard_spot(land.party.find(f), land.party.size()), " trail_s=", f.get_meta("trail_s", -1.0), " dài=", land._dist[-1])  # no-tr
	await _top_shot("bao_ve", ch.global_position)
	await world._shot("bao_ve_sau")
	var gap := 9.0
	for a: Fighter in men:
		for b: Fighter in men:
			if a != b:
				gap = minf(gap, a.position.distance_to(b.position))
	_check(gap > 0.45, "không ai chồng lên ai (gần nhất %.2f m)" % gap)  # no-tr
	print("DOBO lọt vật: theo=", c1, " tản=", c2, " về=", c3, " vệ=", c4)  # no-tr
	_check(c1 + c2 + c3 + c4 == 0, "đi theo lệnh không lọt vào vật")  # no-tr


func _run() -> void:
	world._general_t = 1e9
	world._spawn_t = 1e9
	world._test_ship()
	await _wait(0.5)
	for e: Variant in world.enemies.duplicate():
		(e as Node).queue_free()
	world.enemies.clear()
	if OS.get_environment("GM_PART") == "ground":
		await _ground_probe()
	elif OS.get_environment("GM_PART") == "reach":
		await _reach_probe()
	elif OS.get_environment("GM_PART") in ["rows", "orders"]:
		if OS.get_environment("GM_SHIP") != "":
			Game.add_gold(999999)
			world.shop_buy(OS.get_environment("GM_SHIP"))
			await _wait(0.5)
		else:
			Game.add_gold(999999)
		world.weather.call("set_state", "clear", true)
		world.daynight.call("set_hour", 11.0)
		if OS.get_environment("GM_PART") == "rows":
			await _rows_part()
		else:
			await _orders_part()
		print("DOBO xong, lỗi=", _bad)  # no-tr
	elif OS.get_environment("GM_PART") == "look":
		await _look()
	else:
		await _flow()
	world.get_tree().quit()
