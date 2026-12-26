class_name ShipGuard
extends RefCounted
## AE8: thuyền trưởng rời tàu (lên bờ, bơi) mà tàu bị tàu khác bắn: thuỷ thủ tự bắn trả (đang neo đúng mạn thì
## bắn luôn, không thì nhổ neo quay mạn). Địch chìm hoặc bỏ chạy thì đưa tàu về chỗ gần thuyền trưởng nhất để
## đón (cầu tàu nếu đang ở cảng, không thì chỗ nước đủ sâu). Thua thì tàu chìm như thường (World._on_player_sunk).
## World._autopilot gọi update mỗi khung.

enum { IDLE, FIGHT, RETURN, DOCK }

const CHASE := 380.0         # địch chạy xa hơn chừng này là coi như đã bỏ chạy
const LEASH := 550.0         # không đuổi xa chỗ đậu cũ quá chừng này
const CALM := 6.0            # hết địch chừng này giây mới quay về
const DOCK_SPEED := 5.0

var w: Node
var state := IDLE
var home := Transform3D()    # chỗ tàu đậu lúc bị đánh
var home_port: Island = null
var port: Island = null      # cảng đang về (null: đón ở chỗ nước sâu)
var dest := Vector3.ZERO
var _moved := false          # đã nhổ neo
var _calm := 0.0
var _near: Ship = null       # địch gần nhất đang thấy (kể cả khi đã thôi đuổi)
var _idle_guns := 0.0
var _tries := 0
var _char_at := Vector3.ZERO
var _warned := 0             # 1: đã báo dưới nửa thân, 2: đã báo sắp chìm
var _dock: Array = []        # các Transform3D lướt vào cầu
var _dry_said := false       # đã báo hết đạn trong trận này
var _course := {}            # lộ trình thuyền trưởng đã đặt trước trận: mượn bánh lái xong thì trả lại


func reset() -> void:
	if state == RETURN:
		w.clear_course()
	if state != IDLE and is_instance_valid(w.player_ship) and not w.player_ship.sinking:
		_give_back_course()
	_course = {}
	state = IDLE
	_dock = []
	_warned = 0
	w._mate_foe = null


## Hết sạch đạn pháo mạn: nhổ neo ra đánh chỉ là nộp mạng.
func _dry(s: Ship) -> bool:
	return s.ammo_limited and Ammo.count("round") + Ammo.count("heavy") + Ammo.count("chain") <= 0


func _give_back_course() -> void:
	if _course.is_empty():
		return
	w.course_goal = _course.goal
	w.course_name = _course.name
	w._goal_port = _course.port
	_course = {}


## Trả true: đang tự lo con tàu (World không chạy người lái thường).
func update(dt: float) -> bool:
	var s: Ship = w.player_ship
	var ch: PlayerCharacter = w.character
	if w.mode != w.Mode.FOOT or not is_instance_valid(s) or s.sinking or s.boarded or w._dead \
			or w.hunting() or ch.ship == s or not (w._boarding as Dictionary).is_empty():
		if state != IDLE:
			reset()
		return false
	var hit_ago: int = Time.get_ticks_msec() - int(w._hit_ms)
	if state == IDLE:
		var by: Variant = s.last_attacker
		if hit_ago > 3000 or not is_instance_valid(by) or not (by is Ship):
			return false
		_begin(s)
	_warn(s)
	_near = w._mate_pick_foe(dt)
	w._mate_foe = _near
	var foe := _near
	# Địch chạy xa, hoặc đã đuổi quá xa chỗ đậu: thôi đuổi mà về (ngang mạn thì vẫn bắn).
	var limit := LEASH if state == FIGHT else LEASH - 200.0
	if foe != null and (s.global_position.distance_to(foe.global_position) > CHASE or s.global_position.distance_to(home.origin) > limit):
		foe = null
	if state != FIGHT and foe != null and not _dry(s) and (hit_ago < 3000 or s.global_position.distance_to(foe.global_position) < 280.0):
		if state == RETURN:
			w.clear_course()
		_dock = []
		state = FIGHT
		_moved = true        # đang trên đường về / đang dạt vào cầu (đã thả neo): xong trận vẫn phải về tiếp
		_calm = 0.0
		_idle_guns = 0.0
	match state:
		FIGHT:
			_fight(s, foe, dt)
		RETURN:
			w._mate_fire(s, _near, dt)
			_go_back(s)
		DOCK:
			_glide(s, dt)
	if state == IDLE:
		w._mate_foe = null
		_give_back_course()
	return true


