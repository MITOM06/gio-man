class_name HelmPose
extends SkeletonModifier3D
## Dáng cầm bánh lái, đè lên animation đứng: hai tay bám vành bánh bằng IK hai đoạn, tay đi theo bánh,
## hết tầm thì buông ra bắt lại (mỗi lúc một tay), thân nghiêng theo phía đang bẻ.
## Nơi gọi phải gọi hold() mỗi khung hình; ngừng gọi thì tay tự buông.
## Góc trên vành đo từ đỉnh, dương = chiều kim đồng hồ nhìn từ phía người lái (= bẻ phải).

const WHEEL_R := 0.50
const FULL := 4.2                 # góc bánh khi bẻ hết lái (bằng Ship.WHEEL_MAX)
const BASE := 0.75                # tay đặt cách đỉnh chừng này về mỗi bên
const LO := 0.15                  # tầm với của tay phải trên vành (tay trái đối xứng)
const HI := 1.25
const REGRIP := 0.20              # giây buông ra bắt lại
const FINGERS := ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]

var wheel: Node3D = null
var angle := 0.0
var weight := 0.0
var gap := 0.0                    # tay còn hụt vành bao xa (m, hệ model) – để kịch bản thử kiểm

var _touch := 0
var _last := 0.0
var _lean := 0.0
var _ang := {"L": -BASE, "R": BASE}
var _re := {}                     # tay đang bắt lại: {side, from, to, t}


## Giữ bánh lái: w là nút bánh xe, a là góc bánh hiện tại.
func hold(w: Node3D, a: float) -> void:
	if wheel != w or weight <= 0.0:
		_last = a
		_ang = {"L": -BASE, "R": BASE}
		_re = {}
	wheel = w
	angle = a
	_touch = Time.get_ticks_msec()


func _move_hands(delta: float) -> void:
	var d := angle - _last
	_last = angle
	for side: String in ["L", "R"]:
		var lo := -HI if side == "L" else LO
		var hi := -LO if side == "L" else HI
		if not _re.is_empty() and _re.side == side:
			_re.t = float(_re.t) + delta / REGRIP
			_ang[side] = lerpf(_re.from, _re.to, smoothstep(0.0, 1.0, _re.t))
			if float(_re.t) >= 1.0:
				_re = {}
			continue
		var a: float = float(_ang[side]) + d
		if (a < lo or a > hi) and _re.is_empty():
			_re = {"side": side, "from": clampf(a, lo, hi), "to": hi - 0.25 if a < lo else lo + 0.25, "t": 0.0}
		# Tay kia đang bắt lại: tay này giữ yên ở mép tầm, vành trượt trong lòng tay.
		_ang[side] = clampf(a, lo, hi)


func _process_modification_with_delta(delta: float) -> void:
	var on := Time.get_ticks_msec() - _touch < 150 and is_instance_valid(wheel) and wheel.is_inside_tree()
	weight = move_toward(weight, 1.0 if on else 0.0, delta / 0.2)
	var sk := get_skeleton()
	if weight <= 0.001 or sk == null or not is_instance_valid(wheel) or not wheel.is_inside_tree():
		return
	_move_hands(delta)
	_lean = lerpf(_lean, clampf(angle / FULL, -1.0, 1.0), 1.0 - exp(-6.0 * delta))
	# Thân: bẻ phải thì ngả sang phải (-X của model) và chồm tới một chút.
	for e: Array in [["DEF-spine.001", 0.13, 0.10], ["DEF-spine.003", 0.05, 0.06], ["DEF-head", -0.10, -0.08]]:
		var bi := sk.find_bone(e[0])
		if bi < 0:
			continue
		var t := sk.get_bone_global_pose(bi)
		t.basis = Basis(Vector3.BACK, _lean * float(e[1]) * weight) * Basis(Vector3.RIGHT, absf(_lean) * float(e[2]) * weight) * t.basis
		sk.set_bone_global_pose(bi, t)
	var to_model := sk.global_transform.affine_inverse() * (wheel.get_parent() as Node3D).global_transform
	var center := to_model * wheel.position
	gap = 0.0
	for side: String in ["L", "R"]:
		var a: float = _ang[side]
		var grip := to_model * (wheel.position + Vector3(sin(a), cos(a), 0.0) * WHEEL_R)
		var lift := 0.0
		if not _re.is_empty() and _re.side == side:
			lift = sin(clampf(_re.t, 0.0, 1.0) * PI) * 0.09
		_arm(sk, side, grip, center, lift)


