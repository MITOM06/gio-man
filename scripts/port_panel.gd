class_name PortPanel
extends PanelContainer
## Bảng cảng: chợ (mua bán hàng hoá), nâng cấp tàu, trang bị và trang phục nhân vật, trang trí tàu.

signal closed

const GOLD := UIStyle.BRASS
const CREAM := UIStyle.BONE

var world: Node
var port_index := 0
var port_name := ""
var ashore := true            # mở từ trên bờ (đủ tab) hay từ buồng giam giữa biển (chỉ tù binh)
var _body: VBoxContainer
var _head: Label
var _purse: Label
var _cargo: Label
var _tab := "market"
var _tab_buttons := {}
var _pick := {}                # tab Trang trí: bộ sơn / buồm / cờ đang xem thử (chưa mua)
var _suit := ""                # tab Trang phục: bộ đang xem thử
var _prev_pivot: Node3D        # tàu / người xem thử trong khung bên trái
var _prev_yaw := 0.6
static var _icons := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", SettingsPanel.style())
	custom_minimum_size = Vector2(1120, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	top.add_theme_constant_override("separation", 18)
	_head = UIStyle.title("", 30)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(20, 30)
	coin.draw.connect(func() -> void: UIStyle.draw_coin(coin, Vector2(10, coin.size.y * 0.5), 9.0))
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	ch.add_child(coin)
	_purse = UIStyle.label("", 22, UIStyle.BONE, "bold")
	ch.add_child(_purse)
	top.add_child(ch)
	_cargo = UIStyle.label("", 17, UIStyle.MUTED, "medium")
	top.add_child(_cargo)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	for t: Array in [["market", "Chợ"], ["crew", "Thuỷ thủ"], ["prisoners", "Tù binh"], ["ship", "Nâng cấp tàu"], ["ammo", "Đạn pháo"], ["arms", "Vũ khí"], ["gear", "Trang bị"], ["outfit", "Trang phục"], ["fleet", "Hạm đội"], ["paint", "Trang trí"]]:
		var b := SettingsPanel.button(tr(str(t[1]), &"tab" if t[0] == "crew" else &""), 18)   # "Thuỷ thủ" tab = "Crew", khác người "Sailor"
		var id: String = t[0]
		b.pressed.connect(func() -> void:
			if id == "paint" and _tab != "paint":
				_pick = Game.paint.duplicate()
			if id == "outfit" and _tab != "outfit":
				_suit = Game.outfit
				_prev_yaw = 0.35
			_tab = id
			refresh())
		_tab_buttons[id] = b
		tabs.add_child(b)
	var close := SettingsPanel.button(tr("Đóng [Esc]"), 18)
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)
	v.add_child(tabs)
	v.add_child(UIStyle.rule())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(1072, 500)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	sc.add_child(_body)
	# Đóng bảng thì bỏ tàu xem thử (khỏi giữ một con tàu và khung vẽ riêng trong bộ nhớ).
	visibility_changed.connect(func() -> void:
		if not visible and is_instance_valid(_prev_pivot):
			for c in _body.get_children():
				_body.remove_child(c)
				c.queue_free())


var _fresh := ""        # vũ khí vừa mua, đang hỏi mang luôn hay gửi về kho


func open(index: int, name_: String, tab := "market", ashore_ := true) -> void:
	_fresh = ""
	ashore = ashore_
	port_index = index
	port_name = name_
	_tab = tab
	_pick = Game.paint.duplicate()
	_suit = Game.outfit
	if tab == "outfit":
		_prev_yaw = 0.35
	visible = true
	refresh()


func _process(delta: float) -> void:
	if visible and is_instance_valid(_prev_pivot):
		_prev_yaw += delta * 0.3
		_prev_pivot.rotation.y = _prev_yaw


func _row(title: String, sub: String, buttons: Array) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.card())
	var h := HBoxContainer.new()
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(SettingsPanel.label(title, 20, CREAM, "bold"))
	if sub != "":
		v.add_child(SettingsPanel.label(sub, 15, UIStyle.MUTED))
	# Nút bị khoá thì nói rõ vì sao.
	var whys: Array = []
	for bb: Button in buttons:
		if bb.disabled and bb.has_meta("why") and str(bb.get_meta("why")) != "" and not whys.has(bb.get_meta("why")):
			whys.append(bb.get_meta("why"))
			bb.tooltip_text = bb.get_meta("why")
	if not whys.is_empty():
		v.add_child(SettingsPanel.label("  ·  ".join(whys), 15, UIStyle.RED, "medium"))
	for b: Button in buttons:
		b.custom_minimum_size = Vector2(150, 0)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	_body.add_child(p)


func _hire(n: int, mx: int) -> void:
	var got := Crew.hire(mini(n, Game.gold / Crew.HIRE_PRICE), mx)
	if got > 0:
		Game.add_gold(-got * Crew.HIRE_PRICE)
		Sfx.play("coin")
		Game.say(tr("Đã thuê %d thuỷ thủ. Họ đang lên tàu.") % got)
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
		Game.say(tr("Mua %d thùng thuốc nổ gài tàu (có %d/%d).") % [k, Game.charges, PowderKeg.MAX])
		Game.save_game()
	refresh()


