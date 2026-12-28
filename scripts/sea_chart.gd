class_name SeaChart
extends Control
## AQ5: màn hải đồ lớn (phím M). Tờ hải đồ phủ gần kín màn hình; quanh nó chỉ có tên tờ bản đồ, sổ bí mật (gập lại được),
## dải chú giải kiêm nút lọc bên phải, thước đo và ba nút phóng. Ô vẽ ở scripts/chart_view.gd, danh sách dấu ở chart_items.gd.

signal closed

const EDGE := 14.0             # lề ngoài tờ giấy
const BAND := 20.0             # viền khắc độ quanh hải đồ
const LOG_W := 392.0
const SHEET := Color("#e6d5ae")
const NOTE := Color(0.955, 0.905, 0.785, 0.97)
const INK := ChartIcons.INK
const SOFT := Color("#6d5a43")

static var wide := false       # dải chú giải đang mở rộng

var world: Node
var view: ChartView
var _frame: Control
var _title: PanelContainer
var _date: Label
var _share: Label
var _log_btn: Button
var _log: PanelContainer
var _log_box: VBoxContainer
var _log_key := ""
var _strip: PanelContainer
var _rows: Array[Button] = []
var _gauge: Control
var _tools: HBoxContainer
var _note: Label
var _note_t := 0.0
var _card: PanelContainer
var _card_name: Label
var _card_info: Label
var _hints: HBoxContainer


func _init(w: Node) -> void:
	world = w
	name = "SeaChart"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	view = ChartView.new(world)
	view.pressed.connect(_on_pressed)
	view.course_wanted.connect(func(at: Vector2, snap: float) -> void: world.call("map_set_course", Vector3(at.x, 0.0, at.y), snap))
	view.hovered.connect(_on_hover)
	add_child(view)
	_build_gauge()
	_build_title()
	_build_log()
	_build_strip()
	_build_bottom()
	_build_card()
	resized.connect(_arrange)
	Game.toast.connect(func(t: String) -> void:
		if visible:
			_note.text = t
			_note_t = 5.0)


# ================= Kiểu giấy =================

static func paper_box(pad := 12.0) -> StyleBoxFlat:
	var sb := UIStyle.box(NOTE, Color(INK, 0.55), 1, pad, 2)
	sb.shadow_color = Color(0.10, 0.07, 0.04, 0.30)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(1, 2)
	return sb


static func text(t: String, fs := UIStyle.T_BODY, col := INK, role := "body") -> Label:
	return UIStyle.label(t, fs, col, role)


static func ink_button(t: String, tip := "") -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UIStyle.font("medium"))
	b.add_theme_font_size_override("font_size", UIStyle.T_BODY)
	for k: Array in [["normal", 0.0], ["hover", 0.10], ["pressed", 0.18], ["hover_pressed", 0.10], ["focus", 0.0], ["disabled", 0.0]]:
		var sb := UIStyle.box(Color(INK, float(k[1])), Color(0, 0, 0, 0), 0, 8.0, 2)
		sb.content_margin_top = 5.0
		sb.content_margin_bottom = 6.0
		b.add_theme_stylebox_override(k[0], sb)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, INK)
	return b


# ================= Dựng các mảnh =================

func _build_title() -> void:
	_title = PanelContainer.new()
	_title.add_theme_stylebox_override("panel", paper_box(12.0))
	add_child(_title)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_title.add_child(v)
	v.add_child(text(tr("Hải đồ"), 30, INK, "title"))
	_date = text("", UIStyle.T_BODY, INK)
	v.add_child(_date)
	_share = text("", UIStyle.T_SMALL, SOFT)
	v.add_child(_share)


func _build_log() -> void:
	_log_btn = ink_button(tr("Sổ bí mật"), tr("Kho báu, tàu đắm, di tích đã biết"))
	_log_btn.add_theme_stylebox_override("normal", paper_box(10.0))
	_log_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_log_btn.pressed.connect(func() -> void: show_log(not _log.visible))
	add_child(_log_btn)
	_log = PanelContainer.new()
	_log.add_theme_stylebox_override("panel", paper_box(12.0))
	_log.visible = false
	add_child(_log)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log.add_child(sc)
	_log_box = VBoxContainer.new()
	_log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_box.add_theme_constant_override("separation", 4)
	sc.add_child(_log_box)


