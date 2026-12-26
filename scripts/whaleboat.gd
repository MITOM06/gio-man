class_name Whaleboat
extends RefCounted
## Xuồng săn cá voi bằng gỗ dựng bằng code: vỏ cong ghép ván chồng mí (clinker), be xuồng, sống, mũi và lái cong,
## cong giang bên trong, ván sàn, ván ngồi, sạp mũi cho người phóng lao, giá lao, cọc chèo.
## Xuồng săn: vỏ (shell, khoét lỗ được khi bị cá húc) + đồ trong xuồng (fittings) + lao rời trên giá (rack_slot).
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
const SEGS := 40                # vỏ chia chừng này đoạn dọc thân (một ô vỡ = 1 ván x 1 đoạn)

static var _fit: ArrayMesh       # đồ trong xuồng săn (không vỏ)
static var _bare: ArrayMesh      # xuồng chở người (không giá lao, không chèo lái): đặt trên boong, đổ bộ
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
## holes: các ô vỏ đã vỡ (hole_key), bỏ trống.
static func _strakes(out_mesh: ArrayMesh, mat: Material, which: Array, outer: bool, holes := {}) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := SEGS
	for side: float in [-1.0, 1.0]:
		for i: int in which:
			st.set_smooth_group(i * 2 + (1 if side > 0.0 else 0))
			var s0 := float(i) / STRAKES
			var s1 := float(i + 1) / STRAKES
			for k in n:
				if holes.has(hole_key(side, i, k)):
					continue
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


static func hole_key(side: float, strake: int, seg: int) -> Vector3i:
	return Vector3i(1 if side > 0.0 else 0, strake, seg)


