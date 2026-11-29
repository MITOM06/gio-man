extends Node3D
## Xem thử người: godot res://tools/human_view.tscn -- <png> [chế độ: lineup|pose] [animation] [thời điểm] [vũ khí] [góc: front|side|back]
## Dáng leo:      godot res://tools/human_view.tscn -- <png> climb <wall|hang|mantle> <phase> <progress> <góc: side|back|quarter|front>
## Thân trên:     godot res://tools/human_view.tscn -- <png> upper <anim chân> <t chân> <anim thân trên> <t thân trên> <vũ khí> <góc> [pitch]
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 and args[1] == "climb":
		await _climb_view(args)
		return
	if args.size() > 1 and args[1] == "upper":
		await _upper_view(args)
		return
	var out_path: String = args[0] if args.size() > 0 else "user://human.png"
	var mode: String = args[1] if args.size() > 1 else "lineup"
	var an: String = args[2] if args.size() > 2 else "Idle"
	var at: float = float(args[3]) if args.size() > 3 else 0.5
	var weapon: String = args[4] if args.size() > 4 else "none"
	var view: String = args[5] if args.size() > 5 else "front"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_m.mesh = pm
	floor_m.material_override = Human.flat(Color(0.75, 0.68, 0.52), 1.0)
	add_child(floor_m)
	var names := Human.OUTFITS.keys() if mode == "lineup" else [args[6] if args.size() > 6 else "player"]
	var x := -(names.size() - 1) * 0.5
	for n: String in names:
		var h := Human.create(n, 3 + int(x * 7.0))
		h.position = Vector3(x, 0, 0)
		add_child(h)
		h.set_weapon(weapon)
		h.play(an, 0.0)
		h.anim.seek(at, true)
		h.anim.pause()
		if OS.get_environment("GM_AXES") != "":
			var hh: Node3D = h._holder("DEF-hand.R")
			var g := Vector3(-0.805, 1.425, -0.035)
			for ax in 3:
				var d := [Vector3.RIGHT, Vector3.UP, Vector3.BACK][ax] as Vector3
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.012, 0.012, 0.012) + d * 0.35
				mi.mesh = bm
				mi.material_override = Human.flat([Color.RED, Color.GREEN, Color.BLUE][ax], 1.0)
				mi.position = g + d * 0.175
				hh.add_child(mi)
		x += 1.0
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 35
	var dist := 3.2 + names.size() * 0.95
	var target := Vector3(0, 1.0, 0)
	match view:
		"side": cam.position = target + Vector3(dist, 0.3, 0.3)
		"back": cam.position = target + Vector3(0.8, 0.5, -dist)
		"head":
			target = Vector3(0, 1.68, 0)
			cam.position = target + Vector3(0.45, 0.05, 0.9)
		"hand":
			target = Vector3(0, 1.15, 0)
			cam.position = target + Vector3(1.3, 0.4, 2.0)
		_: cam.position = target + Vector3(0.9, 0.5, dist)
	cam.look_at(target)
	cam.current = true
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_path)
	print("saved ", out_path)
	get_tree().quit()


func _box(pos: Vector3, size: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Human.flat(c, 0.95)
	mi.position = pos
	add_child(mi)


func _climb_view(args: PackedStringArray) -> void:
	var out_path: String = args[0]
	var cmode: String = args[2] if args.size() > 2 else "wall"
	var phase: float = float(args[3]) if args.size() > 3 else 0.0
	var progress: float = float(args[4]) if args.size() > 4 else 0.0
	var view: String = args[5] if args.size() > 5 else "quarter"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 210, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var stone := Color(0.62, 0.58, 0.52)
	_box(Vector3(0, -0.05, -2.0), Vector3(8, 0.1, 6), Color(0.75, 0.68, 0.52))
	var wz := ClimbPose.WALL_Z
	match cmode:
		"hang":
			_box(Vector3(0, (ClimbPose.HANG_Y - 0.02) * 0.5, wz + 0.5), Vector3(3.0, ClimbPose.HANG_Y - 0.02, 1.0), stone)
		"mantle":
			_box(Vector3(0, 0.53, 0.41 + 0.55), Vector3(3.0, 1.06, 1.2), stone)
		_:
			_box(Vector3(0, 1.6, wz + 0.5), Vector3(3.0, 3.2, 1.0), stone)
	var h := Human.create("player", 7)
	add_child(h)
	h.set_climb(cmode, phase, progress)
	if h._climb != null and cmode != "mantle":
		h._climb.weight = 1.0
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var target := Vector3(0, 1.25, 0.1)
	match view:
		"side":
			cam.position = target + Vector3(3.6, 0.3, -0.2)
		"back":
			cam.position = target + Vector3(0.0, 0.6, -3.8)
		"front":
			cam.position = target + Vector3(0.0, 1.9, 3.4)
		_:
			cam.position = target + Vector3(2.4, 0.9, -2.9)
	cam.look_at(target)
	cam.current = true
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_path)
	# Đo: bàn tay phải so với mặt tường.
	var sk := h.skeleton
	for b: String in ["DEF-hand.R", "DEF-hand.L", "DEF-foot.R", "DEF-hips", "DEF-head"]:
		var g := sk.get_bone_global_pose(sk.find_bone(b)).origin
		print(b, " ", g.snapped(Vector3.ONE * 0.01))
	print("saved ", out_path)
	get_tree().quit()


func _upper_view(args: PackedStringArray) -> void:
	var out_path: String = args[0]
	var base: String = args[2]
	var bt: float = float(args[3])
	var up: String = args[4]
	var ut: float = float(args[5])
	var weapon: String = args[6] if args.size() > 6 else "none"
	var view: String = args[7] if args.size() > 7 else "side"
	var pitch: float = float(args[8]) if args.size() > 8 else 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_box(Vector3(0, -0.05, 0), Vector3(12, 0.1, 12), Color(0.75, 0.68, 0.52))
	var h := Human.create("player", 7)
	add_child(h)
	var gm := OS.get_environment("GM_MELEE")
	var gg := OS.get_environment("GM_GUN")
	h.set_arms(gm if gm != "" else "kiem_cong", gg if gg != "" else "sung_ngan")
	h.set_weapon(weapon)
	h.aim_pitch(pitch)
	h.play(base, 0.0)
	h.anim.seek(bt, true)
	h.anim.pause()
	if up != "-":
		h.set_upper(up, 1.0, pitch, ut)
		h._upper.weight = 1.0
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 38
	var target := Vector3(0, 1.0, 0)
	match view:
		"front": cam.position = target + Vector3(0.6, 0.4, 3.6)
		"back": cam.position = target + Vector3(0.8, 0.5, -3.6)
		"quarter": cam.position = target + Vector3(2.6, 0.6, 2.6)
		"right": cam.position = target + Vector3(-3.0, 0.5, 1.2)
		"behind": cam.position = target + Vector3(-0.9, 0.5, -3.0)
		_: cam.position = target + Vector3(3.8, 0.3, 0.2)
	cam.look_at(target)
	cam.current = true
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_path)
	print("saved ", out_path)
	get_tree().quit()
