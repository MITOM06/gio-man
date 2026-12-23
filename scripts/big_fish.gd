class_name BigFish
extends Node3D
## Cá lớn để săn bằng lao móc: cá mập trắng (húc xuồng), manta (bơi nhanh, kéo xa), cá voi sát thủ (lặn lâu rồi trồi
## lên sát xuồng), cá nhà táng và cá voi lưng gù (to, chậm, trâu; phun vòi, lặn sâu khi đau, quật đuôi).
## Thân dựng ở sea_beast.gd. Toạ độ toàn cục, mặt nhìn +Z.

signal rammed(fish: BigFish)
signal died(fish: BigFish)

## girth: bán kính trúng lao (theo chiều dài); hz: nhịp đuôi nền; amp: biên độ đuôi; fin: đỉnh vây / lưng (theo chiều dài).
const KINDS := {
	"white": {"name": "Cá mập trắng lớn", "len": 6.2, "hp": 160.0, "speed": 4.2, "dash": 8.5, "pull": 3.6, "depth": -1.0,
		"mesh": "shark", "girth": 0.14, "hz": 0.25, "amp": 0.070, "fin": 0.24,
		"tint": Color(0.27, 0.32, 0.36), "belly": Color(0.90, 0.90, 0.87), "loot": {"rang": [4, 7], "da": [5, 9]}},
	"ray": {"name": "Cá đuối khổng lồ", "len": 5.0, "hp": 120.0, "speed": 5.5, "dash": 9.5, "pull": 6.0, "depth": -0.9,
		"mesh": "manta", "girth": 0.4, "hz": 0.2, "amp": 0.060, "fin": 0.10,
		"tint": Color(0.045, 0.055, 0.07), "belly": Color(0.90, 0.90, 0.88), "loot": {"da": [8, 12], "dau": [3, 6]}},
	"orca": {"name": "Cá voi sát thủ", "len": 7.0, "hp": 220.0, "speed": 4.6, "dash": 8.0, "pull": 4.4, "depth": -1.4,
		"mesh": "orca", "girth": 0.14, "hz": 0.22, "amp": 0.058, "fin": 0.34,
		"tint": Color(0.014, 0.016, 0.020), "belly": Color(0.93, 0.93, 0.91), "loot": {"dau": [8, 14], "da": [4, 8]}},
	"sperm": {"name": "Cá nhà táng", "len": 15.0, "hp": 520.0, "speed": 2.4, "dash": 5.6, "pull": 5.2, "depth": -1.3,
		"mesh": "sperm", "girth": 0.12, "hz": 0.10, "amp": 0.052, "fin": 0.12, "whale": true,
		"tint": Color(0.15, 0.135, 0.13), "belly": Color(0.75, 0.73, 0.70), "loot": {"dau": [14, 20], "da": [5, 8]}},
	"humpback": {"name": "Cá voi lưng gù", "len": 13.5, "hp": 440.0, "speed": 2.6, "dash": 5.0, "pull": 4.8, "depth": -1.2,
		"mesh": "humpback", "girth": 0.125, "hz": 0.11, "amp": 0.055, "fin": 0.13, "whale": true,
		"tint": Color(0.035, 0.043, 0.055), "belly": Color(0.86, 0.87, 0.85), "loot": {"dau": [10, 16], "da": [8, 12]}},
}

var kind := "white"
var display_name := ""
var hp := 100.0
var max_hp := 100.0
var alive := true
var hooked := false
var home := Vector3.ZERO
var radius := 180.0
var boat: Node3D = null          # xuồng đang săn (do hunt.gd đặt), null = không có ai săn
var state := "roam"              # roam | stalk | charge | dive | flee | slap | dead
var length := 6.0
var whale := false
var last_attack := "ram"         # "ram" | "slap"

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
var _phase := 0.0
var _amp := 0.0
var _bend := 0.0
var _lift := 0.0
var _spout_t := 3.0
var _dive_cd := 0.0
var _wake: MeshInstance3D
var _trail: Array = []           # [vị trí mặt nước, hướng ngang, tuổi]
var _trail_t := 0.0


