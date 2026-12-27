class_name Bottles
extends Node
## Chai thư trôi dạt (ROADMAP I4): 16 lá thư kể chuyện gốc của vùng biển, chia 4 bộ chuyện, mỗi bộ 4 lá.
## Nửa trôi giữa biển (chạy tàu qua là vớt, như thùng hàng trôi), nửa dạt lên bãi cát (lên bờ, F để nhặt).
## Tiến độ nằm trong Game:
##   Game.bottles      = id các lá thư đã nhặt
##   Game.bottle_arcs  = bộ đã nhận thưởng (id trong ARCS, "all" = đủ 16)
##   Game.bottle_hints = id các chai đã nghe tin đồn ở quán (khoanh vùng trên hải đồ)

const GOLD_EACH := 150          # vàng mỗi chai
const MAP_FALLBACK := 800       # đang có bản đồ kho báu dở dang thì mảnh bản đồ đổi thành chừng này vàng
const RUMOR_PRICE := 250        # hỏi chủ quán một tin đồn
const HINT_R := 150.0           # bán kính vòng khoanh tin đồn trên hải đồ (m)
const SEA_PICK := 10.0          # vớt được khi chai cách mạn tàu chừng này
const FOOT_R := 2.6             # đứng gần chừng này thì hiện [F] Nhặt chai thư
const SCALE := 2.2              # chai to hơn thật cho dễ thấy

const ARC_ORDER := ["co", "tau", "cheo", "hai_do"]
const ARCS := {
	"co": {"name": "Hai lá cờ", "gold": 1500, "map": 1},
	"tau": {"name": "Ba bóng tàu", "gold": 1500, "mate": "hai_nguyet", "shards": 2},
	"cheo": {"name": "Băng Ba Mái Chèo", "gold": 2500},
	"hai_do": {"name": "Người vẽ hải đồ", "gold": 1500, "map": 1},
}
## I2: mảnh Hải Nguyệt 4 + 6 -> 2 + 3 (đủ 10 mảnh là chiêu mộ được thuyền phó huyền thoại mà lẽ ra phải hạ Sương Ma).
const ALL_REWARD := {"name": "Đủ mười sáu lá thư", "gold": 5000, "mate": "hai_nguyet", "shards": 3}

