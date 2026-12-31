class_name Cutscene
extends Node
## U10 / U11: cảnh phim ngắn sau khi thắng áp mạn (địch đầu hàng) và sau mỗi lựa chọn chiến lợi phẩm;
## thêm cảnh bước xuống / lên thang hầm (hatch).
## Trong lúc diễn (và lúc bảng chọn đang mở) cả cây cảnh tạm dừng: không gì làm hại được người chơi.
## Diễn viên là các Human dựng riêng; người thật trên hai tàu tạm ẩn.

var world: Node
var enabled := true
var state := ""          # "" | "surrender" | "menu" | tên lựa chọn đang diễn


const ARM_DELAY := 0.9      # bảng chọn hiện được chừng này mới nhận bấm
const SKIP_AFTER := 0.6      # cảnh chạy được chừng này mới bỏ qua được (khỏi lỡ tay lúc đang đánh)
const BAR := 0.11            # bề cao mỗi dải đen (phần màn hình)
const LENGTH := {"surrender": 5.0, "repair": 5.2, "loot": 5.2, "quiet": 5.2, "fleet": 5.8,
	"hook": 4.6, "hooked": 4.4, "escape": 3.0}
const SHORT := ["hook", "hooked", "escape"]      # AT3: cảnh ngắn chen giữa trận, xong thì chơi tiếp ngay

var last_info: Dictionary = {}   # phần thưởng của lần chọn gần nhất (kịch bản thử đọc)
var _busy := false           # từ lúc thắng trận tới hết cảnh lựa chọn
var _t := 0.0
var _ship: Ship              # tàu mình
var _foe: Ship               # tàu vừa chiếm
var _side := 1.0             # tàu địch nằm phía nào (+x / -x cục bộ)
var _stage: Node3D           # diễn viên và đạo cụ, dọn sau mỗi cảnh
var _cam: Camera3D
var _old_cam: Camera3D
var _cam_from := Vector3.ZERO
var _cam_to := Vector3.ZERO
var _look := Vector3.ZERO
var _hidden: Array = []      # người thật đang tạm ẩn
var _ui: CanvasLayer
var _bars: Control
var _caption: Label
var _hint: Label
var _fade: ColorRect
var _tick: Callable = Callable()
var _done: Callable = Callable()      # việc phải làm khi cảnh ngắn hết hoặc bị bỏ qua
var _shot := Vector2(0.0, -1.0)       # cú máy đang chạy: (lúc bắt đầu, dài bao lâu); dài < 0 = cả cảnh là một cú máy
var _sfx_mode := Node.PROCESS_MODE_INHERIT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if _busy:
		get_tree().paused = false
		Sfx.process_mode = _sfx_mode


## Đang giữ trận (world._process không được tự chọn hộ "vá tàu").
func holding() -> bool:
	return _busy


## Vừa thắng áp mạn (phần thưởng đã cộng): diễn cảnh đầu hàng rồi mới mở bảng chọn.
func after_surrender() -> void:
	if not enabled:
		world.hud.open_plunder()
		return
	_busy = true
	_start.call_deferred()


func _start() -> void:
	var boarding: Dictionary = world.get("_boarding")
	var e: Ship = boarding.get("enemy")
	_ship = world.player_ship
	if bool(world.get("_dead")) or not is_instance_valid(e) or e.sinking or not is_instance_valid(_ship) or _ship.sinking:
		_busy = false
		world.hud.open_plunder()
		return
	_foe = e
	_side = float(boarding["side"])
	_open_scene()
	_play("surrender")


## Dừng trận, dựng máy quay và dải đen, tạm ẩn người thật.
func _open_scene() -> void:
	for a: StringName in InputMap.get_actions():
		Input.action_release(a)
	world.hud.close_modal()
	Engine.time_scale = world.test_speed
	_sfx_mode = Sfx.process_mode
	Sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_old_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.far = 20000.0
	add_child(_cam)
	_build_ui()
	_hide_people()


func _play(kind: String) -> void:
	_clear_stage()
	_stage = Node3D.new()
	add_child(_stage)
	state = kind
	_t = 0.0
	_tick = Callable()
	_shot = Vector2(0.0, -1.0)
	_cam.current = true
	world.hud.visible = false
	_bars.visible = true
	_hint.visible = true
	_fade.color.a = 1.0
	if not bool(world.get("_testing")):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	match kind:
		"surrender":
			_scene_surrender()
		"repair", "loot":
			_scene_carry(kind)
		"quiet":
			_scene_release()
		"fleet":
			_scene_fleet()
		"hook":
			_scene_hook(false)
		"hooked":
			_scene_hook(true)
		"escape":
			_scene_escape()
	_place_camera(0.0)


## Chen một cảnh ngắn (SHORT) vào giữa trận. false = không diễn được, chỗ gọi tự làm tiếp; diễn được thì done chạy lúc hết cảnh.
func play_scene(kind: String, foe: Ship, side: float, done := Callable()) -> bool:
	var mine: Ship = world.player_ship
	if not enabled or _busy or get_tree().paused or bool(world.get("_dead")) or not is_instance_valid(foe) or foe.sinking \
			or not is_instance_valid(mine) or mine.sinking:
		return false
	_busy = true
	_ship = mine
	_foe = foe
	_side = side
	_done = done
	_open_scene()
	_play(kind)
	return true


func _end_short() -> void:
	state = ""
	_busy = false
	_close_scene()
	var after := _done
	_done = Callable()
	if after.is_valid():
		after.call()


## Hết cảnh (hoặc bị bỏ qua).
func _finish() -> void:
	if state in SHORT:
		_end_short()
	elif state == "surrender":
		_open_menu()
	else:
		_end()


func _open_menu() -> void:
	state = "menu"
	_t = 0.0
	_bars.visible = false
	_hint.visible = false
	_fade.color.a = 0.0
	if _tick.is_valid():
		_tick.call(LENGTH["surrender"])
	world.hud.visible = true
	var overlay: Control = world.hud.get("_overlay")
	overlay.visible = false
	world.hud.open_plunder()
	var prompt: Control = world.hud.get("_prompt")
	prompt.visible = false
	var panel: Control = world.hud.get("_plunder")
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_arm(false)
	if not bool(world.get("_testing")):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Khoá / mở các nút; nút hạm đội đã đầy thì vẫn khoá (hud.open_plunder đặt).
func _arm(on: bool) -> void:
	var panel: Control = world.hud.get("_plunder")
	var fleet_btn: Button = world.hud.get("_plunder_fleet")
	for b: Button in panel.find_children("*", "Button", true, false):
		b.disabled = not on or (b == fleet_btn and not Fleet.has_room())


## world.plunder_choose gọi sau khi đã cộng phần thưởng (đúng một lần).
func chose(kind: String, info: Dictionary) -> void:
	if state != "menu":
		return
	last_info = info
	_arm(true)
	var overlay: Control = world.hud.get("_overlay")
	overlay.visible = true
	if not is_instance_valid(_foe) or not is_instance_valid(_ship):
		_end()
		return
	_play(kind if LENGTH.has(kind) else "repair")


func _end() -> void:
	var sent := state == "fleet" and bool(last_info.get("sent", false))
	state = ""
	_busy = false
	_close_scene()
	var boarding: Dictionary = world.get("_boarding")
	if not boarding.is_empty():
		boarding["to_fleet"] = sent
		world.call("_enter_sail")
		world.call("_end_boarding", true)


## Dọn diễn viên / máy quay / dải đen, trả lại điều khiển.
func _close_scene() -> void:
	_clear_stage()
	for n: Variant in _hidden:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	_hidden.clear()
	_cam.queue_free()
	_cam = null
	_ui.queue_free()
	_ui = null
	if is_instance_valid(_old_cam):
		_old_cam.current = true
	world.hud.visible = true
	var overlay: Control = world.hud.get("_overlay")
	overlay.visible = true
	var prompt: Control = world.hud.get("_prompt")
	prompt.visible = true
	get_tree().paused = false
	Sfx.process_mode = _sfx_mode
	for a: StringName in InputMap.get_actions():
		Input.action_release(a)


