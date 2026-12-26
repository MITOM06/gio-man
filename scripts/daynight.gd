extends Node
## Chu kỳ ngày đêm: xoay mặt trời / mặt trăng, đổi màu trời, sương, ánh sáng nền, đèn thị trấn.
## Ghi giá trị nền vào world.sky_base (cảnh dưới nước pha từ đó) và world.vision_scale (đêm lính khó thấy hơn).
## Tạo bởi world.gd: setup(world, env, sun).

const DAY_SECONDS := 960.0          # một ngày trong game = 16 phút thật
const NIGHT_VISION := 0.55
## Cân nắng / ánh sáng nền cho tone mapping ACES: nắng mạnh hơn, nền (trời hắt xuống) yếu hơn để có bóng
## khối rõ thay vì ánh sáng đều bẹt. Chỉ áp lên đèn thật; bầu trời và mặt biển vẫn đọc mốc gốc trong KEYS.
const SUN_GAIN := 1.6
const AMB_GAIN := 0.75

## Mốc màu theo giờ: [giờ, trời đỉnh, chân trời, nắng (năng lượng), màu nắng, ánh sáng nền, sương, độ sáng bầu trời]
const KEYS := [
	[0.0, Color(0.015, 0.025, 0.07), Color(0.05, 0.08, 0.15), 0.0, Color(0.6, 0.7, 1.0), 0.44, Color(0.05, 0.08, 0.15), 0.35],
	[4.6, Color(0.03, 0.05, 0.13), Color(0.12, 0.12, 0.22), 0.0, Color(0.9, 0.6, 0.5), 0.45, Color(0.10, 0.11, 0.20), 0.40],
	[5.8, Color(0.13, 0.22, 0.44), Color(0.96, 0.60, 0.40), 0.35, Color(1.0, 0.60, 0.38), 0.52, Color(0.66, 0.54, 0.48), 0.75],
	[7.2, Color(0.18, 0.36, 0.66), Color(0.86, 0.76, 0.66), 0.95, Color(1.0, 0.86, 0.70), 0.78, Color(0.72, 0.74, 0.78), 0.95],
	[9.0, Color(0.16, 0.38, 0.72), Color(0.66, 0.80, 0.92), 1.25, Color(1.0, 0.96, 0.88), 0.90, Color(0.66, 0.80, 0.92), 1.0],
	[16.0, Color(0.16, 0.38, 0.72), Color(0.66, 0.80, 0.92), 1.25, Color(1.0, 0.96, 0.88), 0.90, Color(0.66, 0.80, 0.92), 1.0],
	[17.6, Color(0.20, 0.38, 0.68), Color(1.0, 0.80, 0.56), 0.95, Color(1.0, 0.74, 0.46), 0.75, Color(0.86, 0.76, 0.64), 0.95],
	[18.6, Color(0.14, 0.22, 0.44), Color(1.0, 0.54, 0.28), 0.45, Color(1.0, 0.50, 0.26), 0.55, Color(0.72, 0.50, 0.38), 0.75],
	[19.6, Color(0.05, 0.06, 0.16), Color(0.30, 0.18, 0.26), 0.0, Color(0.9, 0.5, 0.4), 0.38, Color(0.16, 0.12, 0.20), 0.45],
	[21.0, Color(0.015, 0.025, 0.07), Color(0.05, 0.08, 0.15), 0.0, Color(0.6, 0.7, 1.0), 0.44, Color(0.05, 0.08, 0.15), 0.35],
	[24.0, Color(0.015, 0.025, 0.07), Color(0.05, 0.08, 0.15), 0.0, Color(0.6, 0.7, 1.0), 0.44, Color(0.05, 0.08, 0.15), 0.35],
]

var world: Node
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ShaderMaterial
var _cloud_shift := Vector2.ZERO
var hour := 9.0
var night := 0.0                    # 0 = ban ngày, 1 = đêm hẳn
var _lamps: Array = []              # OmniLight3D thêm vào đèn đường thị trấn
var _fires: Array = []              # [OmniLight3D, năng lượng gốc] đèn / lửa có sẵn trên đảo
var _lamp_mat: StandardMaterial3D
var _clock_t := 0.0


