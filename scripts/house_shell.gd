class_name HouseShell
extends RefCounted
## AM2 (27/12): vỏ nhà dân có lối vào thật. Từng đoạn tường của một căn nhà (plan) để vỏ nhà (island.gd) và ruột nhà
## (house_kit.gd) cùng đọc một nguồn. Cánh cửa, cánh cửa sổ vào được và khối tối bên trong KHÔNG nằm trong mesh vỏ: gom
## riêng bằng MultiMesh (cores), để khi người chơi tới gần thì ẩn của đúng một căn (scripts/burglary.gd thay bằng cánh mở được).

const V := "res://assets/village/"
const DOOR_AT := Vector3(-0.51, 0.0, -0.08)      # cánh cửa so với đoạn tường
const FLOOR_Y := 0.09                            # mặt sàn tầng trệt so với gốc nhà (gờ móng cao 0,07)
const STOREY := 3.0
const CITY_VARIANTS := 4
## AQ1: dinh thự nhà giàu. variant từ MANOR trở lên là dinh thự (scripts/manor.gd): tầng cao hơn, mặt tiền đối xứng, cửa sau ở bếp.
const MANOR := 1000000
const MANOR_STOREY := 3.6

static var _plans := {}


static func manor(h: Dictionary) -> bool:
	return int(h["variant"]) >= MANOR


## Cao một tầng (m): đoạn tường vẫn 3 m, dinh thự có thêm dải tường phía trên.
static func storey(variant: int) -> float:
	return MANOR_STOREY if variant >= MANOR else STOREY


## Mặt tiền dinh thự: cửa chính giữa, cửa sổ đều nhịp, đối xứng hai bên; góc nhà để tường đặc.
static func _manor_plan(W: int, D: int, floors: int, variant: int) -> Array:
	var out: Array = []
	for f in floors:
		for side in 4:
			var n: int = (W if side < 2 else D) / 2
			for i in n:
				var q := [f, side, i, "Straight", false, "", MANOR_STOREY]
				var mid := mini(i, n - 1 - i)          # đếm từ góc vào: hai bên giống nhau
				if side == 0 and i == n / 2:
					q[3] = "Door_Flat" if f == 0 else "Window_Wide_Flat"
					q[5] = "truoc" if f == 0 else ""
				elif side < 2:
					# Mặt trước và mặt sau: cửa sổ ở mọi đoạn lẻ tính từ góc.
					if mid % 2 == 1 or (side == 0 and absi(i - n / 2) == 1):
						q[3] = "Window_Wide_Flat"
						q[4] = true
				elif mid == 1:
					q[3] = "Window_Wide_Round" if f == 0 and variant % 2 == 0 else "Window_Wide_Flat"
					q[4] = q[3] == "Window_Wide_Flat"
				if side == 1 and f == 0 and i == 1:         # cửa sau, bên +X: vào bếp
					q[3] = "Door_Flat"
					q[4] = false
					q[5] = "sau"
				elif side == 1 and f == 0 and i == n - 2:
					q[3] = "Window_Wide_Flat"           # cửa sổ phòng ăn phía sau: lối trèo vào
					q[4] = false
					q[5] = "so"
				out.append(q)
	return out


