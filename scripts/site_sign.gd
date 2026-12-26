class_name SiteSign
extends Node3D
## Dấu hiệu trên mặt nước ngay trên một điểm lặn (AH12): bọt khí sủi từng đám, vài mảnh gỗ trôi quẩn, một bầy hải âu
## lượn vòng (thấy rõ từ ~300 m). Hải âu bay bằng shader (một lượt vẽ, không tốn CPU); bọt và gỗ chỉ chạy khi camera gần.

const FAR := 550.0
const GULLS := 9
const GULL_SIZE := 1.6         # sải ~2,1 m: to hơn hải âu thật một chút để còn thấy được từ boong
const NEAR := 260.0

static var _gull: ArrayMesh

var _boil: CPUParticles3D
var _drift: Node3D = null
var _wood := false
var _seed := 1
var _check := 0.0
var _near := false


static func create(sd: int, wood: bool) -> SiteSign:
	var s := SiteSign.new()
	s.name = "Sign"
	s._seed = sd
	s._wood = wood
	return s


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 13 + 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = gull_mesh()
	mm.instance_count = GULLS
	for i in GULLS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * GULL_SIZE), Vector3.ZERO))
		# bán kính vòng (x20 m), pha, độ cao (x20 m), nhịp
		mm.set_instance_custom_data(i, Color(rng.randf_range(0.35, 1.2), rng.randf(), rng.randf_range(0.4, 1.35), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-28, 0, -28), Vector3(56, 36, 56))
	var g := MultiMeshInstance3D.new()
	g.name = "Gulls"
	g.multimesh = mm
	g.material_override = SeaLife.shader_mat("gull", "res://shaders/gull.gdshader")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = FAR
	add_child(g)


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.6
		var cam := get_viewport().get_camera_3d()
		var on := cam != null and cam.global_position.y > -3.0 \
			and Vector2(cam.global_position.x - global_position.x, cam.global_position.z - global_position.z).length() < NEAR
		if on != _near:
			_near = on
			if on and _boil == null:
				_make_near()
			if _boil != null:
				_boil.visible = on
				_boil.emitting = on
			if _drift != null:
				_drift.visible = on
	if not _near:
		return
	_boil.position.y = Waves.height(global_position.x, global_position.z) + 0.03
	if _drift != null:
		SalvageKit.float_step(_drift, delta)


func _make_near() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(0.34, 0.34)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/boil.gdshader")
	q.material = m
	_boil = CPUParticles3D.new()
	_boil.name = "Boil"
	_boil.mesh = q
	_boil.amount = 90
	_boil.lifetime = 2.6
	_boil.preprocess = 2.6
	_boil.direction = Vector3(1, 0, 0)
	_boil.spread = 180.0
	_boil.flatness = 1.0
	_boil.gravity = Vector3.ZERO
	_boil.initial_velocity_min = 0.10
	_boil.initial_velocity_max = 0.45
	_boil.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_boil.emission_ring_axis = Vector3.UP
	_boil.emission_ring_height = 0.02
	_boil.emission_ring_radius = 2.6
	_boil.emission_ring_inner_radius = 0.0
	_boil.scale_amount_min = 0.4
	_boil.scale_amount_max = 1.5
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.18, Color(1, 1, 1, 0.9))
	g.add_point(0.6, Color(1, 1, 1, 0.5))
	_boil.color_ramp = g
	_boil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_boil)
	if _wood:
		_drift = SalvageKit.flotsam("board", _seed)
		_drift.position = Vector3(5.5, 0, -3.0)
		add_child(_drift)


## Hải âu sải 1,3 m, mũi về -Z. UV.x = khoảng cách ra đầu cánh (0..1) cho shader vỗ cánh.
static func gull_mesh() -> ArrayMesh:
	if _gull != null:
		return _gull
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.94, 0.94, 0.92)
	var grey := Color(0.60, 0.64, 0.68)
	var dark := Color(0.10, 0.10, 0.12)
	var col := func(d: Vector3) -> Color: return white if d.y < 0.55 else grey
	SeaCreatures._ellip(st, Transform3D(), Vector3(0.075, 0.07, 0.24), col, 8, 10)
	SeaCreatures._ellip(st, Transform3D(Basis(), Vector3(0, 0.045, -0.24)), Vector3(0.05, 0.05, 0.065), func(_d: Vector3) -> Color: return white, 6, 8)
	SeaCreatures._pipe(st, [Vector3(0, 0.04, -0.29), Vector3(0, 0.025, -0.365)], [0.018, 0.004], Color(0.92, 0.66, 0.16), Color(0.86, 0.40, 0.14), 0, 0, 0, 5)
	# Đuôi xoè và hai cánh gập khuỷu, đầu cánh đen.
	for f: float in [1.0, -1.0]:
		var up := f > 0.0
		var t := [Vector3(-0.035, 0.01, 0.20), Vector3(-0.10, 0.01, 0.36), Vector3(0.10, 0.01, 0.36), Vector3(0.035, 0.01, 0.20)]
		for tri: Array in [[0, 1, 2], [0, 2, 3]]:
			for i: int in (tri if up else [tri[0], tri[2], tri[1]]):
				st.set_color(white)
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(t[i] + Vector3(0, 0.002 * f, 0))
		for sx: float in [1.0, -1.0]:
			var lead := [Vector3(0.05, 0.03, -0.12), Vector3(0.26, 0.03, -0.18), Vector3(0.46, 0.03, -0.12), Vector3(0.66, 0.03, 0.03)]
			var trail := [Vector3(0.05, 0.03, 0.08), Vector3(0.26, 0.03, 0.04), Vector3(0.46, 0.03, 0.04), Vector3(0.67, 0.03, 0.05)]
			for k in 3:
				var q := [lead[k], lead[k + 1], trail[k + 1], trail[k]]
				var flip := (sx > 0.0) != up
				for tri2: Array in [[0, 1, 2], [0, 2, 3]]:
					for i2: int in ([tri2[0], tri2[2], tri2[1]] if flip else tri2):
						var p: Vector3 = q[i2]
						st.set_color(dark if p.x > 0.6 else (grey if up else white))
						st.set_uv(Vector2(clampf((p.x - 0.05) / 0.62, 0.0, 1.0), 0))
						st.set_uv2(Vector2.ZERO)
						st.add_vertex(Vector3(p.x * sx, p.y + 0.002 * f, p.z))
	st.generate_normals()
	_gull = st.commit()
	return _gull
