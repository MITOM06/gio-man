class_name Convoy
extends Node
## AN5: đoàn tàu chở hàng. Hai tàu buôn nối đuôi nhau, hai tàu tuần tra kẹp hai bên, đi về một cảng.
## Chỉ có một đoàn trên biển mỗi lúc, dùng chung hạn mức MAX_ENEMIES. Giữ hàng và đi theo tuyến: EnemyAI (lead, slot, course).

const EnemyAI := preload("res://scripts/enemy_ai.gd")
const FIRST := 150.0              # giây trên biển trước đoàn đầu tiên
const EVERY := Vector2(300.0, 540.0)
const SHIPS := 4
const LANE := 3200.0              # nhìn trước chừng này mét của tuyến
const NEAR := Vector2(500.0, 1200.0)   # tuyến đi ngang người chơi ở khoảng này
const SIDE := 95.0                # tàu hộ tống cách tàu dẫn (cộng nửa bề ngang hai tàu)
const GAP := 75.0                 # khoảng trống giữa hai tàu hàng nối đuôi
const SIGHT := 1000.0
const CARGO := [["hai_thuong", "hai_yen"], ["hai_thuong", "hai_thuong"], ["dong_an", "hai_thuong"]]    # [tàu dẫn, tàu sau] theo cỡ vùng biển

var world: Node
var ships: Array = []             # tàu đã vào đoàn, tàu dẫn đứng đầu
var dest: Island
var wait := FIRST
var _tick := 0.0
var _coming := 0                  # tàu còn đang dựng
var _said := false


func setup(w: Node) -> void:
	world = w


func active() -> bool:
	return _coming > 0 or not ships.is_empty()


func lead() -> Ship:
	return null if ships.is_empty() else ships[0]


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	if not active():
		# Kịch bản thử, trùm, hạm đội tắt việc tự thả tàu (_spawn_t rất lớn): không thả đoàn.
		if int(world.get("mode")) != int(world.Mode.SAIL) or float(world.get("_spawn_t")) > float(world.SPAWN_EVERY):
			return
		wait -= 1.0
		if wait <= 0.0:
			wait = 20.0
			if (world.get("enemies") as Array).size() + (world.get("_spawn_queue") as Array).size() + SHIPS <= int(world.MAX_ENEMIES) \
					and not bool(world.call("_hostiles_near", 700.0)):
				launch()
		return
	_coming = (world.get("_spawn_queue") as Array).filter(func(p: Dictionary) -> bool: return p.has("convoy")).size()
	var was: Variant = null if ships.is_empty() else ships[0]
	_prune()
	if ships.is_empty():
		if _coming == 0:
			_end()
		return
	if lead() != was:
		if lead().faction != "merchant":
			_end()                # hết tàu hàng: tàu hộ tống thành tàu tuần tra thường
			return
		_form()
	var ai: Node = lead().get_meta("ai")
	if (ai.get("course") as Array).is_empty():
		_next_leg(ai)
	_sight()


func _prune() -> void:
	ships = ships.filter(func(s: Variant) -> bool: return is_instance_valid(s) and not (s as Ship).sinking and not (s as Ship).boarded)


func _end() -> void:
	for s: Ship in ships:
		(s.get_meta("ai") as Node).set("lead", null)
	ships = []
	dest = null
	_said = false
	wait = randf_range(EVERY.x, EVERY.y)


## Chọn tuyến đi ngang người chơi rồi xếp bốn tàu vào hàng đợi dựng. false = lần này không có tuyến thoáng.
func launch() -> bool:
	var me: Vector3 = world.call("focus_position")
	for attempt in 40:
		var a := randf() * TAU
		var from := me + Vector3(cos(a), 0, sin(a)) * randf_range(1000.0, 1700.0)
		var leg := _leg(from)
		if leg.is_empty():
			continue
		var dir: Vector3 = ((leg["to"] as Vector3) - from).normalized()
		var rel := me - from
		var pass_d := absf(rel.cross(dir).y)
		if from.distance_to(leg["to"]) < 1800.0 or rel.dot(dir) < 200.0 or pass_d < NEAR.x or pass_d > NEAR.y:
			continue
		if not bool(world.call("is_open_sea", from, 260.0)) or Game.edge_dist(from) > Game.WORLD_RADIUS - 300.0:
			continue
		dest = leg["isl"]
		var nat := str(Nations.PORT_NATION.get(str(dest.def["id"]), Nations.NATIONS[randi() % Nations.NATIONS.size()]))
		var n := 0
		# Cỡ tàu theo vùng biển như mọi tàu khác, nhưng tàu hàng của đoàn phải là tàu chở hàng thật.
		var grade := Nations.tier_at(from, (world.get("islands")[0] as Island).position, "merchant")
		var hulls: Array = CARGO[0 if grade < 3 else (1 if grade < 6 else 2)]
		var keep: int = world.get("spawn_tier")
		for role: String in ["dan", "hang", "tong", "tong"]:
			var goods := role in ["dan", "hang"]
			world.set("spawn_tier", Game.ship_index(str(hulls[0 if role == "dan" else 1])) if goods else keep)
			var plan: Dictionary = world.call("_plan_enemy", false, "merchant" if goods else "navy", from, nat, -1)
			world.set("spawn_tier", keep)
			if plan.is_empty():
				continue
			plan["pos"] = from
			plan["soon"] = true
			plan["convoy"] = {"dir": dir, "to": leg["to"]}
			(world.get("_spawn_queue") as Array).append(plan)
			n += 1
		_coming = n
		return n > 0
	return false


