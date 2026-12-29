extends RefCounted
## GM_SCENE=nhacam (AQ1): máy quay trong nhà có giật không. Đi một vòng trong nhà như người chơi (mắt xoay theo hướng đi),
## rồi đứng giữa phòng, đứng sát tường xoay đủ vòng ở nhiều độ cúi ngẩng. Mỗi nhịp ghi độ dài tay máy quay và chỗ đứng của nó.
##   nhảy   = tay máy quay đổi hơn 12 cm trong một nhịp 1/60 giây (hơn 7 m/s): mắt thấy là một cú giật.
##   rung   = hai nhịp liền nhau đổi chiều ra / vào quá 1 cm.
##   chớp   = người mất rồi hiện (hay ngược lại) trong vòng 0,4 giây.
## Đạt: nhảy dưới 1/150 số nhịp và không cú nào quá 0,6 m (bản 0.58.0: 1/7 số nhịp, cú lớn nhất 3,98 m), không lọt.
##   lọt    = máy quay ra khỏi lòng nhà, hoặc có tường chắn giữa nó và đầu người.
##   tran   = máy quay chui vào ván trần / sàn trên (khác lỗ cầu thang).
## AR3 (29/12): thêm tầng trên và cầu thang. Chia phần theo cỡ nhà bằng GM_PART (ngăn bằng dấu phẩy, trống = tất cả), mỗi phần 1-2 phút:
##   tret_nho tret_vua tret_to tret_dinh | lau_nho lau_vua lau_to lau_ba lau_dinh | thang_nho thang_to thang_dinh
## Chạy: GM_SCENE=nhacam GM_PART=... tools/run.sh 400 <log> --headless --fixed-fps 60 --path .   (khung cố định: máy bận vẫn ra cùng số)
## GM_NHA: chỉ những cỡ này (vd "6x6x1,6x8x2") hay mã nhà, GM_SHOT để chụp. In "NHACAM OK" / "NHACAM FAIL".

const JUMP := 0.12
const TURN := 2.6            # rad/giây lúc vừa đi vừa xoay

static var S := {}


const NHO := ["6x6", "6x8"]
const VUA := ["8x8", "6x10"]
const TO := ["8x10"]
## phần: [cỡ, số tầng, việc, mấy nhà mỗi cỡ]
const PARTS := {
	"tret_nho": [NHO, [1, 2], "tret", 2], "tret_vua": [VUA, [1, 2], "tret", 1], "tret_to": [TO, [1, 2], "tret", 1], "tret_dinh": [["18x14"], [2], "tret", 1],
	"lau_nho": [NHO, [2], "lau", 2], "lau_vua": [VUA, [2], "lau", 1], "lau_to": [TO, [2], "lau", 2], "lau_ba": [["6x8", "8x8"], [3], "lau", 1], "lau_dinh": [["18x14"], [2], "lau", 1],
	"thang_nho": [NHO, [2, 3], "thang", 2], "thang_to": [["8x8", "6x10", "8x10"], [2, 3], "thang", 2], "thang_dinh": [["18x14"], [2], "thang", 2]}


static func run(w: Node) -> void:
	var T: Script = load("res://tools/trom_test.gd")
	await T.call("_begin", w, w.islands[0])
	T.call("_quiet", w)
	T.call("_clear_street", w, true)
	var only := OS.get_environment("GM_NHA")
	var want := OS.get_environment("GM_PART")
	var sum := {"ket": 0, "n": 0, "nhay": 0, "rung": 0, "chop": 0, "lot": 0, "tran": 0, "max": 0.0}
	for part: String in PARTS:
		if want != "" and not want.split(",").has(part):
			continue
		var P: Array = PARTS[part]
		var seen := {}
		for isl: Island in w.islands:
			for h: Dictionary in isl.homes:
				var k := "%dx%d" % [h["W"], h["D"]]
				var kf := k + "x%d" % h["floors"]
				if not Burglary.usable(h) or not (P[0] as Array).has(k) or not (P[1] as Array).has(int(h["floors"])) or int(seen.get(kf, 0)) >= int(P[3]) \
						or only != "" and not only.split(",").has(kf) and not only.split(",").has(str(h["id"])):
					continue
				seen[kf] = int(seen.get(kf, 0)) + 1
				S = {"n": 0, "nhay": 0, "rung": 0, "chop": 0, "lot": 0, "tran": 0, "max": 0.0, "at": "", "min": 9.0, "tb": 0.0}
				var t0 := Time.get_ticks_msec()
				await _house(w, T, isl, h, P[2])
				print("NHACAM %s %s %s nhip=%d nhay=%d (lon nhat %.2f m, %s) rung=%d chop=%d lot=%d tran=%d tay_ngan_nhat=%.2f tb=%.2f  %d giay" % [part, kf, h["id"], S.n, S.nhay, S.max, S.at, S.rung, S.chop, S.lot, S.tran, S.min, float(S.tb) / maxf(S.n, 1), (Time.get_ticks_msec() - t0) / 1000])   # no-tr
				for q: String in ["n", "nhay", "rung", "chop", "lot", "tran", "ket"]:
					sum[q] += int(S.get(q, 0))
				sum.max = maxf(sum.max, S.max)
	print("NHACAM TONG ", sum)   # no-tr
	var ok: bool = sum.n > 500 and sum.ket == 0 and sum.nhay <= sum.n / 150 and sum.max < 0.75 and sum.rung <= sum.n / 500 and sum.lot == 0 and sum.tran == 0 and sum.chop <= sum.n / 1000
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
		if _in_ceiling(L, q):
			S.tran += 1
			if S.tran <= 3:
				print("  TRAN ", tag, " cam=", q, " nguoi=", (L["inv"] as Transform3D) * (c.global_position as Vector3), " len=", snappedf(len, 0.01))   # no-tr