func _process(delta: float) -> void:
	if not _busy or state == "":
		return
	# Cảnh lên / xuống hầm ngắn: một khung bị khựng không được nuốt mất cả đoạn.
	_t += minf(delta, 0.1) if state == "hatch" else delta
	if state == "menu":
		var panel: Control = world.hud.get("_plunder")
		if _t >= ARM_DELAY and _t - delta < ARM_DELAY:
			_arm(true)
		panel.modulate.a = clampf(_t / 0.3, 0.0, 1.0)
		if world.hud.modal != "plunder":
			# Bảng bị đóng mà chưa chọn: coi như vá tàu (như cũ).
			world.call("plunder_choose", "repair")
			return
	Waves.time += delta
	if state == "hatch":
		_tick.call(_t)
		_cam.global_position = _cam_from
		_cam.look_at(_look)
		world.ocean.follow(_cam.global_position, [_hatch_ship])
		# Mờ ngắn lúc chuyển cảnh và lúc hết.
		var dim := maxf(1.0 - _t / 0.3, 1.0 - absf(_t - _cut) / 0.14)
		dim = maxf(dim, clampf((_t - _hatch_len + 0.3) / 0.3, 0.0, 1.0))
		_fade.color.a = clampf(dim, 0.0, 1.0)
		if _t >= _hatch_len:
			_end_hatch()
		return
	if _tick.is_valid() and state != "menu":
		_tick.call(_t)
	_place_camera(_t)
	var ships: Array = [_ship]
	if is_instance_valid(_foe):
		ships.append(_foe)
	world.ocean.follow(_cam.global_position, ships)
	if state == "menu":
		return
	var dur: float = LENGTH[state]
	_fade.color.a = maxf(1.0 - _t / 0.35, clampf((_t - dur + 0.35) / 0.35, 0.0, 1.0))
	if _t >= dur:
		_finish()


func _input(event: InputEvent) -> void:
	if not _busy:
		return
	var key := event as InputEventKey
	var skip := event.is_action_pressed("jump") or event.is_action_pressed("pause") \
		or (key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_SPACE, KEY_ESCAPE]) \
		or (state == "hatch" and event.is_action_pressed("interact"))
	if not skip:
		return
	get_viewport().set_input_as_handled()
	if state == "hatch":
		if _t >= 0.25:
			_end_hatch()
		return
	if state != "" and state != "menu" and _t >= SKIP_AFTER:
		_finish()


# ---------- Khung hình ----------

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)
	_bars = Control.new()
	_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_bars)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BAR
		bar.anchor_bottom = BAR if top else 1.0
		_bars.add_child(bar)
	_caption = _text(24, Color(1.0, 0.93, 0.72))
	_caption.anchor_top = 1.0 - BAR
	_caption.anchor_bottom = 1.0
	_caption.anchor_right = 1.0
	_bars.add_child(_caption)
	_hint = _text(15, Color(0.75, 0.73, 0.68))
	_hint.anchor_right = 0.98
	_hint.anchor_bottom = BAR
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.text = tr("[Space / Esc] bỏ qua")
	_bars.add_child(_hint)


func _text(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Đồng vàng bay lên khi đốt / vét tàu.
func _place_camera(t: float) -> void:
	var dur: float = LENGTH.get(state, LENGTH["surrender"])
	var k := 1.0 if state == "menu" else smoothstep(0.0, 1.0, t / dur if _shot.y < 0.0 else (t - _shot.x) / _shot.y)
	var pos := _cam_from.lerp(_cam_to, k)
	if state == "menu":
		pos += _ship.visual.global_transform.basis * Vector3(0, 0, sin(t * 0.25) * 0.8)
	_cam.global_position = pos
	_cam.look_at(_look)


## Đặt máy quay: nhìn vào điểm at (toàn cục), lệch off_a -> off_b theo trục tàu mình; vướng cột thì xoay né.
func _aim_camera(at: Vector3, off_a: Vector3, off_b: Vector3) -> void:
	var b := _ship.visual.global_transform.basis
	_look = at
	var turn := 0.0
	for deg: float in [0.0, 18.0, -18.0, 36.0, -36.0, 54.0, -54.0, 75.0, -75.0]:
		var a := deg_to_rad(deg)
		if _sight_clear(at, at + b * off_a.rotated(Vector3.UP, a)) and _sight_clear(at, at + b * off_b.rotated(Vector3.UP, a)):
			turn = a
			break
	_cam_from = at + b * off_a.rotated(Vector3.UP, turn)
	_cam_to = at + b * off_b.rotated(Vector3.UP, turn)


## Đặt máy quay đúng chỗ, không tự xoay né cột (cận mặt: xoay đi là mất mặt người).
func _fix_camera(at: Vector3, off_a: Vector3, off_b: Vector3) -> void:
	var b := _ship.visual.global_transform.basis
	_look = at
	_cam_from = at + b * off_a
	_cam_to = at + b * off_b


## Đường ngắm từ máy quay tới điểm nhìn không cắt cột buồm của hai tàu (và máy không chui vào cột).
func _sight_clear(look: Vector3, cam: Vector3) -> bool:
	var ships: Array = [_ship]
	if is_instance_valid(_foe):
		ships.append(_foe)
	for s: Ship in ships:
		var a := s.visual.to_local(look)
		var b := s.visual.to_local(cam)
		for m: Dictionary in s.mast_list:
			var c := Vector2(float(m.get("x", 0.0)), float(m.z))
			# Chỉ tính đoạn gần máy quay: cột đứng sau điểm nhìn là hậu cảnh.
			var near := Geometry2D.get_closest_point_to_segment(c, Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), 0.1), Vector2(b.x, b.z))
			if near.distance_to(c) < float(m.r) + 0.4:
				return false
	return true


func _hide_people() -> void:
	var steer: Variant = world.get("_helm_man")       # hình nhân đứng lái: để lại thì thành hai bản của mình
	if is_instance_valid(steer) and (steer as Node3D).visible:
		(steer as Node3D).visible = false
		_hidden.append(steer)
	var list: Array = (world.combatants as Array).duplicate()
	list.append(world.character)
	for c: Variant in list:
		if not is_instance_valid(c) or not (c as Node3D).visible:
			continue
		var s: Variant = (c as Node).get("ship")
		if c == world.character or s == _ship or s == _foe:
			(c as Node3D).visible = false
			_hidden.append(c)


func _clear_stage() -> void:
	if _stage != null:
		_stage.queue_free()
		_stage = null


# ---------- Diễn viên ----------

## Chỗ đứng trên boong tàu s (toạ độ cục bộ, đã né cột / đồ đạc), trả về toạ độ toàn cục.
var landed := 0               # số người mình rút về trong cảnh tha tàu (kịch bản thử đọc)


## Chỗ đáp và chỗ đứng cho người nhảy từ mạn side sang, gần z0 nhất (toạ độ thế giới): [chỗ đáp, [chỗ đứng...]].
## Đứng xa trước gần sau để người sau không đi xuyên người trước; đường thẳng từ chỗ đáp tới đó không băng qua ô thang,
## cột buồm hay đồ trên boong.
func _landing(s: Ship, side: float, z0: float, n: int) -> Array:
	var best: Array = [s.visual.to_global(Vector3(side * (ShipLayout.deck_half_width(s.prof, z0) - 0.6), ShipLayout.floor_y(s.prof, 0.0, z0), z0)), []]
	for i in 25:
		var za := z0 + ceilf(i * 0.5) * 0.35 * (1.0 if i % 2 == 0 else -1.0)
		var a := Vector2(side * (ShipLayout.deck_half_width(s.prof, za) - 0.6), za)
		var spots := _reach(s, a)
		var got: Array = []
		for one: Array in spots:
			if got.size() < n and got.all(func(p: Vector3) -> bool: return p.distance_to(one[1]) > 1.0):
				got.append(one[1])
		if got.size() > (best[1] as Array).size():
			best = [s.visual.to_global(Vector3(a.x, ShipLayout.floor_y(s.prof, a.x, za), za)), got.map(func(p: Vector3) -> Vector3: return s.visual.to_global(p))]
		if got.size() >= n:
			break
	return best


## Các chỗ trống trên boong đi thẳng tới được từ a: [[quãng đường, chỗ (cục bộ)]...], xa trước.
func _reach(s: Ship, a: Vector2) -> Array:
	var y := ShipLayout.floor_y(s.prof, a.x, a.y)
	var clear := func(q: Vector2) -> bool:
		var at := Vector3(q.x, ShipLayout.floor_y(s.prof, q.x, q.y), q.y)
		return absf(at.y - y) < 0.2 and not ShipLayout.in_hole(s.prof, q.x, q.y) and ShipLayout.is_clear(s.prof, s.obstacles, at)
	var spots: Array = []
	if not clear.call(a):
		return spots
	for iz in range(-11, 12):
		for ix in 8:
			var q := Vector2(a.x - signf(a.x) * ix * 0.55, a.y + iz * 0.5)
			var d := q.distance_to(a)
			if d < 0.9 or d > 5.5 or absf(q.x) > ShipLayout.deck_half_width(s.prof, q.y) - 0.45:
				continue
			var ok := true
			for k in range(1, int(d / 0.2) + 2):
				ok = ok and bool(clear.call(a.lerp(q, minf(k * 0.2 / d, 1.0))))
			if ok:
				spots.append([d, Vector3(q.x, ShipLayout.floor_y(s.prof, q.x, q.y), q.y)])
	spots.sort_custom(func(l: Array, r: Array) -> bool: return l[0] > r[0])
	return spots


