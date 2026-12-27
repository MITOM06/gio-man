class_name TailJob
extends Node
## AN1: hợp đồng "Bám theo" (kind "tail" trong scripts/quests.gd). Một người đưa tin đi qua phố tới chỗ hẹn; người chơi
## đi theo mà không để hắn thấy: hắn hay dừng ngoái lại, lúc đó phải khuất sau nhà, lẫn vào đám đông, ngồi ghế nghỉ hoặc
## nấp trong rơm. Tới nơi thì đứng gần nghe hai người nói chuyện là xong. Bị phát hiện hay mất dấu thì lát sau hắn đi lại,
## hợp đồng không mất. Xong việc hai người hoà vào đám đông (thành người đi dạo), không biến mất trước mắt.

const TOWN_R := 185.0           # đường đi không ra xa tâm phố hơn chừng này
const NAMES := ["Lão Mũ Rộng", "Gã Áo Xám", "Tư Khập Khiễng", "Hai Thì Thầm", "Năm Mắt Híp", "Cậu Hai Tóc Đỏ"]   # no-tr
const SPEED := 1.35
const SEE := 18.0
const LOST := 44.0
const HEAR := 9.0
const HEAR_T := 5.0
const GAP_T := 26.0
const RETRY_MS := 45000

var world: Node
var quests: Node
var run := {}                # {q, cr, c, mate, st, path, t, look, sus, peak, lost, heard, yaw}
var _cool := 0
var _tick := 0.0
var _rng := RandomNumberGenerator.new()


func _init(w: Node, q: Node) -> void:
	world = w
	quests = q
	name = "TailJob"
	_rng.randomize()


func running() -> bool:
	return not run.is_empty()


# ================= Hợp đồng =================

## Điền một hợp đồng mới. false nếu không có phố nào hợp.
func fill(q: Dictionary, r: RandomNumberGenerator, island_id := "") -> bool:
	var at := Vector3.ZERO
	var ps: Variant = world.get("player_ship")
	if ps != null and is_instance_valid(ps):
		at = world.call("focus_position")
	var list: Array = []
	for isl: Island in world.get("islands"):
		if isl.deferred or isl is BigIsle or not (isl.has_port or isl.walk_pts.size() > 20):
			continue
		if island_id != "" and str(isl.def["id"]) != island_id:
			continue
		list.append([Vector2(isl.position.x - at.x, isl.position.z - at.z).length(), isl])
	if list.is_empty():
		return false
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var isl2: Island = list[r.randi() % mini(4, list.size())][1]
	q["kind"] = "tail"
	q["island"] = str(isl2.def["id"])
	q["name"] = NAMES[r.randi() % NAMES.size()]
	q["title"] = "Bám theo: %s" % q["name"]
	q["reward"] = 450 + Game.tier(Game.current) * 180 + r.randi_range(0, 120)
	return true


func title(q: Dictionary) -> String:
	return tr("Bám theo: %s") % str(q.get("name", ""))


func desc(q: Dictionary, town: String) -> String:
	return tr("%s đưa tin cho hải quân, hay ra vào %s. Đi theo hắn tới chỗ hẹn mà đừng để hắn thấy, rồi đứng gần nghe hai người nói gì.") % [str(q.get("name", "")), town]


func objective(q: Dictionary, town: String) -> String:
	if run.is_empty() or str(run["q"]["id"]) != str(q["id"]):
		return tr("Tìm %s · %s") % [str(q["name"]), town]
	if str(run["st"]) == "gap":
		return tr("Tới gần nghe %s nói chuyện") % str(q["name"])
	return tr("Theo %s, đừng để bị thấy") % str(q["name"])


func target(q: Dictionary) -> Dictionary:
	if not run.is_empty() and str(run["q"]["id"]) == str(q["id"]) and is_instance_valid(run["c"]):
		return {"pos": (run["c"] as Node3D).global_position + Vector3(0, 2.3, 0), "r": 0.0}
	return {}


func state_line() -> String:
	if run.is_empty() or str(run["st"]) != "gap" or float(run["heard"]) <= 0.0:
		return ""
	return tr("Đang nghe trộm · %d%%") % int(100.0 * float(run["heard"]) / HEAR_T)


# ================= Bắt đầu một lượt =================

