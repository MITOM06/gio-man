class_name Human
extends Node3D
## Người có tỉ lệ thật: bộ xương + animation của Quaternius Universal Animation Library (CC0); thân, mặt, tóc, quần áo
## dựng từ dữ liệu CC0 của MakeHuman (AK1, xem HumanBody và tools/nguoi/). Mỗi bộ trang phục là một mã trong HumanOutfit.
## Model nhìn về +Z cục bộ.
##
## Đổi đồ lúc đang chơi: human.set_outfit("si_quan_dong_lam"). Xem trước: tools/people_view.tscn, hoặc đặt một Human
## trong SubViewport rồi gọi set_outfit.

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

## Tông da: 0, 1 sáng; 2 ngăm; 3, 4 sẫm.
const SKINS := [Color(0.93, 0.76, 0.62), Color(0.85, 0.65, 0.48), Color(0.72, 0.52, 0.36), Color(0.52, 0.36, 0.25), Color(0.38, 0.26, 0.19)]
const HAIRS := [Color(0.165, 0.140, 0.125), Color(0.27, 0.185, 0.12), Color(0.45, 0.32, 0.19), Color(0.58, 0.56, 0.53), Color(0.43, 0.19, 0.09)]
## Tỉ lệ nữ theo trang phục (dân thị trấn). Thuỷ thủ, hải tặc, lính: nam.
const FEMALE_CHANCE := {"villager": 0.5, "tavern": 0.5, "merchant": 0.3, "ngheo": 0.4, "tre_em": 0.5}
## Kiểu tóc theo giới (tên lưới trong assets/nguoi/dau/toc_*), lặp lại = gặp nhiều hơn; "" = trọc.
const HAIR_STYLES := {"m": ["buoc", "buoc", "buoc", "ngan1", "ngan2", "chai", "ngan3", "roi", "dai", "lon", ""], "f": ["nu_bui", "nu_bim", "nu_bim2", "nu_vong", "nu_buoc", "nu_bui", "nu_dai"]}

## Tên trang phục dùng trong mã game → mã bộ đồ (HumanOutfit.BO). Gọi thẳng mã cũng được.
const OUTFITS := {"player": "player", "sailor": "sailor", "pirate": "cuop_dau_lau", "pirate_captain": "truong_dau_lau", "guard": "linh_dong_lam",
	"merchant": "merchant", "shipwright": "shipwright", "tavern": "tavern", "villager": "villager", "north": "north"}

static var _scene: PackedScene
static var _mats := {}
static var _ual2_lib: AnimationLibrary

var outfit: Dictionary = {}
var skeleton: Skeleton3D
var anim: AnimationPlayer
var body: MeshInstance3D          # thân + quần áo nhìn gần
var _xa: MeshInstance3D           # thân nhìn từ xa
var _mat_mu: MeshInstance3D       # mặt + mũ
var _toc: MeshInstance3D          # tóc, râu, lông mi
var _tay_r := -1.0                # độ nắm bàn tay đang đặt (0 duỗi .. 1 nắm chặt)
var _tay_l := -1.0
var _dang_noi := false
var _nham := false
var _lui := 0.0                   # tốc độ đi đã báo cho shader (vạt áo, váy, tóc tạt theo)
var weapon := "none":
	set(v):
		weapon = v
		if _tay_r >= 0.0:
			_dat_tay()
var melee_id := "kiem_cong"
var gun_id := "sung_ngan"
var _sword: Node3D
var _pistol: Node3D
var _back: Node3D              # súng dài đeo sau lưng khi không cầm
var _hand_r: BoneAttachment3D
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


