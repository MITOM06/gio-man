class_name HUD
extends CanvasLayer
## Toàn bộ giao diện: thông số tàu, la bàn, bản đồ, lời nhắc, hội thoại, cửa hàng thuyền, tạm dừng.

const MinimapScript := preload("res://scripts/minimap.gd")
const FeedScript := preload("res://scripts/ui_feed.gd")
const PromptScript := preload("res://scripts/ui_prompt.gd")
const CompassScript := preload("res://scripts/ui_compass.gd")
const StatusScript := preload("res://scripts/ui_status.gd")
const GOLD := UIStyle.BRASS
const CREAM := UIStyle.BONE
## Bảng che cả màn hình: ẩn thông số, làm tối cảnh phía sau.
const FULL_MODALS := ["shop", "port", "mates", "pause", "settings", "map", "contracts", "journal", "letter", "letters", "plunder"]

var _live_sig: Array = []         # số liệu lúc bảng đang mở được vẽ lần cuối (_live_panel)
var world: Node
var modal := ""           # "", "dialogue", "shop", "pause", "map", "contracts", "journal", "letter", "letters"

var _root: Control
var _hudg: Control               # mọi thông số trên màn hình (ẩn khi mở bảng)
var _dim: ColorRect
var _purse: PanelContainer
var _gold: Label
var _gold_delta: Label
var _gold_last := 0
var _status: Control             # bảng tàu / thuyền trưởng ở góc dưới trái
var _compass: Control
var _clock: Label
var _help_chip: Control
var _target: Control             # thẻ tàu địch đang để mắt tới
var _target_info := {}
var _prompt: Control
var _feed: Control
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
var _foot_state: Label           # trạng thái đi bộ (ẩn, chữ được vẽ trong _status)
var _combat_label: PanelContainer
var _mates: MatePanel
var _spy: Control
var _spy_label: Label
var _plunder: PanelContainer
var _plunder_fleet: Button
var _plunder_btn := {}         # lựa chọn -> nút
var _cross: Control
var _hurt: ColorRect
var _flash: ColorRect            # chớp sáng khi vụ nổ ở sát bên
var _fuse: Label                 # đếm ngược ngòi thuốc nổ gài tàu
var _water: ColorRect
var _fade: ColorRect
var _tracker: PanelContainer
var _tracker_box: VBoxContainer
var _tracker_sig := ""
var _contracts: PanelContainer
var _contracts_title: Label
var _contracts_rows: VBoxContainer
var _contracts_tavern: Array[Control] = []      # nút và lời của quán rượu: bảng đổi hàng thì ẩn
var _journal: PanelContainer
var _journal_rows: VBoxContainer
var _letters: LetterPanel

var _dlg_lines: Array = []
var _dlg_i := 0
var _dlg_done := Callable()
var _modal_seen := ""
const TRACKER_SHOW := 7.0          # màn hình gọn: nhiệm vụ đổi thì hiện vài giây rồi cất (xem lại: phím J)
const PURSE_SHOW := 5.0
var _tracker_t := 0.0
var _purse_t := 0.0
var _foot_quiet := false           # đi bộ, đầy máu, không cầm vũ khí: khỏi bày bảng góc trái
var _pause_info: Label
var _map_title: Label
var _sea_on := false
var _foot_on := false
var _load := 1.0                  # mức nạp của thứ đang ngắm (0..1)


static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _style(bg := UIStyle.INK, border := UIStyle.LINE) -> StyleBoxFlat:
	return UIStyle.box(bg, border)


func _label(text: String, size := 17, color := CREAM, role := "body") -> Label:
	return UIStyle.label(text, maxi(size, UIStyle.T_SMALL), color, role)


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.frame())
	return p


func _button(text: String, primary := false) -> Button:
	return UIStyle.button(text, UIStyle.T_BODY, primary)


func _place(c: Control, preset: int, pos: Vector2, size := Vector2.ZERO, parent: Control = null) -> void:
	(parent if parent != null else _root).add_child(c)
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


const MINIMAP_SIZE := 196.0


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
	_place(frame, Control.PRESET_TOP_LEFT, Vector2(16, 16), Vector2(MINIMAP_SIZE, MINIMAP_SIZE), _hudg)
	var ring := Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func() -> void:
		var c := ring.size * 0.5
		var r := MINIMAP_SIZE * 0.5
		ring.draw_arc(c, r - 1.5, 0.0, TAU, 96, Color(0.04, 0.06, 0.08, 0.95), 7.0, true)
		ring.draw_arc(c, r - 1.0, 0.0, TAU, 96, UIStyle.BRASS, 1.5, true)
		ring.draw_arc(c, r - 6.0, 0.0, TAU, 96, UIStyle.LINE, 1.0, true)
		for k in 16:
			var u := Vector2.from_angle(TAU * k / 16.0)
			ring.draw_line(c + u * (r - 5.0), c + u * (r - (10.0 if k % 4 == 0 else 8.0)), UIStyle.LINE, 1.0)
		# Kim chỉ Bắc trên vành.
		ring.draw_circle(c + Vector2(0, -r + 4.0), 9.0, Color(0.04, 0.06, 0.08), true, -1.0, true)
		ring.draw_arc(c + Vector2(0, -r + 4.0), 9.0, 0.0, TAU, 20, UIStyle.BRASS, 1.0, true)
		ring.draw_string(UIStyle.font("bold"), c + Vector2(-5, -r + 9.5), tr("B"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.BRASS))
	_place(ring, Control.PRESET_TOP_LEFT, Vector2(16, 16), Vector2(MINIMAP_SIZE, MINIMAP_SIZE), _hudg)


