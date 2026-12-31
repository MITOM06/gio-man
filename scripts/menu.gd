extends Node3D
## Màn hình bắt đầu: máy đặt sát mặt nước, con tàu trong hành trình đang chơi ngược nắng chạy tới; Tiếp tục / Các hành trình
## / Cài đặt / Thoát.
## Chạy kịch bản thử (GM_SCENE) thì vào thẳng game.

const MENU_HOUR := 17.93        # nắng xế, mặt trời thấp sau lưng tàu
const FOV := 40.0
const SPEED := 6.5              # tàu chạy thật (m/s), máy chạy theo


## Con tàu ở màn vào: đủ những gì mặt biển cần để vẽ vệt nước (Ocean.follow).
class MenuShip extends Node3D:
	var visual: Node3D
	var prof: Dictionary
	var half_len := 10.0
	var half_beam := 3.0
	var speed := SPEED
	var sinking := false
	var top := 20.0             # đỉnh cột so với mặt nước

var _cam: Camera3D
var _ship: MenuShip
var _ocean: Ocean
var _atmos: Atmos
var _sun: DirectionalLight3D
var _t := 0.0
var _main: VBoxContainer
var _confirm: PanelContainer
var _settings: SettingsPanel
var _ui: Control
var _head: Control            # tên game + menu


func _ready() -> void:
	if OS.get_environment("GM_SCENE") != "" and OS.get_environment("GM_MENU") == "":
		get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		return
	get_window().title = Game.TITLE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_atmos = Atmos.new()
	add_child(_atmos)
	var env := _atmos.build()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = Atmos.make_sun()
	add_child(_sun)
	Settings.apply_env(env, _sun)
	_atmos.cloud = 0.22
	_atmos.wind = 0.3
	_atmos.pose(MENU_HOUR, 0.0, _sun)
	_ocean = Ocean.new()
	add_child(_ocean)
	_ship = _make_ship(Game.current if not Game.slot_summary(Game.slot).is_empty() else "than_phong")
	add_child(_ship)
	_cam = Camera3D.new()
	_cam.far = 40000.0
	_cam.fov = FOV
	add_child(_cam)
	_cam.current = true
	_build_ui()
	if Sfx.has_method("music"):
		Sfx.call("music", "music_main")
	if OS.get_environment("GM_SHOT") != "":
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT menu")
		if OS.get_environment("GM_MENU") == "loading":
			_start()              # nạp thật, LoadScreen tự chụp vài mốc (GM_LOADING=1)
			return
		if OS.get_environment("GM_MENU") == "slots":
			_open(_confirm)
			await get_tree().create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_slots.png"))
		if OS.get_environment("GM_MENU") == "settings":
			_open(_settings)
			await get_tree().create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_settings.png"))
		get_tree().quit()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)
	UIStyle.install()
	_head = Control.new()
	_head.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_ui.add_child(_head)
	var title := SaltTitle.make(Game.TITLE, 148)
	title.position = Vector2(84, -430)
	_head.add_child(title)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 0)
	_main.position = Vector2(66, -236)
	_head.add_child(_main)
	var info := Game.slot_summary(Game.slot)
	var go := _item(tr("Ra khơi") if info.is_empty() else tr("Tiếp tục"), "" if info.is_empty() else tr("%s, ngày %d, %s vàng") % [str(info["ship"]), int(info["day"]), HUD.fmt(int(info["gold"]))])
	go.pressed.connect(_start)
	var slots := _item(tr("Các hành trình"))
	slots.pressed.connect(func() -> void: _open(_confirm))
	var st := _item(tr("Cài đặt"))
	st.pressed.connect(func() -> void: _open(_settings))
	var q := _item(tr("Thoát"))
	q.pressed.connect(func() -> void: get_tree().quit())
	for b: Button in [go, slots, st, q]:
		_main.add_child(b)
	go.grab_focus.call_deferred()
	var ver := UIStyle.label(tr("Phiên bản %s") % str(ProjectSettings.get_setting("application/config/version", "")), 15, Color(UIStyle.BONE, 0.6))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	_ui.add_child(ver)

	_confirm = PanelContainer.new()
	_confirm.add_theme_stylebox_override("panel", SettingsPanel.style())
	_slot_box = VBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 10)
	_confirm.add_child(_slot_box)
	_confirm.visible = false

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_close())
	# Hai bảng đặt giữa màn, tên game và menu ẩn đi trong lúc đó.
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(holder)
	holder.add_child(_settings)
	holder.add_child(_confirm)


