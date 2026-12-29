class_name ShipWreck
extends Node
## Tàu nổ lúc bắt đầu chìm (AA8): ván, xà, sắt vụn của tàu văng lên trời; thân tàu GÃY ĐÔI (hai nửa tách ra, chỗ gãy
## chúc xuống nước, mũi và đuôi chổng lên) hoặc TOÁC MỘT LỖ LỚN bên mạn. Kho thuốc súng nổ (sink_speed > 1)
## thì chắc chắn gãy đôi. Lưới của tàu được cắt ngay lúc này (chỉ đổi danh sách tam giác), lưới gốc dùng chung
## giữa các tàu nên không bị sửa: tạo lưới mới rồi giấu nút cũ.
## Đặt meta "sink_style" = "break" / "hole" trước khi chìm để ép kiểu (kịch bản thử).

const BREAK_CHANCE := 0.55
const FAR := 700.0              # xa hơn chừng này thì không cắt lưới (nhìn không ra)

static var last_ms := 0.0       # thời gian cắt lưới lần gần nhất (cho kịch bản thử)

var halves: Array = []          # [{node, centre, sign}]
var t := 0.0


static func blow(s: Ship) -> void:
	var w := s.get_parent()
	var cam := s.get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to(s.global_position) > FAR:
		return
	var p: Dictionary = s.prof
	var big := s.sink_speed > 1.0
	var frame := s.visual.global_basis.orthonormalized()
	var centre := s.visual.global_transform * Vector3(0, ShipBuilder.deck_y(p, 0.5) + 0.5, ShipLayout.z_of(p, 0.5))
	var scale := clampf(s.half_len / 14.0, 0.5, 1.5) * (1.3 if big else 1.0)
	var power := 1.15 if big else 1.0
	var deb := WreckDebris.pool(w)
	var hw := s.half_beam * 0.8
	var hl := s.half_len * 0.55
	# AH3: chỉ văng mảnh của chính con tàu (mảng ván vỏ, xương sườn, khúc cột / xà, sắt vụn); không văng thùng, hòm.
	deb.launch(WreckDebris.PLANK, int(10 * scale) + 2, centre, frame, hw, hl, power)
	deb.launch(WreckDebris.RIB, int(5 * scale) + 1, centre, frame, hw, hl, power)
	deb.launch(WreckDebris.SPAR, int(6 * scale) + 1, centre, frame, hw, hl, power)
	if int(s.spec.get("guns", 0)) > 0:
		deb.launch(WreckDebris.IRON, int(5 * scale) + 1, centre, frame, hw, hl, power)
	var paint: Color = ShipBuilder.colors(s.spec, s.faction)["hull"]
	for k in 3:
		Splinters.pool(w).planks(centre + frame.z * (k - 1) * hl, Vector3.UP, int(9 * scale), paint.lerp(FX.RAW_WOOD, 0.3), FX.RAW_WOOD, 1.6 * power, clampf(scale, 0.8, 1.3))
	var style := str(s.get_meta("sink_style", "break" if big or randf() < BREAK_CHANCE else "hole"))
	var t0 := Time.get_ticks_usec()
	if style == "break":
		_break(s)
	else:
		_hole(s)
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


# ---------- Gãy đôi ----------

static func _break(s: Ship) -> void:
	var p: Dictionary = s.prof
	# Chỗ gãy quanh giữa thân, tránh trúng ngay gốc cột buồm.
	var z0 := 0.0
	for k in 8:
		z0 = ShipLayout.z_of(p, randf_range(0.4, 0.62))
		var clear := true
		for mz: float in p.get("mast_z", []):
			clear = clear and absf(mz - z0) > 1.8
		if clear:
			break
	s.set_meta("broken", z0)
	var w := ShipWreck.new()
	var roll := randf_range(-0.07, 0.07)
	for sign: float in [-1.0, 1.0]:         # -1 = nửa mũi (z < z0), 1 = nửa đuôi
		var half := Node3D.new()
		half.name = "Half%d" % (0 if sign < 0.0 else 1)
		s.visual.add_child(half)
		var centre := Vector3(0, 0, (z0 + sign * s.half_len) * 0.5)
		w.halves.append({"node": half, "centre": centre, "sign": sign, "roll": roll * -sign})
	var fore: Node3D = w.halves[0].node
	var aft: Node3D = w.halves[1].node
	var cut := func(v: Vector3) -> float: return v.z - z0 - _jag(v.x, v.y)
	_split_children(s, s.visual, Transform3D.IDENTITY, fore, aft, z0, cut)
	_stubs(s, fore, z0, 1.0)
	_stubs(s, aft, z0, -1.0)
	s.add_child(w)
	var at := s.visual.global_transform * Vector3(0, ShipBuilder.deck_y(p, ShipLayout.t_of(p, z0)) - 0.5, z0)
	FX.explosion(s.get_parent(), at, clampf(s.half_len / 16.0, 0.8, 1.4))
	Sfx.play("hit", at, 9.0)


