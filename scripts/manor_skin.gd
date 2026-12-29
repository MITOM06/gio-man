class_name ManorSkin
extends RefCounted
## Vỏ dinh thự nhà giàu (AQ1): cùng các mảnh tường, ngói, vật liệu với HouseSkin nhưng tầng cao 3,6 m, trụ góc đá, phào chỉ,
## tiền sảnh cột đá có ban công, mái hông bốn dốc, hai ống khói. Kiểu nhà thương nhân châu Âu ở thuộc địa.

const PITCH := 0.62           # độ dốc mái (tan)
const OVER := 0.7             # hiên chìa
const PORCH_X := 3.6          # nửa rộng tiền sảnh
const PORCH_Z := 2.6          # tiền sảnh nhô ra trước mặt tường
const COLS := [-3.2, -1.35, 1.35, 3.2]


## Kiểu mặt tiền theo nơi (hàng bảng màu của HouseSkin).
static func style(row: int) -> int:
	return [HouseSkin.GACH, HouseSkin.VOI, HouseSkin.GACH, HouseSkin.DA, HouseSkin.VOI, HouseSkin.VOI][clampi(row, 0, 5)]


static func _fresh(k: String, from: ShaderMaterial) -> Material:
	var key := k + "_moi"
	if not Island._mats.has(key):
		var m := from.duplicate() as ShaderMaterial
		m.set_shader_parameter("age", 0.12)
		Island._mats[key] = m
	return Island._mats[key]


static func rise(D: int) -> float:
	return (D * 0.5 + OVER) * PITCH


static func mesh(W: int, D: int, floors: int, variant: int, row: int, lod: int) -> ArrayMesh:
	var key := "manor_%d_%d_%d_%d_%d_%d" % [W, D, floors, variant, row, lod]
	if Island._house_cache.has(key):
		return Island._house_cache[key]
	var st := style(row)
	var acc := {}
	var tag := float(row) + 0.95
	for q: Array in HouseShell.plan(W, D, floors, false, variant, false):
		var f := int(q[0])
		var side := int(q[1])
		var i := int(q[2])
		var s := HouseSkin._seg(q[3], st, f, f == floors - 1, false, bool(q[4]), q[5] != "", (i + side + f) % 2, false, lod)
		HouseSkin.put(acc, s, HouseShell.seg_xf(W, D, q), Vector2(i * 1.0 + side * 5.5, f * 1.8), tag)
	HouseSkin.put(acc, _body(W, D, floors, st, lod), Transform3D.IDENTITY, Vector2.ZERO, tag)
	HouseSkin.put(acc, _roof(W, D, floors, HouseSkin._roof_key(st), lod), Transform3D.IDENTITY, Vector2.ZERO, tag)
	# Nhà giàu quét vôi lại luôn: tường, cửa ít bong tróc hơn nhà phố.
	for k: String in ["hs_tuong", "hs_son", "hs_van"]:
		if acc.has(k):
			(acc[k] as Array)[0] = _fresh(k, (acc[k] as Array)[0])
	Island._house_cache[key] = Island._soup_commit(acc)
	return Island._house_cache[key]


## Bốn thanh chạy quanh nhà ở độ cao y0..y1, nhô ra `out` m.
static func _band(t: HouseSkin.Tb, k: String, W: int, D: int, y0: float, y1: float, out: float, bev: float) -> void:
	for side in 4:
		var w := (W if side < 2 else D) * 0.5 + out
		var d := (D if side < 2 else W) * 0.5
		t.slab(k, -w, w, y0, y1, 0.0, out, bev, Transform3D(Basis(Vector3.UP, [0.0, PI, PI * 0.5, -PI * 0.5][side]), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 0, d)))


