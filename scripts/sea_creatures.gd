class_name SeaCreatures
extends RefCounted
## Hình các loài sống dưới biển (AH14), dựng bằng code một lần rồi dùng chung: cá nhiều dáng, rùa, cá đuối, sứa,
## bạch tuộc, lươn, cua, tôm hùm, cá cần câu. Con vật nhìn về +Z. Cử động nằm trong shaders/sea_creature.gdshader,
## sea_school.gdshader, jelly.gdshader. Hành vi nằm trong scripts/sea_fauna.gd.

## Dáng cá: hu / hd = nửa cao lưng / bụng, w = nửa ngang, p = chỗ dày nhất (nhỏ = gần đầu), q = độ tù của đầu,
## tail [kiểu, nửa cao], dor / ana = [đầu vây, cuối vây (theo dọc thân 0..1), cao], pec = vây ngực.
const FISH := {
	"disc": {"hu": 0.27, "hd": 0.25, "w": 0.065, "p": 0.80, "q": 0.85, "tail": ["fork", 0.17], "dor": [0.22, 0.92, 0.10], "ana": [0.50, 0.92, 0.09], "pec": 0.13},
	"oval": {"hu": 0.17, "hd": 0.15, "w": 0.075, "p": 0.72, "q": 0.80, "tail": ["fork", 0.16], "dor": [0.26, 0.86, 0.075], "ana": [0.58, 0.86, 0.06], "pec": 0.12},
	"slim": {"hu": 0.095, "hd": 0.10, "w": 0.055, "p": 0.72, "q": 0.95, "tail": ["fork", 0.14], "dor": [0.42, 0.60, 0.055], "ana": [0.68, 0.84, 0.03], "pec": 0.09},
	"tuna": {"hu": 0.13, "hd": 0.13, "w": 0.10, "p": 0.70, "q": 0.90, "tail": ["lunate", 0.20], "dor": [0.32, 0.56, 0.085], "ana": [0.62, 0.72, 0.09], "pec": 0.17},
	"cuda": {"hu": 0.058, "hd": 0.060, "w": 0.045, "p": 0.62, "q": 0.62, "tail": ["fork", 0.12], "dor": [0.70, 0.80, 0.06], "ana": [0.72, 0.82, 0.05], "pec": 0.07},
	"grouper": {"hu": 0.17, "hd": 0.17, "w": 0.115, "p": 0.62, "q": 0.72, "tail": ["round", 0.13], "dor": [0.28, 0.88, 0.085], "ana": [0.66, 0.86, 0.07], "pec": 0.15},
	"lantern": {"hu": 0.13, "hd": 0.14, "w": 0.07, "p": 0.60, "q": 0.66, "tail": ["fork", 0.13], "dor": [0.42, 0.62, 0.07], "ana": [0.62, 0.84, 0.05], "pec": 0.10},
}

static var _m := {}


static func get_mesh(key: String) -> Mesh:
	if _m.has(key):
		return _m[key]
	var m: Mesh
	if FISH.has(key):
		m = _fish(key)
	else:
		match key:
			"turtle": m = _turtle()
			"ray": m = _ray()
			"jelly": m = _jelly()
			"octopus": m = _octopus()
			"eel": m = _eel()
			"crab": m = _crab()
			"lobster": m = _lobster()
			"angler": m = _angler()
	_m[key] = m
	return m


const ALL := ["disc", "oval", "slim", "tuna", "cuda", "grouper", "lantern", "turtle", "ray", "jelly", "octopus", "eel", "crab", "lobster", "angler"]  # no-tr


static func warm_one() -> bool:
	for k: String in ALL:
		if not _m.has(k):
			get_mesh(k)
			return true
	return false


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _end(st: SurfaceTool, grow := 0.4) -> ArrayMesh:
	st.generate_normals()
	st.index()
	var m := st.commit()
	m.custom_aabb = m.get_aabb().grow(grow)
	return m


## Lưới tứ giác từ bảng điểm; mỗi ô [vị trí, màu, uv, uv2].
static func _grid(st: SurfaceTool, g: Array, wrap := false) -> void:
	for i in g.size() - 1:
		var a: Array = g[i]
		var b: Array = g[i + 1]
		var n := a.size() if wrap else a.size() - 1
		for j in n:
			var k := (j + 1) % a.size()
			for v: Array in [a[j], b[j], b[k], a[j], b[k], a[k]]:
				st.set_color(v[1])
				st.set_uv(v[2])
				st.set_uv2(v[3])
				st.add_vertex(v[0])


static func _t(st: SurfaceTool, pts: Array, c: Color, uv := Vector2.ZERO, uv2 := Vector2.ZERO) -> void:
	for p: Vector3 in pts:
		st.set_color(c)
		st.set_uv(uv)
		st.set_uv2(uv2)
		st.add_vertex(p)


