extends Node3D
## Xem thử đồ dựng của trại du mục (AH16) mà không cần nạp cả thế giới:
##   godot res://tools/north_view.tscn -- <tiền tố png> <các cảnh, cách nhau dấu phẩy>
## Cảnh: leu, leu2, trong, trong2, do1, do2, nguoi, nguoi2, di, ngoi, xuong, thuyen (đêm: thêm đuôi _dem).
var root: Node3D
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.80, 0.83, 0.88)
	fl.material_override = fm
	add_child(fl)
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	for v: String in args[1].split(","):
		_day(not v.ends_with("_dem"))
		if root != null:
			root.queue_free()
		root = Node3D.new()
		add_child(root)
		var t0 := Time.get_ticks_usec()
		@warning_ignore("redundant_await")
		await call("_v_" + v.trim_suffix("_dem"), v.ends_with("_dem"))
		print("VIEW %s dựng %.1f ms" % [v, (Time.get_ticks_usec() - t0) / 1000.0])
		for i in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, v])
	get_tree().quit()


func _day(on: bool) -> void:
	env.background_color = Color(0.62, 0.72, 0.84) if on else Color(0.03, 0.045, 0.08)
	env.ambient_light_color = Color(0.70, 0.77, 0.90) if on else Color(0.12, 0.16, 0.28)
	env.ambient_light_energy = 0.55 if on else 0.5
	sun.light_energy = 1.25 if on else 0.12
	sun.light_color = Color(1.0, 0.95, 0.86) if on else Color(0.6, 0.7, 1.0)
	sun.rotation_degrees = Vector3(-32, 38, 0)


func _look(from: Vector3, to: Vector3, fov := 45.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)


func _put(b: NorthKit.B) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.build(ArrayMesh.new(), NorthKit.prop_mat())
	root.add_child(mi)
	print("   đồ: %d tam giác" % (b.v.size() / 3))
	return mi


func _tent(kind: String, at: Vector3, yaw: float, glow := 0.0, full := true) -> void:
	var t := NorthKit.tent(kind)
	var mi := MeshInstance3D.new()
	mi.mesh = t["mesh"]
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	mi.set_instance_shader_parameter("seed", at.x)
	mi.set_instance_shader_parameter("glow", glow)
	root.add_child(mi)
	print("   lều %s: %d tam giác" % [kind, t["tris"]])
	if full:
		var b := NorthKit.B.new()
		b.xf = mi.transform
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		NorthKit.furnish(b, kind, rng, 4)
		_put(b)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.28)
	l.light_energy = 1.6
	l.omni_range = 5.0
	l.position = at + Vector3(0, 0.8, 0)
	root.add_child(l)


func _v_leu(night: bool) -> void:
	var g := 1.0 if night else 0.0
	_tent("non_to", Vector3(-7.5, 0, 0), 0.25, g)
	_tent("vom", Vector3(1.0, 0, 0.5), 0.0, g)
	_tent("non_nho", Vector3(8.0, 0, 0), -0.3, g)
	_look(Vector3(0.5, 2.2, 17.0), Vector3(0.3, 2.0, 0), 50)


func _v_leu2(night: bool) -> void:
	_tent("non", Vector3(0, 0, 0), 0.0, 1.0 if night else 0.0)
	_look(Vector3(1.6, 1.7, 7.4), Vector3(0, 1.7, 0), 55)


func _v_trong(night: bool) -> void:
	_tent("non", Vector3(0, 0, 0), 0.0, 1.0 if night else 0.0)
	_look(Vector3(0.1, 1.65, 2.9), Vector3(0, 1.0, -1.5), 78)


func _v_trong2(night: bool) -> void:
	_tent("vom", Vector3(0, 0, 0), 0.0, 1.0 if night else 0.0)
	_look(Vector3(-1.2, 1.6, -1.2), Vector3(0.6, 0.9, 2.0), 80)


