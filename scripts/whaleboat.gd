class_name Whaleboat
extends RefCounted
## Xuồng săn cá voi bằng gỗ dựng bằng code: vỏ cong ghép ván chồng mí (clinker), be xuồng, sống, mũi và lái cong,
## cong giang bên trong, ván sàn, ván ngồi, sạp mũi cho người phóng lao, giá lao, thùng dây cuộn, cọc chèo.
## Mũi là -Z. Mặt nước ở y ≈ 0 (đáy dưới nước, ocean.gdshader bỏ mặt nước trong lòng xuồng).

const HL := 3.9                 # nửa chiều dài
const BEAM := 1.18              # nửa bề ngang lớn nhất
const FLOOR_Y := -0.08          # mặt ván sàn
const SEAT_Y := 0.38            # mặt ván ngồi
const BOW_Y := 0.22             # sạp người phóng lao
const ROW_Z := [-0.35, 1.15]    # ván ngồi của hai người chèo
const LOCK_DZ := 0.42           # cọc chèo nằm sau ván ngồi (phía người chèo đang nhìn)
const OAR_IN := 0.92            # cán chèo tính từ cọc chèo vào trong
const OAR_OUT := 2.55
const STRAKES := 8

static var _mesh: ArrayMesh
static var _bare: ArrayMesh      # xuồng chở người (không lao, không thùng dây, không chèo lái): đặt trên boong, đổ bộ
static var _oar: ArrayMesh
static var _harpoon: ArrayMesh


# ---------- Dáng vỏ ----------

static func half(z: float) -> float:
	var t := clampf(absf(z) / HL, 0.0, 1.0)
	return BEAM * pow(1.0 - pow(t, 2.3), 0.75) + 0.025


static func sheer(z: float) -> float:
	return 0.52 + 0.45 * pow(absf(z) / HL, 2.6)


static func keel(z: float) -> float:
	return -0.34 + 0.40 * pow(absf(z) / HL, 5.0)


## Điểm trên vỏ: trạm z, s 0 (sống) .. 1 (be), side ±1, `out` phồng ra ngoài (âm = vào trong).
static func hull_pt(z: float, s: float, side: float, out := 0.0) -> Vector3:
	var a := s * PI * 0.5
	var x := maxf(0.0, half(z) * pow(sin(a), 0.85) + out)
	var k := keel(z)
	var y := k + (sheer(z) - k) * (1.0 - cos(a)) - minf(out, 0.0) * (1.0 - s)
	# Mũi và lái chĩa ra phía trên.
	var zz := z + signf(z) * pow(absf(z) / HL, 6.0) * (s - 0.55) * 0.34
	return Vector3(x * side, y, zz)


## Nửa bề ngang lòng xuồng ở độ cao y.
static func inner_half(z: float, y: float) -> float:
	var k := keel(z)
	var c := clampf(1.0 - (y - k) / maxf(sheer(z) - k, 0.01), 0.0, 1.0)
	return maxf(0.0, half(z) * pow(sin(acos(c)), 0.85) - 0.055)


# ---------- Vật liệu ----------

static func _wood(key: String, tint: Color, rough := 0.82) -> StandardMaterial3D:
	var k := "wb_" + key
	if Island._mats.has(k):
		return Island._mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://assets/polyhaven/hull_detail.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/polyhaven/hull_normal.jpg")
	m.normal_scale = 0.9
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	Island._mats[k] = m
	return m


static func mats() -> Dictionary:
	return {
		"tar": _wood("tar", Color(0.30, 0.22, 0.16), 0.6),
		"oak": _wood("oak", Color(0.82, 0.58, 0.36)),
		"oak2": _wood("oak2", Color(0.70, 0.48, 0.29)),
		"red": _wood("red", Color(0.55, 0.11, 0.07), 0.55),
		"trim": _wood("trim", Color(0.45, 0.30, 0.18)),
		"inner": _wood("inner", Color(0.80, 0.68, 0.50)),
		"inner2": _wood("inner2", Color(0.66, 0.55, 0.40)),
		"deck": _wood("deck", Color(0.92, 0.76, 0.54)),
		"iron": GeoKit.flat("wb_iron", Color(0.16, 0.15, 0.15), 0.5, 0.7),
		"rope": GeoKit.flat("wb_rope", Color(0.62, 0.49, 0.29), 0.95),
	}


# ---------- Dựng ----------