## sea: toạ độ (x, z) giữa biển; isl + ang: dạt lên bãi của đảo đó, quanh hướng ang (độ, 0 = +X, 90 = +Z).
const LETTERS := [
	# --- Hai lá cờ: lính chèo Đông Lam và pháo thủ Xích Thạch ---
	{"id": "co1", "arc": "co", "sea": Vector2(-400, -900), "title": "Gửi em gái ở Bến San Hô", "sign": "Lâm Vĩnh, lính chèo tàu tuần Đông Lam",
		"text": "Ngân ơi, anh được xuống tàu tuần rồi. Người ta bảo Xích Thạch chặn đường muối của mình nên phải đánh, mà anh chưa thấy hạt muối nào bị chặn, chỉ thấy khói pháo mỗi chiều. Em cất thư này giùm anh, nếu cái chai trôi được tới nhà."},
	{"id": "co2", "arc": "co", "isl": "san_ho", "ang": -40.0, "title": "Thư của một pháo thủ", "sign": "Thạch Khôi, pháo thủ Xích Thạch",
		"text": "Hôm qua khẩu pháo của tôi làm chìm một tàu cờ lam. Tôi vớt được một cậu lính chèo còn thở, tên Vĩnh, khóc vì làm mất cái chai định gửi cho em gái. Tôi giấu cậu ta dưới khoang dây, và tới giờ vẫn chưa biết phải làm gì tiếp."},
	{"id": "co3", "arc": "co", "isl": "gio_bac", "ang": 200.0, "title": "Đứa em họ câm ở Gió Bấc", "sign": "Thạch Khôi",
		"text": "Tôi đưa Vĩnh lên Cảng Gió Bấc, nói với cả xóm rằng đó là đứa em họ bị câm. Ở đây ai cũng chửi cờ lam, nhưng ai cũng ăn cá khô thuyền Đông Lam lén chở sang. Đánh nhau là việc của mấy ông đội mũ lông; dân hai bờ thì vẫn đổi muối lấy cá như trăm năm nay."},
	{"id": "co4", "arc": "co", "sea": Vector2(2400, -200), "title": "Dưới cờ trắng sóng lục", "sign": "Vĩnh và Khôi",
		"text": "Hai đứa tôi giờ chở hàng thuê cho Bạch Hải, không treo cờ nào khác ngoài cờ trắng sóng lục. Ai nhặt được thư này mà ghé Bến San Hô, xin nhắn cô Lâm Ngân rằng anh cô còn sống. Anh ấy chỉ chưa về được, chừng nào hai lá cờ kia còn bắn nhau."},
	# --- Ba bóng tàu: gốc tích ba chiến hạm huyền thoại ---
	{"id": "tau1", "arc": "tau", "sea": Vector2(-2300, 1100), "title": "Cái mũi sắt", "sign": "Một thợ đóng tàu già ở Vịnh Cá Voi",
		"text": "Bạch Cốt thuở trước là tàu chở dầu cá của Bạch Hải, mũi bọc sắt để phá băng ở biển bắc. Chủ tàu thua bạc, gán luôn cả tàu lẫn người cho chủ nợ. Từ hôm ấy cái mũi sắt thôi phá băng, nó chuyển sang phá mạn tàu người ta."},
	{"id": "tau2", "arc": "tau", "isl": "ca_voi", "ang": 160.0, "title": "Đêm kho thuốc bốc lửa", "sign": "Người gác kho pháo Xích Thạch, đã về hưu",
		"text": "Hỏa Long Đỏ từng là niềm tự hào của xưởng pháo Xích Thạch, chuyên chở loại thuốc nổ mới. Một đêm kho thuốc dưới khoang bắt lửa mà tàu vẫn nổi. Đám thuỷ thủ sống sót cho đó là điềm trời, xé cờ nước, sơn thân tàu đỏ như than và thề không phục tùng ai nữa."},
	{"id": "tau3", "arc": "tau", "sea": Vector2(-1000, -2300), "title": "Mật lệnh không tới", "sign": "Không ký tên",
		"text": "Sương Ma vốn là tàu đưa thư nhanh nhất của Đông Lam. Mùa sương năm ấy nó chở thư xin đình chiến sang Xích Thạch, rồi bị chính tàu nhà bắn chặn, vì có kẻ cần chiến tranh kéo dài. Nó không chìm hẳn mà lạc vào sương, và từ đó chỉ ra khỏi sương để bắn."},
	{"id": "tau4", "arc": "tau", "isl": "suong_mu", "ang": 300.0, "title": "Ba tấm bảng gỗ", "sign": "Một người từng ở cả ba con tàu",
		"text": "Ba chiến hạm ấy giống nhau ở một điều: chiếc nào cũng từng là tàu của một nước, và đều bị chính nước mình bỏ rơi. Dưới lầu lái mỗi chiếc có đóng một tấm bảng gỗ khắc cùng một câu: \"Biển không có chủ.\" Ai hạ được cả ba sẽ hiểu vì sao chúng không chịu treo cờ."},
	# --- Băng Ba Mái Chèo: vì sao ba băng hải tặc đánh nhau ---
	{"id": "cheo1", "arc": "cheo", "isl": "dau_lau", "ang": 250.0, "title": "Ba mái chèo một thuyền", "sign": "Lời kể ở quán rượu",
		"text": "Đầu Lâu, Rắn Lục, Cá Nhám thuở trước là một băng, gọi là Băng Ba Mái Chèo, do ba anh em kết nghĩa cầm đầu. Họ chôn chung một rương vàng trên hòn đảo mà nay mang tên Đầu Lâu. Cả ba thề không ai được đào khi thiếu hai người kia."},
	{"id": "cheo2", "arc": "cheo", "sea": Vector2(-2900, -1500), "title": "Bản đồ, cái xẻng, lời thề", "sign": "Lời kể ở quán rượu",
		"text": "Anh cả, Lão Sọ, giữ tấm bản đồ chỗ chôn. Anh hai, Rắn, giữ cái xẻng khắc dấu của băng. Em út, Nhám, giữ lời thề. Một đêm say, Lão Sọ lén đi đào một mình, và sáng hôm sau ba người không còn là anh em."},
	{"id": "cheo3", "arc": "cheo", "isl": "cat_trang", "ang": 20.0, "title": "Cái rương rỗng", "sign": "Lời kể ở quán rượu",
		"text": "Rương Lão Sọ đào lên chỉ có cát. Lão nghĩ Rắn lấy trước, Rắn nghĩ Nhám, còn Nhám chẳng buồn nghĩ, kéo người của mình ra khơi và cắn bất cứ ai. Ba băng đánh nhau tới giờ chỉ vì một cái rương không ai biết kẻ nào đã vét."},
	{"id": "cheo4", "arc": "cheo", "sea": Vector2(600, 3000), "title": "Lời thú của đầu bếp", "sign": "Người nấu ăn cho Băng Ba Mái Chèo",
		"text": "Người vét cái rương là tôi, đầu bếp của Băng Ba Mái Chèo. Ba anh em quên trả công tôi bốn năm liền, nên tôi tự lấy phần của mình, chỉ hơi nhiều một chút. Số vàng ấy tôi dùng mở một quán rượu ở một bến xa; có khi bạn từng ngồi uống ở đó rồi. Xin đừng kể với ai."},
	# --- Người vẽ hải đồ: gốc tên các đảo ---
	{"id": "hai_do1", "arc": "hai_do", "sea": Vector2(450, 900), "title": "Tên của các đảo", "sign": "Tô Diệp, người vẽ hải đồ",
		"text": "Tôi là Tô Diệp, người vẽ hải đồ cho thương hội Bạch Hải. Hòn đảo đầu tiên tôi đặt chân lên, tôi gọi là Bình Minh vì tới nơi đúng lúc mặt trời mọc. Những tên sau thì dễ dãi hơn: thấy cá voi thì gọi Cá Voi, thấy rùa thì gọi Rùa."},
	{"id": "hai_do2", "arc": "hai_do", "isl": "rua", "ang": 120.0, "title": "Ba đêm trên bãi rùa", "sign": "Tô Diệp",
		"text": "Ở Đảo Rùa, rùa biển lên bãi đẻ trứng mỗi kỳ trăng tròn. Tôi ở lại đếm ba đêm liền, quên cả tìm nước ngọt, tới lúc khát quá mới chịu về tàu. Nếu bạn lên bãi này vào đêm trăng, xin đi khẽ chân."},
	{"id": "hai_do3", "arc": "hai_do", "sea": Vector2(2600, 2300), "title": "Đảo cuối cùng", "sign": "Tô Diệp",
		"text": "Hòn đảo xa nhất về phía đông nam tôi đặt tên là Hoàng Hôn, không phải vì cảnh đẹp mà vì tới được đó thì tôi đã già. Tấm hải đồ của tôi có mười sáu đảo. Tôi vẫn ngờ ngoài vành ngoài còn nữa, chỉ là gió không cho tôi đi."},
	{"id": "hai_do4", "arc": "hai_do", "isl": "binh_minh", "ang": 150.0, "title": "Phần của bạn", "sign": "Tô Diệp",
		"text": "Tấm hải đồ đầu tiên ấy tôi không bán cho nước nào. Tôi chép ra nhiều bản, nhét vào chai rồi thả trôi khắp nơi, để ai cũng có, để không ai giữ riêng được biển. Nếu bạn đang cầm lá thư này thì bạn đã có phần của mình."},
]

