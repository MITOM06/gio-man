class_name SideStep
extends ClimbPose
## Bước ngang / bước chéo khi mặt phải nhìn một hướng mà chân đi hướng khác (ngắm súng, đỡ kiếm, vừa chém vừa bước). Bộ hoạt
## cảnh chỉ có đi thẳng nên trước đây người lướt ngang như trượt băng. Dáng này xoay hông và hai chân về phía đang đi, quãng
## sải của bàn chân xoay trọn góc (chân chạm đất không trượt), hông chỉ xoay một phần cho đỡ vặn; thân trên giữ nguyên hướng.
## Chạy sau UpperBody, trước AimPose.

const HIP := 0.62            # hông và mũi chân quay chừng này phần góc đi

var want := 0.0              # góc đi so với mặt (rad, dương = sang trái mình); 0 = đi thẳng
var ang := 0.0


func _process_modification_with_delta(delta: float) -> void:
	ang = lerpf(ang, want, 1.0 - exp(-11.0 * delta))
	if absf(ang) < 0.01:
		return
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	var turn := Basis(Vector3.UP, ang * HIP)
	var full := Basis(Vector3.UP, ang)
	var feet: Array = []
	var knees: Array = []
	for s: String in ["L", "R"]:
		feet.append(sk.get_bone_global_pose(_b["DEF-foot." + s]))
		knees.append(sk.get_bone_global_pose(_b["DEF-shin." + s]).origin)
	var spine := sk.get_bone_global_pose(_b["DEF-spine.001"])
	var hips := sk.get_bone_global_pose(_b["DEF-hips"])
	hips.basis = turn * hips.basis
	sk.set_bone_global_pose(_b["DEF-hips"], hips)
	var sp := sk.get_bone_global_pose(_b["DEF-spine.001"])
	sp.basis = spine.basis
	sk.set_bone_global_pose(_b["DEF-spine.001"], sp)
	var mid0 := Vector3(hips.origin.x, 0.0, hips.origin.z)
	for i in 2:
		var s := "L" if i == 0 else "R"
		var u: int = _b["DEF-thigh." + s]
		var l: int = _b["DEF-shin." + s]
		var f: Transform3D = feet[i]
		var stance := Vector3((_rest[_b["DEF-foot." + s]] as Transform3D).origin.x, 0.0, 0.0)
		var off := f.origin - mid0 - stance
		var to := mid0 + turn * stance + full * Vector3(off.x, 0.0, off.z) + Vector3(0.0, f.origin.y, 0.0)
		var a := sk.get_bone_global_pose(u)
		var pole := turn * ((knees[i] as Vector3) - (hips.origin + f.origin) * 0.5)
		pole += turn * Vector3(0.0, 0.0, 0.35)
		var mid := _knee(a.origin, to, _len["leg1" + s], _len["leg2" + s], pole)
		var hinge := (mid - a.origin).cross(to - mid)
		a.basis = _aim_hinge((_rest[u] as Transform3D).basis, mid - a.origin, hinge)
		sk.set_bone_global_pose(u, a)
		var b := sk.get_bone_global_pose(l)
		b.basis = _aim_hinge((_rest[l] as Transform3D).basis, to - mid, hinge)
		sk.set_bone_global_pose(l, b)
		var now := sk.get_bone_global_pose(_b["DEF-foot." + s])
		now.basis = turn * f.basis
		sk.set_bone_global_pose(_b["DEF-foot." + s], now)
