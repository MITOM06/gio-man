extends Node
## Âm thanh. Thiếu file thì im lặng, không báo lỗi. (autoload: Sfx)
##
## File đặt ở res://audio/<tên>.wav hoặc <tên>.ogg. Biến thể đặt <tên>1, <tên>2…
## (vd footstep1..3): gọi play("footstep") sẽ tự chọn ngẫu nhiên một biến thể.
## Nguồn và giấy phép từng file: licenses/audio-SOURCES.md.

## Danh sách tường minh (bản export không quét được thư mục gốc). Bảng tiếng nào dùng ở đâu: docs/am-thanh.md.
const NAMES := [
	# tàu, pháo
	"cannon", "cannon_small", "cannon_big", "cannon_far", "gunport", "hit", "wood_break", "splash_big", "sink", "board",
	"sail", "sail_set", "rope", "wheel", "anchor_down", "anchor_up", "creak", "combat_bell",
	# đánh gần
	"pistol", "musket", "reload", "load_bite", "load_pour", "load_ram", "load_cock",
	"sword_swing", "sword_clash", "sword_hit", "sword_draw", "stealth_kill", "punch", "body_fall",
	"hurt", "death", "scream_m", "scream_f", "cheer", "gasp", "alert",
	# đi lại
	"footstep", "step_wood", "step_stone", "step_dirt", "step_sand", "step_grass", "step_snow", "step_water",
	"jump_land", "climb", "ladder_step", "plank_set", "plank_step",
	# đồ vật
	"chest_open", "door_open", "door_close", "door_ram", "lock_pick", "lock_open", "drawer", "coin", "coins_big", "dig",
	"barrel", "knock", "fire", "match",
	# nước, săn cá
	"splash", "splash_small", "swim", "oar", "bubbles", "fish_alert", "fish_thrash", "harpoon_throw", "harpoon_hit",
	"whale_blow", "whale_call",
	# cảnh vật
	"thunder", "gull", "frog", "bell", "church_bell", "dog", "rooster", "hen", "horse", "goat", "pig", "laugh", "clink", "whistle",
	# giao diện, báo hiệu
	"ui", "map_open", "map_reveal", "paper", "rare_loot", "armory", "bounty", "victory",
]
const MUSIC := ["music_main", "music_sea", "music_sea2", "music_sea3", "music_sea4", "music_shanty",
	"music_combat", "music_combat2", "music_combat3", "music_climax", "music_boss", "music_board",
	"music_storm", "music_stealth", "music_stealth2", "music_victory",
	"music_town", "music_town2", "music_tavern", "music_island", "music_dive"]