## Khối bầu dục; col(d) = màu theo hướng d (vector đơn vị).
static func _ellip(st: SurfaceTool, xf: Transform3D, r: Vector3, col: Callable, lat := 8, lon := 12, uv := Vector2.ZERO, uv2 := Vector2.ZERO) -> void:
	var g: Array = []
	for i in lat + 1:
		var th := PI * i / float(lat)
		var row: Array = []
		for j in lon:
			var ph := TAU * j / float(lon)
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			row.append([xf * (d * r), col.call(d), uv, uv2])
		g.append(row)
	_grid(st, g, true)


## Ống theo đường điểm, bán kính theo từng điểm; w0..w1 = UV.x dọc ống.
static func _pipe(st: SurfaceTool, pts: Array, rs: Array, c0: Color, c1: Color, w0: float, w1: float, ph: float, seg := 6, grp := 0.0, flat := 1.0) -> void:
	var g: Array = []
	var n := pts.size()
	for i in n:
		var t := i / float(n - 1)
		var d: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var x := d.cross(Vector3.UP)
		if x.length() < 0.05:
			x = Vector3.RIGHT
		x = x.normalized()
		var y := x.cross(d)
		var row: Array = []
		for j in seg:
			var a := TAU * j / float(seg)
			row.append([(pts[i] as Vector3) + (x * cos(a) + y * sin(a) * flat) * float(rs[i]), c0.lerp(c1, t), Vector2(lerpf(w0, w1, t), ph), Vector2(grp, 0)])
		g.append(row)
	_grid(st, g, true)


# ---------- Cá ----------

static func _fish(kind: String) -> ArrayMesh:
	var f: Dictionary = FISH[kind]
	var st := _begin()
	var n := 14
	var seg := 12
	var prof := func(t: float) -> float: return pow(maxf(0.0, sin(PI * pow(t, float(f["p"])))), float(f["q"]))
	var zt := func(t: float) -> float: return lerpf(0.5, -0.36, t)
	var g: Array = []
	for i in n + 1:
		var t := i / float(n)
		var k: float = prof.call(t)
		var up := float(f["hu"]) * k + 0.018 * smoothstep(0.0, 0.1, t) + 0.004
		var dn := float(f["hd"]) * k + 0.018 * smoothstep(0.0, 0.1, t) + 0.004
		var w := float(f["w"]) * k + 0.008 * smoothstep(0.0, 0.1, t) + 0.003
		var row: Array = []
		for j in seg:
			var a := TAU * j / float(seg)
			var y := sin(a)
			row.append([Vector3(cos(a) * w, y * (up if y > 0.0 else dn), zt.call(t)), Color.WHITE, Vector2(t * 0.86, y * 0.5 + 0.5), Vector2.ZERO])
		g.append(row)
	_grid(st, g, true)
	var fin := Vector2(1, 0)
	# Đuôi.
	var th := float(f["tail"][1])
	var tk := str(f["tail"][0])
	var root := -0.34
	var tips := {"fork": [-0.58, -0.47], "lunate": [-0.56, -0.41], "round": [-0.50, -0.53]}
	var tz := float(tips[tk][0])
	var mz := float(tips[tk][1])
	for s: float in [1.0, -1.0]:
		_t(st, [Vector3(0, 0.02 * s, root), Vector3(0, th * s, tz), Vector3(0, th * 0.42 * s, lerpf(tz, mz, 0.62))], Color.WHITE, Vector2(0.96, 0.5 + 0.3 * s), fin)
		_t(st, [Vector3(0, 0.02 * s, root), Vector3(0, th * 0.42 * s, lerpf(tz, mz, 0.62)), Vector3(0, 0, mz)], Color.WHITE, Vector2(0.95, 0.5 + 0.1 * s), fin)
		_t(st, [Vector3(0, 0.02 * s, root), Vector3(0, 0, mz), Vector3(0, 0, root)], Color.WHITE, Vector2(0.94, 0.5), fin)
	# Vây lưng, vây hậu môn: dải theo sống lưng.
	for q: Array in [[f["dor"], 1.0, float(f["hu"])], [f["ana"], -1.0, float(f["hd"])]]:
		var t0 := float(q[0][0])
		var t1 := float(q[0][1])
		var hh := float(q[0][2])
		var sg := float(q[1])
		var m := 6
		var prev: Array = []
		for i in m + 1:
			var t := lerpf(t0, t1, i / float(m))
			var y0 := (float(q[2]) * float(prof.call(t)) + 0.012) * sg
			var z0: float = zt.call(t)
			var kh := hh * (sin(PI * pow(i / float(m), 0.55)) * 0.75 + 0.25 * (1.0 - i / float(m))) if i > 0 else 0.0
			var cur := [Vector3(0, y0, z0), Vector3(0, y0 + kh * sg, z0 - 0.05)]
			if not prev.is_empty():
				var uv := Vector2(t * 0.86, 0.5 + 0.5 * sg)
				_t(st, [prev[0], prev[1], cur[1], prev[0], cur[1], cur[0]], Color.WHITE, uv, fin)
			prev = cur
	# Vây ngực, vây bụng.
	var pc := float(f["pec"])
	for sx: float in [1.0, -1.0]:
		var tp := 0.30
		var wx := float(f["w"]) * float(prof.call(tp))
		var b := Vector3(wx * 0.92 * sx, -float(f["hd"]) * 0.22, zt.call(tp))
		_t(st, [b + Vector3(0, 0.025, 0), b + Vector3(pc * 0.62 * sx, -0.02, -pc * 0.80), b + Vector3(pc * 0.30 * sx, -0.05, -pc)], Color.WHITE, Vector2(0.3, 0.45), fin)
		_t(st, [b + Vector3(0, 0.025, 0), b + Vector3(pc * 0.30 * sx, -0.05, -pc), b + Vector3(0, -0.02, -0.02)], Color.WHITE, Vector2(0.3, 0.42), fin)
		var vb := Vector3(wx * 0.35 * sx, -float(f["hd"]) * float(prof.call(0.36)) * 0.95, zt.call(0.36))
		_t(st, [vb, vb + Vector3(0.02 * sx, -pc * 0.45, -pc * 0.6), vb + Vector3(0, 0, -pc * 0.5)], Color.WHITE, Vector2(0.36, 0.1), fin)
		# Mắt.
		var te := 0.125 if kind != "cuda" else 0.17
		var er := 0.030 if kind != "lantern" else 0.055
		var ez: float = zt.call(te)
		var ey := float(f["hu"]) * float(prof.call(te)) * 0.30
		var ex := (float(f["w"]) * float(prof.call(te)) + 0.011) * 0.97
		for i in 8:
			var a0 := TAU * i / 8.0
			var a1 := TAU * (i + 1) / 8.0
			var c := Vector3((ex + 0.007) * sx, ey, ez)
			var o0 := Vector3(0.0, sin(a0), cos(a0)) * er
			var o1 := Vector3(0.0, sin(a1), cos(a1)) * er
			_t(st, [c, c + o0 - Vector3(0.006 * sx, 0, 0), c + o1 - Vector3(0.006 * sx, 0, 0)], Color.WHITE, Vector2(te, 0.6), Vector2(0, 0.5))
			_t(st, [c + Vector3(0.003 * sx, 0, 0), c + o0 * 0.55 + Vector3(0.002 * sx, 0, 0), c + o1 * 0.55 + Vector3(0.002 * sx, 0, 0)], Color.WHITE, Vector2(te, 0.6), Vector2(0, 1.0))
	return _end(st, 0.2)


