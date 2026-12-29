class_name ClimbPose
extends SkeletonModifier3D
## Dáng leo dựng bằng code, đè lên animation đang phát (bộ animation miễn phí không có leo tường).
## Gắn làm con của Skeleton3D của Human. Hệ toạ độ = hệ của model: mặt nhìn +Z, gốc ở bàn chân.
##
## mode:
##   "wall"  — bám tường leo: tay xen kẽ vươn lên, chân đạp tường. Tường là mặt phẳng z = WALL_Z.
##             Điểm bám của tay ≈ (±0,24 ; 1,86–2,08 ; WALL_Z).
##   "hang"  — treo mép: hai tay bám ở (±0,21 ; HANG_Y ; WALL_Z), chân buông.
##   "ladder" — leo thang thật (LadderLine): tay nắm đúng bậc, chân đứng đúng bậc, so le chéo (tay phải + chân trái rồi
##             đổi), mỗi lần đổi chỗ vượt hai bậc. Người đang ở quãng nào thì bậc nào là của tay chân nào đã định sẵn,
##             nên leo nhanh chậm, đổi chiều, dừng lại đều không trượt. Gọi step() mỗi khung.
## weight: 0..1, trộn giữa animation gốc và dáng leo (Human tự tăng giảm để chuyển mượt).

const WALL_Z := 0.30
const HANG_Y := 2.12

var rope_at := Vector3.ZERO         # đang đu dây (mode "hang"): chỗ tay trên nắm và hướng sợi dây (toạ độ model); hướng 0 = không có dây
var rope_dir := Vector3.ZERO
var mode := "wall"
var phase := 0.0
var weight := 0.0
var yank := 0.0         # 0..1: một tay với lên mép túm người rồi giật ra ngoài (scripts/silent_kill.gd)
var yank_side := "R"

# ---- Leo thang ----
const SWING := 0.42           # phần của chu kỳ dành cho lúc đưa tay / chân sang bậc mới
const HAND_X := 0.22
const FOOT_X := 0.12

var line: LadderLine = null
var limbs: Array = []         # [chân trái, chân phải, tay phải, tay trái]: {k, from, t, dur, at, open, vert}
var touch: Array = []        # chỗ tay / chân thật sự chạm sau khi giải IK, hệ model (kịch bản thử đọc)
var gaze := 0.0               # ngước lên (âm) / nhìn xuống chân (dương)
var planted := 0              # số lần chân vừa đặt xuống bậc (nơi gọi lấy để phát tiếng rồi tự về 0)
var _tf := 0.42               # chân đặt lên bậc khi bậc đó cao chừng này so với gốc người
var _hk := 4                  # tay ở trên chân mấy bậc
var _hip := 0.96
var _knob := {}               # điểm chạm trong hệ của xương bàn tay / bàn chân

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


# ---------- Leo thang ----------

## Người đang ở quãng s của thang, đi với tốc độ v (m/s, âm = xuống). to_model: đổi toạ độ của thang sang hệ của Skeleton3D.
var _off := [0.0, 0.0, 0.0, 0.0]  # tay chân cách chỗ bám bao nhiêu trong khung vừa dựng (m)
var _pull := Vector3.ZERO        # người nhoài theo tay đang với (m)


