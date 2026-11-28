extends Node3D
## Viên đạn pháo: bay theo đường đạn, trúng tàu thì gây sát thương, rơi xuống nước thì bắn nước.

static var _mesh: SphereMesh

var vel := Vector3.ZERO
var shooter: Node = null
var dmg := 10.0
var life := 7.0


func _ready() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 0.24
		_mesh.height = 0.48
		_mesh.radial_segments = 8
		_mesh.rings = 4
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.06, 0.06, 0.07)
		m.roughness = 0.6
		_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	add_child(mi)


func _physics_process(delta: float) -> void:
	var from := global_position
	vel.y -= Game.BALL_GRAV * delta
	var to := from + vel * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2)
	if is_instance_valid(shooter):
		q.exclude = [(shooter as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var c: Object = hit["collider"]
		var hp: Vector3 = hit["position"]
		if c.has_method("take_damage"):
			c.call("take_damage", dmg, hp, shooter)
			Sfx.play("hit", hp, 2.0)
		else:
			FX.dust(get_parent(), hp)
		queue_free()
		return
	global_position = to
	if to.y < Waves.height(to.x, to.z) - 0.2:
		FX.splash(get_parent(), Vector3(to.x, Waves.height(to.x, to.z), to.z))
		Sfx.play("splash", to, -6.0)
		queue_free()
		return
	life -= delta
	if life <= 0.0:
		queue_free()
