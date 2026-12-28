class_name Bodies
extends Node
## Người không đi xuyên qua nhau (U2): người chơi, Fighter, dân thị trấn (Crowd) và dân đảo (npc.gd).
## Sau khi ai nấy đã tự bước, tách các cặp đang lấn vào nhau (lưới ô 1 m nên tốn theo số người, không theo số cặp).
##  - Người ngồi / đang giữ trạm đứng yên tại chỗ, người đi phải vòng qua; người chơi được nhường hơn người máy.
##  - Đẩy kèm lệch sang một bên để hai người đối đầu lách qua nhau.
##  - Đẩy bằng đúng hàm va chạm của chỗ đang đứng (ShipLayout.walk / move_and_collide) nên không ai lọt tường, rớt biển.
##  - Kẹt lâu không nhích được (cửa hẹp, cầu thang) thì cho đi xuyên một lúc.

const MIN_D := 0.55          # hai tâm người không gần hơn chừng này
const LIMB := 0.04           # bàn chân, bàn tay người nằm: tâm người đứng cách ít nhất MIN_D / 2 + chừng này
const WOOD := -0.095         # đầu gờ miệng hầm: tâm người cách tâm thanh gỗ 0,18 m là chân vừa sát gỗ
const DY := 1.2              # chênh cao hơn thì coi như khác tầng
const NEAR_R := 60.0         # chỉ xét quanh chỗ đang nhìn
const MAX_PUSH := 0.12       # m mỗi bước vật lý
const GHOST_T := 1.2
const AROUND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -1), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)]

const FREE := 0
const PLAYER := 1
const FIXED := 2

var world: Node
var _last: Dictionary = {}     # id -> vị trí sau lần tách trước (để biết người đó đang muốn đi đâu)
var _stuck: Dictionary = {}    # id -> [thời gian chạm liên tục, chỗ bắt đầu chạm]
var _ghost: Dictionary = {}    # id -> còn được đi xuyên bao lâu


class Body:
	var node: Node3D
	var id := 0
	var space := 0
	var pos := Vector3.ZERO     # cục bộ tàu, hoặc toàn cục trên đất
	var rank := 0
	var half := MIN_D * 0.5     # nửa khoảng cách phải giữ (bàn tay, bàn chân người nằm thì nhỏ)
	var lying := false
	var intent := Vector2.ZERO  # quãng tự đi từ lần tách trước
	var push := Vector2.ZERO
	var blocked := false
	var touching := false


func _init(w: Node) -> void:
	world = w
	name = "Bodies"
	# Chạy sau người chơi (ưu tiên 10) và lính trong mỗi bước vật lý.
	process_physics_priority = 20


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var list := _gather()
	var grids := {}
	for i in list.size():
		var b: Body = list[i]
		if not grids.has(b.space):
			grids[b.space] = {}
		var g: Dictionary = grids[b.space]
		var c := Vector2i(floori(b.pos.x), floori(b.pos.z))
		if not g.has(c):
			g[c] = []
		(g[c] as Array).append(i)
	for t in _ghost.keys():
		_ghost[t] = float(_ghost[t]) - delta
		if _ghost[t] <= 0.0:
			_ghost.erase(t)
	# Lượt 2 để người còn lại nhận phần đẩy của người bị tường chặn.
	for pass_i in 2:
		if not _solve(list, grids):
			break
		for b: Body in list:
			if b.push != Vector2.ZERO:
				_apply(b, b.push.limit_length(MAX_PUSH))
				b.push = Vector2.ZERO
	var last := {}
	var stuck := {}
	for b: Body in list:
		last[b.id] = b.pos
		if not b.touching or b.intent.length() < 0.005:
			continue
		var s: Array = _stuck.get(b.id, [0.0, b.pos])
		s[0] = float(s[0]) + delta
		var moved := Vector2(b.pos.x - (s[1] as Vector3).x, b.pos.z - (s[1] as Vector3).z).length()
		# Chạm cả giây mà gần như không nhích, hoặc cứ quẩn quanh người ta hai giây: cho lách xuyên qua.
		if float(s[0]) > 1.0 and moved < 0.4 or float(s[0]) > 2.0:
			_ghost[b.id] = GHOST_T
		else:
			stuck[b.id] = s
	_last = last
	_stuck = stuck


