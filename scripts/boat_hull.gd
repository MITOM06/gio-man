class_name BoatHull
extends StaticBody3D
## AF6: vỏ xuồng tuần tra (scripts/sabotage.gd). Đạn pháo trúng (cannonball.gd gọi take_damage) là vỡ xuồng.

var on_hit := Callable()


func take_damage(_dmg: float, at: Vector3, _shooter: Node = null) -> void:
	if on_hit.is_valid():
		on_hit.call(at)
