class_name Shark
extends Node3D
## Cá mập tuần tra quanh điểm lặn; thấy người chơi đang lặn ở gần thì lao tới cắn.
## Có giao diện "chiến binh" như Fighter (team, alive, hp, space_key, space_pos, hurt, stagger) để chém / bắn được.

const CRUISE := 3.0
const CHARGE := 6.8
const SENSE := 14.0
const BITE := 22.0
const LENGTH := 3.2

var team := "enemy"
var alive := true
var hp := 90.0
var max_hp := 90.0
var display_name := "Cá mập"
var target: Node3D = null
var home := Vector3.ZERO          # tâm vùng tuần tra (toàn cục)
var leash := 60.0                 # không rời home quá khoảng này
var orbit := 22.0                 # bán kính vòng tuần tra
var floor_fn := Callable()        # func(gx, gz) -> cao độ đáy; để không chui xuống cát
var avoid_fn := Callable()        # func(p, margin) -> vector đẩy ra khỏi xác tàu (0 nếu ở ngoài)
var detour_fn := Callable()       # func(from, to) -> điểm cần bơi tới trước (góc xác tàu) để vòng qua
var state := "patrol"             # patrol | hunt | retreat | flee | dead

var _ang := 0.0
var _dir := Vector3.FORWARD
var _cool := 0.0
var _t := 0.0
var _stagger := 0.0
var _dead_t := 0.0
var _roll := 0.0
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _phase := 0.0
var _away := Vector3.ZERO
var _world: Node = null
var _detour := Vector3.ZERO       # hướng vòng tránh đang dùng
var _detour_t := 0.0


static func create(home_pos: Vector3, orbit_r: float, leash_r: float, seed_v: int) -> Shark:
	var s := Shark.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	s.home = home_pos
	s.orbit = orbit_r
	s.leash = leash_r
	s._ang = rng.randf() * TAU
	s._mesh = MeshInstance3D.new()
	s._mesh.mesh = SeaBeast.mesh("shark")
	s._mat = SeaBeast.material("shark", Color(0.34, 0.40, 0.45), Color(0.88, 0.89, 0.86))
	s._mesh.material_override = s._mat
	s._mesh.scale = Vector3.ONE * LENGTH
	s.add_child(s._mesh)
	s.position = home_pos + Vector3(cos(s._ang), 0, sin(s._ang)) * orbit_r
	return s


func space_key() -> int:
	return 0


func space_pos() -> Vector3:
	return global_position


func facing_dir() -> Vector3:
	return _dir


func head_global() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


func stagger(t := 0.8) -> void:
	_stagger = maxf(_stagger, t)


func hurt(dmg: float, attacker: Node, _kind: String) -> void:
	if not alive:
		return
	hp -= dmg
	if hp <= 0.0:
		hp = 0.0
		alive = false
		state = "dead"
		return
	# Bị đau thì lảng ra vài giây.
	state = "flee"
	_t = 3.0
	_cool = maxf(_cool, 3.0)
	_away = _dir
	if attacker is Node3D:
		var d := global_position - (attacker as Node3D).global_position
		if d.length() > 0.1:
			_away = d.normalized()
	_away.y = clampf(_away.y, -0.3, 0.3)


func _target_ok() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.get("underwater") != true:
		return false
	if target.get("alive") == false:
		return false
	return true


