class_name Manor
extends RefCounted
## Dinh thự nhà giàu ở rìa thị trấn cảng (AQ1): chọn chỗ đất rộng ngoài phố TRƯỚC khi dựng địa hình (san nền, chừa chỗ),
## dựng nhà 18 x 14 m hai tầng (vỏ: manor_skin.gd, tường và phòng: house_shell.gd, house_rooms.gd) với sân, tường rào, cổng, đèn.
## Lính canh sân: manor_watch.gd. Trộm trong nhà: burglary.gd.
## Khung sân: gốc = tâm nhà, +Z ra cổng. Thông tin để lại ở meta "manor" của đảo.

const W := 18
const D := 14
const FLOORS := 2
const YX := 14.5              # nửa rộng sân
const YZ0 := -11.5            # mép sau sân
const YZ1 := 17.5             # mép trước (tường có cổng)
const MID := 3.0              # tâm sân theo z
const R := 21.0               # bán kính trùm cả sân
const LIFT := 0.22            # nền nhà cao hơn mặt sân
const GATE := 1.7             # nửa rộng cổng
const BACK_Z := -8.6          # cổng phụ ở tường +X, ngang cửa sau
const WALL_H := 2.1
const SMALL := ["binh_minh", "san_ho", "ca_voi", "gio_bac", "hoang_hon", "thach_ban", "ganh_hen", "ngoc_bich", "lam_hai", "kim_sa", "vong_hai",
	"chu_sa", "vanh_ngoc",       # hai đảo lớn (big_isle.gd): thêm ở AR3
	"vach_gio", "vuon_nho",       # AS1
	"sao_mai", "canh_buom", "nang_vang", "da_trang", "chan_may"]       # AT4.6


static func wants(isl: Island) -> bool:
	return isl.has_port and str(isl.def.get("id", "")) in SMALL


## Chọn chỗ: vành ngoài thị trấn, đất trống, ít dốc, không dính đường, trại, tháp. Gọi sau mọi phần plan khác.
static func plan(isl: Island) -> void:
	if not wants(isl):
		return
	var tc := isl.town_center
	var best := Vector2.INF
	var bs := 1e9
	var by := 0.0
	for k in (26 if isl is BigIsle else 14):       # dãy phố dọc bến của đảo lớn dài hơn nhiều
		var d := 62.0 + k * 9.0
		if d * 0.22 >= bs:
			break                    # xa hơn nữa thì điểm chỉ kém đi
		var n := int(TAU * d / 9.0)
		for i in n:
			var c := tc + Vector2.from_angle(TAU * i / n) * d
			var y := isl.height_local(c.x, c.y)
			if y < 2.4 or y > 22.0 or isl._is_blocked(c, R + 1.0) or not isl.manor_ok(c, R):
				continue
			var ok := true
			for rd: Array in isl._roads:
				if Island._seg_dist(c, rd[0], rd[1]) < R + (float(rd[2]) if rd.size() > 2 else 4.0):
					ok = false
			for f: Array in isl._flats:       # hai chỗ san nền không chồng nhau
				if c.distance_to(f[0]) < float(f[1]) * 0.9 + R:
					ok = false
			if ok and isl._main and Island.mainland != null and _on_way(isl, c):
				ok = false
			if not ok:
				continue
			var lo := y
			var hi := y
			for j in 12:
				var a := TAU * j / 12.0
				for r: float in [R * 0.6, R + 1.0, R + 9.0]:
					var q := c + Vector2.from_angle(a) * r
					var h := isl.height_local(q.x, q.y)
					lo = minf(lo, h)
					hi = maxf(hi, h)
			if lo < 1.5 or hi - lo > 9.0:
				continue
			var s := d * 0.22 + (hi - lo) * 4.0
			if s < bs:
				bs = s
				best = c
				by = (lo + hi) * 0.5
	if best == Vector2.INF:
		print("DINH THU: %s không có chỗ" % isl.name)  # no-tr
		return
	by = maxf(by, 2.6)
	isl._blocked.append([best, R + 1.0])
	isl.manor_ground(best, R, by)
	var f2 := (tc - best).normalized()
	isl.set_meta("manor", {"c": best, "y": by, "yaw": atan2(f2.x, f2.y)})


## Đường cái trên lục địa có chạy qua sân không.
static func _on_way(isl: Island, c: Vector2) -> bool:
	for j in 9:
		var q := c + (Vector2.ZERO if j == 8 else Vector2.from_angle(TAU * j / 8.0) * R)
		if Island.mainland.road_at(isl.position.x + q.x, isl.position.z + q.y).x < 7.0:
			return true
	return false


