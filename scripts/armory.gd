class_name Armory
extends Node3D
## Kho vũ khí của thuyền trưởng (AQ6): giá gỗ áp vách trong phòng thuyền trưởng, mỗi món đang sở hữu treo một chỗ;
## món đang mang trên người thì chỗ đó trống, có thẻ da treo ở móc. Đổi vũ khí chỉ làm được ở đây (và ở căn cứ).
##
## Khung giá (frame) gộp vào lưới khoang tàu; món vũ khí là nút riêng vì đổi trong lúc chơi.
## Toạ độ của giá: gốc ở chân giá giữa vách, +Z quay ra phòng, +X sang phải khi đứng nhìn vào giá.

const W := 1.42          # bề ngang cả khung
const H := 1.84
const D := 0.30          # tủ ngăn kéo ở chân giá; phần giá phía trên mỏng hơn
const BASE_H := 0.34
const FACE := 0.030      # mặt ván hậu
const HANG := 0.105      # trục món treo cách vách
const REACH := 1.15      # đứng cách chỗ đứng trước giá chừng này thì mở được

## Chỗ treo: gốc món (x, y) và kiểu ("xuoi" chuôi trên mũi dưới, "nguoc" đầu trên cán dưới, "dung" súng dựng, "ngang" súng nằm).
const SLOTS := {
	"sung_truong": [-0.510, BASE_H + 0.362, "dung"],
	"sung_ky_binh": [-0.350, BASE_H + 0.362, "dung"],
	"sung_loe": [-0.190, BASE_H + 0.362, "dung"],
	"dao": [-0.190, 1.66, "xuoi"],
	"kiem_dai": [-0.045, 1.60, "xuoi"],
	"kiem_doi": [0.075, 1.60, "xuoi"],
	"kiem_cong": [0.195, 1.60, "xuoi"],
	"kiem_ban": [0.338, 1.60, "xuoi"],
	"riu": [0.521, 0.72, "nguoc"],
	"sung_ngan": [0.030, 0.46, "ngang"],
	"sung_hai_nong": [0.335, 0.46, "ngang"],
}

## Độ cao ngàm ôm nòng của súng dựng.
const NECK := {"sung_truong": 1.48, "sung_ky_binh": 1.28, "sung_loe": 1.08}
## Song kiếm treo thanh trước thanh sau, cách nhau chừng này.
const TWIN := 0.10


## Độ cao hai chốt đỡ của món treo.
static func _pin_y(id: String) -> float:
	var y := float(SLOTS[id][1])
	match id:
		"riu": return y + 0.335
		"dao": return y - 0.050
		"kiem_ban": return y - 0.104
	return y - 0.062

const OAK := Color(0.36, 0.23, 0.13)
const OAK_D := Color(0.25, 0.155, 0.09)
const BAIZE := Color(0.115, 0.17, 0.135, ShipBuilder.M_CLOTH)

static var _tag_mesh: ArrayMesh
static var _stand_mesh: ArrayMesh

var mine := false                # kho của người chơi (Game.arms_owned); tàu khác treo sẵn vài món cho có người ở
var _decor: Array = []
var _sig := ""
var _t := 0.0
var _items := {}                 # id -> nút món đang treo
var _tags := {}                  # id -> thẻ da ở chỗ trống


# ---------- Khung giá (gộp vào lưới tàu / nhà) ----------

## Hướng của một món khi nằm trên giá.
static func pose(id: String) -> Transform3D:
	var s: Array = SLOTS[id]
	var b := Basis.IDENTITY
	match str(s[2]):
		"xuoi":
			b = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
		"nguoc":
			b = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
		"dung":
			b = Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))
		"ngang":
			b = Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	return Transform3D(b, Vector3(float(s[0]), float(s[1]), HANG))


