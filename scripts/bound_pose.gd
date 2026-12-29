class_name BoundPose
extends StairPose
## AQ2: tù binh bị trói: hai tay quặt ra sau lưng, đầu cúi. Đè lên animation đi / đứng (chân giữ nguyên).

var bow := 0.35               # cúi đầu
var hold := 1.0               # 1 = còn bị trói


func _apply() -> void:
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	_turn_bone("DEF-spine.002", Vector3.RIGHT, 0.06 * hold)
	_turn_bone("DEF-neck", Vector3.RIGHT, bow * 0.4)
	_turn_bone("DEF-head", Vector3.RIGHT, bow * 0.6)
	var hip := sk.get_bone_global_pose(_b["DEF-hips"])
	for s: String in ["L", "R"]:
		var k := 1.0 if s == "L" else -1.0
		var at := wrist(hip, k)
		_limb("upper_arm", "forearm", "hand", "arm", s, at, hip.basis.orthonormalized() * Vector3(k * 1.0, 0.1, -0.55))


## Chỗ cổ tay: sau thắt lưng, hai cổ tay chồng lên nhau.
static func wrist(hip: Transform3D, k: float) -> Vector3:
	return hip.origin + Vector3(k * 0.055, 0.075, -0.215)
