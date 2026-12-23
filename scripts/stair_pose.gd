class_name StairPose
extends ClimbPose
## Dáng bước cầu thang cho cảnh lên / xuống hầm: hai bàn chân đặt đúng mặt bậc (IK), hông hạ theo nhịp,
## thân hơi ngả, đầu cúi nhìn bậc / ngoái nhìn quanh, một tay lần theo tay vịn. Đè lên animation đứng yên.
## Mọi toạ độ là trong không gian Skeleton3D (mặt nhìn +Z); foot[] là vị trí LÒNG bàn chân (0 = L, 1 = R).

var foot: Array = [Vector3(0.11, 0, 0), Vector3(-0.11, 0, 0)]
var hand := Vector3.ZERO      # chỗ bàn tay bám tay vịn
var hand_w := 0.0             # 0..1
var lean := 0.0               # ngả người ra trước (rad)
var head_pitch := 0.0         # cúi (dương)
var head_yaw := 0.0
var drop := 0.06              # chùng gối
var solved: Array = []        # cổ chân sau khi giải IK (kịch bản thử đọc; pose của modifier không lưu lại)


## Độ cao cổ chân so với lòng bàn chân ở dáng nghỉ.
func ankle() -> float:
	if not _ready_bones:
		_setup()
	return (_rest[_b["DEF-foot.L"]] as Transform3D).origin.y if _ready_bones else 0.09


func _apply() -> void:
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	var hips := sk.get_bone_global_pose(_b["DEF-hips"])
	hips.origin = Vector3(0.0, (_rest[_b["DEF-hips"]] as Transform3D).origin.y - drop, 0.0)
	sk.set_bone_global_pose(_b["DEF-hips"], hips)
	_turn_bone("DEF-spine.001", Vector3.RIGHT, lean)
	_turn_bone("DEF-neck", Vector3.UP, head_yaw * 0.4)
	_turn_bone("DEF-head", Vector3.UP, head_yaw * 0.6)
	_turn_bone("DEF-head", Vector3.RIGHT, head_pitch - lean * 0.5)
	for i in 2:
		var s: String = "L" if i == 0 else "R"
		var rest_foot: Transform3D = _rest[_b["DEF-foot." + s]]
		var at: Vector3 = (foot[i] as Vector3) + Vector3(0, rest_foot.origin.y, 0)
		_limb("thigh", "shin", "foot", "leg", s, at, Vector3(0.0, 0.0, 1.0))
		var fo := sk.get_bone_global_pose(_b["DEF-foot." + s])
		fo.basis = rest_foot.basis
		sk.set_bone_global_pose(_b["DEF-foot." + s], fo)
		if solved.size() < 2:
			solved.resize(2)
		solved[i] = fo.origin
	if hand_w > 0.01:
		var side := "L" if hand.x >= 0.0 else "R"
		var bones: Array = ["DEF-upper_arm." + side, "DEF-forearm." + side]
		var before: Array = bones.map(func(n: String) -> Quaternion: return sk.get_bone_pose_rotation(_b[n]))
		_limb("upper_arm", "forearm", "hand", "arm", side, hand, Vector3(signf(hand.x) * 0.5, -0.4, -1.0))
		for k in 2:
			var i2: int = _b[bones[k]]
			sk.set_bone_pose_rotation(i2, (before[k] as Quaternion).slerp(sk.get_bone_pose_rotation(i2), hand_w))


func _turn_bone(n: String, axis: Vector3, angle: float) -> void:
	var sk := get_skeleton()
	var t := sk.get_bone_global_pose(_b[n])
	t.basis = Basis(axis, angle) * t.basis
	sk.set_bone_global_pose(_b[n], t)


## IK hai đoạn cho một tay / chân: đầu chi tới target, khuỷu / gối chĩa về pole.
func _limb(upper: String, lower: String, tip: String, kind: String, s: String, target: Vector3, pole: Vector3) -> void:
	var sk := get_skeleton()
	var u: int = _b["DEF-%s.%s" % [upper, s]]
	var l: int = _b["DEF-%s.%s" % [lower, s]]
	var a := sk.get_bone_global_pose(u)
	var l1: float = _len[kind + "1" + s]
	var l2: float = _len[kind + "2" + s]
	var mid := _knee(a.origin, target, l1, l2, pole)
	var hinge := (mid - a.origin).cross(target - mid)
	a.basis = _aim_hinge((_rest[u] as Transform3D).basis, mid - a.origin, hinge)
	sk.set_bone_global_pose(u, a)
	var b := sk.get_bone_global_pose(l)
	b.basis = _aim_hinge((_rest[l] as Transform3D).basis, target - mid, hinge)
	sk.set_bone_global_pose(l, b)
