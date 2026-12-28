extends Node
## Thời tiết: trời quang, nhiều mây, mưa, giông bão, sương mù. Chuyển dần giữa các đợt.
## Tạo bởi world.gd: setup(world, env, sun). Chu kỳ ngày đêm (daynight.gd) gọi shade() để áp lên ánh sáng nền;
## sóng / mặt biển đọc Waves.amp_scale, Waves.rain, Waves.storm.
## Thử: biến môi trường GM_WEATHER=<clear|cloudy|rain|storm|fog> đặt ngay trạng thái và giữ nguyên.

const SPELL_MIN := 150.0            # một đợt thời tiết kéo dài 2,5–5 phút thật
const SPELL_MAX := 300.0
const BLEND_TIME := 45.0            # thời gian chuyển hẳn sang trạng thái mới

const LABELS := {"clear": "Trời quang", "cloudy": "Nhiều mây", "rain": "Mưa", "storm": "Giông bão", "fog": "Sương mù"}
## Mỗi trạng thái: mây, mưa, bão, sương, hệ số sóng, gió.
const PROFILE := {
	"clear": {"cloud": 0.0, "rain": 0.0, "storm": 0.0, "fog": 0.0, "wave": 1.0, "wind": 0.2},
	"cloudy": {"cloud": 0.65, "rain": 0.0, "storm": 0.0, "fog": 0.05, "wave": 1.2, "wind": 0.45},
	"rain": {"cloud": 0.85, "rain": 0.7, "storm": 0.0, "fog": 0.2, "wave": 1.4, "wind": 0.6},
	"storm": {"cloud": 1.0, "rain": 1.0, "storm": 1.0, "fog": 0.35, "wave": 2.6, "wind": 1.0},
	"fog": {"cloud": 0.35, "rain": 0.0, "storm": 0.0, "fog": 1.0, "wave": 0.85, "wind": 0.1},
}

var world: Node
var env: Environment
var sun: DirectionalLight3D
var state := "clear"
var cur: Dictionary = (PROFILE["clear"] as Dictionary).duplicate()
var forced := false

var _spell := 200.0
var _next := ""                   # trời kế tiếp đã chốt trước (người trong quán đoán được)
var _rain: GPUParticles3D
var _rain_mat: ParticleProcessMaterial
var _rain_snd: AudioStreamPlayer
var _wind_snd: AudioStreamPlayer
var _flash: DirectionalLight3D
var _bolt: MeshInstance3D
var _flash_t := 0.0
var _next_strike := 8.0
var _thunders: Array = []           # [thời điểm còn lại, âm lượng]
var _rng := RandomNumberGenerator.new()


func setup(w: Node, e: Environment, s: DirectionalLight3D) -> void:
	world = w
	env = e
	sun = s
	_rng.randomize()
	var saved: Variant = Game.get("weather")
	if saved is Dictionary and PROFILE.has(str((saved as Dictionary).get("state", ""))):
		state = str(saved["state"])
		_spell = float((saved as Dictionary).get("t", 200.0))
		cur = (PROFILE[state] as Dictionary).duplicate()
	var f := OS.get_environment("GM_WEATHER")
	if PROFILE.has(f):
		forced = true
		state = f
		cur = (PROFILE[state] as Dictionary).duplicate()
	_build_rain()
	_build_audio()
	_build_lightning()
	_push()


func label() -> String:
	return tr(str(LABELS.get(state, "")))


## Đặt ngay một trạng thái (bỏ qua chuyển dần nếu instant).
func set_state(s: String, instant := false) -> void:
	if not PROFILE.has(s):
		return
	state = s
	_next = ""
	_spell = _rng.randf_range(SPELL_MIN, SPELL_MAX)
	if instant:
		cur = (PROFILE[s] as Dictionary).duplicate()
	_save()


func _save() -> void:
	if "weather" in Game:
		Game.set("weather", {"state": state, "t": _spell})


## Trời sắp tới: [trạng thái, còn bao nhiêu giây]. Rỗng khi thời tiết đang bị ép.
func forecast() -> Array:
	if forced:
		return []
	if _next == "" or _next == state:
		_next = _pick_next()
	return [_next, _spell]


func _pick_next() -> String:
	var hour := float(Game.get("day_time")) if "day_time" in Game else 12.0
	if hour > 4.5 and hour < 8.0 and _rng.randf() < 0.5:
		return "fog"
	var r := _rng.randf()
	var s := "clear"
	if r < 0.40:
		s = "clear"
	elif r < 0.70:
		s = "cloudy"
	elif r < 0.92:
		s = "rain"
	else:
		s = "storm"
	# Bão chỉ đến sau mưa hoặc mây (không đổi phắt từ trời quang).
	if s == "storm" and state == "clear":
		s = "cloudy"
	if s == state:
		s = "cloudy" if state != "cloudy" else "clear"
	return s


# ---------- Dựng ----------

