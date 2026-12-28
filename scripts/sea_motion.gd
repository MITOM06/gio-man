class_name SeaMotion
extends RefCounted
## Chuyển động của một thân tàu trên sóng (chỉ phần hình `visual`, con tàu vật lý vẫn nằm ở y = 0):
## nhấp nhô, chúi ngửa (đầu sóng), lắc mạn (ngang sóng), đảo mũi và bị xô trượt. Trong giông còn có
## những con sóng lớn đập vào một phía. Tàu nhỏ bị quăng quật nhanh, mạnh; tàu lớn chậm và ít hơn.
## Người, đồ trên boong là con của `visual` nên đi theo boong, không lún cũng không lơ lửng.

const STRIKE_STORM := 0.6           # bão từ mức này mới có sóng đập
const KNOCK_LENGTH := 26.0          # chỉ tàu nhỏ hơn mức này mới có người ngã
const KNOCK_POWER := 1.1           # ... và chỉ ở cú đập nặng nhất
const DECK_CLEAR := 0.7             # mặt biển luôn thấp hơn mép boong ít nhất chừng này

var bob := 0.0
var pitch := 0.0
var roll := 0.0
var yaw := 0.0
var sway := 0.0                     # xô ngang (m, dương = sang phải thân tàu)
var surge := 0.0                    # xô dọc (m, dương = về phía mũi)
var strikes := 0                    # số cú sóng đập (kịch bản thử đọc)
var knocked := 0

var _vb := 0.0
var _vp := 0.0
var _vr := 0.0
var _vy := 0.0
var _vx := 0.0
var _vz := 0.0
var _lift := 0.0                    # nâng thêm để sóng không tràn qua boong
var _free := 1.0                    # 0 = bị giữ (neo, áp mạn, sát tàu khác): không xô ngang, không đảo mũi
var _next := 3.0                    # còn bao lâu tới con sóng đập kế
var _waited := 0.0
var _started := false


## 0 = tàu nhỏ nhất (18 m), 1 = tàu lớn (từ 54 m).
static func size_of(length: float) -> float:
	return clampf((length - 18.0) / 36.0, 0.0, 1.0)


