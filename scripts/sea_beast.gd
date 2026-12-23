class_name SeaBeast
extends RefCounted
## Thân cá lớn dựng bằng code: loft trơn theo bảng tiết diện từng loài, vây dày kiểu cánh, mắt, miệng, răng.
## Dài 1 đơn vị theo trục Z (mõm +0,5, gốc đuôi -0,40). Uốn bơi và màu ngụy trang (lưng sẫm, bụng trắng)
## làm trong shaders/sea_beast.gdshader.
## Vertex color: a = 1 là da (r = 1 nếu là vây, g = độ "lưng" 0 bụng .. 1 sống lưng, b = dọc vây 0 gốc .. 1 chóp);
## a = 0 là màu thật (mắt, răng, khoang miệng).

## species: số dùng trong shader. rows: [z, đỉnh lưng, đáy bụng, nửa bề ngang] từ mõm về đuôi.
const DEFS := {
	"shark": {"species": 0, "vertical": false, "exp": 1.0, "rows": [
		[0.500, -0.006, -0.012, 0.004], [0.470, 0.022, -0.030, 0.026], [0.420, 0.048, -0.050, 0.047],
		[0.340, 0.076, -0.072, 0.068], [0.240, 0.097, -0.092, 0.083], [0.130, 0.108, -0.100, 0.088],
		[0.020, 0.100, -0.090, 0.079], [-0.100, 0.076, -0.066, 0.056], [-0.220, 0.048, -0.040, 0.034],
		[-0.320, 0.025, -0.021, 0.021], [-0.380, 0.018, -0.016, 0.015], [-0.420, 0.012, -0.012, 0.006]]},
	"orca": {"species": 1, "vertical": true, "exp": 1.0, "rows": [
		[0.500, 0.004, -0.018, 0.006], [0.475, 0.042, -0.042, 0.042], [0.420, 0.076, -0.066, 0.068],
		[0.320, 0.108, -0.092, 0.090], [0.180, 0.125, -0.110, 0.104], [0.040, 0.122, -0.108, 0.100],
		[-0.100, 0.096, -0.084, 0.074], [-0.220, 0.060, -0.050, 0.043], [-0.320, 0.034, -0.030, 0.022],
		[-0.390, 0.022, -0.022, 0.014], [-0.420, 0.010, -0.010, 0.008]]},
	"sperm": {"species": 3, "vertical": true, "exp": 0.62, "rows": [
		[0.500, 0.040, -0.030, 0.020], [0.490, 0.095, -0.052, 0.050], [0.450, 0.112, -0.060, 0.062],
		[0.330, 0.116, -0.062, 0.068], [0.200, 0.110, -0.084, 0.072], [0.100, 0.108, -0.108, 0.080],
		[-0.020, 0.100, -0.102, 0.078], [-0.140, 0.078, -0.078, 0.058], [-0.250, 0.052, -0.052, 0.035],
		[-0.340, 0.034, -0.034, 0.018], [-0.400, 0.020, -0.020, 0.010], [-0.430, 0.008, -0.008, 0.005]]},
	"humpback": {"species": 4, "vertical": true, "exp": 0.9, "rows": [
		[0.500, 0.000, -0.020, 0.010], [0.470, 0.022, -0.044, 0.040], [0.400, 0.043, -0.082, 0.064],
		[0.300, 0.062, -0.112, 0.082], [0.180, 0.090, -0.128, 0.092], [0.050, 0.100, -0.118, 0.092],
		[-0.080, 0.088, -0.086, 0.070], [-0.200, 0.066, -0.052, 0.040], [-0.300, 0.040, -0.032, 0.020],
		[-0.380, 0.022, -0.020, 0.012], [-0.420, 0.010, -0.010, 0.006]]},
}

const SKIN := 1.0

static var _meshes := {}