func _process(delta: float) -> void:
	if not alive:
		_dead_t += delta
		# Quẫy vài cái yếu dần, lật ngửa từ từ rồi chìm, đầu chúc xuống, đuôi vây mềm trễ lại phía trên.
		var life := exp(-_dead_t * 0.9) * (0.55 + 0.45 * sin(_dead_t * 5.0))
		_phase = fposmod(_phase + TAU * (0.15 + 1.2 * life) * delta, TAU)
		_mat.set_shader_parameter("phase", _phase)
		_mat.set_shader_parameter("amp", 0.075 * life + 0.004)
		_roll = PI * smoothstep(0.3, 4.2, _dead_t)
		_dir = _dir.slerp((Vector3(_dir.x, 0, _dir.z).normalized() + Vector3(0, -0.45, 0)).normalized(), 1.0 - exp(-0.5 * delta)).normalized()
		position += _dir * CRUISE * exp(-_dead_t * 1.1) * delta
		position.y -= delta * 0.7 * smoothstep(0.2, 2.5, _dead_t)
		_apply_facing(delta, 0.0)
		var soft := smoothstep(0.8, 3.5, _dead_t)
		_mat.set_shader_parameter("droop", global_transform.basis.orthonormalized().inverse() * Vector3.UP * 0.35 * soft)
		_mat.set_shader_parameter("droop_at", Vector2(0.1, 0.1))
		_mat.set_shader_parameter("fin_limp", 0.03 * soft)
		if _dead_t > 14.0:
			queue_free()
		return
	if _stagger > 0.0:
		_stagger -= delta
		return
	_cool = maxf(0.0, _cool - delta)
	var p := global_position
	var speed := CRUISE
	var want := _dir
	match state:
		"patrol":
			_ang += delta * CRUISE / orbit
			var goal := home + Vector3(cos(_ang) * orbit, sin(_ang * 2.0) * 2.0, sin(_ang) * orbit)
			if detour_fn.is_valid():
				goal = detour_fn.call(p, goal)
			want = (goal - p).normalized() if goal.distance_to(p) > 0.5 else _dir
			if _cool <= 0.0 and _target_ok() and p.distance_to(target.global_position) < SENSE and target.global_position.distance_to(home) < leash:
				state = "hunt"
		"hunt":
			speed = CHARGE
			if not _target_ok() or p.distance_to(home) > leash + 6.0:
				state = "patrol"
			else:
				var tp := target.global_position + Vector3(0, 0.9, 0)
				var to := tp - p
				var dist := to.length()
				want = to / dist if dist > 0.01 else _dir
				if detour_fn.is_valid():
					var via: Vector3 = detour_fn.call(p, tp)
					if via.distance_to(tp) > 0.1:
						var tv := via - p
						want = tv.normalized() if tv.length() > 0.01 else want
						_detour_t = 0.5
				if dist < 1.9:
					target.call("hurt", BITE, self, "bite")
					_cool = 4.0
					state = "retreat"
					_t = 1.8
					_away = Vector3(_dir.x, 0.0, _dir.z).normalized().rotated(Vector3.UP, 0.6)
				elif dist > SENSE * (2.6 if _detour_t > 0.0 else 1.8):
					# Đang vòng qua vật cản thì đường đi dài hơn: kiên nhẫn hơn trước khi bỏ cuộc.
					state = "patrol"
		"retreat", "flee":
			speed = CHARGE if state == "flee" else CRUISE * 1.5
			want = _away
			_t -= delta
			if _t <= 0.0:
				state = "patrol"
				# Nhập lại vòng tuần tra từ chỗ đang đứng.
				_ang = atan2(p.z - home.z, p.x - home.x)
	want = _steer_around(p, want.normalized() if want.length() > 0.01 else _dir, speed, delta)
	_dir = _dir.slerp(want, 1.0 - exp(-3.0 * delta)).normalized() if want.length() > 0.01 else _dir
	p += _dir * speed * delta
	# Không bao giờ ở trong thân xác tàu / tàu nổi.
	p += _block_push(p, 0.9)
	# Không nổi lên mặt nước, không chui xuống cát.
	p.y = minf(p.y, -1.8)
	if floor_fn.is_valid():
		var fy: float = floor_fn.call(p.x, p.z)
		if fy > -150.0:
			p.y = maxf(p.y, fy + 1.4)
	global_position = p
	# Nhịp đuôi theo tốc độ bơi.
	_phase = fposmod(_phase + TAU * (0.3 + speed / (LENGTH * 0.8)) * delta, TAU)
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("amp", 0.075 * clampf(speed / CRUISE, 0.8, 1.3))
	_apply_facing(delta, 0.0)


