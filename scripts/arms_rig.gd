class_name ArmsRig
extends RefCounted
## Vũ khí trên một người: chỗ đeo (vỏ, bao, dây), món nào đang ở tay nào. Human giữ một ArmsRig, chỉ dựng khi người đó
## thật sự mang vũ khí. Động tác rút / tra do HumanAct lo; ở xa thì đổi thẳng (hold / stow).
##
## MỌI chỗ đeo nằm trong hai bảng dưới: xương + độ lệch từ khớp xương lúc đứng nghỉ (m, mặt nhìn +Z, trái +X).
## Sau độ lệch, món đồ tự được đẩy theo `push` ra khỏi mặt lưới thân đúng `gap`, nên đổi lưới người khỏi chỉnh lại.

const BELT_Y := 0.075                                  # thắt lưng so với khớp hông
const STRAP_AT := Vector3(-0.012, 0.0, 0.0)            # dây chéo vai phải → hông trái: đi qua đây (so với DEF-spine.003)
const STRAP_N := Vector3(0.86, 0.50, 0.0)              # pháp tuyến mặt phẳng của dây chéo

## at = miệng vỏ; dir = hướng lưỡi (+Z của kiếm); up = sống kiếm (+Y).
const CARRY := {
	"kiem_cong": {"hong": {"bone": "DEF-hips", "at": Vector3(0.165, 0.048, 0.070), "dir": Vector3(0.10, -0.66, -0.74), "up": Vector3(0, 0.78, -0.62), "push": Vector3(1, 0, 0.35), "gap": 0.006}},
	"kiem_dai": {
		"hong": {"bone": "DEF-hips", "at": Vector3(0.165, 0.048, 0.070), "dir": Vector3(0.10, -0.54, -0.84), "up": Vector3(0, 0.82, -0.56), "push": Vector3(1, 0, 0.35), "gap": 0.006},
		"lung": {"bone": "DEF-spine.003", "at": Vector3(-0.155, 0.185, -0.12), "dir": Vector3(0.44, -0.90, 0.0), "up": Vector3(-0.90, -0.44, 0.0), "push": Vector3(0, 0, -1), "gap": 0.006},
	},
	"dao": {"hong": {"bone": "DEF-hips", "at": Vector3(0.045, 0.115, 0.12), "dir": Vector3(0.82, -0.56, 0.0), "up": Vector3(0.56, 0.82, 0.0), "push": Vector3(0.25, 0, 1), "gap": 0.004}},
	"riu": {
		"hong": {"bone": "DEF-hips", "at": Vector3(0.155, 0.075, 0.055), "dir": Vector3(-0.05, 0.98, 0.16), "up": Vector3(-0.10, -0.16, 0.98), "push": Vector3(1, 0, 0.15), "gap": 0.006},
		"lung": {"bone": "DEF-spine.003", "at": Vector3(0.050, -0.130, -0.12), "dir": Vector3(0.44, -0.90, 0.0), "up": Vector3(-0.90, -0.44, 0.0), "push": Vector3(0, 0, -1), "gap": 0.006},
	},
}

## Súng: at = chỗ tay bóp cò.
const GUN_CARRY := {
	"nguc": {"bone": "DEF-spine.002", "at": Vector3(-0.078, 0.165, 0.10), "dir": Vector3(0.48, -0.87, 0.0), "up": Vector3(0.86, 0.50, 0.0), "push": Vector3(0, 0, 1), "gap": 0.003, "strap": true},
	"that_lung": {"bone": "DEF-hips", "at": Vector3(-0.075, 0.155, 0.10), "dir": Vector3(0.36, -0.93, 0.0), "up": Vector3(0.93, 0.36, 0.0), "push": Vector3(-0.15, 0, 1), "gap": 0.003},
	"lung": {"bone": "DEF-spine.003", "at": Vector3(-0.165, 0.145, -0.12), "dir": Vector3(0.42, -0.905, 0.0), "up": Vector3(-0.905, -0.42, 0.0), "push": Vector3(0, 0, -1), "gap": 0.006, "strap": true},
	"lung2": {"bone": "DEF-spine.003", "at": Vector3(-0.060, 0.130, -0.175), "dir": Vector3(0.16, -0.985, 0.0), "up": Vector3(-0.985, -0.16, 0.0), "push": Vector3(0, 0, -1), "gap": 0.038, "strap": true},
}