var world: Node
var items: Array = []        # [{id, node, glint, sea, pos, t}] chai chưa nhặt đang có trên bản đồ
var spots: Dictionary = {}   # id -> Vector3 chỗ đặt chai (mọi chai, kể cả đã nhặt), để vẽ hải đồ
var placed := false
var force_flash := false     # kiểm thử: giữ ánh loé sáng nhất để chụp ảnh
var last_lines: Array = []   # thưởng của lần nhặt gần nhất (kiểm thử đọc)
var _glint_mat: StandardMaterial3D


func setup(w: Node) -> void:
	world = w
	name = "Bottles"
	if not InputMap.has_action("letters"):
		InputMap.add_action("letters")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_L
		InputMap.action_add_event("letters", ev)


static func letter(id: String) -> Dictionary:
	for l: Dictionary in LETTERS:
		if str(l["id"]) == id:
			return l
	return {}


static func arc_letters(arc: String) -> Array:
	return LETTERS.filter(func(l: Dictionary) -> bool: return str(l["arc"]) == arc)


static func found_in_arc(arc: String) -> int:
	var n := 0
	for l: Dictionary in arc_letters(arc):
		if Game.bottles.has(str(l["id"])):
			n += 1
	return n


## Mô tả phần thưởng của một bộ (hoặc ALL_REWARD) để hiện trong bảng.
static func reward_text(r: Dictionary) -> String:
	var parts: Array = [Loc.t("%s vàng") % HUD.fmt(int(r.get("gold", 0)))]
	if int(r.get("map", 0)) > 0:
		parts.append(Loc.t("%d mảnh bản đồ kho báu") % int(r["map"]))
	if r.has("mate"):
		parts.append(Loc.t("%d mảnh thuyền phó %s") % [int(r["shards"]), Loc.t(str(Mates.info(str(r["mate"])).get("name", "")))])
	return " + ".join(PackedStringArray(parts))


