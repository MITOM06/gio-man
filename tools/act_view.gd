extends Node3D
## Soi động tác nhân vật: dựng một người, diễn từng động tác, chụp mỗi 0,1 s từ trước / bên trái / sau / bên phải,
## ghép thành một tấm ảnh cho mỗi động tác. Chạy có cửa sổ, nhịp khung cố định:
##   tools/run.sh 200 log.txt -w --resolution 640x360 --fixed-fps 60 res://tools/act_view.tscn
## Biến môi trường: AV_SEQ (danh sách phần, xem _run), AV_OUT (thư mục), AV_TAG, AV_SEX (m/f), AV_OUTFIT, AV_MELEE,
## AV_GUN, AV_SLOT (hong/lung), AV_PISTOL (nguc/that_lung), AV_STEP (giây giữa hai khung), AV_CELL (px).

var h: Human
var cams: Array[SubViewport] = []
var cell := Vector2i(300, 420)
var sheet: Array = []
var step := 0.1
var stage: Node3D
var fps := 60.0


func env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _ready() -> void:
	step = float(env("AV_STEP", "0.1"))
	var cs := env("AV_CELL", "")
	if cs != "":
		cell = Vector2i(int(cs), int(int(cs) * 1.4))
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.46, 0.50, 0.54)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.66, 0.72)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.38, 0.33)
	fm.roughness = 1.0
	fl.material_override = fm
	add_child(fl)
	stage = Node3D.new()
	add_child(stage)
	HumanAct.force_near = true
	_run()


## Các máy quay đi theo người: [hướng nhìn từ (độ quanh Y), cao, tầm (cao khung, m)].
func _cams(list: Array) -> void:
	for c in cams:
		c.queue_free()
	cams.clear()
	for v: Array in list:
		var sv := SubViewport.new()
		sv.size = cell
		sv.own_world_3d = false
		sv.world_3d = get_viewport().world_3d
		sv.msaa_3d = Viewport.MSAA_4X
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(sv)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = v[2]
		sv.add_child(cam)
		cam.set_meta("ang", deg_to_rad(v[0]))
		cam.set_meta("y", v[1])
		cam.set_meta("pit", deg_to_rad(v[3]) if v.size() > 3 else 0.0)
		cam.set_meta("off", v[4] if v.size() > 4 else Vector3.ZERO)
		cam.current = true
		cams.append(sv)
	_aim_cams()


func _aim_cams() -> void:
	var at := h.global_position if h != null else Vector3.ZERO
	for sv in cams:
		var cam := sv.get_child(0) as Camera3D
		var a: float = cam.get_meta("ang")
		var p: float = cam.get_meta("pit")
		var c: Vector3 = at + Vector3(0, cam.get_meta("y"), 0) + (cam.get_meta("off") as Vector3)
		cam.global_position = c + Vector3(sin(a) * cos(p), sin(p), cos(a) * cos(p)) * 4.0
		cam.look_at(c)


const VIEWS := [[0.0, 1.0, 2.15], [90.0, 1.0, 2.15], [180.0, 1.0, 2.15], [-90.0, 1.0, 2.15]]


func _grab() -> void:
	await RenderingServer.frame_post_draw
	var col: Array = []
	for sv in cams:
		col.append(sv.get_texture().get_image())
	sheet.append(col)


func _save(label: String) -> void:
	if sheet.is_empty():
		return
	var per := 12
	var part := 0
	while part * per < sheet.size():
		var n := mini(per, sheet.size() - part * per)
		var flat := sheet.size() == 1       # một thời điểm: các góc nhìn nằm ngang cho dễ xem
		var img := Image.create(cell.x * (cams.size() if flat else n), cell.y * (1 if flat else cams.size()), false, Image.FORMAT_RGB8)
		for i in n:
			for j in cams.size():
				var c: Image = sheet[part * per + i][j]
				c.convert(Image.FORMAT_RGB8)
				img.blit_rect(c, Rect2i(Vector2i.ZERO, cell), Vector2i(j * cell.x, 0) if flat else Vector2i(i * cell.x, j * cell.y))
		var dir := env("AV_OUT", "/tmp")
		var f := "%s/%s%s%s.jpg" % [dir, env("AV_TAG", ""), label, "" if sheet.size() <= per else "_%d" % (part + 1)]
		img.save_jpg(f, 0.86)
		print("AV saved ", f, " ", img.get_size())
		part += 1
	sheet.clear()


## Chụp n khung cách nhau step giây; each(i) gọi trước mỗi khung.
func film(label: String, secs: float, each := Callable()) -> void:
	var n := int(round(secs / step)) + 1
	var gap := maxi(1, int(round(step * fps)))
	for i in n:
		if each.is_valid():
			each.call(i * step)
		_aim_cams()
		await _grab()
		for j in gap:
			await get_tree().process_frame
	_save(label)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func person(outfit := "") -> void:
	if h != null:
		h.queue_free()
	var fem := 1 if env("AV_SEX", "m") == "f" else 0
	h = Human.create(outfit if outfit != "" else env("AV_OUTFIT", "player"), 3, fem)
	h.carry = env("AV_SLOT", "hong")
	h.pistol_at = env("AV_PISTOL", "nguc")
	stage.add_child(h)
	h.set_arms(env("AV_MELEE", "kiem_cong"), env("AV_GUN", "sung_ngan"))
	h.acts().sway(true)
	h.play(Human.A_IDLE, 0.0)
	_cams(VIEWS)
	await frames(20)


