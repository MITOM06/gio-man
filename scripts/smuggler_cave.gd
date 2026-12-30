class_name SmugglerCave
extends Node3D
## Hang buôn lậu (AM3, chuẩn bị cho AN5): mỏm đá rỗng nhô khỏi mặt biển sát đảo lớn. Từ ngoài chỉ là hòn đá trơ; phải lặn xuống
## tìm miệng hầm (sâu ~7 m), bơi qua hầm (có một túi khí giữa đường), trồi lên ao nước trong lòng hang rồi lội lên nền kho khô.
## Hầm phụ hẹp hơn ở ~5 m trổ ra hông kia. Lưới, khối va chạm và bản đồ độ cao dựng bằng tools/sea/rockform.py (y = 0 là mực nước biển).

## isle = id đảo lớn, a = góc quanh đảo (độ), turn = xoay miệng hầm chính lệch khỏi hướng ra khơi (độ).
const CAVES := [
	{"id": "hang_lau_chu_sa", "isle": "chu_sa", "a": -14.0, "turn": 35.0, "form": "hang_lau_a", "gold": 2600, "seed": 41},
	{"id": "hang_lau_dai_ngan", "isle": "dai_ngan", "a": 122.0, "turn": -30.0, "form": "hang_lau_b", "gold": 3100, "seed": 57},
	{"id": "hang_lau_hac_thach", "isle": "hac_thach", "a": -64.0, "turn": 50.0, "form": "hang_lau_a", "gold": 3800, "seed": 73},
	{"id": "hang_lau_vach_gio", "isle": "vach_gio", "a": -84.0, "turn": -40.0, "form": "hang_lau_b", "gold": 3400, "seed": 89},      # AS1
]
const FOOT := 30.0                # bán kính chân mỏm đá
const DEPTH := 13.5               # đáy biển quanh chân (miệng hầm ở -9,7)
const POCKET := Vector3(0.2, -4.3, 15.2)      # túi khí giữa hầm chính: tâm mặt nước
const MOUTH := Vector3(-2.5, -7.4, 26.0)      # miệng hầm chính, miệng hầm phụ (cục bộ)
const MOUTH2 := Vector3(-25.0, -5.5, 8.2)
## Tim hai hầm (cục bộ): kẹt mép đá thì người được nước đẩy dần về phía này.
const PATH := [Vector3(1.0, -2.2, 4.0), Vector3(1.5, -5.0, 9.0), Vector3(1.0, -6.8, 14.0), Vector3(-1.0, -7.2, 19.0), Vector3(-2.5, -7.4, 27.0),
	Vector3(-8.5, -1.8, 3.0), Vector3(-13.0, -3.8, 4.5), Vector3(-17.5, -4.9, 5.5), Vector3(-23.0, -5.4, 7.5)]
const POOL := Rect2(-14.5, -5.0, 29.0, 16.0)   # khung mặt nước trong lòng hang (cục bộ x, z), mép lẫn vào đá
const LIVE := 70.0                # gần chừng này mới bày đồ trong kho, đèn, đầu dò

static var all: Array = []
static var step_ms := 0.0         # bước bày kho lâu nhất (ms), cho kịch bản đọc

var def: Dictionary
var world: Node
var chest: Dictionary = {}        # {node, gold, id} khi còn vàng
var _inv := Transform3D()
var _nx := 0
var _nz := 0
var _x0 := 0.0
var _z0 := 0.0
var _step := 0.5
var _top := PackedFloat32Array()
var _low := PackedFloat32Array()
var _roof := PackedFloat32Array()
var _inside: Node3D
var _items: Array = []            # các bước bày kho, tính sẵn lúc dựng thế giới
var _todo: Array = []             # bước còn lại: mỗi khung một bước
var _lamps: Array = []
var _near := false                # người chơi ở gần: được coi lòng hang là chỗ đi được (tàu thì luôn thấy đá đặc)
var _pool: ShaderMaterial = null  # mặt nước ao trong hang
var _blue: StandardMaterial3D
var _doors: Array = []            # màn màu nước ở hai cửa hầm, chỉ hiện khi mắt ở trên mặt ao
var _masked := false              # đang khoét mặt biển chung trong lòng hang
var _t := 0.0
var _last := Vector3.ZERO
var _jam := 0.0
var _free := 0.0                 # vừa gỡ kẹt: tạm thôi nâng người lên mặt túi khí