# ---------- Đặt chai ----------

func _island(id: String) -> Island:
	for isl: Island in world.get("islands"):
		if str(isl.def["id"]) == id:
			return isl
	return null


## Chỗ ở bãi cát: dò quanh hướng ang, từ mép nước đi vào tới chỗ đất khô thấp, phẳng, không vướng nhà / trại / đá.
func beach_spot(isl: Island, ang_deg: float) -> Vector3:
	var space := (world as Node3D).get_world_3d().direct_space_state
	for k in 52:
		var step := ceili(k / 2.0) * (1 if k % 2 == 1 else -1)
		var dir := Vector2.from_angle(deg_to_rad(ang_deg + step * 7.0))
		var shore: float = isl.call("_find_shore", dir, false)
		var r := shore
		while r > shore - 40.0:
			var l := dir * r
			var h := isl.height_local(l.x, l.y)
			if h > 3.2:
				break
			if h >= 1.3 and float(isl.call("_slope_at", l.x, l.y)) < 0.3 and not bool(isl.call("_is_blocked", l, 8.0)):
				var g := Vector3(isl.position.x + l.x, h, isl.position.z + l.y)
				if clear_of_specials(isl, g) and _no_collider(space, g):
					return g
			r -= 1.0
	return Vector3.INF


## Xa thị trấn, cầu tàu, trại, tháp, rương, pháo đài, hang, căn cứ của đảo.
func clear_of_specials(isl: Island, g: Vector3) -> bool:
	var l2 := Vector2(g.x - isl.position.x, g.z - isl.position.z)
	if isl.has_port:
		if l2.distance_to(isl.town_center) < Island.TOWN_R + 30.0:
			return false
		if Vector2(g.x - isl.pier_end.x, g.z - isl.pier_end.z).length() < 70.0:
			return false
	for cp: Dictionary in isl.camps:
		if Vector2(g.x - (cp["pos"] as Vector3).x, g.z - (cp["pos"] as Vector3).z).length() < Island.CAMP_R + 22.0:
			return false
	for tw: Dictionary in isl.towers:
		if Vector2(g.x - (tw["base"] as Vector3).x, g.z - (tw["base"] as Vector3).z).length() < 18.0:
			return false
	for c: Dictionary in isl.chests:
		if is_instance_valid(c["node"]) and Vector2(g.x - (c["node"] as Node3D).global_position.x, g.z - (c["node"] as Node3D).global_position.z).length() < 12.0:
			return false
	if not isl.fort_site.is_empty():
		var fp: Vector3 = isl.fort_site["pos"]
		if Vector2(g.x - fp.x, g.z - fp.z).length() < float(isl.fort_site["radius"]) + 60.0:
			return false
	if isl.biome == "home" and l2.distance_to(isl.home_center) < 60.0:
		return false
	return true