## Mép gãy lởm chởm.
static func _jag(x: float, y: float) -> float:
	return sin(x * 2.3 + y) * 0.55 + sin(y * 3.7 - x * 0.9) * 0.45 + sin(x * 6.1 + y * 5.3) * 0.3


static func _split_children(s: Ship, parent: Node3D, xf: Transform3D, fore: Node3D, aft: Node3D, z0: float, cut: Callable) -> void:
	var sails: Array = (s.built["sails"] as Array).map(func(d: Dictionary) -> Node: return d["node"])
	for n: Node in parent.get_children():
		var c := n as Node3D
		if c == null or c == fore or c == aft or c is PlayerCharacter:
			continue
		var here := xf * c.transform
		if c == s.built.get("hold"):
			_split_children(s, c, here, fore, aft, z0, cut)
			continue
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh is ArrayMesh and not (mi in sails) and mi != s.built.get("wheel") and not str(mi.name).begins_with("DeckBoat") and not str(mi.name).begins_with("SkidBoat") and mi.get_child_count() == 0:
			var box := here * mi.mesh.get_aabb()
			if box.position.z < z0 + 1.4 and box.end.z > z0 - 1.4:
				if not mi.visible:
					continue
				var parts := _cut_mesh(mi.mesh, here, cut, false, z0)
				for side in 2:
					if parts[side] != null:
						var half := MeshInstance3D.new()
						half.mesh = parts[side]
						half.material_override = mi.material_override
						half.cast_shadow = mi.cast_shadow
						half.transform = here
						if s.brace != 0.0 and str(mi.name) in ["Detail", "Ropes"]:
							half.set_instance_shader_parameter("brace", s.brace)      # gãy lúc đang áp mạn: xà giữ góc đang xoay
						(fore if side == 0 else aft).add_child(half)
				mi.visible = false
				continue
		var mm := c as MultiMeshInstance3D
		if mm != null and mm.multimesh != null:
			_split_multimesh(mm, here, fore, aft, z0)
			continue
		# Người, cột cờ, đèn, buồm, đồ đặt riêng: đi nguyên theo nửa chứa nó.
		var mid := here.origin
		if mi != null and mi.mesh != null:
			mid = here * mi.mesh.get_aabb().get_center()
		if c is Fighter:
			c.set_physics_process(false)
			c.set_process(false)
		# Hold đã gỡ khỏi phép cắt: con của nó đổi sang toạ độ thân tàu.
		var dst := fore if mid.z < z0 else aft
		parent.remove_child(c)
		c.owner = null
		dst.add_child(c)
		c.transform = here


static func _split_multimesh(mmi: MultiMeshInstance3D, xf: Transform3D, fore: Node3D, aft: Node3D, z0: float) -> void:
	var src := mmi.multimesh
	var groups: Array = [[], []]
	for i in src.instance_count:
		var it := src.get_instance_transform(i)
		(groups[0 if (xf * it.origin).z < z0 else 1] as Array).append(it)
	for side in 2:
		if (groups[side] as Array).is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src.mesh
		mm.instance_count = (groups[side] as Array).size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, groups[side][i])
		var half := MultiMeshInstance3D.new()
		half.multimesh = mm
		half.material_override = mmi.material_override
		half.transform = xf
		(fore if side == 0 else aft).add_child(half)
	mmi.visible = false


# ---------- Toác lỗ lớn bên mạn ----------

