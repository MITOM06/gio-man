class_name HouseVeil
extends RefCounted
## Che khuất (AP1, AS3): mỗi căn nhà dân, dinh thự một OccluderInstance3D để thứ nằm khuất hẳn sau nhà khỏi phải vẽ.
## Nhà đóng (bên trong là khối tối) = một hộp. Nhà đang mở ruột = từng mảng tường đặc, chừa lỗ cửa và cửa sổ, cộng trần trên cùng.
## Mặt che luôn lùi vào trong tường nên không bao giờ giấu nhầm chính căn nhà.

const IN := 0.4               # hộp nhà đóng lùi vào mỗi bên chừng này (m)
const SILL := 0.98            # lỗ cửa sổ rộng: từ bệ tới mép trên, nửa bề ngang (rộng hơn lỗ thật vài phân)
const HEAD := 2.52
const HOLE := 0.74
const DOOR_H := 2.6

static var _cache := {}


static func put(isl: Island, h: Dictionary) -> void:
	var o := OccluderInstance3D.new()
	o.name = "Che"
	o.occluder = _shut(h)
	o.position = h["at"]
	o.rotation.y = float(h["yaw"])
	isl.add_child(o)
	h["veil"] = o


## shut: nhà đóng (true) hay đang mở ruột (false).
static func turn(h: Dictionary, shut: bool) -> void:
	var o: Variant = h.get("veil")
	if o != null and is_instance_valid(o):
		(o as OccluderInstance3D).occluder = _shut(h) if shut else _open(h)


static func _shut(h: Dictionary) -> Occluder3D:
	var top := int(h["floors"]) * HouseShell.storey(h["variant"])
	var key := "%d_%d_%.1f" % [h["W"], h["D"], top]
	if not _cache.has(key):
		var a := Vector3(float(h["W"]) * 0.5 - IN, 0.0, float(h["D"]) * 0.5 - IN)
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		var c := [Vector3(-a.x, 0, a.z), Vector3(a.x, 0, a.z), Vector3(a.x, 0, -a.z), Vector3(-a.x, 0, -a.z)]
		for i in 4:
			var p: Vector3 = c[i]
			var q: Vector3 = c[(i + 1) % 4]
			_quad(v, ix, p, q, q + Vector3.UP * (top - 0.1), p + Vector3.UP * (top - 0.1))
		var t := Vector3.UP * (top - 0.1)
		_quad(v, ix, c[0] + t, c[1] + t, c[2] + t, c[3] + t)
		_cache[key] = _make(v, ix)
	return _cache[key]


static func _open(h: Dictionary) -> Occluder3D:
	var sto := HouseShell.storey(h["variant"])
	var key := "mo_%d_%d_%d_%s_%d_%s" % [h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]]
	if not _cache.has(key):
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		for s: Array in HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]):
			var xf := HouseShell.seg_xf(h["W"], h["D"], s) * Transform3D(Basis(), Vector3(0, 0, -0.05))
			var kind := str(s[3])
			var parts: Array = [[-1.0, 1.0, 0.0, sto]]
			if kind.begins_with("Window"):
				parts = [[-1.0, 1.0, 0.0, SILL], [-1.0, 1.0, HEAD, sto], [-1.0, -HOLE, SILL, HEAD], [HOLE, 1.0, SILL, HEAD]]
			elif kind.begins_with("Door"):
				parts = [[-1.0, 1.0, DOOR_H, sto], [-1.0, -HOLE, 0.0, DOOR_H], [HOLE, 1.0, 0.0, DOOR_H]]
			for r: Array in parts:
				_quad(v, ix, xf * Vector3(r[0], r[2], 0), xf * Vector3(r[1], r[2], 0), xf * Vector3(r[1], r[3], 0), xf * Vector3(r[0], r[3], 0))
		var t := int(h["floors"]) * sto - 0.02
		var x := float(h["W"]) * 0.5 - 0.1
		var z := float(h["D"]) * 0.5 - 0.1
		_quad(v, ix, Vector3(-x, t, z), Vector3(x, t, z), Vector3(x, t, -z), Vector3(-x, t, -z))
		_cache[key] = _make(v, ix)
	return _cache[key]


## Ruột nhà dựng xong: thêm vách ngăn phòng, sàn lầu (lấy từ khối va chạm của từng tầng) vào mặt che.
static func rooms(h: Dictionary, list: Array) -> void:
	var o: Variant = h.get("veil")
	if o == null or not is_instance_valid(o):
		return
	var base: ArrayOccluder3D = _open(h)
	var v := base.vertices.duplicate()
	var ix := base.indices.duplicate()
	var wx := float(h["W"]) * 0.5 - 0.45
	var wz := float(h["D"]) * 0.5 - 0.45
	for r: HouseKit.Rm in list:
		var y0 := r.root.position.y + HouseShell.FLOOR_Y
		for n: Node in r.body.get_children():
			var cs := n as CollisionShape3D
			if cs == null or not cs.shape is BoxShape3D:
				continue
			var b := cs.transform.basis
			var e := (cs.shape as BoxShape3D).size * 0.5
			var c := cs.position + Vector3.UP * y0
			if e.y < 0.1 and e.x > 0.7 and e.z > 0.7 and absf(cs.position.y) < 0.2:
				if r.fl > 0:      # sàn lầu
					_quad(v, ix, c + Vector3(-e.x, 0, e.z), c + Vector3(e.x, 0, e.z), c + Vector3(e.x, 0, -e.z), c + Vector3(-e.x, 0, -e.z))
				continue
			# Vách trong: mỏng, cao gần tới trần (hoặc mảng trên đầu cửa). Tường ngoài đã có từ _open, chừa đủ cửa sổ.
			var flat := minf(e.x, e.z)
			if flat > 0.2 or not (e.y > 1.2 or cs.position.y - e.y > 1.9) or absf(c.x) > wx or absf(c.z) > wz:
				continue
			var u := b * (Vector3(e.x, 0, 0) if e.x > e.z else Vector3(0, 0, e.z))
			var up := Vector3.UP * e.y
			_quad(v, ix, c - u - up, c + u - up, c + u + up, c - u + up)
	(o as OccluderInstance3D).occluder = _make(v, ix)


static func _quad(v: PackedVector3Array, ix: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := v.size()
	v.append_array([a, b, c, d])
	ix.append_array([n, n + 1, n + 2, n, n + 2, n + 3])


static func _make(v: PackedVector3Array, ix: PackedInt32Array) -> ArrayOccluder3D:
	var o := ArrayOccluder3D.new()
	o.set_arrays(v, ix)
	return o