static func _body(W: int, D: int, floors: int, st: int, lod: int) -> Array:
	var t := HouseSkin.Tb.new()
	var near := lod == HouseSkin.GAN
	var bev := 0.02 if near else 0.0
	var S := HouseShell.MANOR_STOREY
	var top := floors * S
	var hx := W * 0.5
	var hz := D * 0.5
	t.box("da", Vector3(W + 0.5, 2.4, D + 0.5), Transform3D(Basis(), Vector3(0, -1.22, 0)), 0.10 if near else 0.0)
	_band(t, "da_deo", W, D, 0.0, 0.42, 0.09, bev)
	# Dải tường trên mỗi đoạn 3 m, gờ chỉ giữa hai tầng, phào đỡ mái.
	for f in floors:
		var wk := HouseSkin._wall_key(st, f, false)
		for side in 4:
			var w := hx if side < 2 else hz
			var g := Transform3D(Basis(Vector3.UP, [0.0, PI, PI * 0.5, -PI * 0.5][side]), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 0, hz if side < 2 else hx))
			var y0 := f * S + 3.0
			var y1 := (f + 1) * S
			var p := [Vector3(-w, y0, 0), Vector3(w, y0, 0), Vector3(w, y1, 0), Vector3(-w, y1, 0)]
			t.quad(wk, p.map(func(v: Vector3) -> Vector3: return g * v), g.basis.z, p.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.y) * 0.5))
		if f < floors - 1:
			_band(t, "da_deo", W, D, (f + 1) * S - 0.16, (f + 1) * S + 0.12, 0.11, bev)
	_band(t, "vien", W, D, top - 0.50, top - 0.32, 0.08, bev)
	_band(t, "vien", W, D, top - 0.22, top + 0.02, 0.26, bev)
	# Đá góc so le.
	var n := int(top / 0.4)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			for i in n:
				var long := i % 2 == 0
				# Hai phiến mỏng ốp hai mặt góc, không ăn vào trong phòng.
				var ax := 0.62 if long else 0.38
				var az := 0.38 if long else 0.62
				t.box("da_deo", Vector3(ax, 0.385, 0.10), Transform3D(Basis(), Vector3(cx * (hx + 0.045 - ax * 0.5), (i + 0.5) * 0.4, cz * (hz - 0.005))), bev)
				t.box("da_deo", Vector3(0.10, 0.385, az), Transform3D(Basis(), Vector3(cx * (hx - 0.005), (i + 0.5) * 0.4, cz * (hz + 0.045 - az * 0.5))), bev)
	_porch(t, hz, near)
	# Ống khói gạch hai bên nóc.
	var ch := top + rise(D) + 0.7
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * (hx - 3.4), 0.0, -1.1)
		var lo := top + 0.6
		t.box("gach", Vector3(0.9, ch - lo, 1.3), Transform3D(Basis(), c + Vector3(0, (ch + lo) * 0.5, 0)), bev)
		t.box("da_deo", Vector3(1.12, 0.16, 1.52), Transform3D(Basis(), c + Vector3(0, ch, 0)), bev)
		if near:
			for sz: float in [-0.32, 0.32]:
				t.tube("ngoi_ong", c + Vector3(0, ch, sz), c + Vector3(0, ch + 0.55, sz), 0.17, 0.13, 10)
	return t.soup()


## Tiền sảnh: nền đá, bốn cột tròn có bệ và đầu cột, dầm đá, lan can ban công con tiện.
static func _porch(t: HouseSkin.Tb, hz: float, near: bool) -> void:
	var bev := 0.025 if near else 0.0
	var z1 := hz + PORCH_Z
	t.box("da_deo", Vector3(PORCH_X * 2.0, 1.2, PORCH_Z), Transform3D(Basis(), Vector3(0, -0.6, hz + PORCH_Z * 0.5)), bev)
	t.box("da_deo", Vector3(PORCH_X * 2.0 + 0.8, 0.9, PORCH_Z + 0.4), Transform3D(Basis(), Vector3(0, -0.56, hz + PORCH_Z * 0.5 + 0.2)), bev)
	var cz := z1 - 0.36
	var under := HouseShell.MANOR_STOREY - 0.36
	for x: float in COLS:
		t.box("da_deo", Vector3(0.62, 0.26, 0.62), Transform3D(Basis(), Vector3(x, 0.13, cz)), bev)
		t.tube("vien", Vector3(x, 0.26, cz), Vector3(x, 0.36, cz), 0.29, 0.25, 14 if near else 8)
		t.tube("vien", Vector3(x, 0.34, cz), Vector3(x, under - 0.24, cz), 0.225, 0.185, 14 if near else 8, false)
		t.tube("vien", Vector3(x, under - 0.26, cz), Vector3(x, under - 0.12, cz), 0.20, 0.28, 14 if near else 8)
		t.box("vien", Vector3(0.60, 0.13, 0.60), Transform3D(Basis(), Vector3(x, under - 0.06, cz)), bev)
	for x2: float in [COLS[0], COLS[3]]:       # trụ áp tường sau cột
		t.box("vien", Vector3(0.46, under, 0.16), Transform3D(Basis(), Vector3(x2, under * 0.5, hz + 0.08)), bev)
	t.box("vien", Vector3(PORCH_X * 2.0 + 0.1, 0.30, PORCH_Z), Transform3D(Basis(), Vector3(0, under + 0.15, hz + PORCH_Z * 0.5)), bev)
	t.box("da_deo", Vector3(PORCH_X * 2.0 + 0.4, 0.12, PORCH_Z + 0.2), Transform3D(Basis(), Vector3(0, under + 0.34, hz + PORCH_Z * 0.5 + 0.1)), bev)
	# Lan can.
	var y := under + 0.40
	for q: Array in [[Vector3(-PORCH_X + 0.1, y, z1 - 0.1), Vector3(PORCH_X - 0.1, y, z1 - 0.1)],
			[Vector3(-PORCH_X + 0.1, y, hz + 0.05), Vector3(-PORCH_X + 0.1, y, z1 - 0.1)], [Vector3(PORCH_X - 0.1, y, hz + 0.05), Vector3(PORCH_X - 0.1, y, z1 - 0.1)]]:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		var L := a.distance_to(b)
		var g := Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)), (a + b) * 0.5)
		t.box("vien", Vector3(0.18, 0.10, L), g * Transform3D(Basis(), Vector3(0, 0.05, 0)), bev)
		t.box("vien", Vector3(0.22, 0.12, L + 0.1), g * Transform3D(Basis(), Vector3(0, 0.86, 0)), bev)
		var m := int(L / 0.24)
		for i in m:
			var p := a.lerp(b, (i + 0.5) / m)
			if near:
				t.tube("vien", p + Vector3(0, 0.09, 0), p + Vector3(0, 0.34, 0), 0.040, 0.075, 7, false)
				t.tube("vien", p + Vector3(0, 0.34, 0), p + Vector3(0, 0.81, 0), 0.075, 0.038, 7, false)
			elif i % 2 == 0:
				t.tube("vien", p + Vector3(0, 0.09, 0), p + Vector3(0, 0.81, 0), 0.065, 0.05, 4, false)
	for sx: float in [-1.0, 1.0]:
		t.box("vien", Vector3(0.30, 1.02, 0.30), Transform3D(Basis(), Vector3(sx * (PORCH_X - 0.1), y + 0.51, z1 - 0.1)), bev)