func _active_here(ch: PlayerCharacter) -> Array:
	for q: Dictionary in quests.get("data")["active"]:
		if str(q["kind"]) != "tail":
			continue
		for cr_v: Variant in world.get("crowds"):
			if is_instance_valid(cr_v) and not (cr_v is HallCrowd) and str((cr_v as Crowd).isl.def.get("id", "")) == str(q["island"]):
				var cr := cr_v as Crowd
				if cr.visible and cr.ready_done and cr._g(cr._tc).distance_to(ch.global_position) < 130.0:
					return [q, cr]
	return []


static func _len(cr: Crowd, from: int, path: Array) -> float:
	var l := 0.0
	var a := from
	for n: int in path:
		l += (cr.nodes[a] as Vector3).distance_to(cr.nodes[n])
		a = n
	return l


## Đường có chỗ quay ngoắt lại không: hắn sẽ đâm thẳng vào mặt người đang theo, không công bằng.
static func _turns_back(cr: Crowd, ns: Array) -> bool:
	for i in range(2, ns.size()):
		var a := (cr.nodes[ns[i - 1]] as Vector3) - (cr.nodes[ns[i - 2]] as Vector3)
		var b := (cr.nodes[ns[i]] as Vector3) - (cr.nodes[ns[i - 1]] as Vector3)
		if Vector2(a.x, a.z).normalized().dot(Vector2(b.x, b.z).normalized()) < -0.35:
			return true
	return false


## Chọn đường đi 55-145 m bắt đầu ở chỗ người chơi chưa nhìn tới. [] nếu lần này không chọn được.
func _route(cr: Crowd, p: Vector3) -> Array:
	var cam := get_viewport().get_camera_3d()
	var best: Array = []
	var bs := -1.0
	var near: Array = []
	for i in cr.nodes.size():
		var dn := (cr.nodes[i] as Vector3).distance_to(p)
		if dn > 13.0 and dn < 60.0 and not (cr.links[i] as Array).is_empty():
			near.append(i)
	if near.is_empty():
		return []
	for i in 10:
		var s: int = near[_rng.randi() % near.size()]
		var at: Vector3 = cr.nodes[s]
		var seen := cam != null and cam.is_position_in_frustum(at + Vector3(0, 1, 0)) and not bool(world.call("_solid_between", cam.global_position, at + Vector3(0, 1.2, 0)))
		var path: Array = []
		var cur := s
		for leg in 9:
			var to := cr._rand_node()
			var add: Array = cr._route(cur, to)
			if add.is_empty() or _turns_back(cr, [s] + path + add):
				continue
			path.append_array(add)
			cur = to
			if _len(cr, s, path) > 85.0:
				break
		# Quá 220 m từ tâm phố thì cả đám đông bị ẩn cho nhẹ máy (Crowd._process), người đưa tin mất theo: dừng trước chỗ đó.
		var tc := cr._g(cr._tc)
		for j in path.size():
			var pn: Vector3 = cr.nodes[path[j]]
			if Vector2(pn.x - tc.x, pn.z - tc.z).length() > TOWN_R:
				path = path.slice(0, j)
				break
		var ln := _len(cr, s, path)
		while ln > 145.0 and path.size() > 3:
			path.pop_back()
			ln = _len(cr, s, path)
		var score := minf(ln, 130.0) - (120.0 if seen else 0.0)
		if ln >= 55.0 and score > bs:
			bs = score
			best = [s, path]
	return best


func _start(q: Dictionary, cr: Crowd, ch: PlayerCharacter) -> bool:
	var rt := _route(cr, ch.global_position)
	if rt.is_empty():
		_cool = Time.get_ticks_msec() + 3000
		return false
	var path: Array = rt[1]
	var c := cr._new_citizen("merchant", "tail", cr.nodes[int(rt[0])])
	c.at = rt[0]
	c.display_name = str(q["name"])
	c.speed = SPEED
	var end: int = path[path.size() - 1]
	var ep: Vector3 = cr.nodes[end]
	# Người hẹn đứng cạnh nút cuối, phía không có đồ.
	var mp := ep
	for k in 8:
		var t := ep + Vector3(sin(TAU * k / 8.0), 0, cos(TAU * k / 8.0)) * 1.05
		if cr.isl.clear_at(Vector2(t.x - cr.isl.position.x, t.z - cr.isl.position.z), 0.4) and cr._clear_line(ep, t):
			mp = t
			break
	mp.y = cr.ground_y(mp.x, mp.z)
	var m := cr._new_citizen("sailor", "tail", mp)
	m.spot = mp
	m.at = end
	run = {"q": q, "cr": cr, "c": c, "mate": m, "st": "cho", "path": path, "t": 0.0, "look": _rng.randf_range(7.0, 11.0), "sus": 0.0,
		"peak": 0.0, "lost": 0.0, "heard": 0.0, "yaw": 0.0, "see": 0.0}
	return true