## Mua đạn cho tàu (AB1, tab Đạn pháo).
func _buy_ammo(kind: String, n: int) -> void:
	var k := Ammo.buy(kind, n)
	if k > 0:
		Sfx.play("coin")
		Game.say(tr("Đã mua %s × %d (kho có %d/%d).") % [tr(str(Ammo.INFO[kind].name)).to_lower(), k, Ammo.count(kind), Ammo.cap(kind)])
		Game.save_game()
	refresh()


## Đạn cho các khẩu súng tay mình có (AT2.8).
func _bullet_rows() -> void:
	for kind: String in Bullets.ORDER:
		var info: Dictionary = Bullets.INFO[kind]
		if not Bullets.usable(kind):
			continue
		var price := int(info.price)
		var room := int(info.cap) - Bullets.count(kind)
		var btns: Array = []
		for n: int in [int(info.lot), room]:
			var k := Bullets.can_buy(kind, n)
			var show := k if k > 0 else clampi(room, 1, int(info.lot))
			var b := SettingsPanel.button((tr("Mua %d · %d") % [show, show * price]) if btns.is_empty() else tr("Mua đầy · %d") % (k * price), 16)
			b.disabled = k < 1
			b.set_meta("why", tr("Túi đạn đã đầy") if room < 1 else _short(price))
			b.pressed.connect(func() -> void:
				if Bullets.buy(kind, k) > 0:
					Sfx.play("coin")
					Game.save_game()
				refresh())
			btns.append(b)
		_row(tr("%s  (%s)  ·  có %d/%d") % [tr(str(info.name)), tr(str(Weapons.GUNS[str(info.gun)].name)).to_lower(), Bullets.count(kind), int(info.cap)],
			tr("%s  ·  %d vàng một viên") % [tr(str(info.desc)), price], btns)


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
	_head.text = port_name if in_port else tr("Trên tàu")
	_purse.text = HUD.fmt(Game.gold)
	_cargo.text = tr("Kho: %d/%d") % [Economy.cargo(), Economy.capacity()]
	for id2: String in _tab_buttons:
		UIStyle.style_tab(_tab_buttons[id2], id2 == _tab)
	match _tab:
		"paint":
			_build_paint()
		"outfit":
			_build_outfits()
		"home":
			_body.add_child(SettingsPanel.label(tr("Căn cứ của bạn. Công trình hiện ra trên đảo theo cấp."), 15))
			var waiting := Home.chest()
			if Home.level("quan") > 0:
				var take := SettingsPanel.button(tr("Thu %s vàng") % HUD.fmt(waiting), 16)
				take.disabled = waiting <= 0
				take.set_meta("why", tr("Hòm đang trống"))
				take.pressed.connect(func() -> void:
					Home.collect()
					Sfx.play("coin")
					Game.save_game()
					refresh())
				_row(tr("Hòm tiền của quán"), tr("Đang có %s vàng.") % HUD.fmt(waiting), [take])
			for bid: String in Home.ORDER:
				var lv := Home.level(bid)
				var c := Home.cost(bid)
				var b := SettingsPanel.button(tr("Đã tối đa") if c == 0 else "%s · %s" % [tr("Xây") if lv == 0 else tr("Nâng cấp"), HUD.fmt(c)], 16)
				b.disabled = c == 0 or Game.gold < c
				b.set_meta("why", _short(c) if c > 0 else "")
				var which := bid
				b.pressed.connect(func() -> void:
					if Home.build(which):
						Sfx.play("coin")
						Game.say(tr("%s lên cấp %d.") % [tr(str(Home.BUILDINGS[which]["name"])), Home.level(which)])
						if world != null:
							world.call("on_home_built")
					refresh())
				_row(tr("%s  ·  cấp %d/%d") % [tr(str(Home.BUILDINGS[bid]["name"])), lv, Home.MAX_LEVEL], tr(str(Home.BUILDINGS[bid]["desc"])), [b])
		"market":
			_body.add_child(SettingsPanel.label(tr("Giá đổi theo từng cảng và từng ngày. Mua rẻ chỗ này, bán đắt chỗ khác."), 15))
			_loot_rows()
			for id: String in Economy.RES_ORDER:
				var have := int(Game.res.get(id, 0))
				var buy_p := Economy.price(id, port_index, false)
				var sell_p := Economy.price(id, port_index, true)
				var b1 := SettingsPanel.button(tr("Mua 5 · %d") % (buy_p * 5), 16)
				b1.disabled = Game.gold < buy_p * 5 or Economy.cargo() + 5 > Economy.capacity()
				b1.set_meta("why", tr("Kho đầy") if Economy.cargo() + 5 > Economy.capacity() else _short(buy_p * 5))
				b1.pressed.connect(func() -> void:
					Game.add_gold(-buy_p * 5)
					Economy.add_res(id, 5)
					Sfx.play("coin")
					refresh())
				var b2 := SettingsPanel.button(tr("Bán 5 · %d") % (sell_p * 5), 16)
				b2.disabled = have < 5
				b2.set_meta("why", tr("Chưa đủ 5 để bán") if have > 0 else "")
				b2.pressed.connect(func() -> void:
					Game.res[id] = int(Game.res.get(id, 0)) - 5
					Game.add_gold(sell_p * 5)
					Sfx.play("coin")
					refresh())
				var b3 := SettingsPanel.button(tr("Bán hết"), 16)
				b3.disabled = have <= 0
				b3.pressed.connect(func() -> void:
					var n := int(Game.res.get(id, 0))
					Game.res[id] = 0
					Game.add_gold(sell_p * n)
					Sfx.play("coin")
					refresh())
				var kind := tr("hàng buôn") if bool(Economy.RES[id]["trade"]) else tr("vật liệu nâng cấp")
				_row(tr("%s  ·  có %d") % [tr(Economy.res_name(id)), have], tr("%s  ·  cảng bán %d / mua lại %d mỗi đơn vị") % [kind, buy_p, sell_p], [b1, b2, b3])
		"crew":
			var s: Ship = world.get("player_ship") if world != null else null
			var mx: int = s.crew_max if s != null else 0
			var have := Game.crew.size()
			_body.add_child(SettingsPanel.label(tr("Thuỷ thủ đứng đúng vị trí: lái, mỗi khẩu pháo hai người nạp, kéo buồm, chòi quan sát, còn lại dự bị. Người chết là mất, phải thuê người mới."), 15))
			var room := maxi(0, mx - have)
			var b1 := SettingsPanel.button(tr("Thuê 1 · %d") % Crew.HIRE_PRICE, 16)
			b1.disabled = room < 1 or Game.gold < Crew.HIRE_PRICE
			b1.set_meta("why", tr("Tàu đã đủ người") if room < 1 else _short(Crew.HIRE_PRICE))
			b1.pressed.connect(func() -> void: _hire(1, mx))
			var n_all := mini(room, Game.gold / Crew.HIRE_PRICE)
			var b2 := SettingsPanel.button(tr("Thuê đủ · %d") % (n_all * Crew.HIRE_PRICE), 16)
			b2.disabled = n_all < 1
			b2.pressed.connect(func() -> void: _hire(n_all, mx))
			_row(tr("Thuỷ thủ trên tàu: %d / %d") % [have, mx], tr("%d vàng mỗi người, không lương. Tối đa theo số vị trí trên tàu đang dùng.") % Crew.HIRE_PRICE, [b1, b2])
		"ammo":
			# Kho gần cạn mà không đủ vàng: cảng cho không ít đạn tròn (như lúc cập bến).
			var free := Ammo.relief()
			if free != "":
				Game.say(free)
				Game.save_game()
			_body.add_child(SettingsPanel.label(tr("Pháo bắn viên nào trừ viên đó trong kho, hết loại nào thì không bắn được loại đó. Sức chứa theo cỡ tàu đang dùng. Hết tiền mà kho đạn tròn gần cạn thì cảng cho không %d viên.") % Ammo.RELIEF, 15))
			for kind: String in Ammo.ORDER:
				var info: Dictionary = Ammo.INFO[kind]
				var price := int(info.price)
				var room_a := Ammo.cap(kind) - Ammo.count(kind)
				var why := Ammo.lock_reason(kind)
				if why == "":
					why = tr("Kho loại này đã đầy") if room_a < 1 else _short(price)
				# Nút mua lẻ: một lô, hoặc ít hơn nếu kho / túi chỉ còn chừng đó.
				var k1 := Ammo.can_buy(kind, int(info.lot))
				var show1 := k1 if k1 > 0 else clampi(room_a, 1, int(info.lot))
				var ab1 := SettingsPanel.button(tr("Mua %d · %d") % [show1, show1 * price], 16)
				ab1.disabled = k1 < 1
				ab1.set_meta("why", why)
				ab1.pressed.connect(func() -> void: _buy_ammo(kind, k1))
				var k_all := Ammo.can_buy(kind, room_a)
				var ab2 := SettingsPanel.button(tr("Mua đầy · %d") % (k_all * price), 16)
				ab2.disabled = k_all < 1
				ab2.pressed.connect(func() -> void: _buy_ammo(kind, k_all))
				_row(tr("%s  ·  có %d/%d") % [tr(str(info.name)), Ammo.count(kind), Ammo.cap(kind)], tr("%s  ·  %d vàng một %s") % [tr(str(info.desc)), price, tr(str(info.unit))], [ab1, ab2])
		"prisoners":
			var ps: Ship = world.get("player_ship") if world != null else null
			var cap: int = Crew.brig_cap(ps) if ps != null else 0
			var have_p := Game.prisoners.size()
			_body.add_child(SettingsPanel.label(tr("Địch đầu hàng thì một phần xin theo bạn, phần còn lại vào buồng giam. Bán thì phải về cảng; giữa biển chỉ xử hoặc thả, xử được ít tiền hơn."), 15))
			var btns: Array = []
			var notes: Array = []
			for a: Array in [["sell", tr("Bán hết · %d") % (have_p * Crew.PRISONER_PRICE)], ["execute", tr("Xử hết · %d") % (have_p * Crew.PRISONER_BOUNTY)], ["free", tr("Thả hết")]]:
				var b := SettingsPanel.button(str(a[1]), 16)
				var kind: String = a[0]
				var why_p := str(world.call("prisoner_block", kind)) if world != null and have_p > 0 else ""
				b.disabled = have_p == 0 or why_p != ""
				if why_p != "":
					b.tooltip_text = why_p
					notes.append(why_p)
				b.pressed.connect(func() -> void:
					world.call("prisoner_action", kind, Game.prisoners.size())
					refresh())
				btns.append(b)
			_row(tr("Tù binh: %d / %d") % [have_p, cap], tr("Bán %d vàng mỗi người, hoặc xử lấy %d vàng tiền thưởng.") % [Crew.PRISONER_PRICE, Crew.PRISONER_BOUNTY], btns)
			for note: String in notes:
				_body.add_child(SettingsPanel.label(note, 15))
		"fleet":
			_body.add_child(SettingsPanel.label(tr("Tàu chiếm được gửi về đây (chọn \"Gửi tàu về hạm đội\" sau khi chiếm). Chuyến đi tính theo thời gian bạn đang chơi."), 15))
			if Game.fleet.is_empty():
				_body.add_child(SettingsPanel.label(tr("Chưa có tàu nào."), 17))
			for i in Game.fleet.size():
				var e: Dictionary = Game.fleet[i]
				var idx := i
				var m := str(e.mission)
				var btns: Array = []
				var title := tr("%s (tàu %d)") % [tr(Fleet.ship_name(e)), i + 1]
				var sub_text := ""
				if m == "":
					var lines: Array = []
					for id: String in Fleet.MISSION_ORDER:
						var info: Dictionary = Fleet.MISSIONS[id]
						lines.append(tr("%s %d phút: ~%d vàng, mất tàu %d%%  (%s)") % [tr(str(info.name)), int(info.minutes), Fleet.expected_gold(e, id), int(round(Fleet.risk(e, id) * 100.0)), tr(str(info.desc))])
						var b := SettingsPanel.button(tr(str(info.name)), 15)
						var mid := id
						b.pressed.connect(func() -> void:
							Fleet.send(idx, mid)
							Game.save_game()
							refresh())
						btns.append(b)
					var s := SettingsPanel.button(tr("Bán %d") % Fleet.sell_price(e), 15)
					s.pressed.connect(func() -> void:
						Fleet.sell(idx)
						Sfx.play("coin")
						Game.save_game()
						refresh())
					btns.append(s)
					sub_text = "\n".join(lines)
				else:
					sub_text = tr("Đang %s, còn %d phút %02d giây.") % [tr(str(Fleet.MISSIONS[m].name)).to_lower(), int(e.left) / 60, int(e.left) % 60]
				_row(title, sub_text, btns)
		"arms":
			_body.add_child(SettingsPanel.label(tr("Mang một món cận chiến và một khẩu súng: [1] rút kiếm, [2] rút súng. Món còn lại nằm ở kho vũ khí trong phòng thuyền trưởng, muốn đổi thì về đó."), 15))
			# Thùng thuốc nổ gài tàu (L3): mua lẻ, mang tối đa PowderKeg.MAX.
			var kg := Game.charges
			var room_k := PowderKeg.MAX - kg
			var kb1 := SettingsPanel.button(tr("Mua 1 · %d") % PowderKeg.PRICE, 16)
			kb1.disabled = room_k < 1 or Game.gold < PowderKeg.PRICE
			kb1.set_meta("why", tr("Đã mang tối đa") if room_k < 1 else _short(PowderKeg.PRICE))
			kb1.pressed.connect(func() -> void: _buy_charges(1))
			var n_k := mini(room_k, Game.gold / PowderKeg.PRICE)
			var kb2 := SettingsPanel.button(tr("Mua đủ · %d") % (maxi(n_k, 0) * PowderKeg.PRICE), 16)
			kb2.disabled = n_k < 1
			kb2.pressed.connect(func() -> void: _buy_charges(n_k))
			_row(tr("Thùng thuốc nổ gài tàu  ·  có %d/%d") % [kg, PowderKeg.MAX],
				tr("Đứng trên tàu địch bấm G: châm ngòi %d giây rồi nổ dây chuyền trên boong. Gài trong kho thuốc súng của nó (F) thì cả tàu nổ tung.\nChiếm được tàu địch cũng lấy thêm một thùng.") % int(PowderKeg.FUSE), [kb1, kb2])
			_gadget_rows()
			_bullet_rows()
			for id: String in Weapons.MELEE_ORDER + Weapons.GUN_ORDER:
				var info := Weapons.info(id)
				var is_gun := Weapons.GUNS.has(id)
				var owned := Game.arms_owned.has(id)
				var using := (Game.gun if is_gun else Game.melee) == id
				var price := int(info.price)
				var btns: Array = _arms_buttons(id, using, owned, price)
				var stats := tr("Sát thương %d%s  ·  tầm %d m  ·  nạp %.1f giây") % [int(info.dmg), tr(" × %d viên") % int(info.pellets) if is_gun and int(info.pellets) > 1 else "", int(info.range), float(info.reload)] if is_gun \
					else tr("Sát thương %d  ·  tầm %.1f m  ·  nhịp %d%%") % [int(info.dmg), float(info.reach), int(float(info.rate) * 100.0)]
				_row("%s%s" % [tr(str(info.name)), tr("  (súng)") if is_gun else ""], "%s\n%s" % [tr(str(info.desc)), stats], btns)
		"ship", "gear":
			if _tab == "gear":
				for hid: String in Gadgets.HEALS:
					_item_row(hid)
			var tbl: Dictionary = Economy.SHIP_UPGRADES if _tab == "ship" else Economy.GEAR
			var order: Array = Economy.SHIP_UPG_ORDER if _tab == "ship" else Economy.GEAR_ORDER
			var res_line: Array = []
			for r: String in Economy.RES_ORDER:
				res_line.append("%s %d" % [tr(Economy.res_name(r)), int(Game.res.get(r, 0))])
			_body.add_child(SettingsPanel.label(tr("Đang có: %s") % "  ·  ".join(res_line), 15))
			for id: String in order:
				var lv := Economy.level(_tab, id)
				var mx := int(tbl[id]["max"])
				var b := SettingsPanel.button(tr("Đã tối đa") if lv >= mx else tr("Nâng cấp"), 16)
				var c := Economy.cost(_tab, id)
				b.disabled = lv >= mx or not Economy.can_pay(c)
				if lv < mx and b.disabled:
					b.set_meta("why", _lack(c))
				var block := Economy.upgrade_block(_tab, id)
				if block != "":
					b.disabled = true
					b.set_meta("why", block)
				var kind: String = _tab
				b.pressed.connect(func() -> void:
					var err := str(world.call("yard_block")) if kind == "ship" and world != null else ""
					if err == "":
						err = Economy.buy_upgrade(kind, id)
					if err != "":
						Game.say(err)
					else:
						Sfx.play("coin")
						Game.say(tr("%s lên cấp %d.") % [tr(str(tbl[id]["name"])), Economy.level(kind, id)])
						if kind == "ship" and world != null:
							world.call("refresh_player_ship")
						elif world != null:
							world.call("apply_gear")
					refresh())
				var sub := tr("%s  ·  cấp %d/%d") % [tr(str(tbl[id]["desc"])), lv, mx]
				if lv < mx:
					sub += "  ·  " + tr("giá: %s") % tr(Economy.cost_text(c))
				_row(tr(str(tbl[id]["name"])), sub, [b])


