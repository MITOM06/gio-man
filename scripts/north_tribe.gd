class_name NorthTribe
extends Node3D
## AH16 (26/12): bộ tộc du mục Sao Bắc ở vùng tuyết phía bắc. Dân tộc hư cấu, cảm hứng chung từ dân du mục Bắc Cực và
## cận Bắc Cực của châu Âu, châu Mỹ; hình khắc và hoa văn tự nghĩ, không lấy của dân tộc nào.
## - Hai trại lều da ven bờ: Trại Sao Bắc (Đảo Băng Nguyên), Trại Khói Lam (Đảo Tuyết Sơn).
## - Chỗ đặt dò trước khi dựng đất (plan, gọi từ Island.setup): né bãi băng, trại cướp, đền, tàu kẹt băng.
## - Tới gần 620 m mới dựng, xa 820 m thì gỡ. Phần tính đỉnh chạy luồng phụ, luồng chính mỗi khung chỉ làm một miếng.
## - Người: scripts/north_crowd.gd. Đồ vật: scripts/north_kit.gd. Áo da lông: scripts/human_fur.gd. Thuyền: scripts/skin_boat.gd.

const LOAD_R := 620.0
const FREE_R := 820.0
const SEE_R := 85.0               # tới gần chừng này thì coi như đã phát hiện trại
const PAD := 1.55                 # bán kính san nền = r * PAD
const HEAL_RATE := 0.04           # ngồi sưởi: phần máu hồi mỗi giây
const TALK_R := 3.0
const SEAT_F := 0.30              # hoạt cảnh ngồi để hông sau gốc người 0,34 m: gốc đặt trước tâm ghế chừng này

## Bố cục (mét, cục bộ trại): +Z ra biển, đống lửa lớn ở gốc.
## tents: [loại, góc từ +Z (độ, dương về +X), khoảng cách, số chỗ nằm]. props: [loại, x, z, góc quay, tham số].
const CAMPS := {
	"sao_bac": {
		"name": "Trại Sao Bắc", "isl": "bang_nguyen", "r": 31.0, "prefer": Vector2(470, -60),
		"tents": [["non_to", 180.0, 14.5, 4], ["non", 128.0, 14.0, 4], ["vom", -128.0, 14.0, 2], ["non", 80.0, 15.5, 4],
			["vom_nho", -78.0, 15.0, 2], ["non_nho", 153.0, 24.0, 2], ["non_nho", -155.0, 24.0, 2]],
		"props": [["fire", 0.0, 0.0, 0.0], ["log", 45.0], ["log", 135.0], ["log", -45.0], ["log", -135.0],
			["rack", -8.5, 11.0, 0.3, 3.8], ["rack", -13.0, 16.0, 0.2, 3.8],
			["frame", -18.6, 9.4, 0.7, 0], ["frame", -20.6, 12.2, 0.9, 1],
			["boat_rack", 9.0, 13.2, 0.15, 3.0], ["boat_rack", 10.4, 17.4, 0.1, 3.0],
			["sled", 6.4, 8.6, 2.2, 1], ["sled", -6.2, -12.3, 0.4, 0], ["cache", 21.5, -7.5, -1.3],
			["wood", 3.3, -7.8, 0.25], ["bones", -20.5, -3.6, 1.2],
			["wind", 3.0, -28.6, 0.08, 7.0], ["wind", -19.5, -19.0, 0.8, 6.0], ["wind", 21.5, -18.0, -0.8, 6.0],
			["post_hai_au", 3.6, 22.0, 0.0], ["post_ca_voi", -3.6, 22.0, 0.0], ["post_gau", -3.9, -9.3, 0.0], ["post_hai_cau", 14.5, 21.5, 0.3],
			["stool", -5.6, 7.2, 0.0], ["drift", 26.0, 6.0, 2.2], ["drift", -27.0, 3.0, 2.6], ["drift", 15.0, -27.0, 2.4], ["drift", -12.5, -29.0, 2.8]],
		"boats": [["thuyen", 0.5, 0], ["xuong", 8.5, 1], ["xuong", -7.5, 2]], "beached": [["xuong", 13.0], ["thuyen", -14.5]],
		"holes": 2},
	"khoi_lam": {
		"name": "Trại Khói Lam", "isl": "tuyet_son", "r": 20.0, "prefer": Vector2(-210, -40),
		"tents": [["non", 180.0, 10.6, 4], ["vom_nho", 112.0, 11.0, 2], ["non_nho", -112.0, 11.5, 2]],
		"props": [["fire", 0.0, 0.0, 0.0], ["log", 45.0], ["log", 135.0], ["log", -45.0], ["log", -135.0],
			["rack", -6.8, 8.6, 0.25, 3.4], ["frame", 11.5, 6.8, -0.8, 1], ["sled", 5.4, -5.8, 0.7, 1],
			["wood", -5.2, -6.4, -0.3], ["post_hai_au", 3.2, 14.6, 0.0], ["boat_rack", 9.6, 12.6, 0.1, 3.0], ["stool", -4.4, 5.4, 0.0],
			["wind", -2.5, -17.6, -0.1, 5.0], ["drift", 15.5, -9.0, 2.2], ["drift", -16.5, 2.0, 2.0]],
		"boats": [["xuong", 0.0, 1]], "beached": [["xuong", -5.5]], "holes": 0},
}
const IDS := ["sao_bac", "khoi_lam"]
const SMOKE_NIGHT := Color(0.20, 0.23, 0.32)      # khói không tự sáng trong đêm

## Người trong trại: [tên, nghề, nữ, kiểu áo, việc hay làm, lời nói]. Tên có lời thì nói chuyện được.
const FOLK := {
	"sao_bac": [
		["Bà Nhiên", "chief", 1, 1, ["lua"], []],
		["Chị Mai", "trader", 1, 3, ["phoi", "di"], ["Người biển nam tới đấy à? Vàng ở đây chẳng nướng ăn được. Có da cá hay dầu cá thì ta đổi."]],
		["Ông Thạch", "carver", 0, 4, ["deo", "lua"], [
			"Khung thuyền bằng gỗ trôi, da căng lúc còn ướt. Khô lại thì kêu như mặt trống.",
			"Thuyền gỗ của các anh gặp băng là nứt. Thuyền da của chúng tôi chỉ móp vào rồi bật ra."]],
		["Anh Lĩnh", "fisher", 0, 2, ["cau", "bua"], [
			"Ngồi lỗ câu phải im. Cá nghe được tiếng chân qua lớp băng.",
			"Chỗ băng xanh thì đi được. Chỗ băng trắng đục mà ướt thì đừng."]],
		["", "work", 1, 5, ["cao", "phoi"], []],
		["", "work", 0, 0, ["bua", "cao", "lua"], []],
		["", "work", 1, 1, ["phoi", "lua", "di"], []],
		["", "work", 0, 2, ["cau", "lua", "di"], []],
		["", "work", 1, 0, ["di", "lua"], []],
		["", "kid", 0, 3, [], []], ["", "kid", 1, 2, [], []], ["", "kid", 0, 5, [], []]],
	"khoi_lam": [
		["Cô Sương", "guide", 1, 3, ["lua", "phoi"], []],
		["Bác Dền", "carver", 0, 1, ["deo", "lua"], [
			"Trại lớn ở Đảo Băng Nguyên, phía bờ đông. Bà Nhiên coi giữ lửa ở đó.",
			"Mùa này chúng tôi sang đây đốn củi. Hết củi thì lại nhổ lều đi."]],
		["", "work", 1, 4, ["cao", "phoi", "lua"], []],
		["", "work", 0, 5, ["bua", "di", "lua"], []],
		["", "kid", 1, 0, [], []], ["", "kid", 0, 2, [], []]],
}

