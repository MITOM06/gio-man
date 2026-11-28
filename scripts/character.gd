class_name PlayerCharacter
extends CharacterBody3D
## Nhân vật người chơi. Ba kiểu đứng:
##  - trên đất liền ("land"): dùng vật lý CharacterBody3D, toạ độ toàn cục;
##  - trên tàu ("deck" / "hold" / "top"): là con của ship.visual, đi bằng công thức boong tàu (ShipLayout);
##  - đang leo ("climb"): bám theo một đoạn thẳng (dây chằng cột buồm hoặc thang tháp).

const WALK := 1.9
const JOG := 4.6
const SPRINT := 7.4
const CROUCH := 1.8
const JUMP := 6.2
const GRAV := 19.0
const SWORD_DMG := 36.0
const PISTOL_DMG := 70.0
const RELOAD := 2.6
const SWIM := 2.7
const SWIM_FAST := 4.4
const BREATH_TIME := 45.0

var world: Node
var active := false
var team := "player"
var alive := true
var display_name := "Thuyền trưởng"
var hp := 100.0
var max_hp := 100.0
var human: Human

var ship: Ship = null
var level := "land"
var local := Vector3.ZERO     # vị trí cục bộ khi ở trên tàu
var yaw := 0.0                # hướng mặt của model trong hệ toạ độ hiện tại
var cam_yaw := 0.0
var cam_pitch := -0.25
var crouching := false
var in_bush := false
var armed := false
var aiming := false
var blocking := false
var rolling := false
var reload_t := 0.0
var last_safe := Vector3.ZERO
var climb: Dictionary = {}
var underwater := false       # đang lặn (đầu chìm dưới mặt nước)
var breath := 1.0             # lượng hơi còn lại 0..1
var _dive: Dictionary = {}    # cú nhảy từ tàu xuống biển đang diễn ra

var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D

var _vy := 0.0
var _on_floor := true
var _fall_top := 0.0
var _speed := 0.0
var _moving := false
var _sprinting := false
var _atk_t := -1.0
var _atk_hit := false
var _act_t := 0.0             # thời gian còn lại của động tác một lần (bắn, hạ gục)
var _roll_t := -1.0
var _roll_dir := Vector3.ZERO
var _regen_cd := 0.0
var _calm_t := 0.0
var _step_t := 0.0
var _hop_t := -1.0
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _world_parent: Node


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

	human = Human.create("player")
	add_child(human)

	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.55, 0)
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 4.6
	arm.collision_mask = 1
	arm.margin = 0.3
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.far = 7000.0
	camera.near = 0.12
	camera.fov = 65.0
	arm.add_child(camera)
	_world_parent = get_parent()
	set_active(false)


# ---------- Giao diện "chiến binh" dùng chung với Fighter ----------

func space_key() -> int:
	return ship.get_instance_id() if ship != null else 0


func space_pos() -> Vector3:
	return local if ship != null else global_position


## Độ dễ bị nhìn thấy: 1 = bình thường; cúi thì khó thấy hơn; cúi trong bụi gần như vô hình.
func visibility() -> float:
	if crouching:
		return 0.1 if in_bush else 0.5
	return 1.25 if _sprinting else 1.0


## Bán kính tiếng động (mét).
func noise() -> float:
	if _atk_t >= 0.0:
		return 6.0
	if not _moving or crouching:
		return 0.0
	return 11.0 if _sprinting else 5.0


func facing_dir() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


func hurt(dmg: float, attacker: Node, kind: String) -> void:
	if not alive or rolling:
		return
	if kind == "sword" and blocking and attacker != null:
		var to: Vector3 = (attacker.call("space_pos") as Vector3) - space_pos()
		to.y = 0.0
		if facing_dir().dot(to.normalized()) > 0.1:
			Sfx.play("sword_clash", global_position)
			attacker.call("stagger", 1.0)
			return
	hp -= dmg
	_regen_cd = 7.0
	Sfx.play("hurt", global_position)
	world.call("on_player_hurt")
	if hp <= 0.0:
		hp = 0.0
		alive = false
		human.set_weapon("none")
		human.restart(Human.A_DEATH, 0.1, 1.2)
		world.call("on_player_died")
	elif _atk_t < 0.0 and _act_t <= 0.0:
		human.restart(Human.A_HIT, 0.05)
		_act_t = 0.25


