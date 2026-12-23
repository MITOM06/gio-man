extends Control
## Cột thông báo gọn ở mép phải, dưới bảng nhiệm vụ: câu trùng thì gộp (×n), tự mờ dần, không che giữa màn hình.

const W := 360.0
const MAX := 4
const GAP := 6.0

var limit := MAX               # HUD đặt ít hơn khi màn hình gọn
var items: Array = []          # {key, text, n, t, life, node, count}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, 0)
	size = Vector2(W, 0)


## Khoá gộp: bỏ chữ số, nên "Nhặt được 5 vàng" và "Nhặt được 40 vàng" là một dòng (hiện số mới nhất).
static func _key(text: String) -> String:
	var out := ""
	for ch in text:
		if ch < "0" or ch > "9":
			out += ch
	return out


static func accent(text: String) -> Color:
	var s := text.to_lower()
	for w: String in ["địch", "cháy", "thủng", "đắm", "chết", "truy nã", "enemy", "fire", "sink", "kill", "hostile", "hit"]:   # no-tr
		if w in s:
			return UIStyle.RED
	for w: String in ["vàng", "gold", "thưởng", "reward"]:   # no-tr
		if w in s:
			return UIStyle.BRASS
	return UIStyle.BLUE


func push(text: String) -> void:
	var now := Time.get_ticks_msec()
	var key := _key(text)
	var life := clampf(text.length() * 0.065, 3.2, 8.0)
	for it: Dictionary in items:
		if it.key == key:
			# Bắn lại liên tục mỗi khung hình thì chỉ gia hạn, không đếm.
			if now - int(it.at) > 1000:
				it.n += 1
			it.at = now
			it.t = 0.0
			it.text = text
			(it.node.get_meta("label") as Label).text = text
			_badge(it)
			items.erase(it)
			items.push_front(it)
			_layout()
			return
	var p := PanelContainer.new()
	var sb := UIStyle.card(accent(text), UIStyle.INK_SOFT)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var l := UIStyle.label(text, UIStyle.T_BODY)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = W - 70.0
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var badge := UIStyle.label("", UIStyle.T_SMALL, UIStyle.BRASS, "bold")
	badge.custom_minimum_size.x = 28.0
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(badge)
	p.set_meta("label", l)
	p.set_meta("badge", badge)
	p.custom_minimum_size.x = W
	add_child(p)
	items.push_front({"key": key, "text": text, "n": 1, "t": 0.0, "at": now, "life": life, "node": p})
	while items.size() > limit:
		_drop(items.back())
	p.modulate.a = 0.0
	p.position.x = 24.0
	var tw := p.create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_property(p, "position:x", 0.0, 0.18).set_ease(Tween.EASE_OUT)
	_layout()


func _badge(it: Dictionary) -> void:
	(it.node.get_meta("badge") as Label).text = "×%d" % it.n if it.n > 1 else ""


func _drop(it: Dictionary) -> void:
	items.erase(it)
	var n: Node = it.node
	remove_child(n)
	n.queue_free()


func dismiss(prefixes: Array) -> void:
	for it: Dictionary in items.duplicate():
		for p: String in prefixes:
			if str(it.text).begins_with(p):
				_drop(it)
				break
	_layout()


func _layout() -> void:
	var y := 0.0
	for it: Dictionary in items:
		var p: PanelContainer = it.node
		p.reset_size()
		p.position.y = y
		y += maxf(p.size.y, p.get_combined_minimum_size().y) + GAP
	size = Vector2(W, maxf(0.0, y - GAP))


func _process(delta: float) -> void:
	if items.is_empty():
		return
	var gone := false
	for it: Dictionary in items.duplicate():
		it.t += delta
		var p: PanelContainer = it.node
		if it.t > it.life:
			p.modulate.a = 1.0 - (it.t - it.life) / 0.7
		elif it.t > 0.2:
			p.modulate.a = 1.0
		if it.t > it.life + 0.7:
			_drop(it)
			gone = true
	if gone or Engine.get_process_frames() % 6 == 0:
		_layout()


## Khung đang chiếm trên màn hình (toạ độ khung gốc) của từng thẻ.
func rects() -> Array:
	var out: Array = []
	for it: Dictionary in items:
		out.append(Rect2(position + Vector2(0, (it.node as Control).position.y), (it.node as Control).size))
	return out
