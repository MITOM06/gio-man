extends RefCounted
## GM_SCENE=den (ROADMAP AF1 + AF4): đường Thung Mây, các nơi dừng chân, Đền Thuyền Đá.
## Chia phần bằng GM_PART (mỗi phần 1 đến 2 phút):
##   road    đường đăng ký vào Mainland, đi bộ thật một đoạn dốc nhất, các nơi dừng chân có người / việc, tin đồn
##   stealth vào bằng tường đông sập, leo dây leo lên mái gian Gió, qua cửa sổ vào gác, kéo cần đá (không ai báo động)
##   puzzle  đẩy tượng chiến binh đá, Cửa Sóng mở, xuống hầm, bệ đá (sai thì mất máu, đúng thì không), rương, vòng đồng, thoát
##   fight   quân địch đứng đúng sàn, không xuyên tường, tầm nhìn bị tường che, đánh, chỉ huy, hải quân khi bị truy nã
##   save    cờ lưu qua JSON, save cũ, dựng lại đền sau khi đi xa
##   shots   ảnh các khu chính (GM_SHOT)

static var w: Node
static var inl: Inland
static var tp: Temple
static var ch: PlayerCharacter
static var hud: Node
static var bad := 0


static func run(world: Node) -> void:
	w = world
	inl = w.get("inland")
	tp = inl.temple
	ch = w.get("character")
	hud = w.get("hud")
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	(w.get("daynight") as Node).call("set_hour", 10.5)
	(w.get("weather") as Node).call("set_state", "clear", true)
	_reset()
	bad = 0
	var part := OS.get_environment("GM_PART")
	if part == "":
		part = "road"
	print("DEN part=", part, " h0=", tp.h0, " gate=", tp.gate, " road=", inl.report)
	match part:
		"road":
			await _t_road()
		"stealth":
			await _t_stealth()
		"puzzle":
			await _t_puzzle()
		"fight":
			await _t_fight()
		"save":
			await _t_save()
		"shots":
			await _t_shots()
	print("DEN %s %s (sai %d)" % [part, "OK" if bad == 0 else "FAIL", bad])
	w.get_tree().quit()


static func _reset() -> void:
	var keep: Array = []
	for f: String in Game.places:
		if not f.begins_with("dc:") and not f.begins_with("dl_"):
			keep.append(f)
	Game.places = keep
	var qd: Dictionary = (w.get("quests") as Node).get("data")
	for q: Dictionary in (qd["active"] as Array).duplicate():
		if str(q.get("kind", "")) == "temple":
			(qd["active"] as Array).erase(q)


static func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("DEN SAI: ", what)


static func _wait(s: float) -> void:
	await w.get_tree().create_timer(s).timeout


static func _local() -> Vector3:
	return tp.inv * ch.global_position


static var _foot := false


## Rời tàu (một lần), đứng trên đất tại điểm toàn cục g (XZ); đất quanh đó dựng xong mới đặt người.
static func _land_at(g: Vector2, yaw := 0.0) -> void:
	if not _foot:
		_foot = true
		w.call("_enter_sail")
		w.call("_do_land", {"type": "port", "island": (w.get("islands") as Array)[0]})
		await _wait(1.0)
		w.mode = w.Mode.FOOT
		ch.set_active(true)
	var ml: Mainland = w.get("mainland")
	ml.prepare(Vector3(g.x, 0, g.y))
	ch.place(Vector3(g.x, ml.height(g.x, g.y) + 0.4, g.y), yaw)
	await _wait(0.8)


## Đặt người vào toạ độ cục bộ của đền, mặt nhìn theo face (cục bộ).
static func _put(l: Vector3, face := Vector3(0, 0, 1)) -> void:
	var d := tp.xf.basis * face
	ch.place(tp.to_g(l) + Vector3(0, 0.25, 0), atan2(-d.x, -d.z))
	await _wait(0.35)


static func _in_temple(l: Vector3, face := Vector3(0, 0, 1)) -> void:
	await _land_at(tp.to_g2(Vector2(l.x, l.z)))
	var t := 0.0
	while not tp.built and t < 8.0:
		await _wait(0.2)
		t += 0.2
	_check(tp.built, "đền dựng khi tới gần")
	await _put(l, face)


## Đi bằng phím qua các điểm cục bộ (x, z). Trả false nếu kẹt.
static func _walk(points: Array, expect := true, limit := 10.0, run := false) -> bool:
	var ok := true
	for p: Vector2 in points:
		var t := 0.0
		Input.action_press("move_fwd")
		if run:
			Input.action_press("sprint")
		while t < limit:
			var here := _local()
			var d := Vector3(p.x - here.x, 0, p.y - here.z)
			if Vector2(d.x, d.z).length() < 0.4:
				break
			var dg := tp.xf.basis * d
			ch.cam_yaw = atan2(-dg.x, -dg.z)
			await w.get_tree().physics_frame
			t += 1.0 / 60.0
		Input.action_release("move_fwd")
		Input.action_release("sprint")
		if t >= limit:
			ok = false
			if expect:
				var touching: Array = []
				for k in ch.get_slide_collision_count():
					var col := ch.get_slide_collision(k)
					touching.append("%s n=%s" % [(col.get_collider() as Node).name, str(col.get_normal().snapped(Vector3.ONE * 0.01))])
				print("DEN kẹt tới ", p, " đang ở ", _local().snapped(Vector3.ONE * 0.1), " level=", ch.level, " máu=", ch.hp, " chạm=", touching)
			break
	if expect:
		_check(ok, "đi " + str(points))
	await _wait(0.2)
	return ok