func _no_collider(space: PhysicsDirectSpaceState3D, g: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.9
	q.shape = sh
	q.transform = Transform3D(Basis(), g + Vector3(0, 1.45, 0))
	return space.intersect_shape(q, 1).is_empty()


func _physics_process(_d: float) -> void:
	if not placed and world != null:
		_place_all()


func _place_all() -> void:
	placed = true
	for l: Dictionary in LETTERS:
		var id := str(l["id"])
		var p := Vector3.INF
		if l.has("sea"):
			var s: Vector2 = l["sea"]
			p = Vector3(s.x, 0.0, s.y)
		else:
			var isl := _island(str(l["isl"]))
			if isl != null:
				p = beach_spot(isl, float(l["ang"]))
		if p == Vector3.INF:
			push_warning("Chai thư %s: không tìm được chỗ đặt" % id)   # no-tr
			continue
		spots[id] = p
		if Game.bottles.has(id):
			continue
		_spawn(id, p, l.has("sea"))


func _spawn(id: String, p: Vector3, sea: bool) -> void:
	var n := bottle_mesh()
	n.scale = Vector3.ONE * SCALE
	add_child(n)
	var h := absf(float(hash(id) % 1000)) / 1000.0
	if sea:
		n.global_position = Vector3(p.x, Waves.height(p.x, p.z) - 0.1, p.z)
	else:
		# Nằm nghiêng, vùi một nửa trong cát, cổ chai chỉ ra biển.
		var isl: Island = world.call("_island_at", p)
		var out := Vector3(p.x - isl.position.x, 0, p.z - isl.position.z).normalized() if isl != null else Vector3.FORWARD
		n.global_position = p + Vector3(0, 0.12, 0)
		n.rotation = Vector3(0.12, atan2(out.x, out.z) + (h - 0.5) * 1.2, 0)
	n.rotation.y += h * TAU if sea else 0.0
	var g := _glint()
	add_child(g)
	g.global_position = n.global_position + Vector3(0, 0.9, 0)
	items.append({"id": id, "node": n, "glint": g, "sea": sea, "pos": p, "t": h * 10.0})


## Chai thuỷ tinh xanh, nút bần, cuộn giấy bên trong. Trục chai nằm ngang theo +Z (cổ chai về +Z).
static func bottle_mesh() -> Node3D:
	var root := Node3D.new()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.30, 0.62, 0.48, 0.55)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.6
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.93, 0.86, 0.66)
	paper.roughness = 0.9
	var cork := StandardMaterial3D.new()
	cork.albedo_color = Color(0.55, 0.38, 0.22)
	cork.roughness = 0.95
	var add := func(mesh: Mesh, mat: Material, z: float) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.rotation.x = PI * 0.5
		mi.position = Vector3(0, 0, z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var body := CylinderMesh.new()
	body.top_radius = 0.12
	body.bottom_radius = 0.13
	body.height = 0.40
	add.call(body, glass, 0.0)
	var shoulder := CylinderMesh.new()
	shoulder.top_radius = 0.05
	shoulder.bottom_radius = 0.12
	shoulder.height = 0.10
	add.call(shoulder, glass, 0.25)
	var neck := CylinderMesh.new()
	neck.top_radius = 0.048
	neck.bottom_radius = 0.05
	neck.height = 0.12
	add.call(neck, glass, 0.36)
	var stop := CylinderMesh.new()
	stop.top_radius = 0.052
	stop.bottom_radius = 0.046
	stop.height = 0.07
	add.call(stop, cork, 0.44)
	var roll := CylinderMesh.new()
	roll.top_radius = 0.075
	roll.bottom_radius = 0.075
	roll.height = 0.32
	add.call(roll, paper, -0.01)
	var tie := CylinderMesh.new()
	tie.top_radius = 0.079
	tie.bottom_radius = 0.079
	tie.height = 0.03
	add.call(tie, cork, 0.02)
	return root


func _glint() -> MeshInstance3D:
	if _glint_mat == null:
		_glint_mat = StandardMaterial3D.new()
		_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glint_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_glint_mat.billboard_keep_scale = true
		_glint_mat.albedo_texture = Island._soft_dot()
		_glint_mat.albedo_color = Color(1.0, 0.88, 0.55)
		_glint_mat.no_depth_test = false
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _glint_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ---------- Mỗi khung hình ----------

func _process(delta: float) -> void:
	if world == null or items.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	var ship: Ship = world.get("player_ship")
	var ch: Node3D = world.get("character")
	var aboard: bool = bool(world.call("player_aboard")) and is_instance_valid(ship) and not ship.sinking
	var swim := ch != null and str(ch.get("level")) == "swim" and ch.get("ship") == null
	for it: Dictionary in items.duplicate():
		var n: Node3D = it["node"]
		var g: MeshInstance3D = it["glint"]
		if not is_instance_valid(n):
			continue
		it["t"] = float(it["t"]) + delta
		var t: float = it["t"]
		var p: Vector3 = it["pos"]
		var dist := cp.distance_to(n.global_position)
		if bool(it["sea"]):
			if dist < 900.0:
				n.global_position.y = Waves.height(p.x, p.z) - 0.08
				n.rotation.x = sin(t * 1.4) * 0.18 - 0.25
				n.rotation.z = cos(t * 1.1) * 0.2
				n.rotation.y += delta * 0.15
			if aboard and Vector2(ship.global_position.x - p.x, ship.global_position.z - p.z).length() < ship.half_beam + SEA_PICK:
				collect(str(it["id"]))
				continue
			if swim and ch.global_position.distance_to(n.global_position) < 3.0:
				collect(str(it["id"]))
				continue
		# Ánh loé: chớp đều mỗi vài giây, xa thì to ra để vẫn thấy được từ tàu.
		var vis := dist < 650.0 and dist > 1.5
		g.visible = vis
		if vis:
			var flash := 1.0 if force_flash else pow(maxf(0.0, sin(t * 2.4)), 6.0)
			var s := clampf(dist * 0.03, 0.45, 14.0) * (0.4 + flash * 0.9)
			g.scale = Vector3.ONE * s
			g.global_position = n.global_position + Vector3(0, 0.5 + s * 0.15, 0)


## Lựa chọn đi bộ cho world._update_foot: chai trên bãi gần nhất trong FOOT_R.
func foot_option(p: Vector3) -> Dictionary:
	var best := {}
	var bd := FOOT_R
	for it: Dictionary in items:
		if bool(it["sea"]) or not is_instance_valid(it["node"]):
			continue
		var d := p.distance_to((it["node"] as Node3D).global_position)
		if d < bd:
			bd = d
			best = {"type": "bottle", "id": it["id"], "dist": d, "text": tr("[F] Nhặt chai thư"), "pt": (it["node"] as Node3D).global_position}
	return best


# ---------- Nhặt, thưởng ----------

func collect(id: String) -> void:
	if Game.bottles.has(id) or letter(id).is_empty():
		return
	Game.bottles.append(id)
	Game.bottle_hints.erase(id)
	for it: Dictionary in items.duplicate():
		if str(it["id"]) == id:
			for k: String in ["node", "glint"]:
				if is_instance_valid(it[k]):
					(it[k] as Node).queue_free()
			items.erase(it)
	Game.add_gold(GOLD_EACH)
	var lines: Array = [tr("+%d vàng") % GOLD_EACH]
	lines.append_array(check_arcs())
	last_lines = lines
	Sfx.play("chest_open")
	Sfx.play("coin")
	Game.save_game()
	var l := letter(id)
	var hud: Node = world.get("hud")
	if bool(world.get("in_combat")) or str(hud.get("modal")) != "":
		Game.say(tr("Vớt được chai thư «%s» (%d/%d): bấm L để đọc. %s.") % [tr(str(l["title"])), Game.bottles.size(), LETTERS.size(), ", ".join(PackedStringArray(lines))])
	else:
		hud.call("open_letter", id, lines)


## Trao thưởng các bộ vừa đủ (và đủ cả 16). Trả về các dòng mô tả.
func check_arcs() -> Array:
	var out: Array = []
	for arc: String in ARC_ORDER:
		if Game.bottle_arcs.has(arc) or found_in_arc(arc) < arc_letters(arc).size():
			continue
		Game.bottle_arcs.append(arc)
		out.append(tr("Đủ bộ «%s»: %s") % [tr(str(ARCS[arc]["name"])), _grant(ARCS[arc])])
	if not Game.bottle_arcs.has("all") and Game.bottles.size() >= LETTERS.size():
		Game.bottle_arcs.append("all")
		out.append("%s: %s" % [tr(str(ALL_REWARD["name"])), _grant(ALL_REWARD)])
	return out


func _grant(r: Dictionary) -> String:
	var parts: Array = []
	var g := int(r.get("gold", 0))
	if int(r.get("map", 0)) > 0:
		if Game.map_spot.is_empty():
			var before := Game.map_pieces
			world.call("maybe_map_piece", 1.0)
			parts.append(tr("1 mảnh bản đồ kho báu (ghép đủ bản đồ!)") if Game.map_pieces < before + 1 else tr("1 mảnh bản đồ kho báu"))
		else:
			g += MAP_FALLBACK
	if g > 0:
		Game.add_gold(g)
		parts.push_front(tr("+%s vàng") % HUD.fmt(g))
	if r.has("mate"):
		var who := str(r["mate"])
		Mates.add_shards(who, int(r["shards"]))
		var mate_name := tr(str(Mates.info(who).get("name", who)))
		if not Mates.owned(who) and Mates.shards(who) >= Mates.UNLOCK_SHARDS:
			parts.append(tr("+%d mảnh %s (đủ mảnh chiêu mộ, mở bảng thuyền phó P)") % [int(r["shards"]), mate_name])
		else:
			parts.append(tr("+%d mảnh %s") % [int(r["shards"]), mate_name])
	return ", ".join(PackedStringArray(parts))


# ---------- Tin đồn ở quán ----------

func can_rumor() -> bool:
	return bool(world.call("at_port"))


## Mua một tin đồn: khoanh vùng chai chưa nhặt gần nhất chưa ai kể. Trả câu chủ quán nói.
func buy_rumor() -> String:
	if not can_rumor():
		return tr("Chỉ hỏi được chủ quán khi tàu đang cập cảng.")
	if Game.gold < RUMOR_PRICE:
		return tr("Không đủ vàng (cần %d).") % RUMOR_PRICE
	var where := _reveal_near()
	if where == "":
		return tr("Chủ quán lắc đầu: \"Chai nào trôi dạt quanh đây thì cậu nhặt hết rồi.\"")
	Game.add_gold(-RUMOR_PRICE)
	Game.save_game()
	return tr("Chủ quán ghé tai: \"Có người thấy một cái chai %s.\" Đã khoanh trên hải đồ.") % where


## Nghe lỏm trong quán (scripts/tavern.gd): cùng loại tin, không mất tiền. "" = hết chai để kể.
func overheard() -> String:
	var where := _reveal_near()
	return "" if where == "" else tr("Thề có biển, tôi thấy một cái chai %s. Ai rảnh mà vớt.") % where


## Khoanh chai chưa nhặt gần nhất chưa ai kể, trả lời tả chỗ của nó.
func _reveal_near() -> String:
	var here: Vector3 = world.call("focus_position")
	var best := ""
	var bd := 1e12
	for l: Dictionary in LETTERS:
		var id := str(l["id"])
		if Game.bottles.has(id) or Game.bottle_hints.has(id) or not spots.has(id):
			continue
		var d := here.distance_to(spots[id])
		if d < bd:
			bd = d
			best = id
	if best == "":
		return ""
	Game.bottle_hints.append(best)
	var p: Vector3 = spots[best]
	var where := ""
	var isl: Island = world.call("_island_at", p)
	if isl != null and not letter(best).has("sea"):
		where = tr("dạt lên bãi %s, phía %s") % [tr(str(isl.def["name"])), Treasure.direction(p.x - isl.position.x, p.z - isl.position.z)]
	else:
		where = tr("trôi ngoài khơi, cách đây chừng %s m về phía %s") % [HUD.fmt(int(round(bd / 100.0)) * 100), Treasure.direction(p.x - here.x, p.z - here.z)]
	return where


## Tâm vòng khoanh (lệch khỏi chỗ thật một chút cho khỏi lộ).
func hint_center(id: String) -> Vector3:
	var p: Vector3 = spots.get(id, Vector3.ZERO)
	var a := float(absi(hash(id + "h")) % 628) / 100.0
	return p + Vector3(cos(a), 0, sin(a)) * HINT_R * 0.5


# ---------- Hải đồ ----------

## Gọi từ minimap._draw: chai đã nhặt (hải đồ lớn) và vòng khoanh tin đồn.
func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, big: bool, font: Font) -> void:
	for id: String in Game.bottle_hints:
		if Game.bottles.has(id) or not spots.has(id):
			continue
		var hc := hint_center(id)
		var v := (Vector2(hc.x, hc.z) - origin) / scale_m
		var r := maxf(HINT_R / scale_m, 6.0)
		if absf(v.x) > rad + r or absf(v.y) > rad + r:
			continue
		var col := Color(0.55, 0.95, 0.85)
		for i in 12:
			var a0 := TAU * i / 12.0
			ci.draw_arc(c + v, r, a0, a0 + TAU / 24.0, 4, col, 2.0)
		if big:
			var lbl := tr("Chai thư?")
			ci.draw_string_outline(font, c + v + Vector2(-60, -r - 4), lbl, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, 4, Color(0, 0, 0, 0.9))
			ci.draw_string(font, c + v + Vector2(-60, -r - 4), lbl, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, col)
	if not big:
		return
	for id2: String in Game.bottles:
		if not spots.has(id2):
			continue
		var sp: Vector3 = spots[id2]
		var v2 := (Vector2(sp.x, sp.z) - origin) / scale_m
		if absf(v2.x) > rad - 4.0 or absf(v2.y) > rad - 4.0:
			continue
		var at := c + v2
		# Chai nhỏ nằm nghiêng màu kem, viền nâu.
		var dir := Vector2(1, -1).normalized()
		ci.draw_line(at - dir * 7.0, at + dir * 4.0, Color(0.20, 0.12, 0.04), 8.0)
		ci.draw_line(at - dir * 6.0, at + dir * 3.5, Color(0.70, 0.95, 0.80), 5.0)
		ci.draw_line(at + dir * 3.0, at + dir * 8.0, Color(0.20, 0.12, 0.04), 4.5)
		ci.draw_line(at + dir * 3.0, at + dir * 7.5, Color(0.70, 0.95, 0.80), 2.5)


# ---------- Phím L ----------

func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	var hud: Node = world.get("hud")
	var m := str(hud.get("modal"))
	if m == "letter" and (event.is_action_pressed("interact") or event.is_action_pressed("jump")):
		hud.call("close_modal")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("letters"):
		if m == "letters" or m == "letter":
			hud.call("close_modal")
		elif m == "" and not bool(world.get("_dead")):
			hud.call("open_letters")
		get_viewport().set_input_as_handled()
