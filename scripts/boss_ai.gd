extends "res://scripts/enemy_ai.gd"
## AI trùm: ba lối đánh, cú nguy hiểm nào cũng có dấu hiệu báo trước (chuông / còi, ánh lửa trên tàu) để người chơi kịp né:
##  ram (Bạch Cốt): lượn quanh nã mạn, rồi gióng chuông, căng hết buồm lao húc. Đang lao thì khó bẻ lái: cắt ngang mũi nó là hụt,
##    hụt rồi thì nó phơi đuôi lấy lại đà một lúc.
##  bomb (Hỏa Long Đỏ): giữ tầm vừa, nã cối vào chỗ mình SẼ tới nếu cứ đi thẳng (đạn bay bảy tám giây: đổi hướng là trượt),
##    bị bám đuôi thì rải thùng thuốc nổ.
##  ghost (Sương Ma): giữ rìa tầm pháo, đèn xanh sáng dọc mạn rồi mới nã một loạt rất trúng: thấy đèn thì nấp. Áp sát được thì
##    nó lùi một lúc rồi phải quay ra đấu mạn.
## Lái tránh cạn, tránh tàu khác, thoát mắc cạn: như tàu thường (ShipPilot).

var style := "ram"
var phase := "vong"              # ram: vong | lay_da | lao | hut
var _phase_t := 0.0
var _special_t := 6.0
var _warn_t := 0.0
var _said := {}
var _side := 0                   # mạn đang ngắm (ghost)
var _aim_t := -1.0
var _gun_t := 0.0                # nghỉ giữa hai loạt
var _near_d := 1e9
var _press := 0.0                # ghost: bị áp sát bao lâu rồi

const CHARGE_WAIT := 15.0        # giây giữa hai lần lao
const CHARGE_NEAR := 110.0
const CHARGE_FAR := 330.0
const CHARGE_PACE := 1.1         # căng thêm buồm phụ lúc lao
const CHARGE_TURN := 0.4         # đang lao thì chỉ bẻ được chừng này sức lái
const MORTAR_WAIT := 9.0
const KEG_WAIT := 7.0
const GHOST_AIM := 1.5
const GHOST_WAIT := 8.5


func _physics_process(delta: float) -> void:
	_dt = delta
	ship.pace = 1.0
	_warn_t -= delta
	if _warn_t <= 0.0 and ship.has_meta("canh_bao"):
		ship.remove_meta("canh_bao")
	if ship.sinking or ship.boarded:
		return
	var foe: Ship = world.get("player_ship")
	var p := ship.global_position
	if not is_instance_valid(foe) or foe.sinking or not bool(world.call("player_ship_engaged")):
		target = null
		phase = "vong"
		var to_w := waypoint - p
		to_w.y = 0.0
		if to_w.length() < 130.0:
			_pick_waypoint()
		_go(to_w.normalized(), 1)
		return
	target = foe
	var to := foe.global_position - p
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 1.0)
	_special_t -= delta
	_phase_t -= delta
	_gun_t -= delta
	match style:
		"ram": _ram(foe, dir, dist)
		"bomb": _bomb(foe, dir, dist)
		"ghost": _ghost(foe, dir, dist)


## Báo trước một cú nguy hiểm: ghi vào meta (robot thử đọc), kèm tiếng và ánh lửa trên tàu; lần đầu có lời nhắc.
func _signal(kind: String, sec: float, sound: String, text: String, tint: Color, spots: Array) -> void:
	ship.set_meta("canh_bao", kind)
	_warn_t = sec
	Sfx.play(sound, ship.global_position, 6.0)
	for at: Vector3 in spots:
		FX._flare(ship.get_parent(), ship.visual.global_transform * at, 2.4, sec, tint)
	if int(_said.get(kind, 0)) < 2:
		_said[kind] = int(_said.get(kind, 0)) + 1
		Game.say(text)


func _deck(t: float, up := 3.0) -> Vector3:
	return Vector3(0.0, ShipBuilder.deck_y(ship.prof, t) + up, ShipLayout.z_of(ship.prof, t))


# ---------- Bạch Cốt ----------

## Điểm đón đầu: chạy với tốc độ này thì gặp nó ở đâu.
func _meet(foe: Ship) -> Vector3:
	var v := maxf(ship.speed, ship.max_speed() * 0.8)
	var at := foe.global_position
	for k in 3:
		at = foe.global_position + foe.velocity * minf(ship.global_position.distance_to(at) / v, 12.0)
	var d := at - ship.global_position
	d.y = 0.0
	return d.normalized()


