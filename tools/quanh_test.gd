extends RefCounted
## GM_SCENE=quanh GM_SHIP=<tàu> GM_AT=x,y,z: in vật cản quanh một điểm trên tàu (soi chỗ thuỷ thủ hay kẹt) và bản đồ ô 0,1 m:
## "." đi được, "#" vướng. Điểm đang soi là "o".


static func run(w: Node) -> void:
	await w._b2_reset(OS.get_environment("GM_SHIP"))
	var s: Ship = w.player_ship
	var a := OS.get_environment("GM_AT").split(",")
	var at := Vector3(float(a[0]), float(a[1]), float(a[2]))
	var lv := ShipLayout.deck_of(s.prof, at)
	var hold: Array = s.built.get("obstacles_hold", [])
	print("QUANH ", s.spec["id"], " tầng ", lv, " sàn ", ShipLayout.floor_y(s.prof, at.x, at.z))  # no-tr
	for o: Dictionary in preload("res://scripts/noclip_test.gd").solids(s):
		if int(o.l) == lv and o.hi.x > at.x - 1.6 and o.lo.x < at.x + 1.6 and o.hi.z > at.z - 1.6 and o.lo.z < at.z + 1.6:
			print("QUANH  ", o.n, " ", (o.lo as Vector3).snappedf(0.01), " .. ", (o.hi as Vector3).snappedf(0.01))
	for st: Dictionary in s.get_meta("stations"):
		if (st.pos as Vector3).distance_to(at) < 1.8:
			print("QUANH  trạm ", st.kind, " ", (st.pos as Vector3).snappedf(0.01))  # no-tr
	for j in range(-16, 17):
		var line := ""
		for i in range(-16, 17):
			var p := at + Vector3(i * 0.1, 0, j * 0.1)
			line += "o" if i == 0 and j == 0 else ("." if Crew._standable(s.prof, s.obstacles, hold, p) else "#")
		print("QUANH  z=%6.2f %s" % [at.z + j * 0.1, line])