func _ready() -> void:
	UIStyle.install()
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
	_hudg = Control.new()
	_hudg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hudg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hudg)
	_hudg.resized.connect(_reposition_all)

	# Góc trên trái, dưới bản đồ nhỏ: túi vàng + sao truy nã.
	_purse = PanelContainer.new()
	var psb := UIStyle.box(UIStyle.INK_SOFT, UIStyle.LINE, 1, 8.0, 6)
	psb.content_margin_left = 14.0
	psb.content_margin_right = 14.0
	_purse.add_theme_stylebox_override("panel", psb)
	_purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	_purse.add_child(pv)
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 8)
	pv.add_child(gh)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(20, 26)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.draw.connect(func() -> void: UIStyle.draw_coin(coin, Vector2(10, coin.size.y * 0.5), 9.0))
	gh.add_child(coin)
	_gold = _label("0", 24, UIStyle.BONE, "bold")
	_gold.tooltip_text = tr("Vàng")
	gh.add_child(_gold)
	_gold_delta = _label("", 17, UIStyle.GREEN, "bold")
	_gold_delta.modulate.a = 0.0
	_gold_delta.custom_minimum_size = Vector2(64, 0)
	gh.add_child(_gold_delta)
	_wanted = _label("", 16, UIStyle.RED, "bold")
	_wanted.visible = false
	pv.add_child(_wanted)
	_place(_purse, Control.PRESET_TOP_LEFT, Vector2(16, MINIMAP_SIZE + 28.0), Vector2.ZERO, _hudg)

	# Góc dưới trái: bảng tàu / thuyền trưởng.
	_status = Control.new()
	_status.set_script(StatusScript)
	_place(_status, Control.PRESET_BOTTOM_LEFT, Vector2(16, 16), Vector2.ZERO, _hudg)
	_foot_state = Label.new()
	_foot_state.visible = false
	add_child(_foot_state)
	_hunt_panel = PanelContainer.new()
	_hunt_panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.INK_SOFT, UIStyle.LINE, 1, 14.0, 6))
	_hunt_label = _label("", 17)
	_hunt_panel.add_child(_hunt_label)
	_hunt_panel.visible = false
	_place(_hunt_panel, Control.PRESET_BOTTOM_LEFT, Vector2(16, 16), Vector2.ZERO, _hudg)

	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.visible = false
	_cross.draw.connect(_draw_cross)
	_place(_cross, Control.PRESET_CENTER, Vector2.ZERO, Vector2.ZERO, _hudg)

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

	_compass = Control.new()
	_compass.set_script(CompassScript)
	_compass.set("world", world)
	_place(_compass, Control.PRESET_CENTER_TOP, Vector2(0, 10), Vector2(520, 46), _hudg)
	_clock = UIStyle.label("", UIStyle.T_SMALL, UIStyle.BONE, "medium", true)
	_place(_clock, Control.PRESET_CENTER_TOP, Vector2(0, 59), Vector2.ZERO, _hudg)
	_combat_label = PanelContainer.new()
	var csb := UIStyle.box(Color(0.36, 0.08, 0.06, 0.88), UIStyle.RED, 1, 4.0, 3)
	csb.content_margin_left = 18.0
	csb.content_margin_right = 18.0
	_combat_label.add_theme_stylebox_override("panel", csb)
	_combat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_label.add_child(_label(tr("CHIẾN ĐẤU"), 16, Color(1.0, 0.88, 0.82), "title"))
	_combat_label.visible = false
	_place(_combat_label, Control.PRESET_CENTER_TOP, Vector2(0, 84), Vector2.ZERO, _hudg)
	_target = Control.new()
	_target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target.draw.connect(_draw_target)
	_target.visible = false
	_place(_target, Control.PRESET_CENTER_TOP, Vector2(0, 114), Vector2(380, 46), _hudg)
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
	_spy_label = UIStyle.label("", 20, CREAM, "medium", true)
	_spy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spy_label.visible = false
	_place(_spy_label, Control.PRESET_CENTER_BOTTOM, Vector2(0, 14), Vector2(760, 100))
	_build_round_minimap()

	_prompt = Control.new()
	_prompt.set_script(PromptScript)
	_place(_prompt, Control.PRESET_CENTER_BOTTOM, Vector2(0, 128), Vector2.ZERO, _hudg)
	_fuse = UIStyle.label("", 28, Color(1.0, 0.62, 0.28), "bold", true)
	_fuse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fuse.visible = false
	_place(_fuse, Control.PRESET_CENTER, Vector2(0, 150))

	_build_tracker()
	_feed = Control.new()
	_feed.set_script(FeedScript)
	_place(_feed, Control.PRESET_TOP_RIGHT, Vector2(16, 16), Vector2(360, 0), _hudg)
	_help_chip = Control.new()
	_help_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_chip.draw.connect(func() -> void:
		_help_chip.draw_style_box(UIStyle.box(UIStyle.INK_SOFT, Color(UIStyle.LINE, 0.2), 1, 0.0, 6), Rect2(Vector2.ZERO, _help_chip.size))
		var w := UIStyle.draw_key(_help_chip, Vector2(8, 5), "H", 14)
		_help_chip.draw_string(UIStyle.font("medium"), Vector2(w + 16, 22), tr("Điều khiển"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.MUTED))
	var chip_w := UIStyle.font("medium").get_string_size(tr("Điều khiển"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 52.0
	_place(_help_chip, Control.PRESET_BOTTOM_RIGHT, Vector2(16, 16), Vector2(chip_w, 33), _hudg)
	_dim = ColorRect.new()
	_dim.color = Color(0.01, 0.03, 0.05, 0.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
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

	_gold_last = Game.gold
	Game.gold_changed.connect(func(_v: int) -> void: _refresh_gold())
	Game.toast.connect(toast)
	_refresh_gold()


func _reposition_all() -> void:
	for c in _root.get_children() + _hudg.get_children():
		if c.has_meta("pos"):
			_reposition(c as Control)


func _refresh_gold() -> void:
	_gold.text = fmt(Game.gold)
	var diff := Game.gold - _gold_last
	_gold_last = Game.gold
	if diff != 0:
		_purse_t = PURSE_SHOW
		_gold_delta.text = ("+" if diff > 0 else "") + fmt(diff)
		_gold_delta.add_theme_color_override("font_color", UIStyle.GREEN if diff > 0 else UIStyle.RED)
		_gold_delta.modulate.a = 1.0
		var tw := _gold_delta.create_tween()
		tw.tween_interval(1.8)
		tw.tween_property(_gold_delta, "modulate:a", 0.0, 0.6)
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
		"Chuột trái: bắn pháo mạn đang nhìn (tàu từ Sóng Bạc, nhìn về mũi: súng mũi), chỉ khi chiến đấu",
		"Q / E: pháo mạn trái / phải  ·  T: pháo cối (cần nâng cấp)",
		"Tàu từ Sóng Bạc: nhìn về đuôi + chuột trái bắn hai pháo đuôi; rời lái thì pháo thủ tự bắn kẻ đuổi theo",
		"Pháo tầng dưới thu vào khi biển yên; vào chiến đấu mới mở nắp và đẩy ra",
		"Giữ chuột phải: ngắm tay, hạ / nâng camera để chỉnh tầm",
		"F: cập bến / thả neo  ·  R: rời bánh lái",
		"F ở bãi săn: xuống xuồng săn cá (cần tàu từ Én Biển trở lên)",
		"Rời bánh lái lúc có địch: thuyền phó lái, pháo thủ vẫn bắn",
		"G: áp mạn tàu địch đã hỏng nặng  ·  lao mũi vào tàu địch: hai tàu cùng hỏng, có mũi húc thì địch đau hơn",
	],
	"foot": [
		"— Đi bộ (trên bờ, trên boong) —",
		"W A S D: chạy  ·  Shift: nước rút  ·  Space: nhảy (Shift + Space: nhảy xa)",
		"C: cúi lén (cúi trong bụi rậm thì lính gần như không thấy)",
		"F sau hai pháo đuôi (tàu từ Sóng Bạc): tự ngắm bắn về phía sau",
		"Chạy, chém, lăn né, nhảy đều tốn thể lực: cạn thì đứng thở một lúc mới chạy lại được",
		"R: rút / tra kiếm  ·  chuột trái khi kiếm còn trong vỏ: rút ra, bấm tiếp là chém",
		"Chuột trái: chém, bấm liền ra ba nhát, nhát cuối không đỡ được (sau lưng lính chưa phát hiện: hạ gục lén)",
		"Đứng cao hơn lính (mái, tháp, vách) + F: lao xuống hạ gục  ·  T: huýt sáo dụ lính",
		"Bám mép vách, lan can tàu hoặc cúi trong bụi + F: kéo lính ngã xuống, kéo vào bụi",
		"Đống rơm, xe rơm + F: chui vào nấp. Đi giữa nhóm người dân: lính khó nhận ra",
		"Cúi sau lưng người dân + F: móc túi",
		"Đồn điền: móc chìa khoá của quản kho, cắt dây chuông trước rồi hẵng vào kho",
		"Y: hô lệnh anh em trên bờ (1 đi theo, 2 đứng yên, 3 tấn công chỗ nhìn, 4 tản ra, 5 về xuồng, 6 bảo vệ)",
		"4: băng vết thương / uống thuốc (máu chỉ tự hồi tới 40%)",
		"3: đổi đồ ném (tiêu ngủ, tiêu cuồng, khói, dao)  ·  E: dùng (mua ở cảng, mục Vũ khí)",
		"Q giữ: đỡ  ·  Space khi cầm kiếm và di chuyển: lăn né",
		"Giữ chuột phải: ngắm súng, chuột trái: bắn  ·  1: đổi món cận chiến  ·  2: đổi súng",
		"Bắn xong tự nạp đạn khi đứng hoặc đi chậm; chạy, chém thì ngừng, lát sau nạp tiếp",
		"Đang mở rương, nhặt đồ... mà bước đi hoặc bị đánh thì bỏ dở, chưa được gì",
		"F: nói chuyện, mở rương, cầm lái, xuống khoang, leo dây / thang",
		"F cạnh pháo mạn tàu mình: nạp đạn phụ, chuột ngắm (lên / xuống: xa / gần), chuột trái bắn, F rời",
		"F trên boong khi tàu chạy chậm gần bãi biển / bãi săn: đổ bộ, xuống xuồng săn (không cần cầm lái)",
		"F cạnh xác thú: lột da, xẻ thịt  ·  X: ăn thịt hồi máu (ở bếp tàu: nấu cho anh em)",
		"— Leo trèo —",
		"Giữ Shift + W lao vào tường / vách đá: leo  ·  Space + W: bật lên",
		"Đang leo: Space nhảy ra, C buông tay  ·  hết tường thì tự đu qua mép",
		"Ra sát lan can, hướng ra ngoài + Space: nhảy qua lan can",
		"G trên tàu địch: gài thuốc nổ (ngòi 10 giây, chạy khỏi tàu!)  ·  F trong kho thuốc súng: nổ tung cả tàu",
		"Chạy / bơi vào mạn tàu: bám trèo lên",
		"— Quán rượu ở cảng —",
		"Tới quầy: F nói chuyện với chủ quán, G gọi rượu (hồi chút máu, uống nhiều thì chao đảo chừng hai phút)",
		"Đứng sát bàn đang nói chuyện vài giây: nghe lỏm tin giá hàng, thời tiết, chai trôi, tàu hàng",
		"Xúc xắc: hô xem cả hai cốc có ít nhất mấy con của một mặt; người sau hô cao hơn hoặc lật. Đủ số thì người hô thắng. Giữ Space: xem cốc mình",
		"Tay không, chuột trái: đấm (giữ Q đỡ, đỡ đúng lúc đòn tới thì hắn loạng choạng)  ·  1: rút kiếm, thành chuyện truy nã",
	],
	"swim": [
		"— Dưới nước —",
		"W A S D: bơi (khi đã lặn, W bơi theo hướng nhìn)  ·  Shift: bơi nhanh",
		"Giữ C: lặn  ·  giữ Space: ngoi lên  ·  đang bơi thì không chém, không bắn được",
		"F: mở rương dưới đáy  ·  bơi vào mạn tàu: bám trèo lên",
	],
	"hunt": [
		"— Xuồng săn —",
		"Rê chuột: nhìn quanh, ngắm vào giữa màn hình  ·  giữ chuột phải: nhìn gần",
		"Giữ chuột trái: gồng lao, thả: phóng (thả sớm vẫn bay tới, đâm nông hơn)",
		"W A S D: chèo, không bấm thì anh em tự giữ cự ly  ·  F: về tàu",
		"Cá quay mặt lại quẫy nước là sắp đánh: chèo tránh, hoặc phóng trúng hai cú mạnh để nó bỏ cuộc",
		"Xuồng vỡ thì bơi về thang mạn tàu, giữ Shift kẻo cá đuổi kịp",
	],
}
const HELP_COMMON := ["— Chung —", "M: hải đồ (bấm cảng đã ghé để đi nhanh)  ·  J: nhiệm vụ  ·  L: thư trong chai", "H: ẩn / hiện bảng này  ·  Esc: tạm dừng, cài đặt"]

var _help_box: VBoxContainer
var _help_mode := ""


func _build_help() -> void:
	_help = _panel()
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_box = VBoxContainer.new()
	_help_box.add_theme_constant_override("separation", 10)
	_help.add_child(_help_box)
	set_help_mode("sail")
	_help.visible = false
	_place(_help, Control.PRESET_CENTER, Vector2.ZERO)


## Mỗi mục "phím: việc" thành một dòng: phím bên trái, việc bên phải; chia hai cột.
func set_help_mode(m: String) -> void:
	if m == _help_mode or not HELP_ROWS.has(m):
		return
	_help_mode = m
	for c in _help_box.get_children():
		_help_box.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	var t := UIStyle.title(tr("ĐIỀU KHIỂN"), 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(_label(tr("H hoặc Esc để đóng"), 15, UIStyle.MUTED))
	_help_box.add_child(head)
	_help_box.add_child(UIStyle.rule())
	var items: Array = []
	for r: String in (HELP_ROWS[m] as Array) + HELP_COMMON:
		if r.begins_with("—"):
			items.append(["", tr(r).replace("—", "").strip_edges()])
			continue
		for seg: String in tr(r).split("  ·  ", false):
			var i := seg.find(": ")
			items.append([seg.substr(0, i), seg.substr(i + 2)] if i > 0 and i < 34 else [" ", seg])
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	_help_box.add_child(cols)
	var half := int(ceil(items.size() / 2.0))
	var col: VBoxContainer
	for n in items.size():
		if n % half == 0:
			col = VBoxContainer.new()
			col.add_theme_constant_override("separation", 5)
			cols.add_child(col)
		var it: Array = items[n]
		if str(it[0]) == "":
			col.add_child(_label(str(it[1]).to_upper(), 15, UIStyle.BRASS, "bold"))
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var k := _label(str(it[0]).strip_edges(), 15, UIStyle.BRASS, "medium")
		k.custom_minimum_size = Vector2(190, 0)
		k.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(k)
		var v := _label(str(it[1]), 15)
		v.custom_minimum_size = Vector2(350, 0)
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(v)
		col.add_child(h)
	_help.reset_size()


func _build_dialogue() -> void:
	_dlg = PanelContainer.new()
	var sb := UIStyle.frame()
	sb.border_width_top = 2
	sb.border_color = Color(UIStyle.BRASS, 0.7)
	_dlg.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_dlg.add_child(v)
	_dlg_name = UIStyle.title("", 22)
	v.add_child(_dlg_name)
	_dlg_text = _label("", 21)
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.custom_minimum_size = Vector2(800, 64)
	v.add_child(_dlg_text)
	var hint := _label(tr("[F] hoặc [Space] để tiếp tục"), 15, UIStyle.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	_dlg.visible = false
	_place(_dlg, Control.PRESET_CENTER_BOTTOM, Vector2(0, 32), Vector2(860, 150))


func _build_shop() -> void:
	_shop = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_shop.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_shop_title = UIStyle.title(tr("XƯỞNG ĐÓNG TÀU"), 28)
	_shop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_shop_title)
	_shop_gold = _label(tr("Vàng: %s") % "0", 21, UIStyle.BRASS, "bold")
	top.add_child(_shop_gold)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(20, 0)
	top.add_child(gap)
	var close := _button(tr("Đóng [Esc]"))
	close.pressed.connect(close_modal)
	top.add_child(close)
	v.add_child(UIStyle.rule())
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
	# AB1: mua đạn cho tàu, mở thẳng tab Đạn pháo của bảng cảng.
	var ammo_btn := _button(tr("Đạn pháo"))
	ammo_btn.pressed.connect(func() -> void:
		_shop.visible = false
		var isl: Variant = world.get("_land_island")
		var idx: int = (world.get("islands") as Array).find(isl)
		_port.open(maxi(idx, 0), str((isl as Island).def.get("port", tr("Cảng"))) if isl != null else tr("Cảng"), "ammo")
		modal = "port")
	row.add_child(ammo_btn)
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
		# AQ2: nước nào truy nã, và tiền thưởng trên đầu (từ 2 sao).
		var head := Bounty.price(v)
		_wanted.text = tr("Truy nã ở %s: %s") % [Nations.name_of(Bounty.hunter_nation()), "★".repeat(n) + "☆".repeat(4 - n)]
		if head > 0:
			_wanted.text += "\n" + tr("Tiền thưởng lấy đầu bạn: %s") % HUD.fmt(head)


func _build_pause() -> void:
	_pause = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_pause.add_child(v)
	var t := UIStyle.title(tr("TẠM DỪNG"), 32)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(UIStyle.rule())
	var b1 := _button(tr("Tiếp tục"), true)
	b1.pressed.connect(close_modal)
	v.add_child(b1)
	_pause_info = _label("", 16, UIStyle.MUTED)
	_pause_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pause_info)
	var bj := _button(tr("Nhiệm vụ [J]"))
	bj.pressed.connect(func() -> void:
		close_modal()
		var q: Node = world.get("quests")
		if q != null:
			open_journal((q.get("data") as Dictionary)["active"], Callable(q, "abandon")))
	v.add_child(bj)
	var bh := _button(tr("Điều khiển [H]"))
	bh.pressed.connect(func() -> void:
		close_modal()
		set_help(true))
	v.add_child(bh)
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
	v.add_child(UIStyle.rule())
	var b5 := _button(tr("Lưu và về màn hình chính"))
	b5.pressed.connect(func() -> void: world.call("quit_to_menu"))
	v.add_child(b5)
	var b2 := _button(tr("Lưu và thoát game"))
	b2.pressed.connect(func() -> void: world.call("quit_game"))
	v.add_child(b2)
	_pause.visible = false
	_place(_pause, Control.PRESET_CENTER, Vector2.ZERO, Vector2(420, 0))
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
	v.add_theme_constant_override("separation", 10)
	_map.add_child(v)
	var top := HBoxContainer.new()
	var t := UIStyle.title(tr("HẢI ĐỒ"), 28)
	_map_title = t
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var close := _button(tr("Đóng [Esc]"))
	close.pressed.connect(close_modal)
	top.add_child(close)
	v.add_child(top)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	var m := Control.new()
	m.set_script(MinimapScript)
	m.set("world", world)
	m.set("big", true)
	m.custom_minimum_size = Vector2(1040, 720)     # AF5: hải đồ rộng thêm 4 km về phía đông, giữ nguyên tỉ lệ
	h.add_child(m)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	side.custom_minimum_size = Vector2(300, 0)
	h.add_child(side)
	side.add_child(_label(tr("Chú giải"), 19, UIStyle.BRASS, "title"))
	for row: Array in [["dot", Color(1.0, 0.85, 0.2), "Cảng"], ["dot", Color(0.95, 0.2, 0.15), "Hải tặc"], ["dot", Color.WHITE, "Hải quân"],
			["dot", Color(0.35, 0.65, 1.0), "Tàu buôn"], ["box", Color(0.45, 0.47, 0.45), "Đảo chưa đặt chân tới"]]:
		side.add_child(_map_legend_row(str(row[0]), row[1], tr(str(row[2]))))
	side.add_child(UIStyle.rule())
	side.add_child(_label(tr("Bấm để ẩn / hiện"), 19, UIStyle.BRASS, "title"))
	# [khoá lớp, ký hiệu, màu, tên]
	for row2: Array in [["ten", "dot", Color(1, 0.96, 0.85), "Tên đảo, làng"], ["duong", "box", Color(0.50, 0.36, 0.22), "Đường bộ, làng mạc"],
			["lanh_hai", "ring", Color(0.45, 0.6, 1.0), "Lãnh hải các nước"], ["tau", "dot", Color(0.95, 0.2, 0.15), "Tàu trên biển"],
			["phao", "box", Color(0.95, 0.3, 0.2), "Pháo đài"], ["bai_san", "ring", Color(1.0, 0.6, 0.2), "Bãi săn"],
			["kho_bau", "cross", Color(0.45, 0.9, 1.0), "Kho báu, xác tàu, thư"], ["chien_ham", "dot", Color(0.86, 0.22, 0.18), "Chiến hạm huyền thoại"],
			["nhiem_vu", "diamond", Color(1.0, 0.78, 0.15), "Mục tiêu nhiệm vụ"]]:
		var key := str(row2[0])
		var line := _map_legend_row(str(row2[1]), row2[2], "")
		var cb := CheckBox.new()
		cb.text = tr(str(row2[3]))
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", 16)
		cb.button_pressed = not Settings.map_off.has(key)
		cb.toggled.connect(func(on: bool) -> void:
			Settings.map_off.erase(key)
			if not on:
				Settings.map_off.append(key)
			Settings.save_settings()
			m.queue_redraw())
		line.add_child(cb)
		side.add_child(line)
	side.add_child(UIStyle.rule())
	for tip: String in ["Chuột trái vào cảng đã ghé: đi nhanh (khi đang cầm lái)", "Chuột phải vào chỗ bất kỳ: đặt điểm đến cho người lái (bấm lại vào dấu để huỷ)"]:
		var l := _label(tr(tip), 15, UIStyle.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		side.add_child(l)
	_map.visible = false
	_place(_map, Control.PRESET_CENTER, Vector2.ZERO)


## Một dòng chú giải: ký hiệu vẽ tay + chữ (chữ rỗng thì người gọi tự thêm ô chọn).
func _map_legend_row(kind: String, col: Color, text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(18, 20)
	ic.draw.connect(func() -> void:
		var c := ic.size * 0.5
		match kind:
			"dot": ic.draw_circle(c, 5.0, col, true, -1.0, true)
			"box": ic.draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), col)
			"ring": ic.draw_arc(c, 6.5, 0.0, TAU, 24, col, 2.0, true)
			"cross":
				ic.draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), col, 2.0)
				ic.draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), col, 2.0)
			"diamond": ic.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 0), c + Vector2(0, 7), c + Vector2(-5, 0)]), col)
	)
	line.add_child(ic)
	if text != "":
		line.add_child(_label(text, 16))
	return line