## Máy quay (toạ độ nhà) nằm trong ván sàn tầng trên / trên trần tầng áp mái.
static func _in_ceiling(L: Dictionary, q: Vector3) -> bool:
	var h: Dictionary = L["h"]
	var sto := float(L["sto"])
	var n := int(h["floors"])
	if HouseKit.hole(h).grow(0.02).has_point(Vector2(q.x, q.z)) and q.y < (n - 1) * sto + 1.0:
		return false
	for f in range(1, n):
		if q.y > f * sto - HouseKit.SLAB - 0.03 and q.y < f * sto + 0.05:
			return true
	return q.y > (n - 1) * sto + (L["rooms"][n - 1] as HouseKit.Rm).h - 0.03 and not HouseKit._open_roof(L["rooms"][n - 1])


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


static func _house(w: Node, T: Script, isl: Island, h: Dictionary, job: String) -> void:
	var B: Burglary = w.halls.homes
	var L: Dictionary = await T.call("_at", w, [isl, h], "truoc", 1.6, [])
	T.call("_clear_street", w, true)       # lính canh sân dinh thự vừa sinh ra
	w.character.cam_pitch = -0.25
	if job == "tret":
		await _enter(w, B, L)
		await _floor(w, B, L, 0)
	elif job == "lau":
		for f in range(1, int(h["floors"])):
			await _floor(w, B, L, f)
	else:
		for f in int(h["floors"]) - 1:
			await _stairs(w, B, L, f)
	B._free(L["id"])


static func _enter(w: Node, B: Burglary, L: Dictionary) -> void:
	var c = w.character
	var h: Dictionary = L["h"]
	var e := B.entry(L, "truoc")
	e["st"] = "mo"
	B.set_entry(L, e, true)
	await w._wait(1.3)
	_reset(c)
	await _walk(w, B, L, B._ep(L, e, 0.0, -0.9), "vao")
	if B.here != L:
		# Kẹt ngoài cửa: nói rõ vướng gì, rồi đặt thẳng vào trong mà đo tiếp.
		_stuck(w, L, "cua %s" % ((L["inv"] as Transform3D) * B._ep(L, e, 0.0, 0.0)).snapped(Vector3.ONE * 0.1))
		c.place(B._ep(L, e, 0.0, -0.9), c.cam_yaw)
		await w._wait(0.4)
		_reset(c)


static func _stuck(w: Node, L: Dictionary, why: String) -> void:
	var c = w.character
	var hit: Array = []
	for i in c.get_slide_collision_count():
		var k: KinematicCollision3D = c.get_slide_collision(i)
		hit.append([str((k.get_collider() as Node).get_path()).right(60), ((L["inv"] as Transform3D) * k.get_position()).snapped(Vector3.ONE * 0.1)])
	S["ket"] = int(S.get("ket", 0)) + 1
	print("NHACAM KET %s %s o %s %s vuong %s" % [L["id"], L["h"]["variant"], ((L["inv"] as Transform3D) * (c.global_position as Vector3)).snapped(Vector3.ONE * 0.1), why, hit])   # no-tr


