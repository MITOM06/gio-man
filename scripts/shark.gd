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
var _away := Vector3.ZERO


static func create(home_pos: Vector3, orbit_r: float, leash_r: float, seed_v: int) -> Shark:
	var s := Shark.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	s.home = home_pos
	s.orbit = orbit_r
	s.leash = leash_r
	s._ang = rng.randf() * TAU
	s._mesh = MeshInstance3D.new()
	s._mesh.mesh = SeaLife.fish_mesh("shark")
	s._mat = ShaderMaterial.new()
	s._mat.shader = load("res://shaders/fish_single.gdshader")
	s._mat.set_shader_parameter("tint", Color(0.42, 0.50, 0.58))
	s._mat.set_shader_parameter("wiggle", 0.09)
	s._mat.set_shader_parameter("beat", 3.2)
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
		_mat.set_shader_parameter("alive", 0.0)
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
		_roll = minf(PI, _roll + delta * 1.6)
		position.y -= delta * 0.7
		_apply_facing(delta, 0.0)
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
				if dist < 1.9:
					target.call("hurt", BITE, self, "bite")
					_cool = 4.0
					state = "retreat"
					_t = 1.8
					_away = Vector3(_dir.x, 0.0, _dir.z).normalized().rotated(Vector3.UP, 0.6)
				elif dist > SENSE * 1.6:
					state = "patrol"
		"retreat", "flee":
			speed = CHARGE if state == "flee" else CRUISE * 1.5
			want = _away
			_t -= delta
			if _t <= 0.0:
				state = "patrol"
				# Nhập lại vòng tuần tra từ chỗ đang đứng.
				_ang = atan2(p.z - home.z, p.x - home.x)
	_dir = _dir.slerp(want, 1.0 - exp(-3.0 * delta)).normalized() if want.length() > 0.01 else _dir
	p += _dir * speed * delta
	# Không nổi lên mặt nước, không chui xuống cát.
	p.y = minf(p.y, -1.8)
	if floor_fn.is_valid():
		var fy: float = floor_fn.call(p.x, p.z)
		if fy > -150.0:
			p.y = maxf(p.y, fy + 1.4)
	global_position = p
	_mat.set_shader_parameter("beat", 3.2 * speed / CRUISE)
	_apply_facing(delta, 0.0)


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
