class_name RareLoot
extends RefCounted
## Hình các món đồ hiếm, huyền thoại trộm được trong nhà (AQ1, scripts/burglary.gd): gốc ở mặt bàn, cỡ thật.


static func _gold() -> Material:
	return HallKit.mt("gold")


static func _gem(b: GeoKit.Batch, col: Color, at: Vector3, r: float, h: float) -> void:
	var m := GeoKit.flat("am2_da_" + col.to_html(false), col, 0.08, 0.1)
	b.cyl(m, at, at + Vector3(0, h * 0.6, 0), r * 0.25, r, 8, true)
	b.cyl(m, at + Vector3(0, h * 0.6, 0), at + Vector3(0, h, 0), r, r * 0.6, 8, true)


static func _ring(b: GeoKit.Batch, m: Material, c: Vector3, r: float, t: float, n: int, wave := 0.0) -> void:
	for i in n:
		var a := TAU * i / n
		var a2 := TAU * (i + 1) / n
		b.cyl(m, c + Vector3(cos(a) * r, wave * sin(a * 5.0), sin(a) * r), c + Vector3(cos(a2) * r, wave * sin(a2 * 5.0), sin(a2) * r), t, t, 6, false)


static func build(b: GeoKit.Batch, id: String) -> void:
	match id:
		"tuong_dong":          # ngựa đồng đứng trên đế đá
			var m := GeoKit.flat("am2_dong_gi", Color(0.24, 0.33, 0.27), 0.55, 0.7)
			b.box(GeoKit.mat("stone_wall", Color(0.35, 0.34, 0.33)), Vector3(0.20, 0.035, 0.10), Transform3D(Basis(), Vector3(0, 0.0175, 0)), 0.004)
			b.cyl(m, Vector3(-0.055, 0.135, 0), Vector3(0.0, 0.130, 0), 0.026, 0.024, 10, true)
			b.cyl(m, Vector3(0.0, 0.130, 0), Vector3(0.055, 0.138, 0), 0.024, 0.027, 10, true)
			b.cyl(m, Vector3(0.050, 0.145, 0), Vector3(0.088, 0.205, 0), 0.021, 0.013, 8, true)
			b.cyl(m, Vector3(0.082, 0.206, 0), Vector3(0.124, 0.183, 0), 0.014, 0.008, 8, true)
			for sz: float in [-1.0, 1.0]:
				b.cyl(m, Vector3(0.085, 0.212, sz * 0.006), Vector3(0.083, 0.228, sz * 0.008), 0.004, 0.001, 5, true)
				for q: Array in [[0.052, 0.050 if sz > 0 else 0.066], [-0.050, -0.058 if sz > 0 else -0.044]]:
					var knee := Vector3((float(q[0]) + float(q[1])) * 0.5 + 0.004, 0.083, sz * 0.014)
					b.cyl(m, Vector3(q[0], 0.128, sz * 0.013), knee, 0.010, 0.006, 6, true)
					b.cyl(m, knee, Vector3(q[1], 0.035, sz * 0.014), 0.006, 0.006, 6, true)
			var pt := Vector3(-0.078, 0.143, 0)
			for i in 5:
				var p2 := pt + Vector3(-0.011, -0.016 + 0.002 * i, 0)
				b.cyl(m, pt, p2, 0.007 - 0.0008 * i, 0.0066 - 0.0008 * i, 6, true)
				pt = p2
			for i in 6:            # bờm
				var k := i / 5.0
				b.cyl(m, Vector3(0.040, 0.158, 0).lerp(Vector3(0.076, 0.218, 0), k), Vector3(0.030, 0.150, 0.004).lerp(Vector3(0.064, 0.214, 0.004), k), 0.006, 0.003, 5, true)
		"ong_nhom":
			var brass := GeoKit.flat("am2_dong", Color(0.72, 0.55, 0.28), 0.3, 1.0)
			var y := 0.031
			b.cyl(HallKit.mt("leather"), Vector3(-0.17, y, 0), Vector3(0.02, y, 0), 0.030, 0.030, 16, true)
			b.cyl(brass, Vector3(0.0, y, 0), Vector3(0.12, y, 0), 0.025, 0.025, 16, true)
			b.cyl(brass, Vector3(0.12, y, 0), Vector3(0.21, y, 0), 0.020, 0.020, 16, true)
			for q: Array in [[-0.175, 0.0315], [0.012, 0.0315], [0.115, 0.0275], [0.20, 0.024]]:
				b.cyl(GeoKit.flat("am2_bac", Color(0.86, 0.85, 0.81), 0.24, 1.0), Vector3(q[0], y, 0), Vector3(float(q[0]) + 0.014, y, 0), q[1], q[1], 16, true)
		"ngoc_trai":
			var pearl := GeoKit.flat("am2_ngoc", Color(0.92, 0.89, 0.82), 0.2)
			b.box(HallKit.mt("velvet"), Vector3(0.20, 0.012, 0.18), Transform3D(Basis(), Vector3(0, 0.006, 0)), 0.004)
			for k in 3:
				var n := 26 - k * 5
				for i in n:
					var a := TAU * i / n
					var c := Vector3(cos(a) * (0.082 - k * 0.018), 0.012, sin(a) * (0.070 - k * 0.018) + k * 0.004)
					b.cyl(pearl, c, c + Vector3(0, 0.004, 0), 0.0035, 0.0062, 7, true)
					b.cyl(pearl, c + Vector3(0, 0.004, 0), c + Vector3(0, 0.011, 0), 0.0062, 0.002, 7, true)
			b.cyl(_gold(), Vector3(0, 0.013, 0.074), Vector3(0, 0.022, 0.074), 0.010, 0.008, 10, true)
		"dong_ho_bien":
			var wood := HallKit.mt("wood")
			for q: Array in [[Vector3(0.18, 0.09, 0.012), Vector3(0, 0.045, 0.084)], [Vector3(0.18, 0.09, 0.012), Vector3(0, 0.045, -0.084)], [Vector3(0.012, 0.09, 0.156), Vector3(0.084, 0.045, 0)], [Vector3(0.012, 0.09, 0.156), Vector3(-0.084, 0.045, 0)], [Vector3(0.17, 0.012, 0.17), Vector3(0, 0.006, 0)]]:
				b.box(wood, q[0], Transform3D(Basis(), q[1]), 0.003)
			b.box(wood, Vector3(0.18, 0.16, 0.014), Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 0.168, -0.104)), 0.003)
			var brass2 := GeoKit.flat("am2_dong", Color(0.72, 0.55, 0.28), 0.3, 1.0)
			b.cyl(brass2, Vector3(0, 0.02, 0), Vector3(0, 0.082, 0), 0.062, 0.062, 22, true)
			b.cyl(GeoKit.flat("am2_mat_dong_ho", Color(0.90, 0.88, 0.80), 0.35), Vector3(0, 0.082, 0), Vector3(0, 0.084, 0), 0.054, 0.054, 22, true)
			_ring(b, brass2, Vector3(0, 0.084, 0), 0.058, 0.004, 22)
			var ink := GeoKit.flat("am2_kim", Color(0.05, 0.05, 0.07), 0.4, 0.4)
			b.box(ink, Vector3(0.004, 0.002, 0.042), Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.012, 0.0855, 0.015)), 0.0)
			b.box(ink, Vector3(0.005, 0.002, 0.028), Transform3D(Basis(Vector3.UP, -1.1), Vector3(-0.011, 0.0855, 0.006)), 0.0)
			for i in 12:
				var a := TAU * i / 12.0
				b.box(ink, Vector3(0.003, 0.0012, 0.008), Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 0.046, 0.0846, sin(a) * 0.046)), 0.0)
		"chen_vua":
			TownProps.put(b, _gold(), TownProps.lathe("am2_chen_vua", [Vector2(0.0, 0.0), Vector2(0.052, 0.0), Vector2(0.054, 0.008), Vector2(0.030, 0.022), Vector2(0.012, 0.045), Vector2(0.011, 0.075), Vector2(0.020, 0.088), Vector2(0.011, 0.100), Vector2(0.014, 0.112), Vector2(0.044, 0.135), Vector2(0.054, 0.170), Vector2(0.056, 0.215), Vector2(0.052, 0.215), Vector2(0.048, 0.170), Vector2(0.0, 0.130)], 22), Transform3D())
			for i in 8:
				var a := TAU * i / 8.0
				var m2 := GeoKit.flat("am2_hong_ngoc", Color(0.55, 0.02, 0.06), 0.08, 0.1)
				var o := Vector3(cos(a), 0, sin(a))
				b.cyl(m2, o * 0.052 + Vector3(0, 0.180, 0), o * 0.061 + Vector3(0, 0.181, 0), 0.008, 0.004, 8, true)
				b.cyl(m2, o * 0.018 + Vector3(0, 0.088, 0), o * 0.024 + Vector3(0, 0.088, 0), 0.004, 0.002, 6, true)
		"vuong_mien":
			b.box(HallKit.mt("velvet"), Vector3(0.24, 0.05, 0.24), Transform3D(Basis(), Vector3(0, 0.025, 0)), 0.022)
			_ring(b, _gold(), Vector3(0, 0.060, 0), 0.085, 0.007, 28)
			_ring(b, _gold(), Vector3(0, 0.086, 0), 0.088, 0.005, 28)
			for i in 10:
				var a := TAU * i / 10.0
				var o := Vector3(cos(a), 0, sin(a))
				var tall := 0.055 if i % 2 == 0 else 0.030
				b.cyl(_gold(), o * 0.086 + Vector3(0, 0.060, 0), o * 0.094 + Vector3(0, 0.086 + tall, 0), 0.008, 0.003, 6, true)
				_gem(b, Color(0.05, 0.12, 0.42) if i % 2 == 0 else Color(0.90, 0.88, 0.82), o * 0.095 + Vector3(0, 0.086 + tall, 0), 0.009, 0.015)
				b.cyl(GeoKit.flat("am2_hong_ngoc", Color(0.55, 0.02, 0.06), 0.08, 0.1), o.rotated(Vector3.UP, 0.31) * 0.088 + Vector3(0, 0.073, 0), o.rotated(Vector3.UP, 0.31) * 0.097 + Vector3(0, 0.073, 0), 0.008, 0.004, 8, true)
		"kim_cuong":
			b.box(HallKit.mt("leather"), Vector3(0.11, 0.03, 0.11), Transform3D(Basis(), Vector3(0, 0.015, 0)), 0.006)
			b.box(HallKit.mt("velvet"), Vector3(0.09, 0.008, 0.09), Transform3D(Basis(), Vector3(0, 0.032, 0)), 0.003)
			_gem(b, Color(0.16, 0.42, 0.72), Vector3(0, 0.034, 0), 0.026, 0.034)
			_ring(b, _gold(), Vector3(0, 0.047, 0), 0.024, 0.002, 16)
