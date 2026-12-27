class_name SeaFauna
extends Node3D
## Sinh vật biển khơi (AH14): đàn cá theo vùng và độ sâu, cá săn rượt đàn nhỏ, rùa, cá đuối, sứa, bạch tuộc, lươn
## trong hốc đá, cua / tôm hùm bò đáy, cá mập ở vùng riêng, cá phát sáng vùng tối.
## plan() chạy ở luồng phụ cùng scripts/sea_flora.gd: mỗi ô có sẵn danh sách con gì ở đâu (cùng chỗ luôn ra cùng loài).
## Luồng chính chỉ thả con nào ở gần camera, có trần số lượng. Không ai dưới nước thì không có con nào.

const SPAWN := 80.0
const DROP := 104.0
const MAX_SCHOOLS := 14
const MAX_CRITTERS := 26
const CEIL_SEA := -7.6           # biển khơi: cá ở dưới sống tàu lớn nhất
const CEIL_SHORE := -1.7

## r = bán kính đàn, n = số con, h = bề dày đàn, up = cao hơn đáy bao nhiêu, w = tầm né người.
const SCHOOLS := {
	"tang": {"mesh": "disc", "size": 0.27, "speed": 0.8, "pat": 4, "cols": [Color(0.12, 0.30, 0.85), Color(0.10, 0.24, 0.72)], "b": Color(1.0, 0.86, 0.12), "fin": Color(0.05, 0.10, 0.35), "counter": 0.15, "r": [2.0, 3.4], "n": [14, 24], "h": 1.3, "up": [0.5, 1.4]},
	"banner": {"mesh": "disc", "size": 0.24, "speed": 0.7, "pat": 1, "cols": [Color(0.98, 0.86, 0.30), Color(0.96, 0.95, 0.90)], "b": Color(0.08, 0.07, 0.08), "bars": 2.6, "fin": Color(0.98, 0.84, 0.25), "counter": 0.1, "r": [1.6, 2.6], "n": [8, 14], "h": 1.0, "up": [0.4, 1.2]},
	"damsel": {"mesh": "oval", "size": 0.13, "speed": 0.6, "pat": 0, "cols": [Color(0.20, 0.62, 0.95), Color(0.98, 0.55, 0.16), Color(0.35, 0.85, 0.62)], "b": Color.BLACK, "fin": Color(0.9, 0.9, 0.7), "counter": 0.25, "r": [1.4, 2.4], "n": [36, 60], "h": 1.2, "up": [0.3, 0.8]},
	"parrot": {"mesh": "oval", "size": 0.52, "speed": 0.9, "pat": 2, "cols": [Color(0.16, 0.66, 0.62), Color(0.30, 0.55, 0.78)], "b": Color(0.95, 0.45, 0.50), "fin": Color(0.95, 0.52, 0.42), "counter": 0.2, "r": [3.0, 4.6], "n": [5, 9], "h": 1.2, "up": [0.4, 1.2]},
	"fusilier": {"mesh": "slim", "size": 0.30, "speed": 1.5, "stream": 1, "pat": 2, "cols": [Color(0.24, 0.52, 0.86), Color(0.30, 0.60, 0.90)], "b": Color(1.0, 0.86, 0.20), "fin": Color(0.9, 0.8, 0.3), "counter": 0.5, "shine": 0.4, "r": [4.0, 6.5], "n": [50, 90], "h": 1.8, "up": [2.0, 5.0]},
	"snapper": {"mesh": "oval", "size": 0.40, "speed": 0.9, "stream": 1, "pat": 2, "cols": [Color(0.96, 0.80, 0.25), Color(0.94, 0.72, 0.30)], "b": Color(0.35, 0.60, 0.90), "fin": Color(0.98, 0.82, 0.18), "counter": 0.35, "shine": 0.25, "r": [3.0, 4.6], "n": [22, 40], "h": 1.5, "up": [0.8, 2.2]},
	"sardine": {"mesh": "slim", "size": 0.19, "speed": 1.7, "stream": 1, "pat": 3, "cols": [Color(0.66, 0.74, 0.80), Color(0.58, 0.70, 0.80)], "b": Color(0.20, 0.30, 0.36), "fin": Color(0.6, 0.66, 0.68), "counter": 0.85, "shine": 0.75, "r": [5.0, 7.5], "n": [110, 170], "h": 2.4, "up": [2.5, 7.0]},
	"jack": {"mesh": "tuna", "size": 0.70, "speed": 2.0, "stream": 1, "pat": 4, "cols": [Color(0.62, 0.68, 0.72), Color(0.55, 0.62, 0.68)], "b": Color(0.86, 0.76, 0.30), "fin": Color(0.40, 0.44, 0.46), "counter": 0.7, "shine": 0.6, "r": [5.0, 7.0], "n": [12, 20], "h": 2.2, "up": [3.0, 8.0]},
	"cod": {"mesh": "grouper", "size": 0.62, "speed": 0.8, "stream": 1, "pat": 3, "cols": [Color(0.56, 0.52, 0.38), Color(0.50, 0.50, 0.42)], "b": Color(0.30, 0.26, 0.18), "fin": Color(0.48, 0.44, 0.34), "counter": 0.75, "r": [4.0, 5.5], "n": [8, 15], "h": 1.6, "up": [0.8, 2.6]},
	"herring": {"mesh": "slim", "size": 0.25, "speed": 1.5, "stream": 1, "pat": 0, "cols": [Color(0.70, 0.78, 0.84), Color(0.62, 0.74, 0.84)], "b": Color.BLACK, "fin": Color(0.5, 0.56, 0.6), "counter": 0.9, "shine": 0.8, "r": [5.0, 7.0], "n": [90, 140], "h": 2.2, "up": [2.5, 7.0]},
	"wrasse": {"mesh": "slim", "size": 0.34, "speed": 0.8, "pat": 5, "cols": [Color(0.92, 0.46, 0.30), Color(0.86, 0.54, 0.28)], "b": Color(0.12, 0.10, 0.14), "fin": Color(0.9, 0.5, 0.36), "counter": 0.25, "r": [2.2, 3.6], "n": [10, 18], "h": 1.6, "up": [0.6, 2.2]},
	"perch": {"mesh": "oval", "size": 0.32, "speed": 0.7, "stream": 1, "pat": 1, "cols": [Color(0.70, 0.60, 0.36), Color(0.60, 0.58, 0.42)], "b": Color(0.30, 0.26, 0.16), "bars": 5.0, "fin": Color(0.55, 0.46, 0.28), "counter": 0.55, "shine": 0.3, "r": [3.0, 4.6], "n": [24, 44], "h": 2.6, "up": [1.2, 5.0]},
	"lantern": {"mesh": "lantern", "size": 0.17, "speed": 0.7, "stream": 1, "pat": 6, "cols": [Color(0.20, 0.22, 0.28), Color(0.26, 0.26, 0.32)], "b": Color(0.25, 0.85, 1.0), "fin": Color(0.25, 0.26, 0.30), "counter": 0.3, "glow": 5.0, "r": [4.0, 6.5], "n": [60, 100], "h": 2.6, "up": [1.2, 6.0]},
	"hatchet": {"mesh": "disc", "size": 0.14, "speed": 0.5, "pat": 6, "cols": [Color(0.55, 0.60, 0.66), Color(0.46, 0.52, 0.60)], "b": Color(0.55, 0.40, 1.0), "fin": Color(0.4, 0.44, 0.5), "counter": 0.5, "shine": 0.7, "glow": 5.0, "r": [2.4, 3.8], "n": [24, 40], "h": 2.0, "up": [1.0, 4.0]},
}

