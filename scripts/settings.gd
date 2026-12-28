extends Node
## Cài đặt người chơi: độ nhạy chuột, âm lượng, chất lượng đồ hoạ, chế độ cửa sổ. (autoload: Settings)
## Lưu ở user://settings.cfg, áp dụng ngay khi đổi.

signal changed

const PATH := "user://settings.cfg"
const QUALITY := ["Thấp", "Vừa", "Cao"]
const AA_MODES := ["MSAA (nét nhất, nặng)", "MetalFX (nhanh hơn)"]
const LANGS := ["vi", "en"]
const LANG_NAMES := ["Tiếng Việt", "English"]   # no-tr

var mouse_sens := 1.0        # 0,3 .. 2,5
var invert_y := false
var vol_master := 1.0        # 0 .. 1
var vol_music := 0.8
var vol_sfx := 1.0
var quality := 2             # 0 thấp, 1 vừa, 2 cao
var aa_mode := 1             # 0 MSAA, 1 MetalFX temporal (dựng 85% rồi phóng + khử răng cưa; đo 15/12: thị trấn 1080p 62 -> 78 FPS)
var fullscreen := true
var lang := "vi"             # ngôn ngữ chữ: "vi" | "en"
var hud_full := false        # true: bày đủ mọi khung (nhiệm vụ, vàng, giờ, thông số); mặc định chỉ hiện thứ đang cần
var map_off: Array = ["lanh_hai", "duong"]   # lớp đang ẩn trên hải đồ lớn (cho đỡ rối)
var voice_lang := ""         # giọng hô khẩu lệnh: "" = theo ngôn ngữ chữ, "vi", "en"


func _ready() -> void:
	for b: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	load_settings()
	apply()


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	mouse_sens = float(cf.get_value("input", "mouse_sens", mouse_sens))
	invert_y = bool(cf.get_value("input", "invert_y", invert_y))
	vol_master = float(cf.get_value("audio", "master", vol_master))
	vol_music = float(cf.get_value("audio", "music", vol_music))
	vol_sfx = float(cf.get_value("audio", "sfx", vol_sfx))
	quality = int(cf.get_value("video", "quality", quality))
	aa_mode = int(cf.get_value("video", "aa_mode", aa_mode))
	fullscreen = bool(cf.get_value("video", "fullscreen", fullscreen))
	lang = str(cf.get_value("game", "lang", lang))
	hud_full = bool(cf.get_value("game", "hud_full", hud_full))
	voice_lang = str(cf.get_value("game", "voice_lang", voice_lang))
	map_off = Array(cf.get_value("game", "map_off", map_off))
	if OS.get_environment("GM_LANG") != "":      # kịch bản thử: GM_LANG=en
		lang = OS.get_environment("GM_LANG")
	if OS.get_environment("GM_VOICE") != "":
		voice_lang = OS.get_environment("GM_VOICE")


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)   # giữ các mục khác (vd ô lưu đang dùng)
	cf.set_value("input", "mouse_sens", mouse_sens)
	cf.set_value("input", "invert_y", invert_y)
	cf.set_value("audio", "master", vol_master)
	cf.set_value("audio", "music", vol_music)
	cf.set_value("audio", "sfx", vol_sfx)
	cf.set_value("video", "quality", quality)
	cf.set_value("video", "aa_mode", aa_mode)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("game", "lang", lang)
	cf.set_value("game", "hud_full", hud_full)
	cf.set_value("game", "voice_lang", voice_lang)
	cf.set_value("game", "map_off", map_off)
	cf.save(PATH)


static func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))


## Ngôn ngữ của giọng hô đang dùng ("vi" / "en").
func voice() -> String:
	return voice_lang if voice_lang != "" else lang


func apply() -> void:
	if TranslationServer.get_locale() != lang:
		TranslationServer.set_locale(lang)
	AudioServer.set_bus_volume_db(0, _db(vol_master))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _db(vol_music))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), _db(vol_sfx))
	var vp := get_viewport()
	if vp:
		var q := clampi(quality, 0, 2)
		if aa_mode == 1 and q >= 1:
			# Dựng ở 75% / 85% rồi phóng lên có khử răng cưa theo thời gian (MetalFX trên Mac, FSR2 nơi khác).
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR2
			vp.scaling_3d_scale = [0.75, 0.75, 0.85][q]
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][q]      # 4x đắt thêm ~1,4 ms mà phóng to 4 lần mới thấy khác (28/12)
			vp.scaling_3d_scale = [0.75, 0.9, 1.0][q]
		# Thử khi đo FPS: GM_GFX="msaa=0,scale=0.75,up=metalfx_t" (up: bilinear, fsr, fsr2, metalfx_s, metalfx_t).
		var force := _gfx_overrides()
		if force.has("msaa"):
			vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][clampi(int(force["msaa"]) / 2, 0, 3)] if int(force["msaa"]) > 0 else Viewport.MSAA_DISABLED
		if force.has("scale"):
			vp.scaling_3d_scale = float(force["scale"])
		if force.has("up"):
			vp.scaling_3d_mode = {"bilinear": Viewport.SCALING_3D_MODE_BILINEAR, "fsr": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2,
				"metalfx_s": Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "metalfx_t": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL}.get(str(force["up"]), vp.scaling_3d_mode)
		if force.has("taa"):
			vp.use_taa = bool(force["taa"])
	# Đồ đeo và động tác tay (vỏ kiếm lắc, rút kiếm, nạp đạn từng bước): Thấp chỉ diễn cho người sát camera.
	var ql := clampi(quality, 0, 2)
	ArmsRig.gear_range = [32.0, 48.0, 60.0][ql]
	HumanAct.NEAR = [12.0, 18.0, 24.0][ql]
	Human.SWAY_R = [0.0, 7.0, 11.0][ql]
	if OS.get_environment("GM_SCENE") == "":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	changed.emit()


