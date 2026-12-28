class_name BoardBattle
extends RefCounted
## Trận đổ bộ giữa tàu mình và tàu địch đang áp mạn: quân hai bên sang tàu nhau theo đợt, mỗi bên để người
## ở lại giữ tàu, tàu địch còn viện binh dưới hầm trồi lên. world.gd tạo lúc áp mạn và gọi update() mỗi khung.

const WAVES := [3.0, 35.0, 70.0, 105.0]    # giây (tính từ lúc áp mạn) tung từng đợt, muộn nhất
const EARLY_GAP := 10.0                    # đợt trước chết sạch / hết đụng nhau thì đợt sau lên sớm, cách ít nhất chừng này
const TOUGH := 2.2                         # lính hai bên trong trận đổ bộ trâu hơn: hệ số máu
const FOE_BITE := 1.8                       # đòn địch nặng hơn: lính trâu cả hai bên mà quân mình không mất ai thì quá dễ
const OUTNUMBER := 2.0                     # quân mình gấp chừng này số địch còn lại (gồm viện binh) là áp đảo
const PANIC_FROM := 0.4                   # ... và địch đã mất ít nhất phần này thì bắt đầu mất tinh thần
const PANIC_RATE := 4.0                   # nhuệ khí địch tụt mỗi giây khi bị áp đảo
const RESERVE_K := 0.5                     # viện binh địch = quân số lúc áp mạn x hệ số, kẹp trong [MIN, MAX]
const RESERVE_MIN := 4
const RESERVE_MAX := 24
const ORDER_USEC := 1500.0                 # mỗi khung ra lệnh cho đợt vừa tung chừng này micro giây
const RAIL_SHOOTERS := 2                   # mỗi bên nhiều nhất chừng này người giữ lan can bắn súng

var world: Node
var mine: Ship
var foe: Ship
var side := 1.0                # tàu địch nằm mạn nào của tàu mình
var raid := false              # địch quăng móc sang: chúng đổ quân trước, quân mình giữ tàu rồi mới phản công
var foes: Array = []           # mọi lính địch của trận này (không kể xạ thủ trên chòi)
var total := 0                 # tổng quân địch, gồm viện binh chưa lên
var invaded := 0               # số địch đã đặt chân sang tàu mình
var t := 0.0
var wave := 0                  # số đợt đã tung
var _theirs: Array = []        # mỗi đợt: {cross: [Fighter], hold: [Fighter], spawn: int}
var _ours: Array = []
var _last := 0.0
var _think := 0.0
var _quiet := 0.0
var _recruits := CrewPrep.new()      # viện binh dưới hầm, dựng dần từ lúc áp mạn
var _used := 0
var _todo: Array = []                # lệnh của đợt vừa tung, mỗi khung ra vài lệnh (ra hết một khung thì game khựng): [việc, ...]
var _due := 0                        # viện binh đã tới lượt mà chưa kịp lên


## Boong tàu b cao hơn boong tàu a bao nhiêu mét (đo giữa thân).
static func rise(a: Ship, b: Ship) -> float:
	return ShipBuilder.deck_y(b.prof, 0.5) - ShipBuilder.deck_y(a.prof, 0.5)


func setup(w: Node, enemy: Ship, at_side: float, by_foe := false) -> void:
	raid = by_foe
	world = w
	mine = w.get("player_ship")
	foe = enemy
	side = at_side
	for i in WAVES.size():
		_theirs.append({"cross": [], "hold": [], "spawn": 0})
		_ours.append({"cross": [], "hold": [], "spawn": 0})
	_plan_theirs()
	_plan_ours()
	for i in total - foes.size():
		_recruits.add(Crew.outfit(foe.faction, randi() & 0xffff, foe.nation), randf() < 0.3)
	for f_v in foes:
		_toughen(f_v)
		(f_v as Fighter).damage *= FOE_BITE
	for f_v in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).team == "crew" and (f_v as Fighter).ship == mine:
			_toughen(f_v)


func _toughen(f: Fighter) -> void:
	f.max_hp *= TOUGH
	f.hp *= TOUGH


