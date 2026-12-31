class_name Wildlife
extends Node3D
## Thú hoang trên đảo (ROADMAP I5): sinh đàn quanh người chơi khi đang đi bộ trên đảo hoang, dọn khi đi xa;
## bắn / chém hạ được, [F] ở xác để lột da, lấy thịt; rắn cắn thì trúng độc; thịt để ăn hồi máu (phím X)
## hoặc nấu ở bếp tàu cho anh em (tăng nhuệ khí). Con thú: scripts/animal.gd.
##
## Số liệu (cân bằng):
##   Lợn rừng 90 máu, húc 14 (bị đánh / dồn sát 3,6 m thì húc lại), rơi 4–6 thịt, 2–3 da thú.
##   Nai 60 máu, thấy người ở 24 m là chạy (9 m/s), rơi 3–5 thịt, 2–4 da thú.
##   Dê núi 45 máu, ở sườn cao / dốc, rơi 2–3 thịt, 1–2 da thú.  Khỉ 25 máu, trong rừng, vô hại, không có gì để lấy.
##   Rắn độc 20 máu, nằm trong cỏ, lại gần 2,4 m thì cắn 6 + nọc 2,5 máu/giây trong 10 giây (nọc không giết, còn 1 máu).
##   Cá sấu 200 máu, ở bờ nước vài đảo, đớp 26, rơi 2–3 da cá sấu, 3–5 thịt.
##   Tuần lộc 80 máu, chạy như nai. Sói 55 máu, đi đàn 2–3, thấy người trong 19 m là lao tới cắn 11. Gấu trắng 260 máu, tát 30.
##   Cáo 22 máu, thỏ 12 máu, nhát; ở vùng tuyết thì lông trắng.
##   Ăn 1 thịt: +30 máu (chờ 4 giây). Nấu ở bếp: 1 thịt cho mỗi 5 thuỷ thủ (ít nhất 2), +20 nhuệ khí.

const CAP := 12                  # số thú sống tối đa quanh người chơi
const KIND_CAP := {"ran": 3, "sau": 1, "khi": 5, "soi": 3, "gau": 1, "tho": 4, "cao": 2}
const Snow := preload("res://scripts/snowfall.gd")
const NORTH_Z := -6500.0         # từ đây lên phía bắc trời lạnh: không khỉ, rắn, cá sấu
const SPAWN_MIN := 38.0
const SPAWN_MAX := 78.0
const DESPAWN := 135.0
const SPAWN_CD := 2.2
const ANIM_NEAR := 60.0          # xa hơn: dừng hoạt cảnh, cập nhật thưa
const SHOW_R := 170.0
const SHADOW_R := 35.0
const EAT_HEAL := 30.0
const EAT_CD := 4.0
const COOK_GAIN := 20.0
const POISON_DPS := 2.5
## Đảo có cá sấu (bờ nước, cửa sông).
const CROC_ISLANDS := ["suong_mu", "rung_thieng", "ca_voi"]

var world: Node
var animals: Array = []
var poison_t := 0.0              # còn bao lâu hết nọc rắn
var kills := 0
var enabled := true              # kịch bản đo hiệu năng tắt đi để so sánh
var ship_obs: Array = []         # hộp thân tàu gần đây [1, x, z, nửa ngang, nửa dọc, góc] (toàn cục)
var collide_us := 0.0            # riêng phần chống xuyên vật thể (micro giây / khung, trung bình trượt)
var cost_us := 0.0               # thời gian xử lý mỗi khung (micro giây, trung bình trượt) — kịch bản thử đọc

var _spawn_t := 0.0
var _herd_seq := 0
var _frame := 0
var _eat_t := 0.0
var _poison_acc := 0.0
var _rng := RandomNumberGenerator.new()


func setup(w: Node) -> void:
	world = w
	_rng.randomize()


## Đảo có thú không: đảo hoang và đảo cảng (ngoài thị trấn); không rạn đá, núi lửa, đồn lính, căn cứ.
static func eligible(isl: Island) -> bool:
	return isl != null and not (isl.biome in ["reef", "volcano", "fort", "home"])


