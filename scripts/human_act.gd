class_name HumanAct
extends RefCounted
## Bộ chạy động tác tay của một người (rút kiếm, nạp đạn, mở rương...): đọc kịch bản khung khoá trong ActDefs, mỗi
## khung hình tính đích cho hai bàn tay theo ĐIỂM TRÊN VẬT rồi giao ActPose giải IK, đè lên animation đang phát.
##
## Khung khoá của tay: [t, khung toạ độ, vị trí lòng bàn tay, hướng ngón, hướng lòng bàn tay, độ nắm, chốt?]
## Khung toạ độ:
##   a  theo animation (không đè)          c / h / H  toạ độ model lúc đứng nghỉ, đi theo ngực / hông / đầu
##   s  toạ độ model                        o  vật ngoài (obj, toạ độ toàn cục)    l  nắp rương (def.lid, toạ độ của nắp)
##   m  kiếm đang cất trong vỏ              p  đang kéo khỏi vỏ: vị trí = phần đã rút 0..1, lưỡi luôn đi qua miệng vỏ
##   w  đặt theo kiếm: ngón = hướng lưỡi, lòng = hướng cạnh sắc (toạ độ ngực)
##   g  súng ở chỗ đeo                      v  đặt theo súng: ngón = hướng nòng, lòng = phía trên súng (toạ độ ngực)
##   G  khẩu súng đang cầm (toạ độ súng)    q  que thông nòng (z dọc que, 0 = đầu loe)

static var NEAR := 24.0            # xa hơn thì đổi vũ khí thẳng, không diễn
const MAX_BUSY := 26          # nhiều người cùng rút kiếm một lúc: ngần này người gần nhất là đủ
const WRIST := 0.072          # cổ tay → giữa lòng bàn tay, dọc ngón
const PALM := 0.028           # xương → mặt lòng bàn tay

static var _busy := {}        # HumanAct đang diễn (đếm)
static var force_near := false    # kiểm thử / phim cắt cảnh: coi như ai cũng ở gần

var human: Human
var rig: ArmsRig
var pose: ActPose
var def := {}                 # động tác đang chạy ({} = không)
var t := 0.0
var speed := 1.0
var paused := false
var obj := Transform3D.IDENTITY     # khung "o"
var look := Vector3.INF             # điểm nhìn (toàn cục)
var sway_on := false                # vỏ kiếm lắc theo bước chạy
var lean := Vector3.ZERO            # [gập, vặn, nghiêng] cộng thêm ngoài động tác (đánh kiếm)
var hips_off := Vector3.ZERO        # dời hông, hai bàn chân giữ chỗ (nhún, dồn trọng tâm)

var follow := 0.0                   # tốc độ bám của lean / hips_off (1/s); 0 = không ai đang dùng

var _w := 0.0                 # trọng số cả động tác (mờ vào / ra)
var _out := {}                # động tác vừa xong đang mờ dần
var _out_t := 0.0
var _out_w := 0.0
var _done := Callable()
var _event := Callable()
var _cancelled := Callable()
var _stow := Transform3D.IDENTITY   # kiếm ở chỗ cất (đã tính lắc)
var _gstow := Transform3D.IDENTITY
var _gun := Transform3D.IDENTITY    # súng khi động tác tự đặt
var _rod := Transform3D.IDENTITY
var _chest := Transform3D.IDENTITY
var _hips := Transform3D.IDENTITY
var _head := Transform3D.IDENTITY
var _c_now := Vector3.ZERO    # trạng thái lắc của vỏ (góc quanh X, quanh Z)
var _c_vel := Vector3.ZERO
var _last_at := Vector3.INF
var _last_v := Vector3.ZERO
var _look_yaw := 0.0
var _look_pitch := 0.0
var _look_w := 0.0
var _lean_now := Vector3.ZERO
var _hips_now := Vector3.ZERO
var _flow := 0.0              # 0..1: đang nằm bơi, vỏ kiếm xuôi theo dòng nước
var _sheath_back := 0.0       # 1 → 0: vỏ trở về chỗ sau khi lưỡi ra khỏi miệng
var _sheath_from := Transform3D.IDENTITY
var _props := {}
var _soft := 0.0              # 1 → 0: vừa đổi động tác giữa chừng, tay đi mượt từ chỗ đang ở chứ không nhảy
var _soft_r := Transform3D.IDENTITY
var _soft_l := Transform3D.IDENTITY
var _hand_r := Transform3D.IDENTITY     # hai bàn tay ở khung hình trước, so với ngực
var _hand_l := Transform3D.IDENTITY
var _solved := false
var _gun_soft := 0.0          # khẩu súng vừa trả về tay phải: trượt nốt về chỗ nắm
var _gun_from := Transform3D.IDENTITY
var mute := false             # tua tới chỗ làm dở: chỉ dựng lại trạng thái, không phát tiếng


