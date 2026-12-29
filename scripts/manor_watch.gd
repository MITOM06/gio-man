class_name ManorWatch
extends Crowd
## Lính canh quanh dinh thự (AQ1): hai người đứng cổng, hai người đi tuần vòng sân, đêm cũng như ngày. Dùng lại đường đi,
## truy đuổi, trở về của đám đông thị trấn (crowd.gd); mắt nhìn, nghi ngờ, la làng ở burglary.gd (_witness, caught).
## Vào sân mà không lẩn thì bị quát một câu trước, còn nấn ná thì coi như trộm.

const RING := [Vector2(0, 13.4), Vector2(11.7, 13.4), Vector2(11.7, 2.0), Vector2(11.7, -9.3), Vector2(0, -9.3), Vector2(-11.7, -9.3), Vector2(-11.7, 2.0), Vector2(-11.7, 13.4)]
const POSTS := [Vector2(-3.2, 18.5), Vector2(3.2, 18.5)]
const GATE_LINES := ["Nhà riêng của ngài chủ hãng buôn. Không có việc thì đi chỗ khác.", "Cổng này không mở cho người lạ."]

var m := {}
var home := ""                 # id căn dinh thự


static func ensure(world: Node, host: Node, isl: Island) -> void:
	if not isl.has_meta("manor") or isl.has_meta("manor_watch"):
		return
	var w := ManorWatch.new()
	w.name = "ManorWatch"
	w.m = isl.get_meta("manor")
	w.home = str(w.m.get("home", ""))
	isl.set_meta("manor_watch", w)
	host.add_child(w)
	w.setup(world, isl)
	(world.get("crowds") as Array).append(w)


## Điểm có nằm trong tường rào sân của dinh thự nào không (đứng dưới đất).
static func yard_at(isl: Island, p: Vector3) -> bool:
	if not isl.has_meta("manor"):
		return false
	var mm: Dictionary = isl.get_meta("manor")
	var l := Manor._local(mm, Vector2(p.x - isl.position.x, p.z - isl.position.z))
	return absf(l.x) < Manor.YX - 0.2 and l.y > Manor.YZ0 + 0.2 and l.y < Manor.YZ1 - 0.4 and p.y < float(mm["y"]) + 9.0


func _build() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	_space = get_world_3d().direct_space_state
	_tc = m["c"]
	_rng.seed = hash(home)
	for q: Vector2 in RING:
		nodes.append(_g(Manor.to_isl(m, q.x, q.y)))
	var n := RING.size()
	for i in n:
		links.append([posmod(i - 1, n), (i + 1) % n])
	# 8: lối vào trong cổng, 9: ngoài cổng, 10, 11: hai chỗ đứng gác.
	for q: Vector2 in [Vector2(0, 15.8), Vector2(0, 18.6)] + POSTS:
		nodes.append(_g(Manor.to_isl(m, q.x, q.y)))
	links.append([0, 9])
	(links[0] as Array).append(8)
	links.append([8, 10, 11])
	links.append([9])
	links.append([9])
	await _spawn_people()
	ready_done = is_inside_tree()


func _spawn_people() -> void:
	for i in 2:
		var gd := _make_guard(nodes[10 + i], [10 + i], GATE_LINES)
		gd.at = 10 + i
		gd.display_name = "Lính gác cổng"
		gd.rotation.y = float(m["yaw"])
		gd.set_meta("post", true)
		await get_tree().process_frame
	for i in 2:
		var gd2 := _make_guard(nodes[i * 4], range(RING.size()), GATE_LINES)
		gd2.at = i * 4
		gd2.patrol_i = (i * 4 + 1) % RING.size()
		gd2.display_name = "Lính canh sân"
		await get_tree().process_frame


func _step(c: Citizen, delta: float, ch: Node3D, on_land: bool) -> void:
	super(c, delta, ch, on_land)
	# Lính cổng về tới chỗ thì quay mặt ra đường.
	if c.kind == "guard" and c.patrol.size() == 1 and c.path.is_empty() and c.at == int(c.patrol[0]):
		_face_to(c, Vector3(sin(float(m["yaw"])), 0, cos(float(m["yaw"]))), delta, 3.0)


## Lính trong nhà cũng do tổ này quản lúc đã rút kiếm. Hết chuyện mà còn đứng trong nhà thì cứ gác ở đó.
func take_over(f: Fighter) -> void:
	f.set_meta("crowd_patrol", range(RING.size()))
	f.display_name = "Lính dinh thự"
	guards_fighting.append(f)


func _restore_guard(f: Fighter) -> void:
	var halls: Halls = world.get("halls")
	if halls != null and not halls.homes._near_home(f.global_position).is_empty():
		return
	super(f)
