class_name SilentKill
extends Node
## AN2: hạ gục êm từ mép và từ chỗ nấp (hạ từ trên cao và đồ lén lút đã có ở world.gd / gadgets.gd).
##  - Bám vách sát mép ("wall") hoặc bám lan can tàu địch ("hull"): F với tay kéo lính đứng sát mép ngã ra ngoài. Người ngã
##    đi vòng qua bên cạnh mình rồi rơi thật: chạm đất thì nằm lại, rơi xuống nước thì chìm.
##  - Cúi trong bụi rậm: F kéo lính đi ngang vào bụi. Xác nằm trong bụi, đồng bọn đi qua không thấy.
## Người đang bị kéo có cờ `flung`: Fighter thôi tự chạy, mọi chuyển động ở đây.

const REACH_UP := Vector2(1.0, 2.75)   # mép cao hơn chân mình chừng này mới với tới
const GRAB := 0.30                      # giây: tay chạm người
const OVER := 0.34                      # giây: lôi qua mép
const OVER_RAIL := 0.46                 # giây: lật ngửa qua lan can (lưng đổ trước, chân nhấc sau)
const PULL := 0.50                      # giây: lôi vào bụi
const SIDE := 1.0                       # người ngã đi cách mình chừng này sang bên
const G := 11.0

var world: Node
var flights: Array = []


func _init(w: Node) -> void:
	world = w
	name = "SilentKill"
	process_physics_priority = 12       # sau người chơi (10)


# ================= Tìm mục tiêu =================

## {} hoặc {f, kind, side, text, ...}. kind: "mep" mép vách, "man" mạn tàu, "bui" bụi rậm.
func find() -> Dictionary:
	var ch: PlayerCharacter = world.get("character")
	var lk: Lurk = world.get("lurk")
	if lk != null and not lk.tuck.is_empty():
		return lk.prey()
	if ch == null or not ch.alive or not ch.active or ch._act_t > 0.0 or ch.deed.on:
		return {}
	match ch.level:
		"wall":
			return _at_ledge(ch)
		"hull":
			return _at_rail(ch)
		"land":
			if ch.crouching and ch.in_bush and ch.ship == null:
				return _at_bush(ch)
	return {}


func _calm(f: Fighter) -> bool:
	return f.alive and f.team == "enemy" and not f.flung and f.state != "combat" and f.state != "surrender"


func _near(ship: Ship) -> Array:
	var out: Array = []
	for c_v: Variant in world.get("combatants"):
		if is_instance_valid(c_v) and c_v is Fighter and (c_v as Fighter).ship == ship and _calm(c_v):
			out.append(c_v)
	return out


func _at_ledge(ch: PlayerCharacter) -> Dictionary:
	var foes := _near(null)
	if foes.is_empty():
		return {}
	var at := ch.global_position
	var close := false
	for f: Fighter in foes:
		close = close or f.global_position.distance_to(at + Vector3(0, 1.8, 0)) < 2.6
	if not close:
		return {}
	var n := ch._wall_n
	var right := Vector3(n.z, 0, -n.x)
	var ledge := ch._find_ledge(at + Vector3(0, 1.1, 0) - n * 0.3, n, at.y + 2.6)
	if ledge.is_empty():
		return {}
	var top: Vector3 = ledge["pos"]
	if top.y - at.y < REACH_UP.x or top.y - at.y > REACH_UP.y:
		return {}
	var best := {}
	var bd := 1.5
	for f: Fighter in foes:
		var to := f.global_position - top
		if absf(to.y) > 0.7:
			continue
		var lat := to.dot(right)
		var deep := -to.dot(n)
		var d := Vector2(lat, deep).length()
		if d > bd or deep < -0.6 or absf(lat) > 1.2:
			continue
		# Chọn bên có khoảng trống phía dưới mép để người rơi xuống.
		var first := signf(lat) if absf(lat) > 0.1 else 1.0
		for s: float in [first, -first]:
			var out := top + n * 1.1 + right * s * SIDE
			if float(world.call("terrain_height", out)) < top.y - 1.4:
				bd = d
				best = {"f": f, "kind": "mep", "side": s, "n": n, "right": right, "top": top, "text": tr("[F] hoặc chuột trái: Kéo ngã khỏi mép")}
				break
	return best


