class_name Rest
extends Node
## Ngủ trên tàu (AC6-AC8): giãn cách giữa hai giấc, cảnh leo lên giường, và đoạn đường thuyền phó lái
## trong lúc ngủ. Kèm tự lưu ngầm (ngủ không còn là chỗ người chơi trông vào để lưu).

const DayNight := preload("res://scripts/daynight.gd")
const HOURS := 8.0             # một giấc
const EVERY := 12.0            # giờ trong game: 12 giờ mới ngủ được một lần (tính từ lúc nằm xuống)
const WAKE_ENEMY_R := 400.0    # tàu thù vào tầm này thì bị đánh thức
const STEP := 20.0             # bước mô phỏng đường đi (m)
const AUTOSAVE_S := 90.0       # tự lưu ngầm mỗi chừng này giây chơi

# Mốc thời gian của cảnh (giây).
const T_WALK := 0.3
const T_TURN := 1.15
const T_SIT := 1.55
const T_SWING := 2.5
const T_LIE := 4.0
const T_DARK := 5.3
const T_END := 6.0
const T_WAKE := 7.8

var world: Node
var last: Dictionary = {}      # kết quả giấc ngủ gần nhất (kịch bản thử đọc)
var busy := false
var _save_t := 0.0

var _t := 0.0
var _ship: Ship
var _bed := Vector3.ZERO       # tâm giường, ở mặt sàn (cục bộ tàu)
var _top := 0.58               # mặt nệm cao hơn sàn
var _half := 0.5               # nửa bề ngang giường
var _cabin := false            # giường trong khoang thuyền trưởng dưới lầu lái
var _stage: Node3D
var _actor: Human
var _blanket: Node3D
var _cam: Camera3D
var _old_cam: Camera3D
var _ui: CanvasLayer
var _fade: ColorRect
var _caption: Label
var _hidden: Array = []
var _applied := false
var _sfx_mode := Node.PROCESS_MODE_INHERIT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if busy:
		get_tree().paused = false
		Sfx.process_mode = _sfx_mode


# ---------- Giãn cách ----------

static func now_hours() -> float:
	return float(Game.day_count) * 24.0 + Game.day_time


## Còn bao nhiêu giờ trong game nữa mới ngủ được (0 = ngủ được ngay).
static func wait_hours() -> float:
	return clampf(Game.sleep_ready - now_hours(), 0.0, EVERY)


static func wait_text() -> String:
	var mins := int(ceil(wait_hours() * 60.0))
	if mins >= 60:
		return Loc.t("%d giờ %d phút") % [mins / 60, mins % 60]
	return Loc.t("%d phút") % mins


## Mục [F] khi đứng cạnh giường. bed = tâm giường ở mặt sàn (cục bộ tàu).
func option(bed: Vector3, cabin: bool) -> Dictionary:
	var text := tr("[F] Ngủ 8 tiếng") if wait_hours() <= 0.0 else tr("Chưa buồn ngủ: còn %s nữa") % wait_text()
	return {"type": "sleep", "text": text, "bed": bed, "cabin": cabin}


# ---------- Vào giấc ----------

## [F] cạnh giường. Người gọi đã kiểm không có địch / không đang giáp lá cà.
func sleep(bed: Vector3, cabin: bool) -> void:
	if busy:
		return
	if wait_hours() > 0.0:
		Game.say(tr("Mới ngủ dậy, %s nữa mới ngủ được.") % wait_text())
		return
	busy = true
	_applied = false
	_t = 0.0
	_ship = world.player_ship
	_cabin = cabin
	_bed = bed
	_top = 0.585 if cabin else 0.57
	_half = 0.5 if cabin else 0.4
	for a: StringName in InputMap.get_actions():
		Input.action_release(a)
	world.hud.close_modal()
	Engine.time_scale = world.test_speed
	_sfx_mode = Sfx.process_mode
	Sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_build_scene()
	_tick(0.0)