func _clear(from: Vector3, dir: Vector3, far: float) -> bool:
	var s := 0.0
	while s <= far:
		var p := from + dir * s
		if not bool(world.call("is_open_sea", p, 220.0)) or Game.edge_dist(p) > Game.WORLD_RADIUS - 350.0:
			return false
		s += 110.0
	return true


## Chặng thẳng từ `from` về phía một cảng, biển thoáng suốt: {isl, to} hoặc {}.
func _leg(from: Vector3, ahead := Vector3.ZERO) -> Dictionary:
	var ports: Array = (world.get("islands") as Array).filter(func(i: Island) -> bool: return i.has_port and i.pier_end.distance_to(from) > 1400.0)
	ports.shuffle()
	for isl: Island in ports:
		var goal := isl.pier_end
		goal.y = 0.0
		var d := from.distance_to(goal)
		var dir := (goal - from).normalized()
		if ahead != Vector3.ZERO and dir.dot(ahead) < 0.5:
			continue
		var far := minf(d - isl.bound - 350.0, LANE)
		if far < 900.0:
			continue
		if _clear(from, dir, far):
			return {"isl": isl, "to": from + dir * far}
	return {}


func _next_leg(ai: Node) -> void:
	var s := lead()
	var leg := _leg(s.global_position, s.forward())
	if not leg.is_empty():
		dest = leg["isl"]
		ai.set("course", [leg["to"]])
		return
	# Không cảng nào thoáng phía trước: đi tiếp gần đúng hướng cũ, bẻ dần. Quay ngoắt thì cả đoàn rối vào nhau.
	for a: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.9, -1.9]:
		var dir := s.forward().rotated(Vector3.UP, a)
		if _clear(s.global_position, dir, 900.0):
			ai.set("course", [s.global_position + dir * 900.0])
			return


## world._pump_spawns gọi khi một tàu của đoàn đã dựng xong.
func joined(s: Ship, plan: Dictionary) -> void:
	var info: Dictionary = plan["convoy"]
	var dir: Vector3 = info["dir"]
	s.rotation.y = atan2(-dir.x, -dir.z)
	_prune()
	ships.append(s)
	ships.sort_custom(func(a: Ship, b: Ship) -> bool: return a.faction == "merchant" and b.faction != "merchant")
	_form()
	if s == lead():
		(s.get_meta("ai") as Node).set("course", [info["to"]])
		return
	# Tàu dẫn ra trước và đã đi một đoạn: vào thẳng chỗ của mình. Cách người chơi hơn 700 m nên không ai thấy.
	var at := EnemyAI.station(lead(), (s.get_meta("ai") as Node).get("slot"))
	if bool(world.call("is_open_sea", at, 60.0)) and at.distance_to(world.call("focus_position")) > 700.0:
		s.global_position = Vector3(at.x, s.global_position.y, at.z)
		s.rotation.y = lead().rotation.y
		s.speed = lead().speed


## Chỗ của từng tàu trong đội hình, tính theo cỡ tàu.
func _form() -> void:
	var l := lead()
	(l.get_meta("ai") as Node).set("lead", null)
	var back := l.half_len
	var tail := 0.0
	var sides := 0
	for i in range(1, ships.size()):
		var s: Ship = ships[i]
		var ai: Node = s.get_meta("ai")
		if s.faction == "merchant":
			back += GAP + s.half_len
			tail = back
			ai.set("slot", Vector3(0, 0, back))
			back += s.half_len
		else:
			var x := SIDE + l.half_beam + s.half_beam
			ai.set("slot", Vector3(x if sides % 2 == 0 else -x, 0, tail * (0.15 if sides % 2 == 0 else 0.6)))
			sides += 1
		ai.set("lead", l)
		if s.faction != "merchant":
			world.call("_mark_escort", s, l)


func _sight() -> void:
	if _said or _coming > 0 or dest == null or int(world.get("mode")) != int(world.Mode.SAIL):
		return
	if lead().global_position.distance_to(world.call("focus_position")) > SIGHT:
		return
	_said = true
	var goods := ships.filter(func(s: Ship) -> bool: return s.faction == "merchant").size()
	Game.say(tr("Người gác cột buồm báo: đoàn tàu hàng %s đi về phía %s, %d tàu hàng, %d tàu hộ tống.") % [
		tr(Nations.name_of(lead().nation)), tr(str(dest.def.get("port", dest.def["name"]))), goods, ships.size() - goods])
