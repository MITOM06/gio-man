class_name Ship
extends CharacterBody3D
## Một con tàu: di chuyển, nổi theo sóng, bắn pháo mạn, nhận sát thương, chìm.
## Người chơi và AI đều điều khiển qua sail_level / rudder / fire().

signal sunk(ship: Ship, killer: Node)
signal damaged(ship: Ship, amount: float)

const Cannonball := preload("res://scripts/cannonball.gd")
const SAIL_FACTORS := [0.0, 0.5, 1.0]

var spec: Dictionary = {}
var faction := "player"
var display_name := ""
var max_hp := 100.0
var hp := 100.0
var sail_level := 0
var rudder := 0.0          # -1 = trái, +1 = phải
var speed := 0.0
var anchored := false
var sinking := false
var reload := [0.0, 0.0]   # 0 = mạn trái, 1 = mạn phải
var reload_time := 4.0
var last_attacker: Node = null
var half_len := 8.0
var half_beam := 2.5
var visual: Node3D
var built: Dictionary = {}
var loot_gold := 0
var prof: Dictionary = {}       # ShipBuilder.profile(spec)
var mast_list: Array = []       # ShipLayout.masts(...)
var obstacles: Array = []       # cột buồm + vật cản trên boong (cho người chơi; AI chỉ né cột buồm)
var boarded := false            # đang bị áp mạn: đứng yên, AI ngừng điều khiển
var crew: Array = []

var _rud := 0.0
var _sink_t := 0.0
var _pending: Array = []
var _bob := 0.0
var _pitch := 0.0
var _roll := 0.0
var _smoke_t := 0.0


func setup(s: Dictionary, fac: String) -> void:
	spec = s
	faction = fac
	max_hp = float(s["hp"])
	hp = max_hp
	reload_time = float(s["reload"])
	half_len = float(s["length"]) * 0.5
	half_beam = float(s["beam"]) * 0.5
	collision_layer = 2
	collision_mask = 1 | 2
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	built = ShipBuilder.build(s, fac)
	visual = built["root"]
	add_child(visual)
	prof = built["profile"]
	mast_list = ShipLayout.masts(prof, int(s["masts"]))
	obstacles = mast_list.duplicate()
	for ob: Dictionary in built.get("obstacles_deck", []):
		if float(ob.get("r", 0.0)) > 0.05:
			obstacles.append({"x": float(ob.get("x", 0.0)), "z": float(ob.get("z", 0.0)), "r": maxf(0.1, float(ob["r"]) - 0.25)})
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var fb: float = s["freeboard"]
	var dr: float = s["draft"]
	box.size = Vector3(half_beam * 1.75, fb + dr + 2.0, half_len * 1.8)
	cs.shape = box
	cs.position.y = (fb - dr) * 0.5 + 0.6
	add_child(cs)
	for sail: Dictionary in built["sails"]:
		sail["f"] = 0.0
	_update_sails(1000.0)


func forward() -> Vector3:
	return -global_transform.basis.z


func right() -> Vector3:
	return global_transform.basis.x


func max_speed() -> float:
	return float(spec["speed"])


func _physics_process(delta: float) -> void:
	for i in 2:
		reload[i] = maxf(0.0, reload[i] - delta)
	_process_pending(delta)
	if sinking:
		speed = move_toward(speed, 0.0, 3.0 * delta)
		velocity = forward() * speed
		move_and_slide()
		return
	var target: float = 0.0 if (anchored or boarded) else max_speed() * float(SAIL_FACTORS[sail_level])
	# Tàu hỏng nặng thì chậm lại.
	target *= lerpf(0.6, 1.0, clampf(hp / max_hp * 2.0, 0.0, 1.0))
	# Bão: căng hết buồm thì gió giật làm tàu chậm lại (phải rút bớt buồm), nửa buồm chịu ít hơn.
	if Waves.storm > 0.0 and sail_level > 0:
		target *= lerpf(1.0, 0.72 if sail_level == 2 else 0.9, Waves.storm)
	var acc := 2.6 if target > speed else 1.8
	speed = move_toward(speed, target, acc * delta)
	_rud = move_toward(_rud, 0.0 if (anchored or boarded) else rudder, 2.5 * delta)
	var turn_f := clampf(absf(speed) / (max_speed() * 0.45), 0.22, 1.0)
	rotation.y -= _rud * deg_to_rad(float(spec["turn"])) * turn_f * delta
	velocity = forward() * speed
	move_and_slide()
	if get_slide_collision_count() > 0:
		speed = move_toward(speed, 0.0, 9.0 * delta)
	global_position.y = 0.0