## Chỗ tiếng huýt gọi lính tới: chỗ mình đứng, hoặc mép ngay trên đầu nếu đang bám vách.
func lure_spot() -> Vector3:
	var ch: PlayerCharacter = world.get("character")
	var lk: Lurk = world.get("lurk")
	if lk != null and not lk.tuck.is_empty():
		return lk.lure_at()      # đang nấp trong rơm: gọi tới mép, không phải giữa đống
	if ch.level == "wall":
		var n := ch._wall_n
		var ledge := ch._find_ledge(ch.global_position + Vector3(0, 1.1, 0) - n * 0.3, n, ch.global_position.y + 2.6)
		if not ledge.is_empty():
			return (ledge["pos"] as Vector3) - n * 0.2
	return ch.global_position


func _at_rail(ch: PlayerCharacter) -> Dictionary:
	var s: Ship = ch.ship
	var p: Dictionary = s.prof
	var rail: float = ShipBuilder.deck_y(p, ch._hull_tt) + float(p.bul)
	if ch.local.y + 1.8 < rail - 0.5:
		return {}
	var best := {}
	var bd := 1.3
	for f: Fighter in _near(s):
		if not f.trav.is_empty() or ShipLayout.deck_of(p, f.position) != 0 or ShipLayout.in_cabin(p, f.position) or f.position.y > rail + 0.4:
			continue
		var dz := f.position.z - ch.local.z
		var gap := ShipLayout.deck_half_width(p, f.position.z) - f.position.x * ch._hull_side
		if absf(dz) > bd or gap > 1.5:
			continue
		bd = absf(dz)
		var side := signf(dz) if absf(dz) > 0.1 else 1.0
		best = {"f": f, "kind": "man", "side": side, "rail": rail, "text": tr("[F] hoặc chuột trái: Kéo ngã qua lan can")}
	return best


func _at_bush(ch: PlayerCharacter) -> Dictionary:
	var best := {}
	var bd := 2.7
	for f: Fighter in _near(null):
		var to := f.global_position - ch.global_position
		var d := Vector2(to.x, to.z).length()
		if absf(to.y) > 1.2 or d >= bd or d < 0.05:
			continue
		if world.call("_solid_between", ch.global_position + Vector3(0, 1.0, 0), f.global_position + Vector3(0, 1.0, 0)):
			continue
		bd = d
		best = {"f": f, "kind": "bui", "text": tr("[F] hoặc chuột trái: Kéo vào bụi")}
	return best


# ================= Ra tay =================

func go(t: Dictionary) -> void:
	if not is_instance_valid(t["f"]):
		return
	if t["f"] is Crowd.Citizen:
		# Lính tuần trong phố: thành Fighter rồi mới kéo.
		t["f"] = (t["cr"] as Crowd)._turn_hostile(t["f"], world.get("character"), true)
	var f: Fighter = t["f"]
	if not is_instance_valid(f) or not _calm(f):
		return
	var ch: PlayerCharacter = world.get("character")
	t["t"] = 0.0
	t["hit"] = false
	t["p0"] = f.position
	t["yaw0"] = f.rotation.y
	t["v"] = Vector3.ZERO
	t["wet"] = -1.0
	f.flung = true
	match str(t["kind"]):
		"mep":
			var n: Vector3 = t["n"]
			t["yaw"] = atan2(-n.x, -n.z)         # lưng quay ra mép: ngã ngửa ra ngoài
			t["mid"] = (t["top"] as Vector3) + n * 0.55 + (t["right"] as Vector3) * float(t["side"]) * SIDE + Vector3(0, 0.12, 0)
			ch.yank(float(t["side"]))
		"man":
			var p: Dictionary = f.ship.prof
			var hs := ch._hull_side
			var z := ch.local.z + float(t["side"]) * SIDE
			t["yaw"] = atan2(-hs, 0.0)
			t["mid"] = Vector3(hs * (ShipBuilder.half_breadth(p, ShipLayout.t_of(p, z), float(t["rail"])) + 0.45), float(t["rail"]) + 0.1, z)
			# Bên phải của mình lúc quay mặt vào mạn: mạn phải (+X) là +Z... tính như ở vách.
			ch.yank(float(t["side"]) * -hs)
		"bui":
			var to := f.global_position - ch.global_position
			to.y = 0.0
			var dir := to.normalized()
			var perp := Vector3(dir.z, 0, -dir.x)
			var s := 1.0
			var isl: Island = world.get("_land_island")
			# Lôi về phía giữa bụi cho khuất; vướng đồ thì sang bên kia.
			for b: Dictionary in world.call("island_list", isl, "bushes"):
				var bc: Vector3 = b["pos"]
				if Vector2(bc.x - ch.global_position.x, bc.z - ch.global_position.z).length() < float(b["radius"]):
					s = 1.0 if (bc - ch.global_position).dot(perp) >= 0.0 else -1.0
			perp *= s
			s = 1.0
			if is_instance_valid(isl):
				var q := ch.global_position + perp * 0.8 - dir * 0.3 - isl.position
				if not isl.clear_at(Vector2(q.x, q.z), 0.4):
					s = -1.0
			t["yaw"] = atan2(dir.x, dir.z)       # mặt quay ra ngoài, bị lôi ngửa vào trong
			t["mid"] = ch.global_position + dir * 0.35 + perp * s * 0.72
			ch.yaw = atan2(dir.x, dir.z)
			ch.human.rotation = Vector3(0, ch.yaw, 0)
			ch._act_t = GRAB + PULL + 0.25
			ch.break_act()
			_reach(ch, f, signf((perp * s).dot(Vector3(dir.z, 0, -dir.x))))
		"rom":
			var lk: Lurk = world.get("lurk")
			var to2 := (f.global_position - (t["c"] as Vector3)) * Vector3(1, 0, 1)
			var dir2 := to2.normalized()
			t["yaw"] = atan2(dir2.x, dir2.z)
			t["mid"] = lk.reach_out(dir2)
			_reach(ch, f, -1.0)
	f.human.restart(Human.A_HIT, 0.1, 0.9)
	Sfx.play("sword_swing", ch.global_position, -16.0)
	flights.append(t)


