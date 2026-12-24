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
	for spec: Dictionary in Game.SHIPS:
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
	for spec: Dictionary in Game.SHIPS:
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
	s.sail_target = 1
	s.sail_level = 1
	_check(land.option().is_empty(), "còn căng buồm thì chưa cho đổ bộ")  # no-tr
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
	elif OS.get_environment("GM_PART") == "look":
		await _look()
	else:
		await _flow()
	world.get_tree().quit()
