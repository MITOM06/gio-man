class_name ShipRam
extends RefCounted
## AH2, AR4: hai tàu đâm nhau thì CẢ HAI đều hỏng, tính như một cú va thật, giống nhau cho mọi phe:
##  - năng lượng = tốc độ ép vào nhau bình phương × phần khối lượng của tàu kia (tàu to húc tàu nhỏ thì tàu nhỏ lãnh gần hết);
##  - chạm bằng mũi (sống mũi cứng) thì xuyên, bằng hông thì chỉ xô; hông là chỗ mềm nhất của bên bị đâm;
##  - vỏ dày (Ship.oak) đỡ bớt; mũi sắt (Ship.ram_level > 0) đâm bằng mũi thì đau gấp (1 + IRON × cấp) và mũi mình đỡ bấy nhiêu;
##  - lướt sượt qua mạn thì tốc độ ép gần bằng 0: chỉ xước sơn.
## Đâm xong hai tàu còn xô nhau: tàu nhẹ văng nhiều, lệch tâm thì quay mũi (Ship.shove, yaw_rate).
## Không tính: đang móc áp mạn, tàu đã chiếm chờ nổ. Hai tàu máy không thù nhau thì vẫn hỏng, nhưng không ai trả đũa và
## không chìm vì cú va đó.

const MIN_SPEED := 4.0      # m/s ép vào nhau: chậm hơn là chạm, không phải đâm
const POWER := 0.0022       # phần máu mất cho mỗi (m/s)² / 2, hai tàu bằng nhau, mũi vào hông, vỏ mỏng
const FLANK := 0.45         # chạm bằng hông thì chỉ gây chừng này phần
const STEM := 0.7           # mũi cứng hơn hông: nơi bị chạm là mũi thì hại chừng này phần
const BOW := 0.64           # cos góc giữa hướng mũi và hướng đâm: hơn chừng này là đâm bằng mũi (mũi sắt mới có tác dụng)
const IRON := 0.45
const CAP := 0.55           # một cú đâm không lấy quá chừng này máu tối đa (tàu nhỏ bị tàu lớn đâm vẫn còn kịp chạy)
const REST := 1.6           # giây trước khi hai tàu này đâm được lần nữa


## Lượng nước rẽ (tấn, xấp xỉ): nặng nhẹ của con tàu.
static func mass(s: Ship) -> float:
	return float(s.spec["length"]) * float(s.spec["beam"]) * float(s.spec["draft"]) * 0.5


## dash: vận tốc của a ngay trước khi chạm. Trả true nếu là một cú đâm (đã trừ máu hai bên).
static func crash(a: Ship, b: Ship, dash: Vector3, col: KinematicCollision3D) -> bool:
	if a.sinking or b.sinking or a.boarded or b.boarded or not a.is_target() or not b.is_target():
		return false
	var n := col.get_normal()        # từ b sang a
	n.y = 0.0
	if n.length() < 0.1:
		return false
	n = n.normalized()
	var push_a := maxf(-dash.dot(n), 0.0)
	var push_b := maxf((b.forward() * b.speed).dot(n), 0.0)
	var closing := -(dash - b.forward() * b.speed).dot(n)
	if closing < MIN_SPEED:
		return false
	a._ram_cd = REST
	b._ram_cd = REST
	var at := col.get_position()
	at.y = maxf(at.y, 0.8)
	var bow_a := clampf(-a.forward().dot(n), 0.0, 1.0)
	var bow_b := clampf(b.forward().dot(n), 0.0, 1.0)
	var to_b := damage(a, b, closing, bow_a, bow_b)
	var to_a := damage(b, a, closing, bow_b, bow_a)
	var feud := _counts(a, b)
	if not feud:
		to_b = minf(to_b, maxf(b.hp - b.max_hp * 0.1, 0.0))
		to_a = minf(to_a, maxf(a.hp - a.max_hp * 0.1, 0.0))
	var enemies := _enemies(a, b)
	_take(b, to_b, at, a if feud and (enemies or push_a >= push_b) else null)
	_take(a, to_a, at, b if feud and (enemies or push_b > push_a) else null)
	_lurch(a, at, closing, bow_a)
	_lurch(b, at, closing, bow_b)
	_recoil(a, b, closing, n, at)
	Sfx.play("hit", at, 6.0)
	Splinters.pool(a.get_parent()).planks(at + Vector3.UP, Vector3.UP, int(clampf(closing, 4.0, 14.0)), FX.RAW_WOOD, FX.RAW_WOOD, 1.0)
	for s: Ship in [a, b]:
		if s.faction == "player":
			FX.shake(clampf(closing * 0.05, 0.25, 0.7), 0.5)
			var lost := to_a if s == a else to_b
			if lost > s.max_hp * 0.03:
				Game.say(Loc.t("Hai tàu đâm nhau! Thân tàu mình mất %d máu.") % int(lost))
	return true


