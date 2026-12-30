class_name IsleNorth
extends RefCounted
## AS1: những nơi riêng của hai đảo lớn phía tây bắc và bắc (scripts/big_isle.gd, theme "moor" và "vine").
##   circle   vòng đá dựng cổ         abbey    tu viện đổ: nhà nguyện hoang, sân có hành lang vòm, tháp tròn
##   whaling  trạm cá voi             mission  nhà truyền giáo có cổng, sân, hàng bách
##   winery   trang trại nho          mill     cối xay gió
## steps(isle, poi) trả về các bước dựng (đảo lớn mỗi khung một bước). Khung cục bộ của mỗi nơi: gốc ở tâm nơi đó, +Z quay về
## phía p["dir"] (cổng; trạm cá voi thì +Z ra biển), +X sang phải. Hình dựng bằng OutpostKit / EuroProps / TownProps có sẵn.


static func steps(isle: BigIsle, p: Dictionary) -> Array:
	match str(p["kind"]):
		"circle":
			return [_circle.bind(isle, p)]
		"abbey":
			return _abbey(isle, p)
		"whaling":
			return _whaling(isle, p)
		"mission":
			return _mission(isle, p)
		"winery":
			return _winery(isle, p)
		"mill":
			return [_mill.bind(isle, p)]
	return []


# ---------- Khung ----------

## Bộ đồ dựng có gốc ở nơi p; toạ độ cục bộ, va chạm ghi thẳng vào đảo.
static func _kit(isle: BigIsle, p: Dictionary) -> OutpostKit:
	var c: Vector2 = p["pos"]
	var dir: Vector2 = p.get("dir", Vector2.DOWN)
	var yaw := atan2(dir.x, dir.y)
	var y := isle.th(c.x, c.y)
	var root := Node3D.new()
	root.name = "Noi_" + str(p["id"])
	isle.add_child(root)
	root.position = Vector3(c.x, y, c.y)
	root.rotation.y = yaw
	var xf := root.transform
	var k := OutpostKit.new().setup(isle, root, func(at: Vector2) -> float:
		var q := xf * Vector3(at.x, 0, at.y)
		return isle.th(q.x, q.z) - y, Vector3.ZERO, hash(str(isle.def["id"]) + str(p["id"])))
	k.to_isl = xf
	k.solid = func(at: Vector3, size: Vector3, yw: float) -> void: isle._collide_box(xf * at, size, yw + yaw)
	return k


## Điểm cục bộ -> toạ độ đảo.
static func _g(k: OutpostKit, x: float, z: float) -> Vector2:
	var q := k.to_isl * Vector3(x, 0, z)
	return Vector2(q.x, q.z)


## Người trong danh sách của IsleSites (cối xay, nhà nguyện): [chỗ, hướng nhìn, trang phục, tên, lời].
static func _people(isle: BigIsle, k: OutpostKit, out: Dictionary) -> void:
	for e: Array in out["people"]:
		var at: Vector2 = e[0]
		var n0 := isle.npcs.size()
		isle._add_npc(isle.free_spot(_g(k, at.x, at.y), 0.4), str(e[2]), str(e[3]), "villager", e[4])
		if isle.npcs.size() > n0:
			var f: Vector2 = e[1]
			(isle.npcs[-1] as Node3D).rotation.y = atan2(f.x, f.y) + k.to_isl.basis.get_euler().y


static func _bone() -> Material:
	return GeoKit.flat("in_bone", Color(0.66, 0.62, 0.51), 0.85)


# ---------- Vòng đá dựng ----------

## Một phiến đá dựng: thân dẹt, eo lõm, đỉnh vát lệch, mặt lồi lõm vì mưa gió. Gốc ở chân, cao 1 (nhân cỡ khi đặt).
static func _menhir(v: int) -> Array:
	var key := "in_menhir_%d" % v
	if TownProps._cache.has(key):
		return TownProps._cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + v
	var nz := FastNoiseLite.new()
	nz.seed = 700 + v
	nz.frequency = 0.9
	const SEG := 16
	const LEV := 11
	var slant := rng.randf_range(-0.16, 0.16)
	var lean := rng.randf_range(-0.10, 0.10)
	var rows: Array = []
	for j in LEV + 1:
		var t := float(j) / LEV
		var row := PackedVector3Array()
		var w := (0.5 - 0.10 * t - 0.05 * sin(t * PI * 1.6)) * (1.0 if j < LEV else 0.80)
		var d := (0.30 - 0.07 * t) * (1.0 if j < LEV else 0.72)
		for i in SEG:
			var a := TAU * i / SEG
			var ca := cos(a)
			var sa := sin(a)
			# Tiết diện vuông bo góc.
			var q := pow(absf(ca), 0.62) * signf(ca)
			var r := pow(absf(sa), 0.62) * signf(sa)
			var n := nz.get_noise_3d(q * 1.3, t * 4.2, r * 1.3) * 0.17 + nz.get_noise_3d(q * 4.0 + 7.0, t * 12.0, r * 4.0) * 0.07
			row.append(Vector3(q * w * (1.0 + n) + lean * t * t, t * (1.0 + slant * q * 0.5) - 0.0, r * d * (1.0 + n * 1.4)))
		rows.append(row)
	var g := TownProps.Geo.new()
	var nrm := func(j: int, i: int) -> Vector3:
		var up: Vector3 = (rows[mini(j + 1, LEV)] as PackedVector3Array)[i] - (rows[maxi(j - 1, 0)] as PackedVector3Array)[i]
		var sd: Vector3 = (rows[j] as PackedVector3Array)[(i + 1) % SEG] - (rows[j] as PackedVector3Array)[(i + SEG - 1) % SEG]
		return up.cross(sd).normalized()
	for j in LEV:
		for i in SEG:
			var i2 := (i + 1) % SEG
			g.quad(rows[j][i], rows[j][i2], rows[j + 1][i2], rows[j + 1][i], nrm.call(j, i), nrm.call(j, i2), nrm.call(j + 1, i2), nrm.call(j + 1, i))
	var top := Vector3.ZERO
	for q2: Vector3 in rows[LEV]:
		top += q2 / SEG
	top.y += 0.03
	for i in SEG:
		g.tri(top, rows[LEV][i], rows[LEV][(i + 1) % SEG], Vector3.UP, Vector3.UP, Vector3.UP)
	var foot := Vector3.ZERO      # đáy: đá đổ nằm ngang thì thấy
	for q3: Vector3 in rows[0]:
		foot += q3 / SEG
	for i in SEG:
		g.tri(foot, rows[0][(i + 1) % SEG], rows[0][i], Vector3.DOWN, Vector3.DOWN, Vector3.DOWN)
	var out := g.arr()
	TownProps._cache[key] = out
	return out


