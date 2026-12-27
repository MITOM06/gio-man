class_name Atmos
extends Node
## Bầu trời và ánh sáng ngoài trời: khí quyển, mây có khối, màu nắng / trăng / ánh trời theo góc mặt trời và thời tiết.
## daynight.gd đặt các biến trạng thái rồi gọi update(); màn hình menu dùng riêng một cái (không cần thế giới).
##
## Phần nặng chạy bằng compute trên GPU chính (shaders/atmos/*.glsl):
##   vòm trời 256x128 mỗi khung; ảnh mây nửa vòm 1536x1536 vẽ dần từng ô 192 px, chừng một giây xong một ảnh, trời trộn hai
##   ảnh gần nhất; ảnh ghép 256x256 + mip cho mặt biển phản chiếu. Chạy không cửa sổ (headless) thì bỏ qua hết.
##
## Mọi cường độ đã NHÂN SẴN độ phơi sáng (gain): mắt quen dần với hoàng hôn, đêm vẫn nhìn được, còn đèn đuốc trong game giữ số cũ.

const TILE := 192
const SNAP_S := 2.2         # vẽ xong một ảnh mây trong chừng này giây (gió trôi đã dời ảnh nên không thấy giật)
const S0 := 7.4                    # nắng ngoài khí quyển, đơn vị light_energy x PI
const SKY_K := 1.55                # trời sáng hơn mô hình (hơi ẩm biển, ánh hắt qua lại giữa mây và nước)
const WX_KM := 17.0                # một ô ảnh thời tiết phủ bao nhiêu km
const MOON_E := 0.38               # trăng rằm ở đỉnh đầu, đơn vị light_energy (đã phơi sáng)
## [góc mặt trời (độ), hệ số phơi sáng, ánh trời trung bình r, g, b khi nắng ngoài khí quyển = 1]
const TABLE := [
	[-18.0, 60.0, 0.0, 0.0, 0.0], [-9.0, 60.0, 0.0, 0.0, 0.0], [-6.0, 52.0, 0.00002, 0.00002, 0.00003], [-4.0, 34.0, 0.00019, 0.00012, 0.00020],
	[-2.0, 14.0, 0.00097, 0.00068, 0.00092], [0.0, 6.0, 0.00267, 0.00208, 0.00262], [2.0, 3.6, 0.00431, 0.00461, 0.00626],
	[4.0, 2.7, 0.00527, 0.00651, 0.00904], [7.0, 2.05, 0.0064, 0.00931, 0.01495], [10.0, 1.7, 0.00718, 0.0113, 0.01971],
	[15.0, 1.4, 0.00796, 0.01332, 0.02461], [20.0, 1.25, 0.00835, 0.01457, 0.028], [30.0, 1.1, 0.00901, 0.01646, 0.03331],
	[45.0, 1.0, 0.00965, 0.0181, 0.03767], [60.0, 0.97, 0.00995, 0.01899, 0.04017], [90.0, 0.95, 0.01017, 0.01966, 0.04212]]

static var _wx_img: Image          # bản CPU của ảnh thời tiết (mây che nắng ở chỗ người chơi)

# ---- Trạng thái đầu vào ----
var sun_dir := Vector3(0.3, 0.7, 0.4)
var moon_dir := Vector3(-0.3, 0.7, 0.4)
var moon_k := 0.0                  # 0 không trăng .. 1 trăng sáng nhất
var night := 0.0
var cloud := 0.0                   # như weather.cur: 0 quang .. 1 kín
var storm := 0.0
var fog := 0.0
var rain := 0.0
var wind := 0.2
var star := 0.0
var over_land := 0.0               # 1 = camera ở trên đất: ánh hắt ấm; 0 = giữa biển
var center := Vector2.ZERO         # chỗ người chơi (m): xem mây có đang che nắng không
var dim := 1.0                     # giảm sáng chung (giông)

