class_name HUD
extends CanvasLayer
## Toàn bộ giao diện: thông số tàu, la bàn, bản đồ, lời nhắc, hội thoại, cửa hàng thuyền, tạm dừng.

const MinimapScript := preload("res://scripts/minimap.gd")
const GOLD := Color(1.0, 0.84, 0.35)
const CREAM := Color(1.0, 0.96, 0.86)

var world: Node
var modal := ""           # "", "dialogue", "shop", "pause", "map", "contracts", "journal", "letter", "letters"

var _root: Control
var _gold: Label
var _ship: Label
var _hp: ProgressBar
var _sail: Label
var _speed: Label
var _heading: Label
var _prompt: Label
var _toasts: VBoxContainer
var _help: PanelContainer
var _dlg: PanelContainer
var _dlg_name: Label
var _dlg_text: Label
var _shop: PanelContainer
var _shop_rows: VBoxContainer
var _shop_gold: Label
var _shop_title: Label
var _repair_btn: Button
var _pause: PanelContainer
var _map: PanelContainer
var _overlay: Control
var _minimap: Control
var _sea_panel: PanelContainer
var _hunt_panel: PanelContainer
var _hunt_label: Label
var _foot_panel: PanelContainer
var _foot_hp: ProgressBar
var _foot_reload: ProgressBar
var _foot_state: Label
var _foot_arms: Label
var _combat_label: Label
var _mates: MatePanel
var _spy: Control
var _spy_label: Label
var _plunder: PanelContainer
var _plunder_fleet: Button
var _cross: Control
var _hurt: ColorRect
var _flash: ColorRect            # chớp sáng khi vụ nổ ở sát bên
var _fuse: Label                 # đếm ngược ngòi thuốc nổ gài tàu
var _water: ColorRect
var _breath: ProgressBar
var _breath_label: Label
var _fade: ColorRect
var _clock: Label
var _tracker: PanelContainer
var _tracker_box: VBoxContainer
var _tracker_sig := ""
var _contracts: PanelContainer
var _contracts_title: Label
var _contracts_rows: VBoxContainer
var _journal: PanelContainer
var _journal_rows: VBoxContainer
var _letters: LetterPanel

var _dlg_lines: Array = []
var _dlg_i := 0
var _dlg_done := Callable()