func stagger(_t := 0.0) -> void:
	pass


# ---------- Vào / ra các không gian ----------

func set_active(on: bool) -> void:
	active = on
	visible = on
	set_physics_process(on)
	if not on:
		collision_layer = 0
		collision_mask = 0
		if ship != null:
			_to_world()
	else:
		camera.current = true


func _to_world() -> void:
	var g := global_position
	if get_parent() != _world_parent:
		reparent(_world_parent, false)
	ship = null
	level = "land"
	rotation = Vector3.ZERO
	global_position = g


func revive() -> void:
	alive = true
	hp = max_hp
	armed = false
	aiming = false
	rolling = false
	crouching = false
	underwater = false
	breath = 1.0
	_dive = {}
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	_atk_t = -1.0
	_act_t = 0.0
	human.set_weapon("none")
	human.play(Human.A_IDLE, 0.0)


## Đặt nhân vật xuống đất liền.
func place(pos: Vector3, look_yaw: float) -> void:
	_to_world()
	collision_layer = 4
	collision_mask = 1
	global_position = pos
	velocity = Vector3.ZERO
	cam_yaw = look_yaw
	cam_pitch = -0.25
	yaw = look_yaw + PI
	last_safe = pos
	_fall_top = pos.y
	climb = {}
	_apply_cam(1.0)


## Thả nhân vật xuống nước tại pos (toàn cục) và chuyển sang bơi.
func enter_water(pos: Vector3, look_yaw := 0.0, keep_cam := false) -> void:
	_to_world()
	collision_layer = 4
	collision_mask = 1
	level = "swim"
	global_position = pos
	velocity = Vector3.ZERO
	armed = false
	aiming = false
	crouching = false
	rolling = false
	climb = {}
	_dive = {}
	human.set_weapon("none")
	if not keep_cam:
		cam_yaw = look_yaw
		cam_pitch = -0.2
		yaw = look_yaw + PI


## Nhảy từ tàu xuống biển: bay theo đường cong tới điểm to (toàn cục, trên mặt nước) rồi chuyển sang bơi.
func dive_to(to: Vector3) -> void:
	var g := global_position
	var cam_g := pivot.global_rotation.y
	_to_world()
	collision_layer = 0
	collision_mask = 0
	level = "dive"
	cam_yaw = cam_g
	var h := maxf(0.0, g.y - to.y)
	_dive = {"from": g, "to": to, "t": 0.0, "dur": 0.45 + sqrt(h) * 0.22, "arc": 1.2 + h * 0.08}
	var flat := to - g
	flat.y = 0.0
	if flat.length() > 0.1:
		yaw = atan2(flat.x, flat.z)
	human.play(Human.A_JUMP, 0.1)


## Đưa nhân vật lên một con tàu, tại vị trí cục bộ lpos.
func enter_ship(s: Ship, lpos: Vector3, lvl := "deck", look_yaw := 0.0) -> void:
	collision_layer = 0
	collision_mask = 0
	if get_parent() != s.visual:
		reparent(s.visual, false)
	ship = s
	level = lvl
	local = lpos
	position = lpos
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	_vy = 0.0
	_fall_top = lpos.y
	cam_yaw = look_yaw
	yaw = look_yaw + PI
	climb = {}
	_apply_cam(1.0)


## Nhảy sang boong tàu khác (áp mạn).
func hop_to_ship(s: Ship, dest: Vector3) -> void:
	var g := global_position
	var cam_g := pivot.global_rotation.y
	reparent(s.visual, false)
	ship = s
	level = "deck"
	rotation = Vector3.ZERO
	_hop_from = s.visual.to_local(g)
	_hop_to = dest
	_hop_t = 0.0
	local = _hop_from
	position = local
	cam_yaw = cam_g - s.visual.global_rotation.y
	cam_pitch = -0.65   # nhìn từ trên cao để lan can hai tàu không che mất nhân vật
	human.play(Human.A_JUMP, 0.1)


