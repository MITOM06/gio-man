class_name SeaLight
extends Node3D
## Ánh sáng dưới nước (AM3): đưa hướng nắng đã khúc xạ và chỗ người bơi cho mọi vật liệu dưới biển (biến shader chung sea_sun, sea_push),
## tia nắng xuyên nước và hạt lơ lửng đi theo máy quay. Số liệu trời đọc từ scripts/atmos.gd.

const GRID := 8.5              # khoảng cách các chùm tia (m)
const SPAN := 3                # số ô mỗi phía

static var sun_k := 1.0        # nắng lọt xuống nước 0..1 (đêm trăng ~0,05)
static var _ray: ShaderMaterial

var floor_ref: SeaFloor
var _snow: MeshInstance3D
var _snow_mat: ShaderMaterial
var _rays: MultiMeshInstance3D
var _cell := Vector2i(1 << 20, 0)
var _q := -1


static func ray_mat() -> ShaderMaterial:
	if _ray == null:
		_ray = ShaderMaterial.new()
		_ray.shader = load("res://shaders/light_rays.gdshader")
		_ray.set_shader_parameter("caustic", DiveSite.caustic_tex())
	return _ray


func _ready() -> void:
	name = "SeaLight"
	_snow = MeshInstance3D.new()
	_snow.name = "Snow"
	_snow_mat = ShaderMaterial.new()
	_snow_mat.shader = load("res://shaders/sea_snow.gdshader")
	_snow.material_override = _snow_mat
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow.extra_cull_margin = 16384.0
	_snow.mesh = _specks([260, 620, 1100][clampi(Settings.quality, 0, 2)])
	add_child(_snow)
	_rays = MultiMeshInstance3D.new()
	_rays.name = "Rays"
	_rays.material_override = ray_mat()
	_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = DiveSite._ray_mesh()
	mm.instance_count = (SPAN * 2 + 1) * (SPAN * 2 + 1)
	_rays.multimesh = mm
	add_child(_rays)


## Lưới hạt: mỗi hạt một tấm vuông, UV2 là số ngẫu nhiên; shader tự đặt chỗ quanh máy quay.
static func _specks(n: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n:
		var r := Vector2(rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3(c.x, c.y, 0.0))
			uv.append(c)
			uv2.append(r)
		var b := i * 4
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _process(_delta: float) -> void:
	if floor_ref == null or floor_ref.world == null:
		return
	var w := floor_ref.world
	var at: Atmos = w.get("atmos")
	if at == null:
		return
	# Tia vào nước bị bẻ về phía thẳng đứng (chiết suất 1,33): nắng xế vẫn rọi xuống khá đứng.
	var by_moon := at.sun_dir.y < 0.02
	var d := at.moon_dir if by_moon else at.sun_dir
	var flat := Vector2(d.x, d.z) / 1.33
	var up := sqrt(maxf(1.0 - flat.length_squared(), 0.2))
	sun_k = maxf(clampf(at.sun_energy / 2.2, 0.0, 1.0) * smoothstep(0.02, 0.38, at.sun_dir.y), 0.05 * at.moon_k)
	RenderingServer.global_shader_parameter_set("sea_sun", Vector4(flat.x, up, flat.y, sun_k))
	var ch: Variant = w.get("character")
	var push := Vector4(0.0, -9999.0, 0.0, 1.0)
	if ch != null and bool(ch.get("active")) and str(ch.get("level")) in ["swim", "dive"]:
		var p := (ch as Node3D).global_position
		push = Vector4(p.x, p.y + 0.6, p.z, 1.25)
	RenderingServer.global_shader_parameter_set("sea_push", push)
	if not floor_ref.active:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var env: Environment = w.get("_env")
	if env != null:
		var c := env.fog_light_color.srgb_to_linear()
		var k := 1.6 + 2.4 * sun_k
		_snow_mat.set_shader_parameter("water", Vector3(c.r * k + 0.004, c.g * k + 0.006, c.b * k + 0.006))
	_rays.visible = sun_k > 0.06 and cp.y < 0.0
	var cell := Vector2i(roundi(cp.x / GRID), roundi(cp.z / GRID))
	if cell != _cell and _rays.visible:
		_cell = cell
		_place(cell)


## Chùm tia nằm cố định theo ô thế giới (đi tới không thấy tia chạy theo), chỉ dựng lại khi máy quay sang ô khác.
func _place(cell: Vector2i) -> void:
	var i := 0
	var rng := RandomNumberGenerator.new()
	for dz in range(-SPAN, SPAN + 1):
		for dx in range(-SPAN, SPAN + 1):
			var k := cell + Vector2i(dx, dz)
			rng.seed = hash(k)
			var x := (k.x + rng.randf_range(-0.4, 0.4)) * GRID
			var z := (k.y + rng.randf_range(-0.4, 0.4)) * GRID
			var deep := -floor_ref.at(x, z)
			var h := clampf(minf(deep - 0.4, rng.randf_range(12.0, 24.0)), 0.0, 24.0)
			var wd := rng.randf_range(1.4, 4.2)
			if deep < 2.0 or rng.randf() < 0.25:
				h = 0.0
			_rays.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(wd, maxf(h, 0.001), wd)), Vector3(x, -0.35, z)))
			_rays.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0.0, 0.0))
			i += 1
