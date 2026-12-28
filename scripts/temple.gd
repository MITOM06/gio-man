class_name Temple
extends Node3D
## Đền Thuyền Đá (ROADMAP AF1): khu đền cổ lớn của người Sóng Đá nằm cuối đường Thung Mây (scripts/inland.gd),
## trong một thung lũng kín cách bờ hơn một cây số. Sân ngoài có tường bao và cổng đá ba cửa, bậc lớn lên nền đá
## cao 4,5 m, chính điện có gác lửng và hai gian bên, hậu cung sau Cửa Sóng, hầm dưới nền có hành lang bệ đá
## và khoang Thuyền Đá, lối kín ra sau. Một toán quân (hải tặc, hoặc hải quân nếu đang bị truy nã, chọn một lần
## rồi lưu) đã vào trước: trại ở sân, lính tuần, lính trong điện, một tên chỉ huy.
##
## Hình khối do scripts/temple_build.gd dựng khi tới gần (LOAD_R), huỷ khi đi xa (FREE_R). File này giữ: chỗ đặt
## và san nền, sàn nhiều tầng cho người máy (floor_at), tường chắn người máy (push_out), tầm nhìn bị tường che
## (sight_clear), chỗ bám để leo (hold_at), bụi nấp, cơ quan, quân địch, chuỗi nhiệm vụ.
##
## Lưu: các cờ chuỗi trong Game.places, tiền tố "dc:" (save cũ không có cờ nào = chưa biết gì về đền):
##   tin (đã nghe tin đồn), nghe (đã nghe xì xào ở bến), nga_ba, toi, foe=pirate|navy, dien, don_bay, be_da, cua,
##   bau, loi_sau, xong, sach (đã dọn sạch quân), chi_huy, bia1..3, nk1..2, tranh1..2, l1..l3.
## Nhiệm vụ nằm trong sổ sẵn có: một mục {"kind": "temple", "side": true} trong Game.quests["active"].

const SITE_V := 740.0          # vị trí dọc bờ của trục đền
const GATE_S := 1150.0         # cổng đền lùi vào đất liền chừng này
const LOAD_R := 520.0
const FREE_R := 700.0
const GARRISON_R := 260.0
const FEAT_R := 125.0
const DECK := 4.5              # mặt nền đá (so với sân)
const GAL := 9.5               # sàn gác lửng trong chính điện
const HALF_W := 36.0           # nửa bề ngang khu đền (tường bao)
const DEPTH := 132.0
const CELL := 4.0
const REWARD := 2500
const CHEST_GOLD := 3000
const HP_BONUS := 30.0
const SHARD_MATE := "dinh_thach"
const SHARDS := 10
const TRAP_DMG := 16.0
## Hành lang bệ đá dưới hầm: gốc ô (x, z), cỡ ô, số hàng; ô an toàn (khắc sóng) của từng hàng.
const TILE_X0 := 5.05
const TILE_Z0 := 99.0
const TILE_W := 1.3
const TILE_D := 1.6
const TILE_SAFE := [1, 0, 1, 2, 1]      # hai hàng liền nhau lệch tối đa một ô: bước chéo được, khỏi phải nhảy
const TILE_EDGE := 0.3         # chân còn ở mép giữa hai hàng thì chưa tính là giẫm
## Quân địch: [x, z, tầng (0 sân, 1 nền đá), việc, hướng mặt (0 = nhìn vào trong), loại (0 lính, 2 chỉ huy), điểm tuần].
const GARRISON := [
	[2.6, 5.0, 0, "idle", PI, 0],
	[-3.0, 9.0, 0, "patrol", 0.0, 0, [-3.0, 34.0]],
	[-13.7, 38.0, 0, "sit", 1.57, 0],
	[-10.3, 38.2, 0, "sit", -1.57, 0],
	[13.0, 37.5, 0, "idle", 0.5, 0],
	[27.5, 14.0, 0, "patrol", 0.0, 0, [27.5, 52.0]],
	[4.0, 71.0, 1, "idle", PI, 0],
	[-10.0, 85.5, 1, "patrol", 0.0, 0, [10.0, 85.5]],
	[3.6, 99.0, 1, "idle", 0.0, 0],
	[0.0, 101.6, 1, "idle", 0.0, 2],
]

var world: Node
var inland: Inland
var h0 := 0.0                  # độ cao sân (toàn cục)
var gate := Vector2.ZERO       # cổng (toàn cục XZ)
var center := Vector2.ZERO     # tâm khu đền (toàn cục XZ)
var yaw := 0.0
var xf := Transform3D.IDENTITY # cục bộ đền -> toàn cục. Cục bộ: gốc = giữa cổng, mặt sân; +Z = vào trong; +X = phải
var inv := Transform3D.IDENTITY
var built := false
var root: Node3D
var body: StaticBody3D
# Dữ liệu đi lại (toạ độ cục bộ), TempleBuild điền:
var floors: Array = []         # [x0, x1, z0, z1, y tại z0, y tại z1]
var obs_grid := {}             # ô CELL -> [[kiểu, x, z, hx|r, hz, yaw, y0, y1, khoá cửa], ...]
var dyn: Array = []            # chướng ngại dời được (tượng chiến binh đá)
var holds: Array = []          # [tâm, bán kính, cao]
var bushes: Array = []         # [tâm XZ, bán kính]
var acts: Array = []           # {at, r, text, fn, cond}
var doors := {}                # khoá -> {node, shape, move}
var parts := {}                # nút có tên (statue, lever, ring, chest, tiles...)
var garrison: Array = []
var _open := {}                # cửa đã mở (người máy đi qua được)
var _boss: Fighter = null
var _tick := 0.0
var _trap_cd := 0.0
var _pushes := 0
var _busy := false             # đang có cơ quan chuyển động
var _reinforced := false
var build_ms := 0.0            # số liệu dựng (kịch bản thử)
var step_ms := 0.0
var _jobs: Array = []          # các bước dựng còn lại
var _builder: TempleBuild      # giữ sống trong lúc còn bước dựng


