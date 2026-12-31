class_name MatePanel
extends PanelContainer
## Bảng thuyền phó: người đang có (chọn mang, nâng cấp, lên sao), người đang ghép mảnh,
## và ba người chờ ở quán rượu (chỉ khi đang ở cảng).

signal closed

const GOLD := UIStyle.BRASS

var world: Node
var ashore := false           # đang ở cảng: được chiêu mộ ở quán và đổi người
var port_index := 0
var _body: VBoxContainer
var _head: Label
var _tab := "mine"
var _tab_buttons := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", SettingsPanel.style())
	custom_minimum_size = Vector2(1120, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_head = UIStyle.title("", 30)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	for t: Array in [["mine", "Của bạn"], ["shards", "Ghép mảnh"], ["tavern", "Quán rượu"]]:
		var b := SettingsPanel.button(tr(str(t[1])), 18)
		var id: String = t[0]
		b.pressed.connect(func() -> void:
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


func open(ashore_: bool, port_index_: int, tab := "mine") -> void:
	ashore = ashore_
	port_index = port_index_
	_tab = tab
	visible = true
	refresh()


func _row(id: String, title: String, sub: String, buttons: Array) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.card(Mates.RARITY[int(Mates.info(id).r)].color))
	var h := HBoxContainer.new()
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(SettingsPanel.label(title, 20, Mates.RARITY[int(Mates.info(id).r)].color, "bold"))
	var s := SettingsPanel.label(sub, 15, UIStyle.MUTED)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size = Vector2(640, 0)
	v.add_child(s)
	for b: Button in buttons:
		b.custom_minimum_size = Vector2(170, 0)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	_body.add_child(p)


func _act(text: String, enabled: bool, what: Callable) -> Button:
	var b := SettingsPanel.button(text, 16)
	b.disabled = not enabled
	b.pressed.connect(func() -> void:
		what.call()
		Sfx.play("coin")
		if world != null:
			world.call("on_mate_changed")
		Game.save_game()
		refresh())
	return b


func _title(id: String) -> String:
	var m := Mates.info(id)
	return "%s  ·  %s" % [tr(str(m.name)), tr(str(Mates.RARITY[int(m.r)].name))]


func refresh() -> void:
	(_tab_buttons["tavern"] as Button).visible = ashore
	if _tab == "tavern" and not ashore:
		_tab = "mine"
	for t_id: String in _tab_buttons:
		UIStyle.style_tab(_tab_buttons[t_id], t_id == _tab)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_head.text = tr("THUYỀN PHÓ  ·  Vàng: %s") % HUD.fmt(Game.gold)
	match _tab:
		"mine":
			_body.add_child(SettingsPanel.label(tr("Thuyền phó cầm lái khi bạn rời bánh lái, hô khẩu lệnh và cộng sức cho tàu. Mỗi lúc mang một người."), 15))
			var order := HBoxContainer.new()
			order.add_theme_constant_override("separation", 10)
			order.add_child(SettingsPanel.label(tr("Gặp tàu địch trên đường:"), 16))
			for o: Array in [["danh", "Đánh rồi đi tiếp"], ["ne", "Né từ xa"]]:
				var key: String = o[0]
				var ob := _act(tr(str(o[1])), Game.mate_order != key, func() -> void: Game.mate_order = key)
				if Game.mate_order == key:
					ob.text = "✓ " + ob.text
				order.add_child(ob)
			_body.add_child(order)
			for id: String in Mates.LIST:
				if not Mates.owned(id):
					continue
				var lv := Mates.level(id)
				var st := Mates.star(id)
				var wid := id
				var busy := world != null and bool(world.get("in_combat"))
				var carry := _act(tr("Đang mang") if Game.mate == id else (tr("Đang đánh nhau") if busy else tr("Mang theo")), Game.mate != id and not busy, func() -> void: Game.mate = wid)
				var up := _act(tr("Cấp tối đa") if lv >= Mates.MAX_LEVEL else tr("Lên cấp · %s") % HUD.fmt(Mates.level_cost(id)),
					lv < Mates.MAX_LEVEL and Game.gold >= Mates.level_cost(id), func() -> void: Mates.level_up(wid))
				var need := Mates.star_cost(id)
				up.tooltip_text = tr("Còn thiếu %s vàng") % HUD.fmt(Mates.level_cost(id) - Game.gold) if up.disabled and lv < Mates.MAX_LEVEL else ""
				var star := _act(tr("Sao tối đa") if need == 0 else tr("Lên sao · %d/%d mảnh") % [Mates.shards(id), need],
					need > 0 and Mates.shards(id) >= need, func() -> void: Mates.star_up(wid))
				_row(id, tr("%s  ·  cấp %d  ·  %s") % [_title(id), lv, "★".repeat(st) + "☆".repeat(Mates.MAX_STAR - st)],
					"%s\n%s" % [tr(Mates.skill_text(id, lv, st)), tr(str(Mates.info(id).bio))], [carry, up, star])
		"shards":
			_body.add_child(SettingsPanel.label(tr("Đủ %d mảnh thì chiêu mộ được. Săn \"tàu tướng\" (dấu sao vàng trên hải đồ): đánh chìm được 4 mảnh, áp mạn chiếm được thì 10. Tàu hải tặc thường đôi khi rơi 1 mảnh.") % Mates.UNLOCK_SHARDS, 15))
			for id2: String in Mates.LIST:
				if Mates.owned(id2) or int(Mates.info(id2).r) == 0:
					continue
				var wid2 := id2
				var b := _act(tr("Chiêu mộ"), Mates.shards(id2) >= Mates.UNLOCK_SHARDS, func() -> void: Mates.unlock_with_shards(wid2))
				_row(id2, tr("%s  ·  %d/%d mảnh") % [_title(id2), Mates.shards(id2), Mates.UNLOCK_SHARDS],
					"%s\n%s" % [tr(Mates.skill_text(id2, 1, 1)), tr(str(Mates.info(id2).bio))], [b])
		"tavern":
			_body.add_child(SettingsPanel.label(tr("Mỗi ngày quán có người khác. Huyền thoại không bán: chỉ ghép từ mảnh."), 15))
			var offers := Mates.tavern_offers(Game.day_count, port_index)
			if offers.is_empty():
				_body.add_child(SettingsPanel.label(tr("Hôm nay không còn ai để chiêu mộ."), 16))
			for id3: String in offers:
				var wid3 := id3
				var price := Mates.price(id3)
				var b3 := _act(tr("Chiêu mộ · %s") % HUD.fmt(price), Game.gold >= price and not Mates.owned(id3), func() -> void:
					Game.add_gold(-price)
					Mates.recruit(wid3))
				var lack := "\n" + tr("Còn thiếu %s vàng") % HUD.fmt(price - Game.gold) if Game.gold < price else ""
				_row(id3, _title(id3), "%s\n%s%s" % [tr(Mates.skill_text(id3, 1, 1)), tr(str(Mates.info(id3).bio)), lack], [b3])
