extends RefCounted
## AR4: robot lái tàu mình như người chơi biết chơi, để đo cân bằng trận biển. Bấm phím thật (move_left / move_right / jump),
## buồm qua sail_target nên thuỷ thủ kéo mất thời gian như lúc chơi. Mỗi THINK giây (tầm phản xạ của người) nó tính thử
## vài chục cách bẻ lái trong AHEAD giây tới, đếm số loạt mình bắn được và loạt địch bắn được, chỗ sắp bị đâm, chỗ cạn,
## thùng thuốc nổ, đạn cối đang rơi; chọn cách lợi nhất: cắt mặt, xoay mạn, tránh mũi địch đều ra từ đó.

const THINK := 0.4
## GM_ROBOT=thuong: người chơi bình thường: phản xạ 1 giây, không biết nấp (giữ Space). Mặc định là người chơi khéo, thấy dấu hiệu nào cũng né đúng.
static var plain := OS.get_environment("GM_ROBOT") == "thuong"
const DT := 0.75
const STEPS := 18
const HELD: Array = [[0.0, 0.0], [1.0, 3.0], [1.0, 6.0], [1.0, 13.0], [0.5, 8.0], [-1.0, 3.0], [-1.0, 6.0], [-1.0, 13.0], [-0.5, 8.0]]

var w: Node
var me: Ship
var foe: Ship
var care := 0.45                # coi trọng việc né loạt đạn địch tới đâu (so với việc mình bắn được)
var shots := 0
var braced := 0.0               # tổng giây đã nấp
var plan: Array = [0.0, 0.0]
var sail := 2
var _t := 0.0
var _brace := 0.0
var _foe_fired := -9.0          # lúc địch vừa bắn
var _was := 0
var _clock := 0.0


func _init(world: Node, mine: Ship, target: Ship) -> void:
	w = world
	me = mine
	foe = target


static func release() -> void:
	for a: String in ["move_left", "move_right", "jump"]:
		Input.action_release(a)


func step(dt: float) -> void:
	_clock += dt
	_t -= dt
	plan[1] = float(plan[1]) - dt
	if _t <= 0.0:
		_t = 1.0 if plain else THINK
		_think()
	var r := clampf(float(plan[0]), -1.0, 1.0) if float(plan[1]) > 0.0 else 0.0
	Input.action_release("move_left")
	Input.action_release("move_right")
	if absf(r) > 0.05:
		Input.action_press("move_right" if r > 0.0 else "move_left", absf(r))
	if me.sail_target != sail:
		me.sail_target = sail
	_shoot()
	_duck(dt)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Xác suất trúng ước chừng theo khoảng cách.
static func _odds(d: float) -> float:
	return clampf(1.2 - d / 240.0, 0.1, 1.0) if d < 250.0 else 0.0


## Bao lâu nữa thì mạn side bắn được một loạt đáng kể.
func _wait_for(s: Ship, side: int) -> float:
	var r := s.guns_ready(side)
	if r.y == 0:
		return 99.0
	if r.x >= r.y * 0.6:
		return 0.0
	var p := 0.0
	for i in s.gun_prog.size():
		p += float(s.gun_prog[i])
	p /= maxf(1.0, s.gun_prog.size())
	var full := s.reload_time * 1.15 / maxf(s.work_rate, 0.3)
	return full * (1.0 - p) if int(s.gun_side[0]) == side else full * (2.0 - p)


