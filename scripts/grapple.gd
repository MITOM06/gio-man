class_name Grapple
extends Node3D
## Móc câu áp mạn: móc bay từ lan can tàu quăng sang cắn vào mạn tàu kia, rồi dây kéo hai thân sát dần.
## world.gd gọi step() mỗi khung cho tới khi sát nhau; dây tự bám theo hai tàu tới khi node bị xoá.
## Chỉ tàu địch dịch chuyển (tàu mình đứng yên cho người trên boong khỏi bị giật), không bao giờ cho hai thân đè nhau.

const FLY := 0.8            # giây một cái móc bay
const STAGGER := 0.17       # các móc quăng so le
const SWING_GAP := 7.0      # hai mạn còn cách chừng này là đu dây sang được
const JOIN_GAP := 0.9       # khe giữa hai thân khi đã áp sát (khớp BoardBattle)
const CLEAR := 0.45         # lúc kéo không cho hai thân gần nhau hơn chừng này
const CLOSE_MIN := 0.7      # m/s kéo ngang
const CLOSE_MAX := 2.6
const GIVE_UP := 40.0       # giây: quá lâu (vướng đảo...) thì coi như đã sát
const SEGS := 12

var mine: Ship
var foe: Ship
var side := 1.0             # tàu địch ở mạn nào của tàu mình
var by_foe := false         # địch quăng móc sang mình
var joined := false
var t := 0.0
var bites := 0

var _hooks: Array = []      # {a, b: toạ độ cục bộ trên tàu quăng / tàu bị móc; head, segs, delay, bit}
var _rope_mat: Material
var _iron: Material


func setup(my_ship: Ship, enemy: Ship, at_side: float, from_foe: bool) -> void:
	mine = my_ship
	foe = enemy
	side = at_side
	by_foe = from_foe
	_rope_mat = Human.flat(Color(0.52, 0.40, 0.22), 1.0)
	_iron = Human.flat(Color(0.12, 0.12, 0.13), 0.5)
	var n := clampi(int(minf(mine.half_len, foe.half_len) / 3.5), 3, 6)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.045
	rope.bottom_radius = 0.045
	rope.height = 1.0
	rope.radial_segments = 5
	rope.rings = 0
	for i in n:
		var k := lerpf(0.3, 0.66, float(i) / float(n - 1))
		var head := _hook_head()
		var segs: Array = []
		for j in SEGS:
			var m := MeshInstance3D.new()
			m.mesh = rope
			m.material_override = _rope_mat
			m.visible = false
			add_child(m)
			segs.append(m)
		head.visible = false
		var thrower_face := -side if by_foe else side
		_hooks.append({"a": _rail(_thrower(), k, thrower_face), "b": _rail(_victim(), k, -thrower_face),
			"head": head, "segs": segs, "delay": i * STAGGER, "bit": false, "flung": false})


func _thrower() -> Ship:
	return foe if by_foe else mine


func _victim() -> Ship:
	return mine if by_foe else foe


## Mép lan can mạn face ở phần t dọc thân (toạ độ cục bộ).
static func _rail(s: Ship, tt: float, face: float) -> Vector3:
	var p: Dictionary = s.prof
	var y := ShipBuilder.deck_y(p, tt) + float(p.bul)
	return Vector3(face * ShipBuilder.half_breadth(p, tt, y), y + 0.04, ShipLayout.z_of(p, tt))


## Móc ba ngạnh: cán dọc +Y, ngạnh quặp xuống từ đầu +Y.
func _hook_head() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var part := func(from: Vector3, to: Vector3, r: float) -> void:
		var cm := CylinderMesh.new()
		cm.top_radius = r * 0.6
		cm.bottom_radius = r
		cm.height = from.distance_to(to)
		cm.radial_segments = 5
		cm.rings = 0
		var m := MeshInstance3D.new()
		m.mesh = cm
		m.material_override = _iron
		m.position = (from + to) * 0.5
		m.basis = _along(to - from)
		root.add_child(m)
	part.call(Vector3(0, -0.45, 0), Vector3(0, 0.12, 0), 0.05)
	for i in 3:
		var d := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0))
		part.call(Vector3(0, 0.1, 0), d * 0.24 + Vector3(0, 0.16, 0), 0.045)
		part.call(d * 0.24 + Vector3(0, 0.16, 0), d * 0.34 + Vector3(0, -0.14, 0), 0.035)
	return root


