class_name TreeMesh
extends RefCounted
## Cây, dừa, bụi dựng bằng code để nhìn gần: thân có cành, tán là nhiều "thẻ lá" trong suốt.
## Cỡ trùng với model Kenney (cao ~1,4 đơn vị) nên thay vào giữ nguyên vị trí, tỉ lệ, va chạm.
## Ở xa đảo vẫn vẽ model cũ cho nhẹ (island.gd).

static var _cache := {}


## Mesh thay cho một model, hoặc null nếu không phải cây / bụi.
static func for_model(name: String) -> ArrayMesh:
	var kind := ""
	if name.begins_with("tree_palm"):
		kind = "palm"
	elif name.begins_with("tree_"):
		kind = "tree"
	elif name.begins_with("plant_bush"):
		kind = "bush"
	if kind == "":
		return null
	var variant := absi(hash(name)) % (2 if kind == "palm" else 3)
	var dark := name.ends_with("_dark")
	var key := "%s_%d_%s" % [kind, variant, dark]
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + variant * 31 + kind.length()
		match kind:
			"palm":
				_cache[key] = _palm(rng)
			"tree":
				_cache[key] = _tree(rng, dark)
			_:
				_cache[key] = _bush(rng)
	return _cache[key]


# ---------- Hình ----------

## Ống thon từ a tới b.
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides := 6) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	var len := a.distance_to(b)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var quad := [[a + d0 * ra, d0, Vector2(float(i) / sides, 0.0)], [a + d1 * ra, d1, Vector2(float(i + 1) / sides, 0.0)],
			[b + d1 * rb, d1, Vector2(float(i + 1) / sides, len * 3.0)], [b + d0 * rb, d0, Vector2(float(i) / sides, len * 3.0)]]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(quad[k][1])
			st.set_uv(quad[k][2])
			st.add_vertex(quad[k][0])


## Một thẻ lá vuông cạnh size, pháp tuyến hướng ra khỏi tâm tán để sáng mềm như một khối lá.
static func _card(st: SurfaceTool, at: Vector3, size: float, crown: Vector3, rng: RandomNumberGenerator, shade: float) -> void:
	var out := (at - crown).normalized()
	var face := (out + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.2, 0.9), rng.randf_range(-0.7, 0.7))).normalized()
	var right := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized().rotated(face, rng.randf() * TAU)
	var up := right.cross(face).normalized()
	var h := size * 0.5
	var pts := [[at - right * h - up * h, Vector2(0, 1)], [at + right * h - up * h, Vector2(1, 1)], [at + right * h + up * h, Vector2(1, 0)], [at - right * h + up * h, Vector2(0, 0)]]
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(shade, shade, shade))
		st.set_normal((out * 0.8 + Vector3(0, 0.55, 0)).normalized())
		st.set_uv(pts[k][1])
		st.add_vertex(pts[k][0])


static func _cluster(st: SurfaceTool, at: Vector3, radius: float, n: int, size: float, crown: Vector3, rng: RandomNumberGenerator) -> void:
	for i in n:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 0.8), rng.randf_range(-1, 1)).limit_length(1.0)
		var p := at + d * radius
		# Lá phía dưới, phía trong tối hơn.
		var shade := clampf(0.72 + (p.y - crown.y) * 0.9 + rng.randf_range(-0.08, 0.16), 0.45, 1.0)
		_card(st, p, size * rng.randf_range(0.8, 1.25), crown, rng, shade)


static func _finish(bark: SurfaceTool, leaves: SurfaceTool, leaf_mat: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if bark != null:
		bark.generate_tangents()
		bark.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _bark_mat())
	leaves.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, leaf_mat)
	return mesh


