extends Node
## Chu kỳ ngày đêm: xoay mặt trời / mặt trăng, đổi màu trời, sương, ánh sáng nền, đèn thị trấn.
## Ghi giá trị nền vào world.sky_base (cảnh dưới nước pha từ đó) và world.vision_scale (đêm lính khó thấy hơn).
## Màu trời, nắng, trăng, mây do scripts/atmos.gd tính theo góc mặt trời; ở đây lo giờ giấc, vị trí, đèn đuốc.
## Tạo bởi world.gd: setup(world, env, sun).

const DAY_SECONDS := 960.0          # một ngày trong game = 16 phút thật
const NIGHT_VISION := 0.55
## Độ sáng ban ngày theo giờ (0 đêm .. 1,25 trưa): chỉ để tính lúc nào là đêm, lúc nào thắp đèn, lính nhìn xa tới đâu.
const DAYLIGHT := [[0.0, 0.0], [4.6, 0.0], [5.8, 0.35], [7.2, 0.95], [9.0, 1.25], [16.0, 1.25], [17.6, 0.95], [18.6, 0.45], [19.6, 0.0], [24.0, 0.0]]

var world: Node
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var atmos: Atmos
var hour := 9.0
var night := 0.0                    # 0 = ban ngày, 1 = đêm hẳn
var _lamps: Array = []              # OmniLight3D thêm vào đèn đường thị trấn
var _fires: Array = []              # [OmniLight3D, năng lượng gốc, số ghi lần trước] đèn / lửa có sẵn trên đảo
var _lamp_mat: StandardMaterial3D
var _clock_t := 0.0
var _live: Array = []               # các mục của _fires đang có chỗ khác ghi đè
var _lamp_t := 0.0
var _lamp_dusk := -1.0


func setup(w: Node, e: Environment, s: DirectionalLight3D) -> void:
	world = w
	env = e
	sun = s
	atmos = world.get("atmos")
	hour = fposmod(Game.day_time, 24.0)
	var forced := OS.get_environment("GM_HOUR")
	if forced != "":
		hour = float(forced)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.70, 0.80, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = Settings.quality >= 1
	moon.directional_shadow_max_distance = 220.0
	moon.visible = false
	world.add_child(moon)
	_collect_lights()
	_apply(0.0)


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	Game.day_time = hour
	_apply(0.0)


## Đèn có sẵn: lửa trại, đèn trên tàu… (OmniLight3D trong đảo). Đèn đường thị trấn chỉ có khối phát sáng
## nên gắn thêm một OmniLight3D ấm vào mỗi cái (chỉ bật khi tối).
func _collect_lights() -> void:
	for isl: Node in world.get("islands"):
		collect_isle(isl)


## Đèn của một đảo. Đảo lớn dựng nhà cửa muộn (scripts/big_isle.gd) gọi lại hàm này khi dựng xong.
func collect_isle(isl: Node) -> void:
	if _lamp_mat == null:
		_lamp_mat = Island._mats.get("lamp") as StandardMaterial3D
	for n: Node in isl.find_children("*", "OmniLight3D", true, false):
		var l := n as OmniLight3D
		_fires.append([l, l.light_energy, -1.0])
	# Đèn đường gộp chung một mesh với phố nên không có node riêng: tìm theo khối va chạm mang nhãn lamp (chân cột).
	for ob: Array in isl.get("obstacles"):
		if not str(ob[ob.size() - 1]).begins_with("lamp"):
			continue
		var at := Vector2(float(ob[1]), float(ob[2]))
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.66, 0.32)
		lamp.light_energy = 0.0
		lamp.omni_range = 13.0
		lamp.omni_attenuation = 1.3
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 90.0
		lamp.distance_fade_length = 40.0
		lamp.position = Vector3(at.x, float(isl.call("height_local", at.x, at.y)) + 2.7, at.y)
		lamp.visible = false
		isl.add_child(lamp)
		_lamps.append(lamp)


