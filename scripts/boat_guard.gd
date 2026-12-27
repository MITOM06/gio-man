class_name BoatGuard
extends Fighter
## AF6: người trên xuồng tuần tra của vụng neo (scripts/sabotage.gd): hai tay chèo và một lính súng ngồi mũi.
## Là Fighter thật nên trúng đạn súng, súng quay, đạn pháo, sức nổ. Chết thì ngã qua be xuồng xuống biển rồi chìm.
## Node là con của node xuồng nên trôi theo xuồng; mọi việc chèo lái, chọn mục tiêu do Sabotage lo.

const HP := 60.0              # như lính trên chòi: một phát súng ngắn là hạ
const FALL_T := 0.75          # từ chỗ ngồi văng qua be xuồng tới mặt nước
const FLOAT_T := 5.0          # xác nổi chừng này giây rồi chìm dần
const GONE_T := 14.0

var sab: Node                 # Sabotage
var qid := ""
var boat: Dictionary = {}
var seat := 0                 # 0, 1 = tay chèo; 2 = lính súng
var pose: RowPose
var sit_at := Vector3.ZERO    # chỗ ngồi / chỗ đứng bắn (cục bộ xuồng)
var stand_at := Vector3.ZERO
var stand_k := 0.0            # 0 = ngồi, 1 = đứng trên sạp mũi
var aiming := false           # Sabotage bật khi lính súng có mục tiêu
var aim_at := Vector3.ZERO    # toàn cục
var _shot_t := 0.0
var _fall_t := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _wet := false


## Còn làm việc được: chèo / bắn.
func fit() -> bool:
	return alive and sleep_t <= 0.0


## Người chơi với tới (đang bơi sát be xuồng, đứng trên mạn / bờ ngay cạnh): cùng không gian để đánh nhau được.
func _reach_ch() -> Node3D:
	var ch: Node3D = world.get("character")
	if ch == null or not bool(ch.get("active")) or str(ch.get("level")) == "hold":
		return null
	var d := ch.global_position - global_position
	return ch if absf(d.y) < REACH_Y + 0.6 and Vector2(d.x, d.z).length() < 4.0 else null


func space_key() -> int:
	var ch := _reach_ch()
	return int(ch.call("space_key")) if ch != null else -get_instance_id()


func space_pos() -> Vector3:
	var s: Ship = (world.get("character") as Node).get("ship")
	return s.visual.to_local(global_position) if is_instance_valid(s) else global_position


func facing_dir() -> Vector3:
	return global_basis.z.normalized()


# Ngồi trên xuồng: không chạy đi đâu, không ngã ra sàn, không bị dụ. Báo động do Sabotage quyết.
func alert(_target_: Node, _spread := true) -> void:
	_tell()


func lure(_at: Vector3, _run := false) -> void:
	pass


func knock_down() -> void:
	pass


func stagger(_time := 0.8) -> void:
	_shot_t = 0.0


func fall_asleep(time: float) -> void:
	if alive:
		sleep_t = time
		aiming = false


func wake() -> void:
	sleep_t = 0.0


func go_berserk(time: float) -> void:
	fall_asleep(time)


func blind(time: float) -> void:
	blind_t = time


func try_parry(_attacker: Node, _finisher: bool) -> bool:
	return false


func hurt(dmg: float, attacker: Node, kind: String) -> void:
	if not alive:
		return
	hp -= dmg
	wake()
	_hit_fx(attacker, kind)
	human.set_wounds(1.0 - hp / max_hp)
	if hp <= 0.0:
		_die(kind)
	_tell()


func _tell() -> void:
	if is_instance_valid(sab):
		sab.call_deferred("boat_hit", qid)


func _die(kind: String) -> void:
	alive = false
	state = "dead"
	aiming = false
	loot = 0                  # chìm theo xác, không ai lục được
	human.drop_weapon()
	human.anim.active = true
	if pose != null:
		pose.weight = 0.0
	human.restart(Human.A_DEATH, 0.12, 1.5)
	Sfx.play("stealth_kill" if kind == "stealth" else "death", global_position, -3.0)
	# Văng qua be xuồng: rơi hẳn ra ngoài be, nằm dọc theo xuồng nên không lọt vào vỏ.
	var node: Node3D = boat.node
	var side := float(boat.get("fall_side", 1.0 if seat % 2 == 0 else -1.0))
	_from = global_position
	_to = node.global_transform * Vector3(side * (Whaleboat.BEAM * Sabotage.BOAT_SC.x + 0.75), 0.0, position.z - 0.3)
	_fall_t = 0.0
	reparent(world, true)
	world.call("on_fighter_died", self, kind)


