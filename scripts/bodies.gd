class_name Bodies
extends Node
## Người không đi xuyên qua nhau (U2): người chơi, Fighter, dân thị trấn (Crowd) và dân đảo (npc.gd).
## Sau khi ai nấy đã tự bước, tách các cặp đang lấn vào nhau (lưới ô 1 m nên tốn theo số người, không theo số cặp).
##  - Người ngồi / đang giữ trạm đứng yên tại chỗ, người đi phải vòng qua; người chơi được nhường hơn người máy.
##  - Đẩy kèm lệch sang một bên để hai người đối đầu lách qua nhau.
##  - Đẩy bằng đúng hàm va chạm của chỗ đang đứng (ShipLayout.walk / move_and_collide) nên không ai lọt tường, rớt biển.
##  - Kẹt lâu không nhích được (cửa hẹp, cầu thang) thì thôi giữ khoảng cách rộng một lúc, để nghiêng vai lách qua nhau.
##  - AR1: đẩy ra chỉ là giữ khoảng cách cho đẹp. Phần cứng nằm ở limit(): không bước nào (tự đi hay bị đẩy) đưa hai tâm
##    người lại gần hơn CORE, hay đặt chân lên người đang nằm. Trước đây chỉ có đẩy: đám đông dồn vào lối hẹp cạnh miệng
##    hầm thì người trước đẩy vào người sau, hai lượt mỗi khung không gỡ hết nên cứ lấn nhau, đứng lên tay chân xác.

const MIN_D := 0.55          # hai tâm người không gần hơn chừng này
const LIMB := 0.04           # bàn chân, bàn tay người nằm: tâm người đứng cách ít nhất MIN_D / 2 + chừng này
const WOOD := -0.095         # đầu gờ miệng hầm: tâm người cách tâm thanh gỗ 0,18 m là chân vừa sát gỗ
const CORE := 0.42           # hai tâm người không bao giờ bước lại gần hơn chừng này (nghiêng vai lách qua nhau)
const CORE_THIN := 0.36      # đang xoay vai lách qua nhau trong lối hẹp (kẹt cả giây rồi): lối đi nhỏ nhất trên tàu chỉ rộng 0,4 m
const CORE_SIDE := 0.08      # hai người ngược chiều cùng kẹt cả giây trong khe chỉ chừa 0,24 m (cạnh miệng hầm): xoay ngang chen sát qua nhau, chạm vai thoáng qua
const CORE_TRUNK := 0.27     # tâm người với đầu, ngực, hông người nằm
const CORE_LIMB := 0.22      # với đùi, gối, bàn chân, bàn tay: vừa đủ đặt chân vào khe giữa
const CORE_WOOD := 0.15      # với bốn góc gờ miệng hầm
const DEEP_T := 0.2          # xác vừa đổ trúng chỗ mình đứng mà chừng này giây chưa tránh ra được thì bước hẳn qua
const DY := 1.2              # chênh cao hơn thì coi như khác tầng
const NEAR_R := 60.0         # chỉ xét quanh chỗ đang nhìn
const MAX_PUSH := 0.12       # m mỗi bước vật lý
const GHOST_T := 1.2
const AROUND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -1), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)]

const FREE := 0
const PLAYER := 1
const FIXED := 2

static var now: Bodies        # của thế giới đang chạy (Fighter hỏi mỗi bước chân)

var world: Node
var _live: Dictionary = {}     # không gian -> ô -> [Body] của người đứng, dựng lại mỗi bước vật lý
var _still: Dictionary = {}    # như trên của người nằm và đầu gờ miệng hầm: chỉ dựng lại khi có người ngã / dậy
var _still_key := 0
var _lying: Array = []         # [node] người nằm trong tầm, gom mỗi bước
var _woods: Array = []         # [tàu] trong tầm
var _deep: Dictionary = {}     # id -> đã đứng trong xác bao lâu
var _last: Dictionary = {}     # id -> vị trí sau lần tách trước (để biết người đó đang muốn đi đâu)
var _stuck: Dictionary = {}    # id -> [thời gian chạm liên tục, chỗ bắt đầu chạm]
var _ghost: Dictionary = {}    # id -> còn được lách sát (CORE_THIN) bao lâu
var _jam: Dictionary = {}      # id -> [chỗ kẹt, mấy lần liền phải lách ở đúng chỗ đó, lúc nào]
var _clock := 0.0
var _pressed: Dictionary = {}  # id -> vừa bị người khác chặn bước (limit): muốn đi mà đứng im, không thấy ở intent