static func _hole(s: Ship) -> void:
	var p: Dictionary = s.prof
	# Lỗ ở mạn quay về phía camera để người chơi thấy.
	var side := 1.0 if randf() < 0.5 else -1.0
	var cam := s.get_viewport().get_camera_3d()
	if cam != null:
		side = 1.0 if s.visual.to_local(cam.global_position).x >= 0.0 else -1.0
	var tz := randf_range(0.38, 0.62)
	var r := clampf(s.half_beam * 1.0, 2.0, 4.4)
	var cy := ShipBuilder.deck_y(p, tz) * 0.75
	var c := Vector3(side * ShipBuilder.half_breadth(p, tz, cy), cy, ShipLayout.z_of(p, tz))
	var cut := func(v: Vector3) -> float:
		var d := v - c
		return Vector3(d.x * 0.6, d.y, d.z * 0.75).length() - r - _jag(d.z, d.y) * 0.45
	for nm: String in ["Hull", "Deck", "Detail", "Guns", "Fine"]:
		var mi := s.visual.get_node_or_null(nm) as MeshInstance3D
		if mi == null or not (mi.mesh is ArrayMesh):
			continue
		var parts := _cut_mesh(mi.mesh, mi.transform, cut, true)
		if parts[1] != null:
			mi.mesh = parts[1]
	# Ván gãy chĩa ra quanh miệng lỗ.
	var list: Array[Transform3D] = []
	for i in 22:
		var a := TAU * i / 22.0 + randf_range(-0.15, 0.15)
		var y := c.y + sin(a) * r * randf_range(0.92, 1.05)
		var z := c.z + cos(a) * r / 0.75 * randf_range(0.92, 1.05)
		var t := ShipLayout.t_of(p, z)
		if y < 0.1 or y > ShipBuilder.deck_y(p, t):
			continue
		var at := Vector3(side * ShipBuilder.half_breadth(p, t, y), y, z)
		var dir := (Vector3(side * randf_range(0.3, 0.9), 0, 0) + (c - at) * Vector3(0, 1, 1) * 0.5 / r).normalized()
		list.append(_plank_at(at, dir, randf_range(0.9, 2.0)))
	_add_planks(s, s.visual, list)
	var g := s.visual.global_transform * c
	var out := s.visual.global_basis.x * side
	FX.explosion(s.get_parent(), g + out * 2.0, 0.6)
	Splinters.pool(s.get_parent()).planks(g, out, 12, ShipBuilder.colors(s.spec, s.faction)["hull"], FX.RAW_WOOD, 1.3)


## Một thanh ván cắm ở at, chĩa theo dir.
static func _plank_at(at: Vector3, dir: Vector3, length: float) -> Transform3D:
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := Basis(side, dir.cross(side).normalized(), dir) * Basis(Vector3(0, 0, 1), randf() * TAU)
	return Transform3D(b.scaled_local(Vector3(randf_range(0.18, 0.34), randf_range(0.07, 0.12), length)), at + dir * length * 0.3)


static func _add_planks(s: Ship, parent: Node3D, list: Array[Transform3D]) -> void:
	if list.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Splinters._shard_mesh()
	mm.instance_count = list.size()
	var paint: Color = ShipBuilder.colors(s.spec, s.faction)["hull"]
	for i in list.size():
		mm.set_instance_transform(i, list[i])
		mm.set_instance_color(i, paint.lerp(FX.RAW_WOOD, randf_range(0.35, 1.0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)


## Gỗ toác chĩa ra dọc mặt gãy (vỏ tàu từ sống tàu lên tới boong, và mép ván boong). dir_z: chĩa về phía nào.
static func _stubs(s: Ship, half: Node3D, z0: float, dir_z: float) -> void:
	var p: Dictionary = s.prof
	var t := ShipLayout.t_of(p, z0)
	var top := ShipBuilder.deck_y(p, t)
	var keel := ShipBuilder.keel_y(p, t)
	var list: Array[Transform3D] = []
	for i in 9:
		var y := lerpf(keel + 0.3, top, i / 8.0)
		for sx: float in [-1.0, 1.0]:
			var at := Vector3(sx * ShipBuilder.half_breadth(p, t, y) * 0.96, y, z0 + _jag(sx * 2.0, y) - dir_z * 0.3)
			var dir := Vector3(sx * randf_range(-0.1, 0.35), randf_range(-0.25, 0.25), dir_z).normalized()
			list.append(_plank_at(at, dir, randf_range(0.7, 2.2)))
	for i in 9:
		var x := lerpf(-1.0, 1.0, i / 8.0) * ShipLayout.deck_half_width(p, z0) * 0.9
		var dir2 := Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.5), dir_z).normalized()
		list.append(_plank_at(Vector3(x, top, z0 + _jag(x, top) - dir_z * 0.3), dir2, randf_range(0.6, 1.8)))
	_add_planks(s, half, list)


# ---------- Cắt lưới ----------

