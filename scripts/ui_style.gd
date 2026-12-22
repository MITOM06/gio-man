class_name UIStyle
extends RefCounted
## Ngôn ngữ giao diện chung: mực tàu, đồng thau, giấy ngà. Mọi màn hình lấy màu, chữ, khung, nút ở đây.
## Phông Alegreya Sans / Alegreya SC (OFL, licenses/alegreya-*-OFL.txt).

const INK := Color(0.055, 0.078, 0.094, 0.94)     # nền bảng
const INK_SOFT := Color(0.055, 0.078, 0.094, 0.74)  # nền bảng trên cảnh 3D
const RAISED := Color(0.106, 0.145, 0.169, 0.96)   # thẻ, nút
const HOVER := Color(0.165, 0.220, 0.247, 0.98)
const DOWN := Color(0.075, 0.102, 0.122, 1.0)
const BRASS := Color(0.804, 0.655, 0.384)
const LINE := Color(0.804, 0.655, 0.384, 0.34)
const BONE := Color(0.933, 0.906, 0.835)
const MUTED := Color(0.624, 0.659, 0.655)
const RED := Color(0.878, 0.400, 0.310)
const GREEN := Color(0.525, 0.737, 0.561)
const BLUE := Color(0.553, 0.745, 0.847)

# Thang chữ (khung logic 1600x900; 1280x720 thu còn 0.8 nên không dùng cỡ dưới 15).
const T_TITLE := 30
const T_HEAD := 21
const T_BODY := 17
const T_SMALL := 15

static var _installed := false
static var _fonts := {}


## Phông theo vai: "body" | "medium" | "bold" | "title". Số luôn kiểu thẳng hàng, rộng đều.
static func font(role := "body") -> Font:
	if not _fonts.has(role):
		var file: String = {"body": "AlegreyaSans-Regular", "medium": "AlegreyaSans-Medium", "bold": "AlegreyaSans-Bold", "title": "AlegreyaSC-Bold"}[role]
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/%s.ttf" % file) as Font
		var ts := TextServerManager.get_primary_interface()
		f.opentype_features = {ts.name_to_tag("lnum"): 1, ts.name_to_tag("tnum"): 1}
		_fonts[role] = f
	return _fonts[role]


static func box(bg := INK, border := LINE, width := 1, pad := 16.0, radius := 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


## Khung bảng lớn: viền đồng mảnh + bóng đổ sâu.
static func frame(bg := INK, border := LINE) -> StyleBoxFlat:
	var sb := box(bg, border, 1, 24.0, 6)
	sb.shadow_color = Color(0, 0, 0, 0.42)
	sb.shadow_size = 22
	return sb


## Thẻ trong bảng (một dòng hàng hoá, một người…); accent = vạch màu bên trái.
static func card(accent := Color(0, 0, 0, 0), bg := RAISED) -> StyleBoxFlat:
	var sb := box(bg, Color(LINE, 0.18), 1, 12.0, 4)
	sb.content_margin_left = 16.0
	if accent.a > 0.0:
		sb.border_color = accent
		sb.set_border_width_all(0)
		sb.border_width_left = 3
	return sb


static func style_button(b: Button, primary := false, pad := 14.0) -> void:
	var looks := {
		"normal": box(RAISED, LINE, 1, pad), "hover": box(HOVER, BRASS, 1, pad),
		"pressed": box(DOWN, BRASS, 1, pad), "disabled": box(Color(RAISED, 0.35), Color(MUTED, 0.16), 1, pad),
		"focus": box(Color(0, 0, 0, 0), BRASS, 1, pad),
	}
	if primary:
		looks["normal"] = box(BRASS.darkened(0.08), BRASS, 1, pad)
		looks["hover"] = box(BRASS.lightened(0.12), BONE, 1, pad)
		looks["pressed"] = box(BRASS.darkened(0.25), BRASS, 1, pad)
	for k: String in looks:
		var sb: StyleBoxFlat = looks[k]
		sb.content_margin_top = 7.0
		sb.content_margin_bottom = 8.0
		b.add_theme_stylebox_override(k, sb)
	var ink := Color(0.10, 0.07, 0.03)
	b.add_theme_color_override("font_color", ink if primary else BONE)
	b.add_theme_color_override("font_hover_color", ink if primary else Color(1.0, 0.96, 0.86))
	b.add_theme_color_override("font_pressed_color", ink if primary else BRASS)
	b.add_theme_color_override("font_disabled_color", Color(MUTED, 0.62))
	b.add_theme_font_override("font", font("medium"))


## Tab đang chọn: chữ đồng + vạch dưới.
static func style_tab(b: Button, on: bool) -> void:
	for k: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := box(HOVER if k == "hover" else Color(0, 0, 0, 0), BRASS, 0, 10.0, 0)
		sb.content_margin_left = 14.0
		sb.content_margin_right = 14.0
		sb.border_width_bottom = 3 if on else 0
		b.add_theme_stylebox_override(k, sb)
	b.add_theme_color_override("font_color", BRASS if on else MUTED)
	b.add_theme_color_override("font_hover_color", BONE)
	b.add_theme_color_override("font_pressed_color", BRASS)
	b.add_theme_font_override("font", font("bold" if on else "medium"))


static func button(text: String, size := T_BODY, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	style_button(b, primary)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


## hud = chữ nằm thẳng trên cảnh 3D (cần viền tối); trong bảng thì không viền.
static func label(text: String, size := T_BODY, color := BONE, role := "body", hud := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(role))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if hud:
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.85))
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		l.add_theme_constant_override("shadow_offset_y", 2)
	return l


static func title(text: String, size := T_TITLE, color := BRASS) -> Label:
	return label(text, size, color, "title")