static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _style(bg := Color(0.10, 0.07, 0.05, 0.84), border := Color(0.78, 0.62, 0.30, 0.9)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	return sb


func _label(text: String, size := 18, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	return l


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style())
	return p


func _bar(color: Color, w := 240.0, h := 14.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = 1.0
	b.value = 1.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", _style(Color(0.30, 0.20, 0.10, 0.95)))
	b.add_theme_stylebox_override("hover", _style(Color(0.45, 0.30, 0.14, 0.98)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.22, 0.14, 0.07, 1.0)))
	b.add_theme_stylebox_override("disabled", _style(Color(0.16, 0.15, 0.14, 0.9), Color(0.4, 0.4, 0.4, 0.6)))
	b.focus_mode = Control.FOCUS_NONE
	return b


func _place(c: Control, preset: int, pos: Vector2, size := Vector2.ZERO) -> void:
	_root.add_child(c)
	c.set_anchors_preset(preset)
	if size != Vector2.ZERO:
		c.custom_minimum_size = size
	c.set_meta("pos", pos)
	c.set_meta("preset", preset)
	c.resized.connect(_reposition.bind(c))
	_reposition.call_deferred(c)


func _reposition(c: Control) -> void:
	var pos: Vector2 = c.get_meta("pos")
	var preset: int = c.get_meta("preset")
	var vs := _root.size
	var s := c.size
	match preset:
		Control.PRESET_TOP_LEFT:
			c.position = pos
		Control.PRESET_TOP_RIGHT:
			c.position = Vector2(vs.x - s.x - pos.x, pos.y)
		Control.PRESET_BOTTOM_LEFT:
			c.position = Vector2(pos.x, vs.y - s.y - pos.y)
		Control.PRESET_BOTTOM_RIGHT:
			c.position = Vector2(vs.x - s.x - pos.x, vs.y - s.y - pos.y)
		Control.PRESET_CENTER_TOP:
			c.position = Vector2((vs.x - s.x) * 0.5 + pos.x, pos.y)
		Control.PRESET_CENTER_BOTTOM:
			c.position = Vector2((vs.x - s.x) * 0.5 + pos.x, vs.y - s.y - pos.y)
		Control.PRESET_CENTER:
			c.position = (vs - s) * 0.5 + pos


const MINIMAP_SIZE := 210.0


## Bản đồ nhỏ hình tròn ở góc trên trái: khung vẽ hình tròn làm mặt nạ cắt, vành viền vẽ đè lên.
func _build_round_minimap() -> void:
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.draw.connect(func() -> void: frame.draw_circle(frame.size * 0.5, MINIMAP_SIZE * 0.5 - 1.0, Color.WHITE, true, -1.0, true))
	_minimap = Control.new()
	_minimap.set_script(MinimapScript)
	_minimap.set("world", world)
	_minimap.set("round_view", true)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_child(_minimap)
	_place(frame, Control.PRESET_TOP_LEFT, Vector2(16, 16), Vector2(MINIMAP_SIZE, MINIMAP_SIZE))
	var ring := Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func() -> void:
		var c := ring.size * 0.5
		var r := MINIMAP_SIZE * 0.5
		ring.draw_arc(c, r - 1.5, 0.0, TAU, 96, Color(0.10, 0.07, 0.04, 0.95), 6.0, true)
		ring.draw_arc(c, r - 1.5, 0.0, TAU, 96, Color(0.85, 0.70, 0.35), 2.5, true)
		# Kim chỉ Bắc trên vành.
		ring.draw_circle(c + Vector2(0, -r + 3.0), 9.0, Color(0.10, 0.07, 0.04), true, -1.0, true)
		var font := ring.get_theme_default_font()
		ring.draw_string(font, c + Vector2(-5, -r + 8.5), tr("B"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.9, 0.6)))
	_place(ring, Control.PRESET_TOP_LEFT, Vector2(16, 16), Vector2(MINIMAP_SIZE, MINIMAP_SIZE))


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.resized.connect(_reposition_all)

	_water = ColorRect.new()
	_water.color = Color(0.0, 0.25, 0.35, 0.0)
	_water.set_anchors_preset(Control.PRESET_FULL_RECT)
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_water)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_root.add_child(_overlay)

	# Góc trên trái: vàng + tàu
	var tl := _panel()
	var tlv := VBoxContainer.new()
	tl.add_child(tlv)
	_gold = _label(tr("Vàng: %s") % "0", 24, GOLD)
	tlv.add_child(_gold)
	_ship = _label("", 17)
	tlv.add_child(_ship)
	_hp = _bar(Color(0.80, 0.22, 0.16), 260.0, 16.0)
	tlv.add_child(_hp)
	_wanted = _label("", 18, Color(1.0, 0.45, 0.35))
	_wanted.visible = false
	tlv.add_child(_wanted)
	_place(tl, Control.PRESET_TOP_LEFT, Vector2(16, MINIMAP_SIZE + 28.0))

	# Góc dưới trái: buồm, tốc độ, pháo
	_sea_panel = _panel()
	var blv := VBoxContainer.new()
	_sea_panel.add_child(blv)
	_sail = _label(tr("Buồm: %s") % tr("hạ"), 18)
	blv.add_child(_sail)
	_speed = _label(tr("Tốc độ: %.1f hải lý") % 0.0, 18)
	blv.add_child(_speed)
	_weap = _label("", 14, Color(0.85, 0.85, 0.8))
	blv.add_child(_weap)
	_place(_sea_panel, Control.PRESET_BOTTOM_LEFT, Vector2(16, 16))
	_hunt_panel = _panel()
	_hunt_label = _label("", 18)
	_hunt_panel.add_child(_hunt_label)
	_hunt_panel.visible = false
	_place(_hunt_panel, Control.PRESET_BOTTOM_LEFT, Vector2(16, 16))

	# Góc dưới trái khi đi bộ: máu, súng, trạng thái ẩn nấp
	_foot_panel = _panel()
	var fv := VBoxContainer.new()
	_foot_panel.add_child(fv)
	fv.add_child(_label(tr("Thuyền trưởng"), 17))
	_foot_hp = _bar(Color(0.30, 0.75, 0.30), 240.0, 16.0)
	fv.add_child(_foot_hp)
	_foot_arms = _label("", 14, Color(0.85, 0.85, 0.8))
	fv.add_child(_foot_arms)
	_foot_reload = _bar(Color(0.95, 0.75, 0.25))
	fv.add_child(_foot_reload)
	_breath_label = _label(tr("Hơi thở"), 14, Color(0.7, 0.9, 1.0))
	fv.add_child(_breath_label)
	_breath = _bar(Color(0.35, 0.75, 0.95))
	fv.add_child(_breath)
	_foot_state = _label("", 16, GOLD)
	fv.add_child(_foot_state)
	_foot_panel.visible = false
	_place(_foot_panel, Control.PRESET_BOTTOM_LEFT, Vector2(16, 16))

	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.visible = false
	_cross.draw.connect(func() -> void:
		var c := Color(1, 1, 1, 0.9)
		_cross.draw_line(Vector2(-12, 0), Vector2(-4, 0), c, 2.0)
		_cross.draw_line(Vector2(4, 0), Vector2(12, 0), c, 2.0)
		_cross.draw_line(Vector2(0, -12), Vector2(0, -4), c, 2.0)
		_cross.draw_line(Vector2(0, 4), Vector2(0, 12), c, 2.0)
		_cross.draw_circle(Vector2.ZERO, 1.5, c))
	_place(_cross, Control.PRESET_CENTER, Vector2.ZERO)

	_hurt = ColorRect.new()
	_hurt.color = Color(0.7, 0.0, 0.0, 0.0)
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hurt)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.86, 0.62, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	_heading = _label("", 20, GOLD)
	_place(_heading, Control.PRESET_CENTER_TOP, Vector2(0, 14))
	_clock = _label("", 15, Color(0.92, 0.90, 0.82))
	_place(_clock, Control.PRESET_CENTER_TOP, Vector2(0, 42))
	# Vành ống nhòm: tối bốn phía, chừa vòng tròn giữa.
	_spy = ColorRect.new()
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 p = (FRAGCOORD.xy - 0.5 / SCREEN_PIXEL_SIZE) * SCREEN_PIXEL_SIZE.y;\n\tfloat d = length(p);\n\tCOLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.40, 0.43, d));\n\tif (abs(d - 0.415) < 0.006) { COLOR = vec4(0.55, 0.42, 0.18, 1.0); }\n}\n"
	mat.shader = sh
	(_spy as ColorRect).material = mat
	_spy.set_anchors_preset(Control.PRESET_FULL_RECT)
	_spy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spy.visible = false
	_root.add_child(_spy)
	_spy_label = _label("", 20, CREAM)
	_spy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spy_label.visible = false
	_place(_spy_label, Control.PRESET_CENTER_BOTTOM, Vector2(0, 14), Vector2(760, 100))
	_combat_label = _label(tr("CHIẾN ĐẤU"), 24, Color(1.0, 0.36, 0.28))
	_combat_label.visible = false
	_place(_combat_label, Control.PRESET_CENTER_TOP, Vector2(0, 66))

	_build_round_minimap()

	_prompt = _label("", 24, CREAM)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_prompt, Control.PRESET_CENTER_BOTTOM, Vector2(0, 150))
	_fuse = _label("", 28, Color(1.0, 0.55, 0.22))
	_fuse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fuse.visible = false
	_place(_fuse, Control.PRESET_CENTER, Vector2(0, 150))

	_toasts = VBoxContainer.new()
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_toasts, Control.PRESET_CENTER_TOP, Vector2(0, 100))   # dưới la bàn và dòng giờ / thời tiết

	_build_tracker()
	_build_help()
	_build_dialogue()
	_build_shop()
	_build_pause()
	_build_map()
	_build_contracts()
	_build_journal()
	_letters = LetterPanel.new()
	_letters.world = world
	_letters.visible = false
	_letters.closed.connect(close_modal)
	_place(_letters, Control.PRESET_CENTER, Vector2.ZERO)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)

	Game.gold_changed.connect(func(_v: int) -> void: _refresh_gold())
	Game.toast.connect(toast)
	_refresh_gold()


func _reposition_all() -> void:
	for c in _root.get_children():
		if c.has_meta("pos"):
			_reposition(c as Control)


func _refresh_gold() -> void:
	_gold.text = tr("Vàng: %s") % fmt(Game.gold)
	if _shop_gold:
		_shop_gold.text = tr("Vàng: %s") % fmt(Game.gold)


# ---------- Các bảng ----------

