class_name Towns
extends RefCounted
## O2 (30/11): thành phố và làng trên lục địa Đông Lam, mỗi nơi một bố cục riêng (khoá "layout" trong
## mainland.gd SITES). Island gọi plan() trước khi dựng (san nền, chừa chỗ) và build() sau khi dựng cảng.
##   market  — Phố Kim Sa: phố bàn cờ, chợ có mái giữa quảng trường, đình làng trong sân, xưởng đóng thuyền,
##             pháo đài vuông canh bến.
##   citadel — Thành Vọng Hải: khu phố dưới ven cảng, thành tròn trên đồi có tường, gác chuông + nhà nguyện,
##             phố vòng, vườn và ruộng ngoài tường.
##   salt    — Làng Ruộng Muối: ô ruộng muối ven biển, đụn muối, lán, miếu nhỏ, cầu gỗ.
##   pottery — Làng Lò Gốm (trong đất liền): làng một phố, lò rồng nối dài, lò tròn, sân phơi gốm, hố đất sét, giếng.
##   tea     — Làng Đồi Chè (trong đất liền): xóm quanh sân phơi chè, chùa hai tầng mái, đồi chè từng vòng.
## Nhà gộp mesh theo cụm (Island._merge_house / _flush_city), công trình khác gộp vào một GeoKit.Batch;
## mọi vật đứng được đều có va chạm. Đường bộ giữa các nơi do mainland.gd dựng, đi vào ở các cổng (gates).

const EARTH := Color(0.55, 0.47, 0.35)


# ---------- Khung toạ độ (dùng chung cho mainland.gd tính cổng trước khi dựng) ----------

## Bờ thô theo hướng dir từ tâm o (toàn cục), giống Island._find_shore(dir, true).
static func shore(ml: Mainland, o: Vector2, dir: Vector2, radius: float) -> float:
	var r := radius * 1.25
	while r > 0.0:
		if ml.base_height(o.x + dir.x * r, o.y + dir.y * r) > 0.25:
			return r
		r -= 1.0
	return radius * 0.5


## c = tâm khu dân cư (cục bộ), out = hướng ra biển, side = ngang, sh = khoảng cách bờ.
static func frame(ml: Mainland, d: Dictionary) -> Dictionary:
	var o := Vector2(float(d["x"]), float(d["z"]))
	var ang := float(d.get("port_angle", d.get("fort_angle", d.get("shore_angle", 0.0))))
	var out := Vector2.from_angle(deg_to_rad(ang))
	var sh := shore(ml, o, out, float(d["r"]))
	var c := Vector2.ZERO
	var kind := str(d.get("kind", ""))
	if d.has("port"):
		c = out * (sh - 42.0)          # = Island.town_center
	elif str(d.get("layout", "")) == "salt":
		c = out * (sh - 78.0)
	elif kind == "village":
		c = out * (sh - 36.0)
	elif kind == "fort":
		c = out * (sh - 34.0)
	return {"c": c, "out": out, "side": Vector2(-out.y, out.x), "shore": sh}


static func _p(fr: Dictionary, a: float, b: float) -> Vector2:
	return (fr["c"] as Vector2) - (fr["out"] as Vector2) * a + (fr["side"] as Vector2) * b


## Cổng ra đường bộ (toạ độ cục bộ quanh tâm điểm).
static func gates(ml: Mainland, d: Dictionary) -> Array:
	var fr := frame(ml, d)
	var c: Vector2 = fr["c"]
	var side: Vector2 = fr["side"]
	match str(d.get("layout", "")):
		"market":
			return [_p(fr, 248.0, 0.0), _p(fr, 160.0, -112.0), _p(fr, 160.0, 112.0)]
		"citadel":
			return [_p(fr, 262.0, 0.0), _p(fr, 66.0, -106.0), _p(fr, 66.0, 106.0)]
		"salt":
			return [c - side * 52.0, c + side * 52.0]
		"pottery":
			return [c - side * 62.0, c + side * 62.0]
		"tea":
			return [c - side * 46.0, c + side * 46.0]
	if str(d.get("id", "")) == "lam_hai":
		return [_p(fr, 130.0, -104.0), _p(fr, 130.0, 104.0)]
	match str(d.get("kind", "")):
		"fort":
			return [c - side * (Island.FORT_R + 16.0), c + side * (Island.FORT_R + 16.0)]
		"village":
			return [c - side * 34.0, c + side * 34.0]
	return [c]


# ---------- Lên kế hoạch (trước khi dựng địa hình / nhà) ----------

static func plan(I: Island) -> void:
	var fr := frame(Island.mainland, I.def)
	if I.has_port:
		fr["c"] = I.town_center
	I._special["town"] = fr
	I.gates = gates(Island.mainland, I.def)
	var c: Vector2 = fr["c"]
	var out: Vector2 = fr["out"]
	var side: Vector2 = fr["side"]
	I.walk_center = c
	match str(I.def["layout"]):
		"market":
			for f: Array in [[105.0, -62.0, 66.0, 3.4], [105.0, 62.0, 66.0, 3.4], [160.0, 0.0, 72.0, 3.8],
					[205.0, -62.0, 60.0, 4.2], [205.0, 62.0, 60.0, 4.2], [236.0, 0.0, 40.0, 4.4],
					[-8.0, -112.0, 32.0, 4.0], [8.0, 96.0, 34.0, 3.0]]:
				I._flats.append([_p(fr, f[0], f[1]), float(f[2]), float(f[3])])
			I._blocked.append([_p(fr, 160.0, 0.0), 120.0])
			I._blocked.append([_p(fr, -8.0, -112.0), 30.0])
			I._blocked.append([_p(fr, 8.0, 96.0), 32.0])
			I.earth_zones.append([_p(fr, 160.0, 0.0), 118.0, 94.0, EARTH, 0.8])
			I.earth_zones.append([_p(fr, 8.0, 96.0), 30.0, 18.0, Color(0.50, 0.43, 0.33), 0.8])
		"citadel":
			var K := _p(fr, 190.0, 0.0)
			var hk := clampf(I._raw_height(K.x, K.y), 7.0, 12.0)
			fr["hk"] = hk
			for f2: Array in [[78.0, -46.0, 46.0, 3.2], [78.0, 46.0, 46.0, 3.2], [92.0, 0.0, 40.0, 3.4]]:
				I._flats.append([_p(fr, f2[0], f2[1]), float(f2[2]), float(f2[3])])
			I._flats.append([_p(fr, 132.0, 0.0), 26.0, (3.4 + hk) * 0.5])
			I._flats.append([K, 82.0, hk])
			for sg: float in [-1.0, 1.0]:
				var G := _p(fr, 168.0, 124.0 * sg)
				I._flats.append([G, 30.0, clampf(I._raw_height(G.x, G.y), 2.6, hk)])
				I._blocked.append([G, 27.0])
			I._blocked.append([K, 82.0])
			I._blocked.append([_p(fr, 85.0, 0.0), 68.0])
			I.earth_zones.append([K, 70.0, 50.0, EARTH, 0.7])
		"salt":
			var pc := out * (float(fr["shore"]) - 34.0)
			fr["pc"] = pc
			I._flats.append([c, 46.0, 3.0])
			I._flats.append([pc, 32.0, 1.8])
			I._blocked.append([c, 42.0])
			I._blocked.append([pc, 32.0])
			I.earth_zones.append([c, 36.0, 20.0, EARTH, 0.7])
			I.earth_zones.append([pc, 31.0, 24.0, Color(0.76, 0.74, 0.68), 0.85])
			I._roads.append([c - side * 50.0, c + side * 50.0, 3.4])
			I._roads.append([c + out * 6.0, pc - out * 14.0, 2.4])
		"pottery":
			var h0 := clampf(I._raw_height(c.x, c.y), 2.6, 220.0)
			fr["h0"] = h0
			I._flats.append([c, 66.0, h0])
			I._blocked.append([c, 60.0])
			I.earth_zones.append([c, 50.0, 28.0, EARTH, 0.6])
			I.earth_zones.append([c + out * 44.0 + side * 26.0, 13.0, 7.0, Color(0.60, 0.34, 0.22), 0.9])
			I._roads.append([c - side * 60.0, c + side * 60.0, 3.6])
		"tea":
			var h1 := clampf(I._raw_height(c.x, c.y), 2.6, 220.0)
			fr["h0"] = h1
			I._flats.append([c, 48.0, h1])
			I._blocked.append([c, 100.0])
			I.earth_zones.append([c, 34.0, 20.0, EARTH, 0.6])
			I._roads.append([c - side * 46.0, c + side * 46.0, 3.0])


