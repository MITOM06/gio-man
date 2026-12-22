extends "res://scripts/enemy_ai.gd"
## AI trùm: lao húc / rải thùng và nã cối / giữ cự ly bắn tỉa. Vẫn né đất như tàu thường.

var style := "ram"
var _special_t := 4.0


func _physics_process(delta: float) -> void:
	if ship.sinking or ship.boarded:
		return
	var player: Ship = world.get("player_ship")
	if not is_instance_valid(player) or player.sinking or not bool(world.call("player_ship_engaged")):
		ship.sail_level = 1
		return
	var p := ship.global_position
	var fwd := ship.forward()
	var to := player.global_position - p
	to.y = 0.0
	var dist := to.length()
	# Né đất trước đã.
	var look := maxf(1.0, ship.heft)
	if float(world.call("terrain_height", p + fwd * 90.0 * look)) > -6.0:
		var l: float = world.call("terrain_height", p + fwd.rotated(Vector3.UP, 0.8) * 130.0)
		var r: float = world.call("terrain_height", p + fwd.rotated(Vector3.UP, -0.8) * 130.0)
		ship.rudder = -1.0 if l < r else 1.0
		ship.sail_level = 1
		return
	var dir := to / maxf(dist, 1.0)
	var side := dir.rotated(Vector3.UP, PI * 0.5)
	if fwd.dot(side) < 0.0:
		side = -side
	_special_t -= delta
	match style:
		"ram":
			# Xa thì lao tới; vừa húc xong thì vòng ra lấy đà.
			if dist < 60.0 and _special_t <= 0.0:
				_special_t = 9.0
			if _special_t > 3.0 and dist < 220.0:
				_steer_to((-dir + side).normalized())
			else:
				_steer_to(dir)
			ship.sail_level = 2
		"bomb":
			# Đánh trong tầm pháo (150–240 m); xa thì nã cối, gần quá thì rải thùng rồi tách ra.
			if dist > 240.0:
				_steer_to(dir)
				ship.sail_level = 2
			elif dist < 150.0:
				_steer_to((side - dir * 0.5).normalized())
				ship.sail_level = 2
			else:
				_steer_to(side)
				ship.sail_level = 1
			if dist < 420.0 and _special_t <= 0.0:
				_special_t = 6.0
				if dist < 170.0:
					var b := FireBarrel.new()
					b.owner_ship = ship
					world.add_child(b)
					b.global_position = p - fwd * (ship.half_len + 3.5)
				else:
					ship.mortar_reload = 0.0
					ship.fire_mortar(player.global_position + player.velocity * 4.0, 2)
		"ghost":
			# Giữ ở rìa tầm pháo (190–250 m): bắn trúng hơn mình nhưng vẫn ăn đạn được.
			if dist < 180.0:
				_steer_to((-dir + side * 0.8).normalized())
			elif dist > 255.0:
				_steer_to(dir)
			else:
				_steer_to(side)
			ship.sail_level = 2
	_try_fire(player, dist)


## Trùm bắn trúng hơn tàu thường.
func _try_fire(player: Ship, dist: float) -> void:
	if dist > (280.0 if style == "ghost" else 260.0):
		return
	var p := ship.global_position
	var lead := player.global_position + player.velocity * (dist / Game.BALL_SPEED)
	var to := lead - p
	to.y = 0.0
	var d := to.normalized().dot(ship.right())
	if absf(d) < 0.90:
		return
	var side := 1 if d > 0.0 else 0
	if ship.can_fire(side):
		ship.fire(side, lead, 1.0 if style == "ghost" else 1.8)