func setup(w: Node, inl: Inland) -> void:
	world = w
	inland = inl
	name = "Temple"
	var ml: Mainland = world.get("mainland")
	gate = Inland.at_vs(ml, SITE_V, GATE_S)
	yaw = atan2(Mainland.SW.x, Mainland.SW.y)
	var bs := Basis(Vector3.UP, yaw)
	# Độ cao sân: trung vị đất gốc trong phạm vi đền (lòng thung gần như phẳng sẵn).
	var hs: Array = []
	for iz in 6:
		for ix in 5:
			var g := bs * Vector3(-30.0 + ix * 15.0, 0, iz * 25.0)
			hs.append(ml.base_height(gate.x + g.x, gate.y + g.z))
	hs.sort()
	h0 = snappedf(float(hs[hs.size() / 2]), 0.1)
	xf = Transform3D(bs, Vector3(gate.x, h0, gate.y))
	inv = xf.affine_inverse()
	center = to_g2(Vector2(0, 65.0))
	var flats: Array = []
	var earth: Array = []
	for cz: float in [22.0, 65.0, 108.0]:
		var c := to_g2(Vector2(0, cz))
		flats.append([c, 82.0, h0])
		earth.append([c, 60.0, 48.0, Color(0.46, 0.44, 0.40), 0.9])
		ml.clear_zones.append([c, 58.0])
	ml._feat.append({"o": center, "r": FEAT_R, "port": false, "isl": null, "flats": flats, "roads": [], "earth": earth})


func to_g2(l: Vector2) -> Vector2:
	var g := xf * Vector3(l.x, 0, l.y)
	return Vector2(g.x, g.z)


func to_g(l: Vector3) -> Vector3:
	return xf * l


## Chỗ đường Thung Mây chạm cổng.
func road_end() -> Vector2:
	return to_g2(Vector2(0, -3.0))


# ---------- Cờ lưu ----------

func has(f: String) -> bool:
	return Game.places.has(f)


func mark(f: String) -> void:
	if Game.places.has(f):
		return
	Game.places.append(f)
	_refresh_quest()
	Game.save_game()


static func hp_bonus() -> float:
	return HP_BONUS if Game.places.has("dc:bau") else 0.0


## Phe đã vào đền trước: đang bị truy nã thì là hải quân lùng hải tặc, không thì một băng hải tặc. Chọn một lần, lưu.
func foe() -> String:
	if has("dc:foe=navy"):
		return "navy"
	if has("dc:foe=pirate"):
		return "pirate"
	var f := "navy" if Game.wanted_stars() >= 1 else "pirate"
	Game.places.append("dc:foe=" + f)
	return f


func foe_people() -> String:
	return tr("lính hải quân") if foe() == "navy" else tr("hải tặc")


# ---------- Nhiệm vụ ----------

## 0 nghe tin -> 1 tới ngã ba -> 2 tới đền -> 3 vào chính điện -> 4 mở Cửa Sóng -> 5 lấy báu vật -> 6 xong.
func stage() -> int:
	if has("dc:xong"):
		return 6
	if has("dc:bau"):
		return 5
	if has("dc:cua"):
		return 4
	if has("dc:dien"):
		return 3
	if has("dc:toi"):
		return 2
	if has("dc:nga_ba"):
		return 1
	return 0


func _quest() -> Variant:
	var qs: Node = world.get("quests")
	if qs == null:
		return null
	for q: Dictionary in (qs.get("data") as Dictionary).get("active", []):
		if str(q.get("kind", "")) == "temple":
			return q
	return null


func _desc(st: int) -> String:
	match st:
		0:
			return "Chủ quán kể về Đền Thuyền Đá trong Thung Mây sau thành Lam Hải. Tìm ngã ba có biển gỗ trên đường ven biển phía tây bắc thành rồi theo đường núi vào."
		1:
			return "Theo đường Thung Mây vào tới cổng Đền Thuyền Đá. Dọc đường có lán thợ săn, Trụ Đá Sóng Cả, trại lò than: hỏi chuyện để biết lối."
		2:
			if foe() == "navy":
				return "Một toán lính hải quân đã chiếm đền và đang đào bới. Lén qua (tường đông sập, dây leo vách gian bên) hoặc đánh thẳng vào chính điện."
			return "Một toán hải tặc đã chiếm đền và đang đào bới. Lén qua (tường đông sập, dây leo vách gian bên) hoặc đánh thẳng vào chính điện."
		3:
			return "Cửa Sóng trong chính điện có hai then: một cần đá trên gác (phải leo), một phiến đá lõm trong gian Gió chờ tượng chiến binh đá. Nhả cả hai then."
		4:
			return "Cửa Sóng đã mở. Xuống hầm dưới hậu cung, chỉ bước lên phiến khắc sóng, tới chỗ Thuyền Đá."
	return "Đã lấy báu vật trên Thuyền Đá. Thoát khỏi đền: lối kín sau đuôi thuyền, hoặc đánh ngược ra cổng."


func _refresh_quest() -> void:
	var q: Variant = _quest()
	if q != null:
		(q as Dictionary)["desc"] = _desc(stage())