static func material(kind: String, tint: Color, belly: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sea_beast.gdshader")
	var sp := 2 if kind == "manta" else int(DEFS[kind]["species"])
	m.set_shader_parameter("species", sp)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("belly_color", belly)
	m.set_shader_parameter("vertical", 1.0 if kind != "manta" and bool(DEFS[kind]["vertical"]) else 0.0)
	return m


static func mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"manta":
			_manta(st)
		"shark":
			_body(st, kind)
			_shark_parts(st)
		"orca":
			_body(st, kind)
			_orca_parts(st)
		"sperm":
			_body(st, kind)
			_sperm_parts(st)
		"humpback":
			_body(st, kind)
			_humpback_parts(st)
	st.generate_normals()
	st.index()
	var m := st.commit()
	m.custom_aabb = m.get_aabb().grow(0.2)   # shader uốn thân / vỗ cánh ra ngoài hộp gốc
	_meshes[kind] = m
	return m


# ---------- Thân loft ----------

## Tiết diện tại z (nội suy Catmull-Rom trên bảng): [đỉnh, đáy, nửa ngang].
static func section(kind: String, z: float) -> Vector3:
	var rows: Array = DEFS[kind]["rows"]
	var n := rows.size()
	if z >= float(rows[0][0]):
		return Vector3(rows[0][1], rows[0][2], rows[0][3])
	for i in n - 1:
		var z0 := float(rows[i][0])
		var z1 := float(rows[i + 1][0])
		if z <= z0 and z >= z1:
			var t := (z0 - z) / (z0 - z1)
			var out := Vector3.ZERO
			for k in 3:
				var p1 := float(rows[i][k + 1])
				var p2 := float(rows[i + 1][k + 1])
				var p0 := float(rows[maxi(i - 1, 0)][k + 1])
				var p3 := float(rows[mini(i + 2, n - 1)][k + 1])
				out[k] = 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t)
			return out
	return Vector3(rows[n - 1][1], rows[n - 1][2], rows[n - 1][3])


## Điểm trên da tại z, góc a (0 = mạn trái +X, PI/2 = sống lưng), phồng thêm `out` đơn vị.
static func surf(kind: String, z: float, a: float, out := 0.0) -> Vector3:
	var s := section(kind, z)
	var e: float = DEFS[kind]["exp"]
	# Đầu vuông (cá nhà táng) tròn lại dần về sau thân.
	if kind == "sperm":
		e = lerpf(1.0, e, smoothstep(-0.05, 0.25, z))
	var ca := cos(a)
	var sa := sin(a)
	var yc := (s.x + s.y) * 0.5
	var hh := (s.x - s.y) * 0.5
	var x := signf(ca) * pow(absf(ca), e) * (s.z + out)
	var y := yc + signf(sa) * pow(absf(sa), e) * (hh + out)
	if kind == "humpback" and sa > 0.0 and z > 0.32:
		# U lồi trên đầu cá voi lưng gù.
		var bump := maxf(0.0, sin(z * 190.0) * sin(a * 9.0))
		y += bump * 0.007 * sa
		x += bump * 0.007 * ca
	return Vector3(x, y, z)


static func _skin(k: float, fin := 0.0, span := 0.0) -> Color:
	return Color(fin, clampf(k, 0.0, 1.0), span, SKIN)


static func _body(st: SurfaceTool, kind: String) -> void:
	var rows: Array = DEFS[kind]["rows"]
	var z0 := float(rows[0][0])
	var z1 := float(rows[rows.size() - 1][0])
	var nr := 72
	var ns := 40
	var grid: Array = []
	for i in nr + 1:
		# Chia dày ở hai đầu cho mõm tròn.
		var t := i / float(nr)
		t = lerpf(t, 0.5 - 0.5 * cos(PI * t), 0.55)
		var z := lerpf(z0, z1, t)
		var ring: Array = []
		for j in ns:
			var a := TAU * j / float(ns) - PI * 0.5
			ring.append(surf(kind, z, a))
		grid.append(ring)
	for i in nr + 1:
		var sec := section(kind, (grid[i][0] as Vector3).z)
		var yc := Vector3(0, (sec.x + sec.y) * 0.5, (grid[i][0] as Vector3).z)
		if i == nr:
			break
		for j in ns:
			var j2 := (j + 1) % ns
			for tri: Array in [[grid[i][j], grid[i + 1][j], grid[i + 1][j2]], [grid[i][j], grid[i + 1][j2], grid[i][j2]]]:
				var cols: Array = []
				for v: Vector3 in tri:
					var s2 := section(kind, v.z)
					cols.append(_skin((v.y - s2.y) / maxf(s2.x - s2.y, 0.001)))
				_tri(st, tri[0], tri[1], tri[2], (tri[0] + tri[1] + tri[2]) / 3.0 - yc, cols[0], cols[1], cols[2])
	# Bịt hai đầu.
	for e: Array in [[0, Vector3.BACK], [nr, Vector3.FORWARD]]:
		var ring2: Array = grid[e[0]]
		var c := Vector3.ZERO
		for v2: Vector3 in ring2:
			c += v2 / float(ns)
		for j3 in ns:
			_tri(st, c, ring2[j3], ring2[(j3 + 1) % ns], e[1], _skin(0.5), _skin(0.5), _skin(0.5))