## Bắt đầu leo theo đoạn a→b. kind = "mast" (toạ độ cục bộ tàu) hoặc "tower" (toàn cục).
func start_climb(a: Vector3, b: Vector3, kind: String, from_top := false, extra := {}) -> void:
	climb = {"a": a, "b": b, "kind": kind, "u": 1.0 if from_top else 0.0, "extra": extra}
	if kind == "tower":
		_to_world()
		collision_layer = 0
		collision_mask = 0
	level = "climb"
	armed = false
	aiming = false
	crouching = false
	human.set_weapon("none")
	var flat := b - a
	flat.y = 0.0
	if flat.length() > 0.05:
		yaw = atan2(flat.x, flat.z)


func look(dx: float, dy: float) -> void:
	var sens := 0.0020 if aiming else 0.0032
	cam_yaw -= dx * sens
	cam_pitch = clampf(cam_pitch - dy * sens, -1.25, 0.9)


# ---------- Hành động ----------

func attack() -> void:
	if not alive or _atk_t >= 0.0 or rolling or level == "climb" or level == "dive" or _act_t > 0.0:
		return
	armed = true
	aiming = false
	crouching = false
	_calm_t = 0.0
	_atk_t = 0.0
	_atk_hit = false
	human.set_weapon("sword")
	human.restart(Human.A_SWORD_ATTACK, 0.06, 1.7)
	# Tự xoay về phía kẻ địch gần nhất.
	var foe := _nearest_foe(3.6)
	if foe != null:
		var to: Vector3 = (foe.call("space_pos") as Vector3) - space_pos()
		yaw = atan2(to.x, to.z)


func shoot() -> void:
	if not alive or reload_t > 0.0 or not aiming or _act_t > 0.0 or level == "swim":
		return
	reload_t = RELOAD
	_act_t = 0.45
	human.restart(Human.A_PISTOL_SHOOT, 0.03)
	FX.pistol_smoke(world, human.muzzle_position(), -camera.global_transform.basis.z)
	Sfx.play("pistol", global_position, 2.0)
	world.call("player_shot", camera.global_position, -camera.global_transform.basis.z, PISTOL_DMG)


## Hạ gục lén một kẻ địch chưa phát hiện mình.
func stealth_kill(target: Node) -> void:
	if not alive or _act_t > 0.0:
		return
	var to: Vector3 = (target.call("space_pos") as Vector3) - space_pos()
	yaw = atan2(to.x, to.z)
	_act_t = 0.7
	crouching = false
	human.set_weapon("sword")
	human.restart(Human.A_SWORD_ATTACK, 0.05, 2.4)
	target.call("hurt", 9999.0, self, "stealth")


func _nearest_foe(max_d: float) -> Node:
	var best: Node = null
	var bd := max_d
	for c: Node in world.call("foes_of", self):
		var d := space_pos().distance_to(c.call("space_pos"))
		if d < bd:
			bd = d
			best = c
	return best


# ---------- Vòng lặp ----------