## Các dải ván một mặt vỏ. side ±1; outer = mặt ngoài (chồng mí), không thì mặt trong.
static func _strakes(out_mesh: ArrayMesh, mat: Material, which: Array, outer: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for side: float in [-1.0, 1.0]:
		for i: int in which:
			st.set_smooth_group(i * 2 + (1 if side > 0.0 else 0))
			var s0 := float(i) / STRAKES
			var s1 := float(i + 1) / STRAKES
			for k in n:
				var z0 := lerpf(-HL, HL, k / float(n))
				var z1 := lerpf(-HL, HL, (k + 1) / float(n))
				# Mí dưới đè ra ngoài mí trên của tấm dưới.
				var lap := 0.022 if outer else -0.05
				var up := 0.0 if outer else -0.05
				var q := [hull_pt(z0, s0, side, lap), hull_pt(z1, s0, side, lap), hull_pt(z1, s1, side, up), hull_pt(z0, s1, side, up)]
				var v0 := i * 0.31 + 0.02
				var uv := [Vector2(z0 / 2.4, v0), Vector2(z1 / 2.4, v0), Vector2(z1 / 2.4, v0 + 0.14), Vector2(z0 / 2.4, v0 + 0.14)]
				var face := Vector3(side, -0.35, 0.0) * (1.0 if outer else -1.0)
				_quad(st, q, uv, face)
				if outer and i > 0:
					var l0 := hull_pt(z0, s0, side, 0.0)
					var l1 := hull_pt(z1, s0, side, 0.0)
					_quad(st, [l0, l1, q[1], q[0]], uv, Vector3(side * 0.3, -1.0, 0.0))
	st.generate_normals()
	st.generate_tangents()
	st.index()
	out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, mat)


static func _quad(st: SurfaceTool, q: Array, uv: Array, face: Vector3) -> void:
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = q[tri[0]]
		var b: Vector3 = q[tri[1]]
		var c: Vector3 = q[tri[2]]
		var order := [tri[0], tri[1], tri[2]]
		# Godot: mặt trước theo chiều kim đồng hồ.
		if (b - a).cross(c - a).dot(face) > 0.0:
			order = [tri[0], tri[2], tri[1]]
		for i: int in order:
			st.set_uv(uv[i])
			st.add_vertex(q[i])