func update(s: Ship, delta: float) -> void:
	var dt := minf(delta, 0.1)
	var big := size_of(s.half_len * 2.0)
	var storm: float = Waves.storm
	var p := s.global_position
	var f := s.forward()
	var r := s.right()
	var lf := s.half_len * 0.8
	var bm := s.half_beam
	var hb := Waves.height(p.x + f.x * lf, p.z + f.z * lf)
	var hs := Waves.height(p.x - f.x * lf, p.z - f.z * lf)
	var hl := Waves.height(p.x - r.x * bm, p.z - r.z * bm)
	var hr := Waves.height(p.x + r.x * bm, p.z + r.z * bm)
	var mean := (hb + hs + hl + hr) * 0.25

	# Đích theo sóng: mũi / lái chênh nhau thì chúi ngửa, hai mạn chênh nhau thì lắc.
	var turn := maxf(deg_to_rad(float(s.spec["turn"])), 0.01)
	var run := clampf(s.speed / s.max_speed(), 0.0, 1.0)
	var tb := mean * lerpf(0.8, lerpf(1.0, 0.8, big), storm)
	var tp := atan2(hb - hs, s.half_len * 1.6) * lerpf(1.0, lerpf(1.5, 0.8, big), storm)
	var tr := atan2(hr - hl, bm * 2.0) * lerpf(0.7, lerpf(1.1, 0.6, big), storm)
	# Vào cua thân tàu nghiêng ra ngoài; tăng tốc thì ngóc mũi, hãm thì chúi mũi.
	tr += -s.yaw_rate / turn * 0.11 * run
	tp += clampf(s._accel, -2.0, 2.0) * 0.012

	# Xô ngang / dọc theo dốc sóng và đảo mũi (dốc ngang ở mũi khác ở lái).
	var tx := 0.0
	var tz := 0.0
	var ty := 0.0
	if storm > 0.0:
		var push := lerpf(5.0, 2.0, big) * storm
		tx = clampf(-(hr - hl) / (bm * 2.0) * push, -0.8, 0.8)
		tz = clampf(-(hb - hs) / (lf * 2.0) * push, -0.8, 0.8)
		var bow := Waves.height(p.x + f.x * lf + r.x * bm, p.z + f.z * lf + r.z * bm) - Waves.height(p.x + f.x * lf - r.x * bm, p.z + f.z * lf - r.z * bm)
		var aft := Waves.height(p.x - f.x * lf + r.x * bm, p.z - f.z * lf + r.z * bm) - Waves.height(p.x - f.x * lf - r.x * bm, p.z - f.z * lf - r.z * bm)
		ty = clampf((bow - aft) / (bm * 2.0) * lerpf(0.45, 0.15, big), -0.07, 0.07) * storm

	var moored := _moored(s)
	if moored:
		# Bến cảng kín sóng: tàu cập cầu chỉ nhấp nhẹ, khỏi húc vào cầu hay làm thang mạn lún xuống ván.
		tb *= 0.25
		tp *= 0.25
		tr *= 0.25
		tx = 0.0
		tz = 0.0
		ty = 0.0

	if s.sinking:
		# Chìm thẳng xuống: không lật nghiêng (cột buồm đổ ngang sẽ quật vào tàu bên cạnh), chỉ chúi mũi
		# một chút và lắc nhẹ theo sóng cho đỡ cứng.
		tb -= s._sink_t * s._sink_t * 0.12 * sqrt(s.sink_speed)
		tr = tr * 0.4 + sin(s._sink_t * 1.3) * 0.025
		tp -= s._sink_t * 0.02
		tx = 0.0
		tz = 0.0
		ty = 0.0

	_free = move_toward(_free, 0.0 if _held(s) else 1.0, dt * 1.5)
	if not _started:
		_started = true
		bob = tb
		pitch = tp
		roll = tr
		_next = randf_range(2.0, 6.0)

	# Lò xo có giảm chấn: tàu nhỏ đáp nhanh và còn lắc theo đà, tàu lớn ì.
	var w := lerpf(2.8, 1.15, big)
	var z := lerpf(0.6, lerpf(0.34, 0.6, big), storm)     # trời êm thì tắt lắc nhanh
	var steps := int(ceil(dt / 0.033))
	var h := dt / float(maxi(steps, 1))
	for i in steps:
		_vb += (w * w * (tb - bob) - 2.0 * 0.6 * w * _vb) * h
		bob += _vb * h
		_vp += (w * w * (tp - pitch) - 2.0 * maxf(z, 0.45) * w * _vp) * h
		pitch += _vp * h
		_vr += (w * w * (tr - roll) - 2.0 * z * w * _vr) * h
		roll += _vr * h
		_vy += (w * w * (ty - yaw) - 2.0 * 0.7 * w * _vy) * h
		yaw += _vy * h
		_vx += (w * w * (tx - sway) - 2.0 * 0.7 * w * _vx) * h
		sway += _vx * h
		_vz += (w * w * (tz - surge) - 2.0 * 0.7 * w * _vz) * h
		surge += _vz * h

	var roll_max := 0.32
	if moored:
		roll_max = 0.04
	elif s.boarded:
		# Hai thân tàu chỉ cách nhau 0,9 m: lắc ít lại để lan can không đâm vào nhau.
		roll_max = lerpf(0.32, 0.32 / (float(s.spec["freeboard"]) + 1.0), 1.0 - _free)
	var out_p := clampf(pitch + s._kick_pitch, -0.26, 0.26)
	var out_r := clampf(roll + s._kick_roll, -roll_max, roll_max)

	# Mép boong luôn ở trên mặt biển: mũi, lái, hai mạn.
	var need := 0.0
	if not s.sinking:
		var fb := float(s.spec["freeboard"])
		for q: Vector2 in [Vector2(0, -0.9), Vector2(0, 0.9), Vector2(-1, -0.45), Vector2(1, -0.45), Vector2(-1, 0.0), Vector2(1, 0.0), Vector2(-1, 0.45), Vector2(1, 0.45)]:
			var x := q.x * bm
			var lz := q.y * s.half_len
			var wp := p + r * x - f * lz
			var deck := bob + fb + x * out_r - lz * out_p
			need = maxf(need, Waves.height(wp.x, wp.z) + DECK_CLEAR - deck)
	_lift = maxf(need, _lift - dt * 0.8)

	s.visual.position = Vector3(sway * _free, bob + _lift, -surge * _free)
	s.visual.rotation = Vector3(out_p, yaw * _free, out_r)

	if storm > STRIKE_STORM and not s.sinking and not s.boarded and not moored:
		_wait_wave(s, dt, big, mean)


