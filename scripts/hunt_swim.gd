class_name HuntSwim
extends Node3D
## Sau cú đập cuối: người chơi và hai người chèo bơi về tàu, cá lượn quanh rồi đuổi người ở xa tàu nhất; bơi chậm thì bị cắn.
## Thuỷ thủ bơi tới thang mạn gần nhất, trèo lên boong rồi về trạm. Xong khi mọi người còn sống đã lên tàu.
## Quá lâu: anh em quăng dây kéo thuỷ thủ lên; người chơi thì được xuồng đón (rescue_to_ship).

const MEN_SPD := [2.9, 3.3]
const CHASE_SPD := 5.3
const CHASE_FOR := 5.5
const BITE_ME := 22.0
const BITE_MAN := 40.0
const MEN_MAX := 60.0          # quá chừng này giây thì thuỷ thủ được kéo lên bằng dây
const ME_MAX := 100.0          # người chơi còn dưới nước quá chừng này thì được đón về

var world: Node
var running := false
var men: Array = []            # [{n: Human, id, hp, st, spd, t, y, phase, side, lt, a, b}]
var fish: BigFish
var bites := 0                 # số cú cắn trúng (kiểm thử đọc)
var lost := 0

var _t := 0.0
var _fs := "circle"
var _ft := 0.0
var _prey: Variant = null      # Dictionary của thuỷ thủ, hoặc "me"
var _wreck: Node = null
var _me_done := false


func ids() -> Array:
	var out: Array = []
	for m: Dictionary in men:
		if int(m.id) >= 0:
			out.append(int(m.id))
	return out


## list: [{n: Human (con của world), id}].
func begin(list: Array, f: BigFish, wreck: Node) -> void:
	running = true
	_t = 0.0
	_fs = "circle"
	_ft = 0.0
	_prey = null
	_me_done = false
	bites = 0
	lost = 0
	fish = f
	_wreck = wreck
	men = []
	for i in list.size():
		var e: Dictionary = list[i]
		men.append({"n": e.n, "id": int(e.id), "hp": 100.0, "st": "swim", "spd": float(MEN_SPD[i % 2]), "t": 0.0, "y": 0.0, "phase": 0.0, "side": 1.0, "lt": 0.5})
	if is_instance_valid(f):
		f.state = "guided"
		f._dir = f.global_transform.basis.z * Vector3(1, 0, 1)
		f._dir = f._dir.normalized() if f._dir.length() > 0.05 else Vector3.FORWARD
		f._depth = clampf(f.global_position.y - Waves.height(f.global_position.x, f.global_position.z), -7.0, -1.0)
		f._spd = 3.0
		f._lift = 0.0
	if is_instance_valid(wreck):
		var av: Array = [world.get("character")]
		for m: Dictionary in men:
			av.append(m.n)
		(wreck as HuntWreck).avoid = av
	Game.say("Bơi về tàu! Giữ Shift bơi nhanh, cá đuổi theo người chậm nhất.")


## Đặt một người đang bơi: thân nổi sát mặt sóng, tay chân bơi thật (hoặc đứng nước). deep: còn ở sâu dưới mặt nước bao nhiêu.
static func float_human(n: Human, p: Vector3, yaw: float, moving: bool, delta: float, deep := 0.0, fast := false) -> void:
	var y := Waves.height(p.x, p.z) - (0.95 if moving else 1.42) - deep
	p.y = lerpf(n.global_position.y, y, 1.0 - exp(-7.0 * delta))
	n.global_position = p
	n.rotation = Vector3(lerp_angle(n.rotation.x, 0.0, 1.0 - exp(-5.0 * delta)), lerp_angle(n.rotation.y, yaw, 1.0 - exp(-5.0 * delta)), 0)
	if moving:
		n.play(Human.A_SWIM, 0.25, 1.35 if fast else 1.0)
	else:
		n.play(Human.A_CLIMB, 0.3, 1.0)