# ================= Mỗi khung hình =================

func _process(delta: float) -> void:
	var ch: PlayerCharacter = world.get("character")
	if ch == null:
		return
	if run.is_empty():
		_tick -= delta
		if _tick > 0.0:
			return
		_tick = 0.5
		if not ch.active or not ch.alive or ch.ship != null or Time.get_ticks_msec() < _cool:
			return
		var a := _active_here(ch)
		if not a.is_empty():
			_start(a[0], a[1], ch)
		return
	var cr_v: Variant = run["cr"]
	var c_v: Variant = run["c"]
	var m_v: Variant = run["mate"]
	if not is_instance_valid(cr_v) or not is_instance_valid(c_v) or not is_instance_valid(m_v) or not (quests.get("data")["active"] as Array).has(run["q"]):
		_end()
		return
	var cr: Crowd = cr_v
	var c: Crowd.Citizen = c_v
	var m: Crowd.Citizen = m_v
	if c.dead or m.dead:
		_fail(tr("Người đưa tin chết rồi thì chẳng nghe được gì. Đợi kẻ khác tới thay."))
		return
	if c.flee_t > 0.0 or m.flee_t > 0.0 or c.wary > 0.0:
		_fail(tr("%s hoảng quá bỏ đi mất. Lát nữa hắn sẽ quay lại.") % c.display_name)
		return
	if not cr.visible or not ch.alive or not ch.active:
		_fail("")
		return
	_senses(delta, ch, cr, c, m)
	if run.is_empty():
		return
	run["t"] = float(run["t"]) + delta
	var d := c.global_position.distance_to(ch.global_position)
	match str(run["st"]):
		"cho":
			c.human.play(Human.A_IDLE, 0.2)
			if d < 34.0 and float(run["t"]) > 1.5:
				_to("di")
				Game.say(tr("%s kia rồi. Theo hắn, giữ khoảng cách và đừng để hắn ngoái lại thấy.") % c.display_name)
		"di":
			var path: Array = run["path"]
			run["look"] = float(run["look"]) - delta
			if float(run["look"]) <= 0.0:
				run["yaw"] = c.rotation.y
				_to("ngo")
				return
			if path.is_empty():
				_to("gap")
				return
			var nx: int = path[0]
			if cr._walk_to(c, cr.nodes[nx], SPEED, delta, ch, true):
				c.at = nx
				path.pop_front()
			c.human.gait(Human.A_WALK, SPEED, 0.2)
		"ngo":
			# Dừng, ngoái lại phía sau một lúc rồi đi tiếp.
			var t: float = run["t"]
			c.human.play(Human.A_IDLE, 0.2)
			var want := float(run["yaw"]) + (PI if t < 2.4 else 0.0)
			c.rotation.y = lerp_angle(c.rotation.y, want + 0.35 * sin(t * 1.6), 1.0 - exp(-7.0 * delta))
			if t > 3.0:
				run["look"] = _rng.randf_range(9.0, 15.0)
				_to("di")
		"gap":
			var u: float = run["t"]
			cr._face_to(c, (m.global_position - c.global_position) * Vector3(1, 0, 1), delta)
			cr._face_to(m, (c.global_position - m.global_position) * Vector3(1, 0, 1), delta)
			var first := int(u / 2.2) % 2 == 0
			c.human.play(Human.A_TALK if first else Human.A_IDLE, 0.3)
			m.human.play(Human.A_IDLE if first else Human.A_TALK, 0.3)
			if d < HEAR:
				run["heard"] = float(run["heard"]) + delta
			if float(run["heard"]) >= HEAR_T:
				_done(cr)
				return
			if u > GAP_T:
				_fail(tr("Hai người nói xong rồi tản đi, bạn chưa nghe được gì. Lát nữa thử lại."))
				return
	if str(run["st"]) != "gap":
		run["lost"] = float(run["lost"]) + delta if d > LOST else 0.0
		if float(run["lost"]) > 9.0:
			_fail(tr("Mất dấu %s rồi. Lát nữa hắn sẽ quay lại phố.") % c.display_name)