static func create(kind_name: String, home_pos: Vector3, zone_r: float, seed_v: int) -> BigFish:
	var f := BigFish.new()
	f.kind = kind_name
	f.add_to_group("sea_beast")     # mặt biển không coi thân cá là bãi cạn (ocean.gd)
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
	f.whale = bool(f._def.get("whale", false))
	f._spout_t = rng.randf_range(2.0, 7.0)
	f._mesh = MeshInstance3D.new()
	var mk := str(f._def["mesh"])
	f._mesh.mesh = SeaBeast.mesh(mk)
	f._mat = SeaBeast.material(mk, f._def["tint"], f._def["belly"])
	f._mesh.scale = Vector3.ONE * f.length
	f._mesh.material_override = f._mat
	f._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(f._mesh)
	f._wake = MeshInstance3D.new()
	f._wake.mesh = ImmediateMesh.new()
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.vertex_color_use_as_albedo = true
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	f._wake.material_override = wm
	f._wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f._wake.top_level = true
	f.add_child(f._wake)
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


## Bán kính trúng lao quanh trục thân.
func hit_radius() -> float:
	return length * float(_def["girth"]) + 0.35


## Chóp đuôi (toạ độ toàn cục).
func tail_tip() -> Vector3:
	return global_position - global_transform.basis.z.normalized() * length * 0.52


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
		_amp = 0.0
		_lift = 0.0
		_mat.set_shader_parameter("amp", 0.0)
		_mat.set_shader_parameter("lift", 0.0)
		_mat.set_shader_parameter("bend", 0.0)
		(_wake.mesh as ImmediateMesh).clear_surfaces()
		died.emit(self)
	else:
		# Bị đâm thì vùng vẫy bỏ chạy (cá mập trắng đôi khi quay lại húc).
		state = "flee" if (kind == "ray" or randf() < 0.6) else "charge"
		if whale:
			# Cá voi đau thì lặn sâu (không lặn liên tục, chừa lúc cho người săn phóng tiếp).
			if _dive_cd <= 0.0 and randf() < 0.65:
				state = "dive"
				_dive_cd = 16.0
			elif kind == "sperm" and randf() < 0.45:
				state = "charge"
			else:
				state = "flee"
		_lift = 0.0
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
		(_wake.mesh as ImmediateMesh).clear_surfaces()
		if _dead_t > 40.0:
			queue_free()
		return
	_dive_cd = maxf(0.0, _dive_cd - delta)
	var spd := float(_def["speed"])
	var want := _dir
	var drift := Vector3.ZERO     # xê dịch thân không theo hướng mũi (lùi đuôi về phía xuồng)
	var lift_to := 0.0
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
			# Vòng quanh xuồng ở bán kính 16–20 m (cá voi vòng rộng hơn).
			if dboat > 1e8:
				state = "roam"
			else:
				var ring := maxf(18.0, length * 1.7)
				var side := Vector3(-to_boat.z, 0, to_boat.x).normalized()
				want = side * 1.0 + to_boat.normalized() * clampf((dboat - ring) / 10.0, -1.0, 1.0)
				if whale:
					if _state_t > 6.0 and dboat < ring + 12.0:
						# Cá nhà táng khi thì húc khi thì quật đuôi; cá voi lưng gù chỉ quật đuôi.
						state = "charge" if kind == "sperm" and randf() < 0.35 else "slap"
						_state_t = 0.0
				elif kind != "ray" and _state_t > (7.0 if kind == "white" else 10.0):
					state = "dive" if kind == "orca" else "charge"
					_state_t = 0.0
		"slap":
			# Quay lưng lại, lùi đuôi tới sát xuồng, giơ cao rồi đập xuống. Chèo ra xa kịp thì trượt.
			if dboat > 1e8:
				state = "roam"
			else:
				var n := to_boat.normalized()
				want = -n
				if _state_t < 3.4:
					var goal2 := boat.global_position - n * (length * 0.52 + 4.0)
					var d2 := goal2 - p
					d2.y = 0.0
					drift = d2.limit_length(float(_def["dash"]) * delta)
				spd = 0.0
				if _state_t > 3.4 and _state_t < 4.6:
					lift_to = 1.0
				elif _state_t >= 4.6:
					lift_to = -0.15
					if _lift < 0.25:
						_slam()
						state = "flee"
						_state_t = 0.0
				if _state_t > 9.0:
					state = "stalk"
					_state_t = 0.0
		"charge":
			if dboat > 1e8:
				state = "roam"
			else:
				want = to_boat
				spd = float(_def["dash"])
				if dboat < length * 0.45 + 1.6:
					last_attack = "ram"
					rammed.emit(self)
					state = "flee"
					_state_t = 0.0
				elif _state_t > (14.0 if whale else 9.0):
					state = "stalk"
					_state_t = 0.0
		"dive":
			# Lặn sâu đi vòng rồi trồi lên: cá voi sát thủ lao vào xuồng, cá voi lớn trồi lên thở rồi vờn tiếp.
			want = Vector3(-to_boat.z, 0, to_boat.x) if dboat < 1e8 else _dir
			_depth = lerpf(_depth, -9.0, 1.0 - exp(-1.0 * delta))
			if _state_t > (5.0 if whale else 6.0):
				state = "stalk" if whale else "charge"
				_state_t = 0.0
				if whale:
					_spout_t = 1.2
		"flee":
			want = -to_boat if dboat < 1e8 else (p - home)
			spd = float(_def["dash"]) * (0.8 if hooked else 1.0)
			if _state_t > (6.0 if hooked else 4.0):
				state = "stalk" if boat != null else "roam"
				_state_t = 0.0
	if state != "dive":
		_depth = lerpf(_depth, float(_def["depth"]), 1.0 - exp(-0.8 * delta))
	want.y = 0.0
	var turn := 0.0
	if want.length() > 0.01:
		turn = _dir.signed_angle_to(want.normalized(), Vector3.UP)
		var rate := 2.2 if state == "charge" else (1.6 if state == "slap" else (0.8 if whale else 1.2))
		_dir = _dir.slerp(want.normalized(), 1.0 - exp(-rate * delta)).normalized()
	var np := p + _dir * spd * delta + drift
	# Không rời vùng săn quá xa khi không bị móc.
	if not hooked and Vector2(np.x - home.x, np.z - home.z).length() > radius * 1.6:
		_dir = (home - p).normalized()
	np.y = Waves.height(np.x, np.z) + _depth
	global_position = np
	if _dir.length() > 0.01:
		var b := Basis.looking_at(_dir, Vector3.UP, true)
		var bank := clampf(turn * (0.55 if kind == "ray" else 0.25), -0.4, 0.4)
		if whale:
			bank *= 0.3
		global_transform.basis = b * Basis(Vector3(0, 0, 1), -bank)
	_animate(delta, spd, turn, lift_to)
	if whale:
		_blow(delta)
	# Bọt tung khi quẫy mạnh sát mặt nước.
	_splash_t -= delta
	if _splash_t <= 0.0 and (hooked or state == "charge" or state == "flee") and _depth > -2.0:
		_splash_t = 0.45 if hooked else 0.9
		var tail := tail_tip()
		FX.burst(get_parent(), Vector3(tail.x, Waves.height(tail.x, tail.z), tail.z), Color(0.95, 0.98, 1.0, 0.8), 6,
			Vector3.UP, 30.0, 2.0, 5.0, 0.7, 0.45 if not whale else 0.9, 1.5, Vector3(0, -9, 0))
	_update_wake(delta, spd)
	# Nhãn tên + máu khi đang săn ở gần.
	_label.visible = boat != null and dboat < 60.0
	if _label.visible:
		var n := int(round(hp / max_hp * 10.0))
		_label.text = "%s\n%s%s" % [tr(display_name), "█".repeat(n), "░".repeat(10 - n)]
		_label.modulate = Color(1.0, 0.55, 0.4) if hooked else Color(1.0, 0.92, 0.75)
		_label.global_position = np + Vector3(0, absf(_depth) + length * float(_def["fin"]) + 1.6, 0)


