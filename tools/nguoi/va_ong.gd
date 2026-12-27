extends SceneTree
## Vá lưới đã xuất: ống quần rộng đi với ủng (kiểu "tho") bị cắt nham nhở ở cổ ủng, gai vải lòi ra ngoài. Dồn mọi đỉnh
## quần nằm thấp hơn cổ ủng vào trong lòng ủng, thành ống quần bỏ trong ủng. Sửa thẳng toạ độ đỉnh nên giữ nguyên LOD, xương.
## Chạy lại vô hại. Dùng sau xuat.gd: tools/run.sh 60 <log> --headless --path . -s res://tools/nguoi/va_ong.gd

const KIEU := ["tho"]
const QUAN := 5      # HumanOutfit.KENH
const GIAY := 7
const O := 24        # số múi quanh cổ ủng


func _init() -> void:
	for d: String in ["than", "xa"]:
		for f: String in DirAccess.get_files_at("res://assets/nguoi/" + d):
			if f.get_extension() == "res" and f.get_slice("-", 0) in KIEU:
				_va("res://assets/nguoi/%s/%s" % [d, f])
	quit()


func _va(p: String) -> void:
	var m := load(p) as ArrayMesh
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var sf: Array = m.get("_surfaces")
	var b: PackedByteArray = sf[0]["vertex_data"]
	if int(sf[0]["format"]) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES or b.decode_float(0) != v[0].x or b.decode_float(12) != v[1].x:
		print("VA_ONG FAIL dạng đỉnh lạ ", p)      # no-tr
		return
	var n := 0
	for ben in [-1.0, 1.0]:
		# Trục và miệng ủng của chân này.
		var top := -1.0
		for i in v.size():
			if c[i].r8 == GIAY and v[i].x * ben > 0.0:
				top = maxf(top, v[i].y)
		var tam := Vector2.ZERO
		var k := 0
		for i in v.size():
			if c[i].r8 == GIAY and v[i].x * ben > 0.0 and v[i].y > top - 0.05:
				tam += Vector2(v[i].x, v[i].z)
				k += 1
		tam /= maxf(k, 1)
		var cao := PackedFloat32Array()
		var rong := PackedFloat32Array()
		cao.resize(O)
		rong.resize(O)
		rong.fill(1.0)
		for i in v.size():
			if c[i].r8 == GIAY and v[i].x * ben > 0.0 and v[i].y > top - 0.08:
				var q := Vector2(v[i].x, v[i].z) - tam
				var o := wrapi(int(roundf(q.angle() / TAU * O)), 0, O)
				for j in [o - 1, o, o + 1]:
					cao[wrapi(j, 0, O)] = maxf(cao[wrapi(j, 0, O)], v[i].y)
					rong[wrapi(j, 0, O)] = minf(rong[wrapi(j, 0, O)], q.length())
		for i in v.size():
			if c[i].r8 != QUAN or v[i].x * ben <= 0.0:
				continue
			var q := Vector2(v[i].x, v[i].z) - tam
			var o := wrapi(int(roundf(q.angle() / TAU * O)), 0, O)
			if cao[o] <= 0.0 or v[i].y > cao[o] - 0.004:
				continue
			var r := tam + q.limit_length(rong[o] * 0.86)
			b.encode_float(i * 12, r.x)
			b.encode_float(i * 12 + 4, cao[o] - 0.03)
			b.encode_float(i * 12 + 8, r.y)
			n += 1
	sf[0]["vertex_data"] = b
	m.set("_surfaces", sf)
	var e := ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
	print("VA_ONG ", p.get_file(), " ", p.get_base_dir().get_file(), " dinh=", v.size(), " doi=", n, " luu=", e)