# ---------- Rùa biển (mai dài ~1 m) ----------

static func _turtle() -> ArrayMesh:
	var st := _begin()
	var shell := func(x: float, z: float) -> Color:
		# Vảy mai: năm tấm giữa, hai hàng bên; ranh giới sáng, giữa sẫm có vân toả.
		var cz := absf(fposmod(z * 5.0 + 0.5, 1.0) - 0.5)
		var cx := absf(absf(x) - 0.13)
		var edge := minf(cx * 5.0, cz * 1.6)
		var c := Color(0.30, 0.21, 0.11).lerp(Color(0.52, 0.36, 0.17), 0.5 + 0.5 * sin(x * 60.0 + z * 38.0))
		return Color(0.66, 0.56, 0.32).lerp(c, smoothstep(0.03, 0.12, edge))
	var rim := func(z: float) -> float:
		# Mai hình tim: rộng ở vai, nhọn về đuôi.
		var t := clampf((0.50 - z) / 1.0, 0.0, 1.0)
		return 0.40 * pow(maxf(0.0, sin(PI * pow(t, 0.72))), 0.62)
	var n := 16
	var m := 14
	for side: float in [1.0, -1.0]:
		var g: Array = []
		for i in n + 1:
			var z := lerpf(0.5, -0.5, i / float(n))
			var r: float = rim.call(z)
			var row: Array = []
			for j in m + 1:
				var u := lerpf(-1.0, 1.0, j / float(m))
				var x := u * r
				var d := sqrt(maxf(0.0, 1.0 - u * u))
				var arch := sin(PI * clampf(i / float(n), 0.02, 0.98))
				var y := (0.17 * d * pow(arch, 0.6) if side > 0.0 else -0.075 * pow(d, 0.5) * pow(arch, 0.5))
				var c: Color = shell.call(x, z) if side > 0.0 else Color(0.80, 0.74, 0.54)
				row.append([Vector3(x, y, z), c, Vector2.ZERO, Vector2.ZERO])
			g.append(row)
		_grid(st, g)
	var skin := func(d: Vector3) -> Color:
		var s := 0.5 + 0.5 * sin(d.x * 21.0) * sin(d.z * 19.0 + 1.0)
		return Color(0.74, 0.68, 0.50) if d.y < -0.25 else Color(0.32, 0.30, 0.18).lerp(Color(0.62, 0.56, 0.36), smoothstep(0.62, 0.9, s))
	_ellip(st, Transform3D(Basis(), Vector3(0, 0.005, 0.52)), Vector3(0.085, 0.07, 0.13), skin)
	_ellip(st, Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 0.025, 0.69)), Vector3(0.078, 0.072, 0.115), skin, 10, 14)
	for sx: float in [1.0, -1.0]:
		_ellip(st, Transform3D(Basis(), Vector3(0.062 * sx, 0.045, 0.735)), Vector3(0.016, 0.019, 0.019), func(_d: Vector3) -> Color: return Color(0.02, 0.02, 0.02), 5, 7)
		_flipper(st, Vector3(0.24 * sx, 0.0, 0.32), Vector3(0.60 * sx, 0.0, -0.10), Vector3(0.0, 0.0, 0.15), -0.26, sx, 1.0)
		_flipper(st, Vector3(0.18 * sx, -0.01, -0.36), Vector3(0.20 * sx, 0.0, -0.20), Vector3(0.0, 0.0, 0.11), -0.04, sx, 0.0)
	_pipe(st, [Vector3(0, -0.02, -0.46), Vector3(0, -0.03, -0.56)], [0.03, 0.006], Color(0.42, 0.38, 0.24), Color(0.5, 0.46, 0.3), 0, 0, 0)
	return _end(st)


