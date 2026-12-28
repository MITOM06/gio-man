class_name SwimHome
extends HuntSwim
## Anh em được lệnh rút về tàu mà tàu không có xuồng (AQ6): bơi ra thang mạn, trèo lên boong rồi về trạm.
## Dùng lại cách bơi, cách trèo của HuntSwim, không có cá và không đụng tới thuyền trưởng.


## Nhận một người đang bơi (Landing đã bỏ khỏi nhóm đi theo).
func take(f: Fighter) -> void:
	var n := f.human
	var id := f.crew_id
	f.set_physics_process(false)
	f.set_process(false)
	n.reparent(world, true)
	f.queue_free()
	_t = 0.0
	running = true
	men.append({"n": n, "id": id, "hp": 100.0, "st": "swim", "spd": float(MEN_SPD[men.size() % 2]) * 0.8, "t": 0.0, "y": 0.0, "phase": 0.0, "side": 1.0, "lt": 0.5})


func clear() -> void:
	for m: Dictionary in men:
		if is_instance_valid(m.n):
			(m.n as Node).queue_free()
	men = []
	running = false


func _process(delta: float) -> void:
	if not running or get_tree().paused:
		return
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s) or s.sinking:
		clear()
		return
	_t += delta
	for m: Dictionary in men.duplicate():
		if is_instance_valid(m.n):
			_do_man(m, s, delta)
		else:
			men.erase(m)
	if men.is_empty():
		running = false
		Game.say(tr("Anh em đã lên lại tàu."))