func _init(h: Human) -> void:
	human = h
	rig = h.arms()
	pose = ActPose.new()
	pose.act = self
	h.skeleton.add_child(pose)
	pose.setup(h.skeleton)
	pose.active = false
	pose.set_process(false)


static func near(h: Human) -> bool:
	if force_near:
		return true
	if not h.is_inside_tree() or not h.is_visible_in_tree():
		return false
	var cam := h.get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_squared_to(h.global_position) < NEAR * NEAR


static func crowded() -> bool:
	return _busy.size() >= MAX_BUSY


func busy() -> bool:
	return not def.is_empty()


func name() -> String:
	return str(def.get("name", ""))


## Phần đã làm 0..1.
func progress() -> float:
	return clampf(t / float(def.dur), 0.0, 1.0) if busy() else 0.0


func _wake() -> void:
	if not pose.active:
		pose.active = true
		pose.set_process(true)
		_last_at = Vector3.INF
		human.order_modifiers()


## Bắt đầu một động tác. on_event(tên) gọi tại các mốc (tay chạm vật...), on_done lúc xong, on_cancel lúc bị ngắt.
func start(d: Dictionary, on_done := Callable(), on_event := Callable(), on_cancel := Callable()) -> void:
	if busy():
		_close(true)
	if _solved and _out_w > 0.02:
		_soft = 1.0
		_soft_r = _hand_r
		_soft_l = _hand_l
	def = d
	t = 0.0
	speed = 1.0
	paused = false
	_w = 0.0
	_done = on_done
	_event = on_event
	_cancelled = on_cancel
	_busy[self] = true
	_wake()


## Ngắt giữa chừng: tay trả về animation trong blend giây.
func cancel(blend := 0.14) -> void:
	if busy():
		if rig.gun_at == "free":
			regrip()
		def["out"] = blend
		_close(true)


func _close(cut: bool) -> void:
	_out = def
	_out_t = t
	_out_w = _w
	def = {}
	_busy.erase(self)
	drop_props()
	var cb := _cancelled if cut else _done
	var fin: Callable = _out.get("fin", Callable())
	_done = Callable()
	_cancelled = Callable()
	_event = Callable()
	if fin.is_valid():
		fin.call(cut)
	if cb.is_valid():
		cb.call()


## Khẩu súng đang đặt tự do (nạp đạn) về lại tay phải mà không giật: ghi chỗ đang ở rồi trượt về chỗ nắm trong 0,15 s.
func regrip() -> void:
	var hd := human.skeleton.get_bone_global_pose(ActPose.bone(human.skeleton, "DEF-hand.R"))
	_gun_from = hd.affine_inverse() * rig.gun.transform
	_gun_soft = 1.0
	rig.hold_gun("R")
	rig.gun.transform = _gun_from


func forget() -> void:
	_busy.erase(self)


func sway(on: bool) -> void:
	if on != sway_on:
		sway_on = on
		if on:
			_wake()
		else:
			lean = Vector3.ZERO
			hips_off = Vector3.ZERO
			look = Vector3.INF
			follow = 0.0


## Xô người một nhịp rồi tự lò xo về (đỡ đòn, bị đỡ).
func jolt(l: Vector3, hv: Vector3) -> void:
	_lean_now += l
	_hips_now += hv


## Giữ animation gần như đứng lại sec giây rồi trả tốc độ cũ. Đổi sang animation khác trong lúc đó thì thôi.
func hold_anim(sec: float) -> void:
	if _hold_t > 0.0:
		return
	_hold_t = sec
	_hold_v = human.anim.speed_scale
	human.anim.speed_scale = _hold_v * 0.08


var _hold_t := 0.0
var _hold_v := 1.0


