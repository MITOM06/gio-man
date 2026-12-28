class_name LetterPanel
extends PanelContainer
## Bảng thư trong chai (scripts/bottles.gd): đọc một lá thư (giấy cũ) hoặc xem cả bộ sưu tập (phím L).

signal closed

const GOLD := UIStyle.BRASS
const CREAM := UIStyle.BONE
const INK := Color(0.22, 0.14, 0.07)

var world: Node
var mode := ""                 # "letter" | "list"
var _box: VBoxContainer
var _rumor_msg := ""


func _ready() -> void:
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _ink(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(680, 0)   # nhãn tự xuống dòng phải có bề rộng, không thì cao vọt
	return l


func _row_btns(parent: Control, btns: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_END
	for b: Button in btns:
		h.add_child(b)
	parent.add_child(h)


## Một lá thư trên nền giấy cũ. lines: dòng phần thưởng vừa nhận (rỗng khi đọc lại).
func show_letter(id: String, lines: Array) -> void:
	Sfx.play("paper", null, -4.0)
	mode = "letter"
	_clear()
	var l := Bottles.letter(id)
	add_theme_stylebox_override("panel", SettingsPanel.style(Color(0.90, 0.83, 0.66, 0.98), Color(0.45, 0.30, 0.14, 1.0)))
	custom_minimum_size = Vector2(720, 0)
	var arc := str(l.get("arc", ""))
	var idx := 0
	for i in Bottles.arc_letters(arc).size():
		if str(Bottles.arc_letters(arc)[i]["id"]) == id:
			idx = i + 1
	_box.add_child(_ink(tr("THƯ TRONG CHAI  ·  %s %d/%d") % [tr(str(Bottles.ARCS[arc]["name"])).to_upper(), idx, Bottles.arc_letters(arc).size()], 15, Color(0.45, 0.30, 0.14)))
	var head := _ink(tr(str(l.get("title", ""))), 30)
	head.add_theme_font_override("font", UIStyle.font("title"))
	_box.add_child(head)
	var body := _ink(tr(str(l.get("text", ""))), 21)
	_box.add_child(body)
	var sign := _ink("— " + tr(str(l.get("sign", ""))), 18, Color(0.35, 0.22, 0.10))
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_box.add_child(sign)
	if not lines.is_empty():
		var sep := HSeparator.new()
		_box.add_child(sep)
		for r: String in lines:
			_box.add_child(_ink(tr(r), 17, Color(0.42, 0.26, 0.02) if r.begins_with("+") else Color(0.10, 0.36, 0.16)))
	_box.add_child(_ink(tr("Đã tìm %d/%d lá thư") % [Game.bottles.size(), Bottles.LETTERS.size()], 15, Color(0.45, 0.30, 0.14)))
	var all_b := SettingsPanel.button(tr("Tất cả thư [L]"), 17)
	all_b.pressed.connect(func() -> void: world.get("hud").call("open_letters"))
	var close := SettingsPanel.button(tr("Cất thư [F]"), 17)
	close.pressed.connect(func() -> void: closed.emit())
	_row_btns(_box, [all_b, close])
	visible = true
	reset_size()
	call_deferred("reset_size")


## Bộ sưu tập: theo từng bộ chuyện, lá đã nhặt bấm vào để đọc lại.
func show_list() -> void:
	mode = "list"
	_clear()
	add_theme_stylebox_override("panel", SettingsPanel.style())
	custom_minimum_size = Vector2(900, 0)
	var top := HBoxContainer.new()
	var t := UIStyle.title(tr("THƯ TRONG CHAI  ·  %d/%d") % [Game.bottles.size(), Bottles.LETTERS.size()], 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var close := SettingsPanel.button(tr("Đóng [L]"), 18)
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)
	_box.add_child(top)
	var intro := SettingsPanel.label(tr("Chai trôi giữa biển: chạy tàu qua là vớt (thấy ánh loé trên mặt nước). Chai dạt lên bãi cát: lên bờ, bấm F để nhặt. Mỗi chai +%d vàng; đủ một bộ bốn lá được thưởng thêm.") % Bottles.GOLD_EACH, 15, Color(0.86, 0.82, 0.70))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(860, 0)
	_box.add_child(intro)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(870, 500)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(sc)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	sc.add_child(rows)
	for arc: String in Bottles.ARC_ORDER:
		var a: Dictionary = Bottles.ARCS[arc]
		var n := Bottles.found_in_arc(arc)
		var done := Game.bottle_arcs.has(arc)
		rows.add_child(SettingsPanel.label("%s  ·  %d/%d" % [tr(str(a["name"])), n, Bottles.arc_letters(arc).size()], 21, GOLD))
		rows.add_child(SettingsPanel.label((tr("Đã nhận: %s") if done else tr("Đủ bộ: %s")) % tr(Bottles.reward_text(a)), 14, Color(0.55, 0.95, 0.6) if done else Color(0.95, 0.85, 0.5)))
		for l: Dictionary in Bottles.arc_letters(arc):
			var id := str(l["id"])
			var got := Game.bottles.has(id)
			var b := SettingsPanel.button("", 16)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if got:
				b.text = "✉  %s   ·   %s" % [tr(str(l["title"])), tr(str(l["sign"]))]
				b.pressed.connect(func() -> void: world.get("hud").call("open_letter", id, []))
			else:
				b.text = tr("?  Chưa tìm thấy  ·  %s%s") % [tr("trôi đâu đó ngoài khơi") if l.has("sea") else tr("dạt lên một bãi cát"), "  ·  " + tr("đã nghe tin đồn") if Game.bottle_hints.has(id) else ""]
				b.disabled = true
			rows.add_child(b)
	var all_done := Game.bottle_arcs.has("all")
	rows.add_child(SettingsPanel.label("%s: %s%s" % [tr(str(Bottles.ALL_REWARD["name"])), tr(Bottles.reward_text(Bottles.ALL_REWARD)), "  ·  " + tr("đã nhận") if all_done else ""], 16, Color(0.55, 0.95, 0.6) if all_done else Color(0.95, 0.85, 0.5)))
	# Tin đồn ở quán: khoanh vùng một chai chưa nhặt trên hải đồ.
	var bt: Node = world.get("bottles") if world != null else null
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var rb := SettingsPanel.button(tr("Hỏi chủ quán  ·  %d vàng") % Bottles.RUMOR_PRICE, 17)
	var at_port: bool = bt != null and bool(bt.call("can_rumor"))
	rb.disabled = not at_port or Game.bottles.size() >= Bottles.LETTERS.size()
	rb.pressed.connect(func() -> void:
		_rumor_msg = str(bt.call("buy_rumor"))
		show_list())
	h.add_child(rb)
	var msg := SettingsPanel.label(tr(_rumor_msg) if _rumor_msg != "" else (tr("Đang ở cảng: chủ quán có thể biết chai nào dạt ở đâu.") if at_port else tr("Cập cảng rồi mở bảng này để hỏi chủ quán tin đồn về chai thư.")), 15, CREAM)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(560, 0)
	h.add_child(msg)
	_box.add_child(h)
	_rumor_msg = ""
	visible = true
	reset_size()
	call_deferred("reset_size")
