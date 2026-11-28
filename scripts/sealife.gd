class_name SeaLife
extends RefCounted
## Đồ dùng chung cho sinh vật biển: dựng mesh cá bằng code, vật liệu, và rải đàn cá ven đảo.
## Cá nhìn về +Z cục bộ, dài khoảng 1 đơn vị (đàn cá và cá mập tự nhân tỉ lệ).

static var _meshes := {}
static var _mats := {}


## Mesh một con cá. kind: "fish" (thân dẹt, đuôi chẻ) hoặc "shark" (thân thuôn, vây lưng cao).
static func fish_mesh(kind := "fish") -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var shark := kind == "shark"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 9
	var seg := 8
	var max_h := 0.11 if shark else 0.17
	var max_w := 0.085 if shark else 0.065
	var rings: Array = []
	for i in n + 1:
		var t := i / float(n)
		var z := lerpf(0.5, -0.38, t)
		var p := sin(PI * pow(t, 0.62 if shark else 0.55))
		var hh := max_h * p + 0.012
		var hw := max_w * p + 0.006
		var ring: Array = []
		for j in seg:
			var a := TAU * j / float(seg)
			ring.append(Vector3(cos(a) * hw, sin(a) * hh, z))
		rings.append(ring)
	for i in n:
		for j in seg:
			var a0: Vector3 = rings[i][j]
			var a1: Vector3 = rings[i][(j + 1) % seg]
			var b0: Vector3 = rings[i + 1][j]
			var b1: Vector3 = rings[i + 1][(j + 1) % seg]
			for v: Vector3 in [a0, b0, b1, a0, b1, a1]:
				_v(st, v, max_h, shark)
	# Đuôi
	var root := Vector3(0, 0, -0.36)
	var up_len := 0.26 if shark else 0.2
	var dn_len := 0.14 if shark else 0.2
	_tri(st, root + Vector3(0, 0.03, 0), Vector3(0, up_len, -0.66), Vector3(0, 0.0, -0.50), max_h, shark, 0.75)
	_tri(st, root + Vector3(0, -0.03, 0), Vector3(0, 0.0, -0.50), Vector3(0, -dn_len, -0.62), max_h, shark, 0.75)
	# Vây lưng
	var dh := 0.20 if shark else 0.10
	_tri(st, Vector3(0, max_h * 0.9, 0.12), Vector3(0, max_h + dh, -0.06), Vector3(0, max_h * 0.8, -0.18), max_h, shark, 0.7)
	# Vây ngực hai bên
	for sx: float in [-1.0, 1.0]:
		var base := Vector3(max_w * 0.8 * sx, -max_h * 0.35, 0.18)
		_tri(st, base, base + Vector3((0.20 if shark else 0.10) * sx, -0.06, -0.14), base + Vector3(0.0, -0.01, -0.12), max_h, shark, 0.7)
		# Mắt
		var e := Vector3(max_w * 0.72 * sx, max_h * 0.28, 0.36)
		for v2: Vector3 in [e + Vector3(0.004 * sx, 0.016, 0), e + Vector3(0.004 * sx, -0.016, 0.014), e + Vector3(0.004 * sx, -0.016, -0.014)]:
			st.set_color(Color(0.02, 0.02, 0.02))
			st.add_vertex(v2)
	st.generate_normals()
	var m := st.commit()
	_meshes[kind] = m
	return m


static func _shade(y: float, max_h: float, shark: bool) -> float:
	# Lưng sẫm, bụng sáng.
	var k := clampf(y / max_h * 0.5 + 0.5, 0.0, 1.0)
	return lerpf(1.0, 0.38 if shark else 0.55, smoothstep(0.35 if shark else 0.2, 0.75, k))


static func _v(st: SurfaceTool, v: Vector3, max_h: float, shark: bool, mul := 1.0) -> void:
	var s := _shade(v.y, max_h, shark) * mul
	st.set_color(Color(s, s, s))
	st.add_vertex(v)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, max_h: float, shark: bool, mul: float) -> void:
	for v: Vector3 in [a, b, c]:
		var s := (0.5 if shark else 0.7) * mul
		st.set_color(Color(s, s, s))
		st.add_vertex(v)


static func shader_mat(key: String, path: String) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		_mats[key] = m
	return _mats[key]


static func flat_mat(key: String, c: Color, rough := 0.9, emit := 0.0, alpha := false) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = Color(c.r, c.g, c.b)
			m.emission_energy_multiplier = emit
		if alpha:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return _mats[key]


static func vcol_mat(key: String, rough := 0.9) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = rough
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


## Các đàn cá ở vùng nước nông (sâu 2–6 m) quanh một hòn đảo. Trả về FishSchool CHƯA gắn vào cây.
static func shore_schools(isl: Island, count: int) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(isl.def.get("id", "")) + "_fish")
	var tries := 0
	while out.size() < count and tries < count * 12:
		tries += 1
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		# Đi từ ngoài khơi vào tới khi gặp chỗ sâu 2–6 m.
		var r := isl.radius * 1.2
		var found := false
		var q := Vector3.ZERO
		var h := 0.0
		while r > isl.radius * 0.3:
			q = isl.position + dir * r
			h = isl.height_at(q.x, q.z)
			if h > -6.0 and h < -2.2:
				found = true
				break
			if h >= -2.2:
				break
			r -= 2.0
		if not found:
			continue
		if isl.has_port and Vector2(q.x - isl.pier_end.x, q.z - isl.pier_end.z).length() < 30.0:
			continue
		var depth := -h
		var kind := "reef" if rng.randf() < 0.6 else "silver"
		var s := FishSchool.create(Vector3(q.x, -depth * 0.55, q.z), rng.randf_range(3.0, 5.5), rng.randi_range(22, 38), rng.randi(), kind)
		s.height = clampf(depth * 0.45, 0.5, 1.6)
		s.apply_params()
		out.append(s)
	return out
