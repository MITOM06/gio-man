extends RefCounted
## GM_SCENE=ahtau. GM_PART=gun,helm,arc,ram,blow,stray,aim,deck (trống = cả tám). In "AHTAU OK" / "AHTAU FAIL [...]".
## AH1 tầm bắn gần, AH2 đâm nhau, AH3 mảnh nổ, AH4 đạn lạc vào tàu đã chiếm, AH5 tự chọn mục tiêu, AH6 bấm F trên boong.
## GM_SHOT=<png> (chạy -w): chụp thêm ảnh ở từng phần.

const DISTS := [12.0, 20.0, 35.0, 80.0, 200.0]
const HERE := Vector3(600, 0, -1200)

static var _bad: Array = []
static var _w: Node


static func _ok(c: bool, tag: String) -> void:
	print("AHTAU ", tag, " ok=", c)  # no-tr
	if not c:
		_bad.append(tag)


static func _want(p: String) -> bool:
	var only := OS.get_environment("GM_PART")
	return only == "" or p in only.split(",")


## Theo dõi mọi viên đạn: có lọt vào thân tàu mình không, rơi xuống nước ở đâu.
class Tracker extends Node:
	var own: Ship
	var last := {}             # id -> vị trí cuối
	var splash: Array = []     # chỗ đạn mất
	var inside := 0
	var seen := 0

	func _physics_process(_d: float) -> void:
		var now := {}
		for n: Node in get_parent().get_children():
			if n.get_script() == Ship.Cannonball and not n.is_queued_for_deletion():
				var p := (n as Node3D).global_position
				now[n.get_instance_id()] = p
				if not last.has(n.get_instance_id()):
					seen += 1
				if is_instance_valid(own) and n.get("shooter") == own:
					var l := own.visual.to_local(p)
					var t := ShipLayout.t_of(own.prof, l.z)
					if absf(l.z) < own.half_len and l.y > ShipBuilder.keel_y(own.prof, t) and l.y < ShipBuilder.deck_y(own.prof, t) \
							and absf(l.x) < ShipBuilder.half_breadth(own.prof, t, l.y) - 0.05:
						inside += 1
		for id: int in last:
			if not now.has(id):
				splash.append(last[id])
		last = now


static func _clear() -> void:
	for e_v: Variant in (_w.enemies as Array).duplicate():
		if is_instance_valid(e_v):
			for c_v: Variant in (e_v as Ship).crew:
				_w.combatants.erase(c_v)
			(e_v as Node).queue_free()
	_w.enemies.clear()


static func _reset(id: String) -> Ship:
	await _w._b2_reset(id)
	var s: Ship = _w.player_ship
	s.global_position = HERE
	s.rotation.y = 0.0
	s.max_hp = 50000.0
	s.hp = 50000.0
	_w._mate_hold_fire = true
	_w._force_alarm = true
	_w._update_alarm()
	await _w._wait(0.3)
	for k in 80:          # cửa pháo mở xong mới bắn được
		if s.ports == null or s.ports.ready():
			break
		await _w._wait(0.1)
	return s