## Đồ lấy trong nhà dân: người mua đồ cũ trả giá (tại đảo có chủ mất đồ thì bị ép giá), và que cạy khoá.
func _loot_rows() -> void:
	var here := ""
	if world != null and port_index >= 0 and port_index < (world.get("islands") as Array).size():
		here = str((world.get("islands")[port_index] as Island).def["id"])
	var bag := {}
	for q: Array in Burglary.book()["sack"]:
		var k := "%s:%s" % [q[0], "" if q[1] == here else "x"]
		bag[k] = [q[0], q[1], int((bag.get(k, ["", "", 0]) as Array)[2]) + 1]
	if not bag.is_empty():
		var parts: Array = []
		for k: String in bag:
			parts.append("%s ×%d" % [tr(str(Burglary.ITEMS[bag[k][0]]["name"])), bag[k][2]])
		var b := SettingsPanel.button(tr("Bán hết · %d") % Burglary.sack_value(here), 16)
		b.pressed.connect(func() -> void:
			Burglary.sell(here)
			Sfx.play("coin")
			refresh())
		_row(tr("Người mua đồ cũ"), "%s. %s" % [", ".join(parts), tr("Đồ lấy ở chính đảo này chỉ được trả sáu phần mười giá.")], [b])
	var have := int(Burglary.book()["picks"])
	var b1 := SettingsPanel.button(tr("Mua 1 · %d") % Burglary.PICK_PRICE, 16)
	b1.disabled = have >= Burglary.PICK_MAX or Game.gold < Burglary.PICK_PRICE
	b1.set_meta("why", tr("Túi đã đầy") if have >= Burglary.PICK_MAX else _short(Burglary.PICK_PRICE))
	b1.pressed.connect(func() -> void:
		Game.add_gold(-Burglary.PICK_PRICE)
		Burglary.book()["picks"] = have + 1
		Sfx.play("coin")
		refresh())
	_row(tr("Que cạy khoá  ·  có %d/%d") % [have, Burglary.PICK_MAX], tr("Dùng để mở cửa và rương khoá. Vặn sai chỗ lâu thì que gãy."), [b1])