## Bảng điều khiển (phím H): chỉ hiện phần của chế độ đang chơi, kèm phần chung.
const HELP_ROWS := {
	"sail": [
		"— Cầm lái —",
		"W / S: thêm / hạ buồm  ·  A / D: bẻ lái  ·  lăn chuột: gần / xa",
		"Buồm căng hết, bấm W nữa (hoặc đã hạ hết, bấm S nữa): nhìn rộng ra",
		"M rồi chuột phải: đặt điểm đến, R giao lái cho thuỷ thủ",
		"V: rung chuông vào / thôi chiến đấu (địch tới gần thì tự vào)",
		"P: thuyền phó (đổi người, lên cấp, ghép mảnh)",
		"Giữ Space lúc chiến đấu: nấp tránh đạn  ·  giữ Z: ống nhòm",
		"X: đổi loại đạn  ·  B: thả thùng thuốc nổ sau đuôi",
		"Chuột trái: bắn pháo mạn đang nhìn (nhìn về mũi: súng mũi), chỉ khi chiến đấu",
		"Q / E: pháo mạn trái / phải  ·  T: pháo cối (cần nâng cấp)",
		"Giữ chuột phải: ngắm tay, hạ / nâng camera để chỉnh tầm",
		"F: cập bến / thả neo / hạ xuồng săn  ·  R: rời bánh lái",
		"Rời bánh lái lúc có địch: thuyền phó lái, pháo thủ vẫn bắn",
		"G: áp mạn tàu địch đã hỏng nặng  ·  lao thẳng vào tàu địch: húc",
	],
	"foot": [
		"— Đi bộ (trên bờ, trên boong) —",
		"W A S D: chạy  ·  Shift: nước rút  ·  Space: nhảy (Shift + Space: nhảy xa)",
		"C: cúi lén (cúi trong bụi rậm thì lính gần như không thấy)",
		"Chuột trái: chém (sau lưng lính chưa phát hiện: hạ gục lén)",
		"Q giữ: đỡ  ·  Space khi cầm kiếm và di chuyển: lăn né",
		"Giữ chuột phải: ngắm súng, chuột trái: bắn  ·  1: đổi món cận chiến  ·  2: đổi súng",
		"F: nói chuyện, mở rương, cầm lái, xuống khoang, leo dây / thang",
		"F cạnh pháo mạn tàu mình: nạp đạn phụ, chuột ngắm (lên / xuống: xa / gần), chuột trái bắn, F rời",
		"F cạnh xác thú: lột da, xẻ thịt  ·  X: ăn thịt hồi máu (ở bếp tàu: nấu cho anh em)",
		"— Leo trèo —",
		"Giữ Shift + W lao vào tường / vách đá: leo  ·  Space + W: bật lên",
		"Đang leo: Space nhảy ra, C buông tay  ·  hết tường thì tự đu qua mép",
		"Ra sát lan can, hướng ra ngoài + Space: nhảy qua lan can",
		"G trên tàu địch: gài thuốc nổ (ngòi 10 giây, chạy khỏi tàu!)  ·  F trong kho thuốc súng: nổ tung cả tàu",
		"Chạy / bơi vào mạn tàu: bám trèo lên",
	],
	"swim": [
		"— Dưới nước —",
		"W A S D: bơi (khi đã lặn, W bơi theo hướng nhìn)  ·  Shift: bơi nhanh",
		"Giữ C: lặn  ·  giữ Space: ngoi lên  ·  chuột trái: chém",
		"F: mở rương dưới đáy  ·  bơi vào mạn tàu: bám trèo lên",
	],
	"hunt": [
		"— Xuồng săn —",
		"W A S D: chèo  ·  giữ chuột phải: ngắm lao, chuột trái: ném",
		"Camera càng thấp ném càng xa  ·  F: chèo về tàu",
	],
}
const HELP_COMMON := ["— Chung —", "M: hải đồ (bấm cảng đã ghé để đi nhanh)  ·  J: nhiệm vụ  ·  L: thư trong chai", "H: ẩn / hiện bảng này  ·  Esc: tạm dừng, cài đặt"]

var _help_box: VBoxContainer
var _help_mode := ""


func _build_help() -> void:
	_help = _panel()
	_help_box = VBoxContainer.new()
	_help.add_child(_help_box)
	set_help_mode("sail")
	_place(_help, Control.PRESET_BOTTOM_RIGHT, Vector2(16, 16))


func set_help_mode(m: String) -> void:
	if m == _help_mode or not HELP_ROWS.has(m):
		return
	_help_mode = m
	for c in _help_box.get_children():
		_help_box.remove_child(c)
		c.queue_free()
	_help_box.add_child(_label(tr("ĐIỀU KHIỂN"), 18, GOLD))
	for r: String in (HELP_ROWS[m] as Array) + HELP_COMMON:
		_help_box.add_child(_label(tr(r), 15, CREAM if not r.begins_with("—") else Color(0.8, 0.75, 0.6)))
	_help.reset_size()


func _build_dialogue() -> void:
	_dlg = _panel()
	var v := VBoxContainer.new()
	_dlg.add_child(v)
	_dlg_name = _label("", 22, GOLD)
	v.add_child(_dlg_name)
	_dlg_text = _label("", 21)
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.custom_minimum_size = Vector2(820, 70)
	v.add_child(_dlg_text)
	v.add_child(_label(tr("[F] hoặc [Space] để tiếp tục"), 14, Color(0.8, 0.75, 0.6)))
	_dlg.visible = false
	_place(_dlg, Control.PRESET_CENTER_BOTTOM, Vector2(0, 40), Vector2(860, 150))


