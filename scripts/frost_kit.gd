class_name FrostKit
## AT4.4: hình của tàu kẹt băng — vỏ tàu cong liền một mạch, gờ tuyết, buồm rách bằng vải thật, băng nhũ mọc thành cụm,
## ụ tuyết. Chỉ có hình, không va chạm: frost.gd vẫn giữ mọi khối chặn người và lối đi như cũ.
## Mọi hàm ghi thẳng vào GeoKit.Batch; toạ độ cục bộ của tàu (+Z = mũi, mặt băng y = 0).

static var _mats := {}


static func _mk(key: String, path: String, params: Dictionary) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("noise", ShipBuilder._noise_tex())
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	_mats[key] = m
	return m


static func wood(key: String, tint: Vector3, snow := 0.35, plank := 0.27, rime := 1.0) -> ShaderMaterial:
	return _mk("wood_" + key, "res://shaders/frost_wood.gdshader", {"tint": tint, "snow": snow, "plank_w": plank, "rime": rime,
		"board_a": load("res://assets/ship/board_albedo.jpg"), "board_n": load("res://assets/ship/board_normal.jpg")})


static func hull() -> ShaderMaterial:
	return wood("hull", Vector3(0.38, 0.29, 0.215))


static func hull2() -> ShaderMaterial:
	return wood("hull2", Vector3(0.43, 0.33, 0.245))


static func inner() -> ShaderMaterial:
	return wood("inner", Vector3(0.34, 0.265, 0.20), 0.15, 0.24, 0.45)


static func wale() -> ShaderMaterial:
	return wood("wale", Vector3(0.235, 0.18, 0.14), 0.45, 0.24, 0.7)


static func deck() -> ShaderMaterial:
	return wood("deck", Vector3(0.47, 0.41, 0.34), 0.60, 0.17, 0.3)


static func ice() -> ShaderMaterial:
	return _mk("ice", "res://shaders/frost_ice.gdshader", {"snow": 0.0, "deep": Vector3(0.30, 0.45, 0.54), "pale": Vector3(0.62, 0.73, 0.79)})


static func floe() -> ShaderMaterial:
	return _mk("floe", "res://shaders/frost_ice.gdshader", {"snow": 1.0})


static func snow() -> ShaderMaterial:
	return _mk("snow", "res://shaders/frost_snow.gdshader", {"snow_c": load("res://assets/nature/ground/snow_c.webp")})


static func cloth() -> ShaderMaterial:
	return _mk("cloth", "res://shaders/frost_cloth.gdshader", {
		"cloth_a": load("res://assets/ship/canvas_albedo.jpg"), "cloth_n": load("res://assets/ship/canvas_normal.jpg")})


# ---------- Lưới ----------

static func put(b: GeoKit.Batch, mat: Material, src: Array, xf := Transform3D.IDENTITY) -> void:
	b._add("p%d" % mat.get_instance_id(), mat, src, xf, 0)


## Lưới nu x nv điểm (nối theo hàng) thành tam giác, pháp tuyến mượt. pts[i * nv + j]; loop = khép vòng theo j.
static func grid(b: GeoKit.Batch, mat: Material, pts: PackedVector3Array, uvs: PackedVector2Array, uv2s: PackedVector2Array, nu: int, nv: int, loop := false) -> void:
	var nrm := PackedVector3Array()
	nrm.resize(nu * nv)
	for i in nu:
		for j in nv:
			var jp := (j - 1 + nv - 1) % (nv - 1) if loop else maxi(j - 1, 0)
			var jn := (j + 1) % (nv - 1) if loop else mini(j + 1, nv - 1)
			var du := pts[mini(i + 1, nu - 1) * nv + j] - pts[maxi(i - 1, 0) * nv + j]
			var dv := pts[i * nv + jn] - pts[i * nv + jp]
			nrm[i * nv + j] = du.cross(dv).normalized()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var t2 := PackedVector2Array()
	for i in nu - 1:
		for j in nv - 1:
			var a := i * nv + j
			for k: int in [a, a + 1, a + nv, a + nv, a + 1, a + nv + 1]:
				v.append(pts[k])
				n.append(nrm[k])
				t.append(uvs[k])
				t2.append(uv2s[k])
	put(b, mat, [v, n, t, t2])