func _build_strip() -> void:
	_strip = PanelContainer.new()
	_strip.add_theme_stylebox_override("panel", paper_box(5.0))
	add_child(_strip)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	_strip.add_child(v)
	var close_b := ink_button("", tr("Đóng [Esc]"))
	close_b.set_meta("label", "Đóng [Esc]")
	close_b.set_meta("icon", "dong")
	close_b.pressed.connect(func() -> void: closed.emit())
	var fold := ink_button("", tr("Chú giải"))
	fold.set_meta("label", "Chú giải")
	fold.set_meta("icon", "gap")
	fold.pressed.connect(func() -> void:
		wide = not wide
		_fill_strip())
	for b: Button in [close_b, fold]:
		v.add_child(b)
		_rows.append(b)
	v.add_child(_line())
	for g: Array in ChartItems.GROUPS:
		var row := ink_button("", "")
		row.set_meta("label", g[3])
		row.set_meta("icon", g[1])
		row.set_meta("key", g[0])
		row.set_meta("ink", g[2])
		row.pressed.connect(_toggle_group.bind(str(g[0])))
		v.add_child(row)
		_rows.append(row)
	for r: Button in _rows:
		r.alignment = HORIZONTAL_ALIGNMENT_LEFT
		r.draw.connect(_draw_row.bind(r))
	_fill_strip()


func _line() -> HSeparator:
	var s := UIStyle.rule()
	var sb := StyleBoxLine.new()
	sb.color = Color(INK, 0.35)
	s.add_theme_stylebox_override("separator", sb)
	return s


func _fill_strip() -> void:
	for r: Button in _rows:
		var label := tr(str(r.get_meta("label")))
		r.text = "           " + label if wide else ""
		r.custom_minimum_size = Vector2(0.0 if wide else 42.0, 40.0)
		var key := str(r.get_meta("key", ""))
		if key != "":
			var on := ChartItems.on(key)
			r.tooltip_text = "" if wide else (tr("%s: đang hiện, bấm để ẩn") if on else tr("%s: đang ẩn, bấm để hiện")) % label
			for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				r.add_theme_color_override(c, INK if on else Color(INK, 0.45))
		elif wide:
			r.tooltip_text = ""
		r.queue_redraw()
	_arrange.call_deferred()


func _toggle_group(key: String) -> void:
	if Settings.map_off.has(key):
		Settings.map_off.erase(key)
	else:
		Settings.map_off.append(key)
	Settings.save_settings()
	_fill_strip()
	view.refresh()


func _draw_row(r: Button) -> void:
	var c := Vector2(21.0, r.size.y * 0.5)
	match str(r.get_meta("icon")):
		"dong":
			r.draw_line(c - Vector2(6, 6), c + Vector2(6, 6), INK, 2.2, true)
			r.draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), INK, 2.2, true)
		"gap":
			for y: float in [-5.5, 0.0, 5.5]:
				r.draw_circle(c + Vector2(-6.5, y), 1.7, INK, true, -1.0, true)
				r.draw_line(c + Vector2(-2, y), c + Vector2(8, y), INK, 1.8, true)
		var icon:
			var on := ChartItems.on(str(r.get_meta("key")))
			if icon == "tau" and on:
				ChartIcons.vessel(r, c, Vector2.from_angle(-0.5), 0.85)
				return
			ChartIcons.draw(r, icon, c, 0.95, r.get_meta("ink") if on else Color(INK, 0.35), ChartIcons.PAPER if on else Color(ChartIcons.PAPER, 0.4))
			if not on:
				r.draw_line(c + Vector2(-10, 9), c + Vector2(10, -9), Color(INK, 0.7), 1.8, true)


func _build_gauge() -> void:
	_gauge = Control.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.draw.connect(_draw_gauge)
	add_child(_gauge)