func _build_shop() -> void:
	_shop = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_shop.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_shop_title = _label(tr("XƯỞNG ĐÓNG TÀU"), 26, GOLD)
	_shop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_shop_title)
	_shop_gold = _label(tr("Vàng: %s") % "0", 22, GOLD)
	top.add_child(_shop_gold)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(20, 0)
	top.add_child(gap)
	var close := _button(tr("Đóng [Esc]"))
	close.pressed.connect(close_modal)
	top.add_child(close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_repair_btn = _button(tr("Sửa tàu"))
	_repair_btn.pressed.connect(func() -> void: world.call("shop_repair"))
	_repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_repair_btn)
	var port_btn := _button(tr("Chợ · nâng cấp · trang bị"))
	port_btn.pressed.connect(func() -> void:
		_shop.visible = false
		var isl: Variant = world.get("_land_island")
		var idx: int = (world.get("islands") as Array).find(isl)
		_port.open(maxi(idx, 0), str((isl as Island).def.get("port", tr("Cảng"))) if isl != null else tr("Cảng"))
		modal = "port")
	row.add_child(port_btn)
	var paint_btn := _button(tr("Trang trí tàu"))
	paint_btn.pressed.connect(func() -> void:
		_shop.visible = false
		var isl: Variant = world.get("_land_island")
		var idx: int = (world.get("islands") as Array).find(isl)
		open_paint(maxi(idx, 0), str((isl as Island).def.get("port", tr("Cảng"))) if isl != null else tr("Cảng")))
	row.add_child(paint_btn)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(900, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_shop_rows = VBoxContainer.new()
	_shop_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_rows.add_theme_constant_override("separation", 8)
	sc.add_child(_shop_rows)
	_shop.visible = false
	_place(_shop, Control.PRESET_CENTER, Vector2.ZERO)
	_port = PortPanel.new()
	_port.world = world
	_port.visible = false
	_port.closed.connect(close_modal)
	_place(_port, Control.PRESET_CENTER, Vector2.ZERO)
	_mates = MatePanel.new()
	_mates.world = world
	_mates.visible = false
	_mates.closed.connect(close_modal)
	_place(_mates, Control.PRESET_CENTER, Vector2.ZERO)


var _settings_panel: SettingsPanel
var _wanted: Label
var _weap: Label
var _port: PortPanel


func set_wanted(v: float) -> void:
	var n := Game.wanted_stars()
	_wanted.visible = n > 0
	if n > 0:
		_wanted.text = tr("Truy nã: %s") % ("★".repeat(n) + "☆".repeat(4 - n))


func _build_pause() -> void:
	_pause = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_pause.add_child(v)
	var t := _label(tr("TẠM DỪNG"), 28, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b1 := _button(tr("Tiếp tục"))
	b1.pressed.connect(close_modal)
	v.add_child(b1)
	var b3 := _button(tr("Bị kẹt? Thuỷ thủ đón về tàu (50 vàng)"))
	b3.pressed.connect(func() -> void: world.call("rescue_to_ship"))
	v.add_child(b3)
	var b6 := _button(tr("Thư trong chai [L]"))
	b6.pressed.connect(func() -> void:
		close_modal()
		open_letters())
	v.add_child(b6)
	var b4 := _button(tr("Cài đặt"))
	b4.pressed.connect(func() -> void:
		_pause.visible = false
		_settings_panel.visible = true
		modal = "settings")
	v.add_child(b4)
	var b5 := _button(tr("Lưu và về màn hình chính"))
	b5.pressed.connect(func() -> void: world.call("quit_to_menu"))
	v.add_child(b5)
	var b2 := _button(tr("Lưu và thoát game"))
	b2.pressed.connect(func() -> void: world.call("quit_game"))
	v.add_child(b2)
	_pause.visible = false
	_place(_pause, Control.PRESET_CENTER, Vector2.ZERO, Vector2(320, 0))
	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.closed.connect(func() -> void:
		_settings_panel.visible = false
		_pause.visible = true
		modal = "pause")
	_place(_settings_panel, Control.PRESET_CENTER, Vector2.ZERO)


func _build_map() -> void:
	_map = _panel()
	var v := VBoxContainer.new()
	_map.add_child(v)
	v.add_child(_label(tr("HẢI ĐỒ  ·  [M] hoặc [Esc] để đóng"), 20, GOLD))
	var m := Control.new()
	m.set_script(MinimapScript)
	m.set("world", world)
	m.set("big", true)
	m.custom_minimum_size = Vector2(720, 720)
	v.add_child(m)
	v.add_child(_label(tr("Chuột trái vào cảng đã ghé: đi nhanh (khi đang cầm lái) · Chuột phải vào chỗ bất kỳ: đặt điểm đến cho người lái (bấm lại vào dấu để huỷ)"), 14, GOLD))
	v.add_child(_label(tr("Chấm vàng: cảng · đỏ: hải tặc · trắng: hải quân · xanh: tàu buôn · đảo xám: chưa đặt chân tới · vùng màu: lãnh hải Đông Lam (lam), Xích Thạch (đỏ), Bạch Hải (lục) · chai xanh: thư đã nhặt, vòng đứt: tin đồn chai thư"), 14, Color(0.85, 0.8, 0.65)))
	_map.visible = false
	_place(_map, Control.PRESET_CENTER, Vector2.ZERO)


# ---------- API cho World ----------

# ---------- Nhiệm vụ, đồng hồ ----------

func _build_tracker() -> void:
	_tracker = PanelContainer.new()
	_tracker.add_theme_stylebox_override("panel", _style(Color(0.10, 0.07, 0.05, 0.70)))
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker_box = VBoxContainer.new()
	_tracker_box.add_theme_constant_override("separation", 2)
	_tracker.add_child(_tracker_box)
	_tracker.visible = false
	_place(_tracker, Control.PRESET_TOP_RIGHT, Vector2(16, 16), Vector2(210, 0))


func _build_contracts() -> void:
	_contracts = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_contracts.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_contracts_title = _label(tr("HỢP ĐỒNG"), 26, GOLD)
	_contracts_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_contracts_title)
	var hire := _button(tr("Thuê thuỷ thủ"))
	hire.pressed.connect(func() -> void: world.call("open_crew_hire"))
	top.add_child(hire)
	var mate_btn := _button(tr("Thuyền phó"))
	mate_btn.pressed.connect(func() -> void: world.call("open_mates", "tavern"))
	top.add_child(mate_btn)
	var close := _button(tr("Đóng [Esc]"))
	close.pressed.connect(close_modal)
	top.add_child(close)
	v.add_child(_label(tr("Chủ quán rỉ tai vài mối làm ăn. Nhận tối đa 3 hợp đồng cùng lúc; xem / huỷ ở nhật ký (phím J)."), 15, Color(0.86, 0.82, 0.70)))
	_contracts_rows = VBoxContainer.new()
	_contracts_rows.add_theme_constant_override("separation", 8)
	_contracts_rows.custom_minimum_size = Vector2(880, 0)
	v.add_child(_contracts_rows)
	_contracts.visible = false
	_place(_contracts, Control.PRESET_CENTER, Vector2.ZERO)


func _build_journal() -> void:
	_journal = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_journal.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var t := _label(tr("NHẬT KÝ NHIỆM VỤ"), 26, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var close := _button(tr("Đóng [J]"))
	close.pressed.connect(close_modal)
	top.add_child(close)
	_journal_rows = VBoxContainer.new()
	_journal_rows.add_theme_constant_override("separation", 8)
	_journal_rows.custom_minimum_size = Vector2(820, 0)
	v.add_child(_journal_rows)
	_journal.visible = false
	_place(_journal, Control.PRESET_CENTER, Vector2.ZERO)


func set_clock(text: String) -> void:
	text = tr(text)
	if _clock != null and _clock.text != text:
		_clock.text = text


## lines: [{title, obj, dist (-1 nếu không rõ), story}]
var _tracker_obj: Array = []     # nhãn mục tiêu của từng dòng, để chỉ đổi số khoảng cách


func _tracker_obj_text(l: Dictionary) -> String:
	var d: int = int(l["dist"])
	if d >= 0:
		d = int(round(d / 10.0)) * 10
	return tr(str(l["obj"])) + ("  ·  %s m" % fmt(d) if d >= 0 else "")


func set_tracker(lines: Array) -> void:
	# Chỉ dựng lại khung khi danh sách nhiệm vụ đổi; khoảng cách đổi thì chỉ sửa chữ (dựng lại mỗi khung hình rất tốn).
	var shape: Array = []
	for l: Dictionary in lines:
		shape.append([l["title"], l["obj"], bool(l["story"]), int(l["dist"]) >= 0])
	var sig := var_to_str(shape)
	if sig == _tracker_sig:
		for i in mini(lines.size(), _tracker_obj.size()):
			var lab: Label = _tracker_obj[i]
			var t := _tracker_obj_text(lines[i])
			if lab.text != t:
				lab.text = t
		return
	_tracker_sig = sig
	_tracker_obj = []
	for c in _tracker_box.get_children():
		_tracker_box.remove_child(c)
		c.queue_free()
	_tracker.visible = not lines.is_empty()
	_tracker.set_deferred("size", Vector2(210, 0))   # co lại khi ít dòng hơn
	if lines.is_empty():
		return
	_tracker_box.add_child(_label(tr("NHIỆM VỤ  ·  J"), 14, Color(0.85, 0.75, 0.55)))
	for l: Dictionary in lines:
		var title := _label(("★ " if bool(l["story"]) else "") + tr(str(l["title"])), 15, GOLD if bool(l["story"]) else CREAM)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size = Vector2(186, 0)
		_tracker_box.add_child(title)
		var obj := _label(_tracker_obj_text(l), 13, Color(0.86, 0.84, 0.76))
		_tracker_obj.append(obj)
		obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		obj.custom_minimum_size = Vector2(186, 0)
		_tracker_box.add_child(obj)


## Tiêu đề / mô tả nhiệm vụ theo ngôn ngữ đang chơi (qua quests.title_of / desc_of nếu có).
func _q_title(q: Dictionary) -> String:
	var qs: Variant = world.get("quests") if world != null else null
	return str(qs.call("title_of", q)) if qs != null else tr(str(q.get("title", "")))


func _q_desc(q: Dictionary) -> String:
	var qs: Variant = world.get("quests") if world != null else null
	return str(qs.call("desc_of", q)) if qs != null else tr(str(q.get("desc", "")))


func open_contracts(title: String, board: Array, on_accept: Callable) -> void:
	_contracts_title.text = tr(title)
	for c in _contracts_rows.get_children():
		_contracts_rows.remove_child(c)
		c.queue_free()
	for q: Dictionary in board:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style(Color(0.20, 0.14, 0.08, 0.9)))
		var h := HBoxContainer.new()
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_label(_q_title(q), 21, GOLD))
		var d := _label(_q_desc(q), 15)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(600, 0)
		v.add_child(d)
		v.add_child(_label(tr("Thưởng: %s vàng") % fmt(int(q.get("reward", 0))), 15, Color(0.95, 0.85, 0.5)))
		var b := _button(tr("Nhận"))
		b.custom_minimum_size = Vector2(150, 0)
		var qq := q
		b.pressed.connect(func() -> void: on_accept.call(qq))
		h.add_child(b)
		_contracts_rows.add_child(row)
	_contracts.visible = true
	modal = "contracts"