func _deck(s: Ship, x: float, z: float) -> Vector3:
	var hw := ShipLayout.deck_half_width(s.prof, z)
	var at := Vector3(clampf(x, -hw + 0.3, hw - 0.3), 0, z)
	for o: Dictionary in s.obstacles:
		var off := Vector2(at.x - float(o.get("x", 0.0)), at.z - float(o.z))
		var need := float(o.r) + 0.4
		if off.length() < need:
			off = (off.normalized() if off.length() > 0.05 else Vector2(1, 0)) * need
			at.x = float(o.get("x", 0.0)) + off.x
			at.z = float(o.z) + off.y
	hw = ShipLayout.deck_half_width(s.prof, at.z)
	at.x = clampf(at.x, -hw + 0.3, hw - 0.3)
	at.y = ShipLayout.floor_y(s.prof, at.x, at.z)
	# Vật hình hộp (xuồng giữa boong, bệ pháo...) không nằm trong phép đẩy tròn ở trên.
	if not ShipLayout.is_clear(s.prof, s.obstacles, at):
		at = ShipLayout.free_near(s.prof, s.obstacles, at)
	return s.visual.to_global(at)


## z trên boong chính (gần giữa tàu) có khoảng trống rộng nhất quanh tim tàu: chỗ tụ người, không vướng cột.
func _clear_z(s: Ship) -> float:
	var best := ShipLayout.z_of(s.prof, 0.5)
	var bd := -1.0
	for i in 13:
		var tz := 0.34 + i * 0.025
		var z := ShipLayout.z_of(s.prof, tz)
		var d := 2.6
		for o: Dictionary in s.obstacles:
			d = minf(d, Vector2(float(o.get("x", 0.0)), float(o.z) - z).length() - float(o.r))
		d -= absf(tz - 0.5)
		if d > bd:
			bd = d
			best = z
	return best


func _actor(outfit: Variant, at: Vector3, face: Vector3, weapon := "none") -> Human:
	var h := Human.create(outfit, _stage.get_child_count())
	_stage.add_child(h)
	h.global_position = at
	_turn(h, face - at)
	h.set_weapon(weapon, true)
	h.play(Human.A_SWORD_IDLE if weapon == "sword" else Human.A_IDLE, 0.0)
	h.anim.seek(randf())
	return h


func _turn(h: Node3D, dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		h.global_rotation = Vector3(0, atan2(dir.x, dir.z), 0)


## Vị trí trên đường gấp khúc path sau khi đi được d mét; hết đường thì ở điểm cuối.
func _along(path: Array, d: float) -> Array:
	for i in path.size() - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var l := a.distance_to(b)
		if d <= l:
			return [a.lerp(b, d / maxf(l, 0.001)), b - a, false]
		d -= l
	return [path[path.size() - 1], (path[path.size() - 1] as Vector3) - (path[path.size() - 2] as Vector3), true]


func _walk(h: Human, path: Array, d: float, anim := Human.A_WALK, idle := Human.A_IDLE) -> bool:
	if d <= 0.0:
		return false
	var at := _along(path, d)
	h.global_position = at[0]
	if bool(at[2]):
		h.play(idle, 0.25)
		return true
	_turn(h, at[1])
	h.play(anim, 0.2)
	return false


func _crew_outfit(i: int) -> Variant:
	var list: Array = _ship.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.crew_id >= 0)
	return "sailor" if list.is_empty() else (list[i % list.size()] as Fighter).human.outfit


func _foe_outfit(i: int) -> Variant:
	var list: Array = _foe.crew.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	return Crew.outfit(_foe.faction, i * 31 + 5, _foe.nation) if list.is_empty() else (list[i % list.size()] as Fighter).human.outfit


# ---------- Các cảnh ----------

## Địch buông vũ khí, quỳ xuống; anh em mình vây quanh.
func _scene_surrender() -> void:
	_caption.text = tr("Địch buông vũ khí đầu hàng!")
	Sfx.shout("surrender", 0.0)
	var z0 := _clear_z(_foe)
	var hw := ShipLayout.deck_half_width(_foe.prof, z0)
	var mid := _deck(_foe, _side * hw * 0.1, z0)
	var foes: Array = []
	var blades: Array = []
	for i in 4:
		var at := _deck(_foe, _side * hw * (0.28 if i % 2 == 0 else 0.5), z0 + (i - 1.5) * 1.15)
		var h := _actor(_foe_outfit(i), at, at - _ship.right() * _side, "sword")
		foes.append(h)
		var blade := Weapons.build_melee(Weapons.random_melee(i))
		_stage.add_child(blade)
		blade.visible = false
		blades.append(blade)
	var crew: Array = []
	for i in 6:
		var z := z0 + (i - 1.5) * 1.15
		var from := _deck(_foe, -_side * (hw - 0.4), z0 + (i - 2.5) * 0.5)
		var to := _deck(_foe, -_side * hw * (0.3 if i % 2 == 0 else 0.48), z)
		if i >= 4:
			to = _deck(_foe, _side * hw * 0.2, z0 + (2.9 if i == 4 else -2.9))
		var h := _actor(Wardrobe.look() if i == 2 else _crew_outfit(i), from, mid, "sword")
		crew.append([h, [from, to], 0.1 * i, mid])
	_tick = func(t: float) -> void:
		for c: Array in crew:
			var h: Human = c[0]
			if _walk(h, c[1], (t - float(c[2])) * 1.9, Human.A_WALK, Human.A_SWORD_IDLE):
				_turn(h, (c[3] as Vector3) - h.global_position)
		for i in foes.size():
			var f: Human = foes[i]
			var drop := t - 1.3 - 0.25 * i
			if drop < 0.0:
				continue
			var blade: Node3D = blades[i]
			if not blade.visible:
				f.set_weapon("none", true)
				f.arms().lose(false, true)      # kiếm rơi xuống sàn (blade), vỏ để trống
				blade.visible = true
				Sfx.play("sword_clash", f.global_position, -12.0, 0.75)
			var fwd := f.global_basis.z
			var k := clampf(drop / 0.45, 0.0, 1.0)
			blade.global_position = f.global_position + fwd * (0.35 + 0.35 * k) + Vector3(0, lerpf(1.0, 0.05, k * k), 0)
			blade.rotation = Vector3(k * PI * 0.5, f.rotation.y + i, 0)
			if drop > 0.4 and f.current() != "Fixing_Kneeling":
				# Quỳ gối (dáng quỳ sửa đồ, chạy thật chậm), cúi đầu chịu trói.
				f.play("Fixing_Kneeling", 0.3, 0.12)
				f.anim.seek(2.2)
	_aim_camera(mid + Vector3(0, 0.85, 0), Vector3(-_side * 3.7, 2.7, -3.3), Vector3(-_side * 2.7, 1.9, -2.4))


