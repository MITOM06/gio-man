class_name Human
extends Node3D
## Người có tỉ lệ thật: bộ xương + animation của Quaternius Universal Animation Library (CC0), thân có da / mặt /
## mắt / tóc của Quaternius Universal Base Characters (CC0, xem HumanBody). Quần áo rộng: đỉnh thân dời ra dáng vải
## lúc đứng nghỉ (HumanCloth), màu / vùng vải tô bằng shader (shaders/human_body.gdshader); mắt, lông mày, tóc, râu,
## mũ gộp thành một mesh gắn xương đầu.
## Model nhìn về +Z cục bộ.

const SCENE_PATH := "res://assets/ual/AnimationLibrary_Godot_Standard.gltf"

## Tên animation dùng trong game (tên sau khi Godot import).
const A_IDLE := "Idle"
const A_WALK := "Walk"
const A_JOG := "Jog_Fwd"
const A_SPRINT := "Sprint"
const A_CROUCH_IDLE := "Crouch_Idle"
const A_CROUCH_WALK := "Crouch_Fwd"
const A_JUMP_START := "Jump_Start"
const A_JUMP := "Jump"
const A_JUMP_LAND := "Jump_Land"
const A_ROLL := "Roll"
const A_SWORD_IDLE := "Sword_Idle"
const A_SWORD_ATTACK := "Sword_Attack"
const A_PISTOL_IDLE := "Pistol_Idle"
const A_PISTOL_AIM := "Pistol_Aim_Neutral"
const A_PISTOL_SHOOT := "Pistol_Shoot"
const A_PISTOL_RELOAD := "Pistol_Reload"
const A_PUNCH := "Punch_Cross"
const A_HIT := "Hit_Chest"
const A_DEATH := "Death01"
const A_DRIVE := "Driving"
const A_SWIM := "Swim_Fwd"
const A_CLIMB := "Swim_Idle"     # đứng thẳng, hai tay quạt phía trước: dùng tạm làm động tác leo
const A_SIT := "Sitting_Idle"
const A_TALK := "Idle_Talking"
const A_INTERACT := "Interact"
const A_PICKUP := "PickUp_Table"
const A_PUSH := "Push"

## Bộ thứ hai: Quaternius Universal Animation Library 2 (CC0), cùng mannequin nhưng xương đặt tên kiểu Unreal.
## Được đổi tên xương rồi nạp vào AnimationPlayer dưới thư viện "u2".
## Tốc độ mặt đất (m/s) mà bàn chân mỗi animation đi / chạy thật sự bước (đo bằng vận tốc bàn chân lúc chạm đất).
const STRIDE := {A_WALK: 1.12, A_JOG: 5.6, A_SPRINT: 7.0, A_CROUCH_WALK: 0.74, "u2/Walk_Carry": 0.67}
## Đòn chém / ném: thời điểm (giây trong animation) lưỡi kiếm vung tới / tay buông.
const STRIKE := {A_SWORD_ATTACK: 0.39, "u2/Sword_Regular_A": 0.24, "u2/Sword_Regular_B": 0.27, "u2/Sword_Regular_C": 0.66, "u2/OverhandThrow": 0.37}
const UAL2_PATH := "res://assets/ual2/UAL2_Standard.glb"
const A_MANTLE := "u2/ClimbUp_1m"      # đu người qua mép cao ~1 m (tại chỗ, 0,67 s)
const A_NINJA_JUMP := "u2/NinjaJump_Start"
const A_NINJA_AIR := "u2/NinjaJump_Idle_Loop"
const A_NINJA_LAND := "u2/NinjaJump_Land"
const A_RAIL_IDLE := "u2/Idle_Rail_Loop"
const A_CHEST_OPEN := "u2/Chest_Open"
const A_SWORD_A := "u2/Sword_Regular_A"
const A_SWORD_B := "u2/Sword_Regular_B"
const A_SWORD_C := "u2/Sword_Regular_C"
const A_SWORD_BLOCK := "u2/Sword_Block"
const A_KNOCKBACK := "u2/Hit_Knockback"

## Tên xương UAL2 → UAL1 (Rigify). Xương *_leaf không có bên UAL1 nên bỏ.
const UAL2_BONES := {
	"root": "root", "pelvis": "DEF-hips", "spine_01": "DEF-spine.001", "spine_02": "DEF-spine.002",
	"spine_03": "DEF-spine.003", "neck_01": "DEF-neck", "Head": "DEF-head",
	"clavicle_l": "DEF-shoulder.L", "upperarm_l": "DEF-upper_arm.L", "lowerarm_l": "DEF-forearm.L", "hand_l": "DEF-hand.L",
	"clavicle_r": "DEF-shoulder.R", "upperarm_r": "DEF-upper_arm.R", "lowerarm_r": "DEF-forearm.R", "hand_r": "DEF-hand.R",
	"thigh_l": "DEF-thigh.L", "calf_l": "DEF-shin.L", "foot_l": "DEF-foot.L", "ball_l": "DEF-toe.L",
	"thigh_r": "DEF-thigh.R", "calf_r": "DEF-shin.R", "foot_r": "DEF-foot.R", "ball_r": "DEF-toe.R",
}

const SKINS := [Color(0.93, 0.76, 0.62), Color(0.85, 0.65, 0.48), Color(0.72, 0.52, 0.36), Color(0.52, 0.36, 0.25), Color(0.38, 0.26, 0.19)]
## Tông da trên texture UBC: [texture tối?, hệ số nhân] theo chỉ số SKINS.
const SKIN_TONES := [[false, Color(1.04, 1.0, 0.97)], [false, Color(0.96, 0.90, 0.84)], [false, Color(0.84, 0.74, 0.64)], [true, Color(1.06, 1.02, 0.98)], [true, Color(0.84, 0.80, 0.78)]]
const HAIRS := [Color(0.10, 0.08, 0.07), Color(0.25, 0.16, 0.09), Color(0.45, 0.30, 0.15), Color(0.62, 0.60, 0.58), Color(0.55, 0.20, 0.10)]
## Tỉ lệ nữ theo trang phục (dân thị trấn). Thuỷ thủ, hải tặc, lính: nam.
const FEMALE_CHANCE := {"villager": 0.5, "tavern": 0.5, "merchant": 0.3}
## Nữ (AH15): áo sơ mi vải lanh, áo chẽn (bodice) màu, quần vải nâu / lam / rêu.
const FEMALE_SHIRTS := [Color(0.92, 0.90, 0.83), Color(0.88, 0.84, 0.74), Color(0.80, 0.84, 0.88), Color(0.86, 0.76, 0.66), Color(0.72, 0.76, 0.66), Color(0.90, 0.86, 0.70)]
const FEMALE_TROUSERS := [Color(0.34, 0.24, 0.17), Color(0.25, 0.27, 0.31), Color(0.32, 0.32, 0.22), Color(0.44, 0.34, 0.24)]
const FEMALE_BODICES := [Color(0.40, 0.14, 0.13), Color(0.20, 0.30, 0.24), Color(0.20, 0.24, 0.38), Color(0.36, 0.24, 0.15)]
## Dải ruy băng quanh mũ rơm.
const STRAW_BANDS := [Color(0.46, 0.12, 0.11), Color(0.14, 0.20, 0.34), Color(0.20, 0.13, 0.09), Color(0.20, 0.30, 0.20)]

