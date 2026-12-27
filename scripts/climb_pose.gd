class_name ClimbPose
extends SkeletonModifier3D
## Dáng leo dựng bằng code, đè lên animation đang phát (bộ animation miễn phí không có leo tường).
## Gắn làm con của Skeleton3D của Human. Hệ toạ độ = hệ của model: mặt nhìn +Z, gốc ở bàn chân.
##
## mode:
##   "wall"  — bám tường leo: tay xen kẽ vươn lên, chân đạp tường. Tường là mặt phẳng z = WALL_Z.
##             Điểm bám của tay ≈ (±0,24 ; 1,86–2,08 ; WALL_Z).
##   "hang"  — treo mép: hai tay bám ở (±0,21 ; HANG_Y ; WALL_Z), chân buông.
## weight: 0..1, trộn giữa animation gốc và dáng leo (Human tự tăng giảm để chuyển mượt).

const WALL_Z := 0.30
const HANG_Y := 2.12

var mode := "wall"
var phase := 0.0
var weight := 0.0
var yank := 0.0         # 0..1: một tay với lên mép túm người rồi giật ra ngoài (scripts/silent_kill.gd)
var yank_side := "R"

var _ready_bones := false
var _b := {}            # tên → chỉ số xương
var _rest := {}         # chỉ số → global rest Transform3D
var _lrest := {}        # chỉ số → local rest Transform3D
var _len := {}          # độ dài các đoạn tay / chân


func _setup() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var names := ["root", "DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]
	for s: String in ["L", "R"]:
		for n: String in ["shoulder", "upper_arm", "forearm", "hand", "thigh", "shin", "foot", "toe"]:
			names.append("DEF-%s.%s" % [n, s])
		for f: String in ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]:
			for k in [1, 2, 3]:
				names.append("DEF-%s.0%d.%s" % [f, k, s])
	for n: String in names:
		var i := sk.find_bone(n)
		if i < 0:
			push_warning("ClimbPose: thiếu xương " + n)  # no-tr
			return
		_b[n] = i
		_rest[i] = sk.get_bone_global_rest(i)
		_lrest[i] = sk.get_bone_rest(i)
	for s2: String in ["L", "R"]:
		var ua: Vector3 = (_rest[_b["DEF-upper_arm." + s2]] as Transform3D).origin
		var fa: Vector3 = (_rest[_b["DEF-forearm." + s2]] as Transform3D).origin
		var ha: Vector3 = (_rest[_b["DEF-hand." + s2]] as Transform3D).origin
		var th: Vector3 = (_rest[_b["DEF-thigh." + s2]] as Transform3D).origin
		var sh: Vector3 = (_rest[_b["DEF-shin." + s2]] as Transform3D).origin
		var ft: Vector3 = (_rest[_b["DEF-foot." + s2]] as Transform3D).origin
		_len["arm1" + s2] = ua.distance_to(fa)
		_len["arm2" + s2] = fa.distance_to(ha)
		_len["leg1" + s2] = th.distance_to(sh)
		_len["leg2" + s2] = sh.distance_to(ft)
	_ready_bones = true


func _process_modification_with_delta(_delta: float) -> void:
	_apply()


# ---------- Toán ----------

## Xoay ngắn nhất đưa vector a về b.
static func _arc(a: Vector3, b: Vector3) -> Basis:
	a = a.normalized()
	b = b.normalized()
	var c := a.cross(b)
	var d := a.dot(b)
	if c.length() < 1e-5:
		if d > 0.0:
			return Basis.IDENTITY
		var ortho := a.cross(Vector3.RIGHT)
		if ortho.length() < 1e-3:
			ortho = a.cross(Vector3.UP)
		return Basis(ortho.normalized(), PI)
	return Basis(c.normalized(), atan2(c.length(), d))


## Basis có trục Y = dir, lấy độ xoắn gần với ref (thường là basis rest đã xoay ngắn nhất).
static func _aim(ref: Basis, dir: Vector3) -> Basis:
	return (_arc(ref.y, dir) * ref).orthonormalized()


## Basis có trục Y = dir và trục X (bản lề gập) gần với hinge.
static func _aim_hinge(ref: Basis, dir: Vector3, hinge: Vector3) -> Basis:
	var y := dir.normalized()
	var x := hinge - y * hinge.dot(y)
	if x.length() < 1e-4:
		return _aim(ref, dir)
	x = x.normalized()
	var aimed := _aim(ref, dir)
	if aimed.x.dot(x) < 0.0:
		x = -x
	var z := x.cross(y)
	return Basis(x, y, z).orthonormalized()