static func _circle(isle: BigIsle, p: Dictionary) -> void:
	isle.tag("vong_da")
	var k := _kit(isle, p)
	var rng := k.rng
	var st := Settlement.m_ruin()
	const R := 11.5
	const N := 13
	for i in N:
		var a := TAU * i / N + 0.2
		var at := Vector2(cos(a), sin(a)) * (R + rng.randf_range(-0.35, 0.35))
		var h := rng.randf_range(2.7, 4.6)
		var w := rng.randf_range(1.5, 2.1)
		var yaw := atan2(at.x, at.y) + rng.randf_range(-0.14, 0.14)
		if i == 9:
			continue      # một chỗ trống: đá đã bị lấy đi
		if i in [4, 11]:
			# Đá đổ, nửa chìm trong cỏ.
			var b := Basis(Vector3.UP, yaw + 0.6) * Basis(Vector3.RIGHT, PI * 0.5 - 0.05)
			TownProps.put(k.bt, st, _menhir(i % 5), Transform3D(b * Basis.from_scale(Vector3(w, h, w)), k.p3(at, 0.18)))
			var mid := at + Vector2(sin(yaw + 0.6), cos(yaw + 0.6)) * h * 0.5
			k.col_box(k.p3(mid, 0.25), Vector3(w * 0.95, 0.9, h), yaw + 0.6)
			continue
		var lean := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.09, 0.09)) * Basis(Vector3.BACK, rng.randf_range(-0.06, 0.06))
		TownProps.put(k.bt, st, _menhir(i % 5), Transform3D(lean * Basis.from_scale(Vector3(w, h + 0.5, w)), k.p3(at, -0.5)))
		k.col_box(k.p3(at, h * 0.5 - 0.2), Vector3(w * 0.92, h + 0.4, w * 0.56), yaw)
		for j in 3:
			k.tuft(at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.8, 1.2))
	# Hòn đá mốc đứng ngoài vòng, phiến bàn giữa vòng, ụ đá xếp.
	var out := Vector2(4.0, 17.0)
	TownProps.put(k.bt, st, _menhir(2), Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.12) * Basis.from_scale(Vector3(1.7, 4.4, 1.9)), k.p3(out, -0.5)))
	k.col_box(k.p3(out, 1.7), Vector3(1.6, 4.0, 1.1), 0.4)
	isle.tag("ban_da")
	TownProps.put(k.bt, st, _menhir(3), Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.9, 3.0, 1.5)), k.p3(Vector2(0, 0) - Vector2(sin(0.7), cos(0.7)) * 1.5, 0.35)))
	k.col_box(k.p3(Vector2.ZERO, 0.35), Vector3(1.8, 0.95, 3.0), 0.7)
	for i in 9:
		var q := Vector2(-5.2, 3.6) + Vector2.from_angle(TAU * i / 9.0) * (0.55 if i % 2 == 0 else 0.2)
		var s := rng.randf_range(0.22, 0.36)
		k.bt.mesh(GeoKit.rock_mesh(i), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.3, s, s)), k.p3(q, 0.1 + 0.28 * (i % 3))), st)
	k.col_box(k.p3(Vector2(-5.2, 3.6), 0.4), Vector3(1.3, 1.0, 1.3), 0.0)
	k.flush("Vong")


# ---------- Tu viện đổ ----------

static func _abbey(isle: BigIsle, p: Dictionary) -> Array:
	var k := _kit(isle, p)
	return [
		func() -> void:
			var out := {"people": [], "items": []}
			IsleSites.chapel(k, out, isle.seed_i + 3)
			_people(isle, k, out),
		func() -> void:
			_cloister(k),
		func() -> void:
			_round_tower(k, Vector2(-17.0, -17.5))
			for q: Vector2 in [Vector2(-9.0, 9.5), Vector2(-21.5, 8.0), Vector2(9.0, 12.0), Vector2(0.5, -16.0)]:
				_rubble(k, q, 2.2, 14)
			k.flush("Tu_vien"),
	]


