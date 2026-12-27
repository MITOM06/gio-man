class_name ActPose
extends SkeletonModifier3D
## Lớp dáng cuối cùng của Human: hai tay chạm đúng điểm trên vật (chuôi kiếm, báng, nòng, nắp rương...), thân gập /
## vặn theo tay, mắt nhìn mục tiêu, vỏ kiếm lắc. Toán IK ở đây, kịch bản động tác ở HumanAct.
## Chỉ gắn cho người chơi và người ở gần camera (HumanAct.near), người ở xa không tốn gì.

const FINGERS := ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]
const CURL := [0.95, 1.10, 0.75]          # độ gập ba đốt ngón khi nắm chặt (rad)

static var _names := {}                   # tên -> chỉ số xương (mọi người chung một bộ xương)

var act: HumanAct
var rest := {}                            # tên -> global rest (theo tỉ lệ người này)
var l1 := {}
var l2 := {}
var _arm := {}                            # "L" / "R" -> [vai, cánh tay, cẳng tay, bàn tay (chỉ số xương), ba rest, hai độ dài, rel]
var _fing := {}                           # "L" / "R" -> [[xương, rest, trục gập, độ gập]...] tính một lần cho mỗi người


static func bone(sk: Skeleton3D, n: String) -> int:
	if not _names.has(n):
		_names[n] = sk.find_bone(n)
	return _names[n]