## Các đoạn tường: [tầng, mặt (0 trước, 1 sau, 2 +X, 3 -X), thứ tự, kiểu, có cánh chớp, lối vào].
## Lối vào: "" | "truoc" (cửa chính) | "sau" (cửa sau) | "so" (cửa sổ trệt mở được) | "so_tren" (cửa sổ lầu cạnh thang).
static func plan(W: int, D: int, floors: int, brick: bool, variant: int, city := false) -> Array:
	if city and variant < MANOR:
		variant %= CITY_VARIANTS
	var key := ("city_" if city else "") + "%d_%d_%d_%s_%d" % [W, D, floors, brick, variant]
	if _plans.has(key):
		return _plans[key]
	if variant >= MANOR:
		_plans[key] = _manor_plan(W, D, floors, variant)
		return _plans[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var out: Array = []
	for f in floors:
		var bare := brick and f == 0
		for side in 4:
			var n: int = (W if side < 2 else D) / 2
			for i in n:
				var kind := "Straight"
				var shut := false
				if f == 0 and side == 0 and i == n / 2:
					out.append([f, side, i, "Door_Flat", false, "truoc"])
					continue
				if city:
					if rng.randf() < (0.62 if side == 0 else 0.38):
						kind = "Window_Wide_Flat"
					elif not bare and rng.randf() < 0.3:
						kind = "WoodGrid"
					if kind == "Window_Wide_Flat" and side == 0:
						shut = rng.randf() < 0.5
				else:
					var r := rng.randf()
					if r < 0.40:
						kind = "Window_Wide_Flat"
					elif r < 0.58:
						kind = "Window_Wide_Round"
					elif r < 0.70:
						kind = "Window_Thin_Round"
					elif r < 0.80 and not bare:
						kind = "WoodGrid"
					if kind.begins_with("Window"):
						shut = rng.randf() < 0.6
				out.append([f, side, i, kind, shut, ""])
	# Lối phía sau: cửa sau hoặc cửa sổ mở được.
	var h := absi(hash(key + "_loi"))
	# Nhà có lầu: cầu thang trong nhà nằm sát vách -X, cửa sau tránh góc đó (cánh cửa mở vào sẽ chắn đầu thang).
	var back := h % (W / 2 - 1 if floors > 1 else W / 2)
	var door := (h / 7) % 5 < 2
	# Nhà có thang bên hông: cửa sổ lầu ngay cạnh thang.
	var up := -1
	if floors >= 2 and ladder(variant, city):
		up = D / 4 if D % 4 != 0 else D / 4 - 1
	for q: Array in out:
		if int(q[0]) == 0 and int(q[1]) == 1 and int(q[2]) == back:
			q[3] = "Door_Flat" if door else "Window_Wide_Flat"
			q[4] = false
			q[5] = "sau" if door else "so"
		elif int(q[0]) == 1 and int(q[1]) == 2 and int(q[2]) == up:
			q[3] = "Window_Wide_Flat"
			q[4] = false
			q[5] = "so_tren"
		elif int(q[1]) == 2 and up >= 0 and int(q[2]) in [up, up + 1 if D % 4 == 0 else up - 1]:
			q[4] = false      # cánh chớp mở ra sẽ đâm vào thang
	_plans[key] = out
	return out


## Căn W x D đứng ở p (toạ độ đảo) có cách mọi căn đã có ít nhất `gap` m không (hai hình chữ nhật xoay bất kỳ)? true = chạm.
static func hits(homes: Array, p: Vector2, yaw: float, W: int, D: int, gap: float) -> bool:
	var a := [p, Vector2(cos(yaw), -sin(yaw)), (W + gap) * 0.5, (D + gap) * 0.5]
	for h: Dictionary in homes:
		var at: Vector3 = h["at"]
		var y: float = h["yaw"]
		var b := [Vector2(at.x, at.z), Vector2(cos(y), -sin(y)), (int(h["W"]) + gap) * 0.5, (int(h["D"]) + gap) * 0.5]
		var d: Vector2 = (b[0] as Vector2) - p
		if d.length() > 24.0:
			continue
		var apart := false
		for q: Array in [a, b]:
			for k in 2:
				var ax: Vector2 = q[1] if k == 0 else (q[1] as Vector2).orthogonal()
				var r := 0.0
				for o: Array in [a, b]:
					r += absf(ax.dot(o[1])) * float(o[2]) + absf(ax.dot((o[1] as Vector2).orthogonal())) * float(o[3])
				apart = apart or absf(d.dot(ax)) >= r
		if not apart:
			return true
	return false


static func ladder(variant: int, city: bool) -> bool:
	return false if variant >= MANOR else variant % CITY_VARIANTS == 0 if city else variant % 3 == 0


## Thang bên hông đứng ở ranh giữa hai đoạn tường, cạnh cửa sổ lầu mở được (z cục bộ của nhà).
static func ladder_z(D: int) -> float:
	return 0.0 if D % 4 == 0 else 1.0


static func seg_xf(W: int, D: int, q: Array) -> Transform3D:
	var side := int(q[1])
	var n: int = (W if side < 2 else D) / 2
	var off := -n + 1.0 + 2.0 * int(q[2])
	var y := int(q[0]) * (float(q[6]) if q.size() > 6 else STOREY)
	match side:
		0:
			return Transform3D(Basis(), Vector3(off, y, D * 0.5))
		1:
			return Transform3D(Basis(Vector3.UP, PI), Vector3(-off, y, -D * 0.5))
		2:
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(W * 0.5, y, -off))
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-W * 0.5, y, off))