## Điểm trong khung sân ra toạ độ đảo (XZ).
static func to_isl(m: Dictionary, x: float, z: float) -> Vector2:
	var fz := Vector2(sin(m["yaw"]), cos(m["yaw"]))
	var fx := Vector2(fz.y, -fz.x)
	return (m["c"] as Vector2) + fx * x + fz * (z - MID)


static func build(isl: Island) -> void:
	Island.run_steps(steps(isl))


## Các bước dựng (đảo lớn dựng dần: mỗi khung một bước). Bước đầu xét chỗ, trả về các bước sau.
static func steps(isl: Island) -> Array:
	return [_check.bind(isl)]


static func _check(isl: Island) -> Variant:
	if not isl.has_meta("manor"):
		return null
	var m: Dictionary = isl.get_meta("manor")
	# Đồ của phố đã dựng trước (nhà, giếng, sạp) mà lấn vào sân thì thôi, không dựng dinh thự.
	for o: Array in isl._occ:
		var l := _local(m, o[0])
		var r := Vector2(o[2], o[3]).length()
		if absf(l.x) < YX + r and l.y > YZ0 - r and l.y < YZ1 + r:
			print("DINH THU: %s vướng đồ có sẵn" % isl.name)  # no-tr
			isl.remove_meta("manor")
			return null
	return [_shell.bind(isl, HouseSkin.GAN), _shell.bind(isl, HouseSkin.PHO), _home.bind(isl), _yard.bind(isl, m, float(m["y"]))]


static func _at(m: Dictionary) -> Vector3:
	var h2 := to_isl(m, 0, 0)
	return Vector3(h2.x, float(m["y"]) + LIFT, h2.y)


static func _variant(isl: Island) -> int:
	return HouseShell.MANOR + absi(hash(isl.name)) % 4


## Vỏ nhà ở một mức chi tiết (gần / phố).
static func _shell(isl: Island, lod: int) -> void:
	var m: Dictionary = isl.get_meta("manor")
	isl.tag("house")
	var n_end: float = [34.0, 48.0, 64.0][clampi(Settings.quality, 0, 2)]
	var mi := MeshInstance3D.new()
	mi.name = "DinhThu" + str(lod)
	mi.mesh = ManorSkin.mesh(W, D, FLOORS, _variant(isl), HouseSkin.row_of(isl.def), lod)
	mi.position = _at(m)
	mi.rotation.y = m["yaw"]
	mi.visibility_range_begin = 0.0 if lod == HouseSkin.GAN else n_end
	mi.visibility_range_end = n_end if lod == HouseSkin.GAN else isl.house_view * 1.4
	isl.add_child(mi)


static func _home(isl: Island) -> void:
	var m: Dictionary = isl.get_meta("manor")
	var yaw: float = m["yaw"]
	var at := _at(m)
	isl.tag("house")
	var top := FLOORS * HouseShell.MANOR_STOREY
	isl._collide_box(at + Vector3(0, (top - 1.6) * 0.5, 0), Vector3(W + 0.3, top + 1.5, D + 0.3), yaw)
	if isl._bare_homes.is_empty():
		isl._flush_bare_homes.call_deferred()
	var h: Dictionary = isl._note_home(at, yaw, W, D, FLOORS, false, _variant(isl), false)
	isl._bare_homes.append(h)
	isl._home_steps(h)
	m["home"] = h["id"]
	_solids(isl, Transform3D(Basis(Vector3.UP, yaw), at), top)
	isl.built_spots.append([m["c"], R])


static func _local(m: Dictionary, p: Vector2) -> Vector2:
	var fz := Vector2(sin(m["yaw"]), cos(m["yaw"]))
	var d := p - (m["c"] as Vector2)
	return Vector2(d.dot(Vector2(fz.y, -fz.x)), d.dot(fz) + MID)