## Vây rùa: bản dẹt cong về sau, dày giữa, mép mỏng.
static func _flipper(st: SurfaceTool, root: Vector3, out: Vector3, chord: Vector3, sweep: float, sx: float, grp: float) -> void:
	var n := 8
	for face: float in [1.0, -1.0]:
		var g: Array = []
		for i in n + 1:
			var t := i / float(n)
			var c := root + out * t + Vector3(0, 0, sweep * t * t)
			var wd := (1.0 - 0.75 * t * t) * (1.0 if i < n else 0.25)
			var row: Array = []
			for j in 5:
				var u := j / 4.0 - 0.5
				var y := face * 0.022 * (1.0 - 4.0 * u * u) * (1.0 - 0.6 * t)
				var scale := 0.5 + 0.5 * sin(t * 26.0) * sin(u * 16.0)
				var col := Color(0.31, 0.29, 0.17).lerp(Color(0.66, 0.60, 0.40), smoothstep(0.66, 0.9, scale)) if face > 0.0 else Color(0.72, 0.66, 0.48)
				row.append([c + chord * u * wd * 1.25 + Vector3(0, y, 0), col, Vector2(t, 0.0), Vector2(grp, sx)])
			g.append(row)
		_grid(st, g)


# ---------- Cá đuối cát (rộng ~1,1 m) ----------

static func _ray() -> ArrayMesh:
	var st := _begin()
	var n := 12
	var m := 16
	for face: float in [1.0, -1.0]:
		var g: Array = []
		for i in n + 1:
			var t := i / float(n)
			var z := lerpf(0.46, -0.42, t)
			# Hình thoi tròn góc: rộng nhất hơi sau vai.
			var half := 0.56 * pow(maxf(0.0, sin(PI * pow(t, 0.86))), 0.85)
			var row: Array = []
			for j in m + 1:
				var u := lerpf(-1.0, 1.0, j / float(m))
				var x := u * half
				var hump := exp(-(x * x) / 0.018 - pow(z - 0.08, 2.0) / 0.07) * 0.085 + 0.012 * (1.0 - u * u)
				var y := hump if face > 0.0 else -0.012 * (1.0 - u * u)
				var spot := 0.5 + 0.5 * sin(x * 47.0 + sin(z * 21.0) * 2.0) * sin(z * 43.0 + 2.0)
				var c := Color(0.52, 0.44, 0.30).lerp(Color(0.30, 0.42, 0.62), smoothstep(0.80, 0.93, spot)) if face > 0.0 else Color(0.90, 0.88, 0.82)
				row.append([Vector3(x, y, z), c, Vector2(absf(x) / 0.56, 0.0), Vector2.ZERO])
			g.append(row)
		_grid(st, g)
	for sx: float in [1.0, -1.0]:
		_ellip(st, Transform3D(Basis(), Vector3(0.062 * sx, 0.088, 0.20)), Vector3(0.022, 0.024, 0.032), func(d: Vector3) -> Color: return Color(0.03, 0.03, 0.03) if d.x * sx > 0.35 else Color(0.50, 0.43, 0.30), 6, 8)
	# Đuôi roi có ngạnh.
	var pts: Array = []
	var rs: Array = []
	for i in 9:
		var t2 := i / 8.0
		pts.append(Vector3(0, 0.012, lerpf(-0.36, -1.25, t2)))
		rs.append(lerpf(0.030, 0.004, t2))
	_pipe(st, pts, rs, Color(0.46, 0.39, 0.27), Color(0.30, 0.25, 0.18), 0.0, 0.0, 0.0, 6, 1.0)
	_t(st, [Vector3(0, 0.03, -0.62), Vector3(0.006, 0.045, -0.78), Vector3(0, 0.02, -0.66)], Color(0.86, 0.82, 0.70), Vector2.ZERO, Vector2(1, 0))
	return _end(st)