func tick(delta: float) -> void:
	if busy():
		_w = move_toward(_w, 1.0, delta / float(def.get("in", 0.08)))
		if not paused:
			var before := t
			var lp: Array = def.get("loop", [])
			t += delta * speed
			if lp.size() == 2 and t > float(lp[1]):
				t = float(lp[0]) + fposmod(t - float(lp[0]), float(lp[1]) - float(lp[0]))
				before = float(lp[0]) - 0.0001
			for e: Array in def.get("ev", []):
				if float(e[0]) > before and float(e[0]) <= t:
					_fire(e[1])
					if not busy():
						break
			if busy() and def.has("tick"):
				(def.tick as Callable).call(t)
			if busy() and lp.is_empty() and t >= float(def.dur):
				t = float(def.dur)
				_close(false)
	if _out_w > 0.0:
		_out_w = move_toward(_out_w, 0.0, delta / maxf(0.01, float(_out.get("out", 0.14))))
		if _out_w <= 0.0:
			_out = {}
	_sheath_back = move_toward(_sheath_back, 0.0, delta / 0.28)
	_soft = move_toward(_soft, 0.0, delta / 0.14)
	if _gun_soft > 0.0:
		_gun_soft = move_toward(_gun_soft, 0.0, delta / 0.15) if rig.gun_at == "R" else 0.0
		if rig.gun_at == "R":
			rig.gun.transform = ArmsRig.gun_in_hand().interpolate_with(_gun_from, _gun_soft * _gun_soft * (3.0 - 2.0 * _gun_soft))
	if _hold_t > 0.0:
		_hold_t -= delta
		if _hold_t <= 0.0 and is_equal_approx(human.anim.speed_scale, _hold_v * 0.08):
			human.anim.speed_scale = _hold_v
	var k := 1.0 - exp(-(follow if follow > 0.0 else 8.0) * delta)
	_lean_now = _lean_now.lerp(lean, k)
	_hips_now = _hips_now.lerp(hips_off, k)
	_tick_look(delta)
	if sway_on:
		_tick_sway(delta)
		_flow = move_toward(_flow, 1.0 if human._cur == Human.A_SWIM else 0.0, delta * 2.5)
	if not busy() and _out_w <= 0.0 and not sway_on and _soft <= 0.0 and _gun_soft <= 0.0 and _look_w < 0.01 and _sheath_back <= 0.0 and _lean_now.length() < 0.005 and _hips_now.length() < 0.002:
		pose.active = false
		pose.set_process(false)


## Nhảy thẳng tới mốc thời gian (động tác do nơi gọi đẩy tiến độ, vd nạp đạn, cạy khoá). Vẫn bắn đủ mốc đi qua.
func seek(to: float) -> void:
	if not busy():
		return
	var before := t
	t = clampf(to, 0.0, float(def.dur))
	for e: Array in def.get("ev", []):
		if float(e[0]) > before and float(e[0]) <= t:
			_fire(e[1])
			if not busy():
				return


func _fire(ev: Variant) -> void:
	if ev is Callable:
		(ev as Callable).call()
	elif _event.is_valid():
		_event.call(ev)


# ---------- Đồ cầm trong lúc diễn ----------

## Đặt một món vào tay (side "L" / "R"); xf so với xương bàn tay. Tự cất khi động tác xong.
func prop(key: String, id: String, side: String, xf: Transform3D) -> Node3D:
	if _props.has(key):
		var old: Node3D = _props[key]
		if is_instance_valid(old):
			old.queue_free()
		_props.erase(key)
	if id == "":
		return null
	var n := Weapons.build_melee(id) if Weapons.MELEE.has(id) else Weapons.build_prop(id)
	n.visibility_range_end = 40.0
	if side in ["L", "R"]:
		rig._attach(side).add_child(n)
	else:
		human.skeleton.add_child(n)
	n.transform = xf
	_props[key] = n
	return n


## Món tì vào mặt (ống nhòm, ống thổi): đặt theo đầu chứ không theo bàn tay, hai tay nắm theo nó. xf: toạ độ model lúc đứng nghỉ.
func prop_head(key: String, id: String, xf: Transform3D) -> void:
	var n := prop(key, id, "", xf)
	if n != null:
		n.set_meta("dau", xf)


func _props_on_head(sk: Skeleton3D) -> void:
	for k: String in _props:
		var n: Variant = _props[k]
		if is_instance_valid(n) and (n as Node).has_meta("dau"):
			var hd := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-head")) * (pose.rest["DEF-head"] as Transform3D).affine_inverse()
			(n as Node3D).transform = hd * ((n as Node).get_meta("dau") as Transform3D)


func drop_props() -> void:
	for k: String in _props:
		if is_instance_valid(_props[k]):
			(_props[k] as Node3D).queue_free()
	_props.clear()


# ---------- Dựng dáng ----------

func _tick_look(delta: float) -> void:
	var on := look != Vector3.INF
	_look_w = move_toward(_look_w, 1.0 if on else 0.0, delta * 3.5)


## Vỏ là con lắc treo ở miệng vỏ: gia tốc của hông đẩy nó đi ngược lại, lò xo kéo về.
func _tick_sway(delta: float) -> void:
	if delta <= 0.0 or not human.is_inside_tree():
		return
	var at := (human.skeleton.global_transform * _stow).origin
	if _last_at == Vector3.INF or at.distance_to(_last_at) > 1.5:
		_last_at = at
		_last_v = Vector3.ZERO
		return
	var vel := (at - _last_at) / delta
	var acc := ((vel - _last_v) / delta).limit_length(60.0)
	_last_at = at
	_last_v = vel
	var la := human.skeleton.global_basis.inverse() * acc
	_c_vel += (Vector3(-la.z, 0.0, la.x) * 0.55 - _c_now * 95.0 - _c_vel * 9.0) * minf(delta, 0.03)
	_c_now += _c_vel * minf(delta, 0.03)
	_c_now = Vector3(clampf(_c_now.x, -0.16, 0.16), 0.0, clampf(_c_now.z, -0.10, 0.14))