## Thêm tam giác với mặt ngoài hướng theo `hint`.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, hint: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (b - a).cross(c - a).dot(hint) > 0.0:
		var t := b
		b = c
		c = t
		var tc := cb
		cb = cc
		cc = tc
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


static func _bez(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)


## Vây dày kiểu cánh: mép trước đi từ `le` qua `lc` tới `tip`, mép sau từ `te` qua `tc` tới `tip`.
## `k` = độ lưng tô cho vây (1 sẫm như lưng, 0 trắng như bụng).
static func _fin(st: SurfaceTool, le: Vector3, lc: Vector3, tip: Vector3, tc: Vector3, te: Vector3, thick: float, k: float) -> void:
	var nu := 12
	var nv := 8
	var nrm := (tip - le).cross(te - le).normalized()
	for side: float in [-1.0, 1.0]:
		var grid: Array = []
		for i in nu + 1:
			var u := i / float(nu)
			var a := _bez(le, lc, tip, u)
			var b := _bez(te, tc, tip, u)
			var row: Array = []
			for j in nv + 1:
				var v := j / float(nv)
				var foil := sqrt(maxf(v, 0.0)) * (1.0 - v) * 2.6
				var th := thick * foil * (1.0 - u * 0.85)
				row.append(a.lerp(b, v) + nrm * side * th)
			grid.append(row)
		for i2 in nu:
			for j2 in nv:
				var c0 := _skin(k, 1.0, i2 / float(nu))
				var c1 := _skin(k, 1.0, (i2 + 1) / float(nu))
				_tri(st, grid[i2][j2], grid[i2 + 1][j2], grid[i2 + 1][j2 + 1], nrm * side, c0, c1, c1)
				_tri(st, grid[i2][j2], grid[i2 + 1][j2 + 1], grid[i2][j2 + 1], nrm * side, c0, c1, c0)


## Khối bầu dục màu thật (mắt, lỗ thở).
static func _ball(st: SurfaceTool, c: Vector3, r: Vector3, col: Color) -> void:
	col.a = 0.0
	var nlat := 6
	var nlon := 10
	var pt := func(i: int, j: int) -> Vector3:
		var th := PI * i / float(nlat) - PI * 0.5
		var ph := TAU * j / float(nlon)
		return c + Vector3(cos(th) * cos(ph) * r.x, sin(th) * r.y, cos(th) * sin(ph) * r.z)
	for i in nlat:
		for j in nlon:
			var a: Vector3 = pt.call(i, j)
			var b: Vector3 = pt.call(i + 1, j)
			var d: Vector3 = pt.call(i + 1, j + 1)
			var e: Vector3 = pt.call(i, j + 1)
			_tri(st, a, b, d, (a + b + d) / 3.0 - c, col, col, col)
			_tri(st, a, d, e, (a + d + e) / 3.0 - c, col, col, col)


static func _eyes(st: SurfaceTool, kind: String, z: float, a: float, r: float) -> void:
	for sx: float in [0.0, 1.0]:
		var ang := a if sx == 0.0 else PI - a
		var p := surf(kind, z, ang, -r * 0.35)
		_ball(st, p, Vector3(r * 0.8, r, r), Color(0.012, 0.012, 0.014))
		var q := surf(kind, z + r * 0.45, ang + 0.02 * (1.0 if sx == 0.0 else -1.0), r * 0.48)
		_ball(st, q, Vector3.ONE * r * 0.16, Color(0.9, 0.92, 0.95))