## Gợi ý hướng tới các nơi bí ẩn của scripts/frost.gd (chưa tìm thấy thì mới kể).
const HINTS := {
	"tau_bach_nhan": "Đi về phía %s chừng %d mét có con tàu gỗ lớn bị băng giữ. Thợ săn nghe trong đó có tiếng gõ, nên chẳng ai lên.",
	"tau_gau_bien": "Phía %s, chừng %d mét, có con tàu của những người săn cá voi. Băng bẻ nó làm đôi. Trên đó còn thùng, còn dây.",
	"tau_kim_quy": "Phía %s, chừng %d mét, có cột buồm nhô lên khỏi băng. Dưới chân nó là cả một con tàu.",
	"den_suong": "Trên núi Đảo Tuyết Sơn có ngôi nhà đá, có từ trước ông bà ta. Chúng ta để yên cho nó ngủ.",
	"den_gio": "Hòn Thông Trắng có ngôi nhà đá biết hát khi gió lên. Ba người đá đứng canh trong đó.",
}
const DIRS := ["bắc", "đông bắc", "đông", "đông nam", "nam", "tây nam", "tây", "tây bắc"]

## Đổi hàng (không dùng vàng): [món đưa, số, món nhận, số]. Giá trị nhận luôn thấp hơn giá trị đưa.
const TRADES := [
	["dau", 1, "thit", 5],
	["da", 1, "thit", 4],
	["da", 2, "da_thu", 3],
	["dau", 1, "bang", 2],
	["ao", 0, "ao_thu", 1],
]
const COAT := {"da_thu": 8, "dau": 4}       # đổi áo da thú (cùng món "ao_thu" ở mục Trang bị, cùng số cấp tối đa)

## Chỗ đã chọn: id -> {pos (toàn cục, y nền), yaw, isl, shore (m từ tâm ra mép nước, theo +Z)}. Ghi lúc dựng đảo.
static var places := {}

var world: Node
var boats: Array = []            # SkinBoat đang có mặt (cả hai trại)
var live := {}                   # id -> {root, crowd, ...}
var stats := {}                  # id -> số đo lúc dựng (bài thử in ra)
var _tick := 0.0
var _t := 0.0
var _jobs := {}                  # id -> {task, data, step}
var _snow_mesh: Mesh = null      # hạt tuyết của trại
var _snow_old: Mesh = null
var _snow_id := ""
var _sit := {}                   # người chơi đang ngồi sưởi: {id, seat, off, hp}
var _heard := 0                  # lượt nghe trưởng tộc kể


# ================= Chọn chỗ =================

## Gọi từ Island.setup sau Frost.plan, trước khi dựng địa hình.
static func plan(isl: Island) -> void:
	var iid := str(isl.def.get("id", ""))
	for id: String in IDS:
		var s: Dictionary = CAMPS[id]
		if str(s["isl"]) != iid:
			continue
		var r := float(s["r"])
		var pref: Vector2 = s["prefer"]
		var best := 1e9
		var pick := {}
		for i in 180:
			var a := TAU * i / 180.0
			var dir := Vector2.from_angle(a)
			var sh := isl._find_shore(dir, true)
			var c := dir * (sh - r - 12.0)
			if isl._is_blocked(c, r + 14.0):
				continue
			var lo := 1e9
			var hi := -1e9
			var sum := 0.0
			for k in 17:
				var q := c + (Vector2.from_angle(TAU * k / 8.0) * (r if k < 8 else r * 0.55) if k < 16 else Vector2.ZERO)
				var h := isl.height_local(q.x, q.y)
				lo = minf(lo, h)
				hi = maxf(hi, h)
				sum += h
			if lo < 0.4 or hi > 14.0:
				continue
			# Bờ phải thoải và nước ngoài đó đủ sâu cho thuyền: dò dọc hướng ra biển và hai bên.
			var bad := false
			for sx: float in [-26.0, 0.0, 26.0]:
				var o := dir * (sh + 34.0) + dir.orthogonal() * sx
				if isl.height_local(o.x, o.y) > -2.5:
					bad = true
			if bad:
				continue
			var score := (hi - lo) * 1.0 + c.distance_to(pref) * 0.03
			if score < best:
				best = score
				pick = {"c": c, "dir": dir, "y": clampf(sum / 17.0, 3.0, 5.0)}
		if pick.is_empty():
			push_warning("NorthTribe: không tìm được chỗ cho %s" % id)  # no-tr
			places.erase(id)
			continue
		var c: Vector2 = pick["c"]
		var dir: Vector2 = pick["dir"]
		isl._flats.append([c, r * PAD, pick["y"]])
		isl.built_spots.append([c, r])
		isl._blocked.append([c, r + 3.0])
		# Mép nước thật sau khi san nền.
		var d := r
		while d < r + 60.0 and isl.height_local(c.x + dir.x * d, c.y + dir.y * d) > 0.05:
			d += 0.5
		isl._blocked.append([c + dir * (d - 5.0), 15.0])
		places[id] = {"pos": Vector3(isl.position.x + c.x, pick["y"], isl.position.z + c.y), "yaw": atan2(dir.x, dir.y), "isl": iid, "shore": d}


# ================= Tiến độ =================

static func clean_save(v: Variant) -> Dictionary:
	var out := {"seen": []}
	if v is Dictionary and (v as Dictionary).get("seen") is Array:
		for x: Variant in (v as Dictionary)["seen"]:
			if IDS.has(str(x)) and not (out["seen"] as Array).has(str(x)):
				(out["seen"] as Array).append(str(x))
	return out


static func seen(id: String) -> bool:
	var s: Variant = Game.north.get("seen", [])
	return s is Array and (s as Array).has(id)


func setup(w: Node) -> void:
	world = w
	name = "NorthTribe"


func night() -> bool:
	var h := float(world.get("daynight").get("hour"))
	return h >= 20.5 or h < 5.5


## Độ cao đáy biển / mặt đất tại p (toàn cục) quanh hai đảo có trại.
func sea_floor(p: Vector3) -> float:
	var best: Island = null
	var bd := 1e9
	for id: String in live:
		var isl: Island = live[id]["isl"]
		var d := Vector2(p.x - isl.position.x, p.z - isl.position.z).length_squared()
		if d < bd:
			bd = d
			best = isl
	if best == null:
		return -20.0
	return best.position.y + best.height_local(p.x - best.position.x, p.z - best.position.z)


# ================= Mỗi khung =================