# ---------- API cho World ----------

# ---------- Nhiệm vụ, đồng hồ ----------

func _build_tracker() -> void:
	_tracker = PanelContainer.new()
	var sb := UIStyle.box(UIStyle.INK_SOFT, UIStyle.LINE, 1, 12.0, 6)
	_tracker.add_theme_stylebox_override("panel", sb)
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker_box = VBoxContainer.new()
	_tracker_box.add_theme_constant_override("separation", 2)
	_tracker.add_child(_tracker_box)
	_tracker.visible = false
	_place(_tracker, Control.PRESET_TOP_RIGHT, Vector2(16, 16), Vector2(280, 0), _hudg)


func _build_contracts() -> void:
	_contracts = _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_contracts.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_contracts_title = UIStyle.title(tr("HỢP ĐỒNG"), 28)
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
	var note := _label(tr("Chủ quán rỉ tai vài mối làm ăn. Nhận tối đa 3 hợp đồng cùng lúc; xem / huỷ ở nhật ký (phím J)."), 15, Color(0.86, 0.82, 0.70))
	v.add_child(note)
	_contracts_tavern = [hire, mate_btn, note]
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
	var t := UIStyle.title(tr("NHẬT KÝ NHIỆM VỤ"), 28)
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
	_tracker_t = TRACKER_SHOW
	for c in _tracker_box.get_children():
		_tracker_box.remove_child(c)
		c.queue_free()
	_tracker.visible = not lines.is_empty()
	_tracker.set_deferred("size", Vector2(280, 0))   # co lại khi ít dòng hơn
	if lines.is_empty():
		return
	_tracker_box.add_child(_label(tr("NHIỆM VỤ  ·  J"), 15, UIStyle.MUTED, "title"))
	for l: Dictionary in lines:
		var title := _label(("★ " if bool(l["story"]) else "") + tr(str(l["title"])), 17, GOLD if bool(l["story"]) else CREAM, "bold")
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size = Vector2(254, 0)
		_tracker_box.add_child(title)
		var obj := _label(_tracker_obj_text(l), 15, Color(0.80, 0.82, 0.80))
		_tracker_obj.append(obj)
		obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		obj.custom_minimum_size = Vector2(254, 0)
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
	for c in _contracts_tavern:
		c.visible = true
	for c in _contracts_rows.get_children():
		_contracts_rows.remove_child(c)
		c.queue_free()
	for q: Dictionary in board:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UIStyle.card())
		var h := HBoxContainer.new()
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_label(_q_title(q), 21, UIStyle.BONE, "bold"))
		var d := _label(_q_desc(q), 15)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(600, 0)
		v.add_child(d)
		v.add_child(_label(tr("Thưởng: %s vàng") % fmt(int(q.get("reward", 0))), 16, UIStyle.BRASS, "bold"))
		var b := _button(tr("Nhận"), true)
		b.custom_minimum_size = Vector2(150, 0)
		var qq := q
		b.pressed.connect(func() -> void: on_accept.call(qq))
		h.add_child(b)
		_contracts_rows.add_child(row)
	_contracts.visible = true
	modal = "contracts"