func _physics_process(delta: float) -> void:
	if not active:
		return
	reload_t = maxf(0.0, reload_t - delta)
	_act_t = maxf(0.0, _act_t - delta)
	if not alive:
		_apply_cam(delta)
		return
	_regen_cd = maxf(0.0, _regen_cd - delta)
	if _regen_cd <= 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + 9.0 * delta)

	if _hop_t >= 0.0:
		_hop_t += delta / 0.6
		var k := clampf(_hop_t, 0.0, 1.0)
		local = _hop_from.lerp(_hop_to, k) + Vector3(0, sin(k * PI) * 1.7, 0)
		position = local
		if k >= 1.0:
			_hop_t = -1.0
			_vy = 0.0
		_apply_cam(delta)
		return

	var blocked: bool = bool(world.call("ui_blocked"))
	var ix := 0.0
	var iy := 0.0
	if not blocked:
		ix = Input.get_axis("move_left", "move_right")
		iy = Input.get_axis("move_back", "move_fwd")
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var rgt := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var move := rgt * ix + fwd * iy
	if move.length() > 1.0:
		move = move.normalized()

	if level == "climb":
		_do_climb(delta, iy)
		_apply_cam(delta)
		return
	if level == "dive":
		_do_dive(delta)
		_apply_cam(delta)
		return
	if level == "swim":
		_do_swim(delta, ix, iy, move, blocked)
		_apply_cam(delta)
		return
	underwater = false
	breath = minf(1.0, breath + delta * 0.5)
	# Từ chòi quan sát: Space là lao xuống biển.
	if level == "top" and not blocked and Input.is_action_just_pressed("jump"):
		world.call("on_mast_dive")
		return

	# Trạng thái theo phím giữ.
	var can_fight := level != "hold" or true
	aiming = not blocked and Input.is_action_pressed("aim") and _atk_t < 0.0 and not rolling and can_fight
	blocking = not blocked and Input.is_action_pressed("block") and not aiming and _atk_t < 0.0 and not rolling
	if blocking:
		armed = true
	if not blocked and Input.is_action_just_pressed("crouch") and level != "top":
		crouching = not crouching
		if crouching:
			armed = false
	_sprinting = not blocked and Input.is_action_pressed("sprint") and move.length() > 0.2 and not crouching and not aiming and not blocking and level != "hold"

	# Lăn né: Space khi đang cầm kiếm và di chuyển.
	if not blocked and Input.is_action_just_pressed("jump") and armed and move.length() > 0.2 and not rolling and _atk_t < 0.0 and _on_floor:
		rolling = true
		_roll_t = 0.0
		_roll_dir = move.normalized()
		yaw = atan2(_roll_dir.x, _roll_dir.z)
		human.restart(Human.A_ROLL, 0.05, 2.0)
	if rolling:
		_roll_t += delta
		if _roll_t > 0.62:
			rolling = false

	# Đòn chém đang ra.
	if _atk_t >= 0.0:
		_atk_t += delta
		if not _atk_hit and _atk_t >= 0.30:
			_atk_hit = true
			Sfx.play("sword_swing", global_position, -3.0)
			var hit_any := false
			for c: Node in world.call("foes_of", self):
				var to: Vector3 = (c.call("space_pos") as Vector3) - space_pos()
				to.y = 0.0
				if to.length() < 2.5 and (to.length() < 0.8 or facing_dir().dot(to.normalized()) > 0.25):
					c.call("hurt", SWORD_DMG, self, "sword")
					hit_any = true
			if hit_any:
				Sfx.play("sword_hit", global_position)
		if _atk_t >= 0.72:
			_atk_t = -1.0

	var spd := JOG
	if rolling:
		spd = 7.5
		move = _roll_dir
	elif crouching:
		spd = CROUCH
	elif aiming or blocking:
		spd = WALK
	elif _sprinting:
		spd = SPRINT
	if _atk_t >= 0.0 or _act_t > 0.0:
		spd *= 0.25
	_moving = move.length() > 0.1
	_speed = spd if _moving else 0.0

	if level == "land":
		_move_land(delta, move, spd, blocked)
	else:
		_move_ship(delta, move, spd, blocked)

	# Hướng mặt.
	if aiming:
		yaw = lerp_angle(yaw, cam_yaw + PI, 1.0 - exp(-18.0 * delta))
	elif _moving and _atk_t < 0.0:
		yaw = lerp_angle(yaw, atan2(move.x, move.z), 1.0 - exp(-12.0 * delta))
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO

	# Tự tra kiếm khi yên ổn.
	if armed and not aiming and not blocking and _atk_t < 0.0:
		_calm_t += delta
		if _nearest_foe(14.0) != null:
			_calm_t = 0.0
		if _calm_t > 4.0:
			armed = false
	_update_anim()
	_apply_cam(delta)

	if _moving and _on_floor and not crouching:
		_step_t -= delta * (spd / JOG)
		if _step_t <= 0.0:
			_step_t = 0.36
			Sfx.play("footstep", global_position, -14.0)