## Chọn sẵn mọi thứ của một người (khuôn mặt, tóc, da, từng màu áo) → dict tự đủ: đưa lại vào create() ra đúng người đó.
static func resolve_outfit(outfit_name: Variant, seed_v := -1, female := -1) -> Dictionary:
	var o: Dictionary = (outfit_name as Dictionary).duplicate() if outfit_name is Dictionary else {"ma": OUTFITS.get(str(outfit_name), str(outfit_name))}
	var s := seed_v if seed_v >= 0 else randi() & 0xffffff
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	if o.has("look"):
		# Người đã chọn sẵn: chỉ nhận chỗ nơi gọi vừa sửa (bỏ mũ, đổi màu áo).
		if str(o.get("hat", "")) == "none" or o.get("shirt") is Color:
			var lk: Dictionary = (o["look"] as Dictionary).duplicate(true)
			if str(o.get("hat", "")) == "none":
				lk["mu"] = ""
			if o.get("shirt") is Color:
				lk["mau"][1] = o["shirt"]
				o.erase("shirt")
			o["look"] = lk
		return o
	if female >= 0:
		o["female"] = female == 1
	elif not o.has("female"):
		o["female"] = outfit_name is String and rng.randf() < float(FEMALE_CHANCE.get(outfit_name, 0.0))
	var nu: bool = o["female"]
	var lk: Dictionary
	if o.has("ma"):
		lk = HumanOutfit.may(str(o["ma"]), s, nu)
		if o.has("mu"):
			lk["mu"] = str(o["mu"])
		if str(o.get("hat", "")) == "none":
			lk["mu"] = ""
		if o.get("shirt") is Color:
			(o.get_or_add("de", {}) as Dictionary)["so_mi"] = o["shirt"]
	else:
		var c := HumanOutfit.tu_cu(o, nu)
		lk = HumanOutfit.may(str(c["ma"]), s, nu)
		lk["k"] = c["k"]
		lk["mu"] = c["mu"]
		o["de"] = c["de"]
		lk["rau"] = 0.35
	for t: String in (o.get("de", {}) as Dictionary):
		lk["mau"][HumanOutfit.KENH.find(t)] = o["de"][t]
	o["look"] = lk
	_nguoi(o, rng)
	return o


