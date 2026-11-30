class_name Hunt
extends Node3D
## Săn cá lớn bằng xuồng và lao móc.
## Cầm lái tới vùng săn, đi chậm, [F] hạ xuồng; trên xuồng: W A S D chèo, chuột phải ngắm, chuột trái ném lao,
## lao có dây nối về xuồng; cá bị móc kéo xuồng theo; ném tiếp để hạ. [F] chèo về tàu. Cá húc 3 lần là lật xuồng.

const ZONES := [
	{"id": "hz_dong", "name": "Bãi săn Mỏm Đông", "pos": Vector3(3700, 0, 1000), "r": 240.0, "kinds": ["white", "ray"]},
	{"id": "hz_bac", "name": "Bãi săn Gió Lạnh", "pos": Vector3(2600, 0, -3200), "r": 240.0, "kinds": ["orca", "white"]},
	{"id": "hz_tay", "name": "Bãi săn Khói Xa", "pos": Vector3(-2200, 0, 3500), "r": 240.0, "kinds": ["ray", "orca"]},
	{"id": "hz_nam", "name": "Bãi săn Răng Trắng", "pos": Vector3(-1500, 0, -3700), "r": 240.0, "kinds": ["white", "white"]},
]
const BOAT_HP := 3
const ROPE := 28.0
const THROW_SPEED := 27.0
const THROW_CD := 1.1
const BASE_DMG := 34.0
const GOLD_PER_HP := 1.2          # hạ cá được chừng này vàng mỗi điểm máu của nó (I2: 2,5 -> 1,2; da, dầu, răng vẫn đủ)

var world: Node
var active := false
var state := "idle"          # idle | lowering | hunting | returning | capsized
var _return_t := 0.0
var zone: Dictionary = {}
var fish: Array = []          # BigFish đang sống / đang nổi
var boat: Node3D
var boat_hp := BOAT_HP
var hooked: BigFish = null
var kills := 0

var _zone_fish := {}          # id vùng -> Array cá
var _cool := {}               # id vùng -> thời gian chờ thả cá mới
var _cam: Camera3D
var _cam_yaw := 0.0
var _cam_pitch := 0.35
var _aiming := false
var _throw_t := 0.0
var _speed := 0.0
var _yaw := 0.0
var _rock := 0.0
var _hunter: Human
var _rowers: Array = []
var _harpoon: Dictionary = {}     # lao đang bay: {node, vel, t}
var _rope_mesh: MeshInstance3D
var _arc_mesh: MeshInstance3D
var _lower: Dictionary = {}
var _done_t := -1.0
var _flip_t := -1.0


func setup(w: Node) -> void:
	world = w
	_cam = Camera3D.new()
	_cam.far = 7000.0
	_cam.near = 0.2
	_cam.fov = 62.0
	add_child(_cam)
	_rope_mesh = _line_node(Color(0.30, 0.22, 0.12))
	_arc_mesh = _line_node(Color(1.0, 0.85, 0.3, 0.85))