## Một lượt: cộng phần đẩy cho từng người. false = không cặp nào chạm.
func _solve(list: Array, grids: Dictionary) -> bool:
	var any := false
	for i in list.size():
		var a: Body = list[i]
		# Điểm của người nằm không tự đẩy ai: cặp với người đứng do người đứng xét.
		if a.lying or _ghost.has(a.id):
			continue
		var g: Dictionary = grids[a.space]
		var c := Vector2i(floori(a.pos.x), floori(a.pos.z))
		for off: Vector2i in AROUND:
			var near: Variant = g.get(c + off)
			if near != null:
				for j: int in near:
					var b: Body = list[j]
					if j <= i and not b.lying:
						continue
					if absf(a.pos.y - b.pos.y) > DY or _ghost.has(b.id):
						continue
					var d := Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z)
					var len := d.length()
					var gap := a.half + b.half
					if len >= gap - 0.005:
						continue
					a.touching = true
					b.touching = true
					var ra := FIXED if a.blocked else a.rank
					var rb := FIXED if b.blocked else b.rank
					if ra == FIXED and rb == FIXED:
						continue
					var n := d / len if len > 0.001 else Vector2.from_angle(float(a.id % 628) * 0.01)
					var over := gap - len
					var ka := 0.5 if ra == rb else (1.0 if ra < rb else 0.0)
					if ka > 0.0:
						a.push += _dodge(a, n, over * ka)
					if ka < 1.0:
						b.push += _dodge(b, -n, over * (1.0 - ka))
					any = true
	return any


## Đẩy ra theo n, kèm lệch ngang (về phía đang muốn đi; đối đầu thẳng thì ai cũng lệch cùng một chiều tay).
func _dodge(b: Body, n: Vector2, amount: float) -> Vector2:
	var out := n * amount
	var v := b.intent.length()
	if v > 0.005:
		var t := Vector2(-n.y, n.x)
		if b.intent.dot(t) < -0.2 * v:
			t = -t
		out += t * maxf(amount, minf(v, 0.08) * 0.8)
	return out


# ---------- Gom người ----------

func _add(list: Array, node: Node3D, ship: Ship, pos: Vector3, rank: int) -> void:
	var b := Body.new()
	b.node = node
	b.id = node.get_instance_id()
	b.space = 0 if ship == null else ship.get_instance_id()
	b.pos = pos
	b.rank = rank
	if _last.has(b.id):
		var was: Vector3 = _last[b.id]
		var v := Vector2(pos.x - was.x, pos.z - was.z)
		if v.length() < 0.5:     # xa hơn là vừa bị dời chỗ, không phải đi bộ
			b.intent = v
	list.append(b)