## Bấm F khi lời nhắc đang hiện chứa đoạn chữ want (đã dịch). Đóng hội thoại nếu có.
static func _use(want: String, what := "") -> bool:
	await _wait(0.25)
	var fo: Dictionary = w.get("_foot_opt")
	var txt := str(fo.get("text", ""))
	if not txt.contains(want):
		_check(false, "không thấy lời nhắc «%s» (%s) ở %s: đang là «%s»" % [want, what, str(_local().snapped(Vector3.ONE * 0.1)), txt])
		return false
	w.call("_interact")
	await _wait(0.3)
	for k in 8:
		if str(hud.get("modal")) == "dialogue":
			hud.call("advance_dialogue")
			await _wait(0.06)
	return true


static func _shot(name: String, face := Vector3.ZERO, pitch := -0.15) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	if face != Vector3.ZERO:
		var d := tp.xf.basis * face
		ch.cam_yaw = atan2(-d.x, -d.z)
		ch.cam_pitch = pitch
	await _wait(0.9)
	await w.call("_shot", name)


## Ảnh toàn cảnh bằng camera riêng (toạ độ cục bộ đền).
static func _view(from: Vector3, to: Vector3, name: String) -> void:
	await _view_g(tp.to_g(from), tp.to_g(to), name)


## Như _view nhưng theo toạ độ toàn cục (nơi dừng chân dọc đường).
static func _view_g(from: Vector3, to: Vector3, name: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.far = 4000.0
	cam.fov = 60.0
	cam.global_position = from
	cam.look_at(to)
	var old: Camera3D = w.get_viewport().get_camera_3d()
	cam.current = true
	await _wait(1.2)
	await w.call("_shot", name)
	old.current = true
	cam.queue_free()


static func _alive() -> int:
	var n := 0
	for f_v: Variant in tp.garrison:
		if is_instance_valid(f_v) and (f_v as Fighter).alive:
			n += 1
	return n


static func _alerted() -> int:
	var n := 0
	for f_v: Variant in tp.garrison:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).state == "combat":
			n += 1
	return n


static func _quest() -> Dictionary:
	var q: Variant = tp.call("_quest")
	return q if q != null else {}


# ---------- road ----------

