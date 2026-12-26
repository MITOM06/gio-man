extends Node
## Âm nền theo vùng + chọn nhạc. Tạo trong world._ready (sau weather) và gọi setup(world).
##
## Mỗi khung hình tính "trọng số" từng vùng từ vị trí người nghe, chế độ chơi, giờ trong ngày và thời tiết,
## rồi pha mượt âm lượng các vòng lặp: thị trấn, rừng, đêm (dế), khoang tàu, dưới nước; sóng biển (của Sfx)
## to lên ở bãi biển, nhỏ đi trong đất liền / khoang / dưới nước. Thêm âm lẻ: hải âu, chuông cảng,
## gỗ tàu cọt kẹt, ếch kêu đêm. Nhạc: trận đánh / dưới nước / thị trấn / đảo hoang / ra khơi.

const LOOPS := {
	"town": "amb_town", "forest": "amb_forest", "night": "amb_night",
	"hold": "amb_hold", "underwater": "amb_underwater",
}
## Âm lượng tối đa (dB) của từng vòng lặp khi trọng số = 1.
const LOOP_DB := {"town": -10.0, "forest": -9.0, "night": -11.0, "hold": -6.0, "underwater": -4.0}
const SILENT := -60.0
const FADE := 1.6                 # giây để pha từ 0 lên 1
const COMBAT_HOLD := 8.0          # giữ nhạc trận đánh thêm vài giây sau khi hết địch

var world: Node
var _players := {}
var _w := {}                      # trọng số hiện tại từng vòng lặp (0..1)
var _ocean_db := -12.0
var _timers := {"gull": 3.0, "bell": 20.0, "creak": 4.0, "frog": 4.0}
var _combat_t := 0.0
var _music_t := 0.0
var _sea_track := ""
var _was_at_sea := false
## Ghi lại để kiểm thử: trọng số mục tiêu, nhạc đang chọn.
var debug := {}


func setup(w: Node) -> void:
	world = w
	for k: String in LOOPS:
		var s: AudioStream = Sfx.loop_stream(str(LOOPS[k]))
		if s == null:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = "SFX"
		p.volume_db = SILENT
		add_child(p)
		p.play()
		_players[k] = p
		_w[k] = 0.0


func _process(delta: float) -> void:
	if world == null:
		return
	var tgt := targets()
	var k := clampf(delta / FADE, 0.0, 1.0)
	for name: String in _players:
		var cur: float = _w.get(name, 0.0)
		cur = move_toward(cur, float(tgt.get(name, 0.0)), k)
		_w[name] = cur
		(_players[name] as AudioStreamPlayer).volume_db = SILENT if cur < 0.01 else float(LOOP_DB[name]) + linear_to_db(cur)
	_ocean_db = move_toward(_ocean_db, float(tgt["ocean_db"]), delta * 12.0)
	Sfx.set_ambience_db(_ocean_db)
	_one_shots(delta, tgt)
	_music_t -= delta
	if _music_t <= 0.0:
		_music_t = 0.5
		_pick_music(tgt)


## Trọng số mục tiêu của từng vùng (0..1) + âm lượng sóng biển. Công khai để kiểm thử.
func targets() -> Dictionary:
	var pos: Vector3 = world.call("focus_position")
	var ch: Node = world.get("character")
	var level := str(ch.get("level")) if ch != null and bool(ch.get("active")) else "helm"
	var on_ship: bool = ch != null and bool(ch.get("active")) and ch.get("ship") != null
	var under: bool = ch != null and bool(ch.get("active")) and bool(ch.get("underwater"))
	var hour := float(Game.day_time)
	var night := clampf(smoothstep(18.5, 20.0, hour) + 1.0 - smoothstep(4.5, 6.0, hour), 0.0, 1.0)
	var wet := clampf(maxf(float(Waves.rain), float(Waves.storm)), 0.0, 1.0)
	var calm := 1.0 - 0.65 * wet                       # mưa to / bão: âm nền nhỏ đi

	var t := {"town": 0.0, "forest": 0.0, "night": 0.0, "hold": 0.0, "underwater": 0.0, "ocean_db": -12.0, "zone": "sea"}
	if under:
		t["underwater"] = 1.0
		t["ocean_db"] = -40.0
		t["zone"] = "underwater"
		return t
	if level == "hold":
		t["hold"] = 1.0
		t["ocean_db"] = -24.0
		t["zone"] = "hold"
		return t

	var hs: Halls = world.get("halls")
	if hs != null and hs.sheltered():
		# Trong nhà dày tường: tiếng phố, tiếng sóng chỉ còn vọng nhẹ.
		t["town"] = 0.22 * lerpf(1.0, 0.35, night)
		t["ocean_db"] = -34.0
		t["zone"] = "town"
		return t

	var isl: Island = world.call("_island_at", pos)
	var ground: float = world.call("terrain_height", pos)
	var on_land := not on_ship and level != "swim" and isl != null and ground > -0.5
	# Thị trấn: gần quảng trường cảng (kể cả khi đứng trên tàu neo ở cầu tàu).
	var town := 0.0
	if isl != null and isl.has_port:
		var tc := isl.position + Vector3(isl.town_center.x, 0, isl.town_center.y)
		town = 1.0 - smoothstep(55.0, 190.0, Vector2(pos.x - tc.x, pos.z - tc.z).length())
	t["town"] = town * lerpf(1.0, 0.35, night) * calm
	if on_land:
		# Càng vào sâu trong đảo (đất cao) càng nhiều tiếng rừng, sóng biển càng nhỏ.
		var inland := clampf((ground - 2.5) / 7.0, 0.0, 1.0)
		t["forest"] = inland * (1.0 - town) * (1.0 - night) * calm
		t["night"] = maxf(inland, 0.35) * night * calm
		t["ocean_db"] = lerpf(-6.0, -24.0, maxf(inland, town * 0.4))   # bãi biển: sóng vỗ bờ to; trong phố nhỏ hơn
		t["zone"] = "town" if town > 0.5 else ("forest" if inland > 0.5 else "beach")
	else:
		t["night"] = 0.25 * night * calm if isl != null else 0.0
		t["ocean_db"] = -12.0 + 4.0 * wet
		t["zone"] = "deck" if on_ship or level == "helm" else ("swim" if level == "swim" else "sea")
		if town > 0.3:
			t["zone"] = "harbor"
	return t