func _plan_theirs() -> void:
	var up: Array = []
	var below: Array = []
	for c_v in foe.crew:
		if not is_instance_valid(c_v) or not (c_v as Fighter).alive:
			continue
		var c: Fighter = c_v
		if str(c.station.get("kind", "")) == "top":
			continue
		foes.append(c)
		(below if ShipLayout.deck_of(foe.prof, c.position) > 0 else up).append(c)
	var shooters := mini(RAIL_SHOOTERS, up.size() / 4)
	for i in up.size():
		var f: Fighter = up[i]
		f.alert(world.get("character"), false)
		if i < shooters:
			f.muster = true
			f.take_rail(world.call("_rail_spot", foe, -side, i + 1), -side * PI * 0.5)
		elif raid:
			_theirs[i % 2].cross.append(f)
		elif i % 3 == 0:
			_theirs[0].cross.append(f)
		elif i % 3 == 2:
			_theirs[1].cross.append(f)
	for i in below.size():
		var key := "cross" if i % 2 == 0 else "hold"
		_theirs[1 + (i / 2) % 2][key].append(below[i])
	var extra := clampi(roundi(foes.size() * RESERVE_K), RESERVE_MIN, RESERVE_MAX)
	_theirs[2].spawn = extra - extra / 2
	_theirs[3].spawn = extra / 2
	total = foes.size() + extra


func _plan_ours() -> void:
	var up := 0
	var down := 0
	var rail := 0
	for c_v in mine.crew:
		if not is_instance_valid(c_v) or not (c_v as Fighter).alive:
			continue
		var c: Fighter = c_v
		# Người giữ lái, người trên chòi ở lại tàu mình.
		if str(c.station.get("kind", "")) in ["helm", "top", "sick"]:
			continue
		if ShipLayout.deck_of(mine.prof, c.position) > 0:
			_ours[(2 if raid else 1) + down % 2].cross.append(c)
			if raid:
				c.muster_to(_hold_spot(mine, side))   # lên boong chờ đánh
			down += 1
		elif rail < RAIL_SHOOTERS:
			# Giữ lan can bắn yểm trợ, không sang trừ lúc hai bên hết đụng nhau.
			rail += 1
			c.take_rail(world.call("_rail_spot", mine, side, rail + 2), side * PI * 0.5)
		elif raid:
			_ours[2 + up % 2].cross.append(c)
			c.muster_to(_hold_spot(mine, side))
			up += 1
		else:
			_ours[up % 3].cross.append(c)
			up += 1


## Số viện binh địch chưa lên.
func pending() -> int:
	var n := _due
	for i in range(wave, _theirs.size()):
		n += int(_theirs[i].spawn)
	return n


## Quân mình còn đứng được (hai boong, kể cả người chơi nếu đang trong cuộc).
func ours_alive() -> int:
	var n := 0
	for f_v in world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter and (f_v as Fighter).alive and (f_v as Fighter).team == "crew" \
				and (f_v as Fighter).ship in [mine, foe] and not (f_v as Fighter).is_sick():
			n += 1
	var ch: Node = world.get("character")
	if bool(ch.get("active")) and bool(ch.get("alive")):
		n += 1
	return n


## Xin hàng được chưa (nhuệ khí xét riêng ở world._check_boarding). alive: địch đã lên boong còn sống.
## Không tính giờ, không chờ đủ đợt: còn ít hoặc bị áp đảo là được, viện binh dưới hầm tính vào số còn lại.
func can_surrender(alive: int) -> bool:
	var left := alive + pending()
	var ours := ours_alive()
	return left <= ours and (left <= maxi(2, ceili(total * 0.25)) or ours >= left * OUTNUMBER)


## Kiểm thử: tung hết các đợt ngay.
func release_all() -> void:
	while wave < WAVES.size():
		_release()
	_work(INF)


