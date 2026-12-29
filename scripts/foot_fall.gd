class_name FootFall
extends Node
## AR3 (29/12): tiếng chân của lính và thuỷ thủ đi trên bờ (trước đây chỉ có tiếng chân người chơi). Thưa và nhỏ: chỉ ba người đang đi
## gần nhất trong tầm nghe, đủ một sải chân mới kêu một tiếng, cả bọn không quá chừng tám tiếng một giây.
## Mười lần một giây mới xét một lượt, không gắn gì vào từng người.

const EAR := 17.0             # m
const MAX_WALK := 3
const TICK := 0.1
const GAP := 0.12             # hai tiếng của hai người cách nhau ít nhất chừng này giây
const DB_CREEP := -23.0
const DB_WALK := -15.0
const DB_RUN := -10.0

var world: Node
var _t := 0.0
var _now := 0.0
var _last := -1.0
var _pos := {}                # id -> [vị trí lượt trước, quãng đã đi từ tiếng trước, lượt]
var _turn := 0
var heard := 0                # kịch bản thử đọc


func _process(delta: float) -> void:
	_now += delta
	_t += delta
	if _t < TICK or world == null:
		return
	var dt := _t
	_t = 0.0
	var ch: PlayerCharacter = world.character
	if ch == null or not ch.active or ch.ship != null or ch.level == "dive":
		_pos.clear()
		return
	_turn += 1
	var ear := ch.global_position
	var movers: Array = []
	for c_v: Variant in world.combatants:
		if not is_instance_valid(c_v) or not (c_v is Fighter):
			continue
		var f := c_v as Fighter
		if f.ship != null or not f.alive or not f.visible:
			continue
		var p := f.global_position
		var d2 := p.distance_squared_to(ear)
		if d2 > EAR * EAR:
			continue
		var id := f.get_instance_id()
		var was: Array = _pos.get(id, [])
		if was.is_empty() or int(was[2]) != _turn - 1:
			_pos[id] = [p, 0.4 * randf(), _turn]
			continue
		var went := Vector2(p.x - (was[0] as Vector3).x, p.z - (was[0] as Vector3).z).length()
		var v := went / dt
		_pos[id] = [p, float(was[1]) + went if v > 0.35 and v < 9.0 else 0.0, _turn]
		if v > 0.35 and v < 9.0:
			movers.append([d2, id, f, v])
	if _pos.size() > 80:
		for k: int in _pos.keys():
			if int(_pos[k][2]) != _turn:
				_pos.erase(k)
	if movers.is_empty():
		return
	movers.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i in mini(MAX_WALK, movers.size()):
		var m: Array = movers[i]
		var v2 := float(m[3])
		var rec: Array = _pos[m[1]]
		if float(rec[1]) < (0.62 if v2 < 2.2 else (0.8 if v2 < 3.2 else 1.15)) or _now - _last < GAP:
			continue
		var f2 := m[2] as Fighter
		var fp := f2.global_position
		if fp.y < Waves.height(fp.x, fp.z) - 0.6:
			continue             # đang bơi
		rec[1] = 0.0
		_last = _now
		heard += 1
		var db := DB_RUN if v2 > 3.2 else (DB_CREEP if f2.has_meta("nest") or ch.crouching and f2.job == "follow" else DB_WALK)
		Sfx.play("step_wood" if world.halls.owns(fp) else GroundSound.at(world, fp), fp, db, 0.95)