# ---- Kết quả ----
var sun_light := Color.WHITE       # màu nắng đã chuẩn hoá (sáng nhất = 1)
var sun_energy := 2.0              # đã trừ phần mây che
var sun_open := 2.0                # nắng khi không bị đám mây nào che (mặt biển tự tính bóng mây)
var moon_energy := 0.0
var sky_avg := Color(0.1, 0.18, 0.3)   # ánh trời trung bình (tuyến tính)
var fog_light := Color(0.5, 0.6, 0.7)  # màu sương xa (tuyến tính)
var busy := false                  # đang áp mạn: cả trăm người trên hai boong, trời vẽ thưa lại nhường máy
var _beat := 0
var _tr_key := Vector2(1e9, 0.0)
var _tr_ground := Vector3.ONE
var _tr_cloud := Vector3.ONE
var fill := 1.0                    # nhân ánh nền khi trời tối dần
var shade_here := 0.0              # mây đang che nắng chỗ người chơi 0..1
var cover := 0.35
var wind_uv := Vector2.ZERO        # mây tích đã trôi bao nhiêu ô ảnh
var ready_gpu := false
var frozen := false                # ngừng vẽ trời trên GPU (chỉ để đo giá FPS)

var mat: ShaderMaterial
var sky: Sky
var env: Environment
var refl := Texture2DRD.new()      # ảnh trời nhỏ cho mặt biển

var _dome := Texture2DRD.new()
var _cl: Array = [Texture2DRD.new(), Texture2DRD.new(), Texture2DRD.new()]
var _noise3: Texture3D
var _wx: Texture2D
var _snap: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _ia := 0
var _ib := 1
var _iw := 2
var _tile := 0
var _tile_acc := 0.0
var _count := 0
var _px := 1536
var _full := 3                     # còn bao nhiêu lần phải vẽ trọn ảnh mây trong một khung (lúc mới vào / nhảy giờ)
var _haze := 1.6
var _haze_gpu := -1.0
var _ci_uv := Vector2.ZERO
var _refresh := 0
var _drawn := 0.0                  # thời tiết lúc vẽ ảnh gần nhất: nhảy xa quá thì vẽ lại trọn
var _shot := {}
var _rt := {}                      # RID phía GPU, chỉ đụng trong luồng dựng hình


static func dir_from_elev(elev: float, az: float) -> Vector3:
	var b := Basis.from_euler(Vector3(deg_to_rad(-elev), deg_to_rad(az), 0.0))
	return b.z


## Góc mặt trời theo giờ: x = góc nâng, y = phương vị (độ). Mọc 6h ở phía đông, lặn 18h ở phía tây, đỉnh cao 68°.
static func sun_angles(hour: float) -> Vector2:
	var k := (hour - 6.0) / 12.0
	return Vector2(sin(k * PI) * 68.0, 120.0 - k * 150.0)


## Mặt trăng đi ngược mặt trời 12 tiếng.
static func moon_angles(hour: float) -> Vector2:
	var k := fposmod(hour - 18.0, 24.0) / 12.0
	return Vector2(sin(clampf(k, 0.0, 1.0) * PI) * 55.0, 120.0 - k * 150.0)


## Cảnh riêng không có daynight.gd (menu, tools/troi_test): đặt giờ, tính ánh sáng, chỉnh luôn đèn và sương.
func pose(hour: float, delta: float, sun: DirectionalLight3D) -> void:
	var a := sun_angles(hour)
	var m := moon_angles(hour)
	sun_dir = dir_from_elev(a.x, a.y)
	moon_dir = dir_from_elev(maxf(m.x, 8.0), m.y)
	night = clampf((-a.x - 2.0) / 10.0, 0.0, 1.0)
	moon_k = night
	star = night
	dim = lerpf(1.0, 0.27, storm)
	update(delta)
	var by_moon := sun_energy < 0.004
	sun.rotation_degrees = Vector3(-maxf(m.x, 8.0), m.y, 0.0) if by_moon else Vector3(-maxf(a.x, 1.5), a.y, 0.0)
	sun.light_energy = moon_energy if by_moon else sun_energy
	sun.light_color = Color(0.7, 0.8, 1.0) if by_moon else sun_light.linear_to_srgb()
	env.fog_light_color = fog_light.linear_to_srgb()
	env.fog_density = 0.00024 + fog_add(fog, rain, storm)
	env.fog_aerial_perspective = aerial(fog, rain, storm)
	env.fog_sky_affect = fog_sky(fog, rain, storm)


