class_name Sniper
extends Fighter
## Lính bắn tỉa trên chòi cột buồm (cả tàu địch lẫn tàu mình). Đứng trên chòi, ôm súng trường kíp, bắn sang tàu kia
## và xuống boong lúc áp mạn. Không đi đâu; bị bắn chết thì rơi xuống. Trạm "top" trong Crew.stations.

const SNIPE_RANGE := 85.0     # tầm bắn (m)
const AIM_PLAYER := 1.7       # giây ngắm người chơi (thời gian cảnh báo)
const AIM_MAN := 1.2
const LOCK_T := 0.4           # chốt điểm bắn trước khi nổ súng: chạy khỏi chỗ đó là thoát
const DODGE_DIST := 1.2
const RELOAD_MIN := 7.0
const RELOAD_MAX := 10.0
const PLAYER_GAP := 6.0       # nghỉ giữa hai lần người chơi bị ngắm (mỗi lúc chỉ một xạ thủ)
const PLAYER_SHARE := 0.5     # khi còn mục tiêu khác, xác suất chọn người chơi
const DMG_PLAYER := 24.0
const DMG_MAN := 40.0
const CHANCE_PLAYER := 0.8    # trúng nếu đứng trơ (không lăn, không nấp, không chạy)
const STAB_DMG := 12.0
const HP_ENEMY := 60.0        # một phát súng ngắn (70) là hạ
const HP_CREW := 90.0

static var shots_enemy := 0   # kiểm thử đọc
static var shots_crew := 0
static var warnings := 0
static var player_hits := 0
static var sure_hit := false  # kiểm thử: bỏ may rủi
static var _aimer: Sniper = null
static var _player_wait := 0.0
static var _wait_frame := -1

var aim_target: Node3D = null
var aim_t := 0.0
var reload_t := randf_range(2.0, 5.0)
var _lock := Vector3.INF
var _lock_ship: Ship = null
var _glint: MeshInstance3D
var _stab_t := -1.0
var _fall := Vector3.ZERO
var _landed := false


## Biến người vừa dựng ở trạm "top" thành xạ thủ: súng trường trên tay, nhìn thấy từ xa.
func setup() -> void:
	hp = HP_CREW if team == "crew" else HP_ENEMY
	max_hp = hp
	has_pistol = false
	human.set_arms(human.melee_id, "sung_truong")
	human.set_show_gun(true)
	human.set_weapon("pistol", true)
	human.arms().gun.visibility_range_end = 220.0
	var q := SphereMesh.new()
	q.radius = 0.09
	q.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.92, 0.55)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 4.0
	q.material = mat
	_glint = MeshInstance3D.new()
	_glint.mesh = q
	_glint.visible = false
	add_child(_glint)


func space_key() -> int:
	return -ship.get_instance_id() if ship != null else 0


func alert(_target: Node, _spread := true) -> void:
	pass


func stagger(time := 0.8) -> void:
	_stab_t = -1.0
	reload_t = maxf(reload_t, time + 0.6)
	_drop_load()
	_drop_aim()
	human.restart(Human.A_HIT, 0.05)


func hurt(dmg: float, _attacker: Node, kind: String) -> void:
	if not alive:
		return
	hp -= dmg
	_hit_fx(_attacker, kind)
	if hp <= 0.0:
		_die(kind)
	else:
		stagger(0.6)


func _die(kind: String) -> void:
	_drop_aim()
	_glint.visible = false
	# Ngã văng ra khỏi chòi rồi rơi xuống boong (hoặc xuống biển).
	var out := Vector3(position.x, 0.0, position.z - _mast_z())
	out = out.normalized() if out.length() > 0.05 else Vector3(1, 0, 0)
	_fall = out * 0.8 + Vector3(0, 1.0, 0)
	super._die(kind)


func surrender() -> void:
	_drop_aim()
	super.surrender()


func _mast_z() -> float:
	var mi := int(station.get("mast", 0))
	return float((ship.mast_list[mi] as Dictionary).z) if mi < ship.mast_list.size() else position.z


func _drop_aim() -> void:
	aim_target = null
	aim_t = 0.0
	_lock = Vector3.INF
	if _glint != null:
		_glint.visible = false
	if _aimer == self:
		_aimer = null


# ---------- Vòng lặp ----------

