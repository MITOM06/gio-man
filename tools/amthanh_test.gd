extends RefCounted
## AQ4: âm thanh. GM_SCENE=amthanh. Kiểm bằng số: tên gọi có file, nhạc đúng tình huống, kênh không tràn, bước chân đúng mặt đất.

static var bad := 0


static func _ok(c: bool, what: String) -> void:
	print("AMTHANH ", "OK    " if c else "FAIL  ", what)     # no-tr
	if not c:
		bad += 1


## Mọi tên tiếng viết trong lời gọi Sfx.play(...) / say.call(...) ở scripts/.
static func _names() -> Dictionary:
	var out := {}
	var lit := RegEx.create_from_string("(==|!=|begins_with\\(|[\\w\\)\\]]\\[|get\\()? *\"([a-z][a-z_0-9]*)\"")
	for f: String in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f == "sfx.gd":
			continue
		var s := FileAccess.get_file_as_string("res://scripts/" + f)
		for head: String in ["Sfx.play(", "say.call("]:
			var i := s.find(head)
			while i >= 0:
				var a := i + head.length()
				var depth := 0
				var j := a
				var in_str := false
				while j < s.length():
					var c := s[j]
					if c == "\"":
						in_str = not in_str
					elif not in_str:
						if c in ["(", "[", "{"]:
							depth += 1
						elif c in [")", "]", "}"]:
							depth -= 1
						if depth < 0 or (c == "," and depth == 0):
							break
					j += 1
				for m: RegExMatch in lit.search_all(s.substr(a, j - a)):
					if m.get_string(1) == "":
						out[m.get_string(2)] = f
				i = s.find(head, j)
	return out