## Trang phục mẫu. hat: none | tricorn | bandana | straw.
const OUTFITS := {
	"player": {"shirt": Color(0.90, 0.88, 0.80), "vest": Color(0.16, 0.20, 0.30), "sash": Color(0.62, 0.10, 0.10), "trousers": Color(0.20, 0.17, 0.15), "boots": Color(0.13, 0.09, 0.06), "tall_boots": true, "sleeves": true, "hat": "tricorn", "hat_color": Color(0.10, 0.09, 0.09), "trim": Color(0.72, 0.56, 0.22), "skin": 1, "hair": 1, "beard": false, "hair_style": "parted", "female": false},
	"sailor": {"shirt": Color(0.85, 0.84, 0.78), "vest": null, "sash": Color(0.20, 0.30, 0.50), "trousers": Color(0.30, 0.34, 0.42), "boots": Color(0.16, 0.11, 0.07), "tall_boots": false, "sleeves": false, "hat": "bandana", "hat_color": Color(0.65, 0.12, 0.10)},
	"pirate": {"shirt": Color(0.28, 0.24, 0.22), "vest": Color(0.36, 0.08, 0.08), "sash": Color(0.10, 0.10, 0.10), "trousers": Color(0.14, 0.13, 0.12), "boots": Color(0.10, 0.08, 0.06), "tall_boots": true, "sleeves": false, "hat": "bandana", "hat_color": Color(0.08, 0.08, 0.08)},
	"pirate_captain": {"shirt": Color(0.20, 0.18, 0.18), "vest": Color(0.45, 0.06, 0.06), "sash": Color(0.75, 0.60, 0.20), "trousers": Color(0.10, 0.10, 0.10), "boots": Color(0.08, 0.06, 0.05), "tall_boots": true, "sleeves": true, "hat": "tricorn", "hat_color": Color(0.05, 0.05, 0.05), "trim": Color(0.72, 0.56, 0.22), "beard": true},
	"guard": {"shirt": Color(0.16, 0.26, 0.52), "vest": Color(0.90, 0.88, 0.82), "sash": Color(0.85, 0.80, 0.70), "trousers": Color(0.88, 0.86, 0.80), "boots": Color(0.08, 0.07, 0.06), "tall_boots": true, "sleeves": true, "hat": "tricorn", "hat_color": Color(0.08, 0.08, 0.10)},
	"merchant": {"shirt": Color(0.86, 0.82, 0.70), "vest": Color(0.25, 0.40, 0.30), "sash": Color(0.50, 0.38, 0.20), "trousers": Color(0.35, 0.28, 0.20), "boots": Color(0.20, 0.14, 0.09), "tall_boots": false, "sleeves": true, "hat": "straw", "hat_color": Color(0.80, 0.70, 0.42)},
	"shipwright": {"shirt": Color(0.70, 0.62, 0.48), "vest": Color(0.36, 0.25, 0.16), "sash": Color(0.25, 0.18, 0.12), "trousers": Color(0.30, 0.26, 0.22), "boots": Color(0.18, 0.12, 0.08), "tall_boots": false, "sleeves": false, "hat": "none", "beard": true},
	"tavern": {"shirt": Color(0.88, 0.86, 0.80), "vest": Color(0.42, 0.14, 0.14), "sash": Color(0.85, 0.82, 0.74), "trousers": Color(0.22, 0.20, 0.20), "boots": Color(0.14, 0.10, 0.07), "tall_boots": false, "sleeves": true, "hat": "none"},
	"villager": {"shirt": Color(0.80, 0.74, 0.60), "vest": null, "sash": Color(0.50, 0.30, 0.18), "trousers": Color(0.38, 0.30, 0.22), "boots": Color(0.22, 0.15, 0.10), "tall_boots": false, "sleeves": true, "hat": "straw", "hat_color": Color(0.82, 0.72, 0.45)},
	# Bộ tộc Sao Bắc (AH16): áo da lông dài có mũ trùm; màu và kiểu khác nhau, xem HumanFur.VARIANTS.
	"north": {"shirt": Color(0.55, 0.41, 0.27), "vest": Color(0.86, 0.82, 0.74), "sash": Color(0.26, 0.15, 0.10), "trousers": Color(0.42, 0.33, 0.25), "boots": Color(0.50, 0.40, 0.30), "tall_boots": true, "sleeves": true, "hat": "none", "open_neck": false, "sash_on": false, "hair_style": "none", "fur": {"hood": "len", "yoke": 1.0, "furry": 0.0}},
}

static var _scene: PackedScene
static var _mats := {}
static var _ual2_lib: AnimationLibrary

var outfit: Dictionary = {}
var skeleton: Skeleton3D
var anim: AnimationPlayer
var body: MeshInstance3D
var weapon := "none"
var melee_id := "kiem_cong"
var gun_id := "sung_ngan"
var rig: ArmsRig               # vũ khí đeo trên người và trên tay (null = người này không mang gì)
var act: HumanAct              # động tác tay đang diễn (null = chưa từng cần)
var carry := "hong"            # chỗ đeo kiếm dài / rìu: "hong" | "lung"
var pistol_at := "nguc"        # chỗ đeo súng ngắn: "nguc" | "that_lung"
var show_gun := true           # false: không mang súng (khỏi hiện bao súng)
var _aim: AimPose
var _cur := ""
var _wound := 0.0
var _model: Node3D          # gốc model (xương, da, đầu, đồ cầm): nghiêng để giữ thăng bằng
var _leaning := false
var manual := false      # true = world._tick_humans đẩy hoạt cảnh (thưa dần theo khoảng cách)
var tick_every := 1
var phase := randi() % 4
var acc := 0.0
var _climb: ClimbPose
var _climb_mode := ""
var _climb_target := 0.0
var _upper: UpperBody
var _helm: HelmPose
var _upper_name := ""
var _upper_target := 0.0
var _upper_auto := true       # tự chạy thời gian (lặp) hay nơi gọi đặt thời điểm
var _upper_touch := 0         # lần cuối nơi gọi giữ thân trên (ms); quá lâu không giữ thì tự tắt


## Tạo người theo tên trang phục (hoặc dict). seed_v khác nhau cho da/tóc/màu áo khác nhau.
## female: -1 = theo tỉ lệ của trang phục, 0 = nam, 1 = nữ.
static func create(outfit_name: Variant, seed_v := -1, female := -1) -> Human:
	var h := Human.new()
	var o := resolve_outfit(outfit_name, seed_v, female)
	h._build(o)
	return h