static func wob(x: float, seed_v := 0.0) -> float:
	return 0.5 + 0.25 * sin(x * 1.0 + seed_v) + 0.15 * sin(x * 2.7 + seed_v * 2.1 + 1.0) + 0.10 * sin(x * 6.1 + seed_v * 3.3 + 2.0)


# ---------- Vỏ tàu ----------

## Mặt ngoài vỏ so với đường mạn ở độ cao y (h = mặt boong): đáy thu vào, hông phình, be gió thu nhẹ.
static func bulge(y: float, h: float) -> float:
	var k := y / h
	return lerpf(-0.08, 0.20, smoothstep(-0.12, 0.55, k)) - 0.10 * smoothstep(0.85, 1.35, k)


static func side_x(z: float, y: float, L: float, w: float, h: float) -> float:
	return Frost._hw(z, L, w) + bulge(y, h)


## Sống mũi ở độ cao y (khớp Frost._bow).
static func stem_z(y: float, L: float, h: float, th: float) -> float:
	var z := L * 0.5
	if y < h * 0.4:
		return z + lerpf(0.15, 0.55, clampf((y + 0.5) / (h * 0.4 + 0.5), 0.0, 1.0))
	if y < h * 0.85:
		return z + lerpf(0.55, 1.05, (y - h * 0.4) / (h * 0.45))
	return z + lerpf(1.05, 1.45, clampf((y - h * 0.85) / (th - h * 0.85), 0.0, 1.0))


## Một đoạn vỏ từ z0 tới z1, cao bot .. top(z). inside: mặt trong (thụt vào bằng bề dày vỏ).
static func skin(b: GeoKit.Batch, s: float, z0: float, z1: float, L: float, w: float, h: float, bot: float, top: Callable, inside: bool) -> void:
	var nu := maxi(2, ceili((z1 - z0) / 0.7) + 1)
	var nv := 6 if inside else 11
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	var f := PackedVector2Array()
	for i in nu:
		var z := lerpf(z0, z1, i / float(nu - 1))
		var tz: float = top.call(z)
		for j in nv:
			var y := lerpf(bot, tz, j / float(nv - 1))
			var x := side_x(z, y, L, w, h)
			if inside:
				x -= 0.40 if y < h else 0.42
			p.append(Vector3(s * x, y, z))
			t.append(Vector2(z, y - maxf(tz - h - 1.0, 0.0) * clampf(y / (h + 1.0), 0.0, 1.0)))      # mạch ván cong theo mép mạn
			f.append(Vector2(1, 0))
	grid(b, inner() if inside else hull(), p, t, f, nu, nv)


## Má mũi: từ mép vỏ cuối cùng khép vào sống mũi.
static func cheek(b: GeoKit.Batch, s: float, L: float, w: float, h: float, th: float) -> void:
	var nu := 6
	var nv := 11
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	var f := PackedVector2Array()
	for i in nu:
		var k := i / float(nu - 1)
		for j in nv:
			var y := lerpf(-0.5, th, j / float(nv - 1))
			var q := cheek_at(k, y, L, w, h, th)
			p.append(Vector3(s * q.x, y, q.y))
			t.append(Vector2(q.y, y - (th - h - 1.0) * clampf(y / (h + 1.0), 0.0, 1.0)))
			f.append(Vector2(1, 0))
	grid(b, hull(), p, t, f, nu, nv)


## (x, z) trên má mũi: k = 0 ở mép vỏ, 1 ở sống mũi.
static func cheek_at(k: float, y: float, L: float, w: float, h: float, th: float) -> Vector2:
	var x0 := side_x(L * 0.5, y, L, w, h)
	var zs := stem_z(y, L, h, th)
	return Vector2(lerpf(x0, 0.13, k + 0.16 * sin(k * PI) * 0.4), lerpf(L * 0.5, zs, k))