func _build_scene() -> void:
	_stage = Node3D.new()
	add_child(_stage)
	var me: PlayerCharacter = world.character
	# Người đứng quanh giường tạm ẩn khỏi che máy / đứng lẫn vào diễn viên.
	var list: Array = (world.combatants as Array).duplicate()
	list.append_array(_ship.crew)
	list.append(world.character)
	if world.mate_node != null:
		list.append(world.mate_node)
	for c: Variant in list:
		if not is_instance_valid(c) or not (c as Node3D).visible:
			continue
		if c == world.character or (c as Node3D).global_position.distance_to(_ship.visual.to_global(_bed)) < 3.5:
			(c as Node3D).visible = false
			_hidden.append(c)
	var outfit: Variant = me.human.outfit
	if outfit is Dictionary:
		outfit = (outfit as Dictionary).duplicate()
		outfit["hat"] = "none"      # đi ngủ thì bỏ mũ
	_actor = Human.create(outfit, 0)
	_stage.add_child(_actor)
	_actor.set_weapon("none")
	_actor.set_wounds(me.human.wounds())
	_actor.play(Human.A_IDLE, 0.0)
	_blanket = _make_blanket()
	_stage.add_child(_blanket)
	_blanket.visible = false
	# Đèn đầu giường dịu: phòng tối thì vẫn thấy rõ người leo lên giường.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.76, 0.48)
	lamp.light_energy = 0.7
	lamp.omni_range = 3.5
	_stage.add_child(lamp)
	lamp.global_position = _ship.visual.to_global(_bed + Vector3(0.7, 1.7, 0.2))
	var hold: Node3D = _ship.built.get("hold")
	if hold != null:
		hold.visible = true
	_old_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.near = 0.08
	_cam.far = 20000.0
	add_child(_cam)
	_cam.current = true
	world.hud.visible = false
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)
	_caption = Label.new()
	_caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_color", Color(1.0, 0.93, 0.72))
	_ui.add_child(_caption)


## Chăn đắp: phủ theo dáng người (chân thấp, ngực cao), hai mép rủ xuống nệm, có nếp. Gốc = mép phía chân.
func _make_blanket() -> Node3D:
	var g := ShipBuilder.Geo.new()
	var cloth := Color(0.16, 0.24, 0.40)
	var w := _half - 0.04
	var rows := 12
	var cols := 8
	var at := func(i: int, j: int) -> Vector3:
		var v := i / float(rows)                  # 0 = chân, 1 = ngực
		var u := j / float(cols) * 2.0 - 1.0      # -1..1 ngang giường
		var top := lerpf(0.22, 0.33, smoothstep(0.1, 0.8, v)) - 0.02 * sin(v * PI * 3.0)
		var drape := pow(maxf(0.0, 1.0 - pow(absf(u), 4.0)), 0.5)
		var fold := 0.012 * sin(v * 17.0 + u * 5.0) * drape
		return Vector3(u * (w + 0.012 * sin(v * 11.0)), 0.006 + top * drape + fold, -1.15 * v)
	for i in rows:
		for j in cols:
			g.quad(at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1), cloth.lightened(0.03 * ((i + j) % 2)))
	# Cuối chăn (phía chân) buông kín, mép đầu gấp ra lộ lớp vải trắng.
	for j2 in cols:
		var a: Vector3 = at.call(0, j2)
		var b: Vector3 = at.call(0, j2 + 1)
		g.quad(a, b, Vector3(b.x, 0.005, b.z), Vector3(a.x, 0.005, a.z), cloth.darkened(0.15))
		var c: Vector3 = at.call(rows - 1, j2)
		var d: Vector3 = at.call(rows - 1, j2 + 1)
		var e: Vector3 = at.call(rows, j2)
		var f: Vector3 = at.call(rows, j2 + 1)
		var up := Vector3(0, 0.012, 0)
		g.quad(c + up, e + up, f + up, d + up, Color(0.82, 0.80, 0.73))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return g.node("Blanket", mat)


func _local_pose(at: Vector3, yaw: float) -> void:
	_actor.global_position = _ship.visual.to_global(at)
	_actor.global_basis = _ship.visual.global_basis * Basis(Vector3.UP, yaw)


