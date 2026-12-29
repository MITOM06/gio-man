class_name Plank
extends Cutscene
## AQ2 (28/12): xử tù binh ngoài biển. Bắc một tấm ván qua lan can chìa ra biển, tù binh tay trói sau lưng bị giải lên,
## đi ra đầu ván, một phát súng rồi rơi xuống nước. Nhiều người thì diễn vài người đầu, còn lại nói một câu. Bỏ qua được.
## Ván nằm trên mặt lan can, đầu trong gác lên giá gỗ cùng độ cao; bậc gỗ đặt trên sàn boong chỗ không vướng pháo, cột.

const SHOW := 3
const WALK := 1.1
const OUT := 2.4               # ván chìa ra ngoài mép lan can
const THICK := 0.07
const WIDE := 0.36
const TREADS := 3
const TREAD := 0.28
const SLIDE_T := 1.4
const SHALLOW := -2.4          # đáy phải sâu hơn chừng này mới xử được

var spot := {}                 # chỗ bắc ván (kiểm thử đọc)
var actors: Array = []         # tù binh đang diễn: {h, from, t0, shot, ...}
var lens := 10.0
var _total := 0
var _gold := 0
var _water := 0.0
var _shot_look := Vector3.ZERO
var _others: Array = []


# ---------- Chọn chỗ ----------

## Chỗ bắc ván: mạn nào ngoài đó đủ sâu và không có tàu khác, boong trong đó trống. {} = không có.
func site(s: Ship) -> Dictionary:
	var p: Dictionary = s.prof
	for side: float in [1.0, -1.0]:
		if not _sea_side(s, side):
			continue
		for kind: String in ["x", "z+", "z-"]:
			for t: float in [0.55, 0.52, 0.58, 0.49, 0.61, 0.46, 0.64, 0.43, 0.40, 0.37]:
				var f := frame(p, t, side, kind)
				if _free(s, f):
					return f
	return {}


func _sea_side(s: Ship, side: float) -> bool:
	for far: float in [2.5, 7.0]:
		for z: float in [-0.15, 0.0, 0.15]:
			if float(world.call("terrain_height", s.global_position + s.right() * side * (s.half_beam + far) + s.forward() * z * s.half_len * 2.0)) > SHALLOW:
				return false
	for e_v: Variant in world.get("enemies"):
		if is_instance_valid(e_v):
			var to := (e_v as Ship).global_position - s.global_position
			if to.dot(s.right()) * side > 0.0 and to.length() < s.half_len + (e_v as Ship).half_len + 12.0:
				return false
	return true


## Hình học tại trạm t (toạ độ cục bộ tàu). kind "x": bậc gỗ đặt ngang boong, thẳng hàng với ván; "z+" / "z-": bậc đặt
## dọc mạn (boong hẹp), lên tới giá rồi mới quay ra. pts = đường đi, cao độ tính bằng _height().
static func frame(p: Dictionary, t: float, side: float, kind: String) -> Dictionary:
	var z := ShipLayout.z_of(p, t)
	var yr := ShipBuilder.deck_y(p, t) + float(p.bul)
	var hb := ShipBuilder.half_breadth(p, t, yr)
	var rail := yr + 0.09              # mặt trên lan can (ShipBuilder._rail)
	var inner := hb - 0.19
	var edge := hb + 0.09
	var f := {"t": t, "z": z, "side": side, "kind": kind, "rail": rail, "top": rail + THICK, "inner": inner, "edge": edge, "treads": []}
	var tip := edge + OUT - 0.28
	if kind == "x":
		var xi := inner - 0.55
		for k in TREADS:
			(f.treads as Array).append(Vector2(side * (xi - TREAD * (k + 0.5)), z))      # từ cao xuống thấp
		f["start"] = Vector2(side * (xi - TREAD * TREADS - 0.34), z)
		f["in"] = xi - 0.06
		f["stand"] = Vector2(side * (xi + 0.06), z)
		f["pts"] = [f.start, Vector2(side * tip, z)]
		f["way"] = Vector2(side, 0.0)
	else:
		var dz := 1.0 if kind == "z+" else -1.0      # bậc nằm về phía này của giá
		var xc := inner - 0.40
		for k in TREADS:
			(f.treads as Array).append(Vector2(side * xc, z + dz * (0.38 + TREAD * (k + 0.5))))
		f["start"] = Vector2(side * xc, z + dz * (0.38 + TREAD * TREADS + 0.34))
		f["in"] = xc - 0.36
		f["stand"] = Vector2(side * xc, z)
		f["pts"] = [f.start, Vector2(side * xc, z), Vector2(side * tip, z)]
		f["way"] = Vector2(0.0, -dz)
	f["tip"] = Vector2(side * tip, z)
	f["deck"] = ShipLayout.floor_y(p, (f.start as Vector2).x, z)
	return f


