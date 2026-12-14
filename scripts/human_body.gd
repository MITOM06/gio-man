class_name HumanBody
extends RefCounted
## Thân người có da / mặt / mắt / tóc: Quaternius Universal Base Characters (CC0, bản miễn phí chỉ có dáng "Superhero").
## Bộ UBC cùng cấu trúc xương với Universal Animation Library nhưng tên xương kiểu Unreal và tỉ lệ khác
## (nam cao 1,81 m, chân dài hơn; nữ tay ngắn hơn ~10 cm). Cách ghép:
## - Xương UAL1 giữ nguyên HƯỚNG lúc đứng nghỉ (animation UAL chỉ đặt góc xoay nên chạy đúng như cũ),
##   còn VỊ TRÍ khớp dời về chỗ khớp của UBC ("rest lai"). Vị trí hông trong animation nhân motion_scale
##   cho chân dài / ngắn hơn vẫn chạm đất.
## - Mesh UBC buộc lại vào xương UAL1, bind pose = nghịch đảo rest lai → lúc đứng nghỉ mesh y như bản gốc.
## - Mắt, lông mày, tóc, râu chỉ bám xương đầu → chép ra mesh tĩnh để Human gộp với mũ thành một mesh.
## - Toạ độ lúc đứng nghỉ (tư thế chữ T) của từng đỉnh ghi vào CUSTOM0 để shader tô quần áo theo vùng.
## - Quần áo rộng (O5b): đỉnh chỗ có vải được dời ra dáng áo / quần rộng lúc đứng nghỉ (HumanCloth); mỗi kiểu
##   (tay dài / ngắn, ủng / giày, cổ chữ V, thắt lưng) một mesh dùng chung theo giới, xem body_mesh().

const DIR := "res://assets/ubc/"
const BODY_FILE := {"m": "Superhero_Male_FullBody.gltf", "f": "Superhero_Female_FullBody.gltf"}
const HAIR_FILE := {
	"buzzed": "Hair_Buzzed", "parted": "Hair_SimpleParted", "beard": "Hair_Beard",
	"long": "Hair_Long", "buns": "Hair_Buns", "buzzed_f": "Hair_BuzzedFemale",
}
## Kiểu tóc theo giới (tóc UBC dựng sẵn cho đầu nam hoặc nữ, không dùng chéo được).
const HAIR_STYLES := {"m": ["parted", "buzzed", "parted", "none"], "f": ["long", "buns", "long"]}
## Loại vân trong shader đầu: 0 màu trơn (mũ), 1 tóc kiểu 1, 2 tóc kiểu 2, 3 mắt, 4 nón lá.
const K_FLAT := 0
const K_HAIR1 := 1
const K_HAIR2 := 2
const K_EYE := 3
const K_STRAW := 4      # nón lá (UV.x vành → chóp, UV.y góc)

const HumanCloth := preload("res://scripts/human_cloth.gd")
const BODY_SHADER := "res://shaders/human_body.gdshader"
## Số vòng làm mượt thân dưới quần áo (càng nhiều càng bớt cơ bắp, thân gầy đi một chút).
const SMOOTH_ITER := 20
const HEAD_SHADER := "res://shaders/human_body_head.gdshader"

static var _ual_global: Array = []     # rest toàn cục của bộ xương UAL1 gốc (chưa dời khớp)
static var _ual_names: Array = []
static var _data := {}                  # "m" / "f" → Dictionary
static var _head_mat: ShaderMaterial


## Tên xương UBC (Unreal) → tên xương UAL1 (Rigify). Xương *_leaf (đầu ngón) gộp về đốt cuối.
static func ue_to_def(n: String) -> String:
	if Human.UAL2_BONES.has(n):
		return Human.UAL2_BONES[n]
	var parts := n.split("_")
	# index_04_leaf_l, ball_leaf_l → đốt trước nó.
	if parts.size() >= 3 and parts[parts.size() - 2] == "leaf":
		if parts[0] == "ball":
			return Human.UAL2_BONES["ball_" + parts[parts.size() - 1]]
		return ue_to_def("%s_03_%s" % [parts[0], parts[parts.size() - 1]])
	if parts.size() == 3 and parts[0] in ["index", "middle", "ring", "pinky", "thumb"]:
		var side := parts[2].to_upper()
		var k := int(parts[1])
		if parts[0] == "thumb":
			return "DEF-thumb.0%d.%s" % [k, side]
		return "DEF-f_%s.0%d.%s" % [parts[0], k, side]
	return ""


