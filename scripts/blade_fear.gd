class_name BladeFear
extends RefCounted
## Người chơi cầm kiếm trần giữa phố: dân ở gần đứng lại nhìn, lùi ra, tránh đường; trẻ con chạy; lính tuần tới nhắc cất
## đi. Chỉ là thái độ, không tính truy nã (đánh trúng ai mới tính: scripts/civilians.gd).

const SEE := 6.0           # trong tầm này thì để ý
const ROOM := 3.8          # gần hơn thì lùi
const BACK_V := 1.05
const WARN_D := 9.0        # lính thấy kiếm trần trong tầm này
const WARN_GAP := 25000    # ms giữa hai lần nhắc

static var _warn_ms := -WARN_GAP
static var _warns := 0


static func bare(ch: Variant) -> bool:
	return ch is PlayerCharacter and (ch as PlayerCharacter).active and (ch as PlayerCharacter).alive and (ch as PlayerCharacter).ship == null \
		and (ch as PlayerCharacter).level == "land" and (ch as PlayerCharacter).human.armed_now() == "sword"


## Một bước của người trong đám đông. Trả true nếu người đó đang bận dè chừng (thôi việc thường ngày).
static func step(cr: Crowd, c: Crowd.Citizen, delta: float, ch: Node3D, is_bare: bool) -> bool:
	var to := ch.global_position - c.global_position
	to.y = 0.0
	var d := to.length()
	if c.kind == "guard":
		return _guard(cr, c, delta, ch, to, d, is_bare)
	if not is_bare or d > SEE + (1.0 if c.wary > 0.0 else 0.0) or c.kind == "sitter":
		if c.wary > 0.0:
			c.wary = 0.0
			c.talk_t = 0.0
			if c.kind in ["talker", "buyer"] and Vector2(c.global_position.x - c.spot.x, c.global_position.z - c.spot.z).length() > 0.15:
				c.at = cr._nearest_node(c.global_position)
				c.path = []
				c.wait = 1.0
				c.back = true
		return false
	if c.kind == "kid":
		if d < ROOM:
			cr._flee(c, ch.global_position, cr._rng.randf_range(1.6, 2.6))
		return false
	c.wary += delta
	if d < ROOM:
		var away := -to / maxf(d, 0.05)
		var np := c.global_position + away * BACK_V * delta
		var gy := cr.ground_y(np.x, np.z)
		cr._face_to(c, to, delta, 7.0)
		if absf(gy - c.global_position.y + c.ground_off) < 0.4 and (gy > 0.5 or cr._on_pier(np.x, np.z)) and cr._clear_line(c.global_position, c.global_position + away * 0.8):
			np.y = gy + c.ground_off
			c.global_position = np
			c.human.gait("u2/Walk_Carry" if c.loaded else Human.A_WALK, -BACK_V, 0.2)
		else:
			c.human.play(Human.A_IDLE, 0.25)
		return true
	# Đủ xa: đứng nhìn một lúc. Đường đi tiếp mà dẫn sát người cầm kiếm thì đổi hướng.
	if c.kind in ["walker", "porter"] and c.wary > 2.4:
		if c.path.is_empty() or not _toward(c.global_position, cr.nodes[c.path[0]], ch.global_position):
			return false
		if c.kind == "walker":
			c.at = cr._nearest_node(c.global_position)
			c.path = []
			c.wait = 0.0
			cr._random_walk(c, 4)
			c.wary = 1.6
	cr._face_to(c, to, delta, 5.0)
	c.human.play(Human.A_IDLE, 0.25)
	return true


## Đoạn a → b có đi ngang gần p không (theo mặt bằng).
static func _toward(a: Vector3, b: Vector3, p: Vector3) -> bool:
	var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return q.distance_to(Vector2(p.x, p.z)) < ROOM


static func _guard(cr: Crowd, c: Crowd.Citizen, delta: float, ch: Node3D, to: Vector3, d: float, is_bare: bool) -> bool:
	if c.wary > 0.0:
		c.wary -= delta
		if not is_bare or c.alarm_t > 0.0 or d > WARN_D + 4.0:
			c.wary = 0.0
			return false
		if d > 2.7:
			cr._walk_to(c, ch.global_position - to / d * 2.4, 1.5, delta, null, false)
			c.human.play("Walk_Formal", 0.2)
			c.at = cr._nearest_node(c.global_position)
			c.path = []
		else:
			cr._face_to(c, to, delta, 7.0)
			c.human.play(Human.A_TALK, 0.25)
		return true
	if is_bare and d < WARN_D and c.alarm_t <= 0.0 and Game.wanted_stars() < 2 and cr.guards_fighting.is_empty() and warn(c, ch):
		c.wary = 4.0
		return true
	return false


## Lính (tuần hoặc gác) nhắc cất kiếm. Trả true nếu vừa nhắc.
static func warn(who: Node3D, ch: Node3D) -> bool:
	var now := Time.get_ticks_msec()
	if now - _warn_ms < WARN_GAP:
		return false
	var w := ch.get("world") as Node
	if w == null or not bool(w.call("line_clear", who.global_position + Vector3(0, 1.6, 0), ch.global_position + Vector3(0, 1.2, 0))):
		return false
	_warns = _warns + 1 if now - _warn_ms < 120000 else 0
	_warn_ms = now
	Game.say(Loc.t("Lính: “Tra kiếm vào vỏ đi, thuyền trưởng. Giữa phố không ai rút gươm.”" if _warns % 2 == 0 else "Lính: “Ta nhắc lần nữa: cất thanh kiếm đó đi.”"))
	return true