static func daylight(h: float) -> float:
	for i in DAYLIGHT.size() - 1:
		var a: Array = DAYLIGHT[i]
		var b: Array = DAYLIGHT[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), smoothstep(float(a[0]), float(b[0]), h))
	return 0.0


static func period_name(h: float) -> String:
	if h < 4.6 or h >= 21.0:
		return Loc.t("Đêm")
	if h < 7.0:
		return Loc.t("Bình minh")
	if h < 11.0:
		return Loc.t("Sáng")
	if h < 14.0:
		return Loc.t("Trưa")
	if h < 17.5:
		return Loc.t("Chiều")
	if h < 19.6:
		return Loc.t("Hoàng hôn")
	return Loc.t("Tối")


func clock_text() -> String:
	var hh := int(hour)
	var mm := int((hour - hh) * 60.0)
	var wx: Variant = world.get("weather") if world != null else null
	var wl := ""
	if wx != null and (wx as Node).has_method("label"):
		wl = "  ·  " + str(wx.call("label"))
	return "%02d:%02d  ·  %s%s" % [hh, mm, period_name(hour), wl]


func _process(delta: float) -> void:
	hour = fposmod(hour + delta * 24.0 / DAY_SECONDS, 24.0)
	Game.day_time = hour
	_apply(delta)


