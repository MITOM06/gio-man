extends Node
## Trí tuệ tàu địch: lang thang, tránh đảo, áp sát rồi xoay ngang để bắn mạn, bỏ chạy khi yếu.
## Gắn làm con của một Ship.

var ship: Ship
var world: Node
var waypoint := Vector3.ZERO
var wp_timer := 0.0
var aggro := 0.0           # tàu buôn: thời gian còn "hoảng" sau khi bị bắn  # no-tr
var side_pref := 1.0
var _avoid := 0.0
var _avoid_dir := 1.0
var target: Ship = null     # tàu đang nhắm (người chơi hoặc tàu máy khác)
var grudge: Ship = null     # kẻ vừa bắn mình: coi là thù một lúc, dù cùng phe
var grudge_t := 0.0
var _scan_t := 0.0
const SEE_R := 700.0
const ENGAGE_R := 430.0


func _ready() -> void:
	ship = get_parent() as Ship
	ship.damaged.connect(_on_damaged)
	side_pref = 1.0 if randf() > 0.5 else -1.0
	_pick_waypoint()


func _on_damaged(_s: Ship, _amount: float) -> void:
	var by: Variant = ship.last_attacker
	if by is Ship and is_instance_valid(by) and by != world.get("player_ship"):
		grudge = by
		grudge_t = 60.0
		_scan_t = 0.0
	else:
		aggro = 70.0


## Người chơi có phải thù của tàu này không (luật cũ: hải tặc luôn; hải quân khi bị truy nã / vừa bị bắn).
func _hates_player() -> bool:
	return ship.faction == "pirate" or (ship.faction == "navy" and (Game.notoriety >= 0.25 or aggro > 0.0))


## Tàu thù gần nhất mình muốn đánh (tàu buôn: kẻ đang đe doạ mình gần nhất).
func _scan() -> void:
	target = null
	var best := SEE_R
	var p := ship.global_position
	var player: Ship = world.get("player_ship")
	var merchant := ship.faction == "merchant"
	if is_instance_valid(player) and not player.sinking and bool(world.call("player_ship_engaged")):
		var want := (aggro > 0.0) if merchant else _hates_player()
		var dp := p.distance_to(player.global_position)
		if want and dp < best:
			best = dp
			target = player
	for o_v in world.get("enemies"):
		if not is_instance_valid(o_v):
			continue
		var o: Ship = o_v
		if o == ship or o.sinking:
			continue
		var feud := o == grudge and grudge_t > 0.0
		var want2 := feud or (Nations.hostile(o, ship) if merchant else Nations.hostile(ship, o))
		if not want2:
			continue
		var d := p.distance_to(o.global_position)
		if d < best:
			best = d
			target = o


func _pick_waypoint() -> void:
	wp_timer = 80.0
	for attempt in 12:
		var a := randf() * TAU
		var d := randf_range(400.0, 1500.0)
		var p := ship.global_position + Vector3(cos(a), 0, sin(a)) * d
		if Game.edge_dist(p) > Game.WORLD_RADIUS - 350.0:
			continue
		if world.call("is_open_sea", p, 160.0):
			waypoint = p
			return
	waypoint = Vector3.ZERO


func _steer_to(dir: Vector3) -> void:
	var ang := ship.forward().signed_angle_to(dir, Vector3.UP)
	ship.rudder = ship.helm_for(ang)


func _physics_process(delta: float) -> void:
	if ship.sinking or ship.boarded:
		return
	aggro = maxf(0.0, aggro - delta)
	wp_timer -= delta
	var p := ship.global_position
	var fwd := ship.forward()

	# 1) Tránh đất liền: ưu tiên cao nhất.
	_avoid = maxf(0.0, _avoid - delta)
	# Tàu nặng phải nhìn xa hơn mới kịp quay.
	var look := maxf(1.0, ship.heft)
	var th1: float = world.call("terrain_height", p + fwd * 70.0 * look)
	var th2: float = world.call("terrain_height", p + fwd * 140.0 * look)
	if th1 > -4.5 or th2 > -4.5:
		if _avoid <= 0.0:
			var l: float = world.call("terrain_height", p + fwd.rotated(Vector3.UP, 0.8) * 110.0)
			var r: float = world.call("terrain_height", p + fwd.rotated(Vector3.UP, -0.8) * 110.0)
			_avoid_dir = 1.0 if l < r else -1.0
		_avoid = 2.5
	if _avoid > 0.0:
		ship.rudder = -_avoid_dir
		ship.sail_level = 1
		return

	if Game.edge_dist(p) > Game.WORLD_RADIUS - 200.0:
		waypoint = Vector3.ZERO
		wp_timer = 60.0

	grudge_t = maxf(0.0, grudge_t - delta)
	_scan_t -= delta
	if _scan_t <= 0.0 or not is_instance_valid(target) or target.sinking:
		_scan_t = 0.7
		_scan()
	var target_ok := is_instance_valid(target) and not target.sinking
	if target_ok and target == world.get("player_ship") and not bool(world.call("player_ship_engaged")):
		target_ok = false
	var dist := 99999.0
	var to_p := Vector3.ZERO
	if target_ok:
		to_p = target.global_position - p
		to_p.y = 0.0
		dist = to_p.length()

	var merchant := ship.faction == "merchant"
	var weak := ship.hp < ship.max_hp * 0.25
	var fleeing := target_ok and ((not merchant and weak and dist < SEE_R) or (merchant and dist < SEE_R + 200.0))
	var engaging := target_ok and not merchant and not weak and dist < ENGAGE_R

	if fleeing:
		_steer_to(-to_p.normalized())
		ship.sail_level = 2
		if not merchant or aggro > 0.0:
			_try_fire(target, dist)
	elif engaging:
		var lead := target.global_position + target.velocity * (dist / Game.BALL_SPEED)
		var to_lead := lead - p
		to_lead.y = 0.0
		var dir := to_lead.normalized()
		if target == world.get("player_ship") and bool(world.call("wants_grapple", ship)):
			# Tàu kia sắp nổ: áp thẳng vào cho vừa tầm quăng móc.
			_steer_to(dir)
			ship.sail_level = 2 if dist > ship.half_len + target.half_len + 25.0 else 1
		elif dist > 170.0:
			_steer_to(dir)
			ship.sail_level = 2
		else:
			# Xoay ngang mạn về phía mục tiêu.
			var a := dir.rotated(Vector3.UP, PI * 0.5)
			var b := dir.rotated(Vector3.UP, -PI * 0.5)
			var pick := a if fwd.dot(a) > fwd.dot(b) else b
			if dist < 70.0:
				pick = (pick - dir * 0.5).normalized()
			_steer_to(pick)
			ship.sail_level = 1
		_try_fire(target, dist)
	else:
		var to_w := waypoint - p
		to_w.y = 0.0
		if to_w.length() < 130.0 or wp_timer <= 0.0:
			_pick_waypoint()
		_steer_to(to_w.normalized())
		ship.sail_level = 1


func _try_fire(player: Ship, dist: float) -> void:
	if dist > 250.0:
		return
	var p := ship.global_position
	var lead := player.global_position + player.velocity * (dist / Game.BALL_SPEED)
	var to := lead - p
	to.y = 0.0
	to = to.normalized()
	var r := ship.right()
	var d := to.dot(r)
	if absf(d) < 0.90:
		return
	var side := 1 if d > 0.0 else 0
	if ship.can_fire(side):
		ship.fire(side, lead, 2.4)