## Mái hông: bốn mặt dốc, nóc chạy theo X.
static func _roof(W: int, D: int, floors: int, rk: String, lod: int) -> Array:
	var t := HouseSkin.Tb.new()
	var near := lod == HouseSkin.GAN
	var ye := floors * HouseShell.MANOR_STOREY - 0.06
	var hw := W * 0.5 + OVER
	var hd := D * 0.5 + OVER
	var yr := ye + hd * PITCH
	var rx := hw - hd
	var R := [Vector3(-rx, yr, 0), Vector3(rx, yr, 0)]
	var E := [Vector3(-hw, ye, hd), Vector3(hw, ye, hd), Vector3(hw, ye, -hd), Vector3(-hw, ye, -hd)]
	var cp := Vector2(1.0, PITCH).normalized()
	var L := hd * Vector2(1.0, PITCH).length()
	for f: Array in [[E[0], E[1], R[1], R[0], Vector3(0, cp.x, cp.y)], [E[1], E[2], R[1], R[1], Vector3(cp.y, cp.x, 0)],
			[E[2], E[3], R[0], R[1], Vector3(0, cp.x, -cp.y)], [E[3], E[0], R[0], R[0], Vector3(-cp.y, cp.x, 0)]]:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var n: Vector3 = f[4]
		var u := (b - a).normalized()
		var up := n.cross(u)
		up = up if up.y > 0.0 else -up
		var o := (a + b) * 0.5
		var P := [a, b, f[2], f[3]]
		t.quad(rk, P, n, P.map(func(v: Vector3) -> Vector2: return Vector2((v - o).dot(u), (v - o).dot(up)) * 0.5))
		t.quad("go", [a - n * 0.12, b - n * 0.12, f[2] - n * 0.12, f[3] - n * 0.12], -n, P.map(func(v: Vector3) -> Vector2: return Vector2((v - o).dot(u), (v - o).dot(up)) * 0.5), 1.0, 0.0, 0.5)
		t.quad("khung", [a, b, b - n * 0.12, a - n * 0.12], -up, [Vector2.ZERO, Vector2(a.distance_to(b), 0) * 0.5, Vector2(a.distance_to(b), 0.12) * 0.5, Vector2(0, 0.06)])
		var m := int(a.distance_to(b) / (0.205 if near else 0.41))
		if rk == "ngoi_ong":
			for i in m:
				var p := a.lerp(b, (i + 0.5) / m) - up * 0.06 - n * 0.02
				HouseSkin._half_pipe(t, rk, p, p + up * 0.4, 0.088, 0.07, n, 4 if near else 3, near)
		else:
			HouseSkin._half_pipe(t, "sat", a + Vector3(0, -0.05, 0) - up * 0.05, b + Vector3(0, -0.05, 0) - up * 0.05, 0.08, 0.08, Vector3.DOWN, 6 if near else 4, false)
	var step := 0.42 if near else 6.0
	for q: Array in [[R[0], R[1]], [E[0], R[0]], [E[3], R[0]], [E[1], R[1]], [E[2], R[1]]]:
		var a2: Vector3 = q[0]
		var b2: Vector3 = q[1]
		var m2 := maxi(1, int(a2.distance_to(b2) / step))
		for i2 in m2:
			HouseSkin._half_pipe(t, rk, a2.lerp(b2, float(i2) / m2) - Vector3(0, 0.03, 0), a2.lerp(b2, (i2 + 1.1) / m2) - Vector3(0, 0.045, 0), 0.135, 0.115, Vector3.UP, 6 if near else 4, near)
	# Đầu xà dưới hiên.
	if near:
		for side in 4:
			var w := (hw if side < 2 else hd) - 0.5
			var d := (hd if side < 2 else hw)
			var g := Basis(Vector3.UP, [0.0, PI, PI * 0.5, -PI * 0.5][side])
			for i3 in int(w * 2.0 / 0.7) + 1:
				t.box("khung", Vector3(0.10, 0.14, 0.62), Transform3D(g, g * Vector3(-w + i3 * 0.7, ye - 0.10, d - 0.42)), 0.01)
	return t.soup()