## Tàu đứng yên, máu nhiều, không tự lái, không bắn.
static func _foe(tier: int, at: Vector3, yaw := 0.0, fac := "pirate", nat := "") -> Ship:
	_w.spawn_tier = tier
	var e: Ship = _w._spawn_enemy(true, fac, null, nat)
	_w.spawn_tier = -1
	e.global_position = at
	e.rotation.y = yaw
	e.speed = 0.0
	e.sail_level = 0
	e.anchored = true
	e.max_hp = 50000.0
	e.hp = 50000.0
	(e.get_meta("ai") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	return e


static func _reload(s: Ship) -> void:
	for side in 2:
		for i in s.gun_side.size():
			s.gun_broken[side][i] = false
			s.gun_loaded[side][i] = true


static func run(w: Node) -> void:
	_w = w
	_bad = []
	w.foe_grapple = false
	w._general_t = 1e9
	w._sea_t = 1e9
	w._spawn_t = 1e9
	w.weather.call("set_state", "clear", true)
	w.daynight.call("set_hour", 13.0)
	for p: String in ["gun", "helm", "arc", "ram", "blow", "stray", "aim", "deck"]:
		if _want(p):
			match p:
				"gun": await _gun()
				"helm": await _helm()
				"arc": await _arc()
				"ram": await _ram()
				"blow": await _blow()
				"stray": await _stray()
				"aim": await _aim()
				"deck": await _deck()
	print("AHTAU OK" if _bad.is_empty() else "AHTAU FAIL " + str(_bad))  # no-tr


# ---------- AH1: đứng khẩu pháo ----------

static func _gun() -> void:
	var ch: PlayerCharacter = _w.character
	for id: String in ["long_vuong", "thuyen_chai"]:
		var s := await _reset(id)
		var levels := {}
		for i in s.gun_side.size():
			var lv: int = _w._gun_level(1, i)
			if not levels.has(lv) or absf(_w._gun_muzzle(1, i).z) < absf(_w._gun_muzzle(1, levels[lv]).z):
				levels[lv] = i
		for d: float in DISTS:
			for lv: int in levels:
				var g: int = levels[lv]
				_clear()
				var e := _foe(0, s.global_position + Vector3(d, 0, _w._gun_muzzle(1, g).z))
				await _w._wait(0.4)
				ch.max_hp = 99999.0
				ch.hp = 99999.0
				_reload(s)
				_w._enter_deck(_w._gun_spot(1, g, 2.45), -PI * 0.5)
				ch.level = "deck" if lv == 0 else "hold"
				_w.man_gun(Vector2i(1, g))
				for k in 3:
					await _w.get_tree().process_frame
				if d == 12.0 or d == 35.0:
					await _w._shot("phao_%s_%d_tang%d" % [id, int(d), lv])
				var hp0 := e.hp
				var fired: bool = _w.gun_fire()
				await _w._wait(0.6 + d / 60.0)
				_ok(fired and e.hp < hp0, "phao_%s_%dm_tang%d_ke_san_la_trung" % [id, int(d), lv])
				# Bắn được xa hơn và gần hơn chỗ địch: chuột còn chỉnh được cả hai phía.
				if d == 35.0:
					ch.cam_pitch = -9.0
					await _w.get_tree().process_frame
					var near: float = _w._gun_range()
					ch.cam_pitch = 9.0
					await _w.get_tree().process_frame
					var far: float = _w._gun_range()
					print("AHTAU tam ", id, " tang", lv, " gan=", snappedf(near, 0.1), " xa=", snappedf(far, 0.1))  # no-tr
					_ok(near <= 16.0 and far >= 290.0, "phao_%s_tang%d_tam_%d_%d" % [id, lv, int(near), int(far)])
				_w.leave_gun()
		_clear()


# ---------- AH1: ngắm tay loạt mạn khi cầm lái ----------

static func _helm() -> void:
	for id: String in ["long_vuong", "thuyen_chai"]:
		var s := await _reset(id)
		var tr := Tracker.new()
		tr.own = s
		_w.add_child(tr)
		var need := 4 if id == "long_vuong" else 1
		var cases: Array = []
		for d: float in DISTS:
			cases.append([d, 0.0, "%dm" % int(d)])
		if id == "long_vuong":
			cases.append([14.0, -20.0, "14m_lech_mui"])
			cases.append([14.0, 18.0, "14m_lech_duoi"])
		for c: Array in cases:
			_clear()
			var e := _foe(0, s.global_position + Vector3(c[0], 0, c[1]))
			await _w._wait(0.4)
			_w._enter_sail()
			_w.cam_yaw = -PI * 0.5
			var hits := [0]
			e.damaged.connect(func(_s: Ship, _a: float) -> void: hits[0] += 1)
			# Ngắm tay: giữ chuột phải, kéo camera tìm chỗ vòng ngắm trùng tàu địch.
			Input.action_press("aim")
			var best := 1e9
			var bp := 0.0
			for yaw_k in 11:
				for k in 124:
					_w.cam_yaw = -PI * 0.5 + (yaw_k - 5) * 0.09
					_w.cam_pitch = 0.02 + k * 0.01
					_w._update_cannon_aim()
					var q: Variant = _w._aim_point
					if q == null:
						continue
					var off := ((q as Vector3) - e.global_position) * Vector3(1, 0, 1)
					if off.length() < best:
						best = off.length()
						bp = _w.cam_pitch
						s.set_meta("t_yaw", _w.cam_yaw)
			_w.cam_yaw = s.get_meta("t_yaw", -PI * 0.5)
			_w.cam_pitch = bp
			_w._update_cannon_aim()
			if OS.get_environment("GM_SHOT") != "" and (float(c[0]) == 12.0 or float(c[0]) == 35.0):
				await _w._wait(1.2)      # camera lướt tới chỗ ngắm
				await _w._shot("lai_%s_%d" % [id, int(c[0])])
			# Tàu hai khẩu bắn xa thì loạt đầu có thể tản hết ra ngoài: cho tối đa ba loạt.
			for salvo in 3:
				_w._update_cannon_aim()
				_reload(s)
				_w._player_fire(1)
				await _w._wait(2.4 + float(c[0]) / 60.0)
				if hits[0] > 0 or float(c[0]) < 30.0:
					break
			Input.action_release("aim")
			_w._aim_point = null
			print("AHTAU lai ", id, " ", c[2], " vong ngam cach dich ", snappedf(best, 0.1), " m, trung ", hits[0], "/", s.gun_side.size())  # no-tr
			# Địch nằm lệch hẳn về mũi / đuôi tàu ba tầng thì chỉ chừng năm khẩu đối diện nó.
			var least := need if absf(c[1]) < 1.0 else 3
			_ok((best < 5.0 or least < need) and int(hits[0]) >= least, "lai_%s_%s_ngam_tay_trung" % [id, c[2]])
			# Không ngắm tay: tự nhắm.
			hits[0] = 0
			_reload(s)
			_w.cam_yaw = -PI * 0.5
			_w._player_fire(1)
			await _w._wait(2.4 + float(c[0]) / 60.0)
			_ok(int(hits[0]) >= least, "lai_%s_%s_tu_nham_trung_%d" % [id, c[2], hits[0]])
		_ok(tr.seen > 0 and tr.inside == 0, "lai_%s_dan_khong_lot_vao_tau_minh_%d" % [id, tr.inside])
		tr.queue_free()
		_clear()


# ---------- AH1: đường ngắm khớp chỗ đạn rơi ----------

static func _arc() -> void:
	var ch: PlayerCharacter = _w.character
	for id: String in ["long_vuong", "thuyen_chai"]:
		var s := await _reset(id)
		_clear()
		var tr := Tracker.new()
		tr.own = s
		_w.add_child(tr)
		_reload(s)
		var g := s.gun_side.size() / 2
		var lv: int = _w._gun_level(1, g)
		_w._enter_deck(_w._gun_spot(1, g, 2.45), -PI * 0.5)
		ch.level = "deck" if lv == 0 else "hold"
		_w.man_gun(Vector2i(1, g))
		for pitch: float in [-1.0, -0.3, -0.15, 0.0, 0.2]:
			_reload(s)
			_w._gun_watch = 0.0
			ch.cam_pitch = pitch
			for k in 3:
				await _w.get_tree().process_frame
			var land: Variant = _w.get("gun_land")
			var seen0 := tr.seen
			var r: float = _w._gun_range()
			tr.splash.clear()
			var fired: bool = _w.gun_fire()
			await _w._wait(1.0 + r / 45.0)
			print("AHTAU   ban=", fired, " thay ", tr.seen - seen0, " vien, muc nuoc doc, ngam ", land, " roi ", tr.splash)  # no-tr
			var at: Vector3 = tr.splash[0] if not tr.splash.is_empty() else Vector3.INF
			var off := 1e9 if land == null or tr.splash.is_empty() else Vector2((land as Vector3).x - at.x, (land as Vector3).z - at.z).length()
			print("AHTAU khop phao ", id, " tam=", snappedf(r, 0.1), " lech=", snappedf(off, 0.1))  # no-tr
			_ok(off < 3.5 + r * 0.05, "phao_%s_tam_%d_dan_roi_dung_vong_ngam" % [id, int(r)])
		_w.leave_gun()
		# Loạt mạn: tâm chùm đạn trùng vòng ngắm.
		_w._enter_sail()
		_w.cam_yaw = -PI * 0.5 + 0.25
		for pitch2: float in [0.1, 0.5, 0.85, 1.0, 1.25]:
			Input.action_press("aim")
			_w.cam_pitch = pitch2
			_w._update_cannon_aim()
			var q: Vector3 = _w._aim_point
			_reload(s)
			tr.splash.clear()
			_w._player_fire(1)
			Input.action_release("aim")
			var d := Vector2(q.x - s.global_position.x, q.z - s.global_position.z).length()
			await _w._wait(3.0 + d / 45.0)
			var mid := Vector3.ZERO
			for a: Vector3 in tr.splash:
				mid += a
			mid /= maxf(1.0, tr.splash.size())
			var off2 := absf(mid.x - q.x)
			print("AHTAU khop loat ", id, " tam=", snappedf(d, 0.1), " lech=", snappedf(off2, 0.1), " doc=", snappedf(mid.z - q.z, 0.1), " n=", tr.splash.size())  # no-tr
			_ok(off2 < 2.5 + d * 0.06, "loat_%s_tam_%d_dan_roi_dung_vong_ngam" % [id, int(d)])
		_w._aim_point = null
		_ok(tr.seen > 10 and tr.inside == 0, "khop_%s_dan_khong_lot_vao_tau_minh_%d" % [id, tr.inside])
		tr.queue_free()


# ---------- AH2: đâm nhau ----------

## Cho a lao với tốc độ v theo hướng dir từ from; b đứng (hoặc cũng lao bv, bdir). Trả [máu a mất, máu b mất, có chạm].
static func _crash(a: Ship, b: Ship, v: float, dir: Vector3, from: Vector3, bv := 0.0, bdir := Vector3.ZERO, t := 3.0) -> Array:
	a.hp = a.max_hp
	b.hp = b.max_hp
	a._ram_cd = 0.0
	b._ram_cd = 0.0
	a.shove = Vector3.ZERO      # còn trôi vì cú đâm lần trước thì chạm nhầm chiếc cũ
	b.shove = Vector3.ZERO
	a.boarded = false
	a.global_position = from
	a.rotation.y = atan2(-dir.x, -dir.z)
	if bv > 0.0:
		b.rotation.y = atan2(-bdir.x, -bdir.z)
	a.anchored = false
	a.sail_level = 2
	# Vừa dời chỗ: bỏ va chạm còn nhớ của lượt trước và lỗ thủng cũ rồi mới tính.
	_hz(a)
	_hz(b)
	for i in 2:
		await _w.get_tree().physics_frame
	a.hp = a.max_hp
	b.hp = b.max_hp
	var touched := false
	for i in int(t * 60.0):
		if not touched:
			a.speed = v
			a.yaw_rate = 0.0
			a.slip = 0.0
			a.rotation.y = atan2(-dir.x, -dir.z)
			if bv > 0.0:
				b.anchored = false
				b.speed = bv
		await _w.get_tree().physics_frame
		_hz(a)          # chỉ đo cú đâm, không tính cháy / rò nước theo sau
		_hz(b)
		touched = touched or a.get_slide_collision_count() > 0 or b.get_slide_collision_count() > 0
	a.anchored = true
	a.sail_level = 0
	a.speed = 0.0
	a._pending.clear()
	return [a.max_hp - a.hp, b.max_hp - b.hp, touched]


static func _hz(s: Ship) -> void:
	for h: Dictionary in s.hazards.duplicate():
		s._remove_hazard(h)


static func _ram() -> void:
	var s := await _reset("song_bac")
	_clear()
	s.max_hp = 100000.0
	s.hp = s.max_hp
	s.ram_level = 0
	var at := s.global_position
	# Tàu máy (không mũi sắt) đâm vào hông tàu mình đang neo.
	var e := _foe(3, at + Vector3(120, 0, 0))
	e.max_hp = 100000.0
	await _w._wait(0.5)
	var start := at + Vector3(s.half_beam + e.half_len + 14.0, 0, 0)
	var r: Array = await _crash(e, s, 9.0, Vector3.LEFT, start)
	print("AHTAU dam thuong: ke dam -", int(r[0]), "  bi dam -", int(r[1]))  # no-tr
	_ok(r[2] and r[0] > 1.0 and r[1] > 1.0, "tau_may_dam_ca_hai_deu_hai")
	_ok(r[1] > r[0], "dam_vao_hong_thi_ben_bi_dam_hai_hon")
	var plain := r.duplicate()
	_hz(s)
	_hz(e)
	# Cùng cú đâm mà có mũi sắt.
	e.ram_level = 2
	r = await _crash(e, s, 9.0, Vector3.LEFT, start)
	print("AHTAU dam mui sat: ke dam -", int(r[0]), "  bi dam -", int(r[1]))  # no-tr
	_ok(float(r[1]) > float(plain[1]) * 1.8 and float(r[0]) < float(plain[0]), "mui_sat_dam_dau_hon_minh_do_hai")
	e.ram_level = -1
	_hz(s)
	_hz(e)
	# Tốc độ: chậm hơn thì nhẹ hơn; chạm rất nhẹ thì không sao.
	r = await _crash(e, s, 6.0, Vector3.LEFT, start)
	_ok(r[2] and r[1] > 0.0 and float(r[1]) < float(plain[1]), "dam_cham_hai_it_hon (%s)" % [r])
	r = await _crash(e, s, 2.5, Vector3.LEFT, at + Vector3(s.half_beam + e.half_len + 2.0, 0, 0), 0.0, Vector3.ZERO, 5.0)
	_ok(r[2] and r[0] < 1.0 and r[1] < 1.0, "cham_nhe_khong_hai (%s)" % [r])
	_hz(s)
	# Quệt mạn (chéo rất ít) khi chạy nhanh: không hại.
	r = await _crash(e, s, 11.0, Vector3(-0.12, 0, -1).normalized(), at + Vector3(s.half_beam + e.half_beam + 2.0, 0, 18.0))
	_ok(r[2] and r[0] < 1.0 and r[1] < 1.0, "cho_quet_man_khong_hai (%s)" % [r])
	# Tàu mình đâm tàu máy.
	e.anchored = true
	e.global_position = at + Vector3(80, 0, 0)
	e.rotation.y = 0.0
	s.anchored = false
	r = await _crash(s, e, 9.0, Vector3.RIGHT, at + Vector3(80.0 - e.half_beam - s.half_len - 12.0, 0, 0))
	_ok(r[2] and r[0] > 1.0 and r[1] > 1.0, "tau_minh_dam_ca_hai_deu_hai")
	_hz(s)
	_hz(e)
	# Hai tàu máy cùng băng va nhau: cũng vỡ ván như ai (AR4), nhưng không quay ra đánh nhau và không chìm vì cú đó.
	var small := _foe(0, at + Vector3(0, 0, 300), 0.0, "pirate", e.nation)
	small.max_hp = 100000.0
	await _wait_ready(small)
	r = await _crash(e, small, 9.0, Vector3.LEFT, small.global_position + Vector3(small.half_beam + e.half_len + 14.0, 0, 0))
	print("AHTAU cung phe: ", r)  # no-tr
	_ok(r[2] and r[0] > 0.3 and r[1] > r[0], "cung_bang_dam_nhau_cung_hong")
	_ok((small.get_meta("ai") as Node).get("grudge") == null and (e.get_meta("ai") as Node).get("grudge") == null, "cung_bang_dam_nhau_khong_thu_nhau")
	# Hải quân (tàu to) đâm hải tặc (tàu nhỏ): hai bên đều hại, tàu nhỏ hại hơn nhiều.
	var navy := _foe(3, at + Vector3(0, 0, 600), 0.0, "navy")
	navy.max_hp = 100000.0
	await _wait_ready(navy)
	navy.set_meta("sab_alarm", false)
	e.global_position = at + Vector3(200, 0, 0)      # chiếc vừa đâm còn nằm sát bên thì vòng đo tưởng đã chạm
	await _w._wait(0.2)
	r = await _crash(navy, small, 9.0, Vector3.LEFT, small.global_position + Vector3(small.half_beam + navy.half_len + 14.0, 0, 0))
	print("AHTAU to dam nho: ", r)  # no-tr
	_ok(r[2] and r[0] > 1.0 and float(r[1]) > float(r[0]) * 2.0, "tau_to_dam_tau_nho_thu")
	# Đang áp mạn: không tính.
	s.hp = s.max_hp
	e.hp = e.max_hp
	e.boarded = true
	e.rotation.y = 0.0
	e.global_position = at + Vector3(80, 0, -200)      # chỗ trống, xa hai chiếc vừa đâm nhau
	s.anchored = false
	r = await _crash(s, e, 9.0, Vector3.RIGHT, e.global_position + Vector3(-e.half_beam - s.half_len - 12.0, 0, 0))
	_ok(r[2] and r[1] < 1.0 and r[0] < 1.0, "dang_moc_ap_man_khong_tinh (%s)" % [r])
	# Neo sát cạnh nhau: không tính.
	e.boarded = false
	s.anchored = true
	e.anchored = true
	s.speed = 0.0
	s.rotation.y = 0.0
	s.global_position = e.global_position - Vector3(s.half_beam + e.half_beam - 0.8, 0, 0)
	s.hp = s.max_hp
	e.hp = e.max_hp
	await _w._wait(2.0)
	_ok(s.hp > s.max_hp - 1.0 and e.hp > e.max_hp - 1.0, "neo_canh_nhau_khong_hai")
	_clear()


static func _wait_ready(_s: Ship) -> void:
	await _w._wait(0.6)


# ---------- AH3: nổ chỉ văng mảnh tàu ----------

static func _blow() -> void:
	var s := await _reset("song_bac")
	_clear()
	var names: Dictionary = (WreckDebris as Script).get_script_constant_map()
	_ok(not names.has("BARREL") and not names.has("CRATE"), "khong_con_loai_thung_hom_trong_manh_vang")
	for big: bool in [false, true]:
		var e := _foe(4, s.global_position + Vector3(70, 0, -10), 0.4)
		await _w._wait(0.8)
		var g := e.global_position
		if big:
			e.sink_speed = 2.6
		if OS.get_environment("GM_SHOT") != "":
			_w._cam_pin = Transform3D.IDENTITY.translated(g + Vector3(-46, 14, 20)).looking_at(g + Vector3(0, 9, 0), Vector3.UP)
		e.set_meta("sink_style", "break")
		e.take_damage(1e7, g, null)
		await _w._wait(1.15)
		await _w._shot("no_%s" % ("kho" if big else "thuong"))
		_ok(WreckDebris.live_count() > 14, "co_nhieu_manh_vang_%d" % WreckDebris.live_count())
		await _w._wait(0.8)
		await _w._shot("no_%s_b" % ("kho" if big else "thuong"))
		await _w._wait(3.0)
	_w._cam_pin = null
	_clear()


# ---------- AH4: đạn tàu khác trúng tàu đã chiếm ----------

static func _capture(tier := 1) -> Ship:
	_w._mate_hold_fire = true
	var e: Ship = await _w._b2_foe(tier)
	_w._start_boarding(e)
	_w._enter_sail()
	_w._end_boarding(true)
	await _w._wait(0.4)
	return e


static func _stray() -> void:
	var ch: PlayerCharacter = _w.character
	if not (DoomedFuse as Script).get_script_constant_map().has("P_BLOW"):
		_ok(false, "chua_co_dan_lac_lam_no_tau_da_chiem")
		return
	# Tỉ lệ mỗi phát.
	var n := {"": 0, "blow": 0, "hole": 0}
	for i in 4000:
		n[(DoomedFuse as Script).call("roll")] += 1
	print("AHTAU ti le 4000 phat: ", n)  # no-tr
	_ok(n["blow"] > 100 and n["hole"] > 100 and n[""] > 3000, "ti_le_moi_phat_nho")

	for kind: String in ["blow", "hole"]:
		await _w._b2_reset("song_bac")
		var s: Ship = _w.player_ship
		var other: Ship = await _w._b2_foe(2, 160.0)
		_w.enemies.erase(other)
		var e := await _capture()
		var gold: int = Game.gold
		var sunk: int = Game.sunk_count
		var fuse: Node = e.get_meta("doomed")
		# Đạn của mình thì không.
		for i in 60:
			e.take_damage(12.0, e.global_position + Vector3(-2, 2, 0), s)
		_ok(fuse.get("warn") == "" and not e.sinking, kind + "_dan_cua_minh_khong_lam_no")
		var shots := 0
		while fuse.get("warn") == "" and shots < 400:
			shots += 1
			e.take_damage(12.0, e.global_position + Vector3(-2, 2, 0), other)
		print("AHTAU ", kind, " sau ", shots, " phat dan lac -> ", fuse.get("warn"))  # no-tr
		_ok(fuse.get("warn") != "" and not e.sinking, kind + "_co_bao_truoc_chua_no_ngay")
		fuse.call("strike", kind)
		# Đứng trên tàu đó, máu đầy.
		ch.set_active(true)
		_w.mode = _w.Mode.FOOT
		ch.enter_ship(e, Vector3(0, float(e.prof.F), 0), "deck", 0.0)
		ch.max_hp = 100.0      # phần gun có thể đã nâng lên
		ch.hp = ch.max_hp
		await _w._wait(0.5)
		var hp0 := s.hp
		if OS.get_environment("GM_SHOT") != "":
			var g := e.global_position
			var eye := Camera3D.new()      # đi bộ thì _cam_pin không ăn: đặt máy quay riêng nhìn từ ngoài vào
			eye.name = "AhEye"
			eye.far = 4000.0
			_w.add_child(eye)
			eye.look_at_from_position(g + Vector3(34, 15, -36), g + Vector3(0, 4, 0), Vector3.UP)
			eye.current = true
			await _w._wait(3.2)
			await _w._shot("lac_%s_bao" % kind)
		var t := 0.0
		while is_instance_valid(e) and not e.sinking and t < 20.0:
			await _w._wait(0.1)
			t += 0.1
		print("AHTAU ", kind, " nguoi mau=", snappedf(ch.hp, 0.1), "/", ch.max_hp, " level=", ch.level, " tau minh -", int(hp0 - s.hp), "/", int(s.max_hp), " cho ", snappedf(t, 0.1), "s")  # no-tr
		_ok(is_instance_valid(e) and e.sinking, kind + "_het_gio_thi_no_hoac_chim")
		await _w._wait(0.4)
		await _w._shot("lac_%s_no" % kind)
		if _w.has_node("AhEye") and kind == "blow":
			_w.get_node("AhEye").free()
			ch.camera.current = true
		await _w._wait(1.0 if kind == "blow" else 3.6)      # chìm êm: đứng trên boong thì sau 3,5 giây mới rơi xuống nước
		await _w._shot("lac_%s_sau" % kind)
		if _w.has_node("AhEye"):
			_w.get_node("AhEye").free()
			ch.camera.current = true
		_ok(ch.alive and ch.hp > 0.0, kind + "_nguoi_day_mau_khong_chet_ngay")
		_ok(ch.ship != e, kind + "_nguoi_bi_van_khoi_tau")
		if kind == "blow":
			_ok(s.hp < hp0 - 5.0 and not s.sinking, "no_lay_sang_tau_minh")
			_ok(ch.hp < ch.max_hp - 5.0, "nguoi_bi_thuong")
		else:
			_ok(s.hp > hp0 - 1.0 and not s.sinking, "thung_chim_thi_tau_minh_khong_sao")
		_ok(Game.gold == gold and Game.sunk_count == sunk, kind + "_khong_thuong_hai_lan_khong_mat (%d %d)" % [Game.gold - gold, Game.sunk_count - sunk])
		await _w._wait(1.0)
		if is_instance_valid(other):
			other.queue_free()

	# Đang giáp lá cà chưa thắng: đạn lạc không làm gì.
	await _w._b2_reset("song_bac")
	var o2: Ship = await _w._b2_foe(2, 160.0)
	var e2: Ship = await _w._b2_foe(1)
	_w._start_boarding(e2)
	ch.hp = 99999.0
	for i in 200:
		e2.take_damage(5.0, e2.global_position, o2)
	await _w._wait(0.5)
	_ok(is_instance_valid(e2) and not e2.sinking and not e2.has_meta("doomed"), "dang_giap_la_ca_khong_no")
	_w._enter_sail()
	_w._end_boarding(false)
	_clear()


# ---------- AH5: không tự chọn tàu đã chiếm ----------

static func _aim() -> void:
	await _w._b2_reset("long_vuong")
	var e := await _capture()
	var s: Ship = _w.player_ship
	_w._force_alarm = true
	_w._update_alarm()
	_ok(e.has_meta("doomed"), "tau_da_chiem_dang_chay")
	_ok(_w._nearest_hostile(520.0) == null, "phao_coi_duoi_khong_chon_tau_da_chiem")
	_ok(_w._find_target(1) == null, "loat_man_khong_tu_nham_tau_da_chiem")
	Game.upgrades["coi"] = 2
	Game.ammo["bomb"] = 9
	s.mortar_reload = 0.0
	_w._aim_point = null
	_w._fire_mortar()
	_ok(s.mortar_reload <= 0.0, "bam_T_khong_khai_hoa_vao_tau_da_chiem")
	# Mũi và đuôi: chĩa thẳng vào tàu đã chiếm, không có địch nào khác, cũng không được chọn nó.
	var keep_at := e.global_position
	for d: Array in [["mui", s.forward()], ["duoi", -s.forward()]]:
		e.global_position = s.global_position + (d[1] as Vector3) * 150.0
		_ok(_w._nearest_hostile(320.0, d[1]) == null, "phao_%s_khong_chon_tau_da_chiem" % d[0])
		var nm: Ship = _foe(1, s.global_position + (d[1] as Vector3) * 260.0, 0.0, "merchant")
		_ok(_w._nearest_hostile(320.0, d[1]) == nm, "phao_%s_bo_qua_tau_da_chiem_lay_tau_dang_chia_vao" % d[0])
		_w.enemies.erase(nm)
		nm.queue_free()
	e.global_position = keep_at
	# Tàu đang móc áp mạn (boarded, chưa chiếm xong) cũng không tự chọn.
	var hk := _foe(1, s.global_position + s.right() * 150.0)
	hk.boarded = true
	_ok(_w._nearest_hostile(520.0) == null and _w._nearest_hostile(320.0, s.right()) == null, "khong_chon_tau_dang_moc")
	_w.enemies.erase(hk)
	hk.queue_free()
	_ok(not _w._is_foe(e), "thuy_thu_va_pho_khong_ban_tau_da_chiem")
	var hud: Node = _w.hud
	_w.cam_yaw = -PI * 0.5
	await _w._wait(0.3)
	hud.call("_update_target")
	await _w._wait(0.8 if OS.get_environment("GM_SHOT") != "" else 0.0)
	await _w._shot("hud_tau_da_chiem")
	_ok(not (hud.get("_target") as Control).visible, "hud_khong_hien_muc_tieu_tau_da_chiem")
	_ok(not _w._hostiles_near(600.0), "khong_tinh_la_dich_o_gan")
	var red := 0
	for m: Array in (hud.get("_compass") as Node).call("_marks") if hud.get("_compass") != null else []:
		red += 1 if m[1] == UIStyle.RED else 0
	_ok(red == 0, "la_ban_khong_cham_do")
	# Đứng pháo: không kê sẵn tầm vào nó.
	var g := s.gun_side.size() / 2
	_w._enter_deck(_w._gun_spot(1, g, 2.45), -PI * 0.5)
	_w.man_gun(Vector2i(1, g))
	_ok(absf(_w._gun_range() - 130.0) < 25.0, "dung_phao_khong_ke_san_vao_tau_da_chiem_%d" % int(_w._gun_range()))
	_w.leave_gun()
	# Còn địch thật ở xa hơn thì chọn địch thật; cố ý ngắm tay vào tàu đã chiếm vẫn bắn được.
	var foe := _foe(2, s.global_position + Vector3(180, 0, 0))
	await _w._wait(0.4)
	_w._enter_sail()
	_ok(_w._nearest_hostile(520.0) == foe, "chon_dich_that_o_xa_hon")
	# Cửa pháo tầng dưới mở mất 1,5 giây kể từ lúc rung chuông (GunPorts.TIME): đợi mở xong rồi mới bắn.
	for i in 40:
		if s.ports == null or s.ports.ready():
			break
		await _w._wait(0.1)
	Input.action_press("aim")
	_w.cam_yaw = -PI * 0.5
	_w.cam_pitch = 1.1
	_w._update_cannon_aim()
	_reload(s)
	_w._player_fire(1)
	Input.action_release("aim")
	_ok(s.guns_ready(1).x < s.guns_ready(1).y, "ngam_tay_van_ban_duoc")
	_w._aim_point = null
	await _w._wait(2.0)
	_clear()


# ---------- AH6: bấm F ở bất cứ đâu trên boong ----------

static func _deck() -> void:
	var ch: PlayerCharacter = _w.character
	await _w._b2_reset("song_bac")
	_w._force_alarm = false
	var s: Ship = _w.player_ship
	# Tìm chỗ đậu gần bãi biển.
	var found := false
	for isl: Island in _w.islands:
		if found or isl.has_port:
			continue
		for a in 16:
			var q := isl.position + Vector3(cos(TAU * a / 16.0), 0, sin(TAU * a / 16.0)) * (isl.radius + 60.0)
			if not _w.is_open_sea(q, s.half_len + 8.0):
				continue
			s.global_position = q
			_w.landing._cache_at = Vector3.INF
			if not _w.landing.option().is_empty():
				found = true
				break
	_ok(found, "tim_duoc_bai")
	s.anchored = false          # chưa neo cũng được, chỉ cần chạy chậm
	s.speed = 0.0
	await _w._wait(0.5)
	var p := s.prof
	var free := 0
	var good := 0
	var other := 0
	var miss: Array = []
	for t: float in [0.2, 0.3, 0.36, 0.42, 0.48, 0.54, 0.6, 0.66, 0.78, 0.86]:
		for kx: float in [-0.85, -0.4, 0.0, 0.4, 0.85]:
			var z := ShipLayout.z_of(p, t)
			var x := ShipLayout.deck_half_width(p, z) * kx
			var lp := Vector3(x, ShipLayout.floor_y(p, x, z), z)
			if ShipLayout.free_near(p, s.obstacles, lp).distance_to(lp) > 0.05:
				continue
			_w._enter_deck(lp, 0.0)
			ch.armed = false
			_w._update_foot()
			var ty := str(_w._foot_opt.get("type", ""))
			free += 1
			if ty == "dobo":
				good += 1
			elif ty != "":
				other += 1
			else:
				miss.append(Vector2(snappedf(x, 0.1), snappedf(z, 0.1)))
	print("AHTAU boong: cho dung=", free, " do bo=", good, " viec khac=", other, " trong=", miss)  # no-tr
	_ok(free > 20 and miss.is_empty() and good > free / 3, "F_do_bo_o_khap_boong")
	_w._enter_deck(ShipLayout.helm_pos(p) + Vector3(0.5, 0, 0.2), 0.0)
	_w._update_foot()
	_ok(str(_w._foot_opt.get("type", "")) == "helm", "canh_banh_lai_van_la_cam_lai")
	var top := ShipLayout.hatch_pos(p)
	_w._enter_deck(top + Vector3(0, 0, 0), 0.0)
	_w._update_foot()
	_ok(str(_w._foot_opt.get("type", "")) == "hatch", "canh_mieng_ham_van_la_xuong_ham (%s)" % _w._foot_opt.get("type", ""))
	var spot := Vector3.INF
	for t2: float in [0.42, 0.48, 0.54, 0.6, 0.66, 0.36, 0.3, 0.72, 0.8]:
		var z2 := ShipLayout.z_of(p, t2)
		var x2 := ShipLayout.deck_half_width(p, z2) * 0.4
		var lp2 := Vector3(x2, ShipLayout.floor_y(p, x2, z2), z2)
		_w._enter_deck(ShipLayout.free_near(p, s.obstacles, lp2), 0.0)
		_w._update_foot()
		if str(_w._foot_opt.get("type", "")) == "dobo" and _w._foot_opt.has("any"):
			spot = ch.local
			break
	_ok(spot != Vector3.INF, "co_cho_giua_boong")
	await _w._wait(0.3)
	await _w._shot("boong_do_bo")
	_w._interact()
	await _w._wait(0.2)
	_ok(_w.hud.modal == "dobo", "F_giua_boong_mo_bang_do_bo")
	_w.landing.choose(-1)
	# Sát lan can: vẫn giữ lời nhắc nhảy qua lan can, kèm F.
	# Tàu chạy nhanh: không hiện.
	s.speed = 9.0
	_w.landing._cache_at = Vector3.INF
	_w._update_foot()
	_ok(str(_w._foot_opt.get("type", "")) != "dobo", "tau_chay_nhanh_khong_hien")
	s.speed = 0.0
	# Bãi săn cá.
	var zone: Dictionary = Hunt.ZONES[0]
	s.global_position = zone["pos"]
	s.anchored = true
	await _w._wait(0.6)
	_w._enter_deck(spot, 0.0)
	await _w._wait(0.2)
	_ok(str(_w._foot_opt.get("type", "")) == "hunt", "bai_san_co_F_tren_boong (%s)" % _w._foot_opt.get("text", ""))
	_w._interact()
	await _w._wait(0.5)
	_ok(_w.hunting(), "F_tren_boong_vao_san_ca")
	if _w.hunting():
		_w.hunt.call("abort")