## Bảng đổi hàng (AH16, trại phương bắc), dùng chung khung với bảng hợp đồng. rows: [{title, desc, ok, act}].
func open_offers(title: String, rows: Array, label: String) -> void:
	_contracts_title.text = tr(title)
	for c in _contracts_tavern:
		c.visible = false
	for c in _contracts_rows.get_children():
		_contracts_rows.remove_child(c)
		c.queue_free()
	for q: Dictionary in rows:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UIStyle.card())
		var h := HBoxContainer.new()
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_label(str(q["title"]), 21, UIStyle.BONE, "bold"))
		var d := _label(str(q["desc"]), 15)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(600, 0)
		v.add_child(d)
		var b := _button(label, true)
		b.custom_minimum_size = Vector2(150, 0)
		b.disabled = not bool(q["ok"])
		b.pressed.connect(q["act"] as Callable)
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
		var side := bool(q.get("side", false))      # nhiệm vụ khám phá (Đền Thuyền Đá): không tính vào hợp đồng, không huỷ
		row.add_theme_stylebox_override("panel", UIStyle.card(UIStyle.BRASS if story else Color(0, 0, 0, 0)))
		var h := HBoxContainer.new()
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_label((tr("★ Cốt truyện · %s") if story else (tr("Khám phá · %s") if side else tr("Hợp đồng · %s"))) % _q_title(q), 20, UIStyle.BRASS if story else UIStyle.BONE, "bold"))
		var d := _label(_q_desc(q), 15)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(560, 0)
		v.add_child(d)
		v.add_child(_label(tr("Thưởng: %s vàng") % fmt(int(q.get("reward", 0))), 16, UIStyle.BRASS, "bold"))
		if not story and not side:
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