func _free(s: Ship, f: Dictionary) -> bool:
	var p: Dictionary = s.prof
	for m: Dictionary in s.mast_list:
		if float(f.z) > float(m.z) - 0.9 and float(f.z) < float(m.z) + 2.6:
			return false          # dây chằng cột buồm bắt vào mạn ở khúc này
	var a: Vector2 = f.start
	var b: Vector2 = f.stand
	a -= (b - a).normalized() * 0.35
	var n := int(a.distance_to(b) / 0.2) + 1
	var lat := Vector2(-(b - a).y, (b - a).x).normalized() * 0.24
	for i in n + 1:
		for k: float in [-1.0, 0.0, 1.0]:
			var q: Vector2 = a.lerp(b, float(i) / n) + lat * k
			var at := Vector3(q.x, ShipLayout.floor_y(p, q.x, q.y), q.y)
			if absf(at.y - float(f.deck)) > 0.12 or absf(q.x) > ShipBuilder.half_breadth(p, ShipLayout.t_of(p, q.y), float(f.rail)) - 0.2:
				return false
			if not ShipLayout.is_clear(p, s.obstacles, at) or Vector2(ShipLayout.off_hole(p, at).x - q.x, ShipLayout.off_hole(p, at).z - q.y).length() > 0.02:
				return false
	return true


## Độ cao mặt đứng dưới chân tại q (cục bộ): sàn boong, từng bậc gỗ, rồi mặt ván.
func _height(q: Vector2) -> float:
	var s := (q - ((spot.treads as Array)[0] as Vector2)).dot(spot.way)      # quãng từ giữa bậc cao nhất, dương = về phía ván
	var i := (s + TREAD * (TREADS - 0.5)) / TREAD + 1.0
	if i < 1.0:
		return spot.deck
	var n := floorf(i)
	var up := minf(n - 1.0 + smoothstep(0.0, 0.45, i - n), TREADS + 1.0)
	return float(spot.deck) + (float(spot.top) - float(spot.deck)) / (TREADS + 1) * up


func _at(q: Vector2, y := INF) -> Vector3:
	return _ship.visual.to_global(Vector3(q.x, _height(q) if y == INF else y, q.y))


# ---------- Diễn ----------

## n người bị xử, gold vàng tiền thưởng (đã cộng). false = không diễn được (không có chỗ, đang bận cảnh khác).
func run(s: Ship, n: int, gold: int) -> bool:
	if _busy or not enabled or not is_instance_valid(s) or n <= 0 or bool(world.cutscene.holding()):
		return false
	spot = site(s)
	if spot.is_empty():
		return false
	_ship = s
	_foe = null
	_total = n
	_gold = gold
	_busy = true
	for a: StringName in InputMap.get_actions():
		Input.action_release(a)
	world.hud.close_modal()
	Engine.time_scale = world.test_speed
	_sfx_mode = Sfx.process_mode
	Sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_old_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.far = 20000.0
	add_child(_cam)
	_build_ui()
	_hide_people()
	_clear_stage()
	_stage = Node3D.new()
	add_child(_stage)
	state = "plank"
	_t = 0.0
	world.hud.visible = false
	_fade.color.a = 1.0
	_scene_plank()
	_tick.call(0.0)
	_cam.current = true
	return true


func _hide_people() -> void:
	var list: Array = (world.combatants as Array).duplicate()
	list.append(world.character)
	for c: Variant in list:
		if is_instance_valid(c) and (c as Node3D).visible and (c == world.character or (c as Node).get("ship") == _ship):
			(c as Node3D).visible = false
			_hidden.append(c)