## Rest toàn cục gốc của UAL1 (để đặt vũ khí / mũ theo toạ độ cũ). sk = bộ xương vừa tạo, chưa sửa.
static func remember_ual(sk: Skeleton3D) -> void:
	if not _ual_global.is_empty():
		return
	for i in sk.get_bone_count():
		_ual_global.append(sk.get_bone_global_rest(i))
		_ual_names.append(sk.get_bone_name(i))


static func ual_global_rest(bone: int) -> Transform3D:
	return _ual_global[bone]


## Dữ liệu dùng chung theo giới ("m" / "f"): rest lai, mesh thân, skin, phần đầu, vật liệu.
static func data(g: String, sk: Skeleton3D) -> Dictionary:
	remember_ual(sk)
	if _data.has(g):
		return _data[g]
	var inst: Node = (load(DIR + BODY_FILE[g]) as PackedScene).instantiate()
	var usk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	var n := _ual_global.size()
	# --- Rest lai: hướng của UAL1, vị trí khớp của UBC ---
	var glob: Array = []
	var local: Array = []
	for i in n:
		var ue := -1
		for j in usk.get_bone_count():
			if ue_to_def(usk.get_bone_name(j)) == _ual_names[i] and not usk.get_bone_name(j).contains("leaf"):
				ue = j
				break
		var ug: Transform3D = _ual_global[i]
		var pos := usk.get_bone_global_rest(ue).origin if ue >= 0 else ug.origin
		var gh := Transform3D(ug.basis, pos)
		glob.append(gh)
		var p := sk.get_bone_parent(i)
		local.append((glob[p] as Transform3D).affine_inverse() * gh if p >= 0 else gh)
	var hips := sk.find_bone("DEF-hips")
	var d := {
		"global": glob, "local": local,
		"motion": (glob[hips] as Transform3D).origin.y / (_ual_global[hips] as Transform3D).origin.y,
		"parts": {},
	}
	# --- Mốc cơ thể (toạ độ đứng nghỉ) cho shader quần áo ---
	var y := func(b: String) -> float: return (glob[sk.find_bone(b)] as Transform3D).origin.y
	var x := func(b: String) -> float: return absf((glob[sk.find_bone(b)] as Transform3D).origin.x)
	var land := {
		"waist": y.call("DEF-hips") + 0.07,
		"sash_h": 0.105,
		"collar": y.call("DEF-neck") - 0.005,
		"shoulder_x": x.call("DEF-upper_arm.L") - 0.03,
		"armpit_y": y.call("DEF-spine.003") - 0.03,
		"elbow_x": x.call("DEF-forearm.L"),
		"wrist_x": x.call("DEF-hand.L") - 0.012,
		"knee": y.call("DEF-shin.L"),
		"ankle": y.call("DEF-foot.L"),
	}
	d["land"] = land
	# --- Mesh thân: đổi chỉ số xương sang UAL1, thêm toạ độ đứng nghỉ vào CUSTOM0 ---
	var skin := Skin.new()
	for i in n:
		skin.add_named_bind(_ual_names[i], (glob[i] as Transform3D).affine_inverse())
	d["skin"] = skin
	for c in usk.get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		var remap := PackedInt32Array()
		for b in mi.skin.get_bind_count():
			remap.append(_ual_names.find(ue_to_def(str(mi.skin.get_bind_name(b)))))
		var a := mi.mesh.surface_get_arrays(0)
		var mat := mi.mesh.surface_get_material(0)
		var mname := mat.resource_name if mat != null else ""
		if mname.begins_with("MI_Superhero"):
			d["base"] = _body_base(a, remap, land)
			HumanCloth.add_landmarks(land, d["base"]["wpos"], g == "f")
			var top := 0.0
			for p: Vector3 in (d["base"]["v"] as PackedVector3Array):
				top = maxf(top, p.y)
			d["top"] = top
		elif mname == "MI_Eyes":
			d["parts"]["eyes"] = _part(a, K_EYE)
		else:
			d["parts"]["brows"] = _part(a, K_HAIR2 if mname == "MI_Hair_2" else K_HAIR1)
	inst.free()
	# --- Tóc, râu (chỉ bám xương đầu) ---
	for style: String in HAIR_FILE:
		var file: String = HAIR_FILE[style]
		var female_hair := style in ["long", "buns", "buzzed_f"]
		if female_hair != (g == "f"):
			continue
		var hi: Node = (load(DIR + file + ".gltf") as PackedScene).instantiate()
		var hm := hi.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var hmat := hm.mesh.surface_get_material(0)
		d["parts"][style] = _part(hm.mesh.surface_get_arrays(0), K_HAIR2 if hmat != null and hmat.resource_name == "MI_Hair_2" else K_HAIR1)
		hi.free()
	var mats: Array = []
	for tone: String in ["light", "dark"]:
		var sm := ShaderMaterial.new()
		sm.shader = load(BODY_SHADER)
		sm.set_shader_parameter("skin_albedo", load(DIR + "body_%s_%s.jpg" % [g, tone]))
		sm.set_shader_parameter("skin_normal", load(DIR + "body_%s_normal.jpg" % g))
		sm.set_shader_parameter("skin_rough", load(DIR + "body_%s_rough.jpg" % g))
		for k: String in land:
			sm.set_shader_parameter(k, land[k])
		mats.append(sm)
	d["mats"] = mats
	d["variants"] = {}
	d["female"] = g == "f"
	_data[g] = d
	return d


