extends RefCounted
## Đo độ trâu của tàu (AQ2): mỗi hạng tàu chịu được mấy loạt mạn. Tàu mình và tàu địch neo song song cách GM_DIST m
## (mặc định 110), mình nã đủ mạn mỗi khi nạp xong cả mạn, địch không bắn trả; đếm số loạt tới lúc nó chìm và phần
## đạn trúng. Chạy: GM_NOSAVE=1 GM_SCENE=trau tools/run.sh 900 <log> --headless --fixed-fps 20 --path .
## GM_TRAU="bắn>bia:phe:cấp nâng cấp:loại đạn,..." chọn cặp (hai phần cuối bỏ trống được); GM_RUNS số trận mỗi cặp (2).
## GM_DAU=1: hai bên cùng bắn, in máu còn lại của mình.

const PAIRS := ["thuyen_chai>thuyen_chai:pirate", "song_bac>song_bac:pirate", "song_bac>song_bac:merchant", "than_phong>than_phong:pirate",
	"than_phong>than_phong:navy", "long_vuong>long_vuong:navy", "song_bac>thuyen_chai:pirate", "than_phong>song_bac:pirate",
	"long_vuong>than_phong:pirate", "thuyen_chai>song_bac:pirate", "song_bac>than_phong:pirate", "than_phong>long_vuong:navy",
	"song_bac>song_bac:pirate:2:heavy", "song_bac>song_bac:pirate:2", "than_phong>than_phong:pirate:3:heavy", "than_phong>song_bac:pirate:3:heavy"]


static func run(w: Node) -> void:
	w.set("_general_t", 1e9)
	w.set("_sea_t", 1e9)
	w.set("_spawn_t", 1e9)
	(w.get("weather") as Node).call("set_state", "clear", true)
	var arena := Vector3.ZERO
	for k in 400:
		var c := Vector3(randf_range(-4000, 4000), 0, randf_range(-4000, 4000))
		if Game.edge_dist(c) < 4000.0 and bool(w.call("is_open_sea", c, 500.0)):
			arena = c
			break
	var pairs: Array = PAIRS
	if OS.get_environment("GM_TRAU") != "":
		pairs = Array(OS.get_environment("GM_TRAU").split(","))
	var runs := int(OS.get_environment("GM_RUNS")) if OS.get_environment("GM_RUNS") != "" else 2
	var bad := 0
	for pr: String in pairs:
		var a := pr.get_slice(">", 0)
		var b := pr.get_slice(">", 1).get_slice(":", 0)
		var fac := pr.get_slice(":", 1)
		var vol := 0.0
		var hit := 0.0
		var sec := 0.0
		var left := 0.0
		for i in runs:
			var r: Dictionary = await one(w, a, b, fac, arena, int(pr.get_slice(":", 2)) if pr.count(":") > 1 else 0, pr.get_slice(":", 3) if pr.count(":") > 2 else "round")
			vol += float(r["loat"])
			hit += float(r["trung"])
			sec += float(r["t"])
			left += float(r["minh"])
		vol /= runs
		var da: int = Game.tier(b) - Game.tier(a)
		var ok := vol >= (3.0 if pr.ends_with("heavy") else 4.5) and vol <= 9.5 if da == 0 and fac != "merchant" else (vol <= 4.5 if da < 0 else vol >= 5.0)
		if fac == "merchant":
			ok = vol >= 3.0 and vol <= 7.0
		if not ok:
			bad += 1
		print("TRAU %s %s: %.1f loat, trung %d%%, %d giay, minh con %d%%" % ["OK" if ok else "FAIL", pr, vol, int(hit / runs * 100.0), int(sec / runs), int(left / runs * 100.0)])   # no-tr
	print("TRAU ", "OK" if bad == 0 else "FAIL %d" % bad)
	w.get_tree().quit()


static func one(w: Node, mine: String, foe: String, fac: String, arena: Vector3, upg := 0, ammo := "round") -> Dictionary:
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	Game.upgrades = {}
	Game.home = {}
	Game.mate = ""
	Game.current = mine
	Game.upgrades = {"giap": upg, "phao": upg, "nap": upg, "buom": upg}
	Game.hp_frac = 1.0
	w.call("_spawn_player_ship", Transform3D(Basis.IDENTITY, arena))
	w.call("_enter_sail")
	var me: Ship = w.get("player_ship")
	me.ammo_limited = false
	me.anchored = true
	Game.crew = []
	Crew.hire(999, me.crew_max)
	w.call("on_crew_hired")
	Game.morale = 100.0
	me.ammo = ammo
	w.set("spawn_tier", Game.ship_index(foe))
	var e: Ship = w.call("_spawn_enemy", true, fac)
	w.set("spawn_tier", -1)
	var dist := float(OS.get_environment("GM_DIST")) if OS.get_environment("GM_DIST") != "" else 110.0
	e.global_position = me.global_position + me.right() * dist
	e.rotation.y = me.rotation.y
	e.anchored = true
	e.sail_level = 0
	(e.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var back := OS.get_environment("GM_DAU") != ""
	var hits := [0]
	e.damaged.connect(func(_s: Ship, _a: float) -> void: hits[0] += 1)
	await w.get_tree().create_timer(1.0).timeout
	var t := 0.0
	w.set("combat_manual", true)       # tàu buôn, hải quân chưa thù thì phải tự bật chiến đấu, không thì cửa pháo đóng lại
	var wait := 0.0
	var balls := 0
	var guns := maxi(me.guns_ready(1).y, 1)
	while t < 260.0 and is_instance_valid(e) and not e.sinking and not e.has_meta("doomed") and is_instance_valid(me) and not me.sinking:
		await w.get_tree().create_timer(0.1).timeout
		t += 0.1
		if not is_instance_valid(e) or e.sinking or e.has_meta("doomed"):      # cháy kho đạn cũng là thua
			break
		e.global_position = me.global_position + me.right() * dist
		var r := me.guns_ready(1)
		wait += 0.1
		# Có khẩu nạp mãi không xong (người lên đạn bị kẹt): đủ ba phần tư là nổ, quá 14 giây thì có khẩu nào nổ khẩu đó.
		if me.can_fire(1) and (r.x >= r.y * 0.75 or wait > 14.0):
			me.fire(1, e.global_position, 1.0)
			wait = 0.0
			balls += r.x
		if back and e.can_fire(0):
			e.fire(0, me.global_position, 2.4)
	if t >= 260.0 and is_instance_valid(e):
		print("  het gio: mau %.0f/%.0f, da ban %d vien, trung %d, meta %s, sung %s" % [e.hp, e.max_hp, balls, hits[0], e.get_meta_list(), me.guns_ready(1)])   # no-tr
	var out := {"loat": float(balls) / guns if not is_instance_valid(e) or e.sinking or e.has_meta("doomed") else 99.0, "trung": float(hits[0]) / maxf(balls, 1), "t": t, "minh": me.hp / me.max_hp if is_instance_valid(me) else 0.0}
	if is_instance_valid(e):
		(w.get("enemies") as Array).erase(e)
		e.queue_free()
	await w.get_tree().create_timer(0.5).timeout
	return out
