extends RefCounted
## AA16: chụp căn cứ địch ở tầm mắt và đo FPS. GM_SCENE=dondich (tools/run.sh ... -w), GM_SHOT=<ảnh.png>.
## GM_BASES="camp:5:0,fort:da_xam" chọn chỗ (camp:<chỉ số đảo>:<trại>, fort:<id đảo>); GM_NIGHT=1 chụp thêm đêm.


static func run(w: Node) -> void:
	var list := OS.get_environment("GM_BASES")
	if list == "":
		list = "camp:5:0,fort:da_xam,fort:ghenh_da"
	if OS.get_environment("GM_PART") == "walk":
		await _walk(w)
		return
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 68.0
	w.add_child(cam)
	w.weather.call("set_state", "clear", true)
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	for spec: String in list.split(","):
		var p := spec.split(":")
		if p[0] == "camp":
			var ii := int(p[1]) if p[1].is_valid_int() else -1
			for i in w.islands.size():
				if str((w.islands[i] as Island).def["id"]) == p[1]:
					ii = i
			await _camp(w, cam, ii, int(p[2]))
		else:
			await _fort(w, cam, p[1])
	w.get_tree().quit()


static func _camp(w: Node, cam: Camera3D, ii: int, ci: int) -> void:
	var isl: Island = w.islands[ii]
	var camp: Dictionary = isl.camps[ci % isl.camps.size()]
	var c: Vector3 = camp["pos"]
	var gd: Vector3 = camp["gate_dir"]
	var sd := Vector3(-gd.z, 0, gd.x)
	var r := float(camp["radius"])
	w.player_ship.global_position = isl.position + Vector3(isl.extent(Vector2.RIGHT) + 60.0, 0, 0)
	w.player_ship.anchored = true
	w._do_land({"type": "beach", "island": isl, "point": c + gd * 40.0})
	var far := c + gd * (r + 40.0)
	w.character.place(Vector3(far.x, w.terrain_height(far) + 0.4, far.z), atan2(gd.x, gd.z))
	await w._wait(1.0)
	print("BASE camp ", isl.def["id"], " ", camp["name"], " r=", r, " fighters=", w.get("_island_fighters").size())
	var views := [
		["1_ngoai", gd * (r + 11.0) + sd * 3.0, Vector3.ZERO],
		["2_cong", gd * (r - 2.0), -gd * 4.0],
		["3_giua", gd * 4.0 + sd * 5.0, -gd * 4.0 - sd * 2.0],
		["4_sau", -gd * 2.0 - sd * 3.0, gd * 6.0 + sd * 6.0],
		["5_tren", gd * (r + 6.0) + sd * 8.0, Vector3.ZERO, 16.0],
	]
	await _views(w, cam, "camp_%s" % isl.def["id"], c, views)


static func _fort(w: Node, cam: Camera3D, id: String) -> void:
	var fort: Fort = null
	for f: Fort in w.forts:
		if f.fort_id == "fort_" + id:
			fort = f
	var c := Vector3(fort.global_position.x, fort.floor_y, fort.global_position.z)
	var back := -fort.global_basis.z.normalized()   # phía cổng (đất liền)
	var side := Vector3(-back.z, 0, back.x)
	var h := fort.half
	w.player_ship.global_position = c - back * 900.0
	w.player_ship.anchored = true
	w._do_land({"type": "beach", "island": fort.island, "point": c + back * 40.0})
	var far := c + back * (h + 45.0)
	w.character.place(Vector3(far.x, w.terrain_height(far) + 0.4, far.z), atan2(back.x, back.z))
	await w._wait(2.0)
	print("BASE fort ", id, " half=", h, " fighters=", fort.fighters.size())
	var views := [
		["1_ngoai", back * (h + 16.0) + side * 5.0, Vector3.ZERO],
		["2_cong", back * (h - 2.0), -back * 4.0],
		["3_giua", back * 5.0 + side * 8.0, -back * 6.0 - side * 4.0],
		["4_sau", -back * (h * 0.5) - side * 6.0, back * 8.0 + side * 6.0],
		["5_tren", back * (h + 14.0) + side * (h + 8.0), Vector3.ZERO, 24.0],
	]
	await _views(w, cam, id, c, views)


static func _views(w: Node, cam: Camera3D, name_: String, c: Vector3, views: Array) -> void:
	var hours := [10.0]
	if OS.get_environment("GM_NIGHT") != "":
		hours.append(22.0)
	for hour: float in hours:
		w.daynight.call("set_hour", hour)
		for v: Array in views:
			if hour != 10.0 and not str(v[0]) in ["1_ngoai", "3_giua"]:
				continue
			var at: Vector3 = c + (v[1] as Vector3)
			var to: Vector3 = c + (v[2] as Vector3)
			var up := float(v[3]) if v.size() > 3 else 0.0
			at.y = maxf(w.terrain_height(at), c.y if up == 0.0 else -100.0) + 1.7 + up
			to.y = c.y + 1.3
			cam.global_position = at
			cam.look_at(to)
			cam.current = true
			w.hud.visible = false
			await w._wait(0.8)
			await w._shot(name_ + "_" + str(v[0]) + ("" if hour == 10.0 else "_dem"))
			if v[0] == "3_giua":
				print("FPSCENE ", name_, " ", hour, " ", await w._measure())
				if OS.get_environment("GM_PART") == "ab":
					await _ab(w)