func toast(text: String) -> void:
	_feed.call("push", tr(text))   # người gọi đã tr rồi thì tr lần nữa trả nguyên văn


## Gỡ ngay thông báo đã hết ý nghĩa (vd "nhảy xuống đây" khi đã ở dưới nước).
func dismiss_toast(prefix: String) -> void:
	_feed.call("dismiss", [prefix, tr(prefix)])


func set_prompt(text: String) -> void:
	_prompt.set("text", tr(text))


func toggle_help() -> void:
	_help.visible = not _help.visible


func set_help(on: bool) -> void:
	_help.visible = on


func help_open() -> bool:
	return _help.visible


func fade(to_alpha: float, time: float) -> void:
	var tw := _fade.create_tween()
	tw.tween_property(_fade, "color:a", to_alpha, time)


func update_sea(ship: Ship, at_sea: bool) -> void:
	_combat_label.visible = bool(world.get("in_combat"))
	_sea_on = at_sea
	_compass.visible = true
	var f := Vector3.FORWARD
	var cam := get_viewport().get_camera_3d()
	if at_sea and is_instance_valid(ship):
		f = ship.forward()
	elif cam != null:
		f = -cam.global_transform.basis.z
	var deg := fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)
	_compass.set("heading", deg)
	if not at_sea or not is_instance_valid(ship):
		return
	var sail_names := ["hạ", "nửa buồm", "căng hết"]
	var state := tr(["Buồm hạ", "Nửa buồm", "Buồm căng hết"][ship.sail_level] as String)
	var scol := UIStyle.BONE
	if ship.crew_managed and ship.sail_target != ship.sail_level:
		state += " → %s (%s)" % [tr(sail_names[ship.sail_target] as String), tr("đang kéo") if ship.sail_hands() > 0 else tr("không ai kéo buồm")]
		scol = UIStyle.BRASS
	elif ship.anchored:
		state += "  " + tr("(đang neo)")
	var guns: Array = []
	for side in 2:
		var g := ship.guns_ready(side)
		guns.append(["Q" if side == 0 else "E", tr("Trái") if side == 0 else tr("Phải"), "%d/%d" % [g.x, g.y], float(g.x) / maxi(g.y, 1)])
	if bool(ShipLayout.amenities(ship.prof).bow_guns):
		guns.append(["LMB", tr("Súng mũi"), "✓" if ship.chase_reload <= 0.0 else "%.0fs" % ship.chase_reload, 1.0 if ship.chase_reload <= 0.0 else clampf(1.0 - ship.chase_reload / 8.0, 0.0, 0.95)])
	if not (ship.built.get("stern_muzzles", []) as Array).is_empty():
		guns.append(["LMB", tr("Súng đuôi"), "✓" if ship.stern_reload <= 0.0 else "%.0fs" % ship.stern_reload, 1.0 if ship.stern_reload <= 0.0 else clampf(1.0 - ship.stern_reload / Ship.STERN_TIME, 0.0, 0.95)])
	if Economy.level("ship", "coi") >= 1:
		guns.append(["T", tr("Pháo cối"), "✓" if ship.mortar_reload <= 0.0 else "%.0fs" % ship.mortar_reload, 1.0 if ship.mortar_reload <= 0.0 else clampf(1.0 - ship.mortar_reload / 12.0, 0.0, 0.95)])
	var lines: Array = []
	var manual := bool(world.get("combat_manual"))
	var fight := bool(world.get("in_combat"))
	var all := Settings.hud_full
	if all:
		lines.append(["[V] " + (tr("nghỉ chiến đấu") if manual else (tr("đang chiến đấu") if fight else tr("vào chiến đấu mới bắn được pháo"))), UIStyle.RED if fight else UIStyle.MUTED])
	if ship.crew_managed:
		# Số đạn chỉ hiện lúc cần: đang chiến đấu hoặc đang giữ chuột phải ngắm bắn (AB1).
		if all or fight or world.get("_aim_point") != null:
			lines.append(_ammo_line(ship, true))
		if ship.slow_t > 0.0:
			lines.append([tr("Đang vướng đạn xích"), UIStyle.RED])
		if all and Game.mate != "" and Mates.owned(Game.mate):
			lines.append([tr("Phó: %s  ·  cấp %d  ·  %s  [P]") % [tr(str(Mates.info(Game.mate).name)), Mates.level(Game.mate), "★".repeat(Mates.star(Game.mate))], UIStyle.MUTED])
		if all or Game.morale < 25.0:
			lines.append([tr("Thuỷ thủ: %d / %d  ·  Nhuệ khí: %d (%s)") % [Game.crew.size(), ship.crew_max, int(round(Game.morale)), tr(Crew.morale_word(Game.morale))], UIStyle.RED if Game.morale < 25.0 else UIStyle.MUTED])
		var fires := ship.hazards.filter(func(h: Dictionary) -> bool: return h.type == "fire").size()
		if not ship.hazards.is_empty():
			lines.append([tr("Đang cháy: %d  ·  Lỗ thủng: %d") % [fires, ship.hazards.size() - fires], UIStyle.RED])
		# Dòng đầu (pháo dùng được) đã có trong các ô pháo phía trên.
		var extra := ShipDamage.status_text(ship).split("\n", false)
		extra.remove_at(0)
		if not extra.is_empty():
			lines.append(["\n".join(extra), UIStyle.MUTED])
	if not all:
		# Gọn: ô pháo chỉ khi đánh nhau; dòng trạng thái buồm chỉ khi có chuyện khác thường.
		if not fight:
			guns = []
		if not (ship.anchored or (ship.crew_managed and ship.sail_target != ship.sail_level)):
			state = ""
	_status.call("put", "sea", {
		"name": tr(str(ship.spec["name"])), "hp_text": "%d / %d" % [int(round(ship.hp)), int(round(ship.max_hp))],
		"hp": snappedf(ship.hp / ship.max_hp, 0.002), "sail_label": tr("Buồm"), "sail": ship.sail_level,
		"target": ship.sail_target if ship.crew_managed else ship.sail_level, "speed": "%.1f" % (absf(ship.speed) * 0.6), "unit": tr("hải lý"),
		"sail_state": state, "sail_col": scol, "guns": guns, "lines": lines})