## Máu victim mất khi by đâm vào. bow_*: mũi bên đó hướng vào chỗ chạm tới đâu (1 = thẳng mũi, 0 = hông).
static func damage(by: Ship, victim: Ship, closing: float, bow_by: float, bow_victim: float) -> float:
	var share := mass(by) / (mass(by) + mass(victim))
	var d := POWER * 0.5 * closing * closing * share * lerpf(FLANK, 1.0, bow_by * bow_by) * lerpf(1.0, STEM, bow_victim)
	if by.ram_level > 0 and bow_by > BOW:
		d *= 1.0 + IRON * by.ram_level
	if victim.ram_level > 0 and bow_victim > BOW:
		d /= 1.0 + IRON * victim.ram_level
	d *= lerpf(1.0, victim.oak(), 0.6)      # AQ2: vỏ dày đỡ bớt, nhưng ít hơn lúc trúng đạn
	# Theo sức chịu của loại vỏ đó khi chưa gia cố: nâng giáp, hay trùm nhiều máu, thì cùng một cú đâm mất ít phần hơn.
	return minf(d * float(Game.spec(str(victim.spec["id"]))["hp"]), victim.max_hp * CAP)


## Hai tàu xô nhau theo khối lượng; n từ b sang a, at chỗ chạm.
static func _recoil(a: Ship, b: Ship, closing: float, n: Vector3, at: Vector3) -> void:
	for p: Array in [[a, b, n], [b, a, -n]]:
		var s: Ship = p[0]
		var o: Ship = p[1]
		var push: Vector3 = (p[2] as Vector3) * closing * mass(o) / (mass(s) + mass(o))
		var f := s.forward()
		s.speed = maxf(s.speed + push.dot(f) * 0.8, minf(s.speed, 0.0))       # phần dọc thân: hãm tốc độ
		var side := push - f * push.dot(f)
		s.shove += side * 0.45                                 # phần ngang: cả thân bị đẩy đi, nước cản lại
		var arm := at - s.global_position
		s.yaw_rate += clampf(arm.cross(push).y / (s.half_len * s.half_len) * 0.5, -0.3, 0.3)


## Hai tàu máy cùng phe (hoặc không thù nhau) đi cạnh nhau va quệt thì chỉ khựng lại, không tự diệt nhau.
static func _counts(a: Ship, b: Ship) -> bool:
	return a.faction == "player" or b.faction == "player" or Nations.hostile(a, b) or Nations.hostile(b, a)


static func _enemies(a: Ship, b: Ship) -> bool:
	for p: Array in [[a, b], [b, a]]:
		if (p[0] as Ship).faction == "player":
			var o := p[1] as Ship
			return Bounty.foe(o)
	return true


## by = null: không ai có lỗi với bên này (tàu buôn tự lao vào mình thì mình không bị truy nã, nó cũng không trả đũa).
static func _take(s: Ship, dmg: float, at: Vector3, by: Ship) -> void:
	if s.bracing:
		dmg /= Ship.BRACE_TAKE      # người nấp xuống thì người đỡ bị thương, chứ ván tàu vẫn vỡ như thường
	if by == null:
		s.weather_damage(dmg, at)
	else:
		s.take_damage(dmg, at, by)


## Bị đâm vào hông thì nghiêng đi, đâm bằng mũi thì chúi.
static func _lurch(s: Ship, at: Vector3, closing: float, bow: float) -> void:
	var k := clampf(closing / 12.0, 0.3, 1.0)
	s.kick(signf(s.to_local(at).x) * -0.11 * k * (1.0 - bow), 0.05 * k * bow)
