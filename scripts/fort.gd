class_name Fort
extends Node3D
## Pháo đài ven biển: tường đá vuông, 4 tháp pháo ở góc bắn vào tàu người chơi.
## Bắn sập hết tháp → "breached" (đổ bộ vào được an toàn hơn); hạ chỉ huy + toàn bộ lính → "captured".
## Đã chiếm: cờ đổi màu, tháp không bắn nữa, lính mình đứng gác, tàu cập gần được sửa miễn phí.
## Hệ toạ độ cục bộ: gốc = tâm sân, +Z = hướng nhìn ra biển.

const Cannonball := preload("res://scripts/cannonball.gd")
const VILLAGE := "res://assets/village/"
const WALL_H := 7.5
const WALL_T := 2.4
const TOWER_SCALE := 1.6
const GUN_RANGE := 450.0
const GUN_TIME := 5.0
const MORTAR_TIME := 9.0
const GUARDS := 6

## Tháp pháo: nhận đạn pháo (cannonball gọi take_damage trên collider).
class Tower extends StaticBody3D:
	var fort: Node
	var hp := 420.0
	var max_hp := 420.0
	var alive := true
	var visual: Node3D
	var gun_t := 0.0
	var shape: CollisionShape3D

	func take_damage(amount: float, pos: Vector3, attacker: Node) -> void:
		fort.call("_tower_hit", self, amount, pos, attacker)

	func top() -> Vector3:
		return global_position + Vector3(0, 10.225 * TOWER_SCALE * 0.62, 0)


## Khối tường / sân: đạn trúng tường làm rung chuyển tháp gần nhất (60% sát thương).
class WallBody extends StaticBody3D:
	var fort: Node

	func take_damage(amount: float, pos: Vector3, attacker: Node) -> void:
		fort.call("_wall_hit", amount, pos, attacker)


static var _stone: StandardMaterial3D
static var _dark: StandardMaterial3D

var world: Node
var island: Node3D
var fort_id := ""
var display_name := ""
var state := "hostile"
var half := 20.0
var floor_y := 0.0
var towers: Array = []
var fighters: Array = []
var commander: Fighter = null
var _flag: MeshInstance3D
var _flag_mat: StandardMaterial3D
var _mortar_t := 5.0
var _repaired := false
var _ever_spawned := false
var _rng := RandomNumberGenerator.new()


static func _stone_mat() -> StandardMaterial3D:
	if _stone == null:
		_stone = StandardMaterial3D.new()
		_stone.albedo_color = Color(0.78, 0.76, 0.72)
		_stone.roughness = 0.95
		var t: Texture2D = load(VILLAGE + "T_UnevenBrick_BaseColor.png")
		if t != null:
			_stone.albedo_texture = t
		var nm: Texture2D = load(VILLAGE + "T_UnevenBrick_Normal.png")
		if nm != null:
			_stone.normal_enabled = true
			_stone.normal_texture = nm
		_stone.uv1_triplanar = true
		_stone.uv1_world_triplanar = true
		_stone.uv1_scale = Vector3.ONE * 0.28
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.22, 0.20, 0.18)
		_dark.roughness = 1.0
	return _stone


## site = {"pos": Vector3 toàn cục (mặt sân), "yaw": float, "radius": float}
func setup(w: Node, isl: Node3D, site: Dictionary, id: String, name_: String) -> void:
	world = w
	island = isl
	fort_id = id
	display_name = name_
	_rng.seed = hash(id)
	var pos: Vector3 = site["pos"]
	global_position = pos
	rotation.y = float(site.get("yaw", 0.0))
	half = clampf(float(site.get("radius", 35.0)) * 0.6, 14.0, 26.0)
	floor_y = pos.y + 0.1
	_build()
	if Game.forts.has(fort_id):
		_set_captured(false)


func is_hostile() -> bool:
	return state != "captured"


func alive_towers() -> int:
	var n := 0
	for t: Tower in towers:
		if t.alive:
			n += 1
	return n


## Độ cao mặt sân pháo đài tại p (toàn cục), hoặc -INF nếu ngoài pháo đài.
func floor_height(p: Vector3) -> float:
	var l := to_local(p)
	if absf(l.x) < half - 0.2 and absf(l.z) < half - 0.2:
		return floor_y
	return -INF


