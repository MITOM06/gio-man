extends Node
## AR5: giá một bước chân trên tàu (ShipLayout.walk và các hàm con), và bảng tra dọc tàu có khớp công thức gốc không.
## Chạy: tools/run.sh 200 <log> --headless --path . res://tools/buoc_test.tscn. In "BUOC OK".
## GM_BAM=1: thêm mã băm của 6.000 bước trên mỗi tàu (làm tròn mm) để so hai bản mã.

func _ready() -> void:
	var bad := 0
	for id: String in ["en_bien", "song_bac", "than_phong", "long_vuong", "hai_yen"]:
		var spec: Dictionary = Game.SHIPS.filter(func(s: Dictionary) -> bool: return s["id"] == id)[0]
		var built := ShipBuilder.build(spec, "player")
		var p: Dictionary = built["profile"]
		var deck: Array = ShipLayout.masts(p, int(spec["masts"])).duplicate()
		for ob: Dictionary in built["obstacles_deck"]:
			deck.append({"x": float(ob.get("x", 0.0)), "z": float(ob["z"]), "r": maxf(0.1, float(ob["r"]) - 0.25)})
		deck.append_array(ShipLayout.box_obstacles((built["foot"] as Array).filter(func(f: Dictionary) -> bool: return int(f.l) == 0)) if built.has("foot") else [])
		var hold: Array = built.get("obstacles_hold", [])
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var L: float = p.L
		var pts: Array = []
		while pts.size() < 6000:
			var z := rng.randf_range(-0.5, 0.52) * L
			var hw := ShipLayout.deck_half_width(p, z)
			if hw < 0.3:
				continue
			var x := rng.randf_range(-hw, hw)
			pts.append([Vector3(x, ShipLayout.floor_y(p, x, z), z), Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.02, 0.08)])
		var SL: Script = load("res://scripts/ship_layout.gd")
		if SL.has_method("_floor_y"):
			var e1 := 0.0
			var e2 := 0.0
			for q: Array in pts:
				var a: Vector3 = q[0]
				e1 = maxf(e1, absf(float(SL.call("_floor_y", p, a.x, a.z)) - ShipLayout.floor_y(p, a.x, a.z)))
				e2 = maxf(e2, absf(float(SL.call("_deck_half_width", p, a.z)) - ShipLayout.deck_half_width(p, a.z)))
			print("BUOC %s lech lon nhat: cao %.5f m, nua be ngang %.5f m" % [id, e1, e2])
			if e1 > 0.002 or e2 > 0.002:
				bad += 1
		var out: Array = []
		for r in 2:      # lượt đầu còn xếp ô vật cản, điền bảng
			var t0 := Time.get_ticks_usec()
			out.clear()
			for q: Array in pts:
				out.append(ShipLayout.walk(p, deck, hold, q[0], q[1], true, true, true))
			if r == 1:
				print("BUOC %s walk %.2f us (%d vat can)" % [id, (Time.get_ticks_usec() - t0) / 6000.0, deck.size()])
		if OS.get_environment("GM_BAM") != "":
			var h := 0
			for v: Vector3 in out:
				h = hash([h, roundi(v.x * 500.0), roundi(v.y * 500.0), roundi(v.z * 500.0)])
			print("BUOC %s bam %d" % [id, h])
			var f := FileAccess.open(OS.get_environment("GM_BAM") + "_" + id + ".txt", FileAccess.WRITE)
			for v: Vector3 in out:
				f.store_line("%.4f %.4f %.4f" % [v.x, v.y, v.z])
		var fns := {"floor_y": func(a: Vector3, _d: Vector2) -> void: ShipLayout.floor_y(p, a.x, a.z),
			"deck_half_width": func(a: Vector3, _d: Vector2) -> void: ShipLayout.deck_half_width(p, a.z),
			"stair_at": func(a: Vector3, _d: Vector2) -> void: ShipLayout.stair_at(p, a),
			"_surface": func(a: Vector3, _d: Vector2) -> void: ShipLayout._surface(p, a.x, a.z, a.y, true, true),
			"_slide": func(a: Vector3, d: Vector2) -> void: ShipLayout._slide(deck, -1, a, a + Vector3(d.x, 0, d.y)),
			"_door+wall": func(a: Vector3, d: Vector2) -> void:
				ShipLayout._door_blocks(p, a, a + Vector3(d.x, 0, d.y))
				ShipLayout._cabin_wall_blocks(p, a, a + Vector3(d.x, 0, d.y)),
			"in_cabin": func(a: Vector3, _d: Vector2) -> void: ShipLayout.in_cabin(p, a),
			"deck_of": func(a: Vector3, _d: Vector2) -> void: ShipLayout.deck_of(p, a),
			"rong": func(_a: Vector3, _d: Vector2) -> void: pass}
		var line := ""
		for k: String in fns:
			var c: Callable = fns[k]
			var t1 := Time.get_ticks_usec()
			for q: Array in pts:
				c.call(q[0], q[1])
			line += "%s=%.2f " % [k, (Time.get_ticks_usec() - t1) / 6000.0]
		print("BUOC %s %s" % [id, line])
	print("BUOC ", "OK" if bad == 0 else "FAIL")
	get_tree().quit(0 if bad == 0 else 1)