func open_journal(active: Array, on_abandon: Callable) -> void:
	for c in _journal_rows.get_children():
		_journal_rows.remove_child(c)
		c.queue_free()
	if active.is_empty():
		_journal_rows.add_child(_label(tr("Chưa có nhiệm vụ nào. Ghé quán rượu ở các cảng để nhận hợp đồng."), 17))
	for q: Dictionary in active:
		var row := PanelContainer.new()
		var story := bool(q.get("story", false))
		row.add_theme_stylebox_override("panel", _style(Color(0.28, 0.22, 0.08, 0.95) if story else Color(0.20, 0.14, 0.08, 0.9)))
		var h := HBoxContainer.new()
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_label((tr("★ Cốt truyện · %s") if story else tr("Hợp đồng · %s")) % _q_title(q), 20, GOLD))
		var d := _label(_q_desc(q), 15)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(560, 0)
		v.add_child(d)
		v.add_child(_label(tr("Thưởng: %s vàng") % fmt(int(q.get("reward", 0))), 15, Color(0.95, 0.85, 0.5)))
		if not story:
			var b := _button(tr("Huỷ"))
			b.custom_minimum_size = Vector2(120, 0)
			var qq := q
			b.pressed.connect(func() -> void:
				on_abandon.call(qq)
				open_journal(active, on_abandon))
			h.add_child(b)
		_journal_rows.add_child(row)
	_journal.visible = true
	modal = "journal"


var _recent_toasts := {}


func toast(text: String) -> void:
	text = tr(text)   # người gọi đã tr rồi thì tr lần nữa trả nguyên văn
	# Cùng một câu trong 8 giây thì không hiện lại (tránh dồn thông báo trùng).
	var now := Time.get_ticks_msec()
	if now - int(_recent_toasts.get(text, -100000)) < 8000:
		return
	_recent_toasts[text] = now
	var l := _label(text, 22, CREAM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if text.length() > 70:   # câu dài: xuống dòng, không tràn màn hình
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 760.0
	_toasts.add_child(l)
	while _toasts.get_child_count() > 3:   # nhiều hơn là thành một khối chữ che màn hình
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(clampf(text.length() * 0.065, 3.2, 8.0))   # câu dài cần đọc lâu hơn
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


## Gỡ ngay thông báo đã hết ý nghĩa (vd "nhảy xuống đây" khi đã ở dưới nước).
func dismiss_toast(prefix: String) -> void:
	var tp := tr(prefix)
	for c in _toasts.get_children():
		if c is Label and ((c as Label).text.begins_with(prefix) or (c as Label).text.begins_with(tp)):
			_toasts.remove_child(c)
			c.queue_free()


func set_prompt(text: String) -> void:
	text = tr(text)
	if _prompt.text != text:
		_prompt.text = text


func toggle_help() -> void:
	_help.visible = not _help.visible


func set_help(on: bool) -> void:
	_help.visible = on


func fade(to_alpha: float, time: float) -> void:
	var tw := _fade.create_tween()
	tw.tween_property(_fade, "color:a", to_alpha, time)


func update_sea(ship: Ship, at_sea: bool) -> void:
	_combat_label.visible = bool(world.get("in_combat"))
	_sea_panel.visible = at_sea
	if not is_instance_valid(ship):
		return
	_ship.text = "%s  ·  %d / %d" % [tr(str(ship.spec["name"])), int(round(ship.hp)), int(round(ship.max_hp))]
	_hp.value = ship.hp / ship.max_hp
	if not at_sea:
		_heading.text = ""
		return
	var sail_names := ["hạ", "nửa buồm", "căng hết"]
	_sail.text = tr("Buồm: %s") % tr(sail_names[ship.sail_level] as String)
	if ship.crew_managed and ship.sail_target != ship.sail_level:
		_sail.text += " → %s (%s)" % [tr(sail_names[ship.sail_target] as String), tr("đang kéo") if ship.sail_hands() > 0 else tr("không ai kéo buồm")]
	elif ship.anchored:
		_sail.text += "  " + tr("(đang neo)")
	_speed.text = tr("Tốc độ: %.1f hải lý") % (absf(ship.speed) * 0.6)
	var w := tr("Súng mũi (nhìn trước + chuột trái): %s") % (tr("sẵn sàng") if ship.chase_reload <= 0.0 else "%.0fs" % ship.chase_reload)
	if Economy.level("ship", "coi") >= 1:
		w += "\n" + tr("Pháo cối [T]: %s") % (tr("sẵn sàng") if ship.mortar_reload <= 0.0 else "%.0fs" % ship.mortar_reload)
	if ship.crew_managed:
		w += "\n" + tr("Đạn: %s [X]  ·  Thùng thuốc nổ [B]: %d") % [tr(str(world.AMMO_NAMES[ship.ammo])), int(world.get("barrels"))]
		if ship.slow_t > 0.0:
			w += "\n" + tr("Đang vướng đạn xích")
	w += "\n[V] " + (tr("nghỉ chiến đấu") if bool(world.get("combat_manual")) else (tr("đang chiến đấu") if bool(world.get("in_combat")) else tr("vào chiến đấu mới bắn được pháo")))
	if ship.crew_managed:
		if Game.mate != "" and Mates.owned(Game.mate):
			w += "\n" + tr("Phó: %s  ·  cấp %d  ·  %s  [P]") % [tr(str(Mates.info(Game.mate).name)), Mates.level(Game.mate), "★".repeat(Mates.star(Game.mate))]
		w += "\n" + tr("Thuỷ thủ: %d / %d  ·  Nhuệ khí: %d (%s)") % [Game.crew.size(), ship.crew_max, int(round(Game.morale)), tr(Crew.morale_word(Game.morale))]
		var fires := ship.hazards.filter(func(h: Dictionary) -> bool: return h.type == "fire").size()
		if not ship.hazards.is_empty():
			w += "\n" + tr("Đang cháy: %d  ·  Lỗ thủng: %d") % [fires, ship.hazards.size() - fires]
		w += "\n" + ShipDamage.status_text(ship)
	_weap.text = w
	var f := ship.forward()
	var deg := fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)
	var names := ["Bắc", "Đông Bắc", "Đông", "Đông Nam", "Nam", "Tây Nam", "Tây", "Tây Bắc"]
	_heading.text = "%03d°  %s" % [int(deg), tr(names[int(round(deg / 45.0)) % 8] as String)]