## AT3.2. Áp mạn: người đứng lan can quăng móc sang tàu kia (móc và dây là của chính trận này, scripts/grapple.gd), rồi:
##  - mình quăng: mình rời bánh lái, rút kiếm, anh em vung kiếm hét theo;
##  - bị quăng: quay sang thuyền trưởng địch đang quát tháo, mắt nheo lại.
func _scene_hook(by_foe: bool) -> void:
	const CUT := 2.0
	var from := _foe if by_foe else _ship
	var to := _ship if by_foe else _foe
	_caption.text = tr("Địch quăng móc sang tàu mình!") if by_foe else tr("Quăng móc!")
	var g := (world.get("_boarding") as Dictionary).get("grapple") as Grapple
	var throwers: Array = []
	var mid_a := Vector3.ZERO
	var mid_b := Vector3.ZERO
	if g != null:
		g.process_mode = Node.PROCESS_MODE_ALWAYS
		for i in g._hooks.size():
			var hk: Dictionary = g._hooks[i]
			var a: Vector3 = hk.a
			mid_a += from.visual.to_global(a) / g._hooks.size()
			mid_b += to.visual.to_global(hk.b) / g._hooks.size()
			var at := _deck(from, a.x - signf(a.x) * 0.55, a.z)
			var h := _actor(_foe_outfit(i) if by_foe else _crew_outfit(i), at, to.visual.to_global(hk.b))
			throwers.append([h, float(hk.delay)])
	else:
		mid_a = from.global_position + Vector3.UP * 3.0
		mid_b = to.global_position + Vector3.UP * 3.0
	var rail := mid_b if by_foe else mid_a
	_aim_camera(rail + Vector3(0, 0.6, 0) + (mid_a - rail).limit_length(4.0) + (mid_b - rail).limit_length(4.0),
		Vector3(-_side * 8.0, 3.4, 5.5), Vector3(-_side * 7.0, 2.8, 3.5))
	_shot = Vector2(0.0, CUT)
	var cast := {}
	_tick = func(t: float) -> void:
		if g != null and is_instance_valid(g):
			g.t = maxf(g.t, t)
		for c: Array in throwers:
			if t >= float(c[1]) and not cast.has(c[0]):
				cast[c[0]] = true
				(c[0] as Human).restart("u2/OverhandThrow", 0.1, 1.3)
		if t >= CUT and not cast.has("cut"):
			cast["cut"] = true
			_shot = Vector2(CUT, LENGTH[state] - CUT)
			if by_foe:
				for c: Array in throwers:
					(c[0] as Human).visible = false      # người quăng móc đứng ngay lan can, che mất mặt thuyền trưởng
				_shot_captain(cast)
			else:
				_shot_draw(cast)
		if cast.has("act"):
			(cast["act"] as Callable).call(t - CUT)


## Mình buông bánh lái, quay sang tàu địch, rút kiếm; anh em phía sau vung kiếm hét.
func _shot_draw(cast: Dictionary) -> void:
	_caption.text = tr("Anh em! Theo ta sang!")
	var p: Dictionary = _ship.prof
	var stand := ShipLayout.wheel_stand(p)
	var at := _ship.visual.to_global(stand)
	var fore := -signf(ShipLayout.helm_pos(p).z)
	var me := _actor(Wardrobe.look(), at, at + _ship.visual.global_basis.z * fore)
	me.set_arms(Game.melee, Game.gun)
	me.play(Human.A_DRIVE, 0.0)
	var mates: Array = []
	for i in 5:
		var q := _deck(_ship, stand.x - _side * (1.2 + 0.5 * (i % 2)), stand.z + fore * (float(i) - 1.6) * 1.05)
		if q.distance_to(at) < 0.9 or mates.any(func(m: Human) -> bool: return m.global_position.distance_to(q) < 0.8):
			continue
		mates.append(_actor(_crew_outfit(i), q, q + _ship.right() * _side, "sword"))
	# Bước khỏi bánh lái về phía tàu địch rồi mới rút kiếm: máy quay đứng trước mặt, không bị bánh lái che.
	var out := _deck(_ship, stand.x + _side * 1.15, stand.z - fore * 0.35)
	_fix_camera(out + Vector3(0, 1.3, 0), Vector3(_side * 3.3, 0.35, fore * 0.9), Vector3(_side * 2.5, 0.12, fore * 0.55))
	cast["act"] = func(t: float) -> void:
		me.global_position = at.lerp(out, smoothstep(0.3, 0.95, t))
		if t > 0.35:
			var want := atan2(_ship.right().x * _side, _ship.right().z * _side)
			me.global_rotation = Vector3(0, lerp_angle(me.global_rotation.y, want, 0.12), 0)
			if not cast.has("draw"):
				cast["draw"] = true
				me.play(Human.A_SWORD_IDLE, 0.3)
				me.set_weapon("sword")
				Sfx.play("sword_draw", me.global_position)
		if t > 1.15 and not cast.has("yell"):
			cast["yell"] = true
			me.restart(Human.A_SWORD_A, 0.15)
			me.set_talking(true)
			Sfx.play("cheer")
			for i in mates.size():
				(mates[i] as Human).restart([Human.A_SWORD_A, Human.A_SWORD_B][i % 2], 0.15, 0.85 + 0.08 * i)
				(mates[i] as Human).set_talking(true)


## Cận mặt thuyền trưởng địch.
func _shot_captain(cast: Dictionary) -> void:
	_caption.text = tr("“Kéo nó lại đây! Không để thằng nào sống!”")
	var p: Dictionary = _foe.prof
	var face := signf(_foe.to_local(_ship.global_position).x)
	var z := ShipLayout.z_of(p, 0.5)
	var at := _deck(_foe, face * (ShipLayout.deck_half_width(p, z) - 0.9), z)
	var cap := _actor(Crew.captain_outfit(_foe.faction, int(_foe.get_instance_id() % 97), _foe.nation), at, at - _ship.right() * _side, "sword")
	var mates: Array = []
	for i in 3:
		var q := _deck(_foe, face * (ShipLayout.deck_half_width(p, z) - 2.4), z + (i - 1) * 1.5)
		if q.distance_to(at) > 1.2:
			mates.append(_actor(_foe_outfit(i), q, q - _ship.right() * _side, "sword"))
	cap.play("Idle_Talking", 0.0, 1.25)
	cap.set_talking(true)
	cap.glare(0.42)
	_fix_camera(at + Vector3(0, 1.56, 0), Vector3(-_side * 2.0, -0.1, 0.45), Vector3(-_side * 1.15, -0.06, 0.2))
	Sfx.play("alert", at)
	cast["act"] = func(t: float) -> void:
		if t > 0.8 and not cast.has("yell"):
			cast["yell"] = true
			for m: Human in mates:
				m.restart(Human.A_SWORD_A, 0.2, 0.9)


## AT3.1. Hết một phút mà còn trên tàu địch: chạy ra mạn, phóng về tàu mình, sau lưng kho thuốc súng bắt đầu nổ.
func _scene_escape() -> void:
	_caption.text = tr("Kho thuốc súng bén lửa! Nhảy!")
	var fp: Dictionary = _foe.prof
	var mp: Dictionary = _ship.prof
	var z := _ship.visual.to_local(_foe.visual.global_position).z * 0.5
	var fl := _foe.visual.to_local(_ship.visual.to_global(Vector3(0, 0, z)))
	var face := signf(fl.x)
	var fz := clampf(fl.z, ShipLayout.z_of(fp, 0.35), ShipLayout.z_of(fp, 0.65)) if ShipLayout.z_of(fp, 0.35) < ShipLayout.z_of(fp, 0.65) else clampf(fl.z, ShipLayout.z_of(fp, 0.65), ShipLayout.z_of(fp, 0.35))
	var fhw := ShipLayout.deck_half_width(fp, fz)
	var run := _deck(_foe, face * maxf(fhw - 3.6, 0.2), fz)
	var tt := ShipLayout.t_of(fp, fz)
	var rail := _foe.visual.to_global(Vector3(face * (fhw + 0.1), ShipBuilder.deck_y(fp, tt) + float(fp.bul), fz))
	var mz := _ship.visual.to_local(rail).z
	var land := _deck(_ship, _side * (ShipLayout.deck_half_width(mp, mz) - 1.1), mz)
	var me := _actor(Wardrobe.look(), run, rail)
	me.set_arms(Game.melee, Game.gun)
	var st := {}
	_aim_camera((rail + land) * 0.5 + Vector3(0, 1.0, 0), Vector3(-_side * 5.5, 2.4, 6.5), Vector3(-_side * 4.6, 1.8, 5.2))
	_tick = func(t: float) -> void:
		if t < 0.75:
			me.global_position = run.lerp(Vector3(rail.x, run.y, rail.z), t / 0.75 * 0.86)
			_turn(me, rail - run)
			me.play(Human.A_SPRINT, 0.1)
		elif t < 1.0:
			var a := run.lerp(Vector3(rail.x, run.y, rail.z), 0.86)
			me.global_position = a.lerp(rail, smoothstep(0.75, 1.0, t))
			me.play(Human.A_NINJA_JUMP, 0.1)
		elif t < 1.95:
			var k := (t - 1.0) / 0.95
			var at := rail.lerp(land, k)
			at.y += sin(k * PI) * 1.5
			me.global_position = at
			_turn(me, land - rail)
			me.play(Human.A_NINJA_AIR, 0.15)
		else:
			me.global_position = land
			if not st.has("land"):
				st["land"] = true
				me.restart(Human.A_NINJA_LAND, 0.08)
				Sfx.play("jump_land", land)
		if t > 1.25 and not st.has("boom"):
			st["boom"] = true
			var c := _foe.visual.to_global(Vector3(0, ShipBuilder.deck_y(fp, 0.5) + 0.4, ShipLayout.z_of(fp, 0.5)))
			FX.explosion(_stage, c, 1.2)
			Sfx.play("cannon_big", c, 5.0)