class Body:
	var node: Node3D
	var id := 0
	var space := 0
	var pos := Vector3.ZERO     # cục bộ tàu, hoặc toàn cục trên đất
	var rank := 0
	var half := MIN_D * 0.5     # nửa khoảng cách phải giữ (bàn tay, bàn chân người nằm thì nhỏ)
	var lying := false
	var core := CORE            # 0 = không có phần cứng
	var intent := Vector2.ZERO  # quãng tự đi từ lần tách trước
	var push := Vector2.ZERO
	var blocked := false
	var touching := false
	var deep := false           # đang ở trong phần cứng của người nằm


func _init(w: Node) -> void:
	world = w
	name = "Bodies"
	now = self
	# Chạy sau người chơi (ưu tiên 10) và lính trong mỗi bước vật lý.
	process_physics_priority = 20


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_clock += delta
	var list := _gather()
	_build_still()
	var grids := {}
	for i in list.size():
		var b: Body = list[i]
		if not grids.has(b.space):
			grids[b.space] = {}
		_put(grids[b.space], b)
	_live = grids
	for t in _ghost.keys():
		_ghost[t] = float(_ghost[t]) - delta
		if _ghost[t] <= 0.0:
			_ghost.erase(t)
	if _jam.size() > 200:
		_jam.clear()
		_ghost.clear()
	# Lượt 2 để người còn lại nhận phần đẩy của người bị tường chặn.
	for pass_i in 2:
		if not _solve(list):
			break
		for b: Body in list:
			if b.push != Vector2.ZERO:
				_apply(b, b.push.limit_length(MAX_PUSH))
				b.push = Vector2.ZERO
	var last := {}
	var stuck := {}
	var deep := {}
	for b: Body in list:
		last[b.id] = b.pos
		if b.deep and b.node is Fighter:
			deep[b.id] = float(_deep.get(b.id, 0.0)) + delta
			if deep[b.id] > DEEP_T and (b.node as Fighter).step_over(Vector3.ZERO):
				deep.erase(b.id)
		if not _pressed.has(b.id) and (not b.touching or b.intent.length() < 0.005):
			continue
		var s: Array = _stuck.get(b.id, [0.0, b.pos])
		s[0] = float(s[0]) + delta
		var moved := Vector2(b.pos.x - (s[1] as Vector3).x, b.pos.z - (s[1] as Vector3).z).length()
		# Chạm cả giây mà gần như không nhích, hoặc cứ quẩn quanh người ta hai giây: thôi giữ khoảng cách rộng.
		if float(s[0]) > 1.0 and moved < 0.4 or float(s[0]) > 2.0:
			_ghost[b.id] = GHOST_T
			if b.node is PlayerCharacter:      # thuỷ thủ đứng trạm giữa lối hẹp không bị xô đi: người chơi phải qua được
				_jam[b.id] = [b.pos, 2, _clock]
			var f := b.node as Fighter
			if f != null and f.ship != null and f.ship.alarm and f.job == "station" and not f.muster and f.spot.is_empty() and not f.route.is_empty():      # chỉ lúc báo động, đang chạy về trạm
				var j: Array = _jam.get(b.id, [b.pos, 0, _clock])
				_jam[b.id] = [b.pos, int(j[1]) + 1 if (j[0] as Vector3).distance_to(b.pos) < 1.0 and _clock - float(j[2]) < 6.0 else 1, _clock]
		else:
			stuck[b.id] = s
	# Hai người đối đầu cứ chạm rồi nhích ra từng khung một: đếm lùi dần chứ đừng quên ngay, không thì chẳng bao giờ đủ một giây.
	for id: int in _stuck:
		if not stuck.has(id) and not _ghost.has(id) and last.has(id):
			var old: Array = _stuck[id]
			old[0] = float(old[0]) - delta * 0.5
			if float(old[0]) > 0.0:
				stuck[id] = old
	_last = last
	_pressed = {}
	_deep = deep
	_stuck = stuck


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