static func resolve_outfit(outfit_name: Variant, seed_v := -1, female := -1) -> Dictionary:
	var o: Dictionary
	if outfit_name is Dictionary:
		o = (outfit_name as Dictionary).duplicate()
	else:
		o = (OUTFITS.get(str(outfit_name), OUTFITS["villager"]) as Dictionary).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v if seed_v >= 0 else randi()
	if female >= 0:
		o["female"] = female == 1
	elif not o.has("female"):
		o["female"] = outfit_name is String and rng.randf() < float(FEMALE_CHANCE.get(outfit_name, 0.0))
	var fem: bool = o["female"]
	if not o.has("skin"):
		o["skin"] = rng.randi() % SKINS.size()
	if not o.has("hair"):
		# Phần lớn tóc đen / nâu sẫm.
		o["hair"] = rng.randi() % HAIRS.size() if rng.randf() < 0.45 else rng.randi() % 2
	if not o.has("beard"):
		o["beard"] = rng.randf() < 0.35
	if fem:
		o["beard"] = false
	if not o.has("hair_style"):
		var styles: Array = HumanBody.HAIR_STYLES["f" if fem else "m"]
		o["hair_style"] = styles[rng.randi() % styles.size()]
	if fem and outfit_name is String and FEMALE_CHANCE.has(outfit_name):
		# Sơ mi tay dài sơ vin trong áo chẽn, có thắt lưng; quán rượu và lái buôn giữ màu áo ghi-lê của mình.
		o["shirt"] = FEMALE_SHIRTS[rng.randi() % FEMALE_SHIRTS.size()]
		o["trousers"] = FEMALE_TROUSERS[rng.randi() % FEMALE_TROUSERS.size()]
		if o.get("vest") == null and rng.randf() < 0.7:
			o["vest"] = FEMALE_BODICES[rng.randi() % FEMALE_BODICES.size()]
		o["sash"] = Color(0.26, 0.17, 0.10)
		o["sleeves"] = true
		o["tall_boots"] = false
		o["boots"] = Color(0.24, 0.17, 0.11)
	if seed_v >= 0 or not (outfit_name is String and outfit_name == "player"):
		# Lệch màu áo một chút để đám đông không giống hệt nhau.
		var shirt: Color = o["shirt"]
		o["shirt"] = shirt.lerp(Color(rng.randf(), rng.randf(), rng.randf()), 0.10)
	return o