func _move_land(delta: float, move: Vector3, spd: float, blocked: bool) -> void:
	velocity.x = move_toward(velocity.x, move.x * spd, 45.0 * delta)
	velocity.z = move_toward(velocity.z, move.z * spd, 45.0 * delta)
	var was_floor := is_on_floor()
	if was_floor:
		if not blocked and Input.is_action_just_pressed("jump") and not rolling and not armed:
			velocity.y = JUMP
			crouching = false
		_fall_top = global_position.y
	else:
		velocity.y -= GRAV * delta
		_fall_top = maxf(_fall_top, global_position.y)
	move_and_slide()
	_on_floor = is_on_floor()
	if _on_floor and not was_floor:
		_land_from(_fall_top - global_position.y)
	var p := global_position
	var th: float = world.call("terrain_height", p)
	in_bush = bool(world.call("in_bush", p))
	if _on_floor and th > 0.4:
		last_safe = p
	if p.y < Waves.height(p.x, p.z) - 1.25:
		level = "swim"
		velocity.y = 0.0
		armed = false
		crouching = false
		human.set_weapon("none")
		Sfx.play("splash", p, -4.0)
		world.call("on_enter_water")


func _move_ship(delta: float, move: Vector3, spd: float, blocked: bool) -> void:
	var p: Dictionary = ship.prof
	var d := Vector2(move.x, move.z) * spd * delta
	in_bush = false
	match level:
		"deck":
			var np := ShipLayout.move_on_deck(p, ship.obstacles, local, d)
			local.x = np.x
			local.z = np.z
			if _on_floor and not blocked and Input.is_action_just_pressed("jump") and not rolling and not armed:
				_vy = JUMP * 0.85
				_on_floor = false
				_fall_top = local.y
			_vy -= GRAV * delta
			local.y += _vy * delta
			_fall_top = maxf(_fall_top, local.y)
			if local.y <= np.y:
				if not _on_floor:
					_land_from(_fall_top - np.y)
				local.y = np.y
				_vy = 0.0
				_on_floor = true
				_fall_top = np.y
			else:
				_on_floor = false
		"hold":
			local = ShipLayout.move_in_hold(p, local, d)
			_on_floor = true
		"top":
			var m: Dictionary = climb.get("extra", {})
			var c := Vector3(0.0, float(m.get("top_y", local.y)) + 0.12, float(m.get("z", local.z)))
			var off := Vector3(local.x + d.x, 0, local.z + d.y) - Vector3(c.x, 0, c.z)
			var lim: float = float(m.get("top_r", 1.0)) - 0.3
			var mr: float = float(m.get("r", 0.2)) + 0.3
			if off.length() > lim:
				off = off.normalized() * lim
			elif off.length() < mr:
				off = (off.normalized() if off.length() > 0.01 else Vector3(1, 0, 0)) * mr
			local = Vector3(c.x + off.x, c.y, c.z + off.z)
			_on_floor = true
	position = local


func _land_from(drop: float) -> void:
	if drop > 2.0:
		Sfx.play("jump_land", global_position, -6.0)
	if drop > 6.0:
		hurt((drop - 6.0) * 11.0, null, "fall")


func _do_climb(delta: float, iy: float) -> void:
	var a: Vector3 = climb["a"]
	var b: Vector3 = climb["b"]
	var length := a.distance_to(b)
	var u: float = climb["u"]
	u += iy * 2.3 / length * delta
	var pos := a.lerp(b, clampf(u, 0.0, 1.0))
	human.rotation = Vector3(0, yaw, 0)
	if absf(iy) > 0.1:
		human.play(Human.A_CLIMB, 0.2, 3.0)
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.7
			Sfx.play("climb", global_position, -8.0)
	else:
		human.play(Human.A_CLIMB, 0.2, 0.25)
	# Người áp sát vào thang, hơi ngả về trước.
	human.rotation.x = 0.18
	human.position = -facing_dir() * 0.15
	climb["u"] = clampf(u, 0.0, 1.0)
	if str(climb["kind"]) == "tower":
		global_position = pos
	else:
		local = pos
		position = pos
	if u >= 1.0:
		_finish_climb(true)
	elif u <= 0.0 and iy < 0.0:
		_finish_climb(false)