## Phía trước có vật cản (xác tàu, đá, thân tàu nổi) thì lái vòng sang bên, giữ hướng vòng một lúc cho khỏi lắc.
func _steer_around(p: Vector3, want: Vector3, speed: float, delta: float) -> Vector3:
	_detour_t = maxf(0.0, _detour_t - delta)
	var look := clampf(speed * 1.4, 4.0, 10.0)
	var n := Vector3.ZERO
	# Xác tàu / tàu nổi: thử vài điểm dọc đường đi tới.
	# Xác tàu đã có đường vòng (detour_fn) lo; ở đây chỉ né tàu nổi, đá, vách đảo.
	var path_ok := detour_fn.is_valid()
	for k in 3:
		var q := p + want * look * (k + 1) / 3.0
		var push := _block_push(q, 1.6, path_ok)
		if push.length() > 0.001:
			n = push.normalized()
			break
	# Đá, vách, xác tàu theo collision (bỏ qua đáy cát nằm ngang).
	if n == Vector3.ZERO and is_inside_tree():
		var qr := PhysicsRayQueryParameters3D.create(p, p + want * look, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(qr)
		var own_site: bool = path_ok and not hit.is_empty() and get_parent() != null and hit["collider"] == get_parent().get_parent()
		if not hit.is_empty() and not own_site and (hit["normal"] as Vector3).y < 0.7:
			n = hit["normal"]
	if n == Vector3.ZERO:
		if _detour_t > 0.0:
			return (want + _detour * 0.8).normalized()
		return want
	n.y *= 0.3
	n = n.normalized()
	# Hướng vòng: thành phần của want trượt dọc mặt vật cản, cộng chút đẩy ra.
	var slide := want - n * want.dot(n)
	if slide.length() < 0.2:
		slide = n.cross(Vector3.UP) * (1.0 if randf() > 0.5 else -1.0)
	slide = slide.normalized()
	if _detour_t <= 0.0 or _detour.dot(slide) < 0.0:
		_detour = slide
	_detour_t = 1.2
	return (_detour + n * 0.6).normalized()


## Vector đẩy p ra khỏi xác tàu (avoid_fn) hoặc thân tàu nổi gần đó.
func _block_push(p: Vector3, margin: float, ships_only := false) -> Vector3:
	if avoid_fn.is_valid() and not ships_only:
		var v: Vector3 = avoid_fn.call(p, margin)
		if v.length() > 0.0:
			return v
	if _world == null:
		var sc := get_tree().current_scene if is_inside_tree() else null
		_world = sc if sc != null and sc.has_method("nearby_ships") else self
	if _world == self:
		return Vector3.ZERO
	for sh_v: Variant in _world.call("nearby_ships", p, 20.0):
		if not is_instance_valid(sh_v):
			continue
		var s: Node = sh_v
		var prof: Dictionary = s.get("prof")
		var vis: Node3D = s.get("visual")
		if vis == null or prof.is_empty():
			continue
		var l := vis.to_local(p)
		var L: float = prof.L
		if absf(l.z) > L * 0.5 + margin:
			continue
		var t := ShipLayout.t_of(prof, l.z)
		var keel := ShipBuilder.keel_y(prof, t)
		var top := ShipBuilder.deck_y(prof, t) + float(prof.bul)
		if l.y < keel - margin or l.y > top:
			continue
		var hb := ShipBuilder.half_breadth(prof, t, clampf(l.y, keel, top))
		var gap := hb + margin - absf(l.x)
		if gap <= 0.0:
			continue
		var below := l.y - (keel - margin)
		var b := vis.global_transform.basis
		if below < gap:
			return -b.y.normalized() * below
		return (b.x.normalized() * (signf(l.x) if absf(l.x) > 0.01 else 1.0)) * gap
	return Vector3.ZERO


func _apply_facing(_delta: float, _unused: float) -> void:
	if _dir.length() < 0.01:
		return
	var up := Vector3.UP
	if absf(_dir.dot(up)) > 0.98:
		up = Vector3.RIGHT
	var b := Basis.looking_at(_dir, up, true)
	if _roll > 0.0:
		b = b * Basis(Vector3(0, 0, 1), _roll)
	global_transform.basis = b
