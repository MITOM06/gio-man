extends Node
## Trí tuệ tàu địch: lang thang, tránh đảo, áp sát rồi xoay ngang để bắn mạn, bỏ chạy khi yếu.
## Gắn làm con của một Ship.

const ShipPilot := preload("res://scripts/ship_pilot.gd")

var ship: Ship
var world: Node
var waypoint := Vector3.ZERO
var wp_timer := 0.0
var aggro := 0.0           # tàu buôn: thời gian còn "hoảng" sau khi bị bắn  # no-tr
var pilot: ShipPilot        # AR4: chọn hướng thoáng, thoát cạn
var _dt := 1.0 / 60.0
var _vain := 0.0            # bám địch bao lâu rồi mà chưa bắn được loạt nào
var _vain_d := 1e9          # khoảng cách gần nhất trong lúc đó
var _give_up: Ship = null   # đuổi mãi không kịp: bỏ con này một lúc
var _give_up_t := 0.0
var _flee_dir := Vector3.ZERO
var _flee_t := 0.0
var target: Ship = null     # tàu đang nhắm (người chơi hoặc tàu máy khác)
var grudge: Ship = null     # kẻ vừa bắn mình: coi là thù một lúc, dù cùng phe
var grudge_t := 0.0
var _scan_t := 0.0
var lead: Ship = null       # AN5: đi theo tàu này, giữ chỗ `slot`
var slot := Vector3.ZERO    # so với tàu dẫn: x sang phải, z lùi về sau (m)
var course: Array = []      # tàu dẫn: các điểm phải qua
const SEE_R := 700.0
const ENGAGE_R := 430.0
const GUN_R := 235.0        # xa hơn chừng này thì đừng phí đạn
const HOLD_R := 125.0       # cự ly đấu mạn ưa thích
const PATIENCE := 60.0      # bám chừng này giây mà không bắn được, không gần thêm được thì bỏ


func _ready() -> void:
	ship = get_parent() as Ship
	ship.damaged.connect(_on_damaged)
	pilot = ShipPilot.new(ship, world)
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
	_go(dir, 2)
	return true


## AT2.6: người chơi đang ở dưới xuồng săn cá thì tàu nào còn ở ngoài tầm cũng tự lánh ra xa; đã ở sát rồi thì đánh như thường.
const HUNT_NEAR := 230.0
const HUNT_CLEAR := 950.0


func _yield_to_hunt(p: Vector3) -> bool:
	if not bool(world.call("hunting")):
		_hunt_close = false
		return false
	var player: Ship = world.get("player_ship")
	if not is_instance_valid(player) or grudge_t > 0.0 and is_instance_valid(grudge) and grudge != player:
		return false
	var to := player.global_position - p
	to.y = 0.0
	# Đã giáp trận thì đánh tới cùng, trừ khi tự nó ra xa gấp rưỡi tầm sát.
	_hunt_close = to.length() < HUNT_NEAR * (1.5 if _hunt_close else 1.0) and ship.faction != "merchant" and _hates_player()
	if _hunt_close or to.length() > HUNT_CLEAR:
		return false
	_go(_way_out(to.normalized()), 2)
	return true


var _hunt_close := false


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
		if want and dp < best and not (player == _give_up and dp > HOLD_R):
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
		if not want2 or (o == _give_up and not feud):
			continue
		var d := p.distance_to(o.global_position)
		if d < best:
			best = d
			target = o


## Điểm đi dạo kế tiếp: đi thẳng tới đó được mà không phải lách qua đảo nào.
func _pick_waypoint() -> void:
	wp_timer = 80.0
	var from := ship.global_position
	for attempt in 24:
		var a := randf() * TAU
		var p := from + Vector3(cos(a), 0, sin(a)) * randf_range(400.0, 1500.0 if attempt < 16 else 700.0)
		if Game.edge_dist(p) > Game.WORLD_RADIUS - 350.0:
			continue
		if world.call("is_open_sea", p, 160.0) and (attempt >= 20 or ShipPilot.clear_run(world, from, p)):
			waypoint = p
			return
	# Bị vây trong vịnh hẹp: cứ đi tới, người lái lo tránh cạn.
	waypoint = from + (ship.forward() if Game.edge_dist(from) < Game.WORLD_RADIUS - 350.0 else (Game.WORLD_CENTER - from).normalized()) * 600.0