## Va chạm của mái hông, tiền sảnh.
static func _solids(isl: Island, X: Transform3D, top: float) -> void:
	var hw := W * 0.5 + ManorSkin.OVER
	var hd := D * 0.5 + ManorSkin.OVER
	var yr := top + ManorSkin.rise(D)
	var roof := ConvexPolygonShape3D.new()
	roof.points = PackedVector3Array([Vector3(-hw, top - 0.15, hd), Vector3(hw, top - 0.15, hd), Vector3(hw, top - 0.15, -hd), Vector3(-hw, top - 0.15, -hd),
		Vector3(-hw + hd, yr, 0), Vector3(hw - hd, yr, 0)])
	isl._add_shape(roof, X)
	var px := ManorSkin.PORCH_X
	var z0 := D * 0.5
	var z1 := z0 + ManorSkin.PORCH_Z
	var slab := ConvexPolygonShape3D.new()
	slab.points = PackedVector3Array([Vector3(-px, 0, z0), Vector3(px, 0, z0), Vector3(px, 0, z1), Vector3(-px, 0, z1),
		Vector3(-px - 0.9, -0.5, z0), Vector3(px + 0.9, -0.5, z0), Vector3(px + 0.9, -0.5, z1 + 0.9), Vector3(-px - 0.9, -0.5, z1 + 0.9)])
	isl._add_shape(slab, X)
	var yaw := X.basis.get_euler().y
	for x: float in ManorSkin.COLS:
		isl._collide_box(X * Vector3(x, 1.6, z1 - 0.36), Vector3(0.5, 3.2, 0.5), yaw)
	isl._collide_box(X * Vector3(0, HouseShell.MANOR_STOREY - 0.14, z0 + ManorSkin.PORCH_Z * 0.5), Vector3(px * 2.0 + 0.3, 0.42, ManorSkin.PORCH_Z), yaw)


