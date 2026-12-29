extends RefCounted
## AQ5: hải đồ. GM_SCENE=haido (hoặc treasure: chỉ phần kho báu). GM_PART = may | luu | tin | kho | phong | anh | fps, trống = hết.
## Phần "anh" chỉ chạy khi có GM_SHOT=<tên.png> (có cửa sổ).

static var bad := 0
static var w: Node
static var put: RefCounted


static func _ok(c: bool, what: String) -> void:
	print("HAIDO ", "OK   " if c else "FAIL ", what)
	if not c:
		bad += 1


static func run(world: Node, part := "") -> void:
	w = world
	bad = 0
	Game.toast.connect(func(s: String) -> void: print("HAIDO      | ", s))  # no-tr
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	for e: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e):
			(e as Node).queue_free()
	w.enemies.clear()
	put = (load("res://scripts/land_test.gd") as Script).new()
	put.world = w
	Settings.map_off = ["lanh_hai"]      # như người chơi mới; không ghi xuống đĩa
	w._enter_sail()
	await w._wait(0.5)
	for p: Array in [["may", _fog], ["luu", _save], ["tin", _learn], ["kho", _dig], ["phong", _zoom], ["anh", _shots], ["fps", _fps]]:
		if part == p[0] or part == "" and p[0] != "fps":
			_fresh()
			await (p[1] as Callable).call()
	print("HAIDO ", "OK" if bad == 0 else "FAIL %d lỗi" % bad)  # no-tr
	w.get_tree().quit()


## Như vừa bắt đầu chơi.
static func _fresh() -> void:
	Game.discovered = [str(w.islands[0].def["id"])]
	Game.sighted = []
	Game.viewpoints = []
	Game.wrecks = []
	Game.chests_opened = []
	Game.ruins = {}
	Game.frost = {}
	Game.places = []
	Game.map_pieces = 0
	Game.charts = Charts.blank()
	Game.fog = ChartFog.new()
	Charts.setup(w)


static func _fog() -> void:
	var fog: ChartFog = Game.fog
	var home: Vector3 = w.islands[0].position
	_ok(fog.seen(home.x, home.z) and fog.share() < 0.03, "chơi mới: quanh cảng nhà đã mở, cả hải đồ mới mở %.1f%%" % (fog.share() * 100.0))
	var named := ChartItems.collect(w).filter(func(it: Dictionary) -> bool: return not it["above"])
	_ok(named.size() > 0 and named.all(func(it: Dictionary) -> bool: return fog.seen(it["at"].x, it["at"].y)), "chỉ hiện %d dấu ở chỗ đã hết mây" % named.size())
	_ok(not ChartItems.collect(w).any(func(it: Dictionary) -> bool: return str(it["id"]).begins_with("ham_") and not fog.seen(it["at"].x, it["at"].y)), "hang chiến hạm trong mây không hiện")
	var s: Ship = w.player_ship
	var from := s.global_position
	var mid := Vector3(Game.WORLD_CENTER.x + 5200.0, from.y, Game.WORLD_CENTER.z - 2500.0)
	_ok(not fog.seen(mid.x, mid.z), "giữa biển xa còn mây")
	var ver := fog.ver
	for i in 21:
		s.global_position = mid + Vector3(i * 100.0, 0, 0)
		w.chart_keeper.tick()
	_ok(fog.ver > ver and fog.seen(mid.x, mid.z) and fog.seen(mid.x + 2000.0, mid.z + 700.0), "tàu chạy 2 km: mây tan dọc đường, cả hai bên")
	_ok(not fog.seen(mid.x + 1000.0, mid.z + 1500.0), "cách đường đi 1,5 km thì vẫn còn mây")
	var fresh: Dictionary = w.weather.get("cur")
	var old: Variant = fresh.get("fog", 0.0)
	fresh["fog"] = 1.0
	_ok(Charts.view_r(w) >= 500.0, "sương dày nhất tàu vẫn thấy bờ từ %d m" % int(Charts.view_r(w)))
	fresh["fog"] = old
	s.global_position = from
	var tw := {}
	for isl: Island in w.islands:
		if not isl.towers.is_empty() and not fog.seen(isl.position.x, isl.position.z):
			tw = isl.towers[0]
			break
	var n := fog.opened
	w.sight_from(tw["top"], w.SIGHT_TOWER)
	_ok(fog.opened - n > 800, "leo đài quan sát mở thêm %d ô (%.1f km²)" % [fog.opened - n, (fog.opened - n) * 0.0225])