func _v_do1(_n: bool) -> void:
	var b := NorthKit.B.new()
	b.rng.seed = 3
	b.xf = Transform3D(Basis(), Vector3(-5.5, 0, 0))
	NorthKit.fish_rack(b, 3.6, b.rng)
	b.xf = Transform3D(Basis(Vector3.UP, 0.2), Vector3(-1.2, 0, 1.5))
	NorthKit.hide_frame(b, b.rng, NorthKit.C_FUR_B)
	b.xf = Transform3D(Basis(Vector3.UP, -0.4), Vector3(3.2, 0, -1.0))
	NorthKit.cache(b, b.rng)
	b.xf = Transform3D(Basis(Vector3.UP, 0.9), Vector3(1.0, 0, 3.6))
	NorthKit.sled(b, b.rng, true)
	b.xf = Transform3D(Basis(Vector3.UP, 0.1), Vector3(7.2, 0, 2.0))
	NorthKit.windbreak(b, 3.4, b.rng)
	_put(b)
	_look(Vector3(0.5, 2.6, 11.5), Vector3(0.8, 1.5, 0), 55)


func _v_do2(_n: bool) -> void:
	var b := NorthKit.B.new()
	b.rng.seed = 4
	b.xf = Transform3D(Basis(), Vector3(0, 0, 0))
	NorthKit.big_fire(b, b.rng)
	for k in 3:
		var a := -0.9 + k * 0.9 + PI
		b.xf = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * 2.9)
		NorthKit.log_seat(b, 1.9, b.rng)
	var ks := ["hai_au", "gau", "hai_cau", "ca_voi"]
	for k in 4:
		b.xf = Transform3D(Basis(Vector3.UP, 0.35), Vector3(3.4 + k * 1.7, 0, 0.4))
		NorthKit.post(b, ks[k], b.rng)
	b.xf = Transform3D(Basis(Vector3.UP, 0.2), Vector3(-4.2, 0, 0.8))
	NorthKit.wood_pile(b, b.rng)
	b.xf = Transform3D(Basis(Vector3.UP, 0.1), Vector3(-7.4, 0, 1.0))
	NorthKit.bone_pile(b, b.rng)
	b.xf = Transform3D(Basis(), Vector3(-2.6, 0, 4.2))
	NorthKit.ice_hole(b, b.rng)
	b.xf = Transform3D(Basis(), Vector3(-3.4, 0, 4.4))
	NorthKit.stool(b)
	_put(b)
	_look(Vector3(0.6, 2.4, 11.0), Vector3(0.6, 1.1, 0), 58)


func _people(list: Array, gap: float, an: String, at: float) -> void:
	var x := -(list.size() - 1) * gap * 0.5
	for e: Array in list:
		var h := Human.create(HumanFur.outfit(e[0], e[1], e[2]), e[0], e[1])
		h.position = Vector3(x, 0, 0)
		h.scale = Vector3.ONE * float(e[3])
		root.add_child(h)
		h.play(an, 0.0)
		h.anim.seek(at, true)
		h.anim.pause()
		x += gap


const HANG := [[0, 0, "", 1.0], [1, 1, "", 0.97], [2, 0, "", 1.0], [3, 1, "", 0.97], [4, 0, "", 1.0], [5, 1, "", 0.95], [0, 0, "", 0.62]]


func _v_nguoi(_n: bool) -> void:
	_people(HANG, 0.95, Human.A_IDLE, 0.5)
	_look(Vector3(0.6, 1.35, 6.3), Vector3(0, 0.95, 0), 36)


func _v_nguoi2(_n: bool) -> void:
	_people(HANG, 0.95, Human.A_IDLE, 0.5)
	_look(Vector3(-1.5, 1.5, -6.0), Vector3(0, 0.95, 0), 36)


func _v_mat(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [1, 1, "", 1.0], [3, 1, "", 1.0], [4, 0, "", 1.0]], 0.7, Human.A_IDLE, 0.5)
	_look(Vector3(0.35, 1.68, 2.9), Vector3(0, 1.45, 0), 30)