## Chỗ đặt từng hang, tính từ hình đảo (đảo đổi dáng thì hang tự dời theo). Gọi trước SeaFloor.setup.
static func place_all(w: Node) -> Array:
	var out: Array = []
	for d: Dictionary in CAVES:
		for isl: Island in w.get("islands"):
			if not (isl is BigIsle) or str(isl.def["id"]) != str(d["isle"]):
				continue
			var a := deg_to_rad(float(d["a"]))
			var dir := Vector2(cos(a), sin(a))
			var big := isl as BigIsle
			var r := isl.bound * 1.5
			while r > 100.0:
				var q := dir * r
				if -float(big._sd(q.x, q.y, r)) - SeaFloor.BIG_FOOT < FOOT + 14.0:
					break
				r -= 4.0
			var e := d.duplicate()
			e["x"] = isl.position.x + dir.x * (r + 4.0)
			e["z"] = isl.position.z + dir.y * (r + 4.0)
			e["yaw"] = atan2(dir.x, dir.y) + deg_to_rad(float(d["turn"]))
			e["radius"] = FOOT
			e["depth"] = DEPTH
			e["flat"] = FOOT
			out.append(e)
	return out


static func build_all(w: Node, defs: Array) -> void:
	all = []
	for d: Dictionary in defs:
		var c := SmugglerCave.new()
		c.def = d
		c.world = w
		w.add_child(c)
		all.append(c)


func _ready() -> void:
	name = str(def["id"])
	add_to_group("smuggler_cave")
	position = Vector3(float(def["x"]), 0.0, float(def["z"]))
	rotation.y = float(def["yaw"])
	_inv = global_transform.affine_inverse()
	var form := str(def["form"])
	var m := SeaKit.mesh(form)
	var map: Dictionary = m.get_meta("cao")
	_nx = int(map["nx"])
	_nz = int(map["nz"])
	_x0 = float(map["x0"])
	_z0 = float(map["z0"])
	_step = float(map["step"])
	_top = map["top"]
	_low = map["san"]
	_roof = map["tran"]
	var mi := MeshInstance3D.new()
	mi.name = "Rock"
	mi.mesh = m
	mi.material_override = SeaKit.solid_mat("hang")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visibility_range_end = 1500.0
	mi.visibility_range_end_margin = 60.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = SeaKit.shape(form)
	body.add_child(cs)
	add_child(body)
	_layout()
	process_priority = 50              # sau world: mặt nạ nước đặt ở đây là lần đặt cuối của khung


# ---------- Hỏi độ cao ----------

func _cell(l: Vector3) -> int:
	var i := roundi((l.x - _x0) / _step)
	var j := roundi((l.z - _z0) / _step)
	return -1 if i < 0 or j < 0 or i >= _nx or j >= _nz else j * _nx + i


## Điểm cục bộ l nằm trong lòng hang (có đá che trên đầu)?
func inside_local(l: Vector3) -> bool:
	var k := _cell(l)
	return k >= 0 and _low[k] < 90.0 and l.y > _low[k] - 0.8 and l.y < _roof[k] + 0.3


func inside(p: Vector3) -> bool:
	return inside_local(_inv * p)


## Mặt đứng được tại p: nền hang nếu p ở trong lòng hang, còn lại là mặt ngoài của mỏm đá. Nối vào world.land_height().
static func floor_at(p: Vector3, best: float) -> float:
	for c: SmugglerCave in all:
		var dx := p.x - c.position.x
		var dz := p.z - c.position.z
		if dx * dx + dz * dz > 1300.0:
			continue
		var l := c._inv * p
		var k := c._cell(l)
		if k < 0:
			return best
		if c._near and c._low[k] < 90.0 and l.y < c._roof[k] + 0.3:
			return maxf(best, c._low[k])
		return maxf(best, c._top[k]) if c._top[k] > -90.0 else best
	return best


## Đầu người ở p đang trong túi khí giữa hầm?
static func air_at(p: Vector3) -> bool:
	for c: SmugglerCave in all:
		if c._near:
			var l := c._inv * p - POCKET
			if absf(l.x) < 1.3 and absf(l.z) < 1.3 and l.y > -0.12 and l.y < 1.2:
				return true
	return false