# ---------- Sứa (chuông bán kính ~0,5) ----------

static func _jelly() -> ArrayMesh:
	var st := _begin()
	var n := 9
	var seg := 20
	var g: Array = []
	for i in n + 1:
		var th := PI * 0.56 * i / float(n)
		var row: Array = []
		for j in seg:
			var a := TAU * j / float(seg)
			var rib := 1.0 + 0.035 * cos(a * 10.0) * i / float(n)
			var k := 0.78 + 0.22 * absf(cos(a * 5.0))
			row.append([Vector3(cos(a) * sin(th) * 0.5 * rib, cos(th) * 0.42, sin(a) * sin(th) * 0.5 * rib), Color(k, k, k, 1.0), Vector2.ZERO, Vector2.ZERO])
		g.append(row)
	_grid(st, g, true)
	# Bốn thuỳ trong chuông.
	for q in 4:
		var a2 := TAU * q / 4.0
		_ellip(st, Transform3D(Basis(), Vector3(cos(a2) * 0.16, 0.20, sin(a2) * 0.16)), Vector3(0.10, 0.06, 0.10), func(_d: Vector3) -> Color: return Color(1.15, 0.9, 1.1, 1.0), 5, 8)
	# Tay miệng và xúc tu.
	for q2 in 5:
		var a3 := TAU * q2 / 5.0
		var pts: Array = []
		var rs: Array = []
		for i in 8:
			var t := i / 7.0
			pts.append(Vector3(cos(a3 + t) * (0.10 - 0.03 * t), 0.16 - t * 1.15, sin(a3 + t) * (0.10 - 0.03 * t)))
			rs.append(lerpf(0.045, 0.012, t))
		_pipe(st, pts, rs, Color(1.0, 0.95, 1.0, 0.95), Color(1.0, 1.0, 1.0, 0.5), 0.02, 0.8, q2 * 0.2, 5, 0.0, 0.35)
	for q3 in 18:
		var a4 := TAU * q3 / 18.0
		var p2: Array = []
		var r2: Array = []
		for i in 9:
			var t2 := i / 8.0
			p2.append(Vector3(cos(a4) * 0.47, -0.07 - t2 * (1.3 + 0.4 * sin(q3 * 2.0)), sin(a4) * 0.47))
			r2.append(0.008)
		_pipe(st, p2, r2, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), 0.02, 1.0, q3 * 0.13, 3)
	return _end(st, 1.2)


# ---------- Bạch tuộc (sải vòi ~1 m) ----------

static func _octopus() -> ArrayMesh:
	var st := _begin()
	var skin := func(d: Vector3) -> Color:
		var n := 0.5 + 0.5 * sin(d.x * 17.0 + d.y * 11.0) * sin(d.z * 15.0 - d.y * 9.0)
		return Color(0.56, 0.32, 0.22).lerp(Color(0.40, 0.22, 0.17), n)
	# Đầu áo: túi nghiêng về sau; mắt trên gò.
	_ellip(st, Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0, 0.24, -0.13)), Vector3(0.135, 0.20, 0.13), skin, 10, 14)
	_ellip(st, Transform3D(Basis(), Vector3(0, 0.13, 0.0)), Vector3(0.12, 0.095, 0.12), skin, 8, 12)
	for sx: float in [1.0, -1.0]:
		_ellip(st, Transform3D(Basis(), Vector3(0.078 * sx, 0.205, 0.035)), Vector3(0.036, 0.040, 0.040), func(d: Vector3) -> Color:
			return Color(0.03, 0.03, 0.03) if absf(d.y) < 0.28 and d.x * sx > 0.45 else (Color(0.80, 0.66, 0.36) if d.x * sx > 0.3 else Color(0.50, 0.29, 0.21)), 8, 10)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var d0 := Vector3(sin(a), 0, cos(a))
		var side := Vector3(d0.z, 0, -d0.x) * (1.0 if i % 2 == 0 else -1.0)
		var pts: Array = []
		var rs: Array = []
		for k in 13:
			var t := k / 12.0
			var curl := side * (0.10 * sin(t * 4.2) + 0.12 * t * t)
			var y := 0.105 * (1.0 - t) * (1.0 - t) + 0.022 + 0.03 * sin(t * 9.0 + i) * t
			pts.append(d0 * (0.07 + 0.47 * t) + curl + Vector3(0, y, 0))
			rs.append(lerpf(0.050, 0.006, pow(t, 0.7)))
		_pipe(st, pts, rs, Color(0.50, 0.29, 0.21), Color(0.62, 0.40, 0.30), 0.02, 1.0, i / 8.0, 7)
		# Giác bám: hàng chấm nhạt mặt dưới vòi.
		for k2 in range(2, 12):
			var p: Vector3 = pts[k2]
			_ellip(st, Transform3D(Basis(), p + side * float(rs[k2]) * 0.75 - Vector3(0, float(rs[k2]) * 0.4, 0)), Vector3.ONE * float(rs[k2]) * 0.36, func(_d: Vector3) -> Color: return Color(0.88, 0.76, 0.66), 4, 5, Vector2(lerpf(0.02, 1.0, k2 / 12.0), i / 8.0))
	return _end(st, 0.6)


