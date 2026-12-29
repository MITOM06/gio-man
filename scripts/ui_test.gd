extends RefCounted
## Kịch bản "hudshow": đi qua mọi màn hình giao diện, chụp ảnh (GM_SHOT) và kiểm tra bố cục.
## GM_UI=sail,port,... để chỉ chạy vài màn.

var w: Node
var hud: Node
var fails: Array = []


func _frames(n: int) -> void:
	for i in n:
		await w.get_tree().process_frame


func _wait(t: float) -> void:
	await w.get_tree().create_timer(t).timeout


func _want(id: String) -> bool:
	var only := OS.get_environment("GM_UI")
	return only == "" or id in only.split(",")


func _snap(id: String) -> void:
	await _frames(20)
	await w.call("_shot", id)


func _panel(id: String) -> void:
	if not _want(id.get_slice("_", 0)):
		return
	await _wait(0.5)
	await _snap(id)


func run(world: Node) -> void:
	w = world
	hud = w.hud
	Game.add_gold(2350)
	await _wait(1.0)
	var sh: Ship = w.player_ship
	sh.global_position = Vector3(600, 0, -600)
	sh.anchored = false
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	w.call("_enter_sail")
	if _want("sail"):
		await _wait(1.5)
		await _snap("sail")
		Game.say("Đã nhặt 120 vàng từ thùng trôi.")   # no-tr
		Game.say("Thuyền phó: \"Kéo hết buồm, gió đang thuận!\"")   # no-tr
		Game.say("Nhận được 12 gỗ, 4 vải bạt.")   # no-tr
		Game.say("Cảnh giới: có tàu lạ ở hướng Đông Bắc, treo cờ đen. Nên rung chuông trước khi nó áp sát.")   # no-tr
		await _wait(0.4)
		await _snap("toasts")
	if _want("help"):
		hud.set_help(true)
		await _wait(0.5)
		await _snap("help")
		hud.set_help(false)
	if _want("battle") or _want("plunder"):
		w.call("_spawn_enemy", true, "pirate")
		var foe: Ship = (w.enemies as Array).back()
		foe.global_position = sh.global_position + Vector3(90, 0, -60)
		foe.hp = foe.max_hp * 0.6
		w.call("toggle_combat")
		Game.notoriety = 2.0
		if _want("battle"):
			await _wait(2.0)
			await _snap("battle")
		for o: Node in (w.enemies as Array).duplicate():
			o.queue_free()
		w.enemies.clear()
		w.call("toggle_combat")
		Game.notoriety = 0.0
	if _want("deck"):
		w.call("_enter_deck", ShipLayout.helm_pos(sh.prof) + Vector3(0.9, 0, -3.0), 0.0)
		await _wait(1.5)
		await _snap("deck")
		w.call("_enter_sail")
	w.call("_do_land", {"type": "port", "island": w.islands[0]})
	await _wait(1.5)
	if _want("port"):
		await _snap("port")
	if _want("dialogue"):
		hud.show_dialogue("Chủ quán", ["Trông anh như người vừa qua một trận bão. Ngồi xuống đây, làm một cốc đã rồi nói chuyện làm ăn."])   # no-tr
		await _wait(0.5)
		await _snap("dialogue")
		hud.close_modal()
	if _want("shop"):
		hud.open_shop("Cảng Bình Minh")   # no-tr
		await _panel("shop")
		hud.close_modal()
	var pp: Node = hud.get("_port")
	for tab: String in ["market", "crew", "prisoners", "ship", "arms", "gear", "outfit", "fleet", "paint", "home"]:
		if not _want("tabs"):
			break
		hud.close_modal()
		pp.call("open", 0, "Cảng Bình Minh", tab, true)   # no-tr
		hud.set("modal", "port")
		await _wait(0.5)
		await _snap("tab_" + tab)
	hud.close_modal()
	if _want("mates"):
		for tab: String in ["mine", "shards", "tavern"]:
			hud.open_mates(true, 0, tab)
			await _wait(0.5)
			await _snap("mates_" + tab)
		hud.close_modal()
	if _want("letters"):
		Game.bottles.append(str(Bottles.LETTERS[0]["id"]))
		hud.open_letters()
		await _wait(0.5)
		await _snap("letters")
		hud.open_letter(str(Bottles.LETTERS[0]["id"]), ["+40 vàng"])   # no-tr
		await _wait(0.5)
		await _snap("letter")
		hud.close_modal()
	var qs: Object = w.get("quests")
	if _want("journal") and qs != null:
		var qd: Dictionary = qs.get("data")
		for kind: String in ["assassinate", "ship", "scout"]:
			(qd["board"] as Array).append(qs.call("make_contract", kind))
		hud.open_contracts(str(qs.call("_board_title")), qd["board"], func(_q: Dictionary) -> void: pass)
		await _wait(0.5)
		await _snap("contracts")
		hud.close_modal()
		hud.open_journal(qd["active"] + qd["board"], func(_q: Dictionary) -> void: pass)
		await _wait(0.5)
		await _snap("journal")
		hud.close_modal()
	if _want("map"):
		hud.toggle_map()
		await _wait(0.5)
		await _snap("map")
		hud.close_modal()
	if _want("plunder"):
		world.set("_plunder", {"reward": 1840, "faction": "navy", "nation": "dong_lam", "tier": 3})
		Game.notoriety = 3.4
		hud.open_plunder()
		await _wait(0.6)
		await _snap("plunder")
		hud.close_modal()
	if _want("pause"):
		hud.open_pause()
		await _frames(30)
		await _snap("pause")
		var sp: Control = hud.get("_settings_panel")
		(hud.get("_pause") as Control).visible = false
		sp.visible = true
		hud.set("modal", "settings")
		await _frames(30)
		await _snap("settings")
		hud.close_modal()
		await _frames(5)
	if _want("gun"):
		w.call("_enter_sail")
		sh.anchored = false
		var at: Vector3 = w.call("_gun_spot", 1, 0, 2.4)
		w.call("_enter_deck", at, 0.0)
		await _wait(0.5)
		w.call("man_gun", Vector2i(1, 0))
		await _wait(1.0)
		await _snap("gun")
		w.call("leave_gun")
	if _want("layout"):
		await _layout()
	print("HUDSHOW ", "OK" if fails.is_empty() else "FAIL " + ", ".join(fails))