func step(l: LadderLine, s: float, v: float, to_model: Transform3D, delta: float) -> void:
	var fresh := l != line or limbs.is_empty()
	if fresh:
		line = l
		var g := l.gap()
		_tf = clampf(g * 1.05 + 0.02, 0.33, 0.44)
		_hk = int((1.90 - _tf) / g)
		limbs = []
		for i in 4:
			limbs.append({"k": 0, "from": Vector3.ZERO, "t": 1.0, "dur": 0.2, "at": Vector3.ZERO, "open": 0.0, "vert": false})
	var k0 := l.index_at(s + _tf)
	for i in 4:
		var d: Dictionary = limbs[i]
		var hand := i >= 2
		var par := (i % 2) if not hand else ((i % 2) + _hk) % 2
		var x := (k0 + (_hk if hand else 0) - par) * 0.5
		var m := floori(x)
		var f := x - m
		var want: int = d.k
		if fresh:
			want = 2 * m + par + (2 if f > 0.85 else 0)
		elif v > 0.05:
			want = 2 * m + par + (2 if f > 1.0 - SWING else 0)
		elif v < -0.05:
			want = 2 * m + par
		elif f < 0.06 or f > 0.96 or absi(want - 2 * m - par) > 2:
			want = 2 * m + par + (2 if f > 0.85 else 0)      # dừng giữa chừng: không để tay chân với quá tầm
		if want != int(d.k) and not fresh:
			d.k = want
			d.from = d.at
			d.t = 0.0
			d.dur = clampf(SWING * 2.0 * l.gap() / maxf(absf(v), 0.1), 0.13, 0.32)
		elif fresh:
			d.k = want
		var to := _hold_point(i, int(d.k), s)
		if not fresh and float(d.t) >= 1.0 and to.distance_to(d.at) > 0.05:
			# Đổi chỗ bám (bậc trên cùng sang mép sàn): đưa tay qua chứ không nhảy.
			d.from = d.at
			d.t = 0.0
			d.dur = 0.22
		if float(d.t) < 1.0:
			d.t = minf(1.0, float(d.t) + delta / float(d.dur))
			var e := smoothstep(0.0, 1.0, float(d.t))
			var arch := sin(float(d.t) * PI)
			d.at = (d.from as Vector3).lerp(to, e) + l.out * arch * (0.09 if hand else 0.13) + Vector3(0, arch * 0.03, 0)
			d.open = arch
			if float(d.t) >= 1.0 and not hand:
				planted += 1
		else:
			d.at = to
			d.open = 0.0
		d.p = to_model * (d.at as Vector3)
	gaze = move_toward(gaze, -0.20 if v > 0.05 else (0.42 if v < -0.05 else -0.05), delta * 2.0)


## Điểm tay nắm / chân đứng ở bậc k (hệ toạ độ của thang). Dưới bậc cuối là mặt đất, trên bậc đầu là mép sàn.
func _hold_point(i: int, k: int, s: float) -> Vector3:
	var l := line
	var hand := i >= 2
	var up := (l.at(s + 1.0) - l.at(s)).normalized()
	var lat := up.cross(-l.out).normalized()            # +X của người: bên trái
	var sx := 1.0 if i == 0 or i == 3 else -1.0
	var half := l.half_at(k)
	if hand:
		var hx := sx * minf(HAND_X, half - 0.05)
		limbs[i].vert = false
		var last := l.rungs.size() - 1
		if k > last:
			var g := l.gap()
			if (k - last) * g <= l.rail_up + 0.02:
				limbs[i].vert = true
				return l.at_index(last + (k - last) * 0.45) + lat * sx * half      # thanh dọc nắm chỗ nào cũng được: nắm gần hơn cho đỡ với
			var reach := l.frame(s) * Vector3(sx * 0.19, 1.45, 0.02)
			if l.lip != Vector3.INF and reach.distance_to(l.lip + lat * hx) < 0.54:
				return l.lip + lat * hx
			if l.rail_up > 0.1:
				limbs[i].vert = true
				return l.at_index(last + l.rail_up / g) + lat * sx * half
			k = last - ((k - last) % 2)
		k = maxi(k, l.first_hand)
		return l.rungs[k] + lat * hx + l.out * maxf(l.deep - 0.02, 0.0) + Vector3(0, minf(l.rad, 0.02), 0)
	k = mini(k, l.rungs.size() - 1)
	var at := l.at_index(k) + Vector3(0, l.rad, 0)
	if l.ground > -1e8 and at.y < l.ground:
		at = l.at(l.lo()) + l.out * 0.16
		at.y = l.ground
	return at + lat * sx * minf(FOOT_X, half - 0.05)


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
	if mode == "ladder":
		_apply_ladder()
		return
	var sk := get_skeleton()
	var hang := mode == "hang"
	var on_rope := hang and rope_dir != Vector3.ZERO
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
		var rope_b := Basis.IDENTITY
		if on_rope:
			# Đu dây: hai tay nắm chồng lên nhau trên đúng sợi dây.
			var gp := rope_at - (Vector3.ZERO if side == "R" else rope_dir * 0.13)
			var fw := (Vector3(s * -0.10, 0.0, 1.0) - rope_dir * rope_dir.z).normalized()
			var pl := rope_dir.cross(fw) * (-s)
			rope_b = ActPose.hand_basis(side, fw, pl)
			hand_t = gp - rope_b.y * HumanAct.WRIST - rope_b.x * s * HumanAct.PALM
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
		hd.basis = Basis(hx, fingers, hx.cross(fingers)).orthonormalized() if not on_rope else rope_b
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
			if on_rope:         # co gối lên lúc bay qua khoảng hở
				foot_t = Vector3(s * 0.09, 0.40 - 0.07 * s, 0.10 + 0.05 * s)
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


