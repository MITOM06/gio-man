class_name FireBarrel
extends Node3D
## Thùng thuốc nổ thả sau đuôi tàu: trôi trên mặt nước, nổ khi tàu khác chạm vào hoặc hết ngòi.

const ARM := 1.2           # giây đầu chưa nổ (còn sát đuôi tàu mình)
const FUSE := 8.0
const RADIUS := 15.0
const DAMAGE := 70.0

var owner_ship: Ship
var _t := 0.0
var _light: OmniLight3D


func _ready() -> void:
	var b := Island.kit("barrel")
	b.scale = Vector3.ONE * 1.9
	add_child(b)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.1)
	_light.omni_range = 6.0
	_light.position = Vector3(0, 1.4, 0)
	add_child(_light)


func _physics_process(delta: float) -> void:
	_t += delta
	global_position.y = Waves.height(global_position.x, global_position.z) + 0.2
	rotation = Vector3(sin(_t * 2.1) * 0.12, rotation.y, cos(_t * 1.7) * 0.12)
	_light.light_energy = 1.5 + 1.5 * absf(sin(_t * (4.0 + _t)))
	if _t >= FUSE:
		_blow()
		return
	if _t < ARM:
		return
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.sinking or s == owner_ship:
			continue
		var local := s.to_local(global_position)
		if absf(local.x) < s.half_beam + 2.0 and absf(local.z) < s.half_len + 2.0:
			_blow()
			return


func _blow() -> void:
	var at := global_position
	for i in 3:
		FX.burst(get_parent(), at + Vector3(0, 1.0 + i, 0), Color(1.0, 0.5, 0.1, 0.9), 24, Vector3.UP, 180.0, 4.0, 10.0, 0.7, 1.5, 2.6, Vector3(0, -3.0, 0))
	FX.splash(get_parent(), at)
	Sfx.play("cannon", at, 7.0)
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
