extends CPUParticles3D
## Tuyết rơi quanh camera khi ở vùng Băng Hải (phía bắc hải đồ); trong vùng thì không mưa.

const CENTER := Vector2(0.0, -11700.0)
const REGION_R := 4200.0

var world: Node


static func cold(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(CENTER) < REGION_R


func _ready() -> void:
	amount = 900
	lifetime = 5.0
	preprocess = 5.0
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(22.0, 1.0, 22.0)
	direction = Vector3(0.3, -1.0, 0.1)
	spread = 18.0
	initial_velocity_min = 1.4
	initial_velocity_max = 2.4
	gravity = Vector3(0.0, -0.25, 0.0)
	local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.028, 0.028)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.97, 0.98, 1.0)
	quad.material = m
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = false
	visible = false


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var on := cold(cam.global_position) and cam.global_position.y > -0.5
	if on != emitting:
		emitting = on
		visible = on
	if on:
		global_position = cam.global_position + Vector3(0.0, 9.0, 0.0) - cam.global_basis.z * 10.0