## Nút của một món vũ khí. Mua xong thì hỏi mang luôn hay gửi về kho; món đang ở kho thì không đổi được ở cảng (AQ6).
func _arms_buttons(id: String, using: bool, owned: bool, price: int) -> Array:
	if owned and not using and id == _fresh:
		var take := SettingsPanel.button(tr("Mang luôn"), 16)
		take.pressed.connect(func() -> void: arms_new(true))
		var keep := SettingsPanel.button(tr("Gửi về kho"), 16)
		keep.pressed.connect(func() -> void: arms_new(false))
		return [take, keep]
	var btn := SettingsPanel.button(tr("Đang mang") if using else (tr("Ở kho trên tàu") if owned else tr("Mua · %d") % price), 16)
	btn.disabled = owned or Game.gold < price
	btn.set_meta("why", "" if owned else _short(price))
	btn.pressed.connect(func() -> void: arms_buy(id))
	return [btn]


func arms_buy(id: String) -> void:
	var price := int(Weapons.info(id).price)
	if Game.arms_owned.has(id) or Game.gold < price:
		return
	Game.add_gold(-price)
	Game.arms_owned.append(id)
	_fresh = id
	Sfx.play("coin")
	Game.save_game()
	refresh()


## Món vừa mua: mang luôn, hay để anh em đem về kho trên tàu.
func arms_new(carry: bool) -> void:
	if _fresh != "" and carry:
		world.call("equip_weapon", _fresh)
		Game.save_game()
	elif _fresh != "":
		Game.say(tr("Anh em đem %s về treo ở kho vũ khí trong phòng thuyền trưởng.") % tr(str(Weapons.info(_fresh).name)))
	_fresh = ""
	refresh()