static func _save() -> void:
	Game.fog.reveal(9000.0, 5000.0, 2000.0)
	for i in 5:
		Charts.learn(w, "nha")
	Charts.dig(Charts.places.keys()[0])
	Charts.hear_hoard(w, "manh")
	var before := Game.save_data()
	var raw := JSON.stringify(before)
	var was := [Game.fog.opened, str(Game.fog.encode()), JSON.stringify(Game.charts)]
	print("HAIDO      mây trong save: %d ký tự" % str(was[1]).length())  # no-tr
	Game.fog = ChartFog.new()
	Game.charts = Charts.blank()
	Game.apply_save(JSON.parse_string(raw))
	_ok(Game.fog.opened == was[0] and Game.fog.encode() == was[1] and not Game.fog.legacy, "lưu rồi nạp: mây y nguyên (%d ô)" % Game.fog.opened)
	_ok(JSON.stringify(Game.charts) == was[2], "lưu rồi nạp: manh mối y nguyên")
	# Save của bản trước AQ5.
	var d: Dictionary = JSON.parse_string(raw)
	d.erase("fog")
	d.erase("charts")
	var ports: Array = (w.islands as Array).filter(func(i: Island) -> bool: return i.has_port).slice(0, 4)
	d["discovered"] = ports.map(func(i: Island) -> String: return str(i.def["id"]))
	var wild: Island = Treasure.wild(w.islands)[0]
	var spot := Treasure.site(wild)
	d["map_spot"] = spot
	d["map_pieces"] = 2
	Game.apply_save(d)
	Charts.setup(w)
	_ok(ports.all(func(i: Island) -> bool: return Game.fog.seen(i.pier_end.x, i.pier_end.z)), "save cũ: %d cảng đã ghé đều hết mây, mở %.1f%%" % [ports.size(), Game.fog.share() * 100.0])
	_ok(Charts.state("kho_cu") == Charts.HEARD and Game.map_pieces == 2, "save cũ: kho đang chờ đào vẫn còn ở %s" % Charts.where("kho_cu"))
	d["fog"] = 12
	d["charts"] = {"heard": [1], "dug": "x", "found": {}, "extra": {"kho_x0": 3}}
	d["map_spot"] = "hỏng"
	Game.apply_save(d)
	Charts.setup(w)
	_ok(Charts.known().filter(func(id: String) -> bool: return Charts.has_clue(id)).is_empty(), "save hỏng vẫn nạp được")
	Game.apply_save(before)


static func _learn() -> void:
	var total := Charts.places.size()
	var kinds := {}
	for id: String in Charts.places:
		var k := "%s hạng %d" % [Charts.places[id]["kind"], Charts.places[id]["rank"]]  # no-tr
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("HAIDO      ", total, " nơi: ", kinds)
	var mean := {}
	for src: String in Charts.SOURCES:
		var sum := 0.0
		for i in 400:
			sum += int(Charts.places[Charts._choose(src)]["rank"])
		mean[src] = snappedf(sum / 400.0, 0.01)
	_ok(mean["nha"] < mean["nha_giau"] and mean["tau"] < mean["thuyen_truong"], "nguồn xịn chỉ chỗ xịn hơn, hạng trung bình: %s" % mean)
	var seen_ids := {}
	var got := 0
	while got < 500:
		var before := Charts.known()
		var line := Charts.learn(w, ["nha", "nha_giau", "tau", "thuyen_truong"][got % 4])
		if line == "":
			break
		got += 1
		if got <= 4:
			print("HAIDO      ", line)
		for id2: String in Charts.known():
			if not before.has(id2):
				seen_ids[id2] = true
	_ok(got == total and seen_ids.size() == total, "learn chỉ đủ %d nơi, không trùng, rồi trả chuỗi rỗng" % got)
	_ok(Charts.learn(w, "nha") == "", "hỏi nữa vẫn rỗng")
	for p: int in 3:
		w.maybe_map_piece(1.0)
	_ok(Game.map_pieces == 0 and Charts.state("kho_x0") == Charts.HEARD, "biết hết rồi, ghép 3 mảnh thì ra kho mới")
	_ok(Charts.known().all(func(id: String) -> bool: return Charts.state(id) == Charts.HEARD and Charts.title(id) != "" and Charts.where(id) != ""), "nơi nào cũng có tên và lời tả")
	for id3: String in Charts.places:
		if Charts.places[id3]["kind"] == "kho":
			var isl: Island = Charts.places[id3]["isl"]
			var at: Vector2 = Charts.places[id3]["at"]
			var h := isl.height_at(at.x, at.y)
			if h < 2.0 or Charts.ring_center(id3).distance_to(at) > Treasure.CIRCLE:
				_ok(false, "%s nằm sai chỗ (cao %.1f m)" % [id3, h])