## Các điểm chạm đo lúc đứng nghỉ, đổi về hệ của từng xương: chỗ nắm trong lòng bàn tay, chỗ bậc thang đỡ dưới đế giày.
func _knobs() -> void:
	for s: String in ["L", "R"]:
		var hb: int = _b["DEF-hand." + s]
		var hand := HumanBody.ual_global_rest(hb)
		var g := ArmsRig.MELEE_T
		if s == "L":
			g.x = -g.x
		_knob["hand" + s] = hand.affine_inverse() * g
		var foot: Transform3D = _rest[_b["DEF-foot." + s]]
		var toe: Transform3D = _rest[_b["DEF-toe." + s]]
		_knob["toe" + s] = Vector3(lerpf(foot.origin.x, toe.origin.x, 0.6), 0.0, toe.origin.z)
		_knob["foot" + s] = foot


func _apply_ladder() -> void:
	if line == null or limbs.is_empty():
		return
	if _knob.is_empty():
		_knobs()
	var sk := get_skeleton()
	var orig := {}
	for n: String in _b:
		orig[n] = sk.get_bone_global_pose(_b[n])
	var out := {}
	out["root"] = orig["root"]
	var foot_at: Array = [limbs[0].p, limbs[1].p]
	var hand_at: Array = [limbs[3].p, limbs[2].p]        # 0 = trái, 1 = phải
	# Cổ chân theo bậc: bậc nằm dưới ức bàn chân; vách sát sau bậc thì chỉ đứng được bằng mũi giày.
	var ankles: Array = []
	var foot_b: Array = []
	for i in 2:
		var s := "L" if i == 0 else "R"
		var sx := 1.0 if i == 0 else -1.0
		var rest: Transform3D = _rest[_b["DEF-foot." + s]]
		var knob: Vector3 = _knob["toe" + s]
		knob.z += maxf(0.0, 0.085 - line.back)
		# Chân co cao thì gót hạ, chân duỗi thì gót nhấc.
		var high := clampf(((foot_at[i] as Vector3).y - 0.05) / 0.35, 0.0, 1.0)
		var tilt := Basis(Vector3.UP, sx * 0.10) * Basis(Vector3.RIGHT, lerpf(0.22, -0.10, high) + 0.25 * float(limbs[i].open))
		var b := tilt * rest.basis
		foot_b.append(b)
		ankles.append((foot_at[i] as Vector3) + tilt * (rest.origin - knob))
	# Hông: đẩy lên theo chân trụ, lệch về bên chân trụ, không bao giờ để chân nào phải duỗi quá.
	var legs: float = _len["leg1L"] + _len["leg2L"]
	var weight_l := clampf(0.5 + ((ankles[1] as Vector3).y - (ankles[0] as Vector3).y) * 1.3, 0.0, 1.0)
	var hips: Transform3D = _rest[_b["DEF-hips"]]
	# Chân co cao thì mông lùi ra xa thang, ngực vẫn ngả vào: gối có chỗ gập phía trước, không phải banh ngang.
	var squat := smoothstep(0.08, 0.50, maxf((ankles[0] as Vector3).y, (ankles[1] as Vector3).y))
	var hip_c := Vector3(lerpf(-0.035, 0.035, weight_l), minf(hips.origin.y, 0.99), -0.06 - 0.13 * squat)
	hip_c += _pull
	var roll := (0.5 - weight_l) * 0.14
	var twist := clampf(((hand_at[1] as Vector3).y - (hand_at[0] as Vector3).y) * 0.35, -0.16, 0.16)
	for pass_ in 2:
		for i in 2:
			var j: Vector3 = hip_c + ((_rest[_b["DEF-thigh." + ("L" if i == 0 else "R")]] as Transform3D).origin - hips.origin)
			var a: Vector3 = ankles[i]
			var flat := Vector2(j.x - a.x, j.z - a.z).length()
			var reach := legs * 0.985
			hip_c.y = minf(hip_c.y, a.y + sqrt(maxf(reach * reach - flat * flat, 0.01)) - (j.y - hip_c.y))
	_hip = lerpf(_hip, hip_c.y, 0.5) if absf(_hip - hip_c.y) < 0.25 else hip_c.y
	hip_c.y = minf(_hip, hip_c.y + 0.02)
	hips.basis = Basis(Vector3.UP, twist * 0.5) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, 0.10 + 0.20 * squat) * hips.basis
	hips.origin = hip_c
	out["DEF-hips"] = hips
	var prev := hips
	for n2: String in ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]:
		var t := _child(prev, n2)
		var bend := 0.02
		if n2 == "DEF-neck":
			bend = gaze * 0.4 - 0.05
		elif n2 == "DEF-head":
			bend = gaze * 0.6 - 0.05
		var tw := twist * 0.25 if n2.begins_with("DEF-spine") else -twist * 0.6
		var rl := -roll * 0.33 if n2.begins_with("DEF-spine") else 0.0
		t.basis = Basis(Vector3.UP, tw) * Basis(Vector3.BACK, rl) * Basis(Vector3.RIGHT, bend) * t.basis
		out[n2] = t
		prev = t
	var chest: Transform3D = out["DEF-spine.003"]
	touch.resize(4)
	_pull *= 0.92
	for i in 2:
		var side := "L" if i == 0 else "R"
		var sx := 1.0 if i == 0 else -1.0
		# ---- Tay ----
		var hold: Vector3 = hand_at[i]
		var open: float = limbs[3 if i == 0 else 2].open
		var clav := _child(chest, "DEF-shoulder." + side)
		var lift := clampf((hold.y - clav.origin.y) / 0.45, -0.2, 1.0)
		clav.basis = Basis(Vector3.BACK, sx * 0.34 * lift) * Basis(Vector3.UP, -sx * 0.12) * clav.basis
		out["DEF-shoulder." + side] = clav
		var ua := _child(clav, "DEF-upper_arm." + side)
		var l1: float = _len["arm1" + side]
		var l2: float = _len["arm2" + side]
		var hd_rest := HumanBody.ual_global_rest(_b["DEF-hand." + side])
		var pole := Vector3(sx * 0.55, -1.0, -0.45)
		# Bàn tay nắm đòn ngang: ngón vắt qua phía trên bậc, ngón cái quay vào giữa. Cổ tay ngả theo cẳng tay.
		var fingers := Vector3(0.0, 0.86, 0.51)
		var wrist := Vector3.ZERO
		var hand_b := Basis.IDENTITY
		var elbow := Vector3.ZERO
		var vert: bool = limbs[3 if i == 0 else 2].vert
		if vert:
			fingers = Vector3(0.0, 0.25, 0.97)
			pole = Vector3(sx, -1.0, -0.2)
		for pass_ in 2:
			var palm := Vector3(0.0, -fingers.z, fingers.y)
			var thumb := fingers.cross(palm) * (1.0 if side == "R" else -1.0)
			# Lúc nghỉ (chữ T): ngón chĩa ±X, lòng bàn tay úp xuống, ngón cái ra trước.
			if vert:      # nắm thanh dọc: ngón cái chĩa lên, lòng bàn tay quay vào giữa
				thumb = Vector3(0.0, 0.97, -0.25)
				palm = Vector3(-sx, 0.0, 0.0)
			var turn := Basis(fingers * sx, -palm, thumb).orthonormalized()
			hand_b = turn * hd_rest.basis
			wrist = hold - hand_b * (_knob["hand" + side] as Vector3)
			elbow = _knee(ua.origin, wrist, l1, l2, pole)
			var fore := (wrist - elbow).normalized()
			if not vert:
				fingers = Vector3(0.0, maxf(fore.y, 0.1) + 0.55, maxf(fore.z, 0.0) + 0.35).normalized()
		# Tay với không tới thì cả người nhoài theo (khung sau), không để bàn tay hụt khỏi bậc.
		var far := wrist - ua.origin
		if open < 0.05:
			_pull = (_pull + far.normalized() * maxf(0.0, far.length() - (l1 + l2) * 0.99) * 0.6).limit_length(0.18)
		var hinge := (elbow - ua.origin).cross(wrist - elbow)
		ua.basis = _aim_hinge((_rest[_b["DEF-upper_arm." + side]] as Transform3D).basis, elbow - ua.origin, hinge)
		out["DEF-upper_arm." + side] = ua
		var fa := _child(ua, "DEF-forearm." + side)
		fa.origin = elbow
		fa.basis = _aim_hinge((_rest[_b["DEF-forearm." + side]] as Transform3D).basis, wrist - elbow, hinge)
		out["DEF-forearm." + side] = fa
		var hd := Transform3D(hand_b, elbow + (wrist - elbow).normalized() * l2)
		out["DEF-hand." + side] = hd
		touch[3 if i == 0 else 2] = hd * (_knob["hand" + side] as Vector3)
		_off[3 if i == 0 else 2] = (touch[3 if i == 0 else 2] as Vector3).distance_to(hold)
		var palm_w := -(hand_b * hd_rest.basis.inverse() * Vector3.UP)
		var curl := lerpf(0.95 if line.rad < 0.03 else 0.78, 0.28, open)
		for f: String in ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]:
			var par := hd
			for k in [1, 2, 3]:
				var fname := "DEF-%s.0%d.%s" % [f, k, side]
				var ft := _child(par, fname)
				var axis := ft.basis.y.cross(palm_w)
				if axis.length() > 1e-4:
					ft.basis = Basis(axis.normalized(), curl * (0.45 if f == "thumb" else 1.0)) * ft.basis
				out[fname] = ft
				par = ft
		# ---- Chân ----
		var th := _child(hips, "DEF-thigh." + side)
		var ankle: Vector3 = ankles[i]
		var k1: float = _len["leg1" + side]
		var k2: float = _len["leg2" + side]
		# Gối mở sang bên một chút khi co cao, không húc vào bậc phía trước.
		var knee := _knee(th.origin, ankle, k1, k2, Vector3(sx * 0.22, 0.15, 1.0))
		var room := (line_z() - 0.07) - knee.z
		if room < 0.0:
			var open_k := _knee(th.origin, ankle, k1, k2, Vector3(sx * 0.9, 0.1, 0.85))
			knee = knee.lerp(open_k, clampf(-room / 0.14, 0.0, 1.0))
			knee = th.origin + (knee - th.origin).normalized() * k1
		var kh := (knee - th.origin).cross(ankle - knee)
		th.basis = _aim_hinge((_rest[_b["DEF-thigh." + side]] as Transform3D).basis, knee - th.origin, kh)
		out["DEF-thigh." + side] = th
		var sh := _child(th, "DEF-shin." + side)
		sh.origin = knee
		sh.basis = _aim_hinge((_rest[_b["DEF-shin." + side]] as Transform3D).basis, ankle - knee, kh)
		out["DEF-shin." + side] = sh
		var fo := Transform3D(foot_b[i], knee + (ankle - knee).normalized() * k2)
		out["DEF-foot." + side] = fo
		out["DEF-toe." + side] = _child(fo, "DEF-toe." + side)
		touch[i] = fo.origin + ((foot_at[i] as Vector3) - ankle)
		_off[i] = fo.origin.distance_to(ankle)
	var w := clampf(weight, 0.0, 1.0)
	for n3: String in out:
		var a2: Transform3D = orig[n3]
		var b2: Transform3D = out[n3]
		sk.set_bone_global_pose(_b[n3], b2 if w >= 0.999 else a2.interpolate_with(b2, w))


## Mặt phẳng các bậc trong hệ của model.
func line_z() -> float:
	return LadderLine.REACH_IN + maxf(line.deep - 0.03, 0.0) - line.deep


## Khoảng cách lớn nhất từ tay / chân đang bám tới đúng chỗ nó phải bám (m). which: "tay", "chan".
func gap_of(which: String) -> float:
	var worst := 0.0
	if touch.size() < 4:
		return 9.0
	for i in ([0, 1] if which == "chan" else [2, 3]):
		if float(limbs[i].t) >= 1.0:
			worst = maxf(worst, float(_off[i]))
	return worst
