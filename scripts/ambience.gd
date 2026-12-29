extends Node
## Âm nền theo vùng + chọn nhạc. Tạo trong world._ready (sau weather) và gọi setup(world).
##
## Mỗi khung hình tính "trọng số" từng vùng từ vị trí người nghe, chế độ chơi, giờ trong ngày và thời tiết,
## rồi pha mượt âm lượng các vòng lặp: thị trấn, rừng, đêm (dế), khoang tàu, dưới nước; sóng biển (của Sfx)
## to lên ở bãi biển, nhỏ đi trong đất liền / khoang / dưới nước. Thêm âm lẻ: hải âu, chuông cảng,
## gỗ tàu cọt kẹt, ếch kêu đêm, chó, gà, ngựa, chuông nhà thờ, tiếng cười cụng ly trong quán.
##
## Nhạc: mỗi tình huống một nhóm bài (TRACKS), xáo thứ tự, hết bài thì nghỉ một quãng cho nghe biển rồi mới sang bài khác.
## Trận đánh thì không nghỉ; gay go (tàu mình sắp chìm, bị vây) lên bài cao trào, gặp tàu trùm có bài riêng.

const LOOPS := {
	"town": "amb_town", "forest": "amb_forest", "night": "amb_night",
	"hold": "amb_hold", "underwater": "amb_underwater",
	"market": "amb_market", "tavern": "amb_tavern", "fire": "amb_fire", "rain_in": "amb_rain_in",
	"rough": "amb_rough", "harbor": "amb_harbor", "cave": "amb_cave",
}
## Âm lượng tối đa (dB) của từng vòng lặp khi trọng số = 1.
const LOOP_DB := {"town": -10.0, "forest": -9.0, "night": -11.0, "hold": -6.0, "underwater": -4.0,
	"market": -9.0, "tavern": -7.0, "fire": -12.0, "rain_in": -7.0, "rough": -7.0, "harbor": -8.0, "cave": -6.0}
## AR3 (29/12): vòng chợ và quán chỉ dài chừng 10 giây, nghe một lúc là nhận ra tiếng rao lặp lại đúng nhịp. Mỗi vòng này có hai máy phát
## thay nhau: mỗi lượt vào ở một chỗ ngẫu nhiên trong bản ghi, chệch cao độ một chút, kêu vài giây rồi gối sang máy kia; âm lượng cũng lên xuống
## chậm như đám đông lúc ồn lúc lắng. Không còn chu kỳ cố định, chỉ thêm một máy phát mỗi vòng.
const MIXED := ["market", "tavern"]
const STALL := ["clink", "clink", "laugh", "laugh", "hen", "hen", "goat", "horse", "barrel", "wheel", "paper", "dog"]
const MIX_T := Vector2(4.5, 8.5)  # mỗi lượt kêu chừng này giây
const MIX_X := 2.2                # giây hai máy gối nhau
const SILENT := -60.0
const FADE := 1.6                 # giây để pha từ 0 lên 1
const COMBAT_HOLD := 8.0          # giữ nhạc trận đánh thêm vài giây sau khi hết địch
const PEAK_HOLD := 14.0           # bài cao trào đã lên thì giữ ít nhất từng này, không nhảy qua nhảy lại
const SNEAK_HOLD := 10.0          # đứng dậy rồi vẫn giữ nhạc rón rén một lúc
const VICTORY_T := 42.0           # nhạc thắng trận vang chừng này rồi nhỏ dần
const TRACKS := {
	"sea": ["music_sea", "music_sea2", "music_sea3", "music_sea4", "music_shanty"],
	"combat": ["music_combat", "music_combat2", "music_combat3"],
	"climax": ["music_climax"], "boss": ["music_boss"], "board": ["music_board"],
	"storm": ["music_storm"], "stealth": ["music_stealth", "music_stealth2"], "victory": ["music_victory"],
	"town": ["music_town", "music_town2"], "tavern": ["music_tavern"], "island": ["music_island"], "dive": ["music_dive"],
}
const FIGHT := ["combat", "climax", "boss", "board"]
## Nghỉ giữa hai bài (giây). Không ghi: không nghỉ.
const REST := {"sea": Vector2(35.0, 80.0), "town": Vector2(30.0, 70.0), "island": Vector2(45.0, 100.0), "dive": Vector2(25.0, 60.0),
	"tavern": Vector2(8.0, 20.0), "stealth": Vector2(12.0, 30.0), "storm": Vector2(20.0, 40.0)}