## Hàng (hoặc gỗ vá tàu) đã sang tàu mình: anh em khiêng từ đống đổ bộ ra chỗ xếp, ngay trên boong tàu mình.
## Đi thành vòng (lượt đi vác hàng, lượt về tay không trên làn bên) nên không ai chen vào ai.
func _scene_carry(kind: String) -> void:
	var lane := _carry_lane(_ship)
	var x: float = lane.x
	var z0: float = lane.y
	var z1: float = lane.z
	var inward: float = -signf(x) * LANE_W
	var spot := func(px: float, z: float) -> Vector3:
		return _ship.visual.to_global(Vector3(px, ShipLayout.floor_y(_ship.prof, px, z), z))
	var up := Vector3(0, 0.95, 0)
	# Hai đống ở hai đầu làn: đống vừa đưa về và đống đang xếp.
	for end: float in [z0, z1]:
		for i in (5 if end == z0 else 3):
			var off := Vector3((i % 2) * 0.5 - 0.25, 0.42 * (i / 4), 0.0)
			_cargo(_stage, kind, i).global_position = spot.call(x, end) + _ship.visual.global_basis * off
	var path: Array = [spot.call(x, z0 + 0.9), spot.call(x, z1 - 0.9), spot.call(x + inward, z1 - 0.9), spot.call(x + inward, z0 + 0.9)]
	path.append(path[0])
	var out_len: float = (path[0] as Vector3).distance_to(path[1])
	var total := 0.0
	for i in path.size() - 1:
		total += (path[i] as Vector3).distance_to(path[i + 1])
	var porters: Array = []
	var n := clampi(int(total / 1.6), 2, 5)
	for i in n:
		var h := _actor(_crew_outfit(i), path[0], path[1])
		var load := _cargo(h, kind, i)
		load.position = Vector3(0, 1.0, 0.42)
		porters.append([h, load, total * i / n])
	_tick = func(t: float) -> void:
		for c: Array in porters:
			var d := fposmod(float(c[2]) + t * 1.1, total)
			var carrying := d < out_len
			(c[1] as Node3D).visible = carrying
			_walk(c[0], path, maxf(d, 0.01), "u2/Walk_Carry" if carrying else Human.A_WALK)
	_tick.call(0.0)
	if kind == "repair":
		_caption.text = tr("Gỗ lấy được đã ở trên tàu mình: anh em chất gỗ vá thân tàu.")
	else:
		_caption.text = tr("Chất hàng xuống: thêm %s vàng.") % HUD.fmt(int(last_info.get("extra", 0)))
		Sfx.play("coin")
	_aim_camera(spot.call(x + inward * 0.5, (z0 + z1) * 0.5) + up * 0.7,
		Vector3(signf(inward) * 3.6, 2.9, 3.6), Vector3(signf(inward) * 3.2, 2.4, 2.6))


const LANE_W := 0.8      # cách nhau giữa làn đi và làn về


## Dải boong trống dọc tàu dài nhất (đủ hai làn) để khiêng hàng: (x làn đi, z đầu, z cuối).
func _carry_lane(s: Ship) -> Vector3:
	var p: Dictionary = s.prof
	var best := Vector3(0.0, _clear_z(s) - 1.5, _clear_z(s) + 1.5)
	var score := -1.0
	var hw := ShipLayout.deck_half_width(p, ShipLayout.z_of(p, 0.5))
	for k: float in [-0.75, -0.6, -0.45, 0.45, 0.6, 0.75]:
		var x := hw * k * _side
		var start := NAN
		var z := ShipLayout.z_of(p, 0.32)
		while z <= ShipLayout.z_of(p, 0.64):
			var free := true
			for px: float in [x, x - signf(x) * LANE_W]:
				var at := Vector3(px, ShipLayout.floor_y(p, px, z), z)
				free = free and absf(px) < ShipLayout.deck_half_width(p, z) - 0.35 and ShipLayout.is_clear(p, s.obstacles, at)
			if not free:
				start = NAN
			else:
				if is_nan(start):
					start = z
				# Ưu tiên làn phía xa tàu địch (k < 0), dài quá 6 m thì không cần hơn.
				var sc := minf(z - start, 6.0) - (0.5 if k > 0.0 else 0.0)
				if sc > score:
					score = sc
					best = Vector3(x, maxf(start, z - 6.0), z)
			z += 0.25
	return best


## Một món hàng: bó ván (vá tàu) hoặc thùng / hòm.
func _cargo(parent: Node3D, kind: String, i: int) -> Node3D:
	var load := Node3D.new()
	parent.add_child(load)
	if kind == "repair":
		for k in 3:
			_box(load, Vector3((k - 1) * 0.17, 0.12 + 0.03 * (k % 2), 0.0), Vector3(0.14, 0.09, 1.5), Color(0.55, 0.38, 0.20), Basis(Vector3.UP, PI * 0.5))
	else:
		var item := TownKit.wrap("crate" if i % 2 == 0 else "barrel")
		item.scale = Vector3.ONE * 0.55
		load.add_child(item)
	return load


## AQ2: tha tàu hoàng gia. Người mình rút về tàu mình, thuỷ thủ địch đứng dậy, sĩ quan của họ nghe lời nhắn.
func _scene_release() -> void:
	_caption.text = tr("“Về nói với vua %s là ta đã để cả tàu các ngươi sống.”") % Nations.name_of(_foe.nation)
	var zf := ShipLayout.z_of(_foe.prof, 0.55)
	var zs := ShipLayout.z_of(_ship.prof, 0.55)
	var rail_f := _foe.visual.to_global(ShipLayout.gangway(_foe.prof, -_side))
	var rail_s := _ship.visual.to_global(ShipLayout.gangway(_ship.prof, _side))
	var up := Vector3(0, 0.95, 0)
	var out := _ship.right() * _side
	var men: Array = []
	var land := _landing(_ship, _side, zs, 4)
	var goals: Array = land[1]
	var down: Vector3 = land[0]
	# Trèo qua lan can ngang chỗ đáp, không phải ngang giữa tàu: ở đó có thể là miệng hầm.
	rail_s = down + out * 0.6
	rail_f += _ship.visual.global_basis.z * _ship.visual.global_basis.z.dot(rail_s - rail_f) * 0.6
	for i in goals.size():
		var start := _deck(_foe, -_side * 0.3 * i, zf + (i - 2) * 0.9)
		var goal: Vector3 = goals[i]
		var h := _actor(Wardrobe.look() if i == goals.size() - 1 else _crew_outfit(i), start, rail_f)
		men.append([h, [start, rail_f + out * 0.6, rail_f + up, rail_s + up, down, goal], 0.6 * i])     # cách nhau đủ một người lúc trèo qua lan can
	# Thuỷ thủ được tha đứng dọc mạn phía mình, chừa lối cho người mình rút.
	landed = men.size()
	var foes: Array = []
	var hwf := ShipLayout.deck_half_width(_foe.prof, zf)
	for i in 5:
		var z := zf + [2.3, 3.4, -2.3, -3.4, 4.5][i] as float
		var at := _deck(_foe, -_side * (hwf - (0.75 if i % 2 == 0 else 1.3)), z)
		var officer := i == 0
		var h := _actor(Crew.captain_outfit("navy", 5, _foe.nation) if officer else _foe_outfit(i), at, at - out)
		h.play("Fixing_Kneeling", 0.0, 0.12)
		h.anim.seek(2.2)
		foes.append([h, 0.8 + 0.35 * i, officer])
	_tick = func(t: float) -> void:
		for c: Array in men:
			var h: Human = c[0]
			if _walk(h, c[1], (t - float(c[2])) * 3.0, Human.A_JOG):
				_turn(h, out)
		for f: Array in foes:
			if t > float(f[1]):
				(f[0] as Human).play(Human.A_TALK if bool(f[2]) and t > 2.6 else Human.A_IDLE, 0.7)
	_aim_camera(rail_s - out * 0.4 + up, Vector3(-_side * 3.0, 1.2, -2.8), Vector3(-_side * 3.5, 1.7, -3.3))