func _finish_climb(at_top: bool) -> void:
	human.rotation = Vector3(0, yaw, 0)
	human.position = Vector3.ZERO
	var kind := str(climb["kind"])
	if kind == "tower":
		level = "land"
		collision_layer = 4
		collision_mask = 1
		var dest: Vector3 = climb["b"] if at_top else climb["a"]
		global_position = dest + Vector3(0, 0.15, 0)
		velocity = Vector3.ZERO
		_fall_top = global_position.y
		last_safe = climb["a"]
		if at_top:
			world.call("on_tower_top", climb.get("extra", {}))
		climb = {}
	else:
		if at_top:
			level = "top"
			var m: Dictionary = climb["extra"]
			local = Vector3(float(m.top_r) * 0.5 * signf((climb["b"] as Vector3).x), float(m.top_y) + 0.12, float(m.z))
			world.call("on_mast_top")
		else:
			level = "deck"
			local = climb["a"]
			local = ShipLayout.move_on_deck(ship.prof, ship.mast_list, Vector3(local.x * 0.8, 0, local.z), Vector2.ZERO)
			_fall_top = local.y
			climb = {}
		position = local
		_vy = 0.0
		_on_floor = true


func _do_dive(delta: float) -> void:
	_dive["t"] = float(_dive["t"]) + delta / float(_dive["dur"])
	var k := clampf(float(_dive["t"]), 0.0, 1.0)
	var a: Vector3 = _dive["from"]
	var b: Vector3 = _dive["to"]
	global_position = a.lerp(b, k) + Vector3(0, sin(k * PI) * float(_dive["arc"]) * (1.0 - k * 0.5), 0)
	human.rotation = Vector3(k * 1.9, yaw, 0)   # chúi đầu dần
	human.position = Vector3(0, 1.0, 0) - human.basis * Vector3(0, 1.0, 0)
	if k >= 1.0:
		var p := global_position
		FX.splash(world, Vector3(p.x, Waves.height(p.x, p.z), p.z))
		FX.splash(world, Vector3(p.x + 0.4, Waves.height(p.x, p.z), p.z))
		Sfx.play("splash", p, 2.0)
		enter_water(Vector3(p.x, Waves.height(p.x, p.z) - 3.2, p.z), 0.0, true)
		world.call("on_enter_water")


## Bơi và lặn. Trên mặt nước đi theo hướng camera (ngang); khi đã chìm thì W bơi theo đúng hướng nhìn.
func _do_swim(delta: float, ix: float, iy: float, move: Vector3, blocked: bool) -> void:
	var p := global_position
	var wave := Waves.height(p.x, p.z)
	var moving := move.length() > 0.1
	var float_y := wave - (0.95 if moving else 1.42)     # cao độ chân khi nổi
	var depth := float_y - p.y
	var vert := 0.0
	var fast := false
	if not blocked:
		vert = (1.0 if Input.is_action_pressed("jump") else 0.0) - (1.0 if Input.is_action_pressed("crouch") else 0.0)
		fast = Input.is_action_pressed("sprint")
	var want := move
	if depth > 0.5:
		var cf := -camera.global_transform.basis.z
		var cr := camera.global_transform.basis.x
		want = cf * iy + cr * ix
	want.y += vert
	if depth > 0.5 and vert == 0.0 and absf(iy) < 0.1:
		want.y += 0.12   # thả lỏng thì nổi dần lên
	if want.length() > 1.0:
		want = want.normalized()
	var spd := SWIM_FAST if fast else SWIM
	velocity = velocity.lerp(want * spd, 1.0 - exp(-4.0 * delta))
	if depth < 0.5 and vert >= 0.0 and want.y >= -0.2:
		# Nổi: bám mặt sóng.
		velocity.y = (float_y - p.y) * 4.0
	move_and_slide()
	p = global_position
	if p.y > float_y:
		p.y = lerpf(p.y, float_y, 1.0 - exp(-8.0 * delta))
		global_position = p
	underwater = (wave - 1.42 - p.y) > 0.45
	_moving = velocity.length() > 0.5
	_sprinting = false
	in_bush = false

	if underwater:
		breath -= delta / BREATH_TIME
		if breath <= 0.0:
			breath = 0.0
			hp -= 14.0 * delta
			_regen_cd = 5.0
			if int(Time.get_ticks_msec() / 700.0) != int((Time.get_ticks_msec() - delta * 1000.0) / 700.0):
				world.call("on_player_hurt")
			if hp <= 0.0:
				hurt(1.0, null, "drown")
				return
	else:
		breath = minf(1.0, breath + delta * 0.6)

	# Chém dưới nước (cá mập).
	if _atk_t >= 0.0:
		_atk_t += delta
		if not _atk_hit and _atk_t >= 0.30:
			_atk_hit = true
			for c: Node in world.call("foes_of", self):
				var to: Vector3 = (c.call("space_pos") as Vector3) - (p + Vector3(0, 1.0, 0))
				if to.length() < 3.0:
					c.call("hurt", SWORD_DMG, self, "sword")
					Sfx.play("sword_hit", p)
		if _atk_t >= 0.72:
			_atk_t = -1.0
			human.set_weapon("none")
			armed = false

	# Hình: thân nằm ngang khi bơi, chúi theo hướng lặn.
	var hv := Vector3(velocity.x, 0, velocity.z)
	if hv.length() > 0.4:
		yaw = lerp_angle(yaw, atan2(hv.x, hv.z), 1.0 - exp(-8.0 * delta))
	var pitch := 0.0
	if _moving and underwater:
		pitch = -asin(clampf(velocity.y / maxf(velocity.length(), 0.01), -1.0, 1.0))
	human.rotation = Vector3(lerp_angle(human.rotation.x, pitch, 1.0 - exp(-6.0 * delta)), yaw, 0)
	human.position = Vector3(0, 1.0, 0) - human.basis * Vector3(0, 1.0, 0)
	if _atk_t < 0.0:
		if _moving:
			human.play(Human.A_SWIM, 0.25, 1.5 if fast else 1.0)
		else:
			human.play(Human.A_CLIMB, 0.3, 1.0)

	# Vào chỗ nông thì đứng dậy đi bộ.
	var th: float = world.call("terrain_height", p)
	if th > wave - 1.15 and not underwater:
		level = "land"
		global_position = Vector3(p.x, th + 0.05, p.z)
		velocity = Vector3.ZERO
		human.rotation = Vector3(0, yaw, 0)
		human.position = Vector3.ZERO
		last_safe = global_position
		_fall_top = global_position.y
		world.call("on_reach_land")


