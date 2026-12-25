class_name CrewOrders
extends Node
## Hô lệnh cho anh em trên bờ (con của Landing): Y mở bảng nhỏ, 1..6 chọn. "Tấn công khu vực" thì nhìn vào chỗ
## trên đất rồi bấm chuột trái để chốt. Ở đây quyết người đi theo đi đâu / đánh ai; bước đi do Landing.follow lo.

const KEY := KEY_Y
const AREA_R := 9.0           # địch trong vòng này quanh điểm chỉ định thì đánh
const AIM_MAX := 60.0         # chỉ định xa nhất (tính từ thuyền trưởng)
const SHOW := 6.0             # bảng lệnh tự đóng sau chừng này giây
const RING_R := 4.5           # vòng đánh dấu chỗ tấn công
const LIST := [
	["follow", "Đi theo", "Theo sau tôi!", "order_follow"],
	["hold", "Đứng yên", "Đứng yên tại chỗ!", "order_hold"],
	["attack", "Tấn công chỗ chỉ định", "Đánh chỗ kia!", "order_attack"],
	["scatter", "Tản ra chạy trốn", "Tản ra, chạy đi!", "order_scatter"],
	["boat", "Quay về xuồng", "Rút về xuồng!", "order_boat"],
	["guard", "Bảo vệ thuyền trưởng", "Bảo vệ thuyền trưởng!", "order_guard"],
]

var world: Node
var land: Landing
var order := "follow"
var point := Vector3.ZERO     # chỗ tấn công
var aiming := false
var aim_ok := false

var _panel: PanelContainer
var _box: VBoxContainer
var _left := 0.0
var _mark: Node3D             # vòng đánh dấu trên đất
var _mark_at := Vector3.INF
var _mark_ok := true


func reset() -> void:
	order = "follow"
	close()
	_drop_mark()


func _can() -> bool:
	if not land.ashore or land.state != "" or world.mode != world.Mode.FOOT or world.hud.modal != "" \
			or get_tree().paused or bool(world.get("_dead")) or world.character.ship != null:
		return false
	return not land.ids_ashore().is_empty()


func is_open() -> bool:
	return _panel != null


func open() -> void:
	if not _can():
		return
	close()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIStyle.frame())
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	_panel.add_child(_box)
	land._ensure_ui()
	land._ui.add_child(_panel)
	_fill()
	_left = SHOW


func _fill() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	if aiming:
		_box.add_child(UIStyle.label(tr("Nhìn vào chỗ cần đánh"), UIStyle.T_BODY, UIStyle.BRASS))
		_box.add_child(UIStyle.label(tr("Chuột trái: chốt  ·  Esc: thôi") if aim_ok else tr("Chỗ này không tới được  ·  Esc: thôi"), UIStyle.T_SMALL))
	else:
		_box.add_child(UIStyle.label(tr("Hô lệnh"), UIStyle.T_BODY, UIStyle.BRASS))
		for i in LIST.size():
			var on: bool = str(LIST[i][0]) == order
			_box.add_child(UIStyle.label("%d  %s" % [i + 1, tr(str(LIST[i][1]))], UIStyle.T_SMALL, UIStyle.BRASS if on else UIStyle.BONE))
	_panel.reset_size()
	_place()


func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	_panel.position = Vector2(24, view.y * 0.5 - _panel.get_combined_minimum_size().y * 0.5)


func close() -> void:
	aiming = false
	if _panel != null:
		_panel.queue_free()
		_panel = null
		_box = null


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var mb := event as InputEventMouseButton
	if key != null and key.pressed and not key.echo:
		var code := key.physical_keycode
		if code == KEY:
			if is_open():
				_cancel()
			elif _can():
				open()
			else:
				return
			get_viewport().set_input_as_handled()
		elif is_open() and code == KEY_ESCAPE:
			_cancel()
			get_viewport().set_input_as_handled()
		elif is_open() and not aiming and code >= KEY_1 and code < KEY_1 + LIST.size():
			get_viewport().set_input_as_handled()
			give(str(LIST[code - KEY_1][0]))
	elif aiming and mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		get_viewport().set_input_as_handled()
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		else:
			confirm()


func _cancel() -> void:
	var was := aiming
	close()
	if was:
		if order == "attack":
			_set_mark(point, true)
		else:
			_drop_mark()