static func _t_road() -> void:
	var ml: Mainland = w.get("mainland")
	var rp: Dictionary = inl.report
	_check(inl.trail.size() > 60, "đường có đủ điểm")
	_check(float(rp.get("len", 0.0)) > 900.0, "đường dài hơn 900 m: " + str(rp))
	_check(float(rp.get("max_grade", 1.0)) <= Mainland.ROAD_GRADE + 0.005, "dốc trong giới hạn: " + str(rp))
	_check(ml.road_ends.has(["nga_ba_nui", "den_thuyen_da"]), "đường có trên hải đồ (Mainland.roads)")
	_check(inl.spots.size() == Inland.STOPS.size(), "đủ %d nơi dừng chân: %s" % [Inland.STOPS.size(), str(inl.spots.keys())])
	# Mặt đất dọc đường khớp mặt đường (san sẵn), không cây trên lối.
	var worst := 0.0
	var worst_k := 0
	var steepest := 0.0
	for k in inl.trail.size():
		var p := inl.trail[k]
		var dh := absf(ml.height(p.x, p.y) - inl.trail_h[k])
		if dh > worst:
			worst = dh
			worst_k = k
		if k > 0:
			var q := inl.trail[k - 1]
			steepest = maxf(steepest, absf(ml.height(p.x, p.y) - ml.height(q.x, q.y)) / maxf(p.distance_to(q), 0.1))
		_check(ml.road_at(p.x, p.y).x < 1.0, "điểm đường %d nằm trên đường" % k)
	print("DEN road lệch mặt đường tối đa ", snappedf(worst, 0.01), " m ở điểm ", worst_k, "/", inl.trail.size() - 1, "; dốc thật lớn nhất ", snappedf(steepest, 0.001))
	_check(steepest < 0.3, "mặt đất dọc đường không dốc quá 30%")
	for id0: String in inl.spots:
		print("DEN chỗ ", id0, " ", inl.spots[id0])
	# Điểm sâu nhất trong đất liền của đường và của đền.
	var deep := 0.0
	for p2: Vector2 in inl.trail:
		deep = maxf(deep, Mainland.inward(p2.x, p2.y) - ml.coast_u(Mainland.along(p2.x, p2.y)))
	print("DEN road vào sâu ", int(deep), " m tính từ bờ; đền cao ", tp.h0, " m")
	_check(deep > 1000.0, "đường vào sâu hơn 1 km")
	# Ngã ba: nghe tin đồn chưa có -> tới ngã ba chưa ghi; có tin đồn rồi thì ghi.
	var j := inl.junction
	await _land_at(Vector2(j.x, j.z) + Vector2(3, 3))
	var t := 0.0
	while not inl._live.has("dl_nga_ba") and t < 8.0:
		await _wait(0.25)
		t += 0.25
	_check(inl._live.has("dl_nga_ba"), "quán nước ngã ba dựng khi tới gần")
	await _wait(0.8)
	_check(tp.stage() == 0 and _quest().is_empty(), "chưa nghe tin thì chưa có nhiệm vụ")
	# Quán nước: bà bán nước kể tin đồn -> nhiệm vụ vào sổ; uống vang nóng; nhặt túi.
	var sp: Dictionary = inl.spots["dl_nga_ba"]
	var sxf := Transform3D(Basis(Vector3.UP, float(sp["yaw"])), sp["pos"])
	var g := sxf * Vector3(-4.0, 0, -3.4)
	ch.place(Vector3(g.x, ml.height(g.x, g.z) + 0.3, g.z), 0.0)
	await _wait(0.5)
	var fo: Dictionary = w.get("_foot_opt")
	print("DEN quán: lời nhắc «", fo.get("text", ""), "»")
	_check(str(fo.get("type", "")) == "act", "quán nước có việc để làm")
	var people: Array = inl._live["dl_nga_ba"]["people"]
	_check(people.size() == 2, "quán nước có 2 người")
	inl.call("_talk", people[0])
	await _wait(0.3)
	for k2 in 8:
		if str(hud.get("modal")) == "dialogue":
			hud.call("advance_dialogue")
			await _wait(0.06)
	_check(tp.has("dc:tin") and not _quest().is_empty(), "nghe tin đồn -> nhiệm vụ vào sổ")
	_check(bool(_quest().get("side", false)) and not bool(_quest().get("story", true)), "nhiệm vụ khám phá không tính là hợp đồng")
	var lines: Array = (w.get("quests") as Node).call("tracker_lines")
	var seen := false
	for ln: Dictionary in lines:
		if str(ln["title"]) == w.tr("Đền Thuyền Đá"):
			seen = true
			print("DEN sổ: ", ln)
			_check(str(ln["obj"]) != "" and int(ln["dist"]) >= 0, "sổ có mục tiêu và khoảng cách")
	_check(seen, "nhiệm vụ hiện trong sổ")
	var hp0 := ch.hp
	ch.hp = 40.0
	var g0 := Game.gold
	Game.gold = maxi(Game.gold, 50)
	g0 = Game.gold
	var acts: Array = inl._live["dl_nga_ba"]["acts"]
	for a: Dictionary in acts:
		if str(a["text"]).contains("vang nóng"):
			(a["fn"] as Callable).call()
	_check(ch.hp > 40.0 and Game.gold == g0 - 5, "uống vang nóng: hồi máu, mất 5 vàng")
	ch.hp = hp0
	await _shot("quan_nuoc", Vector3.ZERO)
	# Biển chỉ đường ở ngã ba -> bước 1.
	ch.place(Vector3(j.x + 1.0, j.y + 0.4, j.z + 1.0), 0.0)
	await _wait(1.0)
	_check(tp.has("dc:nga_ba") and tp.stage() == 1, "tới ngã ba (đã có tin đồn) -> bước 1")
	# Đi bộ thật 150 m đầu đường (rời đường ven biển, leo dốc), rồi đoạn dốc nhất.
	await _hike(0, 13)
	var steep := 1
	var sg := 0.0
	for k3 in range(1, inl.trail.size() - 14):
		var gr := absf(inl.trail_h[k3 + 12] - inl.trail_h[k3])
		if gr > sg:
			sg = gr
			steep = k3
	print("DEN đoạn dốc nhất từ điểm ", steep, " lên ", snappedf(sg, 0.1), " m")
	await _hike(steep, steep + 12)
	# Các nơi còn lại: dựng được, có người, có thứ để tương tác, không đè lên đường.
	for id: String in ["dl_lan_san", "dl_mieu", "dl_lo_than"]:
		if not inl.spots.has(id):
			continue
		var s2: Dictionary = inl.spots[id]
		var p3: Vector3 = s2["pos"]
		var road: Vector2 = s2["road"]
		await _land_at(road)
		var t2 := 0.0
		while not inl._live.has(id) and t2 < 8.0:
			await _wait(0.25)
			t2 += 0.25
		_check(inl._live.has(id), id + " dựng khi tới gần")
		if not inl._live.has(id):
			continue
		var L: Dictionary = inl._live[id]
		print("DEN ", id, " người=", (L["people"] as Array).size(), " việc=", (L["acts"] as Array).size(), " đồ=", (L["items"] as Array).size(),
			" cách đường ", snappedf(ml.road_at(p3.x, p3.z).x, 0.1), " m, cao ", snappedf(p3.y, 0.1))
		_check((L["people"] as Array).size() >= 1 and (L["acts"] as Array).size() + (L["items"] as Array).size() >= 2, id + " có người và thứ để tương tác")
		_check(ml.road_at(p3.x, p3.z).x > Inland.YARD, id + " không đè lên đường")
		# Đi bộ từ đường vào sân (không kẹt).
		var t3 := 0.0
		Input.action_press("move_fwd")
		while t3 < 14.0 and Vector2(ch.global_position.x - p3.x, ch.global_position.z - p3.z).length() > 9.0:
			var d := p3 - ch.global_position
			ch.cam_yaw = atan2(-d.x, -d.z)
			await w.get_tree().physics_frame
			t3 += 1.0 / 60.0
		Input.action_release("move_fwd")
		_check(t3 < 14.0, id + " đi bộ từ đường vào sân")
		_check(Game.places.has(id), id + " ghi lên hải đồ khi tới")
		await _shot(id.trim_prefix("dl_"), Vector3.ZERO)
	# Lán thợ săn: tay nải -> trang nhật ký 1.
	if inl._live.has("dl_lan_san"):
		for a2: Dictionary in inl._live["dl_lan_san"]["acts"]:
			(a2["fn"] as Callable).call()
		await _wait(0.3)
		for k4 in 8:
			if str(hud.get("modal")) == "dialogue":
				hud.call("advance_dialogue")
				await _wait(0.06)
		_check(tp.has("dc:nk1"), "đọc trang nhật ký 1 ở lán thợ săn")
	# Hải đồ có đường và nơi mới.
	if OS.get_environment("GM_SHOT") != "":
		Game.places.append("dc:toi")
		hud.call("toggle_map")
		await _wait(0.8)
		await w.call("_shot", "hai_do")
		hud.call("close_modal")


## Đi bộ bằng phím dọc đường từ điểm a tới điểm b (chỉ số điểm đường).
static func _hike(a: int, b: int) -> void:
	var p0 := inl.trail[a]
	await _land_at(p0)
	var y0 := ch.global_position.y
	var t := 0.0
	var k := a + 1
	Input.action_press("move_fwd")
	Input.action_press("sprint")
	while k <= b and t < 60.0:
		var tg := inl.trail[k]
		var d := Vector2(tg.x - ch.global_position.x, tg.y - ch.global_position.z)
		if d.length() < 2.0:
			k += 1
			continue
		ch.cam_yaw = atan2(-d.x, -d.y)
		await w.get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	var ml: Mainland = w.get("mainland")
	var here := ch.global_position
	print("DEN đi bộ đường ", a, "->", b, ": ", snappedf(t, 0.1), " s, lên ", snappedf(here.y - y0, 0.1), " m, cách tim đường ", snappedf(ml.road_at(here.x, here.z).x, 0.1), " m")
	_check(k > b, "đi bộ dọc đường %d -> %d không kẹt (tới %d)" % [a, b, k])


