extends RefCounted
## Kịch bản GM_SCENE=noclip (23/12, luật "không gì xuyên qua gì"): đo chứ không nhìn mắt.
## 1) đồ đặt trên 9 tàu không chồng nhau; 2) vật trên đảo không chồng nhau; 3) người (sống / đã ngã) không
## lấn vào đồ, vào nhau, vào lan can, vào sàn; 4) bảng dáng nằm của LayBody còn khớp xương thật.
## GM_PART=dang,edge,ships,isles,life,battle để chạy một phần. Trận đổ bộ chạy đúng tốc độ thật (chạy nhanh gấp 3 thì
## mỗi bước người lao đi 20 cm, đo ra toàn va chạm lúc chơi không có); GM_SEC = số giây mỗi trận.
## In số vi phạm theo loại rồi "NOCLIP OK" / "NOCLIP FAIL [...]".

const BODY_R := 0.22          # nửa bề ngang thân người
const TOL := 0.08             # lấn chừng này thì bỏ qua
const JOINED := ["quay", "city_wall", "city_tower", "gatehouse", "low_wall", "old_wall", "wall",
	"fort", "fort_tower", "gate", "gate_pier", "palisade"]   # tường, tháp pháo, cổng, trụ cổng, rào cọc của đồn ghép liền nhau
const HOLLOW := {"vo_tau": ["do_trong_tau", "cot_buom_cut"]}      # vỏ tàu mắc cạn rỗng ruột: đồ trong khoang, cột buồm xuyên boong là đúng
const SAME := 0.35            # hai người sống: tâm gần hơn là lấn vào nhau

var world: Node
var bad: Array = []
var count := {}               # loại -> số lần
var worst := {}               # loại -> [độ lấn, mô tả]
var total_samples := 0
var _seen := {}               # xác nằm yên một chỗ: mỗi xác (mỗi cặp) chỉ đếm một lần một trận


static func run(w: Node) -> void:
	var t = new()
	t.world = w
	await t._run()


func _hit(kind: String, depth: float, info: String, once := "") -> void:
	if once != "" and _seen.has(kind + once):
		return
	_seen[kind + once] = true
	count[kind] = int(count.get(kind, 0)) + 1
	if not worst.has(kind) or depth > float(worst[kind][0]):
		worst[kind] = [depth, info]


func _report(title: String, limit: Dictionary = {}) -> void:
	var keys := count.keys()
	keys.sort()
	for k: String in keys:
		print("NOCLIP %s | %s = %d (sâu nhất %.2f m: %s)" % [title, k, count[k], worst[k][0], worst[k][1]])   # no-tr
		if int(count[k]) > int(limit.get(k, 0)):
			bad.append(title + ":" + k)
	print("NOCLIP %s | tổng %d, mẫu %d" % [title, keys.reduce(func(a: int, k: String) -> int: return a + int(count[k]), 0), total_samples])   # no-tr
	count = {}
	worst = {}
	total_samples = 0


func _few(n: int) -> Dictionary:
	var out := {}
	for k: String in count:
		out[k] = n
	return out


func _wait(sec: float) -> void:
	await world.get_tree().create_timer(sec).timeout


func _run() -> void:
	var parts := OS.get_environment("GM_PART")
	var on := func(n: String) -> bool: return parts == "" or parts.split(",").has(n)
	world._general_t = 1e9
	world._spawn_t = 1e9
	world.hide_below = false
	await _wait(0.5)
	if on.call("dang"):
		await _poses()
	if on.call("edge"):
		_edges()
	if on.call("ships"):
		_ships()
	if on.call("isles"):
		_isles()
	if on.call("life"):
		for id: String in _ids():
			await _life(id)
	if on.call("battle"):
		for id: String in _ids("song_bac,than_phong,long_vuong"):
			await _battle(id)
	print("NOCLIP OK" if bad.is_empty() else "NOCLIP FAIL " + str(bad))


func _ids(dflt := "hai_yen,than_phong,long_vuong") -> PackedStringArray:
	var s := OS.get_environment("GM_SHIPS")
	return (s if s != "" else dflt).split(",")


# ---------- Đồ trên tàu ----------