## Sân trong có hành lang vòm bên hông nhà nguyện: còn vài nhịp vòm, chỗ khác chỉ còn chân cột.
static func _cloister(k: OutpostKit) -> void:
	k.isl.tag("hanh_lang")
	var wall := Settlement.m_ruin()
	var blk := Settlement.m_stone()
	var rng := k.rng
	const X0 := -22.0
	const X1 := -9.5
	const Z0 := -9.0
	const Z1 := 4.0
	# [đầu, cuối, những nhịp còn vòm]
	for side: Array in [[Vector2(X0, Z1), Vector2(X1, Z1), [0, 1]], [Vector2(X0, Z0), Vector2(X1, Z0), [1, 2, 3]], [Vector2(X0, Z0), Vector2(X0, Z1), [0, 3]]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var d := (b - a).normalized()
		var bays := 4
		var ln := a.distance_to(b) / bays
		var yaw := atan2(-d.y, d.x)      # trục X cục bộ của tường chạy theo d
		var bs := Basis(Vector3.UP, yaw)
		var y0 := minf(k.y_of(a), k.y_of(b))
		for i in bays + 1:
			var q := a + d * (i * ln)
			var whole: bool = i in side[2] or (i - 1) in side[2]
			var h := 3.4 if whole else rng.randf_range(0.7, 2.0)
			k.bt.box(blk, Vector3(0.62, h + 0.6, 0.62), Transform3D(bs, Vector3(q.x, y0 + (h - 0.6) * 0.5, q.y)), 0.05)
			k.col_box(Vector3(q.x, y0 + h * 0.5, q.y), Vector3(0.62, h + 0.6, 0.62), yaw)
		for i in side[2]:
			var m := a + d * ((float(i) + 0.5) * ln)
			var g := TownProps.Geo.new()
			EuroProps.arch_wall(g, -ln * 0.5 + 0.3, ln * 0.5 - 0.3, 2.0, 3.75, -0.26, 0.26, 10)
			TownProps.put(k.bt, wall, g.arr(), Transform3D(bs, Vector3(m.x, y0, m.y)))
			k.col_box(Vector3(m.x, y0 + 3.55, m.y), Vector3(ln - 0.6, 0.5, 0.52), yaw)
			# Đầu tường nham nhở.
			for j in 3:
				var hh := rng.randf_range(0.15, 0.6)
				k.bt.box(wall, Vector3(ln / 3.0, hh, 0.5), Transform3D(bs, Vector3(m.x, y0 + 3.7 + hh * 0.5, m.y) + bs * Vector3((j - 1) * ln / 3.0, 0, 0)), 0.05)
	# Giếng cạn giữa sân, ghế đá.
	var w := k.p3(Vector2(-15.8, -2.5))
	TownProps.put(k.bt, blk, TownProps.lathe("well_ring", [Vector2(1.05, -0.2), Vector2(1.05, 0.8), Vector2(1.05, 0.8), Vector2(1.12, 0.86), Vector2(1.12, 0.95),
		Vector2(0.8, 0.95), Vector2(0.8, 0.95), Vector2(0.8, 0.3), Vector2(0.0, 0.3)], 14), Transform3D(Basis(), w))
	k.col_box(w + Vector3(0, 0.4, 0), Vector3(2.0, 1.1, 2.0), 0.0)
	k.isl.tag("ghe_da")
	k.bt.box(blk, Vector3(2.0, 0.18, 0.55), Transform3D(Basis(), k.p3(Vector2(-15.8, 1.6), 0.46)), 0.04)
	for sx: float in [-0.75, 0.75]:
		k.bt.box(blk, Vector3(0.3, 0.6, 0.45), Transform3D(Basis(), k.p3(Vector2(-15.8 + sx, 1.6), 0.12)), 0.03)
	k.col_box(k.p3(Vector2(-15.8, 1.6), 0.25), Vector3(2.0, 0.6, 0.55), 0.0)


## Tháp chuông tròn thuôn dần kiểu đảo Bắc Âu, đỉnh đã sập, cửa mở cao trên đầu người (đặc, không vào được).
static func _round_tower(k: OutpostKit, at: Vector2) -> void:
	k.isl.tag("thap_tron")
	var wall := Settlement.m_ruin()
	var blk := Settlement.m_stone()
	var o := k.p3(at)
	const H := 15.0
	const SEG := 28
	const LEV := 12
	var rng := k.rng
	var rad := func(t: float) -> float: return lerpf(2.75, 2.05, t)
	var tops := PackedFloat32Array()
	for i in SEG:
		tops.append(H - 1.6 * absf(sin(i * PI / SEG + 0.7)) - rng.randf_range(0.0, 0.7))
	var g := TownProps.Geo.new()
	for i in SEG:
		var i2 := (i + 1) % SEG
		var d0 := Vector3(cos(TAU * i / SEG), 0, sin(TAU * i / SEG))
		var d1 := Vector3(cos(TAU * i2 / SEG), 0, sin(TAU * i2 / SEG))
		for j in LEV:
			var t0 := float(j) / LEV
			var t1 := float(j + 1) / LEV
			var r0: float = rad.call(t0)
			var r1: float = rad.call(t1)
			var y00 := lerpf(-0.8, tops[i], t0)
			var y01 := lerpf(-0.8, tops[i], t1)
			var y10 := lerpf(-0.8, tops[i2], t0)
			var y11 := lerpf(-0.8, tops[i2], t1)
			g.quad(d0 * r0 + Vector3(0, y00, 0), d1 * r0 + Vector3(0, y10, 0), d1 * r1 + Vector3(0, y11, 0), d0 * r1 + Vector3(0, y01, 0), d0, d1, d1, d0)
		# Mép tường dày và mặt trong phần miệng.
		var rt: float = rad.call(1.0)
		var a0 := d0 * rt + Vector3(0, tops[i], 0)
		var a1 := d1 * rt + Vector3(0, tops[i2], 0)
		var b0 := d0 * (rt - 0.8) + Vector3(0, tops[i] - 0.1, 0)
		var b1 := d1 * (rt - 0.8) + Vector3(0, tops[i2] - 0.1, 0)
		g.quad(a0, a1, b1, b0, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)
		g.quad(b0, b1, d1 * (rt - 0.8) + Vector3(0, H - 4.5, 0), d0 * (rt - 0.8) + Vector3(0, H - 4.5, 0), -d0, -d1, -d1, -d0)
	TownProps.put(k.bt, wall, g.arr(), Transform3D(Basis(), o))
	k.bt.cyl(TownProps.mat("hole"), o + Vector3(0, H - 4.6, 0), o + Vector3(0, H - 4.5, 0), 1.3, 1.3, 16)
	TownProps._arch_slot(k.bt, Basis(), o + Vector3(0, 4.2, 2.60), 0.9, 1.9, TownProps.mat("hole"), blk)
	for e: Array in [[1.9, 7.6], [4.0, 9.8], [0.4, 11.6]]:
		var rb := Basis(Vector3.UP, float(e[0]))
		TownProps._arch_slot(k.bt, rb, o + rb * Vector3(0, float(e[1]), float(rad.call(float(e[1]) / H)) - 0.05), 0.45, 1.0, TownProps.mat("hole"), blk)
	for j in 4:
		k.col_box(o + Vector3(0, H * 0.45, 0), Vector3(2.6 * 0.765, H * 0.9 + 1.0, 2.6 * 1.848), PI * 0.25 * j)


## Đống đá đổ.
static func _rubble(k: OutpostKit, at: Vector2, r: float, n: int) -> void:
	k.isl.tag("da_do")
	for i in n:
		var q := at + Vector2.from_angle(k.rng.randf() * TAU) * sqrt(k.rng.randf()) * r
		var s := k.rng.randf_range(0.18, 0.48)
		k.bt.mesh(GeoKit.rock_mesh(i), Transform3D(Basis(Vector3.UP, k.rng.randf() * TAU).scaled(Vector3(s * 1.4, s, s)), k.p3(q, s * 0.25)), Settlement.m_ruin())
	k.col_box(k.p3(at, 0.15), Vector3(r * 1.1, 0.7, r * 1.1), 0.0)


# ---------- Trạm cá voi ----------

static func _whaling(isle: BigIsle, p: Dictionary) -> Array:
	var k := _kit(isle, p)
	return [
		func() -> void:
			_jaw_gate(k, Vector2(0.0, -21.0))
			_try_works(k, Vector2(-11.0, -6.0))
			k.hut(Vector2(13.5, -14.0), Vector2(-0.35, 1.0), 6.2, 4.6),
		func() -> void:
			_slipway(isle, k, 3.0),
		func() -> void:
			_whale(k, Vector2(-14.5, 13.0), 1.75),
		func() -> void:
			var sb := Settlement.new()
			sb.isl = isle
			sb.rng.seed = isle.seed_i + 61
			# Thùng dầu xếp hàng, xuồng úp, giàn phơi, bàn xẻ thịt, đá mài.
			for i in 5:
				k.barrel(Vector2(-3.6 + i * 1.05, -13.2), 1.05)
			for i in 4:
				k.barrel(Vector2(-3.1 + i * 1.05, -14.3), 1.05)
			k.stack(Vector2(20.5, -8.0), 0.3)
			k.kegs(Vector2(-18.0, -10.5), 4)
			k.meat_rack(Vector2(17.5, 1.5), 1.35)
			k.meat_rack(Vector2(20.5, 2.5), 1.35)
			k.grindstone(Vector2(9.5, -4.0), 0.4)
			k.cart(Vector2(8.6, -19.0), 1.9)
			_flense_table(k, Vector2(-3.4, 1.6))
			_harpoons(k, Vector2(9.0, -10.0))
			k.log_seat(Vector2(-15.5, -1.4), 0.5)
			sb.small = k.sm
			var b := GeoKit.Batch.new(Vector3((p["pos"] as Vector2).x, 0.0, (p["pos"] as Vector2).y))
			for q: Vector2 in [Vector2(-6.5, -16.0), Vector2(8.2, 6.0)]:
				sb.lamp(b, isle.free_spot(_g(k, q.x, q.y), 0.3))
			b.flush(isle, "TramDen", 700.0, true)
			k.flush("Tram")
			isle._folk(str(p["id"]), [_g(k, 5.6, -7.0), _g(k, 9.4, 1.0), _g(k, -8.6, -2.6)])
			_smoke(isle, k, Vector2(-11.0, -6.0)),
	]


## Ống cong thuôn qua các điểm.
static func _curve(b: GeoKit.Batch, m: Material, pts: Array, r0: float, r1: float, seg := 9, flat := 1.0) -> void:
	var g := TownProps.Geo.new()
	var n := pts.size()
	var rings: Array = []
	var nrms: Array = []
	var side := Vector3.ZERO
	for i in n:
		var d := ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - d * side.dot(d)).normalized()
		var up := side.cross(d)
		var r := lerpf(r0, r1, float(i) / (n - 1))
		var ring := PackedVector3Array()
		var nr := PackedVector3Array()
		for j in seg:
			var a := TAU * j / seg
			ring.append((pts[i] as Vector3) + side * cos(a) * r + up * sin(a) * r * flat)
			nr.append((side * cos(a) * flat + up * sin(a)).normalized())
		rings.append(ring)
		nrms.append(nr)
	for i in n - 1:
		for j in seg:
			var j2 := (j + 1) % seg
			g.quad(rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j], nrms[i][j], nrms[i][j2], nrms[i + 1][j2], nrms[i + 1][j])
	for e: Array in [[0, -1.0], [n - 1, 1.0]]:
		var o: Vector3 = pts[e[0]]
		var dn := ((pts[n - 1] as Vector3) - (pts[n - 2] as Vector3)).normalized() if int(e[0]) > 0 else ((pts[0] as Vector3) - (pts[1] as Vector3)).normalized()
		for j in seg:
			g.tri(o, rings[e[0]][j], rings[e[0]][(j + 1) % seg], dn, dn, dn)
	TownProps.put(b, m, g.arr(), Transform3D())