func _line_node(c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ---------- Vùng săn ----------

## Vùng săn mà tàu người chơi đang ở trong (hoặc {}).
func zone_at(p: Vector3, extra := 0.0) -> Dictionary:
	for z: Dictionary in ZONES:
		if Vector2(p.x - (z["pos"] as Vector3).x, p.z - (z["pos"] as Vector3).z).length() < float(z["r"]) + extra:
			return z
	return {}


## Có thể hạ xuồng không: tàu trong vùng săn, đi chậm, không áp mạn.
func can_start() -> Dictionary:
	var s: Ship = world.get("player_ship")
	if active or not is_instance_valid(s) or s.sinking or s.boarded or absf(s.speed) > 4.0:
		return {}
	return zone_at(s.global_position, 60.0)


func _process(delta: float) -> void:
	if world == null:
		return
	_spawn_fish(delta)
	if not active:
		return
	match state:
		"lowering":
			_do_lowering(delta)
		"hunting", "returning":
			_do_boat(delta)
		"capsized":
			_do_capsize(delta)
	_update_harpoon(delta)
	_draw_rope()
	_update_cam(delta)


# ---------- Cá ----------

func _spawn_fish(delta: float) -> void:
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s):
		return
	for z: Dictionary in ZONES:
		var id := str(z["id"])
		var list: Array = (_zone_fish.get(id, []) as Array).filter(func(f: Variant) -> bool: return is_instance_valid(f))
		_zone_fish[id] = list
		var zp: Vector3 = z["pos"]
		var near := Vector2(s.global_position.x - zp.x, s.global_position.z - zp.z).length() < 1100.0
		if not near:
			if not active or zone.get("id", "") != id:
				for f: Variant in list:
					(f as Node).queue_free()
				_zone_fish[id] = []
			continue
		_cool[id] = maxf(0.0, float(_cool.get(id, 0.0)) - delta)
		var alive_n := list.filter(func(f: Variant) -> bool: return (f as BigFish).alive).size()
		if alive_n < 2 and float(_cool[id]) <= 0.0:
			var kinds: Array = z["kinds"]
			var k: String = kinds[list.size() % kinds.size()]
			var f2 := BigFish.create(k, zp, float(z["r"]), randi())
			world.add_child(f2)
			f2.rammed.connect(_on_rammed)
			f2.died.connect(_on_fish_died)
			list.append(f2)
			fish.append(f2)
			_cool[id] = 40.0
	fish = fish.filter(func(f: Variant) -> bool: return is_instance_valid(f))


func spawn_test_fish(kind: String, at: Vector3) -> BigFish:
	var f := BigFish.create(kind, at, 40.0, randi())
	world.add_child(f)
	f.global_position = at
	f.rammed.connect(_on_rammed)
	f.died.connect(_on_fish_died)
	fish.append(f)
	if active:
		f.boat = boat
	return f


func _on_fish_died(f: BigFish) -> void:
	if f == hooked:
		hooked = null
	kills += 1
	var got: Array = []
	var lt := f.loot()
	for k: String in lt:
		var n := Economy.add_res(k, int(lt[k]))
		if n > 0:
			got.append("%d %s" % [n, tr(Economy.res_name(k)).to_lower()])
	var gold := int(f.max_hp * GOLD_PER_HP)
	Game.add_gold(gold)
	Sfx.play("coin")
	if got.is_empty():
		Game.say(tr("Hạ được %s: +%s vàng (kho đầy, không lấy được hàng).") % [tr(f.display_name), HUD.fmt(gold)])
	else:
		Game.say(tr("Hạ được %s: +%s vàng, %s.") % [tr(f.display_name), HUD.fmt(gold), ", ".join(got)])
	Game.save_game()
	if active and state == "hunting":
		_done_t = 4.0


func _on_rammed(f: BigFish) -> void:
	if not active or state != "hunting":
		return
	boat_hp -= 1
	_rock = 0.6
	Sfx.play("hit", boat.global_position, 6.0)
	FX.splash(world, boat.global_position)
	FX.hull_hit(world, boat.global_position + Vector3(0, 0.5, 0))
	if boat_hp <= 0:
		capsize()
	else:
		Game.say(tr("%s húc vào xuồng! Xuồng còn chịu được %d lần.") % [tr(f.display_name), boat_hp])


# ---------- Bắt đầu / kết thúc ----------