# ---------- Mảnh vỏ ----------

## Cửa sổ rộng tách đôi: khung bao + bệ (ở lại trong vỏ) và cánh kính (rời, mở được). `half` -1 / 1: riêng nửa cánh trái / phải.
static func window_part(sash: bool, half := 0, glass := true) -> String:
	var key := "am2:%s%d%s" % ["canh" if sash else "khung", half, "" if glass else "k"]
	if Island._piece_cache.has(key):
		return key
	var out: Array = []
	for e: Array in Island._pieces(V + "Window_Wide_Flat1.gltf"):
		var src: Mesh = e[0]
		var am := ArrayMesh.new()
		for s in src.get_surface_count():
			var m := src.surface_get_material(s)
			var is_glass := m != null and m.resource_name == "MI_WindowGlass"
			if is_glass and (not sash or not glass):
				continue
			var a := src.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for i in range(0, ix.size(), 3):
				var c := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0
				var inner := absf(v[ix[i]].x) < 0.531 and absf(v[ix[i + 1]].x) < 0.531 and absf(v[ix[i + 2]].x) < 0.531 \
					and v[ix[i]].z > -0.06 and v[ix[i + 1]].z > -0.06 and v[ix[i + 2]].z > -0.06 and c.y > 1.075 and c.y < 2.42 and absf(c.z) < 0.06
				if inner != sash or (half != 0 and signf(c.x if absf(c.x) > 0.002 else 0.001) != float(half)):
					continue
				keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
			if keep.is_empty():
				continue
			a[Mesh.ARRAY_INDEX] = keep
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			am.surface_set_material(am.get_surface_count() - 1, m)
		out.append([am, e[1]])
	Island._piece_cache[key] = out
	return key


## Cánh cửa: có kính (cánh thật mở được) hoặc bỏ kính (bản xa, gom MultiMesh).
static func door_part(model: String, glass: bool) -> String:
	if glass:
		return V + model + ".gltf"
	var key := "am2:cua_" + model
	if Island._piece_cache.has(key):
		return key
	var out: Array = []
	for e: Array in Island._pieces(V + model + ".gltf"):
		var src: Mesh = e[0]
		var am := ArrayMesh.new()
		for s in src.get_surface_count():
			var m := src.surface_get_material(s)
			if m != null and m.resource_name == "MI_WindowGlass":
				continue
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
			am.surface_set_material(am.get_surface_count() - 1, m)
		out.append([am, e[1]])
	Island._piece_cache[key] = out
	return key


static func front_door(variant: int, city: bool) -> String:
	if variant >= MANOR:
		return "Door_4_Flat"
	return "Door_1_Flat" if city or variant % 2 == 0 else "Door_4_Flat"


# ---------- Phần rời: khối tối, cánh cửa, cánh cửa sổ ----------

