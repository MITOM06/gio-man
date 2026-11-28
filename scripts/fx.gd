class_name FX
extends RefCounted
## Hiệu ứng hạt dùng một lần: khói pháo, nước bắn, mảnh gỗ.

static var _mat: StandardMaterial3D
static var _quad: QuadMesh
static var _fade: Gradient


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


static func burst(parent: Node, pos: Vector3, color: Color, amount: int, dir: Vector3, spread: float,
		vmin: float, vmax: float, life: float, size: float, grow: float, grav: Vector3) -> void:
	_init_shared()
	var p := CPUParticles3D.new()
	p.mesh = _quad
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size * 1.3
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0 / maxf(grow, 1.0)))
	c.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = c
	p.color = color
	p.color_ramp = _fade
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var t := p.get_tree().create_timer(life + 0.6)
	t.timeout.connect(p.queue_free)


static func cannon_smoke(parent: Node, pos: Vector3, dir: Vector3) -> void:
	burst(parent, pos, Color(0.92, 0.92, 0.90, 0.75), 10, dir, 14.0, 3.0, 9.0, 2.2, 5.0, 4.0, Vector3(0, 0.6, 0))
	burst(parent, pos, Color(1.0, 0.75, 0.3, 0.95), 4, dir, 8.0, 6.0, 12.0, 0.18, 1.6, 1.5, Vector3.ZERO)


static func pistol_smoke(parent: Node, pos: Vector3, dir: Vector3) -> void:
	burst(parent, pos, Color(0.92, 0.92, 0.90, 0.6), 5, dir, 12.0, 0.8, 2.2, 1.0, 0.7, 3.0, Vector3(0, 0.4, 0))
	burst(parent, pos, Color(1.0, 0.78, 0.35, 0.95), 3, dir, 6.0, 2.0, 4.0, 0.1, 0.25, 1.4, Vector3.ZERO)


static func blood(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.55, 0.05, 0.05, 0.9), 7, Vector3.UP, 70.0, 1.0, 3.0, 0.45, 0.14, 1.3, Vector3(0, -9, 0))


static func splash(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.95, 0.98, 1.0, 0.9), 14, Vector3.UP, 16.0, 6.0, 13.0, 1.1, 1.4, 2.0, Vector3(0, -16, 0))


static func hull_hit(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.40, 0.27, 0.15, 1.0), 12, Vector3.UP, 60.0, 4.0, 11.0, 1.0, 0.45, 1.2, Vector3(0, -14, 0))
	burst(parent, pos, Color(0.25, 0.24, 0.23, 0.7), 6, Vector3.UP, 40.0, 1.0, 3.0, 1.8, 3.5, 3.0, Vector3(0, 1.0, 0))


static func dust(parent: Node, pos: Vector3) -> void:
	burst(parent, pos, Color(0.78, 0.70, 0.52, 0.8), 8, Vector3.UP, 50.0, 2.0, 6.0, 1.0, 1.6, 2.5, Vector3(0, -6, 0))