# ---------- Dựng hình ----------

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, solid := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var body := WallBody.new()
		body.fort = self
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)


## Một đoạn tường từ a tới b (cục bộ, mặt sân y = 0), có lỗ châu mai phía ngoài.
func _wall(a: Vector3, b: Vector3, outward: Vector3) -> void:
	var mid := (a + b) * 0.5
	var len := a.distance_to(b)
	if len < 0.5:
		return
	var along := (b - a).normalized()
	var root := Node3D.new()
	root.position = mid
	root.rotation.y = atan2(along.x, along.z) + PI * 0.5
	add_child(root)
	var stone := _stone_mat()
	_box(root, Vector3(0, WALL_H * 0.5 - 1.5, 0), Vector3(len, WALL_H + 3.0, WALL_T), stone)
	# Châu mai ở mép ngoài.
	var out_l := root.basis.inverse() * outward
	var n := int(len / 2.0)
	for i in n:
		var x := -len * 0.5 + (i + 0.5) * (len / n)
		if i % 2 == 0:
			_box(root, Vector3(x, WALL_H + 0.55, out_l.z * (WALL_T * 0.5 - 0.3)), Vector3(len / n * 0.9, 1.1, 0.6), stone, false)


func _build() -> void:
	var stone := _stone_mat()
	var h := half
	# Sân lát đá (đứng được), móng chìm xuống đất.
	_box(self, Vector3(0, -1.4, 0), Vector3(h * 2.0, 3.0, h * 2.0), stone)
	# 4 tường; tường phía đất liền (-Z) chừa cổng 7 m.
	var c := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	_wall(c[1], c[2], Vector3(1, 0, 0))
	_wall(c[2], c[3], Vector3(0, 0, 1))
	_wall(c[3], c[0], Vector3(-1, 0, 0))
	_wall(c[0], Vector3(-3.5, 0, -h), Vector3(0, 0, -1))
	_wall(Vector3(3.5, 0, -h), c[1], Vector3(0, 0, -1))
	for sx: float in [-1.0, 1.0]:
		_box(self, Vector3(4.2 * sx, WALL_H * 0.5 + 0.5, -h), Vector3(1.6, WALL_H + 1.0, WALL_T + 0.6), stone)
	# Bậc thang lên tường phía biển (bên trong sân).
	for i in 10:
		var y := (i + 1) * WALL_H / 10.0
		_box(self, Vector3(-h * 0.45 + i * 1.0, y * 0.5, h - WALL_T * 0.5 - 1.2), Vector3(1.05, y, 1.8), stone)
	# Tháp góc.
	for i in 4:
		var t := Tower.new()
		t.fort = self
		t.collision_layer = 1
		t.collision_mask = 0
		t.position = c[i]
		t.max_hp = 420.0
		t.hp = t.max_hp
		t.gun_t = _rng.randf_range(0.0, GUN_TIME)
		add_child(t)
		var vis := Island.kit("tower-complete-large")
		vis.scale = Vector3.ONE * TOWER_SCALE
		t.add_child(vis)
		t.visual = vis
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.8 * TOWER_SCALE
		cyl.height = 10.2 * TOWER_SCALE
		cs.shape = cyl
		cs.position.y = cyl.height * 0.5
		t.add_child(cs)
		t.shape = cs
		# Hai khẩu pháo chĩa ra ngoài ở tầm 60% chiều cao tháp.
		var outdir := Vector3(c[i].x, 0, c[i].z).normalized()
		for k in 2:
			var gun := Island.kit("cannon")
			gun.scale = Vector3.ONE * 1.4
			var side := outdir.rotated(Vector3.UP, (k - 0.5) * 0.9)
			gun.position = side * 2.6 + Vector3(0, 10.225 * TOWER_SCALE * 0.58, 0)
			gun.rotation.y = atan2(side.x, side.z)
			vis.add_child(gun)
			gun.scale = Vector3.ONE * (1.4 / TOWER_SCALE)
			gun.position /= TOWER_SCALE
		towers.append(t)
	# Cột cờ giữa sân.
	_box(self, Vector3(0, 6.0, 0), Vector3(0.3, 12.0, 0.3), _dark, false)
	_flag = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.2, 2.0)
	_flag.mesh = qm
	_flag_mat = StandardMaterial3D.new()
	_flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flag_mat.albedo_color = Color(0.92, 0.92, 0.88)
	_flag.material_override = _flag_mat
	_flag.position = Vector3(1.75, 10.8, 0)
	add_child(_flag)
	var stripe := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(3.2, 0.5)
	stripe.mesh = sq
	var smat := StandardMaterial3D.new()
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.albedo_color = Color(0.10, 0.18, 0.45)
	stripe.material_override = smat
	stripe.position = Vector3(0, 0, 0.01)
	_flag.add_child(stripe)
	# Thùng thuốc súng, đạn pháo trong sân.
	for i in 6:
		var m := ["barrel", "crate", "cannon-ball", "barrel", "crate", "cannon-mobile"][i] as String
		var n := Island.kit(m)
		var a := TAU * i / 6.0 + 0.4
		n.position = Vector3(cos(a), 0, sin(a)) * h * 0.55
		n.rotation.y = a
		n.scale = Vector3.ONE * (1.6 if m == "cannon-mobile" else 1.0)
		add_child(n)


