class_name StreetLife
extends RefCounted
## AR3 (29/12): nếp sinh hoạt và phản ứng của dân, lính tuần ở một thị trấn (Crowd tạo sau khi dựng xong người, gọi tick mỗi khung).
## - Tối, khuya, mưa to: từng người đi về một cửa nhà rồi vào trong lúc người chơi không nhìn thấy; sáng ra / tạnh mưa thì trở lại chỗ cũ.
## - Thấy xác: dân kêu lên bỏ chạy, lính chạy tới xem rồi lùng quanh đó một lúc (trước đây ai cũng bước ngang qua xác như không).
## - Đi ngang mặt nhau lúc yên ổn: chào thuyền trưởng một câu.
## - Đang lục một căn nhà vắng mà ở lại lâu: có khi chủ nhà về (có tiếng chân báo trước).
## Nửa giây mới xét một lượt; mỗi lượt chỉ dò vài tia.

const TICK := 0.5
const BODY_R := 13.0
const RAYS := 6
const HAILS := ["Chào thuyền trưởng.", "Chúc thuận buồm xuôi gió.", "Hôm nay trời đẹp nhỉ.", "Ghé chợ chơi, thuyền trưởng."]
const HAILS_NIGHT := ["Khuya rồi, thuyền trưởng.", "Đi đêm cẩn thận nhé."]
const HAILS_RAIN := ["Mưa gió thế này, về thôi!"]
const HAIL_GUARD := ["Chào thuyền trưởng. Yên ổn cả."]

var cr: Crowd
var indoors: Array = []          # người đang ở trong nhà: không còn trong cr.people
var log_: Array = []             # kịch bản thử đọc
var owner: Dictionary = {}       # chủ nhà đang về: {c, id, e, st, t}
var _t := 0.0
var _now := 0.0
var _hour := -1.0
var _wet := 0.0
var _was_on := false
var _doors: Array = []           # [điểm trước cửa, nút đường, hướng nhìn vào cửa]
var _doors_ok := false
var _seen := {}                  # id người -> {id xác: true}
var _known := {}                 # id xác đã có người báo
var _hail_t := 6.0
var _hailed := {}
var _home_id := ""
var _home_t := 0.0


func _init(c: Crowd) -> void:
	cr = c


## Người này lúc này có nên ở trong nhà không.
func wants_in(c: Crowd.Citizen, hour: float, wet: float) -> bool:
	if c.kind == "guard":
		return false
	var slack := 0.06 if c.homing or indoors.has(c) else 0.0      # khỏi đổi ý qua lại
	wet += slack
	match c.kind:
		"kid":
			return hour < 6.8 or hour > 19.0 or wet > 0.45
		"buyer":
			return hour < 6.5 or hour > 19.3 or wet > 0.6
		"talker":
			return hour < 6.6 or hour > 21.5 or wet > 0.5
		"sitter":
			if c.seat_off < -0.1:
				return hour < 6.0 or hour > 20.0 or wet > 0.4      # mép cầu tàu
			return hour > 0.5 and hour < 8.5 or wet > 0.4         # quán ngoài trời uống tới khuya
		"porter":
			return hour < 5.8 or hour > 19.5 or wet > 0.7
	var share := 1.0
	if hour < 5.0 or hour > 22.5:
		share = 0.18
	elif hour < 6.5 or hour > 19.5:
		share = 0.55
	if wet > 0.45:
		share = minf(share, 0.3)
	return c.rank > share - slack


func tick(delta: float, ch: Node3D, on_land: bool) -> void:
	_now += delta
	if not owner.is_empty():
		_step_owner(delta)
	_t += delta
	if _t < TICK:
		return
	var dt := _t
	_t = 0.0
	var hour := float(Game.day_time)
	var rain := maxf(float(Waves.rain), float(Waves.storm) * 0.8)
	_wet = move_toward(_wet, rain, dt / 14.0)
	# Vừa tới gần thị trấn, vừa ngủ dậy / đi nhanh: ai ở đâu thì đã ở đó sẵn.
	var jump := not _was_on or absf(wrapf(hour - _hour, -12.0, 12.0)) > 0.5
	if jump:
		_wet = rain
	_was_on = true
	_hour = hour
	_routine(hour, jump, ch)
	if on_land and ch != null and bool(ch.get("alive")):
		_bodies()
		_greet(dt, ch as PlayerCharacter)
		_owner_due(dt, ch as PlayerCharacter)


