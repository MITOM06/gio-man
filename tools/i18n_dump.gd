extends Node
## Soát chữ tiếng Việt còn sót trên màn hình khi chơi tiếng Anh. world.gd gắn node này khi đặt GM_I18N=1:
##   GM_LANG=en GM_I18N=1 GM_SCENE=i18n godot --headless --path .
## Cứ 0,5 giây duyệt cả cây node, in mỗi chữ hiển thị (Label, RichTextLabel, Button, Label3D, OptionButton,
## tooltip) còn từ tiếng Việt viết thường hoặc viết HOA toàn bộ — tên riêng (Viết Hoa Từng Chữ) được bỏ qua.
## Mỗi chữ chỉ in một lần, dạng:  I18N-VI <loại> <tên node cha>/<tên node>: <chữ>

const _LOW := "àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ"

var _seen := {}
var _t := 0.0
var count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(d: float) -> void:
	_t += d / maxf(Engine.time_scale, 0.01)
	if _t < 0.5:
		return
	_t = 0.0
	scan()


## Duyệt một lần (kịch bản gọi thêm ngay trước khi đóng bảng để không sót).
func scan() -> void:
	_walk(get_tree().root)


func _walk(n: Node) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Node3D and not (n as Node3D).is_visible_in_tree():
		return
	if n is RichTextLabel:
		_check("rich", n, (n as RichTextLabel).get_parsed_text())
	elif n is Label:
		_check("label", n, (n as Label).text)
	elif n is OptionButton:
		var ob := n as OptionButton
		for i in ob.item_count:
			_check("option", n, ob.get_item_text(i))
	elif n is Button:
		_check("button", n, (n as Button).text)
	elif n is Label3D:
		_check("label3d", n, (n as Label3D).text)
	if n is Control and (n as Control).tooltip_text != "":
		_check("tooltip", n, (n as Control).tooltip_text)
	for c in n.get_children():
		_walk(c)


func _check(kind: String, n: Node, text: String) -> void:
	if text == "" or _seen.has(text):
		return
	_seen[text] = true                     # nhớ cả chữ đã dịch, khỏi kiểm lại mỗi lượt
	if not is_vi(text):
		return
	count += 1
	var par := n.get_parent()
	print("I18N-VI %s %s/%s: %s" % [kind, par.name if par != null else "", n.name, text.replace("\n", " ⏎ ")])


## true khi chữ còn tiếng Việt cần dịch: có một từ mang dấu tiếng Việt viết thường ("cấp", "đã nhận"),
## hoặc từ có dấu viết HOA toàn bộ dài ≥ 3 chữ cái ("CẢNG"). Từ Viết Hoa Chữ Đầu coi là tên riêng.
static func is_vi(text: String) -> bool:
	var word := ""
	for i in text.length() + 1:
		var ch := text[i] if i < text.length() else " "
		if _is_letter(ch):
			word += ch
			continue
		if word != "" and _word_vi(word):
			return true
		word = ""
	return false


static func _is_letter(ch: String) -> bool:
	return ch.to_lower() != ch.to_upper() or _LOW.contains(ch.to_lower())


static func _word_vi(w: String) -> bool:
	var has_mark := false
	for ch in w:
		if _LOW.contains(ch.to_lower()):
			has_mark = true
			break
	if not has_mark:
		return false
	var first := w[0]
	if first == first.to_lower():
		return true                        # từ thường có dấu: chữ chưa dịch
	return w.length() >= 3 and w == w.to_upper()