## Phần "con người" của một bộ đồ đã chọn: khuôn mặt, da, tóc, râu, mắt, sẹo. Ghi vào o["look"].
static func _nguoi(o: Dictionary, rng: RandomNumberGenerator) -> void:
	var lk: Dictionary = o["look"]
	var nu: bool = o["female"]
	var ma := str(lk["ma"])
	var chinh := ma.begins_with("player") and not nu and not o.has("hair_style")
	if chinh:
		o["skin"] = 1
		o["hair"] = 1
	if not o.has("skin"):
		var r := rng.randf()
		o["skin"] = 0 if r < 0.24 else (1 if r < 0.54 else (2 if r < 0.70 else (3 if r < 0.86 else 4)))
	var skin := int(o["skin"]) % SKINS.size()
	var chung := "den" if skin >= 3 else ("lai" if skin == 2 and rng.randf() < 0.5 else "trang")
	var ep := "m00" if chinh else str(o.get("mat", lk.get("mat0", "")))
	if ep != "" and HumanBody.co_mat(ep):
		chung = HumanBody.chung(ep)
		o["skin"] = skin if chung == "trang" and skin < 3 else (1 if chung == "trang" else (2 if chung == "lai" else maxi(skin, 3)))
		skin = o["skin"]
	var m := ep if ep != "" and HumanBody.co_mat(ep) else HumanBody.chon_mat(str(lk["k"]), nu, chung, rng)
	var tuoi := HumanBody.tuoi(m)
	lk["mat"] = m
	# --- Da ---
	var lop := 0
	var mul := Vector3.ONE
	if chung == "den":
		lop = 8 if nu else 4
		mul = Vector3(1.14, 1.10, 1.06) if skin == 3 else Vector3(0.84, 0.81, 0.79)
	elif chung == "lai":
		lop = 9 if nu else 1
		mul = Vector3(0.92, 0.88, 0.84) if nu else Vector3(0.72, 0.60, 0.49)
	else:
		if nu:
			lop = 7 if tuoi > 0.8 else (6 if tuoi > 0.62 else (5 if rng.randf() < 0.6 else 10))
		else:
			lop = 2 if tuoi > 0.8 else (1 if tuoi > 0.62 else (0 if rng.randf() < 0.6 else 3))
		mul = [Vector3(1.03, 1.0, 0.98), Vector3(0.96, 0.92, 0.88), Vector3(0.78, 0.67, 0.56)][skin]
	var nang := float(lk["nang"]) * rng.randf_range(0.6, 1.0)
	if chung != "den":
		mul *= Vector3.ONE.lerp(Vector3(0.84, 0.72, 0.60), nang)
	mul *= rng.randf_range(0.95, 1.05)
	lk["mau"][0] = Color(clampf(mul.x * 0.5, 0, 1), clampf(mul.y * 0.5, 0, 1), clampf(mul.z * 0.5, 0, 1)).linear_to_srgb()
	lk["vai"][0] = lop
	lk["so"][0] = Color(0.25 + 0.75 * nang if chung == "trang" else 0.2, float((lk["so"][5] as Color).g) * 0.55, 0, 0)
	# --- Tóc, râu ---
	if not o.has("hair"):
		o["hair"] = 3 if tuoi > 0.8 and rng.randf() < 0.8 else ([0, 0, 1, 1, 1, 2, 2, 4][rng.randi() % 8] if chung == "trang" else (0 if chung == "den" or rng.randf() < 0.7 else 1))
	if chung == "den" and not int(o["hair"]) % HAIRS.size() in [0, 3]:      # da đen: tóc râu đen hoặc bạc, dù bộ đồ xin màu khác
		o["hair"] = 0
	var toc := str(o.get("hair_style", lk["toc"]))
	if chinh:
		toc = "buoc"
	elif not ResourceLoader.exists(HumanBody.DIR + "dau/toc_" + toc + ".res"):
		var ds: Array = HAIR_STYLES["f" if nu else "m"]
		toc = ds[rng.randi() % ds.size()]
		if chung == "den":
			toc = (["nu_xoan", "nu_bui", "nu_bim"] if nu else ["xoan", "xoan", "ngan1", ""])[rng.randi() % (3 if nu else 4)]
		if tuoi > 0.8 and not nu and rng.randf() < 0.4:
			toc = ""
	lk["toc"] = toc
	o["hair_style"] = toc
	var gia := toc == "gia"
	var c: Color = HAIRS[int(o["hair"]) % HAIRS.size()]
	c = c.lerp(Color(0.5, 0.47, 0.43), maxf(tuoi - 0.62, 0.0) * 0.8) * rng.randf_range(0.85, 1.2)
	var tre := tuoi < 0.45
	if not o.has("beard"):
		o["beard"] = not nu and not tre and rng.randf() < float(lk["rau"])
	var rau := ""
	if bool(o["beard"]) and not nu and not chinh:
		if ma.begins_with("linh") or ma.begins_with("ngu_lam") or ma.begins_with("si_quan"):
			rau = "ria"
		else:
			rau = ["ngan", "ngan", "xom", "ria", "dai"][rng.randi() % 5]
	lk["rau"] = rau
	lk["mau"][12] = Color(0.80, 0.78, 0.74) if gia else c
	var lun := 0.0 if nu or tre else ((0.6 if chinh else rng.randf_range(0.1, 0.75)) if rau == "" else 0.6)
	if gia or ma.begins_with("si_quan") or ma.begins_with("thong_doc") or ma.begins_with("ngu_lam"):
		lun = minf(lun, 0.12)
	var may := (4 + rng.randi() % 2) if nu else (0 if chinh else rng.randi() % 4)
	var seo := 0.0
	if not nu and rng.randf() < (0.4 if ma.begins_with("cuop") or ma.begins_with("truong") else (0.15 if ma == "sailor" else 0.04)):
		seo = rng.randf_range(0.6, 1.0)
	lk["so"][12] = Color8(may, int(lun * 255.0), 0 if toc == "" else (90 if gia else 235), int(seo * 255.0))
	# --- Mắt ---
	lk["vai"][15] = rng.randi() % 2 if chung != "trang" else (2 if chinh else [0, 0, 1, 1, 2, 2, 3, 4, 5][rng.randi() % 9])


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
	_soan_ngon(anim, skeleton)
	_dress()
	for n: String in [A_SWORD_IDLE, A_PISTOL_AIM]:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var lib := _ual2_library()
	if lib != null and not anim.has_animation_library("u2"):
		anim.add_animation_library("u2", lib)
	_build_weapons()
	play(A_IDLE, 0.0)
	set_process(false)   # chỉ bật khi đang chuyển vào / ra dáng leo