func _arm(sk: Skeleton3D, side: String, grip: Vector3, center: Vector3, lift: float) -> void:
	var iu := sk.find_bone("DEF-upper_arm." + side)
	var iff := sk.find_bone("DEF-forearm." + side)
	var ih := sk.find_bone("DEF-hand." + side)
	if iu < 0 or iff < 0 or ih < 0:
		return
	var s := 1.0 if side == "L" else -1.0
	var out := (grip - center).normalized()
	# Ngón vắt qua vành ra phía trước, lòng bàn tay ôm vành từ ngoài vào.
	var fingers := Vector3(0.0, 0.15, 1.0).normalized()
	var palm := -out - fingers * fingers.dot(-out)
	palm = palm.normalized()
	var wrist := grip - fingers * 0.07 - palm * (0.045 + lift) + Vector3(0, 0, -lift)
	var ru := sk.get_bone_global_rest(iu)
	var rf := sk.get_bone_global_rest(iff)
	var rh := sk.get_bone_global_rest(ih)
	var l1 := ru.origin.distance_to(rf.origin)
	var l2 := rf.origin.distance_to(rh.origin)
	# Vành ở xa quá tầm tay thì vươn vai theo (xoay xương đòn về phía tay).
	var ic := sk.find_bone("DEF-shoulder." + side)
	if ic >= 0:
		var cl := sk.get_bone_global_pose(ic)
		var at := sk.get_bone_global_pose(iu).origin
		var short := at.distance_to(wrist) - (l1 + l2) * 0.98
		if short > 0.0:
			var reach := at + (wrist - at).normalized() * short
			var q := ClimbPose._arc(at - cl.origin, reach - cl.origin)
			cl.basis = q * cl.basis
			_put(sk, ic, cl)
	var ua := sk.get_bone_global_pose(iu)
	var sp := ua.origin
	var elbow := ClimbPose._knee(sp, wrist, l1, l2, Vector3(s * 0.8, -1.0, -0.4))
	var hand := elbow + (wrist - elbow).normalized() * l2
	gap = maxf(gap, hand.distance_to(wrist) if lift <= 0.0 else 0.0)
	var hinge := (elbow - sp).cross(wrist - elbow)
	ua.basis = ClimbPose._aim_hinge(ru.basis, elbow - sp, hinge)
	_put(sk, iu, ua)
	_put(sk, iff, Transform3D(ClimbPose._aim_hinge(rf.basis, wrist - elbow, hinge), elbow))
	var hx := palm - fingers * palm.dot(fingers)
	hx = (-hx if side == "R" else hx).normalized()
	var hd := Transform3D(Basis(hx, fingers, hx.cross(fingers)).orthonormalized(), hand)
	_put(sk, ih, hd)
	var palm_w := hd.basis.x * s
	for f: String in FINGERS:
		var par := ih
		for k in [1, 2, 3]:
			var bi := sk.find_bone("DEF-%s.0%d.%s" % [f, k, side])
			if bi < 0:
				break
			var t := sk.get_bone_global_pose(par) * sk.get_bone_rest(bi)
			var axis := t.basis.y.cross(palm_w)
			if axis.length() > 1e-4:
				t.basis = Basis(axis.normalized(), (0.35 if f == "thumb" else 0.8) * (1.0 if lift <= 0.0 else 0.35)) * t.basis
			_put(sk, bi, t)
			par = bi


func _put(sk: Skeleton3D, bone: int, t: Transform3D) -> void:
	if weight < 0.999:
		t = sk.get_bone_global_pose(bone).interpolate_with(t, weight)
	sk.set_bone_global_pose(bone, t)