# ---------- Bơi trong hầm ----------

## Trong túi khí thì nổi ở mặt nước của túi, không bơi lên trời. Đầu lọt vào khe giữa hai mặt đá ngược nhau (vướng thật, không phải
## đang tì vào vách) thì trôi dần về tim hầm.
func _physics_process(delta: float) -> void:
	if not _near:
		return
	var ch: Variant = world.get("character")
	if ch == null or not bool(ch.get("active")) or str(ch.get("level")) != "swim":
		return
	var b := ch as CharacterBody3D
	var l := _inv * b.global_position
	var q := l - POCKET
	_free -= delta
	if _free <= 0.0 and absf(q.x) < 1.3 and absf(q.z) < 1.3 and q.y > -1.30 and q.y < 1.0 and not Input.is_action_pressed("crouch"):
		# Có va chạm: đẩy thẳng vị trí thì đầu bị ấn lút vào mép đá quanh túi khí, kẹt cứng.
		b.move_and_collide(Vector3(0, (position.y + POCKET.y - 1.30 - b.global_position.y) * (1.0 - exp(-10.0 * delta)), 0))
	var n := b.get_slide_collision_count()
	if n < 1 or b.global_position.distance_to(_last) > 0.003:
		_last = b.global_position
		_jam = 0.0
		return
	_last = b.global_position
	var worst := 1.0
	for i in n:
		for j in i:
			worst = minf(worst, b.get_slide_collision(i).get_normal().dot(b.get_slide_collision(j).get_normal()))
	# Kẹp giữa hai mặt đá thì gỡ ngay; chỉ vướng một mép mà cứ bơi mãi không nhích (trong hầm) thì chờ lâu hơn một chút.
	var pushing := l.y < -1.5 and ["move_fwd", "move_back", "move_left", "move_right"].any(func(k: String) -> bool: return Input.is_action_pressed(k))
	if worst > -0.15 and not pushing:
		return
	_jam += delta
	if _jam < (0.25 if worst <= -0.15 else 0.6):
		return
	_free = 0.8
	var mid := l + Vector3(0, 0.9, 0)
	var to: Vector3 = PATH[0]
	for c: Vector3 in PATH:
		if c.distance_to(mid) < to.distance_to(mid):
			to = c
	b.global_position += global_basis * (to - mid).normalized() * minf(1.2 * delta, to.distance_to(mid))


# ---------- Trong kho ----------