func female() -> bool:
	return bool(outfit.get("female", false))


const KHUNG := AABB(Vector3(-1.9, -0.6, -1.9), Vector3(3.8, 3.1, 3.8))   # tay chân vung rộng, lúc nằm dài người
## Khoảng cách (m) đổi sang lưới thân xa, và thôi vẽ thẻ tóc, theo mức đồ hoạ Thấp / Vừa / Cao.
const TAM_GAN := [11.0, 16.0, 22.0]
const TAM_TOC := [16.0, 28.0, 42.0]


## Khớp xương theo dáng người, lưới thân gần / xa, đầu, tóc.
func _dress() -> void:
	var tr_ := body.get_parent()
	_xa = MeshInstance3D.new()
	_xa.name = "NguoiXa"
	tr_.add_child(_xa)
	_xa.skeleton = _xa.get_path_to(skeleton)
	body.skeleton = body.get_path_to(skeleton)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "DEF-head"
	skeleton.add_child(ba)
	_mat_mu = MeshInstance3D.new()
	_toc = MeshInstance3D.new()
	_toc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ba.add_child(_mat_mu)
	ba.add_child(_toc)
	for mi: MeshInstance3D in [body, _xa]:
		mi.custom_aabb = KHUNG
	var hat := randf()
	for mi: MeshInstance3D in [body, _xa, _mat_mu, _toc]:
		mi.set_instance_shader_parameter("hat", hat)
	_mac()
	set_quality(_muc_do_hoa())


func _mac() -> void:
	var lk: Dictionary = outfit["look"]
	var dg := HumanBody.dang_cua(str(lk["mat"]))
	var d := HumanBody.dang(dg, skeleton)
	if str(_model.get_meta("dang", "")) != dg:
		_model.set_meta("dang", dg)
		HumanBody.apply(skeleton, d)
		anim.clear_caches()
		_tay_r = -1.0
		_tay_l = -1.0
	var k := str(lk["k"])
	_model.position.y = -0.022 if str(HumanBody.kieu(k)["chan"]) == "tran" else 0.0      # xương dựng cho người đi giày, chân trần thì hạ bằng đế giày
	body.mesh = HumanBody.luoi(k, dg, false)
	body.skin = d["skin"]
	body.material_override = HumanBody.vat_lieu("rach" if bool(lk["rach"]) else "than")
	_xa.mesh = HumanBody.luoi(k, dg, true)
	_xa.skin = d["skin"]
	_xa.material_override = HumanBody.vat_lieu("xa")
	var dau := HumanBody.dau(str(lk["mat"]), str(lk["toc"]), str(lk["rau"]), str(lk["mu"]))
	_mat_mu.mesh = dau[0]
	_mat_mu.material_override = HumanBody.vat_lieu("dau")
	_toc.mesh = dau[1]
	_toc.material_override = HumanBody.vat_lieu("toc")
	var h := float(HumanBody.hang(lk))
	for mi: MeshInstance3D in [body, _xa, _mat_mu, _toc]:
		mi.set_instance_shader_parameter("hang", h)