## Dựng khung giá tại xf vào g. stand = giá đứng ngoài trời / giữa phòng: có lưng và chân chống.
static func frame(g: ShipBuilder.Geo, xf: Transform3D, stand := false) -> void:
	var bs := xf.basis
	var box := func(at: Vector3, size: Vector3, col: Color) -> void: g.box(xf * at, size, col, bs)
	var rod := func(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg := 8) -> void: g.cyl(xf * a, xf * b, r0, r1, col, seg, true)
	var iron := ShipBuilder.mat_of(ShipBuilder.C_IRON, ShipBuilder.M_IRON)
	var brass := ShipBuilder.mat_of(ShipBuilder.C_BRASS, ShipBuilder.M_BRASS)
	# Ván hậu ghép dọc, trên mặt căng dạ xanh rêu.
	var n := 7
	for k in n:
		var x := lerpf(-W * 0.5 + 0.10, W * 0.5 - 0.10, (k + 0.5) / n)
		box.call(Vector3(x, (BASE_H + H - 0.10) * 0.5, 0.010), Vector3((W - 0.2) / n - 0.004, H - BASE_H - 0.10, 0.020), OAK_D.lightened(0.03 * (k % 3)))
	box.call(Vector3(0, (BASE_H + 0.07 + H - 0.15) * 0.5, 0.024), Vector3(W - 0.23, H - 0.22 - BASE_H, 0.010), BAIZE)
	# Hai trụ bên, gờ nóc.
	for sx: float in [-1.0, 1.0]:
		box.call(Vector3((W * 0.5 - 0.055) * sx, (BASE_H + H - 0.06) * 0.5, 0.055), Vector3(0.09, H - BASE_H - 0.06, 0.11), OAK)
		box.call(Vector3((W * 0.5 - 0.055) * sx, BASE_H + 0.05, 0.062), Vector3(0.105, 0.09, 0.124), OAK.lightened(0.05))
		box.call(Vector3((W * 0.5 - 0.055) * sx, H - 0.14, 0.062), Vector3(0.105, 0.05, 0.124), OAK.lightened(0.05))
	box.call(Vector3(0, H - 0.075, 0.070), Vector3(W - 0.02, 0.07, 0.14), OAK)
	box.call(Vector3(0, H - 0.02, 0.080), Vector3(W + 0.03, 0.04, 0.17), OAK.lightened(0.07))
	# Tủ thấp ở chân: hai ngăn kéo đựng thuốc, đạn, đá lửa.
	box.call(Vector3(0, BASE_H * 0.5 + 0.02, D * 0.5 - 0.01), Vector3(W - 0.04, BASE_H - 0.05, D - 0.04), OAK_D)
	box.call(Vector3(0, 0.025, D * 0.5 - 0.005), Vector3(W, 0.05, D - 0.02), OAK)
	box.call(Vector3(0, BASE_H - 0.012, D * 0.5), Vector3(W + 0.02, 0.028, D), OAK.lightened(0.07))
	for sx2: float in [-1.0, 1.0]:
		box.call(Vector3(W * 0.243 * sx2, BASE_H * 0.5 + 0.018, D - 0.028), Vector3(W * 0.45, BASE_H - 0.115, 0.018), OAK)
		for kx: float in [-0.13, 0.13]:
			var kn := Vector3(W * 0.243 * sx2 + kx, BASE_H * 0.5 + 0.02, D - 0.02)
			rod.call(kn, kn + Vector3(0, 0, 0.016), 0.017, 0.014, brass)
	# Súng dài: đế báng khoét bọc da ở chân, ngàm gỗ ôm nòng phía trên.
	for id: String in NECK:
		var x2: float = SLOTS[id][0]
		var by := BASE_H + 0.002
		box.call(Vector3(x2 + 0.030, by + 0.010, HANG), Vector3(0.150, 0.020, 0.115), OAK_D)
		for e: float in [-1.0, 1.0]:
			box.call(Vector3(x2 + 0.030 + 0.080 * e, by + 0.026, HANG), Vector3(0.018, 0.052, 0.120), OAK)
		box.call(Vector3(x2 + 0.030, by + 0.026, HANG + 0.062), Vector3(0.178, 0.052, 0.012), OAK)
		var ny: float = NECK[id]
		var bx: float = x2 - float(Weapons.GUN_POINTS[id].bore)
		box.call(Vector3(bx, ny, FACE + 0.014), Vector3(0.125, 0.07, 0.028), OAK)
		for e2: float in [-1.0, 1.0]:
			box.call(Vector3(bx + 0.045 * e2, ny, FACE + 0.062), Vector3(0.022, 0.05, 0.095), OAK.lightened(0.05))
	# Gươm, dao: hai chốt sắt bọc da đỡ dưới chắn tay; rìu: đỡ dưới đầu rìu; súng ngắn: hai chốt nằm.
	for id2: String in SLOTS:
		if Weapons.GUNS.has(id2):
			continue
		var s: Array = SLOTS[id2]
		var py := _pin_y(id2)
		var pl := 0.125 + (TWIN if Weapons.pair(id2) else 0.0)
		for e3: float in [-1.0, 1.0]:
			var a := Vector3(float(s[0]) + 0.034 * e3, py, FACE)
			rod.call(a, a + Vector3(0, 0, pl), 0.0085, 0.0085, iron, 7)
			rod.call(a + Vector3(0, 0, pl), a + Vector3(0, 0, pl + 0.012), 0.013, 0.011, iron, 7)
		box.call(Vector3(float(s[0]), py, FACE + 0.004), Vector3(0.115, 0.036, 0.008), iron)
	for pid: String in ["sung_ngan", "sung_hai_nong"]:
		var ps: Array = SLOTS[pid]
		for px: float in [0.075, 0.185]:
			var pa := Vector3(float(ps[0]) + px, float(ps[1]) + 0.019, FACE)
			rod.call(pa, pa + Vector3(0, 0, 0.115), 0.0085, 0.0085, iron, 7)
			rod.call(pa + Vector3(0, 0, 0.115), pa + Vector3(0, 0, 0.127), 0.013, 0.011, iron, 7)
			box.call(pa + Vector3(0, 0, 0.004), Vector3(0.036, 0.036, 0.008), iron)
	if stand:
		box.call(Vector3(0, (H - 0.02) * 0.5, -0.012), Vector3(W - 0.08, H - 0.06, 0.024), OAK_D)
		box.call(Vector3(0, H + 0.02, 0.05), Vector3(W + 0.26, 0.035, 0.62), OAK_D)      # mái ván che mưa
		for sx3: float in [-1.0, 1.0]:
			rod.call(Vector3((W * 0.5 - 0.10) * sx3, H * 0.72, -0.02), Vector3((W * 0.5 - 0.10) * sx3, 0.0, -0.46), 0.035, 0.035, OAK, 6)