## Bầu trời + môi trường dùng chung cho game và menu.
func build() -> Environment:
	_px = [768, 1152, 1536][clampi(Settings.quality, 0, 2)]
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/sky.gdshader")
	sky = Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Với nguồn SKY, ambient_light_energy KHÔNG có tác dụng lên phần lấy từ trời (Godot chỉ nhân nó vào ambient_light_color).
	# Giữ một phần màu cố định tính ở CPU: bản đồ ánh sáng của trời có trễ hay hỏng một lúc thì chỗ khuất nắng cũng không đen kịt.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 1.0
	env.fog_sky_affect = 0.0
	# Màu chất liệu trong game vẽ tay nên hơi tươi: hạ chung một chút cho trầm như ảnh chụp.
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.90
	env.adjustment_contrast = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.4
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 1.0          # 1,3 trở lên tốn thêm ở thị trấn và áp mạn
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.ssao_detail = 0.0
	env.ssao_light_affect = 0.15
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.7
	env.volumetric_fog_density = 0.003
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 220.0
	env.volumetric_fog_detail_spread = 3.0
	_wx = load("res://assets/atmos/troi.png")
	mat.set_shader_parameter("wx_tex", _wx)
	mat.set_shader_parameter("map_px", float(_px))
	if _wx_img == null:
		_wx_img = _wx.get_image()
		if _wx_img != null and _wx_img.is_compressed():
			_wx_img.decompress()
	if RenderingServer.get_rendering_device() != null:
		_noise3 = load("res://assets/atmos/may3d.png")
		RenderingServer.call_on_render_thread(_rt_init)
	return env


static func make_sun() -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	s.light_angular_distance = 0.5
	s.shadow_enabled = true
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	s.directional_shadow_split_1 = 0.06
	s.directional_shadow_split_2 = 0.16
	s.directional_shadow_split_3 = 0.42
	s.directional_shadow_blend_splits = true
	s.directional_shadow_fade_start = 0.75
	s.shadow_bias = 0.04
	s.shadow_normal_bias = 1.2
	s.directional_shadow_max_distance = 380.0
	return s


func _exit_tree() -> void:
	refl.texture_rd_rid = RID()
	_dome.texture_rd_rid = RID()
	for t: Texture2DRD in _cl:
		t.texture_rd_rid = RID()
	if ready_gpu:
		ready_gpu = false
		RenderingServer.call_on_render_thread(_rt_free)


# ---------- Mô hình khí quyển ở CPU ----------

## Nắng còn lại sau khi xuyên khí quyển (r, g, b), nắng ngoài khí quyển = 1. Cùng công thức với khi_quyen.glslinc.
static func sun_trans(elev: float, haze: float) -> Vector3:
	var mu := sin(deg_to_rad(elev))
	var r := 6360.05
	if mu < 0.0 and r * r * (mu * mu - 1.0) + 6360.0 * 6360.0 >= 0.0:
		return Vector3.ZERO
	var d := -r * mu + sqrt(maxf(0.0, r * r * (mu * mu - 1.0) + 6460.0 * 6460.0))
	var od := Vector3.ZERO
	var prev := 0.0
	for i in 18:
		var k := (i + 1) / 18.0
		var t1 := d * k * k
		var t := (prev + t1) * 0.5
		var h := sqrt(r * r + t * t + 2.0 * r * mu * t) - 6360.0
		var ray := exp(-h / 8.0)
		var mie := 0.0044356 * haze * exp(-h / 1.2)
		var oz := maxf(0.0, 1.0 - absf(h - 25.0) / 15.0)
		od += Vector3(0.005802 * ray + mie + 0.000650 * oz, 0.013558 * ray + mie + 0.001881 * oz, 0.0331 * ray + mie + 0.000085 * oz) * (t1 - prev)
		prev = t1
	return Vector3(exp(-od.x), exp(-od.y), exp(-od.z))


## Sương xa lấy màu trời ở hướng nhìn (1) hay một màu chung (0). Trời quang: màu trời, đường chân trời liền mạch. Sương mù
## thì phải là màu chung, nếu không trời sau màn sương vẫn trong veo.
static func aerial(fog_k: float, rain_k: float, storm_k: float) -> float:
	return lerpf(1.0, 0.05, clampf(fog_k * 1.1 + rain_k * 0.35 + storm_k * 0.25, 0.0, 1.0))


static func _row(elev: float) -> Array:
	var e := clampf(elev, -18.0, 90.0)
	for i in TABLE.size() - 1:
		var a: Array = TABLE[i]
		var b: Array = TABLE[i + 1]
		if e <= float(b[0]):
			var k := inverse_lerp(float(a[0]), float(b[0]), e)
			var out: Array = [e]
			for j in range(1, 5):
				out.append(lerpf(float(a[j]), float(b[j]), k))
			return out
	return TABLE[TABLE.size() - 1]


