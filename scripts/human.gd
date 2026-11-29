class_name Human
extends Node3D
## Người có tỉ lệ thật, dùng model + animation CC0 (Quaternius Universal Animation Library).
## Quần áo được "sơn" lên model bằng màu đỉnh theo khớp xương; mũ và vũ khí gắn vào xương.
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
const HAIRS := [Color(0.10, 0.08, 0.07), Color(0.25, 0.16, 0.09), Color(0.45, 0.30, 0.15), Color(0.62, 0.60, 0.58), Color(0.55, 0.20, 0.10)]

## Trang phục mẫu. hat: none | tricorn | bandana | straw.
const OUTFITS := {
	"player": {"shirt": Color(0.90, 0.88, 0.80), "vest": Color(0.16, 0.20, 0.30), "sash": Color(0.62, 0.10, 0.10), "trousers": Color(0.20, 0.17, 0.15), "boots": Color(0.13, 0.09, 0.06), "tall_boots": true, "sleeves": true, "hat": "tricorn", "hat_color": Color(0.10, 0.09, 0.09), "trim": Color(0.72, 0.56, 0.22), "skin": 1, "hair": 1, "beard": false},
	"sailor": {"shirt": Color(0.85, 0.84, 0.78), "vest": null, "sash": Color(0.20, 0.30, 0.50), "trousers": Color(0.30, 0.34, 0.42), "boots": Color(0.16, 0.11, 0.07), "tall_boots": false, "sleeves": false, "hat": "bandana", "hat_color": Color(0.65, 0.12, 0.10)},
	"pirate": {"shirt": Color(0.28, 0.24, 0.22), "vest": Color(0.36, 0.08, 0.08), "sash": Color(0.10, 0.10, 0.10), "trousers": Color(0.14, 0.13, 0.12), "boots": Color(0.10, 0.08, 0.06), "tall_boots": true, "sleeves": false, "hat": "bandana", "hat_color": Color(0.08, 0.08, 0.08)},
	"pirate_captain": {"shirt": Color(0.20, 0.18, 0.18), "vest": Color(0.45, 0.06, 0.06), "sash": Color(0.75, 0.60, 0.20), "trousers": Color(0.10, 0.10, 0.10), "boots": Color(0.08, 0.06, 0.05), "tall_boots": true, "sleeves": true, "hat": "tricorn", "hat_color": Color(0.05, 0.05, 0.05), "trim": Color(0.72, 0.56, 0.22), "beard": true},
	"guard": {"shirt": Color(0.16, 0.26, 0.52), "vest": Color(0.90, 0.88, 0.82), "sash": Color(0.85, 0.80, 0.70), "trousers": Color(0.88, 0.86, 0.80), "boots": Color(0.08, 0.07, 0.06), "tall_boots": true, "sleeves": true, "hat": "tricorn", "hat_color": Color(0.08, 0.08, 0.10)},
	"merchant": {"shirt": Color(0.86, 0.82, 0.70), "vest": Color(0.25, 0.40, 0.30), "sash": Color(0.50, 0.38, 0.20), "trousers": Color(0.35, 0.28, 0.20), "boots": Color(0.20, 0.14, 0.09), "tall_boots": false, "sleeves": true, "hat": "straw", "hat_color": Color(0.80, 0.70, 0.42)},
	"shipwright": {"shirt": Color(0.70, 0.62, 0.48), "vest": Color(0.36, 0.25, 0.16), "sash": Color(0.25, 0.18, 0.12), "trousers": Color(0.30, 0.26, 0.22), "boots": Color(0.18, 0.12, 0.08), "tall_boots": false, "sleeves": false, "hat": "none", "beard": true},
	"tavern": {"shirt": Color(0.88, 0.86, 0.80), "vest": Color(0.42, 0.14, 0.14), "sash": Color(0.85, 0.82, 0.74), "trousers": Color(0.22, 0.20, 0.20), "boots": Color(0.14, 0.10, 0.07), "tall_boots": false, "sleeves": true, "hat": "none"},
	"villager": {"shirt": Color(0.80, 0.74, 0.60), "vest": null, "sash": Color(0.50, 0.30, 0.18), "trousers": Color(0.38, 0.30, 0.22), "boots": Color(0.22, 0.15, 0.10), "tall_boots": false, "sleeves": true, "hat": "straw", "hat_color": Color(0.82, 0.72, 0.45)},
}