func _short(price: int) -> String:
	return tr("Còn thiếu %s vàng") % HUD.fmt(price - Game.gold) if Game.gold < price else ""


# ---------- Trang trí tàu ----------

## Còn thiếu bao nhiêu để trả giá c.
func _lack(c: Dictionary) -> String:
	var lack := {}
	for k: String in c:
		var have := Game.gold if k == "gold" else int(Game.res.get(k, 0))
		if have < int(c[k]):
			lack[k] = int(c[k]) - have
	return tr("Còn thiếu: %s") % Economy.cost_text(lack)


# ---------- Trang phục (AK4) ----------

## Trái: người thật mặc thử, xoay chậm. Phải: mỗi hàng một bậc, viền thẻ mang màu bậc.
func _build_outfits() -> void:
	if not Wardrobe.LIST.has(_suit):
		_suit = Game.outfit
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	_body.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 6)
	h.add_child(left)
	_suit_preview(left)
	var rank: Dictionary = Wardrobe.TIERS[Wardrobe.tier(_suit)]
	left.add_child(SettingsPanel.label(tr(str(Wardrobe.LIST[_suit]["name"])), 21, rank["color"], "bold"))
	left.add_child(SettingsPanel.label("%s  ·  %s" % [tr(str(rank["name"])), Wardrobe.stat_text(_suit)], 15))
	var mine := Wardrobe.owns(_suit)
	var on := Game.outfit == _suit
	var ok := mine or Economy.can_pay(Wardrobe.cost(_suit))
	if not ok:
		left.add_child(SettingsPanel.label(_lack(Wardrobe.cost(_suit)), 15, UIStyle.RED, "medium"))
	var b := SettingsPanel.button(tr("Đang mặc") if on else (tr("Mặc bộ này") if mine else tr("Mua và mặc")), 17)
	b.disabled = on or not ok
	b.pressed.connect(suit_wear)
	left.add_child(b)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	h.add_child(grid)
	for t in Wardrobe.TIERS.size():
		var lb := SettingsPanel.label(tr(str(Wardrobe.TIERS[t]["name"])), 15, Wardrobe.TIERS[t]["color"], "bold")
		lb.custom_minimum_size = Vector2(92, 0)
		lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(lb)
		var ids := Wardrobe.ORDER.filter(func(id: String) -> bool: return Wardrobe.tier(id) == t)
		for i in 3:
			grid.add_child(_suit_card(ids[i]) if i < ids.size() else Control.new())