static func _put(g: Dictionary, b: Body) -> void:
	var c := _cell(b.pos)
	if not g.has(c):
		g[c] = []
	(g[c] as Array).append(b)


## Một lượt: cộng phần đẩy cho từng người. false = không cặp nào chạm.
func _solve(list: Array) -> bool:
	var any := false
	for a: Body in list:
		var ghost := _ghost.has(a.id)
		var g: Dictionary = _live[a.space]
		var st: Dictionary = _still.get(a.space, {})
		var c := _cell(a.pos)
		a.deep = false
		for off: Vector2i in AROUND:
			var near: Variant = g.get(c + off)
			if near != null:
				for b: Body in near:
					if b.id <= a.id or absf(a.pos.y - b.pos.y) > DY:
						continue      # mỗi cặp xét một lần
					any = _pair(a, b, _slim(a.id, b.id) if ghost or _ghost.has(b.id) else a.half + b.half) or any
			near = st.get(c + off)
			if near != null:
				for b: Body in near:
					if absf(a.pos.y - b.pos.y) > DY:
						continue
					if b.core > 0.0 and Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z).length_squared() < (b.core - 0.03) * (b.core - 0.03):
						a.deep = a.deep or b.core > CORE_WOOD
					if b.half > -1.0:
						any = _pair(a, b, b.core if ghost else a.half + b.half) or any
	return any


func _pair(a: Body, b: Body, gap: float) -> bool:
	var d := Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z)
	if absf(d.x) >= gap or absf(d.y) >= gap:
		return false
	var len := d.length()
	if len >= gap - 0.005:
		return false
	a.touching = true
	b.touching = true
	var ra := FIXED if a.blocked else a.rank
	var rb := FIXED if b.blocked or b.lying else b.rank
	if ra == FIXED and rb == FIXED:
		return false
	var n := d / len if len > 0.001 else Vector2.from_angle(float(a.id % 628) * 0.01)
	var over := gap - len
	var ka := 0.5 if ra == rb else (1.0 if ra < rb else 0.0)
	if ka > 0.0:
		a.push += _dodge(a, n, over * ka)
	if ka < 1.0:
		b.push += _dodge(b, -n, over * (1.0 - ka))
	return true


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


# ---------- Phần cứng ----------

## Người who trên tàu s định bước from -> to: chỗ được phép tới. Bước vào phần cứng của ai thì trượt quanh mép, trượt
## cũng vướng thì đứng lại. Lỡ đang ở trong (xác vừa đổ trúng, vừa nhảy sang) thì chỉ được bước ra. hit = [vướng người nằm].
func limit(who: Node3D, s: Ship, from: Vector3, to: Vector3, hit: Array = []) -> Vector3:
	if s == null or to.is_equal_approx(from):
		return to
	var sid := s.get_instance_id()
	var live: Dictionary = _live.get(sid, {})
	var still: Dictionary = _still.get(sid, {})
	if live.is_empty() and still.is_empty():
		return to
	var c := _cell(to)
	var slim := thin(who)
	var near: Array = []       # [tâm, bán kính, đang nằm]
	for off: Vector2i in AROUND:
		var l: Variant = live.get(c + off)
		if l != null:
			for b: Body in l:
				if absf(b.pos.x - to.x) > 0.8 or absf(b.pos.z - to.z) > 0.8 or absf(b.pos.y - to.y) > DY or not is_instance_valid(b.node) or b.node == who:
					continue
				var f := b.node as Fighter
				if f != null and (not f.alive or f.ship != s):
					continue
				near.append([(b.node as PlayerCharacter).local if f == null else f.foothold(), _slim(who.get_instance_id(), b.id) if slim else CORE, false])
		l = still.get(c + off)
		if l != null:
			for b: Body in l:
				if b.core > 0.0 and absf(b.pos.x - to.x) < 0.4 and absf(b.pos.z - to.z) < 0.4 and absf(b.pos.y - to.y) < DY:
					near.append([b.pos, b.core, b.core > CORE_WOOD])
	if near.is_empty():
		return to
	var a := Vector2(from.x, from.z)
	var q := Vector2(to.x, to.z)
	for k in 3:
		var free := true
		for e: Array in near:
			var o := Vector2((e[0] as Vector3).x, (e[0] as Vector3).z)
			var d := q.distance_to(o)
			if d >= float(e[1]) - 0.0005:
				continue
			var was := a.distance_to(o)
			if d >= was - 0.0001:
				continue
			free = false
			if not bool(e[2]):
				_pressed[who.get_instance_id()] = true
			elif hit.is_empty():
				hit.append(true)
			if k == 2:
				return from
			q = o + ((q - o) / d if d > 0.001 else (a - o).normalized()) * minf(float(e[1]), was)
		if free:
			break
	if q.is_equal_approx(Vector2(to.x, to.z)):
		return to
	return Vector3(q.x, NAN, q.y)       # đã trượt: nơi gọi phải thử lại qua vật cản của tàu


