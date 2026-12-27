extends SceneTree
## Đổi lưới thô build/town/*.bin (tools/town/props.py) thành assets/town/do/<tên>.res, kèm mảng CPU cho GeoKit.Batch.
## Chạy: tools/run.sh 200 <log> --headless --path . --script res://tools/town/build_props.gd


func _init() -> void:
	var src := ProjectSettings.globalize_path("res://build/town")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/town/do"))
	var n := 0
	for f: String in DirAccess.get_files_at(src):
		if not f.ends_with(".bin"):
			continue
		var fa := FileAccess.open(src + "/" + f, FileAccess.READ)
		assert(fa.get_32() == 0x4D4E4731)
		fa.get_32()
		var nv := fa.get_32()
		var ni := fa.get_32()
		fa.get_32()
		var nl := fa.get_32()
		fa.get_buffer(nl + (4 - nl % 4) % 4)
		var v := fa.get_buffer(nv * 12).to_vector3_array()
		var nr := fa.get_buffer(nv * 12).to_vector3_array()
		var uv := fa.get_buffer(nv * 8).to_vector2_array()
		fa.get_buffer(nv * 16)
		var ix := fa.get_buffer(ni * 4).to_int32_array()
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var c := PackedVector2Array()
		for i in ix:
			a.append(v[i])
			b.append(nr[i])
			c.append(uv[i])
		# Chỉ mảng CPU: hình dựng qua Batch (scripts/town_kit.gd), không cần mesh trên GPU cho từng món.
		var r := Resource.new()
		r.set_meta("cpu", [a, b, c])
		if ResourceSaver.save(r, "res://assets/town/do/%s.res" % f.get_basename(), ResourceSaver.FLAG_COMPRESS) != OK:
			print("LOI ghi ", f)  # no-tr
		n += 1
	print("BUILD_PROPS xong ", n)  # no-tr
	quit()