## Đường kẻ mảnh ngăn phần.
static func rule() -> HSeparator:
	var s := HSeparator.new()
	var sb := StyleBoxLine.new()
	sb.color = LINE
	sb.thickness = 1
	s.add_theme_stylebox_override("separator", sb)
	s.add_theme_constant_override("separation", 8)
	return s


## Áp phông + kiểu mặc định cho mọi Control (kể cả menu thả xuống, thanh kéo, ô đánh dấu). Gọi nhiều lần vô hại.
static func install() -> void:
	if _installed:
		return
	_installed = true
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = T_BODY
	for type: String in ["Button", "OptionButton"]:
		var proto := Button.new()
		style_button(proto)
		for k: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			t.set_stylebox(k, type, proto.get_theme_stylebox(k))
		proto.free()
		t.set_color("font_color", type, BONE)
		t.set_color("font_hover_color", type, Color(1.0, 0.96, 0.86))
		t.set_color("font_pressed_color", type, BRASS)
		t.set_color("font_disabled_color", type, Color(MUTED, 0.62))
	t.set_stylebox("panel", "PanelContainer", frame())
	t.set_stylebox("panel", "PopupMenu", box(INK, LINE, 1, 8.0))
	t.set_stylebox("hover", "PopupMenu", box(HOVER, BRASS, 0, 4.0))
	t.set_color("font_color", "PopupMenu", BONE)
	t.set_color("font_hover_color", "PopupMenu", BRASS)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_stylebox("panel", "TooltipPanel", box(INK, BRASS, 1, 10.0))
	t.set_color("font_color", "TooltipLabel", BONE)
	var track := box(Color(0, 0, 0, 0.55), LINE, 1, 3.0, 4)
	var fill := box(BRASS.darkened(0.15), BRASS, 0, 3.0, 4)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", box(BRASS, BRASS, 0, 3.0, 4))
	var bar := box(Color(0, 0, 0, 0.28), LINE, 0, 3.0, 3)
	var grab := box(Color(BRASS, 0.55), LINE, 0, 3.0, 3)
	t.set_stylebox("scroll", "VScrollBar", bar)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", box(BRASS, LINE, 0, 3.0, 3))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(BRASS, LINE, 0, 3.0, 3))
	for k: String in ["normal", "pressed", "hover", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(k, "CheckBox", box(Color(0, 0, 0, 0), LINE, 0, 4.0))
	t.set_icon("unchecked", "CheckBox", _check_icon(false))
	t.set_icon("checked", "CheckBox", _check_icon(true))
	t.set_constant("h_separation", "CheckBox", 8)
	t.set_color("font_color", "CheckBox", BONE)
	t.set_color("font_hover_color", "CheckBox", BRASS)
	t.set_color("font_pressed_color", "CheckBox", BONE)
	ThemeDB.get_default_theme().merge_with(t)
	ThemeDB.get_default_theme().default_font = t.default_font


## Ô đánh dấu vẽ bằng điểm ảnh (biểu tượng mặc định quá tối trên nền mực).
static func _check_icon(on: bool) -> Texture2D:
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	img.fill(BRASS if on else Color(BRASS, 0.75))
	img.fill_rect(Rect2i(1, 1, 16, 16), BRASS if on else DOWN)
	if on:
		for i in 4:
			img.fill_rect(Rect2i(4 + i, 8 + i, 2, 3), DOWN)
		for i in 7:
			img.fill_rect(Rect2i(7 + i, 11 - i, 2, 3), DOWN)
	return ImageTexture.create_from_image(img)


## Đồng xu vẽ tay, dùng cho mọi chỗ ghi giá.
static func draw_coin(ci: CanvasItem, at: Vector2, r: float) -> void:
	ci.draw_circle(at, r, Color(0.62, 0.46, 0.18), true, -1.0, true)
	ci.draw_circle(at, r - 1.4, Color(0.93, 0.76, 0.36), true, -1.0, true)
	ci.draw_arc(at, r * 0.5, 0.0, TAU, 20, Color(0.62, 0.46, 0.18), 1.2, true)


## Phím bấm: ô nhỏ viền đồng. Trả về bề rộng.
static func draw_key(ci: CanvasItem, at: Vector2, key: String, size := T_SMALL) -> float:
	var f := font("bold")
	var tw := f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var w := maxf(size + 10.0, tw + 14.0)
	var r := Rect2(at, Vector2(w, size + 9.0))
	ci.draw_style_box(box(Color(0.93, 0.90, 0.82, 0.96), Color(0.45, 0.36, 0.20), 1, 0.0, 4), r)
	ci.draw_line(r.position + Vector2(3, r.size.y - 2), r.position + Vector2(w - 3, r.size.y - 2), Color(0.55, 0.45, 0.26), 2.0)
	ci.draw_string(f, at + Vector2((w - tw) * 0.5, size + 2.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.11, 0.09, 0.06))
	return w


static func key_width(key: String, size := T_SMALL) -> float:
	return maxf(size + 10.0, font("bold").get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14.0)


## Thanh đo mảnh (thân tàu, máu thuyền trưởng…) có vạch chia phần tư.
static func draw_gauge(ci: CanvasItem, r: Rect2, frac: float, col: Color) -> void:
	ci.draw_rect(r, Color(0, 0, 0, 0.55))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)
	for i in [1, 2, 3]:
		var x: float = r.position.x + r.size.x * i / 4.0
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.45), 1.0)
	ci.draw_rect(r.grow(1.0), Color(LINE, 0.5), false, 1.0)


## Mở bảng: hiện dần + phóng nhẹ (không phụ thuộc time_scale vì tạm dừng đặt 0).
static func pop(c: Control) -> void:
	c.modulate.a = 0.0
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(0.975, 0.975)
	var tw := c.create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.14)
	tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT)
