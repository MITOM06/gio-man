extends RefCounted
## GM_SCENE=frost (scripts/frost.gd): đi bộ thật bằng phím vào ba tàu kẹt băng và hai đền tuyết, leo thang,
## xuống hầm, giải đố, nhặt đồ, đi xuyên vách phải bị chặn, lưu / đọc lại. GM_FROST_PART = id để chạy riêng.

static var w: Node
static var fr: Frost
static var ch: PlayerCharacter
static var hud: Node
static var id := ""
static var bad := 0


static func run(world: Node) -> void:
	w = world
	fr = w.get("frost")
	ch = w.get("character")
	hud = w.get("hud")
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("daynight") as Node).call("set_hour", 11.0)
	(w.get("weather") as Node).call("set_state", "clear", true)
	Game.frost = {}
	Game.map_spot = {}
	Game.map_pieces = 0
	bad = 0
	print("FROST places=", Frost.places.size(), "/", Frost.IDS.size())
	_check(Frost.places.size() == Frost.IDS.size(), "đủ chỗ")   # no-tr
	var only := OS.get_environment("GM_FROST_PART")
	var g_all := Game.gold
	for sid: String in Frost.IDS:
		if only != "" and not sid in only.split(","):
			continue
		id = sid
		await _go()
		if not fr.is_live(id):
			_check(false, id + " không dựng được")   # no-tr
			continue
		_check(Frost.fhas(id, "seen"), id + " seen")
		if OS.get_environment("GM_JAM") != "":
			await _jam_stress()
			continue
		match id:
			"tau_bach_nhan":
				await _t_tau_bach_nhan()
			"tau_gau_bien":
				await _t_tau_gau_bien()
			"tau_kim_quy":
				await _t_tau_kim_quy()
			"den_suong":
				await _t_den_suong()
			"den_gio":
				await _t_den_gio()
		_check(Frost.complete(id), id + " khám phá hết " + str(Frost.fflags(id)))   # no-tr
		print("FROST ", id, " flags=", Frost.fflags(id), " gold+", Game.gold - g_all)
	if only == "":
		_check(Frost.fhas("_all", "done"), "thưởng khám phá hết")   # no-tr
		_t_esc_keeps_reward()
	# Hải đồ
	if OS.get_environment("GM_SHOT") != "":
		hud.call("toggle_map")
		await _wait(0.6)
		await w.call("_shot", "map")
		hud.call("close_modal")
	# Bán đồ khi cập cảng
	var g1 := Game.gold
	w.call("_enter_sail")
	w.call("_do_land", {"type": "port", "island": (w.get("islands") as Array)[0]})
	await _wait(1.0)
	var sold := 0
	for s2: String in Frost.IDS:
		if Frost.fhas(s2, "sold"):
			sold += 1
	print("FROST sold=", sold, " gold+", Game.gold - g1)
	_check(sold > 0 and Game.gold > g1, "bán đồ")   # no-tr
	# Lưu / đọc lại qua JSON như file save; save cũ không có khoá "frost".
	var before := JSON.stringify(Game.frost)
	var back := Frost.clean_save(JSON.parse_string(before))
	_check(JSON.stringify(back) == before, "lưu / đọc lại")   # no-tr
	var old: Dictionary = JSON.parse_string("{\"gold\": 5}")
	_check(Frost.clean_save(old.get("frost", {})).is_empty(), "save cũ")   # no-tr
	# Đi xa thì huỷ, quay lại thì dựng đúng trạng thái đã lưu (cửa mở sẵn, rương không còn).
	(w.get("player_ship") as Ship).global_position = Vector3(0, 0, 0)
	w.call("_enter_sail")
	await _wait(1.5)
	_check(fr._live.is_empty(), "đi xa huỷ hình")   # no-tr
	for sid2: String in Frost.IDS:
		if only != "" and not sid2 in only.split(","):
			continue
		id = sid2
		await _go()
		_check(fr.item_index(id, "chest") < 0 and fr.item_index(id, "dig") < 0, id + " rương đã mở không hiện lại")   # no-tr
		for dr: Dictionary in (fr._live[id]["doors"] as Array):
			_check((dr["shape"] as CollisionShape3D).disabled, id + " cửa đã mở sẵn")   # no-tr
	print("FROST build_ms_max=", snappedf(fr.build_ms_max, 0.1))
	print("FROST OK" if bad == 0 else "FROST FAIL bad=%d" % bad)  # no-tr
	w.get_tree().quit()