# ---------- stealth ----------

static func _t_stealth() -> void:
	tp.hear_rumor()
	tp.mark("dc:nga_ba")
	# Tới ngoài tường đông, chỗ sập.
	await _in_temple(Vector3(41.0, 0, 43.0), Vector3(-1, 0, 0))
	await _wait(1.0)
	_check(tp.has("dc:toi") and tp.stage() == 2, "tới đền -> bước 2")
	_check(tp.garrison.size() == Temple.GARRISON.size(), "quân địch đã dàn: %d" % tp.garrison.size())
	_check(tp.foe() == "pirate", "không bị truy nã thì là hải tặc")
	print("DEN quân: ", tp.garrison.size(), " phe ", tp.foe(), " dựng đền ", snappedf(tp.build_ms, 1.0), " ms")
	# Lính địch không được tính là dân (AB4).
	for f_v: Variant in tp.garrison:
		var f: Fighter = f_v
		_check(f.team == "enemy" and not f.has_meta("civ"), "lính địch không phải dân")
		var l := tp.inv * f.position
		var want := Temple.DECK if l.z > 66.0 else 0.0
		_check(absf(l.y - want) < 0.4, "lính đứng đúng sàn: %s" % str(l.snapped(Vector3.ONE * 0.1)))
	# Đi khom qua chỗ tường sập, men chân tường đông trong bụi tới chân dây leo.
	Input.action_press("crouch")
	await _wait(0.15)
	Input.action_release("crouch")
	_check(await _walk([Vector2(33.0, 43.0), Vector2(31.8, 49.5)], true, 14.0), "chui qua tường đông sập")
	_check(bool(ch.get("in_bush")), "bụi chân tường nấp được")
	await _shot("len_tuong_dong", Vector3(-0.6, 0, -0.8), -0.1)
	await _walk([Vector2(31.5, 64.0), Vector2(31.5, 76.0), Vector2(30.5, 91.5)], true, 16.0)
	print("DEN lén: báo động ", _alerted(), "/", _alive())
	_check(_alerted() == 0, "men tường đông không ai phát hiện")
	if bool(ch.get("crouching")):
		Input.action_press("crouch")
		await _wait(0.15)
		Input.action_release("crouch")
	# Leo dây leo lên mái gian Gió.
	ch.cam_yaw = atan2(-(tp.xf.basis * Vector3(-1, 0, 0)).x, -(tp.xf.basis * Vector3(-1, 0, 0)).z)
	await _wait(0.2)
	print("DEN trước dây leo: wall_ahead=", ch.wall_ahead(), " ở ", _local().snapped(Vector3.ONE * 0.1))
	Input.action_press("sprint")      # bám tường: giữ Shift + W
	Input.action_press("move_fwd")
	var t := 0.0
	var top_y := Temple.DECK + 5.6
	var shot := false
	while t < 22.0 and not (_local().y > top_y - 0.3 and ch.level == "land"):
		await _wait(0.1)
		t += 0.1
		if not shot and _local().y > 4.0:
			shot = true
			Input.action_release("move_fwd")
			await _shot("leo_day", Vector3(-1, 0, 0.2), 0.1)
			Input.action_press("move_fwd")
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	print("DEN leo dây: ", snappedf(t, 0.1), " s, đang ở ", _local().snapped(Vector3.ONE * 0.1), " level=", ch.level)
	_check(_local().y > top_y - 0.3 and ch.level == "land", "leo dây leo lên mái gian Gió")
	# Tường trơn bên cạnh không leo được.
	_check(not tp.hold_at(tp.to_g(Vector3(28.1, 3.0, 70.0))) and tp.hold_at(tp.to_g(Vector3(28.1, 3.0, 92.0))), "chỉ chỗ có dây leo mới bám được")
	# Hòm đồng trên mái.
	await _walk([Vector2(24.6, 97.6)], true, 8.0)
	var g0 := Game.gold
	await _use(w.tr("[F] Mở hòm đồng dưới phiến đá vỡ"), "hòm trên mái")
	_check(Game.gold == g0 + 600 and tp.has("dc:l2"), "hòm đồng trên mái: +600")
	await _shot("mai_gian_gio", Vector3(-1, 0, -0.3), -0.2)
	# Qua cửa sổ vào gác đông, vòng gác sau tới cần đá.
	await _walk([Vector2(22.0, 92.0), Vector2(14.6, 92.0)], true, 10.0)
	_check(absf(_local().y - Temple.GAL) < 0.5, "đứng trên gác đông: y=%s" % snappedf(_local().y, 0.01))
	await _shot("gac_dong", Vector3(-1, 0, 0.3), -0.35)
	await _walk([Vector2(14.5, 103.4), Vector2(-5.0, 103.4)], true, 14.0)
	await _use(w.tr("[F] Kéo cần đá"), "cần đá")
	_check(tp.has("dc:don_bay"), "kéo cần đá: then trên nhả")
	print("DEN lén sau khi kéo cần: báo động ", _alerted(), "/", _alive(), " máu=", ch.hp)
	# Bộ xương + trang nhật ký 2 trên gác tây.
	await _walk([Vector2(-14.4, 103.4), Vector2(-14.3, 85.0)], true, 14.0)
	await _use(w.tr("[F] Đọc trang nhật ký bên bộ xương"), "nhật ký 2")
	_check(tp.has("dc:nk2"), "đọc trang nhật ký 2")
	# Thang gỗ xuống điện.
	await _walk([Vector2(-14.4, 96.0)], true, 8.0)
	if await _use(w.tr("[F] Leo thang gỗ xuống"), "thang gỗ"):
		Input.action_press("move_back")
		var t2 := 0.0
		await _wait(0.8)
		while ch.level in ["climb", "mantle"] and t2 < 14.0:
			await _wait(0.1)
			t2 += 0.1
		Input.action_release("move_back")
		_check(absf(_local().y - Temple.DECK) < 0.5 and ch.level == "land", "xuống thang gỗ tới nền điện: %s %s" % [str(_local().snapped(Vector3.ONE * 0.1)), ch.level])
		await _use(w.tr("[F] Leo thang gỗ lên gác"), "thang gỗ lên")
		Input.action_press("move_fwd")
		t2 = 0.0
		await _wait(0.8)
		while ch.level in ["climb", "mantle"] and t2 < 14.0:
			await _wait(0.1)
			t2 += 0.1
		Input.action_release("move_fwd")
		_check(absf(_local().y - Temple.GAL) < 0.5 and ch.level == "land", "leo thang gỗ lên gác: %s %s" % [str(_local().snapped(Vector3.ONE * 0.1)), ch.level])