func rumor_lines() -> Array:
	return [
		"Sau thành Lam Hải có đường mòn lên Thung Mây. Cuối thung là Đền Thuyền Đá, cổ hơn cả cái thành này.",
		"Người ta đồn trong đền có con thuyền bằng đá của vua người Sóng Đá, chở đầy đồ tuỳ táng. Chưa ai mở được cửa trong.",
		"Dạo này có toán người vũ trang kéo lên đó đào bới. Muốn đi thì đi sớm. Ngã ba ở đường ven biển phía tây bắc thành, có biển gỗ chỉ lối."]


## Đã nghe tin đồn (ở quán rượu, ở quán nước ngã ba, trụ đá...): nhiệm vụ khám phá vào sổ.
func hear_rumor() -> void:
	if has("dc:xong"):
		return
	if not has("dc:tin"):
		Game.places.append("dc:tin")
	if _quest() != null:
		return
	var qs: Node = world.get("quests")
	if qs == null:
		return
	var q := {"id": str(qs.call("_next_id")), "kind": "temple", "story": false, "side": true,
		"title": "Đền Thuyền Đá", "desc": _desc(stage()), "reward": REWARD}
	((qs.get("data") as Dictionary)["active"] as Array).append(q)
	Sfx.play("coin")
	Game.say(tr("Nhiệm vụ khám phá · %s (phím J xem sổ)") % tr("Đền Thuyền Đá"))
	Game.save_game()


func quest_objective() -> String:
	match stage():
		0:
			return tr("Tìm ngã ba đường núi sau thành Lam Hải")
		1:
			return tr("Theo đường Thung Mây tới Đền Thuyền Đá")
		2:
			return tr("Vào chính điện: lén qua hoặc đánh")
		3:
			return tr("Nhả hai then Cửa Sóng (%d/2)") % (int(has("dc:don_bay")) + int(has("dc:be_da")))
		4:
			return tr("Xuống hầm, tới Thuyền Đá")
	return tr("Thoát khỏi đền")


func quest_target() -> Dictionary:
	match stage():
		0:
			return {"pos": inland.junction + Vector3(0, 3, 0), "r": 0.0}
		1:
			return {"pos": to_g(Vector3(0, 6, 0)), "r": 0.0}
		2:
			return {"pos": to_g(Vector3(0, DECK + 3.0, 79.0)), "r": 0.0}
		3:
			return {"pos": to_g(Vector3(0, DECK + 3.0, 104.0)), "r": 0.0}
		4:
			return {"pos": to_g(Vector3(0, DECK + 3.0, 112.0)), "r": 0.0}
	return {"pos": to_g(Vector3(0, 4, -40.0)), "r": 60.0}


func _finish() -> void:
	mark("dc:xong")
	var q: Variant = _quest()
	var qs: Node = world.get("quests")
	if q != null and qs != null:
		qs.call("_complete", q, 0, tr("  (Đền Thuyền Đá đã ghi lên hải đồ)"))
	world.call("maybe_map_piece", 1.0)
	Game.save_game()


# ---------- Vòng chạy ----------

func _process(delta: float) -> void:
	if world == null:
		return
	if built:
		_fast(delta)
	elif not _jobs.is_empty():
		_build_step()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var p: Vector3 = world.call("focus_position")
	var d := Vector2(p.x - center.x, p.z - center.y).length()
	if d < 200.0 and not built:
		build()
	elif d < LOAD_R and not built and _jobs.is_empty():
		_begin()
	elif d > FREE_R and root != null:
		free_site()
	var ch: Node3D = world.get("character")
	var foot: bool = ch != null and bool(ch.get("active")) and ch.get("ship") == null
	if not foot:
		return
	if not has("dc:tin") and not has("dc:nghe"):
		var here: Island = world.get("_here_island")
		if here != null and here.has_port and bool(here.def.get("main", false)) and here.near(p, 0.0):
			Game.places.append("dc:nghe")
			Game.say(tr("Ngoài bến có người xì xào về một ngôi đền đá trong núi sau thành Lam Hải. Hỏi chủ quán rượu xem."))
	if has("dc:xong"):
		return
	var st := stage()
	if st == 0 and has("dc:tin") and Vector2(p.x - inland.junction.x, p.z - inland.junction.z).length() < 26.0:
		mark("dc:nga_ba")
		Game.say(tr("Ngã ba đường núi: lối đất rẽ khỏi đường ven biển, leo dần lên Thung Mây."))
	if st < 2 and d < 135.0:
		hear_rumor()
		mark("dc:toi")
		Game.say(tr("Đền Thuyền Đá. Trong sân có lều và lửa trại: một toán %s đã vào trước và đang đào bới!") % foe_people())
		Sfx.play("bell", null, -8.0)
	if not built:
		return
	var l := inv * p
	if st == 2 and l.y > DECK - 0.6 and absf(l.x) < 16.0 and l.z > 79.4 and l.z < 105.0:
		mark("dc:dien")
		Game.say(tr("Chính điện. Cuối điện là một phiến cửa đá khắc sóng, hai then đồng cài sâu trong vách."))
	if st == 5 and d > 165.0:
		_finish()
	_garrison_tick(d)