func update_foot(ch: PlayerCharacter, on_foot: bool) -> void:
	_foot_panel.visible = on_foot
	_cross.visible = on_foot and (ch.aiming or int(world.get("swivel_at")) >= 0)
	if _hurt.color.a > 0.0:
		_hurt.color.a = maxf(0.0, _hurt.color.a - get_process_delta_time() * 0.9)
	if not on_foot:
		return
	var swimming := ch.level == "swim"
	_breath.visible = swimming
	_breath_label.visible = swimming
	_breath.value = ch.breath
	_foot_hp.value = ch.hp / ch.max_hp
	_foot_reload.value = 1.0 - ch.reload_t / maxf(ch.reload_full, 0.01)
	var arms := "%s [1]  ·  %s [2]" % [tr(str(Weapons.MELEE[Game.melee].name)), tr(str(Weapons.GUNS[Game.gun].name))]
	if Game.charges > 0:
		arms += "  ·  " + tr("Thuốc nổ gài tàu [G]: %d") % Game.charges
	if _foot_arms.text != arms:
		_foot_arms.text = arms
	var st := ""
	if swimming:
		st = (tr("Đang lặn  ·  Space ngoi lên") if ch.breath > 0.25 else tr("SẮP HẾT HƠI — ngoi lên!")) if ch.underwater else tr("Đang bơi  ·  giữ C để lặn")
	elif ch.crouching:
		st = tr("Ẩn trong bụi rậm") if ch.in_bush else tr("Đang cúi lén")
	elif ch.blocking:
		st = tr("Đang đỡ đòn")
	var wl: Node = world.get("wildlife")
	if wl != null and float(wl.get("poison_t")) > 0.0:
		st = (tr("Trúng nọc rắn  ·  %s") % st) if st != "" else tr("Trúng nọc rắn — máu tụt dần")
	_foot_state.text = st


## Bảng săn cá (xuồng, cá đang móc). Chuỗi rỗng thì ẩn.
func set_hunt(text: String) -> void:
	_hunt_panel.visible = text != ""
	_hunt_label.text = tr(text)


func set_water_tint(k: float, deep: float) -> void:
	_water.color = Color(0.0, lerpf(0.28, 0.10, deep), lerpf(0.38, 0.20, deep), k * lerpf(0.16, 0.34, deep))


func flash_damage() -> void:
	_hurt.color.a = 0.35


## Đếm ngược ngòi thuốc nổ (chuỗi rỗng thì ẩn).
func set_fuse(text: String) -> void:
	_fuse.visible = text != ""
	text = tr(text)
	if _fuse.text != text:
		_fuse.text = text
		_fuse.reset_size()
		_reposition(_fuse)


## Chớp sáng cả màn hình khi vụ nổ ở sát bên (k: 0..1, 1 = sát tâm nổ).
func blast_flash(k: float) -> void:
	_flash.color.a = maxf(_flash.color.a, clampf(0.15 + 0.5 * k, 0.0, 0.6))
	var tw := _flash.create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35 + 0.4 * k).set_ease(Tween.EASE_OUT)


func show_dialogue(speaker: String, lines: Array, on_done := Callable()) -> void:
	_dlg_lines = lines
	_dlg_i = 0
	_dlg_done = on_done
	_dlg_name.text = tr(speaker)
	_dlg_text.text = tr(str(lines[0]))
	_dlg.visible = true
	modal = "dialogue"


func advance_dialogue() -> void:
	_dlg_i += 1
	if _dlg_i < _dlg_lines.size():
		_dlg_text.text = tr(str(_dlg_lines[_dlg_i]))
		Sfx.play("ui", null, -8.0)
		return
	_dlg.visible = false
	modal = ""
	var cb := _dlg_done
	_dlg_done = Callable()
	if cb.is_valid():
		cb.call()


## Bảng tù binh (mở từ buồng giam, cũng là một tab trong bảng cảng).
func open_prisoners() -> void:
	var isl: Variant = world.get("_land_island")
	_port.open(0, str((isl as Island).def.get("port", "")) if isl != null and (isl as Island).has_port else tr("Trên tàu"), "prisoners", bool(world.call("at_port")))
	modal = "port"


func set_spy(on: bool, text: String) -> void:
	_spy.visible = on
	_spy_label.visible = on
	_prompt.visible = not on
	text = tr(text)
	if on and _spy_label.text != text:
		_spy_label.text = text


## Sau khi chiếm tàu: chọn một phần thưởng thêm.
func open_home() -> void:
	var home_isl := "Đảo Mỏ Neo"   # no-tr  (tên riêng)
	_port.open(0, tr("Căn cứ %s") % home_isl, "home", true)
	modal = "port"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func open_plunder() -> void:
	if _plunder == null:
		_plunder = _panel()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		_plunder.add_child(v)
		v.add_child(_label(tr("CHIẾN LỢI PHẨM — chọn một"), 26, GOLD))
		for opt: Array in [["repair", tr("Vá thân tàu mình (+45% độ bền)")], ["loot", tr("Vét thêm hàng và vàng (+%d%% vàng)") % int(round(Economy.PLUNDER_EXTRA * 100.0))], ["quiet", tr("Phao tin tàu kia đắm (truy nã giảm một sao)")]]:
			var b := _button(str(opt[1]))
			var kind: String = opt[0]
			b.custom_minimum_size = Vector2(520, 0)
			b.pressed.connect(func() -> void: world.call("plunder_choose", kind))
			v.add_child(b)
		_plunder_fleet = _button("")
		_plunder_fleet.custom_minimum_size = Vector2(520, 0)
		_plunder_fleet.pressed.connect(func() -> void: world.call("plunder_choose", "fleet"))
		v.add_child(_plunder_fleet)
		_place(_plunder, Control.PRESET_CENTER, Vector2.ZERO)
	if _plunder_fleet != null:
		_plunder_fleet.disabled = not Fleet.has_room()
		_plunder_fleet.text = tr("Gửi tàu về hạm đội (%d/%d)") % [Game.fleet.size(), Fleet.cap()]
	close_modal()
	_plunder.visible = true
	modal = "plunder"


func open_mates(ashore: bool, port_index: int, tab := "mine") -> void:
	close_modal()
	_mates.open(ashore, port_index, tab)
	modal = "mates"


## Thuê thuỷ thủ từ quán rượu: bảng cảng mở thẳng tab thuỷ thủ.
func open_crew_hire(port_index: int, port_name: String) -> void:
	close_modal()
	_port.open(port_index, port_name, "crew")
	modal = "port"