## Mesh thân đã mặc đồ theo kiểu (dùng chung cho mọi người cùng giới, cùng kiểu).
## flags: sleeves (tay dài), boots (ủng cao), neck (cổ chữ V), sash (thắt lưng).
static func body_mesh(d: Dictionary, flags: Dictionary) -> ArrayMesh:
	var f := flags.duplicate()
	f["female"] = d["female"]
	var key := "%d%d%d%d" % [int(f.get("sleeves", true)), int(f.get("boots", false)), int(f.get("neck", false)), int(f.get("sash", true))]
	var vs: Dictionary = d["variants"]
	if not vs.has(key):
		vs[key] = HumanCloth.build(d["base"], d["land"], f)
	return vs[key]


## Áp rest lai lên bộ xương UAL1 của một người.
static func apply(sk: Skeleton3D, d: Dictionary) -> void:
	var local: Array = d["local"]
	for i in local.size():
		sk.set_bone_rest(i, local[i])
	sk.reset_bone_poses()
	sk.motion_scale = d["motion"]


## Thân đã làm mượt (chưa mặc đồ): mảng theo đỉnh + đỉnh hàn (trùng vị trí ở đường nối UV) + láng giềng.
static func _body_base(a: Array, remap: PackedInt32Array, land: Dictionary) -> Dictionary:
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	for k in bones.size():
		bones[k] = maxi(0, remap[bones[k]])
	var sm := _smooth_body(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TANGENT], a[Mesh.ARRAY_INDEX], land)
	sm["uv"] = a[Mesh.ARRAY_TEX_UV]
	sm["bones"] = bones
	sm["weights"] = a[Mesh.ARRAY_WEIGHTS]
	sm["idx"] = a[Mesh.ARRAY_INDEX]
	return sm