## [[loại, biến đổi trong khung nhà]] của một căn.
static func loose(W: int, D: int, floors: int, brick: bool, variant: int, city: bool) -> Array:
	var top := floors * storey(variant)
	# Khối tối bên trong (để nhìn qua cửa sổ không thấy xuyên nhà).
	var out: Array = [["dark", Transform3D(Basis().scaled(Vector3(W - 0.7, top - 0.1, D - 0.7)), Vector3(0, top * 0.5, 0))]]
	for q: Array in plan(W, D, floors, brick, variant, city):
		match str(q[5]):
			"truoc":
				out.append([front_door(variant, city), seg_xf(W, D, q) * Transform3D(Basis(), DOOR_AT)])
			"sau":
				out.append(["Door_1_Flat", seg_xf(W, D, q) * Transform3D(Basis(), DOOR_AT)])
			"so", "so_tren":
				out.append(["sash", seg_xf(W, D, q)])
	return out


static func _loose_mesh(kind: String) -> Mesh:
	match kind:
		"dark":
			if not Island._house_cache.has("am2_dark"):
				var bm := BoxMesh.new()
				bm.material = Island._mat(Color(0.05, 0.04, 0.04), 1.0)
				Island._house_cache["am2_dark"] = bm
			return Island._house_cache["am2_dark"]
		"sash":
			return Island._merged(window_part(true, 0, false))
	return Island._merged(door_part(kind, false))


## Gom phần rời của các căn `homes` thành vài MultiMesh đặt tại `mid` (toạ độ đảo). Mỗi căn nhớ [node, số thứ tự, biến đổi].
static func put_cores(isl: Island, homes: Array, mid: Vector3, far: float) -> void:
	var by := {}
	for h: Dictionary in homes:
		h["core"] = []
		HouseVeil.put(isl, h)
		var xf := Transform3D(Basis(Vector3.UP, float(h["yaw"])), (h["at"] as Vector3) - mid)
		for q: Array in loose(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]):
			if not by.has(q[0]):
				by[q[0]] = []
			(by[q[0]] as Array).append([h, xf * (q[1] as Transform3D)])
	for kind: String in by:
		var list: Array = by[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _loose_mesh(kind)
		mm.instance_count = list.size()
		var mi := MultiMeshInstance3D.new()
		mi.name = "HomeCore"
		mi.multimesh = mm
		mi.position = mid
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = 10.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in list.size():
			mm.set_instance_transform(i, list[i][1])
			(list[i][0]["core"] as Array).append([mi, i, list[i][1]])
		isl.add_child(mi)


## Hiện / ẩn phần rời của một căn (ẩn khi đã có cánh cửa thật và ruột nhà).
static func show_core(h: Dictionary, on: bool, only_dark := false) -> void:
	if not only_dark:
		HouseVeil.turn(h, on)
	for c: Array in h.get("core", []):
		var mi: MultiMeshInstance3D = c[0]
		if not is_instance_valid(mi) or only_dark and not (mi.multimesh.mesh is BoxMesh):
			continue
		mi.multimesh.set_instance_transform(int(c[1]), c[2] if on else Transform3D(Basis().scaled(Vector3.ONE * 0.0001), (c[2] as Transform3D).origin + Vector3(0, 0.5, 0)))


# ---------- Bậc cửa ----------

const RISE := 0.19
const RUN := 0.27

## Bậc đá từ ngưỡng cửa xuống mặt đất: [[tâm trong khung nhà, cỡ]]. `z0`, `y0`: mép và mặt của bậc cuối đã có sẵn.
## Trả {boxes, foot (z, y chân bậc trong khung nhà)}.
static func steps(isl: Island, at: Vector3, yaw: float, xf: Transform3D, z0: float, y0: float) -> Dictionary:
	var w := Transform3D(Basis(Vector3.UP, yaw), at) * xf
	var boxes: Array = []
	var z := z0
	var y := y0
	for k in 14:
		var q := w * Vector3(0, 0, z + RUN * 0.5)
		var g := isl.height_local(q.x, q.z) - at.y
		if y - g < 0.24:
			break
		y -= RISE
		var low := minf(g, y) - 0.35
		boxes.append([xf * Transform3D(Basis(), Vector3(0, (y + low) * 0.5, z + RUN * 0.5)), Vector3(1.5, y - low, RUN + 0.02)])
		z += RUN
	return {"boxes": boxes, "z": z, "y": y}