func _process(delta: float) -> void:
	if world == null:
		return
	_t += delta
	var focus: Vector3 = world.call("focus_position")
	for id: String in _jobs.keys():
		_build_step(id)
	var dark := night()
	for b_v: Variant in boats:
		(b_v as SkinBoat).tick(delta, focus, dark)
	for id: String in live:
		_flicker(live[id], delta, focus, dark)
	_hold_seat(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var on_foot := not bool(world.call("player_aboard"))
	for id: String in IDS:
		if not places.has(id):
			continue
		var sp: Vector3 = places[id]["pos"]
		var d := Vector2(focus.x - sp.x, focus.z - sp.z).length()
		if d < LOAD_R and not live.has(id) and not _jobs.has(id) and _jobs.is_empty():
			_begin(id)
		elif d > FREE_R and live.has(id) and not _jobs.has(id):
			_free(id)
		if d < SEE_R + (0.0 if on_foot else 45.0) and not seen(id):
			(Game.north.get_or_add("seen", []) as Array).append(id)
			Game.say(tr("Phát hiện trại của người Sao Bắc: %s. Đã ghi lên hải đồ.") % tr(str(CAMPS[id]["name"])))
			Sfx.play("bell", null, -10.0)
			Game.save_game()
	_shelter(focus)


func _flicker(L: Dictionary, _delta: float, focus: Vector3, dark: bool) -> void:
	var root: Node3D = L["root"]
	var d := root.global_position.distance_to(focus)
	var want := 1.0 if dark else 0.0
	if absf(float(L["glow"]) - want) > 0.004:
		L["glow"] = move_toward(float(L["glow"]), want, 0.01)
		for t: MeshInstance3D in L["tents"]:
			t.set_instance_shader_parameter("glow", float(L["glow"]))
		for s: GPUParticles3D in get_tree().get_nodes_in_group("north_smoke"):
			(s.process_material as ParticleProcessMaterial).color = Color.WHITE.lerp(SMOKE_NIGHT, float(L["glow"]))
	if d > 160.0:
		return
	for f: Array in L["fires"]:
		var lt: OmniLight3D = f[0]
		if is_instance_valid(lt):
			var k: float = f[2]
			lt.light_energy = float(f[1]) * (0.86 + 0.14 * sin(_t * 11.0 + k) * sin(_t * 7.3 + k * 2.0)) * lerpf(0.55, 1.0, float(L["glow"]))


# ================= Dựng =================

func _isl_of(id: String) -> Island:
	for isl: Island in world.get("islands"):
		if str(isl.def["id"]) == str(places[id]["isl"]):
			return isl
	return null


func _begin(id: String) -> void:
	var isl := _isl_of(id)
	if isl == null:
		return
	# Dữ liệu thân người phải lấy ở luồng chính (cần bộ xương), rồi luồng phụ mới may áo.
	var body := {}
	for g: int in [0, 1]:
		var h := Human.create(HumanFur.outfit(0, g, "") if HumanFur.ready_all(g) else "villager", 0, g)
		body[g] = HumanBody.data("f" if g == 1 else "m", h.skeleton)
		h.free()
	var J := {"isl": isl, "out": {}, "step": 0, "ms": 0.0, "peak": 0.0, "t0": Time.get_ticks_msec()}
	_jobs[id] = J
	var at := Transform3D(Basis(Vector3.UP, float(places[id]["yaw"])), places[id]["pos"])
	var o := isl.position
	J["task"] = WorkerThreadPool.add_task(func() -> void: _compute(id, isl, o, at, body, J["out"]), false, "NorthTribe")


## Luồng phụ: chỉ tính mảng, không đụng cây cảnh.
func _compute(id: String, isl: Island, io: Vector3, at: Transform3D, body: Dictionary, out: Dictionary) -> void:
	var spec: Dictionary = CAMPS[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	out["parts"] = {}
	out["fur"] = {}
	out["boats"] = {}
	for g: int in body:
		for hood: String in HumanFur.KINDS:
			if not HumanFur.ready_for(body[g], hood):
				(out["fur"] as Dictionary)[("f_" if g == 1 else "m_") + hood] = HumanFur.arrays(body[g], hood)
	for bt: String in ["xuong", "thuyen"]:
		if not SkinBoat.has_mesh(bt):
			(out["boats"] as Dictionary)[bt] = SkinBoat.build(bt)
	var tents: Array = []
	var solids: Array = []        # [Vector2 cục bộ, bán kính]: dân đi vòng
	var boxes: Array = []         # [Shape3D, Transform3D cục bộ]
	var stations: Array = []
	var pb := NorthKit.B.new()
	pb.rng.seed = rng.randi()
	for i in (spec["tents"] as Array).size():
		var e: Array = spec["tents"][i]
		var kind := str(e[0])
		var a := deg_to_rad(float(e[1]))
		var p := Vector3(sin(a), 0, cos(a)) * float(e[2])
		var xf := Transform3D(Basis(Vector3.UP, atan2(-p.x, -p.z) + rng.randf_range(-0.12, 0.12)), p)
		if not NorthKit.has_tent(kind) and not (out["parts"] as Dictionary).has(kind):
			(out["parts"] as Dictionary)[kind] = NorthKit.tent_parts(kind)
		var ib := NorthKit.B.new()
		ib.rng.seed = rng.randi()
		ib.xf = xf          # cùng hệ với trại, gắn thẳng dưới gốc trại
		var f := NorthKit.furnish(ib, kind, rng, int(e[3]))
		var r := float(NorthKit.TENTS[kind]["r"])
		tents.append({"kind": kind, "xf": xf, "in": ib, "r": r})
		solids.append([Vector2(p.x, p.z), r + 0.46, i])
		_tent_walls(kind, xf, boxes)
		for q: Array in f["solids"]:
			var o: Vector2 = q[0]
			var cy := CylinderShape3D.new()
			cy.radius = float(q[1]) * 0.86
			cy.height = 0.34
			boxes.append([cy, xf * Transform3D(Basis(), Vector3(o.x, 0.17, o.y))])
		# Chỗ ngủ: vào cửa, vòng bếp, tới cạnh nệm.
		for bd: Transform3D in f["beds"]:
			var bo := bd.origin
			var ba := atan2(bo.x, bo.z)
			var inn := r - 1.54
			var way := [xf * Vector3(0, 0, r + 0.9), xf * Vector3(0, 0, r - 0.75)]
			if absf(ba) > 1.9:
				way.append(xf * (Vector3(sin(1.35 * signf(ba)), 0, cos(1.35)) * maxf(inn, 1.05)))
			way.append(xf * (Vector3(sin(ba), 0, cos(ba)) * maxf(inn, 1.0)))
			var bed := xf * bd
			stations.append({"kind": "ngu", "tent": i, "way": way, "pos": bed * Vector3(0, 0.11, 0.14), "yaw": bed.basis.get_euler().y, "user": null})
	for e: Array in spec["props"]:
		_prop(e, pb, rng, solids, boxes, stations)
	# Thuyền nằm bờ và chỗ của thuyền đi biển.
	var shore := float(places[id]["shore"])
	var hulls: Array = []
	for e: Array in spec["beached"]:
		var big := str(e[0]) == "thuyen"
		var z := shore - (9.5 if big else 6.0)
		hulls.append([str(e[0]), Vector3(float(e[1]), 0, z), PI + rng.randf_range(-0.25, 0.25)])
		_hull_solids(str(e[0]), Vector2(float(e[1]), z), solids)
	var slips: Array = []
	for e: Array in spec["boats"]:
		var z := shore - (3.4 if str(e[0]) == "thuyen" else 1.6)
		slips.append([str(e[0]), Vector3(float(e[1]), 0, z), int(e[2])])
		_hull_solids(str(e[0]), Vector2(float(e[1]), z), solids)
	# Lỗ câu trên mặt băng xanh ngoài trại.
	for k in int(spec["holes"]):
		for tries in 60:
			var a := rng.randf_range(1.0, 2.6) * (1.0 if k == 0 else -1.0)
			var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(39.0, 47.0)
			var gp := at * p
			var y := io.y + isl.height_local(gp.x - io.x, gp.z - io.z) - at.origin.y
			var y2 := io.y + isl.height_local(gp.x + 1.5 - io.x, gp.z - io.z) - at.origin.y
			if absf(y - y2) > 0.12 or y < -2.4 or isl._is_blocked(Vector2(gp.x - io.x, gp.z - io.z), -8.0) and tries < 40:
				continue
			_prop(["hole", p.x, p.z, a + PI, y], pb, rng, solids, boxes, stations)
			break
	out["props"] = pb
	out["tents"] = tents
	out["boxes"] = boxes
	out["stations"] = stations
	out["solids"] = solids
	out["hulls"] = hulls
	out["slips"] = slips
	out["net"] = _net(float(spec["r"]), shore, solids, stations)


static func _hull_solids(kind: String, c: Vector2, solids: Array) -> void:
	var big := kind == "thuyen"
	var hl := 4.6 if big else 2.7
	var z := -hl
	while z <= hl + 0.01:
		solids.append([c + Vector2(0, z), 1.02 if big and absf(z) < 3.2 else 0.5, -1])
		z += 0.9


## Vách lều có va chạm: mỗi khoảng giữa hai cọc một (lều nón) hoặc hai (lều vòm) tấm hộp nghiêng, chừa cửa.
static func _tent_walls(kind: String, xf: Transform3D, boxes: Array) -> void:
	var ribs := NorthKit.rib_angles(kind)
	var cone := bool(NorthKit.TENTS[kind]["cone"])
	var h := float(NorthKit.TENTS[kind]["h"])
	var ys := [0.0, h * 0.8] if cone else [0.0, 1.45, h * 0.93]
	for i in ribs.size() - 1:
		var a := (ribs[i] + ribs[i + 1]) * 0.5
		var half := (ribs[i + 1] - ribs[i]) * 0.5
		var d := Vector3(sin(a), 0, cos(a))
		for k in ys.size() - 1:
			var r0 := NorthKit.wall_r(kind, ys[k]) * cos(half)
			var r1 := NorthKit.wall_r(kind, ys[k + 1]) * cos(half)
			var p0 := d * r0 + Vector3(0, ys[k], 0)
			var p1 := d * r1 + Vector3(0, ys[k + 1], 0)
			var up := (p1 - p0).normalized()
			var side := Vector3(d.z, 0, -d.x)
			var bx := BoxShape3D.new()
			bx.size = Vector3(2.0 * sin(half) * lerpf(r0, r1, 0.25) / cos(half) + 0.04, p0.distance_to(p1), 0.36)
			# Dày 0,36 m, phần dày thêm nằm phía ngoài: vách nghiêng mà mỏng thì người húc mạnh bị đẩy lọt qua.
			var out_n := side.cross(up)
			boxes.append([bx, xf * Transform3D(Basis(side, up, out_n), (p0 + p1) * 0.5 + out_n * 0.11)])
	# Tấm da giữa cọc cửa và cọc khung đầu tiên: dưới xoè rộng trên hẹp lại, chia ba khúc theo chiều cao.
	for sg: float in [1.0, -1.0]:
		for k in 3:
			var ya := NorthKit.DOOR_H * k / 3.0
			var yb := NorthKit.DOOR_H * (k + 1) / 3.0
			var a1 := ribs[0]
			var a0 := asin(minf(0.95, (NorthKit.DOOR_HW + 0.05) / NorthKit.wall_r(kind, yb)))
			if a1 - a0 < 0.03:
				continue
			var am := (a0 + a1) * 0.5 * sg
			var hf := (a1 - a0) * 0.5
			var d2 := Vector3(sin(am), 0, cos(am))
			var q0 := d2 * NorthKit.wall_r(kind, ya) * cos(hf) + Vector3(0, ya, 0)
			var q1 := d2 * NorthKit.wall_r(kind, yb) * cos(hf) + Vector3(0, yb, 0)
			var up2 := (q1 - q0).normalized()
			var side2 := Vector3(d2.z, 0, -d2.x)
			var bj := BoxShape3D.new()
			bj.size = Vector3(2.0 * sin(hf) * NorthKit.wall_r(kind, yb), q0.distance_to(q1), 0.20)
			boxes.append([bj, xf * Transform3D(Basis(side2, up2, side2.cross(up2)), (q0 + q1) * 0.5 + side2.cross(up2) * 0.05)])


func _prop(e: Array, b: NorthKit.B, rng: RandomNumberGenerator, solids: Array, boxes: Array, stations: Array) -> void:
	var kind := str(e[0])
	if kind == "log":
		# Súc gỗ ngồi quanh lửa: hai chỗ mỗi súc.
		var a := deg_to_rad(float(e[1]))
		var xl := Transform3D(Basis(Vector3.UP, a + PI), Vector3(sin(a), 0, cos(a)) * 2.95)
		b.xf = xl
		NorthKit.log_seat(b, 1.9, rng)
		boxes.append([_box(Vector3(1.9, 0.42, 0.40)), xl * Transform3D(Basis(), Vector3(0, 0.21, 0))])
		for x: float in [-0.66, 0.0, 0.66]:
			_solid(solids, xl, x, 0.0, 0.36)
		for x: float in [-0.46, 0.46]:
			stations.append({"kind": "lua", "way": [xl * Vector3(x, 0, 0.66)], "pos": xl * Vector3(x, 0, SEAT_F), "yaw": a + PI, "user": null})
		return
	var xf := Transform3D(Basis(Vector3.UP, float(e[3]) if e.size() > 3 and kind != "drift" else 0.0), Vector3(float(e[1]), 0, float(e[2])))
	b.xf = xf
	match kind:
		"fire":
			NorthKit.big_fire(b, rng)
			var cy := CylinderShape3D.new()
			cy.radius = 1.05
			cy.height = 0.9
			boxes.append([cy, xf * Transform3D(Basis(), Vector3(0, 0.45, 0))])
			_solid(solids, xf, 0, 0, 1.25)
		"rack":
			var l := float(e[4])
			NorthKit.fish_rack(b, l, rng)
			boxes.append([_box(Vector3(l + 0.6, 2.3, 0.75)), xf * Transform3D(Basis(), Vector3(0.04, 1.15, 0))])
			var x := -l * 0.5
			while x <= l * 0.5 + 0.01:
				_solid(solids, xf, x, 0, 0.60)
				x += l * 0.25
			for q: Array in [[-l * 0.22, 1.0], [l * 0.24, -1.0]]:
				var z := 0.80 * float(q[1])
				stations.append({"kind": "phoi", "way": [xf * Vector3(float(q[0]), 0, z * 1.5)], "pos": xf * Vector3(float(q[0]), 0, z), "yaw": float(e[3]) + (PI if z > 0.0 else 0.0), "user": null})
		"frame":
			NorthKit.hide_frame(b, rng, NorthKit.C_FUR_B if int(e[4]) == 0 else NorthKit.C_FUR_C)
			boxes.append([_box(Vector3(2.2, 2.3, 0.30)), xf * Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 1.1, -0.25))])
			for x: float in [-0.7, 0.0, 0.7]:
				_solid(solids, xf, x, -0.30, 0.50)
			_solid(solids, xf, 0.1, -1.05, 0.30)
			stations.append({"kind": "cao", "way": [xf * Vector3(0.05, 0, 0.85)], "pos": xf * Vector3(0.05, 0, 0.36), "yaw": float(e[3]) + PI, "user": null})
		"cache":
			NorthKit.cache(b, rng)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					boxes.append([_box(Vector3(0.24, 2.7, 0.24)), xf * Transform3D(Basis(), Vector3(sx * 0.98, 1.35, sz * 0.82))])
			boxes.append([_box(Vector3(2.9, 1.5, 2.5)), xf * Transform3D(Basis(), Vector3(0, 3.45, 0.04))])
			boxes.append([_box(Vector3(0.36, 3.2, 0.24)), xf * Transform3D(Basis(Vector3.RIGHT, -0.26), Vector3(0, 1.45, 1.75))])
			_solid(solids, xf, 0, 0, 1.55)
			_solid(solids, xf, 0, 1.95, 0.55)
		"boat_rack":
			var l := float(e[4])
			NorthKit.boat_rack(b, l)
			for sg: float in [-1.0, 1.0]:
				boxes.append([_box(Vector3(0.22, 1.35, 1.05)), xf * Transform3D(Basis(), Vector3(sg * l * 0.5 + 0.03, 0.67, 0))])
			boxes.append([_box(Vector3(4.6, 0.42, 0.56)), xf * Transform3D(Basis(), Vector3(0, 1.0, 0))])
			for k in 7:
				_solid(solids, xf, -2.55 + k * 0.85, 0, 0.55)
		"sled":
			NorthKit.sled(b, rng, int(e[4]) == 1)
			boxes.append([_box(Vector3(0.82, 0.72, 2.9)), xf * Transform3D(Basis(), Vector3(0, 0.36, 0))])
			for z: float in [-1.1, -0.4, 0.4, 1.1]:
				_solid(solids, xf, 0, z, 0.50)
		"wood":
			NorthKit.wood_pile(b, rng)
			boxes.append([_box(Vector3(2.1, 1.0, 0.80)), xf * Transform3D(Basis(), Vector3(0, 0.5, 0))])
			var cs := CylinderShape3D.new()
			cs.radius = 0.24
			cs.height = 0.42
			boxes.append([cs, xf * Transform3D(Basis(), Vector3(1.55, 0.21, 0.35))])
			for x: float in [-0.7, 0.0, 0.7]:
				_solid(solids, xf, x, 0, 0.55)
			_solid(solids, xf, 1.55, 0.35, 0.32)
			_solid(solids, xf, 1.65, 1.05, 0.42)
			stations.append({"kind": "bua", "way": [xf * Vector3(2.75, 0, 0.35)], "pos": xf * Vector3(2.42, 0, 0.35), "yaw": float(e[3]) - PI * 0.5, "user": null})
		"bones":
			NorthKit.bone_pile(b, rng)
			boxes.append([_box(Vector3(2.0, 1.4, 0.34)), xf * Transform3D(Basis(), Vector3(0, 0.7, -0.45))])
			boxes.append([_box(Vector3(1.7, 0.26, 0.8)), xf * Transform3D(Basis(), Vector3(0, 0.13, 0.3))])
			for x: float in [-0.55, 0.55]:
				_solid(solids, xf, x, -0.35, 0.62)
				_solid(solids, xf, x, 0.55, 0.62)
		"wind":
			var l := float(e[4])
			NorthKit.windbreak(b, l, rng)
			boxes.append([_box(Vector3(l + 0.1, 1.9, 0.34)), xf * Transform3D(Basis(), Vector3(0, 0.9, -0.12))])
			var x := -l * 0.5
			while x <= l * 0.5 + 0.01:
				_solid(solids, xf, x, -0.35, 0.78)
				x += 0.9
		"stool":
			NorthKit.stool(b)
			var cs := CylinderShape3D.new()
			cs.radius = 0.20
			cs.height = 0.42
			boxes.append([cs, xf * Transform3D(Basis(), Vector3(0, 0.21, 0))])
			_solid(solids, xf, 0, 0, 0.30)
			# Người đẽo gỗ ngồi nhìn vào đống lửa; dăm gỗ vương quanh chân.
			var to := -xf.origin
			var yw := atan2(to.x, to.z)
			var d := Vector3(sin(yw), 0, cos(yw))
			for k in 14:
				b.xf = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), xf.origin + d * rng.randf_range(0.3, 0.8) + Vector3(rng.randf_range(-0.35, 0.35), 0.012, rng.randf_range(-0.35, 0.35)))
				b.ink(b.vary(NorthKit.C_CUT, 0.15), NorthKit.WOOD, 0.0)
				b.box(Vector3(rng.randf_range(0.02, 0.04), 0.008, rng.randf_range(0.04, 0.09)), Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)), Vector3.ZERO))
			stations.append({"kind": "deo", "way": [xf.origin + d * 0.62], "pos": xf.origin + d * SEAT_F, "yaw": yw, "user": null})
		"hole":
			b.xf = xf.translated(Vector3(0, float(e[4]), 0))
			xf = b.xf
			NorthKit.ice_hole(b, rng)
			b.xf = xf * Transform3D(Basis(), Vector3(0, 0, -1.32))
			NorthKit.stool(b)
			_solid(solids, xf, 0, 0, 0.62)
			_solid(solids, xf, 0.9, 0.2, 0.35)
			_solid(solids, xf, 0, -1.32, 0.30)
			var cs := CylinderShape3D.new()
			cs.radius = 0.20
			cs.height = 0.42
			boxes.append([cs, xf * Transform3D(Basis(), Vector3(0, 0.21, -1.32))])
			stations.append({"kind": "cau", "way": [xf * Vector3(-0.72, 0, -1.0)], "pos": xf * Vector3(0, 0, -1.32 + SEAT_F), "yaw": float(e[3]), "user": null, "far": true})
		"drift":
			var s := float(e[3])
			NorthKit.drift(b, Vector3(s, 0.42 + s * 0.12, s * 0.62), rng)
			_solid(solids, xf, 0, 0, s * 0.85)
		_:
			if kind.begins_with("post_"):
				NorthKit.post(b, kind.trim_prefix("post_"), rng)
				var cs := CylinderShape3D.new()
				cs.radius = 0.20
				cs.height = 2.6
				boxes.append([cs, xf * Transform3D(Basis(), Vector3(0, 1.3, 0))])
				_solid(solids, xf, 0, 0, 0.42)