func _physics_process(delta: float) -> void:
	if not alive:
		_do_fall(delta)
		return
	var focus: Vector3 = world.call("focus_position")
	var far := global_position.distance_to(focus)
	human.anim.active = far < 160.0
	visible = far < 220.0
	var frame := Engine.get_physics_frames()
	if frame != _wait_frame:
		_wait_frame = frame
		_player_wait = maxf(0.0, _player_wait - delta)
	if state == "surrender":
		human.play(Human.A_CROUCH_IDLE, 0.3)
		return
	# Tàu địch đã đầu hàng (hạ hết người trên boong): xạ thủ cũng buông súng.
	var boarding: Dictionary = world.get("_boarding")
	if team == "enemy" and not boarding.is_empty() and boarding.get("enemy") == ship and bool(boarding.get("done", false)):
		surrender()
		return
	if _melee(delta):
		return
	reload_t = maxf(0.0, reload_t - delta)
	if aim_target != null:
		_aim_step(delta)
		return
	_hold_watch(delta)
	if reload_t <= 0.0:
		var t := _pick_target()
		if t != null:
			aim_at(t)
		else:
			reload_t = 0.5


func _do_fall(delta: float) -> void:
	if not _landed:
		_fall.y -= 9.8 * delta
		position += _fall * delta
		# Luôn rơi xuống boong, không văng qua mạn.
		var keep := maxf(0.3, ShipLayout.deck_half_width(ship.prof, position.z) - 0.5)
		position.x = clampf(position.x, -keep, keep)
		var t := ShipLayout.t_of(ship.prof, position.z)
		position.z = ShipLayout.z_of(ship.prof, clampf(t, 0.05, 0.95))
		var floor_at := ShipLayout.floor_y(ship.prof, position.x, position.z)
		if position.y <= floor_at and _fall.y < 0.0:
			position.y = floor_at
			_landed = true
			Sfx.play("jump_land", global_position, -4.0)
		return
	super._physics_process(delta)


## Người chơi leo lên chòi này: rút kiếm đâm, không bắn.
func _melee(delta: float) -> bool:
	var pl: Node3D = world.get("character")
	var near: bool = team == "enemy" and bool(pl.get("active")) and bool(pl.get("alive")) and pl.get("ship") == ship \
		and str(pl.get("level")) == "top" and position.distance_to(pl.call("space_pos")) < 2.8
	if not near:
		if human.weapon == "sword":
			human.set_weapon("pistol")
		_stab_t = -1.0
		return false
	_drop_aim()
	var to: Vector3 = (pl.call("space_pos") as Vector3) - position
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * delta))
	_drop_load()
	human.set_weapon("sword", false, true)
	if _stab_t < 0.0:
		_stab_t = 0.0
		human.restart(Human.A_SWORD_ATTACK, 0.08, 1.2)
		return true
	var before := _stab_t
	_stab_t += delta
	if before < 0.55 and _stab_t >= 0.55:
		Sfx.play("sword_swing", global_position, -6.0)
		if Vector2(to.x, to.z).length() < 2.5:
			pl.call("hurt", STAB_DMG, self, "sword")
	if _stab_t >= 1.9:
		_stab_t = -1.0
	return true


## Đứng canh / nạp đạn: nhích quanh cột về phía có địch, súng chĩa ra.
func _hold_watch(delta: float) -> void:
	_move_on_top(float(station.yaw), delta)
	rotation.y = lerp_angle(rotation.y, float(station.yaw), 1.0 - exp(-3.0 * delta))
	human.aim_pitch(-0.12)
	human.set_weapon("pistol")
	if not _loaded:
		human.play(Human.A_IDLE, 0.25)
		_reload_step(delta)
		return
	human.play(Human.A_PISTOL_AIM, 0.25)


## Đứng ở phía của chòi nhìn về hướng yaw (cột buồm không chắn đường ngắm). Hai người một chòi thì đứng lệch nhau.
func _move_on_top(yaw: float, delta: float) -> void:
	var mi := int(station.get("mast", 0))
	if mi >= ship.mast_list.size():
		return
	var m: Dictionary = ship.mast_list[mi]
	var a := yaw + float(station.get("off", 0.0))
	var r := maxf(float(m.top_r) - 0.3, float(m.r) + 0.3)
	var goal := Vector3(sin(a) * r, position.y, float(m.z) + cos(a) * r)
	var here := Vector2(position.x, position.z - float(m.z))
	var cur := atan2(here.x, here.y)
	var next := lerp_angle(cur, atan2(goal.x, goal.z - float(m.z)), 1.0 - exp(-3.0 * delta))
	position.x = sin(next) * r
	# Không lùi về phía mũi quá cột: xà và buồm treo ở đó, che mất người.
	position.z = float(m.z) + maxf(cos(next) * r, 0.15)