const TAIL := 3.0                 # còn chừng này giây thì chuyển, hai bài gối nhau
const FADES := {"combat": 1.0, "climax": 0.8, "boss": 0.8, "board": 0.6, "victory": 0.8, "sea": 4.0, "island": 3.0, "stealth": 2.5}

var world: Node
var _players := {}
var _w := {}                      # trọng số hiện tại từng vòng lặp (0..1)
var _mix := {}                    # vòng ghép -> {b: máy thứ hai, t: giây còn lại của lượt, on_b, x: 0..1 đang nghiêng về máy thứ hai, ph: pha âm lượng}
var _ocean_db := -12.0
var _timers := {"gull": 3.0, "bell": 20.0, "creak": 4.0, "frog": 4.0, "beast": 6.0, "tavern": 4.0, "flap": 8.0, "wheel": 0.0, "whale": 25.0, "stall": 3.0}
var _combat_t := 0.0
var _music_t := 0.0
var _cat := ""                    # nhóm nhạc đang dùng
var _track := ""
var _bags := {}                   # nhóm -> các bài chưa phát trong lượt này
var _last_of := {}                # nhóm -> bài vừa phát
var _rest_t := 0.0                # > 0: đang nghỉ, chỉ nghe biển
var _peak_t := 0.0
var _peak := ""
var _victory_t := 0.0
var _sneak_t := 0.0
var _wins := -1                   # Game.sunk_count lúc vào trận
var _muffle := 0.0
var _rudder := 0.0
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
		if k in MIXED:
			var b := AudioStreamPlayer.new()
			b.stream = s
			b.bus = "SFX"
			b.volume_db = SILENT
			add_child(b)
			b.play(s.get_length() * 0.5)
			_mix[k] = {"b": b, "t": randf_range(MIX_T.x, MIX_T.y), "on_b": false, "x": 0.0, "ph": randf() * TAU}


func _process(delta: float) -> void:
	if world == null:
		return
	var tgt := targets()
	var k := clampf(delta / FADE, 0.0, 1.0)
	for name: String in _players:
		var cur: float = _w.get(name, 0.0)
		cur = move_toward(cur, float(tgt.get(name, 0.0)), k)
		_w[name] = cur
		var db := SILENT if cur < 0.01 else float(LOOP_DB[name]) + linear_to_db(cur)
		if cur >= 0.01 and _mix.has(name):
			_blend(name, db, delta)
			continue
		(_players[name] as AudioStreamPlayer).volume_db = db
		if _mix.has(name):
			(_mix[name]["b"] as AudioStreamPlayer).volume_db = SILENT
	_ocean_db = move_toward(_ocean_db, float(tgt["ocean_db"]), delta * 12.0)
	Sfx.set_ambience_db(_ocean_db)
	_muffle = move_toward(_muffle, float(tgt.get("muffle", 0.0)), delta * 1.6)
	Sfx.set_muffle(_muffle)
	_one_shots(delta, tgt)
	_music_t -= delta
	if _music_t <= 0.0:
		_music_t = 0.5
		_pick_music(tgt)