# ---------- Lươn biển: phần thân thò ra khỏi hang, gốc ở z = 0, đầu ở z = 1 ----------

static func _eel() -> ArrayMesh:
	var st := _begin()
	var n := 18
	var seg := 10
	var g: Array = []
	for i in n + 1:
		var t := i / float(n)
		var r := lerpf(0.062, 0.074, smoothstep(0.4, 0.86, t)) * (1.0 - 0.72 * smoothstep(0.88, 1.0, t))
		var row: Array = []
		for j in seg:
			var a := TAU * j / float(seg)
			var sp := 0.5 + 0.5 * sin(t * 62.0 + sin(a * 2.0) * 2.4) * sin(a * 3.0 + t * 17.0)
			var c := Color(0.34, 0.33, 0.13).lerp(Color(0.72, 0.62, 0.26), smoothstep(0.55, 0.8, sp))
			row.append([Vector3(cos(a) * r * 0.72, sin(a) * r * (1.0 + 0.25 * smoothstep(0.7, 0.86, t) * (1.0 - smoothstep(0.9, 1.0, t))), t), c, Vector2(t, 0), Vector2.ZERO])
		g.append(row)
	_grid(st, g, true)
	# Vây lưng chạy dọc.
	for i in 14:
		var t0 := i / 16.0
		var t1 := (i + 1) / 16.0
		for v: Array in [[Vector3(0, 0.060, t0), t0], [Vector3(0, 0.105, t0), t0], [Vector3(0, 0.105, t1), t1], [Vector3(0, 0.060, t0), t0], [Vector3(0, 0.105, t1), t1], [Vector3(0, 0.060, t1), t1]]:
			st.set_color(Color(0.50, 0.46, 0.18))
			st.set_uv(Vector2(float(v[1]), 0))
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(v[0])
	# Hàm dưới há, lưỡi hàm có răng; mắt.
	_ellip(st, Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0, -0.052, 0.925)), Vector3(0.036, 0.018, 0.085), func(d: Vector3) -> Color: return Color(0.72, 0.50, 0.46) if d.y > 0.2 else Color(0.46, 0.42, 0.18), 6, 10, Vector2(0.95, 0))
	for sx: float in [1.0, -1.0]:
		_ellip(st, Transform3D(Basis(), Vector3(0.036 * sx, 0.030, 0.925)), Vector3(0.010, 0.014, 0.014), func(d: Vector3) -> Color: return Color(0.02, 0.02, 0.02) if d.x * sx > 0.75 else Color(0.90, 0.88, 0.70), 6, 8, Vector2(0.93, 0))
		for k in 5:
			var z := 0.90 + k * 0.018
			_t(st, [Vector3(0.024 * sx, -0.048, z), Vector3(0.024 * sx, -0.048, z + 0.008), Vector3(0.022 * sx, -0.028, z + 0.004)], Color(0.95, 0.94, 0.88), Vector2(0.95, 0))
	return _end(st)


# ---------- Cua (mai rộng ~0,28 m) ----------