## Mọi vật đặc của một con tàu: {n, l, lo, hi}.
static func solids(s: Ship) -> Array:
	var out: Array = (s.built.get("footprints", []) as Array).filter(func(a: Dictionary) -> bool: return not str(a.n).begins_with("cuon_day"))
	var p: Dictionary = s.prof
	for m: Dictionary in s.mast_list:
		var r := float(m.r)
		var z := float(m.z)
		for l in int(p.n) + 1:
			var y: float = float(m.deck) if l == 0 else ShipLayout.level_y(p, l)
			if l > 0 and (z < ShipLayout.level_range(p, l).x or z > ShipLayout.level_range(p, l).y):
				continue
			out.append({"n": "cot_buom", "l": l, "lo": Vector3(-r, y, z - r), "hi": Vector3(r, y + 2.4, z + r)})
	return out


## Đi về phía mép boong nâng (mũi / lầu lái) từ cả hai phía: không được lọt qua lan can mà rơi (chỉ đổi tầng ở cầu thang).
func _edges() -> void:
	for spec: Dictionary in Game.SHIPS:
		var s := Ship.new()
		world.add_child(s)
		s.setup(spec, "player")
		var p: Dictionary = s.prof
		var hold: Array = s.built.get("obstacles_hold", [])
		for t: float in [float(p.fe), float(p.qs)]:
			if t <= 0.0 or t >= 1.0:
				continue
			var zb := ShipLayout.z_of(p, t)
			var half := ShipLayout.deck_half_width(p, zb) - 0.3
			for side: float in [-1.0, 1.0]:
				var x := -half
				while x <= half:
					var z := zb + side * 1.2
					var at := Vector3(x, ShipLayout.floor_y(p, x, z), z)
					total_samples += 1
					for k in 30:
						var np := ShipLayout.walk(p, s.obstacles, hold, at, Vector2(0, -side * 0.08), true)
						if absf(np.y - at.y) > ShipLayout.STEP_MAX and ShipLayout.stair_at(p, at).is_empty() and ShipLayout.stair_at(p, np).is_empty():
							_hit("rơi qua lan can", absf(np.y - at.y), "%s x=%.2f z=%.2f" % [spec.id, x, at.z])   # no-tr
							break
						at = np
					x += 0.2
		s.queue_free()
	_report("mép boong")   # no-tr


func _ships() -> void:
	for spec: Dictionary in Game.SHIPS:
		var s := Ship.new()
		world.add_child(s)
		s.setup(spec, "player")
		UpgradeProps.mount(s, 2, 2)
		Swivel.mount_all(s)
		var all := solids(s)
		total_samples += all.size()
		for i in all.size():
			var a: Dictionary = all[i]
			for j in range(i + 1, all.size()):
				var b: Dictionary = all[j]
				if int(a.l) != int(b.l) or str(a.n) == str(b.n) and str(a.n) in ["tay_vin", "go_ham_ben", "mieng_ham"]:
					continue
				if str(a.n).begins_with("xuong") and str(a.n).get_slice("_", 0) == str(b.n).get_slice("_", 0):
					continue            # ba hộp của cùng một chiếc xuồng gối lên nhau
				var pair := [_kind(a), _kind(b)]
				pair.sort()
				if pair in [["go_ham_ben", "go_ham_cuoi"], ["go_ham_ben", "mieng_ham"], ["go_ham_cuoi", "mieng_ham"], ["gia_day_ben", "gia_day_sau"], ["gia_day_ben", "gia_day_ben"],
						# Mối ghép có chủ ý ở trạm xá: chai bày trong tủ thuốc, vách dọc ghép vào cột buồm và vách trước.
						["bottle", "tu_thuoc"], ["cot_buom", "vach_yte_doc"], ["vach_yte_doc", "vach_yte_giua"]]:
					continue
				var o := Vector3(minf(a.hi.x, b.hi.x) - maxf(a.lo.x, b.lo.x), minf(a.hi.y, b.hi.y) - maxf(a.lo.y, b.lo.y),
						minf(a.hi.z, b.hi.z) - maxf(a.lo.z, b.lo.z))
				if o.x > 0.05 and o.y > 0.05 and o.z > 0.05:
					_hit("%s: %s x %s" % [spec.id, pair[0], pair[1]], minf(o.x, o.z), "%s@%s / %s@%s" % [a.n, (a.lo + a.hi) * 0.5, b.n, (b.lo + b.hi) * 0.5])
		# Trạm thuỷ thủ: từ chỗ đứng phải bước ra được bằng bước chân một khung hình (2,5 cm), không thì đứng chôn chân cả đời.
		var hold: Array = s.built.get("obstacles_hold", [])
		for st: Dictionary in Crew.stations(s):
			if int(st.level) < 0:
				continue
			total_samples += 1
			var at: Vector3 = st.pos
			var free := false
			for k in 8:
				var np := ShipLayout.walk(s.prof, s.obstacles, hold, at, Vector2.from_angle(TAU * k / 8.0) * 0.025, true)
				free = free or Vector2(np.x - at.x, np.z - at.z).length() > 0.012
			if not free:
				_hit("%s: trạm %s chôn chân" % [spec.id, st.kind], 0.0, str(at))    # no-tr
		s.queue_free()
	_report("tàu")   # no-tr