## Mật độ sương thêm vào theo thời tiết. Giông thì gió xé tan sương: xa mờ vì mưa, còn con sóng và mạn tàu gần phải sắc.
static func fog_add(fog_k: float, rain_k: float, storm_k: float) -> float:
	return fog_k * 0.011 * (1.0 - storm_k * 0.75) + rain_k * 0.0012 + storm_k * 0.0002


## Sương phủ lên bầu trời bao nhiêu (0..1).
static func fog_sky(fog_k: float, rain_k: float, storm_k: float) -> float:
	return clampf((fog_k * 1.2 + rain_k * 0.25) * (1.0 - storm_k * 0.75), 0.0, 1.0)


## Mây tích che bao nhiêu phần nắng tại một điểm trên mặt đất (0..1); cùng công thức coverage() trong may.glsl.
func cloud_shade(at: Vector2) -> float:
	if _wx_img == null or cover <= 0.01:
		return 0.0
	var h := 1.6
	var off := Vector2(sun_dir.x, sun_dir.z) / maxf(sun_dir.y, 0.12) * h
	var uv := (at * 0.001 + off) / WX_KM + wind_uv
	var n := _wx_at(uv).r * 0.80 + _wx_at(uv * 2.7 + Vector2(0.31, 0.17)).g * 0.20
	return smoothstep(1.0 - cover + 0.04, 1.0 - cover + 0.22, n)


static func _wx_at(uv: Vector2) -> Color:
	var s := _wx_img.get_size()
	return _wx_img.get_pixel(posmod(int(uv.x * s.x), s.x), posmod(int(uv.y * s.y), s.y))


