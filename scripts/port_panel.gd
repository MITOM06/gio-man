class_name PortPanel
extends PanelContainer
## Bảng cảng: chợ (mua bán hàng hoá), nâng cấp tàu, trang bị nhân vật.

signal closed

const GOLD := Color(1.0, 0.84, 0.35)
const CREAM := Color(1.0, 0.96, 0.86)

var world: Node
var port_index := 0
var port_name := ""
var ashore := true            # mở từ trên bờ (đủ tab) hay từ buồng giam giữa biển (chỉ tù binh)
var _body: VBoxContainer
var _head: Label
var _tab := "market"
var _tab_buttons := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", SettingsPanel.style())
	custom_minimum_size = Vector2(1080, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_head = SettingsPanel.label("", 24, GOLD)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	for t: Array in [["market", "Chợ"], ["crew", "Thuỷ thủ"], ["prisoners", "Tù binh"], ["ship", "Nâng cấp tàu"], ["arms", "Vũ khí"], ["gear", "Trang bị"], ["fleet", "Hạm đội"]]:
		var b := SettingsPanel.button(str(t[1]), 18)
		var id: String = t[0]
		b.pressed.connect(func() -> void:
			_tab = id
			refresh())
		_tab_buttons[id] = b
		top.add_child(b)
	var close := SettingsPanel.button("Đóng [Esc]", 18)
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(940, 480)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	sc.add_child(_body)


func open(index: int, name_: String, tab := "market", ashore_ := true) -> void:
	ashore = ashore_
	port_index = index
	port_name = name_
	_tab = tab
	visible = true
	refresh()


func _row(title: String, sub: String, buttons: Array) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", SettingsPanel.style(Color(0.20, 0.14, 0.08, 0.9)))
	var h := HBoxContainer.new()
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(SettingsPanel.label(title, 20, GOLD))
	if sub != "":
		v.add_child(SettingsPanel.label(sub, 15))
	for b: Button in buttons:
		b.custom_minimum_size = Vector2(150, 0)
		h.add_child(b)
	_body.add_child(p)


func _hire(n: int, mx: int) -> void:
	var got := Crew.hire(mini(n, Game.gold / Crew.HIRE_PRICE), mx)
	if got > 0:
		Game.add_gold(-got * Crew.HIRE_PRICE)
		Sfx.play("coin")
		Game.say("Đã thuê %d thuỷ thủ. Họ đang lên tàu." % got)
		if world != null:
			world.call("on_crew_hired")
		Game.save_game()
	refresh()


func _buy_charges(n: int) -> void:
	var k := mini(n, mini(PowderKeg.MAX - Game.charges, Game.gold / PowderKeg.PRICE))
	if k > 0:
		Game.add_gold(-k * PowderKeg.PRICE)
		Game.charges += k
		Sfx.play("coin")
		Game.say("Mua %d thùng thuốc nổ gài tàu (có %d/%d)." % [k, Game.charges, PowderKeg.MAX])
		Game.save_game()
	refresh()


func refresh() -> void:
	# Mở từ buồng giam giữa biển: không có chợ, xưởng hay người để thuê.
	var in_port := ashore
	var at_home := _tab == "home"
	for id: String in _tab_buttons:
		(_tab_buttons[id] as Button).visible = (in_port or id == "prisoners") and not at_home
	if not in_port:
		_tab = "prisoners"
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_head.text = "%s  ·  Vàng: %s  ·  Kho: %d/%d" % [port_name if in_port else "Trên tàu", HUD.fmt(Game.gold), Economy.cargo(), Economy.capacity()]
	match _tab:
		"home":
			_body.add_child(SettingsPanel.label("Căn cứ của bạn. Công trình hiện ra trên đảo theo cấp.", 15))
			var waiting := Home.chest()
			if Home.level("quan") > 0:
				var take := SettingsPanel.button("Thu %s vàng" % HUD.fmt(waiting), 16)
				take.disabled = waiting <= 0
				take.pressed.connect(func() -> void:
					Home.collect()
					Sfx.play("coin")
					Game.save_game()
					refresh())
				_row("Hòm tiền của quán", "Đang có %s vàng." % HUD.fmt(waiting), [take])
			for bid: String in Home.ORDER:
				var lv := Home.level(bid)
				var c := Home.cost(bid)
				var b := SettingsPanel.button("Đã tối đa" if c == 0 else "%s · %s" % ["Xây" if lv == 0 else "Nâng cấp", HUD.fmt(c)], 16)
				b.disabled = c == 0 or Game.gold < c
				var which := bid
				b.pressed.connect(func() -> void:
					if Home.build(which):
						Sfx.play("coin")
						Game.say("%s lên cấp %d." % [str(Home.BUILDINGS[which]["name"]), Home.level(which)])
						if world != null:
							world.call("on_home_built")
					refresh())
				_row("%s  ·  cấp %d/%d" % [str(Home.BUILDINGS[bid]["name"]), lv, Home.MAX_LEVEL], str(Home.BUILDINGS[bid]["desc"]), [b])
		"market":
			_body.add_child(SettingsPanel.label("Giá đổi theo từng cảng và từng ngày. Mua rẻ chỗ này, bán đắt chỗ khác.", 15))
			for id: String in Economy.RES_ORDER:
				var have := int(Game.res.get(id, 0))
				var buy_p := Economy.price(id, port_index, false)
				var sell_p := Economy.price(id, port_index, true)
				var b1 := SettingsPanel.button("Mua 5 · %d" % (buy_p * 5), 16)
				b1.disabled = Game.gold < buy_p * 5 or Economy.cargo() + 5 > Economy.capacity()
				b1.pressed.connect(func() -> void:
					Game.add_gold(-buy_p * 5)
					Economy.add_res(id, 5)
					Sfx.play("coin")
					refresh())
				var b2 := SettingsPanel.button("Bán 5 · %d" % (sell_p * 5), 16)
				b2.disabled = have < 5
				b2.pressed.connect(func() -> void:
					Game.res[id] = int(Game.res.get(id, 0)) - 5
					Game.add_gold(sell_p * 5)
					Sfx.play("coin")
					refresh())
				var b3 := SettingsPanel.button("Bán hết", 16)
				b3.disabled = have <= 0
				b3.pressed.connect(func() -> void:
					var n := int(Game.res.get(id, 0))
					Game.res[id] = 0
					Game.add_gold(sell_p * n)
					Sfx.play("coin")
					refresh())
				var kind := "hàng buôn" if bool(Economy.RES[id]["trade"]) else "vật liệu nâng cấp"
				_row("%s  ·  có %d" % [Economy.res_name(id), have], "%s  ·  cảng bán %d / mua lại %d mỗi đơn vị" % [kind, buy_p, sell_p], [b1, b2, b3])
		"crew":
			var s: Ship = world.get("player_ship") if world != null else null
			var mx: int = s.crew_max if s != null else 0
			var have := Game.crew.size()
			_body.add_child(SettingsPanel.label("Thuỷ thủ đứng đúng vị trí: lái, mỗi khẩu pháo hai người nạp, kéo buồm, chòi quan sát, còn lại dự bị. Người chết là mất, phải thuê người mới.", 15))
			var room := maxi(0, mx - have)
			var b1 := SettingsPanel.button("Thuê 1 · %d" % Crew.HIRE_PRICE, 16)
			b1.disabled = room < 1 or Game.gold < Crew.HIRE_PRICE
			b1.pressed.connect(func() -> void: _hire(1, mx))
			var n_all := mini(room, Game.gold / Crew.HIRE_PRICE)
			var b2 := SettingsPanel.button("Thuê đủ · %d" % (n_all * Crew.HIRE_PRICE), 16)
			b2.disabled = n_all < 1
			b2.pressed.connect(func() -> void: _hire(n_all, mx))
			_row("Thuỷ thủ trên tàu: %d / %d" % [have, mx], "%d vàng mỗi người, không lương. Tối đa theo số vị trí trên tàu đang dùng." % Crew.HIRE_PRICE, [b1, b2])
		"prisoners":
			var ps: Ship = world.get("player_ship") if world != null else null
			var cap: int = Crew.brig_cap(ps) if ps != null else 0
			var have_p := Game.prisoners.size()
			var at_port: bool = world != null and bool(world.call("at_port"))
			_body.add_child(SettingsPanel.label("Địch đầu hàng thì một phần xin theo bạn, phần còn lại vào buồng giam. Chỉ bán được khi đang ở cảng.", 15))
			var btns: Array = []
			for a: Array in [["sell", "Bán hết · %d" % (have_p * Crew.PRISONER_PRICE)], ["execute", "Xử hết · %d" % (have_p * Crew.PRISONER_BOUNTY)], ["free", "Thả hết"]]:
				var b := SettingsPanel.button(str(a[1]), 16)
				var kind: String = a[0]
				b.disabled = have_p == 0 or (kind == "sell" and not at_port)
				b.pressed.connect(func() -> void:
					world.call("prisoner_action", kind, Game.prisoners.size())
					refresh())
				btns.append(b)
			_row("Tù binh: %d / %d" % [have_p, cap], "Bán %d vàng mỗi người, hoặc xử lấy %d vàng tiền thưởng." % [Crew.PRISONER_PRICE, Crew.PRISONER_BOUNTY], btns)
		"fleet":
			_body.add_child(SettingsPanel.label("Tàu chiếm được gửi về đây (chọn \"Gửi tàu về hạm đội\" sau khi chiếm). Chuyến đi tính theo thời gian bạn đang chơi.", 15))
			if Game.fleet.is_empty():
				_body.add_child(SettingsPanel.label("Chưa có tàu nào.", 17))
			for i in Game.fleet.size():
				var e: Dictionary = Game.fleet[i]
				var idx := i
				var m := str(e.mission)
				var btns: Array = []
				var title := "%s (tàu %d)" % [Fleet.ship_name(e), i + 1]
				var sub_text := ""
				if m == "":
					var lines: Array = []
					for id: String in Fleet.MISSION_ORDER:
						var info: Dictionary = Fleet.MISSIONS[id]
						lines.append("%s %d phút: ~%d vàng, mất tàu %d%%  (%s)" % [str(info.name), int(info.minutes), Fleet.expected_gold(e, id), int(round(Fleet.risk(e, id) * 100.0)), str(info.desc)])
						var b := SettingsPanel.button(str(info.name), 15)
						var mid := id
						b.pressed.connect(func() -> void:
							Fleet.send(idx, mid)
							Game.save_game()
							refresh())
						btns.append(b)
					var s := SettingsPanel.button("Bán %d" % Fleet.sell_price(e), 15)
					s.pressed.connect(func() -> void:
						Fleet.sell(idx)
						Sfx.play("coin")
						Game.save_game()
						refresh())
					btns.append(s)
					sub_text = "\n".join(lines)
				else:
					sub_text = "Đang %s, còn %d phút %02d giây." % [str(Fleet.MISSIONS[m].name).to_lower(), int(e.left) / 60, int(e.left) % 60]
				_row(title, sub_text, btns)
		"arms":
			_body.add_child(SettingsPanel.label("Mang một món cận chiến và một khẩu súng. Ngoài cảng bấm [1] đổi món cận chiến, [2] đổi súng.", 15))
			# Thùng thuốc nổ gài tàu (L3): mua lẻ, mang tối đa PowderKeg.MAX.
			var kg := Game.charges
			var room_k := PowderKeg.MAX - kg
			var kb1 := SettingsPanel.button("Mua 1 · %d" % PowderKeg.PRICE, 16)
			kb1.disabled = room_k < 1 or Game.gold < PowderKeg.PRICE
			kb1.pressed.connect(func() -> void: _buy_charges(1))
			var n_k := mini(room_k, Game.gold / PowderKeg.PRICE)
			var kb2 := SettingsPanel.button("Mua đủ · %d" % (maxi(n_k, 0) * PowderKeg.PRICE), 16)
			kb2.disabled = n_k < 1
			kb2.pressed.connect(func() -> void: _buy_charges(n_k))
			_row("Thùng thuốc nổ gài tàu  ·  có %d/%d" % [kg, PowderKeg.MAX],
				"Đứng trên tàu địch bấm G: châm ngòi %d giây rồi nổ dây chuyền trên boong. Gài trong kho thuốc súng của nó (F) thì cả tàu nổ tung.\nChiếm được tàu địch cũng lấy thêm một thùng." % int(PowderKeg.FUSE), [kb1, kb2])
			for id: String in Weapons.MELEE_ORDER + Weapons.GUN_ORDER:
				var info := Weapons.info(id)
				var is_gun := Weapons.GUNS.has(id)
				var owned := Game.arms_owned.has(id)
				var using := (Game.gun if is_gun else Game.melee) == id
				var price := int(info.price)
				var btn := SettingsPanel.button("Đang mang" if using else ("Mang theo" if owned else "Mua · %d" % price), 16)
				btn.disabled = using or (not owned and Game.gold < price)
				var wid := id
				btn.pressed.connect(func() -> void:
					if not Game.arms_owned.has(wid):
						Game.add_gold(-price)
						Game.arms_owned.append(wid)
						Sfx.play("coin")
					world.call("equip_weapon", wid)
					Game.save_game()
					refresh())
				var stats := "Sát thương %d%s  ·  tầm %d m  ·  nạp %.1f giây" % [int(info.dmg), " × %d viên" % int(info.pellets) if is_gun and int(info.pellets) > 1 else "", int(info.range), float(info.reload)] if is_gun \
					else "Sát thương %d  ·  tầm %.1f m  ·  nhịp %d%%" % [int(info.dmg), float(info.reach), int(float(info.rate) * 100.0)]
				_row("%s%s" % [str(info.name), "  (súng)" if is_gun else ""], "%s\n%s" % [str(info.desc), stats], [btn])
		"ship", "gear":
			var tbl: Dictionary = Economy.SHIP_UPGRADES if _tab == "ship" else Economy.GEAR
			var order: Array = Economy.SHIP_UPG_ORDER if _tab == "ship" else Economy.GEAR_ORDER
			var res_line: Array = []
			for r: String in Economy.RES_ORDER:
				res_line.append("%s %d" % [Economy.res_name(r), int(Game.res.get(r, 0))])
			_body.add_child(SettingsPanel.label("Đang có: " + "  ·  ".join(res_line), 15))
			for id: String in order:
				var lv := Economy.level(_tab, id)
				var mx := int(tbl[id]["max"])
				var b := SettingsPanel.button("Đã tối đa" if lv >= mx else "Nâng cấp", 16)
				var c := Economy.cost(_tab, id)
				b.disabled = lv >= mx or not Economy.can_pay(c)
				var kind: String = _tab
				b.pressed.connect(func() -> void:
					var err := Economy.buy_upgrade(kind, id)
					if err != "":
						Game.say(err)
					else:
						Sfx.play("coin")
						Game.say("%s lên cấp %d." % [str(tbl[id]["name"]), Economy.level(kind, id)])
						if kind == "ship" and world != null:
							world.call("refresh_player_ship")
						elif world != null:
							world.call("apply_gear")
					refresh())
				var sub := "%s  ·  cấp %d/%d" % [str(tbl[id]["desc"]), lv, mx]
				if lv < mx:
					sub += "  ·  giá: " + Economy.cost_text(c)
				_row(str(tbl[id]["name"]), sub, [b])
