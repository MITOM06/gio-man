extends RefCounted
## Cân bằng trùm: robot (tools/sea_robot.gd) lái tàu mình đấu từng chiến hạm huyền thoại giữa biển sâu rộng.
## Chạy: GM_NOSAVE=1 GM_SCENE=duel tools/run.sh 1200 <log> --headless --fixed-fps 20 --path .
## GM_DUEL="than_phong:0,long_vuong:1"  (tàu:mức nâng cấp 0 = không, 1 = đủ nâng cấp tàu, 2 = thêm căn cứ cấp 3)
## GM_TRUM="bach_cot,lua_do" chỉ đấu trùm đó; GM_DUEL_RUNS số trận mỗi cặp (2); GM_SEED số đầu của dãy ngẫu nhiên;
## GM_SHOT=<png> (chạy -w, không --headless): chụp lúc trùm báo trước và lúc cú đó tới, máy quay nhìn về phía nó.
## GM_ARENA="x,z" đấu đúng một chỗ; GM_TRACE=1 in diễn biến mỗi 10 giây.

const Robot := preload("res://tools/sea_robot.gd")
const LIMIT := 420.0


## Chỗ biển thoáng nhất trong hải đồ: xa mọi đảo, lục địa và mép.
static func arena(w: Node) -> Vector3:
	for m: float in [3000.0, 2500.0, 2000.0, 1600.0, 1200.0, 900.0, 650.0]:
		for gx in 40:
			for gz in 28:
				var p := Game.WORLD_CENTER + Vector3((gx / 39.0 * 2.0 - 1.0) * (Game.WORLD_HALF.x - 1500.0), 0, (gz / 27.0 * 2.0 - 1.0) * (Game.WORLD_HALF.y - 1500.0))
				p.y = 0.0
				if bool(w.call("is_open_sea", p, m)):
					return p
	return Vector3.ZERO


static func run(w: Node) -> void:
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	(w.get("weather") as Node).call("set_state", "clear", true)
	var at := arena(w)
	var fixed := OS.get_environment("GM_ARENA").split(",", false)
	if fixed.size() == 2:
		at = Vector3(float(fixed[0]), 0, float(fixed[1]))
	print("DUEL arena=", at)
	var cfgs := OS.get_environment("GM_DUEL")
	if cfgs == "":
		cfgs = "than_phong:0,than_phong:1,hoang_long:1,long_vuong:0,long_vuong:2"
	var only := OS.get_environment("GM_TRUM").split(",", false)
	var runs := int(OS.get_environment("GM_DUEL_RUNS")) if OS.get_environment("GM_DUEL_RUNS") != "" else 2
	var s0 := int(OS.get_environment("GM_SEED"))
	for cfg: String in cfgs.split(","):
		for boss_id: String in Legends.LIST:
			if not only.is_empty() and not only.has(boss_id):
				continue
			var won := 0
			var sec := 0
			for k in runs:
				seed(hash("%s %s %d" % [cfg, boss_id, s0 + k]))
				var r: Dictionary = await one(w, cfg.get_slice(":", 0), int(cfg.get_slice(":", 1)), boss_id, at)
				won += 1 if r["result"] == "win" else 0
				sec += int(r["t"])
				print("DUEL ", cfg, " ", boss_id, " #", s0 + k, " ", r)
			print("DUEL TONG ", cfg, " ", boss_id, " thang=", won, "/", runs, " giay=", sec / maxi(runs, 1))   # no-tr
	w.get_tree().quit()