func _ram(foe: Ship, dir: Vector3, dist: float) -> void:
	var name_ := ship.display_name.get_slice("·", 1).strip_edges()
	match phase:
		"lay_da":
			_go(_meet(foe), 2, foe)
			if _phase_t <= 0.0:
				phase = "lao"
				_phase_t = 16.0
				_near_d = dist
		"lao":
			ship.set_meta("canh_bao", "huc")
			_warn_t = 0.3
			_go(_meet(foe), 2, foe)
			ship.pace = CHARGE_PACE
			ship.rudder = clampf(ship.rudder, -CHARGE_TURN, CHARGE_TURN)
			_near_d = minf(_near_d, dist)
			# Đã húc trúng, đã lướt qua, hoặc đuổi mãi không tới.
			if ship._ram_cd > 0.0 or (dist > _near_d + 25.0 and ship.forward().dot(dir) < 0.5) or _phase_t <= 0.0:
				phase = "hut"
				_phase_t = 8.0
				_special_t = CHARGE_WAIT
		"hut":
			# Còn đà: chạy thẳng ra, buồm nhùng, chưa kịp xếp lại pháo thủ.
			_go(ship.forward() if dist > 60.0 else (ship.forward() - dir).normalized(), 1)
			if _phase_t <= 0.0:
				phase = "vong"
		_:
			_fight(dir, dist)
			_guns(foe, dist, 2.0)
			var meet := _meet(foe)
			if _special_t <= 0.0 and dist > CHARGE_NEAR and dist < CHARGE_FAR:
				_go(meet, 2, foe)
				if ship.forward().dot(meet) > 0.8:
					phase = "lay_da"
					_phase_t = 2.4
					_signal("huc", 2.4, "combat_bell", tr("%s gióng chuông, chĩa mũi sắt lao vào bạn! Bẻ lái cắt ngang mũi nó.") % name_,
						Color(1.0, 0.45, 0.2), [_deck(0.06), _deck(0.1, 6.0)])


# ---------- Hỏa Long Đỏ ----------

func _bomb(foe: Ship, dir: Vector3, dist: float) -> void:
	if dist < 130.0 and ship.forward().dot(dir) < 0.3:
		_go((ship.forward() - dir * 0.6).normalized(), 2)      # bị áp sát: tách ra, vừa đi vừa rải thùng
	else:
		_fight(dir, dist - 45.0)                              # đấu mạn ở xa hơn tàu thường
	_guns(foe, dist, 2.0)
	# Rải thùng khi mình đang ở phía sau đuôi nó.
	if _phase_t <= 0.0 and dist < 210.0 and ship.forward().dot(dir) < -0.35 and ship.speed > 4.0:
		_phase_t = KEG_WAIT
		var b := FireBarrel.new()
		b.owner_ship = ship
		world.add_child(b)
		b.global_position = ship.global_position - ship.forward() * (ship.half_len + 3.5)
		Sfx.play("splash_small", b.global_position, 2.0)
		if int(_said.get("thung", 0)) == 0:
			_said["thung"] = 1
			Game.say(tr("Nó thả thùng thuốc nổ sau đuôi: đừng chạy theo vệt nước, hoặc bắn nổ từ xa."))
	# Pháo cối: ngòi lửa loé trên boong một nhịp rồi mới nổ.
	if _aim_t >= 0.0:
		_aim_t -= _dt
		if _aim_t < 0.0:
			ship.mortar_reload = 0.0
			ship.fire_mortar(foe.global_position + foe.velocity * mortar_flight(dist), 2)
			_special_t = MORTAR_WAIT
	elif _special_t <= 0.0 and dist > 90.0 and dist < 420.0:
		_aim_t = 1.2
		_signal("coi", 1.2, "whistle", tr("Nó châm ngòi pháo cối! Đạn rơi vào chỗ bạn sắp tới: đổi hướng ngay."),
			Color(1.0, 0.6, 0.15), [_deck(0.5, 1.5)])


## Đạn cối bay bao lâu tới chỗ cách d mét (cùng góc bắn trong Ship.fire_mortar).
static func mortar_flight(d: float) -> float:
	var th := deg_to_rad(55.0)
	return 2.0 * sqrt(Game.BALL_GRAV * clampf(d, 60.0, 520.0) / sin(2.0 * th)) * sin(th) / Game.BALL_GRAV


# ---------- Sương Ma ----------

func _ghost(foe: Ship, dir: Vector3, dist: float) -> void:
	_press = _press + _dt if dist < 135.0 else maxf(0.0, _press - _dt * 0.5)
	if dist < 135.0 and _press < 14.0:
		_go((ship.forward() * 0.6 - dir).normalized(), 2)      # lùi vào sương
	elif _press >= 14.0:
		_fight(dir, maxf(dist, HOLD_R))                        # cắt không đứt: quay ra đấu mạn
		if _press > 34.0:
			_press = 0.0
	else:
		_fight(dir, dist - 65.0)
	if _aim_t >= 0.0:
		_aim_t -= _dt
		if _aim_t < 0.0:
			_gun_t = GHOST_WAIT
			if _bears(foe, dist) == _side and dist < 285.0:
				ship.fire(_side, foe.global_position + foe.velocity * (dist / Game.BALL_SPEED), 1.0)
	elif _gun_t <= 0.0 and dist < 270.0:
		var s := _bears(foe, dist)
		if s >= 0 and ship.can_fire(s):
			_side = s
			_aim_t = GHOST_AIM
			var spots: Array = []
			var ms: Array = ship._muzzles(s)
			for i in range(0, ms.size(), 3):
				spots.append((ms[i] as Vector3) + Vector3(0, 0.6, 0))
			_signal("loat", GHOST_AIM + 1.0, "church_bell", tr("Đèn xanh sáng dọc mạn nó: sắp nã! Giữ Space cho anh em nấp."),
				Color(0.45, 1.0, 0.7), spots)


## Bắn mạn thường của trùm.
func _guns(foe: Ship, dist: float, err: float) -> void:
	if dist > 260.0:
		return
	var s := _bears(foe, dist)
	if s >= 0 and ship.can_fire(s):
		ship.fire(s, foe.global_position + foe.velocity * (dist / Game.BALL_SPEED), err)