## Tàu đang bị giữ (neo, áp mạn) hoặc sát tàu khác.
func _held(s: Ship) -> bool:
	if s.anchored or s.boarded:
		return true
	for o_v: Node in s.get_tree().get_nodes_in_group("ships"):
		var o := o_v as Ship
		if o != null and o != s and o.global_position.distance_to(s.global_position) < s.half_len + o.half_len + 3.0:
			return true
	return false


## Đang đỗ sát đầu cầu tàu của một cảng.
func _moored(s: Ship) -> bool:
	var isles: Variant = s.get_parent().get("islands")
	if isles is Array:
		for i_v: Variant in isles:
			var isl := i_v as Island
			if isl != null and isl.has_port and Vector2(isl.pier_end.x - s.global_position.x, isl.pier_end.z - s.global_position.z).length() < s.half_len + 8.0:
				return true
	return false


## Đến lượt thì chờ một ngọn sóng dâng ở phía đầu sóng rồi mới đập.
func _wait_wave(s: Ship, dt: float, big: float, mean: float) -> void:
	_next -= dt
	if _next > 0.0:
		return
	var run_dir: Vector2 = Waves.main_dir().rotated(sin(Waves.time * 0.37 + s.half_len) * 1.1)
	var from := -Vector3(run_dir.x, 0.0, run_dir.y)
	var lx := from.dot(s.right())
	var lz := from.dot(s.forward())
	var beam := absf(lx) >= absf(lz) * 0.8
	var at := s.global_position + (s.right() * signf(lx) * s.half_beam if beam else s.forward() * signf(lz) * s.half_len * 0.8)
	_waited += dt
	if Waves.height(at.x, at.z) - mean < 0.25 and _waited < 4.0:
		return
	_waited = 0.0
	_next = randf_range(lerpf(4.5, 8.0, big), lerpf(8.0, 14.0, big))
	strike(s, Vector2(signf(lx), 0.0) if beam else Vector2(0.0, signf(lz)), randf_range(0.7, 1.2))


## Một con sóng đập. side: (±1, 0) = mạn phải / trái, (0, ±1) = mũi / lái. power 0,7..1,2.
func strike(s: Ship, side: Vector2, power: float) -> void:
	strikes += 1
	var big := size_of(s.half_len * 2.0)
	var w := lerpf(2.8, 1.15, big)
	var push := lerpf(2.2, 0.7, big) * power
	if side.x != 0.0:
		# Sóng đánh mạn: mạn đó bị hất lên, tàu ngả sang bên kia và trượt đi.
		_vr += side.x * lerpf(0.2, 0.05, big) * power * w / 0.65
		_vx -= side.x * push
		_vp += randf_range(-0.04, 0.04) * power
		_vy += randf_range(-0.05, 0.05) * (1.0 - big * 0.6)
	else:
		_vp += side.y * lerpf(0.13, 0.035, big) * power * w / 0.65
		_vz -= side.y * push
		_vr += randf_range(-0.12, 0.12) * power * (1.0 - big * 0.6)
	_vb += lerpf(1.2, 0.4, big) * power
	_fx(s, side, power, big)
	react(s, side, power)