## Cổng bằng hai nhánh xương hàm cá voi dựng chụm đầu trên lối vào trạm.
static func _jaw_gate(k: OutpostKit, at: Vector2) -> void:
	k.isl.tag("cong_xuong")
	for s: float in [-1.0, 1.0]:
		var pts: Array = []
		for i in 13:
			var t := i / 12.0
			pts.append(k.p3(at) + Vector3(s * (2.35 * cos(t * PI * 0.47) + 0.42 * sin(t * PI)), -0.5 + 6.1 * sin(t * PI * 0.5), 0.12 * sin(t * PI)))
		_curve(k.bt, _bone(), pts, 0.27, 0.12, 10, 0.68)
		k.col_box(k.p3(at + Vector2(s * 2.5, 0), 1.2), Vector3(0.6, 3.0, 0.5), 0.0)
		for i in 6:
			var q := at + Vector2(s * 2.4, 0) + Vector2.from_angle(TAU * i / 6.0) * 0.55
			var z := k.rng.randf_range(0.16, 0.28)
			k.bt.mesh(GeoKit.rock_mesh(i), Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3(z * 1.3, z, z)), k.p3(q, 0.06)), Settlement.m_rock())
	k.bt.cyl(Settlement.m_rope(), k.p3(at) + Vector3(-0.35, 5.45, 0), k.p3(at) + Vector3(0.35, 5.45, 0), 0.09, 0.09, 7)


## Lò nấu mỡ: bệ gạch ám khói, hai chảo gang, ống khói, mái che ván trên bốn cột.
static func _try_works(k: OutpostKit, at: Vector2) -> void:
	k.isl.tag("lo_mo")
	var o := k.p3(at)
	var br := EuroProps.mat("brick_soot")
	var iron := OutpostKit.m_gun()
	k.bt.box(TownProps.mat("paving"), Vector3(7.4, 0.3, 5.4), Transform3D(Basis(), o + Vector3(0, -0.02, 0)), 0.03)
	k.bt.box(TownProps.mat("brick_kiln"), Vector3(4.6, 1.15, 2.1), Transform3D(Basis(), o + Vector3(0, 0.62, -0.5)), 0.04)
	k.bt.box(br, Vector3(4.75, 0.14, 2.25), Transform3D(Basis(), o + Vector3(0, 1.24, -0.5)), 0.03)
	k.col_box(o + Vector3(0, 0.6, -0.5), Vector3(4.7, 1.4, 2.2), 0.0)
	for sx: float in [-1.15, 1.15]:
		var c := o + Vector3(sx, 1.2, -0.5)
		TownProps.put(k.bt, iron, TownProps.lathe("in_try_pot", [Vector2(0.72, 0.0), Vector2(0.90, 0.28), Vector2(0.98, 0.42), Vector2(0.98, 0.42), Vector2(0.88, 0.42), Vector2(0.88, 0.42), Vector2(0.84, 0.26)], 20), Transform3D(Basis(), c))
		k.bt.cyl(GeoKit.flat("in_oil", Color(0.16, 0.12, 0.05), 0.12), c + Vector3(0, 0.27, 0), c + Vector3(0, 0.29, 0), 0.85, 0.85, 18)
		# Miệng lò, than hồng.
		k.bt.box(TownProps.mat("hole"), Vector3(0.8, 0.55, 0.06), Transform3D(Basis(), o + Vector3(sx, 0.48, 0.56)), 0.0)
		k.sm.box(GeoKit.flat("in_ember", Color(0.9, 0.25, 0.05), 0.8, 0.0, 1.6), Vector3(0.6, 0.12, 0.05), Transform3D(Basis(), o + Vector3(sx, 0.3, 0.60)), 0.0)
	k._light(o + Vector3(0, 0.7, 1.3), 1.1, 6.0, Color(1.0, 0.55, 0.22))
	k.bt.box(br, Vector3(0.95, 5.2, 0.95), Transform3D(Basis(), o + Vector3(0, 2.6, -2.0)), 0.03)
	k.bt.box(br, Vector3(1.15, 0.25, 1.15), Transform3D(Basis(), o + Vector3(0, 5.1, -2.0)), 0.03)
	k.col_box(o + Vector3(0, 2.6, -2.0), Vector3(0.95, 5.2, 0.95), 0.0)
	# Mái che một dốc, hở chỗ ống khói phía sau.
	var wood := OutpostKit.m_timber()
	for sx: float in [-3.3, 3.3]:
		for sz: float in [-1.35, 2.2]:
			var h := 3.5 if sz < 0.0 else 2.75
			k.bt.cyl(wood, o + Vector3(sx, -0.3, sz), o + Vector3(sx, h, sz), 0.12, 0.10, 8)
			k.col_box(o + Vector3(sx, h * 0.5, sz), Vector3(0.22, h, 0.22), 0.0)
	for sz: float in [-1.35, 2.2]:
		k.bt.beam(wood, o + Vector3(-3.6, 3.5 if sz < 0.0 else 2.75, sz), o + Vector3(3.6, 3.5 if sz < 0.0 else 2.75, sz), 0.16, 0.18)
	var sl := atan2(0.75, 3.55)
	for i in 14:
		var x := -3.75 + i * 0.577
		k.bt.box(OutpostKit.m_plank(), Vector3(0.55, 0.05, 4.5), Transform3D(Basis(Vector3.RIGHT, sl), o + Vector3(x, 3.27 + 0.02 * (i % 2), 0.45)), 0.0)
	k.col_box(o + Vector3(0, 3.27, 0.45), Vector3(7.9, 0.3, 4.3), 0.0)
	# Muôi cán dài, thùng mỡ.
	k.barrel(at + Vector2(-2.8, 1.35))
	k.barrel(at + Vector2(2.75, 1.4))
	k.sm.cyl(wood, o + Vector3(2.2, 0.1, 0.95), o + Vector3(1.7, 1.9, 0.62), 0.022, 0.022, 6)


## Khói lò mỡ bay lên từ ống khói.
static func _smoke(isle: BigIsle, k: OutpostKit, at: Vector2) -> void:
	var s := GPUParticles3D.new()
	s.amount = 18
	s.lifetime = 5.0
	s.preprocess = 5.0
	s.visibility_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 16, 18))
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 12.0
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 1.6
	m.gravity = Vector3(0.35, 0.05, 0.15)
	m.scale_min = 0.6
	m.scale_max = 1.1
	m.scale_curve = isle._curve(0.4, 2.6)
	m.color_ramp = isle._ramp([[0.0, Color(0.30, 0.29, 0.28, 0.0)], [0.15, Color(0.33, 0.32, 0.31, 0.34)], [1.0, Color(0.50, 0.50, 0.50, 0.0)]])
	s.process_material = m
	s.draw_pass_1 = isle._particle_quad("pq_in_smoke", 1.6, false)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.visibility_range_end = 700.0
	s.position = k.p3(at, 5.3) + Vector3(0, 0, -2.0)
	k.parent.add_child(s)


