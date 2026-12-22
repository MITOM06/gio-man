class_name Towns
extends RefCounted
## O2 (30/11): thành phố và làng trên lục địa Đông Lam, mỗi nơi một bố cục riêng (khoá "layout" trong
## mainland.gd SITES). Island gọi plan() trước khi dựng (san nền, chừa chỗ) và build() sau khi dựng cảng.
##   market  — Phố Kim Sa: phố bàn cờ, chợ có mái giữa quảng trường, đình làng trong sân, xưởng đóng thuyền,
##             pháo đài vuông canh bến.
##   citadel — Thành Vọng Hải: khu phố dưới ven cảng, thành tròn trên đồi có tường, gác chuông + nhà nguyện,
##             phố vòng, vườn và ruộng ngoài tường.
##   salt    — Làng Ruộng Muối: ô ruộng muối ven biển, đụn muối, lán, miếu nhỏ, cầu gỗ.
## O4c (14/12): kiến trúc riêng từng nơi dựng bằng scripts/town_props.gd (mái cong đầu đao, đình, chùa hai tầng
## tám mái, tam quan, lò rồng, lò bầu, chum vại, gác chuông, nhà nguyện, cổng thành, ruộng muối có bờ, luống chè
## theo đường đồng mức). Quảng trường bến Kim Sa / Vọng Hải (lõi cảng chung) thêm đồ riêng vào chỗ còn trống.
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
			# Lò rồng trên sườn đồi sau làng (ngoài bãi san phẳng): chừa chỗ để cây lục địa không mọc lên lò.
			var kl := kiln_line(I, fr)
			fr["kiln"] = kl
			for kt in 9:
				I._blocked.append([(kl[0] as Vector2) + (kl[1] as Vector2) * (kt * 5.0 - 4.0), 8.5])
		"tea":
			var h1 := clampf(I._raw_height(c.x, c.y), 2.6, 220.0)
			fr["h0"] = h1
			I._flats.append([c, 48.0, h1])
			I._blocked.append([c, 100.0])
			I.earth_zones.append([c, 34.0, 20.0, EARTH, 0.6])
			I._roads.append([c - side * 46.0, c + side * 46.0, 3.0])