## Đang kẹt trong lối hẹp nên được xoay vai lách sát người khác.
func thin(who: Node3D) -> bool:
	return _ghost.has(who.get_instance_id())


## Lách một lần rồi vẫn mắc đúng chỗ đó: được chen sát hẳn.
func tight(who: Node3D) -> bool:
	return _tight(who.get_instance_id())


## Khoảng cách tâm khi a hoặc b đang lách. Đang về trạm, lách một lần rồi mà vẫn mắc ở đúng chỗ đó thì được sát hơn.
func _slim(a: int, b: int) -> float:
	return CORE_SIDE if _tight(a) or _tight(b) else CORE_THIN


func _tight(id: int) -> bool:
	return _ghost.has(id) and _jam.has(id) and int(_jam[id][1]) > 1 and _clock - float(_jam[id][2]) < 6.0


## Có ai đang đứng trong vòng r quanh at không (đường bước qua xác không được xuyên người).
func anyone(who: Node3D, s: Ship, at: Vector3, r: float) -> bool:
	var g: Dictionary = _live.get(s.get_instance_id(), {})
	for off: Vector2i in AROUND:
		for b: Body in g.get(_cell(at) + off, []):
			if b.node != who and absf(b.pos.y - at.y) < DY and Vector2(b.pos.x - at.x, b.pos.z - at.z).length() < r:
				return true
	return false


## Chỗ at trên tàu s trống cả người đứng lẫn người nằm.
func is_free(who: Node3D, s: Ship, at: Vector3) -> bool:
	var sid := s.get_instance_id()
	var c := _cell(at)
	for off: Vector2i in AROUND:
		for b: Body in (_live.get(sid, {}) as Dictionary).get(c + off, []):
			if b.node != who and absf(b.pos.y - at.y) < DY and Vector2(b.pos.x - at.x, b.pos.z - at.z).length() < CORE + 0.06:
				return false
		for b: Body in (_still.get(sid, {}) as Dictionary).get(c + off, []):
			if b.core > 0.0 and absf(b.pos.y - at.y) < DY and Vector2(b.pos.x - at.x, b.pos.z - at.z).length() < b.core + 0.03:
				return false
	return true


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
	_lying = []
	_woods = []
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
				_lying.append(f)
				continue
			if f.alive and (f.over_t >= 0.0 or not f.trav.is_empty()):
				if f.ship != null and f.foothold() != Vector3.INF:
					_add(list, f, f.ship, f.foothold(), FIXED)      # đang bước qua xác, sắp nhảy tới: giữ chỗ đặt chân
			elif f.alive and f.visible and f.global_position.distance_to(focus) < NEAR_R:
				_add(list, f, f.ship, f.position, FIXED if _holding(f) else FREE)
		elif c_v is PlayerCharacter:
			var p := c_v as PlayerCharacter
			# Đang leo, bơi, đu dây, lao xuống... thì không tính.
			if p.active and p.alive and p._hop_t < 0.0 and (p.level == "land" or p.level == "deck" or p.level == "hold"):
				_add(list, p, p.ship, p.local if p.ship != null else p.global_position,
					FIXED if int(world.get("swivel_at")) >= 0 else PLAYER)
	for s_v: Variant in [world.get("player_ship")] + (world.get("enemies") as Array):
		if is_instance_valid(s_v) and (s_v as Ship).global_position.distance_to(focus) < NEAR_R:
			_woods.append(s_v)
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
			_lying.append(n_v)
	return list


