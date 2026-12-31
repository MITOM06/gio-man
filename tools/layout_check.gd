extends Node
## Kiểm bố trí tàu: loang khắp tàu bằng đúng hàm đi bộ của nhân vật (ShipLayout.walk).
## Chạy: godot --headless --path . res://tools/layout_check.tscn  (GM_SHIPS=id,... : chỉ mấy tàu đó)

const STEP := 0.25
const EXPECT_DECKS := {
	"thuyen_chai": 1, "en_bien": 1, "hai_yen": 1, "song_bac": 2, "manh_ho": 2,
	"bao_tap": 2, "than_phong": 3, "hoang_long": 3, "long_vuong": 4,
	"cat_song": 1, "sam_dem": 2, "dieu_hau": 2, "hai_thuong": 2, "mui_lao": 2,
	"kinh_ngu": 2, "duoc_troi": 1, "dong_an": 3, "kho_vang": 3, "thanh_tri": 4,
	"vien_duong": 4, "hai_de": 4, "ngai_bien": 5,
}


const FACTIONS := ["player", "pirate@dau_lau", "pirate@ran_luc", "pirate@ca_nham", "navy@dong_lam", "merchant@bach_hai"]


func _ready() -> void:
	var fails: Array = []
	var sizes := {}
	var only := OS.get_environment("GM_SHIPS").split(",", false)
	for spec: Dictionary in Game.SHIPS:
		if not only.is_empty() and not str(spec["id"]) in only:
			continue
		# Mỗi phe bày boong một kiểu (scripts/deck_clutter.gd): kiểu nào cũng phải đi lại được khắp tàu.
		for fac: String in FACTIONS:
			var err := _check(spec, fac)
			if err != "":
				fails.append("%s (%s): %s" % [spec["id"], fac, err])
		var key := Vector4(spec["length"], spec["beam"], spec["freeboard"], spec["draft"])
		if sizes.has(key):
			fails.append("%s trùng cỡ với %s (ShipLayout nhớ theo cỡ)" % [spec["id"], sizes[key]])
		sizes[key] = spec["id"]
	for f: String in fails:
		print("LAYOUT FAIL ", f)
	if fails.is_empty():
		print("LAYOUT OK")
	get_tree().quit(0 if fails.is_empty() else 1)


func _key(v: Vector3) -> Vector3i:
	return Vector3i(roundi(v.x / STEP), roundi(v.y / 0.35), roundi(v.z / STEP))


func _flood(p: Dictionary, deck_ob: Array, hold_ob: Array, start: Vector3, deck_only := false) -> Dictionary:
	var seen := {_key(start): start}
	var queue: Array = [start]
	var head := 0
	var bad := ""
	while head < queue.size():
		var at: Vector3 = queue[head]
		head += 1
		for d: Vector2 in [Vector2(STEP, 0), Vector2(-STEP, 0), Vector2(0, STEP), Vector2(0, -STEP)]:
			var to: Vector3 = ShipLayout.walk(p, deck_ob, hold_ob, at, d, true, true, true)      # crew = true: thang miệng hầm (người chơi đi bằng F)
			# Bước hụt từ bậc boong lái xuống boong chính là hành vi sẵn có.
			var ledge := to.y < at.y and ShipLayout.deck_of(p, at) == 0 and ShipLayout.deck_of(p, to) == 0 \
				and ShipLayout.stair_at(p, at).is_empty()
			if absf(to.y - at.y) > 0.6 and not ledge:
				bad = "đổi cao %.2f m tại %s -> %s" % [to.y - at.y, at, to]
				continue
			if deck_only and (ShipLayout.deck_of(p, to) != 0 or ShipLayout.in_cabin(p, to)):
				continue
			var k := _key(to)
			if not seen.has(k):
				seen[k] = to
				queue.append(to)
	return {"nodes": seen.values(), "bad": bad}