## Việc cần xét mỗi khung khi người chơi ở trong đền: bệ đá sập dưới hầm.
func _fast(delta: float) -> void:
	_trap_cd = maxf(0.0, _trap_cd - delta)
	var ch: Node3D = world.get("character")
	if ch == null or not bool(ch.get("active")) or ch.get("ship") != null:
		return
	var l := inv * ch.global_position
	if l.y > 1.2 or l.x < TILE_X0 or l.x > TILE_X0 + TILE_W * 3.0 or l.z < TILE_Z0 or l.z > TILE_Z0 + TILE_D * TILE_SAFE.size():
		return
	var row := clampi(int((l.z - TILE_Z0) / TILE_D), 0, TILE_SAFE.size() - 1)
	var col := clampi(int((l.x - TILE_X0) / TILE_W), 0, 2)
	var in_row := l.z - TILE_Z0 - row * TILE_D
	if col == int(TILE_SAFE[row]) or _trap_cd > 0.0 or in_row < TILE_EDGE or in_row > TILE_D - TILE_EDGE:
		return
	_trap_cd = 1.1
	var tiles: Array = parts.get("tiles", [])
	for t: Array in tiles:
		if int(t[1]) == row and int(t[2]) == col and is_instance_valid(t[0]):
			var n: Node3D = t[0]
			var tw := create_tween()
			tw.tween_property(n, "position:y", -0.09, 0.12)
			tw.tween_interval(0.9)
			tw.tween_property(n, "position:y", 0.0, 0.5)
	Sfx.play("sword_hit", ch.global_position, 0.0, 0.8)
	ch.call("hurt", TRAP_DMG, null, "trap")
	Game.say(tr("Phiến đá sụt xuống, tên đồng bắn ra từ hai vách! Chỉ bước lên phiến khắc sóng."))


# ---------- Dựng / huỷ ----------

func build() -> void:
	if built:
		return
	if _jobs.is_empty():
		_begin()
	while not _jobs.is_empty():
		_build_step()


## Một bước dựng (đi bộ tới gần thì mỗi khung một bước; dịch chuyển thẳng tới đền thì build() chạy hết).
func _build_step() -> void:
	var t0 := Time.get_ticks_usec()
	(_jobs.pop_front() as Callable).call()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	build_ms += ms
	step_ms = maxf(step_ms, ms)


func _begin() -> void:
	var t0 := Time.get_ticks_usec()
	root = Node3D.new()
	root.name = "TempleRoot"
	add_child(root)
	root.global_transform = xf
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	_open = {}
	_pushes = 3 if has("dc:be_da") else 0
	_busy = false
	_builder = TempleBuild.new()
	_jobs = _builder.steps_for(self)
	_jobs.append(_end)
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	step_ms = build_ms


func _end() -> void:
	_builder = null
	for k: String in ["wave", "secret", "postern"]:
		var flag := "dc:cua" if k == "wave" else "dc:loi_sau"
		if has(flag):
			_set_door(k, true)
	built = true
	print("Đền Thuyền Đá: dựng %.0f ms, bước lâu nhất %.0f ms" % [build_ms, step_ms])  # no-tr


func free_site() -> void:
	if root == null:
		return
	_jobs = []
	_builder = null
	built = false
	_clear_garrison()
	root.queue_free()
	root = null
	body = null
	floors = []
	obs_grid = {}
	dyn = []
	holds = []
	bushes = []
	acts = []
	doors = {}
	parts = {}


# ---------- Đi lại của người máy, tầm nhìn, leo ----------

## Mặt sàn tại p cho người đi bằng world.terrain_height (lính, thuỷ thủ đổ bộ, xác): bậc lớn, nền đá, cầu thang
## xuống hầm. Chọn mặt cao nhất không cao quá tầm bước của người đang đứng ở p.y; không có thì là mặt đất.
func floor_at(p: Vector3, base: float) -> float:
	var l := inv * p
	if l.x < -29.0 or l.x > 29.0 or l.z < 54.0 or l.z > 129.0:
		return base
	var best := -1e9
	var top := l.y + 1.2
	for f: Array in floors:
		if l.x < float(f[0]) or l.x > float(f[1]) or l.z < float(f[2]) or l.z > float(f[3]):
			continue
		var y := lerpf(float(f[4]), float(f[5]), (l.z - float(f[2])) / (float(f[3]) - float(f[2])))
		if y <= top and y > best:
			best = y
	return maxf(base, best + h0) if best > -1e8 else base


## Đẩy một chỗ đứng ra khỏi tường, cột, đồ đạc của đền (Landing.unblock gọi). Chướng ngại tính theo tầng.
func push_out(at: Vector3) -> Vector3:
	var l := inv * at
	if l.x < -40.0 or l.x > 40.0 or l.z < -8.0 or l.z > DEPTH + 6.0:
		return at
	var p := Vector2(l.x, l.z)
	var push := Vector2.ZERO
	var list: Variant = obs_grid.get(Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL))))
	if list != null:
		for ob: Array in list:
			if l.y + 1.0 < float(ob[6]) or l.y > float(ob[7]) - 0.3:
				continue
			if ob.size() > 8 and _open.has(ob[8]):
				continue
			push += Island._ob_push(ob, p + push, Landing.BODY)
	for ob2: Array in dyn:
		if l.y + 1.0 >= float(ob2[6]) and l.y <= float(ob2[7]) - 0.3:
			push += Island._ob_push(ob2, p + push, Landing.BODY)
	if push == Vector2.ZERO:
		return at
	var g := xf.basis * Vector3(push.x, 0, push.y)
	return at + g