func _hostile_ship(s: Ship) -> bool:
	var boarding: Dictionary = world.get("_boarding")
	if not boarding.is_empty() and boarding.get("enemy") == s:
		return true
	return s.alarm and not s.sinking and (s.faction != "merchant" or Time.get_ticks_msec() - int(world.get("_last_fire_ms")) < 30000)


func _in_range(t: Node3D) -> bool:
	return global_position.distance_to(t.global_position) <= SNIPE_RANGE


## Người chơi đang lộ trên một con tàu (không ở dưới hầm / trong khoang / dưới nước).
func _player_exposed() -> bool:
	var pl: Node3D = world.get("character")
	if not bool(pl.get("active")) or not bool(pl.get("alive")):
		return false
	var s: Ship = pl.get("ship")
	if s == null or not str(pl.get("level")) in ["deck", "top", "climb", "swing"]:
		return false
	var mine: Ship = world.get("player_ship")
	return (s == mine or s == ship) and not ShipLayout.in_cabin(s.prof, pl.get("local")) and _in_range(pl)


## Người chơi đang nấp: ngồi thấp sát lan can / sau cột, hoặc cột buồm chắn giữa nòng súng và người.
func covered(pl: Node3D) -> bool:
	var s: Ship = pl.get("ship")
	if s == null:
		return true
	var at: Vector3 = pl.get("local")
	if not str(pl.get("level")) in ["deck", "top", "climb", "swing"] or ShipLayout.in_cabin(s.prof, at):
		return true
	var low := bool(pl.get("crouching"))
	if low and ShipLayout.deck_half_width(s.prof, at.z) - absf(at.x) < 0.9:
		return true
	var from := s.visual.to_local(global_position)
	for m: Dictionary in s.mast_list:
		var c := Vector2(0.0, float(m.z))
		var p2 := Vector2(at.x, at.z)
		if low and p2.distance_to(c) < float(m.r) + 1.2:
			return true
		# Đường đạn đi ngang qua thân cột (không tính cột mình đang đứng).
		var a2 := Vector2(from.x, from.z)
		if a2.distance_to(c) < 2.0:
			continue
		var seg := p2 - a2
		var k := clampf((c - a2).dot(seg) / maxf(0.001, seg.length_squared()), 0.0, 1.0)
		if k < 0.99 and (a2 + seg * k).distance_to(c) < float(m.r) + 0.1:
			return true
	return false


func _pick_target() -> Node3D:
	var list: Array = []
	var mine: Ship = world.get("player_ship")
	if team == "enemy":
		if not _hostile_ship(ship):
			return null
		for o_v in world.get("combatants"):
			if not is_instance_valid(o_v) or not (o_v is Fighter):
				continue
			var o := o_v as Fighter
			if o.alive and o.team == "crew" and (o.ship == mine or o.ship == ship) and ShipLayout.deck_of(o.ship.prof, o.position) == 0 and _in_range(o):
				list.append(o)
		var pl: Node3D = world.get("character")
		if _player_wait <= 0.0 and not is_instance_valid(_aimer) and _player_exposed() and not covered(pl) \
				and (list.is_empty() or randf() < PLAYER_SHARE):
			return pl
	elif team == "crew":
		for o_v in world.get("combatants"):
			if not is_instance_valid(o_v) or not (o_v is Fighter):
				continue
			var o := o_v as Fighter
			if o.alive and o.team == "enemy" and o.ship != null and (o.ship == mine or _hostile_ship(o.ship)) \
					and ShipLayout.deck_of(o.ship.prof, o.position) == 0 and _in_range(o):
				list.append(o)
	return null if list.is_empty() else list[randi() % list.size()]