func _gather() -> Array:
	var list: Array = []
	var focus: Vector3 = world.call("focus_position")
	for c_v: Variant in world.get("combatants"):
		if not is_instance_valid(c_v):
			continue
		if c_v is BoatGuard:
			continue      # ngồi yên trên xuồng, position là cục bộ theo xuồng: không ai xô được
		if c_v is Fighter:
			var f := c_v as Fighter
			# Người đang nằm (chết hoặc ngã): người khác đi vòng, không giẫm xuyên qua.
			if f.has_meta("lay") and f.visible and f.global_position.distance_to(focus) < NEAR_R:
				_add_lying(list, f)
				continue
			if f.alive and f.trav.is_empty() and f.visible and f.global_position.distance_to(focus) < NEAR_R:
				_add(list, f, f.ship, f.position, FIXED if _holding(f) else FREE)
		elif c_v is PlayerCharacter:
			var p := c_v as PlayerCharacter
			# Đang leo, bơi, đu dây, lao xuống... thì không tính.
			if p.active and p.alive and p._hop_t < 0.0 and (p.level == "land" or p.level == "deck" or p.level == "hold"):
				_add(list, p, p.ship, p.local if p.ship != null else p.global_position,
					FIXED if int(world.get("swivel_at")) >= 0 else PLAYER)
	for s_v: Variant in [world.get("player_ship")] + (world.get("enemies") as Array):
		if is_instance_valid(s_v) and (s_v as Ship).global_position.distance_to(focus) < NEAR_R:
			_add_wood(list, s_v)
	for cr: Crowd in world.get("crowds"):
		if not cr.visible:
			continue
		for c_v: Variant in cr.people:
			if not is_instance_valid(c_v):
				continue
			var z := c_v as Crowd.Citizen
			if z.visible and z.global_position.distance_to(focus) < NEAR_R:
				var sits := z.flee_t <= 0.0 and not z.back and (z.kind == "talker" or z.kind == "buyer" or z.kind == "sitter")
				_add(list, z, null, z.global_position, FIXED if sits else FREE)
	for isl: Island in world.get("islands"):
		if isl.position.distance_to(focus) > isl.bound * 1.1 + NEAR_R:
			continue
		for n: Node3D in isl.npcs:
			# Lính tuần / dân nói chuyện được của Crowd đã tính ở trên.
			if n is Crowd.Citizen or not n.visible or n.global_position.distance_to(focus) >= NEAR_R:
				continue
			_add(list, n, null, n.global_position, FREE if str(n.get("role")) == "villager" else FIXED)
	# Dân thường đang nằm (chết / gục, AB4): người đi phải vòng qua như với xác lính.
	for n_v: Variant in Civilians.lying:
		if is_instance_valid(n_v) and (n_v as Node3D).visible and (n_v as Node3D).has_meta("lay") \
				and (n_v as Node3D).global_position.distance_to(focus) < NEAR_R:
			_add_lying(list, n_v)
	return list


## Người đang nằm: các điểm đứng yên mà người đi phải vòng qua. Đầu, ngực, hông, ống chân chắn như một người đứng;
## bàn chân, bàn tay chỉ chắn vừa đủ để không ai đặt chân lên (pts theo thứ tự của LayBody.DEAD / DOWN).
func _add_lying(list: Array, f: Node3D) -> void:
	var on_ship := f.get("ship") as Ship       # dân thường không có "ship": luôn trên đất
	var pts: Array = f.get_meta("lay")
	var at: Array = [pts[0][0], pts[1][0], pts[2][0], ((pts[3][0] as Vector3) + (pts[4][0] as Vector3)) * 0.5,
		pts[5][0], pts[6][0], pts[7][0], pts[8][0]]
	for k in at.size():
		var b := Body.new()
		b.node = f
		b.id = f.get_instance_id() * 8 + k
		b.space = 0 if on_ship == null else on_ship.get_instance_id()
		b.pos = at[k]
		b.pos.y = f.position.y if on_ship != null else f.global_position.y
		b.rank = FIXED
		b.lying = true
		if k >= 4:
			b.half = LIMB
		list.append(b)


## Hai đầu gờ miệng hầm cạnh lối xuống: người cắt góc thì bị đẩy nhẹ ra cho chân khỏi xuyên gỗ.
func _add_wood(list: Array, s: Ship) -> void:
	var ends: Array = s.built.get("hatch_ends", [])
	for k in ends.size():
		var b := Body.new()
		b.node = s
		b.id = s.get_instance_id() * 8 + k
		b.space = s.get_instance_id()
		b.pos = ends[k]
		b.rank = FIXED
		b.lying = true
		b.half = WOOD
		list.append(b)