## Ghép hai máy của một vòng ngắn (xem MIXED): hết lượt thì máy đang im vào ở chỗ khác hẳn trong bản ghi rồi gối dần sang.
func _blend(name: String, db: float, delta: float) -> void:
	var m: Dictionary = _mix[name]
	var a: AudioStreamPlayer = _players[name]
	var b: AudioStreamPlayer = m["b"]
	m["t"] = float(m["t"]) - delta
	if float(m["t"]) <= 0.0:
		m["t"] = randf_range(MIX_T.x, MIX_T.y)
		m["on_b"] = not bool(m["on_b"])
		var into := b if bool(m["on_b"]) else a
		var from := a if bool(m["on_b"]) else b
		var len := into.stream.get_length()
		into.pitch_scale = randf_range(0.95, 1.05)
		into.play(fposmod(from.get_playback_position() + len * randf_range(0.25, 0.75), maxf(len, 0.1)))
	m["x"] = move_toward(float(m["x"]), 1.0 if bool(m["on_b"]) else 0.0, delta / MIX_X)
	m["ph"] = float(m["ph"]) + delta
	var ph := float(m["ph"])
	db += -2.0 + 1.3 * sin(ph * 0.23) + 0.9 * sin(ph * 0.61 + 1.0)
	var x := float(m["x"]) * PI * 0.5
	a.volume_db = maxf(SILENT, db + linear_to_db(maxf(cos(x), 0.001)))
	b.volume_db = maxf(SILENT, db + linear_to_db(maxf(sin(x), 0.001)))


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

	var t := {"town": 0.0, "forest": 0.0, "night": 0.0, "hold": 0.0, "underwater": 0.0, "ocean_db": -12.0, "zone": "sea", "muffle": 0.0,
		"market": 0.0, "tavern": 0.0, "fire": 0.0, "rain_in": 0.0, "rough": 0.0, "harbor": 0.0, "cave": 0.0}
	var rain := clampf(float(Waves.rain), 0.0, 1.0)
	if under:
		t["underwater"] = 1.0
		t["ocean_db"] = -40.0
		t["zone"] = "underwater"
		t["muffle"] = 1.0
		return t
	if level == "hold":
		t["hold"] = 1.0
		t["ocean_db"] = -24.0
		t["zone"] = "hold"
		t["muffle"] = 0.65
		t["rain_in"] = rain
		t["rough"] = 0.4 * smoothstep(0.3, 0.9, float(Waves.storm))
		return t

	var hs: Halls = world.get("halls")
	if hs != null and hs.sheltered():
		# Trong nhà dày tường: tiếng phố, tiếng sóng chỉ còn vọng nhẹ.
		t["town"] = 0.22 * lerpf(1.0, 0.35, night)
		t["ocean_db"] = -34.0
		t["zone"] = "town"
		t["muffle"] = 0.45
		t["rain_in"] = rain
		if not hs.inn.here.is_empty():
			t["tavern"] = lerpf(0.7, 1.0, night)
			t["town"] = 0.0
			t["zone"] = "tavern"
		if hs.inside.is_empty():
			t["fire"] = 0.7                  # nhà dân, quán rượu: bếp lửa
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
	if on_land and isl.has_port:
		var mc := isl.position + Vector3(isl.town_center.x, 0, isl.town_center.y)
		t["market"] = (1.0 - smoothstep(14.0, 48.0, Vector2(pos.x - mc.x, pos.z - mc.z).length())) * (1.0 - night) * calm
	for c_v in get_tree().get_nodes_in_group("smuggler_cave"):
		if (c_v as Node3D).global_position.distance_to(pos) < 120.0 and bool(c_v.call("inside", pos)):
			t["cave"] = 1.0
			t["ocean_db"] = -22.0
			t["muffle"] = 0.4
			t["zone"] = "cave"
			return t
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
		t["rough"] = smoothstep(0.25, 0.8, float(Waves.storm))
		t["harbor"] = town * calm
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
				Sfx.play("gull", pos + Vector3(cos(a) * 30.0, 15.0, sin(a) * 30.0), -7.0)
	if float(_timers["bell"]) <= 0.0:
		_timers["bell"] = randf_range(35.0, 80.0)
		if zone in ["harbor", "town"]:
			Sfx.play("church_bell" if zone == "town" and randf() < 0.4 else "bell", pos + Vector3(60, 10, 0), -9.0)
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
			Sfx.play("frog", pos + Vector3(cos(a2) * 14.0, 0, sin(a2) * 14.0), -8.0)
	# Con vật trong phố: gà gáy lúc rạng sáng, chó sủa cả ngày lẫn đêm, gà mái, ngựa ban ngày.
	if float(_timers["beast"]) <= 0.0:
		_timers["beast"] = randf_range(7.0, 20.0)
		if zone == "town" and wet < 0.6 and float(tgt["muffle"]) <= 0.0:
			var a3 := randf() * TAU
			var at := pos + Vector3(cos(a3), 0, sin(a3)) * randf_range(18.0, 42.0)
			var pick: String = "rooster" if hour > 4.5 and hour < 8.0 else ("dog" if not day else ["dog", "hen", "hen", "horse"][randi() % 4])
			Sfx.play(pick, at, -9.0)
	# Tiếng lẻ rải quanh sạp hàng: chạm cốc chén, cười, gia cầm trong lồng, dê, thùng gỗ, xe cút kít.
	if float(_timers["stall"]) <= 0.0:
		_timers["stall"] = randf_range(1.8, 6.5)
		if float(tgt["market"]) > 0.25:
			var a5 := randf() * TAU
			Sfx.play(STALL[randi() % STALL.size()], pos + Vector3(cos(a5), 0.1, sin(a5)) * randf_range(7.0, 22.0), randf_range(-19.0, -13.0), randf_range(0.92, 1.08))
	if float(_timers["tavern"]) <= 0.0:
		_timers["tavern"] = randf_range(3.0, 9.0)
		if zone == "tavern":
			var a4 := randf() * TAU
			Sfx.play(["clink", "clink", "laugh", "cheer"][randi() % 4], pos + Vector3(cos(a4) * 6.0, 0, sin(a4) * 6.0), -11.0)
	# Buồm phồng lật phật khi có gió, bánh lái cót két khi bẻ lái.
	var ps: Ship = world.get("player_ship")
	if is_instance_valid(ps) and zone in ["deck", "harbor"]:
		if float(_timers["flap"]) <= 0.0:
			_timers["flap"] = randf_range(5.0, 14.0) / (0.6 + float(Waves.wind))
			if ps.sail_level > 0 and not ps.sinking:
				Sfx.play("sail", ps.global_position + Vector3(0, 12, 0), -9.0 + 5.0 * clampf(float(Waves.wind), 0.0, 1.0))
		var turn := absf(ps.rudder - _rudder)
		_rudder = move_toward(_rudder, ps.rudder, delta * 1.5)
		if turn > 0.45 and float(_timers["wheel"]) <= 0.0:
			_timers["wheel"] = 2.6
			Sfx.play("wheel", null, -15.0)
	if float(_timers["whale"]) <= 0.0:
		_timers["whale"] = randf_range(30.0, 75.0)
		if zone == "underwater":
			Sfx.play("whale_call", pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 90.0, -6.0)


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
			var hostile := Bounty.foe(e)
			if e.faction == "navy" and not hostile:
				var ai: Node = e.get_meta("ai", null)
				hostile = ai != null and float(ai.get("aggro")) > 0.0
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