func _tick(t: float) -> void:
	var lo := _bed.y
	# Chỗ đứng cạnh giường, ở nửa phía đầu giường (màn che nằm nửa phía chân).
	var head := 0.3 if _cabin else 0.0      # tránh màn ở giường cabin; phòng nhỏ thì tránh bàn
	var stand := Vector3(_bed.x + _half + 0.36, lo, _bed.z - head)
	var sit := Vector3(_bed.x + _half + 0.10, lo + _top - 0.47, _bed.z + 0.1 - head)
	var lie := Vector3(_bed.x, lo + _top, _bed.z + 0.14)
	if t < T_TURN:
		var u := clampf((t - T_WALK) / (T_TURN - T_WALK), 0.0, 1.0)
		_local_pose((stand + Vector3(0.1, 0, 0.7)).lerp(stand, u), atan2(-0.1, -0.7))
		if u > 0.0 and u < 1.0:
			_actor.gait(Human.A_WALK, 0.85)
		else:
			_actor.play(Human.A_IDLE, 0.2)
	elif t < T_SIT:
		# Xoay lưng về giường.
		var u2 := smoothstep(0.0, 1.0, (t - T_TURN) / (T_SIT - T_TURN))
		_local_pose(stand, lerp_angle(atan2(-0.1, -0.7), PI * 0.5, u2))
		_actor.play(Human.A_IDLE, 0.15)
	elif t < T_SWING:
		# Ngồi xuống mép giường.
		var u3 := smoothstep(0.0, 1.0, (t - T_SIT) / (T_SWING - T_SIT - 0.35))
		_local_pose(stand.lerp(sit, u3), PI * 0.5)
		_actor.play(Human.A_SIT, 0.45)
	else:
		# Rút chân lên, xoay người theo chiều giường rồi ngả lưng.
		if _actor.current() != Human.A_LIE:
			_actor.lie_down(T_LIE - T_SWING)
			# Bỏ đoạn đầu (đứng dậy từ sàn): vào ngay từ dáng ngồi.
			var full := _actor.anim.get_animation(Human.A_LIE).length
			_actor.anim.seek(full * 0.55, true)
			_actor.anim.play(Human.A_LIE, 0.35, -full * 0.55 / (T_LIE - T_SWING), false)
		var u4 := clampf((t - T_SWING) / (T_LIE - T_SWING), 0.0, 1.0)
		var at := sit.lerp(lie, smoothstep(0.05, 0.75, u4))
		at.y = lerpf(sit.y, lie.y, smoothstep(0.0, 0.3, u4))      # nhấc lên khỏi mép trước rồi mới vào giữa
		_local_pose(at, lerp_angle(PI * 0.5, 0.0, smoothstep(0.0, 0.65, u4)))
	# Kéo chăn lên.
	var pull := smoothstep(0.0, 1.0, (t - T_LIE) / 0.9)
	_blanket.visible = t >= T_LIE
	_blanket.global_transform = _ship.visual.global_transform * Transform3D(Basis.from_scale(Vector3(1, 1, lerpf(0.12, 1.0, pull))), Vector3(_bed.x, lo + _top, _bed.z + 0.86))
	# Máy quay: phía ngoài giường, chếch về phía chân.
	var from := Vector3(_bed.x + 2.0, lo + 1.55, _bed.z + 1.35)
	var hw: float = ShipLayout.cabin_half(_ship.prof, from.z) + 0.2 if _cabin else ShipLayout.hold_half_width(_ship.prof, from.z) - 0.1
	from.x = minf(from.x, hw)
	var look := Vector3(_bed.x + 0.25, lo + 0.75, _bed.z - 0.05)
	_cam.global_position = _ship.visual.to_global(from.lerp(look, 0.08 * clampf(t / T_DARK, 0.0, 1.0)))
	_cam.look_at(_ship.visual.to_global(look))
	world.ocean.follow(_cam.global_position, [_ship], not _cabin)


func _process(delta: float) -> void:
	if not busy:
		_autosave(delta)
		return
	_t += minf(delta, 0.1)
	Waves.time += delta
	if _t >= T_END:
		if not _applied:
			_apply()
		_fade.color.a = 1.0
		if _t >= T_WAKE:
			_end()
		return
	_tick(_t)
	_fade.color.a = maxf(1.0 - _t / T_WALK, clampf((_t - T_DARK) / (T_END - T_DARK), 0.0, 1.0))


func _input(event: InputEvent) -> void:
	if not busy:
		return
	var key := event as InputEventKey
	var skip := event.is_action_pressed("jump") or event.is_action_pressed("pause") or event.is_action_pressed("interact") \
		or (key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_SPACE, KEY_ESCAPE])
	if key != null or skip:
		get_viewport().set_input_as_handled()
	if skip and _t >= 0.4 and _t < T_END:
		_t = T_END


## Màn tối hẳn: thời gian trôi, tàu đi, người hồi sức.
func _apply() -> void:
	_applied = true
	var start := now_hours()
	last = voyage(HOURS)
	var hours: float = last.hours
	if world.daynight != null:
		world.daynight.call("set_hour", fposmod(Game.day_time + hours, 24.0))
	# Ngủ đủ giấc: 12 giờ kể từ lúc nằm. Bị đánh thức sớm thì chỉ phải thức thêm đúng bằng phần còn lại như thường.
	Game.sleep_ready = start + hours + (EVERY - HOURS)
	var k := clampf(hours / 4.0, 0.0, 1.0)
	var me: PlayerCharacter = world.character
	me.hp = minf(me.max_hp, me.hp + me.max_hp * k)
	if k >= 1.0:
		Game.morale = maxf(Game.morale, 70.0)
	Game.save_game()
	_caption.text = tr("Ngủ được %d giờ.") % maxi(1, roundi(hours))