const EXTS := ["wav", "ogg"]
const MAX_VARIANTS := 4
const POOL := 32
## Kênh đầy thì tiếng số thấp nhường chỗ. Không ghi: 2.
const PRIORITY := {
	"alert": 5, "fish_alert": 5, "bounty": 5, "combat_bell": 5, "sink": 4, "cannon_big": 4, "hurt": 3, "death": 3, "cannon": 3, "hit": 3,
	"whale_blow": 3, "rare_loot": 4, "victory": 4, "map_reveal": 4, "armory": 4,
	"cannon_far": 1, "splash_small": 1, "swim": 1, "sail": 1, "rope": 1, "creak": 1, "gull": 0, "frog": 0, "dog": 0, "hen": 0, "clink": 0, "laugh": 0,
	"footstep": 1, "step_wood": 1, "step_stone": 1, "step_dirt": 1, "step_sand": 1, "step_grass": 1, "step_snow": 1, "step_water": 1, "ladder_step": 1,
}
## Cùng một tiếng chỉ kêu chồng tối đa từng này kênh (loạt pháo, đám đông chạy): thêm nữa thì thay cái cũ nhất.
const MAX_SAME := 6
## Khoảng cách (m) mà tiếng còn một nửa biên độ. Không ghi: 16.
const REF_LOUD := 45.0
const REF_SMALL := 7.0
const REF := {
	"cannon": 90.0, "cannon_small": 70.0, "cannon_big": 130.0, "cannon_far": 260.0, "sink": 110.0, "thunder": 400.0,
	"hit": REF_LOUD, "splash_big": REF_LOUD, "wood_break": 28.0, "combat_bell": 70.0, "bell": 70.0, "church_bell": 90.0, "board": REF_LOUD,
	"pistol": REF_LOUD, "musket": 60.0, "whistle": 30.0, "alert": 28.0, "fish_alert": 60.0, "whale_blow": 60.0, "whale_call": 80.0, "fish_thrash": REF_LOUD,
	"door_ram": 30.0, "scream_m": 30.0, "scream_f": 30.0, "cheer": 30.0, "gull": 40.0, "rooster": 40.0, "dog": 30.0, "horse": 30.0, "anchor_down": 30.0,
	"footstep": REF_SMALL, "step_wood": REF_SMALL, "step_stone": REF_SMALL, "step_dirt": REF_SMALL, "step_sand": REF_SMALL, "step_grass": REF_SMALL,
	"step_snow": REF_SMALL, "step_water": REF_SMALL, "ladder_step": REF_SMALL, "climb": REF_SMALL, "lock_pick": REF_SMALL,
	"load_bite": REF_SMALL, "load_pour": REF_SMALL, "load_ram": REF_SMALL, "load_cock": REF_SMALL,
}
## Xa hơn từng này thì tiếng pháo chỉ còn ục và vang (bộ cannon_far), tới tai trễ theo tốc độ âm thanh.
const FAR_AT := 220.0
const FAR := ["cannon", "cannon_big", "cannon_small"]
const SOUND_SPEED := 340.0
## Tiếng báo hiệu: nhạc lùi xuống một nhịp để không nuốt mất.
const DUCKS := {"alert": 1.2, "fish_alert": 2.6, "bounty": 2.8, "rare_loot": 2.4, "victory": 3.0, "map_reveal": 1.8, "armory": 1.0}
const DUCK_DB := -8.0
const BUS_OUT := "Ngoai"         # tiếng ngoài trời / ở xa: qua bộ lọc khi mình ở trong khoang, trong nhà, dưới nước
const BUS_MUSIC := "Nhac"        # nhánh con của Music, để lùi nhạc mà không đụng âm lượng trong Cài đặt
const NEAR_IN := 14.0            # ở trong nhà / khoang: tiếng gần hơn từng này coi như cùng phòng, không lọc
const AMBIENCE_DB := -12.0
const MUSIC_DB := -13.0  ## nhạc nhỏ hơn hiệu ứng (bài đã cân về -14..-20 LUFS)
const SILENT_DB := -60.0

var _streams := {}  # tên -> Array các AudioStream (1 phần tử nếu không có biến thể)
var _last := {}  # tên -> chỉ số biến thể vừa phát
var _players: Array = []
var _ambience: AudioStreamPlayer
var _music_cache := {}
var _music_players: Array = []
var _music_tweens: Array = [null, null]
var _music_slot := 0
var _music_name := ""
var _song := false               # thuỷ thủ đang hát (CrewSong)
var listener := Vector3.ZERO
var _born: Array = []            # kênh -> thứ tự phát (để biết kênh nào cũ nhất)
var _what: Array = []            # kênh -> tên tiếng đang phát
var _serial := 0
var _muffle := 0.0               # 0 = ngoài trời .. 1 = dưới nước
var _filter: AudioEffectLowPassFilter
var _duck_t := 0.0
var _duck := 0.0                 # dB nhạc đang lùi
var peak_busy := 0               # số kênh bận nhiều nhất từ đầu (kiểm thử đọc)
var stolen := 0                  # số lần phải cướp kênh
var load_ms := 0.0               # thời gian và bộ nhớ nạp hiệu ứng (kiểm thử đọc)
var load_mb := 0.0
var log_on := false              # kiểm thử bật: ghi tên tiếng đã xin phát
var asked: Array = []