## Khu trong đền: mỗi khu nối với khu cha qua một cửa [tâm XZ, hướng từ cha vào con, nửa rộng, nửa dày].
const ZONES := {
	"yard": ["out", []],                                                   # ba lối, xem _yard_door
	"stairs": ["yard", [Vector2(0, 55.0), Vector2(0, 1), 6.2, 0.4]],
	"terrace": ["stairs", [Vector2(0, 66.0), Vector2(0, 1), 6.2, 0.4]],
	"hall": ["terrace", [Vector2(0, 78.6), Vector2(0, 1), 1.7, 0.9]],
	"west": ["hall", [Vector2(-16.6, 92.0), Vector2(-1, 0), 0.8, 0.8]],
	"east": ["hall", [Vector2(16.6, 92.0), Vector2(1, 0), 0.8, 0.8]],
	"sanctum": ["hall", [Vector2(0, 105.6), Vector2(0, 1), 1.5, 0.8]],
	"under": ["sanctum", [Vector2(7.0, 120.0), Vector2(0, -1), 1.5, 0.5]],
	"vault": ["under", [Vector2(7.0, 97.7), Vector2(0, -1), 0.8, 0.5]],
}
const YARD_DOORS := [
	[Vector2(0, 0.0), Vector2(0, 1), 1.7, 1.6],
	[Vector2(36.0, 43.0), Vector2(-1, 0), 1.5, 0.8],
	[Vector2(-36.0, 98.6), Vector2(1, 0), 1.2, 0.8],
]


func _zone(l: Vector3) -> String:
	if absf(l.x) > HALF_W or l.z < 0.0 or l.z > DEPTH:
		return "out"
	if absf(l.x) <= 7.0 and l.z >= 55.0 and l.z < 66.0:
		return "stairs"
	if absf(l.x) > 28.0 or l.z < 66.0 or l.z > 128.0:
		return "yard"
	if l.y < DECK - 0.7:
		if absf(l.x) < 12.3 and l.z > 81.7 and l.z < 97.7:
			return "vault"
		return "under"
	if l.z >= 78.6 and l.z < 105.6:
		if absf(l.x) < 16.6:
			return "hall"
		if l.z > 83.5 and l.z < 100.5:
			return "west" if l.x < 0.0 else "east"
	if l.z >= 105.6 and l.z < 124.5 and absf(l.x) < 10.5:
		return "sanctum"
	return "terrace"


## Người máy đi từ from tới to (toàn cục): điểm phải nhắm tới trước để đi qua cổng, bậc lớn, cửa thay vì húc vào
## vách. Cùng khu hoặc ở xa đền thì là chính to.
func via(from: Vector3, to: Vector3) -> Vector3:
	var a := inv * from
	if absf(a.x) > 70.0 or a.z < -40.0 or a.z > DEPTH + 30.0:
		return to
	var b := inv * to
	var za := _zone(a)
	var zb := _zone(b)
	if za == zb:
		return to
	# Cây khu: za là tổ tiên của zb thì xuống nhánh dẫn tới zb, không thì lên khu cha.
	var d: Array = []
	var into := false
	var z := zb
	while z != "out":
		if str(ZONES[z][0]) == za:
			into = true
			d = _yard_door(a, b) if z == "yard" else ZONES[z][1]
			break
		z = str(ZONES[z][0])
	if not into:
		d = _yard_door(a, b) if za == "yard" else ZONES[za][1]
	var n: Vector2 = (d[1] as Vector2) * (1.0 if into else -1.0)
	var side := Vector2(-n.y, n.x)
	var rel := Vector2(a.x, a.z) - (d[0] as Vector2)
	var hw: float = d[2]
	var hd: float = d[3]
	var s := rel.dot(n)
	var lat := rel.dot(side)
	var g := (d[0] as Vector2) + side * clampf(lat, -hw * 0.8, hw * 0.8)
	g += n * (hd + 1.0) if absf(lat) <= hw and s > -hd - 0.9 else -n * (hd + 0.5)
	return to_g(Vector3(g.x, a.y, g.y))


func _yard_door(a: Vector3, b: Vector3) -> Array:
	var best: Array = YARD_DOORS[0]
	var bd := 1e9
	for d: Array in YARD_DOORS:
		var c: Vector2 = d[0]
		var ln := c.distance_to(Vector2(a.x, a.z)) + c.distance_to(Vector2(b.x, b.z))
		if ln < bd:
			bd = ln
			best = d
	return best


## Tường đền che tầm nhìn (world.line_clear chỉ xét địa hình): một tia vật lý giữa hai điểm.
func sight_clear(a: Vector3, b: Vector3) -> bool:
	var la := inv * a
	var lb := inv * b
	if (absf(la.x) > 44.0 or la.z < -10.0 or la.z > DEPTH + 8.0) and (absf(lb.x) > 44.0 or lb.z < -10.0 or lb.z > DEPTH + 8.0):
		return true
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Chỗ có chỗ bám để leo (dây leo già, phù điêu nổi): world.hold_at hỏi.
func hold_at(at: Vector3) -> bool:
	var l := inv * at
	if absf(l.x) > 40.0 or l.z < -4.0 or l.z > DEPTH + 4.0:
		return false
	for h: Array in holds:
		var c: Vector3 = h[0]
		if Vector2(l.x - c.x, l.z - c.z).length() <= float(h[1]) and l.y >= c.y - 0.5 and l.y <= c.y + float(h[2]):
			return true
	return false


func in_bush(p: Vector3) -> bool:
	var l := inv * p
	if absf(l.x) > 40.0 or l.z < -6.0 or l.z > DEPTH + 6.0 or l.y > 1.5:
		return false
	for b: Array in bushes:
		if Vector2(l.x, l.z).distance_to(b[0]) < float(b[1]):
			return true
	return false