# ---------- Dựng ----------

static func build(I: Island) -> void:
	var fr: Dictionary = I._special["town"]
	var t := TownBuild.new()
	t.I = I
	t.fr = fr
	t.c = fr["c"]
	t.out = fr["out"]
	t.side = fr["side"]
	t.rng.seed = int(I.def["seed"]) * 13 + 5
	t.sb = Settlement.new()
	t.sb.isl = I
	t.sb.rng.seed = int(I.def["seed"]) + 9
	t.b = GeoKit.Batch.new(Vector3(t.c.x, 0.0, t.c.y))
	t.small = GeoKit.Batch.new(Vector3(t.c.x, 0.0, t.c.y))
	t.variant = int(I.def["seed"]) * 3
	match str(I.def["layout"]):
		"market":
			t.market()
		"citadel":
			t.citadel()
		"salt":
			t.salt()
		"pottery":
			t.pottery()
		"tea":
			t.tea()
	t.finish()


class TownBuild:
	var I: Island
	var fr: Dictionary
	var c := Vector2.ZERO
	var out := Vector2.RIGHT
	var side := Vector2.UP
	var rng := RandomNumberGenerator.new()
	var sb: Settlement
	var b: GeoKit.Batch
	var small: GeoKit.Batch
	var lots: Array = []
	var placed: Array = []        # [tâm, bán kính] nhà / công trình đã đặt (khỏi chồng lên nhau)
	var walls_acc := {}
	var variant := 0

	func P(a: float, bb: float) -> Vector2:
		return c - out * a + side * bb

	func h(p: Vector2) -> float:
		return I.height_local(p.x, p.y)

	func g3(p: Vector2, dy := 0.0) -> Vector3:
		return Vector3(p.x, I.height_local(p.x, p.y) + dy, p.y)

	func yaw_of(dir: Vector2) -> float:
		return atan2(dir.x, dir.y)

	func is_open(p: Vector2, r: float) -> bool:
		for q: Array in placed:
			if p.distance_to(q[0]) < r + float(q[1]):
				return false
		return true

	func claim(p: Vector2, r: float) -> void:
		placed.append([p, r])

	func finish() -> void:
		I._flush_city(lots)
		I.houses_built += lots.size()
		if not walls_acc.is_empty():
			var mi := MeshInstance3D.new()
			mi.name = "TownWalls"
			mi.mesh = Island._soup_commit(walls_acc)
			mi.visibility_range_end = 2600.0
			I.add_child(mi)
		b.flush(I, "TownWorks", 2600.0, true)
		small.flush(I, "TownProps", 420.0, false)

	# ----- Khối dựng chung -----

	## Một căn nhà (gộp mesh) nếu chỗ còn trống. face = hướng mặt tiền.
	func house(p: Vector2, face: Vector2, W: int, D: int, floors: int, brick: bool) -> bool:
		var r := maxf(W, D) * 0.55
		if not is_open(p, r):
			return false
		if I._merge_house(lots, p, yaw_of(face), W, D, floors, brick, variant):
			variant += 1
			claim(p, r)
			return true
		return false

	## Nhà hai bên một phố thẳng a -> b, lùi off m khỏi tim đường, mặt tiền quay vào phố.
	func street(a: Vector2, bb: Vector2, off: float, step: float, floors_max: int, brick_p: float, sides := [-1.0, 1.0]) -> void:
		var d := bb - a
		var L := d.length()
		var dir := d / L
		var nrm := Vector2(-dir.y, dir.x)
		var t := step * 0.5
		while t < L - step * 0.3:
			for sx: float in sides:
				var W: int = [4, 4, 6][rng.randi() % 3]
				var D: int = [6, 8][rng.randi() % 2]
				house(a + dir * t + nrm * sx * (off + D * 0.5), -nrm * sx, W, D, 1 + rng.randi() % floors_max, rng.randf() < brick_p)
			t += step

	## Điểm đi lại cho đám đông dọc một đường (mỗi ~6 m, lệch ngang lat).
	func walk_line(a: Vector2, bb: Vector2, lats: Array) -> void:
		var L := a.distance_to(bb)
		var n := maxi(1, int(L / 6.0))
		var dir := (bb - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		for i in n + 1:
			for lat: float in lats:
				I.walk_pts.append(a.lerp(bb, i / float(n)) + nrm * lat)

	func walk_ring(cc: Vector2, r: float, n: int) -> void:
		for i in n:
			I.walk_pts.append(cc + Vector2.from_angle(TAU * i / n) * r)

	## Mái ngói (hoặc tranh) hai dốc, đỉnh theo trục Z cục bộ; có va chạm (đứng / leo lên được).
	func roof(at: Vector2, base_y: float, yaw: float, W: int, D: int, ky := 1.0, thatch := false) -> void:
		var soup: Array = Island._roof_soup(W, D, 0.0, "roof_tile")
		var sf: Array = soup[0]
		var mat: Material = Settlement.m_thatch() if thatch else Island._roof_tile_mat()
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, ky, 1.0)), Vector3(at.x, base_y, at.y))
		b._add("thatch" if thatch else "roof_tile", mat, [sf[2], sf[3], sf[4]], xf)
		var hw := W * 0.5 + 0.6
		var hd := D * 0.5 + 0.35
		var top := (0.57 * W + 1.3) * ky
		var cs := ConvexPolygonShape3D.new()
		cs.points = PackedVector3Array([
			Vector3(-hw, -0.4 * ky, -hd), Vector3(hw, -0.4 * ky, -hd), Vector3(0, top, -hd),
			Vector3(-hw, -0.4 * ky, hd), Vector3(hw, -0.4 * ky, hd), Vector3(0, top, hd),
		])
		I._add_shape(cs, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, base_y, at.y)))

	## Nhà kiểu đình / chùa / chợ: cột tròn quanh, tường bao bên trong (hoặc để trống), mái lớn.
	## Trả về độ cao chân nhà.
	func hall(at: Vector2, face: Vector2, W: int, D: int, col_h: float, walled: bool, ky: float, col_mat: Material, wall_mat: Material, thatch := false) -> float:
		var yaw := yaw_of(face)
		var bs := Basis(Vector3.UP, yaw)
		var y := h(at)
		for cx: float in [-0.5, 0.5]:
			for cz: float in [-0.5, 0.5]:
				var q := at + Vector2(cos(yaw), -sin(yaw)) * (W * cx) + face * (D * cz)
				y = maxf(y, h(q))
		var base := Vector3(at.x, y, at.y)
		# Nền đá thấp (nhô 8 cm, đi lên được).
		b.box(Settlement.m_stone(), Vector3(W + 1.6, 0.6, D + 1.6), Transform3D(bs, base + Vector3(0, -0.22, 0)), 0.06)
		var nx := maxi(2, int(round(W / 3.0)) + 1)
		var nz := maxi(2, int(round(D / 3.2)) + 1)
		for ix in nx:
			for iz in nz:
				if ix != 0 and ix != nx - 1 and iz != 0 and iz != nz - 1:
					continue
				var lx := -W * 0.5 + W * ix / float(nx - 1)
				var lz := -D * 0.5 + D * iz / float(nz - 1)
				var cp := base + bs * Vector3(lx, 0.0, lz)
				b.cyl(col_mat, cp, cp + Vector3(0, col_h, 0), 0.2, 0.17, 10, true)
				b.box(Settlement.m_stone(), Vector3(0.55, 0.25, 0.55), Transform3D(bs, cp + Vector3(0, 0.12, 0)), 0.04)
				I._collide_cyl(cp, 0.24, col_h)
		# Xà đầu cột.
		for sz: float in [-0.5, 0.5]:
			b.box(Settlement.m_dark(), Vector3(W + 0.4, 0.3, 0.3), Transform3D(bs, base + bs * Vector3(0, col_h, D * sz)), 0.03)
		for sx: float in [-0.5, 0.5]:
			b.box(Settlement.m_dark(), Vector3(0.3, 0.3, D + 0.4), Transform3D(bs, base + bs * Vector3(W * sx, col_h, 0)), 0.03)
		if walled:
			var iw := W - 1.6
			var idp := D - 1.6
			b.box(wall_mat, Vector3(iw, col_h, idp), Transform3D(bs, base + Vector3(0, col_h * 0.5, 0)), 0.04)
			I._collide_box(base + Vector3(0, col_h * 0.5, 0), Vector3(iw, col_h, idp), yaw)
			# Cửa bức bàn gỗ ở mặt trước.
			var nd := maxi(1, int(iw / 1.6))
			for k in nd:
				var dx := -iw * 0.5 + (k + 0.5) * iw / nd
				b.box(Settlement.m_dark(), Vector3(iw / nd - 0.12, col_h - 0.5, 0.08), Transform3D(bs, base + bs * Vector3(dx, (col_h - 0.5) * 0.5 + 0.1, idp * 0.5 + 0.03)), 0.01)
		roof(at, y + col_h + 0.15, yaw, W, D, ky, thatch)
		# Đầu đao: bốn góc mái cong vểnh (khối nghiêng), bờ nóc có hai đầu kìm.
		if not thatch:
			var rt := y + col_h + 0.15 + (0.57 * W + 1.3) * ky
			for sz2: float in [-1.0, 1.0]:
				b.box(Settlement.m_stone(), Vector3(0.5, 0.9, 0.5), Transform3D(bs, base + bs * Vector3(0, rt - y + 0.25, (D * 0.5 + 0.3) * sz2)), 0.08)
				for sx2: float in [-1.0, 1.0]:
					var corner := base + bs * Vector3((W * 0.5 + 0.5) * sx2, col_h - 0.15, (D * 0.5 + 0.3) * sz2)
					b.box(Island._roof_tile_mat(), Vector3(0.35, 0.25, 1.3), Transform3D(bs * Basis(Vector3.RIGHT, -0.55 * sz2) * Basis(Vector3.FORWARD, 0.4 * sx2), corner + Vector3(0, 0.35, 0)), 0.05)
			b.box(Island._roof_tile_mat(), Vector3(0.45, 0.35, D + 0.6), Transform3D(bs, base + bs * Vector3(0, rt - y + 0.05, 0)), 0.05)
		claim(at, maxf(W, D) * 0.6 + 1.0)
		return y

	func lamp(p: Vector2) -> void:
		sb.lamp(b, p, -999.0, rng.randf() * TAU)

	func prop(path: String, p: Vector2, yaw: float, s: float, cr := 0.0, ch := 0.0, dy := 0.0) -> void:
		I._place(path, g3(p, dy), yaw, s, cr, ch)

	## Ruộng: hàng cây trồng trong khung w x d (theo hướng dir), rào quanh.
	func field(cc: Vector2, dir: Vector2, w: float, d: float, crops: Array, fence: bool) -> void:
		var sd := Vector2(-dir.y, dir.x)
		var rows := int(d / 2.4)
		var cols := int(w / 2.4)
		for r in rows:
			var crop: String = crops[r % crops.size()]
			for k in cols:
				var q := cc + sd * (-w * 0.5 + 1.2 + k * 2.4) + dir * (-d * 0.5 + 1.2 + r * 2.4)
				I._mm_add(Island.NATURE + crop + ".glb", g3(q, -0.05), rng.randf() * TAU, 3.0)
		if fence:
			var a0 := cc - sd * (w * 0.5 + 0.6) - dir * (d * 0.5 + 0.6)
			var a1 := cc + sd * (w * 0.5 + 0.6) - dir * (d * 0.5 + 0.6)
			var a2 := cc + sd * (w * 0.5 + 0.6) + dir * (d * 0.5 + 0.6)
			var a3 := cc - sd * (w * 0.5 + 0.6) + dir * (d * 0.5 + 0.6)
			I._fence_line(a0, a1)
			I._fence_line(a1, a2)
			I._fence_line(a2, a3)
			I._fence_line(a3, a3.lerp(a0, 0.62))
		claim(cc, maxf(w, d) * 0.55)

	## Giếng đá có mái nhỏ.
	func well(p: Vector2) -> void:
		var y := h(p)
		var base := Vector3(p.x, y, p.y)
		b.cyl(Settlement.m_stone(), base - Vector3(0, 0.3, 0), base + Vector3(0, 0.85, 0), 1.05, 1.0, 14, true)
		b.cyl(Island._mat(Color(0.06, 0.09, 0.10), 0.1), base + Vector3(0, 0.86, 0), base + Vector3(0, 0.88, 0), 0.8, 0.8, 14, true)
		for sx: float in [-1.0, 1.0]:
			b.box(Settlement.m_dark(), Vector3(0.14, 2.2, 0.14), Transform3D(Basis(), base + Vector3(sx * 0.95, 1.1, 0)), 0.02)
		b.box(Settlement.m_dark(), Vector3(2.1, 0.12, 0.12), Transform3D(Basis(), base + Vector3(0, 2.15, 0)), 0.02)
		small.model(Island.SURVIVAL + "bucket.glb", Transform3D(Basis().scaled(Vector3.ONE * 2.6), base + Vector3(0.4, 0.86, 0.3)))
		I._collide_cyl(base, 1.1, 1.0)
		claim(p, 2.0)

	## Lán mái tranh trên 6 cột (để trống bên dưới).
	func shed(p: Vector2, face: Vector2, W: int, D: int) -> void:
		hall(p, face, W, D, 2.6, false, 0.55, Settlement.m_dark(), null, true)

	## Một đống thùng / bao dưới lán.
	func sacks(p: Vector2, yaw: float, n: int, col: Color) -> void:
		var bs := Basis(Vector3.UP, yaw)
		var y := h(p)
		var m := Island._mat(col, 0.95)
		for i in n:
			var q := Vector3(p.x, y, p.y) + bs * Vector3((i % 3) * 0.75 - 0.75, 0.2 + int(i / 6) * 0.38, int(i / 3) % 2 * 0.6)
			small.box(m, Vector3(0.62, 0.38, 0.5), Transform3D(bs * Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), q), 0.12)
		I._collide_box(Vector3(p.x, y + 0.45, p.y) + bs * Vector3(0, 0, 0.3), Vector3(2.3, 0.9, 1.3), yaw)

	## Đặt dân (NPC nói chuyện được).
	func npc(p: Vector2, outfit: String, display: String, role: String, lines: Array) -> void:
		I._add_npc(p, outfit, display, role, lines)

	# ===================== Phố Kim Sa =====================

	func market() -> void:
		var yaw_out := yaw_of(out)
		# Phố: đại lộ, ba phố ngang, hai phố dọc, quảng trường chợ.
		I._road_strip([P(46.0, 0.0), P(244.0, 0.0)], 6.0)
		for a: float in [100.0, 215.0]:
			I._road_strip([P(a, -106.0), P(a, 106.0)], 4.5)
		for sg: float in [-1.0, 1.0]:
			I._road_strip([P(60.0, 52.0 * sg), P(236.0, 52.0 * sg)], 3.6)
			I._road_strip([P(160.0, 25.0 * sg), P(160.0, 112.0 * sg)], 4.5)
		I._plaza(P(160.0, 0.0), 26.0)
		claim(P(160.0, 0.0), 27.0)
		# Chợ có mái giữa quảng trường (đại lộ đi xuyên qua giữa hai hàng cột).
		hall(P(160.0, 0.0), out, 10, 20, 4.2, false, 0.62, Island._mat(Color(0.42, 0.20, 0.10), 0.7), null)
		var goods := ["fish", "pots", "veg", "fish", "pots", "veg", "veg", "pots"]
		var gi := 0
		for ang: float in [30.0, 65.0, 115.0, 150.0, -30.0, -65.0, -115.0, -150.0]:
			var d := out.rotated(deg_to_rad(ang))
			var sp := P(160.0, 0.0) + d * 19.5
			sb.stall(b, small, sp, yaw_of(-d), gi % 4, goods[gi])
			gi += 1
		# Đình Kim Sa trong sân có tường thấp, cây đa, hai cột đèn đá.
		var Q := P(181.0, -80.0)
		var face := side
		var yq := hall(Q, face, 10, 14, 3.6, true, 0.75, Island._mat(Color(0.45, 0.13, 0.08), 0.6), Settlement.m_red())
		var fx := Vector2(-face.y, face.x)
		for e: Array in [[Q - face * 14.0 - fx * 13.0, Q - face * 14.0 + fx * 13.0], [Q - face * 14.0 + fx * 13.0, Q + face * 14.0 + fx * 13.0],
				[Q - face * 14.0 - fx * 13.0, Q + face * 14.0 - fx * 13.0], [Q + face * 14.0 - fx * 13.0, Q + face * 14.0 - fx * 3.5], [Q + face * 14.0 + fx * 3.5, Q + face * 14.0 + fx * 13.0]]:
			_low_wall(e[0], e[1], 1.3, Settlement.m_stone())
		claim(Q, 19.0)
		prop(Island.NATURE + "tree_fat.glb", Q - face * 9.0 + fx * 9.5, rng.randf() * TAU, 9.0, 0.7, 4.0)
		for sx: float in [-1.0, 1.0]:
			var lp := Q + face * 10.0 + fx * (4.5 * sx)
			prop(Island.NATURE + "statue_column.glb", lp, 0.0, 1.6, 0.35, 2.0)
		small.model(Island.NATURE + "pot_large.glb", Transform3D(Basis().scaled(Vector3.ONE * 3.2), Vector3(Q.x, yq, Q.y) + Vector3(face.x, 0, face.y) * 8.5))
		I._collide_cyl(Vector3(Q.x, yq, Q.y) + Vector3(face.x, 0, face.y) * 8.5, 0.6, 1.2)
		# Nhà: dọc đại lộ (trừ chỗ phố ngang / quảng trường), phố ngang, phố dọc.
		for seg: Array in [[60.0, 93.0], [107.0, 131.0], [189.0, 208.0], [222.0, 240.0]]:
			street(P(seg[0], 0.0), P(seg[1], 0.0), 4.4, 10.0, 3, 0.45)
		for a2: float in [100.0, 215.0]:
			for seg2: Array in [[-102.0, -58.0], [-46.0, -6.0], [6.0, 46.0], [58.0, 102.0]]:
				street(P(a2, seg2[0]), P(a2, seg2[1]), 3.6, 11.0, 2, 0.35)
		for sg2: float in [-1.0, 1.0]:
			for seg3: Array in [[62.0, 94.0], [106.0, 152.0], [168.0, 209.0], [221.0, 236.0]]:
				street(P(seg3[0], 52.0 * sg2), P(seg3[1], 52.0 * sg2), 3.2, 12.0, 2, 0.35)
		# Kho hàng ven bến bên phải.
		for k in 2:
			house(P(34.0 + k * 14.0, 64.0), -side, 6, 8, 1, true)
		# Xưởng đóng thuyền: sườn thuyền trên triền, lán, gỗ, bàn mộc, đe.
		var Y := P(8.0, 96.0)
		_hull_frame(Y + out * 6.0, out)
		shed(Y - out * 10.0 + side * 8.0, -side, 6, 10)
		prop(Island.NATURE + "log_stackLarge.glb", Y - out * 12.0 - side * 6.0, yaw_out, 4.0, 1.4, 1.4)
		prop(Island.NATURE + "log_stack.glb", Y - out * 4.0 - side * 9.0, yaw_out + 0.6, 4.0, 1.0, 1.0)
		prop(Island.SURVIVAL + "workbench.glb", Y - out * 16.0 + side * 8.0, yaw_out, 4.0, 1.0, 1.2)
		prop(Island.SURVIVAL + "workbench-anvil.glb", Y - out * 14.0 + side * 3.0, yaw_out, 4.0, 0.7, 1.0)
		prop(Island.SURVIVAL + "resource-planks.glb", Y - out * 9.0 + side * 12.0, yaw_out, 4.0, 0.9, 0.8)
		claim(Y, 26.0)
		# Pháo đài vuông canh bến (bên trái): tường cao ba phía, mặt biển là lan can thấp có pháo.
		var B := P(-8.0, -112.0)
		var R := 16.0
		var s0 := B + out * R
		var c0 := s0 - side * R
		var c1 := s0 + side * R
		var c2 := B - out * R + side * R
		var c3 := B - out * R - side * R
		I._city_wall(walls_acc, c1, c2)
		I._city_wall(walls_acc, c3, c0)
		I._city_wall(walls_acc, c2, c2.lerp(c3, 0.38))
		I._city_wall(walls_acc, c3.lerp(c2, 0.38), c3)
		_low_wall(c0, c1, 1.25, Fort._stone_mat())
		for cc: Vector2 in [c0, c1, c2, c3]:
			I._city_tower(cc, (cc - B).normalized())
		for k2 in 3:
			var gp := s0 - out * 2.4 + side * ((k2 - 1) * 8.0)
			I._add_prop("cannon", g3(gp), yaw_out, 1.4, 0.9, 1.3)
		I._add_prop("flag-high", g3(B - out * 4.0), yaw_out, 2.4, 0.25, 6.5)
		for k3 in 3:
			small.model(Island.KIT + "cannon-ball.glb", Transform3D(Basis().scaled(Vector3.ONE * 1.4), g3(B - out * 6.0 + side * (k3 * 0.5), 0.1)))
		claim(B, 24.0)
		# Đèn dọc đại lộ.
		var la := 58.0
		while la < 240.0:
			if absf(la - 160.0) > 28.0:
				for sx3: float in [-1.0, 1.0]:
					lamp(P(la, sx3 * 3.9))
			la += 24.0
		# Người.
		npc(P(160.0, 7.5), "merchant", "Chợ trưởng Kim Sa", "villager", [
			"Muối Ruộng Muối, gốm Lò Gốm, chè Đồi Chè đều qua chợ này rồi mới xuống tàu.",
			"Chợ họp từ sáng sớm. Ai đến trưa chỉ còn mua được cá khô.",
		])
		npc(Q + face * 10.5, "villager", "Ông từ giữ đình", "villager", [
			"Đình Kim Sa thờ người lập phố, một ông lái buôn đắm tàu ở mũi đá ngoài kia mà sống sót.",
			"Rằm tháng giêng cả phố rước kiệu ra bến. Năm nào cũng có người rơi xuống nước.",
		])
		npc(Y - out * 13.0 + side * 1.0, "shipwright", "Thợ đóng thuyền", "villager", [
			"Sườn thuyền này đóng cho một nhà buôn Bạch Hải. Họ trả bằng bạc, không trả bằng cá.",
			"Gỗ lim trên núi sau phố là tốt nhất. Chở xuống bằng xe trâu theo đường đất.",
		])
		npc(B - out * 8.0 + side * 6.0, "guard", "Lính pháo đài", "guard", [
			"Pháo đài này canh bến từ hồi Xích Thạch còn dám vào vịnh.",
		])
		npc(P(108.0, -14.0), "villager", "Bà bán gốm", "villager", [
			"Chum vại này nung ở Làng Lò Gốm, đi bộ theo đường đất về phía tây bắc là tới.",
		])
		npc(P(220.0, 8.0), "villager", "Phu xe trâu", "villager", [
			"Đường đất chạy dọc bờ, nối hết các thành và làng. Đi bộ mỏi chân nhưng không lạc.",
		])
		# Đám đông.
		walk_line(P(14.0, 0.0), P(240.0, 0.0), [-2.4, 2.4])
		for a3: float in [100.0, 215.0]:
			walk_line(P(a3, -104.0), P(a3, 104.0), [-1.6, 1.6])
		for sg3: float in [-1.0, 1.0]:
			walk_line(P(62.0, 52.0 * sg3), P(236.0, 52.0 * sg3), [0.0])
			walk_line(P(160.0, 27.0 * sg3), P(160.0, 110.0 * sg3), [0.0])
		walk_ring(P(160.0, 0.0), 23.0, 22)
		walk_ring(P(160.0, 0.0), 13.0, 14)

	## Sườn thuyền đang đóng: sống đáy, các đôi sườn cong, giàn giáo.
	func _hull_frame(p: Vector2, dir: Vector2) -> void:
		var sd := Vector2(-dir.y, dir.x)
		var y := h(p)
		var bs := Basis(Vector3.UP, yaw_of(dir))
		var base := Vector3(p.x, y, p.y)
		var wood := Settlement.m_old()
		b.box(wood, Vector3(0.5, 0.5, 16.0), Transform3D(bs, base + Vector3(0, 0.9, 0)), 0.04)
		for k in 8:
			var z := -6.5 + k * 1.85
			var wdt := 1.6 + sin(PI * (k + 0.5) / 8.0) * 1.4
			for sx: float in [-1.0, 1.0]:
				var a := base + bs * Vector3(0, 1.0, z)
				var m := base + bs * Vector3(sx * wdt, 1.7, z)
				var t := base + bs * Vector3(sx * (wdt + 0.25), 3.4, z)
				b.beam(wood, a, m, 0.18, 0.2)
				b.beam(wood, m, t, 0.16, 0.18)
		for k2 in 4:
			for sx2: float in [-1.0, 1.0]:
				var q := base + bs * Vector3(sx2 * 4.0, 0.0, -6.0 + k2 * 4.0)
				b.box(Settlement.m_dark(), Vector3(0.16, 3.6, 0.16), Transform3D(bs, q + Vector3(0, 1.8, 0)), 0.02)
				I._collide_cyl(q, 0.12, 3.6)
		for sx3: float in [-1.0, 1.0]:
			b.box(Settlement.m_wood(), Vector3(0.6, 0.08, 13.0), Transform3D(bs, base + bs * Vector3(sx3 * 4.0, 2.4, 0.0)), 0.02)
		I._collide_box(base + Vector3(0, 1.4, 0), Vector3(5.6, 2.8, 16.0), yaw_of(dir))
		for k3 in 6:
			small.model(Island.NATURE + "log.glb", Transform3D(bs * Basis(Vector3.UP, 1.4 + rng.randf_range(-0.2, 0.2)).scaled(Vector3.ONE * 3.0), base + bs * Vector3(5.6 + (k3 % 2) * 0.5, 0.15 + int(k3 / 2) * 0.4, -3.0 + (k3 % 3))))
		claim(p, 9.0)

	## Tường thấp (lan can / tường sân), có va chạm, bám địa hình theo từng khúc.
	func _low_wall(a: Vector2, bb: Vector2, ht: float, mat: Material) -> void:
		var d := bb - a
		var n := maxi(1, int(ceil(d.length() / 6.0)))
		var dir := d.normalized()
		var yaw := yaw_of(dir)
		var seg := d.length() / n
		for i in n:
			var p := a + dir * (seg * (i + 0.5))
			var lo := minf(h(a + dir * seg * i), h(a + dir * seg * (i + 1)))
			var hi := maxf(h(a + dir * seg * i), h(a + dir * seg * (i + 1)))
			var mid := Vector3(p.x, (lo - 0.6 + hi + ht) * 0.5, p.y)
			var size := Vector3(0.7, hi + ht - lo + 0.6, seg + 0.05)
			b.box(mat, size, Transform3D(Basis(Vector3.UP, yaw), mid), 0.06)
			I._collide_box(mid, size, yaw)

	# ===================== Thành Vọng Hải =====================

	func citadel() -> void:
		var hk: float = fr["hk"]
		var K := P(190.0, 0.0)
		var RW := 62.0
		var yaw_out := yaw_of(out)
		# Đường dốc từ bến lên cổng thành, phố khu dưới, phố vòng và phố ngang trong thành.
		I._road_strip([P(46.0, 0.0), P(128.0, 0.0), K + out * 6.0], 5.0)
		I._road_strip([P(230.0, 0.0), P(262.0, 0.0)], 4.0)
		I._road_strip([P(66.0, -106.0), P(66.0, 106.0)], 3.6)
		var ring := []
		for i in 33:
			ring.append(K + Vector2.from_angle(TAU * i / 32.0) * 40.0)
		I._road_strip(ring, 3.6)
		for sg: float in [-1.0, 1.0]:
			I._road_strip([K + side * (12.0 * sg), K + side * (56.0 * sg)], 3.0)
		I._plaza(K + out * 18.0, 9.0)
		# Tường thành: đa giác 14 cạnh, cổng trước (ra biển) và cổng sau; tháp ở hai bên cổng và cách một đỉnh.
		var N := 14
		var step := TAU / N
		var af := atan2(out.y, out.x)
		for i in N:
			if i == 0 or i == N / 2:
				continue
			var a0 := af + (i - 0.5) * step
			var a1 := a0 + step
			I._city_wall(walls_acc, K + Vector2.from_angle(a0) * RW, K + Vector2.from_angle(a1) * RW)
		for i2 in N:
			if i2 % 2 == 0 or i2 == N - 1 or i2 == N / 2:
				var vtx := K + Vector2.from_angle(af + (i2 + 0.5) * step) * RW
				I._city_tower(vtx, (vtx - K).normalized())
		claim(K, RW + 2.0)
		# Gác chuông + nhà nguyện giữa thành.
		_bell_tower(K, out)
		hall(K - out * 15.0, out, 8, 14, 5.0, true, 0.8, Settlement.m_white(), Settlement.m_white())
		# Nhà dọc phố vòng (hai bên), chừa bốn ngả.
		for k in 32:
			var ang := TAU * k / 32.0 + step * 0.25
			var dir := Vector2.from_angle(ang)
			var rel := absf(wrapf(ang - af, -PI, PI))
			if rel < 0.26 or absf(rel - PI * 0.5) < 0.2 or rel > PI - 0.26:
				continue
			for sx: float in [-1.0, 1.0]:
				var D: int = 6
				var W: int = [4, 4, 6][rng.randi() % 3]
				var r := 40.0 + sx * (4.0 + D * 0.5)
				house(K + dir * r, -dir * sx, W, D, 1 + rng.randi() % 2, rng.randf() < 0.55)
		# Khu phố dưới: dọc đường dốc và phố ngang.
		street(P(48.0, 0.0), P(118.0, 0.0), 4.4, 9.0, 2, 0.4)
		for seg: Array in [[-100.0, -8.0], [8.0, 100.0]]:
			street(P(66.0, seg[0]), P(66.0, seg[1]), 3.4, 9.0, 2, 0.3)
		# Vườn và ruộng ngoài tường hai bên đồi.
		for sg2: float in [-1.0, 1.0]:
			var G := P(168.0, 124.0 * sg2)
			field(G + out * 6.0, side * sg2, 16.0, 13.0, ["crops_cornStageD", "crops_wheatStageB", "crop_pumpkin"], true)
			for r2 in 2:
				for k2 in 4:
					var q := G - out * (9.0 + r2 * 5.5) + side * sg2 * (-7.5 + k2 * 5.0)
					prop(Island.NATURE + "tree_default.glb", q, rng.randf() * TAU, rng.randf_range(2.6, 3.4), 0.3, 2.5)
			house(G + out * 6.0 - side * sg2 * 16.0, side * sg2, 4, 4, 1, false)
		# Đèn: dốc lên thành, phố vòng.
		for la: float in [60.0, 84.0, 108.0]:
			for sx2: float in [-1.0, 1.0]:
				lamp(P(la, sx2 * 3.6))
		for k3 in 8:
			lamp(K + Vector2.from_angle(af + TAU * (k3 + 0.5) / 8.0) * 36.8)
		# Người.
		npc(K + out * 9.0 + side * 3.0, "villager", "Người giữ gác chuông", "villager", [
			"Chuông Vọng Hải đánh ba hồi khi thấy buồm đỏ Xích Thạch, đánh một hồi khi thấy tàu buôn.",
			"Leo lên gác chuông thì thấy cả vùng biển phía tây bắc.",
		])
		npc(K - side * 9.0 + out * 4.0, "merchant", "Quan trấn thủ Vọng Hải", "villager", [
			"Vọng Hải giữ đầu tây bắc của Đông Lam. Thành nhỏ nhưng chưa ai phá được cổng.",
			"Đường đất về phía đông nam qua Làng Lò Gốm rồi tới đồn Ghềnh Đá.",
		])
		npc(P(124.0, 7.0), "guard", "Lính gác cổng thành", "guard", [
			"Lên dốc thì đi chậm, xe trâu xuống không kịp phanh đâu.",
		])
		npc(P(168.0, 112.0), "villager", "Bà làm vườn", "villager", [
			"Đất trên đồi này trồng bí với ngô, dưới chân thành gió biển mặn quá.",
		])
		walk_line(P(14.0, 0.0), P(126.0, 0.0), [-2.2, 2.2])
		walk_line(P(66.0, -100.0), P(66.0, 100.0), [0.0])
		walk_ring(K, 40.0, 40)
		walk_ring(K + out * 18.0, 7.0, 10)
		for sg3: float in [-1.0, 1.0]:
			walk_line(K + side * (14.0 * sg3), K + side * (54.0 * sg3), [0.0])

	## Gác chuông: thân đá vuông, tầng chuông có bốn cột, mái ngói, chuông đồng.
	func _bell_tower(p: Vector2, face: Vector2) -> void:
		var yaw := yaw_of(face)
		var bs := Basis(Vector3.UP, yaw)
		var y := h(p)
		var base := Vector3(p.x, y, p.y)
		var st := Settlement.m_stone()
		b.box(st, Vector3(6.0, 13.0, 6.0), Transform3D(bs, base + Vector3(0, 6.0, 0)), 0.08)
		I._collide_box(base + Vector3(0, 6.0, 0), Vector3(6.0, 13.0, 6.0), yaw)
		b.box(Settlement.m_dark(), Vector3(1.6, 2.6, 0.2), Transform3D(bs, base + bs * Vector3(0, 1.3, 3.02)), 0.02)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				b.box(st, Vector3(1.0, 4.0, 1.0), Transform3D(bs, base + bs * Vector3(sx * 2.5, 14.5, sz * 2.5)), 0.05)
		b.box(st, Vector3(6.4, 0.5, 6.4), Transform3D(bs, base + Vector3(0, 16.6, 0)), 0.05)
		var bell := Island._mat(Color(0.55, 0.40, 0.18), 0.35)
		b.cyl(bell, base + Vector3(0, 13.6, 0), base + Vector3(0, 15.4, 0), 1.0, 0.5, 14, true)
		roof(p, y + 16.8, yaw, 6, 6, 0.9)
		claim(p, 5.0)

	# ===================== Làng Ruộng Muối =====================

	func salt() -> void:
		var pc: Vector2 = fr["pc"]
		var shore_r: float = fr["shore"]
		var yaw_out := yaw_of(out)
		# Ô ruộng muối: bốn cột ba hàng, ô nước biển xen ô muối đã kết.
		var brine := Island._mat(Color(0.55, 0.66, 0.70), 0.12)
		var crust := Island._mat(Color(0.94, 0.94, 0.91), 0.6)
		for i in 4:
			for j in 3:
				var q := pc + side * ((i - 1.5) * 10.0) + out * ((j - 1) * 10.0)
				var y := h(q)
				b.box(brine if (i + j) % 3 != 0 else crust, Vector3(8.4, 0.06, 8.4), Transform3D(Basis(Vector3.UP, yaw_out), Vector3(q.x, y + 0.03, q.y)), 0.0)
				I.walk_pts.append(q + side * 5.0 + out * 5.0)
		claim(pc, 22.0)
		# Đụn muối, cào, quang gánh.
		var cone := CylinderMesh.new()
		cone.top_radius = 0.05
		cone.bottom_radius = 1.0
		cone.height = 1.0
		cone.radial_segments = 12
		for k in 5:
			var hp := pc - out * 19.0 + side * ((k - 2) * 6.5)
			var y2 := h(hp)
			var s := rng.randf_range(1.2, 1.6)
			b.mesh(cone, Transform3D(Basis().scaled(Vector3(s, s * 0.9, s)), Vector3(hp.x, y2 + s * 0.45, hp.y)), crust)
			I._collide_cyl(Vector3(hp.x, y2, hp.y), s * 0.85, s * 0.9)
			claim(hp, s)
		for k2 in 3:
			small.model(Island.SURVIVAL + "tool-hoe.glb", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 2.6), g3(pc - out * 15.0 + side * (k2 * 4.0 - 4.0), 0.05)))
		# Nhà dọc xóm (song song bờ), chừa lối ra ruộng muối.
		claim(c + out * 6.0, 4.0)
		street(c - side * 44.0, c + side * 44.0, 3.6, 10.0, 1, 0.2)
		# Hai lán chứa muối.
		for sg: float in [-1.0, 1.0]:
			var sp := c + out * 18.0 + side * (sg * 24.0)
			if is_open(sp, 5.0):
				shed(sp, out, 6, 8)
				sacks(sp + side * 0.5, yaw_out, 9, Color(0.86, 0.84, 0.78))
		# Miếu thờ cá Ông trên gò nhỏ, cây cổ thụ.
		var M := c - out * 24.0 + side * 18.0
		_shrine(M, out)
		prop(Island.NATURE + "tree_fat.glb", M + side * 7.0 - out * 3.0, rng.randf() * TAU, 6.5, 0.5, 3.0)
		# Cầu gỗ ra biển, thuyền thúng, xuồng.
		var pa := out * (shore_r - 10.0) - side * 30.0
		sb.pier(b, pa, out, 32.0, 3.0, Island.PIER_Y, 6.0, true, false)
		for j2 in 2:
			var bq := out * (shore_r + 16.0 - j2 * 8.0) - side * (26.5 - j2 * 0.4)
			I._add_prop("boat-row-small", Vector3(bq.x, 0.3, bq.y), yaw_out + PI * 0.5 + rng.randf_range(-0.3, 0.3), 1.8)
		I._add_prop("boat-row-large", g3(out * (shore_r - 4.0) + side * 36.0, 0.15), yaw_out + 0.5, 1.6)
		for k3 in 4:
			small.model(Island.NATURE + "pot_large.glb", Transform3D(Basis().scaled(Vector3.ONE * 2.6), g3(c + out * 16.0 - side * (8.0 + k3 * 1.4))))
		I._collide_box(g3(c + out * 16.0 - side * 10.1, 0.6), Vector3(6.0, 1.2, 1.2), yaw_of(out))
		lamp(c + side * 6.0 + out * 2.0)
		lamp(c - side * 22.0 + out * 2.0)
		npc(pc - out * 12.0 + side * 3.0, "villager", "Ông cào muối", "villager", [
			"Nắng ba ngày là muối kết. Mưa một trận là mất trắng.",
			"Muối làng này gánh lên Phố Kim Sa bán, đi đường đất về phía tây bắc.",
		])
		npc(c + out * 3.0 - side * 9.0, "villager", "Bà gánh muối", "villager", [
			"Tàu Xích Thạch từng ghé mua muối. Giờ đánh nhau, chỉ còn tàu Bạch Hải.",
		])
		npc(M + out * 4.0, "villager", "Cụ từ miếu Ông", "villager", [
			"Miếu thờ cá Ông. Cá Ông cứu người đắm thuyền, dân chài nào cũng phải thắp hương.",
		])
		walk_line(c - side * 46.0, c + side * 46.0, [-1.4, 1.4])
		walk_line(c + out * 4.0, pc - out * 16.0, [0.0])
		I.walk_center = c

	## Miếu nhỏ: thân tường đỏ, mái ngói, bát hương trước cửa.
	func _shrine(p: Vector2, face: Vector2) -> void:
		var yaw := yaw_of(face)
		var bs := Basis(Vector3.UP, yaw)
		var y := h(p)
		var base := Vector3(p.x, y, p.y)
		b.box(Settlement.m_stone(), Vector3(4.4, 0.6, 5.0), Transform3D(bs, base + Vector3(0, -0.2, 0)), 0.05)
		b.box(Settlement.m_red(), Vector3(3.0, 2.4, 3.4), Transform3D(bs, base + Vector3(0, 1.2, 0)), 0.04)
		b.box(Settlement.m_dark(), Vector3(1.0, 1.7, 0.08), Transform3D(bs, base + bs * Vector3(0, 0.9, 1.72)), 0.01)
		I._collide_box(base + Vector3(0, 1.2, 0), Vector3(3.0, 2.4, 3.4), yaw)
		roof(p, y + 2.45, yaw, 4, 4, 0.55)
		small.model(Island.NATURE + "pot_small.glb", Transform3D(bs.scaled(Vector3.ONE * 2.6), base + bs * Vector3(0, 0.05, 2.6)))
		claim(p, 4.0)

	# ===================== Làng Lò Gốm =====================

	func pottery() -> void:
		var yaw_out := yaw_of(out)
		# Phố làng một dãy, giếng giữa làng.
		claim(c, 7.0)
		well(c + out * 2.0)
		# Miếu tổ nghề gốm cuối phố.
		hall(c + side * 46.0 - out * 13.0, out, 6, 8, 3.0, true, 0.7, Island._mat(Color(0.45, 0.13, 0.08), 0.6), Settlement.m_red())
		street(c - side * 56.0, c + side * 56.0, 3.8, 10.0, 2, 0.3)
		# Lò rồng: sáu bầu nối nhau leo theo sườn sau làng, cuối là ống khói.
		var kiln := Island._mat(Color(0.56, 0.30, 0.20), 0.95)
		var dome := SphereMesh.new()
		dome.radius = 1.0
		dome.height = 1.0
		dome.is_hemisphere = true
		dome.radial_segments = 14
		dome.rings = 6
		var k0 := c - out * 22.0 - side * 30.0
		var kd := side
		for k in 6:
			var q := k0 + kd * (k * 3.6)
			var y := h(q)
			b.mesh(dome, Transform3D(Basis(Vector3.UP, yaw_of(kd)).scaled(Vector3(2.0, 2.2, 2.2)), Vector3(q.x, y - 0.1, q.y)), kiln)
			b.box(Settlement.m_dark(), Vector3(0.7, 0.9, 0.1), Transform3D(Basis(Vector3.UP, yaw_of(out)), Vector3(q.x, y + 0.45, q.y) + Vector3(out.x, 0, out.y) * 1.95), 0.0)
			I._collide_cyl(Vector3(q.x, y, q.y), 2.05, 2.0)
		var chim := k0 + kd * 22.0
		b.box(kiln, Vector3(1.4, 6.0, 1.4), Transform3D(Basis(Vector3.UP, yaw_of(kd)), g3(chim, 3.0)), 0.05)
		I._collide_box(g3(chim, 3.0), Vector3(1.4, 6.0, 1.4), yaw_of(kd))
		claim(k0 + kd * 10.0, 13.0)
		# Hai lò tròn + củi.
		for sg: float in [-1.0, 1.0]:
			var r0 := c - out * 22.0 + side * (24.0 + sg * 8.0)
			var y3 := h(r0)
			b.mesh(dome, Transform3D(Basis().scaled(Vector3(2.8, 3.0, 2.8)), Vector3(r0.x, y3 - 0.1, r0.y)), kiln)
			b.box(kiln, Vector3(0.8, 2.2, 0.8), Transform3D(Basis(), Vector3(r0.x, y3 + 3.6, r0.y)), 0.04)
			I._collide_cyl(Vector3(r0.x, y3, r0.y), 2.85, 2.9)
			claim(r0, 3.5)
		prop(Island.NATURE + "log_stackLarge.glb", c - out * 30.0 + side * 12.0, yaw_out, 4.0, 1.4, 1.4)
		prop(Island.NATURE + "log_stack.glb", c - out * 28.0 - side * 4.0, yaw_out + 0.4, 4.0, 1.0, 1.0)
		# Sân phơi gốm trước làng: giá gỗ bày chum, hàng vại lớn.
		var Y := c + out * 22.0
		for r in 3:
			var ry := Y + out * (r * 3.2) - side * 10.0
			var yy := h(ry)
			var bs := Basis(Vector3.UP, yaw_of(side))
			b.box(Settlement.m_wood(), Vector3(0.9, 0.08, 12.0), Transform3D(bs, Vector3(ry.x, yy + 0.8, ry.y)), 0.02)
			for k2 in 5:
				var pp := Vector3(ry.x, yy, ry.y) + bs * Vector3(0, 0, -5.0 + k2 * 2.5)
				b.box(Settlement.m_dark(), Vector3(0.1, 0.8, 0.1), Transform3D(bs, pp + Vector3(0, 0.4, 0)), 0.01)
			for k3 in 9:
				small.model(Island.NATURE + "pot_small.glb", Transform3D(bs.scaled(Vector3.ONE * 2.4), Vector3(ry.x, yy + 0.84, ry.y) + bs * Vector3(0, 0, -5.3 + k3 * 1.3)))
			I._collide_box(Vector3(ry.x, yy + 0.6, ry.y), Vector3(1.0, 1.2, 12.0), yaw_of(side))
		for r2 in 2:
			for k4 in 5:
				var jp := Y + out * (2.0 + r2 * 2.2) + side * (6.0 + k4 * 2.0)
				small.model(Island.NATURE + "pot_large.glb", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 3.0), g3(jp)))
				I._collide_cyl(g3(jp), 0.55, 1.1)
		claim(Y + out * 3.0, 14.0)
		# Hố đất sét: xô, xẻng.
		var pit := c + out * 44.0 + side * 26.0
		small.model(Island.SURVIVAL + "bucket.glb", Transform3D(Basis().scaled(Vector3.ONE * 3.0), g3(pit + side * 3.0)))
		small.model(Island.SURVIVAL + "tool-shovel.glb", Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 3.0), g3(pit - side * 2.0, 0.05)))
		lamp(c - side * 8.0 + out * 4.0)
		lamp(c + side * 20.0 + out * 4.0)
		npc(c - out * 16.0 - side * 18.0, "villager", "Người đốt lò", "villager", [
			"Lò rồng đốt ba ngày ba đêm. Củi phải chở từ rừng trên núi xuống.",
			"Đừng đứng sát miệng lò, nóng tới cháy lông mày.",
		])
		npc(Y + out * 1.0 - side * 4.0, "villager", "Thợ gốm già", "villager", [
			"Đất sét ở hố bên kia dẻo nhất vùng. Chum làng này đựng nước đi biển cả tháng không hỏng.",
			"Gốm làng gánh xuống Thành Vọng Hải, hoặc đi đường đất về Ghềnh Đá.",
		])
		npc(c + out * 6.0 + side * 10.0, "villager", "Cô vẽ men", "villager", [
			"Men lam là màu của Đông Lam. Bên Xích Thạch người ta chuộng men đỏ.",
		])
		walk_line(c - side * 58.0, c + side * 58.0, [-1.4, 1.4])
		walk_line(c + out * 4.0, Y + out * 8.0, [0.0])
		walk_ring(c + out * 2.0, 4.5, 8)

	# ===================== Làng Đồi Chè =====================

	func tea() -> void:
		var yaw_out := yaw_of(out)
		# Xóm quanh sân phơi chè, chừa lối đi hai bên.
		var trays := c + out * 5.0
		for k in 6:
			var tp := trays + Vector2.from_angle(TAU * k / 6.0) * 5.0
			var y := h(tp)
			var tb := Vector3(tp.x, y, tp.y)
			b.cyl(Settlement.m_dark(), tb, tb + Vector3(0, 0.75, 0), 0.08, 0.08, 6, true)
			b.cyl(Settlement.m_rope(), tb + Vector3(0, 0.75, 0), tb + Vector3(0, 0.85, 0), 1.15, 1.2, 14, true)
			b.cyl(Island._mat(Color(0.20, 0.30, 0.12), 0.9), tb + Vector3(0, 0.85, 0), tb + Vector3(0, 0.88, 0), 1.0, 1.0, 14, true)
			I._collide_cyl(tb, 1.2, 0.9)
		claim(trays, 7.5)
		for ang: float in [0.0, 45.0, 135.0, 180.0, 225.0, 315.0]:
			var dir := out.rotated(deg_to_rad(ang))
			house(c + dir * 22.0, -dir, [4, 6][rng.randi() % 2], 6, 1 + (1 if rng.randf() < 0.3 else 0), rng.randf() < 0.25)
		shed(c - out * 9.0, out, 6, 8)
		sacks(c - out * 9.0, yaw_out, 6, Color(0.36, 0.44, 0.22))
		well(c + side * 10.0 - out * 12.0)
		# Chùa hai tầng mái phía sau xóm.
		_pagoda(c - out * 34.0, out)
		# Đồi chè: từng vòng bụi chè quanh xóm, chừa hai lối đi và lối lên chùa.
		var r := 44.0
		var n_bush := 0
		while r < 96.0:
			var stepa := 1.7 / r
			var ang2 := rng.randf() * stepa
			while ang2 < TAU:
				var d := Vector2.from_angle(ang2)
				ang2 += stepa
				if absf(d.dot(side)) > 0.96 or d.dot(-out) > 0.985:
					continue
				var q := c + d * (r + rng.randf_range(-0.25, 0.25))
				var hq := h(q)
				if hq < 1.5 or I._slope_at(q.x, q.y) > 0.55:
					continue
				I._mm_add(Island.NATURE + "plant_bush.glb", Vector3(q.x, hq - 0.2, q.y), rng.randf() * TAU, rng.randf_range(2.2, 2.7))
				n_bush += 1
			r += 3.4
		# Cây bóng mát rải trên đồi chè.
		for k2 in 10:
			var d2 := Vector2.from_angle(rng.randf() * TAU)
			if absf(d2.dot(side)) > 0.9:
				continue
			var q2 := c + d2 * rng.randf_range(50.0, 92.0)
			prop(Island.NATURE + "tree_thin.glb", q2, rng.randf() * TAU, rng.randf_range(5.0, 6.5), 0.3, 3.0)
		claim(c, 40.0)
		for la: float in [-1.0, 1.0]:
			lamp(c + side * (la * 30.0) + out * 2.0)
		npc(c + side * 34.0 + out * 3.0, "villager", "Cô hái chè", "villager", [
			"Hái chè phải hái lúc sương chưa tan, một tôm hai lá thôi.",
			"Chè này gánh xuống Lam Hải, quan trên đó uống mỗi sáng.",
		])
		npc(trays - side * 7.0, "merchant", "Ông chủ đồi chè", "villager", [
			"Cả đồi này ba đời nhà tôi trồng. Đường đất bên kia xuống Thành Lam Hải, bên này ra Làng Bãi Dài.",
		])
		npc(c - out * 27.0, "villager", "Sư trụ trì", "villager", [
			"Chùa nhỏ, nhưng chuông nghe tới tận bờ biển khi trời lặng gió.",
			"Người đi biển lên đây xin quẻ trước chuyến xa. Quẻ nào cũng bảo: đừng tham.",
		])
		walk_line(c - side * 44.0, c + side * 44.0, [-1.2, 1.2])
		walk_ring(trays, 8.5, 12)
		walk_line(c - out * 2.0, c - out * 28.0, [0.0])
		I.set_meta("tea_bushes", n_bush)

	## Chùa hai tầng mái.
	func _pagoda(p: Vector2, face: Vector2) -> void:
		var yaw := yaw_of(face)
		var bs := Basis(Vector3.UP, yaw)
		var y := h(p)
		var base := Vector3(p.x, y, p.y)
		var wall := Settlement.m_white()
		b.box(Settlement.m_stone(), Vector3(8.6, 0.6, 8.6), Transform3D(bs, base + Vector3(0, -0.22, 0)), 0.06)
		b.box(wall, Vector3(6.0, 3.4, 6.0), Transform3D(bs, base + Vector3(0, 1.7, 0)), 0.05)
		I._collide_box(base + Vector3(0, 1.7, 0), Vector3(6.0, 3.4, 6.0), yaw)
		b.box(Settlement.m_dark(), Vector3(1.6, 2.4, 0.08), Transform3D(bs, base + bs * Vector3(0, 1.2, 3.03)), 0.01)
		roof(p, y + 3.45, yaw, 8, 8, 0.45)
		b.box(wall, Vector3(3.6, 2.4, 3.6), Transform3D(bs, base + Vector3(0, 6.6, 0)), 0.05)
		I._collide_box(base + Vector3(0, 6.6, 0), Vector3(3.6, 2.4, 3.6), yaw)
		roof(p, y + 7.85, yaw, 4, 4, 0.7)
		b.box(Island._roof_tile_mat(), Vector3(0.3, 1.2, 0.3), Transform3D(bs, base + Vector3(0, 11.0, 0)), 0.05)
		small.model(Island.NATURE + "pot_large.glb", Transform3D(bs.scaled(Vector3.ONE * 2.6), base + bs * Vector3(0, 0.05, 5.4)))
		I._collide_cyl(base + bs * Vector3(0, 0, 5.4), 0.5, 1.0)
		claim(p, 6.0)