func start(z: Dictionary) -> void:
	var s: Ship = world.get("player_ship")
	zone = z
	active = true
	state = "lowering"
	boat_hp = BOAT_HP
	kills = 0
	hooked = null
	_done_t = -1.0
	s.sail_level = 0
	s.speed = 0.0
	s.anchored = true
	# Xuồng hạ từ mạn phải xuống nước.
	boat = Node3D.new()
	world.add_child(boat)
	var hull := Island.kit("boat-row-large")
	hull.scale = Vector3.ONE * 1.9
	boat.add_child(hull)
	# Mũi xuồng là -Z: người săn đứng ở mũi, hai thuỷ thủ ngồi chèo phía sau.
	_hunter = Human.create("player")
	_hunter.position = Vector3(0, 0.25, -1.7)
	boat.add_child(_hunter)
	_rowers = []
	for i in 2:
		var r := Human.create("sailor", 70 + i)
		r.position = Vector3(0, 0.15, 0.2 + i * 1.2)
		boat.add_child(r)
		r.play(Human.A_SIT, 0.0)
		_rowers.append(r)
	var side := s.right()
	var top := s.global_position + side * (s.half_beam + 0.6) + Vector3(0, float(s.spec["freeboard"]) + 1.2, 0)
	var bottom := s.global_position + side * (s.half_beam + 3.2)
	bottom.y = Waves.height(bottom.x, bottom.z)
	_yaw = s.rotation.y
	boat.global_position = top
	boat.rotation.y = _yaw
	_lower = {"from": top, "to": bottom, "t": 0.0}
	_cam_yaw = _yaw + PI * 0.5
	_cam_pitch = 0.35
	_cam.current = true
	for f: Variant in fish:
		if is_instance_valid(f):
			(f as BigFish).boat = boat
	Sfx.play("creak1", top, -2.0)
	world.get("hud").call("set_prompt", "")
	Game.say(tr("Hạ xuồng xuống %s. Chuột phải ngắm, chuột trái ném lao.") % tr(str(z["name"])))


func _do_lowering(delta: float) -> void:
	_lower["t"] = float(_lower["t"]) + delta / 1.6
	var k := clampf(float(_lower["t"]), 0.0, 1.0)
	var a: Vector3 = _lower["from"]
	var b: Vector3 = _lower["to"]
	# Thả dây ròng rọc: ra ngoài trước rồi hạ xuống.
	var p := a.lerp(b, smoothstep(0.0, 1.0, k))
	p.y = lerpf(a.y, b.y, k * k)
	boat.global_position = p
	_hunter.play(Human.A_IDLE)
	if k >= 1.0:
		state = "hunting"
		FX.splash(world, boat.global_position)
		Sfx.play("splash", boat.global_position, 0.0)


func return_to_ship() -> void:
	if state != "hunting":
		return
	state = "returning"
	_return_t = 0.0
	hooked = null
	_harpoon = {}
	Game.say("Chèo về tàu.")


func capsize() -> void:
	state = "capsized"
	_flip_t = 0.0
	hooked = null
	_harpoon = {}
	Sfx.play("sink", boat.global_position, -2.0)
	Game.say("Xuồng bị lật! Bơi về tàu.")


## Bỏ chuyến săn ngay (tàu chìm, được đón về, hồi sinh): dẹp xuồng, trả điều khiển cho tàu.
func abort() -> void:
	if not active:
		return
	if boat != null:
		boat.queue_free()
		boat = null
	_rowers = []
	_cam.current = false
	_end_hunt()
	world.get("hud").call("set_prompt", "")


func _end_hunt() -> void:
	active = false
	state = "idle"
	hooked = null
	_harpoon = {}
	(_rope_mesh.mesh as ImmediateMesh).clear_surfaces()
	(_arc_mesh.mesh as ImmediateMesh).clear_surfaces()
	for f: Variant in fish:
		if is_instance_valid(f):
			(f as BigFish).boat = null
			(f as BigFish).hooked = false
	world.call("hunt_set_panel", "")


# ---------- Điều khiển xuồng ----------