## Đi về hướng dir với buồm sail; người lái (ShipPilot) lo tránh cạn, tránh tàu khác. ram: tàu cố ý áp vào.
func _go(dir: Vector3, sail: int, ram: Ship = null) -> void:
	pilot.steer(dir, sail, _dt, ram)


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
	var want := maxf(lead.speed + clampf(ahead * 0.05, -2.5, 5.0), 0.8)
	var top := ship.max_speed()
	_go(dir.normalized() if dir.length() > 0.05 else f, 1 if want <= top * 0.5 else 2)
	ship.pace = clampf(want / (top * (0.5 if ship.sail_level == 1 else 1.0)), 0.2, 1.0)
	return true


func _physics_process(delta: float) -> void:
	ship.pace = 1.0
	_dt = delta
	if ship.sinking or ship.boarded:
		return
	aggro = maxf(0.0, aggro - delta)
	wp_timer -= delta
	_give_up_t = maxf(0.0, _give_up_t - delta)
	if _give_up_t <= 0.0 or not is_instance_valid(_give_up):
		_give_up = null
	var p := ship.global_position

	if Game.edge_dist(p) > Game.WORLD_RADIUS - 200.0:
		waypoint = p + (Game.WORLD_CENTER - p).normalized() * 900.0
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

	if _yield_to_hunt(p):
		return
	var merchant := ship.faction == "merchant"
	var weak := ship.hp < ship.max_hp * 0.25 and not bool(ship.spec.get("fireship", false))
	var fleeing := target_ok and ((not merchant and weak and dist < SEE_R) or (merchant and dist < SEE_R + 200.0))
	# Vừa bị bắn từ xa thì lao vào trả đòn, không đi dạo tiếp dưới làn đạn.
	var stung := grudge_t > 0.0 or aggro > 50.0
	var engaging := target_ok and not merchant and not weak and dist < (SEE_R if stung else ENGAGE_R)

	if engaging and _fire_run(to_p.normalized(), dist):
		return
	if not engaging:
		_vain = 0.0
		_vain_d = 1e9
	if fleeing:
		_go(_way_out(to_p.normalized()), 2)
		if not merchant or aggro > 0.0:
			_try_fire(target, dist)
	elif engaging:
		var ahead := target.global_position + target.velocity * (dist / Game.BALL_SPEED) - p
		ahead.y = 0.0
		var dir := ahead.normalized()
		if target == world.get("player_ship") and bool(world.call("wants_grapple", ship)):
			# Tàu kia sắp nổ: áp thẳng vào cho vừa tầm quăng móc.
			_go(dir, 2 if dist > ship.half_len + target.half_len + 25.0 else 1, target)
		else:
			_fight(dir, dist)
		_try_fire(target, dist)
		_patience(dist)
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
		_go(to_w.normalized(), 1)


## Mạn side còn đủ khẩu đã nạp để bắn một loạt ra hồn không.
func _loaded(side: int) -> bool:
	var r := ship.guns_ready(side)
	return r.y > 0 and r.x >= r.y * 0.5