## Cắt lưới theo hàm cut (toạ độ đã nhân xf): [phần cut < 0, phần cut > 0]; phần rỗng là null.
## only_keep: chỉ cần phần > 0 (khoét lỗ), phần còn lại bỏ.
static func _cut_mesh(mesh: ArrayMesh, xf: Transform3D, cut: Callable, only_keep := false, z0 := NAN) -> Array:
	var out: Array = [null, null]
	for si in mesh.get_surface_count():
		var prim := mesh.surface_get_primitive_type(si)
		var arr := mesh.surface_get_arrays(si)
		var c := Cutter.new(arr, xf, cut)
		c.z0 = z0
		if prim == Mesh.PRIMITIVE_TRIANGLES:
			c.triangles()
		elif prim == Mesh.PRIMITIVE_LINES:
			c.lines()
		else:
			continue
		for side in 2:
			if (side == 0 and only_keep) or (c.idx[side] as PackedInt32Array).is_empty():
				continue
			if out[side] == null:
				out[side] = ArrayMesh.new()
			var m: ArrayMesh = out[side]
			m.add_surface_from_arrays(prim, c.arrays(side))
			m.surface_set_material(m.get_surface_count() - 1, mesh.surface_get_material(si))
	return out


## Cắt một bề mặt: giữ nguyên mảng đỉnh (thêm đỉnh mới ở mép), chỉ chia danh sách chỉ số làm hai.
class Cutter:
	var v: PackedVector3Array
	var n: PackedVector3Array
	var col: PackedColorArray
	var uv: PackedVector2Array
	var uv2: PackedVector2Array   # toạ độ ván vỏ (shaders/hull.gdshader)
	var tan: PackedFloat32Array
	var src: PackedInt32Array
	var idx: Array = [PackedInt32Array(), PackedInt32Array()]
	var xf: Transform3D
	var cut: Callable
	var z0 := NAN            # mặt gãy ngang ở z này (NAN: hàm cắt bất kỳ)

	func _init(arr: Array, t: Transform3D, f: Callable) -> void:
		xf = t
		cut = f
		v = arr[Mesh.ARRAY_VERTEX]
		if arr[Mesh.ARRAY_NORMAL] != null:
			n = arr[Mesh.ARRAY_NORMAL]
		if arr[Mesh.ARRAY_COLOR] != null:
			col = arr[Mesh.ARRAY_COLOR]
		if arr[Mesh.ARRAY_TEX_UV] != null:
			uv = arr[Mesh.ARRAY_TEX_UV]
		if arr[Mesh.ARRAY_TEX_UV2] != null:
			uv2 = arr[Mesh.ARRAY_TEX_UV2]
		if arr[Mesh.ARRAY_TANGENT] != null:
			tan = arr[Mesh.ARRAY_TANGENT]
		if arr[Mesh.ARRAY_INDEX] != null:
			src = arr[Mesh.ARRAY_INDEX]

	func arrays(side: int) -> Array:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		if not n.is_empty():
			a[Mesh.ARRAY_NORMAL] = n
		if not col.is_empty():
			a[Mesh.ARRAY_COLOR] = col
		if not uv.is_empty():
			a[Mesh.ARRAY_TEX_UV] = uv
		if not uv2.is_empty():
			a[Mesh.ARRAY_TEX_UV2] = uv2
		if not tan.is_empty():
			a[Mesh.ARRAY_TANGENT] = tan
		a[Mesh.ARRAY_INDEX] = idx[side]
		return a

	func _mix(a: int, b: int, k: float) -> int:
		v.append(v[a].lerp(v[b], k))
		if not n.is_empty():
			n.append(n[a].lerp(n[b], k).normalized())
		if not col.is_empty():
			col.append(col[a].lerp(col[b], k))
		if not uv.is_empty():
			uv.append(uv[a].lerp(uv[b], k))
		if not uv2.is_empty():
			uv2.append(uv2[a].lerp(uv2[b], k))
		if not tan.is_empty():
			var from := a if k < 0.5 else b
			for j in 4:
				tan.append(tan[from * 4 + j])
		return v.size() - 1

	## Khoảng cách có dấu của từng đỉnh tới mặt cắt. Mặt gãy: chỉ tính răng cưa cho đỉnh gần mặt cắt (đỡ máy).
	func distances() -> PackedFloat32Array:
		var d := PackedFloat32Array()
		d.resize(v.size())
		if is_nan(z0):
			for i in v.size():
				d[i] = cut.call(xf * v[i])
			return d
		var row := Vector3(xf.basis.x.z, xf.basis.y.z, xf.basis.z.z)
		var off := xf.origin.z - z0
		for i in v.size():
			var k := row.dot(v[i]) + off
			if k < 1.4 and k > -1.4:
				d[i] = cut.call(xf * v[i])
			else:
				d[i] = k
		return d

	func triangles() -> void:
		var count := src.size() if not src.is_empty() else v.size()
		var indexed := not src.is_empty()
		# Lọc nhanh: tam giác nằm xa mặt cắt thì khỏi tính tới đỉnh mới.
		var d := distances()
		var lo: PackedInt32Array = idx[0]
		var hi: PackedInt32Array = idx[1]
		var i := 0
		while i + 2 < count:
			var a := src[i] if indexed else i
			var b := src[i + 1] if indexed else i + 1
			var c := src[i + 2] if indexed else i + 2
			i += 3
			var da := d[a]
			var db := d[b]
			var dc := d[c]
			# Tam giác to gần mặt cắt thì chia nhỏ trước, cho mép gãy lởm chởm.
			var long := maxf(v[a].distance_squared_to(v[b]), maxf(v[b].distance_squared_to(v[c]), v[c].distance_squared_to(v[a])))
			if long > 1.7 and minf(absf(da), minf(absf(db), absf(dc))) * minf(absf(da), minf(absf(db), absf(dc))) < long:
				idx[0] = lo
				idx[1] = hi
				_split(a, b, c, 0)
				lo = idx[0]
				hi = idx[1]
			elif da + db + dc < 0.0:
				lo.append(a)
				lo.append(b)
				lo.append(c)
			else:
				hi.append(a)
				hi.append(b)
				hi.append(c)
		idx[0] = lo
		idx[1] = hi

	## Chia đôi cạnh dài nhất tới khi nhỏ hơn 0,7 m rồi xếp theo tâm (mép cắt thành răng cưa).
	func _split(a: int, b: int, c: int, depth: int) -> void:
		var ab := v[a].distance_squared_to(v[b])
		var bc := v[b].distance_squared_to(v[c])
		var ca := v[c].distance_squared_to(v[a])
		var long := maxf(ab, maxf(bc, ca))
		var mid := (v[a] + v[b] + v[c]) / 3.0
		var dm: float = cut.call(xf * mid)
		if depth >= 6 or long < 1.0 or dm * dm > long:
			var side := 0 if dm < 0.0 else 1
			var list: PackedInt32Array = idx[side]
			list.append(a)
			list.append(b)
			list.append(c)
			idx[side] = list
			return
		if ab >= bc and ab >= ca:
			var m := _mix(a, b, 0.5)
			_split(a, m, c, depth + 1)
			_split(m, b, c, depth + 1)
		elif bc >= ca:
			var m2 := _mix(b, c, 0.5)
			_split(a, b, m2, depth + 1)
			_split(a, m2, c, depth + 1)
		else:
			var m3 := _mix(c, a, 0.5)
			_split(a, b, m3, depth + 1)
			_split(m3, b, c, depth + 1)

	func lines() -> void:
		var count := src.size() if not src.is_empty() else v.size()
		var i := 0
		while i + 1 < count:
			var a := src[i] if not src.is_empty() else i
			var b := src[i + 1] if not src.is_empty() else i + 1
			i += 2
			var side := 0 if float(cut.call(xf * ((v[a] + v[b]) * 0.5))) < 0.0 else 1
			var list: PackedInt32Array = idx[side]
			list.append(a)
			list.append(b)
			idx[side] = list


# ---------- Hai nửa rời nhau ----------

func _process(delta: float) -> void:
	t += delta
	# Gãy giật một cái, rồi chỗ gãy chìm nhanh: hai đầu chổng lên, hai nửa trôi xa nhau.
	var k := 1.0 - exp(-t * 0.5)
	var ang := 0.04 * minf(t * 6.0, 1.0) + 0.46 * k
	for h: Dictionary in halves:
		var node: Node3D = h.node
		if not is_instance_valid(node):
			continue
		var sign: float = h.sign
		var centre: Vector3 = h.centre
		var b := Basis(Vector3.RIGHT, -sign * ang) * Basis(Vector3.BACK, float(h.roll) * k * 3.0)
		var drift := Vector3(0, -0.8 * k, sign * (0.3 + 2.6 * k))
		node.transform = Transform3D(b, centre - b * centre + drift)