func _one_shots(delta: float, tgt: Dictionary) -> void:
	var pos: Vector3 = world.call("focus_position")
	var zone := str(tgt["zone"])
	var hour := float(Game.day_time)
	var day := hour > 6.0 and hour < 19.0
	var wet := clampf(maxf(float(Waves.rain), float(Waves.storm)), 0.0, 1.0)
	for k: String in _timers:
		_timers[k] = float(_timers[k]) - delta
	# Hải âu: ban ngày, ở cảng / bãi biển / boong gần bờ; không bay khi bão.
	if float(_timers["gull"]) <= 0.0:
		_timers["gull"] = randf_range(5.0, 13.0)
		if day and wet < 0.6 and zone in ["harbor", "town", "beach", "deck"]:
			var near_land := zone != "deck" or world.call("_island_at", pos) != null
			if near_land:
				var a := randf() * TAU
				Sfx.play("gull", pos + Vector3(cos(a) * 30.0, 15.0, sin(a) * 30.0), -10.0)
	if float(_timers["bell"]) <= 0.0:
		_timers["bell"] = randf_range(35.0, 80.0)
		if zone in ["harbor", "town"]:
			Sfx.play("bell", pos + Vector3(60, 10, 0), -14.0)
	# Gỗ tàu cọt kẹt: trên tàu, trong khoang (bão thì dày và to hơn).
	if float(_timers["creak"]) <= 0.0:
		_timers["creak"] = randf_range(3.5, 9.0) * (1.0 - 0.5 * wet)
		if zone in ["deck", "hold", "harbor"]:
			var ch: Node = world.get("character")
			if zone != "harbor" or (ch != null and ch.get("ship") != null) or not bool(ch.get("active")):
				Sfx.play("creak", null, -16.0 + 6.0 * wet + (3.0 if zone == "hold" else 0.0))
	# Ếch kêu đêm trên đảo.
	if float(_timers["frog"]) <= 0.0:
		_timers["frog"] = randf_range(2.5, 7.0)
		if not day and wet < 0.5 and zone in ["forest", "beach", "town"]:
			var a2 := randf() * TAU
			Sfx.play("frog", pos + Vector3(cos(a2) * 14.0, 0, sin(a2) * 14.0), -12.0)


## Có địch đang đe doạ người chơi: tàu thù địch trong 400 m, lính đang đánh nhau gần, hoặc đang áp mạn.
func threatened() -> bool:
	if not (world.get("_boarding") as Dictionary).is_empty():
		return true
	var ship: Node = world.get("player_ship")
	var aboard: bool = bool(world.call("player_aboard"))
	if aboard and is_instance_valid(ship):
		var sp: Vector3 = (ship as Node3D).global_position
		for e_v in world.get("enemies"):
			if not is_instance_valid(e_v):
				continue
			var e: Ship = e_v
			if not e.is_target():
				continue
			var hostile := e.faction == "pirate"
			if e.faction == "navy":
				var ai: Node = e.get_meta("ai", null)
				hostile = Game.notoriety >= 0.25 or (ai != null and float(ai.get("aggro")) > 0.0)
			if hostile and e.global_position.distance_to(sp) < 400.0:
				return true
	var pos: Vector3 = world.call("focus_position")
	for c_v in world.get("combatants"):
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var f: Fighter = c_v
		if f.alive and f.team == "enemy" and f.state == "combat" and f.global_position.distance_to(pos) < 45.0:
			return true
	return false


func _pick_music(tgt: Dictionary) -> void:
	var zone := str(tgt["zone"])
	if bool(world.get("in_combat")) or threatened():
		_combat_t = COMBAT_HOLD
	else:
		_combat_t = maxf(0.0, _combat_t - 0.5)
	var track := ""
	if _combat_t > 0.0:
		track = "music_combat"
	elif zone == "underwater":
		track = "music_dive"
	elif zone in ["town", "harbor"]:
		track = "music_town"
	elif zone in ["forest", "beach"]:
		track = "music_island"
	else:
		# Ra khơi: mỗi chuyến chọn một bài; ban ngày có bài hát thuỷ thủ.
		var at_sea := true
		if not _was_at_sea or _sea_track == "":
			var hour := float(Game.day_time)
			var day := hour > 6.0 and hour < 19.0
			var pool := ["music_sea", "music_sea2"] + (["music_shanty"] if day else [])
			_sea_track = str(pool[randi() % pool.size()])
		_was_at_sea = at_sea
		track = _sea_track
	if track != _sea_track:
		_was_at_sea = false
	debug = {"zone": zone, "music": track}
	Sfx.music(track)
