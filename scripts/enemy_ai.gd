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
var lead: Ship = null       # AN5: đi theo tàu này, giữ chỗ `slot`
var slot := Vector3.ZERO    # so với tàu dẫn: x sang phải, z lùi về sau (m)
var course: Array = []      # tàu dẫn: các điểm phải qua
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


## Người chơi có phải thù của tàu này không (hải tặc luôn; tàu hoàng gia khi nước đó truy nã mình / vừa bị bắn; thợ săn
## tiền thưởng khi đang săn). Tàu vừa được tha thì chỉ lo chạy.
func _hates_player() -> bool:
	return Bounty.foe(ship) or (ship.faction != "merchant" and aggro > 0.0 and not ship.has_meta("spared"))


## AQ2: tàu đi săn chạy tới chỗ mình, tàu vừa được tha chạy ra xa (scripts/bounty.gd).
func _on_errand() -> bool:
	if not ship.has_meta("hunter") and not ship.has_meta("spared"):
		return false
	var dir: Vector3 = (world.get("bounty") as Bounty).heading(ship)
	if dir == Vector3.ZERO:
		return false
	_steer_to(dir)
	ship.sail_level = 2
	return true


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


## Chỗ trên mặt biển ứng với `at` trong đội hình của tàu dẫn.
static func station(l: Ship, at: Vector3) -> Vector3:
	var f := l.forward()
	f.y = 0.0
	f = f.normalized()
	return l.global_position + f.cross(Vector3.UP) * at.x - f * at.z


## AN5: bám chỗ trong đội hình. Còn xa thì chạy thẳng tới, gần thì đi song song với tàu dẫn, nới buồm cho vừa tốc độ.
func _keep_station(p: Vector3) -> bool:
	if lead == null:
		return false
	if not is_instance_valid(lead) or lead.sinking or lead.boarded:
		lead = null
		return false
	var f := lead.forward()
	f.y = 0.0
	f = f.normalized()
	var off := station(lead, slot) - p
	off.y = 0.0
	var ahead := off.dot(f)
	var side := off - f * ahead
	var dir := off.normalized() if ahead > 170.0 else (f * 90.0 + side).normalized()
	# Đội hình đang xáo trộn (tàu dẫn bẻ lái, vừa đánh nhau xong): giãn ra khỏi tàu nào ở quá gần.
	for o_v: Variant in world.get("enemies"):
		if is_instance_valid(o_v) and o_v != ship:
			var d := p - (o_v as Ship).global_position
			d.y = 0.0
			var room := 60.0 + ship.half_len * 0.5 + (o_v as Ship).half_len * 0.5
			if d.length() < room and d.length() > 0.1:
				dir += d.normalized() * (1.0 - d.length() / room) * 2.5
	_steer_to(dir.normalized() if dir.length() > 0.05 else f)
	var want := maxf(lead.speed + clampf(ahead * 0.05, -2.5, 5.0), 0.8)
	var top := ship.max_speed()
	ship.sail_level = 1 if want <= top * 0.5 else 2
	ship.pace = clampf(want / (top * (0.5 if ship.sail_level == 1 else 1.0)), 0.2, 1.0)
	return true


func _physics_process(delta: float) -> void:
	ship.pace = 1.0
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
	# Tàu hộ tống không để bị nhử đi xa: cách tàu hàng quá thì bỏ đuổi, trừ kẻ vừa bắn vào đoàn.
	if target_ok and is_instance_valid(lead) and ship.faction == "navy" and aggro <= 0.0 and grudge_t <= 0.0 and p.distance_to(lead.global_position) > 650.0:
		target_ok = false
	var dist := 99999.0
	var to_p := Vector3.ZERO
	if target_ok:
		to_p = target.global_position - p
		to_p.y = 0.0
		dist = to_p.length()

	var merchant := ship.faction == "merchant"
	var weak := ship.hp < ship.max_hp * 0.25 and not bool(ship.spec.get("fireship", false))
	var fleeing := target_ok and ((not merchant and weak and dist < SEE_R) or (merchant and dist < SEE_R + 200.0))
	var engaging := target_ok and not merchant and not weak and dist < ENGAGE_R

	if engaging and _fire_run(to_p.normalized(), dist):
		return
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
	elif not _on_errand() and not _keep_station(p):
		if not course.is_empty():
			waypoint = course[0]
			wp_timer = 60.0
			if Vector2(waypoint.x - p.x, waypoint.z - p.z).length() < 140.0:
				course.pop_front()
		var to_w := waypoint - p
		to_w.y = 0.0
		if to_w.length() < 130.0 or wp_timer <= 0.0:
			_pick_waypoint()
		_steer_to(to_w.normalized())
		ship.sail_level = 1


# ---------- Tàu hoả công (Game.SHIPS "fireship") ----------

const LIGHT_R := 95.0            # khoảng cách hai mép thân thì châm lửa
const BURST_R := 5.0             # còn chừng này thì nổ
var _lit := -1.0                 # >= 0: đã châm lửa được bấy nhiêu giây
var _hailed := false


## Lao thẳng vào mục tiêu, tới gần thì châm lửa, áp sát thì nổ tung. Bắn chìm nó từ xa thì thôi. false = không phải tàu hoả công.
func _fire_run(dir: Vector3, dist: float) -> bool:
	if not bool(ship.spec.get("fireship", false)) or ship.has_meta("doomed"):
		return false
	var lead := target.global_position + target.velocity * clampf(dist / maxf(ship.max_speed(), 1.0), 0.0, 6.0) - ship.global_position
	lead.y = 0.0
	_steer_to(lead.normalized() if lead.length() > 1.0 else dir)
	ship.sail_level = 2
	var local := target.to_local(ship.global_position)
	var gap := Vector2(maxf(absf(local.x) - target.half_beam, 0.0), maxf(absf(local.z) - target.half_len, 0.0)).length() - ship.half_beam
	if target == world.get("player_ship") and not _hailed and dist < 320.0:
		_hailed = true
		Game.say(tr("Tàu hoả công đang lao tới! Nó chở đầy dầu hắc và thuốc súng, bắn chìm hoặc né đi."))
	if _lit < 0.0:
		if gap < LIGHT_R:
			_lit = 0.0
			for t: float in [0.30, 0.52, 0.72]:
				var z := ShipLayout.z_of(ship.prof, t)
				ship.add_hazard("fire", ShipLayout.off_hole(ship.prof, Vector3(0.6, ShipLayout.floor_y(ship.prof, 0.6, z), z)), 0)
		return true
	_lit += get_physics_process_delta_time()
	if gap < BURST_R or _lit > 45.0:
		var at := ship.global_position + Vector3.UP * 3.0
		FX.explosion(ship.get_parent(), at + dir * ship.half_len * 0.4, 1.6)
		Blast.splash(world, ship, at, FIRE_POWER)
		ship.set_meta("no_splash", true)
		ship.hp = 0.0
		ship.call("_start_sinking")
	return true


const FIRE_POWER := 2.0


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