func update(delta: float) -> void:
	t += delta
	_work(ORDER_USEC)
	_recruits.step()
	_think -= delta
	if _think > 0.0:
		return
	_think = 0.5
	invaded = maxi(invaded, _count_on(foes, mine))
	_panic(0.5)
	_quiet = 0.0 if _contact() else _quiet + 0.5
	if wave < WAVES.size():
		if t >= float(WAVES[wave]) or (wave > 0 and t - _last >= EARLY_GAP and (_spent() or _quiet >= 6.0)):
			_quiet = 0.0
			_release()
		return
	# Hết đợt mà hai bên mỗi đằng một tàu, không ai chạm ai: bên đông hơn tràn sang nốt.
	if _quiet >= 6.0:
		_quiet = 0.0
		var a := _alive_on(foes, foe)
		var b := _alive_on(mine.crew, mine)
		if a.is_empty() and not _alive_on(foes, mine).is_empty():
			# Hai bên đổi tàu cho nhau: quân mình bên tàu địch quay về đánh nốt.
			for c_v in _alive_on(mine.crew, foe):
				_send(c_v, mine, side)
		elif a.size() >= b.size():
			for i in a.size():
				_send(a[i], mine, side)
		else:
			for i in b.size():
				_send(b[i], foe, -side)


## Bị áp đảo thì nhuệ khí địch tụt nhanh, không đợi phải chết thêm người.
func _panic(dt: float) -> void:
	var left := pending()
	for f_v in foes:
		if is_instance_valid(f_v) and (f_v as Fighter).alive:
			left += 1
	if total - left >= total * PANIC_FROM and ours_alive() >= left * OUTNUMBER:
		foe.morale = maxf(0.0, foe.morale - PANIC_RATE * dt)


func _release() -> void:
	var w := wave
	wave += 1
	_last = t
	var th: Dictionary = _theirs[w]
	var spots := _below_spots()
	for f_v in th.cross:
		_todo.append(["send", f_v, mine, side])
	for f_v in th.hold:
		_todo.append(["hold", f_v])
	for f_v in _ours[w].cross:
		_todo.append(["send", f_v, foe, -side])
	_due += int(th.spawn)
	for i in int(th.spawn):
		_todo.append(["spawn", spots[(i + w * 5) % spots.size()], th, i % 2 == 0])
	if w >= 2 and int(th.spawn) > 0:
		Game.say(Loc.t("Viện binh địch từ dưới hầm trồi lên!"))
		Sfx.shout("boarding")


## Ra lệnh cho đợt vừa tung, tới hết phần thời gian của khung này.
func _work(usec: float) -> void:
	var t0 := Time.get_ticks_usec()
	while not _todo.is_empty():
		var job: Array = _todo.pop_front()
		match str(job[0]):
			"send":
				_send(job[1], job[2], job[3])
			"hold":
				_hold(job[1])
			"spawn":
				var f := _spawn(job[1])
				_due -= 1
				(job[2][("cross" if job[3] else "hold")] as Array).append(f)
				if job[3]:
					_send(f, mine, side)
				else:
					_hold(f)
		if Time.get_ticks_usec() - t0 > usec:
			return


func _hold(f_v: Variant) -> void:
	if is_instance_valid(f_v) and (f_v as Fighter).alive:
		(f_v as Fighter).muster_to(_hold_spot(foe, -side))


## Cho một người sang tàu to_ship (to_side: mạn của tàu đang đứng quay về phía tàu kia).
func _send(f_v: Variant, to_ship: Ship, to_side: float) -> void:
	if not is_instance_valid(f_v):
		return
	var f: Fighter = f_v
	if not f.alive or f.ship == to_ship or f.crossing() or f.state == "surrender":
		return
	var from: Ship = f.ship
	var rng := ShipLayout.deck_range(from.prof)
	# Rải dọc khúc giữa hai thân đang kề nhau.
	var z := clampf(f.position.z + randf_range(-3.0, 3.0), ShipLayout.z_of(from.prof, maxf(0.28, rng.x + 0.05)), ShipLayout.z_of(from.prof, minf(0.68, rng.y - 0.05)))
	var half := minf(from.half_len, to_ship.half_len) * 0.55
	z = clampf(z, -half, half)
	# Boong bên kia cao hơn thì chỉ trèo được theo thang mạn: ra lan can ngang chỗ thang của tàu kia.
	if rise(from, to_ship) > Fighter.CLIMB_DH:
		var lt := ShipLayout.ladder_near(to_ship.prof, ShipLayout.t_of(to_ship.prof, to_ship.visual.to_local(from.visual.to_global(Vector3(0, 0, z))).z))
		var at := to_ship.visual.to_global(Vector3(-to_side * ShipLayout.deck_half_width(to_ship.prof, ShipLayout.z_of(to_ship.prof, lt)), float(to_ship.prof.F), ShipLayout.z_of(to_ship.prof, lt)))
		z = from.visual.to_local(at).z + randf_range(-1.6, 1.6)
		z = clampf(z, ShipLayout.z_of(from.prof, rng.x + 0.05), ShipLayout.z_of(from.prof, rng.y - 0.05))
	var x := to_side * (ShipLayout.deck_half_width(from.prof, z) - 0.4)
	var rail := ShipLayout.rail_near(from.prof, from.obstacles, Vector3(x, ShipLayout.floor_y(from.prof, x, z), z))
	f.order_cross(to_ship, rail, world.call("_land_spot", to_ship, -to_side, z))