# ---------- puzzle ----------

static func _t_puzzle() -> void:
	tp.hear_rumor()
	Game.places.append("dc:sach")       # không quân: phần này chỉ thử cơ quan
	Game.places.append("dc:toi")
	Game.places.append("dc:don_bay")
	await _in_temple(Vector3(0, Temple.DECK, 74.0))
	# Bia 1..3, tranh: đọc qua hàm (vị trí lời nhắc thử ở bia 2).
	await _walk([Vector2(0, 82.0)], true, 8.0)
	await _wait(0.6)
	_check(tp.has("dc:dien") and tp.stage() == 3, "vào chính điện -> bước 3")
	await _shot("chinh_dien", Vector3(0, 0, 1), -0.05)
	# Tường điện chặn: không đi xuyên vách tây.
	_check(not await _walk([Vector2(-20.0, 86.0)], false, 3.0), "vách điện chặn người")
	await _put(Vector3(0, Temple.DECK, 102.6))
	await _use(w.tr("[F] Xem Cửa Sóng"), "cửa")
	_check(not await _walk([Vector2(0, 109.0)], false, 3.0), "Cửa Sóng còn đóng thì không qua được")
	# Gian Gió: đẩy tượng chiến binh đá ba nấc.
	await _put(Vector3(12.0, Temple.DECK, 92.0), Vector3(1, 0, 0))
	await _walk([Vector2(19.5, 92.0), Vector2(20.4, 86.2), Vector2(22.0, 85.6)], true, 8.0)
	await _shot("gian_gio", Vector3(0, 0, 1), -0.2)
	for i in 3:
		var a: Dictionary = tp.parts["statue_act"]
		var at: Vector3 = a["at"]
		await _walk([Vector2(at.x, at.z)], true, 8.0)
		ch.cam_yaw = atan2(-(tp.xf.basis * Vector3(0, 0, 1)).x, -(tp.xf.basis * Vector3(0, 0, 1)).z)
		if not await _use(w.tr("[F] Đẩy tượng chiến binh đá"), "tượng nấc %d" % i):
			break
		await _wait(1.9)
		var sn: Node3D = tp.parts["statue"]
		_check(absf(sn.position.z - Temple.statue_z(i + 1)) < 0.05, "tượng tới nấc %d: z=%s" % [i + 1, snappedf(sn.position.z, 0.01)])
		# Người không bị tượng đè / xuyên.
		_check(Vector2(_local().x - 22.0, _local().z - sn.position.z).length() > 0.9, "người không xuyên tượng")
	_check(tp.has("dc:be_da") and tp.has("dc:cua") and tp.stage() == 4, "hai then nhả -> Cửa Sóng mở, bước 4")
	await _wait(3.4)
	_check(tp._open.has("wave"), "cửa đã chìm hẳn")
	# Qua cửa vào hậu cung, bia 3, tranh 2.
	await _put(Vector3(0, Temple.DECK, 101.0))
	_check(await _walk([Vector2(0, 108.0), Vector2(-4.6, 114.0)], true, 10.0), "qua Cửa Sóng vào hậu cung")
	await _shot("hau_cung", Vector3(0.4, 0, 1), -0.05)
	await _use(w.tr("[F] Đọc bia đá"), "bia 3")
	_check(tp.has("dc:bia3"), "đọc bia 3")
	for si in [1, 2]:
		tp.read_stele(si)
		await _wait(0.2)
		for k in 8:
			if str(hud.get("modal")) == "dialogue":
				hud.call("advance_dialogue")
				await _wait(0.06)
	await _wait(0.2)
	_check(tp.has("dc:bia1") and tp.has("dc:bia2"), "đọc đủ ba bia")
	# Cầu thang xuống hầm.
	_check(await _walk([Vector2(3.2, 121.6), Vector2(7.0, 121.4), Vector2(7.0, 108.2)], true, 14.0), "xuống cầu thang hầm")
	_check(_local().y < 0.6, "đã xuống nền hầm: y=%s" % snappedf(_local().y, 0.01))
	await _shot("hanh_lang_be_da", Vector3(0, 0, -1), -0.3)
	# Bệ đá: bước sai một lần (mất máu), rồi đi đúng các phiến sóng (không mất).
	var hp0 := ch.hp
	var wrong := (int(Temple.TILE_SAFE[4]) + 1) % 3
	await _walk([Vector2(Temple.TILE_X0 + (wrong + 0.5) * Temple.TILE_W, Temple.TILE_Z0 + 4.5 * Temple.TILE_D)], true, 6.0)
	await _wait(0.4)
	print("DEN bệ đá sai: máu ", hp0, " -> ", ch.hp)
	_check(ch.hp < hp0, "bước sai phiến: mất máu")
	await _put(Vector3(7.0, 0, 108.0), Vector3(0, 0, -1))
	await _wait(1.3)
	var hp1 := ch.hp
	var path: Array = []
	for row in range(4, -1, -1):
		path.append(Vector2(Temple.TILE_X0 + (int(Temple.TILE_SAFE[row]) + 0.5) * Temple.TILE_W, Temple.TILE_Z0 + (row + 0.5) * Temple.TILE_D))
	path.append(Vector2(7.0, 98.4))
	path.append(Vector2(7.0, 96.0))
	_check(await _walk(path, true, 8.0), "đi qua các phiến khắc sóng vào khoang thuyền")
	print("DEN bệ đá đúng: máu ", hp1, " -> ", ch.hp)
	_check(ch.hp >= hp1 - 0.01, "đi đúng phiến sóng: không mất máu")
	await _shot("khoang_thuyen", Vector3(-1, 0, -0.6), -0.1)
	# Lên cầu ván, mở rương.
	_check(await _walk([Vector2(0.0, 95.2), Vector2(0.0, 91.0), Vector2(-0.9, 90.4)], true, 10.0), "lên boong Thuyền Đá")
	_check(_local().y > 1.0, "đứng trên boong: y=%s" % snappedf(_local().y, 0.01))
	var g0 := Game.gold
	var mh0 := ch.max_hp
	await _use(w.tr("[F] Mở rương trên Thuyền Đá"), "rương")
	_check(tp.has("dc:bau") and tp.stage() == 5, "mở rương -> bước 5")
	_check(Game.gold >= g0 + Temple.CHEST_GOLD, "rương: +%d vàng (có %d)" % [Temple.CHEST_GOLD, Game.gold - g0])
	_check(absf(ch.max_hp - mh0 - Temple.HP_BONUS) < 0.01, "Bùa Thuyền Đá: máu tối đa %s -> %s" % [mh0, ch.max_hp])
	print("DEN rương: vàng +", Game.gold - g0, " máu tối đa ", mh0, " -> ", ch.max_hp)
	await _shot("ruong", Vector3(-0.5, 0, -1), -0.3)
	# Vòng đồng -> lối kín -> cửa hậu -> ra ngoài tường tây -> hoàn thành.
	await _put(Vector3(-9.5, 0, 91.5), Vector3(-1, 0, -0.5))
	_check(not await _walk([Vector2(-15.0, 85.2)], false, 3.0), "vách kín còn đóng thì không qua được")
	await _walk([Vector2(-10.9, 89.6)], true, 6.0)
	await _use(w.tr("[F] Kéo vòng đồng trên vách"), "vòng đồng")
	_check(tp.has("dc:loi_sau"), "kéo vòng đồng")
	await _wait(3.4)
	_check(await _walk([Vector2(-10.8, 85.2), Vector2(-20.0, 85.2), Vector2(-30.5, 85.2)], true, 12.0), "qua lối kín ra mặt tây")
	await _shot("loi_kin_ra", Vector3(1, 0, 0.2), -0.05)
	_check(await _walk([Vector2(-32.0, 98.5), Vector2(-40.0, 98.5)], true, 12.0), "ra ngoài qua tường tây sập")
	# Chạy xa khỏi đền -> hoàn thành.
	var done0 := int(((w.get("quests") as Node).get("data") as Dictionary)["done"])
	var g1 := Game.gold
	var far := tp.to_g(Vector3(-175.0, 0, 20.0))
	var ml: Mainland = w.get("mainland")
	ch.place(Vector3(far.x, ml.height(far.x, far.z) + 1.0, far.z), 0.0)
	await _wait(1.5)
	_check(tp.has("dc:xong") and _quest().is_empty(), "thoát khỏi đền -> hoàn thành, nhiệm vụ rời sổ")
	_check(int(((w.get("quests") as Node).get("data") as Dictionary)["done"]) == done0 + 1 and Game.gold >= g1 + Temple.REWARD, "thưởng nhiệm vụ +%d" % Temple.REWARD)