func solve(sk: Skeleton3D) -> void:
	var d := def if busy() else _out
	var tt := t if busy() else _out_t
	var w := _w if busy() else _out_w
	w = w * w * (3.0 - 2.0 * w)
	# --- Hông (bàn chân giữ chỗ) ---
	var hv: Vector3 = _hips_now + (_vec(d.get("hips", []), tt) * w if d.has("hips") else Vector3.ZERO)
	if hv.length() > 0.002:
		_shift_hips(sk, hv)
	# --- Thân ---
	var sp := _lean_now
	if d.has("spine"):
		sp += _vec(d.spine, tt) * w
	if sp.length() > 0.002:
		var parts := [0.30, 0.35, 0.35]
		for i in 3:
			var r := Basis(Vector3.UP, sp.y * parts[i]) * Basis(Vector3.RIGHT, sp.x * parts[i]) * Basis(Vector3.BACK, sp.z * parts[i])
			ActPose.turn(sk, ActPose.bone(sk, "DEF-spine.00%d" % (i + 1)), r)
		var nb := Basis(Vector3.UP, -sp.y * 0.38) * Basis(Vector3.RIGHT, -sp.x * 0.30)
		ActPose.turn(sk, ActPose.bone(sk, "DEF-neck"), nb)
		ActPose.turn(sk, ActPose.bone(sk, "DEF-head"), nb)
	if d.has("head"):
		var hd := _vec(d.head, tt) * w
		var half := Basis(Vector3.UP, hd.y * 0.5) * Basis(Vector3.RIGHT, hd.x * 0.5) * Basis(Vector3.BACK, hd.z * 0.5)
		ActPose.turn(sk, ActPose.bone(sk, "DEF-neck"), half)
		ActPose.turn(sk, ActPose.bone(sk, "DEF-head"), half)
	if _look_w > 0.01:
		_apply_look(sk)
	_props_on_head(sk)
	# --- Khung toạ độ ---
	_chest = sk.get_bone_global_pose(ActPose.bone(sk, "DEF-spine.003")) * (pose.rest["DEF-spine.003"] as Transform3D).affine_inverse()
	_hips = sk.get_bone_global_pose(ActPose.bone(sk, "DEF-hips")) * (pose.rest["DEF-hips"] as Transform3D).affine_inverse()
	_head = sk.get_bone_global_pose(ActPose.bone(sk, "DEF-head")) * (pose.rest["DEF-head"] as Transform3D).affine_inverse()
	if rig.b_melee >= 0:
		_stow = sk.get_bone_global_pose(sk.get_bone_parent(rig.b_melee)) * sk.get_bone_rest(rig.b_melee)
		_settle_sheath(sk)
	if rig.b_gun >= 0:
		_gstow = sk.get_bone_global_pose(sk.get_bone_parent(rig.b_gun)) * sk.get_bone_rest(rig.b_gun)
		if str(rig._spec.get("gun_slot", "")).begins_with("lung"):
			_gstow = _lie_on_back(_gstow, _gstow.origin, rig.rest_gun * Vector3(0, 0, 0.55))
			sk.set_bone_global_pose(rig.b_gun, _gstow)
	if d.is_empty() or w <= 0.001:
		_solved = false
		return
	# --- Súng tự đặt (nạp đạn) ---
	if d.has("gun"):
		_gun = _gun_at(sk, d.gun, tt)
		if w < 0.999 and busy():
			_gun = (sk.get_bone_global_pose(ActPose.bone(sk, "DEF-hand.R")) * ArmsRig.gun_in_hand()).interpolate_with(_gun, w)
		if rig.gun_at == "free":
			rig.gun.transform = _gun
	if d.has("rod"):
		_rod = _gun * _rod_at(d, tt)
		var rp: Node3D = _props.get("rod")
		if rp != null and is_instance_valid(rp):
			rp.transform = _rod
	# --- Hai tay: tay phải trước (kiếm kéo vỏ), rồi vỏ, rồi tay trái giữ vỏ ---
	if d.has("R"):
		_hand(sk, "R", d.R, tt, w)
	if d.has("L") and str(d.get("side", "R")) == "L":
		_hand(sk, "L", d.L, tt, w)
	if rig.melee_at == str(d.get("side", "R")) and d.has("pull") and tt >= float(d.pull[0]) and tt <= float(d.pull[1]):
		_sheath_follow(sk)
	if d.has("L") and str(d.get("side", "R")) == "R":
		_hand(sk, "L", d.L, tt, w)
	if _soft > 0.0:
		var e := _soft * _soft * (3.0 - 2.0 * _soft)
		pose.reach(sk, "R", _chest * _soft_r, e, _chest.basis * Vector3(-0.62, -0.78, -0.30))
		pose.reach(sk, "L", _chest * _soft_l, e, _chest.basis * Vector3(0.62, -0.78, -0.30))
	var ci := _chest.affine_inverse()
	_hand_r = ci * sk.get_bone_global_pose(ActPose.bone(sk, "DEF-hand.R"))
	_hand_l = ci * sk.get_bone_global_pose(ActPose.bone(sk, "DEF-hand.L"))
	_solved = true