## Tính lại mọi thứ theo trạng thái hiện tại. delta = 0: nhảy giờ / đổi thời tiết tức thì, vẽ lại trọn trời ngay.
func update(delta: float) -> void:
	var elev := rad_to_deg(asin(clampf(sun_dir.y, -1.0, 1.0)))
	var row := _row(elev)
	var over := smoothstep(0.35, 1.0, cloud)       # trời kín mây
	_haze = lerpf(1.5, 3.2, clampf(fog * 0.8 + rain * 0.3 + cloud * 0.15, 0.0, 1.0))
	# Trời kín mây thì mắt mở thêm một phần, giông thì không (phải thấy tối sầm).
	var gain: float = float(row[1]) * lerpf(1.0, 1.75, over) * dim
	# Mặt trời nhích rất chậm: chỉ tính lại khi góc hoặc độ đục đổi thấy được (36 bước tích phân bằng GDScript mỗi khung là phí).
	if absf(elev - _tr_key.x) > 0.04 or absf(_haze - _tr_key.y) > 0.01:
		_tr_key = Vector2(elev, _haze)
		_tr_ground = sun_trans(elev, _haze)
		_tr_cloud = sun_trans(elev + 1.3, _haze * 0.55)
	var tr := _tr_ground
	var open := Vector3(tr.x, tr.y, tr.z) * (S0 / PI) * gain
	var top := maxf(open.x, maxf(open.y, open.z))
	sun_light = Color(open.x / top, open.y / top, open.z / top) if top > 1e-5 else Color(1, 0.5, 0.3)
	cover = lerpf(0.27, 0.98, clampf(cloud, 0.0, 1.0)) + 0.30 * storm
	var drift := Vector2(1.0, 0.42) * (0.004 + wind * 0.012) / WX_KM * delta   # km mỗi giây, nhanh hơn thật một chút cho dễ thấy
	wind_uv += drift
	_ci_uv += Vector2(0.00003, 0.00001) * delta
	var sh := cloud_shade(center)
	shade_here = sh if delta <= 0.0 else move_toward(shade_here, sh, delta * 0.35)
	var veil := lerpf(1.0, 0.05, over) * lerpf(1.0, 0.35, fog)      # nắng xuyên lớp mây kín / sương
	sun_open = top * veil * smoothstep(-1.5, 0.8, elev)
	sun_energy = sun_open * lerpf(1.0, 0.30, shade_here * (1.0 - over))
	var melev := rad_to_deg(asin(clampf(moon_dir.y, -1.0, 1.0)))
	moon_energy = MOON_E * moon_k * smoothstep(-2.0, 14.0, melev) * lerpf(1.0, 0.30, over) * lerpf(1.0, 0.5, fog)

	var sky_i := S0 * gain * SKY_K
	var a := Vector3(row[2], row[3], row[4]) * sky_i
	# Mây kín: ánh trời thành xám sáng, lấy từ nắng xuyên mây.
	var e_sun := (open.x * 0.3 + open.y * 0.59 + open.z * 0.11) * maxf(sin(deg_to_rad(maxf(elev, 0.0))), 0.0)
	var grey := (e_sun * 0.16 + (a.x + a.y + a.z) / 3.0) * lerpf(1.0, 0.75, storm)
	a = a.lerp(Vector3(grey * 0.96, grey, grey * 1.05), over * 0.9)
	var nb := Vector3(0.0055, 0.0088, 0.0165) * night * lerpf(1.0, 0.8, over)
	var nm := Vector3(0.020, 0.031, 0.050) * moon_energy / MOON_E
	a += nb * 1.4 + nm
	sky_avg = Color(a.x, a.y, a.z)
	# Màu sương: ánh trời cộng nắng tán xạ; trời đục thì sương trắng xám chứ không xanh.
	var fx := a * 1.15 + open * (veil * 0.10)
	var fl := (fx.x + fx.y + fx.z) / 3.0
	fx = fx.lerp(Vector3(fl * 0.97, fl, fl * 1.03), clampf(fog + rain * 0.6 + storm * 0.6, 0.0, 0.9))
	fx = fx.lerp(fx * Vector3(0.60, 0.68, 0.74), storm)            # màn mưa giông: xám xanh, tối hơn trời
	fog_light = Color(fx.x, fx.y, fx.z)

	# Mắt quen tối: hoàng hôn và đêm chỗ khuất nắng / khuất trăng vẫn lờ mờ thấy.
	fill = 1.0 + 0.9 * night + 0.7 * (1.0 - night) * (1.0 - smoothstep(4.0, 22.0, elev))
	if env != null:
		env.ambient_light_color = _to_srgb(a * fill)
		env.ambient_light_energy = 1.0
	var gsun := Vector3(open.x, open.y, open.z) * veil * lerpf(1.0, 0.4, shade_here * (1.0 - over)) * maxf(sin(deg_to_rad(maxf(elev, 0.0))), 0.0)
	var land := (gsun + a) * Vector3(0.30, 0.255, 0.17)
	var water := gsun * Vector3(0.012, 0.026, 0.034) + a * Vector3(0.16, 0.20, 0.22)
	var gr := water.lerp(land, over_land)
	mat.set_shader_parameter("ground", gr)
	mat.set_shader_parameter("sun_dir", sun_dir)
	var disc := Vector3(tr.x, tr.y, tr.z) * minf(26.0 * sqrt(gain), 60.0) * (1.0 - over) * (1.0 - fog * 0.85)
	mat.set_shader_parameter("sun_disc", disc)
	mat.set_shader_parameter("moon_dir", moon_dir)
	mat.set_shader_parameter("moon_disc", Vector3(1.0, 0.95, 0.86) * 1.5 * clampf(moon_k * 1.5, 0.0, 1.0) * smoothstep(-1.0, 2.0, melev))
	mat.set_shader_parameter("star_alpha", star)
	mat.set_shader_parameter("amb_gain", fill)
	mat.set_shader_parameter("murk", Vector4(a.x, a.y, a.z, clampf(storm * 0.9, 0.0, 0.9)))

	if not ready_gpu or frozen:
		return
	var by_moon := sun_open < 0.02 and moon_energy > 0.0
	var ld := moon_dir if by_moon else sun_dir
	# Ở cao độ mây nắng còn chiếu tới khi dưới đất đã tắt: nâng góc nhìn mặt trời thêm chừng 1,3 độ.
	var ct := _tr_cloud * (S0 / PI) * gain
	var lc := Vector3(0.62, 0.74, 0.95) * moon_energy * 0.8 if by_moon else ct
	var frame := {"sun": sun_dir, "moon": moon_dir, "sky_i": sky_i, "moon_i": moon_energy * PI * 0.9, "night": nb, "haze": _haze, "jobs": []}
	var light := {"ld": ld if ld.y > 0.02 else Vector3(ld.x, 0.02, ld.z).normalized(), "lc": lc,
		"at": a * lerpf(1.0, 0.75, storm), "ab": (gr + a * Vector3(0.22, 0.27, 0.34)) * lerpf(1.0, 0.7, storm)}
	var side := _px / TILE
	var total := side * side
	if delta <= 0.0 or absf(cloud + storm + rain * 0.3 - _drawn) > 0.25:
		_full = maxi(_full, 2)
	if _full > 0:
		# Vẽ trọn ảnh ngay (vào game, đi nhanh, ngủ dậy): cả hai ảnh đang hiện cùng một lúc.
		_full -= 1
		_begin_snap(_iw, light)
		frame["shot"] = _shot
		frame["jobs"] = [_job(Vector2i.ZERO, _px)]
		_swap()
		if _full == 0:
			_kick_radiance()
	else:
		_tile_acc += float(total) * minf(delta, 0.05) / (SNAP_S * (2.0 if busy else 1.0))
		var n := mini(int(_tile_acc), 4)
		_tile_acc -= n
		if n > 0 and _tile == 0:
			_begin_snap(_iw, light)
		frame["shot"] = _shot
		for i in n:
			(frame["jobs"] as Array).append(_job(Vector2i(_tile % side, _tile / side) * TILE, TILE))
			_tile += 1
			if _tile >= total:
				_swap()
				break
	frame["blend"] = clampf(float(_tile) / total, 0.0, 1.0)
	frame["a"] = _ia
	frame["b"] = _ib
	mat.set_shader_parameter("blend", frame["blend"])
	var sa: Vector2 = (wind_uv - _snap[_ia]) * WX_KM
	var sb: Vector2 = (wind_uv - _snap[_ib]) * WX_KM
	mat.set_shader_parameter("shift", Vector4(sa.x, sa.y, sb.x, sb.y))
	# Vòm trời và ảnh phản chiếu đổi rất chậm: mỗi thứ ba khung tính một lần, lệch nhịp nhau (đo đầy tải 27/12: bớt ~0,3 ms mỗi khung).
	_beat += 1
	var all := _full > 0 or not (frame["jobs"] as Array).is_empty() and int(((frame["jobs"] as Array)[0] as Dictionary)["size"]) > TILE
	var beat := _beat % (6 if busy else 3)
	frame["dome"] = all or beat == 0
	frame["ref"] = all or beat == 1
	RenderingServer.call_on_render_thread(_rt_frame.bind(frame))


