class_name PortBattery
extends Node3D
## AE7: pháo phòng thủ cảng. Vài khẩu đại pháo trên bờ quay ra biển, mỗi khẩu một lính đứng pháo.
## Chỉ bắn tàu cướp biển trong tầm (kể cả đang đánh tàu người chơi đậu ở cảng). Tàu tuần tra là người nhà của
## cảng: cảng không bao giờ bắn, nên đang bị truy nã thì cảng không che cho mình. Đạn thật (cannonball.gd),
## không đổi người được tính công (cannonball.helper). Node là con của đảo, toạ độ cục bộ của đảo.

const Cannonball := preload("res://scripts/cannonball.gd")
const RANGE := 320.0
const RELOAD := 6.5
const DMG := 14.0
const GUNS := 3
const ARC := 1.25            # xoay được mỗi bên quanh hướng ra biển (rad)
const TURN := 0.8            # tốc độ xoay nòng (rad/giây)
const PAD := 4.4             # cạnh bệ pháo
const COL_R := 1.45          # vòng va chạm ôm khẩu pháo đang xoay và người lính
const SIDE := [36.0, -36.0, 50.0, -50.0, 64.0, -64.0, 80.0, -80.0, 28.0, -28.0, 98.0, -98.0, 120.0, -120.0]

var world: Node
var isl: Island
var guns: Array = []         # [{pivot, yaw0, t, man}]
var fired := 0               # số phát đã bắn (kịch bản thử đọc)
var _say_t := 0.0
var _scan_t := 0.0
var _near := false           # có tàu cướp biển quanh cảng
var _rng := RandomNumberGenerator.new()


static func create(w: Node, island: Island) -> PortBattery:
	var b := PortBattery.new()
	b.world = w
	b.isl = island
	b.name = "PortBattery"
	island.add_child(b)
	b._build()
	return b


## Chỗ đặt: hai bên cầu tàu, lùi vào sau mép nước; đất bằng, không đè nhà / đường / người, trước nòng trống.
func _spots() -> Array:
	var out := isl.port_dir
	var side := Vector2(-out.y, out.x)
	var found: Array = []
	for pass_i in 2:
		var flat := 0.45 if pass_i == 0 else 0.8
		for b: float in SIDE:
			if found.size() >= GUNS:
				return found
			var edge := isl.shore_r + 60.0
			while edge > isl.shore_r - 110.0:
				var e := out * edge + side * b
				if isl.height_local(e.x, e.y) > 1.25:
					break
				edge -= 1.0
			var back := 4.0
			while back <= (20.0 if pass_i == 0 else 34.0):
				var p := out * (edge - back) + side * b
				back += 1.0
				if not _fits(p, out, flat):
					continue
				var close := false
				for o: Vector2 in found:
					close = close or o.distance_to(p) < 12.0
				if not close:
					found.append(p)
					break
	return found


func _fits(p: Vector2, out: Vector2, flat: float) -> bool:
	var lo := 1e9
	var hi := -1e9
	for dx: float in [-2.2, 0.0, 2.2]:
		for dz: float in [-2.2, 0.0, 2.2]:
			var h := isl.height_local(p.x + dx, p.y + dz)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if lo < 1.1 or hi - lo > flat or not isl.is_free(p, 3.1) or isl.near_strip(p, 3.0):
		return false
	# Bụi rậm không có va chạm: đạn sẽ xuyên qua lá, nên không đặt pháo sau bụi.
	for b: Dictionary in isl.bushes:
		var bp: Vector3 = b["pos"]
		var rel := Vector2(bp.x - isl.position.x, bp.z - isl.position.z) - p
		if rel.length() < 14.0 and rel.dot(out) > 0.0:
			return false
	# Trước nòng: không đồi chắn, không nhà / tường cao sát miệng pháo.
	for k in range(4, 40, 3):
		var q := p + out * float(k)
		if isl.height_local(q.x, q.y) > hi + 0.6:
			return false
		if k < 16 and not isl.clear_at(q, 0.6):
			return false
	return true


func _build() -> void:
	_rng.seed = int(isl.def["seed"]) + 733
	var out := isl.port_dir
	var yaw := atan2(out.x, out.y)
	var bs := Basis(Vector3.UP, yaw)
	var i := 0
	for p: Vector2 in _spots():
		var y := isl.height_local(p.x, p.y)
		for dx: float in [-1.6, 1.6]:
			for dz: float in [-1.6, 1.6]:
				y = maxf(y, isl.height_local(p.x + dx, p.y + dz) - 0.12)
		var at := Vector3(p.x, y, p.y)
		var kit := OutpostKit.new().setup(isl, self, func(_q: Vector2) -> float: return y, at, int(isl.def["seed"]) + i)
		var P := func(x: float, z: float) -> Vector2:
			var v := bs * Vector3(x, 0, z)
			return p + Vector2(v.x, v.z)
		# Bệ đá lát chìm xuống đất, gờ gỗ quanh mép.
		kit.bt.box(GeoKit.mat("stone_paving", Color(0.80, 0.75, 0.66)), Vector3(PAD, 1.3, PAD), Transform3D(bs, at + Vector3(0, -0.6, 0)), 0.06)
		for s: float in [-1.0, 1.0]:
			kit.bt.box(OutpostKit.m_timber(), Vector3(0.22, 0.16, PAD), Transform3D(bs, at + bs * Vector3(s * (PAD * 0.5 - 0.11), 0.09, 0)), 0.03)
		# Sọt đất thấp hơn nòng: xoay hết cung vẫn bắn qua được.
		for s: float in [-1.0, 1.0]:
			kit.gabion(P.call(s * 1.65, 1.85), 0.46, 0.62)
			kit.gabion(P.call(s * 2.35, 0.95), 0.4, 0.55)
		kit.balls(P.call(-1.7, -1.5), yaw)
		kit.kegs(P.call(1.6, -1.6), 2)
		kit.flush("PortGun")
		isl.tag("port_gun")
		isl._collide_cyl(at, COL_R, 1.5)
		# Khẩu pháo và người lính xoay cùng nhau.
		var pivot := Node3D.new()
		pivot.position = at
		pivot.rotation.y = yaw
		add_child(pivot)
		var gk := OutpostKit.new().setup(isl, pivot, func(_q: Vector2) -> float: return 0.0, Vector3.ZERO, i)
		gk.cannon_shape(Vector3(0, 0.03, 0), 0.0)
		gk.flush("PortCannon")
		var man := Human.create(HumanOutfit.linh_o(isl), int(isl.def["seed"]) * 7 + i, 0)
		pivot.add_child(man)
		man.position = Vector3(0.82, 0.03, -0.78)
		man.rotation.y = PI          # model nhìn về -Z, nòng chĩa +Z
		man.play("Idle")
		guns.append({"pivot": pivot, "yaw0": yaw, "t": _rng.randf_range(1.0, RELOAD), "man": man})
		i += 1


