class_name FX
extends RefCounted
## Hiệu ứng dùng một lần: khói pháo, lửa nòng, nước bắn, mảnh gỗ, vụ nổ, rung màn hình.

static var _mat: StandardMaterial3D
static var _quad: QuadMesh
static var _fade: Gradient

# Lửa nòng / vụ nổ / khói dày (tạo một lần ở prewarm()).
static var _ready_fx := false
static var _fire_mat: ShaderMaterial
static var _jet_mat: ShaderMaterial
static var _smoke_mat: StandardMaterial3D
static var _spark_quad: QuadMesh
static var _flare_quad: QuadMesh
static var _smoke_quad: QuadMesh
static var _jet_mesh: ArrayMesh
static var _ball_mesh: SphereMesh
static var _ring_mesh: PlaneMesh
static var _ripple_mesh: SphereMesh
static var _scorch: ImageTexture
static var _ramp_smoke: Gradient
static var _ramp_fire: Gradient
static var _ramp_spark: Gradient
static var _damp_early: Curve
static var _lights := 0
const LIGHT_CAP := 5                 # đèn chớp sống cùng lúc (lửa nòng + vụ nổ)
const NEAR := 280.0                  # xa hơn: bỏ lửa nòng, tia lửa, đèn (nhìn không ra)

# Rung màn hình: [độ mạnh, lúc bắt đầu (giây), thời gian].
static var _shakes: Array = []
static var shake_peak := 0.0         # mức rung lớn nhất đã áp vào camera (cho kịch bản thử)

# ---------- "Juice" (V1): hiệu ứng cảm giác đánh / bắn / nước / lửa ----------
static var juice := true             # tắt hết hiệu ứng mới: GM_JUICE=0
const JUICE_CAP := 60                # nút hiệu ứng mới sống cùng lúc (quá thì bỏ)
static var juice_live := 0
static var juice_count: Dictionary = {}   # tên hiệu ứng -> số lần đã sinh (cho kịch bản thử)
static var _stop_until := 0
static var _stop_next := 0
static var _kick := Vector3.ZERO     # giật camera: (ngẩng, lắc ngang, lúc bắt đầu)
static var _column_mesh: CylinderMesh
static var _foam_mesh: PlaneMesh
static var _drop_mesh: ArrayMesh     # vệt nước (kéo dài theo vận tốc)
static var _blood_mesh: ArrayMesh
static var _streak_mesh: ArrayMesh   # tia lửa thép
static var _tracer_mesh: ArrayMesh
static var _flame_mat: ShaderMaterial
static var _flame_quad: QuadMesh
static var _coin_mesh: CylinderMesh
static var _hit_mat: StandardMaterial3D


static func _init_shared() -> void:
	if _mat != null:
		return
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat.billboard_keep_scale = true
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_texture = gt
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_quad = QuadMesh.new()
	_quad.material = _mat
	_fade = Gradient.new()
	_fade.set_color(0, Color(1, 1, 1, 1))
	_fade.set_color(1, Color(1, 1, 1, 0))


## Tạo sẵn texture, vật liệu, mesh cho lửa / khói / vụ nổ (gọi lúc nạp thế giới cho khỏi giật ở phát bắn đầu).
static func prewarm() -> void:
	if _ready_fx:
		return
	_ready_fx = true
	_init_shared()
	var add := load("res://shaders/fx_add.gdshader") as Shader
	_fire_mat = ShaderMaterial.new()
	_fire_mat.shader = add
	_fire_mat.set_shader_parameter("tex", _glow_tex())
	_fire_mat.set_shader_parameter("billboard", true)
	_fire_mat.set_shader_parameter("energy", 3.2)
	_jet_mat = ShaderMaterial.new()
	_jet_mat.shader = add
	_jet_mat.set_shader_parameter("tex", _flame_tex())
	_jet_mat.set_shader_parameter("billboard", false)
	_jet_mat.set_shader_parameter("energy", 3.0)
	_spark_quad = QuadMesh.new()
	_spark_quad.material = _fire_mat
	_flare_quad = QuadMesh.new()
	_flare_quad.material = _fire_mat
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_smoke_mat.billboard_keep_scale = true
	_smoke_mat.particles_anim_h_frames = 2
	_smoke_mat.particles_anim_v_frames = 2
	_smoke_mat.particles_anim_loop = false
	_smoke_mat.vertex_color_use_as_albedo = true
	_smoke_mat.albedo_texture = _puff_tex()
	_smoke_mat.roughness = 1.0
	_smoke_mat.metallic_specular = 0.0
	_smoke_mat.backlight_enabled = true
	_smoke_mat.backlight = Color(0.45, 0.42, 0.40)
	_smoke_mat.disable_receive_shadows = true
	_smoke_mat.proximity_fade_enabled = true
	_smoke_mat.proximity_fade_distance = 1.6
	_smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_smoke_quad = QuadMesh.new()
	_smoke_quad.material = _smoke_mat
	_jet_mesh = _cross_mesh()
	_jet_mesh.surface_set_material(0, _jet_mat)
	_ball_mesh = SphereMesh.new()
	_ball_mesh.radius = 1.0
	_ball_mesh.height = 2.0
	_ball_mesh.radial_segments = 28
	_ball_mesh.rings = 14
	var fb := ShaderMaterial.new()
	fb.shader = load("res://shaders/fireball.gdshader")
	_ball_mesh.material = fb
	_ring_mesh = PlaneMesh.new()
	_ring_mesh.size = Vector2(2, 2)
	var rm := ShaderMaterial.new()
	rm.shader = load("res://shaders/shockwave.gdshader")
	_ring_mesh.material = rm
	_ripple_mesh = SphereMesh.new()
	_ripple_mesh.radius = 1.0
	_ripple_mesh.height = 2.0
	_ripple_mesh.radial_segments = 24
	_ripple_mesh.rings = 12
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/heat_ripple.gdshader")
	_ripple_mesh.material = hm
	_scorch = _scorch_tex()
	_ramp_smoke = Gradient.new()
	_ramp_smoke.offsets = PackedFloat32Array([0.0, 0.05, 0.45, 1.0])
	_ramp_smoke.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(0.92, 0.92, 0.92, 0.7), Color(0.85, 0.85, 0.85, 0)])
	_ramp_fire = Gradient.new()
	_ramp_fire.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	_ramp_fire.colors = PackedColorArray([Color(1, 0.95, 0.8, 1), Color(1, 0.6, 0.22, 0.9), Color(0.55, 0.12, 0.03, 0)])
	_ramp_spark = Gradient.new()
	_ramp_spark.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	_ramp_spark.colors = PackedColorArray([Color(1, 0.92, 0.65, 1), Color(1, 0.55, 0.15, 0.9), Color(0.8, 0.2, 0.05, 0)])
	_damp_early = Curve.new()
	_damp_early.add_point(Vector2(0.0, 1.0))
	_damp_early.add_point(Vector2(0.1, 1.0))
	_damp_early.add_point(Vector2(0.2, 0.0))
	_damp_early.add_point(Vector2(1.0, 0.0))
	_prewarm_juice()