## Chỗ đeo người chơi tự chọn (mục Vũ khí ở cảng, bảng Cài đặt): loại → [[mã, tên], ...]; mã đầu là mặc định.
const WEAR := {
	"kiem": [["hong", "Bên hông trái"], ["lung", "Chéo sau lưng"]],
	"sung": [["nguc", "Bao trên dây đeo ngực"], ["that_lung", "Giắt thắt lưng"]],
}


static func clean_wear(v: Variant) -> Dictionary:
	var out := {}
	for k: String in WEAR:
		var got := str((v as Dictionary).get(k, "")) if v is Dictionary else ""
		out[k] = WEAR[k][0][0]
		for row: Array in WEAR[k]:
			if row[0] == got:
				out[k] = got
	return out


## Khối bao của từng món để đo chỗ đeo: [đầu, cuối, bán kính] theo toạ độ của món.
const SPAN := {
	"kiem_cong": [[Vector3(0, 0, 0.09), Vector3(0, 0.03, 0.62), 0.012], [Vector3(0, -0.055, 0.06), Vector3(0, 0.040, 0.06), 0.020]],
	"kiem_dai": [[Vector3(0, 0, 0.11), Vector3(0, 0, 0.70), 0.012], [Vector3(0, -0.055, 0.075), Vector3(0, 0.055, 0.075), 0.020]],
	"kiem_ban": [[Vector3(0, 0, 0.11), Vector3(0, 0, 0.70), 0.013], [Vector3(0, -0.070, 0.090), Vector3(0, 0.070, 0.090), 0.022]],
	"dao": [[Vector3(0, 0, -0.06), Vector3(0, 0, 0.32), 0.013]],
	"riu": [[Vector3(0, 0, -0.10), Vector3(0, 0, 0.36), 0.022], [Vector3(0, -0.13, 0.485), Vector3(0, 0.09, 0.485), 0.018]],
	"riu_lung": [[Vector3(0, 0, 0.0), Vector3(0, 0, 0.54), 0.018], [Vector3(0, -0.13, 0.485), Vector3(0, 0.09, 0.485), 0.024]],
	"sung_ngan": [[Vector3(0, 0.055, -0.04), Vector3(0, 0.058, 0.235), 0.024], [Vector3(0, -0.065, -0.02), Vector3(0, 0.05, 0.0), 0.016]],
	"sung_loe": [[Vector3(0, -0.02, -0.32), Vector3(0, 0.06, 0.50), 0.030]],
	"sung_truong": [[Vector3(0, -0.02, -0.32), Vector3(0, 0.06, 0.62), 0.024]],
	"sung_hai_nong": [[Vector3(0, 0.055, -0.04), Vector3(0, 0.058, 0.250), 0.028], [Vector3(0, -0.065, -0.02), Vector3(0, 0.05, 0.0), 0.016]],
	"sung_ky_binh": [[Vector3(0, -0.02, -0.32), Vector3(0, 0.06, 0.60), 0.025]],
}

## Chỗ kiếm nằm trong bàn tay phải (toạ độ tư thế T của bộ xương UAL1 gốc) và bản soi gương cho tay trái.
const MELEE_T := Vector3(-0.805, 1.425, -0.035)

static var _grip_r := Transform3D.IDENTITY
static var _grip_l := Transform3D.IDENTITY
static var _gun_l := Transform3D.IDENTITY
static var _grips_ready := false