## Tổ pháo trên boong phải bước tới được cả hai bên đuôi khẩu của mình (xuồng, đồ bày kê sát quá là thành hốc kín).
func _gun_posts(foot: Array, nodes: Array) -> String:
	for f: Dictionary in foot:
		if int(f.l) != 0 or not str(f.n).begins_with("phao") or str(f.n).begins_with("phao_duoi"):
			continue
		var sx := signf((f.lo as Vector3).x + (f.hi as Vector3).x)
		var x: float = (f.lo.x if sx > 0.0 else f.hi.x) - 0.41 * sx
		for dz: float in [-0.45, 0.45]:
			var z: float = (f.lo.z + f.hi.z) * 0.5 + dz
			if not nodes.any(func(v: Vector3) -> bool: return Vector2(v.x - x, v.z - z).length() < 0.5):
				return "tổ pháo %s không tới được chỗ đứng (%.2f, %.2f)" % [f.n, x, z]
	return ""


## Đồ bày không được quây kín góc nào to: mọi chỗ đứng được trên boong phải nối với phần đã đi tới.
func _free_share(p: Dictionary, deck_ob: Array, nodes: Array) -> String:
	var got := {}
	for v: Vector3 in nodes:
		got[Vector2i(roundi(v.x / 0.3), roundi(v.z / 0.3))] = true
	var rng := ShipLayout.deck_range(p)
	var miss := 0
	var all := 0
	var at := Vector3.ZERO
	var z := ShipLayout.z_of(p, rng.x) + 0.3
	while z < ShipLayout.z_of(p, rng.y) - 0.3:
		var hw := ShipLayout.deck_half_width(p, z)
		var x := -hw + 0.1
		while x < hw - 0.1:
			var q := Vector3(x, ShipLayout.floor_y(p, x, z), z)
			if not ShipLayout.in_hole(p, x, z) and ShipLayout.is_clear(p, deck_ob, q) and ShipLayout.stair_at(p, q).is_empty():
				all += 1
				var c := Vector2i(roundi(x / 0.3), roundi(z / 0.3))
				var near := false
				for i in range(-1, 2):
					for j in range(-1, 2):
						near = near or got.has(c + Vector2i(i, j))
				if not near:
					miss += 1
					at = q
			x += 0.3
		z += 0.3
	if miss > all * 0.06:      # khe hở sau khẩu pháo, sau thùng sát mạn: người không lọt vào
		return "%d/%d chỗ trên boong không tới được, vd %s" % [miss, all, at]
	return ""