func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	var low := Settings.quality == 0
	_rain.amount = 900 if low else 3200
	_rain.lifetime = 1.1
	_rain.preprocess = 1.1
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 50, 80))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_mat = ParticleProcessMaterial.new()
	_rain_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_mat.emission_box_extents = Vector3(32, 1, 32)
	_rain_mat.direction = Vector3(0, -1, 0)
	_rain_mat.spread = 3.0
	_rain_mat.initial_velocity_min = 20.0
	_rain_mat.initial_velocity_max = 26.0
	_rain_mat.gravity = Vector3(0, -6, 0)
	_rain_mat.particle_flag_align_y = true
	_rain.process_material = _rain_mat
	var q := QuadMesh.new()
	q.size = Vector2(0.016, 1.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.79, 0.88, 0.30)
	# Vệt mưa mảnh, hai đầu tan dần chứ không phải que đặc.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	var streak := GradientTexture2D.new()
	streak.gradient = fade
	streak.width = 4
	streak.height = 64
	streak.fill_to = Vector2(0.0, 1.0)
	m.albedo_texture = streak
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Hạt sát camera mờ đi, khỏi thành vệt trắng to vắt ngang màn hình.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 9.0
	q.material = m
	_rain.draw_pass_1 = q
	_rain.emitting = false
	world.add_child(_rain)


func _loop_player(path: String, bus_db: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path):
		return null
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamWAV:
		var wv := st as AudioStreamWAV
		wv.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wv.loop_begin = 0
		wv.loop_end = int(wv.get_length() * wv.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = -60.0
	if AudioServer.get_bus_index("SFX") >= 0:
		p.bus = "SFX"
	add_child(p)
	p.set_meta("max_db", bus_db)
	return p


func _build_audio() -> void:
	_rain_snd = _loop_player("res://audio/rain.ogg", -6.0)
	_wind_snd = _loop_player("res://audio/wind.wav", -9.0)


func _build_lightning() -> void:
	_flash = DirectionalLight3D.new()
	_flash.rotation_degrees = Vector3(-75, 20, 0)
	_flash.light_color = Color(0.82, 0.88, 1.0)
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	_flash.visible = false
	world.add_child(_flash)
	_bolt = MeshInstance3D.new()
	_bolt.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.92, 0.95, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.85, 0.9, 1.0)
	m.emission_energy_multiplier = 6.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true             # sét phải xuyên qua màn mưa / sương
	_bolt.material_override = m
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	world.add_child(_bolt)


# ---------- Vòng lặp ----------

## Vào game: bật chớp, vệt sét và mưa vài khung ở mức không thấy được để card hình dịch sẵn (FX.warm_up).
var _warming := false

func warm(on: bool) -> void:
	_warming = on
	_flash.visible = on
	_flash.light_energy = 0.0005 if on else 0.0
	_bolt.visible = on
	if on:
		strike(400.0)
		_bolt.scale = Vector3.ONE * 0.0005
		_flash_t = 0.0
		_thunders.clear()
		_rain.visible = true
		_rain.emitting = true
		_rain.amount_ratio = 0.01
	else:
		_bolt.scale = Vector3.ONE


func _process(delta: float) -> void:
	if _warming:
		return
	if not forced:
		_spell -= delta
		if _spell <= 0.0:
			set_state(str(forecast()[0]))
		elif Engine.get_process_frames() % 300 == 0:
			_save()
	var target: Dictionary = PROFILE[state]
	var rate := delta / BLEND_TIME
	for k: String in cur.keys():
		var span := 1.5 if k == "wave" else 1.0
		cur[k] = move_toward(float(cur[k]), float(target[k]), rate * span)
	_push()
	_update_rain(delta)
	_update_audio()
	_update_lightning(delta)


## Đưa giá trị sang Waves (dùng chung cho mặt biển và độ nổi của tàu).
func _push() -> void:
	Waves.set("amp_scale", float(cur["wave"]))
	Waves.set("rain", float(cur["rain"]))
	Waves.set("storm", float(cur["storm"]))
	Waves.set("wind", float(cur["wind"]))


func _camera() -> Camera3D:
	return world.get_viewport().get_camera_3d() if world != null else null


func _underwater() -> bool:
	return float(world.get("_water_k")) > 0.5


func _update_rain(_delta: float) -> void:
	var r := float(cur["rain"])
	var cam := _camera()
	# Dưới boong không có mưa.
	var ch: Node = world.get("character")
	var hs: Halls = world.get("halls")
	var indoors: bool = ch != null and bool(ch.get("active")) and str(ch.get("level")) == "hold" or hs != null and hs.sheltered()
	var on := r > 0.03 and cam != null and not _underwater() and not indoors
	_rain.visible = on
	_rain.emitting = on
	if not on:
		return
	_rain.amount_ratio = clampf(r, 0.05, 1.0)
	var p := cam.global_position
	_rain.global_position = p + Vector3(0, 14, 0)
	var wind := float(cur["wind"])
	_rain_mat.direction = Vector3(0.35 * wind, -1, 0.15 * wind).normalized()