func _do_boat(delta: float) -> void:
	var blocked: bool = world.call("ui_blocked")
	var iy := 0.0
	var ix := 0.0
	if state == "hunting" and not blocked:
		iy = Input.get_axis("move_back", "move_fwd")
		ix = Input.get_axis("move_left", "move_right")
		_aiming = Input.is_action_pressed("aim")
	else:
		_aiming = false
	var s: Ship = world.get("player_ship")
	if state == "returning" and is_instance_valid(s):
		var dock := s.global_position + s.right() * (s.half_beam + 2.4)
		var to := dock - boat.global_position
		to.y = 0.0
		_return_t += delta
		# Chèo mãi không áp được mạn (vướng đất, quay vòng) thì thuỷ thủ quăng dây kéo lên.
		if to.length() < 3.0 or _return_t > 50.0:
			_finish_aboard()
			return
		var want_yaw := atan2(-to.x, -to.z)
		ix = clampf(-wrapf(want_yaw - _yaw, -PI, PI) * 2.0, -1.0, 1.0)
		iy = clampf(to.length() / 9.0, 0.35, 1.0)     # gần tới thì chèo chậm lại cho khỏi lố
	_throw_t = maxf(0.0, _throw_t - delta)
	_speed = move_toward(_speed, iy * (3.4 if state == "hunting" else 5.0), 2.0 * delta)
	_yaw -= ix * 0.9 * delta * (0.4 + absf(_speed) / 3.4)
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var p := boat.global_position + fwd * _speed * delta
	# Dây căng: cá kéo xuồng.
	if hooked != null and is_instance_valid(hooked) and hooked.alive:
		var to_f := hooked.global_position - p
		to_f.y = 0.0
		var d := to_f.length()
		if d > ROPE:
			var pull := float(BigFish.KINDS[hooked.kind]["pull"])
			p += to_f.normalized() * minf(d - ROPE, pull * delta * 3.0)
			_yaw = lerp_angle(_yaw, atan2(-to_f.x, -to_f.z), 1.0 - exp(-0.8 * delta))
			if randf() < delta * 2.0:
				Sfx.play("climb", p, -6.0)
		if d > ROPE * 2.2:
			hooked.hooked = false
			hooked = null
			Game.say("Dây đứt, cá đã thoát.")
	# Tránh chạy vào thân tàu / đất.
	if float(world.call("terrain_height", p)) > -1.0:
		p = boat.global_position
		_speed = 0.0
	p.y = Waves.height(p.x, p.z) - 0.15
	boat.global_position = p
	_rock = maxf(0.0, _rock - delta)
	var r := sin(Time.get_ticks_msec() * 0.03) * 0.25 * _rock / 0.6
	var hx := Waves.height(p.x + cos(_yaw) * 1.2, p.z - sin(_yaw) * 1.2) - Waves.height(p.x - cos(_yaw) * 1.2, p.z + sin(_yaw) * 1.2)
	boat.rotation = Vector3(0.0, _yaw, atan2(hx, 2.4) * 0.8 + r)
	for rw: Variant in _rowers:
		var h := rw as Human
		h.play(Human.A_SIT)
		h.rotation.y = PI
	if _aiming:
		_hunter.play("Spell_Simple_Idle", 0.15)
		_hunter.rotation.y = wrapf(_cam_yaw - _yaw + PI, -PI, PI) + PI
	elif _hunter.current() != "Spell_Simple_Shoot" or not _hunter.anim.is_playing():
		_hunter.play(Human.A_IDLE)
	_draw_arc()
	if _done_t > 0.0:
		_done_t -= delta
		if _done_t <= 0.0 and state == "hunting":
			return_to_ship()
	_panel()


func _finish_aboard() -> void:
	var s: Ship = world.get("player_ship")
	boat.queue_free()
	boat = null
	_end_hunt()
	world.call("hunt_finish_aboard")
	Game.say("Đã về tàu." if kills == 0 else "Đã về tàu, hàng săn đã chất vào kho.")
	if is_instance_valid(s):
		Sfx.play("climb", s.global_position, -4.0)


func _do_capsize(delta: float) -> void:
	_flip_t += delta
	var k := clampf(_flip_t / 0.8, 0.0, 1.0)
	boat.rotation.z = lerpf(0.0, PI, k)
	var p := boat.global_position
	boat.global_position.y = Waves.height(p.x, p.z) - 0.2 - k * 0.4
	if k >= 1.0 and active:
		for rw: Variant in _rowers:
			(rw as Node).queue_free()
		_rowers = []
		_hunter.queue_free()
		var at := p + Vector3(1.5, 0, 0)
		at.y = Waves.height(at.x, at.z) - 1.0
		var wreck := boat
		boat = null
		_end_hunt()
		world.call("hunt_finish_in_water", at)
		get_tree().create_timer(25.0).timeout.connect(func() -> void:
			if is_instance_valid(wreck):
				wreck.queue_free())


# ---------- Lao móc ----------

func look(dx: float, dy: float) -> void:
	var ls: Vector2 = Settings.look_scale()
	_cam_yaw -= dx * 0.004 * ls.x
	_cam_pitch = clampf(_cam_pitch + dy * 0.003 * ls.y, -0.15, 1.2)