## Nhịp đuôi theo tốc độ bơi (con to vẫy chậm), thân cong theo vòng lượn, giơ / đập đuôi.
func _animate(delta: float, spd: float, turn: float, lift_to: float) -> void:
	var hz := float(_def["hz"]) + spd / (length * 0.8)
	_phase = fposmod(_phase + TAU * hz * delta, TAU * 2.0)
	var k := clampf(spd / float(_def["speed"]), 0.45, 1.6)
	var a := float(_def["amp"]) * lerpf(0.7, 1.15, clampf(k - 0.45, 0.0, 1.0))
	_amp = lerpf(_amp, a, 1.0 - exp(-3.0 * delta))
	_bend = lerpf(_bend, 0.0 if bool(SeaBeast.DEFS.get(str(_def["mesh"]), {}).get("vertical", false)) else clampf(turn * 0.12, -0.14, 0.14), 1.0 - exp(-3.0 * delta))
	_lift = move_toward(_lift, lift_to, delta * (1.1 if lift_to > 0.0 else 4.5))
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("amp", _amp)
	_mat.set_shader_parameter("bend", _bend)
	_mat.set_shader_parameter("lift", _lift)


## Đuôi đập xuống mặt nước: cột nước lớn; xuồng ở trong tầm thì ăn một đòn.
func _slam() -> void:
	var t := tail_tip()
	t.y = Waves.height(t.x, t.z)
	FX.splash(get_parent(), t, 0.9)
	Sfx.play("splash", t, 8.0)
	if boat != null and is_instance_valid(boat) and Vector2(boat.global_position.x - t.x, boat.global_position.z - t.z).length() < 6.5:
		last_attack = "slap"
		rammed.emit(self)