## Bớt cơ bắp "siêu anh hùng" ở chỗ có quần áo che: làm mượt vị trí + pháp tuyến (Laplace, hàn đỉnh trùng
## vị trí ở đường nối UV để không nứt). Mặt, cổ, bàn tay, bàn chân giữ nguyên.
static func _smooth_body(v: PackedVector3Array, nrm: PackedVector3Array, tan: PackedFloat32Array, idx: PackedInt32Array, land: Dictionary) -> Dictionary:
	var weld := {}
	var wid := PackedInt32Array()
	wid.resize(v.size())
	var wpos := PackedVector3Array()
	for k in v.size():
		var key := Vector3i(roundi(v[k].x * 2000.0), roundi(v[k].y * 2000.0), roundi(v[k].z * 2000.0))
		if not weld.has(key):
			weld[key] = wpos.size()
			wpos.append(v[k])
		wid[k] = weld[key]
	var nw := wpos.size()
	# Trọng số làm mượt theo vùng (toạ độ đứng nghỉ).
	var collar: float = land["collar"]
	var wrist: float = land["wrist_x"]
	var ankle: float = land["ankle"]
	var elbow: float = land["elbow_x"]
	var mask := PackedFloat32Array()
	mask.resize(nw)
	for i in nw:
		var p := wpos[i]
		var ax := absf(p.x)
		var m := 1.0
		if ax > float(land["shoulder_x"]) and p.y > float(land["armpit_y"]):
			m = 1.0 - smoothstep(elbow - 0.05, wrist - 0.04, ax) * 0.75
			m *= 1.0 - smoothstep(wrist - 0.05, wrist - 0.02, ax)
		else:
			m *= 1.0 - smoothstep(collar - 0.10, collar - 0.03, p.y)
			# Bàn chân luôn đi giày / ủng: mượt bớt ngón chân, giữ đế (mặt dưới) phẳng.
			m *= lerpf(0.6, 1.0, smoothstep(ankle + 0.03, ankle + 0.09, p.y))
		mask[i] = m
	# Láng giềng dạng nén (CSR) cho vòng lặp nhanh.
	var sets: Array = []
	sets.resize(nw)
	for i in nw:
		sets[i] = {}
	for t in range(0, idx.size(), 3):
		for e in 3:
			var a0 := wid[idx[t + e]]
			var b0 := wid[idx[t + (e + 1) % 3]]
			(sets[a0] as Dictionary)[b0] = true
			(sets[b0] as Dictionary)[a0] = true
	var off := PackedInt32Array()
	off.resize(nw + 1)
	var flat := PackedInt32Array()
	for i in nw:
		off[i] = flat.size()
		for j: int in (sets[i] as Dictionary):
			flat.append(j)
	off[nw] = flat.size()
	var lam := PackedFloat32Array()
	lam.resize(nw)
	var active := PackedInt32Array()
	for i in nw:
		lam[i] = 0.55 * mask[i]
		if mask[i] > 0.001 and off[i + 1] > off[i]:
			active.append(i)
	for it in SMOOTH_ITER:
		var nxt := wpos.duplicate()
		for i in active:
			var c := Vector3.ZERO
			for q in range(off[i], off[i + 1]):
				c += wpos[flat[q]]
			nxt[i] = wpos[i].lerp(c / float(off[i + 1] - off[i]), lam[i])
		wpos = nxt
	# Thêm nhiều vòng riêng cho bàn chân: ngón chân sâu, mượt ít thì giày vẫn lộ ngón.
	var feet := PackedInt32Array()
	for i in active:
		if wpos[i].y < ankle + 0.05:
			feet.append(i)
	for it in 40:
		var nxt2 := wpos.duplicate()
		for i in feet:
			var c2 := Vector3.ZERO
			for q in range(off[i], off[i + 1]):
				c2 += wpos[flat[q]]
			var tgt := c2 / float(off[i + 1] - off[i])
			tgt.y = maxf(tgt.y, wpos[i].y - 0.002)   # không kéo xuống dưới đế
			nxt2[i] = wpos[i].lerp(tgt, 0.6)
		wpos = nxt2
	# Pháp tuyến mới theo mặt (cộng theo diện tích), trộn với pháp tuyến gốc theo trọng số.
	var wn := PackedVector3Array()
	wn.resize(nw)
	for t in range(0, idx.size(), 3):
		var pa := wpos[wid[idx[t]]]
		var fn := (wpos[wid[idx[t + 1]]] - pa).cross(wpos[wid[idx[t + 2]]] - pa)
		for e in 3:
			wn[wid[idx[t + e]]] += fn
	var ov := PackedVector3Array()
	ov.resize(v.size())
	var on := PackedVector3Array()
	on.resize(v.size())
	var ot := tan.duplicate()
	for k in v.size():
		var i := wid[k]
		ov[k] = wpos[i]
		var n0 := nrm[k]
		var n1 := wn[i].normalized()
		if n1.dot(n0) < 0.0:
			n1 = -n1
		var nn := n0.slerp(n1, mask[i]).normalized() if n1.length() > 0.5 else n0
		on[k] = nn
		var tt := Vector3(tan[k * 4], tan[k * 4 + 1], tan[k * 4 + 2])
		tt = (tt - nn * nn.dot(tt)).normalized()
		ot[k * 4] = tt.x
		ot[k * 4 + 1] = tt.y
		ot[k * 4 + 2] = tt.z
	return {"v": ov, "n": on, "t": ot, "wid": wid, "wpos": wpos, "off": off, "flat": flat}