func _throw_dir() -> Vector3:
	var flat := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
	# Camera càng cao thì ném càng gần (góc thấp); thấp thì ném vòng cao, xa hơn.
	var elev := lerpf(0.42, 0.05, clampf(inverse_lerp(-0.15, 1.0, _cam_pitch), 0.0, 1.0))
	return (flat * cos(elev) + Vector3.UP * sin(elev)).normalized()


func _hand() -> Vector3:
	return boat.global_transform * Vector3(0, 1.9, -1.7)


func throw() -> void:
	if state != "hunting" or _throw_t > 0.0 or not _harpoon.is_empty():
		return
	throw_dir(_throw_dir())


## Hướng ném để lao đi qua điểm `point` (thử các góc nâng, mô phỏng đường bay, chọn góc sát nhất).
func aim_at(point: Vector3) -> Vector3:
	var h := _hand()
	var flat := Vector3(point.x - h.x, 0, point.z - h.z).normalized()
	var best := flat
	var bd := 1e9
	for i in 60:
		var e := lerpf(-0.5, 0.9, i / 59.0)
		var d := flat * cos(e) + Vector3.UP * sin(e)
		var p := h
		var v := d * THROW_SPEED
		for k in 80:
			p += v * 0.02
			v.y -= 9.8 * 0.02
			var dd := p.distance_to(point)
			if dd < bd:
				bd = dd
				best = d
	return best


func throw_dir(dir: Vector3) -> void:
	_throw_t = THROW_CD
	var n := Node3D.new()
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = 2.2
	cm.radial_segments = 5
	shaft.mesh = cm
	shaft.rotation.x = PI * 0.5
	shaft.material_override = Human.flat(Color(0.45, 0.32, 0.18), 0.8)
	n.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.07
	tm.height = 0.35
	tm.radial_segments = 6
	tip.mesh = tm
	tip.rotation.x = -PI * 0.5
	tip.position = Vector3(0, 0, -1.25)
	tip.material_override = Human.flat(Color(0.7, 0.7, 0.74), 0.3, 0.8)
	n.add_child(tip)
	world.add_child(n)
	n.global_position = _hand()
	_harpoon = {"node": n, "vel": dir * THROW_SPEED, "t": 0.0, "stuck": null}
	_hunter.restart("Spell_Simple_Shoot", 0.05, 1.4)
	Sfx.play("sword_swing", n.global_position, 2.0)


func _update_harpoon(delta: float) -> void:
	if _harpoon.is_empty():
		return
	var n: Node3D = _harpoon["node"]
	if not is_instance_valid(n):
		_harpoon = {}
		return
	_harpoon["t"] = float(_harpoon["t"]) + delta
	var stuck: Variant = _harpoon["stuck"]
	if stuck != null:
		# Lao cắm vào cá: đi theo cá; cá chết hoặc dây buông thì rút về.
		if is_instance_valid(stuck) and (stuck as BigFish).alive and hooked == stuck:
			n.global_position = (stuck as BigFish).global_position + Vector3(0, 0.6, 0)
			return
		n.queue_free()
		_harpoon = {}
		return
	var vel: Vector3 = _harpoon["vel"]
	var p := n.global_position
	var under := p.y < Waves.height(p.x, p.z)
	vel.y -= 9.8 * delta
	if under:
		vel *= exp(-3.0 * delta)
	var np := p + vel * delta
	_harpoon["vel"] = vel
	if vel.length() > 0.1:
		n.look_at(np + vel.normalized(), Vector3.UP)
	n.global_position = np
	if not under and np.y < Waves.height(np.x, np.z):
		FX.splash(world, Vector3(np.x, Waves.height(np.x, np.z), np.z))
		Sfx.play("splash", np, -4.0)
	# Trúng cá: khoảng cách từ đoạn bay tới trục thân cá.
	for f: Variant in fish:
		if not is_instance_valid(f) or not (f as BigFish).alive:
			continue
		var bf := f as BigFish
		var ax := bf.global_transform.basis.z.normalized()
		var c := bf.global_position
		var rel := np - c
		var along := clampf(rel.dot(ax), -bf.length * 0.5, bf.length * 0.5)
		var rad := bf.length * (0.4 if bf.kind == "ray" else 0.14) + 0.35
		if (rel - ax * along).length() < rad:
			_hit(bf, n)
			return
	if float(_harpoon["t"]) > 3.0 or np.y < Waves.height(np.x, np.z) - 5.0:
		n.queue_free()
		_harpoon = {}


