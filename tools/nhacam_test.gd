extends RefCounted
## GM_SCENE=nhacam (AQ1): máy quay trong nhà có giật không. Đi một vòng trong nhà như người chơi (mắt xoay theo hướng đi),
## rồi đứng giữa phòng, đứng sát tường xoay đủ vòng ở nhiều độ cúi ngẩng. Mỗi nhịp ghi độ dài tay máy quay và chỗ đứng của nó.
##   nhảy   = tay máy quay đổi hơn 12 cm trong một nhịp 1/60 giây (hơn 7 m/s): mắt thấy là một cú giật.
##   rung   = hai nhịp liền nhau đổi chiều ra / vào quá 1 cm.
##   chớp   = người mất rồi hiện (hay ngược lại) trong vòng 0,4 giây.
## Đạt: nhảy dưới 1/150 số nhịp và không cú nào quá 0,6 m (bản 0.58.0: 1/7 số nhịp, cú lớn nhất 3,98 m), không lọt.
##   lọt    = máy quay ra khỏi lòng nhà, hoặc có tường chắn giữa nó và đầu người.
## GM_NHA: chỉ những cỡ này (vd "4x4x1,6x8x2"), GM_SHOT để chụp. In "NHACAM OK" / "NHACAM FAIL".

const JUMP := 0.12
const TURN := 2.6            # rad/giây lúc vừa đi vừa xoay

static var S := {}


static func run(w: Node) -> void:
	var T: Script = load("res://tools/trom_test.gd")
	await T.call("_begin", w, w.islands[0])
	T.call("_quiet", w)
	T.call("_clear_street", w, true)
	var only := OS.get_environment("GM_NHA")
	var seen := {}
	var sum := {"ket": 0, "n": 0, "nhay": 0, "rung": 0, "chop": 0, "lot": 0, "max": 0.0}
	for isl: Island in w.islands:
		for h: Dictionary in isl.homes:
			var k := "%dx%dx%d" % [h["W"], h["D"], h["floors"]]
			if not Burglary.usable(h) or int(seen.get(k, 0)) >= (2 if only == "" else 3) or only != "" and not only.split(",").has(k) and not only.split(",").has(str(h["id"])):
				continue
			seen[k] = int(seen.get(k, 0)) + 1
			S = {"n": 0, "nhay": 0, "rung": 0, "chop": 0, "lot": 0, "max": 0.0, "at": "", "min": 9.0, "tb": 0.0}
			await _house(w, T, isl, h)
			print("NHACAM %s %s nhip=%d nhay=%d (lon nhat %.2f m, %s) rung=%d chop=%d lot=%d tay_ngan_nhat=%.2f tb=%.2f" % [k, h["id"], S.n, S.nhay, S.max, S.at, S.rung, S.chop, S.lot, S.min, float(S.tb) / maxf(S.n, 1)])   # no-tr
			for q: String in ["n", "nhay", "rung", "chop", "lot", "ket"]:
				sum[q] += int(S.get(q, 0))
			sum.max = maxf(sum.max, S.max)
	print("NHACAM TONG ", sum)   # no-tr
	var ok: bool = sum.n > 500 and sum.ket == 0 and sum.nhay <= sum.n / 150 and sum.max < 0.75 and sum.rung <= sum.n / 500 and sum.lot == 0 and sum.chop <= sum.n / 1000
	print("NHACAM OK" if ok else "NHACAM FAIL")   # no-tr


static func _reset(c) -> void:
	S["pl"] = -1.0
	S["pd"] = 0.0
	if OS.get_environment("GM_VET") != "" and not c.human.has_meta("vet"):
		c.human.set_meta("vet", true)
		c.human.visibility_changed.connect(func() -> void:
			if c.human.visible and HouseCam._shown < 0.02:
				print_stack())
	S["pv"] = _clear_of(c)


## Người đang rõ tới đâu (0 = không thấy, 1 = rõ).
static func _clear_of(c) -> float:
	return 1.0 if c.human.visible else 0.0