func _open(panel: Control) -> void:
	_head.visible = false
	if panel == _confirm:
		_refresh_slots()
	panel.visible = true
	UIStyle.pop.call_deferred(panel)


func _close() -> void:
	_armed_delete = -1
	_settings.visible = false
	_confirm.visible = false
	_head.visible = true
	(_main.get_child(0) as Button).grab_focus()


## Mục menu: chữ trên mặt nước, không khung; mục đang chọn có lá cờ đuôi nheo bay ở đầu dòng. note = chi tiết nhỏ bên phải.
func _item(text: String, note := "") -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", UIStyle.font("medium"))
	b.add_theme_font_size_override("font_size", 27)
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.07, 0.45))
	for k: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, UIStyle.BONE if k == "font_color" else Color(1.0, 0.98, 0.93))
	for k2: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 32.0
		sb.content_margin_right = 24.0
		sb.content_margin_top = 5.0
		sb.content_margin_bottom = 5.0
		b.add_theme_stylebox_override(k2, sb)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.draw.connect(func() -> void:
		var f := UIStyle.font("medium")
		var h := b.size.y * 0.5
		if note != "":
			var x := 32.0 + f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 18.0
			b.draw_string_outline(UIStyle.font("body"), Vector2(x, h + 8.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, Color(0.02, 0.05, 0.07, 0.45))
			b.draw_string(UIStyle.font("body"), Vector2(x, h + 8.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(UIStyle.BONE, 0.82))
		if b.has_focus():
			var up := PackedVector2Array()
			var down := PackedVector2Array()
			for i in 7:
				var u := i / 6.0
				var y := sin(_t * 7.0 - u * 4.2) * 2.6 * u
				up.append(Vector2(2.0 + 22.0 * u, h - 7.0 * (1.0 - u * 0.45) + y))
				down.insert(0, Vector2(2.0 + 22.0 * u - (6.0 if i == 6 else 0.0), h + 7.0 * (1.0 - u * 0.45) + y) if i < 6 else Vector2(17.0, h + y))
			up.append_array(down)
			b.draw_colored_polygon(up, UIStyle.RED)
			b.draw_line(Vector2(1.0, h - 11.0), Vector2(1.0, h + 13.0), UIStyle.BONE, 2.0))
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _head != null and not _head.visible:
		if _settings.visible:
			Settings.save_settings()
		_close()


var _slot_box: VBoxContainer
var _armed_delete := -1


func _refresh_slots() -> void:
	for c in _slot_box.get_children():
		_slot_box.remove_child(c)
		c.queue_free()
	_slot_box.add_child(UIStyle.title(tr("CÁC HÀNH TRÌNH"), 28))
	_slot_box.add_child(UIStyle.rule())
	for n in range(1, Game.SLOTS + 1):
		var info := Game.slot_summary(n)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIStyle.card(UIStyle.BRASS if n == Game.slot and not info.is_empty() else Color(0, 0, 0, 0)))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		var txt := tr("Ô %d  ·  trống") % n
		if not info.is_empty():
			var dt := Time.get_datetime_dict_from_unix_time(int(info["time"]))
			txt = tr("Ô %d  ·  %s  ·  %s vàng  ·  ngày %d  ·  %d đảo  ·  lưu %02d/%02d %02d:%02d") % [
				n, tr(str(info["ship"])), HUD.fmt(int(info["gold"])), int(info["day"]), int(info["islands"]),
				int(dt["day"]), int(dt["month"]), int(dt["hour"]), int(dt["minute"])]
		var l := SettingsPanel.label(txt, 17, UIStyle.MUTED if info.is_empty() else UIStyle.BONE)
		l.custom_minimum_size = Vector2(560, 0)
		h.add_child(l)
		var k := n
		var play := SettingsPanel.button(tr("Chơi") if not info.is_empty() else tr("Bắt đầu"), 17, not info.is_empty())
		play.pressed.connect(func() -> void:
			Game.use_slot(k)
			_start())
		h.add_child(play)
		if not info.is_empty():
			var del := SettingsPanel.button(tr("Bấm lần nữa để xoá") if _armed_delete == k else tr("Xoá"), 17)
			del.pressed.connect(func() -> void:
				if _armed_delete == k:
					Game.delete_slot(k)
					_armed_delete = -1
					if Game.slot == k:
						Game.use_slot(k)
				else:
					_armed_delete = k
				_refresh_slots())
			h.add_child(del)
		_slot_box.add_child(card)
	var back := SettingsPanel.button(tr("Quay lại"), 18)
	back.pressed.connect(func() -> void:
		_armed_delete = -1
		get_tree().reload_current_scene())
	_slot_box.add_child(back)


var _loading := false


## Dựng thế giới mất chừng mười giây và chiếm luôn luồng chính: vẽ màn chờ ra trước rồi mới nạp, không thì menu
## đứng cứng, tưởng game treo.
func _start() -> void:
	if _loading:
		return
	_loading = true
	Sfx.play("ui")
	LoadScreen.start(get_tree())
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().disable_3d = true       # trong lúc dựng chỉ vẽ hải đồ
	get_tree().change_scene_to_file("res://main.tscn")


func _make_ship(id: String) -> MenuShip:
	var s := MenuShip.new()
	var spec := Game.spec(id)
	s.prof = ShipBuilder.profile(spec)
	s.half_len = float(spec["length"]) * 0.5
	s.half_beam = float(spec["beam"]) * 0.5
	var b := ShipBuilder.build(spec, "player")
	s.visual = b["root"]
	s.add_child(s.visual)
	for sail: Dictionary in b["sails"]:
		(sail["node"] as GeometryInstance3D).set_instance_shader_parameter("fill", 1.2)
	s.top = _tip_y(s.visual, 0.0) + 1.0
	return s


## Đỉnh cao nhất của các lưới con (cột buồm).
static func _tip_y(n: Node, y: float) -> float:
	var top := 0.0
	var at := y + ((n as Node3D).position.y if n is Node3D else 0.0)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var box: AABB = Transform3D((n as Node3D).basis, Vector3.ZERO) * (n as MeshInstance3D).mesh.get_aabb()
		top = at + box.end.y
	for c in n.get_children():
		top = maxf(top, _tip_y(c, at))
	return top


func _process(delta: float) -> void:
	if _cam == null:
		return
	_t += delta
	for b in _main.get_children():
		if (b as Control).has_focus():
			(b as Control).queue_redraw()
	_atmos.pose(MENU_HOUR, delta, _sun)
	# Khung hình dựng theo mặt trời: nắng ở giữa màn hình, tàu ở 2/3 bên phải, mũi hướng chéo về phía máy và sang trái.
	var sun := Vector3(_atmos.sun_dir.x, 0.0, _atmos.sun_dir.z).normalized()
	var look := sun.rotated(Vector3.UP, deg_to_rad(-3.0 + sin(_t * 0.11) * 1.2))
	var right := look.cross(Vector3.UP)
	var ahead := (-look * 0.72 - right * 0.70).normalized()
	var far := _ship.top / 0.37
	_ship.position += ahead * SPEED * delta
	var p := _ship.position
	_ship.position.y = Waves.height(p.x, p.z) * 0.8
	_ship.rotation = Vector3(sin(_t * 0.7) * 0.035, atan2(-ahead.x, -ahead.z), 0.05 + sin(_t * 0.5) * 0.035)
	var eye := Vector3(p.x, 0.0, p.z) - look * far - right * far * 0.17
	eye.y = maxf(Waves.height(eye.x, eye.z) + 1.7, 2.2 + sin(_t * 0.35) * 0.25)
	_cam.position = eye
	_cam.rotation = Vector3(deg_to_rad(5.2), atan2(-look.x, -look.z), sin(_t * 0.43) * 0.006)
	_ocean.light(_atmos, _sun)
	_ocean.follow(_cam.global_position, [_ship])