## Tàu trùm (chiến hạm huyền thoại, tàu tướng) đang ở gần.
func _boss_near(sp: Vector3) -> bool:
	for e_v in world.get("enemies"):
		if is_instance_valid(e_v) and ((e_v as Ship).has_meta("legend") or (e_v as Ship).has_meta("general")) and (e_v as Ship).is_target() \
				and (e_v as Ship).global_position.distance_to(sp) < 500.0:
			return true
	return false


## Trận gay go: tàu mình còn dưới 35% máu, mình còn dưới 30%, hoặc bị từ ba tàu vây.
func _desperate(aboard: bool) -> bool:
	var ship: Ship = world.get("player_ship")
	var ch: Node = world.get("character")
	if ch != null and bool(ch.get("active")) and float(ch.get("hp")) < 0.3 * float(ch.get("max_hp")):
		return true
	if not aboard or not is_instance_valid(ship):
		return false
	if ship.hp < ship.max_hp * 0.35:
		return true
	var n := 0
	for e_v in world.get("enemies"):
		if is_instance_valid(e_v) and (e_v as Ship).is_target() and (e_v as Ship).faction in ["pirate", "navy"] \
				and (e_v as Ship).global_position.distance_to(ship.global_position) < 350.0:
			n += 1
	return n >= 3