# ---------- fight ----------

static func _t_fight() -> void:
	# Đang bị truy nã -> hải quân vào trước.
	Game.notoriety = 1.2
	print("DEN truy nã: ", Game.wanted_stars(), " sao")
	tp.hear_rumor()
	await _in_temple(Vector3(0, 0, -30.0))
	await _wait(1.2)
	var want_foe := "navy" if Game.wanted_stars() >= 1 else "pirate"
	_check(tp.foe() == want_foe, "phe vào trước theo truy nã: %s" % tp.foe())
	_check(tp.garrison.size() == Temple.GARRISON.size(), "quân địch đã dàn")
	await _view(Vector3(-30.0, 26.0, -46.0), Vector3(0, 4.0, 60.0), "toan_canh")
	# Tầm nhìn: tường bao che người đứng ngoài; trong sân thì thấy.
	var eye := Vector3(0, 1.6, 0)
	var sentry: Fighter = tp.garrison[4]
	_check(not w.call("line_clear", sentry.global_position + eye, tp.to_g(Vector3(45.0, 1.6, 30.0))), "tường bao che tầm nhìn")
	_check(w.call("line_clear", sentry.global_position + eye, tp.to_g(Vector3(6.0, 1.6, 30.0))), "trong sân thì nhìn thấy nhau")
	_check(not w.call("line_clear", tp.to_g(Vector3(0, 1.6, 40.0)), tp.to_g(Vector3(0, Temple.DECK + 1.6, 95.0))), "người trong điện không bị thấy từ sân")
	# Đẩy khỏi tường / cột theo tầng.
	var land: Landing = w.get("landing")
	var a := land.unblock(tp.to_g(Vector3(36.0, 0, 20.0)))
	_check(absf((tp.inv * a).x - 36.0) > 0.7, "tường bao đẩy người máy ra")
	var b := land.unblock(tp.to_g(Vector3(8.0, Temple.DECK, 89.5)))
	_check(Vector2((tp.inv * b).x - 8.0, (tp.inv * b).z - 89.5).length() > 0.9, "cột điện đẩy người máy ra")
	var c := land.unblock(tp.to_g(Vector3(8.0, 0.0, 89.5)))
	_check(Vector2((tp.inv * c).x - 8.0, (tp.inv * c).z - 89.5).length() < 0.05, "dưới hầm không bị cột trên điện đẩy")
	# Sàn nhiều tầng cho người máy.
	var th := func(l: Vector3) -> float: return float(w.call("terrain_height", tp.to_g(l))) - tp.h0
	_check(absf(float(th.call(Vector3(0, 2.0, 60.5))) - 2.25) < 0.1, "bậc lớn: giữa bậc cao 2,25")
	_check(absf(float(th.call(Vector3(0, 4.6, 90.0))) - Temple.DECK) < 0.05, "nền đá cao 4,5 với người đứng trên")
	_check(absf(float(th.call(Vector3(0, 0.2, 90.0)))) < 0.05, "dưới hầm vẫn là mặt đất")
	_check(absf(float(th.call(Vector3(7.0, 2.4, 114.4))) - 2.26) < 0.15, "cầu thang hầm")
	# Đánh: đi thẳng cổng vào, lính gác phát hiện; đuổi theo lên bậc không xuyên tường.
	await _put(Vector3(0, 0, -6.0))
	await _walk([Vector2(0, 8.0)], false, 6.0)
	await _wait(2.5)
	print("DEN đánh: báo động ", _alerted(), "/", _alive(), " máu ", ch.hp)
	_check(_alerted() >= 1, "đi thẳng cổng thì bị phát hiện")
	await _shot("danh_o_cong", Vector3(0, 0, 1), -0.1)
	# Cho lính đuổi một lúc, kiểm không ai chui vào tường / lơ lửng.
	ch.hp = 9999.0
	ch.max_hp = 9999.0
	await _put(Vector3(0, Temple.DECK, 72.0), Vector3(0, 0, -1))
	# Ba lính ở sân được báo động: phải chạy lên bậc lớn tới chỗ người chơi.
	var yard: Array = [tp.garrison[0], tp.garrison[2], tp.garrison[4], tp.garrison[5]]
	for y_v: Variant in yard:
		(y_v as Fighter).alert(ch, false)
	for i in 28:
		await _wait(0.5)
		for f_v: Variant in tp.garrison:
			if not is_instance_valid(f_v) or not (f_v as Fighter).alive:
				continue
			var f: Fighter = f_v
			var l := tp.inv * f.position
			var pushed := tp.push_out(f.position)
			if pushed.distance_to(f.position) > 0.25:
				_check(false, "lính nằm trong vật đặc: %s" % str(l.snapped(Vector3.ONE * 0.1)))
			var gh := float(w.call("terrain_height", f.position)) - tp.h0
			if absf(l.y - gh) > 1.0 and str(f.state) != "dead":
				_check(false, "lính lơ lửng / chìm: %s (sàn %s)" % [str(l.snapped(Vector3.ONE * 0.1)), snappedf(gh, 0.1)])
	var up := 0
	for f_v2: Variant in yard:
		if is_instance_valid(f_v2):
			print("DEN lính sân: ", (tp.inv * (f_v2 as Fighter).position).snapped(Vector3.ONE * 0.1), " ", (f_v2 as Fighter).state)
		if is_instance_valid(f_v2) and (tp.inv * (f_v2 as Fighter).position).y > Temple.DECK - 0.5:
			up += 1
	print("DEN đánh: lính trên nền đá ", up, ", báo động ", _alerted(), "/", _alive())
	_check(up >= 3, "lính ở sân đuổi lên được nền đá qua bậc lớn (%d)" % up)
	# Hạ chỉ huy -> giấy vẽ; hạ hết -> dọn sạch.
	var boss: Fighter = tp._boss
	_check(boss != null, "có chỉ huy")
	if boss != null:
		boss.call("hurt", 9999.0, ch, "sword")
		await _wait(0.8)
		_check(tp.has("dc:chi_huy"), "hạ chỉ huy: nhặt giấy vẽ")
	var stats0 := str((w.get("civ") as Civilians).stats)
	var w0 := Game.notoriety
	for f_v3: Variant in tp.garrison.duplicate():
		if is_instance_valid(f_v3) and (f_v3 as Fighter).alive:
			(f_v3 as Fighter).call("hurt", 9999.0, ch, "sword")
	await _wait(1.2)
	_check(tp.has("dc:sach"), "hạ hết -> đền đã dọn sạch")
	var stats1 := str((w.get("civ") as Civilians).stats)
	print("DEN dân: ", stats0, " -> ", stats1, "; truy nã ", w0, " -> ", Game.notoriety)
	_check(stats0 == stats1, "giết lính trong đền không tính là giết dân")
	# Xác không rơi xuyên nền đá.
	await _wait(2.0)
	for f_v4: Variant in w.get("combatants"):
		if is_instance_valid(f_v4) and f_v4 is Fighter and not (f_v4 as Fighter).alive:
			var l2 := tp.inv * (f_v4 as Fighter).position
			if l2.z > 67.0 and l2.z < 127.0 and absf(l2.x) < 27.0 and l2.y > 2.0:
				_check(absf(l2.y - Temple.DECK) < 0.6, "xác nằm trên nền đá: %s" % str(l2.snapped(Vector3.ONE * 0.1)))
	await _shot("sau_tran", Vector3(0, 0, -1), -0.25)