func _hand(sk: Skeleton3D, s: String, keys: Array, tt: float, w: float) -> void:
	var i := 0
	while i < keys.size() - 1 and tt >= float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[mini(i + 1, keys.size() - 1)]
	var u := 0.0 if a == b else clampf((tt - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
	var fa: String = a[1]
	var fb: String = b[1]
	if fa == "a" and fb == "a":
		return
	var pole := _chest.basis * (Vector3(-0.62, -0.78, -0.30) if s == "R" else Vector3(0.62, -0.78, -0.30))
	if a.size() > 7 or b.size() > 7:
		var pa: Vector3 = a[7] if a.size() > 7 else (Vector3(-0.62, -0.78, -0.30) if s == "R" else Vector3(0.62, -0.78, -0.30))
		var pb: Vector3 = b[7] if b.size() > 7 else (Vector3(-0.62, -0.78, -0.30) if s == "R" else Vector3(0.62, -0.78, -0.30))
		pole = _chest.basis * pa.normalized().lerp(pb.normalized(), u)
	var e := u * u * (3.0 - 2.0 * u)
	if fa == "a":
		var xb := _key(sk, s, b)
		pose.reach(sk, s, xb, w * e, pole)
		pose.curl(sk, s, float(b[5]), w * e)
		return
	if fb == "a":
		var xa := _key(sk, s, a)
		pose.reach(sk, s, xa, w * (1.0 - e), pole)
		pose.curl(sk, s, float(a[5]), w * (1.0 - e))
		return
	if fa == "p" and fb == "p":
		# Trong vỏ: nội suy theo quãng rút, không theo đường thẳng giữa hai tư thế.
		var mid := a.duplicate()
		mid[2] = Vector3(lerpf((a[2] as Vector3).x, (b[2] as Vector3).x, e), 0, 0)
		pose.reach(sk, s, _key(sk, s, mid), w, pole)
		pose.curl(sk, s, 1.0, w)
		return
	var x0 := _key(sk, s, a)
	var x1 := _key(sk, s, b)
	# Đường tay cong mượt qua các khung không "chốt" (Hermite), khung chốt thì dừng hẳn.
	var h := float(b[0]) - float(a[0])
	var m0 := Vector3.ZERO
	var m1 := Vector3.ZERO
	if i > 0 and not bool(a[6]) and str(keys[i - 1][1]) != "a":
		m0 = (x1.origin - _key(sk, s, keys[i - 1]).origin) / maxf(0.001, float(b[0]) - float(keys[i - 1][0])) * h
	if i + 2 < keys.size() and not bool(b[6]) and str(keys[i + 2][1]) != "a":
		m1 = (_key(sk, s, keys[i + 2]).origin - x0.origin) / maxf(0.001, float(keys[i + 2][0]) - float(a[0])) * h
	var u2 := u * u
	var u3 := u2 * u
	var pos := x0.origin * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u) + x1.origin * (-2.0 * u3 + 3.0 * u2) + m1 * (u3 - u2)
	var x := Transform3D(x0.basis.slerp(x1.basis, e), pos)
	pose.reach(sk, s, x, w, pole)
	pose.curl(sk, s, lerpf(float(a[5]), float(b[5]), e), w)


## Khung bàn tay (xương DEF-hand) của một khung khoá, toạ độ model.
func _key(sk: Skeleton3D, s: String, k: Array) -> Transform3D:
	var f: String = k[1]
	var p: Vector3 = k[2]
	match f:
		"m":
			if (k[3] as Vector3) == Vector3.ZERO:
				return _stow * Transform3D(Basis.IDENTITY, p + Vector3(0, 0, _hold())) * ArmsRig.melee_in_hand(s).affine_inverse()
			return _touch(s, _sheath_now(sk), p, k[3], k[4])
		"p":
			return _pull_key(s, p.x)
		"w":
			var wb := _wbasis(_chest.basis * (k[3] as Vector3), -(_chest.basis * (k[4] as Vector3)))
			return Transform3D(wb, _chest * p) * ArmsRig.melee_in_hand(s).affine_inverse()
		"g":
			if (k[3] as Vector3) == Vector3.ZERO:
				return _gstow * Transform3D(Basis.IDENTITY, p) * ArmsRig.gun_in_hand().affine_inverse()
			return _touch(s, _gstow, p, k[3], k[4])
		"v":
			var vb := _wbasis(_chest.basis * (k[3] as Vector3), _chest.basis * (k[4] as Vector3))
			return Transform3D(vb, _chest * p) * ArmsRig.gun_in_hand().affine_inverse()
		"G":
			if (k[3] as Vector3) == Vector3.ZERO:
				return _gun * Transform3D(Basis.IDENTITY, p) * ArmsRig.gun_in_hand().affine_inverse()
			return _touch(s, _gun, p, k[3], k[4])
		"q":
			return _touch(s, _rod, p, k[3], k[4])
		"c":
			return _touch(s, _chest, p, k[3], k[4])
		"h":
			return _touch(s, _hips, p, k[3], k[4])
		"H":
			return _touch(s, _head, p, k[3], k[4])
		"o":
			return _touch(s, sk.global_transform.affine_inverse() * obj, p, k[3], k[4])
		"l":
			var ln: Variant = (def if busy() else _out).get("lid")
			if is_instance_valid(ln):
				return _touch(s, sk.global_transform.affine_inverse() * (ln as Node3D).global_transform, p, k[3], k[4])
	return _touch(s, Transform3D.IDENTITY, p, k[3], k[4])


func _touch(s: String, frame: Transform3D, p: Vector3, fingers: Vector3, palm: Vector3) -> Transform3D:
	var fb := frame.basis.orthonormalized()
	var b := ActPose.hand_basis(s, fb * fingers, fb * palm)
	var pd := b.x * (1.0 if s == "L" else -1.0)
	return Transform3D(b, frame * p - b.y * WRIST - pd * PALM)


static func _wbasis(z: Vector3, y: Vector3) -> Basis:
	z = z.normalized()
	y = (y - z * y.dot(z)).normalized()
	return Basis(y.cross(z), y, z)


# ---------- Rút / tra ----------

func _blade() -> Dictionary:
	return Weapons.BLADE[Weapons.blade_key(human.melee_id, rig._spec.get("slot", "hong"))]


func _hold() -> float:
	return float(_blade().hold)


## Lưỡi đã rút được phần k (0 = nằm trọn trong vỏ, 1 = mũi vừa ra khỏi miệng): bàn tay ở đâu để lưỡi vẫn đi qua miệng vỏ.
func _pull_key(s: String, k: float) -> Transform3D:
	var b := _blade()
	var out: float = b.out
	var hold: float = b.hold
	var mouth := _stow * Vector3(0, 0, float(b.mouth))
	var d0 := -_stow.basis.z * out
	var d1 := (_chest.basis * (def.get("pull_dir", _out.get("pull_dir", Vector3(-0.68, 0.60, 0.42))) as Vector3)).normalized()
	var e := clampf(k, 0.0, 1.0)
	var u := d0.slerp(d1, e * (2.0 - e))
	var dist := absf(float(b.mouth) - hold) + e * absf(float(b.tip) - float(b.mouth)) * float(def.get("pull_max", _out.get("pull_max", 1.0)))
	var p := mouth + u * dist
	var z := -u * out
	var wb := ClimbPose._arc(_stow.basis.z, z) * _stow.basis
	return Transform3D(wb, p) * ArmsRig.melee_in_hand(s).affine_inverse()


func _sheath_now(sk: Skeleton3D) -> Transform3D:
	return sk.get_bone_global_pose(rig.b_melee) if rig.b_melee >= 0 else _stow


## Vỏ ôm theo lưỡi đang trượt trong nó: trục vỏ trùng trục lưỡi, miệng vỏ nằm trên lưỡi.
func _sheath_follow(sk: Skeleton3D) -> void:
	var b := _blade()
	var out: float = b.out
	var h := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-hand." + rig.melee_at))
	var wx := h * ArmsRig.melee_in_hand(rig.melee_at) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -rig.slide))
	var z := wx.basis.z.normalized()
	var mouth := _stow * Vector3(0, 0, float(b.mouth))
	var along := (mouth - wx.origin).dot(z)          # miệng vỏ đang ở chỗ nào trên lưỡi
	var pulled := (along - float(b.mouth)) * out
	var ln := absf(float(b.tip) - float(b.mouth))
	if pulled < 0.0:
		pulled = 0.0
		along = float(b.mouth)
	if pulled > ln:
		return
	var m2 := wx * Vector3(0, 0, along)
	# Lưỡi cong: phần còn trong vỏ khớp lòng vỏ khi vỏ nghiêng thêm một chút.
	var bend := 2.0 * float(b.bow) / (ln * ln) * pulled
	var nb := wx.basis.orthonormalized() * Basis(Vector3.RIGHT, -bend)
	var x := Transform3D(nb, m2 - nb.z * float(b.mouth))
	# Lúc tra vào: vỏ xoay đón lưỡi trong 0,06 s đầu chứ không giật tới.
	var d := def if busy() else _out
	var tt := t if busy() else _out_t
	var u := clampf((tt - float(d.pull[0])) / 0.07, 0.0, 1.0) if pulled > ln * 0.5 and str(d.name) == "sheathe" else 1.0
	_sheath_from = Transform3D.IDENTITY.interpolate_with(_stow.affine_inverse() * x, u)
	_sheath_back = 1.0
	sk.set_bone_global_pose(rig.b_melee, _stow * _sheath_from)