func _process(delta: float) -> void:
	if not _todo.is_empty():
		var t0 := Time.get_ticks_usec()
		(_todo.pop_front() as Callable).call()
		step_ms = maxf(step_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	if _inside != null:
		_water()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25 if not _near else 0.05
	var f: Vector3 = world.call("focus_position")
	var d := f.distance_to(position)
	_near = d < LIVE
	if _near and _inside == null:
		_inside = Node3D.new()
		_inside.name = "Kho"
		add_child(_inside)
		_todo = _items.duplicate()
	elif _inside != null and d > LIVE * 2.0:
		_inside.queue_free()
		_inside = null
		_lamps.clear()
		_todo.clear()
		_pool = null
		_doors.clear()
		chest = {}
	if _near:
		var t := Time.get_ticks_msec() * 0.001
		for q: Array in _lamps:
			var ph := float(q[2])
			(q[0] as OmniLight3D).light_energy = float(q[1]) * (1.0 + 0.06 * sin(t * 7.1 + ph) + 0.05 * sin(t * 12.3 + ph * 1.7))


func _floor(x: float, z: float) -> float:
	var k := _cell(Vector3(x, 0, z))
	return 99.0 if k < 0 else _low[k]


func _dry(x: float, z: float) -> bool:
	var h := _floor(x, z)
	return h > 1.6 and h < 4.0 and _roof[_cell(Vector3(x, 0, z))] - h > 1.9


## Đi bộ thẳng từ a tới b trên nền khô được không?
func _walk(a: Vector3, b: Vector3) -> bool:
	for i in 20:
		var q := a.lerp(b, i / 19.0)
		if not _dry(q.x, q.z):
			return false
	return true


## Chọn chỗ cho rương, hàng, đèn (chỉ tính, chưa sinh node): kết quả là các bước trong _items.
func _layout() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def["seed"])
	# Chỗ sát vách (dựa lưng vào đá) và chỗ trống giữa nền.
	var wall: Array = []
	var mid: Array = []
	for j in _nz:
		for i in _nx:
			var x := _x0 + i * _step
			var z := _z0 + j * _step
			if not _dry(x, z):
				continue
			var near_wall := 0
			var far_wall := 0
			var away := Vector2.ZERO
			for a in 8:
				var dv := Vector2.from_angle(a * TAU / 8.0)
				if not _dry(x + dv.x * 0.8, z + dv.y * 0.8):
					near_wall += 1
				if not _dry(x + dv.x * 1.7, z + dv.y * 1.7):
					far_wall += 1
					away -= dv
			if near_wall == 0 and far_wall >= 2 and z < -1.5:
				wall.append([Vector3(x, _floor(x, z), z), atan2(away.x, away.y)])
			elif far_wall == 0:
				mid.append(Vector3(x, _floor(x, z), z))
	_shuffle(wall, rng)
	var used: Array = []
	var n := 0
	# Rương ở chỗ sát vách xa nhất mà từ giữa nền đi thẳng tới được; lối đi đó chừa trống.
	var from := Vector3(0.5, 0, -5.0)
	var gem := -1
	for i in wall.size():
		var q0: Vector3 = wall[i][0]
		if _walk(from, q0) and (gem < 0 or q0.distance_to(from) > (wall[gem][0] as Vector3).distance_to(from)):
			gem = i
	if gem > 0:
		wall.push_front(wall.pop_at(gem))
	for w: Array in wall:
		var p: Vector3 = w[0]
		if used.any(func(q: Vector3) -> bool: return Vector2(q.x - p.x, q.z - p.z).length() < 1.25):
			continue
		if n > 0:
			var c0: Vector3 = wall[0][0]
			var near_lane := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(from.x, from.z), Vector2(c0.x, c0.z))
			if near_lane.distance_to(Vector2(p.x, p.z)) < 1.3:
				continue
		used.append(p)
		if n == 0:
			_items.append(_put_chest.bind(p, float(w[1])))
		else:
			var id: String = ["v_hom_a", "v_thung", "v_hom_b", "v_thung", "v_hom_a", "v_chum", "v_hom_b", "v_thung"][n % 8]
			_items.append(_put.bind(id, p, float(w[1]) + rng.randf_range(-0.35, 0.35), 1.0))
			if id.begins_with("v_hom") and rng.randf() < 0.55:
				_items.append(_put.bind("v_hom_b" if id == "v_hom_a" else "v_hom_a", p + Vector3(0, _height(id), 0), float(w[1]) + rng.randf_range(-0.3, 0.3), 0.8))
		n += 1
		if n >= 22:
			break
	# Bàn tính sổ giữa nền
	var best := Vector3.INF
	var far := -1.0
	for m: Vector3 in mid:
		var s := INF
		for q2: Vector3 in used:
			s = minf(s, Vector2(q2.x - m.x, q2.z - m.z).length())
		var lane := Geometry2D.get_closest_point_to_segment(Vector2(m.x, m.z), Vector2(from.x, from.z), Vector2(used[0].x, used[0].z)) if not used.is_empty() else Vector2(99, 99)
		s = minf(minf(s, 3.2), lane.distance_to(Vector2(m.x, m.z)) + 0.4) - absf(m.x) * 0.02
		if s > far:
			far = s
			best = m
	if best != Vector3.INF and far > 1.8:
		_items.append(_put.bind("v_hom_a", best, rng.randf() * TAU, 0.9))
		_items.append(_put.bind("v_thung", best + Vector3(1.0, 0, 0.35), 0.0, 0.8))
		_items.append(_lantern.bind(best + Vector3(0, _height("v_hom_a") * 0.9, 0), 4.6, 13.0))
	else:
		best = Vector3(0, 2.7, -5.0)
	for q3: Array in [[Vector3(-6.5, 0, -5.0), 3.8], [Vector3(7.0, 0, -4.5), 3.8], [Vector3(0.5, 0, -10.0), 3.2]]:
		var lp: Vector3 = q3[0]
		if _dry(lp.x, lp.z):
			lp.y = _floor(lp.x, lp.z)
			_items.append(_lantern.bind(lp, q3[1], 12.0))
	# Đèn mờ soi mặt ao: từ dưới hầm nhìn lên thấy ánh vàng mà lần theo.
	_items.append(_glow.bind(Vector3(1.0, 2.6, 4.5), 2.6, 12.0, 9.0))
	# Dấu vết dưới nước: thùng hòm rơi trước miệng hầm, neo cũ
	for q4: Array in [["v_hom_b", 1.8, 2.0, 0.5], ["v_thung", -2.6, 2.6, 1.1], ["v_neo", 4.5, 5.0, 2.0]]:
		_items.append(_drop.bind(q4[0], MOUTH + Vector3(q4[1], 0, q4[2]), q4[3]))
	_items.append(_water_and_dark)


