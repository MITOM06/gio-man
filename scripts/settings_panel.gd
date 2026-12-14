class_name SettingsPanel
extends PanelContainer
## Bảng cài đặt dùng chung cho màn hình bắt đầu và menu tạm dừng.

signal closed

const GOLD := Color(1.0, 0.84, 0.35)
const CREAM := Color(1.0, 0.96, 0.86)


static func style(bg := Color(0.10, 0.07, 0.05, 0.92), border := Color(0.78, 0.62, 0.30, 0.9)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	return sb


static func label(text: String, size := 18, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	return l


static func button(text: String, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", style(Color(0.30, 0.20, 0.10, 0.95)))
	b.add_theme_stylebox_override("hover", style(Color(0.45, 0.30, 0.14, 0.98)))
	b.add_theme_stylebox_override("pressed", style(Color(0.22, 0.14, 0.07, 1.0)))
	b.add_theme_stylebox_override("disabled", style(Color(0.16, 0.15, 0.14, 0.9), Color(0.4, 0.4, 0.4, 0.6)))
	b.focus_mode = Control.FOCUS_NONE
	return b


func _ready() -> void:
	add_theme_stylebox_override("panel", style())
	custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	v.add_child(label("CÀI ĐẶT", 26, GOLD))
	_slider(v, "Độ nhạy chuột", 0.3, 2.5, Settings.mouse_sens, func(x: float) -> void: Settings.mouse_sens = x)
	_check(v, "Đảo trục dọc chuột", Settings.invert_y, func(x: bool) -> void: Settings.invert_y = x)
	_slider(v, "Âm lượng chung", 0.0, 1.0, Settings.vol_master, func(x: float) -> void: Settings.vol_master = x)
	_slider(v, "Nhạc", 0.0, 1.0, Settings.vol_music, func(x: float) -> void: Settings.vol_music = x)
	_slider(v, "Hiệu ứng", 0.0, 1.0, Settings.vol_sfx, func(x: float) -> void: Settings.vol_sfx = x)
	var h := HBoxContainer.new()
	var ql := label("Chất lượng đồ hoạ", 18)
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
	_check(v, "Toàn màn hình", Settings.fullscreen, func(x: bool) -> void: Settings.fullscreen = x)
	_option(v, "Ngôn ngữ", Settings.LANG_NAMES, Settings.LANGS.find(Settings.lang), func(i: int) -> void:
		Settings.lang = Settings.LANGS[i])
	var vnames: Array = [tr("Theo ngôn ngữ")] + Settings.LANG_NAMES
	var vkeys: Array = [""] + Settings.LANGS
	_option(v, "Giọng hô khẩu lệnh", vnames, maxi(0, vkeys.find(Settings.voice_lang)), func(i: int) -> void:
		Settings.voice_lang = vkeys[i]
		Sfx.clear_voice_cache())
	var back := button("Xong")
	back.pressed.connect(func() -> void:
		Settings.save_settings()
		closed.emit())
	v.add_child(back)


func _option(parent: Control, text: String, items: Array, sel: int, setter: Callable) -> void:
	var h := HBoxContainer.new()
	var l := label(text, 18)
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
	var l := label(text, 18)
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
	c.text = text
	c.button_pressed = val
	c.add_theme_font_size_override("font_size", 18)
	c.add_theme_color_override("font_color", CREAM)
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(x: bool) -> void:
		setter.call(x)
		Settings.apply())
	parent.add_child(c)