static func one(w: Node, ship_id: String, upg: int, boss_id: String, at: Vector3) -> Dictionary:
	_clear(w)
	(w.get("bosses") as Dictionary).clear()
	Game.legends = []
	Game.upgrades = {}
	Game.home = {}
	if upg >= 1:
		for u: String in ["giap", "phao", "nap", "buom"]:
			Game.upgrades[u] = 3
	if upg >= 2:
		Game.home = {"xuong": 3, "lo": 3}
	Game.res = {"go": 30, "sat": 20, "vai": 12}      # vật liệu sửa chữa một chuyến đi bình thường
	Game.current = ship_id
	Game.hp_frac = 1.0
	Game.sail_tear = 0.0
	Game.guns_broken = []
	Game.gun_fix = {}
	w.call("_spawn_player_ship", Transform3D(Basis.IDENTITY.rotated(Vector3.UP, randf() * TAU), at))
	w.call("_enter_sail")
	var me: Ship = w.get("player_ship")
	me.ammo_limited = false              # trận đo sức pháo (kiểm thử): không tính kho đạn
	me.anchored = false
	Game.crew = []
	Crew.hire(999, me.crew_max)
	w.call("on_crew_hired")
	Game.morale = 100.0
	var boss: Ship = w.call("spawn_boss", boss_id)
	# GM_TRUM_HE="máu,sát thương": thử hệ số khác Legends.LIST mà không phải sửa mã (dò cho cân).
	var he := OS.get_environment("GM_TRUM_HE").split_floats(",", false)
	if he.size() == 2:
		boss.max_hp *= he[0] / float(Legends.LIST[boss_id]["hp"])
		boss.hp = boss.max_hp
		boss.spec["dmg"] = float(boss.spec["dmg"]) * he[1] / float(Legends.LIST[boss_id]["dmg"])
	boss.global_position = at + Vector3(0, 0, -420).rotated(Vector3.UP, randf() * TAU)
	await w.call("_wait", 1.0)
	var bot := Robot.new(w, me, boss)
	var trace := OS.get_environment("GM_TRACE") != ""
	var log_d := {"dam": 0, "mat_vi_dam": 0.0, "trung": 0, "an": 0}
	var hp0 := [me.hp]
	me.damaged.connect(func(_s: Ship, a: float) -> void: log_d["an"] += 1 if a < 40.0 else 0)
	boss.damaged.connect(func(_s: Ship, a: float) -> void:
		log_d["trung"] += 1
		log_d["dan"] = float(log_d.get("dan", 0.0)) + a)
	var t := 0.0
	var next := 0.0
	var out := "timeout"
	var ram0 := false
	var sum_d := 0.0
	var boss_max := boss.max_hp
	boss.hazard_started.connect(func(k: String) -> void: log_d[k] = int(log_d.get(k, 0)) + 1)
	var men := ""
	var morale := 0
	while t < LIMIT:
		await w.get_tree().process_frame
		if is_instance_valid(boss):
			morale = int(boss.morale)
			men = "%d/%d" % [boss.crew_count, boss.crew_max]
		var dt: float = w.get_process_delta_time()
		t += dt
		for e_v: Variant in (w.get("enemies") as Array).duplicate():
			if is_instance_valid(e_v) and e_v != boss:
				(w.get("enemies") as Array).erase(e_v)
				(e_v as Node).queue_free()
		if not is_instance_valid(boss) or boss.sinking or boss.has_meta("doomed"):
			out = "win"
			break
		if not is_instance_valid(me) or me.sinking or me != w.get("player_ship"):
			out = "lose"
			break
		if me._ram_cd > 0.0 and not ram0:
			log_d["dam"] += 1
			log_d["mat_vi_dam"] += maxf(0.0, float(hp0[0]) - me.hp)
			if trace:
				print("    dam nhau t=", int(t), " minh mat ", int(float(hp0[0]) - me.hp), " v=", snappedf(boss.speed, 0.1))   # no-tr
		ram0 = me._ram_cd > 0.0
		hp0[0] = me.hp
		sum_d += me.global_position.distance_to(boss.global_position) * dt
		bot.step(dt)
		if OS.get_environment("GM_SHOT") != "":
			await _photo(w, me, boss, log_d)
		if trace and t >= next:
			next += 10.0
			print("  t=", int(t), " cach=", int(me.global_position.distance_to(boss.global_position)), " loat=", bot.shots, " minh=", int(me.hp), " trum=", int(boss.hp), " sung=", me.guns_ready(0), me.guns_ready(1),   # no-tr
				" v=", snappedf(me.speed, 0.1), "/", snappedf(boss.speed, 0.1), " lai=", bot.plan, " buom=", me.sail_level, " nap=", snappedf(bot.braced, 0.1))   # no-tr
	Robot.release()
	var res := {"result": out, "t": int(t), "minh": snappedf(me.hp / me.max_hp, 0.01) if out != "lose" and is_instance_valid(me) else 0.0,
		"trum": snappedf(boss.hp / boss.max_hp, 0.01) if is_instance_valid(boss) and not boss.sinking else 0.0,
		"loat": bot.shots, "trung": log_d["trung"], "an": log_d["an"], "dam": log_d["dam"], "mat_vi_dam": int(log_d["mat_vi_dam"]), "cach": int(sum_d / maxf(t, 0.1)), "nap": int(bot.braced),
		"dan": snappedf(float(log_d.get("dan", 0.0)) / boss_max, 0.01), "tau": snappedf(boss_max, 1.0), "nguoi": men, "chi": morale, "no": int(log_d.get("blast", 0)), "kho": int(log_d.get("powder", 0)), "chay": int(log_d.get("fire", 0)), "thung": int(log_d.get("leak", 0))}      # phần máu trùm mất vì đạn; còn lại là cháy, thủng
	if out == "win" and is_instance_valid(me):
		me.hp = me.max_hp        # thắng mà tàu còn cháy / thủng thì nó chìm sau đó, cái hồi sinh đè lên trận kế ("thua" ở giây thứ 4)
	if out == "lose":
		# Chờ tàu mới hồi sinh xong, kẻo trận sau bị cái hồi sinh trễ đè lên.
		for k in 300:
			if is_instance_valid(w.get("player_ship")) and w.get("player_ship") != me and not bool(w.get("_dead")):
				break
			await w.call("_wait", 0.1)
		await w.call("_wait", 1.0)
	_clear(w)
	await w.call("_wait", 0.5)
	return res


## Tối đa sáu ảnh mỗi trận: 0,5 giây sau khi có dấu hiệu, rồi 2 giây sau nữa.
static func _photo(w: Node, me: Ship, boss: Ship, st: Dictionary) -> void:
	var d := boss.global_position - me.global_position
	w.set("cam_yaw", atan2(-d.x, -d.z))
	w.set("cam_pitch", 0.16)
	var now := Time.get_ticks_msec()
	if boss.has_meta("canh_bao") and int(st.get("anh_t", 0)) == 0 and int(st.get("anh", 0)) < 6:
		st["anh_t"] = now
	var since := now - int(st.get("anh_t", 0)) if int(st.get("anh_t", 0)) > 0 else -1
	if since > (500 if int(st.get("anh", 0)) % 2 == 0 else 2500):
		st["anh"] = int(st.get("anh", 0)) + 1
		if int(st["anh"]) % 2 == 0:
			st["anh_t"] = 0
		await w.call("_shot", "%s_%d" % [str(boss.get_meta("legend", "")), st["anh"]])


static func _clear(w: Node) -> void:
	for e_v: Variant in (w.get("enemies") as Array).duplicate():
		if is_instance_valid(e_v):
			(e_v as Node).queue_free()
	(w.get("enemies") as Array).clear()
	for n: Node in w.get_tree().get_nodes_in_group(FireBarrel.GROUP):
		n.queue_free()