## Sinh cảnh -> đàn nào hay ở đó, số đàn mỗi ô [ít, nhiều], con lẻ [loài, xác suất mỗi ô].
const ECO := {
	SeaFloor.SAND: {"schools": ["sardine", "jack", "sardine", "fusilier"], "n": [0.0, 0.42], "solo": [["ray", 0.24], ["crab", 0.20], ["jelly", 0.10], ["manta", 0.04], ["hunter", 0.10], ["turtle", 0.05]]},
	SeaFloor.REEF: {"schools": ["tang", "damsel", "banner", "fusilier", "parrot", "damsel", "snapper", "tang"], "n": [1.6, 2.7], "solo": [["turtle", 0.24], ["eel", 0.26], ["octopus", 0.18], ["crab", 0.25], ["grouper", 0.24], ["hunter", 0.16], ["ray", 0.10], ["lobster", 0.15]]},
	SeaFloor.KELP: {"schools": ["wrasse", "perch", "sardine", "perch"], "n": [0.9, 1.8], "solo": [["grouper", 0.28], ["crab", 0.25], ["octopus", 0.14], ["jelly", 0.10], ["hunter", 0.14], ["lobster", 0.12]]},
	SeaFloor.GRASS: {"schools": ["damsel", "snapper", "sardine"], "n": [0.6, 1.3], "solo": [["turtle", 0.36], ["ray", 0.30], ["crab", 0.40], ["octopus", 0.06], ["hunter", 0.08]]},
	SeaFloor.ROCK: {"schools": ["snapper", "wrasse", "jack", "perch"], "n": [0.7, 1.5], "solo": [["eel", 0.48], ["octopus", 0.28], ["lobster", 0.45], ["grouper", 0.34], ["crab", 0.20], ["hunter", 0.14]]},
	SeaFloor.COLD: {"schools": ["herring", "cod", "herring", "cod"], "n": [0.6, 1.4], "solo": [["crab", 0.45], ["jelly", 0.24], ["lobster", 0.22], ["octopus", 0.10], ["hunter", 0.10]]},
	SeaFloor.DEEP: {"schools": ["lantern", "hatchet", "lantern"], "n": [0.6, 1.4], "solo": [["angler", 0.20], ["glowjelly", 0.36], ["crab", 0.18], ["octopus", 0.05]]},
}

static var _shark_noise: FastNoiseLite = SeaFloor._noise(7120, 1.0 / 620.0, 1)
static var _killed := {}         # cá mập đã bị hạ trong lần chơi này: không hiện lại

var floor_ref: SeaFloor
var on := false
var schools: Array = []
var critters: Array = []
var threats: Array = []          # [Vector3, tầm, chủ]
var diver_on := false
var diver := Vector3.ZERO        # giữa thân người lặn

var _plans := {}                 # ô -> danh sách
var _live := {}                  # id -> node
var _tick := 0.0
var _frame := 0


# ---------- Luồng phụ: con gì ở ô này ----------

static func _spot(bed: SeaFlora.Bed, r: float, tall := 0.0) -> Vector3:
	for i in 10:
		var lx := bed.rng.randf_range(2.0, SeaFloor.TILE - 2.0)
		var lz := bed.rng.randf_range(2.0, SeaFloor.TILE - 2.0)
		var h := bed.h(lx, lz)
		if not bed.open_at(lx, lz, r) or h > -2.6:
			continue
		# Không đặt vào trong đá; ở chỗ nông (đầm vành san hô) cả đàn phải còn chỗ bơi giữa đỉnh đá và mặt nước.
		var ok := true
		for s: Array in bed.solids:
			var c: Vector3 = s[0]
			var d := Vector2(c.x - bed.o.x - lx, c.z - bed.o.y - lz).length() - float(s[1])
			if d < minf(r, 1.0) or tall > 0.0 and h > -11.5 and d < r + 3.0 and c.y + float(s[1]) + tall > CEIL_SHORE:
				ok = false
				break
		if ok:
			return Vector3(bed.o.x + lx, h, bed.o.y + lz)
	return Vector3.INF


static func plan(bed: SeaFlora.Bed, top: int) -> void:
	var rng := bed.rng
	var eco: Dictionary = ECO[top]
	var out := bed.fauna
	var k := rng.randf_range(float(eco["n"][0]), float(eco["n"][1]))
	var n := int(k) + (1 if rng.randf() < k - int(k) else 0)
	for i in n:
		var list: Array = eco["schools"]
		var sp: String = list[rng.randi() % list.size()]
		var d: Dictionary = SCHOOLS[sp]
		var p := _spot(bed, float(d["r"][1]), minf(1.2, float(d["h"])) + 0.3)
		if p == Vector3.INF:
			continue
		out.append({"k": "school", "sp": sp, "p": p, "r": rng.randf_range(d["r"][0], d["r"][1]), "n": rng.randi_range(d["n"][0], d["n"][1]),
			"up": rng.randf_range(d["up"][0], d["up"][1]), "seed": rng.randi()})
	for q: Array in eco["solo"]:
		if rng.randf() > float(q[1]):
			continue
		var kind: String = q[0]
		if kind in ["eel", "octopus", "lobster"]:
			# Ở sát đá.
			var rocks := bed.solids.filter(func(s: Array) -> bool: return float(s[1]) > 0.9 and float(s[1]) < 4.0)
			if rocks.is_empty():
				continue
			var s: Array = rocks[rng.randi() % rocks.size()]
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a), 0.0, sin(a))
			var c: Vector3 = s[0]
			var at := c + dir * float(s[1]) * (1.12 if kind != "eel" else 0.45)
			var lx := at.x - bed.o.x
			var lz := at.z - bed.o.y
			if not bed.open_at(lx, lz):
				continue
			at.y = bed.h(lx, lz)
			out.append({"k": kind, "p": at, "dir": dir, "r": float(s[1]), "seed": rng.randi()})
			continue
		var p2 := _spot(bed, 1.0)
		if p2 == Vector3.INF:
			continue
		if kind == "hunter":
			var sd := rng.randi()
			for j in rng.randi_range(1, 3):
				out.append({"k": kind, "p": p2 + Vector3(j * 1.6, 0, j * -1.1), "sp": "tunny" if top in [SeaFloor.SAND, SeaFloor.COLD] else "cuda", "seed": sd + j})
		elif kind == "crab":
			for j2 in rng.randi_range(1, 3):
				var q2 := _spot(bed, 0.3)
				if q2 != Vector3.INF:
					out.append({"k": kind, "p": q2, "seed": rng.randi(), "cold": top == SeaFloor.COLD})
		else:
			out.append({"k": kind, "p": p2, "seed": rng.randi()})
	# Cá mập: vài vùng riêng, hiếm.
	var mid := bed.o + Vector2.ONE * SeaFloor.TILE * 0.5
	if _shark_noise.get_noise_2d(mid.x, mid.y) > 0.62 and rng.randf() < 0.16:
		var p3 := _spot(bed, 1.0)
		if p3 != Vector3.INF and p3.y < -16.0:
			out.append({"k": "shark", "p": p3, "seed": rng.randi()})
	for i3 in out.size():
		out[i3]["id"] = "%d_%d_%d" % [int(bed.o.x), int(bed.o.y), i3]