func _build_bottom() -> void:
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 6)
	add_child(_tools)
	for t: Array in [["Về tàu", "Đưa hải đồ về chỗ tàu mình [Cách]", func() -> void: view.look_at_world(view.ship_at())],
			["−", "Thu nhỏ", func() -> void: view.wheel(view.size * 0.5, false)], ["+", "Phóng to", func() -> void: view.wheel(view.size * 0.5, true)]]:
		var b := ink_button(tr(t[0]), tr(t[1]))
		b.add_theme_stylebox_override("normal", paper_box(8.0))
		b.add_theme_font_size_override("font_size", UIStyle.T_BODY if str(t[0]).length() > 1 else 22)
		b.custom_minimum_size = Vector2(42, 38)
		b.pressed.connect(t[2])
		_tools.add_child(b)
	_hints = HBoxContainer.new()
	_hints.add_theme_constant_override("separation", 22)
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hints)
	for h: Array in [["Con lăn", "phóng to, thu nhỏ"], ["Kéo", "dời hải đồ"], ["Chuột trái vào cảng", "đi nhanh"], ["Chuột phải", "đặt điểm đến"]]:
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_child(text(tr(h[0]), UIStyle.T_SMALL, UIStyle.BONE, "bold"))
		l.add_child(text(tr(h[1]), UIStyle.T_SMALL, UIStyle.MUTED.lightened(0.15)))
		_hints.add_child(l)
	_note = text("", UIStyle.T_BODY, Color("#ffe6b0"), "medium")
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.clip_text = true
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_note.visible = false
	add_child(_note)


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", paper_box(9.0))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(v)
	_card_name = text("", UIStyle.T_BODY, INK, "bold")
	_card_info = text("", UIStyle.T_SMALL, SOFT)
	v.add_child(_card_name)
	v.add_child(_card_info)


# ================= Xếp chỗ =================

## Tờ giấy chừa một dải tối phía dưới cho lời nhắc; mọi mảnh nhỏ nằm trong tờ giấy.
func _arrange() -> void:
	if view == null or size.x < 100.0:
		return
	var sheet := Rect2(EDGE, EDGE, size.x - EDGE * 2.0, size.y - EDGE - 40.0)
	var inner := sheet.grow(-BAND)
	view.position = inner.position
	view.size = inner.size
	var at := inner.position + Vector2(12, 12)
	_title.size = Vector2.ZERO
	_title.position = at
	at.y += _title.get_combined_minimum_size().y + 8.0
	_log_btn.size = Vector2.ZERO
	_log_btn.position = at
	at.y += _log_btn.get_combined_minimum_size().y + 8.0
	_log.position = at
	_log.size = Vector2(LOG_W, inner.end.y - 14.0 - at.y)
	_strip.size = Vector2.ZERO
	_strip.position = Vector2(inner.end.x - 12.0 - _strip.get_combined_minimum_size().x, inner.position.y + 12.0)
	_tools.size = Vector2.ZERO
	_tools.position = inner.end - Vector2(12, 12) - _tools.get_combined_minimum_size()
	_gauge.size = Vector2(236, 60)
	_gauge.position = Vector2(inner.position.x + 12.0, inner.end.y - 72.0)
	_hints.size = Vector2.ZERO
	_hints.position = Vector2((size.x - _hints.get_combined_minimum_size().x) * 0.5, sheet.end.y + 8.0)
	_note.size = Vector2(size.x - 80.0, 26.0)
	_note.position = Vector2(40.0, sheet.end.y + 6.0)
	view.blocks = []
	for c: Control in [_title, _log_btn, _strip, _tools, _log if _log.visible else _gauge]:
		view.blocks.append(Rect2(c.position - view.position, c.size.max(c.get_combined_minimum_size())).grow(3.0))
	_frame.queue_redraw()


# ================= Mở, đóng, cập nhật =================

func open() -> void:
	visible = true
	_note.text = ""
	_note_t = 0.0
	_arrange()
	var fresh := view.open()
	Sfx.play("map_open")
	if fresh > 25:
		Sfx.play("map_reveal")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)
	_log_key = ""
	tick()


func close() -> void:
	if visible:
		view.close()
	visible = false