func _run() -> void:
	for seq: String in env("AV_SEQ", "worn").split(","):
		if has_method("s_" + seq):
			await call("s_" + seq)
		else:
			print("AV khong co phan ", seq)
	print("AV XONG")
	get_tree().quit()


## Mọi món vũ khí, vỏ, đồ cầm tay bày cạnh nhau.
func s_gallery() -> void:
	h = null
	var y := 1.9
	for id0: String in Weapons.MELEE_ORDER:
		var n := Weapons.build_melee(id0)
		stage.add_child(n)
		n.basis = Basis(Vector3.UP, PI * 0.5)
		n.position = Vector3(-0.85, y, 0)
		y -= 0.26
	for id: String in ["kiem_cong", "kiem_dai", "dao"]:
		var mi := MeshInstance3D.new()
		mi.mesh = Weapons.sheath_shape(id).commit()
		stage.add_child(mi)
		mi.basis = Basis(Vector3.UP, PI * 0.5)
		mi.position = Vector3(-0.95, y, 0)
		y -= 0.14
	y = 1.9
	for id: String in Weapons.GUN_ORDER:
		for side: float in [1.0, -1.0]:
			var g := Weapons.build_gun(id)
			stage.add_child(g)
			g.basis = Basis(Vector3.UP, PI * 0.5 * side)
			g.position = Vector3(0.45 if side > 0.0 else 1.5, y, 0)
			y -= 0.24
	cell = Vector2i(1500, 1200)
	_cams([[0.0, 1.05, 1.9, 0.0, Vector3(0.25, 0, 0)]])
	await frames(6)
	await _grab()
	_save("gallery")
	for c in stage.get_children():
		c.queue_free()


## Đứng, đi, chạy với đồ đeo trên người.
func s_worn() -> void:
	await person()
	var keep := cell
	cell = Vector2i(560, 800)
	_cams(VIEWS)
	await frames(10)
	await _grab()
	_save("worn_idle")
	cell = keep


func s_soi() -> void:
	await person()
	_cams([[90.0, 1.0, 2.6]])
	for part: String in ["", "body", "gear"]:
		h.body.visible = part != "body"
		h.rig.gear.visible = part != "gear"
		await frames(4)
		await _grab()
	_save("soi")


func s_run() -> void:
	await person()
	h.gait(Human.A_JOG, 4.4, 0.0)
	await frames(30)
	await film("run", 0.7)
	h.gait(Human.A_SPRINT, 7.0, 0.1)
	await frames(30)
	await film("sprint", 0.7)


func s_crouch() -> void:
	await person()
	h.play(Human.A_CROUCH_IDLE, 0.0)
	await frames(20)
	await _grab()
	h.play("Fixing_Kneeling", 0.1)
	await frames(100)
	await _grab()
	h.play(Human.A_SIT, 0.1)
	await frames(40)
	await _grab()
	_save("crouch")


func s_draw() -> void:
	await person()
	h.set_weapon("sword")
	h.play(Human.A_SWORD_IDLE, 0.25)
	await film("draw", 0.7)


func s_sheathe() -> void:
	await person()
	h.set_weapon("sword", true)
	h.play(Human.A_SWORD_IDLE, 0.0)
	await frames(20)
	h.set_weapon("none")
	h.play(Human.A_IDLE, 0.35)
	await film("sheathe", 1.0)


func s_gun() -> void:
	await person()
	h.set_weapon("pistol")
	await film("gun_draw", 0.8, func(_t: float) -> void: pass)
	h.set_weapon("none")
	await film("gun_stow", 0.9)


## Nạp đạn: tiến độ đẩy theo thời gian nạp thật của khẩu súng.
func s_reload() -> void:
	await person()
	h.set_weapon("pistol", true)
	await frames(20)
	var dur: float = Weapons.GUNS[h.gun_id].reload
	_aiming = false
	h.acts().start(ActDefs.load_gun(h, dur))
	h.acts().paused = true
	var z := env("AV_ZOOM", "")
	if z != "":
		_cams([[20.0, 1.25, 1.05], [-70.0, 1.25, 1.05]] if z == "1" else [[0.0, 1.1, 1.8], [90.0, 1.1, 1.8], [-90.0, 1.1, 1.8]])
	_reload_dur = dur
	await film("reload", dur + 0.2)
	_reload_dur = 0.0
	_aiming = true


var _aiming := true
var _reload_dur := 0.0


func _process(_d: float) -> void:
	if _reload_dur > 0.0 and h.act.busy():
		h.act.seek(h.act.t + _d / _reload_dur)
		if h.act.t >= 1.0:
			h.act._close(false)
	if h != null and h.weapon == "pistol" and _aiming:
		h.set_upper(Human.A_PISTOL_AIM, 1.0, 0.0)