static func _dig() -> void:
	w._do_land({"type": "port", "island": w.islands[0]})
	await w._wait(1.0)
	w.mode = w.Mode.FOOT
	w.character.set_active(true)
	w.character.hp = 99999.0
	var hoards := Charts.places.keys().filter(func(id: String) -> bool: return Charts.places[id]["kind"] == "kho")
	print("HAIDO      %d kho có sẵn" % hoards.size())  # no-tr
	var n := 0
	for id: String in (hoards if OS.get_environment("GM_SHOT") == "" else hoards.slice(0, 4)):
		var at: Vector2 = Charts.places[id]["at"]
		var isl: Island = Charts.places[id]["isl"]
		if isl is BigIsle:
			(isl as BigIsle).ensure_built()
		await put._put(Vector3(at.x + 5.0, isl.height_at(at.x + 5.0, at.y) + 0.3, at.y), Vector3(at.x, 0, at.y))
		for t in 20:                       # máy quay còn đang đuổi theo người
			w.chart_keeper.tick()
			if w.chart_keeper.signs.has(id):
				break
			await w._wait(0.2)
		if not isl.clear_at(at - Vector2(isl.position.x, isl.position.z), 1.0) or not w.chart_keeper.signs.has(id):
			_ok(false, "%s: dấu bị vật khác lấn hoặc chưa dựng" % id)
			continue
		n += 1
		if n <= 4:
			await _look(at, isl, "dau%d" % n)
	_ok(n == hoards.size() or OS.get_environment("GM_SHOT") != "", "%d kho đều có dấu ngoài đời, không vướng cây đá nhà cửa" % n)
	# Chưa có manh mối nào mà vẫn đào được.
	Game.charts = Charts.blank()
	var id2: String = hoards[0]
	var at2: Vector2 = Charts.places[id2]["at"]
	var isl2: Island = Charts.places[id2]["isl"]
	var y := isl2.height_at(at2.x, at2.y)
	await put._put(Vector3(at2.x, y + 0.4, at2.y), Vector3(at2.x + 5.0, 0, at2.y))
	await w._wait(0.6)
	for t2 in 20:
		if w.chart_keeper.signs.has(id2):
			break
		await w._wait(0.2)
	await put._put(Vector3(at2.x, y + 0.4, at2.y), Vector3(at2.x + 5.0, 0, at2.y))
	await w._wait(0.4)
	_ok(w.character.global_position.y > y + 0.05 and w.character.global_position.y < y + 0.45, "đứng lên ụ đất không lún (cao hơn nền %.2f m)" % (w.character.global_position.y - y))
	await put._put(Vector3(at2.x + 2.2, isl2.height_at(at2.x + 2.2, at2.y) + 0.2, at2.y), Vector3(at2.x, 0, at2.y))
	for f: Variant in w._island_fighters:
		if is_instance_valid(f):
			(f as Node).queue_free()
	await w._wait(0.6)
	_ok(Charts.state(id2) == Charts.FOUND and not Charts.has_clue(id2), "lại gần thấy đất mới xới: ghi là đã tìm ra dù chưa có manh mối")
	var opt: Dictionary = w._foot_opt
	_ok(str(opt.get("type", "")) == "dig", "có lời mời đào: %s" % opt.get("text", "không có"))  # no-tr
	var gold := Game.gold
	HandDeed.instant = false
	w._interact()
	for i in 40:
		await w._wait(0.2)
		if Charts.state(id2) == Charts.DONE:
			break
	_ok(Charts.state(id2) == Charts.DONE and Game.gold > gold, "đào không cần manh mối: +%d vàng" % (Game.gold - gold))
	_ok(Vector2(w.character.global_position.x, w.character.global_position.z).distance_to(at2) > 0.9 and Vector2(w.character.global_position.x, w.character.global_position.z).distance_to(at2) < 1.6, "bước tới sát mép hố mới đào, cách %.2f m" % Vector2(w.character.global_position.x, w.character.global_position.z).distance_to(at2))
	await w._wait(1.6)
	var chest: Node3D = w.chart_keeper.signs[id2]["chest"]
	_ok(is_instance_valid(chest) and ChestAct.angle(chest) < -1.0, "hòm trồi lên, nắp đã mở")
	await _look(at2, isl2, "dao")
	await w._wait(0.4)
	_ok(w._foot_opt.get("type", "") != "dig", "đào xong thì hết lời mời đào")
	var found := false
	for i2 in 300:
		var line := Charts.learn(w, "nha")
		if Charts.has_clue(id2):
			found = true
			break
		if line == "":
			break
	_ok(found and bool(Game.charts["heard"][id2]["late"]) and Charts.state(id2) == Charts.DONE, "manh mối tới sau: %s" % Charts.origin(id2))
	_ok(not ChartItems.collect(w).any(func(it: Dictionary) -> bool: return it["id"] == id2 and it["icon"] == "vong"), "nơi đã giải không khoanh vùng dắt đi lại")