## Dòng số đạn của tàu mình (AB1). helm = đang cầm lái: thêm thùng thả đuôi và đạn cối; đứng pháo thì chỉ loại đang nạp.
func _ammo_line(ship: Ship, helm: bool, kind := "") -> Array:
	var k: String = ship.ammo if kind == "" else kind
	var n := Ammo.count(k)
	var text := "%s: %d" % [tr(str(Ammo.INFO[k].name)), n]
	if kind == "":
		text += " [X]"
	if helm:
		text += "  ·  " + tr("Thùng thuốc nổ [B]: %d / %d") % [int(world.get("barrels")), Ammo.count("barrel")]
		if Economy.level("ship", "coi") >= 1:
			text += "  ·  " + tr("Đạn cối [T]: %d") % Ammo.count("bomb")
	return [text, UIStyle.RED if n <= 0 else (UIStyle.BRASS if n < ship.gun_side.size() * 2 else UIStyle.BONE)]


func update_foot(ch: PlayerCharacter, on_foot: bool) -> void:
	_foot_on = on_foot
	var sw := int(world.get("swivel_at"))
	var gun: Vector2i = world.get("gun_at")
	var stern: bool = world.get("stern_at") == true
	_cross.visible = on_foot and (ch.aiming or sw >= 0 or gun.x >= 0 or stern)
	if _cross.visible:
		var k := clampf(1.0 - ch.reload_t / maxf(ch.reload_full, 0.01), 0.0, 1.0)
		if stern:
			k = clampf(1.0 - (world.get("player_ship") as Ship).stern_reload / Ship.STERN_TIME, 0.0, 1.0)
		elif sw >= 0:
			k = clampf(1.0 - (world.get("swivels")[sw] as Swivel).reload_t / Swivel.RELOAD, 0.0, 1.0)
		elif gun.x >= 0:
			var ps: Ship = world.get("player_ship")
			k = 1.0 if ps.gun_loaded[gun.x][gun.y] else (clampf(float(ps.gun_prog[gun.y]), 0.0, 0.98) if int(ps.gun_side[gun.y]) == gun.x else 0.0)
		if k != _load:
			_load = k
			_cross.queue_redraw()
	if _hurt.color.a > 0.0:
		_hurt.color.a = maxf(0.0, _hurt.color.a - get_process_delta_time() * 0.9)
	if not on_foot:
		return
	var swimming := ch.level == "swim"
	var st := ""
	if swimming:
		st = (tr("Đang lặn  ·  Space ngoi lên") if ch.breath > 0.25 else tr("SẮP HẾT HƠI — ngoi lên!")) if ch.underwater else tr("Đang bơi  ·  giữ C để lặn")
	elif world.get("lurk") != null and (world.get("lurk") as Lurk).state_line() != "":
		st = (world.get("lurk") as Lurk).state_line()
	elif world.get("estate") != null and (world.get("estate") as Plantation).state_line() != "":
		st = (world.get("estate") as Plantation).state_line()
	elif ch.crouching:
		st = tr("Ẩn trong bụi rậm") if ch.in_bush else tr("Đang cúi lén")
	elif ch.blocking:
		st = tr("Đang đỡ đòn")
	var wl: Node = world.get("wildlife")
	var poisoned := wl != null and float(wl.get("poison_t")) > 0.0
	if poisoned:
		st = (tr("Trúng nọc rắn  ·  %s") % st) if st != "" else tr("Trúng nọc rắn — máu tụt dần")
	_foot_state.text = st
	var all := Settings.hud_full
	var weapons := all or ch.armed or ch.aiming or ch.reload_t > 0.0
	_foot_quiet = not weapons and st == "" and not swimming and ch.hp >= ch.max_hp and ch.stamina >= 0.999 and gun.x < 0 and not stern
	var lines: Array = []
	# Đang đứng pháo mạn / pháo đuôi: số đạn của loại đang bắn (pháo đuôi chỉ dùng đạn tròn).
	var own: Variant = world.get("player_ship")
	if (gun.x >= 0 or stern) and is_instance_valid(own):
		lines.append(_ammo_line(own as Ship, false, "round" if stern else ""))
	if ch.hp < ch.max_hp - 0.5 and not swimming:
		lines.append([tr("[4] Băng %d  ·  Thuốc %d") % [Gadgets.count("bang"), Gadgets.count("thuoc")], UIStyle.RED if ch.hp < ch.max_hp * 0.4 else UIStyle.MUTED])
	if weapons and Game.charges > 0:
		lines.append([tr("Thuốc nổ gài tàu [G]: %d") % Game.charges, UIStyle.MUTED])
	var usable := Gadgets.usable()
	if (weapons or ch.crouching) and not usable.is_empty():
		var tool: String = Game.kit_tool if usable.has(Game.kit_tool) else str(usable[0])
		lines.append([tr("[E] %s × %d  ·  [3] đổi") % [tr(str(Gadgets.ITEMS[tool].name)), Gadgets.count(tool)], UIStyle.MUTED])
	if st != "":
		lines.append([st, UIStyle.RED if poisoned or (swimming and ch.breath <= 0.25) else UIStyle.BRASS])
	_status.call("put", "foot", {
		"title": tr("Thuyền trưởng") if all else "", "weapons": weapons, "stamina": snappedf(ch.stamina, 0.02), "winded": ch.winded, "hp_text": "%d / %d" % [int(round(ch.hp)), int(round(ch.max_hp))], "hp": snappedf(ch.hp / ch.max_hp, 0.002),
		"melee": tr(str(Weapons.MELEE[Game.melee].name)), "gun": tr(str(Weapons.GUNS[Game.gun].name)),
		"reload": snappedf(clampf(1.0 - ch.reload_t / maxf(ch.reload_full, 0.01), 0.0, 1.0), 0.02),
		"ready_text": tr("sẵn sàng"), "load_text": tr("đang nạp"), "lines": lines,
		"breath": snappedf(ch.breath, 0.01) if swimming else -1.0, "breath_label": tr("Hơi thở")})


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
		var t := UIStyle.title(tr("CHIẾN LỢI PHẨM — chọn một"), 28)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		v.add_child(UIStyle.rule())
		for opt: Array in [["repair", tr("Vá thân tàu mình"), ""],
				["loot", tr("Vét thêm hàng và vàng"), ""],
				["quiet", tr("Tha tàu cho về báo tin"), ""],
				["fleet", tr("Gửi tàu về hạm đội"), ""]]:
			var kind: String = opt[0]
			var b := _choice_card(kind, str(opt[1]), str(opt[2]))
			b.pressed.connect(func() -> void: world.call("plunder_choose", kind))
			v.add_child(b)
			_plunder_btn[kind] = b
			if kind == "fleet":
				_plunder_fleet = b
		_place(_plunder, Control.PRESET_CENTER, Vector2.ZERO)
	# AQ2: số thật của trận này (scripts/spoils.gd). Chỉ tàu hoàng gia của một nước mới có người để nhờ báo tin.
	var info: Dictionary = world.get("_plunder")
	(_plunder_btn["quiet"] as Button).visible = Spoils.royal(info)
	if not info.is_empty():
		var mine: Ship = world.get("player_ship")
		Spoils.offer(info, mine)
		for kind: String in ["repair", "loot", "quiet"]:
			if (_plunder_btn[kind] as Button).visible:
				((_plunder_btn[kind] as Button).get_meta("sub") as Label).text = Spoils.text(kind, info, mine)
	if _plunder_fleet != null:
		_plunder_fleet.disabled = not Fleet.has_room()
		(_plunder_fleet.get_meta("sub") as Label).text = (tr("Thêm một tàu vào hạm đội (đang có %d/%d).") if Fleet.has_room() else tr("Hạm đội đã đầy (%d/%d).")) % [Game.fleet.size(), Fleet.cap()]
	close_modal()
	_plunder.visible = true
	modal = "plunder"
	_apply_modal()
	_dim.color.a = 0.4


