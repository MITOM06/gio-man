class_name Weapons
extends RefCounted
## Danh mục vũ khí của người (chỉ số, giá) và hình dựng bằng code.
##
## Hệ toạ độ khi dựng:
##   cận chiến — gốc ở lòng bàn tay, chuôi nằm dọc Z, lưỡi chĩa +Z, lưỡi dẹt trong mặt YZ;
##   súng      — gốc ở chỗ tay bóp cò, nòng hướng +Z, phía trên là +Y.

## rate: nhịp ra đòn (1 = kiếm cong). reach: tầm chém (m).
const MELEE := {
	"kiem_cong": {"name": "Kiếm cong", "desc": "Cân bằng giữa tầm, lực và nhịp chém", "price": 0, "dmg": 36.0, "reach": 2.5, "rate": 1.0},
	"dao": {"name": "Dao găm", "desc": "Đâm rất nhanh, tầm ngắn, vết nông", "price": 0, "dmg": 22.0, "reach": 1.8, "rate": 1.7},
	"riu": {"name": "Rìu đổ bộ", "desc": "Bổ chậm nhưng rất đau", "price": 600, "dmg": 64.0, "reach": 2.3, "rate": 0.72},
	"kiem_dai": {"name": "Kiếm dài", "desc": "Tầm xa nhất, đâm nhanh hơn kiếm cong", "price": 900, "dmg": 34.0, "reach": 3.1, "rate": 1.2},
}
const MELEE_ORDER := ["kiem_cong", "dao", "riu", "kiem_dai"]

## range: tầm đạn (m). pellets, spread (rad): súng bắn chùm. two: cầm hai tay.
const GUNS := {
	"sung_ngan": {"name": "Súng ngắn", "desc": "Một tay, nạp vừa phải", "price": 0, "dmg": 70.0, "range": 140.0, "reload": 2.6, "pellets": 1, "spread": 0.0, "two": false, "fov": 48.0},
	"sung_loe": {"name": "Súng loe", "desc": "Bắn chùm 8 viên: cực mạnh khi áp sát, vô dụng ở xa", "price": 1200, "dmg": 30.0, "range": 22.0, "reload": 4.0, "pellets": 8, "spread": 0.09, "two": true, "fov": 52.0},
	"sung_truong": {"name": "Súng trường kíp", "desc": "Hai tay, bắn xa và rất đau, nạp lâu", "price": 1800, "dmg": 150.0, "range": 230.0, "reload": 5.0, "pellets": 1, "spread": 0.0, "two": true, "fov": 36.0},
}
const GUN_ORDER := ["sung_ngan", "sung_loe", "sung_truong"]


static var _baked := {}        # id -> [ArrayMesh, meta]: dùng chung cho mọi người