func _suit_card(id: String) -> Button:
	var col: Color = Wardrobe.TIERS[Wardrobe.tier(id)]["color"]
	var picked := id == _suit
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(204, 80)
	for st: String in ["normal", "hover", "pressed"]:
		var bg := UIStyle.HOVER if picked or st == "hover" else UIStyle.RAISED
		b.add_theme_stylebox_override(st, UIStyle.box(bg, Color(col, 1.0 if picked else 0.45), 2 if picked else 1, 8.0))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var state := tr("Đang mặc") if Game.outfit == id else (tr("Đã có") if Wardrobe.owns(id) else Economy.cost_text(Wardrobe.cost(id)))
	for line: Array in [[tr(str(Wardrobe.LIST[id]["name"])), 16, col, "bold"], [Wardrobe.stat_text(id), 13, CREAM, "body"], [state, 13, UIStyle.GREEN if Wardrobe.owns(id) else UIStyle.MUTED, "medium"]]:
		var l := SettingsPanel.label(line[0], line[1], line[2], line[3])
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	b.pressed.connect(func() -> void: suit_pick(id))
	return b


## Chọn một bộ để xem thử (dùng cả cho kịch bản kiểm thử).
func suit_pick(id: String) -> void:
	if Wardrobe.LIST.has(id):
		_suit = id
		refresh()


## Mua bộ đang xem thử (nếu chưa có) rồi mặc luôn.
func suit_wear() -> void:
	var had := Wardrobe.owns(_suit)
	var err := Wardrobe.wear(_suit)
	if err != "":
		Game.say(err)
	else:
		if not had:
			Sfx.play("coin")
		if world != null:
			world.call("apply_gear")
	refresh()