static func _kind(a: Dictionary) -> String:
	var n := str(a.n)
	return "phao" if n.begins_with("phao") else n


# ---------- Vật trên đảo ----------

## Độ lấn của hai hình chiếu khối [0, x, z, r, tag] / [1, x, z, hx, hz, yaw, tag] (SAT cho hộp).
static func _ob_depth(a: Array, b: Array) -> float:
	if int(a[0]) == 0:
		return Island._ob_push(b, Vector2(a[1], a[2]), float(a[3])).length()
	if int(b[0]) == 0:
		return Island._ob_push(a, Vector2(b[1], b[2]), float(b[3])).length()
	var d := Vector2(float(b[1]) - float(a[1]), float(b[2]) - float(a[2]))
	var best := 1e9
	for box: Array in [a, b]:
		var ax := Vector2.from_angle(float(box[5]))
		for n: Vector2 in [ax, ax.orthogonal()]:
			var ra := _reach(a, n)
			var rb := _reach(b, n)
			best = minf(best, ra + rb - absf(d.dot(n)))
			if best <= 0.0:
				return 0.0
	return best


static func _reach(box: Array, n: Vector2) -> float:
	var ax := Vector2.from_angle(float(box[5]))
	return float(box[3]) * absf(n.dot(ax)) + float(box[4]) * absf(n.dot(ax.orthogonal()))


func _isles() -> void:
	# AF5: đảo lớn (scripts/big_isle.gd) dựng nhà cửa và rừng muộn, khi tàu tới gần: dựng hết ngay để đo.
	for isl0: Island in world.get("islands"):
		if isl0.has_method("build_all_for_test"):
			isl0.call("build_all_for_test")
	for isl: Island in world.get("islands"):
		var obs: Array = isl.obstacles
		var grid := {}
		for i in obs.size():
			var c := Vector2i(floori(float(obs[i][1]) / 12.0), floori(float(obs[i][2]) / 12.0))
			if not grid.has(c):
				grid[c] = []
			(grid[c] as Array).append(i)
		total_samples += obs.size()
		for i in obs.size():
			var a: Array = obs[i]
			var c := Vector2i(floori(float(a[1]) / 12.0), floori(float(a[2]) / 12.0))
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for j: int in grid.get(c + Vector2i(dx, dz), []):
						if j <= i:
							continue
						var b: Array = obs[j]
						var ta := str(a[a.size() - 1])
						var tb := str(b[b.size() - 1])
						if ta == tb or ta == "" or tb == "":
							continue
						# Đoạn tường / tháp / cổng cố ý ghép vào nhau; hàng trên kè đứng trên khối kè.
						var na := ta.get_slice("#", 0)
						var nb := tb.get_slice("#", 0)
						if na in JOINED and nb in JOINED or na == "cargo" and nb == "quay" or nb == "cargo" and na == "quay":
							continue
						if nb in HOLLOW.get(na, []) or na in HOLLOW.get(nb, []):
							continue
						var dep := _ob_depth(a, b)
						if dep > 0.25:
							var pair := [ta.get_slice("#", 0), tb.get_slice("#", 0)]
							pair.sort()
							_hit("%s x %s" % pair, dep, "%s %s %s @%.0f,%.0f" % [isl.def.get("id", isl.name), ta, tb, a[1], a[2]])
	_report("đảo")   # no-tr
	# Người đứng yên trên đảo / trong phố không được đứng lẫn vào khối.
	for isl2: Island in world.get("islands"):
		for n: Node3D in isl2.npcs:
			total_samples += 1
			if world.get("halls").inn.keeps(n):
				continue       # chủ quán rượu đứng trong nhà (AN4): GM_SCENE=quan xét riêng
			var dep2 := isl2.obstacle_depth(n.global_position.x, n.global_position.z, BODY_R)
			if dep2 > TOL and absf(n.global_position.y - isl2.ground_y(n.global_position.x, n.global_position.z)) < 0.8:
				_hit("dân đứng trong khối", dep2, "%s %s %s %s" % [isl2.def.get("id", ""), str(n.get("display_name")), n.position, isl2.obstacles.filter(func(o: Array) -> bool: return Island._ob_push(o, Vector2(n.global_position.x - isl2.position.x, n.global_position.z - isl2.position.z), BODY_R).length() > TOL).map(func(o: Array) -> String: return str(o[o.size() - 1]))])   # no-tr
	_report("dân")   # no-tr
	# Cầu tàu: tàu đậu không chạm cầu.
	for isl3: Island in world.get("islands"):
		if not isl3.has_port:
			continue
		for spec: Dictionary in Game.SHIPS:
			var half := float(ShipBuilder.profile(spec).B) * 0.5 + 0.3
			var at: Vector3 = (world.call("berth", isl3, float(spec["beam"]) * 0.5) as Transform3D).origin
			var gap := Vector2(at.x - isl3.pier_end.x, at.z - isl3.pier_end.z).length() - 2.0
			total_samples += 1
			if half > gap:
				_hit("tàu đậu lấn cầu tàu", half - gap, "%s %s" % [isl3.def.get("id", ""), spec.id])   # no-tr
	_report("cầu tàu")   # no-tr