func _wood(size: Vector3, at: Vector3, tint := Color(0.62, 0.50, 0.38)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = GeoKit.old_wood_mat("van_cau_%d" % int(tint.r * 100.0), tint, 0.9)
	_stage.add_child(mi)
	mi.global_transform = Transform3D(_ship.visual.global_basis, _ship.visual.to_global(at))
	return mi


func _rope(size: Vector3, at: Vector3) -> void:
	var r := _wood(size, at)
	r.material_override = Human.flat(Color(0.52, 0.43, 0.28), 0.95)


## Bậc gỗ, giá đỡ, ván.
func _build_plank() -> MeshInstance3D:
	var side: float = spot.side
	var deck: float = spot.deck
	var rise := (float(spot.top) - deck) / (TREADS + 1)
	var x_way := str(spot.kind) == "x"
	for k in TREADS:
		var q: Vector2 = (spot.treads as Array)[k]
		var h := rise * (TREADS - k)
		_wood(Vector3(TREAD, 0.05, 0.62) if x_way else Vector3(0.62, 0.05, TREAD), Vector3(q.x, deck + h - 0.025, q.y), Color(0.70, 0.57, 0.42))
		# Hai má bậc: ván đứng từ sàn lên.
		for e: float in [-1.0, 1.0]:
			var off := Vector3(0, 0, 0.27 * e) if x_way else Vector3(0.27 * e, 0, 0)
			_wood(Vector3(TREAD, h - 0.05, 0.05) if x_way else Vector3(0.05, h - 0.05, TREAD), Vector3(q.x, deck + (h - 0.05) * 0.5, q.y) + off)
	# Giá đỡ đầu trong: hai chân và một xà, mặt xà ngang mặt lan can.
	var legs: Array = []
	if x_way:
		var gx := side * (float(spot.inner) - 0.47)
		_wood(Vector3(0.12, 0.10, 0.70), Vector3(gx, float(spot.rail) - 0.05, spot.z), Color(0.70, 0.57, 0.42))
		legs = [Vector3(gx, 0, float(spot.z) - 0.28), Vector3(gx, 0, float(spot.z) + 0.28)]
	else:
		var c: Vector2 = spot.stand
		# Chiếu đứng rộng bằng bậc để quay người.
		_wood(Vector3(0.74, 0.06, 0.74), Vector3(c.x, float(spot.rail) - 0.03, c.y), Color(0.70, 0.57, 0.42))
		for ex: float in [-0.31, 0.31]:
			for ez: float in [-0.31, 0.31]:
				legs.append(Vector3(c.x + ex, 0, c.y + ez))
	for l: Vector3 in legs:
		var h2 := float(spot.rail) - 0.06 - deck
		_wood(Vector3(0.09, h2, 0.09), Vector3(l.x, deck + h2 * 0.5, l.z))
	var a: float = spot["in"]
	var b := float(spot.edge) + OUT
	var plank := _wood(Vector3(b - a, THICK, WIDE), Vector3(side * (a + b) * 0.5, float(spot.rail) + THICK * 0.5, spot.z), Color(0.78, 0.66, 0.50))
	# Dây chằng ván xuống lan can: hai vòng ôm sát.
	for dz: float in [-1.0, 1.0]:
		_rope(Vector3(0.06, 0.13, 0.03), Vector3(side * (float(spot.inner) + 0.14), float(spot.rail) + 0.03, float(spot.z) + dz * (WIDE * 0.5 + 0.015)))
	_rope(Vector3(0.06, 0.025, WIDE + 0.06), Vector3(side * (float(spot.inner) + 0.14), float(spot.top) + 0.0125, spot.z))
	return plank


## Chỗ đứng trống gần (x, z) trên boong, cách mọi người đã xếp và bậc gỗ ít nhất 0,7 m. null = không có.
func _stand(x: float, z: float, used: Array) -> Variant:
	for r: float in [0.0, 0.35, 0.7, 1.05, 1.5, 2.0]:
		for k in (1 if r == 0.0 else 8):
			var g := _ship.visual.to_local(_deck(_ship, x + cos(k * PI / 4.0) * r, z + sin(k * PI / 4.0) * r))
			if absf(g.y - float(spot.deck)) > 0.3 or absf(g.x) > ShipLayout.deck_half_width(_ship.prof, g.z) or not ShipLayout.is_clear(_ship.prof, _ship.obstacles, g):
				continue
			var q := Vector2(g.x, g.z)
			if used.all(func(u: Vector2) -> bool: return u.distance_to(q) > 0.72) and _off_path(q):
				used.append(q)
				return g
	return null


## Không đứng trên bậc gỗ, giá và lối tù binh đi.
func _off_path(q: Vector2) -> bool:
	var a: Vector2 = spot.start
	var b: Vector2 = spot.stand
	return Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) > 0.68