## Vỏ ở chỗ đeo: lắc theo bước, né đùi, từ từ về chỗ sau khi rút. _stow = chỗ cất thật (đích của tay), xương AK-melee =
## vỏ đang thấy (lúc rút thì nghiêng theo lưỡi).
func _settle_sheath(sk: Skeleton3D) -> void:
	var b := _blade()
	var piv := _stow * Vector3(0, 0, float(b.mouth))
	var x := _stow
	if str(rig._spec.get("slot", "hong")) == "hong" and human.melee_id != "dao":
		if sway_on and _c_now.length() > 0.001:
			var r := Basis(Vector3.RIGHT, _c_now.x) * Basis(Vector3.BACK, _c_now.z)
			x = Transform3D(r * x.basis, piv + r * (x.origin - piv))
		if _flow > 0.01:
			# Nằm bơi: nước đẩy vỏ kiếm xuôi theo chân, không chổng lên trời.
			var way := (x * Vector3(0, 0, float(b.tip)) - piv).normalized()
			var leg := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-thigh.L")).origin
			var back := (leg.lerp(sk.get_bone_global_pose(ActPose.bone(sk, "DEF-foot.L")).origin, 0.8) + Vector3(0.12, 0, -0.06) - piv).normalized()
			var turn := ClimbPose._arc(way, way.slerp(back, _flow))
			x = Transform3D(turn * x.basis, piv + turn * (x.origin - piv))
		x = _clear_leg(sk, x, piv, b)
	elif str(rig._spec.get("slot", "")) == "lung":
		x = _lie_on_back(x, piv, rig.rest_melee * Vector3(0, 0, float(b.tip)))
	_stow = x
	if _sheath_back > 0.0:
		var e := _sheath_back * _sheath_back * (3.0 - 2.0 * _sheath_back)
		x = x * Transform3D.IDENTITY.interpolate_with(_sheath_from, e)
	sk.set_bone_global_pose(rig.b_melee, x)