static func _prewarm_juice() -> void:
	juice = OS.get_environment("GM_JUICE") != "0"
	var nz := NoiseTexture2D.new()
	nz.width = 128
	nz.height = 128
	nz.seamless = true
	nz.noise = _noise(0.06, 17, 3)
	_column_mesh = CylinderMesh.new()
	_column_mesh.top_radius = 1.0
	_column_mesh.bottom_radius = 1.0
	_column_mesh.height = 1.0
	_column_mesh.radial_segments = 18
	_column_mesh.rings = 10
	_column_mesh.cap_top = false
	_column_mesh.cap_bottom = false
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water_column.gdshader")
	wm.set_shader_parameter("noise", nz)
	_column_mesh.material = wm
	_foam_mesh = PlaneMesh.new()
	_foam_mesh.size = Vector2(2, 2)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/foam_ring.gdshader")
	fm.set_shader_parameter("noise", nz)
	_foam_mesh.material = fm
	var drop := _chip_mat(false, 1.0)
	_drop_mesh = _streak(0.55, 1.6, drop)
	_blood_mesh = _streak(0.45, 2.0, _chip_mat(false, 1.0))
	_streak_mesh = _streak(0.22, 5.0, _chip_mat(true, 3.0))
	_tracer_mesh = _streak(1.0, 1.0, _chip_mat(true, 3.5))
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = load("res://shaders/fx_add.gdshader")
	_flame_mat.set_shader_parameter("tex", _lick_tex())
	_flame_mat.set_shader_parameter("billboard", true)
	_flame_mat.set_shader_parameter("energy", 1.7)
	_flame_quad = QuadMesh.new()
	_flame_quad.material = _flame_mat
	_coin_mesh = CylinderMesh.new()
	_coin_mesh.top_radius = 0.16
	_coin_mesh.bottom_radius = 0.16
	_coin_mesh.height = 0.04
	_coin_mesh.radial_segments = 10
	_coin_mesh.rings = 1
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.76, 0.2)
	gold.metallic = 0.85
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(0.55, 0.36, 0.05)
	_coin_mesh.material = gold
	_hit_mat = StandardMaterial3D.new()
	_hit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_mat.albedo_color = Color(1.0, 0.86, 0.74, 0.32)


## Vẽ thử mọi vật liệu hiệu ứng vài khung (rất nhỏ, ngay trước camera) lúc vào game: lần nổ đầu tiên
## khỏi khựng cả giây vì phải dựng shader / pipeline giữa trận.
static func warm_up(parent: Node3D) -> void:
	prewarm()
	var tree := parent.get_tree()
	for i in 3:
		await tree.process_frame
	if not is_instance_valid(parent):
		return
	var cam := parent.get_viewport().get_camera_3d()
	if cam == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_transform = cam.global_transform.translated_local(Vector3(0, 0, -4.0))
	var at := root.global_position
	for m: Mesh in [_ball_mesh, _ring_mesh, _ripple_mesh, _jet_mesh, _flare_quad, Splinters._shard_mesh(), _column_mesh, _foam_mesh,
			_drop_mesh, _streak_mesh, _coin_mesh]:
		for fade: float in [0.0, 0.5]:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.transparency = fade
			root.add_child(mi)
			mi.scale = Vector3.ONE * 0.01
	var dc := Decal.new()
	dc.texture_albedo = _scorch
	dc.size = Vector3(0.05, 0.05, 0.05)
	root.add_child(dc)
	for m: Mesh in [_smoke_quad, _spark_quad, _flame_quad]:
		_emit(root, at, m, Color(1, 1, 1, 0.01), _ramp_smoke, 1, Vector3.UP, 0.0, 0.0, 0.0, 0.5, 0.01, 1.0, Vector3.ZERO, 1.0, 0.9, true)
	_emit(root, at, _quad, Color(1, 1, 1, 0.01), _fade, 1, Vector3.UP, 0.0, 0.0, 0.0, 0.5, 0.01, 1.0, Vector3.ZERO)
	var l := OmniLight3D.new()
	l.light_energy = 0.01
	l.omni_range = 0.1
	root.add_child(l)
	Splinters.pool(parent).spray(at, Vector3.UP, 1, Color.WHITE, Color.WHITE, 0.0, 0.02)
	for i in 6:
		await tree.process_frame
	if is_instance_valid(root):
		root.queue_free()


## Thả mọi tài nguyên dùng chung (gọi khi thế giới bị huỷ, khỏi báo rò tài nguyên lúc thoát).
static func release() -> void:
	_ready_fx = false
	_mat = null
	_quad = null
	_fade = null
	_fire_mat = null
	_jet_mat = null
	_smoke_mat = null
	_spark_quad = null
	_flare_quad = null
	_smoke_quad = null
	_jet_mesh = null
	_ball_mesh = null
	_ring_mesh = null
	_ripple_mesh = null
	_scorch = null
	_ramp_smoke = null
	_ramp_fire = null
	_ramp_spark = null
	_damp_early = null
	_column_mesh = null
	_foam_mesh = null
	_drop_mesh = null
	_blood_mesh = null
	_streak_mesh = null
	_tracer_mesh = null
	_flame_mat = null
	_flame_quad = null
	_coin_mesh = null
	_hit_mat = null
	_shakes.clear()
	Splinters.release()


# ---------- Texture vẽ bằng code ----------

## Đốm sáng tròn, lõi gắt (lửa, tia lửa, chớp).
static func _glow_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	return gt