func _apply(delta: float) -> void:
	var raw_sun := daylight(hour)
	var sun_e := raw_sun
	var fog_d := 0.0
	var vision := 1.0
	var stars := 1.0
	var cur := {}
	# Thời tiết (scripts/weather.gd) làm tối trời, dày sương, giảm tầm nhìn.
	var wx: Variant = world.get("weather")
	if wx != null and (wx as Node).has_method("shade"):
		cur = (wx as Node).get("cur")
		var o: Dictionary = wx.call("shade")
		sun_e *= float(o["sun"])
		fog_d = o["fog"]
		vision = o["vision"]
		stars = o["stars"]

	# Đèn chiếu không hạ thấp hơn 1,5° (bóng dài vô tận); màu trời vẫn theo góc thật.
	var at_sun := Atmos.sun_angles(hour)
	var at_moon := Atmos.moon_angles(hour)
	sun.rotation_degrees = Vector3(-maxf(at_sun.x, 1.5), at_sun.y, 0.0)
	moon.rotation_degrees = Vector3(-maxf(at_moon.x, 8.0), at_moon.y, 0.0)
	night = clampf(1.0 - raw_sun / 0.45, 0.0, 1.0) if raw_sun < 0.45 else 0.0

	var cloud := float(cur.get("cloud", 0.0))
	var storm := float(cur.get("storm", 0.0))
	if atmos != null:
		atmos.sun_dir = Atmos.dir_from_elev(at_sun.x, at_sun.y)
		atmos.moon_dir = moon.global_transform.basis.z
		atmos.moon_k = smoothstep(0.25, 1.0, night)
		atmos.night = night
		atmos.cloud = cloud
		atmos.storm = storm
		atmos.rain = float(cur.get("rain", 0.0))
		atmos.fog = float(cur.get("fog", 0.0))
		atmos.wind = float(cur.get("wind", 0.2))
		atmos.star = night * stars
		atmos.dim = lerpf(1.0, 0.27, storm) * lerpf(1.0, 0.85, float(cur.get("rain", 0.0)))
		var cam := world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
		if cam != null:
			var cp := cam.global_position
			atmos.center = Vector2(cp.x, cp.z)
			var land := 1.0 if cp.y < 80.0 and world.has_method("terrain_height") and float(world.call("terrain_height", cp)) > 0.3 else 0.0
			atmos.over_land = land if delta <= 0.0 else move_toward(atmos.over_land, land, delta * 0.6)
		atmos.update(delta)
		sun.visible = atmos.sun_energy > 0.004
		sun.shadow_enabled = Settings.quality >= 1 and sun.visible
		moon.light_energy = atmos.moon_energy
		# Giông đêm vẫn phải nhìn được boong.
		moon.light_energy += 0.16 * night * storm
		moon.visible = moon.light_energy > 0.004 and not sun.visible
		moon.shadow_enabled = Settings.quality >= 1

	var base: Dictionary = world.get("sky_base")
	if atmos != null:
		base["sun"] = atmos.sun_energy
		base["sun_color"] = atmos.sun_light.linear_to_srgb()
		base["avg"] = atmos.sky_avg
		base["fog_color"] = atmos.fog_light.linear_to_srgb()
	base["fog_density"] = 0.00024 + fog_d
	base["fog_sky"] = Atmos.fog_sky(float(cur.get("fog", 0.0)), float(cur.get("rain", 0.0)), storm)
	base["aerial"] = Atmos.aerial(float(cur.get("fog", 0.0)), float(cur.get("rain", 0.0)), storm)
	world.set("vision_scale", lerpf(1.0, NIGHT_VISION, night) * vision)

	var oc: Variant = world.get("ocean")
	if oc != null and atmos != null and (oc as Node).has_method("light"):
		oc.call("light", atmos, moon if moon.visible else sun)

	# Đèn: đèn đường bật khi trời tối dần, lửa trại sáng hơn về đêm.
	var dusk := clampf(1.0 - sun_e / 0.8, 0.0, 1.0)   # trời bão / sương tối thì đèn cũng bật
	var lamps_on := dusk > 0.05
	# Vài trăm ngọn đèn trên cả bản đồ: chỉ ghi lại khi trời sáng tối thêm chừng nửa phần trăm, hoặc mỗi phần tư giây cho đèn vừa dựng.
	_lamp_t -= delta
	var redo := delta <= 0.0 or _lamp_t <= 0.0 or absf(dusk - _lamp_dusk) > 0.005
	if redo:
		_lamp_t = 0.25
		_lamp_dusk = dusk
		for l: OmniLight3D in _lamps:
			if l.visible != lamps_on:
				l.visible = lamps_on
			if lamps_on:
				l.light_energy = 2.4 * dusk
		if _lamp_mat != null:
			_lamp_mat.emission_energy_multiplier = lerpf(0.4, 3.2, dusk)
		# Kính đèn đường: ban ngày tắt, chỉ còn mảnh kính ngả vàng.
		var glass := Settlement.m_glass() as StandardMaterial3D
		if glass != null:
			glass.emission_energy_multiplier = lerpf(0.08, 4.0, dusk)
		# Cửa sổ nhà phố sáng đèn khi trời tối (AJ3).
		var panes: ShaderMaterial = Island._mats.get("hs_cua_so")
		if panes != null:
			panes.set_shader_parameter("lit", smoothstep(0.25, 0.9, dusk) * 1.6)
		# Đèn bão trên các tàu (ShipBuilder._build_lamps).
		for n: Node in get_tree().get_nodes_in_group("ship_lamp"):
			var sl := n as OmniLight3D
			sl.visible = lamps_on
			sl.light_energy = float(sl.get_meta("base")) * dusk
		var boost := lerpf(1.0, 1.8, dusk)
		_live.clear()
		for f: Array in _fires:
			if not is_instance_valid(f[0]):
				continue
			var l := f[0] as OmniLight3D
			var e := float(f[1]) * boost
			# Đèn có chỗ khác ghi đè mỗi khung (lửa trại bập bùng): ngọn đó thì ở đây cũng phải ghi mỗi khung như trước.
			if float(f[2]) >= 0.0 and not is_equal_approx(l.light_energy, float(f[2])):
				_live.append(f)
			if not is_equal_approx(l.light_energy, e):
				l.light_energy = e
			f[2] = l.light_energy
	else:
		for f: Array in _live:
			if is_instance_valid(f[0]):
				(f[0] as OmniLight3D).light_energy = f[2]
	if Engine.get_process_frames() % 120 == 0:
		_fires = _fires.filter(func(f: Array) -> bool: return is_instance_valid(f[0]))

	var hud: Node = world.get("hud")
	if redo and hud != null and hud.has_method("set_clock"):
		hud.call("set_clock", clock_text())