# ---------- Người trên tàu ----------

static func _rect_pen(at: Vector3, r: float, a: Dictionary) -> float:
	var q := Vector2(clampf(at.x, a.lo.x, a.hi.x), clampf(at.z, a.lo.z, a.hi.z))
	var off := Vector2(at.x, at.z) - q
	if off.length() > 0.001:
		return r - off.length()
	return r + minf(minf(at.x - a.lo.x, a.hi.x - at.x), minf(at.z - a.lo.z, a.hi.z - at.z))


## Một người đang đứng (chân ở at, cục bộ tàu s).
func _standing(s: Ship, all: Array, at: Vector3, who: String) -> void:
	var p: Dictionary = s.prof
	var lv := ShipLayout.deck_of(p, at)
	total_samples += 1
	for a: Dictionary in all:
		if int(a.l) != lv or a.hi.y < at.y + 0.25 or a.lo.y > at.y + 1.5:
			continue
		if str(a.n) in ["go_ham_ben", "go_ham_cuoi", "mieng_ham"] and not ShipLayout.stair_at(p, at).is_empty():
			continue
		# Vật thấp ngang ống chân (gờ miệng hầm): chỉ đo theo bề ngang đôi chân.
		var pen := _rect_pen(at, BODY_R if a.hi.y > at.y + 0.55 else 0.12, a)
		if str(a.n) == "cot_buom":      # cột tròn: góc của hộp bao là khoảng trống
			var mid: Vector3 = (a.lo + a.hi) * 0.5
			pen = minf(pen, (a.hi.x - a.lo.x) * 0.5 + BODY_R - Vector2(at.x - mid.x, at.z - mid.z).length())
		if pen > TOL:
			_hit("người lấn %s" % _kind(a), pen, "%s %s ở %s" % [s.spec.id, who, at.snappedf(0.01)])   # no-tr
	if lv == 0 and not ShipLayout.in_cabin(p, at):
		var over := absf(at.x) + BODY_R - (ShipLayout.deck_half_width(p, at.z) + 0.35)
		if over > TOL:
			_hit("người lấn lan can mạn", over, "%s %s ở %s" % [s.spec.id, who, at.snappedf(0.01)])   # no-tr
		var fy := ShipLayout.floor_y(p, at.x, at.z)
		if ShipLayout.stair_at(p, at).is_empty() and (at.y < fy - 0.2 or at.y > fy + 0.6):
			_hit("người lệch mặt sàn", absf(at.y - fy), "%s %s ở %s sàn %.2f" % [s.spec.id, who, at.snappedf(0.01), fy])   # no-tr


const BONES := {"head": 0.12, "spine.003": 0.16, "hips": 0.16, "hand.L": 0.05, "hand.R": 0.05, "shin.L": 0.08, "shin.R": 0.08, "foot.L": 0.07, "foot.R": 0.07}