## Triền kéo cá: hai hàng đà gỗ và ván chạy từ sân xuống nước, trục tời ở đầu trên. x = tim triền.
static func _slipway(isle: BigIsle, k: OutpostKit, x: float) -> void:
	isle.tag("trien_ca")
	var wood := OutpostKit.m_timber()
	var pts: Array = []
	var z := 5.0
	while z < 70.0:
		var y := k.y_of(Vector2(x, z))
		pts.append(Vector3(x, y, z))
		if k.to_isl.origin.y + y < -1.6:
			break
		z += 2.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		for sx: float in [-1.9, 1.9]:
			k.bt.beam(wood, a + Vector3(sx, 0.02, 0), b + Vector3(sx, 0.02, 0), 0.26, 0.24)
		for j in 5:
			var q := a.lerp(b, (j + 0.5) / 5.0)
			if (i * 5 + j) % 11 == 7:
				continue      # mất vài tấm ván
			k.bt.box(OutpostKit.m_plank(), Vector3(4.3 + 0.12 * ((i + j) % 3), 0.06, 0.34), Transform3D(Basis(Vector3.RIGHT, atan2(a.y - b.y, 2.0)), q + Vector3(0, 0.15, 0)), 0.01)
	# Tời đứng: trụ tròn, bốn tay quay.
	isle.tag("toi")
	var o := k.p3(Vector2(x, 1.6))
	k.bt.box(wood, Vector3(1.9, 0.3, 1.9), Transform3D(Basis(), o + Vector3(0, 0.1, 0)), 0.03)
	TownProps.put(k.bt, TownProps.mat("wood_dark"), TownProps.lathe("in_capstan", [Vector2(0.52, 0.2), Vector2(0.40, 0.42), Vector2(0.34, 0.8), Vector2(0.46, 1.06), Vector2(0.52, 1.1), Vector2(0.52, 1.36), Vector2(0.0, 1.42)], 14), Transform3D(Basis(), o))
	for i in 4:
		var d := Vector3(cos(PI * 0.5 * i + 0.4), 0, sin(PI * 0.5 * i + 0.4))
		k.bt.cyl(wood, o + d * 0.4 + Vector3(0, 1.23, 0), o + d * 1.75 + Vector3(0, 1.23, 0), 0.05, 0.04, 7)
	k.bt.cyl(Settlement.m_rope(), o + Vector3(0, 0.5, 0), o + Vector3(0, 0.85, 0), 0.42, 0.40, 12)
	k.sm.cyl(Settlement.m_rope(), o + Vector3(0.3, 0.62, 0.2), k.p3(Vector2(x + 0.2, 9.0), 0.24), 0.03, 0.03, 6)
	k.col_box(o + Vector3(0, 0.7, 0), Vector3(1.9, 1.5, 1.9), 0.0)
	# Hai xuồng săn gác trên đà cạnh triền.
	for e: Array in [[7.0, 11.5, 0.12], [10.2, 12.4, -0.08]]:
		isle.tag("xuong")
		var bq := _g(k, float(e[0]), float(e[1]))
		var yaw := k.to_isl.basis.get_euler().y + float(e[2])
		var by := isle.th(bq.x, bq.y)
		if by < 0.8:
			continue
		var bn := k.bt
		for s: float in [-1.2, 1.2]:
			bn.box(wood, Vector3(1.6, 0.3, 0.22), Transform3D(Basis(Vector3.UP, float(e[2])), k.p3(Vector2(float(e[0]), float(e[1]) + s), 0.12)), 0.02)
		isle._place(Island.KIT + "boat-row-small.glb", Vector3(bq.x, by + 0.26, bq.y), yaw, 1.7)
		isle._collide_box(Vector3(bq.x, by + 0.6, bq.y), Vector3(1.7, 1.2, 4.6), yaw)


## Bộ xương cá voi nằm trên bãi: sọ dài, sống lưng, sườn cong cao quá đầu người, đốt đuôi vùi dần trong cát.
static func _whale(k: OutpostKit, at: Vector2, s: float) -> void:
	k.isl.tag("xuong_ca_voi")
	var m := _bone()
	var rng := k.rng
	var bs := Basis(Vector3.UP, PI * 0.5 + 0.35)      # nằm dọc theo bờ
	var o := Vector3(at.x, 0, at.y)
	var gy := func(q: Vector3) -> float: return k.y_of(Vector2(q.x, q.z))
	var ax := func(z: float) -> Vector3: return o + bs * (Vector3(0.25 * sin(z * 0.5), 0, z) * s)
	# Sống lưng: cao ở lồng ngực, hạ dần xuống cát ở đuôi.
	for i in 25:
		var z := lerpf(-5.6, 3.0, i / 24.0)
		var q: Vector3 = ax.call(z)
		var up := lerpf(0.05, 1.22, smoothstep(-5.0, -0.6, z)) * s
		q.y = float(gy.call(q)) + up
		var sz := lerpf(0.10, 0.25, smoothstep(-5.6, -1.0, z)) * s
		var tb := bs * Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08))
		k.bt.cyl(m, q - tb.z * sz * 0.55, q + tb.z * sz * 0.55, sz * 0.62, sz * 0.62, 10)
		k.bt.box(m, Vector3(sz * 0.22, sz * 1.5, sz * 0.5), Transform3D(tb * Basis(Vector3.RIGHT, -0.3), q + tb.y * sz * 1.1), 0.02)
		if z > -4.0:
			k.bt.box(m, Vector3(sz * 3.2, sz * 0.18, sz * 0.5), Transform3D(tb, q), 0.02)
	for i in 9:
		var z := -1.6 + i * 0.52
		var c: Vector3 = ax.call(z)
		var g0 := float(gy.call(c))
		var big := sin(PI * (i + 1.7) / 11.5)
		for sd: float in [-1.0, 1.0]:
			if (i == 3 and sd > 0.0) or (i == 7 and sd < 0.0):
				continue      # hai sườn đã gãy
			var pts: Array = []
			for j in 10:
				var t := j / 9.0
				var w := sin(t * PI * 0.90) * 1.02 * big + 0.08
				pts.append(Vector3(c.x, g0, c.z) + bs * (Vector3(sd * w, lerpf(1.28, -0.12, pow(t, 1.2)) + 0.16 * sin(t * PI), -0.25 * t) * s))
			_curve(k.bt, m, pts, 0.052 * s, 0.030 * s, 8, 0.6)
	# Sọ: hộp sọ phình, mõm nhọn dài, hai xương hàm dưới toè.
	var h: Vector3 = ax.call(3.9)
	h.y = float(gy.call(h)) + 0.42 * s
	TownProps.put(k.bt, m, TownProps.lathe("in_skull", [Vector2(0.0, -0.75), Vector2(0.42, -0.62), Vector2(0.66, -0.2), Vector2(0.62, 0.2), Vector2(0.42, 0.7), Vector2(0.26, 1.5), Vector2(0.15, 2.5), Vector2(0.0, 2.9)], 14),
		Transform3D(bs * Basis(Vector3.RIGHT, PI * 0.5 + 0.10) * Basis.from_scale(Vector3(s, s, s * 0.62)), h))
	for sd: float in [-1.0, 1.0]:
		var pts: Array = []
		for j in 10:
			var t := j / 9.0
			var q := h + bs * (Vector3(sd * (0.62 + 0.34 * sin(t * PI * 0.9) - 0.42 * t), 0.0, -0.2 + 3.3 * t) * s)
			q.y = float(gy.call(q)) + 0.07 * s
			pts.append(q)
		_curve(k.bt, m, pts, 0.10 * s, 0.05 * s, 8, 0.75)
		k.bt.cyl(TownProps.mat("hole"), h + bs * (Vector3(sd * 0.52, 0.10, -0.05) * s), h + bs * (Vector3(sd * 0.66, 0.10, -0.05) * s), 0.12 * s, 0.10 * s, 9)
	# Va chạm: lồng ngực, sọ, đuôi.
	var yaw := bs.get_euler().y
	for e: Array in [[0.55, 2.0, 1.5, 4.6], [4.6, 1.5, 0.9, 3.4], [-3.4, 0.6, 0.7, 4.2]]:
		var q: Vector3 = ax.call(float(e[0]))
		q.y = float(gy.call(q)) + float(e[2]) * s * 0.5
		k.col_box(q, Vector3(float(e[1]), float(e[2]), float(e[3])) * s, yaw)