## Gộp các khối rời thành một mesh, mỗi chất liệu một bề mặt: đông người cũng ít lệnh vẽ.
static func _bake(id: String, make: Callable) -> Node3D:
	if not _baked.has(id):
		var parts: Node3D = make.call()
		var tools := {}
		for c in parts.get_children():
			var mi := c as MeshInstance3D
			if not tools.has(mi.material_override):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[mi.material_override] = st
			(tools[mi.material_override] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		var mesh := ArrayMesh.new()
		for mat: Material in tools:
			(tools[mat] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		var meta := {}
		for k: StringName in parts.get_meta_list():
			meta[k] = parts.get_meta(k)
		_baked[id] = [mesh, meta]
		parts.free()
	var out := MeshInstance3D.new()
	out.mesh = _baked[id][0]
	# Món đồ nhỏ: bóng gần như không thấy mà tốn thêm mấy lượt vẽ cho mỗi người; xa thì khỏi vẽ.
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visibility_range_end = 80.0
	for k2: StringName in (_baked[id][1] as Dictionary):
		out.set_meta(k2, _baked[id][1][k2])
	return out


static func build_melee(id: String) -> Node3D:
	return _bake(id, _melee_parts.bind(id))


## Meta "muzzle": đầu nòng; "fore": chỗ tay trái đỡ (súng hai tay).
static func build_gun(id: String) -> Node3D:
	return _bake(id, _gun_parts.bind(id))


static func info(id: String) -> Dictionary:
	return MELEE.get(id, GUNS.get(id, {}))


## Kiếm / rìu / dao cho lính và thuỷ thủ, cho mỗi người một kiểu.
static func random_melee(seed_v: int) -> String:
	var r := absi(seed_v * 2654435761) % 100
	if r < 50:
		return "kiem_cong"
	if r < 68:
		return "riu"
	if r < 84:
		return "dao"
	return "kiem_dai"


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	Human._mesh_node(parent, m, mat, pos, rot)


static func _tube(parent: Node3D, r0: float, r1: float, len: float, pos: Vector3, mat: Material) -> void:
	# Hình trụ dọc Z: đầu r0 phía sau, r1 phía trước.
	Human._mesh_node(parent, Human._cyl(r0, r1, len, 10), mat, pos, Vector3(PI * 0.5, 0, 0))


static func _mats() -> Dictionary:
	return {
		"steel": Human.flat(Color(0.76, 0.78, 0.82), 0.28, 0.85),
		"iron": Human.flat(Color(0.20, 0.20, 0.22), 0.42, 0.75),
		"brass": Human.flat(Color(0.76, 0.58, 0.22), 0.36, 0.75),
		"wood": Human.flat(Color(0.31, 0.18, 0.09), 0.72),
		"leather": Human.flat(Color(0.16, 0.09, 0.05), 0.9),
	}


static func _melee_parts(id: String) -> Node3D:
	var n := Node3D.new()
	var m := _mats()
	match id:
		"dao":
			_tube(n, 0.016, 0.016, 0.11, Vector3(0, 0, -0.005), m.leather)
			_box(n, Vector3(0.022, 0.085, 0.014), Vector3(0, 0, 0.058), m.brass)
			_box(n, Vector3(0.006, 0.036, 0.20), Vector3(0, 0, 0.165), m.steel)
			_box(n, Vector3(0.005, 0.025, 0.06), Vector3(0, 0, 0.285), m.steel, Vector3(0.20, 0, 0))
		"riu":
			_tube(n, 0.017, 0.020, 0.62, Vector3(0, 0, 0.23), m.wood)
			_tube(n, 0.021, 0.021, 0.12, Vector3(0, 0, -0.01), m.leather)
			# Đầu rìu: thân sắt, lưỡi xoè, mỏ nhọn phía sau.
			_box(n, Vector3(0.030, 0.075, 0.085), Vector3(0, 0, 0.495), m.iron)
			_box(n, Vector3(0.012, 0.085, 0.11), Vector3(0, -0.075, 0.495), m.iron)
			_box(n, Vector3(0.006, 0.035, 0.165), Vector3(0, -0.130, 0.495), m.steel)
			_box(n, Vector3(0.014, 0.085, 0.024), Vector3(0, 0.072, 0.495), m.iron, Vector3(0.35, 0, 0))
		"kiem_dai":
			_tube(n, 0.014, 0.014, 0.13, Vector3(0, 0, 0.0), m.leather)
			Human._mesh_node(n, Human._cyl(0.062, 0.020, 0.040, 14), m.brass, Vector3(0, 0, 0.078), Vector3(-PI * 0.5, 0, 0))
			_box(n, Vector3(0.012, 0.19, 0.012), Vector3(0, 0, 0.098), m.brass)
			_box(n, Vector3(0.007, 0.028, 0.92), Vector3(0, 0, 0.555), m.steel)
			_tube(n, 0.019, 0.019, 0.025, Vector3(0, 0, -0.077), m.brass)
		_:
			# Kiếm cong: lưỡi hai khúc, khúc ngoài hơi vênh, vòng che tay bằng đồng.
			_tube(n, 0.016, 0.016, 0.13, Vector3.ZERO, m.wood)
			_box(n, Vector3(0.10, 0.07, 0.012), Vector3(0, -0.01, 0.075), m.brass)
			_box(n, Vector3(0.012, 0.012, 0.14), Vector3(0, -0.055, 0.005), m.brass)
			_box(n, Vector3(0.008, 0.046, 0.48), Vector3(0, 0.0, 0.32), m.steel, Vector3(-0.025, 0, 0))
			_box(n, Vector3(0.008, 0.052, 0.27), Vector3(0, 0.020, 0.685), m.steel, Vector3(-0.11, 0, 0))
	return n


static func _gun_parts(id: String) -> Node3D:
	var n := Node3D.new()
	var m := _mats()
	match id:
		"sung_truong", "sung_loe":
			var loe := id == "sung_loe"
			var fore_len := 0.30 if loe else 0.62
			# Báng tì vai, cổ báng chỗ tay nắm, ốp gỗ dưới nòng.
			_box(n, Vector3(0.036, 0.092, 0.20), Vector3(0, -0.012, -0.220), m.wood, Vector3(0.10, 0, 0))
			_box(n, Vector3(0.038, 0.100, 0.018), Vector3(0, -0.022, -0.325), m.brass, Vector3(0.10, 0, 0))
			_box(n, Vector3(0.030, 0.046, 0.15), Vector3(0, 0.020, -0.060), m.wood, Vector3(-0.24, 0, 0))
			_box(n, Vector3(0.036, 0.046, fore_len), Vector3(0, 0.050, 0.02 + fore_len * 0.5), m.wood)
			if loe:
				_tube(n, 0.018, 0.022, 0.30, Vector3(0, 0.085, 0.18), m.iron)
				_tube(n, 0.022, 0.052, 0.16, Vector3(0, 0.085, 0.41), m.brass)
				n.set_meta("muzzle", Vector3(0, 0.085, 0.50))
				n.set_meta("fore", Vector3(0, 0.028, 0.26))
			else:
				_tube(n, 0.015, 0.012, 1.02, Vector3(0, 0.083, 0.50), m.iron)
				for z: float in [0.30, 0.48, 0.64]:
					_box(n, Vector3(0.042, 0.068, 0.016), Vector3(0, 0.062, z), m.brass)
				_box(n, Vector3(0.004, 0.012, 0.012), Vector3(0, 0.101, 0.99), m.brass)     # đầu ruồi
				n.set_meta("muzzle", Vector3(0, 0.083, 1.02))
				n.set_meta("fore", Vector3(0, 0.028, 0.30))
			_box(n, Vector3(0.008, 0.042, 0.095), Vector3(0.022, 0.052, 0.025), m.iron)       # bệ cò
			_box(n, Vector3(0.010, 0.040, 0.016), Vector3(0.028, 0.088, 0.000), m.iron, Vector3(-0.4, 0, 0))   # mỏ đá lửa
			_box(n, Vector3(0.006, 0.006, 0.085), Vector3(0, -0.002, 0.040), m.brass)         # vòng cò
			_box(n, Vector3(0.006, 0.026, 0.006), Vector3(0, 0.012, 0.035), m.iron)           # cò
		_:
			# Súng ngắn: báng cong ôm lòng bàn tay, nòng nằm trên nắm tay.
			_box(n, Vector3(0.028, 0.105, 0.036), Vector3(0, -0.012, -0.006), m.wood, Vector3(0.30, 0, 0))
			Human._mesh_node(n, Human._cyl(0.024, 0.024, 0.022, 10), m.brass, Vector3(0, -0.064, -0.023), Vector3(0.30, 0, 0))
			_box(n, Vector3(0.032, 0.036, 0.200), Vector3(0, 0.052, 0.040), m.wood)
			_tube(n, 0.013, 0.011, 0.270, Vector3(0, 0.078, 0.090), m.iron)
			_box(n, Vector3(0.034, 0.042, 0.014), Vector3(0, 0.064, 0.135), m.brass)
			_box(n, Vector3(0.008, 0.036, 0.075), Vector3(0.021, 0.056, 0.005), m.iron)
			_box(n, Vector3(0.010, 0.036, 0.014), Vector3(0.025, 0.088, -0.020), m.iron, Vector3(-0.4, 0, 0))
			_box(n, Vector3(0.006, 0.006, 0.060), Vector3(0, 0.012, 0.050), m.brass)
			_box(n, Vector3(0.006, 0.024, 0.006), Vector3(0, 0.026, 0.045), m.iron)
			n.set_meta("muzzle", Vector3(0, 0.078, 0.230))
			n.set_meta("fore", Vector3.ZERO)
	return n