## Đường miệng cong dưới mõm: dải tối áp sát da, hai hàng răng nhọn.
static func _mouth(st: SurfaceTool, kind: String, z_front: float, z_back: float, a_front: float, a_back: float, gape: float, tooth: float) -> void:
	var dark := Color(0.06, 0.022, 0.024, 0.0)
	var white := Color(0.90, 0.87, 0.78, 0.0)
	for side: float in [1.0, -1.0]:
		var n := 14
		var up: Array = []
		var lo: Array = []
		for i in n + 1:
			var t := i / float(n)
			var z := lerpf(z_front, z_back, t)
			var a := lerpf(a_front, a_back, pow(t, 0.7))
			var open := gape * sin(PI * clampf(t * 0.85 + 0.12, 0.0, 1.0))
			var au := a + open
			var al := a - open
			if side < 0.0:
				au = PI - au
				al = PI - al
			up.append(surf(kind, z, au, 0.0022))
			lo.append(surf(kind, z, al, 0.0022))
		for i2 in n:
			var out: Vector3 = up[i2] - Vector3(0, 0, (up[i2] as Vector3).z)
			out.y -= 0.02
			_tri(st, up[i2], up[i2 + 1], lo[i2 + 1], out, dark, dark, dark)
			_tri(st, up[i2], lo[i2 + 1], lo[i2], out, dark, dark, dark)
		if tooth <= 0.0:
			continue
		for i3 in range(1, n):
			for jaw: Array in [[up, lo], [lo, up]]:
				var p0: Vector3 = (jaw[0] as Array)[i3]
				var p1: Vector3 = (jaw[0] as Array)[i3 + 1]
				var other: Vector3 = (jaw[1] as Array)[i3]
				var dir := (other - p0).normalized()
				var h := minf(tooth, p0.distance_to(other) * 0.75)
				var nout := Vector3((p0.x + other.x) * 0.5, -0.04, 0.0).normalized()
				var m := p0.lerp(p1, 0.8)
				var tipp := p0.lerp(p1, 0.4) + dir * h + nout * 0.004
				_tri(st, p0 + nout * 0.002, m + nout * 0.002, tipp, nout, white, white, white)


# ---------- Bộ phận theo loài ----------

static func _shark_parts(st: SurfaceTool) -> void:
	var k := "shark"
	# Vây lưng cao hình tam giác hơi cong về sau.
	_fin(st, Vector3(0, 0.095, 0.14), Vector3(0, 0.20, 0.08), Vector3(0, 0.245, -0.045), Vector3(0, 0.15, -0.035),
		Vector3(0, 0.090, -0.070), 0.014, 1.0)
	_fin(st, Vector3(0, 0.040, -0.245), Vector3(0, 0.062, -0.260), Vector3(0, 0.068, -0.295), Vector3(0, 0.048, -0.290),
		Vector3(0, 0.034, -0.295), 0.004, 1.0)
	_fin(st, Vector3(0, -0.035, -0.265), Vector3(0, -0.055, -0.280), Vector3(0, -0.062, -0.318), Vector3(0, -0.042, -0.310),
		Vector3(0, -0.028, -0.315), 0.004, 0.0)
	for sx: float in [-1.0, 1.0]:
		# Vây ngực dài hình lưỡi liềm.
		_fin(st, Vector3(0.062 * sx, -0.045, 0.215), Vector3(0.185 * sx, -0.075, 0.170), Vector3(0.235 * sx, -0.150, 0.000),
			Vector3(0.140 * sx, -0.095, 0.085), Vector3(0.060 * sx, -0.062, 0.095), 0.011, 0.62)
		# Vây bụng.
		_fin(st, Vector3(0.030 * sx, -0.062, -0.085), Vector3(0.060 * sx, -0.080, -0.105), Vector3(0.082 * sx, -0.098, -0.160),
			Vector3(0.052 * sx, -0.075, -0.145), Vector3(0.022 * sx, -0.058, -0.150), 0.005, 0.5)
	# Đuôi lưỡi liềm, thuỳ trên dài hơn.
	_fin(st, Vector3(0, 0.016, -0.375), Vector3(0, 0.110, -0.440), Vector3(0, 0.215, -0.565), Vector3(0, 0.070, -0.490),
		Vector3(0, -0.002, -0.450), 0.010, 1.0)
	_fin(st, Vector3(0, -0.016, -0.375), Vector3(0, -0.080, -0.430), Vector3(0, -0.150, -0.525), Vector3(0, -0.060, -0.475),
		Vector3(0, 0.002, -0.450), 0.009, 0.75)
	# Gờ ngang cuống đuôi.
	for sx2: float in [-1.0, 1.0]:
		_fin(st, Vector3(0.012 * sx2, -0.003, -0.30), Vector3(0.028 * sx2, -0.003, -0.34), Vector3(0.030 * sx2, -0.003, -0.38),
			Vector3(0.022 * sx2, -0.003, -0.39), Vector3(0.010 * sx2, -0.003, -0.41), 0.003, 0.8)
	_eyes(st, k, 0.415, 0.22, 0.0105)
	_mouth(st, k, 0.462, 0.335, -1.55, -0.55, 0.20, 0.016)
	# Lỗ mũi.
	for a: float in [-0.75, PI + 0.75]:
		_ball(st, surf(k, 0.468, a, -0.001), Vector3(0.004, 0.003, 0.006), Color(0.05, 0.05, 0.06))