# ---------- Vòng đời ----------

func add_tile(key: Vector2i, plan_d: Dictionary) -> void:
	_plans[key] = plan_d["fauna"]


func drop_tile(key: Vector2i) -> void:
	for e: Dictionary in _plans.get(key, []):
		_drop(e["id"])
	_plans.erase(key)


func set_on(v: bool) -> void:
	on = v
	set_process(v)
	for c: Variant in _live.values():
		if is_instance_valid(c) and c is Shark:
			(c as Shark).target = null
			(c as Shark).set_process(v)


func node_count() -> int:
	return find_children("*", "", true, false).size()


func _drop(id: String) -> void:
	if not _live.has(id):
		return
	var n: Variant = _live[id]
	_live.erase(id)
	schools.erase(n)
	critters.erase(n)
	if is_instance_valid(n):
		if n is Shark:
			_world_combat(n, false)
			if not (n as Shark).alive:
				_killed[id] = true
		(n as Node).queue_free()
	elif id != "":
		_killed[id] = true          # cá mập chết đã tự dọn


func _world_combat(n: Node, add: bool) -> void:
	var list: Variant = floor_ref.world.get("combatants") if floor_ref.world != null else null
	if list is Array:
		if add:
			(list as Array).append(n)
		else:
			(list as Array).erase(n)


func _spawn(e: Dictionary) -> void:
	var n: Node3D = null
	match str(e["k"]):
		"school":
			var s := School.new()
			s.f = self
			add_child(s)
			s.setup(e)
			schools.append(s)
			n = s
		"shark":
			var home: Vector3 = e["p"] + Vector3(0, 5.0, 0)
			var sh := Shark.create(home, 20.0, 46.0, int(e["seed"]))
			sh.floor_fn = floor_ref.at
			sh.avoid_fn = floor_ref.solid_push
			add_child(sh)
			_world_combat(sh, true)
			n = sh
		_:
			var c := Critter.new()
			c.f = self
			add_child(c)
			c.setup(e)
			critters.append(c)
			n = c
	_live[e["id"]] = n


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_frame += 1
	var cp := cam.global_position
	var ch: Variant = floor_ref.world.get("character") if floor_ref.world != null else null
	diver_on = ch != null and bool(ch.get("active")) and str(ch.get("level")) in ["swim", "dive"] and ch.get("ship") == null
	if diver_on:
		diver = (ch as Node3D).global_position + Vector3(0, 0.9, 0)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.15
		_manage(cp)
	threats.clear()
	if diver_on:
		threats.append([diver, 3.4, null])
	for c: Critter in critters:
		if c.kind == "hunter":
			threats.append([c.position, 4.6 if c.state == "strike" else 2.6, c])
	for v: Variant in _live.values():
		if is_instance_valid(v) and v is Shark and (v as Shark).alive:
			(v as Shark).target = ch if diver_on else null
			threats.append([(v as Node3D).global_position, 5.5, v])
	for s: School in schools:
		s.step(delta)
	for i in critters.size():
		var c2: Critter = critters[i]
		var far := c2.position.distance_squared_to(cp) > 50.0 * 50.0
		c2.wait += delta
		if not far or (_frame + i) % 4 == 0:
			c2.step(minf(c2.wait, 0.12))
			c2.wait = 0.0


func _manage(cp: Vector3, budget := 1) -> void:
	for id: String in _live.keys():
		var n: Variant = _live[id]
		if not is_instance_valid(n):
			_drop(id)
		elif (n as Node3D).global_position.distance_to(cp) > DROP + (20.0 if n is Shark else 0.0):
			_drop(id)
	var best: Array = []
	for list: Array in _plans.values():
		for e: Dictionary in list:
			if _live.has(e["id"]) or _killed.has(e["id"]):
				continue
			var p: Vector3 = e["p"]
			var d := Vector2(p.x - cp.x, p.z - cp.z).length()
			if d < SPAWN and absf(p.y - cp.y) < 70.0:
				best.append([d, e])
	best.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for q: Array in best:
		if budget <= 0:
			break
		var is_school := str(q[1]["k"]) == "school"
		if is_school and schools.size() >= MAX_SCHOOLS or not is_school and critters.size() >= MAX_CRITTERS:
			continue
		_spawn(q[1])
		budget -= 1


## Thả ngay mọi con quanh điểm p (bài thử, ảnh chụp).
func fill(p: Vector3) -> void:
	_manage(p, 60)


func ceiling_at(x: float, z: float) -> float:
	return CEIL_SHORE if floor_ref.at(x, z) > -11.5 else CEIL_SEA


# ================= ĐÀN CÁ =================