## Các điểm trên thân (cục bộ tàu s): [{p, r, n}].
static func body_points(s: Ship, h: Human) -> Array:
	var sk := h.skeleton
	var out: Array = []
	for n: String in BONES:
		var i := sk.find_bone("DEF-" + n)
		if i < 0:
			continue
		var g := sk.global_transform * sk.get_bone_global_pose(i).origin
		out.append({"p": s.visual.to_local(g), "r": float(BONES[n]), "n": n})
	return out


func _lying(s: Ship, all: Array, f: Fighter) -> void:
	var p: Dictionary = s.prof
	total_samples += 1
	var lv := ShipLayout.deck_of(p, f.position)
	var seen := {}
	for q: Dictionary in body_points(s, f.human):
		var at: Vector3 = q.p
		var r: float = q.r
		for a: Dictionary in all:
			if int(a.l) != lv or a.hi.y < at.y - r or a.lo.y > at.y + r:
				continue
			var pen := _rect_pen(at, r, a)
			if pen > TOL:
				var k := "xác lấn %s" % _kind(a)   # no-tr
				if pen > float(seen.get(k, 0.0)):
					seen[k] = pen
		if lv == 0:
			var over := absf(at.x) + r - (ShipLayout.deck_half_width(p, at.z) + 0.35)
			if over > TOL:
				seen["xác lấn lan can mạn"] = maxf(over, float(seen.get("xác lấn lan can mạn", 0.0)))   # no-tr
			var sunk := ShipLayout.floor_y(p, at.x, at.z) - (at.y - r)
			if sunk > 0.14 and ShipLayout.stair_at(p, at).is_empty():
				seen["xác lún sàn / bậc"] = maxf(sunk, float(seen.get("xác lún sàn / bậc", 0.0)))   # no-tr
	for k: String in seen:
		_hit(k, seen[k], "%s ở %s yaw %.2f điểm %.2f" % [s.spec.id, f.position.snappedf(0.01), f.rotation.y, float(f.get_meta("lay_score", -1.0))], str(f.get_instance_id()))   # no-tr


const POSE_BONES := ["head", "spine.003", "hips", "shin.L", "shin.R", "foot.L", "foot.R", "hand.L", "hand.R"]   # thứ tự của LayBody


## Bảng dáng nằm của LayBody có còn khớp xương thật không (đổi thân người, đổi hoạt cảnh là lệch, 28/12).
func _poses() -> void:
	await world._b2_reset("than_phong")
	var some: Array = []
	for f: Fighter in world.player_ship.crew:
		if f.alive and f.trav.is_empty() and not f.is_sick() and str(f.station.get("kind", "")) != "top" and some.size() < 10:
			some.append(f)
	for f: Fighter in some:
		f.knock_down()
	await _wait(Fighter.KNOCK_T - 0.04)
	_pose_diff("hất ngã", some, LayBody.DOWN)   # no-tr
	await _wait(Fighter.GETUP_T + 0.6)
	for f: Fighter in some:
		f.hurt(99999.0, null, "sword")
	await _wait(2.4)
	_pose_diff("chết", some, LayBody.DEAD)   # no-tr
	_report("dáng nằm")   # no-tr


func _pose_diff(title: String, who: Array, table: Array) -> void:
	for i in POSE_BONES.size():
		var sum := Vector3.ZERO
		var n := 0
		for f: Fighter in who:
			for q: Dictionary in body_points(f.ship, f.human):
				if str(q.n) == POSE_BONES[i]:
					sum += Basis(Vector3.UP, f.rotation.y).inverse() * ((q.p as Vector3) - f.position)
					n += 1
		total_samples += n
		var real := sum / maxi(n, 1)
		var off := real.distance_to(table[i][0])
		if OS.get_environment("GM_DANG") != "":
			print("DANG ", title, " ", POSE_BONES[i], " thật ", real.snappedf(0.01), " bảng ", table[i][0])   # no-tr
		if n == 0 or off > 0.05:
			_hit("bảng %s lệch khớp %s" % [title, POSE_BONES[i]], off, "thật %s, bảng %s" % [real.snappedf(0.01), table[i][0]])   # no-tr


## Khoảng cách hai đoạn thân (đầu-hông-chân) của hai xác.
static func _corpse_dist(a: Array, b: Array) -> float:
	var best := 1e9
	for q: Dictionary in a:
		for w: Dictionary in b:
			var d: Vector3 = q.p - w.p
			best = minf(best, d.length() - float(q.r) - float(w.r))
	return best