## Người trên tàu chao người giữ thăng bằng; tàu nhỏ, cú thật nặng thì có người ngã.
func react(s: Ship, side: Vector2, power: float) -> void:
	var big := size_of(s.half_len * 2.0)
	var heavy := s.half_len * 2.0 < KNOCK_LENGTH and power > KNOCK_POWER
	for c_v: Variant in s.crew:
		if not is_instance_valid(c_v):
			continue
		var c := c_v as Fighter
		if not c.alive or c.state in ["surrender", "sleep", "combat"] or not c.trav.is_empty() or c._stagger > 0.0 or c.is_sick():
			continue
		if heavy and randf() < 0.2:
			c.knock_down()
			knocked += 1
		elif randf() < lerpf(0.75, 0.3, big) * power:
			c.stagger(lerpf(0.8, 0.45, big))
	for n: Node in s.visual.get_children():
		var pc := n as PlayerCharacter
		if pc != null:
			# Nước xô người về phía đối diện chỗ sóng đập (toạ độ thân tàu: mũi là -Z).
			var away := Vector3(-side.x, 0.0, side.y)
			pc.sea_lurch(away, lerpf(0.9, 0.3, big) * power, heavy)
	# Tàu mình ăn sóng (cả khi đang cầm lái): rung nhẹ màn hình.
	if s.get_parent().get("player_ship") == s:
		FX.shake(lerpf(0.3, 0.13, big) * power, 0.5)


## Nước bắn trắng xoá bên bị đập, tràn qua mép boong, kèm tiếng sóng và tiếng ván kêu.
func _fx(s: Ship, side: Vector2, power: float, big: float) -> void:
	var cam := s.get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(s.global_position) > 220.0:
		return
	FX.prewarm()
	var xf := s.visual.global_transform
	var prof: Dictionary = s.prof
	var world := s.get_parent()
	var inward := (xf.basis * Vector3(-side.x, 0.0, side.y)).normalized()
	var n := 5 if side.x != 0.0 else 3
	if cam.global_position.distance_to(s.global_position) < FX.below:
		n = 0          # đang ở trong khoang: nước tràn boong rơi xuyên ván xuống tận nơi
	for i in n:
		var u := (float(i) + 0.5) / float(n)
		var z: float
		var x: float
		if side.x != 0.0:
			z = lerpf(-s.half_len * 0.65, s.half_len * 0.65, u)
			x = side.x * ShipLayout.deck_half_width(prof, z)
		else:
			z = -side.y * s.half_len * 0.82
			x = lerpf(-1.0, 1.0, u) * ShipLayout.deck_half_width(prof, z)
		var y := ShipBuilder.deck_y(prof, ShipLayout.t_of(prof, z)) + float(prof.bul)
		var rail := xf * Vector3(x, y, z)
		# Cột nước dựng lên ngoài mạn rồi đổ vào trong.
		_drops(world, rail - inward * 0.6, Color(0.93, 0.97, 1.0, 0.75), 30, (Vector3.UP * 1.4 + inward * 0.5).normalized(), 30.0,
			3.0 * power, lerpf(7.0, 10.0, big) * power, 0.9, 0.2, Vector3(0, -11.0, 0))
		# Nước tràn ngang qua boong.
		_drops(world, rail + inward * 0.5, Color(0.82, 0.93, 0.97, 0.6), 22, (inward + Vector3.UP * 0.25).normalized(), 25.0,
			2.0, 5.0 * power, 0.55, 0.14, Vector3(0, -5.0, 0))
	var mid := xf * (Vector3(side.x * s.half_beam, 0.0, -side.y * s.half_len * 0.85))
	mid.y = Waves.height(mid.x, mid.z)
	FX.splash(world, mid, lerpf(1.0, 1.6, big) * power)
	Sfx.play("splash_big", mid, 5.0 * power)
	Sfx.play("creak", mid, -2.0)


## Giọt nước kéo vệt theo hướng bay.
func _drops(world: Node, at: Vector3, color: Color, amount: int, dir: Vector3, spread: float,
		vmin: float, vmax: float, life: float, size: float, grav: Vector3) -> void:
	var p := FX._emit(world, at, FX._drop_mesh, color, FX._fade, amount, dir, spread, vmin, vmax, life, size, 1.0, grav)
	p.particle_flag_align_y = true