## Thị trấn vừa khuất khỏi tầm.
func away() -> void:
	_was_on = false
	_known.clear()
	_seen.clear()
	if not owner.is_empty():
		_owner_end()


# ---------- Về nhà, ra phố ----------

func _calm(c: Crowd.Citizen) -> bool:
	return not c.dead and c.flee_t <= 0.0 and c.hit_t <= 0.0 and c.alarm_t <= 0.0 and c.wary <= 0.0 and c != owner.get("c")


## Người chơi không thấy được chỗ p: ngoài khung hình, xa hẳn, hoặc có nhà che.
func unseen(p: Vector3) -> bool:
	return off_screen(cr, p)


## Như trên cho người bất kỳ (n: node trong cảnh).
static func off_screen(n: Node3D, p: Vector3) -> bool:
	var cam := n.get_viewport().get_camera_3d()
	if cam == null:
		return true
	var d := cam.global_position.distance_to(p)
	if d > 95.0:
		return true
	if d < 4.0:
		return false
	var framed := false
	for y: float in [0.1, 1.0, 1.8]:
		if cam.is_position_in_frustum(p + Vector3(0, y, 0)):
			framed = true
	if not framed:
		return true
	var sp := n.get_world_3d().direct_space_state
	for y: float in [0.4, 1.6]:
		if sp.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3(0, y, 0), 1)).is_empty():
			return false
	return true


func _find_doors() -> void:
	_doors_ok = true
	for h: Dictionary in cr.isl.homes:
		if HouseShell.manor(h):
			continue
		for q: Array in HouseShell.plan(h["W"], h["D"], h["floors"], h["brick"], h["variant"], h["city"]):
			if str(q[5]) != "truoc":
				continue
			var ft: Vector2 = h.get("foot_truoc", Vector2(0.62, 0.0))
			var X := Transform3D(Basis(Vector3.UP, float(h["yaw"])), cr.isl.position + (h["at"] as Vector3)) * HouseShell.seg_xf(h["W"], h["D"], q)
			var p := X * Vector3(0, 0, maxf(ft.x, 0.62) + 0.4)
			p.y = cr.ground_y(p.x, p.z)
			var n := cr._nearest_node(p)
			var np := cr.nodes[n] as Vector3
			if np.distance_to(p) < 12.0 and not (cr.links[n] as Array).is_empty() and cr._clear_line(np, p):
				var back := -X.basis.z
				_doors.append([p, n, back])


func _pick_door(c: Crowd.Citizen) -> Array:
	if not _doors_ok:
		_find_doors()
	var best: Array = []
	var bd := 1e9
	for d: Array in _doors:
		var used := false
		for o_v: Variant in cr.people:
			if o_v != c and is_instance_valid(o_v) and (o_v as Crowd.Citizen).homing and (o_v as Crowd.Citizen).door == d:
				used = true
		if used:
			continue
		var l := (d[0] as Vector3).distance_to(c.global_position) + fposmod(c.rank * 977.0, 40.0)      # không phải ai cũng ở nhà gần nhất
		if l < bd:
			bd = l
			best = d
	return best


func _routine(hour: float, jump: bool, ch: Node3D) -> void:
	var out := 0
	for c_v: Variant in cr.people.duplicate():
		if not is_instance_valid(c_v):
			continue
		var c := c_v as Crowd.Citizen
		if c.kind == "guard" or not _calm(c):
			continue
		if wants_in(c, hour, _wet):
			if (jump or c.homing) and unseen(c.global_position) and (ch == null or jump or c.global_position.distance_to(ch.global_position) > 12.0):
				_hide(c)
			elif not c.homing and out < 2 and (c.kind != "porter" or not c.loaded):
				out += 1
				_send(c)
		elif c.homing:
			_resume(c)
	var back := 0
	for c_v2: Variant in indoors.duplicate():
		if not is_instance_valid(c_v2):
			indoors.erase(c_v2)
			continue
		var c2 := c_v2 as Crowd.Citizen
		if not wants_in(c2, hour, _wet) and (jump or back < 1) and _come_out(c2, jump):
			back += 1