func _process(delta: float) -> void:
	if not running:
		return
	_t += delta
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s) or s.sinking:
		_stop()
		return
	for m: Dictionary in men.duplicate():
		if not is_instance_valid(m.n):
			men.erase(m)
			continue
		_do_man(m, s, delta)
	_do_fish(s, delta)
	var ch := world.get("character") as PlayerCharacter
	_me_done = not ch.active or ch.ship != null and ch.level != "hull" and ch.level != "mantle" or ch.level == "land"
	if _me_done and men.is_empty():
		_stop()
		Game.say(tr("Cả nhóm đã về tàu.") if lost == 0 else tr("Đã về tàu, mất %d người.") % lost)
	elif not _me_done and _t > ME_MAX and ch.alive and not bool(world.get("_dead")):
		world.call("rescue_to_ship")


func _stop() -> void:
	running = false
	for m: Dictionary in men:
		if is_instance_valid(m.n):
			(m.n as Node).queue_free()
	men = []
	_prey = null
	if is_instance_valid(fish):
		fish.leave()
	fish = null


# ---------- Thuỷ thủ ----------

func _ladder_out(s: Ship, m: Dictionary) -> Array:
	var p: Dictionary = s.prof
	var water := s.visual.to_local((m.n as Node3D).global_position + Vector3(0, 0.95, 0)).y
	var hp := PlayerCharacter._hull_point(p, float(m.lt), water, float(m.side))
	return [s.visual.to_global((hp[0] as Vector3) + (hp[1] as Vector3) * 0.85), hp]


func _do_man(m: Dictionary, s: Ship, delta: float) -> void:
	var n := m.n as Human
	var p: Dictionary = s.prof
	m.t = float(m.t) + delta
	match str(m.st):
		"swim":
			var at := n.global_position
			var l := s.visual.to_local(at)
			# Thang gần nhất ở mạn đang bơi tới.
			if absf(l.x) > s.half_beam * 0.6 or not m.has("side_set"):
				m["side_set"] = true
				m.side = 1.0 if l.x > 0.0 else -1.0
			m.lt = ShipLayout.ladder_near(p, ShipLayout.t_of(p, l.z))
			var lad := _ladder_out(s, m)
			var to: Vector3 = (lad[0] as Vector3) - at
			to.y = 0.0
			var busy := _ladder_busy(m, s)
			var d := to.length()
			if _t > MEN_MAX:
				_aboard(m, s, _deck_spot(s, m))
				return
			if d < 0.6 and not busy:
				_grab(m, s)
				return
			var moving := d > (2.0 if busy else 0.3)
			var dir := to / maxf(d, 0.01)
			# Tránh bơi chồng lên nhau.
			for q: Vector3 in _others(m):
				var o := at - q
				o.y = 0.0
				if o.length() < 1.3 and o.length() > 0.01:
					dir = (dir + o.normalized() * 0.9).normalized()
			var hunted: bool = _prey is Dictionary and is_same(_prey, m)
			var v := float(m.spd) * (1.12 if hunted else 1.0) * (0.75 + 0.25 * float(m.hp) / 100.0)
			var np := at + (dir * v * delta if moving else Vector3.ZERO)
			var pts: Array = []
			for off: Vector3 in [Vector3.ZERO, dir * 0.75, dir * -0.75]:
				pts.append(s.visual.to_local(np + Vector3(0, 0.95, 0) + off))
			var push := ShipLayout.hull_push_body(p, pts, 0.32, false, 1000.0)
			if push != Vector3.ZERO:
				var g := s.visual.global_transform.basis * push
				np += Vector3(g.x, 0, g.z)
			float_human(n, np, atan2(dir.x, dir.z), moving, delta, 0.0, v > 3.1)
		"wall":
			var top: float = ShipBuilder.deck_y(p, float(m.lt)) + float(p.bul)
			m.y = float(m.y) + 1.5 * delta
			var line := LadderLine.hull(p, float(m.lt), float(m.side))
			var sq := line.s_at_y(float(m.y))
			n.transform = n.transform.interpolate_with(line.frame(sq), 1.0 - exp(-12.0 * delta)) if float(m.t) < 0.5 else line.frame(sq)
			if n.set_ladder(line, sq, 1.5, s.visual.global_transform, delta) > 0:
				Sfx.play("ladder_step", n.global_position, -12.0)
			if float(m.y) + 1.8 >= top:
				m.st = "mantle"
				m.t = 0.0
				m["a"] = n.position
				n.rotation = Vector3(0, atan2(n.basis.z.x, n.basis.z.z), 0)
				m["b"] = _deck_spot(s, m)
				Sfx.play("climb", n.global_position, -8.0)
		"mantle":
			var k := clampf(float(m.t) / 0.65, 0.0, 1.0)
			var a: Vector3 = m.a
			var b: Vector3 = m.b
			var up := smoothstep(0.0, 0.6, k)
			var fw := smoothstep(0.35, 1.0, k)
			n.position = Vector3(lerpf(a.x, b.x, fw), lerpf(a.y, b.y + 0.05, up), lerpf(a.z, b.z, fw))
			n.set_climb("mantle", 0.0, k)
			if k >= 1.0:
				n.set_climb("", 0.0)
				_aboard(m, s, b)
		"dead":
			# Úp mặt nổi một lúc rồi chìm dần.
			var q2 := n.global_position
			var sink := maxf(0.0, float(m.t) - 3.0) * 0.35
			q2.y = lerpf(q2.y, Waves.height(q2.x, q2.z) - 0.95 - sink, 1.0 - exp(-3.0 * delta))
			n.global_position = q2
			if sink > 5.0:
				n.queue_free()
				men.erase(m)