## Áp chất lượng lên môi trường / ánh sáng của một cảnh (gọi lúc dựng cảnh và khi đổi cài đặt).
## Thấp: không bóng, không SSAO / glow. Vừa: bóng mềm nhẹ, SSAO nửa độ phân giải, glow.
## Cao: bóng mềm hơn và xa hơn, SSAO nhẹ (nửa độ phân giải), mặt biển soi bóng tàu / bến (SSR trong ocean.gdshader).
## Trời và biển tự giảm theo mức này: ảnh mây 768 / 1152 / 1536 điểm và 24 / 32 / 40 bước (atmos.gd), lưới biển thưa hơn (ocean.gd).
## Cỡ ảnh mây và lưới biển chọn lúc dựng cảnh nên đổi mức giữa chừng thì vào lại game mới ăn; các món khác ăn ngay.
## Kịch bản thử có thể ép từng hiệu ứng: GM_GFX="ssil=0,ssao=1,vol=1,sdfgi=1,tm=aces".
func apply_env(env: Environment, sun: DirectionalLight3D) -> void:
	var q := clampi(quality, 0, 2)
	var force := _gfx_overrides()
	if env:
		env.ssao_enabled = ssao_on()
		# SSIL, SDFGI, sương thể tích tắt mặc định, chỉ bật khi thử (GM_GFX). Đo 27/12 lúc GPU đầy tải (dựng 200%, gấp 5,5 lần số
		# điểm ảnh của mức Cao), mỗi khung thêm: SSIL 3,7-4,5 ms mà ảnh gần như không khác; SDFGI 2-5 ms, người và tàu (vật di động)
		# chỉ nhận chứ không hắt sáng; sương thể tích 0,5-0,8 ms nhưng cả cảnh xám mờ. Đang bật: SSAO 1,6-3,4 ms, glow 0,1-0,7 ms.
		env.ssil_enabled = bool(force.get("ssil", false))
		env.glow_enabled = bool(force.get("glow", q >= 1))
		env.sdfgi_enabled = bool(force.get("sdfgi", false))
		env.volumetric_fog_enabled = bool(force.get("vol", false))
		if force.has("exp"):
			env.tonemap_exposure = float(force["exp"])
		if force.has("white"):
			env.tonemap_agx_white = float(force["white"])
			env.tonemap_white = float(force["white"])
		if force.has("sat"):
			env.adjustment_enabled = true
			env.adjustment_saturation = float(force["sat"])
		if force.has("tm"):
			env.tonemap_mode = {"aces": Environment.TONE_MAPPER_ACES, "agx": Environment.TONE_MAPPER_AGX, "filmic": Environment.TONE_MAPPER_FILMIC}.get(str(force["tm"]), env.tonemap_mode)
		# Chất lượng SSAO / SSIL: Vừa tính nửa độ phân giải; mờ dần ở xa vì xa thì chẳng thấy mà tốn.
		# SSAO chất lượng thấp, nửa độ phân giải ở mọi mức: đủ độ phân giải / chất lượng vừa ở mức Cao làm thị trấn tụt 87 -> 57 FPS (đo 14/12, 1080p).
		RenderingServer.environment_set_ssao_quality(
			RenderingServer.ENV_SSAO_QUALITY_LOW,
			true, 0.5, 2, 60.0, 220.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 2, 50.0, 200.0)
	if sun:
		sun.shadow_enabled = q >= 1
		sun.directional_shadow_max_distance = [160.0, 260.0, 380.0][q]
		# Vừa: hai tầng bóng là đủ; Cao: bốn tầng, gần thì nét, xa vẫn có bóng.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.light_angular_distance = 0.0      # mép bóng loe theo khoảng cách: ~1,3 ms mỗi khung, nhìn không ra (đo 28/12)
		if force.has("xa"):         # tầm bóng đổ (m), số tầng bóng, độ mềm: chỉ để đo
			sun.directional_shadow_max_distance = float(force["xa"])
		if force.has("tang"):
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(force["tang"]) == 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		if force.has("mem"):
			sun.light_angular_distance = float(force["mem"])
	RenderingServer.directional_soft_shadow_filter_set_quality(
		[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)


## Bóng khe có bật ở mức đồ hoạ này không (world tắt tạm trong lúc áp mạn).
func ssao_on() -> bool:
	return bool(_gfx_overrides().get("ssao", clampi(quality, 0, 2) >= 1))


## GM_GFX="ssil=0,vol=1,tm=aces": ép bật / tắt từng hiệu ứng khi so ảnh và đo FPS.
static func _gfx_overrides() -> Dictionary:
	var out := {}
	for part: String in OS.get_environment("GM_GFX").split(",", false):
		var kv := part.split("=")
		if kv.size() != 2:
			continue
		out[kv[0]] = kv[1] if kv[0] in ["tm", "exp", "white", "sat", "msaa", "scale", "up", "xa", "tang", "mem"] else kv[1] == "1"
	return out


## Hệ số nhân độ nhạy chuột, và dấu trục dọc.
func look_scale() -> Vector2:
	return Vector2(mouse_sens, mouse_sens * (-1.0 if invert_y else 1.0))