func _send(c: Crowd.Citizen) -> void:
	c.homing = true
	c.back = true               # đang đi lại, không phải người đứng yên một chỗ (Bodies đọc)
	c.ground_off = 0.0
	c.wait = c.rank * 3.0
	c.at = cr._nearest_node(c.global_position)
	c.door = _pick_door(c)
	c.path = cr._route(c.at, int(c.door[1])) if not c.door.is_empty() else []


func _resume(c: Crowd.Citizen) -> void:
	c.homing = false
	c.door = []
	c.at = cr._nearest_node(c.global_position)
	c.path = []
	c.back = c.kind in ["talker", "buyer", "sitter"]
	if c.back:
		c.path = cr._route(c.at, cr._nearest_node(c.spot))


## Gọi từ Crowd._step khi người này đang về nhà.
func go(c: Crowd.Citizen, delta: float, ch: Node3D, on_land: bool) -> void:
	if c.wait > 0.0:
		c.wait -= delta
		c.human.play(Human.A_IDLE, 0.25)
		return
	var spd := c.speed * (1.0 if c.kind == "kid" else (1.9 if _wet > 0.45 else 1.0))
	var walk := Human.A_JOG if spd > 2.2 else Human.A_WALK
	if not c.path.is_empty():
		if cr._walk_to(c, cr.nodes[int(c.path[0])], spd, delta, ch, on_land):
			c.at = int(c.path[0])
			c.path.pop_front()
		c.human.gait(walk, spd, 0.2)
		return
	if not c.door.is_empty() and not cr._walk_to(c, c.door[0], spd, delta, ch, on_land):
		c.human.gait(walk, spd, 0.2)
		return
	# Tới cửa mà người chơi còn đang nhìn: đứng tìm chìa khoá, gõ cửa; khuất mắt thì vào.
	if not c.door.is_empty():
		cr._face_to(c, c.door[2], delta)
	c.talk_t -= delta
	if c.talk_t <= 0.0:
		c.talk_t = 5.0
		c.human.restart(Human.A_INTERACT, 0.3)


func _hide(c: Crowd.Citizen) -> void:
	c.homing = false
	c.back = false
	c.path = []
	c.visible = false
	c.human.anim.active = false
	if c.carry != null:
		c.loaded = false
	cr.people.erase(c)
	if cr.isl.npcs.has(c):
		cr.isl.npcs.erase(c)
		c.set_meta("co_ten", true)
	indoors.append(c)


## Ra khỏi nhà. quick: sáng ra / tạnh mưa từ lúc nào rồi, đứng sẵn ở chỗ của mình.
func _come_out(c: Crowd.Citizen, quick: bool) -> bool:
	var fixed: bool = c.kind in ["talker", "buyer", "sitter"]
	var at := Vector3.INF
	var n := 0
	if quick and fixed:
		if not unseen(c.spot):
			return false
		at = c.spot
		n = cr._nearest_node(at)
	elif quick or c.door.is_empty():
		for k in 6:
			var i := cr._rand_node()
			if unseen(cr.nodes[i]):
				at = cr.nodes[i]
				n = i
				break
	elif unseen(c.door[0]):
		at = c.door[0]
		n = int(c.door[1])
	if at == Vector3.INF:
		return false
	if not (quick and fixed):
		for o_v: Variant in cr.people:
			if is_instance_valid(o_v) and (o_v as Node3D).global_position.distance_to(at) < 1.0:
				return false
	indoors.erase(c)
	c.global_position = at
	c.at = n
	c.path = []
	c.wait = 0.5
	c.homing = false
	c.back = fixed and not quick
	c.ground_off = c.seat_off if quick and fixed else 0.0
	c.talk_t = 0.0
	if c.back:
		c.path = cr._route(n, cr._nearest_node(c.spot))
	c.door = []
	cr.people.append(c)
	if c.has_meta("co_ten"):
		c.remove_meta("co_ten")
		cr.isl.npcs.append(c)
	c.visible = true
	return true