static func run(w: Node) -> void:
	bad = 0
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 11.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	w.enemies.clear()
	var me: Ship = w.player_ship
	var amb: Node = w.ambience

	# 1. Tên có file.
	var used := _names()
	var none: Array = used.keys().filter(func(n: String) -> bool: return not Sfx.has(n))
	_ok(used.size() > 70 and none.is_empty(), "%d tên tiếng gọi trong code đều có file; thiếu: %s" % [used.size(), none.map(func(n: String) -> String: return n + "@" + str(used[n]))])
	var promised := ["plank_set", "plank_step", "ladder_step", "fish_alert", "map_open", "map_reveal", "rare_loot", "armory", "bounty"]
	_ok(promised.all(func(n: String) -> bool: return Sfx.has(n)), "các tên hẹn với phiên khác đều có")
	_ok(Sfx.NAMES.all(func(n: String) -> bool: return Sfx.has(n)), "mọi tên trong Sfx.NAMES (%d) đều nạp được" % Sfx.NAMES.size())
	var tracks: Array = []
	for c: String in amb.TRACKS:
		tracks.append_array(amb.TRACKS[c])
	_ok(tracks.all(func(t: String) -> bool: return t in Sfx.MUSIC and ResourceLoader.exists("res://audio/%s.ogg" % t)), "%d bài nhạc đều có file" % tracks.size())
	_ok((amb._players as Dictionary).size() == (amb.LOOPS as Dictionary).size(), "%d âm nền đều nạp được" % (amb.LOOPS as Dictionary).size())
	print("AMTHANH       nạp hiệu ứng %.0f ms, %.1f MB" % [Sfx.load_ms, Sfx.load_mb])     # no-tr

	# 2. Cá không kêu như lính.
	var fishy := []
	for f: String in ["hunt", "hunt_swim", "hunt_scenes", "big_fish", "sea_beast", "shark"]:
		if FileAccess.get_file_as_string("res://scripts/%s.gd" % f).contains("Sfx.play(\"alert\""):
			fishy.append(f)
	_ok(fishy.is_empty(), "săn cá không dùng tiếng địch phát hiện %s" % [fishy])

	# 3. Nhạc theo tình huống. Tắt _process của ambience, hỏi thẳng wanted().
	w.call("_enter_sail")
	for k in 4000:
		var at := Vector3(randf_range(-4500, 4500), 0, randf_range(-4500, 4500))
		if w.is_open_sea(at, 700.0) and Legends.LIST.values().all(func(q: Dictionary) -> bool: return (q["pos"] as Vector2).distance_to(Vector2(at.x, at.z)) > 2600.0):
			me.global_position = at
			break
	await w.call("_wait", 0.5)
	amb.set_process(false)
	var say := func(tag: String, want: String) -> void:
		var got := str(amb.wanted(amb.targets()))
		_ok(got == want, "%s -> %s (chọn %s)" % [tag, want, got])
	amb.set("_combat_t", 0.0)
	say.call("ra khơi", "sea")
	var st := Waves.storm
	Waves.storm = 0.9
	say.call("bão", "storm")
	Waves.storm = st
	amb.set("_combat_t", 8.0)
	say.call("hải chiến", "combat")
	w._boarding = {"t": 0.0}
	say.call("áp mạn", "board")
	w._boarding = {}
	var hp := me.hp
	me.hp = me.max_hp * 0.2
	say.call("tàu mình sắp chìm", "climax")
	me.hp = hp
	say.call("vừa qua đỉnh: giữ bài", "climax")
	amb.set("_peak_t", 0.0)
	var foe: Ship = w.call("_spawn_enemy", true, "pirate", me.global_position + Vector3(150, 0, 0))
	foe.global_position = me.global_position + Vector3(150, 0, 0)
	foe.set_meta("legend", "thu")
	say.call("gặp tàu trùm", "boss")
	foe.remove_meta("legend")
	w.enemies.erase(foe)
	foe.queue_free()
	amb.set("_peak_t", 0.0)
	amb.set("_combat_t", 0.0)
	var hs: Halls = w.halls
	var walk: bool = w.character.active
	w.character.active = true
	var on: Variant = w.character.ship
	w.character.ship = null
	hs.homes.here = {"id": "thu"}
	say.call("trong nhà người ta", "stealth")
	hs.homes.here = {}
	amb.set("_sneak_t", 0.0)
	w.character.ship = on
	w.character.active = walk
	hs.inn.here = {"id": "thu"}
	say.call("trong quán rượu", "tavern")
	hs.inn.here = {}

	# 4. Đánh xong: thắng -> nhạc thắng -> nghỉ nghe biển -> nhạc biển.
	var seq: Array = []
	var tick := func(n: int) -> void:
		for i in n:
			amb.call("_pick_music", amb.targets())
			var c := str(amb.debug.cat) + ("(nghỉ)" if str(amb.debug.music) == "" else "")
			if seq.is_empty() or seq[-1] != c:
				seq.append(c)
	w._force_alarm = true
	w.in_combat = true
	tick.call(2)
	w.in_combat = false
	w._force_alarm = false
	Game.sunk_count += 1
	tick.call(170)
	Game.sunk_count -= 1
	_ok(seq == ["combat", "victory", "sea(nghỉ)", "sea"], "trình tự sau trận: %s" % " > ".join(seq))
	var last := ""
	var twice := 0
	var seen := {}
	for i in 40:
		var t := str(amb.call("_next", "sea"))
		twice += int(t == last)
		seen[t] = true
		last = t
	_ok(twice == 0 and seen.size() == 5, "40 lượt nhạc biển: %d bài, %d lần lặp liền nhau" % [seen.size(), twice])

	# AR3: âm nền chợ ghép hai máy: 120 giây (tính bằng bước), lượt vào chỗ khác nhau, tổng công suất không hụt.
	var pa: AudioStreamPlayer = amb._players["market"]
	var pb: AudioStreamPlayer = amb._mix["market"]["b"]
	var turns: Array = []
	var was: bool = amb._mix["market"]["on_b"]
	var gap := 0.0
	var low := 1e9
	var high := -1e9
	for i in 3600:
		amb._blend("market", 0.0, 1.0 / 30.0)
		gap += 1.0 / 30.0
		var pw := linear_to_db(sqrt(pow(db_to_linear(pa.volume_db), 2.0) + pow(db_to_linear(pb.volume_db), 2.0)))
		low = minf(low, pw)
		high = maxf(high, pw)
		if bool(amb._mix["market"]["on_b"]) != was:
			was = not was
			turns.append(snappedf(gap, 0.1))
			gap = 0.0
	_ok(turns.size() >= 12 and turns.max() - turns.min() > 1.5 and low > -5.0 and high < 0.6, "âm nền chợ %.1f s một vòng: %d lượt trong 120 s, dài %s..%s s, to nhỏ %.1f..%.1f dB" % [pa.stream.get_length(), turns.size(), turns.min(), turns.max(), low, high])

	# 5. Nạp bài nhạc nặng nhất mất bao lâu; chuyển bài gối nhau; hết bài đo được.
	Sfx._music_cache.clear()
	var t0 := Time.get_ticks_usec()
	var m0 := OS.get_static_memory_usage()
	Sfx.music("music_storm", 0.4, false)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_ok(Sfx.music_left() > 200.0, "nạp music_storm %.1f ms, %.1f MB, còn %.0f s" % [ms, (OS.get_static_memory_usage() - m0) / 1048576.0, Sfx.music_left()])
	Sfx.music("music_sea", 0.4, false)
	Sfx.music("music_board", 0.4, true)
	_ok(Sfx._music_cache.size() <= 2 and Sfx.music_left() == INF, "chỉ giữ 2 bài trong bộ nhớ; bài lặp báo INF")

	# 6. Kênh: một trận rất lớn trong một khung hình.
	Sfx.listener = Vector3.ZERO
	Sfx.stolen = 0
	Sfx.peak_busy = 0
	for i in 60:
		var p := Vector3(randf_range(-150, 150), 0, randf_range(-150, 150))
		for n: String in ["cannon", "hit", "splash_big", "wood_break", "step_wood", "sword_clash", "hurt", "musket"]:
			Sfx.play(n, p)
	Sfx.play("alert", null)
	Sfx.play("fish_alert", null)
	var by := {}
	for i in Sfx.POOL:
		if (Sfx._players[i] as AudioStreamPlayer).playing:
			by[Sfx._what[i]] = int(by.get(Sfx._what[i], 0)) + 1
	_ok(by.has("alert") and by.has("fish_alert") and by.has("cannon"), "480 tiếng một khung: báo động và pháo vẫn còn kênh %s" % [by])
	_ok(by.values().max() <= Sfx.MAX_SAME and Sfx.peak_busy <= Sfx.POOL and Sfx._players.size() == Sfx.POOL, "không tiếng nào quá %d kênh, bận nhiều nhất %d/%d" % [Sfx.MAX_SAME, Sfx.peak_busy, Sfx.POOL])

	# 7. Xa gần, trong khoang ục hơn, Cài đặt vẫn chỉnh được.
	_ok(Sfx.fall("cannon", 400.0) < Sfx.fall("step_wood", 40.0) and Sfx.fall("hurt", 60.0) > 10.0, "pháo 400 m mất %.0f dB, bước chân 40 m mất %.0f dB, tiếng kêu 60 m mất %.0f dB" % [Sfx.fall("cannon", 400.0), Sfx.fall("step_wood", 40.0), Sfx.fall("hurt", 60.0)])
	var out_bus := AudioServer.get_bus_index("Ngoai")
	Sfx.set_muffle(0.65)
	_ok(AudioServer.is_bus_effect_enabled(out_bus, 0) and Sfx._filter.cutoff_hz < 2000.0, "trong khoang: tiếng ngoài lọc còn %.0f Hz" % Sfx._filter.cutoff_hz)
	Sfx.set_muffle(0.0)
	_ok(not AudioServer.is_bus_effect_enabled(out_bus, 0), "lên boong: bỏ lọc")
	_ok(AudioServer.get_bus_send(out_bus) == &"SFX" and AudioServer.get_bus_send(AudioServer.get_bus_index("Nhac")) == &"Music", "hai nhánh con gửi vào SFX và Music")
	var old := Settings.vol_music
	Settings.vol_music = 0.5
	Settings.apply()
	_ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) + 6.02) < 0.1, "Cài đặt nhạc 50%% = %.1f dB" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")))
	Settings.vol_music = old
	Settings.apply()

	# 8. Bước chân theo mặt đất.
	var isl: Island = w.islands[0]
	var c0: Vector3 = isl.surface_point(isl.town_center.x, isl.town_center.y)
	var kinds := {}
	for r in range(0, 420, 3):
		for a in 24:
			var q := c0 + Vector3(cos(a * TAU / 24.0), 0, sin(a * TAU / 24.0)) * r
			q.y = w.terrain_height(q)
			if q.y > -0.8:
				var kd := GroundSound.at(w, q)
				kinds[kd] = int(kinds.get(kd, 0)) + 1
	_ok(["step_stone", "step_dirt", "step_grass", "step_sand", "step_water"].all(func(x: String) -> bool: return kinds.has(x)), "đảo cảng: %s" % [kinds])
	_ok(GroundSound.at(w, c0) == "step_stone" and GroundSound.at(w, c0 + Vector3(0, 3, 0)) == "step_wood", "quảng trường lát đá, sàn cao là gỗ")
	amb.set_process(true)
	print("AMTHANH KẾT QUẢ: ", "OK" if bad == 0 else "FAIL (%d)" % bad)     # no-tr