# ---------- Khẩu lệnh hô (audio/voice, xem licenses/voice-SOURCES.md) ----------
## Câu số cao chen ngang được câu số thấp đang hô.
const SHOUT_PRIORITY := {"jump": 5, "brace": 4, "spout": 4, "rogue": 4, "combat_on": 3, "boarding": 3, "surrender": 3, "fire": 2, "leak": 2, "sunk": 2, "combat_off": 2}
var voice_pitch := 1.0           # độ trầm bổng của thuyền phó đang mang
var shout_log: Array = []       # các câu đã hô gần đây (kiểm thử đọc)
var _shout_player: AudioStreamPlayer
var _shout_priority := 0
var _shout_at := {}             # câu -> lúc hô lần cuối (ms)
var _shout_streams := {}


func _ready() -> void:
	_make_buses()
	var t0 := Time.get_ticks_usec()
	var m0 := OS.get_static_memory_usage()
	for n: String in NAMES:
		var list: Array = []
		var base := _find(n)
		if base != null:
			list.append(base)
		for i in range(1, MAX_VARIANTS + 1):
			var v := _find(n + str(i))
			if v != null:
				list.append(v)
				_streams[n + str(i)] = [v]
		if not list.is_empty():
			_streams[n] = list
	load_ms = (Time.get_ticks_usec() - t0) / 1000.0
	load_mb = (OS.get_static_memory_usage() - m0) / 1048576.0
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
		_born.append(0)
		_what.append("")
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = BUS_MUSIC
		m.volume_db = SILENT_DB
		add_child(m)
		_music_players.append(m)
	var ocean := _find("ocean")
	if ocean != null:
		_set_loop(ocean)
		_ambience = AudioStreamPlayer.new()
		_ambience.stream = ocean
		_ambience.volume_db = AMBIENCE_DB
		_ambience.bus = BUS_OUT
		add_child(_ambience)
		_ambience.finished.connect(_ambience.play)
		_ambience.play()


## Music, SFX: âm lượng do Settings chỉnh (tạo ở đây vì Sfx nạp trước Settings). Hai nhánh con gửi vào chúng nên vẫn theo Cài đặt.
func _make_buses() -> void:
	for b: Array in [["Music", "Master"], ["SFX", "Master"], [BUS_OUT, "SFX"], [BUS_MUSIC, "Music"]]:
		if AudioServer.get_bus_index(b[0]) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b[0])
			AudioServer.set_bus_send(i, b[1])
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = 20000.0
	var o := AudioServer.get_bus_index(BUS_OUT)
	AudioServer.add_bus_effect(o, _filter)
	AudioServer.set_bus_effect_enabled(o, 0, false)
	# Cả loạt pháo cộng lại vượt đỉnh thì ghìm, không rè.
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)


func _process(delta: float) -> void:
	var to := 0.0
	if _duck_t > 0.0:
		_duck_t -= delta
		to = DUCK_DB
	if _duck != to:
		_duck = move_toward(_duck, to, delta * (40.0 if to < _duck else 9.0))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MUSIC), _duck)


## Độ bít của tiếng bên ngoài: 0 ngoài trời, ~0.45 trong nhà, ~0.65 trong khoang, 1 dưới nước. ambience.gd gọi mỗi khung.
func set_muffle(k: float) -> void:
	if is_equal_approx(k, _muffle):
		return
	_muffle = k
	_filter.cutoff_hz = 20000.0 * pow(0.02, k)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(BUS_OUT), 0, k > 0.01)


## Đổi ngôn ngữ giọng hô: bỏ các câu đã nạp.
func clear_voice_cache() -> void:
	_shout_streams.clear()