## Trao mũ thuyền trưởng cho một thuỷ thủ: người đó cầm tàu vừa chiếm về hạm đội.
func _scene_fleet() -> void:
	var sent := bool(last_info.get("sent", false))
	var z0 := _clear_z(_foe)
	var ship_name := tr(str(Game.SHIPS[clampi(int(last_info.get("tier", 0)), 0, Game.SHIPS.size() - 1)]["name"]))
	_caption.text = tr("Bạn đội mũ, trao quyền cho một thuỷ thủ: thuyền trưởng mới đưa %s về hạm đội.") % ship_name if sent else tr("Hạm đội đã đủ tàu, đành bỏ lại.")
	var at := _deck(_foe, 0.0, z0)
	var fwd := _ship.forward()
	var lead_at := at + fwd * 0.95
	var outfit: Dictionary = Human.resolve_outfit(_crew_outfit(0), 3)
	outfit["hat"] = "none"
	var chosen := _actor(outfit, at, lead_at)
	var lead := _actor(Wardrobe.look(), lead_at, at)
	var others: Array = []
	for i in 6:
		# Đứng vòng phía sau (bên kia so với máy quay), không chắn cảnh trao mũ.
		var w := at + _ship.right() * _side * (1.35 + 0.35 * (i % 2)) + fwd * ((i - 2.5) * 0.7 + 0.4)
		var l := _foe.visual.to_local(w)
		var p := _deck(_foe, l.x, l.z)
		others.append(_actor(_crew_outfit(i + 1), p, at))
	var hat := Node3D.new()
	_stage.add_child(hat)
	var mu := HumanBody.mu_roi("ba_goc", HumanOutfit.may("player", 0, false))
	mu.position = Vector3(0, -0.15, -0.02)      # gốc lưới mũ ở khớp đầu người đội; `worn` bên dưới là khớp đầu + (0, 0,15, 0,02)
	hat.add_child(mu)
	var head := func() -> Vector3:
		var sk := chosen.skeleton
		return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("DEF-head")).origin
	chosen.play(Human.A_CROUCH_IDLE, 0.0)
	lead.set_upper("u2/Walk_Carry")
	_tick = func(t: float) -> void:
		var on := smoothstep(1.2, 2.6, t)
		var held: Vector3 = lead.global_position + lead.global_basis.z * 0.42 + Vector3(0, 1.22, 0)
		var worn: Vector3 = head.call() + Vector3(0, 0.15, 0) + chosen.global_basis.z * 0.02
		hat.global_position = held.lerp(worn, on) + Vector3(0, sin(on * PI) * 0.35, 0)
		hat.global_rotation = Vector3(0, lerp_angle(lead.global_rotation.y, chosen.global_rotation.y, on), 0)
		if on < 1.0:
			lead.set_upper("u2/Walk_Carry")
		else:
			lead.set_upper("")
			lead.play(Human.A_IDLE, 0.3)
		if t > 3.0:
			chosen.play(Human.A_IDLE, 0.6)
		if t > 3.5:
			for i in others.size():
				var h: Human = others[i]
				if fmod(t + i * 0.23, 1.3) < 0.8:
					h.play(Human.A_JUMP_START, 0.2)
				else:
					h.play(Human.A_IDLE, 0.2)
	if sent:
		Sfx.play("coin")
	_aim_camera(at + fwd * 0.45 + Vector3(0, 1.15, 0), Vector3(-_side * 3.8, 1.5, -0.6), Vector3(-_side * 2.9, 0.9, -0.3))


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, basis_: Basis) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = Human.flat(color, 0.85)
	parent.add_child(mi)
	if parent == _stage:
		mi.global_transform = Transform3D(basis_, at)
	else:
		mi.transform = Transform3D(basis_, at)
	return mi


# ---------- Lên / xuống hầm ----------

const STEP_T := 0.31           # một bước chân (chậm rãi)
const STEP_MOVE := 0.82        # phần của bước để đưa chân, còn lại trụ lại một nhịp
const LOOK_T := 0.6            # tới nơi đứng lại nhìn quanh

var _hatch_ship: Ship
var _hatch_down := true
var _hatch_len := 5.0
var _cut := 2.0                # lúc chuyển từ góc máy đầu sang góc sau
var stair_hero: Human          # diễn viên trên thang (kịch bản thử đọc)
var stair_pose: StairPose
var stair_plants: Array = []   # chỗ đặt chân (toạ độ cục bộ tàu), theo thứ tự bước


## [F] ở miệng hầm: người chơi bước từng bậc xuống / lên, xong
## đứng ở đầu bên kia. F / Space / Esc bỏ qua.
func hatch(s: Ship, down: bool) -> void:
	if _busy or not is_instance_valid(s):
		return
	_hatch_ship = s
	_hatch_down = down
	if not enabled:
		_hatch_arrive()
		return
	_busy = true
	for a: StringName in InputMap.get_actions():
		Input.action_release(a)
	Engine.time_scale = world.test_speed
	_sfx_mode = Sfx.process_mode
	Sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_old_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.near = 0.1
	_cam.far = 20000.0
	add_child(_cam)
	_build_ui()
	_clear_stage()
	_stage = Node3D.new()
	add_child(_stage)
	state = "hatch"
	_t = 0.0
	world.hud.visible = false
	_fade.color.a = 1.0
	_hint.text = tr("[F / Space / Esc] bỏ qua")
	_scene_hatch()
	_tick.call(0.0)
	_cam.current = true


## Chỗ đặt chân lần lượt từ boong xuống hầm: hai điểm trên boong, từng mặt bậc, hai điểm trên sàn hầm.
## (Số bậc và cao độ khớp ShipBuilder._hold_stair.)
static func stair_steps(p: Dictionary) -> Array:
	var st: Dictionary = ShipLayout.stairs(p)[0]
	var dir := signf(float(st.z_bot) - float(st.z_top))
	var zt: float = st.z_top
	var zb: float = st.z_bot
	var xm := (float(st.x0) + float(st.x1)) * 0.5
	var upper := ShipBuilder.deck_y(p, ShipLayout.t_of(p, zt))
	var lower := ShipLayout.level_y(p, 1)
	var out: Array = []
	for off: float in [0.55, 0.15]:
		out.append(Vector3(xm, ShipLayout.floor_y(p, xm, zt - off * dir), zt - off * dir))
	for k in 13:
		var f := (k + 0.5) / 13.0
		out.append(Vector3(xm, lerpf(upper, lower, f) + 0.005, lerpf(zt, zb, f)))
	out.append(Vector3(xm, lower, zb + 0.22 * dir))
	out.append(Vector3(xm, lower, zb + 0.62 * dir))
	return out