## Thẻ da có khoen đồng: treo ở chỗ của món đang mang.
static func _tag() -> MeshInstance3D:
	if _tag_mesh == null:
		var m := ArmsMesh.new()
		m.use(ArmsMesh.HIDE).box(Vector3(0.052, 0.082, 0.005), Vector3(0, -0.062, 0))
		m.use(ArmsMesh.BRASS).box(Vector3(0.026, 0.012, 0.008), Vector3(0, -0.024, 0))
		m.use(ArmsMesh.DARK_HIDE).box(Vector3(0.006, 0.030, 0.004), Vector3(0, -0.006, 0))
		_tag_mesh = m.commit()
	var out := MeshInstance3D.new()
	out.mesh = _tag_mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visibility_range_end = 25.0
	return out


# ---------- Chỗ đặt trên tàu ----------

## Đặt giá vào phòng thuyền trưởng (gọi lúc dựng khuôn tàu): giá áp vách mạn phải, giữa z ≈ zm trong tầng i.
## Trả false nếu vách quá ngắn.
static func place(cx: Dictionary, i: int, lo: float, zm: float, wall: float) -> void:
	var yaw := -PI * 0.5      # lưng tựa vách mạn phải, mặt quay vào giữa phòng
	var at := Vector3(wall, lo, zm)
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	frame(cx.hold_det, xf)
	ShipBuilder._foot(cx, "kho_vu_khi", i, at + Vector3(-D - 0.01, 0.0, -W * 0.5 - 0.01), at + Vector3(0.0, H, W * 0.5 + 0.01))
	cx.out["armory"] = {"pos": at, "yaw": yaw, "level": i, "stand": at + Vector3(-D - 0.55, 0.0, 0.0)}


## Vách mạn phải (đã trừ sườn tàu) hẹp nhất trên đoạn za..zb, cao ya..yb.
static func wall_x(p: Dictionary, za: float, zb: float, ya: float, yb: float, rib := 0.13) -> float:
	var x := 99.0
	for z: float in [za, (za + zb) * 0.5, zb]:
		for y: float in [ya, (ya + yb) * 0.5, yb]:
			x = minf(x, ShipBuilder._lining_x(p, ShipLayout.t_of(p, z), y))
	return x - rib