func _scene_plank() -> void:
	var side: float = spot.side
	var way: Vector2 = spot.way
	var start: Vector2 = spot.start
	var m := mini(_total, SHOW)
	_caption.text = tr("Tù binh lên ván!")
	var plank := _build_plank()
	var plank_at := plank.global_position
	var out := _ship.visual.global_basis.x * side
	var tip: Vector2 = spot.tip
	var tip_g := _at(tip, spot.top)
	# Ai đứng đâu: hàng tù binh một bên, người bắn bên kia, vài người đứng xem.
	var used: Array = [start]
	var back := -way
	var lat := Vector2(0, 1) if str(spot.kind) == "x" else Vector2(-side, 0)
	var queue: Array = [start]
	for j in range(1, m):
		var w := start + (lat * 0.95 * j if str(spot.kind) == "x" else back * 0.85 * j)
		var g: Variant = _stand(w.x, w.y, used)
		if g == null:
			m = j
			break
		queue.append(Vector2((g as Vector3).x, (g as Vector3).z))
	var shooters: Array = []
	for j in m:
		var w2 := Vector2(side * (float(spot.inner) - 0.75), float(spot.z) - 1.35 - 0.85 * j) if str(spot.kind) == "x" else Vector2(side * (float(spot.inner) - 0.6), float(spot.z)) + way * (1.35 + 0.85 * j)
		var g2: Variant = _stand(w2.x, w2.y, used)
		if g2 == null:
			break
		var h := _actor(Wardrobe.look() if j == 0 else _crew_outfit(j), _ship.visual.to_global(g2), tip_g, "pistol")
		h.play(Human.A_PISTOL_IDLE, 0.0)
		shooters.append(h)
	_others = []
	for j in 4:
		var w3 := start + lat * (0.95 * m + 0.8 * j) - Vector2(side * 0.5, 0) * (j % 2) if str(spot.kind) == "x" else start + back * (0.85 * m + 0.5) + Vector2(-side * 0.7, 0) * (j + 1)
		var g3: Variant = _stand(w3.x, w3.y, used)
		if g3 != null:
			var o := _actor(_crew_outfit(j + 4), _ship.visual.to_global(g3), tip_g)
			o.play("u2/Idle_FoldArms" if j % 2 == 0 else Human.A_IDLE, 0.0)
			_others.append(o)
	# Đường đi: từ chỗ chờ tới chân bậc, lên bậc, ra đầu ván.
	actors = []
	var flat := 0.0
	var pts: Array = spot.pts
	for i in pts.size() - 1:
		flat += (pts[i] as Vector2).distance_to(pts[i + 1])
	var t0 := SLIDE_T + 0.2
	for j in m:
		var h := _actor(Crew.outfit("pirate", int(hash("van%d" % j)) & 0xffff), _at(queue[j], spot.deck), tip_g)
		h.set_show_gun(false)
		h.arms().lose(true, true)
		var pose := BoundPose.new()
		h.skeleton.add_child(pose)
		var road: Array = [queue[j]]
		road.append_array(pts if queue[j] != pts[0] else pts.slice(1))
		var far := flat + (queue[j] as Vector2).distance_to(pts[0])
		var go := t0 - (far - flat) / WALK
		var shot := t0 + flat / WALK + 0.7
		actors.append({"h": h, "road": road, "go": go, "shot": shot, "len": far, "phase": "wait", "step": 0, "pose": pose, "v": Vector3.ZERO})
		t0 = shot - 0.2        # người trước gục rồi người sau mới bước lên: không ai đứng giữa đường đạn
	var last: float = (actors[m - 1] as Dictionary)["shot"]
	lens = last + 3.0
	_water = Waves.height(tip_g.x, tip_g.z)
	if Game.day_time > 18.3 or Game.day_time < 5.8:
		# Đêm: treo đèn bão ở mạn.
		for q: Vector2 in [Vector2(side * (float(spot.inner) - 0.5), float(spot.z) + 1.4), Vector2(side * (float(spot.edge) + 1.4), float(spot.z) + 2.2)]:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.74, 0.42)
			l.light_energy = 2.6
			l.omni_range = 9.0
			_stage.add_child(l)
			l.global_position = _at(q, float(spot.top) + 1.9)
	var done := {"set": false}
	_tick = func(t: float) -> void:
		# Ván trượt từ trong boong ra, gác lên lan can.
		var k := smoothstep(0.0, 1.0, t / SLIDE_T)
		plank.global_position = plank_at - out * 1.5 * (1.0 - k)
		if k >= 1.0 and not bool(done.set):
			done["set"] = true
			Sfx.play("plank_set", tip_g, 0.0)
		for j in actors.size():
			_step_prisoner(actors[j], t, shooters[j] if j < shooters.size() else (shooters[0] if not shooters.is_empty() else null), out)
		if t > last + 0.8:
			var rest := _total - actors.size()
			_caption.text = tr("%d người còn lại cũng lên ván. Nhận %s vàng tiền thưởng.") % [rest, HUD.fmt(_gold)] if rest > 0 else tr("Xử xong %d tù binh, nhận %s vàng tiền thưởng.") % [_total, HUD.fmt(_gold)]
	_aim(0)