func _v_di(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [1, 1, "", 1.0], [3, 1, "", 1.0], [2, 0, "", 1.0]], 1.3, Human.A_WALK, 0.35)
	_look(Vector3(5.2, 1.3, 3.0), Vector3(0, 0.95, 0), 34)


func _v_chay(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [1, 1, "", 1.0], [3, 1, "", 1.0], [2, 0, "", 1.0]], 1.3, Human.A_SPRINT, 0.2)
	_look(Vector3(5.2, 1.3, 3.0), Vector3(0, 0.95, 0), 34)


func _v_ngoi(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [1, 1, "", 1.0], [3, 1, "", 1.0], [2, 0, "", 1.0]], 1.2, Human.A_SIT, 0.3)
	_look(Vector3(3.2, 1.3, 4.4), Vector3(0, 0.75, 0), 34)


## Cùng một người ở nhiều nhịp của một hoạt cảnh.
func _phases(e: Array, an: String, times: Array, gap: float) -> void:
	var x := -(times.size() - 1) * gap * 0.5
	for t: float in times:
		var h := Human.create(HumanFur.outfit(e[0], e[1], e[2]), e[0], e[1])
		h.position = Vector3(x, 0, 0)
		root.add_child(h)
		h.play(an, 0.0)
		h.anim.seek(t * h.length(an), true)
		h.anim.pause()
		x += gap


func _v_chay2(_n: bool) -> void:
	_phases([2, 0, ""], Human.A_SPRINT, [0.0, 0.2, 0.4, 0.6, 0.8], 1.25)
	_look(Vector3(2.6, 1.2, 5.4), Vector3(0, 0.85, 0), 40)


func _v_di2(_n: bool) -> void:
	_phases([1, 1, ""], Human.A_WALK, [0.0, 0.2, 0.4, 0.6, 0.8], 1.05)
	_look(Vector3(2.0, 1.1, 4.6), Vector3(0, 0.8, 0), 40)


func _v_ngoi2(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [5, 1, "", 1.0], [3, 1, "xuong", 1.0]], 0.95, Human.A_SIT, 0.3)
	_look(Vector3(1.5, 1.25, 2.9), Vector3(0, 0.62, 0), 38)


func _v_nam(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [3, 1, "", 1.0]], 1.6, Human.A_IDLE, 0.5)
	for c in root.get_children():
		if c is Human:
			(c as Human).lie_down(0.0)
	_look(Vector3(2.6, 1.7, 2.6), Vector3(0, 0.2, -0.5), 42)


func _v_giay(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [1, 1, "", 1.0], [5, 1, "", 1.0]], 0.7, Human.A_IDLE, 0.5)
	_look(Vector3(1.0, 0.75, 2.1), Vector3(0, 0.28, 0), 36)


func _v_gay(_n: bool) -> void:
	_people([[0, 0, "", 1.0], [2, 0, "", 1.0], [3, 1, "xuong", 1.0], [4, 0, "", 1.0]], 0.7, Human.A_IDLE, 0.5)
	_look(Vector3(-0.8, 1.75, -2.6), Vector3(0, 1.45, 0), 34)


# ---------- Thuyền da ----------

## Người ngồi thử trên thuyền: đủ những gì SkinBoat hỏi tới.
class Rider extends Node3D:
	var human: Human
	var pose: PaddlePose


var boats: Array = []


func sea_floor(_p: Vector3) -> float:
	return -20.0


func nearby_ships(_p: Vector3, _r: float) -> Array:
	return []


