extends Node3D
## Màn hình bắt đầu: biển, một con tàu bập bềnh, camera bay vòng; Tiếp tục / Chơi mới / Cài đặt / Thoát.
## Chạy kịch bản thử (GM_SCENE) thì vào thẳng game.

var _cam: Camera3D
var _ship: Node3D
var _ocean: Ocean
var _t := 0.0
var _main: VBoxContainer
var _confirm: PanelContainer
var _settings: SettingsPanel
var _ui: Control


func _ready() -> void:
	if OS.get_environment("GM_SCENE") != "" and OS.get_environment("GM_MENU") == "":
		get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		return
	get_window().title = "Gió Mặn"   # no-tr  (tên game)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.20, 0.30, 0.55)
	sm.sky_horizon_color = Color(0.95, 0.66, 0.42)
	sm.ground_horizon_color = Color(0.95, 0.66, 0.42)
	sm.ground_bottom_color = Color(0.05, 0.12, 0.22)
	sky.sky_material = sm
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.95, 0.66, 0.42)
	env.fog_density = 0.0006
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-12.0, 120.0, 0.0)
	sun.light_color = Color(1.0, 0.75, 0.5)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	Settings.apply_env(env, sun)
	_ocean = Ocean.new()
	add_child(_ocean)
	var spec: Dictionary = Game.spec("than_phong")
	var b := ShipBuilder.build(spec, "player")
	_ship = b["root"]
	add_child(_ship)
	_cam = Camera3D.new()
	_cam.far = 6000.0
	_cam.fov = 55.0
	add_child(_cam)
	_cam.current = true
	_build_ui()
	if Sfx.has_method("music"):
		Sfx.call("music", "music_sea")
	if OS.get_environment("GM_SHOT") != "":
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT"))
		print("SHOT menu")
		if OS.get_environment("GM_MENU") == "loading":
			_main.visible = false
			_show_loading()
			await get_tree().create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_loading.png"))
		if OS.get_environment("GM_MENU") == "slots":
			_main.visible = false
			_refresh_slots()
			_confirm.visible = true
			await get_tree().create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_environment("GM_SHOT").replace(".png", "_slots.png"))
		if OS.get_environment("GM_MENU") == "settings":
			_main.visible = false
			_settings.visible = true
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
	# Dải tối bên trái làm nền cho chữ.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.02, 0.05, 0.07, 0.92), Color(0.02, 0.05, 0.07, 0.62), Color(0.02, 0.05, 0.07, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.55
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	var title := UIStyle.title("GIÓ MẶN", 104, Color(0.94, 0.82, 0.56))   # no-tr  (tên game)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.position = Vector2(96, 96)
	_ui.add_child(title)
	var line := ColorRect.new()
	line.color = UIStyle.BRASS
	line.position = Vector2(100, 232)
	line.size = Vector2(120, 2)
	_ui.add_child(line)
	var sub := UIStyle.label(tr("Biển rộng, gió mặn, và một con tàu của riêng bạn"), 22, UIStyle.BONE)
	sub.position = Vector2(98, 246)
	_ui.add_child(sub)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 6)
	_main.position = Vector2(96, 340)
	_main.custom_minimum_size = Vector2(420, 0)
	_ui.add_child(_main)
	var has_save := not Game.slot_summary(Game.slot).is_empty()
	if has_save:
		var cont := _item(tr("Tiếp tục hành trình %d") % Game.slot)
		cont.pressed.connect(_start)
		_main.add_child(cont)
	var slots := _item(tr("Các hành trình (ô lưu)"))
	slots.pressed.connect(func() -> void:
		_main.visible = false
		_refresh_slots()
		_confirm.visible = true
		UIStyle.pop.call_deferred(_confirm))
	_main.add_child(slots)
	var st := _item(tr("Cài đặt"))
	st.pressed.connect(func() -> void:
		_main.visible = false
		_settings.visible = true
		UIStyle.pop.call_deferred(_settings))
	_main.add_child(st)
	var q := _item(tr("Thoát"))
	q.pressed.connect(func() -> void: get_tree().quit())
	_main.add_child(q)
	var ver := UIStyle.label(tr("Phiên bản %s") % str(ProjectSettings.get_setting("application/config/version", "")), 15, UIStyle.MUTED)
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = 98
	ver.offset_top = -44
	_ui.add_child(ver)

	_confirm = PanelContainer.new()
	_confirm.add_theme_stylebox_override("panel", SettingsPanel.style())
	_confirm.position = Vector2(96, 310)
	_slot_box = VBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 10)
	_confirm.add_child(_slot_box)
	_confirm.visible = false
	_ui.add_child(_confirm)

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_settings.visible = false
		_main.visible = true)
	# Bảng cài đặt cao gần hết màn hình: đặt giữa màn để không lòi xuống đáy.
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(holder)
	holder.add_child(_settings)
	_settings.visibility_changed.connect(func() -> void:
		for c: CanvasItem in [title, line, sub]:
			c.visible = not _settings.visible)


## Mục menu chính: chữ lớn canh trái, vạch đồng hiện khi rê chuột.
func _item(text: String) -> Button:
	var b := UIStyle.button(text, 26)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for k: String in ["normal", "hover", "pressed", "focus"]:
		var on := k == "hover" or k == "pressed"
		var sb := UIStyle.box(Color(UIStyle.HOVER, 0.85) if on else Color(0, 0, 0, 0), UIStyle.BRASS, 0, 12.0, 3)
		sb.border_width_left = 3 if on else 0
		sb.content_margin_left = 20.0 if on else 16.0
		b.add_theme_stylebox_override(k, sb)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _main != null and not _main.visible:
		if _settings.visible:
			Settings.save_settings()
			_settings.closed.emit()
		else:
			_armed_delete = -1
			_confirm.visible = false
			_main.visible = true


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
	_show_loading()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().change_scene_to_file("res://main.tscn")


func _show_loading() -> void:
	var cover := ColorRect.new()
	cover.color = Color(0.03, 0.07, 0.11)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(cover)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	cover.add_child(box)
	for l: Label in [UIStyle.title("GIÓ MẶN", 46), SettingsPanel.label(tr("Đang dựng biển đảo…"), 22, UIStyle.BONE)]:   # no-tr
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)


func _process(delta: float) -> void:
	if _cam == null:
		return
	_t += delta
	var a := _t * 0.06
	var target := Vector3(0, 9, 0)
	_cam.position = Vector3(sin(a) * 70.0, 14.0 + sin(_t * 0.2) * 3.0, cos(a) * 70.0)
	_cam.look_at(target)
	_ocean.follow(_cam.global_position, [])
	var p := Vector3.ZERO
	_ship.position.y = Waves.height(p.x, p.z) * 0.8
	_ship.rotation.x = sin(_t * 0.7) * 0.03
	_ship.rotation.z = sin(_t * 0.5) * 0.05