static func _to_srgb(v: Vector3) -> Color:
	return Color(v.x, v.y, v.z).linear_to_srgb()


## Bắt đầu một ảnh mây mới. Mọi thông số giữ nguyên tới khi vẽ xong ảnh, không thì các ô lệch nhau thành vệt cắt.
func _begin_snap(i: int, light := {}) -> void:
	_snap[i] = wind_uv
	_tile = 0
	_count += 1
	_drawn = cloud + storm + rain * 0.3
	_shot = light.duplicate()
	_shot.merge({"i": i, "seed": _count % 64, "snap": wind_uv, "ci": _ci_uv,
		"cover": Vector4(cover, lerpf(0.34, 0.75, cloud) * (1.0 - storm), storm, lerpf(1.15, 0.75, maxf(storm, rain * 0.6))),
		"shape": Vector4(lerpf(1.3, 3.0, storm), WX_KM, 0.42, lerpf(42.0, 16.0, smoothstep(0.5, 1.0, cloud))),
		"steps": [24, 32, 40][clampi(Settings.quality, 0, 2)] * lerpf(1.0, 0.5, storm), "haze_km": lerpf(34.0, 12.0, clampf(fog + rain * 0.5, 0.0, 1.0))})


func _swap() -> void:
	var old := _ia
	_ia = _ib
	_ib = _iw
	_iw = old
	_tile = 0
	mat.set_shader_parameter("cloud_a", _cl[_ia])
	mat.set_shader_parameter("cloud_b", _cl[_ib])


## Bắt Godot dựng lại bản đồ ánh sáng của trời ngay trong một khung thay vì rải nhiều khung (nhảy giờ: ngủ, đi nhanh, nạp game).
func _kick_radiance() -> void:
	if sky == null:
		return
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_refresh = 2


func _process(_delta: float) -> void:
	if _refresh > 0:
		_refresh -= 1
		if _refresh == 0:
			sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL


func _job(at: Vector2i, size: int) -> Dictionary:
	return {"at": at, "size": size, "i": int(_shot["i"])}


# ---------- Phía GPU (luồng dựng hình) ----------