func _think() -> void:
	var fv := foe.speed
	var fyaw := foe.rotation.y
	var fyr := foe.yaw_rate
	# Đường đi của địch: giữ nguyên tay lái, đà quay nhạt dần.
	var fp: Array = []
	var fd: Array = []
	var q := _flat(foe.global_position)
	for i in STEPS:
		fyaw += fyr * DT
		fyr *= 0.88
		var f := Vector2(-sin(fyaw), -cos(fyaw))
		q += f * fv * DT
		fp.append(q)
		fd.append(f)
	var guns := [_wait_for(me, 0), _wait_for(me, 1)]
	var fguns := [_wait_for(foe, 0), _wait_for(foe, 1)]
	var kegs: Array = []
	for n: Node in w.get_tree().get_nodes_in_group(FireBarrel.GROUP):
		var kp := _flat((n as Node3D).global_position)
		if kp.distance_to(_flat(me.global_position)) < 260.0:
			kegs.append(kp)
	# Đạn cối đang bay: rơi ở đâu, lúc nào.
	var bombs: Array = []
	for n2: Node in w.get_children():
		if n2.get("splash_radius") != null and float(n2.get("splash_radius")) > 0.0 and n2.get("shooter") != me:
			var v: Vector3 = n2.get("vel")
			var y := (n2 as Node3D).global_position.y
			var tl := (v.y + sqrt(maxf(v.y * v.y + 2.0 * Game.BALL_GRAV * maxf(y, 0.0), 0.0))) / Game.BALL_GRAV
			bombs.append([_flat((n2 as Node3D).global_position) + _flat(v) * tl, tl])
	var coast := not bool(w.call("is_open_sea", me.global_position, 330.0))
	var best := -1e9
	var pick: Array = plan
	var pick_sail := sail
	# Cách đang làm dở thì làm tiếp, trừ khi có cách khác hơn hẳn: người lái không đổi ý mỗi nửa giây.
	var going := [float(plan[0]) if float(plan[1]) > 0.0 else 0.0, maxf(float(plan[1]), 0.0)]
	for sl: int in [2, 1]:
		for h: Array in [going] + HELD:
			var sc := _try(h, sl, fp, fd, guns, fguns, kegs, bombs, coast)
			if is_same(h, going):
				sc += 0.1 if sl == sail else 0.05
			if sc > best:
				best = sc
				pick = h
				pick_sail = sl
	plan = pick.duplicate()
	sail = pick_sail


func _try(h: Array, sl: int, fp: Array, fd: Array, guns: Array, fguns: Array, kegs: Array, bombs: Array, coast: bool) -> float:
	var pos := _flat(me.global_position)
	var yaw := me.rotation.y
	var yr := me.yaw_rate
	var rud: float = me._rud
	var v := me.speed
	var top := me.max_speed() * lerpf(0.6, 1.0, clampf(me.hp / me.max_hp * 2.0, 0.0, 1.0))
	var tmax := deg_to_rad(float(me.spec["turn"]))
	var hf := me.heft
	var g := [float(guns[0]), float(guns[1])]
	var fg := [float(fguns[0]), float(fguns[1])]
	var full := me.reload_time * 1.15 / maxf(me.work_rate, 0.3)
	var ffull := foe.reload_time * 1.15
	var pain := float(foe.spec["dmg"]) * foe.gun_side.size() / me.max_hp / maxf(0.01, float(me.spec["dmg"]) * me.gun_side.size() / foe.max_hp)
	pain = clampf(pain, 0.7, 1.6) * care
	var iron := foe.ram_level > 0
	# Mạn nào mất bao nhiêu khẩu thì loạt mạn đó đáng giá ít đi bấy nhiêu.
	var full_n := maxf(1.0, me.gun_side.size())
	var worth := [me.guns_ready(0).y / full_n, me.guns_ready(1).y / full_n]
	var foe_n := maxf(1.0, foe.gun_side.size())
	var bite := [foe.guns_ready(0).y / foe_n, foe.guns_ready(1).y / foe_n]
	var sc := 0.0
	var room := me.half_len + foe.half_len
	var d := 0.0
	for i in STEPS:
		var t := (i + 1) * DT
		var r := float(h[0]) if t <= float(h[1]) + 0.1 else 0.0
		rud = move_toward(rud, r, 1.4 / hf * DT)
		yr = lerpf(yr, -rud * tmax * clampf(v / (top * 0.45), 0.22, 1.0), 1.0 - exp(-DT / (0.55 * hf)))
		yaw += yr * DT
		var goal := top * (1.0 if sl == 2 else 0.5) * (1.0 - 0.22 * clampf(absf(yr) / tmax, 0.0, 1.0))
		if goal > v:
			v = move_toward(v, goal, 2.6 / pow(hf, 0.8) * (0.35 + 0.65 * clampf(1.0 - v / maxf(goal, 0.1), 0.0, 1.0)) * DT)
		else:
			v = move_toward(v, goal, (0.45 + v * 0.065) / sqrt(hf) * DT)
		var f := Vector2(-sin(yaw), -cos(yaw))
		pos += f * v * DT
		var to: Vector2 = (fp[i] as Vector2) - pos
		d = maxf(to.length(), 0.1)
		var u := to / d
		var fade := exp(-t / 9.0)      # bắn sớm hơn là hơn, không thì cứ hẹn mãi
		var side := 1 if u.dot(Vector2(-f.y, f.x)) > 0.0 else 0
		if t >= float(g[side]) and absf(u.dot(Vector2(-f.y, f.x))) > 0.93:
			sc += _odds(d) * fade * float(worth[side])
			g[side] = t + full
			g[1 - side] = maxf(float(g[1 - side]), 0.0)
		var ff: Vector2 = fd[i]
		var fr := Vector2(-ff.y, ff.x)
		var fs := 1 if -u.dot(fr) > 0.0 else 0
		if t >= float(fg[fs]) and absf(u.dot(fr)) > 0.90:
			sc -= _odds(d) * fade * pain * float(bite[fs])
			fg[fs] = t + ffull
		# Thân hai tàu sắp chạm; mũi địch đang chĩa vào mình thì phải né từ xa.
		if d < room + 30.0:
			var a := _gap(pos, f, me, fp[i], ff, foe)
			if a < 10.0:
				sc -= (3.0 if iron and ff.dot(-u) > 0.5 else 1.2) * fade * DT
			elif a < 26.0 and ff.dot(-u) > 0.75:
				sc -= (1.0 if iron else 0.3) * fade * DT
		for k: Vector2 in kegs:
			if k.distance_to(pos) < me.half_len + 8.0:
				sc -= 0.5 * DT
		for b: Array in bombs:
			if absf(float(b[1]) - t) < 0.8 and (b[0] as Vector2).distance_to(pos) < me.half_len + 8.0:
				sc -= 0.6
		if coast and i % 2 == 0:
			var ah := pos + f * me.half_len
			if float(w.call("land_height", Vector3(ah.x, 0, ah.y))) > -float(me.spec["draft"]) - 3.0:
				sc -= 4.0
	# Cuối đường: đừng để trôi ra ngoài tầm, cũng đừng dính sát.
	sc -= maxf(absf(d - 125.0) - 45.0, 0.0) / 420.0
	return sc


