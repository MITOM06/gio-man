class_name SettingsPanel
extends PanelContainer
## Bảng cài đặt dùng chung cho màn hình bắt đầu và menu tạm dừng.

signal closed

const GOLD := UIStyle.BRASS
const CREAM := UIStyle.BONE


static func style(bg := UIStyle.INK, border := UIStyle.LINE) -> StyleBoxFlat:
	return UIStyle.frame(bg, border)


static func label(text: String, size := 17, color := CREAM, role := "body") -> Label:
	return UIStyle.label(text, maxi(size, UIStyle.T_SMALL), color, role)


static func button(text: String, size := 18, primary := false) -> Button:
	return UIStyle.button(text, size, primary)


func _ready() -> void:
	UIStyle.install()
	add_theme_stylebox_override("panel", style())
	custom_minimum_size = Vector2(600, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	v.add_child(UIStyle.title(tr("CÀI ĐẶT"), 28))
	v.add_child(UIStyle.rule())
	v.add_child(label(tr("Điều khiển & âm thanh"), 17, GOLD, "bold"))
	_slider(v, "Độ nhạy chuột", 0.3, 2.5, Settings.mouse_sens, func(x: float) -> void: Settings.mouse_sens = x)
	_check(v, "Đảo trục dọc chuột", Settings.invert_y, func(x: bool) -> void: Settings.invert_y = x)
	_slider(v, "Âm lượng chung", 0.0, 1.0, Settings.vol_master, func(x: float) -> void: Settings.vol_master = x)
	_slider(v, "Nhạc", 0.0, 1.0, Settings.vol_music, func(x: float) -> void: Settings.vol_music = x)
	_slider(v, "Hiệu ứng", 0.0, 1.0, Settings.vol_sfx, func(x: float) -> void: Settings.vol_sfx = x)
	# CC BY 4.0: bắt buộc ghi tên tác giả nhạc. Tên từng bài ở chú thích khi rê chuột và trong licenses/audio-SOURCES.md.
	var cr := label(tr("Nhạc (giấy phép CC BY 4.0): %s") % "Scott Buckley (scottbuckley.com.au), Shane Ivers (silvermansound.com), Kevin MacLeod (incompetech.com)", 13)
	cr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cr.custom_minimum_size = Vector2(560, 0)
	cr.modulate.a = 0.75
	cr.mouse_filter = Control.MOUSE_FILTER_PASS
	cr.tooltip_text = "Scott Buckley: The Great Sea, Three Sheets To The Wind, Into the Wilds, Hunted, Legionnaire (2022), Fate and Fortune, Jubilee\n" \
		+ "Shane Ivers: The Buccaneer's Haul, Voyage of Discovery, The Kraken's Pursuit, Rum 'n' the Barrel\n" \
		+ "Kevin MacLeod: Five Armies, Clenched Teeth, Stormfront, Hidden Agenda, Mysterioso March, Minstrel Guild\n" \
		+ "https://creativecommons.org/licenses/by/4.0/"
	v.add_child(cr)
	v.add_child(UIStyle.rule())
	v.add_child(label(tr("Hình ảnh & ngôn ngữ"), 17, GOLD, "bold"))
	var h := HBoxContainer.new()
	var ql := label(tr("Chất lượng đồ hoạ"), 17)
	ql.custom_minimum_size = Vector2(220, 0)
	h.add_child(ql)
	var ob := OptionButton.new()
	for q: String in Settings.QUALITY:
		ob.add_item(tr(q))
	ob.selected = Settings.quality
	ob.add_theme_font_size_override("font_size", 18)
	ob.focus_mode = Control.FOCUS_NONE
	ob.item_selected.connect(func(i: int) -> void:
		Settings.quality = i
		Settings.apply())
	h.add_child(ob)
	v.add_child(h)
	var aa_names: Array = []
	for m: String in Settings.AA_MODES:
		aa_names.append(tr(m))
	_option(v, "Khử răng cưa", aa_names, Settings.aa_mode, func(i: int) -> void:
		Settings.aa_mode = i
		Settings.apply())
	_check(v, "Hiện đầy đủ thông số trên màn hình", Settings.hud_full, func(x: bool) -> void: Settings.hud_full = x)
	var w := get_tree().current_scene
	if w != null and w.has_method("set_wear"):       # đang trong hành trình: chỗ đeo vũ khí, nhớ theo file lưu
		for wk: String in ArmsRig.WEAR:
			var rows: Array = ArmsRig.WEAR[wk]
			_option(v, "Chỗ đeo kiếm dài, rìu" if wk == "kiem" else "Chỗ đeo súng ngắn", rows.map(func(r: Array) -> String: return tr(str(r[1]))),
				0 if str(Game.wear[wk]) == str(rows[0][0]) else 1, func(i: int) -> void: w.call("set_wear", wk, str(rows[i][0])))
	_check(v, "Toàn màn hình", Settings.fullscreen, func(x: bool) -> void: Settings.fullscreen = x)
	_option(v, "Ngôn ngữ", Settings.LANG_NAMES, Settings.LANGS.find(Settings.lang), func(i: int) -> void:
		Settings.lang = Settings.LANGS[i])
	var vnames: Array = [tr("Theo ngôn ngữ")] + Settings.LANG_NAMES
	var vkeys: Array = [""] + Settings.LANGS
	_option(v, "Giọng hô khẩu lệnh", vnames, maxi(0, vkeys.find(Settings.voice_lang)), func(i: int) -> void:
		Settings.voice_lang = vkeys[i]
		Sfx.clear_voice_cache())
	v.add_child(UIStyle.rule())
	var back := button(tr("Xong"), 19, true)
	back.pressed.connect(func() -> void:
		Settings.save_settings()
		closed.emit())
	v.add_child(back)


func _option(parent: Control, text: String, items: Array, sel: int, setter: Callable) -> void:
	var h := HBoxContainer.new()
	var l := label(tr(text), 17)
	l.custom_minimum_size = Vector2(220, 0)
	h.add_child(l)
	var ob := OptionButton.new()
	for it: String in items:
		ob.add_item(it)
	ob.selected = sel
	ob.add_theme_font_size_override("font_size", 18)
	ob.focus_mode = Control.FOCUS_NONE
	ob.item_selected.connect(func(i: int) -> void:
		setter.call(i)
		Settings.apply())
	h.add_child(ob)
	parent.add_child(h)


func _slider(parent: Control, text: String, lo: float, hi: float, val: float, setter: Callable) -> void:
	var h := HBoxContainer.new()
	var l := label(tr(text), 17)
	l.custom_minimum_size = Vector2(220, 0)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = val
	s.custom_minimum_size = Vector2(260, 24)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	var num := label("%.2f" % val, 16)
	num.custom_minimum_size = Vector2(50, 0)
	s.value_changed.connect(func(x: float) -> void:
		setter.call(x)
		num.text = "%.2f" % x
		Settings.apply())
	h.add_child(s)
	h.add_child(num)
	parent.add_child(h)


func _check(parent: Control, text: String, val: bool, setter: Callable) -> void:
	var c := CheckBox.new()
	c.text = tr(text)
	c.button_pressed = val
	c.add_theme_font_size_override("font_size", 18)
	c.add_theme_color_override("font_color", CREAM)
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(x: bool) -> void:
		setter.call(x)
		Settings.apply())
	parent.add_child(c)