## Đất tại p (toàn cục) có cho loài kind đứng không.
func ground_ok(isl: Island, p: Vector3, kind: String) -> bool:
	var lx := p.x - isl.position.x
	var lz := p.z - isl.position.z
	if isl.shape_q(lx, lz) > 1.14:
		return false
	var h := isl.ground_y(p.x, p.z)
	if kind == "sau":
		if h < -0.5 or h > 5.0:
			return false
	elif h < 0.7:
		return false
	var l2 := Vector2(lx, lz)
	if isl.has_port and l2.distance_to(isl.town_center) < Island.TOWN_R + 30.0:
		return false
	if isl is BigIsle and (isl as BigIsle).settled(lx, lz):      # AF5: chợ, xóm, làng trên đảo lớn nằm xa thị trấn cảng
		return false
	# Xóm, sân nhà, chỗ làm trên đảo (isle_sites.gd): thú rừng không vào chỗ có người ở.
	for sid: String in IsleSites.spots:
		var sp: Dictionary = IsleSites.spots[sid]
		if is_same(sp.get("isle"), isl) and not (sp.get("people", []) as Array).is_empty() and l2.distance_to(sp["c"]) < float(sp["r"]) + 10.0:
			return false
	for c: Dictionary in isl.camps:
		var cp: Vector3 = c["pos"]
		if Vector2(p.x - cp.x, p.z - cp.z).length() < float(c.get("radius", 13.0)) + 8.0:
			return false
	var slope := maxf(absf(isl.ground_y(p.x + 1.5, p.z) - h), absf(isl.ground_y(p.x, p.z + 1.5) - h)) / 1.5
	return slope < (1.3 if kind == "de" else 0.75)


func _process(delta: float) -> void:
	if world == null:
		return
	var t0 := Time.get_ticks_usec()
	_frame += 1
	_eat_t = maxf(0.0, _eat_t - delta)
	_update_poison(delta)
	animals = animals.filter(func(a: Variant) -> bool: return is_instance_valid(a))
	var ch: PlayerCharacter = world.get("character")
	var focus: Vector3 = world.call("focus_position")
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 0.5
		_despawn(focus)
		if enabled:
			_try_spawn(ch)
	if _frame % 10 == 0:
		_update_ship_obs(focus)
	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam != null else focus
	var on_land := ch != null and ch.active and ch.ship == null
	for a_v in animals:
		if not is_instance_valid(a_v):
			continue
		var a: Animal = a_v
		var d := a.global_position.distance_to(cp)
		var show := d < SHOW_R
		if a.visible != show:
			a.visible = show
		var sh := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(Animal.KINDS[a.kind]["shadow"]) and d < SHADOW_R else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mi: MeshInstance3D = a.get("_mesh")
		if mi.cast_shadow != sh:
			mi.cast_shadow = sh
		a.far = d > ANIM_NEAR
		# Ở xa: cập nhật một khung mỗi 4 (gộp thời gian), không hoạt cảnh.
		var acc := float(a.get_meta("acc", 0.0)) + delta
		if a.far and (_frame + a.get_instance_id()) % 4 != 0:
			a.set_meta("acc", acc)
			continue
		a.set_meta("acc", 0.0)
		a.tick(acc, ch if on_land else null)
	_separate(ch if on_land else null)
	cost_us = lerpf(cost_us, float(Time.get_ticks_usec() - t0), 0.05)
	collide_us = lerpf(collide_us, float(Animal.resolve_us), 0.05)
	Animal.resolve_us = 0