static func _box(s: Vector3) -> BoxShape3D:
	var bx := BoxShape3D.new()
	bx.size = s
	return bx


static func _solid(solids: Array, xf: Transform3D, x: float, z: float, r: float) -> void:
	var p := xf * Vector3(x, 0, z)
	solids.append([Vector2(p.x, p.z), r, -1])


## Lưới đường đi trong trại (cục bộ): các điểm cách nhau 2,2 m tránh mọi vòng chắn, nối tám hướng.
static func _net(r: float, shore: float, solids: Array, stations: Array) -> AStar2D:
	var net := AStar2D.new()
	var step := 2.2
	var ids := {}
	var add := func(c: Vector2i) -> void:
		if ids.has(c):
			return
		var p := Vector2(c) * step
		if clear_at(solids, p, 0.34):
			var i := net.get_available_point_id()
			net.add_point(i, p)
			ids[c] = i
	var n := int(ceil((r - 1.5) / step))
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			if Vector2(x, z).length() * step < r - 1.5:
				add.call(Vector2i(x, z))
		if absf(x * step) < r * 0.72:
			for z in range(0, int((shore - 1.0) / step) + 1):
				add.call(Vector2i(x, z))
	# Lối ra lỗ câu ngoài trại.
	for st: Dictionary in stations:
		if st.get("far", false):
			var g: Vector3 = st["way"][0]
			var to := Vector2(g.x, g.z)
			var d := 0.0
			while d < to.length() + 1.0:
				var c := Vector2i((to.normalized() * d / step).round())
				for ox in [-1, 0, 1]:
					for oz in [-1, 0, 1]:
						add.call(c + Vector2i(ox, oz))
				d += step * 0.7
	for c: Vector2i in ids:
		for o: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			if ids.has(c + o) and clear_seg(solids, Vector2(c) * step, Vector2(c + o) * step, 0.30):
				net.connect_points(ids[c], ids[c + o])
	return net


