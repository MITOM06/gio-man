class_name Fighter
extends Node3D
## Người do máy điều khiển: lính gác / hải tặc (team "enemy") và thuỷ thủ của người chơi (team "crew").
## Đứng trên đất liền (ship == null, toạ độ toàn cục) hoặc trên boong một con tàu (toạ độ cục bộ của ship.visual).

const WALK := 1.5
const RUN := 4.3
const EYE := Vector3(0, 1.6, 0)

var world: Node
var team := "enemy"
var alive := true
var hp := 80.0
var max_hp := 80.0
var display_name := "Hải tặc"
var human: Human
var ship: Ship = null
var has_pistol := false
var state := "idle"          # idle | combat | search | dead
var meter := 0.0             # mức phát hiện người chơi 0..1
var home := Vector3.ZERO
var points: Array = []       # điểm tuần tra (cùng hệ toạ độ với position)
var job := "idle"            # việc khi rảnh: idle | helm | sit | fix | patrol
var loot := 30
var damage := 14.0

var _pt := 0
var _wait := 0.0
var _target: Node = null
var _last_seen := Vector3.ZERO
var _atk_cd := 1.0
var _atk_t := -1.0
var _atk_hit := false
var _shoot_cd := 3.0
var _aim_t := -1.0
var _stagger := 0.0
var _search_t := 0.0
var _dead_t := 0.0
var _hop_t := -1.0
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _alerted_sound := false


static func spawn(w: Node, parent: Node3D, pos: Vector3, team_name: String, outfit: String, on_ship: Ship = null) -> Fighter:
	var f := Fighter.new()
	f.world = w
	f.team = team_name
	f.ship = on_ship
	parent.add_child(f)
	f.position = pos
	f.home = pos
	f.human = Human.create(outfit, randi() & 0xffff)
	f.add_child(f.human)
	f.rotation.y = randf() * TAU
	f._wait = randf() * 4.0
	(w.get("combatants") as Array).append(f)
	return f


func space_key() -> int:
	return ship.get_instance_id() if ship != null else 0


func space_pos() -> Vector3:
	return position


func facing_dir() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))


func head_global() -> Vector3:
	return global_transform * Vector3(0, 2.05, 0)


# ---------- Di chuyển ----------

func _ground(p: Vector3) -> float:
	if ship != null:
		return ShipLayout.floor_y(ship.prof, p.x, p.z)
	return float(world.call("terrain_height", p))


func _step(dir: Vector3, speed: float, delta: float) -> void:
	if dir.length() < 0.01:
		return
	if ship != null:
		position = ShipLayout.move_on_deck(ship.prof, ship.mast_list, position, Vector2(dir.x, dir.z) * speed * delta)
	else:
		var np := position + dir * speed * delta
		var gy := _ground(np)
		if gy < -0.5:
			return   # không lội xuống biển
		position = Vector3(np.x, gy, np.z)
	_face(dir, delta)


func _face(dir: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-10.0 * delta))


## Nhảy sang boong tàu khác (khi áp mạn).
func hop_to(new_ship: Ship, dest: Vector3) -> void:
	var g := global_position
	ship = new_ship
	reparent(new_ship.visual, true)
	_hop_from = new_ship.visual.to_local(g)
	_hop_to = dest
	_hop_t = 0.0
	rotation = Vector3(0, rotation.y, 0)
	home = dest
	human.play(Human.A_JUMP, 0.1)


# ---------- Nhận biết ----------

func _foes() -> Array:
	var out: Array = []
	var key := space_key()
	for c_v in world.get("combatants"):
		if not is_instance_valid(c_v):
			continue
		var c: Node = c_v
		if c == self or not is_instance_valid(c) or not bool(c.get("alive")):
			continue
		if int(c.call("space_key")) != key:
			continue
		var t := str(c.get("team"))
		if (team == "enemy" and (t == "player" or t == "crew")) or (team == "crew" and t == "enemy"):
			out.append(c)
	return out


func _nearest(list: Array) -> Node:
	var best: Node = null
	var bd := 1e9
	for c: Node in list:
		var d := position.distance_to(c.call("space_pos"))
		if d < bd:
			bd = d
			best = c
	return best