## Thú không chồng lên nhau (xét từng cặp vòng thân của hai con ở gần), không lấn vào người chơi.
## Đẩy bằng nudge nên không bao giờ đẩy một con vào vật thể.
func _separate(ch: PlayerCharacter) -> void:
	# Cộng dồn lực tách của mọi cặp, mỗi con chỉ xê dịch (và xét vật thể) một lần mỗi khung.
	var n := animals.size()
	var pushes: Array = []
	pushes.resize(n)
	pushes.fill(Vector3.ZERO)
	for i in n:
		var a: Animal = animals[i]
		if not is_instance_valid(a) or not a.alive or a.far:
			continue
		var ca: Array = a.body_circles()
		var ext_a := float(Animal.KINDS[a.kind]["half"]) * 1.4 + a.hit_radius()
		for j in range(i + 1, n):
			var b: Animal = animals[j]
			if not is_instance_valid(b) or not b.alive or b.far:
				continue
			var d0 := a.global_position - b.global_position
			d0.y = 0.0
			if d0.length() > ext_a + float(Animal.KINDS[b.kind]["half"]) * 1.4 + b.hit_radius():
				continue
			var push := Vector3.ZERO
			for c1: Array in ca:
				var p1 := a.global_position + a.facing_dir() * float(c1[0])
				for c2: Array in b.body_circles():
					var p2 := b.global_position + b.facing_dir() * float(c2[0])
					var d := p1 - p2
					d.y = 0.0
					var need := float(c1[1]) + float(c2[1])
					var len := d.length()
					if len < need:
						push += (d / len if len > 0.001 else Vector3(1, 0, 0)) * (need - len)
			if push != Vector3.ZERO:
				pushes[i] += push * 0.5
				pushes[j] -= push * 0.5
		if ch != null:
			for c3: Array in ca:
				var p3 := a.global_position + a.facing_dir() * float(c3[0])
				var dp := p3 - ch.global_position
				dp.y = 0.0
				var need2 := float(c3[1]) + 0.4
				if dp.length() < need2 and dp.length() > 0.001:
					pushes[i] += dp.normalized() * (need2 - dp.length())
					break
	for k in n:
		var v: Vector3 = pushes[k]
		if v != Vector3.ZERO:
			(animals[k] as Animal).nudge(v.limit_length(0.5))


## Vector đẩy vòng tròn (c, r) ra khỏi thân tàu neo gần bờ (hộp quanh thân, tính sẵn mỗi khung ở ship_obs).
func ship_push(c: Vector3, r: float) -> Vector2:
	var out := Vector2.ZERO
	for ob: Array in ship_obs:
		out += Island._ob_push(ob, Vector2(c.x, c.z) + out, r)
	return out


## Hộp thân các tàu gần người chơi (để thú ở bờ không lấn vào thân tàu).
func _update_ship_obs(focus: Vector3) -> void:
	ship_obs = []
	if animals.is_empty():
		return
	var ships: Array = [world.get("player_ship")]
	ships.append_array(world.get("enemies"))
	for s_v in ships:
		if not is_instance_valid(s_v):
			continue
		var s: Ship = s_v
		var sp := s.global_position
		if Vector2(sp.x - focus.x, sp.z - focus.z).length() > DESPAWN + s.half_len:
			continue
		var ax := s.global_transform.basis.z
		ship_obs.append([1, sp.x, sp.z, s.half_beam, s.half_len, atan2(ax.z, ax.x) - PI * 0.5])


# ---------- Sinh / dọn ----------

func _despawn(focus: Vector3) -> void:
	for a_v in animals:
		if not is_instance_valid(a_v):
			continue
		var a: Animal = a_v
		var d := Vector2(a.global_position.x - focus.x, a.global_position.z - focus.z).length()
		if d > DESPAWN or (not a.alive and a.dead_t > 240.0):
			a.queue_free()


func _count(kind := "") -> int:
	var n := 0
	for a_v in animals:
		if not is_instance_valid(a_v):
			continue
		var a: Animal = a_v
		if a.alive and (kind == "" or a.kind == kind):
			n += 1
	return n


func _try_spawn(ch: PlayerCharacter) -> void:
	if ch == null or not ch.active or ch.ship != null or ch.level == "swim" or ch.level == "dive":
		return
	var isl: Island = world.call("_island_at", ch.global_position)
	if not eligible(isl) or _count() >= CAP:
		return
	var cam := get_viewport().get_camera_3d()
	var fwd := -cam.global_transform.basis.z if cam != null else Vector3.FORWARD
	fwd.y = 0.0
	for attempt in 10:
		var a := _rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		# Hạn chế hiện ra ngay trước mặt.
		if fwd.length() > 0.1 and dir.dot(fwd.normalized()) > 0.55 and _rng.randf() < 0.75:
			continue
		var p := ch.global_position + dir * _rng.randf_range(SPAWN_MIN, SPAWN_MAX)
		var kind := _pick_kind(isl, p)
		if kind == "" or not ground_ok(isl, p, kind):
			continue
		spawn_herd(isl, kind, p)
		_spawn_t = SPAWN_CD
		return