static func flat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [c.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


func _build(o: Dictionary) -> void:
	add_to_group("humans")
	outfit = o
	if _scene == null:
		_scene = load(SCENE_PATH)
	var inst := _scene.instantiate()
	add_child(inst)
	_model = inst as Node3D
	skeleton = inst.find_child("Skeleton3D", true, false) as Skeleton3D
	anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	body = inst.find_child("Mannequin", true, false) as MeshInstance3D
	_dress()
	for n: String in [A_SWORD_IDLE, A_PISTOL_AIM]:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var lib := _ual2_library()
	if lib != null and not anim.has_animation_library("u2"):
		anim.add_animation_library("u2", lib)
	_build_head()
	play(A_IDLE, 0.0)
	set_process(false)   # chỉ bật khi đang chuyển vào / ra dáng leo


func female() -> bool:
	return bool(outfit.get("female", false))


## Thân UBC: dời khớp xương theo giới, gắn mesh da, đặt màu quần áo riêng người này.
func _dress() -> void:
	var g := "f" if female() else "m"
	var d := HumanBody.data(g, skeleton)
	HumanBody.apply(skeleton, d)
	anim.clear_caches()
	var vest_v: Variant = outfit.get("vest")
	# Cổ áo hở chữ V cho nam không mặc ghi-lê; nữ cổ tròn.
	var open_neck: bool = outfit.get("open_neck", vest_v == null and outfit.get("hat") != "tricorn" and not female())
	var sash: bool = outfit.get("sash_on", true)
	var sleeves: bool = outfit.get("sleeves", true)
	var tall: bool = outfit.get("tall_boots", false)
	body.mesh = HumanBody.body_mesh(d, {"sleeves": sleeves, "boots": tall, "neck": open_neck, "sash": sash})
	body.skin = d["skin"]
	var tone: Array = SKIN_TONES[int(outfit["skin"]) % SKIN_TONES.size()]
	body.material_override = (d["mats"] as Array)[1 if tone[0] else 0]
	var lin := func(c: Color) -> Vector3:
		var l := c.srgb_to_linear()
		return Vector3(l.r, l.g, l.b)
	var shirt: Color = outfit["shirt"]
	var vest: Variant = outfit.get("vest")
	body.set_instance_shader_parameter("c_shirt", lin.call(shirt))
	if vest != null:
		var lv: Vector3 = lin.call(vest)
		body.set_instance_shader_parameter("c_vest", Vector4(lv.x, lv.y, lv.z, 1.0))
	else:
		body.set_instance_shader_parameter("c_vest", Vector4.ZERO)
	body.set_instance_shader_parameter("c_sash", lin.call(outfit["sash"]))
	body.set_instance_shader_parameter("c_trousers", lin.call(outfit["trousers"]))
	body.set_instance_shader_parameter("c_boots", lin.call(outfit["boots"]))
	var m: Color = tone[1]
	body.set_instance_shader_parameter("skin_mul", Vector3(m.r, m.g, m.b))
	body.set_instance_shader_parameter("cut", Vector4(1.0 if sleeves else 0.0, 1.0 if tall else 0.0,
		1.0 if open_neck else 0.0, 1.0 if sash else 0.0))
	if outfit.has("fur"):
		HumanFur.dress(self, d)      # áo da lông của bộ tộc phương bắc (scripts/human_fur.gd)


## Nút gắn vào xương nhưng dùng toạ độ model lúc đứng nghỉ (T-pose) cho dễ đặt đồ.
## Mặc định theo bộ xương UAL1 gốc (vũ khí đo theo đó); ubc = true thì theo khớp đã dời (mắt, tóc UBC).
func _holder(bone: String, ubc := false) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	var h := Node3D.new()
	var bi := skeleton.find_bone(bone)
	h.transform = (skeleton.get_bone_global_rest(bi) if ubc else HumanBody.ual_global_rest(bi)).affine_inverse()
	ba.add_child(h)
	return h


static func _mesh_node(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _cyl(r0: float, r1: float, h: float, seg := 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = r0
	m.top_radius = r1
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func _boxm(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static var _head_cache := {}


## Mesh gộp trên đầu: mắt, lông mày, tóc, râu (UBC) + mũ / khăn → MỘT mesh, một draw call, không đổ bóng
## (thân đã đổ bóng cả đầu). Cùng giới / tóc / mũ thì dùng lại mesh đã gộp.
func _build_head() -> void:
	var g := "f" if female() else "m"
	var d := HumanBody.data(g, skeleton)
	var hat := str(outfit.get("hat", "none"))
	var style := str(outfit.get("hair_style", "none"))
	if hat == "straw" and style == "buns":
		style = "long"        # búi tóc đâm qua vành mũ rơm
	var beard := bool(outfit.get("beard", false)) and g == "m"
	var key := var_to_str([g, style, beard, int(outfit["hair"]) % HAIRS.size(), hat, outfit.get("hat_color"), outfit.get("trim")]).md5_text()
	var merged: ArrayMesh = _head_cache.get(key, null)
	if merged == null:
		var parts: Dictionary = d["parts"]
		var hair: Color = HAIRS[int(outfit["hair"]) % HAIRS.size()]
		var hb := HumanBody.HeadBuilder.new()
		hb.add_part(parts["eyes"], Color.WHITE, 0.2)
		hb.add_part(parts["brows"], hair.darkened(0.25), 0.8)
		var hc: Color = outfit.get("hat_color", Color(0.1, 0.1, 0.1))
		var top: float = d["top"]
		var hair_part: Variant = parts.get(style)
		if hair_part != null:
			top = maxf(top, ((hair_part as Dictionary)["aabb"] as AABB).end.y - 0.012)
		if hat == "bandana":
			# Khăn trùm: dáng tóc cạo sát phồng ra vài mm, tô màu khăn; nút buộc sau gáy.
			var cap: Dictionary = parts["buzzed" if g == "m" else "buzzed_f"]
			hb.add_part(cap, hc, 0.9, Transform3D.IDENTITY, HumanBody.K_FLAT, 0.007 if g == "m" else 0.012)
			if g == "f" and hair_part != null:
				hb.add_part(hair_part, hair, 0.7)
			var cb: AABB = cap["aabb"]
			var knot := Transform3D(Basis.from_euler(Vector3(0.4, 0.3, 0)), Vector3(0.02, cb.position.y + 0.06, cb.position.z - 0.006))
			hb.add_mesh(_boxm(Vector3(0.05, 0.035, 0.06)), hc, 0.9, knot)
		elif hair_part != null:
			hb.add_part(hair_part, hair, 0.7)
		if beard:
			hb.add_part(parts["beard"], hair, 0.8)
		var head_z := (skeleton.get_bone_global_rest(skeleton.find_bone("DEF-head")) as Transform3D).origin.z
		match hat:
			"tricorn":
				# Vành mũ thấp hơn đỉnh đầu ~4 cm.
				var xf := Transform3D(Basis(), Vector3(0, top - 0.04 - HAT_CENTRE.y, head_z + 0.002 - HAT_CENTRE.z))
				hb.add_mesh(_tricorn_crown(), hc, 0.85, xf)
				hb.add_mesh(_tricorn_trim(), outfit.get("trim", hc.lightened(0.22)), 0.5, xf)
			"straw":
				var sxf := Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, top - 0.048, head_z + 0.006))
				hb.add_mesh(_straw_hat(), hc, 0.9, sxf, HumanBody.K_STRAW)
				hb.add_mesh(_straw_band(), outfit.get("trim", STRAW_BANDS[absi(hash(style + g)) % STRAW_BANDS.size()]), 0.75, sxf)
		merged = hb.commit()
		_head_cache[key] = merged
	var h := _holder("DEF-head", true)
	var one := MeshInstance3D.new()
	one.mesh = merged
	one.material_override = HumanBody.head_material()
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.visibility_range_end = 90.0     # xa hơn thì mặt / tóc chỉ vài điểm ảnh: bớt một draw call mỗi người
	h.add_child(one)


## Mũ rơm kiểu Âu: vành rộng hơi võng trước sau và hếch nhẹ hai bên, chóp tròn; gốc toạ độ ở tâm vành trong.
## UV.x = 0 ở mép vành → 0,5 ở chân chóp → 1 ở đỉnh, UV.y = góc / 2π (shader đầu vẽ các vòng bện rơm theo UV, xem
## shaders/human_body_head.gdshader).
const STRAW_RX := 0.106
const STRAW_RZ := 0.121
## Vòng chóp mũ: [tỉ lệ bán kính, cao].
const STRAW_CROWN := [[1.0, 0.0], [0.985, 0.034], [0.95, 0.064], [0.82, 0.088], [0.48, 0.102], [0.0, 0.106]]
static var _straw_mesh: ArrayMesh
static var _straw_band_mesh: ArrayMesh


## Điểm trên vành: f = 0 ở chân chóp, 1 ở mép ngoài.
static func _straw_brim(a: float, f: float) -> Vector3:
	return Vector3(sin(a) * lerpf(STRAW_RX, 0.208, f), -0.004 * f - f * f * 0.014 * cos(2.0 * a), cos(a) * lerpf(STRAW_RZ, 0.216, f))


static func _straw_hat() -> ArrayMesh:
	if _straw_mesh != null:
		return _straw_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 28
	const BR := 3
	var cp := func(a: float, k: int) -> Vector3:
		return Vector3(sin(a) * STRAW_RX * float(STRAW_CROWN[k][0]), float(STRAW_CROWN[k][1]), cos(a) * STRAW_RZ * float(STRAW_CROWN[k][0]))
	for i in SEG:
		var a := TAU * i / SEG
		var b := TAU * (i + 1) / SEG
		var ua := float(i) / SEG
		var ub := float(i + 1) / SEG
		for k in BR:
			var f0 := 1.0 - float(k) / BR
			var f1 := 1.0 - float(k + 1) / BR
			var t0 := (1.0 - f0) * 0.5
			var t1 := (1.0 - f1) * 0.5
			_two_sided_uv(st, [_straw_brim(a, f0), _straw_brim(b, f1), _straw_brim(a, f1)], [Vector2(t0, ua), Vector2(t1, ub), Vector2(t1, ua)])
			_two_sided_uv(st, [_straw_brim(a, f0), _straw_brim(b, f0), _straw_brim(b, f1)], [Vector2(t0, ua), Vector2(t0, ub), Vector2(t1, ub)])
		# Mép vành dày (dải đứng hẹp, UV.x = 0: shader tô sẫm như viền may).
		var up := Vector3(0, 0.004, 0)
		var dn := Vector3(0, -0.005, 0)
		var ea := _straw_brim(a, 1.008)
		var eb := _straw_brim(b, 1.008)
		_two_sided_uv(st, [ea + dn, eb + dn, eb + up], [Vector2(0, ua), Vector2(0, ub), Vector2(0, ub)])
		_two_sided_uv(st, [ea + dn, eb + up, ea + up], [Vector2(0, ua), Vector2(0, ub), Vector2(0, ua)])
		st.set_smooth_group(2)
		var nk := STRAW_CROWN.size() - 1
		for k in nk:
			var t0 := 0.5 + 0.5 * k / nk
			var t1 := 0.5 + 0.5 * (k + 1) / nk
			if k < nk - 1:
				for e: Array in [[a, k, t0, ua], [b, k + 1, t1, ub], [a, k + 1, t1, ua]]:
					st.set_uv(Vector2(e[2], e[3]))
					st.add_vertex(cp.call(e[0], e[1]))
			for e: Array in [[a, k, t0, ua], [b, k, t0, ub], [b, k + 1, t1, ub]]:
				st.set_uv(Vector2(e[2], e[3]))
				st.add_vertex(cp.call(e[0], e[1]))
	st.generate_normals()
	_straw_mesh = st.commit()
	return _straw_mesh


## Dải ruy băng ôm chân chóp, đuôi nơ ngắn thả trên vành phía sau.
static func _straw_band() -> ArrayMesh:
	if _straw_band_mesh != null:
		return _straw_band_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 20
	var p := func(a: float, y: float) -> Vector3: return Vector3(sin(a) * (STRAW_RX + 0.0025), y, cos(a) * (STRAW_RZ + 0.0025))
	for i in SEG:
		var a := TAU * i / SEG
		var b := TAU * (i + 1) / SEG
		_two_sided(st, [p.call(a, -0.001), p.call(b, 0.026), p.call(a, 0.026)])
		_two_sided(st, [p.call(a, -0.001), p.call(b, -0.001), p.call(b, 0.026)])
	for s: float in [-1.0, 1.0]:
		var q0 := Vector3(s * 0.004, 0.012, -STRAW_RZ - 0.004)
		var q1 := Vector3(s * 0.03, 0.006, -0.196)
		var w := Vector3(0.011, 0, s * 0.002)
		_two_sided(st, [q0 - w * 0.6, q0 + w * 0.6, q1 + w])
		_two_sided(st, [q0 - w * 0.6, q1 + w, q1 - w])
	st.generate_normals()
	_straw_band_mesh = st.commit()
	return _straw_band_mesh


static func _two_sided_uv(st: SurfaceTool, tri: Array, uvs: Array) -> void:
	st.set_smooth_group(0)
	for k in 3:
		st.set_uv(uvs[k])
		st.add_vertex(tri[k])
	st.set_smooth_group(1)
	for k in [0, 2, 1]:
		st.set_uv(uvs[k])
		st.add_vertex(tri[k])


# ---------- Mũ ba góc ----------
# Toạ độ model lúc đứng nghỉ, +z là phía mặt. Ba góc ở 0°, ±120°; giữa các góc vành bẻ lên.

const HAT_SEG := 36
const HAT_CENTRE := Vector3(0, 1.772, -0.010)


static func _brim(a: float) -> Vector2:
	var corner := pow((cos(3.0 * a) + 1.0) * 0.5, 1.6)        # 1 ở góc, 0 giữa cạnh
	return Vector2(lerpf(0.128, 0.196, corner), lerpf(0.062, -0.004, corner))   # (bán kính, độ nâng)


static func _brim_point(a: float, rad: float, y: float) -> Vector3:
	return HAT_CENTRE + Vector3(sin(a) * rad, y, cos(a) * rad)


## Tam giác hai mặt (mỗi mặt một nhóm pháp tuyến riêng để không triệt tiêu nhau).
static func _two_sided(st: SurfaceTool, tri: Array) -> void:
	st.set_smooth_group(0)
	for v: Vector3 in tri:
		st.add_vertex(v)
	st.set_smooth_group(1)
	for i in [0, 2, 1]:
		st.add_vertex(tri[i])


static func _tricorn_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in HAT_SEG:
		var a := TAU * i / HAT_SEG
		var b := TAU * (i + 1) / HAT_SEG
		var ra: Array = []
		var rb: Array = []
		for pair: Array in [[a, ra], [b, rb]]:
			var br := _brim(pair[0])
			var ring: Array = pair[1]
			ring.append(_brim_point(pair[0], 0.100, 0.0))
			ring.append(_brim_point(pair[0], lerpf(0.100, br.x, 0.65), br.y * 0.22 - 0.004))
			ring.append(_brim_point(pair[0], br.x, br.y))
		for r in 2:
			_two_sided(st, [ra[r], ra[r + 1], rb[r + 1]])
			_two_sided(st, [ra[r], rb[r + 1], rb[r]])
		# Chóp tròn.
		for k in 4:
			var t0 := float(k) / 4.0 * PI * 0.5
			var t1 := float(k + 1) / 4.0 * PI * 0.5
			var p := func(ang: float, t: float) -> Vector3:
				return HAT_CENTRE + Vector3(sin(ang) * 0.100 * cos(t), 0.071 * sin(t), cos(ang) * 0.106 * cos(t))
			_two_sided(st, [p.call(a, t0), p.call(b, t1), p.call(a, t1)])
			_two_sided(st, [p.call(a, t0), p.call(b, t0), p.call(b, t1)])
	st.generate_normals()
	return st.commit()


## Dải viền dọc mép vành.
static func _tricorn_trim() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in HAT_SEG:
		var a := TAU * i / HAT_SEG
		var b := TAU * (i + 1) / HAT_SEG
		var pa := _brim(a)
		var pb := _brim(b)
		var a0 := _brim_point(a, pa.x + 0.002, pa.y - 0.005)
		var a1 := _brim_point(a, pa.x + 0.002, pa.y + 0.006)
		var b0 := _brim_point(b, pb.x + 0.002, pb.y - 0.005)
		var b1 := _brim_point(b, pb.x + 0.002, pb.y + 0.006)
		_two_sided(st, [a0, a1, b1])
		_two_sided(st, [a0, b1, b0])
	st.generate_normals()
	return st.commit()


## Vũ khí trên người, dựng khi cần (dân thường không mang gì thì không tốn). Chỗ đeo: bảng trong ArmsRig.
func arms() -> ArmsRig:
	if rig == null:
		rig = ArmsRig.new(self)
		_sync_rig()
		_sitting = str(_cur).contains("Sit")
		rig.seat(1.0 if _sitting else 0.0)
	return rig


func _sync_rig() -> void:
	rig.slot = carry
	rig.gun_slot = pistol_at
	rig.carry_gun = show_gun
	rig.refresh()
	if bool(Weapons.GUNS[gun_id].two) and _aim == null:
		_aim = AimPose.new()
		skeleton.add_child(_aim)
		order_modifiers()
	if _aim != null:
		_aim.fore = Weapons.GUN_POINTS[gun_id].fore


## Bộ diễn động tác tay (mở rương, nạp đạn, cạy khoá...), dựng khi cần.
func acts() -> HumanAct:
	if act == null:
		act = HumanAct.new(self)
	return act


## Thứ tự đè dáng: thân trên → cầm súng hai tay → leo → động tác tay (chạm vật nên phải tính sau cùng).
func order_modifiers() -> void:
	if _upper != null:
		skeleton.move_child(_upper, -1)
	if _aim != null:
		skeleton.move_child(_aim, -1)
	if _climb != null:
		skeleton.move_child(_climb, -1)
	if act != null:
		skeleton.move_child(act.pose, -1)


## Đổi loại vũ khí đang mang (id trong Weapons) và chỗ đeo.
func set_arms(melee: String, gun: String) -> void:
	if Weapons.MELEE.has(melee):
		melee_id = melee
	if Weapons.GUNS.has(gun):
		gun_id = gun
	if rig == null:
		arms()
	else:
		_sync_rig()


## Như set_arms nhưng món đang cầm trên tay thì cất đi rồi mới lấy món mới ra (không biến hình trong tay).
func change_arms(melee: String, gun: String) -> void:
	var in_hand := rig != null and (rig.gun_at != "" and gun != gun_id or rig.melee_at != "" and melee != melee_id)
	if not in_hand or not HumanAct.near(self):
		_next_arms = []
		set_arms(melee, gun)
		return
	_next_arms = [melee, gun]
	if act != null and act.busy() and not swapping():
		act.cancel(0.12)
	_hurry = true
	_swap_step()


var _next_arms: Array = []


## Người này có mang súng thấy được không (lính không súng thì khỏi hiện bao súng).
func set_show_gun(on: bool) -> void:
	if on != show_gun:
		show_gun = on
		if rig != null:
			_sync_rig()


## kind: "none" | "sword" | "pistol" (khẩu súng đang mang, ngắn hay dài). Ở gần camera thì tay thật sự đưa tới chuôi,
## kéo ra / tra vào; ở xa hoặc instant = true thì đổi ngay. fast: rút vội (đang đánh, sắp leo, sắp nhảy xuống nước).
func set_weapon(kind: String, instant := false, fast := false) -> void:
	if kind == weapon and (rig == null or not instant or armed_now() == kind):
		return
	weapon = kind
	if rig == null and kind == "none":
		return
	arms()
	if instant or not HumanAct.near(self) or (act == null and HumanAct.crowded()):
		swap_now()
		return
	_hurry = fast
	_swap_step()


var _hurry := false


## Món đang thật sự nằm trong tay phải: "none" | "sword" | "pistol".
func armed_now() -> String:
	if rig == null:
		return "none"
	return "pistol" if rig.gun_at in ["R", "free"] else ("sword" if rig.melee_at == "R" else "none")


## Đang rút / tra dở (chưa đánh / bắn được).
func swapping() -> bool:
	return act != null and str(act.def.get("kind", "")) == "swap"


## Đổi thẳng sang món cần cầm, bỏ qua động tác.
func swap_now() -> void:
	if act != null and swapping():
		var d := act.def
		d["fin"] = Callable()
		act.cancel(0.05)
	if not _next_arms.is_empty():
		var n := _next_arms
		_next_arms = []
		set_arms(n[0], n[1])
	arms().hold_melee("R" if weapon == "sword" else "")
	rig.hold_gun("R" if weapon == "pistol" else "")
	_aim_want()


func _aim_want() -> void:
	if _aim != null:
		_aim.want = 1.0 if rig != null and rig.gun_at == "R" and bool(Weapons.GUNS[gun_id].two) else 0.0


## Một bước chuyển từ món đang cầm tới món cần cầm; xong bước này tự xét bước sau (cất súng → rút kiếm...).
func _swap_step() -> void:
	if swapping():
		return            # bước đang diễn xong sẽ tự gọi lại
	var want := weapon if _next_arms.is_empty() else "none"
	if not _next_arms.is_empty() and rig.gun_at == "" and rig.melee_at == "":
		var n := _next_arms
		_next_arms = []
		set_arms(n[0], n[1])
		want = weapon
	var d := {}
	var two := bool(Weapons.GUNS[gun_id].two)
	if rig.gun_at != "" and want != "pistol":
		d = ActDefs.stow_gun(self)
	elif want == "pistol" and rig.gun_at == "":
		if rig.melee_at == "R":
			d = ActDefs.sheathe(self, true) if two else ActDefs.swap_hand(self, "L")
		else:
			d = ActDefs.draw_gun(self)
	elif want == "sword" and rig.melee_at != "R":
		d = ActDefs.draw(self) if rig.melee_at == "" else ActDefs.swap_hand(self, "R")
	elif want == "none" and rig.melee_at != "":
		d = ActDefs.sheathe(self, _hurry) if rig.melee_at == "R" else ActDefs.swap_hand(self, "R")
	_aim_want()
	if d.is_empty():
		return
	d["kind"] = "swap"
	acts().start(d, _swap_step)
	if _hurry:
		act.speed = 1.5


## Bị đánh / leo / bơi: bỏ dở mọi động tác tay, vũ khí về đúng chỗ ngay.
func drop_act() -> void:
	if act != null and act.busy():
		act.cancel(0.10)
	if rig != null and armed_now() != weapon:
		swap_now()


## Nạp đạn khẩu súng đang cầm trong dur giây (NPC: tự chạy hết; người chơi tự đẩy tiến độ, xem PlayerCharacter._do_load).
## Trả về false khi ở xa camera hoặc đã đủ người diễn: nơi gọi cứ tính giờ.
func start_reload(dur: float) -> bool:
	if not HumanAct.near(self) or HumanAct.crowded() or armed_now() != "pistol":
		return false
	if arms().melee_at == "L":
		stow_left()              # nạp đạn cần cả hai tay: tra kiếm vào vỏ trước, nơi gọi sẽ gọi lại
		return false
	acts().start(ActDefs.load_gun(self, dur))
	act.speed = 1.0 / maxf(0.5, dur)
	return true


func reloading() -> bool:
	return act != null and act.name() == "reload"


## Gọi thưa: người đeo vỏ kiếm ở sát camera thì vỏ lắc theo bước và né đùi; ở xa thì thôi, khỏi tốn.
func sway_near() -> void:
	if rig == null:
		return
	var on := false
	if (carry == "hong" or melee_id == "kiem_cong") and is_visible_in_tree():
		var cam := get_viewport().get_camera_3d()
		on = cam != null and cam.global_position.distance_squared_to(global_position) < SWAY_R * SWAY_R
	if on or act != null and act.sway_on:
		acts().sway(on)


static var SWAY_R := 11.0      # Settings chỉnh theo mức đồ hoạ


## Đổi chỗ đeo (hông / lưng, ngực / thắt lưng). Đang cầm trên tay thì vẫn cầm, chỉ vỏ và bao đổi chỗ.
func set_wear(w: Dictionary) -> void:
	carry = str(w.get("kiem", "hong"))
	pistol_at = str(w.get("sung", "nguc"))
	if rig != null:
		if swapping():
			swap_now()
		rig.slot = carry
		rig.gun_slot = pistol_at
		rig.refresh()


## Tay trái tra kiếm vào vỏ (tay phải đang cầm súng, sắp phải nạp đạn bằng hai tay).
func stow_left() -> void:
	if rig == null or rig.melee_at != "L" or swapping():
		return
	var d := ActDefs.sheathe_left(self)
	d["kind"] = "swap"
	acts().start(d, _swap_step)


## Ngã xuống chết: món đang cầm rời tay, rơi nằm ngang trên sàn cạnh người (là con của nút cha, mất theo người đó).
## loose = người còn sống (đầu hàng, ngất): món nằm lại trên sàn dù người đi chỗ khác.
func drop_weapon(loose := false) -> void:
	var was := armed_now()
	if act != null:
		act.cancel(0.12)
		act.look = Vector3.INF
	weapon = "none"
	if rig == null or was == "none" and rig.melee_at == "":
		return
	var gun_out := rig.gun_at != ""
	var near := HumanAct.near(self)
	for m: MeshInstance3D in [rig.gun if gun_out else null, rig.melee if rig.melee_at != "" else null]:
		if m == null or not near or get_parent() == null:
			continue
		var fall := MeshInstance3D.new()
		fall.mesh = m.mesh
		fall.visibility_range_end = 45.0
		var floor_of: Node = get_parent().get_parent() if loose and get_parent() is Fighter else self
		floor_of.add_child(fall)
		fall.global_transform = m.global_transform
		_fallen.append(fall)
		if floor_of != self:
			tree_exiting.connect(fall.queue_free)
		var a := fall.transform.orthonormalized()
		# Nằm bẹp: trục dày (X của món) quay lên trời, lưỡi / nòng nằm ngang theo hướng đang chĩa.
		var z := Vector3(a.basis.z.x, 0, a.basis.z.z)
		z = z.normalized() if z.length() > 0.05 else Vector3.BACK
		var base := Vector3.ZERO if floor_of == self else (get_parent() as Node3D).position
		var out := Vector3(a.origin.x - base.x, 0, a.origin.z - base.z)
		var to := Transform3D(Basis(Vector3.UP, z.cross(Vector3.UP), z), base + out + out.normalized() * 0.22 + Vector3(0, 0.03, 0))
		var qa := a.basis.get_rotation_quaternion()
		var qb := to.basis.get_rotation_quaternion()
		var tw := fall.create_tween()
		tw.tween_method(func(k: float) -> void:
			var p := a.origin.lerp(to.origin, k)
			p.y = lerpf(a.origin.y, to.origin.y, k * k)
			fall.transform = Transform3D(Basis(qa.slerp(qb, k)), p), 0.0, 1.0, 0.42)
	rig.hold_gun("")
	rig.hold_melee("")
	rig.lose(was == "pistol" or gun_out, was == "sword")


var _fallen: Array = []


## Nhặt lại món đã rơi (tỉnh dậy sau khi ngất): vũ khí về lại chỗ đeo.
func recover_weapon() -> void:
	for n: Variant in _fallen:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_fallen.clear()
	if rig != null:
		rig.lose(false, false)


## Lên giường thì tháo dây đeo, vỏ kiếm, súng (khỏi cấn, khỏi lún vào nệm); dậy thì đeo lại.
func wear_gear(on: bool) -> void:
	if rig != null and rig.gear != null:
		rig.gear.visible = on


## Lên cò / que thông trên khẩu súng đang cầm (chỉ hình).
func set_lock(cocked: bool, rod := false) -> void:
	if rig != null:
		rig.set_lock(cocked, rod)


## Phát súng: tay giật lại (súng dài).
func kick() -> void:
	if _aim != null:
		_aim.kick = 1.0


## Ngẩng / cúi súng dài theo hướng ngắm (rad, dương = ngẩng).
func aim_pitch(p: float) -> void:
	if _aim != null:
		_aim.pitch = p


## Đầu nòng súng trong toạ độ toàn cục (để tạo khói, đạn).
func muzzle_position() -> Vector3:
	return arms().gun.global_transform * (Weapons.GUN_POINTS[gun_id].muzzle as Vector3)


func play(a: String, blend := 0.18, speed := 1.0) -> void:
	if not anim.has_animation(a):
		return
	if _cur == a and anim.is_playing():
		anim.speed_scale = speed
		return
	_cur = a
	anim.play(a, blend)
	anim.speed_scale = speed
	if rig != null and a.contains("Sit") != _sitting:
		_seat(not _sitting)


var _sitting := false
var _seat_tw: Tween = null


## Ngồi xuống / đứng lên: vỏ kiếm bên hông ngả ra sau theo.
func _seat(on: bool) -> void:
	_sitting = on
	if _seat_tw != null:
		_seat_tw.kill()
		_seat_tw = null
	if not is_inside_tree() or not HumanAct.near(self):
		rig.seat(1.0 if on else 0.0)
		return
	_seat_tw = create_tween()
	_seat_tw.tween_method(rig.seat, rig.seated, 1.0 if on else 0.0, 0.35)


## Vết thương trên người theo phần máu đã mất (0 = lành, 1 = sắp chết).
func set_wounds(missing: float) -> void:
	var k := snappedf(clampf(missing / 0.9, 0.0, 1.0), 0.05)
	if k != _wound and body != null:
		_wound = k
		body.set_instance_shader_parameter("wound", k)


func wounds() -> float:
	return _wound


## Đi / chạy với nhịp chân khớp tốc độ di chuyển thật (m/s; âm = bước lùi), khỏi trượt chân.
func gait(a: String, ground_speed: float, blend := 0.15) -> void:
	var k := clampf(absf(ground_speed) / float(STRIDE.get(a, absf(ground_speed))), 0.45, 2.6)
	play(a, blend, -k if ground_speed < 0.0 else k)


## Phát lại từ đầu dù đang phát đúng animation đó (dùng cho đòn đánh, phát bắn).
func restart(a: String, blend := 0.1, speed := 1.0) -> void:
	if not anim.has_animation(a):
		return
	_cur = a
	anim.stop()
	anim.play(a, blend)
	anim.speed_scale = speed
	if rig != null and a.contains("Sit") != _sitting:
		_seat(not _sitting)


## Nằm ngửa nghỉ (giường bệnh): chạy ngược động tác ngồi dậy trong dur giây rồi giữ tư thế nằm. dur = 0: nằm ngay.
const A_LIE := "u2/LayToIdle"

func lie_down(dur: float) -> void:
	if not anim.has_animation(A_LIE):
		return
	_cur = A_LIE
	anim.stop()
	anim.speed_scale = 1.0
	if dur <= 0.0:
		anim.play(A_LIE, 0.0)
		anim.seek(0.0, true)
		anim.pause()
		anim.speed_scale = 0.0      # world._tick_humans gọi advance(), đẩy cả hoạt cảnh đang pause: không chặn là người nằm tự ngồi dậy
	else:
		anim.play(A_LIE, 0.15, -anim.get_animation(A_LIE).length / dur, true)


func set_manual(on: bool) -> void:
	manual = on
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if on else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	acc = 0.0


func current() -> String:
	return _cur


## Nạp UAL2 một lần, đổi đường dẫn track sang xương của UAL1.
static func _ual2_library() -> AnimationLibrary:
	if _ual2_lib != null:
		return _ual2_lib
	if not ResourceLoader.exists(UAL2_PATH):
		return null
	var ps: PackedScene = load(UAL2_PATH)
	var inst := ps.instantiate()
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	var sk_path := "Rig/Skeleton3D"
	var lib := AnimationLibrary.new()
	if ap != null and sk != null:
		var src_prefix := str(inst.get_path_to(sk))
		for an_name: StringName in ap.get_animation_list():
			if an_name == &"RESET" or an_name == &"A_TPose":
				continue
			var src := ap.get_animation(an_name)
			var dst := src.duplicate(true) as Animation
			for i in range(dst.get_track_count() - 1, -1, -1):
				var path := str(dst.track_get_path(i))
				var parts := path.split(":")
				var bone := parts[1] if parts.size() > 1 else ""
				var ty := dst.track_get_type(i)
				# Chỉ giữ góc xoay (+ vị trí hông / gốc): vị trí khớp lấy theo bộ xương của từng người.
				if not parts[0].ends_with(src_prefix.get_file()) or not UAL2_BONES.has(bone) or ty == Animation.TYPE_SCALE_3D \
						or (ty == Animation.TYPE_POSITION_3D and bone != "pelvis" and bone != "root"):
					dst.remove_track(i)
					continue
				dst.track_set_path(i, NodePath("%s:%s" % [sk_path, UAL2_BONES[bone]]))
			var nm := str(an_name)
			if nm.ends_with("_Loop"):
				dst.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(nm, dst)
	inst.free()
	_ual2_lib = lib
	return lib


## Dáng leo. mode: "" (tắt) | "wall" (bám tường leo) | "hang" (treo mép) | "mantle" (đu người qua mép).
## phase tăng dần khi đang leo; progress 0..1 chỉ dùng cho "mantle".
## Toạ độ cục bộ của model: tường ở mặt phẳng z = ClimbPose.WALL_Z (0,30 m phía trước gốc).
##   wall: tay bám quanh y ≈ 1,86–2,08; hang: tay bám ở y = ClimbPose.HANG_Y (2,12).
##   mantle: lúc progress = 0 tay đặt trên mép cao ≈ 1,06 m, cách 0,41 m phía trước (animation tại chỗ,
##   nơi gọi tự dời nhân vật lên và tới trước theo progress).
func set_climb(mode: String, phase: float, progress := 0.0) -> void:
	if _climb == null:
		_climb = ClimbPose.new()
		skeleton.add_child(_climb)
	if mode != "":
		_upper_target = 0.0
	if mode == "wall" or mode == "hang":
		_climb.mode = mode
		_climb.phase = phase
		_climb_target = 1.0
		if _climb_mode == "mantle" or _climb_mode == "":
			play(A_CLIMB, 0.15)
	elif mode == "mantle":
		_climb_target = 0.0
		if anim.has_animation(A_MANTLE):
			if _cur != A_MANTLE:
				# Không trộn ở AnimationPlayer (speed 0 thì trộn không chạy); ClimbPose mờ dần trong 0,15 s
				# nên chuyển từ dáng treo sang dáng đu vẫn mượt.
				_cur = A_MANTLE
				anim.play(A_MANTLE, 0.0)
			anim.speed_scale = 0.0
			anim.seek(clampf(progress, 0.0, 1.0) * (anim.get_animation(A_MANTLE).length - 0.001), true)
		else:
			_climb.mode = "hang"
			_climb_target = 1.0
	else:
		_climb_target = 0.0
		if _climb_mode == "mantle":
			anim.speed_scale = 1.0
			_cur = ""
			play(A_IDLE, 0.15)
	_climb_mode = mode
	set_process(true)


func climbing() -> bool:
	return _climb_mode != ""


## Cầm bánh lái (gọi mỗi khung hình; ngừng gọi thì tay tự buông). Người phải đứng ở ShipLayout.wheel_stand.
func set_helm(wheel: Node3D, angle: float) -> void:
	if wheel == null:
		return
	if _helm == null:
		_helm = HelmPose.new()
		skeleton.add_child(_helm)
	_helm.hold(wheel, angle)


func helm_pose() -> HelmPose:
	return _helm


## Thân trên theo animation khác, chân giữ animation đang phát (ngắm súng / đỡ / chém khi đang đi).
## anim_name: tên animation ("" = tắt, trả dần về toàn thân); weight 0..1; pitch rad (+ ngẩng lên);
## time: thời điểm trong animation (âm = tự chạy và lặp lại, dùng cho dáng giữ như ngắm).
func set_upper(anim_name: String, weight := 1.0, pitch := 0.0, time := -1.0) -> void:
	if anim_name == "" or not anim.has_animation(anim_name):
		_upper_target = 0.0
		if _upper != null and _upper.weight > 0.0:
			set_process(true)
		return
	if _upper == null:
		_upper = UpperBody.new()
		skeleton.add_child(_upper)
		# Dáng cầm súng và dáng leo phải chạy sau, đè lên thân trên.
		order_modifiers()
	if anim_name != _upper_name:
		_upper_name = anim_name
		_upper.anim = anim.get_animation(anim_name)
		_upper.time = 0.0
	_upper_target = clampf(weight, 0.0, 1.0)
	_upper_touch = Time.get_ticks_msec()
	_upper.pitch = pitch
	_upper_auto = time < 0.0
	if not _upper_auto:
		_upper.time = time
	set_process(true)


func upper_active() -> bool:
	return _upper != null and _upper_target > 0.0


func _process(delta: float) -> void:
	var busy := false
	if _climb != null:
		_climb.weight = move_toward(_climb.weight, _climb_target, delta / 0.15)
		busy = busy or _climb.weight > 0.0 or _climb_target > 0.0 or _climb_mode != ""
	if _upper != null:
		# Nơi gọi phải gọi set_upper mỗi khung hình; ngừng gọi (vd chuyển sang bơi, leo) thì tự trả về toàn thân.
		if _upper_target > 0.0 and Time.get_ticks_msec() - _upper_touch > 150:
			_upper_target = 0.0
		_upper.weight = move_toward(_upper.weight, _upper_target, delta / 0.15)
		if _upper_auto and _upper.anim != null:
			_upper.time += delta
			if _upper.anim.loop_mode != Animation.LOOP_NONE and _upper.anim.length > 0.0:
				_upper.time = fposmod(_upper.time, _upper.anim.length)
			else:
				_upper.time = minf(_upper.time, _upper.anim.length)
		busy = busy or _upper.weight > 0.0 or _upper_target > 0.0
	if not busy:
		set_process(false)


const BALANCE_K := 0.5                 # bù lại chừng này độ nghiêng của sàn
const BALANCE_MAX := deg_to_rad(7.0)   # không hơn: ngả thẳng hẳn thì đầu lệch nửa mét, chui vào cột buồm
const BALANCE_ANIMS := ["Idle", "Walk", "Jog", "Sprint", "Sword", "Pistol", "Punch", "u2/Walk", "u2/Sword"]


## Đứng trên boong đang nghiêng, người giữ thân gần thẳng đứng, chân chịu độ dốc, chứ không nghiêng cứng theo
## sàn như tượng. Chỉ xoay phần model quanh bàn chân; hướng quay của node Human giữ nguyên cho nơi khác đọc.
## Ngồi, nằm, leo, bơi thì theo vật đang tựa vào. Trên đất bằng phép tính tự ra 0.
func keep_balance() -> void:
	var upright := false
	for a: String in BALANCE_ANIMS:
		if _cur.begins_with(a):
			upright = true
			break
	var up := Vector3.UP
	if upright:
		up = (global_basis.orthonormalized().inverse() * Vector3.UP).normalized()
	var tilt := Vector3.UP.angle_to(up)
	if tilt < 0.01 or not upright:
		if _leaning:
			_model.basis = Basis.from_scale(_model.scale)
			_leaning = false
		return
	var axis := Vector3.UP.cross(up).normalized()
	_model.basis = Basis(axis, minf(tilt * BALANCE_K, BALANCE_MAX)) * Basis.from_scale(_model.scale)
	_leaning = true


func length(a: String) -> float:
	return anim.get_animation(a).length if anim.has_animation(a) else 0.0