func _update_audio() -> void:
	var under := _underwater()
	for pair: Array in [[_rain_snd, float(cur["rain"])], [_wind_snd, clampf((float(cur["wind"]) - 0.3) / 0.7, 0.0, 1.0)]]:
		var pl: AudioStreamPlayer = pair[0]
		if pl == null:
			continue
		var lvl: float = pair[1]
		pl.bus = Sfx.BUS_OUT         # trong khoang, trong nhà, dưới nước thì ục đi (ambience.gd chỉnh bộ lọc)
		if under:
			lvl *= 0.25
		elif Sfx._muffle > 0.2:
			lvl *= 0.4
		if lvl < 0.02:
			if pl.playing:
				pl.stop()
			continue
		if not pl.playing:
			pl.play()
		pl.volume_db = float(pl.get_meta("max_db")) + linear_to_db(lvl)


func _sky_flash(v: float) -> void:
	var at := world.get("atmos") as Atmos
	if at != null and at.env != null:
		at.env.background_energy_multiplier = v


func _update_lightning(delta: float) -> void:
	var st := float(cur["storm"])
	# Tiếng sấm đến trễ theo khoảng cách.
	var keep: Array = []
	for th: Array in _thunders:
		th[0] = float(th[0]) - delta
		if float(th[0]) <= 0.0:
			Sfx.play("thunder", null, float(th[1]))
		else:
			keep.append(th)
	_thunders = keep
	if _flash_t > 0.0:
		_flash_t -= delta
		var k := clampf(_flash_t / 0.35, 0.0, 1.0)
		# Chớp hai lần như sét thật.
		var flick := 1.0 if (_flash_t > 0.25 or (_flash_t < 0.18 and _flash_t > 0.08)) else 0.25
		_flash.light_energy = 2.6 * k * flick
		_flash.visible = true
		# Cả bầu trời loé lên (nhân luôn vào ánh sáng nền lấy từ trời).
		_sky_flash(1.0 + 1.3 * k * flick)
		_bolt.visible = _flash_t > 0.12
		if _flash_t <= 0.0:
			_flash.visible = false
			_sky_flash(1.0)
			_bolt.visible = false
	if st < 0.5:
		return
	_next_strike -= delta
	if _next_strike <= 0.0:
		_next_strike = _rng.randf_range(6.0, 16.0) / maxf(st, 0.5)
		strike()


## Một tia sét ở khoảng cách ngẫu nhiên quanh camera: chớp sáng, vệt sét trên trời, sấm trễ theo khoảng cách.
func strike(dist := -1.0) -> void:
	var cam := _camera()
	if cam == null:
		return
	if dist < 0.0:
		dist = _rng.randf_range(250.0, 2200.0)
	# Phần lớn tia sét rơi trong tầm nhìn phía trước camera.
	var fwd := -cam.global_basis.z
	var a := atan2(fwd.z, fwd.x) + (_rng.randf_range(-0.9, 0.9) if _rng.randf() < 0.75 else _rng.randf() * TAU)
	var base := cam.global_position + Vector3(cos(a), 0, sin(a)) * dist
	base.y = 0.0
	var im := _bolt.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := base + Vector3(0, 380, 0)
	var p := top
	var right := (cam.global_basis.x).normalized()
	var wdt := 1.6 + dist * 0.0018
	while p.y > base.y:
		var nxt := p + Vector3(_rng.randf_range(-18, 18), -_rng.randf_range(22, 45), _rng.randf_range(-18, 18))
		nxt.y = maxf(nxt.y, base.y)
		for v: Vector3 in [p - right * wdt, p + right * wdt, nxt + right * wdt, p - right * wdt, nxt + right * wdt, nxt - right * wdt]:
			im.surface_add_vertex(v)
		p = nxt
	im.surface_end()
	_flash_t = 0.35
	var vol := clampf(4.0 - dist / 160.0, -18.0, 3.0)
	_thunders.append([dist / 340.0, vol])


# ---------- Áp lên ánh sáng (daynight.gd gọi mỗi khung hình) ----------

## Phần thời tiết ảnh hưởng tới giờ giấc: sun (còn bao nhiêu phần nắng, để biết lúc nào thắp đèn), fog (thêm mật độ sương),
## vision (tầm nhìn của lính), stars (còn thấy sao). Màu trời, mây, nắng thì scripts/atmos.gd tự tính từ `cur`.
func shade() -> Dictionary:
	var cloud := float(cur["cloud"])
	var storm := float(cur["storm"])
	var fog := float(cur["fog"])
	var rain := float(cur["rain"])
	return {
		"sun": lerpf(1.0, 0.28, clampf(cloud * 0.45 + rain * 0.3 + storm * 0.35 + fog * 0.3, 0.0, 1.0)),
		"fog": Atmos.fog_add(fog, rain, storm),
		"vision": lerpf(1.0, 0.5, fog) * lerpf(1.0, 0.82, rain),
		"stars": 1.0 - clampf(cloud * 1.3 + fog, 0.0, 1.0),
	}