## Ghi chép là thứ cuối cùng của cả khu mà đóng ngang (Esc): cờ done và thưởng vẫn phải có.
static func _t_esc_keeps_reward() -> void:
	var sid := "tau_bach_nhan"
	var fl: Array = Frost.fflags(sid).duplicate()
	fl.erase("done")
	fl.erase("n1")
	Game.frost[sid] = fl
	Game.frost.erase("_all")
	var g := Game.gold
	fr.call("_read_note", sid, 1)
	_check(str(hud.get("modal")) == "dialogue", "ghi chép mở ra")   # no-tr
	hud.call("close_modal")
	_check(Frost.fhas(sid, "done") and Frost.fhas("_all", "done") and Game.gold == g + Frost.FROST_GOLD, "đóng ghi chép giữa chừng vẫn được thưởng")   # no-tr
	fr.call("_read_note", sid, 1)
	hud.call("close_modal")
	_check(Game.gold == g + Frost.FROST_GOLD, "không thưởng lặp")   # no-tr


static func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FROST SAI: ", what)  # no-tr


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(Frost.places[id]["yaw"])), Frost.places[id]["pos"])


static func _local() -> Vector3:
	return _xf().affine_inverse() * ch.global_position


static func _go() -> void:
	var sp: Vector3 = Frost.places[id]["pos"]
	var isl: Island = null
	for i: Island in w.get("islands"):
		if str(i.def["id"]) == str(Frost.places[id]["isl"]):
			isl = i
	var ship: Ship = w.get("player_ship")
	var south := Vector2(-isl.axis.x, -isl.axis.y) if isl.biome == "ice" else Vector2(0, 1)
	var sea := isl.position + Vector3(south.x, 0, south.y) * (isl.extent(south) + 90.0)
	ship.global_position = Vector3(sea.x, 0, sea.z)
	ship.anchored = true
	w.call("_enter_sail")
	await _wait(0.3)
	w.call("_do_land", {"type": "beach", "island": isl, "point": sp})
	var q := _xf() * Vector3(0, 0, 40.0)
	ch.place(Vector3(q.x, maxf(float(w.call("terrain_height", q)), 0.0) + 0.5, q.z), 0.0)
	var t := 0.0
	while not fr.is_live(id) and t < 6.0:
		await _wait(0.2)
		t += 0.2
	await _wait(1.0)


static func _put(local: Vector3, face: Vector3) -> void:
	var g := _xf() * local
	var d := _xf().basis * face
	ch.place(g + Vector3(0, 0.3, 0), atan2(-d.x, -d.z))


## Đi bằng phím qua lần lượt các điểm (cục bộ, chỉ xét x/z). Trả false nếu kẹt.
static func _walk(points: Array, expect := true, limit := 9.0) -> bool:
	var ok := true
	for p: Vector2 in points:
		var t := 0.0
		var here := _local()
		Input.action_press("move_fwd")
		while t < limit:
			here = _local()
			var d := Vector3(p.x - here.x, 0, p.y - here.z)
			if Vector2(d.x, d.z).length() < 0.35:
				break
			var dg := _xf().basis * d
			ch.cam_yaw = atan2(-dg.x, -dg.z)
			await w.get_tree().physics_frame
			t += 1.0 / 60.0
		Input.action_release("move_fwd")
		if t >= limit:
			ok = false
			if expect:
				var touching: Array = []
				for k in ch.get_slide_collision_count():
					var col := ch.get_slide_collision(k)
					touching.append("%s n=%s" % [(col.get_collider() as Node).name, str(col.get_normal().snapped(Vector3.ONE * 0.01))])
				print("FROST kẹt ", id, " tới ", p, " đang ở ", here.snapped(Vector3.ONE * 0.1), " level=", ch.level, " máu=", ch.hp, " chạm=", touching)  # no-tr
			break
	if expect:
		_check(ok, id + " đi " + str(points))   # no-tr
	await _wait(0.25)
	return ok