static func _along(dir: Vector3) -> Basis:
	var up := dir.normalized()
	var x := up.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = up.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, up, x.cross(up).normalized())


# ---------- Vị trí tương đối ----------

## (x: khoảng cách ngang về phía đang áp, z: lệch dọc, th: lệch hướng) của tàu địch so với tàu mình.
func pose() -> Vector3:
	var rel := foe.global_position - mine.global_position
	return Vector3(rel.dot(mine.right()) * side, rel.dot(mine.forward()), wrapf(foe.rotation.y - mine.rotation.y, -PI, PI))


## Khe còn lại giữa hai mạn (chỉ có nghĩa khi đã gần song song).
func gap() -> float:
	return pose().x - mine.half_beam - foe.half_beam


## Đủ gần và đủ ngang hàng để đu dây sang.
func swingable() -> bool:
	if joined:
		return true
	var q := pose()
	return bites > 0 and q.x - mine.half_beam - foe.half_beam <= SWING_GAP and absf(q.y) < (mine.half_len + foe.half_len) * 0.35 and absf(q.z) < 0.25


## Hai thân (hình chữ nhật dài x rộng) có đè lên nhau không (chừa khe margin).
func overlap(q: Vector3, margin := CLEAR) -> bool:
	var a := Vector2(mine.half_beam, mine.half_len)
	var b := Vector2(foe.half_beam, foe.half_len)
	var u := Vector2(cos(q.z), sin(q.z))       # trục ngang của tàu địch
	var v := Vector2(-sin(q.z), cos(q.z))      # trục dọc
	var d := Vector2(q.x, q.y)
	for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN, u, v]:
		var ra := a.x * absf(axis.x) + a.y * absf(axis.y)
		var rb := b.x * absf(axis.dot(u)) + b.y * absf(axis.dot(v))
		if absf(d.dot(axis)) > ra + rb + margin:
			return false
	return true


func _place(q: Vector3) -> void:
	var at := mine.global_position + mine.right() * (side * q.x) + mine.forward() * q.y
	at.y = foe.global_position.y
	foe.rotation.y = mine.rotation.y + q.z
	foe.global_position = at


## Kéo một nhịp. Trả true khi hai mạn đã sát.
func step(delta: float) -> bool:
	delta = minf(delta, 0.05)      # máy khựng một nhịp thì tàu cũng không nhảy cóc
	t += delta
	if joined:
		_place(Vector3(mine.half_beam + foe.half_beam + JOIN_GAP, 0.0, 0.0))
		return true
	if bites < mini(2, _hooks.size()):
		return false
	var q := pose()
	var goal := mine.half_beam + foe.half_beam + JOIN_GAP
	# Dây căng dần: một giây đầu kéo nhẹ.
	var ease := clampf((t - FLY - STAGGER) / 1.2, 0.15, 1.0)
	if absf(q.z) > 0.3:
		# Còn lệch hướng nhiều: dạt ra đủ chỗ cho cả chiều dài thân mà xoay.
		goal = mine.half_beam + foe.half_len + 1.5
	var n := q
	if overlap(n):
		n.x += 2.5 * delta
	else:
		var turned := Vector3(n.x, n.y, move_toward(n.z, 0.0, 0.3 * ease * delta))
		if not overlap(turned):
			n = turned
		var slid := Vector3(n.x, move_toward(n.y, 0.0, clampf(absf(n.y) * 0.5, 0.4, 3.0) * ease * delta), n.z)
		if not overlap(slid):
			n = slid
		var v := clampf(absf(n.x - goal) * 0.35, CLOSE_MIN, CLOSE_MAX) * ease
		var pulled := Vector3(move_toward(n.x, goal, v * delta), n.y, n.z)
		if pulled.x > n.x or not overlap(pulled):
			n = pulled
	_place(n)
	if t > GIVE_UP or (absf(n.x - (mine.half_beam + foe.half_beam + JOIN_GAP)) < 0.06 and absf(n.y) < 0.4 and absf(n.z) < 0.03):
		joined = true
		_place(Vector3(mine.half_beam + foe.half_beam + JOIN_GAP, 0.0, 0.0))
	return joined