## Đấu mạn: xa thì đón đầu chếch sang một bên (không đuổi thẳng đuôi), trong tầm mà pháo đã nạp thì xoay mạn đã nạp ra,
## đang nạp thì vừa đi vừa khép cự ly. Địch chạy trước mặt thì thành ra chạy chữ chi: khép lại, xoay mạn nã, khép lại.
func _fight(dir: Vector3, dist: float) -> void:
	var fwd := ship.forward()
	# Hướng đi để địch nằm bên mạn phải (a) / mạn trái (b).
	var a := dir.rotated(Vector3.UP, PI * 0.5)
	var b := dir.rotated(Vector3.UP, -PI * 0.5)
	var ra := _loaded(1)
	var rb := _loaded(0)
	var pick := a if fwd.dot(a) + (0.7 if ra else 0.0) > fwd.dot(b) + (0.7 if rb else 0.0) else b
	if dist > GUN_R:
		_go((dir * dist + pick * 90.0).normalized(), 2)
		return
	var ready := ra or rb
	var want := pick
	if ready and dist > 40.0:
		want = pick + dir * clampf((dist - HOLD_R) / 160.0, -0.5, 0.35)
	elif dist > HOLD_R * 0.8:
		want = pick + dir * clampf((dist - HOLD_R * 0.7) / 70.0, 0.2, 1.6)
	else:
		want = pick - dir * 0.45
	var run := target.velocity.dot(dir) > ship.max_speed() * 0.4      # nó đang bỏ chạy
	_go(want.normalized(), 2 if run or dist > 190.0 else 1)


## Bám mãi mà không bắn được, cũng không gần thêm: bỏ con này một lúc, đi việc khác.
func _patience(dist: float) -> void:
	_vain += _dt
	if dist < _vain_d - 40.0:
		_vain_d = dist
		_vain = minf(_vain, PATIENCE * 0.4)
	if _vain > PATIENCE:
		_give_up = target
		_give_up_t = 50.0
		_vain = 0.0
		_vain_d = 1e9
		target = null
		_pick_waypoint()


## Hướng chạy thoát: xa kẻ địch mà phía trước còn nhiều nước, không cắm đầu vào vịnh cụt.
func _way_out(foe_dir: Vector3) -> Vector3:
	_flee_t -= _dt
	if _flee_t > 0.0 and _flee_dir != Vector3.ZERO and _flee_dir.dot(foe_dir) < 0.35:
		return _flee_dir
	_flee_t = 2.5
	var p := ship.global_position
	var best := -1e9
	for i in 16:
		var d := Vector3(sin(i * TAU / 16.0), 0.0, cos(i * TAU / 16.0))
		var room := 0.0
		for r: float in [70.0, 140.0, 230.0, 340.0, 470.0, 620.0]:
			var q := p + d * r
			if ShipPilot.depth(world, q.x, q.z) > -8.0 or Game.edge_dist(q) > Game.WORLD_RADIUS - 200.0:
				break
			room = r
		var s := -d.dot(foe_dir) + room / 620.0 * 1.3 + d.dot(ship.forward()) * 0.25 + (0.15 if d.dot(_flee_dir) > 0.95 else 0.0)
		if s > best:
			best = s
			_flee_dir = d
	return _flee_dir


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
	_go(lead.normalized() if lead.length() > 1.0 else dir, 2, target)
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


func _try_fire(foe: Ship, dist: float) -> void:
	if dist > 250.0:
		return
	var side := _bears(foe, dist)
	if side < 0 or not ship.can_fire(side):
		return
	var aim := foe.global_position + foe.velocity * (dist / Game.BALL_SPEED)
	if ShipPilot.lane_clear(world, ship, foe, aim):      # tàu mình hay tàu không thù nằm trên đường đạn: khoan bắn
		ship.fire(side, aim, 2.4)
		_vain = 0.0
		_vain_d = 1e9


## Địch đang nằm ngang mạn nào (0 trái, 1 phải); -1 = chưa mạn nào chĩa vào được.
func _bears(foe: Ship, dist: float) -> int:
	var to := foe.global_position + foe.velocity * (dist / Game.BALL_SPEED) - ship.global_position
	to.y = 0.0
	var d := to.normalized().dot(ship.right())
	return -1 if absf(d) < 0.90 else (1 if d > 0.0 else 0)