func _rt_tex(rd: RenderingDevice, w: int, h: int, mips := 1) -> RID:
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.width = w
	f.height = h
	f.mipmaps = mips
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var t := rd.texture_create(f, RDTextureView.new())
	(_rt["free"] as Array).append(t)
	return t


func _rt_pipe(rd: RenderingDevice, name_: String) -> void:
	var sh := rd.shader_create_from_spirv((load("res://shaders/atmos/%s.glsl" % name_) as RDShaderFile).get_spirv())
	_rt[name_] = sh
	_rt[name_ + "_p"] = rd.compute_pipeline_create(sh)
	(_rt["free"] as Array).append(sh)


func _rt_uni(type: int, bind: int, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = type
	u.binding = bind
	for id: RID in ids:
		u.add_id(id)
	return u


func _rt_set(rd: RenderingDevice, name_: String, dst: RID, texs: Array, buf := RID()) -> RID:
	var us: Array[RDUniform] = [_rt_uni(RenderingDevice.UNIFORM_TYPE_IMAGE, 0, [dst])]
	var b := 1
	for t: Array in texs:
		us.append(_rt_uni(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, b, [t[1], t[0]]))
		b += 1
	if buf.is_valid():
		us.append(_rt_uni(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, b, [buf]))
	return rd.uniform_set_create(us, _rt[name_], 0)


func _rt_init() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		return
	_rt = {"free": []}
	for n: String in ["truyen_sang", "nhieu_lan", "vom_troi", "may", "gop_troi"]:
		_rt_pipe(rd, n)
	var clampst := RDSamplerState.new()
	clampst.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	clampst.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var rep := RDSamplerState.new()
	rep.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	rep.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	rep.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	for ax: String in ["repeat_u", "repeat_v", "repeat_w"]:
		rep.set(ax, RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT)
	var sc := rd.sampler_create(clampst)
	var sr := rd.sampler_create(rep)
	(_rt["free"] as Array).append_array([sc, sr])
	_rt["trans"] = _rt_tex(rd, 256, 64)
	_rt["multi"] = _rt_tex(rd, 32, 32)
	_rt["dome"] = _rt_tex(rd, 256, 128)
	_rt["refl"] = _rt_tex(rd, 256, 256, 6)
	_rt["cl"] = [_rt_tex(rd, _px, _px), _rt_tex(rd, _px, _px), _rt_tex(rd, _px, _px)]
	for c: RID in _rt["cl"]:
		rd.texture_clear(c, Color(0, 0, 0, 1), 0, 1, 0, 1)
	_rt["ubo"] = rd.uniform_buffer_create(7 * 16)
	(_rt["free"] as Array).append(_rt["ubo"])
	_rt["s_trans"] = _rt_set(rd, "truyen_sang", _rt["trans"], [])
	_rt["s_multi"] = _rt_set(rd, "nhieu_lan", _rt["multi"], [[_rt["trans"], sc]])
	_rt["s_dome"] = _rt_set(rd, "vom_troi", _rt["dome"], [[_rt["trans"], sc], [_rt["multi"], sc]])
	var n3 := RenderingServer.texture_get_rd_texture(_noise3.get_rid())
	var wx := RenderingServer.texture_get_rd_texture(_wx.get_rid())
	var sets: Array = []
	for c2: RID in _rt["cl"]:
		sets.append(_rt_set(rd, "may", c2, [[n3, sr], [wx, sr], [_rt["dome"], sr]], _rt["ubo"]))
	_rt["s_cl"] = sets
	var mips: Array = []
	for m in 6:
		var v := rd.texture_create_shared_from_slice(RDTextureView.new(), _rt["refl"], 0, m)
		mips.append(v)
	_rt["mips"] = mips
	_rt["s_mip"] = []
	for m2 in range(1, 6):
		(_rt["s_mip"] as Array).append(_rt_set(rd, "gop_troi", mips[m2], [[mips[m2 - 1], sc], [_rt["dome"], sc], [_rt["dome"], sc]]))
	_rt["s_ref"] = {}
	_rt["sc"] = sc
	_rt["sr"] = sr
	_dome.texture_rd_rid = _rt["dome"]
	refl.texture_rd_rid = _rt["refl"]
	for i in 3:
		(_cl[i] as Texture2DRD).texture_rd_rid = _rt["cl"][i]
	mat.set_shader_parameter("dome", _dome)
	mat.set_shader_parameter("cloud_a", _cl[_ia])
	mat.set_shader_parameter("cloud_b", _cl[_ib])
	ready_gpu = true


func _rt_free() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		return
	for v: RID in _rt.get("mips", []):
		if v.is_valid():
			rd.free_rid(v)
	var fr: Array = _rt.get("free", [])
	fr.reverse()
	for r: RID in fr:
		if r.is_valid():
			rd.free_rid(r)
	_rt = {}


func _rt_run(rd: RenderingDevice, l: int, name_: String, uset: RID, push: PackedFloat32Array, w: int, h: int) -> void:
	rd.compute_list_bind_compute_pipeline(l, _rt[name_ + "_p"])
	rd.compute_list_bind_uniform_set(l, uset, 0)
	var b := push.to_byte_array()
	rd.compute_list_set_push_constant(l, b, b.size())
	rd.compute_list_dispatch(l, ceili(w / 8.0), ceili(h / 8.0), 1)
	rd.compute_list_add_barrier(l)


func _rt_frame(f: Dictionary) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or _rt.is_empty():
		return
	var jobs: Array = f["jobs"]
	var j0: Dictionary = f["shot"]
	if not jobs.is_empty():
		var ld: Vector3 = j0["ld"]
		var lc: Vector3 = j0["lc"]
		var at: Vector3 = j0["at"]
		var ab: Vector3 = j0["ab"]
		var cv: Vector4 = j0["cover"]
		var sp: Vector4 = j0["shape"]
		var sn: Vector2 = j0["snap"]
		var ci: Vector2 = j0["ci"]
		var u := PackedFloat32Array([ld.x, ld.y, ld.z, float(j0["steps"]), lc.x, lc.y, lc.z, 0.0, at.x, at.y, at.z, float(j0["haze_km"]), ab.x, ab.y, ab.z, 0.0,
			cv.x, cv.y, cv.z, cv.w, sn.x, sn.y, ci.x, ci.y, sp.x, sp.y, sp.z, sp.w]).to_byte_array()
		rd.buffer_update(_rt["ubo"], 0, u.size(), u)
	var l := rd.compute_list_begin()
	var hz: float = f["haze"]
	if absf(hz - _haze_gpu) > 0.02:
		_haze_gpu = hz
		_rt_run(rd, l, "truyen_sang", _rt["s_trans"], PackedFloat32Array([hz, 0, 0, 0]), 256, 64)
		_rt_run(rd, l, "nhieu_lan", _rt["s_multi"], PackedFloat32Array([hz, 0, 0, 0]), 32, 32)
	var s: Vector3 = f["sun"]
	var m: Vector3 = f["moon"]
	var n: Vector3 = f["night"]
	if f["dome"]:
		_rt_run(rd, l, "vom_troi", _rt["s_dome"], PackedFloat32Array([s.x, s.y, s.z, f["sky_i"], m.x, m.y, m.z, f["moon_i"], n.x, n.y, n.z, hz, 1, 1, 1, 0]), 256, 128)
	for j: Dictionary in jobs:
		var pc := PackedInt32Array([(j["at"] as Vector2i).x, (j["at"] as Vector2i).y, int(j0["seed"]), 0]).to_byte_array()
		rd.compute_list_bind_compute_pipeline(l, _rt["may_p"])
		rd.compute_list_bind_uniform_set(l, _rt["s_cl"][int(j["i"])], 0)
		rd.compute_list_set_push_constant(l, pc, pc.size())
		var g := ceili(int(j["size"]) / 8.0)
		rd.compute_list_dispatch(l, g, g, 1)
	if not f["ref"]:
		rd.compute_list_end()
		return
	rd.compute_list_add_barrier(l)
	var key := int(f["a"]) * 4 + int(f["b"])
	var refs: Dictionary = _rt["s_ref"]
	if not refs.has(key):
		refs[key] = _rt_set(rd, "gop_troi", _rt["mips"][0], [[_rt["dome"], _rt["sr"]], [_rt["cl"][int(f["a"])], _rt["sc"]], [_rt["cl"][int(f["b"])], _rt["sc"]]])
	_rt_run(rd, l, "gop_troi", refs[key], PackedFloat32Array([0, f["blend"], 0, 0]), 256, 256)
	var w := 256
	for k in 5:
		w /= 2
		_rt_run(rd, l, "gop_troi", _rt["s_mip"][k], PackedFloat32Array([1, 0, 0, 0]), w, w)
	rd.compute_list_end()
