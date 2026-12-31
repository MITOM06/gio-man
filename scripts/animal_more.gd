class_name AnimalMore
extends RefCounted
## AT1.10: hình các loài thêm sau (tuần lộc, sói, gấu trắng, cáo, thỏ). Dùng chung khối dựng của Animal; phần 1–4 là chân,
## 5 là đầu cổ, 6 là đuôi (shaders/animal.gdshader).

const NONE := Color(-1, 0, 0)
const EYE := Color(0.03, 0.03, 0.03)


## Thân liền một khối: rings = [[tâm, bán trục ngang, bán trục đứng]] từ đầu này sang đầu kia, nối trơn bằng đường cong,
## hai đầu khép tròn. Khác với ghép nhiều khối elip: không có ngấn ở chỗ hai khối cắt nhau.
static func _loft(st: SurfaceTool, rings: Array, col: Color, under := NONE, part := 0, piv := Vector2.ZERO, sides := 12, sub := 4) -> void:
	var pts: Array = []
	var n := rings.size()
	var at := func(i: int) -> Array: return rings[clampi(i, 0, n - 1)]
	for i in n - 1:
		for k in sub:
			pts.append(_mix(at.call(i - 1), at.call(i), at.call(i + 1), at.call(i + 2), float(k) / sub))
	pts.append(rings[n - 1])
	var grid: Array = []
	var m := pts.size()
	for i in m:
		var ax: Vector3 = ((pts[mini(i + 1, m - 1)][0] as Vector3) - (pts[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var right := Vector3.RIGHT
		var up := ax.cross(right).normalized()
		if up.y < 0.0 or (absf(up.y) < 0.05 and up.z > 0.0):
			up = -up
		var row: Array = []
		for j in sides + 1:
			var u := TAU * j / sides
			var c := col
			if under.r >= 0.0:
				c = col.lerp(under, smoothstep(-0.25, -0.8, sin(u)))
			row.append([(pts[i][0] as Vector3) + right * cos(u) * float(pts[i][1]) + up * sin(u) * float(pts[i][2]), c])
		grid.append(row)
	for i in m - 1:
		for j in sides:
			for k: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				var a := i + k.x
				var b := j + k.y
				var du: Vector3 = (grid[a][(b + 1) % sides][0] as Vector3) - (grid[a][(b - 1 + sides) % sides][0] as Vector3)
				var dv: Vector3 = (grid[mini(a + 1, m - 1)][b][0] as Vector3) - (grid[maxi(a - 1, 0)][b][0] as Vector3)
				var nn := du.cross(dv).normalized()
				if nn.dot((grid[a][b][0] as Vector3) - (pts[a][0] as Vector3)) < 0.0:
					nn = -nn
				Animal._vert(st, grid[a][b][0], nn, grid[a][b][1], part, piv)


static func _mix(a: Array, b: Array, c: Array, d: Array, t: float) -> Array:
	return [(b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t),
		maxf(0.002, cubic_interpolate(b[1], c[1], a[1], d[1], t)), maxf(0.002, cubic_interpolate(b[2], c[2], a[2], d[2], t))]


## Bốn chân có khớp: hip = độ cao háng, f / b = z chân trước / sau, w = nửa khoảng cách, r = bán kính đùi, thin = cổ chân,
## paw = bàn chân (0 = móng guốc). Chân sau gập khuỷu ra sau như thú thật.
static func _jointed(st: SurfaceTool, hip: float, f: float, b: float, w: float, r: float, thin: float, col: Color, end: Color, paw: float) -> void:
	for s: Array in [[1, -1.0, f, false], [2, 1.0, f, false], [3, -1.0, b, true], [4, 1.0, b, true]]:
		var x: float = w * float(s[1])
		var z: float = s[2]
		var piv := Vector2(hip, z)
		var back: bool = s[3]
		var knee := -0.10 * hip if back else 0.015 * hip
		var foot_h := maxf(paw * 0.55, hip * 0.07)
		var rings: Array = [[Vector3(x * 0.92, hip * 1.16, z), r * 0.55, r * 0.75], [Vector3(x, hip * 0.92, z + (0.03 * hip if back else 0.0)), r * 0.95, r * 1.35],
			[Vector3(x, hip * 0.68, z + (0.01 * hip if back else 0.0)), r * 0.72, r * (1.05 if back else 0.85)],
			[Vector3(x, hip * 0.42, z + knee), thin * 1.25, thin * 1.45], [Vector3(x, hip * 0.22, z + knee * 0.55), thin, thin * 1.05],
			[Vector3(x, foot_h, z), thin * 1.05, thin * 1.1]]
		_loft(st, rings, col, NONE, int(s[0]), piv, 8, 2)
		if paw > 0.0:
			Animal._ell(st, Vector3(x, foot_h * 0.62, z + paw * 0.35), Vector3(paw * 0.62, foot_h * 0.62, paw), end, int(s[0]), piv, Basis.IDENTITY, NONE, 5, 8)
		else:
			Animal._limb(st, Vector3(x, foot_h * 1.1, z), Vector3(x, 0.0, z + 0.015), thin * 1.1, thin * 1.35, end, int(s[0]), piv, 7)


static func _ear(st: SurfaceTool, at: Vector3, tip: Vector3, wide: float, thick: float, col: Color, inner: Color, np: Vector2) -> void:
	var m := at.lerp(tip, 0.45)
	_loft(st, [[at, wide * 0.8, thick], [m, wide, thick], [at.lerp(tip, 0.8), wide * 0.5, thick * 0.7], [tip, wide * 0.08, thick * 0.3]], col, NONE, 5, np, 7, 2)
	Animal._ell(st, m + Vector3(0, 0, thick * 0.75), Vector3(wide * 0.6, at.distance_to(tip) * 0.32, thick * 0.4), inner, 5, np, Basis.IDENTITY, NONE, 4, 6)


static func reindeer(st: SurfaceTool) -> void:
	var coat := Color(0.41, 0.34, 0.28)
	var pale := Color(0.78, 0.75, 0.69)
	var hoof := Color(0.10, 0.09, 0.08)
	_loft(st, [[Vector3(0, 1.04, -0.64), 0.03, 0.05], [Vector3(0, 1.02, -0.57), 0.15, 0.19], [Vector3(0, 0.99, -0.36), 0.205, 0.255],
		[Vector3(0, 0.95, -0.02), 0.235, 0.275], [Vector3(0, 0.98, 0.32), 0.205, 0.28], [Vector3(0, 1.05, 0.52), 0.12, 0.20], [Vector3(0, 1.08, 0.60), 0.03, 0.06]], coat, pale, 0, Vector2.ZERO, 14)
	_jointed(st, 0.84, 0.34, -0.42, 0.13, 0.092, 0.030, coat.darkened(0.22), hoof, 0.0)
	# Cổ to có bờm lông trắng rủ dưới họng, đầu đưa ngang.
	var np := Vector2(1.08, 0.40)
	_loft(st, [[Vector3(0, 1.04, 0.34), 0.10, 0.18], [Vector3(0, 1.13, 0.50), 0.125, 0.21], [Vector3(0, 1.26, 0.66), 0.095, 0.15], [Vector3(0, 1.36, 0.76), 0.07, 0.10]], pale, pale.lightened(0.15), 5, np, 11, 3)
	Animal._ell(st, Vector3(0, 1.02, 0.62), Vector3(0.07, 0.17, 0.08), pale.lightened(0.1), 5, np, Basis(Vector3.RIGHT, -0.2), NONE, 6, 8)
	_loft(st, [[Vector3(0, 1.41, 0.66), 0.03, 0.04], [Vector3(0, 1.40, 0.74), 0.088, 0.10], [Vector3(0, 1.36, 0.86), 0.082, 0.095], [Vector3(0, 1.30, 0.99), 0.055, 0.066],
		[Vector3(0, 1.255, 1.09), 0.052, 0.055], [Vector3(0, 1.24, 1.13), 0.02, 0.025]], coat, coat.lightened(0.2), 5, np, 11, 3)
	Animal._ell(st, Vector3(0, 1.262, 1.125), Vector3(0.035, 0.024, 0.02), hoof, 5, np, Basis.IDENTITY, NONE, 4, 7)
	for sx: float in [-1.0, 1.0]:
		_ear(st, Vector3(0.075 * sx, 1.44, 0.72), Vector3(0.20 * sx, 1.49, 0.69), 0.034, 0.018, coat, pale, np)
		Animal._ell(st, Vector3(0.074 * sx, 1.395, 0.87), Vector3(0.014, 0.017, 0.018), EYE, 5, np, Basis.IDENTITY, NONE, 4, 6)
		# Gạc cong ra sau rồi vòng ra trước, có nhánh.
		var ant := Color(0.56, 0.47, 0.37)
		var a := Vector3(0.045 * sx, 1.47, 0.74)
		var b := Vector3(0.17 * sx, 1.68, 0.58)
		var c := Vector3(0.28 * sx, 1.98, 0.56)
		var d := Vector3(0.25 * sx, 2.20, 0.74)
		_loft(st, [[a, 0.026, 0.026], [b, 0.021, 0.021], [c, 0.017, 0.017], [d, 0.008, 0.008]], ant, NONE, 5, np, 6, 4)
		Animal._limb(st, a.lerp(b, 0.25), a + Vector3(0.03 * sx, 0.10, 0.22), 0.017, 0.007, ant, 5, np, 5)
		Animal._limb(st, c, c + Vector3(0.03 * sx, 0.14, -0.13), 0.014, 0.005, ant, 5, np, 5)
		Animal._limb(st, d, d + Vector3(-0.07 * sx, 0.10, 0.08), 0.009, 0.004, ant, 5, np, 5)
		Animal._limb(st, c.lerp(d, 0.5), c.lerp(d, 0.5) + Vector3(0.06 * sx, 0.13, 0.03), 0.012, 0.005, ant, 5, np, 5)
	Animal._ell(st, Vector3(0, 1.02, -0.64), Vector3(0.045, 0.085, 0.04), pale, 6, Vector2(1.06, -0.58), Basis(Vector3.RIGHT, 0.4), NONE, 5, 7)


## Thú săn bốn chân kiểu chó: sói (k = 1) và cáo (k nhỏ, đuôi to, tai to).
static func canine(st: SurfaceTool, k: float, coat: Color, belly: Color, dark: Color, bushy: float) -> void:
	var r := func(y: float, z: float, rx: float, ry: float) -> Array: return [Vector3(0, y, z) * k, rx * k, ry * k]
	_loft(st, [r.call(0.66, -0.52, 0.02, 0.03), r.call(0.64, -0.46, 0.085, 0.11), r.call(0.62, -0.30, 0.115, 0.145), r.call(0.635, -0.08, 0.110, 0.135),
		r.call(0.61, 0.14, 0.135, 0.185), r.call(0.63, 0.30, 0.125, 0.185), r.call(0.67, 0.42, 0.07, 0.11), r.call(0.68, 0.47, 0.015, 0.03)], coat, belly, 0, Vector2.ZERO, 14)
	_jointed(st, 0.56 * k, 0.25 * k, -0.37 * k, 0.088 * k, 0.062 * k, 0.024 * k, coat.lerp(dark, 0.08), coat.lerp(dark, 0.35), 0.048 * k)
	var np := Vector2(0.72, 0.30) * k
	# Cổ dày lông nối thẳng lên đầu; mõm thuôn, có má.
	_loft(st, [r.call(0.66, 0.22, 0.10, 0.15), r.call(0.72, 0.36, 0.125, 0.165), r.call(0.80, 0.48, 0.105, 0.135), r.call(0.870, 0.57, 0.100, 0.098),
		r.call(0.872, 0.64, 0.090, 0.082), r.call(0.838, 0.695, 0.052, 0.054), r.call(0.824, 0.77, 0.040, 0.041), r.call(0.820, 0.805, 0.024, 0.026)], coat, belly, 5, np, 12, 3)
	Animal._ell(st, Vector3(0, 0.836, 0.812) * k, Vector3(0.017, 0.014, 0.014) * k, EYE, 5, np, Basis.IDENTITY, NONE, 4, 7)
	var ear := 0.095 + 0.035 * clampf(bushy - 1.0, 0.0, 1.0) * 2.0
	for sx: float in [-1.0, 1.0]:
		_ear(st, Vector3(0.054 * sx, 0.930, 0.565) * k, Vector3(0.070 * sx, 0.940 + ear, 0.555) * k, 0.034 * k, 0.014 * k, coat.lerp(dark, 0.35), belly.darkened(0.25), np)
		Animal._ell(st, Vector3(0.056 * sx, 0.890, 0.682) * k, Vector3(0.009, 0.009, 0.011) * k, EYE, 5, np, Basis.IDENTITY, NONE, 4, 6)
	var tp := Vector2(0.66, -0.46) * k
	var tip := belly if bushy > 1.2 else coat.lerp(dark, 0.7)
	var q := func(y: float, z: float, w: float) -> Array: return [Vector3(0, y, z) * k, w * k * bushy, w * k * bushy]
	_loft(st, [q.call(0.67, -0.44, 0.022), q.call(0.62, -0.55, 0.040), q.call(0.51, -0.66, 0.056), q.call(0.40, -0.75, 0.056)], coat, belly, 6, tp, 9, 3)
	_loft(st, [q.call(0.40, -0.75, 0.056), q.call(0.32, -0.81, 0.040), q.call(0.26, -0.85, 0.008)], tip, NONE, 6, tp, 9, 3)


static func bear(st: SurfaceTool) -> void:
	var fur := Color(0.86, 0.83, 0.74)
	var shade := Color(0.74, 0.70, 0.60)
	var dark := Color(0.09, 0.08, 0.08)
	_loft(st, [[Vector3(0, 0.98, -1.02), 0.05, 0.07], [Vector3(0, 1.00, -0.92), 0.28, 0.32], [Vector3(0, 1.00, -0.62), 0.42, 0.46], [Vector3(0, 0.96, -0.20), 0.45, 0.47],
		[Vector3(0, 0.97, 0.22), 0.41, 0.44], [Vector3(0, 1.03, 0.58), 0.35, 0.42], [Vector3(0, 1.07, 0.84), 0.22, 0.28], [Vector3(0, 1.08, 0.94), 0.04, 0.06]], fur, shade, 0, Vector2.ZERO, 16)
	_jointed(st, 0.78, 0.55, -0.62, 0.25, 0.185, 0.115, fur, fur.darkened(0.06), 0.17)
	# Cổ dài, đầu nhỏ thuôn, mõm đen.
	var np := Vector2(1.12, 0.74)
	_loft(st, [[Vector3(0, 1.05, 0.60), 0.26, 0.32], [Vector3(0, 1.12, 0.86), 0.225, 0.27], [Vector3(0, 1.18, 1.08), 0.180, 0.205], [Vector3(0, 1.21, 1.25), 0.165, 0.165],
		[Vector3(0, 1.18, 1.36), 0.145, 0.140], [Vector3(0, 1.135, 1.46), 0.098, 0.100], [Vector3(0, 1.12, 1.57), 0.084, 0.080], [Vector3(0, 1.115, 1.60), 0.03, 0.03]], fur, shade, 5, np, 14)
	Animal._ell(st, Vector3(0, 1.155, 1.592), Vector3(0.044, 0.030, 0.026), dark, 5, np, Basis.IDENTITY, NONE, 5, 8)
	Animal._ell(st, Vector3(0, 1.085, 1.555), Vector3(0.066, 0.007, 0.05), dark, 5, np, Basis.IDENTITY, NONE, 4, 8)
	for sx: float in [-1.0, 1.0]:
		_ear(st, Vector3(0.115 * sx, 1.31, 1.19), Vector3(0.140 * sx, 1.41, 1.18), 0.050, 0.024, fur, shade.darkened(0.2), np)
		Animal._ell(st, Vector3(0.098 * sx, 1.262, 1.385), Vector3(0.015, 0.016, 0.018), EYE, 5, np, Basis.IDENTITY, NONE, 4, 6)
	Animal._ell(st, Vector3(0, 1.02, -1.0), Vector3(0.06, 0.08, 0.05), fur, 6, Vector2(1.05, -0.94), Basis.IDENTITY, NONE, 5, 7)


static func hare(st: SurfaceTool, white: bool) -> void:
	var coat := Color(0.86, 0.85, 0.82) if white else Color(0.46, 0.37, 0.27)
	var belly := Color(0.92, 0.91, 0.88) if white else Color(0.78, 0.72, 0.62)
	_loft(st, [[Vector3(0, 0.13, -0.235), 0.012, 0.015], [Vector3(0, 0.145, -0.20), 0.062, 0.075], [Vector3(0, 0.165, -0.11), 0.088, 0.108], [Vector3(0, 0.165, 0.0), 0.075, 0.088],
		[Vector3(0, 0.175, 0.08), 0.052, 0.064], [Vector3(0, 0.19, 0.13), 0.015, 0.02]], coat, belly, 0, Vector2.ZERO, 12, 3)
	var np := Vector2(0.22, 0.09)
	# Đùi sau to, bàn chân sau dài; chân trước mảnh.
	for s: Array in [[1, -1.0], [2, 1.0]]:
		var x := 0.034 * float(s[1])
		_loft(st, [[Vector3(x, 0.17, 0.065), 0.018, 0.024], [Vector3(x, 0.09, 0.075), 0.013, 0.015], [Vector3(x, 0.02, 0.08), 0.011, 0.012]], coat, NONE, int(s[0]), Vector2(0.15, 0.07), 7, 2)
		Animal._ell(st, Vector3(x, 0.012, 0.092), Vector3(0.013, 0.012, 0.024), belly, int(s[0]), Vector2(0.15, 0.07), Basis.IDENTITY, NONE, 4, 6)
	for s: Array in [[3, -1.0], [4, 1.0]]:
		var x := 0.062 * float(s[1])
		Animal._ell(st, Vector3(x, 0.115, -0.115), Vector3(0.036, 0.078, 0.078), coat, int(s[0]), Vector2(0.14, -0.12), Basis(Vector3.RIGHT, 0.3), NONE, 7, 9)
		Animal._ell(st, Vector3(x, 0.018, -0.085), Vector3(0.019, 0.018, 0.072), belly, int(s[0]), Vector2(0.14, -0.12), Basis.IDENTITY, NONE, 5, 8)
	_loft(st, [[Vector3(0, 0.19, 0.06), 0.038, 0.048], [Vector3(0, 0.235, 0.105), 0.044, 0.050], [Vector3(0, 0.262, 0.145), 0.045, 0.047], [Vector3(0, 0.250, 0.19), 0.030, 0.034],
		[Vector3(0, 0.242, 0.215), 0.010, 0.012]], coat, belly, 5, np, 10, 3)
	Animal._ell(st, Vector3(0, 0.250, 0.218), Vector3(0.007, 0.005, 0.005), Color(0.45, 0.30, 0.28), 5, np, Basis.IDENTITY, NONE, 4, 6)
	for sx: float in [-1.0, 1.0]:
		_loft(st, [[Vector3(0.020 * sx, 0.295, 0.125), 0.010, 0.008], [Vector3(0.026 * sx, 0.340, 0.108), 0.017, 0.009], [Vector3(0.032 * sx, 0.395, 0.090), 0.014, 0.007], [Vector3(0.034 * sx, 0.425, 0.082), 0.008, 0.005]], coat, NONE, 5, np, 7, 2)
		_loft(st, [[Vector3(0.034 * sx, 0.423, 0.082), 0.0085, 0.0055], [Vector3(0.035 * sx, 0.445, 0.076), 0.003, 0.003]], Color(0.12, 0.10, 0.09), NONE, 5, np, 7, 2)
		Animal._ell(st, Vector3(0.040 * sx, 0.270, 0.158), Vector3(0.006, 0.009, 0.009), EYE, 5, np, Basis.IDENTITY, NONE, 4, 6)
	Animal._ell(st, Vector3(0, 0.17, -0.235), Vector3(0.026, 0.030, 0.024), belly, 6, Vector2(0.18, -0.20), Basis.IDENTITY, NONE, 5, 7)