func _end() -> void:
	busy = false
	for n: Variant in _hidden:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	_hidden.clear()
	_stage.queue_free()
	_cam.queue_free()
	_ui.queue_free()
	if is_instance_valid(_old_cam):
		_old_cam.current = true
	world.hud.visible = true
	get_tree().paused = false
	Sfx.process_mode = _sfx_mode
	for a: StringName in InputMap.get_actions():
		Input.action_release(a)
	world.hud.fade(1.0, 0.0)
	world.hud.fade(0.0, 1.2)
	Game.say(_report(last))


func _report(r: Dictionary) -> String:
	var name_: String = r.get("name", "")
	match str(r.get("reason", "")):
		"arrived":
			return tr("Bạn ngủ dậy. Tàu đã tới %s, thả neo.") % name_
		"enemy":
			return tr("Bị đánh thức: có tàu địch gần! Người lái hạ bớt buồm chờ lệnh.")
		"fort":
			return tr("Bị đánh thức: phía trước là pháo đài địch. Người lái giảm buồm chờ lệnh.")
		"shallow":
			return tr("Bạn ngủ dậy. Phía trước nước cạn, người lái đã thả neo.")
		"edge":
			return tr("Bạn ngủ dậy. Tới mép hải đồ, người lái đã thả neo.")
		"nohelm":
			return tr("Bạn ngủ dậy. Không ai cầm lái nên thuỷ thủ đã thả neo chờ.")
		"sailing":
			if name_ != "":
				return tr("Bạn ngủ dậy. Tàu đang trên đường tới %s.") % name_
			return tr("Bạn ngủ dậy. Tàu vẫn giữ hướng.")
	return tr("Bạn ngủ một giấc.")


# ---------- Đường đi trong lúc ngủ ----------

func _helm_ok(s: Ship) -> bool:
	if world.mate_ready() and world.mate_node.at_station():
		return true
	for c_v: Variant in s.crew:
		if is_instance_valid(c_v) and (c_v as Fighter).alive and str((c_v as Fighter).station.get("kind", "")) == "helm":
			return true
	return false


## Cả thân tàu (mũi, lái, hai mạn) còn nổi ở chỗ này không.
func _afloat(s: Ship, at: Vector3, yaw: float) -> bool:
	var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var r := Vector3(-f.z, 0.0, f.x)
	for o: Vector3 in [Vector3.ZERO, f * s.half_len, -f * s.half_len, r * s.half_beam, -r * s.half_beam]:
		if world.terrain_height(at + o) > -1.0:
			return false
	return true


## Có tàu thù trong tầm đánh thức quanh `at` (tàu đã chiếm / đang chìm thì thôi).
func enemy_near(at: Vector3) -> bool:
	for e_v: Variant in world.enemies:
		if not is_instance_valid(e_v):
			continue
		var e := e_v as Ship
		var hostile := e.faction == "pirate" or (e.faction == "navy" and Game.notoriety >= 0.25)
		if hostile and not e.sinking and not e.has_meta("doomed") and e.global_position.distance_to(at) < WAKE_ENEMY_R:
			return true
	return false


func _danger(at: Vector3, from: Vector3) -> String:
	if enemy_near(at):
		return "enemy"
	for fo: Node3D in world.forts:
		if is_instance_valid(fo) and bool(fo.call("is_hostile")):
			var d := Vector2(fo.global_position.x - at.x, fo.global_position.z - at.z).length()
			var d0 := Vector2(fo.global_position.x - from.x, fo.global_position.z - from.z).length()
			if d < Fort.GUN_RANGE + 60.0 and d < d0:
				return "fort"
	return ""