static func _flense_table(k: OutpostKit, at: Vector2) -> void:
	k.isl.tag("ban_xe")
	var o := k.p3(at)
	for i in 4:
		k.bt.box(OutpostKit.m_plank(), Vector3(3.0, 0.09, 0.32), Transform3D(Basis(), o + Vector3(0, 0.92, -0.51 + i * 0.34)), 0.01)
	for sx: float in [-1.25, 1.25]:
		for sz: float in [-0.5, 0.5]:
			k.bt.box(OutpostKit.m_timber(), Vector3(0.15, 1.0, 0.15), Transform3D(Basis(), o + Vector3(sx, 0.4, sz)), 0.02)
	var fat := GeoKit.flat("in_blubber", Color(0.72, 0.60, 0.50), 0.4)
	for i in 5:
		k.sm.box(fat, Vector3(0.34, 0.16, 0.5), Transform3D(Basis(Vector3.UP, 0.3 * i), o + Vector3(-1.0 + i * 0.42, 1.04, 0.1 * (i % 3) - 0.1)), 0.05)
	k.sm.box(Settlement.m_iron(), Vector3(0.10, 0.02, 0.6), Transform3D(Basis(Vector3.UP, 1.1), o + Vector3(1.1, 0.98, 0.0)), 0.0)
	k.col_box(o + Vector3(0, 0.5, 0), Vector3(3.0, 1.0, 1.4), 0.0)


## Giá dựng lao móc.
static func _harpoons(k: OutpostKit, at: Vector2) -> void:
	k.isl.tag("gia_lao")
	var o := k.p3(at)
	var wood := OutpostKit.m_timber()
	for sx: float in [-1.1, 1.1]:
		k.bt.box(wood, Vector3(0.14, 1.9, 0.14), Transform3D(Basis(), o + Vector3(sx, 0.8, 0)), 0.02)
	for y: float in [0.6, 1.55]:
		k.bt.beam(wood, o + Vector3(-1.2, y, 0), o + Vector3(1.2, y, 0), 0.09, 0.09)
	for i in 6:
		var a := o + Vector3(-0.85 + i * 0.34, 0.0, 0.42)
		var b := o + Vector3(-0.85 + i * 0.34, 2.5, -0.16)
		k.bt.cyl(OutpostKit.m_cut(), a, b, 0.022, 0.020, 6)
		k.bt.cyl(Settlement.m_iron(), b, b + (b - a).normalized() * 0.5, 0.013, 0.010, 5)
		k.sm.box(Settlement.m_iron(), Vector3(0.10, 0.16, 0.015), Transform3D(Basis(Vector3.RIGHT, -0.23), b + (b - a).normalized() * 0.52), 0.0)
	k.col_box(o + Vector3(0, 1.0, 0.1), Vector3(2.4, 2.1, 0.7), 0.0)


# ---------- Cối xay gió ----------

static func _mill(isle: BigIsle, p: Dictionary) -> void:
	var k := _kit(isle, p)
	var out := {"people": [], "items": []}
	IsleSites.windmill(k, out, isle.seed_i + 5)
	_people(isle, k, out)
	k.flush("Coi")


# ---------- Nhà truyền giáo ----------

static func _mission(isle: BigIsle, p: Dictionary) -> Array:
	var c: Vector2 = p["pos"]
	var f: Vector2 = p["dir"]
	var s := Vector2(-f.y, f.x)
	var P := func(a: float, b: float) -> Vector2: return c + f * a + s * b
	var yaw := atan2(f.x, f.y)
	var b := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	var sm := GeoKit.Batch.new(b.origin)
	var rng := RandomNumberGenerator.new()
	rng.seed = isle.seed_i + 71
	return [
		func() -> void:
			EuroProps.mission(isle, b, P.call(-9.0, 0.0), f, 8.0),
		func() -> void:
			EuroProps.mission_gate(isle, b, P.call(19.0, 0.0), f, 9.0)
			TownProps.paving(b, isle, P.call(5.0, 0.0), yaw, 15.0, 17.0, 3.0)
			EuroProps.patio_basin(isle, b, P.call(6.0, 0.0), yaw),
		func() -> void:
			# Tường sân thấp quét vôi nối từ cổng vòng ra sau, chừa lối ở hai hông.
			var w := EuroProps.mat("whitewash")
			for sx: float in [-1.0, 1.0]:
				TownProps.low_wall(isle, b, P.call(18.6, 14.2 * sx), P.call(7.0, 14.2 * sx), 1.5, w, true)
				TownProps.low_wall(isle, b, P.call(3.0, 14.2 * sx), P.call(-18.0, 14.2 * sx), 1.5, w, true)
				for e: Array in [[12.0, 6.5], [1.0, 6.8]]:
					EuroProps.orange_tub(isle, b, sm, P.call(float(e[0]), float(e[1]) * sx), rng)
			EuroProps.oak(isle, b, P.call(10.5, -10.0), 0.95, rng)
			EuroProps.covered_well(isle, b, sm, P.call(9.0, 10.3), yaw),
		func() -> void:
			var sb := Settlement.new()
			sb.isl = isle
			sb.rng.seed = isle.seed_i + 72
			for q: Vector2 in [P.call(15.5, 4.5), P.call(-1.0, -9.8)]:
				sb.lamp(b, isle.free_spot(q, 0.3))
			# Vườn rau sau nhà: luống đất thấp.
			for i in 4:
				var q: Vector2 = P.call(-20.5, -7.5 + i * 5.0)
				isle.tag("luong_rau")
				b.box(TownProps.mat("earth"), Vector3(3.4, 0.28, 2.2), Transform3D(Basis(Vector3.UP, yaw), isle._lp(q, 0.02)), 0.12)
			_avenue(isle, P.call(24.0, 0.0), f, 7)
			b.flush(isle, "TruyenGiao", 1200.0, true)
			sm.flush(isle, "TruyenGiaoNho", 260.0, false)
			isle._folk(str(p["id"]), [P.call(1.5, 3.6), P.call(12.5, -4.0)]),
	]


## Hai hàng bách dọc lối vào.
static func _avenue(isle: BigIsle, at: Vector2, dir: Vector2, n: int) -> void:
	var sd := dir.orthogonal()
	var sp := 15
	if not isle._plants.has(sp):
		isle._plants[sp] = []
	for i in n:
		for s: float in [-1.0, 1.0]:
			var q := at + dir * (3.0 + i * 7.5) + sd * (5.4 * s)
			var h := isle.th(q.x, q.y)
			if h < 3.0 or not isle.is_free(q, 1.2) or q.distance_to(isle.town_center) < Island.TOWN_R + 30.0 or isle.trails.any(func(t: Array) -> bool: return Island._seg_dist(q, t[0], t[1]) < 2.6):
				continue
			var k := isle._rng.randf_range(4.2, 5.4)
			VegLod.put(isle._plants[sp], sp, Vector3(q.x, h - 0.1, q.y), isle._rng.randf() * TAU, k, 0.0, 0.1)
			isle.tag("cay_bach")
			isle._collide_cyl(Vector3(q.x, h, q.y), VegLod.trunk_r(sp, k), 5.0)


# ---------- Trang trại nho ----------