var human: Human
var sk: Skeleton3D
var melee: MeshInstance3D
var melee2: MeshInstance3D     # thanh thứ hai của song kiếm: ở tay trái mỗi khi thanh chính ở tay phải
var gun: MeshInstance3D
var gear: MeshInstance3D
var slot := "hong"             # "hong" | "lung": chỗ đeo kiếm dài / rìu
var gun_slot := "nguc"         # súng ngắn: "nguc" | "that_lung"
var carry_gun := true          # false: người này không mang súng (khỏi hiện bao súng)
var melee_at := ""             # "" = đang cất, "R" / "L" = tay nào đang cầm, "free" = động tác tự đặt
var gun_at := ""
var slide := 0.0               # rìu: tay nắm sát đầu lúc rút, rồi trượt về đuôi cán
var b_melee := -1
var b_melee2 := -1
var rest_melee2 := Transform3D.IDENTITY
var b_gun := -1
var rest_melee := Transform3D.IDENTITY      # chỗ cất, toạ độ model lúc đứng nghỉ
var rest_gun := Transform3D.IDENTITY
var gone_gun := false          # món đã rơi mất (người chết): vỏ / bao để trống
var gone_melee := false
var cocked := true
var rod_out := false
var seated := 0.0              # 0 đứng .. 1 ngồi: vỏ kiếm bên hông ngả nằm ngang ra sau, khỏi đâm xuống ghế
var _att := {}
var _spec := {}


func _init(h: Human) -> void:
	human = h
	sk = h.skeleton
	if not _grips_ready:
		_grips_ready = true
		_grip_r = HumanBody.ual_global_rest(sk.find_bone("DEF-hand.R")).affine_inverse() * Transform3D(Basis.IDENTITY, MELEE_T)
		# Tay trái: soi gương qua mặt phẳng YZ của bàn tay, giữ lưỡi về phía ngón cái.
		_grip_l = Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(-_grip_r.origin.x, _grip_r.origin.y, _grip_r.origin.z))
		var g := AimPose.grip_in_hand()
		_gun_l = g


static func melee_in_hand(side := "R") -> Transform3D:
	return _grip_r if side == "R" else _grip_l


static func gun_in_hand() -> Transform3D:
	return AimPose.grip_in_hand()


func _attach(side: String) -> BoneAttachment3D:
	if not _att.has(side):
		var ba := BoneAttachment3D.new()
		ba.bone_name = "DEF-hand." + side
		sk.add_child(ba)
		_att[side] = ba
	return _att[side]


func _bone(name: String, parent: String, rest: Transform3D) -> int:
	var i := sk.find_bone(name)
	if i < 0:
		sk.add_bone(name)
		i = sk.find_bone(name)
	var p := sk.find_bone(parent)
	if sk.get_bone_parent(i) != p:
		sk.set_bone_parent(i, p)
	sk.set_bone_rest(i, sk.get_bone_global_rest(p).affine_inverse() * rest)
	sk.reset_bone_pose(i)
	return i


## Bộ đồ đeo của người mang kiếm melee_id ở chỗ sl, súng gid ("" = không mang) ở chỗ gs.
static func spec_of(melee_id: String, sl: String, gid: String, gs: String) -> Dictionary:
	if not (CARRY[Weapons.base(melee_id)] as Dictionary).has(sl):
		sl = "hong"
	if gid == "":
		gs = ""
	elif bool(Weapons.GUNS[gid].two):
		gs = "lung2" if sl == "lung" else "lung"
	return {"melee": melee_id, "slot": sl, "gun": gid, "gun_slot": gs}


## Dựng / dựng lại đồ đeo theo món đang mang. Gọi thừa không tốn (so với bộ đang có).
func refresh() -> void:
	var want := spec_of(human.melee_id, slot, human.gun_id if carry_gun else "", gun_slot)
	want["body"] = human.body.mesh
	if want == _spec:
		return
	var old := _spec
	_spec = want
	if old.get("melee", "") != human.melee_id or melee == null:
		if melee != null:
			melee.queue_free()
		if melee2 != null:
			melee2.queue_free()
			melee2 = null
		melee = Weapons.build_melee(human.melee_id)
		if Weapons.pair(human.melee_id):
			melee2 = Weapons.build_melee(human.melee_id)
		melee_at = _place_melee(melee_at)
	if gun == null or gun.get_meta("id", "") != human.gun_id:
		if gun != null:
			gun.queue_free()
		gun = Weapons.build_gun(human.gun_id)
		gun.set_meta("id", human.gun_id)
		gun_at = _place_gun(gun_at)
	var g := WornGear.build(human.body.mesh, human.body.skin, sk, want)
	rest_melee = g.melee
	b_melee = _bone(WornGear.B_MELEE, g.melee_bone, rest_melee)
	b_melee2 = -1
	if g.has("melee2"):
		rest_melee2 = g.melee2
		b_melee2 = _bone(WornGear.B_MELEE2, g.melee_bone, rest_melee2)
	if g.has("gun"):
		rest_gun = g.gun
		b_gun = _bone(WornGear.B_GUN, g.gun_bone, rest_gun)
	if gear == null:
		gear = MeshInstance3D.new()
		gear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gear.visibility_range_end = gear_range
		sk.add_child(gear)
		gear.skeleton = NodePath("..")
	gear.mesh = g.mesh
	gear.skin = g.skin
	if seated > 0.0:
		seat(seated)
	_flags()