static func _zoom() -> void:
	var chart: SeaChart = w.hud._map
	w._enter_sail()
	Game.fog.reveal_all()
	for isl: Island in w.islands:
		if not Game.discovered.has(str(isl.def["id"])):
			Game.discovered.append(str(isl.def["id"]))
	for i in 25:
		Charts.learn(w, "tau")
	w.hud.toggle_map()
	await w._wait(0.4)
	var v := chart.view
	_ok(v.size.x * v.size.y > 0.80 * chart.size.x * chart.size.y, "hải đồ chiếm %d%% màn hình" % int(100.0 * v.size.x * v.size.y / (chart.size.x * chart.size.y)))
	v.look_at_world(v.ship_at(), 3.0, true)
	var px := v.size * Vector2(0.62, 0.41)
	var spot := v.to_world(px)
	for i2 in 4:
		v.wheel(px, true, true)
	var e1 := v.to_px(spot).distance_to(px)
	for i3 in 3:
		v.wheel(px, false, true)
	_ok(e1 < 0.6 and v.to_px(spot).distance_to(px) < 0.6, "phóng quanh con trỏ: điểm dưới chuột lệch %.2f px" % maxf(e1, v.to_px(spot).distance_to(px)))
	for i4 in 30:
		v.wheel(px, false, true)
	_ok(absf(v.zoom - 1.0) < 0.01, "thu nhỏ hết cỡ thấy trọn hải đồ")
	for z: float in [1.0, 1.6, 2.6, 4.0, 7.0, 12.0]:
		v.look_at_world(v.ship_at(), z, true)
		v.layout()
		var hit := 0
		for a in v.texts.size():
			for b in range(a + 1, v.texts.size()):
				if (v.texts[a]["rect"] as Rect2).intersects(v.texts[b]["rect"]):
					hit += 1
		_ok(hit == 0, "phóng %.1f: %d dấu, %d tên, %d chỗ chữ đè chữ" % [z, v.shown.size(), v.texts.size(), hit])
	# Kéo bằng chuột rồi đặt điểm đến ở mấy mức phóng, qua đúng đường sự kiện chuột.
	var sea := v.ship_at()
	for r: float in [500.0, 900.0, 1400.0, 2000.0]:
		for a2 in 16:
			var q := v.ship_at() + Vector2.from_angle(TAU * a2 / 16.0) * r
			if w.is_open_sea(Vector3(q.x, 0, q.y), 250.0):
				sea = q
	for z2: float in [2.0, 6.0, 12.0]:
		v.look_at_world(sea, z2, true)
		var c0 := v.center
		_mouse(v, v.size * 0.5, MOUSE_BUTTON_LEFT, true)
		_move(v, v.size * 0.5 + Vector2(60, 25), Vector2(60, 25))
		_move(v, v.size * 0.5 + Vector2(90, 40), Vector2(30, 15))
		_mouse(v, v.size * 0.5 + Vector2(90, 40), MOUSE_BUTTON_LEFT, false)
		var moved := (c0 - v.center) / v.mpp()
		w.clear_course()
		_mouse(v, v.to_px(sea), MOUSE_BUTTON_RIGHT, true)
		await w._wait(0.1)
		var goal: Variant = w.course_goal
		var off := 1e9 if goal == null else Vector2((goal as Vector3).x, (goal as Vector3).z).distance_to(sea)
		_ok(moved.distance_to(Vector2(90, 40)) < 1.0 and off < 80.0, "phóng %.0f: kéo đúng theo chuột, điểm đến lệch %.0f m" % [z2, off])
	w.clear_course()
	w.hud.close_modal()
	_ok(not chart.visible and w.hud.modal == "", "đóng hải đồ")