## HUD gọi mỗi khung lúc hải đồ đang mở.
func tick() -> void:
	_date.text = Game.date_text()
	var pct := Game.fog.share() * 100.0
	_share.text = tr("Mới thấy %s%% vùng biển") % (str(int(pct)) if pct >= 1.0 else "<1")
	var known := Charts.known()
	_log_btn.text = tr("Sổ bí mật") + ("" if known.is_empty() else "  (%d)" % known.size())
	var key := str([known.map(func(id: String) -> int: return Charts.state(id)), Game.map_pieces, view.picked, _log.visible])
	if key != _log_key:
		_log_key = key
		_fill_log(known)
		_arrange()


func _process(delta: float) -> void:
	if not visible:
		return
	_note_t = maxf(0.0, _note_t - delta)
	_note.visible = _note_t > 0.0
	_hints.visible = not _note.visible
	_frame.queue_redraw()
	_gauge.visible = not _log.visible
	_gauge.queue_redraw()
	if _card.visible:
		_card.size = Vector2.ZERO
		var m := get_local_mouse_position() + Vector2(18, 16)
		_card.position = m.clamp(Vector2(EDGE, EDGE), (size - _card.get_combined_minimum_size() - Vector2(EDGE, 44.0)).max(Vector2(EDGE, EDGE)))


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.is_pressed():
		return
	match (event as InputEventKey).keycode:
		KEY_SPACE, KEY_HOME:
			view.look_at_world(view.ship_at())
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			view.wheel(view.size * 0.5, true)
		KEY_MINUS, KEY_KP_SUBTRACT:
			view.wheel(view.size * 0.5, false)
		_:
			return
	get_viewport().set_input_as_handled()


func _on_pressed(it: Dictionary) -> void:
	if it["isl"] != null:
		world.call("fast_travel_to", it["isl"])
	elif it.has("secret"):
		view.picked = it["secret"]
		show_log(true)


func _on_hover(it: Dictionary) -> void:
	_card.visible = not it.is_empty()
	if it.is_empty():
		return
	_card_name.text = it["name"]
	var lines: Array = (it["info"] as Array).duplicate()
	var d := view.ship_at().distance_to(it["at"])
	if d > 60.0:
		lines.append(tr("Cách đây %s m") % HUD.fmt(int(roundf(d / 50.0)) * 50))
	_card_info.text = "\n".join(lines)
	_card_info.visible = not lines.is_empty()


# ================= Sổ bí mật =================

func show_log(on: bool) -> void:
	_log.visible = on
	if not on:
		view.picked = ""
	tick()


