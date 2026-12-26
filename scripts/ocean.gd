class_name Ocean
extends Node3D
## Mặt biển: một lưới dày đi theo camera + một mặt phẳng xa tới chân trời.

const NEAR_SIZE := 1600.0
const SUBDIV := 255
const CELL := NEAR_SIZE / float(SUBDIV + 1)

var mat: ShaderMaterial
var far_mat: ShaderMaterial
var near: MeshInstance3D
var far: MeshInstance3D


func _ready() -> void:
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/ocean.gdshader")

	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.02
	n.fractal_octaves = 3
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 7.0
	nt.noise = n
	mat.set_shader_parameter("detail_normal", nt)

	var n2 := FastNoiseLite.new()
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.frequency = 0.035
	n2.seed = 7
	var ft := NoiseTexture2D.new()
	ft.width = 512
	ft.height = 512
	ft.seamless = true
	ft.noise = n2
	mat.set_shader_parameter("foam_noise", ft)
	Waves.apply_to(mat)
	# Vẽ mặt biển trước các vật trong suốt khác (khói pháo, nước bắn), nếu không sẽ che mất chúng.
	mat.render_priority = -100

	var pm := PlaneMesh.new()
	pm.size = Vector2(NEAR_SIZE, NEAR_SIZE)
	pm.subdivide_width = SUBDIV
	pm.subdivide_depth = SUBDIV
	near = MeshInstance3D.new()
	near.mesh = pm
	near.material_override = mat
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.extra_cull_margin = 8.0
	add_child(near)

	far_mat = mat.duplicate()
	far_mat.set_shader_parameter("is_far", 1.0)
	var fm := PlaneMesh.new()
	fm.size = Vector2(60000.0, 60000.0)
	fm.subdivide_width = 24
	fm.subdivide_depth = 24
	far = MeshInstance3D.new()
	far.mesh = fm
	far.material_override = far_mat
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
	_match_scene_sky.call_deferred()


## Mặt biển tự tính phản chiếu trời (shader ocean). Ngoài thế giới chính (daynight.gd cập nhật mỗi khung),
## vd màn hình menu, lấy màu trời và mặt trời từ cảnh hiện có để khỏi phản chiếu bầu trời trưa mặc định.
func _match_scene_sky() -> void:
	var e: Environment = get_world_3d().environment if get_world_3d() != null else null
	if e == null or e.sky == null or not (e.sky.sky_material is ProceduralSkyMaterial):
		return
	var psm := e.sky.sky_material as ProceduralSkyMaterial
	var sun: DirectionalLight3D = null
	for n: Node in get_parent().get_children():
		if n is DirectionalLight3D:
			sun = n
			break
	for m: ShaderMaterial in [mat, far_mat]:
		m.set_shader_parameter("sky_top", psm.sky_top_color)
		m.set_shader_parameter("sky_hor", psm.sky_horizon_color)
		m.set_shader_parameter("sky_energy", psm.sky_energy_multiplier)
		m.set_shader_parameter("cloud_cover", 0.0)
		if sun != null:
			m.set_shader_parameter("sun_dir", sun.global_transform.basis.z)
			m.set_shader_parameter("sun_color", sun.light_color)


## Bỏ mặt nước trong lòng xuồng săn: (x, z, hướng, bật).
func set_boat_mask(v: Vector4, size := Vector2.ONE, second := Vector4.ZERO) -> void:
	for m: ShaderMaterial in [mat, far_mat]:
		m.set_shader_parameter("boat_size", size)
		m.set_shader_parameter("boat_mask", v)
		m.set_shader_parameter("boat_mask2", second)


## Gọi mỗi frame: đặt lưới theo camera và cập nhật vệt nước của các tàu.
func follow(cam_pos: Vector3, ships: Array, mask_hull := false) -> void:
	var cx: float = snappedf(cam_pos.x, CELL)
	var cz: float = snappedf(cam_pos.z, CELL)
	near.position = Vector3(cx, 0.0, cz)
	far.position = Vector3(cx, 0.0, cz)
	var c := Vector3(cx, 0.0, cz)

	var data := PackedVector4Array()
	var dims := PackedVector4Array()
	var count := 0
	for s in ships:
		if count >= 8:
			break
		if not is_instance_valid(s) or s.sinking:
			continue
		var p: Vector3 = s.visual.global_position      # theo thân hình (giông xô lệch khỏi tâm vật lý)
		# Vệt nước ở xa camera nhỏ hơn một điểm ảnh: bỏ, để shader khỏi lặp thừa cho mọi điểm ảnh.
		if count > 0 and Vector2(p.x - cam_pos.x, p.z - cam_pos.z).length() > 650.0:
			continue
		data.append(Vector4(p.x, p.z, s.rotation.y + s.visual.rotation.y, absf(s.speed)))
		dims.append(Vector4(s.half_len, s.half_beam, 0.0, 0.0))
		count += 1
	while data.size() < 8:
		data.append(Vector4.ZERO)
		dims.append(Vector4.ZERO)

	var beasts := PackedVector4Array()
	for b: Node in near.get_tree().get_nodes_in_group("sea_beast"):
		var bp := (b as Node3D).global_position
		if beasts.size() < 8 and bp.y > -7.0 and Vector2(bp.x - cam_pos.x, bp.z - cam_pos.z).length() < 400.0:
			beasts.append(Vector4(bp.x, bp.z, float(b.get("length")) * 0.75, 0.0))
	# Hàng trôi (SalvageKit): như cá sát mặt, phần chìm thấy mờ qua nước chứ không nổi bọt như bãi cạn. Gần trước.
	if beasts.size() < 8:
		var drift: Array = []
		for f: Node in near.get_tree().get_nodes_in_group("flotsam"):
			var fp := (f as Node3D).global_position
			var fd := Vector2(fp.x - cam_pos.x, fp.z - cam_pos.z).length()
			if fd < 160.0:
				drift.append([fd, Vector4(fp.x, fp.z, 3.6, 0.0)])
		drift.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for d: Array in drift.slice(0, 8 - beasts.size()):
			beasts.append(d[1])
	var beast_n := beasts.size()
	beasts.resize(8)

	for m: ShaderMaterial in [mat, far_mat]:
		m.set_shader_parameter("beast_data", beasts)
		m.set_shader_parameter("beast_count", beast_n)
		m.set_shader_parameter("wave_time", Waves.time)
		m.set_shader_parameter("center", c)
		m.set_shader_parameter("ship_data", data)
		m.set_shader_parameter("ship_dims", dims)
		m.set_shader_parameter("ship_count", count)
		m.set_shader_parameter("hull_mask", 1.0 if mask_hull else 0.0)
		m.set_shader_parameter("amp_scale", Waves.amp_scale)
		m.set_shader_parameter("rain_amt", Waves.rain)
		m.set_shader_parameter("storm_amt", Waves.storm)
		m.set_shader_parameter("wind_amt", Waves.wind)