## Thanh chạy dọc mạn (đai gỗ, tay vịn, gờ tuyết). off / y theo z; sec: danh sách (ra ngoài, lên) tính từ tâm.
## bow: chạy tiếp ôm má mũi tới sống mũi.
static func rail(b: GeoKit.Batch, mat: Material, s: float, z0: float, z1: float, L: float, w: float, h: float, off: float, yf: Callable, sec: Callable, sharp: bool, bow := false, th := 0.0) -> void:
	var path: Array[Vector3] = []
	var outs: Array[Vector3] = []
	var n := maxi(1, ceili((z1 - z0) / 0.7))
	for i in n + 1:
		var z := lerpf(z0, z1, i / float(n))
		var y: float = yf.call(z)
		path.append(Vector3(s * (Frost._hw(z, L, w) + off), y, z))
	if bow:
		var ye: float = yf.call(L * 0.5)
		for i in 5:
			var k := (i + 1) / 5.0
			var q := cheek_at(k, ye, L, w, h, th)
			path.append(Vector3(s * maxf(q.x + off - bulge(ye, h), 0.05), ye, q.y))
	for i in path.size():
		var d := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		outs.append(Vector3(d.z, 0, -d.x).normalized() * s)
	extrude(b, mat, path, outs, sec, sharp)


## Kéo một mặt cắt dọc theo đường gấp khúc. sec.call(i, z) -> PackedVector2Array.
static func extrude(b: GeoKit.Batch, mat: Material, path: Array[Vector3], outs: Array[Vector3], sec: Callable, sharp: bool) -> void:
	var nu := path.size()
	var rows: Array = []
	for i in nu:
		rows.append(sec.call(i, path[i].z + path[i].x * 0.37))
	var nv: int = (rows[0] as PackedVector2Array).size()
	var at := 0.0
	var dist := PackedFloat32Array()
	for i in nu:
		if i > 0:
			at += path[i].distance_to(path[i - 1])
		dist.append(at)
	var parts: Array = []
	if sharp:
		for j in nv - 1:
			parts.append([j, j + 1])
	else:
		parts.append(range(nv))
	for pr: Array in parts:
		var p := PackedVector3Array()
		var t := PackedVector2Array()
		var f := PackedVector2Array()
		for i in nu:
			var row: PackedVector2Array = rows[i]
			for j: int in pr:
				p.append(path[i] + outs[i] * row[j].x + Vector3(0, row[j].y, 0))
				t.append(Vector2(dist[i], j * 0.21))
				f.append(Vector2(1, 0))
		grid(b, mat, p, t, f, nu, pr.size())


static func rect(wd: float, ht: float) -> Callable:
	var r := PackedVector2Array([Vector2(-wd, -ht) * 0.5, Vector2(wd, -ht) * 0.5, Vector2(wd, ht) * 0.5, Vector2(-wd, ht) * 0.5, Vector2(-wd, -ht) * 0.5])
	return func(_i: int, _z: float) -> PackedVector2Array: return r


## Gờ tuyết: vòm thấp, chỗ dày chỗ mỏng, có chỗ gió thổi trơ gỗ.
static func snow_cap(wd: float, ht: float, seed_v: float) -> Callable:
	return func(_i: int, z: float) -> PackedVector2Array:
		var k := clampf(wob(z * 1.3, seed_v) * 1.7 - 0.35, 0.0, 1.3)
		var e := wd * 0.5 * (0.62 + 0.5 * minf(k, 1.0))
		var r := PackedVector2Array()
		for j in 6:
			var a := PI * j / 5.0
			r.append(Vector2(-cos(a) * e, sin(a) * ht * k - 0.02))
		return r


# ---------- Băng nhũ ----------

static var _cone: Array = []

static func icicle(b: GeoKit.Batch, p: Vector3, length: float, r: float) -> void:
	if _cone.is_empty():
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var t := PackedVector2Array()
		var ring := [[0.0, 1.0], [0.35, 0.60], [1.0, 0.0]]
		for q in ring.size() - 1:
			for k in 5:
				var a0 := TAU * k / 5.0
				var a1 := TAU * (k + 1) / 5.0
				var c := [[ring[q], a0], [ring[q], a1], [ring[q + 1], a0], [ring[q + 1], a0], [ring[q], a1], [ring[q + 1], a1]]
				for e: Array in c:
					var d := Vector3(cos(float(e[1])), 0, sin(float(e[1])))
					v.append(d * float(e[0][1]) - Vector3(0, float(e[0][0]), 0))
					n.append(d)
					t.append(Vector2.ZERO)
		_cone = [v, n, t]
	put(b, ice(), _cone, Transform3D(Basis.from_scale(Vector3(r, length, r)), p))


