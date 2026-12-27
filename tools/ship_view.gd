extends Node3D
## Chụp nhiều tàu, nhiều góc trong một lượt chạy (AL1, AL2, AJ4).
## Chạy: tools/run.sh 200 <log> -w --resolution 1920x1080 res://tools/ship_view.tscn -- <thư mục> <mục> <mục> ...
## Mục: id,phe,góc[,furl|open|night|loNN|z<met>]  (nhiều tàu cạnh nhau: id1+id2+id3,phe1+phe2+phe3,row)
## Góc: side | q | bow | stern | sternq | deck | deckf | mid | helm | guns | hold | hold2 | cabin | rig | keel | row | rowf | far

var _cam := Camera3D.new()
var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _ocean: Ocean


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.20, 0.38, 0.62)
	sm.sky_horizon_color = Color(0.70, 0.78, 0.84)
	sm.ground_horizon_color = Color(0.70, 0.78, 0.84)
	sky.sky_material = sm
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.75
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.25
	_env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun.rotation_degrees = Vector3(-38, 62, 0)
	_sun.light_energy = 1.7
	_sun.light_color = Color(1.0, 0.94, 0.84)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 220.0
	add_child(_sun)
	_ocean = Ocean.new()
	add_child(_ocean)
	_cam.near = 0.08
	_cam.far = 4000.0
	add_child(_cam)
	_cam.current = true
	for i in range(1, args.size()):
		await _one(dir, args[i])
	get_tree().quit()