func _others(m: Dictionary) -> Array:
	var out: Array = []
	for o: Dictionary in men:
		if not is_same(o, m) and str(o.st) == "swim" and is_instance_valid(o.n):
			out.append((o.n as Node3D).global_position)
	var ch := world.get("character") as PlayerCharacter
	if ch.active and ch.level == "swim":
		out.append(ch.global_position)
	return out


## Đang có người trên đúng thang này (thuỷ thủ kia hoặc người chơi).
func _ladder_busy(m: Dictionary, s: Ship) -> bool:
	for o: Dictionary in men:
		if not is_same(o, m) and str(o.st) in ["wall", "mantle"] and is_equal_approx(float(o.lt), float(m.lt)) and float(o.side) == float(m.side):
			return true
	var ch := world.get("character") as PlayerCharacter
	return ch.active and ch.ship == s and ch.level in ["hull", "mantle"] and absf(ch._hull_tt - float(m.lt)) < 0.01 and ch._hull_side == float(m.side)


func _grab(m: Dictionary, s: Ship) -> void:
	var n := m.n as Human
	var l := s.visual.to_local(n.global_position)
	m.st = "wall"
	m.t = 0.0
	m.y = l.y
	n.reparent(s.visual, true)
	Sfx.play("climb", n.global_position, -6.0)


func _deck_spot(s: Ship, m: Dictionary) -> Vector3:
	var p: Dictionary = s.prof
	var rng := ShipLayout.deck_range(p)
	var z := ShipLayout.z_of(p, clampf(float(m.lt), rng.x + 0.01, rng.y - 0.01))
	var hw := ShipLayout.deck_half_width(p, z)
	return ShipLayout.move_on_deck(p, s.obstacles, Vector3(float(m.side) * maxf(hw - 0.45, 0.0), 0.0, z), Vector2.ZERO)


## Đã lên boong: thành thuỷ thủ thật của tàu, tự đi về trạm.
func _aboard(m: Dictionary, s: Ship, at: Vector3) -> void:
	(m.n as Node).queue_free()
	men.erase(m)
	if int(m.id) >= 0:
		world.call("on_crew_hired", at)


func _bite_man(m: Dictionary) -> void:
	m.hp = float(m.hp) - BITE_MAN
	var n := m.n as Human
	_blood_at(n.global_position)
	if float(m.hp) > 0.0:
		return
	m.st = "dead"
	m.t = 0.0
	n.anim.speed_scale = 0.0
	n.set_process(false)
	lost += 1
	world.call("hunt_crew_lost", int(m.id))
	m.id = -1