## Bố cục: thông báo giới hạn, gộp trùng, không che giữa; các bảng không đè nhau ở 1280x720 và 1920x1080.
func _layout() -> void:
	hud.close_modal()
	w.call("_enter_sail")
	var feed: Control = hud.get("_feed")
	for res: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800)]:
		w.get_window().mode = Window.MODE_WINDOWED
		w.get_window().size = res
		await _frames(10)
		for i in 9:
			hud.toast("Thông báo thử số %s: tàu lạ ở hướng Đông Bắc, nên rung chuông trước khi nó áp sát." % "abcdefghi"[i])   # no-tr
		# Thông báo thật của trận đánh có thể đẩy dòng thử ra khỏi cột (gọn chỉ 2 dòng): bị chen thì thử lại.
		var merged := 0
		for go in 5:
			for i in 3:
				hud.toast("Câu lặp lại để gộp")   # no-tr
				await _wait(1.1)
			merged = (feed.get("items") as Array).filter(func(it: Dictionary) -> bool: return it.text == "Câu lặp lại để gộp" and int(it.n) >= 3).size()   # no-tr
			if merged == 1:
				break
		var at_check: Array = (feed.get("items") as Array).map(func(it: Dictionary) -> String: return "%s x%d" % [it.text, int(it.n)])
		hud.set_prompt("[F] Cập bến Cảng Bình Minh  ·  [R] Rời bánh lái")   # no-tr
		await _frames(20)
		var root: Control = hud.get("_root")
		var vs := root.size
		var items: Array = feed.get("items")
		_check(items.size() <= 4, "%s thông báo quá số (%d)" % [res, items.size()])   # no-tr
		if merged != 1:
			print("HUDSHOW cột lúc xét gộp: ", at_check)   # no-tr
		_check(merged == 1, "%s không gộp câu trùng" % res)   # no-tr
		var mid := Rect2(vs * Vector2(0.25, 0.18), vs * Vector2(0.5, 0.64))
		var boxes: Array = []
		for r: Rect2 in feed.call("rects"):
			_check(not r.intersects(mid), "%s thông báo che giữa %s" % [res, r])   # no-tr
			boxes.append(["feed", r])
		for n: String in ["_purse", "_status", "_compass", "_clock", "_tracker", "_help_chip", "_target", "_combat_label"]:
			var c: Control = hud.get(n)
			if c.visible:
				boxes.append([n, c.get_rect()])
		boxes.append(["minimap", Rect2(16, 16, hud.MINIMAP_SIZE, hud.MINIMAP_SIZE)])
		boxes.append(["_prompt", (hud.get("_prompt") as Control).call("content_rect")])
		for i in boxes.size():
			var a: Rect2 = boxes[i][1]
			_check(Rect2(Vector2.ZERO, vs).encloses(a), "%s %s lòi ra ngoài %s" % [res, boxes[i][0], a])   # no-tr
			for j in range(i + 1, boxes.size()):
				if boxes[i][0] != "feed" or boxes[j][0] != "feed":
					_check(not a.intersects(boxes[j][1]), "%s %s đè %s" % [res, boxes[i][0], boxes[j][0]])   # no-tr
		print("HUDSHOW res=", res, " canvas=", vs, " boxes=", boxes.size(), " toasts=", items.size())
		items.map(func(it: Dictionary) -> void: it.t = 100.0)
		await _wait(0.3)


func _check(ok: bool, what: String) -> void:
	if not ok and not fails.has(what):
		fails.append(what)
		print("HUDSHOW FAIL ", what)
