class_name ArmoryPanel
extends PanelContainer
## Bảng kho vũ khí (AQ6): mở bằng F trước giá trong phòng thuyền trưởng hoặc ở căn cứ. Chọn một món cận chiến và một
## khẩu súng mang theo; ngắm món (kéo chuột để xoay), so chỉ số với món đang mang. Ngoài bảng này không đổi được vũ khí.

signal closed

var world: Node
var pick := ""                 # món đang ngắm
var _cards := {}               # id -> Button
var _title: Label
var _desc: Label
var _bars: Control
var _take: Button
var _wear: HBoxContainer
var _wear_note: Label
var _box: SubViewportContainer
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _yaw := 0.0
var _pitch := 0.0
var _hold := false             # đang kéo chuột: khỏi tự xoay
var _stats: Array = []


func _ready() -> void:
	add_theme_stylebox_override("panel", UIStyle.frame())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	top.add_child(tv)
	tv.add_child(UIStyle.title(tr("KHO VŨ KHÍ")))
	tv.add_child(UIStyle.label(tr("Chọn một món cận chiến và một khẩu súng. Rời kho là chỉ có hai món đó trên người."), UIStyle.T_BODY, UIStyle.MUTED))
	var close := UIStyle.button(tr("Đóng [Esc]"), 18)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)
	v.add_child(UIStyle.rule())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	v.add_child(h)
	# Trái: danh sách theo hai ô mang.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(380, 0)
	left.add_theme_constant_override("separation", 7)
	h.add_child(left)
	for part: Array in [[tr("Cận chiến"), Weapons.MELEE_ORDER], [tr("Súng"), Weapons.GUN_ORDER]]:
		if left.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 6)
			left.add_child(gap)
		left.add_child(UIStyle.label(str(part[0]), UIStyle.T_HEAD, UIStyle.BRASS, "title"))
		for id: String in part[1]:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(0, 50)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.pressed.connect(look_at_item.bind(id))
			b.gui_input.connect(func(e: InputEvent) -> void:
				if e is InputEventMouseButton and (e as InputEventMouseButton).double_click:
					take())
			var row := HBoxContainer.new()
			row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(row)
			var nm := UIStyle.label(tr(str(Weapons.info(id).name)), 19, UIStyle.BONE, "bold")
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(nm)
			var st := UIStyle.label("", UIStyle.T_SMALL, UIStyle.MUTED, "medium")
			row.add_child(st)
			b.set_meta("name", nm)
			b.set_meta("state", st)
			left.add_child(b)
			_cards[id] = b
	# Phải: khung ngắm, chỉ số, nút mang theo, chỗ đeo.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(640, 0)
	right.add_theme_constant_override("separation", 8)
	h.add_child(right)
	_box = SubViewportContainer.new()
	_box.custom_minimum_size = Vector2(640, 262)
	_box.stretch = true
	_box.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_box.tooltip_text = tr("Kéo chuột để xoay")
	_box.gui_input.connect(_turn)
	right.add_child(_box)
	_title = UIStyle.label("", 24, UIStyle.BONE, "bold")
	right.add_child(_title)
	_desc = UIStyle.label("", UIStyle.T_BODY, UIStyle.MUTED)
	right.add_child(_desc)
	_bars = Control.new()
	_bars.custom_minimum_size = Vector2(640, 92)
	_bars.draw.connect(_draw_bars)
	right.add_child(_bars)
	_wear = HBoxContainer.new()
	_wear.add_theme_constant_override("separation", 8)
	right.add_child(_wear)
	_wear_note = UIStyle.label("", UIStyle.T_SMALL, UIStyle.MUTED)
	_wear_note.custom_minimum_size = Vector2(0, 20)
	right.add_child(_wear_note)
	_take = UIStyle.button("", 19, true)
	_take.pressed.connect(take)
	right.add_child(_take)
	visibility_changed.connect(func() -> void:
		if not visible:
			_drop_view())


func open() -> void:
	visible = true
	if pick == "" or not Game.arms_owned.has(pick):
		pick = Game.melee
	_make_view()
	look_at_item(pick)


## Ngắm một món (chưa đổi gì trên người).
func look_at_item(id: String) -> void:
	if not _cards.has(id):
		return
	if id != pick or _pivot == null or _pivot.get_child_count() == 0:
		_yaw = 0.35
		_pitch = 0.12
	pick = id
	_show_item()
	refresh()


## Mang món đang ngắm (đổi với món cùng loại trên người).
func take() -> void:
	if not Game.arms_owned.has(pick) or _using(pick):
		return
	world.call("equip_weapon", pick)
	Game.save_game()
	refresh()