static func _orca_parts(st: SurfaceTool) -> void:
	var k := "orca"
	# Vây lưng đực: rất cao, gần thẳng đứng.
	_fin(st, Vector3(0, 0.112, 0.105), Vector3(0, 0.255, 0.055), Vector3(0, 0.350, -0.035), Vector3(0, 0.200, -0.020),
		Vector3(0, 0.110, -0.060), 0.015, 1.0)
	for sx: float in [-1.0, 1.0]:
		# Vây ngực hình mái chèo tròn.
		_fin(st, Vector3(0.075 * sx, -0.052, 0.245), Vector3(0.230 * sx, -0.090, 0.240), Vector3(0.215 * sx, -0.160, 0.105),
			Vector3(0.175 * sx, -0.140, 0.060), Vector3(0.075 * sx, -0.075, 0.135), 0.014, 0.9)
		# Đuôi ngang.
		_fin(st, Vector3(0.008 * sx, 0.000, -0.375), Vector3(0.110 * sx, 0.000, -0.415), Vector3(0.190 * sx, 0.000, -0.520),
			Vector3(0.085 * sx, 0.000, -0.475), Vector3(0.000, 0.000, -0.465), 0.012, 0.9)
	_eyes(st, k, 0.385, -0.08, 0.008)
	_mouth(st, k, 0.488, 0.355, -0.55, -0.34, 0.035, 0.008)
	_ball(st, surf(k, 0.355, PI * 0.5, -0.003), Vector3(0.012, 0.004, 0.009), Color(0.02, 0.02, 0.02))


static func _sperm_parts(st: SurfaceTool) -> void:
	var k := "sperm"
	# Hàm dưới hẹp và dài thụt dưới cái đầu vuông, có răng to.
	var dark := Color(0.085, 0.075, 0.072, 0.0)
	var pale := Color(0.27, 0.24, 0.23, 0.0)
	var n := 14
	var ns := 12
	var grid: Array = []
	for i in n + 1:
		var t := i / float(n)
		var z := lerpf(0.455, 0.17, t)
		var yc := lerpf(-0.078, -0.082, t)
		var w := lerpf(0.008, 0.028, t)
		var h := lerpf(0.007, 0.018, t)
		var ring: Array = []
		for j in ns:
			var a := TAU * j / float(ns)
			ring.append(Vector3(cos(a) * w, yc + sin(a) * h, z))
		grid.append(ring)
	for i2 in n:
		for j2 in ns:
			var j3 := (j2 + 1) % ns
			var c := Vector3(0, -0.08, (grid[i2][0] as Vector3).z)
			var col := pale if sin(TAU * j2 / float(ns)) > 0.3 else dark
			_tri(st, grid[i2][j2], grid[i2 + 1][j2], grid[i2 + 1][j3], (grid[i2][j2] as Vector3) - c, col, col, col)
			_tri(st, grid[i2][j2], grid[i2 + 1][j3], grid[i2][j3], (grid[i2][j2] as Vector3) - c, col, col, col)
	for j4 in ns:
		_tri(st, Vector3(0, -0.078, 0.462), grid[0][j4], grid[0][(j4 + 1) % ns], Vector3.BACK, dark, dark, dark)
	var white := Color(0.88, 0.85, 0.74, 0.0)
	for i3 in 11:
		var z2 := lerpf(0.43, 0.25, i3 / 10.0)
		var w2 := lerpf(0.010, 0.022, i3 / 10.0)
		for sx: float in [-1.0, 1.0]:
			var p := Vector3(w2 * sx, -0.070, z2)
			_tri(st, p + Vector3(0, 0, 0.006), p + Vector3(0, 0, -0.006), p + Vector3(0.002 * sx, 0.018, 0), Vector3(sx, 0, 0), white, white, white)
	# Bướu lưng và gai gờ về phía đuôi (cá nhà táng không có vây lưng).
	_fin(st, Vector3(0, 0.090, -0.070), Vector3(0, 0.125, -0.100), Vector3(0, 0.118, -0.150), Vector3(0, 0.095, -0.160),
		Vector3(0, 0.070, -0.175), 0.016, 1.0)
	for i4 in 3:
		var z3 := -0.215 - i4 * 0.045
		var top := section(k, z3).x
		_ball(st, Vector3(0, top - 0.003, z3), Vector3(0.006, 0.010 - i4 * 0.0022, 0.016), Color(0.16, 0.14, 0.14))
	for sx2: float in [-1.0, 1.0]:
		_fin(st, Vector3(0.062 * sx2, -0.066, 0.160), Vector3(0.140 * sx2, -0.100, 0.150), Vector3(0.150 * sx2, -0.140, 0.075),
			Vector3(0.115 * sx2, -0.125, 0.060), Vector3(0.060 * sx2, -0.085, 0.080), 0.012, 0.9)
		_fin(st, Vector3(0.008 * sx2, 0.000, -0.390), Vector3(0.110 * sx2, 0.000, -0.420), Vector3(0.190 * sx2, 0.000, -0.525),
			Vector3(0.095 * sx2, 0.000, -0.495), Vector3(0.000, 0.000, -0.478), 0.012, 1.0)
	_eyes(st, k, 0.185, -0.42, 0.0075)
	# Lỗ thở lệch trái ở chóp đầu.
	_ball(st, surf(k, 0.462, 1.30, -0.002), Vector3(0.012, 0.005, 0.016), Color(0.03, 0.03, 0.03))