static func clear_at(solids: Array, p: Vector2, pad: float) -> bool:
	for s: Array in solids:
		if p.distance_squared_to(s[0]) < (float(s[1]) + pad) * (float(s[1]) + pad):
			return false
	return true


static func clear_seg(solids: Array, a: Vector2, b: Vector2, pad: float) -> bool:
	for s: Array in solids:
		var c: Vector2 = s[0]
		var rr := float(s[1]) + pad
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c) < rr * rr:
			return false
	return true


## Luồng chính: mỗi khung một miếng.
func _build_step(id: String) -> void:
	var J: Dictionary = _jobs[id]
	if J.has("task"):
		if not WorkerThreadPool.is_task_completed(J["task"]):
			return
		WorkerThreadPool.wait_for_task_completion(J["task"])
		J.erase("task")
		J["cpu"] = Time.get_ticks_msec() - int(J["t0"])
	var t0 := Time.get_ticks_usec()
	var done := _piece(id, J)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	J["ms"] = float(J["ms"]) + ms
	if ms > float(J["peak"]):
		J["peak"] = ms
		J["at"] = J["step"]
	J["step"] = int(J["step"]) + 1
	if done:
		stats[id] = {"thread_ms": J["cpu"], "main_ms": snappedf(J["ms"], 0.1), "peak_ms": snappedf(J["peak"], 0.1), "peak_step": J.get("at", 0), "frames": J["step"]}
		_jobs.erase(id)


func _piece(id: String, J: Dictionary) -> bool:
	var o: Dictionary = J["out"]
	var isl: Island = J["isl"]
	if not J.has("root"):
		var root := Node3D.new()
		root.name = "Tribe_" + id
		root.transform = Transform3D(Basis(Vector3.UP, float(places[id]["yaw"])), places[id]["pos"])
		add_child(root)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		root.add_child(body)
		J["root"] = root
		J["body"] = body
		J["L"] = {"root": root, "isl": isl, "tents": [], "fires": [], "glow": 1.0 if night() else 0.0, "covers": [], "stations": o["stations"], "solids": o["solids"], "crowd": null, "boats": []}
		return false
	var root: Node3D = J["root"]
	var L: Dictionary = J["L"]
	for k: String in (o["fur"] as Dictionary):
		HumanFur.store(k, o["fur"][k])
		(o["fur"] as Dictionary).erase(k)
		return false
	for k: String in (o["boats"] as Dictionary):
		SkinBoat.store_mesh(k, o["boats"][k])
		(o["boats"] as Dictionary).erase(k)
		return false
	for k: String in (o["parts"] as Dictionary):
		NorthKit.tent(k, o["parts"][k])
		(o["parts"] as Dictionary).erase(k)
		return false
	var i := int(J.get("i", 0))
	var tents: Array = o["tents"]
	if i < tents.size():
		J["i"] = i + 1
		_tent_nodes(L, tents[i], i)
		return false
	if o.has("props"):
		var mi := MeshInstance3D.new()
		mi.name = "Props"
		mi.mesh = (o["props"] as NorthKit.B).build(ArrayMesh.new(), NorthKit.prop_mat())
		mi.visibility_range_end = 430.0
		root.add_child(mi)
		o.erase("props")
		return false
	if not (o["boxes"] as Array).is_empty():
		# Va chạm: vài chục khối mỗi khung; lần đầu ghi luôn vào danh sách vật cản của đảo cho thú và xác né.
		var note: bool = not (places[id] as Dictionary).has("noted")
		isl.tag("north")
		var inv := isl.global_transform.affine_inverse() * root.global_transform
		for k in 24:
			if (o["boxes"] as Array).is_empty():
				break
			var e: Array = (o["boxes"] as Array).pop_back()
			var cs := CollisionShape3D.new()
			cs.shape = e[0]
			cs.transform = e[1]
			(J["body"] as Node3D).add_child(cs)
			if note:
				isl._note_obstacle(e[0], inv * (e[1] as Transform3D))
		if (o["boxes"] as Array).is_empty():
			places[id]["noted"] = true
		return false
	if not J.has("fx"):
		J["fx"] = true
		_big_fire_fx(root, L)
		return false
	if not (o["hulls"] as Array).is_empty() or not J.has("racks"):
		J["racks"] = true
		_beached(id, root, isl, o)
		return false
	if L["crowd"] == null:
		var cr := NorthCrowd.new()
		cr.name = "NorthCrowd_" + id
		add_child(cr)
		L["crowd"] = cr
		cr.begin(world, self, isl, id, root.global_transform, L, o["net"])
		return false
	var cr: NorthCrowd = L["crowd"]
	if not (o["slips"] as Array).is_empty():
		_launch(id, L, (o["slips"] as Array).pop_front())
		return false
	if not cr.spawn_next():
		return false
	(world.get("crowds") as Array).append(cr)
	live[id] = L
	cr.ready_done = true
	return true