## Người đứng quanh miệng hầm tạm ẩn (khỏi che ống kính), rồi dựng diễn viên bước trên thang.
func _scene_hatch() -> void:
	var s := _hatch_ship
	var p: Dictionary = s.prof
	var st: Dictionary = ShipLayout.stairs(p)[0]
	var dir := signf(float(st.z_bot) - float(st.z_top))
	var zt: float = st.z_top
	var zb: float = st.z_bot
	var xm := (float(st.x0) + float(st.x1)) * 0.5
	var yd := ShipLayout.floor_y(p, xm, zt)
	var yl := ShipLayout.level_y(p, 1)
	stair_plants = stair_steps(p)
	if not _hatch_down:
		stair_plants.reverse()
	var plants := stair_plants
	var last := plants.size() - 1
	var steps := last + 1              # thêm một bước thu chân cuối
	var face := dir if _hatch_down else -dir
	var list: Array = (world.combatants as Array).duplicate()
	list.append(world.character)
	var mid := Vector3(xm, yd, zt + dir * 1.0)
	for c: Variant in list:
		if not is_instance_valid(c) or not (c as Node3D).visible:
			continue
		if c == world.character or ((c as Node).get("ship") == s \
				and Vector2((c as Node3D).position.x - mid.x, (c as Node3D).position.z - mid.z).length() < 3.6):
			(c as Node3D).visible = false
			_hidden.append(c)
	var me: PlayerCharacter = world.character
	var h := _actor(me.human.outfit, s.visual.to_global(plants[0]), s.visual.to_global(plants[0] + Vector3(0, 0, face)))
	h.set_wounds(me.human.wounds())
	h.play(Human.A_IDLE, 0.0)
	var pose := StairPose.new()
	h.skeleton.add_child(pose)
	stair_hero = h
	stair_pose = pose
	var hold: Node3D = s.built.get("hold")
	if hold != null:
		hold.visible = true
	# Đi lệch tâm thang một chút về phía tay vịn (phía giữa tàu) cho tay với tới.
	var in_x := -signf(xm) if absf(xm) > 0.05 else -1.0
	var walk_x := xm + in_x * 0.14
	var rail_x: float = float(st.x0) + 0.03 if xm > 0.0 else float(st.x1) - 0.03
	var at := func(i: int) -> Vector3:
		var v: Vector3 = plants[clampi(i, 0, last)]
		return Vector3(walk_x, v.y, v.z)
	# Góc máy đổi khi người đã xuống / còn ở sâu chừng này dưới mặt boong.
	var cut_step := 0
	for i in steps:
		var deep: bool = yd - (at.call(i) as Vector3).y > 1.35
		if deep == _hatch_down:
			cut_step = i
			break
	_cut = cut_step * STEP_T
	_hatch_len = steps * STEP_T + LOOK_T
	var deck_cam := _hatch_deck_cam(s, Vector3(xm, yd + 0.45, zt + dir * 0.8), dir)
	# Góc dưới hầm: máy đứng yên (chỉ ngả theo người), chọn chỗ không bị cột chống / đồ đạc che.
	var seen: Array = []
	for i in steps + 1:
		var q: Vector3 = at.call(i)
		if (yd - q.y > 1.35) and i % 3 == 0 or i == (steps if _hatch_down else cut_step):
			seen.append(q)
	var hold_cam := _hatch_hold_cam(s, seen, xm, zb, dir, in_x)
	var sounded := [0]
	_tick = func(t: float) -> void:
		var i := clampi(int(t / STEP_T), 0, steps - 1)
		var u := clampf((t - i * STEP_T) / (STEP_T * STEP_MOVE), 0.0, 1.0)
		var e := smoothstep(0.0, 1.0, u)
		# Bước thứ i: chân i%2 rời chỗ cũ (plants[i-1]) tới plants[i+1]; chân kia trụ ở plants[i].
		var a: Vector3 = at.call(i - 1)
		var stay: Vector3 = at.call(i)
		var b: Vector3 = at.call(i + 1)
		var swing := a.lerp(b, e)
		if _hatch_down:
			swing.y = lerpf(a.y, b.y, e * e) + sin(u * PI) * 0.13
		else:
			swing.y = lerpf(a.y, b.y, 1.0 - (1.0 - e) * (1.0 - e)) + sin(u * PI) * 0.12
		if a.is_equal_approx(b):
			swing = b
		# Gốc người: đi giữa hai bàn chân; cao độ theo chân thấp (khỏi duỗi quá tầm).
		var root := a.lerp(stay, 0.5).lerp(stay.lerp(b, 0.5), e)
		root.y = lerpf(stay.y, b.y, e) if _hatch_down else lerpf(a.y, stay.y, e)
		if t >= steps * STEP_T:
			root = b
		h.global_position = s.visual.to_global(root)
		_turn(h, s.visual.global_basis.z * face)
		var arrived := clampf((t - steps * STEP_T) / LOOK_T, 0.0, 1.0)
		var sk := h.skeleton
		var leg := i % 2
		var side := Vector3(0.11, 0, 0)
		for k in 2:
			var plant: Vector3 = swing if k == leg else stay
			var off := s.visual.global_basis.x * face * (side.x if k == 0 else -side.x)
			pose.foot[k] = sk.to_local(s.visual.to_global(plant) + off)
		# Tay lần theo tay vịn khi đang ở trên thang.
		var hz := root.z + face * 0.22
		var f := (hz - zt) / (zb - zt)
		var on_rail := f > 0.22 and f < 0.98
		pose.hand_w = move_toward(pose.hand_w, 0.9 if on_rail else 0.0, 0.08)
		if on_rail:
			pose.hand = sk.to_local(s.visual.to_global(Vector3(rail_x, lerpf(ShipBuilder.deck_y(p, ShipLayout.t_of(p, zt)), yl, f) + 0.93, hz)))
		pose.lean = (0.07 if _hatch_down else 0.2) * (1.0 - arrived)
		pose.drop = lerpf(0.07 + 0.025 * sin(u * PI), 0.01, arrived)
		pose.head_pitch = lerpf(0.3 if _hatch_down else 0.02, 0.0, arrived)
		# Tới nơi thì ngoái nhìn quanh một cái.
		pose.head_yaw = sin(arrived * PI) * 0.75 * in_x * face
		# Tiếng chân mỗi lần đặt xuống.
		var landed := i + (1 if u >= 1.0 else 0)
		if landed > int(sounded[0]) and not a.is_equal_approx(b):
			sounded[0] = landed
			Sfx.play("ladder_step", s.visual.to_global(b), -3.0)
		# Máy quay: cảnh trên boong nhìn vào miệng hầm, cảnh dưới hầm ngang chếch; cả hai bám theo người.
		var on_deck := (t < _cut) == _hatch_down
		var body := root + Vector3(0, 1.1, 0)
		var from: Vector3
		var look: Vector3
		if on_deck:
			look = Vector3(xm, yd + 0.45, zt + dir * 0.8).lerp(body, 0.65)
			from = deck_cam.lerp(look, 0.08 * clampf(t / _hatch_len, 0.0, 1.0))
			_cam.fov = 50.0
		else:
			from = hold_cam
			look = body + Vector3(0, -0.02, 0)
			_cam.fov = 60.0
		_cam_from = s.visual.to_global(from)
		_cam_to = _cam_from
		_look = s.visual.to_global(look)


## Chỗ đặt máy dưới hầm: thử vài chỗ quanh chân thang, lấy chỗ nhìn thông nhất tới mọi điểm người sẽ đi qua.
func _hatch_hold_cam(s: Ship, seen: Array, xm: float, zb: float, dir: float, in_x: float) -> Vector3:
	var p: Dictionary = s.prof
	var yl := ShipLayout.level_y(p, 1)
	var solids: Array = []
	for o: Dictionary in (s.built.get("obstacles_hold", []) as Array):
		if int(o.get("level", 1)) == 1:
			solids.append(o)
	solids.append_array(s.mast_list)
	var best := Vector3(xm + in_x * 1.4, yl + 1.4, zb + dir * 1.1)
	var bd := -INF
	for ox: float in [2.4, 2.0, 1.7, 1.4, 1.1, 0.8, -1.1, -1.5]:
		for oz: float in [1.2, 0.8, 0.3, -0.4, -1.1]:
			var at := Vector3(xm + in_x * ox, yl + 1.45, zb + dir * oz)
			if absf(at.x) > ShipLayout.hold_half_width(p, at.z) - 0.05:
				continue
			var clear := 1.0
			var near := INF
			for q: Vector3 in seen:
				near = minf(near, Vector2(at.x - q.x, at.z - q.z).length())
				for o: Dictionary in solids:
					var c := Vector2(float(o.get("x", 0.0)), float(o.z))
					var on := Geometry2D.get_closest_point_to_segment(c, Vector2(at.x, at.z), Vector2(q.x, q.z))
					clear = minf(clear, on.distance_to(c) - float(o.r))
			# Thoáng trước, rồi tới cỡ cảnh: người gần nhất cách máy chừng 2 m, nhìn chếch chứ không chính diện.
			var score := minf(clear, 0.25) * 8.0 - absf(minf(near, 3.0) - 2.0) - absf(absf(ox) - 1.7) * 0.3
			if score > bd:
				bd = score
				best = at
	return best


## Chỗ đặt máy trên boong: phía đầu lối xuống, chếch sang bên nào không vướng cột / đồ đạc.
func _hatch_deck_cam(s: Ship, look: Vector3, dir: float) -> Vector3:
	var best := Vector3.ZERO
	var bd := -INF
	var inward := -signf(look.x) if absf(look.x) > 0.05 else -1.0
	for side: float in [inward, -inward]:
		for off: float in [1.7, 1.2, 0.7]:
			var at := look + Vector3(side * off, 1.8, -dir * (4.0 - off * 0.55))
			var clear := 3.0
			for m: Dictionary in s.mast_list:
				var c := Vector2(float(m.get("x", 0.0)), float(m.z))
				var near := Geometry2D.get_closest_point_to_segment(c, Vector2(at.x, at.z), Vector2(look.x, look.z))
				clear = minf(clear, near.distance_to(c) - float(m.r))
			var score := minf(clear, 0.6) + off * 0.05 + (0.02 if side == inward else 0.0)
			if score > bd:
				bd = score
				best = at
	return best


func _hatch_arrive() -> void:
	var p: Dictionary = _hatch_ship.prof
	var st: Dictionary = ShipLayout.stairs(p)[0]
	var dir := signf(float(st.z_bot) - float(st.z_top))
	var xm := (float(st.x0) + float(st.x1)) * 0.5
	var at := ShipLayout.hold_entry(p)
	if not _hatch_down:
		var z := float(st.z_top) - 0.65 * dir
		at = Vector3(xm, ShipLayout.floor_y(p, xm, z), z)
	var face := dir if _hatch_down else -dir
	var me: PlayerCharacter = world.character
	me.enter_ship(_hatch_ship, at, "hold" if _hatch_down else "deck", PI if face > 0.0 else 0.0)


