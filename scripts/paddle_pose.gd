class_name PaddlePose
extends RowPose
## Dáng chèo mái dầm (AH16, thuyền da phương bắc): người ngồi quay mặt về mũi, hai tay nắm mái chèo theo IK với
## hướng bàn tay tuỳ ý (cán đứng, cán ngang, cầm lao, kéo dây). Đè lên animation ngồi / đứng như RowPose.
## Mỗi khung đặt: hand_l / hand_r (điểm nắm, toàn cục), axis_l / axis_r (hướng ngón cái dọc cán, toàn cục),
## fing_l / fing_r (hướng các ngón, toàn cục), lean, twist. use_l / use_r = false thì tay đó theo animation.

var axis_l := Vector3.UP
var axis_r := Vector3.UP
var fing_l := Vector3.FORWARD
var fing_r := Vector3.FORWARD
var use_l := true
var use_r := true
var twist := 0.0              # vặn thân (rad, dương = vai trái đưa tới trước)
var look := 0.0               # quay đầu so với hướng mũi (rad, dương = sang trái)
var vai := {}                 # "L" / "R" -> [khớp vai trong hệ bộ xương, tầm với tới chỗ nắm] của khung vừa tính
var stretch := false          # true: ngồi duỗi thẳng chân dưới sàn xuồng (kayak)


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
	if stretch:
		_long_legs(sk, orig)
	else:
		_legs(sk, orig)
	if not arms:
		return
	var rel := func(parent: String, child: String) -> Transform3D:
		return (orig[parent] as Transform3D).affine_inverse() * (orig[child] as Transform3D)
	var out := {}
	var spine: Transform3D = orig["DEF-spine.001"]
	spine.basis = Basis(Vector3.UP, -twist * 0.35) * Basis(Vector3.RIGHT, lean) * spine.basis
	out["DEF-spine.001"] = spine
	var prev := spine
	var pname := "DEF-spine.001"
	for n2: String in ["DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]:
		var t: Transform3D = prev * (rel.call(pname, n2) as Transform3D)
		if n2 == "DEF-neck":
			t.basis = Basis(Vector3.UP, twist + look) * Basis(Vector3.RIGHT, -lean * 0.6) * t.basis     # mắt nhìn về mũi, hoặc theo `look`
		elif n2 != "DEF-head":
			t.basis = Basis(Vector3.UP, -twist * 0.35) * t.basis
		out[n2] = t
		prev = t
		pname = n2
	var chest: Transform3D = out["DEF-spine.003"]
	var inv := sk.global_transform.affine_inverse()
	for side: String in ["L", "R"]:
		if not (use_l if side == "L" else use_r):
			# Tay thả theo animation, chỉ đi theo thân đã nghiêng.
			var par := chest
			var pn := "DEF-spine.003"
			for n4: String in ["DEF-shoulder.", "DEF-upper_arm.", "DEF-forearm.", "DEF-hand."]:
				var t2: Transform3D = par * (rel.call(pn, n4 + side) as Transform3D)
				out[n4 + side] = t2
				par = t2
				pn = n4 + side
			continue
		var s := 1.0 if side == "L" else -1.0
		var grip := inv * (hand_l if side == "L" else hand_r)
		var up := (inv.basis * (axis_l if side == "L" else axis_r)).normalized()
		var fg := inv.basis * (fing_l if side == "L" else fing_r)
		fg = (fg - up * fg.dot(up)).normalized()
		# Hệ trục bàn tay: x = lòng bàn tay (trái) / mu (phải), y = hướng ngón, z = ngón cái.
		var hb := Basis(fg.cross(up), fg, up).orthonormalized()
		var palm := hb.x * s
		var wrist := grip - fg * 0.075 - palm * 0.035
		var clav: Transform3D = chest * (rel.call("DEF-spine.003", "DEF-shoulder." + side) as Transform3D)
		# Với xa thì vai đưa theo một chút.
		var ua := _child(clav, "DEF-upper_arm." + side)
		var l1: float = _len["arm1" + side]
		var l2: float = _len["arm2" + side]
		vai[side] = [ua.origin, (l1 + l2) * 0.96 + 0.06]
		var far := ua.origin.distance_to(wrist) - (l1 + l2) * 0.96
		if far > 0.0:
			clav.origin += (wrist - ua.origin).normalized() * minf(far, 0.09)
			ua = _child(clav, "DEF-upper_arm." + side)
		out["DEF-shoulder." + side] = clav
		var sp := ua.origin
		var elbow := _knee(sp, wrist, l1, l2, Vector3(s * 0.8, -0.8, -0.35))
		var hinge := (elbow - sp).cross(wrist - elbow)
		ua.basis = _aim_hinge((_rest[_b["DEF-upper_arm." + side]] as Transform3D).basis, elbow - sp, hinge)
		out["DEF-upper_arm." + side] = ua
		var fa := _child(ua, "DEF-forearm." + side)
		fa.origin = elbow
		fa.basis = _aim_hinge((_rest[_b["DEF-forearm." + side]] as Transform3D).basis, wrist - elbow, hinge)
		out["DEF-forearm." + side] = fa
		var hd := _child(fa, "DEF-hand." + side)
		hd.origin = elbow + (wrist - elbow).normalized() * l2
		hd.basis = hb
		out["DEF-hand." + side] = hd
		for f: String in ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]:
			var par2 := hd
			for k in [1, 2, 3]:
				var fname := "DEF-%s.0%d.%s" % [f, k, side]
				var ft := _child(par2, fname)
				var ax := ft.basis.y.cross(palm)
				if ax.length() > 1e-4:
					ft.basis = Basis(ax.normalized(), 0.35 if f == "thumb" else 0.95) * ft.basis
				out[fname] = ft
				par2 = ft
	for n3: String in out:
		sk.set_bone_global_pose(_b[n3], out[n3])