static func _humpback_parts(st: SurfaceTool) -> void:
	var k := "humpback"
	_fin(st, Vector3(0, 0.082, -0.130), Vector3(0, 0.122, -0.160), Vector3(0, 0.132, -0.215), Vector3(0, 0.100, -0.205),
		Vector3(0, 0.063, -0.215), 0.012, 1.0)
	for sx: float in [-1.0, 1.0]:
		# Vây ngực rất dài (gần 1/3 thân), mép trước sần.
		_fin(st, Vector3(0.074 * sx, -0.072, 0.225), Vector3(0.245 * sx, -0.115, 0.215), Vector3(0.355 * sx, -0.190, -0.050),
			Vector3(0.200 * sx, -0.135, 0.070), Vector3(0.070 * sx, -0.090, 0.140), 0.013, 0.12)
		for i in 6:
			var u := 0.18 + i * 0.12
			var p := _bez(Vector3(0.074 * sx, -0.072, 0.225), Vector3(0.245 * sx, -0.115, 0.215), Vector3(0.355 * sx, -0.190, -0.050), u)
			_ball(st, p, Vector3.ONE * (0.009 - i * 0.0009), Color(0.62, 0.64, 0.66))
		# Đuôi ngang mép sau răng cưa.
		_fin(st, Vector3(0.008 * sx, 0.000, -0.375), Vector3(0.130 * sx, 0.000, -0.410), Vector3(0.225 * sx, 0.000, -0.540),
			Vector3(0.130 * sx, 0.000, -0.480), Vector3(0.000, 0.000, -0.468), 0.011, 0.9)
		for j in 5:
			var v := 0.15 + j * 0.15
			var q := _bez(Vector3(0.000, 0.000, -0.468), Vector3(0.130 * sx, 0.000, -0.480), Vector3(0.225 * sx, 0.000, -0.540), v)
			_tri(st, q + Vector3(-0.010, 0, 0.004), q + Vector3(0.010, 0, 0.004), q + Vector3(0, 0, -0.008), Vector3.UP, _skin(0.9, 1.0), _skin(0.9, 1.0), _skin(0.9, 1.0))
			_tri(st, q + Vector3(-0.010, -0.001, 0.004), q + Vector3(0.010, -0.001, 0.004), q + Vector3(0, -0.001, -0.008), Vector3.DOWN, _skin(0.0, 1.0), _skin(0.0, 1.0), _skin(0.0, 1.0))
	_eyes(st, k, 0.275, -0.36, 0.0085)
	_mouth(st, k, 0.492, 0.270, 0.05, -0.62, 0.030, 0.0)
	for a: float in [1.40, PI - 1.40]:
		_ball(st, surf(k, 0.345, a, 0.0), Vector3(0.006, 0.006, 0.016), Color(0.03, 0.03, 0.03))