## Chọn loài theo địa hình: bờ nước (cá sấu), cỏ (rắn), sườn cao / dốc (dê), rừng (khỉ, lợn), đồng trống (nai, lợn).
func _pick_kind(isl: Island, p: Vector3) -> String:
	if frozen(isl, p):
		return _pick_cold(isl, p)
	var north := p.z < NORTH_Z
	var h := isl.ground_y(p.x, p.z)
	var slope := maxf(absf(isl.ground_y(p.x + 2.0, p.z) - h), absf(isl.ground_y(p.x, p.z + 2.0) - h)) / 2.0
	var wood := isl.wood_at(p.x, p.z)
	if h < 2.4:
		if not north and CROC_ISLANDS.has(str(isl.def.get("id", ""))) and _count("sau") < int(KIND_CAP["sau"]) and h > -0.3:
			return "sau"
		return "lon" if _rng.randf() < 0.3 else ""
	if not north and _count("ran") < int(KIND_CAP["ran"]) and _rng.randf() < 0.3 and not isl.grass_at(p.x, p.z).is_empty():
		return "ran"
	if h > 18.0 or slope > 0.4:
		return "de"
	if wood > 0.12 and h > 4.6:
		if not north and _count("khi") < int(KIND_CAP["khi"]) and _rng.randf() < 0.55:
			return "khi"
		return "lon"
	var k := _rng.randf()
	if k < 0.40:
		return "nai"
	if k < 0.62:
		return "lon"
	return _capped("tho" if k < 0.86 else "cao")


## Chỗ quanh năm tuyết phủ (Băng Hải và các đảo tuyết, băng).
static func frozen(isl: Island, p: Vector3) -> bool:
	return isl.biome in ["snow", "ice"] or Snow.cold(p)


func _capped(kind: String) -> String:
	return kind if _count(kind) < int(KIND_CAP.get(kind, 99)) else ""


## Vùng tuyết: gấu trắng gần bờ, sói trong rừng, tuần lộc, thỏ và cáo trắng ngoài đồng tuyết.
func _pick_cold(isl: Island, p: Vector3) -> String:
	var h := isl.ground_y(p.x, p.z)
	var k := _rng.randf()
	if h < 3.5:
		return _capped("gau") if k < 0.35 else ""
	if isl.wood_at(p.x, p.z) > 0.12 and k < 0.35:
		return _capped("soi")
	if k < 0.50:
		return "tuan"
	if k < 0.74:
		return _capped("tho")
	if k < 0.90:
		return _capped("cao")
	return _capped("soi")


## Thả một đàn quanh p. Trả về danh sách con vừa sinh.
func spawn_herd(isl: Island, kind: String, p: Vector3, n := -1) -> Array:
	if n < 0:
		match kind:
			"nai", "khi", "tuan":
				n = _rng.randi_range(2, 4)
			"de":
				n = _rng.randi_range(2, 3)
			"lon":
				n = _rng.randi_range(1, 3)
			"soi", "tho":
				n = _rng.randi_range(2, 3)
			_:
				n = 1
		n = mini(n, maxi(1, CAP - _count()))
	_herd_seq += 1
	var out: Array = []
	for i in n:
		var q := p
		if i > 0:
			for t in 6:
				var a := _rng.randf() * TAU
				q = p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.5, 5.0)
				if ground_ok(isl, q, kind):
					break
				q = p
		var variant := 0
		if kind == "nai" and i == 0:
			variant = 1                     # con đầu đàn là nai đực có gạc
		elif kind == "de":
			variant = _rng.randi() % 3
		elif kind == "ran":
			variant = _rng.randi() % 2
		elif kind in ["cao", "tho"]:
			variant = 1 if frozen(isl, p) else 0      # lông mùa đông
		var an := Animal.create(kind, _rng.randi(), variant)
		an.world = world
		an.island = isl
		an.herd = _herd_seq
		an.home = p
		add_child(an)
		var y := isl.ground_y(q.x, q.z)
		an.global_position = Vector3(q.x, y, q.z)
		an.rotation.y = _rng.randf() * TAU
		an.set("_dir", Vector3(sin(an.rotation.y), 0, cos(an.rotation.y)))
		# Không đặt thú lún vào gốc cây / đá / nhà: đẩy ra; kẹt thì thử chỗ khác quanh đàn, hết cách thì bỏ con này.
		var fit := an.resolve(an.global_position, an.facing_dir())
		for t2 in 8:
			if fit.x != INF and ground_ok(isl, fit, kind):
				break
			var a2 := _rng.randf() * TAU
			var q2 := p + Vector3(cos(a2), 0, sin(a2)) * _rng.randf_range(1.0, 7.0)
			fit = an.resolve(Vector3(q2.x, isl.ground_y(q2.x, q2.z), q2.z), an.facing_dir())
		if fit.x == INF or not ground_ok(isl, fit, kind):
			an.queue_free()
			continue
		an.global_position = Vector3(fit.x, isl.ground_y(fit.x, fit.z), fit.z)
		an.died.connect(_on_died)
		animals.append(an)
		(world.get("combatants") as Array).append(an)
		out.append(an)
	return out