## Gắn kho vào khoang tàu s (tàu của người chơi thì world đặt mine = true).
static func attach(s: Ship) -> Armory:
	var info: Dictionary = s.built.get("armory", {})
	var hold: Node3D = s.built.get("hold")
	if info.is_empty() or hold == null:
		return null
	var a := Armory.new()
	a.name = "Armory"
	var r := absi(hash(str(s.spec.get("id", "")) + s.faction + str(s.get_instance_id())))
	a._decor = ["kiem_cong", ["riu", "dao", "kiem_dai"][r % 3], ["sung_truong", "sung_loe", "sung_ngan"][(r / 7) % 3]]
	a.transform = Transform3D(Basis(Vector3.UP, float(info.yaw)), info.pos)
	hold.add_child(a)
	return a


## Lựa chọn [khoảng cách, bán kính, tuỳ chọn F] khi thuyền trưởng ở chỗ at (toạ độ của tàu s) đứng trước giá. [] nếu xa.
static func option(s: Ship, at: Vector3, open: Callable) -> Array:
	var info: Dictionary = s.built.get("armory", {})
	if info.is_empty() or absf(at.y - (info.pos as Vector3).y) > 0.8:
		return []
	var st: Vector3 = info.stand
	var d := Vector2(at.x - st.x, at.z - st.z).length()
	return [d - 0.35, REACH - 0.35, {"type": "act", "call": open, "text": Loc.t("[F] Mở kho vũ khí")}]


## Giá đứng ở căn cứ: khung có mái ván và chân chống, dùng chung kho với tàu.
static func stand_node(at: Vector3, yaw: float) -> Armory:
	var a := Armory.new()
	a.name = "HomeArmory"
	a.mine = true
	a.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	if _stand_mesh == null:
		var g := ShipBuilder.Geo.new()
		frame(g, Transform3D.IDENTITY, true)
		_stand_mesh = g.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _stand_mesh
	mi.material_override = ShipBuilder._detail_mat(0.45)
	mi.visibility_range_end = 160.0
	a.add_child(mi)
	return a


## Như option() cho giá ở căn cứ; p = chỗ người đang đứng (toàn cục).
static func home_option(isl: Island, p: Vector3, open: Callable) -> Array:
	if isl == null or isl.home_rack == Vector3.ZERO or p.distance_to(isl.home_rack) > 1.3:
		return []
	return [-0.3, 1.0, {"type": "act", "call": open, "text": Loc.t("[F] Mở kho vũ khí")}]


# ---------- Món treo ----------

func ids() -> Array:
	return Game.arms_owned if mine else _decor


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	if not mine:      # tàu khác: tới gần mới treo đồ, treo xong thì thôi
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_to(global_position) > 45.0:
			return
		set_process(false)
	refresh()


## Xếp lại giá theo món đang sở hữu / đang mang (chỉ làm khi có gì đổi).
func refresh() -> void:
	var have := ids()
	var worn: Array = [Game.melee, Game.gun] if mine else []
	var sig := "%s|%s" % [have, worn]
	if sig == _sig:
		return
	_sig = sig
	for id: String in SLOTS:
		var hung: bool = have.has(id) and not worn.has(id)
		if hung and not _items.has(id):
			var n := Weapons.build_gun(id) if Weapons.GUNS.has(id) else Weapons.build_melee(id)
			n.transform = pose(id)
			n.visibility_range_end = 40.0
			if Weapons.pair(id):
				var n2 := Weapons.build_melee(id)
				n2.position = Vector3(TWIN, 0, 0)
				n2.visibility_range_end = 40.0
				n.add_child(n2)
			add_child(n)
			_items[id] = n
		elif not hung and _items.has(id):
			(_items[id] as Node).queue_free()
			_items.erase(id)
		var tagged: bool = worn.has(id)
		if tagged and not _tags.has(id):
			var t := _tag()
			var s: Array = SLOTS[id]
			var ty := float(NECK[id]) if NECK.has(id) else (float(s[1]) + 0.019 if s[2] == "ngang" else _pin_y(id))
			var tx := float(s[0]) + {"xuoi": 0.034, "nguoc": 0.034, "ngang": 0.075, "dung": -float(Weapons.GUN_POINTS.get(id, {}).get("bore", 0.0)) + 0.045}[s[2]] as float
			t.position = Vector3(tx, ty, FACE + 0.118)
			add_child(t)
			_tags[id] = t
		elif not tagged and _tags.has(id):
			(_tags[id] as Node).queue_free()
			_tags.erase(id)


## Món đang treo trên giá (cho kịch bản kiểm thử).
func hanging() -> Array:
	return SLOTS.keys().filter(func(id: String) -> bool: return _items.has(id))