## GM_PART=walk (chạy --headless): mọi trại và pháo đài — đi từ ngoài cổng tới được rương, chỗ lính, giữa sân
## (loang trên lưới chướng ngại), không ai đứng lấn vào đồ; lính rượt theo không xuyên đồ; hạ hết lính thì chiếm được.
static func _walk(w: Node) -> void:
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	var bad := 0
	var camps := 0
	for isl: Island in w.islands:
		for camp: Dictionary in isl.camps:
			camps += 1
			var c: Vector3 = camp["pos"]
			var gd: Vector3 = camp["gate_dir"]
			var sd := Vector3(-gd.z, 0, gd.x)
			var goals := {"giua": c + gd * 1.3, "cong_sau": c - gd * 16.0, "rương1": c - gd * 5.8 + sd * 2.6, "rương2": c - gd * 6.0 - sd * 2.6, "rương3": c + sd * 6.5}
			var i := 0
			for g: Vector3 in camp["guards"]:
				goals["lính%d" % i] = g
				i += 1
			bad += _reach(isl, c + gd * 19.0, goals, c, 24.0, "%s %s" % [isl.def["id"], camp["name"]])
	print("WALK camps ", camps)
	for f: Fort in w.forts:
		var c2 := Vector3(f.global_position.x, f.floor_y, f.global_position.z)
		var back := -f.global_basis.z.normalized()
		var side := Vector3(-back.z, 0, back.x)
		var goals2 := {"giua": c2 + back * 3.0, "phải": c2 + side * 10.0, "trái": c2 - side * 10.0, "biển": c2 - back * 14.0}
		for k in 6:
			var a := TAU * k / 6.0 + 0.2
			goals2["lính%d" % k] = f.to_global(Vector3(cos(a), 0, sin(a)) * f.half * 0.55)
		goals2["chỉ_huy"] = f.to_global(Vector3(cos(0.3), 0, sin(0.3)) * f.half * 0.15)
		var n := 0
		for ob: Array in f.island.obstacles:
			if str(ob[ob.size() - 1]).begins_with("fort"):
				n += 1
		print("WALK ", f.fort_id, " khối=", n)
		bad += _reach(f.island, c2 + back * (f.half + 9.0), goals2, c2, f.half + 14.0, f.fort_id)

	# Lính rượt người chơi qua đồ đạc: không ai được lún vào khối, và phải lại gần được.
	for spec: String in ["camp", "fort_da_xam", "fort_ghenh_da"]:
		var isl3: Island
		var at: Vector3
		var foes: Array = []
		if spec == "camp":
			isl3 = w.islands[5]
			var camp: Dictionary = isl3.camps[0]
			w.player_ship.global_position = isl3.position + Vector3(isl3.extent(Vector2.RIGHT) + 60.0, 0, 0)
			w._do_land({"type": "beach", "island": isl3, "point": camp["pos"]})
			var gd3: Vector3 = camp["gate_dir"]
			at = (camp["pos"] as Vector3) - gd3 * 3.5 + Vector3(-gd3.z, 0, gd3.x) * 5.0
		else:
			for f: Fort in w.forts:
				if f.fort_id == spec:
					isl3 = f.island
					w.player_ship.global_position = f.global_position + f.global_basis.z * 900.0
					w._do_land({"type": "beach", "island": isl3, "point": f.global_position})
					at = f.to_global(Vector3(-9.0, 0.6, -9.0))
		var fort: Fort = null
		for f: Fort in w.forts:
			if f.fort_id == spec:
				fort = f
		w.character.place(Vector3(at.x, (fort.floor_y if fort != null else w.terrain_height(at)) + 0.3, at.z), 0.0)
		await w._wait(1.5)
		foes = fort.fighters.duplicate() if fort != null else w.get("_island_fighters").duplicate()
		var worst := 0.0
		for t in 40:
			Game.hp_frac = 1.0
			w.character.hp = 1000.0
			for fv in foes:
				if is_instance_valid(fv) and (fv as Fighter).alive:
					(fv as Fighter).alert(w.character)
					var fp: Vector3 = (fv as Fighter).global_position
					worst = maxf(worst, isl3.obstacle_depth(fp.x, fp.z, 0.2))
			await w._wait(0.25)
		var near := 0
		for fv in foes:
			if is_instance_valid(fv) and (fv as Fighter).alive and (fv as Fighter).global_position.distance_to(w.character.global_position) < 4.0:
				near += 1
		print("WALK đuổi ", spec, " lính=", foes.size(), " lại gần=", near, " lún sâu nhất=", snappedf(worst, 0.01), " người chơi lún=", snappedf(isl3.obstacle_depth(w.character.global_position.x, w.character.global_position.z, 0.2), 0.01))
		if worst > 0.25 or near == 0:
			bad += 1
		if fort != null:
			for fv in foes:
				if is_instance_valid(fv) and (fv as Fighter).alive:
					(fv as Fighter).hurt(9999.0, w.character, "sword")
			await w._wait(1.0)
			print("WALK chiếm ", spec, " state=", fort.state)
			if fort.state != "captured":
				bad += 1
	# Leo thang tháp canh của một trại lên tới sàn.
	var isl4: Island = w.islands[5]
	var hold: Array = []
	var cp4: Vector3 = isl4.camps[0]["pos"]
	for hd: Array in isl4.holds:
		if Vector2((hd[0] as Vector3).x - cp4.x, (hd[0] as Vector3).z - cp4.z).length() < 16.0:
			hold = hd
	w.player_ship.global_position = isl4.position + Vector3(isl4.extent(Vector2.RIGHT) + 60.0, 0, 0)
	w._do_land({"type": "beach", "island": isl4, "point": cp4})
	w._clear_island_fighters()
	var lp: Vector3 = hold[0]
	var tw := Vector3(cp4.x - lp.x, 0, cp4.z - lp.z).normalized()   # thang quay vào giữa trại
	var stand := lp + tw * 0.75
	var dir := -tw
	w.character.place(Vector3(stand.x, w.terrain_height(stand) + 0.1, stand.z), atan2(dir.x, dir.z))
	await w._wait(0.6)
	var started: bool = w.character._try_wall_start(dir, false)
	w.character.cam_yaw = atan2(-dir.x, -dir.z)
	Input.action_press("move_fwd")
	for t in 60:
		await w._wait(0.1)
		if w.character.level == "land":
			break
	await w._wait(0.4)
	Input.action_release("move_fwd")
	await w._wait(0.6)
	var up: float = w.character.global_position.y - w.terrain_height(w.character.global_position)
	print("WALK thang bám=", started, " cao=", snappedf(up, 0.1), " level=", w.character.level)
	if not started or up < 4.3:
		bad += 1
	print("WALK BAD ", bad)
	w.get_tree().quit()


