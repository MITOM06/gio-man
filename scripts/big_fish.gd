class_name BigFish
extends Node3D
## Cá lớn để săn bằng lao móc: cá mập trắng lớn (húc xuồng), cá đuối khổng lồ (bơi nhanh, kéo xa),
## cá voi sát thủ (lặn lâu rồi trồi lên sát xuồng). Toạ độ toàn cục, mặt nhìn +Z.

signal rammed(fish: BigFish)
signal died(fish: BigFish)

const KINDS := {
	"white": {"name": "Cá mập trắng lớn", "len": 6.2, "hp": 160.0, "speed": 4.2, "dash": 8.5, "pull": 3.6, "depth": -1.0,
		"tint": Color(0.38, 0.44, 0.50), "belly": Color(0.92, 0.92, 0.90), "loot": {"rang": [4, 7], "da": [5, 9]}},
	"ray": {"name": "Cá đuối khổng lồ", "len": 5.0, "hp": 120.0, "speed": 5.5, "dash": 9.5, "pull": 6.0, "depth": -0.9,
		"tint": Color(0.16, 0.18, 0.22), "belly": Color(0.90, 0.90, 0.88), "loot": {"da": [8, 12], "dau": [3, 6]}},
	"orca": {"name": "Cá voi sát thủ", "len": 7.0, "hp": 220.0, "speed": 4.6, "dash": 8.0, "pull": 4.4, "depth": -1.4,
		"tint": Color(0.04, 0.04, 0.05), "belly": Color(0.95, 0.95, 0.94), "loot": {"dau": [8, 14], "da": [4, 8]}},
}

static var _ray_mesh: ArrayMesh

var kind := "white"
var display_name := ""
var hp := 100.0
var max_hp := 100.0
var alive := true
var hooked := false
var home := Vector3.ZERO
var radius := 180.0
var boat: Node3D = null          # xuồng đang săn (do hunt.gd đặt), null = không có ai săn
var state := "roam"              # roam | stalk | charge | dive | flee | dead
var length := 6.0

var _def: Dictionary = {}
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _ang := 0.0
var _dir := Vector3.FORWARD
var _t := 0.0
var _depth := -1.0
var _state_t := 0.0
var _splash_t := 0.0
var _dead_t := 0.0
var _label: Label3D


static func create(kind_name: String, home_pos: Vector3, zone_r: float, seed_v: int) -> BigFish:
	var f := BigFish.new()
	f.kind = kind_name
	f._def = KINDS[kind_name]
	f.display_name = str(f._def["name"])
	f.max_hp = float(f._def["hp"])
	f.hp = f.max_hp
	f.length = float(f._def["len"])
	f.home = home_pos
	f.radius = zone_r
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	f._ang = rng.randf() * TAU
	f._depth = float(f._def["depth"])
	f._mesh = MeshInstance3D.new()
	f._mat = ShaderMaterial.new()
	if kind_name == "ray":
		f._mesh.mesh = _ray()
		f._mat.shader = load("res://shaders/ray_wings.gdshader")
		f._mat.set_shader_parameter("tint", f._def["tint"])
		f._mat.set_shader_parameter("belly_color", f._def["belly"])
		f._mesh.scale = Vector3.ONE * f.length
	else:
		f._mesh.mesh = SeaLife.fish_mesh("shark")
		f._mat.shader = load("res://shaders/fish_single.gdshader")
		f._mat.set_shader_parameter("tint", f._def["tint"])
		f._mat.set_shader_parameter("belly_color", f._def["belly"])
		f._mat.set_shader_parameter("wiggle", 0.07)
		f._mat.set_shader_parameter("beat", 2.2)
		f._mesh.scale = Vector3.ONE * f.length
		if kind_name == "orca":
			# Cá voi: thân mập hơn, vây lưng cao.
			f._mesh.scale = Vector3(f.length * 1.35, f.length * 1.25, f.length)
	f._mesh.material_override = f._mat
	f._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(f._mesh)
	f._label = Label3D.new()
	f._label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f._label.font_size = 48
	f._label.pixel_size = 0.01
	f._label.outline_size = 12
	f._label.no_depth_test = true
	f._label.visible = false
	f.add_child(f._label)
	f.position = home_pos + Vector3(cos(f._ang), 0, sin(f._ang)) * zone_r * 0.5
	f.position.y = f._depth
	return f


