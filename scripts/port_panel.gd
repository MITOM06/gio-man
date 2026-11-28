class_name PortPanel
extends PanelContainer
## Bảng cảng: chợ (mua bán hàng hoá), nâng cấp tàu, trang bị nhân vật.

signal closed

const GOLD := Color(1.0, 0.84, 0.35)
const CREAM := Color(1.0, 0.96, 0.86)

var world: Node
var port_index := 0
var port_name := ""
var _body: VBoxContainer
var _head: Label
var _tab := "market"


func _ready() -> void:
	add_theme_stylebox_override("panel", SettingsPanel.style())
	custom_minimum_size = Vector2(980, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_head = SettingsPanel.label("", 24, GOLD)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	for t: Array in [["market", "Chợ"], ["ship", "Nâng cấp tàu"], ["gear", "Trang bị"]]:
		var b := SettingsPanel.button(str(t[1]), 18)
		var id: String = t[0]
		b.pressed.connect(func() -> void:
			_tab = id
			refresh())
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


func open(index: int, name_: String, tab := "market") -> void:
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


func refresh() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_head.text = "%s  ·  Vàng: %s  ·  Kho: %d/%d" % [port_name, HUD.fmt(Game.gold), Economy.cargo(), Economy.capacity()]
	match _tab:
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