func _drop(id: String, l: Vector3, yaw: float) -> void:
	var g := to_global(l)
	g.y = (world.get("sea_floor") as SeaFloor).at(g.x, g.z)
	_inside.add_child(SeaKit.thing(id, Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.18), to_local(g) + Vector3(0, -0.05, 0))))


func _water_and_dark() -> void:
	# Mặt nước của túi khí giữa hầm, và của ao trong lòng hang
	_sheet(Rect2(-1.5, -1.5, 3.0, 3.0), POCKET, 14.0)
	_pool = _sheet(POOL, Vector3.ZERO, 60.0)
	# Đứng trong hang nhìn xuống ao: cửa hầm hắt lên màu nước ngoài khơi (mắt ở trên cạn nên không có sương nước che trời bên ngoài).
	_blue = StandardMaterial3D.new()
	_blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blue.cull_mode = BaseMaterial3D.CULL_DISABLED
	_doors.clear()
	for q: Array in [[Vector3(0.9, -6.8, 14.2), 0.0], [Vector3(-15.8, -4.6, 5.1), PI * 0.5]]:
		var qm := QuadMesh.new()
		qm.size = Vector2(6.0, 6.0)
		var dr := MeshInstance3D.new()
		dr.mesh = qm
		dr.material_override = _blue
		dr.position = q[0]
		dr.rotation.y = q[1]
		dr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dr.visible = false
		_inside.add_child(dr)
		_doors.append(dr)
	# Trong lòng đá tối: ánh sáng nền do đầu dò quyết định, không lấy trời bên ngoài.
	var pr := ReflectionProbe.new()
	pr.position = Vector3(0, 3.4, 0.0)
	pr.size = Vector3(32.0, 10.4, 27.0)
	pr.interior = true
	pr.box_projection = true
	pr.enable_shadows = false
	pr.update_mode = ReflectionProbe.UPDATE_ONCE
	pr.max_distance = 30.0
	pr.intensity = 0.6
	pr.blend_distance = 1.0
	pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	pr.ambient_color = Color(0.40, 0.31, 0.21)
	pr.ambient_color_energy = 0.55
	_inside.add_child(pr)