func _sample(ships: Array, solid: Array) -> void:
	for k in ships.size():
		if not is_instance_valid(ships[k]):
			continue
		var s: Ship = ships[k]
		var live: Array = []
		var dead: Array = []
		for c_v: Variant in world.get("combatants"):
			if not is_instance_valid(c_v) or not (c_v is Fighter):
				continue
			var f: Fighter = c_v
			if f.ship != s or not f.visible or not f.human.visible or not f.trav.is_empty() or str(f.station.get("kind", "")) == "top":
				continue
			if f.alive and f.has_meta("lay"):
				continue
			if not f.alive:
				if f._dead_t > 1.6:
					dead.append(f)
				continue
			# Người đang ngồi trên ghế / nằm võng thì không tính theo dáng đứng.
			if str(f.spot.get("act", "")) in ["eat", "sit", "sleep"] and f.spot.has("seat") and f.position.distance_to(f.spot.seat) < 0.6:
				continue
			if f._nap >= 0.0 or not f._lay_to.is_empty():
				continue       # đang leo lên / nằm / bước xuống võng (AT1.7)
			live.append(f)
		var ch: PlayerCharacter = world.get("character")
		for f2: Fighter in live:
			_standing(s, solid[k], f2.position, f2.team + " " + f2.job + " " + str(f2.station.get("kind", "")))
			if f2._stagger > 0.0:
				continue
		var pos: Array = live.map(func(f: Fighter) -> Vector3: return f.position)
		if ch.active and ch.alive and ch.ship == s and (ch.level == "deck" or ch.level == "hold") and ch._hop_t < 0.0:
			_standing(s, solid[k], ch.local, "người chơi")   # no-tr
			pos.append(ch.local)
		for i in pos.size():
			for j in range(i + 1, pos.size()):
				var a: Vector3 = pos[i]
				var b: Vector3 = pos[j]
				var d := Vector2(a.x - b.x, a.z - b.z).length()
				if d < SAME and absf(a.y - b.y) < 1.2:
					var tag := func(n: int) -> String:
						if n >= live.size():
							return "người chơi"   # no-tr
						var f3: Fighter = live[n]
						return "%s/%s/%s spot=%s route=%d" % [f3.team, f3.job, f3.station.get("kind", ""), f3.spot.get("act", ""), f3.route.size()]   # no-tr
					_hit("người sống lấn nhau", SAME - d, "%s %s [%s] [%s]" % [s.spec.id, a.snappedf(0.01), tag.call(i), tag.call(j)])   # no-tr
		var pts: Array = dead.map(func(f: Fighter) -> Array: return body_points(s, f.human))
		for i in dead.size():
			_lying(s, solid[k], dead[i])
			for j in range(i + 1, dead.size()):
				if (dead[i] as Fighter).position.distance_to((dead[j] as Fighter).position) > 3.5:
					continue
				var dd := _corpse_dist(pts[i], pts[j])
				if dd < -0.08:
					_hit("xác chồng xác", -dd, "%s %s" % [s.spec.id, (dead[i] as Fighter).position.snappedf(0.01)], "%d %d" % [dead[i].get_instance_id(), dead[j].get_instance_id()])   # no-tr
			for f3: Fighter in live:
				for q: Dictionary in pts[i]:
					var at: Vector3 = q.p
					if at.y < f3.position.y - 0.2 or at.y > f3.position.y + 0.5:
						continue
					var d2 := Vector2(at.x - f3.position.x, at.z - f3.position.z).length()
					if d2 < 0.16:
						_hit("người sống giẫm xuyên xác", 0.16 - d2, "%s %s" % [s.spec.id, at.snappedf(0.01)])   # no-tr
						break


## Thuỷ thủ sinh hoạt lúc biển yên, đúng tốc độ thật (nhanh gấp 4 thì mỗi bước chạy gần 30 cm).
func _life(id: String) -> void:
	await world._b2_reset(id)
	var s: Ship = world.player_ship
	var solid := [solids(s)]
	world._enter_deck(ShipLayout.gangway(s.prof, 1.0), 0.0)
	world.character.hp = 99999.0
	for i in 150:
		if i == 80:
			s.alarm = true
		await _wait(0.4)
		_sample([s], solid)
	_report("sinh hoạt " + id)   # no-tr