## Hai tay chìa ra túm áo rồi giật về bên mình. s: +1 = giật sang trái mình.
func _reach(ch: PlayerCharacter, f: Fighter, s: float) -> void:
	var act: HumanAct = ch.human.acts()
	if act == null:
		return
	var out := Vector3(0.0, 0.25, 0.97)
	var back := Vector3(s * 0.30, 0.80, 0.18)
	act.start({"name": "keo_vao", "dur": GRAB + PULL + 0.2, "in": 0.08, "out": 0.2, "kind": "deed",
		"R": [ActDefs.a(0.0), ActDefs.k(GRAB * 0.8, "c", Vector3(-0.15, 1.25, 0.62), out, Vector3(0.7, -0.5, 0.2), 0.3, true),
			ActDefs.k(GRAB + 0.05, "c", Vector3(-0.14, 1.25, 0.60), out, Vector3(0.7, -0.5, 0.2), 0.95, true),
			ActDefs.k(GRAB + PULL * 0.7, "c", back + Vector3(-0.12, 0.10, 0.06), Vector3(s * 0.6, -0.2, 0.7), Vector3(0.6, -0.6, 0.1), 0.95), ActDefs.a(GRAB + PULL + 0.2)],
		"L": [ActDefs.a(0.0), ActDefs.k(GRAB * 0.8, "c", Vector3(0.15, 1.20, 0.60), out, Vector3(-0.7, -0.5, 0.2), 0.3, true),
			ActDefs.k(GRAB + 0.05, "c", Vector3(0.14, 1.20, 0.58), out, Vector3(-0.7, -0.5, 0.2), 0.95, true),
			ActDefs.k(GRAB + PULL * 0.7, "c", back + Vector3(0.12, 0.10, 0.06), Vector3(s * 0.6, -0.2, 0.7), Vector3(-0.6, -0.6, 0.1), 0.95), ActDefs.a(GRAB + PULL + 0.2)],
		"spine": [[0.0, 0, 0, 0], [GRAB, 0.30, 0, 0], [GRAB + PULL * 0.7, -0.05, s * 0.45, 0], [GRAB + PULL + 0.2, 0, 0, 0]]})


# ================= Người bị kéo =================

func _physics_process(delta: float) -> void:
	for t: Dictionary in flights.duplicate():
		var f_v: Variant = t["f"]
		if not is_instance_valid(f_v) or _step(t, f_v, delta):
			flights.erase(t)