# ---------- Chiến đấu ----------

func _tower_hit(t: Tower, amount: float, pos: Vector3, attacker: Node) -> void:
	if not t.alive or state == "captured":
		return
	if attacker == t or attacker is Tower:
		return
	t.hp = maxf(0.0, t.hp - amount)
	FX.stone_hit(world, pos)
	Sfx.play("hit", pos, 2.0)
	if t.hp <= 0.0:
		_collapse(t)


func _wall_hit(amount: float, pos: Vector3, attacker: Node) -> void:
	var best: Tower = null
	var bd := 26.0
	for t: Tower in towers:
		if t.alive and t.global_position.distance_to(pos) < bd:
			bd = t.global_position.distance_to(pos)
			best = t
	if best != null:
		_tower_hit(best, amount * 0.6, pos, attacker)
	else:
		FX.dust(world, pos)


func _collapse(t: Tower) -> void:
	t.alive = false
	Sfx.play("sink", t.global_position, 6.0)
	Game.say(tr("%s: một tháp pháo đã sập (%d/%d còn lại).") % [title(), alive_towers(), towers.size()])
	FX.explosion(world, t.global_position + Vector3(0, 10.0 * TOWER_SCALE, 0), 1.3)
	for k in 3:
		FX.burst(world, t.global_position + Vector3(0, 4.0 + k * 3.0, 0), Color(0.55, 0.50, 0.44, 0.85), 16, Vector3.UP, 80.0, 2.0, 7.0, 3.0, 5.0, 3.0, Vector3(0, -1.0, 0))
	FX.stone_hit(world, t.global_position + Vector3(0, 6.0 * TOWER_SCALE, 0))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(t.visual, "position:y", -10.225 * TOWER_SCALE * 0.55, 2.6).set_ease(Tween.EASE_IN)
	tw.tween_property(t.visual, "rotation", Vector3(randf_range(-0.25, 0.25), randf(), randf_range(-0.25, 0.25)), 2.6)
	var cyl := t.shape.shape as CylinderShape3D
	cyl.height = 10.2 * TOWER_SCALE * 0.45
	t.shape.position.y = cyl.height * 0.5
	if alive_towers() == 0 and state == "hostile":
		state = "breached"
		Game.say(tr("%s đã mất hết tháp pháo! Đổ bộ vào, hạ chỉ huy để chiếm pháo đài.") % title())
		world.call("quest_event", "on_fort_breached", [self])