class School extends Node3D:
	var f: SeaFauna
	var sp: Dictionary
	var key := ""
	var home := Vector3.ZERO
	var R := 4.0
	var H := 1.5
	var n := 20
	var stream := false
	var clock := 0.0
	var panic := 0.0
	var low := -100.0
	var high := -7.0
	var yaw := 0.0
	var curve := 0.0
	var y_up := 1.0
	var goal := Vector3.ZERO
	var goal_t := 0.0
	var th := PackedVector4Array()
	var box := Vector4.ZERO
	var half := Vector4.ZERO
	var mat: ShaderMaterial
	var mmi: MultiMeshInstance3D
	var data := PackedColorArray()     # INSTANCE_CUSTOM từng con
	var sizes := PackedFloat32Array()
	var eaten := 0
	var rng := RandomNumberGenerator.new()
	var _low_to := -100.0
	var _t := 0.0
	var _ship_t := 0.0
	var _off := Vector3.ZERO

	func setup(e: Dictionary) -> void:
		key = e["sp"]
		sp = SeaFauna.SCHOOLS[key]
		rng.seed = int(e["seed"])
		home = e["p"]
		R = float(e["r"])
		H = float(sp["h"])
		n = int(e["n"])
		y_up = float(e["up"])
		stream = int(sp.get("stream", 0)) == 1
		clock = rng.randf() * 60.0
		yaw = rng.randf() * TAU
		goal = home
		th.resize(4)
		var cols: Array = sp["cols"]
		var buf := PackedFloat32Array()
		for i in n:
			var c := SeaFauna.real(cols[rng.randi() % cols.size()])
			c.v = clampf(c.v * rng.randf_range(0.88, 1.08), 0.0, 1.0)
			var sz := rng.randf()
			var cu := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
			data.append(cu)
			sizes.append(float(sp["size"]) * lerpf(0.75, 1.25, sz))
			buf.append_array(PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, c.r, c.g, c.b, sz, cu.r, cu.g, cu.b, cu.a]))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = SeaCreatures.get_mesh(sp["mesh"])
		mm.instance_count = n
		mm.buffer = buf
		mat = ShaderMaterial.new()
		mat.shader = load("res://shaders/sea_school.gdshader")
		mat.set_shader_parameter("caustic", DiveSite.caustic_tex())
		mat.set_shader_parameter("stream", 1 if stream else 0)
		mat.set_shader_parameter("radius", R)
		mat.set_shader_parameter("height", H)
		mat.set_shader_parameter("swim_speed", float(sp["speed"]))
		mat.set_shader_parameter("fish_size", float(sp["size"]))
		SeaFauna.skin(mat, sp)
		mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ex := R * 1.3 + 4.0
		mmi.custom_aabb = AABB(Vector3(-ex, -H - 6.0, -ex), Vector3(ex * 2.0, H * 2.0 + 12.0, ex * 2.0))
		add_child(mmi)
		_clearance(home)
		low = _low_to
		position = Vector3(home.x, _mid_y(), home.z)
		_push_params()

	## Đáy và đỉnh đá cao nhất trong vòng đàn (nới 3 m để kịp nâng đàn lên trước khi tới).
	func _clearance(p: Vector3) -> void:
		_low_to = f.floor_ref.clear_top(p.x, p.z, R + 3.0) + 0.25
		high = f.ceiling_at(p.x, p.z)

	func _mid_y() -> float:
		return minf(low + y_up + H * 0.5, high - H * 0.5)

	func step(dt: float) -> void:
		_t -= dt
		_ship_t -= dt
		# Kẻ săn, người lặn ở gần.
		var near: Array = []
		var scare := Vector3.ZERO
		for q: Array in f.threats:
			var d := position - (q[0] as Vector3)
			var L := d.length()
			if L < R + float(q[1]) + 2.0:
				near.append([L, Vector4(q[0].x, q[0].y, q[0].z, q[1])])
				if L < R + float(q[1]) * 0.6:
					scare += d / maxf(L, 0.1)
		near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for i in 4:
			th[i] = near[i][1] if i < near.size() else Vector4.ZERO
		panic = move_toward(panic, 1.0 if scare != Vector3.ZERO else 0.0, dt * (3.5 if scare != Vector3.ZERO else 0.35))
		clock += dt * (1.0 + panic * 1.6)
		var p := position
		if stream:
			goal_t -= dt
			if goal_t <= 0.0 or Vector2(goal.x - p.x, goal.z - p.z).length() < R:
				goal_t = 16.0
				var a := rng.randf() * TAU
				goal = home + Vector3(cos(a), 0, sin(a)) * rng.randf_range(8.0, 26.0)
				if not _good(goal):
					goal = home
			var w := goal - p
			if scare != Vector3.ZERO:
				w = scare * 20.0
				goal_t = minf(goal_t, 2.0)
			var ty := atan2(w.x, w.z)
			var rate := 0.55 + panic * 1.1
			var dy := clampf(angle_difference(yaw, ty), -rate, rate) * minf(1.0, dt * 1.6)
			var v := float(sp["speed"]) * (0.8 + panic * 1.3)
			yaw += dy
			curve = lerpf(curve, clampf(-dy / maxf(dt, 0.001) / v, -0.16, 0.16), 1.0 - exp(-1.5 * dt))
			var nx := p + Vector3(sin(yaw), 0, cos(yaw)) * v * dt
			if _good(nx):
				p = nx
			else:
				goal = home
				yaw += dt * 1.2
		else:
			var drift := Vector3(cos(clock * 0.05), 0, sin(clock * 0.067)) * 1.6
			_off = _off.lerp(scare * 5.0 if scare != Vector3.ZERO else Vector3.ZERO, 1.0 - exp(-(1.6 if scare != Vector3.ZERO else 0.3) * dt))
			_off.y = 0.0
			var np := home + drift + _off
			if _good(np):
				p.x = np.x
				p.z = np.z
		if _t <= 0.0:
			_t = 0.2
			_clearance(p)
		low = move_toward(low, _low_to, dt * (5.0 if low < _low_to else 0.8))
		p.y = move_toward(p.y, _mid_y(), dt * (4.0 if p.y < low + H * 0.5 else 0.9))
		position = p
		if _ship_t <= 0.0:
			_ship_t = 0.5
			_find_ship()
		_push_params()

	func _good(p: Vector3) -> bool:
		var h := f.floor_ref.at(p.x, p.z)
		if h > -2.6 or f.floor_ref.site_gap(p) <= R:
			return false
		return h < -11.5 or f.floor_ref.clear_top(p.x, p.z, R + 3.0) + 0.9 < CEIL_SHORE       # chỗ nông: đá cao thì vòng tránh

	func _find_ship() -> void:
		half = Vector4.ZERO
		var w := f.floor_ref.world
		if w == null or not w.has_method("nearby_ships") or high < -7.0:
			return
		for s: Ship in w.call("nearby_ships", position, R + 4.0):
			var g := s.global_position
			box = Vector4(g.x, g.y, g.z, s.global_rotation.y)
			half = Vector4(s.half_beam + 0.5, float(s.spec["draft"]) + 0.6, s.half_len + 0.6, 1.0)
			return

	func _push_params() -> void:
		mat.set_shader_parameter("clock", clock)
		mat.set_shader_parameter("low", low)
		mat.set_shader_parameter("high", high)
		mat.set_shader_parameter("heading", Vector2(sin(yaw), cos(yaw)))
		mat.set_shader_parameter("curve", curve)
		mat.set_shader_parameter("threat", th)
		mat.set_shader_parameter("panic", panic)
		mat.set_shader_parameter("avoid_box", box)
		mat.set_shader_parameter("avoid_half", half)

	## Một con bị cá săn đớp mất.
	func lose_one() -> void:
		if eaten < n / 4:
			eaten += 1
			mmi.multimesh.visible_instance_count = n - eaten

	## Vị trí con thứ i (toàn cục): đúng công thức trong shaders/sea_school.gdshader.
	func fish_pos(i: int) -> Vector3:
		var u := data[i]
		var spd := float(sp["speed"])
		var c := Vector3.ZERO
		if stream:
			var s := (u.r - 0.5) * 2.0 * R + sin(clock * 0.37 + u.g * 40.0) * 0.4
			var wide := R * 0.5 * sqrt(maxf(0.05, 1.0 - pow(absf(u.r - 0.5) * 2.0, 2.0)))
			var side := (u.g - 0.5) * 2.0 * wide + sin(clock * 0.51 + u.r * 50.0) * 0.25
			var a := curve * s
			var p := Vector2((1.0 - cos(a)) / curve, sin(a) / curve) if absf(curve) > 0.001 else Vector2(0.0, s)
			p += Vector2(cos(a), -sin(a)) * side
			var hd := Vector2(sin(yaw), cos(yaw))
			var r := Vector2(hd.y, -hd.x)
			c = Vector3(r.x * p.x + hd.x * p.y, (u.b - 0.5) * H + sin(clock * 0.6 + u.a * 30.0) * 0.12, r.y * p.x + hd.y * p.y)
		else:
			var ph := u.r * 6.2832
			var rc := R * 0.62 * sqrt(u.g)
			var lr := R * 0.38 * lerpf(0.5, 1.0, u.b)
			var dir := 1.0 if u.r > 0.5 else -1.0
			var a2 := u.a * 6.2832 + dir * clock * spd * lerpf(0.7, 1.3, u.b) / lr
			c = Vector3(cos(ph) * rc + cos(a2) * lr, (u.a - 0.5) * H + sin(a2 * 2.0 + ph) * 0.12, sin(ph) * rc + sin(a2) * lr * 0.7)
		var w := global_position + c
		for q: Vector4 in th:
			if q.w > 0.0:
				var d := w - Vector3(q.x, q.y, q.z)
				d.y *= 0.6
				var L := maxf(d.length(), 0.05)
				if L < q.w:
					w += d / L * q.w * 0.55 * (1.0 - L / q.w)
		if half.w > 0.5:
			var d2 := w - Vector3(box.x, box.y, box.z)
			var ax := Vector2(cos(box.w), -sin(box.w))
			var az := Vector2(sin(box.w), cos(box.w))
			var l := Vector3(Vector2(d2.x, d2.z).dot(ax), d2.y, Vector2(d2.x, d2.z).dot(az))
			var pen := Vector3(half.x, half.y, half.z) - l.abs()
			if pen.x > 0.0 and pen.y > 0.0 and pen.z > 0.0:
				if pen.y < pen.x or l.y < -half.y * 0.3:
					w.y -= half.y + l.y
				else:
					w.x += ax.x * signf(l.x) * pen.x
					w.z += ax.y * signf(l.x) * pen.x
		var hh := sizes[i] * 0.5
		w.y = clampf(w.y, minf(low + hh, high), high)
		return w