# ---------- Cá đuối manta ----------

## Điểm trên đĩa cánh: u -1..1 (chóp cánh trái .. phải), v 0..1 (mép trước .. mép sau), side +1 lưng -1 bụng.
static func _manta_pt(u: float, v: float, side: float) -> Vector3:
	var au := absf(u)
	var le := 0.27 - 0.33 * pow(au, 1.55)
	var te := -0.27 + 0.21 * pow(au, 0.62) - 0.035 * sin(PI * au)
	if au >= 0.999:
		te = le
	var z := lerpf(le, te, v)
	var chord := maxf(le - te, 0.0)
	var foil := sqrt(maxf(v, 0.0)) * (1.0 - v) * 2.6
	var body := 0.075 * maxf(0.0, 1.0 - pow(au / 0.34, 2.0))
	var th := (chord * 0.055 + body) * foil
	var x := u * 0.62
	var y := -0.02 * au * au + th * side * (1.0 if side > 0.0 else 0.6)
	return Vector3(x, y, z)


static func _manta(st: SurfaceTool) -> void:
	var nu := 36
	var nv := 16
	for side: float in [1.0, -1.0]:
		var k := 1.0 if side > 0.0 else 0.0
		for i in nu:
			# Chia dày về chóp cánh.
			var u0 := sin((i / float(nu) - 0.5) * PI)
			var u1 := sin(((i + 1) / float(nu) - 0.5) * PI)
			for j in nv:
				var v0 := pow(j / float(nv), 1.25)
				var v1 := pow((j + 1) / float(nv), 1.25)
				var a := _manta_pt(u0, v0, side)
				var b := _manta_pt(u1, v0, side)
				var c := _manta_pt(u1, v1, side)
				var d := _manta_pt(u0, v1, side)
				var h := Vector3(0, side, 0)
				var col := _skin(k)
				_tri(st, a, b, c, h, col, col, col)
				_tri(st, a, c, d, h, col, col, col)
	# Hai vây đầu cong như sừng.
	for sx: float in [-1.0, 1.0]:
		_fin(st, Vector3(0.105 * sx, -0.004, 0.245), Vector3(0.150 * sx, -0.012, 0.360), Vector3(0.085 * sx, -0.055, 0.405),
			Vector3(0.075 * sx, -0.020, 0.345), Vector3(0.055 * sx, -0.004, 0.255), 0.012, 0.85)
		_ball(st, Vector3(0.125 * sx, 0.000, 0.245), Vector3(0.006, 0.008, 0.010), Color(0.015, 0.015, 0.018))
	# Miệng rộng giữa hai vây đầu.
	_ball(st, Vector3(0, -0.012, 0.262), Vector3(0.056, 0.012, 0.012), Color(0.05, 0.04, 0.045))
	# Vây lưng nhỏ và đuôi roi.
	_fin(st, Vector3(0, 0.010, -0.215), Vector3(0, 0.040, -0.245), Vector3(0, 0.055, -0.285), Vector3(0, 0.022, -0.265),
		Vector3(0, 0.004, -0.265), 0.006, 1.0)
	var n := 10
	for i2 in n:
		var z0 := lerpf(-0.25, -0.85, i2 / float(n))
		var z1 := lerpf(-0.25, -0.85, (i2 + 1) / float(n))
		var r0 := lerpf(0.016, 0.0015, i2 / float(n))
		var r1 := lerpf(0.016, 0.0015, (i2 + 1) / float(n))
		for s in 6:
			var a0 := TAU * s / 6.0
			var a1 := TAU * (s + 1) / 6.0
			var d0 := Vector3(cos(a0), sin(a0), 0)
			var d1 := Vector3(cos(a1), sin(a1), 0)
			var p := [d0 * r0 + Vector3(0, 0, z0), d0 * r1 + Vector3(0, 0, z1), d1 * r1 + Vector3(0, 0, z1), d1 * r0 + Vector3(0, 0, z0)]
			var cl := _skin(0.95 if sin(a0) > -0.3 else 0.6)
			_tri(st, p[0], p[1], p[2], d0 + d1, cl, cl, cl)
			_tri(st, p[0], p[2], p[3], d0 + d1, cl, cl, cl)