# ---------- save ----------

static func _t_save() -> void:
	tp.hear_rumor()
	for f: String in ["dc:nga_ba", "dc:toi", "dc:dien", "dc:don_bay", "dc:be_da", "dc:cua", "dc:sach"]:
		tp.mark(f)
	var q := _quest()
	_check(not q.is_empty() and str(q["desc"]) == str(tp.call("_desc", 4)), "mô tả nhiệm vụ theo bước")
	# Qua JSON như file save.
	var places2: Array = JSON.parse_string(JSON.stringify(Game.places))
	var quests2: Dictionary = JSON.parse_string(JSON.stringify(Game.quests))
	_check(places2.has("dc:cua") and places2.has("dc:foe=" + tp.foe()), "cờ đền còn sau khi lưu / đọc")
	var found := false
	for q2: Dictionary in quests2["active"]:
		if str(q2.get("kind", "")) == "temple" and bool(q2.get("side", false)):
			found = true
	_check(found, "nhiệm vụ đền còn sau khi lưu / đọc")
	# Dựng đền với trạng thái đã mở cửa: cửa mở sẵn, tượng đã ở phiến đá, không quân.
	await _in_temple(Vector3(0, Temple.DECK, 100.0))
	await _wait(0.6)
	_check(tp._open.has("wave") and not tp._open.has("secret"), "dựng lại: Cửa Sóng mở sẵn, lối kín còn đóng")
	_check(absf((tp.parts["statue"] as Node3D).position.z - Temple.statue_z(3)) < 0.01, "dựng lại: tượng ở phiến đá")
	_check(tp.garrison.is_empty(), "đã dọn sạch thì không dàn quân lại")
	_check(await _walk([Vector2(0, 109.0)], true, 6.0), "đi qua Cửa Sóng đã mở")
	# Đi xa -> huỷ, quay lại -> dựng lại.
	var far := tp.to_g(Vector3(0, 0, -760.0))
	var ml: Mainland = w.get("mainland")
	ch.place(Vector3(far.x, ml.height(far.x, far.z) + 40.0, far.z), 0.0)
	ch.set_physics_process(false)
	await _wait(1.0)
	_check(not tp.built, "đi xa thì huỷ hình khối đền")
	_check(float(w.call("terrain_height", tp.to_g(Vector3(0, 5.0, 90.0)))) - tp.h0 < 0.5, "huỷ rồi thì không còn sàn ảo")
	ch.set_physics_process(true)
	# Save cũ: không có cờ nào, không có nhiệm vụ.
	_reset()
	_check(tp.stage() == 0 and _quest().is_empty() and Temple.hp_bonus() == 0.0, "save cũ: chưa biết gì về đền")
	await _in_temple(Vector3(0, 0, -20.0))
	await _wait(1.0)
	_check(tp.has("dc:toi") and not _quest().is_empty(), "save cũ đi thẳng tới đền: nhiệm vụ tự vào sổ")
	_check(tp.garrison.size() == Temple.GARRISON.size(), "save cũ: quân dàn lại")
	_check(not tp._open.has("wave"), "save cũ: Cửa Sóng đóng")
	# Sổ nhiệm vụ mở được, có mục khám phá, không có nút huỷ.
	(w.get("quests") as Node).call("abandon", _quest())
	_check(not _quest().is_empty(), "nhiệm vụ khám phá không huỷ được")
	hud.call("open_journal", ((w.get("quests") as Node).get("data") as Dictionary)["active"], Callable(w.get("quests"), "abandon"))
	await _wait(0.5)
	await _shot("so_nhiem_vu")
	hud.call("close_modal")