func _tent_nodes(L: Dictionary, e: Dictionary, i: int) -> void:
	var root: Node3D = L["root"]
	var kind := str(e["kind"])
	var t := NorthKit.tent(kind)
	var mi := MeshInstance3D.new()
	mi.name = "Tent%d" % i
	mi.mesh = t["mesh"]
	mi.transform = e["xf"]
	mi.set_instance_shader_parameter("seed", float(i) * 3.7 + 1.0)
	mi.set_instance_shader_parameter("glow", float(L["glow"]))
	mi.visibility_range_end = 900.0
	root.add_child(mi)
	(L["tents"] as Array).append(mi)
	var im := MeshInstance3D.new()
	im.name = "Inside%d" % i
	im.mesh = (e["in"] as NorthKit.B).build(ArrayMesh.new(), NorthKit.prop_mat())
	im.visibility_range_end = 60.0
	im.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(im)
	e.erase("in")
	var c: Vector3 = (e["xf"] as Transform3D).origin
	_flame(root, c + Vector3(0, 0.16, 0), 0.62, 55.0)
	_smoke(root, c + Vector3(0, float(t["hole"]) + 0.15, 0), 0.8, 420.0)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.60, 0.28)
	lt.omni_range = float(e["r"]) + 1.6
	lt.omni_attenuation = 1.2
	lt.light_energy = 1.5
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 45.0
	lt.distance_fade_length = 15.0
	lt.position = c + Vector3(0, 0.75, 0)
	root.add_child(lt)
	(L["fires"] as Array).append([lt, 1.5, float(i) * 1.9])
	var g := root.global_transform * c
	(L["covers"] as Array).append(Vector4(g.x, g.y, g.z, float(e["r"]) if bool(NorthKit.TENTS[kind]["cone"]) else -float(e["r"])))


## Lửa: hạt cộng sáng (cùng loại hạt với lửa trại cướp trong island.gd).
func _flame(root: Node3D, at: Vector3, s: float, far: float) -> void:
	var fire := GPUParticles3D.new()
	fire.amount = int(34 * s) + 8
	fire.lifetime = 0.75
	fire.randomness = 0.4
	fire.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4, 3))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.34 * s
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.45 * s
	pm.initial_velocity_max = 1.25 * s
	pm.gravity = Vector3(0, 2.0 * s, 0)
	pm.scale_min = 0.7 * s
	pm.scale_max = 1.2 * s
	pm.scale_curve = Island._curve(1.0, 0.15)
	pm.color_ramp = Island._ramp([[0.0, Color(1.0, 0.85, 0.45, 0.0)], [0.12, Color(1.0, 0.75, 0.30, 0.9)], [0.5, Color(1.0, 0.42, 0.10, 0.75)], [1.0, Color(0.6, 0.12, 0.04, 0.0)]])
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.5
	pm.turbulence_noise_scale = 2.5
	fire.process_material = pm
	fire.draw_pass_1 = Island._particle_quad("pq_fire", 0.75, true)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.visibility_range_end = far
	fire.position = at
	root.add_child(fire)


func _smoke(root: Node3D, at: Vector3, s: float, far: float) -> void:
	var smoke := GPUParticles3D.new()
	smoke.amount = 30
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(12, 13, 10))
	var km := ParticleProcessMaterial.new()
	km.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	km.emission_sphere_radius = 0.16 * s
	km.direction = Vector3.UP
	km.spread = 9.0
	km.initial_velocity_min = 0.6
	km.initial_velocity_max = 1.0
	km.gravity = Vector3(0.22, 0.24, 0.08)
	km.scale_min = 0.8 * s
	km.scale_max = 1.3 * s
	km.color = Color.WHITE.lerp(SMOKE_NIGHT, 1.0 if night() else 0.0)
	km.scale_curve = Island._curve(0.45, 2.6)
	km.color_ramp = Island._ramp([[0.0, Color(0.50, 0.50, 0.52, 0.0)], [0.14, Color(0.52, 0.53, 0.56, 0.20)], [0.6, Color(0.62, 0.64, 0.68, 0.10)], [1.0, Color(0.72, 0.74, 0.78, 0.0)]])
	smoke.process_material = km
	smoke.draw_pass_1 = Island._particle_quad("pq_smoke_n", 0.9, false)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_range_end = far
	smoke.position = at
	smoke.add_to_group("north_smoke")
	root.add_child(smoke)


func _big_fire_fx(root: Node3D, L: Dictionary) -> void:
	_flame(root, Vector3(0, 0.30, 0), 1.25, 260.0)
	_smoke(root, Vector3(0, 2.1, 0), 1.15, 520.0)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.58, 0.25)
	lt.omni_range = 15.0
	lt.omni_attenuation = 1.3
	lt.light_energy = 3.2
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 150.0
	lt.distance_fade_length = 40.0
	lt.position = Vector3(0, 1.5, 0)
	root.add_child(lt)
	(L["fires"] as Array).append([lt, 3.2, 0.7])


## Xuồng gác trên giá và thuyền kéo lên bờ (không chạy).
func _beached(id: String, root: Node3D, isl: Island, o: Dictionary) -> void:
	for e: Array in CAMPS[id]["props"]:
		if str(e[0]) == "boat_rack" and not o.has("racked"):
			var mi := _hull_node(root, "xuong", float(e[1]))
			mi.transform = Transform3D(Basis(Vector3.UP, float(e[3]) + PI * 0.5), Vector3(float(e[1]), 0.97, float(e[2])))
	o["racked"] = true
	if (o["hulls"] as Array).is_empty():
		return
	var h: Array = (o["hulls"] as Array).pop_back()
	var kind := str(h[0])
	var p: Vector3 = h[1]
	var yaw := float(h[2])
	var hl := float(SkinBoat.SPEC[kind]["hl"]) * 0.7
	var gy := func(q: Vector3) -> float:
		var g := root.global_transform * q
		return isl.position.y + isl.height_local(g.x - isl.position.x, g.z - isl.position.z) - root.global_position.y
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	var a: float = gy.call(p + fw * hl)
	var c: float = gy.call(p - fw * hl)
	var mi := _hull_node(root, kind, p.x)
	var big := kind == "thuyen"
	mi.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(a - c, hl * 2.0)) * Basis(Vector3.BACK, 0.10), Vector3(p.x, maxf((a + c) * 0.5, gy.call(p)) + (0.08 if big else 0.05), p.z))      # sống thuyền ép lún vào tuyết
	var cs := CollisionShape3D.new()
	cs.shape = _box(Vector3(1.75 if big else 0.55, 0.9 if big else 0.4, 7.4 if big else 4.6))
	cs.transform = mi.transform * Transform3D(Basis(), Vector3(0, 0.25 if big else 0.05, 0))
	(root.get_child(0) as Node3D).add_child(cs)