## Giữ phím leo tới khi rời thang (đu qua mép xong).
static func _climb(action: String, shot := "") -> void:
	await _wait(0.7)
	Input.action_press(action)
	await _wait(0.8)
	if shot != "" and OS.get_environment("GM_SHOT") != "":
		await w.call("_shot", shot)
	var t := 0.0
	while ch.level in ["climb", "mantle"] and t < 14.0:
		await _wait(0.1)
		t += 0.1
	Input.action_release(action)
	await _wait(0.4)


static func _press(t: String, i := 0, key := "i") -> bool:
	var idx := -1
	var items: Array = fr._live[id]["items"]
	for k in items.size():
		if str(items[k]["t"]) == t and int(items[k].get(key, 0)) == i:
			idx = k
	await _wait(0.2)
	var fo: Dictionary = w.get("_foot_opt")
	if idx < 0 or str(fo.get("type", "")) != "frost" or int(fo.get("idx", -1)) != idx:
		_check(false, "%s không thấy lời nhắc %s %d (%s) ở %s" % [id, t, i, fo.get("text", "-"), str(_local().snapped(Vector3.ONE * 0.1))])   # no-tr
		return false
	w.call("_interact")
	await _wait(0.3)
	for k2 in 5:
		if str(hud.get("modal")) == "dialogue":
			hud.call("advance_dialogue")
			await _wait(0.05)
	return true


