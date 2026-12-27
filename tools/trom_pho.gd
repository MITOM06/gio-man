extends RefCounted
## AM2: FPS khi đứng giữa phố và đi dọc phố. Không dùng gì của burglary.gd, để chép sang bản cũ mà so trước / sau.
## Dòng GIA đếm lượt vẽ, tam giác, bộ nhớ hình (không cần máy yên); dòng PHO là FPS (chỉ đúng khi máy yên).
## Chạy: GM_NOSAVE=1 GM_SCENE=trom GM_PART=pho tools/run.sh 300 <log> -w --resolution 1920x1080 --disable-vsync --path .

static func run(w: Node) -> void:
	w._general_t = 1e9
	w._sea_t = 1e9
	w._spawn_t = 1e9
	Game.notoriety = 0.0
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for e_v: Variant in w.enemies.duplicate():
		(e_v as Node).queue_free()
	w.enemies.clear()
	w._enter_sail()
	w._do_land({"type": "port", "island": w.islands[0]})
	await w._wait(1.0)
	w.mode = w.Mode.FOOT
	var list: Array = w.islands.filter(func(i: Island) -> bool: return i.walk_pts.size() > 6)
	list.sort_custom(func(a: Island, b: Island) -> bool: return a.walk_pts.size() > b.walk_pts.size())
	list = list.slice(0, 3)
	if not list.has(w.islands[0]):
		list.append(w.islands[0])
	var ch: PlayerCharacter = w.character
	var all: Array = []
	for isl: Island in list:
		if isl.walk_pts.is_empty():
			continue
		var pts: Array = isl.walk_pts.duplicate()
		var mid := isl.walk_center
		pts.sort_custom(func(a: Variant, b: Variant) -> bool: return _v2(a).distance_to(mid) < _v2(b).distance_to(mid))
		var ms: Array = []
		var cost := [0.0, 0.0, 0.0]        # lượt vẽ, tam giác, số vật; trung bình 24 hướng nhìn mỗi chỗ
		var seen := 0
		for k in mini(3, pts.size()):
			var a := _v2(pts[k * 2 if pts.size() > 6 else k])
			var p := isl.global_position + Vector3(a.x, 0, a.y)
			p.y = w.terrain_height(p) + 0.3
			ch.place(p, float(k) * 2.1)
			await w._wait(5.0)
			for i in 24:
				ch.set("cam_yaw", TAU * i / 24.0)
				await w.get_tree().process_frame
				await RenderingServer.frame_post_draw
				cost[0] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				cost[1] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				cost[2] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
				seen += 1
			var t := 0.0
			while t < 5.0:
				ch.look(3.0, 0.0)
				await w.get_tree().process_frame
				var d := w.get_process_delta_time()
				t += d
				ms.append(d * 1000.0)
		print("GIA ", isl.def.get("id", ""), " ve=", roundi(cost[0] / seen), " tam_giac=", roundi(cost[1] / seen / 1000.0), "k vat=", roundi(cost[2] / seen),
			" bo_nho_hinh=", roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), "MB anh=", roundi(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
			"MB dem=", roundi(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0), "MB nut=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))   # no-tr
		ms.sort()
		var sum := 0.0
		for v: float in ms:
			sum += v
		all.append(1000.0 * ms.size() / sum)
		print("PHO ", isl.def.get("id", ""), " fps=", snappedf(all[-1], 0.1), " p95=", snappedf(ms[int(ms.size() * 0.95)], 0.1), " p99=", snappedf(ms[int(ms.size() * 0.99)], 0.1), " max=", snappedf(ms[-1], 0.1))   # no-tr
	var s := 0.0
	for v: float in all:
		s += v
	print("PHO TB fps=", snappedf(s / all.size(), 0.1))   # no-tr


static func _v2(p: Variant) -> Vector2:
	return p if p is Vector2 else (Vector2((p as Vector3).x, (p as Vector3).z) if p is Vector3 else Vector2.ZERO)