func _update_anim() -> void:
	if rolling or _atk_t >= 0.0 or _act_t > 0.0:
		return
	human.set_weapon("pistol" if aiming else ("sword" if armed else "none"))
	if aiming:
		human.play(Human.A_PISTOL_AIM if not _moving else Human.A_PISTOL_IDLE)
	elif not _on_floor and level != "hold":
		human.play(Human.A_JUMP, 0.12)
	elif _moving:
		if crouching:
			human.play(Human.A_CROUCH_WALK, 0.18, 1.3)
		elif blocking:
			human.play(Human.A_SWORD_IDLE)
		elif _sprinting:
			human.play(Human.A_SPRINT, 0.15, 1.05)
		else:
			human.play(Human.A_JOG, 0.15, 1.1)
	elif crouching:
		human.play(Human.A_CROUCH_IDLE)
	elif armed:
		human.play(Human.A_SWORD_IDLE)
	else:
		human.play(Human.A_IDLE)


func _apply_cam(delta: float) -> void:
	var first_person := level == "hold"
	human.visible = not first_person
	var want_len := 4.6
	var want_y := 1.55
	var want_x := 0.0
	var want_fov := 65.0
	if first_person:
		want_len = 0.0
		want_y = 1.62
	elif aiming:
		want_len = 1.7
		want_x = 0.5
		want_y = 1.6
		want_fov = 48.0
	elif crouching:
		want_y = 1.2
		want_len = 3.8
	elif level == "climb" or level == "top" or level == "dive":
		want_len = 5.5
	elif level == "swim":
		want_len = 4.2
		want_y = 1.15
	var k := 1.0 - exp(-10.0 * delta)
	arm.spring_length = lerpf(arm.spring_length, want_len, k)
	pivot.position = pivot.position.lerp(Vector3(0, want_y, 0), k)
	arm.position.x = lerpf(arm.position.x, want_x, k)
	camera.fov = lerpf(camera.fov, want_fov, k)
	pivot.rotation.y = cam_yaw
	arm.rotation.x = cam_pitch