## Tốc độ đầy thanh phát hiện (mỗi giây) với người chơi; 0 = không thấy, không nghe.
func _sense_player(pl: Node) -> float:
	var to: Vector3 = (pl.call("space_pos") as Vector3) - position
	var dist := to.length()
	var vis: float = pl.call("visibility")
	var rng := 26.0 * vis * float(world.get("vision_scale"))
	to.y = 0.0
	var dot := facing_dir().dot(to.normalized()) if dist > 0.1 else 1.0
	var seen := dist < rng and dot > 0.35
	if seen and ship == null:
		seen = bool(world.call("line_clear", global_position + EYE, (pl as Node3D).global_position + Vector3(0, 1.2, 0)))
	if seen:
		return lerpf(2.4, 0.4, dist / rng)
	if float(pl.call("noise")) > dist:
		return 0.7
	if dist < 1.2 and vis > 0.3:
		return 1.5
	return 0.0


func alert(target: Node, spread := true) -> void:
	if not alive or state == "combat":
		return
	state = "combat"
	meter = 1.0
	_target = target
	human.set_weapon("sword")
	if not _alerted_sound:
		_alerted_sound = true
		Sfx.play("alert", global_position, -4.0)
	if spread:
		world.call("alert_near", self, 20.0, target)


func stagger(time := 0.8) -> void:
	_stagger = time
	_atk_t = -1.0
	_aim_t = -1.0
	human.restart(Human.A_HIT, 0.05)


func hurt(dmg: float, attacker: Node, kind: String) -> void:
	if not alive:
		return
	hp -= dmg
	FX.blood(world, global_transform * Vector3(0, 1.2, 0))
	if hp <= 0.0:
		_die(kind)
		return
	if kind != "stealth":
		stagger(0.35)
	if attacker != null and state != "combat":
		alert(attacker)


func _die(kind: String) -> void:
	alive = false
	state = "dead"
	meter = 0.0
	human.set_weapon("none")
	human.restart(Human.A_DEATH, 0.1, 1.3)
	Sfx.play("stealth_kill" if kind == "stealth" else "death", global_position, -3.0)
	world.call("on_fighter_died", self, kind)


# ---------- Vòng lặp ----------

func _physics_process(delta: float) -> void:
	if not alive:
		_dead_t += delta
		if _dead_t > 30.0:
			(world.get("combatants") as Array).erase(self)
			queue_free()
		return
	if _hop_t >= 0.0:
		_hop_t += delta / 0.65
		var k := clampf(_hop_t, 0.0, 1.0)
		position = _hop_from.lerp(_hop_to, k) + Vector3(0, sin(k * PI) * 1.6, 0)
		if k >= 1.0:
			_hop_t = -1.0
		return
	# Ở xa người chơi thì đứng yên cho nhẹ máy.
	var focus: Vector3 = world.call("focus_position")
	var far := global_position.distance_to(focus) > 90.0
	human.anim.active = not far
	# Người ở xa không vẽ: mỗi người hơn chục mảnh (mũ, mặt, vũ khí) nên rất tốn khi cả đội tàu cùng hiện.
	visible = global_position.distance_to(focus) < 170.0
	if far and state == "idle":
		return
	_atk_cd = maxf(0.0, _atk_cd - delta)
	_shoot_cd = maxf(0.0, _shoot_cd - delta)
	if _stagger > 0.0:
		_stagger -= delta
		return
	match state:
		"idle":
			_idle(delta)
		"combat":
			_combat(delta)
		"search":
			_search(delta)


func _idle(delta: float) -> void:
	if team == "enemy":
		var pl: Node = world.get("character")
		if pl != null and bool(pl.get("alive")) and bool(pl.get("active")) and int(pl.call("space_key")) == space_key():
			var rate := _sense_player(pl)
			if rate > 0.0:
				meter = minf(1.0, meter + rate * delta)
				_last_seen = pl.call("space_pos")
				if meter > 0.25:
					_face(_last_seen - position, delta)
					human.play(Human.A_IDLE)
					if meter >= 1.0:
						alert(pl)
					return
			else:
				meter = maxf(0.0, meter - 0.25 * delta)
		# Có đồng minh của người chơi trên cùng boong (áp mạn) thì vào trận luôn.
		for c_v in _foes():
			if not is_instance_valid(c_v):
				continue
			var c: Node = c_v
			if str(c.get("team")) == "crew":
				alert(c, false)
				return
	elif bool(world.call("battle_on", ship)):
		var foes := _foes()
		if not foes.is_empty():
			state = "combat"
			_target = _nearest(foes)
			human.set_weapon("sword")
			return
	# Việc thường ngày.
	match job:
		"patrol":
			if points.is_empty():
				human.play(Human.A_IDLE)
				return
			var goal: Vector3 = points[_pt % points.size()]
			var to := goal - position
			to.y = 0.0
			if to.length() < 0.6:
				_wait -= delta
				human.play(Human.A_IDLE)
				if _wait <= 0.0:
					_wait = randf_range(2.0, 6.0)
					_pt += 1
			else:
				_step(to.normalized(), WALK, delta)
				human.play(Human.A_WALK)
		"helm":
			human.play(Human.A_IDLE)
		"sit":
			human.play(Human.A_SIT)
		_:
			human.play(Human.A_IDLE)