func setup(w: Node, e: Environment, s: DirectionalLight3D) -> void:
	world = w
	env = e
	sun = s
	sky_mat = env.sky.sky_material as ShaderMaterial
	hour = fposmod(Game.day_time, 24.0)
	var forced := OS.get_environment("GM_HOUR")
	if forced != "":
		hour = float(forced)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 1.0)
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
		_fires.append([l, l.light_energy])
	if _lamp_mat == null:
		return
	for n2: Node in isl.get_children():
		if n2 is MeshInstance3D and (n2 as MeshInstance3D).material_override == _lamp_mat:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.74, 0.40)
			lamp.light_energy = 0.0
			lamp.omni_range = 10.0
			lamp.shadow_enabled = false
			lamp.position = Vector3(0, -0.2, 0)
			lamp.visible = false
			n2.add_child(lamp)
			_lamps.append(lamp)


static func _sample(h: float) -> Array:
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			var k := smoothstep(float(a[0]), float(b[0]), h)
			var out: Array = [h]
			for j in range(1, a.size()):
				if a[j] is Color:
					out.append((a[j] as Color).lerp(b[j], k))
				else:
					out.append(lerpf(float(a[j]), float(b[j]), k))
			return out
	return KEYS[0]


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


func _apply(_delta: float) -> void:
	var c := _sample(hour)
	var top: Color = c[1]
	var hor: Color = c[2]
	var sun_e: float = c[3]
	var sun_c: Color = c[4]
	var amb: float = c[5]
	var fog: Color = c[6]
	var sky_e: float = c[7]
	var fog_d := 0.0
	var vision := 1.0
	var stars := 1.0
	# Thời tiết (scripts/weather.gd) làm tối trời, dày sương, giảm tầm nhìn.
	var wx: Variant = world.get("weather")
	if wx != null and (wx as Node).has_method("shade"):
		var o: Array = wx.call("shade", top, hor, sun_e, amb, fog, 0.0, sky_e)
		top = o[0]
		hor = o[1]
		sun_e = o[2]
		amb = o[3]
		fog = o[4]
		fog_d = o[5]
		sky_e = o[6]
		vision = o[7]
		stars = o[8]

	# Mặt trời mọc 6h ở phía đông, lặn 18h ở phía tây; đỉnh cao 68°.
	var day_k := (hour - 6.0) / 12.0
	var elev := sin(day_k * PI) * 68.0
	var az := 120.0 - day_k * 150.0
	sun.rotation_degrees = Vector3(-maxf(elev, -10.0), az, 0.0)
	sun.visible = elev > -6.0
	# Mặt trăng đi ngược 12 tiếng.
	var mk := fposmod(hour - 18.0, 24.0) / 12.0
	var melev := sin(clampf(mk, 0.0, 1.0) * PI) * 55.0
	moon.rotation_degrees = Vector3(-maxf(melev, 8.0), 120.0 - mk * 150.0, 0.0)
	var raw_sun: float = (_sample(hour)[3] as float)
	night = clampf(1.0 - raw_sun / 0.45, 0.0, 1.0) if raw_sun < 0.45 else 0.0
	moon.light_energy = 0.52 * night
	moon.visible = night > 0.02
	sun.shadow_enabled = Settings.quality >= 1 and (not moon.visible or sun_e > 0.2)
	moon.shadow_enabled = Settings.quality >= 1

	if sky_mat != null:
		var cloud := 0.0
		var storm := 0.0
		var wind := 0.2
		if wx != null:
			var cur: Dictionary = (wx as Node).get("cur")
			cloud = float(cur.get("cloud", 0.0))
			storm = float(cur.get("storm", 0.0))
			wind = float(cur.get("wind", 0.2))
		_cloud_shift += Vector2(0.0011, 0.0005) * (0.5 + wind * 2.0) * _delta
		var by_moon := moon.visible and sun_e < 0.05
		sky_mat.set_shader_parameter("top_color", top)
		sky_mat.set_shader_parameter("horizon_color", hor)
		# Nửa dưới bầu trời (biển phản chiếu khi sóng nghiêng, ánh dội từ mặt biển lên) gần màu chân trời,
		# không tối đen, kẻo mặt biển xa lốm đốm vệt sẫm.
		sky_mat.set_shader_parameter("ground_color", hor.lerp(top, 0.3) * 0.8)
		sky_mat.set_shader_parameter("energy", sky_e)
		sky_mat.set_shader_parameter("sun_dir", (moon if by_moon else sun).global_transform.basis.z)
		sky_mat.set_shader_parameter("sun_color", moon.light_color if by_moon else sun_c)
		sky_mat.set_shader_parameter("sun_power", (0.16 * night if by_moon else clampf(sun_e / 1.1, 0.0, 1.0)) * (1.0 - cloud * 0.8))
		sky_mat.set_shader_parameter("cloud_cover", lerpf(0.34, 0.96, cloud))
		sky_mat.set_shader_parameter("storm", storm)
		sky_mat.set_shader_parameter("cloud_shift", _cloud_shift)
		sky_mat.set_shader_parameter("star_alpha", night * 0.95 * stars)

	var base: Dictionary = world.get("sky_base")
	base["sun"] = sun_e * SUN_GAIN
	base["sun_color"] = sun_c
	# Giông đêm vẫn phải nhìn được boong: chân trời còn chút sáng lọt qua mây.
	var murk := 0.0
	if wx != null:
		murk = night * float((wx as Node).get("cur").get("storm", 0.0))
	moon.light_energy += 0.75 * murk
	sky_e *= 1.0 + 1.3 * murk
	if sky_mat != null:
		sky_mat.set_shader_parameter("energy", sky_e)
	base["ambient"] = maxf(amb * AMB_GAIN, 0.9 * murk)
	base["fog_color"] = fog
	base["fog_density"] = lerpf(0.00028, 0.00045, night) + fog_d
	world.set("vision_scale", lerpf(1.0, NIGHT_VISION, night) * vision)

	# Mặt biển phản chiếu bầu trời (màu, mây, quầng nắng) và nhận ánh sáng nền theo giờ.
	var oc: Variant = world.get("ocean")
	if oc != null:
		for m: Variant in [oc.get("mat"), oc.get("far_mat")]:
			if m is ShaderMaterial:
				var om := m as ShaderMaterial
				om.set_shader_parameter("sky_top", top)
				om.set_shader_parameter("sky_hor", hor)
				om.set_shader_parameter("sky_energy", sky_e)
				om.set_shader_parameter("amb_energy", amb * AMB_GAIN)
				# Đêm (không còn nắng): mặt biển lấy trăng làm nguồn sáng phản chiếu, thành vệt trăng.
				var lit_by_moon := moon.visible and sun_e < 0.05
				om.set_shader_parameter("sun_dir", (moon if lit_by_moon else sun).global_transform.basis.z)
				om.set_shader_parameter("sun_color", moon.light_color if lit_by_moon else sun_c)
				om.set_shader_parameter("sun_power", 0.45 * night if lit_by_moon else clampf(sun_e / 1.1, 0.0, 1.0))
				om.set_shader_parameter("night_amt", night)
				if sky_mat != null:
					om.set_shader_parameter("cloud_cover", sky_mat.get_shader_parameter("cloud_cover"))
					om.set_shader_parameter("cloud_shift", _cloud_shift)
					if om.get_shader_parameter("cloud_noise") == null:
						om.set_shader_parameter("cloud_noise", sky_mat.get_shader_parameter("cloud_noise"))

	# Đèn: đèn đường bật khi trời tối dần, lửa trại sáng hơn về đêm.
	var dusk := clampf(1.0 - sun_e / 0.8, 0.0, 1.0)   # trời bão / sương tối thì đèn cũng bật
	var lamps_on := dusk > 0.05
	for l: OmniLight3D in _lamps:
		l.visible = lamps_on
		l.light_energy = 1.8 * dusk
	if _lamp_mat != null:
		_lamp_mat.emission_energy_multiplier = lerpf(0.4, 3.2, dusk)
	# Đèn bão trên các tàu (ShipBuilder._build_lamps).
	for n: Node in get_tree().get_nodes_in_group("ship_lamp"):
		var sl := n as OmniLight3D
		sl.visible = lamps_on
		sl.light_energy = float(sl.get_meta("base")) * dusk
	for f: Array in _fires:
		if is_instance_valid(f[0]):
			(f[0] as OmniLight3D).light_energy = float(f[1]) * lerpf(1.0, 1.8, dusk)
	if Engine.get_process_frames() % 120 == 0:
		_fires = _fires.filter(func(f: Array) -> bool: return is_instance_valid(f[0]))

	var hud: Node = world.get("hud")
	if hud != null and hud.has_method("set_clock"):
		hud.call("set_clock", clock_text())
