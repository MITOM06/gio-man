extends RefCounted
## Kịch bản GM_SCENE=crowding (U2): người không đi xuyên qua nhau. In "CROWDING OK" hoặc "CROWDING FAIL [...]".

const NEAR := 0.45        # gần hơn chừng này là lấn vào nhau

var world: Node
var bad: Array = []
var made: Array = []


static func run(w: Node) -> void:
	var t = new()
	t.world = w
	await t._run()


func _ok(c: bool, what: String, info: Variant = "") -> void:
	print("CROWDING ", what, " = ", c, " ", info)
	if not c:
		bad.append(what)


func _wait(sec: float) -> void:
	await world.get_tree().create_timer(sec).timeout


func _guard(at: Vector3, to: Variant = null, ship: Ship = null) -> Fighter:
	var parent: Node3D = world if ship == null else ship.visual
	var f := Fighter.spawn(world, parent, at, "enemy" if ship == null else "crew", "pirate" if ship == null else "sailor", ship)
	f.rotation.y = 0.0
	f.job = "sit" if to == null else "patrol"
	if to != null:
		f.points = [to]
		f._wait = 0.0
	made.append(f)
	return f


func _clear() -> void:
	for f: Fighter in made:
		(world.combatants as Array).erase(f)
		f.queue_free()
	made = []


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Theo dõi khoảng cách giữa hai người trong sec giây, trả về lúc gần nhất.
func _closest(a: Callable, b: Callable, sec: float) -> float:
	var best := 1e9
	var t := 0.0
	while t < sec:
		await world.get_tree().physics_frame
		t += world.get_physics_process_delta_time()
		var pa: Vector3 = a.call()
		var pb: Vector3 = b.call()
		if absf(pa.y - pb.y) < 1.2:
			best = minf(best, _flat(pa, pb))
	return best


func _at(n: Node3D) -> Callable:
	return func() -> Vector3: return n.position


func _run() -> void:
	await _land()
	await _town()
	await _deck()
	print("CROWDING ", "OK" if bad.is_empty() else "FAIL " + str(bad))


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, world.terrain_height(p), p.z)


func _land() -> void:
	await world._test_land_wild()
	world._clear_island_fighters()
	var ch: PlayerCharacter = world.character
	var base: Vector3 = _ground(ch.global_position)
	ch.place(_ground(base + Vector3(0, 0, 25)) + Vector3(0, 0.2, 0), 0.0)
	ch.crouching = true
	# Đi thẳng xuyên qua chỗ người đang đứng / ngồi.
	var goal := _ground(base + Vector3(6, 0, 0))
	var mover := _guard(base, goal)
	var still := _guard(_ground(base + Vector3(3, 0, 0)))
	var p0 := still.position
	var d := await _closest(_at(mover), _at(still), 8.0)
	_ok(d >= NEAR, "dat_di_vong", snappedf(d, 0.01))
	_ok(_flat(mover.position, goal) < 0.8, "dat_toi_noi", snappedf(_flat(mover.position, goal), 0.01))
	_ok(_flat(still.position, p0) < 0.05, "dat_nguoi_ngoi_khong_bi_xo", snappedf(_flat(still.position, p0), 0.02))
	_clear()
	# Hai người đi đối đầu.
	var a := _guard(base, goal)
	var b := _guard(goal, base)
	d = await _closest(_at(a), _at(b), 8.0)
	_ok(d >= NEAR, "dat_doi_dau", snappedf(d, 0.01))
	_ok(_flat(a.position, goal) < 0.8 and _flat(b.position, base) < 0.8, "dat_doi_dau_qua_duoc")
	_clear()
	# Người chơi đi vào người đang đứng.
	ch.crouching = false
	var wall := _guard(_ground(base + Vector3(3, 0, 0)))
	wall.set_physics_process(false)
	ch.place(base + Vector3(0, 0.1, 0), PI * 0.5)
	await _wait(0.5)
	ch.cam_yaw = -PI * 0.5
	var y0 := ch.global_position
	Input.action_press("move_fwd")
	d = await _closest(func() -> Vector3: return ch.global_position, _at(wall), 2.0)
	Input.action_release("move_fwd")
	_ok(d >= NEAR, "choi_khong_xuyen", snappedf(d, 0.01))
	_ok(ch.global_position.x > wall.position.x + 0.5, "choi_lach_qua", snappedf(ch.global_position.x - y0.x, 0.1))
	_clear()
	# Người đi tới người chơi đang đứng yên: người đi phải tránh, người chơi không bị xô.
	# Bước trước có thể đã đi quá mép nước (nổi thì bị sóng đẩy): về lại chỗ khô rồi mới đứng yên.
	ch.place(base + Vector3(0, 0.1, 0), PI * 0.5)
	await _wait(0.5)
	var here := ch.global_position
	var w := _guard(_ground(here + Vector3(-3, 0, 0)), _ground(here + Vector3(3, 0, 0)))
	w.team = "surrendered"   # khỏi đánh người chơi
	d = await _closest(func() -> Vector3: return ch.global_position, _at(w), 6.0)
	_ok(d >= NEAR, "nguoi_ne_nguoi_choi", snappedf(d, 0.01))
	_ok(_flat(ch.global_position, here) < 0.15, "choi_dung_yen", snappedf(_flat(ch.global_position, here), 0.01))
	_clear()