## Cá voi trồi lưng lên thì phun vòi: cá nhà táng phun xiên về trước bên trái, lưng gù phun thẳng.
func _blow(delta: float) -> void:
	_spout_t -= delta
	if _spout_t > 0.0 or _depth < -2.2:
		return
	_spout_t = randf_range(7.0, 11.0)
	spout()


func spout() -> void:
	var b := global_transform.basis.orthonormalized()
	var at := global_position + b * Vector3(length * 0.03 if kind == "sperm" else 0.0, 0.0, length * (0.46 if kind == "sperm" else 0.34))
	at.y = Waves.height(at.x, at.z) + 0.3
	var dir := (b * Vector3(0.35, 1.0, 0.8)).normalized() if kind == "sperm" else Vector3.UP
	for i in 3:
		FX.burst(get_parent(), at, Color(0.93, 0.96, 1.0, 0.5 - i * 0.1), 16, dir, 7.0 + i * 8.0,
			5.0 + i * 1.5, 11.0 - i, 1.5, 0.7 + i * 0.35, 3.0, Vector3(0, -5.0, 0))
	Sfx.play("splash", at, -2.0)


## Vệt rẽ nước hình chữ V sau vây lưng khi vây nhô khỏi mặt nước.
func _update_wake(delta: float, spd: float) -> void:
	for e: Array in _trail:
		e[2] = float(e[2]) + delta
	while not _trail.is_empty() and float(_trail[0][2]) > 2.6:
		_trail.pop_front()
	_trail_t -= delta
	var top := _depth + length * float(_def["fin"])
	if _trail_t <= 0.0 and top > 0.05 and spd > 1.0:
		_trail_t = 0.12
		var z := length * (0.0 if not whale else 0.1)
		var at := global_position + _dir * z
		_trail.append([Vector3(at.x, 0.0, at.z), Vector3(-_dir.z, 0.0, _dir.x).normalized(), 0.0])
	var im := _wake.mesh as ImmediateMesh
	im.clear_surfaces()
	if _trail.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		var prev: Array = []
		for e2: Array in _trail:
			var age := float(e2[2])
			var c: Vector3 = e2[0]
			var side: Vector3 = e2[1]
			# Bọt đứt đoạn: độ đậm lồi lõm theo chỗ, không thành vạch liền như kẻ thước.
			var broken := 0.25 + 0.75 * absf(sin(c.x * 2.3 + c.z * 3.1 + sx))
			var a := clampf(age * 4.0, 0.0, 1.0) * (1.0 - age / 2.6) * 0.30 * broken
			var row: Array = []
			for w: Array in [[0.06 + age * 0.85, 0.0], [0.14 + age * 0.95, a], [0.26 + age * 1.1, 0.0]]:
				var q := c + side * sx * float(w[0]) * (1.0 + length * 0.04)
				q.y = Waves.height(q.x, q.z) + 0.05
				row.append([q, Color(0.95, 0.98, 1.0, float(w[1]))])
			if not prev.is_empty():
				for k in 2:
					for v: Array in [prev[k], prev[k + 1], row[k + 1], prev[k], row[k + 1], row[k]]:
						im.surface_set_color(v[1])
						im.surface_add_vertex(v[0])
			prev = row
	im.surface_end()