## Hai góc máy đổi nhau theo từng người: ngang mạn, và sát mặt nước nhìn lên.
func _aim(i: int) -> void:
	var side: float = spot.side
	var mid := _at(Vector2(side * (float(spot.edge) + OUT * 0.55), spot.z), float(spot.top) + 0.75)
	_look = mid
	var b := _ship.visual.global_basis
	if i % 2 == 0:
		_cam_from = mid + b * Vector3(side * 3.3, 1.0, 4.7)
		_cam_to = mid + b * Vector3(side * 2.7, 0.7, 4.0)
	else:
		_cam_from = mid + b * Vector3(side * 4.6, 0.0, 4.2)
		_cam_to = mid + b * Vector3(side * 4.2, 0.0, 3.7)
		for v: String in ["_cam_from", "_cam_to"]:
			var c: Vector3 = get(v)
			c.y = maxf(_water, Waves.height(c.x, c.z)) + 1.0
			set(v, c)
	_shot_look = mid


const DEAD_H := 0.95             # trọng tâm người, tính từ gót


func _step_prisoner(a: Dictionary, t: float, shooter: Human, out: Vector3) -> void:
	var h: Human = a.h
	match str(a.phase):
		"wait", "walk":
			var d := (t - float(a.go)) * WALK
			if d <= 0.0:
				h.play(Human.A_IDLE, 0.2)
				return
			var at := _along2(a.road, d)
			var q: Vector2 = at[0]
			h.global_position = _at(q)
			a["q"] = q
			if bool(at[2]):
				h.play(Human.A_IDLE, 0.3)
				_turn(h, out)
			else:
				var dir: Vector2 = at[1]
				_turn(h, _ship.visual.global_basis * Vector3(dir.x, 0, dir.y))
				h.gait(Human.A_WALK, WALK, 0.2)
				var n := int(d / 0.62)
				if n > int(a.step):
					a["step"] = n
					var on := _height(q) > float(spot.deck) + 0.1
					Sfx.play("plank_step" if on and Sfx._streams.has("plank_step") else "footstep", h.global_position, -3.0 if on else -9.0)
			a["phase"] = "walk"
			if shooter != null and t > float(a.shot) - 1.5:
				shooter.play(Human.A_PISTOL_AIM, 0.25)
			if t >= float(a.shot):
				a["phase"] = "tip"
				a["t1"] = t
				a["foot"] = h.global_position
				if shooter != null:
					shooter.restart(Human.A_PISTOL_SHOOT, 0.05)
					var mz := shooter.muzzle_position()
					FX.pistol_smoke(_stage, mz, (h.global_position + Vector3(0, 1.2, 0) - mz).normalized())
				Sfx.play("pistol", h.global_position, 0.0)
				Sfx.play("death", h.global_position, -4.0, 1.05)
				# Vệt nhỏ, sẫm: cảnh nhìn từ gần, không xịt như lúc đánh nhau.
				FX.burst(_stage, h.global_position + Vector3(0, 1.25, 0) + out * 0.12, Color(0.34, 0.02, 0.02, 0.75), 5, out, 28.0, 0.6, 1.6, 0.35, 0.05, 1.2, Vector3(0, -9, 0))
				h.restart(Human.A_HIT, 0.05)
		"tip":
			# Gục về phía trước, gót còn tì đầu ván: con lắc ngược.
			var u := t - float(a.t1)
			var ang := 0.10 * u + 2.6 * u * u
			_lean(h, a.foot, ang, out)
			if ang > 1.05:
				var w := 0.10 + 5.2 * u
				a["phase"] = "fall"
				a["t2"] = t
				a["ang"] = ang
				a["w"] = minf(w, 3.0)
				a["com"] = (a.foot as Vector3) + (out * sin(ang) + Vector3.UP * cos(ang)) * DEAD_H
				a["v"] = (out * cos(ang) - Vector3.UP * sin(ang)) * DEAD_H * minf(w, 2.6)
				h.play(Human.A_JUMP, 0.25)
		"fall", "sink":
			var dt := maxf(t - float(a.get("tp", a.t2)), 0.0)
			var com: Vector3 = a.com
			var v: Vector3 = a.v
			var wet := Waves.height(com.x, com.z)
			if str(a.phase) == "fall":
				v.y -= 9.8 * dt
				a["ang"] = float(a.ang) + float(a.w) * dt
				if com.y < wet + 0.25:
					a["phase"] = "sink"
					a["t3"] = t
					FX.splash(_stage, Vector3(com.x, wet, com.z), 0.8)
					Sfx.play("splash", com, 0.0, 1.05)
			else:
				v *= exp(-3.2 * dt)
				v.y = minf(v.y, -0.9)
			com += v * dt
			a["com"] = com
			a["v"] = v
			_lean(h, com - (out * sin(float(a.ang)) + Vector3.UP * cos(float(a.ang))) * DEAD_H, a.ang, out)
			if str(a.phase) == "sink" and t - float(a.t3) > 1.6:
				h.visible = false
	a["tp"] = t