## Chỗ đứng giữ tàu (phía mạn đang áp nhưng lùi vào trong).
func _hold_spot(s: Ship, face: float) -> Vector3:
	var z := ShipLayout.z_of(s.prof, randf_range(0.3, 0.66))
	var x := face * ShipLayout.deck_half_width(s.prof, z) * randf_range(0.0, 0.5)
	return ShipLayout.move_on_deck(s.prof, s.obstacles, Vector3(x, 0, z), Vector2.ZERO)


## Chỗ viện binh đứng chờ dưới hầm (lấy chỗ của người dự bị).
func _below_spots() -> Array:
	var out: Array = []
	for st: Dictionary in foe.get_meta("stations", []):
		if str(st.kind) == "reserve" and int(st.level) > 0:
			out.append(st.pos)
	if out.is_empty():
		out.append(_hold_spot(foe, side))
	return out


func _spawn(at: Vector3) -> Fighter:
	var pirate := foe.faction == "pirate"
	var row: Dictionary = _recruits.rows[_used]
	var f := Fighter.spawn(world, foe.visual, at, "enemy", row.outfit, foe, null, _recruits.take(_used))
	_used += 1
	f.display_name = Loc.t("Hải tặc") if pirate else (Loc.t("Lính tuần tra") if foe.faction == "navy" else Loc.t("Thuỷ thủ tàu buôn"))
	f.hp = 85.0 if pirate else 55.0
	f.max_hp = f.hp
	_toughen(f)
	f.damage = (14.0 if pirate else 9.0) * FOE_BITE
	f.has_pistol = row.pistol
	f.loot = 0
	f.job = "boarder"
	f.muster = true
	f.set_meta("home", foe)
	foe.crew.append(f)
	foes.append(f)
	return f


func _alive_on(list: Array, s: Ship) -> Array:
	var out: Array = []
	for f_v in list:
		if not is_instance_valid(f_v):
			continue
		var f: Fighter = f_v
		if f.alive and f.ship == s and f.state != "surrender" and str(f.station.get("kind", "")) not in ["top", "helm", "sick"]:
			out.append(f)
	return out


func _count_on(list: Array, s: Ship) -> int:
	var n := 0
	for f_v in list:
		if is_instance_valid(f_v) and (f_v as Fighter).ship == s:
			n += 1
	return n


## Quân xung phong của các đợt đã tung không còn ai.
func _spent() -> bool:
	for i in wave:
		for f_v in _theirs[i].cross:
			if is_instance_valid(f_v) and (f_v as Fighter).alive:
				return false
	return true


## Có ai đang sang tàu / đang từ hầm lên, hay hai phe đang cùng ở một chỗ đánh được nhau (người dưới hầm thì không).
func _contact() -> bool:
	var at := {}
	for f_v in foes:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).state != "surrender":
			if _moving(f_v):
				return true
			at[(f_v as Fighter).space_key()] = true
	for c_v in mine.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive:
			if _moving(c_v):
				return true
			if at.has((c_v as Fighter).space_key()) and str((c_v as Fighter).station.get("kind", "")) not in ["top", "helm", "sick"]:
				return true
	var ch: Node = world.get("character")
	return bool(ch.get("alive")) and ch.get("ship") in [mine, foe] and str(ch.get("level")) == "deck" and at.has((ch.get("ship") as Ship).get_instance_id())


func _moving(f: Fighter) -> bool:
	return f.crossing() or f.muster and not f.route.is_empty()