## Chụp toàn cảnh bằng camera riêng.
static func _view(from: Vector3, to: Vector3, name: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.far = 3000.0
	cam.fov = 60.0
	cam.global_position = _xf() * from
	cam.look_at(_xf() * to)
	var old: Camera3D = w.get_viewport().get_camera_3d()
	cam.current = true
	await _wait(0.5)
	await w.call("_shot", name)
	var root: Node3D = fr._live[id]["root"]
	var on := await _draws()
	root.visible = false
	var off := await _draws()
	root.visible = true
	print("FROST vẽ ", id, ": lệnh vẽ ", on.x, " (không có cụm: ", off.x, "), tam giác ", on.y, " (", off.y, ")")  # no-tr
	old.current = true
	cam.queue_free()


static func _draws() -> Vector2i:
	for i in 6:
		await w.get_tree().process_frame
	await RenderingServer.frame_post_draw
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


static func _inside(name: String, face: Vector3, pitch := -0.2) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var d := _xf().basis * face
	ch.cam_yaw = atan2(-d.x, -d.z)
	ch.cam_pitch = pitch
	await _wait(0.8)
	await w.call("_shot", name)


static func _t_tau_bach_nhan() -> void:
	await _view(Vector3(42, 19, 40), Vector3(0, 10, 0), "ship_a")
	await _view(Vector3(-30, 13, -42), Vector3(0, 7, -12), "ship_a_stern")
	await _view(Vector3(19, 6, 17), Vector3(0, 4, 2), "ship_a_side")
	# Vách tàu: đi thẳng vào phải bị chặn, không bám leo lên tàu được.
	_put(Vector3(-11, 0, 9), Vector3(1, 0, 0))
	await _wait(0.5)
	await _walk([Vector2(0, 9)], false, 3.0)
	_check(_local().x < -Frost._hw(_local().z, 48.0, 6.0) - 0.3, "vách tàu chặn " + str(_local()))   # no-tr
	Input.action_press("move_fwd")
	Input.action_press("sprint")
	Input.action_press("jump")
	await _wait(0.8)
	Input.action_release("jump")
	Input.action_release("sprint")
	Input.action_release("move_fwd")
	await _wait(1.2)
	_check(ch.level == "land" and _local().y < 3.0, "không bám được mạn lên tàu: " + str(_local()) + ch.level)   # no-tr
	_put(Vector3(10.0, 0, 3.2), Vector3(-1, 0, 0))
	await _wait(0.5)
	await _walk([Vector2(7.1, 3.2)])
	await _press("up")
	await _climb("move_fwd", "ladder")
	_check(ch.level == "land" and _local().y > 4.2, "leo lên boong " + str(_local()) + ch.level)   # no-tr
	await _inside("deck_fore_a", Vector3(-0.35, 0, 1), -0.05)
	await _walk([Vector2(2.6, 3.0), Vector2(2.6, -9.6), Vector2(2.6, -12.6), Vector2(0, -12.6)])
	await _inside("deck_a", Vector3(0, 0, -1), 0.05)
	await _press("lock")
	_check(not Frost.fhas(id, "solved"), "cửa khoang khoá khi chưa có chìa")   # no-tr
	await _walk([Vector2(0, -16.0)], false, 2.5)
	_check(_local().z > -14.4, "cửa khoang chặn " + str(_local()))   # no-tr
	# Lên lầu lái rồi xuống
	await _walk([Vector2(-2.6, -9.0), Vector2(-4.6, -8.8), Vector2(-4.6, -15.0), Vector2(-2.0, -17.2)])
	_check(_local().y > 7.0, "lên lầu lái " + str(_local()))   # no-tr
	await _inside("quarter_a", Vector3(0.3, 0, 1), -0.2)
	await _walk([Vector2(-4.6, -15.0), Vector2(-4.6, -8.6), Vector2(-2.4, -10.4), Vector2(0, -10.6)])
	await _walk([Vector2(0, -1.5)])
	_check(_local().y < 0.4, "xuống hầm " + str(_local()))   # no-tr
	await _inside("hold_a", Vector3(-0.3, 0, 1), -0.1)
	await _walk([Vector2(-2.4, 0.0), Vector2(-2.2, 14.5), Vector2(-1.8, 15.2)])
	await _press("note", 0, "n")
	await _walk([Vector2(-2.4, 0.0), Vector2(-2.4, -16.6), Vector2(0.6, -17.0), Vector2(2.3, -19.4)])
	await _press("key")
	await _walk([Vector2(2.4, -15.0), Vector2(2.4, -1.5), Vector2(0, -1.2), Vector2(0, -12.4)])
	_check(_local().y > 4.2, "lên lại boong " + str(_local()))   # no-tr
	await _press("lock")
	await _wait(2.4)
	await _walk([Vector2(0, -16.2), Vector2(-1.6, -17.0)])
	await _inside("cabin_a", Vector3(0.25, 0, -1), -0.3)
	await _press("note", 1, "n")
	await _walk([Vector2(1.5, -17.2), Vector2(1.6, -20.6)])
	await _press("chest")
	# Leo xuống
	await _walk([Vector2(1.5, -17.2), Vector2(0, -16.2), Vector2(0, -12.6), Vector2(2.6, -10.0), Vector2(2.6, 2.5), Vector2(5.1, 3.2)])
	await _press("down")
	await _climb("move_back")
	_check(ch.level == "land" and _local().y < 0.6 and _local().x > 6.0, "leo xuống băng " + str(_local()) + ch.level)   # no-tr


static func _t_tau_gau_bien() -> void:
	await _view(Vector3(-25, 11, 17), Vector3(0, 3, 0), "ship_b")
	_put(Vector3(-9, 0, 1.0), Vector3(1, 0, 0))
	await _wait(0.5)
	await _walk([Vector2(-2.0, 1.0)])
	await _inside("hold_b", Vector3(0.3, 0, 1), -0.15)
	await _walk([Vector2(2.4, -0.5), Vector2(2.2, -5.0), Vector2(1.6, -8.4)])
	await _press("note", 0, "n")
	await _walk([Vector2(2.3, -3.0), Vector2(1.0, 3.0), Vector2(0, 4.6)])
	await _walk([Vector2(0, 8.0)], false, 2.0)
	_check(_local().z < 5.5, "tấm ván chặn " + str(_local()))   # no-tr
	await _press("plank")
	await _wait(2.4)
	await _walk([Vector2(0, 7.2)])
	await _inside("secret_b", Vector3(0, 0, 1), -0.35)
	await _press("chest")
	await _walk([Vector2(0, 4.0), Vector2(1.8, 0), Vector2(0, -1.6), Vector2(0, -8.0)])
	_check(_local().y > 2.9, "lên boong bằng cầu thang " + str(_local()))   # no-tr
	await _walk([Vector2(1.8, -8.0), Vector2(1.8, 2.0), Vector2(1.4, 3.4)])
	await _inside("deck_b", Vector3(0, 0, 1), -0.4)
	await _press("note", 1, "n")


static func _t_tau_kim_quy() -> void:
	await _view(Vector3(31, 14, 26), Vector3(0, 4, 4), "ship_c")
	_put(Vector3(12.5, 0, -4.0), Vector3(-1, 0, 0))
	await _wait(0.5)
	await _walk([Vector2(10.2, -4.0), Vector2(3.0, -4.0)])
	_check(_local().y > 1.7, "theo dốc tuyết lên boong " + str(_local()))   # no-tr
	await _walk([Vector2(0, -3.0), Vector2(-2.2, -9.0)])
	await _press("note", 0, "n")
	await _walk([Vector2(-2.0, 0), Vector2(1.6, 2.5), Vector2(1.6, 5.0), Vector2(0, 5.4)])
	await _press("up")
	await _climb("move_fwd", "climb_c")
	_check(ch.level == "land" and _local().y > 8.6, "lên đài quan sát " + str(_local()) + ch.level)   # no-tr
	await _walk([Vector2(0.65, 6.4)])
	await _press("note", 1, "n")
	await _inside("nest_c", Vector3(0.2, 0, 1), -0.45)
	await _walk([Vector2(0, 5.95)])
	await _press("down")
	await _climb("move_back")
	_check(ch.level == "land" and _local().y < 2.6, "xuống khỏi đài " + str(_local()) + ch.level)   # no-tr
	await _walk([Vector2(1.6, 5.0), Vector2(2.6, -4.0), Vector2(11.0, -4.0), Vector2(12.0, 22.0), Vector2(1.6, 28.4)])
	await _inside("dig_c", Vector3(-1, 0, 0), -0.4)
	await _press("dig")


static func _temple_in() -> void:
	var q := _xf() * Vector3(0, 0, 30.0)
	ch.place(Vector3(q.x, float(w.call("terrain_height", q)) + 0.4, q.z), float(Frost.places[id]["yaw"]))
	await _wait(1.0)
	await _walk([Vector2(0, float(fr._live[id].get("ramp_z", 15.0)) + 1.0)], true, 15.0)   # từ bờ lên chân dốc
	await _walk([Vector2(0, 7.2), Vector2(-4.0, 7.5)])
	await _press("note", 0, "n")
	await _walk([Vector2(0, 7.0), Vector2(0, 2.0)])


static func _t_den_suong() -> void:
	await _view(Vector3(17, 14, 30), Vector3(0, 5, -1), "temple_a")
	await _view(Vector3(6.5, 4.5, 22), Vector3(-0.5, 3.5, 5), "temple_a_gate")
	await _temple_in()
	await _walk([Vector2(3.4, 0.6)])
	await _press("brazier", 1)
	_check((fr._st(id)["seq"] as Array).is_empty(), "sai thứ tự thì tắt")   # no-tr
	await _walk([Vector2(0, -0.5)])
	await _walk([Vector2(0, -5.0)], false, 2.0)
	_check(_local().z > -3.3, "cửa trong chặn " + str(_local()))   # no-tr
	await _walk([Vector2(-3.4, 0.6)])
	await _press("brazier", 0)
	await _walk([Vector2(3.4, 0.6)])
	await _press("brazier", 1)
	await _walk([Vector2(-2.1, -1.2)])
	await _press("brazier", 2)
	await _inside("temple_a_in", Vector3(0, 0, -1), -0.15)
	await _wait(2.4)
	await _walk([Vector2(0, -1.5), Vector2(0, -4.4), Vector2(-0.6, -4.7)])
	await _inside("temple_a_chest", Vector3(0, 0, -1), -0.35)
	await _press("chest")
	await _walk([Vector2(0, -2.0), Vector2(0, 5.2), Vector2(10.0, 5.2), Vector2(10.0, -13.8), Vector2(3.0, -13.8)])
	await _press("extra")


static func _t_den_gio() -> void:
	await _view(Vector3(-17, 14, 30), Vector3(0, 5, -1), "temple_b")
	await _view(Vector3(-18, 9, -18), Vector3(0, 4, -2), "temple_b_back")
	await _view(Vector3(6.5, 3.6, 20), Vector3(-0.5, 3.0, 5), "temple_b_gate")
	await _temple_in()
	var stands := [Vector2(-2.7, 1.2), Vector2(2.7, 1.2), Vector2(-2.0, -1.4)]
	var turns := [2, 1, 3]
	var statues: Array[Node3D] = []
	for it: Dictionary in (fr._live[id]["items"] as Array):
		if str(it["t"]) == "statue":
			statues.append(it["node"])
	for i in 3:
		await _walk([stands[i]])
		if i == 0:
			# bấm F hai lần liền khi tượng còn đang xoay
			await _press("statue", 0)
			w.call("_interact")
			await _wait(1.0)
			_check(absf(angle_difference(statues[0].rotation.y, PI)) < 0.01, "bấm nhanh tượng vẫn đúng góc: " + str(rad_to_deg(statues[0].rotation.y)))   # no-tr
			continue
		for k in int(turns[i]):
			if not Frost.fhas(id, "solved"):
				await _press("statue", i)
				await _wait(0.5)
	_check(Frost.fhas(id, "solved"), "xoay tượng")   # no-tr
	await _wait(0.8)
	for pv: Node3D in statues:
		_check(absf(angle_difference(pv.rotation.y, PI)) < 0.01, "tượng nhìn vào trong: " + str(rad_to_deg(pv.rotation.y)))   # no-tr
	await _inside("temple_b_in", Vector3(0, 0, -1), -0.15)
	await _wait(2.4)
	await _walk([Vector2(0, -1.5), Vector2(0, -4.4), Vector2(-0.6, -4.7)])
	await _press("chest")
	await _walk([Vector2(3.6, -4.5)], false, 2.0)
	_check(_local().x < 2.6, "băng mỏng chặn " + str(_local()))   # no-tr
	await _walk([Vector2(2.0, -4.5)])
	await _press("pane")
	await _walk([Vector2(3.7, -4.5)])
	await _inside("temple_b_niche", Vector3(1, 0, -0.3), -0.4)
	await _press("extra")


## GM_JAM=<hạt giống> GM_FROST_PART=<nơi> (nên thêm --fixed-fps 60): thả người ở 400 chỗ quanh lối lên rồi đi 5 m, đếm số
## lần bấm đi mà đứng im quá 0,3 giây (kẹt ở đường nối tam giác của sườn dốc, PlayerCharacter._unjam).
static func _jam_stress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("GM_JAM"))
	var jams := 0
	var stuck := 0
	var n := 400
	for i in n:
		var from := Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(26.0, 34.0))
		var q := _xf() * from
		ch.place(Vector3(q.x, float(w.call("terrain_height", q)) + 0.4, q.z), 0.0)
		await _wait(0.35)
		var a := rng.randf_range(-0.5, 0.5)
		var goal := from + Vector3(sin(a), 0, -cos(a)) * 5.0
		Input.action_press("move_fwd")
		var t := 0.0
		var still := 0.0
		var worst := 0.0
		var last := ch.global_position
		var at := Vector3.ZERO
		while t < 6.0:
			var d := goal - _local()
			d.y = 0.0
			if d.length() < 0.4:
				break
			var dg := _xf().basis * d
			ch.cam_yaw = atan2(-dg.x, -dg.z)
			await w.get_tree().physics_frame
			t += 1.0 / 60.0
			if Vector2(ch.global_position.x - last.x, ch.global_position.z - last.z).length() > 0.05:
				last = ch.global_position
				still = 0.0
			else:
				still += 1.0 / 60.0
				if still > worst:
					worst = still
					at = _local()
		Input.action_release("move_fwd")
		if worst > 0.3:
			jams += 1
		if t >= 6.0:
			stuck += 1
		if worst > 0.3 and jams < 14:
			var cs: Array = []
			for k in ch.get_slide_collision_count():
				cs.append(str(ch.get_slide_collision(k).get_normal().snapped(Vector3.ONE * 0.01)))
			print("JAM ", i, " dung=", snappedf(worst, 0.01), " tai ", at.snapped(Vector3.ONE * 0.01), " t=", snappedf(t, 0.1), " vel=", ch.velocity, " floor=", ch.is_on_floor(), " wall=", ch.is_on_wall(), " ui=", w.call("ui_blocked"), " ", cs)
	print("JAM ", id, " tong=", n, " khung=", jams, " ket_han=", stuck)
	_check(jams == 0, id + " đi không bị đứng im trên dốc")   # no-tr