static func _tree(rng: RandomNumberGenerator, dark: bool) -> ArrayMesh:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork := Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(0.48, 0.62), rng.randf_range(-0.04, 0.04))
	var crown := Vector3(fork.x, fork.y + 0.46, fork.z)
	_limb(bark, Vector3(0, -0.08, 0), fork, 0.075, 0.048, 7)
	_limb(bark, fork, crown, 0.048, 0.018)
	_cluster(leaves, crown + Vector3(0, 0.12, 0), 0.22, 18, 0.27, crown, rng)
	var n := 5
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.4, 0.4)
		var tip := fork + Vector3(cos(a) * rng.randf_range(0.24, 0.36), rng.randf_range(0.16, 0.46), sin(a) * rng.randf_range(0.24, 0.36))
		_limb(bark, fork + Vector3(0, rng.randf_range(-0.03, 0.12), 0), tip, 0.028, 0.008, 5)
		_cluster(leaves, tip, 0.17, 13, 0.25, crown, rng)
	return _finish(bark, leaves, _leaf_mat("broad_dark" if dark else "broad", Color(0.62, 0.72, 0.55) if dark else Color(0.92, 0.98, 0.80), _leaf_tex()))


static func _bush(rng: RandomNumberGenerator) -> ArrayMesh:
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := Vector3(0, 0.08, 0)
	_cluster(leaves, Vector3(0, 0.15, 0), 0.13, 16, 0.17, crown, rng)
	for i in 4:
		var a := TAU * i / 4.0 + rng.randf_range(-0.5, 0.5)
		_cluster(leaves, Vector3(cos(a) * 0.14, 0.08, sin(a) * 0.14), 0.09, 8, 0.16, crown, rng)
	return _finish(null, leaves, _leaf_mat("bush", Color(0.85, 0.95, 0.70), _leaf_tex()))


static func _palm(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-0.16, 0.16), 0.0, rng.randf_range(-0.16, 0.16))
	var segs := 9
	var prev := Vector3(0, -0.08, 0)
	for i in segs:
		var t := float(i + 1) / segs
		var next := lean * t * t + Vector3(0, 1.12 * t, 0)
		# Mỗi đốt loe ở gốc rồi thon lại: nhìn ra vòng sẹo bẹ lá.
		var r := lerpf(0.062, 0.036, t)
		_limb(bark, prev, next, r * 1.18, r * 0.92, 7)
		prev = next
	var top := prev
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var reach := rng.randf_range(0.48, 0.66)
		var lift := rng.randf_range(0.10, 0.34) if i % 2 == 0 else rng.randf_range(-0.04, 0.14)
		var droop := rng.randf_range(0.30, 0.48)
		var rows: Array = []
		for k in 7:
			var t := k / 6.0
			var p := top + dir * reach * t + Vector3(0, lift * sin(t * PI * 0.8) - droop * t * t, 0)
			var w := 0.135 * sin(PI * clampf(t * 0.86 + 0.08, 0.0, 1.0))
			# Hai mép rủ thấp hơn sống lá: tàu lá có hình chữ V ngược.
			rows.append([p - side * w - Vector3(0, w * 0.55, 0), p, p + side * w - Vector3(0, w * 0.55, 0), t])
		for k in 6:
			var r0: Array = rows[k]
			var r1: Array = rows[k + 1]
			for half: int in [0, 1]:
				var q := [[r0[half], Vector2(half * 0.5, r0[3])], [r0[half + 1], Vector2(half * 0.5 + 0.5, r0[3])],
					[r1[half + 1], Vector2(half * 0.5 + 0.5, r1[3])], [r1[half], Vector2(half * 0.5, r1[3])]]
				for idx: int in [0, 1, 2, 0, 2, 3]:
					var shade := 0.95 if i % 2 == 0 else 0.78
					leaves.set_color(Color(shade, shade, shade))
					leaves.set_normal((dir * 0.25 + Vector3(0, 1.0, 0)).normalized())
					leaves.set_uv(q[idx][1])
					leaves.add_vertex(q[idx][0])
	# Buồng dừa.
	for i in 4:
		var a2 := TAU * i / 4.0 + 0.4
		var c := top + Vector3(cos(a2) * 0.045, -0.045, sin(a2) * 0.045)
		_limb(bark, c + Vector3(0, 0.03, 0), c + Vector3(0, -0.02, 0), 0.018, 0.034, 6)
		_limb(bark, c + Vector3(0, -0.02, 0), c + Vector3(0, -0.05, 0), 0.034, 0.008, 6)
	return _finish(bark, leaves, _leaf_mat("palm", Color(0.74, 0.86, 0.60), _frond_tex()))