func _end_hatch() -> void:
	state = ""
	_busy = false
	_tick = Callable()
	_close_scene()
	_hatch_arrive()


# ---------- Kịch bản thử: GM_SCENE=cutscene (chụp: -w --resolution 1600x900 + GM_SHOT) ----------

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().process_frame


func _buttons() -> Array:
	var panel: Variant = world.hud.get("_plunder")
	return [] if panel == null else (panel as Node).find_children("*", "Button", true, false)


var _fails: Array = []


## Đứng hình cảnh trong lúc chụp (cửa sổ bị che vẽ chậm, không thì ảnh chụp nhầm lúc cảnh đã hết).
func _snap(suffix: String) -> void:
	var path := OS.get_environment("GM_SHOT")
	if path == "":
		return
	set_process(false)
	await get_tree().process_frame
	RenderingServer.force_draw()      # màn hình tắt thì frame_post_draw không tới
	get_viewport().get_texture().get_image().save_png(path.replace(".png", "_" + suffix + ".png"))
	print("SHOT ", suffix)
	set_process(true)


func _check(ok: bool, what: String) -> void:
	print("CUTSCENE ", "ok " if ok else "FAIL ", what)
	if not ok:
		_fails.append(what)


func run_test() -> void:
	enabled = true
	world.call("_test_ship")
	await _wait(0.5)
	var w := world
	var kinds := ["repair", "loot", "quiet", "fleet"]
	if OS.get_environment("GM_KINDS") != "":
		kinds = Array(OS.get_environment("GM_KINDS").split(","))
	for i in kinds.size():
		var kind: String = kinds[i]
		var full := OS.get_environment("GM_SHOT") != "" or i == 0      # diễn trọn (không bỏ qua)
		var s: Ship = w.player_ship
		s.global_position = Vector3(600, 0, -300)
		s.rotation.y = 0.0
		Crew.hire(999, s.crew_max)
		w.call("_spawn_player_crew", s)
		for o: Variant in (w.enemies as Array).duplicate():
			(o as Node).queue_free()
		w.enemies.clear()
		w.set("_general_t", 1e9)
		var e: Ship = w.call("_spawn_enemy", true, "navy" if kind == "quiet" else "pirate", null, "dong_lam" if kind == "quiet" else "")
		e.global_position = s.global_position + Vector3(s.half_beam + e.half_beam + 20.0, 0, 0)
		await _wait(0.5)
		e.hp = e.max_hp * 0.3
		w.call("_start_boarding", e)
		w.character.hp = 99999.0
		w.character.max_hp = 99999.0
		await _wait(1.0)
		Input.action_press("jump")
		Input.action_press("move_fwd")
		var n := 0
		((w.get("_boarding") as Dictionary)["battle"] as BoardBattle).release_all()
		while not (w.get("_boarding") as Dictionary).is_empty() and not bool((w.get("_boarding") as Dictionary)["done"]) and n < 200:
			n += 1
			for f_v: Variant in (w.get("_boarding") as Dictionary)["foes"]:
				if is_instance_valid(f_v) and (f_v as Fighter).alive:
					(f_v as Fighter).hurt(999.0, w.character, "sword")
					break
			await _wait(0.1)
		await _wait(0.3)
		_check(state == "surrender", kind + " cảnh đầu hàng đang diễn (state=%s)" % state)  # no-tr
		_check(w.hud.modal != "plunder", kind + " bảng chọn chưa mở trong lúc diễn")  # no-tr
		_check(get_tree().paused, kind + " thế giới đứng yên")  # no-tr
		_check(not Input.is_action_pressed("jump") and not Input.is_action_pressed("move_fwd"), kind + " phím giữ đã nhả")  # no-tr
		var hp0: float = s.hp
		landed = 99
		var chp: float = w.character.hp
		if full:
			await _wait(3.6)
			await _snap("dauhang")
			while state == "surrender":
				await get_tree().process_frame
		else:
			await _wait(1.0)
			await _press(KEY_ESCAPE)
			await _wait(0.2)
		_check(state == "menu" and w.hud.modal == "plunder", kind + " diễn xong thì mở bảng chọn (state=%s modal=%s)" % [state, w.hud.modal])  # no-tr
		var bs := _buttons()
		_check(bs.size() == 4 and bs.all(func(b: Button) -> bool: return b.disabled), kind + " nút khoá lúc vừa hiện (chống bấm nhầm)")  # no-tr
		await _press(KEY_SPACE)
		await _press(KEY_ESCAPE)
		_check(state == "menu" and w.hud.modal == "plunder", kind + " Space / Esc không chọn hộ")  # no-tr
		await _wait(1.2)
		_check(bs.size() == 4 and not (bs[0] as Button).disabled, kind + " nút mở sau một nhịp")  # no-tr
		_check((bs[2] as Button).visible == (kind == "quiet"), kind + " nút tha tàu chỉ có với tàu hoàng gia")  # no-tr
		if i == 0 and full:
			await w.call("_shot", "bangchon")
		s.hp = s.max_hp * 0.3
		hp0 = s.hp
		Game.notoriety = 2.0
		w.set("_coin_buf", 0)   # vàng nhặt từ xác địch (trả khi chơi tiếp) không tính vào phần thưởng lựa chọn
		var g0 := Game.gold
		var fl0 := Game.fleet.size()
		var crew0 := Game.crew.size()
		(bs[["repair", "loot", "quiet", "fleet"].find(kind)] as Button).pressed.emit()
		await _wait(0.2)
		_check(state == kind and w.hud.modal == "", kind + " diễn cảnh lựa chọn (state=%s)" % state)  # no-tr
		_check(landed >= 3, kind + " đủ chỗ trống cho người mình rút về (%d)" % landed)  # no-tr
		w.call("plunder_choose", kind)   # bấm thêm lần nữa: không được cộng hai lần
		if full:
			await _wait(2.2)
			await _snap(kind)
			await _wait(1.0)
			await _snap(kind + "2")
			await _wait(3.0)
		else:
			await _wait(1.0)
			await _press(KEY_SPACE)
			await _wait(0.3)
		_check(state == "" and not get_tree().paused, kind + " hết cảnh, chơi tiếp (state=%s paused=%s)" % [state, get_tree().paused])  # no-tr
		_check((w.get("_boarding") as Dictionary).is_empty() and int(w.mode) == 0 and w.hud.visible, kind + " trận áp mạn đã đóng, về cầm lái")  # no-tr
		var gain := Game.gold - g0
		var hpk: float = s.hp / s.max_hp
		if gain != 0 and kind != "loot":
			print("  gold+", gain, " coin_buf=", w.get("_coin_buf"))
		match kind:
			"repair":
				var want := minf(s.max_hp, hp0 + float(last_info["heal"]))
				_check(absf(s.hp - want) < 1.0 and float(last_info["heal"]) > 0.0 and gain == 0, "repair đúng số ghi trên nút, một lần (%.0f -> %.0f gold+%d)" % [hp0, s.hp, gain])  # no-tr
			"loot":
				_check(gain > 0 and absf(hpk - 0.3) < 0.02, "loot cộng vàng (gold+%d)" % gain)  # no-tr
				_check(gain == int(last_info["extra"]), "loot đúng một lần")  # no-tr
			"quiet":
				var ease := Spoils.ease_of(int(last_info["tier"]))
				_check(absf(Game.wanted_by("dong_lam") - maxf(0.0, 2.0 - ease)) < 0.05 and Game.wanted_by("bach_hai") > 1.9 and gain == 0,
					"quiet bớt %.1f sao ở đúng Đông Lam, một lần (%.2f; nước khác %.2f; gold+%d)" % [ease, Game.wanted_by("dong_lam"), Game.wanted_by("bach_hai"), gain])  # no-tr
				_check(is_instance_valid(e) and not e.sinking and e.has_meta("spared") and not e.has_meta("doomed") and not Bounty.foe(e), "quiet tàu được tha còn nguyên, không phải địch")  # no-tr
			"fleet":
				_check(Game.fleet.size() == fl0 + 1, "fleet thêm đúng một tàu (%d->%d)" % [fl0, Game.fleet.size()])  # no-tr
				_check(not is_instance_valid(e) or (not e.sinking and not w.enemies.has(e)), "tàu gửi về hạm đội không bị chìm")  # no-tr
		_check(Game.crew.size() == crew0, kind + " quân số không đổi vì cảnh phim")  # no-tr
		await _wait(0.5)
	print("CUTSCENE ", "OK" if _fails.is_empty() else "FAIL %d: %s" % [_fails.size(), str(_fails)])
	get_tree().quit()