## Đồ đeo chéo lưng buộc ở vai nhưng đầu dưới tựa vào thắt lưng: cúi người thì đầu dưới theo hông, không chổng ra sau.
func _lie_on_back(x: Transform3D, piv: Vector3, low: Vector3) -> Transform3D:
	var at := _chest * low
	var r := ClimbPose._arc(at - piv, at.lerp(_hips * low, 0.62) - piv)
	return Transform3D(r * x.basis, piv + r * (x.origin - piv))


## Đùi trái đưa ra sau / ra ngoài thì gạt vỏ ra, không để vỏ cắm vào chân; quỳ thấp thì mũi vỏ nâng khỏi mặt đất.
func _clear_leg(sk: Skeleton3D, x: Transform3D, piv: Vector3, b: Dictionary) -> Transform3D:
	var end_z: float = b.tip
	var far := x * Vector3(0, 0, end_z)
	var hip := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-thigh.L")).origin
	var knee := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-shin.L")).origin
	var foot := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-foot.L")).origin
	for seg: Array in [[hip, knee, 0.098], [knee, foot, 0.075]]:
		var q := Geometry3D.get_closest_points_between_segments(piv, far, seg[0], seg[1])
		var dlt: Vector3 = q[0] - q[1]
		var need: float = float(seg[2]) - dlt.length()
		# Vỏ phải ở phía ngoài (+X) của chân.
		if dlt.x < 0.0:
			need = float(seg[2]) + absf(dlt.x)
		var arm := (q[0] - piv).length()
		if need > 0.0 and arm > 0.12:
			var a := clampf(need / arm, 0.0, 0.6)
			var r := Basis(Vector3.BACK, a * signf(-(q[0] - piv).y))
			x = Transform3D(r * x.basis, piv + r * (x.origin - piv))
			far = x * Vector3(0, 0, end_z)
	if far.y < 0.05 and piv.y > 0.12:
		var d := far - piv
		var want := Vector3(d.x, 0.05 - piv.y, 0.0)
		var hz := Vector2(d.x, d.z)
		var ln := d.length()
		var h2 := sqrt(maxf(0.0001, ln * ln - want.y * want.y))
		var dir2 := hz.normalized() * h2
		var r2 := ClimbPose._arc(d, Vector3(dir2.x, want.y, dir2.y))
		x = Transform3D(r2 * x.basis, piv + r2 * (x.origin - piv))
	return x


# ---------- Súng tự đặt ----------