## Hàng băng nhũ dọc một mép: mọc thành cụm, cụm dài cụm ngắn, nhiều chỗ trống.
static func fringe(b: GeoKit.Batch, a: Vector3, c: Vector3, most: float, seed_v: float) -> void:
	var len := a.distance_to(c)
	var x := 0.0
	var i := 0
	while x < len:
		var h := fposmod(sin((x + seed_v) * 91.7 + i) * 4375.5, 1.0)
		var k := clampf(wob((x + seed_v * 5.0) * 0.9, seed_v) * 1.9 - 0.75, 0.0, 1.0)
		if k > 0.02:
			var l := (0.05 + most * k * k * (0.25 + 0.75 * h * h))
			icicle(b, a.lerp(c, x / len) + Vector3(0, 0.02, 0), l, 0.016 + 0.030 * sqrt(l))
		x += lerpf(0.42, 0.13, k) * (0.7 + 0.6 * h)
		i += 1


# ---------- Tuyết ----------

## Ụ tuyết: vòm thoải mép lượn, rộng wid x dep, cao hgt.
static func mound(b: GeoKit.Batch, at: Vector3, wid: float, hgt: float, dep: float, seed_v: int) -> void:
	var nu := 15
	var nv := 7
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	for i in nu:
		var a := TAU * i / float(nu - 1)
		var sd := float(seed_v) * 1.7
		var r := 0.86 + 0.13 * sin(a * 2.0 + sd) + 0.09 * sin(a * 3.0 + sd * 2.0) + 0.05 * sin(a * 5.0 + sd * 3.0)
		for j in nv:
			var k := j / float(nv - 1)
			var rr := r * (1.0 - k)
			var y := hgt * (1.0 - pow(1.0 - k, 2.2)) * (1.0 + 0.10 * sin(a * 2.0 + k * 4.0 + sd) * (1.0 - k))
			var lee := 0.16 * k * k * wid      # đỉnh lệch theo gió
			p.append(at + Vector3(cos(a) * rr * wid * 0.56 + lee, y - 0.03, sin(a) * rr * dep * 0.56))
			t.append(Vector2.ZERO)
	grid(b, snow(), p, t, t, nu, nv)


## Tuyết ùn dọc chân mạn: ngoài mặt băng (inside = false) hoặc trên boong tựa vào be gió (inside = true).
## skips: [[mạn, z0, z1]] chỗ phải để trống.
static func drift(b: GeoKit.Batch, s: float, z0: float, z1: float, L: float, w: float, h: float, inside: bool, wid: float, hgt: float, skips: Array, seed_v: float) -> void:
	var n := ceili((z1 - z0) / 0.6) + 1
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	for i in n:
		var z := lerpf(z0, z1, i / float(n - 1))
		var k := clampf(wob(z * 0.55, seed_v) * 1.5 - 0.12, 0.0, 1.25) * smoothstep(0.0, 1.5, minf(z - z0, z1 - z) + 0.15)
		for g: Array in skips:
			if float(g[0]) == s:
				k *= smoothstep(0.1, 1.4, maxf(float(g[1]) - z, z - float(g[2])))
		var x0 := side_x(z, 0.3, L, w, h) - 0.05 if not inside else Frost._hw(z, L, w) - 0.26
		var wd := wid * (0.35 + 0.65 * k) * minf(k * 4.0, 1.0)
		for j in 6:
			var q := j / 5.0
			var y := hgt * k * pow(1.0 - q, 1.7) * (1.0 + 0.2 * sin(z * 1.9 + q * 3.0)) - 0.03
			var x := x0 + wd * q if not inside else maxf(x0 - wd * q, 0.0)
			p.append(Vector3(s * x, y + (h if inside else 0.0), z))
			t.append(Vector2.ZERO)
	grid(b, snow(), p, t, t, n, 6)