## Trận đổ bộ: tung hết các đợt, hai bên đánh nhau, đo cả người sống lẫn xác.
func _battle(id: String) -> void:
	seed(int(OS.get_environment("GM_SEED")) + 7)
	_seen = {}
	await world._b2_reset(id)
	var e: Ship = await world._b2_foe(Game.ship_index(id))
	world._start_boarding(e)
	var ch: PlayerCharacter = world.character
	ch.hp = 99999.0
	ch.max_hp = 99999.0
	(world._boarding["battle"] as BoardBattle).release_all()
	var ships := [world.player_ship, e]
	var nhip: Node = (load("res://tools/nhip_do.gd") as GDScript).call("start", world)
	var solid := [solids(world.player_ship), solids(e)]
	var i := 0
	var cap := int(OS.get_environment("GM_SEC")) * 2 if OS.get_environment("GM_SEC") != "" else 80
	while i < cap and not world._boarding.is_empty():
		await _wait(0.5)
		i += 1
		if i % 2 == 0:
			_sample(ships, solid)
	await _wait(2.0)
	var n := 0
	for c_v: Variant in world.get("combatants"):
		if is_instance_valid(c_v) and c_v is Fighter and not (c_v as Fighter).alive:
			n += 1
	print("THOI trận ", id, " ", nhip.call("report"))   # no-tr
	print("NOCLIP trận ", id, " xác=", n, " giây=", i / 2)   # no-tr
	if is_instance_valid(e):
		# Đếm riêng lúc kết thúc: mỗi xác một lần.
		var keep := [count.duplicate(), worst.duplicate(true), total_samples]
		count = {}
		worst = {}
		total_samples = 0
		_seen = {}
		for k in ships.size():
			for c_v: Variant in world.get("combatants"):
				if is_instance_valid(c_v) and c_v is Fighter and not (c_v as Fighter).alive and (c_v as Fighter).ship == ships[k]:
					_lying(ships[k], solid[k], c_v)
		_report("xác cuối trận " + id, _few(1))   # no-tr
		count = keep[0]
		worst = keep[1]
		total_samples = keep[2]
		await _shots(ships, id)
	# Trăm người chen nhau thì có lúc chạm thoáng: người lấn nhau, giẫm chân tay xác được tới 2% số mẫu (trước 28/12 là
	# 3-5%), lấn đồ 0,5%; xác thì đếm theo số xác, mỗi loại tới 3.
	var ok := _few(3)
	for k: String in count:
		if k.begins_with("người"):   # no-tr
			ok[k] = maxi(4, int(total_samples * (0.02 if k.begins_with("người sống") else 0.005)))   # no-tr
	_report("trận " + id, ok)   # no-tr


func _shots(ships: Array, id: String) -> void:
	if OS.get_environment("GM_SHOT") == "":
		return
	world.hud.visible = false
	for k in ships.size():
		var s: Ship = ships[k]
		var cam := Camera3D.new()
		s.visual.add_child(cam)
		cam.fov = 60.0
		var y: float = ShipBuilder.deck_y(s.prof, 0.5)
		var L: float = s.prof.L
		cam.position = Vector3(0, y + L * 0.42, ShipLayout.z_of(s.prof, 0.5) + L * 0.12)
		cam.look_at(s.visual.to_global(Vector3(0, y, ShipLayout.z_of(s.prof, 0.48))), -s.visual.global_basis.z)
		cam.make_current()
		for sail: Dictionary in s.built.sails:
			(sail.node as Node3D).visible = false
		await world._shot("%s_top%d" % [id, k])
		# Cận cảnh vài xác nằm: nhìn chếch từ trên xuống để thấy có lún vào đồ / boong không.
		var n := 0
		for c_v: Variant in world.get("combatants"):
			if n >= 3 or not is_instance_valid(c_v) or not (c_v is Fighter) or (c_v as Fighter).alive or (c_v as Fighter).ship != s:
				continue
			var f: Fighter = c_v
			var out := -signf(f.position.x) if absf(f.position.x) > 0.2 else 1.0
			cam.position = f.position + Vector3(out * 2.2, 2.4, 1.6)
			cam.look_at(s.visual.to_global(f.position), s.visual.global_basis.y)
			await world._shot("%s_xac%d_%d" % [id, k, n])
			n += 1
		cam.queue_free()
