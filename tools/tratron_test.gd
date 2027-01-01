extends RefCounted
## AN1: nấp trong rơm, lẫn vào đám đông, móc túi, nghe lỏm (scripts/lurk.gd), bám theo người đưa tin (scripts/tail_job.gd).
## GM_SCENE=tratron [GM_PART=rom,pho,dam,tui,nghe,theo] [GM_SHOT=<thư mục/tên.png>, chạy có cửa sổ].

static var bad := 0


static func _ok(c: bool, what: String) -> void:
	print("TRATRON ", "ok   " if c else "SAI  ", what)
	if not c:
		bad += 1


static func _shooting() -> bool:
	return OS.get_environment("GM_SHOT") != ""


static func run(w: Node) -> void:
	bad = 0
	Game.toast.connect(func(t: String) -> void: print("TRATRON      | ", t))
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 10.0)
	for v: String in ["_general_t", "_sea_t", "_spawn_t"]:
		w.set(v, 1e9)
	w.player_ship.anchored = true
	Game.notoriety = 0.0
	var ps := OS.get_environment("GM_PART")
	var parts: Array = ["rom", "pho", "dam", "tui", "nghe", "theo"] if ps == "" else Array(ps.split(","))
	for p: String in parts:
		w.character.hp = 99999.0
		match p:
			"rom": await _camp(w)
			"pho": await _town_pile(w)
			"dam": await _blend(w)
			"tui": await _pocket(w)
			"nghe": await _ear(w)
			"theo": await _tail(w)
	print("TRATRON ", "OK" if bad == 0 else "FAIL %d" % bad)
	w.get_tree().quit()


static func _cam(w: Node, from: Vector3, at: Vector3) -> Camera3D:
	if not _shooting():
		return null
	var cam := Camera3D.new()
	cam.fov = 50.0
	w.add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.current = true
	w.hud.visible = false
	return cam


static func _uncam(w: Node, cam: Camera3D) -> void:
	if cam == null:
		return
	w.hud.visible = true
	w.character.camera.current = true
	cam.queue_free()


static func _snap(w: Node, nm: String) -> void:
	if _shooting():
		await w._shot(nm)


static func _plan(w: Node, isl: Island) -> Array:
	var lk: Lurk = w.lurk
	for i in 200:
		if not lk._busy and lk._planned.has(isl.get_instance_id()):
			break
		if not lk._busy:
			lk.plan(isl)
		await w._wait(0.05)
	return lk.piles.filter(func(e: Dictionary) -> bool: return e["isl"] == isl)


static func _land(w: Node, isl: Island, at: Vector3) -> void:
	w._do_land({"type": "beach", "island": isl, "point": at})
	w._clear_island_fighters()
	at.y = w.terrain_height(at) + 0.1
	w.character.place(at, 0.0)
	w.character.crouching = false
	await w._wait(0.5)
	w._clear_island_fighters()


## Chỗ đứng cạnh đống rơm, phía thoáng nhất.
static func _side(w: Node, e: Dictionary, off := 0.6) -> Vector3:
	var lk: Lurk = w.lurk
	var c := (e["xf"] as Transform3D).origin
	var best := lk._spot_out(e, Vector3.RIGHT, off)
	var bd := 9.0
	for k in 12:
		var d := Vector3(sin(TAU * k / 12.0), 0, cos(TAU * k / 12.0))
		var q := lk._spot_out(e, d, off)
		var far := lk._spot_out(e, d, 6.0)
		var dy := absf(q.y - c.y) + absf(far.y - c.y) * 0.3 + (3.0 if w._solid_between(q + Vector3.UP, far + Vector3(0, 1.2, 0)) else 0.0)
		if dy < bd:
			bd = dy
			best = q
	return best