## Mesh cá đuối: thân dẹt hình thoi, cánh rộng, đuôi roi. Dài 1 đơn vị theo Z (mũi +Z).
static func _ray() -> ArrayMesh:
	if _ray_mesh != null:
		return _ray_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 14
	var nz := 10
	var grid: Array = []
	for j in nz + 1:
		var v := j / float(nz)
		var z := lerpf(0.42, -0.30, v)
		var half := sin(PI * pow(v, 0.8)) * 0.85 + 0.02    # bề ngang cánh theo chiều dài
		var row: Array = []
		for i in nx + 1:
			var u := i / float(nx) * 2.0 - 1.0
			var x := u * half
			var thick := (1.0 - u * u) * 0.06 * (1.0 - absf(v - 0.4))
			row.append([Vector3(x, thick, z), Vector3(x, -thick * 0.6, z), absf(u)])
		grid.append(row)
	for j in nz:
		for i in nx:
			var q := [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
			# Mặt lưng (COLOR.r = 1) và mặt bụng (COLOR.r = 0); COLOR.g = độ xa thân (để vỗ cánh).
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(1.0, float(q[idx][2]), 0, 1))
				st.add_vertex(q[idx][0])
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(0.0, float(q[idx][2]), 0, 1))
				st.add_vertex(q[idx][1])
	# Hai thuỳ đầu và đuôi roi.
	for sx: float in [-1.0, 1.0]:
		for vtx: Vector3 in [Vector3(0.05 * sx, 0.02, 0.40), Vector3(0.16 * sx, 0.0, 0.50), Vector3(0.12 * sx, 0.0, 0.36)]:
			st.set_color(Color(1.0, 0.0, 0, 1))
			st.add_vertex(vtx)
	for vtx: Vector3 in [Vector3(-0.015, 0.0, -0.28), Vector3(0.015, 0.0, -0.28), Vector3(0.0, 0.0, -0.95)]:
		st.set_color(Color(1.0, 0.0, 0, 1))
		st.add_vertex(vtx)
	st.generate_normals()
	_ray_mesh = st.commit()
	return _ray_mesh


func hurt(dmg: float) -> void:
	if not alive:
		return
	hp = maxf(0.0, hp - dmg)
	FX.splash(get_parent(), Vector3(global_position.x, Waves.height(global_position.x, global_position.z), global_position.z))
	Sfx.play("splash", global_position, 2.0)
	if hp <= 0.0:
		alive = false
		hooked = false
		state = "dead"
		if kind != "ray":
			_mat.set_shader_parameter("alive", 0.0)
		died.emit(self)
	else:
		# Bị đâm thì vùng vẫy bỏ chạy (cá mập trắng đôi khi quay lại húc).
		state = "flee" if (kind == "ray" or randf() < 0.6) else "charge"
		_state_t = 0.0


func loot() -> Dictionary:
	var out := {}
	var l: Dictionary = _def["loot"]
	for k: String in l:
		var r: Array = l[k]
		out[k] = randi_range(int(r[0]), int(r[1]))
	return out