## Một bước của người đang bị kéo / đang rơi. Trả về true khi xong.
func _step(t: Dictionary, f: Fighter, delta: float) -> bool:
	t["t"] = float(t["t"]) + delta
	var k: float = t["t"]
	f.rotation.y = lerp_angle(float(t["yaw0"]), float(t["yaw"]), smoothstep(0.05, GRAB, k))
	if k < GRAB:
		return false
	if not t["hit"]:
		t["hit"] = true
		f.hurt(9999.0, world.get("character"), "stealth")
		f.human.restart(Human.A_DEATH, 0.08, {"mep": 2.1, "man": 3.4, "bui": 1.5, "rom": 1.5}[str(t["kind"])])
	var a: Vector3 = t["p0"]
	var b: Vector3 = t["mid"]
	if str(t["kind"]) in ["bui", "rom"]:
		var u := clampf((k - GRAB) / PULL, 0.0, 1.0)
		var q := a.lerp(b, smoothstep(0.0, 1.0, u))
		q.y = float(world.call("terrain_height", q))
		f.position = q
		if u < 1.0:
			return false
		if str(t["kind"]) == "rom":
			f.visible = false         # vùi hẳn trong rơm
			(world.get("lurk") as Lurk).pull_done()
		f.set_meta("found", true)       # khuất trong bụi: đồng bọn không thấy
		_rustle(f.global_position)
		f.flung = false
		return true
	var o := clampf((k - GRAB) / (OVER if str(t["kind"]) == "mep" else OVER_RAIL), 0.0, 1.0)
	if o < 1.0:
		var q2 := a.lerp(b, o)
		# Qua lan can: nhấc lên trước rồi mới ra ngoài.
		if str(t["kind"]) == "man":
			q2.x = lerpf(a.x, b.x, smoothstep(0.45, 1.0, o))
			q2.y = lerpf(a.y, b.y, smoothstep(0.12, 0.75, o))
		else:
			q2.y += sin(o * PI) * 0.12
		f.position = q2
		return false
	if not t.has("free"):
		t["free"] = true
		var dir := Vector3.ZERO
		if f.ship != null:
			var s := f.ship
			dir = s.visual.global_basis * Vector3(signf(b.x), 0, 0)
			var gp := f.global_position
			var fwd := f.global_basis.z
			f.reparent(world, false)
			f.ship = null
			f.global_position = gp
			f.rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)
			t["yaw"] = f.rotation.y
		else:
			dir = t["n"]
		t["yaw0"] = t["yaw"]
		dir.y = 0.0
		t["v"] = dir.normalized() * 2.2 + Vector3(0, 0.6, 0)
	return _fall(t, f, delta)


func _fall(t: Dictionary, f: Fighter, delta: float) -> bool:
	var v: Vector3 = t["v"]
	var p := f.global_position
	if float(t["wet"]) >= 0.0:
		# Dưới nước: chìm dần rồi biến mất.
		t["wet"] = float(t["wet"]) + delta
		var bed := float(world.call("terrain_height", p))
		f.global_position.y = maxf(bed, p.y - (3.0 if float(t["wet"]) < 0.4 else 0.9) * delta)
		if float(t["wet"]) > 14.0:
			(world.get("combatants") as Array).erase(f)
			f.queue_free()
			return true
		return false
	v.y -= G * delta
	var to := p + v * delta
	var ground := float(world.call("terrain_height", to))
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), to + Vector3(0, -0.02, 0), 1)
	var hit := f.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.5:
		ground = maxf(ground, (hit["position"] as Vector3).y)
	var sea := Waves.height(to.x, to.z)
	if to.y < sea - 0.2 and ground < sea - 0.8:
		t["wet"] = 0.0
		FX.splash(world, Vector3(to.x, sea, to.z), 1.0)
		Sfx.play("splash", to, -4.0)
		f.global_position = to
		return false
	if to.y > ground:
		t["v"] = v
		f.global_position = to
		return float(t["t"]) > 12.0
	to.y = ground
	f.global_position = to
	# Rơi trúng sườn dốc thì trượt tiếp tới chỗ nằm được.
	var flat := Vector3(v.x, 0, v.z).normalized()
	var ahead := float(world.call("terrain_height", to + flat * 1.2))
	if ground - ahead > 1.0 and float(t["t"]) < 6.0:
		t["v"] = flat * 2.6
		return false
	Sfx.play("jump_land", to, 0.0)
	f.flung = false
	return true


func _rustle(at: Vector3) -> void:
	Sfx.play("step_grass", at, 0.0)