func _boat(kind: String, at: Vector3, yaw: float, phase: float, hunt := -1.0) -> SkinBoat:
	var b := SkinBoat.new()
	root.add_child(b)
	b.setup(self, self, self, kind, at, yaw, [at, at + Vector3(0, 0, 50)])
	for i in b.crew.size():
		var r := Rider.new()
		root.add_child(r)
		r.human = Human.create(HumanFur.outfit(i, i % 3 == 1, "xuong" if kind == "xuong" else ""), i, i % 3 == 1)
		r.add_child(r.human)
		r.human.play(Human.A_IDLE if kind == "thuyen" and i == 5 else Human.A_SIT, 0.0)
		r.pose = PaddlePose.new()
		r.pose.weight = 1.0
		r.human.skeleton.add_child(r.pose)
		b.crew[i] = r
		if kind == "xuong":
			HumanFur.tuck(r.human, true)
	b.state = "san" if hunt >= 0.0 else "ra"
	b._stroke = 0.0 if hunt >= 0.0 else 1.0
	b._phase = phase
	b._hunt_t = hunt
	b._mark = at + Vector3(sin(yaw + 0.75), 0, cos(yaw + 0.75)) * (6.5 if kind == "xuong" else 9.5)
	b.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)      # cảnh thử không có sóng
	b._mark.y = 0.0
	b._pose(0.0)
	for i in b.crew.size():
		(b.crew[i] as Node3D).global_transform = b.global_transform * b.seat_xf(i)
	return b


func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.22, 0.28)
	m.roughness = 0.2
	mi.material_override = m
	mi.position.y = 0.012
	root.add_child(mi)


func _v_xuong(_n: bool) -> void:
	_sea()
	for k in 4:
		_boat("xuong", Vector3(-3.6 + k * 2.4, 0, 0), 0.0, k * 0.25)
	_look(Vector3(4.6, 2.3, 6.4), Vector3(0, 0.45, 0), 45)


func _v_xuong2(_n: bool) -> void:
	_sea()
	_boat("xuong", Vector3.ZERO, 0.0, 0.25)
	_look(Vector3(1.7, 1.35, 1.9), Vector3(0, 0.45, -0.1), 48)


func _hunt(kind: String, times: Array, gap: float) -> void:
	_sea()
	var x := -(times.size() - 1) * gap * 0.5
	for t: float in times:
		_boat(kind, Vector3(x, 0, 0), 0.0, 0.0, t)
		x += gap


func _v_xuong3(_n: bool) -> void:
	_hunt("xuong", [0.7, 1.1, 3.6, 6.1], 2.5)
	_look(Vector3(5.0, 2.6, 6.8), Vector3(0, 0.5, 0.4), 45)


func _v_xuong4(_n: bool) -> void:
	_hunt("xuong", [6.8, 7.5, 8.0, 8.5], 2.5)
	_look(Vector3(5.0, 2.6, 6.8), Vector3(0, 0.5, 0.4), 45)


func _v_thuyen(_n: bool) -> void:
	_sea()
	_boat("thuyen", Vector3.ZERO, 0.0, 0.05)
	_look(Vector3(6.6, 3.0, 6.6), Vector3(0, 1.0, 0), 50)


func _v_thuyen2(_n: bool) -> void:
	_sea()
	_boat("thuyen", Vector3.ZERO, 0.0, 0.30)
	_look(Vector3(2.9, 2.4, -3.4), Vector3(0, 0.75, 0.4), 60)


func _v_thuyen3(_n: bool) -> void:
	_hunt("thuyen", [0.7, 3.6, 6.1], 3.4)
	_look(Vector3(5.4, 3.0, 8.2), Vector3(0.2, 1.0, 2.8), 46)


func _v_thuyen5(_n: bool) -> void:
	_hunt("thuyen", [6.8, 7.7, 8.2], 3.4)
	_look(Vector3(5.4, 3.0, 8.2), Vector3(0.2, 1.0, 2.8), 46)


func _v_thuyen4(_n: bool) -> void:
	_sea()
	_boat("thuyen", Vector3.ZERO, 0.0, 0.8)
	_look(Vector3(-2.6, 1.9, 3.2), Vector3(0, 0.7, 0.2), 60)