## Chọn một lệnh. "attack" chưa phát ngay: chuyển sang ngắm chỗ trên đất.
func give(id: String) -> void:
	if id == "attack":
		aiming = true
		aim_ok = false
		if not is_open():
			open()
			aiming = true
		_fill()
		return
	_drop_mark()
	_issue(id)


func confirm() -> void:
	if not aiming or not aim_ok:
		return
	point = _mark_at
	_issue("attack")


## Ra lệnh tấn công thẳng vào một điểm (kịch bản thử).
func attack_at(at: Vector3) -> void:
	point = at
	_set_mark(at, true)
	_issue("attack")


func _issue(id: String) -> void:
	close()
	order = id
	for row: Array in LIST:
		if str(row[0]) == id:
			Game.say(tr("Bạn hô: %s") % tr(str(row[2])))
			Sfx.shout(str(row[3]), 1.0)
	var men := _men()
	var from := _danger()
	for i in men.size():
		var f: Fighter = men[i]
		# Bỏ việc đang làm (kể cả đang đánh) để theo lệnh mới.
		if f.state == "combat":
			f.state = "idle"
		f._target = null
		f._atk_t = -1.0
		f._aim_t = -1.0
		f.human.set_weapon("none")
		for m: String in ["trail_s", "flee", "stk", "side", "best"]:
			if f.has_meta(m):
				f.remove_meta(m)
		if id == "hold":
			f.set_meta("post", f.position)
		elif id == "scatter":
			f.set_meta("flee", _flee_spot(f, from, i, men.size()))


func _men() -> Array:
	return land.party.filter(func(f: Variant) -> bool: return is_instance_valid(f) and (f as Fighter).alive)


func _enemies() -> Array:
	return (world.combatants as Array).filter(func(o: Variant) -> bool:
		return is_instance_valid(o) and o is Fighter and (o as Fighter).team == "enemy" and (o as Fighter).alive \
				and (o as Fighter).ship == null and (o as Fighter).state != "surrender")


## Chỗ cần tránh xa: giữa đám địch quanh đó, không có thì chỗ thuyền trưởng.
func _danger() -> Vector3:
	var ch: Vector3 = world.character.global_position
	var sum := Vector3.ZERO
	var n := 0
	for e: Fighter in _enemies():
		if e.global_position.distance_to(ch) < 40.0:
			sum += e.global_position
			n += 1
	return sum / n if n > 0 else ch


func _dry(p: Vector3) -> bool:
	return float(world.terrain_height(p)) > -0.3


func _on_ground(p: Vector3) -> Vector3:
	p = land.unblock(p)
	p.y = float(world.terrain_height(p))
	return p


func _flee_spot(f: Fighter, from: Vector3, i: int, n: int) -> Vector3:
	var away := f.global_position - from
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / maxf(n, 1))
	away = away.normalized().rotated(Vector3.UP, (i - (n - 1) * 0.5) * 0.55)
	for dist: float in [18.0, 14.0, 10.0, 6.0]:
		for deg: float in [0.0, 40.0, -40.0, 90.0, -90.0]:
			var q := f.position + away.rotated(Vector3.UP, deg_to_rad(deg)) * dist
			if _dry(q):
				return _on_ground(q)
	return f.position


## Đi thẳng a → b được không: toàn đất, không vướng tường / đá / xuồng.
func clear_path(a: Vector3, b: Vector3) -> bool:
	var n := int(ceil(Vector2(b.x - a.x, b.z - a.z).length() / 0.8))
	var last := a
	for k in range(1, n + 1):
		var q := a.lerp(b, k / float(n))
		if not _dry(q):
			return false
		q = _on_ground(q) if k < n else b
		if land.unblock(q).distance_to(q) > 0.2 or land.blocked(last, q):
			return false
		last = q
	return true


## Chỗ đứng cạnh xuồng cho người thứ i.
func boat_spot(i: int) -> Vector3:
	if land.boats.is_empty():
		var q := land.shore_at + Vector3(float(i % 3) - 1.0, 0, float(i / 3)) * 1.1
		return _on_ground(q) if _dry(q) else _on_ground(land.shore_at)
	var b: Dictionary = land.boats[i % land.boats.size()]
	var k := i / land.boats.size()
	var dir: Vector3 = b.dir
	var right := dir.cross(Vector3.UP)
	return _on_ground((b.at as Vector3) + dir * (float(b.half) + 1.2 + 1.1 * (k / 3)) + right * (float(k % 3) - 1.0) * 1.1)