static func _winery(isle: BigIsle, p: Dictionary) -> Array:
	var c: Vector2 = p["pos"]
	var f: Vector2 = p["dir"]
	var s := Vector2(-f.y, f.x)
	var P := func(a: float, b: float) -> Vector2: return c + f * a + s * b
	var yaw := atan2(f.x, f.y)
	var b := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	var sm := GeoKit.Batch.new(b.origin)
	var rng := RandomNumberGenerator.new()
	rng.seed = isle.seed_i + 81
	var k := _kit(isle, p)
	var out: Array = [
		func() -> void:
			isle.tag("trang_trai")
			if isle._house(P.call(-15.0, -7.0), yaw, 8, 10, 2, true, 71):
				isle.houses_built += 1,
		func() -> void:
			if isle._house(P.call(3.0, 20.5), atan2(-s.x, -s.y), 6, 8, 1, true, 72):      # đối diện hầm rượu, cửa quay vào sân
				isle.houses_built += 1,
		func() -> void:
			_cellar(k, Vector2(19.0, -2.0)),
		func() -> void:
			_press_shed(isle, b, sm, P.call(-14.5, 10.5), f, rng)
			for i in 4:
				EuroProps.grape_vat(isle, b, sm, P.call(6.0 + 3.1 * (i % 2), -10.0 - 3.1 * (i / 2)), rng)
			EuroProps.covered_well(isle, b, sm, P.call(-2.0, -1.0), yaw),
		func() -> void:
			var sb := Settlement.new()
			sb.isl = isle
			sb.rng.seed = isle.seed_i + 82
			k.cart(Vector2(4.5, 15.5), 0.9)
			for q: Vector2 in [Vector2(11.6, 6.6), Vector2(12.6, 7.4), Vector2(11.4, 7.9)]:
				k.barrel(q, 1.0)
			TownProps.woodpile(isle, b, P.call(-20.8, -7.0), yaw + PI * 0.5, 3.2, 0.9, 5, rng)
			for q: Vector2 in [P.call(9.0, 3.0), P.call(-8.5, -13.0)]:
				sb.lamp(b, isle.free_spot(q, 0.3))
			EuroProps.oak(isle, b, P.call(14.0, -19.0), 0.8, rng)
			k.flush("Trai")
			b.flush(isle, "TrangTrai", 1100.0, true)
			sm.flush(isle, "TrangTraiNho", 260.0, false)
			isle._folk(str(p["id"]), [P.call(-7.0, -6.0), P.call(7.5, 14.0), P.call(20.0, -9.0)]),
	]
	for fd: Array in isle.fields:
		# Mỗi thửa hai bước (nửa số luống một bước).
		for half in 2:
			out.append(_vines.bind(isle, fd, half))
	return out


## Nửa số luống của một thửa nho: luống thẳng, cách nhau 2,4 m, bám mặt đất; chừa lối mòn. Cùng thân, tán, lá, va chạm với
## TownProps.vine_rows (Làng Đồi Nho), chỉ khác là thẳng hàng.
static func _vines(isle: BigIsle, fd: Array, half: int) -> void:
	isle.tag("ruong_nho")
	var c: Vector2 = fd[0]
	var u: Vector2 = fd[1]
	var v := u.orthogonal()
	var L := float(fd[2])
	var rows := int(float(fd[3]) / 2.4)
	var prof: Array = [Vector2(-0.14, 0.48), Vector2(-0.34, 0.74), Vector2(-0.32, 1.1), Vector2(-0.1, 1.36), Vector2(0.1, 1.36), Vector2(0.32, 1.1), Vector2(0.34, 0.74), Vector2(0.14, 0.48)]
	var g := TownProps.Geo.new()
	var stem := TownProps.Geo.new()
	var leaves: Array[Transform3D] = []
	var near: Array = isle.trails.filter(func(t: Array) -> bool: return Island._seg_dist(c, t[0], t[1]) < L)
	var n := int(L / 3.0)
	for i in range(half * (rows / 2), rows / 2 if half == 0 else rows):
		var off := (i - (rows - 1) * 0.5) * 2.4
		for j in n:
			if j == n / 2:
				continue      # lối ngang giữa thửa
			var a := c + v * off + u * (-L * 0.5 + j * 3.0)
			var b := a + u * 3.0
			var m := (a + b) * 0.5
			if isle.th(m.x, m.y) < 2.6 or near.any(func(t: Array) -> bool: return Island._seg_dist(m, t[0], t[1]) < float(t[2]) + 2.2) or not isle.is_free(m, 1.6):
				continue
			var A := Vector3(a.x, isle.th(a.x, a.y) - 0.04, a.y)
			var B := Vector3(b.x, isle.th(b.x, b.y) - 0.04, b.y)
			TownProps._vine_tube(isle, g, prof, A, B)
			for il in 3:
				leaves.append(Transform3D(Basis(Vector3.UP, atan2(u.x, u.y) + (PI if (il + j + i) % 2 == 0 else 0.0)).scaled(Vector3.ONE * (0.92 + 0.05 * ((il * 3 + j + i) % 5))), A.lerp(B, (il + 0.5) / 3.0)))
			for e: float in [0.25, 0.75]:
				var q := A.lerp(B, e)
				stem.tube(q - Vector3(0, 0.1, 0), q + Vector3(u.x * 0.1, 0.64, u.y * 0.1), 0.05, 0.034, 4)
			stem.tube(A - Vector3(0, 0.1, 0), A + Vector3(0, 1.62, 0), 0.04, 0.035, 4)
			var shp := BoxShape3D.new()
			shp.size = Vector3(0.7, 1.3, A.distance_to(B))
			isle._shapes.append(shp)
			PhysicsServer3D.body_add_shape(isle._prop_body_rid(), shp.get_rid(), Transform3D(GeoKit.beam_xf(A, B).basis, (A + B) * 0.5 + Vector3(0, 0.65, 0)))
	if g.empty():
		return
	var tb := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	TownProps.put(tb, TownProps.mat("vine"), g.arr(), Transform3D.IDENTITY)
	TownProps.put(tb, TownProps.mat("wood_old"), stem.arr(), Transform3D.IDENTITY)
	tb.flush(isle, "RuongNho", 1200.0, false)
	EuroProps.vine_leaves(isle, leaves)