## Loang ô 0,4 m từ `from`; trả số đích không tới được.
static func _reach(isl: Island, from: Vector3, goals: Dictionary, center: Vector3, limit: float, label: String) -> int:
	var cell := 0.4
	var o := Vector2(isl.position.x, isl.position.z)
	var c := Vector2(center.x, center.z) - o
	var start := Vector2i(((Vector2(from.x, from.z) - o - c) / cell).round())
	var seen := {start: true}
	var q: Array = [start]
	var head := 0
	while head < q.size():
		var at: Vector2i = q[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := at + d
			if seen.has(n) or Vector2(n).length() * cell > limit:
				continue
			if isl.clear_at(c + Vector2(n) * cell, 0.28):
				seen[n] = true
				q.append(n)
	var bad := 0
	for k: String in goals:
		var g: Vector3 = goals[k]
		var lg := Vector2(g.x, g.z) - o
		var gi := Vector2i(((lg - c) / cell).round())
		var ok := false
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				if seen.has(gi + Vector2i(dx, dz)):
					ok = true
		# Đích trên lưới phải trống hẳn (người / rương không lún vào đồ).
		var free := k.begins_with("rương") or isl.clear_at(lg, 0.25)
		if k.begins_with("rương"):
			free = isl.clear_at(lg, 0.5)
		if not ok or not free:
			bad += 1
			print("WALK ", label, " đích ", k, " tới được=", ok, " trống=", free)
	return bad


## GM_PART=ab: tắt từng phần ở cùng một góc máy để biết phần nào tốn khung hình (máy bận thì số tuyệt đối vô nghĩa,
## nên so xen kẽ trong cùng một lần chạy).
static func _ab(w: Node) -> void:
	var groups := {"mesh": [], "lua": [], "den": []}
	for isl: Island in w.islands:
		for n: Node in isl.find_children("*", "", true, false):
			if n is MeshInstance3D and str(n.name).begins_with("Camp"):
				groups["mesh"].append(n)
			elif n is CPUParticles3D or n is GPUParticles3D:
				groups["lua"].append(n)
			elif n is OmniLight3D:
				groups["den"].append(n)
	for k in 2:
		for g: String in groups:
			var shown: Array = (groups[g] as Array).filter(func(n: Node) -> bool: return (n as Node3D).visible)
			for n: Node in shown:
				(n as Node3D).visible = false
			print("AB tat_", g, " n=", shown.size(), " ", await w._measure())
			for n: Node in shown:
				(n as Node3D).visible = true
			print("AB du ", await w._measure())
