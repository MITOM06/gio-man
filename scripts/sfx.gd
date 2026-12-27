extends Node
## Âm thanh. Thiếu file thì im lặng, không báo lỗi. (autoload: Sfx)
##
## File đặt ở res://audio/<tên>.wav hoặc <tên>.ogg. Biến thể đặt <tên>1, <tên>2…
## (vd footstep1..3): gọi play("footstep") sẽ tự chọn ngẫu nhiên một biến thể.
## Nguồn và giấy phép từng file: licenses/audio-SOURCES.md.

## Danh sách tường minh (bản export không quét được thư mục gốc).
const NAMES := [
	"cannon", "splash", "hit", "coin", "ui", "sink",
	"sword_swing", "sword_clash", "sword_hit", "pistol", "reload",
	"hurt", "death", "stealth_kill", "alert", "footstep", "jump_land",
	"chest_open", "climb", "sail", "board", "thunder",
	"gull", "creak", "frog", "bell", "combat_bell", "whistle",
]
const MUSIC := ["music_sea", "music_combat", "music_town", "music_island", "music_dive", "music_shanty", "music_sea2"]
const EXTS := ["wav", "ogg"]
const MAX_VARIANTS := 4
const POOL := 12
const AMBIENCE_DB := -12.0
const MUSIC_DB := -16.0  ## nhạc nhỏ hơn hiệu ứng
const SILENT_DB := -60.0

var _streams := {}  # tên -> Array các AudioStream (1 phần tử nếu không có biến thể)
var _last := {}  # tên -> chỉ số biến thể vừa phát
var _players: Array = []
var _next := 0
var _ambience: AudioStreamPlayer
var _music_cache := {}
var _music_players: Array = []
var _music_tweens: Array = [null, null]
var _music_slot := 0
var _music_name := ""
var _song := false               # thuỷ thủ đang hát (CrewSong)
var listener := Vector3.ZERO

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
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = SILENT_DB
		add_child(m)
		_music_players.append(m)
	var ocean := _find("ocean")
	if ocean != null:
		_set_loop(ocean)
		_ambience = AudioStreamPlayer.new()
		_ambience.stream = ocean
		_ambience.volume_db = AMBIENCE_DB
		_ambience.bus = "SFX"
		add_child(_ambience)
		_ambience.finished.connect(_ambience.play)
		_ambience.play()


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


## Tên bản nhạc đang phát ("" nếu tắt).
func current_music() -> String:
	return _music_name


## Phát âm thanh; nếu có vị trí thì nhỏ dần theo khoảng cách tới người nghe. pitch: nhân thêm vào cao độ
## (vd tiếng dân la hét dùng lại tiếng kêu sẵn có nâng cao lên).
func play(sound: String, pos: Variant = null, vol_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(sound):
		return
	var v := vol_db
	if pos != null:
		var d: float = (pos as Vector3).distance_to(listener)
		if d > 900.0:
			return
		v -= d * 0.035
	var p := _take_player()
	p.stream = _pick(sound)
	p.volume_db = v
	p.pitch_scale = randf_range(0.9, 1.1) * pitch
	p.play()


## Phát nhạc nền lặp, chuyển mượt trong `fade` giây. Gọi lại cùng tên thì không
## làm gì; tên rỗng (hoặc không có file) thì tắt nhạc.
func music(track: String, fade := 1.5) -> void:
	if track == _music_name:
		return
	_music_name = track
	_fade(_music_slot, SILENT_DB, fade, true)
	var s: AudioStream = null if track == "" else _music_stream(track)
	if s == null:
		return
	_music_slot = 1 - _music_slot
	var p: AudioStreamPlayer = _music_players[_music_slot]
	_kill_tween(_music_slot)
	p.stream = s
	p.volume_db = SILENT_DB
	p.play()
	_fade(_music_slot, _music_level(), fade, false)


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


## Ưu tiên kênh đang rảnh để âm dài (chìm tàu…) không bị cắt ngang.
func _take_player() -> AudioStreamPlayer:
	for i in POOL:
		var p: AudioStreamPlayer = _players[(_next + i) % POOL]
		if not p.playing:
			_next = (_next + i + 1) % POOL
			return p
	var q: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % POOL
	return q


func _music_stream(track: String) -> AudioStream:
	if not _music_cache.has(track):
		var s := _find(track)
		if s != null:
			_set_loop(s)
		_music_cache[track] = s
	return _music_cache[track]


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