func _fire_gun(t: Tower, ship: Ship) -> void:
	var from := t.top()
	var lead := ship.global_position + ship.velocity * (from.distance_to(ship.global_position) / Game.BALL_SPEED)
	var to := lead - from
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 1.0)
	var err := deg_to_rad(1.6)
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-err, err) * 1.5)
	var elev := _solve_elev(dist, lead.y + 1.5 - from.y) + _rng.randf_range(-err, err) * 0.5
	var v := (dir * cos(elev) + Vector3.UP * sin(elev)).normalized() * Game.BALL_SPEED
	var ball := Node3D.new()
	ball.set_script(Cannonball)
	ball.set("vel", v)
	ball.set("shooter", t)
	ball.set("dmg", 10.0)
	world.add_child(ball)
	ball.global_position = from + dir * 3.0
	if OS.get_environment("GM_DEBUG") != "":
		print("  fort gun from=", from.snapped(Vector3.ONE), " dist=", int(dist), " elev=", snappedf(rad_to_deg(elev), 0.1))
	FX.cannon_smoke(world, from + dir * 2.5, dir)
	Sfx.play("cannon", from, 2.0)


## Góc bắn thấp để trúng điểm cách `x` m theo phương ngang, cao hơn nòng `y` m.
static func _solve_elev(x: float, y: float) -> float:
	var v := Game.BALL_SPEED
	var g := Game.BALL_GRAV
	var disc := v * v * v * v - g * (g * x * x + 2.0 * y * v * v)
	if disc < 0.0:
		return deg_to_rad(45.0)
	return atan((v * v - sqrt(disc)) / (g * x))


func _fire_mortar(ship: Ship) -> void:
	var t: Tower = null
	for tt: Tower in towers:
		if tt.alive:
			t = tt
			break
	if t == null:
		return
	var from := t.top() + Vector3(0, 2, 0)
	var target := ship.global_position + Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8))
	var to := target - from
	to.y = 0.0
	var dist := to.length()
	var th := deg_to_rad(58.0)
	var v := sqrt(Game.BALL_GRAV * dist / sin(2.0 * th))
	var ball := Node3D.new()
	ball.set_script(Cannonball)
	ball.set("vel", to.normalized() * cos(th) * v + Vector3.UP * sin(th) * v)
	ball.set("shooter", t)
	ball.set("dmg", 32.0)
	ball.set("splash_radius", 10.0)
	ball.set("life", 20.0)
	world.add_child(ball)
	ball.global_position = from
	FX.muzzle_blast(world, from, Vector3.UP, 1.3)
	Sfx.play("cannon", from, 6.0)
	Game.say(tr("%s đang nã pháo cối! Đừng đứng yên.") % title())


func _process(delta: float) -> void:
	if world == null:
		return
	var focus: Vector3 = world.call("focus_position")
	var dist := Vector2(focus.x - global_position.x, focus.z - global_position.z).length()
	# Lính gác: dựng khi người chơi tới gần, dọn khi đi xa.
	if state != "captured":
		if fighters.is_empty() and dist < 320.0:
			_spawn_guards()
		elif not fighters.is_empty() and dist > 750.0:
			_clear_guards()
		elif not fighters.is_empty():
			_check_capture()
	# Pháo bắn tàu người chơi.
	var ship: Ship = world.get("player_ship")
	if state == "hostile" or state == "breached":
		if is_instance_valid(ship) and not ship.sinking:
			for t: Tower in towers:
				if not t.alive:
					continue
				t.gun_t -= delta
				if t.gun_t <= 0.0:
					t.gun_t = GUN_TIME + _rng.randf_range(-0.6, 0.6)
					if t.global_position.distance_to(ship.global_position) < GUN_RANGE:
						_fire_gun(t, ship)
			_mortar_t -= delta
			if _mortar_t <= 0.0:
				_mortar_t = MORTAR_TIME
				if absf(ship.speed) < 3.0 and global_position.distance_to(ship.global_position) < GUN_RANGE and alive_towers() > 0:
					_fire_mortar(ship)
	# Đã chiếm: sửa tàu miễn phí khi neo gần.
	if state == "captured" and is_instance_valid(ship) and not ship.sinking:
		var sd := global_position.distance_to(ship.global_position)
		if sd < 180.0 and absf(ship.speed) < 2.0 and not _repaired:
			_repaired = true
			if ship.hp < ship.max_hp:
				ship.repair_full()
				Game.hp_frac = 1.0
				Sfx.play("coin")
				Game.say(tr("Lính ở %s đã sửa tàu cho bạn, không lấy tiền.") % title())
		elif sd > 400.0:
			_repaired = false


