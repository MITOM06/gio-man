class_name GunPorts
extends RefCounted
## Pháo tầng dưới: biển yên thì nòng thu vào trong và nắp lỗ pháo đóng; vào chiến đấu (Ship.alarm), có người
## đòi bắn hay đứng vào khẩu thì nắp lật lên rồi pháo đẩy ra (~1,5 s). Chưa ra hết thì mạn chưa bắn được.

const RUN_IN := 0.66            # nòng lùi vào chừng này (m) khi thu: miệng nòng nằm sau nắp
const TIME := 1.5               # giây để mở nắp rồi đẩy pháo ra
const WAKE := 6.0               # đòi bắn khi đang đóng: giữ mở chừng này giây
const LID_OPEN := 0.85          # góc nắp khi mở (rad, hất lên)
const LID_SHUT := -PI * 0.5     # thả thẳng xuống che lỗ pháo

var ship: Ship
var run := 0.0                  # 0 = đóng kín, 1 = pháo đã đẩy ra hết
var wake := 0.0
var _low: Array


static func make(s: Ship) -> GunPorts:
	if (s.built.get("low_guns", []) as Array).is_empty():
		return null
	var g := GunPorts.new()
	g.ship = s
	g._low = s.built.low_guns
	for nm: String in ["Barrels", "Hold/Carts", "Lids"]:
		g._own(nm)
	g.apply()
	return g


## Khuôn dựng dùng chung MultiMesh cho mọi tàu cùng kiểu: tách riêng trước khi đổi ("Barrels" dùng chung cờ
## own_barrels với ShipDamage.show_gun).
func _own(path: String) -> void:
	var mmi := ship.visual.get_node_or_null(path) as MultiMeshInstance3D
	var key := "own_" + path.get_file().to_lower()
	if mmi == null or ship.has_meta(key):
		return
	ship.set_meta(key, true)
	var src := mmi.multimesh
	var own := MultiMesh.new()
	own.transform_format = MultiMesh.TRANSFORM_3D
	own.mesh = src.mesh
	own.instance_count = src.instance_count
	for k in src.instance_count:
		own.set_instance_transform(k, src.get_instance_transform(k))
	mmi.multimesh = own


## Đã đẩy ra hết chưa. Chưa thì ghi nhận là đang đòi bắn để mở cửa pháo.
func ready() -> bool:
	if run >= 1.0:
		return true
	wake = WAKE
	return false


func step(delta: float) -> void:
	wake = maxf(0.0, wake - delta)
	var want := 1.0 if (ship.alarm or wake > 0.0 or ship.held_gun.x >= 0) and not ship.sinking else 0.0
	if ship.sinking or run == want:
		return
	if run == 0.0 or run == 1.0:
		Sfx.play("chest_open", ship.global_position, -4.0)
	run = move_toward(run, want, delta / TIME)
	apply()


## Nắp lật trước (nửa đầu), pháo lăn ra sau (nửa sau); đóng thì ngược lại.
func apply() -> void:
	var barrels := ship.visual.get_node_or_null("Barrels") as MultiMeshInstance3D
	var carts := ship.visual.get_node_or_null("Hold/Carts") as MultiMeshInstance3D
	var lids := ship.visual.get_node_or_null("Lids") as MultiMeshInstance3D
	var lid_a := lerpf(LID_SHUT, LID_OPEN, smoothstep(0.0, 0.55, run))
	var inset := RUN_IN * (1.0 - smoothstep(0.45, 1.0, run))
	for k in _low.size():
		var e: Dictionary = _low[k]
		var side: int = e.side
		var sx := -1.0 if side == 0 else 1.0
		var turn := Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI)
		var broken: bool = int(e.i) < (ship.gun_broken[side] as Array).size() and ship.gun_broken[side][int(e.i)]
		var back := Vector3(-inset * sx, 0.0, 0.0)
		if carts != null:
			# Khẩu hỏng: bệ vỡ (ShipDamage) vẽ tại chỗ cũ, bệ lành giấu dưới nó ở đúng chỗ ấy.
			carts.multimesh.set_instance_transform(k, Transform3D(turn, (e.cart as Vector3) + (Vector3.ZERO if broken else back)))
		if barrels != null and not broken:
			var m: Vector3 = ship._muzzles(side)[int(e.i)]
			barrels.multimesh.set_instance_transform(int(e.barrel), Transform3D(turn, Vector3(m.x - 0.75 * sx, m.y, m.z) + back))
		if lids != null:
			lids.multimesh.set_instance_transform(k, Transform3D(turn * Basis(Vector3.BACK, lid_a), e.hinge))