static func _crab() -> ArrayMesh:
	var st := _begin()
	var top := func(d: Vector3) -> Color:
		var n := 0.5 + 0.5 * sin(d.x * 13.0) * sin(d.z * 11.0)
		return Color(0.80, 0.66, 0.50) if d.y < -0.1 else Color(0.62, 0.22, 0.12).lerp(Color(0.44, 0.14, 0.09), n)
	_ellip(st, Transform3D(Basis(), Vector3(0, 0.085, 0)), Vector3(0.145, 0.052, 0.105), top, 9, 16)
	var leg := Color(0.58, 0.22, 0.12)
	var tip := Color(0.22, 0.10, 0.08)
	for sx: float in [1.0, -1.0]:
		for i in 4:
			var z := 0.045 - i * 0.042
			var sp := (i - 1.2) * -0.055
			var ph := i * 0.25 + (0.5 if sx > 0.0 else 0.0)
			_pipe(st, [Vector3(0.115 * sx, 0.08, z), Vector3(0.20 * sx, 0.135, z + sp * 0.6), Vector3(0.27 * sx, 0.085, z + sp), Vector3(0.315 * sx, 0.0, z + sp * 1.25)],
				[0.015, 0.014, 0.010, 0.003], leg, tip, 0.05, 1.0, ph, 5)
		# Càng: khuỷu gập ra trước, hai ngón.
		_pipe(st, [Vector3(0.10 * sx, 0.08, 0.07), Vector3(0.19 * sx, 0.09, 0.11), Vector3(0.17 * sx, 0.09, 0.19)], [0.016, 0.022, 0.018], leg, leg, 0, 0, 0, 6)
		_ellip(st, Transform3D(Basis(Vector3.UP, -0.55 * sx), Vector3(0.135 * sx, 0.09, 0.225)), Vector3(0.034, 0.030, 0.056), top, 7, 10)
		_pipe(st, [Vector3(0.125 * sx, 0.098, 0.26), Vector3(0.095 * sx, 0.100, 0.30), Vector3(0.055 * sx, 0.092, 0.315)], [0.017, 0.012, 0.003], leg, tip, 0, 0, 0, 5)
		_pipe(st, [Vector3(0.105 * sx, 0.080, 0.255), Vector3(0.075 * sx, 0.078, 0.285), Vector3(0.050 * sx, 0.084, 0.305)], [0.012, 0.009, 0.003], leg, tip, 0, 0, 0, 5)
		_pipe(st, [Vector3(0.035 * sx, 0.10, 0.092), Vector3(0.040 * sx, 0.135, 0.108)], [0.006, 0.006], leg, leg, 0, 0, 0, 4)
		_ellip(st, Transform3D(Basis(), Vector3(0.040 * sx, 0.142, 0.109)), Vector3.ONE * 0.011, func(_d: Vector3) -> Color: return Color(0.02, 0.02, 0.02), 5, 6)
	return _end(st, 0.1)


# ---------- Tôm hùm (dài ~0,5 m chưa kể râu) ----------

static func _lobster() -> ArrayMesh:
	var st := _begin()
	var c0 := Color(0.52, 0.17, 0.11)
	var c1 := Color(0.34, 0.10, 0.09)
	var sk := func(d: Vector3) -> Color: return (c0 if d.y > -0.2 else Color(0.70, 0.46, 0.32)).lerp(c1, 0.5 + 0.5 * sin(d.z * 9.0) * sin(d.x * 7.0))
	_ellip(st, Transform3D(Basis(), Vector3(0, 0.075, 0.08)), Vector3(0.050, 0.050, 0.13), sk, 9, 12)
	for i in 6:
		# Bụng sáu đốt gối nhau, quặp dần xuống.
		var t := i / 5.0
		_ellip(st, Transform3D(Basis(Vector3.RIGHT, -0.15 - t * 0.35), Vector3(0, 0.072 - 0.028 * t * t, -0.055 - i * 0.043)), Vector3(0.045 - 0.010 * t, 0.040 - 0.010 * t, 0.034), sk, 6, 10)
	for k in 5:
		var a := (k - 2) * 0.42
		var d := Vector3(sin(a), -0.05, -cos(a))
		var b := Vector3(0, 0.040, -0.285)
		var s := Vector3(d.z, 0, -d.x) * 0.020
		_t(st, [b, b + d * 0.085 + s, b + d * 0.095, b, b + d * 0.095, b + d * 0.085 - s], c0.lerp(c1, 0.3 * absf(k - 2)))
	for sx: float in [1.0, -1.0]:
		for i in 4:
			var z := 0.13 - i * 0.040
			_pipe(st, [Vector3(0.040 * sx, 0.055, z), Vector3(0.095 * sx, 0.095, z + 0.012 - i * 0.012), Vector3(0.135 * sx, 0.045, z + 0.02 - i * 0.02), Vector3(0.150 * sx, 0.0, z + 0.022 - i * 0.024)],
				[0.008, 0.008, 0.006, 0.002], c0, Color(0.62, 0.34, 0.20), 0.05, 1.0, i * 0.25 + (0.5 if sx > 0.0 else 0.0), 5)
		_pipe(st, [Vector3(0.035 * sx, 0.065, 0.17), Vector3(0.095 * sx, 0.060, 0.215), Vector3(0.090 * sx, 0.058, 0.265)], [0.012, 0.014, 0.014], c0, c0, 0, 0, 0, 6)
		_ellip(st, Transform3D(Basis(Vector3.UP, -0.12 * sx), Vector3(0.082 * sx, 0.060, 0.315)), Vector3(0.030, 0.019, 0.062), sk, 7, 10)
		_pipe(st, [Vector3(0.092 * sx, 0.060, 0.36), Vector3(0.090 * sx, 0.060, 0.405), Vector3(0.072 * sx, 0.060, 0.435)], [0.015, 0.011, 0.003], c0, c1, 0, 0, 0, 5)
		_pipe(st, [Vector3(0.062 * sx, 0.060, 0.355), Vector3(0.056 * sx, 0.060, 0.395), Vector3(0.064 * sx, 0.060, 0.425)], [0.010, 0.007, 0.002], c0, c1, 0, 0, 0, 5)
		var an: Array = []
		var ar: Array = []
		for q in 9:
			var t2 := q / 8.0
			an.append(Vector3((0.016 + 0.26 * t2) * sx, 0.095 + 0.16 * sin(t2 * 2.2), 0.20 + 0.10 * t2 - 0.46 * t2 * t2))
			ar.append(lerpf(0.0045, 0.001, t2))
		_pipe(st, an, ar, Color(0.62, 0.22, 0.14), Color(0.74, 0.34, 0.20), 0, 0, 0, 4)
		_ellip(st, Transform3D(Basis(), Vector3(0.020 * sx, 0.102, 0.195)), Vector3.ONE * 0.009, func(_d: Vector3) -> Color: return Color(0.02, 0.02, 0.02), 5, 6)
	return _end(st, 0.1)