# ---------- Hình: móc bay và dây ----------

## Nâng điểm lên trên lan can nếu nó lọt vào trong thân tàu (dây vắt qua mạn chứ không xuyên ván).
static func over_hull(s: Ship, at: Vector3) -> Vector3:
	var l := s.visual.to_local(at)
	var p: Dictionary = s.prof
	var tt := ShipLayout.t_of(p, l.z)
	if tt <= 0.0 or tt >= 1.0:
		return at
	var rail := ShipBuilder.deck_y(p, tt) + float(p.bul)
	if l.y >= rail + 0.04 or absf(l.x) >= ShipBuilder.half_breadth(p, tt, l.y) + 0.04:
		return at
	l.y = rail + 0.04
	return s.visual.to_global(l)


func _process(_delta: float) -> void:
	if not is_instance_valid(mine) or not is_instance_valid(foe):
		visible = false
		return
	var from := _thrower()
	var to := _victim()
	for h: Dictionary in _hooks:
		var k := clampf((t - float(h.delay)) / FLY, 0.0, 1.0)
		if k <= 0.0:
			continue
		var head: Node3D = h.head
		var a := from.visual.to_global(h.a)
		var b := to.visual.to_global(h.b)
		var tip := a.lerp(b, k)
		tip.y += sin(k * PI) * (2.0 + a.distance_to(b) * 0.08)
		if not bool(h.flung):
			h.flung = true
			Sfx.play("rope", a, -2.0)
		head.visible = true
		if k < 1.0:
			head.global_position = over_hull(to, over_hull(from, tip))
			head.global_basis = _along(b - a)
		else:
			# Cắn vào mạn: ngạnh quặp vào phía trong lan can tàu bị móc.
			var inward := to.visual.to_global(Vector3(0.0, (h.b as Vector3).y, (h.b as Vector3).z)) - b
			inward.y = 0.0
			head.global_position = b + Vector3(0, 0.12, 0)
			head.global_basis = _along(inward.normalized() + Vector3.UP * 0.25)
			if not bool(h.bit):
				h.bit = true
				bites += 1
				Sfx.play("wood_break", b, -4.0)
				FX.burst(get_parent(), b, Color(0.45, 0.30, 0.16, 1.0), 14, Vector3.UP, 70.0, 2.0, 5.0, 0.9, 0.14, 0.2, Vector3(0, -9.0, 0))
				FX.shake(0.14, 0.2, b, 60.0)
		var end := head.global_position
		var len_ := a.distance_to(end)
		# Đang bay thì dây chùng nhiều, kéo căng rồi thì thẳng dần.
		var sag := minf(len_ * 0.09, 1.3) * (0.25 if joined else (1.0 if not bool(h.bit) else 0.55))
		var prev := a
		var segs: Array = h.segs
		for j in SEGS:
			var u := float(j + 1) / float(SEGS)
			var pt := a.lerp(end, u)
			pt.y -= sin(u * PI) * sag
			if j < SEGS - 1:
				pt = over_hull(to, over_hull(from, pt))
			var m: MeshInstance3D = segs[j]
			var d := pt - prev
			m.visible = d.length() > 0.01
			if m.visible:
				m.global_position = (pt + prev) * 0.5
				m.global_basis = _along(d).scaled_local(Vector3(1, d.length(), 1))
			prev = pt