## Bảng cảng mở thẳng tab Trang trí (sơn thân, màu buồm, cờ riêng).
func open_paint(port_index: int, port_name: String) -> void:
	close_modal()
	_port.open(port_index, port_name, "paint")
	modal = "port"


func open_shop(port_name: String) -> void:
	_shop_title.text = tr("XƯỞNG ĐÓNG TÀU  ·  %s") % port_name
	refresh_shop()
	_shop.visible = true
	modal = "shop"


func refresh_shop() -> void:
	_refresh_gold()
	for c in _shop_rows.get_children():
		_shop_rows.remove_child(c)
		c.queue_free()
	var ps: Ship = world.get("player_ship")
	var cost := 0
	if is_instance_valid(ps):
		cost = ShipDamage.port_cost(ps)
	_repair_btn.text = tr("Tàu còn nguyên vẹn") if cost <= 0 else tr("Sửa tàu  ·  %s vàng") % fmt(cost)
	_repair_btn.disabled = cost <= 0 or Game.gold < cost
	for s: Dictionary in Game.SHIPS:
		var row := PanelContainer.new()
		var is_cur: bool = s["id"] == Game.current
		row.add_theme_stylebox_override("panel", _style(Color(0.20, 0.14, 0.08, 0.9) if not is_cur else Color(0.28, 0.22, 0.08, 0.95)))
		var h := HBoxContainer.new()
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_label("%s   ·   %s" % [tr(str(s["name"])), tr(str(s["cls"]))], 21, GOLD))
		v.add_child(_label(tr(str(s["desc"])), 16))
		v.add_child(_label(tr("Thân tàu: %d   ·   Pháo: %d khẩu   ·   Tốc độ: %.0f hải lý   ·   Bẻ lái: %d°/giây") % [
			int(s["hp"]), int(s["guns"]) * 2, float(s["speed"]) * 0.6, int(s["turn"])], 15, Color(0.86, 0.84, 0.76)))
		var b: Button
		var id: String = s["id"]
		if is_cur:
			b = _button(tr("Đang dùng"))
			b.disabled = true
		elif Game.owned.has(id):
			b = _button(tr("Chuyển sang"))
		else:
			b = _button(tr("Mua  ·  %s vàng") % fmt(int(s["price"])))
			b.disabled = Game.gold < int(s["price"])
		b.custom_minimum_size = Vector2(210, 0)
		b.pressed.connect(func() -> void: world.call("shop_buy", id))
		h.add_child(b)
		_shop_rows.add_child(row)


## Đọc một lá thư trong chai vừa nhặt (lines: phần thưởng) hoặc đọc lại (lines rỗng).
func open_letter(id: String, lines: Array = []) -> void:
	close_modal()
	_letters.show_letter(id, lines)
	modal = "letter"


## Bộ sưu tập thư trong chai (phím L).
func open_letters() -> void:
	close_modal()
	_letters.show_list()
	modal = "letters"


func open_pause() -> void:
	_pause.visible = true
	modal = "pause"


func toggle_map() -> void:
	if modal == "map":
		close_modal()
	elif modal == "":
		_map.visible = true
		modal = "map"


func close_modal() -> void:
	if modal == "dialogue":
		_dlg.visible = false
		_dlg_done = Callable()
	_shop.visible = false
	_pause.visible = false
	_map.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false
	if _port != null:
		_port.visible = false
	if _mates != null:
		_mates.visible = false
	if _plunder != null:
		_plunder.visible = false
	if _contracts != null:
		_contracts.visible = false
		_journal.visible = false
	if _letters != null:
		_letters.visible = false
	modal = ""


func _process(_d: float) -> void:
	_overlay.queue_redraw()


# ---------- Thanh máu tàu địch + tên cảng, vẽ đè lên cảnh 3D ----------

func _to_canvas(screen: Vector2) -> Vector2:
	return get_viewport().get_stretch_transform().affine_inverse() * screen


