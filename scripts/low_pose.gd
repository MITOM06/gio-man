class_name LowPose
extends ClimbPose
## Khom / quỳ mà ngắm, bắn, nạp đạn: hoạt cảnh khom có sẵn gập lưng nằm ngang (để rón rén), không cầm súng được. Dáng này dựng
## xương chậu dậy, giữ nguyên hai bàn chân của hoạt cảnh; UpperBody dựng thân trên thẳng trên xương chậu, AimPose hạ súng theo.
## Chạy ngay sau hoạt cảnh gốc.

const STAND := Vector3(0.0, 0.92, -0.09)      # hông trong Pistol_Aim_Neutral: mọi số đo cầm súng lấy theo dáng đứng ấy

var want := 0.0
var shift := Vector3.ZERO       # hông thấp hơn / lùi hơn dáng đứng chừng này, đã nhân weight (AimPose đọc)


func _process_modification_with_delta(delta: float) -> void:
	weight = move_toward(weight, want, delta * 6.0)
	if weight <= 0.001:
		shift = Vector3.ZERO
		return
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	var e := smoothstep(0.0, 1.0, weight)
	var feet: Array = []
	var knees: Array = []
	for s: String in ["L", "R"]:
		feet.append(sk.get_bone_global_pose(_b["DEF-foot." + s]))
		knees.append(sk.get_bone_global_pose(_b["DEF-shin." + s]).origin)
	var hips := sk.get_bone_global_pose(_b["DEF-hips"])
	var up := (_rest[_b["DEF-hips"]] as Transform3D).basis
	hips.basis = hips.basis.orthonormalized().slerp(up, 0.72 * e)
	hips.origin += Vector3(-hips.origin.x * 0.5, 0.05, 0.13) * e
	sk.set_bone_global_pose(_b["DEF-hips"], hips)
	shift = (hips.origin - STAND) * e
	for i in 2:
		var s := "L" if i == 0 else "R"
		var u: int = _b["DEF-thigh." + s]
		var l: int = _b["DEF-shin." + s]
		var f: Transform3D = feet[i]
		var a := sk.get_bone_global_pose(u)
		var pole: Vector3 = (knees[i] as Vector3) - (a.origin + f.origin) * 0.5
		var mid := _knee(a.origin, f.origin, _len["leg1" + s], _len["leg2" + s], pole)
		var hinge := (mid - a.origin).cross(f.origin - mid)
		a.basis = _aim_hinge((_rest[u] as Transform3D).basis, mid - a.origin, hinge)
		sk.set_bone_global_pose(u, a)
		var b := sk.get_bone_global_pose(l)
		b.basis = _aim_hinge((_rest[l] as Transform3D).basis, f.origin - mid, hinge)
		sk.set_bone_global_pose(l, b)
		var now := sk.get_bone_global_pose(_b["DEF-foot." + s])
		now.basis = f.basis
		sk.set_bone_global_pose(_b["DEF-foot." + s], now)
