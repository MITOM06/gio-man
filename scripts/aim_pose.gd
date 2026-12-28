class_name AimPose
extends SkeletonModifier3D
## Dáng cầm súng hai tay (thư viện animation không có): tay phải bóp cò tì báng vào vai,
## tay trái đỡ ốp gỗ phía trước, giải bằng IK. Chạy sau UpperBody nên thân và đầu vẫn theo dáng ngắm.
## Toạ độ theo model: mặt nhìn +Z, gốc ở bàn chân.

## Xương bàn tay phải đo trong animation Pistol_Aim_Neutral, và chỗ nắm báng tương ứng.
const HAND_AIM_X := Vector3(-1.0, -0.04, 0.03)
const HAND_AIM_Y := Vector3(0.02, 0.19, 0.98)
const HAND_AIM_Z := Vector3(-0.05, 0.98, -0.18)
const HAND_AIM_POS := Vector3(-0.187, 1.403, 0.374)
const PISTOL_GRIP := Vector3(-0.166, 1.428, 0.462)
const LONG_GRIP := Vector3(-0.105, 1.385, 0.200)   # chỗ bóp cò khi tì báng vào vai
const PIVOT := Vector3(-0.03, 1.40, 0.02)          # ngẩng / cúi quay quanh đây

var want := 0.0             # 1 = đang cầm súng hai tay
var pitch := 0.0            # rad, dương = ngẩng
var kick := 0.0             # giật khi bắn 1..0
var fore := Vector3(0, 0.028, 0.30)
var weight := 0.0
var low: LowPose = null     # đang khom: mọi điểm cầm súng hạ và lùi theo hông

var _bones := {}
var _rest := {}


static func hand_aim() -> Transform3D:
	return Transform3D(Basis(HAND_AIM_X.normalized(), HAND_AIM_Y.normalized(), HAND_AIM_Z.normalized()).orthonormalized(), HAND_AIM_POS)


## Vị trí khẩu súng so với xương bàn tay phải.
static func grip_in_hand() -> Transform3D:
	return hand_aim().affine_inverse() * Transform3D(Basis.IDENTITY, PISTOL_GRIP)


func _process_modification_with_delta(delta: float) -> void:
	weight = move_toward(weight, want, delta * 7.0)
	kick = move_toward(kick, 0.0, delta * 3.5)
	if weight <= 0.001:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	if _bones.is_empty():
		for s: String in ["L", "R"]:
			for n: String in ["upper_arm", "forearm", "hand"]:
				var i := sk.find_bone("DEF-%s.%s" % [n, s])
				_bones[n + s] = i
				_rest[n + s] = sk.get_bone_global_rest(i)
	var turn := Basis(Vector3.RIGHT, -(pitch + kick * 0.14))
	var back := Vector3(0, 0, -0.07 * kick)
	var grip := PIVOT + turn * (LONG_GRIP + back - PIVOT)
	# Tay phải: giữ y hệt dáng nắm súng đã đo, chỉ dời tới chỗ bóp cò mới.
	var right := Transform3D(turn * hand_aim().basis, grip + turn * (HAND_AIM_POS - PISTOL_GRIP))
	# Tay trái: ngửa lòng bàn tay đỡ dưới ốp gỗ, ngón vắt chéo sang phải.
	var fingers := Vector3(-0.46, 0.12, 0.88).normalized()
	var palm := (Vector3.UP - fingers * fingers.y).normalized()
	var contact := LONG_GRIP + back + fore
	var wrist := contact - fingers * 0.065 - palm * 0.028
	var left := Transform3D(turn * Basis(palm, fingers, palm.cross(fingers)), PIVOT + turn * (wrist - PIVOT))
	if low != null:
		right.origin += low.shift
		left.origin += low.shift
	_reach(sk, "R", right, Vector3(-0.75, -1.0, -0.25))
	_reach(sk, "L", left, Vector3(0.45, -1.0, 0.05))


func _reach(sk: Skeleton3D, s: String, target: Transform3D, pole: Vector3) -> void:
	var ua_i: int = _bones["upper_arm" + s]
	var fa_i: int = _bones["forearm" + s]
	var hd_i: int = _bones["hand" + s]
	var ua_rest: Transform3D = _rest["upper_arm" + s]
	var fa_rest: Transform3D = _rest["forearm" + s]
	var hd_rest: Transform3D = _rest["hand" + s]
	var l1 := ua_rest.origin.distance_to(fa_rest.origin)
	var l2 := fa_rest.origin.distance_to(hd_rest.origin)
	var ua := sk.get_bone_global_pose(ua_i)
	var fa0 := sk.get_bone_global_pose(fa_i)
	var hd0 := sk.get_bone_global_pose(hd_i)
	var shoulder := ua.origin
	var aim := hd0.origin.lerp(target.origin, weight)
	var elbow := ClimbPose._knee(shoulder, aim, l1, l2, pole)
	var hinge := (elbow - shoulder).cross(aim - elbow)
	ua.basis = ua.basis.orthonormalized().slerp(ClimbPose._aim_hinge(ua_rest.basis, elbow - shoulder, hinge), weight)
	sk.set_bone_global_pose(ua_i, ua)
	var fa := Transform3D(fa0.basis.orthonormalized().slerp(ClimbPose._aim_hinge(fa_rest.basis, aim - elbow, hinge), weight), elbow)
	sk.set_bone_global_pose(fa_i, fa)
	var hd := Transform3D(hd0.basis.orthonormalized().slerp(target.basis.orthonormalized(), weight), elbow + (aim - elbow).normalized() * l2)
	sk.set_bone_global_pose(hd_i, hd)