# ---------- Thấy xác ----------

func _bodies() -> void:
	var list: Array = []
	for b_v: Variant in Civilians.lying:
		if is_instance_valid(b_v) and (b_v as Node3D).visible and (b_v.get("dead") == true or b_v.get("_dead") == true):
			list.append(b_v)
	for f_v: Variant in cr.world.get("combatants"):
		if is_instance_valid(f_v) and f_v is Fighter and not (f_v as Fighter).alive and (f_v as Fighter).ship == null and (f_v as Fighter).visible:
			list.append(f_v)
	if list.is_empty():
		return
	var rays := 0
	for c_v: Variant in cr.people.duplicate():
		if not is_instance_valid(c_v) or rays >= RAYS:
			continue
		var c := c_v as Crowd.Citizen
		if not c.visible or not _calm(c) or not c.human.anim.active:
			continue
		var mine: Dictionary = _seen.get(c.get_instance_id(), {})
		var face := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
		for b: Node3D in list:
			var id := b.get_instance_id()
			if mine.has(id):
				continue
			var to := (b.global_position - c.global_position) * Vector3(1, 0, 1)
			var d := to.length()
			if d > BODY_R or absf(b.global_position.y - c.global_position.y) > 3.0 or d > 2.5 and face.dot(to / d) < 0.15:
				continue
			rays += 1
			if not bool(cr.world.call("line_clear", c.global_position + Vector3(0, 1.5 * c.human.scale.y, 0), b.global_position + Vector3(0, 0.45, 0))):
				continue
			for o: Node3D in list:       # cả đống xác một chỗ thì chỉ hoảng một lần
				if o.global_position.distance_to(b.global_position) < 9.0:
					mine[o.get_instance_id()] = true
			_seen[c.get_instance_id()] = mine
			_find_body(c, b, not _known.has(id))
			_known[id] = true
			break


func _find_body(c: Crowd.Citizen, b: Node3D, first: bool) -> void:
	log_.append(["xac", c.kind, first])
	var at := b.global_position
	if c.kind == "guard":
		_search(c, at)
		if first:
			Sfx.play("alert", c.global_position, -8.0)
			cr.call_guards(at, 60.0)
		return
	if c.homing:
		c.homing = false
	cr._flee(c, at, 4.0 + 4.0 * c.rank)
	(cr.world.get("civ") as Civilians)._scream([c])
	if first:
		cr.call_guards(at, 60.0)


## Lính chạy tới chỗ at rồi lùng quanh đó vài ngả.
func _search(c: Crowd.Citizen, at: Vector3) -> void:
	c.path = cr._route(c.at, cr._nearest_node(at))
	c.wait = 0.0
	c.alarm_t = 14.0
	c.search_n = 3


# ---------- Chào hỏi ----------

func _greet(dt: float, ch: PlayerCharacter) -> void:
	_hail_t -= dt
	if _hail_t > 0.0 or ch.level != "land" or ch.armed or ch.crouching or ch.hidden or ch.aiming or Game.wanted_stars() > 0 or bool(ch.deed.on) \
			or bool((cr.world.get("halls") as Halls).homes.guilty()):
		return
	var p := ch.global_position
	for c_v: Variant in cr.people:
		if not is_instance_valid(c_v):
			continue
		var c := c_v as Crowd.Citizen
		if c.kind not in ["walker", "guard"] or not _calm(c) or c.eye_t > 0.0 or absf(c.global_position.y - p.y) > 1.0:
			continue
		var to := (p - c.global_position) * Vector3(1, 0, 1)
		var d := to.length()
		if d > 3.2 or d < 0.7 or Vector3(sin(c.rotation.y), 0, cos(c.rotation.y)).dot(to / d) < 0.35 or ch.facing_dir().dot(-to / d) < 0.2:
			continue
		if _now - float(_hailed.get(c.get_instance_id(), -999.0)) < 150.0:
			continue
		_hailed[c.get_instance_id()] = _now
		_hail_t = 11.0
		c.eye_at = p
		c.eye_t = 1.7
		c.human.play(Human.A_TALK, 0.25)
		var lines: Array = HAIL_GUARD if c.kind == "guard" else (HAILS_RAIN if _wet > 0.45 else (HAILS_NIGHT if _hour > 20.5 or _hour < 5.0 else HAILS))
		_say(c, cr.tr(str(lines[randi() % lines.size()])))
		log_.append(["chao", c.kind])
		return


