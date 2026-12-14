extends Node
## Cài đặt người chơi: độ nhạy chuột, âm lượng, chất lượng đồ hoạ, chế độ cửa sổ. (autoload: Settings)
## Lưu ở user://settings.cfg, áp dụng ngay khi đổi.

signal changed

const PATH := "user://settings.cfg"
const QUALITY := ["Thấp", "Vừa", "Cao"]
const LANGS := ["vi", "en"]
const LANG_NAMES := ["Tiếng Việt", "English"]   # no-tr

var mouse_sens := 1.0        # 0,3 .. 2,5
var invert_y := false
var vol_master := 1.0        # 0 .. 1
var vol_music := 0.8
var vol_sfx := 1.0
var quality := 2             # 0 thấp, 1 vừa, 2 cao
var fullscreen := true
var lang := "vi"             # ngôn ngữ chữ: "vi" | "en"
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
	fullscreen = bool(cf.get_value("video", "fullscreen", fullscreen))
	lang = str(cf.get_value("game", "lang", lang))
	voice_lang = str(cf.get_value("game", "voice_lang", voice_lang))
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
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("game", "lang", lang)
	cf.set_value("game", "voice_lang", voice_lang)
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
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(quality, 0, 2)]
		vp.scaling_3d_scale = [0.75, 0.9, 1.0][clampi(quality, 0, 2)]
	if OS.get_environment("GM_SCENE") == "":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	changed.emit()


## Áp chất lượng lên môi trường / ánh sáng của một cảnh (gọi lúc dựng cảnh và khi đổi cài đặt).
## Thấp: không bóng, không SSAO / glow. Vừa: bóng mềm nhẹ, SSAO nửa độ phân giải, glow.
## Cao: bóng mềm hơn và xa hơn, SSAO nhẹ (nửa độ phân giải). SSIL chỉ bật khi thử.
## Kịch bản thử có thể ép từng hiệu ứng: GM_GFX="ssil=0,ssao=1,vol=1,sdfgi=1,tm=aces".
func apply_env(env: Environment, sun: DirectionalLight3D) -> void:
	var q := clampi(quality, 0, 2)
	var force := _gfx_overrides()
	if env:
		env.ssao_enabled = bool(force.get("ssao", q >= 1))
		# SSIL tắt mặc định: đo 14/12 ở 1080p tốn ~6 FPS mà ảnh gần như không khác (GM_GFX=ssil=1 để thử).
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
		sun.light_angular_distance = 0.5 if q >= 2 else 0.0
	RenderingServer.directional_soft_shadow_filter_set_quality(
		[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)


## GM_GFX="ssil=0,vol=1,tm=aces": ép bật / tắt từng hiệu ứng khi so ảnh và đo FPS.
static func _gfx_overrides() -> Dictionary:
	var out := {}
	for part: String in OS.get_environment("GM_GFX").split(",", false):
		var kv := part.split("=")
		if kv.size() != 2:
			continue
		out[kv[0]] = kv[1] if kv[0] in ["tm", "exp", "white", "sat"] else kv[1] == "1"
	return out


## Hệ số nhân độ nhạy chuột, và dấu trục dọc.
func look_scale() -> Vector2:
	return Vector2(mouse_sens, mouse_sens * (-1.0 if invert_y else 1.0))
