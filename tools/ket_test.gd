extends RefCounted
## GM_SCENE=daolon GM_PART=ket:<id đảo> GM_KET="x,z;x,z": khối va chạm nào nằm quanh mấy điểm (toạ độ đảo), để tìm vật chắn lối mòn.

static func run(b: BigIsle) -> void:
	b.ensure_built()
	for t: String in OS.get_environment("GM_KET").split(";"):
		var l := Vector2(t.get_slice(",", 0).to_float(), t.get_slice(",", 1).to_float())
		b.terrain.prepare(l)
		await b.get_tree().create_timer(0.6).timeout
		var y := b.th(l.x, l.y)
		print("KET ", l, " đất=", snappedf(y, 0.1))  # no-tr
		for ob: Array in b.obstacles:
			var r := float(ob[3]) if int(ob[0]) == 0 else Vector2(float(ob[3]), float(ob[4])).length()
			if Vector2(float(ob[1]), float(ob[2])).distance_to(l) < r + 2.0:
				print("KET    ", ob)  # no-tr