## Nút lựa chọn lớn: hình vẽ + tên + hệ quả.
func _choice_card(icon: String, title: String, sub: String) -> Button:
	var b := UIStyle.button("", UIStyle.T_BODY)
	b.custom_minimum_size = Vector2(560, 76)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 16.0
	h.offset_right = -16.0
	b.add_child(h)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(44, 44)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.draw.connect(func() -> void: _draw_choice_icon(ic, icon))
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t := _label(title, 21, UIStyle.BONE, "bold")
	var s := _label(sub, 16, UIStyle.MUTED)
	v.add_child(t)
	v.add_child(s)
	b.set_meta("sub", s)
	b.set_meta("body", h)
	b.draw.connect(func() -> void: h.modulate.a = 0.4 if b.disabled else 1.0)
	return b


func _draw_choice_icon(c: Control, kind: String) -> void:
	var m := c.size * 0.5
	var col := UIStyle.BRASS
	c.draw_arc(m, 21.0, 0.0, TAU, 40, UIStyle.LINE, 1.0, true)
	match kind:
		"repair":   # búa
			c.draw_line(m + Vector2(-9, 11), m + Vector2(5, -3), col, 4.0, true)
			c.draw_line(m + Vector2(-2, -11), m + Vector2(12, 3), col, 8.0, true)
		"loot":     # chồng xu
			for p: Vector2 in [Vector2(-6, 6), Vector2(7, 6), Vector2(0, -5)]:
				UIStyle.draw_coin(c, m + p, 7.5)
		"quiet":    # con tàu căng buồm rời đi
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-14, 6), m + Vector2(14, 6), m + Vector2(9, 13), m + Vector2(-9, 13)]), col)
			c.draw_line(m + Vector2(0, 6), m + Vector2(0, -14), col, 2.0, true)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(2, -13), m + Vector2(12, 3), m + Vector2(2, 3)]), col)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-2, -9), m + Vector2(-10, 3), m + Vector2(-2, 3)]), col)
		_:          # cờ hạm đội
			c.draw_line(m + Vector2(-9, 13), m + Vector2(-9, -13), col, 2.5, true)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-8, -12), m + Vector2(13, -7), m + Vector2(-8, 0)]), col)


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
	for s: Dictionary in Game.shop_ships():
		var row := PanelContainer.new()
		var is_cur: bool = s["id"] == Game.current
		row.add_theme_stylebox_override("panel", UIStyle.card(UIStyle.BRASS if is_cur else Color(0, 0, 0, 0)))
		var h := HBoxContainer.new()
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_label("%s   ·   %s" % [tr(str(s["name"])), tr(str(s["cls"]))], 21, GOLD if is_cur else UIStyle.BONE, "bold"))
		v.add_child(_label(tr(str(s["desc"])), 16))
		v.add_child(_label(tr("Chở được xuồng săn cá lớn") if Game.carries_boat(s) else tr("Quá nhỏ để chở xuồng săn cá lớn"), 15, UIStyle.MUTED))
		v.add_child(_label(tr("Thân tàu: %d   ·   Pháo: %d khẩu   ·   Tốc độ: %.0f hải lý   ·   Bẻ lái: %d°/giây") % [
			int(s["hp"]), int(s["guns"]) * 2, float(s["speed"]) * 0.6, int(s["turn"])], 15, UIStyle.MUTED))
		if not is_cur and not Game.owned.has(str(s["id"])) and Game.gold < int(s["price"]):
			v.add_child(_label(tr("Còn thiếu %s vàng") % fmt(int(s["price"]) - Game.gold), 15, UIStyle.RED, "medium"))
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
	_pause_info.text = Game.date_text() + "  ·  " + tr("Vàng: %s") % fmt(Game.gold) + ("  ·  " + _clock.text if _clock.text != "" else "")
	var ps: Ship = world.get("player_ship")
	if is_instance_valid(ps):
		for note: String in [Infirmary.report(ps), ShipDamage.gun_note(ps)]:
			if note != "":
				_pause_info.text += "\n" + note
	_pause.visible = true
	modal = "pause"


func toggle_map() -> void:
	if modal == "map":
		close_modal()
	elif modal == "":
		_map_title.text = tr("HẢI ĐỒ") + "  ·  " + Game.date_text()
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
	_apply_modal()
	_dim.color.a = 0.0


## Bảng đang mở mà số liệu đổi (sang ngày mới, mất người, được vàng, vào trận): vẽ lại ngay, giữ nguyên chỗ đang cuộn.
func _live_panel() -> void:
	if modal == "map":
		_map_title.text = tr("HẢI ĐỒ") + "  ·  " + Game.date_text()
		return
	var p: Control = {"port": _port, "mates": _mates}.get(modal)
	if p == null:
		_live_sig = []
		return
	var now := [modal, Game.day_count, Game.gold, Game.crew.size(), Game.prisoners.size(), Economy.cargo(), bool(world.get("in_combat"))]
	if now == _live_sig or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):      # đang bấm nút: đợi nhả ra
		return
	var first := _live_sig.is_empty()
	_live_sig = now
	if first:
		return          # vừa mở: đã mới sẵn
	var sc := (p.get("_body") as Control).get_parent() as ScrollContainer
	var at := sc.scroll_vertical
	p.call("refresh")
	sc.set_deferred("scroll_vertical", at)


func _process(_d: float) -> void:
	_live_panel()
	var full := _apply_modal()
	_dim.color.a = move_toward(_dim.color.a, 0.55 if full else 0.0, 0.08)
	if modal != _modal_seen:
		_modal_seen = modal
		var p: Control = {"shop": _shop, "pause": _pause, "map": _map, "contracts": _contracts, "journal": _journal,
			"letter": _letters, "letters": _letters, "port": _port, "mates": _mates, "settings": _settings_panel, "dialogue": _dlg}.get(modal)
		if p != null:
			UIStyle.pop.call_deferred(p)
	if modal == "dialogue" or full:
		_help.visible = false
	var all := Settings.hud_full
	if modal == "":
		_tracker_t = maxf(0.0, _tracker_t - _d)
		_purse_t = maxf(0.0, _purse_t - _d)
	_tracker.visible = _tracker_box.get_child_count() > 0 and (all or _tracker_t > 0.0)
	_purse.visible = all or _purse_t > 0.0 or _wanted.visible
	_clock.visible = all
	_help_chip.visible = all
	_feed.set("limit", 4 if all else 2)
	_status.visible = (_sea_on or _foot_on) and modal != "dialogue" and not _hunt_panel.visible \
			and not (_foot_quiet and _foot_on and not _sea_on and not all)
	_prompt.modulate.a = 0.0 if modal != "" else 1.0
	_feed.position.y = (_tracker.position.y + _tracker.size.y + 10.0) if _tracker.visible else 16.0
	_update_target()
	_overlay.queue_redraw()


## Ẩn / hiện thông số theo bảng đang mở. Gọi được cả khi cây đang tạm dừng (cảnh cắt mở bảng chiến lợi phẩm).
func _apply_modal() -> bool:
	var full := modal in FULL_MODALS
	_hudg.visible = not full
	_overlay.modulate.a = 0.0 if full else 1.0
	return full


## Tàu địch đáng để mắt: đang đánh nhau hoặc ở gần, lệch ít nhất so với hướng nhìn.
func _update_target() -> void:
	_target.visible = false
	var cam := get_viewport().get_camera_3d()
	if world == null or cam == null or not (world.get("_boarding") as Dictionary).is_empty():
		return
	var focus: Vector3 = world.call("focus_position")
	var fight := bool(world.get("in_combat"))
	var best: Ship = null
	var bs := 0.6
	for e0: Variant in world.get("enemies"):
		if not is_instance_valid(e0) or not (e0 as Ship).is_target():
			continue
		var e := e0 as Ship
		var d := e.global_position.distance_to(focus)
		if d > 520.0 or (not fight and d > 260.0):
			continue
		var score := (-cam.global_transform.basis.z).dot((e.global_position - cam.global_position).normalized())
		if score > bs:
			bs = score
			best = e
	if best == null:
		return
	_target.visible = true
	var frac := best.hp / best.max_hp
	var info := {"name": tr(best.display_name), "faction": best.faction, "dist": int(round(best.global_position.distance_to(focus) / 5.0)) * 5,
		"hp": snappedf(frac, 0.005), "state": tr("Nguyên vẹn") if frac > 0.85 else (tr("Hư hại") if frac > 0.55 else (tr("Hư hại nặng") if frac > 0.3 else tr("Sắp đắm")))}
	if info != _target_info:
		_target_info = info
		_target.queue_redraw()