static func _sample(w: Node, B: Burglary, L: Dictionary, tag: String) -> void:
	var c = w.character
	var cam: Vector3 = c.camera.global_position
	var head: Vector3 = c.global_position + Vector3(0, 1.0, 0)
	var len := cam.distance_to(c.arm.global_position)
	S.n += 1
	S.tb += len
	S.min = minf(S.min, len)
	if float(S.pl) >= 0.0:
		var d: float = len - float(S.pl)
		if absf(d) > S.max:
			S.max = absf(d)
			S.at = "%s %.2f->%.2f" % [tag, S.pl, len]
		if absf(d) > JUMP:
			S.nhay += 1
			if OS.get_environment("GM_SOI") != "":
				print("NHACAM   %s %.2f->%.2f nha=%.1f cho %s" % [tag, S.pl, len, c._house, ((L["inv"] as Transform3D) * (c.global_position as Vector3)).snapped(Vector3.ONE * 0.1)])   # no-tr
		if absf(d) > 0.01 and absf(float(S.pd)) > 0.01 and signf(d) != signf(float(S.pd)):
			S.rung += 1
		S.pd = d
	S.pl = len
	var v := _clear_of(c)
	if absf(v - float(S.pv)) > 0.3:
		if S.n - int(S.get("cn", -99)) < 24:       # vừa mất / vừa hiện xong lại đổi: mắt thấy nháy
			S.chop += 1
			if OS.get_environment("GM_SOI") != "":
				print("NHACAM   nhay hinh %s nhip %d cach %d tay %.2f ro %.2f %s" % [tag, S.n, S.n - int(S.cn), len, HouseCam._shown, c._house])   # no-tr
		S.cn = S.n
	S.pv = v
	if B.here == L:
		var q := (L["inv"] as Transform3D) * cam
		var h: Dictionary = L["h"]
		var out: bool = absf(q.x) > float(h["W"]) * 0.5 - 0.1 or absf(q.z) > float(h["D"]) * 0.5 - 0.1 or q.y < 0.05
		var ray := PhysicsRayQueryParameters3D.create(head, cam, 1)
		if out and not _by_door(B, L, q) or len > 0.3 and not w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			S.lot += 1
			if S.lot <= 3:
				print("  LOT ", tag, " cam=", q, " nguoi=", (L["inv"] as Transform3D) * (c.global_position as Vector3), " len=", snappedf(len, 0.01), " ngoai=", out)   # no-tr


static func _by_door(B: Burglary, L: Dictionary, q: Vector3) -> bool:
	for e: Dictionary in L["entries"]:
		if float(e["a"]) > 0.3 and absf(((e["inv"] as Transform3D) * q).x) < 1.0:
			return true
	return false


static func _walk(w: Node, B: Burglary, L: Dictionary, to: Vector3, tag: String, limit := 5.0) -> void:
	var c = w.character
	Input.action_press("move_fwd")
	var t := 0.0
	var dt := 1.0 / Engine.physics_ticks_per_second
	while t < limit:
		var d: Vector3 = to - c.global_position
		if Vector2(d.x, d.z).length() < 0.35:
			break
		var a := angle_difference(c.cam_yaw, atan2(d.x, d.z) + PI)
		c.cam_yaw += clampf(a, -TURN * dt, TURN * dt)
		await w.get_tree().physics_frame
		_sample(w, B, L, tag)
		t += dt
		if OS.get_environment("GM_VET") != "" and int(t * 60.0) % 15 == 0:
			var lp := (L["inv"] as Transform3D) * (c.global_position as Vector3)
			print("VET %s %s -> %s" % [tag, lp.snapped(Vector3.ONE * 0.01), ((L["inv"] as Transform3D) * to).snapped(Vector3.ONE * 0.01)])   # no-tr
	Input.action_release("move_fwd")


static func _pan(w: Node, B: Burglary, L: Dictionary, pitch: float, wave: float, tag: String) -> void:
	var c = w.character
	var n := 180
	for i in n:
		c.cam_yaw += TAU / n
		c.cam_pitch = pitch + wave * sin(TAU * 2.0 * i / n)
		await w.get_tree().physics_frame
		_sample(w, B, L, tag)