func _combat(delta: float) -> void:
	var foes := _foes()
	if _target == null or not is_instance_valid(_target) or not bool(_target.get("alive")) or int(_target.call("space_key")) != space_key():
		_target = _nearest(foes)
	if _target == null:
		_atk_t = -1.0
		if team == "enemy" and ship == null:
			state = "search"
			_search_t = 0.0
		else:
			state = "idle"
			human.set_weapon("none")
		return
	# Ưu tiên kẻ gần nhất nếu nó áp sát.
	var near := _nearest(foes)
	if near != _target and position.distance_to(near.call("space_pos")) < 2.2:
		_target = near
	var tp: Vector3 = _target.call("space_pos")
	_last_seen = tp
	var to := tp - position
	to.y = 0.0
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else facing_dir()

	if _atk_t >= 0.0:
		_atk_t += delta
		_face(dir, delta)
		if not _atk_hit and _atk_t >= 0.5:
			_atk_hit = true
			Sfx.play("sword_swing", global_position, -6.0)
			if dist < 2.4 and facing_dir().dot(dir) > 0.3:
				_target.call("hurt", damage, self, "sword")
		if _atk_t >= 1.15:
			_atk_t = -1.0
			_atk_cd = randf_range(0.5, 1.3)
		return
	if _aim_t >= 0.0:
		_aim_t += delta
		_face(dir, delta)
		human.play(Human.A_PISTOL_AIM)
		if _aim_t >= 1.1:
			_aim_t = -1.0
			_shoot_cd = randf_range(5.0, 8.0)
			human.restart(Human.A_PISTOL_SHOOT, 0.05)
			human.set_weapon("pistol")
			FX.pistol_smoke(world, human.muzzle_position(), global_transform.basis * Vector3(0, 0, 1))
			Sfx.play("pistol", global_position, 2.0)
			var chance := clampf(0.75 - dist * 0.028, 0.2, 0.7)
			if _target.get("rolling") == true:
				chance = 0.0
			if randf() < chance:
				_target.call("hurt", 22.0, self, "pistol")
			_stagger = 0.6
		return
	if has_pistol and _shoot_cd <= 0.0 and dist > 5.0 and dist < 22.0:
		_aim_t = 0.0
		human.set_weapon("pistol")
		return
	if dist > 1.75:
		human.set_weapon("sword")
		_step(dir, RUN, delta)
		human.play(Human.A_JOG, 0.15, 1.1)
	else:
		_face(dir, delta)
		if _atk_cd <= 0.0 and bool(world.call("take_attack_slot", self, _target)):
			_atk_t = 0.0
			_atk_hit = false
			human.set_weapon("sword")
			human.restart(Human.A_SWORD_ATTACK, 0.08, 1.3)
		else:
			human.play(Human.A_SWORD_IDLE)


func _search(delta: float) -> void:
	meter = maxf(0.3, meter - 0.05 * delta)
	var pl: Node = world.get("character")
	if pl != null and bool(pl.get("alive")) and int(pl.call("space_key")) == space_key() and _sense_player(pl) > 0.0:
		state = "combat"
		_target = pl
		return
	_search_t += delta
	var goal := _last_seen if _search_t < 12.0 else home
	var to := goal - position
	to.y = 0.0
	if to.length() > 1.0:
		_step(to.normalized(), RUN if _search_t < 12.0 else WALK, delta)
		human.play(Human.A_JOG if _search_t < 12.0 else Human.A_WALK)
	else:
		human.play(Human.A_IDLE)
		if _search_t >= 12.0:
			state = "idle"
			meter = 0.0
			_alerted_sound = false
			human.set_weapon("none")