static func _ring(batch: GeoKit.Batch, mat: Material, c: Vector3, r: float, tube_r: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = r - tube_r
	tm.outer_radius = r + tube_r
	tm.rings = 20
	tm.ring_segments = 6
	batch.mesh(tm, Transform3D(Basis.IDENTITY, c), mat)


## Cả thân xuồng (chưa có mái chèo). Dựng một lần rồi dùng chung.
## bare = xuồng chở người của tàu (ShipBuilder, Landing): bỏ đồ săn cá voi.
static func mesh(bare := false) -> ArrayMesh:
	if bare and _bare != null:
		return _bare
	if not bare and _mesh != null:
		return _mesh
	var m := mats()
	var out := ArrayMesh.new()
	_strakes(out, m.tar, [0, 1, 2, 3], true)
	_strakes(out, m.oak, [4, 6], true)
	_strakes(out, m.oak2, [5], true)
	_strakes(out, m.red, [7], true)
	_strakes(out, m.inner, [0, 2, 4, 6], false)
	_strakes(out, m.inner2, [1, 3, 5, 7], false)
	var b := GeoKit.Batch.new()
	var n := 24
	for side: float in [-1.0, 1.0]:
		for k in n:
			var z0 := lerpf(-HL, HL, k / float(n))
			var z1 := lerpf(-HL, HL, (k + 1) / float(n))
			# Be xuồng và nẹp chống va.
			var lift := Vector3(0, 0.02, 0)
			b.beam(m.trim, hull_pt(z0, 1.0, side, -0.02) + lift, hull_pt(z1, 1.0, side, -0.02) + lift, 0.11, 0.065, 0.015)
			b.beam(m.trim, hull_pt(z0, 0.855, side, 0.03), hull_pt(z1, 0.855, side, 0.03), 0.035, 0.05, 0.01)
	# Sống đáy, sống mũi, sống lái.
	for k2 in n:
		var z2 := lerpf(-HL, HL, k2 / float(n))
		var z3 := lerpf(-HL, HL, (k2 + 1) / float(n))
		b.beam(m.tar, hull_pt(z2, 0.0, 1.0), hull_pt(z3, 0.0, 1.0), 0.09, 0.11, 0.015)
	for e: float in [-HL, HL]:
		var prev := hull_pt(e, 0.0, 1.0)
		for i in range(1, 9):
			var p := hull_pt(e, i / 8.0, 1.0)
			p.x = 0.0
			b.beam(m.trim, Vector3(0, prev.y, prev.z), p, 0.10, 0.11, 0.02, Vector3.RIGHT)
			prev = p
		b.beam(m.trim, prev, prev + Vector3(0, 0.20, signf(e) * 0.07), 0.10, 0.11, 0.025, Vector3.RIGHT)
	# Cong giang (sườn trong).
	for i2 in 12:
		var z := -3.15 + i2 * 0.573
		for side2: float in [-1.0, 1.0]:
			for j in 6:
				var s0 := 0.06 + j * 0.155
				b.beam(m.trim, hull_pt(z, s0, side2, -0.075), hull_pt(z, s0 + 0.155, side2, -0.075), 0.055, 0.04, 0.008, Vector3.BACK)
	# Ván sàn.
	for bx in 6:
		var x := -0.45 + bx * 0.18
		for i3 in 12:
			var za := -2.7 + i3 * 0.45
			var zb := za + 0.45
			if absf(x) + 0.08 > minf(inner_half(za, FLOOR_Y), inner_half(zb, FLOOR_Y)):
				continue
			b.box(m.deck if bx % 2 == 0 else m.inner, Vector3(0.165, 0.035, 0.452), Transform3D(Basis.IDENTITY, Vector3(x, FLOOR_Y - 0.0175, (za + zb) * 0.5)), 0.008)
	# Ván ngồi + đố đỡ.
	for tz: float in [ROW_Z[0], ROW_Z[1], -1.7, 2.45]:
		var w := inner_half(tz, SEAT_Y - 0.03) * 2.0 + 0.04
		b.box(m.deck, Vector3(w, 0.055, 0.27), Transform3D(Basis.IDENTITY, Vector3(0, SEAT_Y - 0.028, tz)), 0.012)
		b.box(m.trim, Vector3(0.07, SEAT_Y - FLOOR_Y - 0.05, 0.07), Transform3D(Basis.IDENTITY, Vector3(0, (SEAT_Y + FLOOR_Y - 0.05) * 0.5, tz)), 0.01)
	# Sạp mũi người phóng lao + sạp lái: các tấm ván ngang.
	for d: Array in [[-3.0, -2.15, BOW_Y], [-3.72, -3.02, -1.0], [2.85, 3.72, -1.0]]:
		var z4: float = d[0]
		while z4 < float(d[1]) - 0.01:
			var zc := z4 + 0.085
			var y: float = d[2] if float(d[2]) > -0.5 else sheer(zc) - 0.09
			var w2 := minf(inner_half(z4, y), inner_half(z4 + 0.17, y)) * 2.0 + 0.05
			b.box(m.deck, Vector3(w2, 0.04, 0.163), Transform3D(Basis.IDENTITY, Vector3(0, y - 0.02, zc)), 0.008)
			z4 += 0.17
	# Ván tì đùi ở mũi (khoét khuyết).
	for sx: float in [-1.0, 1.0]:
		var hw := inner_half(-2.95, 0.66)
		b.box(m.trim, Vector3(hw - 0.14, 0.09, 0.14), Transform3D(Basis.IDENTITY, Vector3(sx * (0.14 + (hw - 0.14) * 0.5), 0.66, -2.95)), 0.02)
	# Cọc buộc dây ở lái và con lăn dây ở mũi.
	b.cyl(m.trim, Vector3(0, 0.55, 3.05), Vector3(0, 1.08, 3.05), 0.085, 0.075, 10)
	_ring(b, m.rope, Vector3(0, 0.86, 3.05), 0.095, 0.018)
	_ring(b, m.rope, Vector3(0, 0.90, 3.05), 0.095, 0.018)
	b.cyl(m.iron, Vector3(-0.07, sheer(HL) + 0.04, -HL - 0.02), Vector3(0.07, sheer(HL) + 0.04, -HL - 0.02), 0.04, 0.04, 8)
	if not bare:
		# Thùng dây câu: thùng gỗ đai sắt, dây cuộn từng vòng bên trong.
		var tub := Vector3(0.0, FLOOR_Y, 1.95)
		for i4 in 14:
			var a := TAU * i4 / 14.0
			var dir := Vector3(cos(a), 0, sin(a))
			b.box(m.oak2, Vector3(0.028, 0.30, 0.135), Transform3D(Basis(Vector3.UP, -a), tub + dir * 0.30 + Vector3(0, 0.15, 0)), 0.006)
		_ring(b, m.iron, tub + Vector3(0, 0.07, 0), 0.312, 0.012)
		_ring(b, m.iron, tub + Vector3(0, 0.25, 0), 0.312, 0.012)
		for layer in 3:
			for r: float in [0.25, 0.185, 0.12]:
				_ring(b, m.rope, tub + Vector3(0, 0.13 + layer * 0.045, 0), r + layer * 0.008, 0.026)
		for r2: float in [0.20, 0.14]:
			_ring(b, m.rope, Vector3(0.28, BOW_Y + 0.03, -2.25), r2, 0.022)
		# Dây chạy từ thùng vòng qua cọc buộc rồi ra mũi.
		var line := [tub + Vector3(0, 0.3, 0.1), Vector3(0.03, 0.86, 2.96), Vector3(0.05, 0.56, 1.15), Vector3(0.05, 0.52, -1.7),
			Vector3(0.04, 0.72, -2.95), Vector3(0.0, sheer(HL) + 0.09, -HL - 0.02)]
		for i5 in line.size() - 1:
			b.cyl(m.rope, line[i5], line[i5 + 1], 0.014, 0.014, 6, false)
	# Cọc chèo (hai chốt sắt trên be).
	for tz2: float in ROW_Z:
		var zr := tz2 + LOCK_DZ
		for sx2: float in [-1.0, 1.0]:
			var base := Vector3(half(zr) * sx2 - 0.02 * sx2, sheer(zr) + 0.05, zr)
			b.box(m.trim, Vector3(0.13, 0.05, 0.22), Transform3D(Basis.IDENTITY, base), 0.012)
			for dz: float in [-0.055, 0.055]:
				b.cyl(m.iron, base + Vector3(0, 0.0, dz), base + Vector3(0, 0.14, dz), 0.014, 0.012, 6)
	if not bare:
		# Giá lao mạn phải: hai cái chạc đỡ ba cây lao dự phòng.
		var hp := harpoon_mesh()
		for zr2: float in [-2.05, -0.95]:
			var x0 := half(zr2) - 0.05
			b.box(m.trim, Vector3(0.26, 0.05, 0.07), Transform3D(Basis.IDENTITY, Vector3(x0 - 0.02, sheer(zr2) + 0.09, zr2)), 0.01)
			b.cyl(m.trim, Vector3(x0, sheer(zr2), zr2), Vector3(x0, sheer(zr2) + 0.09, zr2), 0.025, 0.025, 6)
		for i6 in 3:
			var xo := -0.085 * i6 + 0.06
			var from := Vector3(half(-0.95) + xo - 0.05, sheer(-0.95) + 0.145, -0.55)
			var to := Vector3(half(-2.05) + xo - 0.05, sheer(-2.05) + 0.145, -2.65)
			b.mesh(hp, Transform3D(Basis.looking_at((to - from).normalized(), Vector3.UP), (from + to) * 0.5))
		# Chèo lái dài gác qua đuôi.
		b.cyl(m.oak, Vector3(-0.30, 0.86, 2.3), Vector3(-0.62, 0.72, 4.3), 0.032, 0.028, 8)
		b.box(m.oak2, Vector3(0.025, 0.22, 0.85), Transform3D(Basis.looking_at(Vector3(-0.32, -0.14, 2.0).normalized(), Vector3.UP), Vector3(-0.66, 0.70, 4.55)), 0.008)
	b.commit(out)
	if bare:
		_bare = out
		return _bare
	_mesh = out
	return _mesh


## Mái chèo: gốc ở cọc chèo, +Z ra phía lưỡi.
static func oar_mesh() -> ArrayMesh:
	if _oar != null:
		return _oar
	var m := mats()
	var b := GeoKit.Batch.new()
	b.cyl(m.deck, Vector3(0, 0, -OAR_IN - 0.12), Vector3(0, 0, -OAR_IN + 0.14), 0.022, 0.022, 8)
	b.cyl(m.oak, Vector3(0, 0, -OAR_IN + 0.14), Vector3(0, 0, 1.85), 0.036, 0.027, 8)
	b.cyl(m.trim, Vector3(0, 0, -0.14), Vector3(0, 0, 0.14), 0.045, 0.043, 8)
	b.box(m.oak, Vector3(0.024, 0.13, 0.30), Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.88)), 0.01)
	b.box(m.oak, Vector3(0.022, 0.175, 0.52), Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.27)), 0.01)
	b.box(m.red, Vector3(0.028, 0.180, 0.14), Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.48)), 0.008)
	_oar = b.commit()
	return _oar


## Cây lao móc dài 2,3 m, mũi về -Z, gốc ở giữa: cán gỗ, khuyên dây, cổ sắt, lưỡi có ngạnh.
static func harpoon_mesh() -> ArrayMesh:
	if _harpoon != null:
		return _harpoon
	var m := mats()
	var b := GeoKit.Batch.new()
	b.cyl(m.oak, Vector3(0, 0, 1.15), Vector3(0, 0, -0.55), 0.026, 0.022, 8)
	b.cyl(m.rope, Vector3(0, 0, -0.42), Vector3(0, 0, -0.56), 0.031, 0.031, 8)
	b.cyl(m.iron, Vector3(0, 0, -0.55), Vector3(0, 0, -1.04), 0.012, 0.010, 6)
	b.cyl(m.iron, Vector3(0, 0, -1.02), Vector3(0, 0, -1.22), 0.034, 0.002, 6)
	b.beam(m.iron, Vector3(0, 0, -1.14), Vector3(0.065, 0, -0.98), 0.014, 0.01, 0.003)
	_harpoon = b.commit()
	return _harpoon
