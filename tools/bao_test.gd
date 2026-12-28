extends RefCounted
## GM_SCENE=bao (có cửa sổ): khung hình dài trong bão là do đâu. Mỗi khung dài hơn GM_DAI ms (mặc định 40) in ra lúc nào, vừa có gì,
## máy phải dịch bao nhiêu pipeline (lần đầu thấy một vật liệu). Chạy với HOME là thư mục tạm mới = người chơi vừa cập nhật bản.
## In "BAO OK" nếu từ lúc bão nổi không khung nào quá 100 ms.

const PIPE := {"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, "surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, "canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"spec": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION}


static func _pipes() -> Dictionary:
	var out := {}
	for k: String in PIPE:
		out[k] = RenderingServer.get_rendering_info(PIPE[k])
	return out


static func run(w: Node) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	w._general_t = 1e9
	w._sea_t = 1e9
	w._spawn_t = 1e9
	var sh: Ship = w.player_ship
	for e_v: Variant in w.enemies.duplicate():
		(e_v as Node).queue_free()
	w.enemies.clear()
	w._enter_sail()
	sh.global_position = Vector3(600, 0, -1200)
	sh.anchored = true
	w.weather.call("set_state", "clear", true)
	await w._wait(6.0)
	var worst := 0.0
	var born: Array = []      # vật vừa hiện: [lúc nào, tên]
	w.get_tree().node_added.connect(func(n: Node) -> void:
		if n is VisualInstance3D or n is Control:
			born.append([Time.get_ticks_usec(), "%s<%s" % [n.name, n.get_parent().name if n.get_parent() != null else &"?"]])
			if born.size() > 400:
				born.pop_front())
	var steps := [["yen", 4.0], ["bao", float(OS.get_environment("GM_CHO") if OS.has_environment("GM_CHO") else "50")], ["voi_rong", 8.0], ["song_lon", 14.0], ["bao_tiep", 20.0]]
	for st: Array in steps:
		match str(st[0]):
			"bao":
				w.weather.call("set_state", "storm")      # trời đổi dần như lúc chơi; ép đổi tức thì thì trời phải vẽ lại trọn, khựng 240 ms
			"voi_rong":
				w.spawn_spout(sh.global_position + Vector3(60, 0, -40))
			"song_lon":
				w.spawn_wave(Vector3(1, 0, 0))
		var t0 := Time.get_ticks_usec()
		var last := t0
		var was := _pipes()
		var first := was
		var top := 0.0
		while last - t0 < float(st[1]) * 1e6:
			await w.get_tree().process_frame
			sh.hp = sh.max_hp      # chìm là phải dựng lại cảng, không phải chuyện của bão
			var now := Time.get_ticks_usec()
			var ms := (now - last) / 1000.0
			last = now
			var p := _pipes()
			if ms > float(OS.get_environment("GM_DAI") if OS.has_environment("GM_DAI") else "40"):
				var d := {}
				for k: String in p:
					if p[k] != was[k]:
						d[k] = p[k] - was[k]
				print("BAO dai %s +%.2f s: %.0f ms, process %.0f, pipeline %s" % [st[0], (now - t0) / 1e6, ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, d])  # no-tr
				var near := born.filter(func(b: Array) -> bool: return int(b[0]) > now - 400000)
				print("   vua hien (%d): %s" % [near.size(), str(near.slice(-12).map(func(b: Array) -> String: return b[1])).left(500)])  # no-tr
			was = p
			top = maxf(top, ms)
		var sum := {}
		for k: String in was:
			sum[k] = was[k] - first[k]
		print("BAO %-9s nang nhat %.0f ms, pipeline %s" % [st[0], top, sum])  # no-tr
		if str(st[0]) != "yen":
			worst = maxf(worst, top)
	print("BAO OK" if worst < 100.0 else "BAO FAIL %.0f ms" % worst)  # no-tr