func _town() -> void:
	var isl: Island = world.islands[0]
	var cr: Crowd = null
	for c: Crowd in world.crowds:
		if c.isl == isl:
			cr = c
	world.character.place(isl.pier_end + Vector3(0, 1.0, 0), 0.0)
	await _wait(1.5)
	var talker: Node3D = null
	var walker: Node3D = null
	for c in cr.people:
		if c.kind == "talker" and talker == null:
			talker = c
		if c.kind == "walker" and walker == null:
			walker = c
	world.character.place(talker.global_position + Vector3(8, 0.3, 0), 0.0)
	walker.global_position = talker.global_position + Vector3(0.05, 0, 0.02)
	walker.wait = 30.0
	await _wait(1.0)
	var d := _flat(walker.global_position, talker.global_position)
	_ok(d >= NEAR, "dan_khong_chong_nhau", snappedf(d, 0.01))
	_ok(_flat(talker.global_position, talker.spot) < 0.05, "dan_dung_cho")
	# Dân trên đảo (npc.gd) là vật cản với người khác.
	var npc: Node3D = null
	for n: Node3D in isl.npcs:
		if not (n is Crowd.Citizen) and str(n.role) != "villager":
			npc = n
			break
	world.character.place(npc.global_position + Vector3(8, 0.3, 0), 0.0)
	await _wait(0.5)
	var np0 := npc.global_position
	walker.global_position = npc.global_position + Vector3(0.05, 0, 0.02)
	walker.wait = 30.0
	await _wait(1.0)
	d = _flat(walker.global_position, npc.global_position)
	_ok(d >= NEAR and _flat(npc.global_position, np0) < 0.05, "npc_khong_bi_xuyen", snappedf(d, 0.01))