static func _camp(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var lk: Lurk = w.lurk
	var isles := 0
	var total := 0
	for isl: Island in w.islands:
		if isl.camps.is_empty() or isl.deferred:
			continue
		isles += 1
		total += (await _plan(w, isl)).size()
	print("TRATRON      %d đảo có trại, %d đống rơm" % [isles, total])
	_ok(total >= isles, "mỗi đảo có trại đều có chỗ nấp")
	var done := 0
	for isl2: Island in w.islands:
		if isl2.camps.is_empty() or isl2.deferred or done >= 2:
			continue
		var list: Array = lk.piles.filter(func(e: Dictionary) -> bool: return e["isl"] == isl2 and e["kind"] == "dun")
		if list.is_empty():
			continue
		done += 1
		var e: Dictionary = list[0]
		var c := (e["xf"] as Transform3D).origin
		var s := _side(w, e)
		var dir := ((s - c) * Vector3(1, 0, 1)).normalized()
		await _land(w, isl2, s)
		ch.yaw = atan2(-dir.x, -dir.z)
		w._update_foot()
		_ok(str(w._foot_opt.get("text", "")) == TranslationServer.translate("[F] Nấp vào đống rơm"), "rom %d: mời nấp (%s)" % [done, w._foot_opt.get("text", "")])
		var side := Vector3(dir.z, 0, -dir.x)
		var cam := _cam(w, c + side * 5.6 + dir * 2.4 + Vector3(0, 2.4, 0), c + dir * 0.8 + Vector3(0, 0.8, 0))
		await _snap(w, "rom%d_0" % done)
		w._interact()
		for i in 6:
			await w._wait(0.1)
			await _snap(w, "rom%d_vao%d" % [done, i])
		await w._wait(0.4)
		_ok(ch.hidden and not ch.visible and ch.global_position.distance_to(c) < 0.3, "rom %d: đã vùi trong rơm (cách tâm %.2f)" % [done, ch.global_position.distance_to(c)])
		await w._wait(0.5)
		_ok(ch.global_position.distance_to(c) < 0.3 and ch.arm.spring_length > 2.0, "rom %d: nằm yên, camera lùi %.1f m" % [done, ch.arm.spring_length])
		# Lính nhìn thẳng vào đống rơm từ 5 m: không thấy.
		var far := c + dir * 7.0
		far.y = w.terrain_height(far)
		var g: Fighter = Fighter.spawn(w, w, far, "enemy", "pirate")
		w._island_fighters.append(g)
		g.rotation.y = atan2(-dir.x, -dir.z)
		await w._wait(1.5)
		_ok(g.state == "idle" and g.meter < 0.05, "rom %d: lính nhìn thẳng vào không thấy (%s %.2f)" % [done, g.state, g.meter])
		w._whistle()
		var t := 0.0
		w._update_foot()
		while t < 14.0 and (w._pull as Dictionary).is_empty():
			await w._wait(0.1)
			t += 0.1
		_ok(not (w._pull as Dictionary).is_empty(), "rom %d: huýt sáo, lính tới sát sau %.1f s (%s)" % [done, t, g.state])
		if (w._pull as Dictionary).is_empty():
			lk.leave()
			_uncam(w, cam)
			w._clear_island_fighters()
			continue
		w._interact()
		var near := 9.0
		for i in 24:
			await w._wait(0.05)
			if ch.visible:
				near = minf(near, Vector2(g.global_position.x - ch.global_position.x, g.global_position.z - ch.global_position.z).length())
			if i % 2 == 0:
				await _snap(w, "rom%d_keo%02d" % [done, i])
		await w._wait(0.6)
		_ok(not g.alive and not g.is_visible_in_tree() and lk.gap(e, g.global_position) < -0.5, "rom %d: lính chết, nằm trong rơm (còn thấy %s, trong mép %.2f m)" % [done, g.is_visible_in_tree(), -lk.gap(e, g.global_position)])
		_ok(near > 0.55, "rom %d: lúc bị lôi cách mình ít nhất %.2f m" % [done, near])
		_ok(ch.hidden and not ch.visible and not lk.tuck.is_empty(), "rom %d: mình vẫn nấp" % done)
		w._update_foot()
		w._interact()
		await w._wait(0.4)
		await _snap(w, "rom%d_ra" % done)
		_ok(not ch.hidden and ch.visible and not ch.tucked and lk.gap(e, ch.global_position) > 0.25, "rom %d: chui ra, đứng cách mép %.2f m" % [done, lk.gap(e, ch.global_position)])
		_uncam(w, cam)
		w._clear_island_fighters()
	ch.crouching = false


static func _town(w: Node, id: String) -> Crowd:
	for cr: Crowd in w.crowds:
		if not (cr is HallCrowd) and str(cr.isl.def["id"]) == id:
			return cr
	return null


## Vào phố, đợi đám đông dựng xong.
static func _go_town(w: Node, id := "") -> Crowd:
	var cr: Crowd = null
	if id == "":
		for c2: Crowd in w.crowds:
			if not (c2 is HallCrowd) and c2.isl.has_port:
				cr = c2
				break
	else:
		cr = _town(w, id)
	for i in 200:
		if cr.ready_done:
			break
		await w._wait(0.05)
	var at: Vector3 = cr.nodes[cr._nearest_node(cr._g(cr._tc))]
	await _land(w, cr.isl, at)
	return cr


static func _town_pile(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var lk: Lurk = w.lurk
	var n := {"xe": 0, "dun": 0}
	var towns := 0
	for cr0: Crowd in w.crowds.duplicate():
		if cr0 is HallCrowd:
			continue
		for i in 200:
			if cr0.ready_done:
				break
			await w._wait(0.05)
		towns += 1
		for e: Dictionary in await _plan(w, cr0.isl):
			n[e["kind"]] += 1
	print("TRATRON      %d phố: %d xe rơm, %d đống (tính cả trại)" % [towns, n["xe"], n["dun"]])
	_ok(n["xe"] >= towns / 2, "quá nửa số phố có xe rơm")
	for kind: String in ["xe", "dun"]:
		var e2 := {}
		for e3: Dictionary in lk.piles:
			if e3["kind"] == kind and (e3["isl"] as Island).camps.is_empty() and e2.is_empty():
				e2 = e3
		if e2.is_empty():
			_ok(false, "pho: không phố nào có %s" % kind)
			continue
		var isl: Island = e2["isl"]
		var cr := lk._crowd_of(isl)
		var c := (e2["xf"] as Transform3D).origin
		var s := _side(w, e2)
		var dir := ((s - c) * Vector3(1, 0, 1)).normalized()
		await _land(w, isl, s)
		var cam := _cam(w, c + dir * 5.0 + Vector3(dir.z, 0, -dir.x) * 3.6 + Vector3(0, 2.3, 0), c + Vector3(0, 0.9, 0))
		await w._wait(0.3)
		await _snap(w, "pho_%s_0" % kind)
		w._update_foot()
		w._interact()
		for i in 6:
			await w._wait(0.1)
			await _snap(w, "pho_%s_vao%d" % [kind, i])
		await w._wait(0.4)
		_ok(ch.hidden and not ch.visible, "pho %s ở %s: nấp được" % [kind, isl.def["id"]])
		if kind == "dun":
			var gd: Crowd.Citizen = null
			for c_v: Crowd.Citizen in cr.people:
				if c_v.kind == "guard":
					gd = c_v
			for o: Crowd.Citizen in cr.people:
				# Không ai quanh đó nhìn sang: thử trường hợp êm.
				o.rotation.y = atan2(o.global_position.x - c.x, o.global_position.z - c.z)
				if o != gd:
					o.path = []
					o.wait = 30.0
					o.talk_t = 30.0
					o.face = (o.global_position - c) * Vector3(1, 0, 1)
			if gd != null:
				var q := lk._spot_out(e2, dir, 0.75)
				gd.global_position = q
				gd.path = []
				gd.wait = 20.0
				await w._wait(0.2)
				w._update_foot()
				_ok(not (w._pull as Dictionary).is_empty(), "pho: mời kéo lính tuần")
				var n0 := Game.notoriety
				for o: Crowd.Citizen in cr.people:
					if o.kind == "guard":
						print("TRATRON      lính cách %.1f m, quay mặt %.2f, báo động %.1f" % [o.global_position.distance_to(c), Lurk._front(o, c), o.alarm_t])
				w._interact()
				for i in 24:
					await w._wait(0.05)
					for sv: Variant in w.halls.homes._seen:
						if is_instance_valid(sv):
							print("TRATRON      thấy: %s %s cách %.1f m, mặt %.2f, %.2f" % [(sv as Node).get_parent().name, sv.kind, (sv as Node3D).global_position.distance_to(ch.global_position), Lurk._front(sv, ch.global_position), w.halls.homes._seen[sv]])
					if i % 3 == 0:
						await _snap(w, "pho_keo%02d" % i)
				print("TRATRON      sổ: ", w.halls.homes.log_.slice(-3))
				await w._wait(0.8)
				var left := cr.people.filter(func(x: Variant) -> bool: return is_instance_valid(x) and (x as Crowd.Citizen).kind == "guard").size()
				var run_n := cr.people.filter(func(x: Variant) -> bool: return is_instance_valid(x) and (x as Crowd.Citizen).flee_t > 0.0).size()
				_ok(not is_instance_valid(gd) and ch.hidden, "pho: lính tuần biến mất trong rơm (còn %d lính, mình %s)" % [left, "vẫn nấp" if ch.hidden else "lộ"])
				_ok(Game.notoriety <= n0 and run_n == 0 or Game.notoriety > n0 + 0.5, "pho: dân không hoảng khi không ai thấy (%d người chạy)" % run_n)
				_ok(Game.notoriety - n0 < 0.01 or Game.notoriety - n0 > 0.9, "pho: truy nã %+.2f (0 = không ai thấy, 1 = có người thấy)" % (Game.notoriety - n0))
				Game.notoriety = 0.0
		lk.leave(dir)
		await w._wait(0.4)
		await _snap(w, "pho_%s_ra" % kind)
		_ok(ch.visible and not ch.tucked and lk.gap(e2, ch.global_position) > 0.2, "pho %s: chui ra được" % kind)
		_uncam(w, cam)


static func _blend(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var lk: Lurk = w.lurk
	var cr: Crowd = await _go_town(w, "lam_hai")
	var grp: Array = cr.people.filter(func(c: Crowd.Citizen) -> bool: return c.kind == "talker")
	var ctr: Vector3 = (grp[0] as Crowd.Citizen).spot + (grp[0] as Crowd.Citizen).face
	var at := ctr
	for k in 12:
		var q := ctr + Vector3(sin(TAU * k / 12.0), 0, cos(TAU * k / 12.0)) * 1.7
		if cr._clear_line(ctr, q) and lk._count_near(q) >= 2:
			at = q
			break
	ch.place(Vector3(at.x, cr.ground_y(at.x, at.z) + 0.05, at.z), 0.0)
	print("TRATRON      nhóm: ", grp.map(func(c: Crowd.Citizen) -> Array: return [c.global_position.distance_to(at), c.flee_t, c.wary, c.back, c.visible]))
	await w._wait(1.8)
	_ok(ch.blend >= 0.99, "dam: đứng cạnh nhóm nói chuyện thì lẫn vào (%.2f, %d người)" % [ch.blend, lk._near_n])
	Game.notoriety = 2.6
	var gd: Crowd.Citizen = cr.people.filter(func(c: Crowd.Citizen) -> bool: return c.kind == "guard")[0]
	var dir := Vector3.RIGHT
	for k in 12:
		var d := Vector3(sin(TAU * k / 12.0), 0, cos(TAU * k / 12.0))
		if cr._clear_line(at, at + d * 7.0):
			dir = d
			break
	gd.global_position = at + dir * 7.0
	gd.rotation.y = atan2(-dir.x, -dir.z)
	gd.path = []
	gd.wait = 30.0
	await w._wait(1.5)
	_ok(cr.guards_fighting.is_empty(), "dam: truy nã 3 sao, lính đứng 7 m nhìn thẳng không nhận ra")
	if _shooting():
		ch.cam_yaw = atan2(-dir.x, -dir.z)
		await w._wait(0.5)
		await _snap(w, "dam")
	ch.armed = true
	ch.human.set_weapon("sword")
	await w._wait(1.2)
	_ok(ch.blend < 0.1 and not cr.guards_fighting.is_empty(), "dam: rút kiếm thì lộ ngay (lẫn %.2f, %d lính xông vào)" % [ch.blend, cr.guards_fighting.size()])
	Game.notoriety = 0.0
	ch.free_hands()
	for f: Fighter in cr.guards_fighting.duplicate():
		f.state = "idle"
	await w._wait(0.5)



static func _behind(ch: PlayerCharacter, c: Crowd.Citizen, d := 0.85) -> void:
	var f := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	ch.global_position = c.global_position - f * d
	ch.yaw = c.rotation.y
	ch.velocity = Vector3.ZERO


static func _pocket(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var lk: Lurk = w.lurk
	var cr: Crowd = await _go_town(w, "kim_sa")
	Game.notoriety = 0.0
	# Bốc riêng một người đi dạo ra, giấu hết người khác: móc trót lọt.
	var vic: Crowd.Citizen = null
	for c: Crowd.Citizen in cr.people:
		if c.kind == "walker" and vic == null and c.flee_t <= 0.0:
			vic = c
	vic.wait = 0.0
	if vic.path.is_empty():
		cr._random_walk(vic, 5)
	var hid: Array = []
	for c: Crowd.Citizen in cr.people:
		if c != vic:
			hid.append([c, c.kind])
			c.kind = "tail"
			c.rotation.y = atan2(c.global_position.x - vic.global_position.x, c.global_position.z - vic.global_position.z)
	ch.crouching = true
	_behind(ch, vic)
	await w._wait(0.1)
	_behind(ch, vic)
	w._update_foot()
	_ok(str(w._foot_opt.get("text", "")) == TranslationServer.translate("[F] Móc túi"), "tui: mời móc túi (%s)" % w._foot_opt.get("text", ""))
	var side := -Vector3(cos(vic.rotation.y), 0, -sin(vic.rotation.y))
	var cam := _cam(w, vic.global_position + side * 2.3 + Vector3(0, 1.4, 0), vic.global_position + Vector3(0, 0.8, 0))
	var g0 := Game.gold
	var near := 9.0
	w._interact()
	for i in 14:
		await w._wait(0.1)
		if is_instance_valid(vic) and not lk._pick.is_empty():
			near = minf(near, (vic.global_position - ch.global_position).length())
		if i % 2 == 0:
			if cam != null:
				cam.global_position = vic.global_position + side * 2.3 + Vector3(0, 1.4, 0)
			await _snap(w, "tui_%02d" % i)
	_uncam(w, cam)
	_ok(Game.gold > g0 and near > 0.55, "tui: được %d vàng, sát nhất %.2f m" % [Game.gold - g0, near])
	_ok(Game.notoriety < 0.01, "tui: không ai thấy, không lên truy nã")
	w._update_foot()
	_ok(str(w._foot_opt.get("text", "")) != TranslationServer.translate("[F] Móc túi"), "tui: một người chỉ móc được một lần mỗi ngày")
	for h: Array in hid:
		if is_instance_valid(h[0]):
			(h[0] as Crowd.Citizen).kind = h[1]
	# Người bị móc quay lại: la lên.
	vic.remove_meta("picked")
	vic.path = []
	vic.wait = 30.0
	_behind(ch, vic)
	await w._wait(0.05)
	lk.pick({"c": vic, "cr": cr})
	await w._wait(0.3)
	vic.rotation.y += PI
	await w._wait(0.4)
	_ok(Game.notoriety > 0.5, "tui: người bị móc quay lại thì hô hoán (truy nã %.2f)" % Game.notoriety)
	Game.notoriety = 0.0
	ch.crouching = false
	await w._wait(0.3)


static func _ear(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var lk: Lurk = w.lurk
	var cr: Crowd = await _go_town(w, "vong_hai")
	var c: Crowd.Citizen = null
	for t: Crowd.Citizen in cr.people:
		if t.kind == "talker" and t.flee_t <= 0.0 and c == null:
			c = t
	var ctr := c.spot + c.face
	for k in 12:
		var q := ctr + Vector3(sin(TAU * k / 12.0), 0, cos(TAU * k / 12.0)) * 2.4
		if cr._clear_line(ctr, q):
			ch.place(Vector3(q.x, cr.ground_y(q.x, q.z) + 0.05, q.z), 0.0)
			break
	await w._wait(0.4)
	var g := lk._group_near()
	_ok(not g.is_empty(), "nghe: có nhóm để nghe")
	if g.is_empty():
		return
	var n0 := (Tavern.ledger()["tin"] as Dictionary).size()
	lk.listen(g)
	await w._wait(3.0)
	_ok(lk.state_line() != "", "nghe: dòng trạng thái (%s)" % lk.state_line())
	await _snap(w, "nghe")
	await w._wait(4.0)
	_ok(lk._ear.is_empty() and (Tavern.ledger()["tin"] as Dictionary).size() > n0, "nghe: xong, ghi sổ tin")
	var g2 := lk._group_near()
	_ok(g2.is_empty() or int(g2["tb"]) != int(g["tb"]), "nghe: cùng nhóm chỉ nghe một lần mỗi ngày")


## Lùi khỏi from theo hướng dir tối đa far mét, gặp tường nhà thì dừng trước tường: robot lùi xuyên vào nhà dân là bị hô trộm.
static func _open_back(isl: Island, from: Vector3, dir: Vector3, far: float) -> Vector3:
	var out := from
	var d := 1.0
	while d <= far:
		var q := from + dir * d
		if not isl.clear_at(Vector2(q.x - isl.position.x, q.z - isl.position.z), 0.4):
			break
		out = q
		d += 0.5
	return out


## Chỗ đứng nghe cách hai người tối đa 6 m, chếch bên cạnh, không lọt vào nhà và không bị tường che tiếng.
static func _ear_spot(w: Node, isl: Island, mid: Vector3, dir: Vector3) -> Vector3:
	for r: float in [6.0, 5.0, 4.0, 3.2]:
		for a: float in [0.0, 0.35, -0.35, 0.7, -0.7]:
			var q := mid + dir.rotated(Vector3.UP, a) * r
			if isl.clear_at(Vector2(q.x - isl.position.x, q.z - isl.position.z), 0.4) and not w._solid_between(mid + Vector3.UP * 1.5, q + Vector3.UP * 1.2):
				return q
	return mid + dir * 6.0


static func _tail(w: Node) -> void:
	var ch: PlayerCharacter = w.character
	var tj: TailJob = w.tail
	var qs: Node = w.quests
	for id: String in ["kim_sa", "vong_hai"]:
		Game.notoriety = 0.0      # sao truy nã còn sót từ phần trước làm lính đuổi mình, người đưa tin hoảng bỏ đi
		var cr: Crowd = await _go_town(w, id)
		Game.notoriety = 0.0
		var q: Dictionary = qs.call("make_contract", "tail", id)
		_ok(str(q["kind"]) == "tail" and str(q["island"]) == id, "theo %s: hợp đồng %s, thưởng %d" % [id, qs.call("title_of", q), int(q["reward"])])
		print("TRATRON      ", qs.call("desc_of", q))
		(qs.get("data")["active"] as Array).append(q)
		tj._cool = 0
		var t := 0.0
		while t < 12.0 and not tj.running():
			tj._cool = 0       # đếm theo giờ thật, còn bài thử chạy tua nhanh: dò hụt một lần là không kịp thử lại
			await w._wait(0.25)
			t += 0.25
		_ok(tj.running(), "theo %s: người đưa tin ra phố sau %.1f s" % [id, t])
		if not tj.running():
			(qs.get("data")["active"] as Array).erase(q)
			continue
		var c: Crowd.Citizen = tj.run["c"]
		print("TRATRON      quãng đường %.0f m, %s" % [TailJob._len(cr, c.at, tj.run["path"]), qs.call("_objective", q)])
		# Lượt 1: đứng ngay trước mặt, phải bị phát hiện.
		var tt := 0.0
		while tt < 12.0 and tj.running():
			var f := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
			ch.global_position = c.global_position + f * 3.0
			ch.global_position.y = cr.ground_y(ch.global_position.x, ch.global_position.z) + 0.05
			ch.velocity = Vector3.ZERO
			await w._wait(0.1)
			tt += 0.1
		_ok(not tj.running() and (qs.get("data")["active"] as Array).has(q), "theo %s: chường mặt ra thì bị thấy sau %.1f s, hợp đồng còn" % [id, tt])
		_ok(c.kind == "walker" and cr.people.has(c), "theo %s: hắn hoà vào đám đông" % id)
		# Lượt 2: theo sau 9 m, hắn ngoái lại thì khuất đi (đi sau 20 m).
		tj._cool = 0
		t = 0.0
		while t < 15.0 and not tj.running():
			tj._cool = 0
			await w._wait(0.25)
			t += 0.25
		if not tj.running():
			_ok(false, "theo %s: không ra phố lại" % id)
			(qs.get("data")["active"] as Array).erase(q)
			continue
		c = tj.run["c"]
		var g0 := Game.gold
		var trail: Array = []
		var nd: Vector3 = cr.nodes[int(tj.run["path"][0])]
		for k in 24:
			trail.append(_open_back(cr.isl, c.global_position, (c.global_position - nd).normalized(), 12.0 - k * 0.5))
		var looks := 0
		var last := ""
		var i2 := 0
		var side := 1.0
		var deaf := 0
		var heard := 0.0
		t = 0.0
		while t < 260.0 and tj.running():
			ch.hp = 99999.0
			if (trail[trail.size() - 1] as Vector3).distance_to(c.global_position) > 0.5:
				trail.append(c.global_position)
			var st := str(tj.run["st"])
			if st == "ngo" and last != "ngo":
				looks += 1
			last = st
			var back := 9.0 if st != "ngo" else 21.0
			var at: Vector3 = trail[maxi(0, trail.size() - int(back / 0.5))]
			if st == "ngo":
				at = _open_back(cr.isl, c.global_position, -Vector3(sin(float(tj.run["yaw"])), 0, cos(float(tj.run["yaw"]))), back)
			if st == "gap":
				# Đứng chếch bên cạnh hai người, không đứng sau lưng người này để khỏi lọt vào mắt người kia.
				var mt := tj.run["mate"] as Crowd.Citizen
				var mid := (c.global_position + mt.global_position) * 0.5
				var ax := (mt.global_position - c.global_position) * Vector3(1, 0, 1)
				# Đứng bên này mà 2,5 giây chưa nghe thêm được gì thì sang bên kia như người chơi thật.
				var h1 := float(tj.run["heard"])
				deaf = deaf + 1 if h1 <= heard else 0
				heard = h1
				if deaf > 25:
					side = -side
					deaf = 0
				at = _ear_spot(w, cr.isl, mid, Vector3(ax.z, 0, -ax.x).normalized() * side)
			ch.global_position = Vector3(at.x, cr.ground_y(at.x, at.z) + 0.05, at.z)
			ch.velocity = Vector3.ZERO
			ch.crouching = true
			if _shooting():
				var to := c.global_position - ch.global_position
				ch.cam_yaw = atan2(-to.x, -to.z)
				if i2 % 60 == 30 and i2 < 700:
					await _snap(w, "theo_%s_%02d_%s" % [id, i2 / 60, st])
			i2 += 1
			await w._wait(0.1)
			t += 0.1
		ch.crouching = false
		print("TRATRON      cuối: sống %s, active %s, phố hiện %s, hợp đồng còn %s, người %s" % [ch.alive, ch.active, cr.visible, (qs.get("data")["active"] as Array).has(q), is_instance_valid(c)])
		_ok(not (qs.get("data")["active"] as Array).has(q) and Game.gold - g0 >= int(q["reward"]), "theo %s: nghe được, xong sau %.0f s, ngoái lại %d lần, +%d vàng" % [id, t, looks, Game.gold - g0])
		_ok(looks >= 1, "theo %s: hắn có ngoái lại" % id)
		(qs.get("data")["active"] as Array).erase(q)