func _draw_target() -> void:
	if _target_info.is_empty():
		return
	var w := _target.size.x
	var col := UIStyle.RED if _target_info.faction == "pirate" else (UIStyle.BONE if _target_info.faction == "navy" else UIStyle.BLUE)
	_target.draw_style_box(UIStyle.box(UIStyle.INK_SOFT, Color(col, 0.45), 1, 0.0, 4), Rect2(Vector2.ZERO, _target.size))
	_target.draw_string(UIStyle.font("title"), Vector2(12, 20), str(_target_info.name), HORIZONTAL_ALIGNMENT_LEFT, w - 90, 17, col)
	_target.draw_string(UIStyle.font("medium"), Vector2(12, 19), "%s m" % fmt(int(_target_info.dist)), HORIZONTAL_ALIGNMENT_RIGHT, w - 24, 15, UIStyle.MUTED)
	_target.draw_string(UIStyle.font("body"), Vector2(12, 38), str(_target_info.state), HORIZONTAL_ALIGNMENT_LEFT, 110, 15, UIStyle.BONE)
	UIStyle.draw_gauge(_target, Rect2(130, 31, w - 142, 5), float(_target_info.hp), col)


# ---------- Thanh máu tàu địch + tên cảng, vẽ đè lên cảnh 3D ----------

## Dấu "?" / "!" chỉ hiện khi từ camera thấy được đầu người đó (không lộ địch sau thân tàu, vách, nhà, đồi).
## Dò tia tốn công nên mỗi người chỉ dò lại 5 lần một giây.
func _mark_seen(cam: Camera3D, f: Fighter, head: Vector3, dist: float) -> bool:
	var now := Time.get_ticks_msec()
	if now >= int(f.get_meta("mark_t", 0)):
		f.set_meta("mark_t", now + 200)
		f.set_meta("mark_seen", CamGuard.clear_len(world, cam.global_position, head, 0.05) >= dist - 0.4)
	return bool(f.get_meta("mark_seen", false))


func _to_canvas(screen: Vector2) -> Vector2:
	return get_viewport().get_stretch_transform().affine_inverse() * screen


func _draw_overlay() -> void:
	if world == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var font := UIStyle.font("medium")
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
		if not e.is_target():
			col = Color(0.5, 0.5, 0.5)        # đã chiếm, đang cháy bỏ trống: không còn là địch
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
		if placed and not _under_hud(sp + Vector2(0, ly)):
			_overlay.draw_string_outline(font, sp + Vector2(-240, ly), en_name, HORIZONTAL_ALIGNMENT_CENTER, 480, 15, 4, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, sp + Vector2(-240, ly), en_name, HORIZONTAL_ALIGNMENT_CENTER, 480, 15, col.lightened(0.4))
	for c: Variant in world.get("combatants"):
		if is_instance_valid(c) and c is Animal:
			# Thú bị thương: tên + thanh máu trên đầu (scripts/animal.gd).
			# Thú bị thương: chỉ hiện tên, ngả đỏ theo vết thương (không còn thanh máu).
			var an := c as Animal
			if not an.alive or an.hp >= an.max_hp:
				continue
			var ah := an.head_global()
			if ah.distance_to(cam.global_position) > 60.0 or cam.is_position_behind(ah):
				continue
			var ap := _to_canvas(cam.unproject_position(ah))
			_tag(ap + Vector2(0, -9), tr(an.display_name), 15, UIStyle.BONE.lerp(UIStyle.RED, 1.0 - an.hp / an.max_hp))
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
		if f.team == "enemy" and (f.state == "combat" or f.meter > 0.02) and _mark_seen(cam, f, hp3, fd):
			if f.state == "combat":
				_overlay.draw_string_outline(font, fp + Vector2(-20, -10), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, 5, Color(0, 0, 0))
				_overlay.draw_string(font, fp + Vector2(-20, -10), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color(1.0, 0.25, 0.2))
			elif f.meter > 0.02:
				_overlay.draw_arc(fp + Vector2(0, -18), 9.0, -PI * 0.5, -PI * 0.5 + TAU * f.meter, 20, Color(1.0, 0.85, 0.2), 4.0)
				_overlay.draw_string_outline(font, fp + Vector2(-20, -11), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 16, 4, Color(0, 0, 0))
				_overlay.draw_string(font, fp + Vector2(-20, -11), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Color(1.0, 0.9, 0.3))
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
			if _under_hud(m2):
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
					# Sát mặt phẳng camera thì toạ độ vọt ra rất xa, hình thoi mất chính xác không vẽ được.
					if not Rect2(Vector2.ZERO, _overlay.size).grow(40.0).has_point(t2d):
						continue
					var frac := float(tw.get("hp")) / float(tw.get("max_hp"))
					var dm := PackedVector2Array([t2d + Vector2(0, -7), t2d + Vector2(6, 0), t2d + Vector2(0, 7), t2d + Vector2(-6, 0)])
					_overlay.draw_colored_polygon(dm, UIStyle.BONE.lerp(UIStyle.RED, 1.0 - frac))
					_overlay.draw_polyline(dm + PackedVector2Array([dm[0]]), Color(0, 0, 0, 0.8), 1.5, true)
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
			if _under_hud(sp2):
				continue
			var txt := "%s  ·  %d m" % [str(isl.def["port"]), int(d2)]
			_overlay.draw_string_outline(font, sp2 + Vector2(-140, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 280, 17, 5, Color(0, 0, 0, 0.9))
			_overlay.draw_string(font, sp2 + Vector2(-140, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 280, 17, GOLD)


## Điểm trên màn hình có đang nằm dưới một bảng thông số không (khỏi vẽ chữ đè lên nhau).
func _under_hud(p: Vector2) -> bool:
	if not is_finite(p.x) or not is_finite(p.y):
		return true
	for c: Control in [_purse, _compass, _tracker, _status, _target]:
		if c.visible and c.get_global_rect().grow(20.0).has_point(p):
			return true
	for r: Rect2 in _feed.call("rects"):
		if r.grow(16.0).has_point(p):
			return true
	return p.distance_to(Vector2(16, 16) + Vector2.ONE * MINIMAP_SIZE * 0.5) < MINIMAP_SIZE * 0.5 + 20.0


func _tag(at: Vector2, text: String, size: int, col: Color) -> void:
	var f := UIStyle.font("medium")
	_overlay.draw_string_outline(f, at + Vector2(-160, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 320, size, 4, Color(0, 0, 0, 0.9))
	_overlay.draw_string(f, at + Vector2(-160, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 320, size, col)


## Tâm ngắm; đứng pháo / súng quay / giơ súng thì có vòng nạp quanh tâm (đầy vòng màu xanh = bắn được).
func _draw_cross() -> void:
	var c := Color(1, 1, 1, 0.9) if _load >= 1.0 else Color(1, 1, 1, 0.45)
	for u: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_cross.draw_line(u * 4.0, u * 12.0, Color(0, 0, 0, 0.5), 4.0)
		_cross.draw_line(u * 4.0, u * 12.0, c, 2.0)
	_cross.draw_circle(Vector2.ZERO, 1.5, c)
	_cross.draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 48, Color(0, 0, 0, 0.35), 3.0, true)
	_cross.draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * _load, 48, UIStyle.GREEN if _load >= 1.0 else UIStyle.BRASS, 3.0, true)