## Ghi thêm một chỗ vỡ ở mạn side, quanh z (hệ xuồng) vào holes: ba hàng ván trên mực nước, rộng 0,4 - 0,8 m.
## Né hai cọc chèo để mái chèo còn chỗ tựa.
static func add_hole(holes: Dictionary, side: float, z: float, seed_v: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	z = clampf(z, -2.5, 2.7)
	for lz: float in ROW_Z:
		if absf(z - lz - LOCK_DZ) < 0.62:
			z = lz + LOCK_DZ + 0.62 * (1.0 if z > lz + LOCK_DZ else -1.0)
	var mid := roundi((z + HL) / (HL * 2.0) * SEGS)
	for row: Array in [[7, 1, 1], [6, 2, 1], [5, rng.randi_range(0, 1), 1]]:
		for k in range(mid - int(row[1]), mid + int(row[2]) + rng.randi_range(0, 1)):
			holes[hole_key(side, int(row[0]), k)] = true
	return z


## Vỏ xuồng săn: ván, be xuồng, nẹp; holes = các ô đã vỡ (mép vỡ có đầu ván gãy lởm chởm).
static func shell(holes := {}) -> ArrayMesh:
	var m := mats()
	var out := ArrayMesh.new()
	_shell_into(out, m, holes)
	var b := GeoKit.Batch.new()
	_rails(b, m, holes)
	var raw := GeoKit.flat("wb_raw", Color(0.74, 0.56, 0.35), 0.9)
	for h: Vector3i in holes:
		var side := 1.0 if h.x == 1 else -1.0
		for e: int in [-1, 1]:
			if holes.has(Vector3i(h.x, h.y, h.z + e)):
				continue
			# Mép còn lành cạnh lỗ: hai ba đầu ván gãy chĩa vào.
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(h) + e
			var ze := lerpf(-HL, HL, (h.z + (1 if e > 0 else 0)) / float(SEGS))
			for j in 3:
				var s := (h.y + 0.18 + j * 0.31) / STRAKES
				var a := hull_pt(ze + e * 0.05, s, side, -0.02)
				var tip := hull_pt(ze - e * rng.randf_range(0.05, 0.17), s + rng.randf_range(-0.02, 0.02), side, rng.randf_range(-0.10, 0.05))
				b.beam(raw, a, tip, 0.028, rng.randf_range(0.03, 0.05), 0.006)
	b.commit(out)
	return out


static func _shell_into(out: ArrayMesh, m: Dictionary, holes := {}) -> void:
	_strakes(out, m.tar, [0, 1, 2, 3], true, holes)
	_strakes(out, m.oak, [4, 6], true, holes)
	_strakes(out, m.oak2, [5], true, holes)
	_strakes(out, m.red, [7], true, holes)
	_strakes(out, m.inner, [0, 2, 4, 6], false, holes)
	_strakes(out, m.inner2, [1, 3, 5, 7], false, holes)


## Be xuồng và nẹp chống va (đứt ở chỗ ván trên cùng đã vỡ).
static func _rails(b: GeoKit.Batch, m: Dictionary, holes := {}) -> void:
	var n := 24 if holes.is_empty() else SEGS
	for side: float in [-1.0, 1.0]:
		for k in n:
			if not holes.is_empty() and holes.has(hole_key(side, 7, k)):
				continue
			var z0 := lerpf(-HL, HL, k / float(n))
			var z1 := lerpf(-HL, HL, (k + 1) / float(n))
			var lift := Vector3(0, 0.02, 0)
			b.beam(m.trim, hull_pt(z0, 1.0, side, -0.02) + lift, hull_pt(z1, 1.0, side, -0.02) + lift, 0.11, 0.065, 0.015)
			b.beam(m.trim, hull_pt(z0, 0.855, side, 0.03), hull_pt(z1, 0.855, side, 0.03), 0.035, 0.05, 0.01)


## Nước vào lòng xuồng tới độ cao y (hệ xuồng).
static func bilge(y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for k in n:
		var z0 := lerpf(-3.2, 3.2, k / float(n))
		var z1 := lerpf(-3.2, 3.2, (k + 1) / float(n))
		var a := inner_half(z0, y) + 0.02
		var c := inner_half(z1, y) + 0.02
		for v: Vector3 in [Vector3(-a, y, z0), Vector3(a, y, z0), Vector3(c, y, z1), Vector3(-a, y, z0), Vector3(c, y, z1), Vector3(-c, y, z1)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.16, 0.19, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.08
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


## Chỗ cây lao dự phòng thứ i (0..2) nằm trên giá mạn phải, hệ xuồng (tâm cây lao, mũi về trước).
static func rack_slot(i: int) -> Transform3D:
	var xo := -0.085 * i + 0.06
	var from := Vector3(half(-0.95) + xo - 0.05, sheer(-0.95) + 0.145, -0.55)
	var to := Vector3(half(-2.05) + xo - 0.05, sheer(-2.05) + 0.145, -2.65)
	return Transform3D(Basis.looking_at((to - from).normalized(), Vector3.UP), (from + to) * 0.5)


## Cả chiếc xuồng chở người của tàu (ShipBuilder, Landing), chưa có mái chèo. Dựng một lần rồi dùng chung.
static func mesh(_bare_only := true) -> ArrayMesh:
	if _bare != null:
		return _bare
	_bare = ArrayMesh.new()
	_shell_into(_bare, mats())
	_build_fittings(_bare, true)
	return _bare


## Đồ trong xuồng săn (sống, sườn, ván, sạp, giá lao, chèo lái), không có vỏ.
static func fittings() -> ArrayMesh:
	if _fit == null:
		_fit = ArrayMesh.new()
		_build_fittings(_fit, false)
	return _fit


static func _build_fittings(out: ArrayMesh, bare: bool) -> void:
	var m := mats()
	var b := GeoKit.Batch.new()
	var n := 24
	if bare:
		_rails(b, m)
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
	# Cọc buộc ở lái (xuồng săn không còn dây nên không có vòng dây).
	b.cyl(m.trim, Vector3(0, 0.55, 3.05), Vector3(0, 1.08, 3.05), 0.085, 0.075, 10)
	if bare:
		_ring(b, m.rope, Vector3(0, 0.86, 3.05), 0.095, 0.018)
		_ring(b, m.rope, Vector3(0, 0.90, 3.05), 0.095, 0.018)
		b.cyl(m.iron, Vector3(-0.07, sheer(HL) + 0.04, -HL - 0.02), Vector3(0.07, sheer(HL) + 0.04, -HL - 0.02), 0.04, 0.04, 8)
	else:
		# Bó lao dự phòng nằm dọc sàn, sát mạn (không vướng chân người chèo).
		var hp := harpoon_mesh()
		for i4 in 7:
			var row := i4 / 4
			var at := Vector3(0.25 + 0.06 * (i4 % 4) + 0.03 * row, FLOOR_Y + 0.045 + row * 0.055, 1.55 + 0.03 * (i4 % 3))
			b.mesh(hp, Transform3D(Basis(Vector3.UP, PI * (i4 % 2)), at))
	# Cọc chèo (hai chốt sắt trên be).
	for tz2: float in ROW_Z:
		var zr := tz2 + LOCK_DZ
		for sx2: float in [-1.0, 1.0]:
			var base := Vector3(half(zr) * sx2 - 0.02 * sx2, sheer(zr) + 0.05, zr)
			b.box(m.trim, Vector3(0.13, 0.05, 0.22), Transform3D(Basis.IDENTITY, base), 0.012)
			for dz: float in [-0.055, 0.055]:
				b.cyl(m.iron, base + Vector3(0, 0.0, dz), base + Vector3(0, 0.14, dz), 0.014, 0.012, 6)
	if not bare:
		# Giá lao mạn phải: hai cái chạc đỡ ba cây lao (cây lao là node riêng: hunt.gd cất / bày).
		for zr2: float in [-2.05, -0.95]:
			var x0 := half(zr2) - 0.05
			b.box(m.trim, Vector3(0.26, 0.05, 0.07), Transform3D(Basis.IDENTITY, Vector3(x0 - 0.02, sheer(zr2) + 0.09, zr2)), 0.01)
			b.cyl(m.trim, Vector3(x0, sheer(zr2), zr2), Vector3(x0, sheer(zr2) + 0.09, zr2), 0.025, 0.025, 6)
		# Chèo lái dài gác qua đuôi.
		b.cyl(m.oak, Vector3(-0.30, 0.86, 2.3), Vector3(-0.62, 0.72, 4.3), 0.032, 0.028, 8)
		b.box(m.oak2, Vector3(0.025, 0.22, 0.85), Transform3D(Basis.looking_at(Vector3(-0.32, -0.14, 2.0).normalized(), Vector3.UP), Vector3(-0.66, 0.70, 4.55)), 0.008)
	b.commit(out)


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


## Cây lao móc dài 2,3 m, mũi về -Z, gốc ở giữa: cán gỗ, vòng quấn chỗ tra cán, cổ sắt, lưỡi có ngạnh.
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


## Nửa xuồng khi đã gãy đôi: sgn -1 = phần mũi, +1 = phần lái. Mép gãy so le từng ván, còn sườn và ván ngồi bên trong.
static func wreck_half(sgn: float) -> ArrayMesh:
	var m := mats()
	var holes := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 if sgn < 0.0 else 23
	var cut := SEGS / 2 + (-2 if sgn < 0.0 else 2)
	for side: float in [-1.0, 1.0]:
		for i in STRAKES:
			var edge := cut + rng.randi_range(-2, 2)
			for k in SEGS:
				if (sgn < 0.0 and k >= edge) or (sgn > 0.0 and k < edge):
					holes[hole_key(side, i, k)] = true
	var out := shell(holes)
	var b := GeoKit.Batch.new()
	var n := 24
	for k2 in n:
		var z2 := lerpf(-HL, HL, k2 / float(n))
		if z2 * sgn < 0.45:
			continue
		b.beam(m.tar, hull_pt(z2, 0.0, 1.0), hull_pt(lerpf(-HL, HL, (k2 + 1) / float(n)), 0.0, 1.0), 0.09, 0.11, 0.015)
	for i2 in 12:
		var z := -3.15 + i2 * 0.573
		if z * sgn < 0.5:
			continue
		for side2: float in [-1.0, 1.0]:
			for j in 6:
				var s0 := 0.06 + j * 0.155
				b.beam(m.trim, hull_pt(z, s0, side2, -0.075), hull_pt(z, s0 + 0.155, side2, -0.075), 0.055, 0.04, 0.008, Vector3.BACK)
	for tz: float in [-1.7, 1.15, 2.45]:
		if tz * sgn > 0.0:
			b.box(m.deck, Vector3(inner_half(tz, SEAT_Y - 0.03) * 2.0 + 0.04, 0.055, 0.27), Transform3D(Basis.IDENTITY, Vector3(0, SEAT_Y - 0.028, tz)), 0.012)
	b.commit(out)
	return out
