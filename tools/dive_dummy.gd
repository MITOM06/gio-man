extends Node3D
## Người bơi giả để thử cá mập và đàn cá.
var underwater := true
var alive := true
var hits := 0
var total := 0.0

func hurt(dmg: float, _attacker: Node, _kind: String) -> void:
	hits += 1
	total += dmg