static var _scene: PackedScene
static var _meshes := {}
static var _mat: StandardMaterial3D
static var _mats := {}
static var _ual2_lib: AnimationLibrary

var outfit: Dictionary = {}
var skeleton: Skeleton3D
var anim: AnimationPlayer
var body: MeshInstance3D
var weapon := "none"
var melee_id := "kiem_cong"
var gun_id := "sung_ngan"
var _sword: Node3D
var _pistol: Node3D
var _back: Node3D              # súng dài đeo sau lưng khi không cầm
var _hand_r: BoneAttachment3D
var _aim: AimPose
var _cur := ""
var manual := false      # true = world._tick_humans đẩy hoạt cảnh (thưa dần theo khoảng cách)
var tick_every := 1
var phase := randi() % 4
var acc := 0.0
var _climb: ClimbPose
var _climb_mode := ""
var _climb_target := 0.0
var _upper: UpperBody
var _upper_name := ""
var _upper_target := 0.0
var _upper_auto := true       # tự chạy thời gian (lặp) hay nơi gọi đặt thời điểm
var _upper_touch := 0         # lần cuối nơi gọi giữ thân trên (ms); quá lâu không giữ thì tự tắt


## Tạo người theo tên trang phục (hoặc dict). seed_v khác nhau cho da/tóc/màu áo khác nhau.
static func create(outfit_name: Variant, seed_v := -1) -> Human:
	var h := Human.new()
	h._build(resolve_outfit(outfit_name, seed_v))
	return h


static func resolve_outfit(outfit_name: Variant, seed_v := -1) -> Dictionary:
	var o: Dictionary
	if outfit_name is Dictionary:
		o = (outfit_name as Dictionary).duplicate()
	else:
		o = (OUTFITS.get(str(outfit_name), OUTFITS["villager"]) as Dictionary).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v if seed_v >= 0 else randi()
	if not o.has("skin"):
		o["skin"] = rng.randi() % SKINS.size()
	if not o.has("hair"):
		o["hair"] = rng.randi() % HAIRS.size()
	if not o.has("beard"):
		o["beard"] = rng.randf() < 0.35
	if seed_v >= 0 or not (outfit_name is String and outfit_name == "player"):
		# Lệch màu áo một chút để đám đông không giống hệt nhau.
		var shirt: Color = o["shirt"]
		o["shirt"] = shirt.lerp(Color(rng.randf(), rng.randf(), rng.randf()), 0.10)
	return o


static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.85
	return _mat


