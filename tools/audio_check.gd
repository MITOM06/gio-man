extends Node
## Kiểm tra âm thanh bằng số (không cần nghe).
## Chạy: godot --headless res://tools/audio_check.tscn   (phải chạy dạng scene để có autoload Sfx)

var _fail := 0


func _ready() -> void:
	var names: Array = []
	for n: String in Sfx.NAMES:
		var found := false
		if _path(n) != "":
			names.append(n)
			found = true
		for i in range(1, Sfx.MAX_VARIANTS + 1):
			if _path(n + str(i)) != "":
				names.append(n + str(i))
				found = true
		if not found:
			_bad("THIẾU file cho '%s'" % n)
		elif not Sfx._streams.has(n):
			_bad("Sfx không nạp '%s'" % n)
	names.append("ocean")
	names.append_array(Sfx.MUSIC)
	var total := 0.0
	for n: String in names:
		var path := _path(n)
		if path == "":
			_bad("THIẾU file cho '%s'" % n)
			continue
		var s := load(path) as AudioStream
		if s == null:
			_bad("không nạp được %s" % path)
			continue
		var length := s.get_length()
		total += length
		var extra := ""
		if s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			extra = "%d Hz %s loop_mode=%d" % [w.mix_rate, "stereo" if w.stereo else "mono", w.loop_mode]
		elif s is AudioStreamOggVorbis:
			extra = "loop=%s" % (s as AudioStreamOggVorbis).loop
		print("OK  %-14s %-28s %-20s %7.2f s  %s" % [n, path, s.get_class(), length, extra])
		if length <= 0.0:
			_bad("'%s' dài 0 s" % n)
	print("Tổng: %d stream, %.1f s" % [names.size(), total])

	# Vòng lặp sóng biển.
	if Sfx._ambience == null or not Sfx._ambience.playing:
		_bad("sóng biển không phát")
	else:
		var o := Sfx._ambience.stream as AudioStreamWAV
		if o != null:
			print("ocean: loop_mode=%d loop_end=%d (%.2f s)" % [o.loop_mode, o.loop_end, o.loop_end / float(o.mix_rate)])
			if o.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				_bad("ocean chưa bật lặp")

	# play(): tên có/không có, có vị trí, footstep phải đổi biến thể.
	Sfx.play("khong_ton_tai")
	Sfx.play("cannon", Vector3(10, 0, 0), -3.0)
	Sfx.play("cannon", Vector3(5000, 0, 0))
	var seen := {}
	for i in 12:
		Sfx.play("footstep")
		seen[Sfx._last.get("footstep", -1)] = true
	print("play: footstep dùng %d biến thể; kênh đang phát = %d" % [seen.size(), _playing()])
	if seen.size() < 2:
		_bad("footstep không đổi biến thể")
	for n: String in Sfx.NAMES:
		Sfx.play(n)

	# music(): chuyển mượt, gọi lại cùng tên, tắt.
	Sfx.music("music_sea", 0.3)
	var first: AudioStreamPlayer = Sfx._music_players[Sfx._music_slot]
	Sfx.music("music_sea", 0.3)
	if Sfx._music_players[Sfx._music_slot] != first:
		_bad("gọi lại cùng tên nhạc lại đổi kênh")
	await get_tree().create_timer(0.6).timeout
	print("music_sea: playing=%s vol=%.1f dB (đích %.1f)" % [first.playing, first.volume_db, Sfx.MUSIC_DB])
	if not first.playing or absf(first.volume_db - Sfx.MUSIC_DB) > 0.5:
		_bad("music_sea không lên đúng âm lượng")
	Sfx.music("music_combat", 0.3)
	var second: AudioStreamPlayer = Sfx._music_players[Sfx._music_slot]
	await get_tree().create_timer(0.15).timeout
	print("đang chuyển: cũ %.1f dB, mới %.1f dB" % [first.volume_db, second.volume_db])
	if not (first.playing and second.playing):
		_bad("không có giai đoạn hai bản cùng phát khi chuyển nhạc")
	await get_tree().create_timer(0.5).timeout
	print("music_combat: cũ playing=%s | mới playing=%s vol=%.1f dB" % [first.playing, second.playing, second.volume_db])
	if first.playing or not second.playing or absf(second.volume_db - Sfx.MUSIC_DB) > 0.5:
		_bad("chuyển nhạc sai trạng thái")
	Sfx.music("music_town", 0.0)
	var third: AudioStreamPlayer = Sfx._music_players[Sfx._music_slot]
	if second.playing or not third.playing or absf(third.volume_db - Sfx.MUSIC_DB) > 0.5:
		_bad("chuyển nhạc tức thì (fade 0) sai")
	Sfx.music("", 0.2)
	await get_tree().create_timer(0.4).timeout
	print("tắt nhạc: playing=%s/%s" % [first.playing, second.playing])
	if first.playing or second.playing:
		_bad("music(\"\") không tắt nhạc")
	Sfx.music("khong_co_ban_nay")
	if first.playing or second.playing:
		_bad("tên nhạc không tồn tại mà vẫn phát")

	# Dừng mọi kênh trước khi thoát để Godot không báo "resources still in use".
	for p: AudioStreamPlayer in Sfx._players:
		p.stop()
	if Sfx._ambience != null:
		Sfx._ambience.stop()
	await get_tree().create_timer(0.2).timeout
	print("KẾT QUẢ: %s (%d lỗi)" % ["PASS" if _fail == 0 else "FAIL", _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _path(n: String) -> String:
	for ext: String in Sfx.EXTS:
		var p := "res://audio/%s.%s" % [n, ext]
		if ResourceLoader.exists(p):
			return p
	return ""


func _playing() -> int:
	var c := 0
	for p: AudioStreamPlayer in Sfx._players:
		if p.playing:
			c += 1
	return c


func _bad(msg: String) -> void:
	_fail += 1
	printerr("LỖI: " + msg)
	print("LỖI: " + msg)