## Khung khoá của súng: [t, khung ("R" = trong tay phải theo animation, "c", "h", "g"), chỗ đặt điểm neo, hướng nòng, phía trên,
## điểm neo trên súng (thiếu = chỗ bóp cò)].
func _gun_at(sk: Skeleton3D, keys: Array, tt: float) -> Transform3D:
	var i := 0
	while i < keys.size() - 1 and tt >= float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[mini(i + 1, keys.size() - 1)]
	var x0 := _gun_key(sk, a)
	if a == b:
		return x0
	var u := clampf((tt - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	return x0.interpolate_with(_gun_key(sk, b), u)


func _gun_key(sk: Skeleton3D, k: Array) -> Transform3D:
	match str(k[1]):
		"R":
			return sk.get_bone_global_pose(ActPose.bone(sk, "DEF-hand.R")) * ArmsRig.gun_in_hand()
		"g":
			return _gstow
	var f := _hips if str(k[1]) == "h" else _chest
	# Súng dựng theo người nhưng không lắc theo từng nhịp thở của ngực: chỉ lấy hướng quay ngang.
	var yaw := Basis(Vector3.UP, atan2(f.basis.z.x, f.basis.z.z))
	var b := _wbasis(yaw * (k[3] as Vector3), yaw * (k[4] as Vector3))
	return Transform3D(b, f * (k[2] as Vector3) - (b * (k[5] as Vector3) if k.size() > 5 else Vector3.ZERO))


## Que thông: [t, độ lệch sang trục nòng 0..1, z của đầu loe] theo toạ độ súng.
func _rod_at(d: Dictionary, tt: float) -> Transform3D:
	var v := _vec(d.rod, tt)
	var g: Dictionary = Weapons.GUN_POINTS[human.gun_id]
	return Transform3D(Basis.IDENTITY, Vector3(0, lerpf(g.rod[0], g.bore, v.x), v.y))


# ---------- Khác ----------

## Nội suy mảng [[t, x, y, z], ...].
static func _vec(keys: Array, tt: float) -> Vector3:
	if keys.is_empty():
		return Vector3.ZERO
	var i := 0
	while i < keys.size() - 1 and tt >= float(keys[i + 1][0]):
		i += 1
	var a: Array = keys[i]
	var va := Vector3(a[1], a[2], a[3])
	if i == keys.size() - 1:
		return va
	var b: Array = keys[i + 1]
	var u := clampf((tt - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
	return va.lerp(Vector3(b[1], b[2], b[3]), u * u * (3.0 - 2.0 * u))


func _shift_hips(sk: Skeleton3D, v: Vector3) -> void:
	var fl := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-foot.L"))
	var fr := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-foot.R"))
	var kl := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-shin.L")).origin - sk.get_bone_global_pose(ActPose.bone(sk, "DEF-thigh.L")).origin
	var kr := sk.get_bone_global_pose(ActPose.bone(sk, "DEF-shin.R")).origin - sk.get_bone_global_pose(ActPose.bone(sk, "DEF-thigh.R")).origin
	var hb := ActPose.bone(sk, "DEF-hips")
	var h := sk.get_bone_global_pose(hb)
	h.origin += v
	sk.set_bone_global_pose(hb, h)
	pose.leg(sk, "L", fl, kl + Vector3(0.05, 0, 0.25))
	pose.leg(sk, "R", fr, kr + Vector3(-0.05, 0, 0.25))


func _apply_look(sk: Skeleton3D) -> void:
	if look != Vector3.INF:
		var hb := ActPose.bone(sk, "DEF-head")
		var hp := sk.get_bone_global_pose(hb)
		var fwd := (hp.basis * (pose.rest["DEF-head"] as Transform3D).basis.inverse()) * Vector3(0, 0, 1)
		var to := (sk.global_transform.affine_inverse() * look) - (hp.origin + Vector3(0, 0.10, 0))
		if to.length() > 0.05:
			var yaw := wrapf(atan2(to.x, to.z) - atan2(fwd.x, fwd.z), -PI, PI)
			var pit := atan2(to.y, Vector2(to.x, to.z).length()) - atan2(fwd.y, Vector2(fwd.x, fwd.z).length())
			if absf(yaw) > 1.9:
				yaw = 0.0
				pit = 0.0
			_look_yaw = lerpf(_look_yaw, clampf(yaw, -0.95, 0.95), 0.18)
			_look_pitch = lerpf(_look_pitch, clampf(pit, -0.6, 0.45), 0.18)
	var r := Basis(Vector3.UP, _look_yaw * 0.5 * _look_w) * Basis(Vector3.RIGHT, -_look_pitch * 0.5 * _look_w)
	ActPose.turn(sk, ActPose.bone(sk, "DEF-neck"), r)
	ActPose.turn(sk, ActPose.bone(sk, "DEF-head"), r)