static func _using(id: String) -> bool:
	return id == Game.melee or id == Game.gun


func refresh() -> void:
	for id: String in _cards:
		var b: Button = _cards[id]
		var owned := Game.arms_owned.has(id)
		var on := id == pick
		var sb := UIStyle.card(UIStyle.BRASS if on else Color(0, 0, 0, 0), UIStyle.HOVER if on else UIStyle.RAISED)
		for k: String in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, sb)
		b.add_theme_stylebox_override("hover", UIStyle.card(UIStyle.BRASS, UIStyle.HOVER))
		(b.get_meta("name") as Label).add_theme_color_override("font_color", UIStyle.BONE if owned else Color(UIStyle.MUTED, 0.7))
		var st: Label = b.get_meta("state")
		st.text = tr("đang mang") if _using(id) else (tr("trên giá") if owned else tr("chưa có"))
		st.add_theme_color_override("font_color", UIStyle.BRASS if _using(id) else (UIStyle.MUTED if owned else Color(UIStyle.MUTED, 0.6)))
	var info := Weapons.info(pick)
	var gun := Weapons.GUNS.has(pick)
	_title.text = tr(str(info.name))
	_desc.text = tr(str(info.desc)) + "."
	_stats = _rows(pick, Game.gun if gun else Game.melee)
	_bars.queue_redraw()
	var have := Game.arms_owned.has(pick)
	_take.disabled = not have or _using(pick)
	_take.text = tr("Đang mang trên người") if _using(pick) else (tr("Mang theo [F]") if have else tr("Chưa có: mua ở cảng, mục Vũ khí"))
	_fill_wear()