# ---------- Cá đuổi ----------

func _blood_at(p: Vector3) -> void:
	bites += 1
	var w := Vector3(p.x, Waves.height(p.x, p.z), p.z)
	FX.splash(world, w, 0.6)
	FX.blood(world, w + Vector3(0, 0.15, 0), Vector3.UP)
	Sfx.play("splash", w, 3.0)
	var b := SeaPatch.create(SeaPatch.BLOOD, Vector2.ONE * 0.7, Color(0.33, 0.014, 0.012, 0.72))
	b.ttl = 9.0
	b.grow = 0.3
	b.size_max = 1.8
	world.add_child(b)
	b.put(w)


func _swimmers() -> Array:
	var out: Array = []
	for m: Dictionary in men:
		if str(m.st) == "swim" and is_instance_valid(m.n):
			out.append({"who": m, "at": (m.n as Node3D).global_position})
	var ch := world.get("character") as PlayerCharacter
	if ch.active and ch.alive and ch.level == "swim":
		out.append({"who": "me", "at": ch.global_position})
	return out


func _do_fish(s: Ship, delta: float) -> void:
	if not is_instance_valid(fish):
		return
	_ft += delta
	var sw := _swimmers()
	if sw.is_empty():
		_prey = null
		fish.guide_to = fish.global_position + fish._dir * 30.0
		fish.guide_depth = -4.0
		fish.guide_speed = 3.0
		return
	var mid := Vector3.ZERO
	var far: Dictionary = {}
	var fd := -1.0
	for e: Dictionary in sw:
		mid += (e.at as Vector3) / sw.size()
		var d := Vector2((e.at as Vector3).x - s.global_position.x, (e.at as Vector3).z - s.global_position.z).length()
		if d > fd:
			fd = d
			far = e
	match _fs:
		"circle":
			# Lượn quanh cả nhóm, dưới tầm chân người.
			var r := 10.0 + fish.length * 0.4
			var o := fish.global_position - mid
			o.y = 0.0
			var n := o.normalized() if o.length() > 0.1 else Vector3.RIGHT
			fish.guide_to = mid + n.rotated(Vector3.UP, 0.6) * r
			fish.guide_depth = -1.7 - fish.body_radius()
			fish.guide_speed = 4.6
			if _ft > (3.2 if bites == 0 else 2.4):
				_fs = "chase"
				_ft = 0.0
				_prey = far.who
				Sfx.play("fish_alert", fish.global_position, 2.0)
		"chase":
			var at := Vector3.INF
			for e2: Dictionary in sw:
				if is_same(e2.who, _prey) or (e2.who is String and _prey is String):
					at = e2.at
			if at == Vector3.INF or _ft > CHASE_FOR:
				_away()
				return
			fish.guide_to = at
			# Con mồi lặn thì lặn theo.
			fish.guide_depth = minf(-0.55 - fish.body_radius() * 0.6, at.y + 0.9 - Waves.height(at.x, at.z))
			fish.guide_speed = CHASE_SPD
			var nose := fish.nose()
			if Vector2(nose.x - at.x, nose.z - at.z).length() < 1.35 and absf(nose.y - at.y - 0.9) < 1.2 + fish.body_radius() * 0.7:
				if _prey is String:
					_blood_at(at)
					(world.get("character") as PlayerCharacter).hurt(BITE_ME, fish, "fish")
				else:
					_bite_man(_prey as Dictionary)
				_away()
		"away":
			if _ft > 3.6:
				_fs = "circle"
				_ft = 0.0


## Cắn xong hoặc đuổi hụt: lặn vụt xuống dưới, lượn ra xa.
func _away() -> void:
	_fs = "away"
	_ft = 0.0
	_prey = null
	fish._spd = minf(fish._spd, 2.2)
	fish.guide_to = fish.global_position + (fish._dir.rotated(Vector3.UP, 1.3 * (1.0 if randf() < 0.5 else -1.0))) * 24.0
	fish.guide_depth = -6.0
	fish.guide_speed = 5.0