func _to(st: String) -> void:
	run["st"] = st
	run["t"] = 0.0


## Hắn (và người hẹn) có thấy mình không.
func _senses(delta: float, ch: PlayerCharacter, cr: Crowd, c: Crowd.Citizen, m: Crowd.Citizen) -> void:
	run["see"] = float(run["see"]) - delta
	if float(run["see"]) <= 0.0:
		run["see"] = 0.15
		var gain := 0.0
		var hide := ch.hidden or ch.blend > 0.85
		if not hide and str(run["st"]) != "cho":      # chưa lên đường: người chơi còn chưa biết hắn ở đâu
			for w: Crowd.Citizen in [c, m]:
				if w == m and str(run["st"]) != "gap":
					continue
				gain = maxf(gain, _sees(ch, w))
		run["gain"] = gain
	var g: float = run.get("gain", 0.0)
	run["sus"] = clampf(float(run["sus"]) + (g if g > 0.0 else -0.14) * delta, 0.0, 1.0)
	run["peak"] = maxf(float(run["peak"]), float(run["sus"]))
	var h: Burglary = (world.get("halls") as Halls).homes
	if float(run["sus"]) > 0.15:
		h._mark(c, float(run["sus"]), float(run["sus"]) >= 1.0)
	if float(run["sus"]) >= 1.0:
		var who := c.display_name
		_end()
		cr._flee(c, ch.global_position, 7.0)
		_cool = Time.get_ticks_msec() + RETRY_MS
		Sfx.play("alert", c.global_position, -6.0)
		Game.say(tr("%s thấy bạn bám theo và chạy mất. Lát nữa hắn mới dám ra phố lại.") % who)


func _sees(ch: PlayerCharacter, w: Crowd.Citizen) -> float:
	var p := ch.global_position
	var d := w.global_position.distance_to(p)
	if d > SEE:
		return 0.0
	var vis := ch.visibility()
	var f := Lurk._front(w, p)
	var g := 0.0
	if d < 2.6:
		g = 0.55 * vis              # nghe tiếng chân ngay sau lưng
	if f > 0.35:
		var eye := w.global_position + Vector3(0, 1.6, 0)
		var to := p + Vector3(0, 1.2 if not ch.crouching else 0.8, 0)
		if bool(world.call("line_clear", eye, to)) and not bool(world.call("_solid_between", eye, to)):
			# Đang ngoái lại thì soi kỹ; đang mải nói chuyện thì ít để ý.
			g = maxf(g, vis * lerpf(1.15, 0.30, d / SEE) * float({"ngo": 1.0, "gap": 0.3}.get(str(run["st"]), 0.5)))
	return g


# ================= Kết thúc =================

## Hai người thành người đi dạo của phố.
func _end() -> void:
	var r := run
	run = {}
	for k: String in ["c", "mate"]:
		if r.has(k) and is_instance_valid(r[k]):
			var c := r[k] as Crowd.Citizen
			if c.dead:
				continue
			c.kind = "walker"
			c.path = []
			c.wait = 1.5
			c.speed = SPEED
			if is_instance_valid(r["cr"]):
				c.at = (r["cr"] as Crowd)._nearest_node(c.global_position)


func _fail(why: String) -> void:
	_end()
	_cool = Time.get_ticks_msec() + RETRY_MS
	if why != "":
		Game.say(why)


func _done(cr: Crowd) -> void:
	var q: Dictionary = run["q"]
	var clean := float(run["peak"]) < 0.35
	_end()
	quests.call("_complete", q, 150 if clean else 0, tr("  (không để lộ: +150)") if clean else "")
	var inn: Tavern = (world.get("halls") as Halls).inn
	if inn != null:
		inn.overhear({"isl": cr.isl}, 95)