func _sheet(r: Rect2, at: Vector3, reach: float) -> ShaderMaterial:
	var pm := PlaneMesh.new()
	pm.size = r.size
	pm.center_offset = Vector3(r.get_center().x, 0, r.get_center().y)
	pm.subdivide_width = 6
	pm.subdivide_depth = 6
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cave_water.gdshader")
	m.set_shader_parameter("box", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 3.0
	mi.visibility_range_end = reach
	_inside.add_child(mi)
	return m


## Mặt ao nhấp nhô theo sóng ngoài khơi; mắt ở trong lòng hang thì khoét mặt biển chung ở đó đi.
func _water() -> void:
	if _pool != null:
		var h: Array = []
		for q: Vector2 in [POOL.position, Vector2(POOL.end.x, POOL.position.y), Vector2(POOL.position.x, POOL.end.y), POOL.end]:
			var g := to_global(Vector3(q.x, 0, q.y))
			h.append(Waves.height(g.x, g.z))
		_pool.set_shader_parameter("lift", Vector4(h[0], h[1], h[2], h[3]))
	var cam := get_viewport().get_camera_3d()
	var on := _pool != null and cam != null and inside(cam.global_position)
	if on or _masked:
		var o := world.get("ocean") as Ocean
		var c := to_global(Vector3(POOL.get_center().x, 0, POOL.get_center().y))
		o.set_boat_mask(Vector4(c.x, c.z, global_rotation.y, 1.0) if on else Vector4.ZERO, Vector2(POOL.size.x * 0.62, POOL.size.y * 0.21))
		_masked = on
	var up := on and cam.global_position.y > Waves.height(cam.global_position.x, cam.global_position.z) - 0.05
	for dr: MeshInstance3D in _doors:
		dr.visible = up
	if up:
		var a: Color = (world.get("atmos") as Atmos).sky_avg
		_blue.albedo_color = Color(a.r * 0.03, a.g * 0.34, a.b * 0.32).linear_to_srgb()


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


static func _height(id: String) -> float:
	return SeaKit.mesh(id).get_aabb().end.y


func _put(id: String, p: Vector3, yaw: float, k: float) -> void:
	var th := SeaKit.thing(id, Transform3D(Basis(Vector3.UP, yaw), p - Vector3(0, 0.02, 0)), k, true, 0, true)
	(th.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_inside.add_child(th)


func _put_chest(p: Vector3, yaw: float) -> void:
	var had := Game.chests_opened.has(str(def["id"]))
	var n := SalvageKit.sunken_chest(had)
	n.position = p
	n.rotation.y = yaw
	_inside.add_child(n)
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.95, 0.65, 0.6)
	cs.shape = bs
	cs.position.y = 0.33
	body.add_child(cs)
	n.add_child(body)
	if not had:
		chest = {"node": n, "gold": int(def["gold"]), "id": str(def["id"])}


func _lantern(p: Vector3, energy: float, reach: float) -> void:
	var n := Node3D.new()
	n.position = p
	var iron := GeoKit.flat("cave_iron", Color(0.10, 0.09, 0.08), 0.6, 0.6)
	var parts: Array = [[Vector3(0, 0.02, 0), 0.085, 0.09, 0.04, iron], [Vector3(0, 0.31, 0), 0.04, 0.09, 0.07, iron], [Vector3(0, 0.36, 0), 0.015, 0.02, 0.05, iron]]
	for i in 4:
		var a := TAU * i / 4.0
		parts.append([Vector3(cos(a) * 0.075, 0.16, sin(a) * 0.075), 0.006, 0.006, 0.26, iron])
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.72, 0.36)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.62, 0.24)
	fire.emission_energy_multiplier = 3.5
	parts.append([Vector3(0, 0.13, 0), 0.028, 0.004, 0.11, fire])
	parts.append([Vector3(0, 0.06, 0), 0.026, 0.026, 0.05, GeoKit.flat("cave_wax", Color(0.80, 0.74, 0.60), 0.6, 0.0)])
	for q: Array in parts:
		var cm := CylinderMesh.new()
		cm.bottom_radius = q[1]
		cm.top_radius = q[2]
		cm.height = q[3]
		cm.radial_segments = 8
		cm.rings = 0
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = q[4]
		mi.position = q[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 45.0
		n.add_child(mi)
	_inside.add_child(n)
	_glow(p + Vector3(0, 0.55, 0), energy, reach, _lamps.size() * 1.7)


func _glow(p: Vector3, energy: float, reach: float, ph: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = _lamps.is_empty()
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	_inside.add_child(l)
	_lamps.append([l, energy, ph])


## Việc làm được khi đứng gần: mở rương. Trả [[khoảng cách, tầm, lựa chọn], ...] như halls.foot_options.
static func foot_options(p: Vector3) -> Array:
	for c: SmugglerCave in all:
		if not c.chest.is_empty() and c._near:
			var at := (c.chest["node"] as Node3D).global_position
			return [[p.distance_to(at), 2.0, {"type": "act", "text": c.tr("[F] Mở rương của bọn buôn lậu"), "call": c.open_chest}]]
	return []


func open_chest() -> void:
	if chest.is_empty() or Game.chests_opened.has(str(chest["id"])):
		return
	var g := int(chest["gold"])
	Game.add_gold(g)
	Game.chests_opened.append(str(chest["id"]))
	SalvageKit.open_chest(chest["node"])
	chest = {}
	Sfx.play("chest_open")
	Sfx.play("coin")
	var cargo := Economy.loot_cargo("merchant", 2, 1.0)
	Game.say(tr("Kho hàng lậu: +%s vàng%s.") % [HUD.fmt(g), (", " + cargo) if cargo != "" else ""])
	Game.save_game()
