extends RefCounted
## GM_SCENE=boong: giới hạn người trên boong lúc áp mạn (BoardBattle.DECK_MAX). Tàu nhỏ hiện đủ người ngay từ đầu; tàu lớn mỗi
## bên không quá ngưỡng, không ai mất tích, ai ngã thì có người lên thay, người chơi xuống hầm thấy người thật, cháy thì gọi
## được người đang đợi. In "BOONG OK" / "BOONG FAIL [...]".

static var _bad: Array = []


static func _ok(good: bool, what: String, more := "") -> void:
	print("BOONG %s ok=%s %s" % [what, good, more])  # no-tr
	if not good:
		_bad.append(what)


static func run(w: Node) -> void:
	_bad = []
	w._general_t = 1e9
	w._spawn_t = 1e9
	await _small(w)
	await _large(w)
	print("BOONG OK" if _bad.is_empty() else "BOONG FAIL %s" % [_bad])  # no-tr


static func _hands(list: Array, asleep: bool) -> Array:
	return list.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).alive and (c as Fighter).stowed == asleep \
			and not str((c as Fighter).station.get("kind", "")) in ["top", "sick"])


static func _small(w: Node) -> void:
	await w._b2_reset("thuyen_chai")
	var e: Ship = await w._b2_foe(1)
	w._start_boarding(e)
	await w._wait(1.0)
	var foes: Array = w._boarding["foes"]
	var away := _hands(foes + w.player_ship.crew, true).filter(func(c: Fighter) -> bool: return c.stow_away)
	_ok(away.is_empty(), "tau_nho_khong_ai_bi_cat_khoi_boong", "%d" % away.size())
	w._end_boarding(false)
	await w._wait(0.5)


static func _large(w: Node) -> void:
	await w._b2_reset("long_vuong")
	var s: Ship = w.player_ship
	var e: Ship = await w._b2_foe(8)
	var had := Game.crew.size()
	var foe_had: int = e.crew.size()
	w._start_boarding(e)
	w.character.max_hp = 99999.0
	w.character.hp = 99999.0
	e.morale = 9999.0
	var b: BoardBattle = w._boarding["battle"]
	await w._wait(1.0)
	var foes: Array = w._boarding["foes"]
	_ok(_hands(foes, false).size() <= int(b.cap[false]) and _hands(s.crew, false).size() <= int(b.cap[true]) + 1, "khong_qua_nguong",
			"minh %d + đợi %d, địch %d + đợi %d + viện binh %d (tàu địch %d)" % [_hands(s.crew, false).size(), _hands(s.crew, true).size(), _hands(foes, false).size(), _hands(foes, true).size(), b.pending(), foe_had])  # no-tr
	_ok(s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).alive).size() >= had, "khong_mat_quan", "%d / %d" % [s.crew.size(), had])
	# Hạ 12 lính địch đang trên boong: người đợi phải lên thay.
	var wait0 := _hands(foes, true).size()
	for f: Fighter in _hands(foes, false).slice(0, 12):
		f.hurt(99999.0, null, "sword")
	var t := 0.0
	while t < 12.0 and _hands(foes, false).size() < int(b.cap[false]) - 2:
		await w._wait(0.5)
		t += 0.5
	_ok(_hands(foes, false).size() >= int(b.cap[false]) - 2 and _hands(foes, true).size() < wait0, "co_nguoi_len_thay", "%d trên boong, còn đợi %d, sau %.1f giây" % [_hands(foes, false).size(), _hands(foes, true).size(), t])  # no-tr
	var up_deck := 0
	await w._wait(12.0)
	for f: Fighter in _hands(foes, false):
		up_deck += 1 if ShipLayout.deck_of(f.ship.prof, f.position) == 0 else 0
	_ok(up_deck >= int(b.cap[false]) / 2, "len_toi_boong_that", "%d" % up_deck)
	# Người chơi xuống hầm tàu mình: ai có trạm ở đó thì phải hiện.
	print("BOONG minh dang doi: ", _hands(s.crew, true).size(), " o tram cua minh: ", _hands(s.crew, true).filter(func(c: Fighter) -> bool: return not c.stow_away).size(), " dot=", b.wave, " tren boong=", _hands(s.crew, false).size())  # no-tr
	var home := _hands(s.crew, true).filter(func(c: Fighter) -> bool: return not c.stow_away)
	var below: Vector3 = (home[0] as Fighter).position if not home.is_empty() else Vector3.ZERO
	if not home.is_empty():
		var back: Vector3 = w.character.local
		w.character.enter_ship(s, below + Vector3(0, 0, 0.8), "hold", 0.0)
		await w._wait(1.0)
		var seen := home.filter(func(c: Fighter) -> bool: return is_instance_valid(c) and c.visible and c.human.visible).size()
		_ok(seen >= home.size() - 1, "xuong_ham_thay_nguoi", "%d / %d" % [seen, home.size()])
		w.character.enter_ship(s, back, "deck", 0.0)
		await w._wait(1.0)
		seen = _hands(s.crew, true).filter(func(c: Fighter) -> bool: return c.visible).size()
		_ok(seen == 0, "len_boong_thi_cat", "%d" % seen)
	# Cháy: người đang đợi vẫn gọi được.
	var man: Array = _hands(s.crew, true)
	if not man.is_empty():
		var one: Fighter = man[0]
		one.go_damage_control({"type": "fire", "pos": one.position + Vector3(1, 0, 0), "local": one.position, "x": 0.0, "z": one.position.z, "crew": 0}, 0)
		_ok(not one.stowed and one.visible and one.process_mode == Node.PROCESS_MODE_INHERIT, "goi_di_dap_lua")
		one.dc = null
	var alive_n: int = Game.crew.size()
	w._end_boarding(false)
	await w._wait(0.5)
	var back_n := s.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Fighter).alive and not (c as Fighter).stowed).size()
	_ok(back_n >= alive_n, "tan_tran_du_nguoi", "%d / %d" % [back_n, alive_n])