static func flat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [c.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


## Sơn quần áo lên model: mỗi đỉnh lấy màu theo khớp xương ảnh hưởng mạnh nhất.
static func _colored_mesh(src: Mesh, sk: Skeleton3D, o: Dictionary) -> ArrayMesh:
	var key := var_to_str(o).md5_text()
	if _meshes.has(key):
		return _meshes[key]
	var skin: Color = SKINS[int(o["skin"]) % SKINS.size()]
	var hair: Color = HAIRS[int(o["hair"]) % HAIRS.size()]
	var shirt: Color = o["shirt"]
	var vest: Color = o["vest"] if o.get("vest") != null else shirt
	var sash: Color = o["sash"]
	var trousers: Color = o["trousers"]
	var boots: Color = o["boots"]
	var bandana: bool = o.get("hat", "none") == "bandana"
	var head_cover: Color = (o.get("hat_color", hair) as Color) if bandana else hair
	var region := {}
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var r := "leg"
		if n.contains("head") or n.contains("neck"):
			r = "head"
		elif n.contains("hand") or n.contains("f_") or n.contains("thumb"):
			r = "skin"
		elif n.contains("forearm"):
			r = "shirt" if bool(o.get("sleeves", true)) else "skin"
		elif n.contains("upper_arm"):
			r = "shirt"
		elif n.contains("spine") or n.contains("shoulder") or n.contains("hips") or n == "root":
			r = "torso"
		elif n.contains("foot") or n.contains("toe"):
			r = "boots"
		elif n.contains("shin"):
			r = "shin"
		region[i] = r
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / v.size()
		var cols := PackedColorArray()
		cols.resize(v.size())
		for k in v.size():
			var best := 0
			for j in range(1, per):
				if w[k * per + j] > w[k * per + best]:
					best = j
			var c := trousers
			var p := v[k]
			match str(region.get(bones[k * per + best], "leg")):
				"head":
					c = skin
					# Tóc / khăn: đỉnh đầu, hai bên và sau gáy. Râu: cằm phía trước.
					if p.y > 1.772 - maxf(0.0, p.z) * 0.12 or (p.z < -0.02 and p.y > 1.635):
						c = head_cover
					elif bool(o.get("beard", false)) and p.y < 1.66 and p.y > 1.555 and p.z > 0.01:
						c = hair
					elif p.y < 1.50:
						c = vest
				"skin":
					c = skin
				"shirt":
					c = shirt
				"torso":
					if p.y < 0.985:
						c = trousers
					elif p.y < 1.10:
						c = sash
					else:
						c = vest
						# Áo ghi-lê hở ngực hình chữ V lộ áo trong.
						if o.get("vest") != null and p.z > 0.0 and absf(p.x) < (p.y - 1.14) * 0.24:
							c = shirt
				"boots":
					c = boots
				"shin":
					var top := 0.47 if bool(o.get("tall_boots", false)) else 0.17
					c = boots if p.y < top else trousers
			cols[k] = c
		a[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_meshes[key] = out
	return out


func _build(o: Dictionary) -> void:
	add_to_group("humans")
	outfit = o
	if _scene == null:
		_scene = load(SCENE_PATH)
	var inst := _scene.instantiate()
	add_child(inst)
	skeleton = inst.find_child("Skeleton3D", true, false) as Skeleton3D
	anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	body = inst.find_child("Mannequin", true, false) as MeshInstance3D
	body.mesh = _colored_mesh(body.mesh, skeleton, o)
	body.material_override = _material()
	for n: String in [A_SWORD_IDLE, A_PISTOL_AIM]:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var lib := _ual2_library()
	if lib != null and not anim.has_animation_library("u2"):
		anim.add_animation_library("u2", lib)
	_build_head()
	_build_weapons()
	play(A_IDLE, 0.0)
	set_process(false)   # chỉ bật khi đang chuyển vào / ra dáng leo


## Nút gắn vào xương nhưng dùng toạ độ model lúc đứng nghỉ (T-pose) cho dễ đặt đồ.
func _holder(bone: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	var h := Node3D.new()
	h.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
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
static var _vc_mat: StandardMaterial3D


## Gộp mọi mảnh (mắt, mũi, tai, mũ...) dưới h thành MỘT mesh màu đỉnh: từ ~15 draw call (×2 vì bóng) còn 1.
## Cùng trang phục thì dùng lại mesh đã gộp.
func _merge_children(h: Node3D, key: String) -> void:
	if _vc_mat == null:
		_vc_mat = StandardMaterial3D.new()
		_vc_mat.vertex_color_use_as_albedo = true
		_vc_mat.vertex_color_is_srgb = true               # màu đỉnh lấy từ albedo (sRGB); thiếu dòng này thì nhạt đi
		_vc_mat.roughness = 0.8
	var merged: ArrayMesh = _head_cache.get(key, null)
	if merged == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in h.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var col := Color.WHITE
			var mat := mi.material_override as StandardMaterial3D
			if mat != null:
				col = mat.albedo_color
			var xf := mi.transform
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var idx: Variant = arr[Mesh.ARRAY_INDEX]          # null nếu mesh không đánh chỉ số
				var order: PackedInt32Array = idx if idx != null and (idx as PackedInt32Array).size() > 0 else PackedInt32Array(range(v.size()))
				for k in order:
					st.set_color(col)
					st.set_normal((xf.basis * nrm[k]).normalized())
					st.add_vertex(xf * v[k])
		merged = st.commit()
		_head_cache[key] = merged
	for c in h.get_children():
		c.queue_free()
	var one := MeshInstance3D.new()
	one.mesh = merged
	one.material_override = _vc_mat
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(one)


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


func _build_head() -> void:
	var h := _holder("DEF-head")
	var skin: Color = SKINS[int(outfit["skin"]) % SKINS.size()]
	var hair: Color = HAIRS[int(outfit["hair"]) % HAIRS.size()]
	var eye := SphereMesh.new()
	eye.radius = 0.013
	eye.height = 0.026
	eye.radial_segments = 8
	eye.rings = 4
	var pupil := SphereMesh.new()
	pupil.radius = 0.0075
	pupil.height = 0.015
	pupil.radial_segments = 6
	pupil.rings = 3
	var white := flat(Color(0.93, 0.92, 0.90), 0.5)
	var dark := flat(Color(0.05, 0.04, 0.04), 0.4)
	var skin_m := flat(skin.darkened(0.06), 0.85)
	for sx: float in [-1.0, 1.0]:
		_mesh_node(h, eye, white, Vector3(0.031 * sx, 1.712, 0.104))
		_mesh_node(h, pupil, dark, Vector3(0.031 * sx, 1.712, 0.1125))
		_mesh_node(h, _boxm(Vector3(0.034, 0.007, 0.012)), flat(hair.darkened(0.2), 0.9), Vector3(0.031 * sx, 1.734, 0.113), Vector3(0, 0, -0.12 * sx))
		_mesh_node(h, _boxm(Vector3(0.014, 0.045, 0.028)), skin_m, Vector3(0.088 * sx, 1.70, 0.005))
	var nose := PrismMesh.new()
	nose.size = Vector3(0.026, 0.05, 0.03)
	_mesh_node(h, nose, skin_m, Vector3(0, 1.682, 0.124), Vector3(-0.25, 0, 0))
	_mesh_node(h, _boxm(Vector3(0.04, 0.006, 0.008)), flat(skin.darkened(0.45), 0.8), Vector3(0, 1.633, 0.112))
	var hat := str(outfit.get("hat", "none"))
	var hc: Color = outfit.get("hat_color", Color(0.1, 0.1, 0.1))
	var hm := flat(hc, 0.9)
	match hat:
		"tricorn":
			_mesh_node(h, _tricorn_crown(), hm, Vector3.ZERO)
			_mesh_node(h, _tricorn_trim(), flat(outfit.get("trim", hc.lightened(0.22)), 0.6), Vector3.ZERO)
		"straw":
			_mesh_node(h, _cyl(0.24, 0.10, 0.06, 12), hm, Vector3(0, 1.782, -0.012))
			_mesh_node(h, _cyl(0.10, 0.085, 0.07, 12), hm, Vector3(0, 1.832, -0.012))
		"bandana":
			_mesh_node(h, _boxm(Vector3(0.05, 0.035, 0.07)), hm, Vector3(0.025, 1.70, -0.125), Vector3(0.4, 0.3, 0))
	_merge_children(h, var_to_str(outfit).md5_text())


func _build_weapons() -> void:
	_hand_r = BoneAttachment3D.new()
	_hand_r.bone_name = "DEF-hand.R"
	skeleton.add_child(_hand_r)
	_make_melee()
	_make_gun()
	set_weapon("none")


func _make_melee() -> void:
	if _sword != null:
		_sword.get_parent().get_parent().queue_free()
	# Kiếm đặt theo toạ độ tư thế T (chuôi nằm ngang lòng bàn tay phải).
	var h := _holder("DEF-hand.R")
	_sword = Weapons.build_melee(melee_id)
	_sword.position = Vector3(-0.805, 1.425, -0.035)
	h.add_child(_sword)


func _make_gun() -> void:
	if _pistol != null:
		_pistol.queue_free()
	if _back != null:
		_back.get_parent().get_parent().queue_free()
		_back = null
	# Súng đặt theo số đo trong dáng ngắm: báng nằm trong nắm tay, nòng hướng thẳng tới.
	_pistol = Weapons.build_gun(gun_id)
	_pistol.transform = AimPose.grip_in_hand()
	_hand_r.add_child(_pistol)
	if bool(Weapons.GUNS[gun_id].two):
		var h := _holder("DEF-spine.003")
		_back = Weapons.build_gun(gun_id)
		var along := Vector3(0.50, 0.86, 0.0).normalized()      # nòng chếch lên vai trái
		var out := Vector3(0, 0, -1)
		_back.transform = Transform3D(Basis(out.cross(along), out, along), Vector3(0.0, 1.27, -0.17) - along * 0.22)
		h.add_child(_back)
		if _aim == null:
			_aim = AimPose.new()
			skeleton.add_child(_aim)
			_order_modifiers()
	if _aim != null:
		_aim.fore = _pistol.get_meta("fore", Vector3.ZERO)


## Thứ tự đè dáng: thân trên → cầm súng hai tay → leo.
func _order_modifiers() -> void:
	if _upper != null:
		skeleton.move_child(_upper, -1)
	if _aim != null:
		skeleton.move_child(_aim, -1)
	if _climb != null:
		skeleton.move_child(_climb, -1)


## Đổi loại vũ khí đang mang (id trong Weapons).
func set_arms(melee: String, gun: String) -> void:
	if melee != melee_id and Weapons.MELEE.has(melee):
		melee_id = melee
		_make_melee()
	if gun != gun_id and Weapons.GUNS.has(gun):
		gun_id = gun
		_make_gun()
	set_weapon(weapon)


## kind: "none" | "sword" | "pistol" (khẩu súng đang mang, ngắn hay dài).
func set_weapon(kind: String) -> void:
	weapon = kind
	_sword.visible = kind == "sword"
	_pistol.visible = kind == "pistol"
	if _back != null:
		_back.visible = kind != "pistol"
	if _aim != null:
		_aim.want = 1.0 if kind == "pistol" and bool(Weapons.GUNS[gun_id].two) else 0.0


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
	return _pistol.global_transform * (_pistol.get_meta("muzzle", Vector3(0, 0, 0.25)) as Vector3)


func play(a: String, blend := 0.18, speed := 1.0) -> void:
	if not anim.has_animation(a):
		return
	if _cur == a and anim.is_playing():
		anim.speed_scale = speed
		return
	_cur = a
	anim.play(a, blend)
	anim.speed_scale = speed


## Phát lại từ đầu dù đang phát đúng animation đó (dùng cho đòn đánh, phát bắn).
func restart(a: String, blend := 0.1, speed := 1.0) -> void:
	if not anim.has_animation(a):
		return
	_cur = a
	anim.stop()
	anim.play(a, blend)
	anim.speed_scale = speed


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
				if not parts[0].ends_with(src_prefix.get_file()) or not UAL2_BONES.has(bone):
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
		_order_modifiers()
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


func length(a: String) -> float:
	return anim.get_animation(a).length if anim.has_animation(a) else 0.0
