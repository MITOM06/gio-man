extends Node
## Kho vũ khí trên mọi tàu người chơi (AQ6): có chỗ, không đè đồ khác, đứng trước giá được, từ cửa phòng đi tới được.
##   tools/run.sh 200 log --headless --path . res://tools/kho_check.tscn

func _ready() -> void:
	var bad := 0
	for spec: Dictionary in Game.SHIPS:
		var why := _check(spec)
		if why != "":
			bad += 1
		print("KHO ", spec.id, " ", "OK" if why == "" else "FAIL " + why)
	print("KHO XONG ", "OK" if bad == 0 else "FAIL %d" % bad)
	get_tree().quit()


func _check(spec: Dictionary) -> String:
	var built := ShipBuilder.build(spec, "player")
	var p: Dictionary = built["profile"]
	var a: Dictionary = built.get("armory", {})
	(built["root"] as Node).free()
	if a.is_empty():
		return "khong co kho"  # no-tr
	var mine := {}
	for f: Dictionary in built["footprints"]:
		if str(f.n) == "kho_vu_khi":
			mine = f
	for f: Dictionary in built["footprints"]:
		if f == mine or int(f.l) != int(mine.l):
			continue
		var lo: Vector3 = f.lo
		var hi: Vector3 = f.hi
		if int(mine.l) == 0 and lo.y > mine.hi.y - 0.05:
			continue
		if lo.x < mine.hi.x and hi.x > mine.lo.x and lo.z < mine.hi.z and hi.z > mine.lo.z and lo.y < mine.hi.y and hi.y > mine.lo.y:
			return "de len %s %s %s" % [f.n, lo, hi]  # no-tr
	for o: Dictionary in built["obstacles_hold"]:
		if int(o.get("level", 1)) != int(a.level):
			continue
		var q := Vector2(clampf(float(o.x), mine.lo.x, mine.hi.x), clampf(float(o.z), mine.lo.z, mine.hi.z))
		if q.distance_to(Vector2(float(o.x), float(o.z))) < float(o.r) - 0.12:
			return "cham vat tron %s" % o  # no-tr
	var obs: Array = (built["obstacles_hold"] as Array).duplicate()
	obs.append_array(ShipLayout.box_obstacles(built["footprints"]))
	var st: Vector3 = a.stand
	if not ShipLayout.is_clear(p, obs, st):
		return "cho dung bi vuong %s" % st  # no-tr
	var z0 := 0.0
	var cab := ShipLayout.cabin(p)
	if int(a.level) == 0:
		z0 = cab.z0
	else:
		for r: Dictionary in ShipLayout.rooms(p):
			if int(r.level) == int(a.level) and str(r.kind) == "cabin":
				z0 = r.z0
	var seen := {}
	var todo: Array = [st]
	while not todo.is_empty():
		var at: Vector3 = todo.pop_back()
		if at.z < z0 + 0.65 and absf(at.x) < 0.7:
			return ""
		for d: Vector2 in [Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)]:
			var to := ShipLayout.walk(p, obs, obs, at, d, true)
			var k := Vector2i(roundi(to.x / 0.15), roundi(to.z / 0.15))
			if not seen.has(k):
				seen[k] = true
				todo.append(to)
	return "khong di toi cua duoc, da dao %d o" % seen.size()  # no-tr