## Thay đồ lúc đang chơi, giữ nguyên con người (mặt, da, tóc, râu). ma: mã trong HumanOutfit.BO hoặc dict như create().
## bac 0..4: viền mép theo bậc trang phục (HumanOutfit.BAC: trắng .. vàng); -1 = viền của chính bộ đồ.
func set_outfit(ma: Variant, seed_v := 0, bac := -1) -> void:
	var cu: Dictionary = outfit["look"]
	var o: Dictionary = resolve_outfit(ma, seed_v, 1 if female() else 0)
	var lk: Dictionary = (o["look"] as Dictionary).duplicate(true)
	var k := HumanBody.kieu(str(lk["k"]))
	if (k["dang"] as Array).has(HumanBody.dang_cua(str(cu["mat"]))):
		lk["mat"] = cu["mat"]
	if str(lk["toc"]) != "gia" or str(cu["toc"]) == "gia":
		lk["toc"] = cu["toc"]
		lk["mau"][12] = cu["mau"][12]
	lk["rau"] = cu["rau"]
	for i: int in [0, 15]:
		lk["mau"][i] = cu["mau"][i]
		lk["vai"][i] = cu["vai"][i]
	lk["so"][12] = cu["so"][12]
	lk["so"][0] = cu["so"][0]
	if bac >= 0:
		lk["mau"][11] = HumanOutfit.BAC[mini(bac, 4)]
		lk["vai"][11] = 12 if bac >= 4 else 1
		for i: int in [2, 3, 4]:
			var c: Color = lk["so"][i]
			lk["so"][i] = Color(c.r, c.g, c.b, maxf(c.a, 0.12 + 0.04 * bac))
	for key: String in ["skin", "hair", "beard", "hair_style"]:
		o[key] = outfit.get(key)
	o["look"] = lk
	outfit = o
	_mac()
	_dat_tay()


## Bóng người (world tắt khi đứng xa).
func set_shadow(on: bool) -> void:
	var v := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if body.cast_shadow != v:
		body.cast_shadow = v
		_xa.cast_shadow = v
		_mat_mu.cast_shadow = v


## Khoảng cách đổi lưới theo mức đồ hoạ (0 thấp, 1 vừa, 2 cao).
func set_quality(q: int) -> void:
	body.visibility_range_end = TAM_GAN[q]
	_xa.visibility_range_begin = TAM_GAN[q]
	_toc.visibility_range_end = TAM_TOC[q]


static func _muc_do_hoa() -> int:
	var t := Engine.get_main_loop() as SceneTree
	var st := t.root.get_node_or_null("Settings") if t != null else null
	if st == null:
		return 2
	if not st.has_meta("nguoi"):
		st.set_meta("nguoi", true)
		(st as Node).connect("changed", func() -> void: t.call_group("humans", "set_quality", clampi(int(st.get("quality")), 0, 2)))
	return clampi(int(st.get("quality")), 0, 2)


## Vạt áo khoác, váy, tóc dài tạt ngược hướng đi (m/s).
func _dat_lui(v: float) -> void:
	v = snappedf(v, 0.5)
	if v != _lui:
		_lui = v
		body.set_instance_shader_parameter("lui", v)
		_toc.set_instance_shader_parameter("lui", v)


## Mấp máy môi khi nói. Các animation nói chuyện tự bật; lời thoại đứng yên thì nơi gọi bật / tắt.
func set_talking(on: bool) -> void:
	if on != _dang_noi:
		_dang_noi = on
		_mat_mu.set_instance_shader_parameter("noi", 1.0 if on else 0.0)
		_toc.set_instance_shader_parameter("noi", 1.0 if on else 0.0)


## Nhắm mắt (ngủ, ngất, chết).
func set_eyes_closed(on: bool) -> void:
	if on != _nham:
		_nham = on
		_mat_mu.set_instance_shader_parameter("nham_mat", 1.0 if on else 0.0)
		_toc.set_instance_shader_parameter("nham_mat", 1.0 if on else 0.0)


# ---------- Bàn tay ----------
# Animation gốc để bàn tay nắm cứng: bỏ hẳn rãnh ngón tay (nhẹ 30 rãnh mỗi người), ngón đặt theo độ nắm: đứng không thì
# khum tự nhiên, cầm kiếm / súng thì nắm, đấm thì siết.

const NGON := ["f_index", "f_middle", "f_ring", "f_pinky", "thumb"]
const KHUM := {"f_index": 0.72, "f_middle": 0.95, "f_ring": 1.10, "f_pinky": 1.22, "thumb": 0.80}
static var _ngon := {}      # "R" / "L" → [[chỉ số xương, hệ số khum, góc duỗi, góc nắm], ...]