## Bắt đầu ngắm. Ngắm người chơi thì có lời cảnh báo và ánh chớp ở đầu nòng.
func aim_at(t: Node3D) -> void:
	aim_target = t
	aim_t = 0.0
	_lock = Vector3.INF
	if t == world.get("character"):
		_aimer = self
		_player_wait = PLAYER_GAP
		warnings += 1
		Game.say(tr("Xạ thủ địch trên cột buồm đang ngắm bạn! Lăn (Space) hoặc ngồi nấp sát lan can!"))
		Sfx.play("alert", global_position, 2.0)


func _aim_step(delta: float) -> void:
	var player: bool = aim_target == world.get("character")
	if aim_target == null or not is_instance_valid(aim_target) or not bool(aim_target.get("alive")) or not _in_range(aim_target) \
			or (player and not bool(aim_target.get("active"))) or (not player and str(aim_target.get("team")) == "surrendered"):
		_drop_aim()
		reload_t = 1.0
		return
	var local := ship.visual.to_local(aim_target.global_position)
	var to := local + Vector3(0, 1.1, 0) - (position + Vector3(0, 1.4, 0))
	var yaw := atan2(to.x, to.z)
	_move_on_top(yaw, delta)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-8.0 * delta))
	human.aim_pitch(clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.95, 0.5))
	_drop_load()
	_loaded = true
	human.set_weapon("pistol")
	human.play(Human.A_PISTOL_AIM, 0.15)
	aim_t += delta
	var total := AIM_PLAYER if player else AIM_MAN
	if player:
		# Ánh chớp nháy nhanh dần ở đầu nòng.
		_glint.global_position = human.muzzle_position()
		_glint.visible = true
		var pulse := 1.0 + 0.6 * absf(sin(aim_t * (6.0 + 8.0 * aim_t / total)))
		_glint.scale = Vector3.ONE * clampf(global_position.distance_to(aim_target.global_position) / 16.0, 0.8, 3.0) * pulse
		if _lock == Vector3.INF and aim_t >= total - LOCK_T:
			_lock = aim_target.get("local")
			_lock_ship = aim_target.get("ship")
	if aim_t >= total:
		_fire()


func _fire() -> void:
	var t := aim_target
	var player: bool = t == world.get("character")
	var muzzle := human.muzzle_position()
	var at := t.global_position + Vector3(0, 1.1, 0)
	var hit := false
	if player:
		var moved: bool = t.get("ship") != _lock_ship or (t.get("local") as Vector3).distance_to(_lock) > DODGE_DIST
		var dodged: bool = bool(t.get("rolling")) or moved or covered(t)
		hit = not dodged and (sure_hit or randf() < CHANCE_PLAYER)
	else:
		hit = sure_hit or randf() < clampf(0.6 - global_position.distance_to(t.global_position) * 0.004, 0.25, 0.55)
	if not hit:
		at += Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 0.8), randf_range(-1.0, 1.0))
	_drop_aim()
	reload_t = randf_range(RELOAD_MIN, RELOAD_MAX)
	# Trận đổ bộ kéo vài phút: bắn thưa hơn, không thì xạ thủ trên chòi một mình quét hết quân.
	if not (world.get("_boarding") as Dictionary).is_empty():
		reload_t *= 2.5
	_loaded = false
	_load_left = minf(reload_t - 1.2, float(Weapons.GUNS[human.gun_id].reload) + 0.8)
	human.set_lock(false)
	human.kick()
	human.restart(Human.A_PISTOL_SHOOT, 0.05)
	var dir := (at - muzzle).normalized()
	FX.pistol_smoke(world, muzzle, dir)
	FX.pistol_smoke(world, muzzle + dir * 0.5, dir, false)
	if FX.juice:
		FX.tracer(world, muzzle, at)
	else:
		_tracer(muzzle, at)
	Sfx.play("pistol", global_position, 3.0)
	if team == "enemy":
		shots_enemy += 1
	else:
		shots_crew += 1
	if not hit:
		return
	if player:
		player_hits += 1
		t.call("hurt", DMG_PLAYER, self, "pistol")
	else:
		t.call("hurt", DMG_MAN, null, "pistol")


## Vệt đạn sáng thoáng qua, để biết bị bắn từ đâu.
func _tracer(a: Vector3, b: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(0.025, 0.025, a.distance_to(b))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.45, 0.7)
	m.material = mat
	var line := MeshInstance3D.new()
	line.mesh = m
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(world as Node).add_child(line)
	line.look_at_from_position((a + b) * 0.5, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	var tw := line.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.tween_callback(line.queue_free)