## Vết nứt trên mặt băng từ `a` toả ra theo hướng yaw.
static func crack(b: GeoKit.Batch, a: Vector3, yaw: float, length: float, seed_v: int, gy: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var n := int(length / 0.55) + 2
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	var at := a
	for i in n:
		var k := i / float(n - 1)
		var d := Vector3(sin(yaw), 0, cos(yaw))
		var side := Vector3(d.z, 0, -d.x)
		var wd := lerpf(0.055, 0.012, k) * rng.randf_range(0.4, 1.5)
		for e: float in [-1.0, 1.0]:
			var q := at + side * wd * e
			q.y = float(gy.call(q.x, q.z)) + 0.02
			p.append(q)
			t.append(Vector2.ZERO)
		yaw += rng.randf_range(-0.42, 0.42)
		at += d * length / float(n - 1)
	grid(b, _crack_mat(), p, t, t, n, 2)


static func _crack_mat() -> Material:
	return _mk("crack", "res://shaders/frost_ice.gdshader", {"snow": 0.0, "deep": Vector3(0.05, 0.14, 0.21), "pale": Vector3(0.16, 0.30, 0.39)})


# ---------- Buồm ----------

## Buồm rách treo dưới xà l -> r: nhiều khổ vải dính nhau ở trên, toạc rời ở dưới, dài ngắn khác nhau.
static func torn_sail(b: GeoKit.Batch, sm: GeoKit.Batch, l: Vector3, r: Vector3, drop: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var span := l.distance_to(r)
	var x := 0.15
	var nv := 9
	while x < span - 0.2:
		var wd := minf(rng.randf_range(0.7, 2.3), span - 0.15 - x)
		if span - 0.15 - x - wd < 0.5:
			wd = span - 0.15 - x
		var nu := maxi(3, ceili(wd / 0.28) + 1)
		var edge := minf(x, span - x - wd)
		var full := 0.30 + 0.70 * wob(x * 0.6, float(seed_v)) + (0.22 if edge < 0.6 else 0.0)      # dây viền giữ hai mép buồm
		if rng.randf() < 0.22:
			full = rng.randf_range(0.10, 0.25)
		var la := drop * clampf(full + rng.randf_range(-0.12, 0.12), 0.08, 1.0) + 0.5
		var lb := drop * clampf(full + rng.randf_range(-0.12, 0.12), 0.08, 1.0) + 0.5
		var off := rng.randf_range(-0.28, 0.28)
		var turn := rng.randf_range(-0.30, 0.30)
		var ph := rng.randf() * TAU
		var sd := rng.randf() * 9.0
		var p := PackedVector3Array()
		var t := PackedVector2Array()
		var f := PackedVector2Array()
		for i in nu:
			var q := i / float(nu - 1)
			var top := l.lerp(r, (x + wd * q) / span)
			var ln := lerpf(la, lb, q) - 0.25 * drop * 0.3 * sin(q * PI)
			for j in nv:
				var v := j / float(nv - 1)
				var dn := ln * v
				# nếp vải: căng ở xà, càng xuống càng cuộn và xoắn, mép co lại
				var fold := (sin((x + wd * q) * 3.1 + ph + v * 1.3) * 0.16 + sin((x + wd * q) * 7.3 + ph) * 0.05) * minf(v * 1.6, 1.0)
				var sw := (off + (q - 0.5) * wd * turn) * v * v * minf(ln, 3.0) * 0.5
				var pinch := (0.5 - q) * wd * 0.20 * v * v
				p.append(top + Vector3(pinch, -0.12 - dn, 0.14 + fold + sw))
				t.append(Vector2(x + wd * q, dn))
				f.append(Vector2(ln - dn, sd))
		grid(b, cloth(), p, t, f, nu, nv)
		for i in range(0, nu, 2):
			if rng.randf() < 0.45:
				icicle(sm, p[i * nv + nv - 1] + Vector3(0, 0.42, 0), rng.randf_range(0.25, 0.75), 0.028)
		x += wd


## Buồm cuốn bó dưới xà: một bó vải liền, thắt lại ở từng dây buộc, chỗ phình chỗ xẹp.
static func furled(b: GeoKit.Batch, sm: GeoKit.Batch, rope: Material, l: Vector3, r: Vector3, seed_v: int) -> void:
	var span := l.distance_to(r)
	var n := ceili(span / 0.18) + 1
	var nv := 10
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	var f := PackedVector2Array()
	for i in n:
		var k := i / float(n - 1)
		var x := k * span
		var tie := absf(sin(x * PI / 0.95))
		var mid := 1.0 - 0.45 * absf(k - 0.5) * 2.0
		var rad := (0.10 + 0.17 * sqrt(tie)) * (0.75 + 0.5 * wob(x * 1.1, float(seed_v))) * (0.7 + 0.6 * mid)
		var c := l.lerp(r, k) + Vector3(0, -0.10 - rad * 0.75, 0.05)
		for j in nv:
			var a := TAU * j / float(nv - 1)
			var rr := rad * (1.0 + 0.13 * sin(a * 3.0 + x * 2.0) + 0.07 * sin(a * 5.0 - x * 3.0))
			p.append(c + Vector3(0, sin(a) * rr, cos(a) * rr))
			t.append(Vector2(x, 1.0 + j * 0.2))
			f.append(Vector2(3.0, float(seed_v) * 0.7))
	grid(b, cloth(), p, t, f, n, nv, true)
	var x2 := 0.95
	while x2 < span - 0.3:
		var c2 := l.lerp(r, x2 / span) + Vector3(0, -0.06, 0.03)
		sm.cyl(rope, c2 + Vector3(-0.025, 0, 0), c2 + Vector3(0.025, 0, 0), 0.23, 0.23, 9, false)
		x2 += 0.95
	fringe(sm, l + Vector3(0.2, -0.42, 0.05), r + Vector3(-0.2, -0.42, 0.05), 0.55, float(seed_v))


## Tấm buồm vắt qua be gió, đuôi thõng ngoài mạn.
static func draped(b: GeoKit.Batch, s: float, zc: float, wid: float, drop: float, L: float, w: float, h: float, top: float) -> void:
	var nu := 17
	var prof := [Vector2(-1.25, -0.98), Vector2(-0.75, -0.80), Vector2(-0.42, -0.30), Vector2(-0.34, 0.10), Vector2(-0.10, 0.22), Vector2(0.16, 0.16), Vector2(0.26, -0.10)]
	var tail := 7
	var nv := prof.size() + tail
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	var f := PackedVector2Array()
	for i in nu:
		var q := i / float(nu - 1)
		var z := zc + (q - 0.5) * wid
		var ln := drop * (0.35 + 0.65 * wob(z * 1.7, 2.0)) + 0.35
		var hw := Frost._hw(z, L, w)
		var run := 0.0
		var prev := Vector2.ZERO
		for j in nv:
			var c: Vector2
			if j < prof.size():
				c = prof[j]
				c.y += 0.05 * sin(z * 5.0 + j)
			else:
				var k := (j - prof.size() + 1) / float(tail)
				c = Vector2(0.30 + 0.05 * sin(z * 4.1 + k * 2.0) + 0.05 * k, -0.10 - ln * k)
			if j > 0:
				run += c.distance_to(prev)
			prev = c
			p.append(Vector3(s * (hw + c.x), top + c.y, z + 0.10 * sin(j * 0.8 + q * 6.0) * (0.3 if j < prof.size() else 1.0)))
			t.append(Vector2(z, 1.0 + run))
			f.append(Vector2(maxf(0.0, (nv - 1 - j) * ln / tail) + (0.35 if j < nv - 1 else 0.0), 4.0))
	grid(b, cloth(), p, t, f, nu, nv)


## Mảnh buồm rơi nhàu trên mặt băng: nếp gồ ghề, mép lem nhem.
static func crumple(b: GeoKit.Batch, xf: Transform3D, wid: float, dep: float, seed_v: int) -> void:
	var nu := 15
	var nv := 11
	var sd := float(seed_v) * 2.3
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	var f := PackedVector2Array()
	for i in nu:
		for j in nv:
			var x := (i / float(nu - 1) - 0.5) * wid
			var z := (j / float(nv - 1) - 0.5) * dep
			var edge := minf(wid * 0.5 - absf(x), dep * 0.5 - absf(z))
			var y := (0.10 * absf(sin(x * 3.1 + z * 1.4 + sd)) + 0.08 * absf(sin(z * 4.3 - x * 1.1 + sd))) * smoothstep(0.0, 0.5, edge)
			p.append(xf * Vector3(x + 0.12 * sin(z * 3.0 + sd), y + 0.01, z + 0.12 * sin(x * 2.6 + sd)))
			t.append(Vector2(x + 5.0, z + 3.0))
			f.append(Vector2(edge * 1.3 + 0.25, sd))
	grid(b, cloth(), p, t, f, nu, nv)