func _physics_process(delta: float) -> void:
	if not alive:
		_overboard(delta)
		return
	var dist := global_position.distance_to(world.call("focus_position"))
	visible = dist < 220.0
	human.anim.active = dist < 150.0
	blind_t = maxf(0.0, blind_t - delta)
	_shot_t = maxf(0.0, _shot_t - delta)
	if sleep_t > 0.0:
		sleep_t -= delta
	# Lính súng đứng dậy ngắm; tay chèo thì ngồi nguyên (Sabotage._row đặt tay và nhịp lưng).
	if seat == 2:
		stand_k = move_toward(stand_k, 1.0 if aiming else 0.0, delta / 0.6)
		var k := smoothstep(0.0, 1.0, stand_k)
		# Nhấc người lên trước rồi mới bước tới, bàn chân không quét qua ván ngồi.
		position = Vector3(0.0, lerpf(sit_at.y, stand_at.y, minf(1.0, k * 1.6)), lerpf(sit_at.z, stand_at.z, k))
		pose.weight = 1.0 - k
		var yaw := PI
		if aiming:
			var to: Vector3 = (get_parent() as Node3D).to_local(aim_at) - position
			yaw = atan2(to.x, to.z)
			human.aim_pitch(clampf(atan2(to.y - 1.4, Vector2(to.x, to.z).length()), -0.7, 0.5))
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-6.0 * delta))
		if stand_k > 0.5:
			human.set_weapon("pistol")
			if _shot_t <= 0.0:
				human.play(Human.A_PISTOL_AIM if _loaded else Human.A_IDLE, 0.25)
				if not _loaded:
					_reload_step(delta)      # xong trước nhịp bắn sau (Sabotage: 4–6,5 s)
			return
		_drop_load()
		human.set_weapon("none")
	human.play(Human.A_SIT, 0.3)


## Đã đứng vững và chĩa đúng hướng mục tiêu.
func ready_to_fire() -> bool:
	if not fit() or not aiming or stand_k < 1.0 or blind_t > 0.0:
		return false
	var to: Vector3 = (get_parent() as Node3D).to_local(aim_at) - position
	return absf(angle_difference(rotation.y, atan2(to.x, to.z))) < 0.15


## Nổ một phát tới điểm at (Sabotage quyết trúng hay trượt).
func fire(at: Vector3) -> void:
	var from := human.muzzle_position()
	var dir := (at - from).normalized()
	human.kick()
	human.restart(Human.A_PISTOL_SHOOT, 0.05)
	_shot_t = 0.6
	human.set_lock(false)
	_loaded = false
	_load_left = 3.0
	FX.pistol_smoke(world, from, dir)
	FX.tracer(world, from, at)
	Sfx.play("pistol", from, -3.0)


func _overboard(delta: float) -> void:
	_dead_t += delta
	if _fall_t >= 0.0 and _fall_t < 1.0:
		_fall_t = minf(1.0, _fall_t + delta / FALL_T)
		var wy := Waves.height(_to.x, _to.z)
		var p := _from.lerp(Vector3(_to.x, wy - 0.12, _to.z), _fall_t)
		p.y += sin(_fall_t * PI) * 0.85
		global_position = p
		if _fall_t >= 1.0:
			FX.splash(world, Vector3(p.x, wy, p.z), 0.7)
			Sfx.play("splash", p, -6.0)
			_wet = true
	elif _wet:
		var p2 := global_position
		p2 = _clear_of_boat(p2)
		p2.y = Waves.height(p2.x, p2.z) - 0.12 - maxf(0.0, _dead_t - FLOAT_T) * 0.3
		global_position = p2
	if _dead_t > GONE_T:
		(world.get("combatants") as Array).erase(self)
		queue_free()


## Xuồng chèo tới chỗ xác đang nổi: nước đẩy xác dạt ra khỏi vỏ xuồng.
func _clear_of_boat(p: Vector3) -> Vector3:
	var n: Variant = boat.get("node")
	if not is_instance_valid(n):
		return p
	var l: Vector3 = (n as Node3D).to_local(p)
	var hw := Whaleboat.BEAM * Sabotage.BOAT_SC.x + 0.55
	if absf(l.x) < hw and absf(l.z) < Whaleboat.HL * Sabotage.BOAT_SC.z + 1.3:
		l.x = hw * (1.0 if l.x >= 0.0 else -1.0)
		return (n as Node3D).to_global(l)
	return p