## Một câu ngắn trên đầu người nói, tự mờ đi.
func _say(c: Node3D, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.font("medium")
	l.font_size = 40
	l.pixel_size = 0.0030
	l.outline_size = 10
	l.modulate = Color(0.97, 0.93, 0.80)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	c.add_child(l)
	l.position.y = 2.05 * (c.get("human") as Node3D).scale.y
	var tw := l.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(l, "transparency", 1.0, 0.5)
	tw.tween_callback(l.queue_free)


# ---------- Chủ nhà về ----------

## Người chơi ở trong một căn nhà vắng đủ lâu: bốn phần mười số lần có người về.
func _owner_due(dt: float, ch: PlayerCharacter) -> void:
	var homes: Node = (cr.world.get("halls") as Halls).homes
	var L: Dictionary = homes.here
	if L.is_empty() or bool(L["big"]) or L["isl"] != cr.isl:
		_home_id = ""
		return
	if str(L["id"]) != _home_id:
		_home_id = str(L["id"])
		_home_t = 28.0 + 30.0 * randf()
		var luck := absi(hash(_home_id + "ve%d" % int(Game.day_count))) % 10
		if luck >= 4 or _hour < 6.0 or _hour > 22.0:
			_home_t = INF
	_home_t -= dt
	if _home_t > 0.0 or not owner.is_empty():
		return
	_home_t = INF
	for h: Crowd in L["crowds"]:
		if not h.people.is_empty():
			return                 # nhà đang có người
	bring_owner(L)


## Cho chủ căn L về tới: chọn một người lớn đang khuất mắt, đi từ đầu phố tới cửa trước.
func bring_owner(L: Dictionary) -> bool:
	var e: Dictionary = (cr.world.get("halls") as Halls).homes.entry(L, "truoc")
	if e.is_empty():
		return false
	var homes: Node = (cr.world.get("halls") as Halls).homes
	var front: Vector3 = homes._ep(L, e, 0.0, float((e["foot"] as Vector2).x) + 0.7)
	var start := -1
	var bd := 1e9
	for i in cr.nodes.size():
		var d := (cr.nodes[i] as Vector3).distance_to(front)
		if d > 11.0 and d < 30.0 and d < bd and unseen(cr.nodes[i]) and not (cr.links[i] as Array).is_empty():
			bd = d
			start = i
	var last := cr._nearest_node(front)
	if start < 0 or (cr.nodes[last] as Vector3).distance_to(front) > 12.0:
		return false
	var who: Crowd.Citizen = null
	for c_v: Variant in indoors + cr.people:
		if is_instance_valid(c_v) and (c_v as Crowd.Citizen).kind == "walker" and (not cr.people.has(c_v) or _calm(c_v) and unseen((c_v as Node3D).global_position)):
			who = c_v
			break
	if who == null:
		return false
	if indoors.has(who):
		indoors.erase(who)
		cr.people.append(who)
		who.visible = true
		if who.has_meta("co_ten"):
			who.remove_meta("co_ten")
			cr.isl.npcs.append(who)
	who.global_position = cr.nodes[start]
	who.at = start
	who.homing = false
	who.back = true
	who.path = cr._route(start, last)
	who.wait = 0.0
	owner = {"c": who, "id": str(L["id"]), "e": e, "front": front, "st": "di", "t": 0.0, "told": false}
	log_.append(["chu_ve", str(L["id"])])
	return true


func _owner_end() -> void:
	var c: Variant = owner.get("c")
	owner = {}
	if is_instance_valid(c):
		var z := c as Crowd.Citizen
		z.at = cr._nearest_node(z.global_position)
		z.path = []
		z.back = false
		z.wait = 1.0


## Bước của chủ nhà: đi tới cửa → mở → đứng trong ngưỡng cửa ngó quanh → không thấy ai thì lại ra. Thấy người lạ thì
## Burglary._witness tự lo (la làng, bỏ chạy gọi lính).
func _step_owner(delta: float) -> void:
	var c: Crowd.Citizen = owner["c"] if is_instance_valid(owner["c"]) else null
	var homes: Node = (cr.world.get("halls") as Halls).homes
	var L: Dictionary = homes.live.get(owner["id"], {})
	if c == null or c.dead or c.flee_t > 0.0 or L.is_empty() or not cr.people.has(c):
		_owner_end()
		return
	var e: Dictionary = owner["e"]
	owner["t"] = float(owner["t"]) + delta
	c.eye_t = maxf(c.eye_t, 0.3)       # Crowd._step để yên người này
	c.eye_at = Vector3.INF
	var ch: Node3D = cr.world.get("character")
	var spd := 1.35
	match str(owner["st"]):
		"di":
			var goal: Vector3 = owner["front"] if c.path.is_empty() else cr.nodes[int(c.path[0])]
			if c.global_position.distance_to(owner["front"]) < 9.0 and not bool(owner["told"]) and not (homes.here as Dictionary).is_empty():
				owner["told"] = true
				Game.say(cr.tr("Có tiếng chân ngoài cửa: chủ nhà về!"))
				Sfx.play("knock", owner["front"], -12.0)
			c.human.gait(Human.A_WALK, spd, 0.2)
			if cr._walk_to(c, goal, spd, delta, null, false):
				if c.path.is_empty():
					owner["st"] = "mo"
					owner["t"] = 0.0
					homes.set_entry(L, e, true)
				else:
					c.at = int(c.path[0])
					c.path.pop_front()
		"mo":
			c.human.play(Human.A_IDLE, 0.2)
			cr._face_to(c, homes._ep(L, e, 0, 0) - c.global_position, delta)
			if float(owner["t"]) > 1.3:
				owner["st"] = "vao"
		"vao", "ra":
			var into: bool = owner["st"] == "vao"
			var z := float((e["foot"] as Vector2).x) + 0.7
			var a: Vector3 = homes._ep(L, e, 0.0, z)
			var b: Vector3 = homes._ep(L, e, 0.0, -0.75)
			var to: Vector3 = b if into else a
			var flat := (to - c.global_position) * Vector3(1, 0, 1)
			if ch != null and ch.global_position.distance_to(c.global_position + flat.normalized() * 0.5) < 0.75:
				c.human.play(Human.A_IDLE, 0.2)       # người chơi chắn cửa: đứng lại, không đi xuyên
				return
			if flat.length() < 0.06:
				owner["t"] = 0.0
				owner["st"] = "ngo" if into else "xong"
				return
			var np := c.global_position + flat.normalized() * minf(spd * delta, flat.length())
			var ground := cr.ground_y(np.x, np.z)
			np.y = maxf(ground, homes.floor_at(np + Vector3(0, 0.3, 0), ground))
			c.global_position = np
			cr._face_to(c, flat, delta)
			c.human.gait(Human.A_WALK, spd, 0.2)
		"ngo":
			c.human.play(Human.A_IDLE, 0.25)
			var t := float(owner["t"])
			var inw: Vector3 = homes._ep(L, e, 0.0, -2.0) - homes._ep(L, e, 0.0, 0.0)
			cr._face_to(c, inw.rotated(Vector3.UP, sin(t * 0.9) * 1.1), delta, 3.0)
			if t > 14.0:
				owner["st"] = "ra"
		"xong":
			homes.set_entry(L, e, false)
			_owner_end()