## Nhóm nhạc hợp với lúc này. Công khai để kiểm thử.
func wanted(tgt: Dictionary) -> String:
	var zone := str(tgt["zone"])
	if _combat_t > 0.0:
		var aboard: bool = bool(world.call("player_aboard"))
		var now := "combat"
		if not (world.get("_boarding") as Dictionary).is_empty():
			now = "board"
		if aboard and is_instance_valid(world.get("player_ship")) and _boss_near((world.get("player_ship") as Node3D).global_position):
			now = "boss"
		elif _desperate(aboard):
			now = "climax"
		if now in ["climax", "boss"]:
			_peak = now
			_peak_t = PEAK_HOLD
		return _peak if _peak_t > 0.0 else now
	if _victory_t > 0.0:
		return "victory"
	if zone == "underwater":
		return "dive"
	if zone == "tavern":
		return "tavern"
	var hs: Halls = world.get("halls")
	var ch: Node = world.get("character")
	var on_foot: bool = ch != null and bool(ch.get("active")) and ch.get("ship") == null
	if hs != null and not hs.homes.here.is_empty() or on_foot and bool(ch.get("crouching")) and _foe_near(ch, 40.0):
		_sneak_t = SNEAK_HOLD
	if _sneak_t > 0.0 and on_foot:
		return "stealth"
	if zone in ["town", "harbor"]:
		return "town"
	if zone in ["forest", "beach", "cave"]:
		return "island"
	return "storm" if float(Waves.storm) > 0.55 else "sea"


func _foe_near(ch: Node3D, r: float) -> bool:
	for c_v in world.get("combatants"):
		if is_instance_valid(c_v) and c_v is Fighter and (c_v as Fighter).alive and (c_v as Fighter).team == "enemy" \
				and (c_v as Fighter).global_position.distance_to(ch.global_position) < r:
			return true
	return false


func _pick_music(tgt: Dictionary) -> void:
	if bool(world.get("in_combat")) or threatened():
		if _combat_t <= 0.0:
			_wins = int(Game.sunk_count)
			_victory_t = 0.0
		_combat_t = COMBAT_HOLD
	elif _combat_t > 0.0:
		_combat_t = maxf(0.0, _combat_t - 0.5)
		if _combat_t <= 0.0 and int(Game.sunk_count) > _wins and not bool(world.get("_dead")):
			_victory_t = VICTORY_T
	_peak_t = maxf(0.0, _peak_t - 0.5)
	_victory_t = maxf(0.0, _victory_t - 0.5)
	_sneak_t = maxf(0.0, _sneak_t - 0.5)
	_rest_t = maxf(0.0, _rest_t - 0.5)
	var cat := wanted(tgt)
	var ended := _track != "" and Sfx.current_music() == _track and Sfx.music_left() < TAIL
	if cat != _cat:
		var fought := _cat in FIGHT or _cat == "victory"
		_cat = cat
		_rest_t = 0.0
		if fought and cat in ["sea", "island", "town"]:
			_rest_t = randf_range(10.0, 20.0)      # vừa yên tiếng súng: để nghe sóng một lúc
			_track = ""
		else:
			_track = _next(cat)
	elif ended:
		var r: Vector2 = REST.get(cat, Vector2.ZERO)
		if r.y > 0.0:
			_rest_t = randf_range(r.x, r.y)
			_track = ""
		else:
			_track = _next(cat)
	elif _track == "" and _rest_t <= 0.0:
		_track = _next(cat)
	debug = {"zone": str(tgt["zone"]), "music": _track, "cat": cat, "rest": _rest_t}
	# Nhóm chỉ có một bài và không nghỉ thì cho lặp.
	Sfx.music(_track, float(FADES.get(cat, 2.0)) if _track != "" else TAIL, (TRACKS[cat] as Array).size() == 1 and not REST.has(cat))


## Bài kế trong nhóm: xáo cả lượt rồi mới lặp, không phát lại ngay bài vừa xong. Bài hát thuỷ thủ chỉ ban ngày.
func _next(cat: String) -> String:
	var bag: Array = _bags.get(cat, [])
	if bag.is_empty():
		bag = (TRACKS[cat] as Array).duplicate()
		bag.shuffle()
		if bag.size() > 1 and bag[0] == _last_of.get(cat, ""):
			bag.append(bag.pop_front())
	var t := str(bag.pop_front())
	var hour := float(Game.day_time)
	if t == "music_shanty" and (hour < 6.0 or hour > 19.0):
		_bags[cat] = bag
		return _next(cat)
	_bags[cat] = bag
	_last_of[cat] = t
	return t