func _begin(s: Ship) -> void:
	state = FIGHT
	home = s.global_transform
	home_port = null
	for isl: Island in w.islands:
		if isl.has_port and home.origin.distance_to(isl.mooring.origin) < 40.0:
			home_port = isl
	_moved = not s.anchored
	_calm = 0.0
	_idle_guns = 0.0
	_warned = 0
	_dry_said = false
	_course = {} if w.course_goal == null else {"goal": w.course_goal, "name": w.course_name, "port": w._goal_port}
	Game.say(w.tr("Tàu của bạn đang bị tấn công! Anh em trên tàu đánh trả."))
	Sfx.shout("combat_on", 6.0)


func _warn(s: Ship) -> void:
	var k := s.hp / s.max_hp
	if k < 0.25 and _warned < 2:
		_warned = 2
		Game.say(w.tr("Tàu của bạn sắp chìm!"))
	elif k < 0.5 and _warned < 1:
		_warned = 1
		if not w.landing.ashore:      # đang đổ bộ thì landing.gd đã báo câu này
			Game.say(w.tr("Tàu của bạn đã vỡ quá nửa thân!"))


func _fight(s: Ship, foe: Ship, dt: float) -> void:
	w._mate_fire(s, foe, dt)
	if foe == null:
		s.rudder = 0.0
		if _moved:
			s.sail_target = mini(s.sail_target, 1)
			_steer_clear(s, s.forward(), 1)
		_calm += dt
		if _calm >= CALM:
			_start_return(s)
		return
	_calm = 0.0
	if not w._has_hands(s):
		return
	if _dry(s):
		if not _dry_said:
			_dry_said = true
			Game.say(w.tr("Tàu hết đạn pháo! Anh em rút về đón bạn.") if _moved else w.tr("Tàu hết đạn pháo! Anh em nép tại chỗ, bạn về ngay đi."))
		if _moved:
			_start_return(s)
		return
	if not _moved:
		# Đang neo mà địch nằm đúng mạn thì đứng yên bắn; lệch mạn lâu quá mới nhổ neo.
		var to := foe.global_position - s.global_position
		to.y = 0.0
		var broad: bool = to.length() < float(w.MATE_RANGE) and absf(to.normalized().dot(s.right())) > 0.9
		_idle_guns = 0.0 if broad else _idle_guns + dt
		if _idle_guns < 3.0:
			return
		_moved = true
		Game.say(w.tr("Anh em nhổ neo, đưa tàu ra đánh."))
	# Rời cầu tàu: đi thẳng cho thoát đầu cầu, hơi chếch ra biển rồi mới quay mạn.
	var gone := s.global_position.distance_to(home.origin)
	if home_port != null and gone < s.half_len + 45.0:
		var fwd := -home.basis.z
		var out := Vector3(home_port.port_dir.x, 0.0, home_port.port_dir.y)
		s.anchored = false
		s.sail_target = 1
		s.rudder = 0.0 if gone < s.half_len + 6.0 else s.helm_for(s.forward().signed_angle_to((fwd + out * 0.7).normalized(), Vector3.UP), 2.0)
		return
	w._mate_steer(s, foe)


func _steer_clear(s: Ship, want: Vector3, sail: int) -> void:
	var p := s.global_position
	var fwd := s.forward()
	var look := maxf(1.0, s.heft)
	if w.terrain_height(p + fwd * 70.0 * look) > -4.5 or w.terrain_height(p + fwd * 140.0 * look) > -4.5:
		var l: float = w.terrain_height(p + fwd.rotated(Vector3.UP, 0.8) * 110.0)
		var r: float = w.terrain_height(p + fwd.rotated(Vector3.UP, -0.8) * 110.0)
		want = fwd.rotated(Vector3.UP, 0.8 if l < r else -0.8)
	s.sail_target = sail
	s.rudder = s.helm_for(fwd.signed_angle_to(want, Vector3.UP), 2.0)


func _start_return(s: Ship) -> void:
	# Chưa rời chỗ neo: cứ đậu nguyên đó, thuyền trưởng biết tàu ở đâu.
	if not _moved:
		Game.say(w.tr("Địch đã bị đánh lui, tàu vẫn đậu chờ bạn."))
		state = IDLE
		_warned = 0
		return
	# Địch còn khoẻ mà mình thôi đuổi (đã đi quá xa) thì đừng báo là thắng.
	var beaten := not is_instance_valid(_near) or _near.hp < _near.max_hp * 0.25 or s.global_position.distance_to(_near.global_position) > CHASE
	if _dry_said:
		pass                 # đã báo rút về vì hết đạn
	elif beaten:
		Game.say(w.tr("Địch đã bị đánh lui. Anh em đưa tàu về đón bạn."))
	else:
		Game.say(w.tr("Không đuổi theo nữa, anh em đưa tàu về đón bạn."))
	_tries = 0
	_plan(s)


