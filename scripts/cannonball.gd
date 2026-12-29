extends Node3D
## Viên đạn pháo: bay theo đường đạn, trúng tàu thì gây sát thương, rơi xuống nước thì bắn nước.

static var _mesh: SphereMesh

var vel := Vector3.ZERO
var shooter: Node = null
var dmg := 10.0
var life := 7.0
var splash_radius := 0.0      # > 0: đạn pháo cối, nổ gây sát thương lan quanh điểm rơi
var chain := false            # đạn xích: trúng tàu thì tàu đó chậm lại một lúc
var helper := false           # AE7: pháo cảng bắn giúp, không giành công người đang đánh tàu đó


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
	if splash_radius > 0.0:
		mi.scale = Vector3.ONE * 1.8


func _explode(at: Vector3) -> void:
	FX.explosion(get_parent(), at, 0.7)
	Sfx.play("cannon_big", at, 2.0)
	# Đạn nổ lan làm nổ luôn thùng thuốc trong tầm.
	for n: Node in get_tree().get_nodes_in_group(FireBarrel.GROUP):
		if (n as FireBarrel).centre().distance_to(at) < splash_radius:
			(n as FireBarrel).shot()
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var sh := n as Ship
		if sh == null or sh == shooter or sh.sinking:
			continue
		var d := Vector2(sh.global_position.x - at.x, sh.global_position.z - at.z).length() - sh.half_beam
		if d < splash_radius:
			sh.take_damage(dmg * lerpf(1.0, 0.35, clampf(d / splash_radius, 0.0, 1.0)), at, shooter)


func _physics_process(delta: float) -> void:
	# Tàu bắn đã chìm / bị xoá: đạn vẫn bay tiếp, không ghi người bắn.
	# (Đối tượng đã huỷ thì "shooter != null" là sai, nên chỉ hỏi is_instance_valid.)
	if not is_instance_valid(shooter):
		shooter = null
	var from := global_position
	vel.y -= Game.BALL_GRAV * delta
	var to := from + vel * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2)
	if is_instance_valid(shooter):
		q.exclude = [(shooter as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	# Đạn trúng thùng thuốc nổ đang trôi (trước khi chạm vào thứ khác).
	var keg := FireBarrel.on_segment(get_tree(), from, to if hit.is_empty() else hit["position"])
	if keg != null:
		if splash_radius > 0.0:
			_explode(keg.centre())
		else:
			keg.shot()
		queue_free()
		return
	if not hit.is_empty():
		var c: Object = hit["collider"]
		var hp: Vector3 = hit["position"]
		if splash_radius > 0.0:
			_explode(hp)
		elif helper and c is Ship and not PortBattery.is_raider(c as Ship):
			# Pháo cảng bắn trượt trúng tàu khác: không tính, không thì tàu đó tưởng người chơi bắn mà quay sang đánh.
			FX.splash(get_parent(), Vector3(hp.x, Waves.height(hp.x, hp.z), hp.z))
			Sfx.play("splash_big", hp, -5.0)
		elif c.has_method("take_damage"):
			if chain and c is Ship:
				(c as Ship).slow_t = Ship.CHAIN_SLOW
			if c is Ship:
				ShipDamage.sail_hit(c as Ship, chain)
			c.call("take_damage", dmg * ((c as Ship).oak() if c is Ship else 1.0), hp, (c as Ship).last_attacker if helper and c is Ship and is_instance_valid((c as Ship).last_attacker) else shooter)
			Sfx.play("hit", hp, 2.0)
		else:
			FX.dust(get_parent(), hp)
		queue_free()
		return
	global_position = to
	if to.y < Waves.height(to.x, to.z) - 0.2:
		if splash_radius > 0.0:
			_explode(Vector3(to.x, Waves.height(to.x, to.z), to.z))
			queue_free()
			return
		FX.splash(get_parent(), Vector3(to.x, Waves.height(to.x, to.z), to.z))
		Sfx.play("splash_big", to, -5.0)
		queue_free()
		return
	life -= delta
	if life <= 0.0:
		queue_free()
