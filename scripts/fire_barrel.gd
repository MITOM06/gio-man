class_name FireBarrel
extends Node3D
## Thùng thuốc nổ thả sau đuôi tàu: trôi trên mặt nước, KHÔNG tự nổ (AA9). Chỉ nổ khi:
##  - tàu khác phe cán vào (tàu thả và tàu cùng phe đi qua không sao);
##  - bị bắn trúng: đạn pháo (mạn, bắn đuổi, cối), súng quay, súng cầm tay.
## Thùng không ai đụng tới thì dọn lặng lẽ khi trôi quá xa hoặc thả quá MAX_AFLOAT thùng.

const ARM := 1.2           # giây đầu tàu chạm chưa nổ (còn sát đuôi tàu vừa thả)
const RADIUS := 15.0
const DAMAGE := 70.0
const HIT_R := 1.2         # bán kính thùng khi bị bắn
const MAX_AFLOAT := 8      # mỗi tàu giữ tối đa chừng này thùng trên mặt nước
const FAR := 900.0         # xa tàu người chơi hơn chừng này thì dọn
const GROUP := "fire_barrels"

var owner_ship: Ship
var _faction := ""
var _t := 0.0
var _gone := false
var _light: OmniLight3D


func _ready() -> void:
	if is_instance_valid(owner_ship):
		_faction = owner_ship.faction
		var mine: Array = get_tree().get_nodes_in_group(GROUP).filter(func(n: Node) -> bool: return (n as FireBarrel).owner_ship == owner_ship and not (n as FireBarrel)._gone)
		for i in mine.size() - (MAX_AFLOAT - 1):
			(mine[i] as FireBarrel)._gone = true
			(mine[i] as Node).queue_free()
	add_to_group(GROUP)
	var b := TownKit.wrap("barrel")
	b.scale = Vector3.ONE * 1.9
	add_child(b)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.1)
	_light.omni_range = 6.0
	_light.position = Vector3(0, 1.4, 0)
	add_child(_light)


## Thùng đầu tiên nằm trên đoạn from → to (đạn bay qua trong khoảng HIT_R + extra); null nếu không có.
static func on_segment(tree: SceneTree, from: Vector3, to: Vector3, extra := 0.0) -> FireBarrel:
	var best: FireBarrel = null
	var bd := INF
	var seg := to - from
	var len2 := maxf(seg.length_squared(), 0.0001)
	for n: Node in tree.get_nodes_in_group(GROUP):
		var b := n as FireBarrel
		if b._gone:
			continue
		var c := b.centre()
		var k := clampf((c - from).dot(seg) / len2, 0.0, 1.0)
		if (from + seg * k).distance_to(c) <= HIT_R + extra and k < bd:
			best = b
			bd = k
	return best


func centre() -> Vector3:
	return global_position + Vector3.UP * 0.6


## Bị bắn trúng.
func shot() -> void:
	if not _gone:
		_blow()


func _physics_process(delta: float) -> void:
	if _gone:
		return
	_t += delta
	global_position.y = Waves.height(global_position.x, global_position.z) + 0.2
	rotation = Vector3(sin(_t * 2.1) * 0.12, rotation.y, cos(_t * 1.7) * 0.12)
	_light.light_energy = 1.5 + 1.5 * absf(sin(_t * 4.0))
	var player: Variant = get_parent().get("player_ship")
	if is_instance_valid(player) and (player as Ship).global_position.distance_to(global_position) > FAR:
		_gone = true
		queue_free()
		return
	if _t < ARM:
		return
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.sinking or s == owner_ship or s.faction == _faction:
			continue
		var local := s.to_local(global_position)
		if absf(local.x) < s.half_beam + 0.8 and absf(local.z) < s.half_len + 0.8:
			_blow()
			return


func _blow() -> void:
	_gone = true
	var at := global_position
	FX.explosion(get_parent(), at, 1.0)
	Sfx.play("cannon_big", at, 4.0)
	var by: Node = owner_ship if is_instance_valid(owner_ship) else null
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.sinking:
			continue
		var local := s.to_local(at)
		# Khoảng cách tới mép thân tàu.
		var d := Vector2(maxf(absf(local.x) - s.half_beam, 0.0), maxf(absf(local.z) - s.half_len, 0.0)).length()
		if d < RADIUS:
			var dmg := DAMAGE * lerpf(1.0, 0.25, d / RADIUS)
			if s == owner_ship:
				dmg *= 0.4
			s.take_damage(dmg, at, by)
	queue_free()