func setup(sk: Skeleton3D) -> void:
	for n: String in ["DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]:
		rest[n] = sk.get_bone_global_rest(bone(sk, n))
	for s: String in ["L", "R"]:
		for n: String in ["upper_arm", "forearm", "hand", "thigh", "shin", "foot"]:
			rest[n + s] = sk.get_bone_global_rest(bone(sk, "DEF-%s.%s" % [n, s]))
		l1["arm" + s] = (rest["upper_arm" + s] as Transform3D).origin.distance_to((rest["forearm" + s] as Transform3D).origin)
		l2["arm" + s] = (rest["forearm" + s] as Transform3D).origin.distance_to((rest["hand" + s] as Transform3D).origin)
		l1["leg" + s] = (rest["thigh" + s] as Transform3D).origin.distance_to((rest["shin" + s] as Transform3D).origin)
		l2["leg" + s] = (rest["shin" + s] as Transform3D).origin.distance_to((rest["foot" + s] as Transform3D).origin)
		var fr: Transform3D = rest["forearm" + s]
		var hr: Transform3D = rest["hand" + s]
		_arm[s] = [bone(sk, "DEF-shoulder." + s), bone(sk, "DEF-upper_arm." + s), bone(sk, "DEF-forearm." + s), bone(sk, "DEF-hand." + s),
			(rest["upper_arm" + s] as Transform3D).basis, fr.basis, l1["arm" + s], l2["arm" + s],
			(fr.basis.inverse() * hr.basis).orthonormalized().inverse()]


func _process(delta: float) -> void:
	if act != null:
		act.tick(delta)


func _process_modification_with_delta(_delta: float) -> void:
	if act != null:
		act.solve(get_skeleton())


## Xoay một xương quanh khớp của nó theo trục model.
static func turn(sk: Skeleton3D, bi: int, r: Basis) -> void:
	var g := sk.get_bone_global_pose(bi)
	g.basis = r * g.basis
	sk.set_bone_global_pose(bi, g)


## Khung bàn tay từ hướng ngón và hướng lòng bàn tay.
static func hand_basis(side: String, fingers: Vector3, palm: Vector3) -> Basis:
	var y := fingers.normalized()
	var x := (palm - y * palm.dot(y)).normalized()
	if side == "R":
		x = -x
	return Basis(x, y, x.cross(y))


## Đưa bàn tay tới target (khung xương bàn tay, toạ độ model). w: 0 = theo animation, 1 = đúng target.
func reach(sk: Skeleton3D, s: String, target: Transform3D, w: float, pole: Vector3) -> void:
	if w <= 0.001:
		return
	var arr: Array = _arm[s]
	var ua_i: int = arr[1]
	var fa_i: int = arr[2]
	var hd_i: int = arr[3]
	var a: float = arr[6]
	var b: float = arr[7]
	var ua := sk.get_bone_global_pose(ua_i)
	var fa0 := sk.get_bone_global_pose(fa_i)
	var hd0 := sk.get_bone_global_pose(hd_i)
	var aim := hd0.origin.lerp(target.origin, w)
	var sh := ua.origin
	# Với quá xa thì đưa vai ra trước (tối đa vài cm) trước khi duỗi thẳng tay.
	var need := sh.distance_to(aim) - (a + b) * 0.985
	if need > 0.0:
		var sb: int = arr[0]
		var sg := sk.get_bone_global_pose(sb)
		var arm := ua.origin - sg.origin
		var to := (aim - sg.origin).normalized() * arm.length()
		var r := ClimbPose._arc(arm, arm.lerp(to, clampf(need / 0.10, 0.0, 0.55)))
		sg.basis = r * sg.basis
		sk.set_bone_global_pose(sb, sg)
		ua = sk.get_bone_global_pose(ua_i)
		sh = ua.origin
	var hb := hd0.basis.orthonormalized().slerp(target.basis.orthonormalized(), w)
	# Hướng khuỷu: từ dáng animation chuyển dần sang pole.
	var mid := (sh + hd0.origin) * 0.5
	var pole0 := (fa0.origin - mid)
	var pl := pole.normalized()
	if pole0.length() > 0.02:
		pl = pole0.normalized().lerp(pl, w)
	var elbow := ClimbPose._knee(sh, aim, a, b, pl)
	var hinge := (elbow - sh).cross(aim - elbow)
	ua.basis = ua.basis.orthonormalized().slerp(ClimbPose._aim_hinge(arr[4], elbow - sh, hinge), w)
	ua.basis = ClimbPose._aim(ua.basis, elbow - sh)
	sk.set_bone_global_pose(ua_i, ua)
	var fb := fa0.basis.orthonormalized().slerp(ClimbPose._aim_hinge(arr[5], aim - elbow, hinge), w)
	fb = ClimbPose._aim(fb, aim - elbow)
	# Cẳng tay xoay theo một phần độ vặn của bàn tay, cổ tay không bị vặn như khăn ướt.
	var q := (fb.inverse() * hb * (arr[8] as Basis)).orthonormalized().get_rotation_quaternion()
	var tw := 2.0 * atan2(q.y, q.w)
	tw = wrapf(tw, -PI, PI)
	fb = fb * Basis(Vector3.UP, clampf(tw * 0.5, -1.3, 1.3) * w)
	sk.set_bone_global_pose(fa_i, Transform3D(fb, elbow))
	sk.set_bone_global_pose(hd_i, Transform3D(hb, elbow + (aim - elbow).normalized() * b))


## Ngón tay nắm: 0 = duỗi, 1 = nắm chặt; w trộn với animation. thumb: riêng ngón cái.
func curl(sk: Skeleton3D, s: String, amount: float, w: float) -> void:
	if w <= 0.01:
		return
	if not _fing.has(s):
		_fing[s] = _fingers(sk, s)
	for r: Array in _fing[s]:
		var want := Quaternion(r[2] as Vector3, float(r[3]) * amount) * (r[1] as Quaternion)
		sk.set_bone_pose_rotation(r[0], want if w > 0.995 else sk.get_bone_pose_rotation(r[0]).slerp(want, w))


func _fingers(sk: Skeleton3D, s: String) -> Array:
	var out := []
	for f: String in FINGERS:
		for k in 3:
			var bi := bone(sk, "DEF-%s.0%d.%s" % [f, k + 1, s])
			if bi < 0:
				continue
			var lr := sk.get_bone_rest(bi).basis.get_rotation_quaternion()
			# Trục gập trong khung xương cha: ngón (Y) quay về phía lòng bàn tay.
			var pr := sk.get_bone_global_rest(sk.get_bone_parent(bi)).basis.orthonormalized()
			var hx: Vector3 = (rest["hand" + s] as Transform3D).basis.x * (1.0 if s == "L" else -1.0)
			var fy := sk.get_bone_global_rest(bi).basis.y.normalized()
			var ax := (pr.inverse() * fy.cross(hx)).normalized()
			out.append([bi, lr, ax, float(CURL[k]) * (0.45 if f == "thumb" else 1.0)])
	return out


## Chân: giữ bàn chân ở target (gót), gối gập theo pole.
func leg(sk: Skeleton3D, s: String, foot: Transform3D, pole: Vector3) -> void:
	var th_i := bone(sk, "DEF-thigh." + s)
	var sh_i := bone(sk, "DEF-shin." + s)
	var ft_i := bone(sk, "DEF-foot." + s)
	var th := sk.get_bone_global_pose(th_i)
	var a: float = l1["leg" + s]
	var b: float = l2["leg" + s]
	var knee := ClimbPose._knee(th.origin, foot.origin, a, b, pole)
	var sh := sk.get_bone_global_pose(sh_i)
	th.basis = ClimbPose._aim(th.basis.orthonormalized(), knee - th.origin)
	sk.set_bone_global_pose(th_i, th)
	sh.origin = knee
	sh.basis = ClimbPose._aim(sh.basis.orthonormalized(), foot.origin - knee)
	sk.set_bone_global_pose(sh_i, sh)
	var f := foot
	f.origin = knee + (foot.origin - knee).normalized() * b
	sk.set_bone_global_pose(ft_i, f)