## Chỗ quanh thuyền trưởng cho người thứ i (vòng trong 6 người, còn lại vòng ngoài).
func guard_spot(i: int, n: int) -> Vector3:
	var ch: PlayerCharacter = world.character
	var inner := mini(n, 6)
	var a := ch.yaw + (TAU * i / inner if i < 6 else TAU * (i - 6) / maxi(n - 6, 1) + 0.4) + PI / maxf(inner, 1.0)
	return _on_ground(ch.global_position + Vector3(sin(a), 0, cos(a)) * (1.7 if i < 6 else 2.9))


func attack_spot(i: int) -> Vector3:
	if i == 0:
		return _on_ground(point)
	var a := i * 2.4
	var q := point + Vector3(cos(a), 0, sin(a)) * (0.9 + 0.55 * sqrt(float(i)))
	return _on_ground(q) if _dry(q) else _on_ground(point)


## Kẻ người này được phép đánh, theo lệnh đang có. null = không đánh ai.
func threat(f: Fighter) -> Node:
	var ch: Vector3 = world.character.global_position
	var best: Node = null
	var bd := 1e9
	for e: Fighter in _enemies():
		var d := f.global_position.distance_to(e.global_position)
		if d >= bd:
			continue
		var ok := false
		match order:
			"follow":
				ok = e.state == "combat" and minf(d, ch.distance_to(e.global_position)) < 16.0
			"guard":
				ok = e.state == "combat" and ch.distance_to(e.global_position) < 12.0
			"hold":
				ok = d < 2.3
			"attack":
				ok = (Vector2(e.global_position.x - point.x, e.global_position.z - point.z).length() < AREA_R and d < 14.0) \
						or (e.state == "combat" and d < 4.0)
			"boat":
				ok = e.state == "combat" and d < 2.0 and f.global_position.distance_to(boat_spot(0)) < 8.0
		if ok and world.line_clear(f.global_position + Fighter.EYE, e.global_position + Fighter.EYE):
			bd = d
			best = e
	return best


# ---------- Ngắm chỗ tấn công ----------

## Chỗ đang nhìn vào: bước dọc tia từ giữa màn hình tới khi chạm đất / vật.
func _look_at_ground() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.INF
	var mid := get_viewport().get_visible_rect().size * 0.5
	var from := cam.project_ray_origin(mid)
	var dir := cam.project_ray_normal(mid)
	var t := 2.0
	while t < AIM_MAX + 20.0:
		var q := from + dir * t
		if q.y <= float(world.terrain_height(q)):
			q.y = float(world.terrain_height(q))
			return q
		t += 0.4
	return Vector3.INF


func _set_mark(at: Vector3, ok: bool) -> void:
	if _mark != null and at.distance_to(_mark_at) < 0.15 and ok == _mark_ok:
		return
	_drop_mark()
	_mark_at = at
	_mark_ok = ok
	_mark = Node3D.new()
	world.add_child(_mark)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.95, 0.55, 0.15) if ok else Color(0.55, 0.55, 0.55)
	var dash := BoxMesh.new()
	dash.size = Vector3(0.55, 0.06, 0.14)
	for k in 28:
		var a := TAU * k / 28.0
		var q := at + Vector3(cos(a), 0, sin(a)) * RING_R
		q.y = maxf(float(world.terrain_height(q)), -0.3) + 0.08
		var mi := MeshInstance3D.new()
		mi.mesh = dash
		mi.material_override = m
		mi.position = q
		mi.rotation.y = -a + PI * 0.5
		_mark.add_child(mi)
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.28
	cone.bottom_radius = 0.0
	cone.height = 0.55
	tip.mesh = cone
	tip.material_override = m
	tip.position = at + Vector3(0, 2.9, 0)     # trên đầu người, không chạm ai
	_mark.add_child(tip)


func _drop_mark() -> void:
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null
	_mark_at = Vector3.INF


func _process(delta: float) -> void:
	if not is_open():
		return
	if not _can():
		_cancel()
		return
	_place()
	if aiming:
		var at := _look_at_ground()
		var ok := at != Vector3.INF and _dry(at) and at.distance_to(world.character.global_position) <= AIM_MAX
		if at != Vector3.INF:
			_set_mark(at, ok)
		if ok != aim_ok:
			aim_ok = ok
			_fill()
	else:
		_left -= delta
		if _left <= 0.0:
			close()
