class_name PronePose
extends ClimbPose
## AR3 (29/12): nằm rạp chờ phục kích (không có gì để nấp sau): bụng sát đất, chống hai khuỷu, ngẩng đầu nhìn tới, chân duỗi hơi xoạc.
## Bộ hoạt cảnh không có dáng nằm sấp nên dựng bằng code, đè lên dáng ngồi khom. Gắn cho từng người khi cần, tự nằm xuống / chồm dậy
## theo meta "prone" + "hid" mà crew_orders.gd đặt; không còn nằm thì tự gỡ.

const DOWN_T := 0.75          # giây để nằm xuống
const UP_T := 0.4             # chồm dậy

var who: Fighter
var hip_y := 1.0              # hông, đầu cao hơn chỗ đứng bao nhiêu sau khi dựng dáng (kịch bản thử đọc)
var head_y := 1.7
var tilt := 0.0               # độ dốc của đất dọc thân (rad, dương = đầu cao)


static func lay(f: Fighter, slope: float) -> void:
	f.set_meta("prone", true)
	var p := f.human.skeleton.get_node_or_null("NamRap") as PronePose
	if p == null:
		p = PronePose.new()
		p.name = "NamRap"
		p.who = f
		f.human.skeleton.add_child(p)
	p.tilt = slope


func _process_modification_with_delta(delta: float) -> void:
	var on := is_instance_valid(who) and who.alive and who.has_meta("prone") and who.has_meta("hid") and who.state == "idle"
	weight = move_toward(weight, 1.0 if on else 0.0, delta / (DOWN_T if on else UP_T))
	if weight <= 0.0:
		if not is_instance_valid(who) or not who.has_meta("prone"):
			queue_free()
		return
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	var e := smoothstep(0.0, 1.0, weight)
	var G := Basis(Vector3.RIGHT, -tilt)                    # theo mặt đất
	var flat := G * Basis(Vector3.RIGHT, PI * 0.5)          # đứng → úp mặt, đầu về phía trước
	var t := Time.get_ticks_msec() * 0.001 + float(get_instance_id() % 97)
	var breath := sin(t * 1.5) * 0.015
	_put(sk, "DEF-hips", flat * _r("DEF-hips"), G * Vector3(0, 0.135, -0.12), e)
	var bend := 0.0
	for n: String in ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003"]:
		bend += 0.21
		_turn(sk, n, G * Basis(Vector3.RIGHT, PI * 0.5 - bend - breath) * _r(n), e)
	_turn(sk, "DEF-neck", G * Basis(Vector3.RIGHT, 0.45) * _r("DEF-neck"), e)
	_turn(sk, "DEF-head", G * Basis(Vector3.UP, sin(t * 0.37) * 0.35) * Basis(Vector3.RIGHT, 0.05) * _r("DEF-head"), e)
	hip_y = sk.get_bone_global_pose(_b["DEF-hips"]).origin.y
	head_y = sk.get_bone_global_pose(_b["DEF-head"]).origin.y
	for s: String in ["L", "R"]:
		var sg := 1.0 if s == "L" else -1.0
		# Chân: duỗi sau, hơi xoạc, một gối co ra ngoài; mũi chân duỗi theo ống chân.
		var out := 0.13 if s == "L" else 0.24
		_turn(sk, "DEF-thigh." + s, G * Basis(Vector3.UP, -sg * out) * Basis(Vector3.RIGHT, PI * 0.5) * _r("DEF-thigh." + s), e)
		_turn(sk, "DEF-shin." + s, G * Basis(Vector3.UP, -sg * out * (0.6 if s == "L" else -0.5)) * Basis(Vector3.RIGHT, PI * 0.5 + 0.05) * _r("DEF-shin." + s), e)
		_turn(sk, "DEF-foot." + s, G * Basis(Vector3.UP, -sg * 0.35) * Basis(Vector3.RIGHT, PI * 0.5 + 0.95) * _r("DEF-foot." + s), e)
		# Tay: khuỷu chống đất ngay dưới vai, cẳng tay đặt ra trước, hai bàn tay gần nhau.
		var u: int = _b["DEF-upper_arm." + s]
		var fa: int = _b["DEF-forearm." + s]
		var h: int = _b["DEF-hand." + s]
		var a := sk.get_bone_global_pose(u).origin
		var hand := G * Vector3(sg * 0.09, 0.045, 0.62)
		var mid := _knee(a, hand, _len["arm1" + s], _len["arm2" + s], Vector3(sg * 0.45, -1.0, -0.1))
		var hinge := (mid - a).cross(hand - mid)
		_turn(sk, "DEF-upper_arm." + s, _aim_hinge(_r("DEF-upper_arm." + s), mid - a, hinge), e)
		_turn(sk, "DEF-forearm." + s, _aim_hinge(_r("DEF-forearm." + s), hand - mid, hinge), e)
		var palm := _aim(_r("DEF-hand." + s), (hand - mid) * Vector3(1, 0.0, 1))
		_turn(sk, "DEF-hand." + s, palm, e)


func _r(n: String) -> Basis:
	return (_rest[_b[n]] as Transform3D).basis


func _put(sk: Skeleton3D, n: String, b: Basis, at: Vector3, e: float) -> void:
	var i: int = _b[n]
	var now := sk.get_bone_global_pose(i)
	sk.set_bone_global_pose(i, Transform3D(now.basis.orthonormalized().slerp(b.orthonormalized(), e), now.origin.lerp(at, e)))


func _turn(sk: Skeleton3D, n: String, b: Basis, e: float) -> void:
	var i: int = _b[n]
	var now := sk.get_bone_global_pose(i)
	sk.set_bone_global_pose(i, Transform3D(now.basis.orthonormalized().slerp(b.orthonormalized(), e), now.origin))
