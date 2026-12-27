extends RefCounted
## AN5: thuỷ thủ hát lúc biển yên (scripts/crew_song.gd). GM_SCENE=hatthuyen.

static var bad := 0


static func _ok(c: bool, what: String) -> void:
	print("HATTHUYEN ", "ok   " if c else "SAI  ", what)
	if not c:
		bad += 1


static func run(w: Node) -> void:
	bad = 0
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	for e_v: Variant in (w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	w.enemies.clear()
	var me: Ship = w.player_ship
	for k in 4000:
		var at := Vector3(randf_range(-4500, 4500), 0, randf_range(-4500, 4500))
		if w.is_open_sea(at, 700.0) and Legends.LIST.values().all(func(q: Dictionary) -> bool: return (q["pos"] as Vector2).distance_to(Vector2(at.x, at.z)) > 2600.0):
			me.global_position = at
			break
	w.call("_enter_sail")
	me.anchored = false
	me.sail_level = 1
	Game.morale = 80.0
	var s: CrewSong = w.crew_song
	await w.call("_wait", 2.0)
	print("HATTHUYEN      người trên tàu ", Game.crew.size(), " giờ ", Game.day_time, " bão ", Waves.storm)
	_ok(s.calm(), "biển yên, đủ người: hát được")
	for c: Array in [["đêm khuya", func() -> void: w.daynight.call("set_hour", 23.5), func() -> void: w.daynight.call("set_hour", 10.0)],
			["tinh thần thấp", func() -> void: Game.morale = 30.0, func() -> void: Game.morale = 80.0],
			["đang neo", func() -> void: me.anchored = true, func() -> void: me.anchored = false],
			["có báo động", func() -> void: w._force_alarm = true, func() -> void: w._force_alarm = false]]:
		(c[1] as Callable).call()
		await w.call("_wait", 1.2)
		_ok(not s.calm(), "%s: không hát" % c[0])
		(c[2] as Callable).call()
		await w.call("_wait", 1.2)
	s.wait = 1.0
	await w.call("_wait", 3.0)
	var d: float = s._p.global_position.distance_to(me.global_position)
	_ok(s.singing(), "tới lượt thì cất tiếng hát")
	_ok(d < 12.0, "tiếng phát từ giữa boong, cách tâm tàu %.1f m" % d)
	_ok(Sfx._song, "nhạc nền lùi xuống")
	w._force_alarm = true
	await w.call("_wait", 1.5)
	_ok(not s.singing() and not Sfx._song, "báo động thì im ngay, nhạc nền lên lại")
	_ok(s.wait >= CrewSong.EVERY.x - 5.0, "hát lại sau %.0f s" % s.wait)
	w._force_alarm = false
	print("HATTHUYEN ", "OK" if bad == 0 else "FAIL %d" % bad)