## Đưa tàu đi đúng quãng mà người lái đi được trong `hours` giờ game, theo đường tự lái.
## Trả { reason, hours (giờ đã ngủ), dist, name }.
func voyage(hours: float) -> Dictionary:
	var s: Ship = world.player_ship
	var course: bool = world.course_goal != null
	var out := {"reason": "", "hours": hours, "dist": 0.0, "name": str(world.course_name) if course else ""}
	if not is_instance_valid(s) or s.sinking or (s.anchored and not course):
		return out
	var sail: int = 2 if course else s.sail_target
	if sail <= 0:
		return out
	if not _helm_ok(s):
		_stop(s)
		out.reason = "nohelm"
		return out
	var path: Array = world._plan_course() if course else []
	if course and path.is_empty():
		world.clear_course()
		_stop(s)
		out.reason = "shallow"
		return out
	var speed: float = s.max_speed() * float(Ship.SAIL_FACTORS[sail])
	speed *= lerpf(1.0, 0.72 if sail == 2 else 0.9, Waves.storm)
	var budget := speed * hours * DayNight.DAY_SECONDS / 24.0
	var start := s.global_position
	var pos := start
	var yaw := s.rotation.y
	var done := 0.0
	var trail: Array = [[pos, yaw, 0.0]]
	var reason := "sailing"
	var guard := 0
	while done < budget - 0.5 and guard < 4000:
		guard += 1
		var dir: Vector3
		var d := minf(STEP, budget - done)
		var ny := yaw
		if course:
			var goal: Vector3 = world.course_goal
			while path.size() > 1 and Vector2((path[0] as Vector3).x - pos.x, (path[0] as Vector3).z - pos.z).length() < 1.0:
				path.pop_front()
			if path.size() <= 1 and Vector2(goal.x - pos.x, goal.z - pos.z).length() < world.COURSE_ARRIVE:
				reason = "arrived"
				break
			var to: Vector3 = (path[0] as Vector3) - pos
			to.y = 0.0
			if to.length() < 0.5:
				reason = "arrived"
				break
			d = minf(d, to.length())
			dir = to.normalized()
			ny = atan2(-dir.x, -dir.z)
		else:
			var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
			if world.terrain_height(pos + f * 70.0) > -4.5 or world.terrain_height(pos + f * 140.0) > -4.5:
				var l: float = world.terrain_height(pos + f.rotated(Vector3.UP, 0.8) * 110.0)
				var r: float = world.terrain_height(pos + f.rotated(Vector3.UP, -0.8) * 110.0)
				ny = yaw + (0.25 if l < r else -0.25)
			dir = Vector3(-sin(ny), 0.0, -cos(ny))
		var np := pos + dir * d
		if Game.clamp_world(np, 100.0).distance_to(np) > 0.1:
			reason = "edge"
			break
		# Đoạn đầu còn sát cầu tàu / bờ đậu: chỉ chặn khi tim tàu lên cạn.
		var clear: bool = _afloat(s, np, ny) if done > s.half_len + 60.0 else world.terrain_height(np) < -0.5
		if not clear:
			reason = "shallow"
			break
		var why := _danger(np, pos)
		if why != "":
			reason = why
			break
		pos = np
		yaw = ny
		done += d
		trail.append([pos, yaw, done])
	# Không dừng chồng lên tàu khác.
	while trail.size() > 1 and _on_ship(s, pos):
		var back: Array = trail.pop_back()
		pos = back[0]
		yaw = back[1]
		done = back[2]
	s.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	s.rudder = 0.0
	world._auto_heading = yaw
	world._stuck_t = 0.0
	world._snap_cam_heading()
	out.dist = done
	out.reason = reason
	match reason:
		"arrived":
			world.clear_course()
			_stop(s)
		"shallow", "edge":
			world.clear_course()
			_stop(s)
		"enemy", "fort":
			world.clear_course()
			_set_sail(s, 1)
			out.hours = clampf(hours * done / maxf(budget, 1.0), 0.5, hours)
		_:
			_set_sail(s, sail)
			if course:
				world.course_path = path
				world._course_t = 1.0
				if done > s.half_len + 6.0:
					world._depart = null
	return out


func _on_ship(s: Ship, at: Vector3) -> bool:
	for e_v: Variant in world.enemies:
		if is_instance_valid(e_v):
			var e := e_v as Ship
			if not e.sinking and Vector2(e.global_position.x - at.x, e.global_position.z - at.z).length() < s.half_len + e.half_len:
				return true
	return false


func _stop(s: Ship) -> void:
	_set_sail(s, 0)
	s.anchored = true
	s.speed = 0.0
	s.rudder = 0.0


func _set_sail(s: Ship, level: int) -> void:
	s.sail_level = level
	s.sail_target = level
	if level > 0:
		s.anchored = false
		s.speed = s.max_speed() * float(Ship.SAIL_FACTORS[level])


# ---------- Tự lưu ngầm ----------

func save_now() -> void:
	if world == null or bool(world.get("_dead")):
		return
	var s: Ship = world.player_ship
	if is_instance_valid(s) and not s.sinking:
		Game.hp_frac = clampf(s.hp / s.max_hp, 0.05, 1.0)
	Game.save_game()


func _autosave(delta: float) -> void:
	if get_tree().paused or world == null or bool(world.get("_testing")):
		return
	_save_t += delta
	if _save_t < AUTOSAVE_S or not (world.get("_boarding") as Dictionary).is_empty():
		return
	_save_t = 0.0
	save_now()


## Đóng cửa sổ / Cmd+Q cũng lưu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and world != null and not bool(world.get("_testing")):
		save_now()