## Hô một khẩu lệnh. cooldown: giây trước khi câu này được hô lại.
func shout(key: String, cooldown := 4.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_shout_at.get(key, -1000000)) < int(cooldown * 1000.0):
		return
	var priority := int(SHOUT_PRIORITY.get(key, 1))
	if _shout_player == null:
		_shout_player = AudioStreamPlayer.new()
		_shout_player.bus = "SFX"
		add_child(_shout_player)
	if _shout_player.playing and priority < _shout_priority:
		return
	if not _shout_streams.has(key):
		var path := "res://audio/voice/%s%s.wav" % ["en/" if Settings.voice() == "en" else "", key]
		_shout_streams[key] = load(path) if ResourceLoader.exists(path) else null
	if _shout_streams[key] == null:
		return
	_shout_at[key] = now
	_shout_priority = priority
	shout_log.append(key)
	if shout_log.size() > 40:
		shout_log.pop_front()
	_shout_player.stream = _shout_streams[key]
	_shout_player.volume_db = 1.0
	_shout_player.pitch_scale = voice_pitch * randf_range(0.98, 1.02)
	_shout_player.play()


## Âm lượng vòng lặp sóng biển (dB), do scripts/ambience.gd điều khiển theo vùng.
func set_ambience_db(db: float) -> void:
	if _ambience != null:
		_ambience.volume_db = db


## Một stream đã bật lặp (cho âm nền theo vùng), hoặc null nếu không có file.
func loop_stream(n: String) -> AudioStream:
	var s := _find(n)
	if s != null:
		_set_loop(s)
	return s


func has(sound: String) -> bool:
	return _streams.has(sound)


## Tên bản nhạc đang phát ("" nếu tắt).
func current_music() -> String:
	return _music_name


## Phát âm thanh; nếu có vị trí thì nhỏ dần theo khoảng cách tới người nghe. pitch: nhân thêm vào cao độ
## (vd tiếng dân la hét dùng lại tiếng kêu sẵn có nâng cao lên).
func play(sound: String, pos: Variant = null, vol_db := 0.0, pitch := 1.0) -> void:
	if log_on:
		asked.append(sound)
	if not _streams.has(sound):
		return
	var v := vol_db
	var bus := "SFX"
	if pos != null:
		var d: float = (pos as Vector3).distance_to(listener)
		if d > FAR_AT and sound in FAR and _streams.has("cannon_far"):
			if d > 2200.0:
				return
			get_tree().create_timer(d / SOUND_SPEED, false).timeout.connect(_start.bind("cannon_far", vol_db - fall("cannon_far", d), pitch, BUS_OUT))
			return
		v -= fall(sound, d)
		if d > NEAR_IN or _muffle > 0.9:
			bus = BUS_OUT
	elif sound == "thunder":
		bus = BUS_OUT
	_start(sound, v, pitch, bus)


## Số dB mất đi ở cách d mét.
static func fall(sound: String, d: float) -> float:
	return 20.0 * log(1.0 + d / float(REF.get(sound, 16.0))) / log(10.0)


func _start(sound: String, v: float, pitch: float, bus: String) -> void:
	if v < -48.0:
		return
	var i := _take_player(sound)
	if i < 0:
		return
	var p: AudioStreamPlayer = _players[i]
	_serial += 1
	_born[i] = _serial
	_what[i] = sound
	p.stream = _pick(sound)
	p.volume_db = v
	p.pitch_scale = randf_range(0.93, 1.07) * pitch
	p.bus = bus
	p.play()
	if DUCKS.has(sound) and v > -20.0:
		_duck_t = maxf(_duck_t, float(DUCKS[sound]))


## Phát nhạc nền, chuyển mượt trong `fade` giây. Gọi lại cùng tên thì không làm gì; tên rỗng (hoặc không có file)
## thì tắt nhạc. loop = false: hết bài thì dừng, ambience.gd hỏi music_left() để chọn bài sau hay nghỉ.
func music(track: String, fade := 1.5, loop := true) -> void:
	if track == _music_name:
		return
	_music_name = track
	_fade(_music_slot, SILENT_DB, fade, true)
	var s: AudioStream = null if track == "" else _music_stream(track, loop)
	if s == null:
		return
	_music_slot = 1 - _music_slot
	var p: AudioStreamPlayer = _music_players[_music_slot]
	_kill_tween(_music_slot)
	p.stream = s
	p.volume_db = SILENT_DB
	p.play()
	_fade(_music_slot, _music_level(), fade, false)


