extends SceneTree
## Đổi lưới thô build/nature/*.bin (tools/nature/tree.py, palm.py, rock.py ghi ra) thành .res trong assets/nature.
## Chạy: tools/run.sh 300 <log> --headless --script res://tools/nature/build_res.gd   (GM_PART=tên,tên để làm một phần)


func _init() -> void:
	var src := ProjectSettings.globalize_path("res://build/nature")
	var only := OS.get_environment("GM_PART")
	var n := 0
	for f: String in DirAccess.get_files_at(src):
		if not f.ends_with(".bin"):
			continue
		var nm := f.get_basename()
		if only != "" and not Array(only.split(",")).any(func(p: String) -> bool: return nm.begins_with(p)):
			continue
		var dir := "rocks" if nm.begins_with("da_") else ("cover" if nm.begins_with("tham_") else "trees")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/nature/" + dir))
		var mesh: Resource = read_bin(src + "/" + f)
		if nm.ends_with("_col"):
			# Lưới va chạm thô của vách
			var arr: Array = _last
			var fs := PackedVector3Array()
			for i: int in arr[Mesh.ARRAY_INDEX]:
				fs.append(arr[Mesh.ARRAY_VERTEX][i])
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(fs)
			mesh = sh
		elif nm.begins_with("da_tho"):
			# Tảng thô: kèm mảng CPU (không chỉ số) cho GeoKit.Batch, khỏi đọc ngược từ GPU
			var v := PackedVector3Array()
			var n2 := PackedVector3Array()
			var uv := PackedVector2Array()
			for i2: int in _last[Mesh.ARRAY_INDEX]:
				v.append(_last[Mesh.ARRAY_VERTEX][i2])
				n2.append(_last[Mesh.ARRAY_NORMAL][i2])
				uv.append(_last[Mesh.ARRAY_TEX_UV][i2])
			mesh.set_meta("cpu", [v, n2, uv])
		elif nm.begins_with("da_"):
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _last, [], {}, null, "rock")
			im.generate_lods(60.0, 60.0, [])
			mesh = im.get_mesh()
			print(nm, " mức chi tiết: ", im.get_surface_lod_count(0))
		var to := "res://assets/nature/%s/%s.res" % [dir, nm]
		var err := ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			print("LOI ghi ", to, " ", err)
		n += 1
	print("BUILD_RES xong ", n)
	quit()


var _last: Array = []             # mảng của mặt lưới vừa đọc


func read_bin(path: String) -> ArrayMesh:
	var fa := FileAccess.open(path, FileAccess.READ)
	assert(fa.get_32() == 0x4D4E4731)
	var ns := fa.get_32()
	var mesh := ArrayMesh.new()
	for s in ns:
		var nv := fa.get_32()
		var ni := fa.get_32()
		var has_t := fa.get_32()
		var nl := fa.get_32()
		var name := fa.get_buffer(nl).get_string_from_ascii()
		fa.get_buffer((4 - nl % 4) % 4)
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = fa.get_buffer(nv * 12).to_vector3_array()
		arr[Mesh.ARRAY_NORMAL] = fa.get_buffer(nv * 12).to_vector3_array()
		arr[Mesh.ARRAY_TEX_UV] = fa.get_buffer(nv * 8).to_vector2_array()
		arr[Mesh.ARRAY_COLOR] = fa.get_buffer(nv * 16).to_color_array()
		if has_t == 1:
			arr[Mesh.ARRAY_TANGENT] = fa.get_buffer(nv * 16).to_float32_array()
		arr[Mesh.ARRAY_INDEX] = fa.get_buffer(ni * 4).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if has_t == 1 else 0)
		mesh.surface_set_name(mesh.get_surface_count() - 1, name)
		_last = arr
	return mesh