# ---------- Lính gác, chiếm pháo đài ----------

## Tên pháo đài để hiển thị, đã dịch. display_name giữ tiếng Việt "Pháo đài <tên riêng>" (không dịch ở nguồn).
func title() -> String:
	return tr("Pháo đài %s") % _short_name()


func _short_name() -> String:
	for pre: String in ["Pháo đài ", "Fort "]:  # no-tr  (cả save cũ lỡ lưu tên đã dịch)
		if display_name.begins_with(pre):
			return display_name.substr(pre.length())
	return display_name


func _court_point(r_frac: float, a: float) -> Vector3:
	var l := Vector3(cos(a), 0, sin(a)) * half * r_frac
	var g := to_global(l)
	return Vector3(g.x, floor_y, g.z)


func _spawn_guards() -> void:
	_ever_spawned = true
	commander = Fighter.spawn(world, world, _court_point(0.15, 0.3), "enemy", "guard")
	commander.display_name = tr("Chỉ huy %s") % _short_name()
	commander.hp = 240.0
	commander.max_hp = 240.0
	commander.damage = 18.0
	commander.has_pistol = true
	commander.loot = 400
	fighters.append(commander)
	for i in GUARDS:
		var a := TAU * i / GUARDS + 0.2
		var f := Fighter.spawn(world, world, _court_point(0.55, a), "enemy", "guard")
		f.display_name = "Lính pháo đài"
		f.hp = 95.0
		f.max_hp = 95.0
		f.damage = 15.0
		f.has_pistol = i % 3 == 0
		f.loot = _rng.randi_range(30, 60)
		if i % 2 == 0:
			f.job = "patrol"
			f.points = [f.position, _court_point(0.55, a + PI * 0.6)]
		fighters.append(f)


func _clear_guards() -> void:
	for f_v in fighters:
		if is_instance_valid(f_v):
			(world.get("combatants") as Array).erase(f_v)
			(f_v as Node).queue_free()
	fighters = []
	commander = null


func _check_capture() -> void:
	for f_v in fighters:
		if is_instance_valid(f_v) and (f_v as Fighter).alive and (f_v as Fighter).team == "enemy":
			return
	_set_captured(true)


func _set_captured(announce: bool) -> void:
	state = "captured"
	_flag_mat.albedo_color = Color(0.70, 0.07, 0.07)
	var stripe := _flag.get_child(0) as MeshInstance3D
	(stripe.material_override as StandardMaterial3D).albedo_color = Color(0.85, 0.68, 0.20)
	for t: Tower in towers:
		t.alive = false
	if not Game.forts.has(fort_id):
		Game.forts.append(fort_id)
	# Lính của mình đứng gác.
	for f_v in fighters:
		if is_instance_valid(f_v) and not (f_v as Fighter).alive:
			continue
	for i in 3:
		var f := Fighter.spawn(world, world, _court_point(0.4, TAU * i / 3.0), "crew", "sailor")
		f.display_name = "Lính gác của bạn"
		f.loot = 0
	if not announce:
		return
	var cargo := Economy.loot_cargo("navy", 4, 2.0)
	Game.add_gold(3000)
	Sfx.play("coin")
	if cargo == "":
		Game.say(tr("Đã chiếm %s! +3.000 vàng. Tàu cập gần đây sẽ được sửa miễn phí.") % title())
	else:
		Game.say(tr("Đã chiếm %s! +3.000 vàng, %s. Tàu cập gần đây sẽ được sửa miễn phí.") % [title(), cargo])
	# Lộ rương trên đảo và các điểm lặn trong vùng lên hải đồ.
	if island != null and island.get("def") != null:
		var iid := str((island.get("def") as Dictionary)["id"])
		if not Game.viewpoints.has(iid):
			Game.viewpoints.append(iid)
	for site: Node3D in world.get("dive_sites"):
		var d: Dictionary = site.get("def")
		if Vector2(float(d["x"]) - global_position.x, float(d["z"]) - global_position.z).length() < 1600.0 and not Game.wrecks.has(str(d["id"])):
			Game.wrecks.append(str(d["id"]))
	world.call("quest_event", "on_fort_captured", [self])
	Game.save_game()