## Số giây còn lại của bài đang phát (INF nếu bài lặp, 0 nếu không có hoặc đã hết).
func music_left() -> float:
	var p: AudioStreamPlayer = _music_players[_music_slot]
	if _music_name == "" or not p.playing or p.stream == null:
		return 0.0
	if p.stream is AudioStreamOggVorbis and (p.stream as AudioStreamOggVorbis).loop:
		return INF
	return maxf(0.0, p.stream.get_length() - p.get_playback_position())


## Thuỷ thủ đang hát thì nhạc nền lùi hẳn xuống, hát xong thì lên lại.
func under_song(on: bool) -> void:
	_song = on
	if _music_name != "" and (_music_players[_music_slot] as AudioStreamPlayer).playing:
		_fade(_music_slot, _music_level(), 1.2, false)


func _music_level() -> float:
	return MUSIC_DB - 22.0 if _song else MUSIC_DB


func _find(n: String) -> AudioStream:
	for ext: String in EXTS:
		var path := "res://audio/%s.%s" % [n, ext]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null


func _pick(sound: String) -> AudioStream:
	var list: Array = _streams[sound]
	if list.size() == 1:
		return list[0]
	var i := randi() % list.size()
	if i == int(_last.get(sound, -1)):
		i = (i + 1) % list.size()
	_last[sound] = i
	return list[i]


## Kênh cho một tiếng: kênh rảnh; hết thì cướp kênh ưu tiên thấp nhất, cũ nhất; mọi kênh đều quan trọng hơn thì thôi (-1).
func _take_player(sound: String) -> int:
	var free := -1
	var same := 0
	var old_same := -1
	var low := -1
	var low_key := INF
	var busy := 0
	for i in POOL:
		if not (_players[i] as AudioStreamPlayer).playing:
			if free < 0:
				free = i
			continue
		busy += 1
		if _what[i] == sound:
			same += 1
			if old_same < 0 or int(_born[i]) < int(_born[old_same]):
				old_same = i
		var key := float(PRIORITY.get(_what[i], 2)) * 1e9 + float(_born[i])
		if key < low_key:
			low_key = key
			low = i
	peak_busy = maxi(peak_busy, busy)
	if same >= MAX_SAME:
		return old_same
	if free >= 0:
		return free
	if int(PRIORITY.get(sound, 2)) < int(PRIORITY.get(_what[low], 2)):
		return -1
	stolen += 1
	return low


## Chỉ giữ bài đang phát và bài vừa phát: hơn 20 bài mà giữ hết thì tốn khoảng 60 MB.
func _music_stream(track: String, loop: bool) -> AudioStream:
	if not _music_cache.has(track):
		var s := _find(track)
		if s == null:
			return null
		while _music_cache.size() >= 2:
			_music_cache.erase(_music_cache.keys()[0])
		_music_cache[track] = s
	var m: AudioStream = _music_cache[track]
	if m is AudioStreamOggVorbis:
		(m as AudioStreamOggVorbis).loop = loop
	return m


func _set_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	elif s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_end = int(w.get_length() * w.mix_rate)
			w.loop_begin = 0
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD


func _kill_tween(slot: int) -> void:
	var tw: Tween = _music_tweens[slot]
	if tw != null and tw.is_valid():
		tw.kill()
	_music_tweens[slot] = null


## Đổi âm lượng theo biên độ tuyến tính (không phải dB) để hai bản nhạc giao nhau đều tai.
func _fade(slot: int, to_db: float, secs: float, stop_after: bool) -> void:
	var p: AudioStreamPlayer = _music_players[slot]
	_kill_tween(slot)
	if not p.playing:
		return
	if secs <= 0.0:
		p.volume_db = to_db
		if stop_after:
			p.stop()
		return
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: p.volume_db = linear_to_db(maxf(a, 0.001)),
			db_to_linear(p.volume_db), db_to_linear(to_db), secs)
	if stop_after:
		tw.tween_callback(p.stop)
	_music_tweens[slot] = tw
