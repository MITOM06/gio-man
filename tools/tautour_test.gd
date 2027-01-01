extends RefCounted
## GM_SCENE=tautour: gộp "crew" + "decks" cho nhiều loại tàu trong một lượt (mỗi lượt riêng phải xếp hàng máy rất lâu).
## GM_SHIPS=<id>[,id] (trống = cả danh mục). Với từng tàu: mọi trạm đứng được, người dự bị tới thế chỗ pháo thủ tầng
## dưới cùng, cả tàu đổi trạm không ai kẹt / bị nhấc qua đồ, người chơi đi hết các phòng rồi lên lại boong.
## In "TAUTOUR OK" / "TAUTOUR FAIL [...]". Chạy: --headless --fixed-fps 30.

static var _bad: Array = []


static func _ok(c: bool, tag: String, info := "") -> void:
	print("TAUTOUR ", tag, " ok=", c, " ", info)  # no-tr
	if not c:
		_bad.append(tag)


static func run(w: Node) -> void:
	_bad = []
	var ids := OS.get_environment("GM_SHIPS").split(",", false)
	for spec: Dictionary in Game.SHIPS:
		var id := str(spec["id"])
		if not ids.is_empty() and not id in ids:
			continue
		await w._b2_reset(id)
		w._force_alarm = true
		w._update_alarm()
		await _crew(w, id)
		w._force_alarm = false
		await _rooms(w, id)
	print("TAUTOUR OK" if _bad.is_empty() else "TAUTOUR FAIL %s" % [_bad])  # no-tr


static func _crew(w: Node, id: String) -> void:
	var s: Ship = w.player_ship
	var hold_ob: Array = s.built.get("obstacles_hold", [])
	for st: Dictionary in s.get_meta("stations"):
		if str(st.kind) != "top" and not Crew._standable(s.prof, s.obstacles, hold_ob, st.pos):
			_ok(false, "%s:tram_%s" % [id, st.kind], str(st.pos))
	var all := func() -> Array: return s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).alive)
	# Mọi người về trạm (báo động) rồi mới thử.
	var t := 0.0
	while t < 60.0 and (all.call() as Array).any(func(c: Fighter) -> bool: return not c.route.is_empty()):
		await w._wait(0.5)
		t += 0.5
	var victim: Fighter = null
	var low := int(s.prof.n) - 1 + (1 if int(s.prof.n) == 1 else 0)
	for c: Fighter in all.call():
		if str(c.station.kind) == "gun" and (victim == null or ShipLayout.deck_of(s.prof, c.position) == low):
			victim = c
	var slot: int = victim.station.idx
	victim.hurt(9999.0, null, "sword")
	await w._wait(0.3)
	var who: Fighter = null
	for c: Fighter in all.call():
		if int(c.station.get("idx", -1)) == slot:
			who = c
	t = 0.0
	while who != null and not who.at_station() and t < 40.0:
		await w._wait(0.5)
		t += 0.5
	_ok(who != null and who.at_station(), id + ":the_cho", "%.1f giây" % t if who == null else "%.1f giây, đứng %s, trạm %s" % [t, who.position, who.station.pos])  # no-tr
	# Đổi trạm chéo cả tàu. Chọn GM_SHIPS thì đổi 6 lượt: chỗ kẹt trong lối hẹp chỉ lộ ra tuỳ ai về trạm trước.
	for turn in (1 if OS.get_environment("GM_SHIPS") == "" else 6):
		Fighter.route_snaps = 0
		Fighter.way_asks = 0
		var people: Array = (all.call() as Array).filter(func(c: Fighter) -> bool: return str(c.station.kind) != "top")
		var sts: Array = people.map(func(c: Fighter) -> Dictionary: return c.station)
		for k in people.size():
			(people[k] as Fighter).assign(sts[(k + people.size() / 2) % people.size()])
		t = 0.0
		var moving: Array = people
		while not moving.is_empty() and t < 60.0:
			await w._wait(0.5)
			t += 0.5
			moving = people.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not (c as Fighter).at_station())
		for c: Fighter in moving:
			_around(s, c)
		_ok(moving.is_empty() and Fighter.route_snaps == 0, id + ":doi_tram", "%.1f giây, kẹt %d, bị nhấc %d / %d người, nhường lối %d %s" % [t, moving.size(), Fighter.route_snaps, people.size(), Fighter.way_asks,  # no-tr
			moving.map(func(c: Fighter) -> String: return "%s->%s" % [c.position.snappedf(0.01), (c.station.pos as Vector3).snappedf(0.01)])])


static func _rooms(w: Node, id: String) -> void:
	var s: Ship = w.player_ship
	var ch: Node = w.character
	w._enter_deck(ShipLayout.gangway(s.prof, 1.0), 0.0)
	await w._wait(0.5)
	await w._test_decks()
	_ok(str(ch.level) == "deck", id + ":len_boong")
	w._enter_sail()
	await w._wait(0.3)


## Ai kẹt thì in lộ trình và những người (đứng / nằm) quanh đó.
static func _around(s: Ship, c: Fighter) -> void:
	print("TAUTOUR  kẹt ", c.position.snappedf(0.01), " lộ trình ", c.route.slice(0, 4), " bước qua ", c.over_t, " đích ", c.station.pos)  # no-tr
	for o_v: Variant in s.crew + s.get_tree().get_nodes_in_group("fighters"):
		if is_instance_valid(o_v) and o_v != c and (o_v as Node3D).get("ship") == s and (o_v as Node3D).position.distance_to(c.position) < 1.6:
			var o := o_v as Fighter
			print("TAUTOUR   cạnh ", o.position.snappedf(0.01), " sống ", o.alive, " trạm ", o.station.get("kind", ""), " tại trạm ", o.at_station(), " lộ trình ", o.route.size())  # no-tr
	for b: Variant in Bodies.now._still.get(s.get_instance_id(), {}).values():
		for e: Variant in b:
			if (e.pos as Vector3).distance_to(c.position) < 1.0:
				print("TAUTOUR   nằm ", (e.pos as Vector3).snappedf(0.01), " cứng ", e.core, " ", (e.node as Node).get_class())  # no-tr
