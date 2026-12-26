class_name HunterPose
extends ClimbPose
## Dáng người phóng lao đè lên animation đứng (chân vẫn đứng yên trên sạp mũi): hai tay theo điểm đặt (IK),
## lưng ngả / chúi (lean), vai vặn (twist), đầu ngoái nhìn (look). Toạ độ theo hệ người: mặt nhìn +Z, tay phải ở -X.

var grip_r := Vector3(-0.3, 1.12, 0.28)
var grip_l := Vector3(0.2, 1.2, 0.4)
var axis_r := Vector3.UP   # hướng cán lao trong tay phải (hệ người): bàn tay nắm vắt ngang cán
var axis_l := Vector3.UP   # như axis_r, cho tay trái
var palm := Vector3.ZERO   # khác 0: lòng bàn tay úp về phía này (hệ người), ví dụ nắm dây từ trên xuống
var left := 0.0          # 0 = tay trái theo animation, 1 = theo grip_l
var lean := 0.0          # rad, dương = chúi tới trước
var twist := 0.0         # rad, âm = vai phải lui về sau
var look := 0.0          # rad, đầu ngoái (dương = sang trái)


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
	var turn := {"DEF-spine.001": twist * 0.25, "DEF-spine.002": twist * 0.35, "DEF-spine.003": twist * 0.4,
		"DEF-neck": look * 0.4 - twist * 0.35, "DEF-head": look * 0.6 - twist * 0.55}
	var bend := {"DEF-spine.001": lean * 0.6, "DEF-spine.002": lean * 0.25, "DEF-spine.003": lean * 0.15,
		"DEF-neck": -lean * 0.4, "DEF-head": -lean * 0.4}
	var prev: Transform3D
	var pname := ""
	for n2: String in ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]:
		var t: Transform3D = orig[n2] if pname == "" else prev * (rel.call(pname, n2) as Transform3D)
		t.basis = Basis(Vector3.UP, float(turn[n2])) * Basis(Vector3.RIGHT, float(bend[n2])) * t.basis
		out[n2] = t
		prev = t
		pname = n2
	var chest: Transform3D = out["DEF-spine.003"]
	var model := get_parent().get_parent() as Node3D     # gốc model
	var inv := sk.global_transform.affine_inverse() * (_human(model)).global_transform
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var clav: Transform3D = chest * (rel.call("DEF-spine.003", "DEF-shoulder." + side) as Transform3D)
		out["DEF-shoulder." + side] = clav
		var ua: Transform3D = clav * (rel.call("DEF-shoulder." + side, "DEF-upper_arm." + side) as Transform3D)
		var fa: Transform3D = ua * (rel.call("DEF-upper_arm." + side, "DEF-forearm." + side) as Transform3D)
		var hd: Transform3D = fa * (rel.call("DEF-forearm." + side, "DEF-hand." + side) as Transform3D)
		var k := 1.0 if side == "R" else left
		if k > 0.001:
			var grip := inv * (grip_r if side == "R" else grip_l)
			# Bàn tay nắm cán: ngón vắt ngang qua cán, lòng bàn tay áp vào cán.
			var ax := (axis_r if side == "R" else axis_l).normalized()
			var fingers := Vector3(-s * 0.55, 0.15, 0.83)
			fingers = (fingers - ax * fingers.dot(ax)).normalized()
			var pm := ax.cross(fingers).normalized()
			if pm.dot(palm if palm != Vector3.ZERO else Vector3(-s, 0.4, -0.3)) < 0.0:
				pm = -pm
			var wrist := grip - fingers * 0.07 - pm * 0.028
			var sp := ua.origin
			var l1: float = _len["arm1" + side]
			var l2: float = _len["arm2" + side]
			var at := hd.origin.lerp(wrist, k)
			var elbow := _knee(sp, at, l1, l2, Vector3(s * 1.0, -0.8, -0.45))
			var hinge := (elbow - sp).cross(at - elbow)
			ua.basis = _aim_hinge((_rest[_b["DEF-upper_arm." + side]] as Transform3D).basis, elbow - sp, hinge)
			fa = _child(ua, "DEF-forearm." + side)
			fa.origin = elbow
			fa.basis = _aim_hinge((_rest[_b["DEF-forearm." + side]] as Transform3D).basis, at - elbow, hinge)
			hd = _child(fa, "DEF-hand." + side)
			hd.origin = elbow + (at - elbow).normalized() * l2
			var hx := pm - fingers * pm.dot(fingers)
			hx = (-hx if side == "R" else hx).normalized()
			hd.basis = Basis(hx, fingers, hx.cross(fingers)).orthonormalized()
		out["DEF-upper_arm." + side] = ua
		out["DEF-forearm." + side] = fa
		out["DEF-hand." + side] = hd
		var palm_w := hd.basis.x * (1.0 if side == "L" else -1.0)
		for f: String in ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]:
			var par := hd
			for i in [1, 2, 3]:
				var fname := "DEF-%s.0%d.%s" % [f, i, side]
				var ft := _child(par, fname)
				var axis := ft.basis.y.cross(palm_w)
				if axis.length() > 1e-4:
					ft.basis = Basis(axis.normalized(), (0.45 if f == "thumb" else 1.05) * k) * ft.basis
				out[fname] = ft
				par = ft
	for n3: String in out:
		sk.set_bone_global_pose(_b[n3], out[n3])


## Node Human chứa bộ xương này.
func _human(n: Node) -> Node3D:
	while n != null and not n is Human:
		n = n.get_parent()
	return n as Node3D