## Chỗ đeo của món đang ngắm (chỉ kiếm dài, rìu, súng ngắn chọn được).
func _fill_wear() -> void:
	for c in _wear.get_children():
		_wear.remove_child(c)
		c.queue_free()
	var kind := "kiem" if Weapons.base(pick) in ["kiem_dai", "riu"] else ("sung" if Weapons.base(pick) == "sung_ngan" else "")
	if kind == "" or not ArmsRig.WEAR.has(kind):
		_wear_note.text = {"kiem_cong": tr("Đeo ở hông."), "dao": tr("Giắt ở thắt lưng.")}.get(pick, tr("Đeo chéo sau lưng."))
		return
	_wear_note.text = ""
	var l := UIStyle.label(tr("Chỗ đeo"), UIStyle.T_BODY, UIStyle.MUTED)
	l.custom_minimum_size = Vector2(90, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wear.add_child(l)
	for row: Array in ArmsRig.WEAR[kind]:
		var at := str(row[0])
		var b := UIStyle.button(tr(str(row[1])), 16)
		b.disabled = str(Game.wear[kind]) == at
		b.pressed.connect(func() -> void:
			world.call("set_wear", kind, at)
			Game.save_game()
			refresh())
		_wear.add_child(b)


## [tên, giá trị, chữ, cao nhất, giá trị món đang mang, chữ chênh, tốt hơn?].
static func _rows(id: String, now: String) -> Array:
	var a := Weapons.info(id)
	var b := Weapons.info(now)
	var out: Array = []
	var add := func(nm: String, x: float, y: float, top: float, txt: String, diff: String, low_good := false) -> void:
		var better := 0 if absf(x - y) < 0.001 else (1 if (x < y) == low_good else -1)
		out.append({"name": nm, "k": (1.0 - x / top) if low_good else x / top, "was": (1.0 - y / top) if low_good else y / top,
			"text": txt, "diff": "" if better == 0 else diff, "better": better})
	if Weapons.GUNS.has(id):
		var da := float(a.dmg) * int(a.pellets)
		var db := float(b.dmg) * int(b.pellets)
		add.call(Loc.t("Sát thương"), da, db, 260.0, str(int(da)) if int(a.pellets) == 1 else Loc.t("%d × %d viên") % [int(a.dmg), int(a.pellets)], "%+d" % int(da - db))
		add.call(Loc.t("Tầm bắn"), float(a.range), float(b.range), 250.0, "%d m" % int(a.range), "%+d m" % int(float(a.range) - float(b.range)))
		add.call(Loc.t("Nạp đạn"), float(a.reload), float(b.reload), 6.0, Loc.t("%.1f giây") % float(a.reload), "%+.1f" % (float(a.reload) - float(b.reload)), true)
	else:
		add.call(Loc.t("Sát thương"), float(a.dmg), float(b.dmg), 72.0, str(int(a.dmg)), "%+d" % int(float(a.dmg) - float(b.dmg)))
		add.call(Loc.t("Tầm chém"), float(a.reach), float(b.reach), 3.4, "%.1f m" % float(a.reach), "%+.1f m" % (float(a.reach) - float(b.reach)))
		add.call(Loc.t("Nhịp chém"), float(a.rate), float(b.rate), 1.9, "%d%%" % roundi(float(a.rate) * 100.0), "%+d%%" % roundi((float(a.rate) - float(b.rate)) * 100.0))
	return out


func _draw_bars() -> void:
	var f := UIStyle.font("medium")
	var fb := UIStyle.font("bold")
	for i in _stats.size():
		var r: Dictionary = _stats[i]
		var y := 6.0 + i * 30.0
		_bars.draw_string(f, Vector2(0, y + 14), str(r.name), HORIZONTAL_ALIGNMENT_LEFT, 130, UIStyle.T_BODY, UIStyle.MUTED)
		var bar := Rect2(136, y + 3, 300, 10)
		UIStyle.draw_gauge(_bars, bar, float(r.k), UIStyle.BRASS)
		if int(r.better) != 0:      # vạch: món đang mang ở đâu
			var x := bar.position.x + bar.size.x * clampf(float(r.was), 0.0, 1.0)
			_bars.draw_line(Vector2(x, bar.position.y - 4), Vector2(x, bar.end.y + 4), UIStyle.BONE, 2.0)
		_bars.draw_string(fb, Vector2(452, y + 14), str(r.text), HORIZONTAL_ALIGNMENT_LEFT, 110, UIStyle.T_BODY, UIStyle.BONE)
		_bars.draw_string(fb, Vector2(566, y + 14), str(r.diff), HORIZONTAL_ALIGNMENT_LEFT, 74, UIStyle.T_BODY, UIStyle.GREEN if int(r.better) > 0 else UIStyle.RED)


# ---------- Khung ngắm ----------

func _make_view() -> void:
	if _vp != null:
		return
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(640, 262)
	_box.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.115, 0.135, 0.145)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.82, 0.90)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	for li: Array in [[Vector3(-38, 28, 0), Color(1.0, 0.92, 0.80), 2.1], [Vector3(-12, -145, 0), Color(0.62, 0.76, 1.0), 1.3], [Vector3(20, 75, 0), Color(1.0, 0.86, 0.66), 0.8]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = li[0]
		sun.light_color = li[1]
		sun.light_energy = li[2]
		_vp.add_child(sun)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 24.0
	_vp.add_child(_cam)
	_cam.current = true


func _drop_view() -> void:
	if _vp != null:
		_vp.queue_free()
	_vp = null
	_pivot = null
	_cam = null


func _show_item() -> void:
	if _pivot == null:
		return
	for c in _pivot.get_children():
		_pivot.remove_child(c)
		c.queue_free()
	var gun := Weapons.GUNS.has(pick)
	var n := Weapons.build_gun(pick) if gun else Weapons.build_melee(pick)
	n.visibility_range_end = 0.0
	# Nằm ngang trong khung: lưỡi / nòng chĩa sang phải, mặt đẹp (ổ khoá súng, bản lưỡi) quay ra trước.
	n.basis = Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	var bb := n.mesh.get_aabb()
	n.position = -(n.basis * bb.get_center())
	_pivot.add_child(n)
	var long := bb.size.z
	_cam.position = Vector3(0, 0, maxf(0.75, long * 0.5 / (tan(deg_to_rad(12.0)) * 640.0 / 262.0) * 1.12 + 0.12))
	_cam.near = 0.02


func _turn(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_hold = e.pressed
	elif e is InputEventMouseMotion and _hold:
		_yaw += (e as InputEventMouseMotion).relative.x * 0.010
		_pitch = clampf(_pitch + (e as InputEventMouseMotion).relative.y * 0.008, -1.2, 1.2)


func _process(delta: float) -> void:
	if not visible or _pivot == null:
		return
	if not _hold:
		_yaw += delta * 0.45
	_pivot.basis = Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.UP, _yaw)


func _input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if e.is_action_pressed("interact") or (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		take()
	elif (e as InputEventKey).keycode in [KEY_UP, KEY_DOWN] or e.is_action_pressed("move_fwd") or e.is_action_pressed("move_back"):
		var ids: Array = _cards.keys()
		var step := -1 if (e as InputEventKey).keycode == KEY_UP or e.is_action_pressed("move_fwd") else 1
		look_at_item(ids[posmod(ids.find(pick) + step, ids.size())])
	else:
		return
	get_viewport().set_input_as_handled()