## Sân: tường rào đá có mũ, cổng sắt hai cánh mở, cổng phụ, lối đá, hàng rào cây, đèn.
static func _yard(isl: Island, m: Dictionary, y: float) -> void:
	var c2 := to_isl(m, 0, 0)
	var X := Transform3D(Basis(Vector3.UP, m["yaw"]), Vector3(c2.x, y, c2.y))
	var yaw: float = m["yaw"]
	var b := GeoKit.Batch.new(X.origin)
	var stone := HouseSkin.mat("da")
	var cap := HouseSkin.mat("da_deo")
	var iron := Settlement.m_iron()
	var wall := func(p: Vector2, q: Vector2) -> void:
		var L := p.distance_to(q)
		var along := absf(q.x - p.x) > absf(q.y - p.y)
		var mid := (p + q) * 0.5
		var n := maxi(1, int(ceil(L / 4.0)))
		for i in n:           # từng khúc 4 m, chân ăn theo mặt đất ở mép nền san
			var e := p.lerp(q, (i + 0.5) / n)
			var g2 := to_isl(m, e.x, e.y)
			var dip := clampf(isl.height_local(g2.x, g2.y) - y, -1.2, 0.0)
			var hh := WALL_H - dip + 0.5
			b.box(stone, Vector3(L / n + 0.01, hh, 0.42) if along else Vector3(0.42, hh, L / n + 0.01), X * Transform3D(Basis(), Vector3(e.x, WALL_H - hh * 0.5, e.y)), 0.0)
			b.box(cap, Vector3(L / n - 0.012, 0.13, 0.58) if along else Vector3(0.58, 0.13, L / n - 0.012), X * Transform3D(Basis(), Vector3(e.x, WALL_H + 0.05, e.y)), 0.03)
		isl._collide_box(X * Vector3(mid.x, WALL_H * 0.5 - 0.3, mid.y), Vector3(L, WALL_H + 0.8, 0.44) if along else Vector3(0.44, WALL_H + 0.8, L), yaw)
	var bz0 := BACK_Z - 0.75
	var bz1 := BACK_Z + 0.75
	for w: Array in [[Vector2(-YX, YZ1), Vector2(-GATE - 0.8, YZ1)], [Vector2(GATE + 0.8, YZ1), Vector2(YX, YZ1)], [Vector2(-YX, YZ0), Vector2(YX, YZ0)],
			[Vector2(-YX, YZ0), Vector2(-YX, YZ1)], [Vector2(YX, bz1 + 0.5), Vector2(YX, YZ1)], [Vector2(YX, YZ0), Vector2(YX, bz0 - 0.5)]]:
		wall.call(w[0], w[1])
	# Trụ cổng, trụ góc.
	for p: Array in [[Vector2(-GATE - 0.4, YZ1), 0.8, 2.9], [Vector2(GATE + 0.4, YZ1), 0.8, 2.9], [Vector2(YX, bz0 - 0.25), 0.56, 2.4], [Vector2(YX, bz1 + 0.25), 0.56, 2.4],
			[Vector2(-YX, YZ1), 0.66, 2.4], [Vector2(YX, YZ1), 0.66, 2.4], [Vector2(-YX, YZ0), 0.66, 2.4], [Vector2(YX, YZ0), 0.66, 2.4]]:
		var o: Vector2 = p[0]
		var s: float = p[1]
		var hh: float = p[2]
		b.box(cap, Vector3(s, hh + 1.0, s), X * Transform3D(Basis(), Vector3(o.x, (hh - 1.0) * 0.5, o.y)), 0.03)
		b.box(cap, Vector3(s + 0.22, 0.16, s + 0.22), X * Transform3D(Basis(), Vector3(o.x, hh, o.y)), 0.04)
		b.box(cap, Vector3(s - 0.1, 0.16, s - 0.1), X * Transform3D(Basis(), Vector3(o.x, hh + 0.15, o.y)), 0.04)
		if hh > 2.7:          # quả cầu đá
			var pr := 0.0
			for i in 8:
				var a := PI * i / 8.0
				var a2 := PI * (i + 1) / 8.0
				b.cyl(cap, X * Vector3(o.x, hh + 0.50 - cos(a) * 0.27, o.y), X * Vector3(o.x, hh + 0.50 - cos(a2) * 0.27, o.y), maxf(pr, 0.02), maxf(sin(a2) * 0.27, 0.02), 14, false)
				pr = sin(a2) * 0.27
		isl._collide_box(X * Vector3(o.x, hh * 0.5 - 0.2, o.y), Vector3(s, hh + 0.4, s), yaw)
	# Hai cánh cổng sắt mở vào trong.
	for sx: float in [-1.0, 1.0]:
		var hinge := Vector3(sx * GATE, 0.0, YZ1 - 0.2)
		var dir := Vector3(sx * 0.10, 0, -0.995)
		var len := GATE - 0.05
		for yy: float in [0.18, 1.15, 1.95]:
			b.beam(iron, X * (hinge + Vector3(0, yy, 0)), X * (hinge + dir * len + Vector3(0, yy, 0)), 0.035, 0.05, 0.008)
		for i in 11:
			var p0 := hinge + dir * (len * i / 10.0)
			b.cyl(iron, X * (p0 + Vector3(0, 0.08, 0)), X * (p0 + Vector3(0, 2.12 + 0.22 * sin(PI * i / 20.0), 0)), 0.013, 0.013, 6)
			b.cyl(iron, X * (p0 + Vector3(0, 2.12 + 0.22 * sin(PI * i / 20.0), 0)), X * (p0 + Vector3(0, 2.26 + 0.22 * sin(PI * i / 20.0), 0)), 0.024, 0.002, 6)
		var gm := hinge + dir * len * 0.5
		isl._collide_box(X * (gm + Vector3(0, 1.1, 0)), Vector3(0.12, 2.2, len), yaw - sx * 0.10)
	# Lối lát đá từ cổng tới thềm, đá so le.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(isl.name) + 5
	var z := D * 0.5 + ManorSkin.PORCH_Z + 0.5
	while z < YZ1 + 0.6:
		var row := rng.randf_range(0.55, 0.8)
		var x := -1.35
		while x < 1.30:
			var wd := minf(rng.randf_range(0.5, 1.0), 1.35 - x)
			if wd > 0.2:
				b.box(cap, Vector3(wd - 0.03, 0.10, row - 0.03), X * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.01, 0.01)), Vector3(x + wd * 0.5, -0.025 + rng.randf_range(-0.008, 0.008), z + row * 0.5)), 0.02)
			x += wd
		z += row
	b.flush(isl, "DinhThuSan", 320.0, true)
	# Bụi cây cắt thấp hai bên lối và chân tường nhà.
	var g := GeoKit.Batch.new(X.origin)
	for sx2: float in [-1.0, 1.0]:
		for i4 in 5:
			g.model(Island.NATURE + "plant_bushDetailed.glb", X * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.5, 1.35, 1.5) * rng.randf_range(0.9, 1.1)), Vector3(sx2 * 2.35, -0.03, 11.6 + i4 * 1.05)))
		for i5 in 4:
			g.model(Island.NATURE + "plant_bush.glb", X * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.3, 1.7)), Vector3(sx2 * (5.4 + i5 * 1.0), -0.03, D * 0.5 + 0.75)))
	g.flush(isl, "DinhThuCay", 130.0, true)
	for lp: Vector2 in [Vector2(-3.6, YZ1 - 1.6), Vector2(3.6, YZ1 - 1.6), Vector2(-5.6, 11.0), Vector2(YX - 1.2, BACK_Z + 2.4)]:
		isl._lamp(to_isl(m, lp.x, lp.y))
