extends SceneTree
## Đổi lưới thô build/sea/*.bin (tools/sea/coral.py, rockform.py, relic.py ghi ra) thành .res trong assets/sea.
## Kèm sẵn trong meta của lưới: "cho" = chỗ mọc [x,y,z, nx,ny,nz, loại]*, "cau" = cầu đặc [x,y,z,r]* (cá, sinh vật né), "cao" = bản đồ độ cao của hang.
## Chạy: tools/run.sh 300 <log> --headless --path . --script res://tools/sea/build_res.gd   (GM_PART=tên,tên để làm một phần)

const CARD := ["quat_", "tao_nau", "tao_do", "co_bien"]      # thẻ lá: giữ nguyên, không sinh mức chi tiết


func _init() -> void:
	var src := ProjectSettings.globalize_path("res://build/sea")
	var only := OS.get_environment("GM_PART")
	var n := 0
	for f: String in DirAccess.get_files_at(src):
		if not f.ends_with(".bin"):
			continue
		var nm := f.get_basename()
		if only != "" and not Array(only.split(",")).any(func(p: String) -> bool: return nm.begins_with(p)):
			continue
		var surfs := read_bin(src + "/" + f)
		var to := "res://assets/sea/%s.res" % nm
		var out: Resource
		if nm.ends_with("_col"):
			var fs := PackedVector3Array()
			for s: Array in surfs:
				var vs: PackedVector3Array = s[1][Mesh.ARRAY_VERTEX]
				for i: int in s[1][Mesh.ARRAY_INDEX]:
					fs.append(vs[i])
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(fs)
			out = sh
		else:
			var im := ImporterMesh.new()
			for s2: Array in surfs:
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, s2[1], [], _thin(s2[1]) if nm == "co_bien_c" else {}, null, s2[0])
			if not CARD.any(func(c: String) -> bool: return nm.begins_with(c)):
				im.generate_lods(60.0, 60.0, [])
			var m := im.get_mesh()
			var so := src + "/" + nm + "_so.dat"
			if FileAccess.file_exists(so):
				var fa := FileAccess.open(so, FileAccess.READ)
				var a := fa.get_32()
				var b := fa.get_32()
				m.set_meta("cho", fa.get_buffer(a * 28).to_float32_array())
				m.set_meta("cau", fa.get_buffer(b * 16).to_float32_array())
			var cao := src + "/" + nm + "_cao.dat"
			if FileAccess.file_exists(cao):
				var fb := FileAccess.open(cao, FileAccess.READ)
				var nx := fb.get_32()
				var nz := fb.get_32()
				var d := {"nx": nx, "nz": nz, "x0": fb.get_float(), "z0": fb.get_float(), "step": fb.get_float()}
				for k: String in ["top", "san", "tran"]:
					d[k] = fb.get_buffer(nx * nz * 4).to_float32_array()
				m.set_meta("cao", d)
			if nm.begins_with("v_") and not FileAccess.file_exists(src + "/" + nm + "_col.bin"):
				# Vật quét: va chạm bằng khối lồi rút gọn.
				var pts := PackedVector3Array()
				for s3: Array in surfs:
					pts.append_array(s3[1][Mesh.ARRAY_VERTEX])
				var tmp := ConvexPolygonShape3D.new()
				tmp.points = _hull(pts)
				var e2 := ResourceSaver.save(tmp, "res://assets/sea/%s_col.res" % nm, ResourceSaver.FLAG_COMPRESS)
				if e2 != OK:
					print("LOI ghi va cham ", nm, " ", e2)
			print(nm, " mức chi tiết ", im.get_surface_lod_count(0), " tam giác ", (surfs[0][1][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
			out = m
		var err := ResourceSaver.save(out, to, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			print("LOI ghi ", to, " ", err)
		n += 1
	print("BUILD_RES xong ", n)
	quit()


## Điểm xa nhất theo 42 hướng: đủ ôm hình mà khối lồi vẫn nhẹ.
func _hull(pts: PackedVector3Array) -> PackedVector3Array:
	var out := {}
	for i in 42:
		var y := 1.0 - 2.0 * (i + 0.5) / 42.0
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		var best := -INF
		var at := Vector3.ZERO
		for p: Vector3 in pts:
			var q := p.dot(d)
			if q > best:
				best = q
				at = p
		out[at.snappedf(0.001)] = true
	return PackedVector3Array(out.keys())


## [[tên mặt lưới, mảng], ...]
func read_bin(path: String) -> Array:
	var fa := FileAccess.open(path, FileAccess.READ)
	assert(fa.get_32() == 0x4D4E4731)
	var out: Array = []
	for s in fa.get_32():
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
		out.append([name, arr])
	return out


## Thảm cỏ: mức xa bớt lá (mỗi lá 6 tam giác), chừa lá cách đều. Ngưỡng = cỡ cạnh ứng với ~22 m và ~45 m ở màn 1080p.
func _thin(arr: Array) -> Dictionary:
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var out := {}
	for q: Array in [[0.030, 2], [0.062, 4]]:
		var part := PackedInt32Array()
		for b in range(0, idx.size() / 18, int(q[1])):
			part.append_array(idx.slice(b * 18, b * 18 + 18))
		out[q[0]] = part
	return out