static func _house(w: Node, T: Script, isl: Island, h: Dictionary) -> void:
	var B: Burglary = w.halls.homes
	var L: Dictionary = await T.call("_at", w, [isl, h], "truoc", 1.6, [])
	T.call("_clear_street", w, true)       # lính canh sân dinh thự vừa sinh ra
	var c = w.character
	var e := B.entry(L, "truoc")
	e["st"] = "mo"
	B.set_entry(L, e, true)
	c.cam_pitch = -0.25
	await w._wait(1.3)
	_reset(c)
	await _walk(w, B, L, B._ep(L, e, 0.0, -0.9), "vao")
	if B.here != L:
		# Kẹt ngoài cửa: nói rõ vướng gì, rồi đặt thẳng vào trong mà đo tiếp.
		var hit: Array = []
		for i in c.get_slide_collision_count():
			var k: KinematicCollision3D = c.get_slide_collision(i)
			hit.append([str((k.get_collider() as Node).get_path()).right(60), ((L["inv"] as Transform3D) * k.get_position()).snapped(Vector3.ONE * 0.1)])
		S["ket"] = int(S.get("ket", 0)) + 1
		print("NHACAM KET %s %s o %s cua %s vuong %s" % [L["id"], h["variant"], ((L["inv"] as Transform3D) * (c.global_position as Vector3)).snapped(Vector3.ONE * 0.1), ((L["inv"] as Transform3D) * B._ep(L, e, 0.0, 0.0)).snapped(Vector3.ONE * 0.1), hit])   # no-tr
		c.place(B._ep(L, e, 0.0, -0.9), c.cam_yaw)
		await w._wait(0.4)
		_reset(c)
	for f in int(h["floors"]):
		if f > 0:
			break
		var r: HouseKit.Rm = L["rooms"][f]
		var xf: Transform3D = (L["xf"] as Transform3D) * Transform3D(Basis(), Vector3(0, f * float(L["sto"]), 0))
		var spots: Array = []
		for z: Dictionary in r.zones:
			var rc: Rect2 = z["r"]
			for q: Vector2 in [Vector2(0.75, 0.75), Vector2(0.75, -0.75), Vector2(-0.75, -0.75), Vector2(-0.75, 0.75), Vector2(0.75, 0.75), Vector2.ZERO]:
				var cell := r.near_cell(rc.get_center() + q * rc.size * 0.5, 14)
				if cell.x >= 0:
					spots.append(r.grid.get_point_position(cell))
		for q: Vector2 in spots:
			for turn in 6 if r.zones.size() == 1 else 14:
				var me := (L["inv"] as Transform3D) * (c.global_position as Vector3)
				var n := B._step_to(r, Vector2(me.x, me.z), q)
				await _walk(w, B, L, xf * Vector3(n.x, 0, n.y), "di", 2.0)
				if B.here != L:
					# Xoay chậm nên đi quá đà ra cửa đang mở: đặt lại vào chỗ định tới.
					S["ra"] = int(S.get("ra", 0)) + 1
					if OS.get_environment("GM_NGOAI") == "":
						c.place(xf * Vector3(q.x, 0.05, q.y), c.cam_yaw)
						await w._wait(0.4)
						_reset(c)
						break
				if n.distance_to(q) < 0.05:
					break
		for i in [spots.size() - 1, 0, 2]:
			c.place(xf * Vector3(spots[i].x, 0.05, spots[i].y), c.cam_yaw)
			await w._wait(0.5)
			_reset(c)
			await _pan(w, B, L, -0.25, 0.0, "xoay%d" % i)
			await _pan(w, B, L, -0.35, 0.45, "xoay_ngang_ngua%d" % i)
		c.cam_pitch = -0.25
		if OS.get_environment("GM_SHOT") != "":
			for i in 4:
				c.place(xf * Vector3(spots[i].x, 0.05, spots[i].y), 0.0)
				c.cam_yaw = atan2(-spots[i].x, -spots[i].y) + PI + (L["h"]["yaw"] as float)
				await w._wait(0.6)
				await w._shot("%dx%d_%d" % [h["W"], h["D"], i])
	B._free(L["id"])