func _process(delta: float) -> void:
	_update_sails(delta)
	var p := global_position
	var f := forward()
	var r := right()
	var hb := Waves.height(p.x + f.x * half_len * 0.8, p.z + f.z * half_len * 0.8)
	var hs := Waves.height(p.x - f.x * half_len * 0.8, p.z - f.z * half_len * 0.8)
	var hl := Waves.height(p.x - r.x * half_beam, p.z - r.z * half_beam)
	var hr := Waves.height(p.x + r.x * half_beam, p.z + r.z * half_beam)
	var ty := (hb + hs + hl + hr) * 0.25 * 0.8
	var tp := atan2(hb - hs, half_len * 1.6)
	var heel := _rud * 0.07 * clampf(speed / max_speed(), 0.0, 1.0)
	var tr := atan2(hr - hl, half_beam * 2.0) * 0.7 + heel
	# Gió bão quật ngang: tàu nhỏ lắc mạnh hơn tàu lớn.
	if Waves.storm > 0.0:
		var size_k := clampf(30.0 / (half_len * 2.0), 0.6, 1.6)
		tr += Waves.storm * size_k * (sin(Waves.time * 0.9 + half_len) * 0.05 + sin(Waves.time * 2.3) * 0.015)
		tp += Waves.storm * size_k * sin(Waves.time * 0.7 + half_beam) * 0.02
	if sinking:
		_sink_t += delta
		ty -= _sink_t * _sink_t * 0.12
		tr += _sink_t * 0.09
		tp -= _sink_t * 0.03
		if _sink_t > 11.0:
			queue_free()
			return
	var k := 1.0 - exp(-3.5 * delta)
	_bob = lerpf(_bob, ty, k)
	_pitch = lerpf(_pitch, tp, k)
	_roll = lerpf(_roll, tr, k)
	visual.position.y = _bob
	visual.rotation = Vector3(_pitch, 0.0, _roll)
	# Khói khi tàu sắp chìm.
	if not sinking and hp < max_hp * 0.3:
		_smoke_t -= delta
		if _smoke_t <= 0.0:
			_smoke_t = 0.7
			FX.burst(get_parent(), p + Vector3(0, float(spec["freeboard"]) + 2.0, 0), Color(0.15, 0.14, 0.14, 0.6), 4,
				Vector3.UP, 20.0, 1.5, 3.5, 3.0, 4.0, 3.0, Vector3(0, 1.5, 0))


func _update_sails(delta: float) -> void:
	for sail: Dictionary in built["sails"]:
		var want := 1.0 if (sail_level >= int(sail["level"]) and not sinking) else 0.0
		var f: float = move_toward(float(sail["f"]), want, delta * 1.2)
		sail["f"] = f
		var n: Node3D = sail["node"]
		if sail["kind"] == "square":
			n.scale = Vector3(1.0, lerpf(0.05, 1.0, f), lerpf(0.3, 1.0, f))
		else:
			n.visible = f > 0.5


# ---------- Pháo ----------

static func ballistic_elev(dist: float) -> float:
	var s := clampf(Game.BALL_GRAV * dist / (Game.BALL_SPEED * Game.BALL_SPEED), 0.0, 1.0)
	return 0.5 * asin(s)


func can_fire(side: int) -> bool:
	return not sinking and reload[side] <= 0.0 and not _muzzles(side).is_empty()


func _muzzles(side: int) -> Array:
	return built["muzzles_l"] if side == 0 else built["muzzles_r"]


## Bắn một loạt mạn. aim_point = điểm ngắm (Vector3) hoặc null để bắn thẳng ngang mạn.
func fire(side: int, aim_point: Variant = null, err_deg := 1.2) -> bool:
	if not can_fire(side):
		return false
	reload[side] = reload_time
	var sgn := -1.0 if side == 0 else 1.0
	var side_dir := (right() * sgn)
	side_dir.y = 0.0
	side_dir = side_dir.normalized()
	var yaw_off := 0.0
	var elev := deg_to_rad(4.5)
	if aim_point != null:
		var to: Vector3 = (aim_point as Vector3) - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 1.0:
			yaw_off = clampf(side_dir.signed_angle_to(to / dist, Vector3.UP), -0.5, 0.5)
			elev = ballistic_elev(maxf(dist - half_beam, 5.0))
	var ms := _muzzles(side)
	for i in ms.size():
		_pending.append({"t": i * 0.07 + randf() * 0.05, "m": ms[i], "dir": side_dir, "yaw": yaw_off, "elev": elev, "err": err_deg})
	return true


func _process_pending(delta: float) -> void:
	if _pending.is_empty():
		return
	var keep: Array = []
	for s: Dictionary in _pending:
		s["t"] = float(s["t"]) - delta
		if float(s["t"]) > 0.0:
			keep.append(s)
			continue
		_shoot(s)
	_pending = keep


func _shoot(s: Dictionary) -> void:
	var err := deg_to_rad(float(s["err"]))
	var yaw: float = float(s["yaw"]) + randf_range(-err, err) * 1.6
	var elev: float = float(s["elev"]) + randf_range(-err, err) * 0.5
	var d: Vector3 = (s["dir"] as Vector3).rotated(Vector3.UP, yaw)
	var dir := (d * cos(elev) + Vector3.UP * sin(elev)).normalized()
	var m: Vector3 = visual.global_transform * (s["m"] as Vector3)
	var ball := Node3D.new()
	ball.set_script(Cannonball)
	ball.set("vel", dir * Game.BALL_SPEED)
	ball.set("shooter", self)
	ball.set("dmg", float(spec["dmg"]))
	get_parent().add_child(ball)
	ball.global_position = m + dir * 0.6
	FX.cannon_smoke(get_parent(), m, dir)
	Sfx.play("cannon", m, 0.0)


# ---------- Sát thương ----------

func take_damage(amount: float, pos: Vector3, attacker: Node) -> void:
	if sinking:
		return
	hp = maxf(0.0, hp - amount)
	last_attacker = attacker
	FX.hull_hit(get_parent(), pos)
	damaged.emit(self, amount)
	if hp <= 0.0:
		_start_sinking()


func repair_full() -> void:
	hp = max_hp


func _start_sinking() -> void:
	sinking = true
	sail_level = 0
	collision_layer = 0
	collision_mask = 1
	Sfx.play("sink", global_position, 3.0)
	sunk.emit(self, last_attacker)