## Ngồi, giữ trạm, cầm lái, đầu hàng: không được xô khỏi chỗ.
func _holding(f: Fighter) -> bool:
	if f.state == "surrender":
		return true
	if f.state != "idle":
		return false
	return f.job == "sit" or f.job == "helm" or (f.job == "station" and f.route.is_empty() and not f.muster)


# ---------- Đẩy, theo đúng va chạm của chỗ đứng ----------

func _apply(b: Body, push: Vector2) -> void:
	var from := b.pos
	var to := from
	if b.node is PlayerCharacter:
		to = _push_player(b.node as PlayerCharacter, push)
	elif b.space != 0:
		var f := b.node as Fighter
		to = _on_ship(f.ship, f.position, push, f.team == "crew" and f.ship == world.get("player_ship"))
		f.position = to
	else:
		to = _on_land(b.node, from, push)
		b.node.global_position = to
	b.pos = to
	if Vector2(to.x - from.x, to.z - from.z).dot(push) < 0.4 * push.length_squared():
		b.blocked = true


func _on_ship(s: Ship, from: Vector3, push: Vector2, crew: bool) -> Vector3:
	var p: Dictionary = s.prof
	# Người đứng ngoài thang không bị đẩy rơi vào lỗ thang; dưới boong / trên thang thì đi được tiếp.
	var on_stair := not ShipLayout.stair_at(p, from).is_empty()
	return ShipLayout.walk(p, s.obstacles, s.built.get("obstacles_hold", []), from, push,
		on_stair or ShipLayout.deck_of(p, from) > 0, on_stair, crew)


func _push_player(p: PlayerCharacter, push: Vector2) -> Vector3:
	if p.ship != null:
		var np := _on_ship(p.ship, p.local, push, false)
		# Đang nhảy thì giữ độ cao.
		p.local = Vector3(np.x, np.y if p._on_floor else p.local.y, np.z)
		p.position = p.local
		return p.local
	var was := p.global_position
	var motion := Vector3(push.x, 0, push.y)
	var hit := p.move_and_collide(motion)
	if hit != null:
		p.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	# Không xô người chơi khỏi mép cầu tàu / mái nhà / xuống biển.
	if p.is_on_floor() and _ray(p.global_position + Vector3(0, 0.5, 0), p.global_position - Vector3(0, 0.8, 0)).is_empty():
		p.global_position = was
	return p.global_position


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return (world as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


## Lính / dân trên đất: không xuyên tường, không xuống nước, không hụt khỏi chỗ đang đứng.
func _on_land(n: Node3D, from: Vector3, push: Vector2) -> Vector3:
	var to := from + Vector3(push.x, 0, push.y)
	var ahead := Vector3(push.x, 0, push.y).normalized() * 0.25
	if not _ray(from + Vector3(0, 0.9, 0), to + Vector3(0, 0.9, 0) + ahead).is_empty():
		return from
	if n is Crowd.Citizen:
		var z := n as Crowd.Citizen
		var cr := z.get_parent() as Crowd
		var gy := cr.ground_y(to.x, to.z)
		if gy < 0.5 and not cr._on_pier(to.x, to.z):
			return from
		to.y = gy + z.ground_off
		return to
	if n is not Fighter:
		var isl := n.get_parent() as Island
		if isl != null:
			if n.call("_blocked_step", from - isl.position, to - isl.position):
				return from
			to.y = isl.position.y + isl.height_local(to.x - isl.position.x, to.z - isl.position.z)
		return to
	var th: float = world.call("terrain_height", from)
	if absf(from.y - th) < 0.15:
		var h: float = world.call("terrain_height", to)
		if h < -0.3:
			return from
		to.y = h
	else:
		# Đứng trên mặt thành / sàn gỗ: phải còn chỗ đặt chân.
		var hit := _ray(to + Vector3(0, 0.5, 0), to - Vector3(0, 0.6, 0))
		if hit.is_empty():
			return from
		to.y = (hit["position"] as Vector3).y
	return to