const SEAT_DIR := Vector3(0.20, -0.06, -0.97)      # hướng vỏ lúc ngồi


## Xoay chỗ cất của vỏ bên hông quanh miệng vỏ (đổi tư thế nghỉ của xương AK-melee nên không tốn gì mỗi khung).
func seat(k: float) -> void:
	seated = k
	if b_melee < 0 or str(_spec.get("slot", "")) != "hong" or not Weapons.base(str(_spec.get("melee", ""))) in ["kiem_cong", "kiem_dai"]:
		return
	_seat_one(b_melee, rest_melee, SEAT_DIR, k)
	if b_melee2 >= 0:
		_seat_one(b_melee2, rest_melee2, SEAT_DIR * Vector3(-1, 1, 1), k)


func _seat_one(bone: int, rest: Transform3D, dir: Vector3, k: float) -> void:
	var turn := Basis(Quaternion.IDENTITY.slerp(Quaternion(rest.basis.z.normalized(), dir.normalized()), k))
	var mouth := rest * Vector3(0, 0, 0.09)
	var r := Transform3D(turn * rest.basis, mouth - turn * rest.basis * Vector3(0, 0, 0.09))
	sk.set_bone_rest(bone, sk.get_bone_global_rest(sk.get_bone_parent(bone)).affine_inverse() * r)
	sk.reset_bone_pose(bone)


## Tầm nhìn thấy đồ đeo (m); Settings chỉnh theo mức đồ hoạ.
static var gear_range := 60.0


func _flags() -> void:
	if gear != null:
		gear.set_instance_shader_parameter("arm", Vector4(1.0, 0.0, 0.0 if melee_at == "" and not gone_melee else 1.0, 0.0 if gun_at == "" and not gone_gun else 1.0))
	if gun != null:
		gun.set_instance_shader_parameter("arm", Vector4(1.0 if cocked else 0.0, 1.0 if rod_out else 0.0, 0.0, 0.0))


func lose(g: bool, m: bool) -> void:
	gone_gun = g
	gone_melee = m
	_flags()


func set_lock(cock: bool, rod: bool) -> void:
	if cock == cocked and rod == rod_out:
		return
	cocked = cock
	rod_out = rod
	_flags()


func _place(node: Node3D, at: String, xf_r: Transform3D, xf_l: Transform3D) -> void:
	var p: Node = _attach(at) if at in ["R", "L"] else (sk as Node)
	if node.get_parent() != p:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		p.add_child(node)
	if at == "R":
		node.transform = xf_r
	elif at == "L":
		node.transform = xf_l
	node.visible = at != ""


func _place_melee(at: String) -> String:
	var s := Transform3D(Basis.IDENTITY, Vector3(0, 0, -slide))
	_place(melee, at, _grip_r * s, _grip_l * s)
	if melee2 != null:
		_place(melee2, "L" if at == "R" else "", _grip_r, _grip_l)
	return at


func _place_gun(at: String) -> String:
	_place(gun, at, AimPose.grip_in_hand(), _gun_l)
	return at


func hold_melee(at: String) -> void:
	if melee == null:
		return
	if at == "":
		slide = 0.0
	else:
		gone_melee = false
	melee_at = _place_melee(at)
	_flags()


func hold_gun(at: String) -> void:
	if gun == null:
		return
	if at != "":
		gone_gun = false
	gun_at = _place_gun(at)
	_flags()


func set_slide(v: float) -> void:
	if v != slide:
		slide = v
		_place_melee(melee_at)