static func _soan_ngon(ap: AnimationPlayer, sk: Skeleton3D) -> void:
	if not _ngon.is_empty():
		return
	var kiem := ap.get_animation(A_SWORD_IDLE)
	var dam := ap.get_animation(A_PUNCH)
	for s: String in ["R", "L"]:
		var ds: Array = []
		for f: String in NGON:
			for k in [1, 2, 3]:
				var n := "DEF-%s.0%d.%s" % [f, k, s]
				var bi := sk.find_bone(n)
				if bi < 0:
					continue
				var duoi := sk.get_bone_rest(bi).basis.get_rotation_quaternion()
				var a: Animation = kiem if s == "R" else dam
				var t := a.find_track(NodePath("Rig/Skeleton3D:" + n), Animation.TYPE_ROTATION_3D) if a != null else -1
				ds.append([bi, float(KHUM[f]), duoi, a.rotation_track_interpolate(t, 0.0) if t >= 0 else duoi])
		_ngon[s] = ds
	for an: StringName in ap.get_animation_list():
		_bo_ngon(ap.get_animation(an))
	for an: String in [A_IDLE, A_TALK]:
		if ap.has_animation(an):
			_khep_chan(ap.get_animation(an), sk)


## Dáng đứng nghỉ gốc dang chân, xoạc trước sau như sắp đánh nhau. Đưa hai bàn chân về gần dưới hông, bớt xoè, gối gần thẳng:
## giải hai khớp háng, gối cho từng khung; đế giày vẫn phẳng, vẫn đúng độ cao. Tính một lần trên dáng người tham chiếu.
static func _khep_chan(a: Animation, sk: Skeleton3D) -> void:
	var d := HumanBody.dang("m_thuong", sk)
	var loc: Array = d["local"]
	var td := func(b: String, ty: int) -> int: return a.find_track(NodePath("Rig/Skeleton3D:" + b), ty)
	var hr: int = td.call("DEF-hips", Animation.TYPE_ROTATION_3D)
	var hp: int = td.call("DEF-hips", Animation.TYPE_POSITION_3D)
	var tr_ := {}
	for s: String in ["L", "R"]:
		for b: String in ["thigh", "shin", "foot"]:
			var n := "DEF-%s.%s" % [b, s]
			tr_[b + s] = [td.call(n, Animation.TYPE_ROTATION_3D), sk.find_bone(n)]
			if int(tr_[b + s][0]) < 0:
				return
	if hr < 0 or hp < 0:
		return
	# Hông nằm trong hệ của xương gốc (trục đứng của nó là Z), phải đưa ra hệ của người rồi mới tính.
	var cha := sk.get_bone_parent(sk.find_bone("DEF-hips"))
	var goc: Transform3D = d["global"][cha] if cha >= 0 else Transform3D.IDENTITY
	var mo := float(d["motion"])
	var n_ := maxi(int(a.length * 15.0), 2)
	var khung: Array = []
	var bu := 1.0
	for i in n_ + 1:
		var t := a.length * i / n_
		var hong := goc * Transform3D(Basis(a.rotation_track_interpolate(hr, t)), a.position_track_interpolate(hp, t) * mo)
		var kh := {"hong": hong}
		for s: String in ["L", "R"]:
			var g := hong
			for b: String in ["thigh", "shin", "foot"]:
				g = g * Transform3D(Basis(a.rotation_track_interpolate(tr_[b + s][0], t)), (loc[tr_[b + s][1]] as Transform3D).origin)
				kh[b + s] = g
		var giua: float = ((kh["footL"] as Transform3D).origin.z + (kh["footR"] as Transform3D).origin.z) * 0.5
		for s: String in ["L", "R"]:
			var p: Vector3 = (kh["thigh" + s] as Transform3D).origin
			var k: Vector3 = (kh["shin" + s] as Transform3D).origin
			var f: Vector3 = (kh["foot" + s] as Transform3D).origin
			var x := absf(f.x)
			var dich := Vector3(signf(f.x) * (minf(x, 0.095) + 0.25 * maxf(x - 0.095, 0.0)), f.y, giua + 0.30 * (f.z - giua))
			kh["dich" + s] = dich
			var voi := 0.994 * (p.distance_to(k) + k.distance_to(f))
			bu = minf(bu, sqrt(maxf(voi * voi - Vector2(dich.x - p.x, dich.z - p.z).length_squared(), 0.0)) - (p.y - f.y))
		khung.append(kh)
	var ngon: Vector3 = (loc[sk.find_bone("DEF-toe.L")] as Transform3D).origin
	var ra := {"hp": [], "thighL": [], "thighR": [], "shinL": [], "shinR": [], "footL": [], "footR": []}
	# Ngực người thật dài hơn con rối gốc nên đầu chúi tới: ngả lưng lại một chút, cổ gập bù cho mắt vẫn nhìn ngang.
	var lung: Array = ["DEF-spine.002", "DEF-spine.003", "DEF-neck"].map(func(n: String) -> int: return td.call(n, Animation.TYPE_ROTATION_3D))
	if not lung.has(-1):
		tr_["lung"] = [lung[0], 0]
		tr_["co"] = [lung[2], 0]
		ra["lung"] = []
		ra["co"] = []
	var nga := Basis(Vector3.RIGHT, -0.12)
	var that_lung := (loc[sk.find_bone("DEF-spine.001")] as Transform3D).basis
	for i in n_ + 1:
		var kh: Dictionary = khung[i]
		var hong: Transform3D = kh["hong"]
		for s: String in ["L", "R"]:
			var dui: Transform3D = kh["thigh" + s]
			var cang: Transform3D = kh["shin" + s]
			var ban: Transform3D = kh["foot" + s]
			var a1 := cang.origin - dui.origin
			var a2 := ban.origin - cang.origin
			var r: Vector3 = kh["dich" + s] - (dui.origin + Vector3(0, bu, 0))
			var l1 := a1.length()
			var l2 := a2.length()
			var truc := a1.cross(a2)
			truc = truc.normalized() if truc.length() > 1e-5 else dui.basis.x.normalized()
			var gap := acos(clampf((r.length_squared() - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0)) - a1.angle_to(a2)
			var go := Basis(truc, gap)
			var dua := Basis(Quaternion((a1 + go * a2).normalized(), r.normalized()))
			var mui := ban.basis * ngon
			var xoe := atan2(mui.x, mui.z)
			var them := clampf(xoe * 0.45, -0.26, 0.26) - xoe
			var xoay := Basis(-r.normalized(), them) * dua
			var dui_m := xoay * dui.basis
			var cang_m := xoay * go * cang.basis
			ra["thigh" + s].append((hong.basis.inverse() * dui_m).get_rotation_quaternion())
			ra["shin" + s].append((dui_m.inverse() * cang_m).get_rotation_quaternion())
			ra["foot" + s].append((cang_m.inverse() * Basis(Vector3.UP, them) * ban.basis).get_rotation_quaternion())
		var t := a.length * i / n_
		if ra.has("lung"):
			var g := hong.basis * that_lung
			var q: Array = lung.map(func(k: int) -> Quaternion: return a.rotation_track_interpolate(k, t))
			ra["lung"].append((g.inverse() * nga * g * Basis(q[0])).get_rotation_quaternion())
			g = g * Basis(q[0]) * Basis(q[1])
			ra["co"].append((g.inverse() * nga.inverse() * g * Basis(q[2])).get_rotation_quaternion())
		ra["hp"].append(a.position_track_interpolate(hp, t) + goc.basis.inverse() * Vector3(0, bu / mo, 0))
	for k: String in ra:
		var ti: int = hp if k == "hp" else tr_[k][0]
		for i in range(a.track_get_key_count(ti) - 1, -1, -1):
			a.track_remove_key(ti, i)
		for i in n_ + 1:
			if k == "hp":
				a.position_track_insert_key(ti, a.length * i / n_, ra[k][i])
			else:
				a.rotation_track_insert_key(ti, a.length * i / n_, ra[k][i])


static func _bo_ngon(a: Animation) -> void:
	for i in range(a.get_track_count() - 1, -1, -1):
		var p := str(a.track_get_path(i))
		if p.contains(":DEF-f_") or p.contains(":DEF-thumb"):
			a.remove_track(i)


func _nam(s: String, k: float) -> void:
	for e: Array in _ngon[s]:
		var w := k if k >= 0.9 else clampf(k * float(e[1]), 0.0, 1.0)
		skeleton.set_bone_pose_rotation(e[0], (e[2] as Quaternion).slerp(e[3], w))


## Độ nắm hai bàn tay theo động tác và đồ đang cầm.
func _dat_tay() -> void:
	var a := _upper_name if _upper_target > 0.0 else _cur
	var r := 0.34
	var l := 0.30
	if a.begins_with("Punch"):
		r = 1.0
		l = 1.0
	elif a.begins_with("Swim"):
		r = 0.10
		l = 0.10
	elif a in [A_DRIVE, A_PUSH, A_PICKUP, "u2/Walk_Carry", "u2/Consume", A_CHEST_OPEN, A_MANTLE, "u2/OverhandThrow"]:
		r = 0.55
		l = 0.55
	elif a in [A_SPRINT, A_JOG, A_JUMP, A_JUMP_START]:
		r = 0.50
		l = 0.50
	if weapon != "none":
		r = 1.0
		if weapon == "pistol" and bool(Weapons.GUNS[gun_id].two):
			l = 0.62
	if r != _tay_r:
		_tay_r = r
		_nam("R", r)
	if l != _tay_l:
		_tay_l = l
		_nam("L", l)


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
	_doi_dang()


## Vừa đổi động tác: bàn tay, miệng, mắt theo.
func _doi_dang() -> void:
	_dat_tay()
	if _lui != 0.0 and not STRIDE.has(_cur):
		_dat_lui(0.0)
	set_talking(_cur == A_TALK or _cur == "Sitting_Talking")
	set_eyes_closed(_cur == A_DEATH)


## Vết thương trên người theo phần máu đã mất (0 = lành, 1 = sắp chết).
func set_wounds(missing: float) -> void:
	var k := snappedf(clampf(missing / 0.9, 0.0, 1.0), 0.05)
	if k != _wound and body != null:
		_wound = k
		for mi: MeshInstance3D in [body, _xa, _mat_mu]:
			mi.set_instance_shader_parameter("wound", k)


func wounds() -> float:
	return _wound


## Đi / chạy với nhịp chân khớp tốc độ di chuyển thật (m/s; âm = bước lùi), khỏi trượt chân.
func gait(a: String, ground_speed: float, blend := 0.15) -> void:
	var k := clampf(absf(ground_speed) / float(STRIDE.get(a, absf(ground_speed))), 0.45, 2.6)
	play(a, blend, -k if ground_speed < 0.0 else k)
	_dat_lui(ground_speed)


## Phát lại từ đầu dù đang phát đúng animation đó (dùng cho đòn đánh, phát bắn).
func restart(a: String, blend := 0.1, speed := 1.0) -> void:
	if not anim.has_animation(a):
		return
	_cur = a
	anim.stop()
	anim.play(a, blend)
	anim.speed_scale = speed
	_doi_dang()


## Nằm ngửa nghỉ (giường bệnh): chạy ngược động tác ngồi dậy trong dur giây rồi giữ tư thế nằm. dur = 0: nằm ngay.
const A_LIE := "u2/LayToIdle"

func lie_down(dur: float) -> void:
	if not anim.has_animation(A_LIE):
		return
	_cur = A_LIE
	_doi_dang()
	set_eyes_closed(true)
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
			_bo_ngon(dst)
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
		_order_modifiers()
	if anim_name != _upper_name or _upper_target <= 0.0:
		_dat_tay.call_deferred()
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
			_dat_tay()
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
