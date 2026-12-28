class_name UpperBody
extends SkeletonModifier3D
## Trộn thân trên: chân vẫn theo animation đang phát (đi, chạy, cúi), còn cột sống trên, cổ, đầu, vai,
## tay lấy pose cục bộ từ một animation khác (ngắm súng, đỡ kiếm, chém). Gắn làm con của Skeleton3D.
## Thêm xoay cột sống theo hướng ngắm lên / xuống (pitch, rad, dương = ngẩng lên).

const SKEL := "Rig/Skeleton3D:"
## Trọng số theo từng xương: cột sống dưới chỉ lấy một phần để eo xoắn tự nhiên.
const BONES := {
	"DEF-spine.001": 0.5, "DEF-spine.002": 0.8, "DEF-spine.003": 1.0, "DEF-neck": 1.0, "DEF-head": 1.0,
	"DEF-shoulder.L": 1.0, "DEF-upper_arm.L": 1.0, "DEF-forearm.L": 1.0, "DEF-hand.L": 1.0,
	"DEF-shoulder.R": 1.0, "DEF-upper_arm.R": 1.0, "DEF-forearm.R": 1.0, "DEF-hand.R": 1.0,
}
const FINGERS := ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]
## Chia góc ngẩng / cúi cho các đốt cột sống (tổng = 1).
const PITCH_SPLIT := {"DEF-spine.002": 0.35, "DEF-spine.003": 0.45, "DEF-neck": 0.2}

var anim: Animation = null
var time := 0.0
var weight := 0.0
var pitch := 0.0
var low: LowPose = null       # đang khom mà cầm súng: thân trên thẳng y như lúc đứng, không đổ theo xương chậu

var _map: Array = []          # [[bone_idx, rot_track, weight], ...]
var _pitch_bones: Array = []  # [[bone_idx, share], ...]
var _for: Animation = null


func _build_map(sk: Skeleton3D) -> void:
	_map.clear()
	_for = anim
	var names := BONES.duplicate()
	for s: String in ["L", "R"]:
		for f: String in FINGERS:
			for k in [1, 2, 3]:
				names["DEF-%s.0%d.%s" % [f, k, s]] = 1.0
	for n: String in names:
		var bi := sk.find_bone(n)
		if bi < 0:
			continue
		var tr := anim.find_track(NodePath(SKEL + n), Animation.TYPE_ROTATION_3D)
		if tr < 0:
			continue
		_map.append([bi, tr, float(names[n])])
	if _pitch_bones.is_empty():
		for n2: String in PITCH_SPLIT:
			var b2 := sk.find_bone(n2)
			if b2 >= 0:
				_pitch_bones.append([b2, float(PITCH_SPLIT[n2])])


func _process_modification_with_delta(_delta: float) -> void:
	if weight <= 0.001 or anim == null:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	if _for != anim:
		_build_map(sk)
	var w := clampf(weight, 0.0, 1.0)
	var t := clampf(time, 0.0, anim.length)
	for e: Array in _map:
		var bi: int = e[0]
		var q_anim: Quaternion = anim.rotation_track_interpolate(e[1], t)
		var q_cur := sk.get_bone_pose_rotation(bi)
		sk.set_bone_pose_rotation(bi, q_cur.slerp(q_anim, w * float(e[2])))
	if low != null and low.weight > 0.001:
		_stand_up(sk, t, w * smoothstep(0.0, 1.0, low.weight))
	if absf(pitch) > 0.001:
		for e2: Array in _pitch_bones:
			var b: int = e2[0]
			var q := sk.get_bone_pose_rotation(b)
			# Trục X của đốt cha ≈ trục ngang của người: xoay âm là ngả ra sau (ngẩng lên).
			sk.set_bone_pose_rotation(b, Quaternion(Vector3.RIGHT, -pitch * float(e2[1]) * w) * q)


## Hướng (trong hệ model) của đốt sống dưới và các đốt trên lấy đúng theo hoạt cảnh thân trên, thay vì theo xương chậu đang khom.
func _stand_up(sk: Skeleton3D, t: float, w: float) -> void:
	var q := Quaternion.IDENTITY
	for n: String in ["root", "DEF-hips", "DEF-spine.001"]:
		var bi := sk.find_bone(n)
		var tr := anim.find_track(NodePath(SKEL + n), Animation.TYPE_ROTATION_3D)
		q = q * (anim.rotation_track_interpolate(tr, t) if tr >= 0 else sk.get_bone_rest(bi).basis.get_rotation_quaternion())
	var b1 := sk.find_bone("DEF-spine.001")
	var par := sk.get_bone_global_pose(sk.get_bone_parent(b1)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b1, sk.get_bone_pose_rotation(b1).slerp((par.inverse() * q).normalized(), w))
	for n2: String in ["DEF-spine.002", "DEF-spine.003"]:
		var tr2 := anim.find_track(NodePath(SKEL + n2), Animation.TYPE_ROTATION_3D)
		if tr2 >= 0:
			var b2 := sk.find_bone(n2)
			sk.set_bone_pose_rotation(b2, sk.get_bone_pose_rotation(b2).slerp(anim.rotation_track_interpolate(tr2, t), w))