## Khe hở giữa hai thân tàu (xấp xỉ: đoạn thẳng dọc sống tàu, nở nửa bề ngang).
static func _gap(pa: Vector2, fa: Vector2, a: Ship, pb: Vector2, fb: Vector2, b: Ship) -> float:
	var r := Geometry2D.get_closest_points_between_segments(pa - fa * a.half_len, pa + fa * a.half_len, pb - fb * b.half_len, pb + fb * b.half_len)
	return r[0].distance_to(r[1]) - a.half_beam - b.half_beam


func _shoot() -> void:
	if me.bracing or not bool(w.get("in_combat")):
		return
	var p := me.global_position
	var dist := p.distance_to(foe.global_position)
	if dist > 250.0:
		return
	var aim := foe.global_position + foe.velocity * (dist / Game.BALL_SPEED)
	var to := aim - p
	to.y = 0.0
	var d := to.normalized().dot(me.right())
	if absf(d) < 0.9:
		return
	var side := 1 if d > 0.0 else 0
	var r := me.guns_ready(side)
	if r.x >= r.y * 0.6 and me.can_fire(side):
		me.fire(side, aim, 1.0)
		shots += 1


## Nấp khi loạt đạn địch đang tới, hoặc sắp bị húc: chỉ khi mình không có loạt nào sẵn để bắn.
func _duck(dt: float) -> void:
	var n := foe._pending.size()
	if n > _was and n >= 3:
		_foe_fired = _clock
	_was = n
	var dist := me.global_position.distance_to(foe.global_position)
	var fly := dist / Game.BALL_SPEED
	var since := _clock - _foe_fired
	var soon := since >= 0.25 and since < fly + 1.3
	if foe.has_meta("canh_bao"):          # trùm báo trước cú nguy hiểm (boss_ai.gd)
		soon = true
	var ahead := foe.forward()
	var ramming := _gap(_flat(me.global_position), _flat(me.forward()), me, _flat(foe.global_position + foe.velocity * 0.9), _flat(ahead), foe) < 3.0 and foe.speed > 5.0
	var u := (foe.global_position - me.global_position).normalized()
	var sd := 1 if u.dot(me.right()) > 0.0 else 0
	var can := absf(u.dot(me.right())) > 0.88 and me.guns_ready(sd).x >= me.guns_ready(sd).y * 0.6 and dist < 250.0
	if not plain and (ramming or (soon and not can)):
		_brace = 0.3
	_brace -= dt
	if _brace > 0.0:
		braced += dt
		Input.action_press("jump")
	else:
		Input.action_release("jump")