## Màu cá ngoài đời trầm hơn bảng màu gốc: bớt rực, bớt sáng.
static func real(c: Color) -> Color:
	return Color.from_hsv(c.h, c.s * 0.80, c.v * 0.84, c.a)


## Tham số da cá (shaders/fish_skin.gdshaderinc).
static func skin(mat: ShaderMaterial, d: Dictionary) -> void:
	mat.set_shader_parameter("pattern", int(d.get("pat", 0)))
	mat.set_shader_parameter("col_b", d.get("b", Color.BLACK) if d.has("glow") else real(d.get("b", Color.BLACK)))
	mat.set_shader_parameter("fin_col", real(d.get("fin", Color(0.6, 0.6, 0.6))))
	mat.set_shader_parameter("fin_mix", 0.65)
	mat.set_shader_parameter("counter", float(d.get("counter", 0.5)))
	mat.set_shader_parameter("shine", float(d.get("shine", 0.15)))
	mat.set_shader_parameter("bars", float(d.get("bars", 3.0)))
	mat.set_shader_parameter("glow", float(d.get("glow", 0.0)))


# ================= CON LẺ =================

class Critter extends Node3D:
	const FISHES := {
		"grouper": {"mesh": "grouper", "len": [0.9, 1.5], "pat": 3, "col": Color(0.46, 0.30, 0.20), "b": Color(0.72, 0.60, 0.44), "fin": Color(0.30, 0.20, 0.14), "counter": 0.35},
		"cuda": {"mesh": "cuda", "len": [1.2, 1.7], "pat": 1, "bars": 9.0, "col": Color(0.66, 0.72, 0.76), "b": Color(0.40, 0.46, 0.50), "fin": Color(0.30, 0.34, 0.36), "counter": 0.8, "shine": 0.7},
		"tunny": {"mesh": "tuna", "len": [1.3, 1.9], "pat": 0, "col": Color(0.30, 0.42, 0.56), "fin": Color(0.72, 0.62, 0.22), "counter": 0.9, "shine": 0.6},
	}
	const MODE := {"turtle": 1, "ray": 2, "octopus": 3, "eel": 4, "crab": 5, "lobster": 5, "angler": 2}

	var f: SeaFauna
	var kind := ""
	var state := "roam"
	var home := Vector3.ZERO
	var goal := Vector3.ZERO
	var dir := Vector3.FORWARD
	var up := Vector3.UP
	var speed := 0.0
	var wait := 0.0
	var t := 0.0               # đồng hồ của trạng thái
	var r := 0.4               # bán kính thân
	var size := 1.0
	var phase := 0.0
	var ext := 1.0             # lươn: phần thân thò ra
	var prey: School = null
	var mi: GeometryInstance3D
	var mat: ShaderMaterial
	var rng := RandomNumberGenerator.new()
	var _breath := 50.0
	var _e: Dictionary

	func setup(e: Dictionary) -> void:
		_e = e
		kind = e["k"]
		home = e["p"]
		rng.seed = int(e.get("seed", 1))
		phase = rng.randf() * TAU
		var a := rng.randf() * TAU
		dir = e.get("dir", Vector3(sin(a), 0, cos(a)))
		_breath = rng.randf_range(12.0, 55.0)
		t = rng.randf_range(2.0, 20.0)
		position = home
		match kind:
			"jelly", "glowjelly":
				_jellies()
				return
			"smoke":
				_smoke()
				return
			"manta":
				mi = MeshInstance3D.new()
				(mi as MeshInstance3D).mesh = SeaBeast.mesh("manta")
				mat = SeaBeast.material("manta", Color(0.13, 0.15, 0.19), Color(0.90, 0.91, 0.90))
				size = rng.randf_range(2.8, 4.0)
				r = 1.4
				mat.set_shader_parameter("amp", 0.06)
				home.y = minf(home.y + rng.randf_range(4.0, 9.0), -9.0)
			"grouper", "hunter":
				var d: Dictionary = FISHES[e.get("sp", "grouper")]
				size = rng.randf_range(d["len"][0], d["len"][1])
				r = 0.32 * size
				_body(str(d["mesh"]), 0)
				mat.set_shader_parameter("base", d["col"])
				SeaFauna.skin(mat, d)
				home.y += rng.randf_range(0.8, 1.6) if kind == "grouper" else rng.randf_range(3.0, 8.0)
			_:
				_body(kind, int(MODE[kind]))
				match kind:
					"turtle":
						size = rng.randf_range(0.85, 1.25)
						r = 0.55
						home.y += 2.0
					"ray":
						size = rng.randf_range(0.8, 1.5)
						r = 0.12
						state = "rest"
					"octopus":
						size = rng.randf_range(0.8, 1.2)
						state = "sit"
						mat.set_shader_parameter("flush", Color(0.40, 0.36, 0.28))
					"eel":
						size = float(e["r"]) * 0.55 + rng.randf_range(0.75, 1.0)
						dir = (dir + Vector3(0, 0.22, 0)).normalized()
						home.y += 0.28
					"crab":
						size = rng.randf_range(0.8, 1.4) * (1.5 if bool(e.get("cold", false)) else 1.0)
						state = "stop"
						if bool(e.get("cold", false)):
							mat.set_shader_parameter("flush", Color(0.55, 0.16, 0.16))
					"lobster":
						size = rng.randf_range(0.9, 1.4)
						state = "stop"
					"angler":
						size = rng.randf_range(0.7, 1.1)
						r = 0.45
						home.y += rng.randf_range(1.6, 5.0)
						mat.set_shader_parameter("glow", 6.0)
						var li := OmniLight3D.new()
						li.light_color = Color(0.45, 1.0, 0.88)
						li.light_energy = 1.4
						li.omni_range = 4.5
						li.position = Vector3(0, 0.33, 0.60) * size
						add_child(li)
		mi.material_override = mat
		mi.scale = Vector3.ONE * size
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		position = home
		goal = home
		if kind in ["ray", "octopus", "crab", "lobster"]:
			_settle(0.0)
		_face(1.0)
		if kind == "eel":
			_eel(0.0)

	func _body(mesh: String, mode: int) -> void:
		var m := MeshInstance3D.new()
		m.mesh = SeaCreatures.get_mesh(mesh)
		mi = m
		mat = ShaderMaterial.new()
		mat.shader = load("res://shaders/sea_creature.gdshader")
		mat.set_shader_parameter("caustic", DiveSite.caustic_tex())
		mat.set_shader_parameter("mode", mode)

	func _jellies() -> void:
		var glow := kind == "glowjelly"
		var n := rng.randi_range(5, 11)
		var fl := f.floor_ref
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = SeaCreatures.get_mesh("jelly")
		mm.instance_count = n
		var top := fl.clear_top(home.x, home.z, 9.0)
		var ceil_y := minf(f.ceiling_at(home.x, home.z), top + (12.0 if glow else 18.0)) - 2.4
		var low := top + 4.2
		var col: Color = [Color(0.86, 0.74, 0.92), Color(0.98, 0.80, 0.70), Color(0.78, 0.90, 0.98)][rng.randi() % 3]
		if glow:
			col = [Color(0.30, 0.75, 1.0), Color(0.70, 0.40, 1.0), Color(0.30, 1.0, 0.75)][rng.randi() % 3]
		for i in n:
			var a := rng.randf() * TAU
			var q := sqrt(rng.randf()) * 8.0
			var s := rng.randf_range(0.45, 1.1)
			var y := rng.randf_range(low, maxf(low, ceil_y))
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3.ONE * s), Vector3(cos(a) * q, y - home.y, sin(a) * q)))
			mm.set_instance_color(i, Color(col.r, col.g, col.b, 1.0))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		mat = ShaderMaterial.new()
		mat.shader = load("res://shaders/jelly.gdshader")
		mat.set_shader_parameter("glow", 2.2 if glow else 0.30)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi = m
		add_child(m)
		visible = ceil_y > low - 1.0

	func _smoke() -> void:
		add_child(SeaFauna.puff(Color(0.05, 0.05, 0.06, 0.55), 26, 5.0, 0.35, 1.1, false))

	# ----- Bước chung -----

	func _face(k: float) -> void:
		if dir.length() < 0.01:
			return
		var u := up if absf(up.dot(dir)) < 0.97 else Vector3.RIGHT
		var b := Basis.looking_at(dir, u, true)
		basis = basis.orthonormalized().slerp(b, clampf(k, 0.0, 1.0)) if k < 1.0 else b

	## Bơi về hướng want, không vào đá / đáy / điểm lặn / thân tàu, không lên khỏi mặt nước.
	func _swim(dt: float, want: Vector3, spd: float, turn: float, top: float) -> void:
		var fl := f.floor_ref
		speed = lerpf(speed, spd, 1.0 - exp(-2.0 * dt))
		if want.length() > 0.01:
			var w := want.normalized()
			if w.dot(dir) < -0.95:
				w = (w + Vector3(dir.z, 0, -dir.x) * 0.5).normalized()
			dir = dir.lerp(w, 1.0 - exp(-turn * dt)).normalized()
		var p := position + dir * speed * dt
		var push := fl.solid_push(p, r + 0.25)
		if push != Vector3.ZERO:
			p += push * minf(1.0, dt * 8.0) if push.length() < 0.5 else push
			dir = (dir + push.normalized() * 0.6).normalized()
		if fl.site_gap(p) < r + 1.0:
			goal = home
			p = position
			dir = (dir + (home - p).normalized() * dt * 3.0).normalized()
		if f.diver_on:
			var d := p - f.diver
			if d.length() < r + 0.9:
				p += d.normalized() * (r + 0.9 - d.length())
		var fy := fl.mesh_at(p.x, p.z) + r + 0.15
		if p.y < fy:
			p.y = fy
			dir.y = maxf(dir.y, 0.05)
		p.y = minf(p.y, maxf(top, fy))
		position = p
		up = Vector3.UP
		_face(1.0 - exp(-6.0 * dt))

	func _wander(rad: float, y0: float, y1: float) -> void:
		for i in 6:
			var a := rng.randf() * TAU
			var g := home + Vector3(cos(a), 0, sin(a)) * rng.randf_range(rad * 0.4, rad)
			var h := f.floor_ref.at(g.x, g.z)
			if h < -2.8 and f.floor_ref.site_gap(g) > 3.0:
				g.y = clampf(h + rng.randf_range(y0, y1), h + r, f.ceiling_at(g.x, g.z))
				goal = g
				return
		goal = home

	func _diver_dist() -> float:
		return position.distance_to(f.diver) if f.diver_on else INF

	## Đặt nằm trên đáy, thân theo độ dốc.
	func _settle(lift: float) -> void:
		var fl := f.floor_ref
		position.y = fl.mesh_at(position.x, position.z) + lift
		up = fl.normal(position.x, position.z)
		var d := dir - up * dir.dot(up)
		if d.length() > 0.01:
			dir = d.normalized()

	func step(dt: float) -> void:
		t -= dt
		match kind:
			"turtle": _turtle(dt)
			"manta": _manta(dt)
			"ray": _ray(dt)
			"octopus": _octopus(dt)
			"eel": _eel(dt)
			"crab", "lobster": _crawl(dt)
			"grouper": _grouper(dt)
			"hunter": _hunter(dt)
			"angler":
				if t <= 0.0:
					t = rng.randf_range(6.0, 14.0)
					_wander(9.0, 1.4, 5.0)
				_swim(dt, goal - position, 0.25, 0.8, -8.0)
				phase += dt * 1.6
		if mat != null and mi is MeshInstance3D:
			mat.set_shader_parameter("phase", fposmod(phase, TAU * 100.0))

	func _turtle(dt: float) -> void:
		_breath -= dt
		var spd := 0.55
		var top := Waves.height(position.x, position.z) - 0.42 if state != "roam" else f.ceiling_at(position.x, position.z)
		match state:
			"roam":
				if position.distance_to(goal) < 1.5 or t <= 0.0:
					t = 24.0
					_wander(20.0, 0.9, 5.0)
				if _breath <= 0.0:
					state = "rise"
			"rise":
				goal = Vector3(position.x + dir.x * 4.0, 0.0, position.z + dir.z * 4.0)
				spd = 0.8
				if position.y > top - 0.12:
					state = "breathe"
					t = 3.5
			"breathe":
				goal = position + Vector3(dir.x, 0.0, dir.z)
				spd = 0.2
				if t <= 0.0:
					state = "roam"
					_breath = rng.randf_range(45.0, 90.0)
					_wander(20.0, 0.9, 5.0)
		var want := goal - position
		if _diver_dist() < 3.2:
			want = (position - f.diver) * Vector3(1, 0.3, 1)
			spd = 1.7
		_swim(dt, want, spd, 1.2, top)
		phase += dt * (1.1 + speed * 2.0)
		mat.set_shader_parameter("amp", 0.5 + minf(speed, 1.5) * 0.5)

	func _manta(dt: float) -> void:
		if position.distance_to(goal) < 4.0 or t <= 0.0:
			t = 26.0
			_wander(30.0, 4.0, 10.0)
		_swim(dt, goal - position, 1.7, 0.55, SeaFauna.CEIL_SEA - 1.0)
		phase += dt * 1.9

	func _ray(dt: float) -> void:
		if state == "rest":
			mat.set_shader_parameter("amp", 0.05)
			phase += dt * 1.2
			if _diver_dist() < 4.2 or t <= 0.0:
				state = "fly"
				t = 9.0
				var away := (position - f.diver) if f.diver_on and _diver_dist() < 12.0 else Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5)
				away.y = 0.0
				goal = position + away.normalized() * rng.randf_range(12.0, 20.0)
				if f.floor_ref.at(goal.x, goal.z) > -2.8 or f.floor_ref.site_gap(goal) < 3.0:
					goal = home
				goal.y = f.floor_ref.at(goal.x, goal.z) + 1.1
			return
		var near := Vector2(goal.x - position.x, goal.z - position.z).length()
		if near < 1.2 or t <= 0.0:
			# Hạ xuống cát rồi rũ mình nằm im.
			var fy := f.floor_ref.mesh_at(position.x, position.z) + 0.03
			if f.floor_ref.solid_push(Vector3(position.x, fy, position.z), 0.5 * size) != Vector3.ZERO:
				goal = home + Vector3(0, 1.1, 0)       # dưới là đá: bay tiếp về chỗ cũ rồi mới hạ
				t = 6.0
				if near < 1.2:
					goal = position + Vector3(dir.x, 0.0, dir.z).normalized() * 4.0
				_swim(dt, goal - position, 1.3, 2.4, f.ceiling_at(position.x, position.z))
				return
			position.y = move_toward(position.y, fy, dt * 0.8)
			mat.set_shader_parameter("amp", 0.35)
			phase += dt * 7.0
			speed = 0.0
			if position.y <= fy + 0.01:
				state = "rest"
				t = rng.randf_range(18.0, 45.0)
				_settle(0.03)
				_face(1.0)
			return
		_swim(dt, goal - position, 2.6 if _diver_dist() < 9.0 else 1.3, 2.4, f.ceiling_at(position.x, position.z))
		phase += dt * (3.0 + speed * 2.2)
		mat.set_shader_parameter("amp", 1.0)

	func _octopus(dt: float) -> void:
		var dd := _diver_dist()
		match state:
			"sit":
				phase += dt * 0.8
				mat.set_shader_parameter("amp", 0.5)
				mat.set_shader_parameter("flush_k", 0.75 if dd > 6.0 else clampf((dd - 2.6) / 3.4, 0.0, 0.75))
				if dd < 2.6:
					state = "jet"
					t = 2.0
					var away := (position - f.diver) * Vector3(1, 0, 1)
					goal = position + away.normalized() * 12.0 + Vector3(0, 2.0, 0)
					var ink := SeaFauna.puff(Color(0.03, 0.02, 0.04, 0.75), 26, 3.5, 0.5, 0.25, true)
					f.add_child(ink)
					ink.position = position + Vector3(0, 0.3, 0)
					f.get_tree().create_timer(6.0).timeout.connect(ink.queue_free)
			"jet":
				r = 0.3
				_swim(dt, goal - position, 4.2 * clampf(t, 0.25, 1.0), 6.0, f.ceiling_at(position.x, position.z))
				phase += dt * 5.0
				mat.set_shader_parameter("pose", move_toward(float(mat.get_shader_parameter("pose") if mat.get_shader_parameter("pose") != null else 0.0), 1.0, dt * 5.0))
				mat.set_shader_parameter("flush_k", 0.0)
				if t <= 0.0:
					state = "sink"
			"sink":
				var fy := f.floor_ref.clear_top(position.x, position.z, 0.1)
				position.y = move_toward(position.y, fy, dt * 1.4)
				phase += dt * 2.0
				mat.set_shader_parameter("pose", move_toward(float(mat.get_shader_parameter("pose")), 0.0, dt * 1.5))
				dir = (dir * Vector3(1, 0, 1)).normalized()
				up = f.floor_ref.normal(position.x, position.z)
				_face(1.0 - exp(-4.0 * dt))
				if position.y <= fy + 0.02:
					state = "sit"

	func _eel(dt: float) -> void:
		var dd := _diver_dist()
		var want := 0.12 if dd < 3.0 else (0.72 + 0.28 * sin(phase * 0.35))
		ext = move_toward(ext, want, dt * (5.0 if want < ext else 0.35))
		position = home - dir * size * (1.0 - ext)
		phase += dt * 1.8
		mat.set_shader_parameter("amp", 0.8 * ext)
		up = Vector3.UP
		_face(1.0)

	## Cua bò ngang, tôm hùm bò thẳng; sợ thì chạy (tôm hùm quẫy đuôi giật lùi).
	func _crawl(dt: float) -> void:
		var crab := kind == "crab"
		var scared := _diver_dist() < 2.4
		if scared and state != "run":
			state = "run"
			t = 1.8
			var away := ((position - f.diver) * Vector3(1, 0, 1)).normalized()
			goal = away
			if not crab:
				dir = -away
		if t <= 0.0:
			if state == "stop":
				state = "walk"
				t = rng.randf_range(2.0, 6.0)
				var a := rng.randf() * TAU
				goal = Vector3(cos(a), 0, sin(a))
				if position.distance_to(home) > 7.0:
					goal = ((home - position) * Vector3(1, 0, 1)).normalized()
			else:
				state = "stop"
				t = rng.randf_range(2.0, 8.0)
		var spd := 0.0
		if state == "walk":
			spd = 0.22 if crab else 0.14
		elif state == "run":
			spd = 1.0 if crab else 1.8
		if spd <= 0.0:
			return
		var fl := f.floor_ref
		var np := position + goal * spd * dt
		if fl.site_gap(np) < 0.5 or fl.at(np.x, np.z) > -1.5 or fl.solid_push(np, 0.2 * size) != Vector3.ZERO:
			goal = goal.rotated(Vector3.UP, 1.9)
			return
		var want := Vector3(goal.z, 0, -goal.x) if crab else (goal if state == "walk" else -goal)
		if crab and want.dot(dir) < 0.0:
			want = -want
		dir = dir.lerp(want, 1.0 - exp(-5.0 * dt))
		position = np
		_settle(0.0)
		_face(1.0 - exp(-10.0 * dt))
		phase += dt * (5.0 + spd * 22.0)
		mat.set_shader_parameter("amp", 1.0)

	func _grouper(dt: float) -> void:
		var spd := 0.35
		if position.distance_to(goal) < 0.8 or t <= 0.0:
			t = rng.randf_range(8.0, 18.0)
			_wander(9.0, 0.6, 2.2)
		var want := goal - position
		if _diver_dist() < 3.0:
			want = (position - f.diver) * Vector3(1, 0.2, 1)
			spd = 1.8
		_swim(dt, want, spd, 1.8, f.ceiling_at(position.x, position.z))
		phase += dt * (2.2 + speed * 6.0)
		mat.set_shader_parameter("amp", 0.5 + minf(speed, 2.0) * 0.35)

	func _hunter(dt: float) -> void:
		var spd := 1.3
		match state:
			"roam":
				if position.distance_to(goal) < 2.5 or t <= 0.0:
					prey = null
					if t <= 0.0:
						for s: School in f.schools:
							if float(s.sp["size"]) < 0.36 and s.position.distance_to(position) < 38.0 and (prey == null or s.position.distance_to(position) < prey.position.distance_to(position)):
								prey = s
					t = rng.randf_range(7.0, 15.0)
					if prey != null:
						state = "strike"
						t = 14.0          # đàn xa nhất 38 m: 22 m đầu bơi 3 m/s rồi mới lao, 9 giây là bỏ cuộc giữa đường
					else:
						_wander(26.0, 2.5, 8.0)
			"strike":
				# Lao thẳng vào giữa đàn, lướt qua rồi mới lượn đi.
				if not is_instance_valid(prey) or t <= 0.0:
					state = "roam"
					t = 6.0
				else:
					goal = prey.position
					spd = 6.2 if position.distance_to(goal) < 16.0 else 3.0
					if position.distance_to(goal) < 1.8:
						if rng.randf() < 0.6:
							prey.lose_one()
						goal = position + dir * 14.0
						goal.y = clampf(goal.y, f.floor_ref.at(goal.x, goal.z) + 1.0, f.ceiling_at(goal.x, goal.z))
						state = "roam"
						t = rng.randf_range(9.0, 20.0)
		if _diver_dist() < 3.5:
			goal = position + (position - f.diver) * Vector3(3, 0.5, 3)
			state = "roam"
		_swim(dt, goal - position, spd, 3.2 if state == "strike" else 1.4, f.ceiling_at(position.x, position.z))
		phase += dt * (3.0 + speed * 3.2)
		mat.set_shader_parameter("amp", 0.6 + minf(speed / 6.0, 1.0) * 0.5)


## Đám khói / mực dưới nước.
static func puff(col: Color, amount: int, life: float, size: float, rise: float, once: bool) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 8
	m.rings = 4
	m.material = SeaLife.flat_mat("puff%.2f" % size, col, 1.0, 0.0, true)
	ps.mesh = m
	ps.amount = amount
	ps.lifetime = life
	ps.one_shot = once
	ps.explosiveness = 0.92 if once else 0.0
	ps.direction = Vector3.UP
	ps.spread = 180.0 if once else 9.0
	ps.gravity = Vector3(0.05, 0.12, 0.0)
	ps.initial_velocity_min = rise * 0.6
	ps.initial_velocity_max = rise * (3.0 if once else 1.2)
	ps.damping_min = 0.3
	ps.damping_max = 0.6
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.25))
	cu.add_point(Vector2(0.4, 1.0))
	cu.add_point(Vector2(1, 0.0))
	ps.scale_amount_curve = cu
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 0.12
	return ps