func clear_all() -> void:
	for a_v in animals:
		if is_instance_valid(a_v):
			(a_v as Node).queue_free()
	animals = []


func _on_died(a: Animal) -> void:
	kills += 1
	(world.get("combatants") as Array).erase(a)
	# Cả đàn hoảng chạy.
	for o_v in animals:
		if not is_instance_valid(o_v):
			continue
		var o: Animal = o_v
		if is_instance_valid(o) and o != a and o.alive and o.herd == a.herd and str(Animal.KINDS[o.kind]["temper"]) == "shy":
			o.flee_from(a.global_position, 8.0)
	if (a.get("_def") as Dictionary).get("loot", {}).is_empty():
		return
	world.call("hint", "skin", tr("Hạ được thú: lại gần xác bấm [F] để lột da, lấy thịt. Thịt ăn bằng phím X (hồi máu) hoặc nấu ở bếp tàu cho anh em."))


## Người chơi nổ súng: thú nhát quanh 70 m bỏ chạy, lợn rừng cũng chạy trừ khi đang cáu.
func on_gunshot(origin: Vector3) -> void:
	for a_v in animals:
		if not is_instance_valid(a_v):
			continue
		var a: Animal = a_v
		if not is_instance_valid(a) or not a.alive:
			continue
		if a.global_position.distance_to(origin) > 70.0:
			continue
		var temper := str(Animal.KINDS[a.kind]["temper"])
		if temper == "shy" or (temper == "angry" and a.anger <= 0.0):
			a.flee_from(origin, 7.0)


## Tia đạn của người chơi trúng con thú nào gần nhất trong max_t: [Animal, t] hoặc [].
func ray_pick(origin: Vector3, dir: Vector3, max_t: float) -> Array:
	var best: Animal = null
	var best_t := max_t
	for a_v in animals:
		if not is_instance_valid(a_v):
			continue
		var a: Animal = a_v
		if not is_instance_valid(a) or not a.alive or not a.visible:
			continue
		var r := a.hit_radius()
		for c: Vector3 in a.hit_points():
			var t := (c - origin).dot(dir)
			if t < 0.5 or t > best_t:
				continue
			if (origin + dir * t).distance_to(c) < r + t * 0.004:
				best = a
				best_t = t
	return [] if best == null else [best, best_t]


# ---------- Lột da, ăn, nấu ----------

## Xác chưa lột gần p nhất trong 2,6 m (tính tới thân, cá sấu dài). Trả null nếu không có.
func carcass_near(p: Vector3) -> Animal:
	var best: Animal = null
	var bd := 2.6
	for a_v in animals:
		if not is_instance_valid(a_v):
			continue
		var a: Animal = a_v
		if not is_instance_valid(a) or a.alive or a.looted or (a.get("_def") as Dictionary).get("loot", {}).is_empty():
			continue
		var d := 1e9
		for c: Vector3 in a.hit_points():
			d = minf(d, Vector2(c.x - p.x, c.z - p.z).length())
		if d < bd:
			bd = d
			best = a
	return best