# ---------- Cá cần câu vùng tối (dài ~1). Màu thật (mode 2), a = 0 ở chỗ phát sáng ----------

static func _angler() -> ArrayMesh:
	var st := _begin()
	var skin := func(d: Vector3) -> Color:
		var n := 0.5 + 0.5 * sin(d.x * 12.0 + d.y * 9.0) * sin(d.z * 14.0)
		return Color(0.15, 0.11, 0.10).lerp(Color(0.26, 0.19, 0.16), n)
	_ellip(st, Transform3D(Basis(), Vector3(0, 0, 0.08)), Vector3(0.23, 0.27, 0.33), skin, 12, 16)
	_ellip(st, Transform3D(Basis(), Vector3(0, 0.0, -0.24)), Vector3(0.10, 0.13, 0.22), skin, 8, 12)
	# Miệng: khoang tối, hàm dưới trề, răng dài.
	_ellip(st, Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.055, 0.315)), Vector3(0.175, 0.085, 0.115), func(_d: Vector3) -> Color: return Color(0.05, 0.015, 0.02), 8, 14)
	_ellip(st, Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, -0.150, 0.300)), Vector3(0.185, 0.045, 0.155), skin, 6, 14)
	for i in 13:
		var a := lerpf(-1.15, 1.15, i / 12.0)
		var p := Vector3(sin(a) * 0.170, -0.122, 0.300 + cos(a) * 0.140)
		var h := 0.075 if i % 2 == 0 else 0.045
		_t(st, [p + Vector3(cos(a) * 0.010, 0, 0), p - Vector3(cos(a) * 0.010, 0, 0), p + Vector3(-sin(a) * 0.02, h, -0.012)], Color(0.86, 0.84, 0.74))
		var q := Vector3(sin(a) * 0.160, 0.010, 0.290 + cos(a) * 0.125)
		_t(st, [q + Vector3(cos(a) * 0.009, 0, 0), q - Vector3(cos(a) * 0.009, 0, 0), q + Vector3(-sin(a) * 0.015, -h * 0.8, 0.0)], Color(0.84, 0.82, 0.72))
	for sx: float in [1.0, -1.0]:
		_ellip(st, Transform3D(Basis(), Vector3(0.145 * sx, 0.115, 0.27)), Vector3.ONE * 0.026, func(d: Vector3) -> Color: return Color(0.02, 0.02, 0.03) if d.x * sx > 0.5 else Color(0.46, 0.52, 0.50), 6, 8)
		_t(st, [Vector3(0.20 * sx, -0.03, -0.02), Vector3(0.33 * sx, 0.02, -0.12), Vector3(0.30 * sx, -0.09, -0.14)], Color(0.22, 0.16, 0.14), Vector2(0.5, 0))
	for s: float in [1.0, -1.0]:
		_t(st, [Vector3(0, 0.03 * s, -0.42), Vector3(0, 0.15 * s, -0.60), Vector3(0, 0, -0.62)], Color(0.20, 0.15, 0.13), Vector2.ZERO, Vector2(1, 0))
		_t(st, [Vector3(0, 0.03 * s, -0.42), Vector3(0, 0, -0.62), Vector3(0, 0, -0.42)], Color(0.20, 0.15, 0.13), Vector2.ZERO, Vector2(1, 0))
	_t(st, [Vector3(0, 0.22, -0.12), Vector3(0, 0.26, -0.26), Vector3(0, 0.10, -0.32)], Color(0.22, 0.16, 0.14))
	# Cần câu và mồi sáng.
	_pipe(st, [Vector3(0, 0.25, 0.14), Vector3(0, 0.44, 0.24), Vector3(0, 0.47, 0.42), Vector3(0, 0.36, 0.54)], [0.014, 0.010, 0.007, 0.005], Color(0.24, 0.18, 0.16), Color(0.34, 0.28, 0.26), 0, 0, 0, 5)
	_ellip(st, Transform3D(Basis(), Vector3(0, 0.335, 0.555)), Vector3.ONE * 0.036, func(_d: Vector3) -> Color: return Color(0.62, 1.0, 0.92, 0.0), 7, 9)
	return _end(st)