func _hit(bf: BigFish, n: Node3D) -> void:
	var dmg := BASE_DMG * (1.0 + 0.35 * Economy.level("gear", "lao"))
	if hooked == bf:
		dmg *= 1.3   # móc rồi thì đâm sâu hơn
	hooked = bf
	bf.hooked = true
	bf.boat = boat
	_harpoon["stuck"] = bf
	Sfx.play("hit", n.global_position, 4.0)
	bf.hurt(dmg)
	if bf.alive:
		Game.say(tr("Trúng %s! Dây đang căng.") % tr(bf.display_name))


# ---------- Vẽ dây, đường ngắm, camera, HUD ----------

func _draw_rope() -> void:
	var im := _rope_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	if boat == null or _harpoon.is_empty():
		return
	var n: Node3D = _harpoon["node"]
	if not is_instance_valid(n):
		return
	var a := boat.global_transform * Vector3(0, 0.6, -2.3)
	var b := n.global_position
	var sag := 0.0 if _harpoon["stuck"] != null and a.distance_to(b) > ROPE * 0.95 else minf(2.5, a.distance_to(b) * 0.08)
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 21:
		var t := i / 20.0
		im.surface_add_vertex(a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0))
	im.surface_end()


func _draw_arc() -> void:
	var im := _arc_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	if not _aiming:
		return
	var p := _hand()
	var v := _throw_dir() * THROW_SPEED
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 60:
		im.surface_add_vertex(p)
		p += v * 0.04
		v.y -= 9.8 * 0.04
		if p.y < Waves.height(p.x, p.z):
			im.surface_add_vertex(p)
			break
	im.surface_end()


func _update_cam(delta: float) -> void:
	if boat == null:
		return
	var target := boat.global_position + Vector3(0, 2.2, 0)
	var dist := 6.5 if _aiming else 10.0
	var off := Vector3(sin(_cam_yaw) * cos(_cam_pitch), sin(_cam_pitch), cos(_cam_yaw) * cos(_cam_pitch)) * dist
	if _aiming:
		var right := Vector3(cos(_cam_yaw), 0, -sin(_cam_yaw))
		target += right * 1.2
	var pos := target + off
	pos.y = maxf(pos.y, Waves.height(pos.x, pos.z) + 0.8)
	_cam.global_position = _cam.global_position.lerp(pos, 1.0 - exp(-10.0 * delta)) if state == "hunting" else pos
	_cam.look_at(target)


func _panel() -> void:
	var lines: Array = []
	lines.append(tr("%s  ·  xuồng còn %d/%d") % [tr(str(zone.get("name", ""))), boat_hp, BOAT_HP])
	if hooked != null and is_instance_valid(hooked):
		var n := int(round(hooked.hp / hooked.max_hp * 10.0))
		lines.append(tr("Đang móc: %s  %s%s") % [tr(hooked.display_name), "█".repeat(n), "░".repeat(10 - n)])
	lines.append(tr("Lao: %s") % (tr("sẵn sàng") if _throw_t <= 0.0 and _harpoon.is_empty() else tr("đang thu dây")))
	world.call("hunt_set_panel", "\n".join(lines))
	var prompt := tr("W A S D: chèo  ·  chuột phải: ngắm  ·  chuột trái: ném lao  ·  [F] chèo về tàu")
	if state == "returning":
		prompt = tr("Đang chèo về tàu…")
	world.get("hud").call("set_prompt", prompt)


## Nhận phím / chuột khi đang trên xuồng. Trả true nếu đã xử lý.
func handle_input(event: InputEvent) -> bool:
	if not active or state == "capsized":
		return false
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		look(mm.relative.x, mm.relative.y)
		return true
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		throw()
		return true
	if event.is_action_pressed("interact"):
		return_to_ship()
		return true
	return false