func _process(delta: float) -> void:
	_t += delta
	_state_t += delta
	var p := global_position
	if state == "dead":
		# Nổi bụng lên mặt nước rồi chìm dần.
		_dead_t += delta
		var wy := Waves.height(p.x, p.z)
		global_position.y = lerpf(p.y, wy - 0.3 - maxf(0.0, _dead_t - 25.0) * 0.4, 1.0 - exp(-1.5 * delta))
		rotation.z = lerp_angle(rotation.z, PI, 1.0 - exp(-1.2 * delta))
		_label.visible = false
		if _dead_t > 40.0:
			queue_free()
		return
	var spd := float(_def["speed"])
	var want := _dir
	var to_boat := Vector3.ZERO
	var dboat := 1e9
	if boat != null and is_instance_valid(boat):
		to_boat = boat.global_position - p
		to_boat.y = 0.0
		dboat = to_boat.length()
	match state:
		"roam":
			_ang += delta * spd / maxf(radius * 0.5, 30.0)
			var goal := home + Vector3(cos(_ang), 0, sin(_ang)) * radius * 0.5
			want = goal - p
			if boat != null and dboat < 70.0:
				state = "stalk"
				_state_t = 0.0
		"stalk":
			# Vòng quanh xuồng ở bán kính 16–20 m.
			if dboat > 1e8:
				state = "roam"
			else:
				var side := Vector3(-to_boat.z, 0, to_boat.x).normalized()
				want = side * 1.0 + to_boat.normalized() * clampf((dboat - 18.0) / 10.0, -1.0, 1.0)
				var aggressive := kind == "white" or kind == "orca"
				if aggressive and _state_t > (7.0 if kind == "white" else 10.0):
					state = "dive" if kind == "orca" else "charge"
					_state_t = 0.0
		"charge":
			if dboat > 1e8:
				state = "roam"
			else:
				want = to_boat
				spd = float(_def["dash"])
				if dboat < length * 0.45 + 1.6:
					rammed.emit(self)
					state = "flee"
					_state_t = 0.0
				elif _state_t > 9.0:
					state = "stalk"
					_state_t = 0.0
		"dive":
			# Cá voi lặn sâu đi vòng ra sau rồi trồi lên lao vào xuồng.
			want = Vector3(-to_boat.z, 0, to_boat.x)
			_depth = lerpf(_depth, -9.0, 1.0 - exp(-1.0 * delta))
			if _state_t > 6.0:
				state = "charge"
				_state_t = 0.0
		"flee":
			want = -to_boat if dboat < 1e8 else (p - home)
			spd = float(_def["dash"]) * (0.8 if hooked else 1.0)
			if _state_t > (6.0 if hooked else 4.0):
				state = "stalk" if boat != null else "roam"
				_state_t = 0.0
	if state != "dive":
		_depth = lerpf(_depth, float(_def["depth"]), 1.0 - exp(-0.8 * delta))
	want.y = 0.0
	if want.length() > 0.01:
		_dir = _dir.slerp(want.normalized(), 1.0 - exp(-(2.2 if state == "charge" else 1.2) * delta)).normalized()
	var np := p + _dir * spd * delta
	# Không rời vùng săn quá xa khi không bị móc.
	if not hooked and Vector2(np.x - home.x, np.z - home.z).length() > radius * 1.6:
		_dir = (home - p).normalized()
	np.y = Waves.height(np.x, np.z) + _depth
	global_position = np
	if _dir.length() > 0.01:
		var b := Basis.looking_at(_dir, Vector3.UP, true)
		# Cá đuối nghiêng theo vòng; cá khác uốn nhẹ.
		var bank := clampf(_dir.cross(want.normalized() if want.length() > 0.01 else _dir).y * 3.0, -0.4, 0.4)
		global_transform.basis = b * Basis(Vector3(0, 0, 1), -bank)
	if kind == "ray":
		_mat.set_shader_parameter("flap_speed", 2.0 if state == "roam" else 4.0)
	# Vây nhô khỏi mặt nước: bọt nhỏ khi bơi nhanh sát mặt.
	_splash_t -= delta
	if _splash_t <= 0.0 and (hooked or state == "charge" or state == "flee") and _depth > -2.0:
		_splash_t = 0.45 if hooked else 0.9
		FX.burst(get_parent(), Vector3(np.x, Waves.height(np.x, np.z), np.z), Color(0.95, 0.98, 1.0, 0.8), 6,
			Vector3.UP, 30.0, 2.0, 5.0, 0.7, 0.9, 1.5, Vector3(0, -9, 0))
	# Nhãn tên + máu khi đang săn ở gần.
	_label.visible = boat != null and dboat < 60.0
	if _label.visible:
		var n := int(round(hp / max_hp * 10.0))
		_label.text = "%s\n%s%s" % [tr(display_name), "█".repeat(n), "░".repeat(10 - n)]
		_label.modulate = Color(1.0, 0.55, 0.4) if hooked else Color(1.0, 0.92, 0.75)
		_label.global_position = np + Vector3(0, absf(_depth) + 3.5, 0)