## Lò rồng Làng Lò Gốm: [chân lò, hướng lên dốc]. Ưu tiên lên sườn đồi sau làng (bãi san phẳng hết ở ~66 m),
## tránh đường đất (cách tim đường > 7 m); không được thì dựng trong làng trên nền đắp.
static func kiln_line(I: Island, fr: Dictionary) -> Array:
	var c: Vector2 = fr["c"]
	var out: Vector2 = fr["out"]
	var side: Vector2 = fr["side"]
	var org := Vector2(I.position.x, I.position.z)
	var cands := [[c + out * -62.0 - side * 24.0, -out], [c + out * -62.0 + side * 24.0, -out], [c + out * -58.0 - side * 40.0, (-out - side * 0.45).normalized()]]
	for cd: Array in cands:
		var st: Vector2 = cd[0]
		var dr: Vector2 = cd[1]
		var pp := Vector2(-dr.y, dr.x)
		var ok := true
		for t in 14:
			for lat: float in [-6.0, 0.0, 6.0]:
				var q := org + st + dr * (t * 3.0 - 4.0) + pp * lat
				if Island.mainland != null and Island.mainland.road_at(q.x, q.y).x < 7.0:
					ok = false
		if ok:
			return cd
	return [c + out * -19.0 - side * 26.0, -out]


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
		thatch_shed(p, face, W, D, 2.6)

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

	# ----- O4c: góc chụp, điểm soát va chạm (kịch bản "cities" trong world.gd đọc các meta này) -----

	## Góc chụp: camera ở cam, nhìn vào at (cục bộ đảo).
	func view(nm: String, at: Vector3, cam: Vector3) -> void:
		var arr: Array = I.get_meta("o4c_views", [])
		arr.append([nm, cam, at])
		I.set_meta("o4c_views", arr)

	## Góc chụp quanh điểm p: camera lùi dist theo hướng dir (từ vật ra camera), cao hc trên mặt đất.
	func view_from(nm: String, p: Vector2, dy: float, dir: Vector2, dist: float, hc: float) -> void:
		var cp := p + dir.normalized() * dist
		view(nm, g3(p, dy), g3(cp, hc))

	## Đi thử: đặt người ở from, đi thẳng theo dir; phải dừng trước max_d (bị công trình chặn).
	func probe(nm: String, from: Vector2, dir: Vector2, max_d: float) -> void:
		var arr: Array = I.get_meta("o4c_probes", [])
		arr.append([nm, g3(from, 0.2), dir.normalized(), max_d])
		I.set_meta("o4c_probes", arr)

	## Chỗ tròn (p, r) không đè va chạm / NPC đã có của đảo (lõi cảng chung). Không xét đường.
	func occ_free(p: Vector2, r: float) -> bool:
		for o: Array in I._occ:
			var d: Vector2 = p - (o[0] as Vector2)
			var ax: Vector2 = o[1]
			var lx := maxf(absf(d.dot(ax)) - float(o[2]), 0.0)
			var lz := maxf(absf(d.dot(Vector2(-ax.y, ax.x))) - float(o[3]), 0.0)
			if lx * lx + lz * lz < r * r:
				return false
		for n: Node in I.npcs:
			if is_instance_valid(n):
				var np: Vector3 = (n as Node3D).position
				if p.distance_to(Vector2(np.x, np.z)) < r + 0.8:
					return false
		return true

	## Điểm đầu tiên còn trống trong danh sách; Vector2.INF nếu không có.
	func first_free(cands: Array, r: float) -> Vector2:
		for q: Vector2 in cands:
			if occ_free(q, r):
				return q
		return Vector2.INF

	## Lán mái tranh bốn mái trên cột gỗ (để trống bên dưới).
	func thatch_shed(p: Vector2, face: Vector2, W: float, D: float, col_h := 2.5) -> float:
		var yaw := yaw_of(face)
		var bs := Basis(Vector3.UP, yaw)
		var y := TownProps.ground_max(I, p, yaw, W, D)
		var base := Vector3(p.x, y, p.y)
		var nx := maxi(2, int(round(W / 3.0)) + 1)
		var nz := maxi(2, int(round(D / 3.0)) + 1)
		for ix in nx:
			for iz in nz:
				if ix != 0 and ix != nx - 1 and iz != 0 and iz != nz - 1:
					continue
				var cp := base + bs * Vector3(-W * 0.5 + W * ix / (nx - 1), 0, -D * 0.5 + D * iz / (nz - 1))
				var gy := h(Vector2(cp.x, cp.z))
				b.cyl(TownProps.mat("wood_dark"), Vector3(cp.x, gy - 0.2, cp.z), Vector3(cp.x, y + col_h + 0.1, cp.z), 0.12, 0.1, 7, true)
				I._collide_cyl(Vector3(cp.x, gy - 0.2, cp.z), 0.15, y + col_h - gy + 0.3)
		for sz: float in [-0.5, 0.5]:
			b.box(TownProps.mat("wood_dark"), Vector3(W + 0.3, 0.18, 0.18), Transform3D(bs, base + bs * Vector3(0, col_h, D * sz)), 0.02)
		var th := TownProps.mat("thatch")
		TownProps.curved_roof(I, b, base + Vector3(0, col_h - 0.05, 0), yaw, W, D, minf(W, D) * 0.42 + 0.8, 0.9, 0.1, 0.0, {"mat": th, "ridge_mat": th, "hips": false, "finial": false})
		claim(p, maxf(W, D) * 0.6 + 1.0)
		return y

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
		_port_square_market()
		I._plaza(P(160.0, 0.0), 26.0)
		claim(P(160.0, 0.0), 27.0)
		# Nhà chợ mái chồng diêm giữa quảng trường (đại lộ đi xuyên qua giữa hai hàng cột).
		TownProps.market_hall(I, b, P(160.0, 0.0), out, 10.0, 20.0, 4.0)
		var goods := ["fish", "pots", "veg", "fish", "pots", "veg", "veg", "pots"]
		var gi := 0
		for ang: float in [30.0, 65.0, 115.0, 150.0, -30.0, -65.0, -115.0, -150.0]:
			var d := out.rotated(deg_to_rad(ang))
			var sp := P(160.0, 0.0) + d * 19.5
			sb.stall(b, small, sp, yaw_of(-d), gi % 4, goods[gi])
			gi += 1
		# Giếng có mái và cột cờ hai bên nhà chợ.
		TownProps.covered_well(I, b, small, P(160.0, 16.5), yaw_out)
		TownProps.flag_pole(I, b, P(160.0, -16.5), yaw_out, 13.0)
		view_from("kimsa_market", P(160.0, 0.0), 3.0, side * 0.75 + out * 0.66, 33.0, 8.0)
		probe("kimsa_well", P(160.0, 21.5), -side, 4.0)
		# Đình Kim Sa: sân tường thấp có mũ ngói, nghi môn hai trụ biểu, cây đa, đình mái lớn đầu đao.
		var Q := P(181.0, -80.0)
		var face := side
		var fx := Vector2(-face.y, face.x)
		var yq := TownProps.dinh(I, b, Q, face, 16.0, 10.0, 3.0, 5)
		var cwall := TownProps.mat("plaster_ochre")
		for e: Array in [[Q - face * 14.0 - fx * 13.0, Q - face * 14.0 + fx * 13.0], [Q - face * 14.0 + fx * 13.0, Q + face * 14.0 + fx * 13.0],
				[Q - face * 14.0 - fx * 13.0, Q + face * 14.0 - fx * 13.0], [Q + face * 14.0 - fx * 13.0, Q + face * 14.0 - fx * 3.5], [Q + face * 14.0 + fx * 3.5, Q + face * 14.0 + fx * 13.0]]:
			TownProps.low_wall(I, b, e[0], e[1], 1.4, cwall, true)
		claim(Q, 19.0)
		for sx: float in [-1.0, 1.0]:
			TownProps.pillar(I, b, Q + face * 14.0 + fx * (4.0 * sx), 4.6)
		TownProps.paving(b, I, Q + face * 11.4, yaw_of(face), 6.0, 5.0, 2.5)
		TownProps.banyan(I, b, Q + face * 9.6 + fx * 9.2, 0.72, rng)
		for sx2: float in [-1.0, 1.0]:
			prop(Island.NATURE + "statue_column.glb", Q + face * 10.0 + fx * (4.5 * sx2), 0.0, 1.6, 0.35, 2.0)
		# Lư hương đồng trước sân.
		var lu := Q + face * 12.2
		var ylu := h(lu)
		b.box(TownProps.mat("stone"), Vector3(1.2, 0.7, 1.2), Transform3D(Basis(Vector3.UP, yaw_of(face)), Vector3(lu.x, ylu + 0.2, lu.y)), 0.05)
		TownProps.jar(small, "ang", "bronze", Vector3(lu.x, ylu + 0.55, lu.y), 0.0, 1.2)
		I._collide_box(Vector3(lu.x, ylu + 0.45, lu.y), Vector3(1.2, 0.9, 1.2), yaw_of(face))
		view_from("kimsa_dinh", Q + face * 2.0, 3.0, face * 0.85 + fx * 0.4, 27.0, 5.0)
		probe("kimsa_dinh", Q + face * 11.0 - fx * 6.0, -face, 9.8)
		var _yq := yq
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
		walk_ring(P(160.0, 0.0), 12.0, 14)

	## Quảng trường bến Kim Sa (lõi cảng dùng chung): cổng chợ gỗ mái cong chắn đầu phố, giếng có mái ngói.
	## Chỉ đặt vào chỗ còn trống của lõi cảng (không sửa island.gd / settlement.gd).
	func _port_square_market() -> void:
		var yaw_out := yaw_of(out)
		var gp := P(27.0, 0.0)
		var ok := true
		for bx2: float in [-5.3, -3.0, 3.0, 5.3]:
			if not occ_free(gp + side * bx2, 0.45):
				ok = false
		if ok:
			TownProps.market_gate(I, b, gp, out, 6.0)
			probe("kimsa_gate", gp + out * 3.0 + side * 3.0, -out, 2.8)
		var wp := first_free([P(21.0, 7.4), P(20.0, -7.6), P(19.0, 8.2)], 1.9)
		if wp != Vector2.INF:
			TownProps.covered_well(I, b, small, wp, yaw_out)
			probe("kimsa_square_well", wp + out * 4.0, -out, 3.0)
		view("kimsa_square", g3(P(22.0, 2.0), 2.4), g3(P(-2.0, -6.0), 3.2))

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
		var K := P(190.0, 0.0)
		var RW := 62.0
		var yaw_out := yaw_of(out)
		_port_square_citadel()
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
		# Cổng thành: khối đá có lối vòm, lỗ châu mai, cánh cửa gỗ mở (trước và sau).
		for gi: int in [0, N / 2]:
			var ga := K + Vector2.from_angle(af + (gi - 0.5) * step) * RW
			var gb := K + Vector2.from_angle(af + (gi + 0.5) * step) * RW
			TownProps.gatehouse(I, b, ga, gb, 2.6)
		var gfront := K + Vector2.from_angle(af) * RW * cos(step * 0.5)
		view_from("vonghai_gate", gfront, 5.0, out * 0.9 + side * 0.42, 34.0, 4.0)
		probe("vonghai_gate_wall", gfront + out * 6.0 + side * 4.5, -out, 4.5)
		claim(K, RW + 2.0)
		# Giữa thành: nhà nguyện, gác chuông bên hông, quảng trường lát đá có đài phun và hai đài tưởng niệm.
		var CH := K - out * 15.0
		TownProps.chapel(I, b, CH, out, 9.0, 16.0)
		TownProps.bell_tower(I, b, K - out * 6.0 + side * 13.0, out, 12.5)
		TownProps.paving(b, I, K + out * 9.0, yaw_out, 26.0, 26.0, 3.25)
		TownProps.fountain(I, b, K + out * 10.0, 3.2)
		for sg4: float in [-1.0, 1.0]:
			TownProps.monument(I, b, K + out * 20.5 + side * (9.5 * sg4), yaw_out, 4.2)
			lamp(K + out * 2.0 + side * (11.5 * sg4))
		view_from("vonghai_center", K + out * 2.0, 4.0, out * 0.86 - side * 0.5, 36.0, 7.0)
		view_from("vonghai_bell", K - out * 6.0 + side * 13.0, 9.0, out * 0.5 + side * 0.86, 24.0, 6.0)
		probe("vonghai_chapel", CH + out * 12.0 + side * 3.0, -out, 4.5)
		probe("vonghai_fountain", K + out * 16.0, -out, 3.0)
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
		npc(K - out * 1.0 + side * 9.5, "villager", "Người giữ gác chuông", "villager", [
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
		walk_ring(K + out * 10.0, 6.4, 12)
		for sg3: float in [-1.0, 1.0]:
			walk_line(K + side * (14.0 * sg3), K + side * (54.0 * sg3), [0.0])

	## Quảng trường bến Vọng Hải (lõi cảng dùng chung): đài tưởng niệm mỏ neo bằng đá giữa sân, cổng đá vòm
	## chắn đầu phố lên thành. Khác hẳn Kim Sa (cổng gỗ mái cong + giếng mái ngói).
	func _port_square_citadel() -> void:
		var yaw_out := yaw_of(out)
		var mp := first_free([P(4.6, 0.0), P(5.4, 1.2), P(5.4, -1.2), P(-9.0, 0.0)], 1.9)
		if mp != Vector2.INF:
			TownProps.monument(I, b, mp, yaw_out, 3.8)
			probe("vonghai_monument", mp - out * 4.5, out, 3.5)
		var gp := P(27.0, 0.0)
		var ok := true
		for bx2: float in [-4.3, -3.2, 3.2, 4.3]:
			if not occ_free(gp + side * bx2, 0.4):
				ok = false
		if ok:
			TownProps.stone_arch(I, b, gp, out, 2.3)
			probe("vonghai_arch", gp + out * 3.0 + side * 3.6, -out, 2.6)
		view("vonghai_square", g3(P(18.0, 1.0), 2.6), g3(P(-6.0, -6.0), 3.2))

	# ===================== Làng Ruộng Muối =====================

	func salt() -> void:
		var pc: Vector2 = fr["pc"]
		var shore_r: float = fr["shore"]
		var yaw_out := yaw_of(out)
		# Ruộng muối: lưới 4 x 3 ô, bờ đất đắp, ô nước mặn lóng lánh xen ô muối đã kết, muối cào thành luống.
		var pans := TownProps.salt_pans(I, b, pc, out, 4, 3, 10.0, rng)
		for q: Vector2 in pans:
			I.walk_pts.append(q + side * 5.0 + out * 5.0)
		claim(pc, 22.0)
		# Đụn muối trắng hình nón dọc bờ ruộng phía làng, cào tựa vào đụn, quang gánh.
		var cones: Array = []
		for k in 5:
			var hp := pc - out * 19.5 + side * ((k - 2) * 6.5)
			var s := rng.randf_range(1.35, 1.75)
			TownProps.salt_cone(I, b, hp, s)
			cones.append([hp, s])
			claim(hp, s)
		for k2 in 3:
			var cp: Vector2 = cones[k2 * 2][0]
			var cs: float = cones[k2 * 2][1]
			var foot := cp + side * (cs + 0.9) - out * 0.4
			TownProps.salt_rake(small, g3(foot, 0.02), g3(cp + side * (cs * 0.45), cs * 0.62))
		for k3 in 2:
			TownProps.basket_pole(small, I, pc - out * 16.6 + side * (k3 * 6.5 - 3.3), yaw_out + PI * 0.5)
		# Cào nằm trên mấy ô muối đã kết.
		for k4 in 4:
			var q2: Vector2 = pans[(k4 * 3) % pans.size()]
			TownProps.salt_rake(small, g3(q2 + side * 1.2 - out * 2.0, 0.12), g3(q2 + side * 2.4 + out * 0.4, 0.14))
		view_from("salt_pans", pc - out * 6.0, 0.5, -out * 0.8 + side * 0.6, 34.0, 7.5)
		view_from("salt_cones", pc - out * 19.5, 1.0, -out * 0.55 - side * 0.83, 14.0, 2.2)
		probe("salt_cone", pc - out * 19.5 - out * 4.5, out, 3.6)
		# Nhà dọc xóm (song song bờ), chừa lối ra ruộng muối.
		claim(c + out * 6.0, 4.0)
		street(c - side * 44.0, c + side * 44.0, 3.6, 10.0, 1, 0.2)
		# Hai lán mái rơm chứa muối + một lán nhỏ cạnh ruộng.
		for sg: float in [-1.0, 1.0]:
			var sp := c + out * 18.0 + side * (sg * 24.0)
			if is_open(sp, 5.0):
				thatch_shed(sp, out, 6.0, 8.0)
				sacks(sp + side * 0.5, yaw_out, 9, Color(0.86, 0.84, 0.78))
		var hut := pc - out * 20.5 + side * 22.0
		if is_open(hut, 3.5):
			thatch_shed(hut, -side, 4.0, 5.0, 2.3)
			sacks(hut, yaw_out, 4, Color(0.90, 0.89, 0.84))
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
		for k5 in 4:
			TownProps.jar(small, "chum", "glaze_brown", g3(c + out * 16.0 - side * (8.0 + k5 * 1.4), -0.02), rng.randf() * TAU, 1.05)
		I._collide_box(g3(c + out * 16.0 - side * 10.1, 0.5), Vector3(6.0, 1.0, 1.2), yaw_of(out))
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

	## Miếu nhỏ: thân tường đỏ, mái ngói cong đầu đao, bát hương trước cửa.
	func _shrine(p: Vector2, face: Vector2) -> void:
		var yaw := yaw_of(face)
		var bs := Basis(Vector3.UP, yaw)
		var y := h(p)
		var base := Vector3(p.x, y, p.y)
		TownProps.platform(I, b, base, yaw, 4.6, 5.0, 0.35, Settlement.m_stone(), 2.0)
		var fl := base + Vector3(0, 0.35, 0)
		b.box(Settlement.m_red(), Vector3(3.0, 2.3, 3.4), Transform3D(bs, fl + Vector3(0, 1.15, 0)), 0.04)
		b.box(TownProps.mat("lacquer"), Vector3(1.2, 1.8, 0.08), Transform3D(bs, fl + bs * Vector3(0, 0.9, 1.72)), 0.01)
		b.box(Settlement.m_dark(), Vector3(0.95, 1.6, 0.06), Transform3D(bs, fl + bs * Vector3(0, 0.82, 1.75)), 0.01)
		I._collide_box(fl + Vector3(0, 1.15, 0), Vector3(3.0, 2.3, 3.4), yaw)
		TownProps.curved_roof(I, b, fl + Vector3(0, 2.2, 0), yaw, 3.0, 3.4, 1.5, 0.8, 0.45, 0.3, {})
		TownProps.jar(small, "ang", "bronze", fl + bs * Vector3(0, 0.0, 2.6) - Vector3(0, 0.35, 0), 0.0, 0.9)
		claim(p, 4.0)

	# ===================== Làng Lò Gốm =====================

	func pottery() -> void:
		var yaw_out := yaw_of(out)
		# Phố làng một dãy, giếng giữa làng.
		claim(c, 7.0)
		well(c + out * 2.0)
		# Miếu tổ nghề gốm cuối phố: đình nhỏ mái cong.
		TownProps.dinh(I, b, c + side * 46.0 - out * 14.0, out, 7.0, 5.0, 2.6, 2)
		claim(c + side * 46.0 - out * 14.0, 7.0)
		street(c - side * 56.0, c + side * 56.0, 3.8, 10.0, 2, 0.3)
		# Lò rồng: thân vòm gạch dài 34 m nằm theo sườn đồi sau làng, mái tranh từng bậc, ống khói đầu trên.
		var kl: Array = fr["kiln"]
		var k0: Vector2 = kl[0]
		var kd: Vector2 = kl[1]
		var kp := Vector2(-kd.y, kd.x)
		if (c - k0).dot(kp) < 0.0:
			kp = -kp
		TownProps.dragon_kiln(I, b, small, k0, kd, 14, rng)
		claim(k0 + kd * 17.0, 19.0)
		view_from("pottery_kiln", k0 + kd * 15.0, 2.0, kp * 0.85 - kd * 0.5, 32.0, 7.0)
		view_from("pottery_kiln_mouth", k0, 1.5, -kd * 0.75 + kp * 0.66, 11.0, 2.0)
		probe("pottery_kiln_side", k0 + kd * 12.0 - kp * 6.5, kp, 5.2)
		# Củi xếp đống dọc thân lò (phía làng) và cạnh cửa lò.
		for e: Array in [[5.5, 6.0], [14.0, 6.0], [23.0, 5.0]]:
			TownProps.woodpile(I, b, k0 + kd * float(e[0]) + kp * 5.6, yaw_of(kd), float(e[1]), 1.1, 6, rng)
		TownProps.woodpile(I, b, k0 - kd * 4.0 - kp * 5.5, yaw_of(kp), 4.0, 1.1, 5, rng)
		# Hai lò bầu, đống củi giữa.
		for sg: float in [-1.0, 1.0]:
			var r0 := P(22.0, 25.0 + sg * 7.5)
			TownProps.round_kiln(I, b, r0, out)
			claim(r0, 3.6)
		TownProps.woodpile(I, b, P(23.0, 25.0), yaw_of(out), 4.0, 1.2, 5, rng)
		view_from("pottery_round", P(22.0, 25.0), 2.0, -out * 0.85 + side * 0.5, 17.0, 9.0)
		probe("pottery_round", P(22.0, 17.5) + out * 7.0, -out, 4.4)
		# Lán nặn gốm: mái tranh, bàn xoay, gốm mộc chờ phơi.
		var WS := P(-16.0, 19.0)
		var yw := thatch_shed(WS, -out, 5.0, 6.0, 2.4)
		var wb := Basis(Vector3.UP, yaw_of(-out))
		for k in 2:
			var wp := Vector3(WS.x, yw, WS.y) + wb * Vector3(-1.2 + k * 2.4, 0, 0.6)
			b.cyl(TownProps.mat("wood_dark"), wp, wp + Vector3(0, 0.55, 0), 0.08, 0.08, 6, true)
			b.cyl(TownProps.mat("wood"), wp + Vector3(0, 0.55, 0), wp + Vector3(0, 0.62, 0), 0.42, 0.42, 14, true)
			TownProps.jar(small, ["vai", "binh"][k], "clay", wp + Vector3(0, 0.62, 0), 0.0, 0.5)
			I._collide_cyl(wp, 0.45, 0.62)
		for k2 in 7:
			var gp := Vector3(WS.x, yw, WS.y) + wb * Vector3(-2.1 + k2 * 0.7, 0, -2.2)
			TownProps.jar(small, ["chum", "vai", "binh", "ang"][k2 % 4], "clay", gp, rng.randf() * TAU, 0.6)
		I._collide_box(Vector3(WS.x, yw + 0.35, WS.y) + wb * Vector3(0, 0, -2.2), Vector3(5.0, 0.7, 0.7), yaw_of(-out))
		# Sân phơi gốm trước làng: giá hai tầng bày chum bình, hàng chum vại lớn dưới đất.
		var Y := c + out * 22.0
		for r in 3:
			TownProps.drying_rack(I, b, small, P(-22.0 - r * 3.4, -10.0), yaw_of(side), 11.0, rng)
		var glz := ["glaze_brown", "glaze_brown", "glaze_celadon", "glaze_blue", "terracotta", "glaze_cream"]
		for r2 in 3:
			for k4 in 5:
				var jp := P(-23.0 - r2 * 2.1, 6.0 + k4 * 2.0)
				var kind: String = ["chum", "vai"][(r2 + k4) % 2]
				TownProps.jar(b, kind, glz[rng.randi() % glz.size()], g3(jp, -0.03), rng.randf() * TAU, 1.15 if kind == "chum" else 1.05)
				I._collide_cyl(g3(jp, -0.03), 0.52, 1.15)
		claim(Y + out * 3.0, 14.0)
		view_from("pottery_yard", P(-25.0, 0.0), 0.8, out * 0.8 - side * 0.6, 15.0, 3.0)
		probe("pottery_rack", P(-31.5, -10.0), -out, 2.6)
		# Hố đất sét.
		var pit := c + out * 44.0 + side * 26.0
		TownProps.clay_pit(I, b, small, pit, 3.2, rng)
		small.model(Island.SURVIVAL + "bucket.glb", Transform3D(Basis().scaled(Vector3.ONE * 3.0), g3(pit + side * 5.8 - out * 1.5)))
		small.model(Island.SURVIVAL + "tool-shovel.glb", Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 3.0), g3(pit - side * 5.2, 0.05)))
		lamp(c - side * 8.0 + out * 4.0)
		lamp(c + side * 20.0 + out * 4.0)
		npc(k0 - kd * 3.2 + kp * 3.0, "villager", "Người đốt lò", "villager", [
			"Lò rồng đốt ba ngày ba đêm. Củi phải chở từ rừng trên núi xuống.",
			"Đừng đứng sát miệng lò, nóng tới cháy lông mày.",
		])
		npc(P(-23.0, -2.6), "villager", "Thợ gốm già", "villager", [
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
		# Chùa trên đầu xóm: cổng tam quan, sân lát đá, cây đa, chậu cảnh, chùa hai tầng tám mái.
		TownProps.tam_quan(I, b, P(22.0, 0.0), out, 6.0)
		claim(P(22.0, 0.0), 6.0)
		for sx: float in [-1.0, 1.0]:
			claim(P(22.0, 8.5 * sx), 3.5)
		TownProps.paving(b, I, P(35.0, 0.0), yaw_out, 18.0, 22.0, 3.0)
		var yp := TownProps.pagoda(I, b, P(37.0, 0.0), out, 8.0)
		claim(P(37.0, 0.0), 8.0)
		TownProps.banyan(I, b, P(27.5, -9.5), 0.8, rng)
		claim(P(27.5, -9.5), 4.0)
		for sx2: float in [-1.0, 1.0]:
			TownProps.bonsai(I, b, small, P(31.0, 7.2 * sx2), rng)
			TownProps.bonsai(I, b, small, P(25.5, 5.0 * sx2), rng)
		# Lư hương đá giữa sân.
		var lu := P(28.3, 0.0)
		b.box(TownProps.mat("stone"), Vector3(1.0, 0.7, 1.0), Transform3D(Basis(Vector3.UP, yaw_out), g3(lu, 0.2)), 0.05)
		TownProps.jar(small, "ang", "bronze", g3(lu, 0.55), 0.0, 1.0)
		I._collide_box(g3(lu, 0.45), Vector3(1.0, 0.9, 1.0), yaw_out)
		view_from("tea_pagoda", P(34.0, 0.0), 4.0, out * 0.95 + side * 0.3, 28.0, 3.2)
		probe("tea_pagoda", P(37.0, 0.0) + side * 10.5, -side, 8.0)
		probe("tea_gate_pillar", P(22.0, 4.75) + out * 3.0, -out, 2.8)
		var _yp := yp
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
		thatch_shed(c - out * 9.0, out, 6.0, 8.0)
		sacks(c - out * 9.0, yaw_out, 6, Color(0.36, 0.44, 0.22))
		well(c + side * 10.0 - out * 12.0)
		# Cây bóng mát rải trên đồi chè (đặt trước để luống chè chừa gốc).
		var trees: Array = []
		for k2 in 10:
			var d2 := Vector2.from_angle(rng.randf() * TAU)
			if absf(d2.dot(side)) > 0.9 or d2.dot(-out) > 0.7:
				continue
			var q2 := c + d2 * rng.randf_range(54.0, 92.0)
			prop(Island.NATURE + "tree_thin.glb", q2, rng.randf() * TAU, rng.randf_range(5.0, 6.5), 0.3, 3.0)
			trees.append(q2)
		# Đồi chè: luống chạy theo đường đồng mức quanh xóm, chừa đường đất, chùa, nhà, cây.
		var ml := Island.mainland
		var org := Vector2(I.position.x, I.position.z)
		var skip := func(p: Vector2) -> bool:
			var rel := p - c
			# Tám lối đi toả từ xóm ra hết đồi, cách nhau 45° (R3: luống cao 0,75 m không bước qua được).
			for k in 8:
				var ray := out.rotated(PI * 0.25 * k + PI * 0.125)
				if rel.dot(ray) > 0.0 and absf(rel.cross(ray)) < 2.4:
					return true
			var ao := rel.dot(-out)
			if ao > 14.0 and ao < 52.0 and absf(rel.dot(side)) < 17.0:
				return true
			for t: Vector2 in trees:
				if p.distance_to(t) < 1.6:
					return true
			for q: Array in placed:
				if p.distance_to(q[0]) < float(q[1]) + 1.0:
					return true
			if ml != null and ml.road_at(org.x + p.x, org.y + p.y).x < 4.5:
				return true
			return absf(rel.dot(side)) > 40.0 and absf(rel.dot(out)) < 5.0
		var n_rows := TownProps.tea_rows(I, c, 50.0, 100.0, skip)
		claim(c, 40.0)
		view_from("tea_hill", c - out * 20.0, 0.0, out * 0.3 + side * 0.95, 95.0, 30.0)
		view_from("tea_rows", c + side * 62.0, 1.0, -side * 0.6 + out * 0.8, 22.0, 3.0)
		for la: float in [-1.0, 1.0]:
			lamp(c + side * (la * 30.0) + out * 2.0)
		npc(c + side * 34.0 + out * 3.0, "villager", "Cô hái chè", "villager", [
			"Hái chè phải hái lúc sương chưa tan, một tôm hai lá thôi.",
			"Chè này gánh xuống Lam Hải, quan trên đó uống mỗi sáng.",
		])
		npc(trays - side * 7.0, "merchant", "Ông chủ đồi chè", "villager", [
			"Cả đồi này ba đời nhà tôi trồng. Đường đất bên kia xuống Thành Lam Hải, bên này ra Làng Bãi Dài.",
		])
		npc(P(26.8, 2.6), "villager", "Sư trụ trì", "villager", [
			"Chùa nhỏ, nhưng chuông nghe tới tận bờ biển khi trời lặng gió.",
			"Người đi biển lên đây xin quẻ trước chuyến xa. Quẻ nào cũng bảo: đừng tham.",
		])
		walk_line(c - side * 44.0, c + side * 44.0, [-1.2, 1.2])
		walk_ring(trays, 8.5, 12)
		walk_line(c - out * 2.0, c - out * 25.5, [0.0])
		I.set_meta("tea_bushes", n_rows)