## Lưới người nằm + gờ hầm: chỉ dựng lại khi có người ngã, dậy, bị dọn, hay ra vào tầm.
func _build_still() -> void:
	var key := _woods.size()
	for s: Ship in _woods:
		key = key * 31 + s.get_instance_id()
	for f: Node3D in _lying:
		var p0: Vector3 = f.get_meta("lay")[0][0]
		key = key * 31 + f.get_instance_id() + int(p0.x * 512.0) + int(p0.z * 512.0) * 8191
	if key == _still_key:
		return
	_still_key = key
	_still = {}
	for f: Node3D in _lying:
		_add_lying(f)
	for s: Ship in _woods:
		_add_wood(s)


func _add_still(n: Node3D, space: int, pos: Vector3, half: float, core: float) -> void:
	var b := Body.new()
	b.node = n
	b.id = n.get_instance_id()
	b.space = space
	b.pos = pos
	b.rank = FIXED
	b.lying = true
	b.half = half
	b.core = core
	if not _still.has(space):
		_still[space] = {}
	_put(_still[space], b)


## Người đang nằm: các điểm đứng yên mà người đi phải vòng qua. Đầu, ngực, hông, ống chân chắn như một người đứng;
## bàn chân, bàn tay chỉ chắn vừa đủ để không ai đặt chân lên (pts theo thứ tự của LayBody.DEAD / DOWN, rồi tới các điểm
## giữa đầu-ngực, ngực-hông, hông-gối). half = -1: chỉ có phần cứng.
func _add_lying(f: Node3D) -> void:
	var on_ship := f.get("ship") as Ship       # dân thường không có "ship": luôn trên đất
	var space := 0 if on_ship == null else on_ship.get_instance_id()
	var y := f.position.y if on_ship != null else f.global_position.y
	var pts: Array = f.get_meta("lay")
	for k in pts.size():
		var at: Vector3 = pts[k][0]
		at.y = y
		var trunk := k <= 2 or k == 9 or k == 10
		_add_still(f, space, at, MIN_D * 0.5 if k <= 2 else (LIMB if k >= 5 and k <= 8 else -1.0), CORE_TRUNK if trunk else CORE_LIMB)
	var mid := ((pts[3][0] as Vector3) + (pts[4][0] as Vector3)) * 0.5
	mid.y = y
	_add_still(f, space, mid, MIN_D * 0.5, 0.0)


## Hai đầu gờ miệng hầm cạnh lối xuống: người cắt góc thì bị đẩy nhẹ ra cho chân khỏi xuyên gỗ.
func _add_wood(s: Ship) -> void:
	for at: Vector3 in s.built.get("hatch_ends", []):
		_add_still(s, s.get_instance_id(), at, WOOD, CORE_WOOD)
	for at: Vector3 in s.built.get("hatch_back", []):
		_add_still(s, s.get_instance_id(), at, -1.0, CORE_WOOD)      # góc cuối: chỉ không cho bước vào, không đẩy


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
		to = free_walk(f, f.ship, f.position, push, f.team == "crew" and f.ship == world.get("player_ship"))
		f.position = to
	else:
		to = _on_land(b.node, from, push)
		b.node.global_position = to
	b.pos = to
	if Vector2(to.x - from.x, to.z - from.z).dot(push) < 0.4 * push.length_squared():
		b.blocked = true


## Bước theo push, qua cả vật cản của tàu lẫn phần cứng của người khác.
func free_walk(who: Node3D, s: Ship, from: Vector3, push: Vector2, crew: bool) -> Vector3:
	var to := limit(who, s, from, _on_ship(s, from, push, crew))
	if not is_nan(to.y):
		return to
	to = _on_ship(s, from, Vector2(to.x - from.x, to.z - from.z), crew)
	return to if to.is_equal_approx(limit(who, s, from, to)) else from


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