# ---------- shots ----------

static func _t_shots() -> void:
	tp.hear_rumor()
	await _in_temple(Vector3(0, 0, -24.0))
	await _wait(1.5)
	await _shot("cong", Vector3(0, 0, 1), 0.05)
	await _view(Vector3(-60.0, 48.0, -70.0), Vector3(0, 6.0, 70.0), "toan_canh")
	await _view(Vector3(0.0, 150.0, 60.0), Vector3(0, 0.0, 66.0), "tren_cao")
	await _view(Vector3(30.0, 12.0, 20.0), Vector3(-6.0, 3.0, 62.0), "san_ngoai")
	await _view(Vector3(-22.0, 5.0, 30.0), Vector3(-10.0, 1.0, 42.0), "trai_quan")
	await _view(Vector3(52.0, 9.0, 80.0), Vector3(28.0, 5.0, 92.0), "day_leo")
	await _view(Vector3(-3.0, Temple.DECK + 5.0, 80.0), Vector3(1.0, Temple.DECK + 2.0, 104.0), "trong_dien")
	await _view(Vector3(18.5, Temple.DECK + 2.6, 99.0), Vector3(23.0, Temple.DECK + 1.0, 88.0), "gian_gio")
	await _view(Vector3(-7.5, Temple.DECK + 3.2, 108.0), Vector3(1.0, Temple.DECK + 2.4, 122.0), "hau_cung")
	await _view(Vector3(5.5, 3.0, 96.8), Vector3(-1.5, 1.0, 89.0), "thuyen_da")
	await _view(Vector3(7.0, 2.8, 108.4), Vector3(7.0, 0.0, 100.0), "be_da")
	# Đường và nơi dừng chân nhìn từ trên.
	var ml: Mainland = w.get("mainland")
	var mid := inl.trail[inl.trail.size() / 2]
	await _land_at(mid)
	await _wait(1.0)
	await _shot("duong_thung_may", Vector3.ZERO)
	# Hai nơi dừng chân: trụ đá khắc sóng và quán nước ngã ba.
	for e: Array in [["dl_mieu", "tru_da"], ["dl_nga_ba", "quan_nuoc"]]:
		var id: String = e[0]
		if not inl.spots.has(id):
			continue
		var sp: Dictionary = inl.spots[id]
		var p3: Vector3 = sp["pos"]
		var rd: Vector2 = sp["road"]
		await _land_at(rd)
		var t2 := 0.0
		while not inl._live.has(id) and t2 < 8.0:
			await _wait(0.25)
			t2 += 0.25
		var from := Vector3(rd.x, p3.y + 3.6, rd.y).lerp(p3 + Vector3(0, 3.6, 0), 0.6)
		await _view_g(from, p3 + Vector3(0, 1.2, 0), str(e[1]))