# ---------- Tương tác ----------

func foot_options(p: Vector3) -> Array:
	var out: Array = []
	if not built:
		return out
	var l := inv * p
	if absf(l.x) > 44.0 or l.z < -12.0 or l.z > DEPTH + 10.0:
		return out
	for a: Dictionary in acts:
		var d := l.distance_to(a["at"] as Vector3)
		if d > float(a["r"]):
			continue
		var cond: Callable = a.get("cond", Callable())
		if cond.is_valid() and not bool(cond.call()):
			continue
		out.append([d, float(a["r"]), {"type": "act", "text": tr(str(a["text"])), "call": a["fn"],
			"do": "ruong" if a.has("chest") else HandDeed.verb(str(a["text"])), "node": a.get("chest"), "pt": to_g(a["at"])}])
	return out


func _dialogue(title: String, lines: Array, done := Callable()) -> void:
	var hud: Node = world.get("hud")
	hud.call("show_dialogue", title, lines, done)


## Bia đá i (1..3): đọc đủ cả ba thì hiểu hết lệ của đền (thưởng nhỏ).
func read_stele(i: int) -> void:
	var texts := {
		1: ["«Năm Sóng Cả nuốt bờ, chín mươi nhà theo Vua Thạch Hải bỏ biển lên núi.»",
			"«Thuyền của vua kéo bằng con lăn gỗ qua ba con dốc, tới thung này thì không đi nữa. Người dựng đền quanh thuyền.»"],
		2: ["«Cửa Sóng có hai then. Then thứ nhất nằm trên cao, nơi chỉ người biết bám đá mới tới.»",
			"«Then thứ hai nằm dưới chân người lính đá gian Gió: người lính đứng đúng chỗ thì then mới nhả.»"],
		3: ["«Dưới chân ngươi là khoang thuyền. Xuống thì chỉ bước trên sóng. Trăng và gió không đỡ ai cả.»",
			"«Kẻ lấy của vua thì cửa trước không còn là của hắn. Thuyền nào cũng có lối thoát ở đuôi.»"],
	}
	_dialogue("Bia đá Đền Thuyền Đá", texts[i], func() -> void:
		var key := "dc:bia%d" % i
		if has(key):
			return
		mark(key)
		if has("dc:bia1") and has("dc:bia2") and has("dc:bia3"):
			Game.add_gold(300)
			Sfx.play("coin")
			Game.say(tr("Đã đọc đủ ba bia đá của đền. Kẹp giữa hai phiến bia cuối là một thẻ vàng mỏng: +%s vàng.") % HUD.fmt(300)))


## Nhật ký của người đi trước: trang 1 ở lán thợ săn, trang 2 bên bộ xương trên gác.
func read_note(i: int) -> void:
	var texts := {
		1: ["«Ngày thứ nhất. Thuê lán lão thợ săn. Mai lên đền. Cửa trong theo bia là hai then: một trên gác, một ở gian bên phải.»",
			"«Tường đông có chỗ sập. Vách ngoài gian bên phải phủ dây leo già, rễ to bằng cổ tay: leo được.»"],
		2: ["«Ngày thứ ba. Kéo được cần đá trên gác rồi, nghe tiếng then nhả dưới cửa. Còn then kia: phải đẩy tượng chiến binh đá trong gian Gió lên phiến đá lõm.»",
			"«Ngã từ lan can xuống, gãy chân. Viết cho ai tới sau: dưới hầm chỉ bước lên phiến khắc sóng. Lối ra ở sau đuôi thuyền, có vòng đồng.»"],
	}
	_dialogue("Nhật ký người đi trước", texts[i], func() -> void:
		hear_rumor()
		mark("dc:nk%d" % i))


func view_mural(i: int) -> void:
	if i == 1:
		Game.say(tr("Bích hoạ phủ kín vách: một con sóng cao hơn núi, dưới chân sóng là đoàn người kéo một con thuyền lên dốc."))
	else:
		Game.say(tr("Bích hoạ: ba người nối nhau bước trên những phiến đá khắc sóng. Hai kẻ giẫm lên trăng và gió đang rơi xuống, tên bay tua tủa."))
	mark("dc:tranh%d" % i)


func inspect_door() -> void:
	var up := tr("đã nhả") if has("dc:don_bay") else tr("còn cài")
	var down := tr("đã nhả") if has("dc:be_da") else tr("còn cài")
	Game.say(tr("Cửa Sóng: phiến đá nguyên khối khắc ba lớp sóng. Then trên %s, then dưới %s.") % [up, down])


## Thang gỗ trong chính điện (bọn đào bới dựng lên gác tây): leo như thang thường, tới đỉnh thì đu qua mép gác.
func climb_ladder(a: Vector3, b: Vector3, over: Vector3, up: bool, foot: Vector3, top: Vector3) -> void:
	var ch: PlayerCharacter = world.get("character")
	# Bậc thang y như temple_build.gd: 13 bậc, bậc i ở (i + 0,6) / 13,5 quãng từ chân lên đầu thang.
	var f := to_g(foot)
	var t := to_g(top)
	var g := f.distance_to(t) / 13.5
	var ex := {"over": to_g(over), "ladder": {"foot": f, "up": (t - f).normalized(), "first": g * 0.6, "gap": g, "len": g * 12.7, "out": f - t,
		"rad": 0.025, "deep": 0.025, "ground": f.y, "top": to_g(b).y}}
	if up:
		ch.start_climb(to_g(a), to_g(b), "tower", false, ex)
	else:
		ch.climb_over_down(to_g(a), to_g(b), ex)