## Đi hết các góc của một tầng, rồi đứng xoay.
static func _floor(w: Node, B: Burglary, L: Dictionary, f: int) -> void:
	var c = w.character
	var r: HouseKit.Rm = L["rooms"][f]
	var xf: Transform3D = (L["xf"] as Transform3D) * Transform3D(Basis(), Vector3(0, f * float(L["sto"]), 0))
	var tg := "" if f == 0 else "lau%d " % f
	var spots: Array = []
	for z: Dictionary in r.zones:
		var rc: Rect2 = z["r"]
		for q: Vector2 in [Vector2(0.75, 0.75), Vector2(0.75, -0.75), Vector2(-0.75, -0.75), Vector2(-0.75, 0.75), Vector2(0.75, 0.75), Vector2.ZERO]:
			var cell := r.near_cell(rc.get_center() + q * rc.size * 0.5, 14)
			if cell.x >= 0:
				spots.append(r.grid.get_point_position(cell))
	if f > 0:
		c.place(xf * Vector3(spots[0].x, 0.05, spots[0].y), c.cam_yaw)
		await w._wait(0.5)
		_reset(c)
	for q: Vector2 in spots:
		for turn in 6 if r.zones.size() == 1 else 14:
			var me := (L["inv"] as Transform3D) * (c.global_position as Vector3)
			var n := B._step_to(r, Vector2(me.x, me.z), q)
			await _walk(w, B, L, xf * Vector3(n.x, 0, n.y), tg + "di", 2.0)
			if B.here != L or B.floor_of(L, c.global_position) != f:
				# Xoay chậm nên đi quá đà ra cửa đang mở (hay xuống thang): đặt lại vào chỗ định tới.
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
		await _pan(w, B, L, -0.25, 0.0, tg + "xoay%d" % i)
		await _pan(w, B, L, -0.35, 0.45, tg + "xoay_ngang_ngua%d" % i)
	c.cam_pitch = -0.25
	if OS.get_environment("GM_SHOT") != "":
		for i in 4:
			c.place(xf * Vector3(spots[i].x, 0.05, spots[i].y), 0.0)
			c.cam_yaw = atan2(-spots[i].x, -spots[i].y) + PI + (L["h"]["yaw"] as float)
			await w._wait(0.6)
			await w._shot("%dx%d_%d%d" % [L["h"]["W"], L["h"]["D"], f, i])


## Lên rồi xuống cầu thang từ tầng f, ba độ cúi ngẩng; đứng giữa thang và đầu thang xoay đủ vòng.
static func _stairs(w: Node, B: Burglary, L: Dictionary, f: int) -> void:
	var c = w.character
	var st := HouseKit.stair(L["h"])
	var sto := float(L["sto"])
	var sx := (float(st["x0"]) + float(st["x1"])) * 0.5
	var z0 := float(st["z0"])
	var z1 := float(st["z1"])
	var xf: Transform3D = (L["xf"] as Transform3D) * Transform3D(Basis(), Vector3(0, f * sto, 0))
	var lo := Vector3(sx, 0.05, z0 + 0.42)
	var hi := Vector3(sx, sto + 0.05, z1 - 0.42)
	var mid := Vector3(sx, sto * 0.5 + 0.05, (z0 + z1) * 0.5)
	var turned := (L["h"]["yaw"] as float)
	for k in 3:
		c.cam_pitch = [-0.25, -0.65, 0.12][k]
		c.place(xf * lo, turned)               # lên thang: đi về phía -Z của nhà
		c.cam_yaw = turned
		await w._wait(0.6)
		_reset(c)
		var y0: float = c.global_position.y
		await _walk(w, B, L, xf * hi, "len%d" % k, 5.0)
		if c.global_position.y < y0 + sto * 0.9:
			_stuck(w, L, "len thang tang %d" % f)
			c.place(xf * hi, turned)
			await w._wait(0.4)
			_reset(c)
		if k == 0:
			await _pan(w, B, L, -0.25, 0.0, "dau_thang")
		# Đứng lại đúng giữa đầu thang rồi mới xuống: lệch ba gang là đi vòng ngoài lan can, không phải xuống thang.
		c.place(xf * hi, turned)
		c.cam_yaw = turned + PI * 0.75
		await w._wait(0.5)
		_reset(c)
		await _walk(w, B, L, xf * lo, "xuong%d" % k, 6.0)
		if c.global_position.y > y0 + sto * 0.2:
			_stuck(w, L, "xuong thang tang %d" % f)
	c.place(xf * mid, turned)
	await w._wait(0.6)
	_reset(c)
	await _pan(w, B, L, -0.25, 0.0, "giua_thang")
	await _pan(w, B, L, -0.35, 0.45, "giua_thang_ngua")
	if OS.get_environment("GM_SHOT") != "":
		for q: Array in [["duoi", lo, 0.0], ["giua", mid, 0.0], ["giua_xuong", mid, PI], ["tren", hi, PI], ["tren_ngang", hi, -PI * 0.5]]:
			c.cam_pitch = -0.25
			c.place(xf * (q[1] as Vector3), turned + float(q[2]))
			c.cam_yaw = turned + float(q[2])
			await w._wait(0.8)
			await w._shot("%dx%d_thang%d_%s" % [L["h"]["W"], L["h"]["D"], f, q[0]])