static func _mouse(v: ChartView, at: Vector2, b: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = b as MouseButton
	e.pressed = down
	v._gui_input(e)


static func _move(v: ChartView, at: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.relative = rel
	v._gui_input(e)


## Máy quay cách dấu kho vài mét, nhìn xuống.
static func _look(at: Vector2, isl: Island, tag: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var before := w.get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	w.add_child(cam)
	var p := Vector3(at.x, isl.height_at(at.x, at.y), at.y)
	cam.global_position = p + Vector3(-2.6, 2.3, 3.0)
	cam.look_at(p + Vector3(0, 0.25, 0))
	cam.fov = 55.0
	cam.current = true
	w.hud._hudg.modulate.a = 0.0
	await w._wait(1.2)
	await w._shot(tag)
	w.hud._hudg.modulate.a = 1.0
	before.current = true
	cam.queue_free()
	await w._wait(0.2)


## Hải đồ mở có nặng không (chạy -w lúc máy rảnh, GM_PART=fps).
static func _fps() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	w._enter_sail()
	await w._wait(2.0)
	print("HAIDO fps dong      ", await w._measure())  # no-tr
	w.hud.toggle_map()
	await w._wait(1.0)
	print("HAIDO fps mo, may   ", await w._measure())  # no-tr
	for isl: Island in w.islands:
		Game.fog.reveal(isl.position.x, isl.position.z, isl.bound + 3000.0)
	await w._wait(1.0)
	print("HAIDO fps mo, tan   ", await w._measure())  # no-tr
	w.hud.close_modal()


static func _shots() -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	var chart: SeaChart = w.hud._map
	var v := chart.view
	w._enter_sail()
	w.player_ship.global_transform = w.mooring_for(w.islands[0], w.player_ship)
	await w._wait(0.6)
	await w._shot("nho_moi")
	w.hud.toggle_map()
	await w._wait(1.0)
	await w._shot("moi")
	w.hud.close_modal()
	# Giữa cuộc chơi: ghé năm cảng, có vài tin, đã xong vài nơi.
	var ports: Array = (w.islands as Array).filter(func(i: Island) -> bool: return i.has_port)
	var last: Island = w.islands[0]
	for isl: Island in ports.slice(0, 6):
		if not Game.discovered.has(str(isl.def["id"])):
			Game.discovered.append(str(isl.def["id"]))
		Game.fog.reveal(isl.position.x, isl.position.z, isl.bound + 1100.0)
		Game.fog.reveal_line(Vector2(last.position.x, last.position.z), Vector2(isl.position.x, isl.position.z), 850.0)
		last = isl
	Charts.saw(w.islands[0].position, w.SIGHT_TOWER)
	for i in 7:
		Charts.learn(w, ["nha", "tau", "nha_giau"][i % 3])
	var near := Charts.places.keys().filter(func(id: String) -> bool: return Game.fog.seen(Charts.places[id]["at"].x, Charts.places[id]["at"].y))
	for j in mini(6, near.size()):
		if Charts.places[near[j]]["kind"] == "kho":
			Charts.dig(near[j])
		elif j % 2 == 0:
			Charts.mark_found(near[j])
	Game.map_pieces = 1
	w.hud.toggle_map()
	await w._wait(0.7)
	await w._shot("tan")
	await w._wait(2.0)
	await w._shot("giua")
	chart.show_log(true)
	v.picked = Charts.known()[0]
	v.look_at_world(v.ship_at(), 5.0, true)
	SeaChart.wide = true
	chart._fill_strip()
	await w._wait(0.6)
	await w._shot("so")
	chart.show_log(false)
	SeaChart.wide = false
	chart._fill_strip()
	for isl2: Island in w.islands:
		if not Game.discovered.has(str(isl2.def["id"])):
			Game.discovered.append(str(isl2.def["id"]))
	Game.fog.reveal_all()
	for z: Array in [[1.0, "het1"], [2.6, "het2"], [7.0, "het3"]]:
		v.look_at_world(v.ship_at(), z[0], true)
		v.refresh()
		await w._wait(0.6)
		await w._shot(z[1])
	w.hud.close_modal()