# ---------- Vật liệu, texture ----------

static func _bark_mat() -> StandardMaterial3D:
	if _cache.has("bark"):
		return _cache["bark"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.47, 0.36, 0.25)
	m.albedo_texture = load("res://assets/polyhaven/rock_detail.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/polyhaven/hull_normal.jpg")
	m.normal_scale = 1.4
	m.uv1_scale = Vector3(1.0, 0.6, 1.0)
	m.roughness = 0.95
	_cache["bark"] = m
	return m


static func _leaf_mat(key: String, tint: Color, tex: Texture2D) -> ShaderMaterial:
	var k := "leafmat_" + key
	if _cache.has(k):
		return _cache[k]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaf.gdshader")
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("tint", tint)
	_cache[k] = m
	return m


## Tô một chiếc lá nhọn hai đầu, gốc tại from hướng tới to, nửa bề ngang w.
static func _paint_leaf(img: Image, from: Vector2, to: Vector2, w: float, col: Color) -> void:
	var axis := to - from
	var len := axis.length()
	if len < 1.0:
		return
	var dir := axis / len
	var nrm := Vector2(-dir.y, dir.x)
	var lo := Vector2(minf(from.x, to.x) - w, minf(from.y, to.y) - w)
	var hi := Vector2(maxf(from.x, to.x) + w, maxf(from.y, to.y) + w)
	for y in range(maxi(0, int(lo.y)), mini(img.get_height(), int(hi.y) + 1)):
		for x in range(maxi(0, int(lo.x)), mini(img.get_width(), int(hi.x) + 1)):
			var p := Vector2(x, y) - from
			var t := p.dot(dir) / len
			if t < 0.0 or t > 1.0:
				continue
			var side := p.dot(nrm)
			var half := w * sin(PI * pow(t, 0.75))
			if absf(side) > half:
				continue
			var c := col * (1.0 + (0.10 if side > 0.0 else -0.08))
			if absf(side) < 0.8:
				c = col * 1.28          # gân giữa
			c = c * (0.86 + 0.24 * t)
			img.set_pixel(x, y, Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1), 1.0))


static func _leaf_tex() -> ImageTexture:
	if _cache.has("leaf_tex"):
		return _cache["leaf_tex"]
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.20, 0.34, 0.11, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 85:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * S * 0.36
		var at := Vector2(S * 0.5, S * 0.5) + Vector2(cos(a), sin(a)) * r
		var dir := Vector2.from_angle(a + rng.randf_range(-1.1, 1.1))
		var len := rng.randf_range(34.0, 54.0)
		var g := rng.randf_range(0.30, 0.52)
		_paint_leaf(img, at - dir * len * 0.35, at + dir * len * 0.65, len * 0.23, Color(g * rng.randf_range(0.55, 0.85), g, g * 0.26))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache["leaf_tex"] = t
	return t


## Tàu lá dừa: sống giữa chạy dọc, lá chét xiên ra hai bên (v = 0 là cuống).
static func _frond_tex() -> ImageTexture:
	if _cache.has("frond_tex"):
		return _cache["frond_tex"]
	var W := 128
	var H := 512
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.22, 0.36, 0.10, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var mid := W * 0.5
	var y := 8.0
	while y < H - 30.0:
		for s: float in [-1.0, 1.0]:
			var g := rng.randf_range(0.34, 0.52)
			_paint_leaf(img, Vector2(mid, y), Vector2(mid + s * rng.randf_range(52.0, 63.0), y + rng.randf_range(38.0, 62.0)), 5.6, Color(g * 0.72, g, g * 0.22))
		y += 9.5
	for yy in H - 6:
		for xx in range(int(mid) - 2, int(mid) + 3):
			img.set_pixel(xx, yy, Color(0.46, 0.46, 0.18, 1.0))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache["frond_tex"] = t
	return t