## IK hai đoạn: trả về vị trí khuỷu (hoặc gối).
static func _knee(a: Vector3, t: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := t - a
	var dist := clampf(d.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := d.normalized()
	var cos_a := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist)
	var ang := acos(clampf(cos_a, -1.0, 1.0))
	var p := pole - dir * pole.dot(dir)
	if p.length() < 1e-4:
		p = Vector3.UP - dir * dir.y
	p = p.normalized()
	return a + (dir * cos(ang) + p * sin(ang)) * l1


func _child(parent: Transform3D, name: String) -> Transform3D:
	return parent * (_lrest[_b[name]] as Transform3D)


# ---------- Dựng dáng ----------

func _apply() -> void:
	if weight <= 0.001:
		return
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	var hang := mode == "hang"
	var ph := phase

	# Pose của animation gốc (đọc trước khi ghi) để trộn.
	var orig := {}
	for n: String in _b:
		orig[n] = sk.get_bone_global_pose(_b[n])

	var out := {}
	var root: Transform3D = orig["root"]
	out["root"] = root

	# Thân: hông, cột sống, đầu.
	var lean := 0.0 if hang else 0.02
	var sway := 0.05 * sin(ph) if not hang else 0.0
	if yank > 0.0:
		sway += (0.5 if yank_side == "L" else -0.5) * sin(clampf((yank - 0.25) / 0.75, 0.0, 1.0) * PI)
	var swing := 0.06 * sin(ph * 0.5) if hang else 0.0
	var hip_y := (1.05 + 0.006 * sin(ph * 2.0)) if hang else (1.00 + 0.035 * sin(ph * 2.0))
	# Thân lùi xa tường để đầu và mũ không chạm tường.
	var hip_z := -0.06 if hang else -0.11
	var hips: Transform3D = _rest[_b["DEF-hips"]]
	hips.basis = Basis(Vector3.UP, sway) * Basis(Vector3.RIGHT, lean + swing) * hips.basis
	hips.origin = Vector3(0.0, hip_y, hip_z)
	out["DEF-hips"] = hips
	var prev := hips
	for n2: String in ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]:
		var t := _child(prev, n2)
		var extra := 0.02
		if n2 == "DEF-neck":
			extra = -0.03
		elif n2 == "DEF-head":
			extra = -0.08 if hang else -0.12   # hơi ngẩng (ngẩng nhiều thì vành mũ cắm vào tường)
		var yaw := -sway * 0.4 if n2.begins_with("DEF-spine") else 0.0
		t.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, extra) * t.basis
		out[n2] = t
		prev = t
	var chest: Transform3D = out["DEF-spine.003"]

	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var off := 0.0 if side == "L" else PI
		# ---- Tay ----
		var hand_t: Vector3
		var reach := 0.0
		if hang:
			hand_t = Vector3(s * (0.21 + 0.04 * sin(ph + off)), HANG_Y, WALL_Z - 0.07)
		else:
			var c := sin(ph + off)
			reach = maxf(0.0, cos(ph + off))      # tay đang vươn lên thì rời tường một chút
			hand_t = Vector3(s * 0.24, 1.97 + 0.11 * c, WALL_Z - 0.08 - 0.07 * reach)
		if yank > 0.0 and side == yank_side:
			reach = 1.0 if yank < 0.25 or yank > 0.7 else 0.0
			var up := Vector3(s * 0.30, 2.36, WALL_Z + 0.06)
			var out_p := Vector3(s * 0.66, 1.72, -0.34)
			if yank < 0.3:
				hand_t = hand_t.lerp(up, smoothstep(0.0, 0.3, yank))
			elif yank < 0.65:
				hand_t = up.lerp(out_p, smoothstep(0.3, 0.65, yank)) + Vector3(s * 0.12, 0.10, -0.12) * sin((yank - 0.3) / 0.35 * PI)
			else:
				hand_t = out_p.lerp(hand_t, smoothstep(0.65, 1.0, yank))
		var clav := _child(chest, "DEF-shoulder." + side)
		# Nhún vai lên khi vươn tay.
		clav.basis = Basis(Vector3.BACK, s * 0.32) * clav.basis
		out["DEF-shoulder." + side] = clav
		var ua := _child(clav, "DEF-upper_arm." + side)
		var sp := ua.origin
		var l1: float = _len["arm1" + side]
		var l2: float = _len["arm2" + side]
		var elbow := _knee(sp, hand_t, l1, l2, Vector3(s * 0.7, -1.0, -0.35))
		var hinge := (elbow - sp).cross(hand_t - elbow)
		var ua_rest: Transform3D = _rest[_b["DEF-upper_arm." + side]]
		ua.basis = _aim_hinge(ua_rest.basis, elbow - sp, hinge)
		out["DEF-upper_arm." + side] = ua
		var fa := _child(ua, "DEF-forearm." + side)
		fa.origin = elbow
		var fa_rest: Transform3D = _rest[_b["DEF-forearm." + side]]
		fa.basis = _aim_hinge(fa_rest.basis, hand_t - elbow, hinge)
		out["DEF-forearm." + side] = fa
		var hd := _child(fa, "DEF-hand." + side)
		hd.origin = elbow + (hand_t - elbow).normalized() * l2
		# Bàn tay: ngón chĩa lên và vắt qua mép, lòng bàn tay áp vào tường (+Z).
		var fingers := Vector3(0.0, 0.72, 0.70).normalized()
		var palm := Vector3(0.0, 0.0, 1.0)
		var hx := palm - fingers * palm.dot(fingers)
		hx = (-hx if side == "R" else hx).normalized()
		hd.basis = Basis(hx, fingers, hx.cross(fingers)).orthonormalized()
		out["DEF-hand." + side] = hd
		# Ngón tay co lại nắm (trừ lúc tay đang vươn).
		var curl := (0.25 if reach > 0.5 else 1.0) * (1.15 if hang else 1.0)
		var palm_w := hd.basis.x * (1.0 if side == "L" else -1.0)   # lòng bàn tay (T-pose: úp xuống)
		for f: String in ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]:
			var par := hd
			for k in [1, 2, 3]:
				var fname := "DEF-%s.0%d.%s" % [f, k, side]
				var ft := _child(par, fname)
				var amt := (0.30 if f == "thumb" else 0.62) * curl
				var axis := ft.basis.y.cross(palm_w)
				if axis.length() > 1e-4:
					ft.basis = Basis(axis.normalized(), amt) * ft.basis
				out[fname] = ft
				par = ft

		# ---- Chân ----
		var foot_t: Vector3
		var pole_k: Vector3
		if hang:
			foot_t = Vector3(s * 0.12, 0.24 + 0.05 * sin(ph + off), 0.13)
			pole_k = Vector3(s * 0.2, 0.0, 1.0)
		else:
			var c2 := sin(ph + off + PI)
			var lift := maxf(0.0, cos(ph + off + PI))
			foot_t = Vector3(s * 0.11, 0.47 + 0.17 * c2, WALL_Z - 0.14 - 0.06 * lift)
			pole_k = Vector3(s * 0.16, 0.25, 1.0)     # gối chĩa vào tường, không dạng ra hai bên
		var th := _child(hips, "DEF-thigh." + side)
		var tp := th.origin
		var k1: float = _len["leg1" + side]
		var k2: float = _len["leg2" + side]
		var knee := _knee(tp, foot_t, k1, k2, pole_k)
		var khinge := (knee - tp).cross(foot_t - knee)
		var th_rest: Transform3D = _rest[_b["DEF-thigh." + side]]
		th.basis = _aim_hinge(th_rest.basis, knee - tp, khinge)
		out["DEF-thigh." + side] = th
		var sh := _child(th, "DEF-shin." + side)
		sh.origin = knee
		var sh_rest: Transform3D = _rest[_b["DEF-shin." + side]]
		sh.basis = _aim_hinge(sh_rest.basis, foot_t - knee, khinge)
		out["DEF-shin." + side] = sh
		var fo := _child(sh, "DEF-foot." + side)
		fo.origin = knee + (foot_t - knee).normalized() * k2
		var fo_rest: Transform3D = _rest[_b["DEF-foot." + side]]
		var toe_dir := Vector3(0.0, -0.75, 0.66) if hang else Vector3(0.0, -0.25, 1.0)
		fo.basis = _aim(fo_rest.basis, toe_dir)
		out["DEF-foot." + side] = fo
		out["DEF-toe." + side] = _child(fo, "DEF-toe." + side)

	# Trộn với animation gốc và ghi theo thứ tự cha → con (dict giữ thứ tự chèn).
	var w := clampf(weight, 0.0, 1.0)
	for n3: String in out:
		var a: Transform3D = orig[n3]
		var b: Transform3D = out[n3]
		var r := b if w >= 0.999 else a.interpolate_with(b, w)
		sk.set_bone_global_pose(_b[n3], r)