## Lột da, xẻ thịt một xác. Trả chuỗi mô tả.
func loot(a: Animal) -> String:
	if not is_instance_valid(a) or a.looted:
		return ""
	a.looted = true
	var got: Array = []
	var full := false
	var lt: Dictionary = (a.get("_def") as Dictionary)["loot"]
	for k: String in lt:
		var r: Array = lt[k]
		var want := _rng.randi_range(int(r[0]), int(r[1]))
		var n := Economy.add_res(k, want)
		if n > 0:
			got.append("%d %s" % [n, tr(Economy.res_name(k)).to_lower()])
		if n < want:
			full = true
	Sfx.play("sword_hit", a.global_position, -9.0, 0.8)
	var what := ", ".join(got) if not got.is_empty() else tr("không lấy được gì")
	var msg := (tr("Xẻ %s: %s (kho tàu đầy).") if full else tr("Xẻ %s: %s.")) % [tr(a.display_name).to_lower(), what]
	Game.say(msg)
	Game.save_game()
	return msg


## Rắn cắn: trúng độc secs giây (cắn tiếp thì tính lại từ đầu, không cộng dồn).
func poison_player(secs: float) -> void:
	if poison_t <= 0.0:
		Game.say(tr("Bị rắn độc cắn! Máu tụt dần trong %d giây.") % int(secs))
	poison_t = maxf(poison_t, secs)


func _update_poison(delta: float) -> void:
	if poison_t <= 0.0:
		return
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.alive:
		poison_t = 0.0
		return
	poison_t = maxf(0.0, poison_t - delta)
	_poison_acc += delta
	ch.set("_regen_cd", maxf(float(ch.get("_regen_cd")), 2.0))
	if _poison_acc >= 1.0:
		_poison_acc -= 1.0
		# Nọc làm yếu chứ không giết: dừng ở 1 máu.
		ch.hp = maxf(minf(ch.hp, 1.0), ch.hp - POISON_DPS)
		var hud: Node = world.get("hud")
		if hud != null:
			hud.call("flash_damage")


## Phím X: ăn một miếng thịt hồi máu.
func eat_meat() -> void:
	var ch: PlayerCharacter = world.get("character")
	if ch == null or not ch.alive:
		return
	var have := int(Game.res.get("thit", 0))
	if have <= 0:
		Game.say("Không có thịt. Săn thú trên đảo, hoặc mua ở chợ cảng.")
		return
	if _eat_t > 0.0:
		return
	if ch.hp >= ch.max_hp - 0.5:
		Game.say("Đang no, máu đầy rồi.")
		return
	if HandDeed.instant or int(world.get("mode")) == 0:          # đang cầm lái (Mode.SAIL)
		_bite(ch)
		return
	if not ch.idle_hands():
		return
	_eat_t = EAT_CD
	ch.eat(_bite.bind(ch))


## Cắn miếng đầu: lúc này mới trừ thịt và lên máu.
func _bite(ch: PlayerCharacter) -> void:
	var have := int(Game.res.get("thit", 0))
	if have <= 0 or not ch.alive:
		return
	Game.res["thit"] = have - 1
	ch.hp = minf(ch.max_hp, ch.hp + EAT_HEAL)
	_eat_t = EAT_CD
	Sfx.play("fire", ch.global_position, -12.0, 1.2)
	Game.say(tr("Ăn thịt nướng: +%d máu (còn %d thịt).") % [int(EAT_HEAL), have - 1])


static func cook_meat_need() -> int:
	return maxi(2, ceili(Game.crew.size() / 5.0))


## Phím X ở bếp tàu: nấu thịt cho anh em, nhuệ khí lên.
func cook_meat() -> void:
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s):
		return
	if s.alarm or bool(world.get("in_combat")):
		Game.say("Đang báo động, nấu nướng để sau.")
		return
	if Game.morale >= 99.0:
		Game.say("Anh em đang hăng sẵn rồi.")
		return
	var need := cook_meat_need()
	var have := int(Game.res.get("thit", 0))
	if have < need:
		Game.say(tr("Không đủ thịt để nấu: cần %d, kho có %d. Săn thú trên đảo.") % [need, have])
		return
	Game.res["thit"] = have - need
	world.call("add_morale", COOK_GAIN)
	s.work_rate = Crew.work_rate(Game.morale)
	Sfx.play("fire", null, -8.0)
	Sfx.play("cheer", null, -8.0)
	Game.say(tr("Nấu thịt cho anh em: -%d thịt, nhuệ khí %d.") % [need, int(round(Game.morale))])
	Game.save_game()