## Người ngả về phía trước (out) một góc ang quanh gót đặt ở foot.
func _lean(h: Human, foot: Vector3, ang: float, out: Vector3) -> void:
	var stand := Basis(Vector3.UP, atan2(out.x, out.z))
	h.global_transform = Transform3D(Basis(Vector3.UP.cross(out).normalized(), ang) * stand, foot)


## Như Cutscene._along nhưng trên mặt phẳng boong: [điểm, hướng, đã hết đường].
static func _along2(road: Array, d: float) -> Array:
	for i in road.size() - 1:
		var a: Vector2 = road[i]
		var b: Vector2 = road[i + 1]
		var l := a.distance_to(b)
		if d <= l:
			return [a.lerp(b, d / maxf(l, 0.001)), b - a, false]
		d -= l
	return [road[-1], (road[-1] as Vector2) - (road[-2] as Vector2), true]


var _cut_i := 0


func _process(delta: float) -> void:
	if not _busy or state != "plank":
		return
	var dt := minf(delta, 0.1)
	_t += dt
	Waves.time += dt
	_tick.call(_t)
	# Đổi góc khi người sau đã lên ván.
	var cur := 0
	for j in actors.size():
		if j > 0 and _t > float((actors[j - 1] as Dictionary)["shot"]) + 1.9:
			cur = j
	if cur != _cut_i:
		_cut_i = cur
		_aim(cur)
	var a: Dictionary = actors[_cut_i]
	var want := _shot_look
	if str(a.phase) in ["fall", "sink", "tip"]:
		want = _shot_look.lerp(a.get("com", (a.h as Human).global_position + Vector3(0, 0.9, 0)), 0.5)
	_look = _look.lerp(want, 1.0 - exp(-5.0 * dt))
	_cam.global_position = _cam_from.lerp(_cam_to, clampf(_t / lens, 0.0, 1.0))
	_cam.look_at(_look)
	world.ocean.follow(_cam.global_position, [_ship])
	_fade.color.a = maxf(1.0 - _t / 0.35, clampf((_t - lens + 0.35) / 0.35, 0.0, 1.0))
	if _t >= lens:
		_finish()


func _finish() -> void:
	state = ""
	_busy = false
	_tick = Callable()
	_cut_i = 0
	actors = []
	_close_scene()