## Phần đầu tĩnh (toạ độ model lúc đứng nghỉ).
static func _part(a: Array, kind: int) -> Dictionary:
	var idx: Variant = a[Mesh.ARRAY_INDEX]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var box := AABB(v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(p)
	return {
		"v": v, "n": a[Mesh.ARRAY_NORMAL], "t": a[Mesh.ARRAY_TANGENT], "uv": a[Mesh.ARRAY_TEX_UV],
		"i": idx if idx != null else PackedInt32Array(range(v.size())), "kind": kind, "aabb": box,
	}


static func head_material() -> ShaderMaterial:
	if _head_mat == null:
		_head_mat = ShaderMaterial.new()
		_head_mat.shader = load(HEAD_SHADER)
		_head_mat.set_shader_parameter("hair1", load(DIR + "hair1_albedo.jpg"))
		_head_mat.set_shader_parameter("hair1_n", load(DIR + "hair1_normal.jpg"))
		_head_mat.set_shader_parameter("hair2", load(DIR + "hair2_albedo.jpg"))
		_head_mat.set_shader_parameter("hair2_n", load(DIR + "hair2_normal.jpg"))
		_head_mat.set_shader_parameter("eye", load(DIR + "eye_brown.jpg"))
	return _head_mat


## Bộ gộp mesh đầu: thêm từng phần (đã đổi sang toạ độ đích), commit một lần.
class HeadBuilder:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()

	## Phần có sẵn UV / tangent (mắt, tóc). push = đẩy đỉnh ra theo pháp tuyến (khăn trùm lên tóc).
	func add_part(p: Dictionary, col: Color, rough: float, xf := Transform3D.IDENTITY, kind := -1, push := 0.0) -> void:
		var base := v.size()
		var pv: PackedVector3Array = p["v"]
		var pn: PackedVector3Array = p["n"]
		var pt: PackedFloat32Array = p["t"] if p["t"] != null else PackedFloat32Array()
		var puv: PackedVector2Array = p["uv"] if p["uv"] != null else PackedVector2Array()
		var k: int = p["kind"] if kind < 0 else kind
		for i in pv.size():
			var nn := (xf.basis * pn[i]).normalized()
			v.append(xf * pv[i] + nn * push)
			n.append(nn)
			if pt.size() >= (i + 1) * 4:
				var tt := (xf.basis * Vector3(pt[i * 4], pt[i * 4 + 1], pt[i * 4 + 2])).normalized()
				t.append_array([tt.x, tt.y, tt.z, pt[i * 4 + 3]])
			else:
				var tt2 := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized()
				t.append_array([tt2.x, tt2.y, tt2.z, 1.0])
			c.append(col)
			uv.append(puv[i] if i < puv.size() else Vector2.ZERO)
			uv2.append(Vector2(k, rough))
		for i2 in (p["i"] as PackedInt32Array):
			idx.append(base + i2)

	## Mesh tự dựng (mũ): màu trơn, hoặc kind khác kèm UV của mesh (nón lá).
	func add_mesh(mesh: Mesh, col: Color, rough: float, xf: Transform3D, kind := K_FLAT) -> void:
		for si in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(si)
			var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ii: Variant = a[Mesh.ARRAY_INDEX]
			add_part({"v": vv, "n": a[Mesh.ARRAY_NORMAL], "t": null, "uv": a[Mesh.ARRAY_TEX_UV] if kind != K_FLAT else null,
				"i": ii if ii != null and (ii as PackedInt32Array).size() > 0 else PackedInt32Array(range(vv.size())), "kind": kind},
				col, rough, xf)

	func commit() -> ArrayMesh:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = t
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m