static func is_raider(s: Ship) -> bool:
	return s != null and is_instance_valid(s) and s.faction == "pirate" and not s.sinking and not s.has_meta("doomed") and not s.boarded


func _muzzle(pivot: Node3D, yaw: float) -> Vector3:
	return pivot.global_position + Vector3(0, 0.75, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 1.7


## Tàu cướp biển gần nhất nằm trong tầm và trong cung xoay của khẩu này.
func _pick(g: Dictionary) -> Ship:
	var pivot: Node3D = g.pivot
	var best: Ship = null
	var bd := RANGE
	for e_v in world.get("enemies"):
		if not is_instance_valid(e_v) or not is_raider(e_v):
			continue
		var e: Ship = e_v
		var to := e.global_position - pivot.global_position
		var d := Vector2(to.x, to.z).length()
		if d < bd and absf(wrapf(atan2(to.x, to.z) - float(g.yaw0), -PI, PI)) < ARC:
			bd = d
			best = e
	return best


## Đường đạn từ from với vận tốc v có tới được tàu `target` mà không vướng nhà, đất hay tàu khác không.
func _path_clear(from: Vector3, v: Vector3, dist: float, target: Ship) -> bool:
	var space := get_world_3d().direct_space_state
	var total := dist / maxf(1.0, Vector2(v.x, v.z).length())
	var prev := from
	for i in range(1, 13):
		var t := total * i / 12.0
		var p := from + v * t + Vector3(0, -0.5 * Game.BALL_GRAV * t * t, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(prev, p, 1 | 2))
		if not hit.is_empty():
			return hit["collider"] == target
		prev = p
	return true


func _fire(g: Dictionary, target: Ship, from: Vector3, v: Vector3, dir: Vector3) -> void:
	var ball := Node3D.new()
	ball.set_script(Cannonball)
	ball.set("vel", v)
	ball.set("dmg", DMG)
	ball.set("helper", true)
	world.add_child(ball)
	ball.global_position = from
	fired += 1
	FX.cannon_smoke(world, from, dir)
	Sfx.play("cannon", from, 2.0)
	var man: Human = g.man
	man.restart("PickUp_Table", 0.2)
	if _say_t <= 0.0 and (world.call("focus_position") as Vector3).distance_to(from) < 600.0:
		_say_t = 45.0
		Game.say(tr("Pháo cảng %s nổ súng đánh trả %s!") % [tr(str(isl.def["port"])), target.display_name])


func _physics_process(delta: float) -> void:
	if world == null or guns.is_empty():
		return
	_say_t -= delta
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 1.0
		_near = false
		var here: Vector3 = (guns[0].pivot as Node3D).global_position
		for e_v in world.get("enemies"):
			if is_instance_valid(e_v) and is_raider(e_v) and (e_v as Ship).global_position.distance_to(here) < RANGE + 130.0:
				_near = true
				break
	for g: Dictionary in guns:
		g.t = maxf(0.0, float(g.t) - delta)
		var pivot: Node3D = g.pivot
		var target := _pick(g) if _near else null
		var want := float(g.yaw0)
		var from := Vector3.ZERO
		var v := Vector3.ZERO
		var dist := 0.0
		if target != null:
			from = _muzzle(pivot, pivot.rotation.y)
			var lead := target.global_position + target.velocity * (from.distance_to(target.global_position) / Game.BALL_SPEED)
			var to := lead - from
			to.y = 0.0
			dist = to.length()
			want = atan2(to.x, to.z)
		var diff := wrapf(want - pivot.rotation.y, -PI, PI)
		pivot.rotation.y += clampf(diff, -TURN * delta, TURN * delta)
		var man: Human = g.man
		if float(g.t) < RELOAD - 1.6 and man.current() == "PickUp_Table":
			man.play("Idle")
		if target == null or float(g.t) > 0.0 or absf(diff) > 0.04:
			continue
		var dir := Vector3(sin(want), 0, cos(want)).rotated(Vector3.UP, _rng.randf_range(-0.03, 0.03))
		var elev := Fort._solve_elev(dist, target.global_position.y + 1.5 - from.y) + _rng.randf_range(-0.012, 0.012)
		v = (dir * cos(elev) + Vector3.UP * sin(elev)).normalized() * Game.BALL_SPEED
		if _path_clear(from, v, dist, target):
			g.t = RELOAD + _rng.randf_range(-0.6, 0.6)
			_fire(g, target, from, v, dir)
		else:
			g.t = 1.0