func _one(dir: String, item: String) -> void:
	var a := item.split(",")
	var ids := a[0].split("+")
	var facs := a[1].split("+")
	var view: String = a[2]
	var opt: PackedStringArray = a.slice(3)
	var night: bool = opt.has("night")
	ShipBuilder.set_night(1.0 if night else 0.0)
	_sun.light_energy = 0.12 if night else 1.7
	_env.ambient_light_energy = 0.10 if night else 0.75
	_env.background_energy_multiplier = 0.06 if night else 1.0
	var holder := Node3D.new()
	add_child(holder)
	var x := 0.0
	var first := {}
	var spec0 := {}
	var t0 := Time.get_ticks_msec()
	for i in ids.size():
		var s: Dictionary = Game.SHIPS[maxi(Game.ship_index(ids[i]), 0)]
		var b := ShipBuilder.build(s, facs[i % facs.size()])
		var n: Node3D = b.root
		x += float(s["beam"]) * 0.5 + (0.0 if i == 0 else 11.0)
		n.position = Vector3(x, 0, 0)
		x += float(s["beam"]) * 0.5 + 11.0
		holder.add_child(n)
		if i == 0:
			first = b
			spec0 = s
		for sail: Dictionary in b.sails:
			var gi: GeometryInstance3D = sail.node
			gi.set_instance_shader_parameter("fill", 1.1)
			if opt.has("furl"):
				if sail.kind == "square":
					gi.scale = Vector3(1.0, 0.05, 0.3)
				gi.set_instance_shader_parameter("furl", 1.0)
			if opt.has("nosail"):
				gi.visible = false
	var ms := Time.get_ticks_msec() - t0
	var p: Dictionary = first.profile
	var o: Vector3 = (first.root as Node3D).position
	var L: float = p.L
	var B: float = p.B
	var dy := ShipBuilder.deck_y(p, 0.5)
	var target := o
	_cam.fov = 50.0
	match view:
		"side":
			var top: float = (first.mast_top as Vector3).y
			target = o + Vector3(0, top * 0.44, -L * 0.04)
			_cam.position = target + Vector3(maxf(L * 1.2, top * 1.35), -top * 0.30, 0)
		"q":
			var top: float = (first.mast_top as Vector3).y
			target = o + Vector3(0, top * 0.46, -L * 0.04)
			_cam.position = target + Vector3(0.78, -0.16, 0.62) * maxf(L * 1.15, top * 1.4)
		"bow":
			target = o + Vector3(0, L * 0.42, -L * 0.1)
			_cam.position = target + Vector3(L * 1.25, -L * 0.20, -L * 1.2)
		"bowc":
			target = o + Vector3(0, dy + 0.8, -L * 0.52)
			_cam.position = target + Vector3(B * 0.9, 0.6, -B * 0.9)
		"stern":
			target = o + Vector3(0, dy + 1.0, L * 0.5)
			_cam.position = target + Vector3(B * 0.35, 0.5, B * 1.25)
		"sternq":
			target = o + Vector3(B * 0.3, dy + 0.3, L * 0.46)
			_cam.position = target + Vector3(B * 1.0, 1.4, B * 0.9)
		"deck":
			target = o + Vector3(0, dy, L * 0.05)
			_cam.position = o + Vector3(B * 0.35, dy + 7.0, L * 0.48)
			_cam.fov = 60.0
		"deckf":
			target = o + Vector3(0, dy, -L * 0.05)
			_cam.position = o + Vector3(-B * 0.3, dy + 6.0, -L * 0.42)
			_cam.fov = 60.0
		"mid":
			var z := L * 0.12
			for q: String in opt:
				if q.begins_with("z"):
					z = float(q.substr(1))
			_cam.position = Vector3(o.x + B * 0.16, ShipLayout.floor_y(p, 0, z) + 1.7, z)
			target = Vector3(o.x - B * 0.10, _cam.position.y - 0.45, z - 6.0)
			_cam.fov = 70.0
		"rail", "raill":      # đứng giữa boong nhìn sang mạn phải / trái
			var z := L * 0.12
			for q: String in opt:
				if q.begins_with("z"):
					z = float(q.substr(1))
			var sx := 1.0 if view == "rail" else -1.0
			var hw := ShipLayout.deck_half_width(p, z)
			_cam.position = Vector3(o.x + (hw - 4.6) * sx, ShipLayout.floor_y(p, 0, z) + 1.9, z)
			target = Vector3(o.x + hw * sx, _cam.position.y - 1.35, z)
			_cam.fov = 75.0
		"helm":
			target = o + ShipLayout.helm_pos(p) + Vector3(0, 0.9, -1.0)
			_cam.position = o + ShipLayout.helm_pos(p) + Vector3(1.4, 2.0, 2.0)
			_cam.fov = 65.0
		"guns":
			var m: Vector3 = first.muzzles_r[(first.muzzles_r as Array).size() / 2]
			target = o + m + Vector3(-1.0, 0, 0)
			_cam.position = o + m + Vector3(-3.0, 1.2, 1.9)
			_cam.fov = 60.0
		"gunsout":
			var m2: Vector3 = first.muzzles_r[(first.muzzles_r as Array).size() / 2]
			target = o + m2 + Vector3(-0.5, 0, 0)
			_cam.position = o + m2 + Vector3(4.0, 0.8, 2.6)
		"hold":
			var hp := ShipLayout.hatch_pos(p)
			_cam.position = o + Vector3(0.0, ShipLayout.level_y(p, 1) + 1.6, hp.z - 1.4)
			target = _cam.position + Vector3(0.1, -0.15, 5.0)
			_cam.fov = 75.0
		"hold2":
			_cam.position = o + Vector3(0.2, ShipLayout.level_y(p, 1) + 1.6, ShipLayout.z_of(p, 0.62))
			target = _cam.position + Vector3(-0.1, -0.12, -5.0)
			_cam.fov = 75.0
		"cabin":
			_cam.position = o + Vector3(0.3, ShipLayout.level_y(p, 1) + 1.6, ShipLayout.z_of(p, 0.775))
			target = o + Vector3(0, ShipLayout.level_y(p, 1) + 1.0, ShipLayout.z_of(p, 0.90))
			_cam.fov = 75.0
		"rig":
			var mt: Dictionary = ShipLayout.masts(p, int(spec0["masts"]))[0]
			target = o + Vector3(0, float(mt.top_y) + 0.3, float(mt.z))
			_cam.position = target + Vector3(6.5, 1.0, 6.0)
			_cam.fov = 55.0
		"water":
			target = o + Vector3(B * 0.5, 0.8, 0)
			_cam.position = target + Vector3(5.0, 1.0, 3.0)
		"row", "rowf":
			var mid := Vector3(x * 0.5 - 5.0, L * 0.22, 0)
			target = mid
			_cam.position = mid + Vector3(x * 0.18, L * 0.12, (1.0 if view == "row" else -1.0) * maxf(x * 1.05, L * 1.3))
			_cam.fov = 45.0
		"far":
			target = Vector3(x * 0.5, 12, 0)
			_cam.position = target + Vector3(120, 10, 300)
			_cam.fov = 45.0
	# Trong game khoang chỉ hiện (cùng đèn của nó) khi có người ở dưới.
	(first.hold as Node3D).visible = view in ["hold", "hold2", "cabin"]
	for n: Node in holder.get_children():
		if n.has_node("Oars"):
			var oars := n.get_node("Oars") as MeshInstance3D
			oars.visible = opt.has("oar") or opt.has("row")
			oars.set_instance_shader_parameter("row", 1.0)
			oars.set_instance_shader_parameter("phase", 4.4)
		if n.has_node("HatchDark"):
			(n.get_node("HatchDark") as Node3D).visible = not (first.hold as Node3D).visible
		if n != first.root:
			(n.get_node("Hold") as Node3D).visible = false
	_cam.look_at(target)
	_ocean.follow(_cam.position, [])
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var nm := "%s_%s_%s%s" % [a[0].replace("+", "-").left(60), facs[0].replace("@", "-").get_slice("~", 0), view, "" if opt.is_empty() else "_" + "_".join(opt)]
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, nm], 0.9)
	print("VIEW ", nm, " build ", ms, " ms draw ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prim ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))  # no-tr
	holder.queue_free()
	await get_tree().process_frame