## Hầm rượu nửa chìm: vòm đá dài, đất cỏ phủ nóc, cửa mở, trong có hai dãy thùng nằm và đèn. `at` = giữa miệng hầm, hầm ăn về -Z.
static func _cellar(k: OutpostKit, at: Vector2) -> void:
	k.isl.tag("ham_ruou")
	var st := Settlement.m_stone()
	const W := 5.2
	const L := 11.0
	const SPRING := 1.5
	var o := k.p3(at, 0.05)
	var top := SPRING + W * 0.5 + 0.45
	# Vòm và hai tường, lưng.
	var g := TownProps.Geo.new()
	EuroProps.arch_wall(g, -W * 0.5, W * 0.5, SPRING, top, -L, 0.0, 14)
	TownProps.put(k.bt, st, g.arr(), Transform3D(Basis(), o))
	for sx: float in [-1.0, 1.0]:
		k.bt.box(st, Vector3(0.7, top + 0.8, L), Transform3D(Basis(), o + Vector3(sx * (W * 0.5 + 0.35), (top - 0.8) * 0.5, -L * 0.5)), 0.03)
		k.col_box(o + Vector3(sx * (W * 0.5 + 0.35), top * 0.5, -L * 0.5), Vector3(0.7, top + 0.8, L), 0.0)
	k.bt.box(st, Vector3(W + 1.4, top + 0.8, 0.6), Transform3D(Basis(), o + Vector3(0, (top - 0.8) * 0.5, -L - 0.3)), 0.03)
	k.col_box(o + Vector3(0, top * 0.5, -L - 0.3), Vector3(W + 1.4, top + 0.8, 0.6), 0.0)
	k.bt.box(TownProps.mat("paving"), Vector3(W, 0.24, L + 1.4), Transform3D(Basis(), o + Vector3(0, -0.09, -L * 0.5 + 0.7)), 0.02)
	k.col_box(o + Vector3(0, SPRING + W * 0.5 + 0.25, -L * 0.5), Vector3(W, 0.4, L), 0.0)
	# Mặt tiền: tường đá thu cửa còn 2 m, đá khoá vòm.
	var fg := TownProps.Geo.new()
	EuroProps.arch_wall(fg, -1.05, 1.05, 1.55, top, -0.05, 0.45, 12)
	TownProps.put(k.bt, st, fg.arr(), Transform3D(Basis(), o))
	for sx: float in [-1.0, 1.0]:
		k.bt.box(st, Vector3(2.4, top + 0.5, 0.5), Transform3D(Basis(), o + Vector3(sx * 2.25, (top - 0.5) * 0.5, 0.2)), 0.03)
		k.col_box(o + Vector3(sx * 2.25, top * 0.5, 0.2), Vector3(2.4, top + 0.4, 0.5), 0.0)
		# Cánh cửa mở áp vào tường.
		k.bt.box(TownProps.mat("wood_old"), Vector3(1.0, 2.2, 0.08), Transform3D(Basis(Vector3.UP, sx * 0.16), o + Vector3(sx * 1.62, 1.15, 0.56)), 0.01)
		for y: float in [0.6, 1.8]:
			k.bt.box(Settlement.m_iron(), Vector3(0.92, 0.07, 0.03), Transform3D(Basis(Vector3.UP, sx * 0.16), o + Vector3(sx * 1.62, y, 0.62)), 0.0)
	k.bt.box(EuroProps.mat("sandstone"), Vector3(W + 1.9, 0.24, 0.8), Transform3D(Basis(), o + Vector3(0, top + 0.1, 0.18)), 0.04)
	# Đất đắp hai bên và nóc phủ cỏ khô: gò tròn, thoải dần, hai đầu xẹp xuống lộ tường đá.
	var sod := GeoKit.mat("dirt", Color(0.52, 0.56, 0.30))
	var hw := W * 0.5 + 0.7
	var nz := FastNoiseLite.new()
	nz.seed = 88
	nz.frequency = 0.45
	var soil := func(x: float, z: float) -> float:
		var e := minf(-0.1 - z, z + L + 0.6)          # cách đầu gò gần hơn
		var ax := absf(x)
		if ax <= hw + 0.001:
			return top + 0.03 + 0.38 * (1.0 - ax * ax / (hw * hw)) * smoothstep(0.0, 1.5, e)
		var full := lerpf(-0.25, top + 0.03, smoothstep(0.0, 3.2, e))      # hai đầu chìm xuống đất, không để hở mép
		var u := clampf((ax - hw) / (1.6 + 2.9 * sqrt(clampf(e / 3.0, 0.0, 1.0))), 0.0, 1.0)
		return full * (1.0 - smoothstep(-0.12, 1.0, u)) / (1.0 - smoothstep(-0.12, 1.0, 0.0)) - 0.35 * u + nz.get_noise_2d(x * 2.0, z * 2.0) * 0.3 * sin(u * PI)
	var pr := TownProps.Geo.new()
	for e: Array in [[-hw - 4.5, -hw - 0.002, 10], [-hw, hw, 6], [hw + 0.002, hw + 4.5, 10]]:
		var n: int = e[2]
		const M := 18
		var v := func(i: int, j: int) -> Vector3:
			var x := lerpf(e[0], e[1], float(i) / n)
			var z := lerpf(-0.1, -L - 0.6, float(j) / M)
			return Vector3(x, soil.call(x, z), z)
		var nr := func(i: int, j: int) -> Vector3:
			var q: Vector3 = v.call(i, j)
			var lo := clampf(q.x - 0.2, e[0], e[1])
			var hi := clampf(q.x + 0.2, e[0], e[1])
			var zl := clampf(q.z - 0.2, -L - 0.6, -0.1)
			var zh := clampf(q.z + 0.2, -L - 0.6, -0.1)
			return Vector3(-(float(soil.call(hi, q.z)) - float(soil.call(lo, q.z))) / (hi - lo), 1.0, -(float(soil.call(q.x, zh)) - float(soil.call(q.x, zl))) / (zh - zl)).normalized()
		for i in n:
			for j in M:
				var a: Vector3 = v.call(i, j)
				var b: Vector3 = v.call(i + 1, j)
				var c: Vector3 = v.call(i + 1, j + 1)
				var d: Vector3 = v.call(i, j + 1)
				pr.quad(o + a, o + b, o + c, o + d, nr.call(i, j), nr.call(i + 1, j), nr.call(i + 1, j + 1), nr.call(i, j + 1),
					Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(d.x, d.z))
	TownProps.put(k.bt, sod, pr.arr(), Transform3D())
	for sx: float in [-1.0, 1.0]:
		k.col_box(o + Vector3(sx * (W * 0.5 + 1.7), top * 0.30, -L * 0.5 - 0.3), Vector3(2.2, top * 0.75, L - 1.0), 0.0)
	for i in 90:
		var x := k.rng.randf_range(-hw - 3.2, hw + 3.2)
		var z := k.rng.randf_range(-L, -0.6)
		var q := o + Vector3(x, float(soil.call(x, z)) - 0.03, z)
		for j in 5:
			var a := k.rng.randf() * TAU
			k.sm.cyl(GeoKit.flat("in_sod", Color(0.42, 0.43, 0.19), 1.0, 0.0, 0.0, true), q, q + Vector3(cos(a) * 0.14, k.rng.randf_range(0.2, 0.4), sin(a) * 0.14), 0.014, 0.002, 4, false)
	# Hai dãy thùng nằm hai tầng, đèn treo, bàn nếm.
	k.isl.tag("thung_ruou")
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			var z := -1.9 - i * 1.5
			for lv in (2 if i % 3 != 1 else 1):
				k.barrel_shape(k.bt, o + Vector3(sx * 2.42, 0.60 + lv * 0.77, z), 1.05, Basis(Vector3.BACK, sx * PI * 0.5))
		k.bt.box(OutpostKit.m_timber(), Vector3(0.14, 0.2, 9.4), Transform3D(Basis(), o + Vector3(sx * 1.55, 0.12, -5.7)), 0.02)
		k.col_box(o + Vector3(sx * 2.0, 0.8, -5.7), Vector3(1.2, 1.6, 9.2), 0.0)
	for z: float in [-3.0, -8.2]:
		k.sm.cyl(Settlement.m_iron(), o + Vector3(0, SPRING + W * 0.5, z), o + Vector3(0, 3.0, z), 0.012, 0.012, 5)
		k.lantern(o + Vector3(0, 2.65, z))


## Nhà ép nho: mái ngói trên cột gỗ, máy ép, thùng.
static func _press_shed(isle: BigIsle, b: GeoKit.Batch, sm: GeoKit.Batch, at: Vector2, face: Vector2, rng: RandomNumberGenerator) -> void:
	isle.tag("nha_ep")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	const W := 7.0
	const D := 6.0
	var y := TownProps.ground_max(isle, at, yaw, W, D)
	var o := Vector3(at.x, y, at.y)
	var wood := TownProps.mat("wood_dark")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 0.0, 1.0]:
			TownProps.column(isle, b, o + bs * Vector3(sx * W * 0.5, 0, sz * D * 0.5), 2.9, 0.15, wood)
		b.box(wood, Vector3(0.22, 0.24, D + 0.6), Transform3D(bs, o + bs * Vector3(sx * W * 0.5, 2.9, 0)), 0.02)
	for sz: float in [-1.0, 0.0, 1.0]:
		b.box(wood, Vector3(W + 0.4, 0.22, 0.2), Transform3D(bs, o + bs * Vector3(0, 2.9, sz * D * 0.5)), 0.02)
	TownProps.paving(b, isle, at, yaw, W + 0.8, D + 0.8, 2.6)
	TownProps.gable_roof(isle, b, TownProps.mat("roof_tile"), o + Vector3(0, 2.85, 0), yaw, W + 1.6, D + 1.4, 1.9, 0.2)
	EuroProps.wine_press(isle, b, at + face.orthogonal() * 1.7, yaw)
	EuroProps.grape_vat(isle, b, sm, at - face.orthogonal() * 1.8 + face * 0.9, rng)
	for i in 3:
		var q := at - face.orthogonal() * (0.7 + i * 0.95) - face * 2.1
		isle._add_prop("barrel", isle._lp(q), rng.randf() * TAU, 1.0, 0.45, 1.0)