func _deck() -> void:
	var s: Ship = world.player_ship
	s.global_position = Vector3(600, 0, -300)
	s.anchored = true
	s.speed = 0.0
	world._enter_deck(Vector3(0, 0, 0), 0.0)
	await _wait(0.8)
	for c_v in s.crew:
		if is_instance_valid(c_v):
			(world.combatants as Array).erase(c_v)
			(c_v as Node).queue_free()
	s.crew = []
	var p: Dictionary = s.prof
	var ob_h: Array = s.built.get("obstacles_hold", [])
	# Một đoạn boong trống dài 4 m để đi thẳng.
	var from := Vector3.INF
	var to := Vector3.INF
	for x: float in [1.4, -1.4, 1.8, -1.8, 1.0, -1.0, 0.0]:
		for k in range(2, 18):
			var z := ShipLayout.z_of(p, k * 0.05)
			var clear := true
			for i in 17:
				var q := Vector3(x, ShipLayout.floor_y(p, x, z + i * 0.25), z + i * 0.25)
				if not Crew._standable(p, s.obstacles, ob_h, q) or ShipLayout.in_hole(p, x, q.z):
					clear = false
					break
			if clear:
				from = Vector3(x, ShipLayout.floor_y(p, x, z), z)
				to = Vector3(x, ShipLayout.floor_y(p, x, z + 4.0), z + 4.0)
				break
		if from != Vector3.INF:
			break
	var mid := from.lerp(to, 0.5)
	mid.y = ShipLayout.floor_y(p, mid.x, mid.z)
	var ch: PlayerCharacter = world.character
	# Đỗ người chơi chỗ khác.
	var aside := Vector3(-from.x if absf(from.x) > 0.5 else 1.6, 0, to.z + 1.0)
	aside.y = ShipLayout.floor_y(p, aside.x, aside.z)
	ch.local = aside
	ch.position = aside
	var mover := _guard(from, to, s)
	var still := _guard(mid, null, s)
	var p0 := still.position
	var d := await _closest(_at(mover), _at(still), 8.0)
	_ok(d >= NEAR, "boong_di_vong", snappedf(d, 0.01))
	_ok(_flat(mover.position, to) < 0.8, "boong_toi_noi", snappedf(_flat(mover.position, to), 0.01))
	_ok(_flat(still.position, p0) < 0.05, "boong_nguoi_ngoi_khong_bi_xo", snappedf(_flat(still.position, p0), 0.02))
	_clear()
	# Người chơi đi vào người đang đứng trên boong.
	var post := _guard(mid, null, s)
	post.set_physics_process(false)
	ch.local = from
	ch.position = from
	# Trên tàu, camera và hướng đi tính trong toạ độ tàu: PI = đi về +z.
	ch.cam_yaw = PI
	await _wait(0.3)
	var inside := true
	Input.action_press("move_fwd")
	d = 1e9
	for i in 90:
		await world.get_tree().physics_frame
		d = minf(d, _flat(ch.local, post.position))
		if absf(ch.local.x) > ShipLayout.deck_half_width(p, ch.local.z):
			inside = false
	Input.action_release("move_fwd")
	_ok(d >= NEAR, "boong_choi_khong_xuyen", snappedf(d, 0.01))
	_ok(ch.local.z > mid.z + 0.4 and inside, "boong_choi_lach_qua", snappedf(ch.local.z - from.z, 0.1))
	_clear()
	# Hai người đi ngược chiều trên cầu thang hẹp.
	ch.local = aside
	ch.position = aside
	var st: Dictionary = ShipLayout.stairs(p)[0]
	var dh := signf(float(st.z_bot) - float(st.z_top))
	var hx: float = (float(st.x0) + float(st.x1)) * 0.5
	var top := Vector3(hx, 0, float(st.z_top) - 0.6 * dh)
	top.y = ShipLayout.floor_y(p, hx, top.z)
	var bot := Vector3(hx, ShipLayout.level_y(p, 1), float(st.z_bot) + 0.7 * dh)
	var down := _guard(top, bot, s)
	var up := _guard(bot, top, s)
	d = await _closest(_at(down), _at(up), 12.0)
	_ok(ShipLayout.deck_of(p, down.position) == 1 and ShipLayout.deck_of(p, up.position) == 0 and _flat(down.position, bot) < 0.9 and _flat(up.position, top) < 0.9,
		"thang_khong_ket", [down.position.snapped(Vector3.ONE * 0.1), up.position.snapped(Vector3.ONE * 0.1), snappedf(d, 0.01)])
	_clear()