func _check(spec: Dictionary, fac: String) -> String:
	var n: int = int(spec.get("decks", 0))
	if n != int(EXPECT_DECKS[spec["id"]]):
		return "decks = %d, cần %d" % [n, EXPECT_DECKS[spec["id"]]]
	var built := ShipBuilder.build(spec, fac)
	var p: Dictionary = built["profile"]
	var deck_ob: Array = ShipLayout.masts(p, int(spec["masts"])).duplicate()
	for ob: Dictionary in built["obstacles_deck"]:
		deck_ob.append({"x": float(ob.get("x", 0.0)), "z": float(ob["z"]), "r": maxf(0.1, float(ob["r"]) - 0.25)})
	var hold_ob: Array = built["obstacles_hold"]
	for box: Dictionary in ShipLayout.box_obstacles(built["footprints"]):
		if int(box.level) == 0:
			deck_ob.append(box)
		hold_ob.append(box)
	(built["root"] as Node).free()

	var st: Array = ShipLayout.stairs(p)
	if st.size() != n:
		return "có %d cầu thang, cần %d" % [st.size(), n]
	var s0: Dictionary = st[0]
	var zt: float = float(s0.z_top) - signf(float(s0.z_bot) - float(s0.z_top)) * 0.5
	var xm: float = (float(s0.x0) + float(s0.x1)) * 0.5
	var start := Vector3(xm, ShipLayout.floor_y(p, xm, zt), zt)
	# Khoang dưới giống nhau ở mọi phe: chỉ xét kỹ một lần (tàu người chơi), phe khác chỉ xét mặt boong.
	var deck_only := fac != "player"
	var res := _flood(p, deck_ob, hold_ob, start, deck_only)
	if res.bad != "":
		return res.bad
	var nodes: Array = res.nodes

	var bow := start
	var stern := start
	var half := {}
	for v: Vector3 in nodes:
		if ShipLayout.deck_of(p, v) != 0 or ShipLayout.in_cabin(p, v):
			continue
		if v.z < bow.z:
			bow = v
		if v.z > stern.z:
			stern = v
	var tip := ShipBuilder.z_at(p, 0.0, ShipBuilder.deck_y(p, 0.0))
	var tail := ShipBuilder.z_at(p, 1.0, ShipBuilder.deck_y(p, 1.0))
	print("ENDS ", spec["id"], " ", fac, " mũi còn ", snappedf(bow.z - tip, 0.01), " m, đuôi còn ", snappedf(tail - stern.z, 0.01), " m")  # no-tr
	# Phải ra được tới sát chỗ mạn chụm ở mũi và sát lan can đuôi.
	# Mũi: xà mũi (bowsprit) chui lên giữa boong rồi tì lên sống mũi; deck_range đã lùi về chỗ còn đủ đứng hai bên nó,
	# nên so với mép deck_range (và chặn trên 2,2 m tính từ sống mũi để deck_range có lùi quá cũng lộ ra).
	if bow.z - ShipLayout.z_of(p, ShipLayout.deck_range(p).x) > 0.4 or bow.z - tip > 2.2 or tail - stern.z > 0.6:
		return "không ra tận đầu tàu: mũi còn %.2f m, đuôi còn %.2f m" % [bow.z - tip, tail - stern.z]
	var shut := _gun_posts(built["footprints"], nodes)
	if shut != "":
		return shut
	if deck_only:
		return _free_share(p, deck_ob, nodes)
	var deepest := start
	var reached := {}
	for v: Vector3 in nodes:
		var i := ShipLayout.deck_of(p, v)
		reached[i] = true
		if v.y < deepest.y:
			deepest = v
		var t := ShipLayout.t_of(p, v.z)
		if i > 0 and absf(v.x) > ShipBuilder.half_breadth(p, t, v.y + 0.6):
			return "ra ngoài thân tại %s (tầng %d)" % [v, i]
	for i in n + 1:
		if not reached.has(i):
			return "không tới được tầng %d" % i

	for r: Dictionary in ShipLayout.rooms(p):
		var found := 0
		for v: Vector3 in nodes:
			if ShipLayout.deck_of(p, v) == int(r.level) and v.z > float(r.z0) + 0.2 and v.z < float(r.z1) - 0.2:
				found += 1
		if found < 20:
			return "khoang %s tầng %d chỉ có %d điểm đi được (z %.1f..%.1f)" % [r.kind, r.level, found, r.z0, r.z1]
		# Phải đi được suốt chiều dài khoang, không chỉ đứng ở cửa (mỗi đoạn 1 m đều có chỗ đặt chân).
		var z: float = float(r.z0) + 1.0
		while z < float(r.z1) - 1.6:
			var any := false
			for v: Vector3 in nodes:
				if ShipLayout.deck_of(p, v) == int(r.level) and absf(v.z - z) < 0.25 and ShipLayout.stair_at(p, v).is_empty():
					any = true
					break
			if not any:
				return "khoang %s tầng %d bị chặn quanh z = %.1f" % [r.kind, r.level, z]
			z += 1.0

	# Khoang thuyền trưởng dưới lầu lái: vào được qua cửa, đi tới tận ghế dưới cửa sổ đuôi, không lọt ra ngoài thân.
	var cab := ShipLayout.cabin(p)
	if not cab.is_empty():
		var inside := 0
		var aft := false
		for v: Vector3 in nodes:
			if not ShipLayout.in_cabin(p, v):
				continue
			inside += 1
			aft = aft or v.z > float(cab.z1) - 1.4
			if absf(v.x) > ShipBuilder.half_breadth(p, ShipLayout.t_of(p, v.z), v.y + 0.6) - 0.3:
				return "cabin ra ngoài thân tại %s" % v
		if inside < 60 or not aft:
			return "cabin chỉ có %d điểm đi được (tới đuôi: %s)" % [inside, aft]

	var back := _flood(p, deck_ob, hold_ob, deepest)
	if back.bad != "":
		return back.bad
	for v: Vector3 in back.nodes:
		if ShipLayout.deck_of(p, v) == 0:
			return ""
	return "từ tầng sâu nhất không về được boong"