## Cần đá trên gác: nhả then trên.
func pull_lever() -> void:
	if has("dc:don_bay") or _busy:
		return
	var n: Node3D = parts.get("lever")
	if is_instance_valid(n):
		create_tween().tween_property(n, "rotation:x", 0.95, 0.9).set_trans(Tween.TRANS_SINE)
	Sfx.play("creak", to_g(Vector3(-6.0, GAL, 103.6)), 2.0)
	mark("dc:don_bay")
	Game.say(tr("Cần đá nghiến xuống. Dưới điện vọng lên tiếng then đồng trượt khỏi vách."))
	_check_door()


## Đẩy tượng chiến binh đá trong gian Gió một nấc về phía phiến đá lõm (ba nấc thì tới).
func push_statue() -> void:
	if has("dc:be_da") or _busy:
		return
	var n: Node3D = parts.get("statue")
	if not is_instance_valid(n):
		return
	_busy = true
	_pushes += 1
	var to_z := statue_z(_pushes)
	Sfx.play("creak", n.global_position, 0.0)
	var tw := create_tween()
	tw.tween_property(n, "position:z", to_z, 1.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_busy = false
		_place_statue(to_z)
		if _pushes >= 3:
			var plate: Node3D = parts.get("plate")
			if is_instance_valid(plate):
				plate.position.y -= 0.07
			Sfx.play("barrel", to_g(Vector3(22.0, DECK, 96.0)), 0.0, 0.6)
			mark("dc:be_da")
			Game.say(tr("Tượng chiến binh đá trượt vào phiến đá lõm. Phiến đá lún xuống, có tiếng then nhả sau vách."))
			_check_door())


static func statue_z(pushes: int) -> float:
	return 87.0 + 3.0 * clampi(pushes, 0, 3)


## Cập nhật chỗ đứng đẩy tượng và chướng ngại của tượng sau khi tượng dời.
func _place_statue(z: float) -> void:
	dyn = [[0, 22.0, z, 0.85, 0.0, 0.0, DECK - 0.5, DECK + 3.0]]
	var a: Dictionary = parts.get("statue_act", {})
	if not a.is_empty():
		a["at"] = Vector3(22.0, DECK + 1.0, z - 1.3)


func _check_door() -> void:
	if has("dc:cua") or not has("dc:don_bay") or not has("dc:be_da"):
		return
	mark("dc:cua")
	_set_door("wave", false)
	Sfx.play("thunder", to_g(Vector3(0, DECK + 2.0, 105.6)), -6.0)
	Game.say(tr("Cả hai then đã nhả. Cửa Sóng rung lên rồi chìm dần xuống nền: hậu cung đã mở."))


## Mở một cửa đá (trượt theo move). instant = dựng lại khi đã mở sẵn từ trước.
func _set_door(key: String, instant: bool) -> void:
	var d: Dictionary = doors.get(key, {})
	if d.is_empty() or _open.has(key):
		return
	var n: Node3D = d["node"]
	var cs: CollisionShape3D = d["shape"]
	var to := n.position + (d["move"] as Vector3)
	if instant:
		n.position = to
		cs.disabled = true
		_open[key] = true
		return
	var tw := create_tween()
	tw.tween_property(n, "position", to, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		cs.disabled = true
		_open[key] = true)


## Rương trên Thuyền Đá: vàng, bùa (máu tối đa, giữ mãi), mảnh thuyền phó. Mở xong thì cả đền động.
func open_chest() -> void:
	if has("dc:bau"):
		return
	hear_rumor()
	mark("dc:bau")
	var g := int(CHEST_GOLD * (1.0 + Mates.bonus("loot")))
	Game.add_gold(g)
	Mates.add_shards(SHARD_MATE, SHARDS)
	Sfx.play("chest_open")
	Sfx.play("coin")
	if ChestAct.is_chest(parts.get("chest")):
		ChestAct.spring(parts["chest"], HandDeed.instant)
	var glow: Node3D = parts.get("chest_glow")
	if is_instance_valid(glow):
		glow.queue_free()
	world.call("apply_gear")
	Game.say(tr("Mở rương trên Thuyền Đá: +%s vàng, Bùa Thuyền Đá (máu tối đa +%d, giữ mãi) và %d mảnh thuyền phó %s.") % [HUD.fmt(g), int(HP_BONUS), SHARDS, tr(str(Mates.info(SHARD_MATE).get("name", "")))])
	Game.say(tr("Tiếng nắp rương vọng khắp hầm. Phía trên có tiếng chân chạy rầm rập: tìm lối thoát!"))
	_alarm()
	Game.save_game()


## Vòng đồng sau đuôi thuyền: mở vách kín và cửa hậu ở mặt tây nền đá.
func pull_ring() -> void:
	if has("dc:loi_sau"):
		return
	mark("dc:loi_sau")
	var n: Node3D = parts.get("ring")
	if is_instance_valid(n):
		create_tween().tween_property(n, "position:y", n.position.y - 0.25, 0.5)
	_set_door("secret", false)
	_set_door("postern", false)
	Sfx.play("creak", to_g(Vector3(-12.0, 1.0, 85.0)), 2.0)
	Game.say(tr("Vòng đồng kéo ra một sải xích. Một mảng vách sau đuôi thuyền trượt sang bên: có gió lùa từ phía tây."))