func _hull_node(root: Node3D, kind: String, sd: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = SkinBoat.mesh(kind)
	mi.set_instance_shader_parameter("seed", absf(sd) * 1.7)
	mi.visibility_range_end = 380.0
	root.add_child(mi)
	return mi


## Thả một chiếc thuyền đi biển vào bến, chọn đường ra bãi săn.
func _launch(_id: String, L: Dictionary, e: Array) -> void:
	var root: Node3D = L["root"]
	var isl: Island = L["isl"]
	var kind := str(e[0])
	var home := root.global_transform * (e[1] as Vector3)
	var out := root.global_basis.z
	var side := root.global_basis.x
	var depth := func(p: Vector3) -> float:
		return isl.height_local(p.x - isl.position.x, p.z - isl.position.z)
	var lane: Array = [home + out * (17.0 if kind == "thuyen" else 11.0)]
	# Quạt ra ba hướng, mỗi thuyền một bãi; chỗ nào cạn thì bẻ dần về hướng thẳng ra khơi.
	var fan := [0.0, 0.62, -0.62][int(e[2]) % 3] as float
	var from: Vector3 = lane[0]
	for d: float in [34.0, 70.0, 108.0]:
		var q := from
		for k in 7:
			var a := fan * (1.0 - k * 0.16)
			q = from + (out * cos(a) + side * sin(a)) * d
			var ok := true
			for m in 9:
				var c := Vector3(sin(TAU * m / 8.0), 0, cos(TAU * m / 8.0)) * (9.0 if m < 8 else 0.0)
				if float(depth.call(q + c)) > -2.0:
					ok = false
			if ok:
				break
		q.y = 0.0
		lane.append(q)
	var b := SkinBoat.new()
	b.name = "SkinBoat%d" % boats.size()
	add_child(b)
	home.y = 0.0
	b.setup(world, self, L["crowd"], kind, home, root.global_rotation.y + PI, lane)
	b._wait = 6.0 + 9.0 * boats.size()
	boats.append(b)
	(L["boats"] as Array).append(b)


func _free(id: String) -> void:
	var L: Dictionary = live[id]
	live.erase(id)
	for b: SkinBoat in L["boats"]:
		boats.erase(b)
		b.queue_free()
	var cr: NorthCrowd = L["crowd"]
	(world.get("crowds") as Array).erase(cr)
	cr._clear_corpses()
	cr.queue_free()
	(L["root"] as Node).queue_free()


func _exit_tree() -> void:
	for id: String in _jobs:
		if (_jobs[id] as Dictionary).has("task"):
			WorkerThreadPool.wait_for_task_completion(_jobs[id]["task"])


# ================= Tuyết không rơi trong lều =================

const SNOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 flake : source_color = vec3(0.97, 0.98, 1.0);
uniform int count = 0;
uniform vec4 tent[10];
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	for (int i = 0; i < count; i++) {
		float r = abs(tent[i].w);
		float y = p.y - tent[i].y;
		float w = tent[i].w > 0.0 ? r * (1.0 - y / (r * 1.48)) : r * (1.0 - y / 9.0) * step(y, 2.9);
		if (y > -1.0 && length(p.xz - tent[i].xz) < w + 0.12) {
			VERTEX = vec3(0.0);
			break;
		}
	}
}
void fragment() {
	ALBEDO = flake;
}
"""

## Khi người chơi ở trong trại: hạt tuyết dùng shader biết chỗ các lều. Ra khỏi trại thì trả hạt tuyết cũ.
func _shelter(focus: Vector3) -> void:
	var snow := world.get_node_or_null("Snow") as CPUParticles3D
	if snow == null:
		return
	var here := ""
	for id: String in live:
		if (places[id]["pos"] as Vector3).distance_to(focus) < float(CAMPS[id]["r"]) + 45.0:
			here = id
	if here == "":
		if _snow_id != "" and snow.mesh == _snow_mesh and _snow_old != null:
			snow.mesh = _snow_old
		_snow_id = ""
		return
	if _snow_mesh == null:
		var sh := Shader.new()
		sh.code = SNOW_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		var q := QuadMesh.new()
		q.size = Vector2(0.028, 0.028)
		q.material = m
		_snow_mesh = q
	if snow.mesh != _snow_mesh:
		_snow_old = snow.mesh
		snow.mesh = _snow_mesh
	if _snow_id != here:
		_snow_id = here
		var cv := PackedVector4Array()
		for v: Vector4 in live[here]["covers"]:
			cv.append(v)
		var m := (_snow_mesh as QuadMesh).material as ShaderMaterial
		m.set_shader_parameter("count", cv.size())
		cv.resize(10)
		m.set_shader_parameter("tent", cv)


# ================= Tương tác =================

func foot_option(p: Vector3) -> Dictionary:
	if not _sit.is_empty():
		return {"type": "north", "act": "stand", "dist": -1.0, "radius": 9.0, "text": tr("[F] Đứng dậy")}
	var best := {}
	var bd := 1e9
	for id: String in live:
		var L: Dictionary = live[id]
		var root: Node3D = L["root"]
		if root.global_position.distance_to(p) > 90.0:
			continue
		for c_v: Variant in (L["crowd"] as NorthCrowd).people:
			var c := c_v as NorthCrowd.Folk
			if c.title == "" or not c.can_talk():
				continue
			var d := p.distance_to(c.global_position + Vector3(0, -c.ground_off, 0))
			if d < TALK_R and d < bd:
				bd = d
				best = {"type": "north", "act": "talk", "who": c, "id": id, "dist": d - 0.3, "radius": TALK_R, "text": tr("[F] Nói chuyện với %s") % tr(c.title)}
		for st: Dictionary in L["stations"]:
			if str(st["kind"]) != "lua" or st["user"] != null:
				continue
			var at := root.global_transform * (st["pos"] as Vector3)
			var d := p.distance_to(at)
			if d < 1.5 and d < bd:
				bd = d
				best = {"type": "north", "act": "sit", "st": st, "id": id, "dist": d, "radius": 1.5, "text": tr("[F] Ngồi sưởi lửa")}
	return best


func interact(o: Dictionary) -> void:
	match str(o["act"]):
		"stand":
			_stand()
		"sit":
			_sit_down(str(o["id"]), o["st"])
		"talk":
			talk(o["who"], str(o["id"]))


func talk(c: NorthCrowd.Folk, id: String) -> void:
	c.greet(world.get("character"))
	var hud: HUD = world.get("hud")
	match c.job:
		"chief", "guide":
			hud.show_dialogue(c.title, tale(id, c.job == "chief"))
		"trader":
			hud.show_dialogue(c.title, c.lines, open_trade)
		_:
			hud.show_dialogue(c.title, c.lines)


## Trưởng tộc: chào, kể vùng băng, rồi chỉ một nơi bí ẩn chưa tìm thấy (mỗi lần hỏi một nơi).
func tale(id: String, chief: bool) -> Array:
	var out: Array = []
	if chief and _heard == 0:
		out.append(tr("Ta là Nhiên, người giữ lửa của trại Sao Bắc. Ai đi qua băng cũng được ngồi bên lửa này."))
		out.append(tr("Chúng ta đi theo cá và theo sao. Băng tan thì lên bờ, băng dày thì ra khơi. Trại này rồi cũng nhổ đi, chỉ hòn đá chèn lều ở lại."))
	elif chief:
		out.append(tr("Lại là người biển nam. Ngồi xuống, lửa còn đủ cho nhiều người."))
	else:
		out.append(tr("Trại nhỏ này là của người Sao Bắc. Khói ở đây màu lam vì củi thông còn ướt."))
	var left: Array = []
	for h: String in (HINTS.keys() if chief else ["den_suong", "den_gio"]):
		if not Frost.fhas(h, "seen") and Frost.places.has(h):
			left.append(h)
	if left.is_empty():
		out.append(tr("Những chỗ băng giữ lại, ngươi đã thấy cả rồi. Giờ thì ngươi biết băng nhiều hơn khối người trong trại ta."))
	else:
		var pick: String = left[_heard % left.size()]
		var line := tr(str(HINTS[pick]))
		if line.contains("%s"):
			var to: Vector3 = (Frost.places[pick]["pos"] as Vector3) - (places[id]["pos"] as Vector3)
			line = line % [tr(DIRS[posmod(roundi(atan2(to.x, -to.z) / (TAU / 8.0)), 8)]), int(snappedf(Vector2(to.x, to.z).length(), 50.0))]
		out.append(line)
	_heard += 1
	return out


# ---------- Ngồi sưởi ----------

func _sit_down(id: String, st: Dictionary) -> void:
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.alive or st["user"] != null:
		return
	var root: Node3D = live[id]["root"]
	st["user"] = ch
	var seat := root.global_transform * (st["pos"] as Vector3)
	var front := root.global_transform * (st["way"][0] as Vector3)
	var yaw := root.global_rotation.y + float(st["yaw"])
	_sit = {"id": id, "st": st, "body": Vector3(front.x, ch.global_position.y, front.z), "seat": seat + Vector3(0, -0.03, 0), "yaw": yaw, "k": 0.0, "hp": ch.hp, "from": ch.global_position}
	ch.human.set_weapon("none")


func _stand() -> void:
	if _sit.is_empty():
		return
	(_sit["st"] as Dictionary)["user"] = null
	_sit = {}
	var ch: PlayerCharacter = world.get("character")
	if ch != null:
		ch.human.position = Vector3.ZERO
		ch.human.play(Human.A_IDLE, 0.3)


## Giữ người chơi trên súc gỗ, hồi máu dần. Bấm đi, bị đánh, chết thì đứng dậy.
func _hold_seat(delta: float) -> void:
	if _sit.is_empty():
		return
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.active or not ch.alive or ch.ship != null or ch.level != "land" or not live.has(str(_sit["id"])) \
			or ch.hp < float(_sit["hp"]) - 0.5 or bool(ch.get("aiming")) \
			or absf(Input.get_axis("move_left", "move_right")) + absf(Input.get_axis("move_back", "move_fwd")) > 0.4:
		_stand()
		return
	var k := minf(1.0, float(_sit["k"]) + delta / 0.9)
	_sit["k"] = k
	ch.set("_act_t", 0.25)
	ch.yaw = lerp_angle(ch.yaw, float(_sit["yaw"]), 1.0 - exp(-9.0 * delta))
	var body: Vector3 = _sit["body"]
	ch.global_position = Vector3(lerpf((_sit["from"] as Vector3).x, body.x, minf(1.0, k * 2.5)), ch.global_position.y, lerpf((_sit["from"] as Vector3).z, body.z, minf(1.0, k * 2.5)))
	var s := smoothstep(0.35, 1.0, k)
	ch.human.rotation = Vector3(0, ch.yaw, 0)
	ch.human.position = ((_sit["seat"] as Vector3) - ch.global_position) * s
	if k > 0.35:
		ch.human.play(Human.A_SIT, 0.45)
	else:
		ch.human.play(Human.A_IDLE, 0.2)
	if k >= 1.0:
		ch.hp = minf(ch.max_hp, ch.hp + ch.max_hp * HEAL_RATE * delta)
	_sit["hp"] = ch.hp


# ---------- Đổi hàng ----------

func open_trade() -> void:
	var rows: Array = []
	for t: Array in TRADES:
		var row := {"title": "", "desc": "", "ok": false}
		if str(t[2]) == "ao_thu":
			var lv := Economy.level("gear", "ao_thu")
			var top := int(Economy.GEAR["ao_thu"]["max"])
			row["title"] = tr("Áo da thú may sẵn (cấp %d/%d)") % [lv, top]
			row["desc"] = tr("Đưa %d %s và %d %s, nhận một lớp áo: +15 máu.") % [COAT["da_thu"], Economy.res_name("da_thu"), COAT["dau"], Economy.res_name("dau")]
			row["ok"] = lv < top and _has("da_thu", COAT["da_thu"]) and _has("dau", COAT["dau"])
		elif str(t[2]) == "bang":
			var full := Gadgets.count("bang") >= int(Gadgets.HEALS["bang"]["max"])
			row["title"] = tr("%d cuộn băng thuốc lá thông") % int(t[3])
			row["desc"] = tr("Đưa %d %s.") % [t[1], Economy.res_name(t[0])] + ((" " + tr("Túi băng của bạn đang đầy.")) if full else "")
			row["ok"] = _has(t[0], t[1]) and not full
		else:
			row["title"] = "%d %s" % [t[3], Economy.res_name(t[2])]
			row["desc"] = tr("Đưa %d %s (đang có %d).") % [t[1], Economy.res_name(t[0]), int(Game.res.get(t[0], 0))]
			row["ok"] = _has(t[0], t[1])
		var tt := t
		row["act"] = func() -> void:
			if trade(tt):
				open_trade()
		rows.append(row)
	(world.get("hud") as HUD).open_offers("Đổi hàng với người Sao Bắc", rows, tr("Đổi"))


static func _give(id: String, n: int) -> void:
	Game.res[id] = maxi(0, int(Game.res.get(id, 0)) - n)


static func _has(id: String, n: int) -> bool:
	return int(Game.res.get(id, 0)) >= n


## Đổi một lượt. Trả false nếu không đủ hàng hoặc không chứa được.
func trade(t: Array) -> bool:
	var got := ""
	match str(t[2]):
		"ao_thu":
			var lv := Economy.level("gear", "ao_thu")
			if lv >= int(Economy.GEAR["ao_thu"]["max"]) or not _has("da_thu", COAT["da_thu"]) or not _has("dau", COAT["dau"]):
				return false
			for r: String in COAT:
				_give(r, int(COAT[r]))
			Game.gear["ao_thu"] = lv + 1
			world.call("apply_gear")
			got = tr("Áo da thú")
		"bang":
			if not _has(t[0], t[1]) or Gadgets.count("bang") >= int(Gadgets.HEALS["bang"]["max"]):
				return false
			_give(t[0], int(t[1]))
			Game.kit["bang"] = mini(int(Gadgets.HEALS["bang"]["max"]), Gadgets.count("bang") + int(t[3]))
			got = "%d %s" % [t[3], tr(str(Gadgets.HEALS["bang"]["name"]))]
		_:
			if not _has(t[0], t[1]):
				return false
			if Economy.capacity() - Economy.cargo() + int(t[1]) < int(t[3]):
				Game.say(tr("Hầm tàu không còn chỗ chứa."))
				return false
			_give(t[0], int(t[1]))
			Economy.add_res(t[2], int(t[3]))
			got = "%d %s" % [t[3], Economy.res_name(t[2])]
	Sfx.play("coin", null, -6.0)
	Game.say(tr("Đổi được: %s.") % got)
	Game.save_game()
	return true


# ================= Hải đồ =================

func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, big: bool, font: Font) -> void:
	for id: String in IDS:
		if not seen(id) or not places.has(id):
			continue
		var sp: Vector3 = places[id]["pos"]
		var v := (Vector2(sp.x, sp.z) - origin) / scale_m
		if absf(v.x) > rad - 5.0 or absf(v.y) > rad - 5.0:
			continue
		var at := c + v
		var col := Color(0.96, 0.80, 0.58)
		ci.draw_circle(at, 8.5, Color(0.12, 0.08, 0.05))
		# Lều nón: hai mái, cọc bắt chéo thò ở đỉnh, cửa.
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, 5), at + Vector2(0, -5), at + Vector2(6, 5)]), col)
		ci.draw_line(at + Vector2(-2, -8), at + Vector2(1.2, -3), col, 1.5)
		ci.draw_line(at + Vector2(2, -8), at + Vector2(-1.2, -3), col, 1.5)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-1.7, 5), at + Vector2(0, 0), at + Vector2(1.7, 5)]), Color(0.12, 0.08, 0.05))
		if big:
			var nm := tr(str(CAMPS[id]["name"]))
			# Né tên đảo: trại đảo lớn ghi bên phải, trại nhỏ ghi bên trái dấu lều.
			var p := at + (Vector2(12, -5) if id == "sao_bac" else Vector2(-12.0 - font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 5))
			ci.draw_string_outline(font, p, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
			ci.draw_string(font, p, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