func _draw_overlay() -> void:
	if world == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var font := _overlay.get_theme_default_font()
	var focus: Vector3 = world.call("focus_position")
	var ch: Node = world.get("character")
	var below: bool = ch != null and bool(ch.get("active")) and str(ch.get("level")) == "hold"
	# Tàu gần vẽ trước; nhãn nào đè lên nhãn đã vẽ thì đẩy lên, đẩy mãi không lọt thì bỏ tên (vẫn giữ thanh máu).
	var near_ships: Array = []
	for e0: Variant in world.get("enemies"):
		if not below and is_instance_valid(e0) and not (e0 as Ship).sinking:
			var d0 := (e0 as Ship).global_position.distance_to(focus)
			if d0 <= 520.0:
				near_ships.append([d0, e0])
	near_ships.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var taken: Array = []
	for pair: Array in near_ships:
		var e: Ship = pair[1]
		var wp := e.global_position + Vector3(0, float(e.spec["freeboard"]) + float(e.spec["length"]) * 0.5 + 6.0, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := _to_canvas(cam.unproject_position(wp))
		var col := Color(0.95, 0.25, 0.2) if e.faction == "pirate" else (Color(0.95, 0.95, 1.0) if e.faction == "navy" else Color(0.45, 0.72, 1.0))
		var w := 110.0
		_overlay.draw_rect(Rect2(sp + Vector2(-w * 0.5 - 1, -1), Vector2(w + 2, 9)), Color(0, 0, 0, 0.7))
		_overlay.draw_rect(Rect2(sp + Vector2(-w * 0.5, 0), Vector2(w * e.hp / e.max_hp, 7)), col)
		var en_name := tr(e.display_name)
		var tw := font.get_string_size(en_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 8.0
		var ly := -6.0
		var placed := false
		for tries in 4:
			var r := Rect2(sp + Vector2(-tw * 0.5, ly - 15.0), Vector2(tw, 17.0))
			var hit := false
			for q: Rect2 in taken:
				if q.intersects(r):
					hit = true
					break
			if not hit:
				taken.append(r)
				placed = true
				break
			ly -= 18.0
		if placed:
			_overlay.draw_string_outline(font, sp + Vector2(-240, ly), en_name, HORIZONTAL_ALIGNMENT_CENTER, 480, 15, 4, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, sp + Vector2(-240, ly), en_name, HORIZONTAL_ALIGNMENT_CENTER, 480, 15, col.lightened(0.4))
	for c: Variant in world.get("combatants"):
		if is_instance_valid(c) and c is Animal:
			# Thú bị thương: tên + thanh máu trên đầu (scripts/animal.gd).
			var an := c as Animal
			if not an.alive or an.hp >= an.max_hp:
				continue
			var ah := an.head_global()
			if ah.distance_to(cam.global_position) > 60.0 or cam.is_position_behind(ah):
				continue
			var ap := _to_canvas(cam.unproject_position(ah))
			_overlay.draw_rect(Rect2(ap + Vector2(-26, -4), Vector2(52, 6)), Color(0, 0, 0, 0.7))
			_overlay.draw_rect(Rect2(ap + Vector2(-25, -3), Vector2(50.0 * an.hp / an.max_hp, 4)), Color(0.95, 0.25, 0.2))
			_overlay.draw_string_outline(font, ap + Vector2(-80, -9), tr(an.display_name), HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 4, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, ap + Vector2(-80, -9), tr(an.display_name), HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color(1.0, 0.9, 0.75))
			continue
		if not (c is Fighter) or not is_instance_valid(c):
			continue
		var f := c as Fighter
		if not f.alive:
			continue
		var hp3 := f.head_global()
		var fd := hp3.distance_to(cam.global_position)
		if fd > 70.0 or cam.is_position_behind(hp3):
			continue
		var fp := _to_canvas(cam.unproject_position(hp3))
		if f.team == "enemy":
			if f.hp < f.max_hp or f.state == "combat":
				_overlay.draw_rect(Rect2(fp + Vector2(-26, -4), Vector2(52, 6)), Color(0, 0, 0, 0.7))
				_overlay.draw_rect(Rect2(fp + Vector2(-25, -3), Vector2(50.0 * f.hp / f.max_hp, 4)), Color(0.95, 0.25, 0.2))
			if f.state == "combat":
				_overlay.draw_string_outline(font, fp + Vector2(-20, -10), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, 5, Color(0, 0, 0))
				_overlay.draw_string(font, fp + Vector2(-20, -10), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color(1.0, 0.25, 0.2))
			elif f.meter > 0.02:
				_overlay.draw_arc(fp + Vector2(0, -18), 9.0, -PI * 0.5, -PI * 0.5 + TAU * f.meter, 20, Color(1.0, 0.85, 0.2), 4.0)
				_overlay.draw_string_outline(font, fp + Vector2(-20, -11), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 16, 4, Color(0, 0, 0))
				_overlay.draw_string(font, fp + Vector2(-20, -11), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Color(1.0, 0.9, 0.3))
		elif f.hp < f.max_hp:
			_overlay.draw_rect(Rect2(fp + Vector2(-21, -4), Vector2(42, 5)), Color(0, 0, 0, 0.6))
			_overlay.draw_rect(Rect2(fp + Vector2(-20, -3), Vector2(40.0 * f.hp / f.max_hp, 3)), Color(0.35, 0.8, 0.4))
	var qs: Node = world.get("quests")
	if qs != null and qs.has_method("markers"):
		for mk: Dictionary in qs.call("markers"):
			var mp: Vector3 = mk["pos"]
			if cam.is_position_behind(mp):
				continue
			var md := Vector2(mp.x - focus.x, mp.z - focus.z).length()
			var m2 := _to_canvas(cam.unproject_position(mp))
			var mc := GOLD if bool(mk["story"]) else Color(1.0, 0.95, 0.75)
			var dia := PackedVector2Array([m2 + Vector2(0, -11), m2 + Vector2(8, 0), m2 + Vector2(0, 11), m2 + Vector2(-8, 0)])
			if not (is_finite(m2.x) and is_finite(m2.y)):
				continue
			# Dấu nhiệm vụ rơi đúng vùng thông báo thì mờ đi để không đè chữ.
			if _toasts.get_child_count() > 0 and _to_canvas(Vector2.ZERO).y <= m2.y and _toasts.get_global_rect().grow(24.0).has_point(m2):
				continue
			_overlay.draw_circle(m2, 9.0, Color(0, 0, 0, 0.55))
			_overlay.draw_polyline(dia + PackedVector2Array([dia[0]]), mc, 2.5)
			var mt := "%s  ·  %s m" % [tr(str(mk["label"])), fmt(int(md))]
			_overlay.draw_string_outline(font, m2 + Vector2(-150, -16), mt, HORIZONTAL_ALIGNMENT_CENTER, 300, 15, 5, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, m2 + Vector2(-150, -16), mt, HORIZONTAL_ALIGNMENT_CENTER, 300, 15, mc)
	var fts2: Variant = world.get("forts")
	if fts2 is Array:
		for fo: Node3D in fts2:
			if not is_instance_valid(fo):
				continue
			var fp := fo.global_position + Vector3(0, 22, 0)
			var fd := fp.distance_to(focus)
			if fd > 1500.0 or fd < 25.0 or cam.is_position_behind(fp):
				continue
			var f2d := _to_canvas(cam.unproject_position(fp))
			var hostile: bool = fo.call("is_hostile")
			var fcol := Color(1.0, 0.45, 0.35) if hostile else Color(0.5, 1.0, 0.55)
			var ftxt := "%s  ·  %d m" % [str(fo.call("title")), int(fd)]
			if hostile:
				ftxt += "  ·  " + tr("tháp còn %d") % int(fo.call("alive_towers"))
			_overlay.draw_string_outline(font, f2d + Vector2(-170, -34), ftxt, HORIZONTAL_ALIGNMENT_CENTER, 340, 16, 5, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, f2d + Vector2(-170, -34), ftxt, HORIZONTAL_ALIGNMENT_CENTER, 340, 16, fcol)
			if hostile:
				for t_v in fo.get("towers"):
					var tw: Node3D = t_v
					if not bool(tw.get("alive")):
						continue
					var tp := tw.global_position + Vector3(0, 18, 0)
					if cam.is_position_behind(tp) or tp.distance_to(focus) > 450.0:
						continue
					var t2d := _to_canvas(cam.unproject_position(tp))
					var frac := float(tw.get("hp")) / float(tw.get("max_hp"))
					_overlay.draw_rect(Rect2(t2d + Vector2(-31, -1), Vector2(62, 8)), Color(0, 0, 0, 0.7))
					_overlay.draw_rect(Rect2(t2d + Vector2(-30, 0), Vector2(60.0 * frac, 6)), Color(0.95, 0.45, 0.2))
	if bool(world.call("player_aboard")):
		for site: Node3D in world.get("dive_sites"):
			var sd: Dictionary = site.get("def")
			if not Game.wrecks.has(str(sd["id"])):
				continue
			var sp3 := Vector3(float(sd["x"]), 6.0, float(sd["z"]))
			var sdist := Vector2(sp3.x - focus.x, sp3.z - focus.z).length()
			if sdist > 900.0 or cam.is_position_behind(sp3):
				continue
			var s2d := _to_canvas(cam.unproject_position(sp3))
			var stxt := "%s  ·  %d m" % [tr(str(sd["name"])), int(sdist)]
			_overlay.draw_string_outline(font, s2d + Vector2(-140, 0), stxt, HORIZONTAL_ALIGNMENT_CENTER, 280, 16, 5, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, s2d + Vector2(-140, 0), stxt, HORIZONTAL_ALIGNMENT_CENTER, 280, 16, Color(0.55, 0.9, 1.0))
	if bool(world.call("player_at_sea")):
		for isl: Island in world.get("islands"):
			if not isl.has_port:
				continue
			var d2 := isl.pier_end.distance_to(focus)
			if d2 > 1400.0 or d2 < 30.0:
				continue
			var wp2 := isl.pier_end + Vector3(0, 14, 0)
			if cam.is_position_behind(wp2):
				continue
			var sp2 := _to_canvas(cam.unproject_position(wp2))
			var txt := "%s  ·  %d m" % [str(isl.def["port"]), int(d2)]
			_overlay.draw_string_outline(font, sp2 + Vector2(-140, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 280, 17, 5, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, sp2 + Vector2(-140, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 280, 17, GOLD)