## Kéo một điểm nắm (toàn cục) về trong tầm tay của chính người này: vóc nhỏ, tay ngắn thì cán chèo phải gần người hơn.
func trong_tam(trai: bool, at: Vector3) -> Vector3:
	var v: Array = vai.get("L" if trai else "R", [])
	if v.is_empty():
		return at
	var o: Vector3 = get_skeleton().global_transform * (v[0] as Vector3)
	return o + (at - o).limit_length(float(v[1]))


## Ngồi bệt duỗi chân ra trước dưới mặt sàn kín của xuồng một người.
func _long_legs(sk: Skeleton3D, orig: Dictionary) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var th: Transform3D = orig["DEF-thigh." + side]
		var k1: float = _len["leg1" + side]
		var k2: float = _len["leg2" + side]
		var target := th.origin + Vector3(s * 0.01, -0.05, (k1 + k2) * 0.99)
		var knee := _knee(th.origin, target, k1, k2, Vector3(s * 0.2, 1.0, 0.0))
		var hinge := (knee - th.origin).cross(target - knee)
		th.basis = _aim_hinge((_rest[_b["DEF-thigh." + side]] as Transform3D).basis, knee - th.origin, hinge)
		sk.set_bone_global_pose(_b["DEF-thigh." + side], th)
		var shin := _child(th, "DEF-shin." + side)
		shin.origin = knee
		shin.basis = _aim_hinge((_rest[_b["DEF-shin." + side]] as Transform3D).basis, target - knee, hinge)
		sk.set_bone_global_pose(_b["DEF-shin." + side], shin)
		var foot: Transform3D = orig["DEF-foot." + side]
		var toe: Transform3D = orig["DEF-toe." + side]
		var r := foot.affine_inverse() * toe
		foot.origin = knee + (target - knee).normalized() * k2
		foot.basis = Basis(Vector3.RIGHT, -0.75) * (_rest[_b["DEF-foot." + side]] as Transform3D).basis
		sk.set_bone_global_pose(_b["DEF-foot." + side], foot)
		sk.set_bone_global_pose(_b["DEF-toe." + side], foot * r)