## Chỗ đón: cảng thuyền trưởng đang ở, không thì về đúng cầu tàu đã rời, không nữa thì chỗ nước đủ sâu gần
## thuyền trưởng nhất.
func _plan(s: Ship) -> void:
	_char_at = w.character.global_position
	port = home_port
	for isl: Island in w.islands:
		if isl.has_port and Vector2(isl.pier_end.x - _char_at.x, isl.pier_end.z - _char_at.z).length() < 260.0:
			port = isl
	if port != null:
		var out := Vector3(port.port_dir.x, 0.0, port.port_dir.y)
		var m: Transform3D = w.mooring_for(port, s)
		dest = m.origin + out * (s.half_len + 35.0)
	else:
		dest = pickup_spot(s, _char_at)
	state = RETURN
	w.clear_course()
	w.course_goal = dest
	w.course_name = w.tr("chỗ đón bạn")
	w._goal_port = true


## Điểm nước đủ sâu (cả quanh thân) gần `at` nhất; không thấy thì quay về chỗ đậu cũ.
func pickup_spot(s: Ship, at: Vector3) -> Vector3:
	var deep := -(float(s.spec["draft"]) + 1.8)
	var r := s.half_len + 14.0
	while r < 1600.0:
		var best := Vector3.INF
		for i in 32:
			var a := TAU * i / 32.0
			var p := Vector3(at.x + cos(a) * r, 0.0, at.z + sin(a) * r)
			if w.terrain_height(p) > deep or Game.edge_dist(p) > Game.WORLD_RADIUS - 100.0:
				continue
			var ok := true
			for k in 8:
				var b := TAU * k / 8.0
				ok = ok and w.terrain_height(p + Vector3(cos(b), 0, sin(b)) * (s.half_len + 6.0)) <= deep
			if ok and (best == Vector3.INF or p.distance_to(s.global_position) < best.distance_to(s.global_position)):
				best = p
		if best != Vector3.INF:
			return best
		r += 18.0
	return home.origin


func _go_back(s: Ship) -> void:
	# Thuyền trưởng đi chỗ khác xa: tính lại chỗ đón.
	if w.character.global_position.distance_to(_char_at) > 160.0:
		_plan(s)
	var near := Vector2(s.global_position.x - dest.x, s.global_position.z - dest.z).length() < 45.0
	if w.course_goal != null and not near:
		w._follow_course(s, true)
		return
	if not near and _tries < 3:
		_tries += 1
		_plan(s)
		return
	w.clear_course()
	s.anchored = true
	s.sail_target = 0
	s.rudder = 0.0
	if near and port != null:
		# Áp cầu: quay song song bờ ở ngoài rồi dạt ngang vào.
		var out := Vector3(port.port_dir.x, 0.0, port.port_dir.y)
		var m: Transform3D = w.mooring_for(port, s)
		_dock = [Transform3D(m.basis, m.origin + out * (s.half_len + 10.0)), m]
		state = DOCK
		return
	Game.say(w.tr("Tàu đã thả neo gần bạn, bơi ra là lên được.") if near else w.tr("Không đưa tàu tới gần hơn được, anh em thả neo chờ."))
	state = IDLE


func _glide(s: Ship, dt: float) -> void:
	s.anchored = true
	if absf(s.speed) > 0.8:
		return              # neo xuống cho tàu đứng lại đã rồi mới dạt vào cầu
	s.speed = 0.0
	var to: Transform3D = _dock[0]
	var d := to.origin - s.global_position
	d.y = 0.0
	var yaw := to.basis.get_euler().y
	var turn := wrapf(yaw - s.rotation.y, -PI, PI)
	s.global_position += d.limit_length(DOCK_SPEED * dt)
	s.rotation.y += clampf(turn, -0.25 * dt, 0.25 * dt)
	if d.length() > 0.3 or absf(turn) > 0.02:
		return
	s.global_transform = to
	_dock.pop_front()
	if not _dock.is_empty():
		return
	state = IDLE
	_warned = 0
	w._land_island = port
	var side := signf(s.to_local(port.pier_end).x)
	if float(s.prof.F) >= w.GANGWAY_MIN_F:
		w._drop_gangway(port, side)
	Game.say(w.tr("Tàu đã cập lại cầu tàu %s chờ bạn.") % w.tr(str(port.def["port"])))