func _fill_log(known: Array) -> void:
	for c: Node in _log_box.get_children():
		_log_box.remove_child(c)
		c.queue_free()
	if not _log.visible:
		return
	for k: Array in [["kho", "Kho báu đã đào"], ["dam", "Tàu đắm đã vét"], ["co", "Di tích đã khám phá"]]:
		var n := Charts.tally(k[0])
		var h := HBoxContainer.new()
		var l := text(tr(k[1]), UIStyle.T_SMALL, SOFT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(text("%d/%d" % n, UIStyle.T_SMALL, INK, "bold"))
		_log_box.add_child(h)
	if Game.map_pieces > 0:
		_log_box.add_child(_wrap(tr("Đang giữ %d/%d mảnh bản đồ kho báu.") % [Game.map_pieces, Treasure.PIECES], INK))
	if known.is_empty():
		_log_box.add_child(_line())
		_log_box.add_child(_wrap(tr("Chưa biết nơi nào. Lục nhà dân, tìm trên tàu địch vừa đánh thắng, hoặc gom đủ mảnh bản đồ. Gặp đất mới xới hay ván trôi thì cứ thử đào, thử lặn."), SOFT))
		return
	for sec: Array in [[Charts.HEARD, "Nghe tin, chưa tới"], [Charts.FOUND, "Đã tìm ra"], [Charts.DONE, "Đã xong"]]:
		var ids := known.filter(func(id: String) -> bool: return Charts.state(id) == int(sec[0]))
		if ids.is_empty():
			continue
		_log_box.add_child(_line())
		_log_box.add_child(text(tr(sec[1]), 19, INK, "title"))
		for id: String in ids:
			_log_box.add_child(_log_row(id))


func _wrap(t: String, col: Color) -> Label:
	var l := text(t, UIStyle.T_SMALL, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100.0
	return l


## Một nơi trong sổ: bấm thì hải đồ trôi tới đó.
func _log_row(id: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(Color(INK, 0.10 if view.picked == id else 0.0), Color(INK, 0.0), 0, 6.0, 2))
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var name_l := _wrap(Charts.title(id), ChartIcons.RED if Charts.state(id) == Charts.HEARD else INK)
	name_l.add_theme_font_override("font", UIStyle.font("bold"))
	name_l.add_theme_font_size_override("font_size", UIStyle.T_BODY)
	v.add_child(name_l)
	var where := Charts.where(id).trim_prefix(tr(str(Charts.places[id]["isl"].def["name"])) + ", " if Charts.places[id]["isl"] != null else "")
	v.add_child(_wrap(where.left(1).to_upper() + where.substr(1), INK))
	v.add_child(_wrap(Charts.origin(id), SOFT))
	for c: Control in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			view.picked = id
			view.look_at_world(Charts.ring_center(id) if Charts.state(id) == Charts.HEARD else Charts.places[id]["at"], maxf(view.zoom, 5.0))
			tick())
	return p


# ================= Vẽ khung giấy =================

func _draw_frame() -> void:
	var ci := _frame
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.040, 0.036, 0.90))
	var sheet := Rect2(EDGE, EDGE, size.x - EDGE * 2.0, size.y - EDGE - 40.0)
	ci.draw_rect(sheet, SHEET)
	var r := sheet.grow(-BAND)
	# Viền khắc độ: mỗi khúc đen / trắng dài đúng một ô (1, 2, 4... km), dời theo hải đồ.
	var km := _step()
	var band := 7.0
	var o := r.grow(3.0 + band)
	ci.draw_rect(o, ChartIcons.PAPER)
	var a := view.to_world(Vector2.ZERO)
	var b := view.to_world(view.size)
	var px := 1.0 / view.mpp()
	for i in range(int(floor(a.x / km)), int(ceil(b.x / km))):
		if posmod(i, 2) == 0:
			var x0 := clampf((i * km - a.x) * px, 0.0, view.size.x)
			var x1 := clampf(((i + 1) * km - a.x) * px, 0.0, view.size.x)
			for y: float in [r.position.y - 3.0 - band, r.end.y + 3.0]:
				ci.draw_rect(Rect2(r.position.x + x0, y, x1 - x0, band), INK)
	for j in range(int(floor(a.y / km)), int(ceil(b.y / km))):
		if posmod(j, 2) == 0:
			var y0 := clampf((j * km - a.y) * px, 0.0, view.size.y)
			var y1 := clampf(((j + 1) * km - a.y) * px, 0.0, view.size.y)
			for x: float in [r.position.x - 3.0 - band, r.end.x + 3.0]:
				ci.draw_rect(Rect2(x, r.position.y + y0, band, y1 - y0), INK)
	ci.draw_rect(o, INK, false, 1.5)
	ci.draw_rect(r.grow(2.0), INK, false, 1.5)
	ci.draw_rect(sheet.grow(-4.0), Color(INK, 0.5), false, 1.0)


## Một khúc trên viền dài mấy mét, sao cho dài chừng 60-150 điểm ảnh.
func _step() -> float:
	var m := 250.0
	while m / view.mpp() < 62.0:
		m *= 2.0
	return m


func _draw_gauge() -> void:
	var ci := _gauge
	ci.draw_style_box(paper_box(0.0), Rect2(Vector2.ZERO, _gauge.size))
	ChartIcons.rose(ci, Vector2(34, 36), 19.0, tr("B"), UIStyle.font("title"))
	var w := _step() / view.mpp() * 0.5
	var f := UIStyle.font("medium")
	ci.draw_string(f, Vector2(70, 24), "%s m" % HUD.fmt(int(_step())), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	for i in 2:
		ci.draw_rect(Rect2(70.0 + w * i, 34.0, w, 6.0), INK if i == 0 else ChartIcons.PAPER)
	ci.draw_rect(Rect2(70.0, 34.0, w * 2.0, 6.0), INK, false, 1.4)