## Người chơi mặc bộ đang chọn, đứng trước phông tối.
func _suit_preview(parent: Control) -> void:
	var box := SubViewportContainer.new()
	box.custom_minimum_size = Vector2(300, 372)
	box.stretch = true
	parent.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(300, 372)
	box.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.17, 0.20, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.80, 0.90)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for li: Array in [[Vector3(-32, 32, 0), Color(1.0, 0.93, 0.82), 1.5], [Vector3(-15, -150, 0), Color(0.62, 0.76, 1.0), 0.9]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = li[0]
		sun.light_color = li[1]
		sun.light_energy = li[2]
		vp.add_child(sun)
	_prev_pivot = Node3D.new()
	_prev_pivot.rotation.y = _prev_yaw
	vp.add_child(_prev_pivot)
	var me := Human.create(Wardrobe.look(_suit))
	_prev_pivot.add_child(me)
	me.play(Human.A_IDLE)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0, 1.02, 4.7)
	cam.rotation_degrees = Vector3(-1.0, 0, 0)
	vp.add_child(cam)
	cam.current = true


func _build_paint() -> void:
	if _pick.is_empty():
		_pick = Game.paint.duplicate()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	_body.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	h.add_child(left)
	_paint_preview(left)
	var lines: Array = []
	for s: String in Paint.SLOTS:
		var id := str(_pick[s])
		var state := tr("đang dùng") if str(Game.paint[s]) == id else (tr("đã có") if Paint.owns(s, id) else tr("%s vàng") % HUD.fmt(Paint.price(s, id)))
		lines.append("%s: %s  (%s)" % [tr(str(Paint.SLOT_NAME[s])), tr(str(Paint.table(s)[id]["name"])), state])
	left.add_child(SettingsPanel.label("\n".join(lines), 15))
	left.add_child(SettingsPanel.label(tr("Bấm ô bên phải để xem thử. Món đã mua dùng lại miễn phí."), 13, Color(0.85, 0.8, 0.65)))
	var cost := Paint.cost(_pick)
	var same := Paint.clean(_pick) == Paint.clean(Game.paint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	left.add_child(row)
	var buy := SettingsPanel.button(tr("Đang dùng") if same else (tr("Dùng (đã có)") if cost == 0 else tr("Mua và dùng · %s") % HUD.fmt(cost)), 17)
	buy.disabled = same or Game.gold < cost
	buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy.pressed.connect(paint_buy)
	row.add_child(buy)
	var back := SettingsPanel.button(tr("Về như cũ"), 17)
	back.disabled = same
	back.pressed.connect(func() -> void:
		_pick = Game.paint.duplicate()
		refresh())
	row.add_child(back)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	h.add_child(right)
	for s: String in Paint.SLOTS:
		right.add_child(SettingsPanel.label(tr(str(Paint.SLOT_NAME[s])), 16, GOLD))
		var grid := GridContainer.new()
		grid.columns = 9
		grid.add_theme_constant_override("h_separation", 5)
		grid.add_theme_constant_override("v_separation", 5)
		right.add_child(grid)
		for id: String in Paint.order(s):
			grid.add_child(_swatch(s, id))


## Chọn một món để xem thử (dùng cả cho kịch bản kiểm thử).
func paint_pick(slot: String, id: String) -> void:
	if Paint.table(slot).has(id):
		_pick[slot] = id
		refresh()


## Mua những món chưa có trong bộ đang xem thử rồi sơn lại tàu.
func paint_buy() -> void:
	var no := str(world.call("yard_block")) if world != null else ""
	if no != "":
		Game.say(no)
		return
	var look := Paint.clean(_pick)
	var c := Paint.cost(look)
	if Game.gold < c:
		Game.say(tr("Không đủ vàng (thiếu %s).") % HUD.fmt(c - Game.gold))
		return
	if c > 0:
		Game.add_gold(-c)
	for s: String in Paint.SLOTS:
		var key := "%s:%s" % [s, look[s]]
		if str(look[s]) != "goc" and not Game.paint_owned.has(key):
			Game.paint_owned.append(key)
	Game.paint = look
	Sfx.play("coin")
	Game.save_game()
	if world != null:
		world.call("refresh_player_ship")
	Game.say(tr("Thợ xưởng đã sơn lại tàu cho bạn."))
	refresh()


func _swatch(slot: String, id: String) -> Button:
	var info: Dictionary = Paint.table(slot)[id]
	var using := str(Game.paint[slot]) == id
	var status := tr("Đang dùng") if using else (tr("Đã có") if Paint.owns(slot, id) else HUD.fmt(int(info["price"])))
	var b := Button.new()
	b.text = "%s\n%s" % [tr(str(info["name"])), status]
	b.icon = _swatch_icon(slot, id)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_font_size_override("font_size", 13)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(104, 0)
	var picked := str(_pick[slot]) == id
	var bg := UIStyle.HOVER if picked else UIStyle.RAISED
	var border := UIStyle.BRASS if picked else (Color(UIStyle.GREEN, 0.8) if using else Color(UIStyle.LINE, 0.25))
	for st: String in ["normal", "hover", "pressed"]:
		var sb := UIStyle.box(bg.lightened(0.08) if st == "hover" else bg, border, 2 if picked else 1, 4.0)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", GOLD if picked else CREAM)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.pressed.connect(func() -> void: paint_pick(slot, id))
	return b


## Ô màu nhỏ: thân tàu có dải viền, buồm (có sọc), hoặc lá cờ thu nhỏ.
func _swatch_icon(slot: String, id: String) -> Texture2D:
	var look := Paint.clean(_pick)
	look[slot] = id
	var spec := Game.current_spec()
	var key := "%s|%s|%s|%s" % [slot, id, str(spec["id"]), Paint.faction(look) if slot in ["hull", "stripe"] else ""]
	if _icons.has(key):
		return _icons[key]
	var img: Image
	if slot == "flag":
		img = (ShipBuilder._flag_tex(Paint.faction({"flag": id})) as ImageTexture).get_image()
		img.clear_mipmaps()
		img.resize(42, 28, Image.INTERPOLATE_BILINEAR)
	else:
		var col := ShipBuilder.colors(spec, Paint.faction(look))
		img = Image.create(42, 26, false, Image.FORMAT_RGB8)
		for y in 26:
			for x in 42:
				var c: Color
				if slot == "sail":
					c = col.sail
					if float(col.sail_n) > 0.0 and fmod(x / 42.0 * float(col.sail_n), 1.0) >= 0.5:
						c = col.sail2
					c = c.darkened(0.10 * float(y) / 26.0)
				else:
					c = col.hull
					var band := 6 if slot == "stripe" else 3
					if absi(y - 10) * 2 < band:
						c = col.stripe
					elif y > 20:
						c = Color(0.07, 0.06, 0.06)
				if x == 0 or y == 0 or x == 41 or y == 25:
					c = Color(0.05, 0.04, 0.03)
				img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_icons[key] = t
	return t


## Khung xem thử: tàu đang dùng khoác bộ trang trí đang chọn, xoay chậm trên mặt biển.
func _paint_preview(parent: Control) -> void:
	var box := SubViewportContainer.new()
	box.custom_minimum_size = Vector2(400, 255)
	box.stretch = true
	parent.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(400, 255)
	box.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.30, 0.50, 0.78)
	sm.sky_horizon_color = Color(0.78, 0.82, 0.86)
	sm.ground_horizon_color = Color(0.30, 0.42, 0.50)
	sm.ground_bottom_color = Color(0.06, 0.16, 0.24)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	vp.add_child(sun)
	var spec := Economy.apply_ship(Game.current_spec())
	var built := ShipBuilder.build(spec, Paint.faction(_pick))
	_prev_pivot = Node3D.new()
	_prev_pivot.rotation.y = _prev_yaw
	vp.add_child(_prev_pivot)
	_prev_pivot.add_child(built["root"] as Node3D)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000, 2000)
	sea.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.05, 0.20, 0.30)
	wm.roughness = 0.15
	wm.metallic_specular = 0.6
	sea.material_override = wm
	vp.add_child(sea)
	var L := float(spec["length"])
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.far = 3000.0
	var pos := Vector3(L * 2.1, L * 0.50, 0.0)
	var target := Vector3(0, L * 0.45, 0)
	cam.transform = Transform3D(Basis.looking_at(target - pos), pos)
	vp.add_child(cam)
	cam.current = true


