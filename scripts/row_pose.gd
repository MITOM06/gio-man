class_name RowPose
extends ClimbPose
## Dáng chèo thuyền đè lên animation ngồi: hai tay nắm đúng cán chèo (IK), lưng cúi / ngả theo nhịp.
## Đặt hand_l, hand_r (điểm nắm, toạ độ toàn cục) và lean (rad, dương = cúi tới trước) mỗi khung.

var hand_l := Vector3.ZERO
var hand_r := Vector3.ZERO
var lean := 0.0


func _apply() -> void:
	if weight <= 0.001:
		return
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	var orig := {}
	for n: String in _b:
		orig[n] = sk.get_bone_global_pose(_b[n])
	var rel := func(parent: String, child: String) -> Transform3D:
		return (orig[parent] as Transform3D).affine_inverse() * (orig[child] as Transform3D)

	var out := {}
	var spine: Transform3D = orig["DEF-spine.001"]
	spine.basis = Basis(Vector3.RIGHT, lean) * spine.basis
	out["DEF-spine.001"] = spine
	var prev := spine
	var pname := "DEF-spine.001"
	for n2: String in ["DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]:
		var t: Transform3D = prev * (rel.call(pname, n2) as Transform3D)
		if n2 == "DEF-neck":
			t.basis = Basis(Vector3.RIGHT, -lean * 0.6) * t.basis     # mắt vẫn nhìn ngang
		out[n2] = t
		prev = t
		pname = n2
	var chest: Transform3D = out["DEF-spine.003"]
	var inv := sk.global_transform.affine_inverse()
	var fingers := Vector3(0.0, -0.45, 0.89).normalized()
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var grip := inv * (hand_l if side == "L" else hand_r)
		var wrist := grip - fingers * 0.075 + Vector3(0, 0.035, 0)
		var clav: Transform3D = chest * (rel.call("DEF-spine.003", "DEF-shoulder." + side) as Transform3D)
		out["DEF-shoulder." + side] = clav
		var ua := _child(clav, "DEF-upper_arm." + side)
		var sp := ua.origin
		var l1: float = _len["arm1" + side]
		var l2: float = _len["arm2" + side]
		var elbow := _knee(sp, wrist, l1, l2, Vector3(s * 1.0, -0.7, -0.4))
		var hinge := (elbow - sp).cross(wrist - elbow)
		ua.basis = _aim_hinge((_rest[_b["DEF-upper_arm." + side]] as Transform3D).basis, elbow - sp, hinge)
		out["DEF-upper_arm." + side] = ua
		var fa := _child(ua, "DEF-forearm." + side)
		fa.origin = elbow
		fa.basis = _aim_hinge((_rest[_b["DEF-forearm." + side]] as Transform3D).basis, wrist - elbow, hinge)
		out["DEF-forearm." + side] = fa
		var hd := _child(fa, "DEF-hand." + side)
		hd.origin = elbow + (wrist - elbow).normalized() * l2
		var palm := Vector3.DOWN
		var hx := palm - fingers * palm.dot(fingers)
		hx = (-hx if side == "R" else hx).normalized()
		hd.basis = Basis(hx, fingers, hx.cross(fingers)).orthonormalized()
		out["DEF-hand." + side] = hd
		var palm_w := hd.basis.x * (1.0 if side == "L" else -1.0)
		for f: String in ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]:
			var par := hd
			for k in [1, 2, 3]:
				var fname := "DEF-%s.0%d.%s" % [f, k, side]
				var ft := _child(par, fname)
				var axis := ft.basis.y.cross(palm_w)
				if axis.length() > 1e-4:
					ft.basis = Basis(axis.normalized(), 0.35 if f == "thumb" else 0.85) * ft.basis
				out[fname] = ft
				par = ft
	for n3: String in out:
		sk.set_bone_global_pose(_b[n3], out[n3])
