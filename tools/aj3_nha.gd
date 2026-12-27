extends Node3D
## AJ3: phòng soi vỏ nhà, vật liệu và đồ vật phố (không nạp cả game). Chạy:
##   tools/run.sh 300 <log> -w --resolution 1920x1080 --path . --audio-driver Dummy res://tools/aj3_nha.tscn
## GM_PART chọn góc (cách nhau dấu phẩy, trống = tất cả), GM_OUT = thư mục ảnh, GM_TAG = tiền tố tên ảnh.

var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var _want: PackedStringArray


func _ready() -> void:
	_want = OS.get_environment("GM_PART").split(",", false)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16, 0.38, 0.72)
	sm.sky_horizon_color = Color(0.66, 0.80, 0.92)
	sm.ground_horizon_color = Color(0.60, 0.62, 0.58)
	sm.ground_bottom_color = Color(0.35, 0.32, 0.27)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 34.0, 0.0)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 2000.0
	add_child(cam)
	cam.make_current()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	g.mesh = pm
	g.material_override = GeoKit.mat("dirt")
	add_child(g)
	await _go()
	print("AJ3NHA OK")  # no-tr
	get_tree().quit()


func want(n: String) -> bool:
	return _want.is_empty() or n in _want


func shot(n: String, eye: Vector3, look: Vector3) -> void:
	cam.look_at_from_position(eye, look)
	if DisplayServer.get_name() == "headless":
		return
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var dir := OS.get_environment("GM_OUT")
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [dir if dir != "" else "user://", OS.get_environment("GM_TAG"), n])
	print("ANH ", n, " tam_giac=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000, "k")  # no-tr


func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		n += (m as ArrayMesh).surface_get_array_index_len(s) / 3
	return n


func _house(at: Vector3, yaw: float, W: int, D: int, fl: int, brick: bool, v: int, row: int, st: int, lod: int, open := false) -> void:
	var t := Time.get_ticks_usec()
	var mi := MeshInstance3D.new()
	mi.mesh = HouseSkin.mesh(W, D, fl, brick, v, row, st, lod, open)
	t = Time.get_ticks_usec() - t
	mi.position = at + Vector3(0, 0.45, 0)
	mi.rotation.y = yaw
	add_child(mi)
	print("NHA kieu=%d muc=%d %dx%dx%d tam_giac=%d mat=%d dung=%.1f ms" % [st, lod, W, D, fl, _tris(mi.mesh), mi.mesh.get_surface_count(), t / 1000.0])  # no-tr


func _go() -> void:
	var sizes := [[4, 6, 2, false, 3], [6, 8, 2, true, 0], [4, 6, 1, false, 4], [6, 6, 2, false, 6], [4, 8, 2, true, 8]]
	# Phố: năm kiểu cạnh nhau, hai bên đường.
	if want("pho") or want("gan") or want("mai") or want("sau") or want("dem") or want("goc"):
		for i in 5:
			var s: Array = sizes[i]
			_house(Vector3(-18.0 + i * 9.0, 0, 0), 0.0, s[0], s[1], s[2], s[3], s[4], [1, 1, 2, 4, 3][i], i, 0)
			_house(Vector3(-18.0 + i * 9.0, 0, 17.0), PI, sizes[4 - i][0], sizes[4 - i][1], 2, sizes[4 - i][3], 5 + i, [4, 2, 0, 3, 5][i], (i * 2 + 1) % 5, 0)
	if want("pho"):
		await shot("pho", Vector3(-25, 1.8, 9.5), Vector3(0, 3.0, 6.5))
		await shot("pho2", Vector3(24, 6.0, 12.0), Vector3(0, 3.0, 3.0))
	if want("gan"):
		for i in 5:
			var s: Array = sizes[i]
			var x := -18.0 + i * 9.0
			await shot("gan%d" % i, Vector3(x + 1.5, 1.9, s[1] * 0.5 + 5.0), Vector3(x, 2.6, s[1] * 0.5))
	if want("goc"):
		for i in 5:
			var s: Array = sizes[i]
			var x: float = -18.0 + i * 9.0 + s[0] * 0.5
			await shot("goc%d" % i, Vector3(x + 1.6, 1.5, s[1] * 0.5 + 2.2), Vector3(x - 0.8, 2.0, s[1] * 0.5 - 0.6))
	if want("mai"):
		await shot("mai", Vector3(-9, 11.0, 13.0), Vector3(-10, 6.0, 0.0))
		await shot("mai2", Vector3(-15.0, 7.6, 6.5), Vector3(-18.0, 6.4, 2.0))
	if want("sau"):
		await shot("sau", Vector3(-10, 4.0, -13.0), Vector3(-4, 3.0, 0.0))
	if want("dem"):
		sun.light_energy = 0.03
		env.ambient_light_energy = 0.05
		env.background_energy_multiplier = 0.05
		(HouseSkin.mat("cua_so") as ShaderMaterial).set_shader_parameter("lit", 1.0)
		await shot("dem", Vector3(-25, 1.8, 9.5), Vector3(0, 3.0, 6.5))
		(HouseSkin.mat("cua_so") as ShaderMaterial).set_shader_parameter("lit", 0.0)
		sun.light_energy = 1.6
		env.ambient_light_energy = 0.7
		env.background_energy_multiplier = 1.0
	if want("muc"):
		for i in 5:
			var s: Array = sizes[i]
			for l in 3:
				_house(Vector3(-18.0 + i * 9.0, 0, 100.0 + l * 16.0), 0.0, s[0], s[1], s[2], s[3], s[4], [1, 1, 2, 4, 3][i], i, 2 - l)
		await shot("muc", Vector3(-12, 12.0, 152.0), Vector3(-6, 2.0, 122.0))
		await shot("muc_pho", Vector3(-10, 3.0, 128.5), Vector3(-10, 3.0, 116.0))
		await shot("muc_xa", Vector3(-8, 4.0, 112.0), Vector3(-8, 3.0, 100.0))
	if want("rong"):
		_house(Vector3(0, 0, 60.0), 0.0, 6, 8, 2, true, 0, 1, 0, 0, true)
		await shot("rong", Vector3(2.0, 1.9, 69.0), Vector3(0, 2.4, 64.0))
	if want("thap"):
		var tw := MeshInstance3D.new()
		tw.mesh = HouseSkin.tower()
		tw.position = Vector3(60, 0.1, 0)
		add_child(tw)
		print("THAP tam_giac=", _tris(tw.mesh))  # no-tr
		await shot("thap", Vector3(68, 2.0, 14.0), Vector3(60, 8.0, 0))
		await shot("thap_gan", Vector3(62.5, 1.8, 6.0), Vector3(60, 3.0, 2.0))
	if want("lieu"):
		var b := GeoKit.Batch.new(Vector3(-60, 0, 0))
		var i := 0
		for k: String in GeoKit.MATS:
			var at := Vector3(-60 + (i % 7) * 2.6, 1.2, (i / 7) * 3.2)
			b.box(GeoKit.mat(k), Vector3(2.2, 2.2, 0.3), Transform3D(Basis(), at), 0.03)
			b.beam(GeoKit.mat(k), at + Vector3(-1.0, -1.1, 0.9), at + Vector3(1.0, -1.1, 0.9), 0.22, 0.22)
			b.cyl(GeoKit.mat(k), at + Vector3(0.9, -1.2, 1.0), at + Vector3(0.9, 0.0, 1.0), 0.16, 0.14, 12)
			i += 1
		b.flush(self, "Lieu", 500.0, true)
		await shot("lieu", Vector3(-52.2, 5.0, 15.5), Vector3(-52.2, 1.2, 3.5))
		await shot("lieu2", Vector3(-57, 1.8, 3.2), Vector3(-57.0, 1.0, 0.0))
	if want("do"):
		await _do()


## Đồ vật phố bày thành hàng.
func _do() -> void:
	var o := Vector3(0, 0.02, -60)
	var i := 0
	var b := GeoKit.Batch.new(o)
	for id: String in ["thung", "hom_dai", "phao", "cua_thanh", "hom", "ban", "ban_cao", "xo", "chau_go", "gio", "den", "ghe", "ghe_thap", "ghe_dai", "xeng", "cuoc_chim", "bep_lua", "chum", "chau_dat", "riu", "e_to", "bua", "cua_tay", "tao", "chanh_xanh", "chanh", "khoai", "hanh", "luu", "chuoi"]:
		TownKit.put(b, id, TownKit.at(o + Vector3(-9.0 + (i % 10) * 2.0, 0.6 if i >= 13 and i != 16 else 0.0, -(i / 10) * 3.0), 0.4, 1.0 if i < 20 else 3.0))
		i += 1
	b.flush(self, "Quet", 300.0, true)
	await shot("do_quet", o + Vector3(-4.6, 3.0, 5.5), o + Vector3(-4.6, 0.3, -1.5))
	await shot("do_quet2", o + Vector3(5.0, 3.0, 5.5), o + Vector3(5.0, 0.3, -1.5))
	# Bản mới (hàng trước) cạnh model cũ (hàng sau) cùng tỉ lệ nơi gọi.
	var o2 := Vector3(40, 0.02, -60)
	i = 0
	var sc := {"bucket": 3.0, "campfire-pit": 5.0, "campfire-fishing-stand": 5.0, "structure-canvas": 5.0, "workbench": 4.2, "workbench-anvil": 4.0, "resource-planks": 4.0, "tool-shovel": 4.0, "signpost": 5.0, "fish": 2.6, "fish-large": 2.4}
	for nm: String in TownKit.OLD:
		var path := (Island.VILLAGE + nm + ".gltf") if nm.begins_with("Prop_") or nm.begins_with("Door_") else ((Island.SURVIVAL if sc.has(nm) else Island.KIT) + nm + ".glb")
		if nm == "statue_column":
			path = Island.NATURE + nm + ".glb"
		var at := o2 + Vector3((i % 6) * 5.0, 0, -(i / 6) * 9.0)
		var n: Node3D = TownKit.node(path)
		var m: Node3D = Island.scene(path).instantiate()
		for e: Array in [[n, 0.0], [m, -3.6]]:
			(e[0] as Node3D).position = at + Vector3(0, 0, e[1])
			(e[0] as Node3D).rotation.y = 0.5
			(e[0] as Node3D).scale = Vector3.ONE * float(sc.get(nm, 1.0))
			add_child(e[0])
		print("DO ", nm, " tam_giac=", _tris((n as MeshInstance3D).mesh), " mat=", (n as MeshInstance3D).mesh.get_surface_count())  # no-tr
		i += 1
	for r in 4:
		await shot("do%d" % r, o2 + Vector3(12.5, 4.0, 9.5 - r * 9.0), o2 + Vector3(12.5, 0.6, -2.0 - r * 9.0))
	var f := TownKit.flag("flag-high", "navy@dong_lam")
	f.position = o2 + Vector3(-8, 0, 0)
	f.scale = Vector3.ONE * 2.2
	add_child(f)
	for v in [1, 2]:
		var c := TownKit.node(Island.KIT + "crate.glb", v)
		c.position = o2 + Vector3(-8.0 + v * 2.0, 0, 2.0)
		add_child(c)
	var g := GeoKit.Batch.new(o2)
	TownKit.greens(g, Transform3D(Basis(), o2 + Vector3(-8, 0.9, 3.5)), 2.4, 5)
	g.box(GeoKit.mat("wood_planks"), Vector3(2.5, 0.06, 0.8), Transform3D(Basis(), o2 + Vector3(-8, 0.87, 3.5)))
	g.flush(self, "Rau", 300.0, true)
	await shot("co", o2 + Vector3(-7, 2.6, 8.5), o2 + Vector3(-6.5, 1.6, 0))