## Ống thổi tiêu và đồ ném (T3, T4).
func _gadget_rows() -> void:
	var pipe := SettingsPanel.button(tr("Đã có") if Gadgets.has_pipe() else tr("Mua · %d") % Gadgets.PIPE_PRICE, 16)
	pipe.disabled = Gadgets.has_pipe() or Game.gold < Gadgets.PIPE_PRICE
	pipe.set_meta("why", "" if Gadgets.has_pipe() else _short(Gadgets.PIPE_PRICE))
	pipe.pressed.connect(func() -> void: _buy_gadget(Gadgets.PIPE))
	_row(tr("Ống thổi tiêu"), tr("Bắn tiêu không gây tiếng động. Đi bộ: [3] đổi món, [E] dùng."), [pipe])
	for id: String in Gadgets.ORDER:
		var it: Dictionary = Gadgets.ITEMS[id]
		var price := int(it.price)
		var btn := SettingsPanel.button(tr("Mua 1 · %d") % price, 16)
		var full := Gadgets.count(id) >= int(it.max)
		var no_pipe := bool(it.pipe) and not Gadgets.has_pipe()
		btn.disabled = full or no_pipe or Game.gold < price
		btn.set_meta("why", tr("Đã mang tối đa") if full else (tr("Cần ống thổi tiêu") if no_pipe else _short(price)))
		var gid := id
		btn.pressed.connect(func() -> void: _buy_gadget(gid))
		_row(tr("%s  ·  có %d/%d") % [tr(str(it.name)), Gadgets.count(id), int(it.max)], tr(str(it.desc)), [btn])


func _item_row(id: String) -> void:
	var it: Dictionary = Gadgets.spec(id)
	var price := int(it.price)
	var btn := SettingsPanel.button(tr("Mua 1 · %d") % price, 16)
	var full := Gadgets.count(id) >= int(it.max)
	btn.disabled = full or Game.gold < price
	btn.set_meta("why", tr("Đã mang tối đa") if full else _short(price))
	btn.pressed.connect(func() -> void: _buy_gadget(id))
	_row(tr("%s  ·  có %d/%d") % [tr(str(it.name)), Gadgets.count(id), int(it.max)], tr(str(it.desc)), [btn])


func _buy_gadget(id: String) -> void:
	if Gadgets.buy(id):
		Sfx.play("coin")
		Game.save_game()
	refresh()