func take_loot(key: String, gold: int, say: String, map_piece := false) -> void:
	if has(key):
		return
	mark(key)
	Game.add_gold(gold)
	Sfx.play("coin")
	Game.say(tr(say) % HUD.fmt(gold))
	if map_piece:
		world.call("maybe_map_piece", 1.0)
	var n: Variant = parts.get(key)
	if ChestAct.is_chest(n):
		ChestAct.spring(n, HandDeed.instant)
	elif n is Node and is_instance_valid(n):
		(n as Node).queue_free()


# ---------- Quân địch ----------

func _garrison_tick(d: float) -> void:
	if has("dc:sach"):
		return
	if garrison.is_empty():
		if d < GARRISON_R:
			_spawn_garrison()
		return
	var alive := 0
	for f_v: Variant in garrison:
		if is_instance_valid(f_v) and (f_v as Fighter).alive:
			alive += 1
	if _boss != null and (not is_instance_valid(_boss) or not _boss.alive):
		_boss = null
		if not has("dc:chi_huy"):
			mark("dc:chi_huy")
			Game.say(tr("Tên chỉ huy gục xuống. Trong áo hắn có mảnh giấy vẽ vội: một cái cần trên gác, một pho tượng và một phiến đá lõm."))
	if alive == 0:
		mark("dc:sach")
		garrison = []
		Game.say(tr("Toán quân chiếm đền đã bị dọn sạch. Đền Thuyền Đá yên ắng trở lại."))


func _spawn_garrison() -> void:
	var navy := foe() == "navy"
	var rng := RandomNumberGenerator.new()
	rng.seed = 4177
	for e: Array in GARRISON:
		var y := DECK if int(e[2]) == 1 else 0.0
		var boss := int(e[5]) == 2
		var outfit := HumanOutfit.quan("", "si_quan" if boss else "linh") if navy else ("pirate_captain" if boss else "pirate")
		var f := Fighter.spawn(world, world, to_g(Vector3(float(e[0]), y, float(e[1]))), "enemy", outfit)
		if navy:
			f.display_name = tr("Đại uý hải quân") if boss else tr("Lính hải quân")
		else:
			f.display_name = tr("Thủ lĩnh toán đào bới") if boss else tr("Hải tặc đào bới")
		f.hp = 190.0 if boss else 85.0
		f.max_hp = f.hp
		f.damage = 18.0 if boss else 14.0
		f.loot = 320 if boss else rng.randi_range(30, 60)
		f.has_pistol = boss or navy or rng.randf() < 0.3
		f.job = str(e[3])
		f.rotation.y = yaw + float(e[4])
		if f.job == "patrol":
			var o: Array = e[6]
			f.points = [f.position, to_g(Vector3(float(o[0]), y, float(o[1])))]
		garrison.append(f)
		if boss:
			_boss = f
	_reinforced = false


func _clear_garrison() -> void:
	var cb: Array = world.get("combatants")
	for f_v: Variant in garrison:
		if is_instance_valid(f_v):
			cb.erase(f_v)
			(f_v as Node).queue_free()
	garrison = []
	_boss = null


## Lấy báu vật xong: quân còn sống chạy về chính điện, thêm một tốp tiếp viện từ cổng vào.
func _alarm() -> void:
	var at := to_g(Vector3(0, DECK, 100.0))
	for f_v: Variant in garrison:
		if is_instance_valid(f_v) and (f_v as Fighter).alive:
			(f_v as Fighter).lure(at, true)
	if _reinforced or has("dc:sach"):
		return
	_reinforced = true
	var navy := foe() == "navy"
	for i in 3:
		var f := Fighter.spawn(world, world, to_g(Vector3(-2.0 + i * 2.0, 0, -7.0 - i)), "enemy", "guard" if navy else "pirate")
		f.display_name = tr("Lính hải quân") if navy else tr("Hải tặc đào bới")
		f.hp = 85.0
		f.max_hp = f.hp
		f.loot = 40
		f.has_pistol = navy
		f.home = to_g(Vector3(-4.0 + i * 4.0, 0, 46.0))
		f.lure(to_g(Vector3(-3.0 + i * 3.0, 0, 50.0)), true)
		garrison.append(f)


# ---------- Hải đồ ----------

func draw_map(ci: CanvasItem, c: Vector2, origin: Vector2, scale_m: float, rad: float, big: bool) -> void:
	if not has("dc:tin") and not has("dc:toi"):
		return
	var v := (center - origin) / scale_m
	if absf(v.x) > rad - 8.0 or absf(v.y) > rad - 8.0:
		return
	var at := c + v
	var stone := Color(0.80, 0.78, 0.70)
	var edge := Color(0.22, 0.17, 0.12)
	# Hình đền bậc: ba bậc đá chồng lên nhau, gian thờ nhỏ trên đỉnh (đỏ khi đã tới nơi).
	ci.draw_rect(Rect2(at + Vector2(-8, 1), Vector2(16, 3)), stone)
	ci.draw_rect(Rect2(at + Vector2(-6, -2), Vector2(12, 3)), stone)
	ci.draw_rect(Rect2(at + Vector2(-4, -5), Vector2(8, 3)), stone)
	ci.draw_rect(Rect2(at + Vector2(-2, -8), Vector2(4, 3)), Color(0.62, 0.30, 0.23) if has("dc:toi") else stone)
	ci.draw_rect(Rect2(at + Vector2(-8, 1), Vector2(16, 3)), edge, false, 1.0)
	if big:
		var nm := tr("Đền Thuyền Đá") if has("dc:toi") else tr("Đền Thuyền Đá (tin đồn)")
		ci.call("_lbl", at + Vector2(-110, 8), nm, 220, 13, Color(0.92, 0.88, 0.74), 4)