static func _noise(freq: float, seed_v: int, oct := 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = oct
	n.seed = seed_v
	return n


## Ngọn lửa phụt từ nòng: u ngang thân lửa, v dọc từ miệng nòng (0) ra đầu lửa (1). Lõi trắng vàng, rìa cam đỏ.
static func _flame_tex() -> ImageTexture:
	var w := 48
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var nz := _noise(0.09, 11, 3)
	for y in h:
		var v := float(y) / float(h - 1)
		var width := lerpf(0.10, 0.40, smoothstep(0.0, 0.32, v)) * (1.0 - 0.75 * smoothstep(0.45, 1.0, v))
		for x in w:
			var u := (float(x) + 0.5) / float(w) - 0.5
			var n := nz.get_noise_2d(float(x) * 1.6, float(y)) * 0.5 + 0.5
			var q := absf(u) / maxf(width * (0.75 + 0.5 * n), 0.01)
			var core := exp(-q * q * 2.2)
			var i := core * pow(1.0 - v, 0.55) * (0.55 + 0.75 * n) * smoothstep(0.0, 0.06, v)
			var hot := clampf(core * (1.0 - v * 1.3) * 1.4, 0.0, 1.0)
			var c := Color(1.0, 0.38, 0.08).lerp(Color(1.0, 0.85, 0.5), hot).lerp(Color(1, 1, 0.92), hot * hot)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(i, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Bốn cụm khói (2x2) mép lởm chởm theo nhiễu, cho khói nòng, cột khói, bụi nước.
static func _puff_tex() -> ImageTexture:
	var s := 64
	var img := Image.create(s * 2, s * 2, false, Image.FORMAT_RGBA8)
	var nz := _noise(0.085, 5, 4)
	var nd := _noise(0.13, 9, 3)
	for f in 4:
		var ox := (f % 2) * s
		var oy := (f / 2) * s
		for y in s:
			for x in s:
				var px := (float(x) + 0.5) / s * 2.0 - 1.0
				var py := (float(y) + 0.5) / s * 2.0 - 1.0
				var r := sqrt(px * px + py * py)
				var n := nz.get_noise_2d(float(x + f * 200), float(y)) * 0.5 + 0.5
				# Mép mềm, trong lòng lốm đốm dày mỏng (không thành cục tròn rõ viền).
				var a := pow(clampf(1.0 - r * (0.92 + 0.35 * (1.0 - n)), 0.0, 1.0), 1.2) * (0.6 + 0.9 * n)
				a = clampf(a * 1.7, 0.0, 1.0)
				# Sáng phía trên, sẫm phía dưới: cụm khói có khối.
				var lit := 0.78 + 0.2 * (-py * 0.5 + 0.5) + (nd.get_noise_2d(float(x + f * 300), float(y)) * 0.5) * 0.18
				img.set_pixel(ox + x, oy + y, Color(lit, lit, lit, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Vết cháy xém + lỗ vỡ trên mạn tàu (decal).
static func _scorch_tex() -> ImageTexture:
	var s := 96
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var nz := _noise(0.07, 21, 4)
	var nh := _noise(0.16, 33, 2)
	for y in s:
		for x in s:
			var px := (float(x) + 0.5) / s * 2.0 - 1.0
			var py := (float(y) + 0.5) / s * 2.0 - 1.0
			var r := sqrt(px * px + py * py)
			var n := nz.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var soot := clampf((1.0 - r) * 1.5 + (n - 0.5) * 1.3, 0.0, 1.0)
			var hole := clampf((0.32 - r + (nh.get_noise_2d(float(x), float(y))) * 0.14) * 14.0, 0.0, 1.0)
			var c := lerpf(0.10, 0.025, hole)
			img.set_pixel(x, y, Color(c * 1.1, c * 0.95, c * 0.8, clampf(soot * 0.92 + hole, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Hai mặt phẳng bắt chéo nằm dọc trục -Z dài 1 (cho ngọn lửa phụt ra khỏi nòng).
static func _cross_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		var a := -axis * 0.5
		var b := axis * 0.5
		var tip := Vector3(0, 0, -1)
		for q: Array in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [b + tip, Vector2(1, 1)], [a, Vector2(0, 0)], [b + tip, Vector2(1, 1)], [a + tip, Vector2(0, 1)]]:
			st.set_uv(q[1])
			st.add_vertex(q[0])
	return st.commit()


# ---------- Hạt ----------

static func burst(parent: Node, pos: Vector3, color: Color, amount: int, dir: Vector3, spread: float,
		vmin: float, vmax: float, life: float, size: float, grow: float, grav: Vector3) -> void:
	_init_shared()
	_emit(parent, pos, _quad, color, _fade, amount, dir, spread, vmin, vmax, life, size, grow, grav)


static func _emit(parent: Node, pos: Vector3, mesh: Mesh, color: Color, ramp: Gradient, amount: int, dir: Vector3,
		spread: float, vmin: float, vmax: float, life: float, size: float, grow: float, grav: Vector3,
		damp := 0.0, explosive := 0.92, spin := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.one_shot = true
	p.emitting = false
	p.explosiveness = explosive
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size * 1.3
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0 / maxf(grow, 1.0)))
	if spin and grow > 1.5:
		# Khói nở nhanh lúc đầu rồi chậm dần.
		c.add_point(Vector2(0.12, 0.68))
		c.add_point(Vector2(0.4, 0.88))
	c.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = c
	p.color = color
	p.color_ramp = ramp
	if damp > 0.0:
		p.damping_min = damp * 0.8
		p.damping_max = damp * 1.2
		p.damping_curve = _damp_early
	if spin:
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -25.0
		p.angular_velocity_max = 25.0
		p.anim_offset_max = 1.0
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var t := p.get_tree().create_timer(life + 0.6)
	t.timeout.connect(p.queue_free)
	return p


## Gió đẩy khói (gia tốc ngang, m/s²), theo hướng gió của mưa trong weather.gd.
static func wind_push() -> Vector3:
	return Vector3(0.92, 0.0, 0.39) * (0.25 + 1.6 * Waves.wind)


static func _cam_dist(n: Node, pos: Vector3) -> float:
	var vp := n.get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	return cam.global_position.distance_to(pos) if cam != null else 0.0


static func _light_gone() -> void:
	_lights = maxi(0, _lights - 1)


## Đèn chớp ngắn (không đổ bóng); quá LIGHT_CAP đèn đang sống thì bỏ qua.
static func _flash_light(parent: Node, pos: Vector3, col: Color, energy: float, rng: float, dur: float) -> void:
	if _lights >= LIGHT_CAP:
		return
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.light_specular = 0.3
	parent.add_child(l)
	l.global_position = pos
	_lights += 1
	l.tree_exited.connect(_light_gone)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(l.queue_free)


static func _flare(parent: Node, pos: Vector3, size: float, dur: float, tint := Color(1.0, 0.78, 0.5)) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _flare_quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.set_instance_shader_parameter("tint", tint)
	mi.global_position = pos
	mi.scale = Vector3.ONE * size
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "transparency", 1.0, dur).set_ease(Tween.EASE_IN)
	tw.tween_property(mi, "scale", Vector3.ONE * size * 1.35, dur)
	tw.chain().tween_callback(mi.queue_free)


# ---------- Pháo bắn ----------

## Lửa phụt nòng pháo: ngọn lửa dài theo hướng bắn, chớp sáng, tia lửa, đèn chớp và cụm khói dày trôi theo gió.
## size: 1 = pháo mạn, ~0.35 súng quay.
static func muzzle_blast(parent: Node, pos: Vector3, dir: Vector3, size := 1.0, light := true) -> void:
	prewarm()
	var d := dir.normalized()
	var cd := _cam_dist(parent, pos)
	var near := cd < NEAR
	if near:
		var jet := MeshInstance3D.new()
		jet.mesh = _jet_mesh
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(jet)
		var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.FORWARD
		jet.global_transform = Transform3D(Basis.looking_at(d, up).rotated(d, randf() * PI), pos - d * 0.2 * size)
		var L := randf_range(5.0, 6.6) * size
		var W := randf_range(2.2, 2.8) * size
		jet.scale = Vector3(W * 0.5, W * 0.5, L * 0.3)
		var tw := jet.create_tween()
		tw.tween_property(jet, "scale", Vector3(W, W, L), 0.045).set_ease(Tween.EASE_OUT)
		tw.tween_property(jet, "scale", Vector3(W * 1.3, W * 1.3, L * 1.15), 0.12)
		var tf := jet.create_tween()
		tf.tween_property(jet, "transparency", 1.0, 0.16).set_ease(Tween.EASE_IN)
		tf.tween_callback(jet.queue_free)
		_flare(parent, pos + d * 0.7 * size, 3.8 * size, 0.12)
		if cd < 130.0:
			# Gần mới thấy: tia lửa và mấy cụm lửa cuộn ra cùng khói.
			_emit(parent, pos + d * 0.4 * size, _spark_quad, Color(1, 0.8, 0.5), _ramp_spark, int(8 * size) + 2, d, 22.0,
				7.0 * size, 20.0 * size, 0.5, 0.11 * maxf(size, 0.5), 1.0, Vector3(0, -9.0, 0))
			_emit(parent, pos + d * 0.8 * size, _spark_quad, Color(1, 0.7, 0.35), _ramp_fire, 5, d, 14.0,
				4.0 * size, 9.0 * size, 0.22, 1.3 * size, 1.6, Vector3.ZERO, 0.0, 0.95, true)
		if light:
			_flash_light(parent, pos + d * 1.2 * size, Color(1.0, 0.72, 0.42), 9.0 * size, 16.0 * size, 0.09)
	# Khói thuốc súng: phụt mạnh ra vài mét rồi khựng lại, nở to, trôi theo gió và bốc lên.
	var n := (8 if near else 4) if size > 0.6 else (4 if near else 2)
	_emit(parent, pos + d * 0.8 * size, _smoke_quad, Color(0.86, 0.85, 0.82, 0.8), _ramp_smoke, n, d, 14.0,
		7.0 * size, 18.0 * size, 6.0 if size > 0.6 else 2.6, 4.4 * size, 3.2, wind_push() + Vector3(0, 0.35, 0),
		42.0 * size, 0.97, true)


static func cannon_smoke(parent: Node, pos: Vector3, dir: Vector3) -> void:
	muzzle_blast(parent, pos, dir, 1.0)


## Súng tay: chớp lửa nòng, tia lửa, đèn chớp và khói thuốc súng lơ lửng lâu.
## flash = false: chỉ khói (vd súng quay đã có muzzle_blast, hoặc bắn hai cụm khói).
static func pistol_smoke(parent: Node, pos: Vector3, dir: Vector3, flash := true) -> void:
	if not juice:
		burst(parent, pos, Color(0.92, 0.92, 0.90, 0.6), 5, dir, 12.0, 0.8, 2.2, 1.0, 0.7, 3.0, Vector3(0, 0.4, 0))
		burst(parent, pos, Color(1.0, 0.78, 0.35, 0.95), 3, dir, 6.0, 2.0, 4.0, 0.1, 0.25, 1.4, Vector3.ZERO)
		return
	prewarm()
	var d := dir.normalized()
	var cd := _cam_dist(parent, pos)
	if cd > NEAR:
		return
	var low := _low()
	if flash and _room():
		var jet := _mesh_at(parent, _jet_mesh, pos - d * 0.08, "gun")
		var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.FORWARD
		jet.global_basis = Basis.looking_at(d, up).rotated(d, randf() * PI)
		jet.scale = Vector3(0.28, 0.28, 0.7)
		var tw := jet.create_tween()
		tw.tween_property(jet, "scale", Vector3(0.62, 0.62, 1.55), 0.04).set_ease(Tween.EASE_OUT)
		tw.tween_property(jet, "transparency", 1.0, 0.08)
		tw.tween_callback(jet.queue_free)
		_flare(parent, pos + d * 0.25, 1.15, 0.1)
		if cd < 30.0:
			_flash_light(parent, pos + d * 0.5, Color(1.0, 0.72, 0.42), 3.5, 7.0, 0.1)
		if not low and cd < 40.0:
			_part(parent, pos + d * 0.2, _streak_mesh, Color(1.0, 0.75, 0.35), _ramp_spark, 7, d, 24.0, 5.0, 13.0, 0.25, 0.16,
				Vector3(0, -6.0, 0), "gun")
	# Khói: phụt ra một đoạn rồi khựng lại, nở to, trôi theo gió.
	_part(parent, pos + d * 0.35, _smoke_quad, Color(0.90, 0.89, 0.86, 0.6), _ramp_smoke, 3 if low or cd > 25.0 else 5, d, 16.0, 1.5, 7.0,
		1.6 if low else (2.2 if cd > 25.0 else 3.2), 1.1, wind_push() * 0.45 + Vector3(0, 0.22, 0), "smoke", 11.0, 3.4, true)


## Vệt đạn: một tia sáng ngắn lao từ nòng tới đích.
static func tracer(parent: Node, a: Vector3, b: Vector3) -> void:
	if not juice:
		return
	prewarm()
	var len := a.distance_to(b)
	if len < 1.5 or _cam_dist(parent, a.lerp(b, 0.5)) > NEAR or not _room():
		return
	var d := (b - a) / len
	var seg := minf(5.0, len * 0.7)
	var mi := _mesh_at(parent, _tracer_mesh, a + d * seg * 0.5, "tracer")
	var side := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.global_basis = Basis(side * 0.07, d * seg, side.cross(d).normalized() * 0.07)
	mi.set_instance_shader_parameter("tint", Color(1.0, 0.82, 0.45, 0.9))
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", b - d * seg * 0.5, clampf(len / 260.0, 0.04, 0.16))
	tw.tween_property(mi, "transparency", 1.0, 0.05)
	tw.tween_callback(mi.queue_free)


## Máu khi trúng đòn: chùm giọt văng theo hướng đòn (dir) và một màn sương đỏ.
static func blood(parent: Node, pos: Vector3, dir := Vector3.ZERO) -> void:
	if not juice:
		burst(parent, pos, Color(0.55, 0.05, 0.05, 0.9), 7, Vector3.UP, 70.0, 1.0, 3.0, 0.45, 0.14, 1.3, Vector3(0, -9, 0))
		return
	prewarm()
	if _cam_dist(parent, pos) > 70.0:
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	_part(parent, pos, _blood_mesh, Color(0.55, 0.012, 0.008), _fade, 14 if _low() else 30, (d + Vector3(0, 0.45, 0)).normalized(),
		38.0, 1.5, 5.5, 0.65, 0.23, Vector3(0, -12.0, 0), "blood")
	if _cam_dist(parent, pos) > 30.0:
		return
	_part(parent, pos, _smoke_quad, Color(0.5, 0.015, 0.015, 0.9), _ramp_smoke, 5, d, 40.0, 0.6, 1.8, 0.5, 0.75,
		Vector3(0, -1.5, 0), "blood", 0.0, 2.2, true)


## Đạn rơi xuống biển: cột nước dựng lên rồi đổ, vành bọt loang, giọt nước toé và bụi nước.
static func splash(parent: Node, pos: Vector3, scale := 1.0) -> void:
	if not juice:
		burst(parent, pos, Color(0.95, 0.98, 1.0, 0.9), 14, Vector3.UP, 16.0, 6.0, 13.0, 1.1, 1.4, 2.0, Vector3(0, -16, 0))
		return
	prewarm()
	var cd := _cam_dist(parent, pos)
	if cd > 900.0 or not _room():
		return
	var low := _low()
	var s := scale * randf_range(0.85, 1.15)
	for i in (1 if low or cd > 350.0 else 2):
		var h := (7.5 if i == 0 else 3.6) * s
		var r := (0.7 if i == 0 else 1.3) * s
		var col := _mesh_at(parent, _column_mesh, pos, "column")
		col.scale = Vector3(r * 0.5, 0.3, r * 0.5)
		col.set_instance_shader_parameter("seed", randf() * 10.0)
		col.set_instance_shader_parameter("t", 0.0)
		var dur := 1.55 if i == 0 else 1.15
		var tw := col.create_tween().set_parallel(true)
		tw.tween_property(col, "scale", Vector3(r, h, r), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(col, "global_position", pos + Vector3.UP * h * 0.5, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(col, "scale", Vector3(r * 1.7, h * 0.25, r * 1.7), dur - 0.34).set_delay(0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(col, "global_position", pos + Vector3.UP * h * 0.08, dur - 0.34).set_delay(0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_method(func(v: float) -> void: col.set_instance_shader_parameter("t", v), 0.0, 1.0, dur)
		tw.chain().tween_callback(col.queue_free)
	var ring := _mesh_at(parent, _foam_mesh, pos + Vector3.UP * 0.18, "ring")
	ring.rotation.y = randf() * TAU
	ring.scale = Vector3.ONE * 1.0 * s
	ring.set_instance_shader_parameter("seed", randf() * 10.0)
	ring.set_instance_shader_parameter("t", 0.0)
	var rw := ring.create_tween().set_parallel(true)
	rw.tween_property(ring, "scale", Vector3.ONE * 8.0 * s, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rw.tween_method(func(v: float) -> void: ring.set_instance_shader_parameter("t", v), 0.0, 1.0, 2.4)
	rw.chain().tween_callback(ring.queue_free)
	if cd < 300.0:
		_part(parent, pos + Vector3.UP * 0.5, _drop_mesh, Color(0.93, 0.97, 1.0, 0.9), _fade, 12 if low else 34, Vector3.UP, 30.0,
			6.0 * s, 16.0 * s, 1.5, 0.3 * s, Vector3(0, -16.0, 0), "drop")
	if not low:
		_part(parent, pos + Vector3.UP * 1.0, _smoke_quad, Color(0.94, 0.97, 1.0, 0.55), _ramp_smoke, 6, Vector3.UP, 45.0, 2.0,
			6.0 * s, 2.2, 2.4 * s, wind_push() * 0.6 + Vector3(0, -2.0, 0), "mist", 3.0, 2.4, true)


# ---------- Trúng thân tàu ----------

const RAW_WOOD := Color(0.70, 0.54, 0.34)


## Đạn trúng thân tàu: dăm gỗ, mảnh ván văng ra (rơi xuống boong / nước), khói bụi và vết vỡ cháy xém.
## ship: tàu bị trúng (null: chỉ có hạt và ít mảnh gỗ); amount: sát thương (to thì văng nhiều).
static func hull_hit(parent: Node, pos: Vector3, ship: Node = null, amount := 10.0) -> void:
	prewarm()
	burst(parent, pos, Color(0.40, 0.27, 0.15, 1.0), 6, Vector3.UP, 60.0, 4.0, 11.0, 0.8, 0.35, 1.2, Vector3(0, -14, 0))
	var dist := _cam_dist(parent, pos)
	if dist > 650.0:
		return
	var n := clampi(int(5.0 + amount * 0.45), 5, 16)
	if dist > 300.0:
		n = maxi(2, n / 3)
	var sh := ship as Ship
	if sh == null or not is_instance_valid(sh.visual):
		_emit(parent, pos, _smoke_quad, Color(0.32, 0.30, 0.28, 0.75), _ramp_smoke, 4, Vector3.UP, 40.0, 1.0, 3.0, 2.2, 2.4, 2.6, Vector3(0, 0.8, 0), 0.0, 0.9, true)
		Splinters.pool(parent).spray(pos, Vector3.UP, maxi(2, n / 2), RAW_WOOD.darkened(0.3), RAW_WOOD)
		return
	# Điểm trúng đưa về đúng mặt ván ngoài thân (hộp va chạm rộng hơn thân thật).
	var p: Dictionary = sh.prof
	var local := sh.visual.to_local(pos)
	var side := 1.0 if local.x >= 0.0 else -1.0
	var t := ShipLayout.t_of(p, local.z)
	var y := clampf(local.y, 0.35, ShipBuilder.deck_y(p, t) + 0.5)
	var surf_l := Vector3(side * ShipBuilder.half_breadth(p, t, minf(y, ShipBuilder.deck_y(p, t))), y, local.z)
	var surf := sh.visual.to_global(surf_l)
	var normal := (sh.visual.global_basis * Vector3(side, 0.3, 0.0)).normalized()
	var paint: Color = ShipBuilder.colors(sh.spec, sh.faction)["hull"]
	Splinters.pool(parent).spray(surf, normal, n, paint.lerp(RAW_WOOD, 0.2), RAW_WOOD, 1.0, 1.0, 0.35)
	_emit(parent, surf + normal * 0.6, _smoke_quad, Color(0.30, 0.28, 0.26, 0.7), _ramp_smoke, 4, normal, 35.0, 3.0, 6.0, 1.7, 2.2, 2.8,
		wind_push() + Vector3(0, 2.4, 0), 0.0, 0.9, true)
	if dist < 150.0:
		_emit(parent, surf, _spark_quad, Color(1, 0.75, 0.4), _ramp_spark, 6, normal, 50.0, 4.0, 10.0, 0.35, 0.09, 1.0, Vector3(0, -9, 0))
	hit_mark(sh, surf_l + Vector3(side * 0.05, 0, 0), side, amount)


## Vết vỡ cháy xém trên mạn (decal gắn theo tàu, mỗi tàu tối đa 10 vết; sửa tàu thì xoá).
static func hit_mark(sh: Ship, local: Vector3, side: float, amount: float) -> void:
	if local.y < 0.3:
		return
	var marks: Array = sh.get_meta("fx_marks", [])
	marks = marks.filter(func(m: Variant) -> bool: return is_instance_valid(m))
	if marks.size() >= 10:
		(marks.pop_front() as Node).queue_free()
	var dc := Decal.new()
	dc.texture_albedo = _scorch
	var r := clampf(0.8 + amount * 0.025, 0.8, 1.8) * randf_range(0.85, 1.15)
	dc.size = Vector3(r * 2.0, 1.4, r * 2.0)
	dc.normal_fade = 0.35
	dc.upper_fade = 0.15
	dc.lower_fade = 0.15
	dc.distance_fade_enabled = true
	dc.distance_fade_begin = 160.0
	dc.distance_fade_length = 60.0
	sh.visual.add_child(dc)
	var b := Basis(Vector3.UP, Vector3(side, 0, 0), Vector3(0, 0, -side))
	dc.transform = Transform3D(Basis(Vector3(side, 0, 0), randf() * TAU) * b, local)
	marks.append(dc)
	sh.set_meta("fx_marks", marks)


static func clear_marks(sh: Node) -> void:
	for m: Variant in sh.get_meta("fx_marks", []):
		if is_instance_valid(m):
			(m as Node).queue_free()
	sh.set_meta("fx_marks", [])


## Đạn trúng tường đá / tháp pháo: bụi và đá vụn.
static func stone_hit(parent: Node, pos: Vector3) -> void:
	prewarm()
	dust(parent, pos)
	if _cam_dist(parent, pos) < 400.0:
		Splinters.pool(parent).spray(pos, Vector3.UP, 7, Color(0.42, 0.40, 0.37), Color(0.62, 0.59, 0.54), 0.8, 1.0, 0.0, Splinters.STONE)


static func dust(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.78, 0.70, 0.52, 0.8), 8, Vector3.UP, 50.0, 2.0, 6.0, 1.0, 1.6, 2.5, Vector3(0, -6, 0))


# ---------- Vụ nổ ----------

## Vụ nổ: quả cầu lửa, chớp sáng, sóng xung kích (vòng trên mặt nước + khúc xạ trong không khí),
## cột khói đen, tia lửa, mảnh vỡ, cột nước nếu nổ sát mặt biển, và rung màn hình theo khoảng cách.
## scale: 1 = thùng thuốc nổ; ~0.7 đạn cối; ~1.6 kho thuốc súng.
static func explosion(parent: Node, pos: Vector3, scale := 1.0) -> void:
	prewarm()
	var s := scale
	shake(clampf(0.5 + 0.4 * s, 0.3, 1.2), 0.45 + 0.35 * s, pos, 90.0 + 120.0 * s)
	var dist := _cam_dist(parent, pos)
	var up := Vector3.UP
	var wh := Waves.height(pos.x, pos.z)
	var low := pos.y < wh + 4.0
	# Cột khói đen bốc cao, trôi theo gió (thấy được từ xa).
	_emit(parent, pos + up * 2.5 * s, _smoke_quad, Color(0.11, 0.10, 0.09, 1.0), _ramp_smoke, int(16 * s) + 10, up, 24.0,
		5.0 * s, 16.0 * s, 9.0, 10.0 * s, 2.4, wind_push() + Vector3(0, 2.2, 0), 10.0 * s, 0.85, true)
	if dist > 1000.0:
		return
	_flare(parent, pos + up * 1.5 * s, 13.0 * s, 0.22)
	_flash_light(parent, pos + up * 3.0 * s, Color(1.0, 0.62, 0.30), 12.0, 40.0 * s, 0.6)
	for i in 6:
		var r := (4.6 if i == 0 else randf_range(2.4, 3.4)) * s
		var off := up * 1.2 * s if i == 0 else (Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(2.6, 4.4) + up * randf_range(0.4, 5.0)) * s
		_fireball(parent, pos + off, r, randf_range(1.0, 1.4) + 0.15 * s, 0.025 * i)
	if dist < 600.0:
		_ripple(parent, pos + up * 1.5 * s, 22.0 * s, 0.2)
	if low:
		_ring(parent, Vector3(pos.x, wh + 0.25, pos.z), 34.0 * s, 1.15)
		# Cột nước tung lên rồi đổ xuống.
		_emit(parent, Vector3(pos.x, wh, pos.z), _smoke_quad, Color(0.95, 0.97, 0.99, 1.0), _ramp_smoke, int(22 * s) + 6, up, 13.0,
			10.0 * s, 26.0 * s, 2.3, 4.2 * s, 2.2, Vector3(0, -15.0, 0), 0.0, 0.95, true)
		splash(parent, Vector3(pos.x, wh, pos.z), 1.3 * s)
	# Tia lửa / than hồng văng tứ phía.
	_emit(parent, pos + up * s, _spark_quad, Color(1, 0.8, 0.5), _ramp_spark, int(28 * s) + 6, up, 80.0,
		9.0 * s, 26.0 * s, 1.5, 0.17 * s, 1.0, Vector3(0, -12.0, 0))
	# Mảnh vỡ: nổ trên / sát tàu thì văng gỗ theo màu tàu, còn không thì ván thùng.
	var paint := RAW_WOOD.darkened(0.35)
	for nd: Node in parent.get_tree().get_nodes_in_group("ships"):
		var sh := nd as Ship
		if sh != null and sh.global_position.distance_to(pos) < sh.half_len + 6.0:
			paint = ShipBuilder.colors(sh.spec, sh.faction)["hull"]
			break
	if dist < 650.0:
		Splinters.pool(parent).spray(pos + up * 0.8 * s, up, int(20 * s) + 4, paint.lerp(RAW_WOOD, 0.2), RAW_WOOD, 1.5, 1.15 * maxf(s, 0.8), 0.0)


## Sóng xung kích riêng (cho vụ nổ trên boong cao, chỗ explosion() không vẽ vòng trên nước):
## vòng sóng lan trên mặt biển quanh chân vụ nổ + lớp không khí khúc xạ nở ra.
static func shock_ring(parent: Node, pos: Vector3, radius: float) -> void:
	prewarm()
	if _cam_dist(parent, pos) > 900.0:
		return
	_ring(parent, Vector3(pos.x, Waves.height(pos.x, pos.z) + 0.25, pos.z), radius, 1.0 + radius * 0.008)
	_ripple(parent, pos + Vector3.UP * 1.5, radius * 0.75, 0.22)


## Ngòi nổ đang cháy: tia lửa toé liên tục + làn khói mỏng (gắn vào đầu ngòi, tự tắt khi nút bị xoá).
static func fuse_sparks(parent: Node3D) -> Node3D:
	prewarm()
	var root := Node3D.new()
	parent.add_child(root)
	for k in 2:
		var p := CPUParticles3D.new()
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.direction = Vector3.UP
		if k == 0:
			p.mesh = _spark_quad
			p.amount = 28
			p.lifetime = 0.5
			p.explosiveness = 0.0
			p.randomness = 0.6
			p.spread = 75.0
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 3.6
			p.gravity = Vector3(0, -7.0, 0)
			p.scale_amount_min = 0.035
			p.scale_amount_max = 0.08
			p.color = Color(1, 0.85, 0.5)
			p.color_ramp = _ramp_spark
		else:
			p.mesh = _smoke_quad
			p.amount = 7
			p.lifetime = 1.8
			p.spread = 18.0
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 0.9
			p.gravity = wind_push() * 0.3 + Vector3(0, 0.5, 0)
			p.scale_amount_min = 0.25
			p.scale_amount_max = 0.45
			var c := Curve.new()
			c.add_point(Vector2(0.0, 0.35))
			c.add_point(Vector2(1.0, 1.0))
			p.scale_amount_curve = c
			p.color = Color(0.55, 0.53, 0.5, 0.45)
			p.color_ramp = _ramp_smoke
			p.angle_min = -180.0
			p.angle_max = 180.0
		root.add_child(p)
		p.emitting = true
	return root


static func _fireball(parent: Node, pos: Vector3, r: float, dur: float, delay: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _ball_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(1.0, 1.15, 1.0) * r * 0.12
	mi.set_instance_shader_parameter("seed", randf() * 10.0)
	mi.set_instance_shader_parameter("t", 0.0)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.0, 1.15, 1.0) * r * 1.3, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_delay(delay)
	tw.tween_method(func(v: float) -> void: mi.set_instance_shader_parameter("t", v), 0.0, 1.0, dur).set_delay(delay)
	tw.tween_property(mi, "global_position", pos + Vector3.UP * r * 1.1, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(delay)
	tw.chain().tween_callback(mi.queue_free)


static func _ring(parent: Node, pos: Vector3, radius: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3.ONE * radius * 0.08
	mi.set_instance_shader_parameter("seed", randf() * 10.0)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mi.set_instance_shader_parameter("t", v), 0.0, 1.0, dur)
	tw.chain().tween_callback(mi.queue_free)


static func _ripple(parent: Node, pos: Vector3, radius: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _ripple_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * radius * 0.1
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(v: float) -> void: mi.set_instance_shader_parameter("t", v), 0.0, 1.0, dur)
	tw.chain().tween_callback(mi.queue_free)


# ---------- Juice: công cụ chung ----------

static func _low() -> bool:
	return Settings.quality <= 0


static func _room() -> bool:
	return juice_live < JUICE_CAP


static func _gone() -> void:
	juice_live = maxi(0, juice_live - 1)


static func _track(n: Node, tag: String) -> void:
	juice_live += 1
	juice_count[tag] = int(juice_count.get(tag, 0)) + 1
	n.tree_exited.connect(_gone)


static func _mesh_at(parent: Node, mesh: Mesh, pos: Vector3, tag: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	_track(mi, tag)
	return mi


## Một chùm hạt có giới hạn số nút sống. Mesh vệt (_streak) thì xoay theo hướng bay.
static func _part(parent: Node, pos: Vector3, mesh: Mesh, color: Color, ramp: Gradient, amount: int, dir: Vector3,
		spread: float, vmin: float, vmax: float, life: float, size: float, grav: Vector3, tag: String,
		damp := 0.0, grow := 1.0, spin := false) -> void:
	if not _room():
		return
	var p := _emit(parent, pos, mesh, color, ramp, amount, dir, spread, vmin, vmax, life, size, grow, grav, damp, 0.95, spin)
	if mesh is ArrayMesh:
		p.particle_flag_align_y = true
	_track(p, tag)


static func _chip_mat(add: bool, energy: float) -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _glow_tex()
	if add:
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/fx_add.gdshader")
		s.set_shader_parameter("tex", m.albedo_texture)
		s.set_shader_parameter("billboard", false)
		s.set_shader_parameter("energy", energy)
		return s
	return m


## Hai mặt bắt chéo dọc trục Y (giọt / tia kéo dài), rộng w, dài len lần kích thước hạt.
static func _streak(w: float, len: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var a := -axis * w * 0.5
		var b := axis * w * 0.5
		var u := Vector3(0, len * 0.5, 0)
		for q: Array in [[a - u, Vector2(0, 0)], [b - u, Vector2(1, 0)], [b + u, Vector2(1, 1)], [a - u, Vector2(0, 0)], [b + u, Vector2(1, 1)], [a + u, Vector2(0, 1)]]:
			st.set_color(Color.WHITE)
			st.set_uv(q[1])
			st.add_vertex(q[0])
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## Lưỡi lửa: đốm mép rách theo nhiễu, lõi sáng.
static func _lick_tex() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var nz := _noise(0.075, 41, 4)
	for y in s:
		for x in s:
			var px := (float(x) + 0.5) / s * 2.0 - 1.0
			var py := (float(y) + 0.5) / s * 2.0 - 1.0
			# Đầu nhọn phía trên, bụng tròn phía dưới.
			var r := sqrt(px * px * lerpf(3.2, 1.2, clampf(py * 0.5 + 0.5, 0.0, 1.0)) + py * py)
			var n := nz.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var a := clampf((1.0 - r) * 1.7 + (n - 0.55) * 1.6, 0.0, 1.0) * clampf((1.0 - r) * 4.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------- Juice: cận chiến ----------

## Loé trắng cả người trúng đòn (~0,1 giây).
static func flash_body(body: Node3D) -> void:
	if not juice or body == null or not body.is_inside_tree():
		return
	prewarm()
	if _cam_dist(body, body.global_position) > 40.0:
		return
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	for m: Node in meshes:
		(m as MeshInstance3D).material_overlay = _hit_mat
	juice_count["flash"] = int(juice_count.get("flash", 0)) + 1
	# Tween gắn vào thân người: người bị xoá thì tween mất theo.
	var tw := body.create_tween()
	tw.tween_interval(0.09)
	tw.tween_callback(_unflash.bind(body))


static func _unflash(body: Node3D) -> void:
	for m: Node in body.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).material_overlay == _hit_mat:
			(m as MeshInstance3D).material_overlay = null


## Chớp tại điểm chạm của lưỡi kiếm.
static func impact(parent: Node, pos: Vector3, dir: Vector3) -> void:
	if not juice:
		return
	prewarm()
	if _cam_dist(parent, pos) > 30.0:
		return
	_flare(parent, pos, 0.42, 0.08, Color(0.75, 0.6, 0.45))
	_part(parent, pos, _streak_mesh, Color(1.0, 0.82, 0.55), _ramp_spark, 6, dir.normalized() if dir.length() > 0.01 else Vector3.UP,
		70.0, 3.0, 8.0, 0.18, 0.13, Vector3(0, -6.0, 0), "impact")


## Kiếm chạm kiếm (đỡ được): chùm tia lửa thép bắn toé, chớp sáng.
static func clang(parent: Node, pos: Vector3) -> void:
	if not juice:
		return
	prewarm()
	_flare(parent, pos, 0.55, 0.11, Color(0.85, 0.68, 0.45))
	_flash_light(parent, pos, Color(1.0, 0.8, 0.5), 3.0, 5.0, 0.15)
	_part(parent, pos, _streak_mesh, Color(1.0, 0.8, 0.4), _ramp_spark, 14 if _low() else 30, Vector3.UP, 120.0, 3.0, 9.0, 0.45,
		0.15, Vector3(0, -11.0, 0), "clang")


## Khựng hình rất ngắn khi đòn trúng (thế giới gần như đứng lại), không lặp dồn dập.
static func hit_stop(sec := 0.065) -> void:
	if not juice:
		return
	var now := Time.get_ticks_msec()
	if now < _stop_next:
		return
	_stop_until = now + int(sec * 1000.0)
	_stop_next = now + 280
	juice_count["stop"] = int(juice_count.get("stop", 0)) + 1


## Hệ số nhân Engine.time_scale (world gọi mỗi khung).
static func time_factor() -> float:
	return 0.05 if Time.get_ticks_msec() < _stop_until else 1.0


## Giật camera một cái (ngẩng lên + lắc ngang), tự hồi.
static func kick(up: float, side := 0.0) -> void:
	if not juice:
		return
	_kick = Vector3(up, side, Time.get_ticks_msec() * 0.001)
	juice_count["kick"] = int(juice_count.get("kick", 0)) + 1


static func kick_now() -> Vector2:
	var t := Time.get_ticks_msec() * 0.001 - _kick.z
	if t < 0.0 or t > 0.22:
		return Vector2.ZERO
	var f := sin(minf(t / 0.05, 1.0) * PI * 0.5) * pow(1.0 - t / 0.22, 2.0)
	return Vector2(_kick.x, _kick.y) * f


# ---------- Juice: cháy ----------

## Đám lửa sống lâu gắn vào một chỗ cháy (con của thân tàu): lưỡi lửa, than hồng bay và cột khói cuộn.
static func fire_emitter(parent: Node3D, at: Vector3) -> Node3D:
	prewarm()
	var root := Node3D.new()
	parent.add_child(root)
	root.position = at
	juice_count["fire"] = int(juice_count.get("fire", 0)) + 1
	var low := _low()
	# Lưỡi lửa (cộng sáng) theo tàu; than hồng và khói ở toạ độ thế giới nên bị bỏ lại phía sau khi tàu chạy.
	var flame := _loop(root, _flame_quad, 18 if low else 34, 0.85, 1.0, 2.8, 14.0, Vector3(0, 2.8, 0), 1.2, 2.3, true)
	flame.position.y = 0.6
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.75
	flame.color_ramp = _ramp([0.0, 0.12, 0.55, 1.0], [Color(1, 0.85, 0.45, 0), Color(1, 0.72, 0.28, 1), Color(0.95, 0.32, 0.05, 0.85), Color(0.35, 0.04, 0.0, 0)])
	flame.scale_amount_curve = _curve([Vector2(0, 0.65), Vector2(0.25, 1.0), Vector2(1, 0.2)])
	var smoke := _loop(root, _smoke_quad, 11 if low else 24, 3.2 if low else 5.0, 1.2, 2.4, 14.0, wind_push() * 0.7 + Vector3(0, 0.9, 0), 2.8, 4.2, false)
	smoke.position.y = 1.9
	smoke.color_ramp = _ramp([0.0, 0.12, 0.5, 1.0], [Color(0.16, 0.10, 0.07, 0), Color(0.13, 0.11, 0.10, 0.85), Color(0.19, 0.18, 0.17, 0.6), Color(0.3, 0.3, 0.3, 0)])
	smoke.scale_amount_curve = _curve([Vector2(0, 0.28), Vector2(0.3, 0.7), Vector2(1, 1.45)])
	if not low:
		var ember := _loop(root, _spark_quad, 14, 1.8, 1.5, 4.0, 35.0, wind_push() + Vector3(0, 0.6, 0), 0.05, 0.11, false)
		ember.position.y = 0.6
		ember.color = Color(1.0, 0.7, 0.3)
		ember.color_ramp = _ramp_spark
	return root


static func fire_stop(root: Node3D) -> void:
	if not is_instance_valid(root):
		return
	var left := 0.0
	for c: Node in root.get_children():
		var p := c as CPUParticles3D
		if p != null:
			p.emitting = false
			left = maxf(left, p.lifetime)
	var tw := root.create_tween()
	tw.tween_interval(left)
	tw.tween_callback(root.queue_free)


static func _loop(root: Node3D, mesh: Mesh, amount: int, life: float, vmin: float, vmax: float, spread: float, grav: Vector3,
		smin: float, smax: float, local: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.local_coords = local
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.randomness = 0.4
	p.angle_min = -20.0 if mesh == _flame_quad else -180.0
	p.angle_max = 20.0 if mesh == _flame_quad else 180.0
	p.anim_offset_max = 1.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-20, -6, -20), Vector3(40, 30, 40))
	p.visibility_range_end = 900.0
	root.add_child(p)
	p.emitting = true
	return p


static func _ramp(off: Array, col: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(off)
	g.colors = PackedColorArray(col)
	return g


static func _curve(pts: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 2.0
	for v: Vector2 in pts:
		c.add_point(v)
	return c


# ---------- Juice: nhặt đồ ----------

## Đồng vàng bay vòng cung từ chỗ nhặt về người / tàu, lấp lánh, và số vàng nổi lên.
static func loot_pickup(parent: Node, from: Vector3, to: Node3D, gold: int, to_up := 1.2) -> void:
	if not juice or to == null:
		return
	prewarm()
	if _cam_dist(parent, from) > 200.0 or not _room():
		return
	_part(parent, from + Vector3.UP * 0.5, _spark_quad, Color(1.0, 0.85, 0.35), _ramp_spark, 16, Vector3.UP, 70.0, 1.5, 5.0, 0.7,
		0.16, Vector3(0, -6.0, 0), "sparkle")
	_flare(parent, from + Vector3.UP * 0.6, 1.4, 0.25, Color(1.0, 0.82, 0.35))
	var dest: WeakRef = weakref(to)
	for i in clampi(4 + gold / 40, 4, 12):
		if not _room():
			break
		var c := _mesh_at(parent, _coin_mesh, from + Vector3.UP * 0.5, "coin")
		c.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var a := c.global_position
		var big := clampf(_cam_dist(parent, from) / 16.0, 1.0, 2.6)
		c.scale = Vector3.ONE * big
		var side := Vector3(randf_range(-1.5, 1.5), randf_range(2.0, 4.2), randf_range(-1.5, 1.5))
		var tw := c.create_tween()
		tw.tween_interval(i * 0.035)
		tw.tween_method(func(k: float) -> void:
			var t3 := dest.get_ref() as Node3D
			if t3 == null:
				return
			var b := t3.global_position + Vector3.UP * to_up
			c.global_position = a.lerp(b, k * k) + side * sin(k * PI)
			c.rotate_x(0.35)
			c.scale = Vector3.ONE * big * (1.0 - 0.5 * k), 0.0, 1.0, randf_range(0.6, 0.8))
		tw.tween_callback(c.queue_free)
	var lb := Label3D.new()
	lb.text = "+%d" % gold
	lb.font_size = 96
	lb.outline_size = 22
	lb.pixel_size = 0.00065
	lb.fixed_size = true
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.modulate = Color(1.0, 0.82, 0.32)
	lb.outline_modulate = Color(0.16, 0.09, 0.02)
	parent.add_child(lb)
	lb.add_to_group("goldtext")      # cảnh phim ẩn đi cho sạch khung hình
	lb.global_position = from + Vector3.UP * 1.6
	_track(lb, "goldtext")
	var lw := lb.create_tween().set_parallel(true)
	lw.tween_property(lb, "global_position", from + Vector3.UP * 4.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lw.tween_property(lb, "modulate:a", 0.0, 0.45).set_delay(0.95)
	lw.tween_property(lb, "outline_modulate:a", 0.0, 0.45).set_delay(0.95)
	lw.chain().tween_callback(lb.queue_free)


# ---------- Rung màn hình ----------

## Rung camera đang dùng. at: điểm phát (Vector3) thì yếu dần theo khoảng cách tới camera, hết hẳn ở radius m;
## null: rung đủ mức (vd tàu mình trúng đạn). Nhiều cú rung cùng lúc: lấy cú mạnh nhất.
static func shake(strength: float, duration: float, at: Variant = null, radius := 120.0) -> void:
	var k := 1.0
	if at != null:
		var tree := Engine.get_main_loop() as SceneTree
		var cam := tree.root.get_camera_3d() if tree != null else null
		if cam == null:
			return
		var d := cam.global_position.distance_to(at as Vector3)
		k = clampf(1.0 - d / radius, 0.0, 1.0)
		k *= k
	var a := strength * k
	if a < 0.01:
		return
	var now := Time.get_ticks_msec() * 0.001
	_shakes = _shakes.filter(func(e: Array) -> bool: return now - float(e[1]) < float(e[2]))
	if _shakes.size() >= 8:
		_shakes.pop_front()
	_shakes.append([a, now, maxf(duration, 0.05)])


## Mức rung hiện tại (0 = đứng yên, ~1 = vụ nổ sát bên).
static func shake_amount() -> float:
	var now := Time.get_ticks_msec() * 0.001
	var m := 0.0
	for e: Array in _shakes:
		var f := 1.0 - (now - float(e[1])) / float(e[2])
		if f > 0.0:
			m = maxf(m, float(e[0]) * f * f)
	return minf(m, 1.2)


## Áp rung vào camera (gọi mỗi khung SAU khi đã đặt vị trí / hướng camera).
## local = true: camera con của tay quay (character): đặt thẳng rotation cục bộ.
static func apply_shake(cam: Camera3D, local := false) -> void:
	var a := shake_amount()
	var kk := kick_now()
	if a <= 0.002 and kk == Vector2.ZERO:
		if local and cam.rotation != Vector3.ZERO:
			cam.rotation = Vector3.ZERO
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		return
	shake_peak = maxf(shake_peak, a)
	var t := Time.get_ticks_msec() * 0.001
	var j := Vector3(sin(t * 57.0) * 0.6 + sin(t * 31.0 + 1.3) * 0.4,
		sin(t * 49.0 + 2.1) * 0.6 + sin(t * 27.0 + 0.4) * 0.4,
		sin(t * 41.0 + 4.0) * 0.7 + sin(t * 23.0) * 0.3)
	var rot := Vector3(j.x * 0.028, j.y * 0.028, j.z * 0.018) * a + Vector3(kk.x, kk.y, 0.0)
	if local:
		cam.rotation = rot
	else:
		cam.rotate_object_local(Vector3.RIGHT, rot.x)
		cam.rotate_object_local(Vector3.UP, rot.y)
		cam.rotate_object_local(Vector3.BACK, rot.z)
	cam.h_offset = j.y * 0.12 * a
	cam.v_offset = j.x * 0.12 * a
